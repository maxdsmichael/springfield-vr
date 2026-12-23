## The solid half of the street drains: an inlet wherever drains.gd puts one, and the hole in the kerb
## where each lot's roof water comes out. An inlet is a cast hood over a dark mouth in the kerb, a grate in
## dropped concrete in front of it and a lid in the walk behind. There is real depth under the bars.
extends RefCounted

const Batch := preload("res://town/exteriors/batch.gd")
const AREA := 110.0        # one mesh for each square of town this wide
const ROAD_RISE := 0.007   # as in roads.gd
const CURB_RISE := 0.018
const HOOD := 0.62         # half the length of the casting
const MOUTH := 0.5
const NEAR := 0.035        # the grate's edges, from the kerb
const FAR := 0.395

const CONCRETE := Color("#aaa6b0")
const JOINT := Color("#77727f")
# Alpha 0.94: no puddle stands on it (outdoors.gdshader).
const IRON := Color("#7b8099", 0.94)
const IRON_LIGHT := Color("#aab1c8", 0.94)
const IRON_DARK := Color("#403e52", 0.94)
const DARK := Color("#15121c")
const KERB := Color("#bcb8bc")
const KERB_SIDE := Color("#908c94")
# What each colour is painted on (docs/materials.md). The concrete stays plain, like the road and the kerb it meets.
const MADE := {IRON: "iron", IRON_LIGHT: "iron", IRON_DARK: "iron"}

var _plan: RefCounted
var _batches := {}


func build(parent: Node, plan: RefCounted, paint: Material) -> void:
	_plan = plan
	for inlet in plan.inlets:
		_inlet(inlet)
	for spout: Dictionary in plan.spouts:
		if spout.has("cell"):
			_pipe(spout)
	for key: Vector2i in _batches:
		_batches[key].bake(parent, "Street drains %d %d" % [key.x, key.y], paint, 95.0)


func _batch(at: Vector2) -> Batch:
	var key := Vector2i((at / AREA).floor())
	if not _batches.has(key):
		_batches[key] = Batch.new()
		_batches[key].made = MADE
	return _batches[key]


# Local x runs along the kerb, y is up and z points out over the road. The origin is where the gutter
# meets the kerb. The hill tilts x and, for a grate, the dish of the gutter tilts z.
static func frame(plan: RefCounted, at: Vector2, out: Vector2, dished: bool) -> Transform3D:
	var along := Vector2(out.y, -out.x)
	var foot: Vector3 = plan.surface(at + out * 0.002)
	var rise: float = plan.surface(at + out * 0.002 + along * 0.6).y - plan.surface(at + out * 0.002 - along * 0.6).y
	var dish: float = (plan.surface(at + out * 0.448).y - foot.y) / 0.448 if dished else 0.0
	return Transform3D(Vector3(along.x, rise / 1.2, along.y), Vector3.UP, Vector3(out.x, dish, out.y),
			foot + Vector3.UP * ROAD_RISE)


func _inlet(inlet: RefCounted) -> void:
	var b := _batch(inlet.at)
	b.frame = frame(_plan, inlet.at, inlet.out, true)
	_grate(b)
	_apron(b, inlet)
	b.frame = frame(_plan, inlet.at, inlet.out, false)
	var walk: float = _plan.G + _plan.land.height(inlet.at.x, inlet.at.y) + CURB_RISE - b.frame.origin.y
	_mouth(b, walk)
	_lid(b, Vector3(0.0, walk - 0.006, -0.78))


func _grate(b: Batch) -> void:
	var x: float = _plan.GRATE
	const TOP := -0.012
	# The well narrows as it goes down, so snow never lies on a floor in the dark.
	var rim := [Vector3(-x, TOP, NEAR), Vector3(-x, TOP, FAR), Vector3(x, TOP, FAR), Vector3(x, TOP, NEAR)]
	var deep := Vector3(0.0, -1.1, (NEAR + FAR) * 0.5)
	for k in 4:
		b.face(rim[k], rim[(k + 1) % 4], deep, DARK)
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(side * (x - 0.017), TOP - 0.02, (NEAR + FAR) * 0.5), Vector3(0.034, 0.04, FAR - NEAR), IRON_DARK)
		b.box(Vector3(side * 0.19, TOP - 0.03, (NEAR + FAR) * 0.5), Vector3(0.03, 0.03, FAR - NEAR), IRON_DARK)
	b.box(Vector3(0.0, TOP - 0.02, FAR - 0.014), Vector3(2.0 * x - 0.068, 0.04, 0.028), IRON_DARK)
	for k in 6:
		b.box(Vector3(0.0, TOP - 0.018, NEAR + 0.022 + k * 0.058), Vector3(2.0 * x - 0.068, 0.036, 0.027), IRON if k % 2 else IRON_LIGHT)


# Smooth concrete that falls to the grate from the gutter on either side.
func _apron(b: Batch, inlet: RefCounted) -> void:
	var x: float = _plan.GRATE
	var a: float = _plan.APRON
	const LOW := -0.012
	var back := b.frame.affine_inverse()
	var edge := func(along: float, z: float) -> Vector3:      # on the drawn gutter beside it, whatever its bend
		var at: Vector2 = inlet.at + inlet.out * z + Vector2(inlet.out.y, -inlet.out.x) * along
		return back * (_plan.surface(at) + Vector3.UP * ROAD_RISE)
	var tuck := Vector3(0.0, -0.003, 0.02)      # under the edge of the asphalt, so no light shows through
	for s: float in [-1.0, 1.0]:
		var k0: Vector3 = edge.call(s * a, 0.002)
		var k1: Vector3 = edge.call(s * a, 0.4485) + tuck
		var g0 := Vector3(s * x, LOW, 0.0)
		var g1 := Vector3(s * x, LOW, FAR)
		# And a lip under the edge of the gutter on this side.
		var lip := Vector3(s * 0.05, -0.012, 0.0)
		if s < 0.0:
			b.face(k0 + lip, k1 + lip, k1, CONCRETE, k0)
			b.face(k0, k1, g1, CONCRETE, g0)
			b.face(k1, Vector3(0, 0, 0.4485) + tuck, g1, CONCRETE)
		else:
			b.face(k0, k1, k1 + lip, CONCRETE, k0 + lip)
			b.face(g0, g1, k1, CONCRETE, k0)
			b.face(g1, Vector3(0, 0, 0.4485) + tuck, k1, CONCRETE)
	b.face(Vector3(-x, LOW, FAR), Vector3(0, 0, 0.4485) + tuck, Vector3(x, LOW, FAR), CONCRETE.darkened(0.08))
	b.face(Vector3(-x, LOW, 0.0), Vector3(-x, LOW, NEAR), Vector3(x, LOW, NEAR), CONCRETE.darkened(0.12), Vector3(x, LOW, 0.0))


func _mouth(b: Batch, top: float) -> void:
	# The hood, from the back edge in the walk round its nose to the underside.
	var under := top - 0.05
	var line := [Vector2(-0.36, top - 0.004), Vector2(-0.34, top + 0.014), Vector2(-0.025, top + 0.014),
			Vector2(0.012, top - 0.004), Vector2(0.012, under + 0.006), Vector2(-0.01, under), Vector2(-0.36, under)]
	var tints: Array[Color] = [IRON_DARK, IRON, IRON_LIGHT, IRON_LIGHT.darkened(0.12), IRON_DARK, DARK]
	for k in line.size() - 1:
		var p: Vector2 = line[k]
		var q: Vector2 = line[k + 1]
		b.face(Vector3(-HOOD, p.y, p.x), Vector3(-HOOD, q.y, q.x), Vector3(HOOD, q.y, q.x), tints[k], Vector3(HOOD, p.y, p.x))
	for s: float in [-1.0, 1.0]:
		# Close its ends, then a kerb stone each side of the mouth and the dark behind.
		for k in range(1, line.size() - 2):
			var p0 := Vector3(s * HOOD, line[0].y, line[0].x)
			var p1 := Vector3(s * HOOD, line[k].y, line[k].x)
			var p2 := Vector3(s * HOOD, line[k + 1].y, line[k + 1].x)
			if s > 0.0:
				b.face(p0, p2, p1, IRON_DARK)
			else:
				b.face(p0, p1, p2, IRON_DARK)
		var stone := HOOD - MOUTH
		b.box(Vector3(s * (MOUTH + stone * 0.5), under * 0.5 - 0.02, -0.05), Vector3(stone, under + 0.04, 0.1), KERB_SIDE)
		var x := s * MOUTH
		if s > 0.0:
			b.face(Vector3(x, -1.0, 0.0), Vector3(x, under, 0.0), Vector3(x, under, -0.36), DARK, Vector3(x, -1.0, -0.36))
		else:
			b.face(Vector3(x, -1.0, -0.36), Vector3(x, under, -0.36), Vector3(x, under, 0.0), DARK, Vector3(x, -1.0, 0.0))
	b.face(Vector3(-MOUTH, -1.0, -0.34), Vector3(MOUTH, -1.0, -0.34), Vector3(MOUTH, under, -0.34), DARK, Vector3(-MOUTH, under, -0.34))
	b.box(Vector3(0.0, under * 0.52, -0.03), Vector3(2.0 * MOUTH, 0.018, 0.018), IRON)
	for k in [-1, 0, 1]:       # ribs on the hood, so a shoe grips
		b.box(Vector3(k * 0.3, top + 0.016, -0.18), Vector3(0.2, 0.006, 0.05), IRON_LIGHT)


# The lid over the pit behind the kerb.
func _lid(b: Batch, at: Vector3) -> void:
	const SIDES := 14
	for i in SIDES:
		var p := Vector3.BACK.rotated(Vector3.UP, TAU * i / SIDES)
		var q := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / SIDES)
		var rings := [[0.33, 0.002, CONCRETE], [0.285, 0.004, IRON_DARK], [0.272, 0.012, IRON], [0.235, 0.012, IRON_DARK], [0.225, 0.006, IRON]]
		for k in rings.size():
			var far: float = rings[k][0]
			var near: float = rings[k + 1][0] if k < 4 else 0.0
			var low: Vector3 = at + Vector3.UP * rings[k][1]
			var high: Vector3 = at + Vector3.UP * rings[mini(k + 1, 4)][1]
			b.face(low + p * far, low + q * far, high + q * near, rings[k][2], high + p * near)
	for k in range(-2, 3):
		var half := 0.17 - absf(k) * 0.03
		b.box(at + Vector3(0.0, 0.007, k * 0.075), Vector3(half * 2.0, 0.01, 0.026), IRON_LIGHT)


# A short iron pipe through the kerb.
func _pipe(spout: Dictionary) -> void:
	var b := _batch(spout.at)
	b.frame = frame(_plan, spout.at, spout.out, false)
	const SIDES := 10
	const WIDE := 0.064
	const BORE := 0.045
	const LIP := 0.024
	var hole := Vector3(0.0, 0.078, 0.0)
	for i in SIDES:
		var p := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / SIDES)
		var q := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + 1) / SIDES)
		var lip := hole + Vector3.BACK * LIP
		b.face(hole + p * WIDE, hole + q * WIDE, lip + q * WIDE, IRON_DARK, lip + p * WIDE)
		b.face(lip + p * WIDE, lip + q * WIDE, lip + q * BORE, IRON_LIGHT, lip + p * BORE)
		b.face(lip + p * BORE, lip + q * BORE, hole + q * BORE + Vector3.BACK * 0.003, DARK, hole + p * BORE + Vector3.BACK * 0.003)
		b.face(hole + Vector3.BACK * 0.003, hole + p * BORE + Vector3.BACK * 0.003, hole + q * BORE + Vector3.BACK * 0.003, DARK)
