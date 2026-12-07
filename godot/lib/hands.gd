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
const PALM_SIZE := 0.045              # metres: the ball in the palm that pushes cloth
const FINGERS := Vector3(0, -0.015, -0.045)   # the middle of the four fingers held straight, in the same frame
const FINGERS_SIZE := 0.035           # and the ball there


static func collision_hand(c: XRController3D) -> XRToolsCollisionHand:
	for n in c.get_children():
		if n is XRToolsCollisionHand:
			return n
	return null


static func model(c: XRController3D) -> XRToolsHand:
	for n in c.find_children("*", "", true, false):
		if n is XRToolsHand:
			return n
	return null


static func side(c: XRController3D) -> String:
	return "left" if c.tracker == "left_hand" else "right"


# Where a bone of your real hand is, e.g. "Index_Tip" or "Index_Proximal" (the knuckle). The hand you see
# may have stopped at a surface while the controller carried on, so the bone is measured on the seen hand
# and moved back onto the controller: buttons respond to how far you really push.
static func real_bone(c: XRController3D, bone: String) -> Vector3:
	var skeleton := c.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton:
		for suffix in ["L", "R"]:
			var b := skeleton.find_bone(bone + "_" + suffix)
			if b >= 0:
				var at := skeleton.global_transform * skeleton.get_bone_global_pose(b).origin
				var stopped := XRToolsCollisionHand.find_ancestor(skeleton)
				return c.global_transform * (stopped.global_transform.affine_inverse() * at) if stopped else at
	return c.global_transform * FINGER


static func fingertip(c: XRController3D) -> Vector3:
	return real_bone(c, "Index_Tip")


# Where a bone is on the hand you see.
static func seen_bone(c: XRController3D, bone: String) -> Vector3:
	var skeleton := c.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton:
		for suffix in ["L", "R"]:
			var b := skeleton.find_bone(bone + "_" + suffix)
			if b >= 0:
				return skeleton.global_transform * skeleton.get_bone_global_pose(b).origin
	return c.global_transform * FINGER


# Holds the hand in one of XR Tools' poses ("Pinch Large", "Sign 1", ...) on behalf of `owner`, until
# clear_pose is called with the same owner. `open_animation` is the shape when nothing is squeezed.
static func set_pose(c: XRController3D, owner: Object, animation: String, open_animation := "") -> void:
	var settings := XRToolsHandPoseSettings.new()
	settings.closed_pose = load(POSES % [side(c), animation])
	settings.open_pose = load(POSES % [side(c), open_animation]) if open_animation else settings.closed_pose
	model(c).add_pose_override(owner, 10, settings)


static func clear_pose(c: XRController3D, owner: Object) -> void:
	model(c).remove_pose_override(owner)


# The hand you see takes hold of `part` exactly where it is now, closes around it, and from then on moves
# with the part instead of the controller (the way hands lock onto things in most VR games). Returns the
# anchor, which let_go needs. `touches` (a point in the world, how near counts) says where the thing
# is, and the fingers shut until they touch it (lib/finger_wrap.gd).
static func hold_on(c: XRController3D, part: Node3D, owner: Object, at := Transform3D.IDENTITY, touches := Callable()) -> Node3D:
	var hand := collision_hand(c)
	var anchor := Node3D.new()
	part.add_child(anchor)
	anchor.global_transform = hand.global_transform if at == Transform3D.IDENTITY else at   # `at`: somewhere a little off, chosen by the thing
	hand.mode = XRToolsCollisionHand.CollisionHandMode.TELEPORT  # held on the part, not pushed off it
	hand.add_target_override(anchor, 10)
	set_pose(c, owner, HOLDING)
	if touches.is_valid() and fingers(c):
		fingers(c).close_round(touches, anchor.global_transform)
	return anchor


static func fingers(c: XRController3D) -> FingerWrap:
	for n in c.find_children("*", "FingerWrap", true, false):
		return n
	return null


# A ball in the palm of the hand you see and one over its fingers, for cloth to feel: cloth is a net
# of points, and a hand's own thin shapes go between them.
# ponytail: the fingers' ball stays where straight fingers are. Follow the finger bones if a fist should push differently.
static func add_pusher(seen: Node3D) -> void:
	var pusher := AnimatableBody3D.new()
	pusher.name = "Pusher"
	pusher.sync_to_physics = false   # or it stays behind in the physics world when the hand it is on moves
	pusher.collision_layer = Layers.PUSHERS
	pusher.collision_mask = 0
	for ball in [[PALM, PALM_SIZE], [FINGERS, FINGERS_SIZE]]:
		var shape := CollisionShape3D.new()
		shape.shape = SphereShape3D.new()
		shape.shape.radius = ball[1]
		shape.position = ball[0]
		pusher.add_child(shape)
	seen.add_child(pusher)


static func let_go(c: XRController3D, anchor: Node3D, owner: Object) -> void:
	var hand := collision_hand(c)
	hand.remove_target_override(anchor)
	hand.mode = XRToolsCollisionHand.CollisionHandMode.COLLIDE
	anchor.queue_free()
	clear_pose(c, owner)
	if fingers(c):
		fingers(c).open()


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
static func reach(c: XRController3D, distance: Callable) -> float:
	var nearest := INF
	for p: Vector3 in reach_points(c):
		nearest = minf(nearest, distance.call(p))
	return nearest


static func squeezing(c: XRController3D, threshold := 0.5) -> bool:
	return c.get_has_tracking_data() and maxf(c.get_float("grip"), c.get_float("trigger")) > threshold


static func buzz(c: XRController3D, strength: float, seconds: float) -> void:
	c.trigger_haptic_pulse("haptic", 0.0, strength, seconds, 0.0)
