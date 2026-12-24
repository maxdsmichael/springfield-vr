# A part that runs in a straight line: a drawer, a sliding closet door. It rides on a real physics
# joint (decision I3), like a hinge, so a hand, an elbow or a thrown thing can all move it.
#
# A room spec switches one on by giving a part a "slide" (docs/room-spec.md); a cupboard's drawers get
# theirs from the build. House adds the Slide; a behaviour only listens to `opened` and `shut`.
#
# How it feels: take it anywhere you can see it and pull. It follows the hand along its line only, and
# keeps a little of its speed when let go. At either end it stops with a soft knock. Let go nearly
# shut and it pulls itself closed and stays: a shut drawer stands still, and nothing but a hand opens it.
#
# Loose things lying in it ride along, frozen in their place, until a hand takes them (Carried.sit_on).
# A loose thing let go into it lies in it and rides along too.
class_name Slide
extends Holdable

signal opened   # it has left its shut position
signal shut     # it is back, and stays

const FOLLOW := 20.0      # how eagerly a held drawer goes to the hand, per second
const TOP_SPEED := 3.0    # metres a second: the fastest a hand can pull it
const DRAG := 8.0         # its runners' friction: let go at 1 m/s, it runs on about 12 cm
const MASS := 2.0         # kilograms: a thrown thing nudges it
const CLOSING := 0.25     # metres a second, while it pulls itself shut
const LATCHED := 0.002    # metres: this near shut, it is shut
const KNOCK_SPEED := 0.12 # metres a second: arriving at an end faster than this knocks
const REACH_PAST := 0.03  # metres: a hand pulling past an end still pushes it there

var high := 0.4             # metres: how far it runs out
var inside := 0.0           # metres of it, along its line, hidden in the furniture when shut. Hands take only what shows
var shut_sound := "slide_shut"
var shut_within := 0.03     # metres: nearer than this to shut, it closes itself. 0: it never does
var opens_at := 0.0         # metres: so far out it tells that it is `opened`. 0: where it no longer closes itself
var body: RigidBody3D
var riders: Array[Carried] = []   # loose things lying in it (Carried.sit_on)
var _rest: Transform3D      # the body when shut
var _axis: Vector3          # the way it opens, in the world
var _lip: float             # stationary cabinet face along that axis, in world metres
var _box := AABB()          # its size, in its own frame
var _offset := 0.0          # the hand's place along the line minus the drawer's, when it was taken
var _speed := 0.0           # last step's speed along the line: a stop has already slowed it when we hear of it
var _open := false
var _released := false    # the catch is lifted while a spring starts the drawer
var _knocked := false       # it has knocked at the end it is at


# `axis` is the way it opens, in the part's own frame. `run` is how far, in metres. `boxes` are the
# shapes hands and loose things feel, in the part's own frame (a drawer is open at the top, so loose
# things can lie in it); with none, one box round the part. `solids` is a node that never moves.
func build(axis: Vector3, run: float, hidden: float, boxes: Array, solids: Node3D) -> void:
	var mesh := part as MeshInstance3D
	high = run
	inside = hidden
	_rest = mesh.global_transform
	_axis = (_rest.basis * axis).normalized()
	_box = mesh.mesh.get_aabb()
	_lip = (_rest * _box.get_support(-axis)).dot(_axis) + inside

	body = RigidBody3D.new()
	body.name = "Sliding " + mesh.name
	body.collision_layer = Layers.MOVING
	body.collision_mask = Layers.ITEMS | Layers.HANDS
	body.mass = MASS
	body.gravity_scale = 0.0          # the runners hold it up
	body.lock_rotation = true         # it only runs along its line
	# A tracked fist can shove a slider joint sideways by several centimetres
	# in one step, enough to knock things out of the drawer above. Constrain
	# the body itself on every world axis perpendicular to its runners.
	body.axis_lock_linear_x = is_zero_approx(_axis.x)
	body.axis_lock_linear_y = is_zero_approx(_axis.y)
	body.axis_lock_linear_z = is_zero_approx(_axis.z)
	body.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	body.linear_damp = DRAG
	body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	body.freeze = shut_within > 0.0   # shut
	for box: AABB in (boxes if not boxes.is_empty() else [_box]):
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = box.size
		shape.position = box.get_center()
		body.add_child(shape)
	solids.add_child(body)
	body.global_transform = _rest
	body.set_meta("holdable", self)
	body.contact_monitor = true       # what it runs into is struck
	body.max_contacts_reported = 4
	body.body_entered.connect(func(other: Node): Holdable.strike(other, body, other.global_position if other is Node3D else body.global_position, absf(_speed)))

	var follow := RemoteTransform3D.new()   # the part you see goes where the body goes
	follow.update_scale = false
	body.add_child(follow)
	follow.remote_path = follow.get_path_to(mesh)

	# The joint runs along its own x, between its limits: shut (0) and fully out.
	var joint := SliderJoint3D.new()
	solids.add_child(joint)
	var side := _axis.cross(Vector3.UP if absf(_axis.y) < 0.9 else Vector3.RIGHT).normalized()
	joint.global_transform = Transform3D(Basis(_axis, side.cross(_axis), side), _rest.origin)
	joint.node_a = joint.get_path_to(body)
	joint.set_param(SliderJoint3D.PARAM_LINEAR_LIMIT_LOWER, 0.0)
	joint.set_param(SliderJoint3D.PARAM_LINEAR_LIMIT_UPPER, high)

	taken.connect(_on_taken)
	# A hand or a thrown thing that pushes it while it stands open wakes its body, and that wakes this too.
	body.sleeping_state_changed.connect(func():
		if not body.sleeping:
			set_physics_process(true))


# How far it is out, in metres.
func offset() -> float:
	return (body.global_position - _rest.origin).dot(_axis)


# Put it so far out at once (tidying up, test hooks).
func set_offset(metres: float) -> void:
	_released = false
	body.global_transform = _rest.translated(_axis * metres)
	body.linear_velocity = Vector3.ZERO
	_speed = 0.0
	body.freeze = shut_within > 0.0 and metres < LATCHED
	_open = metres > LATCHED
	if not body.freeze:
		body.sleeping = false
		set_physics_process(true)


# A till latch releases the real joint. A hand can still stop the drawer.
func spring_open(metres_per_second: float) -> void:
	if holder or not body.freeze or metres_per_second <= 0.0:
		return
	_released = true
	body.freeze = false
	body.sleeping = false
	body.linear_velocity = _axis * minf(metres_per_second, TOP_SPEED)
	set_physics_process(true)


func tidy() -> void:
	if holder == null and not _open and absf(offset()) < 0.0005:
		return
	set_offset(0.0)


# Whether a point in the world is in it, or just on it: a loose thing there rides along.
func holds(point: Vector3) -> bool:
	return _box.grow(0.02).has_point(body.global_transform.affine_inverse() * point)


# A fingertip can be below the counter while the palm is on a prop above.
# Only offer a rider once its near edge has cleared the cabinet.
func exposes(bounds: AABB) -> bool:
	return inside <= 0.0 or (offset() > LATCHED and bounds.get_support(_axis).dot(_axis) > _lip)


# A hand takes it anywhere that shows: its front while shut, and as much of it as has come out.
func reach(point: Vector3) -> float:
	var local := body.global_transform.affine_inverse() * point
	var box := _box
	var along := _rest.basis.inverse() * _axis
	var i := along.abs().max_axis_index()
	var hidden := clampf(inside - offset(), 0.0, box.size[i])
	if along[i] > 0.0:   # it comes out toward +i: its back end is low
		box.position[i] += hidden
	box.size[i] -= hidden
	return local.distance_to(local.clamp(box.position, box.end))


func _reach_frame() -> Node3D:   # what reach() measures to (all of it, hidden or not), for the Grabber's quick first test (Holdable.far_from)
	return body


func _reach_box() -> AABB:
	return _box


func _hand_at(c: XRController3D) -> float:
	return (c.global_position - _rest.origin).dot(_axis)


func _on_taken(c: XRController3D) -> void:
	body.freeze = false
	set_physics_process(true)
	_offset = _hand_at(c) - offset()
	let_pass(c, body)


func _physics_process(_dt: float) -> void:
	if body == null:
		return
	clear_passed(body)
	if body.freeze:
		if holder == null and _passing.is_empty():   # shut and left alone: nothing to do until a hand takes it
			set_physics_process(false)
		return
	if holder == null and body.sleeping and _passing.is_empty():   # standing open, at rest: nothing to do until something wakes it
		set_physics_process(false)
		return
	var s := offset()
	var now := body.linear_velocity.dot(_axis)   # after the last step: an end has stopped it
	if _released:
		if holder == null and now > 0.01 and s < shut_within:
			return
		_released = false
	# Arriving at an end faster than a gentle touch: a soft knock, once.
	var at_end := s > high - LATCHED or (s < LATCHED and shut_within == 0.0)
	if at_end and not _knocked and absf(_speed) > KNOCK_SPEED and absf(now) < absf(_speed) * 0.5:
		_knocked = true
		var hit_share := clampf(absf(_speed), 0.2, 1.0)
		Sounds.play("slide_knock", _middle(), linear_to_db(hit_share))
		if holder:
			Haptics.thud(holder, 0.25 + hit_share * 0.5)
	elif not at_end and s > LATCHED * 5.0 and s < high - LATCHED * 5.0:
		_knocked = false
	_speed = now
	if holder:   # it goes where the hand has it, and a little past its ends, so a pull that fast knocks
		var want := clampf(_hand_at(holder) - _offset, -REACH_PAST, high + REACH_PAST)
		body.sleeping = false
		body.linear_velocity = _axis * clampf((want - s) * FOLLOW, -TOP_SPEED, TOP_SPEED)
		_speed = body.linear_velocity.dot(_axis)
		if not at_end:
			Haptics.rub(holder, absf(_speed), 0.9, 0.12, 95.0)
	elif shut_within > 0.0 and s < LATCHED:
		Sounds.play(shut_sound, _middle(), linear_to_db(clampf(absf(_speed) / 0.5, 0.3, 1.0)))
		set_offset(0.0)
		shut.emit()
		return
	elif s < shut_within:
		body.sleeping = false
		var pull_in := minf(now, -CLOSING)   # a drawer shoved shut fast keeps its speed rather than braking
		body.linear_velocity = _axis * pull_in
		_speed = pull_in
	if not _open and s > (opens_at if opens_at > 0.0 else maxf(shut_within, LATCHED)):
		_open = true
		opened.emit()


func _middle() -> Vector3:
	return body.global_transform * _box.get_center()
