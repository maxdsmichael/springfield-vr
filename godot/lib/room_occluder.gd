# Clip the fixed shell around openings. The occlusion buffer uses a shared XR
# view, so leave extra room for either eye to see around a jamb or window frame.
extends RefCounted

const EYE_MARGIN := 0.09

static func openings(layout: Dictionary, room: String) -> Array[AABB]:
	var result: Array[AABB] = []
	for portal: Dictionary in layout.get("portals", []):
		if room in portal.rooms:
			result.append(_opening(portal.box))
	for window: Dictionary in layout.get("windows", []):
		if window.room == room:
			result.append(_opening(window.box))
	return result


static func _opening(box: Array) -> AABB:
	var low := Vector3(box[0][0], box[0][1], box[0][2])
	var high := Vector3(box[1][0], box[1][1], box[1][2])
	return AABB(low, high - low).grow(EYE_MARGIN)


# Both consumers start from the same fixed shell. Audio keeps the exact faces;
# only the stereo render buffer needs clearance around openings.
var acoustic: TriangleMesh
var _opaque := PackedVector3Array()
var _room: Node3D


func _init(room: Node3D) -> void:
	_room = room
	var faces := PackedVector3Array()
	_collect(room, Transform3D.IDENTITY, "", faces)
	if not faces.is_empty():
		acoustic = TriangleMesh.new()
		acoustic.create_from_faces(faces)


func _collect(parent: Node, transform: Transform3D, inherited_kind: String, faces: PackedVector3Array) -> void:
	for child in parent.get_children():
		var part := child as Node3D
		if not part or not part.visible:
			continue
		var info := House.extras(part)
		if not _fixed(info):
			continue
		var kind: String = info.get("kind", inherited_kind)
		var pose := transform * part.transform
		if part is MeshInstance3D and part.mesh and kind in ["wall", "floor", "ceiling"]:
			var mesh: Mesh = part.mesh
			var all_faces := pose * mesh.get_faces()
			faces.append_array(all_faces)
			var opaque := PackedInt32Array()
			for i in mesh.get_surface_count():
				var mat: Material = part.get_active_material(i)
				if mat == null or (mat is BaseMaterial3D and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED):
					opaque.append(i)
			if opaque.size() == mesh.get_surface_count():
				_opaque.append_array(all_faces)
			else:
				for i in opaque:
					var arrays := mesh.surface_get_arrays(i)
					var surface := ArrayMesh.new()
					surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Stuff.kept(mesh, i))
					_opaque.append_array(pose * surface.get_faces())
		_collect(child, pose, kind, faces)


static func _fixed(info: Dictionary) -> bool:
	for motion in ["hinge", "swings", "spin", "slide", "knob", "button", "cloth"]:
		if info.has(motion):
			return false
	return info.get("tag", "fixed") in ["fixed", "opens"]


func blocks(from: Vector3, to: Vector3) -> bool:
	if acoustic == null:
		return false
	# A knock originates on the surface itself. Only count faces between the endpoints.
	var delta := to - from
	if delta.length_squared() < 0.0016:
		return false
	var inset := delta.normalized() * 0.02
	return not acoustic.intersect_segment(_room.to_local(from + inset), _room.to_local(to - inset)).is_empty()


# A pair of nearby room volumes can transmit through a shared wall or floor
# only where a structural face actually occupies their common boundary.
func has_boundary(box: AABB, axis: int) -> bool:
	if acoustic == null:
		return false
	var faces := _room.global_transform * acoustic.get_faces()
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		if absf((b - a).cross(c - a)[axis]) < 0.000001:
			continue
		if not AABB(a, Vector3.ZERO).expand(b).expand(c).intersects(box):
			continue
		var polygon := PackedVector3Array([a, b, c])
		for k in 3:
			var normal := Vector3.ZERO
			normal[k] = 1.0
			polygon = Geometry3D.clip_polygon(polygon, Plane(normal, box.end[k]))
			if polygon.size() < 3:
				break
			polygon = Geometry3D.clip_polygon(polygon, Plane(-normal, -box.position[k]))
			if polygon.size() < 3:
				break
		for j in range(1, polygon.size() - 1):
			if absf((polygon[j] - polygon[0]).cross(polygon[j + 1] - polygon[0])[axis]) > 0.000001:
				return true
	return false


func render_shape(holes: Array[AABB]) -> OccluderInstance3D:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var local_holes: Array[AABB] = []
	for hole in holes:
		local_holes.append(_room.transform.affine_inverse() * hole)
	var faces := _opaque
	for i in range(0, faces.size(), 3):
		var triangle := faces.slice(i, i + 3)
		var bounds := AABB(triangle[0], Vector3.ZERO).expand(triangle[1]).expand(triangle[2]).grow(0.0001)
		var pieces: Array[PackedVector3Array] = [triangle]
		for hole in local_holes:
			if bounds.intersects(hole):
				var next: Array[PackedVector3Array] = []
				for piece in pieces:
					_outside(piece, hole, next)
				pieces = next
		for piece in pieces:
			var first := vertices.size()
			vertices.append_array(piece)
			for j in range(1, piece.size() - 1):
				indices.append(first)
				indices.append(first + j)
				indices.append(first + j + 1)
	if indices.is_empty():
		return null
	var shape := ArrayOccluder3D.new()
	shape.set_arrays(vertices, indices)
	var occluder := OccluderInstance3D.new()
	occluder.occluder = shape
	return occluder


# Disjoint convex pieces left after subtracting the six half-spaces of a box.
# Godot keeps the side behind the clipping plane.
static func _outside(polygon: PackedVector3Array, hole: AABB, result: Array[PackedVector3Array]) -> void:
	for axis in 3:
		var normal := Vector3.ZERO
		normal[axis] = 1.0
		for plane: Plane in [Plane(-normal, -hole.position[axis]), Plane(normal, hole.end[axis])]:
			var outside := Geometry3D.clip_polygon(polygon, -plane)
			if outside.size() > 2:
				result.append(outside)
			polygon = Geometry3D.clip_polygon(polygon, plane)
			if polygon.size() < 3:
				return
