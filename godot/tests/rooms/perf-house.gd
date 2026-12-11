# Not a room: the house's repaint (house.gd _paint) lists each room's meshes once and keeps the list.
# A mesh put in a room after that is still painted with the room, and one taken out is left alone.
# Run it alone with `--room perf-house`.
extends RefCounted


func run(t: Node) -> void:
	var house: House = t.app.house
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
