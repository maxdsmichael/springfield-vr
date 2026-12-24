# The pink sedan or the wagon, as the town drives it: its wheels, its base, its doors and lids on that, its key, its
# lever, its card, and its place at home. How it rolls is chassis.gd. Its controls, lamps and wash are behaviours/marges_car.gd,
# which makes this in the town only. Who sits in it, and what he asks for, is driver.gd: that calls step().
#
# This node stands on the road, in the middle between the axles. The car you see (`prop`) hangs over it on its springs.
# Everything solid of the car hangs on `base`, a body that touches nothing itself. So one go() moves all of it at once.
extends "res://town/vehicle/chassis.gd"

const Cut := preload("res://town/vehicle/wheel_cut.gd")
const Turner := preload("res://lib/interact/turner.gd")
const Controls := preload("res://town/vehicle/controls.gd")
const Cargo := preload("res://lib/interact/cargo.gd")
const Trim := preload("res://lib/car_trim.gd")
const EngineVoice := preload("res://town/vehicle/engine_voice.gd")
const Motoring := preload("res://town/seasons/motoring.gd")
const Toys := preload("res://town/vehicle/cabin_toys.gd")
const RADIUS := .322                     # metres, of a tyre
const SEAT := Transform3D(Basis(), Vector3(0, 0, -.0635))     # the prop's own middle, seen from the middle of the axles
# Each wheel and its middle in the prop, in the order of the chassis's _heights.
const WHEELS := ["road wheel front right", "road wheel front left", "road wheel rear right", "road wheel rear left"]
const PLACES := [Vector3(.834, .322, -1.427), Vector3(-.834, .322, -1.427), Vector3(.834, .322, 1.554), Vector3(-.834, .322, 1.554)]
const WHEEL_LOCK := deg_to_rad(150.0)    # its steering wheel turns this far each way
const RIM := .159                        # metres: the middle of its tube
const STRAIGHTEN := .25                  # seconds
const JUMP := 1.0                        # metres in one step: nobody drives that fast. It is put somewhere else
const SOFTLY := 2.1                      # radians a second: a door shut slower than this only clicks
const RUNS_BACK := deg_to_rad(60.0)      # a second for each m/s, up to 4 m/s: the wheel out of your hands
const SHUTS := PI / 2                    # radians a second: what stands open, before it drives off
const STANDS := .3                       # m/s: slower than this the lever can move
const LOOKS_UP := .4                     # seconds between two looks at the sky, on the way
const SLIPPERY := .8                     # of the gas and the brake that is left on snow and on a wet road
const TRIES := 2.0                       # seconds of gas that moves nothing: then its way ends there,
const A_LITTLE := 1.0                    # and with less room than this behind it, it cannot get out of there by itself
const LOOSE := .1                        # metres: once it has moved this far, the gas did move it
const POCKET := DRIVES_OFF               # metres: nearer together than this, two ends of its way are both shut, and B must not set it down between them
const TICKS := Vector2(.1, .5)           # seconds from tick to tick, going backwards: at a wall, and as far before it as it warns
const HELD_OPEN := .5                    # seconds: what comes no nearer to shut for this long is held open
const ROOM := 3.0                        # metres: with less before it the first push does nothing,
const CREEPS := 1.0                      # m/s, and the second one is careful
const BODY := .35                        # metres from your middle to a car that would touch you
const DOOR := Vector3(-.97, 0, -.22)     # beside the driver's door,
const REACH := 1.6                       # and how far from there you can get in, metres
# Where there is room for loose things: the cabin with all its floors, the dash and the glove box, and the trunk. Under the
# foot of the windscreen, and on the sedan's shelf under the back window, only as high as the glass is there. What lies on
# the roof or on a lid is in none of them.
const CABIN := AABB(Vector3(-.78, .36, -.75), Vector3(1.56, .92, 1.97))
const UNDER_GLASS := AABB(Vector3(-.78, .36, -.89), Vector3(1.56, .66, .14))
const SHELF := AABB(Vector3(-.78, .87, 1.22), Vector3(1.56, .19, .18))
const TRUNK := AABB(Vector3(-.68, .45, 1.22), Vector3(1.36, .38, 1.0))
const BACK_OF_WAGON := AABB(Vector3(-.78, .36, 1.22), Vector3(1.56, .92, 1.01))
const PRESSED := Vector2(deg_to_rad(13.0), deg_to_rad(9.0))      # the gas pedal and the brake pedal, to the floor
const FOOT := 16.0                       # a second: how quickly a foot follows what is asked
const KERB := .02                        # metres: a wheel that rises or falls so far
const KERB_WIDE := .06                   # on its last way of about this length goes over a kerb,
const KERB_LONG := 1.0                   # and all that its axle meets in this way is the same one
const KERB_HIGH := .04                   # metres: more than a gutter. Up to 30 km/h a kerb of 14 cm comes to 4.5 to 5.5 here
const ASIDE := 3.0                       # m/s at most: so fast a small thing on the road goes out of the way,
const WARNED := .8                       # seconds before the bumper is there,
const AT_LEAST := .3                     # metres: and from this near on, however slow the car is
const BESIDE := .05                      # metres: so far past its side the thing must come
const AT_ONCE := 4                       # so many of them in one step. The next ones have theirs a step later:
const SPARE := .3                        # m/s: each gets this much more than it needs, and lasts for some steps
const ON_ROAD := 64                      # shapes that it asks for: a bowl has 14
enum {PARKED, WAKING, READY}             # the engine is off, it is being started, it runs
const KEY := Vector3(-172, 750, -473)    # its lock, in millimetres: on the radio's plate, where you see it past the rim
const KEY_WAY := deg_to_rad(70.0)        # from OFF to ON
const KEY_TIME := .25                    # seconds, when it turns by itself
const KEY_CLICKS := .108                 # seconds into its recording
const CRANKS := .064                     # into that of the engine: the starter falls in, as the key reaches ON.
const CATCHES := .754                    # So long after that the engine fires
const DIES := .445                       # and into the one of its end: the key reaches OFF
const AT_PALM := .06                     # metres: nearer to your palm than this, a handle is the one you mean
const STALK := .15                       # and so long is the sedan's lever for that. It ends close beside the volume
const TWO_THUDS := [[142., .75, .056], [0., 0., .06], [118., .55, .05]]
const SHAKE := Vector3(.05, 0, -.22)     # radians a second: the engine catches, and the body rocks once
const TOOTH := deg_to_rad(18.0)          # the lever, from P to R and from R to D
const GEARS := [0, -1, 1]                # what these three teeth are
# How loud each recording is, in dB: measured for one metre, and turned to where its player is. `voice` is at the key.
const KEY_LOUD := -6.0
const GEAR_LOUD := [-6.0, -4.0, -5.0]
const DOOR_LOUD := [-4.0, -4.0, -3.0]    # eased shut, shut, slammed
const DOOR_HITS := [.0225, .0345, .0426] # seconds into these three the leaf strikes its frame,
const HOOD_HITS := .0454                 # and a lid its edge
const TRUNK_HITS := .0743
const HORN_LOUD := 5.0
const NOSE := Vector3(0, .65, -2.1)      # the horn, behind the grille
const FLOOR := Vector3(0, .2, -.1)       # here you hear the road,
const ROAD_LOUD := -10.0                 # so loud
const ROAD_PACE := 11.1                  # at this speed, m/s. Slower it is softer, down to nothing
const BUMP_LOUD := -13.5                 # over the engine and the road at 40 km/h, and under a click of the gear lever
const FRONT := Vector3(0, .1, -1.4)      # and here the tyres that slide,
const SKID_LOUD := 1.0
const SKID_ENDS := 2.6                   # seconds into it the car stands
const LETS_GO := 600.0                   # dB a second: they grip again before that
const CRUISES := .35                     # of the gas: enough to hold a speed
const EASES := 1.2                       # a second: how soon the foot comes up to that
const PULLS := .003                      # radians: the body leans back as far when the engine works
const LETTERS := [-.4521, -.4413, -.4175]     # x of the P, the R and the D that the pointer stands under
const ONE_TICK := [[195., .5, .03]]
const TWO_TICKS := [[195., .5, .03], [0., 0., .09], [195., .5, .03]]
const AT_KERB := Vector3(26, 0, 15)      # before our house, nose to the east,
const NEXT_PLACE := 6.0                  # and so far on, if something stands there
const CARD := Vector3(-.42, .94, -.62)   # its foot, on the dash
const CARD_SIZE := Vector3(.14, .08, .002)
const CARD_UP := deg_to_rad(-12.0)       # it leans back to your eyes. Down, it lies on the dash
const CARD_DOWN := deg_to_rad(-90.0)
# What the card can say: with controllers, and on a screen.
const LINES := {
	&"place": ["Clear a place before you, or drive with a stick.", ""],
	&"go": ["Hold the wheel. Right trigger: go. Left: brake.", "W A S D: drive. Space: brake."],
	&"gear": ["A: forward or back.", "Stop, then hold S: back."],
	&"out": ["X: get out.", "E: get out."],
	&"ready": ["Ready. Let go, then pull again.", "Ready. Let go, then press again."],
	&"wall": ["Wall ahead. Pull the stick back.", "Wall ahead. Hold S."],
	&"behind": ["Wall behind. Push the stick forward.", "Wall behind. Hold W."],
	&"door": ["Something keeps a door open.", "Something keeps a door open."],
	&"hood": ["Something keeps the hood open.", "Something keeps the hood open."],
	&"trunk": ["Something keeps the trunk open.", "Something keeps the trunk open."],
	&"garage": ["The door opens. Then pull again.", "The door opens. Then press again."],
	&"power": ["No power for the door. X: get out.", "No power for the door. E: get out."],
	&"room": ["No room here. A: go back a little.", "No room here. S: go back a little."],
	&"pull": ["No room here. Pull the stick back a little.", ""],
	&"street": ["Hold B: back on the street.", "R: back on the street."],
}
const LEARNS: Array[StringName] = [&"place", &"go", &"out"]      # once you have done it, the card does not explain it again,
const IN_VAIN := 10.0                    # unless you have pulled a trigger in vain, and the car still stands so many seconds later

var prop: MeshInstance3D
var base := RigidBody3D.new()
var leaves: Array[Hinge] = []            # four doors, two lids and the glove box
var _openings: Array[Hinge] = []         # those that open into the cabin: the wagon's gate, too
var axles: Array[Node3D] = []
var tyres: Array[MeshInstance3D] = []
var wheel: Turner                        # its steering wheel. None without the dashboard, which only the PC has
var home: Transform3D                    # where the prop stands in the morning
var away := false                        # not there
var open := false                        # nothing is over it: rain and snow fall on it
var driven := false                      # you sit in it
var lamp: SpotLight3D                    # what its headlights throw on the road
var spent := 0                           # microseconds at load
var cargo := Cargo.new()                 # what lies loose in it
var state := PARKED                      # its engine
var gear := 0                            # -1 back, 0 parked, 1 forward
var rolling := false                     # it is on its way: its doors stay shut
var moved := false                       # in the last step(), or your eye in it
var opened_inside := false               # a door, by you in the seat
var stuck := false                       # no way on and none back, and the card says that B leads to the street
var _one: Node                           # its behaviour
var _view: Node                          # the house's room view, which knows it as a room called
var _room := ""
var _box: AABB
var _marks: Node
var _needle: Node3D
var _flick := 0.0                        # radians: the needle jumps as the engine fires
var _pedals: Array[Node3D] = []
var _feet := Vector2.ZERO                # how far they are down, 0 to 1
var _stood := PackedFloat32Array([0, 0, 0, 0])     # how high each wheel stood a step ago,
var _rose := PackedFloat32Array([0, 0, 0, 0])      # and how far it has risen lately
var _smooth := PackedFloat32Array([0, 0])          # metres that each axle has rolled since its last kerb
var _sweep := BoxShape3D.new()           # the road before the bumper,
var _small := PhysicsShapeQueryParameters3D.new()  # and what lies on it
var _unseen: Array[Node3D] = []          # what the film does not show
var _hood: Hinge
var _shade: Node3D                       # the dark patch on the ground under it
var _sway := Transform3D()               # the body on its springs
var _rises := PackedFloat32Array([0, 0, 0, 0])     # each wheel over the plane between them: a kerb under one, and the
var _over := 0.0                         # drawn ground, which lies so far over what they feel
var _since_look := 0.0
var _slippery := false
var _row := {}                           # of FEEL
var _lit := false                        # its lamps went on by themselves, and go off with the engine
var _spun := 0.0                         # radians the tyres have rolled
var _straight := 0.0                     # 1 under an open hood
var _easing: Tween
var _walk: CollisionObject3D             # the box that you walk against
var _loaded := false                     # what lies in it rides along
var _by_stick := false                   # a stick steered last, no hand
var _slows := false                      # the stick was pulled back on the way: that is the brake until it is let go
var _refused := false                    # this push does nothing any more
var _warned := 0.0                       # the way with too little room that was refused last
var _creeps := false                     # this push is a careful one
var _tried := 0.0                        # seconds of gas without a way,
var _tried_at := Vector3.ZERO            # there
var _ended := 0.0                        # the way that came to its end last,
var _ended_at := Vector3.ZERO            # there
var _since_tick := 0.0
var _least := INF                        # radians that all leaves together were from shut, at best,
var _waits := 0.0                        # and for how long it has been no better
var _key: Knob
var _turning: Tween                      # the key, and then the starter
var _engine: EngineVoice                 # none without its recordings
var _gas := 0.0                          # what it gets, 0 to 1
var _voice: AudioStreamPlayer3D          # what clicks at the dash,
var _nose: AudioStreamPlayer3D           # and what sounds from the front. Both ride along
var _horn: AudioStreamPlayer3D
var _road: AudioStreamPlayer3D
var _skid: AudioStreamPlayer3D
var _rests := Timer.new()                # then those two are silent, and cost nothing
var _click := 0                          # which recording of the lever was the last
var _woken := false                      # this pull has started it, or opened the garage
var _sent := false                       # this pull has sent for the garage door
var _called := false                     # a trigger was pulled before the car was ready. Let go, its jobs still go on
var _lever: Turner
var _balked := false                     # it was pushed on the way, and stays
var _pointer: Node3D
var _tooth := 0.0                        # where the lever is: 0 P, 1 R, 2 D
var _shifting: Tween
var _card := Node3D.new()
var _lines := {}                         # a name of LINES -> its label
var _line: Label3D
var _telling: Tween
var _vain := 0.0                         # seconds
var toys: Toys                           # what else there is for a hand. None without the dashboard


# ---------- at load ----------

# Before the rooms are listed: what a hand takes in here, and what the doors sound like.
func fit(one: Node) -> void:
	var began := Time.get_ticks_usec()
	_one = one
	prop = one.prop
	name = "Family car"
	top_level = true
	_shade = prop.get_node("shade under car")
	if one.dashboard:
		var rim := prop.get_node("steering wheel") as MeshInstance3D
		for body in rim.find_children("*", "StaticBody3D", false, false):
			body.free()                  # here the hand closes round the rim. A solid one would keep it off
		wheel = Turner.new()
		rim.add_child(wheel)
		wheel.make_wheel(RIM, one.app.grabber)
		wheel.low = -WHEEL_LOCK
		wheel.high = WHEEL_LOCK
		wheel.middle_tick = true
		# On a screen no hand is tracked, and a click on the rim is no way to steer. And the sedan's stalk ends close
		# behind the rim: a palm that is nearer to that wants the lever.
		wheel.allowed = func(c: XRController3D) -> bool:
			var at := c.global_position
			return c.get_has_tracking_data() and wheel.reach(at) < minf(_lever.reach(at), toys.stalk.reach(at))
		wheel._second.allowed = wheel.allowed
		wheel.moved.connect(func(angle: float) -> void:
			_steer = -angle / WHEEL_LOCK
			_show(0))
		wheel.others = [one.headlight_button.part, one.washer_button.part, one.garage_button.part, one.radio.volume.part, one.radio.tuning.part,
				one.dashboard.vent.part, one.dashboard.glove_box.part]
		for key: PushButton in one.radio.keys:
			wheel.others.append(key.part)
		_needle = prop.get_node("speed needle")
		for title: String in ["gas pedal", "brake pedal"]:
			_pedals.append(prop.find_child(title, true, false))
		_make_key()
		_make_lever()
		for grip: Holdable in [one.radio.volume, _key, _lever]:
			grip.allowed = _means.bind(grip)
		wheel.others.append(_key.part)
		wheel.others.append(_lever.part)
		_make_card()
		toys = Toys.new()
		add_child(toys)
		toys.fit(self)
		for grip: Turner in [toys.stalk, toys.visors[0]]:
			wheel.others.append(grip.part)
	for door: Door in one.doors:
		_fit_door(door)
	if one.horn_button:
		one.horn_button.let_up.connect(horn.bind(false))
	for lid: Hinge in one.lids:
		if "hood" in lid.part.name:
			_hood = lid
			_hood.opened.connect(_straighten.bind(1.0))
			_hood.shut.connect(_straighten.bind(0.0))
		lid.lead = HOOD_HITS if lid == _hood else TRUNK_HITS
	spent += Time.get_ticks_usec() - began


# From inside a door is taken by the lever on its lining. And it sounds like a car's.
func _fit_door(door: Door) -> void:
	var side := -1.0 if String(door.part.name).ends_with("left") else 1.0
	if wheel and side < 0 and "front" in door.part.name:
		wheel.others.append(door.part)
	var pull := Node3D.new()
	pull.name = "inner pull"
	pull.position = Vector3(side * .817, .755, .5038 if "rear" in door.part.name else -.498)
	door.part.get_node("wagon inner door trim").add_child(pull)
	door.knobs.append(pull)
	# The car plays them itself. The door's own way is louder than Godot's ceiling, and all three would be alike.
	door.cues = {"unlatch": "", "latch": "", "slam": "", "rattle": "door_rattle"}
	door.taken.connect(func(_c: XRController3D) -> void:
		if not door.locked() and absf(door.angle()) < Hinge.LATCHED:
			_door_sound(door, "car_door_open", -4.0))
	door.lead = DOOR_HITS[1]
	door.shutting.connect(func() -> void:
		var hard := 2 if door.closing_speed >= Door.SLAM_SPEED else 0 if door.closing_speed < SOFTLY else 1
		_door_sound(door, "car_door_shut_%d" % (hard + 1), DOOR_LOUD[hard], _late(door, DOOR_HITS[hard])))
	door.shut.connect(func() -> void: opened_inside = false)
	door.opened.connect(func() -> void: opened_inside = Player.carrier == self)


# The key in its lock. A twist of the hand turns it, and it turns by itself for who forgets it.
func _make_key() -> void:
	var dash: RefCounted = _one.dashboard
	dash.panel(Vector3(0, 0, 2), 52, 38, 8, 3, dash.trim, 1.5)
	dash.panel(Vector3(0, 0, 3), 47, 33, 6, 2, dash.INK, 1)
	dash.disc(Vector3(0, -4, 9), 11.5, 7, dash.trim)
	dash.disc(Vector3(0, -4, 9.6), 8.5, .6, dash.BLACK)
	for side in [-1, 1]:
		var way := Vector2(0, 1).rotated(-side * KEY_WAY * .5)
		dash.line(Vector3(0, -4, 3.6), way * 12.8, way * 16.5, 1.6, dash.CREAM if side < 0 else dash.MINT, .7)
	var lock: Node3D = dash.finish(prop, "ignition lock", KEY)
	Trim.letter(lock, "OFF               ON", Vector3(0, .0105, .0036), .0048)
	var d: RefCounted = dash._shapes._dash(dash.made)
	var steel: Color = dash.STEEL
	d.body(Vector3(0, 0, 0), Vector3.BACK, Vector3.UP, [steel, [-2, Vector2(2.2, 8), .4], [9, Vector2(2.2, 8), .4]], 1)
	d.body(Vector3(-1.7, 0, 18), Vector3.RIGHT, Vector3.UP, [steel, [0, Vector2(22, 21), 8], [.7, Vector2(23.4, 22.4), 8.7],
			[2.7, Vector2(23.4, 22.4), 8.7], [3.4, Vector2(22, 21), 8]], 4)
	for side in [-1, 1]:                 # the hole for the ring
		d.body(Vector3(1.75 * side, 0, 24), Vector3.RIGHT * side, Vector3.UP, [dash.BLACK, [0, Vector2(6, 6), 3], [.05, Vector2(6, 6), 3]], 4)
	dash.take(d)
	var part: MeshInstance3D = dash.finish(prop, "ignition key", KEY + Vector3(0, -4, 9.6))
	part.rotation.z = KEY_WAY * .5
	Trim.solid(part)
	_key = Knob.new()
	_key.axis = Vector3.FORWARD
	_key.low = 0.0
	_key.high = KEY_WAY
	part.add_child(_key)
	_key.within = .045
	_key.taken.connect(func(_c: XRController3D) -> void:
		_called = false                  # you do it yourself
		if state == WAKING and _key.angle < KEY_WAY:      # out of its own hands, half way
			_turning.kill()
			state = PARKED)
	_key.turned.connect(func(_way: int) -> void:
		if _key.angle == KEY_WAY and state == PARKED:
			_crank()
		elif _key.angle == 0.0 and state != PARKED:
			_die())


# The sedan's stalk, the wagon's lever on the floor. A hand moves it only while the car stands.
func _make_lever() -> void:
	_pointer = prop.get_node("gear pointer")
	_lever = Turner.new()
	_lever.axis = Vector3.FORWARD if _one.sedan else Vector3.RIGHT
	_lever.low = 0.0
	_lever.high = TOOTH * 2
	_lever.stops = [0.0, TOOTH, TOOTH * 2]
	if not _one.sedan:
		_lever.knob = AABB(Vector3(-.047, .133, -.052), Vector3(.087, .05, .05))
	prop.get_node("gear lever").add_child(_lever)
	_lever.taken.connect(func(_c: XRController3D) -> void:
		_called = false
		_balked = false
		if _shifting:
			_shifting.kill())
	_lever.moved.connect(_push_lever)
	_lever.settled.connect(func(tooth: int) -> void:      # it falls into its place, and does not jump there
		_show_lever(_tooth)
		_swing_lever(tooth, .06))


# The volume, the key and the end of the sedan's lever lie within a few centimetres of each other. A hand means the one that
# its palm is at, and if it is at none of them, the one that its finger points at.
func _means(c: XRController3D, grip: Holdable) -> bool:
	if not c.get_has_tracking_data():    # a click on a screen
		return true
	var volume: Knob = _one.radio.volume
	var at := c.global_position
	if minf(volume.reach(at), minf(_key.reach(at), _from_lever(at))) > AT_PALM:
		at = Hands.fingertip(c)
	var nearest := minf(volume.reach(at), minf(_key.reach(at), _from_lever(at)))
	return nearest == (_from_lever(at) if grip == _lever else grip.reach(at))


func _from_lever(point: Vector3) -> float:
	if not _one.sedan:
		return _lever.reach(point)
	var p := _lever.part.global_transform.affine_inverse() * point
	return p.distance_to(Vector3(clampf(p.x, 0.0, STALK), 0, 0))


# It lies on the dash until it has something to say. All its lines are made here, and one of them is seen.
func _make_card() -> void:
	_card.name = "dash card"
	_card.position = CARD
	_card.rotation.x = CARD_DOWN
	_card.hide()
	prop.add_child(_card)
	var middle := Vector3(0, CARD_SIZE.y * .5, 0)
	_one.app.house.outline(Trim.block(_card, "card", middle, CARD_SIZE, Menu.CREAM.to_html(false)))
	var which := 0 if get_viewport().use_xr else 1
	for title: StringName in LINES:
		if LINES[title][which] == "":
			continue
		var label := Trim.letter(_card, LINES[title][which], middle + Vector3(0, .004, CARD_SIZE.z * .5 + .0005), .01, Menu.INK)
		label.font = Menu.font()
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.width = (CARD_SIZE.x - .012) / label.pixel_size
		label.hide()
		_lines[title] = label


# When the town around it stands, before its weather and its light: they look for what there is to paint.
func start(town: Node) -> void:
	var began := Time.get_ticks_usec()
	_view = town.house.view
	_marks = town.house.wheel_marks
	_paths = town.landscape
	home = prop.global_transform
	if toys:
		toys.start(town)
	_cut_wheels(town.house)
	global_transform = home * SEAT.affine_inverse()
	if not _one.sedan:                   # it stands indoors
		town.house.untint(prop)
	_hang(town.house._solids)
	_make_sounds()

	lamp = Motoring.pool()
	lamp.name = "driving light"
	lamp.light_energy = 6.0              # the long hood hides the road that the red car's light falls on. This one reaches further
	lamp.spot_attenuation = 0.0
	lamp.spot_range = 30.0
	lamp.hide()
	prop.add_child(lamp)
	# What is in the body stands in its shadow, and throws none of its own: that is drawn once then, and not three times.
	# Only the dash keeps the sun off the door beside it.
	for part: GeometryInstance3D in prop.find_children("*", "GeometryInstance3D", true, false):
		if part.name != &"tyre" and not part.name.begins_with("moving car") and part.name != &"dashboard and instruments":
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_box = prop.mesh.get_aabb()
	size = Vector3(2.12, 1.2, _box.size.z)
	center = Vector3(0, .85, (SEAT * _box).get_center().z)
	whole = SEAT * _box
	wheel_at = Vector2(.834, 1.4905)
	eye = SEAT * (_one.DRIVER_EYE_LOCAL as Vector3)
	use(FEEL.family)
	var others: Array[RID] = []
	for body: CollisionObject3D in town.car.bodies:
		others.append(body.get_rid())
	_prepare(town.terrain, others)
	add_child(cargo)
	var for_things: Array[AABB] = [CABIN, UNDER_GLASS, BACK_OF_WAGON]
	if _one.sedan:
		for_things = [CABIN, UNDER_GLASS, SHELF, TRUNK]
	cargo.setup(self, for_things)
	_small.shape = _sweep
	_small.collision_mask = Layers.ITEMS

	_room = "car sedan" if _one.sedan else "car wagon"
	_view.own_room(_room, prop, _one, home * _box)
	spent += Time.get_ticks_usec() - began
	await get_tree().physics_frame       # the drive is not solid before
	_feel(global_position.x, global_position.z, global_basis, _heights)
	_look_up()


# What is solid of it hangs on one base from now on: its hull, the box that you walk against, its lamps, and the seven
# leaves with their joints.
func _hang(solids: Node3D) -> void:
	base.name = "Car base sedan" if _one.sedan else "Car base wagon"
	base.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	base.freeze = true
	base.collision_layer = 0
	base.collision_mask = 0
	solids.add_child(base)
	base.global_transform = home
	bodies.append(base)
	for body in solids.find_children("*", "StaticBody3D", false, false):
		var of: Variant = body.get_meta("prop") if body.has_meta("prop") else null
		if is_instance_valid(of) and (of == prop or prop.is_ancestor_of(of)):
			body.reparent(base)
			bodies.append(body)
			if body.collision_layer == Layers.FURNITURE:
				_walk = body
	for body: CollisionObject3D in prop.find_children("*", "StaticBody3D", true, false):
		bodies.append(body)
	leaves.append_array(_one.doors)
	_openings.append_array(_one.doors)
	if _one._gate:
		_openings.append(_one._gate)
	leaves.append_array(_one.lids)
	if _one.dashboard:
		# The glove box was built on the dashboard. A body that hangs in something that moves goes twice as far.
		var glove: Hinge = _one.dashboard.glove_box
		glove.body.reparent(solids)
		glove._joint.reparent(solids)
		for child in glove.body.get_children():
			if child is RemoteTransform3D:
				child.remote_path = child.get_path_to(glove.part)
		leaves.append(glove)
	for leaf in leaves:
		leaf.mount_on(base)
		bodies.append(leaf.body)


# Each wheel becomes a part of its own. The drawing may have them apart already.
func _cut_wheels(house: Node) -> void:
	if prop.has_node(NodePath(WHEELS[0])):
		for title: String in WHEELS:
			axles.append(prop.get_node(title))
			tyres.append(prop.get_node(title + "/tyre"))
		return
	var parts := Cut.cut(prop.mesh, PLACES)
	for mesh: ArrayMesh in parts[1]:
		if mesh.get_faces().size() < 600:      # 200 triangles
			print("CAR WHEELS NOT FOUND %s: they stay fixed" % prop.name)
			return
	var worn: Array[Material] = []
	for i in prop.mesh.get_surface_count():
		worn.append(prop.get_surface_override_material(i))
	var panes: Array = prop.get_meta("glass_surfaces", [])
	for k in WHEELS.size():
		var axle := Node3D.new()
		axle.name = WHEELS[k]
		axle.position = PLACES[k]
		prop.add_child(axle)
		axles.append(axle)
		var tyre := MeshInstance3D.new()
		tyre.name = "tyre"
		_dress(tyre, parts[1][k], worn)
		axle.add_child(tyre)
		tyres.append(tyre)
		_one.wash.share_paint(tyre, axle.transform)
		house.outline(tyre)
	_dress(prop, parts[0], worn)
	var from: PackedInt32Array = parts[0].get_meta("from")
	prop.set_meta("glass_surfaces", range(from.size()).filter(func(i: int) -> bool: return from[i] in panes))
	for child in prop.get_children():
		if not child is MeshInstance3D:
			continue
		if child.material_override == house.ink_material:
			var hull := ArrayMesh.new()        # never the glass, or ink fills the windows
			for i in from.size():
				if not from[i] in panes:
					hull.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, prop.mesh.surface_get_arrays(i), [], {}, Stuff.kept(prop.mesh, i))
			child.mesh = hull
		elif child.material_override == house.line_material:
			var lines := Cut.cut(child.mesh, PLACES, true)
			child.mesh = lines[0]
			for k in tyres.size():
				var own := child.duplicate() as MeshInstance3D
				own.remove_meta("room_view")   # the rooms file it by itself
				own.layers = 1
				own.mesh = lines[1][k]
				tyres[k].add_child(own)
				house.line_nodes.append(own)


func _dress(part: MeshInstance3D, mesh: ArrayMesh, worn: Array[Material]) -> void:
	part.mesh = mesh
	var from: PackedInt32Array = mesh.get_meta("from")
	for i in from.size():
		part.set_surface_override_material(i, worn[from[i]])


# ---------- on the road ----------

# It stands here now, with all that belongs to it.
func go(pose: Transform3D) -> void:
	_stand(pose, pose * _sway * SEAT)


func _stand(pose: Transform3D, stands: Transform3D) -> void:
	var jumps := stands.origin.distance_squared_to(base.global_position) > JUMP * JUMP
	if jumps:
		_shut_all()
	global_transform = pose
	prop.global_transform = stands
	base.global_transform = stands
	for leaf in leaves:
		leaf.sync_mount()
	for body in bodies:                  # or whoever asks later in this step finds them where they were
		body.force_update_transform()
	_view.move_room(_room, stands * _box)
	if away != (stands != home):
		away = not away
		_view.keep_drawn(_room, away)
		_one._apply_lights()             # they light the garage only from in there
	if jumps:
		_look_up()


# Whether there is a roof over it, and what lies on the road. Only a car that rolls asks this again and again.
func _look_up() -> void:
	_since_look = 0.0
	open = not _one.app.weather.cover.under_roof(to_global(center))
	var slippery: bool = open and (_marks.snow_at(global_position) > .02 or _marks._damp() > .05)
	if slippery != _slippery:
		_slippery = slippery
		use(_row)
	_one.look_out()


# There it pulls away softer and brakes earlier. It never slides.
func use(row: Dictionary) -> void:
	super(row)
	_row = row
	if _slippery:
		gas *= SLIPPERY
		gas_at_top *= SLIPPERY
		brake *= SLIPPERY
		look = minf(LOOK_BRAKE, brake * .9)


# In the morning's place, everything shut and straight, whatever it was doing. After Tidy the things in it go back by
# themselves. `loaded`: with you in it, and what lies in it comes along.
func go_home(loaded := false) -> void:
	speed = 0
	if loaded:
		_loaded = true
		cargo.gather()
	else:
		_unload()
	if rolling:
		_set_off(false)
	_steer = 0
	_push = 0
	if wheel:
		_let_go(_key)
		if _turning:
			_turning.kill()
		_key.turn_to(0)
		state = PARKED
		_flick = 0
		if _lit:
			_lit = false
			_one.headlights_on = false
			_one._apply_lights()
		_let_go(_lever)
		if _shifting:
			_shifting.kill()
		gear = 0
		_show_lever(0)
		_press_pedals(Vector2.ZERO)
		toys.tidy()
		_one.wipers_off()
	_hush()
	_called = false
	_forget_walls()
	_smooth.fill(0)
	_still()
	_spun = 0
	_rises.fill(0)
	_shut_all()
	_stand(home * SEAT.affine_inverse(), home)
	cargo.go(0)
	_feel(global_position.x, global_position.z, global_basis, _heights)
	level_eye(_eased)
	_dials()
	_wheels()
	for axle in axles:                   # no tyre rolled there
		_marks.lift(axle.get_instance_id())


# Its body does not lean on its springs.
func _still() -> void:
	_tilt = Vector3.ZERO
	_rocking = Vector3.ZERO
	_sway = Transform3D()


# It stands there at once, while nobody can see it, with what lies in it. That is loose again a step later (_settle): then
# what you hold has come along, too.
func _put(stands: Transform3D) -> void:
	_loaded = true
	cargo.gather()
	go(stands)
	cargo.go(0)
	_smooth.fill(0)
	_show(0)
	for axle in axles:                   # no tyre rolled there
		_marks.lift(axle.get_instance_id())


# Out of a place it cannot leave by itself. You sit in it.
func to_street() -> void:
	var stands := lane_near(global_position)
	if not stands.is_finite():
		return
	speed = 0
	_push = 0
	_steer = 0
	if rolling:
		_set_off(false)
	if gear < 0:                         # from there it is forward
		_shift(1)
	_still()
	_feel(stands.origin.x, stands.origin.z, Basis(Vector3.UP, atan2(stands.basis.z.x, stands.basis.z.z)), _heights)
	_put(stands)
	level_eye(true)
	_forget_walls()
	_put_card_down()


# Out of the wagon's way, while nobody can see it. All shut, and with what lies in it. With four places taken it stays.
func to_kerb() -> void:
	var was := _heights.duplicate()
	for k in 4:
		var flat := Transform3D(Basis(Vector3.UP, -PI / 2), AT_KERB + Vector3(NEXT_PLACE * k, 0, 0))
		_feel(flat.origin.x, flat.origin.z, flat.basis, _heights)
		var stands := _ride(flat)
		if not stands.is_finite() or _blocked(stands):
			continue
		_put(stands)
		return
	_heights = was


# The film has cars of its own. On the way or in the street this one is not seen in it. What lies in it or on it never is: the
# film takes the car out of our drive, too, and that would hang there in the air.
func film(on: bool) -> void:
	if on:
		if away:
			_unseen.append(prop)
		var over := AABB(_box.position, _box.size + Vector3.UP)
		for thing: Holdable in _view._entry_of:
			if over.has_point(prop.to_local(thing.where())):
				_unseen.append(thing.seen())
		_unseen = _unseen.filter(func(part: Node3D) -> bool: return part.visible)
	for part in _unseen:
		part.visible = not on
	if not on:
		_unseen.clear()


# A door or a lid of it counts, too.
func crosses(from: Vector3, to: Vector3) -> bool:
	for leaf in leaves:
		if _cuts(leaf.body.global_transform, leaf._box, from, to):
			return true
	return super(from, to)


# At once, before it is put somewhere else. The physics moves the base a step later than the leaves, and an open one
# would be flung round its hinge.
func _shut_all() -> void:
	for leaf in leaves:
		leaf.set_angle(0)
	if toys:
		toys.look_at_doors()
	if _easing:
		_easing.kill()
	_straight = 0


# About a line a little over the road, as a body on springs does. The next go() shows it.
func _lean(by: Vector3) -> void:
	if _engine:
		by.x += _engine.load * PULLS * rock
	var middle := Vector3(0, .35, 0)
	var turned := Basis.from_euler(by)
	_sway = Transform3D(turned, middle - turned * middle)
	if speed == 0.0:                     # on the way the body leans with the next step, and _show() sets the wheels under it then
		_wheels()


func _show(distance: float) -> void:
	_spun = fmod(_spun - distance / RADIUS, TAU)
	for k in 4:
		_rises[k] = _rise(k, SEAT * (PLACES[k] as Vector3))
	_over = _drawn_over(global_position.x, global_position.z)
	_feel_kerb(distance)
	_dials()
	_wheels()


# Where each tyre meets the ground. The tracks and the spray follow from that (lib/wheel_marks.gd).
func _mark() -> void:
	for k in 4:
		var at: Vector3 = SEAT * (PLACES[k] as Vector3)
		_marks.roll(axles[k].get_instance_id(), global_transform * Vector3(at.x, _rises[k], at.z), .19, speed, .55 if _locked else 0.0)


# One thud for the front wheels, one for the back wheels. A kerb is measured along the way and never over one step, or a
# faster headset would feel more of them.
func _feel_kerb(distance: float) -> void:
	var stays := exp(-absf(distance) / KERB_WIDE)
	for k in 4:
		_rose[k] = _rose[k] * stays + _heights[k] - _stood[k]
		_stood[k] = _heights[k]
	for axle in 2:
		_smooth[axle] += absf(distance)
		var high := maxf(absf(_rose[axle * 2]), absf(_rose[axle * 2 + 1]))
		if _smooth[axle] > KERB_LONG and high > KERB:
			_smooth[axle] = 0
			say("drive_bump_2" if high > KERB_HIGH else "drive_bump_1", BUMP_LOUD + linear_to_db(clampf(absf(speed) * .25, .3, 1.0)))
			for c: XRController3D in _one.app.player.hands:
				Haptics.thud(c, clampf(.35 + absf(speed) * .05, .35, .8))


func _dials() -> void:
	if wheel:
		if wheel.hands_on() == 0:
			wheel.show_at(-_steer * WHEEL_LOCK)
		_needle.rotation.z = 2.16 - _flick - 4.32 * minf(absf(speed) * 2.237 / 80.0, 1.0)     # miles an hour, up to 80


# `down`: the gas and the brake, 0 to 1. Each hangs on its pin under the dashboard.
func _press_pedals(down: Vector2) -> void:
	if down == _feet:
		return
	_feet = down
	for i in 2:
		_pedals[i].rotation.x = PRESSED[i] * down[i]


# The tyres stand on the road and the shade lies on it, while the body leans over them. All of it hangs in the body, so
# who hides the car, as the film does, hides it whole. Turned, the front tyres stick up into the engine bay, so under an
# open hood they are shown straight.
func _wheels() -> void:
	var under := (_sway * SEAT).affine_inverse()
	var turned := Basis(Vector3.UP, -_share(_steer) * LOCK * (1.0 - _straight))
	for k in axles.size():
		var at: Vector3 = SEAT * (PLACES[k] as Vector3) + Vector3(0, _rises[k], 0)
		axles[k].transform = under * Transform3D(turned if k < 2 else Basis(), at)
		tyres[k].basis = Basis(Vector3.RIGHT, _spun)
	_shade.transform = under * SEAT.translated(Vector3.UP * _over)


func _straighten(to: float) -> void:
	if _easing:
		_easing.kill()
	_easing = create_tween().set_trans(Tween.TRANS_SINE)
	_easing.tween_method(func(share: float) -> void:
		_straight = share
		_wheels(), _straight, to, STRAIGHTEN)


# ---------- who sits in it ----------

# Metres from there to the driver's door, over the ground. INF: too far, on another floor, or behind a wall.
func door_from(point: Vector3) -> float:
	var p := to_local(point) - DOOR
	var far := Vector2(p.x, p.z).length()
	if far > REACH or p.y < .3 or p.y > 2.4:
		return INF
	_floor.from = point
	_floor.to = eye_point()
	_floor.collision_mask = Layers.WORLD | Layers.DOORS
	return far if get_world_3d().direct_space_state.intersect_ray(_floor).is_empty() else INF


func sit() -> void:
	_one.sit()


func begin() -> void:
	_walk.collision_layer = 0
	level_eye(true)
	driven = true
	_one._apply_lights()
	_one.washer_tank.visible = _one.washer_tank._hood.angle() > .01        # nobody in the seat sees it under the shut hood


func quit() -> void:
	speed = 0
	_vain = 0
	_push = 0
	_gas = 0
	horn(false)                          # your finger may still be on it
	_one.app.house.walls.cabin(0.0, null)
	if _engine:
		_engine.shut = 0.0
	if rolling:
		_set_off(false)
	_shift(0)
	_turn_key(false)
	_press_pedals(Vector2.ZERO)
	toys.leave()
	_one.wipers_off()
	driven = false
	_one.washer_tank.show()
	_one.braking = false
	_one._apply_lights()
	_show(0)
	_walk.collision_layer = Layers.FURNITURE
	level_eye(false)
	opened_inside = false
	_refused = false
	_called = false
	_forget_walls()
	_put_card_down()


func home_is_free() -> bool:
	return not _blocked(home * SEAT.affine_inverse())


# Who stands there is where it stands at home.
func lands_on(feet: Vector3) -> bool:
	return (home * _box).grow(BODY).has_point(feet + Vector3.UP * .5)


# What stands there is in its place at home, or in the garage doorway.
func needs(box: AABB) -> bool:
	return box.intersects(home * _box) or box.intersects(_one._opener.doorway())


# One physics step with you at the wheel.
func step(ask: Controls, dt: float) -> void:
	var was := global_transform
	var pace := speed
	if _loaded:
		_pass_hands()
	var wish := _wish(ask)
	var feet := _feet.lerp(Vector2(absf(wish), ask.brake), 1.0 - exp(-FOOT * dt))
	_press_pedals(feet if feet.distance_squared_to(_feet) > 1e-7 else _feet)
	if wish != 0.0 or rolling:
		_called = ask.by_hand and not rolling
	if wish == 0.0 and (_refused or not _called):
		_refused = false
		_called = false
		_woken = false
		_sent = false
		_creeps = false
		_least = INF
	elif (not rolling or state != READY or _refused and speed == 0.0) and not _may_go(signf(wish), ask.by_hand or _called, dt):
		wish = 0.0
	if _creeps:
		var most := CREEPS / (top if wish > 0.0 else top_back)
		wish = clampf(wish, -most, most)
	if wish != 0.0 and not ask.by_hand and speed * wish >= 0.0:
		_shift(int(signf(wish)))           # by stick the lever goes by itself
	_drive(_steering(ask, dt), wish, dt, ask.brake)
	if speed != 0.0:
		_mark()
		_clear_way()
	if _one.braking != (ask.brake > 0.0):
		_one.braking = ask.brake > 0.0
		_one.light_tail()
	_since_look += dt
	if rolling and _since_look > LOOKS_UP:
		_look_up()
	_work(wish if ask.brake == 0.0 else 0.0, pace, dt)
	_shut_in()
	_feel_behind(dt)
	_try(wish if ask.brake == 0.0 else 0.0, ask.by_hand, dt)      # held by the brake, it is not in front of a wall
	if rolling != (speed != 0.0 or wish != 0.0):
		_set_off(not rolling)
	_explain(dt)
	_settle(pace, dt)
	moved = _ease_eye(dt) or global_transform != was


# Nobody drives it, and it may still rock, or its engine runs: you can turn the key from outside. True until all is still.
func settle(dt: float) -> bool:
	return _settle(speed, dt)


func _settle(pace: float, dt: float) -> bool:
	var rocks := _rock(pace, dt)
	if rocks and speed == 0.0:
		go(global_transform)
	if _loaded:
		cargo.go(dt)
		if not rolling and not rocks:
			_unload()
	_hear(dt)
	return rocks or _engine != null and _engine.awake


# The way you want to go, -1 to 1. A stick pulled back brakes first. Let go and pulled again it goes back.
func _wish(ask: Controls) -> float:
	if ask.by_hand:
		if gear == 0 and rolling:          # you have pulled the lever to P
			ask.brake = 1.0
			return 0.0
		return ask.gas * (gear if gear else 1)     # which way it is from P, _may_go finds out
	if ask.stick.y >= 0.0:
		_slows = false
	elif speed > 0.0:
		_slows = true
	if _slows:
		ask.brake = maxf(ask.brake, -ask.stick.y)
		return 0.0
	return ask.stick.y


# A hand turns the wheel at once, a stick turns it before your eyes. Out of your hands it runs back while the car rolls.
func _steering(ask: Controls, dt: float) -> float:
	if ask.by_hand:
		_by_stick = false
		_steer = ask.steer
	elif ask.steer != 0.0:
		_by_stick = true
	elif speed == 0.0:
		return _steer
	elif not _by_stick:
		return move_toward(_steer, 0.0, minf(absf(speed), 4.0) * RUNS_BACK / WHEEL_LOCK * dt)
	return ask.steer


# ---------- before it sets off ----------

# One job after the other: all is shut, the engine runs, the lever leaves P. By stick the way is yours. A trigger knows no
# way: from P the car takes the one with room, and shows it to you before it moves. `way` is 0 when you have let it go
# before all was done: that goes on, and the next pull drives off.
func _may_go(way: float, by_hand: bool, dt: float) -> bool:
	if _refused or not _shut_leaves(dt, way != 0.0):
		return false
	if state != READY:
		if state == PARKED:
			_woken = true
			_turn_key(true)
		return false
	if rolling:                          # the key was turned off on the way
		return true
	var out: int = _one.way_out()
	if out and (gear == 0 or gear == out if by_hand else way == out):
		_wait_for_door(out)
		return false
	if by_hand and (gear == 0 or _woken):
		_refused = true
		if gear == 0:
			_shift(1 if _room_for(1.0, ROOM) >= _room_for(-1.0, ROOM) else -1)
		tell(&"ready")
		return false
	if way == 0.0:
		_refused = true
		return false
	if not _loaded:
		_loaded = true
		cargo.gather()
		_pass_hands()
	var room := _room_for(way, ROOM)
	if room == ROOM:
		_warned = 0
		return true
	var closed := _shut(way) and _shut(-way)
	var other := ROOM if _one.way_out() == int(-way) else _room_for(-way, ROOM)
	# Asked again it is meant so. And a card sends you only to where there is more room, or two of them would send you to and fro.
	if _warned == way or other <= room and not closed:
		_creeps = true
		return true
	_warned = way
	if closed:
		no_way(way, by_hand)
	else:
		refuse(&"gear" if by_hand else &"wall" if way > 0.0 else &"behind")
	return false


# Out of the shut garage: it sends for the door, once a pull, and waits. Who holds a trigger must let it go when the door
# is up, or the car would set off by surprise. A stick held that way means it.
func _wait_for_door(out: int) -> void:
	_woken = true
	_shift(out)
	if not _sent:
		_sent = true
		if _one.open_garage():
			tell(&"garage", 8.0)
		else:
			refuse(&"power")
	elif _one.door_waits():              # stopped on its way, by you or by a power cut
		_refused = true


# True when all of them are shut. A tall box may hold one open: then it gives up. For a hand it waits, as long as you ask.
func _shut_leaves(dt: float, asked: bool) -> bool:
	var open := 0.0
	var last: Hinge
	var hand: XRController3D
	for leaf in leaves:
		if leaf.body.freeze and absf(leaf.angle()) < Hinge.LATCHED:
			continue
		if leaf.holder == null:
			leaf.swing_shut(SHUTS)
		else:
			hand = leaf.holder
		open += absf(leaf.angle())
		last = leaf
	if last == null:
		return true
	_waits = 0.0 if open < _least - .001 else _waits + dt
	_least = minf(_least, open)
	if _waits > HELD_OPEN:
		_least = INF
		var why := &"hood" if last == _hood else &"trunk" if last in _one.lids else &"door"
		if hand and asked:
			Haptics.tick(hand, .5)
			tell(why)
		else:
			refuse(why)
	return false


# Gas, and it does not move. The clock stands while the garage door is on its way: that is what you wait for.
func _try(wish: float, by_hand: bool, dt: float) -> void:
	if _ended and global_position.distance_squared_to(_ended_at) > POCKET * POCKET:
		_forget_walls()
	if global_position.distance_squared_to(_tried_at) > LOOSE * LOOSE:
		_tried_at = global_position
		_tried = 0.0
	if wish == 0.0:
		_tried = 0.0
	elif _one._opener.heading == 0:
		_tried += dt
		if _tried > TRIES:
			no_way(signf(wish), by_hand)


# No way there, or no room to get out. You are told to go the other way, and only if that is shut too, or has come to its end
# close by, how to get to the street. That holds until it is out of there: between two walls it may still creep to and fro.
func no_way(way: float, by_hand: bool) -> void:
	_tried = 0.0
	_tried_at = global_position
	stuck = stuck or _ended == -way or _shut(-way)
	_ended = way
	_ended_at = global_position
	if stuck:
		refuse(&"street")
	elif way > 0.0:
		refuse(&"room" if by_hand or not &"pull" in _lines else &"pull")
	else:
		refuse(&"gear" if by_hand else &"behind")


# It has left them behind, or was put somewhere else.
func _forget_walls() -> void:
	stuck = false
	_warned = 0
	_ended = 0
	_tried = 0


# Not even a little way there. The garage door does not count: it goes up for you.
func _shut(way: float) -> bool:
	if _one.way_out() == int(way):
		return false
	if _room_for(way, A_LITTLE) < A_LITTLE:
		return true
	var was := _heights
	var there := _ride(Transform3D(Basis(Vector3.UP, global_rotation.y), global_position).translated_local(Vector3(0, 0, -way * A_LITTLE)))
	_heights = was
	return not there.is_finite() or _blocked(there)


# This push does nothing, and you are told why.
func refuse(why := &"") -> void:
	_refused = true
	_tap(TWO_TICKS)
	if why:
		tell(why)


func _tap(ticks: Array) -> void:
	for c: XRController3D in _one.app.player.hands:
		Haptics.play(c, ticks)


# On the road nothing opens, and what lies in it comes along.
func _set_off(on: bool) -> void:
	rolling = on
	if on and driven:
		learn(&"place")
		learn(&"go")
	if toys:
		toys.look_at_doors()
	_look_up()
	for door: Door in _one.doors:
		if door.bolted and not on and door.holder and door.body.freeze:       # a hand has waited at it, and it opens now
			_door_sound(door, "car_door_open", -4.0)
		door.bolted = on
	for lid: Hinge in _one.lids:
		lid.enabled = not on
	if _one.dashboard:
		_one.dashboard.glove_box.stays = on      # or its lid beats through its stops


# ---------- what lies in it ----------

# Player.carrier: what you let go in here. Standing, it falls as it does at home.
func keep(thing: Carried) -> bool:
	return _loaded and cargo.keep(thing)


# No room draws it on the way, wherever the car takes it.
func draw_with(thing: Carried, rides := true) -> void:
	_view.adrift(thing, rides)


func _pass_hands() -> void:
	for c: XRController3D in _one.app.player.hands:
		var thing := _one.app.grabber.held(c) as Carried
		if thing:
			cargo.let_pass(thing)


func _unload() -> void:
	if _loaded:
		_loaded = false
		cargo.let_out()


# ---------- its key and its engine ----------

# What the car moves by itself slips out of your hand.
func _let_go(grip: Holdable) -> void:
	if grip.holder:
		_one.app.grabber.finish_action(grip.holder)


# By itself: on as you ask it to go, off as you get out.
func _turn_key(on: bool) -> void:
	_let_go(_key)
	if _turning:
		_turning.kill()
	state = WAKING if on else PARKED
	if not on and _key.angle == 0.0:
		return
	_turning = create_tween().set_trans(Tween.TRANS_SINE)
	_turning.tween_method(_key.turn_to, _key.angle, KEY_WAY if on else 0.0, KEY_TIME)
	_turning.tween_callback(_crank if on else _die)


# The key has reached ON.
func _crank() -> void:
	state = WAKING
	say("car_key_turn", KEY_LOUD, 1.0, "voice", KEY_CLICKS)
	if _engine:
		_engine.start(CRANKS)
		_one.app.get_meta("town_driver").set_physics_process(true)      # it runs on, if nobody sits in it, too
	_turning = create_tween()
	_turning.tween_interval(CATCHES)
	_turning.tween_callback(_catch)


# The engine fires. Its needle jumps, the body rocks once, and by night its lamps go on.
func _catch() -> void:
	state = READY
	_one.look_out()                      # in the rain the wipers set off
	if _one.app._night and not _one.headlights_on:
		_lit = true
		_one.toggle_headlights()
	_tap(TWO_THUDS)
	_rocking += SHAKE * rock
	_turning = create_tween().set_trans(Tween.TRANS_SINE)
	_turning.tween_method(_flick_needle, 0.0, .16, .05).set_ease(Tween.EASE_OUT)
	_turning.tween_method(_flick_needle, .16, 0.0, .35)


func _flick_needle(by: float) -> void:
	_flick = by
	_dials()


# The key has reached OFF. On the way the car rolls out: the next pull starts it again.
func _die() -> void:
	if _turning:
		_turning.kill()
	_flick = 0
	_refused = state != PARKED
	state = PARKED
	if _lit and _one.headlights_on:
		_one.toggle_headlights()
	_lit = false
	say("car_key_turn", KEY_LOUD, 1.0, "voice", KEY_CLICKS)
	if _engine:
		_engine.stop(DIES)


# ---------- what you hear of it ----------

# At load. Each recording of the road is asked for here, once. One that is missing is silent, and its player is never made.
func _make_sounds() -> void:
	_voice = _player("voice", KEY * .001, AudioStreamPolyphonic.new())
	_voice.max_db = 6.0                  # it is nearer than a metre: that alone is more than Godot's usual ceiling
	_nose = _player("nose", NOSE, AudioStreamPolyphonic.new())
	_nose.max_db = 3.0 - HORN_LOUD       # with the horn's own loudness on top, that ceiling again
	# Its attack and then what is held, in one stream, so that no sample is missing between them. Both files are imported
	# uncompressed for that: 16 bits, one channel. The first car does it for both.
	var held := Sounds.looping("car_horn_hold") as AudioStreamWAV
	var attack := Sounds.stream("car_horn_start") as AudioStreamWAV
	if held and attack and held.loop_begin == 0:
		held.data = attack.data + held.data
		held.loop_begin = attack.data.size() / 2
		held.loop_end += held.loop_begin
	_horn = _player("horn", NOSE, held)
	if _horn:
		_horn.volume_db = HORN_LOUD
		_horn.pitch_scale = 1.0 if _one.sedan else 1.06    # recorded from a big old car. The wagon's is a semitone higher
	_road = _player("road", FLOOR, Sounds.looping("drive_road"))
	_skid = _player("skid", FRONT, Sounds.stream("drive_skid"))
	for take: String in ["drive_stop", "drive_bump_1", "drive_bump_2"]:
		Sounds.stream(take)
	if Sounds.stream("drive_start"):
		_engine = EngineVoice.new()
		_engine.name = "engine"
		prop.add_child(_engine)
		_engine.setup()
	_rests.one_shot = true
	_rests.wait_time = 4.0               # longer than any click, bump or thump
	_rests.timeout.connect(func() -> void:
		if _horn and _horn.playing:
			_rests.start()
			return
		_voice.stop()
		_nose.stop())
	add_child(_rests)


func _player(title: String, at: Vector3, stream: AudioStream) -> AudioStreamPlayer3D:
	if stream == null:
		return null
	var player := AudioStreamPlayer3D.new()
	player.name = title
	player.position = at
	player.stream = stream
	player.unit_size = 1.0
	player.attenuation_filter_db = 0.0   # Godot's own filter dulls what is soft, near or far
	prop.add_child(player)
	return player


# A sound that rides along, at the dash or at the "nose". `from`: so many seconds into the recording, for one whose click
# must be heard as it is seen and felt.
func say(sound: String, loud := 0.0, pitch := 1.0, at := "voice", from := 0.0) -> void:
	var take := Sounds.decoded(Sounds.stream(sound))
	if take == null:
		return
	var player := _nose if at == "nose" else _voice
	if not player.playing:
		player.play()
	(player.get_stream_playback() as AudioStreamPlaybackPolyphonic).play_stream(take, from, loud, pitch)
	_rests.start()


# It sounds until it is let go. A player begins and ends within one block of the mixer, and that is how fast a horn does.
func horn(on: bool) -> void:
	if _horn == null or _horn.playing == on:
		return
	if on:
		_horn.play()
		if not _nose.playing:
			_nose.play()                 # it waits for the end, which must come without a hole
		_rests.start()
	else:
		_horn.stop()
		say("car_horn_end", HORN_LOUD, _horn.pitch_scale, "nose")


# What the engine gets. You ask for a speed, not for gas: all of it while the car gains, and once it is as fast as it may be
# only what holds it there. Or it would roar all the way along a street.
func _work(wish: float, pace: float, dt: float) -> void:
	var gains := (absf(speed) - absf(pace)) / dt
	var works := 0.0
	if speed * wish >= 0.0 and gains > -.3:
		works = absf(wish) * (clampf(gains, CRUISES, 1.0) if absf(pace) > 1.0 else 1.0)
	_gas = works if works == 0.0 or works > _gas else move_toward(_gas, works, dt * EASES)


# How much of the cabin is shut: each open door takes a quarter off, and each open window, on the way too.
func _shut_in() -> void:
	var open := toys.open[0] + toys.open[1]
	if not rolling:
		for leaf in _openings:
			open += clampf(inverse_lerp(Hinge.LATCHED, SoundWalls.AJAR, absf(leaf.angle())), 0.0, 1.0)
	var walls: SoundWalls = _one.app.house.walls
	walls.cabin(maxf(1.0 - .25 * open, 0.0), prop)
	if _engine and _engine.shut != walls.cabin_share:
		_engine.shut = walls.cabin_share


# Once a step: the engine, the road under it, and the tyres while they slide.
func _hear(dt: float) -> void:
	if _engine:
		_engine.step(speed, _gas, gear, dt)
	var pace := absf(speed)
	if _road and pace > 0.0:
		if not _road.playing:
			_road.play(randf() * _road.stream.get_length())
		_road.volume_db = ROAD_LOUD + linear_to_db(pace / ROAD_PACE)
		_road.pitch_scale = lerpf(.8, 1.1, minf(pace / 12.0, 1.0))
	elif _road and _road.playing:
		_road.stop()
	if _skid == null:
		return
	if _locked and not _slippery and not _skid.playing and _land.on_road(global_position.x, global_position.z):
		_skid.volume_db = SKID_LOUD + linear_to_db(minf(pace / 8.0, 1.0))
		_skid.play(maxf(SKID_ENDS - pace / brake - soft * .5, 0.0))      # so that it ends as the car stands
	elif _skid.playing and not _locked and (pace > 2.0 or _gas > 0.0):
		_skid.volume_db -= LETS_GO * dt
		if _skid.volume_db < -60.0:
			_skid.stop()


# At once.
func _hush() -> void:
	for player: AudioStreamPlayer3D in [_voice, _nose, _horn, _road, _skid]:
		if player:
			player.stop()
	if _engine:
		_engine.silence()


# ---------- its lever ----------

func change_gear() -> void:
	if absf(speed) < STANDS and wheel.hands_on() > 0:
		_shift(1 if gear < 0 else -1)      # from P it is back: that is how you leave the drive


func _shift(to: int) -> void:
	if gear == to:
		return
	gear = to
	_let_go(_lever)
	_clack()
	_tap(TWO_TICKS if to < 0 else ONE_TICK)
	_swing_lever(GEARS.find(to), .12)


# By hand. While the car rolls it stays where it is.
func _push_lever(angle: float) -> void:
	if absf(speed) >= STANDS:
		_show_lever(GEARS.find(gear))
		if not _balked:
			_balked = true
			Haptics.thud(_lever.holder, .6)
		return
	_show_lever(angle / TOOTH)
	var to: int = GEARS[roundi(_tooth)]
	if to != gear:
		gear = to
		_clack()
		if to < 0:                         # the lever has ticked once already
			Haptics.play(_lever.holder, TWO_TICKS)


# Three recordings, in turn.
func _clack() -> void:
	_click = _click % 3 + 1
	say("car_gear_%d" % _click, GEAR_LOUD[_click - 1])


func _swing_lever(tooth: float, seconds: float) -> void:
	if _shifting:
		_shifting.kill()
	_shifting = create_tween().set_trans(Tween.TRANS_SINE)
	_shifting.tween_method(_show_lever, _tooth, tooth, seconds)


func _show_lever(tooth: float) -> void:
	_tooth = tooth
	_lever.show_at(TOOTH * tooth)
	_pointer.position.x = lerpf(LETTERS[0], LETTERS[1], tooth) if tooth < 1.0 else lerpf(LETTERS[1], LETTERS[2], tooth - 1.0)


# ---------- its card ----------

# It stands up, says one of its LINES, and lies down again. `then`: and another one after it. `again`: whatever you know already.
func tell(line: StringName, seconds := 4.0, then := &"", again := false) -> void:
	var next: Label3D = _lines.get(line)
	if next == null or not again and line in LEARNS and line in _one.app.settings.learned:
		if then:
			tell(then, seconds, &"", again)
		return
	if _telling:
		_telling.kill()
	_telling = create_tween()
	if _line and _line != next:
		_telling.tween_property(_card, "rotation:x", CARD_DOWN, .12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_telling.tween_callback(func() -> void:
		if _line:
			_line.hide()
		_line = next
		_line.show()
		_card.show())
	_telling.tween_property(_card, "rotation:x", CARD_UP, .28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_telling.tween_interval(seconds)
	if then:
		_telling.tween_callback(tell.bind(then, 4.0, &"", again))
	else:
		_telling.tween_callback(_put_card_down)


# You have done it: from now on you know it, after a restart, too.
func learn(line: StringName) -> void:
	var settings: Settings = _one.app.settings
	if not line in settings.learned:
		settings.learned.append(line)
		settings.save()


# A trigger does nothing without a hand on the wheel. Who has forgotten that is told again.
func _explain(dt: float) -> void:
	if rolling or wheel.hands_on() > 0:
		_vain = 0.0
		return
	if _vain > 0.0:
		_vain += dt
	else:
		for c: XRController3D in _one.app.player.hands:
			if c.get_has_tracking_data() and _one.app.grabber.held(c) == null and _one.app.grabber.trigger_analog(c) > Controls.PEDAL:
				_vain = dt
	if _vain > IN_VAIN:
		_vain = 0.0
		tell(&"go", 8.0, &"out", true)


func _put_card_down() -> void:
	if _line == null:
		return
	if _telling:
		_telling.kill()
	_telling = create_tween()
	_telling.tween_property(_card, "rotation:x", CARD_DOWN, .2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_telling.tween_callback(func() -> void:
		_line.hide()
		_line = null
		_card.hide())


# ---------- the road under it ----------

func _knock(pace: float) -> void:
	for c: XRController3D in _one.app.player.hands:
		Haptics.pulse(c, clampf(pace / top, .2, 1.), .12, 90.)
	_one.app.get_meta("town_driver").bumped(to_global(Vector3(0, 0, _bumper(signf(speed)))))


# Small things on the road roll aside before the bumper is there, each as fast as it must. The car is no wall that comes at
# them: the physics only finds it somewhere else in each step, and what it finds inside it flies or breaks.
func _clear_way() -> void:
	var way := signf(speed)
	var pace := absf(speed)
	var ahead := minf(pace * WARNED + AT_LEAST, seen)      # never through a wall
	var long := ceilf(ahead * 2.0) * .5
	if _sweep.size.z != long:            # built anew only for another pace
		_sweep.size = Vector3(size.x, 2.0, long)
	var bend := _bend()
	var goes := global_basis * Vector3(clampf(bend * (ahead * .5 + absf(_bumper(way) - wheel_at.y)), -1.0, 1.0), 0, -way).normalized()
	var across := goes.cross(global_basis.y)
	var from := to_global(Vector3(0, .4, _bumper(way)))
	_small.transform = Transform3D(Basis(across, across.cross(goes), -goes), from + goes * long * .5)
	var told := 0
	for found in get_world_3d().direct_space_state.intersect_shape(_small, ON_ROAD):
		var thing := Holdable.of(found.collider) as Carried
		if thing == null or thing.holder or thing.seat or thing.secured or thing.body.collision_layer & Layers.FURNITURE:
			continue                     # a tall one stops the car
		var middle := thing.body.global_transform * thing.box.get_center()
		if not thing.lies_still() and not HOME.has_point(Vector2(middle.x, middle.z)):
			# The solid street is a skin. Now and then the physics presses a can or a mug through it, and that would fall as far
			# as the net under the town (house.gd). One step later it lies on the street again and rolls on.
			var sunk := _ground(middle.x, middle.z) - middle.y
			if sunk > 0.0:
				sunk += _half(thing, Vector3.UP) + Roads.ROAD_RISE
				thing.body.global_position.y += sunk
				thing.body.linear_velocity.y = maxf(thing.body.linear_velocity.y, 0.0)
				middle.y += sunk
		var at := middle - from
		var gap := at.dot(goes) - _half(thing, goes)
		if gap > ahead:
			continue
		var drifts := thing.body.linear_velocity.dot(across)
		var to := signf(drifts) if absf(drifts) > .5 else 1.0 if at.dot(across) >= 0.0 else -1.0
		var out := size.x * .5 + BESIDE + _half(thing, across) - at.dot(across) * to
		if to == signf(bend):            # there the other axle cuts the corner
			out += absf(bend) * 2.0 * wheel_at.y * wheel_at.y
		var fast := minf(out * pace / maxf(gap, .01), ASIDE)
		if drifts * to > fast - .05:
			continue
		fast = minf(fast + SPARE, ASIDE)
		if thing.lies_still():           # it tips over and rolls
			thing.knock_free()
			thing.body.angular_velocity = goes * to * fast * .5 / thing.box.size.length()
		thing.body.linear_velocity += across * (to * fast - drifts)
		told += 1
		if told == AT_ONCE:
			break


# Metres from its middle to its edge, that way.
func _half(thing: Carried, that_way: Vector3) -> float:
	var b := thing.body.global_basis
	return Vector3(b.x.dot(that_way), b.y.dot(that_way), b.z.dot(that_way)).abs().dot(thing.box.size) * .5


# Backwards, both hands feel how near it is: most people cannot turn round in their chair.
func _feel_behind(dt: float) -> void:
	_since_tick += dt
	if speed < 0.0 and seen < WARNS and _since_tick > lerpf(TICKS.x, TICKS.y, seen / WARNS):
		_since_tick = 0.0
		for c: XRController3D in _one.app.player.hands:
			Haptics.tick(c, .3)


# ---------- its doors and lids ----------

# At the handle that is next to you: in the middle of a shut leaf it would belong to neither side.
func _door_sound(door: Door, take: String, loud: float, from := 0.0) -> void:
	_sound(take, door._knob_at(_one.app.player.head.global_position), loud, from, 1.0)


# A leaf that is home sooner than its recording comes to the blow: so much of its beginning is left out.
func _late(leaf: Hinge, hits: float) -> float:
	return maxf(hits - leaf.until_shut(), 0.0)


func lid_opened(lid: Hinge, at: Vector3) -> void:
	if lid == _hood:
		_sound("car_hood_open", at, -4.0)
	else:
		_sound("car_trunk_open", at, -4.0, .048)


# `weight`: 0 eased shut, 1 thrown.
func lid_shut(lid: Hinge, at: Vector3, weight: float) -> void:
	if lid == _hood:
		_sound("car_hood_shut", at, lerpf(-13.0, -3.0, weight), _late(lid, HOOD_HITS))
	else:
		_sound("car_trunk_shut", at, lerpf(-10.0, 0.0, weight), _late(lid, TRUNK_HITS))


# `from`: seconds into the recording, so that the lock is heard when it is seen and felt. `reach`: metres, heavy sheet
# metal out of doors.
func _sound(take: String, at: Vector3, loud: float, from := 0.0, reach := 4.0) -> void:
	var player := Sounds.play(take, at, loud)
	if player:
		player.unit_size = reach
		player.attenuation_filter_db = 0.0
		if from > 0.0:
			player.stop()                    # seek() does nothing in the frame it was started in
			player.play(from)
