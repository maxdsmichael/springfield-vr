# Behaviour "marges_car": Marge's pink 1980s station wagon parked nose-in in the garage.
#
# Interactive features:
#   - Sittable driver's seat: grab the driver's door/seat on the west side to sit behind the steering
#     wheel facing north through the windshield; push the stick to hop back out beside the car.
#   - Steering-wheel horn pad ("moving car horn"): press with a fingertip from the driver's seat or
#     through the open driver's window to blast a dual-tone 1980s station-wagon horn ("car_horn")!
#   - Dashboard headlight pull-knob ("moving car headlights"): toggles twin cel front headlight lenses &
#     volumetric beam cones illuminating the garage wall, plus ruby-red rear taillights!
extends Node3D

const DRIVER_EYE_LOCAL := Vector3(-0.44, 1.08, -0.26)
const DRIVER_STAND_LOCAL := Vector3(-1.28, 0.0, -0.32)
const SEAT_GRAB_LOCAL := Vector3(-0.58, 0.84, -0.32)
const HORN_LOCAL := Vector3(-0.44, 0.87, -0.74)
const SWITCH_LOCAL := Vector3(-0.69, 0.84, -0.78)
const HEADLIGHTS_LOCAL := [Vector3(-0.64, 0.62, -2.455), Vector3(0.64, 0.62, -2.455)]
const TAILLIGHTS_LOCAL := [Vector3(-0.74, 0.68, 2.452), Vector3(0.74, 0.68, 2.452)]

var app: Node
var prop: MeshInstance3D
var driver_seat: Holdable
var horn_button: PushButton
var headlight_button: PushButton
var headlights_on := false
var honks := 0

var _beam_root: Node3D
var _head_lenses: Array[MeshInstance3D] = []
var _tail_lenses: Array[MeshInstance3D] = []
var _lens_off_mat: StandardMaterial3D
var _lens_on_mat: StandardMaterial3D
var _tail_off_mat: StandardMaterial3D
var _tail_on_mat: StandardMaterial3D


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop as MeshInstance3D
	_build_driver_seat()
	_build_controls()
	_build_lights()
	_apply_lights()
	set_physics_process(false)


func _build_driver_seat() -> void:
	var spot := Node3D.new()
	spot.name = "car driver seat"
	spot.position = SEAT_GRAB_LOCAL
	prop.add_child(spot)

	var eye := prop.to_global(DRIVER_EYE_LOCAL)
	var stand := prop.to_global(DRIVER_STAND_LOCAL)
	stand.y = 0.0

	driver_seat = Holdable.new()
	driver_seat.locks_hand = false
	driver_seat.priority = -1
	driver_seat.within = 0.24
	driver_seat.measure = func(p: Vector3) -> float:
		var box := AABB(prop.to_global(SEAT_GRAB_LOCAL) - Vector3(0.38, 0.28, 0.34), Vector3(0.76, 0.56, 0.68))
		return p.distance_to(p.clamp(box.position, box.end))
	driver_seat.allowed = func(_hand: XRController3D) -> bool:
		return not eye.is_equal_approx(app.player.seat_eye)
	driver_seat.taken.connect(func(_hand: XRController3D):
		app.player.sit(eye, 0.0, stand))
	spot.add_child(driver_seat)
	spot.add_to_group("seats")


func _build_controls() -> void:
	# 1. Steering wheel rim + centre horn pad:
	var wheel_rim := MeshInstance3D.new()
	wheel_rim.name = "steering wheel"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.145
	torus.outer_radius = 0.172
	torus.rings = 16
	torus.ring_segments = 8
	wheel_rim.mesh = torus
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#342A30")
	dark.roughness = 0.7
	wheel_rim.material_override = dark
	var wheel_basis := Basis(Vector3.RIGHT, deg_to_rad(62.0))
	wheel_rim.transform = Transform3D(wheel_basis, HORN_LOCAL)
	prop.add_child(wheel_rim)

	var horn_mesh := MeshInstance3D.new()
	horn_mesh.name = "moving car horn"
	var hm := CylinderMesh.new()
	hm.top_radius = 0.058
	hm.bottom_radius = 0.062
	hm.height = 0.024
	hm.radial_segments = 12
	horn_mesh.mesh = hm
	horn_mesh.material_override = dark
	horn_mesh.transform = Transform3D(wheel_basis, HORN_LOCAL + Vector3(0.0, 0.012, 0.008))
	prop.add_child(horn_mesh)
	app.house.outline(horn_mesh)
	horn_button = PushButton.new()
	horn_mesh.add_child(horn_button)
	horn_button.build(Vector3(0, -0.88, -0.47).normalized(), 0.012)
	horn_button.pressed.connect(func(hand):
		honk(hand))

	# 2. Chrome dashboard headlight pull-knob:
	var sw_mesh := MeshInstance3D.new()
	sw_mesh.name = "moving car headlights"
	var sm := CylinderMesh.new()
	sm.top_radius = 0.020
	sm.bottom_radius = 0.020
	sm.height = 0.024
	sm.radial_segments = 10
	sw_mesh.mesh = sm
	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color("#E4E8EC")
	chrome.roughness = 0.35
	sw_mesh.material_override = chrome
	sw_mesh.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), SWITCH_LOCAL)
	prop.add_child(sw_mesh)
	app.house.outline(sw_mesh)
	headlight_button = PushButton.new()
	sw_mesh.add_child(headlight_button)
	headlight_button.build(Vector3.FORWARD, 0.012)
	headlight_button.pressed.connect(func(hand):
		toggle_headlights(hand))


func _build_lights() -> void:
	_lens_off_mat = StandardMaterial3D.new()
	_lens_off_mat.albedo_color = Color("#C9D0D6")
	_lens_on_mat = StandardMaterial3D.new()
	_lens_on_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lens_on_mat.albedo_color = Color(1.0, 0.96, 0.78)

	_tail_off_mat = StandardMaterial3D.new()
	_tail_off_mat.albedo_color = Color("#7A1D20")
	_tail_on_mat = StandardMaterial3D.new()
	_tail_on_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tail_on_mat.albedo_color = Color(1.0, 0.18, 0.14)

	_beam_root = Node3D.new()
	_beam_root.name = "headlight beams"
	prop.add_child(_beam_root)

	var lens_box := BoxMesh.new()
	lens_box.size = Vector3(0.20, 0.11, 0.018)
	var beam_cone := CylinderMesh.new()
	beam_cone.top_radius = 0.08
	beam_cone.bottom_radius = 0.36
	beam_cone.height = 0.68
	beam_cone.radial_segments = 12
	beam_cone.cap_top = false
	beam_cone.cap_bottom = false
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.no_depth_test = false
	beam_mat.albedo_color = Color(1.0, 0.95, 0.72, 0.24)

	for pos: Vector3 in HEADLIGHTS_LOCAL:
		var lens := MeshInstance3D.new()
		lens.mesh = lens_box
		lens.position = pos
		prop.add_child(lens)
		app.house.box_lines(lens, AABB(-lens_box.size * 0.5, lens_box.size))
		_head_lenses.append(lens)

		var cone := MeshInstance3D.new()
		cone.mesh = beam_cone
		cone.material_override = beam_mat
		cone.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), pos + Vector3(0.0, -0.05, -0.35))
		_beam_root.add_child(cone)

	var tail_box := BoxMesh.new()
	tail_box.size = Vector3(0.22, 0.10, 0.018)
	for pos: Vector3 in TAILLIGHTS_LOCAL:
		var tl := MeshInstance3D.new()
		tl.mesh = tail_box
		tl.position = pos
		prop.add_child(tl)
		app.house.box_lines(tl, AABB(-tail_box.size * 0.5, tail_box.size))
		_tail_lenses.append(tl)


func honk(hand: Node = null) -> void:
	honks += 1
	Sounds.play("car_horn", prop.to_global( Vector3(0.0, 0.65, -2.1) ), 2.0, randf_range(0.98, 1.02))
	if hand is XRController3D:
		Haptics.pulse(hand, 0.82, 0.12, 145.0)


func toggle_headlights(hand: Node = null) -> void:
	headlights_on = not headlights_on
	Sounds.play("knob_chunk", prop.to_global(SWITCH_LOCAL), -3.0, 1.1 if headlights_on else 0.92)
	if hand is XRController3D:
		Haptics.clack(hand, 0.55)
	_apply_lights()


func _apply_lights() -> void:
	if _beam_root:
		_beam_root.visible = headlights_on
	for l in _head_lenses:
		l.material_override = _lens_on_mat if headlights_on else _lens_off_mat
	for t in _tail_lenses:
		t.material_override = _tail_on_mat if headlights_on else _tail_off_mat
	var room: Node3D = get_meta("room", null)
	if app and app.house and room:
		app.house.set_glow(room, "car_headlights", Color(0.18, 0.17, 0.13) if headlights_on else Color.BLACK)


func tidy() -> void:
	if headlights_on:
		headlights_on = false
		_apply_lights()
