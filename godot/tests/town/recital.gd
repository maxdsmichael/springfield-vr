# With a local score this also follows the physical book and the full performance.
extends Node

const Score = preload("res://town/organ/score.gd")
const Organ = preload("res://town/organ/organ.gd")
var _checks := 0
var _failed := 0


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		print("RECITAL FAIL ",label)
		_failed += 1


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _key(key: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.pressed = down
		event.keycode = key
		event.physical_keycode = key
		get_viewport().push_input(event)


func _midi(tracks: Array) -> PackedByteArray:
	var file := "MThd".to_ascii_buffer()
	file.append_array(PackedByteArray([0,0,0,6,0,int(tracks.size()>1),0,tracks.size(),0,96]))
	for data: PackedByteArray in tracks:
		file.append_array("MTrk".to_ascii_buffer())
		file.append_array(PackedByteArray([0,0,0,data.size()]))
		file.append_array(data)
	return file


func _reader() -> void:
	var reader := Score.new()
	# A timing probe. A tempo change on another track halves the pulse
	# rate during a held key. A second key uses MIDI running status.
	var tempo := PackedByteArray([96,255,81,3,15,66,64,0,255,47,0])
	var keys := PackedByteArray([0,144,60,100,96,60,0,0,146,42,100,96,130,42,80,0,255,47,0])
	var two := _midi([tempo,keys])
	_check(reader.decode(two),"standard file, two tracks")
	_check(reader.events.size()==4 and reader.duration==1500,"tempo merge")
	_check(reader.events.size()>1 and reader.events[1]==Vector4i(500,144,60,0),"velocity zero")
	_check(reader.decode(_midi([keys])) and reader.duration==1000,"one track, default tempo")
	for length in two.size():
		_check(not reader.decode(two.slice(0,length)) and reader.events.is_empty(),"truncated file %d" % length)
	_check(not reader.decode(_midi([PackedByteArray([0,144,127,80,96,128,127,0,0,255,47,0])])),"out of range")
	_check(not reader.decode(_midi([PackedByteArray([0,255,81,3,0,0,0,0,255,47,0])])),"invalid tempo")
	_check(not reader.decode(_midi([PackedByteArray([128,128,128,128,0,255,47,0])])),"invalid delta")
	var bad := two.duplicate()
	bad[12] = 128
	_check(not reader.decode(bad),"unsupported timebase")


func _local(app: Node, organ: Organ) -> void:
	var book := organ.recital
	var wind := organ.wind
	await _frames(68)
	_check(organ.at_bench() and book.active and not book.paused,"launch straight into music")
	_check(organ.cabinet.pages.size()==2,"play and stop pages")
	if book.library.tunes.size() > 1:
		var original = book.score
		_key(KEY_PAGEDOWN)
		_check(not book.active and book.score != original and wind.held.is_empty(), "turn releases the last tune")
		_key(KEY_ENTER)
		_check(book.active, "second tune starts")
		book.advance(organ, book.score.duration * .001 + .1)
		_check(not book.active and book._held.is_empty(), "second tune releases the console")
		_key(KEY_PAGEUP)
		_check(book.score == original, "back to original recital")
		_key(KEY_ENTER)
	var steps := 0
	while book._held.is_empty() and steps < 400:
		await _frames(1)
		steps += 1
	_check(not book._held.is_empty() and not wind.speaking.is_empty(),"score opens valves")
	if book._held.is_empty():
		return
	var key: Vector2i = book._held.keys()[0]
	organ.play("hand",key.x,key.y)
	_key(KEY_ENTER)
	var at := book.elapsed
	await _frames(12)
	_check(book.paused and book.elapsed == at and wind.held.size()==1,"pause leaves player's finger down")
	organ.release("hand")
	_check(wind.held.is_empty(),"no hanging score notes")
	var eye: Vector3 = app.head.global_position
	organ._ray(eye,eye.direction_to(organ.cabinet.pages[0].global_position),true)
	_check(not book.paused and not wind.held.is_empty(),"resume a held note from left page")
	app.seasons.toggle()
	await _frames(5)
	var before := book.elapsed
	await _frames(6)
	_check(wind.held.is_empty() and before==book.elapsed,"settings silence the score")
	app.seasons.close()
	await _frames(6)
	_check(book.elapsed>before,"settings return to music")
	organ._ray(eye,eye.direction_to(organ.cabinet.pages[1].global_position),true)
	await _frames(8)
	_check(not book.active and wind.held.is_empty() and wind.stops==organ.memory[0],"stop page restores stops")
	organ.registration(0x131)
	organ.set_expression(.47)
	organ._vr_button("ax_button")
	_check(book.active,"controller A starts")
	_key(KEY_BACKSPACE)
	_check(not book.active and wind.stops==0x131 and is_equal_approx(wind.expression,.47),"panic restores expression")
	_key(KEY_ENTER)
	_key(KEY_O)
	await _frames(68)
	_check(not app.player.seated and book.active,"stand and listen")
	app.player.spawn(organ.to_global(Vector3(-4.1,-.31,6.1)),0.)
	await _frames(25)
	_check(not organ._local and book.active and wind._listening,"pews")
	var elapsed := book.elapsed
	await _frames(32)
	_check(book.elapsed>elapsed and not book._quiet,"music still flowing")
	app.player.spawn(app.destinations["row-03"],0.)
	await _frames(23)
	_check(not book.active and not wind._listening and not organ.is_processing(),"sleep outside the church")
	_key(KEY_O)
	await _frames(62)
	_key(KEY_ENTER)
	_check(organ.at_bench() and book.active,"return to bench")
	# Visit every event boundary without waiting for real time. Give the
	# mixer a turn between groups and check all three divisions at rest.
	var used := [false,false,false]
	var total := 0
	var last := 0
	while book.active and last < book.score.events.size():
		var event := book.score.events[last]
		book.advance(organ,maxf(0.,event.x*.001-book.elapsed)+.0001)
		for i in range(last,book._cursor):
			var note := book.score.events[i]
			if note.y >> 4 == 9 and note.w:
				used[note.y & 15] = true
				total += 1
		if last==book._cursor:
			_check(false,"clock stalled")
			break
		last = book._cursor
		if last % 12 == 0:
			await _frames(1)
	await _frames(12)
	_check(not book.active and last==book.score.events.size(),"all events consumed")
	_check(wind.held.is_empty() and wind.speaking.is_empty() and organ._owners.is_empty(),"last chord releases")
	_check(organ.pedal_down.max()==0 and organ.manuals[0].down.max()==0 and organ.manuals[1].down.max()==0,"keys back at rest")
	_check(wind.stops==0x131 and is_equal_approx(wind.expression,.47),"end restores registration")
	# From a pew the last chord should die away naturally before the
	# mixer sleeps. Use a short probe so this also tests the live clock.
	var probe := PackedByteArray([0,146,36,96,129,64,130,36,0,0,255,47,0])
	_check(book.score.decode(_midi([probe])),"one second pedal note")
	_key(KEY_ENTER)
	_key(KEY_O)
	await _frames(36)
	_check(book.active and not app.player.seated,"stand inside after arriving from the front walk")
	app.player.spawn(organ.to_global(Vector3(-4.1,-.31,6.1)),0.)
	await _frames(80)
	_check(not organ._local and not book.active and wind._listening,"let the last note ring in the pews")
	await _frames(224)
	_check(not wind._listening and not organ.is_processing(),"mixer sleeps after the release")
	print("RECITAL events=",last," notes=",total," divisions=",used)


func run(app: Node) -> void:
	_reader()
	var organ: Organ = app.organ
	if "--organ-play" in OS.get_cmdline_user_args():
		_check(organ.recital.available(),"local music mounted")
		if organ.recital.available():
			await _local(app,organ)
	else:
		_check(not organ.recital.active,"ordinary launch stays quiet")
	print("RECITAL ", "PASS" if not _failed else "FAIL"," checks=",_checks," failures=",_failed)
	if _failed:
		get_tree().quit(1)
		await get_tree().create_timer(60.).timeout
