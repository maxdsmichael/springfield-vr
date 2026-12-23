## The water in the street gutters. It gathers along each reach of kerb, runs down it at a speed that
## comes from the grade and the depth, and drops through the inlet at the bottom into the block's storm
## main. What an inlet can't take runs on down the hill, or stands in the dip until it can.
##
## A fifth of the reaches move each grid step, so each moves once a second and a storm over the whole
## town costs the same small amount in every frame that has a step. A dry reach is skipped.
extends RefCounted

const EVERY := 5
const DT := 1.0            # seconds between two visits to a reach: EVERY grid steps
const SOAK_S := 12.0       # falling rain is over the kerb this soon: a player waits for the water
const FILM_S := 60.0       # and afterwards the walks, lawns and road go on draining this slowly
const MANNING := 2.9       # litres a second for a litre a metre down a slope of one, in a smooth gutter
const GRATE_LPS := 9.0     # a grate on a hill takes this much, then a share of the rest as it shoots past
const GRATE_SHARE := 0.3
const SAG_LPS := 9.0       # in a dip the water waits its turn, and its depth pushes more through
const SAG_PUSH := 0.02
const DRY := 0.01          # litres a metre: a damp gutter, no longer a stream

var plan: RefCounted
# What the shader reads, in pairs: each cell's (width in metres, litres a second), then each inlet's
# (litres a second taken, width running past), then each lot's (at the kerb, at the downpipe).
var flows := PackedFloat32Array()
var wet := 0                        # reaches with water, or with rain still to collect
var rain_litres := 0.0
var spout_litres := 0.0             # roof water that came in through the kerb
var drained_litres := 0.0           # into the storm mains

var _volume := PackedFloat64Array()     # litres, by cell
var _speed := PackedFloat64Array()      # MANNING * sqrt(fall), by cell
var _first := PackedInt32Array()
var _count := PackedInt32Array()
var _metres := PackedFloat64Array()     # length of one of its cells
var _area := PackedFloat64Array()
var _film := PackedFloat64Array()
var _seen := PackedFloat64Array()       # depth of rain already collected
var _awake := PackedByteArray()
var _inlet := PackedInt32Array()
var _pond := PackedFloat64Array()       # litres, by inlet
var _taken := PackedFloat32Array()      # what each reach last put down its inlet
var _next := PackedInt32Array()
var _share := PackedFloat64Array()
var _mains := []
var _room := 0.0


func setup(drains: RefCounted, mains: Dictionary, room: float) -> void:
	plan = drains
	_room = room
	for reach in plan.reaches:
		_first.push_back(reach.first)
		_count.push_back(reach.cells)
		_metres.push_back(reach.length / reach.cells)
		_area.push_back(reach.length * plan.CATCH)
		_inlet.push_back(reach.inlet)
		for fall: float in reach.fall:
			_speed.push_back(MANNING * sqrt(fall))
	for inlet in plan.inlets:
		_next.push_back(inlet.next)
		_share.push_back(1.0 / maxi(1, inlet.from.size()))
		_mains.append(mains[inlet.block])
	_volume.resize(plan.cell_count)
	_film.resize(_first.size())
	_seen.resize(_first.size())
	_awake.resize(_first.size())
	_taken.resize(_first.size())
	_pond.resize(_next.size())
	flows.resize(2 * (plan.cell_count + _next.size() + plan.spouts.size()))


func wake() -> void:
	_awake.fill(1)
	wet = _awake.size()


# Roof water comes out of the kerb at this lot.
func pour(lot: int, litres: float, seconds: float, downpipe: float) -> void:
	var at: int = 2 * (plan.cell_count + _next.size() + lot)
	flows[at] = litres / seconds
	flows[at + 1] = downpipe
	if litres > 0.0:
		var spout: Dictionary = plan.spouts[lot]
		_volume[spout.cell] += litres
		spout_litres += litres
		_stir(spout.reach)


# Soaked in, running, standing. In doubles: a storm holds tens of thousands of litres and the ledger
# has to close to a drop.
func held_litres() -> PackedFloat64Array:
	var sum := PackedFloat64Array([0.0, 0.0, 0.0])
	for litres in _film:
		sum[0] += litres
	for litres in _volume:
		sum[1] += litres
	for litres in _pond:
		sum[2] += litres
	return sum


func area() -> float:
	var sum := 0.0
	for metres in _area:
		sum += metres
	return sum


func step(tick: int, depth: float) -> void:
	if wet == 0:
		return
	for r in range(tick % EVERY, _first.size(), EVERY):
		if _awake[r]:
			_run(r, depth)


# Everything goes down the inlets at once (grid.gd, drain).
func drain(depth: float) -> void:
	for r in _first.size():
		var fresh := (depth - _seen[r]) * _area[r]
		_seen[r] = depth
		rain_litres += fresh
		var litres := _film[r] + fresh
		for c in range(_first[r], _first[r] + _count[r]):
			litres += _volume[c]
		_mains[_inlet[r]].storm_in(litres)
		drained_litres += litres
	for n in _pond.size():
		_mains[n].storm_in(_pond[n])
		drained_litres += _pond[n]
	for store: Variant in [_film, _volume, _pond]:
		store.fill(0.0)
	flows.fill(0.0)
	_taken.fill(0.0)
	_awake.fill(0)
	wet = 0


func _stir(r: int) -> void:
	if not _awake[r]:
		_awake[r] = 1
		wet += 1


func _run(r: int, depth: float) -> void:
	var fresh := (depth - _seen[r]) * _area[r]
	_seen[r] = depth
	rain_litres += fresh
	var film := _film[r] + fresh
	var give := film if fresh == 0.0 and film < 0.05 else film * DT / (SOAK_S if fresh > 0.0 else FILM_S)
	_film[r] = film - give
	var count := _count[r]
	var metres := _metres[r]
	var each := give / count
	var carry := 0.0
	var any := film > 0.0
	for c in range(_first[r], _first[r] + count):
		var litres := _volume[c]
		var out := 0.0
		if litres > 0.0:
			any = true
			var deep := litres / metres
			out = litres if deep < DRY and fresh == 0.0 else minf(litres, _speed[c] * deep * pow(deep, 1.0 / 3.0) * DT)
		litres += carry + each - out
		_volume[c] = litres
		flows[c * 2] = sqrt(0.02 * litres / metres)     # a wedge against the kerb, one in ten across
		flows[c * 2 + 1] = out / DT
		carry = out
	var n := _inlet[r]
	var main: RefCounted = _mains[n]
	var at: int = 2 * (_volume.size() + n)
	var share := _share[n]
	var there := carry + _pond[n]
	var next := _next[n]
	var room: float = _room - main.storm_litres
	var take: float
	if next < 0:
		take = clampf((SAG_LPS + SAG_PUSH * _pond[n]) * share * DT, 0.0, minf(there, room))
		_pond[n] = there - take
		var stands := 0.15 * pow(_pond[n], 1.0 / 3.0)
		flows[at + 1] = stands
		var last := 2 * (_first[r] + count - 1)
		flows[last] = maxf(flows[last], stands)
		any = any or _pond[n] > 0.0
	else:
		take = clampf(minf(there, GRATE_LPS * DT) + GRATE_SHARE * maxf(there - GRATE_LPS * DT, 0.0), 0.0, room)
		var past := there - take
		flows[at + 1] = sqrt(0.02 * past / DT)
		if past > 0.0:
			_volume[_first[next]] += past
			_stir(next)
	if take > 0.0:
		main.storm_in(take)
		drained_litres += take
	flows[at] = maxf(0.0, flows[at] + take / DT - _taken[r])     # two reaches can share an inlet
	_taken[r] = take / DT
	if not any and fresh == 0.0:
		_awake[r] = 0
		wet -= 1
		if wet == 0:
			flows.fill(0.0)
			_taken.fill(0.0)
