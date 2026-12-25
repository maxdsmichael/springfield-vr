# PC town. Run the live scene at --fixed-fps 72 --xr-mode off with
# -- --run-shot-script res://tests/town/services.gd
extends Node

const ROOFS := 263
const EPS := 0.0001
var _app
var _grid
var _runoff
var _link
var _home: int
var _bar: int
var _laundry: Node3D
var _plant: Node3D
var _area := 0.0
var _checks := 0
var _failed := 0


func run(app: Node) -> void:
	var start := Time.get_ticks_msec()
	_app = app
	await _wait(0.1)
	_grid = app.get("grid")
	_link = WaterDrain.municipal
	_runoff = _app.weather.runoff
	var ready: bool = is_instance_valid(_grid) and is_instance_valid(_link) and is_instance_valid(_app.channels) \
			and is_instance_valid(_runoff.street) and _app.index.has("home") and _app.index.has("moes")
	_check(ready, "live grid, house storm drain, channels and municipal link")
	if ready:
		_home = _app.index.home
		_bar = _app.index.moes
		var mode: String = _app.weather.mode
		var season: String = _app.weather.season
		_app.weather.configure("clear", "summer")
		await _settle()
		if _inventory():
			_instruments()
			await _services()
			await _shower()
		_app.weather.configure(mode, season)
	print("SERVICES TOTAL ", "FAIL" if _failed else "PASS", " checks=", _checks,
			" failures=", _failed, " elapsed_ms=", Time.get_ticks_msec() - start)
	if _failed:
		# The shot runner calls quit() when run returns. Do not let that
		# overwrite the test's failure code while the tree is shutting down.
		get_tree().quit(1)
		await get_tree().create_timer(60.0).timeout


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		push_error("SERVICES FAIL " + label)
	else:
		print("SERVICES PASS ", label)


func _wait(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func _inventory() -> bool:
	var valid: bool = _grid.lot_count() == ROOFS and _app.lots.size() == ROOFS and _app.index.size() == ROOFS
	_check(valid, "%d unique building meters, got %d" % [ROOFS, _grid.lot_count()])
	if not valid:
		return false
	var bad := PackedStringArray()
	for i in ROOFS:
		var lot: Dictionary = _app.lots[i]
		var info: Dictionary = _grid.lot_info(i)
		if _grid.index_of(lot.id) != i or _grid.block_of(i) != lot.block or info.outlet != lot.outlet \
				or info.roof_area_m2 != lot.roof_area or lot.roof_area <= 0 or not _grid.has_power(i):
			bad.append(lot.id)
		if i != _home:
			_area += lot.roof_area
	_check(bad.is_empty(), "roof, outlet and district registration mismatches %s" % [bad])
	_check(_runoff.outlets.size() == 5 and _runoff.roof_area > 0 and absf(_grid._roof_area - _area) < EPS,
			"742 uses five connected gutters, %d separate roofs total %.2f m²" % [ROOFS-1,_area])
	return true


func _instruments() -> void:
	# A cabinet can disappear visually and still block feet or fingers.
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.06, 1.8, .70)
	query.shape = box
	query.collision_mask = Layers.WORLD | Layers.FURNITURE | Layers.HAND_WORLD
	var space: PhysicsDirectSpaceState3D = _app.house.get_world_3d().direct_space_state
	for at: Vector3 in [Vector3(3, .6, 10.73), _app.lots[_app.index.plant].entry + Vector3(-3.14,.94,5)]:
		query.transform = Transform3D(Basis.IDENTITY, at)
		_check(space.intersect_shape(query, 1).is_empty(), "clear grass from shoes to hands at %s" % at)

	var sink: Node = _app.house.get_node_or_null("basement/storm gauge")
	var pillar: Node = _app.house.get_node_or_null("plant/storm gauge")
	_laundry = sink.get_meta("behaviour") if sink else null
	_plant = pillar.get_meta("behaviour") if pillar else null
	_check(_laundry != null and _plant != null, "two indoor gauges mounted on solid cases")
	if _laundry and _plant:
		for gauge in [_laundry, _plant]:
			var normal: Vector3 = gauge.global_basis.z
			var at: Vector3 = gauge.global_position
			var ray := PhysicsRayQueryParameters3D.create(at + .12 * normal, at - .02 * normal, Layers.HAND_WORLD)
			var hit := space.intersect_ray(ray)
			_check(not hit.is_empty() and hit.position.distance_to(at) < .002, "hand meets the dial at %s" % at)
		_readings("dry")

	var panel: Node = _app.get_node("Public works")
	_check(not panel.visible and panel._timer.is_stopped(), "desktop meters start hidden and asleep")
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	get_viewport().push_input(tab)
	_check(panel.visible and panel._fields.site.text == _app.lots[_home].label
			and panel._fields.roof.text == "0.00 L/s", "Tab shows the home's exact readings")
	get_viewport().push_input(tab)
	_check(not panel.visible and panel._timer.is_stopped(), "closing Tab stops sampling")


func _readings(stage: String) -> void:
	if not _laundry or not _plant:
		return
	# Headless runs have no camera visibility notifications. Sample the
	# same live instruments as a player looking at each one in turn.
	var rain: float = _app.weather._rate()
	for gauge in [_laundry, _plant]:
		gauge._sample()
		var home: bool = gauge == _laundry
		var flow: float = _runoff.flow_lps if home else _grid.litres_per_second(_app.index.plant)
		var full := 5.0 if home else 25.0
		var upper: float = .5 - gauge._rain.rotation.z / (2.0 * gauge.SWEEP)
		var lower: float = .5 + gauge._flow.rotation.z / (2.0 * gauge.SWEEP)
		_check(absf(upper * 100 - rain) < EPS and absf(lower * full - flow) < EPS
				and (stage != "clear" or gauge._timer.is_stopped()),
				"%s %s gauge %.1f mm/h, %.3f L/s" % [stage, "house" if home else "plant", rain, flow])


func _services() -> void:
	var before: Dictionary = _grid.summary()
	var home_block: String = _grid.block_of(_home)
	var bar_block: String = _grid.block_of(_bar)
	var lights = _app.shells.lights
	var night: bool = lights.visible
	lights.set_night(true)
	_grid.set_power(home_block, false)
	if _laundry and _plant:
		_check(not _laundry._pilot.visible and _plant._pilot.visible, "only the home pilot goes dark")
	var isolated := true
	for i in ROOFS:
		if _grid.has_power(i) != (_grid.block_of(i) != home_block):
			isolated = false
	_check(isolated and not _app.house._district_available and not _app.house.mains_on,
			"742 blackout confined to its district")
	var tank_before: float = _grid.summary().block_tanks_litres
	var home_meter: Dictionary = _grid.meter(_home)
	var drawn := WaterDrain.supply(0.5)
	var tank_used: float = tank_before - _grid.summary().block_tanks_litres
	_check(absf(drawn - 0.5) < EPS and absf(tank_used - drawn) < EPS and _grid.pressure(_home) < 1.0,
			"unpowered home draws %.3f L from tank, tank change %.3f L" % [drawn, tank_used])
	_grid.set_power(home_block, true)
	_check(_app.house.mains_on and _grid.pressure(_home) == 1.0, "home breaker restores lights and pump")
	if _laundry and _plant:
		var plant_block: String = _grid.block_of(_app.index.plant)
		_grid.set_power(plant_block, false)
		_check(_laundry._pilot.visible and not _plant._pilot.visible, "only the plant pilot goes dark")
		_grid.set_power(plant_block, true)
		_check(_plant._pilot.visible, "the plant pilot comes back")
	_grid.set_power(bar_block, false)
	var room := _app.house.get_node_or_null("moes") as Node3D
	var dark: bool = lights._parts.has(bar_block) and not lights._parts[bar_block].visible
	_check(dark and room != null and not room.get_meta("district_on", true) and _grid.has_power(_home),
			"Moe's room and facade follow its separate breaker")
	var panes: GeometryInstance3D = lights._panes.get_node("Glass " + bar_block)
	_check(panes.get_instance_shader_parameter("supply") == 0.0, "his leaded windows lose the light behind them")
	_grid.set_power(bar_block, true)
	_check(room != null and room.get_meta("district_on", false) and lights._parts.has(bar_block) \
			and lights._parts[bar_block].visible, "Moe's room and facade restored")
	lights.set_night(night)
	var lost := PackedStringArray()
	for place: Node in _app.house.get_children():
		for stream: Node in place.find_children("*", "Water", true, false):
			if stream.from_main and stream.from_main != place.name:
				lost.append("%s bills %s" % [place.name, stream.from_main])
	_check(lost.is_empty() and _link.site_of("kitchen") == _home and _link.site_of("moes-men") == _bar
			and _link.site_of("school-commons") == _app.index["school-commons"], "every tap is on its own building's meter %s" % [lost])
	var bar_meter: Dictionary = _grid.meter(_bar)
	var bar_drawn := WaterDrain.supply(1.6, "moes")
	_grid.set_power("treatment", false)
	WaterDrain.record_drain(&"test/home", drawn, Water.COLOUR, &"fixture")
	WaterDrain.record_drain(&"moes-men/bar", bar_drawn, Water.COLOUR, &"urinal")
	_check(absf(bar_drawn - 1.6) < EPS and absf(_link.unaccepted_litres - 0.4) < EPS,
			"urinal lateral retains excess %.3f L for retry" % _link.unaccepted_litres)
	await _wait(2.8)
	var held: Dictionary = _grid.summary()
	_check(_link.unaccepted_litres < EPS and _meter_delta(_home, home_meter, drawn)
			and _meter_delta(_bar, bar_meter, bar_drawn), "WaterDrain supply and sanitary links meter both sites once")
	_check(held.treatment_trunk_litres >= drawn + bar_drawn - EPS \
			and absf(held.treated_outfall_litres - before.treated_outfall_litres) < EPS,
			"treatment outage retains %.3f L in trunk" % held.treatment_trunk_litres)
	_balance(held, "outage")
	_grid.set_power("treatment", true)
	await _wait(0.5)
	_check(_grid.treated_outfall_litres >= before.treated_outfall_litres + drawn + bar_drawn - EPS,
			"stored sewage treated after restart")
	var bad := PackedStringArray()
	for i in ROOFS:
		var meter: Dictionary = _grid.meter(i)
		var litres: float = _grid.draw_water(i, 0.02)
		var returned: float = _grid.sewer(i, litres)
		if absf(litres - 0.02) > EPS or returned != litres or not _meter_delta(i, meter, litres):
			bad.append(_app.lots[i].id)
	_check(bad.is_empty(), "all %d supply and sewer hookups, mismatches %s" % [ROOFS, bad])


func _meter_delta(index: int, before: Dictionary, wanted: float) -> bool:
	var now: Dictionary = _grid.meter(index)
	return absf(now.water_litres - before.water_litres - wanted) < EPS \
			and absf(now.sanitary_litres - before.sanitary_litres - wanted) < EPS


func _balance(s: Dictionary, stage: String) -> void:
	var storm: float = s.roof_rain_litres + s.storm_injected_litres - s.roof_film_litres \
			- s.gutter_litres + s.street_rain_litres - s.street_film_litres - s.street_gutter_litres \
			- s.street_ponded_litres - s.storm_ponded_litres - s.storm_mains_litres - s.storm_outfall_litres
	var sanitary: float = s.sanitary_accepted_litres - s.waste_stacks_litres - s.sewer_mains_litres \
			- s.treatment_trunk_litres - s.treated_outfall_litres
	var supply: float = _grid.RESERVOIR_START_LITRES + s.blocks_total * _grid.TANK_LITRES \
			+ s.catchment_in_litres - s.reservoir_litres - s.block_tanks_litres - s.water_delivered_litres
	_check(absf(storm) < EPS and absf(sanitary) < EPS and absf(supply) < EPS,
			"%s balance residual L storm=%.7f sewer=%.7f supply=%.7f" % [stage, storm, sanitary, supply])


func _shower() -> void:
	var before: Dictionary = _grid.summary()
	var roof_start := WaterDrain.roof_rain_litres
	var street_start: float = _runoff.street.drained_litres
	var reported := _storm_drains()
	var depth := 0.0
	_app.weather.configure("storm", "summer")
	var rate: float = _app.weather._rate()
	_check(rate > 0 and _grid._rain_mm_h == rate and _app.channels._rain == rate \
			and not _app._weather_step.is_stopped(), "storm starts weather clock, grid and channels at %.2f mm/h" % rate)
	# Read the rate before each physics step. Gusts change it during play.
	for i in Engine.physics_ticks_per_second * 6:
		var tick: int = _grid._tick
		var rain: float = _grid._rain_mm_h
		await get_tree().physics_frame
		depth += (_grid._tick - tick) * rain * _grid.STEP / 3600.0
	var wet: Dictionary = _grid.summary()
	var missing := PackedStringArray()
	var outlets := 0
	for i in ROOFS:
		if i == _home:
			continue
		if not (_grid.litres_per_second(i) > 0):
			missing.append(_app.lots[i].id)
		if _grid.streets.flows[2 * (_grid.streets.plan.cell_count + _grid.streets.plan.inlets.size() + i)] > 0:
			outlets += 1
	_check(missing.is_empty() and wet.downspouts_flowing == ROOFS - 1 and _grid.litres_per_second(_home) == 0,
			"%d municipal downspouts, missing %s, no duplicate at 742" % [wet.downspouts_flowing, missing])
	_check(outlets == ROOFS - 1 and _app.channels._water.visible, "%d roofs run out through the kerb" % outlets)
	_check(_runoff.flow_lps > 0 and _runoff.street.drained_litres > street_start and WaterDrain.roof_transit_litres > 0,
			"742 connected gutters %.3f L/s, house transit %.3f L" % [_runoff.flow_lps, WaterDrain.roof_transit_litres])
	var collected: float = wet.roof_rain_litres - before.roof_rain_litres
	_check(depth > 0 and absf(collected - depth * _area) < EPS,
			"weather integral %.6f mm, expected %.4f L and collected %.4f L" % [depth, depth * _area, collected])
	_streets(before, wet, depth)
	_balance(wet, "storm")
	_readings("storm")
	_app.weather.configure("clear", "summer")
	await _wait(0.8)
	var tail: Dictionary = _grid.summary()
	_check(tail.rain_mm_per_hour == 0 and tail.roof_rain_litres == wet.roof_rain_litres \
			and tail.downspouts_flowing == ROOFS - 1 and tail.roof_film_litres < wet.roof_film_litres \
			and _runoff.flow_lps > 0 and _app.channels._water.visible,
			"rain stopped, %d grid roofs and 742 still flowing from storage" % (ROOFS-1))
	_balance(tail, "tail")
	_readings("tail")
	await _settle()
	var dry: Dictionary = _grid.summary()
	var home_in := WaterDrain.roof_rain_litres - roof_start
	var home_out: float = _runoff.street.drained_litres - street_start
	var injected: float = dry.storm_injected_litres - before.storm_injected_litres
	var physical := _storm_drains() - reported
	_check(home_in > 0 and absf(home_in - home_out) < EPS and WaterDrain.roof_transit_litres < EPS,
			"742 rain %.5f L, street grate %.5f L" % [home_in, home_out])
	_check(injected >= home_out - EPS and absf(injected - physical) < EPS and _link.unaccepted_litres < EPS,
			"physical storm drains %.5f L, injected once %.5f L" % [physical, injected])
	var river: float = dry.storm_outfall_litres - before.storm_outfall_litres
	var road: float = dry.street_rain_litres - before.street_rain_litres
	_check(absf(river - collected - injected - road) < EPS and dry.downspouts_flowing == 0 \
			and dry.lots_active == 0 and not _app.channels._water.visible and not _app.channels.is_processing(),
			"river %.5f L equals roofs, streets and physical storm drains, channels asleep" % river)
	_balance(dry, "clear")
	_readings("clear")


# The road's own rain, and the roofs' water that joined it at the kerb.
func _streets(before: Dictionary, wet: Dictionary, depth: float) -> void:
	var fell: float = wet.street_rain_litres - before.street_rain_litres
	# A reach collects once a second, so the last second may still be in the air.
	var most: float = depth * _grid.streets.area()
	_check(fell <= most + EPS and fell > most * .8 and wet.street_spout_litres > before.street_spout_litres,
			"streets collected %.1f of %.1f L, roofs added %.1f L" % [fell, most, wet.street_spout_litres - before.street_spout_litres])


func _storm_drains() -> float:
	var total := 0.0
	for id in WaterDrain.ledger_by_drain:
		var entry: Dictionary = WaterDrain.ledger_by_drain[id]
		if entry.kind in [&"roof_runoff", &"storm_runoff", &"sump"] or id == &"basement/laundry sump":
			total += entry.litres
	return total


func _settle() -> void:
	# Bounded wait for the real grid, house pipe and renderer clocks.
	for i in 120:
		# A street takes some ten minutes to run dry, so the city's clock runs ahead of the house's.
		_grid.advance(30.0)
		if _grid.asleep() and not _runoff.is_physics_processing() and not _app.channels.is_processing() \
				and _link.unaccepted_litres < EPS:
			return
		await _wait(0.25)
	_check(false, "town did not settle in 30 s, grid=%s, roof transit=%.5f, pending=%.5f" % [
			_grid.summary(), WaterDrain.roof_transit_litres, _link.unaccepted_litres])
