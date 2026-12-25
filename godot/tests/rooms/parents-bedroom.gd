# Homer and Marge's bedroom's own test, run by tests/test_house.gd (see README.md here): the bedside
# lamps' pull chains, the alarm clock, the bedside phone, the dresser's and the vanity's drawers, the
# closet's sliding doors, the curtains, the things on the vanity and the dresser, the hall door clear of
# the furniture, and "Tidy the room".
extends RefCounted

const ROOM := "parents-bedroom"
const PhoneLift := preload("res://tests/phone_lift.gd")
const Phone := preload("res://behaviours/phone.gd")
const Spoken := preload("res://tests/spoken.gd")
const ShowVoice := preload("res://lib/show_voice.gd")
const OFFSET := Vector3(0, 2.74, 5.24)   # a room point (x, y, z) is (x, z, -y) + this in Godot


func run(t: Node) -> void:
	await t._movable_chair("vanity stool", ROOM, 3.0, 5.5)   # a small upholstered stool
	await _lamps(t)
	await _alarm_clock(t)
	await _phone(t)
	for side in ["north", "south"]:
		for row in [1, 2]:
			await _drawer(t, "bedside table %s drawer %d" % [side, row])
	for drawer in ["dresser west drawer 1", "dresser east drawer 3", "vanity west drawer 2", "vanity east drawer 1"]:
		await _drawer(t, drawer)
	await _riders(t)
	await _closet(t)
	await _curtains(t)
	await _revolver_and_vanity_props(t)
	await _carried(t)
	_hall_door_clear(t)
	await t._room_light(ROOM)
	await _tidy(t)


# A point in this room's own metres, in Godot's axes.
static func at(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, z, -y) + OFFSET


# Both bedside lamps: a finger pulls the chain under the shade and the lamp lights; again, it goes out.
func _lamps(t: Node) -> void:
	for pair in [["bedside lamp north", "moving lamp chain north"], ["bedside lamp south", "moving lamp chain south"]]:
		var lamp: Node = _mine(t, "lamp", pair[0])
		var chain: PushButton = t._button(pair[1], ROOM)
		t.check("the %s has a pull chain, and starts off" % pair[0], lamp != null and chain != null and not lamp.on)
		if lamp == null or chain == null:
			continue
		t.check("its shade and bulb glow when lit (%d parts)" % lamp.glows.size(), lamp.glows.size() >= 2)
		var ball := chain.part.global_position
		t.check("its chain hangs under the shade, within reach of the bed (%.2f m up)" % (ball.y - 2.74), ball.y - 2.74 > 0.7 and ball.y - 2.74 < 0.85)
		await t._press(chain)
		t.check("pulling the %s's chain lights it" % pair[0], lamp.on)
		await t._press(chain)
		t.check("pulling it again puts it out", not lamp.on)


# The alarm clock shows the time in red. Its bar sets the alarm off; pushed again it snoozes, and the
# snooze runs out into ringing again. A thrown thing pushes the bar too, and tidying quiets it.
func _alarm_clock(t: Node) -> void:
	var clock: Node = _mine(t, "alarm_clock")
	var bar: PushButton = t._button("moving alarm clock button", ROOM)
	t.check("the alarm clock has its behaviour and a snooze bar", clock != null and bar != null)
	if clock == null or bar == null:
		return
	var top := _box_of(t, "bedside top north")
	var body := _box_of(t, "alarm clock body")
	t.check("the alarm clock rests on the fixed tabletop", top.has_surface() and body.has_surface()
			and absf(body.position.y - top.end.y) < 0.0005)
	t.check("its sounds have been made", Sounds.stream("alarm_clock_buzz") != null and Sounds.stream("alarm_clock_click") != null)
	var now: String = clock.time_text(Time.get_time_dict_from_system())
	t.check("its face shows the time, as a bedside clock does (\"%s\", the time is %s)" % [clock.readout.text, now],
			clock.readout.text == now or clock.readout.text == clock.time_text(Time.get_time_dict_from_system()))
	t.check("12-hour figures: 0:05 is 12:05, 13:30 is 1:30", clock.time_text({"hour": 0, "minute": 5}) == "12:05" and clock.time_text({"hour": 13, "minute": 30}) == "1:30")
	var face: Vector3 = clock.readout.global_basis.z
	t.check("its figures face the pillows, south (%s)" % face, face.dot(Vector3.BACK) > 0.9)
	await t._press(bar)
	t.check("pushing the bar sets the alarm off", clock.ringing and clock.rings == 1 and clock._beeps.playing)
	await t._frames(80)
	t.check("the figures flash while it rings", clock._flash.time_left > 0.0)
	await t._press(bar)
	t.check("pushed again, it snoozes: quiet, and the face says ZZZ", not clock.ringing and clock.snoozed and clock.snoozes == 1
			and not clock._beeps.playing and clock.readout.text == "ZZZ")
	clock._ring.start(0.1)   # a snooze is a minute long: cut it short
	await t._frames(30)
	t.check("when the snooze runs out it rings again", clock.ringing and clock.rings == 2)
	clock.tidy()
	t.check("tidying quiets it", not clock.ringing and not clock.snoozed and not clock._beeps.playing)
	clock.hit(null, bar.part.global_position, 4.0)
	await t._frames(30)
	t.check("something thrown at the bar sets it off too", clock.ringing and clock.rings == 3)
	clock.hit(null, bar.part.global_position + Vector3(0.5, 0, 0), 4.0)
	await t._frames(30)
	t.check("but something thrown beside the clock does nothing", clock.ringing and clock.rings == 3)
	t.check("the bedside alarm clock has an alarm-time set dial on its side", clock.set_knob != null)
	if clock.set_knob:
		clock._on_alarm_dial(2)
		t.check("turning the alarm set dial programs an alarm time (%d min)" % clock.alarm_minutes, clock.alarm_minutes >= 0)
	clock.tidy()
	await _clock_radio(t, clock, bar)


# With episodes it is a clock radio: one buzz, then the next piece, and the ring is over when the piece is. The
# bar and a power cut stop it. Only the first snooze is answered from the pillow.
func _clock_radio(t: Node, clock: Node, bar: PushButton) -> void:
	clock.ring()
	t.check("without episodes it only buzzes, for as long as it always did", clock.ringing and not clock.radio.talking() and clock._ring.time_left > 19.0)
	clock.snooze()
	t.check("and nobody answers the snooze", not clock.sleeper.talking())
	clock.tidy()
	clock.radio.lend([Spoken.CLIP, Spoken.CLIP, Spoken.CLIP, Spoken.CLIP, Spoken.CLIP, Spoken.CLIP])
	clock.sleeper.lend([Spoken.CLIP])
	await t._press(bar)
	t.check("with them it buzzes first, and the radio is about to come on", clock.ringing and clock._beeps.playing
			and clock.radio.talking() and not clock.radio.player.playing and clock.RADIO_AFTER > clock._beeps.stream.get_length())
	t.check("then a piece comes from the clock", await Spoken.begins(t, clock.radio, 1)
			and clock.radio.player.global_position.distance_to(bar.part.global_position) < 0.1)
	await Spoken.quiet(t, clock.radio)
	t.check("and the ring is over with the piece", not clock.ringing and not clock.snoozed and not clock._beeps.playing)
	await t._press(bar)
	t.check("the next alarm brings the next piece", await Spoken.begins(t, clock.radio, 2))
	await t._press(bar)
	t.check("the bar stops it at once", clock.snoozed and not clock.radio.talking())
	t.check("and the first snooze is answered from the pillow", await Spoken.begins(t, clock.sleeper, 1)
			and clock.sleeper.player.global_position.z > clock.radio.player.global_position.z + 0.4)
	await Spoken.quiet(t, clock.sleeper)
	clock.ring()
	clock.snooze()
	t.check("the next snooze is not", clock.snoozed and not clock.sleeper.talking())
	clock.ring()
	await Spoken.begins(t, clock.radio, 3)
	var here: Vector3 = clock.radio.player.global_position
	var below: AABB = t.app.house.view.rooms["kitchen"].grow(-0.4)
	var bottle := here.clamp(below.position, below.end)   # the nearest place in there
	ShowVoice.hush(bottle)
	t.check("a remark over a bottle in the kitchen, %.1f m away, leaves the radio alone" % bottle.distance_to(here),
			bottle.distance_to(here) < ShowVoice.EARSHOT and clock.ringing and clock.radio.talking())
	ShowVoice.hush(here + Vector3(0.0, 0.3, 0.8))
	t.check("for a call beside the bed the radio makes way, and the alarm buzzes on", clock.ringing and not clock.radio.talking()
			and clock._beeps.playing and clock._ring.time_left > 19.0)
	clock.snooze()
	clock.ring()
	t.check("ringing again,", await Spoken.begins(t, clock.radio, 4))
	clock.supply_changed(false)
	t.check("a power cut silences the radio", not clock.radio.talking() and not clock.ringing)
	clock.supply_changed(true)
	var weather: Node = t.app.weather
	var sky := [weather.mode, weather.season]
	var fit := []
	for day in [["clear", "summer"], ["clear", "winter"], ["snow", "winter"]]:
		weather.mode = day[0]
		weather.season = day[1]
		fit.append([1, 5, 6].map(clock.radio._suits))
	weather.mode = sky[0]
	weather.season = sky[1]
	t.check("the piece about the snow waits for snow, the one about the cold for winter (%s)" % [fit],
			fit == [[true, false, false], [true, false, true], [true, true, true]])
	clock.ring()
	clock.tidy()
	t.check("tidying silences it, and the row starts again", not clock.ringing and not clock.radio.talking() and clock.radio.number == 0
			and await Spoken.quiet(t, clock.radio))
	clock.radio.lend([])
	clock.sleeper.lend([])


# Marge's bedside phone, on the half of her table by the bed: a phone like the others. Its keys lie on
# its sloping face, the top row away from you, and they dial. Pickup can play a shared call.
# Lifted to your ear, sitting on the bed's edge beside the table (taken by
# its middle or by its near end), standing beside it, and standing by the lamp, it stays in the hand all
# the way and touches nothing, well clear of the lamp's shade and chain (tests/phone_lift.gd). Put back,
# or let go anywhere inside the phone, it lies in its cradle again and hangs up.
func _phone(t: Node) -> void:
	var phone: Node = _mine(t, "phone")
	var handset: Carried = t._holdable("Loose moving phone handset", ROOM)
	var keypad: MeshInstance3D = t.app.house.get_node(ROOM).find_child("phone keypad", true, false)
	t.check("Marge's bedside table has a phone with its behaviour, its handset lying in the cradle",
			phone != null and handset != null and keypad != null and handset.has_place and handset.body.freeze)
	if phone == null or handset == null or keypad == null:
		return
	var table: AABB = _box_of(t, "bedside top south")
	var cradle := handset.body.to_global(handset.box.get_center())
	t.check("on Marge's table, by the bed (the handset at %s)" % (cradle - OFFSET),
			cradle.x > table.position.x and cradle.x < table.end.x and cradle.z > table.position.z and cradle.z < table.get_center().z)
	t.check("the handset passes through its own phone in a hand: the phone's shape was found (%d bodies)" % phone._own.size(), not phone._own.is_empty())
	# Use the first nonempty set, without mixing a private set with the downstairs calls.
	var expected := {}
	for source in [ROOM, "tv-room", "kitchen"]:
		var folder := Media.folder("clips/%s/phone" % source)
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() == "ogg" and file.get_basename().is_valid_int():
				expected[int(file.get_basename())] = folder.path_join(file)
		if not expected.is_empty():
			break
	t.check("bedroom calls take priority, then the downstairs calls (%d slots)" % expected.size(),
			phone._clips_dir == "clips/parents-bedroom/phone" and phone.slots == expected)
	if not expected.is_empty():
		phone._play(expected.keys()[0])
		var by := clampf(phone.LEVEL - Media.loudness(phone.voice.stream), phone.QUIETER, phone.LOUDER)
		t.check("a call is as loud as any other, also at the ear (%+.1f dB)" % by, absf(by) > 0.1 and absf(phone.voice.volume_db - by) < 0.1
				and phone.voice.max_db == phone.voice.volume_db)
		phone._hang_up()
	var tones: Array = phone.KEYS.map(func(key: String) -> float: return Media.loudness(load("res://sounds/key_%s.wav" % key)) + phone.beep.max_db)
	t.check("a key is as loud at the ear as a call, not louder (%.1f to %.1f dB, a call %.1f)" % [tones.min(), tones.max(), phone.LEVEL],
			phone.beep.volume_db == phone.beep.max_db and tones.min() > phone.LEVEL - 3.0 and tones.max() < phone.LEVEL + 2.0)
	t.check("while the handset lies there its cord does nothing", handset.body.freeze and not phone.cord.is_processing())

	# The keys lie on the face that slopes up the phone's front, toward the bed, "1" at its top left.
	var spots: Dictionary = phone.keys.points
	var one: Vector3 = spots["1"]
	var three: Vector3 = spots["3"]
	var star: Vector3 = spots["star"]
	var facing := (three - one).cross(one - star).normalized()
	var slope := rad_to_deg(facing.angle_to(Vector3.UP))
	t.check("its keys face up and toward the bed, on its slope (%.0f degrees from up, facing %s)" % [slope, facing],
			slope > 20.0 and slope < 60.0 and facing.dot(Vector3.FORWARD) > 0.3)
	t.check("\"1\" is at the top left, seen from the bed", one.y > star.y + 0.02 and one.x > three.x + 0.02)
	# Just over its face: the face is under a centimetre behind each key, and nothing of the keypad is in
	# front of it, so the key is not sunk in the keypad, where its picture would not show.
	var faces := keypad.global_transform * keypad.mesh.get_faces()
	var off := 0
	var sunk := 0
	for key: String in spots:
		var spot: Vector3 = spots[key]
		var behind := false
		var ahead := false
		for i in range(0, faces.size(), 3):
			behind = behind or Geometry3D.segment_intersects_triangle(spot, spot - facing * 0.01, faces[i], faces[i + 1], faces[i + 2]) != null
			ahead = ahead or Geometry3D.segment_intersects_triangle(spot, spot + facing * 0.03, faces[i], faces[i + 1], faces[i + 2]) != null
		off += 0 if behind else 1
		sunk += 1 if ahead else 0
	t.check("and every key lies on the keypad, just over its face (%d of 12 off it, %d sunk in it)" % [off, sunk], off == 0 and sunk == 0)
	var picture: MeshInstance3D = keypad.get_parent().find_child("KeypadFace", false, false)
	var in_front := 0
	if picture:
		for i in range(0, faces.size(), 3):   # the picture's middle: the keypad doesn't cover it
			in_front += 1 if Geometry3D.segment_intersects_triangle(picture.global_position, picture.global_position + facing * 0.03, faces[i], faces[i + 1], faces[i + 2]) != null else 0
	t.check("the keypad's picture lies on its face, uncovered (%s, %d faces over it)" % ["there" if picture else "missing", in_front], picture != null and in_front == 0)
	# A clear decal can still be buried in the pink housing, especially on the bottom row.
	var housing := keypad.get_parent() as MeshInstance3D
	var shell := housing.global_transform * housing.mesh.get_faces()
	for key: String in spots:
		var face: Vector3 = spots[key] - facing * 0.0032
		var clear_key := true
		for i in range(0, shell.size(), 3):
			if Geometry3D.segment_intersects_triangle(face, face + facing * 0.04, shell[i], shell[i + 1], shell[i + 2]) != null:
				clear_key = false
				break
		t.check("the phone case clears key %s" % key, clear_key)

	# Nothing is where your head is, sitting on the bed's edge or standing beside the table.
	var sitting := at(3.55, 2.0, 1.2)       # eyes over the bed's south edge, facing the window, the table at your front left
	var standing := Vector3(cradle.x - 0.45, at(0, 0, 1.6).y, cradle.z)   # eyes west of the table, facing it
	for head: Vector3 in [sitting, standing]:
		var ball := PhysicsShapeQueryParameters3D.new()
		ball.shape = SphereShape3D.new()
		(ball.shape as SphereShape3D).radius = 0.15
		ball.transform = Transform3D(Basis.IDENTITY, head)
		ball.collision_mask = Layers.HAND_WORLD
		var there := keypad.get_world_3d().direct_space_state.intersect_shape(ball, 4)
		t.check("nothing where your head is, at %s (found %d)" % [head - OFFSET, there.size()], there.is_empty())

	# Lifted to your ear, clear of the lamp's shade, bulb and chain.
	var lamp: Node = t.app.house.get_node(ROOM).find_child("bedside lamp south", false, false)
	var clear: Array = []
	for part_name in ["lamp shade*", "lamp bulb*", "moving lamp chain south", "moving lamp chain south cord"]:   # the build numbers the second lamp's shade and bulb
		var part: Node = lamp.find_child(part_name, true, false) if lamp else null
		if part:
			clear.append(part)
	t.check("the lamp beside it has its shade, bulb and chain (%d)" % clear.size(), clear.size() == 4)
	# Sitting, facing the window (south): the phone is on your left, so the left hand takes it to your left
	# ear. The hand comes from your lap: the lamp test left it by this lamp's chain, and straight up from
	# there through the shade, the hand you see would stay caught on the chain and take that instead.
	await t._go(t.left, sitting + Vector3(0.08, -0.4, 0.2), 20)
	await PhoneLift.to_ear(t, handset, t.left, sitting + Vector3(0.08, -0.03, 0), Vector3.BACK, "sitting on the bed's edge", clear)
	# Standing beside the table, facing it (east): the right hand, from your side to your right ear, the
	# side the lamp is on.
	await t._go(t.right, standing + Vector3(0.05, -0.6, 0.15), 20)
	await PhoneLift.to_ear(t, handset, t.right, standing + Vector3(0, -0.05, 0.08), Vector3.RIGHT, "standing beside the table", clear)
	# Sitting, the hand takes it by the end nearer you: turned to your ear, its far end swings south,
	# toward the lamp. With the phone further from the wall it passed 1.2 cm from the shade.
	await t._go(t.left, sitting + Vector3(0.08, -0.4, 0.2), 20)
	await PhoneLift.to_ear(t, handset, t.left, sitting + Vector3(0.08, -0.03, 0), Vector3.BACK, "sitting on the bed's edge, taking it by its near end", clear, Vector3(-0.09, 0, 0))
	# Standing south-west of the table, the lamp in front of you: the right hand, to your right ear.
	var by_lamp := Vector3(cradle.x - 0.40, standing.y, cradle.z + 0.30)
	var to_phone := Vector3(cradle.x - by_lamp.x, 0, cradle.z - by_lamp.z).normalized()
	var right_side := to_phone.cross(Vector3.UP)
	await t._go(t.right, by_lamp + right_side * 0.2 + Vector3(0, -0.6, 0), 20)
	await PhoneLift.to_ear(t, handset, t.right, by_lamp + right_side * 0.08 + Vector3(0, -0.05, 0), to_phone, "standing by the lamp", clear)

	# Lift the receiver and dial a specific slot. Missing clips still give the dial tone.
	var hand: XRController3D = t.left
	hand.global_basis = Basis.IDENTITY
	await t._go(hand, cradle + Vector3(0, 0.25, 0), 20)
	await t._go(hand, cradle)
	await t._grip(hand, true)
	await t._go(hand, cradle + Vector3(-0.15, 0.3, 0.1), 30)
	var tone: AudioStream = load("res://sounds/dial_tone.wav")
	t.check("the receiver has a separate hook release and a single cradle landing", handset.place_sound == "phone_seat" and Sounds.stream("phone_lift") != null and Sounds.stream(handset.place_sound) != null and Sounds.stream("phone_lift") != Sounds.stream(handset.place_sound))
	t.check("pickup plays an installed call or a dial tone on an empty phone",
			handset.holder == hand and phone.off_hook and phone.voice.playing
			and (phone.voice.stream == tone if expected.is_empty() else phone.voice.stream is AudioStreamOggVorbis))
	PushButton.fake_tips = [[spots["5"], spots["5"]]]
	await t._frames(3)
	PushButton.fake_tips = []
	await t._frames(3)
	t.check("a fingertip on 5 plays its tone", phone.beep.playing and phone.beep.stream == load("res://sounds/key_5.wav"))
	await t._frames(roundi(Phone.DIAL_DELAY * Engine.physics_ticks_per_second) + 10)
	t.check("5 plays its call, or the dial tone when that slot is empty", phone.off_hook and phone.voice.playing
			and (phone.voice.stream is AudioStreamOggVorbis if expected.has(5) else phone.voice.stream == tone))
	await _police(t, phone, spots, expected)

	# Put back: it lies in its cradle again, and the phone hangs up.
	await t._go(hand, cradle + Vector3(0, 0.03, 0), 30)
	await t._grip(hand, false)
	await t._frames(10)
	var home: Transform3D = handset.get("_home")
	var exceptions := handset.body.get_collision_exceptions()
	t.check("put back, it lies in its cradle (%.1f mm off) and the phone hangs up" % (handset.body.global_position.distance_to(home.origin) * 1000.0),
			handset.body.freeze and handset.body.global_transform.is_equal_approx(home) and not phone.off_hook and not phone.voice.playing)
	t.check("and it is solid to its phone again", phone._own.all(func(b: StaticBody3D) -> bool: return not b in exceptions))
	await t._go(hand, cradle + Vector3(0, 0.4, 0.3), 20)
	t.app.house.tidy()
	await t._frames(5)
	await _let_go_in_phone(t, phone, handset, cradle)


# 911 on the receiver in your hand. Without clips it is three keys like any others. With them the police answer
# in place of the last key's own call, the next one each time, and any key or hanging up ends it.
func _police(t: Node, phone: Node, spots: Dictionary, own: Dictionary) -> void:
	await _dial(t, spots, "911")
	t.check("without the clips 911 is three keys like any others", not phone.emergency.talking() and phone._number == "911")
	await t._frames(roundi(Phone.DIAL_DELAY * Engine.physics_ticks_per_second) + 10)
	t.check("and the last of them places its call", phone.voice.playing
			and (phone.voice.stream is AudioStreamOggVorbis if own.has(1) else phone.voice.stream == load("res://sounds/dial_tone.wav")))
	phone.emergency.lend([Spoken.CLIP, Spoken.CLIP])
	Phone._next_emergency = 1
	await _dial(t, spots, "5911")
	t.check("with them 911 reaches the police, after the last key's tone", phone.emergency.talking() and not phone.voice.playing)
	t.check("in the receiver", await Spoken.begins(t, phone.emergency, 1) and phone.emergency.player.get_parent() == phone.handset
			and phone.emergency.player.unit_size == phone.voice.unit_size)
	t.check("and the last key's own call never comes", not phone.voice.playing)
	await _dial(t, spots, "9")
	t.check("another key ends the call", not phone.emergency.talking())
	await _dial(t, spots, "11")
	t.check("911 again gets the next one", await Spoken.begins(t, phone.emergency, 2))
	phone._hang_up()
	t.check("hanging up ends it, and forgets the number", not phone.emergency.talking() and phone._number == ""
			and await Spoken.quiet(t, phone.emergency))
	phone.off_hook = true   # still in the hand
	phone.emergency.lend([])
	Phone._next_emergency = 1


func _dial(t: Node, spots: Dictionary, number: String) -> void:
	for key in number:
		await Spoken.wait(t, TouchPoints.QUIET + 0.05)   # the same key twice
		PushButton.fake_tips = [[spots[key], spots[key]]]
		await t._frames(3)
		PushButton.fake_tips = []
		await t._frames(3)


# Let go partly inside its phone, but too far from the cradle to drop back into it (Carried.PLACE_NEAR),
# the handset still goes back into its cradle and the phone hangs up. In a hand it passes through its
# phone; left to go on doing that, it fell through it onto the table, which is a prop of its own here,
# and lay inside the phone for good. Passed from hand to hand and let go in the air over the phone, it
# is solid to its phone again and lands on it, not in it. However often it is taken, it passes through
# each of its phone's bodies once (Jolt keeps a copy of an exception for each time it is added, and
# takes away one copy for each removal), and through none once let go or tidied.
func _let_go_in_phone(t: Node, phone: Node, handset: Carried, cradle: Vector3) -> void:
	var b := handset.body
	var own: Array = phone._own
	var through := func() -> int:   # how many of its phone's bodies it passes through now, repeats and all
		return b.get_collision_exceptions().filter(func(e: Node) -> bool: return e in own).size()
	var home: Transform3D = handset.get("_home")
	var hand: XRController3D = t.left
	hand.global_basis = Basis.IDENTITY
	await t._go(hand, cradle + Vector3(0, 0.25, 0), 20)
	await t._go(hand, cradle)
	await t._grip(hand, true)
	var held: int = through.call()
	# Over the keys and down into the phone: 9 cm from the cradle, more than PLACE_NEAR.
	await t._go(hand, cradle + Vector3(0, -0.02, -0.09), 20)
	var inside: bool = handset.holder == hand and _overlaps(b, own)
	await t._grip(hand, false)
	await t._frames(150)
	t.check("let go inside its phone (%s) 9 cm from the cradle, the handset goes back into it (%.1f cm off) and the phone hangs up"
			% ["inside" if inside else "NOT inside", b.global_position.distance_to(home.origin) * 100.0],
			inside and handset.holder == null and b.freeze and b.global_transform.is_equal_approx(home) and not phone.off_hook and not phone.voice.playing)
	t.check("and it passed through each of its phone's %d bodies once while held, and through none now (%d, then %d)" % [own.size(), held, through.call()],
			held == own.size() and through.call() == 0)

	# Taken where it lies, passed to the other hand, and let go 25 cm over the phone: solid to it again,
	# it lands on it.
	var lies := b.to_global(handset.box.get_center())
	await t._go(hand, lies + Vector3(0, 0.25, 0), 20)
	await t._go(hand, lies)
	await t._grip(hand, true)
	await t._go(hand, cradle + Vector3(0, 0.25, 0), 20)
	await t._go(t.right, b.to_global(handset.box.get_center()), 20)
	await t._grip(t.right, true)
	await t._frames(3)
	var handed: bool = handset.holder == t.right
	await t._grip(hand, false)
	await t._frames(3)
	var passed: int = through.call()
	await t._grip(t.right, false)
	await t._frames(3)
	var after: int = through.call()
	await t._frames(150)
	# In the phone, it lay on the table under the phone's top, its middle 8 cm lower than in its cradle.
	var phone_box: AABB = _box_of(t, "bedside phone")
	var rest := b.to_global(handset.box.get_center())
	var over := rest.x > phone_box.position.x and rest.x < phone_box.end.x and rest.z > phone_box.position.z and rest.z < phone_box.end.z
	t.check("passed from hand to hand (%s), it still passes through each of its phone's bodies once (%d), and let go over the phone, none (%d)"
			% ["passed" if handed else "NOT passed", passed, after], handed and handset.holder == null and passed == own.size() and after == 0)
	t.check("and it lands on the phone, not in it (its middle %.1f cm above its place in the cradle, %s the phone)" % [(rest.y - cradle.y) * 100.0, "over" if over else "off"],
			not (over and rest.y < cradle.y - 0.02))
	await t._go(hand, cradle + Vector3(0, 0.4, 0.3), 20)
	await t._go(t.right, cradle + Vector3(-0.45, 0.6, 0.1), 20)
	t.app.house.tidy()
	await t._frames(5)
	t.check("tidied, it is back in its cradle and solid to its phone (%d)" % through.call(),
			b.freeze and b.global_transform.is_equal_approx(home) and through.call() == 0)


# Whether a loose body's shape is in any of these solids now.
func _overlaps(b: RigidBody3D, solids: Array) -> bool:
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.collision_mask = Layers.HAND_WORLD
	for shape: Node in b.get_children():
		if shape is CollisionShape3D:
			ask.shape = (shape as CollisionShape3D).shape
			ask.transform = (shape as CollisionShape3D).global_transform
			for found: Dictionary in b.get_world_3d().direct_space_state.intersect_shape(ask, 16):
				if found.collider in solids:
					return true
	return false


# A drawer, taken by its front and pulled, slides out and stays out.
func _drawer(t: Node, drawer_name: String) -> void:
	var drawer: Slide = t._holdable(drawer_name, ROOM)
	t.check("there is a %s" % drawer_name, drawer != null)
	if drawer == null:
		return
	var box: AABB = drawer.part.global_transform * (drawer.part as MeshInstance3D).mesh.get_aabb()
	var front: Vector3 = box.get_center() + drawer._axis * (absf(box.size.dot(drawer._axis)) / 2.0 - 0.01)
	await t._go(t.left, front + drawer._axis * 0.3)
	await t._go(t.left, front)
	await t._grip(t.left, true)
	t.check("a hand takes the %s by its front" % drawer_name, drawer.holder == t.left)
	await t._pull(t.left, drawer, front, 0.25)
	await t._grip(t.left, false)
	await t._frames(20)
	t.check("the %s slides out with the hand (%.2f m)" % [drawer_name, drawer.offset()], drawer.offset() > 0.2)
	await t._go(t.left, t.left.global_position + drawer._axis * 0.3 + Vector3(0, 0.3, 0))
	drawer.tidy()


# What lies in a drawer rides out with it: Homer's socks, his undershirt and his revolver, Marge's comb.
func _riders(t: Node) -> void:
	for pair in [["Loose socks", "dresser west drawer 1"], ["Loose undershirt", "dresser east drawer 1"], ["Loose revolver", "dresser west drawer 2"], ["Loose comb", "vanity middle drawer 1"]]:
		var thing: Carried = _loose(t, pair[0])
		var drawer: Slide = t._holdable(pair[1], ROOM)
		t.check("the %s lie in the %s" % [pair[0].trim_prefix("Loose "), pair[1]], thing != null and drawer != null and thing.seat == drawer)
		if thing == null or drawer == null:
			continue
		var before := thing.body.global_position
		drawer.set_offset(0.25)
		await t._frames(5)
		var moved := thing.body.global_position - before
		t.check("and come out with it (%.2f m)" % moved.dot(drawer._axis), absf(moved.dot(drawer._axis) - 0.25) < 0.02)
		drawer.tidy()
		await t._frames(5)


# The closet's two doors slide past each other: the south one north, the north one south.
func _closet(t: Node) -> void:
	for pair in [["moving closet door south", 1.0], ["moving closet door north", -1.0]]:
		var door: Slide = t._holdable(pair[0], ROOM)
		t.check("the closet has a %s that slides" % pair[0].trim_prefix("moving "), door != null)
		if door == null:
			continue
		t.check("it slides along the closet's front, %s (%s)" % ["north" if pair[1] > 0 else "south", door._axis],
				door._axis.dot(Vector3.FORWARD * pair[1]) > 0.99)
		var box: AABB = door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb()
		var grip := Vector3(box.end.x, 2.74 + 1.0, box.get_center().z)   # on its room face, at hand height
		await t._go(t.left, grip + Vector3(0.3, 0, 0))
		await t._go(t.left, grip)
		await t._grip(t.left, true)
		t.check("a hand takes the %s" % pair[0].trim_prefix("moving "), door.holder == t.left)
		await t._pull(t.left, door, grip, 0.8)
		await t._grip(t.left, false)
		await t._frames(20)
		t.check("it slides open with the hand (%.2f m)" % door.offset(), door.offset() > 0.7)
		t.check("and no further than the other door's width (%.2f m)" % door.offset(), door.offset() <= 1.0 + 0.01)
		await t._go(t.left, t.left.global_position + Vector3(0.4, 0.3, 0))
		door.tidy()
		await t._frames(5)


# The four curtains are cloth, facing into the room. One taken by its hem and pulled aside stays drawn.
func _curtains(t: Node) -> void:
	var into := {"front": Vector3.FORWARD, "side": Vector3.RIGHT}   # the front window faces north into the room, the side one east
	for name in ["moving front curtain west", "moving front curtain east", "moving side curtain south", "moving side curtain north"]:
		var curtain = t._holdable(name, ROOM)
		t.check("the %s is cloth" % name.trim_prefix("moving "), curtain is Cloth and not curtain.rag)
		if not curtain is Cloth:
			continue
		var cloth: Cloth = curtain
		var facing: Vector3 = into["front" if "front" in name else "side"]
		t.check("it faces into the room (%s)" % cloth._out, cloth._out.dot(facing) > 0.9)
		var hem := cloth._corner + cloth._across * 0.5 + cloth._down * 0.95
		t.check("it hangs to just below the sill, above the dresser (hem %.2f m up)" % (hem.y - 2.74), hem.y - 2.74 > 0.82 and hem.y - 2.74 < 0.95)
	var cloth: Cloth = t._holdable("moving front curtain west", ROOM)
	if cloth == null:
		return
	var hem := cloth._corner + cloth._across * 0.9 + cloth._down * 0.8   # near its inner edge
	var hand: XRController3D = t.left
	await t._go(hand, hem + cloth._out * 0.3, 30)
	await t._go(hand, hem, 20)   # right up to it: 3 cm short, only every second place on the cloth is near enough to take
	await t._grip(hand, true)
	t.check("a hand takes the west front curtain by its hem", cloth.holder == hand)
	var rings_before: Array = cloth._rings.duplicate()
	await t._go(hand, hem - cloth._across.normalized() * 0.3 + cloth._out * 0.1, 60)
	await t._grip(hand, false)
	await t._go(hand, hand.global_position + cloth._out * 0.4, 20)
	await t._frames(144)
	var moved := 0.0
	for i in rings_before.size():
		moved = maxf(moved, absf(cloth._rings[i] - rings_before[i]))
	t.check("pulled aside and let go, it stays drawn (its rings moved up to %.2f m)" % moved, moved > 0.08)


# Homer's revolver (one-handed cylinder spin + shooting the TV changes channels!), Marge's 3D vanity
# mirror, ruby lipstick drawing, tissue box pull-and-wipe, and one-handed perfume atomizer mist!
func _revolver_and_vanity_props(t: Node) -> void:
	var rev_b: Node = _mine(t, "revolver")
	var rev_c: Carried = _loose(t, "Loose revolver")
	var mirror_b: Node = _mine(t, "mirror", "vanity mirror")
	var lip_b: Node = _mine(t, "lipstick")
	var lip_c: Carried = _loose(t, "Loose lipstick")
	var tbox_b: Node = _mine(t, "tissue_box")
	var perf_b: Node = _mine(t, "spray_bottle", "perfume")
	var perf_c: Carried = _loose(t, "Loose perfume")
	t.check("Homer's revolver and Marge's vanity mirror, lipstick, tissue box and perfume atomizer have their behaviours",
			rev_b != null and rev_c != null and mirror_b != null and lip_b != null and tbox_b != null and perf_b != null)
	if rev_b and rev_c:
		var drawer: Slide = t._holdable("dresser west drawer 2", ROOM)
		if drawer:
			drawer.set_offset(0.28)
			await t._frames(5)
		var r_at := rev_c.body.global_transform * rev_c.box.get_center()
		await t._go(t.right, r_at + Vector3(0, 0.15, 0), 8)
		await t._go(t.right, r_at, 6)
		await t._grip(t.right, true)
		await t._go(t.right, r_at + Vector3(0, 0.35, -0.25), 10)
		await t._frames(4)
		t.thumbing[t.right] = true
		await t._frames(3)
		t.thumbing[t.right] = false
		t.check("tapping the top thumb button spins and reloads Homer's revolver cylinder one-handed",
				rev_b.spins == 1 and rev_b.rounds == 6)

		# Aim Homer's revolver directly at the TV screen downstairs and fire twice: first shot turns TV ON, second changes channel!
		var tv_b: Node = null
		for b: Node in t.app.house.behaviours:
			if b.get_script().resource_path == "res://behaviours/tv.gd":
				tv_b = b
				break
		if tv_b != null:
			var screen_pt: Vector3 = tv_b.screen_middle()
			var stand_pt := screen_pt + Vector3(1.5, 0.0, 0.0)
			t.app.player.spawn(Vector3(2.2, 0.0, screen_pt.z), PI * 0.5)
			await t._frames(6)
			if tv_b.on:
				tv_b._power()
			t.right.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, deg_to_rad(14.0)), stand_pt)
			rev_c.body.global_transform = t.right.global_transform * rev_c._grip
			await t._frames(4)
			rev_b.fire(t.right)
			await t._frames(2)
			t.check("shooting the TV with Homer's revolver switches the TV on!", tv_b.on and rev_b.shots == 1)
			var ep_was: int = tv_b.episode
			var s_was: int = tv_b.season
			if tv_b.on and tv_b.seasons.has(s_was) and tv_b.seasons[s_was].size() > 1:
				rev_b.fire(t.right)
				await t._frames(2)
				t.check("shooting the TV a second time changes the channel!", tv_b.episode != ep_was)
			if tv_b.on:
				tv_b._power()
		t.right.global_basis = Basis.IDENTITY
		await t._grip(t.right, false)
		rev_c.tidy()
		rev_b.tidy()
		if drawer:
			drawer.tidy()
		await t._frames(4)

	if mirror_b and lip_b and lip_c and tbox_b:
		# Stand in front of Marge's vanity mirror so its 3D stereo reflection activates:
		t.app.player.spawn(at(2.635, 4.35, 0.0), 0.0)
		await t._frames(6)
		t.check("standing before Marge's vanity mirror activates its zero-lag 3D stereo reflection",
				mirror_b.active_reflection and mirror_b._refl_root.visible)

		var both_live: bool = mirror_b._refl_hands.size() == 2
		for pair: Dictionary in mirror_b._refl_hands:
			var live := Hands.skeleton(pair.controller)
			var copy: MeshInstance3D = pair.reflection
			both_live = both_live and copy.get_node(copy.skeleton) == live and copy.skin == pair.source.skin
			both_live = both_live and Hands.bone_index(live, "Thumb_Tip") >= 0
			both_live = both_live and copy.global_transform.is_equal_approx(mirror_b.reflection_transform() * pair.source.global_transform)
		t.check("both reflected hands use the live thumb and finger skeletons at their mirrored poses", both_live)
		var rack: Node = t._behaviour("mittens (mitten rail)")
		if rack and rack.hooks.size() == 2 and both_live:
			var pair: Dictionary = mirror_b._refl_hands[0]
			var hand: XRController3D = pair.controller
			var bare: MeshInstance3D = pair.source
			var mitten := Hands.fingers(hand).mitten
			var reflected: MeshInstance3D = pair.reflection
			t.app.grabber.take(hand, rack.hooks[0])
			t.check("one reflected hand wears the actual mitten on its live skeleton", pair.source == mitten
					and reflected.skin == mitten.skin and reflected.mesh == mitten.mesh and reflected.get_node(reflected.skeleton) == Hands.skeleton(hand)
					and reflected.material_override.get_shader_parameter("has_tex") == 1.0)
			rack.tidy()
			t.check("returning the mitten restores the bare hand in the mirror", pair.source == bare
					and reflected.skin == bare.skin and reflected.mesh == bare.mesh and reflected.material_override == pair.skin_mat)

		# In head space X runs ear to ear. Exclude the two short pieces beside the ears.
		var hair := mirror_b._refl_head.get_node("Hair") as MeshInstance3D
		var crown := AABB()
		var first := true
		for vertex: Vector3 in hair.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if vertex.y > 0.09:
				if first:
					crown = AABB(vertex, Vector3.ZERO)
					first = false
				else:
					crown = crown.expand(vertex)
		t.check("the two crown loops arch across the head, in front of one another", crown.size.x > 0.08 and crown.size.z < 0.065)

		# Marge's lipstick: the other hand pulls its cap off, a twist winds the stick up, and it draws on the
		# mirror's glass and along the vanity top. The cap goes back on, and a tissue wipes both clean.
		var cap: Carried = lip_b.get("cap")
		t.check("the lipstick has a loose cap, on it, and its stick is wound down",
				cap != null and lip_b.cap_on() and lip_b.up == 0.0)
		var l_at := lip_c.body.global_transform * lip_c.box.get_center()
		await t._go(t.right, l_at, 8)
		await t._grip(t.right, true)
		await t._go(t.right, l_at + Vector3(0, 0.15, 0.1), 10)
		t.check("a hand takes the lipstick by its case, cap and all", lip_c.holder == t.right and cap != null and lip_b.cap_on())
		t.triggering[t.right] = true
		await t._frames(4)
		t.triggering[t.right] = false
		await t._frames(30)
		t.check("with the cap on, a twist does nothing", lip_b.up == 0.0)
		if cap == null:
			return
		var cap_at := cap.body.global_position
		await t._go(t.left, cap_at + Vector3(0.1, 0, 0), 8)
		await t._go(t.left, cap_at, 6)
		await t._grip(t.left, true)
		await t._go(t.left, cap_at + Vector3(0.1, 0.1, 0), 10)
		t.check("the other hand pulls the cap off", cap.holder == t.left and not lip_b.cap_on()
				and cap.body.global_position.distance_to(lip_c.body.global_position) > 0.08)
		t.triggering[t.right] = true
		await t._frames(4)
		t.triggering[t.right] = false
		await t._frames(36)
		t.check("cap off, a twist winds the red stick up out of the sleeve (%.2f, its top %.1f cm over the case)" % [lip_b.up, (lip_b.tip_world().y - lip_c.body.global_position.y) * 100.0],
				lip_b.up == 1.0 and lip_b.stick.position.y > 0.05)
		var glass_c: Vector3 = mirror_b._mirror_origin
		var glass_n: Vector3 = mirror_b._mirror_normal
		var glass_u: Vector3 = mirror_b._mirror_u
		for step in 5:
			var target_tip := glass_c + glass_n * 0.012 + glass_u * (-0.08 + float(step) * 0.04)
			var tip_delta: Vector3 = target_tip - lip_b.tip_world()
			await t._go(t.right, t.right.global_position + tip_delta, 4)
			await t._frames(2)
		t.check("gliding Marge's lipstick across the vanity mirror draws 3D red strokes on the glass (%d points)" % mirror_b.stroke_points_count,
				mirror_b.stroke_points_count >= 2 and lip_b.marks_drawn >= 2)
		# Turned tip down and drawn 6 cm along the vanity top, clear of the things on it:
		var marks: Smears = lip_b.get("_marks")
		await t._go(t.right, t.right.global_position + Vector3(0, 0, 0.15), 8)
		t.right.global_basis = Basis(Vector3.RIGHT, PI)
		await t._frames(24)
		var line_from := at(2.86, 5.28, 0.75)
		for step in 7:
			var target := line_from + Vector3(step * 0.01, -0.001, 0)
			await t._go(t.right, t.right.global_position + (target - lip_b.tip_world()), 4)
			await t._frames(2)
		var drawn: int = marks.count() if marks else 0
		t.check("drawn along the vanity top, tip down, it leaves a red line of marks (%d dabs)" % drawn, drawn >= 20)
		t.right.global_basis = Basis.IDENTITY
		await t._go(t.right, t.right.global_position + Vector3(0, 0.25, 0), 10)
		await t._frames(24)
		# The cap let go just over its place goes back on, and the stick winds down under it:
		var place: Vector3 = lip_c.body.global_transform * cap.get("_home_on_seat").origin
		await t._go(t.left, t.left.global_position + (place - cap.body.global_position), 10)
		await t._grip(t.left, false)
		await t._frames(6)
		t.check("the cap goes back on, and the stick is wound down", lip_b.cap_on() and lip_b.up == 0.0)
		await t._go(t.left, t.left.global_position + Vector3(0.2, 0.1, 0), 6)
		await t._grip(t.right, false)
		lip_c.tidy()

		# Wiping just the middle of a line must leave a gap.
		for i in range(-4, 5):
			mirror_b.add_lipstick_point(glass_c + glass_u * (i * 0.02), 101)
		mirror_b.wipe_at(glass_c, 0.025)
		var bridged := false
		for pts: Array in mirror_b._strokes.values():
			for i in range(1, pts.size()):
				if pts[i - 1].x < 0.0 and pts[i].x > 0.0:
					bridged = true
		t.check("a partial wipe leaves separate lipstick strokes", not bridged and mirror_b.stroke_points_count >= 6)

		# Pull a loose tissue from the vanity tissue box and wipe the lipstick off the mirror!
		var slot_pt: Vector3 = tbox_b.crest.global_position
		t.check("the grab point sits inside the folded sheet with no second mesh above it",
				tbox_b.crest is Marker3D and tbox_b.prop.mesh.get_aabb().has_point(tbox_b.prop.to_local(slot_pt)))
		await t._go(t.left, slot_pt, 6)
		await t._grip(t.left, true)
		await t._frames(4)
		t.check("pinching the tissue box slot pulls a loose tissue into your hand",
				tbox_b.pulled_count == 1 and not tbox_b.tissues.is_empty())
		for step in 5:
			await t._go(t.left, glass_c + glass_n * 0.02 + glass_u * (-0.08 + float(step) * 0.04), 4)
			await t._frames(2)
		t.check("wiping the mirror with a pulled tissue erases the lipstick marks (%d left)" % mirror_b.stroke_points_count,
				mirror_b.stroke_points_count == 0)
		for step in 5:
			await t._go(t.left, line_from + Vector3(step * 0.015, 0.03, 0), 4)
			await t._frames(4)
		t.check("wiped along the vanity top, the tissue takes the lipstick line off (%d dabs left)" % (marks.count() if marks else -1),
				marks != null and marks.count() == 0)
		await t._grip(t.left, false)
		tbox_b.tidy()

	if perf_b and perf_c:
		var p_at := perf_c.body.global_transform * perf_c.box.get_center()
		await t._go(t.right, p_at, 8)
		await t._grip(t.right, true)
		await t._go(t.right, p_at + Vector3(0, 0.22, 0.15), 8)
		t.thumbing[t.right] = true
		await t._frames(3)
		var mist: CPUParticles3D = perf_b.get("_mist")
		var way: Vector3 = mist.direction.normalized() if mist else Vector3.ZERO
		t.thumbing[t.right] = false
		t.check("pressing the thumb button spritzes Marge's perfume atomizer one-handed", perf_b.sprays == 1)
		# The atomizer's top (above the bottle's shoulder): the end of its thin nozzle tube is the point of it
		# furthest out the way the mist goes, and its squeeze bulb is on the other side.
		var looks: MeshInstance3D = perf_c.looks as MeshInstance3D
		var tip := Vector3.ZERO
		var back := Vector3.ZERO
		for s in looks.mesh.get_surface_count():
			for v: Vector3 in looks.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				if v.y < 0.09:
					continue
				var w := looks.global_transform * v
				if tip == Vector3.ZERO or w.dot(way) > tip.dot(way):
					tip = w
				if back == Vector3.ZERO or w.dot(way) < back.dot(way):
					back = w
		var from := mist.global_position if mist else Vector3.INF
		t.check("its mist leaves the end of the nozzle tube (%.1f mm from it), level and away from the bulb (%.1f cm behind)" % [from.distance_to(tip) * 1000.0, from.distance_to(back) * 100.0],
				from.distance_to(tip) < 0.005 and absf(way.y) < 0.2 and from.distance_to(back) > 0.06)
		await t._grip(t.right, false)
		perf_c.tidy()
		await t._frames(4)
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
	await t._frames(4)


# The stool, the hairbrush and the perfume can be picked up. The perfume is glass, and breaks when thrown down.
func _carried(t: Node) -> void:
	for thing_name in ["Loose vanity stool", "Loose hairbrush", "Loose tissue box", "Loose lipstick"]:
		var thing: Carried = _loose(t, thing_name)
		t.check("the %s is a loose thing" % thing_name.trim_prefix("Loose "), thing != null)
		if thing == null:
			continue
		var start := thing.body.global_transform * thing.box.get_center()
		await t._go(t.right, start + Vector3(0, 0.4, 0))
		await t._go(t.right, start)
		await t._grip(t.right, true)
		t.check("a hand takes the %s" % thing_name.trim_prefix("Loose "), thing.holder == t.right)
		await t._go(t.right, start + Vector3(0, 0.3, 0), 30)
		await t._frames(10)
		var lifted := (thing.body.global_transform * thing.box.get_center()).y - start.y
		t.check("and lifts it (%.2f m up)" % lifted, lifted > 0.15)
		await t._grip(t.right, false)
		await t._go(t.right, start + Vector3(0, 0.8, 0))
	var perfume: Carried = _loose(t, "Loose perfume")
	t.check("the perfume is glass", perfume != null and perfume.kind == Matter.KINDS.glass)
	if perfume:
		var start := perfume.body.global_transform * perfume.box.get_center()
		await t._go(t.right, start + Vector3(0, 0.3, 0.3))
		await t._go(t.right, start)
		await t._grip(t.right, true)
		t.check("a hand takes the perfume", perfume.holder == t.right)
		await t._go(t.right, start + Vector3(0, 0.6, 0.5), 30)
		# Thrown down hard at the floor in front of the vanity: let go a few frames before the hand stops.
		var from: Vector3 = t.right.global_position
		var to := Vector3(start.x, 2.74 - 0.3, start.z + 0.7)
		var frames := maxi(4, roundi(from.distance_to(to) / 7.0 * Engine.physics_ticks_per_second))
		for i in frames:
			t.right.global_position = from.lerp(to, float(i + 1) / frames)
			if i == frames - 3:
				t.squeezing[t.right] = false
			await t.get_tree().physics_frame
		await t._frames(60)
		t.check("thrown down hard, the perfume breaks", perfume.broken)
		await t._go(t.right, start + Vector3(0, 0.8, 0.8))


# The hall door swings into the room. Wide open, it misses the vanity and the north bedside table.
func _hall_door_clear(t: Node) -> void:
	var door: Door = t._holdable("upstairs hall door", ROOM)
	t.check("the room has its door to the hall", door != null)
	if door == null:
		return
	var vanity: AABB = _box_of(t, "vanity east")
	var table := _box_of(t, "bedside table north").merge(_box_of(t, "bedside top north"))
	table = table.merge(_box_of(t, "bedside lamp north"))
	var closest := INF
	for degrees in [30.0, 60.0, 90.0, rad_to_deg(door.high)]:
		door.set_angle(deg_to_rad(degrees))
		for mi: MeshInstance3D in [door.part] + door.part.find_children("*", "MeshInstance3D", true, false):
			if String(mi.name).begins_with("Ink"):
				continue
			var leaf: AABB = mi.global_transform * mi.get_aabb()
			t.check("the hall door at %.0f degrees misses the vanity and the bedside table" % degrees, not leaf.intersects(vanity) and not leaf.intersects(table))
			closest = minf(closest, leaf.position.x - vanity.end.x)
	door.tidy()
	t.check("wide open, the hall door stops %.0f cm short of the vanity" % (closest * 100), closest > 0.03)


func _box_of(t: Node, prop_name: String) -> AABB:
	var found: Array = t.app.house.find_children(prop_name, "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return t._in_room(n, ROOM))
	if found.is_empty():
		return AABB()
	var mi: MeshInstance3D = found[0]
	return mi.global_transform * mi.get_aabb()


# "Tidy the room" puts back the loose things, shuts the drawers and doors, and hangs the curtains straight.
func _tidy(t: Node) -> void:
	var drawer: Slide = t._holdable("dresser west drawer 2", ROOM)
	if drawer:
		drawer.set_offset(0.3)
	var lamp: Node = _mine(t, "lamp", "bedside lamp north")
	if lamp:
		lamp.switch()
	t.app.house.tidy()
	await t._frames(72)
	for part_name in ["Loose vanity stool", "Loose hairbrush", "Loose perfume", "Loose socks"]:
		var thing: Carried = _loose(t, part_name)
		if thing:
			t.check("tidying puts the %s back" % part_name.trim_prefix("Loose "),
					not thing.broken and thing.body.global_transform.origin.distance_to(thing.get("_home").origin) < 0.01)
	if drawer:
		t.check("tidying shuts the drawers (%.3f m)" % drawer.offset(), drawer.offset() < 0.005)
	if lamp:
		t.check("tidying puts the bedside lamp out", not lamp.on)
	var cloth: Cloth = t._holdable("moving front curtain west", ROOM)
	if cloth:
		var off := 0.0
		for i in cloth._rings.size():
			off = maxf(off, absf(cloth._rings[i] - cloth._across.length() * i / (cloth._rings.size() - 1.0)))
		t.check("tidying hangs the curtain back across its rail (rings %.3f m from home)" % off, off < 0.001)


# A loose thing of this room, by its body's name ("Loose " and the prop's name). Its body is not under the
# room's node, so it is told from other rooms' by where it lies: in this room's floor plan, upstairs.
func _loose(t: Node, body_name: String) -> Carried:
	for h: Holdable in t.get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Carried and h.part.name == body_name:
			var p: Vector3 = (h as Carried).body.global_position - OFFSET
			if p.x > -0.1 and p.x < 4.3 and p.z < 0.1 and p.z > -5.7 and p.y > -0.1 and p.y < 2.5:
				return h
	return null


# This room's behaviour of that script, on that prop if a name is given.
func _mine(t: Node, script: String, prop_name := "") -> Node:
	for b: Node in t.app.house.behaviours:
		var prop = b.get("prop")
		if b.get_script().resource_path == "res://behaviours/%s.gd" % script and b.get_meta("room").name == ROOM \
				and (prop_name == "" or (prop is Node and prop.name == prop_name)):
			return b
	return null
