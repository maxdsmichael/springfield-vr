# The brass door knocker ring hanging on the front door's eagle crest: a local-space Holdable parented
# to the swinging Door leaf so it rides seamlessly as the door opens or shuts.
#
# Grab the brass ring, lift it outward (up to ~80 degrees), and let go: gravity swings it down onto the
# brass strike anvil with a crisp metallic-on-wood door knock, a realistic rebound bounce, and a haptic rap.
class_name DoorKnocker
extends Holdable

const GRAVITY_ACCEL := 46.0   # rad/s^2 downward pull on the short ~10 cm heavy brass ring
const BOUNCE := 0.24          # subtle brass rebound on a hard drop
const MIN_STRIKE_VEL := 1.4   # rad/s: minimum angular speed at 0 deg to sound a knock

var axis := Vector3.LEFT
var high := deg_to_rad(80.0)
var angle := 0.0
var door: Door
var knocks := 0

var _rest: Basis
var _vel := 0.0
var _grab_vec := Vector3.DOWN
var _grab_angle := 0.0
var _last_hand: XRController3D
var _tick_step := 0


func _ready() -> void:
	priority = 1   # takes precedence over the door leaf when a hand grabs right on the knocker ring
	within = 0.095
	_rest = part.transform.basis
	set_physics_process(false)
	taken.connect(func(c: XRController3D):
		_last_hand = c
		_vel = 0.0
		_grab_angle = angle
		_grab_vec = _hand_dir(c)
		_tick_step = int(rad_to_deg(angle) / 18.0)
		set_physics_process(true))
	released.connect(func(c: XRController3D):
		_last_hand = c
		set_physics_process(true))


func reach(point: Vector3) -> float:
	if part is MeshInstance3D and (part as MeshInstance3D).mesh != null:
		var world_center := part.global_transform * (part as MeshInstance3D).mesh.get_aabb().get_center()
		return point.distance_to(world_center)
	return point.distance_to(part.global_position)


func _reach_box() -> AABB:
	return AABB()


func _world_axis() -> Vector3:
	var parent_3d := part.get_parent() as Node3D
	return ((parent_3d.global_basis if parent_3d else Basis.IDENTITY) * (_rest * axis)).normalized()


func _hand_dir(c: XRController3D) -> Vector3:
	var ax := _world_axis()
	var grip := c.global_transform * Hands.GRIP - part.global_position
	var flat := grip - ax * grip.dot(ax)
	return flat.normalized() if flat.length_squared() > 0.00005 else Vector3.DOWN


func lift_to(radians: float) -> void:
	angle = clampf(radians, 0.0, high)
	_vel = 0.0
	_show()
	if angle > 0.001:
		set_physics_process(true)


func _show() -> void:
	part.transform.basis = _rest * Basis(axis, angle)


func _physics_process(dt: float) -> void:
	if holder != null:
		var cur := _hand_dir(holder)
		var ax := _world_axis()
		var sin_d := _grab_vec.cross(cur).dot(ax)
		var cos_d := _grab_vec.dot(cur)
		var delta := atan2(sin_d, cos_d)
		# Also let simply raising the hand vertically lift the ring comfortably even if grip is close to pivot:
		var lift_y := (holder.global_transform * Hands.GRIP - part.global_position).y
		var y_angle := clampf((lift_y + 0.065) / 0.11, 0.0, 1.0) * high
		var target := clampf(maxf(_grab_angle + delta * 1.15, y_angle), 0.0, high)
		_vel = (target - angle) / maxf(dt, 0.001)
		angle = target
		_show()
		var step := int(rad_to_deg(angle) / 18.0)
		if step != _tick_step:
			_tick_step = step
			Haptics.tick(holder, 0.14, 175.0)
		if angle <= 0.004 and _vel < -MIN_STRIKE_VEL:
			_strike(absf(_vel))
			_vel = 0.0
		return

	# Free fall under gravity back onto the brass strike stud:
	_vel -= GRAVITY_ACCEL * maxf(0.28, sin(angle + 0.24)) * dt
	angle += _vel * dt
	if angle <= 0.0:
		angle = 0.0
		var impact := absf(_vel)
		if impact >= MIN_STRIKE_VEL:
			_strike(impact)
			if impact > 5.5:
				_vel = impact * BOUNCE
				_show()
				return
		_vel = 0.0
		_show()
		set_physics_process(false)
		return
	_show()


func _strike(angular_speed: float) -> void:
	knocks += 1
	var lin_speed := clampf(angular_speed * 0.28, Door.KNOCK_SPEED + 0.15, Door.KNOCK_HARD)
	if door != null:
		door._knock(part.global_position, lin_speed, _last_hand, "metal")
	else:
		Sounds.play("impact_wood_hard", part.global_position, -4.0, 1.02)
		Haptics.tick(_last_hand, 0.65, 155.0)


func tidy() -> void:
	angle = 0.0
	_vel = 0.0
	_show()
	set_physics_process(false)
