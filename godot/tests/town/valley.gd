# The country round the town keeps its promises: it joins the lawns without a gap, the river runs where the
# streets say, nobody can walk out, the weather reaches the water, and nothing runs while nothing happens.
extends Node

const Shape := preload("res://town/valley/shape.gd")


func run(app: Node) -> void:
	var valley: Node3D = app.get_node("Valley")
	var bad := _join(app, valley) + _river(valley) + await _walls(app)
	app.weather.configure("clear", "summer")
	await get_tree().create_timer(0.5).timeout
	bad += _check(valley._voices.size() >= 6 and not valley._voices.any(func(v: AudioStreamPlayer3D) -> bool: return v.playing),
			"%d outfalls are silent in dry weather" % valley._voices.size())
	app.weather.configure("storm", "summer")
	await get_tree().create_timer(0.5).timeout
	bad += _check(valley._voices.all(func(v: AudioStreamPlayer3D) -> bool: return v.playing), "and run in a storm")
	var dry := []
	for paint: String in ["river", "country", "spill"]:
		if float(valley.get(paint).get_shader_parameter("rain")) <= 0.0:
			dry.append(paint)
	bad += _check(dry.is_empty(), "the rain reaches every paint %s" % [dry])
	app.weather.configure("blizzard", "winter")
	await get_tree().create_timer(4.5).timeout
	bad += _check(valley.country.get_shader_parameter("flakes") > 0.99, "the clouds come down in a blizzard")
	var lit := func() -> int: return valley._lights.filter(func(light: Array) -> bool: return light[0].visible).size()
	app.house.set_time_of_day("day")
	var by_day: int = lit.call()
	app.house.set_time_of_day("night")
	bad += _check(valley._lights.size() > 15 and by_day == 0 and lit.call() == valley._lights.size(),
			"%d lamps stand at the street ends and burn at night only" % valley._lights.size())
	var off: Array = valley._lights.filter(func(light: Array) -> bool: return light[1] == valley._lights[0][1])
	var block: String = app.lots[valley._lights[0][1]].block
	app.grid.set_power(block, false)
	bad += _check(not off.any(func(light: Array) -> bool: return light[0].visible) and lit.call() == valley._lights.size() - off.size(),
			"%d of them go out with district %s" % [off.size(), block])
	app.grid.set_power(block, true)
	var busy := []
	for part in valley.find_children("*", "", true, false):
		if part.is_processing() or part.is_physics_processing():
			busy.append(part.name)
	bad += _check(busy.is_empty() and not valley.is_processing(), "nothing runs every frame %s" % [busy])
	print("VALLEY ", "ok" if bad == 0 else "FAILED %d" % bad)
	get_tree().quit(1 if bad else 0)


# The first strip of the bank is tucked under the lawn. Walk along it and compare the two everywhere.
func _join(app: Node, valley: Node3D) -> int:
	const TUCK := 0.05
	var inside := func(p: Vector3) -> bool: return Shape.TOWN.grow(-0.2).has_point(Vector2(p.x, p.z))
	var town := Shape.TOWN
	var covered := 0.0
	var widest := 0.0
	for part in valley.get_children():
		if not String(part.name).begins_with("Bank ") or part is not MeshInstance3D:
			continue
		var points: PackedVector3Array = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, points.size(), 4):
			var a := points[i + 2]
			var b := points[i + 3]
			if not _on(town, a) or not _on(town, b) or a.is_equal_approx(b) or not (inside.call(points[i]) or inside.call(points[i + 1])):
				continue
			covered += Vector2(a.x - b.x, a.z - b.z).length()
			for k in 9:
				var p := a.lerp(b, k / 8.0)
				widest = maxf(widest, absf(p.y - app.terrain.G - app.terrain.ground(p.x, p.z)))
	var around := 2.0 * (town.size.x + town.size.y)
	return _check(absf(covered - around) < 3.0, "the bank meets the lawn all the way round (%.1f of %.1f m)" % [covered, around]) \
			+ _check(widest < TUCK, "and lies on its edge (%.3f m at the worst place)" % widest)


static func _on(town: Rect2, p: Vector3) -> bool:
	return minf(minf(absf(p.x - town.position.x), absf(p.x - town.end.x)), minf(absf(p.z - town.position.y), absf(p.z - town.end.y))) < 0.001


func _river(valley: Node3D) -> int:
	var shape: Shape = valley.shape
	var town := Shape.TOWN
	var flooded := []
	for i in 400:
		var t := i / 400.0
		for p: Vector2 in [Vector2(lerpf(town.position.x, town.end.x, t), town.end.y), Vector2(town.end.x, lerpf(town.position.y, town.end.y, t)),
				Vector2(town.position.x, lerpf(town.position.y, town.end.y, t))]:
			if shape.shore(p).x < 3.0:
				flooded.append(p)
	return _check(flooded.is_empty(), "the river stays out of the streets %s" % [flooded.slice(0, 4)]) \
			+ _check(shape.shore(Vector2(345, 173)).x < -8.0, "it runs under the bridge") \
			+ _check(shape.shore(Vector2(30, 392)).x < -8.0, "and past Riverfront Drive") \
			+ _check(shape.shore(Vector2(-350, 200)).x < -40.0, "and fills the reservoir beside Reservoir Drive")


func _walls(app: Node) -> int:
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = app.get_world_3d().direct_space_state
	var open := []
	var town := Shape.TOWN
	var middle := town.get_center()
	var yard := Shape.Site.YARD
	for i in 260:
		var p := Vector2(lerpf(town.position.x + 1, town.end.x - 1, (i % 60) / 59.0), town.position.y if i < 60 else town.end.y)
		if i >= 120:
			p = Vector2(town.position.x if i < 180 else town.end.x, lerpf(town.position.y + 1, town.end.y - 1, (i % 60) / 59.0))
		var inward := Vector2(0, signf(middle.y - p.y)) if i < 120 else Vector2(signf(middle.x - p.x), 0)
		# The north edge goes round the works. Check both returns and
		# the back of the yard instead of expecting a wall at the entrance.
		if i < 60 and p.x > yard.position.x and p.x < yard.end.x:
			p.y = yard.position.y
		elif i >= 240:
			p = Vector2(yard.position.x if i < 250 else yard.end.x, lerpf(yard.position.y+1, yard.end.y-1, (i%10)/9.))
			inward = Vector2.RIGHT if i < 250 else Vector2.LEFT
		var y: float = app.terrain.G + app.terrain.height(p.x, p.y) + 1.2
		var from := p + inward * 2.0
		var to := p - inward * 2.0
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(from.x, y, from.y), Vector3(to.x, y, to.y), 1)).is_empty():
			open.append(p)
	return _check(open.is_empty(), "nobody can walk out of the town %s" % [open.slice(0, 4)])


func _check(ok: bool, what: String) -> int:
	print("  ", "ok   " if ok else "FAIL ", what)
	return 0 if ok else 1
