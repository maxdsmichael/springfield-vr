# A part that swings about a line: a door, a lid. It hangs on a real physics joint (decision I3), so
# a hand, an elbow or a thrown thing can all move it.
#
# A room spec switches one on by giving a part a "hinge" (docs/room-spec.md); cupboard doors get
# theirs from the build. House adds the Hinge; a behaviour only listens to `opened` and `shut`.
#
# How it feels: take it anywhere and swing it. It follows the hand like a door on a slightly stiff
# hinge and stays where you leave it. Let go nearly shut and it pulls itself closed and latches: a
# latched door stands still, and nothing but a hand opens it.
#
# Hands and a door (decision I7). The hand you see never bumps into a door as a physics body: a light
# door hit by a hand that jumped into it was flung open, then slammed back. Instead the door watches the
# three balls on each hand (Hands.add_pusher) and turns itself just far enough to keep them out of it,
# no faster than the hand moves. So an open hand still pushes a door, gently. A latched door is solid
# to hands like a wall. A hand that has just let go, or that jumped into the door, pushes nothing until
# it is back out on its own side. A hinge whose line runs out of its face (a picture on its nail) is
# still bumped by hands the old way: it can't be flung.
class_name Hinge
extends Holdable

signal opened     # it has left its shut position: it is past `shut_within`
signal shut       # it is back, and latched
signal unlatched  # it has just come free of its latch. The click belongs here: `opened` comes 6 degrees later
signal shutting   # `lead` seconds before `shut`, so that the blow in a recording falls together with the leaf

const FOLLOW := 20.0      # how eagerly a held door goes to the hand's angle, per second
const TOP_SPEED := 12.0   # radians a second: the fastest a hand can swing it
const STIFFNESS := 4.0    # the hinge's own friction: what makes it stay where you leave it
const MASS := 2.0         # kilograms: a thrown plate nudges it, a thrown chair swings it
const CLOSING := 1.5      # radians a second, while it pulls itself shut
const LATCHED := deg_to_rad(0.7)
const NEAR := 0.3         # metres: a hand this near a resting door wakes it (Player tells it, each step)
const JUMP := 0.1         # metres in one step: a ball that moves further than this jumped, it didn't push
const FORGET := 0.6       # metres: a ball this far from the face, or off its edges, is forgotten
const NUDGE := 0.3        # radians a second: the most a push may add to the hand's own speed, to catch up with it
const LEVER := 0.35       # metres: a push nearer the hinge than this counts as this far out, or a hand by the hinge would fling the door
const ON_LINE := 0.06     # metres: a hand holding it this near the hinge line holds it still: its angle there means little
const SETTLE := 10        # physics steps: a hand that has just let go pushes nothing for this long, while the hand you see goes back to yours

var low := 0.0                        # radians: as far as it goes the other way (usually 0, shut)
var high := deg_to_rad(110.0)         # radians: fully open
var shut_within := deg_to_rad(6.0)    # nearer than this to shut, it closes itself. 0: it never latches
var stay_open_within := 0.0          # a supported lid rests on its upper stop until taken again
var stays := false                    # it moves only in a hand, and stands still wherever it is let go: a tap's spout
var lead := 0.0                       # seconds: so long before the blow its recording begins
var hole := AABB()                    # a way right through the leaf, in its own frame: a car's window, as far as it is wound down
var body: RigidBody3D
var _rest: Transform3D                # the body when shut
var _pivot: Vector3                   # a point on the hinge line, in the world
var _axis: Vector3                    # along the line: a positive angle turns counter-clockwise about it
var _across: Vector3                  # any direction square to the axis, to measure angles from
var _offset := 0.0                    # the hand's angle minus the door's, when it was taken
var _open := false
var _free := false                    # `unlatched` has been said,
var _told := false                    # and `shutting`
var _box := AABB()                    # the leaf, in its own frame
var _thin := 0                        # which of the leaf's own axes goes through it, face to face
var _face := Vector3.ZERO             # out of the leaf's face, in the world, when shut
var _plane := 0.0                     # how far the leaf's middle is from the hinge line, along _face
var _in_face := true                  # the line runs along the leaf's face (a door, a lid), not out of it (a picture)
var _balls := {}                      # a hand's pusher ball -> what the door remembers of it (_ball, _push)
var _felt := -100                     # the physics step a hand was last near
var _held_side := 0.0                 # which face the holding hand took it from: +1 or -1, along _face
var _hand_was := 0.0                  # the holding hand's angle round the hinge, last step
var _hand_speed := 0.0                # and how fast it is going round, in radians a second
var closing_speed := 0.0              # radians a second: how fast it came into its frame as it latched
var _joint: HingeJoint3D
var _mount: RigidBody3D
var _mount_pose: Transform3D
var _on_rest: Transform3D             # _rest as the mount sees it,
var _on_pivot: Vector3                # _pivot,
var _on_ways: Basis                   # and _axis, _across and _face, as columns
var _pull: Node3D


# A small pull on a pair of meeting doors. A fingertip can be on the other
# door, or even beyond the glass, while the palm is on the right knob.
func set_pull(node: Node3D) -> void:
	_pull = node
	if _pull:
		priority = int(body.freeze)


func reach_from(points: Array) -> float:
	var nearest := super.reach_from(points)
	if not _pull:
		return nearest
	var palm := _pull.global_position.distance_to(points[0])
	if palm < within:
		return palm * 0.1
	# Keep the whole frame available. Break ties at the seam by the pull.
	return maxf(nearest, minf(palm * 0.1, 0.015))


func grip_at(hand: Transform3D) -> Transform3D:
	if _pull:
		var offset := _pull.global_position - hand * Hands.GRIP
		if offset.length() < 0.10:
			return hand.translated(offset)
	return hand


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
	_box = mesh.mesh.get_aabb()
	_thin = _box.size.min_axis_index()
	_face = _rest.basis[_thin].normalized()
	_in_face = absf(_face.dot(_axis)) < 0.5
	_face = (_face - _axis * _face.dot(_axis)).normalized() if _in_face else _face
	_plane = _face.dot(_rest * _box.get_center() - _pivot)

	body = RigidBody3D.new()
	body.name = "Hinged " + mesh.name
	if _in_face:
		body.collision_layer = Layers.HINGED
		body.collision_mask = Layers.ITEMS
	else:
		body.collision_layer = Layers.MOVING
		body.collision_mask = Layers.ITEMS | Layers.HANDS
	body.mass = MASS
	body.gravity_scale = 0.0          # the hinge holds it: a lid stays up where you leave it
	body.angular_damp = STIFFNESS
	body.linear_damp = STIFFNESS      # its middle swings round the hinge too: without this it coasts on and on
	body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	_latch(shut_within > 0.0)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = _box.size
	shape.position = _box.get_center()
	body.add_child(shape)
	if _in_face:
		_add_riders(mesh)
	solids.add_child(body)
	body.global_transform = _rest
	body.set_meta("holdable", self)
	body.contact_monitor = true       # what it swings into is struck: a chair in its way is knocked loose and pushed
	body.max_contacts_reported = 4
	body.body_entered.connect(func(other: Node):
		# Struck as fast as the door's face moves where it meets the thing: slowly by the hinge, fast at the
		# free edge. When mounted locked on a Carried prop (e.g. a swing-arm floor lamp swung in hand),
		# forward the mount's velocity at the contact point.
		var at: Vector3 = other.global_position if other is Node3D else _pivot
		var speed := body.angular_velocity.cross(at - _pivot).length()
		var hitter: Node3D = body
		if body.freeze and _mount != null:
			hitter = _mount
			speed = (_mount.linear_velocity + _mount.angular_velocity.cross(at - _mount.global_position)).length()
		Holdable.strike(other, hitter, at, speed))

	var follow := RemoteTransform3D.new()   # the part you see goes where the body goes
	follow.update_scale = false
	body.add_child(follow)
	follow.remote_path = follow.get_path_to(mesh)

	# The joint turns about its own z, and measures the world against the body, so its z points
	# against our axis for its limits to mean "low to high, opening".
	var joint := HingeJoint3D.new()
	_joint = joint
	solids.add_child(joint)
	joint.global_transform = Transform3D(Basis(_across, _across.cross(_axis), -_axis), _pivot)
	joint.node_a = joint.get_path_to(body)
	joint.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
	joint.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, low)
	joint.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, high)

	taken.connect(_on_taken)
	released.connect(_on_released)
	# A hand or a thrown thing that pushes it while it stands open wakes its body, and that wakes this too.
	body.sleeping_state_changed.connect(func():
		if not body.sleeping:
			set_physics_process(true))


# Give a hinge a moving base, such as a television cabinet. The physics joint retains its local anchor.
func mount_on(base: RigidBody3D) -> void:
	_mount = base
	_mount_pose = base.global_transform
	var to_base := _mount_pose.affine_inverse()
	_on_rest = to_base * _rest
	_on_pivot = to_base * _pivot
	_on_ways = to_base.basis * Basis(_axis, _across, _face)
	_joint.reparent(base)
	body.add_collision_exception_with(base)
	_connect_mount(not body.freeze)


func _connect_mount(active: bool) -> void:
	# A frozen leaf already follows the mounting pose. A joint to it would pin the cabinet to the world.
	_joint.node_a = _joint.get_path_to(body) if active else NodePath()
	_joint.node_b = _joint.get_path_to(_mount) if active else NodePath()
	if active:
		# The joint counts from the pose it is joined in, not from shut, and with a second body the other
		# way round: joined shut with the limits of the world's joint, a lid could not open at all.
		var a := angle()
		_joint.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, a - high)
		_joint.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, a - low)


# The mount has moved: the hinge line and the shut pose come along, and a leaf that is latched, or held
# up at its stop. They are worked out from the mount each time, never added up, and compared exactly: a
# hundred streets away "nearly equal" is more than two millimetres.
func sync_mount() -> void:
	if _mount == null or _mount_pose == _mount.global_transform:
		return
	var a := angle()
	_mount_pose = _mount.global_transform
	_rest = _mount_pose * _on_rest
	_pivot = _mount_pose * _on_pivot
	var ways := _mount_pose.basis * _on_ways
	_axis = ways.x
	_across = ways.y
	_face = ways.z
	if body.freeze:
		body.global_transform = _open_by(0.0 if shut_within > 0.0 and absf(a) < LATCHED else a)
	_balls.clear()


# What rides on the leaf and stands out of it (a door's knobs and lock, a cupboard's handle, a dryer's
# window) is part of its body, so it moves with the door and is solid when the door is. What lies flat
# on its face (a mirror, a picture's mat) is already inside the leaf's box.
func _add_riders(mesh: MeshInstance3D) -> void:
	var to_leaf := mesh.global_transform.affine_inverse()
	for piece: MeshInstance3D in mesh.find_children("*", "MeshInstance3D", true, false):
		if piece.mesh == null or piece.mesh.get_surface_count() == 0 or piece.material_override is ShaderMaterial:   # not its outlines
			continue
		var at := to_leaf * piece.global_transform
		if _box.grow(0.01).encloses(at * piece.mesh.get_aabb()):
			continue
		var shape := CollisionShape3D.new()
		shape.shape = piece.mesh.create_convex_shape()
		shape.transform = at
		shape.set_meta("prop", piece)
		body.add_child(shape)


# A part that is a bent wire (a TV's antenna) is mostly air inside its box, so one box round it is an
# invisible wall that hands bump into. Instead its shape is cut into short lengths along the wire, from
# the hinge out to its tip, each wrapped tight round its piece of wire: hands and thrown things meet the
# wire you see. Called once, as the room loads.
func as_wire(step := 0.04) -> void:
	var faces := (part as MeshInstance3D).mesh.get_faces()
	var root := _rest.affine_inverse() * _pivot   # where the wire starts, in the part's own frame (the body's)
	var tip := root
	for p in faces:
		if p.distance_squared_to(root) > tip.distance_squared_to(root):
			tip = p
	var along := tip - root
	var count := maxi(1, ceili(along.length() / step))
	var pieces: Array[PackedVector3Array] = []
	pieces.resize(count)
	for i in range(0, faces.size(), 3):   # a triangle goes whole into the length its middle is in, so the lengths meet
		var middle := (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
		var k := clampi(int((middle - root).dot(along) / along.length_squared() * count), 0, count - 1)
		pieces[k].append_array([faces[i], faces[i + 1], faces[i + 2]])
	for child in body.get_children():
		if child is CollisionShape3D:
			child.free()
	for piece in pieces:
		if piece.size() < 4:
			continue
		var hull := ConvexPolygonShape3D.new()
		hull.points = piece
		var shape := CollisionShape3D.new()
		shape.shape = hull
		body.add_child(shape)


# How far it is open, in radians.
func angle() -> float:
	var now := body.global_basis * _rest.basis.inverse() * _across
	return atan2(_axis.dot(_across.cross(now)), _across.dot(now))


# Where the body is when it stands open by `radians`.
func _open_by(radians: float) -> Transform3D:
	return Transform3D(Basis(_axis, radians), _pivot) * Transform3D(Basis.IDENTITY, -_pivot) * _rest


# Swing it shut at `rate` radians a second, whatever holds it open: a car's lids, before it drives off.
# Call it each physics step until it says true: shut and latched. A lid on its support is frozen too, so
# frozen alone does not mean shut. One with `stays` must not have it on meanwhile.
func swing_shut(rate: float) -> bool:
	var a := angle()
	if body.freeze and absf(a) < LATCHED:
		return true
	_latch(false)
	body.sleeping = false
	set_physics_process(true)
	_swing_at(-signf(a) * rate)
	return false


# Put it at an angle at once (tidying up, test hooks).
func set_angle(radians: float) -> void:
	body.global_transform = _open_by(radians)
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	_latch(stays or (shut_within > 0.0 and absf(radians) < LATCHED))
	_open = absf(radians) > LATCHED
	_free = _open
	_told = false
	_balls.clear()
	if not body.freeze:
		body.sleeping = false
		set_physics_process(true)


# How long it still takes to come home as fast as it goes there now. Ask when it says `shutting`.
func until_shut() -> float:
	return absf(angle()) / maxf(closing_speed, CLOSING)


func tidy() -> void:
	if holder == null and not _open and absf(angle()) < 0.0005 and _balls.is_empty():
		return
	set_angle(0.0)


# Latched (frozen), it stands still and stops hands like a wall: it joins the shapes hands feel.
# Unlatched, hands don't bump into it: it turns out of their way itself (_push).
func _latch(on: bool) -> void:
	if _mount != null and on != body.freeze:
		_connect_mount(not on)
	body.freeze = on
	if _pull:
		priority = int(on)   # the shut glass wins over the dishes just behind it
	if _in_face:
		body.collision_layer = (body.collision_layer | Layers.HAND_WORLD) if on else (body.collision_layer & ~Layers.HAND_WORLD)


# A hand is within NEAR of it this step (Player asks, for each hand). A door at rest wakes to watch it.
func feel() -> void:
	_felt = Engine.get_physics_frames()
	if _in_face and not body.freeze and not is_physics_processing():
		set_physics_process(true)


func _hand_angle(c: XRController3D) -> float:
	return _turn_of(c.global_position)


# How far a point is from the hinge line.
func _from_line(p: Vector3) -> float:
	var v := p - _pivot
	return (v - _axis * v.dot(_axis)).length()


# The angle of a point round the hinge line.
func _turn_of(p: Vector3) -> float:
	var out := p - _pivot
	return atan2(_axis.dot(_across.cross(out)), _across.dot(out))


# How far a point in the world is from the leaf's middle, out of its face (+ on the _face side), were
# the leaf open by `radians`.
func _out_of_face(p: Vector3, radians: float) -> float:
	return (Basis(_axis, radians) * _face).dot(p - _pivot) - _plane


# The angle, nearest `near`, at which a point would be `gap` out of the leaf's face (minus: the other
# face). NAN if there is none: the point is too near the hinge line.
func _angle_for(p: Vector3, gap: float, near: float) -> float:
	var v := p - _pivot
	var along := _face.dot(v)
	var square := _axis.cross(_face).dot(v)
	var reach := Vector2(along, square).length()
	if reach < 0.001 or absf(gap + _plane) >= reach:
		return NAN
	var middle := atan2(square, along)
	var spread := acos((gap + _plane) / reach)
	var a := middle + spread
	var b := middle - spread
	a = near + wrapf(a - near, -PI, PI)
	b = near + wrapf(b - near, -PI, PI)
	return a if absf(a - near) < absf(b - near) else b


# Whether a point lies over the leaf, seen square to its face, within `grow` of its edges.
func _over_leaf(p: Vector3, grow: float) -> bool:
	return _past_edge(p) <= grow


# How far a point lies beyond the leaf's edges, seen square to its face: 0 when it is over the leaf. The rim of its hole is an
# edge, too.
func _past_edge(p: Vector3) -> float:
	var local := body.global_transform.affine_inverse() * p
	var past := Vector3.ZERO
	var from_rim := INF
	for i in 3:
		if i != _thin:
			past[i] = maxf(maxf(_box.position[i] - local[i], local[i] - _box.end[i]), 0.0)
			from_rim = minf(from_rim, minf(local[i] - hole.position[i], hole.end[i] - local[i]))
	return maxf(past.length(), from_rim)


# The balls on the hands you see, other than the holding hand's.
func _on_taken(c: XRController3D) -> void:
	_latch(false)
	closing_speed = 0.0
	set_physics_process(true)
	_offset = _hand_angle(c) - angle()
	_hand_was = _hand_angle(c)
	_hand_speed = 0.0
	_held_side = signf(_out_of_face(c.global_position, angle()))
	if _held_side == 0.0:
		_held_side = 1.0
	let_pass(c, body)


# The hand that let go pushes nothing until it is back out on the side it held the door from. It may
# be inside the door, or right through it (pushed past its stop): drawing it back mustn't drag the door.
func _on_released(c: XRController3D) -> void:
	# An extended lift support takes the weight at the top. A hand
	# returning for the lip mustn't push it away before it can grip.
	if stay_open_within > 0 and angle() >= high - stay_open_within and _hand_speed > -0.4:
		set_angle(high)
		_latch(true)
	# Let go, it swings on no faster than the hand was going: a held door lags its hand a little, and
	# a hand that stopped and let go leaves the door where it is.
	if not body.freeze:
		var w := body.angular_velocity.dot(_axis)
		_swing_at(clampf(w, minf(_hand_speed, 0.0), maxf(_hand_speed, 0.0)))
	var seen := Hands.collision_hand(c)
	if seen == null or not _in_face:
		return
	for ball: Node3D in get_tree().get_nodes_in_group(Hands.PUSHERS):
		if ball.get_parent() == seen:
			_balls[ball] = _ball(ball, _held_side, true, SETTLE)
	set_physics_process(true)


# What a door remembers about one ball: which side of it the ball is on (0: not known), whether it is
# through (pushes nothing), how many steps it must still wait before it may push, where it was, and
# how fast it was going round the hinge.
func _ball(ball: Node3D, side: float, through: bool, wait: int) -> Dictionary:
	return {"side": side, "through": through, "wait": wait, "was": ball.global_position, "turn": _turn_of(_real(ball)), "speed": 0.0}


# Where a ball would be on your real hand: the hand you see may lag, or catch up after letting go, and
# that is not you pushing.
func _real(ball: Node3D) -> Vector3:
	var seen := ball.get_parent() as Node3D
	var c := seen.get_parent() as Node3D
	return c.global_transform * (seen.global_transform.affine_inverse() * ball.global_position)


# Swing it at `w` radians a second about its line. Its middle goes round the line with it, so nothing
# is left over to carry it on once its own friction has stopped the turning.
func _swing_at(w: float) -> void:
	body.angular_velocity = _axis * w
	body.linear_velocity = (_axis * w).cross(body.global_transform * _box.get_center() - _pivot)


# Where a held door would go, `want`, given where it is, `a`. A kind of hinge stops it short of
# something (a Door stops at the body of the person pulling it).
func _held_limit(want: float, _a: float) -> float:
	return want


func _physics_process(dt: float) -> void:
	if body == null:
		return
	clear_passed(body)
	if stays and holder == null:
		_latch(true)
	if body.freeze:
		if holder == null and _passing.is_empty():   # latched and left alone: nothing to do until a hand takes it
			_rest_now()
		return
	var felt := Engine.get_physics_frames() - _felt <= 2
	if holder == null and body.sleeping and _passing.is_empty() and not felt:   # standing open, at rest: nothing to do until something wakes it
		_rest_now()
		return
	var a := angle()
	if not _free and absf(a) > LATCHED:
		_free = true
		unlatched.emit()
	_told = _told and holder == null and absf(a) < shut_within
	if holder:
		var want := clampf(a + wrapf(_hand_angle(holder) - _offset - a, -PI, PI), low, high)
		if _from_line(holder.global_position) < ON_LINE:
			want = a
		want = _held_limit(want, a)
		body.sleeping = false
		var swing := clampf((want - a) * FOLLOW, -TOP_SPEED, TOP_SPEED)
		_swing_at(swing)
		var turn := _hand_angle(holder)
		_hand_speed = lerpf(_hand_speed, wrapf(turn - _hand_was, -PI, PI) / dt * minf(1.0, _from_line(holder.global_position) / LEVER), 0.5)
		_hand_was = turn
		if absf(a) < shut_within and -signf(a) * _hand_speed > 0.0:
			closing_speed = maxf(closing_speed, absf(_hand_speed))
		Haptics.rub(holder, absf(_hand_speed), 3.2, 0.08, 85.0)
	elif shut_within > 0.0 and absf(a) < LATCHED:
		closing_speed = maxf(closing_speed, absf(body.angular_velocity.dot(_axis)))
		_let_hands_out()
		if not _told:
			shutting.emit()
		set_angle(0.0)
		shut.emit()
		return
	elif absf(a) < shut_within:
		body.sleeping = false
		var toward := -signf(a)
		var speed := maxf(CLOSING, toward * body.angular_velocity.dot(_axis))   # a slammed door keeps its speed into the frame
		closing_speed = maxf(closing_speed, speed)
		_swing_at(toward * speed)
		if not _told and absf(a) <= speed * lead:
			_told = true
			shutting.emit()
	if _in_face and (felt or not _balls.is_empty()):
		_push(a, dt)
	if not _open and absf(a) > maxf(shut_within, LATCHED):
		_open = true
		opened.emit()


func _rest_now() -> void:
	set_physics_process(false)
	_balls.clear()


# Free hands push it. Each ball of each hand you see is remembered with the side of the leaf it is on.
# A ball that comes into the leaf from its side turns the door just far enough to keep it out, at the
# speed the ball goes round the hinge plus enough to catch up. A ball that arrives inside without
# coming in from a side (it jumped, its hand let go there, or the door is at its stop and can't give
# way) is "through": it pushes nothing until it is back out on its own side, or has left the door.
func _push(a: float, dt: float) -> void:
	var half := _box.size[_thin] * 0.5
	var best := NAN       # the angular speed the most pressing ball asks for
	var holding: Node = Hands.collision_hand(holder) if holder else null   # the hand that holds it pushes nothing
	for ball: Node3D in get_tree().get_nodes_in_group(Hands.PUSHERS):
		if ball.get_parent() == holding:
			continue
		var p := ball.global_position
		var was: Dictionary = _balls.get(ball, _ball(ball, 0.0, false, 0))
		var jumped: bool = p.distance_to(was.was) > JUMP
		var real := _real(ball)
		var turn := _turn_of(real)
		was.speed = lerpf(was.speed, wrapf(turn - was.turn, -PI, PI) / dt * minf(1.0, _from_line(real) / LEVER), 0.5)   # how fast your hand goes round the hinge there
		var speed: float = was.speed
		was.was = p
		was.turn = turn
		was.wait = maxi(was.wait - 1, 0)
		_balls[ball] = was
		var out := _out_of_face(p, a)
		var past := _past_edge(p)
		if absf(out) > FORGET or past > Hands.PUSH:   # away from it: forget it
			was.side = 0.0
			was.through = false
			continue
		var gap := half + sqrt(Hands.PUSH * Hands.PUSH - past * past)   # beyond an edge, a ball only reaches round its corner
		if absf(out) >= gap:   # clear of the leaf, on one side
			if was.wait > 0 or (was.through and was.side != 0.0 and signf(out) != was.side):   # still settling, or gone right through: still through
				continue
			was.side = signf(out)
			was.through = false
			continue
		if jumped or was.side == 0.0:
			was.through = true
		if was.through or holder:   # a held door goes where its hand takes it
			continue
		var need := _angle_for(p, was.side * gap, a)
		if is_nan(need):
			continue
		need = clampf(need, low, high)
		if absf(need - a) < 0.0005:   # at its stop: it can't give way
			was.through = true
			continue
		var asks := speed + clampf((need - a) * FOLLOW, -NUDGE, NUDGE)
		if signf(asks) != signf(need - a):   # the ball is going the other way already: only catch up
			asks = clampf((need - a) * FOLLOW, -NUDGE, NUDGE)
		if is_nan(best) or absf(asks) > absf(best):
			best = asks
	if is_nan(best):
		return
	var now := body.angular_velocity.dot(_axis)
	if signf(best) == signf(now) and absf(now) >= absf(best):   # already moving away from the hand faster
		return
	body.sleeping = false
	_swing_at(clampf(best, -TOP_SPEED, TOP_SPEED))


# Latching: a hand still inside the door would be stuck in it once it is solid, so it passes through
# until it is clear (Holdable.clear_passed).
func _let_hands_out() -> void:
	var seen_hands := {}
	for ball: Node3D in get_tree().get_nodes_in_group(Hands.PUSHERS):
		seen_hands[ball.get_parent()] = true
	for seen: Node in seen_hands:
		if seen is XRToolsCollisionHand and box_reach(seen.global_position) < 0.15:
			let_pass(seen.get_parent() as XRController3D, body)
