# Dry weather: nothing flows on its own, the grid rests, meters turn only
# with use, service windows cap a draw, a flush reaches the treatment outfall
# and the power meter stands still while its block is dark.
extends "res://tests/town/utilities/grid_test.gd"


func _initialize() -> void:
	var grid := make_grid()
	grid.advance(1.0)
	var s: Dictionary = grid.summary()
	check("dry weather moves no water",
			float(s.roof_rain_litres) == 0.0 and float(s.storm_outfall_litres) == 0.0
			and int(s.lots_active) == 0 and int(s.downspouts_flowing) == 0)
	check("an untouched town rests", bool(s.asleep))

	var home: int = grid.index_of("742")
	var school: int = grid.index_of("school")
	var d: float = grid.draw_water(home, 0.05)
	close("a kettle's draw is delivered in full", d, 0.05, 1e-9)
	close("the home water meter turned with it", float(grid.meter(home)["water_litres"]), d, 1e-9)
	var d2: float = grid.draw_water(home, 50.0)
	check("one window caps the 0.6 L/s home service (%.3f L)" % d2, d2 > 0.0 and d2 < 0.08)
	grid.advance(0.2)
	var d3: float = grid.draw_water(home, 50.0)
	close("the next window gives the full home service", d3, 0.12, 1e-9)
	var ds: float = grid.draw_water(school, 50.0)
	close("the school's bigger connection gives more", ds, 0.8, 1e-9)
	check("full pressure at the meter in dry weather", grid.pressure(home) == 1.0)

	var flushed: float = grid.sewer(home, 0.2)
	close("the lateral takes a flush", flushed, 0.2, 1e-9)
	grid.advance(10.0)
	var after: Dictionary = grid.summary()
	close("the flush reaches the treatment outfall", float(after.treated_outfall_litres), flushed, 1e-9)
	close("sanitary water is conserved on the way", float(after.sanitary_accepted_litres),
			float(after.waste_stacks_litres) + float(after.sewer_mains_litres)
			+ float(after.treatment_trunk_litres) + float(after.treated_outfall_litres), 1e-9)

	var e0: float = grid.meter(home)["energy_kwh"]
	grid.advance(600.0)
	var e1: float = grid.meter(home)["energy_kwh"]
	check("the home power meter turns while its block is live (%.3f -> %.3f kWh)" % [e0, e1], e1 > e0)
	var block: String = grid.block_of(home)
	grid.set_power(block, false)
	grid.advance(600.0)
	var e2: float = grid.meter(home)["energy_kwh"]
	close("a dark block's power meters stand still", e2, e1, 1e-9)
	grid.set_power(block, true)
	grid.advance(5.0)
	check("the town sleeps again after the morning routine", bool(grid.summary().asleep))
	finish("dry")
