# A knob that clicks from one position to the next, like the channel selector on an old television.
#
# How it feels: squeeze at the knob and the hand you see takes hold of it. Twist your wrist: the knob
# strains against its spring, showing a third of the twist, then gives way with a thump to the next
# position. Let go early and it springs back. Each click needs a fresh twist.
#
# A knob between two stops ("turns" in the room spec: a tap handle, a stove dial) has no clicks. It
# turns with the hand, as far as its stops, and stays where it is left. One with "ticks" (a volume
# knob) ticks softly each time it passes one of that many even steps between its stops, so you feel
# and hear it move; it still turns smoothly in between.
#
# A room spec switches one on by giving a moving part a "knob" (docs/room-spec.md). The behaviour
# listens to `turned` and decides what a click means.
class_name Knob
extends Holdable

# It clicked one position: +1 counter-clockwise about its axis (right-hand rule), -1 clockwise.
signal turned(steps: int)

const GIVE := deg_to_rad(22.0)   # how far the wrist twists before the spring gives way
const STRAIN := 0.35             # how much of that twist the knob shows while it resists
const STRAIN_STEPS := 4          # how many small tension ticks you feel while winding the spring to GIVE
const FOLLOW := 1.5              # between two stops it turns this far for the wrist's turn: a tap opens fully in an easy twist
const TICK := "knob_click"       # the soft tick at each step of a knob with `ticks`: the small click, quieter and higher

var axis := Vector3.RIGHT        # what it turns about, in the part's own frame
var detent := deg_to_rad(30.0)   # one position
var angle := 0.0                 # where it rests, radians
var low := -INF                  # radians: the stops it turns between ("turns" in the room spec). A tap has them;
var high := INF                  # a channel selector has none, and goes round and round
var ticks := 0                   # between two stops: how many even steps it ticks at (0: none)
var _tick := 0                   # the step it was last in
var _strain_step := 0            # how far through STRAIN_STEPS the spring is wound right now
var _at_stop := false            # already buzzed against a hard stop on this twist
var _rest: Basis
var _held: Basis                 # the hand (_hand) when it took hold, or when the knob last clicked
var _from := 0.0                 # where the knob was when the hand took hold


func _ready() -> void:
	within = 0.10
	_rest = part.transform.basis
	_tick = _step_at(angle)
	set_process(false)   # it only works while a hand holds it
	taken.connect(func(c: XRController3D):
		_held = _hand(c)
		_from = angle
		_strain_step = 0
		_at_stop = false
		set_process(true))
	released.connect(func(c: XRController3D):
		if _strain_step > 0 and not (low > -INF and high < INF):   # let go mid-strain: the spring snaps it back
			Haptics.spring_back(c, float(_strain_step) / float(STRAIN_STEPS))
		_strain_step = 0
		_at_stop = false
		_show(angle)   # springs back
		set_process(false))


func reach(point: Vector3) -> float:
	return point.distance_to(part.global_position)


func _reach_box() -> AABB:   # reach() measures to its middle (Holdable.far_from)
	return AABB()


# How far the hand has turned about the knob's axis since `_held`. It is the part of the hand's whole
# turn that is about that axis, so it reads the same however the hand is held: level over an upright
# tap handle, or thumb-up on a dial that faces you.
func _twist(c: XRController3D) -> float:
	var along := (_rest * axis).normalized()
	var turn := (_hand(c) * _held.inverse()).get_rotation_quaternion()
	return wrapf(2.0 * atan2(Vector3(turn.x, turn.y, turn.z).dot(along), turn.w), -PI, PI)


# The hand as what the knob sits on sees it: a car's dashboard and your hand go round a bend together,
# and that is no twist.
func _hand(c: XRController3D) -> Basis:
	return (part.get_parent() as Node3D).global_basis.orthonormalized().inverse() * c.global_basis.orthonormalized()


# For a behaviour: put it at a position without a hand.
func turn_to(radians: float) -> void:
	angle = radians
	_tick = _step_at(angle)
	_show(angle)


# How far round it is between its two stops: 0 at `low`, 1 at `high`. A volume knob reads this.
func share() -> float:
	return clampf((angle - low) / (high - low), 0.0, 1.0) if low > -INF and high < INF and high > low else 0.0


# Which of its `ticks` steps an angle is in.
func _step_at(radians: float) -> int:
	return roundi(clampf((radians - low) / (high - low), 0.0, 1.0) * ticks) if ticks > 0 and high > low and low > -INF and high < INF else 0


func _show(radians: float) -> void:
	part.transform.basis = _rest * Basis(axis, radians)


func _process(_dt: float) -> void:
	if holder == null:
		return
	var twist := _twist(holder)
	if low > -INF and high < INF:   # between two stops: it turns with the hand
		var to := clampf(_from + twist * FOLLOW, low, high)
		if not is_equal_approx(to, angle):
			var way := int(signf(to - angle))
			angle = to
			if to == low or to == high:   # it meets its stop
				if not _at_stop:
					_at_stop = true
					Haptics.thud(holder, 0.72)
			else:
				_at_stop = false
				if ticks > 0 and _step_at(angle) != _tick:   # it passed a step
					Sounds.play(TICK, part.global_position, -16.0, 1.5)
					Haptics.tick(holder, 0.38, 190.0)
			_tick = _step_at(angle)
			turned.emit(way)
		_show(angle)
		return
	if absf(twist) < GIVE:
		var now_step := mini(int(floor(absf(twist) / GIVE * float(STRAIN_STEPS))), STRAIN_STEPS - 1)
		if now_step > _strain_step:
			Haptics.spring_strain(holder, now_step, STRAIN_STEPS)
		_strain_step = now_step
		_at_stop = false
		_show(angle + twist * STRAIN)
		return
	var step := int(signf(twist))
	if angle + step * detent < low - 0.001 or angle + step * detent > high + 0.001:   # against its stop: it strains, and stays
		if not _at_stop:
			_at_stop = true
			Haptics.thud(holder, 0.5)
		_show(angle + step * GIVE * STRAIN)
		return
	angle += step * detent
	_held = _hand(holder)   # the next position needs a fresh twist
	_strain_step = 0
	_at_stop = false
	_show(angle)
	Haptics.spring_snap(holder)
	turned.emit(step)
