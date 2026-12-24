# Street-facing front and full second-story architectural envelope for Springfield Elementary.
# Replaces the default 1-story front with a two-story civic cartoon schoolhouse: golden-yellow
# sandstone central pavilion with peaked entablature and dimensional crest, bold crossing
# "SPRINGFIELD ELEMENTARY SCHOOL" frieze, 16-sided bronze-and-brass clock over a recessed
# transomed entrance portal, and terra-cotta brick classroom wings with teal windows and shades
# continuing around all four sides of the added second story.
extends RefCounted

# Warm saturated classic cartoon palette (seasons 3-8 flat cel colours and warm #1A1010 ink).
const INK: Color = Color("#1A1010")
const IRON_DARK: Color = Color("#2B2326")
const IRON_LIGHT: Color = Color("#4B4046")

# Golden-yellow sandstone central pavilion, quoins, belt courses, sills, lintels and pediment.
const SAND_MAIN: Color = Color("#F0C24B")
const SAND_LIGHT: Color = Color("#FAD66B")
const SAND_CREAM: Color = Color("#FFF0B8")
const SAND_MID: Color = Color("#DDA735")
const SAND_DEEP: Color = Color("#BE8722")
const PLINTH_STONE: Color = Color("#9A7745")
const PLINTH_DARK: Color = Color("#7E5F34")

# Terra-cotta brick classroom wings and matching second-story side/rear masonry.
const BRICK_MAIN: Color = Color("#C95B3C")
const BRICK_WARM: Color = Color("#DA6D4B")
const BRICK_SHADE: Color = Color("#A8442A")
const BRICK_DARK: Color = Color("#82311D")

# Teal classroom window frames, sashes, cartoon glass and warm buff roller shades.
const TEAL_FRAME: Color = Color("#247873")
const TEAL_LIGHT: Color = Color("#3BA19A")
const TEAL_DARK: Color = Color("#16524F")
const GLASS_DAY: Color = Color("#4EB0B8")
const SHADE_TAN: Color = Color("#F5DFA3")
const SHADE_HEM: Color = Color("#D9B872")

# Civic brass hardware, clock dial, weathered copper accents and second-story flat roof deck.
const BRASS_GOLD: Color = Color("#E8B931")
const BRASS_LIGHT: Color = Color("#FFE175")
const BRASS_DARK: Color = Color("#A67B14")
const CLOCK_FACE: Color = Color("#FFF9E6")
const SWEEP_RED: Color = Color("#D94426")
const SCONCE_GLOW: Color = Color("#FFF1B0")
const COPPER_MAIN: Color = Color("#3A8E7F")
const COPPER_DARK: Color = Color("#28695D")
const ROOF_DECK: Color = Color("#5C5963")
const ROOF_GRAVEL: Color = Color("#6D6A75")

const PAV_HALF_W: float = 4.30
const STORY2_DEPTH: float = 15.0


func build(shell: RefCounted, detail: RefCounted, lights: Node, w: float, h: float) -> void:
	var half_w: float = w * 0.5
	var y_1f: float = maxf(h, 3.80)
	# Clear the existing h + 0.5m lower parapet and enclose roof vents up to 5.1m inside the 2nd story.
	var y_belt_top: float = y_1f + 0.62
	var y_2f_cornice: float = maxf(y_1f + 3.22, 5.60)
	var y_2f_roof: float = y_2f_cornice + 0.32
	var y_2f_parapet: float = y_2f_roof + 0.19

	_build_front_wing(shell, detail, lights, -1.0, half_w, y_1f, y_belt_top, y_2f_cornice, y_2f_roof, y_2f_parapet)
	_build_front_wing(shell, detail, lights, 1.0, half_w, y_1f, y_belt_top, y_2f_cornice, y_2f_roof, y_2f_parapet)
	_build_central_pavilion(shell, detail, lights, y_1f, y_belt_top, y_2f_cornice, y_2f_roof)
	_build_entablature_and_pediment(shell, detail, lights, y_2f_cornice, y_2f_roof)
	_build_second_story_sides_and_rear(shell, detail, lights, w, half_w, y_1f, y_belt_top, y_2f_cornice, y_2f_roof, y_2f_parapet)
	_build_second_story_roof(shell, detail, w, half_w, y_2f_roof, y_2f_parapet)
	_build_corner_quoins(shell, detail, half_w, y_1f, y_belt_top, y_2f_cornice)


# Builds either the left (side = -1) or right (side = +1) two-story terra-cotta brick front wing.
# The left wing notches horizontal stone projections around x = -w/2 + 0.45 so the existing scene
# downpipe at z = 0.185 drops straight down with comfortable clearance.
func _build_front_wing(
	shell: RefCounted,
	detail: RefCounted,
	lights: Node,
	side: float,
	half_w: float,
	y_1f: float,
	y_belt_top: float,
	y_2f_cornice: float,
	y_2f_roof: float,
	y_2f_parapet: float
) -> void:
	var x_in: float = PAV_HALF_W
	var x_out: float = half_w
	var x0: float = -x_out if side < 0.0 else x_in
	var x1: float = -x_in if side < 0.0 else x_out
	var wing_mid: float = (x0 + x1) * 0.5
	var wing_span: float = x1 - x0

	# Light-tight backing wall from z = 0.000 to 0.045 (0.010m behind z = 0.055 window glass).
	shell.box(Vector3(wing_mid, y_2f_roof * 0.5, 0.0225), Vector3(wing_span, y_2f_roof, 0.045), BRICK_DARK)

	var zone_in: float = PAV_HALF_W + 0.42
	var zone_out: float = maxf(half_w - 0.96, zone_in + 3.60)
	var bank_center: float = side * ((zone_in + zone_out) * 0.5)
	var avail: float = zone_out - zone_in
	var win_w: float = clampf(avail * 0.218, 0.92, 1.18)
	var win_step: float = clampf(avail * 0.326, win_w + 0.36, 1.76)
	var c0: float = bank_center - win_step
	var c1: float = bank_center
	var c2: float = bank_center + win_step

	var wy1_lo: float = 1.02
	var wy1_hi: float = minf(2.94, y_1f - 0.62)
	var wy2_lo: float = y_belt_top + 0.32
	var wy2_hi: float = y_2f_cornice - 0.52

	# Outer terra-cotta brick wall face at z = 0.095 with true recessed 3-window pockets per story.
	_pier_band_wall_3(shell, x0, x1, 0.0, y_1f, wy1_lo, wy1_hi, c0, c1, c2, win_w, 0.045, 0.095, BRICK_MAIN)
	_pier_band_wall_3(shell, x0, x1, y_belt_top, y_2f_cornice, wy2_lo, wy2_hi, c0, c1, c2, win_w, 0.045, 0.095, BRICK_MAIN)

	# Stone foundation plinth (y = 0..0.62) and inter-story belt course (y = y_1f..y_belt_top).
	var pipe_x: float = -half_w + 0.45
	if side < 0.0:
		_notched_band(shell, x0, x1, 0.0, 0.52, 0.045, 0.142, 0.115, pipe_x, 0.16, PLINTH_STONE)
		_notched_band(shell, x0, x1, 0.52, 0.62, 0.045, 0.158, 0.118, pipe_x, 0.16, SAND_LIGHT)
		_notched_band(shell, x0, x1, y_1f, y_1f + 0.42, 0.000, 0.138, 0.115, pipe_x, 0.16, SAND_MID)
		_notched_band(shell, x0, x1, y_1f + 0.42, y_belt_top, 0.000, 0.176, 0.118, pipe_x, 0.16, SAND_LIGHT)
	else:
		_box_span(shell, x0, x1, 0.0, 0.52, 0.045, 0.142, PLINTH_STONE)
		_box_span(shell, x0, x1, 0.52, 0.62, 0.045, 0.158, SAND_LIGHT)
		_box_span(shell, x0, x1, y_1f, y_1f + 0.42, 0.000, 0.138, SAND_MID)
		_box_span(shell, x0, x1, y_1f + 0.42, y_belt_top, 0.000, 0.176, SAND_LIGHT)

	# Upper second-story sandstone cornice and brick/sandstone parapet up to y_2f_parapet (~7.71m).
	_box_span(shell, x0, x1, y_2f_cornice, y_2f_cornice + 0.14, 0.000, 0.145, SAND_MID)
	_box_span(shell, x0, x1, y_2f_cornice + 0.14, y_2f_roof, 0.000, 0.215, SAND_LIGHT)
	_box_span(shell, x0, x1, y_2f_roof, y_2f_parapet - 0.08, 0.000, 0.125, BRICK_SHADE)
	_box_span(shell, x0, x1, y_2f_parapet - 0.08, y_2f_parapet, -0.040, 0.165, SAND_LIGHT)

	# Raised warm terra-cotta pilasters framing the 3-window classroom banks and dividing piers.
	var pil_xs: Array[float] = [
		bank_center - win_step - win_w * 0.5 - 0.30,
		(c0 + c1) * 0.5,
		(c1 + c2) * 0.5,
		bank_center + win_step + win_w * 0.5 + 0.30
	]
	for i: int in range(4):
		var px: float = pil_xs[i]
		var pw: float = 0.24 if (i == 0 or i == 3) else 0.22
		if px - pw * 0.5 <= x0 + 0.30 or px + pw * 0.5 >= x1 - 0.06:
			continue
		if side < 0.0 and absf(px - pipe_x) < 0.30:
			continue
		_box_span(detail, px - pw * 0.5, px + pw * 0.5, 0.62, y_1f, 0.095, 0.124, BRICK_WARM)
		_box_span(detail, px - pw * 0.5 - 0.02, px + pw * 0.5 + 0.02, y_1f - 0.16, y_1f, 0.124, 0.142, SAND_MAIN)
		_box_span(detail, px - pw * 0.5, px + pw * 0.5, y_belt_top, y_2f_cornice, 0.095, 0.124, BRICK_WARM)
		_box_span(detail, px - pw * 0.5 - 0.02, px + pw * 0.5 + 0.02, y_2f_cornice - 0.16, y_2f_cornice, 0.124, 0.145, SAND_MAIN)

	# Continuous sandstone classroom window-bank sills and recessed spandrel aprons under each trio.
	var bank_lo: float = c0 - win_w * 0.5 - 0.14
	var bank_hi: float = c2 + win_w * 0.5 + 0.14
	_box_span(shell, bank_lo, bank_hi, wy1_lo - 0.11, wy1_lo, 0.045, 0.184, SAND_LIGHT)
	_box_span(detail, bank_lo + 0.04, bank_hi - 0.04, wy1_lo - 0.17, wy1_lo - 0.11, 0.095, 0.148, SAND_MID)
	_box_span(shell, bank_lo, bank_hi, wy2_lo - 0.11, wy2_lo, 0.045, 0.184, SAND_LIGHT)
	_box_span(detail, bank_lo + 0.04, bank_hi - 0.04, wy2_lo - 0.17, wy2_lo - 0.11, 0.095, 0.148, SAND_MID)

	# Decorative recessed brick spandrel panels below 1st-floor sills and between stories.
	var centers: Array[float] = [c0, c1, c2]
	var shades_1f: Array[float] = [0.30, 0.44, 0.24] if side < 0.0 else [0.36, 0.26, 0.46]
	var shades_2f: Array[float] = [0.42, 0.28, 0.35] if side < 0.0 else [0.25, 0.40, 0.32]
	for i: int in range(3):
		var wx: float = centers[i]
		_box_span(detail, wx - win_w * 0.42, wx + win_w * 0.42, 0.68, wy1_lo - 0.21, 0.095, 0.110, BRICK_SHADE)
		_box_span(detail, wx - win_w * 0.42, wx + win_w * 0.42, y_1f + 0.10, y_1f + 0.32, 0.138, 0.154, SAND_MAIN)
		_add_classroom_window(shell, detail, lights, wx, (wy1_lo + wy1_hi) * 0.5, win_w, wy1_hi - wy1_lo, 0.095, shades_1f[i], false)
		_add_classroom_window(shell, detail, lights, wx, (wy2_lo + wy2_hi) * 0.5, win_w, wy2_hi - wy2_lo, 0.095, shades_2f[i], false)

	# Cornice dentil blocks along the wing entablature.
	var dentil_count: int = maxi(int(wing_span / 0.34), 1)
	for d_idx: int in range(dentil_count):
		var dx: float = x0 + 0.22 + (float(d_idx) + 0.5) * ((wing_span - 0.44) / float(dentil_count))
		_box_span(detail, dx - 0.075, dx + 0.075, y_2f_cornice + 0.03, y_2f_cornice + 0.13, 0.145, 0.182, SAND_LIGHT)


# Central golden-yellow sandstone pavilion: recessed entrance portal with unobstructed x=-1..1
# y=0..2.30 doorway, sidelights, 4-light transom row, wide carved lintel, tactile plaques/sconces,
# flanking administrative windows, and the 16-sided bronze-and-brass schoolhouse clock above.
func _build_central_pavilion(
	shell: RefCounted,
	detail: RefCounted,
	lights: Node,
	y_1f: float,
	y_belt_top: float,
	y_2f_cornice: float,
	y_2f_roof: float
) -> void:
	# Outer flanking 1st-floor sandstone bays (x = -4.30..-2.44 and +2.44..+4.30).
	var portal_outer: float = 2.44
	var portal_inner: float = 1.94
	var wy1_lo: float = 1.04
	var wy1_hi: float = minf(2.94, y_1f - 0.62)

	for s_idx: int in range(2):
		var side: float = -1.0 if s_idx == 0 else 1.0
		var bx0: float = -PAV_HALF_W if side < 0.0 else portal_outer
		var bx1: float = -portal_outer if side < 0.0 else PAV_HALF_W
		var owx: float = side * 3.42
		var oww: float = 0.96

		# Backing wall (z = 0..0.045) and 1st-floor sandstone wall (z = 0.045..0.165) around office window.
		_box_span(shell, bx0, bx1, 0.0, y_1f, 0.000, 0.045, SAND_DEEP)
		_pier_band_wall_1(shell, bx0, bx1, 0.0, y_1f, wy1_lo, wy1_hi, owx, oww, 0.045, 0.165, SAND_MAIN)
		_box_span(shell, bx0, bx1, 0.0, 0.54, 0.045, 0.205, PLINTH_STONE)
		_box_span(shell, bx0, bx1, 0.54, 0.64, 0.045, 0.222, SAND_LIGHT)
		_add_classroom_window(shell, detail, lights, owx, (wy1_lo + wy1_hi) * 0.5, oww, wy1_hi - wy1_lo, 0.165, 0.34 if side < 0.0 else 0.26, true)

		# Pavilion edge rusticated sandstone pilaster clasp at x = +-4.14.
		var edge_lo: float = -PAV_HALF_W - 0.04 if side < 0.0 else PAV_HALF_W - 0.30
		var edge_hi: float = -PAV_HALF_W + 0.30 if side < 0.0 else PAV_HALF_W + 0.04
		_box_span(shell, edge_lo, edge_hi, 0.64, y_1f, 0.095, 0.198, SAND_MID)
		_box_span(shell, edge_lo, edge_hi, y_belt_top, y_2f_cornice, 0.095, 0.198, SAND_MID)
		for r_idx: int in range(6):
			var ry0: float = 0.74 + float(r_idx) * 0.52
			if ry0 + 0.34 < y_1f - 0.06:
				_box_span(detail, edge_lo - 0.01, edge_hi + 0.01, ry0, ry0 + 0.36, 0.198, 0.216, SAND_LIGHT)
		for r2_idx: int in range(5):
			var r2y0: float = y_belt_top + 0.12 + float(r2_idx) * 0.50
			if r2y0 + 0.34 < y_2f_cornice - 0.06:
				_box_span(detail, edge_lo - 0.01, edge_hi + 0.01, r2y0, r2y0 + 0.34, 0.198, 0.216, SAND_LIGHT)

		# Monumental entrance portal pilaster (x = +-1.94..+-2.44), strictly z <= 0.276 below y = 2.30m.
		var px0: float = -portal_outer if side < 0.0 else portal_inner
		var px1: float = -portal_inner if side < 0.0 else portal_outer
		_box_span(shell, px0, px1, 0.0, 0.54, 0.000, 0.268, PLINTH_STONE)
		_box_span(shell, px0 - 0.02, px1 + 0.02, 0.54, 0.64, 0.000, 0.275, SAND_LIGHT)
		_box_span(shell, px0, px1, 0.64, 2.70, 0.000, 0.250, SAND_MAIN)
		# Subtle raised ashlar flutes on portal pilaster shaft (z <= 0.264 < 0.28m).
		_box_span(detail, px0 + 0.05, px0 + 0.14, 0.74, 2.62, 0.250, 0.262, SAND_LIGHT)
		_box_span(detail, px1 - 0.14, px1 - 0.05, 0.74, 2.62, 0.250, 0.262, SAND_LIGHT)
		# Stepped Doric capital above y = 2.70m supporting the wide entrance lintel.
		_box_span(shell, px0 - 0.04, px1 + 0.04, 2.70, 2.84, 0.000, 0.278, SAND_MID)
		_box_span(shell, px0 - 0.08, px1 + 0.08, 2.84, 2.98, 0.000, 0.305, SAND_LIGHT)

		# Recessed entrance alcove cheek bays (x = -1.94..-1.00 and +1.00..+1.94, y = 0..2.31).
		# Doorway x = -1.00..+1.00, y = 0.00..2.30 remains 100% open.
		var jx_door: float = side * 1.00
		var jx_mid: float = side * 1.18
		var jx_out: float = side * portal_inner
		var j0: float = minf(jx_door, jx_mid)
		var j1: float = maxf(jx_door, jx_mid)
		var s0: float = minf(jx_mid, jx_out)
		var s1: float = maxf(jx_mid, jx_out)

		# Solid 3D inner doorway jamb post and teal door frame trim stopping cleanly at x = +-1.00.
		_box_span(shell, j0, j1, 0.0, 2.31, 0.000, 0.118, SAND_MID)
		var trim0: float = -1.06 if side < 0.0 else 1.00
		var trim1: float = -1.00 if side < 0.0 else 1.06
		_box_span(shell, trim0, trim1, 0.0, 2.31, 0.000, 0.136, TEAL_DARK)

		# Recessed wainscot base (y = 0..0.90) and tall glazed sidelight window (y = 0.98..2.24).
		_box_span(shell, s0, s1, 0.0, 2.31, 0.000, 0.045, SAND_DEEP)
		_box_span(shell, s0, s1, 0.0, 0.44, 0.045, 0.110, PLINTH_DARK)
		_box_span(shell, s0, s1, 0.44, 0.90, 0.045, 0.096, SAND_MID)
		_box_span(detail, s0 + 0.08, s1 - 0.08, 0.52, 0.84, 0.096, 0.112, TEAL_FRAME)
		_box_span(shell, s0, s1, 0.90, 0.98, 0.045, 0.134, SAND_LIGHT)
		_box_span(shell, s0, s1, 2.24, 2.31, 0.045, 0.112, SAND_MAIN)

		var sl_cx: float = (s0 + s1) * 0.5
		var sl_w: float = (s1 - s0) - 0.12
		var sl_cy: float = 1.61
		var sl_h: float = 1.26
		_box_span(shell, s0, sl_cx - sl_w * 0.5, 0.98, 2.24, 0.045, 0.098, SAND_MAIN)
		_box_span(shell, sl_cx + sl_w * 0.5, s1, 0.98, 2.24, 0.045, 0.098, SAND_MAIN)
		shell.panel(sl_cx, sl_cy, 0.055, sl_w, sl_h, GLASS_DAY)
		if lights != null:
			lights.glass(shell.frame, sl_cx, sl_cy, sl_w, sl_h)
		_frame_bars(shell, sl_cx, sl_cy, sl_w, sl_h, 0.055, 0.055, 0.112, TEAL_FRAME)
		_box_span(detail, sl_cx - 0.018, sl_cx + 0.018, sl_cy - sl_h * 0.5, sl_cy + sl_h * 0.5, 0.076, 0.094, TEAL_LIGHT)
		_box_span(detail, sl_cx - sl_w * 0.5, sl_cx + sl_w * 0.5, sl_cy - 0.018, sl_cy + 0.018, 0.076, 0.094, TEAL_LIGHT)
		_box_span(detail, sl_cx - sl_w * 0.5, sl_cx + sl_w * 0.5, sl_cy + 0.30, sl_cy + 0.335, 0.076, 0.094, TEAL_LIGHT)

	# Tactile arm's-length props on portal pilasters (strictly z <= 0.277 < 0.28m) + overhead sconces.
	_build_tactile_entrance_props(detail)
	_build_portal_sconce(shell, detail, -2.19, 2.58)
	_build_portal_sconce(shell, detail, 2.19, 2.58)

	# Transom bar at y = 2.31..2.42 (keeping y = 0..2.30 completely clear) and 4 glazed transoms.
	_box_span(shell, -portal_inner, portal_inner, 2.31, 2.37, 0.000, 0.148, TEAL_DARK)
	_box_span(shell, -portal_inner, portal_inner, 2.37, 2.43, 0.000, 0.170, SAND_LIGHT)
	_box_span(shell, -portal_inner, portal_inner, 2.43, 2.98, 0.000, 0.045, SAND_DEEP)
	_box_span(shell, -portal_inner, portal_inner, 2.91, 2.98, 0.045, 0.120, TEAL_FRAME)

	var tr_w: float = 0.80
	var tr_h: float = 0.46
	var tr_cy: float = 2.67
	var tr_xs: Array[float] = [-1.41, -0.47, 0.47, 1.41]
	# Vertical mullions dividing the 4 transom lights inside the recessed bay.
	var mul_xs: Array[float] = [-1.88, -0.94, 0.0, 0.94, 1.88]
	for m_idx: int in range(5):
		var mx: float = mul_xs[m_idx]
		var mw: float = 0.12 if (m_idx == 0 or m_idx == 4) else 0.14
		_box_span(shell, mx - mw * 0.5, mx + mw * 0.5, 2.43, 2.91, 0.045, 0.118, TEAL_FRAME)
		_box_span(detail, mx - 0.025, mx + 0.025, 2.44, 2.90, 0.118, 0.130, TEAL_LIGHT)
	for t_idx: int in range(4):
		var tx: float = tr_xs[t_idx]
		shell.panel(tx, tr_cy, 0.055, tr_w, tr_h, GLASS_DAY)
		if lights != null:
			lights.glass(shell.frame, tx, tr_cy, tr_w, tr_h)
		_box_span(detail, tx - 0.016, tx + 0.016, tr_cy - tr_h * 0.5, tr_cy + tr_h * 0.5, 0.076, 0.092, TEAL_LIGHT)
		_box_span(detail, tx - tr_w * 0.5, tx + tr_w * 0.5, tr_cy - 0.016, tr_cy + 0.016, 0.076, 0.092, TEAL_LIGHT)

	# Wide monumental entrance lintel (y = 2.98..3.60, projecting to z = 0.385 above y = 2.30m)
	# with coffered soffit overhead and recessed "MAIN ENTRANCE" carved stone frieze.
	_box_span(shell, -2.64, 2.64, 2.98, 3.08, 0.000, 0.335, SAND_MID)
	for cof_idx: int in range(3):
		var cx: float = (float(cof_idx) - 1.0) * 1.16
		_box_span(detail, cx - 0.44, cx + 0.44, 2.965, 2.98, 0.075, 0.255, SAND_DEEP)
	_box_span(shell, -2.68, 2.68, 3.08, 3.48, 0.000, 0.335, SAND_MAIN)
	_box_span(shell, -2.82, 2.82, 3.48, 3.60, 0.000, 0.385, SAND_LIGHT)
	# Carved lintel tablet and scroll brackets.
	_box_span(shell, -2.10, 2.10, 3.14, 3.42, 0.335, 0.346, SAND_CREAM)
	_frame_bars(detail, 0.0, 3.28, 4.20, 0.28, 0.035, 0.346, 0.362, SAND_LIGHT)
	detail.lettering("MAIN ENTRANCE", Vector3(0.0, 3.28, 0.357), 2.35, 0.16, INK)
	for b_idx: int in range(2):
		var b_side: float = -1.0 if b_idx == 0 else 1.0
		var rx: float = b_side * 1.62
		_box_span(detail, rx - 0.06, rx + 0.06, 3.22, 3.34, 0.346, 0.366, BRASS_GOLD)
		var scx: float = b_side * 2.54
		_box_span(detail, scx - 0.11, scx + 0.11, 2.84, 2.98, 0.240, 0.325, SAND_DEEP)

	# Sandstone spandrel above the entrance lintel up to y_1f, then pavilion inter-story belt course.
	_box_span(shell, -portal_outer, portal_outer, 3.60, y_1f, 0.000, 0.165, SAND_MAIN)
	_box_span(shell, -PAV_HALF_W - 0.08, PAV_HALF_W + 0.08, y_1f, y_1f + 0.42, 0.000, 0.205, SAND_MID)
	_box_span(shell, -PAV_HALF_W - 0.14, PAV_HALF_W + 0.14, y_1f + 0.42, y_belt_top, 0.000, 0.245, SAND_LIGHT)
	for met_idx: int in range(7):
		var met_x: float = (float(met_idx) - 3.0) * 1.16
		var met_col: Color = TEAL_FRAME if (met_idx % 2 == 0) else BRICK_MAIN
		_box_span(detail, met_x - 0.28, met_x + 0.28, y_1f + 0.11, y_1f + 0.31, 0.205, 0.220, met_col)

	# Second story of the central golden-yellow sandstone pavilion (y = y_belt_top..y_2f_roof):
	# two tall flanking windows at x = +-2.96 framing the central bronze-and-brass clock bay.
	var wy2_lo: float = y_belt_top + 0.32
	var wy2_hi: float = y_2f_cornice - 0.52
	_box_span(shell, -PAV_HALF_W, PAV_HALF_W, y_belt_top, y_2f_roof, 0.000, 0.045, SAND_DEEP)
	_pier_band_wall_2(shell, -PAV_HALF_W, PAV_HALF_W, y_belt_top, y_2f_roof, wy2_lo, wy2_hi, -2.96, 2.96, 1.14, 0.045, 0.165, SAND_MAIN)
	_add_classroom_window(shell, detail, lights, -2.96, (wy2_lo + wy2_hi) * 0.5, 1.14, wy2_hi - wy2_lo, 0.165, 0.28, true)
	_add_classroom_window(shell, detail, lights, 2.96, (wy2_lo + wy2_hi) * 0.5, 1.14, wy2_hi - wy2_lo, 0.165, 0.34, true)

	# Twin fluted pilasters framing the clock bay (x = +-1.62).
	for cp_idx: int in range(2):
		var cps: float = -1.0 if cp_idx == 0 else 1.0
		var cpx: float = cps * 1.62
		_box_span(shell, cpx - 0.19, cpx + 0.19, y_belt_top, y_2f_cornice - 0.26, 0.165, 0.215, SAND_MID)
		_box_span(detail, cpx - 0.09, cpx + 0.09, y_belt_top + 0.16, y_2f_cornice - 0.42, 0.215, 0.230, SAND_LIGHT)
		_box_span(shell, cpx - 0.24, cpx + 0.24, y_2f_cornice - 0.40, y_2f_cornice - 0.24, 0.165, 0.245, SAND_LIGHT)

	var clock_y: float = y_belt_top + 1.10
	_build_school_clock(shell, detail, 0.0, clock_y, y_belt_top)


# Tactile arm's-length entrance props mounted solidly on the portal pilasters below y = 2.30m
# while remaining strictly within z <= 0.277m (< 0.28m limit).
func _build_tactile_entrance_props(detail: RefCounted) -> void:
	# Right portal pilaster (x = +2.19, y = 1.33..1.75): cast-brass cornerstone dedication plaque.
	_box_span(detail, 2.01, 2.37, 1.33, 1.75, 0.250, 0.264, BRASS_DARK)
	_frame_bars(detail, 2.19, 1.54, 0.36, 0.42, 0.024, 0.264, 0.275, BRASS_GOLD)
	for rx_i: int in range(2):
		for ry_i: int in range(2):
			var bx: float = 2.045 if rx_i == 0 else 2.335
			var by: float = 1.365 if ry_i == 0 else 1.715
			_box_span(detail, bx - 0.014, bx + 0.014, by - 0.014, by + 0.014, 0.264, 0.277, BRASS_LIGHT)
	detail.lettering("SPRINGFIELD", Vector3(2.19, 1.63, 0.274), 0.28, 0.046, BRASS_LIGHT)
	detail.lettering("ELEMENTARY", Vector3(2.19, 1.54, 0.274), 0.28, 0.046, BRASS_LIGHT)
	detail.lettering("AD 1952", Vector3(2.19, 1.43, 0.274), 0.19, 0.040, SAND_CREAM)

	# Left portal pilaster (x = -2.19, y = 1.24..1.58): vintage brass visitor intercom & bell push.
	_box_span(detail, -2.30, -2.08, 1.24, 1.58, 0.250, 0.263, BRASS_GOLD)
	_frame_bars(detail, -2.19, 1.41, 0.22, 0.34, 0.018, 0.263, 0.272, IRON_DARK)
	for slot_i: int in range(5):
		var sy: float = 1.44 + float(slot_i) * 0.022
		_box_span(detail, -2.255, -2.125, sy, sy + 0.010, 0.263, 0.272, INK)
	detail.lettering("OFFICE", Vector3(-2.19, 1.39, 0.273), 0.14, 0.032, INK)
	_box_span(detail, -2.225, -2.155, 1.275, 1.345, 0.263, 0.271, IRON_DARK)
	_box_span(detail, -2.210, -2.170, 1.290, 1.330, 0.271, 0.277, CLOCK_FACE)


# Wrought-iron and brass civic lantern sconce mounted at y >= 2.36m (above 2.30m head/doorway line).
func _build_portal_sconce(shell: RefCounted, detail: RefCounted, x: float, y: float) -> void:
	_box_span(detail, x - 0.075, x + 0.075, y - 0.20, y + 0.06, 0.250, 0.272, IRON_DARK)
	_box_span(detail, x - 0.025, x + 0.025, y - 0.12, y - 0.06, 0.272, 0.345, IRON_DARK)
	_box_span(detail, x - 0.055, x + 0.055, y - 0.06, y - 0.02, 0.295, 0.375, BRASS_GOLD)
	_box_span(shell, x - 0.085, x + 0.085, y - 0.02, y + 0.22, 0.285, 0.385, SCONCE_GLOW)
	# Dark iron corner ribs and pitched brass lantern cap.
	for cx_i: int in range(2):
		for cz_i: int in range(2):
			var rx: float = (x - 0.088) if cx_i == 0 else (x + 0.072)
			var rz: float = 0.282 if cz_i == 0 else 0.372
			_box_span(detail, rx, rx + 0.016, y - 0.02, y + 0.22, rz, rz + 0.016, INK)
	_box_span(shell, x - 0.115, x + 0.115, y + 0.22, y + 0.26, 0.268, 0.402, IRON_DARK)
	_box_span(detail, x - 0.065, x + 0.065, y + 0.26, y + 0.30, 0.300, 0.370, BRASS_GOLD)


# Impressive 16-sided 3D bronze-and-brass schoolhouse clock mounted on a sculpted sandstone
# console cradle above the entrance, crowned by a copper hood and brass school bell finial.
func _build_school_clock(shell: RefCounted, detail: RefCounted, cx: float, cy: float, y_belt_top: float) -> void:
	# Carved sandstone backing medallion, console cradle resting on belt course, and copper hood crest.
	_box_span(shell, cx - 1.02, cx + 1.02, cy - 0.90, cy + 0.88, 0.165, 0.235, SAND_MID)
	_box_span(shell, cx - 0.62, cx + 0.62, y_belt_top, cy - 0.72, 0.165, 0.305, SAND_LIGHT)
	_box_span(detail, cx - 0.44, cx + 0.44, y_belt_top + 0.06, cy - 0.78, 0.305, 0.345, SAND_MAIN)
	# Copper hood & miniature brass school bell finial crowning the clock drum clear of the architrave.
	_box_span(shell, cx - 0.96, cx + 0.96, cy + 0.82, cy + 0.93, 0.165, 0.355, COPPER_MAIN)
	_box_span(shell, cx - 0.64, cx + 0.64, cy + 0.93, cy + 1.02, 0.165, 0.335, COPPER_DARK)
	_box_span(detail, cx - 0.14, cx + 0.14, cy + 1.02, cy + 1.16, 0.245, 0.325, BRASS_GOLD)
	_box_span(detail, cx - 0.19, cx + 0.19, cy + 1.02, cy + 1.07, 0.230, 0.340, BRASS_LIGHT)

	var saved_shell: Transform3D = shell.frame
	var saved_detail: Transform3D = detail.frame

	var sides: int = 16
	var r_outer: float = 0.86
	var r_dial: float = 0.72
	var seg_len: float = 2.0 * r_outer * tan(PI / float(sides)) + 0.015
	var inner_seg_len: float = 2.0 * 0.77 * tan(PI / float(sides)) + 0.012

	# 16-sided recessed ivory dial polygon at z = 0.375m (CCW triangles from center).
	var center_pt: Vector3 = Vector3(cx, cy, 0.375)
	for i: int in range(sides):
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var p0: Vector3 = Vector3(cx + r_dial * cos(a0), cy + r_dial * sin(a0), 0.375)
		var p1: Vector3 = Vector3(cx + r_dial * cos(a1), cy + r_dial * sin(a1), 0.375)
		shell.face(center_pt, p0, p1, CLOCK_FACE)

	# 16-sided bronze outer casing drum, stepped brass bezel, highlight chamfer and perimeter rivets.
	for i: int in range(sides):
		var ang: float = (TAU * (float(i) + 0.5)) / float(sides)
		var dir: Vector3 = Vector3(cos(ang), sin(ang), 0.0)
		var tang: Vector3 = Vector3(-sin(ang), cos(ang), 0.0)
		var basis_rh: Basis = Basis(dir, tang, Vector3(0.0, 0.0, 1.0))
		var pivot: Vector3 = Vector3(cx, cy, 0.0)
		shell.frame = saved_shell * Transform3D(basis_rh, pivot)
		detail.frame = saved_detail * Transform3D(basis_rh, pivot)

		# Outer dark bronze casing ring (radius 0.72..0.86, z = 0.235..0.412).
		shell.box(Vector3(0.79, 0.0, 0.3235), Vector3(0.14, seg_len, 0.177), IRON_DARK)
		# Stepped polished brass bezel (radius 0.69..0.80, z = 0.412..0.430).
		shell.box(Vector3(0.745, 0.0, 0.421), Vector3(0.11, inner_seg_len, 0.018), BRASS_GOLD)
		# Graphic brass highlight rim & dark bronze rivet stud.
		detail.box(Vector3(0.735, 0.0, 0.435), Vector3(0.045, inner_seg_len * 0.92, 0.010), BRASS_LIGHT)
		detail.box(Vector3(0.815, 0.0, 0.419), Vector3(0.028, 0.028, 0.014), BRASS_LIGHT)

	# 12 raised hour markers (shell) and 36 intermediate minute ticks (detail) at z = 0.375..0.390.
	for tick: int in range(60):
		var t_ang: float = (PI * 0.5) - (TAU * float(tick) / 60.0)
		var t_dir: Vector3 = Vector3(cos(t_ang), sin(t_ang), 0.0)
		var t_tang: Vector3 = Vector3(-sin(t_ang), cos(t_ang), 0.0)
		var t_xf: Transform3D = Transform3D(Basis(t_dir, t_tang, Vector3(0.0, 0.0, 1.0)), Vector3(cx, cy, 0.0))
		if tick % 5 == 0:
			shell.frame = saved_shell * t_xf
			var major: bool = (tick % 15 == 0)
			var m_len: float = 0.115 if major else 0.088
			var m_thick: float = 0.044 if major else 0.030
			shell.box(Vector3(0.605, 0.0, 0.383), Vector3(m_len, m_thick, 0.016), INK)
			if major:
				detail.frame = saved_detail * t_xf
				detail.box(Vector3(0.605, 0.0, 0.395), Vector3(0.040, 0.018, 0.008), BRASS_GOLD)
		else:
			detail.frame = saved_detail * t_xf
			detail.box(Vector3(0.632, 0.0, 0.381), Vector3(0.042, 0.013, 0.012), IRON_LIGHT)

	# Depth-separated 3D hands set to a dynamic classic schoolhouse 10:10 V-pose + red sweep hand.
	# Hour hand (10:10 -> 145 deg from +X) at z = 0.392..0.402.
	var hr_ang: float = deg_to_rad(145.0)
	var hr_xf: Transform3D = Transform3D(
		Basis(Vector3(cos(hr_ang), sin(hr_ang), 0.0), Vector3(-sin(hr_ang), cos(hr_ang), 0.0), Vector3(0.0, 0.0, 1.0)),
		Vector3(cx, cy, 0.0)
	)
	shell.frame = saved_shell * hr_xf
	shell.box(Vector3(0.17, 0.0, 0.397), Vector3(0.46, 0.048, 0.010), INK)
	shell.box(Vector3(0.34, 0.0, 0.397), Vector3(0.12, 0.074, 0.010), INK)

	# Minute hand (10 minutes -> 30 deg from +X) at z = 0.405..0.415 (>= 0.008m forward of hour hand).
	var mn_ang: float = deg_to_rad(30.0)
	var mn_xf: Transform3D = Transform3D(
		Basis(Vector3(cos(mn_ang), sin(mn_ang), 0.0), Vector3(-sin(mn_ang), cos(mn_ang), 0.0), Vector3(0.0, 0.0, 1.0)),
		Vector3(cx, cy, 0.0)
	)
	shell.frame = saved_shell * mn_xf
	shell.box(Vector3(0.23, 0.0, 0.410), Vector3(0.60, 0.036, 0.010), INK)

	# Sweep second hand (-52 deg from +X) at z = 0.418..0.425 + polished brass center boss at z = 0.426..0.438.
	var sc_ang: float = deg_to_rad(-52.0)
	var sc_xf: Transform3D = Transform3D(
		Basis(Vector3(cos(sc_ang), sin(sc_ang), 0.0), Vector3(-sin(sc_ang), cos(sc_ang), 0.0), Vector3(0.0, 0.0, 1.0)),
		Vector3(cx, cy, 0.0)
	)
	detail.frame = saved_detail * sc_xf
	detail.box(Vector3(0.21, 0.0, 0.4215), Vector3(0.62, 0.016, 0.007), SWEEP_RED)

	shell.frame = saved_shell
	detail.frame = saved_detail

	# Cardinal numerals inside the tick track at z = 0.388 and stepped brass center cap nut.
	detail.lettering("12", Vector3(cx, cy + 0.44, 0.388), 0.21, 0.145, INK)
	detail.lettering("3", Vector3(cx + 0.45, cy, 0.388), 0.13, 0.145, INK)
	detail.lettering("6", Vector3(cx, cy - 0.44, 0.388), 0.13, 0.145, INK)
	detail.lettering("9", Vector3(cx - 0.45, cy, 0.388), 0.13, 0.145, INK)
	_box_span(shell, cx - 0.055, cx + 0.055, cy - 0.055, cy + 0.055, 0.375, 0.428, BRASS_GOLD)
	_box_span(detail, cx - 0.032, cx + 0.032, cy - 0.032, cy + 0.032, 0.428, 0.439, BRASS_LIGHT)


# Bold crossing "SPRINGFIELD ELEMENTARY SCHOOL" entablature frieze and 3D peaked pediment
# rising above the 7.7m roofline with an original dimensional Open Book & Sunburst school crest.
func _build_entablature_and_pediment(
	shell: RefCounted,
	detail: RefCounted,
	lights: Node,
	y_2f_cornice: float,
	y_2f_roof: float
) -> void:
	var y_arch0: float = y_2f_cornice - 0.24
	var y_frieze0: float = y_arch0 + 0.20
	var y_frieze1: float = y_frieze0 + 0.76
	var frieze_cy: float = (y_frieze0 + y_frieze1) * 0.5

	# Carved sandstone scroll consoles supporting the crossing entablature where it clasps the wings.
	var corbel_xs: Array[float] = [-5.30, -4.64, 4.64, 5.30]
	for i: int in range(4):
		var cx: float = corbel_xs[i]
		_box_span(shell, cx - 0.15, cx + 0.15, y_arch0 - 0.38, y_arch0, 0.095, 0.275, SAND_MID)
		_box_span(detail, cx - 0.11, cx + 0.11, y_arch0 - 0.24, y_arch0, 0.275, 0.305, SAND_LIGHT)

	# Lower architrave moulding crossing boldly across x = -5.68..+5.68.
	_box_span(shell, -5.68, 5.68, y_arch0, y_frieze0, 0.000, 0.305, SAND_LIGHT)

	# Signboard frieze tablet (11.00m x 0.76m, recessed face at z = 0.250, 0.05m perimeter frame).
	# Depth stack: 0.250 cream tablet -> 0.259 carved relief shadow -> 0.268 night backlight -> 0.279 dark ink letters.
	var sign_w: float = 11.00
	var sign_h: float = 0.76
	_box_span(shell, -sign_w * 0.5, sign_w * 0.5, y_frieze0, y_frieze1, -0.350, 0.250, SAND_CREAM)
	_frame_bars(shell, 0.0, frieze_cy, sign_w, sign_h, 0.050, 0.250, 0.315, SAND_MAIN)
	_frame_bars(detail, 0.0, frieze_cy, sign_w + 0.06, sign_h + 0.04, 0.025, 0.315, 0.328, SAND_LIGHT)
	if lights != null:
		lights.signboard(shell.frame, "SPRINGFIELD ELEMENTARY SCHOOL", 0.0, frieze_cy, sign_w, sign_h, SAND_CREAM, INK, 0.250)
	detail.lettering("SPRINGFIELD ELEMENTARY SCHOOL", Vector3(0.022, frieze_cy - 0.018, 0.259), 10.10, 0.42, SAND_DEEP)
	shell.lettering("SPRINGFIELD ELEMENTARY SCHOOL", Vector3(0.0, frieze_cy, 0.279), 10.10, 0.42, INK)

	# Dentil frieze band and deep horizontal cornice shelf supporting the peaked pediment.
	var y_dent1: float = y_frieze1 + 0.10
	var y_shelf1: float = y_dent1 + 0.14
	_box_span(shell, -5.60, 5.60, y_frieze1, y_dent1, -0.350, 0.295, SAND_MID)
	for d_i: int in range(29):
		var dx: float = (float(d_i) - 14.0) * 0.375
		_box_span(detail, dx - 0.085, dx + 0.085, y_frieze1 + 0.015, y_dent1 - 0.010, 0.295, 0.355, SAND_LIGHT)
	_box_span(shell, -5.82, 5.82, y_dent1, y_shelf1, -0.420, 0.405, SAND_LIGHT)

	# Full-depth 3D rooftop penthouse base supporting the peaked pediment 2.60m back onto the roof.
	var ped_hw: float = 4.72
	var ped_z_back: float = -2.60
	var ped_z_front: float = 0.240
	_box_span(shell, -ped_hw, ped_hw, y_2f_roof, y_shelf1, ped_z_back, -0.350, SAND_MAIN)
	_box_span(shell, -ped_hw - 0.12, ped_hw + 0.12, y_dent1, y_shelf1, ped_z_back - 0.08, -0.350, SAND_LIGHT)

	# Closed 3D triangular pediment gable (front CCW, back CCW, left slope CCW, right slope CCW).
	var y_ped_base: float = y_shelf1
	var y_ped_peak: float = y_ped_base + 0.84
	shell.face(
		Vector3(-ped_hw, y_ped_base, ped_z_front),
		Vector3(ped_hw, y_ped_base, ped_z_front),
		Vector3(0.0, y_ped_peak, ped_z_front),
		SAND_MAIN
	)
	shell.face(
		Vector3(ped_hw, y_ped_base, ped_z_back),
		Vector3(-ped_hw, y_ped_base, ped_z_back),
		Vector3(0.0, y_ped_peak, ped_z_back),
		SAND_MID
	)
	shell.face(
		Vector3(-ped_hw, y_ped_base, ped_z_front),
		Vector3(0.0, y_ped_peak, ped_z_front),
		Vector3(0.0, y_ped_peak, ped_z_back),
		SAND_LIGHT,
		Vector3(-ped_hw, y_ped_base, ped_z_back)
	)
	shell.face(
		Vector3(0.0, y_ped_peak, ped_z_front),
		Vector3(ped_hw, y_ped_base, ped_z_front),
		Vector3(ped_hw, y_ped_base, ped_z_back),
		SAND_LIGHT,
		Vector3(0.0, y_ped_peak, ped_z_back)
	)

	# Recessed inner tympanum triangle at z = 0.252 (>= 0.012m proud of 0.240 front gable face).
	var tymp_hw: float = 3.88
	var tymp_y0: float = y_ped_base + 0.08
	var tymp_y1: float = y_ped_peak - 0.14
	shell.face(
		Vector3(-tymp_hw, tymp_y0, 0.252),
		Vector3(tymp_hw, tymp_y0, 0.252),
		Vector3(0.0, tymp_y1, 0.252),
		SAND_MID
	)

	# Sloped 3D sandstone raking cornices and weathered copper roof cap on both gable slopes.
	var saved_shell: Transform3D = shell.frame
	var saved_detail: Transform3D = detail.frame
	var rise: float = y_ped_peak - y_ped_base
	var slope_len: float = sqrt(ped_hw * ped_hw + rise * rise) + 0.22
	var slope_ang: float = atan2(rise, ped_hw)
	for sl_i: int in range(2):
		var s_dir: float = -1.0 if sl_i == 0 else 1.0
		var ang_z: float = slope_ang if sl_i == 0 else -slope_ang
		var mid_x: float = s_dir * ped_hw * 0.5
		var mid_y: float = y_ped_base + rise * 0.5
		var r_basis: Basis = Basis(
			Vector3(cos(ang_z), sin(ang_z), 0.0),
			Vector3(-sin(ang_z), cos(ang_z), 0.0),
			Vector3(0.0, 0.0, 1.0)
		)
		shell.frame = saved_shell * Transform3D(r_basis, Vector3(mid_x, mid_y, 0.0))
		shell.box(Vector3(0.0, 0.055, -1.12), Vector3(slope_len, 0.11, 3.08), SAND_LIGHT)
		shell.box(Vector3(0.0, 0.130, -1.12), Vector3(slope_len + 0.06, 0.045, 3.14), COPPER_MAIN)

	# Original dimensional school crest in the tympanum: 7 golden sunburst rays + 3D open book.
	var crest_y: float = y_ped_base + 0.14
	for ray_i: int in range(7):
		var r_deg: float = -54.0 + float(ray_i) * 18.0
		var r_rad: float = deg_to_rad(90.0 + r_deg)
		var ray_len: float = 0.52 if (ray_i % 2 == 0) else 0.40
		var ray_b: Basis = Basis(
			Vector3(cos(r_rad), sin(r_rad), 0.0),
			Vector3(-sin(r_rad), cos(r_rad), 0.0),
			Vector3(0.0, 0.0, 1.0)
		)
		detail.frame = saved_detail * Transform3D(ray_b, Vector3(0.0, crest_y, 0.0))
		detail.box(Vector3(ray_len * 0.5 + 0.12, 0.0, 0.266), Vector3(ray_len, 0.042, 0.016), BRASS_LIGHT)

	# 3D Open Book of Knowledge (covers angled +-14 deg around Y, thick ivory pages + ink text bars).
	var book_y: float = y_ped_base + 0.27
	for pg_i: int in range(2):
		var p_side: float = -1.0 if pg_i == 0 else 1.0
		var yaw: float = deg_to_rad(-14.0 if pg_i == 0 else 14.0)
		var y_basis: Basis = Basis(
			Vector3(cos(yaw), 0.0, -sin(yaw)),
			Vector3(0.0, 1.0, 0.0),
			Vector3(sin(yaw), 0.0, cos(yaw))
		)
		var leaf_xf: Transform3D = Transform3D(y_basis, Vector3(p_side * 0.21, book_y, 0.292))
		shell.frame = saved_shell * leaf_xf
		detail.frame = saved_detail * leaf_xf
		shell.box(Vector3(0.0, 0.0, 0.0), Vector3(0.42, 0.34, 0.024), TEAL_FRAME)
		shell.box(Vector3(-p_side * 0.015, 0.005, 0.022), Vector3(0.37, 0.30, 0.022), CLOCK_FACE)
		for ln_i: int in range(3):
			var ly: float = 0.065 - float(ln_i) * 0.065
			detail.box(Vector3(-p_side * 0.015, ly, 0.038), Vector3(0.25, 0.018, 0.010), INK)

	shell.frame = saved_shell
	detail.frame = saved_detail

	# Book spine, flanking teal/gold laurel chevron wings, peak finial and corner acroteria.
	_box_span(shell, -0.045, 0.045, book_y - 0.18, book_y + 0.17, 0.274, 0.328, BRASS_GOLD)
	for w_i: int in range(2):
		var ws: float = -1.0 if w_i == 0 else 1.0
		_box_span(shell, ws * 0.56 - 0.18, ws * 0.56 + 0.18, book_y - 0.08, book_y + 0.01, 0.264, 0.286, COPPER_MAIN)
		_box_span(detail, ws * 0.88 - 0.20, ws * 0.88 + 0.20, book_y - 0.13, book_y - 0.05, 0.264, 0.282, BRASS_GOLD)
		var ax: float = ws * (ped_hw + 0.04)
		_box_span(shell, ax - 0.18, ax + 0.18, y_shelf1, y_shelf1 + 0.22, -0.22, 0.38, SAND_LIGHT)
	_box_span(shell, -0.24, 0.24, y_ped_peak + 0.04, y_ped_peak + 0.24, -0.26, 0.39, SAND_LIGHT)
	_box_span(detail, -0.14, 0.14, y_ped_peak + 0.24, y_ped_peak + 0.36, -0.14, 0.32, COPPER_MAIN)


# Builds the added second story's left (-X), right (+X) and rear (-Z) exterior walls extending
# 15.0m back in -Z (from y_1f up to y_2f_parapet ~7.7m), matching the front terra-cotta brick,
# golden sandstone pavilion, inter-story belt course, cornice and teal classroom windows.
func _build_second_story_sides_and_rear(
	shell: RefCounted,
	detail: RefCounted,
	lights: Node,
	w: float,
	half_w: float,
	y_1f: float,
	y_belt_top: float,
	y_2f_cornice: float,
	y_2f_roof: float,
	y_2f_parapet: float
) -> void:
	var saved_shell: Transform3D = shell.frame
	var saved_detail: Transform3D = detail.frame

	var wy_lo: float = y_belt_top + 0.32
	var wy_hi: float = y_2f_cornice - 0.52
	var win_cy: float = (wy_lo + wy_hi) * 0.5
	var win_h: float = wy_hi - wy_lo

	# Right (+X) and Left (-X) second-story walls (15.0m wide along Z, stepped 0.010m proud of +-w/2
	# so y = 4.0..4.5m never z-fights with the existing lower side wall parapet).
	for s_idx: int in range(2):
		var is_right: bool = (s_idx == 1)
		var side_basis: Basis = (
			Basis(Vector3(0.0, 0.0, -1.0), Vector3(0.0, 1.0, 0.0), Vector3(1.0, 0.0, 0.0))
			if is_right else
			Basis(Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.0), Vector3(-1.0, 0.0, 0.0))
		)
		var side_origin: Vector3 = Vector3(
			(half_w + 0.010) if is_right else -(half_w + 0.010),
			0.0,
			-STORY2_DEPTH * 0.5
		)
		var side_xf: Transform3D = Transform3D(side_basis, side_origin)
		shell.frame = saved_shell * side_xf
		detail.frame = saved_detail * side_xf

		var sh_w: float = STORY2_DEPTH * 0.5
		# Backing wall (local z = -0.14..0.045), inter-story stone belt course, cornice and parapet.
		_box_span(shell, -sh_w, sh_w, y_1f, y_2f_roof, -0.140, 0.045, BRICK_DARK)
		_box_span(shell, -sh_w - 0.04, sh_w + 0.04, y_1f, y_1f + 0.42, -0.020, 0.130, SAND_MID)
		_box_span(shell, -sh_w - 0.06, sh_w + 0.06, y_1f + 0.42, y_belt_top, -0.020, 0.168, SAND_LIGHT)
		_box_span(shell, -sh_w, sh_w, y_2f_cornice, y_2f_cornice + 0.14, -0.040, 0.142, SAND_MID)
		_box_span(shell, -sh_w - 0.04, sh_w + 0.04, y_2f_cornice + 0.14, y_2f_roof, -0.040, 0.210, SAND_LIGHT)
		_box_span(shell, -sh_w, sh_w, y_2f_roof, y_2f_parapet - 0.08, -0.140, 0.120, BRICK_SHADE)
		_box_span(shell, -sh_w - 0.05, sh_w + 0.05, y_2f_parapet - 0.08, y_2f_parapet, -0.180, 0.160, SAND_LIGHT)

		# Two paired classroom window banks (4 windows per side wall) separated by a central brick pier.
		var sw_w: float = 1.22
		var u0: float = -4.75
		var u1: float = -2.85
		var u2: float = 2.85
		var u3: float = 4.75
		_pier_band_wall_2(shell, -sh_w, 0.0, y_belt_top, y_2f_cornice, wy_lo, wy_hi, u0, u1, sw_w, 0.045, 0.095, BRICK_MAIN)
		_pier_band_wall_2(shell, 0.0, sh_w, y_belt_top, y_2f_cornice, wy_lo, wy_hi, u2, u3, sw_w, 0.045, 0.095, BRICK_MAIN)

		# Central brick & sandstone pilaster at z = -7.5m + continuous stone sills under each pair.
		_box_span(shell, -0.34, 0.34, y_belt_top, y_2f_cornice, 0.095, 0.132, BRICK_WARM)
		_box_span(detail, -0.38, 0.38, y_2f_cornice - 0.18, y_2f_cornice, 0.132, 0.155, SAND_MAIN)
		_box_span(shell, u0 - sw_w * 0.5 - 0.12, u1 + sw_w * 0.5 + 0.12, wy_lo - 0.11, wy_lo, 0.045, 0.180, SAND_LIGHT)
		_box_span(shell, u2 - sw_w * 0.5 - 0.12, u3 + sw_w * 0.5 + 0.12, wy_lo - 0.11, wy_lo, 0.045, 0.180, SAND_LIGHT)

		var side_us: Array[float] = [u0, u1, u2, u3]
		var side_shades: Array[float] = [0.32, 0.44, 0.26, 0.38] if is_right else [0.38, 0.24, 0.42, 0.30]
		for wi: int in range(4):
			_add_classroom_window(shell, detail, lights, side_us[wi], win_cy, sw_w, win_h, 0.095, side_shades[wi], false)

		var s_dentils: int = maxi(int(STORY2_DEPTH / 0.38), 1)
		for sd_i: int in range(s_dentils):
			var sdx: float = -sh_w + 0.26 + (float(sd_i) + 0.5) * ((STORY2_DEPTH - 0.52) / float(s_dentils))
			_box_span(detail, sdx - 0.075, sdx + 0.075, y_2f_cornice + 0.03, y_2f_cornice + 0.13, 0.142, 0.178, SAND_LIGHT)

	# Rear (-Z) second-story wall at z = -15.010m across full width w: tripartite brick wings +
	# matching central golden-yellow sandstone stairwell/library pavilion.
	var rear_basis: Basis = Basis(Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, -1.0))
	var rear_xf: Transform3D = Transform3D(rear_basis, Vector3(0.0, 0.0, -(STORY2_DEPTH + 0.010)))
	shell.frame = saved_shell * rear_xf
	detail.frame = saved_detail * rear_xf

	var rear_pav_hw: float = 3.80
	# Continuous rear backing wall (local z = -0.14..0.045), belt course, cornice and parapet.
	_box_span(shell, -half_w, half_w, y_1f, y_2f_roof, -0.140, 0.045, BRICK_DARK)
	_box_span(shell, -half_w - 0.05, half_w + 0.05, y_1f, y_1f + 0.42, -0.020, 0.132, SAND_MID)
	_box_span(shell, -half_w - 0.07, half_w + 0.07, y_1f + 0.42, y_belt_top, -0.020, 0.170, SAND_LIGHT)
	_box_span(shell, -half_w, half_w, y_2f_cornice, y_2f_cornice + 0.14, -0.040, 0.142, SAND_MID)
	_box_span(shell, -half_w - 0.05, half_w + 0.05, y_2f_cornice + 0.14, y_2f_roof, -0.040, 0.210, SAND_LIGHT)
	_box_span(shell, -half_w, half_w, y_2f_roof, y_2f_parapet - 0.08, -0.140, 0.120, BRICK_SHADE)
	_box_span(shell, -half_w - 0.06, half_w + 0.06, y_2f_parapet - 0.08, y_2f_parapet, -0.180, 0.160, SAND_LIGHT)

	# Rear brick wings (3 windows each) and rear central golden sandstone pavilion (3 windows + crest cap).
	for rw_i: int in range(2):
		var rs: float = -1.0 if rw_i == 0 else 1.0
		var rx0: float = -half_w if rs < 0.0 else rear_pav_hw
		var rx1: float = -rear_pav_hw if rs < 0.0 else half_w
		var r_avail: float = (half_w - 0.75) - (rear_pav_hw + 0.40)
		var r_mid: float = rs * ((half_w - 0.75 + rear_pav_hw + 0.40) * 0.5)
		var rw_w: float = clampf(r_avail * 0.22, 0.92, 1.18)
		var rw_step: float = clampf(r_avail * 0.33, rw_w + 0.34, 1.82)
		var rc0: float = r_mid - rw_step
		var rc1: float = r_mid
		var rc2: float = r_mid + rw_step
		_pier_band_wall_3(shell, rx0, rx1, y_belt_top, y_2f_cornice, wy_lo, wy_hi, rc0, rc1, rc2, rw_w, 0.045, 0.095, BRICK_MAIN)
		_box_span(shell, rc0 - rw_w * 0.5 - 0.12, rc2 + rw_w * 0.5 + 0.12, wy_lo - 0.11, wy_lo, 0.045, 0.180, SAND_LIGHT)
		var rcs: Array[float] = [rc0, rc1, rc2]
		var r_shades: Array[float] = [0.35, 0.25, 0.42] if rs < 0.0 else [0.28, 0.45, 0.32]
		for k: int in range(3):
			_add_classroom_window(shell, detail, lights, rcs[k], win_cy, rw_w, win_h, 0.095, r_shades[k], false)

	# Rear central sandstone pavilion bay (-3.80..+3.80) with slightly raised stepped parapet cap.
	_pier_band_wall_3(shell, -rear_pav_hw, rear_pav_hw, y_belt_top, y_2f_cornice, wy_lo, wy_hi, -2.28, 0.0, 2.28, 1.06, 0.045, 0.150, SAND_MAIN)
	_box_span(shell, -rear_pav_hw - 0.10, rear_pav_hw + 0.10, y_1f + 0.42, y_belt_top, 0.170, 0.215, SAND_LIGHT)
	_box_span(shell, -rear_pav_hw - 0.08, rear_pav_hw + 0.08, y_2f_cornice, y_2f_cornice + 0.14, 0.142, 0.186, SAND_MID)
	_box_span(shell, -rear_pav_hw - 0.12, rear_pav_hw + 0.12, y_2f_cornice + 0.14, y_2f_roof + 0.04, 0.140, 0.255, SAND_LIGHT)
	_box_span(shell, -2.90, 2.90, y_2f_parapet, y_2f_parapet + 0.26, -0.180, 0.195, SAND_MAIN)
	_box_span(shell, -3.02, 3.02, y_2f_parapet + 0.26, y_2f_parapet + 0.35, -0.200, 0.225, SAND_LIGHT)
	var rp_xs: Array[float] = [-2.28, 0.0, 2.28]
	var rp_sh: Array[float] = [0.30, 0.18, 0.34]
	for p_i: int in range(3):
		_add_classroom_window(shell, detail, lights, rp_xs[p_i], win_cy, 1.06, win_h, 0.150, rp_sh[p_i], true)

	var r_dentils: int = maxi(int(w / 0.40), 1)
	for rd_i: int in range(r_dentils):
		var rdx: float = -half_w + 0.30 + (float(rd_i) + 0.5) * ((w - 0.60) / float(r_dentils))
		var rdz: float = 0.186 if absf(rdx) <= rear_pav_hw + 0.08 else 0.142
		_box_span(detail, rdx - 0.075, rdx + 0.075, y_2f_cornice + 0.03, y_2f_cornice + 0.13, rdz, rdz + 0.036, SAND_LIGHT)

	shell.frame = saved_shell
	detail.frame = saved_detail


# Watertight second-story roof deck spanning x = -w/2..+w/2 and z = 0..-15m at y ~ 7.54m
# (completely enclosing any lower flat-roof vents up to 5.1m) plus an authentic civic
# brick-and-copper ventilator cupola monitor and drainage scuppers.
func _build_second_story_roof(
	shell: RefCounted,
	detail: RefCounted,
	w: float,
	half_w: float,
	y_2f_roof: float,
	y_2f_parapet: float
) -> void:
	# Main structural roof slab (y = y_2f_roof - 0.18 .. y_2f_roof) and raised gravel membrane pad.
	_box_span(shell, -half_w - 0.01, half_w + 0.01, y_2f_roof - 0.18, y_2f_roof, -STORY2_DEPTH - 0.01, 0.00, ROOF_DECK)
	_box_span(detail, -half_w + 0.45, half_w - 0.45, y_2f_roof, y_2f_roof + 0.022, -STORY2_DEPTH + 0.45, -0.45, ROOF_GRAVEL)

	# Inner parapet lining around all 4 edges of the roof deck so the parapet is double-sided from above.
	_box_span(shell, -half_w - 0.01, -half_w + 0.24, y_2f_roof, y_2f_parapet - 0.08, -STORY2_DEPTH, 0.00, BRICK_SHADE)
	_box_span(shell, half_w - 0.24, half_w + 0.01, y_2f_roof, y_2f_parapet - 0.08, -STORY2_DEPTH, 0.00, BRICK_SHADE)
	_box_span(shell, -half_w, half_w, y_2f_roof, y_2f_parapet - 0.08, -STORY2_DEPTH - 0.01, -STORY2_DEPTH + 0.24, BRICK_SHADE)
	_box_span(shell, -half_w, half_w, y_2f_roof, y_2f_parapet - 0.08, -0.24, 0.01, BRICK_SHADE)

	# Low-profile schoolhouse rooftop ventilator cupola & skylight monitor centered at z = -8.4m.
	var cup_z0: float = -9.65
	var cup_z1: float = -7.15
	var cup_y0: float = y_2f_roof + 0.022
	var cup_y1: float = cup_y0 + 0.56
	_box_span(shell, -1.65, 1.65, cup_y0, cup_y0 + 0.14, cup_z0, cup_z1, SAND_MID)
	_box_span(shell, -1.55, 1.55, cup_y0 + 0.14, cup_y1, cup_z0 + 0.08, cup_z1 - 0.08, BRICK_MAIN)
	_box_span(detail, -1.25, 1.25, cup_y0 + 0.22, cup_y1 - 0.08, cup_z1 - 0.08, cup_z1 - 0.04, TEAL_DARK)
	_box_span(detail, -1.25, 1.25, cup_y0 + 0.22, cup_y1 - 0.08, cup_z0 + 0.04, cup_z0 + 0.08, TEAL_DARK)
	_box_span(shell, -1.78, 1.78, cup_y1, cup_y1 + 0.10, cup_z0 - 0.08, cup_z1 + 0.08, SAND_LIGHT)
	_box_span(shell, -1.72, 1.72, cup_y1 + 0.10, cup_y1 + 0.22, cup_z0 - 0.02, cup_z1 + 0.02, COPPER_MAIN)
	_box_span(detail, -1.10, 1.10, cup_y1 + 0.22, cup_y1 + 0.30, cup_z0 + 0.35, cup_z1 - 0.35, COPPER_DARK)

	# Symmetrical stone-curbed roof access hatch and scupper boxes so the roof reads cleanly from hills.
	var hatch_x: float = minf(half_w * 0.52, 5.40)
	for side_i: int in range(2):
		var hs: float = -1.0 if side_i == 0 else 1.0
		var hx: float = hs * hatch_x
		_box_span(detail, hx - 0.70, hx + 0.70, cup_y0, cup_y0 + 0.24, -8.90, -7.70, SAND_MID)
		_box_span(detail, hx - 0.76, hx + 0.76, cup_y0 + 0.24, cup_y0 + 0.31, -8.96, -7.64, COPPER_DARK)
	if w > 12.0:
		_box_span(detail, -half_w - 0.18, -half_w + 0.05, y_2f_roof - 0.14, y_2f_roof + 0.04, -14.35, -14.05, COPPER_DARK)
		_box_span(detail, half_w - 0.05, half_w + 0.18, y_2f_roof - 0.14, y_2f_roof + 0.04, -14.35, -14.05, COPPER_DARK)


# Alternating long-and-short rusticated golden-sandstone corner quoins clasping all four corners
# of the building (full 2-story height on front corners, 2nd-story height on rear corners).
# Front corner quoins stop 0.28m inside +-w/2, keeping 0.17m horizontal clearance to the x=-w/2+0.45 downpipe.
func _build_corner_quoins(
	shell: RefCounted,
	detail: RefCounted,
	half_w: float,
	y_1f: float,
	y_belt_top: float,
	y_2f_cornice: float
) -> void:
	for sx_i: int in range(2):
		var sx: float = -1.0 if sx_i == 0 else 1.0
		# Front corners: 1st floor (y = 0.62..y_1f) and 2nd floor (y = y_belt_top..y_2f_cornice).
		_quoin_stack(shell, detail, sx, true, half_w, 0.62, y_1f)
		_quoin_stack(shell, detail, sx, true, half_w, y_belt_top, y_2f_cornice)
		# Rear corners: 2nd floor (y = y_belt_top..y_2f_cornice).
		_quoin_stack(shell, detail, sx, false, half_w, y_belt_top, y_2f_cornice)


func _quoin_stack(
	shell: RefCounted,
	detail: RefCounted,
	sx: float,
	is_front: bool,
	half_w: float,
	y0: float,
	y1: float
) -> void:
	var span_y: float = y1 - y0
	var count: int = maxi(roundi(span_y / 0.44), 3)
	var step_y: float = span_y / float(count)
	var corner_z: float = 0.0 if is_front else -STORY2_DEPTH
	var z_dir: float = 1.0 if is_front else -1.0

	# Continuous dark-sandstone mortar backing strip behind the rusticated quoin blocks.
	var mx0: float = (-half_w - 0.118) if sx < 0.0 else (half_w - 0.24)
	var mx1: float = (-half_w + 0.24) if sx < 0.0 else (half_w + 0.118)
	var mz_a: float = corner_z - z_dir * 0.24
	var mz_b: float = corner_z + z_dir * 0.118
	_box_span(shell, mx0, mx1, y0, y1, minf(mz_a, mz_b), maxf(mz_a, mz_b), SAND_DEEP)

	for i: int in range(count):
		var by0: float = y0 + float(i) * step_y + 0.016
		var by1: float = y0 + float(i + 1) * step_y - 0.016
		if by1 <= by0:
			continue
		var even: bool = (i % 2 == 0)
		var reach_x: float = 0.275 if even else 0.195
		var reach_z: float = 0.195 if even else 0.275
		var qx0: float = (-half_w - 0.134) if sx < 0.0 else (half_w - reach_x)
		var qx1: float = (-half_w + reach_x) if sx < 0.0 else (half_w + 0.134)
		var qz_a: float = corner_z - z_dir * reach_z
		var qz_b: float = corner_z + z_dir * 0.134
		var col: Color = SAND_LIGHT if even else SAND_MAIN
		_box_span(detail, qx0, qx1, by0, by1, minf(qz_a, qz_b), maxf(qz_a, qz_b), col)


# Builds one recessed double-hung teal classroom window in the current shell/detail frame:
# glass face at exact local z = 0.055 for lights.glass night glow (z = 0.057), buff roller shade at
# z = 0.065..0.073 (>= 0.008m clear of night glow), teal sash muntins at z = 0.081..0.095, outer
# teal frame, brass sash lock, sandstone sill (when standalone) and keystone lintel header.
func _add_classroom_window(
	shell: RefCounted,
	detail: RefCounted,
	lights: Node,
	wx: float,
	wy: float,
	ww: float,
	wh: float,
	wall_z: float,
	shade_ratio: float,
	own_sill: bool
) -> void:
	# Daytime teal cartoon glass at exact z = 0.055 + automatic night glow at z = 0.057.
	shell.panel(wx, wy, 0.055, ww, wh, GLASS_DAY)
	if lights != null:
		lights.glass(shell.frame, wx, wy, ww, wh)

	# Pulled-down classroom roller shade at z = 0.065..0.073 (>= 0.008m proud of z = 0.057 glow).
	if shade_ratio > 0.03:
		var sh_h: float = clampf(wh * shade_ratio, 0.12, wh * 0.75)
		var sh_top: float = wy + wh * 0.5 - 0.03
		var sh_bot: float = sh_top - sh_h
		_box_span(shell, wx - ww * 0.47, wx + ww * 0.47, sh_bot, sh_top, 0.065, 0.073, SHADE_TAN)
		_box_span(detail, wx - ww * 0.475, wx + ww * 0.475, sh_bot - 0.028, sh_bot, 0.073, 0.081, SHADE_HEM)
		# Cord and wooden shade pull ring hanging from the bottom slat.
		_box_span(detail, wx - 0.007, wx + 0.007, sh_bot - 0.14, sh_bot - 0.028, 0.073, 0.080, SHADE_HEM)
		_frame_bars(detail, wx, sh_bot - 0.162, 0.044, 0.044, 0.009, 0.073, 0.082, BRASS_GOLD)

	# Double-hung teal sash rails, muntin grid (z = 0.081..0.095) and center brass sash latch.
	var half_ww: float = ww * 0.5
	var half_wh: float = wh * 0.5
	_box_span(shell, wx - half_ww, wx + half_ww, wy - 0.024, wy + 0.024, 0.081, 0.098, TEAL_FRAME)
	_box_span(detail, wx - 0.035, wx + 0.035, wy + 0.024, wy + 0.040, 0.090, 0.104, BRASS_GOLD)
	_box_span(detail, wx - 0.016, wx + 0.016, wy - half_wh, wy + half_wh, 0.081, 0.093, TEAL_LIGHT)
	_box_span(detail, wx - half_ww, wx + half_ww, wy + half_wh * 0.48 - 0.014, wy + half_wh * 0.48 + 0.014, 0.081, 0.093, TEAL_LIGHT)
	_box_span(detail, wx - half_ww, wx + half_ww, wy - half_wh * 0.48 - 0.014, wy - half_wh * 0.48 + 0.014, 0.081, 0.093, TEAL_LIGHT)

	# Deep 3D outer teal window frame lining the masonry pocket cleanly between sill and lintel.
	var casing_z: float = maxf(wall_z + 0.018, 0.114)
	_frame_bars(shell, wx, wy, ww + 0.08, wh, 0.052, 0.055, casing_z, TEAL_FRAME)
	_frame_bars(detail, wx, wy, ww + 0.10, wh + 0.02, 0.020, casing_z, casing_z + 0.010, TEAL_LIGHT)

	# Individual projecting golden-sandstone sill (for pavilion single windows) + twin corbels.
	if own_sill:
		var sill_z: float = minf(wall_z + 0.062, 0.232)
		_box_span(shell, wx - half_ww - 0.12, wx + half_ww + 0.12, wy - half_wh - 0.11, wy - half_wh, 0.045, sill_z, SAND_LIGHT)
		for cb_i: int in range(2):
			var cbx: float = wx + (-1.0 if cb_i == 0 else 1.0) * (half_ww - 0.10)
			_box_span(detail, cbx - 0.06, cbx + 0.06, wy - half_wh - 0.20, wy - half_wh - 0.11, wall_z, sill_z - 0.018, SAND_MID)

	# Golden-sandstone flat-arch lintel header and projecting trapezoidal/stepped keystone above.
	var lintel_z: float = minf(wall_z + 0.052, 0.224)
	var key_z: float = minf(lintel_z + 0.024, 0.246)
	var ly0: float = wy + half_wh + 0.01
	var ly1: float = ly0 + 0.22
	_box_span(shell, wx - half_ww - 0.10, wx + half_ww + 0.10, ly0, ly1, 0.045, lintel_z, SAND_MAIN)
	_box_span(detail, wx - half_ww - 0.12, wx + half_ww + 0.12, ly1, ly1 + 0.055, wall_z, lintel_z + 0.014, SAND_LIGHT)
	_box_span(shell, wx - 0.11, wx + 0.11, ly0 - 0.02, ly1 + 0.07, 0.045, key_z, SAND_LIGHT)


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


# Horizontal stone band notched to a shallower z_notch around notch_x +- notch_half_w (downpipe clearance).
func _notched_band(
	batch: RefCounted,
	x0: float,
	x1: float,
	y0: float,
	y1: float,
	z0: float,
	z_full: float,
	z_notch: float,
	notch_x: float,
	notch_hw: float,
	tint: Color
) -> void:
	var nx0: float = clampf(notch_x - notch_hw, x0, x1)
	var nx1: float = clampf(notch_x + notch_hw, x0, x1)
	_box_span(batch, x0, nx0, y0, y1, z0, z_full, tint)
	_box_span(batch, nx0, nx1, y0, y1, z0, z_notch, tint)
	_box_span(batch, nx1, x1, y0, y1, z0, z_full, tint)


# Wall panel with 1 recessed rectangular window cutout.
func _pier_band_wall_1(
	batch: RefCounted,
	x0: float,
	x1: float,
	y0: float,
	y1: float,
	wy0: float,
	wy1: float,
	c0: float,
	ww: float,
	z0: float,
	z1: float,
	tint: Color
) -> void:
	var hw: float = ww * 0.5
	_box_span(batch, x0, x1, y0, wy0, z0, z1, tint)
	_box_span(batch, x0, x1, wy1, y1, z0, z1, tint)
	_box_span(batch, x0, c0 - hw, wy0, wy1, z0, z1, tint)
	_box_span(batch, c0 + hw, x1, wy0, wy1, z0, z1, tint)


# Wall panel with 2 recessed rectangular window cutouts (sorted c0 < c1).
func _pier_band_wall_2(
	batch: RefCounted,
	x0: float,
	x1: float,
	y0: float,
	y1: float,
	wy0: float,
	wy1: float,
	c0: float,
	c1: float,
	ww: float,
	z0: float,
	z1: float,
	tint: Color
) -> void:
	var lo: float = minf(c0, c1)
	var hi: float = maxf(c0, c1)
	var hw: float = ww * 0.5
	_box_span(batch, x0, x1, y0, wy0, z0, z1, tint)
	_box_span(batch, x0, x1, wy1, y1, z0, z1, tint)
	_box_span(batch, x0, lo - hw, wy0, wy1, z0, z1, tint)
	_box_span(batch, lo + hw, hi - hw, wy0, wy1, z0, z1, tint)
	_box_span(batch, hi + hw, x1, wy0, wy1, z0, z1, tint)


# Wall panel with 3 recessed rectangular window cutouts (sorted c_a < c_b < c_c).
func _pier_band_wall_3(
	batch: RefCounted,
	x0: float,
	x1: float,
	y0: float,
	y1: float,
	wy0: float,
	wy1: float,
	c0: float,
	c1: float,
	c2: float,
	ww: float,
	z0: float,
	z1: float,
	tint: Color
) -> void:
	var ca: float = minf(c0, minf(c1, c2))
	var cc: float = maxf(c0, maxf(c1, c2))
	var cb: float = (c0 + c1 + c2) - ca - cc
	var hw: float = ww * 0.5
	_box_span(batch, x0, x1, y0, wy0, z0, z1, tint)
	_box_span(batch, x0, x1, wy1, y1, z0, z1, tint)
	_box_span(batch, x0, ca - hw, wy0, wy1, z0, z1, tint)
	_box_span(batch, ca + hw, cb - hw, wy0, wy1, z0, z1, tint)
	_box_span(batch, cb + hw, cc - hw, wy0, wy1, z0, z1, tint)
	_box_span(batch, cc + hw, x1, wy0, wy1, z0, z1, tint)
