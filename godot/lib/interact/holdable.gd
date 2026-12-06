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

var part: Node3D             # what moves, and what the hand you see locks onto. Default: this node's parent
var within := 0.08           # how near a hand must be to take it, metres
var enabled := true
var priority := 0            # where several things are in reach, the highest is taken; then the nearest
var locks_hand := true       # the hand you see locks onto the part. False for what the hand carries along instead (cloth)
var measure: Callable        # optional: a behaviour's own reach, (point) -> metres, used in place of reach()
var allowed: Callable        # optional: a behaviour's own rule, (hand) -> bool, on top of can_take()
var holder: XRController3D   # the hand holding it, or null. Only the Grabber sets this


func _enter_tree() -> void:
	add_to_group(GROUP)
	if part == null:
		part = get_parent() as Node3D


# How far a point in the world is from this thing. The default measures to the box around the part's
# mesh, in the part's own frame, so a turned or moved prop works the same. Override for other shapes.
func reach(point: Vector3) -> float:
	var local := part.global_transform.affine_inverse() * point
	var box := (part as MeshInstance3D).mesh.get_aabb() if part is MeshInstance3D else AABB()
	return local.distance_to(local.clamp(box.position, box.end))


# Tell whatever owns a physics body that it was struck: `by` what, where in the world, how fast in
# metres a second. Anything that throws, shoots or swings calls this with the body it touched.
#   - a holdable's body (a door, a loose thing): the holdable sends `hit`
#   - a fixed prop: its behaviour's hit(by, at, speed) is called, if it has one
static func strike(collider: Node, by: Node3D, at: Vector3, speed: float) -> void:
	if collider.has_meta("holdable"):
		collider.get_meta("holdable").hit.emit(by, at, speed)
		return
	var prop: Node = collider.get_meta("prop") if collider.has_meta("prop") else null
	while prop:   # a part passes it up to its prop
		if prop.has_meta("behaviour"):
			var behaviour: Node = prop.get_meta("behaviour")
			if behaviour.has_method("hit"):
				behaviour.hit(by, at, speed)
			return
		prop = prop.get_parent()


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


func takeable(hand: XRController3D) -> bool:
	return enabled and can_take(hand) and (not allowed.is_valid() or allowed.call(hand))
