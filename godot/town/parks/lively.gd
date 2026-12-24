extends RefCounted
## Collects what moves or glows in one park and draws it as one mesh. lively.gdshader does the moving.
## Every place is in world metres. The shader reads the kind of thing from UV2.y.

const Solids := preload("res://town/exteriors/solids.gd")
const Stock := preload("res://town/flora/stock.gd")
enum {WATER, HOLLOW, JET, VEIL, KOI, DUCK, SWING, LAMP, WINGS, STILL}

static var paint: ShaderMaterial

var park := 0
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _pins := PackedFloat32Array()
var _index := PackedInt32Array()
var _count := 0.0      # each thing keeps time by a number of its own


static func material() -> ShaderMaterial:
	if paint == null:
		paint = ShaderMaterial.new()
		paint.shader = preload("res://town/parks/lively.gdshader")
		Stock.breezy.append(paint)
	return paint


func bake(parent: Node, label: String, distance: float) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_TEX_UV2] = _uv2
	arrays[Mesh.ARRAY_CUSTOM0] = _pins
	arrays[Mesh.ARRAY_INDEX] = _index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.surface_set_material(0, material())
	var thing := MeshInstance3D.new()
	thing.name = label
	thing.mesh = mesh
	thing.set_meta(&"no_ink", true)
	thing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	thing.extra_cull_margin = 2.0
	thing.visibility_range_end = distance + mesh.get_aabb().size.length() * 0.5
	parent.add_child(thing)


func _corner(at: Vector3, normal: Vector3, tint: Color, uv: Vector2, uv2: Vector2, pin: Vector3) -> int:
	_points.push_back(at)
	_normals.push_back(normal)
	_colors.push_back(tint)
	_uv.push_back(uv)
	_uv2.push_back(uv2)
	_pins.append_array([pin.x, pin.y, pin.z, _count])
	return _points.size() - 1


# A shape made with Solids, in the pose of `at`, all of it one part.
func solid(shape: Solids, at: Transform3D, part: int, uv := Vector2.ZERO, number := 0.0, pin := Vector3.INF) -> void:
	_count += 1.0
	var first := _points.size()
	for i in shape._points.size():
		_corner(at * shape._points[i], at.basis * shape._normals[i], shape._colors[i], uv, Vector2(number, part),
				at.origin if pin == Vector3.INF else pin)
	for i in shape._indices:
		_index.push_back(first + i)


# A sheet of water inside an outline (x and z from the middle). `ring` is where a fountain lands.
func water(at: Vector3, outline: PackedVector2Array, ring := 0.0) -> void:
	_count += 1.0
	var n := outline.size()
	var steps := [1.0, 0.86, 0.6, 0.3]
	var first := _points.size()
	for f: float in steps:
		for p in outline:
			_corner(at + Vector3(p.x, 0, p.y) * f, Vector3.UP, Color.WHITE, Vector2(p.length() * (1.0 - f), 0), Vector2(ring, WATER), at)
	var middle := _corner(at, Vector3.UP, Color.WHITE, Vector2(outline[0].length(), 0), Vector2(ring, WATER), at)
	for i in n:
		var k := (i + 1) % n
		for j in steps.size() - 1:
			var a := first + j * n
			_index.append_array([a + i, a + k, a + n + k, a + i, a + n + k, a + n + i])
		_index.append_array([first + 3 * n + i, first + 3 * n + k, middle])


# Water in a dip of the land. It stands at `at` and rises by `fill` metres in a long storm.
func hollow(at: Vector3, reach: float, fill: float) -> void:
	_count += 1.0
	var middle := _corner(at, Vector3.UP, Color(fill, 0, 0), Vector2.ZERO, Vector2(0, HOLLOW), at)
	for i in 33:
		var rim := _corner(at + Vector3(sin(TAU * i / 32), 0, cos(TAU * i / 32)) * reach, Vector3.UP, Color(fill, 0, 0),
				Vector2.ZERO, Vector2(0, HOLLOW), at)
		if i > 0:
			_index.append_array([middle, rim - 1, rim])


# One arc of a fountain from a nozzle to where it lands.
func jet(from: Vector3, to: Vector3, height: float, r: float) -> void:
	_count += 1.0
	const STEPS := 14
	var up := sqrt(2.0 * height / 9.8)
	var whole := up + sqrt(2.0 * (height + from.y - to.y) / 9.8)
	var side := (to - from).cross(Vector3.UP).normalized()
	if side == Vector3.ZERO:
		side = Vector3.RIGHT
	var first := _points.size()
	for i in STEPS + 1:
		var s := float(i) / STEPS
		var t := s * whole
		var at := from.lerp(to, s)
		at.y = from.y + 9.8 * up * t - 4.9 * t * t
		var along := Vector3((to.x - from.x) / whole, 9.8 * up - 9.8 * t, (to.z - from.z) / whole).normalized()
		var over := side.cross(along)
		var thick := r * lerpf(1.0, 1.5, s)
		for k in 5:
			var out := side * cos(TAU * k / 5) + over * sin(TAU * k / 5)
			_corner(at + out * thick, out, Color.WHITE, Vector2(s, t), Vector2(thick, JET), from)
	for i in STEPS:
		for k in 5:
			var a := first + i * 5 + k
			var b := first + i * 5 + (k + 1) % 5
			_index.append_array([a, b, b + 5, a, b + 5, a + 5])


# The water that spills over the lip of a bowl.
func veil(at: Vector3, top: float, foot: float, height: float) -> void:
	_count += 1.0
	const SIDES := 36
	var first := _points.size()
	for i in SIDES + 1:
		var out := Vector3(sin(TAU * i / SIDES), 0, cos(TAU * i / SIDES))
		for j in 5:
			var s := j / 4.0
			_corner(at + out * lerpf(top, foot, sqrt(s)) - Vector3.UP * height * s * s, out, Color.WHITE,
					Vector2(TAU * top * i / SIDES, s), Vector2(0, VEIL), at)
			if i > 0 and j > 0:
				var a := first + i * 5 + j
				_index.append_array([a - 6, a - 5, a, a - 6, a, a - 1])


# A fish drawn flat just under the light on the water, nose along +X.
func koi(at: Vector3, rounds: float, long: float, tint: Color, patch: Color) -> void:
	_count += 1.0
	var first := _points.size()
	# How wide it is along its length, tail first.
	var shape := [[0.0, 0.20], [0.10, 0.13], [0.20, 0.035], [0.38, 0.10], [0.62, 0.135], [0.82, 0.11], [0.95, 0.055], [1.0, 0.0]]
	for i in shape.size():
		var u: float = shape[i][0]
		for way: float in [-1.0, 1.0]:
			_corner(at + Vector3((u - 0.5) * long, 0, way * shape[i][1] * long), Vector3.UP, patch if i in [0, 1, 4, 5] else tint,
					Vector2(u, way), Vector2(rounds, KOI), at)
		if i > 0:
			var a := first + i * 2
			_index.append_array([a - 2, a - 1, a + 1, a - 2, a + 1, a])


func duck(at: Vector3, rounds: float, body: Color, head: Color) -> void:
	var shape := Solids.new()
	shape.ball(Vector3(0, 0.055, 0), Vector3(0.19, 0.095, 0.115), body, 12, 7)
	shape.ball(Vector3(-0.17, 0.115, 0), Vector3(0.075, 0.035, 0.05), body.lightened(0.15), 8, 5)
	for way: float in [-1.0, 1.0]:
		shape.ball(Vector3(-0.03, 0.085, way * 0.085), Vector3(0.13, 0.06, 0.04), body.darkened(0.12), 8, 5)
		shape.ball(Vector3(0.185, 0.262, way * 0.040), Vector3.ONE * 0.010, Color("#1a1010"), 5, 4)
	shape.pipe(PackedVector3Array([Vector3(0.11, 0.08, 0), Vector3(0.145, 0.17, 0), Vector3(0.15, 0.24, 0)]), 0.055, 0.042, head, 8)
	shape.turn(Vector3(0.137, 0.135, 0), Vector3(0.25, 1, 0), [Color("#fff4dc"), Vector2(0.052, 0), Vector2(0.050, 0.022)], 8)
	shape.ball(Vector3(0.155, 0.255, 0), Vector3(0.064, 0.056, 0.052), head, 10, 6)
	shape.ball(Vector3(0.232, 0.240, 0), Vector3(0.048, 0.014, 0.030), Color("#f0a03c"), 8, 4)
	# Two lines of light trail behind on the water.
	for way: float in [-1.0, 1.0]:
		var a := Vector3(-0.10, 0.008, way * 0.10)
		var b := Vector3(-0.75, 0.008, way * 0.34)
		shape.face(a, a + Vector3(0.03, 0, way * 0.03), b, Color("#cfeaf2"))
	solid(shape, Transform3D(Basis.IDENTITY, at), DUCK, Vector2.ZERO, rounds)


# A lamp's glass, or one bulb on a string.
func lamp(at: Vector3, size: Vector3, tint := Color("#fff1c9"), sides := 10) -> void:
	var shape := Solids.new()
	shape.ball(Vector3.ZERO, size, tint, sides, maxi(4, sides / 2))
	solid(shape, Transform3D(Basis.IDENTITY, at), LAMP, Vector2.ZERO, park)


func butterfly(at: Vector3, tint: Color) -> void:
	_count += 1.0
	for way: float in [-1.0, 1.0]:
		var first := _points.size()
		for p: Array in [[0.0, 0.03, 0.4], [0.055, 0.055, 1.0], [0.07, 0.015, 1.0], [0.03, -0.005, 0.8], [0.048, -0.045, 0.85], [0.0, -0.035, 0.4]]:
			_corner(at + Vector3(p[0] * way, 0, p[1]), Vector3.UP, tint.darkened(1.0 - p[2]), Vector2(p[0], 0), Vector2(0, WINGS), at)
		for f: Array in [[0, 1, 2], [0, 2, 3], [0, 3, 5], [3, 4, 5]]:
			_index.append_array([first + f[0], first + f[1], first + f[2]])
