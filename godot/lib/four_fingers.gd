# Cartoon hands have a thumb and three fingers. The hand model has four, so the little finger is shrunk
# away to nothing, every frame, after the hand's pose has been applied.
class_name FourFingers
extends SkeletonModifier3D


func _process_modification() -> void:
	var skeleton := get_skeleton()
	for i in skeleton.get_bone_count():
		if skeleton.get_bone_name(i).begins_with("Little_Metacarpal"):
			skeleton.set_bone_pose_scale(i, Vector3.ONE * 0.001)

