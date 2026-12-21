# Shared scaffolding for the municipal grid tests. Each test file is its own
# headless program, independent of the house, the player and each other:
#
#   godot --headless --xr-mode off --path godot --script res://tests/town/utilities/test_storm.gd
#
# Time is driven with grid.advance(seconds), whole 0.2 s steps, so every run
# gives the same numbers. The exit code is the number of failed checks.
extends SceneTree

const GridScript := preload("res://town/utilities/grid.gd")
const RosterScript := preload("res://tests/town/utilities/town_lots.gd")

var checks := 0
var failures := 0


func check(what: String, ok: bool) -> void:
	checks += 1
	if ok:
		print("  ok  ", what)
	else:
		failures += 1
		printerr("FAIL  ", what)


# Close enough for ledgers summed over thousands of steps.
func close(what: String, a: float, b: float, tol := 1e-4) -> void:
	check("%s (%.6f vs %.6f)" % [what, a, b], absf(a - b) <= tol + absf(b) * 1e-5)


func make_grid(lots: Array = []) -> Node:
	if lots.is_empty():
		lots = RosterScript.build()
	var grid: Node = GridScript.new()
	root.add_child(grid)
	grid.setup(null, lots)
	return grid


func finish(test_name: String) -> void:
	print("%s: %d checks, %d failures" % [test_name, checks, failures])
	quit(1 if failures > 0 else 0)
