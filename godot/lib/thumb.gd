# The thumb you see follows your own. Resting on the stick or a button, it lies as the hand's pose has
# it. Lifted off the controller, it lifts. The controller's touch sensors say which.
#
# It runs after the hand's pose is applied (like lib/four_fingers.gd), and turns the thumb's three
# bones toward where XR Tools' thumbs-up pose has them.
class_name Thumb
extends SkeletonModifier3D

const TOUCHES := ["primary_touch", "ax_touch", "by_touch"]   # where a thumb rests: the stick and the two buttons
const SPEED := 8.0   # it lifts or settles in an eighth of a second

var hand: XRController3D
var wrap: FingerWrap
var _lift := 0.0
var _up := {}   # bone -> how it is turned with the thumb up


func _ready() -> void:
	var pose: Animation = load(Hands.POSES % [Hands.side(hand), "Thumb"])
	for track in pose.get_track_count():
		var bone_name := String(pose.track_get_path(track).get_subname(0))
		var bone := get_skeleton().find_bone(bone_name)
		if bone >= 0 and bone_name.begins_with("Thumb") and pose.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			_up[bone] = pose.track_get_key_value(track, 0)


func _process_modification() -> void:
	if wrap and not wrap.curl.is_empty():   # a relaxed controller thumb still supports a held object
		_lift = 0.0
		return
	var resting := not hand.get_has_tracking_data()
	for touch: String in TOUCHES:   # a loop, not any(): this runs every frame, and any() would make a new lambda each time
		resting = resting or hand.is_button_pressed(touch)
	_lift = move_toward(_lift, 0.0 if resting else 1.0, get_process_delta_time() * SPEED)
	if _lift == 0.0:
		return
	var skeleton := get_skeleton()
	for bone: int in _up:
		skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(_up[bone], _lift))
