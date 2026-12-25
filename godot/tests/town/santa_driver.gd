extends RefCounted
## A keyboard driver for the Christmas long play. Follow a point ahead of
## the rear axle and slow down before corners. Only the car moves its body.

# Street coordinates in metres. Approach each final parking spot parallel
# to the kerb so the driver can walk straight round to the boot.
const LEGS := {
	"kwik":[Vector2(24,18.35),Vector2(83,18.35),Vector2(95,15.15),Vector2(104,15.15)],
	"plant":[Vector2(122,18.35),Vector2(137.4,18.35),Vector2(137.4,-152.6),Vector2(176.3,-152.6)],
	"moes":[Vector2(216.6,-152.6),Vector2(216.6,93.5),Vector2(6.1,93.5)],
	"school":[Vector2(-164.6,93.5),Vector2(-164.6,18.4),Vector2(-149,18.4),Vector2(-136,15.2),Vector2(-123.7,15.2)],
	"row-03":[Vector2(-72.2,15.2)]
}
var _car: Node3D
var _down := {}
var distance := 0.
var glance := 0.
var _target := ""
var _origin := Vector2.ZERO
var _step := 0
var _braking := false
var _last := Vector2.ZERO
var _stuck := 0
var _starting := 0
var _indicated := -1


func _init(car: Node3D) -> void:
	_car = car


func press(code: Key, down: bool) -> void:
	# Focus changes can clear the simulated keys between physics ticks.
	if _down.get(code, false) == down and Input.is_physical_key_pressed(code) == down:
		return
	_down[code] = down
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func release() -> void:
	for code: int in _down:
		press(code,false)


func _axle() -> Vector2:
	var p := _car.to_global(Vector3(0, 0, _car.wheel_at.y))
	return Vector2(p.x,p.z)


func start(id: String) -> void:
	_target = id
	_indicated = -1
	_step = 0
	_braking = false
	_last = _axle()
	_origin = _last
	_stuck = 0
	# W closes the doors, turns the key and selects Drive before moving.
	_starting = 2 * Engine.physics_ticks_per_second


# Aim at a point on the lane ahead of the rear axle. The family car limits
# the turn at speed and gives the wheel a softer response near the middle.
func _steering(offset: Vector2) -> float:
	var right := Vector2(_car.global_basis.x.x, _car.global_basis.x.z).normalized()
	var bend := 2. * offset.dot(right) / maxf(6., offset.length_squared())
	var pace := maxf(_car.speed, .1)
	var lock := minf(tan(_car.LOCK) / (2. * _car.wheel_at.y), minf(_car.side / (pace * pace), _car.turn / pace))
	var share := clampf(bend / lock, -1., 1.)
	# Invert the chassis steering curve with three Newton steps.
	var steer := share
	for i in 3:
		steer -= (_car._share(steer) - share) / (1. - _car.calm + 3. * _car.calm * steer * steer)
	return steer


# Brake force ramps up over soft seconds. Coasting or braking already
# shortens that ramp. Use the actual brake strength, which drops on snow.
func _stopping_distance() -> float:
	var pace: float = _car.speed
	var brake: float = _car.brake
	var ramp := clampf(1. + minf(0., _car._push) / brake, 0., 1.)
	return pace * pace / (2. * brake) + .5 * pace * (_car.soft * ramp * ramp - 1. / Engine.physics_ticks_per_second)


# Called at each physics tick. Never skip a blocked leg or reposition the car.
func tick() -> bool:
	var rear := _axle()
	var step := rear.distance_to(_last)
	distance += step
	_last = rear
	var path: Array = LEGS[_target]
	var turn: Vector2 = path[_step]
	var remaining := rear.distance_to(turn)
	var last := _step == path.size()-1
	var speed: float = _car.speed
	var line := _origin.direction_to(turn)
	var aim := turn - line * maxf(0., (turn - rear).dot(line) - 6.5)
	# Ease off as the next intersection comes into sight. A little variation
	# on long straights keeps the pedal from being pinned for the whole drive.
	var limit := 7.34 + .40 * sin(.104 * distance) + .19 * sin(.217 * distance)
	if remaining > 16. and not last:
		aim += line.orthogonal() * (.092 * sin(.126 * distance))
	# Look one waypoint ahead so the short pull-in at the kerb starts slowly.
	var to_stop := remaining
	if not last:
		to_stop += turn.distance_to(path[_step+1])
	limit = minf(limit, sqrt(9. + 2. * _car.coast * to_stop))
	if last:
		var ahead := (turn - rear).dot(line)
		aim = turn + line * (4.5 - ahead)
		if ahead <= _stopping_distance():
			_braking = true
		if _braking and speed == 0. and remaining < .5:
			release()
			return true
	else:
		var direction := turn.direction_to(path[_step+1])
		var straight := line.dot(direction) > .78
		# A left crosses both lanes. For a tight right, move towards the
		# centre of the road first so the back tyre clears the kerb.
		var right := line.cross(direction) > .7
		var look := 7.2 if straight else (6.2 if right else 14.)
		if not straight:
			if remaining < 23. and _indicated != _step:
				var key := KEY_PERIOD if right else KEY_COMMA
				press(key, true)
				press(key, false)
				_indicated = _step
				print("PLAY signal ", "right" if right else "left", " ", _target)
			var corner := minf(3.18, _car._fits(1.) - .65)
			limit = minf(limit, sqrt(corner * corner + 2. * _car.coast * maxf(0., remaining - look)))
		if remaining < look:
			aim = turn + direction * (look - remaining)
		if right:
			aim -= direction * (.9 * clampf((18. - remaining) / 8., 0., 1.))
		if remaining < 2.1 or (remaining < 5.8 and (rear - turn).dot(direction) > 2.1):
			_origin = turn
			_step += 1
			print("PLAY corner ",_target," ",_step," ",rear)
	var steer := _steering(aim - rear)
	if absf(steer) < .059 or last and remaining < 1.:
		steer = 0.
	var error: float = steer - _car._steer
	press(KEY_A, steer < 0. and error < -.019)
	press(KEY_D, steer > 0. and error > .019)
	# Lift before braking, and avoid flickering the brake lights while coasting.
	var slow := _braking or speed > limit + (.02 if _down.get(KEY_SPACE, false) else .48)
	var gas := speed < limit - (0. if _down.get(KEY_W, false) else .24)
	press(KEY_W, not slow and gas)
	press(KEY_SPACE, slow)
	glance = lerpf(glance,-steer*.23,.065)
	_starting = maxi(0, _starting - 1) if speed == 0. else 0
	_stuck = _stuck+1 if step < .001 and not _starting else 0
	if _stuck == 83:
		print("FAIL car blocked on ",_target," from ",rear," facing ",_car.global_rotation.y," towards ",turn)
	return false
