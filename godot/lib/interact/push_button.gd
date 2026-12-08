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
const LEVER_TRAVEL := 0.03   # metres: a button travelling at least this far is a lever or pull chain, so a hand can pinch and pull it too
const RETURN_SPEED := 1.4    # metres a second: how fast a let-go button springs back out (smooth, never a 1-frame snap)
const POINT_START := 0.17    # knuckle this near a button: the finger starts to come out
const POINT_FULL := 0.11     # and this near: fully pointing
const POINT_SPEED := 5.0     # how fast the finger comes out (full pose in a fifth of a second)

static var hands: Array[XRController3D] = []   # main.gd sets these two
static var grabber: HandGrabber                # a hand that holds something doesn't point
static var _pointing := {}                     # hand -> how far its finger has come out to point, 0 to 1
static var _pose_owner := RefCounted.new()
static var _fingers_frame := -1
static var fake_tips := []                     # tests: [[real fingertip, seen fingertip], ...] in place of hands
static var _tips := []                         # this frame's fingertips, worked out once for every button (tips())
static var _tips_frame := -1

var part: Node3D             # what goes in. Default: this node's parent
var travel := 0.012          # metres it goes in
var radius := 0.03           # metres: how near its middle a fingertip must be. `build` sets it from the part's size
var stays := false           # held in, until its behaviour lets it out
var down := false            # pushed home and not yet let up
var depth := 0.0             # how far in it is now, metres
var grip: Holdable           # on a long-travel lever or chain: lets a pinched hand pull it down instead of grabbing the whole appliance
var _grip_from := 0.0        # where the pinching hand started along `_into`
var _grip_depth := 0.0       # how far in the lever already was when pinched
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
		radius = clampf(across * 0.85, 0.02, 0.05)
	if travel >= LEVER_TRAVEL:
		grip = Holdable.new()
		grip.part = part
		grip.within = 0.048
		grip.priority = 2   # right on the lever: pull the lever, not the toaster round it
		grip.taken.connect(func(c: XRController3D):
			_into = ((part.get_parent() as Node3D).global_basis * _push).normalized()
			_grip_from = c.global_position.dot(_into)
			_grip_depth = depth)
		part.add_child(grip)
	add_to_group(GROUP)


func _out_at() -> Vector3:   # where its middle is when out, in the world
	return (part.get_parent() as Node3D).global_transform * _rest


# Pushed home without a finger: by a thrown thing, or a test.
func press(hand: XRController3D = null) -> void:
	down = true
	pressed.emit(hand)


# The fingertips that can press things this frame: [real fingertip, seen fingertip, who], where who is
# the hand, or "test 0", "test 1"... for a test's fingertips (fake_tips). Worked out once a frame and
# shared by every button and touch point (lib/touch_points.gd), instead of each one asking the hands.
static func tips() -> Array:
	var frame := Engine.get_process_frames()
	if frame != _tips_frame:
		_tips_frame = frame
		_tips = []
		for i in fake_tips.size():
			_tips.append([fake_tips[i][0], fake_tips[i][1], "test %d" % i])
		for c in hands:
			if is_instance_valid(c) and c.get_has_tracking_data():
				_tips.append([Hands.fingertip(c), Hands.seen_bone(c, "Index_Tip"), c])
	return _tips


func _process(dt: float) -> void:
	var frame := Engine.get_process_frames()
	if _fingers_frame != frame:   # once a frame, by whichever button goes first: buttons in a resting room don't run
		_fingers_frame = frame
		_point_fingers(dt)
	var out := _out_at()
	var all := tips()
	if travel >= LEVER_TRAVEL:   # a long lever (a toaster's) also feels a thumb pushing it down
		all = all.duplicate()
		for c in hands:
			if is_instance_valid(c) and c.get_has_tracking_data():
				all.append([Hands.real_bone(c, "Thumb_Tip"), Hands.seen_bone(c, "Thumb_Tip"), c])
	var rest_depth := travel * HELD_IN if stays else 0.0
	var held_by: XRController3D = grip.holder if grip else null
	# Nothing near and nothing to do: most buttons, most frames. A fingertip further than this can't press it.
	if held_by == null and is_equal_approx(depth, rest_depth) and not down:
		var near := radius + travel + absf(_face) + REACH + 0.05
		if not all.any(func(t: Array) -> bool: return (t[0] as Vector3).distance_squared_to(out) < near * near):
			return
	_into = ((part.get_parent() as Node3D).global_basis * _push).normalized()
	var deepest := 0.0
	var presser: XRController3D
	if held_by:
		deepest = clampf(_grip_depth + (held_by.global_position.dot(_into) - _grip_from), 0.0, travel)
		presser = held_by
	else:
		# Once a long lever has started moving down, forgive a little sideways drift so the finger doesn't slip off mid-stroke.
		var keep := radius + (travel * 0.75 if depth > 0.002 and travel >= LEVER_TRAVEL else 0.0)
		var max_reach := REACH + travel
		for t: Array in all:
			var c: XRController3D = t[2] if t[2] is XRController3D else null
			var tip: Vector3 = t[0] - out
			var along := tip.dot(-_into)   # how far in front of its middle the real fingertip is
			if (tip + _into * along).length() > keep:
				continue
			var seen: float = (t[1] - out).dot(-_into)
			# Measure how far the seen fingertip sits off the resting face only before the button moves, so depth never feeds back into _gap.
			if depth < 0.002 and seen - along > 0.002:
				_gap = lerpf(_gap, clampf(seen - _face, 0.0, 0.02), 0.25)
			var d := _face - along + _gap
			if d > deepest and d < max_reach:
				deepest = d
				presser = c
	deepest = minf(deepest, travel)
	var target := maxf(deepest, rest_depth)
	depth = target if target >= depth else move_toward(depth, target, dt * RETURN_SPEED)
	part.position = _rest + _push * depth
	if deepest >= travel * HOME and not down:
		if presser:
			Haptics.clack(presser, 0.65)
		press(presser)
	elif depth < travel * CLEAR and down:
		down = false
		if presser:
			Haptics.tick(presser, 0.16, 210.0)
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
