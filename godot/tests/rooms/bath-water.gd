# Real streams, two different wastes and the loose bath towels. All
# measurements use the litres actually supplied, including the tub gain.
extends RefCounted

const Dishes = preload("res://tests/rooms/freezing.gd")


func run(t: Node) -> void:
	var baths := {}
	for tap in t.app.house.behaviours:
		if tap.has_method("steam_output") and tap.diverter:
			baths[String(tap.get_meta("room").name)] = tap
	t.check("both bathrooms have a shower", baths.has("bathroom") and baths.has("parents-bathroom"))
	if baths.size() < 2:
		return
	var rag: Cloth = t._holdable("moving coral towel", "parents-bathroom")
	if not Settings.pc_detail:
		for tap in baths.values():
			t.check("standard bath keeps four jets and no thermal clock", tap._shower_jets.size() == 4
					and tap._thermal == null and tap._fan == null and tap._stopper == null)
		t.check("the standard towel has no drying clock", rag and not rag.linen)
		_distant_tap(t, baths["parents-bathroom"])
		return
	var hz := Engine.physics_ticks_per_second
	for tap in baths.values():
		await _mix_and_spray(t, tap, hz)
		await _overflow(t, tap, hz)
	await _wring(t, baths["parents-bathroom"], rag, hz)


func _distant_tap(t: Node, tap: Node) -> void:
	var tub: Vessel = tap.basins[0]
	var stream: Water = tap.water
	stream.fixed_tap(t.app.player, tub)
	tap.run(true)
	var poured := stream.poured
	var start := tub.water
	var dt := 1.0 / 72.0
	stream.advance(dt)
	var phase := Engine.get_physics_frames() % 4
	stream._slot = phase
	t.check("a distant tap still checks for new objects on its own tick", not stream._distant_sink())
	stream._slot = (phase + 1) % 4
	t.check("the far bath can reuse a direct landing between checks", stream._distant_sink())
	for tick in 3:
		stream._physics_process(dt)
	var litres := 4.0 * Water.FULL * dt
	t.check("the tub gets every litre before the next collision check",
			absf(stream.poured - poured - litres) < .00001 and absf(tub.water - start - litres * tub.gain) < .00001)
	var away: Vector3 = t.right.global_position
	t.right.global_position = stream.global_position
	t.check("an approaching hand restores the full check immediately", not stream._distant_sink())
	t.right.global_position = away
	tap.run(false)
	t.check("shutting the tap clears the landing", not stream._direct)


func _turn(tap: Node, hot: float, cold: float) -> void:
	for knob: Knob in tap.handles:
		knob.turn_to(knob.high * (hot if knob == tap._hot else cold))
	tap._set_flow()


func _mix_and_spray(t: Node, tap: Node, hz: int) -> void:
	var tub: Vessel = tap.basins[0]
	var before := _accounted(t)
	var source: float = tap.water.poured
	_turn(tap, 0.0, 1.0)
	await t._frames(hz / 2)
	t.check("the blue handle runs cold without steam", tub.water > 0.0 and tap.water.temperature == 0.0 and tap.steam_output() == 0.0)
	_turn(tap, 1.0, 0.0)
	await t._frames(hz / 5)
	t.check("the hot pipe starts cold", tap.water.temperature < .01)
	await t._frames(hz * 3)
	t.check("hot water heats a cool bath without boiling it", tap.water.temperature == Water.HOT_TAP and tap.steam_output() > .6
			and tub.get_meta("water_temp", 0.0) > .08 and tub.get_meta("water_temp") < Water.HOT_TAP)
	_turn(tap, 1.0, 1.0)
	t.check("equal handles give half heat at full pressure", is_equal_approx(tap.water.temperature, .5 * Water.HOT_TAP) and tap.water.flow == 1.0)
	tap.run(false)
	_turn(tap, 1.0, 0.0)
	t.check("a quick restart keeps the hot line", tap.water.temperature > .21)
	tap.diverter.set_offset(tap.diverter.high)
	tap._sync_shower(false)
	var on_floor: float = WaterDrain.summary(t.get_tree()).active_surface_litres
	await t._frames(tap._fan.JETS * 2)
	t.check("the whole spray stays inside the closed curtain, clear of the hand stop",
			tap._fan.curtain and WaterDrain.summary(t.get_tree()).active_surface_litres <= on_floor + .00001)
	var dishes := Dishes.new()
	var mug := dishes._vessel(t, "blue mug")
	var original := mug.body.global_transform
	var axis: Vector2 = tap._fan._axis
	var mid: Vector3 = tap._fan.global_position + Vector3(axis.x, -1, axis.y) * .71
	dishes._place(mug, mid)
	var lower := tub.water
	await t._frames(tap._fan.JETS * 2)
	t.check("the head replaces the spout with a single batch of jets", tap.water.spray == tap._fan
			and not tap.water._column.visible and tap._shower_spray.visible and tap._mist.visible and tap._fan.multimesh.instance_count == 23)
	print("BATH TEST ", tap.get_meta("room").name, " mug ", mug.water, " heat ", mug.get_meta("water_temp", 0.0),
			" tub gain ", (tub.water - lower) / tub.gain, " steam ", tap.steam_output())
	t.check("a mug intercepts part of the hot shower and the tub takes the rest",
			mug.water > .001 and mug.get_meta("water_temp", 0.0) > .18 and tub.water > lower and tap.steam_output() > .9)
	tap.run(false)
	t.check("pressure drops and a warm bath still gives off a little steam", not tap.showering() and not tap._shower_spray.visible
			and not tap.water.spray and tap.steam_output() > .02 and tap.steam_output() < .5)
	mug.tidy()
	mug.body.global_transform = original
	var error: float = _accounted(t) - before - (tap.water.poured - source)
	t.check("the tub, cup, steam and drain balance to a tenth of a ml (%.6f L)" % error, absf(error) < .0001)
	tub.tidy()
	tap.tidy()
	t.check("reset stops the thermal clock and mist", tap._thermal.is_stopped() and not tap._mist.visible and tap.steam_output() == 0.0)


func _overflow(t: Node, tap: Node, hz: int) -> void:
	var tub: Vessel = tap.basins[0]
	tub.water = tub.holds * .89
	var start := _accounted(t)
	await t._frames(hz)
	var excess: Dictionary = WaterDrain.ledger_by_drain.get(tub._overflow_id, {})
	t.check("only the excess escapes through the upper opening", absf(tub.water / tub.holds - .85) < .003
			and excess.get("kind", "") == &"bath_overflow" and excess.litres > 0 and tub._pour.flow == 0)
	if tap.drain:
		tap.drain.turn_to(tap.drain.high)
		tap._set_drain(false)
	else:
		t.check("the smaller tub's plug has a grip", tap._stopper != null)
		if not tap._stopper:
			return
		await t._carry(t.left, tap._grate.global_position + Vector3.UP * .24)
		await t._go(t.left, tap._grate.global_position + Vector3.UP * .016)
		await t._grip(t.left, true)
		t.check("the actual hand opens the stopper", tap._stopper.holder == t.left and tap._grate.visible)
		await t._grip(t.left, false)
	await t._frames(hz)
	t.check("the open drain drops the level below the overflow", tap.draining() and tub.water < tub.holds * .81)
	if tap._stopper:
		await t._grip(t.left, true)
		await t._grip(t.left, false)
		t.check("a second click seats the plug", not tap.draining() and not tap._grate.visible)
		await t._go(t.left, t.left.global_position + Vector3.UP * .60)
	tub.tidy()
	tap.tidy()
	var error := _accounted(t) - start
	t.check("drain, overflow and clean-up balance (%.6f L)" % error, absf(error) < .0001 and not tap.draining())


func _wring(t: Node, tap: Node, rag: Cloth, hz: int) -> void:
	var tub: Vessel = tap.basins[0]
	tub.water = .61 * tub.holds
	var before := _accounted(t)
	var mass := rag.soft.total_mass
	var hem := rag.soft.get_point_transform(rag._foot)
	await t._carry(t.right, hem + Vector3.RIGHT * .35)
	await t._go(t.right, hem + Vector3(.02, .05, 0))
	await t._grip(t.right, true)
	await t._go(t.right, hem + Vector3(.45, .2, 0), 35)
	t.check("the hand takes the dry towel", rag.holder == t.right and rag.dampness() == 0.0 and Water.held_towels.has(rag.linen))
	var target := tub.surface()
	await t._carry(t.right, target + Vector3.UP * .7, 60)
	await t._go(t.right, target - Vector3.UP * .05, 34)
	await t._frames(hz * 2)
	var stored: float = WaterDrain.summary(t.get_tree()).active_cloth_litres
	print("BATH TEST dipped ", stored, " mass ", rag.soft.total_mass, " low ", rag.linen.low_point(), " tub ", tub.surface())
	t.check("a dipped towel holds its own measure and gets heavier", stored > .18 and stored <= .2 and rag.soft.total_mass > mass + .17
			and is_equal_approx(rag.dampness(), 1.0))
	await t._go(t.right, target + Vector3.UP * 1.18, 65)
	await t._frames(hz)
	print("BATH TEST lifted ", rag.linen.litres, " low ", rag.linen.low_point(), " surface ", tub.surface())
	t.check("the raised hem drips slowly", rag.linen.litres < stored and rag.linen.litres > .15)
	var drained := WaterDrain.total_drained_litres
	var low := tub.water / tub.gain
	t.triggering[t.right] = true
	await t._frames(hz * 2)
	t.triggering[t.right] = false
	var returned := (tub.water / tub.gain - low) + WaterDrain.total_drained_litres - drained
	var error := _accounted(t) - before
	print("BATH TEST returned ", returned, " residual ", rag.linen.litres, " water error ", error)
	t.check("wringing returns the water to the tub and restores the dry mass",
			rag.dampness() == 0.0 and returned > .15 and is_equal_approx(rag.soft.total_mass, mass))
	t.check("wetting, gravity drips and wringing conserve litres (%.6f L)" % error, absf(error) < .0001)
	await _catch_spray(t, tap, rag, hz)
	await _mop_floor(t, tap, rag, hz)
	await t._grip(t.right, false)
	rag.tidy()
	tub.tidy()
	tap.tidy()
	t.check("tidying hangs a dry sleeping towel and clears the hand cache", rag.linen.is_stopped() and not rag.loose and Water.held_towels.is_empty())


func _catch_spray(t: Node, tap: Node, rag: Cloth, hz: int) -> void:
	var tub: Vessel = tap.basins[0]
	# Hold the cloth across the fan, keeping the hand outside the jets
	# and the hanging tip clear of the bath water.
	var axis: Vector2 = tap._fan._axis
	var at: Vector3 = tap._fan.global_position + Vector3(axis.x, -.11, axis.y)
	await t._go(t.right, at, 28)
	await t._frames(hz / 2)
	var before := _accounted(t)
	var supplied: float = tap.water.poured
	var level := tub.water
	_turn(tap, 0.0, 1.0)
	tap.diverter.set_offset(tap.diverter.high)
	tap._sync_shower(false)
	await t._frames(tap._fan.JETS * 4)
	tap.run(false)
	print("BATH TEST spray caught ", rag.linen.litres, " tip ", rag.linen.low_point(), " surface ", tub.surface())
	t.check("the shower wets a towel hanging above the bath and still fills the tub",
			rag.linen.low_point().y > tub.surface().y and rag.linen.litres > .005 and tub.water > level)
	t.triggering[t.right] = true
	await t._frames(2 * hz)
	t.triggering[t.right] = false
	var error: float = _accounted(t) - before - (tap.water.poured - supplied)
	t.check("the spray and its wrung-out drops balance (%.6f L)" % error, absf(error) < .0001 and rag.linen.litres == 0)


func _mop_floor(t: Node, tap: Node, rag: Cloth, hz: int) -> void:
	var tub: Vessel = tap.basins[0]
	var mat := tub.global_position + Vector3(.16, -.10, .85)
	# The loose end can trail the hand by 85 cm. Take it clear of the
	# raised bath mat before placing the second spill under the hem.
	var tile := mat + Vector3.BACK * 1.45
	await t._carry(t.right, mat + Vector3.UP * 1.3, 50)
	await t._go(t.right, mat + Vector3.UP * .23, 50)
	await t._frames(hz / 2)
	var hem: Vector3 = rag.linen.low_point()
	var hit: Dictionary = rag.linen._beads.below(hem + Vector3.UP * .09)
	var wiped := WaterDrain.total_wiped_litres
	var before := _accounted(t)
	var pool := Water.place_puddle(t, hit.position, .06, Water.COLOUR, hit.collider)
	await t._frames(hz)
	t.check("a small pool on the bath mat transfers into the cloth", rag.linen.litres > .05
			and (not is_instance_valid(pool) or pool.water < .01))
	await t._go(t.right, tile + Vector3.UP * .23, 84)
	await t._frames(hz / 2)
	hem = rag.linen.low_point()
	hit = rag.linen._beads.below(hem + Vector3.UP * .09)
	var sheet := Water.place_puddle(t, hit.position, .32, Water.COLOUR, hit.collider)
	await t._frames(hz * 2)
	var error := _accounted(t) - before - .38
	print("BATH TEST floor ", hit.position, " wet cloth ", rag.linen.litres, " left ", sheet.water if is_instance_valid(sheet) else 0, " error ", error)
	t.check("the towel absorbs a tile spill until full, leaving the excess", sheet is Water.WaterSheet and sheet.water > .13
			and rag.linen.litres > .18 and rag.linen.litres <= .2)
	t.check("on the floor the same water never counts as both stored and wiped (%.6f L)" % error,
			is_equal_approx(WaterDrain.total_wiped_litres, wiped) and absf(error) < .0001)


func _accounted(t: Node) -> float:
	var d := WaterDrain.summary(t.get_tree())
	return d.active_surface_litres + d.active_vessel_litres + d.active_cloth_litres + d.loose_ice_litres \
			+ d.melting_litres + d.falling_litres + d.drained_litres + d.evaporated_litres + d.wiped_litres
