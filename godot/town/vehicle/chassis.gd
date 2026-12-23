# How a car of the town rolls: its speed, its steering, the ground under its four wheels, the walls round it
# and its body on the springs. It knows nothing of hands, buttons or the seat. car.gd is the red car.
extends Node3D

const EYE := Vector3(-.40, 1.17, 0)      # the red car's
const SOLID := Layers.WORLD | Layers.FURNITURE | Layers.STEPS | Layers.DOORS
const LOCK := .55         # radians the front wheels turn at full steering
const CALM := .45         # how much less a tuned car steers in the middle of its wheel
const SLOW_FOR_BEND := 5.0     # m/s2 at most, when you ask for a tighter bend than your speed allows
const OUT_OF_WALL := 1.0       # m/s, for a car that stands in something and is on its way out
const ROLL := .7          # rounder than the tyre, so a kerb is a gentle bump
const STEPS := [0.0, -.14, .14, -.28, .28, -.42, .42]
const DROP := .3          # a wheel does not climb or drop further than this at once: that is a wall
# Our lot, by x and z. For the town's land it is all one level lawn, but the drive rises from here to the garage.
const HOME := Rect2(-2.5, -5, 20.1, 17)

# How each kind of ride feels. Change a number here and nowhere else. What each one is: the variables below.
const FEEL := {
	"family": {"top": 12.0, "top_off_road": 4.0, "top_back": 3.0, "gas": 2.7, "gas_at_top": 1.5, "coast": 1.2,
			"brake": 5.0, "soft": .25, "side": 3.0, "turn": .78, "rock": 1.0},
	"family gentle": {"top": 7.0, "top_off_road": 3.0, "top_back": 2.0, "gas": 1.5, "gas_at_top": 1.0, "coast": 1.0,
			"brake": 3.0, "soft": .4, "side": 2.0, "turn": .52, "rock": 0.0},
	"red": {"top": 8.0, "top_off_road": 4.0, "top_back": 3.2, "gas": 2.7, "gas_at_top": 1.5, "coast": 1.95,
			"brake": 5.0, "soft": .25, "side": 3.0, "turn": .78, "rock": 1.0},
	"red gentle": {"top": 6.0, "top_off_road": 3.0, "top_back": 2.0, "gas": 1.5, "gas_at_top": 1.0, "coast": 1.0,
			"brake": 3.0, "soft": .4, "side": 2.0, "turn": .52, "rock": 0.0},
}

# What differs from car to car. As it stands here it is the red car in its practice yard.
var eye := EYE
var size := Vector3(1.89, 1.34, 4.53)
var center := Vector3(0, .82, 0)
var wheel_at := Vector2(.781, 1.39)      # from the middle: half the track, half the wheelbase
# What use() changes, in metres and seconds.
var top := 8.0
var top_off_road := INF   # nothing reads it yet
var top_back := 3.2
var gas := 2.7            # up to 4 m/s, from there in a straight line to
var gas_at_top := 2.7
var coast := 1.95         # no pedal
var brake := 5.4
var soft := 0.0           # seconds in which a push or a brake grows to its full strength
var side := INF           # the biggest pull to the side
var turn := .78           # radians a second
var calm := 0.0
var rock := 1.0           # share of the body's lean on its springs
var look := false         # looks ahead for walls. Nothing reads it yet
var tuned := false

var speed := 0.0
var bodies: Array[CollisionObject3D] = []      # what is solid of the car, and goes where it goes
var _steer := 0.0
var _push := 0.0              # how the speed changes now, while it is growing
var _locked := false          # braking so hard that the tyres slide
var _tilt := Vector3.ZERO     # how the body leans on its springs, and how fast that changes
var _rocking := Vector3.ZERO
var _test := PhysicsShapeQueryParameters3D.new()
var _clearance := PhysicsShapeQueryParameters3D.new()
var _floor := PhysicsRayQueryParameters3D.new()
var _beam := PhysicsRayQueryParameters3D.new()     # down to the ground at home
var _land: RefCounted      # the hills, if there are any
var _heights := PackedFloat32Array([0, 0, 0, 0])


# Once, when `bodies` is filled. `cars`: what is solid of the other cars. A wheel does not stand on them.
func _prepare(land: RefCounted, cars: Array[RID]) -> void:
	_land = land
	var own: Array[RID] = []
	for body in bodies:
		own.append(body.get_rid())
	var shape := BoxShape3D.new()
	shape.size = size
	_test.shape = shape
	_test.collision_mask = SOLID
	_test.exclude = own + _land.solid if _land else own   # the wheels feel the hills themselves
	var space := BoxShape3D.new()
	space.size = Vector3(.54, 1.95, .54)
	_clearance.shape = space
	_clearance.collision_mask = SOLID
	_floor.collision_mask = Layers.WORLD | Layers.STEPS
	_beam.collision_mask = Layers.WORLD | Layers.STEPS
	own.append_array(cars)
	_beam.exclude = own


# A loose thing that rides in the car is no wall to it. Nothing that the car asks from inside itself may find it.
func ignore(body: RID, on: bool) -> void:
	for ask: RefCounted in [_test, _clearance, _floor]:
		var out: Array[RID] = ask.exclude
		if on:
			out.append(body)
		else:
			out.erase(body)
		ask.exclude = out


# Take one row of FEEL, from now on.
func use(row: Dictionary) -> void:
	for what: String in row:
		set(what, row[what])
	calm = CALM
	tuned = true


# ---------- what a car fills in ----------

func _lean(_by: Vector3) -> void:   # its body on the springs, radians
	pass


func _show(_distance: float) -> void:   # its wheels and its dials, after rolling this far
	pass


func _knock(_pace: float) -> void:   # it ran into something, this fast
	pass


# ---------- rolling ----------

func _axis(value: float) -> float:
	return signf(value) * clampf((absf(value) - .14) / .86, 0, 1)


# The car and what is solid of it stand here now. The bodies are told at once, or whoever asks later in this
# step finds them where they were.
func go(pose: Transform3D) -> void:
	global_transform = pose
	for body in bodies:
		body.force_update_transform()


# `pedal` is the speed you want, -1 to 1 of the top. `braking`, 0 to 1, wins over it.
func _drive(steer: float, pedal: float, dt: float, braking := 0.0) -> void:
	if speed == 0 and pedal == 0 and _steer == steer:
		return
	_steer = move_toward(_steer, steer, dt * 2.4)
	var target := pedal * (top if pedal > 0 else top_back)
	var rate := lerpf(gas, gas_at_top, clampf((absf(speed) - 4.0) / (top - 4.0), 0, 1))
	if target * speed < 0:
		rate = brake
	elif target == 0 or tuned and absf(target) < absf(speed):
		rate = coast
	_locked = target * speed < 0 and absf(pedal) > .9 and absf(speed) > 2.0   # the pedal to the floor
	if braking > 0:
		target = 0
		rate = maxf(coast, brake * braking)
		_locked = braking > .9 and absf(speed) > 2.0
	if tuned:
		var fits := _fits(steer)
		target = clampf(target, -fits, fits)
		if absf(speed) > fits:
			rate = maxf(rate, SLOW_FOR_BEND)
	if soft > 0:
		var way := signf(target - speed)
		_push = 0.0 if speed == 0 else maxf(_push * way, 0.0)   # from a stand, or the other way: from nothing
		rate = minf(_push + dt * rate / soft, rate)
		_push = way * rate
	speed = move_toward(speed, target, dt * rate)
	# Bicycle model. Bound each step even on a long frame, including bumper swing.
	var steps := maxi(1, ceili(absf(speed * dt) / .075))
	var distance := speed * dt / steps
	for i in steps:
		if distance == 0:
			break
		var yaw := _yaw_rate() * dt / steps
		var next := Transform3D(Basis(Vector3.UP, global_rotation.y), global_position).translated_local(Vector3(0, 0, wheel_at.y))
		next = next.rotated_local(Vector3.UP, yaw).translated_local(Vector3(0, 0, -wheel_at.y - distance))
		next = _ride(next)
		var free := next.is_finite() and not _blocked(next)
		if not free and next.is_finite() and _leads_out(next):
			speed = clampf(speed, -OUT_OF_WALL, OUT_OF_WALL)
			free = true
		if not free:
			_knock(absf(speed))
			speed = 0
			break
		global_transform = next
		_show(distance)
	if distance != 0:
		go(global_transform)
	if speed == 0:
		_show(0)


# ---------- steering ----------

func _share(steer: float) -> float:   # of full steering, calm in the middle
	return steer * (1.0 - calm + calm * steer * steer)


# One over the radius, plus is right. The whole way of the wheel is spread over the bend that this speed
# allows, so no part of it is dead.
func _bend() -> float:
	var v := maxf(absf(speed), .1)
	return _share(_steer) * minf(tan(LOCK) / (2.0 * wheel_at.y), minf(side / (v * v), turn / v))


func _yaw_rate() -> float:
	if tuned:
		return -speed * _bend()
	return clampf(-speed * tan(_steer * LOCK) / (2.0 * wheel_at.y), -turn, turn)


# The speed that fits the bend you ask for, not the one the wheels have come to: they need .4 s. Faster than
# this, the car slows down for you. At full speed no bend of a street is gentle, and who holds the gas down
# would end in a garden.
func _fits(steer: float) -> float:
	return sqrt(side / maxf(absf(_share(steer)) * tan(LOCK) / (2.0 * wheel_at.y), .001))


# ---------- the ground ----------

# Metres above nought. At home a ray finds the drive and the garage, which the land does not know. In the
# street the land is right: the solid ground there lies flat over the gutter, and the drawn one dips.
func _ground(x: float, z: float) -> float:
	if HOME.has_point(Vector2(x, z)):
		_beam.from = Vector3(x, 1.0, z)   # under the lintel of the garage
		_beam.to = Vector3(x, -1.0, z)
		var hit := get_world_3d().direct_space_state.intersect_ray(_beam)
		if hit:
			return hit.position.y
	return _land.G + _land.ground(x, z)


# How high each wheel stands: front right, front left, back right, back left.
func _feel(x: float, z: float, turned: Basis, into: PackedFloat32Array) -> void:
	var ahead := -turned.z
	for i in 4:
		var off := turned.x * (wheel_at.x if i % 2 == 0 else -wheel_at.x) + ahead * (wheel_at.y if i < 2 else -wheel_at.y)
		var high := -INF
		for step: float in STEPS:
			high = maxf(high, _ground(x + off.x + ahead.x * step, z + off.z + ahead.z * step)
					+ sqrt(ROLL * ROLL - step * step) - ROLL)
		into[i] = high


# Set the car down on its four wheels. No answer means a wheel met a wall or an edge.
func _ride(flat: Transform3D) -> Transform3D:
	if not _land:
		return flat
	var next := PackedFloat32Array([0, 0, 0, 0])
	_feel(flat.origin.x, flat.origin.z, flat.basis, next)
	for i in 4:
		if absf(next[i] - _heights[i]) > DROP:
			return Transform3D(Basis(), Vector3.INF)
	var rise := (next[0] + next[1] - next[2] - next[3]) / (4 * wheel_at.y)
	var lean := (next[0] + next[2] - next[1] - next[3]) / (4 * wheel_at.x)
	var ahead := (Vector3.UP * rise - flat.basis.z).normalized()
	var across := (flat.basis.x + Vector3.UP * lean).normalized()
	var up := across.cross(ahead).normalized()
	var pose := Transform3D(Basis(ahead.cross(up), up, -ahead), flat.origin)
	pose.origin.y = (next[0] + next[1] + next[2] + next[3]) / 4
	# The bumpers reach well past the wheels, and meet a garden wall first.
	var reach := size * .5 - Vector3(.045, 0, .065)
	for i in 4:
		var at := pose * Vector3(center.x + (reach.x if i % 2 else -reach.x), .35, center.z + (reach.z if i < 2 else -reach.z))
		if _ground(at.x, at.z) > at.y:
			return Transform3D(Basis(), Vector3.INF)
	_heights = next
	return pose


# ---------- walls ----------

func _blocked(pose: Transform3D) -> bool:
	_test.transform = pose.translated_local(center)
	return not get_world_3d().direct_space_state.intersect_shape(_test, 1).is_empty()


# How deep the car's box sits in what is solid there.
func _depth(pose: Transform3D) -> float:
	_test.transform = pose.translated_local(center)
	var pairs := get_world_3d().direct_space_state.collide_shape(_test, 16)
	var deep := 0.0
	for i in range(0, pairs.size(), 2):
		deep = maxf(deep, pairs[i].distance_to(pairs[i + 1]))
	return deep


# Who stands in a wall already may go where it is less deep. Asked 5 cm ahead: one step from a stand is
# shorter than the physics can tell apart.
func _leads_out(next: Transform3D) -> bool:
	return _depth(next.translated_local(Vector3(0, 0, -signf(speed) * .05))) < _depth(global_transform)


func _exit_point(beside: float, offset: float) -> Vector3:
	var spot := to_global(Vector3(1.49 * beside, 0, offset))
	var world := get_world_3d().direct_space_state
	_floor.from = spot + Vector3.UP * .35
	_floor.to = spot - Vector3.UP * .30
	_floor.collision_mask = Layers.WORLD | Layers.STEPS
	var hit := world.intersect_ray(_floor)
	if hit.is_empty() or hit.normal.y < .86:
		return Vector3.INF
	spot = hit.position
	# Include the gap to the door so a narrow wall cannot be crossed on dismount.
	_clearance.transform = Transform3D(Basis(Vector3.UP, global_rotation.y),
			spot + Vector3.UP * (1.01 + .38 * sqrt(1.0 / (hit.normal.y * hit.normal.y) - 1.0)))
	if not world.intersect_shape(_clearance, 1).is_empty():
		return Vector3.INF
	_floor.from = to_global(Vector3(beside * .96, .84, offset))
	_floor.to = spot + Vector3.UP * .84
	_floor.collision_mask = SOLID
	if not world.intersect_ray(_floor).is_empty():
		return Vector3.INF
	return spot


# ---------- the springs ----------

# The body on its springs: it squats as the car pulls away, dips as it brakes and leans out of a bend.
# Only speed and steering push it. True until it is still again.
func _rock(before: float, dt: float) -> bool:
	if speed == before and speed == 0 and _tilt == Vector3.ZERO and _rocking == Vector3.ZERO:
		return false
	var pull := clampf((speed - before) / dt, -40., 40.)
	var bend := speed * _yaw_rate() if tuned else -speed * speed * tan(_steer * LOCK) / (2.0 * wheel_at.y)
	var rest := Vector3(.0042 * pull, 0, -.0042 * clampf(bend, -6.3, 6.3)) * rock
	_rocking += (68. * (rest - _tilt) - 7.4 * _rocking) * dt
	_tilt = (_tilt + _rocking * dt).clampf(-.04, .04)
	if speed == 0 and _tilt.length() < .0004 and _rocking.length() < .004:
		_tilt = Vector3.ZERO
		_rocking = Vector3.ZERO
	_lean(_tilt)
	return true
