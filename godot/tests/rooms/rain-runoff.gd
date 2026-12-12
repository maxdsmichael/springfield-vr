# Follow one shower through the real yard and hold the street drain shut.
extends RefCounted


func run(t: Node) -> void:
	var weather: Node = t.app.weather
	var runoff: Node = weather.runoff
	var bbq: Node = t._behaviour("barbecue", "back-yard")
	var hearth: Node = t._behaviour("fireplace", "living-room")
	var umbrella: Node = t._behaviour("umbrella", "front-hall")
	var bucket: Carried = t._holdable("Loose yard bucket", "back-yard")
	var street: WaterDrain = runoff.street
	var ready := street != null and bucket != null and bbq != null and hearth != null and umbrella != null
	t.check("the rain test has its bucket, umbrella, fires and street drain", ready)
	if not ready:
		return
	t.check("five connected roofs share one footprint (%.3f m²), including overlaps and cuts" % runoff.roof_area,
			runoff.outlets.size() == 5 and absf(runoff.roof_area - 196.96) < 0.01)
	var mode: String = weather.mode
	var season: String = weather.season
	weather.configure("clear", "summer")
	# A preceding shower can have stopped with water still in the pipes.
	street.open = true
	if runoff.is_physics_processing():
		await t._frames(72 * 5)
	t.app.player.spawn(Vector3(5.0, -0.32, -7.45), 0.0)
	await t._frames(6)
	var vessel: Vessel = bucket.looks.find_children("*", "Vessel", false, false)[0]
	var trail := FluidTrail.for_house(t.app.house, t.app)
	vessel.tidy()
	var initial := WaterDrain.summary(t.get_tree())
	var start := street.drained_litres
	var old_mud := street.mud_drained
	street.open = false
	bbq.ignite()
	hearth.add_lighter_fluid(hearth.IGNITION_FUEL)
	hearth.ignite()
	t.check("both fires are lit before the rain starts", bbq.lit and hearth.lit)
	trail.deposit(Vector3(4.8, -0.328, -7.8), Vector3.UP, 0.02, true)
	t.check("the exposed patch of fluid starts alight", not trail.flame_points().is_empty())
	weather.configure("rain", "summer")
	await t._frames(42)
	t.check("a shower reaches the gutter before the drain",
			WaterDrain.roof_transit_litres > 0.0 and runoff.flow_lps == 0.0 and street.drained_litres == start)
	t.check("the coals cool gradually while exposed fluid goes out", bbq.lit and bbq._burn_heat < 1.0 and trail.flame_points().is_empty())
	t.check("the bucket starts dry beneath the kitchen eave", vessel.water == 0.0)
	bucket.body.freeze = true
	bucket.body.global_position = Vector3(5.8, -0.328, -7.1)
	await t._frames(40)
	t.check("carried out into the rain, the bucket collects real water", vessel.water > 0.0)
	var expected := WaterDrain.roof_rain_litres - float(initial.roof_rain_litres)
	t.check("rainfall over the roofs is in litres (%.3f L after 82 frames)" % expected, expected > 0.20 and expected < 0.72)

	# The umbrella slice covers opening by hand. Here hold the same open
	# canopy over each target, with the pole off to one side.
	var pole: Carried = umbrella.carried
	pole.body.freeze = true
	pole.body.global_transform = Transform3D(Basis.IDENTITY, vessel.global_position + Vector3(0.24, 0.1, 0))
	umbrella._dome.scale = Vector3.ONE
	umbrella._set_cover(true)
	await t._frames(3)
	var caught := vessel.water
	await t._frames(58)
	t.check("the umbrella keeps new rain out of the bucket without losing a drop", caught > 0.0 and vessel.water == caught)
	t.check("runoff now flows out of the downpipes (%.3f L/s)" % runoff.flow_lps, runoff.flow_lps > 0.0)
	pole.body.global_position = bbq.coals_world() + Vector3(0.23, 0.05, 0)
	await t._frames(3)
	var sheltered: float = bbq._burn_heat
	await t._frames(40)
	t.check("the same canopy shelters the lit coals", bbq.lit and bbq._burn_heat == sheltered)
	t.check("moving it lets the bucket fill again", vessel.water > caught)
	umbrella.tidy()
	pole.tidy()
	vessel.sealed = true
	caught = vessel.water
	await t._frames(72 * 4)
	t.check("a sealed mouth catches nothing", vessel.water == caught)
	vessel.sealed = false
	t.check("rain puts out the uncovered barbecue and leaves the indoor fire alight (coals %.3f, hearth %s)" % [
			bbq._burn_heat, hearth.lit], not bbq.lit and hearth.lit)
	var steam := WaterDrain.steam_rain_litres - float(initial.steam_rain_litres)
	t.check("the water that hit the fire is accounted for as steam",
			steam > 0.0 and WaterDrain.total_evaporated_litres - initial.evaporated_litres >= steam - 0.000001)
	weather.configure("clear", "summer")
	await t._frames(72 * 4)
	var held := WaterDrain.summary(t.get_tree())
	t.check("with the drain blocked all runoff waits in the line",
			street.drained_litres == start and held.roof_transit_litres > 1.0
			and absf(held.roof_transit_litres - (held.roof_rain_litres - initial.roof_rain_litres)) < 0.00001)
	street.open = true
	await t._frames(144)
	var after := WaterDrain.summary(t.get_tree())
	var drained := street.drained_litres - start
	t.check("every litre from the roofs reached the street drain (%.6f of %.6f L)" % [drained, held.roof_transit_litres],
			absf(drained - held.roof_transit_litres) < 0.00001 and after.drains.has(street.drain_id)
			and after.roof_transit_litres == 0.0 and after.drains[street.drain_id].kind == &"roof_runoff")
	t.check("clean roof water carries no mud", street.mud_drained == old_mud)
	t.check("caught rain is separate from the roof drain and remains in the vessels",
			absf((after.active_vessel_litres - initial.active_vessel_litres) - (after.caught_rain_litres - initial.caught_rain_litres)) < 0.0001)
	t.check("the dry gutters stop running and drawing", not runoff.is_physics_processing()
			and not runoff._channels.visible and not runoff._spouts.visible and not runoff._sump.visible)
	weather.configure(mode, season)
	# The yard is a step down. Leave the next room at its usual eye height.
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
	await t._frames(5)
	t.check("back at the start after the shower", t.app.player.body.global_position.distance_to(t.app.house.spawn_at) < 0.02)
