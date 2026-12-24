extends Node
## The colour script (godot/town/sky/daylight.gd) at every hour and in every weather. Numbers only, no pictures.

var checks := 0
var failures := 0


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", what)


func _fill(town: Node, side: String) -> float:
	var light: Vector3 = town.light._paint.get_shader_parameter(side)
	return light.dot(Vector3(.2126, .7152, .0722))


func run(town: Node) -> void:
	var sun: DirectionalLight3D = town.sun
	town.seasons.choose("clear")
	var last := Vector3.ZERO
	var before := 0.0
	var turn := 0.0
	var step := 0.0
	var dim := INF
	for i in 24 * 20 + 1:
		town._daylight(fmod(i * .05, 24.0))
		var way := sun.global_basis.z
		var glow := sun.light_energy if sun.visible else 0.0
		if glow > .05 and before > .05:
			turn = maxf(turn, rad_to_deg(way.angle_to(last)))
		if i > 0:
			step = maxf(step, absf(glow - before))
		last = way
		before = glow
		dim = minf(dim, _fill(town, "beside"))
	_check(turn < 3.0, "the key light jumps %.1f degrees in three minutes" % turn)
	_check(step < .12, "the key light's strength jumps by %.2f" % step)
	_check(dim > .12, "an hour is too dark in the shade: %.3f" % dim)
	town.house.set_time_of_day("night")
	var moon: Vector3 = town.light._paint.get_shader_parameter("glow")
	_check(not sun.visible and moon.z > .1 and moon.z > moon.x, "the moon lights one side in blue, without a shadow map")

	# Every lamp has its pool at its own glass, a low one beside a park and a lantern in a park too.
	var pools: Array = town.accents.get_children().filter(func(n: Node) -> bool: return n is SpotLight3D)
	var parks: Node = town.get_node("Parks")
	var lanterns: PackedVector3Array = parks.lanterns
	pools.append_array(parks.get_children().filter(func(n: Node) -> bool: return n is OmniLight3D))
	_check(lanterns.size() > 0 and town.streets.lamp_globes.size() == town.streets.lamp_mounts.size(), "every lamp says where its glass is")
	for globe: Vector3 in town.streets.lamp_globes + lanterns:
		_check(pools.any(func(p: Node3D) -> bool: return p.visible and p.position.distance_to(globe) < .2), "the lamp at %s is dark at night" % globe)
	# Both the emissive glass and its pool must lose power in the same park.
	var decor := preload("res://town/parks/lively.gd").material()
	var district: String = parks._blocks[0]
	var near := pools.filter(func(n: Node3D) -> bool: return n.position.distance_to(lanterns[0]) < .2)
	_check(near.size() == 1 and decor.get_shader_parameter("lit").x == 1.0, "one lamp at the glowing park glass")
	town.grid.set_power(district, false)
	_check(near.all(func(n: Node3D) -> bool: return not n.visible) and decor.get_shader_parameter("lit").x == 0.0,
			"both the park glass and the lamp go out with the district")
	town.grid.set_power(district, true)
	# Every shop has its own minute in the evening, and all are open at night.
	var shops: Array = town.shells.lights.spills
	var open := func(hour: float) -> int: return shops.filter(func(shop: Array) -> bool: return town.shells.lights.porch(hour, shop[3])).size()
	_check(open.call(17.1) == 0 and open.call(17.65) > 0 and open.call(17.65) < shops.size(), "the shops light up one by one")
	_check(open.call(18.2) == shops.size() and open.call(3.0) == shops.size() and open.call(7.0) == 0, "and burn all night")
	# Whatever lights a park, its reflections in the wet walks hang on the same district.
	for glass in lanterns:
		var park: Array = parks.PARKS.reduce(func(a: Array, b: Array) -> Array:
			return a if Vector2(a[1] - glass.x, a[2] - glass.z).length() < Vector2(b[1] - glass.x, b[2] - glass.z).length() else b)
		var site: int = town.landscape._feeds[town.landscape._lamps.find(glass)]
		_check(town.lots[site].block == parks._blocks[parks.PARKS.find(park)], "the reflection of the lamp at %s hangs on %s" % [glass, town.lots[site].block])
	# And so must a lamp in a street, with its light on the ground and its reflection in a puddle.
	var globes: PackedVector3Array = town.streets.lamp_globes
	var block: String = town.lots[town.streets.lamp_sites[0]].block
	near = pools.filter(func(p: Node3D) -> bool: return p.position.distance_to(globes[0]) < .2)
	var glows := func(on: bool) -> bool: return town.streets._glass[block].all(func(glass: Array) -> bool:
		return (glass[0].surface_get_material(glass[1]).emission_energy_multiplier > 0.0) == on)
	var mirrored := func() -> bool:
		town.landscape._lamps_at = Vector3.INF
		town.landscape.lamps_near(globes[0])
		var lamps: PackedVector4Array = town.landscape._told.wet_lamps
		return Array(lamps).any(func(lamp: Vector4) -> bool: return lamp.w > 0.0 and Vector3(lamp.x, lamp.y, lamp.z).distance_to(globes[0]) < .2)
	_check(near.size() > 0 and glows.call(true) and mirrored.call(), "a street lamp shines")
	town.grid.set_power(block, false)
	_check(near.all(func(p: Node3D) -> bool: return not p.visible), "a street lamp goes out with its district")
	_check(glows.call(false), "its glass goes dark")
	_check(not mirrored.call(), "nothing shines in a puddle without power")
	town.grid.set_power(block, true)
	_check(glows.call(true), "the glass is lit again")
	town.house.set_time_of_day("day")
	_check(pools.all(func(n: Node3D) -> bool: return not n.visible) and decor.get_shader_parameter("lit") == Vector4.ZERO,
			"all glass and lamps are off by day")
	town.house.set_time_of_day("night")

	for weather: Array in [["storm", "summer"], ["hurricane", "summer"], ["rain", "autumn"], ["blizzard", "winter"]]:
		town.weather.configure(weather[0], weather[1])
		_check(_fill(town, "beside") > .12 and _fill(town, "above") > .12, "%s night is black" % weather[0])
		_check(not sun.visible, "no shadow is drawn under the clouds of a " + weather[0])

	# Every room you can walk into has its own light.
	var boxes: Array[AABB] = []
	for probe: ReflectionProbe in town.light._rooms:
		boxes.append(AABB(probe.global_position - probe.size * .5, probe.size))
	for room: String in town.house.view.rooms:
		if not town.house._yards.has(room):
			var middle: Vector3 = town.house.view.rooms[room].get_center()
			_check(boxes.any(func(b: AABB) -> bool: return b.has_point(middle)), room + " fills with the light of the sky")
	# And none of it shows on a wall outside. Those of 742 are thicker.
	for lot: Dictionary in town.lots:
		if lot.special and lot.id != "home":
			var walls := (lot.rect as Rect2).grow(.058)
			for b in boxes:
				var over := Rect2(b.position.x, b.position.z, b.size.x, b.size.z)
				_check(not lot.rect.has_point(over.get_center()) or walls.encloses(over), "indoor light shows on the outer wall of " + lot.id)

	town.weather.configure("storm", "summer")
	var room_light: float = town.light._rooms[0].ambient_color_energy
	var fill: float = town._env.ambient_light_energy
	town.weather.strike(1500.0)
	_check(sun.visible and sun.light_energy < 1.0, "a flash is a gentle light with a direction")
	_check(town.weather._next_flash > 1.0, "flashes keep apart")
	await get_tree().create_timer(1.2).timeout
	_check(not sun.visible and town.light._rooms[0].ambient_color_energy == room_light
			and is_equal_approx(town._env.ambient_light_energy, fill), "the storm gets its own light back after a flash")
	# The weather lays a tint on the ambient colour and takes it away again. Nothing may be left over.
	town.seasons.choose("clear")
	var tint: Color = town._env.ambient_light_color
	for round in 3:
		for mode: String in ["storm", "clear", "rain", "clear"]:
			town.seasons.forecast("summer", mode)
			await get_tree().create_timer(.4).timeout
	town.seasons.choose("clear")
	_check(town._env.ambient_light_color.is_equal_approx(tint), "four changes of weather turn %s into %s" % [tint, town._env.ambient_light_color])
	print("DAYLIGHT CHECKS ", checks, " failures ", failures)
	get_tree().quit(1 if failures else 0)
