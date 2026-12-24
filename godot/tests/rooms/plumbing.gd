# Test the actual supply knob and flush lever. Litres from the mains
# count separately from cold water already in a cistern at startup.
extends RefCounted


func run(t: Node) -> void:
	var fixtures := {}
	var tissue: Node
	var kitchen: Node
	for part in t.app.house.behaviours:
		if part.has_method("flushing"):
			fixtures[String(part.get_meta("room").name)] = part
		if part.has_method("flush_sheet"):
			if part.wide > .2:
				kitchen = part
			elif part.get_meta("room").name == "half-bath":
				tissue = part
	for room in ["half-bath", "bathroom", "parents-bathroom"]:
		var toilet: Node = fixtures.get(room)
		t.check("there is a toilet in the " + room, toilet != null)
		if not toilet:
			continue
		var tank: Node = toilet.plumbing
		if not Settings.pc_detail:
			t.check("the standard toilet keeps its original flush", tank == null)
			continue
		t.check(room + " has a full tank and a primed trap", tank != null and tank.water == tank.FULL
				and tank.bowl.water == tank.TRAP and tank.valve.share() == 1.0 and not tank.is_physics_processing())
		if tank:
			var above: Vector3 = tank.surface() + Vector3.UP * .3
			t.check("a seated cover blocks water and fingers", tank.catches(above) == -INF and not tank.bob.takeable(t.left))
	if not Settings.pc_detail or not fixtures.has("half-bath") or not fixtures["half-bath"].plumbing:
		return
	var wc: Node = fixtures["half-bath"]
	var before := _accounted(t)
	await _shutoff(t, wc)
	t.check("the supply and drain balance to a tenth of a millilitre", absf(_accounted(t) - before) < .0001)
	t.check("there is tissue and a separate kitchen towel roll", tissue != null and kitchen != null)
	if tissue and kitchen:
		await _clog(t, wc, tissue, kitchen)
	var poured := 0.0
	if fixtures.has("bathroom") and fixtures["bathroom"].plumbing:
		poured = await _manual_fill(t, fixtures["bathroom"])
	var err := _accounted(t) - before - poured
	print("WC TEST supply ", WaterDrain.cistern_supply_litres, " rim ", wc.plumbing.spilt, " balance error ", err)
	t.check("the drain, spill and recovered water agree with the mains", absf(err) < .0001)
	t.app.house.tidy()
	await t._frames(10)
	t.check("tidy resets valves, water and obstructions", not wc.plumbing.clogged and wc.plumbing.water == wc.plumbing.FULL
			and wc.plumbing.bowl.water == wc.plumbing.TRAP and wc.plumbing.valve.share() == 1.0
			and not wc.plumbing.is_physics_processing() and WaterDrain.cistern_supply_litres == 0.0)


func _shutoff(t: Node, wc: Node) -> void:
	var hz := Engine.physics_ticks_per_second
	var tank: Node = wc.plumbing
	var valve: Knob = tank.valve
	var at := valve.part.global_position
	var axis := valve.part.global_basis.z
	await t._carry(t.right, at + axis * .20)
	await t._go(t.right, at)
	await t._grip(t.right, true)
	t.check("the right hand takes the blue stop", valve.holder == t.right)
	var start: Basis = t.right.global_basis
	for step in 22:
		t.right.global_basis = Basis(axis, deg_to_rad(-70) * (step + 1) / 22) * start
		await t._frames(1)
	await t._grip(t.right, false)
	await t._go(t.right, at + axis * .20)
	t.right.global_basis = start
	t.check("a clockwise turn shuts the supply off", valve.share() == 0.0)
	await t._press(wc.handle)
	await t._frames(hz * 3)
	print("WC TEST isolated ", tank.water, " trap ", tank.bowl.water, " supply ", tank.supplied)
	t.check("one flush still works without a supply", wc.flushes == 1 and tank.water < .0001
			and absf(tank.bowl.water - tank.LOW) < .0001 and tank.supplied == 0.0 and not tank.is_physics_processing())
	await t._press(wc.handle)
	t.check("the empty handle cannot spend the same flush twice", wc.flushes == 1 and not wc.flushing())
	var cover: Carried = tank.cover
	var rest := cover.body.global_position
	var up := rest + Vector3.UP * .29
	await t._carry(t.right, up)
	await t._go(t.right, rest + Vector3.UP * .017, 22)
	await t._grip(t.right, true)
	await t._go(t.right, up, 27)
	t.check("the cover comes off to expose a refillable tank", cover.holder == t.right
			and tank.catches(up) != -INF and cover.body.global_position.y - rest.y > .20)
	await t._go(t.right, up + axis * .46, 24)
	var bob: Holdable = tank.bob
	var at_float := bob.part.global_position
	await t._carry(t.left, at_float + Vector3.UP * .45)
	await t._go(t.left, at_float, 30)
	await t._grip(t.left, true)
	await t._go(t.left, at_float + Vector3.UP * .25, 26)
	valve.turn_to(valve.high)
	valve.turned.emit(1)
	await t._frames(hz / 2)
	t.check("holding the float up keeps a reopened valve quiet", bob.holder == t.left and tank.supplied == 0.0)
	await t._grip(t.left, false)
	await t._go(t.left, at_float + Vector3.UP * .46)
	await t._go(t.right, up, 21)
	await t._go(t.right, rest + Vector3.UP * .025, 26)
	await t._grip(t.right, false)
	await t._go(t.right, up, 21)
	await t._frames(hz * 4)
	t.check("the cover seats again and the inlet stops at its mark", cover.body.global_position.distance_to(rest) < .005
			and is_equal_approx(tank.water, tank.FULL) and is_equal_approx(tank.bowl.water, tank.TRAP)
			and is_equal_approx(tank.supplied, 7.55) and not tank.is_physics_processing())


func _clog(t: Node, wc: Node, tissue: Node, kitchen: Node) -> void:
	var hz := Engine.physics_ticks_per_second
	var tank: Node = wc.plumbing
	await t._carry(t.left, tank.bowl.surface() + Vector3.UP * .78)
	wc.lid.set_angle(wc.lid.high)
	await t._frames(4)
	var pool: Vector3 = tank.bowl.surface()
	# Drop through the seat with only the lid up. A solid box around
	# the seat used to catch paper in midair across the whole opening.
	var paper: Carried = tissue._piece(pool + Vector3.UP * .10, pool)
	paper.body.global_transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), pool + Vector3.UP * .23)
	paper.body.freeze = false
	await t._frames(hz)
	t.check("one loose sheet fits the trap", not tank.clogged and tank._paper.size() == 1)
	wc.flush()
	await t._frames(hz * 2)
	t.check("the siphon carries an unheld sheet away", tissue.pieces.is_empty())
	await t._frames(hz * 4)
	wc.seat.set_angle(wc.seat.high)
	await t._frames(4)
	var towel: Carried = kitchen._piece(pool + Vector3.UP * .11, pool)
	towel.body.global_position = pool + Vector3.UP * .25
	towel.body.freeze = false
	await t._frames(hz)
	t.check("a folded kitchen sheet blocks the same trap", tank.clogged)
	var floor_start: float = WaterDrain.summary(t.get_tree()).active_surface_litres
	wc.flush()
	await t._frames(hz * 6)
	var wet: float = WaterDrain.summary(t.get_tree()).active_surface_litres - floor_start
	print("WC TEST blocked ", tank.bowl.water, " spilt ", tank.spilt, " floor ", wet)
	t.check("a blocked bowl spills real water and leaves the obstruction", tank.clogged
			and tank.bowl.water >= tank.bowl.holds - .0001 and tank.spilt > .5 and wet > .4 and kitchen.pieces.has(towel))
	await t._go(t.left, pool + Vector3.UP * .43)
	var hand_at := towel.body.global_position
	await t._go(t.left, hand_at, 30)
	await t._grip(t.left, true)
	await t._go(t.left, pool + Vector3.UP * .43, 31)
	await t._frames(10)
	t.check("taking the obstruction back out unblocks the trap", towel.holder == t.left and not tank.clogged)
	await t._frames(hz * 2)
	t.check("the excess drains and the bowl sleeps", is_equal_approx(tank.bowl.water, tank.TRAP)
			and not tank.is_physics_processing())
	var spot: Vector3 = tank._rim.global_position
	spot.y = wc.get_meta("room").global_position.y + .04
	await t._go(t.left, spot + Vector3.UP * .57 + tank.global_basis.z * .14, 36)
	await t._go(t.left, spot + tank.global_basis.z * .14, 35)
	await t._go(t.left, spot, 35)
	await t._frames(hz * 2)
	var left: float = WaterDrain.summary(t.get_tree()).active_surface_litres - floor_start
	print("WC TEST wipe ", towel.soaked, " remaining ", left)
	t.check("the towel wicks the spill off the tiles", towel.soaked > .4 and left < .15)
	await t._grip(t.left, false)


# With the inlet closed, a jug makes a small rinse. Holding the float
# down after the tank fills sends excess water down the standpipe.
func _manual_fill(t: Node, wc: Node) -> float:
	var hz := Engine.physics_ticks_per_second
	var tank: Node = wc.plumbing
	tank.valve.turn_to(tank.valve.low)
	wc.flush()
	await t._frames(hz * 3)
	tank.cover.body.global_position += tank.global_basis.x * .65
	var jug := Water.new()
	jug.runoff = true
	tank.add_child(jug)
	jug.position = Vector3(.10, .56, 0)
	await t._frames(4)
	jug.flow = 1.0
	jug.advance(1.2 / Water.FULL)
	jug.flow = 0.0
	var measured := jug.poured
	jug.queue_free()
	t.check("a measured stream enters through the open top", absf(tank.water - 1.2) < .0001)
	wc.flush()
	await t._frames(hz * 3)
	t.check("a small rinse cannot start a full siphon", absf(tank.bowl.water - tank.LOW - 1.2) < .0001
			and tank.water < .0001 and tank.supplied == 0.0)
	tank.valve.turn_to(tank.valve.high)
	tank.valve.turned.emit(1)
	await t._frames(hz * 4)
	var bob: Holdable = tank.bob
	var high := bob.part.global_position
	await t._carry(t.right, high + Vector3.UP * .30)
	await t._go(t.right, high, 22)
	await t._grip(t.right, true)
	await t._go(t.right, high + Vector3.DOWN * .12)
	var was := WaterDrain.total_drained_litres
	await t._frames(hz)
	t.check("the standpipe carries the excess through the trap",
			bob.holder == t.right and is_equal_approx(tank.water, tank.PIPE)
			and WaterDrain.total_drained_litres - was > 1.0 and tank.spilt == 0.0)
	await t._grip(t.right, false)
	await t._go(t.right, high + Vector3.UP * .30)
	await t._frames(hz)
	t.check("releasing the float stops the running toilet", not tank.is_physics_processing()
			and is_equal_approx(tank.bowl.water, tank.TRAP))
	print("WC TEST jug ", measured, " standpipe ", WaterDrain.total_drained_litres - was, " L")
	return measured


func _accounted(t: Node) -> float:
	var d := WaterDrain.summary(t.get_tree())
	return d.active_surface_litres + d.active_vessel_litres + d.active_cloth_litres + d.loose_ice_litres \
			+ d.melting_litres + d.falling_litres + d.drained_litres + d.evaporated_litres + d.wiped_litres \
			- d.cistern_supply_litres
