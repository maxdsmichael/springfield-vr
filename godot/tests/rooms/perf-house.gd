# Not a room: the house's repaint (house.gd _paint) lists each room's meshes once and keeps the list.
# A mesh put in a room after that is still painted with the room, and one taken out is left alone.
# And each room's batch (house.gd _batch_static_rooms) takes what is at its doorways too.
# Run it alone with `--room perf-house`.
extends RefCounted


func run(t: Node) -> void:
	var house: House = t.app.house
	# A threshold lies in its doorway. It is merged into its room's batch like the rest of the floor: one
	# drawn on its own is one more draw call every time its room is in view.
	var thresholds := house.find_children("threshold *", "MeshInstance3D", true, false)
	var apart := thresholds.filter(func(m: Node) -> bool: return not m.get_meta("batched", false)).map(func(m: Node) -> String: return str(house.get_path_to(m)))
	t.check("each threshold is merged into its room's batch (%d; apart: %s)" % [thresholds.size(), ", ".join(apart)], not thresholds.is_empty() and apart.is_empty())
	# The batch spans its room, so each doorway it reaches draws it: a shut door still shows what is round it.
	var view: RoomView = house.view
	var empty_sources := 0
	for group: PackedInt32Array in view._groups.values():
		for n in group:
			if is_instance_valid(view._nodes[n]) and view._nodes[n].has_meta("batched"):   # another room's test may have freed one
				empty_sources += 1
	t.check("crossing a threshold only switches the merged geometry", empty_sources == 0)
	t.check("the empty source meshes stay parked", thresholds.all(func(m: MeshInstance3D) -> bool:
		return not m.has_meta("batched") or m.layers == view.hidden_layer))
	var barriers := PackedInt32Array()
	for i in view.portals.size():
		if view.portals[i].door or view.portals[i].shutter:
			barriers.append(i)
	t.check("a still eye checks every moving barrier and skips open arches", barriers == view._barriers)
	var missing := []
	for p: Dictionary in view.portals:
		var near: AABB = (p.box as AABB).grow(0.1)
		for room: String in p.rooms:
			var batch := house.get_node(room).get_node_or_null("StaticBatch")
			var reaches := house.get_node(room).find_children("*", "MeshInstance3D", true, false).any(func(m: MeshInstance3D) -> bool: return m.get_meta("batched", false) and near.intersects(m.global_transform * m.get_aabb()))
			if batch and reaches and not (view._groups[p.key[room]] as PackedInt32Array).has(view._nodes.find(batch)):
				missing.append(p.key[room])
	t.check("and each doorway they reach draws that batch (%s)" % ", ".join(missing), missing.is_empty())
	var kitchen: Node3D = house.get_node("kitchen")
	house.light(kitchen, true)   # the kitchen's meshes are listed now
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.8, 0.7, 0.6)
	mi.material_override = paint
	kitchen.add_child(mi)
	house.light(kitchen, true)
	var on_col := paint.albedo_color
	house.light(kitchen, false)
	t.check("a mesh put in a room after its meshes were listed darkens with the room", paint.albedo_color.v < on_col.v * 0.8)
	house.light(kitchen, true)
	t.check("and lights up again with it", paint.albedo_color.is_equal_approx(on_col))
	kitchen.remove_child(mi)
	house.light(kitchen, false)
	t.check("a mesh taken out of the room is left as it was", paint.albedo_color.is_equal_approx(on_col))
	house.light(kitchen, true)
	mi.free()
