extends SceneTree

const Exterior = preload("res://town/exteriors/exteriors.gd")
const Batch = preload("res://town/exteriors/batch.gd")


func _init() -> void:
	var buildings := Exterior.new()
	var lots := []
	for kind: String in ["school", "moes", "plant", "plant-office", "mansion", "kwik",
			"milhouse", "flanders", "house", "office", "shop", "warehouse", "apartment"]:
		var special := kind in Exterior.PAINT
		var x := 50.0 * lots.size()
		lots.append({"id": kind, "kind": kind, "rect": Rect2(x, 0, 16, 12), "block": "one",
				"height": 4.0 if special else 9.0, "floor": -0.34, "special": special,
				"front": "south", "entry": Vector3(x + (10 if kind == "moes" else 8), -0.34, 12),
				"outlet": Vector3(x + 0.45, -0.34, 12.25)})
	buildings.setup(root, lots)
	assert(buildings.get_child_count() == 2)
	for child: MeshInstance3D in buildings.get_children():
		var vertices := child.mesh.get_faces()
		print(child.name, " triangles ", vertices.size() / 3)
		for i in range(0, vertices.size(), 3):
			var a := vertices[i]
			var b := vertices[i + 1]
			var c := vertices[i + 2]
			assert(a.is_finite() and b.is_finite() and c.is_finite())
			for lot: Dictionary in lots:
				if lot.special and absf(a.x - lot.entry.x) < 15:
					assert(Geometry3D.segment_intersects_triangle(lot.entry + Vector3(0, 1.5, 1),
							lot.entry + Vector3(0, 1.5, -1), a, b, c) == null)
	var letters := Batch.new()
	letters.lettering("A", Vector3.ZERO, 1, 1, Color.WHITE)
	letters.bake(buildings, "Letters", buildings.paint, 0)
	assert(buildings.get_child_count() == 3)
	var faces: PackedVector3Array = buildings.get_child(2).mesh.get_faces()
	assert((faces[2] - faces[0]).cross(faces[1] - faces[0]).z > 0)
	buildings.free()
	print("Exterior checks passed")
	quit()

