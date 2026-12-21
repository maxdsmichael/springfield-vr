# Run in the actual PC town at 72 Hz. No MIDI hardware or headset required.
extends Node

const Organ = preload("res://town/organ/organ.gd")
var _passed := 0
var _failed := 0
var _organ: Organ
var _town: Node
var _pressed := {}


func _check(ok: bool, message: String) -> void:
	if ok:
		_passed += 1
	else:
		print("ORGAN FAIL ",message)
		_failed += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _banks() -> void:
	var wind := _organ.wind
	var count := 0
	for rank in 7:
		for i in wind.bodies[rank].size():
			var body: AudioStreamWAV = wind.bodies[rank][i]
			var tail: AudioStreamWAV = wind.releases[rank][i]
			_check(body.mix_rate == 32000 and body.loop_mode == AudioStreamWAV.LOOP_FORWARD
					and body.loop_begin == 32000 and body.loop_end in range(80000,96001)
					and body.get_length() >= 3. and absf(tail.get_length()-1.25) < .001
					and tail.loop_mode == AudioStreamWAV.LOOP_DISABLED, "body and tail %d/%d" % [rank,i])
			count += 1
	_check(count == 145 and wind.clicks.size() == 4, "two organs and stop action")
	# Exercise the mixer too. The G above middle C borrows the recorded
	# A flat. A pitch argument in the wrong slot leaves the attack at 415 Hz.
	var mix := AudioStreamPolyphonic.new()
	var playback := mix.instantiate_playback() as AudioStreamPlaybackPolyphonic
	playback.start()
	wind.start_sample(playback,wind.bodies[2][16],-12.,pow(2.,-1./12.))
	var rate := int(AudioServer.get_mix_rate())
	var samples := playback.mix_audio(1.,rate)
	var cycles := 0
	var energy := 0.
	for i in range(rate/2,rate):
		if samples[i-1].x < 0. and samples[i].x >= 0.:
			cycles += 1
		energy += samples[i].x * samples[i].x
	var rms := sqrt(energy*2./rate)
	_check(absf(cycles*2.-392.) < 5.,"G4 mixer pitch %d Hz" % (cycles*2))
	_check(rms > .009 and rms < .048, "first block honours the stop gain %f" % rms)
	playback.stop()


func _fingertips() -> void:
	var wind := _organ.wind
	var great := _organ.manuals[0]
	var swell := _organ.manuals[1]
	for manual in _organ.manuals:
		_check(manual.midi.size() == 61 and manual.white_count == 36,"five octaves")
		for note in range(36,97):
			var k := manual.midi.find(note)
			var at := manual.key_top(k,.008)
			var hit := manual.contact(manual._frame.affine_inverse()*at)
			_check(hit.x == k and hit.y > manual.PRESS,"key %d" % note)
	var a := great.key_top(great.midi.find(60),.008)
	var b := swell.key_top(swell.midi.find(63),.008)
	PushButton.fake_tips = [[a,a],[b,b]]
	await _frames(8)
	_check(wind.speaking.has(60) and wind.speaking.has(2*128+63),"white and black on different manuals")
	_check(wind.speaking.size() == 2, "two fingers speak")
	a.y += .005
	PushButton.fake_tips = [[a,a]]
	await _frames(5)
	_check(wind.speaking.size() == 1 and great.key_is_down(great.midi.find(60)), "dip hysteresis")
	_organ.play("second",0,60)
	PushButton.fake_tips = []
	await _frames(6)
	_check(wind.speaking.size() == 1, "two players on one key")
	_organ.release("second")
	await _frames(7)
	_check(wind.speaking.is_empty() and wind._fading.is_empty(),"all fingers lifted")
	var pedal := _organ.cabinet
	for i in 32:
		var at := pedal._pivots[i] * Vector3(0,0,.17 if pedal._sharp[i] else .55)
		_check(pedal.foot_at(at)==i,"radiating pedal %d" % i)
		_organ.play("toe",2,36+i)
		_check(_organ.pedal_down[i]==1 and wind.speaking.has(5*128+36+i), "bass %d" % i)
	_organ.release("toe")
	_check(wind.speaking.is_empty(),"pedal released")


func _registers() -> void:
	var wind := _organ.wind
	_organ.play("key",0,60)
	var original = wind.speaking[60]
	_organ.toggle(wind.SW_GT)
	_check(wind.speaking.size()==2 and wind.speaking[60]==original,"change coupler under a held key")
	_organ.play("key2",1,60)
	var shared = wind.speaking[2*128+60]
	_organ.release("key")
	_check(wind.speaking.size()==1 and wind.speaking[2*128+60]==shared,"coupled unison continues")
	_organ.set_expression(.13)
	var shut := wind._filter.cutoff_hz
	_organ.toggle(wind.TREM)
	await _frames(235)
	_check(wind.is_processing() and shared.player.is_stream_playing(shared.id),"tremulant and long sustain")
	_organ.set_expression(.9)
	_check(wind._filter.cutoff_hz > shut*4., "shutters open the upper harmonics")
	_organ.release_all()
	_organ.piston(Organ.SET)
	var mask := wind.stops
	_organ.piston(3)
	_organ.piston(Organ.CANCEL)
	_organ.play("key",2,48)
	_check(wind.speaking.is_empty(), "general cancel")
	_organ.piston(3)
	_check(wind.stops == mask and wind.speaking.size()==1, "combination recall mid-note")
	_organ.registration(0xffff)
	_check(wind.speaking.size()==11,"both pedal couplers with shared Great 8")
	await _frames(15)
	_check(_organ.cabinet.knobs[7].position.z > .04,"drawknob travels")
	_organ.piston(Organ.MOTOR)
	await _frames(50)
	_check(wind.pressure > .15 and wind.pressure < .88 and not wind._air.playing, "reservoir winding down")
	await _frames(125)
	_check(wind.pressure == 0 and wind.speaking.is_empty(), "wind exhausted")
	_organ.piston(Organ.MOTOR)
	await _frames(109)
	_check(wind.pressure==1 and wind.speaking.size()==11, "held keys speak on refill")
	var block: String = _town.grid.block_of(_town.index["row-03"])
	_town.grid.set_power(block,false)
	await _frames(160)
	_check(wind.speaking.is_empty() and wind.blower and not wind.mains, "church outage")
	_town.grid.set_power(block,true)
	_organ.release_all()
	_organ.piston(1)
	await _frames(116)
	_check(not wind.is_processing() and wind.pressure==1., "steady wind sleeps")


func _hold(hand: XRController3D, at: Vector3) -> void:
	hand.global_transform = Transform3D(Basis.IDENTITY,at)
	await _frames(5)
	_pressed[hand] = true
	await _frames(7)


func _lift(hand: XRController3D) -> void:
	_pressed[hand] = false
	await _frames(8)
	hand.position.y = .24


func _type(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	get_viewport().push_input(event)


func _inputs() -> void:
	var wind := _organ.wind
	var me: Player = _town.player
	var right := me.right
	var saved: Callable = _town.grabber.squeeze
	_town.grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return _pressed.get(c,false)
	var knob := _organ.cabinet.knobs[2]
	await _hold(right,knob.global_position)
	_check(_town.grabber.held(right) != null and _town.grabber.held(right).part == knob,"Grip selects one stop")
	right.global_position += knob.global_basis.z*.056
	await _frames(12)
	_check(wind.stops == 0x0115,"pull speaks")
	await _lift(right)
	_check(wind.stops == 0x0115,"pull releases without retoggling")
	await _hold(right,_organ.to_global(Organ.BENCH))
	await _lift(right)
	await _frames(56)
	_town.grabber.squeeze = saved
	_check(_organ.at_bench() and _organ._sitting, "sit by hand")
	if not _organ.at_bench():
		_organ.sit()
		await _frames(60)
	_organ.piston(1)
	_type(KEY_Z,true)
	_type(KEY_3,true)
	_type(KEY_SPACE,true)
	await _frames(10)
	_check(wind.speaking.size()==3 and not _town.travel._aiming and _town.travel._jump<0,"keyboard chord, no travel")
	_type(KEY_Z,false)
	_type(KEY_3,false)
	_type(KEY_SPACE,false)
	_check(wind.held.is_empty(),"key up")
	_organ._feet(Vector2(.65,.71),Vector2(0,.67),.1)
	_check(_organ.selected==13 and _organ.pedal_down[13] and wind.expression>.9, "stick step and shoe")
	_organ._feet(Vector2.ZERO,Vector2.ZERO,.1)
	_check(wind.held.is_empty(),"spring return")
	var head := me.head.global_position
	var m := _organ.manuals[1]
	var at := m.key_top(m.midi.find(61))
	_organ._ray(head,head.direction_to(at),true)
	_check(wind.held.has(128+61),"mouse hits upper sharp")
	_organ.release_all()
	_organ._ray(head,head.direction_to(knob.global_position),true)
	_check(wind.stops==0x0115,"mouse toggle")
	var midi := InputEventMIDI.new()
	midi.message = MIDI_MESSAGE_NOTE_ON
	midi.channel = 2
	midi.pitch = 40
	midi.velocity = 64
	_organ._midi(midi)
	_check(wind.held.has(2*128+40), "MIDI pedals")
	midi.velocity = 0
	_organ._midi(midi)
	_check(wind.held.is_empty(), "velocity zero")
	midi.message = MIDI_MESSAGE_CONTROL_CHANGE
	midi.controller_number = 11
	midi.controller_value = 63
	_organ._midi(midi)
	_check(absf(wind.expression-.5)<.01, "MIDI expression")
	midi.message = MIDI_MESSAGE_PROGRAM_CHANGE
	midi.instrument = 1
	_organ._midi(midi)
	_check(wind.stops == _organ.memory[1],"MIDI registration")
	_type(KEY_W,true)
	_check(wind.held.has(128+62),"upper keys take over walking")
	_town.seasons.toggle()
	await _frames(5)
	_check(wind.held.is_empty() and not _organ._hint.visible, "season panel releases keys")
	_town.seasons.close()
	await _frames(4)
	_check(_organ._hint.visible,"bench controls return")
	_type(KEY_W,false)
	_type(KEY_X,true)
	_organ._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(wind.held.is_empty(), "focus loss releases keys")
	await _frames(4)
	_type(KEY_Z,true)
	_type(KEY_O,true)
	await _frames(64)
	_check(not me.seated and wind.held.is_empty() and not me._reserved.has(me.left), "stand, no stuck notes or sticks")
	me.spawn(_town.destinations["row-03"],0.)
	await _frames(16)
	_check(not _organ.is_processing() and not wind._air.playing, "sleeps away from console")
	_type(KEY_O,true)
	await _frames(63)
	_check(_organ.at_bench(), "O from church arrival")
	_type(KEY_ESCAPE,true)
	await _frames(66)
	_check(not me.seated and not _organ.is_processing(), "Esc to church arrival")


func run(app: Node) -> void:
	_town = app
	_organ = app.organ
	_banks()
	app.player.spawn(_organ.to_global(Vector3(-.82,0,.55)),0.)
	await _frames(30)
	_check(_organ.is_processing() and _organ.wind._air.playing,"awake at organ")
	await _fingertips()
	await _registers()
	await _inputs()
	print("ORGAN ", "PASS" if not _failed else "FAIL", " passed=",_passed," failed=",_failed)
	if _failed:
		get_tree().quit(1)
		await get_tree().create_timer(60.).timeout
