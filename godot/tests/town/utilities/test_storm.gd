# A shower over the whole town: the roster, the batched wake-up, the delay
# down the gutters, the tail after the rain stops, the home roof left to the
# house's own WaterDrain, and the storm ledger balancing to the litre.
extends "res://tests/town/utilities/grid_test.gd"


func _initialize() -> void:
	var lots: Array = RosterScript.build()
	check("the roster services the whole town (%d lots)" % lots.size(), lots.size() > 300)
	var ids := {}
	for lot in lots:
		ids[lot["id"]] = true
	check("every lot id is unique", ids.size() == lots.size())
	for id in ["742", "flanders", "milhouse", "kwik", "school", "moes",
			"plant", "plant-office", "mansion"]:
		check("the roster has " + id, ids.has(id))

	var grid := make_grid(lots)
	var home: int = grid.index_of("742")
	var next_door: int = grid.index_of("flanders")
	check("742 and flanders have hookups", home >= 0 and next_door >= 0)

	grid.set_rain(18.0)
	grid.advance(0.2)
	var s: Dictionary = grid.summary()
	check("the first step wakes one batch of roofs, not all (%d)" % int(s.lots_active),
			int(s.lots_active) > 0 and int(s.lots_active) <= 80)
	grid.advance(0.8)
	s = grid.summary()
	check("every roof but 742's is simulated (%d of %d)" % [int(s.lots_active), int(s.lots_total)],
			int(s.lots_active) == int(s.lots_total) - 1)
	check("the gutters delay the shower: nothing at flanders' spout after 1.0 s",
			grid.litres_per_second(next_door) == 0.0)
	grid.advance(3.0)
	var spout: float = grid.litres_per_second(next_door)
	check("flanders' downspout runs near 0.8 L/s (%.3f)" % spout, spout > 0.2 and spout < 1.2)
	check("742's roof is left to the house WaterDrain", grid.litres_per_second(home) == 0.0)

	var taken: float = grid.storm(home, 0.6)
	close("the home kerb inlet takes the reported runoff", taken, 0.6, 1e-9)
	var more: float = grid.storm(home, 10.0)
	check("one 0.2 s window can't swallow a second burst (%.3f L)" % more, more < 0.3)

	s = grid.summary()
	var held: float = float(s.roof_film_litres) + float(s.gutter_litres) \
			+ float(s.storm_ponded_litres) + float(s.storm_mains_litres)
	close("mid-storm, every litre is on a roof, in a pipe or at the outfall",
			float(s.roof_rain_litres) + float(s.storm_injected_litres),
			held + float(s.storm_outfall_litres), 1e-3)

	grid.set_rain(0.0)
	grid.advance(1.0)
	check("the spout tails off after the rain stops", grid.litres_per_second(next_door) > 0.0)
	grid.advance(40.0)
	s = grid.summary()
	check("dry and empty roofs go back to rest",
			int(s.lots_active) == 0 and grid.litres_per_second(next_door) == 0.0)
	close("after the tail, the outfall holds the whole shower",
			float(s.storm_outfall_litres),
			float(s.roof_rain_litres) + float(s.storm_injected_litres), 1e-3)
	check("the grid sleeps once the town is dry", bool(s.asleep))
	finish("storm")
