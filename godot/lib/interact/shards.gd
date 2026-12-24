# The pieces of something that broke: a glass, a plate. A handful of flat chips in its colour fly from
# where it was, land, and lie there until the room is tidied.
#
# A Carried makes them when it shatters; lib/matter.gd says what breaks. They are scenery: hands and
# thrown things pass through them, and they rest on floors and furniture.
class_name Shards
extends Node3D

const PIECES := 7   # ponytail: they stay until "Tidy the room". Cap them if a room ever has dozens of breakables


# `at` and `box` are the broken thing's place and size; `moving` is how fast it was going.
static func burst(into: Node, at: Transform3D, box: AABB, colour: Color, moving: Vector3) -> Shards:
	var shards := Shards.new()
	into.add_child(shards)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = colour
	paint.roughness = 1.0
	paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var size := maxf(box.size[box.size.max_axis_index()], 0.04)
	for i in PIECES:
		var chip := RigidBody3D.new()
		chip.collision_layer = 0
		chip.collision_mask = Layers.WORLD | Layers.HAND_WORLD | Layers.PAVING
		chip.mass = 0.02
		chip.continuous_cd = true   # thin and fast: without this they fall through the floor
		var look := MeshInstance3D.new()
		var prism := PrismMesh.new()   # a triangle with some thickness
		prism.size = Vector3(randf_range(0.25, 0.5), randf_range(0.25, 0.5), 0.05) * size
		prism.left_to_right = randf()
		look.mesh = prism
		look.material_override = paint
		chip.add_child(look)
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = prism.size
		chip.add_child(shape)
		shards.add_child(chip)
		chip.global_transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU),
				at * (box.position + box.size * Vector3(randf(), randf(), randf())))
		chip.linear_velocity = moving * 0.3 + Vector3(randf_range(-1.0, 1.0), randf_range(0.2, 1.5), randf_range(-1.0, 1.0))
		chip.angular_velocity = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 10.0
	return shards
