# A sunny morning can call for water. Empty mains and empty header tanks
# cannot supply it. Check the actual spray, not just the lawn meter.
extends Node


func run(app: Node) -> void:
	var life: Node = app.get_node("Signs of life")
	var grid: Node = app.grid
	app.seasons.choose("clear")
	app.weather.configure("clear", "summer")
	# Another fixture has taken one connection's entire service window.
	# The pressure is good, but that head must start dry.
	app.house.set_time_of_day("day")
	life.look_out()
	await get_tree().create_timer(grid.STEP + .05).timeout
	var busy: int = life._taps[0]
	var taken: float = grid.draw_water(busy, .5)
	var opening: float = grid.lawn_litres
	app.house.set_time_of_day("7.5")
	life.look_out()
	for i in 8:
		await get_tree().process_frame
	life.look_out()
	var spray: Dictionary = life._out.sprinklers
	var heads: PackedVector2Array = spray.paint.get_shader_parameter("delivery")
	var primed: float = grid.lawn_litres - opening
	print("REVIEW sprinklers opening L=", primed, " busy tap L=", taken, " share=", heads[0].y)
	if taken <= 0.0 or grid.pressure(busy) != 1.0 or heads[0].y != 0.0 or primed <= 0.0:
		print("FAIL a busy tap cannot prime its sprinkler, but the other heads must get water")
		get_tree().quit(1)
		await get_tree().process_frame
		return
	await get_tree().create_timer(grid.STEP + .05).timeout
	var start: float = grid.lawn_litres
	life._water()
	var normal: float = grid.lawn_litres - start
	# Save the scalar now. The same packed array is updated at the next reading.
	var recovered: float = spray.paint.get_shader_parameter("delivery")[0].y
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
	var stopped := 0
	heads = spray.paint.get_shader_parameter("delivery")
	for i in life._taps.size():
		if heads[i].y == 0.0:
			stopped += 1
	print("REVIEW sprinklers dry=", dry, "/", life._taps.size(), " stopped=", stopped,
			" normal L=", normal, " restored share=", recovered,
			" dry L=", used, " present=", before, " -> ", after, " visible=", spray.node.visible)
	if normal <= 0.0 or recovered != 1.0 or before <= 0.0 or dry != life._taps.size() \
			or stopped != dry or used > .00001:
		print("FAIL sprinkler test did not reach the expected water supply states")
	elif spray.node.is_visible_in_tree() and after != 0.0:
		print("FAIL lawns still spray with every tap dry and no water delivered")
	elif await _refill(life, grid, spray):
		return
	else:
		print("FAIL only the refilled district should resume spraying, at the delivered share")
	get_tree().quit(1)
	await get_tree().process_frame


# Give just one district half a tank. A weather update must not restart the
# dry lawns, and the normal timer must bring the other heads back by itself.
func _refill(life: Node, grid: Node, spray: Dictionary) -> bool:
	life.look_out()
	if spray.amount != 0.0 or life._tap.is_stopped():
		return false
	var district: String = grid.block_of(life._taps[0])
	var block: RefCounted = grid._blocks[district]
	var start: float = grid.lawn_litres
	block.tank_litres = grid.TANK_LITRES * .5
	var stored: float = block.tank_litres
	await get_tree().create_timer(life._tap.wait_time + 1.0).timeout
	var delivery: PackedVector2Array = spray.paint.get_shader_parameter("delivery")
	var wet := 0
	for i in life._taps.size():
		if grid.block_of(life._taps[i]) == district:
			wet += 1
			if absf(delivery[i].y - .5) > .005:
				return false
		elif delivery[i].y != 0.0:
			return false
	var used: float = grid.lawn_litres - start
	print("REVIEW sprinklers restored=", wet, "/", life._taps.size(), " share=", delivery[0].y,
			" delivered L=", used, " tank loss L=", stored - block.tank_litres)
	return wet > 0 and wet < life._taps.size() and spray.node.is_visible_in_tree() \
			and used > 0.0 and absf(stored - block.tank_litres - used) < .00001
