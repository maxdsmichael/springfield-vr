extends RefCounted
## One static surface. Local +Z points out of the current facade.

const Paints := preload("res://town/exteriors/paints.gd")

var frame := Transform3D.IDENTITY
var land: RefCounted      # set to app.terrain to lay the finished mesh over the hills
var streets := false       # the mesh is the roadway and its kerbs
var eave := INF    # Only building batches mark exposed roof faces.
# For the fire (town/kindling.gd): whose building the next faces are, and what they are made of. A script
# that keeps its paints in named constants gives them in `paints` (Paints.of), and need not say it.
var lot := ""
var paints := {}
var marks: Array = []      # [first corner, lot, stuff], one for each run of faces
var said := &""            # what of() said last
var mesh: ArrayMesh        # once it is baked
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func mesh_with(paint: Material) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, paint)
	return mesh


func bake(parent: Node, label: String, paint: Material, distance: float, cast_shadows := true) -> void:
	if _points.is_empty():
		return
	if land:
		var laid: Array = land.drape([_points, _normals, _colors, _indices], streets)
		_points = laid[0]
		_normals = laid[1]
		_colors = laid[2]
		_indices = laid[3]
	mesh = mesh_with(paint)
	if marks.is_empty():
		Paints.note(mesh, _points, _indices, _colors)
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.set_meta(&"no_ink", true)
	if distance > 0:
		# Godot measures from the centre. The near edge of a block can
		# already be across the street when the centre is still far away.
		var radius := mesh.get_aabb().size.length() * .5
		var margin := clampf(distance * .18, 3., 24.)
		instance.visibility_range_end = distance + radius + margin
		instance.visibility_range_end_margin = margin
		if RenderingServer.get_current_rendering_method() == "forward_plus":
			instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if distance > 0 or not cast_shadows:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


# What the next faces are made of: a name from lib/fuel.gd, or nothing for what no fire can reach. Gives
# back what it was.
func of(stuff: StringName) -> StringName:
	var was := said
	said = stuff
	mark(stuff)
	return was


func mark(stuff: StringName) -> void:
	if not marks.is_empty():
		var last: Array = marks[-1]
		if last[1] == lot and last[2] == stuff:
			return
		if last[0] == _indices.size():
			marks.pop_back()
	marks.append([_indices.size(), lot, stuff])


# Specify faces counterclockwise from outside. Reverse for Godot's front face.
func face(a: Vector3, b: Vector3, c: Vector3, tint: Color, d := Vector3.INF) -> void:
	if not paints.is_empty():
		mark(Paints.stuff_of(tint, paints, said))
	var i := _points.size()
	var normal := frame.basis * (b - a).cross(c - a).normalized()
	var start := frame * a
	if start.y >= eave and normal.y > .1:
		tint.a = .93
	_points.push_back(start)
	_points.push_back(frame * b)
	_points.push_back(frame * c)
	_normals.push_back(normal)
	_normals.push_back(normal)
	_normals.push_back(normal)
	_colors.push_back(tint)
	_colors.push_back(tint)
	_colors.push_back(tint)
	_indices.push_back(i)
	_indices.push_back(i + 2)
	_indices.push_back(i + 1)
	if d != Vector3.INF:
		_points.push_back(frame * d)
		_normals.push_back(normal)
		_colors.push_back(tint)
		_indices.push_back(i)
		_indices.push_back(i + 3)
		_indices.push_back(i + 2)


func panel(x: float, y: float, z: float, w: float, h: float, tint: Color) -> void:
	var corner := Vector3(x - w * 0.5, y - h * 0.5, z)
	var right := Vector3(w, 0, 0)
	var up := Vector3(0, h, 0)
	face(corner, corner + right, corner + right + up, tint, corner + up)


# The wall and its trim can have different extents. Clip each independently
# against the same openings, including cuts that straddle a seam.
func pierced(x: float, y: float, z: float, w: float, h: float, tint: Color, holes: Array) -> void:
	var pieces: Array[Rect2] = [Rect2(x - w * .5, y - h * .5, w, h)]
	for hole: Rect2 in holes:
		for i in range(pieces.size() - 1, -1, -1):
			var r := pieces[i]
			if not r.intersects(hole):
				continue
			var cut := r.intersection(hole)
			pieces.remove_at(i)
			if cut.position.x - r.position.x > .0001:
				pieces.append(Rect2(r.position.x, r.position.y, cut.position.x - r.position.x, r.size.y))
			if r.end.x - cut.end.x > .0001:
				pieces.append(Rect2(cut.end.x, r.position.y, r.end.x - cut.end.x, r.size.y))
			if cut.position.y - r.position.y > .0001:
				pieces.append(Rect2(cut.position.x, r.position.y, cut.size.x, cut.position.y - r.position.y))
			if r.end.y - cut.end.y > .0001:
				pieces.append(Rect2(cut.position.x, cut.end.y, cut.size.x, r.end.y - cut.end.y))
	for r in pieces:
		panel(r.get_center().x, r.get_center().y, z, r.size.x, r.size.y, tint)


func box(at: Vector3, size: Vector3, tint: Color) -> void:
	var a := at - size * 0.5
	var x := Vector3(size.x, 0, 0)
	var y := Vector3(0, size.y, 0)
	var z := Vector3(0, 0, size.z)
	var b := a + x + y + z
	face(a, a + y, a + x + y, tint, a + x)
	face(a, a + z, a + y + z, tint, a + y)
	face(a, a + x, a + x + z, tint, a + z)
	face(b, b - x, b - x - y, tint, b - y)
	face(b, b - y, b - y - z, tint, b - z)
	face(b, b - z, b - z - x, tint, b - x)


# Flatten the font outlines into the same batch as their signboard.
func lettering(words: String, at: Vector3, width: float, height: float, tint: Color) -> void:
	var text := TextMesh.new()
	text.font = ThemeDB.fallback_font
	text.font_size = 64
	text.curve_step = 1.5
	text.depth = 0
	text.text = words
	var bounds := text.get_aabb()
	var scale := minf(width / bounds.size.x, height / bounds.size.y)
	var triangles := text.get_faces()
	var offset := at - bounds.get_center() * scale
	for i in range(0, triangles.size(), 3):
		face(offset + triangles[i] * scale, offset + triangles[i+2] * scale,
				offset + triangles[i+1] * scale, tint)
