# Interior enamel signs and chalk. Distances follow the room specs, measured
# east, north and up from each lot's inside southwest floor corner.
#
# The static functions at the end are flat shapes with soft corners, things made of card, and handwriting in chalk.
# The music room and the film's lesson (town/opening) draw with them too.
extends Node3D

const Fittings := preload("res://town/exteriors/fittings.gd")
const Growth := preload("res://town/flora/growth.gd")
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
const WALNUT := Color("6e4726")
const STEEL := Color("aeb4bf")
const PAGES := Color("efe0bf")
const SLATE := Color("15181a")      # the room's own, whose edge shows round the chalk
# What each colour is painted on (docs/materials.md): enamel signs first, then paper, books and the classroom's things.
# Chalk, and what is painted on a wall or a floor, stays plain.
const MADE := {BLUE: "enamel", GREEN: "enamel", RED: "enamel", INK: "painted_metal", GOLD: "painted_metal",
		IVORY: "painted_metal", MINT: "painted_metal", STEEL: "steel"}
const MADE_FLOOR := {Color("dca872"): "lino", Color("a66e3e"): "lino", Color("a5485c"): "lino", GOLD: "lino",
		Color("4a2f26"): "lino"}
const MADE_PAPER := {IVORY: "paper", INK: "paper", GOLD: "paper", BLUE: "paper", GREEN: "paper", RED: "paper", MINT: "paper",
		RIVER: "paper", Color("b6d6e4"): "paper", Color("e5a2b4"): "paper", Color("f5efe0"): "paper", Color("94cab7"): "paper",
		Color("e06754"): "paper", Color("f2d45c"): "paper", Color("4fa35a"): "paper", Color("8e63b8"): "paper",
		Color("ffe396"): "paper", Color("ffad81"): "paper", Color("78c1df"): "paper", Color("89bd53"): "paper",
		CORK: "cork", WALNUT: "oak", STEEL: "steel"}
const MADE_FRAMED := {IVORY: "paper", GOLD: "painted_wood", RED: "linen"}
const SPINES: Array[Color] = [Color("bb3647"), Color("49759d"), Color("f2d45c"), Color("4fa35a"),
		IVORY, Color("e06754"), Color("4f8c94"), Color("8e63b8")]
const MADE_BOOKS := {Color("bb3647"): "leather", Color("49759d"): "leather", Color("f2d45c"): "leather", Color("4fa35a"): "leather",
		IVORY: "leather", Color("e06754"): "leather", Color("4f8c94"): "leather", Color("8e63b8"): "leather",
		GOLD: "brass", GREEN: "leather", PAGES: "paper"}    # and the green pad on the desk
const MADE_CREST := {GOLD: "painted_wood", BLUE: "painted_wood", IVORY: "painted_wood", MINT: "painted_wood", INK: "painted_wood"}
const MADE_BEANS := {Color("e7b474"): "pine", Color("4fa35a"): "leaf", IVORY: "paper"}
const MADE_FLAG := {GOLD: "brass", Color("ad3349"): "linen", IVORY: "linen", Color("353e72"): "linen"}
const MADE_WINDOW := {Color("9a4845"): "painted_wood", Color("563a41"): "painted_wood", Color("e1be89"): "linen",
		Color("9d6848"): "oak", IVORY: "plastic", GOLD: "brass"}
const MADE_PIN := {RED: "plastic", BLUE: "plastic", Color("233779"): "plastic"}      # the last one is the music room's
const MADE_SLATE := {SLATE: "slate"}
# A picture frame from the wall over its round back to the paper: (how far in from its edge, how far off the wall).
const MOULDED := [Vector2(0, 0), Vector2(0, .019), Vector2(.002, .0245), Vector2(.0065, .0275), Vector2(.0110, .0262),
		Vector2(.0130, .0225), Vector2(.0160, .0215), Vector2(.0180, .0190), Vector2(.0180, .0105)]
# How a teacher writes with chalk. Each letter is a few lines: a column from a to i, then a row from 0 at the top to 8 on
# the line. The chalk turns a corner at a capital and runs on smoothly through a small letter. A gap lifts it.
const HAND := {
	"A": "A8E0I8 B5H5", "B": "A8A0f0h2f4A4 E4i6f8A8", "C": "I2g0c0a2a6c8g8I6", "D": "A0A8e8i5i3e0A0", "E": "I0A0A8I8 A4G4",
	"F": "I0A0A8 A4G4", "H": "A0A8 I0I8 A4I4", "I": "C0G0 E0E8 C8G8", "K": "A0A8 H0A5 C3I8", "L": "A0A8H8", "M": "A8B0E6H0I8",
	"N": "A8A0I8I0", "O": "d0g0i2i6g8c8a6a2d0", "P": "A8A0f0i2f4A4", "Q": "d0g0i2i6g8c8a6a2d0 F6I9", "R": "A8A0f0h2f4A4 D4I8",
	"S": "H1e0a2c4g4i6e8A7", "T": "A0I0 E0E8", "U": "A0a5c8g8i5I0", "V": "A0E8I0", "W": "A0C8E3G8I0", "Y": "A0E4I0 E4E8",
	"Z": "A0I0A8I8", "1": "B2D0D8", "2": "A2c0f0h2f5A8H8", "3": "A1d0g2e4C4 D4h6d8A7", "4": "F0A5I5 F0F8", "5": "H0B0A4d3h5h6d8A7",
	"6": "G0b3a5a6d8h6d4A6", "7": "A0H0C8", "8": "d4a2d0h2d4a6d8h6d4", "9": "H3e5a3d0h2h3g6D8", "x": "A4G8 G4A8", "=": "A4H4 A6H6",
	"+": "D2D7 A5G5", "/": "G0A8", "?": "A2c0f0h2f4D5D6 D8D8", ".": "E8E8", "o": "c3e3g5g6e8c8a6a5c3", "w": "A3B8D4F8G3",
	"m": "A3A8 A5c3e5E8 E5g3i5I8", "u": "A3a6c8e8g6G3 G3G8", "c": "G4d3a5a6d8G7", "h": "A0A8 A5c3e3g5G8", "i": "A3A8 A1A1",
	"s": "E4c3a4c5e6e7c8A7", "l": "A0a7B8", "e": "A5G5f4d3a5a6d8G7", "f": "E0c0b2B8 A3E3", "t": "B1b7c8E8 A3E3"}
# The children of the cubby corridor, from its east end, and the colours of
# the bays from its west end, as in the school's spec.
const CHILDREN: Array[String] = ["ADA", "BEA", "CORA", "DEV", "ELSIE", "FINN", "GUS", "HANA", "IVO", "KIT", "LUZ", "PIA"]
const BAYS: Array[Color] = [Color("e06754"), Color("f2d45c"), Color("4fa35a"), Color("4fa6dc"), Color("8e63b8"), Color("94cab7")]

var _paint := StandardMaterial3D.new()
var _b: Fittings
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
		_b = Fittings.new()
		_b.made = MADE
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


func _text(words: String, x: float, y: float, width: float, h: float, color: Color, z := 0.0285) -> void:
	_b.lettering(words, Vector3(x, y, z), width, h, color)


# An enamelled sheet in a rolled frame, with a line round it and a screw at each end. A big sign has a stouter frame than
# a small one. `free`: it hangs in the open, so its back is a pressed pan and not a hole.
func _plate(w: float, h: float, face: Color, rim := INK, free := false) -> void:
	var k := clampf(minf(w * 0.5, h) / 0.29, 0.5, 1.5)
	var stops := [rim, Vector2(0, 0), Vector2(0, .0165), Vector2(-.0025 * k, .0215), Vector2(-.007 * k, .0238),
			Vector2(-.012 * k, .0228), Vector2(-.0155 * k, .0198), face, Vector2(-.0165 * k, .0198), Vector2(-.0215 * k, .0232),
			Vector2(-.028 * k, .0252), Vector2(-.037 * k, .0262), Vector2(-INF, .0265)]
	if free:
		stops = [face.darkened(.2), Vector2(-INF, .0060), Vector2(-.024 * k, .0060), rim, Vector2(-.020 * k, .0055),
				Vector2(-.016 * k, .0010), Vector2(-.010 * k, -.0010), Vector2(-.004 * k, .0002), Vector2(0, .0045)] + stops.slice(2)
	_b.casing(Rect2(-w / 2, -h / 2, w, h), stops, minf(.036 * k, h * .3))
	if h < 0.2:
		return
	if rim == INK:
		var inner := Vector2(w, h) - Vector2.ONE * .076 * k
		_b.casing(Rect2(-inner / 2, inner), [IVORY, Vector2(.0045 * k, .0272), Vector2(0, .0272)], .013 * k)
	for side: float in [-1.0, 1.0]:
		screw(_b, Vector3(side * (w / 2 - .0358 * k), 0, .0262), .0078 * k, .5 + side)


func _arrow(x: float, y: float, angle: float, size: float, color: Color) -> void:
	var line := rounded([Vector3(-.50, -.135, .05), Vector3(.17, -.135, .025), Vector3(.12, -.48, .075), Vector3(.635, 0, .075),
			Vector3(.12, .48, .075), Vector3(.17, .135, .025), Vector3(-.50, .135, .05)], 0)
	flat(_b, Transform2D(angle, Vector2(x, y)) * (Transform2D().scaled(Vector2.ONE * size) * line), .0285, color)


# A sign on two rods. Each ends in a cap under the ceiling, and in a strap that is bolted over the edge of the sign.
func _hang(w: float, h: float, rise: float, face: Color) -> void:
	_plate(w, h, face, INK, true)
	var top := h * 0.5
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * w * 0.36, top, 0.0115)
		var drop := rise - top
		var rod := [INK, Vector2(0, .010), Vector2(.0165, .010), Vector2(.0165, .024), Vector2(.0135, .029), Vector2(.0095, .032)]
		if drop > 1.0:       # a long rod has a nut in it, to hang the sign level
			rod.append_array([Vector2(.0095, .30), Vector2(.0165, .305), Vector2(.0165, .385), Vector2(.0095, .39)])
		rod.append_array([Vector2(.0095, drop - .034), Vector2(.0165, drop - .030), Vector2(.020, drop - .016),
				Vector2(.040, drop - .011), Vector2(.044, drop - .006), Vector2(.044, drop)])
		_b.turn(foot, Vector3.UP, rod, 14)
		_b.edge = .003
		_b.box(foot + Vector3.DOWN * .016, Vector3(.044, .056, .036), INK)
		_b.edge = 0.0
		for out: float in [-1.0, 1.0]:
			var saved := _b.frame
			_b.frame = saved * Transform3D(Basis(Vector3.UP, PI * .5 * (1 - out)), foot + Vector3(0, -.018, out * .018))
			screw(_b, Vector3.ZERO, .0095, side + out * .4)
			_b.frame = saved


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
	_mount(13.96, 11.61, 2.60, Vector3.FORWARD)
	_plate(1.18, 0.29, BLUE)
	_text("GRADE 4", 0.0, 0.0, 0.9, 0.16, IVORY)
	_mount(11.0, 0.88, 2.89)
	_hang(3.45, 0.47, 1.11, GREEN)
	_arrow(-1.47, 0.0, PI, 0.25, GOLD)
	_text("OFFICE", -0.72, 0.0, 1.04, 0.19, IVORY)
	stroke(_b, [Vector2(0, -.135), Vector2(0, .135)], .016, .0285, IVORY)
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
	_room_sign("GRADE 4 + CUBBIES", 2.05, Color("5fb7bd"))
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
	_b.made = MADE_FLOOR
	_mount(east, north, 0.002)
	_b.frame.basis = Basis(Vector3.RIGHT, -PI * 0.5)
	_b.panel(0, 0, 0, w, d, face)
	for side: float in [-1.0, 1.0]:
		_b.panel(0, side * (d * 0.5 - 0.2), 0.001, w - 0.37, 0.03, line)
		_b.panel(side * (w * 0.5 - 0.2), 0, 0.001, 0.03, d - 0.43, line)
	_b.made = MADE


func _room_sign(words: String, w: float, tint: Color) -> void:
	_plate(w, 0.29, BLUE)
	_boat(0.2 - w * 0.5, -0.02, 0.23, tint)
	_text(words, 0.125, 0.0, w - 0.45, 0.135, IVORY)


# A folded paper boat: a sail and a hull, each with a light and a dark half, and one even line of ink round them all.
func _boat(x: float, y: float, w: float, tint: Color, z := 0.0275) -> void:
	var lay := Transform2D(0.0, Vector2.ONE * w, 0.0, Vector2(x, y - .08 * w))
	flat(_b, lay * rounded(Array(grown(PackedVector2Array([Vector2(-.29, -.2), Vector2(.29, -.2), Vector2(.5, .1), Vector2(.203, .088),
			Vector2(0, .47), Vector2(-.203, .088), Vector2(-.5, .1)]), .038)), .034), z, INK)
	for part: Array in [[tint.lightened(.45), Vector2(-.21, .08), Vector2(0, .08), Vector2(0, .47)],
			[tint, Vector2(0, .08), Vector2(.21, .08), Vector2(0, .47)],
			[tint.lightened(.3), Vector2(-.5, .1), Vector2(-.29, -.2), Vector2(.07, -.2), Vector2(0, .08)],
			[tint.darkened(.16), Vector2(0, .08), Vector2(.07, -.2), Vector2(.29, -.2), Vector2(.5, .1)]]:
		flat(_b, lay * PackedVector2Array(part.slice(1)), z + .0012, part[0])


# A paper notice, a little crooked, with a line of text to each row. The pin holds it at the top and a corner comes away
# from the wall.
func _card(x: float, y: float, turn: float, w: float, h: float, tint: Color, words: Array, held := RED) -> void:
	var saved := _b.frame
	_b.frame = saved * Transform3D(Basis(Vector3.BACK, turn), Vector3(x, y, 0))
	var first := _b._points.size()
	_paper(w, h, tint)
	var step := (h - 0.05) / words.size()
	for i in words.size():
		_text(words[i], 0, h * 0.5 - 0.035 - step * (i + 0.5), w - 0.05, step * 0.62, INK, 0.0026)
	_curl(first, Vector2(w * (.3 if turn > 0 else -.3), -h * .5), .016)
	pin(_b, Vector3(0, h * 0.5 - 0.018, .0012), held)
	_b.frame = saved


# A sheet of paper with a thickness, and with enough corners to bend.
func _paper(w: float, h: float, tint: Color, thick := .0014) -> void:
	var across := maxi(3, ceili(w / .06))
	var rows := maxi(3, ceili(h / .06))
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for j in rows + 3:
		var y := (clampi(j - 1, 0, rows) / float(rows) - .5) * h
		var rim := j in [0, rows + 2]
		var ring := PackedVector3Array()
		for i in across + 3:
			ring.push_back(Vector3((clampi(i - 1, 0, across) / float(across) - .5) * w, y, thick * .5 if rim else thick))
		for side: float in [.5, .5, -.5, -.5]:
			ring.push_back(Vector3(side * w, y, thick * .5 if rim else .0002))
		rings.push_back(ring)
		tints.push_back(tint)
	_b.skin(rings, tints, Vector3.UP)


# Paper bends: everything drawn since `first` comes away from the wall towards this corner. `from`: how much of the way
# there it stays flat.
func _curl(first: int, corner: Vector2, lift: float, from := 0.0) -> void:
	var home := _b.frame.affine_inverse()
	var reach := corner.length()
	var way := corner / reach
	var lean := _b.frame.basis * Vector3(way.x, way.y, 0)
	for i in range(first, _b._points.size()):
		var p := home * _b._points[i]
		var t := maxf((Vector2(p.x, p.y).dot(way) / reach - from) / (1.0 - from), 0.0)
		p.z += lift * t * t
		_b._points[i] = _b.frame * p
		_b._normals[i] = (_b._normals[i] - lean * (2.0 * lift * t / reach / (1.0 - from))).normalized()


# A picture or a list in a wooden frame. What is drawn on its paper lies at .012 and above. `k`: how stout the wood is.
func _framed(w: float, h: float, paper: Color, wood: Color, k := 1.0) -> void:
	mitred(_b, Vector2(w, h), MOULDED.map(func(p: Vector2) -> Vector2: return Vector2(p.x * k, p.y * k if p.y > .0105 else p.y)), wood)
	_b.panel(0, 0, .011, w - .03, h - .03, paper)


# A pleated rosette with two ends of ribbon.
func _rosette(at: Vector2) -> void:
	for side: float in [-1.0, 1.0]:
		var lay := Transform2D(side * .26, at)
		cut(_b, lay * PackedVector2Array([Vector2(-.0105, -.066), Vector2(0, -.057), Vector2(.0105, -.066), Vector2(.0105, 0), Vector2(-.0105, 0)]),
				.0112, .0128 + .001 * side, .0004, RED.darkened(.12 if side < 0 else .22))
	var frill := PackedVector2Array()
	for i in 72:
		var a := TAU * i / 72
		frill.push_back(at + Vector2.from_angle(a) * (.0305 + .0016 * cos(18 * a)))
	cut(_b, frill, .0112, .0185, .004, RED)
	_b.turn(Vector3(at.x, at.y, .0185), Vector3.BACK, [RED.lightened(.12), Vector2(.0215, 0), Vector2(.0205, .0014), Vector2(.0165, .0014),
			GOLD, Vector2(.0155, .0014), Vector2(.0150, .0034), Vector2(.0125, .0044), Vector2(0, .0048)], 28)


# A bound book with its foot at the origin and its round back to the front. The pages are a little lower than the boards.
# `gilt` is what the bands are made of, and `kind` where they are.
func _book(wide: float, tall: float, tint: Color, gilt: Color, kind: int) -> Fittings:
	var b := Fittings.new()
	b.made = MADE_BOOKS
	var half := wide * .5
	var bulge := minf(.012, half * .66)
	# Seen from above, with the wall at the top.
	var line := PackedVector2Array([Vector2(half, .1), Vector2(half, .1), Vector2(-half, .1), Vector2(-half, .1)])
	for i in 7:
		var a := PI * i / 6
		line.push_back(Vector2(-half * cos(a), bulge - .1 - bulge * sin(a)))
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for stop: Array in [[0.0, 0.0, tint], [tall - .0016, 0.0, tint], [tall, .0012, tint], [tall, .0028, tint], [tall - .0045, .0028, PAGES],
			[tall - .0045, INF, PAGES]]:
		var ring := PackedVector3Array()
		for p in line if stop[1] == INF else grown(line, -stop[1]):
			ring.push_back(Vector3(0.0 if stop[1] == INF else p.x, stop[0], -p.y))
		rings.push_back(ring)
		tints.push_back(stop[2])
	b.skin(rings, tints, Vector3.UP)
	var bands := [[.78, .012, gilt, .0005]]      # how high up, how wide, what of, and how far it stands out
	match kind % 5:
		0:
			bands.append_array([[.72, .004, gilt, .0005], [.16, .004, gilt, .0005], [.12, .004, gilt, .0005]])
		1:
			bands.append_array([[.60, .042, tint.darkened(.55), .0004], [.60 + .026 / tall, .003, gilt, .0005], [.60 - .026 / tall, .003, gilt, .0005]])
		2:
			for at: float in [.22, .40, .58]:
				bands.append([at, .008, tint.darkened(.16), .0022])
		3:
			bands.append([.13, .012, gilt, .0005])
		4:
			bands.append_array([[.34, .05, tint.lightened(.32), .0004], [.34, .003, gilt, .0006]])
	for band: Array in bands:
		var first := b._points.size()
		for i in 7:
			var a := PI * i / 6
			var out := Vector3(-cos(a) * bulge, 0, sin(a) * half).normalized()
			for side: float in [-.5, .5]:
				b._points.push_back(Vector3(-half * cos(a), band[0] * tall + side * band[1], .1 - bulge + bulge * sin(a)) + out * band[3])
				b._normals.push_back(out)
				b._colors.push_back(band[2])
			if i > 0:
				b._triangle(first + 2 * i - 2, first + 2 * i, first + 2 * i + 1)
				b._triangle(first + 2 * i - 2, first + 2 * i + 1, first + 2 * i - 1)
		b._piece(first, Vector3.UP, true)
	return b


func _oval(x: float, y: float, rx: float, ry: float, tint: Color, z: float, from := 0.0, to := TAU) -> void:
	var steps := clampi(roundi(160.0 * sqrt(maxf(rx, ry)) * (to - from) / TAU), 12, 72)
	var line := PackedVector2Array()
	for i in steps + int(to - from < 6.28):
		line.push_back(Vector2(x, y) + Vector2.from_angle(lerpf(from, to, float(i) / steps)) * Vector2(rx, ry))
	flat(_b, line, z, tint)


# A winding band of water, `bed` giving its lower and upper edge at each x. The steps are short where it starts and ends.
func _water(x0: float, x1: float, tint: Color, z: float, bed: Callable) -> void:
	var xs := []
	for near: float in [0.0, .003, .01, .022, .04]:
		xs.append_array([x0 + near, x1 - near])
	var steps := ceili((x1 - x0 - .12) / 0.05)
	for i in steps + 1:
		xs.append(lerpf(x0 + .06, x1 - .06, float(i) / steps))
	xs.sort()
	var first := _b._points.size()
	for x: float in xs:
		var at: Vector2 = bed.call(x)
		for y: float in [at.x, at.y]:
			_b._points.push_back(_b.frame * Vector3(x, y, z))
			_b._normals.push_back(_b.frame.basis.z)
			_b._colors.push_back(tint)
	for i in range(first, _b._points.size() - 2, 2):
		_b._triangle(i, i + 2, i + 3)
		_b._triangle(i, i + 3, i + 1)
	if _b.made:
		_b._piece(first, Vector3.RIGHT, true)


# Paper lying on a desk, turned a little. `sheets`: how many lie on top of each other, not quite square.
func _sheet(east: float, north: float, height: float, turn: float, w: float, d: float, tint := IVORY, sheets := 1) -> void:
	for i in sheets:
		_mount(east, north, height + .005 * i)
		_b.frame.basis = Basis(Vector3.UP, turn + .035 * sin(i * 2.4)) * Basis(Vector3.RIGHT, -PI * 0.5)
		_b.frame = _b.frame.translated_local(Vector3(.0022 * sin(i * 1.9), .0022 * cos(i * 1.3), 0))
		if i < sheets - 1:
			_b.casing(Rect2(-w / 2, -d / 2, w, d), [tint, Vector2(0, .0003), Vector2(0, .0045), Vector2(-.0006, .005), Vector2(-INF, .005)])
	var first := _b._points.size()
	_paper(w, d, tint)
	for i in 4:
		var half := w * (.25 if i == 3 else .36)
		var y := d * (.24 - .17 * i)
		stroke(_b, [Vector2(-w * .36, y), Vector2(-w * .36 + half, y), Vector2(-w * .36 + 2 * half, y)], .005, .0022, Color("607b98"))
	if sheets == 1:       # a pile lies flat, because something is on it
		_curl(first, Vector2(w * .5, d * .4), .011)


func _office_notices() -> void:
	_mount(6.8, 3.992, 1.94)
	_plate(0.46, 0.1, BLUE)
	_text("STAFF POST", 0, 0, 0.36, 0.045, IVORY)
	_b.made = MADE_PAPER
	for i in 12:   # post in the pigeonholes, and a few with none
		for j in [2, 0, 1, 3, 1, 2, 0, 2, 1, 0, 3, 1][i]:
			_mount(6.5 + 0.15 * (i % 4) + 0.03 + 0.032 * j, 3.88, 1.247 + 0.2 * int(i / 4.0) + 0.065)
			_envelope(0.12 - 0.012 * j, 0.007 + 0.004 * (j % 2), [IVORY, GOLD, Color("b6d6e4")][(i + j) % 3], j)
	_mount(7.42, 3.992, 1.7)
	_card(0, 0, 0.035, 0.32, 0.21, GOLD, ["FILES, A TO Z", "BISCUITS ARE", "UNDER B"], BLUE)
	_mount(7.12, 0.008, 1.66, Vector3.FORWARD)
	_framed(0.46, 0.54, IVORY, WALNUT)
	flat(_b, rounded([Vector2(-.205, .134), Vector2(.205, .134), Vector2(.205, .248), Vector2(-.205, .248)], .012), .0124, BLUE)
	_text("THIS TERM", 0, 0.19, 0.34, 0.06, IVORY, .0136)
	for i in 20:
		var x := 0.08 * (i % 5 - 2)
		var y := 0.075 - 0.085 * int(i / 5.0)
		flat(_b, Transform2D(0.0, Vector2(x, y)) * Fittings.plate(Vector2(.069, .073), .011, 4), .0124,
				[Color("b6d6e4"), IVORY.darkened(0.1)][i % 2])
		if i in [3, 9, 16]:
			_oval(x, y, 0.024, 0.024, RED, 0.0136)
	_boat(0, -0.18, 0.062, GOLD, 0.0136)
	# The hatch's chime, the announcement set and the copier say what they are for.
	_mount(8.945, 0.735, 1.1645, Vector3.RIGHT)
	_text("PLEASE RING", 0, 0, 0.2, 0.016, IVORY, 0.001)
	_mount(6.42, 0.323, 0.8225, Vector3.FORWARD)
	_text("CHIME, THEN TALK", 0, 0, 0.21, 0.028, INK, 0.001)
	_sheet(5.8, 0.24, 0.78, 0.12, 0.2, 0.28, IVORY, 7)
	_sheet(5.81, 0.23, 0.8115, -0.1, 0.2, 0.28, Color("8e63b8").lightened(0.65))
	_sheet(7.98, 1.42, 0.76, 1.45, 0.2, 0.28)
	_sheet(8.04, 1.17, 0.7605, 1.75, 0.16, 0.22, IVORY.darkened(0.1))
	_b.made = MADE


# A letter that stands on its edge and leans: two leaves, the rear one a little smaller.
func _envelope(tall: float, thick: float, tint: Color, turn: int) -> void:
	_b.frame.basis = Basis(Vector3.BACK, -0.13) * Basis(Vector3.UP, PI * 0.5)
	for i in 2:
		var low := thick * .5 * (i - 1)
		var high := low + thick * .5 - .0007
		_b.casing(Rect2(.007 * i - .075, -tall / 2, .15 - .007 * i, tall - (.007 + .004 * turn) * i), [tint.darkened(.1 * i),
				Vector2(-INF, low), Vector2(-.001, low), Vector2(0, low + .0009), Vector2(0, high - .0009), Vector2(-.001, high),
				Vector2(-INF, high)], .006)


# A sight test for people who can't read yet, and a mast to be measured by.
func _health_corner() -> void:
	_mount(3.86, 1.08, 2.68, Vector3.RIGHT)
	_room_sign("HEALTH", 1.02, MINT)
	_b.made = MADE_PAPER
	_mount(3.86, 1.56, 1.68, Vector3.RIGHT)
	_framed(0.52, 0.86, IVORY, WALNUT)
	_text("WHICH WAY IS IT SAILING?", 0, 0.375, 0.43, 0.03, INK, .0124)
	var y := 0.225
	for row in 5:
		var s := 0.2 * pow(0.72, row)
		for i in row + 1:
			var way := 1.0 if (i * 3 + row * 2) % 5 < 3 else -1.0
			var lay := Transform2D(Vector2(way * s, 0), Vector2(0, s), Vector2((i - row * 0.5) * s * 1.3, y))
			# The hull, and two sails with the wind in them.
			for shape: Array in [[Vector3(-.42, -.12, .03), Vector3(-.27, -.36, .10), Vector3(.30, -.36, .12), Vector3(.52, -.08, .03)],
					[Vector3(-.42, -.045, .03), Vector3(.04, -.045, .02), Vector3(.04, .51, .02), Vector3(-.23, .26, .5)],
					[Vector3(.10, -.045, .02), Vector3(.36, -.045, .03), Vector3(.275, .19, .4), Vector3(.10, .36, .02)]]:
				flat(_b, lay * rounded(shape, 0), .0124, INK)
		y -= s * 0.94
	# A few steps back, facing the chart: the soles of two shoes.
	_b.made = {}
	_mount(6.2, 1.56, 0.004)
	_b.frame.basis = Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -PI * 0.5)
	for side: float in [-1.0, 1.0]:
		var lay := Transform2D(Vector2(side, 0), Vector2(0, 1), Vector2(side * .1, 0))
		flat(_b, lay * rounded([Vector3(-.030, -.036, .012), Vector3(.026, -.036, .012), Vector3(.056, .058, .05), Vector3(.034, .140, .05),
				Vector3(-.026, .140, .04), Vector3(-.050, .070, .06)], 0), .001, BLUE)
		flat(_b, lay * rounded([Vector3(-.036, -.145, .034), Vector3(.032, -.145, .034), Vector3(.032, -.056, .010),
				Vector3(-.036, -.056, .010)], 0), .001, BLUE)
	_text("STAND HERE", 0, -0.24, 0.42, 0.06, BLUE, 0.001)
	_b.made = MADE_PAPER
	for i in 2:   # inside the first aid cupboard
		_mount(3.8805, 2.33, [1.66, 1.42][i], Vector3.RIGHT)
		cut(_b, Fittings.plate(Vector2(.26, .05), .008), 0, .0016, .0006, [GOLD, Color("b6d6e4")][i])
		_text(["PLASTERS", "ICE PACK (MELTED)"][i], 0, 0, 0.22, 0.024, INK, 0.0025)
	# The board stands on the skirting. Its mast grows out of the boat's deck and wears a ball.
	_mount(3.86, 3.885, 1.42, Vector3.RIGHT)
	cut(_b, rounded([Vector3(-.095, -.68, .012), Vector3(.095, -.68, .012), Vector3(.095, .68, .055), Vector3(-.095, .68, .055)], 0),
			0, .009, .003, IVORY)
	for i in 13:
		var tall := 0.8 + 0.1 * i
		var long := 0.03 if i % 2 == 0 else 0.0175
		stroke(_b, [Vector2(.021 - long, tall - 1.42), Vector2(.021 + long, tall - 1.42)], .007, .0102, INK)
		if i % 2 == 0:
			_text("%.1f" % tall, -0.052, tall - 1.42, 0.06, 0.036, INK, 0.0102)
	_b.turn(Vector3(.030, -.60, .0085), Vector3.UP, [Color("a66e3e"), Vector2(.0085, 0), Vector2(.0085, .6), Vector2(.0055, 1.232),
			GOLD, Vector2(.0055, 1.232), Vector2(.0095, 1.236), Vector2(.0125, 1.243), Vector2(.0125, 1.249), Vector2(.0090, 1.257),
			Vector2(0, 1.260)], 14)
	_boat(0.03, -0.62, 0.12, GOLD, 0.0185)
	for at: float in [-.663, .638]:
		screw(_b, Vector3(-.055, at, .0088), .006, at)
	_b.made = MADE


# Books, a chart of the race the school is proud of, and the desk's labels.
func _principal_study() -> void:
	var set_sizes := [6, 1, 2, 1, 1, 9, 1, 3, 1, 1, 4, 1, 1, 2]
	_b.made = MADE_BOOKS
	var n := 0      # which set of matching volumes, and how many of it are left
	var left := 6
	var book: Fittings
	for row: Array in [[0.12, 0.24, 1.33], [0.12, 1.37, 2.46], [0.5, 0.24, 1.1], [0.5, 1.37, 2.46], [0.88, 0.24, 1.33], [0.88, 1.37, 2.04],
			[1.26, 0.56, 1.33], [1.26, 1.37, 2.1], [1.63, 0.24, 0.94], [1.63, 1.7, 2.46]]:
		var x: float = row[1] + 0.006
		while true:
			var wide := 0.034 + 0.007 * ((n * 7) % 5)
			if x + wide > row[2] - 0.004:
				break
			if book == null:
				var tint := SPINES[(n * 5) % SPINES.size()]
				book = _book(wide - 0.0022, 0.205 + 0.013 * ((n * 5) % 7), tint, GOLD if tint != SPINES[2] else INK, n)
			_mount(x + wide * 0.5, 3.83 - 0.008 * ((n * 3) % 4), row[0])
			book.stamp(_b)
			x += wide
			left -= 1
			if left == 0:
				n += 1
				left = set_sizes[n % set_sizes.size()]
				book = null
	# The school's arms, turned and carved out of wood: a boat behind a wave, and a ribbon that folds back at its ends.
	_b.made = MADE_CREST
	_mount(1.35, 3.992, 2.56)
	_b.turn(Vector3.ZERO, Vector3.BACK, [GOLD, Vector2(.280, 0), Vector2(.280, .010), Vector2(.2775, .0155), Vector2(.2715, .0185),
			Vector2(.2655, .0175), Vector2(.2620, .0140), Vector2(.2590, .0125), Vector2(.2560, .0110), BLUE, Vector2(.2560, .0100),
			Vector2(0, .0100)], 72)
	_boat(0, 0.05, 0.33, IVORY, 0.0125)
	var sea := PackedVector2Array()
	for i in 33:
		sea.push_back(Vector2.from_angle(lerpf(PI + .165, TAU - .165, i / 32.0)) * .2555)
	for i in 41:
		var x := lerpf(.246, -.246, i / 40.0)
		sea.push_back(Vector2(x, -.035 + .012 * sin(x * 42.0)))
	cut(_b, sea, .010, .0185, .003, MINT)
	var foam := PackedVector2Array()
	for i in 31:
		var x := lerpf(-.205, .205, i / 30.0)
		foam.push_back(Vector2(x, -.072 + .012 * sin(x * 42.0)))
	stroke(_b, foam, .007, .0197, MINT.lightened(.5))
	for side: float in [-1.0, 1.0]:
		var lay := Transform2D(Vector2(side, 0), Vector2(0, 1), Vector2.ZERO)
		cut(_b, lay * rounded([Vector2(.205, -.272), Vector2(.318, -.272), Vector2(.296, -.224), Vector2(.318, -.176), Vector2(.205, -.176)],
				.003), 0, .021, .002, IVORY.darkened(.14))
		flat(_b, lay * PackedVector2Array([Vector2(.212, -.272), Vector2(.250, -.2485), Vector2(.250, -.2), Vector2(.212, -.2)]), .0222,
				IVORY.darkened(.45))
	_b.casing(Rect2(-.25, -.249, .50, .098), [IVORY, Vector2(0, .010), Vector2(0, .0275), Vector2(-.0015, .0310), Vector2(-.0045, .0325),
			Vector2(-INF, .0325)], .003)
	_text("STAY AFLOAT", 0, -0.2, 0.44, 0.06, RED, 0.0340)
	# The course, from the pump to the pond.
	_b.made = MADE_PAPER
	_mount(0.008, 1.5, 1.86, Vector3.RIGHT)
	_framed(1.62, 1.0, Color("f5efe0"), WALNUT, 1.4)
	_text("THE GREAT PAPER BOAT RACE", 0, 0.4, 1.3, 0.085, RED, .0124)
	for hill: Array in [[-0.55, 0.05, 0.2, 0.09], [0.16, 0.16, 0.24, 0.08], [0.3, -0.31, 0.26, 0.07], [-0.33, -0.33, 0.2, 0.06]]:
		_oval(hill[0], hill[1], hill[2], hill[3], Color("94cab7"), .0121)
		_oval(hill[0] - .1 * hill[2], hill[1] + .2 * hill[3], hill[2] * .76, hill[3] * .64, Color("94cab7").lightened(.3), .0125)
	var course := func(x: float) -> float: return -0.08 + 0.2 * sin(x * 5.2 + 0.4) * (1.0 - 0.35 * absf(x))
	_oval(-0.71, course.call(-0.72), 0.05, 0.045, RIVER, .0131)
	_water(-0.72, 0.62, RIVER, .0131, func(x: float) -> Vector2: return Vector2(course.call(x) - 0.045, course.call(x) + 0.045))
	_oval(0.65, course.call(0.62) - 0.01, 0.12, 0.1, RIVER, .0131)
	for side: float in [-.022, .020]:
		_water(-0.7, 0.60, Color("b6d6e4"), .0136, func(x: float) -> Vector2:
			var y: float = course.call(x) + side + .006 * sin(x * 21.0 + side * 90.0)
			return Vector2(y - .0035, y + .0035))
	for i in 5:
		var x: float = [-0.6, -0.3, -0.02, 0.21, 0.5][i]
		_boat(x, course.call(x) + 0.035, 0.13, BAYS[i], .0143)
	_text("PUMP", -0.68, -0.25, 0.16, 0.045, INK, .0124)
	_text("POND", 0.67, course.call(0.62) - 0.165, 0.16, 0.045, INK, .0124)
	_b.made = MADE_FRAMED
	for i in 2:
		_mount(3.74, [0.92, 1.72][i], [1.72, 1.84][i], Vector3.LEFT)
		_framed(0.56, 0.42, IVORY, GOLD, 1.25)
		for row in 3:
			_text([["BEST KEPT POND", "SECOND PLACE", "OF TWO"], ["QUIETEST CORRIDOR", "FIRST PLACE", "TUESDAYS ONLY"]][i][row],
					0, 0.11 - 0.105 * row, [0.44, 0.3, 0.26][row], 0.05, RED if row == 1 else INK, .0124)
		_rosette(Vector2(.196, -.108))
	_mount(1.69, 1.63, 0.7935)
	_text("PRINCIPAL", 0, 0, 0.32, 0.032, GOLD, 0.001)
	_mount(2.26, 2.37, 0.7425, Vector3.FORWARD)
	_b.made = MADE_PAPER
	cut(_b, Fittings.plate(Vector2(.38, .034), .007), 0, .0014, .0005, IVORY)
	_text("CONFISCATED. ASK NICELY.", 0, 0, 0.34, 0.017, INK, 0.0022)
	# The writing pad: green leather with a gilt line round it.
	_mount(1.7, 2.1, 0.765)
	_b.frame.basis = Basis(Vector3.RIGHT, -PI * 0.5)
	_b.made = MADE_BOOKS
	_b.casing(Rect2(-.3, -.2, .6, .4), [GREEN, Vector2(0, 0), Vector2(0, .0018), Vector2(-.0015, .0034), Vector2(-INF, .0036)], .016)
	_b.casing(Rect2(-.284, -.184, .568, .368), [GOLD, Vector2(.0016, .0039), Vector2(0, .0039)], .006)
	_b.made = MADE_PAPER
	_sheet(1.62, 2.12, 0.769, 0.09, 0.2, 0.28)
	_sheet(1.9, 2.06, 0.769, -0.16, 0.16, 0.22, Color("b6d6e4"))
	_b.made = MADE


# Boats on the horn's cradle, and the cubbies: names over the pegs, the fleet on the wall above.
func _cubby_wall() -> void:
	_b.made = MADE_PAPER
	for side: Array in [[18.7875, 0.195, Vector3.LEFT], [18.9125, 0.195, Vector3.RIGHT], [18.85, 0.295, Vector3.FORWARD]]:
		_mount(side[0], side[1], 1.084, side[2])
		_boat(0, 0, 0.088, IVORY, 0.0008)
	# Drawings in the bays with no coat: ovals of x, y, half width, half height, colour and how far round.
	var art := {0: [[0.06, 0.035, 0.03, 0.03, GOLD, TAU], [-0.03, -0.075, 0.085, 0.075, GREEN, PI], [0.05, -0.075, 0.065, 0.05, MINT, PI]],
		2: [[0, -0.05, 0.1, 0.12, RED, PI], [0, -0.05, 0.082, 0.1, GOLD, PI], [0, -0.05, 0.064, 0.08, GREEN, PI], [0, -0.05, 0.046, 0.06, RIVER, PI], [0, -0.05, 0.028, 0.04, IVORY, PI]],
		5: [[-0.075, -0.03, 0.025, 0.025, GREEN, TAU], [-0.035, -0.012, 0.025, 0.025, GREEN, TAU], [0.005, -0.03, 0.025, 0.025, GREEN, TAU], [0.045, -0.012, 0.025, 0.025, GREEN, TAU], [0.082, 0.008, 0.03, 0.03, RED, TAU], [0.09, 0.014, 0.006, 0.006, INK, TAU]],
		8: [[-0.062, 0, 0.032, 0.045, RED, TAU], [0.01, 0, 0.066, 0.042, GOLD, TAU], [0.045, 0.012, 0.007, 0.007, INK, TAU], [0.095, 0.045, 0.009, 0.009, RIVER, TAU]],
		11: [[0, -0.075, 0.1, 0.03, RIVER, PI]]}
	for i: int in art:
		_mount(14.6 + (i + 0.5) * 6.4 / 12.0, 11.616, 0.93 + 0.02 * (i % 3), Vector3.FORWARD)
		_b.frame.basis *= Basis(Vector3.BACK, 0.1 * sin(i * 2.0 + 1.0))
		var first := _b._points.size()
		_paper(0.26, 0.19, IVORY)
		for k in art[i].size():
			var o: Array = art[i][k]
			_oval(o[0], o[1], o[2], o[3], o[4], 0.0024 + 0.001 * k, 0, o[5])
		if i == 11:
			_boat(0, -0.01, 0.14, RED, 0.0036)
		_curl(first, Vector2(.13 if i % 2 else -.13, -.095), .010, .5)
		for side: float in [-1.0, 1.0]:      # a strip of tape over each upper corner
			flat(_b, Transform2D(-side * (.75 + .1 * sin(i)), Vector2(side * .118, .083)) * Fittings.plate(Vector2(.050, .017), .0015, 1), .0030,
					IVORY.darkened(.13))
	for i in 12:
		_mount(14.6 + (i + 0.5) * 6.4 / 12.0, 11.952, 1.34, Vector3.FORWARD)
		_text(CHILDREN[11 - i], 0, 0, 0.36, 0.048, INK, 0.002)
	_b.made = {}
	_mount(17.8, 11.608, 2.12, Vector3.FORWARD)
	for hill: Array in [[-2.15, 0.95, 0.58], [-0.8, 1.2, 0.46], [0.75, 1.0, 0.62], [2.15, 0.9, 0.5]]:
		_oval(hill[0], -0.2, hill[1], hill[2], Color("94cab7") if hill[2] > 0.5 else Color("94cab7").darkened(0.14), 0.003 if hill[2] > 0.5 else 0.005, 0, PI)
	_oval(3.0, 0.5, 0.19, 0.19, GOLD, 0.003)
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
		_boat(0, 0, 0.46, BAYS[i % 6], 0.013 + 0.003 * (i % 2))
		_text(CHILDREN[11 - i].left(1), -0.1, -0.06, 0.07, 0.07, INK, 0.0185)
		_b.frame = saved
	_text("OUR FLEET", -2.86, 0.53, 0.98, 0.15, BLUE, 0.007)
	_b.made = MADE
	_mount(21.52, 11.608, 1.66, Vector3.FORWARD)
	_plate(0.56, 0.62, RED, GOLD)
	for row in 4:
		_text(["FIRE BELL?", "WALK.", "DO NOT SAIL.", "MEET AT THE SLIDE."][row], 0, 0.205 - 0.135 * row, 0.46, 0.06, GOLD if row == 0 else IVORY)


# The river on the floor leads east. Under the windows, lost things and beans.
func _window_side() -> void:
	_b.made = {}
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
	_b.made = MADE_PAPER
	_mount(17.7, 14.992, 1.76)
	_framed(1.08, 0.92, CORK, WALNUT, 1.3)
	_b.frame = _b.frame.translated_local(Vector3(0, 0, 0.0112))
	_card(0.02, 0.25, -0.012, 0.92, 0.3, IVORY, ["LOST IT?", "TRY THE BLUE BOX."], BLUE)
	_card(-0.35, -0.15, 0.06, 0.29, 0.27, GOLD, ["FOUND", "1 SHOE", "(LEFT)"])
	_card(-0.01, -0.21, -0.05, 0.28, 0.27, Color("b6d6e4"), ["FOUND", "HALF OF", "A KITE"])
	_card(0.345, -0.14, 0.03, 0.3, 0.29, Color("e5a2b4"), ["FOUND", "A VERY", "GOOD STICK"])
	_b.made = MADE_BEANS
	var leaf := _leaf()
	for i in 9:
		var tall: float = [0.34, 0.52, 0.21, 0.44, 0.6, 0.3, 0.12, 0.48, 0.38][i]
		_mount(18.82 + 0.195 * i, 14.785 + 0.03 * sin(i * 2.0), 0.44)
		_bean(tall, leaf, i)
		# Its name on a card, stuck in the soil a little askew.
		var saved := _b.frame
		_b.frame = saved * Transform3D(Basis(Vector3.BACK, .07 * sin(i * 1.7)) * Basis(Vector3.RIGHT, -.12), Vector3(.045, 0, .088))
		_b.edge = .0012
		_b.box(Vector3(0, .02, -.0022), Vector3(.011, .075, .003), Color("e7b474"))
		_b.edge = 0.0
		cut(_b, Transform2D(0.0, Vector2(0, .045)) * Fittings.plate(Vector2(.075, .05), .008), 0, .003, .0008, IVORY)
		_text(CHILDREN[i].left(1), 0, 0.045, 0.05, 0.034, INK, 0.0038)
		_b.frame = saved
	_mount(19.6, 14.592, 0.37)
	_text("BEANS, WEEK FIVE. PLEASE DO NOT SING TO THEM.", 0, 0, 1.6, 0.05, IVORY, 0.001)
	_b.made = MADE


# A runner bean that climbs a cane: one stem that winds round it, a leaf at every turn and a curl at the top.
func _bean(tall: float, leaf: Fittings, turn: int) -> void:
	const GROWN := Color("4fa35a")
	var cane := Vector3(0, 0, -.012)
	_b.turn(cane, Vector3.UP, [Color("e7b474"), Vector2(.0062, -.02), Vector2(.0062, .30), Vector2(.0070, .304), Vector2(.0070, .309),
			Vector2(.0060, .313), Vector2(.0055, .694), Vector2(.0035, .699), Vector2(0, .70)], 10)
	var stem := func(up: float) -> Vector3:
		var a := up * 34.0 + turn
		return cane + Vector3(cos(a), 0, -sin(a)) * lerpf(.026, .0092, smoothstep(0.0, .07, up)) + Vector3.UP * up
	var steps := ceili(tall / .011)
	var line := PackedVector3Array([stem.call(0.0) + Vector3(.006, -.02, 0)])
	for i in steps + 1:
		line.push_back(stem.call(tall * i / steps))
	var top := line[-1]
	for i in range(1, 13):       # it feels its way
		var a := tall * 34.0 + turn + PI * .5 + i * .5
		top += Vector3(cos(a), .9 - .08 * i, -sin(a)) * .0056 * (1.0 - .04 * i)
		line.push_back(top)
	_b.pipe(line, .0042, .0011, GROWN, 7)
	for j in ceili(tall / 0.09):
		var up := minf(0.06 + 0.09 * j, tall - .004)
		var root: Vector3 = stem.call(up)
		var way := 1.0 if j % 2 == 0 else -1.0
		# The leaves turn to the room and the light. The young ones at the top are smaller.
		var big := lerpf(1.0, .62, smoothstep(.55, 1.0, up / tall)) * (1.0 + .08 * sin(j * 2.3 + turn))
		var yaw := way * (1.02 + .22 * sin(j * 1.7 + turn))
		var out := Vector3(sin(yaw), 0, cos(yaw))
		var joint := root + out * .030 * big + Vector3.UP * .017
		_b.pipe(Fittings.flow([root, root.lerp(joint, .5) + Vector3.UP * .006, joint], 3), .0021, .0016, GROWN, 6)
		leaf.stamp(_b, Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, .50 + .18 * sin(j * 3.1 + turn)) * Basis(Vector3.BACK, .16 * way)
				* Basis.from_scale(Vector3.ONE * big), joint))


# One leaf, along +z from its joint: a cloud from the planter, pressed flat, folded along the middle and drawn out to a tip.
# Pale veins lie on it.
func _leaf() -> Fittings:
	const GROWN := Color("4fa35a")
	Growth.prepare()
	var ball: Array = Growth._balls[Vector2i(2, 1)]
	var points: PackedVector3Array = ball[0]
	var faces: PackedInt32Array = ball[2]
	var b := Fittings.new()
	b.made = MADE_BEANS
	var press := func(p: Vector3) -> Vector3:
		var along := p.z * .5 + .5                 # 0 at the stem, 1 at the tip
		var side := p.x * .040 * (1.0 - .62 * smoothstep(.30, 1.0, along)) * (1.0 + .10 * sin(PI * along))
		var deep := .096 * along - .030 * smoothstep(0.0, 1.0, absf(p.x)) * (1.0 - along) + .010 * smoothstep(.86, 1.0, along)
		return Vector3(side, .0030 * p.y + .22 * absf(side) - 1.9 * deep * deep, deep)
	for p in points:
		b._points.push_back(press.call(p))
		b._normals.push_back(Vector3.ZERO)
		b._colors.push_back(GROWN)
	for f in range(0, faces.size(), 3):
		var out := (b._points[faces[f + 1]] - b._points[faces[f]]).cross(b._points[faces[f + 2]] - b._points[faces[f]])
		for j: int in [0, 2, 1]:
			b._normals[faces[f + j]] += out
			b._indices.push_back(faces[f + j])
	b._piece(0, Vector3.BACK)
	for i in points.size():
		b._normals[i] = b._normals[i].normalized()
		b._colors[i] = GROWN.lightened(.22 if points[i].y > -.02 else 0.0)
	for vein: Array in [[Vector3(0, 0, -.98), Vector3(0, 0, .92), .0016], [Vector3(0, 0, -.55), Vector3(.72, 0, -.05), .0010],
			[Vector3(0, 0, -.55), Vector3(-.72, 0, -.05), .0010], [Vector3(0, 0, -.05), Vector3(.58, 0, .42), .0009],
			[Vector3(0, 0, -.05), Vector3(-.58, 0, .42), .0009]]:
		var path := PackedVector3Array()
		for i in 7:
			var p: Vector3 = (vein[0] as Vector3).lerp(vein[1], i / 6.0)
			path.push_back(press.call(Vector3(p.x, sqrt(1.0 - p.length_squared()), p.z)))
		b.pipe(path, vein[2], .0003, GROWN.lightened(.45), 5)
	return b


func _hall_wall() -> void:
	_b.made = MADE_PAPER
	_mount(17.92, 11.42, 2.055)
	_card(-1.23, 0.13, 0.08, 0.54, 0.54, IVORY, ["BOOK", "FAIR", "FRIDAY"], BLUE)
	_card(-0.62, -0.17, -0.13, 0.38, 0.31, MINT, ["BRING", "A BAG"])
	_card(0.13, 0.02, -0.04, 0.87, 0.43, Color("ffe396"), ["FIELD TRIP", "SLIPS DUE MONDAY"])
	_card(0.81, 0.14, 0.03, 0.34, 0.47, IVORY, ["MATH", "CLUB", "3 PM"])
	_card(1.28, -0.18, 0.16, 0.44, 0.36, Color("ffad81"), ["LOST", "HAMSTER"])
	# Each row has one solid block in the spec. Stamp the same bound books
	# as the principal's study into the school mesh, reusing each binding.
	_b.made = MADE_BOOKS
	var editions: Array[Fittings] = []
	for i in 15:
		editions.append(_book(.071, .245 + (i * 3 % 7) * .019, SPINES[i % SPINES.size()], GOLD, i))
	for bay in 3:
		for tier in 2:
			for i in 14:
				var k := i + 5 * bay + 3 * tier
				_mount(16.36 + 1.12 * bay + .074 * i, 11.25 - .003 * (k % 4), .1 + .44 * tier)
				editions[k % editions.size()].stamp(_b)


# Loose atlas outlines in longitude and latitude on the pull-down map.
func _continent(coast: Array, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in range(0, coast.size(), 2):
		points.append(Vector2(coast[i] / 300.0, coast[i + 1] / 225.0))
	flat(_b, points, .006, tint)


func _wall_map() -> void:
	_b.made = MADE_PAPER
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
	_b.made = MADE_PAPER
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
	_b.made = MADE_FLOOR
	_mount(17.66, 5.74, 0.002)
	_b.frame.basis = Basis(Vector3.RIGHT, -PI * 0.5)
	_b.panel(0, 0, 0, 8.68, 11.48, Color("4a2f26"))
	_flag()
	# Line the three street windows on the pupils' left. Academy builds the exterior halves.
	_b.made = MADE_WINDOW
	var sash := Color("9a4845")
	for i in 3:
		var east: float = [14.02, 16.60625, 19.79875][i]
		var clear_w := .99 if i == 0 else 2.7425
		var half_h := .60 if i == 0 else .93
		var center := 1.55 if i == 0 else 2.09
		var rail := (2 * half_h + .15) * .14
		_mount(east, .045, center, Vector3.FORWARD)
		_b.casing(Rect2(-clear_w / 2, -half_h, clear_w, 2 * half_h), [sash, Vector2(0, -.036), Vector2(.007, -.045), Vector2(.053, -.045),
				Vector2(.060, -.039), Vector2(.060, .039), Vector2(.054, .045), Vector2(.014, .045), Vector2(.007, .040),
				Vector2(.0055, .034), Vector2(0, .031), Vector2(0, -.036)])
		_b.casing(Rect2(0, -half_h - .001, 0, 2 * half_h + .002), [sash, Vector2(0, -.044), Vector2(.015, -.044), Vector2(.022, -.036), Vector2(.022, .031),
				Vector2(.016, .034), Vector2(.0145, .040), Vector2(.009, .044), Vector2(0, .044)])
		_b.casing(Rect2(-clear_w / 2 - .001, rail, clear_w + .002, 0), [sash, Vector2(0, -.043), Vector2(.018, -.043), Vector2(.025, -.036),
				Vector2(.025, .031), Vector2(.019, .034), Vector2(.0175, .0395), Vector2(.012, .043), Vector2(0, .043)])
		for side: float in [-1.0, 1.0]:
			_b.casing(Rect2(side * clear_w * .25, rail + .025, 0, half_h - rail - .025), [sash, Vector2(0, -.043),
					Vector2(.017, -.037), Vector2(.017, .035), Vector2(.012, .043), Vector2(0, .043)])
			_sash_lock(Vector3(side * clear_w * .25, rail, .0425), side)
			# A hook to lift it by.
			_b.casing(Rect2(side * clear_w * .25 - .035, -half_h - .043, .070, .024), [GOLD, Vector2(0, .0445), Vector2(0, .0465), Vector2(-.0015, .0480),
					Vector2(-INF, .0480)], .008)
			_b.moulding(Vector3(side * clear_w * .25 - .026, -half_h - .031, .047), .052, [Vector2(0, .006), Vector2(.013, .003), Vector2(.018, .0045),
					Vector2(.021, .012), Vector2(.0235, .012), Vector2(.0225, .001), Vector2(.0155, -.004), Vector2(0, -.004)], GOLD)
		# Stagger the shade pulls along the window wall.
		_mount(east, .107, center + half_h + .02, Vector3.FORWARD)
		_shade(clear_w + .08, [0.35, 0.53, 0.32][i])
	_print()
	# Numerals for the red clock on the side wall.
	_mount(15.57, 11.439, 2.25)
	for i in 12:
		var at := Vector3.UP.rotated(Vector3.FORWARD, TAU * i / 12.)
		_text(str(12 if i == 0 else i), at.x * .16, at.y * .16, .06, .045, INK, 0.)
	# Exercise books left in the rear row. Keep the front desks clear for the loose props.
	for i in [0, 2, 4, 5]:
		var col := int(i) % 3
		_mount(19.99 if i < 3 else 18.47, 2.99 + 2.75 * col, 0.68)
		_b.frame.basis = Basis(Vector3.UP, PI * .5 + (-.125 if i == 0 else .14))
		var tint: Color = [GOLD, MINT, BLUE][col]
		_b.frame.basis *= Basis(Vector3.RIGHT, -PI * 0.5)
		# Two covers of card with round corners, the pages between them, a tape round the back and a label.
		var leaves := rounded([Vector3(-.092, -.125, .001), Vector3(.0945, -.125, .008), Vector3(.0945, .125, .008), Vector3(-.092, .125, .001)], 0)
		cut(_b, leaves, .0004, .0022, .0007, tint)
		cut(_b, grown(leaves, -.0032), .0022, .0168, .0008, IVORY.darkened(.04))
		_b.frame = _b.frame * Transform3D(Basis(Vector3.UP, -.016), Vector3(0, 0, .0004))      # it has been opened before
		cut(_b, leaves, .0170, .0196, .0007, tint)
		_b.casing(Rect2(-.0965, -.1255, .017, .251), [INK, Vector2(0, .0002), Vector2(0, .0172), Vector2(-.0018, .0200), Vector2(-.0045, .0207),
				Vector2(-INF, .0207)], .001)
		flat(_b, Transform2D(0.0, Vector2(.008, .059)) * Fittings.plate(Vector2(.112, .043), .005), .0202, IVORY)
		stroke(_b, Transform2D(0.0, Vector2(.008, .059)) * Fittings.plate(Vector2(.102, .033), .004), .0014, .0207, tint.darkened(.25), true)


# Cotton that hangs from a sleeve round a brass pole. The folds grow towards the free end, which sinks a little.
func _flag() -> void:
	_b.made = MADE_FLAG
	_mount(13.38, 1.87, 2.83, Vector3.RIGHT)
	var pole := Vector3(-.27, 0, .035)
	_b.turn(pole + Vector3.DOWN * 1.17, Vector3.UP, [GOLD, Vector2(0, 0), Vector2(.011, 0), Vector2(.0150, .004), Vector2(.0150, 1.555),
			Vector2(.0205, 1.558), Vector2(.0225, 1.564), Vector2(.0205, 1.570), Vector2(.0120, 1.574), Vector2(.0095, 1.582),
			Vector2(.0160, 1.590), Vector2(.0230, 1.602), Vector2(.0252, 1.616), Vector2(.0230, 1.630), Vector2(.0150, 1.642), Vector2(0, 1.647)], 18)
	for y: float in [-1.02, -.44]:     # two rings hold it off the wall
		_b.turn(Vector3(-.27, y, -.060), Vector3.BACK, [GOLD, Vector2(.030, 0), Vector2(.030, .004), Vector2(.026, .008), Vector2(.012, .011),
				Vector2(.0085, .017), Vector2(.0085, .085)], 18)
		_b.turn(pole + Vector3.UP * (y - .013), Vector3.UP, [GOLD, Vector2(.0150, 0), Vector2(.0205, .002), Vector2(.0215, .005), Vector2(.0215, .021),
				Vector2(.0205, .024), Vector2(.0150, .026)], 18)
	var hang := func(x: float, y: float, off: float) -> Vector3:
		var far := (x + .25) / .91
		var folds := .5 - .5 * cos(far * 15.5 + y * 1.7 + .5 * sin(far * 6.0))
		return Vector3(x, y - .020 * far * far, .036 + off + .034 * folds * smoothstep(.0, .22, far) + .010 * far)
	for i in 13:
		var top := .2915 - .043 * i
		var tint := Color("ad3349") if i % 2 == 0 else IVORY
		for back: float in [1.0, -1.0]:
			_cloth(Vector2(-.262, .66), Vector2(top - .043, top), 40, 1, .0008 * back, tint, hang)
	_cloth(Vector2(-.249, .1155), Vector2(-.0095, .2915), 17, 6, .0022, Color("353e72"), hang)
	for row in 9:
		for col in 6 - (row % 2):
			var first := _b._points.size()
			var star := PackedVector2Array()
			for k in 10:
				star.push_back(Vector2(-0.217 + col * 0.06 + (row % 2) * 0.03, 0.265 - row * 0.031)
						+ Vector2.from_angle(PI * .5 + PI * k / 5) * (.0125 if k % 2 == 0 else .0052))
			flat(_b, star, 0, IVORY)
			var home := _b.frame.affine_inverse()
			for k in range(first, _b._points.size()):
				var p := home * _b._points[k]
				var at: Vector3 = hang.call(p.x, p.y, .0036)
				_b._points[k] = _b.frame * at
				_b._normals[k] = _b.frame.basis * _out_of(hang, p.x, p.y, at)
	# The sleeve is sewn shut round the pole.
	_b.turn(pole + Vector3.UP * -.2705, Vector3.UP, [IVORY, Vector2(.0150, 0), Vector2(.0185, .001), Vector2(.0195, .004), Vector2(.0195, .559),
			Vector2(.0185, .562), Vector2(.0150, .563)], 18)


# A patch of cloth that hangs as `hang` says. `off`: which side of it, and how far out.
func _cloth(across: Vector2, up: Vector2, columns: int, rows: int, off: float, tint: Color, hang: Callable) -> void:
	var first := _b._points.size()
	for j in rows + 1:
		for i in columns + 1:
			var x := lerpf(across.x, across.y, float(i) / columns)
			var y := lerpf(up.x, up.y, float(j) / rows)
			var at: Vector3 = hang.call(x, y, off)
			_b._points.push_back(_b.frame * at)
			_b._normals.push_back(_b.frame.basis * _out_of(hang, x, y, at) * signf(off))
			_b._colors.push_back(tint)
	for j in rows:
		for i in columns:
			var a := first + j * (columns + 1) + i
			var c := a + columns + 1
			for t: Array in [[a, a + 1, c + 1], [a, c + 1, c]]:
				_b._triangle(t[0], t[1] if off > 0 else t[2], t[2] if off > 0 else t[1])
	_b._piece(first, Vector3.RIGHT, true)


# Which way the cloth faces at the point `at`, which hangs at x, y.
func _out_of(hang: Callable, x: float, y: float, at: Vector3) -> Vector3:
	var off := at.z - (hang.call(x, y, 0.0) as Vector3).z
	return ((hang.call(x + .004, y, off) as Vector3) - at).cross((hang.call(x, y + .004, off) as Vector3) - at).normalized()


# The catch on a meeting rail: a plate with a lever that swings on a pivot.
func _sash_lock(at: Vector3, side: float) -> void:
	_b.casing(Rect2(at.x - .034, at.y - .0115, .068, .023), [GOLD, Vector2(0, at.z), Vector2(0, at.z + .0022), Vector2(-.0015, at.z + .0036),
			Vector2(-INF, at.z + .0036)], .0112)
	_b.turn(at + Vector3.BACK * .0034, Vector3.BACK, [GOLD, Vector2(.0100, 0), Vector2(.0100, .0050), Vector2(.0085, .0068), Vector2(.0040, .0076),
			Vector2(0, .0078)], 16)
	_b.sweep(Fittings.flow([at + Vector3(0, 0, .0075), at + Vector3(side * .020, .003, .0095), at + Vector3(side * .040, .013, .0125)], 4),
			[GOLD, Vector2(0, 0), Vector2(.0048, 0), Vector2(.0044, .022), Vector2(.0062, .036), Vector2(.0062, .040), Vector2(.0040, .0435),
			Vector2(0, .0445)], 10, Vector2(1, .62), Vector3.UP)


# A roller blind, drawn down by `drop`: the case it rolls into, linen with a hem all round, a slat in the lower hem and
# a turned pull on a cord.
func _shade(width: float, drop: float) -> void:
	const CASE := Color("563a41")
	const LINEN := Color("e1be89")
	_b.moulding(Vector3(-width / 2, -.038, -.0245), width, [Vector2(0, .076), Vector2(.056, .076), Vector2(.070, .071), Vector2(.080, .061),
			Vector2(.085, .046), Vector2(.085, .027), Vector2(.080, .013), Vector2(.071, .004), Vector2(.058, 0), Vector2(0, 0)], CASE)
	for side: float in [-1.0, 1.0]:      # a cap over each end, with the pin of the roller
		var saved := _b.frame
		_b.frame = saved * Transform3D(Basis(Vector3.UP, side * PI * .5), Vector3(side * width / 2, 0, .018))
		_b.casing(Rect2(-.044, -.040, .088, .080), [CASE.darkened(.2), Vector2(0, -.012), Vector2(0, .003), Vector2(-.003, .006),
				Vector2(-INF, .006)], .022)
		_b.turn(Vector3(0, 0, .006), Vector3.BACK, [GOLD, Vector2(.0105, 0), Vector2(.0105, .002), Vector2(.0085, .0045), Vector2(0, .0055)], 16)
		_b.frame = saved
	_b.casing(Rect2(.02 - width / 2, -drop, width - .04, drop), [LINEN, Vector2(-INF, .0335), Vector2(-.001, .0335), Vector2(0, .0345), Vector2(0, .0395),
			Vector2(-.001, .0405), Vector2(-.0145, .0405), Vector2(-.0155, .0393), Vector2(-INF, .0393)])
	_b.edge = .006
	_b.box(Vector3(0, -drop, .04), Vector3(width - .03, .033, .021), Color("9d6848"))
	_b.edge = 0.0
	_b.turn(Vector3(0, -drop + .002, .0500), Vector3.BACK, [GOLD, Vector2(.0095, 0), Vector2(.0090, .0016), Vector2(.0040, .0026), Vector2(0, .0028)], 14)
	_b.strut(Vector3(0, -drop - .010, .0415), Vector3(0, -drop - .134, .0415), .0024, IVORY, 8)
	_b.turn(Vector3(0, -drop - .180, .0415), Vector3.UP, [IVORY, Vector2(0, 0), Vector2(.0060, .0005), Vector2(.0115, .0045), Vector2(.0145, .0115),
			Vector2(.0142, .0185), Vector2(.0108, .0270), Vector2(.0066, .0360), Vector2(.0054, .0420), Vector2(.0066, .0450), Vector2(.0066, .0490),
			Vector2(.0040, .0515), Vector2(0, .0520)], 18)


# A tall print hangs in the corner between the board and the side wall: a plain bust on a gold ground.
func _print() -> void:
	_b.made = MADE_PAPER
	_mount(13.345, 9.76, 1.62, Vector3.RIGHT)
	mitred(_b, Vector2(.278, .618), [Vector2(0, -.026), Vector2(0, .009), Vector2(.002, .0135), Vector2(.006, .0160), Vector2(.0100, .0150),
			Vector2(.0120, .0115), Vector2(.0145, .0105), Vector2(.0165, .0080), Vector2(.0165, 0)], WALNUT)
	_b.panel(0, .02, .0012, .19, .46, GOLD)
	_b.casing(Rect2(-.095, -.21, .19, .46), [IVORY, Vector2(.0045, .0016), Vector2(0, .0016)])
	# Shoulders on a foot, a neck and a head with ears and waves of hair. The side away from the windows is in shade.
	var shade := IVORY.darkened(.16)
	var half := [Vector3(.050, -.200, .004), Vector3(.050, -.180, .006), Vector3(.024, -.172, .008), Vector3(.020, -.156, .010),
			Vector3(.046, -.136, .020), Vector3(.080, -.094, .012), Vector3(.081, -.048, .030), Vector3(.030, -.030, .020), Vector3(.021, .012, .010)]
	var both := half.duplicate()
	for i in range(half.size() - 1, -1, -1):
		both.append(Vector3(-half[i].x, half[i].y, half[i].z))
	flat(_b, rounded(both, 0, .25), .0030, IVORY)
	flat(_b, rounded([Vector2(-.0195, .010), Vector2(.0195, .010), Vector2(.0195, -.022), Vector2(-.013, -.004)], .004), .0036, shade)
	flat(_b, rounded([Vector3(-.0300, -.160, .01), Vector3(-.050, -.140, .016), Vector3(-.0790, -.094, .012), Vector3(-.0800, -.052, .020),
			Vector3(-.062, -.045, .010), Vector3(-.056, -.098, .030)], 0), .0036, shade)
	for side: float in [-1.0, 1.0]:
		oval(_b, Vector2(side * .0465, .070), Vector2(.0095, .0150), .0036, shade if side < 0 else IVORY)
	var face := rounded([Vector3(0, .004, .024), Vector3(.032, .020, .024), Vector3(.045, .062, .030), Vector3(.045, .125, .040), Vector3(-.045, .125, .040),
			Vector3(-.045, .062, .030), Vector3(-.032, .020, .024)], 0, .25)
	flat(_b, face, .0042, IVORY)
	for i in 7:
		var a := PI * (i / 6.0)
		oval(_b, Vector2(.0400 * cos(a), .106 + .034 * sin(a)), Vector2(.0150, .0135), .0048, shade.lerp(IVORY, .35 * (1 - i % 2)))
	for side: float in [-1.0, 1.0]:      # it sleeps, as they all do
		stroke(_b, [Vector2(side * .029, .0735), Vector2(side * .020, .0700), Vector2(side * .011, .0735)], .0022, .0050, IVORY.darkened(.45))
	stroke(_b, [Vector2(.0015, .0760), Vector2(-.0060, .0530), Vector2(.0020, .0505)], .0022, .0050, IVORY.darkened(.45))
	stroke(_b, [Vector2(-.0100, .0365), Vector2(0, .0340), Vector2(.0100, .0365)], .0022, .0050, IVORY.darkened(.45))
	for side: float in [-1.0, 1.0]:      # it hangs by a wire from a nail
		_b.strut(Vector3(side * .085, .306, -.004), Vector3(0, .352, .004), .0013, INK, 6)
	_b.turn(Vector3(0, .352, -.024), Vector3.BACK, [STEEL, Vector2(.0022, 0), Vector2(.0022, .0275), Vector2(.0058, .0280), Vector2(.0058, .0292),
			Vector2(.0030, .0306), Vector2(0, .0308)], 12)


# What the class did today, in chalk on the slate.
func _lesson() -> void:
	_b.made = MADE_SLATE
	_mount(13.3465, 6.08, 1.44, Vector3.RIGHT)
	slate(_b, Rect2(-3.3, -.78, 6.6, 1.56), 0, SLATE)
	_mount(13.3465, 6.08, 1.5, Vector3.RIGHT)

	chalk(_b, "TIMES TABLE", Vector2(-2.02, 0.38), 1.18, 0.12, GOLD)
	draw(_b, [Vector2(-2.62, .247), Vector2(-2.1, .254), Vector2(-1.42, .249)], IVORY)
	chalk(_b, "7 x 8 = 56", Vector2(-2.02, 0.09), 1.12, 0.125, IVORY)
	chalk(_b, "9 x 6 = 54", Vector2(-2.02, -0.11), 1.12, 0.125, IVORY)
	chalk(_b, "12 x 12 = 144", Vector2(-2.02, -0.31), 1.22, 0.125, MINT)
	draw(_b, [Vector2(-1.247, .5), Vector2(-1.253, 0), Vector2(-1.249, -.5)], IVORY)

	chalk(_b, "FRACTIONS", Vector2(-0.18, 0.38), 1.65, 0.165, GOLD)
	draw(_b, [Vector2(-1.06, .218), Vector2(-.3, .225), Vector2(.7, .219)], IVORY)
	chalk(_b, "1/2 + 1/4 = 3/4", Vector2(-0.18, -0.05), 1.88, 0.18, IVORY)
	chalk(_b, "How much is left?", Vector2(-0.18, -0.36), 1.72, 0.13, MINT)

	# A pie in four equal slices. Three of them are filled in, with the side of the chalk and then with its edge.
	var center := Vector2(1.38, 0.02)
	for i in 3:
		var tint := MINT if i < 2 else GOLD
		var slice := PackedVector2Array([center + Vector2.from_angle(PI * (.5 * i + .25)) * .017])
		for j in 25:
			slice.push_back(slice[0] + Vector2.from_angle(PI * .5 * (i + j / 24.0)) * .410)
		flat(_b, slice, .0012, SLATE.lerp(tint, .52))
		for j in range(1, 14):
			var s := j * .0425
			var x := (s + sqrt(maxf(2 * .400 * .400 - s * s, 0.0))) * .5 if s > .400 else s - .008
			var turn := Transform2D(PI * .5 * i, slice[0])
			if s < .555:
				draw(_b, [turn * Vector2(x, s - x), turn * Vector2(s - x, x)], tint, .013)
	var ring := PackedVector2Array()
	for i in 73:
		ring.push_back(center + Vector2.from_angle(1.1 + TAU * i / 71.0) * (.450 + .0012 * sin(i * .35)))
	draw(_b, ring, IVORY, .016)
	draw(_b, [center + Vector2(.001, .44), center + Vector2(-.002, 0), center + Vector2(.002, -.44)], IVORY, .015)
	draw(_b, [center + Vector2(-.44, -.002), center + Vector2(0, .001), center + Vector2(.44, -.001)], IVORY, .015)
	chalk(_b, "?", Vector2(1.56, -0.15), 0.15, 0.16, IVORY)

	# Four lines that nearly meet at the corners.
	draw(_b, [Vector2(1.948, .453), Vector2(2.34, .457), Vector2(2.737, .452)], GOLD)
	draw(_b, [Vector2(1.946, -.254), Vector2(2.34, -.257), Vector2(2.735, -.252)], GOLD)
	draw(_b, [Vector2(1.957, .462), Vector2(1.954, .1), Vector2(1.958, -.262)], GOLD)
	draw(_b, [Vector2(2.722, .461), Vector2(2.726, .1), Vector2(2.723, -.263)], GOLD)
	chalk(_b, "HOMEWORK", Vector2(2.34, 0.30), 0.66, 0.095, GOLD)
	chalk(_b, "READ CH. 4", Vector2(2.34, 0.10), 0.64, 0.09, IVORY)
	chalk(_b, "MAP QUIZ FRI", Vector2(2.34, -0.10), 0.66, 0.085, MINT)


func _alphabet_strip() -> void:
	var centers: Array[float] = [3.68, 4.62, 5.56, 6.50, 7.44, 8.43]
	var groups: Array[String] = [
		"Aa Bb Cc Dd", "Ee Ff Gg Hh", "Ii Jj Kk Ll",
		"Mm Nn Oo Pp", "Qq Rr Ss Tt Uu", "Vv Ww Xx Yy Zz"
	]
	var rule: Color = Color("c48a28")
	for i: int in 6:
		var span: float = 0.82 if i < 5 else 0.78
		_mount(13.36, centers[i], 2.47, Vector3.RIGHT)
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
	stroke(_b, [Vector2(-.46, -.20), Vector2(-.46, .20)], .02, .0285, GOLD)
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
	_b.casing(Rect2(-1.72, -.32, 3.44, .64), [BLUE, Vector2(0, .026), Vector2(0, .0290), Vector2(-.0015, .0310), Vector2(-.005, .0320),
			Vector2(-INF, .0320)], .03)
	_b.box(Vector3(1.33, 0, 0.013), Vector3(0.55, 0.55, 0.026), INK)
	_b.box(Vector3(-1.49, 0, 0.013), Vector3(0.15, 0.55, 0.026), INK)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			screw(_b, Vector3(x * 1.675, y * .275, .0318), .011, x + y * .3)
	_text("SECTOR", -0.57, 0, 1.96, 0.36, IVORY, 0.0345)
	_text("7G", 1.03, 0, 1.03, 0.53, GOLD, 0.0345)
	_controls()


func _controls() -> void:
	_mount(8, 27.1, 1.9)
	_plate(2.4, 0.17, INK, GOLD)
	_text("SECTOR 7G", -0.57, 0, 1.02, 0.1, GOLD)
	_text("DISTRICT", 0.31, 0, 0.5, 0.073, IVORY)
	# Both lamps shine through the same lens, so the ring that holds it is on the plate.
	_b.turn(Vector3(.68, 0, .0255), Vector3.BACK, [STEEL, Vector2(.0445, 0), Vector2(.0445, .0045), Vector2(.0425, .0080), Vector2(.0385, .0095),
			Vector2(.0350, .0080), INK, Vector2(.0335, .0050), Vector2(0, .0050)], 32)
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


# An engraved label. The letters and the slanted edge are cut through the dark top, down to the pale core.
func _tag(words: String, east: float, height: float, width: float) -> void:
	_b.casing(Rect2(east - 8 - width / 2, height - .038, width, .076), [INK, Vector2(0, 0), Vector2(0, .0062), IVORY, Vector2(0, .0062),
			Vector2(-.0034, .0098), INK, Vector2(-.0034, .0098), Vector2(-INF, .0098)], .009)
	_text(words, east - 8, height, width - 0.034, 0.045, IVORY, 0.0106)


func _indicator(words: String, tint: Color) -> MeshInstance3D:
	var indicator := Fittings.new()
	indicator.frame = _b.frame
	var lens := Vector3(.68, 0, .0305)
	indicator.turn(lens, Vector3.BACK, [tint, Vector2(.0340, 0), Vector2(.0335, .0050), Vector2(.0300, .0105), Vector2(.0225, .0165),
			Vector2(.0120, .0205), Vector2(0, .0218)], 32)
	for i in indicator._points.size():     # brightest in the middle
		var out := ((_b.frame.affine_inverse() * indicator._points[i] - lens) * Vector3(1, 1, 0)).length() / .034
		indicator._colors[i] = tint.lightened(.22).lerp(tint.darkened(.30), out * out)
	indicator.lettering(words, Vector3(0.936, 0, 0.0285), 0.345, 0.068, tint)
	indicator.bake(self, "District " + words, _paint, 35)
	return get_child(get_child_count() - 1) as MeshInstance3D


func _power(block: String, powered: bool) -> void:
	if block == _district:
		_live.visible = powered
		_dark.visible = not powered


# --- flat shapes --------------------------------------------------------------------------------------------

# A closed outline whose corners are sawn round. A corner that is a Vector3 brings its own radius.
static func rounded(corners: Array, radius: float, step := .4) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in corners.size():
		var at := Vector2(corners[i].x, corners[i].y)
		var before := Vector2(corners[i - 1].x, corners[i - 1].y)
		var after := Vector2(corners[(i + 1) % corners.size()].x, corners[(i + 1) % corners.size()].y)
		var on := before.direction_to(at)
		var turn := on.angle_to(at.direction_to(after))
		var r: float = corners[i].z if corners[i] is Vector3 else radius
		var reach := minf(r * tan(absf(turn) * .5), minf(at.distance_to(before), at.distance_to(after)) * .49)
		if absf(turn) < .02 or reach < .00005:
			line.push_back(at)
			continue
		var from := at - on * reach
		var hub := from - on.orthogonal() * signf(turn) * reach / tan(absf(turn) * .5)
		var steps := maxi(1, ceili(absf(turn) / step))
		for j in steps + 1:
			line.push_back(hub + (from - hub).rotated(turn * j / steps))
	return _leftwards(line)


# Every outline here runs counterclockwise.
static func _leftwards(line: PackedVector2Array) -> PackedVector2Array:
	var area := 0.0
	for i in line.size():
		area += line[i - 1].cross(line[i])
	if area < 0.0:
		line = line.duplicate()
		line.reverse()
	return line


# The same outline, larger by this much on every side.
static func grown(line: PackedVector2Array, by: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := line.size()
	for i in n:
		# A point can be there twice, to keep an edge. Both must go to the same place.
		var j := i - 1
		while line[j].is_equal_approx(line[i]):
			j -= 1
		var k := i + 1
		while line[k % n].is_equal_approx(line[i]):
			k += 1
		var on := line[i].direction_to(line[k % n])
		var side := (line[j].direction_to(line[i]) + on).normalized().orthogonal()
		out.push_back(line[i] + side * by / maxf(side.dot(on.orthogonal()), .4))
	return _unfolded(line, out)


# A round corner that moves in by more than its radius turns inside out, and an outline that crosses itself cannot be
# filled. All points of such a corner go to where the edges beside it now meet. Their number stays, for the skins.
static func _unfolded(line: PackedVector2Array, out: PackedVector2Array) -> PackedVector2Array:
	var n := line.size()
	for again in 4:                     # the edge beside a corner can turn too, when the corner has gone
		var kept := PackedInt32Array()  # the edges that still run their old way, by their first point
		var folded := false
		for i in n:
			var was := line[(i + 1) % n] - line[i]
			if was.is_zero_approx():
				continue
			if (out[(i + 1) % n] - out[i]).dot(was) > 0.0:
				kept.push_back(i)
			elif not out[i].is_equal_approx(out[(i + 1) % n]):
				folded = true
		if not folded or kept.size() < 3:
			break
		for e in kept.size():
			var a := kept[e]
			var b := kept[(e + 1) % kept.size()]
			var turned := false         # did an edge between these two fold over?
			var k := (a + 1) % n
			while k != b:
				turned = turned or not out[k].is_equal_approx(out[(k + 1) % n])
				k = (k + 1) % n
			if not turned:
				continue
			var from := out[(a + 1) % n]
			var meet: Variant = Geometry2D.line_intersects_line(from, line[a].direction_to(line[(a + 1) % n]), out[b], line[b].direction_to(line[(b + 1) % n]))
			k = (a + 1) % n
			while true:
				out[k] = meet if meet != null else (from + out[b]) * .5
				if k == b:
					break
				k = (k + 1) % n
	return out


# A shape without a thickness: print, inlays, and what is painted on a wall.
static func flat(b: Fittings, line: PackedVector2Array, z: float, tint: Color) -> void:
	var first := b._points.size()
	for p in line:
		b._points.push_back(b.frame * Vector3(p.x, p.y, z))
		b._normals.push_back(b.frame.basis.z)
		b._colors.push_back(tint)
	var spots := PackedInt32Array()     # a point that is there twice can only be used once
	for i in line.size():
		if not line[i].is_equal_approx(line[i - 1]):
			spots.push_back(i)
	var ids := Geometry2D.triangulate_polygon(PackedVector2Array(Array(spots).map(func(i: int) -> Vector2: return line[i])))
	if ids.is_empty():
		push_error("An outline crosses itself near %s" % b._points[first])
	for i in ids.size():
		ids[i] = spots[ids[i]]
	for i in range(0, ids.size(), 3):
		var turned := (line[ids[i + 1]] - line[ids[i]]).cross(line[ids[i + 2]] - line[ids[i]]) < 0.0
		b._triangle(first + ids[i], first + ids[i + (2 if turned else 1)], first + ids[i + (1 if turned else 2)])
	if b.made:
		b._piece(first, Vector3.RIGHT, true)


static func oval(b: Fittings, at: Vector2, size: Vector2, z: float, tint: Color) -> void:
	var line := PackedVector2Array()
	var steps := clampi(roundi(160.0 * sqrt(maxf(size.x, size.y))), 12, 72)
	for i in steps:
		line.push_back(at + Vector2.from_angle(TAU * i / steps) * size)
	flat(b, line, z, tint)


# A piece sawn out of a sheet or a board. Its edge stands from `low` to `high` and is rounded in front by `soft`.
static func cut(b: Fittings, line: PackedVector2Array, low: float, high: float, soft: float, tint: Color) -> void:
	line = _leftwards(line)
	var rings: Array[PackedVector3Array] = []
	for stop: Vector2 in [Vector2(0, low), Vector2(0, high - soft), Vector2(.3 * soft, high - .3 * soft), Vector2(soft, high)]:
		var ring := PackedVector3Array()
		for p in grown(line, -stop.x):
			ring.push_back(Vector3(p.x, p.y, stop.y))
		rings.push_back(ring)
	b.skin(rings, PackedColorArray([tint, tint, tint, tint]))
	flat(b, grown(line, -soft), high, tint)


# A line drawn with something round, such as a pen or a piece of chalk. `closed`: it ends where it began.
static func stroke(b: Fittings, path: PackedVector2Array, width: float, z: float, tint: Color, closed := false) -> void:
	var first := b._points.size()
	var n := path.size()
	var dot := n == 2 and path[0].is_equal_approx(path[1])
	for i in n:
		var on := path[i].direction_to(path[(i + 1) % n]) if closed or i < n - 1 else path[n - 2].direction_to(path[n - 1])
		var back := path[i - 1].direction_to(path[i]) if closed or i > 0 else on
		var side := Vector2.DOWN if dot else (back + on).normalized().orthogonal()
		side *= width * .5 / maxf(side.dot(on.orthogonal()), .5) if not dot else width * .5
		for p: Vector2 in [path[i] + side, path[i] - side]:
			b._points.push_back(b.frame * Vector3(p.x, p.y, z))
	for i in (n if closed else n - 1):
		var a := first + 2 * i
		var c := first + 2 * ((i + 1) % n)
		b._triangle(a, c, c + 1)
		b._triangle(a, c + 1, a + 1)
	if not closed:
		# Round ends. They fill the corners too, where two lines meet.
		for tail: bool in [false, true]:
			var hub := path[0] if tail else path[n - 1]
			var on := path[0].direction_to(path[1]) if tail else path[n - 2].direction_to(path[n - 1])
			var arm := (Vector2.DOWN if dot else on.orthogonal()) * width * (-.5 if tail else .5)
			var rim := b._points.size()
			for j in 7:
				var p := hub + arm.rotated(PI * j / 6)
				b._points.push_back(b.frame * Vector3(p.x, p.y, z))
				if j > 1:
					b._triangle(rim, rim + j - 1, rim + j)
	for i in range(first, b._points.size()):
		b._normals.push_back(b.frame.basis.z)
		b._colors.push_back(tint)
	if b.made:
		b._piece(first, Vector3.RIGHT, true)


# --- small hardware ------------------------------------------------------------------------------------------

# Four lengths of one moulding, cut at 45 degrees, with the grain along each. A stop is (how far in from the outer edge,
# how far off the wall).
static func mitred(b: Fittings, size: Vector2, section: Array, tint: Color) -> void:
	var line := PackedVector2Array()
	for i in section.size():
		var p: Vector2 = section[i]
		line.push_back(p)
		if (section[i - 1] as Vector2).direction_to(p).dot(p.direction_to(section[(i + 1) % section.size()])) < .64:
			line.push_back(p)       # twice, so that a sharp turn keeps its edge
	var home := b.frame
	for i in 4:
		var half := (Vector2(size.y, size.x) if i % 2 else size) * .5
		b.frame = home * Transform3D(Basis(Vector3.BACK, PI * .5 * i), Vector3.ZERO)
		var rings: Array[PackedVector3Array] = []
		for side: float in [1.0, -1.0]:
			var ring := PackedVector3Array()
			for p in line:
				ring.push_back(Vector3(side * (half.x - p.x), p.x - half.y, p.y))
			rings.push_back(ring)
		b.skin(rings, PackedColorArray([tint, tint]))
	b.frame = home


# The head of a screw, with its slot turned this way or that.
static func screw(b: Fittings, at: Vector3, r: float, turn: float) -> void:
	b.turn(at, Vector3.BACK, [STEEL, Vector2(r, 0), Vector2(r, .16 * r), Vector2(.88 * r, .30 * r), Vector2(.55 * r, .40 * r), Vector2(0, .42 * r)], 14)
	flat(b, Transform2D(turn, Vector2(at.x, at.y)) * Fittings.plate(Vector2(1.5, .28) * r, .1 * r, 1), at.z + .45 * r, INK)


# A drawing pin: a collar on the paper, a waist and a round head to press on.
static func pin(b: Fittings, at: Vector3, tint: Color, k := 1.0) -> void:
	var made := b.made
	b.made = MADE_PIN
	var stops := [tint]
	for stop: Vector2 in [Vector2(.0088, 0), Vector2(.0090, .0010), Vector2(.0078, .0020), Vector2(.0052, .0032), Vector2(.0044, .0052),
			Vector2(.0046, .0080), Vector2(.0062, .0102), Vector2(.0078, .0120), Vector2(.0080, .0136), Vector2(.0068, .0152),
			Vector2(.0040, .0161), Vector2(0, .0164)]:
		stops.append(stop * k)
	b.turn(at, Vector3.BACK, stops, 14)
	b.made = made


# --- chalk ----------------------------------------------------------------------------------------------------

# The lines of one letter in a cell one high, with its foot at 0. A line ends at every corner. `apart`: at every mark.
static func pen(letter: String, apart := false, steps := 6) -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	for word: String in (HAND[letter] as String).split(" "):
		var at := PackedVector2Array()
		var soft: Array[bool] = []
		for i in range(0, word.length(), 2):
			var column := word.unicode_at(i)
			soft.push_back(column >= 97)
			at.push_back(Vector2((column - (97 if column >= 97 else 65)) * .0793, 1.0 - (word.unicode_at(i + 1) - 48) / 8.0))
		var n := at.size()
		var round_trip := n > 2 and soft[0] and at[0] == at[n - 1]
		var ways := PackedVector2Array()       # which way the chalk goes as it passes a mark. Nought at a corner.
		for k in n:
			var inside := k > 0 and k < n - 1
			ways.push_back(at[k - 1 if k > 0 else n - 2].direction_to(at[k + 1 if k < n - 1 else 1])
					if soft[k] and (inside or round_trip) else Vector2.ZERO)
		var line := PackedVector2Array([at[0]])
		for k in n - 1:
			var step := at[k + 1] - at[k]
			var a := ways[k] * step.length() * 1.1
			var c := ways[k + 1] * step.length() * 1.1
			if a == Vector2.ZERO and c == Vector2.ZERO:
				line.push_back(at[k + 1])
			else:
				if a == Vector2.ZERO:
					a = 1.5 * step - .5 * c
				elif c == Vector2.ZERO:
					c = 1.5 * step - .5 * a
				for j in range(1, steps + 1):
					line.push_back(at[k].bezier_interpolate(at[k] + a / 3, at[k + 1] - c / 3, at[k + 1], float(j) / steps))
			if apart or ways[k + 1] == Vector2.ZERO or k == n - 2:
				lines.push_back(line)
				line = PackedVector2Array([at[k + 1]])
	return lines


# One line of chalk, with the dust it leaves beside it.
static func draw(b: Fittings, path: PackedVector2Array, tint: Color, width := .0115, z := .0020) -> void:
	stroke(b, path, width * 1.75, z - .0009, SLATE.lerp(tint, .17))
	stroke(b, path, width, z, tint)


# Words by hand, as large as the box allows and in its middle, like the type of Batch.lettering().
static func chalk(b: Fittings, words: String, at: Vector2, width: float, height: float, tint: Color) -> void:
	var lines: Array[PackedVector2Array] = []
	var x := 0.0
	for i in words.length():
		if words[i] == " ":
			x += .36
			continue
		var letter := pen(words[i])
		var low := INF
		var high := -INF
		for line in letter:
			for p in line:
				low = minf(low, p.x)
				high = maxf(high, p.x)
		for line in letter:
			lines.push_back(Transform2D(0.0, Vector2(x - low, .016 * sin(i * 2.3 + words.length()))) * line)
		x += high - low + .21
	var size := minf(width / (x - .21), height)
	for line in lines:
		draw(b, Transform2D(0.0, Vector2.ONE * size, 0.0, at - Vector2(x - .21, 1) * size * .5) * line, tint, clampf(.1 * size, .0090, .0135))


# The slate, with what the felt leaves behind: long soft sweeps, and none along the edge.
static func slate(b: Fittings, area: Rect2, z: float, ground: Color) -> void:
	var first := b._points.size()
	var columns := roundi(area.size.x / .075)
	var rows := roundi(area.size.y / .06)
	for j in rows + 1:
		for i in columns + 1:
			b._points.push_back(b.frame * Vector3(area.position.x + area.size.x * i / columns, area.position.y + area.size.y * j / rows, z))
			b._normals.push_back(b.frame.basis.z)
			b._colors.push_back(ground)
			if i > 0 and j > 0:
				var c := b._points.size() - 1
				b._triangle(c - columns - 2, c - columns - 1, c)
				b._triangle(c - columns - 2, c, c - 1)
	if b.made:
		b._piece(first, Vector3.RIGHT, true)
	for i in b._points.size() - first:
		var p := Vector2(i % (columns + 1) / float(columns), floorf(i / float(columns + 1)) / rows)
		var dust := 0.0
		for k in 9:
			var middle := fposmod(.17 + .62 * k, 1.0)
			var along := (p.x - middle) / (.13 + .05 * sin(k * 2.1))
			var off := (p.y - .10 - .1 * k - .055 * sin(along * 2.2 + k)) / (.060 + .018 * sin(k * 1.3))
			dust += (.55 + .45 * sin(k * 4.7)) * smoothstep(1.0, .25, absf(off)) * smoothstep(1.0, .45, absf(along))
		var rim := minf(minf(p.x, 1.0 - p.x) * area.size.x, minf(p.y, 1.0 - p.y) * area.size.y)
		b._colors[first + i] = ground.lerp(IVORY, .10 * minf(dust, 1.4) * smoothstep(0.0, .14, rim))
