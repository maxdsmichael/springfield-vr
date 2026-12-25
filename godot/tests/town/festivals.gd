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


func run(town: Node) -> void:
	await get_tree().process_frame
	var lights: Node = town.festivals
	var original: String = lights.holiday
	var count := 0
	var batches := lights.get_child_count()
	var arch: MultiMesh = lights._greeting.get_node("Arch").multimesh
	var gate: Vector3 = town.lots[town.index.plant].entry + Vector3.BACK * 8.04
	var over := PhysicsRayQueryParameters3D.create(gate+Vector3(0,6,1), gate+Vector3(0,6,-1), Layers.WORLD)
	var through := PhysicsRayQueryParameters3D.create(gate+Vector3(0,1.6,1), gate+Vector3(0,1.6,-1), Layers.WORLD)
	_check(not lights.is_processing() and not lights.is_physics_processing(), "idle costs no ticks")
	_check(town.streets.lamp_mounts.size() > 100, "street lights receive their own mounts")
	_check(lights._wiring.size() > 30, "outlying districts participate")
	lights.set_hour(23)
	for id: String in ["christmas", "hanukkah", "holidays", "halloween", "july4", "none"]:
		lights.set_holiday(id)
		await get_tree().physics_frame
		var greeting := id in ["christmas", "holidays"]
		_check(lights._plant_name.is_visible_in_tree() != greeting and lights._greeting.is_visible_in_tree() == greeting,
				"plant displays one sign for " + id)
		_check(lights._greeting.get_node("Arch").multimesh == arch, "reuse the arch for " + id)
		var space := get_viewport().world_3d.direct_space_state
		var hit := space.intersect_ray(over)
		_check(hit.get("collider") == lights._greeting if greeting else hit.is_empty(), "arch collision for " + id)
		_check(space.intersect_ray(through).is_empty(), "unobstructed entrance for " + id)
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
	lights.set_holiday(original)
	lights.set_hour(town.house.solar_hour)
	print("FESTIVALS ", _checks, " checks, ", _failed, " failures, ", count,
			" fixtures across ", lights._wiring.size(), " circuits")
	if _failed:
		get_tree().quit(1)
