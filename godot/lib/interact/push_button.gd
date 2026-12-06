# A button you push in with a fingertip: the TV's ON and OFF, the record player's four, a toaster's lever.
#
# How it feels: a hand coming near points its index finger by itself. The button is solid to the hand
# you see, so the finger rests on its face; the button goes in by as far as your real finger pushes
# past that. Nothing happens until it is nearly all the way in: brushing it does nothing. It clicks
# once, and must come most of the way back out before it can click again.
#
# A room spec switches one on by giving a moving part a "button" (docs/room-spec.md). The behaviour
# listens to `pressed`. For a button that stays in (the TV's ON, a toaster's lever), the behaviour
# sets `stays` while it should be held in.
#
# It is not something a hand holds, so it is not a Holdable: the Grabber never sees it.
class_name PushButton
extends Node

signal pressed(hand: XRController3D)   # pushed home. `hand` is null when a thrown thing did it
signal let_up                          # back out far enough to be pressed again

const GROUP := "buttons"
const HOME := 0.8            # pushed this much of its travel, it clicks...
const CLEAR := 0.3           # ...and must come back out to this much before it can click again
const HELD_IN := 0.85        # how far in a button that stays in sits
const REACH := 0.07          # metres: a fingertip further in than this is behind or inside the thing, not pressing
const POINT_START := 0.17    # knuckle this near a button: the finger starts to come out
const POINT_FULL := 0.11     # and this near: fully pointing
const POINT_SPEED := 5.0     # how fast the finger comes out (full pose in a fifth of a second)

static var hands: Array[XRController3D] = []   # main.gd sets these two
static var grabber: HandGrabber                # a hand that holds something doesn't point
static var _pointing := {}                     # hand -> how far its finger has come out to point, 0 to 1
static var _pose_owner := RefCounted.new()
static var fake_tips := []                     # tests: [[real fingertip, seen fingertip], ...] in place of hands

var part: Node3D             # what goes in. Default: this node's parent
var travel := 0.012          # metres it goes in
var radius := 0.03           # metres: how near its middle a fingertip must be. `build` sets it from the part's size
var stays := false           # held in, until its behaviour lets it out
var down := false            # pushed home and not yet let up
var depth := 0.0             # how far in it is now, metres
var _rest: Vector3           # where the part is when out, in its parent's frame
var _into: Vector3           # the way it goes in, in the world, now
var _push: Vector3           # the same in its parent's frame: the thing it is on may be carried about
var _face := 0.0             # how far its face is from its middle, against `_into`
var _gap := 0.004            # how far the seen fingertip rests from its face


# The button on a part, for a behaviour: PushButton.on(prop.find_child("moving toaster lever")).
static func on(of_part: Node) -> PushButton:
	var found := of_part.find_children("*", "PushButton", false, false) if of_part else []
	assert(not found.is_empty(), "%s has no button: give the part a \"button\" in the room spec" % (of_part.name if of_part else "a missing part"))
	return found[0]


# `into` is the way it is pushed, in the part's parent's frame.
func build(into: Vector3, how_far := 0.012) -> void:
	part = get_parent() as Node3D
	travel = how_far
	_rest = part.position
	_push = into.normalized()
	_into = ((part.get_parent() as Node3D).global_basis * _push).normalized()
	if part is MeshInstance3D:
		var box: AABB = (part as MeshInstance3D).mesh.get_aabb()
		var across := 0.0
		for i in 8:
			var corner := part.basis * box.get_endpoint(i)
			_face = maxf(_face, corner.dot(-_push))
			across = maxf(across, (corner - _push * corner.dot(_push)).length())
		radius = clampf(across * 0.75, 0.02, 0.04)
	add_to_group(GROUP)


func _out_at() -> Vector3:   # where its middle is when out, in the world
	return (part.get_parent() as Node3D).global_transform * _rest


# Pushed home without a finger: by a thrown thing, or a test.
func press(hand: XRController3D = null) -> void:
	down = true
	pressed.emit(hand)


func _process(dt: float) -> void:
	if get_tree().get_first_node_in_group(GROUP) == self:   # once a frame, for every button
		_point_fingers(dt)
	var out := _out_at()
	_into = ((part.get_parent() as Node3D).global_basis * _push).normalized()
	var deepest := 0.0
	var presser: XRController3D
	var tips := fake_tips.duplicate()
	for c in hands:
		if c.get_has_tracking_data():
			tips.append([Hands.fingertip(c), Hands.seen_bone(c, "Index_Tip"), c])
	for t: Array in tips:
		var c: XRController3D = t[2] if t.size() > 2 else null
		var tip: Vector3 = t[0] - out
		var along := tip.dot(-_into)   # how far in front of its middle the real fingertip is
		if (tip + _into * along).length() > radius:
			continue
		var seen: float = (t[1] - out).dot(-_into)
		if seen - along > 0.002:   # the seen hand is held back by the button: learn how far its fingertip rests from the face
			_gap = lerpf(_gap, clampf(seen - (_face - depth), 0.0, 0.02), 0.3)
		var d := _face - along + _gap
		if d > deepest and d < REACH:
			deepest = d
			presser = c
	deepest = minf(deepest, travel)
	depth = maxf(deepest, travel * HELD_IN if stays else 0.0)
	part.position = _rest + _push * depth
	if deepest >= travel * HOME and not down:
		if presser:
			Hands.buzz(presser, 0.6, 0.05)
		press(presser)
	elif deepest < travel * CLEAR and down:
		down = false
		let_up.emit()


# The finger comes out the way a real one does: starting when the knuckle is near a button, fully
# pointing a little nearer, blending from the hand's own shape, never faster than a real finger moves.
func _point_fingers(dt: float) -> void:
	var buttons := get_tree().get_nodes_in_group(GROUP)
	for c in hands:
		var want := 0.0
		if c.get_has_tracking_data() and Hands.model(c) and not (grabber and grabber.holding.has(c)):
			var knuckle := Hands.real_bone(c, "Index_Proximal")
			var nearest := INF
			for b: PushButton in buttons:
				nearest = minf(nearest, knuckle.distance_to(b._out_at()))
			want = clampf((POINT_START - nearest) / (POINT_START - POINT_FULL), 0.0, 1.0)
		var was: float = _pointing.get(c, 0.0)
		var now := move_toward(was, want, dt * POINT_SPEED)
		_pointing[c] = now
		if now > 0.0 and was == 0.0:
			Hands.set_pose(c, _pose_owner, "Sign 1", "Grip 5")
		if now > 0.0:
			Hands.model(c).force_grip_trigger(maxf(c.get_float("grip"), now), 0.0)
		elif was > 0.0:
			Hands.model(c).force_grip_trigger()
			Hands.clear_pose(c, _pose_owner)
