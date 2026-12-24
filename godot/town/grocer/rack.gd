extends "res://town/grocer/stock.gd"
## The rack behind a belt: packets on pegs over a tray of magazines. A packet hangs
## from the origin and a magazine stands on it. The shop draws the ones at the back
## and goods.gd the front ones, which a hand can take.

const LANE := Vector3(-4.22, 0, -2.65)   # the first till, on the floor. The next is NEXT further in
const NEXT := Vector3(0, 0, -2.59)
const PEGS := 6
const TITLES := ["FRESH", "GAMES", "FIELDS", "MOM", "GOAL", "LIFE", "SCIENCE", "BIKES"]
const COVERS := [Color("99daab"), Color("ffbd45"), CREAM, Color("ffa8a0"), GOLD, CREAM, Color("ffa8a0"), Color("99daab")]
const FILLINGS := ["GUMS", "NUTS", "MINTS", "CHEWS", "DROPS", "SEEDS"]
const BAGS := [Color("994d91"), Color("e98a3c"), Color("327270"), Color("ffbd45"), Color("4a88c0"), Color("8aba50")]
const SWEETS := [Color("ff9fb0"), Color("8a5433"), Color("e9fbf2"), Color("d8382f"), Color("ffbd45"), Color("73403d")]
const GOLD := Color("ffbd45")
const BRICK := Color("b62e38")
const TEAL := Color("327270")
const BLUE := Color("4a88c0")
const NIGHT := Color("243f86")
const INK := Color("251c30")
const PAPER := Color("f6efdc")
const PAGE := Vector2(.274, .412)
const THICK := .007
const CELL := Vector2(PAGE.x / 4, PAGE.y / 8)
const CORNER := .062   # how much of the cover's corner has been thumbed over
const ROLL := .019
const WELD := .08      # of a bag's height
const SEAL := .0004    # half of two films pressed together


# The town stops a hand at the front of the rack, so the first of each hangs just there.
static func peg(i: int, back := 0) -> Vector3:
	return Vector3(-1.53 + (i - (PEGS - 1) * .5) * .216, 1.882, -.218 - back * .043)


static func on_peg(i: int, lane: int) -> int:
	return [3, 2, 3, 1, 3, 2, 2, 3, 1, 3, 2, 3][i + lane * PEGS]


# Packets of one line are the same size, but no two pegs hang quite straight.
static func hung(i: int, lane: int, back: int) -> Transform3D:
	var k := i + lane * PEGS
	return Transform3D(Basis.from_euler(Vector3(-.03 - .02 * back, .09 * sin(k * 2.3 + back * 1.9), .055 * sin(k * 1.7 + back * 2.6))),
			LANE + NEXT * lane + peg(i, back))


# Each lies back against the one behind. The last of them reaches the board.
static func stood(i: int, lane: int, back: int) -> Transform3D:
	var k := i + lane * 4
	var roll: float = [.018, -.05, .062, -.034][back] + .022 * sin(k * 2.1)
	var foot := LANE + NEXT * lane + Vector3(-2.0288 + i * .3325 + [0, .007, -.009, .005][back],
			1.151 + absf(roll) * PAGE.x * .5 + back * .012, -.217 - back * .0125)
	return Transform3D(Basis(Vector3.RIGHT, -.3 - .012 * back) * Basis(Vector3.BACK, roll), foot)


# What stays behind when the front ones are gone.
static func fill(target: Batch, lane: int) -> void:
	var was := target.frame
	target.frame = was * Transform3D(Basis.IDENTITY, -LANE - NEXT * lane)
	for i in PEGS:
		var b := new()
		var at := LANE + NEXT * lane + peg(i)
		b.pipe(bend([Vector3(0, .004, -.212), Vector3(0, .004, .019), Vector3(0, .017, .027)], .008), .0036, .0036, Color("b8c6d8"), 6)
		b.box(Vector3(0, .004, -.208), Vector3(.03, .038, .006), INK)
		b.stamp(target, Transform3D(Basis.IDENTITY, at))
		var bag := new()
		bag.packet_of((i + lane * 2) % PEGS)
		for back in range(1, on_peg(i, lane)):
			bag.stamp(target, hung(i, lane, back))
	for i in 4:
		var near := new()
		near.magazine(i + lane * 4)
		near.stamp(target, stood(i, lane, 1))
		# Only the top edges of the others are ever seen.
		var far := new()
		far.magazine(i + lane * 4, true)
		for back in [2, 3]:
			far.stamp(target, stood(i, lane, back))
	target.frame = was


# A film bag, blown up with air and welded flat at both ends.
func packet_of(line: int) -> void:
	var tint: Color = BAGS[line]
	var size := Vector3([.15, .158, .144][line % 3], [.196, .176, .186][line % 3], [.05, .044, .054][line % 3])
	var light := tint.get_luminance() > .42
	var dark := tint.darkened(.3)
	var low := -.036 - size.y
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	# The top weld runs on up behind the strip, so there is no way in between them.
	for step: Array in [[-WELD, dark], [0., dark], [0., tint], [.022, tint], [.07, tint], [.17, tint], [.27, tint],
			[.27, CREAM], [.4, CREAM], [.53, CREAM], [.53, tint], [.66, tint], [.78, tint], [.88, tint], [.94, tint], [.98, tint], [1., tint], [1., dark], [1.05, dark]]:
		var v: float = step[0]
		var ring := PackedVector3Array()
		for i in 20:
			var u := -1. + i * .2 if i < 10 else 3. - i * .2
			var z := _puff(u, v, size, line) * (1 if i < 10 else -1)
			ring.push_back(Vector3(u * size.x * .5 * _waist(v), low + v * size.y, z))
		rings.push_back(ring)
		tints.push_back(step[1])
	skin(rings, tints)
	# The knife leaves teeth, and the hot jaws leave ribs.
	for i in 13:
		var x := (i - 6) * size.x / 13
		for s: int in [-1, 1]:
			var half := Vector3(size.x / 26 * s, 0, 0)
			var foot := Vector3(x, low - WELD * size.y, SEAL * s)
			face(foot + half, foot - half, foot + Vector3.DOWN * .006, dark)
		if i % 2:
			panel(x, low - WELD * size.y * .5, SEAL + .001, size.x / 30, WELD * size.y * .72, tint.lightened(.12))
	_header(size.x, dark)
	var first := _points.size()
	lettering(FILLINGS[line], Vector3(0, low + size.y * .4, 0), size.x * .74, size.y * .15, INK if line == 5 else BRICK if light else dark)
	for i in range(first, _points.size()):
		var p := _points[i]
		_points[i].z = _front(p.x / size.x * 2, (p.y - low) / size.y, size, line) + .0022
	# A few of what is inside, printed large, and the shine along one shoulder.
	for i in 3:
		var p := Vector2([-.3, .33, .02][i], [.72, .74, .81][i])
		_blob(p, Vector2(.021, .021 if line % 2 == 0 else .015), SWEETS[line], size, low, line)
		_blob(p + Vector2(-.07, .03), Vector2(.006, .005), SWEETS[line].lightened(.55), size, low, line, .0036)
	_blob(Vector2(-.7, .62), Vector2(.0035, .034), tint.lightened(.45), size, low, line)
	_blob(Vector2(.42, .13), Vector2(.026, .0035), tint.lightened(.25), size, low, line)


func _waist(v: float) -> float:
	return 1. - .07 * sin(PI * clampf(v, 0, 1))


# Half the thickness of the bag. Gathers run in from both welds.
func _puff(u: float, v: float, size: Vector3, seed_: int) -> float:
	var full := pow(maxf(sin(PI * clampf(v, 0, 1)), 0), .62)
	var gather := 1. + .34 * (1. - full) * cos(u * 12.5 + seed_ * 1.3)
	return SEAL + size.z * .5 * full * gather * (1. - pow(minf(absf(u), 1), 2.6))


# The same between the folds of the mesh, so that print lies on it and not in it.
func _front(u: float, v: float, size: Vector3, seed_: int) -> float:
	var fold := floorf(u * 5) / 5
	return lerpf(_puff(fold, v, size, seed_), _puff(fold + .2, v, size, seed_), (u - fold) * 5)


func _blob(at: Vector2, r: Vector2, tint: Color, size: Vector3, low: float, seed_: int, lift := .0024) -> void:
	var middle := Vector3(at.x * size.x * .5, low + at.y * size.y, 0)
	var spots := []
	for i in 13:
		var out := Vector2.from_angle(TAU * i / 12) * r if i < 12 else Vector2.ZERO
		var p := middle + Vector3(out.x, out.y, 0)
		p.z = _front(p.x / size.x * 2, (p.y - low) / size.y, size, seed_) + lift
		spots.push_back(p)
	for i in 12:
		face(spots[12], spots[i], spots[(i + 1) % 12], tint)


# The strip above the bag, punched for the peg.
func _header(width: float, tint: Color) -> void:
	var hole := plate(Vector2(.028, .015), .0074)
	var rim := plate(Vector2(width, .048), .007)
	var drop := Vector2(0, -.0125)
	for s: int in [1, -1]:
		for i in 16:
			var k := (i + s + 16) % 16
			var at := func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, .0009 * s)
			face(at.call(hole[i]), at.call(rim[i] + drop), at.call(rim[k] + drop), tint if s > 0 else tint.darkened(.15), at.call(hole[k]))


func magazine(which: int, plain := false) -> void:
	var tint: Color = COVERS[which]
	var limp := .8 + .35 * sin(which * 2.4)
	var half := PAGE.x * .5
	var tall := PAGE.y
	var whole := PackedVector2Array([Vector2(-half, 0), Vector2(half, 0), Vector2(half, tall), Vector2(-half, tall)])
	_ink(whole, PAPER, 0, limp)
	_ink(whole, tint.darkened(.2), -THICK, limp, true)
	_edges(tint, limp)
	var a := Vector2(half - CORNER, tall)
	var b := Vector2(half, tall - CORNER)
	_ink(PackedVector2Array([whole[0], whole[1], b, a, whole[3]]), tint, .0012, limp)
	_curl(a, b, tint, limp)
	if plain:
		return
	_ink(PackedVector2Array([a, b, b + Vector2(0, .0156), a + Vector2(.0156, 0)]), PAPER.darkened(.3), .0006, limp)
	var first := _points.size()
	lettering(TITLES[which], Vector3(-.018, tall - .043, 0), .205, .058, BRICK if which % 2 else INK)
	var words := _points.slice(first)
	_points.resize(first)
	_normals.resize(first)
	_colors.resize(first)
	_indices.resize(_indices.size() - words.size())
	var letters := BRICK if which % 2 else INK
	for i in range(0, words.size(), 3):
		_ink(PackedVector2Array([Vector2(words[i].x, words[i].y), Vector2(words[i + 1].x, words[i + 1].y),
				Vector2(words[i + 2].x, words[i + 2].y)]), letters, .002, limp)
	_ink(_block(-.004, tall - .088, .222, .008), INK, .002, limp)
	_art(which, limp)
	for i in 3:
		_ink(_block(-.016 - .012 * i, .062 - i * .017, .19 - .024 * i, .006), Color("73403d"), .002, limp)


func _block(x: float, y: float, w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x - w / 2, y - h / 2), Vector2(x + w / 2, y - h / 2),
			Vector2(x + w / 2, y + h / 2), Vector2(x - w / 2, y + h / 2)])


func _disc(x: float, y: float, r: float, squash := 1.0, from := 0.0, to := TAU) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in 21:
		var p := Vector2.from_angle(lerpf(from, to, i / 20.)) * Vector2(r, r * squash) + Vector2(x, y)
		if i < 20 or to - from < TAU:
			line.push_back(p)
	return line


func _bar(a: Vector2, b: Vector2, w: float) -> PackedVector2Array:
	var side := (b - a).normalized().orthogonal() * w * .5
	return PackedVector2Array([a + side, b + side, b - side, a - side])


# One plain picture for each title, in flat shapes laid over one another.
func _art(which: int, limp: float) -> void:
	var y := .192
	var sky: Color = [BLUE, NIGHT, Color("9bd7e8"), TEAL, Color("8aba50"), Color("f3a45f"), NIGHT, Color("ffd98a")][which]
	var parts := [[_block(0, y, .236, .196), INK], [_block(0, y, .23, .19), sky]]
	match which:
		0:   # a pear, cut
			parts += [[_disc(0, y - .025, .058), Color("a9bb48")], [_disc(0, y + .03, .034, 1.1), Color("a9bb48")],
					[_disc(0, y - .025, .046), CREAM], [_disc(0, y + .028, .022, 1.2), CREAM], [_disc(0, y - .03, .009, 1.5), INK],
					[_bar(Vector2(0, y + .062), Vector2(.012, y + .086), .006), INK], [_disc(.034, y + .074, .02, .45), Color("5f9a35")]]
		1:   # two dice
			for die: Array in [[-.045, -.026, .3, BRICK, 5], [.048, .022, -.22, CREAM, 3]]:
				var hub := Vector2(die[0], y + die[1])
				var turned := Transform2D(die[2], hub)
				parts.append([turned * _block(0, 0, .082, .082), die[3]])
				for p in range(5):
					if die[4] == 5 or p in [0, 1, 4]:
						var spot: Vector2 = turned * ([Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2.ZERO][p] * .023)
						parts.append([_disc(spot.x, spot.y, .008), CREAM if die[4] == 5 else INK])
		2:   # ploughed rows under a low sun
			parts += [[_disc(.05, y + .034, .03), GOLD], [_block(0, y - .056, .23, .078), Color("5f9a35")]]
			for i in 5:
				parts.append([PackedVector2Array([Vector2((i - 2) * .05 - .014, y - .095), Vector2((i - 2) * .05 + .011, y - .095),
						Vector2((i - 2) * .014 + .003, y - .018), Vector2((i - 2) * .014 - .003, y - .018)]), GOLD if i % 2 else Color("8aba50")])
		3:   # flowers in a mug
			for i in 3:
				var top := Vector2((i - 1) * .05, y + .05 - .016 * absi(i - 1))
				parts.append([_bar(Vector2((i - 1) * .015, y - .02), top, .005), Color("8aba50")])
				for k in 5:
					var petal := top + Vector2.from_angle(TAU * k / 5 + i) * .015
					parts.append([_disc(petal.x, petal.y, .0105), [CREAM, Color("ffa8a0"), GOLD][i]])
				parts.append([_disc(top.x, top.y, .009), BRICK])
			parts += [[_disc(.036, y - .05, .022), CREAM], [_disc(.036, y - .05, .013), sky], [_block(-.002, y - .05, .072, .068), CREAM],
					[_block(-.002, y - .046, .072, .012), BLUE]]
		4:   # a ball dropping into the net
			for i in 5:
				parts.append([_bar(Vector2((i - 2) * .048, y + .095), Vector2((i - 2) * .036, y - .095), .0035), CREAM])
				parts.append([_block(0, y + (i - 2) * .036, .228, .0035), CREAM])
			parts += [[_disc(.018, y + .006, .046), INK], [_disc(.018, y + .006, .043), Color("ff8a3a")],
					[_bar(Vector2(-.023, y + .016), Vector2(.058, y - .008), .004), INK], [_bar(Vector2(.028, y + .047), Vector2(.008, y - .035), .004), INK]]
		5:   # one tree on a hill
			parts += [[_disc(0, y - .095, .105, .5, 0, PI), Color("5f9a35")], [_bar(Vector2(0, y - .06), Vector2(0, y + .01), .013), Color("73403d")],
					[_disc(-.027, y + .017, .031), TEAL], [_disc(.029, y + .015, .029), TEAL], [_disc(0, y + .042, .037), Color("3f8d70")]]
		6:   # a flask on the boil
			parts += [[PackedVector2Array([Vector2(-.062, y - .07), Vector2(.062, y - .07), Vector2(.014, y + .025), Vector2(-.014, y + .025)]), CREAM],
					[_block(0, y + .036, .028, .03), CREAM], [_block(0, y + .053, .04, .007), CREAM],
					[PackedVector2Array([Vector2(-.052, y - .064), Vector2(.052, y - .064), Vector2(.029, y - .017), Vector2(-.029, y - .017)]), Color("8aba50")]]
			for bubble: Array in [[-.016, -.042, .008], [.014, -.032, .006], [.012, .068, .006], [-.008, .079, .008]]:
				parts.append([_disc(bubble[0], y + bubble[1], bubble[2]), GOLD])
		7:   # leaning on nothing
			parts.append([_block(0, y - .078, .23, .034), Color("d18a3c")])
			for x: float in [-.055, .055]:
				parts += [[_disc(x, y - .03, .039), INK], [_disc(x, y - .03, .033), sky], [_disc(x, y - .03, .006), INK]]
			var seat := Vector2(-.022, y + .026)
			var crank := Vector2(-.006, y - .034)
			var head := Vector2(.04, y + .03)
			for bar: Array in [[Vector2(-.055, y - .03), seat], [Vector2(-.055, y - .03), crank], [seat, crank], [seat, head], [crank, head],
					[Vector2(.055, y - .03), Vector2(.034, y + .048)]]:
				parts.append([_bar(bar[0], bar[1], .007), BRICK])
			parts += [[_block(-.026, y + .034, .032, .009), INK], [_block(.042, y + .05, .03, .007), INK]]
	for i in parts.size():
		# Later shapes lie on top, by the least that still sorts at the end of the lane.
		_ink(parts[i][0], parts[i][1], .002 + i * .00014, limp)


# How a paper-bound magazine sags once it only leans on its top edge: hollow in the
# middle, nodding at the head and further over at its loose side.
func _bow(p: Vector2, limp: float) -> float:
	var v := p.y / PAGE.y
	return limp * (-.02 * sin(PI * v) + .014 * v * v * v + .05 * p.x * v * v)


# Paper and print share one set of flat facets. They bend at the same places, so a
# picture can lie a fraction of a millimetre above its page and never cross it.
func _sag(p: Vector2, z: float, limp: float) -> Vector3:
	var at := p / CELL
	var low := at.floor()
	var on := at - low
	var a := _bow((low + Vector2.RIGHT) * CELL, limp)
	var b := _bow((low + Vector2.DOWN) * CELL, limp)
	var c := _bow((low + (Vector2.ZERO if on.x + on.y < 1 else Vector2.ONE)) * CELL, limp)
	if on.x + on.y >= 1:
		on = Vector2(1 - on.y, 1 - on.x)
	return Vector3(p.x, p.y, z + c + (a - c) * on.x + (b - c) * on.y)


func _ink(shape: PackedVector2Array, tint: Color, z: float, limp: float, behind := false) -> void:
	var bounds := Rect2(shape[0], Vector2.ZERO)
	for p in shape:
		bounds = bounds.expand(p)
	for i in range(floori(bounds.position.x / CELL.x), ceili(bounds.end.x / CELL.x)):
		for j in range(floori(bounds.position.y / CELL.y), ceili(bounds.end.y / CELL.y)):
			for far: Vector2 in [Vector2.ZERO, Vector2.ONE]:
				var facet := PackedVector2Array([Vector2(i, j) + Vector2.RIGHT, Vector2(i, j) + Vector2.DOWN, Vector2(i, j) + far])
				for k in 3:
					facet[k] *= CELL
				for piece in Geometry2D.intersect_polygons(shape, facet):
					if Geometry2D.is_polygon_clockwise(piece) != behind:
						piece.reverse()
					for k in range(1, piece.size() - 1):
						_sheet(piece[0], piece[k], piece[k + 1], tint, z, limp, -1. if behind else 1.)


func _sheet(a: Vector2, b: Vector2, c: Vector2, tint: Color, z: float, limp: float, side: float) -> void:
	face(_sag(a, z, limp), _sag(b, z, limp), _sag(c, z, limp), tint)
	var n := _normals.size() - 3
	for p: Vector2 in [a, b, c]:
		var bow := _bow(p, limp)
		_normals[n] = side * Vector3(bow - _bow(p + Vector2(.001, 0), limp), bow - _bow(p + Vector2(0, .001), limp), .001).normalized()
		n += 1


# The folded spine on the left, cut pages on the other sides.
func _edges(tint: Color, limp: float) -> void:
	var x := PAGE.x * .5
	for j in 8:
		var low := PAGE.y * j / 8
		var high := PAGE.y * (j + 1) / 8
		for z: Array in [[-THICK, -THICK * .5, PAPER.darkened(.28)], [-THICK * .5, 0., PAPER.darkened(.12)]]:
			face(_sag(Vector2(x, low), z[1], limp), _sag(Vector2(x, low), z[0], limp), _sag(Vector2(x, high), z[0], limp), z[2], _sag(Vector2(x, high), z[1], limp))
		face(_sag(Vector2(-x, low), -THICK, limp), _sag(Vector2(-x, low), .0012, limp), _sag(Vector2(-x, high), .0012, limp), tint.darkened(.12),
				_sag(Vector2(-x, high), -THICK, limp))
	for i in 4:
		var a := Vector2(-x + CELL.x * i, PAGE.y)
		var b := a + Vector2(CELL.x, 0)
		face(_sag(a, 0, limp), _sag(b, 0, limp), _sag(b, -THICK, limp), PAPER.darkened(.06), _sag(a, -THICK, limp))


# The cover's loose corner, rolled forward by the last person to read it.
func _curl(a: Vector2, b: Vector2, tint: Color, limp: float) -> void:
	var reach := CORNER / sqrt(2)
	var tip := a.lerp(b, .5) + Vector2.ONE.normalized() * reach
	var rolled := func(from: Vector2, d: float) -> Vector3:
		var flat := from.lerp(tip, d / reach) - Vector2.ONE.normalized() * d
		return _sag(flat + Vector2.ONE.normalized() * ROLL * sin(d / ROLL), .0012, limp) + Vector3.BACK * ROLL * (1. - cos(d / ROLL))
	for k in 7:
		var d := reach * k / 7
		var e := reach * (k + 1) / 7
		var p: Vector3 = rolled.call(a, d)
		var q: Vector3 = rolled.call(b, d)
		var r: Vector3 = rolled.call(b, e)
		var s: Vector3 = rolled.call(a, e)
		var end := Vector3.INF if k == 6 else s
		face(p, q, r, tint, end)
		if k == 6:
			face(q, p, r, PAPER.darkened(.05))
		else:
			face(q, p, s, PAPER.darkened(.16 - .016 * k), r)
