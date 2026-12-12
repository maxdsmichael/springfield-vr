# XR Tools moves the body and carries the tracked origin along with it. The Grabber handles input and
# hand locking, so a rung competes for a hand in exactly the same way as a prop.
class_name ClimbMovement
extends XRToolsMovementProvider

const ANCHOR := "climb_anchor"  # tracked controller's original position in the rung frame
const MAX_SPEED := 2.0
const BREAK_DISTANCE := 0.75  # lose a handhold rather than drag the view after tracking loss

var order := 4  # before the turn and walk providers, which pause while a rung is held
var grabber: HandGrabber


static func add_rung(part: Node3D) -> void:
	var rung := Holdable.new()
	rung.within = 0.075
	rung.priority = -1  # a loose thing somebody left by a rung still comes first
	rung.taken.connect(func(hand: XRController3D): part.set_meta(ANCHOR, part.to_local(hand.global_position)))
	part.add_child(rung)


func physics_movement(dt: float, body: XRToolsPlayerBody, disabled: bool) -> bool:
	is_active = false
	if disabled or not enabled or grabber == null:
		return false
	var pull := Vector3.ZERO
	# The Grabber inserts a hand when it takes something. The most recent rung leads.
	for hand: XRController3D in grabber.holding.keys():
		var rung: Holdable = grabber.holding[hand].thing
		if not is_instance_valid(rung) or not rung.part.has_meta(ANCHOR):
			continue
		var offset := rung.part.to_global(rung.part.get_meta(ANCHOR)) - hand.global_position
		if offset.length() > BREAK_DISTANCE:
			grabber.release(hand)
			continue
		pull = offset
		is_active = true
	if not is_active:
		return false
	body.velocity = Vector3.ZERO
	Player.moved_at = Engine.get_physics_frames()   # pulled up the ladder: what the other hand holds comes along (Carried)
	var motion := pull.limit_length(dt * MAX_SPEED)
	var collision := body.move_and_collide(motion)
	if collision:
		body.move_and_collide(collision.get_remainder().slide(collision.get_normal()))
	return true
