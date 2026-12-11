# A thing that swings when something touches it. It hangs from its top (a ceiling lamp, a hanging
# basket), or stands on its foot and springs back upright (the leaves of a plant).
#
# It is a real physics body on a joint (decision I3), so a hand, an elbow or a thrown bottle all set it
# going, and it settles by itself, back where it was. It swings any way but does not spin. It stops
# at walls. A hand can take hold of it and bend it as far as its joint lets it go; let go, it swings back.
#
# A room spec switches one on with "swings": "down" or "up", on a prop or on a moving part
# (docs/room-spec.md). There it can also say where it turns ("pivot"), how far ("span"), and that it
# grows on another swinging part ("on": a leaf on a stem that sways itself).
class_name Swinging
extends Holdable

const FOLLOWS := 12.0  # how keenly it turns toward the hand that holds it
const TOP_TURN := 8.0  # radians a second: the fastest a hand turns it
const SETTLES := 3.0   # how quickly it comes to rest: higher is sooner
const FAR := 70.0      # degrees: as far as it swings from rest, unless the spec says
const LEVER := 0.15    # metres: its weight sits at least this far from the joint, or a flat leaf would only drift back

var body: RigidBody3D
var box := AABB()      # its size in its own frame, for measuring reach
var _rest: Transform3D
var _pivot: Vector3    # where its joint is, in the world
var _held_at: Vector3  # where the hand has it, in its own frame
var _children: Array[Swinging] = []


# `up`: it stands on its foot. Otherwise it hangs from its top. `solids` is a node that never moves.
# `info` is the part's extras ("pivot", "span"). `on` is the swinging body it is fixed to, if not the room.
static func make(mesh: MeshInstance3D, solids: Node3D, up: bool, info := {}, on: RigidBody3D = null) -> Swinging:
	var swinging := Swinging.new()
	var b := RigidBody3D.new()
	b.name = "Swinging " + mesh.name
	b.collision_layer = Layers.MOVING
	b.collision_mask = Layers.ITEMS | Layers.HANDS | Layers.WORLD   # walls stop it. Not furniture: a leaf rests against its own pot
	b.mass = 0.2 if on else 1.0   # a leaf barely moves its stem
	b.gravity_scale = -1.0 if up else 1.0   # a standing thing is a hanging thing upside down: "gravity" pulls it upright
	b.angular_damp = SETTLES
	b.continuous_cd = true   # knocked hard, it still stops at a wall instead of ending up behind it
	b.physics_material_override = PhysicsMaterial.new()   # it comes off a wall, and never hangs up on one
	b.physics_material_override.bounce = 0.4
	b.physics_material_override.friction = 0.0
	if on:
		var parent_swing := Holdable.of(on) as Swinging
		if parent_swing:
			parent_swing._children.append(swinging)
	# Its shape and size are its own mesh and those of the parts split off it (a lamp's shade).
	var box := mesh.mesh.get_aabb()
	for piece: MeshInstance3D in [mesh] + mesh.find_children("*", "MeshInstance3D", false, false):
		if piece.mesh.get_surface_count() == 0 or piece.material_override is ShaderMaterial:   # not its outlines
			continue
		var shape := CollisionShape3D.new()
		shape.set_meta("prop", piece)
		shape.shape = piece.mesh.create_convex_shape(true, true)
		if piece != mesh:
			shape.transform = piece.transform
			box = box.merge(piece.transform * piece.mesh.get_aabb())
		b.add_child(shape)
	solids.add_child(b)
	b.global_transform = mesh.global_transform
	var follow := RemoteTransform3D.new()
	follow.update_scale = false
	b.add_child(follow)
	follow.remote_path = follow.get_path_to(mesh)
	var pivot := Vector3(box.get_center().x, box.position.y if up else box.end.y, box.get_center().z)
	if info.has("pivot"):   # written by the build in Blender's axes, z up
		pivot = Vector3(info.pivot[0], info.pivot[2], -info.pivot[1])
	# Its weight is put straight over (or under) the joint, so it rests just as the room was built.
	b.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	b.center_of_mass = pivot + Vector3.UP * maxf(box.size.y / 2.0, LEVER) * (1.0 if up else -1.0)
	var joint := ConeTwistJoint3D.new()   # it turns about its own x: that points straight up, and is the way it may not spin
	solids.add_child(joint)
	joint.global_transform = Transform3D(Basis(Vector3.BACK, PI / 2.0), mesh.global_transform * pivot)
	joint.node_a = joint.get_path_to(b)
	if on:
		joint.node_b = joint.get_path_to(on)
	joint.swing_span = deg_to_rad(info.get("span", FAR))
	joint.twist_span = 0.0
	swinging.body = b
	swinging.box = box
	swinging._rest = b.global_transform
	swinging._pivot = mesh.global_transform * pivot
	b.add_child(swinging)
	b.set_meta("holdable", swinging)   # a thrown thing that strikes it tells it so
	swinging.taken.connect(swinging._on_taken)
	swinging.hit.connect(func(_by: Node3D, _at: Vector3, _speed: float) -> void: swinging._wake())
	b.sleeping_state_changed.connect(swinging._on_sleeping_changed)
	return swinging


# What it touches as the room was built is no obstacle to it: the ceiling a lamp hangs from, the wall
# a leaf leans on. Everything else of the room stops it.
func _ready() -> void:
	await get_tree().physics_frame
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = Layers.WORLD
	query.margin = 0.03   # and what it all but touches: tilting, a basket's rim would rise into the ceiling
	for shape in body.get_children():
		if shape is CollisionShape3D:
			query.shape = shape.shape
			query.transform = shape.global_transform
			for found: Dictionary in body.get_world_3d().direct_space_state.intersect_shape(query):
				body.add_collision_exception_with(found.collider)


func reach(point: Vector3) -> float:
	var local := body.global_transform.affine_inverse() * point
	return local.distance_to(local.clamp(box.position, box.end))


func _reach_frame() -> Node3D:   # what reach() measures to, for the Grabber's quick first test (Holdable.far_from)
	return body


func _reach_box() -> AABB:
	return box


func _wake() -> void:
	body.sleeping = false
	body.continuous_cd = true
	set_physics_process(true)
	for child: Swinging in _children:
		if is_instance_valid(child):
			child._wake()


func _on_sleeping_changed() -> void:
	if not body.sleeping:
		_wake()
		return
	if holder != null or body.global_basis.y.angle_to(_rest.basis.y) > 0.03 or body.global_basis.x.angle_to(_rest.basis.x) > 0.03:
		body.set_deferred("sleeping", false)
		return
	if _passing.is_empty():
		body.continuous_cd = false
		set_physics_process(false)


func _on_taken(c: XRController3D) -> void:
	_wake()
	var local := body.global_transform.affine_inverse() * c.global_position
	_held_at = local.clamp(box.position, box.end)
	let_pass(c, body)


# Held, it turns about its joint so that the place the hand took goes where the hand goes.
func _physics_process(_dt: float) -> void:
	clear_passed(body)
	if holder == null:
		if body.sleeping and _passing.is_empty() and body.global_basis.y.angle_to(_rest.basis.y) <= 0.03:
			body.continuous_cd = false
			set_physics_process(false)
		return
	var at := body.global_transform * _held_at
	var arm := at - _pivot
	var turn := arm.cross(holder.global_position - at) / maxf(arm.length_squared(), 0.0025)
	body.angular_velocity = (turn * FOLLOWS).limit_length(TOP_TURN)


func tidy() -> void:
	if holder == null and body.global_transform.is_equal_approx(_rest) and body.linear_velocity.length_squared() < 0.0001 and body.angular_velocity.length_squared() < 0.0001:
		return
	_wake()
	body.global_transform = _rest
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
