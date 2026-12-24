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
const SPLASH := 0.45                             # metres round the middle of the jet that it wets up there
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
	_roof_the_hall()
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


# Nobody but this jet gets up to the hall's gable and dome. For everybody else they are only drawn
# (town/opening/civic.gd).
func _roof_the_hall() -> void:
	var gable := PackedVector3Array()
	for z: float in [52.70, 55.85]:
		gable.append_array([Vector3(-60.64, 11.17, z), Vector3(-49.36, 11.17, z), Vector3(-55, 13.23, z)])
	var dome := PackedVector3Array()
	for ring: Vector2 in [Vector2(3.6, 12.46), Vector2(3.5, 13.4), Vector2(2.9, 15.1), Vector2(1.5, 16.1)]:
		for i in 16:
			dome.append(Vector3(-55, ring.y, 50) + Vector3.BACK.rotated(Vector3.UP, TAU * i / 16) * ring.x)
	var body := StaticBody3D.new()
	body.name = "Town Hall gable and dome"
	body.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	body.collision_mask = 0
	body.set_meta("surface", "stone")
	for points: PackedVector3Array in [gable, dome]:
		var collider := CollisionShape3D.new()
		collider.shape = ConvexPolygonShape3D.new()
		collider.shape.points = points
		body.add_child(collider)
	add_child(body)


# The hydrant with its brass hose coupling, and the cast-iron post whose forked cradle carries the playpipe.
# The same paint as the rest of the street, so snow lies on them.
func _build(town: Node3D) -> void:
	var made := MeshBuilder.new()
	StreetProps.add_hydrant(made, Transform3D(Basis.IDENTITY, HYDRANT))
	_add_hydrant_tap(made)
	_add_post_and_cradle(made)
	var mesh := MeshInstance3D.new()
	mesh.name = "Hydrant and post"
	mesh.mesh = made.commit(town.landscape.outdoors)
	add_child(mesh)
	var solid := StaticBody3D.new()
	solid.collision_layer = Layers.FURNITURE | Layers.HAND_WORLD
	solid.collision_mask = 0
	for barrel: Array in [
		[HYDRANT, 0.16, 0.76],
		[POST, 0.145, 0.22],
		[POST, 0.052, 0.924],
	]:
		var origin: Vector3 = barrel[0]
		var rad: float = barrel[1]
		var height: float = barrel[2]
		var cyl := CylinderShape3D.new()
		cyl.radius = rad
		cyl.height = height
		var shape := CollisionShape3D.new()
		shape.shape = cyl
		shape.position = origin + Vector3.UP * height * 0.5
		solid.add_child(shape)
	var tap_cyl := CylinderShape3D.new()
	tap_cyl.radius = 0.058
	tap_cyl.height = 0.13
	var tap_shape := CollisionShape3D.new()
	tap_shape.shape = tap_cyl
	tap_shape.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), HYDRANT + Vector3(-0.205, 0.43, 0.0))
	solid.add_child(tap_shape)
	# Under-yoke box matches the cantilevered bracket while staying clear below the nozzle's lift path.
	var yoke_box := BoxShape3D.new()
	yoke_box.size = Vector3(0.080, 0.034, 0.172)
	var yoke_shape := CollisionShape3D.new()
	yoke_shape.shape = yoke_box
	yoke_shape.transform = _home() * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.060, -0.004))
	solid.add_child(yoke_shape)
	add_child(solid)


# Bridges the hydrant barrel to the canvas hose with a lugged brass swivel coupling and wire-bound cuff.
func _add_hydrant_tap(made: RefCounted) -> void:
	var red := Color("#D83B2D")
	var red_dark := Color("#A9291E")
	var brass := Color("#D9A033")
	var brass_dark := Color("#A8761E")
	var bright := Color("#F0C75C")
	var wire := Color("#C2C9D0")
	var canvas_shade := CANVAS.darkened(0.26)
	var tap_xf := Transform3D(Basis(Vector3.BACK, PI * 0.5), HYDRANT + Vector3(0.0, 0.43, 0.0))
	made.add_lathe(tap_xf, [
		[0.088, 0.056, red_dark],
		[0.120, 0.053, red],
		[0.144, 0.050, red_dark],
		[0.147, 0.058, brass_dark],
		[0.151, 0.059, brass],
		[0.177, 0.059, brass],
		[0.181, 0.049, brass_dark],
		[0.183, 0.047, bright],
		[0.214, 0.039, bright],
		[0.228, 0.036, brass_dark],
		[0.230, 0.0372, CANVAS],
		[0.238, 0.0366, CANVAS],
		[0.240, 0.0384, wire],
		[0.244, 0.0384, wire],
		[0.246, 0.0358, canvas_shade],
		[0.253, 0.0358, canvas_shade],
		[0.255, 0.0384, wire],
		[0.259, 0.0384, wire],
		[0.261, 0.0366, CANVAS],
		[0.275, 0.0372, CANVAS],
		[0.275, 0.0120, canvas_shade],
	], 12, brass, true, false, true)
	# Top and bottom spanner rocker lugs on the swivel ring (enclosing the hydrant's cap-lug bar cleanly).
	made.add_bevel_box_y(
		Transform3D(Basis.IDENTITY, HYDRANT + Vector3(-0.162, 0.43, 0.0)),
		0.030, -0.066, 0.066, 0.032, 0.006, brass_dark, bright
	)
	made.add_tube(
		PackedVector3Array([
			HYDRANT + Vector3(-0.249, 0.420, 0.036),
			HYDRANT + Vector3(-0.252, 0.413, 0.043),
			HYDRANT + Vector3(-0.257, 0.407, 0.040),
		]),
		PackedFloat32Array([0.0024, 0.0020, 0.0012]),
		5, wire, wire.darkened(0.15)
	)


# Cast-iron standpipe post with a bolted flared foot, rounded dome cap, askew civic tag, and bolted fork cradle.
func _add_post_and_cradle(made: RefCounted) -> void:
	var red := Color("#D83B2D")
	var red_dark := Color("#A9291E")
	var red_bright := Color("#E54B3C")
	var band_white := Color("#F4F6FA")
	var iron := Color("#464F5B")
	var iron_dark := Color("#303640")
	var steel := Color("#76808C")
	var bolt := Color("#9AA3AE")
	var pad_col := Color("#A5A7BA")
	var post := Transform3D(Basis.IDENTITY, POST)

	# Concrete octagonal lawn plinth.
	made.add_lathe(post, [[-0.05, 0.165], [0.018, 0.160], [0.024, 0.148]], 8, pad_col, false, false, true)

	# Flared cast-iron bell foot, column shaft, pipe strap, beaded white band, clamp sleeve, and dome cap.
	made.add_lathe(post, [
		[0.024, 0.138, red_dark],
		[0.046, 0.135, red],
		[0.046, 0.103, red_dark],
		[0.092, 0.084, red],
		[0.150, 0.062, red],
		[0.196, 0.051, red],
		[0.204, 0.059, red_dark],
		[0.220, 0.059, red],
		[0.230, 0.048, red_dark],
		[0.578, 0.0465, red],
		[0.581, 0.0505, iron_dark],
		[0.605, 0.0505, iron],
		[0.608, 0.0465, red_dark],
		[0.640, 0.0462, red],
		[0.646, 0.0495, red],
		[0.652, 0.0475, band_white],
		[0.736, 0.0475, band_white],
		[0.742, 0.0495, red],
		[0.748, 0.0455, red_dark],
		[0.772, 0.0455, red],
		[0.777, 0.0545, iron_dark],
		[0.833, 0.0545, iron],
		[0.838, 0.0455, red_dark],
		[0.858, 0.0455, red],
		[0.864, 0.0525, red_dark],
		[0.874, 0.0525, red],
		[0.880, 0.0485, red_bright],
		[0.895, 0.0440, red_bright],
		[0.908, 0.0355, red_bright],
		[0.918, 0.0225, red_bright],
		[0.925, 0.0, red_bright],
	], 12, red, true, false, false)

	# Four base anchor bolts; one sits on an oversized square maintenance washer for small-town character.
	for bi in 4:
		var ang := TAU * float(bi) / 4.0 + PI * 0.25
		var b_xf := post * Transform3D(Basis.IDENTITY, Vector3(cos(ang) * 0.119, 0.0, sin(ang) * 0.119))
		if bi == 0:
			made.add_box_y(b_xf * Transform3D(Basis(Vector3.UP, 0.30), Vector3.ZERO), 0.030, 0.041, 0.053, 0.030, Color("#B4BCC4"))
			made.add_lathe(b_xf, [[0.053, 0.0105], [0.069, 0.0105]], 6, bolt, false, false, true)
		else:
			made.add_lathe(b_xf, [[0.046, 0.014], [0.052, 0.014]], 8, iron, false, false, true)
			made.add_lathe(b_xf, [[0.052, 0.0105], [0.068, 0.0105]], 6, bolt, false, false, true)

	# Slightly crooked civic enamel instruction tag strapped below the white band.
	var tag_yaw := Basis(Vector3.UP, deg_to_rad(55.0))
	var tag_xf := post * Transform3D(tag_yaw * Basis(Vector3.BACK, deg_to_rad(-5.0)), tag_yaw * Vector3(0.0, 0.593, 0.056))
	made.add_box(post * Transform3D(tag_yaw, tag_yaw * Vector3(0.0, 0.593, 0.050)), Vector3(0.020, 0.018, 0.010), iron)
	made.add_box(tag_xf, Vector3(0.072, 0.048, 0.008), Color("#F4F1E6"))
	made.add_box(tag_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.013, 0.0035)), Vector3(0.062, 0.012, 0.008), red)
	made.add_box(tag_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.007, 0.0035)), Vector3(0.048, 0.007, 0.008), iron_dark)
	for rx: float in [-0.027, 0.027]:
		made.add_box(tag_xf * Transform3D(Basis.IDENTITY, Vector3(rx, -0.015, 0.0035)), Vector3(0.006, 0.006, 0.008), bolt)

	# Split clamping ears and twin hex pinch-bolts on the back (-Z) of the cradle collar.
	for ear_s: float in [-1.0, 1.0]:
		made.add_box(post * Transform3D(Basis.IDENTITY, Vector3(ear_s * 0.010, 0.805, -0.058)), Vector3(0.010, 0.054, 0.028), iron)
	for by: float in [0.792, 0.818]:
		var b_row := post * Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.0, by, -0.060))
		made.add_lathe(b_row, [[-0.024, 0.008], [-0.015, 0.008]], 6, bolt, false, true, false)
		made.add_lathe(b_row, [[-0.015, 0.0045], [0.015, 0.0045]], 6, bolt, false, false, false)
		made.add_lathe(b_row, [[0.015, 0.008], [0.023, 0.008]], 6, bolt, false, false, true)

	# Triangulated cast-iron cantilever bracket and tilted cradle spine carrying the two U-forks.
	var home := _home()
	made.add_tube(
		PackedVector3Array([
			home * Vector3(0.0, -0.051, -0.100),
			home * Vector3(0.0, -0.051, -0.094),
			home * Vector3(0.0, -0.051, 0.072),
			home * Vector3(0.0, -0.051, 0.078),
		]),
		PackedFloat32Array([0.005, 0.011, 0.011, 0.005]),
		8, iron, steel
	)
	made.add_tube(
		PackedVector3Array([
			POST + Vector3(0.0, 0.820, 0.046),
			POST + Vector3(0.0, 0.838, 0.076),
			POST + Vector3(0.0, 0.888, 0.080),
			home * Vector3(0.0, -0.051, -0.010),
		]),
		PackedFloat32Array([0.014, 0.0125, 0.0115, 0.011]),
		8, iron_dark, iron
	)
	made.add_tube(
		PackedVector3Array([
			POST + Vector3(0.0, 0.785, 0.046),
			POST + Vector3(0.0, 0.855, 0.092),
			home * Vector3(0.0, -0.051, 0.066),
		]),
		PackedFloat32Array([0.012, 0.010, 0.0105]),
		6, iron_dark, iron
	)
	_add_cradle_fork(made, home, -0.090, 0.0235, iron, steel)
	_add_cradle_fork(made, home, 0.066, 0.0295, iron, steel)


# Builds one U-shaped cradle fork with flared horn tips and a proud rubber saddle cushion.
func _add_cradle_fork(made: RefCounted, home: Transform3D, hz: float, r_noz: float, iron: Color, steel: Color) -> void:
	var rubber_pad := Color("#252730")
	var r_u := r_noz + 0.0102
	made.add_lathe(
		home * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, hz)),
		[[-0.051, 0.011], [-(r_noz + 0.008), 0.010]],
		8, iron, true, false, false
	)
	made.add_tube(
		PackedVector3Array([
			home * Vector3(-(r_u + 0.009), 0.018, hz),
			home * Vector3(-(r_u + 0.005), 0.011, hz),
			home * Vector3(-r_u, 0.0, hz),
			home * Vector3(cos(deg_to_rad(-155.0)) * r_u, sin(deg_to_rad(-155.0)) * r_u, hz),
			home * Vector3(cos(deg_to_rad(-122.0)) * r_u, sin(deg_to_rad(-122.0)) * r_u, hz),
			home * Vector3(0.0, -r_u, hz),
			home * Vector3(cos(deg_to_rad(-58.0)) * r_u, sin(deg_to_rad(-58.0)) * r_u, hz),
			home * Vector3(cos(deg_to_rad(-25.0)) * r_u, sin(deg_to_rad(-25.0)) * r_u, hz),
			home * Vector3(r_u, 0.0, hz),
			home * Vector3(r_u + 0.005, 0.011, hz),
			home * Vector3(r_u + 0.009, 0.018, hz),
		]),
		PackedFloat32Array([0.0052, 0.0070, 0.0068, 0.0068, 0.0070, 0.0074, 0.0070, 0.0068, 0.0068, 0.0070, 0.0052]),
		8, steel, steel
	)
	var r_in := r_noz + 0.0004
	var r_out := r_noz + 0.0048
	var z_f := hz - 0.011
	var z_b := hz + 0.011
	var pad_segs := 6
	var fwd_n := -(home.basis * Vector3.BACK).normalized()
	var back_n := (home.basis * Vector3.BACK).normalized()
	for i in pad_segs:
		var a0 := deg_to_rad(lerpf(-146.0, -34.0, float(i) / float(pad_segs)))
		var a1 := deg_to_rad(lerpf(-146.0, -34.0, float(i + 1) / float(pad_segs)))
		var d0 := Vector3(cos(a0), sin(a0), 0.0)
		var d1 := Vector3(cos(a1), sin(a1), 0.0)
		var rad_n := (home.basis * (d0 + d1)).normalized()
		var if0 := home * (d0 * r_in + Vector3(0.0, 0.0, z_f))
		var ib0 := home * (d0 * r_in + Vector3(0.0, 0.0, z_b))
		var of0 := home * (d0 * r_out + Vector3(0.0, 0.0, z_f))
		var ob0 := home * (d0 * r_out + Vector3(0.0, 0.0, z_b))
		var if1 := home * (d1 * r_in + Vector3(0.0, 0.0, z_f))
		var ib1 := home * (d1 * r_in + Vector3(0.0, 0.0, z_b))
		var of1 := home * (d1 * r_out + Vector3(0.0, 0.0, z_f))
		var ob1 := home * (d1 * r_out + Vector3(0.0, 0.0, z_b))
		made.add_flat_quad(if0, ib0, ib1, if1, -rad_n, rubber_pad)
		made.add_flat_quad(of0, of1, ob1, ob0, rad_n, rubber_pad)
		made.add_flat_quad(of0, if0, if1, of1, fwd_n, rubber_pad)
		made.add_flat_quad(ib0, ob0, ob1, ib1, back_n, rubber_pad)
		if i == 0:
			var cap0_n := -(home.basis * Vector3(-sin(a0), cos(a0), 0.0)).normalized()
			made.add_flat_quad(of0, ob0, ib0, if0, cap0_n, rubber_pad)
		if i == pad_segs - 1:
			var cap1_n := (home.basis * Vector3(-sin(a1), cos(a1), 0.0)).normalized()
			made.add_flat_quad(if1, ib1, ob1, of1, cap1_n, rubber_pad)


func _home() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(TILT)), HANGS)


# Brass fire playpipe: tapered discharge tip with rolled lip and hollow bore, staggered knurled collar,
# moulded black rubber barrel, lugged swivel coupling, and wire-bound yellow canvas cuff.
# Protruding side/bale handles are omitted so neither left nor right VR hand clips through them on the grip.
func _hang_nozzle(paint: Material) -> void:
	var brass := Color("#D9A033")
	var brass_dark := Color("#A8761E")
	var bright := Color("#F0C75C")
	var rubber := Color("#2D2E38")
	var rubber_groove := Color("#1E1F27")
	var bore := Color("#16171E")
	var wire := Color("#C2C9D0")
	var canvas_shade := CANVAS.darkened(0.26)
	var made := MeshBuilder.new()
	var axis_xf := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO)

	made.add_lathe(axis_xf, [
		[-0.135, 0.0120, canvas_shade],
		[-0.135, 0.0368, CANVAS],
		[-0.129, 0.0362, CANVAS],
		[-0.127, 0.0378, wire],
		[-0.124, 0.0378, wire],
		[-0.122, 0.0352, canvas_shade],
		[-0.119, 0.0352, canvas_shade],
		[-0.117, 0.0378, wire],
		[-0.114, 0.0378, wire],
		[-0.112, 0.0358, CANVAS],
		[-0.111, 0.0385, brass_dark],
		[-0.093, 0.0385, brass],
		[-0.0915, 0.0340, brass_dark],
		[-0.090, 0.0370, brass],
		[-0.088, 0.0365, brass],
		[-0.085, 0.0298, brass_dark],
		[-0.053, 0.0295, bright],
		[-0.051, 0.0315, brass],
		[-0.047, 0.0315, brass],
		[-0.046, 0.0306, rubber],
		[-0.026, 0.0300, rubber],
		[-0.024, 0.0286, rubber_groove],
		[-0.022, 0.0299, rubber],
		[-0.002, 0.0295, rubber],
		[0.0, 0.0281, rubber_groove],
		[0.002, 0.0294, rubber],
		[0.022, 0.0290, rubber],
		[0.024, 0.0277, rubber_groove],
		[0.026, 0.0289, rubber],
		[0.044, 0.0296, rubber],
		[0.045, 0.0304, brass],
		[0.049, 0.0304, brass],
		[0.050, 0.0275, brass_dark],
		[0.068, 0.0275, brass_dark],
		[0.069, 0.0265, bright],
		[0.100, 0.0224, bright],
		[0.131, 0.0185, brass_dark],
		[0.135, 0.0222, bright],
		[0.1385, 0.0220, bright],
		[0.140, 0.0195, bright],
		[0.140, 0.0142, bright],
	], 14, brass, true, true, false)

	# Inward-facing hollow discharge bore inside the rolled brass lip.
	var bore_sides := 14
	for s in bore_sides:
		var a0 := TAU * float(s) / float(bore_sides)
		var a1 := TAU * float((s + 1) % bore_sides) / float(bore_sides)
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))
		var f0 := Vector3(d0.x * 0.0142, d0.y * 0.0142, -0.140)
		var f1 := Vector3(d1.x * 0.0142, d1.y * 0.0142, -0.140)
		var b1 := Vector3(d1.x * 0.0124, d1.y * 0.0124, -0.116)
		var b0 := Vector3(d0.x * 0.0124, d0.y * 0.0124, -0.116)
		var in_dir := -Vector3(d0.x + d1.x, d0.y + d1.y, 0.0).normalized()
		made.add_flat_quad(f0, f1, b1, b0, in_dir, bore)
		made.add_flat_tri(Vector3(0.0, 0.0, -0.116), b0, b1, Vector3.FORWARD, bore)

	# Staggered two-row faceted knurled brass ring ahead of the rubber grip.
	made.add_lathe(axis_xf, [
		[0.0505, 0.0275, brass_dark],
		[0.0522, 0.0326, brass],
		[0.0571, 0.0326, bright],
		[0.0588, 0.0282, brass_dark],
	], 10, brass, false, false, false)
	made.add_lathe(axis_xf * Transform3D(Basis(Vector3.UP, PI / 10.0), Vector3.ZERO), [
		[0.0592, 0.0282, brass_dark],
		[0.0609, 0.0326, brass],
		[0.0658, 0.0326, bright],
		[0.0675, 0.0275, brass_dark],
	], 10, brass, false, false, false)

	# Two rounded brass spanner pin lugs on the swivel coupling ring.
	for side: float in [-1.0, 1.0]:
		var lug_xf := Transform3D(Basis(Vector3.BACK, -side * PI * 0.5), Vector3(0.0, 0.0, 0.102))
		made.add_lathe(lug_xf, [
			[0.035, 0.0085, brass_dark],
			[0.045, 0.0075, bright],
			[0.048, 0.0052, bright],
			[0.049, 0.0, bright],
		], 8, bright, true, false, false)

	# Twisted seizing-wire pigtail tucked to one side of the canvas cuff (kept within lug width so AABB stays symmetric).
	made.add_tube(
		PackedVector3Array([
			Vector3(0.036, -0.008, 0.121),
			Vector3(0.042, -0.014, 0.124),
			Vector3(0.040, -0.019, 0.128),
		]),
		PackedFloat32Array([0.0022, 0.0018, 0.0010]),
		5, wire, wire.darkened(0.15)
	)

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
	if above > ROOF:   # what can burn up there drinks some of it, and the rest runs off
		litres -= Fire.wet(at, hit.normal, SPLASH, litres, hit.collider, hit.get("shape", -1))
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
