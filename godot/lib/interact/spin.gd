# A part that turns freely about one line: a baby's mobile, a toilet-paper roll, a washer's drum, a
# globe, a skateboard wheel, a ceiling fan. It rides on a real physics joint (decision I3) with no
# limits, so a hand, an elbow or a thrown thing can all set it going.
#
# A room spec switches one on by giving a moving part a "spin" (docs/room-spec.md). House adds the
# Spin; a behaviour listens to `spun` and `stopped`, and reads angle() and speed(). Parts that ride on
# it ("on" in the spec: the things hanging from a mobile's arms) turn with it and are part of it.
#
# How it feels: take it anywhere and move the hand round its line: it turns with the hand. Let go while
# turning and it spins on at the speed the hand gave it, slowing by its drag until it stops. A hand or
# a thrown thing brushing it gives it a push. Stopped, it sleeps and does no work at all until
# something touches it again.
class_name Spin
extends Holdable

signal spun(speed: float)   # it was set spinning: let go turning, or pushed while still. Radians a second, + counter-clockwise about its axis
signal stopped              # it has come to rest

const FOLLOW := 20.0      # how eagerly a held part goes to the hand's angle, per second
const TOP_SPEED := 30.0   # radians a second (about five turns a second): the fastest a hand spins it
const MASS := 1.0         # kilograms: a thrown block pushes it round
const FRICTION := 0.4     # radians a second, lost every second on top of the drag, so it comes to a real stop
const STILL := 0.25       # radians a second: slower than this it is at rest
const NEAR_AXIS := 0.03   # metres: a hand nearer its line than this can't say which way it is turning it
const CLICKS := 12        # ratchet clicks in a turn
const CLICK_GAP := 0.025  # seconds: the clicks run together into a buzz no faster than this

var drag := 0.5           # how quickly it slows: the share of its speed it loses each second, roughly
var click := ""           # a sound to play at each ratchet click as it turns, or "" for none
var body: RigidBody3D
var _rest: Transform3D    # the body as the room was built
var _pivot: Vector3       # a point on its line, in the world
var _axis: Vector3        # its line: a positive angle turns counter-clockwise about it
var _across: Vector3      # any direction square to the axis, to measure angles from
var _box := AABB()        # its size, in its own frame
var _angle := 0.0         # radians it has turned since the room was built, counting whole turns
var _last := 0.0          # the body's angle last step, from -PI to PI
var _offset := 0.0        # the hand's angle minus the part's, when it was taken
var _hand_was := 0.0      # the hand's angle last step
var _fling := 0.0         # how fast the hand has been turning it lately, radians a second
var _spinning := false
var _still := 0           # steps it has been at rest
var _click_at := 0        # which click it last passed
var _clicked := 0.0       # when it last clicked, in seconds


# `axis` is the line it turns about and `pivot` a point on it, both in the part's own frame. `solids`
# is a node that never moves, which the physics body is put under.
func build(axis: Vector3, pivot: Vector3, solids: Node3D) -> void:
	var mesh := part as MeshInstance3D
	_rest = mesh.global_transform
	_pivot = _rest * pivot
	_axis = (_rest.basis * axis).normalized()
	_across = _axis.cross(Vector3.UP if absf(_axis.y) < 0.9 else Vector3.RIGHT).normalized()
	_box = mesh.mesh.get_aabb()

	body = RigidBody3D.new()
	body.name = "Spinning " + mesh.name
	body.collision_layer = Layers.MOVING
	body.collision_mask = Layers.ITEMS | Layers.HANDS
	body.mass = MASS
	body.gravity_scale = 0.0          # its axle holds it up, and a lopsided one doesn't swing round to hang
	body.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	body.angular_damp = drag
	body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = pivot       # a push turns it about its axle, and pulls on nothing else
	var shape := CollisionShape3D.new()
	shape.shape = mesh.mesh.create_convex_shape()
	body.add_child(shape)
	for rider: Node in mesh.get_children():   # parts riding on it ("on" in the spec) are part of it: hands take it and push it by them too
		# Not its outlines, on the PC: they lie on the part itself, and working out a shape for each took more than a second of the start.
		if rider is MeshInstance3D and not (Settings.pc_detail and rider.material_override is ShaderMaterial):
			var more := CollisionShape3D.new()
			more.shape = (rider as MeshInstance3D).mesh.create_convex_shape(true, true)
			more.set_meta("prop", rider)
			more.transform = (rider as MeshInstance3D).transform
			body.add_child(more)
			_box = _box.merge((rider as MeshInstance3D).transform * (rider as MeshInstance3D).mesh.get_aabb())
	solids.add_child(body)
	body.global_transform = _rest
	body.set_meta("holdable", self)   # a thrown thing that strikes it tells it so

	var follow := RemoteTransform3D.new()   # the part you see goes where the body goes
	follow.update_scale = false
	body.add_child(follow)
	follow.remote_path = follow.get_path_to(mesh)

	# The joint turns about its own z, with no limits.
	var joint := HingeJoint3D.new()
	solids.add_child(joint)
	joint.global_transform = Transform3D(Basis(_across, _axis.cross(_across), _axis), _pivot)
	joint.node_a = joint.get_path_to(body)

	taken.connect(_on_taken)
	released.connect(_on_released)
	hit.connect(func(_by: Node3D, _at: Vector3, _speed: float): set_physics_process(true))
	# Anything that pushes it wakes its body, and that wakes this too. Asleep, it costs nothing.
	body.sleeping_state_changed.connect(func():
		if not body.sleeping:
			set_physics_process(true))
	body.sleeping = true
	set_physics_process(false)


# How far it has turned since the room was built, in radians, counting whole turns: a paper roll
# that has unrolled three turns says 3 * TAU. Counter-clockwise about its axis is positive.
func angle() -> float:
	return _angle


# How fast it is turning now, in radians a second. Counter-clockwise about its axis is positive.
func speed() -> float:
	return body.angular_velocity.dot(_axis)


# Set it spinning at this speed without a hand, as if pushed (a behaviour's motor, test hooks).
func spin_at(radians_a_second: float) -> void:
	body.sleeping = false
	body.angular_velocity = _axis * radians_a_second
	set_physics_process(true)
	if absf(radians_a_second) > STILL:
		_spinning = true
		spun.emit(radians_a_second)


# "Tidy the room": back as it was built, still.
func tidy() -> void:
	if holder == null and not _spinning and body.sleeping and absf(_angle) < 0.0005 and body.global_transform.is_equal_approx(_rest):
		return
	body.global_transform = _rest
	body.angular_velocity = Vector3.ZERO
	body.linear_velocity = Vector3.ZERO
	_angle = 0.0
	_last = 0.0
	_click_at = 0
	_rest_now()


func reach(point: Vector3) -> float:
	var local := body.global_transform.affine_inverse() * point
	return local.distance_to(local.clamp(_box.position, _box.end))


func _reach_frame() -> Node3D:   # what reach() measures to, for the Grabber's quick first test (Holdable.far_from)
	return body


func _reach_box() -> AABB:
	return _box


# The angle of a point round the line, from -PI to PI.
func _round(point: Vector3) -> float:
	var out := point - _pivot
	return atan2(_axis.dot(_across.cross(out)), _across.dot(out))


func _off_axis(point: Vector3) -> float:
	var out := point - _pivot
	return (out - _axis * out.dot(_axis)).length()


func _body_angle() -> float:
	var now := body.global_basis * _rest.basis.inverse() * _across
	return atan2(_axis.dot(_across.cross(now)), _across.dot(now))


func _on_taken(c: XRController3D) -> void:
	body.sleeping = false
	set_physics_process(true)
	_hand_was = _round(c.global_position)
	_offset = _hand_was - _angle
	_fling = 0.0
	let_pass(c, body)


# Let go while turning, it spins on at the speed the hand was turning it.
func _on_released(_c: XRController3D) -> void:
	body.angular_velocity = _axis * clampf(_fling, -TOP_SPEED, TOP_SPEED)
	if absf(_fling) > STILL:
		_spinning = true
		_still = 0
		spun.emit(_fling)


func _physics_process(dt: float) -> void:
	if body == null:
		return
	clear_passed(body)
	var now := _body_angle()
	_angle += wrapf(now - _last, -PI, PI)
	_last = now
	var w := speed()
	if holder:
		var at := holder.global_position
		if _off_axis(at) > NEAR_AXIS:   # a hand on its line can't turn it: it holds it where it is
			var hand := _round(at)
			_fling = lerpf(_fling, wrapf(hand - _hand_was, -PI, PI) / dt, 0.3)
			_hand_was = hand
			w = clampf(wrapf(hand - _offset - _angle, -PI, PI) * FOLLOW, -TOP_SPEED, TOP_SPEED)
		else:
			_offset = _round(at) - _angle
			_fling = 0.0
			w = 0.0
		body.angular_velocity = _axis * w
	elif absf(w) > 0.0:   # its drag slows it (the body's damping), and a little friction stops it for good
		w = move_toward(w, 0.0, FRICTION * dt)
		body.angular_velocity = _axis * w
	if not _spinning and absf(w) > STILL:
		_spinning = true
		spun.emit(w)
	_ratchet()
	if holder == null and absf(w) < STILL:
		_still += 1
		if _still >= 3 and _passing.is_empty():   # a few steps, so a push that has woken it has time to land
			_rest_now()
	else:
		_still = 0


# It comes to rest and sleeps: nothing happens each frame until something wakes it.
func _rest_now() -> void:
	body.angular_velocity = Vector3.ZERO
	body.sleeping = true
	set_physics_process(false)
	_still = 0
	if _spinning:
		_spinning = false
		stopped.emit()


# A ratchet's click each time it passes one of its teeth: slow, a tick-tick; fast, a buzz.
func _ratchet() -> void:
	if click == "":
		return
	var at := floori(_angle / (TAU / CLICKS))
	if at == _click_at:
		return
	_click_at = at
	var clock := Time.get_ticks_msec() / 1000.0
	if clock - _clicked >= CLICK_GAP:
		_clicked = clock
		Sounds.play(click, body.global_transform * _box.get_center(), -4.0)
