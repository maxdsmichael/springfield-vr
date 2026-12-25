# The E / X shortcut gives the real door a pull while the seat fades.
# An open door, or one in a hand, stays under the player's control.
extends RefCounted

const OPEN := .52          # keep the edge short of the standing player's body
const PULL := .25
const RETURN := .42
var door: Door
var _latch := 0.
var _time := 0.


func start(car: Node3D, side: float) -> void:
	cancel()
	var panel := &"moving car door front left" if side < 0. else &"moving car door front right"
	for leaf: Door in car._one.doors:
		if leaf.part.name != panel:
			continue
		if leaf.holder or leaf.locked() or not leaf.body.freeze or absf(leaf.angle()) >= Hinge.LATCHED:
			return
		door = leaf
		_time = 0.
		_latch = door.shut_within
		# The latch cannot pull the door back during the first few degrees.
		door.shut_within = 0.
		door._latch(false)
		door.closing_speed = 0.
		door.body.sleeping = false
		door.set_physics_process(true)
		car._door_sound(door, "car_door_open", -4.)
		return


func cancel() -> void:
	if door:
		door.shut_within = _latch
		door = null


func step(dt: float) -> void:
	if not door:
		return
	_time += dt
	# Let the usual joint and the player's hand take over immediately.
	if door.holder or door.locked() or door.body.freeze or _time > RETURN + .72:
		cancel()
	elif _time <= PULL:
		var sign_out := 1. if door.high > -door.low else -1.
		var want := OPEN * sign_out * smoothstep(0., PULL, _time)
		door._swing_at(clampf((want - door.angle()) / dt, -3.3, 3.3))
	elif _time < RETURN:
		door._swing_at(0.)
	else:
		door.shut_within = _latch
		if door.swing_shut(2.24):
			cancel()
