# A sunny morning can call for water. Empty mains and empty header tanks
# cannot supply it. Check the actual spray, not just the lawn meter.
extends Node


func run(app: Node) -> void:
	var life: Node = app.get_node("Signs of life")
	var grid: Node = app.grid
	app.seasons.choose("clear")
	app.weather.configure("clear", "summer")
	app.house.set_time_of_day("7.5")
	for i in 8:
		await get_tree().process_frame
	life.look_out()
	var spray: Dictionary = life._out.sprinklers
	var start: float = grid.lawn_litres
	life._water()
	var normal: float = grid.lawn_litres - start
	var before: float = spray.paint.get_shader_parameter("present")
	# Set up an exhausted supply. Don't wait for all 1,200 litres per
	# district to be drawn a fraction of a litre at a time.
	grid.reservoir_litres = 0.0
	for block: RefCounted in grid._block_list:
		block.tank_litres = 0.0
	var dry := 0
	for site: int in life._taps:
		if grid.pressure(site) == 0.0:
			dry += 1
	start = grid.lawn_litres
	# Two metering intervals, long enough to finish even a full fade.
	await get_tree().create_timer(life._tap.wait_time * 2.0 + .2).timeout
	var after: float = spray.paint.get_shader_parameter("present")
	var used: float = grid.lawn_litres - start
	print("REVIEW sprinklers dry=", dry, "/", life._taps.size(), " normal L=", normal,
			" dry L=", used, " present=", before, " -> ", after, " visible=", spray.node.visible)
	if normal <= 0.0 or before <= 0.0 or dry != life._taps.size() or used > .00001:
		print("FAIL sprinkler test did not reach the expected water supply states")
	elif not spray.node.is_visible_in_tree() or after == 0.0:
		return
	else:
		print("FAIL lawns still spray with every tap dry and no water delivered")
	get_tree().quit(1)
	await get_tree().process_frame
