# Behaviour "spray_bottle": Marge's glass perfume atomizer and blue hairspray aerosol can.
#
# One-handed VR operation:
#   - Features a visible metallic atomizer collar & front nozzle orifice on top of the bottle.
#   - When picked up in VR, aligns upright in your grip with the nozzle orifice facing straight forward
#     out the front of your hand.
#   - Squeeze the index trigger (or tap the top thumb button) to puff an aromatic cel mist cloud
#     ("spray_mist") straight out the front nozzle!
#   - Spraying toward any mirror mists a wipeable condensation patch onto the glass.
extends Node3D

var app: Node
var prop: MeshInstance3D
var carried: Carried
var sprays := 0

var _nozzle_local := Vector3(0.0, 0.11, -0.009)
var _forward_local := Vector3.FORWARD   # -Z in prop's local frame (front atomizer orifice)
var _mist: CPUParticles3D
var _trigger_was := false
var _thumb_was := false


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop as MeshInstance3D
	carried = prop.get_meta("carried", null)
	if carried == null:
		set_physics_process(false)
		return

	_build_atomizer_nozzle()
	_build_mist()

	carried.taken.connect(func(hand: XRController3D):
		_align_forward_grip(hand)
		_trigger_was = app.grabber.pulling_trigger(hand)
		_thumb_was = app.grabber.pressing_thumb(hand)
		set_physics_process(true))
	carried.released.connect(func(_hand: XRController3D):
		set_physics_process(false))
	set_physics_process(false)


func _build_atomizer_nozzle() -> void:
	var c := carried.box.get_center()
	var top_y := carried.box.end.y
	var is_perfume := "perfume" in String(prop.name).to_lower()

	# Metallic atomizer cap + distinct front spray orifice (-Z) so the front of the bottle is unmistakable:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cap := CylinderMesh.new()
	cap.top_radius = 0.0072
	cap.bottom_radius = 0.0080
	cap.height = 0.013
	cap.radial_segments = 12
	st.append_from(cap, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0055, 0.0)))

	var spout := CylinderMesh.new()
	spout.top_radius = 0.0024
	spout.bottom_radius = 0.0028
	spout.height = 0.007
	spout.radial_segments = 8
	st.append_from(spout, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0072, -0.0082)))

	var nozzle_mi := MeshInstance3D.new()
	nozzle_mi.name = "atomizer nozzle"
	nozzle_mi.mesh = st.commit()
	var nmat := StandardMaterial3D.new()
	nmat.albedo_color = Color("#E6BE46") if is_perfume else Color("#E8EEF2")
	nmat.roughness = 0.5
	nmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	nozzle_mi.material_override = nmat
	nozzle_mi.position = Vector3(c.x, top_y - 0.002, c.z)
	prop.add_child(nozzle_mi)
	app.house.outline(nozzle_mi)

	_nozzle_local = nozzle_mi.position + Vector3(0.0, 0.0072, -0.012)


func _align_forward_grip(hand: XRController3D) -> void:
	if hand == null or carried == null or not hand.get_has_tracking_data():
		return
	# Hold the spray bottle upright in your fist with the front nozzle (-Z) pointing forward out the
	# front of your hand (-hand.z projected horizontally relative to hand up):
	var up_ax := hand.global_basis.y.normalized()
	var fwd_ax := (-hand.global_basis.z - up_ax * (-hand.global_basis.z).dot(up_ax))
	if fwd_ax.length_squared() < 0.01:
		fwd_ax = -hand.global_basis.z
	fwd_ax = fwd_ax.normalized()
	var right_ax := fwd_ax.cross(up_ax).normalized()
	var world_basis := Basis(right_ax, up_ax, -fwd_ax).orthonormalized()
	var center_offset := carried.box.get_center()
	var grip_origin := hand.global_transform * Hands.GRIP - world_basis * center_offset
	carried._grip = hand.global_transform.affine_inverse() * Transform3D(world_basis, grip_origin)
	var seen_hand := Hands.collision_hand(hand)
	if seen_hand != null:
		var anchor := seen_hand.get_parent() as Node3D
		if anchor != null and anchor != hand:
			anchor.transform = carried._grip.affine_inverse()


func _build_mist() -> void:
	_mist = CPUParticles3D.new()
	_mist.name = "spray mist"
	_mist.top_level = true
	_mist.local_coords = false
	_mist.emitting = false
	_mist.one_shot = true
	_mist.explosiveness = 0.90
	_mist.amount = 20
	_mist.lifetime = 0.46
	var drop := SphereMesh.new()
	drop.radius = 0.0085
	drop.height = 0.017
	drop.radial_segments = 6
	drop.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var is_perfume := "perfume" in String(prop.name).to_lower()
	mat.albedo_color = Color(0.95, 0.78, 0.96, 0.55) if is_perfume else Color(0.82, 0.93, 1.0, 0.55)
	drop.material = mat
	_mist.mesh = drop
	_mist.direction = Vector3.FORWARD
	_mist.spread = 22.0
	_mist.initial_velocity_min = 0.85
	_mist.initial_velocity_max = 1.65
	_mist.damping_min = 2.4
	_mist.damping_max = 3.2
	_mist.gravity = Vector3(0.0, -0.25, 0.0)
	add_child(_mist)


func spray(hand: XRController3D = null) -> void:
	if carried == null or carried.broken:
		return
	sprays += 1
	var h := hand if hand != null else carried.holder
	var from := carried.body.to_global(_nozzle_local)
	# Always emit straight out the physical front nozzle orifice (-Z of bottle body) in world space!
	var aim := (carried.body.global_basis * _forward_local).normalized()
	_mist.global_transform = Transform3D(Basis.IDENTITY, from)
	_mist.direction = (aim + Vector3(0.0, 0.08, 0.0)).normalized()
	_mist.restart()
	_mist.emitting = true
	Sounds.play("spray_mist", from, -2.0, randf_range(0.95, 1.08))
	if h != null:
		Haptics.tap(h, 0.52)

	# Mist any mirror directly in front of the nozzle within 0.60 m, and douse small flames hit by the mist:
	for dist: float in [0.16, 0.32, 0.48]:
		var target_pt: Vector3 = from + aim * dist
		Fire.douse(get_tree(), target_pt, 0.10, 0.004)
		for m: Node in get_tree().get_nodes_in_group("mirrors"):
			if m.has_method("add_mist_patch"):
				m.add_mist_patch(target_pt, 0.13, 0.55)


func _physics_process(_dt: float) -> void:
	if carried == null or carried.holder == null or carried.broken:
		set_physics_process(false)
		return
	var hand := carried.holder
	var trig_now: bool = app.grabber.pulling_trigger(hand)
	var thumb_now: bool = app.grabber.pressing_thumb(hand)
	if (trig_now and not _trigger_was) or (thumb_now and not _thumb_was):
		spray(hand)
	_trigger_was = trig_now
	_thumb_was = thumb_now
