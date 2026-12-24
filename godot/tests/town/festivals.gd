extends Node
## Run on the built town with --run-shot-script res://tests/town/festivals.gd.
var _checks := 0
var _failed := 0


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		push_error("Festival check failed — " + label)


func _count(group: Node3D) -> int:
	var count := 0
	if group.is_visible_in_tree():
		for item: MultiMeshInstance3D in group.get_children():
			count += item.multimesh.instance_count
	return count


func _lit(lights: Node, block: String, on: bool) -> bool:
	if not lights._wiring.has(block):
		return false
	var circuits: PackedFloat32Array = lights._paint.get_shader_parameter("circuits")
	return (circuits[lights._wiring[block]] > .5) == on


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


# How far out the newest ring of light is, and how many are on their way.
func _rings(lights: Node) -> Vector2:
	var reach: Vector4 = lights._paint.get_shader_parameter("ripples")
	var running := 0
	for i in 4:
		running += int(reach[i] > -90.0)
	return Vector2(reach[lights._lane], running)


func _ripples(town: Node, lights: Node) -> void:
	lights.set_holiday("newyear")
	var hall := Vector3(-55, .5, 56)
	lights.ripple(hall)
	lights.ripple(Vector3(6, 0, 11))
	_check(lights._paint.get_shader_parameter("ripple_from") == Vector2(-55, 56), "two ripples at once are one")
	await _frames(72)
	var ring := _rings(lights)
	_check(ring.y == 1 and absf(ring.x - 42.0) < 2.0, "a second takes the light 42 metres down the street")
	get_tree().paused = true
	await _frames(20)
	_check(_rings(lights) == ring, "a ripple waits with a paused town")
	get_tree().paused = false
	var civic: String = town.lots[town.index["C3-s2"]].block
	var before: bool = town.grid.has_power(town.index["C3-s2"])
	town.grid.set_power(civic, false)
	for i in 3:
		lights.ripple(hall)
		await _frames(27)
	_check(_rings(lights).y == 4 and _lit(lights, civic, false), "four ripples leave a dark block's circuit alone")
	town.grid.set_power(civic, before)
	await _frames(300)
	_check(_rings(lights).y == 0 and not lights.is_processing() and
			lights._runs.all(func(run: Tween) -> bool: return not run.is_valid()), "nothing runs after the last ripple")


# The sky at midnight runs once. The ball and the burning roof have to be seen beside it.
func _midnight(town: Node) -> void:
	var shells: MeshInstance3D = preload("res://town/seasons/newyear/shells.gd").new()
	town.add_child(shells)
	shells.build()
	_check(not shells.visible and not shells.is_processing() and not shells.is_physics_processing(),
			"the midnight sky waits unseen")
	_check(shells.length > 45.0 and shells.length < 60.0, "the sky lasts under a minute")
	for moment: Array in [[-.1, false], [0.0, true], [30.0, true], [shells.length - .01, true], [shells.length, false]]:
		shells.show_at(moment[0])
		_check(shells.visible == moment[1], "the midnight sky at %.2f seconds" % moment[0])
	shells.show_at(10.0)
	shells.stop()
	_check(not shells.visible, "the midnight sky can be put away")
	_check(town.festivals._fireworks.material_override.get_shader_parameter("show_clock") == null, "July keeps its loop")
	_sparks(shells)
	shells.queue_free()


# Fly every spark in the mesh as the shader does, and watch it from the stand and from where you arrive.
func _sparks(shells: MeshInstance3D) -> void:
	var stage: Array[Vector3] = []    # the mast, then both edges of the roof
	for i in 10:
		stage.append(Vector3(-55, 13.2 + i, 55.6))
	for i in range(1, 6):
		stage.append(Vector3(-55 - 1.12 * i, 13.2 - .41 * i, 55.8))
		stage.append(Vector3(-55 + 1.12 * i, 13.2 - .41 * i, 55.8))
	var arrays := shells.mesh.surface_get_arrays(0)
	var from: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var way: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tail: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var shot: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var bursts := []
	var ways := {}
	var nearest := INF
	for i in from.size():
		if tail[i] != Vector2(-1, 0):    # one point for each spark, its head
			continue
		if shot[i].y < 0.0:
			bursts.append(shells.RISE - shot[i].x)
			continue
		ways[way[i].snappedf(.001)] = true
		for age: float in [.5, 1.0, 1.5, 2.0]:
			if age > 1.9 + .42 * way[i].y:
				break
			var at := from[i] + way[i] * shot[i].y * (1.0 - exp(-1.75 * age)) + Vector3.DOWN * 3.6 * age * age
			for eye: Vector3 in [Vector3(-57.7, 1.31, 86.15), Vector3(-56.2, 1.31, 87.7)]:
				for mark in stage:
					nearest = minf(nearest, (at - eye).angle_to(mark - eye))
	_check(nearest > deg_to_rad(2), "no spark crosses the ball, the mast or the roof (%.1f degrees)" % rad_to_deg(nearest))
	bursts.sort()
	_check(is_equal_approx(bursts[0], 1.35), "the first shell opens 1.35 seconds after it leaves")
	var closest := INF
	var waits := {}
	for i in range(3, bursts.size()):
		closest = minf(closest, bursts[i] - bursts[i - 3])
		waits[snappedf(bursts[i] - bursts[i - 1], .001)] = true
	_check(closest > 1.0, "never more than three bursts in a second (four take %.2f)" % closest)
	_check(waits.size() > 40 and ways.size() > 1500, "no beat and no spiral shows (%d waits, %d ways out)" % [waits.size(), ways.size()])


func run(town: Node) -> void:
	await get_tree().process_frame
	var lights: Node = town.festivals
	var original: String = lights.holiday
	var count := 0
	var batches := lights.get_child_count()
	_check(not lights.is_processing() and not lights.is_physics_processing(), "idle costs no ticks")
	_check(town.streets.lamp_mounts.size() > 100, "street lights receive their own mounts")
	_check(lights._wiring.size() > 30, "outlying districts participate")
	lights.set_hour(23)
	for id: String in ["christmas", "hanukkah", "holidays", "halloween", "july4", "newyear", "none"]:
		lights.set_holiday(id)
		var total := 0
		for theme: String in lights.THEMES:
			for i in 2:
				var n := _count(lights._sets[theme][i])
				var active: bool = theme == id or (id == "holidays" and theme == ["christmas", "hanukkah"][i])
				_check((n > 0) == active, "%s shows the right homes for %s" % [id, theme])
				total += n
		if id == "christmas":
			count = total
			_check(count > 600, "fixtures across town")
		_check(total == (0 if id == "none" else count), "no duplicates or holes for " + id)
		_check(lights._fireworks.visible == (id == "july4"), "fireworks only on July 4")
		_check(lights.get_child_count() == batches, "switches reuse the boot meshes")
	lights.set_holiday("july4")
	lights.set_hour(13.2)
	_check(not lights._fireworks.visible and lights._paint.get_shader_parameter("evening") == 0.0,
			"bulbs and fireworks off by day")
	_check(not lights._lanterns[0].visible, "lanterns off by day")
	lights.set_hour(18.6)
	_check(lights._fireworks.visible and lights._paint.get_shader_parameter("evening") > .95,
			"bulbs and fireworks start at dusk")
	var block: String = town.lots[town.index.home].block
	var school: String = town.lots[town.index.school].block
	var before: bool = town.grid.has_power(town.index.home)
	town.grid.set_power(block, false)
	_check(_lit(lights, block, false), "breaker cuts even the sets in storage")
	_check(not lights._glow[0].visible, "porch pool darkens with the lights")
	_check(_lit(lights, school, town.grid.has_power(town.index.school)), "school district unaffected")
	town.grid.set_power(block, true)
	_check(_lit(lights, block, true), "lamp colours restored with the circuit")
	_check(lights._glow[0].visible, "porch pool follows the breaker")
	town.grid.set_power(block, before)
	var hall: int = town.index["C3-s2"]
	var civic: String = town.lots[hall].block
	before = town.grid.has_power(hall)
	town.grid.set_power(civic, false)
	_check(not lights._lanterns[0].visible and not lights._glass.visible, "square follows Town Hall breaker")
	town.grid.set_power(civic, true)
	lights.set_holiday("none")
	_check(lights._lanterns[0].visible and lights._glass.visible, "square lit even on ordinary nights")
	_check(not lights._glow[0].visible, "porch spill removed with festival")
	town.grid.set_power(civic, before)
	await _ripples(town, lights)
	_midnight(town)
	lights.set_holiday(original)
	lights.set_hour(town.house.solar_hour)
	print("FESTIVALS ", _checks, " checks, ", _failed, " failures, ", count,
			" fixtures across ", lights._wiring.size(), " circuits")
	if _failed:
		get_tree().quit(1)
