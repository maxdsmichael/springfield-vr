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

	# Every street lamp has its pool at its own glass, a low one beside a park too. The parks light their own (parks.gd).
	var pools: Array = town.accents.get_children().filter(func(n: Node) -> bool: return n is SpotLight3D)
	var globes: PackedVector3Array = town.streets.lamp_globes
	_check(globes.size() > 0 and globes.size() == town.streets.lamp_mounts.size(), "every lamp says where its glass is")
	for globe: Vector3 in globes:
		_check(pools.any(func(p: Node3D) -> bool: return p.visible and p.position.distance_to(globe) < .2), "the lamp at %s is dark at night" % globe)
	var block: String = town.accents._lots[town.nearest_site(globes[0])].block
	var near: Array = pools.filter(func(p: Node3D) -> bool: return p.position.distance_to(globes[0]) < .2)
	town.accents._change(block, false)
	_check(near.all(func(p: Node3D) -> bool: return not p.visible), "a street lamp goes out with its district")
	town.accents._change(block, true)
	town.house.set_time_of_day("day")
	_check(pools.all(func(n: Node3D) -> bool: return not n.visible), "no lamp burns by day")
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

	town.weather.configure("storm", "summer")
	var room_light: float = town.light._rooms[0].ambient_color_energy
	var fill: float = town._env.ambient_light_energy
	town.weather.strike(1500.0)
	_check(sun.visible and sun.light_energy < 1.0, "a flash is a gentle light with a direction")
	_check(town.weather._next_flash > 1.0, "flashes keep apart")
	await get_tree().create_timer(1.2).timeout
	_check(not sun.visible and town.light._rooms[0].ambient_color_energy == room_light
			and is_equal_approx(town._env.ambient_light_energy, fill), "the storm gets its own light back after a flash")
	town.seasons.choose("clear")
	print("DAYLIGHT CHECKS ", checks, " failures ", failures)
	get_tree().quit(1 if failures else 0)
