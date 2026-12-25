extends Node
## The ground lags the sky (godot/town/weather). A hand-made change eases, a chosen scene is there at
## once, the clock stops when nothing changes, and the rain is heard far from number 742.

const GroundState := preload("res://town/weather/ground_state.gd")

var checks := 0
var failures := 0


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", what)


# The deepest puddle on a strip of the street in front of number 742.
func _deepest(town: Node, from: float, to: float) -> float:
	var most := 0.0
	for x in range(-30, 60):     # clear of the crossing at x = -22
		var z := from
		while z <= to:
			var at := Vector3(x * .5, 0, z)
			at.y = town.terrain.G + town.terrain.ground(at.x, z)
			most = maxf(most, town.landscape.puddle_at(at))
			z += .2
	return most


# The wind decides which walls the rain soaks.
func _walls() -> void:
	var sky := GroundState.new()
	sky.aim("summer", "storm", 1.0)
	for i in 30:
		sky.advance(1.0, Vector2(3.5, 0))     # out of the west
	_check(sky.soak.y > .5 and sky.soak.x == 0.0 and sky.soak.z == 0.0, "a west wind soaks the west walls and no others")
	var west := sky.soak.y
	var first := sky.spell
	for i in 30:
		sky.advance(1.0, Vector2(0, -3.5))
	_check(sky.soak.z > .5 and sky.soak.y < west, "it turns south: the south walls get it, and the west ones begin to dry")
	_check(sky.spell == first, "the drips keep their places for as long as it rains")
	var drizzle := GroundState.new()
	drizzle.aim("summer", "rain", 1.0)
	for i in 30:
		drizzle.advance(1.0, Vector2(1.5, 0))
	_check(drizzle.soak.y > 0.0 and drizzle.soak.y < west * .5, "a light rain wets a wall far less")
	sky.aim("summer", "clear", 0.0)
	for i in 300:
		sky.advance(1.0)
	_check(sky.wet == 0.0, "the walls dry off")
	sky.aim("summer", "storm", 1.0)
	sky.advance(1.0)
	_check(sky.spell != first and sky.soak == Vector4.ZERO, "the next storm draws other drips")


func _switched(town: Node) -> void:
	await get_tree().physics_frame
	while not town.grid._switching.is_empty():
		await get_tree().physics_frame


func run(town: Node) -> void:
	var land: Node = town.landscape
	var ground: RefCounted = land.ground
	town.house.set_time_of_day("day")
	town.seasons.choose("clear")
	_check(ground.settled() and ground.wet == 0.0, "a chosen clear day is dry at once")
	_check(_deepest(town, 14.2, 19.7) == 0.0, "no puddle on a dry day")
	# A paint from another builder, appended long after the start.
	var late := ShaderMaterial.new()
	late.shader = land.OUTDOORS
	land.painted.append(late)

	town.seasons.forecast("summer", "storm")
	_check(ground.wet < .2 and ground.pool < .2, "a storm by hand starts on dry streets")
	land.pass_time(6.0)
	var early: float = ground.pool
	_check(ground.wet > .1 and ground.wet < .9, "the street is part wet after six seconds")
	for i in 90:
		land.pass_time(1.0)
	_check(ground.settled() and ground.wet == 1.0 and ground.pool > early, "the storm settles soaked")
	_check(land.asphalt.get_shader_parameter("wet") == 1.0, "the street paint follows")
	for key: String in ["rain", "wet", "pool", "snow", "slush", "soak", "spell", "blobs", "basins", "sky_low", "shade", "lamps", "lamp_uv", "wet_lamps", "field"]:
		_check(late.get_shader_parameter(key) != null and late.get_shader_parameter(key) == land.asphalt.get_shader_parameter(key),
				"a painted paint follows too: " + key)
	_check(_deepest(town, 14.2, 19.7) > .3, "puddles on Evergreen Terrace")
	_check(_deepest(town, 13.5, 13.9) == 0.0 and _deepest(town, 20.05, 20.45) == 0.0, "none on the gutter pans")
	var corners := 0.0
	for x: float in town.terrain.xs:
		for z: float in town.terrain.zs:
			for off: Vector2 in [Vector2(4.4, 4.4), Vector2(-5, 5), Vector2(5.6, -4.6), Vector2(-4.8, -5.6)]:
				var at := Vector3(x + off.x, 0, z + off.y)
				at.y = town.terrain.G + town.terrain.ground(at.x, at.z)
				corners = maxf(corners, land.puddle_at(at))
	_check(corners == 0.0, "a corner drains down its ramps")
	var ponds := PackedStringArray()
	for x: float in town.terrain.xs:
		for z: float in town.terrain.zs:
			var most := 0.0
			for i in 169:     # the middle three metres
				var at := Vector3(x - 1.5 + .25 * (i % 13), 0, z - 1.5 + .25 * (i / 13))
				at.y = town.terrain.G + town.terrain.ground(at.x, at.z)
				most = maxf(most, land.puddle_at(at))
			if most > 0.0:
				ponds.append("(%d, %d) %.2f" % [x, z, most])
	_check(ponds.is_empty(), "the middle of a crossing is the crown of two roads: water at %s" % [ponds])
	_check(land.puddle_at(Vector3(5, 2.0, 17)) == 0.0, "and none in the air")
	_check(is_equal_approx(town.house.overcast, 1.0), "the sky has closed in")

	# The country beyond the town reads the outermost cells of the puddle map.
	var map: Image = land._hollows
	var last := map.get_size() - Vector2i.ONE
	var steep := 0.0
	var deep := 0.0
	for y in range(1, last.y):
		for pair: Array in [[0, 1], [last.x, last.x - 1]]:
			steep = maxf(steep, absf(map.get_pixel(pair[0], y).g - map.get_pixel(pair[1], y).g))
			deep = maxf(deep, map.get_pixel(pair[0], y).r)
	for x in range(1, last.x):
		for pair: Array in [[0, 1], [last.y, last.y - 1]]:
			steep = maxf(steep, absf(map.get_pixel(x, pair[0]).g - map.get_pixel(x, pair[1]).g))
			deep = maxf(deep, map.get_pixel(x, pair[0]).r)
	_check(steep < .06 and deep == 0.0, "the edge of the puddle map is like the land beside it: %.3f, %.3f" % [steep, deep])
	for pad: Rect2 in town.get_node("Gardens").pads:
		var mid: Vector2 = pad.get_center() - town.terrain.LIMITS.position + Vector2.ONE
		_check(land._look_up(land._slabs, mid, false) > .9, "the puddle map knows the pad at %s" % pad)

	town.seasons.forecast("summer", "clear")
	for i in 60:
		land.pass_time(1.0)
	_check(ground.rain == 0.0 and ground.wet > .4 and ground.pool > .4, "a minute after the rain puddles stand")
	for i in 400:
		land.pass_time(1.0)
	_check(ground.settled() and ground.pool == 0.0, "the town dries out")
	_walls()
	await get_tree().create_timer(.4).timeout
	_check(land._clock.is_stopped(), "the clock stops when nothing changes")
	_check(land._glazing.next_pass == null, "no beads on dry windows")

	# Snow lies as fast as it falls (lib/climate): a centimetre in an hour of the air's time, which is
	# three minutes here. It stays when the sky clears in frost, and thaws when mild air comes.
	# Snow on soil that is still warm from summer loses a little from below, even in frost.
	town.seasons.forecast("winter", "snow")
	land.pass_time(10.0)
	_check(ground.snow == 0.0 and ground.flakes == 1.0, "the first flakes do not whiten the town")
	land.pass_time(530.0)      # three hours of the air's time. The ground was summer's, and melts the first of it.
	_check(ground.snow > .1 and ground.snow < .5, "snow gathers: %.2f" % ground.snow)
	var lay: float = ground.snow
	town.seasons.forecast("winter", "clear")
	land.pass_time(60.0)
	_check(ground.snow > lay * .7, "it stays when the sky clears in frost: %.2f of %.2f" % [ground.snow, lay])
	town.seasons.forecast("spring", "clear")
	land.pass_time(30.0)
	_check(ground.slush > 0.0 and ground.wet > 0.0, "thawing snow is slush on wet ground")

	# The sky is told of the new weather before the ground reports to it.
	var sky: ShaderMaterial = town.squalls._sky
	town.seasons.choose("winter")
	_check(sky.get_shader_parameter("snow_air") > .3 and sky.get_shader_parameter("closed") > .5, "a snowy sky is pale at once")
	town.seasons.choose("clear")
	_check(sky.get_shader_parameter("snow_air") == 0.0 and sky.get_shader_parameter("closed") == 0.0, "a clear sky is blue at once")

	# A season chosen while the sky still clears keeps the clear sky as its aim.
	town.seasons.forecast("summer", "storm")
	land.pass_time(60.0)
	town.seasons.forecast("summer", "clear")
	land.pass_time(1.0)
	town.seasons.forecast("autumn", "clear")
	land.pass_time(60.0)
	_check(town.house.overcast == 0.0, "the sky clears after a quick change of season: %.2f" % town.house.overcast)

	# Rain thins out over a few seconds, and a picked scene has none.
	town.seasons.forecast("summer", "storm")
	land.pass_time(60.0)
	var thick: float = town._env.fog_density
	town.seasons.forecast("summer", "clear")
	_check(town.weather.fall.visible and is_equal_approx(town._env.fog_density, thick), "the last drops still fall")
	town.seasons.choose("clear")
	_check(not town.weather.fall.visible and is_equal_approx(town._env.fog_density, town.squalls._clear), "and none on a clear day that was picked")
	_check(town.grid.streets.flows.count(0.0) == town.grid.streets.flows.size(), "whose gutters are dry")

	# Melting snow runs off through the gutters. Every litre of it is in the ledger.
	town.seasons.choose("winter")
	town.seasons.forecast("spring", "clear")
	land.pass_time(30.0)
	_check(town.weather.melt > 0.0, "the snow melts in mild air")
	var gauges: Array = town.house.behaviours.filter(func(b: Object) -> bool: return b.get_script().resource_path.ends_with("storm_gauge.gd"))
	for gauge: Node3D in gauges:
		gauge._sample()
	_check(gauges.size() == 2 and gauges.all(func(g: Node3D) -> bool: return is_equal_approx(g._rain.rotation.z, g.SWEEP)),
			"the rain gauges stay at zero under a clear sky")
	town.grid.advance(60.0)
	_check(town.grid.flowing() and town.grid.summary().street_gutter_litres > 100.0, "meltwater in the gutters")
	land.pass_time(900.0)
	_check(town.weather.melt == 0.0 and ground.snow == 0.0, "until it is all gone")
	town.grid.drain()
	var s: Dictionary = town.grid.summary()
	var came: float = s.street_rain_litres + s.street_spout_litres
	_check(absf(came - s.street_drained_litres) < came * 1e-6 and s.street_gutter_litres + s.street_film_litres + s.street_ponded_litres == 0.0,
			"no litre is lost: %.3f in, %.3f out" % [came, s.street_drained_litres])

	# Lightning darkens the whole town, and the blocks come back.
	town.house.set_time_of_day("night")
	town.weather._supply(false)
	await _switched(town)
	_check(town.lamps == 0.0 and town.grid.summary().blocks_dark == town.grid.blocks().size(), "every block is dark")
	var block: String = town.lots[town.index.moes].block
	town.grid.set_power(block, true)
	_check(town.grid.summary().blocks_dark == town.grid.blocks().size(), "a breaker brings no power to a dead town")
	town.grid.set_power(block, false)
	town.weather._supply(true)
	await _switched(town)
	_check(town.lamps == 1.0 and town.grid.summary().blocks_dark == 1, "all light again, but for the breaker that is off")
	# One district leaves the map of the lamps and comes back, and the rest of it is as it was.
	town.grid.set_power(block, true)
	land._bake_lamps()
	var pools: PackedByteArray = land._glow.get_data()
	town.grid.set_power(block, false)
	land._bake_lamps()
	_check(land._glow.get_data() != pools, "the pools of that block are gone")
	town.grid.set_power(block, true)
	land._bake_lamps()
	_check(land._glow.get_data() == pools, "and back, to the last texel")
	town.house.set_time_of_day("day")

	# A film that starts on a half-dry street gives it back, and it goes on drying.
	town.seasons.forecast("summer", "rain")
	land.pass_time(5.0)
	var left: Array = ground.keep()
	land.hold(true)
	_check(ground.settled(), "the film shows finished weather")
	land._clock.stop()
	land.hold(false)
	_check(ground.keep() == left and not land._clock.is_stopped(), "the street goes on from where it was")

	# The town's light can be set again in the middle of a flash without staying dark after it.
	town.seasons.choose("clear")
	town.weather._set_light(0.0)
	var lit: float = town._env.ambient_light_energy
	town.weather._set_light(1.0)
	town._daylight(town.house.solar_hour)
	town.weather._set_light(0.0)
	_check(is_equal_approx(town._env.ambient_light_energy, lit), "a flash leaves the light as it was")

	# The bed of rain has to reach every street, not only the yard it was recorded for.
	for spot: Vector2 in [Vector2(-34, 92), Vector2(-160, 176), Vector2(150, 60)]:
		town.seasons.choose("clear")
		town.weather.configure("storm", "summer")
		town.player.spawn(Vector3(spot.x, town.roads.floor + town.terrain.height(spot.x, spot.y), spot.y), 0.0)
		for i in 90:
			await get_tree().process_frame
		var walls: Node = town.house.walls
		var bus: int = AudioServer.get_bus_index(walls.yard_bus)
		_check(walls.outside(), "open air at %s" % spot)
		_check(AudioServer.get_bus_volume_db(bus) > -6.0, "rain is heard at %s: %.1f dB" % [spot, AudioServer.get_bus_volume_db(bus)])
	town.seasons.choose("clear")
	print("WETNESS CHECKS ", checks, " failures ", failures)
	get_tree().quit(1 if failures else 0)
