# XR Tools moves the body and carries the tracked origin along with it. The Grabber handles input and
# hand locking, so a rung competes for a hand in exactly the same way as a prop.
#
# Topping out. In VR your legs can't step you up onto a ledge, so the top of a climb used to need an arm
# pulled straight down and then dragged back toward you, and letting go anywhere short of that dropped
# you all the way down. Now, let go of the last hold with your head above a floor just ahead of you, your
# feet no more than MANTLE_RISE under it, and you are lifted onto it in a short eased move: up first,
# then across (a mantle). Let go lower down and you still fall (decision R9).
class_name ClimbMovement
extends XRToolsMovementProvider

const ANCHOR := "climb_anchor"  # tracked controller's original position in the rung frame
const MAX_SPEED := 2.0
const BREAK_DISTANCE := 0.75  # lose a handhold rather than drag the view after tracking loss
const MANTLE_TIME := 0.35     # seconds: quick, and eased at both ends so it reads as a move, not a jolt
const MANTLE_RISE := 0.6      # the most a mantle lifts your feet: the last step a real leg would make
const MANTLE_DROP := 0.3      # the most it lowers them. A floor this near under you is where you drop instead (_start_mantle)
const MANTLE_REACH := 1.0     # how far ahead it looks for somewhere to stand
const MANTLE_TURNS := [0.0, -0.5, 0.5, -1.0, 1.0]   # radians off the way you face: straight on first, then to the sides (you may be looking at a side grip)

var order := 4  # before the turn and walk providers, which pause while a rung is held
var grabber: HandGrabber
var _climbing := false        # a hold was in a hand last step
var _mantle := Vector3.ZERO   # the whole move of a mantle under way...
var _mantle_t := -1.0         # ...and how far into it, in seconds (negative: none)


static func add_rung(part: Node3D) -> void:
	var rung := Holdable.new()
	rung.within = 0.075
	rung.priority = -1  # a loose thing somebody left by a rung still comes first
	rung.taken.connect(func(hand: XRController3D): part.set_meta(ANCHOR, part.to_local(hand.global_position)))
	part.add_child(rung)


# A teleport (Player.spawn) ends a mantle under way: what is left of it would land you somewhere else.
func stop() -> void:
	_climbing = false
	_mantle_t = -1.0
	is_active = false


func physics_movement(dt: float, body: XRToolsPlayerBody, disabled: bool) -> bool:
	if _mantle_t >= 0.0:
		return _mantle_step(dt, body)
	is_active = false
	if disabled or not enabled or grabber == null:
		_climbing = false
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
		var let_go := _climbing
		_climbing = false
		if let_go and _start_mantle(body):
			return _mantle_step(dt, body)
		return false
	_climbing = true
	body.velocity = Vector3.ZERO
	Player.moved_at = Engine.get_physics_frames()   # pulled up the ladder: what the other hand holds comes along (Carried)
	var motion := pull.limit_length(dt * MAX_SPEED)
	var collision := body.move_and_collide(motion)
	if collision:
		body.move_and_collide(collision.get_remainder().slide(collision.get_normal()))
	return true


# Somewhere to stand just ahead: a floor under your eyes and no more than MANTLE_RISE over your feet,
# wide enough that you stand on it and not on its very edge, with room for you on the way there (up
# first, then across, so a railing or a wall in between rules it out). Only while nothing is under you:
# let go of a rail while standing on a floor, or just above one, and you come down where you are.
func _start_mantle(body: XRToolsPlayerBody) -> bool:
	var feet := body.global_position
	var eyes := body.camera_node.global_transform
	var space := body.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = body.collision_mask
	ray.exclude = [body.get_rid()]
	# Any floor under you, as deep as the search below would take you down. Only counting one within a few
	# centimetres let a floor further down pass as "nothing under you": the search then found that same
	# floor a step to one side, and you slid across to it instead of dropping (toward the landing's edge).
	if _floor(space, ray, feet, feet.y + 0.3, feet.y - MANTLE_DROP).is_finite():
		return false
	var face := -eyes.basis.z + eyes.basis.y   # the way your face points, along the floor, even looking down over the edge
	face.y = 0.0
	if face.length() < 0.1:
		return false
	face = face.normalized()
	var back := body.player_radius + 0.1   # the back of where you'd stand is on the floor too
	for turn: float in MANTLE_TURNS:
		var way := face.rotated(Vector3.UP, turn)
		for step in range(3, int(MANTLE_REACH * 10.0) + 1):
			var at := feet + way * (step * 0.1)
			var spot := _floor(space, ray, at, eyes.origin.y, feet.y - MANTLE_DROP)
			if not spot.is_finite() or spot.y - feet.y > MANTLE_RISE:
				continue
			if absf(_floor(space, ray, at - way * back, eyes.origin.y, feet.y - MANTLE_DROP).y - spot.y) > 0.05:
				continue
			var lift := Vector3.UP * (maxf(spot.y - feet.y, 0.0) + 0.03)
			var across := Vector3(spot.x - feet.x, 0.0, spot.z - feet.z)
			if body.test_move(body.global_transform, lift) or body.test_move(body.global_transform.translated(lift), across):
				continue
			_mantle = spot - feet
			_mantle_t = 0.0
			return true
	return false


# The top of a walkable floor straight below `at`, between heights `top` and `bottom`; INF if none.
func _floor(space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D, at: Vector3, top: float, bottom: float) -> Vector3:
	ray.from = Vector3(at.x, top, at.z)
	ray.to = Vector3(at.x, bottom, at.z)
	var hit := space.intersect_ray(ray)
	return hit.position if not hit.is_empty() and hit.normal.y > 0.7 else Vector3.INF


func _mantle_step(dt: float, body: XRToolsPlayerBody) -> bool:
	var before := _mantle_at(_mantle_t / MANTLE_TIME)
	_mantle_t += dt
	var k := minf(_mantle_t / MANTLE_TIME, 1.0)
	body.global_position += _mantle_at(k) - before   # by steps, so your real head still moves you as it goes
	body.velocity = Vector3.ZERO
	is_active = k < 1.0
	if not is_active:
		_mantle_t = -1.0
	return true


# The move starts and stops gently (smoothstep). Within it the rise eases out as the step across eases
# in, so you come up over the edge, not through it. To a floor a little below your feet you go down as
# you go across.
func _mantle_at(k: float) -> Vector3:
	var a := smoothstep(0.0, 1.0, k) * PI / 2.0
	var over := 1.0 - cos(a)
	var up := sin(a) if _mantle.y > 0.0 else over
	return Vector3(_mantle.x * over, _mantle.y * up, _mantle.z * over)
