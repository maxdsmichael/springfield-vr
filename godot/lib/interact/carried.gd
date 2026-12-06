# A loose thing you can pick up, carry, drop and throw.
#
# It is not glued to the hand (decision R5): every physics step it is pushed toward where the real hand
# has it, so it stops at a shelf or a wall, and the hand you see stays on it. Let go and it keeps the
# speed and spin the hand gave it. Whatever it strikes on the way gets a `hit`.
#
# Until something first takes or strikes it, it is frozen where the room put it: a kitchen full of
# loose things costs nothing, and nothing slides off a shelf by itself.
#
# A prop tagged "grabbable" in a room spec gets one from House. A behaviour that makes its own loose
# things (records) adds a Carried as a child of each RigidBody3D.
class_name Carried
extends Holdable

const TOP_SPEED := 12.0      # metres a second: the fastest it chases the hand
const TOP_SPIN := 30.0       # radians a second
const LEFT_BEHIND := 0.25    # caught on something, this far behind the hand, it comes to the hand
const HIT_SPEED := 0.6       # metres a second: slower touches are not a hit

var body: RigidBody3D
var box := AABB()            # its size in its own frame, for measuring reach
var _grip: Transform3D       # where it sits in the hand
var _home: Transform3D
var _speed := 0.0            # last step's, since a collision has already slowed it when we hear of it


# For a prop from a room: a body the shape of its mesh, which the mesh then follows.
static func make(mesh: MeshInstance3D, solids: Node3D, also_layers := 0) -> Carried:
	var b := RigidBody3D.new()
	b.name = "Loose " + mesh.name
	var size := mesh.mesh.get_aabb()
	b.mass = clampf(size.get_volume() * 40.0, 0.1, 12.0)   # furniture is mostly air
	var shape := CollisionShape3D.new()
	shape.shape = mesh.mesh.create_convex_shape(true, true)
	b.add_child(shape)
	solids.add_child(b)
	b.global_transform = mesh.global_transform
	var follow := RemoteTransform3D.new()
	follow.update_scale = false
	b.add_child(follow)
	follow.remote_path = follow.get_path_to(mesh)
	var carried := Carried.new()
	carried.box = size
	b.add_child(carried)
	b.collision_layer |= also_layers
	return carried


func _enter_tree() -> void:
	super()
	body = part as RigidBody3D
	if body.has_meta("holdable"):   # leaving and re-entering the tree
		return
	body.set_meta("holdable", self)
	body.collision_layer |= Layers.ITEMS
	body.collision_mask = Layers.WORLD | Layers.HAND_WORLD | Layers.ITEMS | Layers.MOVING
	body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	body.freeze = true
	body.continuous_cd = true
	body.contact_monitor = true
	body.max_contacts_reported = 4
	body.body_entered.connect(_on_touch)
	taken.connect(_on_taken)
	released.connect(_on_released)
	hit.connect(_on_hit)
	_home = body.global_transform


func _ready() -> void:
	_home = body.global_transform


func reach(point: Vector3) -> float:
	var local := body.global_transform.affine_inverse() * point
	return local.distance_to(local.clamp(box.position, box.end))


func can_take(_hand: XRController3D) -> bool:   # also out of the other hand
	return true


func tidy() -> void:
	body.freeze = true
	body.global_transform = _home
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO


func _on_taken(c: XRController3D) -> void:
	var seen := Hands.collision_hand(c)
	_grip = (seen if seen else c).global_transform.affine_inverse() * body.global_transform
	body.freeze = false
	body.gravity_scale = 0.0


func _on_released(_c: XRController3D) -> void:
	body.gravity_scale = 1.0


func _on_hit(_by: Node3D, _at: Vector3, _how_fast: float) -> void:
	body.set_deferred("freeze", false)   # knocked loose: from here physics carries it (deferred: we are inside the physics step)


func _on_touch(other: Node) -> void:
	if _speed > HIT_SPEED:
		Holdable.strike(other, body, body.global_position, _speed)


func _physics_process(dt: float) -> void:
	_speed = body.linear_velocity.length()
	if holder == null:
		return
	var want := holder.global_transform * _grip
	if want.origin.distance_to(body.global_position) > LEFT_BEHIND:
		body.global_transform = want.orthonormalized()
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		return
	body.linear_velocity = ((want.origin - body.global_position) / dt).limit_length(TOP_SPEED)
	var turn := (want.basis.orthonormalized() * body.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
	var angle := turn.get_angle()
	if angle > PI:
		angle -= TAU
	body.angular_velocity = (turn.get_axis() * angle / dt).limit_length(TOP_SPIN) if absf(angle) > 0.001 else Vector3.ZERO
