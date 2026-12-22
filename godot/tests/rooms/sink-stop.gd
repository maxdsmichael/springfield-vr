# Drive the washbasins with both kinds of hand input. The taps discharge
# real litres. Keep the sink, towel and overflow figures separate.
extends RefCounted


func run(t: Node) -> void:
	var basins := {}
	for tap in t.app.house.behaviours:
		if not tap.has_method("steam_output") or tap.basins.size() != 1 or not tap.basins[0].round:
			continue
		basins[String(tap.get_meta("room").name)] = tap
	for room in ["half-bath", "bathroom", "parents-bathroom"]:
		var tap: Node = basins.get(room)
		t.check("the %s washbasin is installed" % room, tap != null)
		if not tap:
			continue
		var bowl: Vessel = tap.basins[0]
		if not Settings.pc_detail:
			t.check("the standard sink stays open with no extra controls",
					not tap.sink_stop and tap.draining() and bowl.drains == 1.0 and bowl.overflow_at == 0.0)
			continue
		t.check("the PC basin has its own stopper", tap.sink_stop != null)
		if tap.sink_stop:
			await _stop(t, tap, room)
	if Settings.pc_detail and basins.has("half-bath") and basins["half-bath"].sink_stop:
		var tap: Node = basins["half-bath"]
		await t._press(tap.sink_stop.button)
		# Leave it still and cold, then pour a cup through the overflow
		# with no running tap to keep waking the water.
		var bowl: Vessel = tap.basins[0]
		var start := _accounted(t)
		bowl.add(bowl.overflow_at)
		for i in 50:
			bowl._process(.05)
		t.check("the stopped pool can sleep", bowl._resting)
		bowl.add(.30)
		for i in 10:
			bowl._process(.05)
		t.check("excess runs out completely even with no tap or ripples",
				absf(bowl.water - bowl.overflow_at) < .0001 and bowl._resting
				and absf(_accounted(t) - start - bowl.overflow_at - .30) < .0001)
		tap.run(true)
		await t._frames(25)
		t.app.house.tidy()
		await t._frames(10)
		t.check("Tidy opens the waste, stops the tap and settles the cap",
				tap.draining() and tap.water.flow == 0 and tap.basins[0].water == 0.0
				and not tap.sink_stop.is_processing() and not tap.sink_stop.is_physics_processing())


func _stop(t: Node, tap: Node, room: String) -> void:
	var hz := Engine.physics_ticks_per_second
	var bowl: Vessel = tap.basins[0]
	var stop: Node3D = tap.sink_stop
	var cap: Node3D = stop.grip.part
	var high := cap.global_position
	var slot := bowl.get_node_or_null("Basin overflow") as MeshInstance3D
	t.check("the overflow opening is at the level where water drains", slot != null
			and absf(slot.position.y - .005 - bowl.deep * bowl.overflow_at / bowl.holds) < .001)
	t.check("the open waste starts level over its grate", tap.draining() and not stop.closed and bowl._strainer.visible
			and high.distance_to(bowl._strainer.global_position + Vector3.UP * stop.LIFT) < .001)
	await t._press(stop.button)
	await t._frames(hz / 4)
	t.check("a fingertip seats the cap and stops the eddy", stop.closed and not tap.draining() and bowl.drains == 0.0
			and not bowl._surface_mat.get_shader_parameter("sink") and high.y - cap.global_position.y > .01)
	var start := _accounted(t)
	var feed: float = tap.water.poured
	var floor_start: float = WaterDrain.summary(t.get_tree()).active_surface_litres
	tap.run(true)
	await t._frames(hz)
	tap.run(false)
	var held := bowl.water
	await t._frames(hz / 2)
	t.check("the closed sink holds all of a short running tap", held > .3 and is_equal_approx(held, bowl.water)
			and is_equal_approx(held, tap.water.poured - feed))
	# Bring it within a sip of the upper opening. The last half litre
	# comes from the tap, long enough for the overflow to run.
	var top_up := bowl.overflow_at - bowl.water - .08
	bowl.add(top_up)
	tap.run(true)
	await t._frames(hz)
	tap.run(false)
	await t._frames(12)
	var overflow: Dictionary = WaterDrain.ledger_by_drain.get(bowl._overflow_id, {})
	var drained := float(overflow.get("litres", 0.0))
	t.check("the water stops below the rim and the whole excess reaches the overflow",
			absf(bowl.water - bowl.overflow_at) < .0001 and bowl.water < bowl.holds
			and overflow.get("kind", &"") == &"sink_overflow" and drained > .2 and bowl._pour.flow == 0.0
			and is_equal_approx(WaterDrain.summary(t.get_tree()).active_surface_litres, floor_start))
	var error := _accounted(t) - start - top_up - float(tap.water.poured - feed)
	print("SINK TEST ", room, " held ", bowl.water, " overflow ", drained, " L error ", error)
	t.check("tap, held water and overflow balance (%.6f L)" % error, absf(error) < .0001)
	if room == "half-bath":
		await _wash(t, bowl, hz)
	var hand: XRController3D = t.left if room == "bathroom" else t.right
	await t._carry(hand, high + Vector3.UP * .23, 25)
	await t._go(hand, high + Vector3.UP * .018, 22)
	await t._grip(hand, true)
	await t._frames(hz / 4)
	t.check("one grip reopens the stopper even under water", stop.grip.holder == hand and tap.draining()
			and bowl.drains > 0.0 and cap.global_position.distance_to(high) < .001 and bowl._surface_mat.get_shader_parameter("sink"))
	await t._grip(hand, false)
	await t._go(hand, high + Vector3.UP * .32, 28)
	await t._frames(hz)
	t.check("letting go leaves the waste open and drains the pool",
			tap.draining() and bowl.water < bowl.overflow_at - .7
			and not stop.is_processing() and not stop.is_physics_processing())
	# Fast-forward just the drain so even a full vanity can be checked.
	for i in 300:
		if bowl.water > 0.0:
			bowl._process(.05)
	t.check("the last film is gone", bowl.water == 0.0 and not bowl._surface.visible)
	error = _accounted(t) - start - top_up - float(tap.water.poured - feed)
	t.check("water still balances after draining (%.6f L)" % error, absf(error) < .0001)
	bowl.tidy()
	tap.tidy()


func _wash(t: Node, bowl: Vessel, hz: int) -> void:
	var pool := bowl.surface()
	var outer := pool + Vector3(-.05, .25, 0)
	await t._carry(t.left, outer, 24)
	t.left.set_meta("wet_until_ms", 0)
	t.app.player.hand_singe[t.left] = .9
	t.app.player._hand_hold[t.left] = 4.0
	await t._go(t.left, pool + Vector3(-.035, .11, 0), 15)
	t.check("the hand stays dry above the surface", t.app.player.singe_level(t.left) > .8
			and t.left.get_meta("wet_until_ms") == 0)
	await t._go(t.left, pool + Vector3(-.035, -.04, 0), 25)
	await t._frames(hz)
	t.check("a hand washes in standing water with the taps off",
			t.app.player.singe_level(t.left) == 0.0 and t.left.get_meta("wet_until_ms") > Time.get_ticks_msec())
	await t._go(t.left, outer, 28)
	var towel: Cloth = t._holdable("moving hand towel", "half-bath")
	var hem := towel.soft.get_point_transform(towel._foot)
	await t._carry(t.right, hem + Vector3(-.4, .1, 0), 30)
	await t._go(t.right, hem + Vector3(-.02, .05, 0))
	await t._grip(t.right, true)
	await t._go(t.right, hem + Vector3(-.5, .3, 0), 40)
	t.check("the free hand takes the towel", towel.holder == t.right and towel.dampness() == 0)
	var before := bowl.water
	await t._carry(t.right, outer + Vector3.UP * .38, 40)
	await t._go(t.right, pool + Vector3(-.03, -.04, 0), 45)
	await t._frames(2 * hz)
	print("SINK TEST towel ", towel.linen.litres, " from pool ", before - bowl.water)
	t.check("the towel takes exactly its own fill from the sink", towel.linen.litres > .15
			and absf(before - bowl.water - towel.linen.litres) < .0001)
	await t._grip(t.right, false)
	towel.tidy()
	await t._go(t.right, outer, 20)


func _accounted(t: Node) -> float:
	var d := WaterDrain.summary(t.get_tree())
	return d.active_surface_litres + d.active_vessel_litres + d.active_cloth_litres + d.loose_ice_litres \
			+ d.melting_litres + d.falling_litres + d.drained_litres + d.evaporated_litres + d.wiped_litres
