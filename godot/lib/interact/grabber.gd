# The one place that decides what each hand holds (docs/interactions.md, decision I1).
#
# When a hand squeezes (grip or trigger), the nearest Holdable within reach is taken: the hand you see
# locks onto it (decision R6) and stays until the squeeze is let go. Each hand holds one thing, and each
# thing is held by one hand. How grabbing feels is tuned here and nowhere else:
#   - reach is measured from your real hand and from the hand you see (Hands.reach): if it looks like it
#     touches, it touches
#   - squeezing a moment before the hand arrives still takes hold, for WINDOW seconds. After that a shut
#     hand takes nothing, so walking into a door with a fist doesn't grab it
#
# Behaviours never read the squeeze themselves. They listen to a Holdable's `taken` and `released`, or
# call take() and release() to pass a hand from one thing to another.
class_name HandGrabber   # XR Tools already has a class called Grabber
extends Node

const TAKE := 0.6   # squeeze this hard to take something...
const KEEP := 0.4   # ...and stay above this to keep it, so a hand resting near the edge doesn't flutter
const WINDOW := 0.5 # seconds a squeeze keeps trying to take something

var hands: Array[XRController3D] = []
var holding := {}                           # hand -> {thing: Holdable, anchor: Node3D or null}
var squeeze: Callable = Hands.squeezing     # (hand, threshold) -> bool. Tests swap in a fake
var _was := {}                              # hand -> was squeezing last frame
var _until := {}                            # hand -> when its squeeze stops trying (on _clock)
var _clock := 0.0


func _process(dt: float) -> void:
	_clock += dt
	for c in hands:
		if holding.has(c) and not is_instance_valid(holding[c].thing):   # the thing was removed while held
			holding.erase(c)
		var on: bool = squeeze.call(c, KEEP if holding.has(c) else TAKE)
		if on and not _was.get(c, false):
			_until[c] = _clock + WINDOW
		if on and not holding.has(c) and _clock < _until.get(c, 0.0):
			take(c, nearest(c))
		elif not on and holding.has(c):
			release(c)
		_was[c] = on


# The nearest thing this hand could take, or null.
func nearest(c: XRController3D) -> Holdable:
	var best: Holdable = null
	var best_distance := INF
	for thing: Holdable in get_tree().get_nodes_in_group(Holdable.GROUP):
		if not thing.can_take(c):
			continue
		var d := Hands.reach(c, thing.reach)
		if d < thing.within and d < best_distance:
			best_distance = d
			best = thing
	return best


func take(c: XRController3D, thing: Holdable) -> void:
	if thing == null:
		return
	release(c)
	if thing.holder:   # taken out of the other hand
		release(thing.holder)
	var anchor: Node3D = null
	if Hands.collision_hand(c):   # no hand model in headless tests
		anchor = Hands.hold_on(c, thing.part, self)
		Hands.buzz(c, 0.3, 0.04)
	holding[c] = {"thing": thing, "anchor": anchor}
	thing.holder = c
	thing.taken.emit(c)


func release(c: XRController3D) -> void:
	if not holding.has(c):
		return
	var h: Dictionary = holding[c]
	holding.erase(c)
	if h.anchor:
		Hands.let_go(c, h.anchor, self)
	h.thing.holder = null
	h.thing.released.emit(c)
