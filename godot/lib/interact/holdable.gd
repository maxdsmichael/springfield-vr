# Something a hand can take hold of: a door, a knob, a loose thing. The base of every shared interaction
# (docs/interactions.md). It never reads the controller itself: the Grabber decides which hand holds
# what, sets `holder`, and sends the signals. A kind of holdable (a hinge, a carried thing) extends this
# and moves its part in its own _process or _physics_process while `holder` is set.
#
# Add one as a child of the part it moves. Behaviours listen to its signals.
class_name Holdable
extends Node

signal taken(hand: XRController3D)
signal released(hand: XRController3D)
# Something struck it: a thrown thing, a shot. Sent through Holdable.strike.
signal hit(by: Node3D, at: Vector3, speed: float)

const GROUP := "holdables"   # the Grabber looks here
const SMALL := 0.05          # metres: a thing whose box fits in a ball this big is smaller than a hand (small)

var part: Node3D             # what moves, and what the hand you see locks onto. Default: this node's parent
var within := 0.08           # how near a hand must be to take it, metres
var enabled := true
var latchable := false       # true for portable things held in the hand: clicking grip latches them on, trigger holds temporarily
var grip_only := false       # the index trigger never takes it: a steering wheel, where that finger works the pedals
var priority := 0            # where several things are in reach, the highest is taken; then the nearest
var locks_hand := true       # the hand you see locks onto the part. False for what the hand carries along instead (cloth)
var measure: Callable        # optional: a behaviour's own reach, (point) -> metres, used in place of reach()
var allowed: Callable        # optional: a behaviour's own rule, (hand) -> bool, on top of can_take()
var holder: XRController3D   # the hand holding it, or null. Only the Grabber sets this
var _passing := []           # hands you see that hold it, or let go and are not yet clear: they don't push it
var _frame: Node3D          # far_from's ball round what reach() measures to: the node it is in,
var _centre: Vector3        # its middle in that node's space,
var _radius := -1.0         # its radius in metres (-1: not measured yet),
var _scale := 1.0           # and how much that node enlarges, at most: reach() measures in its units
var _resting := false       # its room rests (lib/room_view.gd switches it off): no hand is near it
var _carrier: Holdable      # the loose thing it is on, or null (_find_carrier): looked for when it first rests,
var _carrier_known := false # and again each time it enters the tree
var _watch: RestWatch       # told by the engine when it rests or wakes
static var _awake: Array[Holdable] = []   # every holdable that is not resting, in tree order (awake())
static var _awake_stale := true           # one has come, gone, rested or woken since _awake was made


func _enter_tree() -> void:
	add_to_group(GROUP)
	if part == null:
		part = get_parent() as Node3D
	if _watch == null:   # added inside it, so it is not one of its children for anything else
		_watch = RestWatch.new()
		add_child(_watch, false, INTERNAL_MODE_FRONT)


# RoomView rests a room by switching its holdables off, and a hand is never near a resting one. The
# Grabber looks only at the awake ones (awake()), so the engine says when one rests or wakes. It says
# so to this child, which never works each frame: a _notification on the holdable itself would also be
# called for every physics step of every awake one (over a hundred, in the kitchen).
# One on a loose thing is the exception (_find_carrier).
class RestWatch extends Node:
	func _notification(what: int) -> void:
		match what:
			NOTIFICATION_ENTER_TREE:   # switched off already, itself or through what it is in?
				var h := get_parent() as Holdable
				h._carrier_known = false   # it may have come onto, or off, a loose thing
				var decides: Node = h
				while decides and decides.process_mode == PROCESS_MODE_INHERIT:
					decides = decides.get_parent()
				h._resting = decides != null and decides.process_mode == PROCESS_MODE_DISABLED
				if h._resting:
					h._find_carrier()
				Holdable._awake_stale = true
			NOTIFICATION_EXIT_TREE:
				Holdable._awake_stale = true
			NOTIFICATION_DISABLED:
				var h := get_parent() as Holdable
				h._resting = true
				h._find_carrier()
				Holdable._awake_stale = true
			NOTIFICATION_ENABLED:
				(get_parent() as Holdable)._resting = false
				Holdable._awake_stale = true


# The loose thing it is on, or measures to, if any: a tissue box's tissue, a tape measure's tang, a TV's
# knobs. RoomView rests it with the room that thing came from, wherever the thing has been carried
# since. A thing once moved never rests, so while that thing is awake, so is this one (awake()).
func _find_carrier() -> void:
	if _carrier_known:
		return
	_carrier_known = true
	_carrier = null
	for from: Node in [get_parent()] if part == null or part.is_ancestor_of(self) else [get_parent(), part]:   # most are on their part
		var n := from
		while n:
			var h = n.get_meta("carried") if n.has_meta("carried") else n.get_meta("holdable") if n.has_meta("holdable") else null   # a loose thing's mesh, or a body
			if is_instance_valid(h) and h != self and h is Holdable and h.roams():
				_carrier = h
				return
			n = n.get_parent()


# The holdables a hand may be near: all but those in resting rooms, in the same order as the group. One
# on a loose thing that is awake (_find_carrier) is near it, wherever that thing lies.
# Made again only when one comes, goes, rests or wakes, so looking costs nothing in a far room. It is
# the same list each time: don't add, free, rest or wake a holdable while going through it.
static func awake() -> Array[Holdable]:
	if _awake_stale:
		_awake_stale = false
		_awake.clear()
		var tree := Engine.get_main_loop() as SceneTree
		for thing: Holdable in tree.get_nodes_in_group(GROUP) if tree else []:
			if not thing._resting or (is_instance_valid(thing._carrier) and not thing._carrier._resting):
				_awake.append(thing)
	return _awake


# How far a point in the world is from this thing. The default measures to the box around the part's
# mesh, in the part's own frame, so a turned or moved prop works the same. Override for other shapes.
func reach(point: Vector3) -> float:
	return box_reach(point)


# How far a point is from the box around the part's mesh, whatever reach() a kind uses for taking it.
func box_reach(point: Vector3) -> float:
	var local := part.global_transform.affine_inverse() * point
	var box := (part as MeshInstance3D).mesh.get_aabb() if part is MeshInstance3D else AABB()
	return local.distance_to(local.clamp(box.position, box.end))


# The node and the box that reach() measures to, in that node's own space. far_from uses them.
# A kind that measures to something else overrides these, or far_from itself: a kind that
# overrides reach() must say here what it measures to, or the Grabber may skip it.
func _reach_frame() -> Node3D:
	return part


func _reach_box() -> AABB:
	return (part as MeshInstance3D).mesh.get_aabb() if part is MeshInstance3D else AABB()


# A quick first test for the Grabber, which looks at every awake holdable for each open hand, every
# frame. True when every point within `spread` metres of `point` is surely out of reach: further
# than `within` from everything reach() measures to. It measures to a ball round that box, which costs
# far less than reach(). It never says true for a thing a hand could take, so grabbing is unchanged.
# A behaviour's own `measure` could be anything, so a thing with one is always measured.
func far_from(point: Vector3, spread: float) -> bool:
	if _radius < 0.0:   # measured once: a part's box and scale don't change
		_frame = _reach_frame()
		if _frame == null:
			return false
		var box := _reach_box()
		var s := _frame.global_transform.basis.get_scale().abs()
		_scale = maxf(maxf(s.x, maxf(s.y, s.z)), 1.0)
		_centre = box.get_center()
		_radius = box.size.length() * 0.5 * _scale
	if measure.is_valid():
		return false
	return point.distance_to(_frame.global_transform * _centre) - _radius - spread >= within * _scale


# Smaller than a hand: a pull chain's ball, a lever, a lipstick. A shut hand sweeping past takes such
# a thing too easily, so the Grabber takes it only on a squeeze begun on it, or a blink before.
func small() -> bool:
	if _radius < 0.0:
		far_from(Vector3.ZERO, 0.0)   # measures it
	return _radius >= 0.0 and _radius < SMALL and not measure.is_valid()


# For RoomView (lib/room_view.gd), which draws each room only while it can be seen and lets far rooms
# rest. A kind that can leave its room (a loose thing, a rag) says so with roams(). Then it is drawn
# with the room it lies in now, always drawn while in a hand or on the move, and never rests once
# moved. A kind on a joint or a rail stays in its room and needs none of this.
func roams() -> bool:
	return false


# What is seen of it: the node whose meshes draw it. RoomView asks only a thing that roams.
func seen() -> Node3D:
	return part


# Where it is now, in the world.
func where() -> Vector3:
	return part.global_position


# Where it will be in `seconds`, going as it goes now: a thing in flight wakes the room it is flying into.
func heading(_seconds: float) -> Vector3:
	return where()


# Whether it lies still: not in a hand, and not flying, falling or rolling. RoomView also watches
# where() for a while before it counts a thing as at rest.
func lies_still() -> bool:
	return holder == null


# Whether the thing is within `near` of a point in the world: what the fingers of the hand that
# holds it shut on (lib/finger_wrap.gd), if they cannot shut on what is drawn of it (lib/grip_drawn.gd). The default is
# that same box.
func touches(point: Vector3, near: float) -> bool:
	return reach(point) < near


# The holdable whose body this is (a door's, a loose thing's), or null.
static func of(body: Node) -> Holdable:
	return body.get_meta("holdable") if body and body.has_meta("holdable") else null


# Tell whatever owns a physics body that it was struck: `by` what, where in the world, how fast in
# metres a second. Anything that throws, shoots or swings calls this with the body it touched.
#   - a holdable's body (a door, a loose thing): the holdable sends `hit`
#   - a fixed prop: its behaviour's hit(by, at, speed) is called, if it has one
# Then any button it landed on is knocked home (PushButton.struck): one rule for every button, whatever
# it is on. A button its own prop's hit() has just worked is down already, and is left alone.
# A touch point it landed on is touched (TouchPoints.struck): that is its press, so the hit is not told
# to the prop as well.
static func strike(collider: Node, by: Node3D, at: Vector3, speed: float) -> void:
	TouchPoints.struck(by, at)
	if not TouchPoints.on_point(by):   # a thing on a touch point has pressed it: its knock is not told as well, or that is two presses
		_tell(collider, by, at, speed)
	PushButton.struck(by, at)


static func _tell(collider: Node, by: Node3D, at: Vector3, speed: float) -> void:
	if collider.has_meta("holdable"):
		var h: Holdable = collider.get_meta("holdable")
		h.hit.emit(by, at, speed)
		var seen := h.seen()
		if seen and seen.has_meta("behaviour"):
			var behaviour: Node = seen.get_meta("behaviour")
			if behaviour.has_method("hit"):
				behaviour.hit(by, at, speed)
		return
	var prop: Node = collider.get_meta("prop") if collider.has_meta("prop") else null
	while prop:   # a part passes it up to its prop
		if prop.has_meta("behaviour"):
			var behaviour: Node = prop.get_meta("behaviour")
			if behaviour.has_method("hit"):
				behaviour.hit(by, at, speed)
			return
		prop = prop.get_parent()


# Where the hand you see sits on this thing when it takes it, given where the hand is now. Loose
# things put it on their outside (a cup is held, not worn). The default: just where it is.
func grip_at(hand: Transform3D) -> Transform3D:
	return hand


# The hand you see is locked onto the thing it holds, so it must not also push it: a kind whose body
# hands can push (a door, a leaf) calls this when taken...
func let_pass(c: XRController3D, body: PhysicsBody3D) -> void:
	var seen := Hands.collision_hand(c)
	if seen and not seen in _passing:
		_passing.append(seen)
		body.add_collision_exception_with(seen)
		seen.add_collision_exception_with(body)


# ...and this every physics step. A hand that has let go is still touching the thing: it goes on
# passing through until it is clear, or drawing the hand back would drag the thing with it. Clear means
# clear of the whole part, not only of where it is taken (a door is taken by its knobs).
func clear_passed(body: PhysicsBody3D) -> void:
	for i in range(_passing.size() - 1, -1, -1):   # backwards, so one let out doesn't skip the next, and no copy every step
		var seen: XRToolsCollisionHand = _passing[i]
		var c := seen.get_parent() as XRController3D
		if c != holder and box_reach(seen.global_position) > 0.08 and box_reach(c.global_position) > 0.08:
			_passing.remove_at(i)
			body.remove_collision_exception_with(seen)
			seen.remove_collision_exception_with(body)


# "Tidy the room" in the menu: back to where it started. Each kind says how.
func tidy() -> void:
	pass


# May this hand take it now? A kind of holdable overrides this; a behaviour sets `allowed` for rules
# of its own ("only while the lid is up").
func can_take(_hand: XRController3D) -> bool:
	return holder == null


# What the Grabber asks: reach and rules, with the behaviour's own in place.
func distance(point: Vector3) -> float:
	return measure.call(point) if measure.is_valid() else reach(point)


# How near the nearest of a hand's reach points (Hands.reach_points) comes to it: what the Grabber
# measures. The same as Hands.reach with distance(). A kind that can measure all the points in one go
# for less (cloth: one pass over its net) overrides this.
func reach_from(points: Array) -> float:
	var nearest := INF
	for p: Vector3 in points:
		nearest = minf(nearest, distance(p))
	return nearest


func takeable(hand: XRController3D) -> bool:
	return enabled and can_take(hand) and (not allowed.is_valid() or allowed.call(hand))


func can_latch() -> bool:
	return latchable


# Latched by a squeeze that opens after `_held_for` seconds: does it stay in the resting hand? A kind
# may say no and be let go: a wheel rests in the hand after a tap, not after a turn.
func keeps_latched(_held_for: float) -> bool:
	return true


# The click that frees the hand resting on this: what else it takes with the same squeeze, or null.
func yields_to(_c: XRController3D) -> Holdable:
	return null
