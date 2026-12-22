# Run in the PC town at --fixed-fps 72. Let the treatment works fill,
# then follow the same half litre from a real sink to the outfall.
extends Node

const EPS := .00001
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("BACKWATER FAIL ", label)


func run(app: Node) -> void:
	var grid: Node = app.grid
	var home: int = app.index.home
	var bowl: Vessel
	for item: Node in app.house.behaviours:
		if String(item.name).begins_with("tap") and item.get_meta("room").name == "kitchen":
			bowl = item.basins[0]
			break
	check(bowl != null and bowl.water == 0.0 and bowl.drains > 0.0, "open kitchen drain")
	if not failures:
		grid.set_power("treatment", false)
		var start: float = grid.treated_outfall_litres
		var accepted := 0.0
		for i in 1500:
			grid.advance(.2)
			var take: float = grid.sewer(home, 1.6)
			accepted += take
			if take <= EPS:
				break
		grid.advance(1.0)
		check(grid.sewer(home, .1) <= EPS and accepted > grid.TRUNK_LITRES, "full main and stack")
		var before: float = grid.sanitary_accepted_litres
		var logged := WaterDrain.total_drained_litres
		bowl.add(.5)
		await get_tree().create_timer(.5).timeout
		check(absf(bowl.water / bowl.gain - .5) < EPS, "water remains in the bowl")
		check(bowl.backed_up and not bowl._surface_mat.get_shader_parameter("sink"), "no whirlpool in still water")
		check(absf(grid.sanitary_accepted_litres - before) < EPS
				and absf(WaterDrain.total_drained_litres - logged) < EPS
				and WaterDrain.municipal.unaccepted_litres < EPS, "no drain or queue entry for refused water")
		grid.set_power("treatment", true)
		grid.advance(150.0)
		await get_tree().create_timer(6.0).timeout
		grid.advance(15.0)
		check(not bowl.backed_up and bowl.water == 0.0 and absf(WaterDrain.total_drained_litres - logged - .5) < EPS,
				"drain logs the whole bowl once")
		check(absf(grid.sanitary_accepted_litres - before - .5) < EPS
				and absf(grid.treated_outfall_litres - start - accepted - .5) < EPS,
				"the outfall accounts for the backlog and the bowl")
	print("BACKWATER failures=", failures)
	if failures:
		get_tree().quit(1)
		await get_tree().create_timer(10.0).timeout
