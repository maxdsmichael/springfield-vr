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
# What each colour is made of (docs/materials.md). Printing and lamps stay plain.
var made := {INK: "dull_plastic", BLACK: "dull_plastic", SLATE: "dull_plastic", STEEL: "chrome", EDGE: "enamel", RED: "plastic", CREAM: "plain"}
var _known := {}
var _stuff := 0.0
var _tool := SurfaceTool.new()


static func material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FINISH
	mat.set_shader_parameter("tint", Color.WHITE)
	Stuff.give(mat)
	return mat


func _init() -> void:
	_begin()


func _begin() -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)


func finish(parent: Node3D, title: String, at := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	_tool.index()
	part.mesh = _tool.commit()
	_begin()
	part.material_override = paint
	part.name = title
	part.position = at * .001
	part.set_meta("no_ink", true)
	parent.add_child(part)
	return part


# A finished drawing (lib/pc_shapes/cabins.gd) becomes a piece of this part.
func take(d: RefCounted) -> void:
	var points: PackedVector3Array = d._points
	var normals: PackedVector3Array = d._normals
	var colours: PackedColorArray = d._colors
	var own: PackedFloat32Array = d._own
	own.resize(points.size() * 4)
	_tool.set_uv(Vector2(.68, 0))
	for i: int in d._indices:
		_tool.set_color(colours[i].srgb_to_linear())
		_tool.set_normal(normals[i])
		_tool.set_custom(0, Color(own[i * 4], own[i * 4 + 1], own[i * 4 + 2], own[i * 4 + 3]))
		_tool.add_vertex(points[i])


# The furniture shader takes roughness and lamp transmission from UV.
func _ink(colour: Color, light: float, polish: float) -> void:
	_tool.set_color(colour.srgb_to_linear())
	_tool.set_uv(Vector2(1.0 - polish, light))
	if not _known.has(colour):
		var word := Stuff.find(made, colour)
		_known[colour] = Stuff.kind(word) + .5 if word else 0.0
	_stuff = _known[colour]


func _corner(p: Vector3, normal: Vector3) -> void:
	p *= .001
	_tool.set_normal(normal)
	_tool.set_custom(0, Color(p.x, p.y, p.z, _stuff))
	_tool.add_vertex(p)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for p: Vector3 in [a, b, c, a, c, d]:
		_corner(p, normal)


# `from` and `to` are the normals of the two edges, so that a rim looks round.
func _band(back: PackedVector3Array, front: PackedVector3Array, from: PackedVector3Array, to: PackedVector3Array) -> void:
	for i in back.size():
		var j := (i + 1) % back.size()
		_corner(back[i], from[i])
		_corner(front[i], to[i])
		_corner(front[j], to[j])
		_corner(back[i], from[i])
		_corner(front[j], to[j])
		_corner(back[j], from[j])


func _cap(rim: PackedVector3Array) -> void:
	for i in range(1, rim.size() - 1):
		_corner(rim[0], Vector3.BACK)
		_corner(rim[i + 1], Vector3.BACK)
		_corner(rim[i], Vector3.BACK)


func _outline(at: Vector3, width: float, height: float, r: float, steps: int) -> PackedVector3Array:
	var points := PackedVector3Array()
	var extents := Vector3(width * .5 - r, height * .5 - r, 0)
	for i in 4:
		var corner := at + extents * Vector3(1 if i == 0 or i == 3 else -1, 1 if i < 2 else -1, 0)
		for j in steps + 1:
			var a := (i + float(j) / steps) * PI * .5
			points.append(corner + Vector3(cos(a), sin(a), 0) * r)
	return points


# The given point is on the front face. The leading edge is round. Darken
# the returns of small parts so switches stay legible in shadow inside the garage.
func panel(at: Vector3, width: float, height: float, r: float, depth: float,
		colour: Color, bevel := 1.0, light := 0.0) -> void:
	var steps := 1 if r <= 1.5 else 2 if r <= 6.0 else 3 if r <= 12.0 else 4 if r <= 25.0 else 6
	var cut := minf(minf(r * .8, depth * .75), bevel)
	var small := 1.0 if cut < 3.5 else 0.0
	var outs := _outline(Vector3.ZERO, 2, 2, 1, steps)
	# A thin plate lies on another one, so nobody sees its sides. Its round edge goes down to that one instead.
	var thin := depth < cut + 6.0
	var deep := minf(depth, cut + 1.5) if thin else cut
	var edge := _outline(at - Vector3.BACK * deep, width, height, r, steps)
	if not thin:
		_ink(colour.darkened(.26 * small), light * .5, .28)
		_band(_outline(at - Vector3.BACK * depth, width, height, r, steps), edge, outs, outs)
	if cut > 0:
		_ink(colour.lightened(.12 * small), light, .65)
		var turns := 1 if cut < 3.5 else 2 if cut < 8.5 else 3
		var from := outs
		for k in range(1, turns + 1):
			var a := PI * .5 * k / turns
			var inset := cut * (1.0 - cos(a))
			var face := _outline(at - Vector3.BACK * deep * (1.0 - sin(a)), width - 2 * inset, height - 2 * inset, r - inset, steps)
			var to := PackedVector3Array()
			for out in outs:
				to.append(out * cos(a) + Vector3.BACK * sin(a))
			_band(edge, face, from, to)
			edge = face
			from = to
	_ink(colour, light, .32)
	_cap(edge)


func _circle(at: Vector3, r: float, n: int) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in n:
		var a := TAU * i / n
		points.append(at + Vector3(cos(a), sin(a), 0) * r)
	return points


static func _sides(r: float) -> int:
	return 40 if r > 30.0 else 26 if r > 14.0 else 18 if r > 7.0 else 14 if r > 3.5 else 10 if r > 2.5 else 8


func disc(at: Vector3, r: float, depth: float, colour: Color, light := 0.0) -> void:
	var n := _sides(r)
	var rim := _circle(at, r, n)
	if depth > 0:
		var cut := minf(minf(depth * .5, r * .15), .8)
		var outs := _circle(Vector3.ZERO, 1, n)
		var ups := PackedVector3Array()
		ups.resize(n)
		ups.fill(Vector3.BACK)
		var edge := _circle(at - Vector3.BACK * (cut if depth > 1.5 else depth), r, n)
		if depth > 1.5:
			_ink(colour.darkened(.21), light, .48)
			_band(_circle(at - Vector3.BACK * depth, r, n), edge, outs, outs)
		rim = _circle(at, r - cut, n)
		_ink(colour, light, .44)
		_band(edge, rim, outs, ups)
	_ink(colour, light, .44)
	_cap(rim)


func ring(at: Vector3, outer: float, inner: float, colour: Color, rise := 0.0, light := 0.0) -> void:
	var n := _sides(outer)
	var normals := _circle(Vector3.ZERO, 1, n)
	for i in n:
		normals[i] = (normals[i] * rise + Vector3.BACK * (outer - inner)).normalized()
	_ink(colour, light, .76)
	_band(_circle(at, outer, n), _circle(at + Vector3.BACK * rise, inner, n), normals, normals)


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
	disc(at, 3.2, 0, INK)
	disc(at + Vector3.BACK * .4, 2.65, .45, STEEL)
	var slot := Vector2.RIGHT.rotated(angle) * 2
	line(at + Vector3.BACK * .6, -slot, slot, 1.1, BLACK)
