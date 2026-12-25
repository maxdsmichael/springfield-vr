extends SceneTree

const Batch = preload("res://town/exteriors/batch.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# The grocery front loads the player, which needs the XR autoloads.
	var Exterior: GDScript = load("res://town/exteriors/exteriors.gd")
	# GDScript can abort an individual builder and still finish a street.
	# Check each script before testing the combined batches.
	for kind: String in Exterior.FRONTS:
		if not Exterior.FRONTS[kind].can_instantiate():
			push_error("Missing street front for " + kind)
			quit(1)
			return
	for key: String in Exterior.LANDMARKS:
		if not Exterior.LANDMARKS[key].can_instantiate():
			push_error("Missing landmark for " + key)
			quit(1)
			return
	var buildings: Node3D = Exterior.new()
	var lots := []
	for kind: String in ["school", "school-commons", "moes", "plant", "plant-office", "mansion", "kwik",
			"milhouse", "flanders", "house", "office", "shop", "warehouse", "apartment"]:
		var special: bool = kind in Exterior.PAINT
		var x := 50.0 * lots.size()
		lots.append({"id": kind, "kind": kind, "rect": Rect2(x, 0, 16, 12), "block": "one",
				"height": 4.0 if special else 9.0, "floor": -0.34, "special": special,
				"front": "south", "entry": Vector3(x + (10 if kind == "moes" else 8), -0.34, 12),
				"outlet": Vector3(x + 0.45, -0.34, 12.25)})
	buildings.setup(root, lots)
	var batches := buildings.find_children("*", "MeshInstance3D", false, false)
	# The block's two merged meshes, then the music room's prints and its instruments.
	assert(batches.size() == 4 and buildings.lights.get_child_count() == 1)
	var glasswork := buildings.get_node("Windows")
	var sheet: MeshInstance3D = glasswork.get_node("Glass one")
	assert(sheet.visible and sheet.mesh.surface_get_material(0) is ShaderMaterial)
	assert(glasswork.has_node("Reveals one") and glasswork.has_node("Furnishings one"))
	batches.append(sheet)
	buildings.lights.set_night(true)
	assert(buildings.lights.visible and buildings.lights.get_child(0).visible)
	buildings.lights.set_power("one", false)
	assert(not buildings.lights.get_child(0).visible)
	assert(sheet.visible and sheet.get_parent() != buildings.lights)
	buildings.lights.set_power("one", true)
	assert(buildings.lights.get_child(0).visible)
	# The glass itself is drawn once by the street. Both physical
	# shop windows still stop hands and the walking body.
	var store := preload("res://town/lots/lots.gd").new()
	buildings.add_child(store)
	for lot: Dictionary in lots:
		if lot.kind == "kwik":
			store.setup(buildings.lights, [lot])
			var body: StaticBody3D = store.get_node("kwik fixtures")
			var stops := 0
			for shape: CollisionShape3D in body.find_children("*", "CollisionShape3D", false, false):
				if shape.shape is BoxShape3D and is_equal_approx(shape.shape.size.x, 3.28):
					stops += 1
			assert(stops == 2)
	var fronts := {}
	for child: MeshInstance3D in batches:
		var vertices := child.mesh.get_faces()
		var placement: Transform3D = child.transform
		if child.get_parent() != buildings:
			placement = child.get_parent().transform * placement
		vertices = placement * vertices
		print(child.name, " triangles ", vertices.size() / 3)
		for i in range(0, vertices.size(), 3):
			var a := vertices[i]
			var b := vertices[i + 1]
			var c := vertices[i + 2]
			assert(a.is_finite() and b.is_finite() and c.is_finite())
			for lot: Dictionary in lots:
				if lot.special and absf(a.x - lot.entry.x) < 15:
					# A missing front also has a clear opening. Check that there
					# is a solid wall or window to the side of the door.
					if lot.kind in Exterior.FRONTS and not fronts.has(lot.kind):
						var probe: Vector3 = lot.entry + Vector3(2.6, 1.6, 0)
						if Geometry3D.segment_intersects_triangle(probe + Vector3.BACK * 2,
								probe + Vector3.FORWARD, a, b, c) != null:
							fronts[lot.kind] = true
					assert(Geometry3D.segment_intersects_triangle(lot.entry + Vector3(0, 1.5, 1),
							lot.entry + Vector3(0, 1.5, -1), a, b, c) == null)
					# The neighbours' single doors open a full metre, and the porch posts leave it clear.
					if lot.kind in Exterior.PITCH:
						for side: float in [-.49, .49]:
							for y: float in [.05, 2.05]:
								var edge: Vector3 = lot.entry + Vector3(side, y, 0)
								assert(Geometry3D.segment_intersects_triangle(edge + Vector3.BACK * 3,
										edge + Vector3.FORWARD, a, b, c) == null)
	for kind: String in Exterior.FRONTS:
		if not fronts.has(kind):
			push_error("No wall beside the entrance at " + kind)
			buildings.free()
			quit(1)
			return
	store.free()
	var bay := buildings.get_node("Bay glass") as StaticBody3D
	assert(bay and bay.get_child_count() == 5)
	assert(bay.collision_layer == (Layers.HAND_WORLD | Layers.WORLD))
	var before := buildings.get_child_count()
	var letters := Batch.new()
	letters.lettering("A", Vector3.ZERO, 1, 1, Color.WHITE)
	letters.bake(buildings, "Letters", buildings.paint, 0)
	assert(buildings.get_child_count() == before + 1)
	var faces: PackedVector3Array = buildings.get_node("Letters").mesh.get_faces()
	assert((faces[2] - faces[0]).cross(faces[1] - faces[0]).z > 0)
	buildings.free()
	print("Exterior checks passed")
	quit()
