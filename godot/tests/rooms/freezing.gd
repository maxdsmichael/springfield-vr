# Use real dishes, the hinged freezer and the stove. Let one small portion
# freeze on its own clock, then step the longer waits without a long test.
extends RefCounted


func run(t: Node) -> void:
	var home: House = t.app.house
	var fridge: Node = t._behaviour("fridge", "kitchen")
	var tap: Node = t._behaviour("tap", "kitchen")
	var mug := _vessel(t, "blue mug")
	var bowl := _vessel(t, "cereal bowl 1")
	var pan := _vessel(t, "saucepan")
	t.check("the freezer and the three loose vessels exist", fridge and mug and bowl and pan)
	if not fridge or not mug or not bowl or not pan:
		return
	t.check("the sink basins keep their own drains", tap and tap.basins[0].ice == null)
	if not Settings.pc_detail:
		t.check("the standard house adds no freezer clocks or ice meshes", Water.vessels.all(func(v: Vessel): return v.ice == null))
		return
	t.check("empty containers and stocked drinks need no running clocks",
			mug.ice and bowl.ice and pan.ice and Water.vessels.all(func(v: Vessel): return not v.ice or v.ice.is_stopped()))
	if not mug.ice or not bowl.ice or not pan.ice:
		return
	var weather: Node = t.app.weather
	var mode: String = weather.mode
	var season: String = weather.season
	weather.configure("clear", "summer")
	var freezer: Hinge = fridge._freezer_hinge
	var upper: AABB = fridge._freezer_box
	var shelf := upper.get_center()
	shelf.y = upper.position.y + 0.002
	var lower: AABB = fridge._cooler_box
	var below := lower.get_center()
	below.y = lower.position.y + 0.002
	var outside := Vector3(5.62, 1.2, 9.9)
	var kitchen := shelf + Vector3.LEFT * 0.95
	var initial := _stored(t)
	var dry_mass: float = mug.body.mass
	_place(mug, below)
	mug.add(0.028)
	await t._frames(4)
	mug.ice.advance(40.0)
	t.check("the fridge below keeps water liquid", mug.ice.litres == 0.0 and mug.ice.is_stopped())
	_open(freezer, true)
	await _stow(t, mug, shelf, upper)
	mug.ice.advance(40.0)
	t.check("the open freezer cannot freeze it", mug.ice.litres == 0.0 and mug.ice.is_stopped())
	_open(freezer, false)
	t.check("closing the freezer wakes the water, without freezing it instantly",
			not mug.ice.is_stopped() and mug.ice.litres == 0.0)
	await t._frames(Engine.physics_ticks_per_second * 5)
	t.check("the closed freezer solidifies a small measure, then sleeps (%.3f L)" % mug.ice.litres,
			is_equal_approx(mug.ice.litres, 0.028) and mug.ice.is_stopped() and mug.ice.block.visible and not mug._surface.visible)
	t.check("the frozen water still weighs as much as the liquid", is_equal_approx(mug.body.mass, dry_mass + 0.028))
	var ledger := WaterDrain.summary(t.get_tree())
	t.check("ice counts just once in the ledger", is_equal_approx(ledger.frozen_vessel_litres, 0.028)
			and is_equal_approx(ledger.active_vessel_litres - initial, 0.028))
	mug.take(0.02, &"drunk")
	t.check("solid ice cannot be drunk", is_equal_approx(mug.water, 0.028))
	mug.add(0.020, Water.AMBER)
	t.check("the frozen portion stays separate from a drink poured over it", mug.liquid.is_equal_approx(Water.AMBER))
	var drained := WaterDrain.total_drained_litres
	mug.take(0.060, &"drunk")
	var drink: Dictionary = WaterDrain.ledger_by_drain.get(mug._drain_endpoint_id(), {})
	t.check("only the drink can leave, exposing clear ice", is_equal_approx(mug.water, 0.028)
			and mug.liquid.is_equal_approx(Water.COLOUR) and is_equal_approx(WaterDrain.total_drained_litres - drained, 0.020)
			and not drink.is_empty() and drink.colour.is_equal_approx(Water.AMBER))
	mug.add(0.12)
	mug.ice.advance(2.0)
	var solid := mug.ice.litres
	t.check("a refill against cold ice freezes gradually", solid > 0.028 and solid < mug.water and mug.free_water() > 0.0)
	home.set_mains(false)
	mug.ice.advance(9.0)
	t.check("a brief outage pauses freezing and preserves the cold", is_equal_approx(mug.ice.litres, solid))
	mug.ice.advance(20.0)
	t.check("a longer outage thaws some ice inside the shut door", mug.ice.litres > 0.0 and mug.ice.litres < solid)
	home.set_mains(true)
	mug.ice.advance(60.0)
	t.check("power restores freezing without recreating any water", mug.free_water() == 0.0 and is_equal_approx(mug.water, 0.148))
	_open(freezer, true)
	_place(mug, kitchen, Basis(Vector3.RIGHT, PI))
	await t._frames(25)
	t.check("an inverted frozen mug keeps its moulded contents and has no stream",
			is_equal_approx(mug.water, 0.148) and mug._pour.flow == 0.0 and mug.ice.block.global_basis.y.y < 0.0)
	# A little added water can run past the frozen part. Watch all the way
	# through the stream to the floor, including water already in transit.
	var before := _accounted(t)
	mug.add(0.06)
	await t._frames(65)
	t.check("only the liquid runs off the solid (%.4f L remains)" % mug.water,
			is_equal_approx(mug.water, 0.148) and mug.free_water() < 0.00001 and is_zero_approx(mug.falling()))
	t.check("the tipped refill is accounted for", absf(_accounted(t) - before - 0.06) < 0.0001)
	_place(mug, kitchen)
	await t._frames(3)
	mug.ice.advance(7.0)
	t.check("in the kitchen part of the ice becomes pourable again", mug.free_water() > 0.0 and mug.ice.litres > 0.0)
	mug.ice.advance(60.0)
	await t._frames(3)
	t.check("after thawing the liquid surface returns and the clock stops",
			mug.ice.litres == 0.0 and mug.ice.is_stopped() and not mug.ice.block.visible and mug._surface.visible
			and is_equal_approx(mug.water, 0.148))
	_open(freezer, false)
	await _seasons(t, mug, bowl, kitchen, outside)
	await _heat(t, pan, shelf)
	weather.configure(mode, season)
	home.tidy()
	await t._frames(4)
	t.check("emptying the mug restores its original mass", is_equal_approx(mug.body.mass, dry_mass))
	t.check("tidy leaves no frozen water, running timers or stale shapes", WaterDrain.summary(t.get_tree()).frozen_vessel_litres == 0.0
			and Water.vessels.all(func(v: Vessel): return not v.ice or (v.ice.is_stopped() and not v.ice.block.visible)))


func _stow(t: Node, mug: Vessel, shelf: Vector3, box: AABB) -> void:
	var start := Vector3(box.position.x - 0.27, shelf.y + 0.04, shelf.z)
	_place(mug, start)
	await t._frames(3)
	var grip := Vector3.UP * mug.deep * 0.55
	await t._go(t.left, start + grip)
	await t._grip(t.left, true)
	var carried: Carried = mug.get_parent().get_meta("carried")
	t.check("the Grabber takes the filled mug", carried.holder == t.left)
	var target := Vector3(box.position.x + 0.16, shelf.y, shelf.z)
	await t._go(t.left, target + grip + Vector3.UP * 0.04, 40)
	await t._go(t.left, target + grip, 12)
	await t._frames(6)
	await t._grip(t.left, false)
	await t._go(t.left, start + grip, 22)
	await t._frames(15)
	t.check("the player can set the mug down on the real freezer floor (%s)" % mug.global_position,
			carried.holder == null and not carried.broken and mug.global_position.distance_to(target) < 0.05)


func _seasons(t: Node, mug: Vessel, bowl: Vessel, indoor: Vector3, lawn: Vector3) -> void:
	var weather: Node = t.app.weather
	_place(bowl, lawn)
	bowl.add(bowl.holds * 0.70)
	await t._frames(5)
	bowl.ice.advance(60.0)
	t.check("a bowl outside in summer stays liquid", bowl.ice.litres == 0.0 and bowl.ice.is_stopped())
	weather.configure("clear", "winter")
	t.check("winter wakes a resting bowl even with no snow falling", not bowl.ice.is_stopped())
	bowl.ice.advance(6.0)
	weather.configure("snow", "winter")
	var cold := bowl.ice.litres
	bowl.ice.advance(6.0)
	mug.ice.advance(60.0)
	t.check("falling snow speeds the freeze outside while the kitchen stays warm",
			cold > 0.0 and bowl.ice.litres > cold * 2.0 and mug.ice.litres == 0.0)
	bowl.ice.advance(120.0)
	var height := bowl.ice.block.position.y + bowl.ice.block.scale.y * 0.5
	var width := bowl.ice.block.scale.x
	if not bowl.well.is_empty():
		t.check("a small pour clears the ceramic foot and the flared bowl fills to its inner wall",
				bowl.section(0.01).y > 0.009 and width > 0.061 and width < 0.070 and height > bowl.deep * 0.70)
	t.check("ice takes the bowl's taper and partial fill height",
			is_equal_approx(height, bowl.section(0.70).y) and is_equal_approx(width, bowl.section(0.70).x)
			and width > mug.mouth.x and bowl.ice.block.mesh == mug.ice.block.mesh)
	_place(bowl, indoor + Vector3.BACK * 0.23)
	await t._frames(3)
	t.check("bringing a sleeping frozen bowl inside wakes it", not bowl.ice.is_stopped())
	bowl.ice.advance(140.0)
	t.check("the frozen bowl melts back to the same measure indoors", is_equal_approx(bowl.free_water(), 0.70 * bowl.holds))
	_place(bowl, lawn)
	await t._frames(2)
	bowl.ice.advance(120.0)
	var wiped := WaterDrain.total_wiped_litres
	bowl.tidy()
	t.check("clearing a frozen bowl accounts for its full volume exactly once",
			is_equal_approx(WaterDrain.total_wiped_litres - wiped, 0.70 * bowl.holds) and not bowl.ice.block.visible and bowl.ice.is_stopped())
	bowl.add(0.08, Water.AMBER)
	bowl.ice.advance(90.0)
	t.check("the plain-water rule leaves a coloured drink liquid", bowl.ice.litres == 0.0 and is_equal_approx(bowl.free_water(), 0.08))
	weather.configure("clear", "summer")


func _heat(t: Node, pan: Vessel, shelf: Vector3) -> void:
	var stove: Node = t._behaviour("stove", "kitchen")
	_place(pan, shelf)
	pan.add(pan.holds * 0.55)
	pan.warm(0.24, Time.get_ticks_msec())
	await t._frames(3)
	pan.ice.advance(30.0)
	t.check("a hot pan has to cool down first", pan.ice.litres == 0.0)
	pan.set_meta("heated_ms", Time.get_ticks_msec() - 1000)
	pan._process(6.0)
	t.check("a cooling pan on the cold shelf keeps its clock running", not pan.ice.is_stopped() and float(pan.get_meta("water_temp")) == 0.0)
	pan.ice.advance(240.0)
	var total := pan.water
	t.check("the pan eventually freezes", is_equal_approx(total, pan.ice.litres))
	_place(pan, stove.burner_roots[0].global_position + Vector3.UP * 0.025)
	await t._frames(4)
	stove.set_burner(0, 1.0)
	await t._frames(Engine.physics_ticks_per_second / 3)
	t.check("the burner melts the pan of ice before warming the water",
			pan.ice.litres > 0.0 and pan.ice.litres < total and float(pan.get_meta("water_temp")) < 0.001)
	await t._frames(Engine.physics_ticks_per_second * 2)
	t.check("the same measure reaches a simmer after the ice has gone",
			is_equal_approx(pan.free_water(), total) and float(pan.get_meta("water_temp")) > 0.40 and not pan.ice.block.visible)
	stove.tidy()


func _open(hinge: Hinge, opened: bool) -> void:
	hinge.set_angle(deg_to_rad(95.0) if opened else 0.0)
	if opened:
		hinge.opened.emit()
	else:
		hinge.shut.emit()


func _place(cup: Vessel, at: Vector3, turn := Basis.IDENTITY) -> void:
	var body := cup.body as RigidBody3D
	var local := body.global_transform.affine_inverse() * cup.global_transform
	body.freeze = true
	body.global_transform = Transform3D(turn, at) * local.affine_inverse()


func _vessel(t: Node, prop: String) -> Vessel:
	var item: Carried = t._holdable("Loose " + prop, "kitchen")
	return item.looks.find_children("*", "Vessel", false, false)[0] if item else null


func _stored(t: Node) -> float:
	return WaterDrain.summary(t.get_tree()).active_vessel_litres


func _accounted(t: Node) -> float:
	var d := WaterDrain.summary(t.get_tree())
	return d.active_vessel_litres + d.active_surface_litres + d.falling_litres + d.evaporated_litres + d.drained_litres + d.wiped_litres
