# Conservation under the worst mix: a violent storm with the treatment works
# dark, the pumps dead and a whole block switched off, with draws, flushes and
# the home's reported runoff all running at once. Every ledger must balance
# mid-storm, and after recovery every litre must come out where it belongs.
extends "res://tests/town/utilities/grid_test.gd"


func _initialize() -> void:
	var grid := make_grid()
	var s0: Dictionary = grid.summary()
	var supply0: float = float(s0.reservoir_litres) + float(s0.block_tanks_litres)
	var kwik: int = grid.index_of("kwik")
	var school: int = grid.index_of("school")
	var home: int = grid.index_of("742")

	grid.set_power("treatment", false)
	grid.set_power(grid.block_of(school), false)
	grid.set_power("waterworks", false)
	grid.set_rain(160.0)
	for i in 300:
		grid.advance(0.2)
		grid.draw_water(kwik, 2.0)
		grid.draw_water(school, 2.0)
		grid.sewer(kwik, 1.0)
		grid.storm(home, 2.0)   # the house WaterDrain reporting its gutters

	var s: Dictionary = grid.summary()
	check("the plant's huge roof overwhelms its kerb inlet (%.0f L ponded)" % float(s.storm_ponded_litres),
			float(s.storm_ponded_litres) > 100.0)
	check("a dark block still sheds its roof water", grid.litres_per_second(school) > 0.0)
	close("storm water: fallen + injected = held + passed",
			float(s.roof_rain_litres) + float(s.storm_injected_litres),
			float(s.roof_film_litres) + float(s.gutter_litres) + float(s.storm_ponded_litres)
			+ float(s.storm_mains_litres) + float(s.storm_outfall_litres), 1e-2)
	close("sanitary water: accepted = stored + treated", float(s.sanitary_accepted_litres),
			float(s.waste_stacks_litres) + float(s.sewer_mains_litres)
			+ float(s.treatment_trunk_litres) + float(s.treated_outfall_litres), 1e-3)
	close("supply water: sources = stores + meters", supply0 + float(s.catchment_in_litres),
			float(s.reservoir_litres) + float(s.block_tanks_litres)
			+ float(s.water_delivered_litres), 1e-2)
	check("no treatment ran without power", float(s.treated_outfall_litres) == 0.0)

	grid.set_rain(0.0)
	grid.set_power("treatment", true)
	grid.set_power(grid.block_of(school), true)
	grid.set_power("waterworks", true)
	grid.advance(900.0)
	s = grid.summary()
	close("every storm litre reaches the outfall in the end", float(s.storm_outfall_litres),
			float(s.roof_rain_litres) + float(s.storm_injected_litres), 1e-2)
	close("every sanitary litre is treated in the end",
			float(s.treated_outfall_litres), float(s.sanitary_accepted_litres), 1e-3)
	check("pipes, ponds, film and stacks all empty",
			float(s.roof_film_litres) == 0.0 and float(s.gutter_litres) == 0.0
			and float(s.storm_ponded_litres) < 1e-6 and float(s.waste_stacks_litres) == 0.0
			and float(s.sewer_mains_litres) < 1e-6 and float(s.treatment_trunk_litres) < 1e-6)
	close("the meters kept the supply ledger", supply0 + float(s.catchment_in_litres),
			float(s.reservoir_litres) + float(s.block_tanks_litres)
			+ float(s.water_delivered_litres), 1e-2)
	check("the whole town sleeps when the storm is spent", bool(s.asleep))
	finish("conservation")
