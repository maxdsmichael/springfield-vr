# The fire hydrant in front of Town Hall, with a hose on it. It stands there all year: a fire can break
# out on any day.
#
# The nozzle hangs on a post beside it. Take it, and the flat canvas hose trails after it over the
# ground. The trigger opens the nozzle as far as you pull it, and letting go shuts it. Let go of the
# nozzle and it lies there for a few seconds, then goes back onto its post, so it can't be lost.
#
# The stream is the garden hose's (behaviours/garden_hose.gd), thrown harder: whatever its water does to
# a car, a hand or a fire, this one's does too. The water comes from the hydrant's own pipe on the town
# main (town/utilities/grid.gd), not through anybody's meter.
extends "res://behaviours/garden_hose.gd"

const MeshBuilder := preload("res://town/streetscape/mesh_builder.gd")
const StreetProps := preload("res://town/streetscape/street_props.gd")
const HYDRANT := Vector3(-58.60, -0.34, 88.78)
const POST := Vector3(-59.10, -0.34, 85.59)
const HANGS := Vector3(-59.10, 0.66, 85.68)      # the nozzle on its post: a metre up, for a seated hand too
const TILT := 25.0                               # degrees up, towards the roof
const LPS := 3.0                                 # litres a second with the trigger pulled all the way
const JOINTS := 45
const CUTS := 3                                  # rings drawn for each joint
const CANVAS := Color("#E2B552")
const HALF := Vector2(0.034, 0.007)              # half the canvas's breadth, and half its thickness
# The canvas cut across: its upper side, an edge, its underside and the other edge. Each has corners of its own,
# in one colour. A colour that changes across an edge this thin leaves bright and dark dots along it.
const SIDES := [Vector2(-1, 1), Vector2(1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, -1), Vector2(-1, 1)]
const SINKS := 4.0                               # metres a second: how fast slack hose drops to the ground
const SLIPS := 0.5                               # metres past the end of the hose: there it leaves your hand
const LIES := 4.0                                # seconds it lies where you let it go
const SWING := 0.9                               # seconds on its way back to the post
const PAVED := 0.04                              # metres that the square's paving is drawn above the ground you stand on
const ROOF := 2.5                                # metres above the ground: a surface up there sheds water, it keeps none
const SOAKS := 0.2                               # the share of a pool that runs off each second, so 15 litres lie here at most
const POOLS := 24                                # puddles lying about. With so many, new water runs straight off

var line := PackedVector3Array()                 # the hose, joint by joint, from the nozzle to the hydrant

var _site := ""                                  # the hydrant's pipe, for WaterDrain.supply
var _rest := PackedVector3Array()                # the hose laid out in its folds
var _joint := 0.0
var _low := PackedFloat32Array()                 # the ground under each joint
var _index := PackedInt32Array()
var _colours := PackedColorArray()
var _roar := AudioStreamPlayer3D.new()
var _loose := 0.0                                # seconds since it was let go
var _swing := -1.0                               # 0 to 1 on its way back, or else less than 0
var _from := Transform3D()                       # where the nozzle
var _from_line := PackedVector3Array()           # and the hose set out from


func setup(town: Node3D, _main: Node = null) -> void:
	app = town
	prop = self
	process_physics_priority = 1      # after the nozzle has followed the hand, and after its Water has landed what it was given
	_site = "hydrant/" + String(town.lots[town.index["C3-s2"]].block)
	jet_flow = LPS / Water.FULL
	jet_speed = [4.0, 24.0]
	jet_width = [0.008, 0.012]
	jet_spread = [0.020, 0.060]
	jet_step = 0.05
	jet_flight = 5.2                  # straight up and down again
	_radius = HALF.y + 0.002
	_build(town)
	_hang_nozzle(town.shells.paint)
	_add_water()
	water.falls = 30.0
	water.lands = _lands
	_roar.stream = Sounds.looping("water_run")
	_roar.unit_size = 2.5
	nozzle.body.add_child(_roar)
	_lay_out()
	_hose = _drawn("fire hose", town.shells.paint)
	_hose.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hose.visible = true
	nozzle.taken.connect(_on_nozzle_taken)
	nozzle.taken.connect(func(_hand: XRController3D):
		_swing = -1.0
		_loose = 0.0
		nozzle.set_physics_process(true))
	nozzle.put_back.connect(_swing_back)
	town.house.tidying.connect(tidy)
	_settle()


# The hydrant, the post and its two forks. The same paint as the rest of the street, so snow lies on them.
func _build(town: Node3D) -> void:
	var made := MeshBuilder.new()
	var red := Color("#D83B2D")
	var steel := Color("#8D959E")
	StreetProps.add_hydrant(made, Transform3D(Basis.IDENTITY, HYDRANT))
	made.add_lathe(Transform3D(Basis(Vector3.BACK, PI / 2.0), HYDRANT + Vector3(-0.175, 0.43, 0.0)),
			[[0.0, 0.054], [0.03, 0.054], [0.035, 0.044], [0.10, 0.044], [0.10, 0.030]], 8, Color("#D9A033"), false)
	var post := Transform3D(Basis.IDENTITY, POST)
	made.add_lathe(post, [[-0.05, 0.13], [0.025, 0.12]], 8, Color("#A5A7BA"), false, false)
	made.add_lathe(post, [[0.02, 0.045], [0.80, 0.045], [0.80, 0.047, Color.WHITE], [0.88, 0.047, Color.WHITE], [0.88, 0.045], [0.96, 0.045]], 8, red, false, false)
	var home := _home()
	made.add_box(home * Transform3D(Basis.IDENTITY, Vector3(0, -0.075, 0)), Vector3(0.034, 0.016, 0.24), red)
	for z: float in [-0.095, 0.10]:
		var r := 0.024 if z < 0.0 else 0.038          # the nozzle is slim there, or as wide as its coupling
		made.add_box(home * Transform3D(Basis.IDENTITY, Vector3(0, -0.044 - r * 0.5, z)), Vector3(0.026, 0.05 - r * 0.5, 0.022), steel)
		made.add_box(home * Transform3D(Basis.IDENTITY, Vector3(0, -r - 0.006, z)), Vector3(r * 2.0 + 0.024, 0.012, 0.022), steel)
		for side: float in [-1.0, 1.0]:
			made.add_box(home * Transform3D(Basis.IDENTITY, Vector3(side * (r + 0.007), -0.002, z)), Vector3(0.010, r * 2.0, 0.022), steel)
	var mesh := MeshInstance3D.new()
	mesh.name = "Hydrant and post"
	mesh.mesh = made.commit(town.landscape.outdoors)
	add_child(mesh)
	var solid := StaticBody3D.new()
	solid.collision_layer = Layers.FURNITURE | Layers.HAND_WORLD
	solid.collision_mask = 0
	for barrel: Array in [[HYDRANT, 0.16, 0.76], [POST, 0.05, 0.84]]:
		var shape := CollisionShape3D.new()
		shape.shape = CylinderShape3D.new()
		shape.shape.radius = barrel[1]
		shape.shape.height = barrel[2]
		shape.position = barrel[0] + Vector3.UP * barrel[2] * 0.5
		solid.add_child(shape)
	add_child(solid)


func _home() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(TILT)), HANGS)


# A plain brass branch pipe: the coupling behind with the canvas in it, a rubber grip round its middle, and the tip.
func _hang_nozzle(paint: Material) -> void:
	var brass := Color("#D9A033")
	var bright := Color("#F0C75C")
	var rubber := Color("#33343F")
	var made := MeshBuilder.new()
	made.add_lathe(Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO), [
		[-0.13, 0.030, CANVAS.darkened(0.28)], [-0.13, 0.030], [-0.13, 0.036], [-0.085, 0.036],
		[-0.085, 0.031, bright], [-0.05, 0.030, bright], [-0.05, 0.031, rubber], [0.045, 0.0265, rubber],
		[0.045, 0.0255, bright], [0.10, 0.0185, bright], [0.10, 0.022], [0.14, 0.021], [0.14, 0.014, rubber],
	], 12, brass)
	for side: float in [-1.0, 1.0]:
		made.add_box(Transform3D(Basis.IDENTITY, Vector3(side * 0.037, 0, 0.108)), Vector3(0.010, 0.016, 0.022), bright)
	var mesh := MeshInstance3D.new()
	mesh.name = "fire nozzle"
	mesh.mesh = made.commit(paint)
	mesh.transform = _home()
	add_child(mesh)
	nozzle = Carried.make(mesh, self, {"material": "metal", "mass": 1.4, "has_place": true})
	nozzle.secured = true             # a knock doesn't take it off its post
	nozzle.set_meta(&"hip", Vector3(0.20, -0.30, 0.0))      # where the mouse holds it (town/travel/travel.gd)
	_mouth = Vector3(0, 0, -0.14)
	_back = Vector3(0, 0, 0.125)


# Three folds on the lawn between the post and the hydrant, clear of the paths, the beds and the trees.
func _lay_out() -> void:
	var ground := POST.y + _radius
	var bend := Vector3(0, 0, 0.235)          # a half circle between two folds 0.35 m apart
	var laid := Curve3D.new()
	laid.bake_interval = 0.05
	var home := _home()
	laid.add_point(home * _back, Vector3.ZERO, home.basis * Vector3(0, 0, 0.36))
	laid.add_point(Vector3(-59.42, ground, 86.55), Vector3(0, 0, -0.45))
	laid.add_point(Vector3(-59.42, ground, 88.15), Vector3.ZERO, bend)
	laid.add_point(Vector3(-59.77, ground, 88.15), bend)
	laid.add_point(Vector3(-59.77, ground, 86.55), Vector3.ZERO, -bend)
	laid.add_point(Vector3(-60.12, ground, 86.55), -bend)
	laid.add_point(Vector3(-60.12, ground, 88.15), Vector3.ZERO, Vector3(0, 0, 0.45))
	laid.add_point(Vector3(-59.40, ground, 88.75), Vector3(-0.35, 0, 0), Vector3(0.18, 0, 0))
	laid.add_point(HYDRANT + Vector3(-0.27, 0.43, 0), Vector3(-0.22, 0, 0))
	_joint = laid.get_baked_length() / JOINTS
	_low.resize(JOINTS + 1)
	_low.fill(ground)
	for i in JOINTS + 1:
		_rest.append(laid.sample_baked(_joint * i))
	line = _rest.duplicate()
	var ring := SIDES.size()
	for i in JOINTS * CUTS + 1:
		for k in ring:
			_colours.append(CANVAS.darkened(0.28) if k / 2 % 2 else CANVAS)
			if i < JOINTS * CUTS and k % 2 == 0:
				var a := i * ring + k
				_index.append_array([a, a + ring, a + 1, a + 1, a + ring, a + ring + 1])


func _physics_process(dt: float) -> void:
	if _swing >= 0.0:
		if spraying:                  # put back in full spray: what was let out last has landed by now
			_stop_water()
		_go_back(dt)
		return
	var hand := nozzle.holder
	if hand:
		_keep_in_reach(hand)
		hand = nozzle.holder
	else:
		_loose += dt
		if _loose > LIES:
			_swing_back()
	_trail(dt)
	var pull := clampf(inverse_lerp(0.05, 0.95, app.grabber.trigger_analog(hand)), 0.0, 1.0) if hand else 0.0
	var litres := WaterDrain.supply(LPS * pull * dt, _site)
	if litres <= 0.0:
		if spraying:
			_stop_water()
		return
	spraying = true
	_spray(litres / (Water.FULL * dt), hand)
	_roar.volume_db = linear_to_db(clampf(litres / (LPS * dt), 0.05, 1.0))
	if not _roar.playing:
		_roar.play()


func _stop_water() -> void:
	super()
	_roar.stop()


# Three litres a second would lie here for good and spread for minutes, dearer every second. So it goes where
# water goes out of doors: a roof sheds it, and a pool on the ground runs off, the faster the deeper it is.
# All of it is written down for the storm drain of the lot it fell on.
func _lands(hit: Dictionary, litres: float, impact: RefCounted) -> Node3D:
	var at: Vector3 = hit.position
	var above: float = at.y - app._on_ground(at).y
	app.channels.set_rain(app.channels._rain)      # dry gutters sleep: they look for themselves whether to wake
	if above > ROOF or Water._puddles.size() >= POOLS and not Water.floor_sheet_at(at):
		WaterDrain.record_drain(WaterDrain.storm_at(at), litres, water.liquid, &"storm_runoff")
		return null
	if above < PAVED:
		at.y += PAVED
	var spill := Water.place_puddle(app, at, litres, water.liquid, hit.collider, true, impact)
	spill.soaks = SOAKS                            # and so does what it spills over an edge
	return spill


# At the end of the hose the nozzle comes no further. Walk on and it slips out of your hand.
func _keep_in_reach(hand: XRController3D) -> void:
	var tap := line[JOINTS]
	var end := nozzle.body.to_global(_back)
	var over := end.distance_to(tap) - _joint * (JOINTS - 1)
	if over <= 0.0:
		return
	var pull := (end - tap).normalized()
	nozzle.body.global_position -= pull * over
	nozzle.body.linear_velocity -= pull * maxf(nozzle.body.linear_velocity.dot(pull), 0.0)
	if over > SLIPS:
		app.grabber.release(hand)


# Each joint is pulled along by the one before it, and what isn't pulled stays where it lies: canvas
# doesn't slide on grass. Then the same from the hydrant's end, which never gives.
# ponytail: it goes round nothing. A post between two joints is drawn through; the garden hose's _route is
# the way to go if that ever shows.
func _trail(dt: float) -> void:
	var was := line.duplicate()
	line[0] = nozzle.body.to_global(_back)
	line[1] = line[0] - nozzle.body.global_basis * _tip * _joint      # stiff where it goes in
	line[1].y = maxf(line[1].y, _low[1])
	for i in range(2, JOINTS):
		var at := line[i]
		at.y = maxf(at.y - SINKS * dt, _low[i])
		var apart := line[i - 1].distance_to(at)
		if apart > _joint:
			at = line[i - 1] + (at - line[i - 1]) * (_joint / apart)
		line[i] = at
	for i in range(JOINTS - 1, 1, -1):
		var apart := line[i + 1].distance_to(line[i])
		if apart > _joint:
			line[i] = line[i + 1] + (line[i] - line[i + 1]) * (_joint / apart)
	var moved := false
	for i in JOINTS:
		if line[i].distance_squared_to(was[i]) > 1e-7:
			moved = true
			_low[i] = _floor_under(line[i] + Vector3.UP * 0.3) + _radius
	if moved:
		_draw_hose()


func _swing_back() -> void:
	_swing = 0.0
	_from = nozzle.body.global_transform
	_from_line = line.duplicate()
	nozzle.body.freeze = true
	Sounds.play("hose_rewind", nozzle.body.global_position, -8.0)
	set_physics_process(true)


func _go_back(dt: float) -> void:
	_swing = minf(_swing + dt / SWING, 1.0)
	if _swing == 1.0:
		Sounds.play("land_" + nozzle.kind.sound, HANGS, -12.0)
		_settle()
		return
	var t := smoothstep(0.0, 1.0, _swing)
	nozzle.body.global_transform = _from.interpolate_with(nozzle._home, t)
	for i in line.size():
		line[i] = _from_line[i].lerp(_rest[i], t)
	_draw_hose()


# On its post, the hose in its folds. Nothing runs until a hand takes it.
func _settle() -> void:
	_swing = -1.0
	nozzle.tidy()
	line = _rest.duplicate()
	_draw_hose()
	nozzle.set_physics_process(false)
	set_physics_process(false)


func tidy() -> void:
	if nozzle.holder:
		app.grabber.release(nozzle.holder)
	_stop_water()
	_settle()


# The canvas lies flat wherever the ground is, and hangs as it falls from the nozzle and the hydrant.
func _draw_hose() -> void:
	var rings := JOINTS * CUTS + 1
	var ring := SIDES.size()
	var points := PackedVector3Array()
	points.resize(rings)
	for i in rings:
		var k := mini(i / CUTS, JOINTS - 1)
		var a := line[k]
		var b := line[k + 1]
		var at := a.cubic_interpolate(b, line[maxi(k - 1, 0)], line[mini(k + 2, JOINTS)], float(i - k * CUTS) / CUTS)
		at.y = maxf(at.y, minf(a.y, b.y))      # the curve swings a little under where it meets the ground
		points[i] = at
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	verts.resize(rings * ring)
	normals.resize(rings * ring)
	var across := nozzle.body.global_basis.x
	for i in rings:
		var along := (points[mini(i + 1, rings - 1)] - points[maxi(i - 1, 0)]).normalized()
		var level := along.cross(Vector3.UP)
		across = across * 0.35 + (level if level.dot(across) >= 0.0 else -level)
		across = (across - along * across.dot(along)).normalized()
		var up := across.cross(along)
		for k in ring:
			var side: Vector2 = SIDES[k]
			var j := i * ring + k
			verts[j] = points[i] + across * (side.x * HALF.x) + up * (side.y * HALF.y)
			normals[j] = across * side.x if k / 2 % 2 else up * side.y
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = _colours
	arrays[Mesh.ARRAY_INDEX] = _index
	var mesh := _hose.mesh as ArrayMesh
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
