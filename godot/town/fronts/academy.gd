# Springfield Elementary. The playable ground floor ends at h. The upper
# classroom envelope wraps around its existing roof and rain hardware.
extends RefCounted

const WALL: Color = Color("#e8bda9")
const PEACH: Color = Color("#f1c7b0")
const PIER: Color = Color("#b99bbc")
const CAP: Color = Color("#846882")
const PLUM: Color = Color("#693e64")
const LIP: Color = Color("#976282")
const BASE: Color = Color("#a57977")
const BLUE: Color = Color("#396da4")
const INK: Color = Color("#291c2a")
const IRON_DARK: Color = Color("#423045")
const BRASS_GOLD: Color = Color("#d9a64a")
const BRASS_LIGHT: Color = Color("#ffe098")
const BRASS_DARK: Color = Color("#82522a")
const CLOCK_FACE: Color = Color("#fff9e6")
const SWEEP_RED: Color = Color("#d94426")

const DEPTH: float = 15.13
const CENTER: float = 3.82
const SPEC_JOIN: float = -0.005
const WING_BANK_X: float = 7.20
const WING_BANK_W: float = 6.08
const UPPER_RECESS: float = 0.55
const NAME: String = "SPRINGFIELD ELEMENTARY SCHOOL"


func build(shell: RefCounted, detail: RefCounted, lights: Node, w: float, h: float) -> void:
	var half_w: float = w * 0.5
	var roof: float = h + 2.66
	var front: Transform3D = shell.frame
	for side: float in [-1.0, 1.0]:
		var span: float = half_w - CENTER
		var x: float = side * (CENTER + span * 0.5)
		var center: float = side * WING_BANK_X
		# Stay behind the downpipe on the left. The window banks stop
		# short of the pipe and leave a little more wall at the corners.
		var wx0: float = -half_w if side < 0.0 else CENTER
		var wx1: float = -CENTER if side < 0.0 else half_w
		var wing_holes: Array[Rect2] = []
		for row: int in 2:
			var ry: float = 2.02 if row == 0 else h + 1.31
			_append_classroom_holes(wing_holes, center, ry, WING_BANK_W)
		_pierced_front(shell, wx0, wx1, 0.32, roof - 0.26, 0.08, WALL, wing_holes)
		_pierced_back(shell, wx0, wx1, 0.0, roof, 0.0, WALL, wing_holes)
		if side < 0.0:
			_quad_left(shell, -half_w, 0.0, roof, 0.0, 0.08, WALL)
		else:
			_quad_right(shell, half_w, 0.0, roof, 0.0, 0.08, WALL)
		shell.box(Vector3(x, 0.16, 0.092), Vector3(span, 0.32, 0.024), BASE)
		shell.box(Vector3(x + side * 0.065, roof + 0.09, -0.045), Vector3(span + 0.13, 0.18, 0.35), CAP)
		shell.box(Vector3(x, roof - 0.13, 0.097), Vector3(span, 0.26, 0.034), PEACH)
		for row: int in 2:
			var y: float = 2.02 if row == 0 else h + 1.31
			var z_back: float = SPEC_JOIN if row == 0 else 0.0
			_classrooms(shell, detail, lights, center, y, WING_BANK_W,
					row + int(side + 1.0), row > 0, z_back)
		_hedge(shell, center, side)

		# The school sits 65 mm in from this frame on each face.
		var basis: Basis = Basis(Vector3.UP, side * PI * 0.5)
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
	var edge: float = w * 0.5
	var step: float = w / float(count)
	var upper_holes: Array[Rect2] = []
	for i: int in count:
		var hx: float = step * (float(i) + 0.5) - edge
		_append_classroom_holes(upper_holes, hx, h + 1.31, step - 1.16)
	_pierced_faces(shell, -edge, edge, h + 0.26, roof, -0.17, 0.08, WALL, upper_holes)
	_quad_bottom(shell, -edge, edge, h + 0.26, -0.17, 0.08, WALL)
	_quad_left(shell, -edge, h + 0.26, roof, -0.17, 0.08, WALL)
	_quad_right(shell, edge, h + 0.26, roof, -0.17, 0.08, WALL)
	# Side caps butt against the full-width strips at the front and back.
	var cap_edge: float = edge - 0.22 if is_equal_approx(w, DEPTH) else edge + 0.13
	_box_span(shell, -cap_edge, cap_edge, roof, roof + 0.18, -0.22, 0.13, CAP)
	for i: int in count:
		var x: float = step * (float(i) + 0.5) - edge
		_classrooms(shell, detail, lights, x, h + 1.31, step - 1.16, i, true, -0.17)


func _append_classroom_holes(holes: Array[Rect2], x: float, y: float, width: float) -> void:
	var bank_w: float = (width - 0.30) * 0.5
	for i: int in 2:
		var cx: float = x + (float(i) - 0.5) * (bank_w + 0.30)
		holes.append(Rect2(cx - bank_w * 0.5, y - 0.73, bank_w, 1.46))


func _classrooms(shell: RefCounted, detail: RefCounted, lights: Node,
		x: float, y: float, width: float, offset: int,
		is_recess: bool, z_back: float) -> void:
	var bank_w: float = (width - 0.30) * 0.5
	for i: int in 2:
		var cx: float = x + (float(i) - 0.5) * (bank_w + 0.30)
		_window(shell, detail, lights, cx, y, bank_w, 1.46, 0.08, 3,
				offset + i, is_recess, z_back, PLUM)
	shell.box(Vector3(x, y, 0.12), Vector3(0.30, 1.46, 0.08), PIER)
	shell.box(Vector3(x, y - 0.79, 0.15), Vector3(width + 0.14, 0.12, 0.14), LIP)
	shell.box(Vector3(x, y + 0.78, 0.13), Vector3(width + 0.10, 0.10, 0.10), PIER)


func _window(shell: RefCounted, detail: RefCounted, lights: Node,
		x: float, y: float, width: float, height: float, z: float,
		columns: int, offset: int, is_recess: bool, z_back: float,
		trim: Color = PLUM) -> void:
	var bar_t: float = 0.075
	var x0: float = x - width * 0.5
	var in_w: float = width - bar_t * 2.0
	var in_h: float = height - bar_t * 2.0
	var in_x0: float = x - in_w * 0.5
	var in_x1: float = x + in_w * 0.5
	var in_y0: float = y - in_h * 0.5
	var in_y1: float = y + in_h * 0.5
	var step: float = width / float(columns)
	var rail: float = y + height * 0.14
	var ry0: float = rail - 0.0335
	var ry1: float = rail + 0.0335
	var z_glass: float = z + 0.025
	var shade: Array[float] = [0.17, 0.31, 0.24, 0.12, 0.20, 0.39, 0.17]

	_frame_bars(shell, x, y, width, height, bar_t, z_back, z + 0.093, trim)

	for i: int in columns:
		var col_x0: float = in_x0 if i == 0 else (x0 + step * float(i) + 0.031)
		var col_x1: float = in_x1 if i == columns - 1 else (x0 + step * float(i + 1) - 0.031)
		_box_span(shell, col_x0, col_x1, ry0, ry1, z_glass + 0.007, z + 0.084, trim)
		if not is_recess:
			_box_span(shell, col_x0, col_x1, ry0, ry1, 0.030, z_glass - 0.007, trim)
			if offset >= 0:
				var drop: float = in_h * shade[(offset * 3 + i) % shade.size()]
				var slat_h: float = 0.036
				var slat_y0: float = in_y1 - drop - slat_h * 0.5
				var slat_y1: float = in_y1 - drop + slat_h * 0.5
				var col_cx: float = (col_x0 + col_x1) * 0.5
				_box_span(shell, col_x0 + 0.004, col_x1 - 0.004, slat_y1, in_y1,
						0.010, 0.020, Color("#f5dfbf"))
				_box_span(detail, col_x0 + 0.002, col_x1 - 0.002, slat_y0, slat_y1,
						0.007, 0.023, Color("#c8988b"))
				_box_span(detail, col_cx - 0.0045, col_cx + 0.0045,
						slat_y0 - 0.105, slat_y0, 0.011, 0.019, CLOCK_FACE)
				_box_span(detail, col_cx - 0.014, col_cx + 0.014,
						slat_y0 - 0.152, slat_y0 - 0.105, 0.008, 0.022, CLOCK_FACE)
		if i > 0:
			var mx: float = x0 + step * float(i)
			_box_span(shell, mx - 0.031, mx + 0.031, in_y0, in_y1, z_glass + 0.007, z + 0.084, trim)
			if not is_recess:
				_box_span(shell, mx - 0.031, mx + 0.031, in_y0, in_y1, 0.030, z_glass - 0.007, trim)

	if lights != null:
		if is_recess:
			lights.recess(shell.frame, x, y, in_w, in_h, z_glass, UPPER_RECESS)
		else:
			lights.clear(shell.frame, x, y, in_w, in_h, z_glass)


func _entry(shell: RefCounted, detail: RefCounted, lights: Node, roof: float) -> void:
	# Keep the full two-metre opening and the swing of both glazed leaves.
	for side: float in [-1.0, 1.0]:
		var ex0: float = -CENTER if side < 0.0 else 1.0
		var ex1: float = -1.0 if side < 0.0 else CENTER
		var entry_holes: Array[Rect2] = [
			Rect2(side * 1.40 - 0.40, 1.505 - 0.805, 0.80, 1.61),
			Rect2(side * 3.02 - 0.57, 1.55 - 0.675, 1.14, 1.35)
		]
		_pierced_faces(shell, ex0, ex1, 0.0, 2.31, 0.0, 0.12, PEACH, entry_holes)
		if side < 0.0:
			_quad_right(shell, -1.0, 0.0, 0.70, SPEC_JOIN, 0.12, PEACH)
			_quad_left(shell, -CENTER, 0.0, 2.31, 0.08, 0.12, PEACH)
		else:
			_quad_left(shell, 1.0, 0.0, 0.70, SPEC_JOIN, 0.12, PEACH)
			_quad_right(shell, CENTER, 0.0, 2.31, 0.08, 0.12, PEACH)
		shell.box(Vector3(side * 3.03, 0.16, 0.17), Vector3(1.58, 0.32, 0.1), BASE)
		shell.box(Vector3(side * 2.02, 1.49, 0.19), Vector3(0.44, 2.98, 0.14), PIER)
		shell.box(Vector3(side * 1.40, 0.35, 0.155), Vector3(0.80, 0.70, 0.07), BLUE)
		_window(shell, detail, lights, side * 1.40, 1.505, 0.80, 1.61, 0.12,
				1, -1, false, SPEC_JOIN, BLUE)
		_window(shell, detail, lights, side * 3.02, 1.55, 1.14, 1.35, 0.12,
				2, 1, false, SPEC_JOIN, PLUM)
		shell.box(Vector3(side * 3.02, 0.815, 0.19), Vector3(1.26, 0.12, 0.14), LIP)
		shell.box(Vector3(side * 2.02, 2.54, 0.30), Vector3(0.23, 0.40, 0.08), PLUM)
		detail.box(Vector3(side * 2.02, 2.54, 0.365), Vector3(0.16, 0.31, 0.05), CLOCK_FACE)
	var transom_holes: Array[Rect2] = [Rect2(-1.80, 2.31, 3.60, 0.67)]
	_pierced_faces(shell, -CENTER, CENTER, 2.31, 3.12, 0.0, 0.12, PEACH, transom_holes)
	_quad_left(shell, -CENTER, 2.31, 3.12, 0.08, 0.12, PEACH)
	_quad_right(shell, CENTER, 2.31, 3.12, 0.08, 0.12, PEACH)
	_window(shell, detail, lights, 0.0, 2.645, 3.60, 0.67, 0.12,
			5, -1, false, SPEC_JOIN, BLUE)
	_box_span(shell, -2.46, 2.46, 2.98, 3.12, 0.12, 0.95, PLUM)
	_box_span(shell, -2.52, 2.52, 3.12, 3.29, 0.235, 1.01, PIER)
	var tower_y: float = roof - 1.35
	var tower_holes: Array[Rect2] = [
		Rect2(-2.34 - 0.99, tower_y - 0.77, 1.98, 1.54),
		Rect2(2.34 - 0.99, tower_y - 0.77, 1.98, 1.54)
	]
	_pierced_faces(shell, -CENTER, CENTER, 3.12, roof, 0.0, 0.235, PEACH, tower_holes)
	_quad_left(shell, -CENTER, 3.12, roof, 0.08, 0.235, PEACH)
	_quad_right(shell, CENTER, 3.12, roof, 0.08, 0.235, PEACH)
	_quad_bottom(shell, -CENTER, -2.46, 3.12, 0.12, 0.235, PEACH)
	_quad_bottom(shell, 2.46, CENTER, 3.12, 0.12, 0.235, PEACH)
	_box_span(shell, -CENTER, CENTER, roof, roof + 1.02, -3.50, 0.235, PEACH)
	_box_span(shell, -CENTER - 0.08, CENTER + 0.08, roof + 1.02, roof + 1.20, -3.58, 0.33, CAP)
	for side: float in [-1.0, 1.0]:
		_window(shell, detail, lights, side * 2.34, tower_y, 1.98, 1.54, 0.235,
				2, 2, true, 0.0, PLUM)
		shell.box(Vector3(side * 2.34, roof - 2.18, 0.307), Vector3(2.1, 0.12, 0.144), LIP)
	_build_school_clock(shell, detail, 0.0, tower_y)
	var sign_y: float = roof + 0.46
	shell.lettering(NAME, Vector3(0, sign_y, 0.264), 7.08, 0.35, INK)
	if lights != null:
		lights.signboard(shell.frame, NAME, 0, sign_y, 7.48, 0.74, PEACH, INK, 0.235)


# Low scalloped foliage against the walls. Leave the drain clear at the
# west end and the bicycle racks and notice board clear on the lawn.
func _hedge(shell: RefCounted, center: float, side: float) -> void:
	var greens: Array[Color] = [Color("#326254"), Color("#39654b"), Color("#275949")]
	for i: int in 8:
		var x: float = center + side * (float(i) - 3.5) * 0.71
		var z: float = 0.55 + 0.05 * cos(float(i) * 2.5)
		var height: float = 0.81 + 0.18 * sin(float(i) * 1.93 + side)
		var tint: Color = greens[i % 3]
		var origin: Vector3 = Vector3(x, 0.0, z)
		var apex: Vector3 = origin + Vector3(-0.07, height, 0.04)
		for j: int in 8:
			var a: Vector3 = Vector3.BACK.rotated(Vector3.UP, PI * float(j) / 4.0)
			var b: Vector3 = Vector3.BACK.rotated(Vector3.UP, PI * float(j + 1) / 4.0)
			var p: Vector3 = origin + a * Vector3(0.59, 0, 0.42)
			var q: Vector3 = origin + b * Vector3(0.59, 0, 0.42)
			var u: Vector3 = p.lerp(apex, 0.27) + Vector3.UP * height * 0.47
			var v: Vector3 = q.lerp(apex, 0.27) + Vector3.UP * height * 0.47
			shell.face(p, q, v, tint, u)
			shell.face(u, v, apex, tint.lightened(0.12))


func _build_school_clock(shell: RefCounted, detail: RefCounted, cx: float, cy: float) -> void:
	var saved_shell: Transform3D = shell.frame
	var saved_detail: Transform3D = detail.frame

	# Build the dial and stepped rim from the same sixteen spokes. Rectangular
	# strips around a circle used to overlap at every corner and leave gaps
	# between the glass and the bezel when viewed from below.
	var center: Vector3 = Vector3(cx, cy, 0.375)
	var hub: Vector3 = Vector3(cx, cy, 0.0)
	var profile: Array[Vector2] = [
		Vector2(0.874, 0.235), Vector2(0.874, 0.412), Vector2(0.811, 0.412),
		Vector2(0.795, 0.430), Vector2(0.758, 0.430), Vector2(0.745, 0.44),
		Vector2(0.713, 0.44), Vector2(0.703, 0.430), Vector2(0.703, 0.375)
	]
	var colors: Array[Color] = [
		IRON_DARK, IRON_DARK, BRASS_DARK, BRASS_GOLD,
		BRASS_GOLD, BRASS_LIGHT, BRASS_GOLD, BRASS_DARK
	]
	for i: int in 16:
		var a: Vector3 = Vector3.RIGHT.rotated(Vector3.BACK, TAU * float(i) / 16.0)
		var b: Vector3 = Vector3.RIGHT.rotated(Vector3.BACK, TAU * float(i + 1) / 16.0)
		shell.face(center, center + a * profile[-1].x, center + b * profile[-1].x, CLOCK_FACE)
		for j: int in colors.size():
			var start: Vector2 = profile[j]
			var end: Vector2 = profile[j + 1]
			var p: Vector3 = hub + Vector3.BACK * start.y
			var q: Vector3 = hub + Vector3.BACK * end.y
			shell.face(p + a * start.x, p + b * start.x, q + b * end.x, colors[j], q + a * end.x)
		var radial: Vector3 = (a + b).normalized()
		var tangent: Vector3 = Vector3.BACK.cross(radial)
		detail.frame = saved_detail * Transform3D(Basis(radial, tangent, Vector3.BACK), hub)
		detail.box(Vector3(0.826, 0, 0.42), Vector3(0.031, 0.033, 0.016), BRASS_GOLD)

	# A 13 mm minute tick was narrower than a pixel from across the road.
	# Broader, softer painted marks keep the 48 minor divisions distinct
	# without tiny dark side faces flashing between pixels on approach.
	for tick: int in range(60):
		var angle: float = PI * 0.5 - TAU * float(tick) / 60.0
		var axis: Transform3D = Transform3D(Basis(Vector3.BACK, angle), hub)
		if tick % 5 == 0:
			shell.frame = saved_shell * axis
			var major: bool = tick % 15 == 0
			var length: float = 0.115 if major else 0.091
			var width: float = 0.054 if major else 0.043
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


func _pierced_faces(
	batch: RefCounted,
	x0: float,
	x1: float,
	y0: float,
	y1: float,
	z0: float,
	z1: float,
	tint: Color,
	holes: Array[Rect2]
) -> void:
	_pierced_front(batch, x0, x1, y0, y1, z1, tint, holes)
	_pierced_back(batch, x0, x1, y0, y1, z0, tint, holes)


func _pierced_front(
	batch: RefCounted,
	x0: float,
	x1: float,
	y0: float,
	y1: float,
	z: float,
	tint: Color,
	holes: Array[Rect2]
) -> void:
	var w: float = x1 - x0
	var h: float = y1 - y0
	if w <= 0.0005 or h <= 0.0005:
		return
	batch.pierced((x0 + x1) * 0.5, (y0 + y1) * 0.5, z, w, h, tint, holes)


func _pierced_back(
	batch: RefCounted,
	x0: float,
	x1: float,
	y0: float,
	y1: float,
	z: float,
	tint: Color,
	holes: Array[Rect2]
) -> void:
	var w: float = x1 - x0
	var h: float = y1 - y0
	if w <= 0.0005 or h <= 0.0005:
		return
	var saved: Transform3D = batch.frame
	batch.frame = saved * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	var back_holes: Array[Rect2] = []
	for r: Rect2 in holes:
		back_holes.append(Rect2(-(r.position.x + r.size.x), r.position.y, r.size.x, r.size.y))
	batch.pierced(-(x0 + x1) * 0.5, (y0 + y1) * 0.5, -z, w, h, tint, back_holes)
	batch.frame = saved


func _quad_left(
	batch: RefCounted,
	x: float,
	y0: float,
	y1: float,
	z0: float,
	z1: float,
	tint: Color
) -> void:
	batch.face(Vector3(x, y0, z0), Vector3(x, y0, z1), Vector3(x, y1, z1), tint, Vector3(x, y1, z0))


func _quad_right(
	batch: RefCounted,
	x: float,
	y0: float,
	y1: float,
	z0: float,
	z1: float,
	tint: Color
) -> void:
	batch.face(Vector3(x, y0, z1), Vector3(x, y0, z0), Vector3(x, y1, z0), tint, Vector3(x, y1, z1))


func _quad_bottom(
	batch: RefCounted,
	x0: float,
	x1: float,
	y: float,
	z0: float,
	z1: float,
	tint: Color
) -> void:
	batch.face(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), tint, Vector3(x0, y, z1))
