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


static func build(room: Node3D, holes: Array[AABB]) -> OccluderInstance3D:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var local_holes: Array[AABB] = []
	for hole in holes:
		local_holes.append(room.transform.affine_inverse() * hole)
	for child in room.get_children():
		var part := child as MeshInstance3D
		if not part or not part.mesh or not part.visible:
			continue
		var info := House.extras(part)
		if info.get("kind", "") not in ["wall", "floor", "ceiling"] or info.has("behaviour"):
			continue
		var opaque := true
		for surface in part.mesh.get_surface_count():
			var material := part.get_active_material(surface) as BaseMaterial3D
			if not material or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				opaque = false
				break
		if not opaque:
			continue
		var faces := part.transform * part.mesh.get_faces()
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
