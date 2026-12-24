# Fingertip buttons: named points that fire once when a fingertip first touches them (not while it rests
# there). Each touch gives a small buzz. Used for simple buttons, like the record player's front.
#
# A press must not fire twice. A fingertip hovering at the edge of a point jitters in and out of it, and
# pulling the finger back crosses that edge again. So a point lets go only once the finger is well clear
# (RELEASE times the radius), and then stays quiet for a moment (QUIET).
#
# Anything can press them, as with a push button (lib/interact/push_button.gd): a loose thing presses a
# point with its real shape, as near as a fingertip must come. But a thing has no fingertip to aim, so
# being near is not enough: it must be pushed onto the point, or strike there.
#   - a thing in a hand presses when its shape is on the point and the hand pushes it on against what
#     stopped it (Carried.pushed_toward, at least PUSH). Carried past a keypad, or lifted off it, it presses nothing
#   - a thing that strikes right there (thrown, or swung in a hand) has pressed it (struck)
#   - one press is one touch: the thing stays on the point until it is well clear of it, as a finger
#     does. While it is on one, its knocks are not also told to the prop as hits (on_point), or the prop
#     would count the same press twice: pushing harder, or rattling against the wall, is not a second press
#
# Fake hands (tests, and the app's --hand dev shot) aren't tracked: they set PushButton.fake_tips, and the
# points feel those fingertips too, as buttons do. A light switch is pressed by the same fake fingertip.
class_name TouchPoints
extends RefCounted

const RELEASE := 2.0     # the finger must back off to this many radii before the point can fire again
const QUIET := 0.35      # seconds a point ignores everything after it fires
const STALE := 0.5       # seconds a touch by a strike waits to be asked for (poll) before it is forgotten
const PUSH := 0.01       # metres: a thing in a hand presses once the hand has pushed on this far past where the thing stopped

var points: Dictionary   # name -> global position
var radius: float
var _resting := {}       # controller -> name of the point its finger is still on, or ""
var _fired := {}         # name -> the physics step when it last fired
var _struck := []        # [[name, when], ...]: points touched by a strike, for the next poll to give
static var _all: Array[WeakRef] = []   # every set of points, for struck


func _init(named_points: Dictionary, touch_radius := 0.06) -> void:
	points = named_points
	radius = touch_radius
	_all.append(weakref(self))


# A loose thing struck something, at `at` (Holdable.strike asks this first). If its shape is on a point
# and it struck about there, the point is touched: the next poll gives it, and it won't fire again while
# the thing lies there.
static func struck(by: Node3D, at: Vector3) -> void:
	var thing := Holdable.of(by) as Carried
	for set_of_points: TouchPoints in _sets() if thing else []:
		var on := set_of_points._under(thing)
		if on != "" and set_of_points._resting.get(thing, "") == "" and at.distance_to(set_of_points.points[on]) < set_of_points.radius * RELEASE:
			var now := Engine.get_physics_frames()
			if now - set_of_points._fired.get(on, -1000) > QUIET * Engine.physics_ticks_per_second:
				set_of_points._fired[on] = now
				set_of_points._struck.append([on, now])
			set_of_points._resting[thing] = on


# Whether a loose thing is on a point now, having touched it: what it knocks against meanwhile is not
# told as a hit, which would be a second press (Holdable.strike asks).
static func on_point(by: Node3D) -> bool:
	var thing := Holdable.of(by) as Carried
	return thing != null and _sets().any(func(set_of_points: TouchPoints) -> bool: return set_of_points._resting.get(thing, "") != "")


static func _sets() -> Array:   # every set of points there still is
	var sets := []
	for ref: WeakRef in _all.duplicate():
		if ref.get_ref() == null:
			_all.erase(ref)
		else:
			sets.append(ref.get_ref())
	return sets


# The point a loose thing's real shape is on, or "": as near it as a fingertip must come.
func _under(thing: Carried) -> String:
	for key: String in points:
		if thing.near_to(points[key], radius) and thing.touches(points[key], radius):
			return key
	return ""


# Names of the points touched for the first time this frame. A test's fingertips (PushButton.fake_tips,
# which push buttons read too) touch them as a tracked hand's do.
func poll(hands: Array) -> Array:
	var now := Engine.get_physics_frames()
	var hits := []
	for touched: Array in _struck:
		if now - touched[1] < STALE * Engine.physics_ticks_per_second:
			hits.append(touched[0])
	_struck.clear()
	for who in _resting.keys():   # a test's fingertip that is gone has let go, and so has a thing that is no more
		if not is_instance_valid(who) if typeof(who) == TYPE_OBJECT else int(who.get_slice(" ", 1)) >= PushButton.fake_tips.size():
			_resting.erase(who)
	for thing: Carried in Carried.astir:   # a loose thing in a hand, pushed onto a point
		var on: String = _resting.get(thing, "")
		if on != "":   # still on it until well clear of it
			if not thing.touches(points[on], radius * RELEASE):
				_resting.erase(thing)
			continue
		var key := _under(thing)
		if key != "" and thing.pushed_toward(points[key]) >= PUSH and now - _fired.get(key, -1000) > QUIET * Engine.physics_ticks_per_second:   # not carried by, lying there, or drawn away
			_resting[thing] = key
			_fired[key] = now
			if thing.holder:
				Haptics.clack(thing.holder, 0.45)
			hits.append(key)
	for t: Array in PushButton.tips():   # this frame's fingertips, shared with the buttons
		var who = t[2]
		if who is XRController3D and not who in hands:
			continue
		var tip: Vector3 = t[0]
		var on: String = _resting.get(who, "")
		if on != "":   # still on a button until well clear of it
			if tip.distance_to(points[on]) > radius * RELEASE:
				_resting[who] = ""
			continue
		for key: String in points:
			if tip.distance_to(points[key]) < radius and now - _fired.get(key, -1000) > QUIET * Engine.physics_ticks_per_second:
				_resting[who] = key
				_fired[key] = now
				if who is XRController3D:
					Haptics.clack(who, 0.45)
				hits.append(key)
				break
	return hits

