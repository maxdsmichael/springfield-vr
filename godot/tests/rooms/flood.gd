# Follow runoff through the storm line, float, floor and power relay.
extends RefCounted


func run(t: Node) -> void:
	var app: Node = t.app
	var w: Node = app.weather
	var roof: Node = w.runoff
	var pit: Node = roof.basement
	if not Settings.pc_detail:
		t.check("standalone keeps its original street-only drainage", roof.street and not pit)
		return
	t.check("the laundry well connects to the roof line", pit and roof.street and roof.roof_area > 160.0)
	if not pit:
		return
	var at: Vector3 = pit.global_position
	t.check("the grate is on the slab in front of the utility tub %s" % at, absf(at.y + 2.74) < .01)
	var before := Water.auto_dry
	Water.set_auto_dry(false)
	app.player.spawn(at + Vector3.BACK * 1.12, 0.0)
	app.house.tidy()
	w.configure("storm", "summer")
	w.set_process(false)
	await _seconds(t, 4.2)
	t.check("ordinary storms go to the street and the well stays quiet", roof.street.drained_litres > 0
			and pit.inlet_litres == 0.0 and not pit._inflow.playing and not pit.is_physics_processing())
	w.configure("hurricane", "summer")
	w.set_process(false)
	w._next_flash = 999.0
	roof.set_rain(80.0)
	var start := _balance(t)
	await _seconds(t, 6.3)
	t.check("the float starts the motor before the well overflows",
			pit.pumping and pit._motor.playing and pit.drained_litres > 0 and not Water.spilled_at(at))
	w.strike(343.0)
	var sent: float = pit.drained_litres
	await _seconds(t, .5)
	w._storm(.5)
	t.check("the lamp retry does not start a pump", app.house.mains_on and not pit.powered
			and not pit.pumping and not pit._motor.playing and pit.drained_litres == sent)
	t.check("a power cut with water in the well has no empty-pipe sound",
			pit.stored_litres > 0.0 and not pit._tail.playing and pit._coast == 0.0)
	var filling: float = pit._inflow.volume_db
	t.check("the storm line is audible at the grate with the motor off", pit._inflow.playing
			and pit._inflow.stream == Sounds.looping("sump_inflow") and pit._inflow.global_position.distance_to(at) < .05)
	w._storm(1.0)
	await _seconds(t, 4.5)
	t.check("the burble swells as water comes through the slots before a hand touches it",
			pit._spill and pit._spill.water > 0 and pit._inflow.playing and pit._inflow.volume_db > filling + 5.0
			and not pit._motor.playing)
	await _seconds(t, 5.0)
	var peak := WaterDrain.summary(t.get_tree())
	var slab: float = peak.active_surface_litres - peak.sump_litres
	t.check("the flooded slab is wet beyond the grate", Water.spilled_at(at + Vector3.BACK * .26))
	t.check("the well and floor are finite and the rest still goes down the street",
			pit.drained_litres == sent and absf(peak.sump_litres - pit.CAPACITY) < .001
			and slab > 3.5 and slab <= pit.SLAB_LIMIT + .001 and roof.street.draining_rate > 0.0)
	_report(t, "peak", start)
	t.check("water diverted to the street makes no sound at the full grate",
			not pit._inflow.playing and not pit.is_physics_processing())
	# The water under the grate is separate. The flooded floor itself
	# should react to a moving hand while the pump has no power.
	var palm := at + Vector3.BACK * .19 - Hands.PALM + Vector3.UP * .014
	t.right.global_position = palm + Vector3.UP * .2
	await t._frames(12)
	await t._go(t.right, palm + Vector3.LEFT * .14, 18)
	await t._go(t.right, palm + Vector3.RIGHT * .14, 26)
	var wakes := Water._pool.wakes
	t.check("a hand across the flooded concrete leaves a wake and moving water sound",
			pit._spill and pit._spill._tracks > 0 and wakes and wakes._wash.playing and not pit._inflow.playing)
	await t._go(t.right, palm + Vector3.UP * .5, 24)
	w._storm(9.0)
	t.check("steady power restarts a submerged pump", pit.pumping and pit._motor.playing)
	var motor := pit._motor.stream as AudioStreamWAV
	t.check("the actual pump starts once and loops past the float click",
			motor != null and motor == Sounds.looping("sump_motor") and motor.loop_begin > 0
			and motor.loop_end > motor.loop_begin and motor.loop_mode == AudioStreamWAV.LOOP_FORWARD)
	w.configure("clear", "summer")
	# Follow the float. Different sized puddles finish at different times.
	var limit := Engine.physics_ticks_per_second * 7
	for i in limit:
		if not pit.pumping:
			break
		await t.get_tree().physics_frame
	var flood_db: float = pit._tail.volume_db
	var running_db: float = pit._motor.volume_db
	t.check("the final discharge starts a separate pipe sound as the rotor slows",
			pit.stored_litres == 0.0 and not pit.pumping and pit._motor.playing and pit._tail.playing
			and pit._tail.stream != pit._motor.stream and pit._tail.global_position.distance_to(at) < .05)
	var sent_before_tail: float = pit.drained_litres
	await _seconds(t, .1)
	t.check("the motor fades under the last water", pit._motor.volume_db < running_db - 2.0
			and pit._motor.pitch_scale < pit.MOTOR_PITCH and pit._tail.playing)
	await _seconds(t, .35)
	t.check("the drips outlast the motor without pumping extra water", not pit._motor.playing
			and pit._tail.playing and pit.drained_litres == sent_before_tail and not pit.is_physics_processing())
	await _seconds(t, 6.5)
	_report(t, "clear", start)
	var clear := WaterDrain.summary(t.get_tree())
	t.check("after the storm the pump drains the slab and goes quiet", not roof.is_physics_processing()
			and not pit.pumping and not pit._motor.playing and not pit._tail.playing
			and pit._float.is_stopped() and not pit._inflow.playing
			and clear.sump_litres == 0.0 and not Water.spilled_at(at + Vector3.BACK * .26)
			and clear.active_surface_litres < .05 and clear.drains[pit.drain_id].litres > sent + slab)
	await _cover(t, pit)
	for i in Engine.physics_ticks_per_second * 5:
		if pit._tail.playing:
			break
		await t.get_tree().physics_frame
	t.check("a short pump run leaves a softer gurgle", pit._tail.playing and pit._tail.volume_db < flood_db - 3.0)
	app.house.tidy()
	await t._frames(6)
	t.check("tidy silences a winding-down pump and the last drips",
			not pit._motor.playing and not pit._tail.playing and not pit.is_physics_processing())
	await _tidy_mid_storm(t, w, pit)
	t.check("tidy leaves a dry well, clear floor and stopped motor", pit.open and pit.powered
			and not pit.pumping and pit._float.is_stopped() and not pit._motor.playing and pit.inlet_litres == 0.0
			and not pit._inflow.playing and not pit.is_physics_processing()
			and pit.stored_litres == 0.0 and pit.drained_litres == 0.0 and not Water.spilled_at(at))
	Water.set_auto_dry(before)
	app._apply_settings()


func _cover(t: Node, pit: Node) -> void:
	var basket: Carried = t._holdable("Loose laundry basket", "basement")
	t.check("the laundry basket is movable", basket != null)
	if not basket:
		return
	var at: Vector3 = pit.global_position
	var box := basket.body.global_transform * basket.box
	basket.body.global_position += at + Vector3.UP * (.006 + box.size.y * .5) - box.get_center()
	await t._frames(8)
	var sent: float = pit.drained_litres
	Water.place_puddle(t.get_tree().current_scene, at, .48)
	await _seconds(t, 1.0)
	t.check("the basket over the slots keeps the floor wet", not pit.open and Water.spilled_at(at)
			and pit.drained_litres == sent and pit.stored_litres == 0.0)
	var grip := at + Vector3.UP * (box.size.y - .02)
	await t._go(t.left, grip + Vector3.UP * .34)
	await t._go(t.left, grip)
	await t._grip(t.left, true)
	t.check("a hand takes the laundry basket", basket.holder == t.left)
	await t._go(t.left, grip + Vector3.UP * .49, 24)
	await _seconds(t, 1.0)
	t.check("lifting the obstruction lets the water return", pit.open and pit.stored_litres > .25)
	await t._grip(t.left, false)


func _tidy_mid_storm(t: Node, w: Node, pit: Node) -> void:
	Water.set_auto_dry(true)
	w.configure("hurricane", "summer")
	w.set_process(false)
	w.runoff.set_rain(80.0)
	w.strike(343.0)
	# An earlier laundry spill is still on the concrete when the well fills.
	var spill := Water.place_puddle(t.get_tree().current_scene, pit.global_position, 3.0)
	var start := _balance(t)
	await _seconds(t, 4.5)
	# The earlier floor spill has already filled the well. Covering the
	# slots now sends the incoming rain to the street.
	var basket: Carried = t._holdable("Loose laundry basket", "basement")
	var home := basket.body.global_position
	var box := basket.body.global_transform * basket.box
	var heard: bool = pit._inflow.playing
	var volume: float = pit.inlet_litres
	basket.body.global_position += pit.global_position + Vector3.UP * (.006 + box.size.y * .5) - box.get_center()
	await _seconds(t, .6)
	t.check("covering a full well stops the overflow and its burble", heard and not pit._covers.is_empty()
			and is_equal_approx(pit.stored_litres, pit.CAPACITY) and pit.inlet_litres == volume
			and not pit._inflow.playing and not pit.is_physics_processing())
	basket.body.global_position = home
	await _seconds(t, .6)
	t.check("lifting the basket reveals the sound of the running water again", pit._inflow.playing)
	await _seconds(t, 2.9)
	var wet := WaterDrain.summary(t.get_tree())
	t.check("the flood joins a real spill and pays for evaporation", pit._spill == spill and not pit.powered
			and wet.evaporated_litres > .01 and wet.sump_litres > 2.39
			and wet.active_surface_litres <= pit.CAPACITY + pit.SLAB_LIMIT + .001)
	_report(t, "drying", start)
	var camera := Camera3D.new()
	t.add_child(camera)
	camera.make_current()
	camera.look_at_from_position(Vector3(5, 4.3, .35), Vector3(9.5, 4, -.4))
	await t._frames(3)
	t.app.house.view.settle()
	t.check("the upstairs view puts the flood away while water still flows",
			(spill.layers & camera.cull_mask) == 0 and spill.water > 0.0)
	camera.look_at_from_position(pit.global_position + Vector3(0, 1.1, 1.0), pit.global_position)
	await t._frames(3)
	t.app.house.view.settle()
	t.check("returning to the laundry reveals the same pool", (spill.layers & camera.cull_mask) != 0)
	camera.queue_free()
	t.app.house.tidy()
	w.configure("clear", "summer")
	await t._frames(4)
	var carried := _balance(t)
	await _seconds(t, 4.3)
	t.check("tidy restores supply and leaves only actual rain in transit", pit.powered and not w.runoff.is_physics_processing()
			and WaterDrain.roof_transit_litres == 0.0 and absf(_balance(t) - carried) < .001)


func _seconds(t: Node, seconds: float) -> void:
	await t._frames(ceili(Engine.physics_ticks_per_second * seconds))


func _balance(t: Node) -> float:
	var s := WaterDrain.summary(t.get_tree())
	return s.active_surface_litres + s.active_vessel_litres + s.active_cloth_litres + s.loose_ice_litres \
			+ s.melting_litres + s.falling_litres + s.drained_litres + s.evaporated_litres + s.wiped_litres \
			- s.roof_rain_litres - s.caught_rain_litres - s.steam_rain_litres - s.window_rain_litres - s.cistern_supply_litres


func _report(t: Node, stage: String, start: float) -> void:
	var d := WaterDrain.summary(t.get_tree())
	var pit: Node = t.app.weather.runoff.basement
	var delta := _balance(t) - start
	print("FLOOD %s: roof %.4f L, branch %.4f, well %.4f, slab %.4f, pump %.4f, drains %.4f, transit %.4f, evap %.4f, delta %.4f mL" % [
			stage, d.roof_rain_litres, d.basement_inlet_litres, d.sump_litres, d.active_surface_litres - d.sump_litres,
			pit.drained_litres, d.drained_litres, d.roof_transit_litres, d.evaporated_litres, delta * 1000.0])
	t.check("the water ledger balances at " + stage, absf(delta) < .001)
