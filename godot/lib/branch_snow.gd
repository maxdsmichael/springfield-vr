# The snow lies on a copy of each tree's actual canopy and wood. Record
# landing points on the upward faces once, before a player can hit them.
extends RefCounted

const COVER := [0.0, .40, .71, .95, 1.0]
var trees: Array[TreeLoad] = []
var level := 0
var _elapsed := 0.0

class TreeLoad:
	var paint := ShaderMaterial.new()
	var coat: Array[MeshInstance3D] = []
	var wood: AABB
	var leaves: AABB
	var spots := PackedVector3Array()
	var load := 0.0
	var last := -1.0
	var settled := Callable()    # the town draws these trees itself (town/home/garden.gd)

	func show(amount: float) -> void:
		load = amount
		if absf(amount - last) < .003:
			return
		last = amount
		paint.set_shader_parameter("coverage", amount)
		for part in coat:
			part.visible = amount > .04
		if settled:
			settled.call(amount)

	func add(original: MeshInstance3D, trunk: bool) -> void:
		var bounds := original.global_transform * original.mesh.get_aabb()
		if trunk:
			wood = bounds
		else:
			leaves = bounds
		var snow := MeshInstance3D.new()
		snow.name = "settled snow"
		snow.set_meta("no_ink", true)
		snow.mesh = original.mesh
		snow.material_override = paint
		snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		snow.hide()
		original.add_child(snow)
		coat.append(snow)
		# Walkers only need the trunk. Airborne snow can also land
		# on a fork or the crown without filling gaps between them.
		var body := StaticBody3D.new()
		body.collision_layer = Layers.BRANCHES
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = original.mesh.create_trimesh_shape()
		body.add_child(shape)
		original.add_child(body)
		for i in original.mesh.get_surface_count():
			var surface := original.mesh.surface_get_arrays(i)
			var pts: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
			if not surface[Mesh.ARRAY_NORMAL]:
				continue
			var normals: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
			for j in range(0, pts.size(), maxi(1, pts.size() / 100)):
				if (original.global_basis * normals[j]).normalized().y > .32:
					spots.append(original.to_global(pts[j]))


func setup(house: House) -> void:
	var yards: Dictionary = house.layout.get("leaf_yards", {})
	for room: String in yards:
		var yard := house.get_node_or_null(room)
		if not yard:
			continue
		for tree: Dictionary in yards[room].trees:
			var wood := yard.find_child(tree.name + " trunk", true, false) as MeshInstance3D
			var leaves := yard.find_child(tree.name, true, false) as MeshInstance3D
			if not wood or not leaves:
				continue
			var entry := TreeLoad.new()
			entry.paint.shader = preload("res://shaders/branch_snow.gdshader")
			entry.add(wood, true)
			entry.add(leaves, false)
			trees.append(entry)


func change(next: int) -> void:
	level = next
	for tree in trees:
		tree.show(COVER[level] * .86)


func sunlight(value: float) -> void:
	for tree in trees:
		tree.paint.set_shader_parameter("light", value)


func advance(dt: float) -> void:
	_elapsed += dt
	if _elapsed < .45:
		return
	for tree in trees:
		if tree.load < COVER[level]:
			tree.show(minf(COVER[level], tree.load + _elapsed * (.004 + .003 * level)))
	_elapsed = 0


# Called after real contact, never for a pass through the tree's bounds.
func shake(p: Vector3, strength: float, play: Node) -> bool:
	if strength < .65:
		return false
	for tree in trees:
		if not tree.wood.grow(.06).has_point(p) and not tree.leaves.grow(.06).has_point(p):
			continue
		if tree.load < .06 or tree.spots.is_empty():
			return true
		var lost := tree.load * lerpf(.12, .98, smoothstep(1.0, 6.4, strength))
		tree.show(tree.load - lost)
		for i in clampi(ceili(38 * lost), 2, 38):
			var point := tree.spots[randi() % tree.spots.size()]
			var away := (point - tree.wood.get_center()).normalized()
			var push := Vector3(away.x, randf_range(-.18, .4), away.z) * randf_range(.45, 1.4)
			play.launch(point + Vector3.UP * .06, push, randf_range(.034, .112), play.CASCADE)
		if lost > .04:
			Sounds.play("snow_shed", p, lerpf(-12, -1, lost), randf_range(.9, 1.07))
		return true
	return false
