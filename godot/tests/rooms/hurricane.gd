# Follow one storm across the whole house, including the brief calm
# when the wind turns. Use the real menu, sash, roof map and water ledger.
extends RefCounted


func run(t: Node) -> void:
	var app: Node = t.app
	var weather: Node = app.weather
	var saved: Dictionary = app.settings.chosen.duplicate()
	app.settings.chosen.season = 1
	app.settings.reset("weather")
	app._apply_settings()
	app.panel.changed.emit("weather", -1)
	if not Settings.pc_detail:
		t.check("standalone still wraps from clear to storm in summer", weather.mode == "storm")
		weather.configure("hurricane", "summer")
		t.check("standalone has no hurricane simulation", weather.mode == "clear" and not weather.hurricane
				and not weather.runoff.windows and not weather.yard_gusts)
	else:
		app.settings.save()
		t.check("Hurricane works in the menu and survives a reload", weather.mode == "hurricane"
				and Settings.new().value("weather") == "hurricane" and weather.cover.driving)
		await _crossing(t, weather)
	app.settings.chosen = saved
	app.settings.save()
	app._apply_settings()


func _at(weather: Node, seconds: float) -> void:
	weather.hurricane.time = seconds
	weather._refresh = 0.0
	weather._next_flash = 99.0
	weather._process(.001)


func _balance(t: Node) -> float:
	var s := WaterDrain.summary(t.get_tree())
	return s.active_surface_litres + s.active_vessel_litres + s.active_cloth_litres + s.loose_ice_litres \
			+ s.melting_litres + s.falling_litres + s.drained_litres + s.evaporated_litres + s.wiped_litres \
			- s.roof_rain_litres - s.caught_rain_litres - s.steam_rain_litres - s.window_rain_litres - s.cistern_supply_litres


func _crossing(t: Node, w: Node) -> void:
	var house: House = t.app.house
	var camera := Camera3D.new()
	t.add_child(camera)
	camera.make_current()
	camera.global_position = Vector3(6.4, 1.45, -3.9)
	w.set_process(false)
	var start := _balance(t)
	_at(w, 22.0)
	var wind: Vector2 = w.wind
	var taps: float = w.sound.levels.rain_storm
	var drops: int = w.fall.drops.multimesh.visible_instance_count
	t.check("both yards bend their tree crowns in the same wind", house.crown_materials.size() == 2
			and house.crown_materials[0].get_shader_parameter("wind") == wind
			and house.crown_materials[1].get_shader_parameter("wind") == wind)
	t.check("the first wall carries wind and hard rain", wind.length() > 9.0 and wind.length() <= 14.0
			and w._rate() > 50.0 and w.runoff._rate == w._rate() and house.overcast == 1.0 and drops > 6000)
	w.configure("hurricane", "autumn")
	t.check("turning leaves keeps the current band", w.leaves.visible and w.hurricane.time > 21.0)
	_at(w, 58.0)
	t.check("the eye quiets the rain on screen and in the yard and brings the light up",
			w.wind.length() < .5 and w._rate() < 2.0 and house.overcast < .5
			and w.sound.levels.rain_storm < taps * .3 and w.fall.drops.multimesh.visible_instance_count < drops / 5)
	_at(w, 80.0)
	t.check("rain returns from the other yard", w.wind.normalized().dot(wind.normalized()) < -.8
			and w._rate() > 50.0 and house.overcast == 1.0)
	_at(w, 119.99)
	var last: Vector2 = w.wind
	w._process(.02)
	t.check("the next pass starts without a jump", last.distance_to(w.wind) < .2 and w.hurricane.time < .02)
	w.configure("hurricane", "summer")
	await _window(t, w)
	await _casement(t, w, camera)
	w.configure("clear", "winter")
	t.check("the trees straighten in the calm", house.crown_materials.all(
			func(m: ShaderMaterial) -> bool: return m.get_shader_parameter("wind") == Vector2.ZERO))
	t.check("the rain, gusts, drives and weather ticks stop on clear", not w.fall.visible and not w.cover.driving
			and not w.is_processing() and not w.yard_gusts.is_physics_processing()
			and w.wind == Vector2.ZERO and w._rate() == 0.0 and w.runoff.windows.multimesh.visible_instance_count == 0
			and w.leaves.art._season == "winter" and not w.leaves.visible and house.overcast == 0.0)
	await t._frames(315)
	var difference := _balance(t) - start
	print("HURRICANE %d drops, %.2f m/s, %.2f mL indoors, %.4f mL unaccounted" % [
			drops, wind.length(), WaterDrain.window_rain_litres * 1000.0, difference * 1000.0])
	t.check("gutters empty and window rain is conserved", not w.runoff.is_physics_processing()
			and WaterDrain.roof_transit_litres == 0 and absf(difference) < .001)
	w.configure("snow", "winter")
	await t._frames(20)
	w.configure("clear", "spring")
	t.check("a change from snow to spring clears the frost and brings lighter foliage",
			w.fall.frost == 0.0 and w.fall.level == 0 and w.leaves.art._season == "spring")
	w.configure("clear", "summer")
	t.check("summer restores the original canopy", w.leaves.art._season == "summer")
	camera.queue_free()


func _window(t: Node, w: Node) -> void:
	var sash: Holdable
	for s in t.app.house.sashes:
		if s.room == "kitchen":
			sash = s
			break
	t.check("the sink has a sash", sash != null)
	if not sash:
		return
	var point := Vector3(6, 1.4, -7.3)
	w.wind = Vector2(0, -12)
	w.cover.follow(w.wind, 8.0)
	w.runoff.set_rain(80.0)
	var before := WaterDrain.window_rain_litres
	t.app.player.spawn(Vector3(6.38, 0, -3.66), 0.0)
	await t._frames(12)
	var curtains: Array[Cloth] = []
	for item in t.get_tree().get_nodes_in_group(Holdable.GROUP):
		if item is Cloth and item._sash == sash:
			curtains.append(item)
	t.check("both corn curtains belong to this sash", curtains.size() == 2)
	if curtains.size() != 2:
		return
	var curtain := curtains[0]
	var rail := curtain.soft.get_point_transform(0)
	var hem := curtain.soft.get_point_transform(curtain._foot)
	var hand: XRController3D = t.left
	var initial := hand.global_transform
	var lift: Vector3 = sash.part.global_position
	await t._go(hand, lift)
	await t._grip(hand, true)
	t.check("a squeeze finds the kitchen sash", sash.holder == hand)
	await t._go(hand, lift + Vector3.UP * sash.travel, 44)
	await t._frames(5)
	await t._grip(hand, false)
	hand.global_transform = initial
	t.check("lifting the kitchen sash by hand uncovers the sill", sash.rise > .4)
	var mug: Carried = t._holdable("Loose blue mug", "kitchen")
	var cup := mug.looks.find_children("*", "Vessel", false, false)[0] as Vessel
	mug.body.freeze = true
	mug.body.global_position += Vector3(6.385, 1.10, -4.16) - cup.global_position
	await t._frames(22)
	t.check("the house shelters part of the lawn and a leeward opening stays dry",
			not w.exposed(point) and w.runoff.windows.openings.has(sash) and WaterDrain.window_rain_litres == before)
	w.wind = Vector2(0, 12)
	w.cover.follow(w.wind, 8.0)
	w.runoff.windows._phase = 0   # first gust comes through the middle
	t.check("the same lawn catches rain after the wind turns", w.exposed(point))
	await t._frames(104)
	var wet := WaterDrain.window_rain_litres
	var swing := (curtain.soft.get_point_transform(curtain._foot) - hem).dot(curtain._out)
	print("WIND hem ", swing, " rail ", curtain.soft.get_point_transform(0).distance_to(rail))
	t.check("the gust lifts the free hem but leaves the top ring fixed", swing > .055
			and curtain.soft.get_point_transform(0).distance_to(rail) < .002)
	t.check("a mug inside the window catches part of the gust (%.3f mL)" % (cup.water * 1000.0),
			cup.water > .0001 and cup.water < wet - before)
	mug.tidy()
	t.check("a windward gap admits real rain and a visible spray", wet - before > .003
			and w.runoff.windows.multimesh.visible_instance_count > 0)
	sash.set_rise(0.0)
	t.check("shutting the window cuts off the draft on both sides", not curtains[0]._draft and not curtains[1]._draft)
	await t._frames(24)
	t.check("closing the sash stops both", WaterDrain.window_rain_litres == wet
			and w.runoff.windows.openings.is_empty() and w.runoff.windows.multimesh.visible_instance_count == 0)


func _casement(t: Node, w: Node, camera: Camera3D) -> void:
	var house: House = t.app.house
	for bay in house.bays:
		if bay.room != "living-room":
			continue
		var leaf := bay.leaves[0]
		var n := leaf._rest.basis.z
		var along := leaf._rest.basis.x * leaf.free_side
		var spray: Node = w.runoff.windows
		camera.look_at_from_position(Vector3(2.1, 1.4, 4.3), leaf._rest.origin)
		t.app.player.spawn(Vector3(2.1, 0, 4.3), 0.0)
		var before := WaterDrain.window_rain_litres
		# The same angled pane should block crosswind from the hinge
		# side but admit a gust coming straight toward the opening.
		w.wind = Vector2(along.x - n.x, along.z - n.z) * 8.0
		w.cover.follow(w.wind, 8.0)
		leaf.set_angle(leaf.high)
		await t._frames(24)
		t.check("the open casement shields the gap from a crosswind", spray.openings == [leaf]
				and WaterDrain.window_rain_litres == before and spray.multimesh.visible_instance_count == 0)
		w.wind = -Vector2(n.x, n.z) * 12.0
		w.cover.follow(w.wind, 8.0)
		await t._frames(32)
		var wet := WaterDrain.window_rain_litres
		t.check("rain blows through the exposed side of the bay", wet > before and spray.multimesh.visible_instance_count > 0)
		leaf.tidy()
		await t._frames(24)
		t.check("closing the casement stops indoor rain", WaterDrain.window_rain_litres == wet
				and spray.openings.is_empty() and spray.multimesh.visible_instance_count == 0)
		return
	t.check("the hurricane reached the living room bay", false)
