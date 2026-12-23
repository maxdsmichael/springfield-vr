# Behaviour "revolver": Homer's bedside/dresser revolver ("The Cartridge Family").
#
# One-handed VR interaction:
#   - Picking it up out of Homer's dresser drawer seats the grip upright in your palm with the barrel
#     pointing straight along your aim vector.
#   - Index trigger fires a cartoon pop shot (6-round cylinder) with a 3D cel muzzle star, recoil kick,
#     and a 25 m physics ray calling Holdable.strike—so shooting the TV from across the room switches it
#     ON or changes the channel just like Homer, shooting a glass bottle shatters it, and shooting wall
#     buttons presses them!
#   - Top thumb button spins the cylinder with metallic ratchet clicks and reloads all 6 chambers.
extends Node3D

const CAPACITY := 6
const RANGE_M := 25.0
const STRIKE_SPEED := 22.0
const FLASH_TIME := 0.055

var app: Node
var prop: MeshInstance3D
var carried: Carried
var rounds := CAPACITY
var shots := 0
var spins := 0

var _aim_local := Vector3(0.695, 0.0, -0.719)
var _up_local := Vector3(-0.719, 0.0, -0.695)
var _muzzle_local := Vector3(0.088, 0.0185, -0.088)
var _grip_local := Vector3(-0.032, 0.0185, 0.052)
var _flash: MeshInstance3D
var _flash_left := 0.0
var _trigger_was := false
var _thumb_was := false


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop as MeshInstance3D
	carried = prop.get_meta("carried", null)
	if carried == null:
		set_physics_process(false)
		return
	_measure_geometry()
	_build_muzzle_flash()

	carried.taken.connect(_on_taken)
	carried.released.connect(func(_c: XRController3D):
		_trigger_was = false
		_thumb_was = false
		if _flash_left <= 0.0:
			set_physics_process(false))
	set_physics_process(false)


func _measure_geometry() -> void:
	if prop.mesh == null or prop.mesh.get_surface_count() == 0:
		return
	var arrays := prop.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if verts.is_empty():
		return
	var box := prop.mesh.get_aabb()
	var mid := box.get_center()
	# The cylindrical barrel muzzle + front sight has high local vertex density at its extremity,
	# whereas the 4-corner pistol grip slab has sparse vertices at its butt.
	var muzzle_v := verts[0]
	var best_score := -1.0
	for v in verts:
		var dist := Vector2(v.x - mid.x, v.z - mid.z).length()
		if dist < 0.065:
			continue
		var near_count := 0
		for u in verts:
			if v.distance_squared_to(u) <= 0.036 * 0.036:
				near_count += 1
		var score := float(near_count) * dist
		if score > best_score:
			best_score = score
			muzzle_v = v

	# Average the ring of vertices right at the muzzle cap for a dead-centre muzzle point:
	var muzzle_sum := Vector3.ZERO
	var muzzle_n := 0
	for u in verts:
		if muzzle_v.distance_squared_to(u) <= 0.016 * 0.016:
			muzzle_sum += u
			muzzle_n += 1
	_muzzle_local = (muzzle_sum / float(muzzle_n)) if muzzle_n > 0 else muzzle_v
	_muzzle_local.y = mid.y

	# Butt is the vertex furthest from the muzzle; hammer/heel is furthest above the butt->muzzle chord:
	var butt_v := verts[0]
	var max_span2 := -1.0
	for v in verts:
		var s2 := Vector2(v.x - _muzzle_local.x, v.z - _muzzle_local.z).length_squared()
		if s2 > max_span2:
			max_span2 = s2
			butt_v = v
	var chord := Vector3(_muzzle_local.x - butt_v.x, 0.0, _muzzle_local.z - butt_v.z).normalized()
	var chord_perp := Vector3(-chord.z, 0.0, chord.x)
	var heel_v := butt_v
	var best_perp := -1.0
	var heel_sign := 1.0
	for v in verts:
		var rel := Vector3(v.x - butt_v.x, 0.0, v.z - butt_v.z)
		var along := rel.dot(chord)
		if along < 0.02 or along > 0.16:
			continue
		var p := rel.dot(chord_perp)
		if absf(p) > best_perp:
			best_perp = absf(p)
			heel_v = v
			heel_sign = signf(p)
	var breech := heel_v.lerp(butt_v, 0.25)
	var flat_aim := Vector3(_muzzle_local.x - breech.x, 0.0, _muzzle_local.z - breech.z)
	if flat_aim.length() > 0.01:
		_aim_local = flat_aim.normalized()
	var up_candidate := chord_perp * heel_sign
	_up_local = (up_candidate - _aim_local * up_candidate.dot(_aim_local)).normalized()
	_grip_local = Vector3(
		lerpf(heel_v.x, butt_v.x, 0.52) + _aim_local.x * 0.018,
		mid.y,
		lerpf(heel_v.z, butt_v.z, 0.52) + _aim_local.z * 0.018
	)


func _build_muzzle_flash() -> void:
	_flash = MeshInstance3D.new()
	_flash.name = "muzzle flash"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for plane: Basis in [Basis.IDENTITY, Basis(Vector3.FORWARD, PI * 0.5), Basis(Vector3.UP, PI * 0.5)]:
		for spike in 6:
			var a0 := TAU * float(spike) / 6.0
			var a1 := a0 + TAU / 12.0
			var a2 := a0 + TAU / 6.0
			var tip := plane * Vector3(cos(a1) * 0.065, sin(a1) * 0.065, 0.025)
			var p0 := plane * Vector3(cos(a0) * 0.014, sin(a0) * 0.014, 0.0)
			var p2 := plane * Vector3(cos(a2) * 0.014, sin(a2) * 0.014, 0.0)
			st.add_vertex(Vector3.ZERO)
			st.add_vertex(p0)
			st.add_vertex(tip)
			st.add_vertex(Vector3.ZERO)
			st.add_vertex(tip)
			st.add_vertex(p2)
	_flash.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(1.0, 0.86, 0.24)
	_flash.material_override = mat
	_flash.position = _muzzle_local + _aim_local * 0.012
	_flash.visible = false
	prop.add_child(_flash)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/toolbox.gd").flash(_flash, _aim_local)


func _on_taken(hand: XRController3D) -> void:
	_trigger_was = app.grabber.pulling_trigger(hand)
	_thumb_was = app.grabber.pressing_thumb(hand)
	# Seat the pistol grip upright in the VR palm so the barrel points straight forward (-Z of controller)!
	var side_local := _up_local.cross(-_aim_local).normalized()
	var gun_frame := Basis(side_local, _up_local, -_aim_local).orthonormalized()
	var aim_tilt := Basis(Vector3.RIGHT, deg_to_rad(-14.0))
	var grip_basis := aim_tilt * gun_frame.inverse()
	var grip_origin := Hands.GRIP - grip_basis * _grip_local
	carried._grip = Transform3D(grip_basis, grip_origin)
	carried._wanted = (hand.global_transform * carried._grip).origin
	var anchor: Node3D = app.grabber.anchor_of(hand)
	if is_instance_valid(anchor):
		anchor.transform = carried._grip.affine_inverse()
		if Hands.fingers(hand):
			Hands.fingers(hand).close_round(carried.touches, anchor.global_transform)
	set_physics_process(true)


func muzzle_world() -> Vector3:
	return carried.body.to_global(_muzzle_local)


func aim_world() -> Vector3:
	return (carried.body.global_basis * _aim_local).normalized()


func spin_cylinder(hand: XRController3D = null) -> void:
	rounds = CAPACITY
	spins += 1
	var at := muzzle_world()
	Sounds.play("knob_click", at, -3.0, 1.32)
	get_tree().create_timer(0.055).timeout.connect(func():
		if is_inside_tree():
			Sounds.play("knob_click", muzzle_world(), -4.0, 1.18))
	get_tree().create_timer(0.11).timeout.connect(func():
		if is_inside_tree():
			Sounds.play("knob_chunk", muzzle_world(), -3.0, 1.24))
	var h := hand if hand != null else carried.holder
	if h != null:
		Haptics.tick(h, 0.72)


func fire(hand: XRController3D = null) -> Dictionary:
	var h := hand if hand != null else carried.holder
	var from := muzzle_world()
	var dir := aim_world()
	if rounds <= 0:
		Sounds.play("knob_click", from, -2.0, 1.38)
		if h != null:
			Haptics.tick(h, 0.42)
		return {}

	rounds -= 1
	shots += 1
	_flash.visible = true
	_flash_left = FLASH_TIME
	set_physics_process(true)
	Sounds.play("revolver_shot", from, 2.0, randf_range(0.96, 1.05))
	if h != null:
		Haptics.hard_stop(h, 1.0)
	if not carried.body.freeze:
		var up_w := (carried.body.global_basis * _up_local).normalized()
		carried.body.apply_central_impulse((-dir * 0.45 + up_w * 0.35) * carried.body.mass)

	var space := get_world_3d().direct_space_state
	var mask := Layers.WORLD | Layers.HAND_WORLD | Layers.ITEMS | Layers.MOVING | Layers.HINGED
	var ray := PhysicsRayQueryParameters3D.create(from, from + dir * RANGE_M, mask, [carried.body.get_rid()])
	var hit := space.intersect_ray(ray)
	if not hit.is_empty():
		var collider: Node = hit.collider
		var hit_pos: Vector3 = hit.position
		if collider is RigidBody3D and not (collider as RigidBody3D).freeze:
			(collider as RigidBody3D).apply_impulse(dir * 3.6, hit_pos - (collider as RigidBody3D).global_position)
		Holdable.strike(collider, carried.body, hit_pos, STRIKE_SPEED)
	return hit


func _physics_process(dt: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= dt
		if _flash_left <= 0.0:
			_flash.visible = false
	if carried == null or carried.holder == null:
		if _flash_left <= 0.0:
			set_physics_process(false)
		return
	var hand := carried.holder
	var thumb_now: bool = app.grabber.pressing_thumb(hand)
	if thumb_now and not _thumb_was:
		spin_cylinder(hand)
	_thumb_was = thumb_now

	var trig_now: bool = app.grabber.pulling_trigger(hand)
	if trig_now and not _trigger_was:
		fire(hand)
	_trigger_was = trig_now


func tidy() -> void:
	rounds = CAPACITY
	_flash_left = 0.0
	if _flash:
		_flash.visible = false
	set_physics_process(false)
