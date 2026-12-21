extends RefCounted
## Front elevations only. All dimensions are metres from the opening's centre.
const Batch = preload("res://town/exteriors/batch.gd")
const INK := Color("#392635")
const PEARL := Color("#fff1cd")
const HONEY := Color("#ffc76a")
const CEDAR := Color("#913740")
const SALMON := Color("#d99783")
const PLUM := Color("#644464")
const STUCCO := Color("#e6b4cb")
const TERRA := Color("#c85d3d")
const BRASS := Color("#d89840")

var _wall: Batch
var _trim: Batch
var _lights: Node
var _base: Transform3D


func build(shell: RefCounted, detail: RefCounted, lights: Node, w: float, h: float,
		flanders: bool) -> void:
	_wall = shell as Batch
	_trim = detail as Batch
	_lights = lights
	_base = _wall.frame
	var paint := SALMON if flanders else STUCCO
	var border := CEDAR if flanders else PLUM
	var run := (w - 2.0) * 0.5
	for side: int in [-1, 1]:
		var x := side * (1.0 + run * 0.5)
		_wall.panel(x, h * 0.5, 0, run, h, paint)
		_wall.panel(x, 0.17, 0.011, run, 0.34, paint.darkened(0.31))
		_trim.panel(x, 0.36, 0.019, run, 0.04, border)
		_wall.box(Vector3(side * 1.071, 1.15, 0.063), Vector3(0.142, 2.3, 0.145), border)
		_trim.box(Vector3(side * 1.024, 1.15, 0.136), Vector3(0.048, 2.3, 0.031), PEARL)
		_wall.box(Vector3(side * (w / 2 - 0.078), h / 2, 0.027),
				Vector3(0.156, h, 0.073), PEARL)
		if flanders:
			for row in range(1, floori(h / 0.224)):
				var y := row * 0.224
				_trim.panel(x, y, 0.009, run, 0.014, SALMON.darkened(0.135))
	_wall.panel(0, (h + 2.3) / 2, 0, 2, h - 2.3, paint)
	_wall.box(Vector3(0, 2.375, 0.069), Vector3(2.33, 0.15, 0.153), border)
	_trim.box(Vector3(0, 2.324, 0.138), Vector3(2.1, 0.048, 0.039), PEARL)
	_wall.panel(0, h - 0.086, 0.021, w, 0.172, paint.darkened(0.25))
	_lantern()
	if flanders:
		_next_door(h)
	else:
		_bungalow()
	_wall.frame = _base
	_trim.frame = _base


func _lantern() -> void:
	var p := Vector3(-1.32, 1.98, 0.125)
	_wall.box(p - Vector3.BACK * 0.06, Vector3(0.155, 0.36, 0.14), INK)
	_wall.box(p, Vector3(0.189, 0.226, 0.17), HONEY)
	_lights.entry(_base, 0.0, true)
	for side: int in [-1, 1]:
		_trim.box(p + Vector3.UP * side * 0.129, Vector3(0.246, 0.047, 0.234), INK)
		_trim.box(p + Vector3(side * 0.088, 0, 0.089), Vector3(0.016, 0.229, 0.016), BRASS)
	_trim.box(Vector3(1.077, 1.15, 0.15), Vector3(0.074, 0.132, 0.025), BRASS)
	_trim.box(Vector3(1.077, 1.15, 0.17), Vector3(0.038, 0.038, 0.024), PEARL)


func _next_door(h: float) -> void:
	_sash(-2.11, 1.58, 1.07, 1.34, CEDAR, 2)
	_sash(2.38, 1.57, 1.78, 1.37, CEDAR, 3)
	# The scalloped canvas projects just past the opening at 744.
	var porch := _base * Transform3D(Basis(Vector3.RIGHT, 0.328), Vector3(0, 2.79, 0.62))
	_wall.frame = porch
	_trim.frame = porch
	_wall.box(Vector3.ZERO, Vector3(2.82, 0.087, 1.55), INK)
	for i in 11:
		var x := (i - 5) * .254
		var cloth := Color("665080") if i % 2 == 0 else Color("f59864")
		_wall.box(Vector3(x, .043, 0), Vector3(.25,.026,1.536), cloth)
		_trim.box(Vector3(x,-.058,.782),Vector3(.25,.218,.023),cloth)
		for j in 10:
			var p := Vector3(x,-.167,.785)
			var a := Vector3.LEFT.rotated(Vector3.BACK,PI*j/10)*.125
			var b := Vector3.LEFT.rotated(Vector3.BACK,PI*(j+1)/10)*.125
			_trim.face(p,p+a,p+b,cloth)
			_trim.face(p,p+b,p+a,cloth)
	_wall.frame = _base
	_trim.frame = _base
	for x: float in [-1.26, 1.26]:
		_bracket(x, 1.312, CEDAR)
	# The original yard has a high sash with a 3.6 m sill.
	if h > 4.9:
		_wall.box(Vector3(0, 3.082, 0.05), Vector3(7.12, 0.107, 0.136), PEARL)
		_sash(0.10, 4.15, 1.41, 1.11, CEDAR, 2)
		_sash(2.38, 4.17, 0.94, 1.11, CEDAR, 2)
		_sash(-2.13, 4.15, 1.06, 1.34, CEDAR, 2)
		for side: int in [-1, 1]:
			_shutter(-2.13 + side * 0.72, 4.15, 1.31)
	else:
		_gable(-2.13, 2.521, 1.13, 0.86, 0.62, SALMON, CEDAR, PEARL)
	_flower_box(2.33, 0.74)
	# A little row of gardening supplies tucked onto the wall shelf.
	_trim.box(Vector3(-2.11, 0.782, 0.182), Vector3(1.28, 0.073, 0.36), CEDAR)
	for i in 3:
		var x := -2.49 + i * 0.287
		var p := Vector3(x, 0.818, 0.233)
		_rod(p, p + Vector3.UP * 0.139, 0.072, TERRA, 1.28)
		_rod(p + Vector3.UP * 0.132, p + Vector3.UP * 0.158, 0.103, CEDAR)
		if i == 2:
			_rod(p + Vector3.UP * 0.15, p + Vector3.UP * 0.35, 0.051, Color("#418247"), 0.66)
			_rod(p + Vector3.UP * 0.2, p + Vector3(0.075, 0.29, 0), 0.029, Color("509555"))


func _bungalow() -> void:
	_sash(-3.62, 1.47, 1.43, 1.53, PLUM, 2)
	_sash(-1.965, 1.47, 1.27, 1.53, PLUM, 2)
	_bay(2.94, 1.77)
	_wall.box(Vector3(0,2.64,.568),Vector3(3.09,.11,1.46),TERRA)
	_trim.box(Vector3(0,2.56,1.27),Vector3(3.09,.09,.072),INK)
	_wall.box(Vector3(0.036, 2.475, 1.256), Vector3(2.995, 0.148, 0.139), PLUM)
	for side: int in [-1, 1]:
		_bracket(side * 1.519, 1.239, PLUM)
	# The chime hangs over the flowerbed, away from the walking line.
	var hub := Vector3(1.909, 2.341, 1.135)
	_rod(hub, hub + Vector3.UP * 0.217, 0.009, INK)
	_rod(hub, hub + Vector3.UP * 0.039, 0.168, CEDAR)
	for i in 7:
		var p := hub + Vector3.BACK.rotated(Vector3.UP, TAU * i / 7) * 0.127
		var q := p - Vector3.UP * (0.11 + 0.016 * i)
		_rod(p, q, 0.005, INK)
		_rod(q, q - Vector3.UP * (0.29 + i * 0.017), 0.021, BRASS if i % 2 else PLUM)
	_rod(hub, hub - Vector3.UP * 0.69, 0.006, INK)
	_rod(hub - Vector3.UP * 0.69, hub - Vector3.UP * 0.86, 0.071, TERRA, 0.09)


func _bracket(x: float, z: float, tint: Color) -> void:
	_wall.box(Vector3(x, 2.428, z / 2), Vector3(0.11, 0.098, z), tint)
	_trim.box(Vector3(x, 2.129, 0.083), Vector3(0.11, 0.571, 0.143), tint)
	_rod(Vector3(x, 1.89, 0.086), Vector3(x, 2.417, z * 0.734), 0.068, tint)



func _gable(x: float, y: float, half: float, rise: float, depth: float, face: Color,
		tiles: Color, fascia: Color) -> void:
	var a := Vector3(x - half, y, depth)
	var b := Vector3(x + half, y, depth)
	var peak := Vector3(x, y + rise, depth)
	var back := Vector3.FORWARD * (depth + 0.067)
	_wall.face(a, b, peak, face)
	_wall.face(b + back, a + back, peak + back, face)
	_wall.face(a, a + back, b + back, face.darkened(0.18), b)
	_wall.box(Vector3(x, y + 0.02, depth), Vector3(half * 2, 0.096, 0.106), fascia)
	for side: int in [-1, 1]:
		var tilt := Basis(Vector3.BACK, -side * atan2(rise, half))
		var origin := Vector3(x + side * half / 2, y + rise / 2, depth / 2)
		var length := Vector2(half, rise).length()
		_wall.frame = _base * Transform3D(tilt, origin)
		_trim.frame = _wall.frame
		_wall.box(Vector3(0, 0.034, 0), Vector3(length + 0.186, 0.137, depth + 0.25), tiles)
		_wall.box(Vector3(0, 0, depth / 2 + 0.125),
				Vector3(length + 0.19, 0.162, 0.077), fascia)
		_trim.box(Vector3(0, -0.042, depth / 2 + 0.166),
				Vector3(length + 0.17, 0.028, 0.012), INK)
		for row in floori(length / 0.26):
			var along := (row + 0.49) * 0.26 - length / 2
			_trim.box(Vector3(along, 0.104, 0), Vector3(0.026, 0.012, depth + 0.177), tiles.darkened(0.17))
	_wall.frame = _base
	_trim.frame = _base
	var vent := minf(0.66, half * 0.43)
	_trim.panel(x, y + rise * 0.412, depth + 0.009, vent, 0.271, INK)
	for i in 4:
		_trim.box(Vector3(x, y + rise * 0.412 + (i - 1.5) * 0.062, depth + 0.029),
				Vector3(vent - 0.06, 0.036, 0.056), fascia)


func _bay(x: float, w: float) -> void:
	# Three actual window planes share the same sash profile and light offsets.
	var front := 0.422
	var outer := 0.353
	var left := x - w / 2
	var right := x + w / 2
	_wall.frame = _base.translated_local(Vector3(0, 0, front))
	_trim.frame = _wall.frame
	_sash(x, 1.601, w, 1.334, PLUM, 2)
	for side: int in [-1, 1]:
		var corner := left if side < 0 else right
		var span := Vector2(outer, front).length()
		var pivot := Vector3(corner + side * outer / 2, 0, front / 2)
		var yaw := Basis(Vector3.UP, side * atan2(front, outer))
		_wall.frame = _base * Transform3D(yaw, pivot)
		_trim.frame = _wall.frame
		_sash(0, 1.601, span, 1.334, PLUM, 1)
	_wall.frame = _base
	_trim.frame = _base
	for height: float in [0.941, 2.268]:
		var a := Vector3(left - outer, height, 0)
		var b := Vector3(left, height, front)
		var c := Vector3(right, height, front)
		var d := Vector3(right + outer, height, 0)
		_wall.face(a, b, c, PLUM, d)
		_wall.face(d, c, b, PLUM, a)
	_wall.box(Vector3(x, 2.334, 0.26), Vector3(w + 0.89, 0.15, 0.624), TERRA)
	_trim.box(Vector3(x, 2.262, 0.295), Vector3(w + 0.925, 0.045, 0.627), PEARL)
	for i in 8:
		var px := x + (i - 3.5) * (w + 0.8) / 8
		_trim.box(Vector3(px, 2.334, 0.576), Vector3(0.055, 0.146, 0.016), TERRA.darkened(0.19))


func _sash(x: float, y: float, w: float, h: float, trim: Color, panes: int) -> void:
	_wall.box(Vector3(x, y, 0.013), Vector3(w, h, 0.076), INK)
	_wall.panel(x, y, 0.055, w - 0.21, h - 0.21, Color("#96c6cd"))
	_lights.glass(_wall.frame, x, y, w, h)
	if panes > 1:
		# The night layer sits at .057, in front of these folded daytime drapes.
		for hand: int in [-1, 1]:
			var edge := Vector3(x + hand * (w / 2 - 0.105), y, 0.056)
			var top := edge + Vector3.UP * (h / 2 - 0.105)
			var bottom := edge - Vector3.UP * (h / 2 - 0.105)
			var waist := edge - Vector3.UP * 0.16
			var fold := Vector3.LEFT * hand * w * 0.132
			var hem := waist + fold * 0.34
			var curtain := Color("#edb176") if trim == CEDAR else Color("#f6ca99")
			if hand > 0:
				_trim.face(waist, top, top + fold, curtain, hem)
				_trim.face(bottom, waist, hem, curtain.darkened(0.07), bottom + fold * 0.74)
			else:
				_trim.face(top, waist, hem, curtain, top + fold)
				_trim.face(waist, bottom, bottom + fold * 0.74, curtain.darkened(0.07), hem)
	for side: int in [-1, 1]:
		_wall.box(Vector3(x + side * (w / 2 - 0.061), y, 0.074), Vector3(0.108, h, 0.085), trim)
		_wall.box(Vector3(x, y + side * (h / 2 - 0.062), 0.074), Vector3(w - 0.19, 0.102, 0.084), trim)
		_trim.box(Vector3(x + side * (w / 2 - 0.119), y, 0.086),
				Vector3(0.024, h - 0.182, 0.034), PEARL)
	for i in range(1, panes):
		var px := x + (w - 0.205) * (float(i) / panes - 0.5)
		_wall.box(Vector3(px, y, 0.086), Vector3(0.056, h - 0.19, 0.049), PEARL)
	_wall.box(Vector3(x, y + h * 0.129, 0.087), Vector3(w - 0.18, 0.056, 0.058), PEARL)
	_wall.box(Vector3(x, y - h / 2, 0.093), Vector3(w + 0.063, 0.078, 0.214), PEARL)
	if w > 0.88:
		var a := Vector3(x - w / 2 + 0.151, y + 0.213, 0.066)
		var b := a + Vector3(0.061, 0, 0)
		var line := Vector3(0.122, 0.167, 0)
		_trim.face(a, b, b + line, Color("#d8f0f0"), a + line)


func _shutter(x: float, y: float, height: float) -> void:
	_wall.box(Vector3(x, y, 0.05), Vector3(0.275, height, 0.082), CEDAR)
	for i in 11:
		_trim.box(Vector3(x, y + (i - 5) * 0.103, 0.091),
				Vector3(0.206, 0.051, 0.056), CEDAR.lightened(0.11))


func _flower_box(x: float, y: float) -> void:
	_wall.box(Vector3(x, y, 0.135), Vector3(1.624, 0.182, 0.281), CEDAR)
	_trim.box(Vector3(x, y + 0.07, 0.141), Vector3(1.684, 0.053, 0.297), PEARL)
	for i in 12:
		var p := Vector3(x + (i - 5.5) * 0.127, y + 0.073, 0.218)
		var tip := p + Vector3(0.017 * sin(i), 0.142 + 0.048 * cos(i * 5), 0.061)
		_rod(p, tip, 0.056, Color("#42743d"), 0.712)
		_rod(tip, tip + Vector3.UP * 0.076, 0.049, HONEY if i % 3 else Color("#ed6a7c"), 0.7)


func _rod(a: Vector3, b: Vector3, r: float, tint: Color, scale := 1.0) -> void:
	var axis := (b - a).normalized()
	var start := axis.cross(Vector3.RIGHT).normalized()
	var p := start * r
	for i in 8:
		var q := start.rotated(axis, TAU * (i + 1) / 8) * r
		_trim.face(a + p, a + q, b + q * scale, tint, b + p * scale)
		_trim.face(a, a + q, a + p, tint)
		_trim.face(b, b + p * scale, b + q * scale, tint)
		p = q
