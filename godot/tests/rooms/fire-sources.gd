# Not a room: every flame in the house is the same fire (lib/blaze.gd). Each is lit the way a player lights
# it, a page held in it catches, and water puts it out and is in the ledger. Left alone where it belongs,
# no appliance ever lights anything. And the grill's great cloud is a show: the coals under it burn as
# coals do, and heat nothing more. Run it alone with `--room fire-sources`.
extends "res://tests/rooms/fire.gd"

const TICK := 1.0 / 72.0


func run(tests: Node) -> void:
	t = tests
	blaze = Fire.blaze
	await _each_one()
	await _left_alone()
	await _toaster()
	await _oven()
	await _grill()
	await _jet()


# How each is lit.
func _sources() -> Array:
	var grill: Node = t._behaviour("barbecue", "back-yard")
	var hearth: Node = t._behaviour("fireplace", "living-room")
	var candle: Node = t._behaviour("candlestick", "dining-room")
	var lighter: Node = t._behaviour("grill_lighter", "living-room")
	var stove: Node = t._behaviour("stove", "kitchen")
	var furnace: Node = t._behaviour("furnace", "basement")
	return [
		["the grill", grill, func() -> void:
			grill.add_lighter_fluid(0.03)
			grill.ignite()],
		["the hearth", hearth, func() -> void:
			hearth.add_lighter_fluid(0.03)
			hearth.ignite()],
		["a candle", candle, func() -> void: candle.set_lit(true)],
		["a hand lighter", lighter, func() -> void: lighter.set_lit(true)],
		["a stove ring", stove, func() -> void: stove.set_burner(0, 1.0)],
		["the furnace", furnace, func() -> void:   # it always burns: open its door
			furnace.door.set_angle(deg_to_rad(80.0))
			furnace.door.opened.emit()],
	]


# The flames that burn now, of appliances or of what they lit. Not the furnace's, behind its door.
func _lit(of: Object = null) -> Array:
	return blaze.flames.filter(func(f: Object) -> bool: return not f.shut and (of == null and f.cell != null or of != null and f.feed == of))


func _each_one() -> void:
	for source: Array in _sources():
		var named: String = source[0]
		var it: Node = source[1]
		check("%s" % named, it != null)
		if it == null:
			continue
		var paper := _sheet()
		source[2].call()
		await t._frames(4)
		check("%s burns like any other fire" % named, not _lit(it).is_empty())
		if _lit(it).is_empty():
			continue
		# The page flat over the tip of its flame.
		var flame: Object = _lit(it)[0]
		paper.body.global_transform = Transform3D(Basis.IDENTITY, flame.where() + Vector3.UP * (flame.tall * flame.strength + 0.005 + paper.box.size.y * 0.5) - paper.box.get_center())
		PhysicsServer3D.body_set_state(paper.body.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, paper.body.global_transform)
		await t._frames(1)
		var took := _burn(12.0, _burns.bind(paper.body))
		check("a page over %s catches in %.1f s, in one place" % [named, took], _burns(paper.body) and took > 0.2 and _skin(paper.body).burning < 8)
		paper.body.global_position = Vector3(2.4, 1.3, 2.6)
		blaze.clear()
		await t._frames(1)
		WaterDrain.reset_ledger()
		var took_water := 0.0
		for i in 12:
			if _lit(it).is_empty():
				break
			took_water += Fire.wet(_lit(it)[0].spot + Vector3.UP * 0.03, Vector3.UP, 0.12, 0.012)
		check("%s goes out with %.1f ml of water" % [named, took_water * 1000.0], _lit(it).is_empty() and took_water > 0.0)
		var gone: Dictionary = WaterDrain.summary(t.get_tree())
		check("all of it went off as steam", absf(gone.evaporated_litres - took_water) < 1e-6)
		paper.tidy()
		t.app.house.tidy()
		await t._frames(2)


# All of them at full, for ten minutes of fire, and the oven and the toaster on.
func _left_alone() -> void:
	var sources := _sources()
	for source: Array in sources:
		if source[1] and source[0] != "a hand lighter" and source[0] != "the furnace":
			source[2].call()
	var stove: Node = sources[4][1]
	for i in 4:
		stove.set_burner(i, 1.0)
	for b: Node in t.app.house.behaviours:
		if b.get_script().resource_path.ends_with("candlestick.gd"):
			b.set_lit(true)
	await t._frames(2)
	var lit: int = blaze.flames.size()
	var toast: Node = t._behaviour("toaster (", "kitchen")
	var ms := Time.get_ticks_msec()
	for i in 60:
		_burn(10.0)
		if toast:
			toast._on_pressed(null)
			for k in 144:
				toast._process(TICK)
			toast._pop()
		stove.oven_heat = 1.0
		for k in 80:
			stove._bake(stove._oven_liner.global_position, 0.125)
	print("  ten minutes with %d flames: %d ms" % [lit, Time.get_ticks_msec() - ms])
	check("ten minutes later nothing else burns (%d flames)" % lit, _lit().is_empty() and blaze.flames.size() == lit)
	var worst := ""
	var hurt := PackedStringArray()
	var hot := 0.0
	for skin in blaze.all_skins():
		for cell in skin.cells.values():
			if cell.stuff.burns and (cell.fuel < 1.0 or cell.char > 0.02):
				hurt.append(skin.body.name)
			if cell.stuff.burns and cell.hot / cell.stuff.catches > hot:
				hot = cell.hot / cell.stuff.catches
				worst = "%s, %s" % [skin.body.get_meta("prop").name if skin.body.has_meta("prop") else skin.body.name, cell.stuff.name]
	check("and nothing that can burn is black or spent (%s)" % ", ".join(hurt), hurt.is_empty())
	var lid: Node = sources[0][1]._lid.body
	check("the grill's lid is as clean as before", _skin(lid) == null or _black(lid) < 0.02)
	check("the warmest thing that could burn is at %.0f %% of what lights it (%s)" % [hot * 100.0, worst], hot < 0.75)
	t.app.house.tidy()
	await t._frames(2)


# A page left lying over the slots. The timer runs in real time, so each go is ended by hand.
func _toaster() -> void:
	var toast: Node = t._behaviour("toaster (", "kitchen")
	if toast == null:
		return
	_anew()
	var paper := _sheet()
	paper.body.global_position = toast._case.global_transform * Vector3(0.0, 0.2, 0.0)
	await t._frames(2)
	var goes := 0
	while goes < 40 and not _burns(paper.body):
		goes += 1
		toast._on_pressed(null)
		for i in 72 * 3:
			if i == 144:
				toast._pop()
			toast._process(TICK)
			blaze._physics_process(TICK)
	check("a page left over the toaster catches, but not in the first go (%d)" % goes, _burns(paper.body) and goes > 1)
	paper.tidy()
	t.app.house.tidy()
	check("and Tidy leaves the toaster cold", toast.heat == 0.0 and not toast.is_processing())
	await t._frames(2)


# A page on the rack of the oven, three minutes at full.
func _oven() -> void:
	var stove: Node = t._behaviour("stove", "kitchen")
	if stove == null:
		return
	_anew()
	var paper := _sheet()
	paper.body.global_position = stove._oven_liner.global_position + Vector3.UP * stove.OVEN_HALF.y - paper.box.get_center()
	await t._frames(2)
	stove.oven_heat = 1.0
	var burnt := false
	for i in 180 * 8:
		stove._bake(stove._oven_liner.global_position, 0.125)
		_burn(0.125)
		burnt = burnt or not _lit().is_empty()
	check("a page left in a hot oven goes black (%.2f) and never burns" % (_black(paper.body) if _skin(paper.body) else 0.0),
			not burnt and _skin(paper.body) != null and _black(paper.body) > 0.2 and not paper.broken)
	paper.tidy()
	t.app.house.tidy()
	await t._frames(2)


# The flame jet from where one stands at the grill: the way to the coals is along its flame, not from its mouth.
func _jet() -> void:
	var grill: Node = t._behaviour("barbecue", "back-yard")
	var toy: Node = t._behaviour("scorchbug")
	if grill == null or toy == null:
		return
	grill.add_lighter_fluid(0.03)
	await t._frames(30)
	var hand: XRController3D = t.right
	var coals: Vector3 = grill.coals_world()
	var mouth := coals + Vector3(0.35, 0.85, 0.8)
	var along := (coals - mouth).normalized()
	var aim := Transform3D(Basis(along, along.cross(Vector3.DOWN.cross(along).normalized()), Vector3.DOWN.cross(along).normalized()).orthonormalized(), Vector3.ZERO)
	aim.origin = mouth - aim.basis * toy._mouth
	toy.carried.body.global_transform = aim * toy.prop.global_transform.affine_inverse() * toy.carried.body.global_transform
	hand.global_transform = aim
	t.squeezing[hand] = true
	t.app.grabber.take(hand, toy.carried)
	for i in 3:
		await t._frames(16)
		hand.global_transform = aim * toy.prop.global_transform.affine_inverse() * hand.global_transform
	await t._frames(16)
	t.triggering[hand] = true
	await t._frames(40)
	check("the flame jet lights soaked coals from %.1f m away" % toy.prop.to_global(toy._mouth).distance_to(coals), grill.lit)
	t.triggering[hand] = false
	await t._frames(4)
	t.squeezing[hand] = false
	await t._frames(6)
	t.app.house.tidy()
	await t._frames(4)
	# With the lid on, the same flame ends on the outside of it.
	grill.add_lighter_fluid(0.03)
	var lid: RigidBody3D = grill._lid.body
	var rim := Vector3(grill._coals_local.x, grill.RIM_HEIGHT, grill._coals_local.z)
	grill._lid._leave_seat()   # off its hook
	grill._lid.settle_on(grill.carried, grill.carried.body.global_transform * Transform3D(grill.LID_FLAT, rim - grill.LID_LIP), hand)
	await t._frames(2)
	blaze._look()
	mouth = coals + Vector3(0.1, 1.2, 0.3)
	var jet := Fire.Flame.new()
	jet.at = mouth
	jet.spot = mouth
	jet.wide = 0.1
	var hit: Dictionary = blaze._look_along(mouth, coals, blaze.NOBODY)
	jet.along = hit.position - mouth
	var shut: bool = hit.collider == lid and not grill.kindle(jet) and not grill.lit
	t.app.house.tidy()
	grill.add_lighter_fluid(0.03)
	await t._frames(2)
	blaze._look()
	jet.along = (coals - mouth) * 0.95
	check("the lid on the grill keeps the jet off soaked coals, and without it they light", shut and grill.kindle(jet) and grill.lit)
	t.app.house.tidy()
	await t._frames(4)


func _grill() -> void:
	var grill: Node = t._behaviour("barbecue", "back-yard")
	if grill == null:
		return
	# An ordinary cooking fire, and a page half a metre over it for a while.
	grill.add_lighter_fluid(0.03)
	grill.ignite()
	var plain: Object = _lit(grill)[0]
	var was := [plain.power, plain.tall, plain.wide, plain.fierce, plain.strength]
	check("a little fluid lights the coals, without a cloud", _lit(grill).size() == 1 and not grill._fireball_pool.visible)
	var paper := _sheet()
	paper.body.global_position = grill.coals_world() + Vector3(0.0, 0.7, 0.0)
	await t._frames(1)
	_anew()
	await t._frames(223)    # as long as the cloud lasts, below
	var warm: float = _hottest(paper.body) if _skin(paper.body) else 0.0
	grill._go_out()
	blaze.clear()
	# Soaked, the same bed goes up in the great cloud. The same page hangs in it.
	var blasts: int = grill.fireball_count
	grill.add_lighter_fluid(0.18)
	grill.ignite()
	check("soaked, it makes one cloud", grill.fireball_count == blasts + 1 and grill._fireball_pool.visible)
	var coals: Object = _lit(grill)[0]
	check("and under it burns the same one bed, no bigger than before", _lit(grill).size() == 1 and coals == plain
			and was == [coals.power, coals.tall, coals.wide, coals.fierce, coals.strength])
	paper.body.global_position = grill.coals_world() + Vector3(0.0, 0.7, 0.0)
	await t._frames(1)
	_anew()
	await t._frames(223)
	var hotter: float = _hottest(paper.body) if _skin(paper.body) else 0.0
	check("the cloud adds no heat to the page in it (%.0f K, %.0f K without)" % [hotter, warm], hotter <= warm * 1.1)
	await t._frames(40)
	check("the cloud has gone and the coals burn on, once", not grill._fireball_pool.visible and grill.lit and _lit(grill).size() == 1
			and grill.fireball_count == blasts + 1 and grill.fluid_litres < grill.FIREBALL_THRESHOLD)
	grill.tidy()
	# Water in the middle of the blast.
	grill.add_lighter_fluid(0.18)
	grill.ignite()
	await t._frames(40)
	WaterDrain.reset_ledger()
	var took := 0.0
	for i in 12:
		took += Fire.wet(grill.coals_world() + Vector3.UP * 0.05, Vector3.UP, 0.15, 0.02)
	check("in mid-blast %.0f ml put the coals out, and the cloud rolls on" % (took * 1000.0), not grill.lit and _lit(grill).is_empty() and grill._fireball_pool.visible)
	for i in 260:
		await t.get_tree().physics_frame
	check("they stay out after it, with no second blast", not grill.lit and _lit(grill).is_empty() and grill.fireball_count == blasts + 2 and grill.fluid_litres <= 0.0)
	var again := _flame(grill.coals_world() + Vector3(0.0, 0.03, 0.0))
	Fire.light(again)
	_burn(2.0)
	check("and with the fluid gone a lighter does not light them", not grill.lit)
	Fire.put_out(again)
	paper.tidy()
	t.app.house.tidy()
	await t._frames(2)
