## What people have built out there: farms, a hamlet with a church, lanes, a power line and the dam that
## holds the reservoir. All of it is seen from a hundred metres or more, so every part is a few flat shapes
## in the batch of its own stretch of country, and nothing casts a shadow.
extends RefCounted

const Solids := preload("res://town/exteriors/solids.gd")
const Shape := preload("res://town/valley/shape.gd")

const LANE := Color("#7a7a93")
const VERGE := Color("#c4b795")
const TRACK := Color("#b79a72")
const BARN := Color("#b04a38")
const TIN := Color("#a7adba")
const CREAM := Color("#f4e8d0")
const SLATE := Color("#5e5f7d")
const TILE := Color("#a4553f")
const DARK := Color("#3b3648")
const CONCRETE := Color("#c3bdb8")
const STEEL := Color("#8d93a6")
const GLOW := Color("#ffd58a")

# Lanes: half the width, whether it is made up, and the points it goes through.
const LANES := [
	[2.7, true, [[376, 173], [398, 173], [432, 167], [474, 176], [516, 194], [546, 182], [562, 160], [570, 146]]],
	[2.2, true, [[432, 167], [438, 100], [430, 20], [434, -60], [470, -150], [540, -235], [640, -300]]],
	[2.2, true, [[474, 176], [466, 250], [452, 330], [414, 420], [330, 462], [210, 470], [70, 474], [-80, 468], [-200, 488], [-232, 500]]],
	[1.5, false, [[-166, -164.5], [-170, -190], [-152, -232], [-168, -290], [-140, -350], [-160, -430]]],
	[1.5, false, [[-22, -164.5], [-18, -196], [8, -238], [-10, -290], [30, -350]]],
	[1.5, false, [[136, -164.5], [127, -190], [75, -210], [61, -255], [58, -319], [90, -385]]],
]
# Farms: x, z, turn, and how much is there.
const FARMS := [[466, 104, 0.4, 3], [496, 262, 1.9, 2], [474, -36, -0.5, 2], [476, -196, 0.9, 1], [160, 512, 0.2, 3], [-26, 506, 2.9, 2],
	[388, 500, 0.8, 2], [-254, 514, 0.3, 2], [-122, -276, 0.3, 2], [114, -397, -0.4, 3], [40, -316, 1.2, 1], [-352, -196, 0.5, 2]]
const HAMLET := Vector2(584, 128)
const PYLONS := [[545, -330], [520, -230], [508, -130], [512, -20], [520, 70], [548, 150], [540, 250], [510, 340], [470, 430], [410, 530], [330, 600]]
const DAM := [[-424, 304], [-440, 264], [-447, 222], [-446, 180], [-436, 138]]

var _valley: Node3D
var _shape: Shape
var _g := 0.0
var _lit: Solids


func build(valley: Node3D, lit: Solids) -> void:
	_valley = valley
	_shape = valley.shape
	_g = valley._g
	_lit = lit
	for lane: Array in LANES:
		_lane(lane[0], lane[1], lane[2])
	for farm: Array in FARMS:
		_farm(Vector2(farm[0], farm[1]), farm[2], farm[3])
	_hamlet()
	_pylons()
	_dam()


# Where nothing else may grow: how near the point is to a lane or a yard, zero when it stands on one.
func gap(p: Vector2) -> float:
	if Shape.Site.YARD.grow(4).has_point(p) or Shape.Site.CAMPUS.grow(8).has_point(p):
		return -12.0
	var best := INF
	for lane: Array in LANES:
		for i in lane[2].size() - 1:
			var a := Vector2(lane[2][i][0], lane[2][i][1])
			var b := Vector2(lane[2][i + 1][0], lane[2][i + 1][1])
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) - lane[0] - 3.5)
	for farm: Array in FARMS:
		best = minf(best, p.distance_to(Vector2(farm[0], farm[1])) - 21.0)
	return minf(best, p.distance_to(HAMLET) - 46.0)


func _ground(p: Vector2) -> Vector3:
	return Vector3(p.x, _g + _shape.height(p), p.y)


# --- lanes -------------------------------------------------------------------------------------------

func _lane(half: float, made_up: bool, points: Array) -> void:
	var line := []
	for p: Array in points:
		line.append(Vector3(p[0], 0, p[1]))
	var path := Solids.flow(line, 9)
	var rows := []
	for i in path.size():
		var way := path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]
		var side := Vector3(-way.z, 0, way.x).normalized()
		var row := []
		# A verge, the road and a verge, a little proud of the meadow so the coarse ground cannot cut it.
		for o: float in [-half - 1.0, -half, half, half + 1.0]:
			var at := path[i] + side * o
			var lift := 0.22 if absf(o) <= half else -0.35
			row.append(_ground(Vector2(at.x, at.z)) + Vector3.UP * lift)
		row[1].y = maxf(row[1].y, row[2].y) if made_up else row[1].y
		row[2].y = row[1].y if made_up else row[2].y
		rows.append(row)
	for i in rows.size() - 1:
		var batch: Solids = _valley.patch(Vector2(path[i].x, path[i].z))
		for k in 3:
			var tint: Color = (LANE if made_up else TRACK) if k == 1 else (VERGE if made_up else TRACK.lightened(0.1))
			batch.face(rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], tint, rows[i + 1][k])


# --- buildings ---------------------------------------------------------------------------------------

# A box with a pitched roof along x. `gambrel` folds the roof as on a barn.
func _shed(batch: Solids, size: Vector3, pitch: float, wall: Color, roof: Color, gambrel := false) -> void:
	var x := size.x * 0.5
	var z := size.z * 0.5
	var y := size.y
	batch.box(Vector3(0, y * 0.5 - 1.5, 0), Vector3(size.x, y + 3.0, size.z), wall)
	var line := [Vector2(z + 0.35, y - 0.25), Vector2(z * 0.62, y + pitch * 0.68), Vector2(0, y + pitch), Vector2(-z * 0.62, y + pitch * 0.68), Vector2(-z - 0.35, y - 0.25)] \
			if gambrel else [Vector2(z + 0.4, y - 0.2), Vector2(0, y + pitch), Vector2(-z - 0.4, y - 0.2)]
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		batch.face(Vector3(-x - 0.35, a.y, a.x), Vector3(x + 0.35, a.y, a.x), Vector3(x + 0.35, b.y, b.x), roof.darkened(0.10 if i % 2 else 0.0),
				Vector3(-x - 0.35, b.y, b.x))
		for s: float in [-1.0, 1.0]:
			var low := Vector3(s * x, y - 0.3, 0)
			if s > 0.0:
				batch.face(low, Vector3(x, a.y, a.x), Vector3(x, b.y, b.x), wall)
				batch.face(low, Vector3(x, b.y, b.x), Vector3(x, a.y, a.x), wall)
			else:
				batch.face(low, Vector3(-x, b.y, b.x), Vector3(-x, a.y, a.x), wall)


func _pane(at: Vector3, wide: float, high: float) -> void:
	_lit.box(at, Vector3(wide, high, 0.12), GLOW)


func _farm(p: Vector2, turn: float, much: int) -> void:
	var batch: Solids = _valley.patch(p)
	var place := Transform3D(Basis(Vector3.UP, turn), _ground(p))
	batch.frame = place * Transform3D(Basis.IDENTITY, Vector3(0, 0, -7))
	_shed(batch, Vector3(15, 5.4, 9.5), 4.2, BARN, TIN, true)
	batch.box(Vector3(0, 1.8, 4.80), Vector3(3.9, 3.7, 0.1), CREAM)
	batch.box(Vector3(0, 1.75, 4.84), Vector3(3.4, 3.4, 0.1), BARN.darkened(0.25))
	for s: float in [-1.0, 1.0]:
		batch.box(Vector3(s * 5.2, 2.6, 4.80), Vector3(1.1, 1.1, 0.1), CREAM)
	# The house, with a porch and smoke-black chimney.
	batch.frame = place * Transform3D(Basis(Vector3.UP, 0.25), Vector3(-15, 0, 5))
	_lit.frame = batch.frame
	_shed(batch, Vector3(9, 5.2, 7), 3.0, CREAM, TILE if much % 2 else SLATE)
	batch.box(Vector3(2.4, 7.2, 0), Vector3(0.9, 3.4, 0.9), TILE.darkened(0.2))
	batch.box(Vector3(0, 2.6, 4.5), Vector3(8.6, 0.22, 2.4), TILE.darkened(0.1))
	for s: float in [-1.0, -0.33, 0.33, 1.0]:
		batch.box(Vector3(s * 4.0, -0.3, 5.5), Vector3(0.2, 5.8, 0.2), CREAM.lightened(0.3))
	for s: float in [-1.0, 1.0]:
		_pane(Vector3(s * 2.5, 1.5, 3.5), 1.1, 1.4)
		_pane(Vector3(s * 2.5, 4.1, 3.5), 1.0, 1.2)
	batch.box(Vector3(0, 1.05, 3.52), Vector3(1.1, 2.2, 0.1), TILE)
	if much > 1:
		batch.frame = place * Transform3D(Basis.IDENTITY, Vector3(11, 0, -8))
		batch.turn(Vector3(0, -1.5, 0), Vector3.UP, [CONCRETE, Vector2(2.3, 0), Vector2(2.3, 11.5), TIN, Vector2(2.4, 11.5), Vector2(2.0, 12.8), Vector2(1.1, 13.8), Vector2(0, 14.1)], 14)
	if much > 2:
		batch.frame = place * Transform3D(Basis.IDENTITY, Vector3(16.5, 0, -7))
		batch.turn(Vector3(0, -1.5, 0), Vector3.UP, [CONCRETE.darkened(0.06), Vector2(2.0, 0), Vector2(2.0, 9.0), TIN, Vector2(2.1, 9.0), Vector2(1.7, 10.2), Vector2(0, 11.2)], 14)
		# A wind pump.
		batch.frame = place * Transform3D(Basis.IDENTITY, Vector3(7, 0, 12))
		for s: float in [-1.0, 1.0]:
			for t: float in [-1.0, 1.0]:
				batch.strut(Vector3(s * 1.3, -1.5, t * 1.3), Vector3(s * 0.15, 11, t * 0.15), 0.07, STEEL, 4)
		for k in 3:
			var w := 1.3 - 0.3 * (k + 0.5)
			batch.box(Vector3(0, 2.4 + k * 2.6, 0), Vector3(w * 2, 0.10, w * 2), STEEL)
		for k in 12:
			var a := TAU * k / 12.0
			batch.face(Vector3(0, 11.3, 0.5), Vector3(cos(a) * 1.9, 11.3 + sin(a) * 1.9, 0.5), Vector3(cos(a + 0.36) * 1.9, 11.3 + sin(a + 0.36) * 1.9, 0.65), CREAM)
			batch.face(Vector3(0, 11.3, 0.5), Vector3(cos(a + 0.36) * 1.9, 11.3 + sin(a + 0.36) * 1.9, 0.65), Vector3(cos(a) * 1.9, 11.3 + sin(a) * 1.9, 0.5), CREAM.darkened(0.1))
	batch.frame = Transform3D.IDENTITY
	_lit.frame = Transform3D.IDENTITY


# A white church on the rise above the lane, and a few roofs round it.
func _hamlet() -> void:
	var batch: Solids = _valley.patch(HAMLET)
	var homes := [[-34, 14, 0.3], [-20, 24, 0.1], [22, 26, -0.4], [36, 8, -0.9], [-40, -6, 1.2], [-14, -24, 2.9], [26, -20, 2.2], [6, 34, 0.0]]
	for i in homes.size():
		var home: Array = homes[i]
		var p := HAMLET + Vector2(home[0], home[1])
		batch.frame = Transform3D(Basis(Vector3.UP, home[2] - PI / 2), _ground(p))
		_lit.frame = batch.frame
		_shed(batch, Vector3(8 + i % 3, 4.4 + 0.5 * (i % 2), 6.5), 2.8, [CREAM, Color("#d9a08c"), Color("#e6cf8e"), Color("#a9c0c4")][i % 4], [TILE, SLATE, TILE.darkened(0.2)][i % 3])
		batch.box(Vector3(2, 6.8, 0), Vector3(0.8, 2.6, 0.8), TILE.darkened(0.25))
		for s: float in [-1.0, 1.0]:
			_pane(Vector3(s * 2.2, 1.8, 3.25), 1.3, 1.4)
	batch.frame = Transform3D(Basis(Vector3.UP, -PI / 2 - 0.2), _ground(HAMLET))
	_lit.frame = batch.frame
	_shed(batch, Vector3(9, 6.5, 9), 0.0, CREAM, SLATE)
	batch.frame = batch.frame * Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0, -5))
	_shed(batch, Vector3(18, 6.5, 9), 5.0, CREAM, SLATE)
	batch.frame = _lit.frame
	batch.box(Vector3(0, 6.5, 5.5), Vector3(4.2, 16, 4.2), CREAM.lightened(0.2))
	batch.box(Vector3(0, 14.6, 5.5), Vector3(4.8, 0.4, 4.8), SLATE)
	batch.turn(Vector3(0, 14.7, 5.5), Vector3.UP, [SLATE, Vector2(2.7, 0), Vector2(1.0, 4.5), Vector2(0.1, 10.5), Vector2(0, 10.6)], 8)
	_pane(Vector3(0, 9.5, 7.62), 1.3, 2.6)
	batch.box(Vector3(0, 1.4, 7.64), Vector3(1.7, 3.0, 0.1), TILE)
	batch.frame = Transform3D.IDENTITY
	_lit.frame = Transform3D.IDENTITY


# --- power line --------------------------------------------------------------------------------------

func _pylons() -> void:
	const TALL := 27.0
	const ARMS := [[17.5, 4.6], [21.0, 5.6], [24.5, 3.8]]
	var feet: Array[Vector3] = []
	var sides: Array[Vector3] = []
	for i in PYLONS.size():
		var p := Vector2(PYLONS[i][0], PYLONS[i][1])
		var before := Vector2(PYLONS[maxi(i - 1, 0)][0], PYLONS[maxi(i - 1, 0)][1])
		var after := Vector2(PYLONS[mini(i + 1, PYLONS.size() - 1)][0], PYLONS[mini(i + 1, PYLONS.size() - 1)][1])
		var way := (after - before).normalized()
		feet.append(_ground(p))
		sides.append(Vector3(-way.y, 0, way.x))
		var batch: Solids = _valley.patch(p)
		batch.frame = Transform3D(Basis(sides[i], Vector3.UP, sides[i].cross(Vector3.UP)), feet[i])
		var width := func(y: float) -> float: return lerpf(2.6, 0.62, minf(y / 16.0, 1.0)) if y < 16.0 else lerpf(0.62, 0.25, (y - 16.0) / (TALL - 16.0))
		var last := 0.0
		for y: float in [0.0, 5.5, 10.5, 14.0, 17.5, 21.0, 24.5, TALL]:
			if y == 0.0:
				continue
			var a: float = width.call(last)
			var b: float = width.call(y)
			for s: float in [-1.0, 1.0]:
				for t: float in [-1.0, 1.0]:
					var foot := Vector3(s * a, last, t * a)
					if last == 0.0:       # on a hillside every leg goes down as far as it must
						var at := batch.frame * foot
						foot.y = minf(0.0, _ground(Vector2(at.x, at.z)).y - at.y) - 0.8
					batch.strut(foot, Vector3(s * b, y, t * b), 0.10, STEEL, 4)
				batch.strut(Vector3(-a, last, s * a), Vector3(b, y, s * b), 0.055, STEEL.darkened(0.08), 3)
				batch.strut(Vector3(a, last, s * a), Vector3(-b, y, s * b), 0.055, STEEL.darkened(0.08), 3)
			last = y
		for arm: Array in ARMS:
			var w: float = width.call(arm[0])
			for s: float in [-1.0, 1.0]:
				batch.strut(Vector3(s * w, arm[0], 0), Vector3(s * arm[1], arm[0] + 0.2, 0), 0.09, STEEL, 4)
				batch.strut(Vector3(s * w, arm[0] + 1.6, 0), Vector3(s * arm[1], arm[0] + 0.2, 0), 0.07, STEEL, 4)
				batch.strut(Vector3(s * arm[1], arm[0] + 0.2, 0), Vector3(s * arm[1], arm[0] - 1.3, 0), 0.13, DARK, 5)
		batch.frame = Transform3D.IDENTITY
	# Wires hang between them. Each is a thin upright ribbon, seen from the side and never from above.
	for i in feet.size() - 1:
		var batch: Solids = _valley.patch(Vector2(feet[i].x + feet[i + 1].x, feet[i].z + feet[i + 1].z) * 0.5)
		for arm: Array in ARMS:
			for s: float in [-1.0, 1.0]:
				var a: Vector3 = feet[i] + sides[i] * s * arm[1] + Vector3.UP * (arm[0] - 1.3)
				var b: Vector3 = feet[i + 1] + sides[i + 1] * s * arm[1] + Vector3.UP * (arm[0] - 1.3)
				var from: Vector3 = a
				for k in range(1, 11):
					var t := k / 10.0
					var to: Vector3 = a.lerp(b, t) - Vector3.UP * 5.0 * 4.0 * t * (1.0 - t)
					var thick := Vector3.UP * 0.055
					batch.face(from - thick, to - thick, to + thick, DARK, from + thick)
					batch.face(from + thick, to + thick, to - thick, DARK, from - thick)
					from = to


# --- the dam -----------------------------------------------------------------------------------------

func _dam() -> void:
	var line := []
	for p: Array in DAM:
		line.append(Vector3(p[0], _g + Shape.WATER, p[1]))
	var path := Solids.flow(line, 5)
	const TOP := 4.2
	var batch: Solids = _valley.patch(Vector2(DAM[2][0], DAM[2][1]))
	var marks := []
	for i in path.size():
		var way := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var side := Vector3(-way.z, 0, way.x)      # towards the water
		if side.x < 0.0:
			side = -side
		marks.append([path[i], side])
	for i in marks.size() - 1:
		var a: Vector3 = marks[i][0]
		var b: Vector3 = marks[i + 1][0]
		var out: Vector3 = (marks[i][1] + marks[i + 1][1]) * 0.5
		var tint := CONCRETE.darkened(0.04 * (i % 2))
		# The face to the water, the walk along the top and the parapet.
		for strip: Array in [[2.2, -3.0, 1.6, 0.9, tint.darkened(0.22)], [1.6, 0.9, 1.4, TOP - 0.5, tint], [1.9, TOP - 0.5, 1.9, TOP, CONCRETE.lightened(0.15)],
				[1.9, TOP, -1.9, TOP, CONCRETE.darkened(0.1)]]:
			var p: Vector3 = a + out * strip[0] + Vector3.UP * strip[1]
			var q: Vector3 = b + out * strip[0] + Vector3.UP * strip[1]
			var r: Vector3 = b + out * strip[2] + Vector3.UP * strip[3]
			var s: Vector3 = a + out * strip[2] + Vector3.UP * strip[3]
			batch.face(p, s, r, strip[4], q)
			batch.face(p, q, r, strip[4], s)
		var basis := Basis(out, Vector3.UP, out.cross(Vector3.UP))
		if i % 2 == 1:
			batch.frame = Transform3D(basis, a)
			batch.box(Vector3(2.0, 0.6, 0), Vector3(1.5, TOP * 2 - 1.2, 1.2), CONCRETE.lightened(0.06))
			batch.box(Vector3(1.4, TOP + 0.55, 0), Vector3(0.5, 1.1, 0.5), CONCRETE)
			_lit.frame = batch.frame
			if i % 4 == 1:
				batch.strut(Vector3(1.4, TOP + 1.0, 0), Vector3(1.4, TOP + 4.0, 0), 0.07, DARK, 5)
				_lit.ball(Vector3(1.4, TOP + 4.2, 0), Vector3.ONE * 0.30, Color("#fff4d8"), 8, 5)
	# The gate house stands in the middle, on two broad piers.
	var middle: Array = marks[marks.size() / 2]
	batch.frame = Transform3D(Basis(middle[1], Vector3.UP, (middle[1] as Vector3).cross(Vector3.UP)), middle[0])
	_lit.frame = batch.frame
	batch.box(Vector3(1.0, 0.8, 0), Vector3(6.0, TOP * 2, 9.0), CONCRETE.lightened(0.05))
	batch.box(Vector3(1.0, TOP + 3.0, 0), Vector3(5.0, 5.4, 7.6), CREAM)
	batch.box(Vector3(1.0, TOP + 5.8, 0), Vector3(5.8, 0.4, 8.4), CONCRETE)
	batch.frame = batch.frame * Transform3D(Basis(Vector3.UP, PI / 2), Vector3(1.0, TOP + 5.9, 0))
	_shed(batch, Vector3(8.0, 0.1, 5.4), 2.4, CREAM, Color("#4d8f7d"))
	for k: float in [-2.3, 0.0, 2.3]:
		_lit.box(Vector3(3.5, TOP + 3.3, k), Vector3(0.12, 2.0, 1.1), GLOW)
	batch.frame = Transform3D.IDENTITY
	_lit.frame = Transform3D.IDENTITY
