# Takes the four wheels out of a car's body, which is drawn as one mesh. All that lies inside the round of a wheel
# is that wheel: tyre, rim and cover. Nothing else of the car is there.
const INNER := .695      # metres from the middle of the car: the inside of a tyre
const OUTER := .975      # and the cover
const ROUND := .328      # a little more than a tyre's radius, less than a wheel arch's


# `middles`: where the axles end. Gives [body, [a mesh for each wheel]]. Each wheel has its middle at nought. The
# meta "from" on every mesh says which surface of the old one each of its own came out of. `ends`: a mesh of ink
# lines, in which every corner also knows the other end of its line.
static func cut(mesh: ArrayMesh, middles: Array, ends := false) -> Array:
	var made: Array[ArrayMesh] = []
	var from := []
	for k in middles.size() + 1:
		made.append(ArrayMesh.new())
		from.append(PackedInt32Array())
	for s in mesh.get_surface_count():
		var data := mesh.surface_get_arrays(s)
		var at: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var ids := PackedInt32Array(range(at.size())) if data[Mesh.ARRAY_INDEX] == null else data[Mesh.ARRAY_INDEX] as PackedInt32Array
		var which := PackedByteArray()      # by corner: 0 the body, 1 the first wheel ...
		which.resize(at.size())
		for i in at.size():
			var p := at[i]
			if absf(p.x) < INNER or absf(p.x) > OUTER:
				continue
			for k in middles.size():
				var m: Vector3 = middles[k]
				if m.x * p.x > 0.0 and Vector2(p.y - m.y, p.z - m.z).length() < ROUND:
					which[i] = k + 1
		var parts: Array[PackedInt32Array] = []
		for k in made.size():
			parts.append(PackedInt32Array())
		for i in range(0, ids.size(), 3):
			var k := which[ids[i]]
			if which[ids[i + 1]] != k or which[ids[i + 2]] != k:
				k = 0
			parts[k].append(ids[i])
			parts[k].append(ids[i + 1])
			parts[k].append(ids[i + 2])
		for k in made.size():
			if parts[k].is_empty():
				continue
			var some := data                  # the body keeps all its corners. Those of the wheels are not used any more
			if k:
				some = _some(data, parts[k], middles[k - 1], ends)
			else:
				some[Mesh.ARRAY_INDEX] = parts[0]
			made[k].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, some, [], {}, Stuff.kept(mesh, s))
			made[k].surface_set_name(made[k].get_surface_count() - 1, mesh.surface_get_name(s))
			made[k].surface_set_material(made[k].get_surface_count() - 1, mesh.surface_get_material(s))
			from[k].append(s)
	for k in made.size():
		made[k].set_meta("from", from[k])
	return [made[0], made.slice(1)]


# Only the corners that `ids` uses, seen from `middle`.
static func _some(data: Array, ids: PackedInt32Array, middle: Vector3, ends: bool) -> Array:
	var count: int = data[Mesh.ARRAY_VERTEX].size()
	var place := PackedInt32Array()
	place.resize(count)
	place.fill(-1)
	var old := PackedInt32Array()      # by new corner
	var index := PackedInt32Array()
	index.resize(ids.size())
	for i in ids.size():
		if place[ids[i]] < 0:
			place[ids[i]] = old.size()
			old.append(ids[i])
		index[i] = place[ids[i]]
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_INDEX] = index
	for kind in Mesh.ARRAY_INDEX:
		if data[kind] == null:
			continue
		var all: Variant = data[kind]
		var each: int = all.size() / count
		var some: Variant = all.duplicate()
		some.resize(old.size() * each)
		for i in old.size():
			for n in each:
				some[i * each + n] = all[old[i] * each + n]
		out[kind] = some
	out[Mesh.ARRAY_VERTEX] = Transform3D(Basis(), -middle) * (out[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	if ends:
		var other: PackedFloat32Array = out[Mesh.ARRAY_CUSTOM0]
		for i in old.size():
			for n in 3:
				other[i * 4 + n] -= middle[n]
		out[Mesh.ARRAY_CUSTOM0] = other
	return out
