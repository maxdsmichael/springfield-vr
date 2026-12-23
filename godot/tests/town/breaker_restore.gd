# The switch inside a block is independent of the town supply. F8 during
# a lightning cut must still count if the owner immediately picks clear sky.
extends Node


func run(app: Node) -> void:
	var grid: Node = app.grid
	var site: int = app.index.home
	var district: String = grid.block_of(site)
	app.weather.configure("storm", "summer")
	grid.set_power(district, true)
	app.weather.strike(10.0)
	# Power goes block by block. The home block has yet to hear the news.
	var outage: bool = not app.weather.supplied
	var pending: bool = grid.has_power(site)
	grid.set_power(district, false)
	app.weather.configure("clear", "summer")
	for frame in range(grid.blocks().size() + 4):
		await get_tree().physics_frame
	var restored: bool = app.weather.supplied
	var live: bool = grid.has_power(site)
	print("REVIEW breaker ", district, " pending=", pending, " supply=", restored, " breaker requested off, live=", live)
	if not outage or not restored or live:
		print("FAIL the block must stay off after a local cut during the first blackout frame")
		get_tree().quit(1)
		await get_tree().process_frame
