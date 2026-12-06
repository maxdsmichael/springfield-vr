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
# Something struck it: a thrown thing, a shot. Reserved here so every holdable has the same name for it;
# what sends it arrives with the first thing that can be thrown (docs/interactions.md).
@warning_ignore("unused_signal")
signal hit(by: Node3D, at: Vector3, speed: float)

const GROUP := "holdables"   # the Grabber looks here

var part: Node3D             # what moves, and what the hand you see locks onto. Default: this node's parent
var within := 0.08           # how near a hand must be to take it, metres
var enabled := true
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


# "Tidy the room" in the menu: back to where it started. Each kind says how.
func tidy() -> void:
	pass


# May this hand take it now? Override to add rules ("only while the lid is up").
func can_take(_hand: XRController3D) -> bool:
	return enabled and holder == null
