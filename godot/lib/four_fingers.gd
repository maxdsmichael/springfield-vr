# Cartoon hands have a thumb and three fingers. The hand model has four, so the little finger is shrunk
# away to nothing, every frame, after the hand's pose has been applied.
class_name FourFingers
extends SkeletonModifier3D


var _little := -2   # the little finger's first bone, found once (-1: the skeleton has none)


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if _little == -2:
		_little = -1
		for i in skeleton.get_bone_count():
			if skeleton.get_bone_name(i).begins_with("Little_Metacarpal"):
				_little = i
	if _little >= 0:
		skeleton.set_bone_pose_scale(_little, Vector3.ONE * 0.001)

