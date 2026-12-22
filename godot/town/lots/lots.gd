extends Node3D
## Fixtures along the front walks. Local zero is the centre of the threshold.
const Batch = preload("res://town/exteriors/batch.gd")
const Grammar = preload("res://town/exteriors/grammar.gd")
const Notices := preload("res://town/lots/notices.gd")
const Layers = preload("res://lib/layers.gd")
const INK := Color("#33263b")
const BLUE := Color("#326d97")
const SKY := Color("#8ad9ed")
const RED := Color("#c63847")
const PINK := Color("#eb5095")
const GOLD := Color("#ffba3e")
const ORANGE := Color("#ed6b28")
const CREAM := Color("#ffefcf")
const WOOD := Color("#975039")
const TEAL := Color("#2a7964")
const STEEL := Color("#728297")
const ROAD := Color("#64637b")

var _mesh: Batch
var _fine: Batch
var _body: StaticBody3D
var _paint := StandardMaterial3D.new()
var boards: Dictionary[String, Node] = {}
var notice := ""


func setup(glass: Node, lots: Array) -> void:
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.roughness = 0.93
	for lot: Dictionary in lots:
		if lot.id not in ["kwik", "moes", "school", "row-03", "plant", "mansion", "flanders", "milhouse"]:
			continue
		_body = StaticBody3D.new()
		_body.position = lot.entry
		_body.name = str(lot.id) + " fixtures"
		_body.collision_layer = Layers.WORLD | Layers.HAND_WORLD
		_body.collision_mask = 0
		add_child(_body)
		_mesh = Batch.new()
		_fine = Batch.new()
		match lot.id:
			"kwik":
				_market()
				preload("res://town/opening/garden.gd").new().build(self, glass)
			"moes": _tavern()
			"school": _school()
			"row-03": _churchyard()
			"plant": _plant()
			"flanders", "milhouse": _garden(lot.id == "flanders")
		_mesh.bake(_body, "Entrance", _paint, 112)
		_fine.bake(_body, "Close detail", _paint, 62)
	announce("summer", "clear", "none")
	_mesh = null
	_fine = null


func _solid(at: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = Transform3D(basis, at)
	_body.add_child(collider)


func _box(at: Vector3, size: Vector3, color: Color) -> void:
	_mesh.box(at, size, color)
	_solid(at, size)


func _rod(a: Vector3, b: Vector3, radius: float, tint: Color, top := 1.0, sides := 10) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK).normalized()
	var p := x * radius
	for i in sides:
		var q := x.rotated(y, TAU * (i + 1) / sides) * radius
		_mesh.face(a + p, a + q, b + q * top, tint, b + p * top)
		_mesh.face(b, b + p * top, b + q * top, tint)
		_mesh.face(a, a + q, a + p, tint)
		p = q


# Rings around a rounded silhouette. The lower half is in deeper shade.
func _bud(at: Vector3, size: Vector3, color: Color, sides := 9) -> void:
	var palette := [color.darkened(0.31), color.darkened(0.15), color, color.lightened(0.14)]
	for i in sides:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / sides)
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / sides)
		for j in 4:
			var angle := (j - 2) * PI / 4
			var next := angle + PI / 4
			var p := at + Vector3.UP * size.y * sin(angle)
			var q := at + Vector3.UP * size.y * sin(next)
			if j == 0:
				_mesh.face(p, q + b * size * cos(next), q + a * size * cos(next), palette[j])
			elif j == 3:
				_mesh.face(p + a * size * cos(angle), p + b * size * cos(angle), q, palette[j])
			else:
				_mesh.face(p + a * size * cos(angle), p + b * size * cos(angle),
						q + b * size * cos(next), palette[j], q + a * size * cos(next))


func _parking(center: float, count: int, width: float, length: float, stripe: Color) -> void:
	var start := center - width * count / 2
	_mesh.box(Vector3(center, 0.004, length / 2), Vector3(count * width + 0.4, 0.008, length), ROAD)
	for i in count + 1:
		var x := start + i * width
		_mesh.box(Vector3(x, 0.016, length * 0.622), Vector3(0.09, 0.004, length * 0.73), stripe)
		if i == count:
			continue
		x += width / 2
		_box(Vector3(x, 0.075, 1.86), Vector3(1.68, 0.15, 0.22), STEEL)
		for side in [-1, 1]:
			_fine.box(Vector3(x + side * 0.63, 0.118, 1.86), Vector3(0.19, 0.083, 0.226), stripe)


func _market() -> void:
	for side in [-1, 1]:
		_parking(side * 3.95, 2, 2.06, 6.99, CREAM)
	# The glass is clear. Keep both wings solid for bodies, thrown cans and hands.
	for side in [-1, 1]:
		_solid(Vector3(side * 2.72, 1.15, 0.081), Vector3(3.28, 2.3, 0.06))
	# Glass fronts are sealed. The open shelf with the loose cans stays accessible.
	_solid(Vector3(-6.1, 1.17, -6.95), Vector3(.042, 1.89, 3.7))
	_solid(Vector3(-.075, 1.245, -8.569), Vector3(5.839, 2.068, .032))
	_solid(Vector3(6.104, 1.24, -7.015), Vector3(.05, 2.08, 3.93))
	_solid(Vector3(3.85, 1.045, -.6), Vector3(1.1, .73, .7))
	_solid(Vector3(2.9, 1.26, -.47), Vector3(.6, .68, .42))
	# Two newspaper boxes on the left of the front doors.
	for i in 2:
		var x := -5.34 + i * 0.73
		var paint := BLUE if i == 0 else RED
		_box(Vector3(x, 0.24, 0.627), Vector3(0.48, 0.48, 0.467), paint.darkened(.13))
		_box(Vector3(x, 0.79, 0.625), Vector3(0.661, 0.62, 0.567), paint)
		_mesh.box(Vector3(x, 1.13, 0.625), Vector3(.685, .063, .59), paint.lightened(.16))
		_mesh.panel(x, .773, .916, .562, .414, INK)
		_mesh.panel(x, .767, .922, .492, .354, CREAM)
		_fine.lettering("SHOPPER" if i else "SPRINGFIELD", Vector3(x, .884, .927), .438, .074, INK)
		_fine.panel(x - .09, .727, .927, .218, .16, STEEL)
		for j in 4:
			_fine.panel(x + .128, .794 - .042*j, .927, .165, .018, ROAD)
		_mesh.box(Vector3(x, .512, .948), Vector3(.422, .049, .08), INK)
		_mesh.panel(x + .2, 1.035, .918, .165, .082, STEEL)
		_mesh.panel(x + .2, 1.035, .924, .097, .024, INK)
	# Black bicycle stand, raked towards the glass, outside the sliding track.
	for z: float in [.578, 1.205]:
		_rod(Vector3(1.41, .055, z), Vector3(3.37, .055, z), .035, INK)
	for i in 7:
		var x := 1.46 + .31 * i
		var apex := Vector3(x, .622, .629)
		_rod(Vector3(x, .055, 1.205), apex, .023, INK)
		_rod(apex, Vector3(x, .055, .578), .023, INK)
	_rod(Vector3(1.43, .622, .629), Vector3(3.35, .622, .629), .03, INK)
	_solid(Vector3(2.39, .315, .887), Vector3(1.95, .63, .67))


func _board(x: float, z: float, slush: bool) -> void:
	var frame := BLUE if slush else WOOD
	_box(Vector3(x, 0.72, z), Vector3(1.05, 1.12, 0.11), frame)
	_mesh.panel(x, 0.72, z + 0.061, 0.94, 1, PINK if slush else Color("#23433d"))
	for side in [-1, 1]:
		var foot := Vector3(x + side * 0.44, 0, z - 0.47)
		_rod(foot, Vector3(foot.x, 1.17, z), 0.047, frame)
		_mesh.box(Vector3(foot.x, 0.35, z), Vector3(0.094, 0.7, 0.105), frame)
		_solid(Vector3(foot.x, 0.35, z - 0.2), Vector3(0.094, 0.7, 0.51))
	_fine.lettering("SLUSH" if slush else "TONIGHT", Vector3(x, 1.05, z + 0.071), 0.81, 0.24, CREAM)
	if slush:
		var p := Vector3(x, 0.47, z + 0.075)
		_rod(p, p + Vector3.UP * 0.29, 0.12, SKY, 1.34)
		_bud(p + Vector3.UP * 0.29, Vector3(0.16, 0.09, 0.16), RED)
		_rod(p + Vector3.UP * 0.33, p + Vector3(0.092, 0.46, 0), 0.019, CREAM)
		_fine.lettering("BRAIN PAIN   99c", Vector3(x, 0.342, z + 0.071), 0.86, 0.16, CREAM)
	else:
		_fine.lettering("FREE ADVICE", Vector3(x, 0.72, z + 0.071), 0.84, 0.19, GOLD)
		_fine.lettering("NO REFUNDS", Vector3(x, 0.402, z + 0.071), 0.81, 0.13, CREAM)



func _tavern() -> void:
	_board(2.69, 1.14, false)
	var seat := Vector3(-3.63, 0, 0.68)
	for side in [-1, 1]:
		var leg: Vector3 = seat + Vector3.RIGHT * side * 0.89
		_rod(leg + Vector3.BACK * 0.22, leg + Vector3(0, 0.47, 0.18), 0.066, INK)
		_rod(leg - Vector3.BACK * 0.19, leg + Vector3(0, 0.99, -0.29), 0.057, INK)
		_mesh.box(leg + Vector3.UP * 0.42, Vector3(0.095, 0.087, 0.58), INK)
	for i in 4:
		var color := WOOD.lightened(0.04 * (i % 2))
		_mesh.box(seat + Vector3(0, 0.47, (i - 1.5) * 0.145), Vector3(2.24, 0.07, 0.133), color)
		_mesh.box(seat + Vector3(0, 0.61 + i * 0.121, -0.22), Vector3(2.24, 0.11, 0.058), color)
	_solid(seat + Vector3.UP * 0.25, Vector3(2.24, 0.5, 0.57))
	_solid(seat + Vector3(0, 0.755, -0.24), Vector3(2.24, 0.51, 0.107))
	for i in 3:
		var p := Vector3(-7.75 + (i % 2) * 0.89, 0.42 if i == 2 else 0.0, 0.63)
		_box(p + Vector3.UP * 0.172, Vector3(0.81, 0.34, 0.51), TEAL if i == 1 else WOOD)
		for j in 3:
			_fine.panel(p.x, p.y + 0.07 + j * 0.11, p.z + 0.259, 0.72, 0.025, INK)
		for j in 8:
			var bottle := p + Vector3((j % 4 - 1.5) * 0.18, 0.32, -0.106 if j < 4 else 0.106)
			_rod(bottle, bottle + Vector3.UP * 0.08, 0.071, Color("#552e25"), 0.51, 7)
			_rod(bottle + Vector3.UP * 0.08, bottle + Vector3.UP * 0.12, 0.035, INK, 1, 7)
	for x in [-6.1, -2.1, 3.94]:
		var p := Vector3(x, 0, 1.64)
		_rod(p, p + Vector3.UP * 0.78, 0.11, STEEL)
		_rod(p + Vector3.UP * 0.29, p + Vector3.UP * 0.69, 0.113, GOLD)
		_rod(p + Vector3.UP * 0.46, p + Vector3.UP * 0.57, 0.116, INK)
		_bud(p + Vector3.UP * 0.78, Vector3(0.11, 0.077, 0.11), STEEL)
		for i in 3:
			_fine.panel(x + 0.03 * i - 0.03, 0.33 + 0.045 * i, p.z + 0.116, 0.039, 0.02, WOOD)
		_solid(p + Vector3.UP * 0.42, Vector3(0.22, 0.84, 0.22))


func announce(season: String, mode: String, holiday: String) -> void:
	var next := holiday if Notices.SCHOOL.has(holiday) else season
	if mode in ["blizzard", "snowed_in", "hurricane"]:
		next = "hurricane" if mode == "hurricane" else "blizzard"
	if notice == next or not Notices.SCHOOL.has(next):
		return
	notice = next
	for board: Node in boards.values():
		board.post(notice)


func _churchyard() -> void:
	# The hood faces the board. Keep the stem out of the work space under the lid.
	var foot := Vector3(5.94, 0, 3.76)
	var lamp := foot + Vector3.UP * .31
	var aim := Vector3(-.62, .91, -.91).normalized()
	_rod(foot, lamp, .041, INK)
	_rod(lamp, lamp + aim * .209, .082, STEEL, 1.47)
	_rod(lamp + aim * .207, lamp + aim * .256, .124, INK)
	_rod(lamp + aim * .255, lamp + aim * .258, .107, CREAM)
	_solid(foot + Vector3(-.06, .23, -.058), Vector3(.234, .46, .254))
	for side: int in [-1, 1]:
		var x := side * 4.092
		_box(Vector3(x, .123, .81), Vector3(3.87, .246, .786), Color("a55340"))
		_mesh.box(Vector3(x, .257, .81), Vector3(3.96, .074, .87), Color("d58556"))
		for i in 8:
			var plant := Vector3(x + (i - 3.5) * .454, .463 + .058 * cos(i * 2.4), .83)
			_bud(plant, Vector3(.363, .36, .404), Color("428145") if i % 2 else Color("35734a"))
			for j in 3:
				var bud := plant + Vector3(.126 * (j - 1), .266 + .06 * sin(i + j), .226)
				_bud(bud, Vector3(.083, .097, .08), [PINK, CREAM, GOLD][(i + j) % 3], 6)
		_solid(Vector3(x, .54, .81), Vector3(3.67, .511, .71))


func _school() -> void:
	var pole := Vector3(8.5, 0, 3.5)
	_rod(pole, pole + Vector3.UP * 7.8, 0.087, STEEL, 0.58)
	_rod(pole, pole + Vector3.UP * 0.31, 0.39, STEEL, 0.74)
	_bud(pole + Vector3.UP * 7.8, Vector3.ONE * 0.13, GOLD)
	_solid(pole + Vector3.UP * 3.9, Vector3(0.16, 7.8, 0.16))
	for i in 3:
		var p := pole + Vector3.UP * (7.57 - i * 0.82)
		var q := p - Vector3.UP * 0.72
		var r := p + Vector3(1.76 - i * 0.23, -0.56, 0.29)
		var tint: Color = [BLUE, GOLD, RED][i]
		_mesh.face(p, q, r, tint)
		_mesh.face(r, q, p, tint)
	for i in 6:
		var p := Vector3(2.52 + i * 0.71, 0, 2.36)
		for side in [-1, 1]:
			var foot: Vector3 = p + Vector3.BACK * side * 0.39
			_rod(foot, foot + Vector3.UP * 0.7, 0.039, BLUE)
		for j in 6:
			var a := Vector3.BACK.rotated(Vector3.LEFT, PI * j / 6)
			var b := Vector3.BACK.rotated(Vector3.LEFT, PI * (j + 1) / 6)
			var c := p + Vector3.UP * 0.7
			_rod(c + a * 0.39, c + b * 0.39, 0.039, BLUE)
		_solid(p + Vector3.UP * 0.54, Vector3(0.08, 1.08, 0.84))


func _plant() -> void:
	_parking(-9.65, 4, 2.51, 7.93, GOLD)
	_parking(10.8, 3, 2.58, 5.07, GOLD)
	var station := preload("res://town/fronts/station.gd").new()
	station.gateway(_mesh, _fine)
	# Narrow columns follow the arched plate for thrown objects overhead.
	for i in 12:
		var base := station.arch((i-5.5)*.6)
		_solid(base + Vector3(0, .87, -.08), Vector3(.6, 1.68, .16))
	for side in [-1, 1]:
		# The lower striped posts and both raised barriers belong to Grounds.
		_solid(Vector3(side * 3.64, 4.56, 8.04), Vector3(.18, 3.28, .18))
		for i in 4:
			var p := Vector3(side * 2.14, 0, 0.65 + i * 1.51)
			_rod(p, p + Vector3.UP * 1.08, 0.056, GOLD)
			_rod(p, p + Vector3.UP * 0.15, 0.107, INK)
		for y in [0.53, 1.08]:
			var p := Vector3(side * 2.14, y, 0.65)
			_rod(p, p + Vector3.BACK * 4.53, 0.057, GOLD)
		_solid(Vector3(side * 2.14, 0.54, 2.91), Vector3(0.12, 1.08, 4.63))



func _garden(narrow: bool) -> void:
	var trim := Color("#763d59") if narrow else TEAL
	# Fence and mailbox stand by the pavement, whose edge is 5.6 m from the door.
	var near := 4.6
	var mail := Vector3(-1.96 if narrow else 2.061, 0, 5.2)
	_box(mail + Vector3.UP * 0.52, Vector3(0.14, 1.04, 0.14), WOOD)
	_box(mail + Vector3.UP * 1.085, Vector3(0.45, 0.27, 0.61), trim)
	# Half-round roof starts at the box top. A full cylinder would also
	# put its lower end caps on both flat mail panels.
	var front := mail + Vector3(0, 1.22, 0.305)
	var rear := mail + Vector3(0, 1.22, -0.305)
	for i in 8:
		var a := Vector3.RIGHT.rotated(Vector3.BACK, PI * i / 8) * 0.225
		var b := Vector3.RIGHT.rotated(Vector3.BACK, PI * (i + 1) / 8) * 0.225
		_mesh.face(rear + a, rear + b, front + b, trim, front + a)
		_mesh.face(front, front + a, front + b, trim)
		_mesh.face(rear, rear + b, rear + a, trim)
	_fine.panel(mail.x, 1.265, mail.z + 0.32, 0.31, 0.045, INK)
	_fine.lettering("744" if narrow else "316", mail + Vector3(0, 1.122, 0.319), 0.33, 0.12, CREAM)
	_mesh.box(mail + Vector3(0.247, 1.36, 0.11), Vector3(0.036, 0.47, 0.046), RED)
	_mesh.box(mail + Vector3(0.247, 1.55, 0.193), Vector3(0.043, 0.113, 0.19), RED)
	var timber := GOLD.lightened(0.24) if narrow else CREAM
	# The storm channel by the west corner stays open, so the fence stops short of it.
	_pickets(-2.8 if narrow else -4.2, -1.0, near, timber)
	if narrow:
		_pickets(1.0, 3.4, near, timber)
	# One planted bed under each window.
	var beds := [Vector2(-2.75, -1.5), Vector2(1.5, 3.1)] if narrow else \
			[Vector2(-4.2, -2.3), Vector2(1.3, 2.75), Vector2(3.25, 4.7)]
	for run: Vector2 in beds:
		_bed(run.x, run.y, trim)
	var hedge := Vector3(-2.25 if narrow else -3.69, 0, 2.07)
	_bud(hedge + Vector3.UP * 0.43, Vector3(0.47, 0.61, 0.53), Color("#3f864b"))
	_bud(hedge + Vector3.UP * 0.83, Vector3(0.38, 0.39, 0.38), Color("#549a44"))
	_solid(hedge + Vector3.UP * 0.49, Vector3(0.79, 0.98, 0.82))
	# Garage plans are measured from the outer wall, which stands outside the threshold.
	var garage: Rect2 = Grammar.GARAGES["flanders" if narrow else "milhouse"]
	garage.position.y += Grammar.FACE
	var middle := garage.get_center()
	_solid(Vector3(middle.x, Grammar.GARAGE_WALL / 2, middle.y),
			Vector3(garage.size.x, Grammar.GARAGE_WALL, garage.size.y))
	if narrow:
		# The pickets turn into the side yard before the downspout channel.
		for i in 12:
			var z := 0.447 + i * 0.365
			_mesh.box(Vector3(-3.407, 0.479, z), Vector3(0.066, 0.958, 0.328), timber)
		for y: float in [0.225, 0.718]:
			_mesh.box(Vector3(-3.369, y, 2.452), Vector3(0.076, 0.08, 4.341), GOLD.darkened(0.11))
		_solid(Vector3(-3.389, 0.479, 2.452), Vector3(0.105, 0.958, 4.345))
	else:
		_trellis(Vector3(3.97, 0, 0.12))


func _pickets(from: float, to: float, z: float, timber: Color) -> void:
	var width := to - from
	var middle := (from + to) / 2
	for y: float in [0.25, 0.61]:
		_mesh.box(Vector3(middle, y, z), Vector3(width, 0.081, 0.086), timber.darkened(0.13))
	var count := ceili(width / 0.213)
	for j in count + 1:
		var x := from + width * j / count
		_mesh.box(Vector3(x, 0.4, z + 0.085), Vector3(0.13, 0.8, 0.055), timber)
		_rod(Vector3(x, 0.8, z + 0.085), Vector3(x, 0.93, z + 0.085), 0.069, timber, 0.05, 4)
	_solid(Vector3(middle, 0.429, z + 0.036), Vector3(width + 0.13, 0.858, 0.154))


func _bed(from: float, to: float, trim: Color) -> void:
	var length := to - from
	var bed := Vector3((from + to) / 2, 0, 0.62)
	_box(bed + Vector3.UP * 0.1, Vector3(length, 0.2, 0.62), WOOD)
	_mesh.box(bed + Vector3.UP * 0.215, Vector3(length + 0.053, 0.05, 0.66), trim)
	var plants := ceili(length / 0.47)
	for j in plants:
		var leaf := bed + Vector3(length * ((j + 0.5) / plants - 0.5), 0.38, 0)
		_bud(leaf, Vector3(0.23, 0.26, 0.3), Color("#4c923d"), 8)
		for k in 3:
			var blossom := leaf + Vector3((k - 1) * 0.122, 0.11 if k != 1 else 0.22, 0.18)
			_bud(blossom, Vector3.ONE * 0.073, [PINK, GOLD, RED][k], 6)


# A climber on the plain wall where a garage used to stand.
func _trellis(at: Vector3) -> void:
	for i in 5:
		_mesh.box(at + Vector3((i - 2) * 0.26, 1.2, 0), Vector3(0.045, 1.9, 0.04), CREAM)
	for i in 6:
		_mesh.box(at + Vector3(0, 0.4 + i * 0.34, 0.03), Vector3(1.16, 0.045, 0.03), CREAM)
	# Bushy at the foot and thinner as it climbs: x, y and size of each clump of leaves.
	var clumps := [Vector3(-0.38, 0.45, 0.25), Vector3(0.02, 0.5, 0.29), Vector3(0.38, 0.46, 0.24),
			Vector3(-0.22, 0.75, 0.27), Vector3(0.2, 0.79, 0.25), Vector3(-0.42, 0.98, 0.19),
			Vector3(0, 1.04, 0.25), Vector3(0.36, 1.08, 0.19), Vector3(-0.2, 1.29, 0.22),
			Vector3(0.14, 1.38, 0.19), Vector3(-0.36, 1.52, 0.15), Vector3(-0.08, 1.63, 0.18),
			Vector3(0.24, 1.7, 0.13), Vector3(-0.2, 1.89, 0.13)]
	for i in clumps.size():
		var leaf: Vector3 = clumps[i]
		var p := at + Vector3(leaf.x, leaf.y, 0.06)
		_bud(p, Vector3(leaf.z, leaf.z * 0.72, 0.1), Color("#3f864b") if i % 2 else Color("#4c923d"), 7)
		if i % 3 != 1:
			_bud(p + Vector3(0.05, 0.04, 0.09), Vector3.ONE * 0.055, PINK, 6)
