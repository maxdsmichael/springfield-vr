# XR Tools gives the hand you see a shape at every finger joint, so it stops at walls and furniture.
# It gives none to the fingertips, and the last joint of each finger sank into whatever the hand
# touched. This adds a small ball at each tip, which follows the finger as it bends.
class_name FingerTips
extends Node

const SIZE := 0.008   # metres: the ball's radius

var _hand: XRToolsCollisionHand
var _skeleton: Skeleton3D
var _balls := {}   # bone -> its shape


static func add(hand: XRToolsCollisionHand, skeleton: Skeleton3D) -> void:
	var tips := FingerTips.new()
	tips._hand = hand
	tips._skeleton = skeleton
	for bone in skeleton.get_bone_count():
		var bone_name := skeleton.get_bone_name(bone)
		if "_Tip_" in bone_name and not bone_name.begins_with("Little"):   # the little finger is shrunk away (lib/four_fingers.gd)
			var ball := CollisionShape3D.new()
			ball.name = bone_name
			ball.shape = SphereShape3D.new()
			ball.shape.radius = SIZE
			hand.add_child(ball)
			tips._balls[bone] = ball
	hand.add_child(tips)
	hand.set_meta("finger_tips", tips)
	skeleton.skeleton_updated.connect(tips._follow)
	if hand.is_inside_tree():
		tips._follow()
	else:
		hand.ready.connect(tips._follow, CONNECT_ONE_SHOT)


func set_pointing(pointing: bool) -> void:
	for bone: int in _balls:
		var bone_name := _skeleton.get_bone_name(bone)
		(_balls[bone] as CollisionShape3D).disabled = pointing and not bone_name.begins_with("Index")


# A ball is only moved when its finger did: each move makes the physics remake the hand's whole shape.
func _follow() -> void:
	if not _hand.is_inside_tree():   # built before the player is in the world: it follows once it is
		return
	var to_hand := _hand.global_transform.affine_inverse() * _skeleton.global_transform
	for bone: int in _balls:
		var ball: CollisionShape3D = _balls[bone]
		var at := to_hand * _skeleton.get_bone_global_pose(bone)
		if not ball.transform.is_equal_approx(at):
			ball.transform = at
