# The one place that decides what each hand holds (docs/interactions.md, decision I1).
#
# When a hand squeezes (grip or trigger), the nearest Holdable within reach is taken: the hand you see
# locks onto it (decision R6) and stays until the squeeze is let go. Each hand holds one thing, and each
# thing is held by one hand. How grabbing feels is tuned here and nowhere else:
#   - reach is measured from your real hand and from the hand you see (Hands.reach): if it looks like it
#     touches, it touches
#   - squeezing a moment before the hand arrives still takes hold, for WINDOW seconds. After that a shut
#     hand takes nothing, so walking into a door with a fist doesn't grab it
#   - a thing smaller than a hand (Holdable.small: a pull chain's ball, a lever, a lipstick) is taken only
#     by a squeeze begun on it, or SMALL_WINDOW before: a shut hand sweeping past doesn't catch it
#   - the fingers of the hand you see go round a loose thing, never into it (FingerWrap.clear_of)
#   - an open, empty hand feels a small tick when something comes within reach
#
# Behaviours never read the squeeze themselves. They listen to a Holdable's `taken` and `released`, or
# call take() and release() to pass a hand from one thing to another. A held thing that answers the
# trigger asks pulling_trigger().
class_name HandGrabber   # XR Tools already has a class called Grabber
extends Node

const TAKE := 0.6   # squeeze this hard to take something...
const KEEP := 0.4   # ...and stay above this to keep it, so a hand resting near the edge doesn't flutter
const WINDOW := 0.5 # seconds a squeeze keeps trying to take something
const SMALL_WINDOW := 0.25   # and a thing smaller than a hand: the squeeze must begin on it, or this long before (a reach that shuts as it arrives)

var hands: Array[XRController3D] = []
var holding := {}                           # hand -> {thing: Holdable, anchor: Node3D or null}
var squeeze: Callable = Hands.squeezing     # (hand, threshold) -> bool. Tests swap in a fake
var trigger: Callable = Hands.trigger_pulled  # (hand) -> bool. Tests swap in a fake
var thumb: Callable = Hands.thumb_pressed     # (hand) -> bool. Top thumb button (A/X) for one-handed tool switches
var _was := {}                              # hand -> was squeezing last frame
var _until := {}                            # hand -> when its squeeze stops trying (on _clock)
var _clock := 0.0
var resting: Array[XRController3D] = []     # hands busy with something else (the menu's pointer): they take nothing
var _near := {}                             # hand -> the thing an open hand is within reach of


func _process(dt: float) -> void:
	_clock += dt
	var nearby := _nearby()
	for c in hands:
		if holding.has(c) and not is_instance_valid(holding[c].thing):   # the thing was removed while held
			holding.erase(c)
		elif holding.has(c) and not holding[c].thing.enabled:   # it was switched off in the hand: a glass that broke
			release(c)
		var on: bool = squeeze.call(c, KEEP if holding.has(c) else TAKE) and not c in resting
		if on and not _was.get(c, false):
			_until[c] = _clock + WINDOW
		if on and not holding.has(c) and _clock < _until.get(c, 0.0):
			take(c, nearest(c, nearby, _clock < _until[c] - WINDOW + SMALL_WINDOW))
		elif not on and holding.has(c):
			release(c)
		_was[c] = on
		if not on and not holding.has(c):
			var in_reach := nearest(c, nearby)
			if in_reach and in_reach != _near.get(c) and Hands.collision_hand(c):
				Haptics.tick(c, 0.14, 240.0)
			_near[c] = in_reach


# Whether this hand's trigger is pulled: for a thing that does something on the trigger while it is
# held (Lisa's saxophone plays a note), so no behaviour reads a controller itself. A hand holding the
# thing by its trigger alone has it pulled all the time.
func pulling_trigger(c: XRController3D) -> bool:
	return trigger.call(c)


# Whether this hand's top thumb button (A/X, or B on right hand) is pressed: lets a hand holding a tool
# click its thumb lock or direction switch with one hand.
func pressing_thumb(c: XRController3D) -> bool:
	return thumb.call(c)


# Whether this hand is taking `thing`, for a button that rides on it (PushButton): it holds the thing, or
# it has just shut and is still trying to take hold of something. A hand shut long ago (pointing with
# its grip held) is not.
func taking(c: XRController3D, thing: Holdable) -> bool:
	if holding.has(c):
		return holding[c].thing == thing
	return _was.get(c, false) and _clock < _until.get(c, 0.0)


# What this hand would take: of the things within reach, the highest priority, then the nearest.
# It runs for each open hand every frame, over every holdable in the house, so it is kept cheap: the
# hand's reach points are worked out once, and a quick test (Holdable.far_from) passes over anything
# clearly out of reach before the exact measure. That test never skips a thing a hand could take.
# `among`: the things to look at, if the caller has already narrowed them down (_nearby).
# `fresh`: the squeeze has only just begun. A squeeze begun a while ago passes over small things.
func nearest(c: XRController3D, among = null, fresh := true) -> Holdable:
	var best: Holdable = null
	var best_distance := INF
	var points := Hands.reach_points(c)
	var middle: Vector3 = points[0]
	var spread := 0.0   # every reach point is within this of `middle`
	for p: Vector3 in points:
		spread = maxf(spread, p.distance_to(middle))
	for thing: Holdable in among if among != null else get_tree().get_nodes_in_group(Holdable.GROUP):
		if (best and thing.priority < best.priority) or thing.far_from(middle, spread) or not thing.takeable(c) or (not fresh and thing.small()):
			continue
		var d := Hands.reach(c, thing.distance, points)
		if d < thing.within and (d < best_distance or thing.priority > best.priority):
			best_distance = d
			best = thing
	return best


# The holdables any empty hand might reach this frame: one quick test for both hands together, so
# each hand then looks at a handful of things instead of the whole house.
func _nearby() -> Array:
	var points := []
	for c in hands:
		if not holding.has(c):
			points.append_array(Hands.reach_points(c))
	if points.is_empty():
		return []
	var middle := Vector3.ZERO
	for p: Vector3 in points:
		middle += p
	middle /= points.size()
	var spread := 0.0
	for p: Vector3 in points:
		spread = maxf(spread, p.distance_to(middle))
	return get_tree().get_nodes_in_group(Holdable.GROUP).filter(func(thing: Holdable) -> bool: return not thing.far_from(middle, spread))


func take(c: XRController3D, thing: Holdable) -> void:
	if thing == null:
		return
	release(c)
	var second_hand := thing is Carried and thing.holder != null and thing.holder != c and (thing as Carried).allows_two_hands(c)
	if thing.holder and not second_hand:   # passed from the other hand: it was never let go, so no `released`
		_until.erase(thing.holder)   # that hand's squeeze is spent: still shut, it doesn't snatch the thing straight back
		_unlock(thing.holder)
	var anchor: Node3D = null
	if Hands.collision_hand(c):   # no hand model in headless tests
		if thing.locks_hand:
			var at := thing.grip_at(Hands.collision_hand(c).global_transform)
			if thing is Carried and Hands.fingers(c):   # turned about the palm until no finger starts inside the thing
				at = Hands.fingers(c).clear_of(thing.touches, at)
			anchor = Hands.hold_on(c, thing.part, self, at, thing.touches)
		else:   # the hand stays your own, shut on the thing
			Hands.set_pose(c, self, Hands.HOLDING)
		if thing is Carried and (thing as Carried).body and (thing as Carried).body.mass > 1.2:
			Haptics.pulse(c, clampf(0.28 + (thing as Carried).body.mass * 0.06, 0.28, 0.6), 0.032, 95.0)
		else:
			Haptics.pulse(c, 0.28, 0.024, 195.0)
	holding[c] = {"thing": thing, "anchor": anchor}
	if second_hand:
		(thing as Carried).take_second(c)
		return
	thing.holder = c
	thing.taken.emit(c)


func release(c: XRController3D) -> void:
	if not holding.has(c):
		return
	var thing: Holdable = _unlock(c)
	if thing is Carried:
		var carried := thing as Carried
		if c == carried.second_holder:
			carried.release_second(c)
			return
		if c == carried.holder and carried.second_holder != null:
			carried.promote_second()
			return
	thing.holder = null
	thing.released.emit(c)


func release_all() -> void:
	for c in holding.keys():
		release(c)


# The hand you see goes back to following the real one.
func _unlock(c: XRController3D) -> Holdable:
	var h: Dictionary = holding[c]
	holding.erase(c)
	if h.anchor:
		Hands.let_go(c, h.anchor, self)
	elif Hands.collision_hand(c):
		Hands.clear_pose(c, self)
	return h.thing
