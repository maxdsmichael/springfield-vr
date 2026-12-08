# Behaviour "dishwasher": the built-in under-counter dishwasher left of the kitchen sink.
#
# Interactive features:
#   - Pull the front towel-bar handle ("moving dishwasher handle") to swing the door down 80 degrees and
#     glide out the lower wire dish rack so plates, mugs, bowls, or scorched/sooty props can be loaded inside.
#   - Push the door shut and press the cycle button ("moving dishwasher button") on the control strip:
#     runs a whooshing hot-water spray cycle ("dishwasher_run") with an amber/green status lamp, washing
#     every item inside spotless! Opening the door mid-cycle immediately cuts the spray pump (interlock).
extends Node3D

const CYCLE_SECONDS := 5.0
const HINGE_Y := 0.132
const PANEL_Z := 0.2653
const OPEN_RAD := deg_to_rad(80.0)

var app: Node
var prop: MeshInstance3D
var start_button: PushButton
var door_handle: Holdable
var door_open := false
var door_angle := 0.0
var running := false
var time_left := 0.0
var runs := 0
var cleaned_items := 0

var _tub_root: Node3D
var _rack: Node3D
var _status_led: MeshInstance3D
var _led_mat: StandardMaterial3D
var _pump_sound: AudioStreamPlayer3D
var _prop_home: Transform3D
var _hinge_world := Vector3.ZERO
var _target_angle := 0.0


class DoorPull extends Holdable:
	var owner_dw: Node
	var _grab_start := Vector3.ZERO
	var _angle_start := 0.0

	func _init(dw: Node) -> void:
		owner_dw = dw
		priority = 1
		within = 0.08
		locks_hand = true

	func reach(point: Vector3) -> float:
		var bar_box := AABB(Vector3(-0.20, -0.02, -0.025), Vector3(0.40, 0.04, 0.05))
		var handle_mi: Node3D = owner_dw._handle_mesh
		var loc: Vector3 = handle_mi.global_transform.affine_inverse() * point
		return loc.distance_to(loc.clamp(bar_box.position, bar_box.end))

	func _reach_frame() -> Node3D:
		return owner_dw._handle_mesh

	func _reach_box() -> AABB:
		return AABB(Vector3(-0.20, -0.02, -0.025), Vector3(0.40, 0.04, 0.05))

	func where() -> Vector3:
		return (owner_dw._handle_mesh as Node3D).global_position

	func grip_at(hand: Transform3D) -> Transform3D:
		var handle_mi: Node3D = owner_dw._handle_mesh
		var palm := hand * Hands.GRIP
		var loc: Vector3 = handle_mi.global_transform.affine_inverse() * palm
		loc.x = clampf(loc.x, -0.18, 0.18)
		loc.y = 0.0
		loc.z = 0.0
		return hand.translated(handle_mi.to_global(loc) - palm)


var _handle_mesh: MeshInstance3D


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop as MeshInstance3D
	_prop_home = prop.global_transform
	_hinge_world = _prop_home * Vector3(0.0, HINGE_Y, PANEL_Z)

	_build_tub_and_rack()
	_build_front_controls()

	_pump_sound = AudioStreamPlayer3D.new()
	_pump_sound.stream = Sounds.stream("dishwasher_run")
	if _pump_sound.stream is AudioStreamWAV:
		_pump_sound.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_pump_sound.stream.loop_end = int(_pump_sound.stream.get_length() * _pump_sound.stream.mix_rate)
	_pump_sound.unit_size = 1.6
	_pump_sound.top_level = true
	add_child(_pump_sound)
	_pump_sound.global_position = _prop_home * Vector3(0.0, 0.45, 0.05)

	set_physics_process(false)


func _build_tub_and_rack() -> void:
	_tub_root = Node3D.new()
	_tub_root.name = "dishwasher tub"
	_tub_root.top_level = true
	add_child(_tub_root)
	_tub_root.global_transform = _prop_home

	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("#8D979E")
	steel.roughness = 0.55
	steel.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Back, floor, left, right walls of the stainless tub behind the front panel (z = -0.24..0.26):
	for wall_spec in [
		[Vector3(0.54, 0.70, 0.015), Vector3(0.0, 0.48, -0.24)],
		[Vector3(0.54, 0.018, 0.50), Vector3(0.0, 0.135, 0.01)],
		[Vector3(0.015, 0.70, 0.50), Vector3(-0.27, 0.48, 0.01)],
		[Vector3(0.015, 0.70, 0.50), Vector3(0.27, 0.48, 0.01)],
	]:
		var w := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = wall_spec[0]
		w.mesh = bm
		w.material_override = steel
		w.position = wall_spec[1]
		_tub_root.add_child(w)

	# Sliding lower coated-wire dish rack:
	_rack = Node3D.new()
	_rack.name = "dish rack basket"
	_rack.position = Vector3(0.0, 0.22, 0.02)
	_tub_root.add_child(_rack)

	var rack_mat := StandardMaterial3D.new()
	rack_mat.albedo_color = Color("#DCE4EA")
	var bar_x := BoxMesh.new()
	bar_x.size = Vector3(0.46, 0.010, 0.010)
	for i in 6:
		var tine := MeshInstance3D.new()
		tine.mesh = bar_x
		tine.material_override = rack_mat
		tine.position = Vector3(0.0, 0.0, -0.18 + float(i) * 0.072)
		_rack.add_child(tine)
	var rim_z := BoxMesh.new()
	rim_z.size = Vector3(0.012, 0.075, 0.40)
	for side in [-0.225, 0.225]:
		var rail := MeshInstance3D.new()
		rail.mesh = rim_z
		rail.material_override = rack_mat
		rail.position = Vector3(side, 0.035, 0.0)
		_rack.add_child(rail)


func _build_front_controls() -> void:
	_handle_mesh = MeshInstance3D.new()
	_handle_mesh.name = "moving dishwasher handle"
	var hm := BoxMesh.new()
	hm.size = Vector3(0.38, 0.022, 0.028)
	_handle_mesh.mesh = hm
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color("#E8E4D8")
	_handle_mesh.material_override = hmat
	_handle_mesh.position = Vector3(0.0, 0.735, PANEL_Z + 0.018)
	prop.add_child(_handle_mesh)
	app.house.box_lines(_handle_mesh, AABB(-hm.size * 0.5, hm.size))

	door_handle = DoorPull.new(self)
	_handle_mesh.add_child(door_handle)
	door_handle.taken.connect(func(hand: XRController3D):
		(door_handle as DoorPull)._grab_start = hand.global_position
		(door_handle as DoorPull)._angle_start = door_angle
		set_physics_process(true))
	door_handle.released.connect(func(_hand: XRController3D):
		_target_angle = OPEN_RAD if door_angle > deg_to_rad(28.0) else 0.0
		set_physics_process(true))

	var btn_mesh := MeshInstance3D.new()
	btn_mesh.name = "moving dishwasher button"
	var bm := CylinderMesh.new()
	bm.top_radius = 0.017
	bm.bottom_radius = 0.017
	bm.height = 0.014
	bm.radial_segments = 10
	btn_mesh.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("#3F8FD9")
	btn_mesh.material_override = bmat
	btn_mesh.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.20, 0.79, PANEL_Z + 0.008))
	prop.add_child(btn_mesh)
	app.house.outline(btn_mesh)
	start_button = PushButton.new()
	btn_mesh.add_child(start_button)
	start_button.build(Vector3.FORWARD, 0.006)
	start_button.pressed.connect(func(hand):
		toggle_cycle(hand))

	_status_led = MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.007
	lm.height = 0.014
	_status_led.mesh = lm
	_led_mat = StandardMaterial3D.new()
	_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_led_mat.albedo_color = Color(0.18, 0.22, 0.20)
	_status_led.material_override = _led_mat
	_status_led.position = Vector3(0.155, 0.79, PANEL_Z + 0.006)
	prop.add_child(_status_led)


func set_door_open(open_now: bool) -> void:
	_target_angle = OPEN_RAD if open_now else 0.0
	_apply_door_angle(_target_angle)
	door_open = open_now
	if door_open and running:
		_stop_cycle(false)


func _apply_door_angle(rad: float) -> void:
	door_angle = clampf(rad, 0.0, OPEN_RAD)
	var was_open := door_open
	door_open = door_angle > deg_to_rad(6.0)
	if door_open and not was_open and running:
		_stop_cycle(false)
	var rot := Basis(Vector3.RIGHT, door_angle)
	var local_hinge := Vector3(0.0, HINGE_Y, PANEL_Z)
	var new_xform := _prop_home * Transform3D(rot, local_hinge - rot * local_hinge)
	prop.global_transform = new_xform
	if _rack:
		var slide_out := clampf((door_angle - deg_to_rad(35.0)) / deg_to_rad(45.0), 0.0, 1.0) * 0.34
		_rack.position = Vector3(0.0, 0.22, 0.02 + slide_out)


func toggle_cycle(hand: Node = null) -> void:
	if running:
		_stop_cycle(false)
		return
	if door_open:
		Sounds.play("knob_click", start_button.part.global_position, -4.0, 0.85)
		return
	running = true
	time_left = CYCLE_SECONDS
	runs += 1
	start_button.stays = true
	_led_mat.albedo_color = Color(0.25, 0.95, 0.45)
	if _pump_sound and not _pump_sound.playing:
		_pump_sound.play()
	if hand is XRController3D:
		Haptics.clack(hand, 0.5)
	set_physics_process(true)


func _stop_cycle(completed: bool) -> void:
	running = false
	time_left = 0.0
	if start_button:
		start_button.stays = false
	if _pump_sound and _pump_sound.playing:
		_pump_sound.stop()
	_led_mat.albedo_color = Color(0.35, 0.85, 0.95) if completed else Color(0.18, 0.22, 0.20)
	if completed:
		_wash_contents()
		Sounds.play("knob_chunk", _hinge_world + Vector3(0, 0.5, 0), -2.0, 1.15)


func _wash_contents() -> void:
	var tub_box := AABB(_prop_home * Vector3(-0.30, 0.05, -0.30), Vector3(0.60, 0.82, 0.62))
	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Carried:
			var c := h as Carried
			if tub_box.has_point(c.body.global_position):
				cleaned_items += 1
				Fire.scorch_carried(c, -1.0)
				c.body.set_meta("washed_clean", true)
				for v: Vessel in c.body.find_children("*", "Vessel", true, false):
					v.water = 0.0
				if c.looks:
					for v: Vessel in c.looks.find_children("*", "Vessel", true, false):
						v.water = 0.0


func _physics_process(dt: float) -> void:
	if door_handle.holder != null:
		var pull := door_handle.holder.global_position - (door_handle as DoorPull)._grab_start
		var delta_rad := clampf((pull.z * 1.9 - pull.y * 1.4), -OPEN_RAD, OPEN_RAD)
		_apply_door_angle((door_handle as DoorPull)._angle_start + delta_rad)
		_target_angle = door_angle
	elif not is_equal_approx(door_angle, _target_angle):
		var next_a := move_toward(door_angle, _target_angle, dt * 3.8)
		var snapped_shut := door_angle > 0.01 and is_zero_approx(next_a)
		_apply_door_angle(next_a)
		if snapped_shut:
			Sounds.play("laundry_shut", _handle_mesh.global_position, -4.0, 1.08)

	if running:
		time_left -= dt
		if time_left <= 0.0:
			_stop_cycle(true)

	if not running and door_handle.holder == null and is_equal_approx(door_angle, _target_angle):
		set_physics_process(false)


func tidy() -> void:
	_stop_cycle(false)
	_target_angle = 0.0
	_apply_door_angle(0.0)
	set_physics_process(false)
