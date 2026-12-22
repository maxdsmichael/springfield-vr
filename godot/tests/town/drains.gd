# The street drains: every kerb runs downhill to an inlet, every inlet stands clear of the places
# people and cars cross, and the water in the gutters is all accounted for.
extends Node

const Drains := preload("res://town/runoff/drains.gd")


func run(app: Node) -> void:
	var now := Time.get_ticks_msec()
	var plan: RefCounted = Drains.new()
	plan._build(app.terrain, app.lots)
	print("DRAINS planned in ", Time.get_ticks_msec() - now, " ms | ", plan.reaches.size(), " reaches, ",
			plan.inlets.size(), " inlets, ", plan.cell_count, " cells")
	var bad := 0
	bad += _downhill(plan)
	bad += _inlets(app, plan)
	bad += _water(app)
	print("DRAINS ", "ok" if bad == 0 else "FAILED %d" % bad)
	get_tree().quit(1 if bad else 0)


func _check(ok: bool, what: String) -> int:
	print("  ", "ok   " if ok else "FAIL ", what)
	return 0 if ok else 1


func _downhill(plan: RefCounted) -> int:
	var land: RefCounted = plan.land
	var climbs := []
	var lost := []
	var longest := 0.0
	var metres := 0.0
	for r in plan.reaches.size():
		var reach: RefCounted = plan.reaches[r]
		metres += reach.length
		longest = maxf(longest, reach.length)
		var low := INF
		for p: Vector2 in reach.points:
			var h: float = land.height(p.x, p.y)
			# Round a corner the pan is laid a little deeper than the land, so a rise this small is hidden.
			if h > low + 0.05:
				climbs.append("%d at %s by %.2f" % [r, p, h - low])
				break
			low = minf(low, h)
		if reach.points[-1].distance_to(plan.inlets[reach.inlet].at) > 0.01:
			lost.append(r)
		# What gets past an inlet has to end somewhere too.
		var seen := {}
		var k: int = r
		while k >= 0 and not seen.has(k):
			seen[k] = true
			k = plan.inlets[plan.reaches[k].inlet].next
		if k >= 0:
			lost.append(r)
	return _check(climbs.is_empty(), "no reach runs uphill " + str(climbs.slice(0, 6))) \
			+ _check(lost.is_empty(), "every reach ends at an inlet " + str(lost.slice(0, 6))) \
			+ _check(longest < 90.0, "longest reach %.1f m, %.0f m of gutter" % [longest, metres])


func _inlets(app: Node, plan: RefCounted) -> int:
	var land: RefCounted = plan.land
	var bad := []
	for n in plan.inlets.size():
		var inlet: RefCounted = plan.inlets[n]
		var along: float = inlet.at.x if inlet.along.y == 0.0 else inlet.at.y
		for centre: float in (land.xs if inlet.along.y == 0.0 else land.zs):
			if absf(centre - along) < 6.8 + plan.GRATE:       # stop line, zebra and ramp
				bad.append("%s on a crossing" % inlet.at)
		if inlet.from.is_empty():
			bad.append("%s catches nothing" % inlet.at)
		if inlet.along.y != 0.0:
			continue
		if not plan._clear(_as_run(inlet, land), 0.0):
			bad.append("%s in the way" % inlet.at)
	var missing := []
	for i in app.lots.size():
		if not plan.spouts[i].has("cell"):
			missing.append(app.lots[i].id)
	return _check(bad.is_empty(), "inlets keep clear of crossings, ramps, drives and walks " + str(bad.slice(0, 6))) \
			+ _check(missing.is_empty(), "every roof drain reaches a gutter " + str(missing.slice(0, 6)))


# A storm, a cloudburst and the hour after, on a grid of the test's own.
func _water(app: Node) -> int:
	var grid := UtilityGrid.new()
	add_child(grid)
	grid.setup(app, app.lots)
	var streets: RefCounted = grid.streets
	var plan: RefCounted = streets.plan
	# The reach whose water has furthest to go: the top is wet long before the bottom is full.
	var long: RefCounted = plan.reaches[0]
	for reach in plan.reaches:
		if reach.fall[0] > 0.02 and reach.length > long.length:
			long = reach
	var top: int = 2 * long.first + 1
	var end: int = 2 * (long.first + long.cells - 1) + 1
	var arrives := []
	var now := Time.get_ticks_usec()
	for k in 1200:
		grid.set_rain(30.0)
		grid.advance(1.0)
		arrives.append(Vector2(streets.flows[top], streets.flows[end]))
	var ms := (Time.get_ticks_usec() - now) / 6000.0 / 1000.0
	var full: Vector2 = arrives[-1]
	var first := arrives.find_custom(func(v: Vector2) -> bool: return v.x > full.x * 0.5)
	var half := arrives.find_custom(func(v: Vector2) -> bool: return v.y > full.y * 0.5)
	var bad := _check(half > first and full.y > full.x, "the bottom of %.0f m fills after the top: %d s, %d s; %.2f and %.2f L/s"
			% [long.length, first, half, full.x, full.y])
	bad += _check(ms < 4.0, "a storm step takes %.2f ms" % ms)
	bad += _ledger(grid, "storm")
	var stood: float = grid.summary().street_ponded_litres
	grid.set_rain(110.0)
	grid.advance(600.0)
	var pond: float = grid.summary().street_ponded_litres
	bad += _check(pond > stood + 1000.0, "a hurricane stands in the dips: %.0f L, %.0f L in a storm" % [pond, stood])
	bad += _ledger(grid, "hurricane")
	grid.set_rain(0.0)
	grid.advance(180.0)
	bad += _check(streets.flows[end] > 0.05, "still running three minutes after the rain: %.2f L/s" % streets.flows[end])
	var dry := 180
	while not grid.asleep() and dry < 7200:
		grid.advance(30.0)
		dry += 30
	bad += _check(grid.asleep() and streets.wet == 0 and streets.flows.count(0.0) == streets.flows.size(),
			"dry and asleep after %d min" % (dry / 60))
	bad += _ledger(grid, "dry")
	grid.queue_free()
	return bad


func _ledger(grid: Node, when: String) -> int:
	var s: Dictionary = grid.summary()
	var came: float = s.street_rain_litres + s.street_spout_litres
	var left: float = came - s.street_film_litres - s.street_gutter_litres - s.street_ponded_litres - s.street_drained_litres
	return _check(came > 0.0 and absf(left) < came * 1e-6, "%s: %.0f L came into the streets, %.6f L unaccounted for" % [when, came, left])


func _as_run(inlet: RefCounted, land: RefCounted) -> RefCounted:
	var run: RefCounted = Drains.Run.new()
	run.from = inlet.at
	run.along = inlet.along
	run.out = inlet.out
	run.avenue = true
	run.line = land.zs.bsearch(inlet.at.y - 4.0)
	return run
