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
const MADE := {CONCRETE: "concrete", DARK: "concrete", IRON: "iron"}
const MADE_STONES := {STONES[0]: "stone", STONES[1]: "stone", STONES[2]: "stone", SHINGLE: "soil", DAMP: "soil"}
# Bars of shingle in the stream: x, z, half the length, half the width.
const BARS := [Vector4(351, 62, 15, 3.6), Vector4(343, 268, 13, 3.2), Vector4(196, 389, 17, 4.0), Vector4(28, 393, 14, 3.4), Vector4(-142, 396, 18, 4.6)]
const APART := 72.0          # metres of bank between two outfalls
enum { WAKE, POUR, LANDING } # what spill.gdshader draws, in quarters of red
# The sides and the rings of a stone: far off, near, and near and large. The first three are for the PC.
const FINE: Array[Vector2i] = [Vector2i(12, 5), Vector2i(20, 7), Vector2i(36, 11), Vector2i(10, 4), Vector2i(14, 5), Vector2i(20, 7)]

var _valley: Node3D
var _town: Node
var _shape: Shape
var _country: Country
var _g := 0.0
var _rng := RandomNumberGenerator.new()
var _spill: RefCounted       # a Sheet of valley.gd
var _streets: Array[Vector2] = []     # where the streets run out
var _outfalls: Array[Vector2] = []
static var _shapes := {}       # the worn stones, by shape and fineness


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

# How far a stone with six soft sides reaches in this direction.
static func _reach(way: Vector2, pick: int) -> float:
	var sum := 0.0
	for k in 6:
		var luck := fposmod(sin(pick * 12.9 + k * 78.2) * 437.5, 1.0)
		sum += pow(maxf(way.dot(Vector2.from_angle(TAU * (k + 0.3 * luck) / 6.0)), 0.0) / (0.84 + 0.20 * fposmod(luck * 7.0, 1.0)), 6.0)
	return pow(sum, -1.0 / 6.0)


# A stone as a river wears it: broad sides that run into each other, and a crown that leans over one of them.
# Its rings lie level, so that the wet line can follow one. Each shape is drawn once: [rings, normals, heights].
static func _worn(pick: int, sides: int, bands: int) -> Array:
	var key := Vector3i(pick, sides, bands)
	if _shapes.has(key):
		return _shapes[key]
	var rings: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	var heights := PackedFloat32Array()
	var crown := Vector2.from_angle(pick * 2.1 + 0.4)
	for j in bands + 1:
		var tilt := PI * (pow(j / float(bands), 0.8) - 0.5)      # closer together towards the top
		var high := signf(tilt) * pow(absf(sin(tilt)), 0.83)
		var wide := pow(maxf(cos(tilt), 0.0), 0.83)
		var ring := PackedVector3Array()
		for i in sides:
			var way := Vector2.from_angle(TAU * i / sides)
			var p := way * wide * lerpf(_reach(way, pick), _reach(way, pick + 7), smoothstep(-0.1, 0.9, high)) + crown * 0.20 * high * maxf(high, 0.0)
			ring.push_back(Vector3(p.x, high - 0.18 * p.dot(crown) * smoothstep(0.35, 0.9, high), -p.y))
		rings.push_back(ring)
		heights.push_back(high)
	for j in bands + 1:
		var row := PackedVector3Array()
		var all := Vector3.ZERO
		var k := clampi(j, 1, bands - 1)
		for i in sides:
			row.push_back((rings[k][(i + 1) % sides] - rings[k][i - 1]).cross(rings[k + 1][i] - rings[k - 1][i]).normalized())
			all += row[i]
		if j != k:      # the two ends face along the axis of the stone
			row.fill((all + Vector3.UP * (3.0 * sides if j else -3.0 * sides)).normalized())
		normals.push_back(row)
	_shapes[key] = [rings, normals, heights]
	return _shapes[key]


# Lays down one of those stones. As high as the river splashes it, it is dark. `fine`: 0 to 2.
func _lay(at: Vector3, size: Vector3, turn: float, tint: Color, pick: int, fine: int) -> void:
	var batch: Solids = _valley.patch(Vector2(at.x, at.z))
	batch.made = MADE_STONES
	var sides := FINE[fine if Stuff.on() else fine + 3].x
	var bands := FINE[fine if Stuff.on() else fine + 3].y
	var stone := _worn(pick, sides, bands)
	var rings: Array[PackedVector3Array] = stone[0]
	var normals: Array[PackedVector3Array] = stone[1]
	var heights: PackedFloat32Array = stone[2]
	var pose := Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(size), at)
	var upright := Transform3D(pose.basis.inverse().transposed(), Vector3.ZERO)
	var wet := (_g + Shape.WATER + 0.09 - at.y) / size.y
	var line := -1 if wet < -0.8 else bands      # the ring that the wet line runs along
	if line == bands and wet < 0.95:
		line = 1
		for j in range(2, bands):
			if absf(heights[j] - wet) < absf(heights[line] - wet):
				line = j
	var dry := PackedColorArray()
	dry.resize(sides)
	var damp := dry.duplicate()
	dry.fill(tint)
	damp.fill(tint.darkened(0.20))
	var first := batch._points.size()
	var low := first
	for j in bands + 1:
		var ring := rings[j]
		if j == line and line < bands:
			ring = ring.duplicate()
			for i in sides:
				ring[i].y = wet
		var here := batch._points.size()
		for twice in (2 if j == line and line < bands else 1):
			batch._points.append_array(pose * ring)
			batch._normals.append_array(upright * normals[j])
			batch._colors.append_array(damp if j <= line and twice == 0 else dry)
		for i in (sides if j else 0):
			var k := (i + 1) % sides
			if j > 1:
				batch._indices.append_array([low + i, here + k, low + k])
			if j < bands:
				batch._indices.append_array([low + i, here + i, here + k])
		low = batch._points.size() - sides
	if batch.made:
		batch._piece(first, Vector3.RIGHT)


# Bars of shingle: long low backs, bent like the stream and thin at the lower end.
func _bars() -> void:
	for bar: Vector4 in BARS:
		var p := Vector2(bar.x, bar.y)
		var way := _shape.flow(p)
		var side := way.orthogonal()
		var middles := PackedVector2Array()
		var widths := PackedFloat32Array()
		for k in 7:
			var t := k / 3.0 - 1.0
			widths.push_back(bar.w * (1.0 - 0.75 * t * t) * _rng.randf_range(0.75, 1.15))
			middles.push_back(p + way * t * bar.z + side * (1.6 * sin(t * 2.4 + bar.x) + _rng.randf_range(-0.8, 0.8)))
			# Three numbers that nothing needs any more. Without them the whole valley would look different.
			_rng.randf_range(-0.25, 0.25)
			_rng.randi()
			_rng.randi()
		_shingle(bar, way, middles, widths)
		for k in 6:
			var q := p + way * _rng.randf_range(-0.85, 0.7) * bar.z + side * _rng.randf_range(-0.5, 0.5) * bar.w
			_stone(q, _rng.randf_range(0.25, 0.75), Shape.WATER + 0.12)
		_stone(p - way * bar.z * 0.98, 1.3, Shape.WATER)
		_wake(p - way * bar.z * 0.98, 1.35)


# One bar through its seven middles, dark along the rim where the river wets it, with pebbles at the water's edge.
func _shingle(bar: Vector4, way: Vector2, middles: PackedVector2Array, widths: PackedFloat32Array) -> void:
	const RIM := 0.45      # metres that stay wet, in from the water
	var around := 128 if Stuff.on() else 64
	var side := way.orthogonal()
	# A place on it: how far round, and how many metres in from the water.
	var spot := func(turn: float, inset: float) -> Vector3:
		var t := -cos(turn) * (1.28 - inset / bar.z)
		var u := clampf(t * 3.0 + 3.0, 0.0, 5.999)
		var k := int(u)
		var middle := middles[k].cubic_interpolate(middles[k + 1], middles[maxi(k - 1, 0)], middles[mini(k + 2, 6)], u - k)
		var wide := lerpf(widths[k], widths[k + 1], smoothstep(0.0, 1.0, u - k))
		var p := middle + way * (t - clampf(t, -1.0, 1.0)) * bar.z - side * wide * (1.0 - inset / bar.w) * signf(sin(turn)) * pow(absf(sin(turn)), 0.6)
		var high := inset * 0.16 if inset < 0.6 else 0.096 + 0.224 * (1.0 - pow(1.0 - (inset - 0.6) / (bar.w - 0.6), 2.0))
		return Vector3(p.x, _g + Shape.WATER + high * (0.6 + 0.4 * minf(wide / bar.w, 1.0) if inset > 0.0 else 1.6), p.y)
	var rings: Array[PackedVector3Array] = []
	for inset: float in [-0.9, -0.3, RIM, 1.0, 1.7, bar.w * 0.72, bar.w]:
		var ring := PackedVector3Array()
		for i in around:
			var a := TAU * i / around
			ring.push_back(spot.call(a, inset + ((0.15 * sin(a * 5.0 + bar.x) + 0.08 * sin(a * 13.0)) * absf(sin(a)) if inset == RIM else 0.0)))
		rings.push_back(ring)
	var batch: Solids = _valley.patch(Vector2(bar.x, bar.y))
	batch.made = MADE_STONES
	batch.skin(rings, PackedColorArray([DAMP, DAMP, DAMP, SHINGLE, SHINGLE, SHINGLE, SHINGLE]), Vector3.RIGHT)
	for n in 30:
		# They lie in families, a large one and a few small ones.
		var luck := func(k: int) -> float: return hash(Vector3i(int(bar.x), n, k)) % 997 / 997.0
		var a: float = TAU * (n / 5 + 0.4 * sin(bar.x + n / 5)) / 6.0 + 0.09 * (n % 5) * (luck.call(0) + 0.4)
		var r: float = 0.17 + 0.07 * luck.call(1) if n % 5 == 0 else 0.06 + 0.06 * luck.call(1)
		_lay(spot.call(a, 0.25 + 1.3 * luck.call(2)) + Vector3.UP * r * 0.12, Vector3(r * 1.25, r * 0.6, r), TAU * luck.call(3), STONES[n % 3], n % 4, 0)


static func _flat(p: Vector2) -> Vector3:
	return Vector3(p.x, 0, p.y)


# `close`: on the town's side, where people stand.
func _stone(p: Vector2, size: float, high: float, close := false) -> void:
	_lay(Vector3(p.x, _g + high + size * 0.12, p.y), Vector3(size * _rng.randf_range(0.9, 1.35), size * _rng.randf_range(0.55, 0.8), size), _rng.randf() * TAU,
			STONES[_rng.randi() % STONES.size()], _rng.randi() % 4, 2 if close and size > 0.4 else 1 if close or size > 0.6 else 0)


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
				_stone(q, size, maxf(_shape.height(q), Shape.WATER - size * 0.15), side > 0.0)
				if d < -0.8 and size > 0.45:
					_wake(q, size * 1.05)


# --- moving water ------------------------------------------------------------------------------------

func _flat_piece(at: Vector3, way: Vector2, part: int, low: Vector2, high: Vector2, extra: float) -> void:
	var tint := Color(part * 0.25, 0, 0)
	var first: int = _spill.points.size()
	for corner: Vector2 in [Vector2(low.x, low.y), Vector2(high.x, low.y), Vector2(low.x, high.y), Vector2(high.x, high.y)]:
		_spill.spot(at + _flat(way * corner.y + way.orthogonal() * corner.x), Vector3.UP, tint, corner, Vector2(extra, 0))
	_spill.index.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2])


func _wake(p: Vector2, r: float) -> void:
	_flat_piece(Vector3(p.x, _g + Shape.WATER + 0.015, p.y), _shape.flow(p), WAKE, Vector2(-2.6, -2.2) * r, Vector2(2.6, 4.4) * r, r)


# The drains run out under the edge of the town. Every so often a pipe in the bank lets them into the river.
func _drains(green: RefCounted) -> void:
	var town := Shape.TOWN
	var mouth := _mouth()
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
		_outfall(foot, way, mouth, green)


# A cast block with round edges. It stands on `foot`.
static func _block(b: Solids, foot: Vector3, size: Vector3, r: float, tint: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for step: Vector2 in [Vector2(0, 0), Vector2(0, size.y - r), Vector2(r * 0.3, size.y - r * 0.3), Vector2(r, size.y), Vector2(minf(size.x, size.z) * 0.5, size.y)]:
		var ring := PackedVector3Array()
		for p in Solids.plate(Vector2(size.x, size.z) - Vector2.ONE * step.x * 2.0, maxf(r - step.x, 0.0), 1):
			ring.push_back(foot + Vector3(p.x, step.y, -p.y))
		rings.push_back(ring)
		tints.push_back(tint)
	b.skin(rings, tints, Vector3.RIGHT if size.x > size.z else Vector3.BACK)


# The mouth of a drain, drawn once: x along the bank, y up from the water, z out over the river. A wall under a
# coping, wings that hold the bank back, an apron against the scour, and a pipe behind a grille.
static func _mouth() -> Solids:
	const LONG := 1.56          # of a wing
	const PIPE := Vector3(0, 1.10, -0.31)
	var sides := 44 if Stuff.on() else 28      # round the pipe, on the PC and on the Quest
	var pale := CONCRETE.lightened(0.18)
	var damp := CONCRETE.darkened(0.12)
	var b := Solids.new()
	b.made = MADE
	# The wall is cast in lifts. The cut edges leave a joint between two of them.
	b.edge = 0.014
	b.box(Vector3(0, -0.13, -0.55), Vector3(3.06, 0.94, 0.56), damp)
	for k in 2:
		b.box(Vector3(0, 0.68 + 0.68 * k, -0.55), Vector3(3.0, 0.68, 0.5), CONCRETE)
	_block(b, Vector3(0, 1.70, -0.55), Vector3(3.3, 0.14, 0.7), 0.035, pale)
	for s: float in [-1.0, 1.0]:
		var along := Vector3(0.928, 0, 0.374 * s)
		b.frame = Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), Vector3(s * 1.46, 0, -0.55))
		var top := func(x: float) -> float: return lerpf(1.64, 0.60, absf(x) / LONG)
		var low := minf(s * LONG, 0.0)
		var high := maxf(s * LONG, 0.0)
		b.box(Vector3(s * LONG * 0.5, -0.13, 0), Vector3(LONG, 0.94, 0.40), damp)
		b.face(Vector3(low, 0.3, 0.15), Vector3(high, 0.3, 0.15), Vector3(high, top.call(high), 0.15), CONCRETE, Vector3(low, top.call(low), 0.15))
		b.face(Vector3(high, 0.3, -0.15), Vector3(low, 0.3, -0.15), Vector3(low, top.call(low), -0.15), CONCRETE, Vector3(high, top.call(high), -0.15))
		var rake: Array[PackedVector3Array] = []
		for x: float in [low - 0.08 * float(s > 0.0), high + 0.08 * float(s < 0.0)]:
			var ring := PackedVector3Array()
			for p in Solids.plate(Vector2(0.40, 0.13), 0.035, 2):
				ring.push_back(Vector3(x, top.call(clampf(x, low, high)) + p.y, -p.x))
			rake.push_back(ring)
		b.skin(rake, PackedColorArray([pale, pale]))
		b.box(Vector3(s * LONG, -0.13, 0), Vector3(0.50, 0.94, 0.50), damp)
		_block(b, Vector3(s * LONG, 0.30, 0), Vector3(0.44, 0.34, 0.44), 0.03, CONCRETE)
		_block(b, Vector3(s * LONG, 0.62, 0), Vector3(0.56, 0.13, 0.56), 0.05, pale)
		_weep(b, Vector3(s * 0.86, 0.56, 0.15))
		b.frame = Transform3D.IDENTITY
		_block(b, Vector3(s * 1.68, 0.08, 0.38), Vector3(0.18, 0.17, 1.40), 0.045, CONCRETE)
	_weep(b, Vector3(-1.18, 0.60, -0.30))
	# The apron, with teeth that break the rush of the water.
	_block(b, Vector3(0, -0.21, 0.35), Vector3(3.6, 0.32, 1.6), 0.05, damp)
	for k in 3:
		_block(b, Vector3(0.62 * (k - 1), 0.09, 0.90), Vector3(0.27, 0.19, 0.22), 0.045, CONCRETE)

	# A short length of pipe with a collar. It gets darker the further one looks in.
	b.turn(PIPE, Vector3.BACK, [CONCRETE.lightened(0.10), Vector2(0.80, 0), Vector2(0.775, 0.04), Vector2(0.70, 0.065), Vector2(0.69, 0.16),
			Vector2(0.735, 0.185), Vector2(0.745, 0.21), Vector2(0.745, 0.345), Vector2(0.727, 0.377), Vector2(0.70, 0.385), Vector2(0.595, 0.385), Vector2(0.565, 0.365),
			DARK, Vector2(0.55, 0.05), Vector2(0, 0.045)], sides)
	var last := b._points.size() - 4 * sides
	for i in 4 * sides:
		b._colors[last + i] = CONCRETE.darkened(0.30) if i < sides else DARK.darkened(0.55)
	# The grille: round bars in a ring that four ears hold to the collar.
	var front := PIPE + Vector3(0, 0, 0.385)
	b.turn(front, Vector3.BACK, [IRON, Vector2(0.658, 0), Vector2(0.656, 0.024), Vector2(0.644, 0.032), Vector2(0.618, 0.032), Vector2(0.606, 0.024), Vector2(0.604, 0)], sides)
	for k in range(-2, 3):
		var up := Vector3(0, sqrt(0.61 * 0.61 - 0.04 * k * k), 0)
		b.strut(front + Vector3(k * 0.20, 0, 0.012) - up, front + Vector3(k * 0.20, 0, 0.012) + up, 0.022, IRON, 10)
	for y: float in [-0.23, 0.23]:
		b.strut(front + Vector3(-0.565, y, -0.012), front + Vector3(0.565, y, -0.012), 0.014, IRON, 8)
	b.edge = 0.004
	for k in 4:
		b.frame = Transform3D(Basis(Vector3.BACK, TAU * (k + 0.5) / 4.0), front)
		b.box(Vector3(0.678, 0, 0.009), Vector3(0.075, 0.080, 0.018), IRON)
		b.turn(Vector3(0.692, 0, 0.016), Vector3.BACK, [IRON, Vector2(0.021, 0), Vector2(0.021, 0.012), Vector2(0.012, 0.018), Vector2(0, 0.019)], 8)
	b.frame = Transform3D.IDENTITY
	# Steps for whoever clears the grille.
	for k in 4:
		var y := 0.50 + 0.31 * k
		b.pipe(Solids.bend([Vector3(1.00, y, -0.31), Vector3(1.00, y, -0.17), Vector3(1.34, y, -0.17), Vector3(1.34, y, -0.31)], 0.045, 0.8), 0.014, 0.014, IRON, 6)
	return b


# The end of a small pipe that lets the water out of the bank behind the wall.
static func _weep(b: Solids, at: Vector3) -> void:
	b.turn(at, Vector3.BACK, [CONCRETE.lightened(0.10), Vector2(0.060, 0), Vector2(0.060, 0.022), Vector2(0.052, 0.030), Vector2(0.038, 0.030), DARK, Vector2(0.034, 0.004), Vector2(0, 0.004)], 12)


# Turf is heaped over the pipe behind the wall, in the lawn's own green. It rises out of the bank, so it has no rim of its own.
func _heap(batch: Solids, place: Transform3D, green: RefCounted) -> void:
	const ACROSS := 17
	const DEEP := 9
	var points: Array[Vector3] = []
	var feet := PackedInt32Array()      # in each column, the first row where the bank is the higher one again
	feet.resize(ACROSS)
	feet.fill(DEEP - 1)
	for j in DEEP:
		for i in ACROSS:
			var x := lerpf(-3.8, 3.8, i / (ACROSS - 1.0))
			var out := absf(x)
			var z := -0.62 + 0.40 * clampf(out - 1.46, 0.0, 1.45) - 0.55 * j
			var at := place * Vector3(x, 0, z)
			var bank := _shape.height(Vector2(at.x, at.z)) - Shape.WATER - 0.03
			var heap := lerpf(1.60, 0.52, clampf((out - 1.35) / 1.55, 0.0, 1.0)) - 1.1 * smoothstep(2.9, 3.8, out)
			heap = lerpf(heap, -0.4, smoothstep(0.35, 1.0, j / (DEEP - 1.0)))
			if bank > heap:
				feet[i] = mini(feet[i], j)
			var k := clampf(0.5 + 0.5 * (bank - heap) / 0.35, 0.0, 1.0)
			points.push_back(place * Vector3(x, lerpf(heap, bank, k) + 0.35 * k * (1.0 - k), z))
	var first := batch._points.size()
	for j in DEEP:
		for i in ACROSS:
			var across := points[j * ACROSS + mini(i + 1, ACROSS - 1)] - points[j * ACROSS + maxi(i - 1, 0)]
			var back := points[mini(j + 1, DEEP - 1) * ACROSS + i] - points[maxi(j - 1, 0) * ACROSS + i]
			batch._points.push_back(points[j * ACROSS + i])
			batch._normals.push_back(across.cross(back).normalized())
			batch._colors.push_back(_valley.TURF.lerp(_valley.BANK, 0.55))
	for j in DEEP - 1:
		for i in ACROSS - 1:
			var a := first + j * ACROSS + i
			batch._indices.append_array([a, a + ACROSS, a + 1, a + 1, a + ACROSS, a + ACROSS + 1])
	# Long grass round its foot, where a mower does not reach.
	for k in 9:
		var i := 2 + roundi(k * 1.5)
		var tuft := points[feet[i] * ACROSS + i] - place.basis.z * 0.4 * absf(sin(k * 2.4))
		tuft.y = maxf(tuft.y, _at(Vector2(tuft.x, tuft.z)).y) - 0.02
		green.add(&"tuft", tuft, k * 2.4, 0.9 + 0.25 * sin(k * 1.7), k)


# x along the bank, y up from the water, z out over the river.
func _outfall(foot: Vector2, way: Vector2, mouth: Solids, green: RefCounted) -> void:
	var batch: Solids = _valley.patch(foot)
	var place := Transform3D(Basis(Vector3(way.y, 0, -way.x), Vector3.UP, _flat(way)), Vector3(foot.x, _g + Shape.WATER, foot.y))
	mouth.stamp(batch, place)
	_heap(batch, place, green)
	_rng.randi()      # the heap was a lump of its own luck once, and the stones after it keep theirs
	# Stones at the feet of the wings, where the river would eat into the bank.
	const TOE: Array[Vector3] = [Vector3(2.22, 0.62, 0.42), Vector3(3.36, 0.30, 0.34)]
	for n in 4:
		var toe := TOE[n % 2]
		var dice := hash(Vector2i(foot)) / (n + 1)
		var at := place * Vector3(toe.x * (1.0 if n < 2 else -1.0) + 0.0016 * (dice % 100), toe.z * 0.05, toe.y + 0.002 * (dice / 100 % 100))
		_lay(at, toe.z * Vector3(1.25, 0.70, 1.0), dice % 628 * 0.01, STONES[dice % 3], dice % 4, 1)
	# The pour leaves the lip and falls in a curve to the river.
	const STEPS := 7
	var first: int = _spill.points.size()
	for k in STEPS + 1:
		var t := k / float(STEPS)
		var p := Vector3(0, 0.62 - 0.9 * t * t, 0.02 + 0.95 * t)
		for s: float in [-0.55, 0.55]:
			_spill.spot(place * (p + Vector3.RIGHT * s), place.basis.z, Color(POUR * 0.25, 0, 0), Vector2(s, t * 1.5), Vector2(t, 0))
		if k < STEPS:
			var i := first + k * 2
			_spill.index.append_array([i, i + 1, i + 2, i + 1, i + 3, i + 2])
	var landing := place * Vector3(0, 0.02, 0.85)
	var drift := (way + _shape.flow(foot + way * 4.0) * 0.8).normalized()
	_flat_piece(landing, drift, LANDING, Vector2(-2.4, -0.3), Vector2(2.4, 5.0), 0.0)
	_valley.voice(place * Vector3(0, 0.6, 0.5))
