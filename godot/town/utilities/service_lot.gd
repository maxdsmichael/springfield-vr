# One serviced building on the municipal grid: its hookup sizes, its meters,
# and the water that is its own for the moment (the wet film on its roof, the
# run down its gutter and downpipe, the pond at its kerb inlet, the waste held
# in its own stack when the block main is full).
#
# The gutter is a ring of 0.2 s cells: five for the eaves and three for the
# downpipe, the same journey the house's own gutters take in lib/rain_runoff.gd.
class_name UtilityLot
extends RefCounted

const GUTTER_CELLS := 8   # 1.6 s from the eaves to the kerb

var id := ""
var block := ""
var kind := "house"
var special := false
var roof_area := 0.0      # m^2
var rect := Rect2()       # plan metres: position x east, position y south (Godot z)
var outlet := Vector3.ZERO   # the downspout mouth, world metres
var entry := Vector3.ZERO    # the service door, world metres
var index := -1
var last_depth := 0.0
var simulate_roof := true    # false only for the home, 742

# Hookup sizes, set from the kind table in grid.gd.
var service_lps := 0.6            # supply connection
var lateral_lps := 1.4            # sanitary lateral
var stack_capacity_litres := 70.0 # the building's own waste stack
var inlet_lps := 4.0              # kerb storm inlet
var load_kw := 0.9                # electrical load while its block is live

# Meters.
var water_meter_litres := 0.0
var sanitary_meter_litres := 0.0

# Live water.
var active := false
var film_litres := 0.0
var line := PackedFloat64Array()  # the gutter ring
var line_pos := 0
var line_litres := 0.0
var spout_lps := 0.0              # latest downspout flow, for visuals
var ponded_litres := 0.0          # refused at the kerb, waiting
var stack_litres := 0.0           # sanitary backlog held on the lot

# Per-0.2 s-window caps, shared between calls and the step itself.
var window := -1
var draw_used := 0.0
var sewer_used := 0.0
var inlet_used := 0.0


func _init() -> void:
	line.resize(GUTTER_CELLS)


func roll_window(tick: int) -> void:
	if tick != window:
		window = tick
		draw_used = 0.0
		sewer_used = 0.0
		inlet_used = 0.0


# Water entering at the eaves end of the gutter ring.
func gutter_in(litres: float) -> void:
	if litres <= 0.0:
		return
	line[(line_pos + GUTTER_CELLS - 1) % GUTTER_CELLS] += litres
	line_litres += litres


# Water leaving the downpipe this step.
func gutter_out() -> float:
	var out := line[line_pos]
	line[line_pos] = 0.0
	line_pos = (line_pos + 1) % GUTTER_CELLS
	line_litres -= out
	if line_litres < 1e-9:
		line_litres = 0.0
		line.fill(0.0)
	return out
