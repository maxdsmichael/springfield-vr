# Interior enamel signs and chalk. Distances follow the room specs, measured
# east, north and up from each lot's inside southwest floor corner.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const INK: Color = Color("282337")
const IVORY: Color = Color("fff0c6")
const GOLD: Color = Color("f5bc47")
const BLUE: Color = Color("275676")
const GREEN: Color = Color("19534e")
const RED: Color = Color("88354a")
const MINT: Color = Color("9de5cf")
const SOUTH: Vector3 = Vector3.BACK

var _paint: StandardMaterial3D = StandardMaterial3D.new()
var _b: Batch
var _origin: Vector3
var _district: String = ""
var _live: MeshInstance3D
var _dark: MeshInstance3D


func setup(app: Node, lots: Array) -> void:
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.roughness = 0.86
	for site: Dictionary in lots:
		if site.id not in ["school", "plant", "plant-office"]:
			continue
		var rect: Rect2 = site.rect
		_origin = Vector3(rect.position.x, site.floor, rect.end.y)
		_b = Batch.new()
		match site.id:
			"school":
				_school()
			"plant":
				_district = site.block
				_plant()
				var grid: Variant = app.get("grid")
				if grid:
					grid.power_changed.connect(_power)
					_power(_district, grid.has_power(grid.index_of("plant")))
				else:
					_power(_district, false)
			"plant-office":
				_mount(6, 0, 2.55, Vector3.FORWARD)
				_plate(1.82, 0.29, RED, GOLD)
				_text("SECTOR 7G", 0, 0, 1.3, 0.155, IVORY)
		_b.bake(self, site.id + " signs", _paint, 56)
	_b = null


# Batch draws its front faces toward local +Z. Up cross normal is the
# reader's right, even for a plaque on either side of the hallway.
func _mount(east: float, north: float, height: float, normal: Vector3 = SOUTH) -> void:
	var at: Vector3 = _origin + Vector3(east, height, -north)
	_b.frame = Transform3D(Basis(Vector3.UP.cross(normal), Vector3.UP, normal), at)


func _text(words: String, x: float, y: float, width: float, h: float, color: Color, z: float = 0.032) -> void:
	_b.lettering(words, Vector3(x, y, z), width, h, color)


func _plate(w: float, h: float, face: Color, rim: Color = INK) -> void:
	_b.box(Vector3(0, 0, 0.012), Vector3(w, h, 0.024), rim)
	_b.panel(0, 0, 0.027, w - 0.032, h - 0.032, face)
	for side: float in [-1.0, 1.0]:
		_b.panel(side * (w * 0.5 - 0.036), 0, 0.03, 0.014, 0.014, rim)


func _arrow(x: float, y: float, angle: float, size: float, color: Color) -> void:
	var saved: Transform3D = _b.frame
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


func _school() -> void:
	_mount(8.848, 2.72, 1.55, Vector3.RIGHT)
	_text("PRINCIPAL'S", 0.0, 0.058, 0.55, 0.088, INK, 0.006)
	_text("OFFICE", 0.0, -0.066, 0.40, 0.075, RED, 0.006)
	# Both entrances lead to the same class. Fix the signs above the
	# transoms, clear of the hinged door and its small host at 3.08 m.
	for north: float in [2.35, 9.71]:
		_mount(13.2, north, 3.37, Vector3.LEFT)
		_plate(1.18, 0.29, BLUE)
		_text("GRADE 4", 0.0, 0.0, 0.9, 0.16, IVORY)
	_mount(11.0, 0.88, 2.89)
	_hang(3.45, 0.47, 1.11, GREEN)
	_arrow(-1.47, 0.0, PI, 0.25, GOLD)
	_text("OFFICE", -0.72, 0.0, 1.04, 0.19, IVORY)
	_b.panel(0.0, 0.0, 0.032, 0.016, 0.30, IVORY)
	_text("GRADE 4", 0.72, 0.0, 1.06, 0.19, IVORY)
	_arrow(1.47, 0.0, 0.0, 0.25, GOLD)
	_mount(11.0, 15.0, 2.62)
	_plate(2.34, 0.42, BLUE)
	_text("PLAYGROUND", -0.14, 0.0, 1.73, 0.20, IVORY)
	_arrow(0.95, 0.0, PI * 0.5, 0.22, GOLD)
	_lesson()
	_alphabet_strip()
	_classroom_details()


func _classroom_details() -> void:
	# Inlaid linoleum changes the finish, keeping the same collision floor for the stools.
	_mount(17.66, 5.74, 0.002)
	_b.frame.basis = Basis(Vector3.RIGHT, -PI * 0.5)
	_b.panel(0, 0, 0, 8.68, 11.48, Color("9e5560"))
	_mount(13.79, 11.42, 2.83)
	_b.box(Vector3(-0.27, -0.38, 0.035), Vector3(0.035, 1.58, 0.035), GOLD)
	for i: int in 13:
		_b.panel(0.205, 0.27 - 0.043 * float(i), 0.045, 0.91, 0.043,
				Color("ad3349") if i % 2 == 0 else IVORY)
	_b.panel(-0.067, 0.141, 0.049, 0.365, 0.301, Color("353e72"))
	for row: int in 9:
		for col: int in 6 - (row % 2):
			_b.panel(-0.217 + float(col) * 0.06 + float(row % 2) * 0.03, 0.265 - float(row) * 0.031,
					0.053, 0.015, 0.015, IVORY)
	# Stagger the shade pulls along the window wall.
	for i: int in 4:
		var north: float = [1.525, 3.455, 5.385, 10.09][i]
		var width: float = 1.97 if i == 3 else 1.81
		var drop: float = [0.35, 0.53, 0.32, 0.72][i]
		var cloth_h: float = drop - 0.0165
		_mount(21.893, north, 3.43, Vector3.LEFT)
		_b.box(Vector3(0, 0, 0.018), Vector3(width, 0.076, 0.085), Color("563a41"))
		_b.box(Vector3(0, -0.5 * cloth_h, 0.037), Vector3(width - 0.04, cloth_h, 0.008), Color("e1be89"))
		_b.box(Vector3(0, -drop, 0.04), Vector3(width - 0.03, 0.033, 0.021), Color("9d6848"))
		_b.box(Vector3(0, -drop - 0.072, 0.041), Vector3(0.009, 0.112, 0.009), IVORY)
		_b.box(Vector3(0, -drop - 0.154, 0.042), Vector3(0.029, 0.052, 0.028), IVORY)
	_mount(14.02, 0.06, 2.184, Vector3.FORWARD)
	_b.box(Vector3(0.0, 0.0, 0.026), Vector3(1.07, 0.064, 0.052), Color("563a41"))
	for east_bank: float in [16.605, 19.795]:
		_mount(east_bank, 0.065, 2.71, Vector3.FORWARD)
		_b.box(Vector3(0.0, 0.0, 0.028), Vector3(2.82, 0.068, 0.056), Color("563a41"))
	# Exercise books left in the rear row. Keep the front desks clear for the loose props.
	for i: int in [0, 2, 4, 5]:
		var col: int = i % 3
		_mount(15.5 + 2.1 * float(col), 2.45 if i < 3 else 4.8, 0.68)
		_b.frame.basis = Basis(Vector3.UP, -0.125 if i == 0 else 0.14)
		var tint: Color = [GOLD, MINT, BLUE][col]
		_b.box(Vector3.UP * 0.009, Vector3(0.19, 0.018, 0.25), IVORY)
		_b.box(Vector3.UP * 0.020, Vector3(0.196, 0.004, 0.254), tint)
		_b.box(Vector3(-0.094, 0.012, 0), Vector3(0.012, 0.024, 0.255), INK)
		_b.box(Vector3(0, 0.023, -0.059), Vector3(0.11, 0.002, 0.041), IVORY)


func _lesson() -> void:
	_mount(17.6, 11.45, 1.56)
	var smudge: Color = Color("284a3e")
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
	var centers: Array[float] = [15.2, 16.14, 17.08, 18.02, 18.96, 19.95]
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
	var indicator: Batch = Batch.new()
	indicator.frame = _b.frame
	indicator.box(Vector3(0.68, 0, 0.036), Vector3(0.068, 0.068, 0.018), tint)
	indicator.lettering(words, Vector3(0.936, 0, 0.032), 0.345, 0.068, tint)
	indicator.bake(self, "District " + words, _paint, 35)
	return get_child(get_child_count() - 1) as MeshInstance3D


func _power(block: String, powered: bool) -> void:
	if block == _district:
		_live.visible = powered
		_dark.visible = not powered
