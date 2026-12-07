# The fingers of a hand that takes hold of something close round it. Each finger shuts until it
# touches the thing: tight round a thin handle, loose round a wide glass.
#
# It is worked out once, when the hand takes hold (Hands.hold_on). The hand is locked onto the thing
# from then on, so it stays right. It runs after the hand's pose is applied, like lib/four_fingers.gd.
#
# A finger that finds nothing to shut on (it starts inside the thing, or shuts on air) does as the
# others do. If none finds anything, the hand keeps the pose it had: Hands.HOLDING.
# ponytail: the hand is not turned to suit the thing. Laid flat along a glass, the fingers stay flat.
class_name FingerWrap
extends SkeletonModifier3D

const OPEN := "Grip 5"    # XR Tools' open hand and its fist: the same two an empty hand moves between
const SHUT := "Grip"
const FINGERS := ["Thumb", "Index", "Middle", "Ring"]   # the little finger is not seen (lib/four_fingers.gd)
const STEPS := 16         # how finely a finger's closing is tried
const THICK := 0.008      # metres: half a finger's thickness
const SPEED := 10.0       # the fingers close in a tenth of a second

var hand: XRController3D
var curl := {}            # finger -> how far shut, 0 to 1. Empty when it holds nothing
var _poses := {}          # finger -> [[bone, how it is turned open, and in a fist], ...]
var _joints := {}         # finger -> its bones past the knuckle: the ones that touch. The knuckle is in the palm, which is on the thing already
var _closed := 0.0        # how far the closing has got, 0 to 1


func _ready() -> void:
	var skeleton := get_skeleton()
	var open: Animation = load(Hands.POSES % [Hands.side(hand), OPEN])
	var shut: Animation = load(Hands.POSES % [Hands.side(hand), SHUT])
	for track in open.get_track_count():
		var path := open.track_get_path(track)
		var bone := skeleton.find_bone(path.get_subname(0))
		var finger := String(path.get_subname(0)).get_slice("_", 0)
		var other := shut.find_track(path, Animation.TYPE_ROTATION_3D)
		if bone >= 0 and other >= 0 and finger in FINGERS and open.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			_poses.get_or_add(finger, []).append([bone, open.track_get_key_value(track, 0), shut.track_get_key_value(other, 0)])
	for bone in skeleton.get_bone_count():
		var named := skeleton.get_bone_name(bone).split("_")
		if named[0] in _poses and named[1] in ["Intermediate", "Distal", "Tip"]:
			_joints.get_or_add(named[0], []).append(bone)


# `touches` takes a point in the world and how near counts, and says whether the thing is there.
# `seen` is where the hand you see is going to sit on the thing.
func close_round(touches: Callable, seen: Transform3D) -> void:
	var skeleton := get_skeleton()
	var to_world := seen * Hands.collision_hand(hand).global_transform.affine_inverse() * skeleton.global_transform
	var found := {}
	for finger: String in _poses:
		var was: Array = _poses[finger].map(func(pose: Array) -> Quaternion: return skeleton.get_bone_pose_rotation(pose[0]))
		for step in STEPS + 1:
			_bend(finger, float(step) / STEPS, 1.0)
			if _joints[finger].any(func(bone: int) -> bool: return touches.call(to_world * skeleton.get_bone_global_pose(bone).origin, THICK)):
				if step > 0:
					found[finger] = float(step) / STEPS
				break
		for i in was.size():
			skeleton.set_bone_pose_rotation(_poses[finger][i][0], was[i])
	curl.clear()
	_closed = 0.0
	if found.is_empty():
		return
	var mean: float = found.values().reduce(func(sum: float, shut: float) -> float: return sum + shut, 0.0) / found.size()
	for finger: String in _poses:
		curl[finger] = found.get(finger, mean)


func open() -> void:
	curl.clear()


func _bend(finger: String, shut: float, weight: float) -> void:
	var skeleton := get_skeleton()
	for pose: Array in _poses[finger]:
		var to: Quaternion = pose[1].slerp(pose[2], shut)
		skeleton.set_bone_pose_rotation(pose[0], skeleton.get_bone_pose_rotation(pose[0]).slerp(to, weight))


func _process_modification() -> void:
	if curl.is_empty():
		return
	_closed = move_toward(_closed, 1.0, get_process_delta_time() * SPEED)
	for finger: String in curl:
		_bend(finger, curl[finger], _closed)
