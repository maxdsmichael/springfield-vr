# The plain shapes that scripts build, made soft for the PC: a box loses its sharp edges, a rod and a ball get enough
# sides. The Quest keeps the plain ones.
extends RefCounted

const STEP := .0035       # a round shape gets a corner about every so many metres
static var triangles := _triangles()   # of a soft box: six faces, twelve edges, eight corners
static var _made := {}


# The same shape with soft edges. Whatever is no plain shape, or shows a picture, comes back as it is.
static func of(mesh: Mesh, paint: Material = null) -> Mesh:
	if not mesh is PrimitiveMesh or paint and not paint is BaseMaterial3D or paint and paint.albedo_texture:
		return mesh
	if mesh is SphereMesh or mesh is CapsuleMesh:
		if mesh.radius > .003:
			mesh.radial_segments = maxi(mesh.radial_segments, sides(mesh.radius))
			mesh.rings = maxi(mesh.rings, mesh.radial_segments / 2)
		return mesh
	if mesh is TorusMesh:
		mesh.rings = maxi(mesh.rings, sides(mesh.outer_radius))
		mesh.ring_segments = maxi(mesh.ring_segments, 14)
		return mesh
	var like := []
	if mesh is BoxMesh:
		like = [mesh.size, mesh.material]
		if mesh.size[mesh.size.min_axis_index()] < .002:
			return mesh        # a sheet or a label
	elif mesh is CylinderMesh:
		like = [mesh.top_radius, mesh.bottom_radius, mesh.height, mesh.cap_top, mesh.cap_bottom, mesh.radial_segments, mesh.material]
		if maxf(mesh.top_radius, mesh.bottom_radius) < .0015:
			return mesh
	else:
		return mesh
	if not _made.has(like):
		_made[like] = _box(mesh.size) if mesh is BoxMesh else _rod(mesh)
		_made[like].surface_set_material(0, mesh.material)
	return _made[like]


static func sides(radius: float) -> int:
	return clampi(ceili(TAU * radius / STEP / 4.0) * 4, 16, 72)


static func _box(size: Vector3) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for corner: Array in corners(size * .5, clampf(size[size.min_axis_index()] * .22, .0004, .004)):
		points.append(corner[1])
		normals.append(corner[2])
	return _mesh(points, normals, triangles)


# A rod, a cup or a cone, turned on its axis. An end without a lid keeps its plain rim.
static func _rod(from: CylinderMesh) -> ArrayMesh:
	var n := maxi(from.radial_segments, sides(maxf(from.top_radius, from.bottom_radius)))
	var half := from.height * .5
	var slope := Vector2(from.height, from.bottom_radius - from.top_radius).normalized()      # outward, up
	var rings: Array[Array] = []      # radius, height, normal (outward, up)
	for end: Array in [[from.bottom_radius, -1.0, from.cap_bottom, from.top_radius], [from.top_radius, 1.0, from.cap_top, from.bottom_radius]]:
		var r: float = end[0]
		var up: float = end[1]
		var cut := minf(minf(r * .25, from.height * .12), .003) if end[2] else 0.0
		var rim := [[0.0, up * half, Vector2(0, up)], [r - cut, up * half, Vector2(0, up)]] if end[2] and r > 0.0 else []
		rim.append([lerpf(r, end[3], cut / from.height), up * (half - cut), slope])
		if up > 0.0:
			rim.reverse()
		rings.append_array(rim)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var faces := PackedInt32Array()
	for ring: Array in rings:
		for i in n + 1:
			var out := Vector3(sin(i * TAU / n), 0, cos(i * TAU / n))
			points.append(out * ring[0] + Vector3.UP * ring[1])
			normals.append(out * ring[2].x + Vector3.UP * ring[2].y)
	for k in rings.size() - 1:
		for i in n:
			var a := k * (n + 1) + i
			var b := a + n + 1
			if rings[k][0] > 0.0:
				faces.append_array([a, b, a + 1])
			if rings[k + 1][0] > 0.0:
				faces.append_array([a + 1, b, b + 1])
	return _mesh(points, normals, faces)


static func _mesh(points: PackedVector3Array, normals: PackedVector3Array, faces: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Where the 24 corners of a soft box are: [number, place, normal].
static func corners(half: Vector3, r: float) -> Array:
	var out := []
	var inner := half - Vector3.ONE * minf(r, .3 * half[half.min_axis_index()] * 2.0)
	for n in 24:
		var axis := n / 8
		var normal := Vector3.ZERO
		normal[axis] = 1.0 if n & 4 else -1.0
		var place := normal * half
		place[(axis + 1) % 3] = inner[(axis + 1) % 3] * (1.0 if n & 2 else -1.0)
		place[(axis + 2) % 3] = inner[(axis + 2) % 3] * (1.0 if n & 1 else -1.0)
		out.append([n, place, normal])
	return out


static func _triangles() -> PackedInt32Array:
	var on := func(axis: int, side: Array) -> int:   # this corner of the box, on the face across that axis
		return axis * 8 + side[axis] * 4 + side[(axis + 1) % 3] * 2 + side[(axis + 2) % 3]
	var places := corners(Vector3.ONE, .3)
	var shapes := []
	for axis in 3:
		var b := (axis + 1) % 3
		var c := (axis + 2) % 3
		for one in 2:
			var ring := []
			for step: Array in [[0, 0], [0, 1], [1, 1], [1, 0]]:
				ring.append((axis * 2 + one) * 4 + step[0] * 2 + step[1])
			shapes.append(ring)
			for two in 2:
				var from := [0, 0, 0]
				from[b] = one
				from[c] = two
				var to := from.duplicate()
				to[axis] = 1
				shapes.append([on.call(b, from), on.call(b, to), on.call(c, to), on.call(c, from)])
	for n in 8:
		var side := [n & 1, n >> 1 & 1, n >> 2]
		shapes.append([on.call(0, side), on.call(1, side), on.call(2, side)])
	var out := PackedInt32Array()
	for ring: Array in shapes:
		var p: Vector3 = places[ring[0]][1]
		var q: Vector3 = places[ring[1]][1]
		var s: Vector3 = places[ring[2]][1]
		if (q - p).cross(s - p).dot(p + q + s) > 0.0:   # Godot's front face runs the other way round
			ring.reverse()
		for i in range(2, ring.size()):
			out.append_array([ring[0], ring[i - 1], ring[i]])
	return out
