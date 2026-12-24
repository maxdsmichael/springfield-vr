## Grows one plant's mesh: wood as bent tubes, leaves as clusters of rounded lobes.
##
## A crown is never a ball on a stick. Branches climb to where the big lobes sit, the big lobes
## overlap into a cloud, and small puffs along its edge make the outline uneven. The shader only
## needs to know what each point belongs to:
##   COLOR    paint, and in alpha which PART of the plant this is
##   UV       leaves: the lobe's own phase and how freely it flutters. wood: turns round and metres along
##   UV2      how light the lobe is, and metres above the root. wood: how many metres it is round, 0 for a twig
## A board has no turns but -1 there, or -2 if its paint is its own. A SAWN one keeps its place in UV.y, along
## the grain, and in UV2.x, across it.
extends RefCounted

# Parts, as the shader reads them from the alpha byte.
const LEAF := 0.0       # follows the seasons and falls in winter
const BLOOM := 0.05     # a leaf that turns to blossom in spring
const NEEDLE := 0.2     # keeps its green
const GRASS := 0.4
const PETAL := 0.6
const DYED := 0.65      # a petal whose colour comes with the plant's seed (flora.gd, dyed), and turns rusty in autumn
const BARK := 0.8
const SAWN := 0.84      # boards that show their grain on the PC. Painted ones are BARK and stay smooth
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
static var _bumps: Array[PackedVector3Array] = []     # which way the bumps of each lump point

const TWIG := 0.0       # the tone that marks a twig. The shader draws those in winter only
const DEEP := -0.35     # the tone of the leaves round a limb. Their undersides are darker than any other (foliage.gdshader)
const PLANK := 0.2      # how wide the boards of a wall are. foliage.gdshader has the same number
# One copy of these serves at every distance. On the PC a fence gets a good copy near you as well (prepare). The plain
# one is always drawn, so there it lies inside the good one, soft edges included (_plank).
static var TIMBER: Array[StringName] = [&"board", &"picket", &"rail", &"shed"]
# Which ball has this many pieces on each edge of the solid it is cut from. Its outline then has five times as many.
const CUTS := {2: 1, 3: -3, 4: 2, 5: -5, 6: -6}

# Half a petal, from its foot to its tip: how far out, how far to the side and how far up. A round one takes more triangles.
const BLUNT: Array[Vector3] = [Vector3(0.03, 0, 0), Vector3(0.5, 0.5, 0.42), Vector3(0.87, 0.41, 0.92), Vector3(1.02, 0, 1.0)]
const SMOOTH: Array[Vector3] = [Vector3(0.03, 0, 0), Vector3(0.5, 0.5, 0.42), Vector3(0.86, 0.42, 0.90), Vector3(1.02, 0.16, 1.0)]
const ROUND: Array[Vector3] = [Vector3(0.03, 0, 0), Vector3(0.44, 0.42, 0.36), Vector3(0.73, 0.49, 0.74), Vector3(0.95, 0.29, 0.97), Vector3(1.03, 0, 1.0)]
# Half a leaf in the same way. Its sides stand higher than its rib.
const LEAFLET: Array[Vector3] = [Vector3(0, 0, -0.03), Vector3(0.14, 0.11, 0.03), Vector3(0.43, 0.27, 0.10), Vector3(0.77, 0.18, 0.11), Vector3(1, 0, 0.05)]
const TINY: Array[Vector3] = [Vector3(0, 0, -0.03), Vector3(0.32, 0.26, 0.08), Vector3(0.72, 0.19, 0.10), Vector3(1, 0, 0.05)]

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
var _coat := 0          # how many tufts of leaves lie on the lobes close up, and how long one leaf is
var _leaf_size := 0.085
var _soil := 0.05       # no leaf grows lower than this
var _flowers: Array[Vector4] = []     # and none grows through a flower: where those sit, and how far each reaches
var _along := PackedInt32Array()      # the edges that run along the limbs, two corners each,
var _thick := PackedFloat32Array()    # and how thick the limb is at each
var _piece := 0.0       # how long a straight piece in the outline of a lobe may be close up. 0 is a tree: large lobes, seen from below
var _rng := RandomNumberGenerator.new()


# The balls are shared by every plant, so make them before the worker threads need them.
static func prepare() -> void:
	if _balls.is_empty():
		if Stuff.on():
			TIMBER.assign([&"shed"])
		for lump in 4:
			var rng := RandomNumberGenerator.new()
			rng.seed = 40 + lump
			_bumps.push_back(PackedVector3Array())
			for k in 9:    # spread evenly, then nudged
				var y := 1.0 - 2.0 * (k + 0.5) / 9.0
				var around := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4 + lump)
				_bumps[lump].push_back((around * sqrt(1.0 - y * y) + Vector3.UP * y + Vector3(rng.randf(), rng.randf(), rng.randf()) * 0.35).normalized())
			for level in 4:
				_balls[Vector2i(level, lump)] = _ball(level, lump)
			for pieces: int in [3, 5, 6]:      # the sizes between those
				_balls[Vector2i(-pieces, lump)] = _ball(0, lump, pieces)


# A sphere of even triangles with soft bumps, like a cloud drawn in one stroke. Every edge of the solid with twenty sides
# that it starts as is cut into `pieces`, and then in half `level` times.
static func _ball(level: int, lump: int, pieces := 1) -> Array:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var p: Array[Vector3] = []
	for v: Vector3 in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
			Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
			Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]:
		p.append(v.normalized())
	var faces := PackedInt32Array([0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2,
			10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1])
	if pieces > 1:
		var corners := p
		var known := {}
		var finer := PackedInt32Array()
		p = []
		for f in range(0, faces.size(), 3):
			var rows: Array[PackedInt32Array] = []
			for i in pieces + 1:
				rows.push_back(PackedInt32Array())
				for j in i + 1:
					var at := (corners[faces[f]] * (pieces - i) + corners[faces[f + 1]] * (i - j) + corners[faces[f + 2]] * j) / pieces
					var key := Vector3i((at * 1000.0).round())      # two sides share the points on their edge
					if not known.has(key):
						known[key] = p.size()
						p.append(at.normalized())
					rows[i].push_back(known[key])
			for i in pieces:
				for j in i + 1:
					finer.append_array([rows[i][j], rows[i + 1][j], rows[i + 1][j + 1]])
					if j < i:
						finer.append_array([rows[i][j], rows[i + 1][j + 1], rows[i][j + 1]])
		faces = finer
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
	var out := PackedVector3Array()
	for v in p:
		out.push_back(v * _bulge(lump, v))
	# Shade it mostly as the round ball it started as, so a tone ends in one clean curve.
	var soft := _smooth(out, faces)
	for i in soft.size():
		soft[i] = (soft[i] * 0.35 + p[i]).normalized()
	return [out, soft, faces]


# How far out the side of a lobe is drawn that way, as a part of its size.
static func _bulge(lump: int, way: Vector3) -> float:
	var lift := 0.0
	for bump in _bumps[lump]:
		lift = maxf(lift, smoothstep(0.62, 1.0, way.dot(bump)))
	return 0.93 + 0.11 * lift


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
	if trunk > 0.0 and kind != &"cypress":      # that one is clipped, all round
		_close_over()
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
# Those after the first `drawn` only take their numbers, because a coat of leaves makes the outline there.
func _puffs(at: Vector3, size: Vector3, count: int, tone: float, paint: Color, part := LEAF, low := -0.45, drawn := 99) -> void:
	# They keep the colour and the beat of the lobe they grow on, which is always the last one placed.
	var phase: float = _lobes[-1][4]
	for k in count:
		var y := _rng.randf_range(low, 0.75)
		var way := Vector3.RIGHT.rotated(Vector3.UP, k * TAU / count + _rng.randf_range(-0.5, 0.5)) * sqrt(1.0 - y * y) + Vector3.UP * y
		var r := minf(size.x, size.y) * _rng.randf_range(0.34, 0.5)
		_lobe(at + way * size * 0.80, Vector3.ONE * r, tone + _rng.randf_range(-0.04, 0.12), paint, part, 1.4, false, phase)
		if k >= drawn:
			_lobes.pop_back()


# Where a limb goes into the leaves, a straight line would end it, as if it were sawn off. So a few puffs sit round it
# there and the leaves close over it, in the dark. They fall with the leaves, and a plain copy is too far away to need them.
func _close_over() -> void:
	var crown := _lobes.size()
	var into: Array[Transform3D] = []
	var reach := PackedFloat32Array()
	for lobe: Array in _lobes:
		into.push_back((lobe[0] as Transform3D).affine_inverse())
		reach.push_back(_reach(lobe[0]) * 1.04 if lobe[3].a < 0.3 else -INF)
	var taken := PackedVector3Array()
	for e in _along.size() / 2:
		var a := points[_along[e * 2]]
		var b := points[_along[e * 2 + 1]]
		var half := a.distance_to(b) * 0.5
		var spans := PackedVector3Array()     # from where to where this edge lies in a lobe, and in which
		for i in crown:
			if _lobes[i][0].origin.distance_to((a + b) * 0.5) > reach[i] + half:
				continue
			var span := _pierced(into[i] * a, into[i] * b, _lobes[i][1])
			if span.x < span.y:
				spans.push_back(Vector3(span.x, span.y, i))
		for span in spans:
			for t: float in [span.x, span.y]:
				var seen := t > 0.0 and t < 1.0
				for other in spans:
					seen = seen and (t <= other.x or t >= other.y)
				if not seen:
					continue
				var lobe: Array = _lobes[int(span.z)]
				var r := (0.075 + 0.8 * lerpf(_thick[e * 2], _thick[e * 2 + 1], t)) * (0.8 + 0.45 * _luck(taken.size() + 900))
				r = minf(r, _least(lobe[0]) * 0.5)      # a thick trunk may stand in a slim crown
				var at := a.lerp(b, t)     # beside the limb, and a little way up into the lobe
				at += normals[_along[e * 2]] * r * 0.55 + at.direction_to(lobe[0].origin) * r * 0.15
				# Most of it has to stand out of the leaves, or it is only a dot on them. So bring it out of the lobe beside it too.
				for i in crown:
					if _lobes[i][0].origin.distance_to(at) < reach[i]:
						var way := into[i] * at
						var most := _bulge(_lobes[i][1], way.normalized()) - r * 0.3 / _least(_lobes[i][0])
						if way.length() > most:
							continue
						at = _lobes[i][0] * (way.normalized() * most)
				for other in taken:
					seen = seen and other.distance_to(at) > r * 1.1
				if seen:
					taken.push_back(at)
					_lobe(at, Vector3.ONE * r, DEEP, lobe[3], NEEDLE if lobe[3].a > 0.1 else LEAF, lobe[5], false, lobe[4])


# From where to where a line lies in a lobe, both seen from the lobe itself. Its side is not round but has bumps, and in a
# big lobe those are as high as a puff. So guess, look how far out the side is there, and guess again.
static func _pierced(a: Vector3, b: Vector3, lump: int) -> Vector2:
	var way := b - a
	var middle := -a.dot(way) / way.length_squared()
	var off := (a + way * middle).length_squared()
	var span := Vector2(middle, middle)
	if off > 1.08:
		return span
	for k in 2:
		var side := 0.98
		for n in 3:
			span[k] = middle + (k * 2 - 1) * sqrt(maxf(0.0, side * side - off) / way.length_squared())
			side = _bulge(lump, (a + way * span[k]).normalized())
	return span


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
	var seats := PackedVector3Array()     # where a tuft of leaves can grow, and which way is out
	var hosts := PackedVector2Array()     # the lobe under it, and the one that meets that lobe there, or -1
	var far := PackedFloat32Array()       # how far each lobe reaches
	for lobe: Array in _lobes:
		far.push_back(_reach(lobe[0]))
	for i in _lobes.size():
		var lobe: Array = _lobes[i]
		var part: float = lobe[3].a
		if not fine and not lobe[6] and part == PETAL:
			continue
		var shape: Transform3D = lobe[0]
		var reach := far[i]
		if not fine and not lobe[6] and reach < least:
			continue
		var girth := sqrt(shape.basis.x.length() * shape.basis.z.length())
		var level := (3 if girth > 0.8 else 2 if girth > 0.26 else 1) if fine else (1 if lobe[6] and reach > 0.7 else 0)
		if fine and lobe[2] == DEEP:
			level = -3      # just over your head
		elif fine and _piece > 0.0:
			level = CUTS[clampi(roundi(TAU * girth / _piece / 5.0), 3 if girth > 0.11 else 2, 6)]
		if part == PETAL:
			level = 2 if fine and girth > 0.055 else 1 if girth > 0.045 else 0
		var ball: Array = _balls[Vector2i(level, lobe[1])]
		var p: PackedVector3Array = shape * ball[0]
		# Leave out what other lobes hide. That is half of a crown. The few flat sides of a plain lobe lie
		# deeper than its corners, so there a corner counts as hidden later, or its shadow has slits.
		var deep := 0.86 if fine else 0.62
		var hidden := PackedByteArray()
		hidden.resize(p.size())
		var leafy := fine and _coat > 0
		var close_to := PackedVector2Array()      # for each corner the lobe that comes nearest, and how near
		if leafy:
			close_to.resize(p.size())
			close_to.fill(Vector2(-1.0, 1.5))
		if part != PETAL:
			for j in _lobes.size():
				var other: Array = _lobes[j]
				if shape.origin.distance_to(other[0].origin) > reach + far[j]:
					continue
				if j == i or other[3].a == PETAL or not fine and not other[6] and far[j] < least:
					continue
				var q: PackedVector3Array = (other[0] as Transform3D).affine_inverse() * p
				for k in q.size():
					var inside := q[k].length_squared()
					if inside < deep:
						hidden[k] = 1
					elif leafy and inside < close_to[k].y:
						close_to[k] = Vector2(j, inside)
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
		if leafy:
			for v in p.size():
				if not hidden[v] and p[v].y > _soil:
					seats.append_array([p[v], n[v].normalized()])
					hosts.push_back(Vector2(i, close_to[v].x))
	# Tufts keep away from each other, and come closer only while there are too few of them. Most of them grow out of the
	# creases between two lobes. On the round of a lobe they need more room, so that it stays calm.
	var taken := PackedVector3Array()
	var gap := 0.3
	while taken.size() < _coat and gap > 0.05 and hosts.size() > 0:
		for k in hosts.size():
			var i := k * 379 % hosts.size()
			var at := seats[i * 2]
			var beside := int(hosts[i].y)
			var room := gap if beside >= 0 else gap * 1.45
			var alone := true
			for other in taken:
				if other.distance_squared_to(at) < room * room:
					alone = false
					break
			if not alone:
				continue
			var lobe: Array = _lobes[int(hosts[i].x)]
			var n := taken.size()
			var out: Vector3 = at - _lobes[beside][0].origin if beside >= 0 else Vector3.UP
			if _sprig(at, seats[i * 2 + 1], out, 3 + n % 3, 0.72, n, lobe[3], Vector2(lobe[4], lobe[5]), lobe[2] + 0.12):
				taken.push_back(at)
			if taken.size() == _coat:
				break
		gap *= 0.85


# A number between 0 and 1 for things that must differ but should not take one from _rng.
static func _luck(k: int) -> float:
	return fposmod(sin(k * 12.9898 + 4.1) * 43758.5453, 1.0)


# A few leaves that fan out from one place, the middle one the longest. A leaf that would run into a flower or back into the
# bush is left out. Says whether there was room for them.
func _sprig(at: Vector3, up: Vector3, out: Vector3, count: int, spread: float, n: int, paint: Color, beat: Vector2, tone: float) -> bool:
	out -= up * out.dot(up)
	if out.length() < 0.35:     # on top there is no way up, so three of them lie in a ring
		out = (Vector3.RIGHT - up * up.x).rotated(up, n * 2.4)
		count = 3
		spread = TAU / count
	out = out.normalized()
	var leaves := []
	for j in count:
		var m := n * 5 + j
		var off := j - (count - 1) * 0.5
		var way := out.rotated(up, off * spread + (_luck(m + 300) - 0.5) * 0.4)
		way = (way + up * (0.10 + 0.22 * _luck(m + 500))).normalized()
		var long := _leaf_size * (1.0 - 0.12 * absf(off)) * (0.86 + 0.28 * _luck(m))
		if _open(at) and _open(at + way * long * 0.6) and _open(at + way * long) and not _buried(at + way * long):
			leaves.push_back([way, long, m])
	if leaves.size() < 2:       # one alone looks like litter
		return false
	for leaf: Array in leaves:
		_leaflet(at, up, leaf[0], leaf[1], leaf[2], paint, beat, tone, LEAFLET)
	return true


# Is there no flower at this point?
func _open(at: Vector3) -> bool:
	for flower in _flowers:
		if Vector3(flower.x, flower.y, flower.z).distance_squared_to(at) < flower.w * flower.w:
			return false
	return true


func _buried(at: Vector3) -> bool:
	for lobe: Array in _lobes:
		var shape: Transform3D = lobe[0]
		if shape.origin.distance_to(at) < _reach(shape) and (shape.affine_inverse() * at).length_squared() < 0.92:
			return true
	return false


# One leaf with a fold down its middle. It is a lighter shade of its own bush, which looks fresh in summer and right in snow.
func _leaflet(at: Vector3, up: Vector3, out: Vector3, long: float, k: int, paint: Color, beat: Vector2, tone: float, outline: Array[Vector3]) -> void:
	var side := out.cross(up).normalized()
	var over := side.cross(out)
	paint = paint.lightened(0.05 + 0.11 * _luck(k + 700))
	# Snow lies on whatever faces up, so a leaf faces up exactly as much as the bush does.
	var flat := Vector3(up.x, 0.0, up.z)
	for half: float in [-1.0, 1.0]:
		var first := points.size()
		var way := flat + Vector3(side.x, 0.0, side.z) * half * 0.35 * flat.length()
		way = way.normalized() * flat.length() + Vector3.UP * up.y
		for p in outline:
			_point(at + (out * p.x + side * p.y * half + over * p.z) * long, way, paint if half > 0.0 else paint.darkened(0.13), beat, tone + 0.10 + 0.10 * p.x)
		for n in range(1, outline.size() - 1):
			index.append_array([first, first + n, first + n + 1] if half < 0.0 else [first, first + n + 1, first + n])


# A drawing that replaces a lobe still takes the lobe's numbers, so whatever comes after it stays where it was.
func _instead() -> void:
	_rng.randf()
	_rng.randi()
	_rng.randf()


# Rings round a line that starts at `at` and runs along `way`: a stalk, a bud, a seed head. Each row holds how far out it is,
# how far along, and its paint, then the same for every second corner if that differs. A row at 0 closes the shape.
# `lit` turns its sides to the light by that much, and `tone` is how light it is if it is made of leaves.
func _turned(at: Vector3, way: Vector3, rows: Array, sides: int, part: float, beat := Vector2(0.5, 1.0), lit := 0.0, tone := 0.6) -> void:
	var side := way.cross(Vector3.BACK if absf(way.z) < 0.9 else Vector3.RIGHT).normalized()
	var before := 0
	var was := 0
	for i in rows.size():
		var row: Array = rows[i]
		var low: Array = rows[maxi(i - 1, 0)]
		var high: Array = rows[mini(i + 1, rows.size() - 1)]
		var first := points.size()
		var count := sides if row[0] > 0.0 else 1
		for k in count:
			var out := side.rotated(way, TAU * k / sides)
			var from := 3 if k % 2 == 1 and row.size() > 3 else 0
			var paint: Color = row[from + 2]
			paint.a = part
			var n: Vector3 = out * (high[1] - low[1] if count > 1 else 0.0) - way * (high[0] - low[0])
			_point(at + out * row[from] + way * row[from + 1], (n.normalized() + Vector3.UP * lit).normalized(), paint, beat, tone)
		for k in (maxi(count, was) if i > 0 else 0):
			var next := (k + 1) % maxi(count, was)
			if was == 1:
				index.append_array([before, first + k, first + next])
			elif count == 1:
				index.append_array([before + k, first, before + next])
			else:
				index.append_array([before + k, first + k, before + next, before + next, first + k, first + next])
		before = first
		was = count


# A stalk with three sides, each in its own shade. It ends inside the flower it carries, so it needs a point only for whoever
# looks for its end. It is lit from above like a blade. To the shader it is a petal, so it goes when its flower goes.
func _stem(root: Vector3, top: Vector3, r: float, paint: Color, bends := 1, pointed := false, part := PETAL) -> void:
	paint.a = part
	var way := (top - root).normalized()
	var side := way.cross(Vector3.BACK).normalized()
	var bow := Vector3(root.x - top.x, 0, root.z - top.z) * 0.15     # it leaves the ground upright
	var first := points.size()
	for i in bends + 1:
		var t := (0.95 if pointed else 1.0) * i / bends
		for k in 3:
			var out := side.rotated(way, TAU * k / 3.0)
			var tone: float = [0.10, 0.60, 0.95][k] - 0.25 * (1.0 - t)
			_point(root.lerp(top, t) + bow * sin(PI * t) + out * r * (1.0 - 0.3 * t), Vector3.UP, paint.darkened(0.44 * (1.0 - tone)) if part == PETAL else paint, Vector2(0.5, t), tone)
	if pointed:
		_point(top, Vector3.UP, paint, Vector2(0.5, 1.0), 0.6)
	for i in bends + int(pointed):
		for k in 3:
			var a := first + i * 3 + k
			var b := first + i * 3 + (k + 1) % 3
			if i < bends:
				index.append_array([a, a + 3, b, b, a + 3, b + 3])
			else:
				index.append_array([a, first + bends * 3 + 3, b])


# One ring of cupped petals. `heart` is their colour in the middle of the flower and `rim` the one outside. A petal is `wide`
# times as wide as it is long and rises by `lift`, but `curl` bends its rim back down. `half` is its outline. One edge lies
# higher by `tuck` times its length, so that each petal lies under the next.
func _petal_ring(at: Vector3, way: Vector3, count: int, r: float, lift: float, wide: float, turn: float, heart: Color, rim: Color,
		part: float, both := false, curl := 0.0, beat := Vector2(0.5, 0.5), half: Array[Vector3] = BLUNT, tuck := 0.05) -> void:
	var side := way.cross(Vector3.BACK if absf(way.z) < 0.9 else Vector3.RIGHT).normalized()
	var middle := heart.lerp(rim, 0.55)
	heart.a = part
	middle.a = part
	rim.a = part
	for k in count:
		var out := side.rotated(way, turn + TAU * k / count)
		var across := way.cross(out)
		var before := points.size()
		var was := 0
		for p in half:
			var bent := lift * (p.z - 1.1 * curl * pow(maxf(p.x - 0.5, 0.0) / 0.52, 1.5))
			var first := points.size()
			for edge: float in ([1.0, -1.0] if p.y > 0.0 else [0.0]):
				_point(at + (out * p.x + across * p.y * edge * wide) * r + way * (bent + tuck * r * edge), Vector3.UP, heart if p.x < 0.1 else middle if p.x < 0.6 else rim, beat, 0.6)
			var faces := []
			if was == 1:
				faces = [[before, first, first + 1]]
			elif was == 2 and p.y > 0.0:
				faces = [[before, first, before + 1], [before + 1, first, first + 1]]
			elif was == 2:
				faces = [[before, first, before + 1]]
			for f: Array in faces:
				index.append_array(f)
				if both:
					index.append_array([f[0], f[2], f[1]])
			before = first
			was = 2 if p.y > 0.0 else 1


# The green cup that a flower sits in. Its back is at `at`.
func _sepals(at: Vector3, way: Vector3, r: float, deep: float, sides := 5) -> void:
	_turned(at, way, [[0.0, -deep, BOX.darkened(0.25)], [r, 0.0, BOX.lightened(0.08)]], sides, PETAL, Vector2(0.5, 0.5))


# Where a flower that reaches `room` far fits on a lobe: as near to `way` as the other flowers and the lobes next to it allow.
# Zero if it fits nowhere.
func _free_way(middle: Vector3, size: Vector3, way: Vector3, room: float) -> Vector3:
	for n in 24:
		var tried := way.rotated(Vector3.UP, 0.24 * ((n % 12 + 1) / 2) * (1.0 if n % 2 else -1.0))
		if n > 11:
			tried = tried.lerp(Vector3.UP, 0.35).normalized()
		var at := middle + tried * size
		var free := true
		for flower in _flowers:
			free = free and Vector3(flower.x, flower.y, flower.z).distance_to(at) > (flower.w + room) * 0.94
		for lobe: Array in _lobes:
			var shape: Transform3D = lobe[0]
			if not free or shape.origin.is_equal_approx(middle) or shape.origin.distance_to(at) > _reach(shape) + room:
				continue
			free = ((shape.affine_inverse() * at).length() - 1.0) * _reach(shape) > room * 0.62
		if free:
			return tried
	return Vector3.ZERO


static func _reach(shape: Transform3D) -> float:
	return maxf(shape.basis.x.length(), maxf(shape.basis.y.length(), shape.basis.z.length()))


static func _least(shape: Transform3D) -> float:
	return minf(shape.basis.x.length(), minf(shape.basis.y.length(), shape.basis.z.length()))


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
	if tone > TWIG:
		tone = TAU * radii[1]     # the bark goes round a limb a whole number of times
	var side := Vector3.RIGHT
	var first := -1
	var run: float = line[0].y
	for i in line.size():
		if i > 0:
			run += line[i].distance_to(line[i - 1])
		var along: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		side = (side - along * side.dot(along)).normalized()
		var back := side.cross(along)
		for k in sides + 1:
			var turn := TAU * k / sides
			var out := side * cos(turn) + back * sin(turn)
			var r: float = radii[i]
			if i == 0 and flare > 0.0:
				r *= 1.0 + flare * (0.5 + 0.5 * cos(turn * 4.0))
			var at := _point(line[i] + out * r, out, paint, Vector2(float(k) / sides, run), tone)
			if first < 0:
				first = at
			if i > 0 and k > 0:
				index.append_array([at - sides - 2, at, at - 1, at - sides - 2, at - sides - 1, at])
				if fine and tone > TWIG and radii[i] + radii[i - 1] > 0.06:
					_along.append_array([at - sides - 1, at])
					_thick.append_array([radii[i - 1], radii[i]])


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
		_puffs(seat[0], seat[1], 3, seat[2] + 0.05, paint, NEEDLE, -0.45, 2 if fine else 3)
	_coat = 23
	_leaf_size = 0.092
	_piece = 0.092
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


# Small flowers have five open petals round a yellow eye, large ones are full roses. Each sits in a green cup on the leaves.
func _blooms(seats: Array, count: int, r: float, petals: Color) -> void:
	for k in count:
		var seat: Array = seats[k % seats.size()]
		var y := _rng.randf_range(0.1, 0.85)
		var way := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4) * sqrt(1.0 - y * y) + Vector3.UP * y
		_instead()
		_instead()
		if not fine:
			continue
		if r > 0.06:
			_seated_rose(seat[0], seat[1], way, r * 1.15, k, petals, PETAL)
			continue
		way = _free_way(seat[0], seat[1], way, r * 1.3)
		if way == Vector3.ZERO:
			continue
		var at: Vector3 = seat[0] + way * seat[1] + way * r * 0.14
		_flowers.push_back(Vector4(at.x, at.y, at.z, r * 1.3))
		_sepals(at + way * r * 0.10, way, r * 0.42, r * 1.05)
		_petal_ring(at, way, 5, r * 1.3, r * 0.62, 1.15, k * 1.7, petals.darkened(0.22), petals.lightened(0.10), PETAL, true, 0.35, Vector2(0.5, 0.5), ROUND)
		var eye := Color("#ffc21f")
		_turned(at + way * r * 0.10, way, [[r * 0.30, 0.0, eye.darkened(0.25)], [r * 0.24, r * 0.20, eye], [0.0, r * 0.26, eye.lightened(0.35)]], 8, PETAL, Vector2(0.5, 0.5))


# A rose on a lobe, if there is room for it.
func _seated_rose(middle: Vector3, size: Vector3, way: Vector3, r: float, turn: float, paint := Color.WHITE, part := DYED) -> void:
	way = _free_way(middle, size, way, r)
	if way == Vector3.ZERO:
		return
	var at := middle + way * size + way * r * 0.26
	_flowers.push_back(Vector4(at.x, at.y, at.z, r * 0.95))
	_rose_head(at, way, r, turn, paint, part)


# One clipped metre. Beyond half a metre it is inside the next piece, or it is the round end of the run. So a run of pieces
# is one long bush. Its leaves lie close, as the shears left them.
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
	# Its outline turns by the same angle at every corner, from one foot over the top to the other. So its corners are round,
	# though it has no more sides than it needs. Its foot is open, in the grass.
	const SIDES := 20
	const BEAT := Vector2(0.3, 0.25)
	var first := points.size()
	for j in 8:
		for k in SIDES + 1:
			var way := _clipped(lerpf(-2.62, 2.62, float(k) / SIDES))
			var at := _hedge_end(way, 90.0 - 30.0 * j if j < 4 else 30.0 * j - 120.0, j > 3)
			_point(at[0], at[1], paint, BEAT, 0.36)
			if j > 0 and k > 0:
				var b := points.size() - 1
				var a := b - SIDES - 1
				index.append_array([a - 1, b - 1, a, a, b - 1, b])
	_leaf_size = 0.068
	for right: bool in [false, true]:
		var rim := first + 7 * (SIDES + 1) if right else first
		var middle := _point(Vector3(0.62 if right else -0.62, 0.40, 0.0), Vector3.RIGHT if right else Vector3.LEFT, paint, BEAT, 0.36)
		for k in SIDES + 1:
			var a := rim + k
			var b := rim + (k + 1) % (SIDES + 1)
			index.append_array([middle, b, a] if right else [middle, a, b])
		for k in 7:      # leaves right up to its edge and over it
			var way := _clipped(k * 2.4 + 0.5) * sqrt((k + 0.6) / 7.0)
			way.x = maxf(way.x, -0.62)
			var out := maxf(absf(way.x), absf(way.y))
			var at := _hedge_end(way / maxf(out, 0.86), 90.0 if out < 0.86 else remap(out, 0.86, 1.0, 80.0, 25.0), right)
			if out < 0.86:
				at[0] = Vector3(at[0].x, 0.40 + way.x * 0.45, way.y * 0.30)
			_sprig(at[0], at[1], Vector3.UP, 3, 0.85, k, paint, BEAT, 0.36)
	# Small groups of leaves all over it, as many on every hand's breadth of the outline.
	var line := PackedFloat32Array([0.0])
	var turns := PackedFloat32Array([-2.36])
	for i in 60:
		turns.push_back(-2.36 + 4.72 * (i + 1) / 60.0)
		var step := _clipped(turns[-1]) - _clipped(turns[-2])
		line.push_back(line[-1] + Vector2(step.x * 0.45, step.y * 0.30).length())
	for k in 39:
		var at := _hedge_end(_clipped(turns[line.bsearch(fposmod(k * 0.618034 + 0.05 * _luck(k + 50), 1.0) * line[-1])]), 0.0, true)
		at[0].x = (k + 1.4 * _luck(k + 90)) / 39.0 - 0.5
		_sprig(at[0], at[1], Vector3.UP, 3, 0.85, k + 20, paint, BEAT, 0.36)


# A square with round corners, as large as 1 on every side: where its outline faces this way. X is up.
static func _clipped(turn: float) -> Vector2:
	var way := Vector2.from_angle(turn)
	way = Vector2(signf(way.x) * pow(absf(way.x), 1.0 / 3.0), signf(way.y) * pow(absf(way.y), 1.0 / 3.0))
	return way * pow(pow(way.x, 4.0) + pow(way.y, 4.0), -0.25)


# A point on the soft edge at the end of a hedge, and which way it faces. `turn` goes from 0 degrees on its long side to 90 on its end.
static func _hedge_end(way: Vector2, turn: float, right: bool) -> Array[Vector3]:
	var a := deg_to_rad(turn)
	var small := 1.0 - 0.14 * (1.0 - cos(a))
	var end := 1.0 if right else -1.0
	return [Vector3((0.50 + 0.12 * sin(a)) * end, 0.40 + way.x * 0.45 * small, way.y * 0.30 * small),
			Vector3(0.0, pow(way.x, 3.0), pow(way.y, 3.0)).normalized() * cos(a) + Vector3.RIGHT * end * sin(a)]


# --- park planting ---------------------------------------------------------------------------------

# A full rose: five petals that curl back, four that stand up round the heart, and the rolled bud in the middle.
func _rose_head(at: Vector3, way: Vector3, r: float, turn: float, paint := Color.WHITE, part := DYED) -> void:
	if not fine:
		_spot(at + way * r * 0.2, way, r * 1.2, Color(0.94, 0.94, 0.94), DYED)
		return
	const BEAT := Vector2(0.5, 0.5)
	_sepals(at - way * r * 0.18, way, r * 0.36, r * 0.24)
	_turned(at - way * r * 0.10, way, [[r * 0.32, 0.0, paint.darkened(0.55)], [0.0, r * 0.12, paint.darkened(0.55)]], 5, part, BEAT)     # no leaf shows through its middle
	_petal_ring(at - way * r * 0.10, way, 5, r * 1.0, r * 0.42, 1.24, turn, paint.darkened(0.42), paint, part, true, 0.42, BEAT, ROUND, 0.035)
	_petal_ring(at, way, 3, r * 0.68, r * 0.50, 1.85, turn + 0.5, paint.darkened(0.50), paint.darkened(0.08), part, true, 0.15, BEAT, SMOOTH)
	# One petal rolled up into a bud. Its rim runs inwards as it goes round, so it ends inside where it began.
	const STEPS := 9
	var side := way.cross(Vector3.BACK if absf(way.z) < 0.9 else Vector3.RIGHT).normalized()
	var deep := paint.darkened(0.60)
	deep.a = part
	var first := _point(at + way * r * 0.34, Vector3.UP, deep, BEAT, 0.6)
	for k in STEPS + 1:
		var t := float(k) / STEPS
		var out := side.rotated(way, turn * 1.7 + TAU * t) * r * (0.38 - 0.15 * t)
		var rim := paint.lightened(0.06).lerp(paint.darkened(0.16), t)
		rim.a = part
		_point(at + out * 0.75 + way * r * 0.14, Vector3.UP, deep, BEAT, 0.6)
		_point(at + out + way * r * (0.52 + 0.08 * t), Vector3.UP, rim, BEAT, 0.6)
		if k > 0:
			var a := first + 2 * k - 1
			index.append_array([a, a + 1, a + 2, a + 2, a + 1, a + 3, first, a + 3, a + 1])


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
		_puffs(seat[0], Vector3(r, r * 0.86, r), 2, 0.35 + 0.4 * seat[0].y, leaf, NEEDLE, -0.45, 0 if fine else 2)
	for k in 17:
		var seat: Array = seats[k % seats.size()]
		var y := _rng.randf_range(0.30, 0.98)
		var way := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4 + turn) * sqrt(1.0 - y * y) + Vector3.UP * y
		var size := _rng.randf_range(0.085, 0.115)
		if fine:
			_seated_rose(seat[0], Vector3(seat[1], seat[1] * 0.86, seat[1]), way, size, k)
		elif k % 2 == 0:
			_rose_head(seat[0] + way * seat[1] * 1.12, way, size, k)
	_coat = 13
	_leaf_size = 0.09
	_piece = 0.092


# One arm's length of climbing rose. It lies along X and hugs whatever it is tied to.
func _climber(_variant: int) -> void:
	trunk = 0.0
	var leaf := Color("#377d43")
	_wood([Vector3(-0.5, 0.02, 0.03), Vector3(-0.15, 0.05, -0.05), Vector3(0.2, 0.0, 0.05), Vector3(0.52, 0.03, 0.0)], [0.020, 0.018, 0.016, 0.014], WARM, 4)
	var roses := []
	for k in 5:
		var at := Vector3(-0.42 + 0.21 * k, _rng.randf_range(-0.04, 0.10), 0.10 * (1.0 if k % 2 else -1.0))
		var r := _rng.randf_range(0.17, 0.23)
		_lobe(at, Vector3(r * 1.15, r * 0.85, r), 0.34 + 0.12 * (k % 3), leaf, NEEDLE, 0.9)
		_puffs(at, Vector3(r * 1.15, r * 0.85, r), 2, 0.39 + 0.12 * (k % 3), leaf, NEEDLE, -0.45, 0 if fine else 2)
		for j in 2 + k % 2:
			var turn := j * 2.1 + k * 1.3
			var way := Vector3(_rng.randf_range(-0.35, 0.35), cos(turn), sin(turn)).normalized()
			var size := _rng.randf_range(0.065, 0.095)
			if fine:
				roses.append([at, Vector3(r * 1.15, r * 0.85, r), way, size, k + j])
			elif j == 0:
				_rose_head(at + way * r * 1.02, way, size, k + j)
	for rose: Array in roses:      # only now it is known which lobe is in the way
		_seated_rose(rose[0], rose[1], rose[2], rose[3], rose[4])
	_coat = 9
	_leaf_size = 0.08
	_piece = 0.1
	_soil = -1.0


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
	for k in 22 if fine else 9:
		var reach := 0.42 * sqrt((k + 0.5) / (22.0 if fine else 9.0))
		var root := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4) * reach
		var top := root * 1.10 + Vector3.UP * (0.40 - 0.42 * reach + _rng.randf_range(-0.03, 0.06))
		var way := (root * 0.9 + Vector3.UP).normalized()
		if fine:
			var rim := Color.WHITE.darkened(0.14 * (k % 3 / 2.0))
			_petal_ring(top, way, 6 if variant == 0 else 5, 0.064 if variant == 0 else 0.074, 0.014, 0.92 if variant == 0 else 1.15, k, rim.darkened(0.30), rim, DYED)
			_spot(top + way * 0.012, way, 0.024, Color("#ffd65a") if variant == 0 else Color("#6b3a2a"), PETAL)
			# A stalk that widens to a cup under the flower. It is a petal to the shader, so none is left in the snow.
			var up := (top - root).normalized()
			_turned(root, up, [[0.0, 0.0, STALK.darkened(0.3)], [0.008, top.distance_to(root) - 0.003, STALK]], 3, PETAL, Vector2(0.5, 0.5), 1.3)
		else:
			_spot(top, way, 0.115, Color.WHITE, DYED)
	_coat = 8
	_leaf_size = 0.08


# A small flat disc: the eye of a flower, or a whole flower seen from across the park.
func _spot(at: Vector3, way: Vector3, r: float, paint: Color, part: float) -> void:
	paint.a = part
	var side := way.cross(Vector3.BACK if absf(way.z) < 0.9 else Vector3.RIGHT).normalized()
	var first := points.size()
	for k in 7 if fine else 4:
		_point(at + side.rotated(way, TAU * k / (7.0 if fine else 4.0)) * r, Vector3.UP, paint, Vector2(0.5, 0.5), 0.6)
		if k > 1:
			index.append_array([first, first + k, first + k - 1])


# A tall fountain of grass with pale plumes. It bows a long way in the wind.
func _plumes(_variant: int) -> void:
	trunk = 0.0
	_spray(34 if fine else 12, 0.62, 1.05, 0.045 if fine else 0.13, Color("#6fa850"), 0.2)
	for k in 9 if fine else 5:
		var way := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4 + 0.5)
		var tall := _rng.randf_range(1.30, 1.75)
		var top := way * (0.10 + 0.035 * k) + Vector3.UP * tall
		_blade(way * 0.05, top, 0.022 if fine else 0.05, Color("#b9a765"))
		_lobe(top - Vector3.UP * 0.02, Vector3(0.05, 0.20, 0.05), 0.75, Color("#ecd9ac"), GRASS, 0.8, true)
		_lobe(top + way * 0.03 - Vector3.UP * 0.14, Vector3(0.06, 0.13, 0.06), 0.5, Color("#ecd9ac"), GRASS, 0.8, true)


# Knee high meadow: seed heads, poppies, cornflowers and the odd ox-eye.
func _meadow(variant: int) -> void:
	trunk = 0.0
	var green := [Color("#7aae4c"), Color("#94b356")][variant] as Color
	for k in 42 if fine else 12:
		var root := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4) * 0.78 * sqrt((k + 0.5) / (42.0 if fine else 12.0))
		var tip := root + Vector3(_rng.randf_range(-0.16, 0.16), _rng.randf_range(0.26, 0.56), _rng.randf_range(-0.16, 0.16))
		if not fine:
			_blade(root, tip, 0.18, green, GRASS, 0.25 + 0.3 * (k % 3))
		elif k % 6 != 5:
			_long_leaf(root, tip, 0.045, green, 0.30 + 0.25 * (k % 3))
	for k in 9 if fine else 5:
		var root := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4 + 1.0) * 0.7 * sqrt((k + 0.5) / 9.0)
		var top := root + Vector3.UP * _rng.randf_range(0.42, 0.62)
		var kind := (k + variant) % 3      # a poppy, a cornflower or an ox-eye
		var paint: Color = [Color("#e2473f"), Color("#5f7fe0"), Color("#fffaf0")][kind]
		if not fine:
			_spot(top, Vector3.UP, 0.10, paint, PETAL)
			continue
		_blade(root, top - Vector3.UP * 0.007, 0.014, STALK)
		var way := (Vector3.UP + Vector3.RIGHT.rotated(Vector3.UP, k * 1.7) * 0.30).normalized()
		_petal_ring(top, way, 5, 0.055, 0.016, 1.15, k, paint.darkened(0.25), paint, PETAL, true, 0.0, Vector2(0.5, 1.0), SMOOTH, 0.03)
		_spot(top + way * 0.011, way, 0.021, Color("#ffc21f") if kind == 2 else Color("#4a3030"), PETAL)


# Round pads with a cut, flat on the water, and one flower among them. Close up the rim of a pad turns up, except where the
# next one lies on it.
func _lily(_variant: int) -> void:
	trunk = 0.0
	var pads := []
	for k in 6:
		var at := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4) * (0.12 + 0.105 * k) + Vector3.UP * (0.004 + (0.007 if fine else 0.003) * k)
		pads.append([at, _rng.randf_range(0.17, 0.27), _rng.randf() * TAU, Color("#5da352").lerp(Color("#3f8a55"), _rng.randf())])
	var flower := Vector3(0.16, 0.02, 0.05)
	var sides := 28 if fine else 7
	for k in 6:
		var at: Vector3 = pads[k][0]
		var r: float = pads[k][1]
		var paint: Color = pads[k][3]
		paint.a = GRASS
		if fine and Vector2(at.x - flower.x, at.z - flower.z).length() < r:
			flower.y = maxf(flower.y, at.y + 0.006)
		var middle := _point(at, Vector3.UP, paint, Vector2(0.5, 0.0), 0.75)
		for s in sides + 1:
			var a: float = pads[k][2] + 0.22 + (TAU - 0.44) * s / sides
			var out := Vector3(cos(a), 0.0, sin(a)) * r
			if not fine:
				_point(at + out + Vector3.UP * 0.008, Vector3.UP, paint, Vector2(0.5, 0.0), 0.5)
				if s > 0:
					index.append_array([middle, middle + s, middle + s + 1])
				continue
			var lift := 0.010
			for other: Array in pads.slice(k + 1):
				if Vector2(at.x + out.x - other[0].x, at.z + out.z - other[0].z).length() < other[1] + 0.02:
					lift = 0.0
			_point(at + out * 0.90 + Vector3.UP * 0.001, Vector3.UP, paint, Vector2(0.5, 0.0), 0.52)
			_point(at + out + Vector3.UP * lift, Vector3.UP, paint, Vector2(0.5, 0.0), 0.92 if lift > 0.0 else 0.52)
			if s > 0:
				var n := middle + 2 * s
				index.append_array([middle, n - 1, n + 1, n - 1, n, n + 1, n + 1, n, n + 2])
	for ring: Array in [[8, 0.14, 0.05, 1.0], [6, 0.10, 0.09, 0.93], [4, 0.05, 0.09, 0.84]]:
		if fine or ring[0] == 8:
			var rim := Color(ring[3], ring[3], ring[3])
			_petal_ring(flower, Vector3.UP, ring[0], ring[1], ring[2], 0.72 if ring[0] > 4 else 0.95, ring[1] * 9.0, rim.darkened(0.2), rim, DYED, true)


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
		if fine:
			_seated_rose(seat[0], seat[1], way, size, k)
		elif k % 2 == 0:
			_rose_head(at, way, size, k)
	_coat = 12
	_leaf_size = 0.17


# Two clipped balls for a pot. The pot is the builder's.
func _topiary(_variant: int) -> void:
	trunk = 0.0
	_wood([Vector3.ZERO, Vector3.UP * (0.2 if fine else 1.1)], [0.06, 0.05], BROWN, 14 if fine else 7)
	if not fine:
		_lobe(Vector3.UP * 0.62, Vector3.ONE * 0.55, 0.36, BOX, NEEDLE, 0.2)
		_lobe(Vector3.UP * 1.42, Vector3.ONE * 0.37, 0.62, BOX, NEEDLE, 0.2)
		return
	const BEAT := Vector2(0.4, 0.2)
	var shade := BOX.darkened(0.45)      # where they meet the shears leave a dark crease
	shade.a = NEEDLE
	var paint := BOX
	paint.a = NEEDLE
	_leaf_size = 0.040
	# How high the middle of a ball is, its size, its tone, where it starts and ends in degrees, in how many steps, its leaves.
	for ball: Array in [[0.62, 0.55, 0.36, -82.0, 68.5, 13, 46], [1.42, 0.37, 0.62, -56.0, 90.0, 13, 26]]:
		var r: float = ball[1]
		var rows := []
		for i: int in ball[5] + 1:
			var a := deg_to_rad(lerpf(ball[3], ball[4], float(i) / ball[5]))
			var crease: bool = i == ball[5] if r > 0.5 else i == 0
			rows.append([0.0 if a > 1.57 else r * cos(a), r * sin(a), shade if crease else BOX])
		_turned(Vector3.UP * ball[0], Vector3.UP, rows, 20, NEEDLE, BEAT, 0.0, ball[2])
		for k: int in ball[6]:
			var y := lerpf(sin(deg_to_rad(ball[3] + 22.0)), sin(deg_to_rad(ball[4] - 9.0)), (k + 0.5) / ball[6])
			var up := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4) * sqrt(1.0 - y * y) + Vector3.UP * y
			var side := up.cross(Vector3.UP).normalized()
			var out := side.cross(up).rotated(up, (_luck(k + 40) - 0.5) * 2.6)
			_leaflet(Vector3.UP * ball[0] + up * r * 0.996, up, (out + up * 0.10).normalized(), _leaf_size * (0.85 + 0.3 * _luck(k)), k, paint, BEAT, ball[2] + 0.02, TINY)
	for k in 9:      # and a few leaves stand in that crease
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * (k + 0.5 * _luck(k)) / 9)
		var up := (way * 0.6 + Vector3.UP * 0.8).normalized()
		_leaflet(Vector3.UP * 1.123 + way * 0.222, up, (way + Vector3.UP * 0.1).normalized(), 0.06, k, paint, BEAT, 0.42, TINY)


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


# A leaf of grass, pointed at both ends. It bends over in a curve and is darker at its root, so that a clump has depth.
# A `fold` makes a gutter of it, as deep as that share of its width. Its two sides are lit from above, like a blade's.
func _long_leaf(root: Vector3, tip: Vector3, wide: float, paint: Color, tone := 0.6, bends := 2, fold := 0.0) -> void:
	paint.a = GRASS
	var across := (tip - root).cross(Vector3.UP)
	across = (across if across.length() > 0.001 else Vector3.RIGHT).normalized() * wide * 0.5
	var crest := root.lerp(tip, 0.5) + Vector3.UP * (tip.y - root.y) * 0.34
	var first := _point(root, Vector3.UP, paint, Vector2(0.5, 0.0), tone - 0.4)
	var row := 3 if fold > 0.0 else 2
	for n in bends:
		var t := (n + 1.0) / (bends + 1.0)
		var at := root.lerp(crest, t).lerp(crest.lerp(tip, t), t)
		var half := across * pow(sin(PI * pow(t, 0.63)), 0.75)      # widest at a third of its length
		for j in row:
			var side := 2.0 * j / (row - 1) - 1.0
			_point(at + half * side - Vector3.UP * wide * fold * (1.0 - absf(side)), Vector3.UP, paint, Vector2(0.5, t), tone + 0.35 * t - 0.12 - fold * (1.0 - side * 0.5) * 0.4)
	var last := _point(tip, Vector3.UP, paint, Vector2(0.5, 1.0), tone + 0.25)
	for j in row - 1:
		_both(first, first + 1 + j, first + 2 + j)
		for n in bends - 1:
			var a := first + 1 + n * row + j
			_both(a, a + row, a + 1)
			_both(a + 1, a + row, a + row + 1)
		_both(last - row + j, last, last - row + j + 1)


func _both(a: int, b: int, c: int) -> void:
	index.append_array([a, b, c, a, c, b])


# A clump of leaves. In a `lawn` a short one does not lean out far, or it would lie there like a scrap of paper.
func _spray(count: int, reach: float, tall: float, wide: float, paint: Color, spread := 0.16, bends := 2, fold := 0.0, lawn := false) -> Array:
	var tips := []
	for k in count:
		var way := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4 + _rng.randf_range(-0.3, 0.3))
		var root := way * spread * _rng.randf_range(0.1, 1.0)
		var far := _rng.randf_range(0.4, 1.0)
		var high := _rng.randf_range(0.65, 1.0)
		var long := far * reach + high * tall
		var broad := wide
		if lawn:      # a short blade stands up and is slender, or it looks like a scrap from above
			far *= lerpf(0.35, 1.0, (high - 0.65) / 0.35)
			broad *= clampf(long * 2.2, 0.5, 1.0)
		var tip := root + way * reach * far + Vector3.UP * tall * high
		if fine:
			# The long ones have one more bend: they are the ones that show their outline.
			_long_leaf(root, tip, broad, paint, 0.45 + 0.25 * (k % 2), bends + int(lawn and long > 0.41), fold)
		else:
			_blade(root, tip, wide, paint, GRASS, 0.35 + 0.35 * (k % 2))
		tips.append(tip)
	return tips


func _tuft(variant: int) -> void:
	trunk = 0.0
	_spray(12, 0.22, 0.30 + 0.08 * variant, 0.055, Color("#5fa84c"), 0.2, 2, 0.0, true)


# Bulrushes: a brown velvet head on a stiff stalk that comes out of a pale sleeve, with what is left of the flower above it as
# a thin spike.
func _reeds(_variant: int) -> void:
	trunk = 0.0
	_spray(12, 0.35, 1.15, 0.06, Color("#5d9a4a"), 0.3, 3)
	var brown := Color("#74452b")
	for k in 5:
		var root := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4) * 0.17
		var top := root * 1.5 + Vector3.UP * _rng.randf_range(1.05, 1.45)
		_instead()
		var way := (top - root).normalized()
		_stem(root, top - way * 0.14, 0.008, STALK, 2)
		_turned(top - way * 0.205, way, [[0.0070, 0.0, STALK.lightened(0.15)], [0.0120, 0.012, STALK.lightened(0.42)], [0.0100, 0.062, STALK.lightened(0.28)]], 6, PETAL)
		_turned(top - way * 0.15, way, [[0.0, 0.0, brown.darkened(0.34)], [0.019, 0.003, brown.darkened(0.30)], [0.030, 0.012, brown.darkened(0.20)], [0.036, 0.032, brown],
				[0.036, 0.206, brown.lightened(0.05)], [0.030, 0.229, brown.lightened(0.09)], [0.018, 0.243, brown.lightened(0.13)], [0.0, 0.249, brown.lightened(0.13)]], 14, PETAL)
		_turned(top + way * 0.095, way, [[0.0070, 0.0, HONEY], [0.0, 0.10, HONEY.lightened(0.2)]], 5, PETAL)


# Six petals in a cup. You look down into it, so it has an inside.
func _tulip(variant: int) -> void:
	trunk = 0.0
	var paint: Color = [Color("#e2473f"), Color("#ffc83d"), Color("#e77fb0")][variant]
	_spray(8, 0.13, 0.22, 0.06, STALK, 0.2, 3, 0.3)
	var foot := paint.lerp(Color("#e6eaa0"), 0.45)
	var seam := paint.darkened(0.20)
	for k in 7:
		var root := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4) * (0.06 + 0.032 * k)
		var top := root * 1.15 + Vector3.UP * _rng.randf_range(0.28, 0.40)
		_instead()
		# The flower shop cuts its tulips from the last kind and leaves out every petal, so there the stalk stays grass.
		_stem(root, top, 0.0055, STALK, 1, true, GRASS if variant == 2 else PETAL)
		# Exactly one corner of a stalk is at 1.0 along it: exteriors/wares.gd puts its own flowers there.
		_turned(top - Vector3.UP * 0.012, (Vector3.UP + root * 0.8).normalized(), [[0.014, 0.0, foot],
				[0.043, 0.030, paint, 0.040, 0.030, seam], [0.042, 0.074, paint.lightened(0.05), 0.038, 0.072, seam],
				[0.028, 0.112, paint.lightened(0.20), 0.033, 0.090, paint.darkened(0.06)], [0.0, 0.030, paint.darkened(0.86)]], 12, PETAL, Vector2(0.5, 1.0), 1.3)


func _daisy(_variant: int) -> void:
	trunk = 0.0
	_spray(7, 0.12, 0.15, 0.05, STALK, 0.2)
	var white := Color("#fffaf0")
	var eye := Color("#ffc21f")
	for k in 8:
		var root := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4) * (0.05 + 0.032 * k)
		var top := root * 1.2 + Vector3.UP * _rng.randf_range(0.18, 0.31)
		_instead()
		_stem(root, top - Vector3.UP * 0.003, 0.0045, STALK)
		var out := Vector3.RIGHT.rotated(Vector3.UP, k * 1.7)
		_long_leaf(root.lerp(top, 0.35), root.lerp(top, 0.6) + out * 0.055, 0.024, STALK, 0.55)
		# They turn to the light, each a little its own way.
		var way := (Vector3.UP + root * 1.5 + out * 0.14).normalized()
		_petal_ring(top, way, 11, 0.064, 0.009, 0.42, k, white.darkened(0.24), white, PETAL, true, 0.25, Vector2(0.5, 1.0), SMOOTH, 0.015)
		_turned(top + way * 0.0032, way, [[0.0195, 0.0, eye.darkened(0.28)], [0.0160, 0.0085, eye], [0.0, 0.0130, eye.lightened(0.3)]], 12, PETAL)


# Soft spikes of small flowers. They sit in whorls that nearly touch, but for the lowest one, and grow out of a green cup.
func _lavender(_variant: int) -> void:
	trunk = 0.0
	_spray(9, 0.2, 0.22, 0.04, Color("#6f9e6a"), 0.18)
	var paint := Color("#9672cf")
	for k in 13:
		var foot := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4) * (0.04 + 0.012 * k)
		var top := foot * 1.9 + Vector3.UP * _rng.randf_range(0.36, 0.48)
		_instead()
		var way := (top - foot * 0.6).normalized()
		_stem(foot * 0.6, top - way * 0.08, 0.004, STALK)
		var rows := [[0.0040, -0.094, STALK.darkened(0.1)], [0.0165, -0.078, paint.darkened(0.30)], [0.0185, -0.062, paint], [0.0125, -0.049, paint.darkened(0.42)],
				[0.0210, -0.034, paint.darkened(0.04)], [0.0205, -0.010, paint.darkened(0.16)], [0.0185, 0.014, paint.lightened(0.10)],
				[0.0120, 0.044, paint.lightened(0.08)], [0.0, 0.062, paint.lightened(0.26)]]
		if k % 3 == 2:      # a younger, shorter one
			rows.remove_at(5)
			for n: int in [5, 6, 7]:
				rows[n][1] -= 0.022
		_turned(top, way, rows, 8, PETAL)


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

# The grain of a SAWN board runs along its longest side. Its two ends stay plain.
func _slab(at: Vector3, size: Vector3, paint: Color, part := BARK) -> void:
	var h := size * 0.5
	var grain: int = size.max_axis_index()
	for axis in 3:
		var shown := part != BARK and axis != grain
		paint.a = part if shown else BARK
		# Every board is another plank, so it gets its own wood. It lies in the middle of one if it fits.
		var side: int = 3 - axis - grain if shown else 0
		var shift: float = PLANK * (hash(at) % 400) - at[side] + (h[side] if size[side] > PLANK else PLANK * 0.5)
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
				_point(corner, n, paint, Vector2(-1.0, corner[grain] if shown else 0.0), corner[side] + shift if shown else 0.5)
			index.append_array([first, first + 2, first + 1, first, first + 3, first + 2])


# Is this the good copy of a fence, the one that stands round the plain one?
func _planed() -> bool:
	return fine and &"board" not in TIMBER


# One board of a fence. The good one has soft edges that catch the light and a soft upper end. `soft` is their width. The top of
# a post can slope to all sides over its last `roof` metres, or stay square under a cap (-1). The plain copy inside lies so deep
# that no edge of it comes through the soft ones, and ends below that slope.
func _plank(at: Vector3, size: Vector3, paint: Color, part := BARK, soft := 0.006, roof := 0.0) -> void:
	if not _planed():
		if not fine:
			at.y -= maxf(roof, 0.0) * 0.5
			size -= Vector3.ONE * (soft + 0.002) + Vector3.UP * maxf(roof, 0.0)
		_slab(at, size, paint, part)
		return
	var grain: int = size.max_axis_index()
	var h := size * 0.5
	var rings: Array[PackedVector3Array] = []
	var rows: Array[Vector2] = [Vector2(-h[grain], 0.0), Vector2(h[grain] - soft, 0.0), Vector2(h[grain], soft)]
	if roof > 0.0:
		rows = [Vector2(-h.y, 0.0), Vector2(h.y - roof, 0.0), Vector2(h.y - roof * 0.62, roof * 0.36), Vector2(h.y, h.x * 0.62)]
	elif roof < 0.0:
		rows = [Vector2(-h.y, 0.0), Vector2(h.y, 0.0)]
	for row in rows:
		rings.push_back(_edged(at, grain, row.x, Vector2(h[(grain + 1) % 3], h[(grain + 2) % 3]) - Vector2.ONE * row.y, soft))
	_loft(rings, paint, part, grain, at, soft)


# A cut across a board: a rectangle without its four corners.
static func _edged(at: Vector3, axis: int, along: float, half: Vector2, soft: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	var x := half.x
	var y := half.y
	for p: Vector2 in [Vector2(x, soft - y), Vector2(x, y - soft), Vector2(x - soft, y), Vector2(soft - x, y), Vector2(-x, y - soft), Vector2(-x, soft - y),
			Vector2(soft - x, -y), Vector2(x - soft, -y)]:
		var corner := at
		corner[axis] += along
		corner[(axis + 1) % 3] += p.x
		corner[(axis + 2) % 3] += p.y
		ring.push_back(corner)
	return ring


# Skins a row of rings that all have as many corners and turn the same way round the axis they follow. The far end is
# closed, the near one only if `shut`. Narrow strips are the soft edges, and those are a little lighter.
func _loft(rings: Array[PackedVector3Array], paint: Color, part: float, grain: int, middle: Vector3, soft: float, shut := false) -> void:
	var own := PLANK * (hash(middle) % 400 + 0.5)      # the same wood as the plain board inside it
	var count := rings[0].size()
	for i in rings.size() - 1:
		for k in count:
			var next := (k + 1) % count
			var a := rings[i][k]
			var c := rings[i + 1][k]
			var narrow := minf(a.distance_to(rings[i][next]), a.distance_to(c)) < soft * 1.6
			_facet(PackedVector3Array([a, c, rings[i + 1][next], rings[i][next]]), paint.lightened(0.07) if narrow else paint, part, grain, middle, own)
	var end := rings[-1].duplicate()
	end.reverse()
	_facet(end, paint.lightened(0.05), part, grain, middle, own)
	if shut:
		_facet(rings[0], paint, part, grain, middle, own)


# One flat side with its corners clockwise. It finds its own grain. The ends of a board have none.
func _facet(corners: PackedVector3Array, paint: Color, part: float, grain: int, middle: Vector3, own: float) -> void:
	var n := (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
	if n.y < -0.9 and corners[0].y < 0.05:     # it stands on the ground
		return
	var shown := part != BARK and absf(n[grain]) < 0.8
	var side := (grain + 1) % 3
	if absf(n[side]) > absf(n[3 - grain - side]):
		side = 3 - grain - side
	paint.a = part if shown else BARK
	var first := points.size()
	for p in corners:
		_point(p, n, paint, Vector2(-1.0, p[grain] if shown else 0.0), p[side] - middle[side] + own if shown else 0.5)
	for k in range(2, corners.size()):
		index.append_array([first, first + k - 1, first + k])


# The cap that keeps the rain off a post: a block that slopes to all four sides.
func _post_cap(at: Vector3, thick: float, paint: Color, part := BARK) -> void:
	if not _planed():
		_plank(at, Vector3(0.17, thick, 0.17), paint, part)
		return
	var h := thick * 0.5
	var rings: Array[PackedVector3Array] = []
	for row: Vector2 in [Vector2(-h, 0.055), Vector2(-h, 0.079), Vector2(0.007 - h, 0.085), Vector2(h - 0.006, 0.085), Vector2(h + 0.001, 0.081), Vector2(h + 0.024, 0.018)]:
		rings.push_back(_edged(at, 1, row.x, Vector2.ONE * row.y, 0.006))
	_loft(rings, paint, part, 0, at, 0.006)


# The round heads of nails, one row of them at a time.
func _nails(spots: Array[Vector3], way: Vector3, r: float, paint: Color, sides := 8) -> void:
	if _planed():
		for spot in spots:
			_turned(spot, way, [[r, 0.0, paint.darkened(0.12)], [0.0, r * 0.34, paint.lightened(0.10)]], sides, BARK, Vector2(-1.0, 0.0), 0.0, 0.5)


func _board(_variant: int) -> void:
	trunk = 0.0
	_plank(Vector3(-1.0, 0.80, -0.02), Vector3(0.12, 1.9, 0.12), HONEY.darkened(0.14), SAWN, 0.011, -1.0)
	_post_cap(Vector3(-1.0, 1.78, -0.02), 0.06, HONEY.lightened(0.1), SAWN)
	for y: float in [0.3, 1.4]:
		_plank(Vector3(0, y, -0.02), Vector3(2.0, 0.08, 0.05), HONEY.darkened(0.12), SAWN, 0.008)
	var nails: Array[Vector3] = []
	for k in 10:
		var x := -0.9 + 0.2 * k
		_plank(Vector3(x, 0.76 + 0.02 * (k % 3), 0.03), Vector3(0.178, 1.74, 0.03), HONEY.lightened(0.05 * (k * 7 % 3) - 0.04), SAWN)
		for y: float in [0.3, 1.4]:
			nails.append_array([Vector3(x - 0.052, y + 0.006 * sin(k * 2.0 + y), 0.0457), Vector3(x + 0.052, y - 0.006 * cos(k * 3.0 + y), 0.0457)])
	_nails(nails, Vector3.BACK, 0.0052, HONEY.darkened(0.58))


func _picket(_variant: int) -> void:
	trunk = 0.0
	_plank(Vector3(-1.0, 0.42, 0), Vector3(0.12, 1.1, 0.12), IVORY.darkened(0.06), BARK, 0.011, -1.0)
	_post_cap(Vector3(-1.0, 1.0, 0), 0.05, IVORY)
	for y: float in [0.25, 0.65]:
		_plank(Vector3(0, y, -0.01), Vector3(2.0, 0.075, 0.045), IVORY.darkened(0.1), BARK, 0.008)
	# The outline of a picket, and the same one drawn in for its soft edge. The plain one has a sharp point.
	const SOFT := 0.005
	var slack := 0.0 if fine else 0.004
	var outline: Array[Vector2] = [Vector2(-0.0575, 0), Vector2(0.0575, 0), Vector2(0.0575, 0.822), Vector2(0.0445, 0.866), Vector2(0.0155, 0.904), Vector2(0, 0.912),
			Vector2(-0.0155, 0.904), Vector2(-0.0445, 0.866), Vector2(-0.0575, 0.822)]
	var drawn: Array[Vector2] = []
	if _planed():
		for k in outline.size():
			var a := (outline[k] - outline[k - 1]).normalized()
			var b := (outline[(k + 1) % outline.size()] - outline[k]).normalized()
			var way := Vector2(a.y + b.y, -a.x - b.x)
			drawn.append(outline[k] - way / (1.0 + a.dot(b)) * SOFT)
	else:
		outline = [Vector2(slack - 0.0575, slack), Vector2(0.0575 - slack, slack), Vector2(0.0575 - slack, 0.84 - slack * 7.0), Vector2(0, 0.92 - slack * 5.0), Vector2(slack - 0.0575, 0.84 - slack * 7.0)]
	var nails: Array[Vector3] = []
	for k in 10:
		var x := -0.9 + 0.2 * k
		var rings: Array[PackedVector3Array] = []
		for row: Vector2 in ([Vector2(0.015, 1), Vector2(0.015 + SOFT, 0), Vector2(0.045 - SOFT, 0), Vector2(0.045, 1)] if _planed() else [Vector2(0.015 + slack, 0), Vector2(0.045 - slack, 0)]):
			var ring := PackedVector3Array()
			for p in (drawn if row.y > 0.0 else outline):
				ring.push_back(Vector3(x + p.x, p.y, row.x))
			rings.push_back(ring)
		_loft(rings, IVORY, BARK, 1, Vector3(x, 0.42, 0.03), SOFT if _planed() else 0.0, true)
		nails.append_array([Vector3(x + 0.004 * sin(k * 2.0), 0.25, 0.0457), Vector3(x - 0.004 * cos(k * 3.0), 0.65, 0.0457)])
	_nails(nails, Vector3.BACK, 0.0058, IVORY.darkened(0.22), 6)


# Rails that go right through their posts, each in a hole of its own with a peg to hold it.
func _rail(_variant: int) -> void:
	trunk = 0.0
	var wood := Color("#a8764c")
	_plank(Vector3(-1.0, 0.38, 0), Vector3(0.14, 1.06, 0.14), wood.darkened(0.12), SAWN, 0.018, 0.032)
	for y: float in [0.34, 0.72]:
		_plank(Vector3(0, y, 0), Vector3(2.02, 0.10, 0.06), wood, SAWN, 0.013)
		if not _planed():
			continue
		# The near end looks out of the first post of a run. In every other one it is hidden in the rail before it.
		var end := Vector3(-1.045, y, 0)
		_loft([_edged(end, 0, -0.050, Vector2(0.034, 0.014), 0.008), _edged(end, 0, -0.040, Vector2(0.046, 0.026), 0.013), _edged(end, 0, 0.0, Vector2(0.046, 0.026), 0.013)],
				wood, SAWN, 0, end, 0.013, true)
		for side: float in [-1.0, 1.0]:      # the shadow in the hole round it
			var hole := _edged(Vector3(-1, y, 0), 0, 0.0715 * side, Vector2(0.060, 0.040), 0.016)
			if side > 0.0:
				hole.reverse()
			_facet(hole, wood.darkened(0.62), BARK, 0, end, 0.0)
		for way: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
			_turned(Vector3(-1, y, 0) + way * 0.069, way, [[0.0135, 0.0, wood.darkened(0.45)], [0.0130, 0.0050, wood.lightened(0.04)], [0.0, 0.0072, wood.lightened(0.10)]], 12,
					BARK, Vector2(-1.0, 0.0), 0.0, 0.5)


# The door faces +Z. Its foot goes well into the ground, so it can stand on a slope.
func _shed(variant: int) -> void:
	trunk = 0.0
	var wall: Color = [Color("#b9574a"), Color("#6f9fae"), Color("#c9a25d")][variant]
	var roof := Color("#5b4a66")
	_slab(Vector3(0, 0.62, 0), Vector3(2.3, 2.44, 1.8), wall, SAWN)
	for x: float in [-1.15, 1.15]:
		for z: float in [-0.9, 0.9]:
			_slab(Vector3(x, 0.65, z), Vector3(0.1, 2.5, 0.1), IVORY)
	# Gable ends, then two slabs of roof with an overhang.
	for way: float in [-1.0, 1.0]:
		wall.a = SAWN     # its planks stand on those of the wall
		var a := _point(Vector3(-1.15 * way, 1.84, 0.9 * way), Vector3.BACK * way, wall, Vector2(-1, 1.84), 1.15 - 1.15 * way)
		_point(Vector3(1.15 * way, 1.84, 0.9 * way), Vector3.BACK * way, wall, Vector2(-1, 1.84), 1.15 + 1.15 * way)
		_point(Vector3(0, 2.5, 0.9 * way), Vector3.BACK * way, wall, Vector2(-1, 2.5), 1.15)
		index.append_array([a, a + 2, a + 1])
		var first := points.size()
		_slab(Vector3.ZERO, Vector3(1.52, 0.09, 2.14), roof)
		var tilt := Transform3D(Basis(Vector3.BACK, -way * 0.522), Vector3(0.61 * way, 2.20, 0))
		for i in range(first, points.size()):
			points[i] = tilt * points[i]
			normals[i] = tilt.basis * normals[i]
	_slab(Vector3(-0.35, 0.82, 0.91), Vector3(0.86, 1.72, 0.05), IVORY.darkened(0.05))
	_slab(Vector3(-0.35, 0.82, 0.935), Vector3(0.72, 1.58, 0.05), wall.darkened(0.25), SAWN)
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
		_slab(Vector3(0, 0.05, 0.98 * way), Vector3(3.16, 0.36, 0.09), wood, SAWN)
		_slab(Vector3(1.54 * way, 0.05, 0), Vector3(0.09, 0.36, 1.9), wood.darkened(0.08), SAWN)
	for k in 6:
		var x := -1.2 + 0.48 * k
		_lobe(Vector3(x, 0.24, 0.62), Vector3(0.19, 0.14, 0.19), 0.7, Color("#7cc05e"), GRASS, 0.2, true)
		_lobe(Vector3(x, 0.32, 0.62), Vector3(0.10, 0.09, 0.10), 0.9, Color("#a5d97e"), GRASS, 0.2, false)
		_slab(Vector3(x, 0.72, 0.0), Vector3(0.03, 1.2, 0.03), HONEY, SAWN)
		_lobe(Vector3(x, 0.46, 0.0), Vector3(0.20, 0.32, 0.18), 0.4, FOREST, GRASS, 0.5, true)
		_lobe(Vector3(x + 0.03, 0.92, 0.0), Vector3(0.15, 0.24, 0.14), 0.6, FOREST, GRASS, 0.6, false)
		_lobe(Vector3(x + 0.14, 0.55, 0.12), Vector3.ONE * 0.05, 0.7, Color("#df3c30"), PETAL, 0.4, false)
		_lobe(Vector3(x - 0.12, 0.40, 0.13), Vector3.ONE * 0.045, 0.7, Color("#df3c30"), PETAL, 0.4, false)
	for k in 8:
		for j in 5:
			var root := Vector3(-1.25 + 0.36 * k, 0.14, -0.62)
			_blade(root, root + Vector3.RIGHT.rotated(Vector3.UP, j * 1.3 + k) * 0.1 + Vector3.UP * 0.24, 0.05, STALK)
