# What never moves against each other is drawn at once. The renderer draws each surface of a mesh by itself, in the picture and
# again in every map of the sun's shadow, and each label by itself too. Nothing here changes what you see.
extends RefCounted

const STEP := 1.5      # two of the lighter copies for a distance are at least so far apart


# The first of `surfaces` takes in the others, and the rest come after it in their order. UV.x of each corner says which of
# them it came from, by its place in the list. That is all UV knows from then on, and there is no TANGENT any more: the shader
# must need neither. `lighter`: with the copies for a distance that the import has made.
static func surfaces(mesh: ArrayMesh, of: Array, lighter := true) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var numbers := PackedVector2Array()
	var own := PackedFloat32Array()
	var parts := []                       # of each surface: [from which edge length on, its triangles], the full one first
	for k in of.size():
		var data := mesh.surface_get_arrays(of[k])
		var first := points.size()
		points.append_array(data[Mesh.ARRAY_VERTEX])
		normals.append_array(data[Mesh.ARRAY_NORMAL])
		var count := points.size() - first
		if data[Mesh.ARRAY_COLOR] == null:
			var white := PackedColorArray()
			white.resize(count)
			white.fill(Color.WHITE)
			tints.append_array(white)
		else:
			tints.append_array(data[Mesh.ARRAY_COLOR])
		var number := PackedVector2Array()
		number.resize(count)
		number.fill(Vector2(k, 0))
		numbers.append_array(number)
		if data[Mesh.ARRAY_CUSTOM0] != null:
			own.append_array(data[Mesh.ARRAY_CUSTOM0])
		own.resize(points.size() * 4)     # nothing special reads as zeros (Stuff.mark)
		var full: PackedInt32Array = PackedInt32Array(range(count)) if data[Mesh.ARRAY_INDEX] == null else data[Mesh.ARRAY_INDEX]
		var copies := [[0.0, _moved(full, first)]]
		if lighter:
			var raw := RenderingServer.mesh_get_surface(mesh.get_rid(), of[k])
			for one: Dictionary in raw.get("lods", []):
				copies.append([one.edge_length, _moved(_whole(one.index_data, count), first)])
		parts.append(copies)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = tints
	arrays[Mesh.ARRAY_TEX_UV] = numbers
	arrays[Mesh.ARRAY_CUSTOM0] = own
	arrays[Mesh.ARRAY_INDEX] = _at(parts, 0.0)
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], _lighter(parts), Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	made.surface_set_name(0, mesh.surface_get_name(of[0]))
	made.surface_set_material(0, mesh.surface_get_material(of[0]))
	for s in mesh.get_surface_count():
		if s in of:
			continue
		var raw := RenderingServer.mesh_get_surface(mesh.get_rid(), s)
		var lods := {}
		for one: Dictionary in raw.get("lods", []):
			lods[one.edge_length] = _whole(one.index_data, raw.vertex_count)
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(s), [], lods if lighter else {}, Stuff.kept(mesh, s))
		made.surface_set_name(made.get_surface_count() - 1, mesh.surface_get_name(s))
		made.surface_set_material(made.get_surface_count() - 1, mesh.surface_get_material(s))
	return made


# Where one surface gets lighter, all of them show what they would show there by themselves.
static func _lighter(parts: Array) -> Dictionary:
	var edges := []
	for copies: Array in parts:
		for one: Array in copies.slice(1):
			edges.append(one[0])
	edges.sort()
	var lods := {}
	var last := 0.0
	for edge: float in edges:
		if edge >= last * STEP:
			lods[edge] = _at(parts, edge)
			last = edge
	return lods


static func _at(parts: Array, edge: float) -> PackedInt32Array:
	var all := PackedInt32Array()
	for copies: Array in parts:
		var best := 0
		for i in copies.size():
			if copies[i][0] <= edge:
				best = i
		all.append_array(copies[best][1])
	return all


static func _moved(ids: PackedInt32Array, by: int) -> PackedInt32Array:
	if by:
		for i in ids.size():
			ids[i] += by
	return ids


# The renderer keeps the corners of a small mesh as numbers of two bytes.
static func _whole(data: PackedByteArray, corners: int) -> PackedInt32Array:
	if corners > 65536:
		return data.to_int32_array()
	var ids := PackedInt32Array()
	ids.resize(data.size() / 2)
	for i in ids.size():
		ids[i] = data.decode_u16(i * 2)
	return ids


# Words that stand still beside each other become one drawing, on `sheet`: labels of CarTrim.letter, which differ only in what
# they say. They stay, but are not seen. A label has no corners before it has been in the tree for a frame. It makes its paint
# anew whenever the window changes its size, so the drawing has a paint of its own with the same picture of the letters.
static func words(labels: Array, sheet: MeshInstance3D) -> void:
	var pages := {}                       # the picture some letters are in -> all their corners
	var from := sheet.global_transform.affine_inverse()
	for label: Label3D in labels:
		var drawn := label.get_base()
		if RenderingServer.mesh_get_surface_count(drawn) != 1:
			continue
		var page: Variant = RenderingServer.material_get_param(RenderingServer.mesh_surface_get_material(drawn, 0), "texture_albedo")
		var data := RenderingServer.mesh_surface_get_arrays(drawn, 0)
		data[Mesh.ARRAY_VERTEX] = from * label.global_transform * (data[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		if not pages.has(page):
			pages[page] = data
		else:
			var all: Array = pages[page]
			data[Mesh.ARRAY_INDEX] = _moved(data[Mesh.ARRAY_INDEX], all[Mesh.ARRAY_VERTEX].size())
			for kind in Mesh.ARRAY_MAX:
				if all[kind] != null:
					var longer: Variant = all[kind]
					longer.append_array(data[kind])
					all[kind] = longer
		label.hide()
	var mesh := ArrayMesh.new()
	for page: Variant in pages:
		var paint := StandardMaterial3D.new()          # a label's own settings, so its shader is there already
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		RenderingServer.material_set_param(paint.get_rid(), "texture_albedo", page)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pages[page])
		mesh.surface_set_material(mesh.get_surface_count() - 1, paint)
	sheet.mesh = mesh
