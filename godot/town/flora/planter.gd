## Collects plants, then draws them in as few pieces as it can. Near you each kind is a MultiMesh for
## every NEAR_CELL metres. Beyond DETAIL all kinds in a FAR_CELL square are one plain mesh, which also
## casts the shadows. The shader hides whichever of the two is not wanted, so nothing runs in between.
extends RefCounted

const Stock := preload("res://town/flora/stock.gd")

var _plots := {}     # [cell, kind] -> list of [variant, transform, seed, planting]
var count := 0


# `stretch` widens a hedge or flattens a bush. A basis in `lean` replaces the plain turn, for a fence on a slope.
func add(kind: StringName, position: Vector3, yaw: float, size: float, seed: int,
		stretch := Vector3.ONE, lean := Basis.IDENTITY) -> void:
	var variant := posmod(seed, Stock.VARIANTS.get(kind, 1))
	var at := Transform3D(lean * Basis(Vector3.UP, yaw) * Basis.from_scale(stretch * size), position)
	var key := [Vector2i((Vector2(position.x, position.z) / Stock.NEAR_CELL).floor()), kind]
	if not _plots.has(key):
		_plots[key] = []
	var planting := [position, size, seed, at.basis, variant]
	_plots[key].append([variant, at, seed, planting])
	count += 1
	Stock.rooted.get_or_add(kind, []).append(planting)


# `distance` is where even the plain copies stop. 0 keeps them to the horizon.
func finish(parent: Node, label: String, distance: float) -> void:
	var root := Node3D.new()
	root.name = label
	root.set_meta(&"no_ink", true)
	parent.add_child(root)
	Stock.paints()
	var far := {}
	for key: Array in _plots:
		var shapes := _shapes(_plots[key])
		for variant: int in shapes:
			if key[1] not in Stock.Growth.TIMBER:
				_group(root, [key[0], key[1], variant], shapes[variant])
			if key[1] in Stock.SMALL:
				continue
			for item: Array in shapes[variant]:
				var cell := [Vector2i((Vector2(item[1].origin.x, item[1].origin.z) / Stock.FAR_CELL).floor()), key[1] in Stock.LOW]
				if not far.has(cell):
					far[cell] = []
				far[cell].append([key[1], variant, item[1], item[2], item[3]])
	for cell: Array in far:
		_merge(root, cell[0], far[cell], distance, cell[1])
	_plots.clear()


# Every shape in a patch is one more draw. A patch with a few oaks in it makes do with the shape most
# of them have, because their turn, size and colour already tell them apart.
static func _shapes(list: Array) -> Dictionary:
	var shapes := {}
	for item: Array in list:
		if not shapes.has(item[0]):
			shapes[item[0]] = []
		shapes[item[0]].append(item)
	var order := shapes.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return shapes[a].size() > shapes[b].size())
	for variant: int in order.slice(ceili(list.size() / 14.0)):
		# Props on branches need the tree that will actually be drawn.
		for item: Array in shapes[variant]:
			item[3][4] = order[0]
		shapes[order[0]].append_array(shapes[variant])
		shapes.erase(variant)
	return shapes


static func _group(root: Node3D, key: Array, list: Array) -> void:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_custom_data = true
	copies.mesh = Stock.plant(key[1], key[2]).mesh
	copies.instance_count = list.size()
	var small: bool = key[1] in Stock.SMALL
	var early: bool = key[1] in Stock.EARLY
	for i in list.size():
		copies.set_instance_transform(i, list[i][1])
		var what := _traits(list[i][2])
		what.b = 1.0 if small else 0.25 if early else 0.0
		copies.set_instance_custom_data(i, what)
		list[i][3].append_array([copies, i])   # for a fire: which copy it is
	var patch := MultiMeshInstance3D.new()
	patch.name = "%s %d %d %d" % [key[1], key[2], key[0].x, key[0].y]
	patch.multimesh = copies
	patch.material_override = Stock.close
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Measured from the middle of the group. The shader ends each plant at its own distance.
	patch.visibility_range_end = copies.get_aabb().size.length() * 0.5 + (Stock.SMALL_REACH if small else Stock.DETAIL * 0.5 if early else Stock.DETAIL)
	patch.extra_cull_margin = 0.4 if small else 1.5
	root.add_child(patch)


static func _merge(root: Node3D, cell: Vector2i, list: Array, distance: float, low := false) -> void:
	var a := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedVector2Array(), PackedVector3Array()]
	var roots := PackedColorArray()    # four floats for each corner: where it is rooted, its swatch, its seed (one more for EARLY)
	var fill := PackedColorArray()
	var mesh := ArrayMesh.new()
	for item: Array in list:
		var plain: Array = Stock.plant(item[0], item[1]).plain
		var at: Transform3D = item[2]
		var first: Vector3 = Vector3.ONE * a[0].size()
		if item.size() > 4 and item[4].size() > 5:   # and where the plain one is
			item[4].append_array([mesh, a[5].size() * 3, a[0].size()])
		a[0].append_array(at * (plain[0] as PackedVector3Array))
		a[1].append_array(Transform3D(at.basis.inverse().transposed(), Vector3.ZERO) * (plain[1] as PackedVector3Array))
		a[2].append_array(plain[2])
		a[3].append_array(plain[3])
		a[4].append_array(Transform2D(Vector2.RIGHT, Vector2.DOWN * at.basis.y.length(), Vector2.ZERO) * (plain[4] as PackedVector2Array))
		a[5].append_array(Transform3D(Basis.IDENTITY, first) * (plain[5] as PackedVector3Array))
		var what := _traits(item[3])
		fill.resize(plain[0].size())
		fill.fill(Color(at.origin.x, at.origin.z, what.g, what.r + float(item[0] in Stock.EARLY)))
		roots.append_array(fill)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = a[0]
	arrays[Mesh.ARRAY_NORMAL] = a[1]
	arrays[Mesh.ARRAY_COLOR] = a[2]
	arrays[Mesh.ARRAY_TEX_UV] = a[3]
	arrays[Mesh.ARRAY_TEX_UV2] = a[4]
	arrays[Mesh.ARRAY_CUSTOM0] = roots.to_byte_array().to_float32_array()
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(Array((a[5] as PackedVector3Array).to_byte_array().to_float32_array()))
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.surface_set_material(0, Stock.afar)
	var patch := MeshInstance3D.new()
	patch.name = "%s %d %d" % ["Low" if low else "Plain", cell.x, cell.y]
	if low:
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.mesh = mesh
	patch.extra_cull_margin = 1.5
	if distance > 0.0:
		patch.visibility_range_end = distance + mesh.get_aabb().size.length() * 0.5
	root.add_child(patch)


# What makes one plant differ from its twin: its own moment in the wind, and its autumn colour.
# The swatch is the one Seasons.crown keeps in the alpha of a batch.
static func _traits(seed: int) -> Color:
	return Color(float(posmod(hash(seed), 997)) / 997.0, posmod(seed, 61) / 60.0, 0, 0)
