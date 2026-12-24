# The hills keep their promises: streets you can walk and drive, level ground where rooms and the
# opening need it, meshes that touch the ground you stand on, and roof water that runs down to the street.
extends Node


func run(app: Node) -> void:
	var land: RefCounted = app.terrain
	var bad := 0
	var steepest := 0.0
	for j in land.zs.size():
		var x: float = land.xs[0]
		while x < land.xs[-1]:
			steepest = maxf(steepest, absf(land.along_avenue(j, x + 1.0) - land.along_avenue(j, x)))
			x += 1.0
	for i in land.xs.size():
		var z: float = land.zs[0]
		while z < land.zs[-1]:
			steepest = maxf(steepest, absf(land.along_street(i, z + 1.0) - land.along_street(i, z)))
			z += 1.0
	bad += _check(steepest < 0.09, "no street is steeper than 9%% (%.3f)" % steepest)
	var off := 0.0
	var worst := ""
	for zone: Rect2 in land.PINNED + [land.CORE]:
		for u in 9:
			for v in 9:
				var p: Vector2 = zone.position + zone.size * Vector2(u, v) / 8.0
				if absf(land.height(p.x, p.y)) > off:
					off = absf(land.height(p.x, p.y))
					worst = str(zone, p)
	bad += _check(off < 0.02, "pinned ground stays at grade (%.3f) %s" % [off, worst])
	var uphill := []
	var tilted := []
	for lot: Dictionary in app.lots:
		if lot.id == "home":
			continue
		if lot.outlet.y < lot.grate.y - 0.02:
			uphill.append("%s %.2f" % [lot.id, lot.outlet.y - lot.grate.y])
		var r: Rect2 = lot.rect
		for corner: Vector2 in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
			if absf(land.height(corner.x, corner.y) - lot.pad) > 0.04:
				tilted.append("%s %.2f" % [lot.id, land.height(corner.x, corner.y) - lot.pad])
	bad += _check(uphill.is_empty(), "roof water runs down to the street " + str(uphill.slice(0, 8)))
	bad += _check(tilted.is_empty(), "every building stands level %d %s" % [tilted.size(), tilted.slice(0, 8)])
	bad += _drapes(land)
	# Drop rays all over town. The first thing they meet must never be far below the drawn ground.
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = app.get_world_3d().direct_space_state
	var misses := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for n in 4000:
		var p := Vector2(rng.randf_range(-252, 312), rng.randf_range(-162, 340))
		if land.CORE.grow(1.0).has_point(p):
			continue
		var y: float = land.G + land.height(p.x, p.y)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 0.6, p.y), Vector3(p.x, y - 3.0, p.y), 1))
		if hit.is_empty() or hit.position.y < y - 0.2:
			misses.append(p)
	bad += _check(misses.is_empty(), "there is ground everywhere %d %s" % [misses.size(), misses.slice(0, 5)])
	print("TERRAIN ", "ok" if bad == 0 else "FAILED %d" % bad)
	get_tree().quit(1 if bad else 0)


# Cutting a mesh along the folds must neither lose a piece nor leave a corner off the ground.
func _drapes(land: RefCounted) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var lost := []
	var off := 0.0
	for n in 1500:
		var streets := n % 2 == 0
		var a := Vector3(rng.randf_range(-250, 300), land.G + 0.012, rng.randf_range(-160, 330))
		if n % 3 == 0:    # a kerb stone
			a.x = land.xs[n % land.xs.size()] + 3.5
		var b := a + Vector3(0, 0, rng.randf_range(0.5, 40) * 1.0)
		var c := a + Vector3(0.1 if n % 3 == 0 else rng.randf_range(0.9, 40), 0, 0)
		b.z = minf(b.z, 341.0)
		c.x = minf(c.x, 313.0)
		var up := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
		var laid: Array = land.drape([PackedVector3Array([a, b, c]), up,
				PackedColorArray([Color.RED, Color.RED, Color.RED]), PackedInt32Array([0, 1, 2])], streets)
		var area := 0.0
		for t in range(0, laid[3].size(), 3):
			var p: Vector3 = laid[0][laid[3][t]]
			var q: Vector3 = laid[0][laid[3][t + 1]]
			var r: Vector3 = laid[0][laid[3][t + 2]]
			area += absf((q.x - p.x) * (r.z - p.z) - (q.z - p.z) * (r.x - p.x))
			if not streets:
				var mid := (p + q + r) / 3.0
				var miss := absf(mid.y - a.y - land.height(mid.x, mid.z)) if n % 3 else 0.0
				off = maxf(off, miss)
		var whole := absf((b.x - a.x) * (c.z - a.z) - (b.z - a.z) * (c.x - a.x))
		if absf(area - whole) > 0.004 * whole + 0.002:
			lost.append("%s %s %s: %.2f of %.2f streets %s" % [a, b, c, area, whole, streets])
	# The upright face of a kerb is a line in plan. Its edge has to follow the street all the same.
	var x: float = land.xs[4] + 3.5
	var side: Array = land.drape([PackedVector3Array([Vector3(x, land.G + 0.018, 105), Vector3(x, land.G + 0.018, 160),
			Vector3(x, land.G + 0.007, 160)]), PackedVector3Array([Vector3.LEFT, Vector3.LEFT, Vector3.LEFT]),
			PackedColorArray([Color.RED, Color.RED, Color.RED]), PackedInt32Array([0, 1, 2])], true)
	for p: Vector3 in side[0]:
		off = maxf(off, land.G + land.height(p.x, p.z) - 0.16 - p.y)
	var bends := 0
	for z in range(106, 160):
		bends += int(absf(land.height(x, z - 1) + land.height(x, z + 1) - 2.0 * land.height(x, z)) > 0.001)
	lost.append_array([] if side[3].size() >= 3 * mini(bends, 4) else ["kerb face in %d pieces for %d bends" % [side[3].size() / 3, bends]])
	return _check(lost.is_empty(), "draping loses nothing %d %s" % [lost.size(), lost.slice(0, 5)]) \
			+ _check(off < 0.004, "a draped lawn lies on the land (%.4f)" % off)


func _check(ok: bool, what: String) -> int:
	print("  ", "ok   " if ok else "FAIL ", what)
	return 0 if ok else 1
