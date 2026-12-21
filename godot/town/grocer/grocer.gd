# Printed faces on the fixed shop fittings. The live cans, crates, counter
# purchases and cupboard doors keep their original space and collision.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const INK := Color("272039")
const CREAM := Color("fff0c4")
const SUN := Color("ffd445")
const RED := Color("cb313e")
const TEAL := Color("086968")
const BLUE := Color("215da3")
const PINK := Color("ff8ba2")
const ICE := Color("c7f1ed")
const LEAF := Color("689f39")
const PLUM := Color("673681")
const ORANGE := Color("ea672e")
const FOIL := Color("f9fff7")
const PACKS := [SUN, ORANGE, BLUE, PLUM, LEAF, RED, RED, LEAF, SUN, BLUE, ORANGE, BLUE, SUN, LEAF]
const NAMES := ["YAWN", "PFFT!", "WAVE", "PLUM", "LEAF", "ZAP!", "OOPS", "PEAS", "POOF", "FIZZ", "ZEST", "MILK", "SUN", "LIME"]

# One fixed multipack per record. East face, south and north ends, shelf
# height, top and facing. The last three rows are in the open dairy case.
const ROWS := [
	[5.76, 2.80, 3.60, 1.00, 1.28, 1], [5.76, 3.80, 4.65, 1.00, 1.26, 1],
	[5.76, 5.60, 6.50, 1.00, 1.30, 1], [5.14, 3.10, 4.10, 1.00, 1.28, -1],
	[5.14, 5.20, 6.30, 0.58, 0.86, -1], [5.78, 4.90, 5.95, 0.58, 0.88, 1],
	[8.24, 2.85, 3.75, 1.00, 1.29, -1], [8.24, 4.10, 5.05, 1.00, 1.26, -1],
	[8.24, 5.85, 6.80, 1.00, 1.30, -1], [8.88, 3.00, 4.15, 0.58, 0.88, 1],
	[8.86, 5.40, 6.50, 1.00, 1.27, 1], [13.42, 3.60, 4.55, 0.42, 0.74, -1],
	[13.48, 1.75, 2.45, 0.96, 1.24, -1], [13.48, 2.50, 3.45, 1.48, 1.76, -1]
]

var _b: Batch
var _origin: Vector3


func setup(_app: Node, lots: Array) -> void:
	for site: Dictionary in lots:
		if site.id != "kwik":
			continue
		var rect: Rect2 = site.rect
		_origin = Vector3(rect.position.x, site.floor, rect.end.y)
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.roughness = 0.86
		_b = Batch.new()
		_back_wall()
		_endcap(5.45, false)
		_endcap(8.55, true)
		_drinks()
		_b.bake(self, "Shop displays", paint, 32)
		_b = Batch.new()
		for i in ROWS.size():
			_cartons(i)
		_checkout()
		_b.bake(self, "Package printing", paint, 22)
		_b = null
		return


func _at(x: float, north: float, up: float, face := Vector3.BACK) -> void:
	_b.frame = Transform3D(Basis(Vector3.UP.cross(face), Vector3.UP, face), _origin + Vector3(x, up, -north))


func _type(words: String, x: float, y: float, z: float, width: float, height: float, ink: Color) -> void:
	_b.lettering(words, Vector3(x, y, z), width, height, ink)


func _seal(x: float, y: float, depth: float, radius: float, ink: Color, burst := false) -> void:
	var center := Vector3(x, y, depth)
	var count := 24 if burst else 16
	var last := center + Vector3.RIGHT * radius
	for i in range(1, count + 1):
		var angle := TAU * i / count
		var r := radius * (0.77 if burst and i % 2 == 1 else 1.0)
		var point := center + Vector3(cos(angle), sin(angle), 0) * r
		_b.face(center, last, point, ink)
		last = point


func _back_wall() -> void:
	_at(7, 9.152, 2.43)
	_type("EXIT", 0, 0, 0.004, 0.39, 0.11, FOIL)
	_at(7, 9.205, 1.21)
	_b.box(Vector3(0, 0, 0.007), Vector3(0.82, 0.26, 0.014), INK)
	_b.panel(0, 0, 0.016, 0.79, 0.23, CREAM)
	_type("STOCKROOM", 0, 0.036, 0.019, 0.714, 0.092, INK)
	_type("STAFF ONLY", 0, -0.064, 0.019, 0.435, 0.052, RED)

	# Posters fit between the steel racks and the door casing, below the
	# fascia and clear of the smoke detector on the left.
	_at(5.12, 9.24, 1.55)
	_poster(TEAL)
	_type("YESTERDAY'S", 0, 0.56, 0.008, 1.18, 0.135, CREAM)
	_type("DONUTS", 0, 0.32, 0.008, 1.14, 0.214, SUN)
	_seal(-0.15, -0.19, 0.008, 0.346, INK)
	_seal(-0.15, -0.19, 0.009, 0.323, ORANGE)
	_seal(-0.15, -0.154, 0.010, 0.283, PINK)
	_seal(-0.15, -0.17, 0.011, 0.108, INK)
	_seal(-0.15, -0.182, 0.012, 0.083, TEAL)
	for i in 12:
		var angle := i * TAU / 12
		_b.panel(-0.15 + cos(angle) * 0.21, -0.154 + sin(angle) * 0.21, 0.013,
				0.046 if i % 2 else 0.018, 0.018 if i % 2 else 0.046, SUN if i % 3 else BLUE)
	_seal(0.345, -0.26, 0.015, 0.305, SUN, true)
	_type("50%", 0.345, -0.21, 0.017, 0.366, 0.15, RED)
	_type("OFF", 0.345, -0.359, 0.017, 0.21, 0.076, INK)
	_type("A DAY MORE FLAVOR", 0, -0.633, 0.008, 1.12, 0.082, FOIL)

	_at(8.82, 9.24, 1.55)
	_poster(RED)
	_type("BIG SIP", 0, 0.51, 0.008, 1.12, 0.245, CREAM)
	_seal(0, -0.09, 0.009, 0.446, SUN, true)
	_b.face(Vector3(-0.14, -0.402, 0.01), Vector3(0.14, -0.402, 0.01),
			Vector3(0.20, 0.16, 0.01), BLUE, Vector3(-0.20, 0.16, 0.01))
	_b.panel(0.055, 0.25, 0.011, 0.035, 0.18, TEAL)
	_b.panel(0, 0.155, 0.012, 0.46, 0.055, FOIL)
	_type("FIZZ", 0, -0.07, 0.013, 0.305, 0.13, FOIL)
	_type("TINY CUP SOLD SEPARATELY", 0, -0.62, 0.01, 1.18, 0.079, CREAM)


func _poster(tint: Color) -> void:
	_b.panel(0, 0, 0.002, 1.44, 1.57, CREAM)
	_b.panel(0, 0, 0.005, 1.37, 1.5, tint)
	for side: float in [-1.0, 1.0]:
		_b.panel(side * 0.62, 0.766, 0.008, 0.084, 0.065, Color("ddbe8c"))


func _endcap(x: float, sour: bool) -> void:
	_at(x, 2.5, 0.76)
	var tint := TEAL if sour else PLUM
	var pop := SUN if sour else PINK
	_b.panel(0, 0, 0.003, 0.73, 1.18, CREAM)
	_b.panel(0, 0, 0.006, 0.695, 1.145, tint)
	_type("SOUR" if sour else "SUGAR", 0, 0.421, 0.009, 0.594, 0.157, pop)
	_type("POWER" if sour else "RUSH", 0, 0.263, 0.009, 0.577, 0.108, FOIL)
	# Shallow stepped candy trays stop within 48 mm of the steel end.
	for level in 2:
		var y := -0.014 - 0.264 * level
		for i in 4:
			var u := (i - 1.5) * 0.154
			var color: Color = [RED, LEAF, BLUE, ORANGE, PLUM][(level + i + int(sour)) % 5]
			_b.box(Vector3(u, y, 0.021), Vector3(0.141, 0.221, 0.03), color)
			_b.panel(u, y + 0.089, 0.038, 0.132, 0.014, pop)
			_seal(u, y + 0.012, 0.039, 0.057, CREAM, true)
			_type("!" if sour else "?", u, y + 0.012, 0.041, 0.049, 0.061, INK)
		_b.box(Vector3(0, y - 0.105, 0.027), Vector3(0.656, 0.038, 0.042), INK)
	_type("2 FOR $1" if sour else "3 FOR $2", 0, -0.478, 0.009, 0.52, 0.101, SUN)

func _cartons(index: int) -> void:
	var row: Array = ROWS[index]
	var center: float = (row[1] + row[2]) / 2
	var height: float = row[4] - row[3]
	var normal := Vector3.RIGHT if row[5] > 0 else Vector3.LEFT
	_at(row[0], center, row[3] + height * 0.5, normal)
	var count := 4 if index % 3 else 5
	var pitch: float = (row[2] - row[1] - 0.012) / count
	var color: Color = PACKS[index]
	for i in count:
		var u := (i - 0.5 * (count - 1)) * pitch
		var trim := CREAM if (i + index) % 2 else SUN
		_b.panel(u, 0, 0.002, pitch, height - 0.009, INK)
		_b.panel(u, 0, 0.004, pitch - 0.01, height - 0.019, color.lightened(0.09 * (i % 2)))
		_b.panel(u, height * 0.36, 0.006, pitch - 0.01, 0.011, trim)
		_b.panel(u, height * 0.155, 0.006, pitch - 0.016, 0.065, INK)
		_type(NAMES[index], u, height * 0.155, 0.008, pitch - 0.033, 0.044, FOIL)
		_seal(u, -0.047, 0.006, 0.044, trim, index % 2 == 0)
		if index % 3 == 1:
			_b.panel(u, -0.047, 0.008, 0.012, 0.046, color)
		else:
			_seal(u, -0.047, 0.008, 0.018, color)
		_b.panel(u, -height * 0.365, 0.006, pitch * 0.59, 0.008, trim)
	if index >= 11:
		return
	# Clip to the actual red price rail, which steps back at the top tier.
	var high: bool = row[3] == 1.0
	var spine := 5.45 if index < 6 else 8.55
	_at(spine + row[5] * (0.368 if high else 0.388), center, 0.98 if high else 0.56, normal)
	_b.box(Vector3(0, -0.021, 0.004), Vector3(0.213, 0.07, 0.008), SUN)
	_b.panel(-0.061, -0.021, 0.009, 0.083, 0.063, RED)
	_type("SALE", -0.061, -0.021, 0.011, 0.072, 0.028, FOIL)
	_type(["99¢", "$1.29", "$1.99"][index % 3], 0.041, -0.021, 0.011, 0.101, 0.04, INK)


func _drinks() -> void:
	_at(13.06, 3.2, 2.13, Vector3.LEFT)
	_type("DAIRY   •   COLD DRINKS", 0, 0, 0.006, 2.78, 0.147, FOIL)
	_at(13.08, 6.95, 2.22, Vector3.LEFT)
	_type("SODA   •   ICE   •   MORE SODA", 0, 0, 0.006, 3.15, 0.136, FOIL)
	# Flat printed cooler graphics. The original vertical handles and the
	# white reflection patches stay in front, outside the printed areas.
	for door in 3:
		_at(13.15, 5.75 + 1.2 * door, 1.15, Vector3.LEFT)
		var color: Color = [RED, TEAL, PLUM][door]
		_b.panel(0, 0.778, 0.003, 0.95, 0.188, color)
		_type(["CHERRY", "LIME", "BERRY"][door], 0, 0.778, 0.006, 0.78, 0.104, FOIL)
		for level in 2:
			var y := -0.628 + level * 0.389
			_b.panel(0, y - 0.153, 0.002, 1.059, 0.031, BLUE)
			for i in 5:
				var x := (i - 2) * 0.19
				_b.panel(x, y, 0.003, 0.147, 0.268, color)
				_b.panel(x, y + 0.132, 0.004, 0.135, 0.016, ICE)
				_b.panel(x, y - 0.126, 0.004, 0.13, 0.015, ICE)
				_b.panel(x - 0.05, y, 0.004, 0.011, 0.22, color.lightened(0.42))
				_seal(x, y, 0.005, 0.058, CREAM)
				_b.face(Vector3(x - 0.026, y - 0.035, 0.006), Vector3(x + 0.03, y, 0.006),
						Vector3(x + 0.026, y + 0.035, 0.006), color, Vector3(x - 0.03, y, 0.006))
	_at(0, 6.64, 2.19, Vector3.RIGHT)
	_b.box(Vector3(0, 0, 0.016), Vector3(3.25, 0.51, 0.032), INK)
	_b.panel(-0.801, 0, 0.036, 1.57, 0.442, BLUE)
	_b.panel(0.801, 0, 0.036, 1.57, 0.442, RED)
	_type("BRAIN FREEZE", -0.801, 0.047, 0.04, 1.42, 0.156, FOIL)
	_type("CHERRY  /  LIME", -0.801, -0.116, 0.04, 1.09, 0.082, ICE)
	_type("HOT COFFEE", 0.801, 0.047, 0.04, 1.4, 0.152, CREAM)
	_type("AWAKE BY NOON", 0.801, -0.116, 0.04, 1.07, 0.082, SUN)


func _checkout() -> void:
	for i in 5:
		var center: float = [1.975, 2.40, 2.825, 2.11, 2.70][i]
		_at(4.16, center, 0.65 if i < 3 else 0.38, Vector3.RIGHT)
		var width := 0.319 if i < 3 else 0.437
		_b.panel(0, 0, 0.003, width, 0.088, CREAM)
		_type(["ZIP", "POP", "ZOW!", "LAST BITE", "ONE MORE"][i], 0, 0, 0.006, width * 0.89, 0.064, INK)
