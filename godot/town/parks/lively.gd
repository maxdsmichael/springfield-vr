extends RefCounted
## Collects what moves or glows in one park and draws it as one mesh. lively.gdshader does the moving.
## Every place is in world metres. The shader reads the kind of thing from UV2.y.

const Solids := preload("res://town/exteriors/solids.gd")
const Stock := preload("res://town/flora/stock.gd")
enum {WATER, HOLLOW, JET, VEIL, KOI, SWING, LAMP, STILL}
const INK := Color("#1a1010")      # an eye
const HOLDER := Color("#35344b")   # what a bulb is screwed into: the iron of the parks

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
	_piece(shape, at, part, uv, number, pin)


# One more piece of the thing before it, with the same number. A new number would give everything after it another beat.
func _piece(shape: Solids, at: Transform3D, part: int, uv := Vector2.ZERO, number := 0.0, pin := Vector3.INF) -> void:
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
	const STEPS := 28
	const SIDES := 8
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
		var going := Vector3((to.x - from.x) / whole, 9.8 * up - 9.8 * t, (to.z - from.z) / whole)
		var over := side.cross(going.normalized())
		var thick := r * lerpf(1.0, 1.5, s)
		for k in SIDES:
			var out := side * cos(TAU * k / SIDES) + over * sin(TAU * k / SIDES)
			# The shader cuts the stream into drops by its seconds. Cut at a slant, a drop has round ends and not flat ones.
			var slant := sin(TAU * k / SIDES) * thick * 0.9 / going.length()
			_corner(at + out * thick, out, Color.WHITE, Vector2(s, t + slant), Vector2(thick, JET), from)
	for i in STEPS:
		for k in SIDES:
			var a := first + i * SIDES + k
			var b := first + i * SIDES + (k + 1) % SIDES
			_index.append_array([a, b, b + SIDES, a, b + SIDES, a + SIDES])


# The water that spills over the lip of a bowl. The shader draws nine strands to a metre, so there are four faces to each
# strand and a whole number of strands.
func veil(at: Vector3, top: float, foot: float, height: float) -> void:
	_count += 1.0
	const ROWS := 9
	var sides := roundi(TAU * top * 9.0) * 4
	var first := _points.size()
	for i in sides + 1:
		var out := Vector3(sin(TAU * i / sides), 0, cos(TAU * i / sides))
		var late := 0.045 * pow(absf(i % 4 - 2) * 0.5, 3.0)      # the water at the edge of a strand hangs back, and its light falls in tongues
		for j in ROWS:
			var s := float(j) / (ROWS - 1)
			_corner(at + out * lerpf(top, foot, sqrt(s)) - Vector3.UP * height * s * s, out, Color.WHITE,
					Vector2(i / 36.0, s + late), Vector2(0, VEIL), at)
			if i > 0 and j > 0:
				var a := first + i * ROWS + j
				_index.append_array([a - ROWS - 1, a - ROWS, a, a - ROWS - 1, a, a - 1])


# A lamp's glass, or one bulb on a string with the holder it is screwed into.
func lamp(at: Vector3, size: Vector3, tint := Color("#fff1c9"), sides := 12) -> void:
	var shape := Solids.new()
	var pose := Transform3D(Basis.IDENTITY, at)
	if size.x > 0.1:
		shape.ball(Vector3.ZERO, size, tint, sides * 2, sides)
		solid(shape, pose, LAMP, Vector2.ZERO, park)
		return
	var glass: Array = [tint]
	for p: Vector2 in [Vector2(0.36, 0.0), Vector2(0.40, 0.18), Vector2(0.56, 0.38), Vector2(0.78, 0.64), Vector2(0.95, 0.92), Vector2(1.0, 1.18),
			Vector2(0.94, 1.44), Vector2(0.78, 1.67), Vector2(0.52, 1.85), Vector2(0.25, 1.96), Vector2(0.0, 2.0)]:
		glass.append(p * Vector2(size.x, size.y))
	shape.turn(Vector3.UP * size.y, Vector3.DOWN, glass, sides * 2)
	solid(shape, pose, LAMP, Vector2.ZERO, park)
	var holder: Array = [HOLDER]
	for p: Vector2 in [Vector2(0.44, 0.0), Vector2(0.56, 0.05), Vector2(0.56, 0.17), Vector2(0.46, 0.24), Vector2(0.44, 0.48),
			Vector2(0.24, 0.60), Vector2(0.0, 0.62)]:
		holder.append(p * Vector2(size.x, size.y))
	var cap := Solids.new()
	cap.turn(Vector3.UP * size.y * 0.76, Vector3.UP, holder, 8)
	_piece(cap, pose, STILL)


# --- fish --------------------------------------------------------------------------------------------

# A fish drawn flat just under the light on the water, nose along +X. It is light along the back and darker to the
# sides, which makes it round. The fins lie a little below the body and the patches a little above it.
func koi(at: Vector3, rounds: float, long: float, tint: Color, patch: Color) -> void:
	_count += 1.0
	var line := _curve([Vector2(0.13, 0.020), Vector2(0.20, 0.030), Vector2(0.32, 0.062), Vector2(0.47, 0.100), Vector2(0.63, 0.122),
			Vector2(0.77, 0.116), Vector2(0.88, 0.092), Vector2(0.95, 0.062), Vector2(0.985, 0.034), Vector2(1.0, 0.0)], 2)
	var fin := tint.lerp(Color("#dbf2fa"), 0.45)
	for way: float in [-1.0, 1.0]:
		var side := Transform2D(Vector2.RIGHT, Vector2.DOWN * way, Vector2.ZERO)
		var tail := _curve([Vector2(0.200, 0.0), Vector2(0.170, 0.034), Vector2(0.105, 0.075), Vector2(0.030, 0.128), Vector2(0.004, 0.140),
				Vector2(0.0, 0.118), Vector2(0.024, 0.070), Vector2(0.052, 0.026), Vector2(0.062, 0.0)], 3)
		_fin(at, rounds, long, Vector2(0.165, 0.008 * way), side * tail, -0.001, tint.lerp(fin, 0.3), fin)
		for f: Array in [[Vector2(0.765, 0.098), 0.165, 2.30], [Vector2(0.50, 0.086), 0.095, 2.55]]:
			var leaf := PackedVector2Array()
			for i in 14:
				var a := TAU * i / 14
				var out := 0.5 - 0.5 * cos(a)
				leaf.push_back(f[0] + Vector2(out, 0.26 * sin(a) * (0.45 + 1.1 * out)).rotated(f[2]) * f[1])
			_fin(at, rounds, long, side * (f[0] + Vector2.from_angle(f[2]) * f[1] * 0.5), side * leaf, -0.001, tint.lerp(fin, 0.5), fin)
	const LANES := [-1.0, -0.72, -0.38, 0.0, 0.38, 0.72, 1.0]
	var first := _points.size()
	for i in line.size():
		for k in LANES.size():
			var v := absf(LANES[k])
			_scale(at, rounds, long, Vector2(line[i].x, line[i].y * LANES[k]), 0.0,
					tint.darkened(0.20 * pow(v, 2.2)).lightened(0.16 * maxf(0.0, 1.0 - 3.2 * v)))
			if i > 0 and k > 0:
				var a := first + i * LANES.size() + k
				_index.append_array([a - 8, a - 7, a, a - 8, a, a - 1])
	# Three patches. The fish's own number moves them about, so no two wear the same coat.
	for spot: Array in [[0.86, 0.05, 0.085, 0.62], [0.615, 0.30, 0.125, 0.74], [0.36, -0.18, 0.085, 0.86]]:
		var middle := Vector2(spot[0] + 0.03 * sin(_count * 2.1 + spot[0] * 9.0), spot[1] * (1.0 if int(_count) % 2 else -1.0))
		var rim := PackedVector2Array()
		for i in 20:
			var a := TAU * i / 20
			var u: float = middle.x + spot[2] * cos(a) * (1.0 + 0.20 * sin(3.0 * a + _count))
			rim.push_back(Vector2(u, _wide(line, u) * clampf(middle.y + spot[3] * sin(a) * (1.0 + 0.16 * sin(2.0 * a + _count)), -0.97, 0.97)))
		_fin(at, rounds, long, Vector2(middle.x, middle.y * _wide(line, middle.x)), rim, 0.0012, patch, patch)
	var ridge := _curve([Vector2(0.36, 0.0), Vector2(0.43, 0.012), Vector2(0.56, 0.013), Vector2(0.70, 0.006), Vector2(0.72, 0.0),
			Vector2(0.70, -0.006), Vector2(0.56, -0.013), Vector2(0.43, -0.012)], 2, true)
	_fin(at, rounds, long, Vector2(0.55, 0.0), ridge, 0.002, tint.darkened(0.16), tint.darkened(0.16))
	for way: float in [-1.0, 1.0]:
		var eye := PackedVector2Array()
		for i in 10:
			eye.push_back(Vector2(0.925, 0.052 * way) + Vector2.from_angle(TAU * i / 10) * 0.012)
		_fin(at, rounds, long, Vector2(0.925, 0.052 * way), eye, 0.0024, INK, INK)


# One corner of a fish. `p` is along it from the tail (0) to the nose (1) and across it, both in lengths of the fish.
func _scale(at: Vector3, rounds: float, long: float, p: Vector2, high: float, tint: Color) -> int:
	return _corner(at + Vector3((p.x - 0.5) * long, high, p.y * long), Vector3.UP, tint, Vector2(clampf(p.x, 0.0, 1.0), p.y), Vector2(rounds, KOI), at)


# A fin, a patch or an eye: triangles round one point, with a tint for the middle and one for the rim.
func _fin(at: Vector3, rounds: float, long: float, middle: Vector2, rim: PackedVector2Array, high: float, inner: Color, outer: Color) -> void:
	var first := _scale(at, rounds, long, middle, high, inner)
	for p in rim:
		_scale(at, rounds, long, p, high, outer)
	for i in rim.size():
		_index.append_array([first, first + 1 + i, first + 1 + (i + 1) % rim.size()])


# Half the width of a fish at `u`.
static func _wide(line: PackedVector2Array, u: float) -> float:
	for i in range(1, line.size()):
		if u <= line[i].x:
			return lerpf(line[i - 1].y, line[i].y, clampf((u - line[i - 1].x) / (line[i].x - line[i - 1].x), 0.0, 1.0))
	return 0.0


# A smooth line through points in the flat. A closed one runs back to where it began.
static func _curve(points: Array, steps: int, closed := false) -> PackedVector2Array:
	var line := PackedVector2Array()
	var n := points.size()
	for i in (n if closed else n - 1):
		var a: Vector2 = points[i]
		var before: Vector2 = points[posmod(i - 1, n) if closed else maxi(i - 1, 0)]
		var after: Vector2 = points[(i + 2) % n if closed else mini(i + 2, n - 1)]
		for j in steps:
			line.push_back(a.cubic_interpolate(points[(i + 1) % n], before, after, float(j) / steps))
	if not closed:
		line.push_back(points[-1])
	return line
