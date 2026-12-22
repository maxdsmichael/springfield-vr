## Where the rain goes once it is on a street: every kerb in town, cut into reaches that each run
## downhill to one storm inlet. The roads draw the ironwork from this, the grid moves the water
## along it and the runoff shows it, so what you see is what is counted.
##
## Every block has a kerb all the way round it, and one more kerb runs round the outside of the town.
## A gutter follows its kerb round a corner and never has to cross a street.
extends RefCounted

const G := -0.34
const KERB := 3.5          # from the centre line, as in terrain.gd
const PAN := 3.05
# Keep the concrete apron just clear of the crossing and ramp. Farther
# up a steep road the corner would sit below its drain.
const INLET_AT := 7.8
const GRATE := 0.56        # half the length of a grate, and of the dropped concrete round it
const APRON := 0.95
const FAR := 45.0          # a longer run gets another inlet half way
const CELL := 8.0          # metres of gutter counted together
const CATCH := 7.5         # square metres that drain to a metre of kerb: half the road, the walk, some lawn
const MIN_FALL := 0.004    # level gutters are laid with this much fall, less than the eye sees
const OLD_DRAIN := 5.52    # there was always a drain near number 742. It has moved clear of the front walk

# Crossings between corners: the school, the manor, the square, the Kwik-E-Mart and the plant.
const MIDBLOCK := [Vector2(-128, 16.98), Vector2(100, 16.98), Vector2(-125, -68), Vector2(6, 95), Vector2(177, 173)]
const Grammar := preload("res://town/exteriors/grammar.gd")


# One side of a street between two crossings, walked with the block on the right, or the quarter circle
# from one street round to the next.
class Run:
	var from: Vector2
	var along: Vector2     # these two are as they are at its start
	var out: Vector2       # from the kerb towards the road
	var bend := 0.0        # radius of the turn, or none
	var length: float
	var near: float        # how far the first and last points are from the centre of their crossing
	var far: float
	var line: int          # which street, and whether it is an avenue
	var avenue: bool
	var block: String
	var arc: float         # where it starts on its loop

	func at(d: float) -> Vector2:
		if bend == 0.0:
			return from + along * d
		var arm := along.orthogonal() * bend      # from the middle of the turn, which is on its right
		return from - arm + arm.rotated(d / bend)

	func facing(d: float) -> Vector2:
		return out if bend == 0.0 else out.rotated(d / bend)


class Inlet:
	var at: Vector2        # on the kerb face, in the middle of the grate
	var along: Vector2
	var out: Vector2
	var block: String
	var arc: float
	var next := -1         # the reach that takes what gets past, or none: then it ponds
	var from := PackedInt32Array()     # the reaches that end here


class Reach:
	var points := PackedVector2Array()     # down the kerb face
	var outs := PackedVector2Array()       # and across it
	var far := PackedFloat32Array()        # metres from the top
	var length := 0.0
	var first := 0                         # its first cell
	var cells := 1
	var fall := PackedFloat32Array()       # grade in each cell
	var inlet := 0
	var above := -1                        # the inlet it starts below, or none: then it starts at a crown


var land: RefCounted
var inlets: Array[Inlet] = []
var reaches: Array[Reach] = []
var spouts: Array[Dictionary] = []         # by lot: {at, out, flow, reach, cell}, empty where there is none
var cell_count := 0
var _lots: Array
var _drives: Array[Vector2] = []


# The roads and grid own the plan. It holds the land, so the land must
# only keep a weak reference back or both survive the town closing.
static func of(terrain: RefCounted, lots: Array) -> RefCounted:
	if terrain.has_meta(&"drains"):
		var cached: RefCounted = terrain.get_meta(&"drains").get_ref()
		if cached:
			return cached
	var plan := new()
	plan._build(terrain, lots)
	terrain.set_meta(&"drains", weakref(plan))
	return plan


# Zebras in the middle of a run, shifted if a roof drain comes through the kerb there.
static func crossings(line: float, from: float, to: float, lots: Array) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for place: Vector2 in MIDBLOCK:
		if not is_equal_approx(line, place.y) or place.x <= from + 15.0 or place.x >= to - 15.0:
			continue
		var x := place.x
		for attempt in 5:
			if not lots.any(func(lot: Dictionary) -> bool:
					return is_equal_approx(lot.street, line) and absf(lot.outlet.x - x) < 1.38):
				break
			x = place.x + (1.45 if attempt % 2 == 0 else -1.45) * float(1 + attempt / 2)
		result.push_back(x)
	return result


func surface(p: Vector2) -> Vector3:
	return Vector3(p.x, G + land.ground(p.x, p.y), p.y)


# --- the plan ---------------------------------------------------------------------------------------

func _build(terrain: RefCounted, lots: Array) -> void:
	land = terrain
	_lots = lots
	for lot: Dictionary in lots:
		if Grammar.GARAGES.has(lot.kind):
			var middle: float = lot.entry.x + Grammar.GARAGES[lot.kind].get_center().x
			_drives.append(Vector2(middle - Grammar.DRIVE * 0.5, middle + Grammar.DRIVE * 0.5))
	_drives.append(Grammar.HOME_DRIVE)
	spouts.resize(lots.size())
	var xs: PackedFloat32Array = land.xs
	var zs: PackedFloat32Array = land.zs
	var at := {}
	for j in zs.size() - 1:
		for i in xs.size() - 1:
			var low := Vector2(xs[i], zs[j]) + Vector2.ONE * KERB
			var high := Vector2(xs[i + 1], zs[j + 1]) - Vector2.ONE * KERB
			var title := String.chr(65 + i) + str(1 + j)
			var runs := []
			for side: Array in [[low, Vector2(high.x, low.y), j], [Vector2(high.x, low.y), high, i + 1],
					[high, Vector2(low.x, high.y), j + 1], [Vector2(low.x, high.y), low, i]]:
				var way: Vector2 = (side[1] - side[0]).normalized() * land.TURN
				runs.append(_run(side[0] + way, side[1] - way, 1.0, land.BAND, land.BAND, side[2], title))
				runs.append(_corner(runs[-1], land.TURN))
			at[title] = _loop(runs)
	_outer(xs, zs)
	for n in lots.size():
		var lot: Dictionary = lots[n]
		var i := xs.bsearch(lot.rect.get_center().x) - 1
		var j := zs.bsearch(lot.rect.get_center().y) - 1
		var loop: Array = at[String.chr(65 + i) + str(1 + j)]
		var run: Run = loop[0][0 if is_equal_approx(lot.street, zs[j]) else 4]
		var x := _pipe(lot)
		var arc: float = run.arc + (x - run.from.x) * run.along.x
		spouts[n] = {"at": Vector2(x, run.from.y), "out": run.out}
		for part: Array in loop[1]:      # [reach, from, to] round the loop
			var a := minf(part[1], part[2])
			var here := arc
			if here < a:
				here += loop[2]
			if here <= maxf(part[1], part[2]):
				var reach := reaches[part[0]]
				var share := absf(here - part[1]) / reach.length
				spouts[n].reach = part[0]
				spouts[n].cell = reach.first + clampi(int(share * reach.cells), 0, reach.cells - 1)
				spouts[n].flow = run.along * signf(part[2] - part[1])
				break


# Where a lot's roof drain comes through the kerb: in line with its downpipe, unless the kerb is too low
# there. It is flush across the drives.
func _pipe(lot: Dictionary) -> float:
	var x: float = lot.outlet.x
	if not is_equal_approx(lot.street, land.zs[2]):
		return x
	for drive in _drives:
		if lot.front == "south" and x > drive.x - 0.3 and x < drive.y + 0.3:
			x = drive.x - 0.3 if x < (drive.x + drive.y) * 0.5 else drive.y + 0.3
	return x


func _run(from: Vector2, to: Vector2, side: float, near: float, far: float, line: int, block: String) -> Run:
	var run := Run.new()
	run.from = from
	run.length = from.distance_to(to)
	run.along = (to - from) / run.length
	run.out = Vector2(run.along.y, -run.along.x) * side
	run.near = near
	run.far = far
	run.line = line
	run.avenue = run.along.y == 0.0
	run.block = block
	return run


# Where a run ends, a quarter turn to the right.
func _corner(before: Run, radius: float) -> Run:
	var run := Run.new()
	run.from = before.at(before.length)
	run.along = before.along
	run.out = before.out
	run.bend = radius
	run.length = radius * PI / 2.0
	run.block = before.block
	return run


# The far side of the streets on the edge of town. Their kerb goes straight past the side streets.
func _outer(xs: PackedFloat32Array, zs: PackedFloat32Array) -> void:
	var runs := []
	var wide := xs.size() - 1
	var deep := zs.size() - 1
	for i in wide:
		runs.append(_run(Vector2(xs[i], zs[0] - KERB), Vector2(xs[i + 1], zs[0] - KERB), -1.0, 0.0, 0.0, 0, String.chr(65 + i) + "1"))
	runs.append(_corner(runs[-1], KERB))
	for j in deep:
		runs.append(_run(Vector2(xs[-1] + KERB, zs[j]), Vector2(xs[-1] + KERB, zs[j + 1]), -1.0, 0.0, 0.0, wide, String.chr(64 + wide) + str(j + 1)))
	runs.append(_corner(runs[-1], KERB))
	for i in range(wide - 1, -1, -1):
		runs.append(_run(Vector2(xs[i + 1], zs[-1] + KERB), Vector2(xs[i], zs[-1] + KERB), -1.0, 0.0, 0.0, deep, String.chr(65 + i) + str(deep)))
	runs.append(_corner(runs[-1], KERB))
	for j in range(deep - 1, -1, -1):
		runs.append(_run(Vector2(xs[0] - KERB, zs[j + 1]), Vector2(xs[0] - KERB, zs[j]), -1.0, 0.0, 0.0, 0, "A" + str(j + 1)))
	runs.append(_corner(runs[-1], KERB))
	_loop(runs)


func _height(run: Run, d: float) -> float:
	var p := run.at(d)
	if run.bend != 0.0:
		return land.height(p.x, p.y)
	return land.along_avenue(run.line, p.x) if run.avenue else land.along_street(run.line, p.y)


# Put the inlets on one closed kerb, then the crowns between them, then the reaches from crown to inlet.
# Returns [runs, [reach, from, to], length].
func _loop(runs: Array) -> Array:
	var total := 0.0
	for run: Run in runs:
		run.arc = total
		total += run.length
	var first := inlets.size()
	var crowns := []      # crossings in the middle of a level run
	for run: Run in runs:
		if run.bend != 0.0:
			continue
		var a := INLET_AT - run.near
		var b := run.length - INLET_AT + run.far
		var low := a
		var d := a
		while d < b:
			if _height(run, d) < _height(run, low) - 0.0001:
				low = d
			d += 0.5
		var ha := _height(run, a)
		var hb := _height(run, b)
		if _height(run, low) < minf(ha, hb) - 0.1:
			_inlet(run, low, 0.3)
		elif absf(ha - hb) < 0.1:
			if run.avenue:
				for x: float in crossings(land.zs[run.line], minf(run.from.x, run.from.x + run.along.x * run.length),
						maxf(run.from.x, run.from.x + run.along.x * run.length), _lots):
					crowns.append(run.arc + (x - run.from.x) * run.along.x)
			_inlet(run, a, 0.3)
			if run.avenue and run.block == "D2" and run.line == 2:
				_inlet(run, (OLD_DRAIN - run.from.x) * run.along.x, -0.3)
			_inlet(run, b, -0.3)
		else:
			var down := hb < ha
			var long := b - a > FAR
			if down and long or not down:
				_inlet(run, a if not down else (a + b) * 0.5, 0.3)
			if down or long:
				_inlet(run, b if down else (a + b) * 0.5, -0.3)
	var parts := []
	var count := inlets.size() - first
	for k in count:
		var m := first + k
		var n := first + (k + 1) % count
		var from := inlets[m].arc
		var to := inlets[n].arc + (total if k == count - 1 else 0.0)
		var ha := _at(runs, total, from)
		var hb := _at(runs, total, to)
		# The highest ground between two inlets, or the middle of it where it is level.
		var top := maxf(ha, hb)
		var d := from
		while d < to:
			top = maxf(top, _at(runs, total, d))
			d += 1.0
		if top < maxf(ha, hb) + 0.02 and absf(ha - hb) > 0.05:
			parts.append(_reach(runs, total, from, to, n) if ha > hb else _reach(runs, total, to, from, m))
			continue
		var start := INF
		var end := -INF
		d = from
		while d <= to:
			if _at(runs, total, d) > top - 0.02:
				start = minf(start, d)
				end = maxf(end, d)
			d += 0.5
		var crown := (start + end) * 0.5
		for c: float in crowns:
			for wrap: float in [c, c + total]:
				if wrap > from + 2.0 and wrap < to - 2.0:
					crown = wrap
		parts.append(_reach(runs, total, crown, from, m))
		parts.append(_reach(runs, total, crown, to, n))
	for part: Array in parts:
		var reach := reaches[part[0]]
		for k in count:
			var inlet := inlets[first + k]
			if first + k != reach.inlet and absf(fposmod(part[1] - inlet.arc + 0.5, total) - 0.5) < 0.01:
				inlet.next = part[0]
				reach.above = first + k
	return [runs, parts, total]


func _inlet(run: Run, d: float, step: float) -> Inlet:
	for attempt in 40:
		if _clear(run, d):
			break
		d += step
	var inlet := Inlet.new()
	inlet.at = run.at(d)
	inlet.along = run.along
	inlet.out = run.out
	inlet.block = run.block
	inlet.arc = run.arc + d
	inlets.append(inlet)
	return inlet


# An inlet keeps its concrete out of front walks, drives and zebras, and off the roof drains.
func _clear(run: Run, d: float) -> bool:
	if not run.avenue:
		return true
	var x := run.from.x + run.along.x * d
	var line: float = land.zs[run.line]
	var south := run.out.y > 0.0
	for lot: Dictionary in _lots:
		if is_equal_approx(lot.street, line) and (lot.front == "south") == south:
			if absf(_pipe(lot) - x) < APRON + 0.15 or absf(lot.entry.x - x) < APRON + 0.8:
				return false
	if south and is_equal_approx(line, land.zs[2]):
		for drive in _drives:
			if x > drive.x - APRON - 0.1 and x < drive.y + APRON + 0.1:
				return false
	for c in crossings(line, land.xs[0], land.xs[-1], _lots):
		if absf(c - x) < APRON + 1.7:
			return false
	return true


func _find(runs: Array, total: float, arc: float) -> Run:
	var d := fposmod(arc, total)
	for run: Run in runs:
		if d <= run.arc + run.length:
			return run
	return runs[-1]


func _at(runs: Array, total: float, arc: float) -> float:
	var run := _find(runs, total, arc)
	return _height(run, fposmod(arc, total) - run.arc)


func _reach(runs: Array, total: float, from: float, to: float, inlet: int) -> Array:
	var reach := Reach.new()
	var way := signf(to - from)
	reach.length = absf(to - from)
	reach.inlet = inlet
	inlets[inlet].from.push_back(reaches.size())
	reach.first = cell_count
	reach.cells = maxi(1, roundi(reach.length / CELL))
	cell_count += reach.cells
	# Stop wherever the land bends, so the ribbon lies on it, and at the corners.
	var stops := [0.0, reach.length]
	var d := minf(from, to)
	while d < maxf(from, to):
		var run := _find(runs, total, d + 0.001)
		var base := d - (fposmod(d + 0.001, total) - 0.001 - run.arc)      # where this run starts, unwrapped
		var lines: PackedFloat32Array = land._town.xs if run.avenue else land._town.zs
		if run.bend != 0.0:
			lines = PackedFloat32Array()
			for angle: float in range(8).map(func(k: int) -> float: return k * PI / 16.0):
				var at: float = base + angle * run.bend
				if at > minf(from, to) and at < maxf(from, to):
					stops.append(absf(at - from))
		for line in lines:
			var at: float = base + (line - (run.from.x if run.avenue else run.from.y)) * (run.along.x if run.avenue else run.along.y)
			if at > base and at < base + run.length and at > minf(from, to) and at < maxf(from, to):
				stops.append(absf(at - from))
		d = base + run.length
		if d < maxf(from, to):
			stops.append(absf(d - from))
	stops.sort()
	for s: float in stops:
		if not reach.far.is_empty() and s - reach.far[-1] < 0.05 and s < reach.length:
			continue
		var arc: float = fposmod(from + way * s, total)
		var run := _find(runs, total, arc)
		reach.far.push_back(s)
		reach.points.push_back(run.at(arc - run.arc))
		reach.outs.push_back(run.facing(arc - run.arc))
	for c in reach.cells:
		var a := _at(runs, total, from + way * reach.length * c / reach.cells)
		var b := _at(runs, total, from + way * reach.length * (c + 1) / reach.cells)
		reach.fall.push_back(maxf(MIN_FALL, (a - b) / (reach.length / reach.cells)))
	reaches.append(reach)
	return [reaches.size() - 1, from, to]
