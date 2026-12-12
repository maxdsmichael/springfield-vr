# How a toilet is put together, checked the same way in each room that has one (tests/rooms/half-bath.gd,
# bathroom.gd, parents-bathroom.gd). A playtest found the toilets "doubled up": the bowl was a pot standing
# on a second round pot (the pedestal and its foot), the tank hung on the wall over a thin slab, and the
# lid, opened, went half into the tank, so half a lid showed above it and half on its front.
extends RefCounted


# `toilet` is the prop's behaviour (behaviours/toilet.gd).
static func check(t: Node, toilet: Node, room: String) -> void:
	var prop := toilet.water.get_parent() as MeshInstance3D
	var floor_y := _box(prop.get_parent().get_node("floor")).end.y
	var body := _box(prop)

	# One body, one seat, one lid: nothing else drawn inside the bowl's outline, seen from above.
	var inside: Array[String] = []
	var seats := 0
	var lids := 0
	for mi: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.material_override == t.app.house.ink_material or mi.material_override == t.app.house.line_material:
			continue
		var part := String(mi.name)
		seats += int(part == "moving toilet seat")
		lids += int(part == "moving toilet lid")
		if part.begins_with("moving ") or mi.get_meta("no_ink", false):
			continue
		var c := _box(mi).get_center()
		var dx := (c.x - body.get_center().x) / (body.size.x / 2.0)
		var dz := (c.z - body.get_center().z) / (body.size.z / 2.0)
		if dx * dx + dz * dz < 1.0:
			inside.append(part)
	inside.append(String(prop.name))   # the body itself, last
	t.check("%s: the toilet is one body, one seat and one lid (inside the bowl: %s; %d seats, %d lids)" % [room, ", ".join(inside), seats, lids],
			inside.size() == 1 and seats == 1 and lids == 1)
	t.check("%s: the body stands on the floor, its rim at seat height (%.3f to %.3f m)" % [room, body.position.y - floor_y, body.end.y - floor_y],
			absf(body.position.y - floor_y) < 0.005 and body.end.y - floor_y > 0.38 and body.end.y - floor_y < 0.41)

	# The tank sits on the toilet's back: its bottom on the neck's top, the neck under its middle.
	var tank := _box(prop.get_node("toilet tank"))
	var neck := _box(prop.get_node("toilet neck"))
	var under := Vector3(tank.get_center().x, neck.get_center().y, tank.get_center().z)
	t.check("%s: the tank rests on the toilet's back (%.3f m apart)" % [room, tank.position.y - neck.end.y],
			absf(tank.position.y - neck.end.y) < 0.002 and neck.has_point(under) and neck.intersects(body))

	# All the way up, the lid leans on the tank and doesn't go into it; nor does the seat up under it.
	var tanks: Array[AABB] = [tank, _box(prop.get_node("toilet tank lid"))]
	var lid: Hinge = toilet.lid
	var seat: Hinge = toilet.seat
	lid.set_angle(lid.high)
	seat.set_angle(0.0)
	await t._frames(3)   # the parts follow their hinges' bodies on the next physics steps
	var lid_in := _deepest(lid.part, tanks)
	t.check("%s: the lid all the way up (%.0f degrees) stays out of the tank (%.1f cm in)" % [room, rad_to_deg(lid.high), lid_in * 100.0], lid_in < 0.001)
	t.check("%s: and leans on it (%.1f cm off)" % [room, _nearest(lid.part, tanks) * 100.0], _nearest(lid.part, tanks) < 0.015)
	seat.set_angle(seat.high)
	await t._frames(3)
	var seat_in := _deepest(seat.part, tanks)
	t.check("%s: the seat all the way up (%.0f degrees) stays out of the tank (%.1f cm in)" % [room, rad_to_deg(seat.high), seat_in * 100.0], seat_in < 0.001)
	seat.set_angle(0.0)
	lid.set_angle(0.0)
	await t._frames(3)


static func _box(node: Node) -> AABB:
	var mi := node as MeshInstance3D
	return mi.global_transform * mi.mesh.get_aabb()


static func _points(mi: Node) -> PackedVector3Array:
	var m := mi as MeshInstance3D
	var out := PackedVector3Array()
	for s in m.mesh.get_surface_count():
		for v: Vector3 in m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			out.append(m.global_transform * v)
	return out


# How far the part's deepest point is inside any of the boxes, in metres (0: none is).
static func _deepest(part: Node, boxes: Array[AABB]) -> float:
	var deepest := 0.0
	for p in _points(part):
		for b in boxes:
			if b.has_point(p):
				var lo := p - b.position
				var hi := b.end - p
				deepest = maxf(deepest, minf(minf(minf(lo.x, lo.y), lo.z), minf(minf(hi.x, hi.y), hi.z)))
	return deepest


# How near the part comes to any of the boxes, in metres.
static func _nearest(part: Node, boxes: Array[AABB]) -> float:
	var nearest := INF
	for p in _points(part):
		for b in boxes:
			nearest = minf(nearest, (p - p.clamp(b.position, b.end)).length())
	return nearest
