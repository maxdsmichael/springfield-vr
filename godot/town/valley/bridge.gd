## The road bridge at the end of Power Avenue: two steel arches between stone piers, with a girder span at
## either end. It is closed because the painters are half way over it.
##
## x runs from the edge of town to the far bank, y up from the street grade and z across the deck.
extends RefCounted

const Solids := preload("res://town/exteriors/solids.gd")
const AT := Vector2(314, 173)
const LONG := 62.0
const PIERS := [12.0, 50.0]
const HALF := 3.75        # from the middle of the deck to an arch
const RISE := 8.0
const NEW := Color("#4f9d8c")
const OLD := Color("#b2573f")
const STONE := Color("#b8a59b")
const PALE := Color("#d2c3b4")
const STEEL := Color("#5b5d74")
const IRON := Color("#35344b")
const WOOD := Color("#a96a41")
const ROAD := Color("#63668b")
const WHITE := Color(1.0, 0.949, 0.784, 0.5)      # road paint, as in roads.gd
# What each colour is painted on (docs/materials.md). STEEL is the dull structure under the deck and its joints.
const MADE := {
	NEW: "painted_metal", OLD: "painted_metal", STONE: "stone", PALE: "stone", STEEL: "iron", IRON: "iron",
	WOOD: "timber", Color("#fff6e4"): "painted_wood", Color("#dd5a34"): "painted_wood",    # the striped boards
}
# Among the painters PALE is a pot of paint, and a shade of it the sheet.
const MADE_CRADLE := {
	WOOD: "timber", IRON: "iron", STEEL: "galvanised", NEW: "painted_metal", OLD: "painted_metal",
	PALE: "painted_metal", Color("#dbcfc3"): "denim",
}
const BRUSH := 27.0       # the new paint has come this far

var lamps := PackedVector3Array()      # world positions, for their light on the water
var _b := Solids.new()
var _g := 0.0
var _far := 0.0           # how high the other bank is


func build(valley: Node3D, lit: Solids) -> void:
	var town: Node = valley._town
	_g = town.terrain.G
	_far = valley.shape.height(AT + Vector2(LONG, 0)) + 0.16
	var place := Transform3D(Basis.IDENTITY, Vector3(AT.x, _g, AT.y))
	_b.frame = place
	_b.made = MADE
	lit.frame = place
	_approach(valley, town)
	_deck(valley, place)
	_stone()
	_girders()
	_arches()
	_railings()
	_lights(lit)
	_painters()
	_closed()
	_b.bake(valley, "Bridge", town.landscape.outdoors, 0)
	lit.frame = Transform3D.IDENTITY
	_solid(valley, place)


func _y(x: float) -> float:
	var t := x / LONG
	return lerpf(0.03, _far, smoothstep(0.0, 1.0, t)) + 1.25 * pow(sin(PI * t), 2.0)


func _arch(x: float) -> float:
	var t := (x - 31.0) / 19.0
	return _y(x) - 0.25 + RISE * (1.0 - t * t)


func _paint(x: float) -> Color:
	return NEW if x < BRUSH else OLD


# The avenue goes on over the pavement to the bridge. It climbs the kerb on a short ramp.
func _approach(valley: Node3D, town: Node) -> void:
	var road := preload("res://town/exteriors/batch.gd").new()
	road.land = town.terrain
	road.frame.origin = Vector3(AT.x, _g, AT.y)
	# Distance from the edge of town, half the width, height.
	var rows := [Vector3(-7.75, 5.9, -0.135), Vector3(-6.45, 5.4, 0.022), Vector3(-5.6, 4.6, 0.026), Vector3(-4.6, 3.9, 0.028),
			Vector3(-3.2, 3.5, 0.03), Vector3(0.1, 3.3, 0.03)]
	for i in rows.size() - 1:
		var a: Vector3 = rows[i]
		var b: Vector3 = rows[i + 1]
		road.face(Vector3(a.x, a.z, a.y), Vector3(b.x, b.z, b.y), Vector3(b.x, b.z, -b.y), ROAD, Vector3(a.x, a.z, -a.y))
	road.face(Vector3(-3.0, 0.034, 3.0), Vector3(-2.55, 0.034, 3.0), Vector3(-2.55, 0.034, 0.1), WHITE, Vector3(-3.0, 0.034, 0.1))
	road.bake(valley, "Bridge approach", town.landscape.asphalt, 0)


func _deck(valley: Node3D, place: Transform3D) -> void:
	var road := preload("res://town/exteriors/batch.gd").new()
	road.frame = place
	for i in 31:
		var x := i * 2.0
		road.face(Vector3(x, _y(x), 2.95), Vector3(x + 2, _y(x + 2), 2.95), Vector3(x + 2, _y(x + 2), -2.95), ROAD, Vector3(x, _y(x), -2.95))
		if i % 2 == 0:
			road.face(Vector3(x, _y(x) + 0.006, 0.07), Vector3(x + 1.6, _y(x + 1.6) + 0.006, 0.07), Vector3(x + 1.6, _y(x + 1.6) + 0.006, -0.07),
					Color(1.0, 0.792, 0.349, 0.5), Vector3(x, _y(x) + 0.006, -0.07))
	road.bake(valley, "Bridge deck", valley._town.landscape.asphalt, 0)
	# Kerbs and a footway on each side, and the comb joints where one span meets the next.
	for i in 31:
		var x := i * 2.0
		for s: float in [-1.0, 1.0]:
			_beam(Vector3(x, _y(x) + 0.02, s * 3.35), Vector3(x + 2, _y(x + 2) + 0.02, s * 3.35), 0.24, 0.84, PALE.darkened(0.08))
	for x: float in [0.12, PIERS[0], PIERS[1], LONG - 0.12]:
		for k in 2:
			_b.box(Vector3(x - 0.12 + 0.24 * k, _y(x) + 0.006, 0), Vector3(0.14, 0.03, 5.86), STEEL.lightened(0.2 * k))
		_b.box(Vector3(x, _y(x) + 0.004, 0), Vector3(0.10, 0.012, 5.86), IRON)


# A straight member with a square section between two points.
func _beam(a: Vector3, b: Vector3, tall: float, wide: float, tint: Color) -> void:
	var saved := _b.frame
	var way := (b - a).normalized()
	var side := way.cross(Vector3.UP).normalized() if absf(way.y) < 0.98 else Vector3.BACK
	_b.frame = saved * Transform3D(Basis(way, side.cross(way), side), (a + b) * 0.5)
	_b.box(Vector3.ZERO, Vector3(a.distance_to(b) + 0.02, tall, wide), tint)
	_b.frame = saved


func _stone() -> void:
	# Abutments, with walls that hold the bank on either side.
	for end in 2:
		var x := 0.7 if end == 0 else LONG - 0.7
		var top := _y(x) - 0.12
		_b.box(Vector3(x, top * 0.5 - 1.6, 0), Vector3(1.4, top + 3.2, 8.7), STONE)
		_b.box(Vector3(x, top - 0.16, 0), Vector3(1.62, 0.30, 8.95), PALE)
		var way := 1.0 if end == 0 else -1.0
		for s: float in [-1.0, 1.0]:
			for k in 5:
				var z := s * (4.8 + k * 1.0)
				var high := top - 0.10 - k * 0.34
				_b.box(Vector3(x + way * k * 0.30, high * 0.5 - 1.6, z), Vector3(0.9, high + 3.2, 1.04), STONE.darkened(0.03 * (k % 2)))
				_b.box(Vector3(x + way * k * 0.30, high + 0.06, z), Vector3(1.06, 0.14, 1.06), PALE)
	# Piers with a pointed nose up and down the stream, in three courses.
	for x: float in PIERS:
		var top := _y(x) - 0.62
		var courses := [[-4.0, 1.35], [-0.55, 1.35], [-0.55, 1.12], [top - 0.3, 1.0], [top - 0.3, 1.22], [top, 1.22]]
		for k in courses.size() - 1:
			var low: Array = courses[k]
			var high: Array = courses[k + 1]
			var a := _nose(x, low[0], low[1])
			var b := _nose(x, high[0], high[1])
			var tint := PALE if k == 4 or k == 1 else STONE.darkened(0.12) if k == 0 else STONE
			for i in 6:
				var j := (i + 1) % 6
				_b.face(a[i], a[j], b[j], tint.darkened(0.05 * (i % 2)), b[i])
		var lid := _nose(x, top, 1.22)
		_b.face(lid[0], lid[1], lid[2], PALE, lid[3])
		_b.face(lid[0], lid[3], lid[4], PALE, lid[5])


# Six corners round a pier, counterclockwise from above.
func _nose(x: float, y: float, half: float) -> PackedVector3Array:
	const LONG_HALF := 4.3
	return PackedVector3Array([Vector3(x - half, y, LONG_HALF), Vector3(x, y, LONG_HALF + half * 1.25), Vector3(x + half, y, LONG_HALF),
			Vector3(x + half, y, -LONG_HALF), Vector3(x, y, -LONG_HALF - half * 1.25), Vector3(x - half, y, -LONG_HALF)])


func _girders() -> void:
	for i in 31:
		var x := i * 2.0
		for s: float in [-1.0, 1.0]:
			var tint := _paint(x)
			var a := Vector3(x, _y(x) - 0.30, s * HALF)
			var b := Vector3(x + 2, _y(x + 2) - 0.30, s * HALF)
			_beam(a, b, 0.56, 0.16, tint.darkened(0.10))
			_beam(a + Vector3.UP * 0.27, b + Vector3.UP * 0.27, 0.09, 0.34, tint)
			_beam(a - Vector3.UP * 0.27, b - Vector3.UP * 0.27, 0.09, 0.34, tint.darkened(0.18))
			_b.box(Vector3(x + 1, _y(x + 1) - 0.30, s * (HALF + 0.10)), Vector3(0.10, 0.46, 0.12), tint.darkened(0.03))
		_b.box(Vector3(x + 1, _y(x + 1) - 0.42, 0), Vector3(0.24, 0.42, 7.3), STEEL.darkened(0.25))
		_b.box(Vector3(x + 1, _y(x + 1) - 0.14, 0), Vector3(2.0, 0.12, 6.6), STEEL.darkened(0.45))


func _arches() -> void:
	const STEPS := 24
	var span: float = PIERS[1] - PIERS[0]
	for i in STEPS:
		var x0: float = PIERS[0] + span * i / STEPS
		var x1: float = PIERS[0] + span * (i + 1) / STEPS
		for s: float in [-1.0, 1.0]:
			var a := Vector3(x0, _arch(x0), s * HALF)
			var b := Vector3(x1, _arch(x1), s * HALF)
			var tint := _paint((x0 + x1) * 0.5)
			# A box with a wider plate above and below, deeper towards the piers.
			var deep := 0.44 + 0.34 * absf(i + 0.5 - STEPS * 0.5) / (STEPS * 0.5)
			var out := (b - a).normalized().cross(Vector3(0, 0, -1))
			_beam(a, b, deep, 0.28, tint.darkened(0.08))
			_beam(a + out * deep * 0.5, b + out * deep * 0.5, 0.10, 0.50, tint.lightened(0.05))
			_beam(a - out * deep * 0.5, b - out * deep * 0.5, 0.10, 0.50, tint.darkened(0.14))
	# Hangers down to the deck, and bracing over the road where a lorry clears it.
	for i in range(1, 12):
		var x: float = PIERS[0] + span * i / 12.0
		var top := _arch(x)
		for s: float in [-1.0, 1.0]:
			for k: float in [-0.13, 0.13]:
				_b.strut(Vector3(x + k, _y(x) - 0.1, s * HALF), Vector3(x + k, top - 0.1, s * HALF), 0.035, _paint(x).darkened(0.05), 5)
			_b.box(Vector3(x, _y(x) + 0.28, s * HALF), Vector3(0.46, 0.34, 0.12), _paint(x).darkened(0.12))
		if top - _y(x) < 4.9:
			continue
		_beam(Vector3(x, top - 0.05, -HALF), Vector3(x, top - 0.05, HALF), 0.34, 0.26, _paint(x).darkened(0.04))
		var on: float = PIERS[0] + span * (i + 1) / 12.0
		if _arch(on) - _y(on) > 4.9 and i < 11:
			for s: float in [-1.0, 1.0]:
				_beam(Vector3(x, top - 0.1, s * HALF), Vector3(on, _arch(on) - 0.1, -s * HALF), 0.12, 0.12, _paint(x).darkened(0.10))
	# The first and last frames are portals with a curved knee, and the near one carries the name.
	for i: int in [3, 9]:
		var x: float = PIERS[0] + span * i / 12.0
		var under := _arch(x) - 0.2
		for s: float in [-1.0, 1.0]:
			for k in 4:
				var p := func(t: float) -> Vector3: return Vector3(x, under - 1.5 + 1.5 * sin(t * PI * 0.5), s * (HALF - 1.5 + 1.5 * cos(t * PI * 0.5)))
				_beam(p.call(k / 4.0), p.call((k + 1) / 4.0), 0.12, 0.20, _paint(x).darkened(0.12))
	var name_at: float = PIERS[0] + span * 3 / 12.0
	var board := _arch(name_at) - 0.05
	var saved := _b.frame
	_b.frame = saved * Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(name_at - 0.16, board, 0))
	_b.made = {}      # a painted sign, not stone like the piers
	_b.box(Vector3.ZERO, Vector3(4.4, 0.62, 0.08), PALE)
	_b.lettering("EASTERN BRIDGE", Vector3(0, 0, 0.045), 3.9, 0.36, IRON)
	_b.made = MADE
	_b.frame = saved


func _railings() -> void:
	for s: float in [-1.0, 1.0]:
		var z := s * (HALF - 0.16)
		for i in 32:
			var x := minf(i * 2.0, LONG)
			_b.box(Vector3(x, _y(x) + 0.62, z), Vector3(0.09, 1.02, 0.09), _paint(x).darkened(0.10))
			if i == 31:
				continue
			for high: float in [0.38, 0.62, 0.86]:
				_beam(Vector3(x, _y(x) + high, z), Vector3(x + 2, _y(x + 2) + high, z), 0.045, 0.045, _paint(x).darkened(0.05))
			_beam(Vector3(x, _y(x) + 1.13, z), Vector3(x + 2, _y(x + 2) + 1.13, z), 0.08, 0.15, _paint(x).lightened(0.04))


func _lights(lit: Solids) -> void:
	# Stone posts at the town end, iron ones on the piers.
	var spots := [Vector3(-0.32, 0, 4.3), Vector3(-0.32, 0, -4.3)]
	for p: Vector3 in spots:
		_b.box(p + Vector3.UP * 0.75, Vector3(0.74, 1.7, 0.74), STONE)
		_b.box(p + Vector3.UP * 0.16, Vector3(0.86, 0.40, 0.86), STONE.darkened(0.10))
		_b.box(p + Vector3.UP * 1.66, Vector3(0.94, 0.16, 0.94), PALE)
		_lamp(lit, p + Vector3.UP * 1.74, 0.9)
	for x: float in PIERS + [LONG + 0.3]:
		for s: float in [-1.0, 1.0]:
			_lamp(lit, Vector3(x, _y(minf(x, LONG)) - 0.68, s * (HALF + 0.42)), 3.58)


func _lamp(lit: Solids, foot: Vector3, tall: float) -> void:
	lamps.push_back(_b.frame * post(_b, lit, foot, tall))


# A post with a globe on it. Returns the middle of the globe.
static func post(_b: Solids, lit: Solids, foot: Vector3, tall: float) -> Vector3:
	_b.turn(foot, Vector3.UP, [IRON, Vector2(0, 0), Vector2(0.17, 0), Vector2(0.15, 0.16), Vector2(0.07, 0.30), Vector2(0.05, tall - 0.08),
			Vector2(0.13, tall), Vector2(0, tall + 0.01)], 9)
	var globe := foot + Vector3.UP * (tall + 0.22)
	lit.ball(globe, Vector3(0.21, 0.25, 0.21), Color("#fff4d8"), 12, 7)
	_b.turn(globe + Vector3.UP * 0.19, Vector3.UP, [IRON, Vector2(0, 0), Vector2(0.13, 0), Vector2(0.09, 0.07), Vector2(0.02, 0.10), Vector2(0, 0.17)], 9)
	return globe


# A cradle hangs from each arch where the new paint stops.
func _painters() -> void:
	_b.made = MADE_CRADLE
	for s: float in [-1.0, 1.0]:
		var x := BRUSH + (0.9 if s > 0.0 else -0.6)
		var hook := _arch(x) + 0.35
		var floor_at := _arch(x) - 1.55
		var z := s * (HALF + 0.72)
		_b.box(Vector3(x, floor_at, z), Vector3(3.6, 0.07, 0.72), WOOD)
		for k: float in [-1.7, 1.7]:
			_b.strut(Vector3(x + k, floor_at, z), Vector3(x + k * 0.9, hook, z - s * 0.5), 0.018, IRON, 4)
			for e: float in [-0.33, 0.33]:
				_b.box(Vector3(x + k, floor_at + 0.5, z + e), Vector3(0.05, 1.0, 0.05), STEEL)
		for high: float in [0.55, 0.98]:
			_b.box(Vector3(x, floor_at + high, z + s * 0.33), Vector3(3.4, 0.05, 0.05), WOOD.lightened(0.15))
		for k in 3:
			_b.turn(Vector3(x - 0.9 + k * 0.62, floor_at + 0.03, z), Vector3.UP, [[NEW, PALE, OLD][k], Vector2(0.15, 0), Vector2(0.15, 0.32),
					Color(NEW).lightened(0.1), Vector2(0, 0.32)], 9)
		# A sheet hangs over the rail to keep the river clean.
		_b.box(Vector3(x + 0.4, floor_at + 0.42, z + s * 0.37), Vector3(1.5, 1.06, 0.03), PALE.lightened(0.2))
	_b.made = MADE


# Striped boards across both lanes, and a sign that says why.
func _closed() -> void:
	var saved := _b.frame
	for s: float in [-1.0, 1.0]:
		_b.frame = saved * Transform3D(Basis(Vector3.UP, -PI / 2 + s * 0.07), Vector3(-1.05, 0.03, s * 1.62))
		for k: float in [-1.12, 1.12]:
			_b.box(Vector3(k, 0.68, 0), Vector3(0.08, 1.36, 0.08), WOOD)
			_b.box(Vector3(k, 0.05, 0), Vector3(0.10, 0.10, 0.95), WOOD.darkened(0.12))
		for high: float in [0.48, 0.86, 1.24]:
			_b.box(Vector3(0, high, 0.06), Vector3(2.76, 0.25, 0.05), Color("#fff6e4"))
			for i in 5:
				var a := Vector3(-1.32 + i * 0.54, high - 0.125, 0.087)
				var lean := Vector3(0.24, 0.25, 0)
				_b.face(a, a + Vector3.RIGHT * 0.26, a + Vector3.RIGHT * 0.26 + lean, Color("#dd5a34"), a + lean)
	_b.frame = saved * Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-0.72, 0.03, 0))
	for k: float in [-0.62, 0.62]:
		_b.box(Vector3(k, 1.1, -0.05), Vector3(0.08, 2.2, 0.08), IRON)
	_b.box(Vector3(0, 1.95, 0), Vector3(1.76, 0.94, 0.05), IRON)
	_b.box(Vector3(0, 1.95, 0.012), Vector3(1.68, 0.86, 0.05), Color("#ffca45"))
	_b.lettering("BRIDGE CLOSED", Vector3(0, 2.13, 0.04), 1.48, 0.27, IRON)
	_b.lettering("WET PAINT", Vector3(0, 1.76, 0.04), 1.1, 0.23, IRON)
	_b.frame = saved


func _solid(valley: Node3D, place: Transform3D) -> void:
	for box: Array in [[Vector3(-1.05, 0.7, 0), Vector3(0.6, 1.4, 6.1)], [Vector3(-0.32, 0.87, 4.3), Vector3(0.86, 1.74, 0.86)],
			[Vector3(-0.32, 0.87, -4.3), Vector3(0.86, 1.74, 0.86)]]:
		valley.solid(place.translated_local(box[0]), box[1])
