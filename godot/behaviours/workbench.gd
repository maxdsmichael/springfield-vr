# Behaviour "workbench": Homer's garage workbench, cordless power drill, and bench vice.
#
# Cordless drill (one-handed VR tool):
#   - Grabbing the drill off the backboard seats its pistol handle naturally in your palm with the chuck
#     and steel bit pointing along your aim line.
#   - Analog index trigger controls variable chuck speed, pitch-modulated motor whine ("drill_whir"),
#     and Quest 3 VCM motor-torque vibration.
#   - Top thumb button on the holding hand clicks the 3D cross-bolt forward/reverse selector one-handed!
#   - Touching the spinning bit to the TV room air vent's mounting screws backs them right out.
#
# Bench vice:
#   - Turning the steel T-bar crank on the front of the bench slides the movable vice jaw in and out.
extends Node3D

const BIT_TIP_LOCAL := Vector3(0.002, -0.253, 0.063)
const CHUCK_LOCAL := Vector3(0.002, -0.045, 0.063)
const HANDLE_LOCAL := Vector3(0.0, 0.155, -0.045)

var app: Node
var prop: Node3D
var drill_mesh: MeshInstance3D
var drill_carried: Carried
var direction := 1             # +1 forward (clockwise), -1 reverse (unscrew)
var drill_speed := 0.0         # 0..1 current variable trigger speed
var direction_toggles := 0
var vice_knob: Knob

var _chuck_spinner: Node3D
var _dir_bolt: MeshInstance3D
var _whir: AudioStreamPlayer3D
var _thumb_was := false
var _buzz_cd := 0.0
var _vice_jaw: MeshInstance3D
var _vice_jaw_rest := Vector3.ZERO


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop
	_setup_drill()
	_setup_vice()
	set_physics_process(false)


func _setup_drill() -> void:
	var room := prop.get_parent()
	drill_mesh = prop.find_child("drill", true, false) as MeshInstance3D
	if drill_mesh == null and room != null:
		drill_mesh = room.find_child("drill", true, false) as MeshInstance3D
	if drill_mesh == null:
		return
	drill_carried = drill_mesh.get_meta("carried", null)
	if drill_carried == null:
		return

	drill_carried.body.set_meta("tool_tip_local", BIT_TIP_LOCAL)
	drill_carried.body.set_meta("drill_spinning", false)
	drill_carried.body.set_meta("drill_speed", 0.0)
	drill_carried.body.set_meta("drill_direction", direction)

	# 3D spinning keyless chuck collar + fluted bit sleeve around the drill's -Y shaft:
	_chuck_spinner = Node3D.new()
	_chuck_spinner.name = "drill chuck spinner"
	_chuck_spinner.position = CHUCK_LOCAL
	drill_mesh.add_child(_chuck_spinner)

	var collar := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.019
	cm.bottom_radius = 0.015
	cm.height = 0.044
	cm.radial_segments = 8
	collar.mesh = cm
	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color("#2B2E33")
	dark_mat.roughness = 0.7
	collar.material_override = dark_mat
	_chuck_spinner.add_child(collar)
	app.house.outline(collar)

	var fin := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.041, 0.028, 0.006)
	fin.mesh = fm
	fin.material_override = dark_mat
	_chuck_spinner.add_child(fin)

	# 3D cross-bolt forward/reverse selector above the trigger:
	_dir_bolt = MeshInstance3D.new()
	_dir_bolt.name = "direction selector"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.088, 0.012, 0.014)
	_dir_bolt.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("#D93B2B")
	_dir_bolt.material_override = bmat
	_dir_bolt.position = Vector3(0.008 * direction, 0.115, -0.012)
	drill_mesh.add_child(_dir_bolt)

	_whir = AudioStreamPlayer3D.new()
	_whir.stream = Sounds.stream("drill_whir")
	if _whir.stream is AudioStreamWAV:
		_whir.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_whir.stream.loop_end = int(_whir.stream.get_length() * _whir.stream.mix_rate)
	_whir.unit_size = 1.6
	drill_mesh.add_child(_whir)

	drill_carried.taken.connect(_on_drill_taken)
	drill_carried.released.connect(_on_drill_released)


func _setup_vice() -> void:
	# Movable steel vice jaw + T-bar crank at the south-west corner of the workbench top:
	var crank_part := MeshInstance3D.new()
	crank_part.name = "moving vice crank"
	var bar := CylinderMesh.new()
	bar.top_radius = 0.007
	bar.bottom_radius = 0.007
	bar.height = 0.18
	bar.radial_segments = 8
	crank_part.mesh = bar
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("#7C858C")
	steel.roughness = 0.45
	crank_part.material_override = steel
	crank_part.position = Vector3(0.115, 0.915, 0.62)
	prop.add_child(crank_part)
	app.house.outline(crank_part)

	_vice_jaw = MeshInstance3D.new()
	_vice_jaw.name = "vice jaw"
	var jm := BoxMesh.new()
	jm.size = Vector3(0.028, 0.065, 0.115)
	_vice_jaw.mesh = jm
	_vice_jaw.material_override = steel
	_vice_jaw_rest = Vector3(0.135, 0.955, 0.62)
	_vice_jaw.position = _vice_jaw_rest
	prop.add_child(_vice_jaw)
	app.house.box_lines(_vice_jaw, AABB(-jm.size * 0.5, jm.size))

	vice_knob = Knob.new()
	vice_knob.axis = Vector3.LEFT
	vice_knob.low = 0.0
	vice_knob.high = deg_to_rad(360.0)
	vice_knob.ticks = 12
	crank_part.add_child(vice_knob)
	vice_knob.turned.connect(func(_steps: int):
		var open_t := clampf(vice_knob.angle / deg_to_rad(360.0), 0.0, 1.0)
		_vice_jaw.position = _vice_jaw_rest + Vector3(-0.075 * open_t, 0.0, 0.0))


func _on_drill_taken(hand: XRController3D) -> void:
	_thumb_was = app.grabber.pressing_thumb(hand)
	# Align drill bit (-Y_local) with controller forward (-Z) and pistol handle (-Z_local) with controller down (-Y):
	# Right-handed frame (det = +1): LEFT x BACK = UP, mapping drill -Y bit to controller -Z and -Z handle to controller -Y!
	var drill_frame := Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP).orthonormalized()
	var grip_basis := Basis(Vector3.RIGHT, deg_to_rad(-10.0)) * drill_frame.inverse()
	var grip_origin := Hands.GRIP - grip_basis * HANDLE_LOCAL
	drill_carried._grip = Transform3D(grip_basis, grip_origin)
	drill_carried._wanted = (hand.global_transform * drill_carried._grip).origin
	var held_entry: Dictionary = app.grabber.holding.get(hand, {})
	var anchor: Node3D = held_entry.get("anchor", null)
	if is_instance_valid(anchor):
		anchor.transform = drill_carried._grip.affine_inverse()
		if Hands.fingers(hand):
			Hands.fingers(hand).close_round(drill_carried.touches, anchor.global_transform)
	set_physics_process(true)


func _on_drill_released(_hand: XRController3D) -> void:
	_stop_drill()
	set_physics_process(false)


func toggle_direction(hand: XRController3D = null) -> void:
	direction = -direction
	direction_toggles += 1
	if _dir_bolt:
		_dir_bolt.position.x = 0.008 * direction
		(_dir_bolt.material_override as StandardMaterial3D).albedo_color = Color("#D93B2B") if direction > 0 else Color("#3FB964")
	if drill_carried:
		drill_carried.body.set_meta("drill_direction", direction)
	if drill_mesh:
		Sounds.play("knob_click", drill_mesh.global_position, -4.0, 1.25 if direction > 0 else 0.95)
	var h := hand if hand != null else (drill_carried.holder if drill_carried else null)
	if h != null:
		Haptics.tick(h, 0.62)


func _read_trigger_analog(hand: XRController3D) -> float:
	var val := hand.get_float("trigger")
	if val > 0.02:
		return clampf(val, 0.0, 1.0)
	return 1.0 if app.grabber.trigger.call(hand) else 0.0


func _stop_drill() -> void:
	drill_speed = 0.0
	if _whir and _whir.playing:
		_whir.stop()
	if drill_carried and is_instance_valid(drill_carried.body):
		drill_carried.body.set_meta("drill_spinning", false)
		drill_carried.body.set_meta("drill_speed", 0.0)


func _physics_process(dt: float) -> void:
	if drill_carried == null or drill_carried.holder == null:
		_stop_drill()
		set_physics_process(false)
		return
	var hand := drill_carried.holder

	var thumb_now: bool = app.grabber.pressing_thumb(hand)
	if thumb_now and not _thumb_was:
		toggle_direction(hand)
	_thumb_was = thumb_now

	var target_speed := _read_trigger_analog(hand)
	drill_speed = move_toward(drill_speed, target_speed, dt * 6.5)
	var spinning := drill_speed > 0.05
	drill_carried.body.set_meta("drill_spinning", spinning)
	drill_carried.body.set_meta("drill_speed", drill_speed)

	if spinning:
		_chuck_spinner.rotate_y(direction * drill_speed * 42.0 * dt)
		if _whir:
			_whir.pitch_scale = lerpf(0.68, 1.28, drill_speed)
			_whir.volume_db = linear_to_db(lerpf(0.28, 0.95, drill_speed))
			if not _whir.playing:
				_whir.play()
		_buzz_cd -= dt
		if _buzz_cd <= 0.0:
			_buzz_cd = 0.042
			Haptics.pulse(hand, lerpf(0.16, 0.55, drill_speed), 0.036, lerpf(130.0, 192.0, drill_speed))
	else:
		if _whir and _whir.playing:
			_whir.stop()


func tidy() -> void:
	_stop_drill()
	direction = 1
	if _dir_bolt:
		_dir_bolt.position.x = 0.008
		(_dir_bolt.material_override as StandardMaterial3D).albedo_color = Color("#D93B2B")
	if vice_knob:
		vice_knob.turn_to(0.0)
	if _vice_jaw:
		_vice_jaw.position = _vice_jaw_rest
	set_physics_process(false)
