# You can never fall out of the town. Stand a body the size of the player all round 742 and its
# neighbours, and drop rays on a fine grid: something solid must be underneath, everywhere outdoors.
extends Node

const Layers := preload("res://lib/layers.gd")


func run(app: Node) -> void:
	for n in 3:
		await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = app.get_world_3d().direct_space_state
	var mask: int = Layers.WORLD | Layers.STEPS
	var holes := {}
	var count := 0
	var x := -15.963    # never exactly on the seam between two slabs, where a ray can slip and a body cannot
	while x < 52.0:
		var z := -39.963
		while z < 30.0:
			var land: float = app.terrain.height(x, z)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 1.2 + land, z), Vector3(x, -0.6 + land, z), mask))
			count += 1
			# The basement stairs are the one way down.
			if hit.is_empty() and not app.house._wells.any(func(w: Rect2) -> bool: return w.grow(0.1).has_point(Vector2(x, z))):
				var key := Vector2i(floori(x), floori(z))
				holes[key] = holes.get(key, 0) + 1
			z += 0.1
		x += 0.1
	print("GROUND rays ", count, " player mask ", mask, " holes in ", holes.size(), " square metres")
	for key: Vector2i in holes:
		print("  hole ", key, " x", holes[key])
	print("WELLS ", app.house._wells)
	get_tree().quit(1 if holes.size() else 0)
