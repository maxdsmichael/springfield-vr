# A knob that clicks from one position to the next, like the channel selector on an old television.
#
# How it feels: squeeze at the knob and the hand you see takes hold of it. Twist your wrist: the knob
# strains against its spring, showing a third of the twist, then gives way with a thump to the next
# position. Let go early and it springs back. Each click needs a fresh twist.
#
# A room spec switches one on by giving a moving part a "knob" (docs/room-spec.md). The behaviour
# listens to `turned` and decides what a click means.
class_name Knob
extends Holdable

# It clicked one position: +1 counter-clockwise about its axis (right-hand rule), -1 clockwise.
signal turned(steps: int)

const GIVE := deg_to_rad(22.0)   # how far the wrist twists before the spring gives way
const STRAIN := 0.35             # how much of that twist the knob shows while it resists

var axis := Vector3.RIGHT        # what it turns about, in the part's own frame
var detent := deg_to_rad(30.0)   # one position
var angle := 0.0                 # where it rests, radians
var low := -INF                  # radians: the stops it turns between ("turns" in the room spec). A tap has them;
var high := INF                  # a channel selector has none, and goes round and round
var _rest: Basis
var _wrist := 0.0                # the hand's twist when it took hold, or when the knob last clicked


func _ready() -> void:
	within = 0.10
	_rest = part.transform.basis
	taken.connect(func(c: XRController3D): _wrist = _twist(c))
	released.connect(func(_c: XRController3D): _show(angle))   # springs back


func reach(point: Vector3) -> float:
	return point.distance_to(part.global_position)


# How far the hand is rolled about the knob's axis.
func _twist(c: XRController3D) -> float:
	var along := ((part.get_parent() as Node3D).global_basis * (_rest * axis)).normalized()
	var across := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := c.global_basis.y
	return atan2(along.dot(across.cross(up)), across.dot(up))


# For a behaviour: put it at a position without a hand.
func turn_to(radians: float) -> void:
	angle = radians
	_show(angle)


func _show(radians: float) -> void:
	part.transform.basis = _rest * Basis(axis, radians)


func _process(_dt: float) -> void:
	if holder == null:
		return
	var twist := wrapf(_twist(holder) - _wrist, -PI, PI)
	if absf(twist) < GIVE:
		_show(angle + twist * STRAIN)
		return
	var step := int(signf(twist))
	if angle + step * detent < low - 0.001 or angle + step * detent > high + 0.001:   # against its stop: it strains, and stays
		_show(angle + step * GIVE * STRAIN)
		return
	angle += step * detent
	_wrist = _twist(holder)   # the next position needs a fresh twist
	_show(angle)
	Hands.buzz(holder, 1.0, 0.09)
	turned.emit(step)
