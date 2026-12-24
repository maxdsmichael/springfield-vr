extends Node3D
## Fixtures at the six front walks. Local zero is the centre of the threshold.
const Batch = preload("res://town/exteriors/batch.gd")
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


func setup(_app: Node, lots: Array) -> void:
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.roughness = 0.93
	for lot: Dictionary in lots:
		if lot.id not in ["kwik", "moes", "school", "plant", "mansion", "flanders", "milhouse"]:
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
			"kwik": _market()
			"moes": _tavern()
			"school": _school()
			"plant": _plant()
			"flanders", "milhouse": _garden(lot.id == "flanders")
		if lot.id in ["kwik", "plant", "school", "mansion"]:
			_pinned_doors(WOOD if lot.id in ["school", "mansion"] else TEAL)
		_mesh.bake(_body, "Entrance", _paint, 112)
		_fine.bake(_body, "Close detail", _paint, 62)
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
		_mesh.box(Vector3(x, 0.009, length * 0.622), Vector3(0.09, 0.004, length * 0.73), stripe)
		if i == count:
			continue
		x += width / 2
		_box(Vector3(x, 0.075, 1.86), Vector3(1.68, 0.15, 0.22), STEEL)
		for side in [-1, 1]:
			_fine.box(Vector3(x + side * 0.63, 0.118, 1.86), Vector3(0.19, 0.083, 0.226), stripe)


func _market() -> void:
	for side in [-1, 1]:
		_parking(side * 3.95, 2, 2.06, 6.99, CREAM)
	var freezer := Vector3(-4.72, 0, 0.67)
	_box(freezer + Vector3.UP * 0.64, Vector3(1.69, 1.28, 0.85), Color("#d0edf0"))
	_mesh.box(freezer + Vector3.UP * 1.29, Vector3(1.76, 0.11, 0.93), BLUE)
	for side in [-1, 1]:
		var x: float = freezer.x + side * 0.401
		_mesh.panel(x, 0.66, 1.101, 0.776, 1.09, STEEL)
		_mesh.panel(x, 0.66, 1.108, 0.731, 1.044, Color("#f7ffff"))
		_fine.box(Vector3(x - side * 0.29, 0.73, 1.132), Vector3(0.045, 0.24, 0.053), INK)
		_fine.lettering("ICE", Vector3(x + side * 0.039, 0.74, 1.118), 0.51, 0.3, BLUE)
		for i in 3:
			_fine.panel(x, 0.24 + i * 0.048, 1.116, 0.45, 0.024, STEEL)
	_board(-2.41, 0.98, true)
	var bin := Vector3(5.57, 0, 0.81)
	_rod(bin, bin + Vector3.UP * 0.97, 0.31, TEAL, 1.17, 16)
	_rod(bin + Vector3.UP * 0.9, bin + Vector3.UP * 1.01, 0.389, INK, 1, 16)
	_bud(bin + Vector3.UP, Vector3(0.38, 0.22, 0.38), TEAL)
	_mesh.panel(bin.x, 0.81, 1.176, 0.42, 0.14, INK)
	_fine.lettering("TRASH", Vector3(bin.x, 0.58, 1.179), 0.46, 0.145, CREAM)
	_solid(bin + Vector3.UP * 0.59, Vector3(0.68, 1.18, 0.68))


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
	for x in [-7.15, -4.35]:
		_box(Vector3(x, 1.1, 3.42), Vector3(0.15, 2.2, 0.15), WOOD)
	_box(Vector3(-5.75, 1.53, 3.52), Vector3(3.26, 1.38, 0.14), INK)
	_mesh.box(Vector3(-5.75, 2.29, 3.5), Vector3(3.56, 0.18, 0.53), RED)
	_mesh.panel(-5.75, 1.52, 3.602, 3.09, 1.18, CREAM)
	_mesh.panel(-5.75, 1.88, 3.613, 3.05, 0.42, BLUE)
	_fine.lettering("THIS WEEK", Vector3(-5.75, 1.88, 3.63), 2.2, 0.31, CREAM)
	_fine.lettering("SCIENCE FAIR", Vector3(-5.75, 1.48, 3.63), 2.62, 0.26, INK)
	_fine.lettering("NO VOLCANOES", Vector3(-5.75, 1.15, 3.63), 2.39, 0.2, RED)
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
	for side in [-1, 1]:
		var base := Vector3(2.72 * side, 0, 3.21)
		_box(base + Vector3.UP * 1.99, Vector3(0.39, 3.98, 0.57), ORANGE)
		_mesh.box(base + Vector3.UP * 0.37, Vector3(0.56, 0.74, 0.65), INK)
		for j in 3:
			_mesh.box(base + Vector3.UP * (0.94 + j * 0.33), Vector3(0.41, 0.155, 0.59), CREAM)
		for i in 4:
			var p := Vector3(side * 2.14, 0, 0.65 + i * 1.51)
			_rod(p, p + Vector3.UP * 1.08, 0.056, GOLD)
			_rod(p, p + Vector3.UP * 0.15, 0.107, INK)
		for y in [0.53, 1.08]:
			var p := Vector3(side * 2.14, y, 0.65)
			_rod(p, p + Vector3.BACK * 4.53, 0.057, GOLD)
		_solid(Vector3(side * 2.14, 0.54, 2.91), Vector3(0.12, 1.08, 4.63))
	_mesh.box(Vector3(0, 4, 3.21), Vector3(5.91, 0.68, 0.61), ORANGE)
	_mesh.panel(0, 4, 3.53, 5.29, 0.49, INK)
	_fine.lettering("SAFETY THIRD", Vector3(0, 4, 3.551), 3.87, 0.37, GOLD)



func _garden(narrow: bool) -> void:
	var trim := Color("#763d59") if narrow else TEAL
	var near := 4.94 if narrow else 3.46
	var mail := Vector3(2.07, 0, near)
	_box(mail + Vector3.UP * 0.52, Vector3(0.14, 1.04, 0.14), WOOD)
	_box(mail + Vector3.UP * 1.085, Vector3(0.45, 0.27, 0.61), trim)
	_rod(mail + Vector3(0, 1.216, -0.305), mail + Vector3(0, 1.216, 0.305), 0.224, trim, 1, 16)
	_fine.panel(mail.x, 1.265, mail.z + 0.32, 0.31, 0.045, INK)
	_fine.lettering("740" if narrow else "316", mail + Vector3(0, 1.122, 0.319), 0.33, 0.12, CREAM)
	_mesh.box(mail + Vector3(0.247, 1.36, 0.11), Vector3(0.036, 0.47, 0.046), RED)
	_mesh.box(mail + Vector3(0.247, 1.55, 0.193), Vector3(0.043, 0.113, 0.19), RED)
	for side in [-1, 1]:
		var outer := (2.6 if side < 0 else 3.29) if narrow else (4.08 if side < 0 else 4.86)
		var inner := 1.79 if side < 0 else 2.5
		var width := outer - inner
		var middle: float = side * (outer + inner) / 2
		for y in [0.25, 0.61]:
			_mesh.box(Vector3(middle, y, near), Vector3(width, 0.081, 0.086), CREAM)
		var count := ceili(width / 0.24)
		for j in count + 1:
			var x: float = side * (inner + width * j / count)
			_mesh.box(Vector3(x, 0.4, near + 0.067), Vector3(0.13, 0.8, 0.055), CREAM)
			_rod(Vector3(x, 0.8, near + 0.067), Vector3(x, 0.93, near + 0.067),
					0.069, CREAM, 0.05, 4)
		_solid(Vector3(middle, 0.429, near + 0.036), Vector3(width + 0.13, 0.858, 0.14))
		var length := outer - 1.83
		var bed := Vector3(side * (1.83 + length / 2), 0, 0.79)
		_box(bed + Vector3.UP * 0.148, Vector3(length, 0.296, 0.71), WOOD)
		_mesh.box(bed + Vector3.UP * 0.31, Vector3(length + 0.053, 0.072, 0.754), trim)
		var plants := ceili(length / 0.47)
		for j in plants:
			var leaf := bed + Vector3(length * ((j + 0.5) / plants - 0.5), 0.48, 0)
			_bud(leaf, Vector3(0.216, 0.24, 0.32), Color("#4c923d"), 8)
			for k in 3:
				var blossom := leaf + Vector3((k - 1) * 0.122, 0.11 if k != 1 else 0.22, 0.18)
				_bud(blossom, Vector3.ONE * 0.073, [PINK, GOLD, RED][k], 6)
		var hedge := Vector3(side * (outer - 0.39), 0, 2.07)
		_bud(hedge + Vector3.UP * 0.43, Vector3(0.47, 0.61, 0.53), Color("#3f864b"))
		_bud(hedge + Vector3.UP * 0.83, Vector3(0.38, 0.39, 0.38), Color("#549a44"))
		_solid(hedge + Vector3.UP * 0.49, Vector3(0.79, 0.98, 0.82))


func _pinned_doors(trim: Color) -> void:
	# Folded against the inside wall, with the full opening left between the hinges.
	for side in [-1, 1]:
		var x: float = side * 1.53
		_box(Vector3(x, 1.145, -0.056), Vector3(0.992, 2.25, 0.069), trim)
		var saved := _fine.frame
		_fine.frame = Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0, -0.091))
		_fine.panel(0, 1.611, 0.009, 0.782, 0.975, INK)
		_fine.panel(0, 1.611, 0.017, 0.707, 0.902, SKY)
		_fine.panel(0, 0.23, 0.022, 0.863, 0.3, STEEL)
		_fine.box(Vector3(0, 0.967, 0.058), Vector3(0.8, 0.084, 0.121), INK)
		_fine.frame = saved

