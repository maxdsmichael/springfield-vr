# Universal drain sink and global water mass-accounting ledger (`WaterDrain`).
#
# Every sink/tub basin drain, garage floor grate, yard storm runoff, wipe, thin-film evaporation
# step, sip drunk (kind "drunk") and dishwasher wash (kind "dishwasher") reports its volume here so future plumbing/sewer systems can hook straight
# into `runoff_accepted` or route between `WaterDrain` endpoints, while acting as clean sinks now.
class_name WaterDrain
extends Node3D

signal runoff_accepted(drain_id: StringName, litres: float, colour: Color, dt: float)

# Optional municipal meter. In a single-room test each endpoint retains its
# original standalone source and drain. The town connects its meter at boot.
static var municipal: Node


static func supply(request: float, site := "home") -> float:
	if request <= 0.0:
		return 0.0
	return municipal.draw(site, request) if is_instance_valid(municipal) else request


# Which storm drain takes the water that runs off out of doors, at `at`. The house by itself has one.
static func storm_at(at: Vector3) -> StringName:
	return municipal.storm_at(at) if is_instance_valid(municipal) else &"yard/storm_runoff"

static var total_drained_litres := 0.0
static var total_evaporated_litres := 0.0
static var total_wiped_litres := 0.0
static var outlets: Array[WaterDrain] = []
static var roof_rain_litres := 0.0     # rain entering the connected gutters
static var caught_rain_litres := 0.0   # rain entering vessels, before any vessel gain
static var window_rain_litres := 0.0   # wind-driven rain blown in through open windows
static var steam_rain_litres := 0.0    # rain on flames, also counted in evaporation
static var soaked_litres := 0.0        # held on surfaces a fire has reached (lib/burn_skin.gd): included in active surface
static var cistern_supply_litres := 0.0   # mains water admitted by the three toilet float valves
static var urinal_supply_litres := 0.0    # metered flush valves, supplied directly from the mains
static var urinal_transit_litres := 0.0   # washing down the porcelain, not yet through a grate
static var roof_transit_litres := 0.0  # still en route to the street, included in falling
static var ledger_by_drain := {}   # StringName -> Dictionary

var drain_id: StringName = &"floor_drain"
var drain_kind: StringName = &"floor_grate"
var open := true
var max_rate_lps := 4.0
var capture_radius := 0.24
var slope_radius := 6.8
var drained_litres := 0.0
var mud_drained := 0.0
var draining_rate := 0.0
var last_liquid_colour := Color("#bfe8fb")


static func reset_ledger() -> void:
	total_drained_litres = 0.0
	total_evaporated_litres = 0.0
	total_wiped_litres = 0.0
	# Tidying the rooms doesn't empty a pipe halfway to the street.
	roof_rain_litres = roof_transit_litres
	caught_rain_litres = 0.0
	window_rain_litres = 0.0
	steam_rain_litres = 0.0
	cistern_supply_litres = 0.0
	urinal_supply_litres = urinal_transit_litres
	ledger_by_drain.clear()


static func _mud_share(colour: Color, kind: StringName) -> float:
	# Roof water goes straight into the pipe. The garage's colour estimate
	# reads even the blue of clean rain as half mud.
	if (kind == &"roof_runoff" or kind == &"sump_pump") and colour.is_equal_approx(Water.COLOUR):
		return 0.0
	return clampf((colour.r - colour.b * 0.52) * 2.2, 0.0, 1.0)


static func record_drain(id: StringName, litres: float, colour := Color("#bfe8fb"), kind: StringName = &"fixture") -> void:
	if litres <= 0.0:
		return
	if is_instance_valid(municipal) and kind not in [&"drunk", &"wipe", &"wiped"]:
		municipal.receive(id, kind, litres)
	_log_drain(id, litres, colour, kind)


# A basin can hold the water a full sewer refuses. Unlike a flush already
# in the pipe, this water has not left the fixture or crossed the meter.
static func drain_basin(id: StringName, litres: float, colour: Color, kind: StringName) -> float:
	if is_instance_valid(municipal):
		litres = municipal.drain_basin(id, litres)
	if litres > 0.0:
		_log_drain(id, litres, colour, kind)
	return litres


static func _log_drain(id: StringName, litres: float, colour: Color, kind: StringName) -> void:
	total_drained_litres += litres
	var mud_l := litres * _mud_share(colour, kind)
	if not ledger_by_drain.has(id):
		ledger_by_drain[id] = {
			"kind": kind,
			"litres": 0.0,
			"mud_litres": 0.0,
			"colour": colour,
		}
	var entry: Dictionary = ledger_by_drain[id]
	var prev_l := float(entry.get("litres", 0.0))
	var after_l := prev_l + litres
	entry["kind"] = kind
	entry["litres"] = after_l
	entry["mud_litres"] = float(entry.get("mud_litres", 0.0)) + mud_l
	var prev_col: Color = entry.get("colour", colour)
	entry["colour"] = prev_col.lerp(colour, clampf(litres / maxf(after_l, 0.0001), 0.0, 1.0))


static func record_evaporation(litres: float) -> void:
	if litres > 0.0:
		total_evaporated_litres += litres


static func record_wiped(litres: float) -> void:
	if litres > 0.0:
		total_wiped_litres += litres


static func summary(tree: SceneTree = null) -> Dictionary:
	var active_surface_l := soaked_litres
	var sump_l := 0.0
	var basement_inlet_l := 0.0
	var active_vessel_l := 0.0
	var frozen_vessel_l := 0.0   # a subset of active_vessel_l, never added again
	var loose_ice_l := 0.0
	var cloth_l := 0.0
	var melting_l := 0.0
	var falling_l := 0.0   # run off an edge or out of a vessel, and not yet carried down by its stream
	if tree != null:
		for sump in tree.get_nodes_in_group("basement_sump"):
			sump_l += sump.stored_litres
			basement_inlet_l += sump.inlet_litres
		active_surface_l += sump_l   # stored here, not yet pumped out
		for linen in tree.get_nodes_in_group("bath_linen"):
			cloth_l += linen.litres
		for node in tree.get_nodes_in_group("loose_ice"):
			loose_ice_l += node.total()
			falling_l += node.drops.total()
			melting_l += node.snow.melting_litres()
		for node in tree.get_nodes_in_group("puddles"):
			if is_instance_valid(node) and "water" in node:
				active_surface_l += maxf(float(node.get("water")), 0.0)
				if node.has_method("falling"):
					falling_l += float(node.falling())
		for node in tree.get_nodes_in_group("vessels"):
			if is_instance_valid(node) and "water" in node:
				var g := float(node.get("gain")) if "gain" in node else 1.0
				active_vessel_l += maxf(float(node.get("water")), 0.0) / maxf(g, 0.001)
				if node is Vessel and node.ice:
					frozen_vessel_l += node.ice.litres
				if node.has_method("falling"):
					falling_l += float(node.falling())   # as its stream will carry them: not divided by gain
	return {
		"active_surface_litres": active_surface_l,
		"sump_litres": sump_l,   # included in active surface
		"soaked_litres": soaked_litres,   # included in active surface
		"basement_inlet_litres": basement_inlet_l,   # included in roof rain
		"active_vessel_litres": active_vessel_l,
		"frozen_vessel_litres": frozen_vessel_l,
		"loose_ice_litres": loose_ice_l,
		"active_cloth_litres": cloth_l,
		"melting_litres": melting_l,
		"falling_litres": falling_l + roof_transit_litres + urinal_transit_litres,
		"urinal_supply_litres": urinal_supply_litres,
		"urinal_transit_litres": urinal_transit_litres,
		"roof_transit_litres": roof_transit_litres,
		"roof_rain_litres": roof_rain_litres,
		"caught_rain_litres": caught_rain_litres,
		"window_rain_litres": window_rain_litres,
		"steam_rain_litres": steam_rain_litres,
		"cistern_supply_litres": cistern_supply_litres,
		"drained_litres": total_drained_litres,
		"evaporated_litres": total_evaporated_litres,
		"wiped_litres": total_wiped_litres,
		"drains": ledger_by_drain.duplicate(true),
	}


func _enter_tree() -> void:
	outlets.append(self)


func _exit_tree() -> void:
	outlets.erase(self)


func _ready() -> void:
	if not is_in_group(&"water_drains"):
		add_to_group(&"water_drains")


func drain_world() -> Vector3:
	return global_position


func capacity_step(dt: float) -> float:
	return max_rate_lps * maxf(dt, 0.001) if open else 0.0


func accept_runoff(litres: float, colour: Color, dt: float) -> float:
	if litres <= 0.0 or not open:
		return 0.0
	var taken := minf(litres, capacity_step(dt))
	if taken <= 0.0:
		return 0.0
	_discharge(taken, colour, dt)
	return taken


# A sump can take water from the slab well before its pump sends it down the line.
func _discharge(taken: float, colour: Color, dt: float) -> void:
	drained_litres += taken
	mud_drained += taken * _mud_share(colour, drain_kind)
	last_liquid_colour = last_liquid_colour.lerp(colour, 0.35)
	draining_rate = taken / maxf(dt, 0.01)
	record_drain(drain_id, taken, colour, drain_kind)
	runoff_accepted.emit(drain_id, taken, colour, dt)
