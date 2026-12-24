# Posters on a wall and dresses on a rail: fixed things so thin that a fire leaves nothing of them. The
# house draws them together with the rest of their room (House._batch_static_rooms), and their outlines
# with the room's one outline. So that they can burn away, it is noted as the house is built which corners
# of those big meshes are theirs. The first time one blackens it is taken out of them and drawn by itself,
# and Tidy puts it back. Until then it costs nothing: no draw call, and nothing to ask.
extends RefCounted

const Fuel := preload("res://lib/fuel.gd")


# Whether a fire leaves nothing of it: paper or cloth, thin, and hanging. A rug or a folded towel lies on
# something, and blackens. An awning slants, and says so itself.
static func burns_away(mesh: MeshInstance3D) -> bool:
	if mesh.has_meta(&"hangs"):
		return true
	var size := (mesh.global_transform * mesh.mesh.get_aabb()).size
	var thin := minf(size.x, size.z)
	return thin < 0.15 and size.y > thin * 2.0 and Fuel.of(Fuel.of_part(mesh)).eaten


# `corners` of the triangles of `mesh`, from the `from`th on, draw this sheet.
static func note(sheet: MeshInstance3D, mesh: Mesh, surface: int, from: int, corners: PackedInt32Array) -> void:
	var wide := 2 if mesh.surface_get_array_len(surface) <= 65536 else 4   # bytes the renderer keeps for each
	var bytes := corners.to_byte_array()
	if wide == 2:
		bytes.resize(corners.size() * 2)
		for i in corners.size():
			bytes.encode_u16(i * 2, corners[i])
	var spans: Array = sheet.get_meta(&"drawn_in", [])
	spans.append([mesh, surface, from * wide, bytes])
	sheet.set_meta(&"drawn_in", spans)


# The same for the room's outline `of`: the triangles that lie wholly in the sheet's box. They are copied
# too, for the outline it wears when it is drawn by itself.
static func note_outline(sheet: MeshInstance3D, of: MeshInstance3D, house: Node) -> void:
	var arrays := of.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var to_sheet := sheet.global_transform.affine_inverse() * of.global_transform
	var box := sheet.mesh.get_aabb().grow(0.003)
	var inside := PackedByteArray()
	inside.resize(points.size())
	for i in points.size():
		inside[i] = int(box.has_point(to_sheet * points[i]))
	var own := PackedInt32Array()
	var from := -1
	for i in range(0, corners.size() + 1, 3):
		var its := i < corners.size() and inside[corners[i]] + inside[corners[i + 1]] + inside[corners[i + 2]] == 3
		if its and from < 0:
			from = i
		elif not its and from >= 0:
			note(sheet, of.mesh, 0, from, corners.slice(from, i))
			own.append_array(corners.slice(from, i))
			from = -1
	if own.is_empty():
		return
	var line := of.name == &"Lines"
	var mine := MeshInstance3D.new()   # without its mesh until then: it draws nothing
	mine.name = "Lines" if line else "InkHull"
	mine.material_override = of.material_override
	mine.layers = sheet.layers
	mine.extra_cull_margin = of.extra_cull_margin
	mine.visible = of.visible
	mine.set_meta(&"outline", _cut(arrays, own, to_sheet))
	sheet.add_child(mine)
	(house.line_nodes if line else house.ink_nodes).append(mine)


static func _cut(arrays: Array, corners: PackedInt32Array, to: Transform3D) -> ArrayMesh:
	var ends: Variant = arrays[Mesh.ARRAY_CUSTOM0]   # an edge knows its other end (House._line_mesh)
	var ways: Variant = arrays[Mesh.ARRAY_NORMAL]
	var new := {}
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var other := PackedFloat32Array()
	var index := PackedInt32Array()
	for c in corners:
		if not new.has(c):
			new[c] = points.size()
			points.append(to * (arrays[Mesh.ARRAY_VERTEX][c] as Vector3))
			if ways:
				normals.append((to.basis * (ways[c] as Vector3)).normalized())
			if ends:
				var end := to * Vector3(ends[c * 4], ends[c * 4 + 1], ends[c * 4 + 2])
				other.append_array([end.x, end.y, end.z, ends[c * 4 + 3]])
		index.append(new[c])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = points
	out[Mesh.ARRAY_INDEX] = index
	if ways:
		out[Mesh.ARRAY_NORMAL] = normals
	if ends:
		out[Mesh.ARRAY_CUSTOM0] = other
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if ends else 0)
	return mesh


static func take_out(sheet: MeshInstance3D, view: Node, room: String) -> void:
	_draw_there(sheet, false)
	RenderingServer.instance_set_base(sheet.get_instance(), sheet.mesh.get_rid())
	sheet.remove_meta(&"batched")
	if not sheet.has_meta(&"taken_out"):   # parked until now: from here on it is switched with its room
		sheet.set_meta(&"taken_out", true)
		if view.on and not room.is_empty():
			view._join(view._key_of[room], view._index(sheet))
	for child in sheet.get_children():
		if child.has_meta(&"outline"):
			child.mesh = child.get_meta(&"outline")


static func put_back(sheet: MeshInstance3D) -> void:
	for child in sheet.get_children():
		if child.has_meta(&"outline"):
			child.mesh = null
	RenderingServer.instance_set_base(sheet.get_instance(), RID())
	sheet.set_meta(&"batched", true)
	_draw_there(sheet, true)


# A plant near the eye is one of many copies of one mesh too (meta `copy_of`: that MultiMesh and its number).
static func _draw_there(sheet: MeshInstance3D, on: bool) -> void:
	if sheet.has_meta(&"copy_of"):
		var copy: Array = sheet.get_meta(&"copy_of")
		if not on:
			sheet.set_meta(&"was", copy[0].get_instance_custom_data(copy[1]))
		var was: Color = sheet.get_meta(&"was")
		copy[0].set_instance_custom_data(copy[1], was if on else Color(was.r, was.g, was.b, 2.0))
	for span: Array in sheet.get_meta(&"drawn_in"):
		var bytes: PackedByteArray = span[3]
		if not on:   # triangles with all three corners in one place draw nothing
			bytes = PackedByteArray()
			bytes.resize(span[3].size())
		RenderingServer.mesh_surface_update_index_region(span[0].get_rid(), span[1], span[2], bytes)
