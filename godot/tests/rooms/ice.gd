# Follow one measure from a real freezer through both hands and back to
# water. Use the kitchen and the actual grill, including contact timing.
extends RefCounted

var dishes := preload("res://tests/rooms/freezing.gd").new()
var pool: Node
var mug: Vessel
var shelf: Vector3


func run(t: Node) -> void:
	var weather: Node = t.app.weather
	pool = weather.loose_ice
	if not Settings.pc_detail:
		t.check("the standard house creates no loose ice bodies", pool == null)
		return
	mug = dishes._vessel(t, "blue mug")
	var pan := dishes._vessel(t, "saucepan")
	var fridge: Node = t._behaviour("fridge", "kitchen")
	var box: AABB = fridge._freezer_box
	shelf = box.get_center()
	shelf.y = box.position.y + .002
	var mode: String = weather.mode
	var season: String = weather.season
	weather.configure("clear", "summer")
	t.check("the ice pool starts idle", pool and _idle())
	if not pool or not mug or not pan:
		return
	var lift := mug.get_node_or_null("Lift ice") as Holdable
	t.check("the mug has an open top for lifting the ice", lift != null)
	if not lift:
		return
	var before := _accounted(t)
	var table := Vector3(6.14, 1.05, -1.6)
	await _freeze(t, .125)
	var block := mug.ice.block
	var size := block.scale
	var bottom := block.position.y
	t.check("a closed freezer keeps the ice out of reach", pool.shut(block.global_position))
	dishes._place(mug, table)
	await t._frames(3)
	var rim := mug.to_global(Vector3.UP * (mug.deep + .005))
	await t._go(t.left, rim)
	await t._grip(t.left, true)
	t.check("a grip at the opening takes the block first", lift.holder == t.left)
	await t._go(t.left, rim + Vector3.UP * .025, 5)
	t.check("the frozen top rises with the hand", block.position.y > bottom + .015)
	await t._grip(t.left, false)
	t.check("an unfinished pull settles back in the mug", is_equal_approx(block.position.y, bottom)
			and is_equal_approx(mug.water, .125) and _idle() and not lift.is_physics_processing())
	await t._go(t.left, rim, 6)
	await t._grip(t.left, true)
	await t._go(t.left, rim + Vector3.UP * (mug.deep + .06), 15)
	var piece: Node = pool.pieces[0]
	t.check("the hand now holds a loose block and the mug weighs empty",
			piece.grip.holder == t.left and mug.water == 0.0 and is_equal_approx(mug.body.mass, mug.empty_kg)
			and not block.visible and piece.visible and not lift.is_physics_processing())
	if not piece.grip.holder:
		await t._grip(t.left, false)
		t.app.house.tidy()
		return
	t.check("the block keeps the mug's height to width ratio and surface taper",
			piece.drawing.scale.normalized().is_equal_approx(size.normalized())
			and piece.drawing.get_instance_shader_parameter("widths") == block.get_instance_shader_parameter("widths"))
	await t._go(t.left, t.left.global_position + Vector3.LEFT * .23)
	await t._go(t.right, piece.global_position)
	await t._grip(t.right, true)
	await t._grip(t.left, false)
	t.check("the other hand can take it", piece.grip.holder == t.right)
	var remaining: float = piece.litres
	piece.advance(1.0)
	t.check("it gets lighter and smaller as water runs off", piece.litres < remaining
			and is_equal_approx(piece.mass, piece.litres) and piece.drawing.scale.y < size.y)
	t.check("melting ice dampens both the hand and the block",
			piece.grip.wet_at(piece.global_position) and int(t.right.get_meta("wet_until_ms", 0)) > Time.get_ticks_msec())
	t.check("the bead is in flight and counts only once", pool.drops.total() > .008
			and absf(_accounted(t) - before - .125) < .0001)
	await t._grip(t.right, false)
	t.check("the hand lets go and gravity takes over", not piece.grip.holder and not piece.freeze and piece.gravity_scale == 1.0)
	await t._go(t.right, Vector3(2, 1.5, -2))
	await t._go(t.left, Vector3(2, 1.5, -2))
	await t._frames(22)
	piece.advance(60.0)
	await t._frames(Engine.physics_ticks_per_second / 2)
	var spilled := _accounted(t) - before
	t.check("the full mugful reaches a surface once (%.5f L)" % spilled, _idle() and absf(spilled - .125) < .0001
			and WaterDrain.summary(t.get_tree()).active_surface_litres > .085)
	await _warm(t, pan, table)
	await _oven(t)
	await _outside(t, weather)
	await _breakage(t, table)
	await _coals(t)
	weather.configure(mode, season)


func _warm(t: Node, pan: Vessel, table: Vector3) -> void:
	await _freeze(t, .095)
	dishes._place(pan, table)
	pan.add(pan.holds * .65)
	pan.warm(.70, Time.get_ticks_msec())
	await t._frames(3)
	var p: Node = pool.available()
	var before := _accounted(t)
	p.fill(mug)
	p.global_position = pan.surface()
	var temp: float = pan.get_meta("water_temp")
	var water := pan.water
	p.advance(.50)
	t.check("the hot pan melts the block faster and is cooled by the drips",
			pan.water - water > .020 and float(pan.get_meta("water_temp")) < temp and p.litres > 0.0)
	p.advance(30.0)
	t.check("the hot pan catches every drop", _idle() and is_equal_approx(pan.water - water, .095)
			and absf(_accounted(t) - before) < .0001)
	pan.tidy()
	await _freeze(t, .16)
	pan.add(pan.holds * .8)
	p.fill(mug)
	p.global_position = pan.surface() + Vector3.DOWN * .035
	p.grip.knock_free()
	p.advance(.1)
	await t._frames(Engine.physics_ticks_per_second)
	var depth: float = pan.surface().y - p.global_position.y
	t.check("the block rises in the cool water with most of it submerged (%.4f m deep)" % depth,
			p._water == pan and depth > .001 and depth < p._half_height() + .005)
	p.advance(30.0)
	pan.tidy()
	pan.body.get_meta("holdable").tidy()


func _oven(t: Node) -> void:
	await _freeze(t, .086)
	var p: Node = pool.available()
	var before := _accounted(t)
	p.fill(mug)
	p.advance(10.0)
	t.check("a block put back in the freezer rests behind the shut door",
			is_equal_approx(p.litres, .086) and p.clock.is_stopped() and not p.grip.takeable(t.left))
	var door: Hinge = pool.fridge._freezer_hinge
	dishes._open(door, true)
	t.check("opening the compartment lets a hand take it and wakes the clock",
			not p.clock.is_stopped() and p.grip.takeable(t.left))
	var stove: Node = pool.stove
	p.global_position = stove._oven_liner.global_position + Vector3.UP * .14
	dishes._open(door, false)
	stove.oven_heat = .65
	p.advance(1.0)
	t.check("a warm oven leaves part of the block and a falling drop",
			p.litres > .02 and p.litres < .04 and absf(_accounted(t) - before) < .0001)
	p.advance(1.0)
	stove.tidy()
	await t._frames(Engine.physics_ticks_per_second)
	t.check("the oven releases only the original volume", _idle() and absf(_accounted(t) - before) < .0001)


func _outside(t: Node, weather: Node) -> void:
	await _freeze(t, .081)
	var before := _accounted(t)
	var p: Node = pool.available()
	weather.configure("clear", "winter")
	p.fill(mug)
	p.global_position = Vector3(5.62, 1.2, 9.9)
	p.advance(20.0)
	t.check("an outdoor block stays frozen and sleeps in winter", is_equal_approx(p.litres, .081) and p.clock.is_stopped())
	weather.configure("clear", "spring")
	t.check("a change of season wakes the ice", not p.clock.is_stopped())
	await t._frames(Engine.physics_ticks_per_second / 2)
	t.check("spring drips begin without another touch", p.litres < .081 and p.litres > .075)
	p.advance(60.0)
	await t._frames(Engine.physics_ticks_per_second)
	t.check("the loose block returns to the pool without losing any water", _idle() and absf(_accounted(t) - before) < .0001)


func _breakage(t: Node, table: Vector3) -> void:
	await _freeze(t, .072)
	dishes._place(mug, table)
	mug.add(.023)
	await t._frames(2)
	var before := _accounted(t)
	var cup: Carried = mug.body.get_meta("holdable")
	cup.shatter()
	await t._frames(4)
	t.check("a broken mug releases its ice separately from the liquid",
			cup.broken and mug.water == 0.0 and is_equal_approx(pool.total(), .072)
			and not pool.pieces[0].freeze and absf(_accounted(t) - before) < .0001)
	cup.tidy()
	pool.tidy()
	await t._frames(2)
	t.check("tidying a broken mug cannot duplicate the ice", _idle() and not cup.broken and mug.water == 0.0
			and absf(_accounted(t) - before) < .0001)


func _coals(t: Node) -> void:
	var grill: Node = t._behaviour("barbecue", "back-yard")
	grill.ignite()
	var flame: Vector3 = grill.flame_points()[0]
	for amount: float in [.012, .012, .120]:
		await _freeze(t, amount)
		var before := _accounted(t)
		var p: Node = pool.available()
		p.fill(mug)
		p.global_position = flame + Vector3.UP * .18
		p.grip.knock_free()
		p.linear_velocity = Vector3.DOWN * 3.0
		p._moving()
		await t._frames(4)
		var ledger := WaterDrain.summary(t.get_tree())
		t.check("a falling block reaches the flame once, including water still melting (%.5f L)" % ledger.melting_litres,
				p.litres == 0.0 and ledger.melting_litres > 0.0 and absf(_accounted(t) - before) < .0001)
		await t._frames(Engine.physics_ticks_per_second)
		t.check("melt, steam and runoff balance for %.3f L" % amount, _idle() and absf(_accounted(t) - before) < .0001)
		if amount < .02:
			t.check("a small block takes only part of the heat", grill.lit and grill._burn_heat < 1.0)
	t.check("the larger block puts out the weakened coals", not grill.lit)
	grill.ignite()
	await _freeze(t, .08)
	var held: Node = pool.available()
	held.fill(mug)
	held.global_position = t.right.global_position
	t.app.grabber.take(t.right, held.grip)
	held.advance(.25)
	pool.snow.melt_at_fire(flame + Vector3.UP * .12, flame, .04, .08)
	t.check("both the loose and melting pools contain water before reset", pool.total() > 0.0 and pool.snow.melting_litres() > 0.0)
	t.app.house.tidy()
	await t._frames(4)
	t.check("Tidy clears the blocks, their hands, active melts and clocks", _idle() and pool.snow.melting_litres() == 0.0
			and not pool.snow.is_physics_processing() and not mug.ice.block.visible and not t.app.grabber.holding.has(t.right))


func _freeze(t: Node, litres: float) -> void:
	dishes._place(mug, shelf)
	mug.add(litres)
	await t._frames(4)
	mug.ice.advance(90.0)
	t.check("a %.3f L portion freezes in the mug" % litres, is_equal_approx(mug.ice.litres, litres))


func _idle() -> bool:
	if pool.drops.is_physics_processing() or pool.drops.multimesh.visible_instance_count:
		return false
	for p in pool.pieces:
		if p.litres != 0.0 or p.visible or p.grip.enabled or p.grip.holder or p.is_physics_processing() \
				or p.process_mode != Node.PROCESS_MODE_DISABLED or not p.clock.is_stopped():
			return false
	return true


func _accounted(t: Node) -> float:
	var d := WaterDrain.summary(t.get_tree())
	return d.active_vessel_litres + d.loose_ice_litres + d.melting_litres + d.active_surface_litres \
			+ d.falling_litres + d.evaporated_litres + d.drained_litres + d.wiped_litres
