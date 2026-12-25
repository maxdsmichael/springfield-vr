## The land outside the town: where the river runs, how high the banks are and where the mountains stand.
## Heights are metres above the common street grade, as in terrain.gd.
##
## The street names say what is there. The river comes down from the north-east, passes under the bridge
## beside the Eastern Bypass, turns along Riverfront Drive and fills the reservoir beside Reservoir Drive.
## North of Summit Drive the meadows climb into the hills.
extends RefCounted

const Site := preload("res://town/works/site.gd")
const TOWN := Rect2(-254, -164, 568, 506)
const CENTRE := Vector2(30, 89)      # of the town and of the sky dome
const RIM := 1015.0                  # the land ends here, just inside the dome
const WATER := -1.27
# Down the middle of the water: x, z and half the width.
const COURSE := [
	Vector3(790, -590, 20), Vector3(690, -470, 20), Vector3(560, -400, 20), Vector3(480, -300, 20),
	Vector3(408, -222, 19), Vector3(366, -150, 20), Vector3(351, -60, 20), Vector3(357, 30, 22),
	Vector3(350, 105, 20), Vector3(345, 173, 19), Vector3(350, 240, 21), Vector3(352, 312, 22),
	Vector3(329, 377, 23), Vector3(262, 392, 24), Vector3(170, 384, 22), Vector3(80, 388, 24),
	Vector3(-10, 396, 27), Vector3(-100, 390, 27), Vector3(-190, 396, 33), Vector3(-270, 402, 46),
	Vector3(-328, 356, 68), Vector3(-352, 290, 84), Vector3(-363, 205, 92), Vector3(-358, 110, 88),
	Vector3(-348, 25, 78), Vector3(-344, -45, 62), Vector3(-350, -95, 40)]
const CELL := 80.0

var land: RefCounted
var peaks: Array[Vector4] = []       # x, z, radius, height
var _line := PackedVector3Array()    # the course, drawn round its bends
var _far := PackedFloat32Array()     # metres along it
var _near := {}                      # cell -> the pieces of the course that can be nearest there
var _bends := FastNoiseLite.new()
var _hills := FastNoiseLite.new()


func _init(terrain: RefCounted) -> void:
	land = terrain
	_bends.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_bends.seed = 11
	_bends.frequency = 1.0
	_bends.fractal_type = FastNoiseLite.FRACTAL_NONE
	_hills = _bends.duplicate()
	_hills.seed = 5
	_draw_course()
	_raise_peaks()


func _draw_course() -> void:
	for i in COURSE.size() - 1:
		var a: Vector3 = COURSE[maxi(i - 1, 0)]
		var d: Vector3 = COURSE[mini(i + 2, COURSE.size() - 1)]
		var steps := ceili(Vector2(COURSE[i].x - COURSE[i + 1].x, COURSE[i].y - COURSE[i + 1].y).length() / 14.0)
		for k in steps:
			_line.push_back((COURSE[i] as Vector3).cubic_interpolate(COURSE[i + 1], a, d, k / float(steps)))
	_line.push_back(COURSE[-1])
	_far.push_back(0.0)
	for i in range(1, _line.size()):
		_far.push_back(_far[-1] + Vector2(_line[i].x - _line[i - 1].x, _line[i].y - _line[i - 1].y).length())
	# Every point asks only the few pieces that can matter in its cell.
	var reach := CELL * 0.71 + 8.0
	for cx in range(floori((CENTRE.x - RIM) / CELL), ceili((CENTRE.x + RIM) / CELL)):
		for cz in range(floori((CENTRE.y - RIM) / CELL), ceili((CENTRE.y + RIM) / CELL)):
			var middle := (Vector2(cx, cz) + Vector2.ONE * 0.5) * CELL
			var gaps := PackedFloat32Array()
			var least := INF
			for i in _line.size() - 1:
				var gap := middle.distance_to(Vector2(_line[i].x + _line[i + 1].x, _line[i].y + _line[i + 1].y) * 0.5) - _line[i].z
				gaps.push_back(gap)
				least = minf(least, gap)
			var list := PackedInt32Array()
			for i in gaps.size():
				if gaps[i] <= least + 2.0 * reach:
					list.push_back(i)
			_near[Vector2i(cx, cz)] = list


# Metres from the shore, more than zero on dry land. Then metres along the water and across it: the town's
# side is positive.
func shore(p: Vector2) -> Vector3:
	var list: PackedInt32Array = _near.get(Vector2i((p / CELL).floor()), PackedInt32Array())
	var best := Vector3(900, 0, 0)
	for i in list:
		var a := _line[i]
		var b := _line[i + 1]
		var ab := Vector2(b.x - a.x, b.y - a.y)
		var ap := Vector2(p.x - a.x, p.y - a.y)
		var t := clampf(ap.dot(ab) / ab.length_squared(), 0.0, 1.0)
		var off := ap - ab * t
		var gap := off.length() - lerpf(a.z, b.z, t)
		if gap < best.x:
			best = Vector3(gap, lerpf(_far[i], _far[i + 1], t), off.length() * signf(ab.cross(off)))
	# No shore is a ruled line.
	if absf(best.x) < 60.0:
		best.x += 2.4 * _bends.get_noise_2d(p.x * 0.021, p.y * 0.021) + 1.5 * _bends.get_noise_2d(p.x * 0.055, p.y * 0.055)
	return best


# Which way the water runs here.
func flow(p: Vector2) -> Vector2:
	var way := Vector2(shore(p + Vector2(6, 0)).y - shore(p - Vector2(6, 0)).y, shore(p + Vector2(0, 6)).y - shore(p - Vector2(0, 6)).y)
	return way.normalized() if way.length_squared() > 1.0 else Vector2.DOWN


# How wide the shingle is. Below half a metre the grass goes down to the water.
func beach(p: Vector2) -> float:
	return clampf(2.0 + 3.6 * _bends.get_noise_2d(p.x * 0.017 + 40.0, p.y * 0.017), 0.35, 5.0)


# The height of the bank `d` metres from the water: shingle, a step of bare earth under the turf, a slope.
static func bank(d: float, shingle: float) -> float:
	if d <= 0.0:
		return maxf(d * 0.4, -1.6)
	if d <= shingle:
		return d * 0.13
	return shingle * 0.13 + 0.55 * minf((d - shingle) / 0.4, 1.0) + 0.46 * maxf(d - shingle - 0.4, 0.0)


# `rise` is the height of the town's edge nearest to the point.
func height_from(p: Vector2, rise: float) -> float:
	return _height(p, rise, shore(p).x)


func height(p: Vector2) -> float:
	var edge := p.clamp(TOWN.position, TOWN.end)
	return height_from(p, land.height(edge.x, edge.y))


func _height(p: Vector2, rise: float, d: float) -> float:
	var out := p.distance_to(p.clamp(TOWN.position, TOWN.end))
	var up := smoothstep(0.0, 60.0, out)
	var h := rise if up == 0.0 else lerpf(rise, _country(p, out, d), up)
	if p.y < TOWN.position.y and p.x > 18 and p.x < 330:
		# Cut one level bench into the northern hills. Leave one extra
		# strip of triangles flat around the far, coarser yard.
		var gate := p.distance_to(p.clamp(Site.YARD.position, Site.YARD.end)) - 5.0
		var back := p.distance_to(p.clamp(Site.CAMPUS.position, Site.CAMPUS.end)) - 19.0
		var cut := minf(gate, back)
		h *= smoothstep(0.0, 35.0, cut)
	if d < 40.0:
		var b := WATER + bank(d, beach(p))
		# The turf rolls over the top of the bank.
		var k := clampf(0.5 + 0.5 * (h - b) / 2.4, 0.0, 1.0)
		var both := lerpf(h, b, k) - 2.4 * k * (1.0 - k)
		h = lerpf(h, both, smoothstep(0.0, 5.0, out)) if d > 0.0 else b
	return h


func _country(p: Vector2, out: float, d: float) -> float:
	var roll := 0.5 + 0.5 * _hills.get_noise_2d(p.x * 0.0042, p.y * 0.0042)
	var knoll := _hills.get_noise_2d(p.x * 0.011 + 9.0, p.y * 0.011)
	var h := 0.9 + 4.0 * smoothstep(25.0, 130.0, out) * (roll + 0.4 * knoll) \
			+ 30.0 * smoothstep(110.0, 460.0, out) * roll + 9.0 * smoothstep(120.0, 300.0, out) * knoll
	h += 20.0 * smoothstep(20.0, 260.0, TOWN.position.y - p.y) * (0.75 + 0.35 * knoll)
	# Mountains swell into each other. The third power keeps every one of them a dome of its own.
	var sum := 0.0
	for peak in (peaks if out > 140.0 else []):
		var q := Vector2(p.x - peak.x, p.y - peak.y).length_squared() / (peak.z * peak.z)
		if q < 1.0:
			sum += pow(peak.w * pow(1.0 - q, 1.6), 3.0)
	if sum > 0.0:
		h += pow(sum, 1.0 / 3.0) * (1.0 + 0.10 * knoll)
	# The river has cut itself a flat valley.
	return lerpf(minf(h, 0.7 + 0.022 * maxf(d, 0.0)), h, smoothstep(20.0, 190.0, d))


# Rounded mountains in two rows, tallest in the north, with a gap where the river comes through and lower
# hills in the south, where the sun stands.
func _raise_peaks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for row in 2:
		var count := 19 if row == 0 else 24
		for i in count:
			var turn := TAU * (i + rng.randf_range(-0.28, 0.28)) / count
			var way := Vector2.from_angle(turn)
			var far := rng.randf_range(610, 700) if row == 0 else rng.randf_range(790, 880)
			var tall := rng.randf_range(38, 82) if row == 0 else rng.randf_range(105, 205)
			tall *= 1.0 - 0.42 * maxf(way.y, 0.0)
			var at := CENTRE + way * far
			if shore(at).x < 170.0:
				tall *= 0.35
			peaks.append(Vector4(at.x, at.y, tall * rng.randf_range(1.5, 2.1) + 55.0, tall))
