# Springfield Elementary. The playable ground floor ends at h. The upper
# classroom envelope wraps around its existing roof and rain hardware.
extends RefCounted

const WALL := Color("#e8bda9")
const PEACH := Color("#f1c7b0")
const PIER := Color("#b99bbc")
const CAP := Color("#846882")
const PLUM := Color("#693e64")
const LIP := Color("#976282")
const BASE := Color("#a57977")
const BLUE := Color("#396da4")
const INK := Color("#291c2a")
const IRON_DARK := Color("#423045")
const BRASS_GOLD := Color("#d9a64a")
const BRASS_LIGHT := Color("#ffe098")
const BRASS_DARK := Color("#82522a")
const CLOCK_FACE := Color("#fff9e6")
const SWEEP_RED := Color("#d94426")

const DEPTH := 15.13
const CENTER := 3.82
const NAME := "SPRINGFIELD ELEMENTARY SCHOOL"

var _holes: Array[Rect2] = []


func build(shell: RefCounted, detail: RefCounted, lights: Node, w: float, h: float) -> void:
	var half_w := w * 0.5
	var roof := h + 2.66
	var front: Transform3D = shell.frame
	for side: float in [-1.0, 1.0]:
		var span := half_w - CENTER
		var x := side * (CENTER + span * 0.5)
		# Stay behind the downpipe on the left. The window banks stop
		# short of the pipe and leave a little more wall at the corners.
		_holes.clear()
		shell.box(Vector3(x, 0.16, 0.092), Vector3(span, 0.32, 0.024), BASE)
		shell.box(Vector3(x + side * 0.065, roof + 0.09, -0.045), Vector3(span + 0.13, 0.18, 0.35), CAP)
		shell.box(Vector3(x, roof - 0.13, 0.097), Vector3(span, 0.26, 0.034), PEACH)
		var center := x - side * 0.24
		for row in 2:
			var y := 2.02 if row == 0 else h + 1.31
			_classrooms(shell, detail, lights, center, y, span - 1.16, row + int(side + 1))
		shell.pierced(x, roof * .5, .08, span, roof, WALL, _holes)
		# Close the return to the side skin, including the lower floor.
		shell.box(Vector3(side*(half_w+.04), roof*.5, .04), Vector3(.08,roof,.08), WALL)
		_hedge(shell, center, side)

		# The school sits 65 mm in from this frame on each face.
		var basis := Basis(Vector3.UP, side * PI * 0.5)
		shell.frame = front * Transform3D(basis, Vector3(side * half_w, 0, -DEPTH * 0.5))
		detail.frame = shell.frame
		_upper_wall(shell, detail, lights, DEPTH, h, roof, 2)
		shell.frame = front
		detail.frame = front
	shell.frame = front * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -DEPTH))
	detail.frame = shell.frame
	_upper_wall(shell, detail, lights, w, h, roof, 3)
	shell.frame = front
	detail.frame = front

	_box_span(shell, -half_w, half_w, roof - 0.16, roof, -DEPTH, 0, Color("#756979"))
	for x: float in [-5.4, 5.4]:
		shell.box(Vector3(x, roof + 0.15, -8), Vector3(1.6, 0.30, 1.35), CAP)
		shell.box(Vector3(x, roof + 0.33, -8), Vector3(1.72, 0.06, 1.47), PIER)
	_entry(shell, detail, lights, roof)


func _upper_wall(shell: RefCounted, detail: RefCounted, lights: Node,
		w: float, h: float, roof: float, count: int) -> void:
	var edge := w * 0.5
	_holes.clear()
	# Side caps butt against the full-width strips at the front and back.
	var cap_edge := edge - 0.22 if is_equal_approx(w, DEPTH) else edge + 0.13
	_box_span(shell, -cap_edge, cap_edge, roof, roof + 0.18, -0.22, 0.13, CAP)
	var step := w / count
	for i in count:
		var x := step * (i + 0.5) - edge
		_classrooms(shell, detail, lights, x, h + 1.31, step - 1.16, i)
	shell.pierced(0, (h+.26+roof)*.5, .08, w, roof-h-.26, WALL, _holes)
	if not is_equal_approx(w, DEPTH):
		for side: float in [-1.0, 1.0]:
			shell.box(Vector3(side*(edge+.04),(h+.26+roof)*.5,.04),Vector3(.08,roof-h-.26,.08),WALL)


func _classrooms(shell: RefCounted, detail: RefCounted, lights: Node,
		x: float, y: float, width: float, offset: int) -> void:
	var bank_w := (width - 0.30) * 0.5
	for i in 2:
		var cx := x + (i - 0.5) * (bank_w + 0.30)
		_window(shell, detail, lights, cx, y, bank_w, 1.46, 0.08, 3, offset + i)
	shell.box(Vector3(x, y, 0.12), Vector3(0.30, 1.46, 0.08), PIER)
	shell.box(Vector3(x, y - 0.79, 0.15), Vector3(width + 0.14, 0.12, 0.14), LIP)
	shell.box(Vector3(x, y + 0.78, 0.13), Vector3(width + 0.10, 0.10, 0.10), PIER)


func _window(shell: RefCounted, detail: RefCounted, lights: Node,
		x: float, y: float, width: float, height: float, z: float,
		columns: int, offset: int, trim := PLUM) -> void:
	var step := width / columns
	var top := y + height * 0.5
	var rail := y + height * 0.14
	var shade: Array[float] = [0.17, 0.31, 0.24, 0.12, 0.20, 0.39, 0.17]
	var hole := Rect2(x-width*.5+.075, y-height*.5+.075, width-.15, height-.15)
	_holes.append(hole)
	var upper := y > 4.0
	if lights != null:
		# One pane per bank. The crossbars divide it without partitions
		# between adjacent views of the same room.
		if upper:
			lights.recess(shell.frame, x, y, hole.size.x, hole.size.y, z+.022, .85)
		else:
			lights.clear(shell.frame, x, y, hole.size.x, hole.size.y, -.035)
	for i in columns:
		var cx := x + step * (i + 0.5) - width * 0.5
		var drop := height * shade[(offset * 3 + i) % shade.size()]
		if offset >= 0 and not upper:
			shell.box(Vector3(cx, top-drop*.5, -.092), Vector3(step-.005, drop, .008), Color("#f5dfbf"))
			detail.box(Vector3(cx, top-drop, -.092), Vector3(step-.012,.042,.021), Color("#c8988b"))
		if i > 0:
			shell.box(Vector3(cx - step * 0.5, y, z + 0.059),
					Vector3(0.062, height - 0.15, 0.024), trim)
	# Continue the lining through the setback to the playable room.
	_frame_bars(shell, x, y, width, height, .075 if upper else .084, z if upper else -.078, z+.093, trim)
	shell.box(Vector3(x, rail, z + 0.069), Vector3(width - 0.15, 0.067, 0.03), trim)


func _entry(shell: RefCounted, detail: RefCounted, lights: Node, roof: float) -> void:
	_holes.clear()
	# Keep the full two-metre opening and the swing of both glazed leaves.
	for side: float in [-1.0, 1.0]:
		var x := side * 2.41
		shell.box(Vector3(side * 3.03, 0.16, 0.17), Vector3(1.58, 0.32, 0.1), BASE)
		shell.box(Vector3(side * 2.02, 1.49, 0.19), Vector3(0.44, 2.98, 0.14), PIER)
		shell.box(Vector3(side * 1.40, 0.35, 0.155), Vector3(0.80, 0.70, 0.07), BLUE)
		_window(shell, detail, lights, side * 1.40, 1.505, 0.80, 1.61, 0.12, 1, -1, BLUE)
		_window(shell, detail, lights, side * 3.02, 1.55, 1.14, 1.35, 0.12, 2, 1)
		shell.pierced(x, 1.155, .12, CENTER-1.0, 2.31, PEACH, _holes)
		shell.box(Vector3(side * 3.02, 0.815, 0.19), Vector3(1.26, 0.12, 0.14), LIP)
		shell.box(Vector3(side * 2.02, 2.54, 0.30), Vector3(0.23, 0.40, 0.08), PLUM)
		detail.box(Vector3(side * 2.02, 2.54, 0.365), Vector3(0.16, 0.31, 0.05), CLOCK_FACE)
	_window(shell, detail, lights, 0, 2.645, 3.60, 0.67, 0.12, 5, -1, BLUE)
	shell.pierced(0, 2.715, .12, CENTER*2, .81, PEACH, _holes)
	_box_span(shell, -2.46, 2.46, 2.98, 3.12, 0.12, 0.95, PLUM)
	_box_span(shell, -2.52, 2.52, 3.12, 3.29, 0.235, 1.01, PIER)
	_box_span(shell, -CENTER, CENTER, roof, roof + 1.02, -3.50, 0.235, PEACH)
	_box_span(shell, -CENTER - 0.08, CENTER + 0.08, roof + 1.02, roof + 1.20, -3.58, 0.33, CAP)
	for side: float in [-1.0, 1.0]:
		_window(shell, detail, lights, side * 2.34, roof - 1.35, 1.98, 1.54, 0.235, 2, 2)
		shell.box(Vector3(side * 2.34, roof - 2.18, 0.307), Vector3(2.1, 0.12, 0.144), LIP)
	shell.pierced(0, (3.12+roof)*.5, .235, CENTER*2, roof-3.12, PEACH, _holes)
	# Side cheeks close the step between the clock bay and the wings.
	for side: float in [-1.0, 1.0]:
		shell.box(Vector3(side*CENTER, 1.56, .10), Vector3(.012,3.12,.046), PEACH)
		shell.box(Vector3(side*CENTER, (3.12+roof)*.5, .1575), Vector3(.012,roof-3.12,.161), PEACH)
	_box_span(shell, -CENTER, CENTER, 3.105, 3.12, .12, .235, PEACH)
	_box_span(shell, -1, 1, 2.30, 2.31, .002, .12, PEACH)
	_build_school_clock(shell, detail, 0.0, roof - 1.35)
	var sign_y := roof + 0.46
	shell.lettering(NAME, Vector3(0, sign_y, 0.264), 7.08, 0.35, INK)
	if lights != null:
		lights.signboard(shell.frame, NAME, 0, sign_y, 7.48, 0.74, PEACH, INK, 0.235)


# Low scalloped foliage against the walls. Leave the drain clear at the
# west end and the bicycle racks and notice board clear on the lawn.
func _hedge(shell: RefCounted, center: float, side: float) -> void:
	var greens: Array[Color] = [Color("#326254"), Color("#39654b"), Color("#275949")]
	for i in 8:
		var x := center + side * (i - 3.5) * 0.71
		var z := 0.55 + 0.05 * cos(i * 2.5)
		var height := 0.81 + 0.18 * sin(i * 1.93 + side)
		var tint := greens[i % 3]
		var origin := Vector3(x, 0.0, z)
		var apex := origin + Vector3(-0.07, height, 0.04)
		for j in 8:
			var a := Vector3.BACK.rotated(Vector3.UP, PI * j / 4)
			var b := Vector3.BACK.rotated(Vector3.UP, PI * (j + 1) / 4)
			var p := origin + a * Vector3(0.59, 0, 0.42)
			var q := origin + b * Vector3(0.59, 0, 0.42)
			var u := p.lerp(apex, 0.27) + Vector3.UP * height * 0.47
			var v := q.lerp(apex, 0.27) + Vector3.UP * height * 0.47
			shell.face(p, q, v, tint, u)
			shell.face(u, v, apex, tint.lightened(0.12))


func _build_school_clock(shell: RefCounted, detail: RefCounted, cx: float, cy: float) -> void:
	var saved_shell: Transform3D = shell.frame
	var saved_detail: Transform3D = detail.frame

	# Build the dial and stepped rim from the same sixteen spokes. Rectangular
	# strips around a circle used to overlap at every corner and leave gaps
	# between the glass and the bezel when viewed from below.
	var center := Vector3(cx, cy, 0.375)
	var hub := Vector3(cx, cy, 0.0)
	var profile: Array[Vector2] = [
		Vector2(0.874, 0.235), Vector2(0.874, 0.412), Vector2(0.811, 0.412),
		Vector2(0.795, 0.430), Vector2(0.758, 0.430), Vector2(0.745, 0.44),
		Vector2(0.713, 0.44), Vector2(0.703, 0.430), Vector2(0.703, 0.375)
	]
	var colors: Array[Color] = [
		IRON_DARK, IRON_DARK, BRASS_DARK, BRASS_GOLD,
		BRASS_GOLD, BRASS_LIGHT, BRASS_GOLD, BRASS_DARK
	]
	for i in 16:
		var a := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 16)
		var b := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + 1) / 16)
		shell.face(center, center + a * profile[-1].x, center + b * profile[-1].x, CLOCK_FACE)
		for j in colors.size():
			var start := profile[j]
			var end := profile[j + 1]
			var p := hub + Vector3.BACK * start.y
			var q := hub + Vector3.BACK * end.y
			shell.face(p + a * start.x, p + b * start.x, q + b * end.x, colors[j], q + a * end.x)
		var radial := (a + b).normalized()
		var tangent := Vector3.BACK.cross(radial)
		detail.frame = saved_detail * Transform3D(Basis(radial, tangent, Vector3.BACK), hub)
		detail.box(Vector3(0.826, 0, 0.42), Vector3(0.031, 0.033, 0.016), BRASS_GOLD)

	# A 13 mm minute tick was narrower than a pixel from across the road.
	# Broader, softer painted marks keep the 48 minor divisions distinct
	# without tiny dark side faces flashing between pixels on approach.
	for tick: int in range(60):
		var angle := PI * 0.5 - TAU * tick / 60
		var axis := Transform3D(Basis(Vector3.BACK, angle), hub)
		if tick % 5 == 0:
			shell.frame = saved_shell * axis
			var major := tick % 15 == 0
			var length := 0.115 if major else 0.091
			var width := 0.054 if major else 0.043
			shell.box(Vector3(0.605, 0, 0.383), Vector3(length, width, 0.016), INK)
			if major:
				detail.frame = saved_detail * axis
				detail.panel(0.605, 0, 0.396, 0.045, 0.026, BRASS_GOLD)
		else:
			detail.frame = saved_detail * axis
			detail.panel(0.632, 0, 0.381, 0.051, 0.029, Color("#82706a"))

	# Depth-separated 3D hands set to a dynamic classic schoolhouse 10:10 V-pose + red sweep hand.
	# Hour hand (10:10 -> 145 deg from +X) at z = 0.392..0.402.
	var hr_ang: float = deg_to_rad(145.0)
	var hr_xf: Transform3D = Transform3D(
		Basis(Vector3(cos(hr_ang), sin(hr_ang), 0.0), Vector3(-sin(hr_ang), cos(hr_ang), 0.0), Vector3(0.0, 0.0, 1.0)),
		Vector3(cx, cy, 0.0)
	)
	shell.frame = saved_shell * hr_xf
	shell.box(Vector3(0.11, 0.0, 0.397), Vector3(0.34, 0.053, 0.010), INK)
	shell.box(Vector3(0.34, 0.0, 0.397), Vector3(0.12, 0.074, 0.010), INK)

	# Minute hand (10 minutes -> 30 deg from +X) at z = 0.405..0.415.
	var mn_ang: float = deg_to_rad(30.0)
	var mn_xf: Transform3D = Transform3D(
		Basis(Vector3(cos(mn_ang), sin(mn_ang), 0.0), Vector3(-sin(mn_ang), cos(mn_ang), 0.0), Vector3(0.0, 0.0, 1.0)),
		Vector3(cx, cy, 0.0)
	)
	shell.frame = saved_shell * mn_xf
	shell.box(Vector3(0.23, 0.0, 0.410), Vector3(0.60, 0.043, 0.010), INK)

	# Sweep second hand (-52 deg from +X) at z = 0.418..0.425 + polished brass center boss at z = 0.426..0.438.
	var sc_ang: float = deg_to_rad(-52.0)
	var sc_xf: Transform3D = Transform3D(
		Basis(Vector3(cos(sc_ang), sin(sc_ang), 0.0), Vector3(-sin(sc_ang), cos(sc_ang), 0.0), Vector3(0.0, 0.0, 1.0)),
		Vector3(cx, cy, 0.0)
	)
	detail.frame = saved_detail * sc_xf
	detail.box(Vector3(0.21, 0.0, 0.4215), Vector3(0.62, 0.029, 0.007), SWEEP_RED)

	shell.frame = saved_shell
	detail.frame = saved_detail

	# Cardinal numerals inside the tick track at z = 0.388 and stepped brass center cap nut.
	detail.lettering("12", Vector3(cx, cy + 0.44, 0.388), 0.21, 0.145, INK)
	detail.lettering("3", Vector3(cx + 0.45, cy, 0.388), 0.13, 0.145, INK)
	detail.lettering("6", Vector3(cx, cy - 0.44, 0.388), 0.13, 0.145, INK)
	detail.lettering("9", Vector3(cx - 0.45, cy, 0.388), 0.13, 0.145, INK)
	_box_span(shell, cx - 0.055, cx + 0.055, cy - 0.055, cy + 0.055, 0.375, 0.428, BRASS_GOLD)
	_box_span(detail, cx - 0.032, cx + 0.032, cy - 0.032, cy + 0.032, 0.428, 0.439, BRASS_LIGHT)


# Axis-aligned box helper from explicit min/max bounds along X, Y and Z.
func _box_span(
	batch: RefCounted,
	x0: float,
	x1: float,
	y0: float,
	y1: float,
	z0: float,
	z1: float,
	tint: Color
) -> void:
	var sx: float = x1 - x0
	var sy: float = y1 - y0
	var sz: float = z1 - z0
	if sx <= 0.0005 or sy <= 0.0005 or sz <= 0.0005:
		return
	batch.box(Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(sx, sy, sz), tint)


# 4-bar rectangular picture-frame border without overlapping corner z-fighting (top/bottom full
# width, left/right fitting cleanly between top and bottom).
func _frame_bars(
	batch: RefCounted,
	cx: float,
	cy: float,
	outer_w: float,
	outer_h: float,
	bar_t: float,
	z0: float,
	z1: float,
	tint: Color
) -> void:
	var x0: float = cx - outer_w * 0.5
	var x1: float = cx + outer_w * 0.5
	var y0: float = cy - outer_h * 0.5
	var y1: float = cy + outer_h * 0.5
	_box_span(batch, x0, x1, y1 - bar_t, y1, z0, z1, tint)
	_box_span(batch, x0, x1, y0, y0 + bar_t, z0, z1, tint)
	_box_span(batch, x0, x0 + bar_t, y0 + bar_t, y1 - bar_t, z0, z1, tint)
	_box_span(batch, x1 - bar_t, x1, y0 + bar_t, y1 - bar_t, z0, z1, tint)
