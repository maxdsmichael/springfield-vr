# The town's municipal grid: water supply, sanitary sewer, storm drains and
# block power, with one hookup and one set of meters per building.
#
# The PC scene registers its actual street plan once with setup(app, lots).
#   - the weather calls `set_rain(mm_per_hour)` (0 is dry);
#   - visuals read `litres_per_second(index)` for each downspout;
#   - the house's own roof is never simulated here: the
#     existing WaterDrain gutter solver reports it through `storm(index, l)`;
#   - fixtures call `draw_water`, `sewer` and `storm`, which return what the
#     grid actually delivered or accepted, so the caller keeps the rest;
#   - breakers call `set_power(block, on)` and listen to `power_changed`.
#
# A roof drains underground to a hole in the kerb and its water runs down the
# street gutter with the rain that fell on the road, to the nearest storm inlet
# (runoff/gutters.gd). A plan without a terrain has no streets: there a roof
# drains straight into its block's storm main.
#
# Water is conserved: a litre leaves a ledger only into another one (roof film,
# gutter run, kerb pond, street, waste stack, block main, trunk, tank, meter,
# outfall).
# When power is off or a store is full the water holds where it is; nothing is
# deleted to save time. The whole grid steps every 0.2 s, touches only lots
# with water moving, wakes roofs in batches when a shower starts, and sleeps
# when the town is dry, drained and unused.
#
# Fictional play only: sizes and rates are cartoon-plausible, not engineering.
class_name UtilityGrid
extends Node

signal power_changed(block: String, on: bool)

const LotRecord := preload("res://town/utilities/service_lot.gd")
const BlockMains := preload("res://town/utilities/service_block.gd")
const Drains := preload("res://town/runoff/drains.gd")
const Gutters := preload("res://town/runoff/gutters.gd")

const HOME_ID := "home"
const STEP := 0.2               # seconds per simulation step
const FILM_MM := 0.25           # the wet film a roof holds back, in millimetres
const TAIL_SHARE := 0.18        # share of the film released each step: the tail
const FILM_EPSILON := 0.0005    # litres: below this a drying roof is flushed
const WAKE_BATCH := 80          # roofs switched on per step when rain starts
const IDLE_SLEEP_S := 2.0       # quiet for this long -> the grid rests
const RESERVOIR_CAP_LITRES := 5_000_000.0
const RESERVOIR_START_LITRES := 3_500_000.0
const CATCHMENT_M2 := 42_000.0  # the reservoir's own rain catchment
const TANK_LITRES := 1_200.0    # each block's elevated storage
const TANK_REFILL_LPS := 2.5
const TRUNK_LITRES := 1_500.0   # the wet well at the treatment works
const TREAT_LPS := 60.0
const SEWER_MAIN_LITRES := 400.0   # a block main surcharges up to this
const STORM_MAIN_LITRES := 6_000.0
const WATERWORKS_BLOCK := "waterworks"
const TREATMENT_BLOCK := "treatment"

# Service sizes by building kind: supply connection, sanitary lateral, the
# building's own waste stack, its kerb storm inlet, and its electrical load.
const SERVICE := {
	"home": {"service_lps": 6.0, "lateral_lps": 8.0, "stack_l": 300.0, "inlet_lps": 22.0, "load_kw": 1.8},
	"moes": {"service_lps": 9.0, "lateral_lps": 6.0, "stack_l": 220.0, "inlet_lps": 6.0, "load_kw": 2.4},
	"house": {"service_lps": 0.6, "lateral_lps": 1.4, "stack_l": 70.0, "inlet_lps": 4.0, "load_kw": 0.9},
	"apartments": {"service_lps": 2.4, "lateral_lps": 5.0, "stack_l": 320.0, "inlet_lps": 6.0, "load_kw": 6.0},
	"shop": {"service_lps": 1.0, "lateral_lps": 2.0, "stack_l": 120.0, "inlet_lps": 4.0, "load_kw": 2.2},
	"diner": {"service_lps": 1.6, "lateral_lps": 2.6, "stack_l": 150.0, "inlet_lps": 4.0, "load_kw": 3.0},
	"tavern": {"service_lps": 1.2, "lateral_lps": 2.2, "stack_l": 140.0, "inlet_lps": 4.0, "load_kw": 2.4},
	"office": {"service_lps": 1.2, "lateral_lps": 2.2, "stack_l": 150.0, "inlet_lps": 4.0, "load_kw": 3.2},
	"church": {"service_lps": 0.8, "lateral_lps": 1.6, "stack_l": 90.0, "inlet_lps": 4.0, "load_kw": 1.1},
	"civic": {"service_lps": 1.6, "lateral_lps": 2.6, "stack_l": 200.0, "inlet_lps": 6.0, "load_kw": 3.5},
	"school": {"service_lps": 4.0, "lateral_lps": 6.0, "stack_l": 600.0, "inlet_lps": 10.0, "load_kw": 14.0},
	"mansion": {"service_lps": 2.0, "lateral_lps": 3.0, "stack_l": 260.0, "inlet_lps": 8.0, "load_kw": 7.5},
	"plant": {"service_lps": 6.0, "lateral_lps": 12.0, "stack_l": 900.0, "inlet_lps": 12.0, "load_kw": 0.0},
	# A street hydrant has nothing but the pipe. A fire hose takes 3 L/s of it. The rest is for the 0.2 s
	# windows, which hold 14 physics ticks one time and 15 the next.
	"hydrant": {"service_lps": 4.0},
}

var reservoir_litres := RESERVOIR_START_LITRES
var trunk_litres := 0.0

# Running ledgers, all litres. Totals only ever grow; stores above drain.
var roof_collected_litres := 0.0    # rain that landed on simulated roofs
var storm_injected_litres := 0.0    # water handed in through storm()
var storm_outfall_litres := 0.0     # storm mains to the river
var sanitary_accepted_litres := 0.0
var treated_outfall_litres := 0.0
var water_delivered_litres := 0.0
var lawn_litres := 0.0              # the part of it that sprinklers put on the grass
var catchment_in_litres := 0.0      # rain that refilled the reservoir

var streets: RefCounted             # the water in the street gutters, or null without a terrain
var _app: Node
var _lots: Array = []        # LotRecord, by index
var _by_id := {}             # id String -> index
var _hydrants := {}          # block name -> LotRecord. They stand on the main in the street and are nobody's lot
var _blocks := {}            # name String -> BlockMains
var _block_list: Array = []
var _tripped: Array[String] = []    # dark since a strike (trip)
var _switching: Array[String] = []  # of those, the ones still to go off or on
var _fed := true
var _active: Array[int] = [] # lots with water moving
var _pending: Array[int] = []
var _rain_mm_h := 0.0
var _rain_depth := 0.0
var _roof_area := 0.0
var _pending_water := 0.0
var _asleep_at := 0
var _elapsed_idle := 0.0
var _tick := 0
var _now := 0.0
var _accum := 0.0
var _awake := false
var roof_flow := false
var _last_call_s := -1_000.0


func setup(app: Node, lots: Array) -> void:
	_app = app
	_lots.clear()
	_by_id.clear()
	_hydrants.clear()
	_blocks.clear()
	_block_list.clear()
	_active.clear()
	roof_flow = false
	_pending.clear()
	_roof_area = 0
	_asleep_at = Time.get_ticks_msec()
	# The pump house and treatment works are districts of their own, so their
	# breakers exist even before any lot shares their block name.
	_block(WATERWORKS_BLOCK)
	_block(TREATMENT_BLOCK)
	for raw in lots:
		var spec: Dictionary = raw
		var l: RefCounted = LotRecord.new()
		l.index = _lots.size()
		l.id = str(spec.get("id", "lot-%d" % l.index))
		l.block = str(spec.get("block", "town"))
		l.kind = str(spec.get("kind", "house"))
		l.special = bool(spec.get("special", false))
		l.roof_area = maxf(float(spec.get("roof_area", 0.0)), 0.0)
		l.rect = spec.get("rect", Rect2())
		l.outlet = spec.get("outlet", Vector3.ZERO)
		l.entry = spec.get("entry", Vector3.ZERO)
		var kind: String = {"plant-office":"office","school-commons":"school","kwik":"shop","apartment":"apartments","warehouse":"civic"}.get(l.kind, l.kind)
		var sizes: Dictionary = SERVICE.get(kind, SERVICE["house"])
		l.service_lps = float(sizes["service_lps"])
		l.lateral_lps = float(sizes["lateral_lps"])
		l.stack_capacity_litres = float(sizes["stack_l"])
		l.inlet_lps = float(sizes["inlet_lps"])
		l.load_kw = float(sizes["load_kw"])
		if l.id in [HOME_ID,"742"]:
			# The house's gutters already run in lib/rain_runoff.gd. The lead
			# reports what its WaterDrain sends to the street through storm().
			l.simulate_roof = false
		else:
			_roof_area += l.roof_area
		var b: RefCounted = _block(l.block)
		b.lot_indices.append(l.index)
		b.load_kw_sum += l.load_kw
		if _by_id.has(l.id):
			push_warning("utility grid: duplicate lot id " + l.id)
		_by_id[l.id] = l.index
		_lots.append(l)
	streets = null
	if app and app.get("terrain"):
		var plan: RefCounted = Drains.of(app.terrain, lots)
		for inlet in plan.inlets:
			_block(inlet.block)     # the parks have no lots and still have drains
		streets = Gutters.new()
		streets.setup(plan, _blocks, STORM_MAIN_LITRES)
	set_physics_process(false)


# --- weather ---------------------------------------------------------------

func set_rain(mm_per_hour: float) -> void:
	var rate := maxf(mm_per_hour, 0.0)
	if rate == _rain_mm_h:
		return
	if rate > 0.0 and _rain_mm_h == 0.0 and _pending.is_empty():
		# Wake the town's roofs in batches over the next steps, not in one.
		_pending.clear()
		for l in _lots:
			if not l.active and l.simulate_roof and l.roof_area > 0.0:
				_pending.append(l.index)
	if rate > 0.0 and streets:
		streets.wake()
	_rain_mm_h = rate
	_wake()


# A picked scene arrives finished, so a dry one has no water left over from the rain before it. All of it
# takes its usual way to the river, at once.
func drain() -> void:
	_pending.clear()
	for l in _lots:
		if l.simulate_roof:
			l.film_litres += (_rain_depth - l.last_depth) * l.roof_area
			l.last_depth = _rain_depth
		var litres: float = l.film_litres + l.line_litres + l.ponded_litres
		l.film_litres = 0.0
		l.line_litres = 0.0
		l.line.fill(0.0)
		l.ponded_litres = 0.0
		l.spout_lps = 0.0
		if litres > 0.0:
			if streets and streets.plan.spouts[l.index].has("cell"):
				streets.pour(l.index, litres, STEP, 0.0)
			else:
				_blocks[l.block].storm_in(litres)
	_pending_water = 0.0
	roof_flow = false
	if streets:
		streets.drain(_rain_depth)
	for b in _block_list:
		storm_outfall_litres += b.storm_litres
		b.storm_litres = 0.0
		b.storm_line.fill(0.0)


# --- per-building services -------------------------------------------------

# True while there is water to see on a roof, in a downpipe or in a street.
func flowing() -> bool:
	return roof_flow or streets != null and streets.wet > 0


# The latest flow out of this building's downspout, for the visual stream.
func litres_per_second(index: int) -> float:
	var l: RefCounted = _lot(index)
	return l.spout_lps if l != null else 0.0


# Metered supply. Returns the litres actually delivered this call: capped by
# the service connection per 0.2 s window, scaled by district pressure, and
# drawn from the reservoir (pumps live) or the block's own tank (pumps dead).
func draw_water(index: int, requested: float) -> float:
	return _draw(_lot(index), requested)


# The same from the hydrant of a block, ahead of every house meter. It has a meter of its own.
func draw_hydrant(block: String, requested: float) -> float:
	if not _hydrants.has(block):
		var h: RefCounted = LotRecord.new()
		h.id = "hydrant/" + block
		h.block = _block(block).block_name
		h.service_lps = float(SERVICE["hydrant"]["service_lps"])
		_hydrants[block] = h
	return _draw(_hydrants[block], requested)


func _draw(l: RefCounted, requested: float) -> float:
	if l == null or requested <= 0.0:
		return 0.0
	_wake()
	l.roll_window(_tick)
	var b: RefCounted = _blocks[l.block]
	_settle_tank(b)
	var left: float = l.service_lps * STEP - l.draw_used
	if left <= 0.0:
		return 0.0
	var delivered: float = minf(requested, left) * _pressure_of(b)
	if _pumps_live(b):
		delivered = minf(delivered, reservoir_litres)
		reservoir_litres -= delivered
	else:
		delivered = minf(delivered, b.tank_litres)
		b.tank_litres -= delivered
	l.draw_used += delivered
	l.water_meter_litres += delivered
	water_delivered_litres += delivered
	return delivered


# A sprinkler on the building's own tap. This water reaches no drain. The grass drinks it and it dries off
# from there, so it is written down as gone.
func water_lawn(index: int, litres: float) -> void:
	lawn_litres += draw_water(index, litres)


# Sanitary lateral. Returns the litres accepted: the lateral's window first,
# then room in the block main, then the building's own waste stack. The rest
# stays with the caller (the fixture backs up), so nothing is lost.
func sewer(index: int, litres: float) -> float:
	var l: RefCounted = _lot(index)
	if l == null or litres <= 0.0:
		return 0.0
	_wake()
	l.roll_window(_tick)
	var b: RefCounted = _blocks[l.block]
	var take: float = minf(litres, l.lateral_lps * STEP - l.sewer_used)
	if take <= 0.0:
		return 0.0
	var to_main: float = maxf(minf(take, SEWER_MAIN_LITRES - b.sewer_litres), 0.0)
	var to_stack: float = maxf(minf(take - to_main, l.stack_capacity_litres - l.stack_litres), 0.0)
	var accepted := to_main + to_stack
	if accepted <= 0.0:
		return 0.0
	if to_main > 0.0:
		b.sewer_in(to_main)
	if to_stack > 0.0:
		l.stack_litres += to_stack
		_activate(l)   # the stack drains into the main as steps run
	l.sewer_used += accepted
	l.sanitary_meter_litres += accepted
	sanitary_accepted_litres += accepted
	return accepted


# Kerb storm inlet. Returns the litres accepted into the buried block main;
# a blocked or surcharged inlet refuses, and the caller holds the water
# (the house's WaterDrain already does exactly that).
func storm(index: int, litres: float) -> float:
	var l: RefCounted = _lot(index)
	if l == null or litres <= 0.0:
		return 0.0
	_wake()
	l.roll_window(_tick)
	var b: RefCounted = _blocks[l.block]
	if streets and streets.plan.spouts[index].has("cell"):
		# Its buried pipe holds one step's worth, and lets it out at the kerb like every other lot's.
		var put: float = clampf(l.inlet_lps * STEP - l.ponded_litres, 0.0, litres)
		l.ponded_litres += put
		storm_injected_litres += put
		_activate(l)
		return put
	var take: float = minf(litres, l.inlet_lps * STEP - l.inlet_used)
	take = minf(take, STORM_MAIN_LITRES - b.storm_litres)
	if take <= 0.0:
		return 0.0
	b.storm_in(take)
	l.inlet_used += take
	storm_injected_litres += take
	return take


# --- power -----------------------------------------------------------------

# A breaker. While lightning has cut the supply it only decides whether the block comes back with the others.
func set_power(block: String, on: bool) -> void:
	if not _fed or not _tripped.is_empty():
		_tripped.erase(block)
		if on:
			_tripped.append(block)
	if _fed:
		_switching.erase(block)
		_feed(block, on)


func _feed(block: String, on: bool) -> void:
	var b: RefCounted = _block(block)
	if b.power_on == on:
		return
	b.fold_power(_meter_time())
	b.power_on = on
	_wake()
	power_changed.emit(block, on)


# A fault in the supply darkens every block, a few in each frame. Blocks that were off before it stay off
# after it.
func trip(on: bool) -> void:
	if _tripped.is_empty():
		for b in _block_list:
			if b.power_on:
				_tripped.append(b.block_name)
	_fed = on
	_switching = _tripped.duplicate()
	_wake()


func _switch() -> void:
	var from := Time.get_ticks_usec()
	for i in mini(3, _switching.size()):
		_feed(_switching.pop_back(), _fed)
		# A block with rooms you can walk into costs as much as ten others. It has the frame to itself.
		if Time.get_ticks_usec() - from > 1000:
			break
	if _fed and _switching.is_empty():
		_tripped.clear()


func has_power(index: int) -> bool:
	var l: RefCounted = _lot(index)
	return l != null and _blocks[l.block].power_on


# District pressure at this building's meter, 0 (dry) to 1 (mains pressure).
func pressure(index: int) -> float:
	var l: RefCounted = _lot(index)
	if l == null:
		return 0.0
	var b: RefCounted = _blocks[l.block]
	_settle_tank(b)
	return _pressure_of(b)


# --- lookups and meters ----------------------------------------------------

func lot_count() -> int:
	return _lots.size()


func index_of(id: String) -> int:
	return _by_id.get(id, -1)


func block_of(index: int) -> String:
	var l: RefCounted = _lot(index)
	return l.block if l != null else ""


func blocks() -> PackedStringArray:
	var names := PackedStringArray()
	for b in _block_list:
		names.append(b.block_name)
	return names


# The lot's static record, for visuals: id, block, kind, special, roof_area
# (m^2), rect (plan metres, x east / y is Godot z southward), outlet and
# entry (world metres).
func lot_info(index: int) -> Dictionary:
	var l: RefCounted = _lot(index)
	if l == null:
		return {}
	return {
		"id": l.id, "block": l.block, "kind": l.kind, "special": l.special,
		"roof_area_m2": l.roof_area, "rect": l.rect,
		"outlet": l.outlet, "entry": l.entry,
	}


# This building's meters and service state, units in the keys.
func meter(index: int) -> Dictionary:
	var l: RefCounted = _lot(index)
	if l == null:
		return {}
	var b: RefCounted = _blocks[l.block]
	return {
		"water_litres": l.water_meter_litres,
		"sanitary_litres": l.sanitary_meter_litres,
		"energy_kwh": l.load_kw * b.powered_hours(_meter_time()),
		"powered": b.power_on,
		"pressure_0_1": _pressure_of(b),
		"downspout_lps": l.spout_lps,
		"kerb_ponded_litres": l.ponded_litres,
		"stack_backlog_litres": l.stack_litres,
	}


func summary() -> Dictionary:
	var film := 0.0
	var gutters := 0.0
	var ponds := 0.0
	var stacks := 0.0
	var spouts := 0
	for l in _lots:
		film += l.film_litres
		gutters += l.line_litres
		ponds += l.ponded_litres
		stacks += l.stack_litres
		if l.spout_lps > 0.0:
			spouts += 1
	var street: PackedFloat64Array = streets.held_litres() if streets else PackedFloat64Array([0.0, 0.0, 0.0])
	var tanks := 0.0
	var storm_mains := 0.0
	var sewer_mains := 0.0
	var energy := 0.0
	var dark := 0
	for b in _block_list:
		tanks += b.tank_litres
		storm_mains += b.storm_litres
		sewer_mains += b.sewer_litres
		energy += b.load_kw_sum * b.powered_hours(_meter_time())
		if not b.power_on:
			dark += 1
	return {
		"time_s": _now,
		"rain_mm_per_hour": _rain_mm_h,
		"lots_total": _lots.size(),
		"lots_active": _active.size(),
		"blocks_total": _block_list.size(),
		"blocks_dark": dark,
		"downspouts_flowing": spouts,
		"asleep": not _awake,
		"reservoir_litres": reservoir_litres,
		"block_tanks_litres": tanks,
		"water_delivered_litres": water_delivered_litres,
		"lawn_litres": lawn_litres,
		"catchment_in_litres": catchment_in_litres,
		"roof_rain_litres": roof_collected_litres,
		"roof_film_litres": film + maxf(_pending_water,0.0),
		"gutter_litres": gutters,
		"storm_ponded_litres": ponds,
		"street_rain_litres": streets.rain_litres if streets else 0.0,
		"street_film_litres": street[0],
		"street_gutter_litres": street[1],
		"street_ponded_litres": street[2],
		"street_spout_litres": streets.spout_litres if streets else 0.0,
		"street_drained_litres": streets.drained_litres if streets else 0.0,
		"storm_injected_litres": storm_injected_litres,
		"storm_mains_litres": storm_mains,
		"storm_outfall_litres": storm_outfall_litres,
		"sanitary_accepted_litres": sanitary_accepted_litres,
		"waste_stacks_litres": stacks,
		"sewer_mains_litres": sewer_mains,
		"treatment_trunk_litres": trunk_litres,
		"treated_outfall_litres": treated_outfall_litres,
		"energy_used_kwh": energy,
	}


# --- stepping --------------------------------------------------------------

# Deterministic clock for tests and for the lead: whole 0.2 s steps.
func advance(seconds: float) -> void:
	var steps := int(round(seconds / STEP))
	for i in steps:
		_step()


func asleep() -> bool:
	return not _awake


func _physics_process(delta: float) -> void:
	if not _switching.is_empty():
		_switch()
	_accum += delta
	while _accum >= STEP:
		_accum -= STEP
		_step()


func _step() -> void:
	_tick += 1
	_now = _tick * STEP
	# Wake pending roofs a batch at a time, so a cloudburst is never one spike.
	var burst := 0
	while not _pending.is_empty() and burst < WAKE_BATCH:
		var i: int = _pending.pop_back()
		var w: RefCounted = _lots[i]
		if not w.active and w.simulate_roof and w.roof_area > 0.0:
			_activate(w)
		burst += 1
	if _rain_mm_h > 0.0:
		var depth := _rain_mm_h * STEP / 3600.0
		_rain_depth += depth
		roof_collected_litres += _roof_area * depth
		_pending_water += _roof_area * depth
		var into := minf(_rain_mm_h * CATCHMENT_M2 * (STEP / 3600.0),
				RESERVOIR_CAP_LITRES - reservoir_litres)
		if into > 0.0:
			catchment_in_litres += into
			reservoir_litres += into
	# Only lots with water moving are touched. Reverse, so a resting lot can
	# be swap-removed in place.
	roof_flow = not _pending.is_empty()
	for n in range(_active.size() - 1, -1, -1):
		var l: RefCounted = _lots[_active[n]]
		l.roll_window(_tick)
		var b: RefCounted = _blocks[l.block]
		var raining: bool = _rain_mm_h > 0.0 and l.simulate_roof and l.roof_area > 0.0
		# A short shower can finish before the last batch of roofs wakes.
		# Integrate all rain since each roof's previous visit exactly once.
		if l.simulate_roof and l.last_depth != _rain_depth:
			var collected: float = (_rain_depth - l.last_depth) * l.roof_area
			l.last_depth = _rain_depth
			_pending_water -= collected
			l.film_litres += collected
		if l.film_litres > 0.0:
			# The roof sheds what the film can't hold plus a share of the
			# film itself: the delay on the way up, the tail on the way down.
			var hold: float = FILM_MM * l.roof_area
			var out: float = maxf(l.film_litres - hold, 0.0) + minf(l.film_litres, hold) * TAIL_SHARE
			if not raining and l.film_litres - out < FILM_EPSILON:
				out = l.film_litres
			l.film_litres -= out
			var spill: float = l.gutter_out()
			l.spout_lps = spill / STEP
			l.gutter_in(out)
			_kerb_inlet(l, b, spill)
		else:
			var spill: float = l.gutter_out()
			l.spout_lps = spill / STEP
			_kerb_inlet(l, b, spill)
		if l.film_litres > 0 or l.line_litres > 0 or l.spout_lps > 0:
			roof_flow = true
		if l.stack_litres > 0.0:
			var move: float = minf(l.stack_litres,
					minf(l.lateral_lps * STEP, SEWER_MAIN_LITRES - b.sewer_litres))
			if move > 0.0:
				b.sewer_in(move)
				l.stack_litres -= move
				if l.stack_litres < 1e-9:
					l.stack_litres = 0.0
		# A lot that let water out in this step rests in the next, so that the kerb shows what came out.
		if not raining and l.film_litres <= 0.0 and l.line_litres <= 0.0 \
				and l.ponded_litres <= 1e-9 and l.stack_litres <= 0.0 and l.inlet_used <= 0.0:
			l.spout_lps = 0.0
			l.ponded_litres = 0.0
			l.active = false
			if streets:
				streets.pour(l.index, 0.0, STEP, 0.0)
			_active.remove_at(n)
	if streets:
		streets.step(_tick, _rain_depth)
	# Blocks: advance the buried mains, feed the trunk, top up pump tanks.
	var busy: bool = _rain_mm_h > 0.0 or not _active.is_empty() or not _pending.is_empty() \
			or streets and streets.wet > 0
	for b in _block_list:
		if b.storm_litres > 0.0:
			storm_outfall_litres += b.storm_step()
			if b.storm_litres > 0.0:
				busy = true
		if b.sewer_litres > 0.0:
			trunk_litres += b.sewer_step(TRUNK_LITRES - trunk_litres)
			# A main backed up behind a full trunk holds still: stored, not
			# moving, so it never keeps the grid awake on its own.
			if b.sewer_litres > 0.0 and TRUNK_LITRES - trunk_litres > 1e-9:
				busy = true
		if _pumps_live(b) and b.tank_litres < TANK_LITRES:
			_settle_tank(b)
			if b.tank_litres < TANK_LITRES:
				busy = true
	if trunk_litres > 0.0 and _blocks[TREATMENT_BLOCK].power_on:
		var treated := minf(trunk_litres, TREAT_LPS * STEP)
		trunk_litres -= treated
		treated_outfall_litres += treated
		if trunk_litres > 1e-9:
			busy = true
		else:
			trunk_litres = 0.0
	if not busy and _now - _last_call_s > IDLE_SLEEP_S:
		_sleep()


# The buried pipe from the downspout takes what its size allows, from the spout
# first and then from what already waits, and lets it out at the kerb. With no
# street it runs on into the block main, as far as that has room. Whatever it
# refuses waits on the lot and tries again next step.
func _kerb_inlet(l: RefCounted, b: RefCounted, spill: float) -> void:
	var give: float = spill + l.ponded_litres
	var at_kerb: bool = streets and streets.plan.spouts[l.index].has("cell")
	if give <= 0.0 and not at_kerb:
		return
	var take: float = maxf(minf(give, l.inlet_lps * STEP - l.inlet_used), 0.0)
	if at_kerb:
		streets.pour(l.index, take, STEP, l.spout_lps)
		l.inlet_used += take
	else:
		take = maxf(minf(take, STORM_MAIN_LITRES - b.storm_litres), 0.0)
		if take > 0.0:
			b.storm_in(take)
			l.inlet_used += take
	l.ponded_litres = give - take


# --- plumbing helpers ------------------------------------------------------

func _lot(index: int) -> RefCounted:
	if index < 0 or index >= _lots.size():
		push_error("utility grid: no lot %d" % index)
		return null
	return _lots[index]


func _block(block_name: String) -> RefCounted:
	var b: RefCounted = _blocks.get(block_name)
	if b == null:
		b = BlockMains.new()
		b.block_name = block_name
		b.tank_litres = TANK_LITRES
		b.powered_since_s = _now
		b.tank_settled_at = _now
		_blocks[block_name] = b
		_block_list.append(b)
	return b


func _activate(l: RefCounted) -> void:
	if not l.active:
		l.active = true
		_active.append(l.index)


func _pumps_live(b: RefCounted) -> bool:
	return b.power_on and _blocks[WATERWORKS_BLOCK].power_on and reservoir_litres > 0.0


func _pressure_of(b: RefCounted) -> float:
	if _pumps_live(b):
		return 1.0
	return clampf(b.tank_litres / TANK_LITRES, 0.0, 1.0)


# Refill the block's elevated tank from the reservoir for the time since it
# was last looked at. Lazy, so a full quiet town does no tank work at all.
func _settle_tank(b: RefCounted) -> void:
	if _pumps_live(b):
		var dt: float = _now - b.tank_settled_at
		if dt > 0.0:
			var refill: float = minf(TANK_REFILL_LPS * dt,
					minf(TANK_LITRES - b.tank_litres, reservoir_litres))
			if refill > 0.0:
				reservoir_litres -= refill
				b.tank_litres += refill
	b.tank_settled_at = _now


func _meter_time() -> float:
	return _now + _elapsed_idle + ((Time.get_ticks_msec() - _asleep_at) * .001 if not _awake and is_inside_tree() else 0.0)


func _wake() -> void:
	_last_call_s = _now
	if not _awake:
		if is_inside_tree():
			_elapsed_idle += (Time.get_ticks_msec() - _asleep_at) * .001
		_awake = true
		set_physics_process(true)


func _sleep() -> void:
	if _awake:
		_asleep_at = Time.get_ticks_msec()
		_awake = false
		set_physics_process(false)
