## What you find where a street runs out: a guard rail with a chevron board, a paved overlook with a bench and
## a telescope, or a field gate with a track behind it. Between them a low rail follows the edge of the lawn.
##
## Everything is laid out on the flat and draped over the verge by the batch. Here x runs along the edge of
## town, z back towards the street: 0 is the edge, 4.1 the pavement.
extends RefCounted

const Solids := preload("res://town/exteriors/solids.gd")
const Shape := preload("res://town/valley/shape.gd")
const Bridge := preload("res://town/valley/bridge.gd")

const IRON := Color("#35344b")
const STEEL := Color("#a9b0bf")
const POST := Color("#7b5b45")
const RAIL := Color("#a47a58")
const WOOD := Color("#a9623c")
const PAVER := Color("#c79a80")
const BORDER := Color("#a4604c")
const STONE := Color("#c9bcae")
const YELLOW := Color("#ffca45")
const CREAM := Color("#fff2d8")
const GREEN := Color("#3d7a5c")
const SOIL := Color("#5b4030")
# What each colour is painted on (docs/materials.md). The paving and the boards you read stay plain.
const MADE := {
	IRON: "iron", STEEL: "galvanised", POST: "timber", RAIL: "timber", WOOD: "timber", STONE: "stone", SOIL: "soil",
	Color(0.707373, 0.572314, 0.462980): "timber",    # RAIL.lightened(0.18), which the gate shades again
	Color("#c6463a"): "painted_metal", Color("#8fa3b8"): "painted_metal", Color("#7fc0dd"): "glass",    # the telescope
}

enum { RAILING, VIEW, GATE, BRIDGE }
# North from west to east, east from north to south, south and west the same way as the streets are listed.
const NORTH := [RAILING, GATE, RAILING, GATE, RAILING, GATE, RAILING, RAILING]
const EAST := [RAILING, VIEW, RAILING, VIEW, BRIDGE, VIEW, RAILING]
const SOUTH := [RAILING, VIEW, RAILING, VIEW, VIEW, RAILING, VIEW, RAILING]
const WEST := [RAILING, RAILING, VIEW, RAILING, VIEW, VIEW, RAILING]
const VIEWS := ["SCENIC OVERLOOK", "RIVER WALK", "NO DIVING"]

var _valley: Node3D
var _town: Node
var _green: RefCounted
var _b: Solids            # whichever stretch is being built
var _floor: Solids        # and what lies flat on its ground, which casts no shadow
var _gaps := {}           # by edge: where the low rail stops
var _g := 0.0
var _views := 0


func build(valley: Node3D, green: RefCounted) -> void:
	_valley = valley
	_town = valley._town
	_green = green
	_g = _town.terrain.G
	var xs: Array = _town.roads.xs
	var zs: Array = _town.roads.zs
	var low := Shape.TOWN.position
	var high := Shape.TOWN.end
	# Edge, its plans, where each street meets it, and which way the town lies.
	for side: Array in [["north", NORTH, xs, Vector2(0, low.y), PI * 0.0], ["east", EAST, zs, Vector2(high.x, 0), -PI / 2],
			["south", SOUTH, xs, Vector2(0, high.y), PI], ["west", WEST, zs, Vector2(low.x, 0), PI / 2]]:
		_gaps[side[0]] = []
		for i in side[2].size():
			var line: float = side[2][i]
			var at := Vector2(line, side[3].y) if side[0] in ["north", "south"] else Vector2(side[3].x, line)
			_b = Solids.new()
			_b.made = MADE
			_b.land = _town.terrain
			_b.frame = Transform3D(Basis(Vector3.UP, side[4]), Vector3(at.x, _g, at.y))
			_floor = Solids.new()
			_floor.land = _b.land
			_floor.frame = _b.frame
			match side[1][i]:
				RAILING:
					_railing(side[0] == "north")
					_lamp(Vector3(-4.6, 0, 2.5))
					_gaps[side[0]].append(Vector2(line - 5.6, line + 5.6))
				VIEW:
					_overlook()
					_lamp(Vector3(-3.15, 0, 3.5))
					_gaps[side[0]].append(Vector2(line - 5.0, line + 5.0))
				GATE:
					_field_gate()
					_gaps[side[0]].append(Vector2(line - 3.2, line + 3.2))
				BRIDGE:
					_gaps[side[0]].append(Vector2(line - 5.0, line + 5.0))
					continue
			_b.bake(valley, "Street end %s %d" % [side[0], i], _town.landscape.outdoors, 0)
			if _floor._points:
				_floor.bake(valley, "Paving %s %d" % [side[0], i], _town.landscape.outdoors, 0)
				(valley.get_child(-1) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gaps.north.append(Vector2(Shape.Site.YARD.position.x, Shape.Site.YARD.end.x))
	_fence("north", Vector2(low.x, low.y), Vector2.RIGHT, Shape.TOWN.size.x, low.x, true)
	_fence("east", Vector2(high.x, low.y), Vector2.DOWN, Shape.TOWN.size.y, low.y, false)
	_fence("south", Vector2(low.x, high.y), Vector2.RIGHT, Shape.TOWN.size.x, low.x, false)
	_fence("west", Vector2(low.x, low.y), Vector2.DOWN, Shape.TOWN.size.y, low.y, false)


func _solid(at: Vector3, size: Vector3) -> void:
	_valley.solid(_b.frame.translated_local(at), size)


# A plant by its place on this street end.
func _plant(kind: StringName, x: float, z: float, size: float, seed: int) -> void:
	var at := _b.frame * Vector3(x, 0, z)
	at.y += _town.terrain.height(at.x, at.z)
	_green.add(kind, at, seed * 2.4, size, seed)


# The land lifts the post, but not the globe: that is in the batch of everything lit.
func _lamp(foot: Vector3) -> void:
	var at := _b.frame * foot
	var glass: Solids = _valley.globes(at)
	glass.frame = _b.frame
	glass.frame.origin.y += _town.terrain.height(at.x, at.z)
	_valley.lamp(glass.frame * Bridge.post(_b, glass, foot, 3.0))
	_solid(foot + Vector3.UP * 1.5, Vector3(0.24, 3.0, 0.24))


# --- guard rail --------------------------------------------------------------------------------------

func _railing(fields: bool) -> void:
	const HALF := 5.0
	for i in 9:
		var x := -HALF + HALF * 2.0 * i / 8.0
		_b.box(Vector3(x, 0.36, 0.52), Vector3(0.15, 0.80, 0.16), POST)
		_b.box(Vector3(x, 0.77, 0.52), Vector3(0.17, 0.03, 0.18), POST.lightened(0.15))
		_b.box(Vector3(x, 0.55, 0.62), Vector3(0.12, 0.24, 0.06), STEEL.darkened(0.35))
	# The beam has two ridges with a channel between, and its ends curl back out of the way.
	var ridge := [Vector2(0.700, 0.0), Vector2(0.690, 0.035), Vector2(0.640, 0.075), Vector2(0.590, 0.035), Vector2(0.550, 0.0),
			Vector2(0.510, 0.035), Vector2(0.460, 0.075), Vector2(0.410, 0.035), Vector2(0.400, 0.0)]
	var path := PackedVector2Array([Vector2(-HALF - 0.45, 0.36), Vector2(-HALF - 0.42, 0.52), Vector2(-HALF - 0.25, 0.64)])
	for i in 9:
		path.push_back(Vector2(-HALF + HALF * 2.0 * i / 8.0, 0.66))
	path.append_array([Vector2(HALF + 0.25, 0.64), Vector2(HALF + 0.42, 0.52), Vector2(HALF + 0.45, 0.36)])
	for i in path.size() - 1:
		var out0 := _out(path, i)
		var out1 := _out(path, i + 1)
		for k in ridge.size() - 1:
			var a: Vector2 = path[i] + out0 * ridge[k].y
			var b: Vector2 = path[i + 1] + out1 * ridge[k].y
			var c: Vector2 = path[i + 1] + out1 * ridge[k + 1].y
			var d: Vector2 = path[i] + out0 * ridge[k + 1].y
			var tint: Color = [STEEL.lightened(0.24), STEEL.lightened(0.10), STEEL, STEEL.darkened(0.16)][mini(k % 4, 3)]
			_b.face(Vector3(a.x, ridge[k].x, a.y), Vector3(d.x, ridge[k + 1].x, d.y), Vector3(c.x, ridge[k + 1].x, c.y), tint,
					Vector3(b.x, ridge[k].x, b.y))
	for i in [1, 3, 5, 7]:
		_b.box(Vector3(-HALF + HALF * 2.0 * i / 8.0, 0.55, 0.685), Vector3(0.10, 0.07, 0.02), Color("#f0913c"))
	_solid(Vector3(0, 0.4, 0.62), Vector3(HALF * 2 + 0.7, 0.8, 0.34))
	# Which way now? The board says either.
	for s: float in [-1.0, 1.0]:
		_b.box(Vector3(s * 0.85, 0.98, 0.34), Vector3(0.07, 1.96, 0.07), IRON)
	_b.box(Vector3(0, 1.52, 0.385), Vector3(2.30, 0.76, 0.03), IRON)
	_b.box(Vector3(0, 1.52, 0.395), Vector3(2.20, 0.66, 0.03), YELLOW)
	_b.made = {}       # the chevrons are paint on the board, not iron
	for s: float in [-1.0, 1.0]:
		for k in 2:
			var tip := Vector3(s * (0.98 - 0.42 * k), 1.52, 0.415)
			for v: float in [-1.0, 1.0]:
				var p := tip + Vector3(-s * 0.27, v * 0.27, 0)
				var wide := Vector3(-s * 0.20, 0, 0)
				if s * v > 0.0:
					_b.face(tip, p, p + wide, IRON, tip + wide)
				else:
					_b.face(tip, tip + wide, p + wide, IRON, p)
	_b.made = MADE
	# A bed of shrubs and flowers softens the foot of it.
	_bed(-4.2, 4.2, 1.02, 1.95)
	for i in 7:
		_plant(&"bloom_shrub" if i % 3 == 1 else &"shrub", -3.7 + i * 1.23, 1.40 + 0.12 * (i % 2), 0.72 + 0.10 * (i * 5 % 3), 70 + i + (40 if fields else 0))
	for i in 10:
		_plant(&"tulip" if i % 2 else &"daisy", -3.95 + i * 0.88, 1.80, 0.9, 11 * i)


static func _out(path: PackedVector2Array, i: int) -> Vector2:
	var along := path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]
	return Vector2(-along.y, along.x).normalized()


# Earth in an edging of stones, a hand above the lawn.
func _bed(x0: float, x1: float, z0: float, z1: float) -> void:
	_b.box(Vector3((x0 + x1) * 0.5, 0.045, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.13, z1 - z0), SOIL)
	var count := roundi((x1 - x0) / 0.42)
	for i in count:
		var x := lerpf(x0, x1, (i + 0.5) / count)
		for z: float in [z0 - 0.05, z1 + 0.05]:
			_b.box(Vector3(x, 0.06, z), Vector3((x1 - x0) / count - 0.03, 0.19 + 0.02 * (i % 2), 0.15), STONE.darkened(0.05 * (i % 3)))


# --- overlook ----------------------------------------------------------------------------------------

func _overlook() -> void:
	var number := _views
	_views += 1
	const WIDE := 4.6
	const DEEP := 3.55
	# Half an oval of paving, from the walk to the railing.
	var hub := Vector3(0, 0.022, 4.38)     # over the edge of the pavement
	var arc := PackedVector3Array()
	for i in 25:
		var a := PI * i / 24.0
		arc.push_back(hub + Vector3(cos(a) * WIDE, 0, -pow(sin(a), 0.72) * DEEP))
	for i in 24:
		for band: Array in [[0.0, 0.30, PAVER], [0.30, 0.36, PAVER.darkened(0.14)], [0.36, 0.64, PAVER.lightened(0.05)],
				[0.64, 0.70, PAVER.darkened(0.14)], [0.70, 0.93, PAVER], [0.93, 1.0, BORDER]]:
			var a := hub.lerp(arc[i], band[0])
			var b := hub.lerp(arc[i + 1], band[0])
			var c := hub.lerp(arc[i + 1], band[1])
			var d := hub.lerp(arc[i], band[1])
			_floor.face(a, d, c, band[2], Vector3.INF if band[0] == 0.0 else b)
	# The paving is a slab, so it has an edge down into the lawn.
	for i in 24:
		var down := Vector3.DOWN * 0.16
		_b.face(arc[i] + down, arc[i + 1] + down, arc[i + 1], BORDER.darkened(0.15), arc[i])
	# A railing with a ball on every post.
	var line := []
	for i in range(2, 23, 2):
		line.append(hub.lerp(arc[i], 0.965))
	for i in line.size():
		var p: Vector3 = line[i]
		_b.turn(p, Vector3.UP, [IRON, Vector2(0.09, -0.14), Vector2(0.09, 0.05), Vector2(0.038, 0.08), Vector2(0.038, 0.98), Vector2(0.06, 1.0), Vector2(0.03, 1.03)], 7)
		_b.ball(p + Vector3.UP * 1.09, Vector3.ONE * 0.075, IRON, 8, 5)
		if i == 0:
			continue
		var q: Vector3 = line[i - 1]
		for high: float in [0.13, 0.92]:
			_bar(q + Vector3.UP * high, p + Vector3.UP * high, 0.05 if high > 0.5 else 0.035)
		var count := roundi(p.distance_to(q) / 0.15)
		for k in range(1, count):
			var at := q.lerp(p, k / float(count))
			_b.box(at + Vector3.UP * 0.54, Vector3(0.018, 0.76, 0.018), IRON)
	_solid(Vector3(0, 0.52, 0.68), Vector3(6.4, 1.04, 0.24))
	for s: float in [-1.0, 1.0]:
		_solid(Vector3(s * 3.95, 0.52, 1.75), Vector3(0.9, 1.04, 1.9))
	_bench(Vector3(-1.35, 0.022, 2.1))
	_telescope(Vector3(1.35, 0.022, 1.45))
	for s: float in [-1.0, 1.0]:
		_tub(Vector3(s * 3.1, 0.022, 2.55), 200 + number * 3 + int(s))
	# The board stands to one side, where it hides nothing.
	var foot := Vector3(3.15, 0, 3.5)
	for s: float in [-1.0, 1.0]:
		_b.box(foot + Vector3(s * 0.62, 0.64, 0), Vector3(0.09, 1.60, 0.09), WOOD.darkened(0.25))
	_b.box(foot + Vector3(0, 1.22, 0.05), Vector3(1.52, 0.52, 0.05), GREEN)
	_b.box(foot + Vector3(0, 1.22, 0.045), Vector3(1.62, 0.62, 0.04), CREAM)
	_b.lettering(VIEWS[number % VIEWS.size()], foot + Vector3(0, 1.22, 0.08), 1.30, 0.20, CREAM)
	_solid(foot + Vector3(0, 0.72, 0), Vector3(1.4, 1.44, 0.14))


func _bar(a: Vector3, b: Vector3, thick: float) -> void:
	var saved := _b.frame
	var way := (b - a).normalized()
	var side := way.cross(Vector3.UP).normalized()
	_b.frame = saved * Transform3D(Basis(way, side.cross(way), side), (a + b) * 0.5)
	_b.box(Vector3.ZERO, Vector3(a.distance_to(b) + thick, thick, thick), IRON)
	_b.frame = saved


# It faces the water, so its back is to the street.
func _bench(at: Vector3) -> void:
	for s: float in [-1.0, 1.0]:
		_b.box(at + Vector3(s * 0.72, 0.14, -0.17), Vector3(0.07, 0.56, 0.07), IRON)
		_b.box(at + Vector3(s * 0.72, 0.35, 0.20), Vector3(0.07, 0.98, 0.07), IRON)
		_b.box(at + Vector3(s * 0.72, 0.40, 0.0), Vector3(0.07, 0.05, 0.46), IRON)
		_b.box(at + Vector3(s * 0.72, 0.62, -0.02), Vector3(0.07, 0.05, 0.44), IRON)
	for k in 3:
		_b.box(at + Vector3(0, 0.45, -0.17 + 0.155 * k), Vector3(1.72, 0.05, 0.13), WOOD)
	for k in 2:
		_b.box(at + Vector3(0, 0.63 + 0.17 * k, 0.17), Vector3(1.72, 0.13, 0.05), WOOD)
	_solid(at + Vector3(0, 0.42, 0.02), Vector3(1.72, 0.84, 0.50))


# Ten cents a look.
func _telescope(at: Vector3) -> void:
	_b.turn(at, Vector3.UP, [IRON, Vector2(0.24, -0.14), Vector2(0.24, 0.05), Vector2(0.11, 0.12), Vector2(0.075, 0.30), Vector2(0.065, 0.98), Vector2(0.11, 1.03), Vector2(0, 1.05)], 10)
	_b.box(at + Vector3(0, 0.80, 0.09), Vector3(0.17, 0.26, 0.12), Color("#c6463a"))
	_b.box(at + Vector3(0.0, 0.87, 0.155), Vector3(0.05, 0.015, 0.012), CREAM)
	var head := at + Vector3.UP * 1.24
	var way := Vector3(0.18, -0.10, -1.0).normalized()
	for s: float in [-1.0, 1.0]:
		var p := head + Vector3(s * 0.095, 0, 0)
		_b.turn(p - way * 0.24, way, [IRON, Vector2(0, 0), Vector2(0.05, 0), Vector2(0.05, 0.05), Color("#8fa3b8"), Vector2(0.075, 0.09), Vector2(0.105, 0.40),
				IRON, Vector2(0.115, 0.41), Vector2(0.115, 0.50), Vector2(0.09, 0.50), Color("#7fc0dd"), Vector2(0, 0.47)], 10)
	_b.box(head - Vector3.UP * 0.10, Vector3(0.10, 0.18, 0.12), IRON)
	_solid(at + Vector3.UP * 0.7, Vector3(0.40, 1.4, 0.45))


func _tub(at: Vector3, seed: int) -> void:
	_b.turn(at, Vector3.UP, [STONE.darkened(0.08), Vector2(0.27, -0.14), Vector2(0.38, 0.42), STONE, Vector2(0.44, 0.44), Vector2(0.44, 0.54), Vector2(0.36, 0.54), SOIL, Vector2(0, 0.49)], 12)
	_solid(at + Vector3.UP * 0.27, Vector3(0.76, 0.54, 0.76))
	var top := _b.frame * at
	top.y += _town.terrain.height(top.x, top.z) + 0.47
	_green.add(&"rose" if seed % 2 else &"bloom_shrub", top, seed, 0.72, seed)
	for k in 5:
		var p := top + Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 5.0) * 0.27
		_green.add(&"daisy", p, k, 0.5, seed + k)


# --- field gate --------------------------------------------------------------------------------------

func _field_gate() -> void:
	const HALF := 2.0
	var pale := RAIL.lightened(0.18)
	for s: float in [-1.0, 1.0]:
		_b.box(Vector3(s * (HALF + 0.10), 0.68, 0.40), Vector3(0.20, 1.40, 0.20), POST)
		_b.box(Vector3(s * (HALF + 0.10), 1.41, 0.40), Vector3(0.26, 0.07, 0.26), POST.lightened(0.18))
	for k in 5:
		_b.box(Vector3(0, 0.24 + 0.205 * k, 0.40), Vector3(HALF * 2 + 0.06, 0.095, 0.045), pale)
	for x: float in [-1.9, 0.0, 1.9]:
		_b.box(Vector3(x, 0.65, 0.435), Vector3(0.10, 0.86, 0.075), pale.darkened(0.08))
	var saved := _b.frame
	for s: float in [-1.0, 1.0]:
		_b.frame = saved * Transform3D(Basis(Vector3.BACK, s * atan2(0.82, 1.85)), Vector3(s * 0.95, 0.65, 0.448))
		_b.box(Vector3.ZERO, Vector3(1.95, 0.085, 0.04), pale.darkened(0.05))
	_b.frame = saved
	_solid(Vector3(0, 0.68, 0.42), Vector3(HALF * 2 + 0.4, 1.4, 0.24))
	# Two worn wheel ruts across the verge to the kerb, with grass left between them.
	for s: float in [-1.0, 1.0]:
		const STEPS := 18
		var edge := func(k: int, way: float) -> Vector3:
			var z := lerpf(-0.3, 4.2, k / float(STEPS))
			return Vector3(s * 0.78 + 0.05 * sin(z * 1.1 + s) + way * (0.27 + 0.05 * sin(z * 2.7 + s + way) + 0.03 * sin(z * 6.1 + way)), 0.004, z)
		for k in STEPS:
			_floor.face(edge.call(k, -1.0), edge.call(k + 1, -1.0), edge.call(k + 1, 1.0), Color("#b79a72"), edge.call(k, 1.0))
	_b.box(Vector3(0, 1.02, 0.47), Vector3(1.02, 0.42, 0.03), CREAM)
	_b.lettering("PLEASE SHUT", Vector3(0, 1.11, 0.49), 0.86, 0.13, IRON)
	_b.lettering("THE GATE", Vector3(0, 0.94, 0.49), 0.66, 0.13, IRON)
	for s: float in [-1.0, 1.0]:
		_plant(&"shrub", s * 2.95, 0.85, 1.25, 31 + int(s))
		_plant(&"tuft", s * 2.45, 0.55, 1.2, 8)
		_plant(&"tuft", s * 1.6, 0.8, 1.0, 9)


# --- the rail along the edge -------------------------------------------------------------------------

func _fence(side: String, from: Vector2, along: Vector2, length: float, first: float, tall: bool) -> void:
	const PIECE := 24        # posts to a mesh
	var count := roundi(length / 2.4)
	var inward := Vector2(along.y, along.x) if side in ["north", "west"] else -Vector2(along.y, along.x)
	var high := 0.98 if tall else 0.50
	var batch: Solids
	for i in count + 1:
		if i % PIECE == 0:
			if batch:
				batch.bake(_valley, "Rail %s %d" % [side, i / PIECE], _town.landscape.outdoors, 0)
			batch = Solids.new()
			batch.made = MADE
		# Two rails share the post on a corner.
		var d := clampf(length * i / count, 0.17, length - 0.17)
		if _open(side, first + d):
			continue
		var p := _spot(from + along * d + inward * 0.17)
		var turn := Basis(Vector3.UP, -along.angle())
		batch.frame = Transform3D(turn, p)
		batch.box(Vector3(0, high * 0.5 - 0.06, 0), Vector3(0.13, high + 0.12, 0.13), POST)
		# Nobody gets the mower right up to a post.
		if hash(i) % 5 < 3:
			_green.add(&"tuft", p - Vector3.UP * 0.02, i * 1.7, 0.8 + 0.1 * (i % 5), i * 7)
			var beside := _spot(from + along * (d + 0.4 + 0.2 * (i % 4)) + inward * 0.25)
			_green.add([&"tuft", &"daisy", &"tuft", &"lavender"][i / 9 % 4], beside, i * 2.3, 0.85 + 0.1 * (i % 3), i * 11)
		batch.box(Vector3(0, high + 0.015, 0), Vector3(0.16, 0.035, 0.16), POST.lightened(0.16))
		# The mower leaves a few drifts of flowers on the lawn in front of it.
		var dice := hash(Vector2(i, first))
		if dice % 3 == 0:
			for k in 4:
				var place := from + along * (d + 0.42 * k + 0.1 * (dice / 7 % 5)) + inward * (0.9 + 0.55 * (dice / 11 % 4) + 0.38 * ((k * 2) % 3))
				_green.add([&"daisy", &"tuft", &"daisy", &"lavender"][dice / 3 % 4] if k else &"tuft", _spot(place), k * 1.9, 0.75 + 0.12 * (k % 3), dice % 997 + k)
		var e := clampf(length * (i + 1) / count, 0.17, length - 0.17)
		if i == count or _open(side, first + e):
			continue
		var q := _spot(from + along * e + inward * 0.17)
		var lift := Vector3.UP * (high - 0.13)
		for k in (2 if tall else 1):
			var a := p + lift - Vector3.UP * 0.40 * k
			var b := q + lift - Vector3.UP * 0.40 * k
			var way := (b - a).normalized()
			var across := way.cross(Vector3.UP).normalized()
			batch.frame = Transform3D(Basis(way, across.cross(way), across), (a + b) * 0.5)
			batch.box(Vector3.ZERO, Vector3(a.distance_to(b), 0.11, 0.07), RAIL.darkened(0.04 * (i % 3)))
	batch.bake(_valley, "Rail %s end" % side, _town.landscape.outdoors, 0)


func _open(side: String, at: float) -> bool:
	return _gaps[side].any(func(gap: Vector2) -> bool: return at > gap.x and at < gap.y)


func _spot(p: Vector2) -> Vector3:
	return Vector3(p.x, _g + _town.terrain.height(p.x, p.y), p.y)
