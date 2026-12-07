# Behaviour "rubber_duck": a rubber duck that squeaks and floats.
#
# The duck itself is a carried thing from the spec (tag "grabbable", material "rubber"): a hand picks it
# up and throws it, and that is shared. This only adds:
#   - a squeak when a hand takes it (the squeeze), when it lands hard, or when something strikes it;
#   - floating. Lying in water (a bath, a basin: any lib/vessel.gd), it bobs up to sit on the surface,
#     turns itself upright and drifts slowly to a stop; as the water drains it goes down with it.
#
# It costs nothing while the duck lies dry anywhere but in a tub or a basin. Let go, knocked, or lying in
# an empty tub (which may fill round it), four times a second it asks whether it is in some water; come
# to rest anywhere else, it stops asking. Only while it floats does it work each physics step.
extends Node3D

const DRAFT := 0.03        # metres of the duck under the water as it floats
const BOB := 7.0           # how hard the water pushes back, per metre it is pushed under (times its weight per DRAFT)
const CALM := 5.0          # how quickly the water stops it going up and down
const DRAG := 1.5          # how quickly the water slows it sideways, and its turning
const UPRIGHT := 0.004     # how hard it rights itself
const SQUEAKS_AT := 1.2    # metres a second: landing or struck at least this fast, it squeaks
const QUIET := 0.2         # seconds between two squeaks

var carried: Carried
var body: RigidBody3D
var water: Vessel           # the water it floats on, or null
var squeaks := 0            # for the room's test
var _quiet_until := 0.0
var _look: Timer           # asks four times a second whether it is in water, only while it might be


func setup(prop: Node3D, _main: Node) -> void:
	carried = prop.get_meta("carried")
	body = carried.body
	carried.taken.connect(func(_hand): squeak())
	carried.hit.connect(func(_by, _at, speed: float):
		if speed >= SQUEAKS_AT:
			squeak())
	body.body_entered.connect(func(_other):
		if carried.holder == null and carried._moving.length() >= SQUEAKS_AT:
			squeak())
	carried.released.connect(func(_hand): _wake())
	carried.hit.connect(func(_by, _at, _speed): _wake())
	body.sleeping_state_changed.connect(func():
		if not body.sleeping:
			_wake())
	_look = Timer.new()
	_look.wait_time = 0.25
	_look.timeout.connect(_look_for_water)
	add_child(_look)
	set_physics_process(false)


# Start asking whether it is in water: it was let go, knocked, or stirred.
func _wake() -> void:
	if _look.is_inside_tree() and _look.is_stopped() and water == null:
		_look.start()


# Whether it is watching for water now (for the room's test). It isn't while held, broken or floating,
# nor once it has come to rest away from every tub and basin.
func watching() -> bool:
	return not _look.is_stopped()


func squeak() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _quiet_until:
		return
	_quiet_until = now + QUIET
	squeaks += 1
	Sounds.play("duck_squeak", body.global_position, 0.0, randf_range(0.95, 1.08))


# The lowest point of the duck, in the world (it floats upright, so straight down from its middle).
func _bottom() -> float:
	return body.global_position.y + carried.box.position.y


# Is it over some water, low enough to be in it? Then it floats.
func _look_for_water() -> void:
	if water or carried.holder or carried.broken:
		_look.stop()
		return
	var in_one := false   # lying in a tub or basin, wet or dry
	for vessel: Vessel in get_tree().get_nodes_in_group(Vessel.GROUP):
		if _over(vessel):
			in_one = true
			if vessel.water > 0.5 and _bottom() < vessel.surface().y + 0.01:
				_look.stop()
				_float_on(vessel)
				return
	if not in_one and (body.sleeping or body.freeze):
		_look.stop()


func _over(vessel: Vessel) -> bool:
	var p := vessel.global_transform.affine_inverse() * body.global_position
	return absf(p.x) < vessel.bottom.x and absf(p.z) < vessel.bottom.y and p.y > -0.05 and p.y < vessel.deep + 0.15


func _float_on(vessel: Vessel) -> void:
	water = vessel
	if body.freeze:   # left lying in the bath as the water rose round it
		body.freeze = false
	if body.linear_velocity.y < -1.0:
		Sounds.play("duck_plop", body.global_position, linear_to_db(clampf(-body.linear_velocity.y / 3.0, 0.2, 1.0)))
	set_physics_process(true)


func floating() -> bool:
	return water != null


func _physics_process(dt: float) -> void:
	if carried.holder or carried.broken or water.water <= 0.5 or not _over(water):
		water = null
		set_physics_process(false)
		_wake()   # left in the empty tub, or lifted out: watch until it comes to rest
		return
	var under := water.surface().y - _bottom()   # how deep its bottom is under the surface
	if under <= 0.0:
		return   # the water has gone down past it: it falls onto what is under it
	body.sleeping = false
	var weight := body.mass * 9.8
	var lift := weight * minf(under / DRAFT, 3.0) * (1.0 + BOB * maxf(under - DRAFT, 0.0))
	body.apply_central_force(Vector3.UP * (lift - body.linear_velocity.y * body.mass * CALM))
	var flat := Vector3(body.linear_velocity.x, 0, body.linear_velocity.z)
	body.apply_central_force(-flat * body.mass * DRAG)
	var tilt := body.global_basis.y.normalized().cross(Vector3.UP)
	body.apply_torque(tilt * UPRIGHT)
	body.angular_velocity *= 1.0 - minf(DRAG * dt, 1.0)


# "Tidy the room": it goes back on the tub's corner (Carried does that); it floats on nothing.
func tidy() -> void:
	water = null
	set_physics_process(false)
	_look.stop()
