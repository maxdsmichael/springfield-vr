# Helpers for the player's hands, shared by every behaviour.
#
# Each hand is an XRController3D (the tracked controller) carrying an XR Tools collision hand (the hand
# you see, which stops at walls and furniture) and inside that a hand model (fingers and poses).
# "Real" positions follow the controller; "seen" positions follow the hand you see.
class_name Hands
extends RefCounted

const POSES := "res://addons/godot-xr-tools/hands/animations/%s/%s.res"
const FINGER := Vector3(0, 0, -0.08)  # where a fingertip is relative to a controller with no hand model
const HOLDING := "Pinch Large"        # the shape of a hand shut on something
const GRIP := Vector3(0, 0, -0.01)    # where a held thing rests in the hand, in the frame of the hand you see: against the palm, just behind the knuckles
const PALM := Vector3(0, -0.03, 0.04) # the heel of the palm, in the same frame
const PUSHERS := "pushers"            # the group of balls that push cloth (lib/pusher.gd)
const PUSH := 0.06                    # metres: the size of one. Over 0.7 of the cloth's weave, or it slips between the points
const KNUCKLES := Vector3(0, 0, -0.03)        # the row of knuckles, in the same frame
const FINGERS := Vector3(0, 0, -0.075)        # the middle of the fingers held straight


static func collision_hand(c: XRController3D) -> XRToolsCollisionHand:
	var found = c.get_meta("collision_hand") if c.has_meta("collision_hand") else null   # kept, so the many asks each frame don't search the controller's children
	if is_instance_valid(found) and found.get_parent() == c:
		return found
	for n in c.get_children():
		if n is XRToolsCollisionHand:
			c.set_meta("collision_hand", n)
			return n
	return null


# Local pinch for a 38 mm dial. The fingers sit on opposing edges of
# the rim. Let the wrist roll around it without changing their contact.
static func dial_grip(left: bool, roll: float, rise := 0.) -> Transform3D:
	var side := -1. if left else 1.
	var clock := Basis(Vector3.FORWARD, roll)
	var wrist := Basis(Vector3.UP, .0453 * side) * Basis(Vector3.RIGHT, -.7692)
	return Transform3D(clock * wrist, clock * Vector3(.03897 * side, .00493, rise + .08939 + (.0004 if left else 0.)))


# The skeleton of the hand model, and its bones by name. Buttons, the Grabber and the fingers ask for
# bones many times a frame, so the skeleton is found once and kept, with each bone's number.
static func skeleton(c: XRController3D) -> Skeleton3D:
	var found = c.get_meta("skeleton") if c.has_meta("skeleton") else null
	if is_instance_valid(found) and c.is_ancestor_of(found):
		return found
	found = c.find_child("Skeleton3D", true, false) as Skeleton3D
	if found:
		c.set_meta("skeleton", found)
	return found


# The number of a bone such as "Index_Tip", whichever hand the skeleton is (its bones end in _L or _R).
# -1 if it has none.
static func bone_index(skeleton: Skeleton3D, bone: String) -> int:
	var known: Dictionary = skeleton.get_meta("bones", {})
	if not known.has(bone):
		var b := skeleton.find_bone(bone + "_L")
		known[bone] = b if b >= 0 else skeleton.find_bone(bone + "_R")
		skeleton.set_meta("bones", known)
	return known[bone]


# The hand model, found once and kept: buttons ask for it every frame, and finding it walks every node
# under the controller.
static func model(c: XRController3D) -> XRToolsHand:
	var found = c.get_meta("hand_model") if c.has_meta("hand_model") else null
	if is_instance_valid(found) and c.is_ancestor_of(found):
		return found
	for n in c.find_children("*", "", true, false):
		if n is XRToolsHand:
			c.set_meta("hand_model", n)
			return n
	return null


static func side(c: XRController3D) -> String:
	return "left" if c.tracker == "left_hand" else "right"


# Where a bone of your real hand is, e.g. "Index_Tip" or "Index_Proximal" (the knuckle). The hand you see
# may have stopped at a surface while the controller carried on, so the bone is measured on the seen hand
# and moved back onto the controller: buttons respond to how far you really push.
static func real_bone(c: XRController3D, bone: String) -> Vector3:
	var bones := skeleton(c)
	var b := bone_index(bones, bone) if bones else -1
	if b >= 0:
		var at := bones.global_transform * bones.get_bone_global_pose(b).origin
		var stopped := collision_hand(c)
		if stopped == null or not stopped.is_ancestor_of(bones):
			stopped = XRToolsCollisionHand.find_ancestor(bones)
		return c.global_transform * (stopped.global_transform.affine_inverse() * at) if stopped else at
	return c.global_transform * FINGER


static func fingertip(c: XRController3D) -> Vector3:
	return real_bone(c, "Index_Tip")


# Where a bone is on the hand you see.
static func seen_bone(c: XRController3D, bone: String) -> Vector3:
	var bones := skeleton(c)
	var b := bone_index(bones, bone) if bones else -1
	if b >= 0:
		return bones.global_transform * bones.get_bone_global_pose(b).origin
	return c.global_transform * FINGER


# Holds the hand in one of XR Tools' poses ("Pinch Large", "Sign 1", ...) on behalf of `owner`, until
# clear_pose is called with the same owner. The owner must be a node: XR Tools refuses anything else. `open_animation` is the shape when nothing is squeezed.
static func set_pose(c: XRController3D, owner: Node, animation: String, open_animation := "") -> void:
	var settings := XRToolsHandPoseSettings.new()
	settings.closed_pose = load(POSES % [side(c), animation])
	settings.open_pose = load(POSES % [side(c), open_animation]) if open_animation else settings.closed_pose
	if model(c):
		model(c).add_pose_override(owner, 10, settings)
	var pointing_owners: Dictionary = c.get_meta("pointing_owners", {})
	if animation == "Sign 1":
		pointing_owners[owner] = true
	else:
		pointing_owners.erase(owner)
	c.set_meta("pointing_owners", pointing_owners)


static func clear_pose(c: XRController3D, owner: Node) -> void:
	if model(c):
		model(c).remove_pose_override(owner)
	var pointing_owners: Dictionary = c.get_meta("pointing_owners", {})
	if pointing_owners.erase(owner):
		c.set_meta("pointing_owners", pointing_owners)


# While a hand points its index finger ("Sign 1" pose override, or holding grip with trigger open on a
# controller to poke buttons/keys), its curled middle, ring and thumb bones hang 4–5 cm below the index
# finger. Disabling those curled-under digit colliders keeps them from teleporting inside hollow meshes
# when the pose curls or blocking the index fingertip 4 cm short of keys, touchpads and switches.
static func sync_pointing_colliders(c: XRController3D, seen: XRToolsCollisionHand) -> void:
	if seen == null:
		return
	var owners: Dictionary = c.get_meta("pointing_owners", {})
	var controller_point := seen.mode == XRToolsCollisionHand.CollisionHandMode.COLLIDE \
			and c.get_has_tracking_data() and c.get_float("grip") > 0.45 and c.get_float("trigger") < 0.25
	var pointing := not owners.is_empty() or controller_point
	if seen.get_meta("pointing_colliders", false) == pointing:
		return
	seen.set_meta("pointing_colliders", pointing)
	var palm := seen.get("_palm_collision_shape") as CollisionShape3D if "_palm_collision_shape" in seen else null
	if palm:
		palm.disabled = pointing
	var digits: Dictionary = seen.get("_digit_collision_shapes") if "_digit_collision_shapes" in seen else {}
	for bone_name: String in digits:
		var shape := digits[bone_name] as CollisionShape3D
		if shape:
			shape.disabled = pointing and not bone_name.begins_with("Index_Distal")
	var tips = seen.get_meta("finger_tips", null)
	if tips and tips.has_method("set_pointing"):
		tips.set_pointing(pointing)


# The hand you see takes hold of `part` exactly where it is now, closes around it, and from then on moves
# with the part instead of the controller (the way hands lock onto things in most VR games). Returns the
# anchor, which let_go needs. `touches` (a point in the world, how near counts) says where the thing
# is, and the fingers shut until they touch it (lib/finger_wrap.gd).
static func hold_on(c: XRController3D, part: Node3D, owner: Node, at := Transform3D.IDENTITY, touches := Callable()) -> Node3D:
	var hand := collision_hand(c)
	if fingers(c):
		fingers(c).slide()
	var anchor := Node3D.new()
	part.add_child(anchor)
	anchor.global_transform = hand.global_transform if at == Transform3D.IDENTITY else at   # `at`: somewhere a little off, chosen by the thing
	if not part is RigidBody3D:       # fixed (a loose thing's part is its body): where it came from, on the thing. There nothing was in its way (let_go)
		anchor.set_meta("came", anchor.global_transform.affine_inverse() * hand.global_transform)
	hand.mode = XRToolsCollisionHand.CollisionHandMode.TELEPORT  # held on the part, not pushed off it
	hand.add_target_override(anchor, 10)
	set_pose(c, owner, HOLDING)
	if touches.is_valid() and fingers(c):
		fingers(c).close_round(touches, anchor.global_transform)
	return anchor


static func fingers(c: XRController3D) -> FingerWrap:
	var found = c.get_meta("finger_wrap") if c.has_meta("finger_wrap") else null   # kept, as model() is
	if is_instance_valid(found) and c.is_ancestor_of(found):
		return found
	for n in c.find_children("*", "FingerWrap", true, false):
		c.set_meta("finger_wrap", n)
		return n
	return null


# Three balls on the hand you see, for cloth to feel (lib/pusher.gd): at the heel of the palm, the
# knuckles and the fingers. Cloth is a net of points, and a hand's own thin shapes go between them.
# Given the hand's skeleton, the fingers' ball goes where the fingers go, so a fist pushes as a fist.
static func add_pusher(seen: Node3D, skeleton: Skeleton3D = null) -> void:
	for at: Vector3 in [PALM, KNUCKLES, FINGERS]:
		var ball := Pusher.new()
		ball.spot = Node3D.new()
		var bone := skeleton.find_bone("Middle_Intermediate_" + ("L" if skeleton.find_bone("Wrist_L") >= 0 else "R")) if skeleton and at == FINGERS else -1
		if bone >= 0:
			var finger := BoneAttachment3D.new()
			finger.bone_idx = bone
			skeleton.add_child(finger)
			finger.add_child(ball.spot)
		else:
			seen.add_child(ball.spot)
			ball.spot.position = at
		seen.add_child(ball)


# The hand lets go: it is at the controller again in the next step of the physics. What you see of it glides there as
# its fingers open (FingerWrap.glide). Its hold on something fixed may have turned it into a place that it cannot get
# out of by itself, between a lid and the wall. So it goes back first to where it was on the thing as it took it.
static func let_go(c: XRController3D, anchor: Node3D, owner: Node) -> void:
	var hand := collision_hand(c)
	var clear: Transform3D = anchor.global_transform * anchor.get_meta("came") if anchor.has_meta("came") else hand.global_transform
	if fingers(c):
		fingers(c).glide(anchor.get_parent() as Node3D, clear)
	put(c, clear)
	hand.remove_target_override(anchor)
	hand.mode = XRToolsCollisionHand.CollisionHandMode.COLLIDE
	anchor.queue_free()
	clear_pose(c, owner)
	if fingers(c):
		fingers(c).open()


# Puts the hand you see somewhere at once, and its model with it. XR Tools moves the model only in the next step of the
# physics, and a picture is drawn before that: for that one picture the hand would be somewhere else, turned wrongly.
static func put(c: XRController3D, at: Transform3D) -> void:
	collision_hand(c).global_transform = at
	if model(c):
		model(c).global_transform = at * model(c)._transform


# Where a grab is measured from: your real hand and fingertip, and the hand you see, which may have
# stopped at a surface while the real one carried on. If it looks like it touches, it touches.
static func reach_points(c: XRController3D) -> Array:
	var points := [c.global_position, fingertip(c)]
	var seen := collision_hand(c)
	if seen:
		points.append(seen.global_position)
		points.append(seen_bone(c, "Index_Tip"))
	return points


# How near any of those points comes to something. `distance` takes a point and gives metres.
# `points`: reach_points(c), when the caller already has them (the Grabber measures many things at once).
static func reach(c: XRController3D, distance: Callable, points := []) -> float:
	var nearest := INF
	for p: Vector3 in points if points else reach_points(c):
		nearest = minf(nearest, distance.call(p))
	return nearest


static func squeezing(c: XRController3D, threshold := 0.5) -> bool:
	return c.get_has_tracking_data() and maxf(c.get_float("grip"), c.get_float("trigger")) > threshold


# Side grip squeeze on its own: clicking grip latches portable items onto the hand until grip is clicked again.
static func gripping(c: XRController3D, threshold := 0.5) -> bool:
	return c != null and c.get_has_tracking_data() and c.get_float("grip") > threshold


# Index trigger squeeze on its own: holding trigger gives a temporary hold that lets go as soon as released.
static func trigger_holding(c: XRController3D, threshold := 0.5) -> bool:
	return c != null and c.get_has_tracking_data() and c.get_float("trigger") > threshold


# The trigger on its own, pulled most of the way (HandGrabber.pulling_trigger asks this).
static func trigger_pulled(c: XRController3D) -> bool:
	return c.get_has_tracking_data() and c.get_float("trigger") > 0.6


# Analog trigger pull (0..1) for variable-speed tools like the cordless drill.
static func trigger_amount(c: XRController3D) -> float:
	return clampf(c.get_float("trigger"), 0.0, 1.0) if c and c.get_has_tracking_data() else 0.0


# Top face thumb button (A/X on either hand, or B on the right hand where B isn't bound to reset-spawn)
# so a single hand holding a tape measure, drill, or revolver can click its thumb switch naturally.
static func thumb_pressed(c: XRController3D) -> bool:
	if c == null or not c.get_has_tracking_data():
		return false
	if c.is_button_pressed("ax_button"):
		return true
	if side(c) == "right" and c.is_button_pressed("by_button"):
		return true
	return false


# How hard the side grip is being squeezed right now, 0 to 1, for props that care about extra grip pressure once held.
static func grip_pressure(c: XRController3D) -> float:
	return c.get_float("grip") if c and c.get_has_tracking_data() else 0.0


static func buzz(c: XRController3D, strength: float, seconds: float, frequency := 170.0) -> void:
	Haptics.pulse(c, strength, seconds, frequency)
