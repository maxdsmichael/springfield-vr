# A ruler for the hand you see. It works out where the skin of the drawn hand is, as the graphics card draws it, and
# measures each finger against the drawn surface of a thing: how far off it is, and how deep in it. The box or the
# hull that the physics has of the thing plays no part. Used by tests/rooms/grips.gd.
extends RefCounted

const FAR := 0.06            # metres: a finger further off than this counts as in the air
const DIGITS := ["Thumb", "Index", "Middle", "Ring"]
const LONG := 20.0           # metres: the engine misses small triangles if it is asked about a short way (lib/scorch_patch.gd, meet)

var hand: XRController3D
var skin: MeshInstance3D
var skeleton: Skeleton3D
var points := {}             # finger, or "Palm" -> the skin, in the world, as last read
var bones := {}              # finger -> the line through its joints, in the world, as last read
var _rows := {}              # finger -> [[bone, weight, the point in that bone's frame], ...] for each point
var _chains := {}            # finger -> its bones, from the knuckle to the tip
var _poses: Array[Transform3D] = []
var _at := Transform3D()


func _init(c: XRController3D) -> void:
	hand = c
	skeleton = Hands.skeleton(c)
	skin = skeleton.find_children("*", "MeshInstance3D", true, false)[0]
	var arrays := skin.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var wide := int(ids.size() / verts.size())
	var binds := PackedInt32Array()
	for i in skin.skin.get_bind_count():
		var bone := skin.skin.get_bind_bone(i)
		binds.append(bone if bone >= 0 else skeleton.find_bone(skin.skin.get_bind_name(i)))
	var rows := []
	var names := []
	for i in verts.size():
		var row := []
		var most := 0.0
		var named := ""
		for k in range(i * wide, (i + 1) * wide):
			if weights[k] > 0.0:
				row.append([binds[ids[k]], weights[k], skin.skin.get_bind_pose(ids[k]) * verts[i]])
				if weights[k] > most:
					most = weights[k]
					named = skeleton.get_bone_name(binds[ids[k]])
		rows.append(row)
		var finger := named.get_slice("_", 0)
		names.append("Palm" if not finger in DIGITS or (finger != "Thumb" and "Metacarpal" in named) else finger)
	var seen := {}
	for i in verts.size():
		var key := (verts[i] * 10000.0).round()
		if not seen.has(key):
			seen[key] = true
			_rows.get_or_add(names[i], []).append(rows[i])
	for i in range(0, corners.size(), 3):      # and the middle of each triangle: the corners alone are a centimetre apart
		var row := []
		for k in 3:
			for one: Array in rows[corners[i + k]]:
				row.append([one[0], one[1] / 3.0, one[2]])
		_rows[names[corners[i]]].append(row)
	for finger: String in DIGITS:
		_chains[finger] = range(skeleton.get_bone_count()).filter(func(b: int) -> bool:
			var parts := skeleton.get_bone_name(b).split("_")
			return parts[0] == finger and (finger == "Thumb" or parts[1] != "Metacarpal"))
	skeleton.skeleton_updated.connect(_drawn)


func done() -> void:
	skeleton.skeleton_updated.disconnect(_drawn)


# As the fingers are drawn. Read a moment later, the skeleton says how they were before they closed.
func _drawn() -> void:
	_poses.clear()
	for b in skeleton.get_bone_count():
		_poses.append(skeleton.get_bone_global_pose(b))
	_at = skin.global_transform


# Takes down the hand as it was last drawn.
func read() -> void:
	for finger: String in _rows:
		var out := PackedVector3Array()
		for row: Array in _rows[finger]:
			var p := Vector3.ZERO
			for one: Array in row:
				p += (_poses[one[0]] * (one[2] as Vector3)) * one[1]
			out.append(p)
		points[finger] = _at * out
	for finger: String in _chains:
		var line := PackedVector3Array()
		for b: int in _chains[finger]:
			line.append(_poses[b].origin)
		bones[finger] = _at * line


# What is drawn of a thing: its mesh and what rides on it, without the ink. In the world, near the hand only.
class Drawn:
	var faces := PackedVector3Array()
	var meshes := []                # [TriangleMesh, from the world into it, its faces]

	func _init(top: Node3D, house: Node, near: AABB) -> void:
		for m: Node in [top] + top.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi == null or mi.mesh == null or not mi.is_visible_in_tree() or mi.mesh.get_surface_count() == 0:
				continue
			if mi.material_override is ShaderMaterial and mi.material_override.shader in [house.ink_material.shader, house.line_material.shader]:
				continue
			if not near.intersects(mi.global_transform * mi.mesh.get_aabb()):
				continue
			var tris := mi.mesh.generate_triangle_mesh()
			if tris == null:
				continue
			var own := tris.get_faces()
			var all := mi.global_transform * own
			var found := false
			for i in range(0, all.size(), 3):
				if near.intersects(AABB(all[i], Vector3.ZERO).expand(all[i + 1]).expand(all[i + 2])):
					faces.append(all[i])
					faces.append(all[i + 1])
					faces.append(all[i + 2])
					found = true
			if found:
				meshes.append([tris, mi.global_transform.affine_inverse(), own])

	# In a solid of it: most ways out of there come to the back of a face first.
	func holds(p: Vector3) -> bool:
		for m: Array in meshes:
			var at: Vector3 = m[1] * p
			var backs := 0
			var outward := signf((m[1] as Transform3D).basis.determinant())       # a mirrored mesh has its faces the other way round
			for way: Vector3 in [Vector3(1, .13, .07), Vector3(-1, .11, -.05), Vector3(.09, 1, .06), Vector3(-.07, -1, .12), Vector3(.05, -.08, 1), Vector3(.1, .07, -1)]:
				var hit: Dictionary = m[0].intersect_segment(at, at + way * LONG)
				if hit:
					var i: int = hit.face_index * 3
					var own: PackedVector3Array = m[2]
					if Plane(own[i], own[i + 1], own[i + 2]).normal.dot(way) * outward > 0.0:
						backs += 1
			if backs >= 5:
				return true
		return false

	# Where the way from the middle of a finger to its skin goes through a face of it, or null.
	func cuts(from: Vector3, to: Vector3) -> Variant:
		var first: Variant = null
		for m: Array in meshes:
			var hit: Dictionary = m[0].intersect_segment(m[1] * from, m[1] * (from + from.direction_to(to) * LONG))
			if hit:
				var at: Vector3 = (m[1] as Transform3D).affine_inverse() * hit.position
				if from.distance_to(at) < from.distance_to(to) and (first == null or from.distance_to(at) < from.distance_to(first)):
					first = at
		return first


# The nearest point of a triangle.
static func nearest(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp := p - c
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and d4 - d3 >= 0.0 and d5 - d6 >= 0.0:
		return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var sum := va + vb + vc
	return a if is_zero_approx(sum) else a + ab * (vb / sum) + ac * (vc / sum)


func box(finger: String) -> AABB:
	var all: PackedVector3Array = points[finger]
	var area := AABB(all[0], Vector3.ZERO)
	for p in all:
		area = area.expand(p)
	return area


# For each finger and the palm: [how far off the drawn thing it is, how deep in it, where it is deepest], in metres. The
# hand has been read.
func against(top: Node3D, house: Node) -> Dictionary:
	var whole := box("Palm")
	for finger: String in DIGITS:
		whole = whole.merge(box(finger))
	var drawn := Drawn.new(top, house, whole.grow(FAR))
	var found := {}
	for finger: String in points:
		found[finger] = _one(finger, drawn)
	return found


func _one(finger: String, drawn: Drawn) -> Array:
	var area := box(finger).grow(FAR)
	var near := PackedVector3Array()
	for i in range(0, drawn.faces.size(), 3):
		if area.intersects(AABB(drawn.faces[i], Vector3.ZERO).expand(drawn.faces[i + 1]).expand(drawn.faces[i + 2])):
			near.append_array([drawn.faces[i], drawn.faces[i + 1], drawn.faces[i + 2]])
	var gap := FAR
	var deep := 0.0
	var where := Vector3.ZERO
	for p: Vector3 in points[finger]:
		var least := INF
		for i in range(0, near.size(), 3):
			var off := p.distance_squared_to(nearest(p, near[i], near[i + 1], near[i + 2]))
			if off < least:       # never so for a triangle without a surface, which is nowhere
				least = off
		least = sqrt(least)
		gap = minf(gap, least)
		if least == INF:
			continue
		if finger != "Palm":
			var core := _core(finger, p)
			var cut: Variant = drawn.cuts(core, p)
			if cut != null:
				if minf(p.distance_to(cut), 0.02) > deep:
					deep = minf(p.distance_to(cut), 0.02)
					where = p
				continue
		if least > deep and drawn.holds(p):
			deep = least
			where = p
	return [0.0 if deep > 0.0 else gap, deep, where]


func _core(finger: String, p: Vector3) -> Vector3:   # the nearest point on the line of its joints
	var line: PackedVector3Array = bones[finger]
	var best := line[0]
	for i in range(1, line.size()):
		var q := Geometry3D.get_closest_point_to_segment(p, line[i - 1], line[i])
		if q.distance_squared_to(p) < best.distance_squared_to(p):
			best = q
	return best
