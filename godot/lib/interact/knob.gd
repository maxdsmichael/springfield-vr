# A knob that clicks from one position to the next, like the channel selector on an old television.
#
# How it feels: squeeze at the knob and the hand you see takes hold of it. Twist your wrist: the knob
# strains against its spring, showing a third of the twist, then gives way with a thump to the next
# position. Let go early and it springs back. Each click needs a fresh twist.
#
# A knob between two stops ("turns" in the room spec: a tap handle, a stove dial) has no clicks. It
# turns with the hand, as far as its stops, and stays where it is left.
#
# A room spec switches one on by giving a moving part a "knob" (docs/room-spec.md). The behaviour
# listens to `turned` and decides what a click means.
class_name Knob
extends Holdable

# It clicked one position: +1 counter-clockwise about its axis (right-hand rule), -1 clockwise.
signal turned(steps: int)

const GIVE := deg_to_rad(22.0)   # how far the wrist twists before the spring gives way
const STRAIN := 0.35             # how much of that twist the knob shows while it resists
const FOLLOW := 1.5              # between two stops it turns this far for the wrist's turn: a tap opens fully in an easy twist

var axis := Vector3.RIGHT        # what it turns about, in the part's own frame
var detent := deg_to_rad(30.0)   # one position
var angle := 0.0                 # where it rests, radians
var low := -INF                  # radians: the stops it turns between ("turns" in the room spec). A tap has them;
var high := INF                  # a channel selector has none, and goes round and round
var _rest: Basis
var _held: Basis                 # the hand when it took hold, or when the knob last clicked
var _from := 0.0                 # where the knob was when the hand took hold


func _ready() -> void:
	within = 0.10
	_rest = part.transform.basis
	taken.connect(func(c: XRController3D):
		_held = c.global_basis.orthonormalized()
		_from = angle)
	released.connect(func(_c: XRController3D): _show(angle))   # springs back


func reach(point: Vector3) -> float:
	return point.distance_to(part.global_position)


func _reach_box() -> AABB:   # reach() measures to its middle (Holdable.far_from)
	return AABB()


# How far the hand has turned about the knob's axis since `_held`. It is the part of the hand's whole
# turn that is about that axis, so it reads the same however the hand is held: level over an upright
# tap handle, or thumb-up on a dial that faces you.
func _twist(c: XRController3D) -> float:
	var along := ((part.get_parent() as Node3D).global_basis * (_rest * axis)).normalized()
	var turn := (c.global_basis.orthonormalized() * _held.inverse()).get_rotation_quaternion()
	return wrapf(2.0 * atan2(Vector3(turn.x, turn.y, turn.z).dot(along), turn.w), -PI, PI)


# For a behaviour: put it at a position without a hand.
func turn_to(radians: float) -> void:
	angle = radians
	_show(angle)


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
				Hands.buzz(holder, 0.6, 0.06)
			turned.emit(way)
		_show(angle)
		return
	if absf(twist) < GIVE:
		_show(angle + twist * STRAIN)
		return
	var step := int(signf(twist))
	if angle + step * detent < low - 0.001 or angle + step * detent > high + 0.001:   # against its stop: it strains, and stays
		_show(angle + step * GIVE * STRAIN)
		return
	angle += step * detent
	_held = holder.global_basis.orthonormalized()   # the next position needs a fresh twist
	_show(angle)
	Hands.buzz(holder, 1.0, 0.09)
	turned.emit(step)
