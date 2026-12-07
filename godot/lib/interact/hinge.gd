# A part that swings about a line: a door, a lid. It hangs on a real physics joint (decision I3), so
# a hand, an elbow or a thrown thing can all move it.
#
# A room spec switches one on by giving a part a "hinge" (docs/room-spec.md); cupboard doors get
# theirs from the build. House adds the Hinge; a behaviour only listens to `opened` and `shut`.
#
# How it feels: take it anywhere and swing it. It follows the hand like a door on a slightly stiff
# hinge and stays where you leave it. Let go nearly shut and it pulls itself closed and latches: a
# latched door stands still, and nothing but a hand opens it.
class_name Hinge
extends Holdable

signal opened   # it has left its shut position
signal shut     # it is back, and latched

const FOLLOW := 20.0      # how eagerly a held door goes to the hand's angle, per second
const TOP_SPEED := 12.0   # radians a second: the fastest a hand can swing it
const STIFFNESS := 4.0    # the hinge's own friction: what makes it stay where you leave it
const MASS := 2.0         # kilograms: a thrown plate nudges it, a thrown chair swings it
const CLOSING := 1.5      # radians a second, while it pulls itself shut
const LATCHED := deg_to_rad(0.7)

var low := 0.0                        # radians: as far as it goes the other way (usually 0, shut)
var high := deg_to_rad(110.0)         # radians: fully open
var shut_within := deg_to_rad(6.0)    # nearer than this to shut, it closes itself. 0: it never latches
var stays := false                    # it moves only in a hand, and stands still wherever it is let go: a tap's spout
var body: RigidBody3D
var _rest: Transform3D                # the body when shut
var _pivot: Vector3                   # a point on the hinge line, in the world
var _axis: Vector3                    # along the line: a positive angle turns counter-clockwise about it
var _across: Vector3                  # any direction square to the axis, to measure angles from
var _offset := 0.0                    # the hand's angle minus the door's, when it was taken
var _open := false


# `from` and `to` are two points on the hinge line, in the part's own frame. It opens by turning
# counter-clockwise about from -> to (right-hand rule), between `swing` [low, high] in degrees.
# `solids` is a node that never moves, which the physics body is put under.
func build(from: Vector3, to: Vector3, swing: Array, solids: Node3D) -> void:
	var mesh := part as MeshInstance3D
	low = deg_to_rad(swing[0])
	high = deg_to_rad(swing[1])
	_rest = mesh.global_transform
	_pivot = _rest * from
	_axis = (_rest * to - _pivot).normalized()
	_across = _axis.cross(Vector3.UP if absf(_axis.y) < 0.9 else Vector3.RIGHT).normalized()

	body = RigidBody3D.new()
	body.name = "Hinged " + mesh.name
	body.collision_layer = Layers.MOVING
	body.collision_mask = Layers.ITEMS | Layers.HANDS
	body.mass = MASS
	body.gravity_scale = 0.0          # the hinge holds it: a lid stays up where you leave it
	body.angular_damp = STIFFNESS
	body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	body.freeze = shut_within > 0.0   # latched
	var box := mesh.mesh.get_aabb()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = box.size
	shape.position = box.get_center()
	body.add_child(shape)
	solids.add_child(body)
	body.global_transform = _rest
	body.set_meta("holdable", self)
	body.contact_monitor = true       # what it swings into is struck: a chair in its way is knocked loose and pushed
	body.max_contacts_reported = 4
	body.body_entered.connect(func(other: Node):
		# Struck as fast as the door's face moves where it meets the thing: slowly by the hinge, fast at the
		# free edge. A glass just behind a cupboard door is touched as the door starts to open, and stays whole.
		var at: Vector3 = other.global_position if other is Node3D else _pivot
		Holdable.strike(other, body, at, body.angular_velocity.cross(at - _pivot).length()))

	var follow := RemoteTransform3D.new()   # the part you see goes where the body goes
	follow.update_scale = false
	body.add_child(follow)
	follow.remote_path = follow.get_path_to(mesh)

	# The joint turns about its own z, and measures the world against the body, so its z points
	# against our axis for its limits to mean "low to high, opening".
	var joint := HingeJoint3D.new()
	solids.add_child(joint)
	joint.global_transform = Transform3D(Basis(_across, _across.cross(_axis), -_axis), _pivot)
	joint.node_a = joint.get_path_to(body)
	joint.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
	joint.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, low)
	joint.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, high)

	taken.connect(_on_taken)
	# A hand or a thrown thing that pushes it while it stands open wakes its body, and that wakes this too.
	body.sleeping_state_changed.connect(func():
		if not body.sleeping:
			set_physics_process(true))


# How far it is open, in radians.
func angle() -> float:
	var now := body.global_basis * _rest.basis.inverse() * _across
	return atan2(_axis.dot(_across.cross(now)), _across.dot(now))


# Put it at an angle at once (tidying up, test hooks).
func set_angle(radians: float) -> void:
	body.global_transform = Transform3D(Basis(_axis, radians), _pivot) * Transform3D(Basis.IDENTITY, -_pivot) * _rest
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.freeze = stays or (shut_within > 0.0 and absf(radians) < LATCHED)
	_open = absf(radians) > LATCHED
	if not body.freeze:
		body.sleeping = false
		set_physics_process(true)


func tidy() -> void:
	set_angle(0.0)


func _hand_angle(c: XRController3D) -> float:
	var out := c.global_position - _pivot
	return atan2(_axis.dot(_across.cross(out)), _across.dot(out))


func _on_taken(c: XRController3D) -> void:
	body.freeze = false
	set_physics_process(true)
	_offset = _hand_angle(c) - angle()
	let_pass(c, body)


func _physics_process(_dt: float) -> void:
	if body == null:
		return
	clear_passed(body)
	if stays and holder == null:
		body.freeze = true
	if body.freeze:
		if holder == null and _passing.is_empty():   # latched and left alone: nothing to do until a hand takes it
			set_physics_process(false)
		return
	if holder == null and body.sleeping and _passing.is_empty():   # standing open, at rest: nothing to do until something wakes it
		set_physics_process(false)
		return
	var a := angle()
	if holder:
		var want := clampf(a + wrapf(_hand_angle(holder) - _offset - a, -PI, PI), low, high)
		body.sleeping = false
		body.angular_velocity = _axis * clampf((want - a) * FOLLOW, -TOP_SPEED, TOP_SPEED)
	elif shut_within > 0.0 and absf(a) < LATCHED:
		set_angle(0.0)
		shut.emit()
		return
	elif absf(a) < shut_within:
		body.sleeping = false
		body.angular_velocity = _axis * -signf(a) * CLOSING
	if not _open and absf(a) > maxf(shut_within, LATCHED):
		_open = true
		opened.emit()
