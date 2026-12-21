# Shutoffs: block breakers and the power_changed signal, pressure sagging on
# a dead pump station as the block tank runs down and recovering when it is
# restored, and a dark treatment works backing the sewers up without losing
# a litre, then clearing the whole backlog when power returns.
extends "res://tests/town/utilities/grid_test.gd"


func _initialize() -> void:
	var grid := make_grid()
	var moes: int = grid.index_of("moes")
	var plant: int = grid.index_of("plant")
	var home: int = grid.index_of("742")
	var flips: Array = []
	grid.power_changed.connect(func(block: String, on: bool) -> void: flips.append([block, on]))

	var moes_block: String = grid.block_of(moes)
	grid.set_power(moes_block, false)
	check("the breaker reports once", flips == [[moes_block, false]])
	grid.set_power(moes_block, false)
	check("repeating the same setting is quiet", flips.size() == 1)
	check("moes is dark, the house is not", not grid.has_power(moes) and grid.has_power(home))
	grid.set_power(moes_block, true)
	check("power back on is reported", flips.size() == 2 and flips[1] == [moes_block, true])

	# Pumps off: a block runs on its elevated tank until that runs down.
	grid.set_power("waterworks", false)
	check("the hill block keeps its own electricity", grid.has_power(plant))
	var first := 0.0
	var last := 0.0
	var got := 0.0
	for i in 1200:
		grid.advance(0.2)
		var d: float = grid.draw_water(plant, 10.0)
		if i == 0:
			first = d
		last = d
		got += d
	check("pressure sags as the tank runs down (%.3f -> %.3f L a window)" % [first, last],
			first > 1.0 and last < first * 0.5)
	check("the sag shows at the meter (pressure %.2f)" % grid.pressure(plant),
			grid.pressure(plant) < 0.5)
	check("no more water came than the tank held (%.1f L)" % got, got <= 1200.0 + 1e-6)
	grid.set_power("waterworks", true)
	grid.advance(600.0)
	var recovered: float = grid.draw_water(plant, 10.0)
	close("mains pressure recovers once the pumps run", recovered, 1.2, 1e-9)

	# Treatment off: the sewers back up, hold everything, and spill nothing.
	grid.set_power("treatment", false)
	var accepted := 0.0
	var stalled := false
	for i in 1400:
		grid.advance(0.2)
		var a: float = grid.sewer(plant, 5.0)
		accepted += a
		if a == 0.0:
			stalled = true
			break
	check("a dead works finally refuses the flow", stalled)
	var s: Dictionary = grid.summary()
	check("nothing was treated while the works were dark", float(s.treated_outfall_litres) == 0.0)
	close("the backlog is all in stacks, mains and the trunk", float(s.sanitary_accepted_litres),
			float(s.waste_stacks_litres) + float(s.sewer_mains_litres)
			+ float(s.treatment_trunk_litres), 1e-6)
	grid.set_power("treatment", true)
	grid.advance(120.0)
	s = grid.summary()
	close("with power restored, the whole backlog is treated",
			float(s.treated_outfall_litres), accepted, 1e-6)
	check("the grid rests after the backlog clears", bool(s.asleep))
	finish("shutoff")
