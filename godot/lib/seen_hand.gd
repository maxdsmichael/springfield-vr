# The hand you see: XR Tools' collision hand (it stops at walls and furniture while your real hand
# carries on), doing the same thing for less. Each physics step XR Tools turns it toward your real
# hand, asking the physics world about each of its 16 shapes, then slides it there, casting all 16. On
# the headset that was the biggest steady cost of the physics step, and its worst frames (a turn, a
# doorway, the stairs). It moves exactly as before; what changed is how much it asks:
# - In free air it goes straight to your real hand. One ball round the whole move, as wide as the hand
#   reaches, finds nothing it could touch, so the turn and the slide would have ended there anyway.
#   Near something, it moves as XR Tools moves it, without the ball.
# - The turn asks about each different shape once. XR Tools tries every shape at the wrist, not where
#   the shape is, and there the finger capsules (all one shape) and the fingertip balls lie inside the
#   palm's box: while the palm is on, it alone gives the same answer.
# - XR Tools also moved the hand a second time whenever the body moved (player_moved), which is every
#   step, since the body follows your head. The hand's own step comes right after the body's and takes
#   it all the way to your real hand anyway.
# - When the fingers move, XR Tools finds each finger's shape by the bone's name, every frame. The
#   bones are looked up once here.
class_name SeenHand
extends XRToolsCollisionHand

const NEAR_WAIT := 6   # steps: once something is found near the hand, it moves as XR Tools moves it this many steps before looking again
const BEYOND := 0.07   # metres: the most a shape reaches past the middle of a palm or finger shape (the palm's box, a fingertip's ball past its finger)

var _clear_query: PhysicsShapeQueryParameters3D
var _ball := SphereShape3D.new()
var _shapes: Array[CollisionShape3D] = []   # every shape of the hand, for the turn
var _shapes_counted := -1                   # how many children the hand had when they were listed
var _in_palm := {}                          # Shape3D -> whether it fits inside the palm's box, both at the wrist
var _bones: Array[Array] = []               # [bone, its shape, the shape's place on the bone], once found
var _bones_of: Skeleton3D
var _near_wait := 0
var _reach := 0.25                          # metres: no shape of the hand is further than this from its middle (tests/hands_probe.gd checks)


# Nothing to do: the step that follows moves the hand all the way (see the top).
func _on_player_moved(_delta_transform: Transform3D) -> void:
	pass


func _move_to_target(delta: float) -> void:
	if mode == CollisionHandMode.COLLIDE and _target and _held_weight <= 0.0:
		if _near_wait > 0:   # something was near a moment ago, and most likely still is: no use looking
			_near_wait -= 1
		elif _clear(_target.global_position):
			global_transform = _target.global_transform
			force_update_transform()
			return
		else:
			_near_wait = NEAR_WAIT
	super(delta)


# Whether nothing the hand feels is near its way from where it is to `to`: a ball over the whole move,
# grown by how far the hand's shapes reach. Within a metre only; further, XR Tools jumps it there itself.
func _clear(to: Vector3) -> bool:
	var from := global_position
	var half := from.distance_to(to) / 2.0
	if half > TELEPORT_DISTANCE / 2.0:
		return false
	if _clear_query == null:
		_clear_query = PhysicsShapeQueryParameters3D.new()
		_clear_query.shape = _ball
	var radius := ceilf((half + _reach) * 50.0) / 50.0   # in 2 cm steps, rounded up, so the ball is rarely remade
	if radius != _ball.radius:
		_ball.radius = radius
	_clear_query.collision_mask = collision_mask
	_clear_query.transform = Transform3D(Basis.IDENTITY, (from + to) / 2.0)
	return get_world_3d().direct_space_state.intersect_shape(_clear_query, 1).is_empty()


# XR Tools' own turn (XRToolsForceBody.rotate_and_collide), asking about fewer shapes for the same answer.
func rotate_and_collide(target_global_basis: Basis, step_angle: float = deg_to_rad(5.0)) -> ForceBodyCollision:
	sync_to_physics = false
	var from_quat := Quaternion(global_basis)
	var to_quat := Quaternion(target_global_basis)
	var angle := from_quat.angle_to(to_quat)
	if angle < 0.008:
		global_basis = target_global_basis
		return null
	var ret: ForceBodyCollision = null
	var direct_state := PhysicsServer3D.space_get_direct_state(PhysicsServer3D.body_get_space(get_rid()))
	var steps := ceilf(angle / step_angle)
	var exception_rids: Array[RID] = []
	for collision_exception in get_collision_exceptions():
		if is_instance_valid(collision_exception):
			exception_rids.push_back(collision_exception.get_rid())
		else:
			push_warning("freed object still exists in a collision exception")
	exception_rids.push_back(get_rid())
	var shape_rids := _turn_shapes()
	if _rot_query == null:
		_rot_query = PhysicsShapeQueryParameters3D.new()
		_rot_query.collide_with_areas = false
		_rot_query.collide_with_bodies = true
	var query := _rot_query
	query.collision_mask = collision_mask
	query.exclude = exception_rids
	var step := 0.0
	var new_quat := from_quat
	var t := global_transform
	while step < steps and not ret:
		step += 1.0
		var test_quat := from_quat.slerp(to_quat, step / steps)
		t.basis = Basis(test_quat)
		query.transform = t
		for rid in shape_rids:
			query.shape_rid = rid
			var collision := direct_state.get_rest_info(query)
			if not collision.is_empty():
				ret = ForceBodyCollision.new()
				ret.collider = instance_from_id(collision["collider_id"])
				ret.position = collision["point"]
				ret.normal = collision["normal"]
				break
		if not ret:
			new_quat = test_quat
	global_basis = Basis(new_quat)
	return ret


# The shapes the turn asks about: each switched-on shape once (the finger capsules share one), and
# while the palm is on, none that fits inside it.
func _turn_shapes() -> Array[RID]:
	if get_child_count(true) != _shapes_counted:
		_shapes_counted = get_child_count(true)
		_shapes.clear()
		for node in get_children(true):
			if node is CollisionShape3D and (node as CollisionShape3D).shape:
				_shapes.append(node)
	var palm := _palm_collision_shape
	var palm_on := palm != null and not palm.disabled and palm.shape is BoxShape3D
	var rids: Array[RID] = []
	for s in _shapes:
		if s.disabled or (palm_on and s != palm and _fits_in_palm(s.shape, palm.shape)):
			continue
		var rid := s.shape.get_rid()
		if not rids.has(rid):
			rids.append(rid)
	return rids


# Whether `shape` lies inside the palm's box when both sit at the same place, as the turn tries them.
# The box is taken with its corners and edges rounded off as far as they can be (Jolt rounds a box's
# corners by its margin), so this holds whatever the margins are.
func _fits_in_palm(shape: Shape3D, box: BoxShape3D) -> bool:
	if not _in_palm.has(shape):
		var half := box.size / 2.0
		var rounded := minf(half.x, minf(half.y, half.z))
		var fits := false
		if shape is SphereShape3D:
			fits = (shape as SphereShape3D).radius <= rounded
		elif shape is CapsuleShape3D:   # along its own y, as the box's y
			var capsule := shape as CapsuleShape3D
			fits = capsule.radius <= rounded and capsule.height / 2.0 - capsule.radius <= half.y - rounded
		_in_palm[shape] = fits
	return _in_palm[shape]


# XR Tools' own (XRToolsCollisionHand._on_skeleton_updated), with each shape's bone found once. It also
# keeps how far the shapes reach (_reach): usually under 20 cm, but for a frame after the hand you see
# jumps, the shapes are placed from where the hand model was, which can be far.
func _on_skeleton_updated() -> void:
	if not hand_skeleton:
		return
	var far := 0.0
	if _bones_of != hand_skeleton or _bones.is_empty():
		super()   # makes the finger shapes the first time
		_bones.clear()
		_bones_of = hand_skeleton
		for i in hand_skeleton.get_bone_count():
			var bone_name := hand_skeleton.get_bone_name(i)
			if bone_name == "Palm_L" or bone_name == "Palm_R":
				_bones.append([i, _palm_collision_shape, Transform3D(Basis.IDENTITY, Vector3(-0.02 if bone_name == "Palm_L" else 0.02, 0.025, 0.0))])
			elif _digit_collision_shapes.has(bone_name):
				_bones.append([i, _digit_collision_shapes[bone_name], Transform3D(Basis.IDENTITY, Vector3(0.0, 0.015, 0.0))])
		for b in _bones:
			if b[1] != null:
				far = maxf(far, (b[1] as CollisionShape3D).transform.origin.length())
		_reach = far + BEYOND
		return
	var to_hand := global_transform.inverse() * hand_skeleton.global_transform
	for b in _bones:
		var shape: CollisionShape3D = b[1]
		if shape == null:
			continue
		var next_xf: Transform3D = to_hand * hand_skeleton.get_bone_global_pose(b[0]) * b[2]
		far = maxf(far, next_xf.origin.length())
		if not shape.transform.is_equal_approx(next_xf):
			shape.transform = next_xf
	_reach = far + BEYOND
