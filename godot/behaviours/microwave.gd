# Behaviour "microwave": the kitchen's countertop microwave.
#
# Open the door ("moving microwave door") and the warm cavity light comes on, showing the glass turntable.
# Set any small loose thing inside on the platter, shut the door, and press the green Start/+5s button on
# the control panel: the cavity glows, the turntable spins whatever you put inside, the timer counts down
# under a quiet magnetron hum, and it finishes with a clean bell ping. Opening the door mid-run cuts the
# power at once; cooking metal sparks harmlessly and trips off.
extends Node3D

const STEP_SECONDS := 5.0
const MAX_SECONDS := 30.0
const TURN_SPEED := 2.1       # radians a second of the glass turntable
const CAVITY_LIT := Color("#FFE7A8")
const CAVITY_OFF := Color("#C9C5BA")
const PLATTER_COLOUR := Color("#D7EEF4")
const BUTTON_GREEN := Color("#46B868")

var app: Node
var prop: Node3D
var door: Hinge
var start_button: PushButton
var readout: Readout
var time_left := 0.0
var running := false
var sparked := false          # true if metal inside tripped the safety cutout

var _cavity_box := AABB()     # world-space interior box where items sit on the turntable
var _liner_mat: StandardMaterial3D
var _turntable: Node3D
var _hum: AudioStreamPlayer3D
var _sparks: CPUParticles3D
var _metal_time := 0.0
var _spinning_items: Array[Carried] = []


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	var door_node := prop.find_child("moving microwave door", true, false) as MeshInstance3D
	assert(door_node != null, "microwave: needs a 'moving microwave door' part")
	door = door_node.find_children("*", "Hinge", false, false)[0]
	var whole: AABB = prop.global_transform * (prop as MeshInstance3D).mesh.get_aabb()
	var door_box: AABB = door_node.global_transform * door_node.mesh.get_aabb()

	# Build the warm interior liner and glass turntable tucked cleanly behind the door gasket frame (the microwave faces west, -x).
	var low := Vector3(door_box.end.x + 0.008, door_box.position.y + 0.020, door_box.position.z + 0.022)
	var high := Vector3(whole.end.x - 0.025, door_box.end.y - 0.020, door_box.end.z - 0.038)
	_cavity_box = AABB(low, (high - low).max(Vector3(0.14, 0.13, 0.14)))

	var liner := MeshInstance3D.new()
	var liner_mesh := BoxMesh.new()
	liner_mesh.size = _cavity_box.size
	liner_mesh.flip_faces = true
	liner.mesh = liner_mesh
	_liner_mat = _flat(CAVITY_OFF)
	liner.material_override = _liner_mat
	add_child(liner)
	liner.global_position = _cavity_box.get_center()
	app.house.box_lines(liner, AABB(-liner_mesh.size * 0.5, liner_mesh.size))

	_turntable = Node3D.new()
	add_child(_turntable)
	_turntable.global_position = Vector3(_cavity_box.get_center().x, _cavity_box.position.y + 0.008, _cavity_box.get_center().z)
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	var r := minf(_cavity_box.size.x, _cavity_box.size.z) * 0.42
	cyl.top_radius = r
	cyl.bottom_radius = r
	cyl.height = 0.008
	cyl.radial_segments = 16
	cyl.rings = 0
	disc.mesh = cyl
	disc.material_override = _flat(PLATTER_COLOUR)
	_turntable.add_child(disc)
	app.house.outline(disc)

	# Solid floor collider under the turntable so small items set inside sit cleanly on the platter.
	var solids: Node3D = app.house.get_node_or_null("Solids")
	if solids:
		var floor_body := StaticBody3D.new()
		floor_body.collision_layer = Layers.HAND_WORLD
		floor_body.set_meta("prop", prop)
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(_cavity_box.size.x, 0.016, _cavity_box.size.z)
		cs.shape = b
		floor_body.add_child(cs)
		solids.add_child(floor_body)
		floor_body.global_position = Vector3(_cavity_box.get_center().x, _cavity_box.position.y + 0.004, _cavity_box.get_center().z)

	# Control panel sits south (+z in Godot) of the hinged door, on the front (-x) face of the microwave.
	var panel_z := clampf((door_box.end.z + whole.end.z) * 0.5, door_box.end.z + 0.025, whole.end.z - 0.025)
	var front_x := door_box.position.x + 0.004

	readout = Readout.new(Vector2(0.052, 0.022), 5, Color("#58F08A"))
	add_child(readout)
	readout.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(front_x - 0.003, door_box.end.y - 0.038, panel_z))
	readout.text = "12:00"

	var btn_mesh := MeshInstance3D.new()
	btn_mesh.name = "moving microwave start"
	var btn_box := BoxMesh.new()
	btn_box.size = Vector3(0.012, 0.024, 0.036)
	btn_mesh.mesh = btn_box
	btn_mesh.material_override = _flat(BUTTON_GREEN)
	prop.add_child(btn_mesh)
	btn_mesh.global_position = Vector3(front_x - 0.004, door_box.position.y + 0.048, panel_z)
	app.house.outline(btn_mesh)
	start_button = PushButton.new()
	btn_mesh.add_child(start_button)
	start_button.build(prop.global_basis.inverse() * Vector3.RIGHT, 0.008)
	start_button.pressed.connect(_on_start_pressed)

	_hum = AudioStreamPlayer3D.new()
	_hum.stream = Sounds.stream("microwave_hum")
	if _hum.stream is AudioStreamWAV:
		_hum.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_hum.stream.loop_end = int(_hum.stream.get_length() * _hum.stream.mix_rate)
	_hum.unit_size = 1.8
	_hum.volume_db = -5.0
	add_child(_hum)
	_hum.global_position = _cavity_box.get_center()

	_sparks = _build_sparks()
	add_child(_sparks)
	_sparks.global_position = _cavity_box.get_center()

	door.opened.connect(_on_door_opened)
	door.shut.connect(_on_door_shut)
	set_process(false)


func _build_sparks() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var m := BoxMesh.new()
	m.size = Vector3.ONE * 0.009
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#FED90F")
	m.material = mat
	p.mesh = m
	p.amount = 14
	p.lifetime = 0.22
	p.one_shot = true
	p.explosiveness = 0.85
	p.spread = 180.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	p.emitting = false
	return p


func door_is_open() -> bool:
	return door != null and absf(door.angle()) > deg_to_rad(2.5)


func _on_door_opened() -> void:
	if running:
		_stop_run(false)
	_set_light(true)


func _on_door_shut() -> void:
	if not running:
		_set_light(false)


func _on_start_pressed(hand: XRController3D) -> void:
	Sounds.play("knob_click", start_button.part.global_position, -4.0)
	if door_is_open():   # door safety interlock: refuses to run open
		Sounds.play("laundry_done", _cavity_box.get_center(), -8.0, 1.5)
		if hand:
			Haptics.thud(hand, 0.35)
		return
	sparked = false
	_metal_time = 0.0
	time_left = minf(time_left + STEP_SECONDS, MAX_SECONDS)
	_update_clock()
	if not running:
		running = true
		_gather_items_on_platter()
		_set_light(true)
		if _hum.stream and not _hum.playing:
			_hum.play()
		set_process(true)


func _gather_items_on_platter() -> void:
	_spinning_items.clear()
	var check_box := _cavity_box.grow(0.015)
	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Carried and not (h as Carried).broken and (h as Carried).holder == null:
			var c := h as Carried
			if check_box.has_point(c.body.global_transform * c.box.get_center()):
				_spinning_items.append(c)


func _process(dt: float) -> void:
	if not running:
		set_process(false)
		return
	if door_is_open():
		_stop_run(false)
		_set_light(true)
		return
	var step_angle := TURN_SPEED * dt
	_turntable.rotate_y(step_angle)
	var has_metal := false
	var axis_origin := _turntable.global_position
	for c in _spinning_items:
		if not is_instance_valid(c) or c.broken or c.holder != null:
			continue
		if c.kind == Matter.KINDS.metal:
			has_metal = true
		var rel := c.body.global_position - axis_origin
		var turned := Basis(Vector3.UP, step_angle) * rel
		c.body.global_transform = Transform3D(Basis(Vector3.UP, step_angle) * c.body.global_basis, axis_origin + turned)
	if has_metal:
		_metal_time += dt
		if _metal_time >= 0.8:   # metal in the microwave: cartoon zaps, then safety trip!
			sparked = true
			_sparks.emitting = true
			Sounds.play("tv_static", _cavity_box.get_center(), -2.0, 1.6)
			Sounds.play("laundry_done", _cavity_box.get_center(), -5.0, 1.4)
			time_left = 0.0
			readout.text = "ERR"
			_stop_run(false)
			return
	var prev_sec := ceili(time_left)
	time_left = maxf(time_left - dt, 0.0)
	if ceili(time_left) != prev_sec:
		_update_clock()
	if time_left <= 0.0:
		_stop_run(true)


func _update_clock() -> void:
	var secs := ceili(time_left)
	readout.text = "0:%02d" % secs if secs > 0 else "END"


func _stop_run(finished_cleanly: bool) -> void:
	running = false
	_spinning_items.clear()
	if _hum.playing:
		_hum.stop()
	_set_light(door_is_open())
	set_process(false)
	if finished_cleanly:
		readout.text = "END"
		Sounds.play("microwave_ding", _cavity_box.get_center())


func _set_light(on: bool) -> void:
	if _liner_mat:
		_liner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if on else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		_liner_mat.albedo_color = CAVITY_LIT if on else CAVITY_OFF
	if app and app.house:
		app.house.set_glow(get_meta("room", null), "microwave", Color(0.10, 0.08, 0.04) if on else Color.BLACK)


func tidy() -> void:
	time_left = 0.0
	sparked = false
	_stop_run(false)
	_set_light(false)
	if readout:
		readout.text = "12:00"


static func _flat(colour: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m
