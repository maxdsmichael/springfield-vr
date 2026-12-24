## What grows and lies along the water: willows and birches, reeds, boulders, shingle bars and the storm
## outfalls that empty the drains of the town. Then the trees across the river, out to the foot of the hills.
extends RefCounted

const Shape := preload("res://town/valley/shape.gd")
const Country := preload("res://town/valley/country.gd")
const Solids := preload("res://town/exteriors/solids.gd")
const Flora := preload("res://town/flora/flora.gd")
const Growth := preload("res://town/flora/growth.gd")
const Drains := preload("res://town/runoff/drains.gd")

const STONES: Array[Color] = [Color("#9a98a6"), Color("#aaa39f"), Color("#8b8c9d")]
const SHINGLE := Color("#d2bd92")
const DAMP := Color("#a68d69")
const CONCRETE := Color("#bdb6b1")
const DARK := Color("#33313f")
const IRON := Color("#5b5d74")
const MADE := {"SHINGLE": "stone"}   # on the beach
# Bars of shingle in the stream: x, z, half the length, half the width.
const BARS := [Vector4(351, 62, 15, 3.6), Vector4(343, 268, 13, 3.2), Vector4(196, 389, 17, 4.0), Vector4(28, 393, 14, 3.4), Vector4(-142, 396, 18, 4.6)]
const APART := 72.0          # metres of bank between two outfalls
enum { WAKE, POUR, LANDING } # what spill.gdshader draws, in quarters of red

var _valley: Node3D
var _town: Node
var _shape: Shape
var _country: Country
var _g := 0.0
var _rng := RandomNumberGenerator.new()
var _spill: RefCounted       # a Sheet of valley.gd
var _streets: Array[Vector2] = []     # where the streets run out
var _outfalls: Array[Vector2] = []


func build(valley: Node3D, green: RefCounted, country: Country) -> void:
	_valley = valley
	_town = valley._town
	_shape = valley.shape
	_country = country
	_g = valley._g
	_rng.seed = 41
	_spill = valley.Sheet.new()
	Growth.prepare()
	for x: float in _town.roads.xs:
		_streets.append_array([Vector2(x, Shape.TOWN.position.y), Vector2(x, Shape.TOWN.end.y)])
	for z: float in _town.roads.zs:
		_streets.append_array([Vector2(Shape.TOWN.position.x, z), Vector2(Shape.TOWN.end.x, z)])
	_drains(green)
	_bars()
	_boulders()
	for x: float in [326.0, 364.0]:       # the piers of the bridge
		for z: float in [168.5, 177.5]:
			_wake(Vector2(x, z), 1.3)
	_near_bank(green)
	green.finish(valley, "Bank plants", 0)
	_far_trees()
	valley._show(_spill.mesh(valley.spill), "Wakes and outfalls").extra_cull_margin = 1.0


func _at(p: Vector2) -> Vector3:
	return Vector3(p.x, _g + _shape.height(p), p.y)


func _clear(p: Vector2, room: float) -> bool:
	if p.x > 306.0 and absf(p.y - 173.0) < (7.0 if room < 8.0 else 26.0):
		return false       # the bridge, and the view of it
	return not _streets.any(func(end: Vector2) -> bool: return end.distance_to(p) < room) \
			and not _outfalls.any(func(end: Vector2) -> bool: return end.distance_to(p) < 5.0)


# --- plants ------------------------------------------------------------------------------------------

func _near_bank(green: RefCounted) -> void:
	var trees: Array[Vector2] = []
	var town := Shape.TOWN
	# Rounds the edge of the town in steps, with a few tries at every step.
	var around := 2.0 * (town.size.x + town.size.y)
	for i in int(around / 1.15):
		var far := i * 1.15 + _rng.randf()
		var edge := town.position
		var way := Vector2.UP
		if far < town.size.x:
			edge.x += far
		elif far < town.size.x + town.size.y:
			edge = Vector2(town.end.x, town.position.y + far - town.size.x)
			way = Vector2.RIGHT
		elif far < town.size.x * 2.0 + town.size.y:
			edge = Vector2(town.end.x - (far - town.size.x - town.size.y), town.end.y)
			way = Vector2.DOWN
		else:
			edge.y = town.end.y - minf(far - town.size.x * 2.0 - town.size.y, town.size.y)
			way = Vector2.LEFT
		var river := way != Vector2.UP and _shape.shore(edge).x < 70.0
		var patch := _shape._bends.get_noise_2d(edge.x * 0.035, edge.y * 0.035)
		if river:
			var wet: float = _valley._crossing(func(s: float) -> float: return _shape.shore(edge + way * s).x, 0.0, 74.0, 2.0, 1.0)
			# Reeds stand in the shallows, in beds with open water between them.
			if patch > 0.08:
				for k in 2:
					var p := edge + way * (wet + _rng.randf_range(-0.5, 1.4))
					if _clear(p, 7.0):
						green.add(&"reeds", Vector3(p.x, _g + Shape.WATER - 0.12 - 0.1 * k, p.y), _rng.randf() * TAU, _rng.randf_range(0.8, 1.35), _rng.randi() % 9973)
			var p := edge + way * lerpf(1.0, wet - 1.2, pow(_rng.randf(), 0.7))
			_grass(green, p, patch)
			if i % 6 == 0:
				var foot := edge + way * maxf(wet - _rng.randf_range(2.6, 6.5), 3.0)
				if _clear(foot, 12.0) and _room(trees, foot, 11.0 if patch < 0.1 else 17.0):
					trees.append(foot)
					var willow := _rng.randf() < 0.45
					# They lean out over the water, after the light.
					var tilt := Basis(Vector3(way.y, 0, -way.x), _rng.randf_range(0.05, 0.20 if willow else 0.13))
					green.add(&"willow" if willow else &"birch", _at(foot) - Vector3.UP * 0.05, _rng.randf() * TAU,
							_rng.randf_range(0.95, 1.4), _rng.randi() % 9973, Vector3.ONE, tilt)
		else:
			var p := edge + way * _rng.randf_range(0.8, 15.0)
			_grass(green, p, patch)
			if i % 7 == 0:
				var foot := edge + way * _rng.randf_range(7.0, 34.0)
				if _clear(foot, 13.0) and _country.gap(foot) > 1.0 and _room(trees, foot, 12.0):
					trees.append(foot)
					var kind: StringName = [&"oak", &"birch", &"maple", &"pine", &"oak"][_rng.randi() % 5]
					green.add(kind, _at(foot) - Vector3.UP * 0.05, _rng.randf() * TAU, _rng.randf_range(0.95, 1.5), _rng.randi() % 9973)


# A handful at a time, thick in some places and thin in others.
func _grass(green: RefCounted, middle: Vector2, patch: float) -> void:
	var kind: StringName = &"tuft"
	var pick := _rng.randf()
	if pick > 0.955:
		kind = &"shrub"
	elif pick > 0.62 and patch < 0.10:
		kind = &"daisy" if patch < -0.12 else &"lavender" if patch > 0.0 else &"tulip"
	for k in (1 if kind == &"shrub" else 4 if kind != &"tuft" else 3 if patch > -0.05 else 2):
		var p := middle + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, 0.9 if kind == &"tuft" else 0.55)
		if _shape.shore(p).x < 0.8 or not _clear(p, 4.0) or _country.gap(p) < -1.0:
			continue
		green.add(kind, _at(p) - Vector3.UP * 0.02, _rng.randf() * TAU, _rng.randf_range(0.8, 1.45), _rng.randi() % 9973)


func _room(taken: Array[Vector2], p: Vector2, room: float) -> bool:
	return not taken.any(func(other: Vector2) -> bool: return other.distance_to(p) < room)


# Nobody comes nearer to these than fifty metres, so only the plain merged copies are made. Far away a
# shrub drawn as large as a tree is a tree, at a tenth of the corners.
func _far_trees() -> void:
	var cells := {}
	var taken := {}
	# A shrub keeps its leaves. The same lump tagged as the leaves of an oak turns in autumn and drops them.
	var crown: Array = Flora.Stock.plant(&"shrub", 0).plain.duplicate()
	crown[2] = crown[2].duplicate()
	for i in crown[2].size():
		crown[2][i].a = 0.0
	Flora.Stock._plants[[&"crown", 0]] = {"plain": crown}
	for i in 5200:
		var p := Shape.CENTRE + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(230.0, 700.0)
		var out := p.distance_to(p.clamp(Shape.TOWN.position, Shape.TOWN.end))
		var d := _shape.shore(p).x
		var at := _at(p)
		if out < 56.0 or d < 3.0 or at.y > 23.0 or _country.gap(p) < 1.0:
			continue
		# Copses, and a loose line of trees along the far bank.
		var copse := _shape._hills.get_noise_2d(p.x * 0.012 + 5.0, p.y * 0.012)
		if d > 12.0 and copse < 0.30 and _rng.randf() > 0.03 * float(out < 200.0):
			continue
		var key := Vector2i((p / 5.5).floor())
		if taken.has(key):
			continue
		taken[key] = true
		var close := out < 175.0
		var kind: StringName = [&"oak", &"poplar", &"maple", &"pine", &"birch"][_rng.randi() % 5]
		var size := _rng.randf_range(1.0, 1.5)
		var stretch := Vector3.ONE
		if not close:
			kind = &"topiary" if _rng.randf() < 0.3 else &"crown"
			size *= 5.5 if kind == &"crown" else 3.6
			stretch = Vector3(1, _rng.randf_range(1.1, 1.5), 1)
		var pose := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(stretch * size), at - Vector3.UP * (0.1 if close else 1.0))
		var cell := Vector2i((p / 260.0).floor())
		if not cells.has(cell):
			cells[cell] = []
		cells[cell].append([kind, _rng.randi() % int(Flora.Stock.VARIANTS.get(kind, 1)), pose, _rng.randi() % 9973])
	var root := Node3D.new()
	root.name = "Far trees"
	root.set_meta(&"no_ink", true)
	_valley.add_child(root)
	Flora.Stock.paints()
	for cell: Vector2i in cells:
		Flora.Planter._merge(root, cell, cells[cell], 0)
		(root.get_child(-1) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- stones ------------------------------------------------------------------------------------------

# A rounded lump. `level` is how fine it is.
func _lump(at: Vector3, size: Vector3, turn: float, tint: Color, level := 2) -> void:
	var batch: Solids = _valley.patch(Vector2(at.x, at.z))
	var ball: Array = Growth._balls[Vector2i(level, _rng.randi() % 4)]
	var pose := Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(size), at)
	var normals := Transform3D(pose.basis.inverse().transposed(), Vector3.ZERO)
	var first := batch._points.size()
	for i in ball[0].size():
		batch._points.push_back(pose * (ball[0][i] as Vector3))
		batch._normals.push_back((normals * (ball[1][i] as Vector3)).normalized())
		batch._colors.push_back(tint)
	# The balls run counterclockwise and the engine wants the front clockwise.
	for f in range(0, ball[2].size(), 3):
		batch._indices.append_array([first + ball[2][f], first + ball[2][f + 2], first + ball[2][f + 1]])


func _bars() -> void:
	for bar: Vector4 in BARS:
		var p := Vector2(bar.x, bar.y)
		var way := _shape.flow(p)
		var turn := -way.angle()
		var side := way.orthogonal()
		# Several low mounds that run into each other, bent like the stream and thin at the lower end.
		for k in 7:
			var t := k / 3.0 - 1.0
			var wide := bar.w * (1.0 - 0.75 * t * t) * _rng.randf_range(0.75, 1.15)
			var q := p + way * t * bar.z + side * (1.6 * sin(t * 2.4 + bar.x) + _rng.randf_range(-0.8, 0.8))
			_lump(Vector3(q.x, _g + Shape.WATER - 0.10 - 0.05 * absf(t), q.y), Vector3(bar.z * 0.30, 0.42, wide), turn + _rng.randf_range(-0.25, 0.25),
					SHINGLE.darkened(0.03 * (k % 3)), 3)
			_lump(Vector3(q.x, _g + Shape.WATER - 0.20 - 0.05 * absf(t), q.y), Vector3(bar.z * 0.31, 0.40, wide + 0.9), turn, DAMP, 2)
		for k in 6:
			var q := p + way * _rng.randf_range(-0.85, 0.7) * bar.z + side * _rng.randf_range(-0.5, 0.5) * bar.w
			_stone(q, _rng.randf_range(0.25, 0.75), Shape.WATER + 0.12)
		_stone(p - way * bar.z * 0.98, 1.3, Shape.WATER)
		_wake(p - way * bar.z * 0.98, 1.35)


static func _flat(p: Vector2) -> Vector3:
	return Vector3(p.x, 0, p.y)


func _stone(p: Vector2, size: float, high: float) -> void:
	_lump(Vector3(p.x, _g + high + size * 0.12, p.y), Vector3(size * _rng.randf_range(0.9, 1.35), size * _rng.randf_range(0.55, 0.8), size), _rng.randf() * TAU,
			STONES[_rng.randi() % STONES.size()], 2 if size > 0.6 else 1)


# In families of one large stone and a few small ones, at the water's edge and out in the stream.
func _boulders() -> void:
	var line: PackedVector3Array = _shape._line
	for i in range(1, line.size() - 1):
		var middle := Vector2(line[i].x, line[i].y)
		if not Shape.TOWN.grow(125.0).has_point(middle):
			continue
		var way := _shape.flow(middle)
		for side: float in [-1.0, 1.0]:
			if _rng.randf() > 0.55:
				continue
			var p := middle + way * _rng.randf_range(-5, 5) + way.orthogonal() * side * (line[i].z + _rng.randf_range(-4.5, 1.0))
			if not _clear(p, 7.0):
				continue
			for k in _rng.randi_range(2, 5):
				var size := _rng.randf_range(0.75, 1.35) if k == 0 else _rng.randf_range(0.22, 0.6)
				var q := p if k == 0 else p + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(1.0, 2.4)
				var d := _shape.shore(q).x
				if d > 4.0 or d < -7.5:
					continue
				_stone(q, size, maxf(_shape.height(q), Shape.WATER - size * 0.15))
				if d < -0.8 and size > 0.45:
					_wake(q, size * 1.05)


# --- moving water ------------------------------------------------------------------------------------

# Red says what it is. Green is a number of its own, so that no two rocks or pipes pulse together.
static func _what(part: int, at: Vector3) -> Color:
	return Color(part * 0.25, fposmod(sin(at.x * 12.9898 + at.z * 78.233) * 43758.5453, 1.0), 0)


func _flat_piece(at: Vector3, way: Vector2, part: int, low: Vector2, high: Vector2, extra: float) -> void:
	var tint := _what(part, at)
	var first: int = _spill.points.size()
	for corner: Vector2 in [Vector2(low.x, low.y), Vector2(high.x, low.y), Vector2(low.x, high.y), Vector2(high.x, high.y)]:
		_spill.spot(at + _flat(way * corner.y + way.orthogonal() * corner.x), Vector3.UP, tint, corner, Vector2(extra, 0))
	_spill.index.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2])


func _wake(p: Vector2, r: float) -> void:
	_flat_piece(Vector3(p.x, _g + Shape.WATER + 0.015, p.y), _shape.flow(p), WAKE, Vector2(-2.6, -2.2) * r, Vector2(2.6, 4.4) * r, r)


# The drains run out under the edge of the town. Every so often a pipe in the bank lets them into the river.
func _drains(green: RefCounted) -> void:
	var town := Shape.TOWN
	for inlet: RefCounted in Drains.of(_town.terrain, _town.lots).inlets:
		var at: Vector2 = inlet.at
		var way := Vector2.ZERO
		if at.x > 304.0:
			way = Vector2.RIGHT
		elif at.y > 332.0:
			way = Vector2.DOWN
		elif at.x < -244.0:
			way = Vector2.LEFT
		else:
			continue
		var edge := Vector2(town.end.x if way.x > 0.0 else town.position.x if way.x < 0.0 else at.x, town.end.y if way.y > 0.0 else at.y)
		var wet: float = _valley._crossing(func(s: float) -> float: return _shape.shore(edge + way * s).x, 0.0, 74.0, 2.0, 1.0)
		var foot := edge + way * wet
		if wet > 60.0 or not _room(_outfalls, foot, APART) or not _clear(foot, 14.0):
			continue
		_outfalls.append(foot)
		_outfall(foot, way, green)


# x along the bank, y up from the water, z out over the river.
func _outfall(foot: Vector2, way: Vector2, green: RefCounted) -> void:
	var batch: Solids = _valley.patch(foot)
	var place := Transform3D(Basis(Vector3(way.y, 0, -way.x), Vector3.UP, _flat(way)), Vector3(foot.x, _g + Shape.WATER, foot.y))
	batch.frame = place
	batch.box(Vector3(0, 0.55, -0.55), Vector3(3.0, 2.3, 0.5), CONCRETE)
	batch.box(Vector3(0, 1.77, -0.55), Vector3(3.3, 0.14, 0.7), CONCRETE.lightened(0.18))
	for s: float in [-1.0, 1.0]:
		for k in 3:
			batch.box(Vector3(s * (1.75 + 0.55 * k), 0.55 - 0.28 * k, -0.95 + 0.42 * k), Vector3(0.62, 2.3 - 0.56 * k, 0.9), CONCRETE.darkened(0.05))
	batch.box(Vector3(0, -0.05, 0.35), Vector3(3.6, 0.32, 1.6), CONCRETE.darkened(0.12))
	# A short length of pipe with a collar, dark inside, and bars across the mouth.
	batch.turn(Vector3(0, 1.10, -0.4), Vector3.BACK, [CONCRETE.lightened(0.10), Vector2(0.74, 0), Vector2(0.74, 0.42), Vector2(0.70, 0.48), Vector2(0.56, 0.48), DARK, Vector2(0.54, 0.20), Vector2(0, 0.18)], 16)
	for k in range(-2, 3):
		var x := k * 0.20
		var half := sqrt(0.56 * 0.56 - x * x)
		batch.strut(Vector3(x, 1.10 - half, 0.03), Vector3(x, 1.10 + half, 0.03), 0.022, IRON, 5)
	batch.frame = Transform3D.IDENTITY
	# Turf is heaped over the pipe behind the wall: a low rise in the lawn's own green, with long grass
	# round its foot, where a mower does not reach.
	var heap := place * Vector3(0, -0.15, -2.7)
	_lump(heap, Vector3(3.4, 1.85, 2.2), place.basis.get_euler().y, _valley.TURF.lerp(_valley.BANK, 0.55), 3)
	for k in 9:
		var round_it := PI * (k + 0.35 * sin(k * 2.4)) / 8.0
		var tuft := place * Vector3(2.35 * cos(round_it), 0, -2.5 - 1.7 * sin(round_it))
		green.add(&"tuft", _at(Vector2(tuft.x, tuft.z)) - Vector3.UP * 0.02, k * 2.4, 0.9 + 0.25 * sin(k * 1.7), k)
	# The pour leaves the lip and falls in a curve to the river.
	const STEPS := 7
	var pour := _what(POUR, place.origin)
	var first: int = _spill.points.size()
	for k in STEPS + 1:
		var t := k / float(STEPS)
		var p := Vector3(0, 0.62 - 0.9 * t * t, 0.02 + 0.95 * t)
		for s: float in [-0.55, 0.55]:
			_spill.spot(place * (p + Vector3.RIGHT * s), place.basis.z, pour, Vector2(s, t * 1.5), Vector2(t, 0))
		if k < STEPS:
			var i := first + k * 2
			_spill.index.append_array([i, i + 1, i + 2, i + 1, i + 3, i + 2])
	var landing := place * Vector3(0, 0.02, 0.85)
	var drift := (way + _shape.flow(foot + way * 4.0) * 0.8).normalized()
	_flat_piece(landing, drift, LANDING, Vector2(-2.4, -0.3), Vector2(2.4, 5.0), 0.0)
	_valley.voice(place * Vector3(0, 0.6, 0.5))
