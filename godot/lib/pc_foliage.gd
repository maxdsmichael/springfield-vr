# Grow leaves on the exact lobes placed by yard_meshes.py. The built lobes
# are smooth balls. Each becomes a small dark heart under tufts of blades,
# for about the same number of triangles. The same three paints feed the
# yard batch and its seasonal swatches. Seed per plant so moving another
# shrub won't redraw this one.
extends RefCounted

const MID := 0
const LIGHT := 1
const DARK := 2
# Shrubs only have leaf paint. These turn its greens into earth and wood.
const EARTH := Color(1.0, 0.36, 0.52, 0.0)
const WOOD := Color(1.0, 0.45, 0.60, 0.0)

var _rng := RandomNumberGenerator.new()
var _leaf: Array[Paint] = []
var _bark: Paint
var _tag := 0.0
var _size := 0.088   # metres, one tuft of this plant
var _fence := Vector3.ZERO   # the side nobody sees, for a hedge along a fence
var _shape: PackedVector3Array
var _faces: PackedInt32Array


class Paint:
	var points: PackedVector3Array
	var normals: PackedVector3Array
	var triangles: PackedInt32Array
	var colours := PackedColorArray()

	func _init(surface := []) -> void:
		if surface.is_empty():
			return
		points = surface[Mesh.ARRAY_VERTEX]
		normals = surface[Mesh.ARRAY_NORMAL]
		triangles = surface[Mesh.ARRAY_INDEX]

	func dot(point: Vector3, normal: Vector3, colour: Color) -> void:
		points.append(point)
		normals.append(normal)
		colours.append(colour)

	func add_to(target: ArrayMesh, material: Material) -> void:
		var s := []
		s.resize(Mesh.ARRAY_MAX)
		s[Mesh.ARRAY_VERTEX] = points
		s[Mesh.ARRAY_NORMAL] = normals
		s[Mesh.ARRAY_INDEX] = triangles
		s[Mesh.ARRAY_COLOR] = colours
		var i := target.get_surface_count()
		target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s)
		target.surface_set_material(i, material)

	func draw_on(part: MeshInstance3D) -> void:
		var mesh := ArrayMesh.new()
		add_to(mesh, part.mesh.surface_get_material(0))
		part.mesh = mesh


func dress(house: House) -> void:
	var template := SphereMesh.new()
	template.radius = 1.0
	template.height = 2.0
	template.radial_segments = 7
	template.rings = 3
	var touch := FoliageTouch.new()
	house.add_child(touch)
	var sphere := template.get_mesh_arrays()
	_shape = sphere[Mesh.ARRAY_VERTEX]
	_faces = sphere[Mesh.ARRAY_INDEX]
	for room: String in house.layout.get("leaf_yards", {}):
		var yard := house.get_node_or_null(room)
		if not yard:
			continue
		for part: MeshInstance3D in yard.find_children("*", "MeshInstance3D", true, false):
			var info := House.extras(part)
			if not info.get("decoration", false) or not info.get("silhouette", false) \
					or part.has_meta("user_model") or not part.mesh or part.mesh.get_surface_count() != 3:
				continue
			var trunk := yard.find_child(String(part.name) + " trunk", true, false) as MeshInstance3D
			_fence = Vector3.ZERO
			if String(part.name).contains("fence"):
				var box := part.mesh.get_aabb().size
				var from_house := part.global_position - house.global_position
				_fence = Vector3(0, 0, signf(from_house.z)) if box.x > box.z else Vector3(signf(from_house.x), 0, 0)
			_plant(part, trunk)
			touch.watch(part, trunk != null)


func _plant(part: MeshInstance3D, trunk: MeshInstance3D) -> void:
	_rng.seed = String(part.name).hash()
	var bounds := part.mesh.get_aabb()
	var shrub := not trunk and bounds.size.y <= 2.0
	var lobes: Array[AABB] = []
	_leaf.clear()
	for i in 3:
		lobes.append_array(_lobes(Paint.new(part.mesh.surface_get_arrays(i))))
		_leaf.append(Paint.new())
	_bark = null
	if trunk and not trunk.has_meta("user_model"):
		_bark = Paint.new(trunk.mesh.surface_get_arrays(0))
		_bark.colours.resize(_bark.points.size())
		_bark.colours.fill(Color.WHITE)
		_grain()
	# Alpha tells the shader what moves. A shrub keeps its own flutter there,
	# up to a quarter. Trees use one value, since autumn repaints all four bytes.
	# It stays short of the 1.0 on wood so settled snow can tell them apart.
	_tag = 0.0 if shrub else 0.9 if trunk else 0.5
	var clumps := lobes
	_size = 0.088
	if shrub:
		_root(lobes, bounds)
	else:
		# One leaf size for the whole crown, from its usual lobe.
		_size = lobes[-1].size.length() * 0.072
		clumps = _boughs(lobes) if trunk else lobes
	for clump in clumps:
		_clump(clump, clumps, shrub, trunk != null)
	if _bark:
		_forks(bounds, lobes)
		_bark.draw_on(trunk)
	var painted := ArrayMesh.new()
	for i in 3:
		_leaf[i].add_to(painted, part.mesh.surface_get_material(i))
	part.mesh = painted
	part.set_meta("pc_canopy", true)


# Each mass of leaves is an island in the garden mesh. Group connected
# triangles once, before adding any new geometry, even for a long hedge.
func _lobes(paint: Paint) -> Array[AABB]:
	var roots := PackedInt32Array()
	roots.resize(paint.points.size())
	for i in roots.size():
		roots[i] = i
	var previous := 0
	for i in paint.triangles.size():
		var a := paint.triangles[i]
		while roots[a] != a:
			a = roots[a]
		if i % 3 == 0:
			previous = a
		else:
			roots[a] = previous
	var bounds := {}
	for i in roots.size():
		var r := i
		while roots[r] != r:
			r = roots[r]
		roots[i] = r
		var p := paint.points[i]
		bounds[r] = (bounds[r] as AABB).expand(p) if r in bounds else AABB(p, Vector3.ZERO)
	var result: Array[AABB] = []
	for box: AABB in bounds.values():
		if box.has_volume():
			result.append(box)
	return result


# Lift the leaves off the ground, then fill the gap with stems in bare
# earth. A ball touching the lawn at one point looks set down, not planted.
func _root(lobes: Array[AABB], bounds: AABB) -> void:
	# The build sinks the lowest lobe a tenth of its height below the bed.
	var ground := bounds.position.y + 0.105 * bounds.size.y
	var clear := ground + 0.17 * bounds.size.y
	for i in lobes.size():
		var lobe := lobes[i]
		if lobe.position.y > clear:
			continue
		var foot := Vector3(lobe.get_center().x, ground, lobe.get_center().z)
		var reach := lobe.size * 0.5
		lobes[i] = AABB(Vector3(lobe.position.x, clear, lobe.position.z),
				Vector3(lobe.size.x, lobe.end.y - clear, lobe.size.z))
		for j in 5:
			var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * j / 5.0 + _rng.randf_range(-0.4, 0.4))
			var base := foot + out * reach * _rng.randf_range(0.18, 0.42) + Vector3.DOWN * 0.03
			var top := foot + out * reach * _rng.randf_range(0.5, 0.78)
			top.y = clear + 0.10 * bounds.size.y
			_limb(_leaf[LIGHT], base, top, _rng.randf_range(0.009, 0.017), 0.007, WOOD, 4)
		if ground < 0.05:   # the raised beds come with their own soil
			_earth(foot, reach)


func _earth(foot: Vector3, reach: Vector3) -> void:
	var paint := _leaf[MID]
	var start := paint.points.size()
	paint.dot(foot + Vector3.UP * 0.014, Vector3.UP, EARTH)
	for j in 26:
		var turn := TAU * j / 26.0
		var ragged := 1.0 + 0.09 * sin(turn * 3.0 + foot.x * 9.0) + _rng.randf_range(-0.09, 0.09)
		var out := Vector3.RIGHT.rotated(Vector3.UP, turn) * reach * ragged
		paint.dot(foot + out + Vector3.UP * 0.008, Vector3.UP, EARTH)
		paint.triangles.append_array(PackedInt32Array([start, start + 1 + j, start + 1 + (j + 1) % 26]))
	# Crumbs lie past the edge and grass leans in over it.
	for j in 18:
		var out := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
		var at := foot + out * reach * _rng.randf_range(0.97, 1.16) + Vector3.UP * 0.012
		if j < 6:
			_blade(MID, at, out.rotated(Vector3.UP, _rng.randf_range(-1.5, 1.5)), Vector3.UP,
					_rng.randf_range(0.03, 0.06), EARTH, EARTH)
		else:
			_blade(LIGHT, at, (Vector3.UP - out * _rng.randf_range(-0.5, 0.9)).normalized(), out,
					_rng.randf_range(0.06, 0.11), Color(1, 1, 1, 0), Color(1, 1, 1, 0.1), 0.09)
	# Fallen leaves cross the edge, so the bed fades into the grass.
	for j in 9:
		var out := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
		var at := foot + out * reach * _rng.randf_range(0.7, 1.25) + Vector3.UP * 0.017
		var dry := Color(1.0, _rng.randf_range(0.5, 0.85), 0.45, 0.0)
		_blade(LIGHT, at, out.rotated(Vector3.UP, _rng.randf_range(-1.5, 1.5)), Vector3.UP,
				_rng.randf_range(0.05, 0.08), dry, dry)


# A crown is seen from below, against the sky. Break each great lobe into
# smaller boughs near its rim, so light comes through between them.
func _boughs(lobes: Array[AABB]) -> Array[AABB]:
	var result: Array[AABB] = []
	for lobe in lobes:
		var turn := _rng.randf() * TAU
		for i in 3:
			var out := Vector3.RIGHT.rotated(Vector3.UP, turn + i * TAU / 3.0)
			out.y = _rng.randf_range(-0.75, 0.75)
			var size := lobe.size * _rng.randf_range(0.44, 0.60)
			result.append(AABB(lobe.get_center() + out * lobe.size * 0.27 - size * 0.5, size))
	return result


func _clump(lobe: AABB, lobes: Array[AABB], shrub: bool, crown: bool) -> void:
	var centre := lobe.get_center()
	var radius := lobe.size * 0.5
	_heart(centre, radius * (0.37 if crown else 0.84))
	var mean := (radius.x + radius.y + radius.z) / 3.0
	var count := roundi((4.6 if crown else 4.9 if shrub else 4.2) * mean * mean / (_size * _size))
	var turn := _rng.randf() * TAU
	for i in count:
		var y := 1.0 - 2.0 * (i + _rng.randf_range(0.2, 0.8)) / count
		var aim := Vector3.RIGHT.rotated(Vector3.UP, turn + i * 2.39996) * sqrt(1.0 - y * y) + Vector3.UP * y
		if aim.dot(_fence) > 0.15 and y < 0.6:
			continue
		# A few shoots of a shrub outgrow the rest, each on its own twig.
		var shoot := shrub and y > -0.2 and _rng.randf() < 0.12
		var at := centre + radius * aim * (_rng.randf_range(1.06, 1.18) if shoot else _rng.randf_range(0.74, 0.93))
		if _buried(at, lobe, lobes, 0.42 if crown else 0.67):
			continue
		if shoot:
			_limb(_leaf[LIGHT], centre + radius * aim * 0.7, at, 0.006, 0.004, WOOD, 3)
		var tone := y + _rng.randf_range(-0.25, 0.25)
		var face := (aim / radius).normalized()
		if not shrub and y < 0.0:
			# Leaves hang flat under a bough. Turned down with it, they
			# would take the same shade as the gaps and vanish.
			face = (face + Vector3.UP * _rng.randf_range(0.2, 1.3)).normalized()
		_tuft(at, face, _size, LIGHT if tone > 0.44 else DARK if tone < -0.2 else MID)


func _buried(at: Vector3, own: AABB, lobes: Array[AABB], depth: float) -> bool:
	for lobe in lobes:
		if lobe != own and ((at - lobe.get_center()) / (lobe.size * 0.5)).length_squared() < depth:
			return true
	return false


# What shows between the leaves. The normals all point down, even on top, so
# the heart takes the shaded paint in every season and settled snow passes it
# by. It is lumpy, so no smooth ball shows where the leaves are thin.
func _heart(base: Vector3, size: Vector3) -> void:
	var paint := _leaf[DARK]
	var start := paint.points.size()
	var phase := _rng.randf() * TAU
	var colour := Color(1, 1, 1, 0.0) if _tag == 0.0 else Color(1, 1, 1, _tag)
	for normal in _shape:
		var lump := 1.0 + 0.16 * sin(normal.dot(Vector3(7.1, 5.3, -6.2)) + phase)
		paint.dot(base + normal * size * lump, (normal + Vector3.DOWN * 1.3).normalized(), colour)
	for i in _faces:
		paint.triangles.append(start + i)


# Six blades fan from one twig. One reaches out past the rest, so the
# edge of the plant is made of tips.
func _tuft(at: Vector3, aim: Vector3, size: float, tone: int) -> void:
	var side := aim.cross(Vector3.UP if absf(aim.y) < 0.9 else Vector3.RIGHT).normalized()
	var turn := _rng.randf() * TAU
	var light := _rng.randf_range(0.86, 1.0)
	for i in 6:
		var out := side.rotated(aim, turn + i * TAU / 5.0 + _rng.randf_range(-0.4, 0.4))
		var ray := (aim * _rng.randf_range(0.2, 0.9) + out + Vector3.UP * 0.45).normalized()
		if i == 5:
			ray = (aim + out * 0.4 + Vector3.UP * 0.3).normalized()
		var root := Color(1, 1, 1, _tag)
		var tip := root
		if _tag == 0.0:
			root = Color(light * 0.74, light * 0.80, light * 0.86, 0.05)
			tip = Color(light, light, light, 0.24)
		_blade(tone, at, ray, aim, size * _rng.randf_range(0.8, 1.35), root, tip)


# Four corners folded along the vein. The two edges lean apart, so the
# paint in the shader breaks from light to shade down the middle.
func _blade(tone: int, at: Vector3, ray: Vector3, aim: Vector3, span: float, root: Color, tip: Color, wide := 0.32) -> void:
	var paint := _leaf[tone]
	var start := paint.points.size()
	var across := ray.cross(aim).normalized()
	var face := across.cross(ray)
	var middle := at + ray * span * 0.43 - face * span * 0.07
	var normal := (aim * 0.8 + face * 0.45).normalized()
	paint.dot(at, normal, root)
	paint.dot(middle + across * span * wide, (normal + across * 0.5).normalized(), tip)
	paint.dot(at + ray * span - face * span * 0.10, normal, tip)
	paint.dot(middle - across * span * wide, (normal - across * 0.5).normalized(), tip)
	paint.triangles.append_array(PackedInt32Array([start, start + 1, start + 2, start, start + 2, start + 3]))


# Read the broad faces of the real trunk, so the streaks follow even the
# custom oak roots and stay clear of the ladder and the hammock ropes.
func _grain() -> void:
	for i in range(0, _bark.triangles.size(), 3):
		var a := _bark.points[_bark.triangles[i]]
		var b := _bark.points[_bark.triangles[i + 1]]
		var c := _bark.points[_bark.triangles[i + 2]]
		var n := (c - a).cross(b - a)
		if n.length_squared() < 0.0025:
			continue
		n = n.normalized()
		# Turn the short end of the triangle toward the base of the mark.
		for j in 2:
			if b.distance_squared_to(c) <= minf(a.distance_squared_to(b), a.distance_squared_to(c)):
				break
			var old := a
			a = b
			b = c
			c = old
		if b.distance_to(c) > 0.13 and _rng.randf() < 0.11:
			_knot(a, b, c, n)
			continue
		var start := _bark.points.size()
		var dark := _rng.randf_range(0.45, 0.74)
		var side := _rng.randf_range(0.26, 0.72)
		var high := _rng.randf_range(0.49, 0.93)
		var low := _rng.randf_range(0.10, high - 0.23)
		for j in 6:
			var along := j * 0.20
			var offset := side + 0.07 * sin(j * 1.9)
			var width := 0.063 * sin(along * PI) + 0.006
			for x in [offset - width, offset + width]:
				var p := a.lerp(b.lerp(c, x), lerpf(low, high, along))
				_bark.points.append(p + n * 0.003)
				_bark.normals.append(n)
				_bark.colours.append(Color(dark, dark * 0.91, dark * 0.79))
			if j > 0:
				var last := start + j * 2
				for k in [-2, 0, -1, -1, 0, 1]:
					_bark.triangles.append(last + k)


func _knot(a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	var start := _bark.points.size()
	var centre := a.lerp((b + c) * 0.5, 0.62) + 0.003 * n
	var radius := b.distance_to(c) * 0.18
	var along := ((b + c) * 0.5 - a).normalized()
	var across := n.cross(along)
	for i in 16:
		var phi := TAU * i / 16.0
		var ray := (along * cos(phi) * 1.76 + across * sin(phi) * (1.0 - 0.47 * cos(phi))) * radius
		_bark.points.append(centre + ray)
		_bark.points.append(centre + ray * 0.81 + 0.09 * radius * across)
		_bark.points.append(centre + ray * 0.46 - 0.10 * radius * along)
		_bark.normals.append_array(PackedVector3Array([n, n, n]))
		_bark.colours.append_array(PackedColorArray([Color(.40, .30, .27), Color.WHITE, Color(.41, .28, .21)]))
		for k in [0, 1, 3, 3, 1, 4, 1, 2, 4, 4, 2, 5]:
			_bark.triangles.append(start + (i * 3 + k) % 48)
		if i > 1:
			_bark.triangles.append_array(PackedInt32Array([start + 2, start + i * 3 + 2, start + i * 3 - 1]))


func _forks(bounds: AABB, lobes: Array[AABB]) -> void:
	var oak := bounds.size.x > 5.0
	var source := _bark.points.duplicate()
	if not oak:
		# The big oak already has roots fitted around its ladder.
		var radius := 0.0
		for point in source:
			if point.y < 0.04:
				radius = maxf(radius, Vector2(point.x, point.z).length())
		for i in 5:
			var side := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5 + _rng.randf_range(-0.21, 0.21))
			var a := side * radius * 0.38 + Vector3.UP * _rng.randf_range(0.26, 0.48)
			var foot := side * radius * 1.03 + Vector3.UP * 0.10
			_limb(_bark, a, foot, radius * 0.52, radius * 0.33)
			_limb(_bark, foot, side * radius * 1.91 + Vector3.DOWN * 0.05, radius * 0.33, 0.032)
	var alternate := false
	for lobe in lobes:
		var centre := lobe.get_center()
		var radial := Vector3(centre.x, 0, centre.z)
		if radial.length() < bounds.size.x * 0.18:
			continue
		alternate = not alternate
		if not alternate and not oak:
			continue
		var aim := radial.normalized()
		# For the oak only fork off the outside of an existing limb,
		# above the landing. Never reach through the treehouse.
		var target := radial * 0.8 + Vector3.UP * bounds.position.y * (0.83 if oak else 0.73)
		var root := Vector3.ZERO
		var best := 1.05 if oak else 0.80
		for p in source:
			var score := target.distance_squared_to(p)
			if score < best and (not oak or p.y > target.y - 0.16):
				root = p
				best = score
		if root == Vector3.ZERO:
			continue
		var extent := minf(lobe.size.x, lobe.size.y)
		var elbow := root.lerp(centre, 0.41) + aim * 0.24
		var twig := elbow + aim * extent * 0.39 + Vector3.UP * 0.24
		var wide := clampf(extent * 0.035, 0.035, 0.078)
		_limb(_bark, root - aim * 0.043, elbow, wide, wide * 0.64)
		_limb(_bark, elbow, centre, wide * 0.64, 0.014)
		_limb(_bark, elbow, twig, wide * 0.46, 0.011)
		for i in 4:
			var side := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.6, 1), _rng.randf_range(-1, 1))
			_tuft(twig + side * _size * 0.7, (aim + side).normalized(), _size, LIGHT if i == 3 else MID)


func _limb(paint: Paint, a: Vector3, b: Vector3, wide: float, thin: float, colour := Color.WHITE, sides := 7) -> void:
	var start := paint.points.size()
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.UP).normalized()
	for j in sides:
		var normal := side.rotated(axis, j * TAU / sides)
		# Overlap at a fork so a bent elbow has no bright seam.
		paint.dot(a + wide * (normal - axis * 0.48), normal, colour)
		paint.dot(b + thin * (normal + axis * 0.48), normal, colour)
		var q := j * 2
		for k in [0, 1, 2, 1, 3, 2]:
			paint.triangles.append(start + (q + k) % (sides * 2))
