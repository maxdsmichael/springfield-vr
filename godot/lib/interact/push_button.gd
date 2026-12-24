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
# Anything can press it (the rule for everything pressable). A fingertip does, and so does the real
# shape of any loose thing: a button reads what is on its face, never who or what it is.
#   - a thing in your hand rests on the face, and the button goes in by as far as your hand pushes on
#     past where the thing stopped, just as it does for a finger
#   - a thing that strikes it (thrown, dropped, swung) knocks it home for a moment (struck)
#   - a press comes at the face from in front. A fingertip that slides in from the side below the
#     level of the face, or comes up from behind, moves nothing until it has been out in front
#   - the hand that holds a thing doesn't press that thing's own buttons: the other hand does (a remote).
#     Nor does a hand that is taking the thing: a fingertip that lands on one of its buttons as the hand
#     closes on it, or that was lying on one when the thing was passed to the other hand, presses nothing.
#     So a click by a fingertip on such a button is told a moment later (TAKE_WAIT), and dropped if that
#     hand has shut on the thing by then
# Touch points (lib/touch_points.gd: a light switch, a keypad) follow the same rule.
#
# A button that is pulled, not pushed (a lamp's chain), is `by_grab`: only a hand that takes it works it.
#
# It is not something a hand holds, so it is not a Holdable: the Grabber never sees it.
class_name PushButton
extends Node

signal pressed(hand: XRController3D)   # pushed home. `hand` is null when a thrown thing did it
signal let_up                          # back out far enough to be pressed again
signal stroke_changed                  # a swinging pull or a moving rack follows this stroke

const GROUP := "buttons"
const HOME := 0.8            # pushed this much of its travel, it clicks...
const CLEAR := 0.3           # ...and must come back out to this much before it can click again
const HELD_IN := 0.85        # how far in a button that stays in sits
const SWITCH_IN := 0.52      # leave some travel for a second push to release it
const REACH := 0.07          # metres: a fingertip further in than this is behind or inside the thing, not pressing
const LEVER_TRAVEL := 0.03   # metres: a button travelling at least this far is a lever or pull chain, so a hand can pinch and pull it too
const RETURN_SPEED := 1.4    # metres a second: how fast a let-go button springs back out (smooth, never a 1-frame snap)
const POINT_START := 0.17    # knuckle this near a button: the finger starts to come out
const POINT_FULL := 0.11     # and this near: fully pointing
const POINT_SPEED := 5.0     # how fast the finger comes out (full pose in a fifth of a second)
const ON_FACE := 0.006       # metres: a loose thing this near its face is resting on it (the physics leaves a hair between)
const STRUCK_NEAR := 0.02    # metres: a thing that struck this near its face struck it (it has bounced a little by the time we hear)
const KNOCKED := 0.2         # seconds it stays in when something strikes it
const TAKE_WAIT := 0.12      # seconds a fingertip's click on a thing you can carry waits to be told: a hand that shuts on the thing meanwhile was taking it

static var hands: Array[XRController3D] = []   # main.gd sets these two
static var grabber: HandGrabber                # a hand that holds something doesn't point
static var _pointing := {}                     # hand -> how far its finger has come out to point, 0 to 1
static var _fingers_frame := -1
static var _models := {}                       # hand -> the hand model you see (Hands.model), kept: searching the hand each frame costs
static var fake_tips := []                     # tests: [[real fingertip, seen fingertip], ...] in place of hands. A third entry says whose hand it is
static var _tips := []                         # the fingertips now, worked out once for every button (tips())
static var _tips_frame := -1
static var _tips_step := -1
static var _ray: PhysicsRayQueryParameters3D   # asks the physics what loose thing is on a button's face (_thing_on)

var part: Node3D             # what goes in. Default: this node's parent
var travel := 0.012          # metres it goes in
var radius := 0.03           # metres: how near its middle a fingertip must be. `build` sets it from the part's size
var stays := false           # held in, until its behaviour lets it out
var push_to_release := false # the same button latches and unlatches, like the hood fan
var bounce_seconds := 0.0    # one loose body can strike both a wide plate and its button
var _striker := 0
var _bounce_until := 0
var down := false            # pushed home and not yet let up
var depth := 0.0             # how far in it is now, metres
var grip: Holdable           # on a long-travel lever or chain: lets a pinched hand pull it down instead of grabbing the whole appliance
var by_grab := false         # worked only by a hand that takes it and pulls (its grip): a pull chain. Fingers and things passing move nothing
var thing: Carried           # the loose thing it rides on (a remote), or null
var _half := 0.01            # metres: how far its face reaches from its middle, across the way it goes in
var _spots: Array[Vector3] = [Vector3.ZERO]   # five spots on its face, from its middle, in its parent's frame: where a loose thing is looked for (_thing_on)
var _armed := {}             # a fingertip (its place in the frame's list) -> it was last seen in front of the face, so it may push
var _knocked := 0.0          # seconds it still stays in, after something struck it
var _waiting := -1.0         # seconds until a fingertip's click is told (TAKE_WAIT). Less than 0: none waits
var _waiting_hand: XRController3D   # whose fingertip clicked it
var _grip_from := 0.0        # where the pinching hand started along `_into`
var _grip_depth := 0.0       # how far in the lever already was when pinched
var _rest: Vector3           # where the part is when out, in its parent's frame
var _arm := Vector3.ZERO     # a lever's pivot to its centre, in the parent's frame
var _rest_basis: Basis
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
		_half = across
		var along_push := (part.basis.inverse() * _push).abs().max_axis_index()   # which of the part's own axes it goes in along
		for axis in 3:
			if axis != along_push:
				for way: float in [-0.5, 0.5]:   # halfway from the middle of the face to each of its edges
					var spot := box.get_center()
					spot[axis] += box.size[axis] * 0.5 * way
					spot = part.basis * spot
					_spots.append(spot - _push * spot.dot(_push))
	var above: Node = part
	while above and thing == null:   # the loose thing it rides on, if any: a remote's button
		thing = (above.get_meta("carried") if above.has_meta("carried") else Holdable.of(above)) as Carried
		above = above.get_parent()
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


# The same finger and grip stroke can drive a rotating handle. Keep the
# collar fixed and match the measured depth at the middle of the lever.
func swing_from(pivot: Vector3) -> void:
	_rest_basis = part.basis
	_arm = -(_rest_basis * pivot)
	assert(_arm.cross(_push).length_squared() > 0.000001)


func _swing() -> void:
	var axis := _arm.cross(_push).normalized()
	var start := _arm.dot(_push)
	var radius_m := _arm.length()
	var angle := asin(clampf((start + depth) / radius_m, -1.0, 1.0)) - asin(start / radius_m)
	var turn := Basis(axis, angle)
	part.transform = Transform3D(turn * _rest_basis, _rest - _arm + turn * _arm)


func _out_at() -> Vector3:   # where its middle is when out, in the world
	return (part.get_parent() as Node3D).global_transform * _rest


# Pushed home without a finger: by a thrown thing, or a test.
func press(hand: XRController3D = null) -> void:
	down = true
	pressed.emit(hand)


func _bouncing(by: Node3D) -> bool:
	return bounce_seconds > 0.0 and by != null and _striker == by.get_instance_id() and Engine.get_physics_frames() < _bounce_until


func _remember_hit(by: Node3D) -> void:
	if bounce_seconds > 0.0 and by:
		_striker = by.get_instance_id()
		_bounce_until = Engine.get_physics_frames() + ceili(bounce_seconds * Engine.physics_ticks_per_second)


# Both the prop's wider plate and the face ray must use the same contact.
# Let a different object or a fingertip press as soon as the spring returns.
func knock(by: Node3D, hand: XRController3D = null) -> void:
	if down or _bouncing(by):
		return
	_remember_hit(by)
	_knocked = KNOCKED
	press(hand)


func reset_knock() -> void:
	_striker = 0
	_bounce_until = 0
	_knocked = 0.0


# Something struck a prop or a loose thing (Holdable.strike tells us, after the prop itself): every button
# the striker landed on, and that is not down already, is knocked home, and seen to go in for a moment. `by` is the striker's body: a
# loose thing's real shape is asked (_thing_on). Anything else (a shot) counts where it struck, `at`.
static func struck(by: Node3D, at: Vector3) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var striker := Holdable.of(by) as Carried
	for b: PushButton in tree.get_nodes_in_group(GROUP) if tree else []:
		if b.down or b.part == null or not b.part.is_inside_tree():
			continue
		var out := b._out_at()
		if striker:   # most buttons are far from where anything struck: passed over before any more is worked out
			if striker == b.thing or not striker.near_to(out, b._half + absf(b._face) + STRUCK_NEAR):
				continue
		elif at.distance_to(out) - absf(b._face) > b._half + STRUCK_NEAR + 0.001:   # further from its face than that, wherever the face points (and a hair, for rounding)
			continue
		b._into = ((b.part.get_parent() as Node3D).global_basis * b._push).normalized()
		if striker:
			if b._thing_on(striker, out, STRUCK_NEAR) < 0.0:
				continue
		elif at.distance_to(out - b._into * b._face) > b._half + STRUCK_NEAR:
			continue
		b.knock(by, striker.holder if striker else null)


# The same rule for a row of keys that are not push buttons (a piano's): where loose things press on it.
# The keys' tops are a flat strip. `top` has its origin at the front corner of the first key's top, x
# along the row, y up, z toward the player; the strip is `length` long, `depth` deep, and has `keys` keys.
# Gives [[who, point], ...] as a row of fingertips: under each key a loose thing in a hand or on the move
# is over, the underside of the thing's real shape, where it would be in the real hand (Carried.real). So
# a key goes down by as far as the hand pushes the thing on. `who` is a name, the same from frame to frame.
static func things_on_keys(top: Transform3D, length: float, depth: float, keys: int) -> Array:
	var found := []
	var wide := length / keys
	for other: Carried in Carried.astir:
		if not other.near_to(top * Vector3(length * 0.5, 0, -depth * 0.5), Vector2(length, depth).length() * 0.5):
			continue
		if _ray == null:
			_ray = PhysicsRayQueryParameters3D.new()
			_ray.hit_from_inside = true
		_ray.collision_mask = other.body.collision_layer
		_ray.exclude = []
		var space := other.body.get_world_3d().direct_space_state
		var middle := top.affine_inverse() * (other.body.global_transform * other.box.get_center())
		var half := other.box.size.length() * 0.5
		for k in range(clampi(int((middle.x - half) / wide), 0, keys - 1), clampi(int((middle.x + half) / wide), 0, keys - 1) + 1):
			for row in 3:   # near the front of the key, its middle, and the back
				var on := Vector3((k + 0.5) * wide, 0, -depth * (0.2 + 0.3 * row))
				_ray.from = top * (on + Vector3.DOWN * 0.03)   # from inside the keys, up: what it meets is the thing's underside
				_ray.to = top * (on + Vector3.UP * 0.03)
				var met := space.intersect_ray(_ray)
				if not met.is_empty() and met.collider == other.body:
					found.append(["thing %d key %d %d" % [other.get_instance_id(), k, row], other.real(met.position)])
	return found


# How far a loose thing's real shape pushes the button in, in metres, or -1 if the thing is not on its
# face. Rays go from just behind where the face is when fully in, out through the face: what one meets
# first is the side of the thing that is on the button. A thing resting on the face (within `slack`,
# since the physics leaves a hair between) pushes it by as far as the hand holding it has gone on.
func _thing_on(other: Carried, out: Vector3, slack: float) -> float:
	if _ray == null:
		_ray = PhysicsRayQueryParameters3D.new()
		_ray.hit_from_inside = true   # further in than the button goes: fully in
	_ray.collision_mask = other.body.collision_layer
	_ray.exclude = [thing.body.get_rid()] if thing else []   # not the thing the button is on
	var space := part.get_world_3d().direct_space_state
	var frame := (part.get_parent() as Node3D).global_basis
	var best := -1.0
	for spot: Vector3 in _spots:
		var off := frame * spot
		_ray.from = out + off - _into * (_face - travel - 0.001)
		_ray.to = out + off - _into * (_face + slack)
		var met := space.intersect_ray(_ray)
		if met.is_empty() or met.collider != other.body:
			continue
		var seen: float = (met.position - out).dot(-_into)
		var real := (other.real(met.position) - out).dot(-_into)
		best = maxf(best, maxf(maxf(_face - seen, 0.0) + seen - real, 0.0))
	return best


# The fingertips that can press things now: [real fingertip, seen fingertip, who], where who is
# the hand, or "test 0", "test 1"... for a test's fingertips (fake_tips). Worked out once a frame and
# shared by every button and touch point (lib/touch_points.gd), instead of each one asking the hands.
# And once a physics step: one picture can have two, and each carries you and the button on (Player.ride).
# Fingertips kept from the first would lie .08 m behind the button at 12 m/s.
static func tips() -> Array:
	var frame := Engine.get_process_frames()
	var step := Engine.get_physics_frames()
	if frame != _tips_frame or step != _tips_step:
		_tips_frame = frame
		_tips_step = step
		_tips = []
		for i in fake_tips.size():
			_tips.append([fake_tips[i][0], fake_tips[i][1], fake_tips[i][2] if fake_tips[i].size() > 2 else "test %d" % i])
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
	var rest_depth := travel * (SWITCH_IN if push_to_release else HELD_IN) if stays else 0.0
	var held_by: XRController3D = grip.holder if grip else null
	_knocked = maxf(_knocked - dt, 0.0)
	_settle(dt)
	# Nothing near and nothing to do: most buttons, most frames. A fingertip further than this can't press it.
	var near := radius + travel + absf(_face) + REACH + 0.05
	if held_by == null and is_equal_approx(depth, rest_depth) and not down and not _anything_near(all, out, near):
		_armed.clear()
		return
	for i in _armed.keys():   # a fingertip that is no more (a hand lost, a test's taken away) is forgotten
		if i >= all.size():
			_armed.erase(i)
	_into = ((part.get_parent() as Node3D).global_basis * _push).normalized()
	var deepest := 0.0
	var presser: XRController3D
	var loose: Node3D
	if held_by:
		deepest = clampf(_grip_depth + (held_by.global_position.dot(_into) - _grip_from), 0.0, travel)
		presser = held_by
		_armed.clear()   # the fingers of the hand that pulled it are past its face when it lets go: they push nothing
		for i in all.size():
			_armed[i] = false
	elif not by_grab:
		# Once a long lever has started moving down, forgive a little sideways drift so the finger doesn't slip off mid-stroke.
		var keep := radius + (travel * 0.75 if depth > 0.002 and travel >= LEVER_TRAVEL else 0.0)
		var max_reach := REACH + travel
		for i in all.size():
			var t: Array = all[i]
			var c: XRController3D = t[2] if t[2] is XRController3D else null
			if c and thing and (c == thing.holder or c == thing.second_holder):   # the hand that holds a thing presses none of its buttons,
				_armed[i] = false   # nor once it has let the thing go, until its fingertip has been out in front of the face
				continue
			var tip: Vector3 = t[0] - out
			var along := tip.dot(-_into)   # how far in front of its middle the real fingertip is
			if (tip + _into * along).length() > keep:
				_armed[i] = _face - along + _gap < travel * CLEAR   # beside it: in front of the level of its face, it can still come onto it. Lower, it can only slide in, which is no press
				continue
			var seen: float = (t[1] - out).dot(-_into)
			# Measure how far the seen fingertip sits off the resting face only before the button moves, so depth never feeds back into _gap.
			if depth < 0.002 and seen - along > 0.002:
				_gap = lerpf(_gap, clampf(seen - _face, 0.0, 0.02), 0.25)
			var d := _face - along + _gap
			# A press comes at the face from in front. A fingertip first seen already in the button (a test's,
			# which jumps there) counts as having come that way; one first seen far behind it does not.
			if d < travel * CLEAR or not _armed.has(i):
				_armed[i] = d < max_reach
			if d > deepest and d < max_reach and _armed[i]:
				deepest = d
				presser = c
		for other: Carried in Carried.astir:   # and the real shape of any loose thing in a hand or on the move
			if other == thing or not other.near_to(out, near):
				continue
			if bounce_seconds > 0.0 and not other.holder and _bouncing(other.body):
				continue
			var d := _thing_on(other, out, ON_FACE)
			if d > deepest and d < max_reach:
				deepest = d
				presser = other.holder
				loose = other.body
	deepest = minf(deepest, travel)
	var target := maxf(deepest, travel * HELD_IN if _knocked > 0.0 else rest_depth)
	var previous := depth
	depth = target if target >= depth else move_toward(depth, target, dt * RETURN_SPEED)
	if _arm != Vector3.ZERO:
		if previous != depth:
			_swing()
	elif not by_grab or not Settings.pc_detail or not stroke_changed.has_connections():
		part.position = _rest + _push * depth
	if previous != depth and stroke_changed.has_connections():
		stroke_changed.emit()
	if deepest >= travel * HOME and not down:
		if presser and thing and grabber:   # on a thing you can carry: it is told in a moment, unless that hand is taking the thing
			down = true
			if not grabber.taking(presser, thing):
				Haptics.clack(presser, 0.65)
				_waiting = TAKE_WAIT
				_waiting_hand = presser
		else:
			if presser:
				Haptics.clack(presser, 0.65)
			elif loose:
				_remember_hit(loose)
			press(presser)
	elif down:
		# A latched switch can release the finger while the cap stays in.
		var clear := travel * CLEAR
		if depth >= clear and not (push_to_release and stays and deepest < clear and depth <= rest_depth):
			return
		_settle(INF)   # a quick tap: told before it is let up
		down = false
		if presser:
			Haptics.tick(presser, 0.16, 210.0)
		let_up.emit()


# A click that waits (TAKE_WAIT) is told when its wait is over. If the hand that made it has shut on the
# thing by then (the Grabber says: HandGrabber.taking), it was taking the thing, and the click is dropped.
func _settle(dt: float) -> void:
	if _waiting < 0.0:
		return
	_waiting -= dt
	var taking := grabber == null or not is_instance_valid(_waiting_hand) or grabber.taking(_waiting_hand, thing)
	if taking or _waiting < 0.0:
		_waiting = -1.0
		if not taking:
			pressed.emit(_waiting_hand)


# Whether a fingertip, or a loose thing in a hand or on the move, is within `near` of its middle.
# Plain loops: every awake button asks this every frame, and nearly always the answer is no.
func _anything_near(all: Array, out: Vector3, near: float) -> bool:
	for t: Array in all:
		if (t[0] as Vector3).distance_squared_to(out) < near * near:
			return true
	for other: Carried in Carried.astir:
		if other != thing and other.near_to(out, near):
			return true
	return false


# Hands.model, kept for each hand while it is still on that hand: this runs every frame.
static func _model(c: XRController3D) -> XRToolsHand:
	var found = _models.get(c)
	if is_instance_valid(found) and c.is_ancestor_of(found):
		return found
	found = Hands.model(c)
	_models[c] = found
	return found


# The finger comes out the way a real one does: starting when the knuckle is near a button, fully
# pointing a little nearer, blending from the hand's own shape, never faster than a real finger moves.
func _point_fingers(dt: float) -> void:
	var knuckles := {}   # hand -> its knuckle, for each hand that may point
	for c in hands:
		if c.get_has_tracking_data() and _model(c) and not (grabber and grabber.holding.has(c)):
			knuckles[c] = Hands.real_bone(c, "Index_Proximal")
	var nearest := {}   # hand -> how near its knuckle comes to a button: one pass over the buttons for both hands
	for c in knuckles:
		nearest[c] = INF
	if not knuckles.is_empty():
		for b: PushButton in get_tree().get_nodes_in_group(GROUP):
			var out := b._out_at()
			for c in knuckles:
				nearest[c] = minf(nearest[c], (knuckles[c] as Vector3).distance_to(out))
	for c in hands:
		var want := 0.0
		if knuckles.has(c):
			want = clampf((POINT_START - nearest[c]) / (POINT_START - POINT_FULL), 0.0, 1.0)
		var was: float = _pointing.get(c, 0.0)
		var now := move_toward(was, want, dt * POINT_SPEED)
		_pointing[c] = now
		if now > 0.0 and was == 0.0:
			Hands.set_pose(c, c, "Sign 1", "Grip 5")   # on the hand's own behalf: whichever button is first does this for them all, and XR Tools wants a node
		if now > 0.0:
			_model(c).force_grip_trigger(maxf(c.get_float("grip"), now), 0.0)
		elif was > 0.0:
			_model(c).force_grip_trigger()
			Hands.clear_pose(c, c)
