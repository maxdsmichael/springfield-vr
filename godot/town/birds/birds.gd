extends Node3D
## Market Square's cross path is level and clear between the two feeding spots.
## Local +Z is the bird's beak direction. All four birds share each moving part.
const Batch := preload("res://town/exteriors/batch.gd")
const Solids := preload("res://town/exteriors/solids.gd")
const COUNT := 4
const SLATE := Color("46506a")
const INK := Color("273149")
const FEET := Color("c85855")
const SPOTS := [
	Vector3(-0.86, 0, -0.43), Vector3(0.33, 0, -0.80),
	Vector3(0.91, 0, 0.31), Vector3(-0.24, 0, 0.68)
]
const FACING := [1.1, -0.4, -2.1, 2.82]
const FLIGHT := 2.7
const TURN := 0.23
const DELAY := 0.079

var _eye: Node3D
var _near := false
var _here := true         # false at night and in hard weather: they are at roost
var _gone := 0.0          # 1 when they have flown off over the roofs
var _clock := 0.0
var _flight := -1.0
var _last_frame := 0
var _side := 1.0
var _curve := 0.0
var _screen := VisibleOnScreenNotifier3D.new()
var _body: MultiMesh
var _head: MultiMesh
var _left: MultiMesh
var _right: MultiMesh
var _feet: MultiMesh
var _shade: MultiMesh


func setup(app: Node, _lots: Array) -> void:
	set_process(false)
	_eye = app.head
	position = Vector3(0, app.roads.floor + app.terrain.height(0, 56) + 0.018, 56)
	var paint: Material = app.shells.paint
	_body = _part("Breasts and tails", _breast(), paint)
	_head = _part("Heads", _neck(), paint)
	_left = _part("Left wings", _wing(-1), paint)
	_right = _part("Right wings", _wing(1), paint)
	_feet = _part("Feet", _legs(), paint)
	var shade_paint := StandardMaterial3D.new()
	shade_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade_paint.vertex_color_use_as_albedo = true
	shade_paint.vertex_color_is_srgb = true
	shade_paint.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shade_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shade = _part("Contact", _shadow(), shade_paint)
	_rest_bounds()
	add_child(_screen)
	_screen.screen_entered.connect(_wake)
	_screen.screen_exited.connect(_sleep)
	# swing.gd already attached a proximity marker to the tracked camera.
	var zone := Area3D.new()
	zone.collision_layer = 0
	zone.collision_mask = preload("res://town/fronts/swing.gd").EYE
	var volume := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 30
	volume.shape = sphere
	zone.add_child(volume)
	zone.area_entered.connect(_proximity.bind(true))
	zone.area_exited.connect(_proximity.bind(false))
	add_child(zone)
	for i in COUNT:
		_pose(i)


# To the square in the morning, or off to roost. Nobody near means nobody has to see them fly.
func come(on: bool, at_once := false) -> void:
	if on == _here:
		return
	_here = on
	if at_once or not _near:
		_settle()
		return
	show()
	_screen.aabb = AABB(Vector3(-30, 0, -30), Vector3(60, 24, 60))
	set_process(true)


func _settle() -> void:
	_gone = 0.0 if _here else 1.0
	visible = _here
	_flight = -1.0
	_rest_bounds()
	for i in COUNT:
		_pose(i)
	if not _here:
		set_process(false)


func _rest_bounds() -> void:
	_screen.aabb = AABB(Vector3(_side * 6 - 1.3, 0, -1.15), Vector3(2.6, 0.5, 2.3))


func _proximity(_area: Area3D, near: bool) -> void:
	_near = near
	if near and _screen.is_on_screen():
		_wake()
	else:
		_sleep()


func _wake() -> void:
	if not _near or not visible:
		return
	# Finish an interrupted crossing on re-entry, without a background timer.
	if _flight >= 0 and not is_processing():
		_flight += (Time.get_ticks_msec() - _last_frame) * 0.001
	set_process(true)


func _sleep() -> void:
	set_process(false)
	if _gone != (0.0 if _here else 1.0):
		_settle()


func _process(delta: float) -> void:
	_last_frame = Time.get_ticks_msec()
	_clock += delta
	var going := 0.0 if _here else 1.0
	if _gone != going:
		_gone = move_toward(_gone, going, delta / 4.0)
		if _gone == going:
			_settle()
			return
	elif _flight < 0:
		var eye := to_local(_eye.global_position)
		var dx := eye.x - _side * 6
		if dx * dx + eye.z * eye.z < 3.45 * 3.45 and eye.y < 3.4:
			_flight = 0
			_curve = 0.78 if eye.z < 0 else -0.78
			_screen.aabb = AABB(Vector3(-7.6, 0, -2), Vector3(15.2, 4, 4))
	else:
		_flight += delta
		if _flight >= TURN + FLIGHT + DELAY * (COUNT - 1):
			_side = -_side
			_flight = -1
			_rest_bounds()
	for i in COUNT:
		_pose(i)


func _pose(i: int) -> void:
	var phase := _clock * (1.0 + i * 0.084) + i * 2.3
	var t := _flight - i * DELAY
	var u := clampf((t - TURN) / FLIGHT, 0, 1)
	var launch := smoothstep(0, TURN, t)
	var landing := smoothstep(0.87, 1, u)
	var air := launch - landing
	var arc := sin(PI * u)
	var at: Vector3 = SPOTS[i]
	# Start and stop slowly, with a steep climb clear of the path.
	at.x += _side * 6 * cos(PI * u)
	at.y = maxf(0, arc * (2.84 + i * 0.17))
	at.z += arc * _curve
	# Going to roost: up and away to the east, one after another.
	var off := clampf(_gone * 1.3 - i * 0.1, 0, 1)
	var wing := smoothstep(0.0, 0.08, off)
	var away := Vector3(0.80, 0.52, -0.62 + 0.25 * i)
	at += away * off * off * 34.0
	air = maxf(air, wing)
	var yaw := lerp_angle(FACING[i], -_side * PI / 2, launch - landing)
	yaw = lerp_angle(yaw, atan2(away.x, away.z) + (0.0 if not _here else PI), wing)
	var aim := Basis(Vector3.UP, yaw)
	var size := 0.94 + 0.046 * i
	var root := Transform3D(aim.scaled(Vector3.ONE * size), at)
	var crouch := launch * (1.0 - smoothstep(0, 0.06, u))
	var beat := TAU * (u * 13.0 + 0.12 * sin(u * TAU) + _clock * 4.6 * wing)
	var chest := root.translated_local(Vector3.UP * (0.147 - 0.026 * crouch + 0.013 * arc * sin(beat)))
	chest.basis = chest.basis * Basis(Vector3.RIGHT, -0.27 * air * cos(TAU * u))
	_body.set_instance_transform(i, chest)
	# Two short dips followed by a long scan. Pitch from the base of the
	# neck moves the beak to pavement level without moving the feet.
	var cycle := fmod(phase, 4.7)
	var dip := maxf(1.0 - smoothstep(0.035, 0.24, absf(cycle - 0.44)),
			1.0 - smoothstep(0.028, 0.19, absf(cycle - 0.92))) * (1.0 - air)
	var look := 0.76 * sin(phase * 2.32) * (1.0 - dip) * (1.0 - air)
	var neck := chest.translated_local(Vector3(0, 0, 0.062))
	neck.basis = neck.basis * Basis(Vector3.UP, look) * Basis(Vector3.RIGHT, 1.905 * dip + 0.10 * sin(phase * 4) * (1.0 - dip))
	_head.set_instance_transform(i, neck)
	var spread := maxf(smoothstep(0.08, TURN, t) - smoothstep(0.91, 1.0, u), wing)
	var flap := cos(beat) * 0.89 * spread
	_left.set_instance_transform(i, _shoulder(chest, -1, spread, flap))
	_right.set_instance_transform(i, _shoulder(chest, 1, spread, flap))
	var legs := root.translated_local(Vector3(0, 0.071, 0))
	legs.basis = legs.basis * Basis(Vector3.RIGHT, 1.23 * spread * maxf(wing, smoothstep(0.0, 0.09, u)))
	_feet.set_instance_transform(i, legs)
	at.y = 0.005
	var fade := clampf(1.0 - smoothstep(0.0, 0.34, arc) - wing, 0.0, 1.0)
	var radius := size * lerpf(0.55, 1.0, fade)
	_shade.set_instance_transform(i, Transform3D(aim.scaled(Vector3.ONE * radius), at))
	_shade.set_instance_color(i, Color(1.0, 1.0, 1.0, fade * fade))


func _shoulder(chest: Transform3D, side: float, spread: float, flap: float) -> Transform3D:
	var joint := chest.translated_local(Vector3(side * 0.060, 0.043, 0.047))
	var fold := 1.0 - spread
	joint.basis = joint.basis * Basis(Vector3.BACK, side * flap) * Basis(Vector3.UP, side * 1.49 * fold) * Basis(Vector3.RIGHT, -1.38 * fold)
	return joint


func _part(label: String, batch: Batch, paint: Material) -> MultiMesh:
	var holder := Node3D.new()
	batch.bake(holder, label, paint, 0)
	var source: MeshInstance3D = holder.get_child(0)
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = source.mesh
	holder.free()
	group.use_colors = true
	group.instance_count = COUNT
	var colors := [Color.WHITE, Color("c1c7d9"), Color("ddd5ce"), Color("e9effc")]
	for i in COUNT:
		group.set_instance_color(i, Color.WHITE if label == "Contact" else colors[i])
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.set_meta(&"no_ink", true)
	node.multimesh = group
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 29
	add_child(node)
	return group


# Smooth rows between control rows (cubic interpolation, as in town/life/life.gd).
static func _between(rows: Array, steps: int) -> Array[PackedFloat32Array]:
	var line: Array[PackedFloat32Array] = []
	for i in (rows.size() - 1) * steps + 1:
		var k := mini(i / steps, rows.size() - 2)
		var row := PackedFloat32Array()
		for n in 4:
			row.push_back(cubic_interpolate(rows[k][n], rows[k + 1][n], rows[maxi(k - 1, 0)][n], rows[mini(k + 2, rows.size() - 1)][n],
					float(i - k * steps) / steps))
		line.push_back(row)
	return line


# Body and tail: one smooth skin lofted along Z from tail tip to plump front breast, painted softly afterwards
# so vertex colours never split the normals.
func _breast() -> Batch:
	# [z, top_y, bottom_y, half_w]
	const ROWS := [
		[-0.266, 0.015, 0.013, 0.002], [-0.242, 0.024, 0.004, 0.036], [-0.200, 0.031, -0.002, 0.049],
		[-0.140, 0.039, -0.007, 0.056], [-0.088, 0.054, -0.034, 0.068], [-0.034, 0.072, -0.066, 0.082],
		[0.022, 0.080, -0.080, 0.084], [0.074, 0.076, -0.070, 0.076], [0.114, 0.056, -0.042, 0.056],
		[0.139, 0.018, 0.012, 0.004], [0.140, 0.015, 0.015, 0.0]]      # the last one closes it
	var shape := Solids.new()
	var loft := _between(ROWS, 2)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	const SIDES := 20
	for row in loft:
		var mid_y := (row[1] + row[2]) * 0.5
		var half_h := maxf((row[1] - row[2]) * 0.5, 0.0004)
		var half_w := maxf(row[3], 0.0004)
		var ring := PackedVector3Array()
		for i in SIDES:
			var a := TAU * i / SIDES
			ring.push_back(Vector3(-sin(a) * half_w, mid_y + cos(a) * half_h, row[0]))
		rings.push_back(ring)
		tints.push_back(SLATE)
	shape.skin(rings, tints)
	var pale := Color("a4b1c3")
	for i in shape._points.size():
		var p := shape._points[i]
		var tail_tip := 1.0 - smoothstep(-0.228, -0.194, p.z)
		var breast_zone := smoothstep(-0.125, -0.060, p.z)
		var belly := 1.0 - smoothstep(0.010, 0.058, p.y)
		var col := SLATE.lerp(pale, breast_zone * maxf(belly, smoothstep(0.030, 0.095, p.z)))
		col = col.lerp(pale.lightened(0.08), breast_zone * smoothstep(-0.02, -0.078, p.y) * 0.45)
		shape._colors[i] = col.lerp(INK, tail_tip)
	return shape


# Neck and head: one continuous smooth skin with iridescent green and purple bands painted directly into it
# (no protruding discs or ledges), smooth golden eyes, rounded cere and tapered beak.
func _neck() -> Batch:
	# [y, front_z, back_z, half_w]
	const ROWS := [
		[-0.028, 0.044, -0.044, 0.050], [0.010, 0.072, -0.038, 0.058], [0.048, 0.082, -0.032, 0.060],
		[0.082, 0.078, -0.024, 0.056], [0.112, 0.084, -0.018, 0.052], [0.140, 0.086, -0.018, 0.052],
		[0.165, 0.074, -0.008, 0.042], [0.181, 0.052, 0.010, 0.022], [0.186, 0.030, 0.026, 0.002]]
	var shape := Solids.new()
	var loft := _between(ROWS, 2)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	const SIDES := 20
	for row in loft:
		var mid_z := (row[1] + row[2]) * 0.5
		var half_d := maxf((row[1] - row[2]) * 0.5, 0.0004)
		var half_w := maxf(row[3], 0.0004)
		var ring := PackedVector3Array()
		for i in SIDES:
			var a := TAU * i / SIDES
			ring.push_back(Vector3(sin(a) * half_w, row[0], mid_z + cos(a) * half_d))
		rings.push_back(ring)
		tints.push_back(SLATE)
	shape.skin(rings, tints)
	var green := Color("2e8a80")
	var purple := Color("7b588f")
	for i in shape._points.size():
		var p := shape._points[i]
		var collar := smoothstep(-0.022, 0.020, p.y)
		var g_band := smoothstep(0.022, 0.040, p.y) * (1.0 - smoothstep(0.058, 0.074, p.y))
		var p_band := smoothstep(0.058, 0.072, p.y) * (1.0 - smoothstep(0.088, 0.104, p.y))
		var sheen := 0.45 + 0.55 * smoothstep(-0.025, 0.035, p.z)
		var col := SLATE.darkened(0.14 * (1.0 - collar))
		col = col.lerp(green, g_band * sheen)
		col = col.lerp(purple, p_band * sheen)
		shape._colors[i] = col
	for side: float in [-1, 1]:
		shape.ball(Vector3(side * 0.045, 0.138, 0.056), Vector3(0.010, 0.013, 0.013), Color("f8ae55"), 12, 6)
		shape.ball(Vector3(side * 0.051, 0.139, 0.058), Vector3(0.0055, 0.0085, 0.0085), INK, 10, 5)
		shape.ball(Vector3(side * 0.0545, 0.1425, 0.062), Vector3(0.0022, 0.0026, 0.0022), Color.WHITE, 6, 4)
	shape.sweep(PackedVector3Array([Vector3(0, 0.125, 0.070), Vector3(0, 0.121, 0.095), Vector3(0, 0.118, 0.111)]),
			[INK, Vector2(0.014, 0.0), Vector2(0.010, 0.020), Vector2(0.002, 0.041), Vector2(0.0, 0.043)], 10)
	shape.ball(Vector3(0, 0.133, 0.081), Vector3(0.014, 0.009, 0.013), Color("e6e0d6"), 10, 6)
	return shape


func _wing(side: float) -> Batch:
	var shape := Solids.new()
	# Overlapping smooth flight feathers taper toward the wingtips.
	for i in 5:
		var reach := 0.32 - i * 0.025
		shape.ball(Vector3(side * reach * 0.57, -0.003 * i, -i * 0.022),
				Vector3(reach * 0.45, 0.013, 0.026), SLATE if i < 3 else INK, 14, 6)
	# Smooth wing covert shield with the two dark pigeon wing bars painted flush into its surface.
	var first := shape._points.size()
	shape.ball(Vector3(side * 0.104, 0, -0.044), Vector3(0.146, 0.028, 0.070), Color("b2bed0"), 16, 10)
	var pale := Color("b2bed0")
	for i in range(first, shape._points.size()):
		var ax := absf(shape._points[i].x)
		var bar1 := smoothstep(0.138, 0.146, ax) * (1.0 - smoothstep(0.168, 0.178, ax))
		var bar2 := smoothstep(0.194, 0.202, ax) * (1.0 - smoothstep(0.222, 0.232, ax))
		shape._colors[i] = pale.lerp(INK, clampf(bar1 + bar2, 0.0, 1.0))
	return shape


func _legs() -> Batch:
	var shape := Solids.new()
	for side: float in [-1, 1]:
		var x := 0.033 * side
		shape.pipe(PackedVector3Array([Vector3(x, 0.014, -0.002), Vector3(x, -0.064, 0.0)]), 0.0060, 0.0046, FEET, 8)
		shape.ball(Vector3(x, -0.064, 0.0), Vector3(0.0056, 0.0048, 0.0056), FEET, 8, 5)
		# Three splayed front toes and one hind toe, with tiny dark claws.
		for toe: Array in [[-0.45, 0.027], [0.0, 0.034], [0.45, 0.027]]:
			var dir := Vector3(sin(toe[0]), 0.0, cos(toe[0]))
			var foot_root := Vector3(x, -0.066, 0.0)
			var knuckle := foot_root + dir * float(toe[1])
			shape.pipe(PackedVector3Array([foot_root, knuckle]), 0.0036, 0.0019, FEET, 6)
			shape.pipe(PackedVector3Array([knuckle, knuckle + dir * 0.0045 + Vector3.DOWN * 0.0015]), 0.0016, 0.0005, INK, 4)
		var back_tip := Vector3(x, -0.066, -0.019)
		shape.pipe(PackedVector3Array([Vector3(x, -0.066, 0.0), back_tip]), 0.0032, 0.0017, FEET, 6)
		shape.pipe(PackedVector3Array([back_tip, back_tip + Vector3(0.0, -0.0015, -0.004)]), 0.0014, 0.0005, INK, 4)
	return shape


func _shadow() -> Batch:
	var shape := Batch.new()
	const SIDES := 24
	const RINGS := [[0.0, 0.30], [0.35, 0.22], [0.70, 0.08], [1.0, 0.0]]
	var rx := 0.135
	var rz := 0.195
	for j in RINGS.size() - 1:
		var r0: float = RINGS[j][0]
		var r1: float = RINGS[j + 1][0]
		var a0: float = RINGS[j][1]
		var a1: float = RINGS[j + 1][1]
		var c0 := Color(0.06, 0.06, 0.08, a0)
		var c1 := Color(0.06, 0.06, 0.08, a1)
		for i in SIDES:
			var ang0 := TAU * i / SIDES
			var ang1 := TAU * (i + 1) / SIDES
			var d0 := Vector3(sin(ang0) * rx, 0.0, cos(ang0) * rz)
			var d1 := Vector3(sin(ang1) * rx, 0.0, cos(ang1) * rz)
			var base := shape._points.size()
			shape._points.append_array(PackedVector3Array([d0 * r0, d1 * r0, d1 * r1, d0 * r1]))
			shape._normals.append_array(PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]))
			shape._colors.append_array(PackedColorArray([c0, c0, c1, c1]))
			shape._indices.append_array(PackedInt32Array([base, base + 2, base + 1, base, base + 3, base + 2]))
	return shape
