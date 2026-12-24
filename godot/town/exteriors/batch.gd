extends RefCounted
## One static surface. Local +Z points out of the current facade.

var frame := Transform3D.IDENTITY
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func bake(parent: Node, label: String, paint: Material, distance: float) -> void:
	if _points.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, paint)
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.set_meta(&"no_ink", true)
	if distance > 0:
		instance.visibility_range_end = distance
		instance.visibility_range_end_margin = 12.0
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


# Specify faces counterclockwise from outside. Reverse for Godot's front face.
func face(a: Vector3, b: Vector3, c: Vector3, tint: Color, d := Vector3.INF) -> void:
	var i := _points.size()
	var normal := frame.basis * (b - a).cross(c - a).normalized()
	_points.push_back(frame * a)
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

