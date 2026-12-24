# The things in town that answer with a moment from the owner's episodes: the shop's till and its frozen drink
# machine, the plant's console and vending machine, the love tester at Moe's, the founder's monument, the pulpit and
# the hymn sheet of the organ. It lends each of them the project's one short test clip, so it runs the same with and
# without clips of your own.
# --headless --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/show_voices.gd
extends Node

const ShowVoice := preload("res://lib/show_voice.gd")
const Plate := preload("res://town/touch_plate.gd")
const Nave := preload("res://town/opening/nave.gd")
const CLIP := "res://tests/media/clips/tv-room/phone/1.ogg"   # 0.6 s

var _app: Node
var _checks := 0
var _failures := 0
var _own_clips := false   # this PC has clips for the organ
var _heard: Array[String] = []   # what Sounds.play played, by file


func run(app: Node) -> void:
	_app = app
	_own_clips = app.organ.singing.has_clips()
	get_tree().node_added.connect(func(node: Node) -> void:
		if node is AudioStreamPlayer3D and node.stream:
			_heard.append(node.stream.resource_path.get_file()))
	await _frames(20)
	await _till()
	await _full_cup()
	await _console()
	await _vending()
	await _love_tester()
	await _monument()
	await _pulpit()
	await _organ()
	print("SHOW VOICES TOTAL ", "FAIL" if _failures else "PASS", " checks=", _checks, " failures=", _failures)
	get_tree().quit(1 if _failures else 0)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


# Sounds last as long here as anywhere, however fast the frames go.
func _until(ok: Callable, seconds := 12.0) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while not ok.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	return ok.call()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
	print("SHOW VOICES ", "PASS " if ok else "FAIL ", label)


func _lend(voice: ShowVoice, count: int) -> void:
	var clips := []
	for i in count:
		clips.append(CLIP)
	voice.lend(clips)


func _sounded(sound: String) -> int:
	return _heard.filter(func(file: String) -> bool: return file.begins_with(sound)).size()


func _begins(voice: ShowVoice, number: int) -> bool:
	return await _until(func() -> bool: return voice.player.playing and voice.talking() and not voice.is_processing()) and voice.number == number


func _quiet(voice: ShowVoice) -> bool:
	return await _until(func() -> bool: return not voice.talking() and not voice.player.playing)


func _tidy_silences(voice: ShowVoice, start: Callable, label: String) -> void:
	await start.call()
	_check(voice.talking(), label + " talks before tidying")
	_app.tidy()
	_check(not voice.talking() and await _quiet(voice) and voice.number == 0, label + " falls silent and starts again from the first")


func _till() -> void:
	var till = _app.get_node("Groceries/Register")
	var drawer: Slide = till.drawer
	var clerk: ShowVoice = till.clerk
	var block: String = _app.lots[_app.index.kwik].block
	var cash := func() -> void: till._keys[11].press()
	var shut := func() -> void:
		drawer.set_offset(.018)
		await _until(func() -> bool: return drawer.body.freeze)
	_app.player.spawn(Vector3(103.13, -.34, 1.944), PI / 2)
	await _frames(20)
	clerk.lend([])
	cash.call()
	await _frames(35)
	_check(drawer.offset() > .19 and not clerk.talking(), "without clips the drawer opens and nobody speaks")
	await shut.call()
	_lend(clerk, 3)
	till._keys[3].press()
	_check(not clerk.talking(), "a figure is not a sale")
	cash.call()
	_check(clerk.talking() and not clerk.player.playing, "the drawer rings first")
	_check(await _begins(clerk, 1) and drawer.offset() > .19, "then the clerk speaks")
	cash.call()
	_check(clerk.number == 1 and not clerk.is_processing(), "CASH with the drawer out does not start another")
	await shut.call()
	_check(not clerk.talking() and await _quiet(clerk), "the shut drawer ends it")
	cash.call()
	_check(await _begins(clerk, 2), "the next sale brings the next line")
	_check(await _quiet(clerk) and clerk.number == 2, "...which ends by itself")
	await shut.call()
	_app.grid.set_power(block, false)
	cash.call()
	_check(not clerk.talking() and drawer.body.freeze, "no power, no sale")
	_app.grid.set_power(block, true)
	await _tidy_silences(clerk, cash, "the clerk")


# A mug under the spout, filled by the valve itself.
func _fill(valve: Node3D, mug: Vessel) -> void:
	mug.body.global_position += valve.to_global(Vector3(0, .042, valve.SPOUT.z)) - mug.global_position
	await _until(func() -> bool: return mug.water > mug.holds * valve.STOP - .000002)
	await _frames(4)


func _full_cup() -> void:
	var machine = _app.get_node("Slush")
	var valve = machine.get_node("Grape")
	var voice: ShowVoice = machine.voice
	var block: String = _app.lots[_app.index.kwik].block
	var mugs: Array[Vessel] = []
	for title in ["coffee station mug 1", "coffee station mug 2", "counter coffee mug"]:
		for child in _app.house.get_node("kwik/" + title).get_children():
			if child is Vessel and child.body is RigidBody3D:
				mugs.append(child)
	_app.player.spawn(Vector3(101.17, -.34, -1.85), -PI / 2)
	await _frames(20)
	voice.lend([])
	await _fill(valve, mugs[0])
	_check(mugs[0].water > .1 and not voice.talking(), "without clips a cup fills, and nobody speaks")
	mugs[0].body.global_position += valve.global_basis.z * .3
	await _frames(8)
	_lend(voice, 2)
	await _fill(valve, mugs[1])
	_check(voice.talking() and not voice.player.playing and not valve._stream.visible, "a full cup: the paddle springs back first")
	_check(await _begins(voice, 1) and await _quiet(voice), "then somebody speaks")
	mugs[1].body.global_position += valve.global_basis.z * .3
	await _frames(8)
	await _fill(valve, mugs[2])
	_check(mugs[2].water > .1 and not voice.talking(), "the next cup is only a cup")
	voice.rewind()
	_app.grid.set_power(block, false)
	valve.filled.emit()
	_check(not voice.talking(), "without power nobody speaks")
	_app.grid.set_power(block, true)
	await _tidy_silences(voice, valve.filled.emit, "the full cup")


# A fingertip goes into a key and leaves again.
func _finger(button: PushButton) -> void:
	var out := button._out_at()
	for away: float in [.2, .12, .06, .02, 0.0, -button.travel - .002, .05]:
		var tip := out - button._into * (button._face + away)
		PushButton.fake_tips = [[tip, tip]]
		await _frames(2)
	PushButton.fake_tips = []


func _vending() -> void:
	var vendor = _app.get_node("Turbine hall/Vending machine")
	var voice: ShowVoice = vendor.voice
	var block: String = _app.lots[_app.index.plant].block
	var dark := func() -> bool: return vendor.lit == -1 and vendor._works.is_stopped()
	_check(vendor.buttons.size() == 3 and not vendor.buttons[0].can_process(), "the vending machine's keys sleep while you are elsewhere")
	var here: Vector3 = vendor.to_global(Vector3(-.3, 0, 1.6))
	_app.player.spawn(Vector3(here.x, _app.lots[_app.index.plant].entry.y, here.z), -PI / 2)
	await _frames(20)
	_check(vendor.buttons[0].can_process(), "...and wake when you stand there")
	voice.lend([])
	_heard.clear()
	for i in 3:
		await _finger(vendor.buttons[i])
		_check(vendor.lit == i and vendor.buttons.filter(func(b: PushButton) -> bool: return b.part.material_override != null) == [vendor.buttons[i]]
				and not voice.talking(), "without clips key %d lights up" % i)
	_check(_sounded("vending_key") == 3 and vendor._motor.playing, "each key clicks and the motor turns, heard %s" % [_heard])
	_check(await _until(dark), "it runs down, and the light goes out")
	_lend(voice, 2)
	await _finger(vendor.buttons[1])
	_check(vendor.lit == 1 and voice.talking() and not voice.player.playing, "with them the machine works first")
	_check(await _begins(voice, 1) and dark.call(), "then somebody has trouble with it")
	await _finger(vendor.buttons[0])
	_check(not voice.talking() and dark.call() and await _quiet(voice), "a press while they talk only ends it")
	await _finger(vendor.buttons[0])
	_check(await _begins(voice, 2) and await _quiet(voice), "the next brings the next")
	await _finger(vendor.buttons[2])
	_check(vendor.lit == 2 and not voice.talking(), "after the last, it is only a machine for a while")
	await _until(dark)
	voice.rewind()
	_app.grid.set_power(block, false)
	await _finger(vendor.buttons[0])
	_check(dark.call() and not voice.talking(), "without power a key does nothing")
	_app.grid.set_power(block, true)
	await _finger(vendor.buttons[0])
	_check(vendor._motor.playing, "with it the motor turns")
	_app.grid.set_power(block, false)
	_check(dark.call() and not vendor._motor.playing and not voice.talking(), "a power cut stops the machine and the voice")
	_app.grid.set_power(block, true)
	await _tidy_silences(voice, _finger.bind(vendor.buttons[2]), "the vending machine")
	_check(dark.call(), "...and it is dark")


# How it works is in tests/test_moes.gd. This is the town's power.
func _love_tester() -> void:
	var machine = _app.house.get_node("moes/love tester").get_meta("behaviour")
	var voice: ShowVoice = machine.voice
	var block: String = _app.lots[_app.index.moes].block
	var here: Vector3 = machine.to_global(Vector3(0, 0, .95))
	_app.player.spawn(Vector3(here.x, _app.lots[_app.index.moes].entry.y, here.z), machine.global_rotation.y)
	await _frames(20)
	var test := func() -> void:
		machine._squeeze(_app.player.right)
		await _frames(322)
		machine._let_go(_app.player.right)
	_lend(voice, 2)
	_app.grid.set_power(block, false)
	await test.call()
	_check(machine.judged == 0 and not voice.talking(), "without power the love tester is dark")
	_app.grid.set_power(block, true)
	_heard.clear()
	machine._squeeze(_app.player.right)
	machine._goal = machine.HOT
	await _frames(400)
	machine._let_go(_app.player.right)
	_check(_sounded("tester_relay") > 8 and _sounded("tester_bell") == 3, "a relay for every lamp, and three strokes on the bell, heard %s" % [_heard])
	voice.tidy()
	machine.judged = 0
	await test.call()
	_check(machine.judged == 1 and voice.talking() and not voice.player.playing, "with it there is a verdict, and the bell first")
	_check(await _begins(voice, 1), "then it speaks")
	_app.grid.set_power(block, false)
	_check(not voice.talking() and await _quiet(voice) and machine.verdict == -1, "a power cut ends that")
	_app.grid.set_power(block, true)
	await _tidy_silences(voice, test, "the love tester")


func _console() -> void:
	var board = _app.console
	var buttons := {}
	for node in get_tree().get_nodes_in_group(PushButton.GROUP):
		if node is PushButton and node.part and node.part.name in board.BUTTONS:
			buttons[board.BUTTONS.find(node.part.name)] = node
	var talking := func() -> Array: return board.LINES.filter(func(line: String) -> bool: return board.voices[line].talking())
	for voice: ShowVoice in board.voices.values():
		voice.lend([])
	board.picks = Vector3i(2, 2, 2)
	for i in 4:
		buttons[i].press()
	_check(talking.call().is_empty(), "without clips the console only beeps")
	for line: String in board.LINES:
		_lend(board.voices[line], 1 if line == "start" else 2)
	buttons[0].press()
	_check(talking.call() == ["start"] and not board.voices.start.player.playing, "the first START: its click, then the voice")
	_check(await _begins(board.voices.start, 1), "...soon after")
	board.picks = Vector3i(2, 2, 2)
	for turn in [1, 2]:
		buttons[0].press()
		_check(talking.call() == ["wrong"] and await _begins(board.voices.wrong, turn), "wrong try %d has its own clip, and only that is heard" % turn)
	buttons[3].press()
	_check(talking.call() == ["hint"], "the lever gives a hint")
	buttons[1].press()
	_check(talking.call() == ["vent"] and await _begins(board.voices.vent, 1), "VENT")
	buttons[2].press()
	_check(talking.call().is_empty(), "the red button stops the one that talks")
	board.picks = board.ROUNDS[board.round_number]
	buttons[0].press()
	_check(board.won and talking.call() == ["win"] and await _begins(board.voices.win, 1), "a win has its own")
	_app.grid.set_power(board._district, false)
	_check(talking.call().is_empty(), "a power cut silences it")
	buttons[1].press()
	_check(talking.call().is_empty(), "...and so does it stay")
	_app.grid.set_power(board._district, true)
	await _tidy_silences(board.voices.vent, buttons[1].press, "the console")


# A fingertip put on a plate and drawn back again, `over` metres across it on the way.
func _touch(plate: Plate, over := 0.0) -> void:
	for step in 6:
		var tip := plate.to_global(Vector3(-over * .5 + over * step / 5.0, 0, -.01))
		PushButton.fake_tips = [[tip, tip]]
		await _frames(3)
	var away := plate.to_global(Vector3(0, 0, .3))
	PushButton.fake_tips = [[away, away]]
	await _frames(3)
	PushButton.fake_tips = []
	await _frames(2)


# What every touched thing does: play, stop, take turns, and nothing at all without clips, unless it sounds by itself.
func _touched(plate: Plate, voice: ShowVoice, label: String) -> void:
	_check(plate.can_process(), label + " is awake while you stand there")
	voice.lend([])
	var heard := [0]
	var count := func(): heard[0] += 1
	plate.touched.connect(count)
	await _touch(plate)
	_check(heard[0] == int(plate.sounds) and not voice.talking() and plate.face.takeable(_app.player.right) == plate.sounds,
			label + (" is felt and heard without clips, but says nothing" if plate.sounds else " does not answer without clips"))
	heard[0] = 0
	_lend(voice, 2)
	await _touch(plate, .15)
	_check(heard[0] == 1 and voice.talking(), label + ": a hand sliding over it is one touch")
	_check(await _begins(voice, 1), label + " speaks")
	await _touch(plate)
	_check(not voice.talking() and await _quiet(voice), label + ": a second touch ends it")
	await _touch(plate)
	_check(await _begins(voice, 2), label + " has the next one ready")
	_check(await _quiet(voice), label + " comes to its end")
	plate.touched.disconnect(count)
	await _tidy_silences(voice, _touch.bind(plate), label)


# The flat game: look at it, then the left button (a squeeze) or Q (a fingertip).
func _desktop(plate: Plate, voice: ShowVoice, label: String) -> void:
	_app.player.head.look_at(plate.global_position)
	await _frames(4)
	for way in ["left button", "Q"]:
		for down in [true, false]:
			if way == "Q":
				var key := InputEventKey.new()
				key.keycode = KEY_Q
				key.physical_keycode = KEY_Q
				key.pressed = down
				_app.travel._input(key)
			else:
				var button := InputEventMouseButton.new()
				button.button_index = MOUSE_BUTTON_LEFT
				button.pressed = down
				_app.travel._input(button)
			await _frames(14)
		_check(voice.talking(), label + " answers the %s from where you stand" % way)
		voice.tidy()
		await _quiet(voice)


func _monument() -> void:
	var square = _app.get_node("Town square")
	var south: Vector3 = square.CENTER
	_app.player.spawn(south + Vector3(0, 0, 2.0), 0)
	await _frames(20)
	_check(not square.tablets.motto.can_process(), "the far side of the monument sleeps")
	_heard.clear()
	await _touched(square.tablets.statue, square.voices.statue, "the front tablet")
	_check(_sounded("monument_palm") == 5, "a palm on the stone at every touch, heard %s" % [_heard])
	await _desktop(square.tablets.statue, square.voices.statue, "the front tablet")
	_app.player.spawn(south + Vector3(0, 0, -2.0), PI)
	await _frames(20)
	await _touched(square.tablets.motto, square.voices.motto, "the motto")
	await _desktop(square.tablets.motto, square.voices.motto, "the motto")
	_app.player.spawn(south + Vector3(0, 0, 2.0), 0)
	await _frames(20)
	await _touch(square.tablets.statue)
	_app.player.spawn(south + Vector3(0, 0, 6.0), 0)
	await _frames(4)
	_check(not square.tablets.statue.can_process() and await _begins(square.voices.statue, 1) and await _quiet(square.voices.statue), "it talks on to its end when you step back")
	square.voices.statue.say(0)
	square.voices.motto.say(0)
	_check(not square.voices.statue.talking() and square.voices.motto.talking(), "only one side talks at a time")
	square.voices.motto.stop()


func _pulpit() -> void:
	var church: Node3D = _app.get_node("Entrances/row-03")
	var nave: Nave = church.get_node("Nave")
	_check(not nave.page.can_process(), "the pulpit sleeps while you are elsewhere")
	for side: Array in [["from the nave", Vector3(0, .39, -11.95), 0.0], ["as the preacher", Vector3(0, .39, -13.45), PI]]:
		_app.player.spawn(church.to_global(side[1]), side[2])
		await _frames(20)
		await _touched(nave.page, nave.sermon, "the pulpit's book " + side[0])
		await _desktop(nave.page, nave.sermon, "the pulpit's book " + side[0])
	_check(AudioServer.get_bus_effect_count(AudioServer.get_bus_index(Nave.BUS)) > 0 and nave.sermon.player.bus == Nave.BUS, "with the church's echo")
	nave.sermon.say(0)
	_app.player.spawn(church.to_global(Vector3(.7, .08, -3.0)), 0)
	_check(await _begins(nave.sermon, 1) and not nave.page.can_process(), "it is heard from the last pews")
	_app.player.spawn(_app.destinations["row-03"], 0)
	await _frames(20)
	_check(not nave.sermon.talking(), "it ends when you walk out")


func _organ() -> void:
	var organ = _app.organ
	var singing: ShowVoice = organ.singing
	_check((organ.sheet != null) == _own_clips, "the hymn sheet is there only with something to sing")
	_app.player.spawn(organ.to_global(Vector3(-.3, 0, .55)), 0)
	await _frames(30)
	_lend(singing, 2)
	organ._hymn_sheet()
	await _frames(4)
	await _touched(organ.sheet, singing, "the hymn sheet")
	organ.sit()
	await _frames(70)
	_check(organ.at_bench(), "at the bench")
	var eye: Vector3 = _app.head.global_position
	var click := func() -> void: organ._ray(eye, eye.direction_to(organ.sheet.global_position), true)
	click.call()
	_check(await _begins(singing, 1), "a click on the sheet from the bench")
	organ.play("key", 0, 60)
	_check(not singing.talking() and organ.wind.speaking.size() == 1, "any key ends the hymn, and speaks")
	organ.release("key")
	await _quiet(singing)
	click.call()
	_check(singing.talking(), "the sheet again")
	_check(await _begins(singing, 2) and singing.player.volume_linear < .5, "the hymn cut in midway rises softly")
	_check(await _quiet(singing), "...and ends")
	click.call()
	organ._page(1)
	_check(not singing.talking(), "the stop page ends it")
	click.call()
	organ.piston(organ.MOTOR)
	_check(not singing.talking(), "without wind nobody sings")
	click.call()
	_check(not singing.talking(), "...nor begins to")
	organ.piston(organ.MOTOR)
	if organ.recital.available():
		organ._page(0)
		_check(organ.recital.active, "the recital plays")
		click.call()
		_check(not organ.recital.active and singing.talking(), "the hymn takes over from it")
		organ._page(0)
		_check(organ.recital.active and not singing.talking(), "...and it from the hymn")
		organ._page(1)
	organ._stand()
	await _frames(70)
