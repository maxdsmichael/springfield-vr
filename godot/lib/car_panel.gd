# Dash parts are laid out in millimetres looking forward from the seats.
# Positive Z faces the driver. A fixed assembly shares one vertex-coloured
# surface, including its raised rims, recessed faces and printed markings.
extends RefCounted

const FINISH := preload("res://shaders/pc_furniture.gdshader")
const INK := Color("#241D30")
const BLACK := Color("#171522")
const CREAM := Color("#FFF0C4")
const STEEL := Color("#BEC8CB")
const EDGE := Color("#F7EEE0")
const RED := Color("#FF673F")
const SLATE := Color("#524559")

var paint := material()
var _tool := SurfaceTool.new()


static func material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FINISH
	mat.set_shader_parameter("tint", Color.WHITE)
	return mat


func _init() -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func finish(parent: Node3D, title: String, at := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	_tool.index()
	part.mesh = _tool.commit()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	part.material_override = paint
	part.name = title
	part.position = at * .001
	part.set_meta("no_ink", true)
	parent.add_child(part)
	return part


# The furniture shader takes roughness and lamp transmission from UV.
func _ink(colour: Color, light: float, polish: float) -> void:
	_tool.set_color(colour.srgb_to_linear())
	_tool.set_uv(Vector2(1.0 - polish, light))


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tool.set_normal((c - a).cross(b - a).normalized())
	_tool.add_vertex(a * .001)
	_tool.add_vertex(b * .001)
	_tool.add_vertex(c * .001)
	_tool.add_vertex(a * .001)
	_tool.add_vertex(c * .001)
	_tool.add_vertex(d * .001)


func _band(back: PackedVector3Array, front: PackedVector3Array) -> void:
	for i in back.size():
		var j := (i + 1) % back.size()
		_quad(back[i], front[i], front[j], back[j])


func _cap(rim: PackedVector3Array, at: Vector3) -> void:
	_tool.set_normal(Vector3.BACK)
	for i in rim.size():
		_tool.add_vertex(at * .001)
		_tool.add_vertex(rim[(i + 1) % rim.size()] * .001)
		_tool.add_vertex(rim[i] * .001)


func _outline(at: Vector3, width: float, height: float, r: float, steps: int) -> PackedVector3Array:
	var points := PackedVector3Array()
	var extents := Vector3(width * .5 - r, height * .5 - r, 0)
	for i in 4:
		var corner := at + extents * Vector3(1 if i == 0 or i == 3 else -1, 1 if i < 2 else -1, 0)
		for j in steps + 1:
			var a := (i + float(j) / steps) * PI * .5
			points.append(corner + Vector3(cos(a), sin(a), 0) * r)
	return points


# The given point is on the front face. Bevel the leading edge and darken
# the returns so small switches stay legible in shadow inside the garage.
func panel(at: Vector3, width: float, height: float, r: float, depth: float,
		colour: Color, bevel := 1.0, light := 0.0) -> void:
	var steps := 5 if r > 6.0 else 3
	var cut := minf(minf(r * .8, depth * .75), bevel)
	var edge := _outline(at - Vector3.BACK * cut, width, height, r, steps)
	if depth > 0:
		_ink(colour.darkened(.26), light * .5, .28)
		_band(_outline(at - Vector3.BACK * depth, width, height, r, steps), edge)
	if cut > 0:
		var face := _outline(at, width - 2 * cut, height - 2 * cut, r - cut, steps)
		_ink(colour.lightened(.17), light, .65)
		_band(edge, face)
		edge = face
	_ink(colour, light, .32)
	_cap(edge, at)


func _circle(at: Vector3, r: float, n: int) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in n:
		var a := TAU * i / n
		points.append(at + Vector3(cos(a), sin(a), 0) * r)
	return points


func disc(at: Vector3, r: float, depth: float, colour: Color, light := 0.0) -> void:
	var n := 48 if r > 30.0 else (28 if r > 7.0 else 16)
	var rim := _circle(at, r, n)
	if depth > 0:
		_ink(colour.darkened(.21), light, .48)
		_band(_circle(at - Vector3.BACK * depth, r, n), rim)
	_ink(colour, light, .44)
	_cap(rim, at)


func ring(at: Vector3, outer: float, inner: float, colour: Color, rise := 0.0, light := 0.0) -> void:
	var n := 48 if outer > 30.0 else (28 if outer > 7.0 else 16)
	_ink(colour, light, .76)
	_band(_circle(at, outer, n), _circle(at + Vector3.BACK * rise, inner, n))


func line(at: Vector3, a: Vector2, b: Vector2, width: float, colour: Color, light := 0.0) -> void:
	var offset := (b - a).normalized().orthogonal() * (width * .5)
	var u := Vector3(offset.x, offset.y, 0)
	var start := at + Vector3(a.x, a.y, 0)
	var end := at + Vector3(b.x, b.y, 0)
	_ink(colour, light, .14)
	_quad(start + u, start - u, end - u, end + u)


func stroke(at: Vector3, points: PackedVector2Array, width: float, colour: Color, light := 0.0) -> void:
	for i in range(1, points.size()):
		var extra := (points[i] - points[i-1]).normalized() * width * .28
		line(at, points[i-1] - extra, points[i] + extra, width, colour, light)


func screw(at: Vector3, angle := .55) -> void:
	disc(at, 3.2, 1.2, INK)
	disc(at + Vector3.BACK * .4, 2.65, .45, STEEL)
	var slot := Vector2.RIGHT.rotated(angle) * 2
	line(at + Vector3.BACK * .6, -slot, slot, 1.1, BLACK)
