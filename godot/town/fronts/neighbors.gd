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
	var border := PLUM if flanders else CEDAR
	var half := 0.65 if flanders else 0.58
	var run := (w - 2.0) * 0.5
	# The glazed cuts, matching each room spec's window openings, so every
	# wall layer is pierced where the real interiors now show through.
	var cuts: Array[Rect2] = []
	if flanders:
		cuts.append(Rect2(-2.54, 1.015, 0.86, 1.13))
		if h > 4.9:
			cuts.append(Rect2(-2.555, 3.585, 0.85, 1.13))
			cuts.append(Rect2(-0.5, 3.7, 1.2, 0.9))
			cuts.append(Rect2(2.015, 3.72, 0.73, 0.9))
	else:
		cuts.append(Rect2(-4.53, 0.95, 2.24, 1.31))
		cuts.append(Rect2(2.005, 1.155, 0.63, 0.89))
	for side: int in [-1, 1]:
		var x := side * (1.0 + run * 0.5)
		_wall.pierced(x, h * 0.5, 0, run, h, paint,
				_holes(cuts, x - run * 0.5, 0.0, run, h))
		_wall.panel(x, 0.17, 0.011, run, 0.34, paint.darkened(0.31))
		_trim.panel(x, 0.36, 0.019, run, 0.04, border)
		var jamb := side * (half + 0.052)
		_wall.box(Vector3(side * (1 + half) / 2, 1.15, -0.004),
				Vector3(1 - half, 2.3, 0.122), paint)
		# Butt the casing to the reveal at z = .057 so the two finishes
		# don't share a strip of the door opening's inside face.
		_wall.box(Vector3(jamb, 1.15, 0.089), Vector3(0.104, 2.3, 0.064), border)
		_trim.box(Vector3(jamb, 1.15, 0.129), Vector3(0.038, 2.3, 0.016), PEARL)
		_wall.box(Vector3(side * (w / 2 - 0.078), h / 2, 0.027),
				Vector3(0.156, h, 0.073), PEARL)
		if flanders:
			for row in range(1, floori(h / 0.224)):
				var y := row * 0.224
				_trim.pierced(x, y, 0.009, run, 0.023, SALMON.darkened(0.098),
						_holes(cuts, x - run * 0.5, y - 0.0115, run, 0.023))
	_wall.pierced(0, (h + 2.3) / 2, 0, 2, h - 2.3, paint,
			_holes(cuts, -1.0, 2.3, 2.0, h - 2.3))
	_wall.box(Vector3(0, 2.373, 0.045), Vector3(2 * half + 0.304, 0.14, 0.145), border)
	_trim.box(Vector3(0, 2.324, 0.125), Vector3(2 * half + 0.18, 0.038, 0.033), PEARL)
	_wall.panel(0, h - 0.086, 0.021, w, 0.172, paint.darkened(0.25))
	_lantern()
	if flanders:
		_next_door(h)
	else:
		_bungalow()
	_wall.frame = _base
	_trim.frame = _base


# Panel-local cutouts for the glazed openings that land on one wall layer.
func _holes(cuts: Array[Rect2], left: float, bottom: float, w: float, h: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for cut: Rect2 in cuts:
		var hit := cut.intersection(Rect2(left, bottom, w, h))
		if hit.size.x > 0.004 and hit.size.y > 0.004:
			out.append(Rect2(hit.position.x - left, hit.position.y - bottom,
					hit.size.x, hit.size.y))
	return out


func _lantern() -> void:
	var p := Vector3(-1.32, 1.98, 0.125)
	_wall.box(p - Vector3.BACK * 0.06, Vector3(0.155, 0.36, 0.14), INK)
	_wall.box(p, Vector3(0.189, 0.226, 0.17), HONEY)
	_lights.entry(_base, 0.0, true)
	for side: int in [-1, 1]:
		_trim.box(p + Vector3.UP * side * 0.129, Vector3(0.246, 0.047, 0.234), INK)
		_trim.box(p + Vector3(side * 0.088, 0, 0.089), Vector3(0.016, 0.229, 0.016), BRASS)
	_trim.box(Vector3(0.82, 1.15, 0.109), Vector3(0.074, 0.132, 0.109), BRASS)
	_trim.box(Vector3(0.82, 1.15, 0.169), Vector3(0.038, 0.038, 0.024), PEARL)


func _next_door(h: float) -> void:
	_sash(-2.11, 1.58, 1.07, 1.34, CEDAR, 2)
	_garage(2.36, 2.26, 1.312, true)
	# Burgundy fabric runs continuously across the entry, with stitched
	# ridges at the ribs and a narrow rolled hem under the leading edge.
	var porch := _base * Transform3D(Basis(Vector3.RIGHT, 0.392), Vector3(0, 2.746, 0.521))
	_wall.frame = porch
	_trim.frame = porch
	var cloth := Color("#8e3446")
	_wall.box(Vector3.ZERO, Vector3(2.27, 0.086, 1.237), cloth)
	for i in 7:
		_trim.box(Vector3((i - 3) * 0.362, 0.043, 0), Vector3(0.029, 0.026, 1.25), CEDAR.lightened(0.13))
	_wall.box(Vector3(0, -0.057, 0.627), Vector3(2.283, 0.148, 0.043), cloth.darkened(0.16))
	_trim.box(Vector3(0, -0.117, 0.651), Vector3(2.293, 0.036, 0.015), PLUM)
	_wall.frame = _base
	_trim.frame = _base
	for x: float in [-0.967, 0.967]:
		_bracket(x, 1.061, PLUM)
	# The original yard has a high sash with a 3.6 m sill. The upper floor is
	# unbuilt, so these cuts carry furnished recesses instead of a room.
	if h > 4.9:
		_wall.box(Vector3(0, 3.082, 0.05), Vector3(7.12, 0.107, 0.136), PEARL)
		_sash(0.10, 4.15, 1.41, 1.11, CEDAR, 2, true, 0.6)
		_sash(2.38, 4.17, 0.94, 1.11, CEDAR, 2, true, 0.6)
		_sash(-2.13, 4.15, 1.06, 1.34, CEDAR, 2, true, 0.6)
		for side: int in [-1, 1]:
			_shutter(-2.13 + side * 0.72, 4.15, 1.31)
	else:
		_gable(-2.13, 2.521, 1.13, 0.86, 0.62, SALMON, CEDAR, PEARL)
	_flower_box(-2.11, 0.74)
	if h > 4.9:
		_flower_box(0.1, 3.412)


func _bungalow() -> void:
	# The bay projects over the indoor frontage planter and a small sash
	# lights the mudroom, so both line up with the real rooms behind them.
	# The old spot right of the door is blocked inside by the foyer pier.
	_bay(-3.41, 1.534)
	_sash(2.32, 1.6, 0.84, 1.1, PLUM, 1)
	_wall.box(Vector3(-3.41, 0.625, 0.094), Vector3(2.44, 0.102, 0.244), PLUM)
	_garage(3.913, 2.257, 1.168, false)
	_wall.box(Vector3(0, 2.594, 0.414), Vector3(1.957, 0.138, 0.934), TERRA)
	_trim.box(Vector3(0, 2.506, 0.872), Vector3(1.958, 0.061, 0.055), INK)
	for side: int in [-1, 1]:
		_bracket(side * 0.856, 0.853, PLUM)
	# A brass chime hangs from the corner of the little porch.
	var hub := Vector3(0.941, 2.332, 0.791)
	_rod(hub, hub + Vector3.UP * 0.213, 0.011, INK)
	_rod(hub, hub + Vector3.UP * 0.039, 0.106, CEDAR)
	for i in 5:
		var p := hub + Vector3.BACK.rotated(Vector3.UP, TAU * i / 5) * 0.079
		var q := p - Vector3.UP * (0.094 + 0.015 * i)
		_rod(p, q, 0.008, INK)
		_rod(q, q - Vector3.UP * (0.262 + i * 0.017), 0.017, BRASS if i % 2 else PLUM)



func _bracket(x: float, z: float, tint: Color) -> void:
	_wall.box(Vector3(x, 2.428, z / 2), Vector3(0.11, 0.098, z), tint)
	_trim.box(Vector3(x, 2.111, 0.083), Vector3(0.11, 0.536, 0.143), tint)
	_rod(Vector3(x, 1.89, 0.086), Vector3(x, 2.417, z * 0.734), 0.068, tint)



func _gable(x: float, y: float, half: float, rise: float, depth: float, face: Color,
		tiles: Color, fascia: Color) -> void:
	var a := Vector3(x - half, y, depth)
	var b := Vector3(x + half, y, depth)
	var peak := Vector3(x, y + rise, depth)
	var back := Vector3.FORWARD * (depth + 0.067)
	if face == SALMON:
		# The attic sash below is a real cut, so the front face is drawn as
		# four facets round its opening instead of one solid triangle.
		var y1 := y + 0.2335
		var y2 := y + 0.4345
		var hw1 := half * (1.0 - 0.2335 / rise)
		var hw2 := half * (1.0 - 0.4345 / rise)
		_wall.face(a, b, Vector3(x + hw1, y1, depth), face, Vector3(x - hw1, y1, depth))
		_wall.face(Vector3(x - hw2, y2, depth), Vector3(x + hw2, y2, depth), peak, face)
		_wall.face(Vector3(x - hw1, y1, depth), Vector3(x - 0.181, y1, depth),
				Vector3(x - 0.181, y2, depth), face, Vector3(x - hw2, y2, depth))
		_wall.face(Vector3(x + 0.181, y1, depth), Vector3(x + hw1, y1, depth),
				Vector3(x + hw2, y2, depth), face, Vector3(x + 0.181, y2, depth))
	else:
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
		var slope := rise / half
		_rake(_wall, side, length, slope, -0.0345, 0.1025, -0.125, depth + 0.0865, tiles)
		_rake(_wall, side, length, slope, -0.081, 0.081, depth + 0.0865, depth + 0.1635, fascia)
		_rake(_trim, side, length, slope, -0.056, -0.028, depth + 0.1635, depth + 0.172, INK)
		for row in floori(length / 0.26):
			var along := (row + 0.49) * 0.26 - length / 2
			_trim.box(Vector3(along, 0.104, 0), Vector3(0.026, 0.012, depth + 0.177), tiles.darkened(0.17))
	_wall.frame = _base
	_trim.frame = _base
	if face == SALMON:
		_wall.frame = _base.translated_local(Vector3(0, 0, depth))
		_trim.frame = _wall.frame
		_sash(x, y + 0.334, 0.572, 0.411, PLUM, 1, true, 0.25)
		_wall.frame = _base
		_trim.frame = _base


# Cut each board vertically at the ridge. A square end leaves two overlapping faces.
func _rake(batch: Batch, side: int, length: float, slope: float, lo: float, hi: float,
		back: float, front: float, tint: Color) -> void:
	var eave := side * (length / 2 + 0.094)
	var bottom := -side * (length / 2 + slope * lo)
	var top := -side * (length / 2 + slope * hi)
	var a := Vector3(minf(bottom, eave), lo, front)
	var b := Vector3(maxf(bottom, eave), lo, front)
	var c := Vector3(maxf(top, eave), hi, front)
	var d := Vector3(minf(top, eave), hi, front)
	var z := Vector3.FORWARD * (front - back)
	batch.face(a, b, c, tint, d)
	batch.face(d + z, c + z, b + z, tint, a + z)
	batch.face(a, a + z, b + z, tint, b)
	batch.face(c, c + z, d + z, tint, d)
	if side == 1:
		batch.face(b, b + z, c + z, tint, c)
	else:
		batch.face(d, d + z, a + z, tint, a)


func _garage(x: float, w: float, depth: float, flanders: bool) -> void:
	var paint := SALMON if flanders else STUCCO
	var trim := PLUM if flanders else CEDAR
	var tiles := Color("#78517d") if flanders else TERRA
	var height := 2.436 if flanders else 2.336
	_wall.box(Vector3(x, height / 2, depth / 2), Vector3(w, height, depth), paint)
	_gable(x, height, w / 2, 0.921 if flanders else 0.616, depth + 0.044, paint, tiles, trim)
	var door := Color("#c6a1b7") if flanders else Color("#dc8583")
	_wall.box(Vector3(x, 1.064, depth + 0.014), Vector3(w - 0.188, 2.128, 0.044), trim)
	for j in 5:
		var y := 0.226 + j * 0.409
		_wall.box(Vector3(x, y, depth + 0.044), Vector3(w - 0.282, 0.386, 0.038), door)
		for k in 4:
			var panel_width := (w - 0.344) / 4
			var px := x + (k - 1.5) * panel_width
			_trim.panel(px, y, depth + 0.071, panel_width - 0.047, 0.265, door.darkened(0.168))
			_trim.panel(px, y + 0.013, depth + 0.078, panel_width - 0.087, 0.218, door.lightened(0.094))
	_trim.box(Vector3(x, 0.422, depth + 0.096), Vector3(0.207, 0.044, 0.046), INK)
	for side: int in [-1, 1]:
		_wall.box(Vector3(x + side * (w / 2 - 0.057), 1.116, depth + 0.054),
				Vector3(0.084, 2.231, 0.118), PEARL)



func _bay(x: float, w: float) -> void:
	# Three actual window planes share the same sash profile and light offsets.
	var front := 0.422
	var outer := 0.353
	var left := x - w / 2
	var right := x + w / 2
	_wall.frame = _base.translated_local(Vector3(0, 0, front))
	_trim.frame = _wall.frame
	_sash(x, 1.601, w, 1.334, PLUM, 2, false)
	for side: int in [-1, 1]:
		var corner := left if side < 0 else right
		var span := Vector2(outer, front).length()
		var pivot := Vector3(corner + side * outer / 2, 0, front / 2)
		var yaw := Basis(Vector3.UP, side * atan2(front, outer))
		_wall.frame = _base * Transform3D(yaw, pivot)
		_trim.frame = _wall.frame
		_sash(0, 1.601, span, 1.334, PLUM, 1, false)
	_wall.frame = _base
	_trim.frame = _base
	# One continuous sill follows all three panes, including the mitres.
	var ledge := PackedVector3Array([
		Vector3(left - outer - 0.234, 0.896, -0.005),
		Vector3(left - 0.094, 0.896, front + 0.2),
		Vector3(right + 0.094, 0.896, front + 0.2),
		Vector3(right + outer + 0.234, 0.896, -0.005)])
	var up := Vector3.UP * 0.076
	for i in 4:
		var p := ledge[i]
		var q := ledge[(i + 1) % 4]
		_wall.face(p, q, q + up, PEARL, p + up)
	_wall.face(ledge[0] + up, ledge[1] + up, ledge[2] + up, PEARL, ledge[3] + up)
	_wall.face(ledge[3], ledge[2], ledge[1], PEARL, ledge[0])
	for height: float in [0.941, 2.268]:
		var a := Vector3(left - outer, height, 0)
		var b := Vector3(left, height, front)
		var c := Vector3(right, height, front)
		var d := Vector3(right + outer, height, 0)
		_wall.face(a, b, c, PLUM, d)
		_wall.face(d, c, b, PLUM, a)
	# Hipped red hood over the three projecting window faces.
	var eave := w / 2 + 0.374
	var back_left := Vector3(x - eave, 2.318, -0.008)
	var back_right := Vector3(x + eave, 2.318, -0.008)
	var front_left := Vector3(x - eave, 2.318, 0.625)
	var front_right := Vector3(x + eave, 2.318, 0.625)
	var peak_left := Vector3(left, 2.711, -0.009)
	var peak_right := Vector3(right, 2.711, -0.009)
	_wall.face(front_left, front_right, peak_right, TERRA, peak_left)
	_wall.face(back_left, front_left, peak_left, TERRA.darkened(0.14))
	_wall.face(front_right, back_right, peak_right, TERRA.darkened(0.1))
	_wall.box(Vector3(x, 2.285, 0.305), Vector3(eave * 2, 0.069, 0.644), CEDAR)
	for i in range(1, 4):
		var t := i * 0.219
		var a := front_left.lerp(peak_left, t) + Vector3.UP * 0.011
		var b := front_right.lerp(peak_right, t) + Vector3.UP * 0.011
		_trim.box((a + b) / 2, Vector3(b.x - a.x, 0.023, 0.029), TERRA.darkened(0.17))



# A sash is a real opening. The ink surround is pierced over the glass and a
# dark reveal lines the cut back through the shell toward the room's own wall.
# With a recess depth there is no room behind: the pane gets a furnished inset.
func _sash(x: float, y: float, w: float, h: float, trim: Color, panes: int,
		sill := true, recess := 0.0) -> void:
	var gw := w - 0.21
	var gh := h - 0.21
	_wall.pierced(x, y, 0.043, w, h, INK, [Rect2(0.105, 0.105, gw, gh)])
	for side: int in [-1, 1]:
		_wall.box(Vector3(x + side * (gw / 2 + 0.013), y, -0.013),
				Vector3(0.03, gh + 0.064, 0.116), INK)
		_wall.box(Vector3(x, y + side * (gh / 2 + 0.013), -0.013),
				Vector3(gw + 0.064, 0.03, 0.116), INK)
	if recess > 0.0:
		_lights.recess(_wall.frame, x, y, gw, gh, 0.06, recess)
	else:
		_lights.clear(_wall.frame, x, y, gw, gh, 0.06)
	if panes > 1:
		# The clear pane sits at .06, in front of these folded daytime drapes.
		for hand: int in [-1, 1]:
			var edge := Vector3(x + hand * (w / 2 - 0.105), y, 0.052)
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
		_wall.box(Vector3(x, y + side * (h / 2 - 0.062), 0.074), Vector3(w - 0.218, 0.102, 0.084), trim)
		_trim.box(Vector3(x + side * (w / 2 - 0.119), y, 0.086),
				Vector3(0.024, h - 0.182, 0.034), PEARL)
	for i in range(1, panes):
		var px := x + (w - 0.205) * (float(i) / panes - 0.5)
		_wall.box(Vector3(px, y, 0.086), Vector3(0.056, h - 0.19, 0.049), PEARL)
	_wall.box(Vector3(x, y + h * 0.129, 0.087), Vector3(w - 0.211, 0.056, 0.075), PEARL)
	if sill:
		_wall.box(Vector3(x, y - h / 2, 0.093), Vector3(w + 0.049, 0.076, 0.214), PEARL)


func _shutter(x: float, y: float, height: float) -> void:
	_wall.box(Vector3(x, y, 0.05), Vector3(0.275, height, 0.082), CEDAR)
	for i in 11:
		_trim.box(Vector3(x, y + (i - 5) * 0.103, 0.091),
				Vector3(0.206, 0.051, 0.056), CEDAR.lightened(0.11))


func _flower_box(x: float, y: float) -> void:
	_wall.box(Vector3(x, y, 0.135), Vector3(1.624, 0.182, 0.281), PLUM)
	_trim.box(Vector3(x, y + 0.07, 0.141), Vector3(1.684, 0.053, 0.297), PLUM.lightened(0.21))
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
