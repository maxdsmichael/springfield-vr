# Interior enamel signs and chalk. Distances follow the room specs, measured
# east, north and up from each lot's inside southwest floor corner.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const INK := Color("282337")
const IVORY := Color("fff0c6")
const GOLD := Color("f5bc47")
const BLUE := Color("275676")
const GREEN := Color("19534e")
const RED := Color("88354a")
const MINT := Color("9de5cf")
const SOUTH := Vector3.BACK
const CORK := Color("c68b53")
const RIVER := Color("4fa6dc")
# The children of the cubby corridor, from its east end, and the colours of
# the bays from its west end, as in the school's spec.
const CHILDREN: Array[String] = ["ADA", "BEA", "CORA", "DEV", "ELSIE", "FINN", "GUS", "HANA", "IVO", "KIT", "LUZ", "PIA"]
const BAYS: Array[Color] = [Color("e06754"), Color("f2d45c"), Color("4fa35a"), Color("4fa6dc"), Color("8e63b8"), Color("94cab7")]

var _paint := StandardMaterial3D.new()
var _b: Batch
var _origin: Vector3
var _district := ""
var _live: MeshInstance3D
var _dark: MeshInstance3D


func setup(app: Node, lots: Array) -> void:
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.roughness = 0.86
	for site: Dictionary in lots:
		if site.id not in ["school", "school-commons", "plant"]:
			continue
		var rect: Rect2 = site.rect
		_origin = Vector3(rect.position.x, site.floor, rect.end.y)
		_b = Batch.new()
		match site.id:
			"school":
				_office_transoms(app)
				_school()
			"plant":
				_district = site.block
				_plant()
				var grid = app.get("grid")
				if grid:
					grid.power_changed.connect(_power)
					_power(_district, grid.has_power(grid.index_of("plant")))
				else:
					_power(_district, false)
			"school-commons":
				_mount(0.0, 5.65, 2.75, Vector3.RIGHT)
				_room_sign("CUBBIES", 1.36, Color("5fb7bd"))
		_b.bake(self, site.id + " signs", _paint, 56)
	_b = null


# Batch draws its front faces toward local +Z. Up cross normal is the
# reader's right, even for a plaque on either side of the hallway.
func _mount(east: float, north: float, height: float, normal := SOUTH) -> void:
	var at := _origin + Vector3(east, height, -north)
	_b.frame = Transform3D(Basis(Vector3.UP.cross(normal), Vector3.UP, normal), at)


func _text(words: String, x: float, y: float, width: float, h: float, color: Color, z := 0.032) -> void:
	_b.lettering(words, Vector3(x, y, z), width, h, color)


func _plate(w: float, h: float, face: Color, rim := INK) -> void:
	_b.box(Vector3(0, 0, 0.012), Vector3(w, h, 0.024), rim)
	_b.panel(0, 0, 0.027, w - 0.032, h - 0.032, face)
	for side: float in [-1.0, 1.0]:
		_b.panel(side * (w * 0.5 - 0.036), 0, 0.03, 0.014, 0.014, rim)


func _arrow(x: float, y: float, angle: float, size: float, color: Color) -> void:
	var saved := _b.frame
	_b.frame = saved * Transform3D(Basis(Vector3.BACK, angle), Vector3(x, y, 0.033))
	_b.panel(-0.17 * size, 0, 0, size * 0.66, size * 0.27, color)
	_b.face(Vector3(0.16, -0.48, 0) * size, Vector3(0.61, 0, 0) * size,
			Vector3(0.16, 0.48, 0) * size, color)
	_b.frame = saved


func _hang(w: float, h: float, rise: float, face: Color) -> void:
	for side: float in [-1.0, 1.0]:
		_b.box(Vector3(side * w * 0.36, (rise + h * 0.5) / 2, 0.012),
				Vector3(0.035, rise - h * 0.5, 0.024), INK)
	_plate(w, h, face)


func _office_transoms(app: Node) -> void:
	# Keep the solid panes and their collision meshes. The stair door's and
	# the corridor pair's transoms stay frosted.
	var glass := app.house.get_node_or_null("school/office transoms") as MeshInstance3D
	if glass == null:
		return
	var tint := StandardMaterial3D.new()
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_color = Color(.55,.79,.9,.09)
	tint.roughness = .19
	glass.material_override = tint
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _school() -> void:
	_front_block()
	_mount(13.2, 9.71, 3.37, Vector3.LEFT)
	_plate(1.18, 0.29, BLUE)
	_text("GRADE 4", 0.0, 0.0, 0.9, 0.16, IVORY)
	_mount(11.0, 0.88, 2.89)
	_hang(3.45, 0.47, 1.11, GREEN)
	_arrow(-1.47, 0.0, PI, 0.25, GOLD)
	_text("OFFICE", -0.72, 0.0, 1.04, 0.19, IVORY)
	_b.panel(0.0, 0.0, 0.032, 0.016, 0.30, IVORY)
	_text("GRADE 4", 0.72, 0.0, 1.06, 0.19, IVORY)
	_arrow(1.47, 0.0, PI * 0.25, 0.25, GOLD)
	_mount(11.0, 9.04, 3.24)
	_hang(2.98, .38, .5, BLUE)
	_arrow(-1.23, 0., PI, .224, GOLD)
	_text("MUSIC ROOM", .105, 0., 1.99, .188, IVORY)
	_mount(11.0, 15.0, 2.62)
	_plate(2.34, 0.42, BLUE)
	_text("PLAYGROUND", -0.14, 0.0, 1.73, 0.20, IVORY)
	_arrow(0.95, 0.0, PI * 0.5, 0.22, GOLD)
	_lesson()
	_alphabet_strip()
	_classroom_details()


# The offices and the cubby corridor. A folded paper boat marks each of
# their signs, in that room's own colour.
func _front_block() -> void:
	_finish(6.27, 2.0, 4.82, 4.0, Color("dca872"), Color("a66e3e"))
	_finish(1.87, 2.0, 3.74, 4.0, Color("a5485c"), GOLD)
	_mount(8.8, 2.72, 3.37, Vector3.RIGHT)
	_room_sign("OFFICE", 1.18, GOLD)
	_mount(3.86, 3.2, 3.12, Vector3.RIGHT)
	_room_sign("PRINCIPAL", 1.02, Color("7f9fc0"))
	_mount(13.2, 13.27, 3.1, Vector3.LEFT)
	_room_sign("CUBBIES", 1.36, Color("5fb7bd"))
	_mount(8.8, 14.23, 3.1, Vector3.RIGHT)
	_room_sign("STAFF STAIRS", 0.96, Color("c9c4d6"))
	_mount(13.328, 13.27, 3.1, Vector3.RIGHT)
	_room_sign("HALL", 0.94, GOLD)
	_mount(21.99, 13.25, 2.75, Vector3.LEFT)
	_room_sign("COMMONS", 1.36, GOLD)
	_office_notices()
	_health_corner()
	_principal_study()
	_cubby_wall()
	_window_side()


# Laid flooring with a border strip. Like the classroom's, it lies on the
# hall's own floor, so nothing on it sinks.
func _finish(east: float, north: float, w: float, d: float, face: Color, line: Color) -> void:
	_mount(east, north, 0.002)
	_b.frame.basis = Basis(Vector3.RIGHT, -PI * 0.5)
	_b.panel(0, 0, 0, w, d, face)
	for side: float in [-1.0, 1.0]:
		_b.panel(0, side * (d * 0.5 - 0.2), 0.001, w - 0.37, 0.03, line)
		_b.panel(side * (w * 0.5 - 0.2), 0, 0.001, 0.03, d - 0.43, line)


func _room_sign(words: String, w: float, tint: Color) -> void:
	_plate(w, 0.29, BLUE)
	_boat(0.2 - w * 0.5, -0.02, 0.23, tint)
	_text(words, 0.125, 0.0, w - 0.45, 0.135, IVORY)


func _boat(x: float, y: float, w: float, tint: Color, z := 0.033) -> void:
	for ink: bool in [true, false]:
		var s := w * (1.14 if ink else 1.0)
		var at := func(u: float, v: float) -> Vector3:
			return Vector3(x + u * s, y + (v - 0.08) * s, z if ink else z + 0.002)
		var shade := func(by: float) -> Color:
			return INK if ink else (tint.lightened(by) if by > 0.0 else tint.darkened(-by))
		_b.face(at.call(-0.21, 0.08), at.call(0.0, 0.08), at.call(0.0, 0.47), shade.call(0.45))
		_b.face(at.call(0.0, 0.08), at.call(0.21, 0.08), at.call(0.0, 0.47), shade.call(0.0))
		_b.face(at.call(-0.5, 0.1), at.call(-0.29, -0.2), at.call(0.07, -0.2), shade.call(0.3), at.call(0.0, 0.08))
		_b.face(at.call(0.0, 0.08), at.call(0.07, -0.2), at.call(0.29, -0.2), shade.call(-0.16), at.call(0.5, 0.1))


# A paper notice, a little crooked, with a line of text to each row.
func _card(x: float, y: float, turn: float, w: float, h: float, tint: Color, words: Array, pin := RED) -> void:
	var saved := _b.frame
	_b.frame = saved * Transform3D(Basis(Vector3.BACK, turn), Vector3(x, y, 0))
	_b.panel(0, 0, 0.004, w, h, tint)
	var step := (h - 0.05) / words.size()
	for i in words.size():
		_text(words[i], 0, h * 0.5 - 0.035 - step * (i + 0.5), w - 0.05, step * 0.62, INK, 0.006)
	_oval(0, h * 0.5 - 0.018, 0.009, 0.009, pin, 0.008)
	_b.frame = saved


func _oval(x: float, y: float, rx: float, ry: float, tint: Color, z: float, from := 0.0, to := TAU, steps := 16) -> void:
	for i in steps:
		var a := lerpf(from, to, float(i) / steps)
		var b := lerpf(from, to, float(i + 1) / steps)
		_b.face(Vector3(x, y, z), Vector3(x + cos(a) * rx, y + sin(a) * ry, z), Vector3(x + cos(b) * rx, y + sin(b) * ry, z), tint)


# A winding band of water, `bed` giving its lower and upper edge at each x.
func _water(x0: float, x1: float, tint: Color, z: float, bed: Callable) -> void:
	var steps := ceili((x1 - x0) / 0.12)
	for i in steps:
		var a := lerpf(x0, x1, float(i) / steps)
		var b := lerpf(x0, x1, float(i + 1) / steps)
		var at_a: Vector2 = bed.call(a)
		var at_b: Vector2 = bed.call(b)
		_b.face(Vector3(a, at_a.x, z), Vector3(b, at_b.x, z), Vector3(b, at_b.y, z), tint, Vector3(a, at_a.y, z))


# Paper lying on a desk, turned a little.
func _sheet(east: float, north: float, height: float, turn: float, w: float, d: float, tint := IVORY, thick := 0.001) -> void:
	_mount(east, north, height)
	_b.frame.basis = Basis(Vector3.UP, turn)
	_b.box(Vector3(0, thick * 0.5, 0), Vector3(w, thick, d), tint)
	for i in 4:
		_b.box(Vector3(-0.02 if i == 3 else 0.0, thick + 0.0004, d * (0.17 * i - 0.24)), Vector3(w * (0.5 if i == 3 else 0.72), 0.0008, 0.006), Color("607b98"))


func _office_notices() -> void:
	_mount(6.8, 3.992, 1.94)
	_plate(0.46, 0.1, BLUE)
	_text("STAFF POST", 0, 0, 0.36, 0.045, IVORY)
	for i in 12:   # post in the pigeonholes, and a few with none
		for j in [2, 0, 1, 3, 1, 2, 0, 2, 1, 0, 3, 1][i]:
			_mount(6.5 + 0.15 * (i % 4) + 0.03 + 0.032 * j, 3.88, 1.247 + 0.2 * int(i / 4.0) + 0.065)
			_b.frame.basis = Basis(Vector3.BACK, -0.13)
			_b.box(Vector3.ZERO, Vector3(0.007 + 0.004 * (j % 2), 0.12 - 0.012 * j, 0.15), [IVORY, GOLD, Color("b6d6e4")][(i + j) % 3])
	_mount(7.42, 3.992, 1.7)
	_card(0, 0, 0.035, 0.32, 0.21, GOLD, ["FILES, A TO Z", "BISCUITS ARE", "UNDER B"], BLUE)
	_mount(7.12, 0.008, 1.66, Vector3.FORWARD)
	_plate(0.46, 0.54, IVORY, Color("6e4726"))
	_b.panel(0, 0.19, 0.029, 0.42, 0.12, BLUE)
	_text("THIS TERM", 0, 0.19, 0.34, 0.06, IVORY)
	for i in 20:
		var x := 0.08 * (i % 5 - 2)
		var y := 0.075 - 0.085 * int(i / 5.0)
		_b.panel(x, y, 0.029, 0.066, 0.07, [Color("b6d6e4"), IVORY.darkened(0.1)][i % 2])
		if i in [3, 9, 16]:
			_oval(x, y, 0.024, 0.024, RED, 0.031)
	_boat(0, -0.18, 0.062, GOLD, 0.033)
	# The hatch's chime, the announcement set and the copier say what they are for.
	_mount(8.945, 0.735, 1.1645, Vector3.RIGHT)
	_text("PLEASE RING", 0, 0, 0.2, 0.016, IVORY, 0.001)
	_mount(6.42, 0.323, 0.8225, Vector3.FORWARD)
	_text("CHIME, THEN TALK", 0, 0, 0.21, 0.028, INK, 0.001)
	_sheet(5.8, 0.24, 0.78, 0.12, 0.2, 0.28, IVORY, 0.03)
	_sheet(5.81, 0.23, 0.81, -0.1, 0.2, 0.28, Color("8e63b8").lightened(0.65))
	_sheet(7.98, 1.42, 0.76, 1.45, 0.2, 0.28)
	_sheet(8.04, 1.17, 0.76, 1.75, 0.16, 0.22, IVORY.darkened(0.1))


# A sight test for people who can't read yet, and a mast to be measured by.
func _health_corner() -> void:
	_mount(3.86, 1.08, 2.68, Vector3.RIGHT)
	_room_sign("HEALTH", 1.02, MINT)
	_mount(3.86, 1.56, 1.68, Vector3.RIGHT)
	_plate(0.52, 0.86, IVORY, Color("6e4726"))
	_text("WHICH WAY IS IT SAILING?", 0, 0.375, 0.43, 0.03, INK)
	var y := 0.225
	for row in 5:
		var s := 0.2 * pow(0.72, row)
		for i in row + 1:
			var way := 1.0 if (i * 3 + row * 2) % 5 < 3 else -1.0
			var at := func(u: float, v: float) -> Vector3: return Vector3((i - row * 0.5) * s * 1.3 + u * way * s, y + v * s, 0.029)
			for shape: Array in [[Vector2(-0.4, -0.12), Vector2(-0.26, -0.36), Vector2(0.3, -0.36), Vector2(0.5, -0.08)],
					[Vector2(-0.42, -0.04), Vector2(0.04, -0.04), Vector2(0.04, 0.5)], [Vector2(0.1, -0.04), Vector2(0.34, -0.04), Vector2(0.1, 0.34)]]:
				var points: Array = shape.map(func(p: Vector2) -> Vector3: return at.call(p.x, p.y))
				if way < 0.0:
					points.reverse()
				_b.face(points[0], points[1], points[2], INK, points[3] if points.size() > 3 else Vector3.INF)
		y -= s * 0.94
	# A few steps back, facing the chart.
	_mount(6.2, 1.56, 0.004)
	_b.frame.basis = Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -PI * 0.5)
	for side: float in [-1.0, 1.0]:
		_oval(side * 0.1, 0.05, 0.05, 0.085, BLUE, 0.001)
		_oval(side * 0.095, -0.095, 0.036, 0.045, BLUE, 0.001)
	_text("STAND HERE", 0, -0.24, 0.42, 0.06, BLUE, 0.001)
	for i in 2:   # inside the first aid cupboard
		_mount(3.8805, 2.33, [1.66, 1.42][i], Vector3.RIGHT)
		_b.panel(0, 0, 0.001, 0.26, 0.05, [GOLD, Color("b6d6e4")][i])
		_text(["PLASTERS", "ICE PACK (MELTED)"][i], 0, 0, 0.22, 0.024, INK, 0.002)
	_mount(3.86, 3.885, 1.42, Vector3.RIGHT)
	_b.panel(0, 0, 0.004, 0.19, 1.36, IVORY)
	_b.panel(0.045, 0, 0.006, 0.012, 1.3, Color("a66e3e"))
	for i in 13:
		var tall := 0.8 + 0.1 * i
		_b.panel(0.02, tall - 1.42, 0.008, 0.06 if i % 2 == 0 else 0.035, 0.007, INK)
		if i % 2 == 0:
			_text("%.1f" % tall, -0.052, tall - 1.42, 0.06, 0.036, INK, 0.008)
	_boat(0.03, -0.62, 0.12, GOLD, 0.01)


# Books, a chart of the race the school is proud of, and the desk's labels.
func _principal_study() -> void:
	var spines: Array[Color] = [Color("bb3647"), Color("49759d"), Color("f2d45c"), Color("4fa35a"), IVORY, Color("e06754"), Color("4f8c94"), Color("8e63b8")]
	var set_sizes := [6, 1, 2, 1, 1, 9, 1, 3, 1, 1, 4, 1, 1, 2]
	var n := 0      # which set of matching volumes, and how many of it are left
	var left := 6
	for row: Array in [[0.12, 0.24, 1.33], [0.12, 1.37, 2.46], [0.5, 0.24, 1.1], [0.5, 1.37, 2.46], [0.88, 0.24, 1.33], [0.88, 1.37, 2.04],
			[1.26, 0.56, 1.33], [1.26, 1.37, 2.1], [1.63, 0.24, 0.94], [1.63, 1.7, 2.46]]:
		var x: float = row[1] + 0.006
		while true:
			var wide := 0.034 + 0.007 * ((n * 7) % 5)
			if x + wide > row[2] - 0.004:
				break
			var tall := 0.205 + 0.013 * ((n * 5) % 7)
			var tint := spines[(n * 5) % spines.size()]
			_mount(x + wide * 0.5, 3.83 - 0.008 * ((n * 3) % 4), row[0])
			_b.box(Vector3(0, tall * 0.5, 0), Vector3(wide - 0.003, tall, 0.2), tint)
			_b.box(Vector3(0, tall * 0.78, 0.1005), Vector3(wide - 0.0025, 0.012, 0.001), GOLD if tint != spines[2] else INK)
			x += wide
			left -= 1
			if left == 0:
				n += 1
				left = set_sizes[n % set_sizes.size()]
	_mount(1.35, 3.992, 2.56)
	_oval(0, 0, 0.28, 0.28, GOLD, 0.006, 0, TAU, 28)
	_oval(0, 0, 0.256, 0.256, BLUE, 0.009, 0, TAU, 28)
	_boat(0, 0.05, 0.33, IVORY, 0.013)
	_water(-0.216, 0.216, MINT, 0.017, func(x: float) -> Vector2: return Vector2(-sqrt(0.0631 - x * x), -0.035 + 0.012 * sin(x * 42.0)))
	_b.panel(0, -0.2, 0.02, 0.62, 0.11, IVORY)
	_text("STAY AFLOAT", 0, -0.2, 0.52, 0.06, RED, 0.022)
	# The course, from the pump to the pond.
	_mount(0.008, 1.5, 1.86, Vector3.RIGHT)
	_plate(1.62, 1.0, Color("f5efe0"), Color("6e4726"))
	_text("THE GREAT PAPER BOAT RACE", 0, 0.4, 1.3, 0.085, RED)
	for hill: Array in [[-0.55, 0.05, 0.2, 0.09], [0.16, 0.16, 0.24, 0.08], [0.3, -0.31, 0.26, 0.07], [-0.33, -0.33, 0.2, 0.06]]:
		_oval(hill[0], hill[1], hill[2], hill[3], Color("94cab7"), 0.029)
	var course := func(x: float) -> float: return -0.08 + 0.2 * sin(x * 5.2 + 0.4) * (1.0 - 0.35 * absf(x))
	_water(-0.72, 0.62, RIVER, 0.031, func(x: float) -> Vector2: return Vector2(course.call(x) - 0.045, course.call(x) + 0.045))
	_oval(0.65, course.call(0.62) - 0.01, 0.12, 0.1, RIVER, 0.032)
	for i in 5:
		var x: float = [-0.6, -0.3, -0.02, 0.21, 0.5][i]
		_boat(x, course.call(x) + 0.035, 0.13, BAYS[i], 0.034)
	_text("PUMP", -0.68, -0.25, 0.16, 0.045, INK)
	_text("POND", 0.67, course.call(0.62) - 0.165, 0.16, 0.045, INK)
	for i in 2:
		_mount(3.74, [0.92, 1.72][i], [1.72, 1.84][i], Vector3.LEFT)
		_plate(0.56, 0.42, IVORY, GOLD)
		for row in 3:
			_text([["BEST KEPT POND", "SECOND PLACE", "OF TWO"], ["QUIETEST CORRIDOR", "FIRST PLACE", "TUESDAYS ONLY"]][i][row],
					0, 0.11 - 0.105 * row, [0.44, 0.3, 0.26][row], 0.05, RED if row == 1 else INK)
	_mount(1.69, 1.63, 0.7935)
	_text("PRINCIPAL", 0, 0, 0.32, 0.032, GOLD, 0.001)
	_mount(2.26, 2.37, 0.7425, Vector3.FORWARD)
	_b.panel(0, 0, 0.001, 0.38, 0.034, IVORY)
	_text("CONFISCATED. ASK NICELY.", 0, 0, 0.34, 0.017, INK, 0.002)
	_mount(1.7, 2.1, 0.765)
	_b.box(Vector3(0, 0.002, 0), Vector3(0.6, 0.004, 0.4), Color("19534e"))
	_sheet(1.62, 2.12, 0.769, 0.09, 0.2, 0.28)
	_sheet(1.9, 2.06, 0.769, -0.16, 0.16, 0.22, Color("b6d6e4"))


# Boats on the horn's cradle, and the cubbies: names over the pegs, the fleet on the wall above.
func _cubby_wall() -> void:
	for side: Array in [[18.7875, 0.195, Vector3.LEFT], [18.9125, 0.195, Vector3.RIGHT], [18.85, 0.295, Vector3.FORWARD]]:
		_mount(side[0], side[1], 1.084, side[2])
		_boat(0, 0, 0.088, IVORY, 0.001)
	# Drawings in the bays with no coat: ovals of x, y, half width, half height, colour and how far round.
	var art := {0: [[0.06, 0.035, 0.03, 0.03, GOLD, TAU], [-0.03, -0.075, 0.085, 0.075, GREEN, PI], [0.05, -0.075, 0.065, 0.05, MINT, PI]],
		2: [[0, -0.05, 0.1, 0.12, RED, PI], [0, -0.05, 0.082, 0.1, GOLD, PI], [0, -0.05, 0.064, 0.08, GREEN, PI], [0, -0.05, 0.046, 0.06, RIVER, PI], [0, -0.05, 0.028, 0.04, IVORY, PI]],
		5: [[-0.075, -0.03, 0.025, 0.025, GREEN, TAU], [-0.035, -0.012, 0.025, 0.025, GREEN, TAU], [0.005, -0.03, 0.025, 0.025, GREEN, TAU], [0.045, -0.012, 0.025, 0.025, GREEN, TAU], [0.082, 0.008, 0.03, 0.03, RED, TAU], [0.09, 0.014, 0.006, 0.006, INK, TAU]],
		8: [[-0.062, 0, 0.032, 0.045, RED, TAU], [0.01, 0, 0.066, 0.042, GOLD, TAU], [0.045, 0.012, 0.007, 0.007, INK, TAU], [0.095, 0.045, 0.009, 0.009, RIVER, TAU]],
		11: [[0, -0.075, 0.1, 0.03, RIVER, PI]]}
	for i: int in art:
		_mount(14.6 + (i + 0.5) * 6.4 / 12.0, 11.616, 0.93 + 0.02 * (i % 3), Vector3.FORWARD)
		_b.frame.basis *= Basis(Vector3.BACK, 0.1 * sin(i * 2.0 + 1.0))
		_b.panel(0, 0, 0.003, 0.26, 0.19, IVORY)
		for k in art[i].size():
			var o: Array = art[i][k]
			_oval(o[0], o[1], o[2], o[3], o[4], 0.005 + 0.0015 * k, 0, o[5])
		if i == 11:
			_boat(0, -0.01, 0.14, RED, 0.009)
	for i in 12:
		_mount(14.6 + (i + 0.5) * 6.4 / 12.0, 11.952, 1.34, Vector3.FORWARD)
		_text(CHILDREN[11 - i], 0, 0, 0.36, 0.048, INK, 0.002)
	_mount(17.8, 11.608, 2.12, Vector3.FORWARD)
	for hill: Array in [[-2.15, 0.95, 0.58], [-0.8, 1.2, 0.46], [0.75, 1.0, 0.62], [2.15, 0.9, 0.5]]:
		_oval(hill[0], -0.2, hill[1], hill[2], Color("94cab7") if hill[2] > 0.5 else Color("94cab7").darkened(0.14), 0.003 if hill[2] > 0.5 else 0.005, 0, PI, 18)
	_oval(3.0, 0.5, 0.19, 0.19, GOLD, 0.003, 0, TAU, 24)
	var swell := func(x: float) -> float: return 0.06 * sin(x * 1.9 + 0.6)
	# A height in the river, drawn in toward its middle where the ends round off.
	var level := func(x: float, y: float) -> float: return lerpf(-0.34, y, sqrt(clampf((3.36 - absf(x)) / 0.5, 0.0, 1.0))) + swell.call(x)
	_water(-3.36, 3.36, RIVER, 0.008, func(x: float) -> Vector2: return Vector2(level.call(x, -0.58), level.call(x, -0.1)))
	for line: float in [-0.112, -0.27, -0.43]:
		_water(-3.3, 3.3, Color("b6d6e4"), 0.01, func(x: float) -> Vector2:
			var y: float = level.call(x, line + 0.025 * sin(x * 3.1 + line * 20.0) * (0.0 if line > -0.2 else 1.0))
			return Vector2(y - 0.012, y + 0.012))
	for i in 12:
		var x := (5.5 - i) * 0.54
		var saved := _b.frame
		_b.frame = saved * Transform3D(Basis(Vector3.BACK, 0.09 * sin(i * 2.3)), Vector3(x, -0.02 - 0.16 * (i % 2) + swell.call(x), 0))
		_boat(0, 0, 0.46, BAYS[i % 6], 0.013 + 0.004 * (i % 2))
		_text(CHILDREN[11 - i].left(1), -0.1, -0.06, 0.07, 0.07, INK, 0.021)
		_b.frame = saved
	_text("OUR FLEET", -2.86, 0.53, 0.98, 0.15, BLUE, 0.007)
	_mount(21.52, 11.608, 1.66, Vector3.FORWARD)
	_plate(0.56, 0.62, RED, GOLD)
	for row in 4:
		_text(["FIRE BELL?", "WALK.", "DO NOT SAIL.", "MEET AT THE SLIDE."][row], 0, 0.205 - 0.135 * row, 0.46, 0.06, GOLD if row == 0 else IVORY)


# The river on the floor leads east. Under the windows, lost things and beans.
func _window_side() -> void:
	_mount(17.66, 13.25, 0.003)
	_b.frame.basis = Basis(Vector3.RIGHT, -PI * 0.5)
	var bend := func(x: float) -> float: return 0.27 * sin(x * 1.05 + 0.3) + 0.07 * sin(x * 2.9)
	_water(-3.95, 4.3, RIVER, 0.0, func(x: float) -> Vector2: return Vector2(bend.call(x) - 0.19, bend.call(x) + 0.19))
	for side: float in [-0.1, 0.09]:
		_water(-3.95, 4.3, Color("b6d6e4"), 0.001, func(x: float) -> Vector2:
			var y: float = bend.call(x) + side + 0.02 * sin(x * 9.0 + side * 40.0)
			return Vector2(y - 0.012, y + 0.012))
	for i in 5:
		var x: float = [-3.3, -1.7, 0.1, 1.9, 3.5][i]
		_boat(x, bend.call(x), 0.36, BAYS[(i * 2 + 1) % 6], 0.002)
	_mount(17.7, 14.992, 1.76)
	_plate(1.08, 0.92, CORK, Color("6e4726"))
	_b.frame = _b.frame.translated_local(Vector3(0, 0, 0.028))
	_card(0.02, 0.25, -0.012, 0.92, 0.3, IVORY, ["LOST IT?", "TRY THE BLUE BOX."], BLUE)
	_card(-0.35, -0.15, 0.06, 0.29, 0.27, GOLD, ["FOUND", "1 SHOE", "(LEFT)"])
	_card(-0.01, -0.21, -0.05, 0.28, 0.27, Color("b6d6e4"), ["FOUND", "HALF OF", "A KITE"])
	_card(0.345, -0.14, 0.03, 0.3, 0.29, Color("e5a2b4"), ["FOUND", "A VERY", "GOOD STICK"])
	for i in 9:
		var tall: float = [0.34, 0.52, 0.21, 0.44, 0.6, 0.3, 0.12, 0.48, 0.38][i]
		_mount(18.82 + 0.195 * i, 14.785 + 0.03 * sin(i * 2.0), 0.44)
		_b.box(Vector3(0, 0.35, -0.02), Vector3(0.012, 0.7, 0.012), Color("e7b474"))
		_b.box(Vector3(0.006, tall * 0.5, 0), Vector3(0.012, tall, 0.012), Color("4fa35a"))
		_b.box(Vector3(0.045, 0.045, 0.09), Vector3(0.075, 0.05, 0.005), IVORY)
		_b.box(Vector3(0.045, 0.012, 0.088), Vector3(0.01, 0.06, 0.004), Color("e7b474"))
		_text(CHILDREN[i].left(1), 0.045, 0.045, 0.05, 0.034, INK, 0.094)
		for j in ceili(tall / 0.09):
			var way := 1.0 if j % 2 == 0 else -1.0
			var root := Vector3(0.006, minf(0.06 + 0.09 * j, tall), 0.004)
			var tip := root + Vector3(0.1 * way, 0.045, 0.03)
			var low := root + Vector3(0.05 * way, -0.012, 0.045)
			var high := root + Vector3(0.05 * way, 0.055, -0.01)
			_b.face(root, low, tip, Color("4fa35a").lightened(0.25), high)
			_b.face(root, high, tip, Color("4fa35a"), low)
	_mount(19.6, 14.592, 0.37)
	_text("BEANS, WEEK FIVE. PLEASE DO NOT SING TO THEM.", 0, 0, 1.6, 0.05, IVORY, 0.001)


# School coordinates, east, north and height. The film uses this same
# mounting point for the moving striker.
const BELL := Vector3(13.32, 10.76, 2.62)


func _hall_wall() -> void:
	_mount(BELL.x, BELL.y, BELL.z, Vector3.RIGHT)
	_b.box(Vector3(0, -0.09, 0.035), Vector3(0.18, 0.35, 0.07), Color("612e30"))
	_b.box(Vector3(0.14, -0.14, 0.078), Vector3(0.31, 0.054, 0.06), INK)
	# A rolled steel rim keeps the gong round even from the front row.
	for i in 24:
		var a := Vector3.UP.rotated(Vector3.BACK, TAU * i / 24)
		var b := Vector3.UP.rotated(Vector3.BACK, TAU * (i + 1) / 24)
		_b.face(a * 0.17 + Vector3.BACK * 0.06, b * 0.17 + Vector3.BACK * 0.06,
				b * 0.14 + Vector3.BACK * 0.135, Color("ba2532"), a * 0.14 + Vector3.BACK * 0.135)
	_oval(0, 0, 0.14, 0.14, Color("e53d39"), 0.135, 0, TAU, 24)
	_oval(0, 0, 0.029, 0.029, GOLD, 0.14)
	_mount(13.379, 5.75, 2.055, Vector3.RIGHT)
	_card(-1.23, 0.13, 0.08, 0.54, 0.54, IVORY, ["BOOK", "FAIR", "FRIDAY"], BLUE)
	_card(-0.62, -0.17, -0.13, 0.38, 0.31, MINT, ["BRING", "A BAG"])
	_card(0.13, 0.02, -0.04, 0.87, 0.43, Color("ffe396"), ["FIELD TRIP", "SLIPS DUE MONDAY"])
	_card(0.88, 0.14, 0.03, 0.34, 0.47, IVORY, ["MATH", "CLUB", "3 PM"])
	_card(1.28, -0.18, 0.16, 0.44, 0.36, Color("ffad81"), ["LOST", "HAMSTER"])
	# Each row has one solid block in the spec. Its different bindings
	# share the sign mesh and need no individual bodies or draw calls.
	for bay in 3:
		for tier in 2:
			_mount(13.68, 4.09 + 1.12 * bay, 0.1 + 0.44 * tier, Vector3.RIGHT)
			var x := 0.012
			for i in 14:
				var k := i + 5 * bay + 3 * tier
				var w := 0.046 + (k * 7 % 5) * 0.011
				var h := 0.24 + (k * 3 % 7) * 0.021
				var depth := 0.21 + (k % 4) * 0.012
				var tint := BAYS[(k + bay + i % 3) % BAYS.size()]
				_b.box(Vector3(x + w * 0.5, h * 0.5, depth * 0.5 - 0.24), Vector3(w, h, depth), tint)
				_b.panel(x + w * 0.5, h * 0.76, depth - 0.239, w * 0.8, 0.024, IVORY)
				x += w + 0.003


# Loose atlas outlines in longitude and latitude on the pull-down map.
func _continent(coast: Array, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in range(0, coast.size(), 2):
		points.append(Vector2(coast[i] / 300.0, coast[i + 1] / 225.0))
	var triangles := Geometry2D.triangulate_polygon(points)
	for i in range(0, triangles.size(), 3):
		var a := points[triangles[i]]
		var b := points[triangles[i + 1]]
		var c := points[triangles[i + 2]]
		_b.face(Vector3(a.x, a.y, .006), Vector3(b.x, b.y, .006), Vector3(c.x, c.y, .006), tint)


func _wall_map() -> void:
	_mount(21.953, 9.685, 1.79, Vector3.LEFT)
	for i in range(-3, 4):
		_b.panel(i * 0.15, 0, 0.002, 0.004, 0.92, Color("78c1df"))
	for i in range(-2, 3):
		_b.panel(0, i * 0.15, 0.003, 1.25, 0.004, Color("78c1df"))
	var land := Color("89bd53")
	_continent([-170,54, -165,68, -140,71, -119,68, -96,74, -74,70, -82,56, -62,60,
			-55,49, -73,42, -81,25, -91,29, -96,19, -78,9, -89,10, -112,23, -128,50, -151,62], land)
	_continent([-81,4, -71,12, -54,6, -47,-4, -35,-8, -47,-25, -65,-43, -68,-56,
			-74,-50, -72,-26, -82,-5], GOLD)
	_continent([-57,61, -72,78, -19,81, -28,69], IVORY)
	_continent([-17,15, -5,35, 12,37, 32,31, 42,11, 51,12, 39,-7, 36,-20, 22,-35,
			15,-27, 10,2, -8,5], GOLD)
	_continent([-10,37, -7,46, 10,55, 4,62, 25,71, 43,63, 69,72, 102,76, 140,68, 176,66,
			163,51, 140,55, 121,37, 122,20, 106,8, 98,21, 88,23, 78,6, 67,25, 51,27,
			42,15, 34,34, 24,39, 10,43], land)
	_continent([113,-22, 132,-12, 141,-17, 144,-10, 154,-26, 146,-39, 133,-32, 114,-35], GOLD)
	_continent([-173,-79, -126,-71, -82,-74, -62,-65, -39,-77, 30,-70, 66,-66,
			130,-72, 175,-78, 151,-86, -141,-86], IVORY)
	_text("THE WORLD", 0, 0.412, 0.56, 0.062, IVORY, 0.008)


func _student_art() -> void:
	# Three paper cutouts on the board above the art cupboard.
	_mount(21.944, 8.35, 1.73, Vector3.LEFT)
	_b.panel(0, -0.06, 0.002, 0.18, 0.14, IVORY)
	_b.face(Vector3(-0.15, 0.01, 0.004), Vector3(0.15, 0.01, 0.004), Vector3(0, 0.14, 0.004), BLUE)
	_b.panel(0, -0.08, 0.006, 0.057, 0.1, GREEN)
	_oval(0.15, 0.12, 0.042, 0.042, GOLD, 0.005)
	_mount(21.944, 7.68, 1.63, Vector3.LEFT)
	_b.panel(0, -0.13, 0.002, 0.52, 0.12, BLUE)
	_boat(0, 0, 0.32, IVORY, 0.004)
	_mount(21.944, 7.01, 1.73, Vector3.LEFT)
	_b.panel(0, -0.075, 0.002, 0.014, 0.15, GREEN)
	for i in 6:
		var petal := Vector2.from_angle(i * TAU / 6.0) * 0.07
		_oval(petal.x, petal.y + 0.04, 0.04, 0.04, RED, 0.004)
	_oval(0, 0.04, 0.038, 0.038, IVORY, 0.006)


func _classroom_details() -> void:
	_hall_wall()
	_wall_map()
	_student_art()
	# Inlaid linoleum changes the finish, keeping the same collision floor for the stools.
	_mount(17.66, 5.74, 0.002)
	_b.frame.basis = Basis(Vector3.RIGHT, -PI * 0.5)
	_b.panel(0, 0, 0, 8.68, 11.48, Color("4a2f26"))
	_mount(13.79, 11.42, 2.83)
	_b.box(Vector3(-0.27, -0.38, 0.035), Vector3(0.035, 1.58, 0.035), GOLD)
	for i in 13:
		_b.panel(0.205, 0.27 - 0.043 * i, 0.045, 0.91, 0.043,
				Color("ad3349") if i % 2 == 0 else IVORY)
	_b.panel(-0.067, 0.141, 0.049, 0.365, 0.301, Color("353e72"))
	for row in 9:
		for col in 6 - (row % 2):
			_b.panel(-0.217 + col * 0.06 + (row % 2) * 0.03, 0.265 - row * 0.031,
					0.053, 0.015, 0.015, IVORY)
	# Match the original red sashes around the new through-openings.
	var sash := Color("9a4845")
	for i in 3:
		var north: float = [1.525, 3.455, 5.385][i]
		var clear_w := 1.5
		_mount(21.955, north, 2.375, Vector3.LEFT)
		for side: int in [-1,1]:
			_b.box(Vector3(side*(clear_w+.06)*.5,0,0),Vector3(.06,2.07,.09),sash)
			_b.box(Vector3(0,side*1.065,0),Vector3(clear_w+.12,.06,.09),sash)
		_b.box(Vector3.ZERO,Vector3(.044,2.07,.088),sash)
		for side: int in [-1,1]:
			_b.box(Vector3(side*(clear_w+.044)*.25,.07,0),Vector3((clear_w-.044)*.5,.05,.088),sash)
			_b.box(Vector3(side * clear_w * 0.25, 0.565, 0), Vector3(0.035, 0.94, 0.086), sash)
		# Stagger the shade pulls along the window wall.
		var width := clear_w + 0.08
		var drop: float = [0.35, 0.53, 0.32][i]
		_mount(21.893, north, 3.43, Vector3.LEFT)
		_b.box(Vector3(0, 0, 0.018), Vector3(width, 0.076, 0.085), Color("563a41"))
		_b.box(Vector3(0, -0.5 * drop, 0.037), Vector3(width - 0.04, drop, .008), Color("e1be89"))
		_b.box(Vector3(0, -drop, 0.04), Vector3(width - 0.03, 0.033, 0.021), Color("9d6848"))
		_b.box(Vector3(0, -drop - 0.072, 0.041), Vector3(0.009, 0.112, 0.009), IVORY)
		_b.box(Vector3(0, -drop - 0.154, 0.042), Vector3(0.029, 0.052, 0.028), IVORY)
	# A tall print hangs in the corner between the board and the side wall:
	# a plain bust on a gold ground.
	_mount(21.68, 11.453, 1.62)
	_b.panel(0, .02, .003, .19, .46, GOLD)
	_b.panel(0, -.13, .005, .15, .16, IVORY)
	_b.panel(0, -.02, .005, .05, .1, IVORY)
	for i in 14:
		var a := Vector2.from_angle(TAU * i / 14.) * Vector2(.05, .068)
		var c := Vector2.from_angle(TAU * (i + 1) / 14.) * Vector2(.05, .068)
		_b.face(Vector3(0, .09, .006), Vector3(a.x, .09 + a.y, .006), Vector3(c.x, .09 + c.y, .006), IVORY)
	for side: int in [-1, 1]:
		_b.box(Vector3(side * .045, .335, 0), Vector3(.1, .006, .006), INK)
	# Numerals for the red clock on the side wall.
	_mount(21.951, 10.72, 2.25, Vector3.LEFT)
	for i in 12:
		var at := Vector3.UP.rotated(Vector3.FORWARD, TAU * i / 12.)
		_text(str(12 if i == 0 else i), at.x * .16, at.y * .16, .06, .045, INK, 0.)
	# Exercise books left in the rear row. Keep the front desks clear for the loose props.
	for i in [0, 2, 4, 5]:
		var col := int(i) % 3
		_mount(15.5 + 2.1 * col, 2.45 if i < 3 else 4.8, 0.68)
		_b.frame.basis = Basis(Vector3.UP, -0.125 if i == 0 else 0.14)
		var tint: Color = [GOLD, MINT, BLUE][col]
		_b.box(Vector3.UP * 0.009, Vector3(0.19, 0.018, 0.25), IVORY)
		_b.box(Vector3.UP * 0.020, Vector3(0.196, 0.004, 0.254), tint)
		_b.box(Vector3(-0.094, 0.012, 0), Vector3(0.012, 0.024, 0.255), INK)
		_b.box(Vector3(0, 0.023, -0.059), Vector3(0.11, 0.002, 0.041), IVORY)


func _lesson() -> void:
	_mount(18.0, 11.45, 1.5)
	var smudge: Color = Color("24292b")
	_b.panel(-2.02, 0.04, 0.006, 1.34, 0.94, smudge)
	_b.panel(-0.18, 0.02, 0.006, 1.92, 0.98, smudge)
	_b.panel(1.78, -0.04, 0.006, 1.72, 0.92, smudge)

	_text("TIMES TABLE", -2.02, 0.38, 1.18, 0.12, GOLD, 0.012)
	_b.panel(-2.02, 0.25, 0.012, 1.20, 0.012, IVORY)
	_text("7 x 8 = 56", -2.02, 0.09, 1.12, 0.125, IVORY, 0.012)
	_text("9 x 6 = 54", -2.02, -0.11, 1.12, 0.125, IVORY, 0.012)
	_text("12 x 12 = 144", -2.02, -0.31, 1.22, 0.125, MINT, 0.012)
	_b.panel(-1.25, 0.0, 0.012, 0.014, 1.00, IVORY)

	_text("FRACTIONS", -0.18, 0.38, 1.65, 0.165, GOLD, 0.012)
	_b.panel(-0.18, 0.22, 0.012, 1.76, 0.012, IVORY)
	_text("1/2 + 1/4 = 3/4", -0.18, -0.05, 1.88, 0.18, IVORY, 0.012)
	_text("How much is left?", -0.18, -0.36, 1.72, 0.13, MINT, 0.012)

	# Three of four equal slices, stepped proud of the slate and erased chalk patches.
	var center: Vector3 = Vector3(1.38, 0.02, 0.012)
	for i: int in 48:
		var a: Vector2 = Vector2.from_angle(float(i) * TAU / 48.0)
		var b: Vector2 = Vector2.from_angle(float(i + 1) * TAU / 48.0)
		var u: Vector3 = Vector3(a.x, a.y, 0.0)
		var v: Vector3 = Vector3(b.x, b.y, 0.0)
		if i < 36:
			_b.face(center, center + u * 0.425, center + v * 0.425, MINT if i < 24 else GOLD)
		_b.face(center + u * 0.442, center + u * 0.458, center + v * 0.458, IVORY, center + v * 0.442)
	_b.panel(1.38, 0.02, 0.017, 0.016, 0.88, IVORY)
	_b.panel(1.38 - 0.224, 0.02, 0.017, 0.432, 0.016, IVORY)
	_b.panel(1.38 + 0.224, 0.02, 0.017, 0.432, 0.016, IVORY)
	_text("?", 1.56, -0.15, 0.15, 0.16, IVORY, 0.012)

	_b.panel(2.34, 0.454, 0.012, 0.78, 0.012, GOLD)
	_b.panel(2.34, -0.254, 0.012, 0.78, 0.012, GOLD)
	_b.panel(1.956, 0.10, 0.012, 0.012, 0.696, GOLD)
	_b.panel(2.724, 0.10, 0.012, 0.012, 0.696, GOLD)
	_text("HOMEWORK", 2.34, 0.30, 0.66, 0.095, GOLD, 0.012)
	_text("READ CH. 4", 2.34, 0.10, 0.64, 0.09, IVORY, 0.012)
	_text("MAP QUIZ FRI", 2.34, -0.10, 0.66, 0.085, MINT, 0.012)


func _alphabet_strip() -> void:
	var centers: Array[float] = [15.6, 16.54, 17.48, 18.42, 19.36, 20.35]
	var groups: Array[String] = [
		"Aa Bb Cc Dd", "Ee Ff Gg Hh", "Ii Jj Kk Ll",
		"Mm Nn Oo Pp", "Qq Rr Ss Tt Uu", "Vv Ww Xx Yy Zz"
	]
	var rule: Color = Color("c48a28")
	for i: int in 6:
		var span: float = 0.82 if i < 5 else 0.78
		_mount(centers[i], 11.44, 2.47)
		_b.panel(0.0, 0.074, 0.005, span, 0.010, rule)
		_b.panel(0.0, -0.074, 0.005, span, 0.010, rule)
		_text(groups[i], 0.0, 0.0, span - 0.04, 0.108, INK, 0.007)


func _plant() -> void:
	_mount(16, 4.6, 3.02)
	_hang(4.05, 0.62, 2.78, BLUE)
	_text("SECTOR 7G", -0.33, 0, 2.95, 0.35, IVORY)
	_arrow(1.59, 0, PI / 2, 0.35, GOLD)
	# Suspended below the cross tray, over the split between the two bays.
	_mount(16, 21.8, 3.02)
	_hang(5.4, 0.64, 2.03, GREEN)
	_arrow(-2.32, 0, PI, 0.37, GOLD)
	_text("7G", -1.27, 0, 1.2, 0.42, IVORY)
	_b.panel(-0.46, 0, 0.032, 0.02, 0.44, GOLD)
	_text("MR. BURNS", 0.86, 0, 2.23, 0.27, IVORY)
	_arrow(2.33, 0, PI * 0.25, 0.36, GOLD)
	_mount(23.1, 7.3, 2.42, Vector3.RIGHT)
	_plate(1.92, 0.44, RED)
	_text("CAFETERIA CLOSED", 0, 0, 1.69, 0.18, IVORY)
	_mount(24, 29.77, 2.55)
	_plate(2.31, 0.28, RED, GOLD)
	_text("22-F     MR. BURNS' OFFICE", 0, 0, 2.0, 0.167, IVORY)
	# The backing reaches the existing sign panel. The raised face clears
	# its three decorative blocks by 6 mm inside the original frame.
	_mount(8.5, 29.95, 3.2)
	_b.box(Vector3(0, 0, 0.029), Vector3(3.44, 0.64, 0.006), BLUE)
	_b.box(Vector3(1.33, 0, 0.013), Vector3(0.55, 0.55, 0.026), INK)
	_b.box(Vector3(-1.49, 0, 0.013), Vector3(0.15, 0.55, 0.026), INK)
	_text("SECTOR", -0.57, 0, 1.96, 0.36, IVORY, 0.036)
	_text("7G", 1.03, 0, 1.03, 0.53, GOLD, 0.036)
	_controls()


func _controls() -> void:
	_mount(8, 27.1, 1.9)
	_plate(2.4, 0.17, INK, GOLD)
	_text("SECTOR 7G", -0.57, 0, 1.02, 0.1, GOLD)
	_text("DISTRICT", 0.31, 0, 0.5, 0.073, IVORY)
	_live = _indicator("ONLINE", MINT)
	_dark = _indicator("OFFLINE", Color("ff9078"))
	# Fix the labels to the 26.98 m face, outside the swept knob and
	# button outlines. The real controls still own touch and movement.
	_mount(8, 26.98, 0)
	_tag("CORE", 7.17, 1.724, 0.28)
	_tag("COOLANT", 7.62, 1.724, 0.36)
	_tag("FLOW", 7.24, 1.349, 0.27)
	_tag("BOILER", 8.2, 1.18, 0.36)
	_tag("START", 8.66, 1.367, 0.20)
	_tag("VENT", 8.90, 1.367, 0.19)
	_tag("SCRAM", 8.77, 1.7, 0.32)
	_tag("KLAXON", 8.77, 1.024, 0.36)


func _tag(words: String, east: float, height: float, width: float) -> void:
	_b.box(Vector3(east - 8, height, 0.005), Vector3(width, 0.076, 0.01), INK)
	_text(words, east - 8, height, width - 0.023, 0.045, IVORY, 0.013)


func _indicator(words: String, tint: Color) -> MeshInstance3D:
	var indicator := Batch.new()
	indicator.frame = _b.frame
	indicator.box(Vector3(0.68, 0, 0.036), Vector3(0.068, 0.068, 0.018), tint)
	indicator.lettering(words, Vector3(0.936, 0, 0.032), 0.345, 0.068, tint)
	indicator.bake(self, "District " + words, _paint, 35)
	return get_child(get_child_count() - 1) as MeshInstance3D


func _power(block: String, powered: bool) -> void:
	if block == _district:
		_live.visible = powered
		_dark.visible = not powered
