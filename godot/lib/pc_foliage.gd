# Grow detail on the exact lobes placed by yard_meshes.py. The same three
# paints feed the yard batch and its seasonal swatches. Seed per plant so
# moving another shrub won't redraw this one.
extends RefCounted

const MID := 0
const LIGHT := 1
const DARK := 2

var _rng := RandomNumberGenerator.new()
var _leaf: Array[Paint] = []
var _bark: Paint
var _shape: PackedVector3Array
var _faces: PackedInt32Array


class Paint:
	var points: PackedVector3Array
	var normals: PackedVector3Array
	var triangles: PackedInt32Array
	var colours := PackedColorArray()

	func _init(surface: Array) -> void:
		points = surface[Mesh.ARRAY_VERTEX]
		normals = surface[Mesh.ARRAY_NORMAL]
		triangles = surface[Mesh.ARRAY_INDEX]

	func add_to(target: ArrayMesh, material: Material, alpha := 1.0) -> void:
		var s := []
		s.resize(Mesh.ARRAY_MAX)
		s[Mesh.ARRAY_VERTEX] = points
		s[Mesh.ARRAY_NORMAL] = normals
		s[Mesh.ARRAY_INDEX] = triangles
		if alpha < 1.0:
			# Alpha tags the scale of the brush marks on shrubs and the
			# far skyline. Seasonal crowns use all four bytes for paint.
			colours.resize(points.size())
			colours.fill(Color(1, 1, 1, alpha))
		if not colours.is_empty():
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
			_plant(part, trunk)


func _plant(part: MeshInstance3D, trunk: MeshInstance3D) -> void:
	_rng.seed = String(part.name).hash()
	var bounds := part.mesh.get_aabb()
	var skyline := not trunk and bounds.size.y > 2.0
	_leaf.clear()
	for i in 3:
		_leaf.append(Paint.new(part.mesh.surface_get_arrays(i)))
	_bark = null
	if trunk and not trunk.has_meta("user_model"):
		_bark = Paint.new(trunk.mesh.surface_get_arrays(0))
		_bark.colours.resize(_bark.points.size())
		_bark.colours.fill(Color.WHITE)
		_grain()
	var lobes: Array[AABB] = []
	for paint in _leaf:
		lobes.append_array(_lobes(paint))
	for lobe in lobes:
		_fan(lobe, bounds, trunk != null, skyline)
	if _bark:
		_forks(bounds, lobes)
		_bark.draw_on(trunk)
	var painted := ArrayMesh.new()
	var mark := 1.0 if trunk else 0.5 if skyline else 0.0
	for i in 3:
		_leaf[i].add_to(painted, part.mesh.surface_get_material(i), mark)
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


func _fan(lobe: AABB, plant: AABB, tree: bool, skyline: bool) -> void:
	var centre := lobe.get_center()
	var radius := lobe.size * 0.5
	var out := centre - plant.get_center()
	var side := atan2(out.z, out.x)
	var core := tree and out.length() < plant.size.x * 0.21
	if not tree:
		# Work the exposed faces, including both sides of a clipped row.
		side = PI * 0.5 if plant.size.x > plant.size.z else 0.0
		if _rng.randf() < 0.5:
			side += PI
	var count := 7 if tree else 4 if skyline else 2
	side += _rng.randf_range(-0.39, 0.39)
	for i in count:
		var angle := side + i * 2.4
		if tree and not core:
			angle = side + (i - count * 0.5) * 0.36
		var y := _rng.randf_range(-0.77, 0.97) if tree and not core else _rng.randf_range(0.08, 0.98)
		var aim := Vector3(cos(angle), 0.0, sin(angle)) * sqrt(1.0 - y * y) + Vector3.UP * y
		var scale := radius * Vector3(1.13, 0.82, 1.13) * _rng.randf_range(0.33, 0.57)
		var base := centre + radius * aim * _rng.randf_range(0.64, 0.77)
		var tone := LIGHT if y > 0.47 else DARK if y < -0.34 else MID
		_puff(base, scale, tone)
		if not skyline and (i % 2 == 0 or not tree):
			_sprig(base + aim * scale * 0.86, aim, scale.length() * 0.24, tone)


func _puff(base: Vector3, size: Vector3, tone: int) -> void:
	var paint := _leaf[tone]
	var start := paint.points.size()
	var tilt := _rng.randf_range(-0.19, 0.19)
	for normal in _shape:
		var p := normal * size
		p.y += tilt * p.x
		paint.points.append(base + p)
		paint.normals.append((normal / size).normalized())
	for i in _faces:
		paint.triangles.append(start + i)


# A curled three-leaf tip, folded along each vein. Fan the blades
# sideways so they trail over the curved top of the next bough.
func _sprig(at: Vector3, aim: Vector3, size: float, tone: int) -> void:
	var side := Vector3.UP.cross(aim).normalized()
	var up := aim.cross(side)
	var lean := _rng.randf_range(-0.84, 0.84)
	for i in range(-1, 2):
		var ray := (0.39 * aim + up * _rng.randf_range(0.53, 0.95) + side * (i * 0.93 + lean)).normalized()
		var span := size * _rng.randf_range(0.91, 1.35)
		var across := aim.cross(ray).normalized()
		var face := ray.cross(across)
		var mid := at + span * (0.51 * ray + 0.13 * face)
		var tip := at + span * ray
		for sign_x: float in [-1.0, 1.0]:
			var paint := _leaf[tone if sign_x < 0 else (LIGHT if tone == MID else MID)]
			var edge := mid + (sign_x * 0.25 * across - 0.09 * face) * span
			var start := paint.points.size()
			for point in [at, edge - ray * span * 0.06, edge + ray * span * 0.20, tip, mid]:
				paint.points.append(point)
				paint.normals.append((face + sign_x * 0.35 * across).normalized())
			for j in [0, 1, 4, 4, 1, 2, 4, 2, 3]:
				paint.triangles.append(start + j)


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
			_limb(a, foot, radius * 0.52, radius * 0.33)
			_limb(foot, side * radius * 1.91 + Vector3.DOWN * 0.05, radius * 0.33, 0.032)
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
		_limb(root - aim * 0.043, elbow, wide, wide * 0.64)
		_limb(elbow, centre, wide * 0.64, 0.014)
		_limb(elbow, twig, wide * 0.46, 0.011)
		var r := extent * 0.16
		_puff(twig, Vector3(r, r * 0.73, r), MID)
		_puff(twig + r * (aim * 0.62 + Vector3.UP * 0.39), Vector3.ONE * r * 0.65, LIGHT)
		_sprig(twig + aim * r * 0.79, aim, r * 0.74, MID)


func _limb(a: Vector3, b: Vector3, wide: float, thin: float) -> void:
	var start := _bark.points.size()
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.UP).normalized()
	for j in 7:
		var normal := side.rotated(axis, j * TAU / 7.0)
		# Overlap at a fork so a bent elbow has no bright seam.
		_bark.points.append(a + wide * (normal - axis * 0.48))
		_bark.points.append(b + thin * (normal + axis * 0.48))
		for k in 2:
			_bark.normals.append(normal)
			_bark.colours.append(Color.WHITE)
		var q := j * 2
		for k in [0, 1, 2, 1, 3, 2]:
			_bark.triangles.append(start + (q + k) % 14)
