# What else a hand finds in the cabin of a family car: two sun visors that fold down, the garage's remote on yours and a map of
# the town behind the other one. The stalk of the indicators. Two front windows that wind down. And the lamp in the roof,
# which the doors switch. All of it rests until somebody touches it. The parts are drawn in lib/pc_shapes/cabins.gd and
# lib/car_dashboard.gd, so only the PC has them.
extends Node

const Turner := preload("res://lib/interact/turner.gd")
const FOLDS := deg_to_rad(82.0)          # a visor, from the roof to nearly upright: it faces your eyes
const SIGNALS := deg_to_rad(13.0)        # the stalk, up or down
const BLINKS := .36                      # seconds on, and as long off
const IN_BEND := .22                     # of all the way that the wheel turns: a bend, so the stalk comes back
const STRAIGHT := .07                    # as soon as it is this straight again
const TICK_LOUD := Vector2(-6.0, -7.0)   # dB, on and off
const ROUNDS := TAU * 1.5                # a crank, from shut to open
const CRANK_LOUD := [-3.0, -4.0, -4.0, -5.0]     # dB, of its four recordings,
const CRANKS := deg_to_rad(80.0)         # and so far from one to the next
const UPRIGHT := deg_to_rad(5.0)         # a window leans in with the roof. Down in the door it leans only this much
const STAYS_LIT := 8.0                   # seconds after the last door is shut

var visors: Array[Turner] = []           # the left one first
var stalk: Turner
var cranks: Array[Turner] = []
var open := PackedFloat32Array([0, 0])   # how far each front window is, 0 to 1
var blinks := 0                          # -1 left, 1 right
var lit := false                         # those lamps, just now
var _car: Node3D                         # family_car.gd,
var _one: Node                           # and what it belongs to (behaviours/marges_car.gd)
var _plates: Array[MeshInstance3D] = []  # the lit glass of the lamps outside, left and right,
var _arrows: Array[MeshInstance3D] = []  # and of those between the dials
var _blink := Timer.new()
var _bent := false                       # that bend has begun
var _back: Tween
var _doors: Array[Door] = []
var _panes: Array[MeshInstance3D] = []
var _solid: Array[CollisionShape3D] = [] # what of each pane stops a hand
var _skins: Array[CollisionShape3D] = [] # and of the door: all of it under a shut window,
var _whole: Array[Shape3D] = []
var _below: Array[Shape3D] = []          # and only what is below an open one
var _slots := PackedVector3Array()       # where a pane goes into its door,
var _rises := PackedVector3Array()       # and from there to its upper edge
var _wound := PackedFloat32Array([0, 0]) # where each crank was a moment ago,
var _creaked := PackedFloat32Array([0, 0])     # and at the last recording
var _winds: AudioStreamPlayer3D
var _map: MeshInstance3D
var _glows: MeshInstance3D               # the lit glass of the lamp in the roof
var _after := Timer.new()


# At load, while everything stands at rest.
func fit(car: Node3D) -> void:
	name = "Cabin toys"
	_car = car
	_one = car._one
	for side: String in ["left", "right"]:
		var visor: MeshInstance3D = _car.prop.get_node("visor " + side)
		visors.append(_turner(visor, Vector3.RIGHT, 0.0, FOLDS))
		visors[-1].within = .05
	_car.prop.get_node("garage remote").reparent(visors[0].part)
	_make_stalk()
	for door: Door in _one.doors:
		door.opened.connect(look_at_doors)
		door.shut.connect(look_at_doors)
	_glows = _one.dashboard.cabin_lamp(_car.prop)
	_after.one_shot = true
	_after.wait_time = STAYS_LIT
	_after.timeout.connect(_glows.hide)
	add_child(_after)


func _turner(part: Node3D, axis: Vector3, low: float, high: float) -> Turner:
	var grip := Turner.new()
	grip.axis = axis
	grip.low = low
	grip.high = high
	part.add_child(grip)
	return grip


# When the town stands, and the doors have the drawing that they keep.
func start(town: Node) -> void:
	_map = _one.dashboard.town_map(visors[1].part, town.roads, town.lots)
	_map.hide()                          # it lies against the roof
	visors[1].moved.connect(func(angle: float) -> void: _map.visible = angle > .1)
	for i in 2:
		_cut_window(i)
	_winds = _car._player("winds", Vector3.ZERO, Sounds.stream("car_window_crank_1"))
	for take in 4:
		Sounds.stream("car_window_crank_%d" % (take + 1))


# ---------- the indicators ----------

func _make_stalk() -> void:
	stalk = _turner(_car.prop.get_node("indicator lever"), Vector3.FORWARD, -SIGNALS, SIGNALS)
	stalk.stops = [-SIGNALS, 0.0, SIGNALS]      # as on every car: down is left, up is right
	stalk.moved.connect(func(angle: float) -> void: _signal(roundi(angle / SIGNALS)))
	stalk.taken.connect(func(_c: XRController3D) -> void:
		if _back:
			_back.kill())
	stalk.allowed = func(_c: XRController3D) -> bool: return _car.driven      # nobody would switch them off
	_plates = _one.dashboard.signals(_car.prop)
	for i in 2:
		_arrows.append(_one.dashboard.arrow(_car.prop, i * 2 - 1))
		var lamps: Array[Vector4] = []
		for place: Array in _one.dashboard.SIGNALS[_one.sedan]:
			var at: Vector3 = place[0] * .001
			lamps.append(Vector4(at.x * (i * 2 - 1), at.y, at.z, place[1].x * .0006))
		_plates[i].material_override = _one._lit(_plates[i], lamps, Color(1.0, .74, .26), Color(1.0, .46, .06))
	_blink.wait_time = BLINKS
	_blink.timeout.connect(_tick)
	add_child(_blink)


# To the left, to the right, or 0: off. They light up at once.
func _signal(way: int) -> void:
	if way == blinks:
		return
	if lit:
		_show(false)
	blinks = way
	_bent = false
	if way:
		_show(true)
		_blink.start()
	else:
		_blink.stop()


func _show(on: bool) -> void:
	lit = on
	_plates[int(blinks > 0)].visible = on
	_arrows[int(blinks > 0)].visible = on
	_car.say("car_indicator_on" if on else "car_indicator_off", TICK_LOUD.x if on else TICK_LOUD.y)


# Round the corner and straight again, the wheel takes the stalk back.
func _tick() -> void:
	_show(not lit)
	var bend: float = _car._steer * blinks
	_bent = _bent or bend > IN_BEND
	if _bent and bend < STRAIGHT:
		_center()


func _center() -> void:
	_car._let_go(stalk)
	_signal(0)
	if _back:
		_back.kill()
	_back = create_tween().set_trans(Tween.TRANS_SINE)
	_back.tween_method(stalk.show_at, stalk.angle, 0.0, .08)


# ---------- the front windows ----------

# The glass becomes a part of its own, with a solid shape of its own. What is solid of the door ends below it from now on: a
# hand or a ball passes through an open window.
func _cut_window(i: int) -> void:
	var door: Door = _one.doors.filter(func(d: Door) -> bool: return String(d.part.name).ends_with("front " + ["left", "right"][i]))[0]
	var part := door.part as MeshInstance3D
	var worn: Array[Material] = []
	for s in part.mesh.get_surface_count():
		worn.append(part.get_surface_override_material(s))
	var glass: Array = part.get_meta("glass_surfaces")
	var pane := MeshInstance3D.new()
	pane.name = "window glass"
	var panel := part.mesh
	_car._dress(pane, _only(panel, glass), worn)
	_car._dress(part, _only(panel, range(worn.size()).filter(func(s: int) -> bool: return not s in glass)), worn)
	part.set_meta("glass_surfaces", [])
	pane.set_meta("no_ink", true)
	part.add_child(pane)
	_doors.append(door)
	_panes.append(pane)

	var points := pane.mesh.get_faces()
	var box := pane.mesh.get_aabb()
	var ends := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])       # the middle of its lower edge, and of its upper one
	for end in 2:
		var edge := Array(points).filter(func(p: Vector3) -> bool: return absf(p.y - (box.end.y if end else box.position.y)) < .01)
		for p: Vector3 in edge:
			ends[end] += Vector3(p.x, p.y, 0) / edge.size()
	_slots.append(ends[0])
	_rises.append(ends[1] - ends[0])

	var skin := door.body.get_child(0) as CollisionShape3D
	var below := PackedVector3Array()
	for s in panel.get_surface_count():
		for p: Vector3 in panel.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			if p.y < box.position.y:
				below.append(p)
	_skins.append(skin)
	_whole.append(skin.shape)
	_below.append(_hull(below))
	var solid := CollisionShape3D.new()
	solid.shape = _hull(points)
	solid.disabled = true
	door.body.add_child(solid)
	_solid.append(solid)

	cranks.append(_turner(part.get_node("window crank"), Vector3.LEFT if i else Vector3.RIGHT, 0.0, ROUNDS))
	cranks[i].within = .05
	cranks[i].knob = AABB(Vector3(-.075 if i else .043, -.0195, .0775), Vector3(.032, .039, .039))
	cranks[i].moved.connect(_wind.bind(i))
	_car.wheel.others.append(cranks[i].part)


func _only(mesh: ArrayMesh, surfaces: Array) -> ArrayMesh:
	var some := ArrayMesh.new()
	for s: int in surfaces:
		some.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(s), [], {}, Stuff.kept(mesh, s))
		some.surface_set_name(some.get_surface_count() - 1, mesh.surface_get_name(s))
		some.surface_set_material(some.get_surface_count() - 1, mesh.surface_get_material(s))
	some.set_meta("from", PackedInt32Array(surfaces))
	return some


func _hull(points: PackedVector3Array) -> ConvexPolygonShape3D:
	var cloud := ArrayMesh.new()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	cloud.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, data)
	return cloud.create_convex_shape()


# As the hand turns it.
func _wind(angle: float, i: int) -> void:
	var turned := angle - _wound[i]
	_wound[i] = angle
	_lower(i, angle / ROUNDS)
	# Your hand goes round with the knob, but it does not tip over with the arm: the knob turns in it.
	var anchor: Node3D = _one.app.grabber.anchor_of(cranks[i].holder)
	if anchor:
		var palm := anchor.transform * Hands.GRIP
		var stays := Basis(cranks[i].axis, -turned) * anchor.transform.basis
		anchor.transform = Transform3D(stays, palm - stays * Hands.GRIP)
	if absf(angle - _creaked[i]) > CRANKS:
		_creaked[i] = angle
		if _winds and not _winds.playing:
			var take := randi() % 4
			_winds.position = _car.prop.to_local(cranks[i].part.global_position)
			_winds.stream = Sounds.stream("car_window_crank_%d" % (take + 1))
			_winds.volume_db = CRANK_LOUD[take]
			_winds.play()


# It goes down through its slot, and stands up in the door on the way: that has no room for glass that leans.
func _lower(i: int, share: float) -> void:
	open[i] = share
	var rise := _rises[i]
	var turned := Basis(Vector3.BACK, signf(rise.x) * maxf(atan2(absf(rise.x), rise.y) - UPRIGHT, 0.0) * share * share)
	var lies := Transform3D(turned, _slots[i] - turned * (_slots[i] + rise * share))
	_panes[i].transform = lies
	_solid[i].transform = lies
	_solid[i].disabled = share == 0.0
	_skins[i].shape = _whole[i] if share == 0.0 else _below[i]
	var hole := _panes[i].mesh.get_aabb()      # over its upper edge the door has nothing that a hand could push or rap on
	hole.size.y = rise.y * share
	hole.position.y = _slots[i].y + rise.y - hole.size.y
	_doors[i].hole = hole


# ---------- the lamp in the roof ----------

# On with an open door, and a while after the last one is shut. On the way it is off.
func look_at_doors() -> void:
	if _car.rolling:
		_after.stop()
		_glows.hide()
	elif _one.doors.any(func(door: Door) -> bool: return absf(door.angle()) > Hinge.LATCHED):
		_after.stop()
		_glows.show()
	elif _glows.visible and _after.is_stopped():
		_after.start()


# ---------- with the car ----------

# Nobody sits in it: nothing blinks on alone.
func leave() -> void:
	if blinks:
		_center()


# As in the morning.
func tidy() -> void:
	leave()
	for grip: Turner in visors + cranks:
		_car._let_go(grip)
		grip.show_at(0)
	for i in cranks.size():
		_wound[i] = 0
		_creaked[i] = 0
		_lower(i, 0)
	if _map:
		_map.hide()
	_after.stop()
	_glows.hide()
