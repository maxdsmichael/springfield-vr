# One block of the municipal grid: its power feed, its elevated water tank,
# and its two buried mains, sanitary and storm, each a ring of 0.2 s cells so
# water takes two seconds underground, as the house's own street line does.
#
# Powered time folds into an accumulator on each switch, so metering costs
# nothing per step. The sanitary main holds what a full trunk refuses: the
# head cell keeps its water until there is room, and nothing is lost.
class_name UtilityBlock
extends RefCounted

const MAIN_CELLS := 10   # 2.0 s along a buried main

var block_name := ""
var lot_indices: Array[int] = []

# Power.
var power_on := true
var powered_accum_s := 0.0
var powered_since_s := 0.0
var load_kw_sum := 0.0

# Supply: the block's elevated storage, refilled while pumps are live.
var tank_litres := 0.0
var tank_settled_at := 0.0

# Sanitary main, toward the treatment trunk.
var sewer_line := PackedFloat64Array()
var sewer_pos := 0
var sewer_litres := 0.0

# Storm main, toward the river outfall.
var storm_line := PackedFloat64Array()
var storm_pos := 0
var storm_litres := 0.0


func _init() -> void:
	sewer_line.resize(MAIN_CELLS)
	storm_line.resize(MAIN_CELLS)


func fold_power(now: float) -> void:
	if power_on:
		powered_accum_s += now - powered_since_s
	powered_since_s = now


func powered_hours(now: float) -> float:
	var seconds := powered_accum_s
	if power_on:
		seconds += now - powered_since_s
	return seconds / 3600.0


func sewer_in(litres: float) -> void:
	sewer_line[(sewer_pos + MAIN_CELLS - 1) % MAIN_CELLS] += litres
	sewer_litres += litres


func storm_in(litres: float) -> void:
	storm_line[(storm_pos + MAIN_CELLS - 1) % MAIN_CELLS] += litres
	storm_litres += litres


# Advance the storm main one cell. The river takes whatever arrives.
func storm_step() -> float:
	var out := storm_line[storm_pos]
	storm_line[storm_pos] = 0.0
	storm_pos = (storm_pos + 1) % MAIN_CELLS
	storm_litres -= out
	if storm_litres < 1e-9:
		storm_litres = 0.0
		storm_line.fill(0.0)
	return out


# Advance the sanitary main one cell. Only what the trunk has room for leaves;
# the rest holds at the head of the main, conserved.
func sewer_step(trunk_room: float) -> float:
	var out := sewer_line[sewer_pos]
	var moved := minf(out, maxf(trunk_room, 0.0))
	sewer_line[sewer_pos] = 0.0
	sewer_pos = (sewer_pos + 1) % MAIN_CELLS
	sewer_line[sewer_pos] += out - moved
	sewer_litres -= moved
	if sewer_litres < 1e-9:
		sewer_litres = 0.0
		sewer_line.fill(0.0)
	return moved
