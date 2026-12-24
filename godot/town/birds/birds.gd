extends Node3D
## Market Square's cross path is level and clear between the two feeding spots.
## Local +Z is the bird's beak direction. All four birds share each moving part.
const Batch := preload("res://town/exteriors/batch.gd")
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
	_shade = _part("Contact", _shadow(), paint)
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
	var radius := size * maxf(0.001, 1.0 - smoothstep(0.0, 0.30, arc) - wing)
	_shade.set_instance_transform(i, Transform3D(aim.scaled(Vector3.ONE * radius), at))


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


func _breast() -> Batch:
	var mesh := Batch.new()
	_round(mesh, Vector3.ZERO, Vector3(0.084, 0.083, 0.139), Color("a4b1c3"))
	_round(mesh, Vector3(0, 0.016, -0.146), Vector3(0.059, 0.023, 0.108), SLATE)
	_round(mesh, Vector3(0, 0.014, -0.218), Vector3(0.044, 0.020, 0.048), INK)
	return mesh


func _neck() -> Batch:
	var mesh := Batch.new()
	_round(mesh, Vector3(0, 0.057, 0.018), Vector3(0.061, 0.091, 0.063), SLATE)
	_round(mesh, Vector3(0, 0.058, 0.024), Vector3(0.062, 0.039, 0.063), Color("387c7d"))
	_round(mesh, Vector3(0, 0.083, 0.024), Vector3(0.058, 0.024, 0.056), Color("735884"))
	_round(mesh, Vector3(0, 0.131, 0.033), Vector3(0.054, 0.055, 0.058), SLATE)
	for side: float in [-1, 1]:
		_round(mesh, Vector3(side * 0.045, 0.138, 0.056), Vector3(0.010, 0.014, 0.014), Color("f8ae55"))
		_round(mesh, Vector3(side * 0.052, 0.139, 0.058), Vector3(0.006, 0.010, 0.010), INK)
	_round(mesh, Vector3(0, 0.123, 0.089), Vector3(0.018, 0.015, 0.023), INK)
	_round(mesh, Vector3(0, 0.135, 0.083), Vector3(0.016, 0.010, 0.015), Color("e0dacf"))
	return mesh


func _wing(side: float) -> Batch:
	var mesh := Batch.new()
	# Overlapping flight feathers taper toward the tips. The dark bars
	# rotate with the folded wing rather than staying on the flank.
	for i in 5:
		var reach := 0.32 - i * 0.025
		_round(mesh, Vector3(side * reach * 0.57, -0.003 * i, -i * 0.022),
				Vector3(reach * 0.45, 0.013, 0.026), SLATE if i < 3 else INK)
	_round(mesh, Vector3(side * 0.104, 0, -0.044), Vector3(0.146, 0.031, 0.070), Color("b2bed0"))
	for bar in 2:
		_round(mesh, Vector3(side * (0.16 + bar * 0.052), -0.019 + bar * 0.006, -0.043),
				Vector3(0.017, 0.021, 0.061 - bar * 0.011), INK)
	return mesh


func _legs() -> Batch:
	var mesh := Batch.new()
	for side: float in [-1, 1]:
		var x := 0.033 * side
		mesh.box(Vector3(x, -0.025, 0), Vector3(0.015, 0.08, 0.015), FEET)
		_round(mesh, Vector3(x, -0.061, 0.011), Vector3(0.018, 0.010, 0.036), FEET)
	return mesh


func _shadow() -> Batch:
	var mesh := Batch.new()
	for i in 12:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / 12) * Vector3(0.115, 0, 0.18)
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / 12) * Vector3(0.115, 0, 0.18)
		mesh.face(Vector3.ZERO, a, b, Color("bc9179"))
	return mesh


func _round(mesh: Batch, at: Vector3, radii: Vector3, color: Color) -> void:
	for i in 8:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / 8) * radii
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / 8) * radii
		var up := Vector3.UP * radii.y
		var p := at + (a - up) * 0.707
		var q := at + (b - up) * 0.707
		var r := at + (a + up) * 0.707
		var s := at + (b + up) * 0.707
		mesh.face(at - up, q, p, color)
		mesh.face(p, q, at + b, color, at + a)
		mesh.face(at + a, at + b, s, color, r)
		mesh.face(r, s, at + up, color)
