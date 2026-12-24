## Grows one plant's mesh: wood as bent tubes, leaves as clusters of rounded lobes.
##
## A crown is never a ball on a stick. Branches climb to where the big lobes sit, the big lobes
## overlap into a cloud, and small puffs along its edge make the outline uneven. The shader only
## needs to know what each point belongs to:
##   COLOR    paint, and in alpha which PART of the plant this is
##   UV       leaves: the lobe's own phase and how freely it flutters. wood: turns round and metres up
##   UV2      how light the lobe is, and metres above the root
extends RefCounted

const Strew := preload("res://town/flora/strew.gd")

# Parts, as the shader reads them from the alpha byte.
const LEAF := 0.0       # follows the seasons and falls in winter
const BLOOM := 0.05     # a leaf that turns to blossom in spring
const NEEDLE := 0.2     # keeps its green
const GRASS := 0.4
const PETAL := 0.6
const DYED := 0.65      # a petal whose colour comes with the plant's seed (flora.gd, dyed), and turns rusty in autumn
const BARK := 0.8
const LITTER := 1.0     # a raked pile, only there in autumn

const FOREST := Color("#3f8c3c")
const LIME := Color("#4f983d")
const SPRUCE := Color("#2f7359")
const BOX := Color("#3a8140")
const BROWN := Color("#79492f")
const WARM := Color("#8a5230")
const PALE := Color("#ded8c6")
const STALK := Color("#4d9440")
const HONEY := Color("#c28750")
const IVORY := Color("#f6ecd6")

static var _balls := {}

const TWIG := 0.0       # the tone that marks a twig. The shader draws those in winter only
# Flat boards have no detail to lose, so one copy of these serves at every distance.
const TIMBER: Array[StringName] = [&"board", &"picket", &"rail", &"shed"]

var fine := true        # close up. The plain copy stands in for it far away and casts the shadow
var points := PackedVector3Array()
var normals := PackedVector3Array()
var paints := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var index := PackedInt32Array()
var trunk := 0.2
var foliage := LEAF     # LEAF or BLOOM, for the whole plant
var _lobes := []        # [shape, lump, tone, paint, phase, flutter, big]
var _rng := RandomNumberGenerator.new()


# The balls are shared by every plant, so make them before the worker threads need them.
static func prepare() -> void:
	if _balls.is_empty():
		for level in 4:
			for lump in 4:
				_balls[Vector2i(level, lump)] = _ball(level, lump)


# A sphere of even triangles with soft bumps, like a cloud drawn in one stroke.
static func _ball(level: int, lump: int) -> Array:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var p: Array[Vector3] = []
	for v: Vector3 in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
			Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
			Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]:
		p.append(v.normalized())
	var faces := PackedInt32Array([0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2,
			10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1])
	for n in level:
		var middles := {}
		var finer := PackedInt32Array()
		for f in range(0, faces.size(), 3):
			var m := PackedInt32Array()
			for k in 3:
				var a := faces[f + k]
				var b := faces[f + (k + 1) % 3]
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not middles.has(key):
					middles[key] = p.size()
					p.append((p[a] + p[b]).normalized())
				m.push_back(middles[key])
			finer.append_array([faces[f], m[0], m[2], faces[f + 1], m[1], m[0], faces[f + 2], m[2], m[1], m[0], m[1], m[2]])
		faces = finer
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + lump
	var bumps: Array[Vector3] = []
	for k in 9:    # spread evenly, then nudged
		var y := 1.0 - 2.0 * (k + 0.5) / 9.0
		var around := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4 + lump)
		bumps.append((around * sqrt(1.0 - y * y) + Vector3.UP * y + Vector3(rng.randf(), rng.randf(), rng.randf()) * 0.35).normalized())
	var out := PackedVector3Array()
	for v in p:
		var lift := 0.0
		for bump in bumps:
			lift = maxf(lift, smoothstep(0.62, 1.0, v.dot(bump)))
		out.push_back(v * (0.93 + 0.11 * lift))
	# Shade it mostly as the round ball it started as, so a tone ends in one clean curve.
	var soft := _smooth(out, faces)
	for i in soft.size():
		soft[i] = (soft[i] * 0.35 + p[i]).normalized()
	return [out, soft, faces]


static func _smooth(p: PackedVector3Array, faces: PackedInt32Array) -> PackedVector3Array:
	var n := PackedVector3Array()
	n.resize(p.size())
	for f in range(0, faces.size(), 3):
		var across := (p[faces[f + 1]] - p[faces[f]]).cross(p[faces[f + 2]] - p[faces[f]])
		for k in 3:
			n[faces[f + k]] += across
	for i in n.size():
		n[i] = n[i].normalized()
	return n


# --- growing ---------------------------------------------------------------------------------------

func grow(kind: StringName, variant: int, close_up: bool) -> void:
	fine = close_up or kind in TIMBER
	_rng.seed = hash([kind, variant])
	call("_" + kind, variant)
	_leaf_out()


func arrays() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = points
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_COLOR] = paints
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = index
	return a


func _lobe(at: Vector3, size: Vector3, tone: float, paint: Color, part := LEAF, flutter := 1.0, big := true,
		phase := -1.0) -> void:
	# Draw every number on both passes, or the plain copy would be another plant.
	var turn := Basis(Vector3.UP, _rng.randf() * TAU)
	var lump := _rng.randi() % 4
	var own := _rng.randf()
	paint.a = foliage if part == LEAF else part
	_lobes.append([Transform3D(Basis.from_scale(size) * turn, at), lump, tone, paint, own if phase < 0.0 else phase, flutter, big])


# Small round puffs half sunk into a lobe. They are what makes an outline look drawn.
func _puffs(at: Vector3, size: Vector3, count: int, tone: float, paint: Color, part := LEAF, low := -0.45) -> void:
	# They keep the colour and the beat of the lobe they grow on, which is always the last one placed.
	var phase: float = _lobes[-1][4]
	for k in count:
		var y := _rng.randf_range(low, 0.75)
		var way := Vector3.RIGHT.rotated(Vector3.UP, k * TAU / count + _rng.randf_range(-0.5, 0.5)) * sqrt(1.0 - y * y) + Vector3.UP * y
		var r := minf(size.x, size.y) * _rng.randf_range(0.34, 0.5)
		_lobe(at + way * size * 0.80, Vector3.ONE * r, tone + _rng.randf_range(-0.04, 0.12), paint, part, 1.4, false, phase)


func _leaf_out() -> void:
	# Tip every lobe's shading a little toward the outside of the whole crown. The lobes then belong
	# to one cloud, lit on one side, and not to a heap of separate balls.
	var heart := Vector3.ZERO
	var leaves := 0
	for lobe: Array in _lobes:
		if lobe[6] and lobe[3].a < 0.3:
			heart += lobe[0].origin
			leaves += 1
	heart = heart / maxi(leaves, 1) - Vector3.UP * 0.2
	# A plain copy leaves out leaf clusters smaller than this.
	var least := 0.4 if trunk > 0.0 else 0.24
	for i in _lobes.size():
		var lobe: Array = _lobes[i]
		var part: float = lobe[3].a
		if not fine and not lobe[6] and part == PETAL:
			continue
		var shape: Transform3D = lobe[0]
		var reach := _reach(shape)
		if not fine and not lobe[6] and reach < least:
			continue
		var girth := sqrt(shape.basis.x.length() * shape.basis.z.length())
		var level := (3 if girth > 0.8 else 2 if girth > 0.26 else 1) if fine else (1 if lobe[6] and reach > 0.7 else 0)
		if part == PETAL:
			level = 2 if fine and girth > 0.055 else 1 if girth > 0.045 else 0
		var ball: Array = _balls[Vector2i(level, lobe[1])]
		var p: PackedVector3Array = shape * ball[0]
		# Leave out what other lobes hide. That is half of a crown. The few flat sides of a plain lobe lie
		# deeper than its corners, so there a corner counts as hidden later, or its shadow has slits.
		var deep := 0.86 if fine else 0.62
		var hidden := PackedByteArray()
		hidden.resize(p.size())
		if part != PETAL:
			for j in _lobes.size():
				var other: Array = _lobes[j]
				if j == i or other[3].a == PETAL or not fine and not other[6] and _reach(other[0]) < least:
					continue
				if shape.origin.distance_to(other[0].origin) > reach + _reach(other[0]):
					continue
				var q: PackedVector3Array = (other[0] as Transform3D).affine_inverse() * p
				for k in q.size():
					if q[k].length_squared() < deep:
						hidden[k] = 1
		var bent := shape.basis.inverse().transposed()
		var n: PackedVector3Array = Transform3D(bent, Vector3.ZERO) * (ball[1] as PackedVector3Array)
		var faces: PackedInt32Array = ball[2]
		var place := PackedInt32Array()
		place.resize(p.size())
		place.fill(-1)
		for f in range(0, faces.size(), 3):
			if hidden[faces[f]] and hidden[faces[f + 1]] and hidden[faces[f + 2]]:
				continue
			for k: int in [0, 2, 1]:
				var v := faces[f + k]
				if place[v] < 0:
					var way := n[v].normalized()
					if part < 0.3:
						way = (way * 0.62 + (p[v] - heart).normalized() * 0.48).normalized()
					place[v] = _point(p[v], way, lobe[3], Vector2(lobe[4], lobe[5]), lobe[2])
				index.push_back(place[v])


static func _reach(shape: Transform3D) -> float:
	return maxf(shape.basis.x.length(), maxf(shape.basis.y.length(), shape.basis.z.length()))


func _point(at: Vector3, normal: Vector3, paint: Color, leaf: Vector2, tone: float) -> int:
	points.push_back(at)
	normals.push_back(normal)
	paints.push_back(paint)
	uv.push_back(leaf)
	uv2.push_back(Vector2(tone, maxf(at.y, 0.0)))
	return points.size() - 1


# Rings along a bent line. Its ends are open, so a trunk without leaves must taper out. `flare` spreads the foot into roots.
func _wood(line: Array, radii: Array, paint: Color, sides := 8, flare := 0.0, tone := 0.5) -> void:
	paint.a = BARK
	if not fine:
		sides = 3 if radii[0] < 0.14 else 5
	elif flare > 0.0:
		sides = 16      # four points for each root, or the foot is a star
	var side := Vector3.RIGHT
	var first := -1
	for i in line.size():
		var along: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		side = (side - along * side.dot(along)).normalized()
		var back := side.cross(along)
		for k in sides + 1:
			var turn := TAU * k / sides
			var out := side * cos(turn) + back * sin(turn)
			var r: float = radii[i]
			if i == 0 and flare > 0.0:
				r *= 1.0 + flare * (0.5 + 0.5 * cos(turn * 4.0))
			var at := _point(line[i] + out * r, out, paint, Vector2(float(k) / sides, line[i].y), tone)
			if first < 0:
				first = at
			if i > 0 and k > 0:
				index.append_array([at - sides - 2, at, at - 1, at - sides - 2, at - sides - 1, at])


# A limb, its fork and its twigs. In winter they are the tree.
func _limb(from: Vector3, to: Vector3, thick: float, paint: Color, spread := 0.8) -> void:
	var run := to - from
	var elbow := from + run * 0.45 + Vector3(run.x, 0, run.z) * 0.16 - Vector3.UP * run.length() * 0.05
	_wood([from, elbow, to, to + Vector3(run.x * 0.2, run.length() * 0.18, run.z * 0.2)],
			[thick, thick * 0.72, thick * 0.42, thick * 0.1], paint, 9)
	for k in 4:
		var root := elbow.lerp(to, 0.1 + 0.3 * k)     # on the drawn limb, which bends away from the straight line
		var way := (run.normalized().rotated(Vector3.UP, (1.0 if k % 2 else -1.0) * _rng.randf_range(0.6, 1.2)) + Vector3.UP * _rng.randf_range(0.3, 0.9)).normalized()
		var tip := root + way * spread * _rng.randf_range(0.8, 1.15)
		var fork := root + way * spread * 0.5
		var twig := fork + (way.rotated(Vector3.UP, -0.9 if k % 2 else 0.9) + Vector3.UP * 0.5).normalized() * spread * 0.55
		if fine or k == 2:
			_wood([root, fork, tip], [thick * 0.36, thick * 0.24, 0.006], paint, 4, 0.0, TWIG)
		if fine:
			_wood([fork, twig], [thick * 0.18, 0.005], paint, 3, 0.0, TWIG)


# Lobes in a ring. Returns where they sit, for the branches.
func _ring(count: int, reach: float, y: float, size: Vector3, tone: float, paint: Color, puffs := 0, turn := 0.0) -> Array:
	var seats := []
	for k in count:
		var way := Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * k / count + _rng.randf_range(-0.16, 0.16))
		var at := way * reach * _rng.randf_range(0.88, 1.1) + Vector3.UP * (y + _rng.randf_range(-0.16, 0.16))
		var r := size * _rng.randf_range(0.88, 1.12)
		_lobe(at, r, tone + _rng.randf_range(-0.07, 0.07), paint)
		if puffs:
			_puffs(at, r, puffs, tone + 0.05, paint)
		seats.append(at)
	return seats


# --- trees -----------------------------------------------------------------------------------------

# The show's shade tree: a wide cloud on a short, sturdy trunk.
func _oak(variant: int) -> void:
	trunk = 0.27
	var bend := Vector3(_rng.randf_range(-0.2, 0.2), 0, _rng.randf_range(-0.2, 0.2))
	var fork := bend + Vector3.UP * 2.75
	_wood([Vector3.UP * -0.12, Vector3.UP * 0.22, Vector3.UP * 0.7, bend * 0.6 + Vector3.UP * 1.7, fork, fork + Vector3.UP * 1.6],
			[0.44, 0.33, 0.27, 0.235, 0.24, 0.015], BROWN, 12, 0.34)
	var turn := _rng.randf() * TAU
	var wide: float = [1.12, 1.24, 1.05][variant]
	var low := _ring(7, 1.95 * wide, 3.9, Vector3(0.98, 0.78, 0.98), 0.26, FOREST, 5, turn)
	_ring(6, 1.55 * wide, 4.85, Vector3(0.98, 0.86, 0.98), 0.46, FOREST, 5, turn + 0.45)
	_ring(4, 0.82, 5.75 + 0.2 * (variant % 2), Vector3(0.88, 0.76, 0.88), 0.68, FOREST, 5, turn)
	_lobe(Vector3(0.1, 6.45, 0), Vector3(0.74, 0.6, 0.74), 0.82, FOREST)
	_puffs(Vector3(0.1, 6.45, 0), Vector3(0.74, 0.6, 0.74), 5, 0.82, FOREST)
	_lobe(Vector3(0, 4.6, 0), Vector3(1.9, 1.4, 1.9), 0.3, FOREST)
	# One shoulder stands out on its own, so no side is a copy of the other.
	var shoulder := Vector3.RIGHT.rotated(Vector3.UP, turn + 0.3) * 2.5 * wide + Vector3.UP * 4.65
	_lobe(shoulder, Vector3(0.74, 0.62, 0.74), 0.6, FOREST)
	_puffs(shoulder, Vector3(0.74, 0.62, 0.74), 5, 0.6, FOREST)
	for k in 5:
		_limb(fork - Vector3.UP * 0.25, low[k], 0.15, BROWN, 0.95)
	for k in 3:
		var way := Vector3.RIGHT.rotated(Vector3.UP, turn + 1.0 + TAU * k / 3)
		_limb(fork + Vector3.UP * 0.8, fork + way * 0.9 + Vector3.UP * 2.0, 0.095, BROWN, 0.9)


# Taller than wide, egg shaped, with the leader showing between the lower lobes.
func _maple(variant: int) -> void:
	trunk = 0.22
	var top := Vector3(_rng.randf_range(-0.15, 0.15), 5.6, _rng.randf_range(-0.15, 0.15))
	_wood([Vector3.UP * -0.12, Vector3.UP * 0.25, Vector3.UP * 0.8, Vector3.UP * 2.7, top * 0.75, top],
			[0.36, 0.26, 0.215, 0.175, 0.115, 0.03], WARM, 11, 0.3)
	var turn := _rng.randf() * TAU
	var low := _ring(6, 1.38, 3.5, Vector3(0.84, 0.74, 0.84), 0.24, LIME, 5, turn)
	var mid := _ring(6, 1.42 + 0.1 * variant, 4.45, Vector3(0.86, 0.8, 0.86), 0.43, LIME, 5, turn + 0.5)
	_ring(4, 0.95, 5.45, Vector3(0.82, 0.78, 0.82), 0.62, LIME, 5, turn)
	_lobe(top + Vector3.UP * 1.0, Vector3(0.74, 0.72, 0.74), 0.82, LIME)
	_puffs(top + Vector3.UP * 1.0, Vector3(0.74, 0.72, 0.74), 6, 0.82, LIME)
	_lobe(Vector3(0, 4.7, 0), Vector3(1.3, 1.7, 1.3), 0.3, LIME)
	for k in 5:
		_limb(Vector3.UP * (2.3 + 0.12 * k), low[k], 0.095, WARM, 0.8)
		_limb(Vector3.UP * (3.3 + 0.12 * k), mid[k], 0.075, WARM, 0.75)


# A tall flame. It marks a corner or a drive without filling the street.
func _poplar(variant: int) -> void:
	trunk = 0.18
	_wood([Vector3.UP * -0.12, Vector3.UP * 0.3, Vector3.UP * 2.2, Vector3.UP * 5.2, Vector3.UP * 8.3],
			[0.30, 0.20, 0.165, 0.105, 0.02], WARM.darkened(0.12), 10, 0.3)
	var paint := LIME.lerp(FOREST, 0.35)
	for k in 13:
		var t := k / 12.0
		var y := lerpf(2.35, 8.0, t)
		var girth := (0.52 + 0.55 * sin(PI * pow(t, 0.72) * 0.92 + 0.18)) * (1.0 if variant == 0 else 0.92)
		var way := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4 + variant)
		var at := way * girth * 0.46 + Vector3.UP * y
		_lobe(at, Vector3(girth * 0.72, 0.92, girth * 0.72), 0.24 + 0.5 * t + 0.1 * (k % 2), paint)
		_puffs(at, Vector3(girth * 0.72, 0.8, girth * 0.72), 4, 0.3 + 0.5 * t, paint)
		if k < 10:
			_limb(Vector3.UP * (y - 0.9), at + way * 0.18 + Vector3.UP * 0.2, 0.05, WARM.darkened(0.12), 0.45)
	_lobe(Vector3.UP * 8.75, Vector3(0.36, 0.72, 0.36), 0.8, paint)


# Two or three thin pale stems and an airy crown you can see the sky through.
func _birch(variant: int) -> void:
	trunk = 0.17
	var paint := LIME.lightened(0.06)
	var stems := 2 + variant
	for s in stems:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * s / stems + 0.4)
		var foot := way * 0.12
		var top := way * 0.95 + Vector3.UP * (6.2 - 0.7 * s)
		var mid := way * 0.42 + Vector3.UP * 2.8
		_wood([foot - Vector3.UP * 0.12, foot + Vector3.UP * 0.3, way * 0.2 + Vector3.UP * 1.3, mid, mid.lerp(top, 0.6), top],
				[0.2, 0.145, 0.125, 0.10, 0.06, 0.012], PALE, 9, 0.22)
		for k in 9:
			var t := k / 8.0
			var out := way.rotated(Vector3.UP, k * 2.4 + s) * lerpf(0.8, 0.2, t)
			var at := mid.lerp(top, 0.12 + 0.95 * t) + out
			var r := lerpf(0.72, 0.48, t) * _rng.randf_range(0.88, 1.14)
			_lobe(at, Vector3(r, r * 0.94, r), 0.26 + 0.5 * t, paint, LEAF, 1.5)
			_puffs(at, Vector3(r, r * 0.94, r), 5, 0.28 + 0.5 * t, paint)
			if k % 2 == 0:
				_limb(mid.lerp(top, 0.8 * t), at, 0.045, PALE, 0.45)


# A low umbrella on a forked trunk.
func _blossom(variant: int) -> void:
	trunk = 0.17
	var bark := Color("#6d4034")
	var paint := FOREST.lerp(LIME, 0.5)
	foliage = BLOOM
	var fork := Vector3(0.1 - 0.2 * variant, 1.35, 0.06)
	_wood([Vector3.UP * -0.12, Vector3.UP * 0.2, Vector3.UP * 0.7, fork, fork + Vector3.UP * 0.25], [0.29, 0.20, 0.165, 0.16, 0.02], bark, 10, 0.3)
	var turn := _rng.randf() * TAU
	var low := _ring(6 + variant, 1.5, 2.85, Vector3(0.72, 0.56, 0.72), 0.32, paint, 6, turn)
	_ring(5, 0.95, 3.45, Vector3(0.74, 0.6, 0.74), 0.54, paint, 6, turn + 0.6)
	_lobe(Vector3(0, 3.95, 0), Vector3(0.82, 0.6, 0.82), 0.76, paint)
	_puffs(Vector3(0, 3.95, 0), Vector3(0.82, 0.6, 0.82), 5, 0.76, paint)
	_lobe(Vector3(0, 3.1, 0), Vector3(1.25, 0.6, 1.25), 0.36, paint)
	for seat: Vector3 in low:
		_limb(fork - Vector3.UP * 0.12, seat - Vector3.UP * 0.2, 0.095, bark, 0.5)


# A dome that spills over into hanging curtains. They swing the most of anything in town.
func _willow(variant: int) -> void:
	trunk = 0.26
	var paint := Color("#6da542")
	var bark := Color("#7b5a3c")
	var fork := Vector3(0.15, 2.3, 0)
	_wood([Vector3.UP * -0.12, Vector3.UP * 0.3, Vector3(0.12, 1.2, 0.05), fork, fork + Vector3.UP * 0.35], [0.42, 0.29, 0.24, 0.23, 0.03], bark, 11, 0.34)
	var turn := _rng.randf() * TAU
	var low := _ring(6, 1.5, 4.35, Vector3(1.0, 0.85, 1.0), 0.5, paint, 2, turn)
	_ring(3, 0.6, 5.2, Vector3(1.05, 0.8, 1.05), 0.74, paint, 3, turn)
	_lobe(Vector3(0, 4.3, 0), Vector3(1.6, 1.1, 1.6), 0.4, paint)
	for k in 26 + variant:
		var way := Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * k / 26.0)
		var reach := 2.42 if k % 2 == 0 else 1.85
		var fall := _rng.randf_range(0.95, 1.5)
		_lobe(way * reach + Vector3.UP * (4.15 - fall), Vector3(0.28, fall, 0.28), 0.3 + 0.2 * (k % 2), paint, LEAF, 2.4)
		_lobe(way * (reach - 0.05) + Vector3.UP * (4.2 - fall * 1.75), Vector3(0.17, 0.50, 0.17), 0.5, paint, LEAF, 3.0, false)
		if k % 2 == 0:
			_wood([way * 0.9 + Vector3.UP * 3.9, way * reach * 0.72 + Vector3.UP * 4.35, way * reach * 0.94 + Vector3.UP * 4.1,
					way * (reach + 0.06) + Vector3.UP * 3.5, way * (reach + 0.1) + Vector3.UP * (3.4 - fall)],
					[0.05, 0.042, 0.034, 0.024, 0.004], bark, 4)
	for seat: Vector3 in low:
		_limb(fork - Vector3.UP * 0.15, seat, 0.13, bark, 0.7)


# Skirts of drooping needles. Each hem is a row of rounded scallops that tuck back under.
func _pine(variant: int) -> void:
	trunk = 0.2
	var tall := 8.4 + 0.7 * variant
	_wood([Vector3.UP * -0.12, Vector3.UP * 0.3, Vector3.UP * 1.6, Vector3.UP * (tall - 1.0)], [0.31, 0.215, 0.18, 0.05], BROWN.darkened(0.12), 9, 0.3)
	var tiers := 6
	for t in tiers:
		var u := t / float(tiers - 1)
		var hem := lerpf(1.35, tall - 1.75, pow(u, 0.94))
		var reach := lerpf(2.05, 0.62, u) * _rng.randf_range(0.95, 1.06)
		var rise := lerpf(2.0, 1.75, u)
		_skirt(hem, reach, rise, roundi(lerpf(11, 6, u)), 0.26 + 0.42 * u, _rng.randf() * TAU)


func _skirt(hem: float, reach: float, rise: float, scallops: int, tone: float, turn: float) -> void:
	var paint := SPRUCE
	paint.a = NEEDLE
	var sides := scallops * (6 if fine else 2)
	# From the trunk outward and down, round the hem and back underneath.
	var profile := [Vector2(0.03, 1.0), Vector2(0.30, 0.66), Vector2(0.62, 0.30), Vector2(0.88, 0.06), Vector2(1.0, -0.10), Vector2(0.90, -0.15), Vector2(0.35, 0.10)]
	if not fine:
		profile = [Vector2(0.03, 1.0), Vector2(0.62, 0.30), Vector2(1.0, -0.10), Vector2(0.35, 0.10)]
	var lengths := PackedFloat32Array()
	for k in scallops:
		lengths.push_back(_rng.randf_range(0.9, 1.1))
	var phase := _rng.randf()
	var p := PackedVector3Array()
	var faces := PackedInt32Array()
	for ring: Vector2 in profile:
		for s in sides:
			var at := float(s) / sides * scallops
			var bulge := sqrt(maxf(0.0, 1.0 - pow(2.0 * absf(at - floorf(at) - 0.5), 2.6)))
			var out := smoothstep(0.3, 1.0, ring.x)
			var r := reach * ring.x * lerpf(1.0, (0.80 + 0.22 * bulge) * lengths[int(at)], out)
			var y := hem + rise * ring.y - out * reach * (0.05 + 0.17 * bulge) + out * 0.10
			p.push_back(Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * s / sides) * r + Vector3.UP * y)
	for j in profile.size() - 1:
		for s in sides:
			var a := j * sides + s
			var b := j * sides + (s + 1) % sides
			faces.append_array([a, a + sides, b, b, a + sides, b + sides])
	var n := _smooth(p, faces)
	var first := points.size()
	for i in p.size():
		var j := i / sides
		var under := j >= profile.size() - (2 if fine else 1)
		_point(p[i], n[i], paint, Vector2(fposmod(phase + float(i % sides) / sides, 1.0), profile[j].x * 0.8), 0.05 if under else tone + 0.10 * (1.0 - profile[j].x))
	for f in range(0, faces.size(), 3):
		index.append_array([first + faces[f], first + faces[f + 2], first + faces[f + 1]])


# A closed green flame, for formal gardens.
func _cypress(_variant: int) -> void:
	trunk = 0.16
	_wood([Vector3.UP * -0.12, Vector3.UP * 0.25, Vector3.UP * 0.9], [0.24, 0.16, 0.14], BROWN, 8, 0.25)
	for k in 9:
		var t := k / 8.0
		var girth := 0.24 + 0.56 * sin(PI * pow(t * 0.9 + 0.1, 0.62))
		var way := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4)
		_lobe(way * girth * 0.2 + Vector3.UP * lerpf(1.05, 5.2, t), Vector3(girth, 0.84, girth), 0.24 + 0.46 * t + 0.08 * (k % 2), SPRUCE, NEEDLE, 0.5)
		_puffs(way * girth * 0.2 + Vector3.UP * lerpf(1.05, 5.2, t), Vector3(girth, 0.8, girth), 3, 0.32 + 0.45 * t, SPRUCE, NEEDLE)
	_lobe(Vector3.UP * 5.75, Vector3(0.17, 0.62, 0.17), 0.8, SPRUCE, NEEDLE, 0.6)


# --- bushes ----------------------------------------------------------------------------------------

func _bush(paint: Color, bark := true) -> Array:
	var seats := []
	var turn := _rng.randf() * TAU
	for k in 5:
		var way := Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * k / 5) * _rng.randf_range(0.27, 0.36)
		var r := _rng.randf_range(0.25, 0.33)
		seats.append([way + Vector3.UP * r * 0.75, Vector3(r, r * 0.92, r), 0.34])
	seats.append([Vector3(_rng.randf_range(-0.08, 0.08), 0.52, 0.0), Vector3(0.37, 0.34, 0.37), 0.62])
	seats.append([Vector3.RIGHT.rotated(Vector3.UP, turn + 1.0) * 0.24 + Vector3.UP * 0.63, Vector3(0.23, 0.22, 0.23), 0.8])
	for seat: Array in seats:
		_lobe(seat[0], seat[1], seat[2], paint, NEEDLE, 0.5, seat[1].x > 0.3)
	for seat: Array in seats.slice(3):
		_puffs(seat[0], seat[1], 3, seat[2] + 0.05, paint, NEEDLE)
	return seats


func _shrub(_variant: int) -> void:
	trunk = 0.0
	_bush(BOX)


func _bloom_shrub(variant: int) -> void:
	trunk = 0.0
	_blooms(_bush(BOX), 16, 0.055, [Color("#f4a0bf"), Color("#ffd552")][variant])


func _rose(variant: int) -> void:
	trunk = 0.0
	_blooms(_bush(FOREST.darkened(0.1)), 13, 0.075, [Color("#d8394c"), Color("#f58aa8")][variant])


func _blooms(seats: Array, count: int, r: float, petals: Color) -> void:
	for k in count:
		var seat: Array = seats[k % seats.size()]
		var y := _rng.randf_range(0.1, 0.85)
		var way := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4) * sqrt(1.0 - y * y) + Vector3.UP * y
		var at: Vector3 = seat[0] + way * seat[1] * 1.03
		_lobe(at, Vector3(r, r * 0.8, r), 0.5, petals, PETAL, 0.5, false)
		_lobe(at + way * r * 0.55, Vector3.ONE * r * 0.52, 0.9, petals.darkened(0.14) if r > 0.06 else Color("#fff3c4"), PETAL, 0.5, false)


# One clipped metre. It keeps its full width past both ends and its shading ignores them, so a run of
# pieces reads as one long bush. Pillowed ends made every hedge a row of green bricks.
func _hedge(_variant: int) -> void:
	trunk = 0.0
	var paint := BOX
	paint.a = NEEDLE
	if not fine:
		# A straight bar. The ends of a coarse ball taper, and the sun would shine between two pieces at the foot.
		for x: float in [-0.56, 0.56]:
			for k in 8:
				var way := Vector2.from_angle(PI / 8.0 + k * PI / 4.0)
				way *= pow(pow(way.x, 4.0) + pow(way.y, 4.0), -0.25)
				_point(Vector3(x, 0.40 + way.x * 0.45, way.y * 0.30), Vector3(0.0, pow(way.x, 3.0), pow(way.y, 3.0)).normalized(), paint, Vector2(0.3, 0.25), 0.36)
		for k in 8:
			var next := (k + 1) % 8
			index.append_array([k, 8 + k, 8 + next, k, 8 + next, next])
			if k in range(1, 7):
				index.append_array([0, k, k + 1, 8, 8 + k + 1, 8 + k])
		return
	var ball: Array = _balls[Vector2i(2, 0)]
	var p := PackedVector3Array()
	for v: Vector3 in ball[0]:
		var u := v.normalized()
		var fat := pow(pow(absf(u.x), 9.0) + pow(pow(absf(u.y), 4.0) + pow(absf(u.z), 4.0), 2.25), -1.0 / 9.0)
		var at := u * fat * (0.97 + 0.03 * v.length())
		p.push_back(Vector3(at.x * 0.62, 0.40 + at.y * 0.45, at.z * 0.30))
	var n := _smooth(p, ball[2])
	var first := points.size()
	for i in p.size():
		_point(p[i], (n[i] * Vector3(0.1, 1.0, 1.0)).normalized(), paint, Vector2(0.3, 0.25), 0.36)
	for f in range(0, ball[2].size(), 3):
		index.append_array([first + ball[2][f], first + ball[2][f + 2], first + ball[2][f + 1]])
	for k in 7:    # loose sprigs along the top edge
		_lobe(Vector3(-0.45 + 0.15 * k, 0.78, _rng.randf_range(-0.16, 0.16)), Vector3(0.14, 0.085, 0.13), 0.62, BOX, NEEDLE, 0.5, false)


# --- park planting ---------------------------------------------------------------------------------

# One ring of cupped petals. `shade` darkens a ring towards the heart of the flower. An `open` flower lies
# flat enough that nobody sees its back.
func _petals(at: Vector3, way: Vector3, count: int, r: float, lift: float, turn: float, shade: float, open := false) -> void:
	var paint := Color(shade, shade, shade, DYED)
	var side := way.cross(Vector3.BACK if absf(way.z) < 0.9 else Vector3.RIGHT).normalized()
	for k in count:
		var out := side.rotated(way, turn + TAU * k / count)
		var across := way.cross(out)
		var first := points.size()
		for p: Vector3 in [Vector3.ZERO, Vector3(0.62, 0.60, 0.5), Vector3(0.62, -0.60, 0.5), Vector3(1.0, 0.30, 1.0), Vector3(1.0, -0.30, 1.0)]:
			_point(at + (out * p.x + across * p.y) * r + way * lift * p.z, Vector3.UP, paint, Vector2(0.5, 0.5), 0.6)
		for f: Array in [[0, 1, 2], [1, 3, 2], [2, 3, 4]]:
			index.append_array([first + f[0], first + f[1], first + f[2]])
			if not open:
				index.append_array([first + f[0], first + f[2], first + f[1]])


# A full rose: three rings, each more upright and darker than the one outside it.
func _rose_head(at: Vector3, way: Vector3, r: float, turn: float) -> void:
	if fine:
		_petals(at, way, 5, r, r * 0.35, turn, 1.0)
		_petals(at + way * r * 0.10, way, 4, r * 0.70, r * 0.52, turn + 0.5, 0.86, true)
		_petals(at + way * r * 0.18, way, 3, r * 0.42, r * 0.62, turn + 0.2, 0.70, true)
	else:
		_spot(at + way * r * 0.2, way, r * 1.2, Color(0.94, 0.94, 0.94), DYED)


# Leafy canes with roses held above them.
func _rose_bush(_variant: int) -> void:
	trunk = 0.0
	var leaf := Color("#2f7440")
	var turn := _rng.randf() * TAU
	var seats := []
	for k in 5:
		var out := Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * k / 5)
		seats.append([out * 0.27 + Vector3.UP * _rng.randf_range(0.34, 0.46), 0.22])
	seats.append([Vector3(0.02, 0.62, 0.0), 0.255])
	for seat: Array in seats:
		var r: float = seat[1]
		_wood([Vector3(seat[0].x * 0.2, 0, seat[0].z * 0.2), seat[0]], [0.020, 0.012], WARM, 4)
		_lobe(seat[0], Vector3(r, r * 0.86, r), 0.30 + 0.4 * seat[0].y, leaf, NEEDLE, 0.7)
		_puffs(seat[0], Vector3(r, r * 0.86, r), 2, 0.42, leaf, NEEDLE)
	for k in 17:
		var seat: Array = seats[k % seats.size()]
		var y := _rng.randf_range(0.30, 0.98)
		var way := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4 + turn) * sqrt(1.0 - y * y) + Vector3.UP * y
		var size := _rng.randf_range(0.085, 0.115)
		if fine or k % 2 == 0:
			_rose_head(seat[0] + way * seat[1] * 1.12, way, size, k)


# One arm's length of climbing rose. It lies along X and hugs whatever it is tied to.
func _climber(_variant: int) -> void:
	trunk = 0.0
	var leaf := Color("#377d43")
	_wood([Vector3(-0.5, 0.02, 0.03), Vector3(-0.15, 0.05, -0.05), Vector3(0.2, 0.0, 0.05), Vector3(0.52, 0.03, 0.0)], [0.020, 0.018, 0.016, 0.014], WARM, 4)
	for k in 5:
		var at := Vector3(-0.42 + 0.21 * k, _rng.randf_range(-0.04, 0.10), 0.10 * (1.0 if k % 2 else -1.0))
		var r := _rng.randf_range(0.17, 0.23)
		_lobe(at, Vector3(r * 1.15, r * 0.85, r), 0.34 + 0.12 * (k % 3), leaf, NEEDLE, 0.9)
		_puffs(at, Vector3(r * 1.15, r * 0.85, r), 2, 0.42, leaf, NEEDLE)
		for j in 2 + k % 2:
			var turn := j * 2.1 + k * 1.3
			var way := Vector3(_rng.randf_range(-0.35, 0.35), cos(turn), sin(turn)).normalized()
			var size := _rng.randf_range(0.065, 0.095)
			if fine or j == 0:
				_rose_head(at + way * r * 1.02, way, size, k + j)


# A clump of border flowers. Its green mound stays all winter. Set side by side they make a carpet, so
# there are more of these than of anything else in the town and every triangle here is drawn a thousand times.
func _drift(variant: int) -> void:
	trunk = 0.0
	var leaf: Color = [Color("#4c9340"), Color("#3f8a4c")][variant]
	for k in 4:
		var out := Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 3.0 + variant) * (0.25 if k < 3 else 0.0)
		var r := _rng.randf_range(0.235, 0.255)     # a little more and each ball has four times the triangles
		if fine or k == 3:
			_lobe(out + Vector3.UP * (0.08 if k < 3 else 0.15), Vector3(r, r * 0.72, r) * (1.0 if fine else 1.55), 0.34 + 0.05 * (k % 3), leaf, NEEDLE, 0.5)
	var taken: Array[Vector3] = []
	for k in 22 if fine else 9:
		var root := Strew.place(_rng, 0.41, 22 if fine else 9, taken)
		var top := root * 1.10 + Vector3.UP * (0.40 - 0.42 * root.length() + _rng.randf_range(-0.03, 0.06))
		var way := (root * 0.9 + Vector3.UP).normalized()
		if fine:
			_petals(top, way, 6 if variant == 0 else 5, 0.064 if variant == 0 else 0.074, 0.014, k, 1.0 - 0.14 * (k % 3 / 2.0), true)
			_spot(top + way * 0.012, way, 0.024, Color("#ffd65a") if variant == 0 else Color("#6b3a2a"), PETAL)
		else:
			_spot(top, way, 0.115, Color.WHITE, DYED)


# A small flat disc: the eye of a flower, or a whole flower seen from across the park.
func _spot(at: Vector3, way: Vector3, r: float, paint: Color, part: float) -> void:
	paint.a = part
	var side := way.cross(Vector3.BACK if absf(way.z) < 0.9 else Vector3.RIGHT).normalized()
	var first := points.size()
	for k in 5 if fine else 4:
		_point(at + side.rotated(way, TAU * k / (5.0 if fine else 4.0)) * r, Vector3.UP, paint, Vector2(0.5, 0.5), 0.6)
		if k > 1:
			index.append_array([first, first + k, first + k - 1])


# A tall fountain of grass with pale plumes. It bows a long way in the wind.
func _plumes(_variant: int) -> void:
	trunk = 0.0
	_spray(34 if fine else 12, 0.62, 1.05, 0.045 if fine else 0.13, Color("#6fa850"), 0.2)
	var taken: Array[Vector3] = []
	for k in 9 if fine else 5:
		var spread := Strew.place(_rng, 0.36 if fine else 0.24, 9 if fine else 5, taken)
		var way := spread.normalized()
		var tall := _rng.randf_range(1.30, 1.75)
		var top := spread + Vector3.UP * tall
		_blade(way * 0.05, top, 0.022 if fine else 0.05, Color("#b9a765"))
		_lobe(top - Vector3.UP * 0.02, Vector3(0.05, 0.20, 0.05), 0.75, Color("#ecd9ac"), GRASS, 0.8, true)
		_lobe(top + way * 0.03 - Vector3.UP * 0.14, Vector3(0.06, 0.13, 0.06), 0.5, Color("#ecd9ac"), GRASS, 0.8, true)


# Knee high meadow: seed heads, poppies, cornflowers and the odd ox-eye.
func _meadow(variant: int) -> void:
	trunk = 0.0
	var green := [Color("#7aae4c"), Color("#94b356")][variant] as Color
	for k in 42 if fine else 12:
		var root := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * 0.78 * sqrt(_rng.randf())
		var tip := root + Vector3(_rng.randf_range(-0.16, 0.16), _rng.randf_range(0.26, 0.56), _rng.randf_range(-0.16, 0.16))
		_blade(root, tip, 0.042 if fine else 0.18, green, GRASS, 0.25 + 0.3 * (k % 3))
	var taken: Array[Vector3] = []
	for k in 9 if fine else 5:
		var root := Strew.place(_rng, 0.66 if fine else 0.5, 9 if fine else 5, taken)
		var top := root + Vector3.UP * _rng.randf_range(0.42, 0.62)
		var paint: Color = [Color("#e2473f"), Color("#5f7fe0"), Color("#fffaf0")][(k + variant) % 3]
		if not fine:
			_spot(top, Vector3.UP, 0.10, paint, PETAL)
			continue
		_blade(root, top, 0.014, STALK)
		for j in 5:
			var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * j / 5 + k)
			_blade(top, top + out * 0.055 + Vector3.UP * 0.012, 0.055, paint, PETAL, 0.7)
		_spot(top + Vector3.UP * 0.022, Vector3.UP, 0.022, Color("#4a3030") if k % 3 != 2 else Color("#ffc21f"), PETAL)


# Round pads with a cut, flat on the water, and one flower among them.
func _lily(_variant: int) -> void:
	trunk = 0.0
	var sides := 14 if fine else 7
	for k in 6:
		var at := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4) * (0.12 + 0.105 * k) + Vector3.UP * (0.004 + 0.003 * k)
		var r := _rng.randf_range(0.17, 0.27)
		var turn := _rng.randf() * TAU
		var paint := Color("#5da352").lerp(Color("#3f8a55"), _rng.randf())
		paint.a = GRASS
		var middle := _point(at, Vector3.UP, paint, Vector2(0.5, 0.0), 0.75)
		for s in sides + 1:
			var a := turn + 0.22 + (TAU - 0.44) * s / sides
			var rim := _point(at + Vector3(cos(a), 0.0, sin(a)) * r + Vector3.UP * 0.008, Vector3.UP, paint, Vector2(0.5, 0.0), 0.5)
			if s > 0:
				index.append_array([middle, rim - 1, rim])
	for ring: Array in [[8, 0.14, 0.05, 1.0], [6, 0.10, 0.09, 0.93], [4, 0.05, 0.09, 0.84]]:
		if fine or ring[0] == 8:
			_petals(Vector3(0.16, 0.02, 0.05), Vector3.UP, ring[0], ring[1], ring[2], ring[1] * 9.0, ring[3])


# An evergreen for the middle of a bed: a low dome of dark leaves under clouds of flowers. It still
# closes a view in winter, when a blossom tree would be bare.
func _magnolia(variant: int) -> void:
	trunk = 0.15
	var bark := Color("#6d4034")
	var fork := Vector3(0.06, 1.25, 0.04)
	_wood([Vector3.UP * -0.12, Vector3.UP * 0.2, Vector3.UP * 0.7, fork], [0.26, 0.18, 0.15, 0.14], bark, 10, 0.3)
	var leaf := Color("#2f7a4b")
	var turn := _rng.randf() * TAU + variant
	var seats := []
	for ring: Array in [[7, 1.28, 2.35, 0.66, 0.30], [6, 1.02, 3.05, 0.68, 0.46], [4, 0.55, 3.70, 0.62, 0.66]]:
		for k: int in ring[0]:
			var out := Vector3.RIGHT.rotated(Vector3.UP, turn + ring[2] + TAU * k / ring[0] + _rng.randf_range(-0.12, 0.12))
			var at: Vector3 = out * ring[1] * _rng.randf_range(0.92, 1.08) + Vector3.UP * (ring[2] + _rng.randf_range(-0.12, 0.12))
			var size := Vector3(ring[3], ring[3] * 0.84, ring[3])
			_lobe(at, size, ring[4], leaf, NEEDLE)
			_puffs(at, size, 4, ring[4] + 0.05, leaf, NEEDLE)
			seats.append([at, size])
			if ring[0] == 7:
				_limb(fork - Vector3.UP * 0.1, at, 0.085, bark, 0.4)
	_lobe(Vector3(0, 3.0, 0), Vector3(1.1, 1.1, 1.1), 0.35, leaf, NEEDLE)
	_lobe(Vector3(0.05, 4.2, 0), Vector3(0.55, 0.46, 0.55), 0.8, leaf, NEEDLE)
	seats.append([Vector3(0.05, 4.2, 0), Vector3(0.55, 0.46, 0.55)])
	for k in 92:
		var seat: Array = seats[k % seats.size()]
		var y := _rng.randf_range(-0.25, 0.95)
		var way := (Vector3.RIGHT.rotated(Vector3.UP, k * 2.4) * sqrt(1.0 - y * y) + Vector3.UP * y)
		var at: Vector3 = seat[0] + way * seat[1] * 1.04
		var size := _rng.randf_range(0.13, 0.19)
		if at.length() > 0.0 and (fine or k % 2 == 0):
			_rose_head(at, way, size, k)


# Two clipped balls for a pot. The pot is the builder's.
func _topiary(_variant: int) -> void:
	trunk = 0.0
	_wood([Vector3.ZERO, Vector3.UP * 1.1], [0.06, 0.05], BROWN, 7)
	_lobe(Vector3.UP * 0.62, Vector3.ONE * 0.55, 0.36, BOX, NEEDLE, 0.2)
	_lobe(Vector3.UP * 1.42, Vector3.ONE * 0.37, 0.62, BOX, NEEDLE, 0.2)


# --- small things ----------------------------------------------------------------------------------

# Two sided and lit from above, so a tuft is one bright shape whichever way it faces.
func _blade(root: Vector3, tip: Vector3, wide: float, paint: Color, part := GRASS, tone := 0.6) -> void:
	paint.a = part
	var across := (tip - root).cross(Vector3.UP)
	across = (across if across.length() > 0.001 else Vector3.RIGHT).normalized() * wide * 0.5
	var bend := root.lerp(tip, 0.55) + Vector3.UP * (tip.y - root.y) * 0.16
	var first := points.size()
	for at: Array in [[root - across, 0.0], [root + across, 0.0], [bend - across * 0.9, 0.5], [bend + across * 0.9, 0.5], [tip, 1.0]]:
		_point(at[0], Vector3.UP, paint, Vector2(0.5, at[1]), tone)
	for f: Array in [[0, 1, 2], [1, 3, 2], [2, 3, 4]]:
		index.append_array([first + f[0], first + f[1], first + f[2], first + f[0], first + f[2], first + f[1]])


func _spray(count: int, reach: float, tall: float, wide: float, paint: Color, spread := 0.16) -> Array:
	var tips := []
	for k in count:
		var way := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4 + _rng.randf_range(-0.3, 0.3))
		var root := way * spread * _rng.randf_range(0.1, 1.0)
		var tip := root + way * reach * _rng.randf_range(0.4, 1.0) + Vector3.UP * tall * _rng.randf_range(0.65, 1.0)
		_blade(root, tip, wide, paint, GRASS, 0.35 + 0.35 * (k % 2))
		tips.append(tip)
	return tips


func _tuft(variant: int) -> void:
	trunk = 0.0
	_spray(13, 0.22, 0.30 + 0.08 * variant, 0.055, Color("#5fa84c"), 0.2)


func _reeds(_variant: int) -> void:
	trunk = 0.0
	_spray(12, 0.35, 1.15, 0.06, Color("#5d9a4a"), 0.3)
	var taken: Array[Vector3] = []
	for k in 5:
		var root := Strew.place(_rng, 0.22, 5, taken)
		var top := root * 1.5 + Vector3.UP * _rng.randf_range(1.05, 1.45)
		_blade(root, top, 0.03, STALK)
		_lobe(top, Vector3(0.042, 0.15, 0.042), 0.4, Color("#74452b"), PETAL, 0.4, false)


func _tulip(variant: int) -> void:
	trunk = 0.0
	var paint: Color = [Color("#e2473f"), Color("#ffc83d"), Color("#e77fb0")][variant]
	_spray(8, 0.13, 0.22, 0.06, STALK, 0.2)
	var taken: Array[Vector3] = []
	for k in 7:
		var root := Strew.place(_rng, 0.23, 7, taken)
		var top := root * 1.15 + Vector3.UP * _rng.randf_range(0.28, 0.40)
		_blade(root, top, 0.022, STALK)
		_lobe(top + Vector3.UP * 0.03, Vector3(0.044, 0.06, 0.044), 0.6, paint, PETAL, 0.4, false)


func _daisy(_variant: int) -> void:
	trunk = 0.0
	_spray(7, 0.12, 0.15, 0.05, STALK, 0.2)
	var taken: Array[Vector3] = []
	for k in 8:
		var root := Strew.place(_rng, 0.24, 8, taken)
		var top := root * 1.2 + Vector3.UP * _rng.randf_range(0.18, 0.31)
		_blade(root, top, 0.018, STALK)
		for j in 7:
			var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * j / 7)
			_blade(top - way * 0.005, top + way * 0.062 + Vector3.UP * 0.006, 0.042, Color("#fffaf0"), PETAL, 0.7)
		_lobe(top + Vector3.UP * 0.008, Vector3(0.022, 0.015, 0.022), 0.6, Color("#ffc21f"), PETAL, 0.4, false)


func _lavender(_variant: int) -> void:
	trunk = 0.0
	_spray(9, 0.2, 0.22, 0.04, Color("#6f9e6a"), 0.18)
	var taken: Array[Vector3] = []
	for k in 13:
		var way := Strew.place(_rng, 0.165, 13, taken)
		var top := way * 1.9 + Vector3.UP * _rng.randf_range(0.36, 0.48)
		_blade(way * 0.6, top, 0.014, STALK)
		_lobe(top, Vector3(0.022, 0.075, 0.022), 0.5, Color("#9672cf"), PETAL, 0.4, false)


# Raked together and left. Loose leaves lie round its foot.
func _leaves(_variant: int) -> void:
	trunk = 0.0
	_lobe(Vector3(0, 0.06, 0), Vector3(0.62, 0.33, 0.56), 0.4, WARM, LITTER, 0.0)
	_lobe(Vector3(0.3, 0.04, 0.16), Vector3(0.4, 0.2, 0.38), 0.55, WARM, LITTER, 0.0)
	_lobe(Vector3(-0.26, 0.05, -0.12), Vector3(0.4, 0.23, 0.36), 0.7, WARM, LITTER, 0.0)
	for k in 30:
		var at := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4) * _rng.randf_range(0.15, 0.95)
		at.y = 0.02 if at.length() > 0.62 else 0.36 * sqrt(1.0 - pow(at.length() / 0.66, 2.0)) + 0.03
		_blade(at, at + Vector3(_rng.randf_range(-0.12, 0.12), 0.02, _rng.randf_range(-0.12, 0.12)), 0.085, WARM, LITTER, _rng.randf())


# --- yard woodwork ---------------------------------------------------------------------------------
# Two metres of fence is planted like a hedge: hundreds of the same piece, each at its own height.

func _slab(at: Vector3, size: Vector3, paint: Color, tone := 0.5) -> void:
	paint.a = BARK
	var h := size * 0.5
	for axis in 3:
		for way: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = way
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = h[(axis + 1) % 3]
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = h[(axis + 2) % 3] * way
			var c := at + n * h[axis]
			var first := points.size()
			for corner: Vector3 in [c - u - v, c + u - v, c + u + v, c - u + v]:
				_point(corner, n, paint, Vector2(-1.0, 0.0), tone)
			index.append_array([first, first + 2, first + 1, first, first + 3, first + 2])


func _board(_variant: int) -> void:
	trunk = 0.0
	_slab(Vector3(-1.0, 0.80, -0.02), Vector3(0.12, 1.9, 0.12), HONEY.darkened(0.14))
	_slab(Vector3(-1.0, 1.78, -0.02), Vector3(0.17, 0.06, 0.17), HONEY.lightened(0.1))
	if not fine:
		_slab(Vector3(0, 0.78, 0.02), Vector3(2.0, 1.72, 0.05), HONEY)
		return
	for y: float in [0.3, 1.4]:
		_slab(Vector3(0, y, -0.02), Vector3(2.0, 0.08, 0.05), HONEY.darkened(0.12))
	for k in 10:
		_slab(Vector3(-0.9 + 0.2 * k, 0.76 + 0.02 * (k % 3), 0.03), Vector3(0.178, 1.74, 0.03), HONEY.lightened(0.05 * (k * 7 % 3) - 0.04))


func _picket(_variant: int) -> void:
	trunk = 0.0
	_slab(Vector3(-1.0, 0.42, 0), Vector3(0.12, 1.1, 0.12), IVORY.darkened(0.06))
	_slab(Vector3(-1.0, 1.0, 0), Vector3(0.17, 0.05, 0.17), IVORY)
	for y: float in [0.25, 0.65]:
		_slab(Vector3(0, y, -0.01), Vector3(2.0, 0.075, 0.045), IVORY.darkened(0.1))
	for k in 10 if fine else 5:
		var x := -0.9 + 0.2 * k if fine else -0.8 + 0.4 * k
		_slab(Vector3(x, 0.42, 0.03), Vector3(0.115, 0.84, 0.03), IVORY)
		if fine:
			var tip := IVORY
			tip.a = BARK
			for way: float in [1.0, -1.0]:
				var a := _point(Vector3(x - 0.0575 * way, 0.84, 0.03 + 0.015 * way), Vector3.BACK * way, tip, Vector2(-1, 0), 0.5)
				_point(Vector3(x + 0.0575 * way, 0.84, 0.03 + 0.015 * way), Vector3.BACK * way, tip, Vector2(-1, 0), 0.5)
				_point(Vector3(x, 0.92, 0.03 + 0.015 * way), Vector3.BACK * way, tip, Vector2(-1, 0), 0.5)
				index.append_array([a, a + 2, a + 1])


func _rail(_variant: int) -> void:
	trunk = 0.0
	var wood := Color("#a8764c")
	_slab(Vector3(-1.0, 0.38, 0), Vector3(0.14, 1.06, 0.14), wood.darkened(0.12))
	for y: float in [0.34, 0.72]:
		_slab(Vector3(0, y, 0), Vector3(2.02, 0.10, 0.06), wood)


# The door faces +Z. Its foot goes well into the ground, so it can stand on a slope.
func _shed(variant: int) -> void:
	trunk = 0.0
	var wall: Color = [Color("#b9574a"), Color("#6f9fae"), Color("#c9a25d")][variant]
	var roof := Color("#5b4a66")
	_slab(Vector3(0, 0.62, 0), Vector3(2.3, 2.44, 1.8), wall)
	for x: float in [-1.15, 1.15]:
		for z: float in [-0.9, 0.9]:
			_slab(Vector3(x, 0.65, z), Vector3(0.1, 2.5, 0.1), IVORY)
	# Gable ends, then two slabs of roof with an overhang.
	for way: float in [-1.0, 1.0]:
		wall.a = BARK
		var a := _point(Vector3(-1.15 * way, 1.84, 0.9 * way), Vector3.BACK * way, wall, Vector2(-1, 0), 0.5)
		_point(Vector3(1.15 * way, 1.84, 0.9 * way), Vector3.BACK * way, wall, Vector2(-1, 0), 0.5)
		_point(Vector3(0, 2.5, 0.9 * way), Vector3.BACK * way, wall, Vector2(-1, 0), 0.5)
		index.append_array([a, a + 2, a + 1])
		var first := points.size()
		_slab(Vector3.ZERO, Vector3(1.52, 0.09, 2.14), roof)
		var tilt := Transform3D(Basis(Vector3.BACK, -way * 0.522), Vector3(0.61 * way, 2.20, 0))
		for i in range(first, points.size()):
			points[i] = tilt * points[i]
			normals[i] = tilt.basis * normals[i]
	_slab(Vector3(-0.35, 0.82, 0.91), Vector3(0.86, 1.72, 0.05), IVORY.darkened(0.05))
	_slab(Vector3(-0.35, 0.82, 0.935), Vector3(0.72, 1.58, 0.05), wall.darkened(0.25))
	if fine:
		for y: float in [0.35, 1.25]:
			_slab(Vector3(-0.35, y, 0.965), Vector3(0.72, 0.10, 0.03), IVORY.darkened(0.05))
		_slab(Vector3(-0.07, 0.82, 0.98), Vector3(0.05, 0.12, 0.05), Color("#d8a944"))
		_slab(Vector3(0.62, 1.25, 0.91), Vector3(0.52, 0.52, 0.05), IVORY)
		_slab(Vector3(0.62, 1.25, 0.93), Vector3(0.42, 0.42, 0.05), Color("#8fc9f0"))
	for i in uv.size():
		uv[i].x = -2.0      # the shader stains fences, and a shed has its own paint


# Rows of cabbages, beans on canes and carrot tops, in a frame of old boards.
func _vegetables(_variant: int) -> void:
	trunk = 0.0
	var wood := Color("#9c5a38")
	_slab(Vector3(0, 0.02, 0), Vector3(3.0, 0.24, 1.9), Color("#5a3b2c"))
	for way: float in [-1.0, 1.0]:
		_slab(Vector3(0, 0.05, 0.98 * way), Vector3(3.16, 0.36, 0.09), wood)
		_slab(Vector3(1.54 * way, 0.05, 0), Vector3(0.09, 0.36, 1.9), wood.darkened(0.08))
	for k in 6:
		var x := -1.2 + 0.48 * k
		_lobe(Vector3(x, 0.24, 0.62), Vector3(0.19, 0.14, 0.19), 0.7, Color("#7cc05e"), GRASS, 0.2, true)
		_lobe(Vector3(x, 0.32, 0.62), Vector3(0.10, 0.09, 0.10), 0.9, Color("#a5d97e"), GRASS, 0.2, false)
		_slab(Vector3(x, 0.72, 0.0), Vector3(0.03, 1.2, 0.03), HONEY)
		_lobe(Vector3(x, 0.46, 0.0), Vector3(0.20, 0.32, 0.18), 0.4, FOREST, GRASS, 0.5, true)
		_lobe(Vector3(x + 0.03, 0.92, 0.0), Vector3(0.15, 0.24, 0.14), 0.6, FOREST, GRASS, 0.6, false)
		_lobe(Vector3(x + 0.14, 0.55, 0.12), Vector3.ONE * 0.05, 0.7, Color("#df3c30"), PETAL, 0.4, false)
		_lobe(Vector3(x - 0.12, 0.40, 0.13), Vector3.ONE * 0.045, 0.7, Color("#df3c30"), PETAL, 0.4, false)
	for k in 8:
		for j in 5:
			var root := Vector3(-1.25 + 0.36 * k, 0.14, -0.62)
			_blade(root, root + Vector3.RIGHT.rotated(Vector3.UP, j * 1.3 + k) * 0.1 + Vector3.UP * 0.24, 0.05, STALK)
