# The neighbours' bell pushes, the school's two microphones, its telephone and the one at Moe's, the horns of the school and the music
# shop and the plant's punch clock, and who answers them.
# It lends each of them the project's one short test clip, so it runs the same with and without clips of your own.
# --headless --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/callers.gd
extends Node

const ShowVoice := preload("res://lib/show_voice.gd")
const CLIP := "res://tests/media/clips/tv-room/phone/1.ogg"   # 0.6 s

var _app: Node
var _checks := 0
var _failures := 0
var _squeezing := {}
var _triggering := {}
var _heard: Array[String] = []


func run(app: Node) -> void:
	_app = app
	app.grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return _squeezing.get(c, false)
	app.grabber.trigger = func(c: XRController3D) -> bool: return _triggering.get(c, false)
	get_tree().node_added.connect(_added)
	await _frames(20)
	await _bell("flanders", ["doorbell_ding", "doorbell_dong"])
	await _bell("mansion", ["doorbell_ding", "doorbell_dong"])
	await _bell("milhouse", ["doorbell_ding", "doorbell_dong"])
	await _late_caller()
	await _announcements()
	await _stage()
	await _telephone("school")
	await _telephone("moes")
	await _horn("school", Vector3(0, -1.5, -0.6), PI)
	await _horn("king-toots", Vector3(0, -1.3, 0.6), 0.0)
	await _punch_clock()
	await _can()
	print("CALLERS TOTAL ", "FAIL" if _failures else "PASS", " checks=", _checks, " failures=", _failures)
	get_tree().quit(1 if _failures else 0)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


# Sounds last as long here as anywhere, however fast the frames go.
func _until(ok: Callable, seconds := 4.0) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while not ok.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	return ok.call()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
	print("CALLERS ", "PASS " if ok else "FAIL ", label)


# Which recordings start.
func _added(node: Node) -> void:
	if node is AudioStreamPlayer3D and node.stream:
		for sound: String in ["doorbell_ding", "doorbell_dong", "vcr_latch", "lamp_click"]:
			for take in Sounds.takes(sound):
				if node.stream == take or node.stream == Sounds.decoded(take):
					_heard.append(sound)


func _lend(voice: ShowVoice, count: int) -> void:
	var clips := []
	for i in count:
		clips.append(CLIP)
	voice.lend(clips)


func _begins(voice: ShowVoice, number: int) -> bool:
	return await _until(func() -> bool: return voice.player.playing and voice.talking() and not voice.is_processing()) and voice.number == number


func _quiet(voice: ShowVoice) -> bool:
	return await _until(func() -> bool: return not voice.talking() and not voice.player.playing)


# By its script: several houses have a doorbell of the same name, and the tree renames the later ones.
func _behaviour(script: String, room: String) -> Node:
	for b: Node in _app.house.behaviours:
		if b.get_script().resource_path.get_file().get_basename() == script and b.get_meta("room").name == room:
			return b
	return null


# The hand moves in a straight line, a little each physics frame, as a real one does.
func _go(c: XRController3D, to: Vector3, frames := 20) -> void:
	var from := c.global_position
	for i in frames:
		c.global_position = from.lerp(to, float(i + 1) / frames)
		await get_tree().physics_frame


func _take(c: XRController3D, thing: Carried) -> void:
	var at: Vector3 = thing.body.global_transform * thing.box.get_center()
	c.global_position = at + Vector3(0, 0.3, 0)
	await _frames(4)
	await _go(c, at)
	_squeezing[c] = true
	await _frames(4)


func _pull(c: XRController3D, on: bool) -> void:
	_triggering[c] = on
	await _frames(3)


# A fingertip comes at the push from in front, as fast as a real one, and leaves again.
func _press(button: PushButton) -> void:
	var out := button._out_at()
	var face := button._face
	for step: float in [0.22, 0.17, 0.12, 0.08, 0.05, 0.02, 0.0]:
		var tip := out - button._into * (face + step)
		PushButton.fake_tips = [[tip, tip]]
		await _frames(2)
	var home := out - button._into * (face - button.travel - 0.002)
	PushButton.fake_tips = [[home, home]]
	await _frames(4)
	var away := out - button._into * (face + 0.05)
	PushButton.fake_tips = [[away, away]]
	await _frames(3)
	PushButton.fake_tips = []


# A press, and the moment after its dong.
func _ring(bell: Node) -> void:
	var before: int = bell.donged
	await _press(bell.button)
	await _until(func() -> bool: return bell.donged > before, 1.0)


func _bell(house: String, notes: Array) -> void:
	var bell := _behaviour("doorbell", house)
	_check(bell != null, "%s has a bell push" % house)
	if bell == null:
		return
	var button: PushButton = bell.button
	var at := button.part.global_position
	var answer: ShowVoice = bell.voices.answer
	var own: ShowVoice = bell.voices.get("own bell")
	var hall: Dictionary = _app.house.view.rooms
	_check(not (hall[house] as AABB).has_point(at) and (hall[house] as AABB).has_point(answer.player.global_position), "it is on the street side, and the bell and the voices are inside")
	_app.player.spawn(Vector3(at.x - 0.35, _app.lots[_app.index[house]].entry.y, at.z + 0.75), 0.0)
	await _frames(90)
	_check(bell.opening == 1.0, "the door stands open for the visitor")
	_check(button.can_process(), "the push is awake before a hand comes")
	var home: Node = _behaviour("doorbell", "front-porch")
	var rang_home: int = home.rang
	_heard.clear()
	for voice: ShowVoice in bell.voices.values():
		voice.lend([])
	bell.tidy()
	for i in 3:
		await _ring(bell)
	_check(bell.rang == 3 and _heard == notes + notes + notes, "without episodes each press rings its own bell, heard %s" % [_heard])
	_check(home.rang == rang_home and not answer.talking(), "nothing rings at 742, and nobody answers")
	_lend(answer, 3)
	if own:
		_lend(own, 2)
	bell.tidy()
	bell._ding(null)
	_check(not answer.talking(), "the ding alone brings nobody")
	bell._dong()
	await _until(func() -> bool: return bell.donged > 3, 1.0)
	_check(answer.talking() and not answer.player.playing, "the bell first")
	_check(await _begins(answer, 1), "then somebody answers")
	var out_here: float = _app.house.walls.heard_db(answer.player) - answer.player.volume_db
	_check(out_here > -9.0, "through the open door (%.1f dB)" % out_here)
	_heard.clear()
	await _ring(bell)
	_check(_heard == notes and not answer.talking() and await _quiet(answer), "a ring while they talk silences them")
	bell.tidy()
	await _ring(bell)
	await _begins(answer, 1)
	await _quiet(answer)
	if own:
		_heard.clear()
		await _press(button)
		_check(own.talking() and await _begins(own, 1) and not answer.talking(), "the second press brings the one with a bell of its own")
		_check(_heard.is_empty(), "so ours keeps silent")
		await _quiet(own)
	await _ring(bell)
	_check(await _begins(answer, 2), "the next press brings the next answer")
	_app.player.spawn(Vector3(answer.player.global_position.x, _app.lots[_app.index[house]].entry.y, at.z - 1.2), 0.0)
	await _frames(4)
	_check(not answer.talking() and await _quiet(answer), "and falls silent when you walk in")
	_app.player.spawn(Vector3(at.x - 0.35, _app.lots[_app.index[house]].entry.y, at.z + 0.75), 0.0)
	await _frames(20)
	var block: String = _app.lots[_app.index[house]].block
	_app.grid.set_power(block, false)
	var rang: int = bell.rang
	await _press(button)
	_check(bell.rang == rang and not answer.talking(), "no power, no bell")
	_app.grid.set_power(block, true)
	await _ring(bell)
	_check(answer.talking(), "with it, somebody is on the way")
	_app.tidy()
	_check(not answer.talking() and await _quiet(answer) and answer.number == 0, "tidying silences them, and starts again from the first")


# At night Milhouse's house has other answers. By day nobody hears those.
func _late_caller() -> void:
	var bell := _behaviour("doorbell", "milhouse")
	if bell == null:
		return
	var answer: ShowVoice = bell.voices.answer
	var at: Vector3 = bell.button.part.global_position
	_app.player.spawn(Vector3(at.x - 0.35, _app.lots[_app.index.milhouse].entry.y, at.z + 0.75), 0.0)
	_lend(answer, 7)
	for time: Array in [["night", 6], ["night", 7], ["night", 6], ["day", 1], ["day", 2]]:
		_app.seasons.time_of_day(time[0])
		await _frames(20)
		await _ring(bell)
		_check(await _begins(answer, time[1]), "a caller by %s hears answer %d" % time)
		await _quiet(answer)
	answer.lend([])


func _announcements() -> void:
	var desk := _behaviour("microphone", "school")
	_check(desk != null and desk.feed.outs.size() == 3, "the school's microphone has three loudspeakers")
	if desk == null:
		return
	var mic: Carried = desk.mic
	var voice: ShowVoice = desk.voice
	var home := mic.body.global_position
	var hand: XRController3D = _app.player.right
	_app.player.spawn(Vector3(home.x - 0.1, _app.lots[_app.index.school].entry.y, home.z - 0.7), PI)
	await _frames(30)
	if Settings.pc_detail:
		var handle := mic.body.global_transform * mic.box.get_center()
		_check(mic.touches(handle, .005) and not mic.touches(handle + mic.body.global_basis.x * .028, .005), "the office mic has room for fingers round the handle")
	voice.lend([])
	await _take(hand, mic)
	_check(mic.holder == hand and desk.is_processing(), "a hand takes it from the counter")
	await _go(hand, home + Vector3(0, 0.4, -0.3))
	_heard.clear()
	await _pull(hand, true)
	_check(_heard == ["lamp_click"] and not voice.talking(), "without episodes the trigger clicks, and that is all")
	await _pull(hand, false)
	_lend(voice, 3)
	_heard.clear()
	await _pull(hand, true)
	await _pull(hand, false)
	_check(_heard == ["lamp_click"] and voice.talking() and not voice.player.playing, "with them the click comes first")
	var fed: int = desk.feed.frames_fed
	_check(await _begins(voice, 1) and await _until(func() -> bool: return desk.feed.frames_fed > fed) and desk.feed.outs[0].playing, "then the announcement, from the loudspeakers")
	_check(desk.feed.outs.all(func(p: Node3D) -> bool: return p.global_position.distance_to(mic.where()) > 1.0), "...and not from the hand")
	await _pull(hand, true)
	_check(not voice.talking() and await _quiet(voice), "a second pull cuts it off")
	await _pull(hand, false)
	await _pull(hand, true)
	await _pull(hand, false)
	_check(await _begins(voice, 2), "the next pull brings the next one")
	_heard.clear()
	await _go(hand, hand.global_position + home - mic.body.global_position)
	await _frames(10)
	_squeezing[hand] = false
	await _frames(4)
	_check(mic.body.freeze and mic.body.global_position.distance_to(home) < 0.01, "put back, it stands in its place")
	_check(not voice.talking() and _heard.has("lamp_click") and await _quiet(voice), "...which ends the announcement with a click")
	_check(await _until(func() -> bool: return not desk.feed._awake) and not desk.is_processing(), "and nothing works on")
	var block: String = _app.lots[_app.index.school].block
	await _take(hand, mic)
	_app.grid.set_power(block, false)
	await _pull(hand, true)
	await _pull(hand, false)
	_check(not voice.talking(), "without power nobody hears it")
	_app.grid.set_power(block, true)
	await _pull(hand, true)
	await _pull(hand, false)
	await _begins(voice, 3)
	_app.grid.set_power(block, false)
	await _frames(3)
	_check(not voice.talking(), "a power cut ends it")
	_app.grid.set_power(block, true)
	await _quiet(voice)
	await _pull(hand, true)
	await _pull(hand, false)
	await _go(hand, home + Vector3(0, 0.4, -0.3))
	await _begins(voice, 1)
	_squeezing[hand] = false
	await _frames(4)
	_check(mic.holder == null and voice.talking(), "let go in mid-air, it talks on")
	_app.grid.set_power(block, false)
	_check(not voice.talking(), "a power cut ends that too, with no hand on it")
	_app.grid.set_power(block, true)
	_app.tidy()
	await _quiet(voice)
	await _frames(4)
	await _take(hand, mic)
	await _pull(hand, true)
	await _pull(hand, false)
	_check(voice.talking(), "it talks before tidying")
	_squeezing[hand] = false
	await _frames(3)
	_app.tidy()
	_check(not voice.talking() and await _quiet(voice) and voice.number == 0, "tidying silences it")


# The stage microphone, in a hand, is lifted to the mouth.
func _lift(hand: XRController3D, stage: Node) -> void:
	for i in 3:
		await _go(hand, hand.global_position + _app.head.global_transform * stage.MOUTH - stage.mic.body.global_transform * stage.mic.box.get_center())
		await _frames(8)


func _stage() -> void:
	var stage := _behaviour("microphone", "school-commons")
	_check(stage != null and stage.feed.outs.size() == 2, "the stage microphone has a loudspeaker on each side")
	if stage == null:
		return
	var mic: Carried = stage.mic
	var voice: ShowVoice = stage.voice
	var hand: XRController3D = _app.player.right
	var home := mic.where()
	_app.player.spawn(Vector3(home.x + 0.5, _app.lots[_app.index["school-commons"]].entry.y + 0.6, home.z), PI / 2)
	await _frames(30)
	_lend(voice, 3)
	await _take(hand, mic)
	_check(mic.holder == hand, "a hand takes it from its stand")
	await _pull(hand, true)
	_check(not stage.at_mouth() and not voice.talking(), "held low, the trigger only clicks")
	await _pull(hand, false)
	await _lift(hand, stage)
	_check(stage.at_mouth(), "lifted to the mouth")
	await _pull(hand, true)
	_check(await _begins(voice, 1) and await _until(func() -> bool: return stage.feed.outs[0].playing), "the trigger brings the first number over the hall")
	await _pull(hand, false)
	_check(not voice.talking() and await _quiet(voice), "letting go fades it")
	await _pull(hand, true)
	_check(await _begins(voice, 2), "the next pull brings the next")
	await _go(hand, hand.global_position + Vector3(0, -0.5, 0.0))
	await _frames(4)
	_check(not voice.talking() and await _quiet(voice), "lowering it fades it too")
	await _lift(hand, stage)
	_check(await _begins(voice, 3), "lifted again with the trigger still held, the next")
	await _quiet(voice)
	await _frames(10)
	_check(stage.at_mouth() and not voice.talking(), "at its end no other follows by itself")
	await _pull(hand, false)
	await _go(hand, hand.global_position + Vector3(0, -0.5, 0.0))
	await _pull(hand, true)
	await _lift(hand, stage)
	_check(await _begins(voice, 1), "the trigger first and then the mouth is as good")
	var block: String = _app.lots[_app.index["school-commons"]].block
	_app.grid.set_power(block, false)
	_check(not voice.talking() and await _quiet(voice), "a power cut ends it")
	_app.grid.set_power(block, true)
	await _go(hand, hand.global_position + Vector3(0, -0.5, 0.0))
	await _pull(hand, false)
	voice.lend([])
	await _lift(hand, stage)
	_heard.clear()
	await _pull(hand, true)
	_check(stage.at_mouth() and _heard == ["lamp_click"] and not voice.talking(), "without episodes it only clicks")
	await _pull(hand, false)
	_squeezing[hand] = false
	await _frames(3)
	_app.tidy()


func _telephone(room: String) -> void:
	var phone := _behaviour("phone", room)
	_check(phone != null and phone.slots == ShowVoice.find(room + "/phone"), "%s: the telephone has calls of its own" % room)
	if phone == null:
		return
	var handset: Carried = phone._loose
	var hand: XRController3D = _app.player.right
	var home := handset.body.global_position
	var shell: Node3D = _app.house.get_node(room)
	var stand := home + shell.global_basis * Vector3(0, 0, 0.6)
	_app.player.spawn(Vector3(stand.x, _app.lots[_app.index[room]].entry.y, stand.z), shell.global_rotation.y)
	await _frames(30)
	var hang_up := func() -> void:
		await _go(hand, hand.global_position + home - handset.body.global_position)
		await _frames(10)
		_squeezing[hand] = false
		await _frames(6)
	phone.slots.clear()
	await _take(hand, handset)
	_check(handset.holder == hand and phone.off_hook and phone.voice.playing and phone.voice.stream == load("res://sounds/dial_tone.wav"),
			"without episodes you hear the dial tone")
	await _go(hand, hand.global_position + Vector3(0, 0.3, 0.1))
	await hang_up.call()
	_check(not phone.off_hook and not phone.voice.playing and handset.body.freeze, "put back, the line is dead")
	phone.next_slot = 0
	for slot in [1, 2]:
		phone.slots[slot] = CLIP
	phone._read_ahead(1)
	for call in [1, 2]:
		await _frames(20)
		await _take(hand, handset)
		_check(phone.voice.playing and phone.next_slot == call and phone.voice.stream != load("res://sounds/dial_tone.wav"), "picked up, call %d is on the line" % call)
		_check(phone.voice.global_position.distance_to(handset.where()) < 0.2, "in the handset")
		await _go(hand, hand.global_position + Vector3(0, 0.3, 0.1))
		if call == 1:
			await hang_up.call()
			_check(not phone.voice.playing, "hanging up ends it")
	_squeezing[hand] = false
	_app.tidy()
	await _frames(6)
	_check(not phone.off_hook and not phone.voice.playing and handset.body.global_position.distance_to(home) < 0.01, "tidying hangs up")


# The two horns that are not Lisa's. `stand` is where you play them, from the horn's middle on its stand.
func _horn(room: String, stand: Vector3, yaw: float) -> void:
	var horn := _behaviour("saxophone", room)
	_check(horn != null, "%s has a horn" % room)
	if horn == null:
		return
	var order: Array = horn.solo_files(func(group: String) -> Dictionary: return {1: group + "/1", 2: group + "/2"})   # as with episodes
	_check(order == [room + "/sax/1", room + "/sax/2", "lisas-room/sax/1", "lisas-room/sax/2"], "its own solos come first, then Lisa's %s" % [order])
	_check(horn._reading.map(func(ahead: Media.Ahead) -> String: return ahead.path) == Array(horn.solo_files()), "it has read the %d there are" % horn._reading.size())
	horn._has_solos()
	horn.solos.clear()
	var sax: Carried = horn.sax
	var hand: XRController3D = _app.player.right
	var home := sax.body.global_position
	_app.player.spawn(Vector3(home.x + stand.x, _app.lots[_app.index[room]].entry.y, home.z + stand.z), yaw)
	await _frames(30)
	await _take(hand, sax)
	_check(sax.holder == hand, "a hand takes it from its stand")
	await _go(hand, hand.global_position + Vector3(0, 0.3, 0) + Vector3(stand.x, 0, stand.z) * 0.4)
	await _pull(hand, true)
	_check(horn.notes_played == 0, "away from the mouth it is silent")
	await _pull(hand, false)
	for i in 3:
		await _go(hand, hand.global_position + _app.head.global_transform * horn.MOUTH - horn.mouthpiece())
		await _frames(8)
	_check(horn.at_mouth(), "lifted to the mouth")
	await _pull(hand, true)
	_check(horn.notes_played == 1 and horn.playing != null, "without episodes the trigger plays the blues line")
	await _pull(hand, false)
	_check(horn.playing == null, "...while you blow")
	horn.solos.assign([load("res://sounds/dial_tone.wav"), load("res://sounds/tv_static.wav")])
	for turn in [0, 1, 0]:
		await _pull(hand, true)
		_check(await _until(func() -> bool: return horn.solo.playing and horn.solo.stream == horn.solos[turn]) and horn.notes_played == 1, "a blow plays solo %d" % turn)
		if turn == 1:
			break
		await _pull(hand, false)
		_check(await _until(func() -> bool: return not horn.solo.playing), "letting go fades it")
	await _go(hand, hand.global_position + Vector3(0, -0.5, 0))
	_check(await _until(func() -> bool: return not horn.solo.playing), "taken from the mouth it falls silent")
	await _pull(hand, false)
	_squeezing[hand] = false
	await _frames(4)
	_app.tidy()
	await _frames(6)
	_check(horn._next_solo == 0 and not horn.is_processing() and sax.body.global_position.distance_to(home) < 0.01, "tidying puts it back, and starts with the first")


func _punch_clock() -> void:
	var clock := _behaviour("punch_clock", "plant")
	_check(clock != null and clock.card != null, "the plant has a clock and a card")
	if clock == null:
		return
	var card: Carried = clock.card
	var voice: ShowVoice = clock.voice
	var hand: XRController3D = _app.player.right
	var slot: Vector3 = clock._slot.origin
	var rack := card.body.global_position
	_check(absf(rack.z - slot.z) < 1.2, "the card is within an arm's length of the clock (%.2f m)" % absf(rack.z - slot.z))
	_app.player.spawn(Vector3(slot.x + 0.65, _app.lots[_app.index.plant].entry.y, (slot.z + rack.z) / 2.0), PI / 2)
	await _frames(30)
	voice.lend([])
	var pulls := [20, 40, 140]   # frames for 20 cm: a quick pull, and two calm ones, down to 0.1 m/s
	for turn in 4:
		if turn == 1:
			_lend(voice, 3)
		await _take(hand, card)
		_check(card.holder == hand and clock.is_physics_processing(), "a hand takes the card (%d)" % turn)
		await _go(hand, hand.global_position + Vector3(0.25, 0.05, 0))
		_heard.clear()
		var stamped: int = clock.stamped
		# The hand tips the card level, its end to the clock, and pushes it at the slot.
		hand.global_basis = Basis(Vector3.BACK, -PI / 2) * hand.global_basis
		await _frames(12)
		for i in 3:
			await _go(hand, hand.global_position + slot + Vector3(0.20, 0, 0) - card.body.global_transform * card.box.get_center())
			await _frames(6)
		_check(not clock.inside, "in front of the slot it is still in the hand (%s from it)" % clock._end())
		await _go(hand, hand.global_position + Vector3(-0.12, 0, 0))
		await _until(func() -> bool: return clock.stamped > stamped, 1.0)
		_check(clock.inside and card.holder == null and clock.stamped == stamped + 1 and _heard == ["vcr_latch"], "pushed in, the clock draws it in and stamps it, heard %s" % [_heard])
		var end: Vector3 = clock._end()
		_check(absf(end.x + clock.DEEP) < 0.003 and absf(end.y) < 0.003 and absf(end.z) < 0.003 and card.body.freeze, "its end is in the slot, and the rest sticks out to be taken")
		_squeezing[hand] = false
		if turn == 0:
			_check(not voice.talking(), "without episodes that is all")
		else:
			_check(voice.talking() and not voice.player.playing and await _begins(voice, turn), "then the shift begins (%d)" % turn)
		hand.global_basis = Basis.IDENTITY
		await _frames(6)
		if turn == 3:
			break
		await _take(hand, card)
		var line := clock._end() as Vector3
		var off := 0.0   # how far the clock pushes the card aside
		for i in pulls[turn]:
			await _go(hand, hand.global_position + Vector3(0.2 / pulls[turn], 0, 0), 1)
			var out: Vector3 = clock._end()
			off = maxf(off, Vector2(out.y - line.y, out.z - line.z).length())
		_check(off < 0.01, "it comes straight out of the slot (%.1f cm aside)" % (off * 100.0))
		_check(card.holder == hand and not clock.inside and clock.stamped == stamped + 1 and not voice.talking() and await _quiet(voice),
				"pulled out in %.1f s, it stays out and the song stops" % (pulls[turn] / 72.0))
		_check(clock._clear and clock._case.all(func(solid: Node) -> bool: return solid not in card.body.get_collision_exceptions()), "and the clock is solid to it again")
		await _go(hand, hand.global_position + rack - card.body.global_position)
		_squeezing[hand] = false
		await _frames(4)
	var block: String = _app.lots[_app.index.plant].block
	_check(voice.talking(), "it still sings")
	_app.grid.set_power(block, false)
	_check(not voice.talking() and await _quiet(voice), "a power cut ends the song")
	_app.grid.set_power(block, true)
	voice.say(0.0)
	_app.tidy()
	_check(not clock.inside and not voice.talking() and await _quiet(voice) and card.body.global_position.distance_to(rack) < 0.01, "tidying silences it and puts the card back in the rack")


# The can on the table in the break room opens in one hand, and somebody remarks on it.
func _can() -> void:
	var can := _behaviour("soda_can", "plant")
	_check(can != null, "a can that can be opened stands in the plant")
	if can == null:
		return
	var remark: ShowVoice = _app.house.get_node("voice kitchen cola").get_meta("voice")
	var carried: Carried = can.carried
	var hand: XRController3D = _app.player.right
	var home := carried.body.global_position
	_app.player.spawn(Vector3(home.x + 0.6, _app.lots[_app.index.plant].entry.y, home.z), PI / 2)
	await _frames(30)
	_lend(remark, 1)
	await _take(hand, carried)
	_check(carried.holder == hand and can.sealed and not can.vessel.is_processing(), "a hand takes it, still shut")
	await _pull(hand, true)
	await _pull(hand, false)
	_check(not can.sealed and remark.talking() and not remark.player.playing, "the trigger opens it: the fizz first")
	_check(await _begins(remark, 1), "then the remark")
	_squeezing[hand] = false
	await _frames(3)
	_app.tidy()
	_check(can.sealed and not remark.talking() and await _quiet(remark), "tidying shuts it again")
	remark.lend([])
