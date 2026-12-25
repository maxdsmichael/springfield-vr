extends RefCounted
## One static surface. Local +Z points out of the current facade.

const Soft := preload("res://lib/soft_shapes.gd")

var frame := Transform3D.IDENTITY
var land: RefCounted      # set to app.terrain to lay the finished mesh over the hills
var streets := false       # the mesh is the roadway and its kerbs
var eave := INF    # Only building batches mark exposed roof faces.
## What each colour is painted on: {OAK: "oak", BRASS: "brass"} (docs/materials.md). Set it before drawing.
## "oak/y": where a single face shows it, the grain runs along the frame's y. A box or a tube knows its own way.
var made := {}:
	set(table):
		made = table if Stuff.on() else {}
		_known.clear()
var _known := {}          # colour -> its word in `made`
## Cuts back the edges of every box from now on by this many metres, so that they catch the light. A box keeps its 24
## corners. It is for things that stand free: where boxes lie side by side as one wall, the cut would show as a groove.
var edge := 0.0
var _own := PackedFloat32Array()   # four a corner: where in its piece it is, and of which stuff (lib/pc_stuff.gd)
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
	var kept := 0
	if _own:
		_own.resize(_points.size() * 4)
		arrays[Mesh.ARRAY_CUSTOM0] = _own
		kept = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, kept)
	mesh.surface_set_material(0, paint)
	return mesh


func bake(parent: Node, label: String, paint: Material, distance: float, cast_shadows := true) -> void:
	if _points.is_empty():
		return
	if land:
		if _own:
			_own.resize(_points.size() * 4)
		var laid: Array = land.drape([_points, _normals, _colors, _indices, _own], streets)
		_points = laid[0]
		_normals = laid[1]
		_colors = laid[2]
		_indices = laid[3]
		_own = laid[4]
	var mesh := mesh_with(paint)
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


# Specify faces counterclockwise from outside. Reverse for Godot's front face.
func face(a: Vector3, b: Vector3, c: Vector3, tint: Color, d := Vector3.INF) -> void:
	_face(a, b, c, tint, d)
	if made:
		_piece(_points.size() - (3 if d == Vector3.INF else 4), Vector3.RIGHT, true)


# The corners from `first` on are one piece, with its grain along this axis of the frame.
func _piece(first: int, along: Vector3, stays := false) -> void:
	var middle := frame.origin if stays else _points[first]
	while first < _points.size():
		var tint := _colors[first]
		var end := first + 1
		while end < _points.size() and _colors[end] == tint:
			end += 1
		if not _known.has(tint):
			_known[tint] = Stuff.find(made, tint)
		var word: String = _known[tint]
		if word:
			var way := "xyz".find(word.get_slice("/", 1)) if "/" in word else -1
			Stuff.mark(_own, _points, first, end, Stuff.kind(word.get_slice("/", 0)), frame.basis,
					Basis.IDENTITY[way] if stays and way >= 0 else along, middle, stays)
		first = end


func _face(a: Vector3, b: Vector3, c: Vector3, tint: Color, d: Vector3) -> void:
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
	_face(corner, corner + right, corner + right + up, tint, corner + up)
	if made:
		_piece(_points.size() - 4, Vector3.RIGHT if w >= h else Vector3.UP, true)


# The panel just drawn is a window pane. Each corner says where in the pane it is and how big the pane
# is, in metres from its middle, so the glass can draw what the air indoors leaves round its rim
# (town/lights/glazing.gdshader). A batch that does this is not also painted by `made`.
func window_pane(w: float, h: float) -> void:
	var first := (_points.size() - 4) * 4
	_own.resize(_points.size() * 4)
	for corner in 4:
		_own[first + corner * 4] = w * (-.5 if corner == 0 or corner == 3 else .5)
		_own[first + corner * 4 + 1] = h * (-.5 if corner < 2 else .5)
		_own[first + corner * 4 + 2] = w * .5
		_own[first + corner * 4 + 3] = h * .5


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
	if edge > 0.0:
		_soft_box(at, size.abs() * .5, tint)
		return
	var a := at - size * 0.5
	var x := Vector3(size.x, 0, 0)
	var y := Vector3(0, size.y, 0)
	var z := Vector3(0, 0, size.z)
	var b := a + x + y + z
	_face(a, a + y, a + x + y, tint, a + x)
	_face(a, a + z, a + y + z, tint, a + y)
	_face(a, a + x, a + x + z, tint, a + z)
	_face(b, b - x, b - x - y, tint, b - y)
	_face(b, b - y, b - y - z, tint, b - z)
	_face(b, b - z, b - z - x, tint, b - x)
	if made:
		_piece(_points.size() - 24, Basis.IDENTITY[size.abs().max_axis_index()])


func _soft_box(at: Vector3, half: Vector3, tint: Color) -> void:
	var first := _points.size()
	for corner in Soft.corners(half, edge):
		var n := first + corner[0] as int
		_points.push_back(frame * (at + corner[1]))
		_normals.push_back(frame.basis * corner[2])
		var top: bool = _points[n].y >= eave and _normals[n].y > .1
		_colors.push_back(Color(tint, .93) if top else tint)
	for i in Soft.triangles:
		_indices.push_back(first + i)
	if made:
		_piece(first, Basis.IDENTITY[half.max_axis_index()])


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
		_face(offset + triangles[i] * scale, offset + triangles[i+2] * scale,
				offset + triangles[i+1] * scale, tint, Vector3.INF)
