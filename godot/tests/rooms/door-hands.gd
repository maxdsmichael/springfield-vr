# Not a room: a few doors and hinged parts of the house, pushed and pulled with the player's real hands
# (the hands you see, XR Tools' collision hands), the way a person does it. Run by tests/test_house.gd
# with the room tests, or alone with `--room door-hands`.
#
# What it looks for is what a player feels as a door "glitching into the hand":
#   - let go, a door never turns faster than the hand was moving it (plus a little)
#   - a door doesn't come back and slam into the hand that has just let it go
#   - the hand you see takes a knob where the knob is, not 10 cm short of it
#   - the hand you see never jumps through a shut door
#   - a door pulled toward where you stand doesn't shove you
#   - ...but a body on the floor below, under its swing, doesn't stop it
# Each part is taken through the cases that make sense for it: a door is pushed and pulled from both
# sides, a cupboard or a lid only pulled open and pushed shut.
extends RefCounted

const CASES := [   # part, room
	["upstairs hall door", "lisas-room"],
	["moving basement door", "kitchen-hallway"],
	["moving fridge door", "kitchen"],
	["moving cabinet door", "bathroom"],
	["moving toy box lid", "rumpus-room"],   # not Bart's: his lid falls shut by itself (toy_chest.gd)
]
const SLACK := 0.6   # radians a second: how much faster than the hand a door may turn, let go
const STRETCH := 1.25

var t: Node
var c: XRController3D       # the hand doing it: the left
var seen: XRToolsCollisionHand
var h: Hinge
var watch: Watch
var label := ""


# Watches the door and the hand every physics step.
class Watch extends Node:
	var h: Hinge
	var c: XRController3D
	var fastest_free := 0.0    # radians a second: the fastest the door turned while no hand held it
	var fastest_hand := 0.0    # radians a second: the fastest any part of the hand went round the hinge
	var _was := {}             # where each part of the hand was round the hinge last step

	func reset() -> void:
		fastest_free = 0.0
		fastest_hand = 0.0
		_was.clear()

	# The hand's own middle, and the balls it pushes with (the palm, knuckles and fingers), on your real hand.
	func _parts() -> Dictionary:
		var at := {c: c.global_position}
		for ball in Hands.collision_hand(c).get_children():
			if ball is Pusher:
				at[ball] = h._real(ball)
		return at

	func _physics_process(dt: float) -> void:
		if h == null:
			return
		var now := _parts()
		for part in now:
			var turn: float = h._turn_of(now[part])
			if _was.has(part):
				fastest_hand = maxf(fastest_hand, absf(wrapf(turn - _was[part], -PI, PI)) / dt)
			_was[part] = turn
		if h.holder == null and not h.body.freeze:
			fastest_free = maxf(fastest_free, absf(h.body.angular_velocity.dot(h._axis)))


func run(tt: Node) -> void:
	t = tt
	c = t.left
	seen = Hands.collision_hand(c)
	t.check("the test hands are the player's real hands", seen != null)
	if seen == null:
		return
	watch = Watch.new()
	watch.c = c
	watch.process_physics_priority = 100   # after the door has had its say
	t.add_child(watch)
	for case in CASES:
		h = t._holdable(case[0], case[1])
		t.check("%s has a hinged %s" % [case[1], case[0]], h != null)
		if h == null:
			continue
		label = "%s %s" % [case[1], case[0]]
		watch.h = h
		await _stand_clear()
		await _pull_back()
		await _pull_and_slide()
		await _walk_round()
		await _let_go_swinging()
		await _palm_shut()
		if h is Door:
			await _push_and_draw_back()
			await _palm_push()
			await _past_the_stop()
			await _palm_into_shut()
			await _body_in_the_way()
			await _body_below()
		await _reset()
	watch.queue_free()
	c.global_basis = Basis.IDENTITY
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
	await t._frames(5)


# Pulled toward you by the knob, straight back (as arms do), then let go with the hand held still.
func _pull_back() -> void:
	var s := _pull_side()
	await _take(s)
	await t._go(c, _grab(s) + _out(s) * 0.4, 30)
	await t._frames(5)
	var got := h.angle()
	watch.reset()
	await t._grip(c, false)
	await t._frames(60)
	t.check("%s: pulled straight back it follows the hand (%.0f degrees)" % [label, rad_to_deg(got)], rad_to_deg(got) > 12)
	_no_fling("pulled back and let go")
	t.check("%s: let go beside a still hand, it stays put (%.0f to %.0f degrees)" % [label, rad_to_deg(got), rad_to_deg(h.angle())], absf(h.angle() - got) < deg_to_rad(8))
	await _away(s)


# Held by the knob while the hand slides 40 cm along it toward the hinge, then let go. The hand you
# see stays on the knob, so it is far from your real hand when it lets go.
func _pull_and_slide() -> void:
	var s := _pull_side()
	await _take(s)
	await t._go(c, _grab(s) + _to_hinge() * 0.4 + _out(s) * 0.08, 30)
	await t._frames(5)
	var got := h.angle()
	watch.reset()
	await t._grip(c, false)
	await t._frames(60)
	_no_fling("held while the hand slid along it, then let go")
	t.check("%s: and it stays where it was (%.0f to %.0f degrees)" % [label, rad_to_deg(got), rad_to_deg(h.angle())], absf(h.angle() - got) < deg_to_rad(8))
	await _away(s)


# Walked round by the knob to 90 degrees (or as far as it goes), let go, the hand drawn back.
func _walk_round() -> void:
	var s := _push_side() if h is Door else _pull_side()
	var to := minf(90.0, rad_to_deg(h.high) - 8.0)
	await _take(s)
	if h is Door:
		var how: String = Hands.fingers(c).get("_drawn").what
		var off := _off_knob(s, _pinch_point() if how in ["pinch", "tips"] else _grip_point())
		t.check("%s: the hand you see takes the knob where the knob is (%s, %.3f m off)" % [label, how, off], off < 0.04)
	var start := c.global_position
	var held := _grip_point()
	var worst := 0.0
	for i in 60:
		c.global_position = _round(start, deg_to_rad(to) * (i + 1) / 60.0)
		await t.get_tree().physics_frame
		worst = maxf(worst, _grip_point().distance_to(_round(held, h.angle())))
	await t._frames(10)
	t.check("%s: walked round to %.0f degrees, it is at %.0f" % [label, to, rad_to_deg(h.angle())], absf(rad_to_deg(h.angle()) - to) < 6)
	t.check("%s: and the hand you see stays on it all the way (at most %.3f m off)" % [label, worst], worst < 0.05)
	var got := h.angle()
	watch.reset()
	await t._grip(c, false)
	await t._go(c, c.global_position + _out_now(s) * 0.35, 20)
	await t._frames(30)
	_no_fling("walked round and let go")
	t.check("%s: let go and the hand drawn back, it stays there (%.0f to %.0f degrees)" % [label, rad_to_deg(got), rad_to_deg(h.angle())], absf(h.angle() - got) < deg_to_rad(8))
	await _away(s)


# Swung open fast and let go while it is still moving; the hand carries on a little and stops.
func _let_go_swinging() -> void:
	var s := _push_side() if h is Door else _pull_side()
	var to := minf(80.0, rad_to_deg(h.high) - 15.0)
	await _take(s)
	var start := c.global_position
	for i in 20:
		c.global_position = _round(start, deg_to_rad(to) * (i + 1) / 20.0)
		await t.get_tree().physics_frame
	watch.reset()
	await t._grip(c, false)
	for i in 4:
		c.global_position = _round(start, deg_to_rad(to + 2.0 * (i + 1)))
		await t.get_tree().physics_frame
	await t._frames(60)
	_no_fling("let go swinging")
	t.check("%s: let go swinging, it doesn't come back at the hand (%.0f degrees)" % [label, rad_to_deg(h.angle())], h.angle() > deg_to_rad(to - 12.0))
	await _away(s)


# Standing open, an open hand pushes it shut by its outside face.
func _palm_shut() -> void:
	await _reset()
	h.set_angle(deg_to_rad(minf(60.0, rad_to_deg(h.high) - 10.0)))
	await t._frames(3)
	var s := _pull_side()
	var at := _face_point(s)
	var n := _out_now(s)
	var back := 0.3   # as far out as there is room for a hand (a lid's face, open, leans toward the wall behind it)
	while back > 0.1 and not _room_for_hand(at + n * back):
		back -= 0.04
	await _put(at + n * back, n)
	var before := h.angle()
	watch.reset()
	await t._go(c, at - n * 0.15, 30)
	await t._frames(30)
	t.check("%s: an open hand pushes it toward shut (%.0f to %.0f degrees)" % [label, rad_to_deg(before), rad_to_deg(h.angle())], h.angle() < before - deg_to_rad(10))
	t.check("%s: no faster than the hand (door %.2f, hand %.2f radians a second)" % [label, watch.fastest_free, watch.fastest_hand], watch.fastest_free < watch.fastest_hand * STRETCH + SLACK)
	await t._go(c, c.global_position + n * 0.5, 15)


# Pushed open by the knob on the far side, stopped, let go, the hand drawn back.
func _push_and_draw_back() -> void:
	var s := _push_side()
	await _take(s)
	var start := c.global_position
	for i in 30:
		c.global_position = _round(start, deg_to_rad(60.0) * (i + 1) / 30.0)
		await t.get_tree().physics_frame
	await t._frames(15)
	var got := h.angle()
	watch.reset()
	await t._grip(c, false)
	await t._go(c, c.global_position + _out_now(s) * 0.4, 15)
	await t._frames(30)
	_no_fling("pushed open and let go")
	t.check("%s: pushed open, let go and the hand drawn back, it stays (%.0f to %.0f degrees)" % [label, rad_to_deg(got), rad_to_deg(h.angle())], absf(h.angle() - got) < deg_to_rad(8))
	await _away(s)


# Standing a little open, an open hand pushes its face, as you push a door open walking through.
func _palm_push() -> void:
	await _reset()
	h.set_angle(deg_to_rad(30.0))
	await t._frames(3)
	var s := _push_side()
	var at := _face_point(s)
	var n := _out_now(s)
	await _put(at + n * 0.3, n)
	watch.reset()
	await t._go(c, at - n * 0.25, 40)
	await t._frames(30)
	t.check("%s: an open hand pushes it open (30 to %.0f degrees)" % [label, rad_to_deg(h.angle())], h.angle() > deg_to_rad(40))
	t.check("%s: no faster than the hand (door %.2f, hand %.2f radians a second)" % [label, watch.fastest_free, watch.fastest_hand], watch.fastest_free < watch.fastest_hand * STRETCH + SLACK)
	await t._go(c, c.global_position + n * 0.6, 20)


# Pushed by the knob to its stop while the hand carries on 25 cm, then let go and drawn back.
func _past_the_stop() -> void:
	var s := _push_side()
	await _take(s)
	var start := c.global_position
	for i in 60:
		c.global_position = _round(start, h.high * (i + 1) / 60.0)
		await t.get_tree().physics_frame
	var on := h._axis.cross(c.global_position - h._pivot).normalized()
	await t._go(c, c.global_position + on * 0.25, 20)
	var got := h.angle()
	watch.reset()
	await t._grip(c, false)
	await t._go(c, c.global_position + _out_now(s) * 0.4, 20)
	await t._frames(40)
	_no_fling("pushed past its stop and let go")
	t.check("%s: pushed past its stop, let go and drawn back, it stays open (%.0f to %.0f degrees)" % [label, rad_to_deg(got), rad_to_deg(h.angle())], h.angle() > got - deg_to_rad(15))
	await _away(s)


# Shut, an open hand pushes 35 cm into it: the hand you see stops at it and stays on your side.
func _palm_into_shut() -> void:
	await _reset()
	var s := _push_side()
	var n := _out(s)
	var at := _mid() + n * _half() + Vector3(0, 0.1, 0)
	await _put(at + n * 0.3, n)
	var through := 0
	for i in 30:
		c.global_position = (at + n * 0.3).lerp(at - n * 0.35, (i + 1) / 30.0)
		await t.get_tree().physics_frame
		if (seen.global_position - _mid()).dot(n) < 0.0:
			through += 1
	await t._frames(20)
	t.check("%s: an open hand doesn't open it shut (%.1f degrees)" % [label, rad_to_deg(h.angle())], absf(h.angle()) < 0.01 and h.body.freeze)
	t.check("%s: and the hand you see stays on your side of it (%d steps through)" % [label, through], through == 0 and (seen.global_position - _mid()).dot(n) > 0.0)
	await t._go(c, at + n * 0.5, 20)


# You stand in its swing, 55 cm in front of the knob, and pull it toward you: it stops at you, and you
# are not shoved.
func _body_in_the_way() -> void:
	await _reset()
	var s := _pull_side()
	var knob := _grab(s)
	var n := _out(s)
	var body: Node3D = t.app.player.body
	var spot := knob + n * 0.55 + _to_hinge() * 0.1
	var leaf := h.part.global_transform * _box()
	if absf(_floor_under(spot) - leaf.position.y) > 0.1:   # no floor to stand on there (down the basement stairs)
		print("%s: nowhere to stand in its swing, so no pull into you" % label)
		return
	await _stand(spot)
	var was := body.global_position
	await _take(s)
	var start := c.global_position
	for i in 40:
		c.global_position = _round(start, deg_to_rad(70.0) * (i + 1) / 40.0)
		await t.get_tree().physics_frame
	await t._frames(15)
	var moved := Vector2(body.global_position.x - was.x, body.global_position.z - was.z).length()
	t.check("%s: pulled toward where you stand, it doesn't shove you (%.3f m)" % [label, moved], moved < 0.03)
	await t._grip(c, false)
	await _away(s)
	await _stand_clear()


# An upstairs door, with the body on the floor below, right under where it swings: it opens with the
# hand. The body is only in the way on the door's own floor.
func _body_below() -> void:
	var s := _pull_side()
	var spot := _grab(s) + _out(s) * 0.55 + _to_hinge() * 0.1
	var leaf := h.part.global_transform * _box()
	var under := Vector3(spot.x, leaf.position.y - 0.2, spot.z)
	if _floor_under(under) > leaf.position.y - 2.0:   # no floor a storey down
		return
	await _stand(under)
	await _take(s)
	var start := c.global_position
	for i in 40:
		c.global_position = _round(start, deg_to_rad(70.0) * (i + 1) / 40.0)
		await t.get_tree().physics_frame
	await t._frames(15)
	t.check("%s: with the body on the floor below, under its swing, it still opens with the hand (%.0f degrees)" % [label, rad_to_deg(absf(h.angle()))],
			absf(rad_to_deg(absf(h.angle())) - 70.0) < 5.0)
	await t._grip(c, false)
	await _away(s)
	await _stand_clear()


# ---- helpers ----

func _no_fling(what: String) -> void:
	t.check("%s: %s, it turns no faster than the hand did (door %.2f, hand %.2f radians a second)" % [label, what, watch.fastest_free, watch.fastest_hand],
			watch.fastest_free < watch.fastest_hand * STRETCH + SLACK)


# The hand is put there at once, facing into the face `n` points out of. So is the hand you see, which
# would otherwise stay behind a shut door the real hand went through.
func _put(at: Vector3, n: Vector3) -> void:
	c.global_basis = Basis.looking_at(-n, _up(n))
	c.global_position = at
	seen.global_transform = c.global_transform
	h._balls.clear()   # as if it came from far away: a hand that jumps across a door pushes nothing until it has gone
	await t._frames(15)


func _room_for_hand(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = SphereShape3D.new()
	q.shape.radius = 0.1
	q.transform = Transform3D(Basis.IDENTITY, p)
	q.collision_mask = Layers.HAND_WORLD
	return t.app.player.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# Shut, the hand comes at the grab point from 30 cm out of its face, and squeezes.
func _take(s: float) -> void:
	await _reset()
	var at := _grab(s)
	var n := _out(s)
	await _put(at + n * 0.3, n)
	await t._go(c, at, 15)
	await t._grip(c, true)
	t.check("%s: a hand takes it" % label, h.holder == c)


func _away(s: float) -> void:
	await t._grip(c, false)
	await t._go(c, c.global_position + _out_now(s) * 0.5, 15)


func _reset() -> void:
	t.app.grabber.release_all()
	t.squeezing[c] = false
	await t._frames(2)
	h.set_angle(0.0)
	await t._frames(3)


# The body stands 1.2 m out from one face or the other, out of the door's way: on whichever side has
# the higher floor (not down the basement stairs).
func _stand_clear() -> void:
	var best := Vector3.ZERO
	var best_floor := -INF
	for s: float in [1.0, -1.0]:
		var p := _grab(s) + _out(s) * 1.2
		var hit := _floor_under(p)
		if hit > best_floor:
			best_floor = hit
			best = p
	await _stand(best)


func _floor_under(p: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = t.app.player.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 3.0, Layers.WORLD))
	return hit.position.y if hit else -INF


# The body stands on the floor under a point.
func _stand(p: Vector3) -> void:
	var space: PhysicsDirectSpaceState3D = t.app.player.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 3.0, Layers.WORLD))
	var feet: Vector3 = hit.position if hit else p - Vector3(0, 1.0, 0)
	t.app.player.spawn(feet, 0.0)
	await t._frames(10)


func _box() -> AABB:
	return (h.part as MeshInstance3D).mesh.get_aabb()


func _thin() -> int:
	var b := _box()
	return 0 if b.size.x <= b.size.y and b.size.x <= b.size.z else (1 if b.size.y <= b.size.z else 2)


func _half() -> float:
	return _box().size[_thin()] * 0.5


func _mid() -> Vector3:
	return h.part.global_transform * _box().get_center()


# Out of the face on side `s` (+1 or -1), as the part stands now.
func _out_now(s: float) -> Vector3:
	return h.part.global_basis[_thin()].normalized() * s


func _out(s: float) -> Vector3:
	return _out_now(s)


# The face that comes toward you as it opens.
func _pull_side() -> float:
	var opening := h._axis.cross(_mid() - h._pivot)
	return signf(opening.dot(h.part.global_basis[_thin()]))


func _push_side() -> float:
	return -_pull_side()


# Along the face, from its free edge toward the hinge.
func _to_hinge() -> Vector3:
	var d := h._pivot - _mid()
	d -= h._axis * d.dot(h._axis)
	d -= _out(1.0) * d.dot(_out(1.0))
	return d.normalized()


# Where a hand takes it from side `s`: a door's knob on that face, or the free edge of anything else.
func _grab(s: float) -> Vector3:
	if h is Door:
		for k: Node3D in (h as Door).knobs:
			if (k.global_position - _mid()).dot(_out(s)) > 0.0:
				return k.global_position
	return _mid() - _to_hinge() * (_edge_distance() - 0.04) + _out(s) * (_half() + 0.02)


# How far a point is from the box round the knob on that face.
func _off_knob(s: float, p: Vector3) -> float:
	var least := INF
	for k: MeshInstance3D in (h as Door).knobs:
		if (k.global_position - _mid()).dot(_out(s)) > 0.0:
			var box := k.mesh.get_aabb()
			var at := k.global_transform.affine_inverse() * p
			least = minf(least, (k.global_transform * at.clamp(box.position, box.end)).distance_to(p))
	return least


func _edge_distance() -> float:
	var b := _box()
	var local_to_hinge := h.part.global_basis.inverse() * _to_hinge()
	var most := 0.0
	for i in 3:
		most = maxf(most, absf(local_to_hinge[i]) * b.size[i] * 0.5)
	return most


# A point on the face on side `s`, two thirds of the way out from the hinge, as the part stands now.
func _face_point(s: float) -> Vector3:
	return _mid() - _to_hinge() * _edge_distance() * 0.3 + _out_now(s) * _half()


# Where the hand that started at `start` (with the part shut) is, swung round with it to `radians`.
func _round(start: Vector3, radians: float) -> Vector3:
	return h._pivot + Basis(h._axis, radians) * (start - h._pivot)


# Where the hand you see holds things: against its palm.
func _grip_point() -> Vector3:
	return seen.global_transform * Hands.GRIP


# And where it holds a knob that it pinches: between the tips of the thumb and the first finger.
func _pinch_point() -> Vector3:
	return (seen.find_child("Thumb_Tip*", true, false).global_position + seen.find_child("Index_Tip*", true, false).global_position) * 0.5


func _up(n: Vector3) -> Vector3:
	return Vector3.UP if absf(n.y) < 0.9 else Vector3.FORWARD
