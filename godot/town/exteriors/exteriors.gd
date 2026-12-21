extends Node3D
## Street architecture, drawn once at boot. Collision belongs to the town.

const Batch = preload("res://town/exteriors/batch.gd")
const INK := Color("#301d30")
const CREAM := Color("#ffedca")
const METAL := Color("#647286")
const GOLD := Color("#f4b347")
const WALLS := ["ed9f84", "ffc975", "abd4bc", "df91af", "9ebae2", "dabe97", "c6a5d9", "ffdeb2"]
const ROOFS := ["78494a", "625478", "336b74", "af5440", "735240"]
const PAINT := {
	"flanders": ["a3bd84", "6d4961"], "milhouse": ["d99a81", "427473"],
	"moes": ["72607d", "56324b"], "kwik": ["ffe0a0", "27806c"],
	"plant": ["aeabc5", "575076"], "plant-office": ["96b5c8", "475474"],
	"school": ["d58968", "644851"], "mansion": ["f2cf92", "47726d"]
}
const SHOPS := ["BAGELS", "ACE AUTO", "RECORDS", "BOOKS", "SUNNY LAUNDRY", "PIZZA", "FLOWERS"]

var paint := StandardMaterial3D.new()
var _shell: Batch
var _detail: Batch
var _rng := RandomNumberGenerator.new()
var _wall: Color
var _roof: Color
var _kind: String


func setup(_app: Node, lots: Array) -> void:
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 1
	var blocks := {}
	for lot: Dictionary in lots:
		if lot.id == "home":
			continue
		if not blocks.has(lot.block):
			blocks[lot.block] = []
		blocks[lot.block].append(lot)
	for block in blocks:
		_shell = Batch.new()
		_detail = Batch.new()
		for lot: Dictionary in blocks[block]:
			_build(lot)
		_shell.bake(self, "Buildings " + str(block), paint, 0)
		_detail.bake(self, "Trim " + str(block), paint, 128)
	_shell = null
	_detail = null


func _build(lot: Dictionary) -> void:
	_kind = lot.kind
	_rng.seed = hash(lot.id)
	_wall = Color(WALLS[_rng.randi() % WALLS.size()])
	_roof = Color(ROOFS[_rng.randi() % ROOFS.size()])
	if PAINT.has(_kind):
		_wall = Color(PAINT[_kind][0])
		_roof = Color(PAINT[_kind][1])
	var rect: Rect2 = lot.rect
	var center := Vector3(rect.get_center().x, lot.floor, rect.get_center().y)
	var h: float = lot.height
	var w := rect.size.x
	var d := rect.size.y
	var house := _kind in ["house", "milhouse", "flanders"]
	var front := Vector3.BACK if lot.front == "south" else Vector3.FORWARD
	for normal: Vector3 in [front, -front, Vector3.LEFT, Vector3.RIGHT]:
		var horizontal := normal.x == 0
		var span := w if horizontal else d
		var inset := 0.065 if lot.special else 0.0
		var origin := center + normal * ((d if horizontal else w) * 0.5 + inset)
		_shell.frame = Transform3D(Basis(Vector3.UP.cross(normal), Vector3.UP, normal), origin)
		_detail.frame = _shell.frame
		var is_front := normal == front
		var opening: bool = is_front and lot.special and _kind != "plant-office"
		if _kind in ["school", "plant"] and normal == Vector3.FORWARD:
			opening = true
		var door := -8.0 if _kind == "plant" and not is_front else 0.0
		if _kind == "moes" and is_front:
			door = lot.entry.x - center.x
		if _kind == "plant-office" and normal == Vector3.BACK:
			continue
		_facade(span + inset * 2, h, opening, is_front and _kind != "plant-office", door, house)
		if _kind == "plant-office" and normal == Vector3.FORWARD:
			_sign("EXECUTIVE OFFICE", 0, 3, 5, 0.78, _roof, CREAM)
		if is_front and _kind != "plant-office":
			_shell.frame.origin.x += door
			_detail.frame = _shell.frame
			_front(span, h, house)
	_shell.frame = Transform3D(Basis.IDENTITY, center)
	_detail.frame = _shell.frame
	if house or _kind == "mansion":
		_pitched(w, h, d)
	else:
		_flat(w, h, d)
	_drain(lot.outlet - center, h)
	if _kind == "plant":
		for x in [-11.0, 20.0]:
			_tower(Vector3(x, 0, -36))


func _facade(span: float, h: float, opening: bool, street: bool, door: float, house: bool) -> void:
	var clear := 1.0 if opening else 0.0
	for side in [-1.0, 1.0]:
		var width: float = span * 0.5 - door * side - clear
		var x: float = door + side * (clear + width * 0.5)
		_shell.panel(x, h * 0.5, 0, width, h, _wall)
		_shell.panel(x, 0.17, 0.012, width, 0.34, _wall.darkened(0.32))
		_detail.panel(x, 0.35, 0.017, width, 0.03, INK)
	if opening:
		_shell.panel(door, (h + 2.3) / 2, 0, 2, h - 2.3, _wall)
	_shell.panel(0, h - 0.12, 0.018, span, 0.24, _wall.darkened(0.24))
	for side in [-1, 1]:
		_detail.panel(side * (span / 2 - 0.09), h / 2, 0.024, 0.18, h, _wall.darkened(0.16))
	var floors := maxi(1, roundi(h / 3.15))
	var shop := _kind in ["shop", "kwik", "moes"]
	var bay := 3.45 if house or shop else 2.65
	var count := maxi(2, floori((span - 1.0) / bay))
	var pitch := (span - 1.0) / count
	for level in floors:
		if level > 0:
			_shell.panel(0, level * h / floors, 0.026, span, 0.13, _roof)
		if level == 0 and (street or opening):
			# Divide each side independently so even a narrow house gets front windows.
			for side in [-1, 1]:
				var run: float = span / 2 - side * door - 1.95
				if run < 0.94 or (_kind == "plant" and not street and side < 0):
					continue
				var bays := maxi(1, roundi(run / bay))
				var size := run / bays
				for j in bays:
					var x: float = door + side * (1.37 + (j + 0.5) * size)
					if _kind == "plant" and not street and absf(x - door) < 7.25:
						continue
					if _kind == "warehouse":
						_shutter(x, size * 0.89)
					else:
						var width := minf(2.85 if shop else 1.45, size - (0.72 if house else 0.22))
						_window(x, 1.48, width, 1.73 if shop else 1.28, house)
			continue
		for i in count:
			var x := pitch * (i - (count - 1) * 0.5)
			var width := minf(2.85 if shop else 1.45, pitch * (0.84 if shop else 0.61))
			if _kind == "plant" and opening and not street and absf(x - door) < width / 2 + 6.1:
				continue
			if street and level > 0 and absf(x) < 3.6 and _kind in ["mansion", "plant"]:
				continue
			if _kind == "warehouse" and level == 0:
				if not street and i % 2 == 0:
					_shutter(x, pitch * 0.91)
				continue
			var y := level * h / floors + 1.48
			_window(x, y, width, 1.73 if shop else 1.28, house)
	if street or (opening and _kind != "plant"):
		_entry(door, opening)


func _window(x: float, y: float, w: float, h: float, house: bool) -> void:
	var glass := Color("#80bbce")
	if _kind == "moes":
		glass = Color("#d98274")
	elif _kind in ["office", "plant-office", "plant"]:
		glass = Color("#5386a4")
	elif _rng.randf() < 0.2:
		glass = Color("#ffce85")
	_shell.panel(x, y, 0.032, w, h, INK)
	_shell.panel(x, y, 0.043, w - 0.09, h - 0.09, CREAM)
	_shell.panel(x, y, 0.055, w - 0.22, h - 0.22, glass)
	_detail.panel(x, y, 0.063, 0.055, h - 0.2, INK)
	_detail.panel(x, y + h * 0.13, 0.071, w - 0.2, 0.052, INK)
	_detail.box(Vector3(x, y - h / 2, 0.076), Vector3(w + 0.14, 0.085, 0.18), CREAM)
	if _kind == "moes":
		for i in 3:
			var a := Vector3(x + (i - 1) * (w - 0.26) / 3, y, 0.08)
			var right := Vector3((w - 0.26) / 6, 0, 0)
			var up := Vector3(0, h * 0.4, 0)
			_detail.face(a - up, a + right, a + up, Color("#ffbf6a"), a - right)
	else:
		var a := Vector3(x - w * 0.39, y - h * 0.04, 0.059)
		var rise := Vector3(w * 0.19, h * 0.32, 0)
		var line := Vector3(w * 0.065, 0, 0)
		_detail.face(a, a + line, a + rise + line, glass.lightened(0.46), a + rise)
	if house:
		for side in [-1, 1]:
			var sx: float = x + side * (w / 2 + 0.16)
			_detail.panel(sx, y, 0.039, 0.28, h, _roof)
			for i in 5:
				_detail.panel(sx, y + (i - 2) * 0.21, 0.048, 0.21, 0.033, _roof.darkened(0.3))
	if _kind in ["kwik", "shop"]:
		_detail.panel(x, y - 0.5, 0.08, w - 0.25, 0.05, INK)
		for i in 6:
			var sx := x + (i - 2.5) * (w - 0.4) / 6
			var size := _rng.randf_range(0.23, 0.49)
			_detail.panel(sx, y - 0.48 + size / 2, 0.084, (w - 0.6) / 6, size, Color(WALLS[i]))
			_detail.panel(sx, y - 0.36, 0.091, (w - 0.85) / 6, 0.065, CREAM)


func _entry(x: float, opening: bool) -> void:
	var half := 1.0 if opening else 0.57
	for side in [-1, 1]:
		_detail.box(Vector3(x + side * (half + 0.07), 1.15, 0.059),
				Vector3(0.14, 2.3, 0.13), _roof)
	_shell.box(Vector3(x, 2.38, 0.067), Vector3(2 * half + 0.34, 0.16, 0.15), _roof)
	if not opening:
		_shell.panel(x, 1.15, 0.045, half * 2, 2.3, INK)
		_shell.panel(x, 1.13, 0.054, half * 2 - 0.08, 2.24, _roof.lightened(0.19))
		_detail.panel(x, 1.69, 0.07, 0.76, 0.68, CREAM)
		_detail.panel(x, 1.69, 0.08, 0.66, 0.58, Color("#89b4cc"))
		_detail.panel(x, 0.64, 0.07, 0.76, 0.92, _roof)
		_detail.box(Vector3(x + 0.43, 1.05, 0.1), Vector3(0.085, 0.085, 0.12), GOLD)
	_detail.box(Vector3(x - half - 0.32, 1.98, 0.08), Vector3(0.18, 0.32, 0.18), INK)
	_detail.box(Vector3(x - half - 0.32, 1.98, 0.125), Vector3(0.19, 0.22, 0.17), CREAM)


func _shutter(x: float, w: float) -> void:
	_shell.panel(x, 1.25, 0.034, w, 2.5, INK)
	_shell.panel(x, 1.2, 0.05, w - 0.13, 2.4, METAL)
	for i in 12:
		_detail.panel(x, i * 0.2 + 0.1, 0.06, w - 0.15, 0.027, METAL.lightened(0.25))


func _sign(words: String, x: float, y: float, width: float, height: float,
		background: Color, letters: Color, z := 0.32) -> void:
	var depth := z + 0.01 if z < 1.0 else 0.08
	_shell.box(Vector3(x, y, z - 0.5 * depth), Vector3(width, height, depth), INK)
	_shell.panel(x, y, z + 0.012, width - 0.08, height - 0.08, background)
	_detail.lettering(words, Vector3(x, y, z + 0.027), width * 0.89, height * 0.69, letters)


func _front(w: float, h: float, house: bool) -> void:
	if house:
		var aw := 1.48 if _kind == "flanders" else 1.23
		_shell.box(Vector3(0, 2.53, 0.5), Vector3(aw * 2, 0.13, 1.05), CREAM)
		_shell.face(Vector3(-aw, 2.59, 1.025), Vector3(aw, 2.59, 1.025),
				Vector3(0, 3.27, 1.025), _wall)
		_shell.face(Vector3(aw, 2.59, -0.065), Vector3(-aw, 2.59, -0.065),
				Vector3(0, 3.27, -0.065), _wall)
		for side in [-1, 1]:
			var saved := _shell.frame
			_shell.frame = saved * Transform3D(Basis(Vector3.BACK, -side * atan2(0.68, aw)),
					Vector3(side * aw / 2, 2.96, 0.5))
			_shell.box(Vector3.ZERO, Vector3(Vector2(aw, 0.68).length() + 0.15, 0.11, 1.16), _roof)
			_shell.frame = saved
		if _kind in ["milhouse", "flanders"]:
			_sign("740" if _kind == "flanders" else "316", 0, 2.78, 0.65, 0.33, _roof, CREAM, 1.045)
		return
	match _kind:
		"school":
			_sign("SPRINGFIELD ELEMENTARY", 0, 3.26, 9.7, 1.08, CREAM, INK)
			_shell.box(Vector3(0, 2.58, 0.65), Vector3(6.4, 0.18, 1.38), _roof)
			_clock(h)
		"kwik":
			for i in 3:
				_shell.box(Vector3(0, 2.74 + i * 0.23, 0.16), Vector3(w + 0.22, 0.23, 0.37),
						[Color("#208569"), GOLD, Color("#d55144")][i])
			_sign("KWIK-E-MART", 0, 3.25, 6.8, 1.22, CREAM, Color("#b7352e"), 0.52)
			_sign("24 HRS", -2.4, 1.68, 1.13, 0.46, _roof, CREAM)
		"moes":
			_sign("MOE'S", 0, 3.18, minf(w - 0.5, 4.1), 1.16, INK, Color("#ff8fb9"))
			_sign("OPEN", 2.52, 1.57, 0.95, 0.44, INK, GOLD)
		"mansion":
			_portico(h)
		"plant":
			_sign("SPRINGFIELD NUCLEAR POWER", 0, 3.62, 13, 1.4, _roof, CREAM)
			_sign("SECTOR 7G", 0, 2.66, 2.7, 0.43, GOLD, INK)
		"shop":
			_sign(SHOPS[_rng.randi() % SHOPS.size()], 0, 3.36, minf(6, w - 0.7), 0.84, _roof, CREAM)
			var stripes := ceili(w * 2)
			for i in stripes:
				var dx := w / stripes
				var a := Vector3((i - stripes * 0.5) * dx, 2.88, 0)
				var b := a + Vector3(0, -0.34, 0.89)
				var step := Vector3(dx, 0, 0)
				var color := CREAM if i % 2 == 0 else _roof
				_shell.face(a, b, b + step, color, a + step)
				_shell.face(a, a + step, b + step, color, b)
				_shell.panel(b.x + dx / 2, b.y - 0.072, b.z, dx, 0.145, color)


func _clock(h: float) -> void:
	_shell.box(Vector3(0, h + 0.9, -1), Vector3(3.1, 2.3, 2.26), _wall)
	_shell.box(Vector3(0, h + 2.11, -1), Vector3(3.48, 0.22, 2.64), _roof)
	var hub := Vector3(0, h + 0.95, 0.17)
	for i in 24:
		var p := Vector2.from_angle(TAU * i / 24)
		var q := Vector2.from_angle(TAU * (i + 1) / 24)
		var a := Vector3(p.x, p.y, 0)
		var b := Vector3(q.x, q.y, 0)
		_shell.face(hub, hub + a * 0.87, hub + b * 0.87, INK)
		var c := hub + Vector3.BACK * 0.02
		_shell.face(c, c + a * 0.77, c + b * 0.77, CREAM)
		if i % 2 == 0:
			_detail.panel(a.x * 0.66, hub.y + a.y * 0.66, 0.21, 0.075, 0.075, INK)
	_detail.panel(0, hub.y + 0.27, 0.22, 0.07, 0.54, INK)
	_detail.panel(0.18, hub.y, 0.23, 0.36, 0.092, INK)


func _portico(h: float) -> void:
	_shell.box(Vector3(0, h + 0.08, 0.61), Vector3(7.7, 0.4, 1.6), CREAM)
	for x in [-3.4, -1.52, 1.52, 3.4]:
		_shell.box(Vector3(x, h / 2, 0.25), Vector3(0.39, h, 0.52), CREAM)
		for y in [0.22, h - 0.34]:
			_detail.box(Vector3(x, y, 0.25), Vector3(0.61, 0.43, 0.63), _wall)
	_shell.face(Vector3(-3.85, h + 0.28, 1.41), Vector3(3.85, h + 0.28, 1.41),
			Vector3(0, h + 1.94, 1.41), _roof)
	_sign("BURNS MANOR", 0, h + 0.76, 3.8, 0.65, _roof, GOLD, 1.44)


func _pitched(w: float, h: float, d: float) -> void:
	var rise := 3.6 if _kind == "mansion" else _rng.randf_range(1.36, 2.4)
	var half := w / 2 + 0.27
	var depth := d / 2 + 0.24
	var hip := _kind == "mansion" or _rng.randf() < 0.3
	var ridge := half - (minf(half * 0.68, depth * 0.9) if hip else 0.0)
	var base := _shell.frame
	_shell.box(Vector3(0, h + 0.05, 0), Vector3(half * 2, 0.12, depth * 2), _roof.darkened(0.25))
	for side in [1, -1]:
		_shell.frame = base * Transform3D(Basis(Vector3.UP, PI if side < 0 else 0.0),
				Vector3(0, h + 0.11, 0))
		_detail.frame = _shell.frame
		var a := Vector3(-half, 0, depth)
		var b := Vector3(half, 0, depth)
		var c := Vector3(ridge, rise, 0)
		var e := Vector3(-ridge, rise, 0)
		_shell.face(a, b, c, _roof, e)
		if hip:
			_shell.face(b, Vector3(half, 0, -depth), c, _roof.darkened(0.13))
		else:
			var inset := Vector3(-0.17, 0, 0)
			_shell.face(b + inset, Vector3(half, 0, -depth) + inset, c + inset, _wall)
			for edge in [b, Vector3(half, 0, -depth)]:
				var along := Vector3.DOWN * 0.14
				_shell.face(edge, c, c + along, _roof, edge + along)
				_shell.face(edge, edge + along, c + along, _roof, c)
		for i in range(1, ceili(depth / 0.48)):
			var t := i * 0.48 / depth
			var left := a.lerp(e, t) + Vector3.UP * 0.02
			var right := b.lerp(c, t) + Vector3.UP * 0.02
			var line := (e - a) * 0.009
			_detail.face(left, right, right + line, _roof.darkened(0.19), left + line)
	_shell.frame = base
	_detail.frame = base
	_shell.box(Vector3(0, h + rise + 0.1, 0), Vector3(ridge * 2 + 0.13, 0.16, 0.26), _roof)
	var chimney := Vector3(ridge * 0.62, h + rise + 0.89, -0.52)
	_shell.box(chimney - Vector3.UP * 0.95, Vector3(0.86, 1.9, 0.74), Color("#ad5745"))
	_shell.box(chimney, Vector3(1, 0.18, 0.91), INK)


func _flat(w: float, h: float, d: float) -> void:
	_shell.box(Vector3(0, h + 0.035, 0), Vector3(w + 0.2, 0.1, d + 0.2), _roof.darkened(0.17))
	for side in [-1, 1]:
		_shell.box(Vector3(side * w / 2, h + 0.21, 0), Vector3(0.24, 0.4, d + 0.2), _roof)
		_shell.box(Vector3(0, h + 0.2, side * d / 2), Vector3(w + 0.26, 0.38, 0.22), _roof)
		_shell.box(Vector3(0, h + 0.45, side * d / 2), Vector3(w + 0.34, 0.14, 0.37), CREAM)
	var vent := Vector3(w * 0.25, h + 0.53, -d * 0.16)
	_shell.box(vent, Vector3(1.86, 0.97, 1.4), METAL)
	_shell.box(vent + Vector3.UP * 0.5, Vector3(2, 0.13, 1.53), METAL.lightened(0.32))
	for i in 6:
		_detail.panel(vent.x, vent.y + (i - 2.5) * 0.12, vent.z + 0.71, 1.57, 0.068, INK)
	for i in maxi(1, floori(d / 5)):
		var sky := Vector3(-w * 0.22, h + 0.17, d * 0.36 - i * 4.6)
		_shell.box(sky, Vector3(w * 0.28, 0.23, 1.57), METAL)
		_detail.box(sky + Vector3.UP * 0.14, Vector3(w * 0.28 - 0.17, 0.1, 1.4), Color("#93c9d8"))


func _drain(outlet: Vector3, h: float) -> void:
	var width := (0.45 - outlet.x) * 2 + 0.3
	for z in [outlet.z, -outlet.z]:
		_shell.box(Vector3(0, h - 0.012, z), Vector3(width, 0.16, 0.17), METAL)
		_detail.box(Vector3(0, h + 0.055, z), Vector3(width + 0.02, 0.044, 0.19),
				METAL.lightened(0.4))
	_shell.box(outlet + Vector3.UP * (h / 2), Vector3(0.123, h, 0.123), METAL)
	for y in [0.16, h * 0.49, h - 0.35]:
		_detail.box(outlet + Vector3.UP * y, Vector3(0.162, 0.087, 0.164), INK)
		_detail.box(outlet + Vector3(0, y, -signf(outlet.z) * 0.14), Vector3(0.09, 0.06, 0.26), METAL)


func _tower(center: Vector3) -> void:
	var radii := [8.5, 8.5, 7.9, 6.18, 5.38, 5.25, 5.46, 5.89, 6.35, 6.35, 5.84, 5.62]
	var levels := [0, 2, 3, 8, 13, 17, 20, 23, 23, 23.7, 23.7, 20]
	for i in 32:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / 32)
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / 32)
		for j in levels.size() - 1:
			var low: Vector3 = center + Vector3.UP * levels[j]
			var high: Vector3 = center + Vector3.UP * levels[j + 1]
			var color := Color("#c6bbbd")
			if j == 0 or j >= 9:
				color = INK
			elif j in [1, 7, 8]:
				color = _roof
			elif i % 4 == 0:
				color = color.darkened(0.07)
			_shell.face(low + a * radii[j], low + b * radii[j],
					high + b * radii[j + 1], color, high + a * radii[j + 1])
