# Kwik-E-Mart street-facing canopy storefront facade.
# Replaces the default front wall with a mustard-yellow masonry shell, unobstructed central doorway,
# deep cyan black-framed plate-glass display bays with matching glazed transom, stepped reddish-brown
# shingled mansard canopy rising to 4.35 m, backlit cream/cobalt/green KWIK-E-MART lightbox with
# oversized central E, left drain line integration, right periodical rack, and double blue payphones.
extends RefCounted

# Mustard butter-yellow masonry & concrete base palette
const C_WALL: Color = Color("#ECC24B")
const C_WALL_HI: Color = Color("#F5D164")
const C_WALL_SHADE: Color = Color("#D3A332")
const C_WALL_INNER: Color = Color("#DFB958")
const C_PLINTH: Color = Color("#A8A9B8")
const C_PLINTH_TOP: Color = Color("#C2C3D1")
const C_INK: Color = Color("#1C1311")

# Black-anodized storefront mullions & cyan plate glass
const C_FRAME: Color = Color("#1E2024")
const C_FRAME_HI: Color = Color("#31353D")
const C_FRAME_DEEP: Color = Color("#141518")
const C_GLASS: Color = Color("#5CC6E3")
const C_GLASS_TRANSOM: Color = Color("#63CCE8")
const C_GLASS_DEEP: Color = Color("#45ABC8")
const C_GLASS_CEIL: Color = Color("#8EE2F5")
const C_GLINT_BRIGHT: Color = Color("#F6FCFF")
const C_GLINT_SOFT: Color = Color("#BCEFFF")

# Stepped reddish-brown shingled mansard canopy
const C_MANSARD_A: Color = Color("#9E432B")
const C_MANSARD_B: Color = Color("#AC4D33")
const C_MANSARD_C: Color = Color("#8D3924")
const C_MANSARD_SIDE: Color = Color("#823320")
const C_MANSARD_BUTT: Color = Color("#552016")
const C_FASCIA: Color = Color("#6E2B1D")
const C_FASCIA_CAP: Color = Color("#B5563B")
const C_SOFFIT: Color = Color("#F2E5C6")
const C_SOFFIT_TRIM: Color = Color("#D9C59A")

# Lightbox sign: cream acrylic, cobalt cabinet sides, green strip & bold dark-red letters
const C_SIGN_CREAM: Color = Color("#FFF4D4")
const C_SIGN_COBALT: Color = Color("#1D4EA8")
const C_SIGN_COBALT_HI: Color = Color("#2D66CA")
const C_SIGN_COBALT_DARK: Color = Color("#133577")
const C_SIGN_GREEN: Color = Color("#1E8E45")
const C_SIGN_GREEN_HI: Color = Color("#29A855")
const C_SIGN_RED: Color = Color("#9B1B1B")
const C_SIGN_RED_SIDE: Color = Color("#6D1111")

# Double blue public payphones, drain line & right display rack
const C_PHONE_BLUE: Color = Color("#2368CA")
const C_PHONE_BLUE_HI: Color = Color("#3A82E6")
const C_PHONE_BLUE_DARK: Color = Color("#164892")
const C_CHROME: Color = Color("#CED5DC")
const C_STEEL_DARK: Color = Color("#2B2E34")
const C_DRAIN: Color = Color("#7C6D61")
const C_DRAIN_DARK: Color = Color("#4E433B")
const C_RACK_FRAME: Color = Color("#2E2A2D")
const C_RACK_RED: Color = Color("#D83E2A")

# Merchandise & crooked window posters/coupons palette
const C_PAPER_CREAM: Color = Color("#FFF7DF")
const C_PAPER_WHITE: Color = Color("#F9F9F6")
const C_PAPER_MINT: Color = Color("#D8F5DC")
const C_PAPER_YELLOW: Color = Color("#FFE252")
const C_PAPER_PINK: Color = Color("#F49AC1")
const C_TAPE: Color = Color("#EBD9A8")
const C_SNACK_RED: Color = Color("#E2412D")
const C_SNACK_ORANGE: Color = Color("#F08624")
const C_SNACK_YELLOW: Color = Color("#F5C838")
const C_SNACK_GREEN: Color = Color("#3EA64E")
const C_SNACK_PURPLE: Color = Color("#8250B8")
const C_SNACK_PINK: Color = Color("#E98FB0")
const C_SHELF: Color = Color("#D8D3C8")
const C_SHELF_DARK: Color = Color("#585550")


func build(shell: RefCounted, detail: RefCounted, lights: Node, w: float, h: float) -> void:
	var half_w: float = w * 0.5
	var door_half: float = 1.0
	var door_h: float = 2.30
	var glass_outer: float = clampf(half_w - 2.705, 3.20, half_w - 1.85)
	var canopy_top: float = maxf(4.35, h + 0.85)

	_build_masonry_shell(shell, detail, half_w, h, glass_outer)
	_build_storefront_glazing(shell, detail, lights, door_half, door_h, glass_outer)
	_build_window_interiors(detail, door_half, glass_outer)
	_build_mansard_canopy(shell, detail, half_w, h, canopy_top)
	_build_lightbox_sign(shell, detail, lights, canopy_top)
	_build_left_drain_line(shell, detail, half_w)
	_build_right_rack(shell, detail, glass_outer, half_w)
	_build_double_payphones(shell, detail, glass_outer, half_w)


# Builds the base mustard-yellow walls around the unobstructed x=-1..1, y=0..2.30 doorway and glass bays.
# Outer wall face sits at z=0.0..0.020 across -w/2..+w/2; backing thickness z=-0.12..0.0 is inset 0.015 m
# in X so it never shares a coplanar side plane with existing scene side walls at x=+-w/2.
func _build_masonry_shell(
	shell: RefCounted,
	detail: RefCounted,
	half_w: float,
	h: float,
	glass_outer: float
) -> void:
	var wing_w: float = half_w - glass_outer
	var left_cx: float = -half_w + wing_w * 0.5
	var right_cx: float = half_w - wing_w * 0.5
	var transom_top: float = 2.66
	var upper_h: float = maxf(0.20, h - transom_top)
	var upper_cy: float = transom_top + upper_h * 0.5

	# Left & right mustard masonry wings (y = 0.14 .. transom_top)
	var wing_body_h: float = transom_top - 0.14
	var wing_body_cy: float = 0.14 + wing_body_h * 0.5
	# Front skin (z = 0.000 .. 0.020) full width to meet side-wall front edge cleanly
	shell.box(Vector3(left_cx, wing_body_cy, 0.010), Vector3(wing_w, wing_body_h, 0.020), C_WALL)
	shell.box(Vector3(right_cx, wing_body_cy, 0.010), Vector3(wing_w, wing_body_h, 0.020), C_WALL)
	# Backing wall thickness (z = -0.120 .. 0.000) inset 0.016 m from outer side walls
	var back_wing_w: float = wing_w - 0.016
	shell.box(Vector3(-half_w + 0.016 + back_wing_w * 0.5, wing_body_cy, -0.060), Vector3(back_wing_w, wing_body_h, 0.120), C_WALL_INNER)
	shell.box(Vector3(half_w - 0.016 - back_wing_w * 0.5, wing_body_cy, -0.060), Vector3(back_wing_w, wing_body_h, 0.120), C_WALL_INNER)

	# Continuous upper facade header wall behind mansard canopy (y = 2.66 .. h)
	shell.box(Vector3(0.0, upper_cy, 0.010), Vector3(half_w * 2.0, upper_h, 0.020), C_WALL_SHADE)
	shell.box(Vector3(0.0, upper_cy, -0.060), Vector3(half_w * 2.0 - 0.032, upper_h, 0.120), C_WALL_INNER)

	# Concrete foundation splash plinth on left and right solid wings (y = 0.00 .. 0.14, z <= 0.036)
	shell.box(Vector3(left_cx, 0.065, 0.018), Vector3(wing_w, 0.130, 0.036), C_PLINTH)
	shell.box(Vector3(right_cx, 0.065, 0.018), Vector3(wing_w, 0.130, 0.036), C_PLINTH)
	shell.box(Vector3(-half_w + 0.016 + back_wing_w * 0.5, 0.070, -0.060), Vector3(back_wing_w, 0.140, 0.120), C_PLINTH)
	shell.box(Vector3(half_w - 0.016 - back_wing_w * 0.5, 0.070, -0.060), Vector3(back_wing_w, 0.140, 0.120), C_PLINTH)
	# Plinth cap bevel ledge (y = 0.130 .. 0.148, z = 0.020 .. 0.042)
	shell.box(Vector3(left_cx, 0.139, 0.031), Vector3(wing_w, 0.018, 0.022), C_PLINTH_TOP)
	shell.box(Vector3(right_cx, 0.139, 0.031), Vector3(wing_w, 0.018, 0.022), C_PLINTH_TOP)

	# Outer corner mustard pilasters & subtle horizontal architectural belt band
	var pil_w: float = 0.22
	var pil_h: float = transom_top - 0.148
	var pil_cy: float = 0.148 + pil_h * 0.5
	shell.box(Vector3(-half_w + pil_w * 0.5, pil_cy, 0.027), Vector3(pil_w, pil_h, 0.014), C_WALL_HI)
	shell.box(Vector3(half_w - pil_w * 0.5, pil_cy, 0.027), Vector3(pil_w, pil_h, 0.014), C_WALL_HI)
	# Inner masonry jamb pilasters framing the glass storefront assembly
	shell.box(Vector3(-glass_outer - 0.07, pil_cy, 0.026), Vector3(0.14, pil_h, 0.012), C_WALL_SHADE)
	shell.box(Vector3(glass_outer + 0.07, pil_cy, 0.026), Vector3(0.14, pil_h, 0.012), C_WALL_SHADE)

	# Subtle warm stucco mid-height reveal band & concrete plinth joint ticks (detail)
	var mid_band_w: float = maxf(0.40, wing_w - pil_w - 0.16)
	detail.box(Vector3(-glass_outer - 0.14 - mid_band_w * 0.5, 0.92, 0.025), Vector3(mid_band_w, 0.028, 0.010), C_WALL_SHADE)
	detail.box(Vector3(glass_outer + 0.14 + mid_band_w * 0.5, 0.92, 0.025), Vector3(mid_band_w, 0.028, 0.010), C_WALL_SHADE)
	detail.box(Vector3(-half_w + wing_w * 0.48, 0.065, 0.041), Vector3(0.014, 0.120, 0.010), C_INK)
	detail.box(Vector3(half_w - wing_w * 0.48, 0.065, 0.041), Vector3(0.014, 0.120, 0.010), C_INK)


# Builds the floor-to-ceiling black-framed cyan plate glass wings on both sides of the open doors,
# the unobstructed doorway jambs/header, and the slim matching 8-light glazed transom.
func _build_storefront_glazing(
	shell: RefCounted,
	detail: RefCounted,
	lights: Node,
	door_half: float,
	door_h: float,
	glass_outer: float
) -> void:
	var frame_z0: float = -0.120
	var frame_z1: float = 0.144
	var frame_d: float = frame_z1 - frame_z0
	var frame_cz: float = (frame_z0 + frame_z1) * 0.5
	var transom_bar_y0: float = door_h
	var transom_bar_y1: float = 2.380
	var transom_top: float = 2.660
	var post_w: float = 0.080
	var mul_w: float = 0.062

	# Doorway main vertical jamb posts strictly outside x = -1.0 .. +1.0
	var full_frame_h: float = transom_top
	shell.box(Vector3(-door_half - post_w * 0.5, full_frame_h * 0.5, frame_cz), Vector3(post_w, full_frame_h, frame_d), C_FRAME)
	shell.box(Vector3(door_half + post_w * 0.5, full_frame_h * 0.5, frame_cz), Vector3(post_w, full_frame_h, frame_d), C_FRAME)
	# Front anodized bevel catchlight on doorway jambs
	detail.box(Vector3(-door_half - post_w * 0.5, full_frame_h * 0.5, frame_z1 + 0.005), Vector3(post_w - 0.022, full_frame_h - 0.02, 0.010), C_FRAME_HI)
	detail.box(Vector3(door_half + post_w * 0.5, full_frame_h * 0.5, frame_z1 + 0.005), Vector3(post_w - 0.022, full_frame_h - 0.02, 0.010), C_FRAME_HI)

	# Outer storefront end jambs at +-glass_outer
	shell.box(Vector3(-glass_outer + post_w * 0.5, full_frame_h * 0.5, frame_cz), Vector3(post_w, full_frame_h, frame_d), C_FRAME)
	shell.box(Vector3(glass_outer - post_w * 0.5, full_frame_h * 0.5, frame_cz), Vector3(post_w, full_frame_h, frame_d), C_FRAME)

	# Continuous horizontal transom division bar (y = 2.30 .. 2.38, strictly >= 2.30 over open doorway)
	var span_total: float = glass_outer * 2.0
	shell.box(Vector3(0.0, (transom_bar_y0 + transom_bar_y1) * 0.5, frame_cz), Vector3(span_total, transom_bar_y1 - transom_bar_y0, frame_d), C_FRAME)
	detail.box(Vector3(0.0, (transom_bar_y0 + transom_bar_y1) * 0.5, frame_z1 + 0.005), Vector3(span_total - 0.04, 0.042, 0.010), C_FRAME_HI)

	# Top storefront header rail under mansard soffit (y = 2.635 .. 2.665)
	shell.box(Vector3(0.0, 2.650, frame_cz), Vector3(span_total, 0.030, frame_d), C_FRAME)

	# Automatic-door motion radar sensor mounted on header bar above open doorway (y = 2.31 .. 2.37 > 2.30)
	detail.box(Vector3(0.0, 2.342, frame_z1 + 0.024), Vector3(0.42, 0.056, 0.048), C_STEEL_DARK)
	detail.box(Vector3(0.0, 2.342, frame_z1 + 0.052), Vector3(0.28, 0.032, 0.008), C_INK)

	# Center vertical mullion dividing the slim glazed transom above the doorway (y = 2.38 .. 2.635)
	var tr_h: float = 2.635 - transom_bar_y1
	var tr_cy: float = transom_bar_y1 + tr_h * 0.5
	shell.box(Vector3(0.0, tr_cy, frame_cz), Vector3(mul_w, tr_h, frame_d), C_FRAME)

	# Two glazed transom lights above the open doorway (glass front face at z = 0.055 for lights.glass)
	var door_tr_w: float = door_half - mul_w * 0.5
	var door_tr_lx: float = -(mul_w * 0.5 + door_tr_w * 0.5)
	var door_tr_rx: float = mul_w * 0.5 + door_tr_w * 0.5
	_add_transom_pane(shell, detail, lights, door_tr_lx, tr_cy, door_tr_w, tr_h)
	_add_transom_pane(shell, detail, lights, door_tr_rx, tr_cy, door_tr_w, tr_h)

	# Build left (-1) and right (+1) 3-pane floor-to-ceiling plate glass wings + matching 3-light transoms
	for side_i: int in range(2):
		var s: float = -1.0 if side_i == 0 else 1.0
		var inner_edge: float = door_half + post_w
		var outer_edge: float = glass_outer - post_w
		var clear_wing_w: float = outer_edge - inner_edge
		var bay_cx: float = s * (inner_edge + clear_wing_w * 0.5)

		# Low floor-to-ceiling aluminum/concrete kick sill (y = 0.00 .. 0.09, z = -0.12 .. 0.158)
		shell.box(Vector3(bay_cx, 0.045, 0.019), Vector3(clear_wing_w, 0.090, 0.278), C_FRAME)
		detail.box(Vector3(bay_cx, 0.084, 0.150), Vector3(clear_wing_w, 0.016, 0.022), C_CHROME)

		# Recessed window display box deck (y = 0.09 .. 0.115) & inner bay ceiling soffit (y = 2.285 .. 2.30)
		shell.box(Vector3(bay_cx, 0.102, -0.010), Vector3(clear_wing_w, 0.024, 0.200), C_SHELF_DARK)
		shell.box(Vector3(bay_cx, 2.292, -0.010), Vector3(clear_wing_w, 0.016, 0.200), C_FRAME_DEEP)

		# Deep cyan plate-glass / bright store backdrop wall at z = -0.104 (closed to z = -0.120)
		var main_glass_h: float = transom_bar_y0 - 0.090
		var main_glass_cy: float = 0.090 + main_glass_h * 0.5
		shell.box(Vector3(bay_cx, main_glass_cy, -0.112), Vector3(clear_wing_w, main_glass_h, 0.016), C_GLASS)
		# Bright cyan interior ceiling light wash band & deeper teal aisle depth bands (z = -0.095)
		shell.box(Vector3(bay_cx, 2.18, -0.099), Vector3(clear_wing_w - 0.02, 0.21, 0.010), C_GLASS_CEIL)
		shell.box(Vector3(bay_cx, 0.62, -0.099), Vector3(clear_wing_w - 0.02, 1.02, 0.010), C_GLASS_DEEP)

		# Two intermediate vertical mullions dividing each wing into 3 tall panes (split cleanly around transom bar)
		var pane_w: float = (clear_wing_w - 2.0 * mul_w) / 3.0
		var low_mul_h: float = transom_bar_y0 - 0.090
		var low_mul_cy: float = 0.090 + low_mul_h * 0.5
		for m_idx: int in range(2):
			var m_dist: float = inner_edge + pane_w * float(m_idx + 1) + mul_w * (float(m_idx) + 0.5)
			var mx: float = s * m_dist
			shell.box(Vector3(mx, low_mul_cy, frame_cz), Vector3(mul_w, low_mul_h, frame_d), C_FRAME)
			shell.box(Vector3(mx, tr_cy, frame_cz), Vector3(mul_w, tr_h, frame_d), C_FRAME)
			detail.box(Vector3(mx, low_mul_cy, frame_z1 + 0.005), Vector3(mul_w - 0.020, low_mul_h - 0.02, 0.010), C_FRAME_HI)
			detail.box(Vector3(mx, tr_cy, frame_z1 + 0.005), Vector3(mul_w - 0.020, tr_h - 0.02, 0.010), C_FRAME_HI)

		# Glazing beads, sunshine reflection glints, and matching slim transom panes for each of the 3 bays
		for p_idx: int in range(3):
			var p_dist: float = inner_edge + pane_w * (float(p_idx) + 0.5) + mul_w * float(p_idx)
			var px: float = s * p_dist

			# Matching slim glazed transom light directly above this pane
			_add_transom_pane(shell, detail, lights, px, tr_cy, pane_w, tr_h)

			# Inner glazing gasket bead around the outer glass plane (z = 0.095)
			detail.box(Vector3(px, 0.100, 0.095), Vector3(pane_w, 0.018, 0.018), C_INK)
			detail.box(Vector3(px, 2.290, 0.095), Vector3(pane_w, 0.018, 0.018), C_INK)

			# Classic Simpsons diagonal twin-ribbon sunshine reflection glints at z = 0.096 .. 0.106
			var glint_y: float = 1.66 - float(p_idx) * 0.14
			_tilted_box_z(shell, Vector3(px - 0.05, glint_y, 0.096), Vector3(0.058, 0.62, 0.008), -32.0, C_GLINT_BRIGHT)
			_tilted_box_z(detail, Vector3(px + 0.07, glint_y - 0.08, 0.105), Vector3(0.026, 0.46, 0.008), -32.0, C_GLINT_SOFT)
			_tilted_box_z(detail, Vector3(px + 0.12, 0.68 + float(p_idx) * 0.09, 0.096), Vector3(0.032, 0.34, 0.008), -32.0, C_GLINT_SOFT)


# Adds one slim transom glass light whose front cyan face sits at z = 0.055 so lights.glass adds night glow at z = 0.057.
func _add_transom_pane(
	shell: RefCounted,
	detail: RefCounted,
	lights: Node,
	cx: float,
	cy: float,
	pw: float,
	ph: float
) -> void:
	# Closed glass box from z = -0.115 to front face z = +0.055 (center -0.030, depth 0.170)
	shell.box(Vector3(cx, cy, -0.030), Vector3(pw, ph, 0.170), C_GLASS_TRANSOM)
	if lights != null:
		lights.glass(shell.frame, cx, cy, pw, ph)
	# Diagonal glint sits at z = 0.068 (>= 0.007 m proud of both z = 0.055 glass and z = 0.057 night glow)
	_tilted_box_z(detail, Vector3(cx, cy, 0.068), Vector3(0.032, ph * 0.82, 0.008), -34.0, C_GLINT_BRIGHT)


# Builds 3D stepped snack displays, crooked taped paper posters, tear-off coupons, and store hours sign behind glass.
func _build_window_interiors(detail: RefCounted, door_half: float, glass_outer: float) -> void:
	var post_w: float = 0.080
	var mul_w: float = 0.062
	var inner_edge: float = door_half + post_w
	var outer_edge: float = glass_outer - post_w
	var clear_wing_w: float = outer_edge - inner_edge
	var pane_w: float = (clear_wing_w - 2.0 * mul_w) / 3.0

	var p0: float = inner_edge + pane_w * 0.5
	var p1: float = inner_edge + pane_w * 1.5 + mul_w
	var p2: float = inner_edge + pane_w * 2.5 + mul_w * 2.0

	# Left wing 3D display shelves & colorful snack merchandise (z = -0.085 .. +0.026)
	_build_snack_shelf_bay(detail, -p2, pane_w - 0.10, 0)
	_build_snack_shelf_bay(detail, -p1, pane_w - 0.10, 1)
	_build_snack_shelf_bay(detail, -p0, pane_w - 0.10, 2)

	# Right wing 3D display shelves & beverage/snack merchandise (z = -0.085 .. +0.026)
	_build_snack_shelf_bay(detail, p0, pane_w - 0.10, 3)
	_build_snack_shelf_bay(detail, p1, pane_w - 0.10, 4)
	_build_snack_shelf_bay(detail, p2, pane_w - 0.10, 5)

	# Crooked paper posters & sale coupons taped inside the glass plane (z = 0.052 .. 0.072, behind z = 0.096 glints)
	_build_crooked_poster(detail, Vector3(-p1, 1.54, 0.054), Vector2(0.46, 0.58), -5.5, C_PAPER_YELLOW, C_SNACK_RED, "SALE", "99c")
	_build_crooked_coupon(detail, Vector3(-p0 - 0.10, 1.42, 0.054), Vector2(0.32, 0.22), 6.2, C_PAPER_MINT, C_SIGN_GREEN, "2 FOR 1")
	_build_crooked_coupon(detail, Vector3(-p0 + 0.14, 1.18, 0.054), Vector2(0.28, 0.19), -4.4, C_PAPER_CREAM, C_SNACK_ORANGE, "SAVE")

	# Store Hours sign right beside the open entrance doorway on right inner pane (+p0)
	_build_hours_sign(detail, Vector3(p0 - 0.14, 1.42, 0.054), -1.8)

	# Right wing promo posters & discount coupon
	_build_crooked_poster(detail, Vector3(p1, 1.56, 0.054), Vector2(0.44, 0.56), 4.8, C_PAPER_CREAM, C_SNACK_ORANGE, "FRESH", "ICE COLD")
	_build_crooked_coupon(detail, Vector3(p2, 1.36, 0.054), Vector2(0.34, 0.26), -6.8, C_PAPER_PINK, C_SIGN_RED, "49c")


func _build_snack_shelf_bay(detail: RefCounted, cx: float, sw: float, variant: int) -> void:
	# Two stepped gondola window shelves inside the recessed bay (z = -0.088 .. +0.024)
	detail.box(Vector3(cx, 0.36, -0.028), Vector3(sw, 0.024, 0.108), C_SHELF)
	detail.box(Vector3(cx, 0.36, 0.031), Vector3(sw, 0.030, 0.010), C_SNACK_RED)
	detail.box(Vector3(cx, 0.72, -0.040), Vector3(sw - 0.04, 0.024, 0.088), C_SHELF)
	detail.box(Vector3(cx, 0.72, 0.009), Vector3(sw - 0.04, 0.028, 0.010), C_SIGN_COBALT)
	# Gondola rear pegboard riser panel (z = -0.088 .. -0.078)
	detail.box(Vector3(cx, 0.52, -0.083), Vector3(sw - 0.02, 0.78, 0.010), C_SHELF_DARK)

	var palette: Array[Color] = [
		C_SNACK_RED,
		C_SNACK_YELLOW,
		C_SNACK_GREEN,
		C_SNACK_ORANGE,
		C_SNACK_PINK,
		C_SNACK_PURPLE
	]

	# Bottom deck cartons/cases (y = 0.114 .. 0.34)
	for i: int in range(3):
		var bx: float = cx + (float(i) - 1.0) * (sw * 0.31)
		var col_a: Color = palette[(variant + i) % 6]
		var col_b: Color = palette[(variant + i + 2) % 6]
		detail.box(Vector3(bx, 0.215, -0.020), Vector3(sw * 0.26, 0.19, 0.078), col_a)
		detail.box(Vector3(bx, 0.230, 0.024), Vector3(sw * 0.20, 0.055, 0.010), C_PAPER_WHITE)
		detail.box(Vector3(bx, 0.230, 0.033), Vector3(sw * 0.13, 0.022, 0.008), col_b)

	# Middle shelf chip bags & cereal boxes (y = 0.374 .. 0.69)
	for j: int in range(4):
		var sx: float = cx + (float(j) - 1.5) * (sw * 0.23)
		var bag_h: float = 0.23 if (j + variant) % 2 == 0 else 0.19
		var bag_c: Color = palette[(variant * 2 + j + 1) % 6]
		detail.box(Vector3(sx, 0.372 + bag_h * 0.5, -0.026), Vector3(sw * 0.18, bag_h, 0.056), bag_c)
		detail.box(Vector3(sx, 0.382 + bag_h * 0.55, 0.007), Vector3(sw * 0.13, 0.044, 0.010), C_PAPER_YELLOW)

	# Top shelf cup pyramids / snack boxes (y = 0.734 .. 0.99)
	for k: int in range(3):
		var tx: float = cx + (float(k) - 1.0) * (sw * 0.28)
		var top_c: Color = palette[(variant + k * 2 + 3) % 6]
		detail.box(Vector3(tx, 0.835, -0.038), Vector3(sw * 0.20, 0.20, 0.054), top_c)
		detail.box(Vector3(tx, 0.855, -0.006), Vector3(sw * 0.15, 0.048, 0.010), C_PAPER_CREAM)


func _build_crooked_poster(
	detail: RefCounted,
	at: Vector3,
	sz: Vector2,
	tilt_deg: float,
	paper_col: Color,
	accent_col: Color,
	headline: String,
	subline: String
) -> void:
	var saved: Transform3D = detail.frame
	detail.frame = saved * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(tilt_deg)), at)
	# Closed 3D poster sheet (z = -0.004 .. +0.004)
	detail.box(Vector3.ZERO, Vector3(sz.x, sz.y, 0.008), paper_col)
	# Bold top banner & lower price block (flush on +0.004 face, front at +0.012)
	detail.box(Vector3(0.0, sz.y * 0.31, 0.008), Vector3(sz.x - 0.04, sz.y * 0.24, 0.008), accent_col)
	detail.box(Vector3(0.0, -sz.y * 0.22, 0.008), Vector3(sz.x * 0.72, sz.y * 0.26, 0.008), C_PAPER_WHITE)
	detail.lettering(headline, Vector3(0.0, sz.y * 0.31, 0.020), sz.x * 0.76, sz.y * 0.16, C_PAPER_WHITE)
	detail.lettering(subline, Vector3(0.0, -sz.y * 0.22, 0.020), sz.x * 0.62, sz.y * 0.17, accent_col)
	# Corner masking tape strips holding poster inside glass
	detail.box(Vector3(-sz.x * 0.42, sz.y * 0.45, 0.0085), Vector3(0.075, 0.024, 0.009), C_TAPE)
	detail.box(Vector3(sz.x * 0.42, sz.y * 0.45, 0.0085), Vector3(0.075, 0.024, 0.009), C_TAPE)
	detail.frame = saved


func _build_crooked_coupon(
	detail: RefCounted,
	at: Vector3,
	sz: Vector2,
	tilt_deg: float,
	paper_col: Color,
	accent_col: Color,
	label: String
) -> void:
	var saved: Transform3D = detail.frame
	detail.frame = saved * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(tilt_deg)), at)
	detail.box(Vector3.ZERO, Vector3(sz.x, sz.y, 0.008), paper_col)
	# Coupon dashed border ticks top & bottom (flush on +0.004 face, front at +0.012)
	for d_idx: int in range(4):
		var dx: float = (float(d_idx) - 1.5) * (sz.x * 0.22)
		detail.box(Vector3(dx, sz.y * 0.41, 0.008), Vector3(sz.x * 0.14, 0.014, 0.008), accent_col)
		detail.box(Vector3(dx, -sz.y * 0.41, 0.008), Vector3(sz.x * 0.14, 0.014, 0.008), accent_col)
	detail.lettering(label, Vector3(0.0, 0.0, 0.015), sz.x * 0.80, sz.y * 0.42, accent_col)
	detail.box(Vector3(0.0, sz.y * 0.46, 0.0085), Vector3(0.068, 0.022, 0.009), C_TAPE)
	detail.frame = saved


func _build_hours_sign(detail: RefCounted, at: Vector3, tilt_deg: float) -> void:
	var saved: Transform3D = detail.frame
	detail.frame = saved * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(tilt_deg)), at)
	var sw: float = 0.34
	var sh: float = 0.44
	detail.box(Vector3.ZERO, Vector3(sw, sh, 0.008), C_PAPER_WHITE)
	detail.box(Vector3(0.0, 0.135, 0.008), Vector3(sw - 0.03, 0.11, 0.008), C_SNACK_RED)
	detail.box(Vector3(0.0, 0.025, 0.008), Vector3(sw - 0.03, 0.075, 0.008), C_SIGN_GREEN)
	detail.lettering("OPEN", Vector3(0.0, 0.135, 0.020), 0.24, 0.072, C_PAPER_WHITE)
	detail.lettering("24 HRS", Vector3(0.0, 0.025, 0.020), 0.26, 0.050, C_PAPER_YELLOW)
	# Printed daily hours table rows
	for r: int in range(4):
		var ry: float = -0.055 - float(r) * 0.038
		detail.box(Vector3(-0.065, ry, 0.008), Vector3(0.11, 0.014, 0.008), C_INK)
		detail.box(Vector3(0.070, ry, 0.008), Vector3(0.10, 0.014, 0.008), C_SIGN_COBALT)
	detail.frame = saved


# Builds the chunky reddish-brown slanting shingled mansard canopy with 7 stepped 3D horizontal courses
# rising above the roof to 4.35 m, complete with recessed paneled soffit, fascia apron, and closed back/sides.
func _build_mansard_canopy(
	shell: RefCounted,
	detail: RefCounted,
	half_w: float,
	h: float,
	canopy_top: float
) -> void:
	var over_x: float = half_w + 0.11
	var z_back: float = -0.090
	var z_eave: float = 0.960
	var z_ridge: float = 0.260
	var y_soffit: float = 2.660
	var y_slope_bot: float = 2.750
	var y_slope_top: float = canopy_top - 0.050

	# Paneled canopy soffit ceiling (y = 2.66 .. 2.75, z = 0.02 .. 0.90) & perimeter fascia beam
	shell.box(Vector3(0.0, 2.685, 0.455), Vector3(over_x * 2.0 - 0.10, 0.050, 0.870), C_SOFFIT)
	# Front eave fascia beam (y = 2.61 .. 2.75, z = 0.89 .. 0.96)
	shell.box(Vector3(0.0, 2.680, 0.925), Vector3(over_x * 2.0, 0.140, 0.070), C_FASCIA)
	# Left and right fascia return beams closing the soffit ends back to z_back
	var side_beam_d: float = z_eave - z_back
	var side_beam_cz: float = (z_eave + z_back) * 0.5
	shell.box(Vector3(-over_x + 0.035, 2.680, side_beam_cz), Vector3(0.070, 0.140, side_beam_d), C_FASCIA)
	shell.box(Vector3(over_x - 0.035, 2.680, side_beam_cz), Vector3(0.070, 0.140, side_beam_d), C_FASCIA)
	# Rear soffit ledger against wall (y = 2.65 .. 2.75, z = -0.09 .. 0.02)
	shell.box(Vector3(0.0, 2.700, -0.035), Vector3(over_x * 2.0 - 0.14, 0.100, 0.110), C_FASCIA)

	# 4 recessed fluorescent soffit light fixtures illuminating the entrance & glass walk (detail)
	for l_idx: int in range(4):
		var lx: float = (float(l_idx) - 1.5) * 3.10
		detail.box(Vector3(lx, y_soffit - 0.012, 0.48), Vector3(1.18, 0.024, 0.22), C_SOFFIT_TRIM)
		detail.box(Vector3(lx, y_soffit - 0.028, 0.48), Vector3(1.06, 0.010, 0.14), C_PAPER_CREAM)

	# 7 stepped overlapping 3D horizontal shingle courses from y_slope_bot (2.75) up to y_slope_top (4.30)
	var courses: int = 7
	var course_tints: Array[Color] = [
		C_MANSARD_A,
		C_MANSARD_B,
		C_MANSARD_C,
		C_MANSARD_A,
		C_MANSARD_B,
		C_MANSARD_C,
		C_MANSARD_A
	]
	var step_kick: float = 0.028
	var prev_z_top: float = z_eave

	for c_idx: int in range(courses):
		var t0: float = float(c_idx) / float(courses)
		var t1: float = float(c_idx + 1) / float(courses)
		var y0: float = lerpf(y_slope_bot, y_slope_top, t0)
		var y1: float = lerpf(y_slope_bot, y_slope_top, t1)
		var z0_base: float = lerpf(z_eave, z_ridge, t0)
		var z1_top: float = lerpf(z_eave, z_ridge, t1)
		var z0_butt: float = z0_base + step_kick
		# Slight classic mansard hipped X-taper from bottom to top
		var x_bot: float = lerpf(over_x + 0.02, half_w + 0.05, t0)
		var x_top: float = lerpf(over_x + 0.02, half_w + 0.05, t1)
		var tint_front: Color = course_tints[c_idx]

		var f_bl: Vector3 = Vector3(-x_bot, y0, z0_butt)
		var f_br: Vector3 = Vector3(x_bot, y0, z0_butt)
		var f_tr: Vector3 = Vector3(x_top, y1, z1_top)
		var f_tl: Vector3 = Vector3(-x_top, y1, z1_top)
		var b_bl: Vector3 = Vector3(-x_bot, y0, z_back)
		var b_br: Vector3 = Vector3(x_bot, y0, z_back)
		var b_tr: Vector3 = Vector3(x_top, y1, z_back)
		var b_tl: Vector3 = Vector3(-x_top, y1, z_back)

		# Slanted front shingle face, left & right hipped end cheeks, and rear parapet wall closure
		shell.face(f_bl, f_br, f_tr, tint_front, f_tl)
		shell.face(b_br, b_bl, b_tl, C_MANSARD_SIDE, b_tr)
		shell.face(f_br, b_br, b_tr, C_MANSARD_SIDE, f_tr)
		shell.face(b_bl, f_bl, f_tl, C_MANSARD_SIDE, b_tl)

		# Crisp underside butt overhang lip (closes step from previous course top or fascia beam)
		var lip_inner_z: float = z_eave if c_idx == 0 else prev_z_top
		if z0_butt > lip_inner_z + 0.002:
			shell.face(
				Vector3(-x_bot, y0, lip_inner_z),
				Vector3(x_bot, y0, lip_inner_z),
				Vector3(x_bot, y0, z0_butt),
				C_MANSARD_BUTT,
				Vector3(-x_bot, y0, z0_butt)
			)
		prev_z_top = z1_top

		# Staggered vertical shingle keyway notches & varied shingle tabs oriented parallel to course slope (detail)
		var dy_c: float = y1 - y0
		var dz_c: float = z1_top - z0_butt
		var slope_len: float = sqrt(dy_c * dy_c + dz_c * dz_c)
		# Tilt around +X so local +Y aligns with (0, dy_c, dz_c) and local +Z points outward normal (0, -dz_c, dy_c)
		var pitch_rad: float = atan2(-dz_c, dy_c)
		var saved_d: Transform3D = detail.frame
		var mid_y: float = (y0 + y1) * 0.5
		var mid_z: float = (z0_butt + z1_top) * 0.5
		detail.frame = saved_d * Transform3D(Basis(Vector3(1.0, 0.0, 0.0), -pitch_rad), Vector3(0.0, mid_y, mid_z))
		var stagger: float = 0.24 if (c_idx % 2 == 1) else 0.0
		var tab_step: float = 0.48
		var half_span_tabs: float = x_top - 0.28
		var tab_x: float = -half_span_tabs + stagger
		var tab_i: int = 0
		while tab_x <= half_span_tabs:
			# Skip behind the central lightbox cabinet zone (x in -3.46..3.46, courses 1..5) to save triangles
			var in_sign: bool = (absf(tab_x) < 3.32) and (c_idx >= 1 and c_idx <= 5)
			if not in_sign:
				# Dark shingle keyway slot & varied shingle tabs flush on slope, >= 0.008 m proud
				detail.box(Vector3(tab_x, -0.01, 0.0045), Vector3(0.022, slope_len * 0.84, 0.011), C_MANSARD_BUTT)
				if (tab_i + c_idx) % 3 == 0 and (tab_x + 0.21 <= half_span_tabs):
					var accent_shingle: Color = C_FASCIA_CAP if (tab_i % 2 == 0) else C_MANSARD_C
					detail.box(Vector3(tab_x + 0.22, -0.01, 0.0035), Vector3(0.38, slope_len * 0.80, 0.009), accent_shingle)
			tab_x += tab_step
			tab_i += 1
		detail.frame = saved_d

	# Chunky top mansard ridge coping cap peaking at canopy_top = 4.35 m (y = 4.30 .. 4.35, z = -0.10 .. +0.32)
	var cap_h: float = canopy_top - y_slope_top
	var cap_cy: float = y_slope_top + cap_h * 0.5
	var cap_w: float = (half_w + 0.07) * 2.0
	shell.box(Vector3(0.0, cap_cy, 0.110), Vector3(cap_w, cap_h, 0.420), C_FASCIA)
	detail.box(Vector3(0.0, canopy_top + 0.005, 0.110), Vector3(cap_w - 0.02, 0.010, 0.390), C_FASCIA_CAP)

	# Rear parapet flashing trim where the mansard meets the h+0.50 (4.00 m) main roof
	var roof_y: float = h + 0.50
	if roof_y < canopy_top - 0.10:
		detail.box(Vector3(0.0, roof_y + 0.03, z_back - 0.012), Vector3(half_w * 2.0 - 0.06, 0.060, 0.024), C_FASCIA)


# Builds the cream lightbox with cobalt 3D cabinet sides, green lower strip & large center tab,
# and hand-set bold dark-red 3D KWIK-E-MART block letters with oversized central E.
func _build_lightbox_sign(
	shell: RefCounted,
	detail: RefCounted,
	lights: Node,
	canopy_top: float
) -> void:
	var sign_w: float = 6.76
	var sign_h: float = 1.02
	var sign_cy: float = minf(3.56, canopy_top - 0.78)
	var z_back_embed: float = 0.280
	var z_cab_front: float = 1.010
	var cab_d: float = z_cab_front - z_back_embed
	var cab_cz: float = (z_back_embed + z_cab_front) * 0.5

	# Main cobalt-blue 3D cabinet housing embedded cleanly back into the mansard slope
	shell.box(Vector3(0.0, sign_cy, cab_cz), Vector3(sign_w, sign_h, cab_d), C_SIGN_COBALT)
	# Sunlit cobalt top flashing & shaded bottom drip lip on main cabinet
	detail.box(Vector3(0.0, sign_cy + sign_h * 0.5 + 0.009, cab_cz + 0.01), Vector3(sign_w + 0.04, 0.018, cab_d + 0.02), C_SIGN_COBALT_HI)
	detail.box(Vector3(0.0, sign_cy - sign_h * 0.5 - 0.009, cab_cz + 0.01), Vector3(sign_w + 0.03, 0.018, cab_d + 0.02), C_SIGN_COBALT_DARK)

	# Main cream acrylic face (front face at z = 1.020, +0.010 m proud of cobalt cabinet)
	var cream_w: float = sign_w - 0.16
	var cream_h: float = sign_h - 0.14
	shell.box(Vector3(0.0, sign_cy, 1.005), Vector3(cream_w, cream_h, 0.030), C_SIGN_CREAM)

	# Night glow for main cream lightbox via lights.signboard(z = 1.010 -> glow at 1.028)
	if lights != null:
		lights.signboard(shell.frame, "KWIK-E-MART", 0.0, sign_cy, cream_w, cream_h, C_SIGN_CREAM, C_SIGN_RED, 1.010)

	# Kelly-green horizontal lower accent strip & slim upper pinstripe (front face at z = 1.038, +0.010 m proud of night glow)
	var wing_strip_w: float = (cream_w - 1.24) * 0.5
	var wing_strip_cx: float = 0.62 + wing_strip_w * 0.5
	shell.box(Vector3(-wing_strip_cx, sign_cy - 0.34, 1.029), Vector3(wing_strip_w - 0.04, 0.125, 0.018), C_SIGN_GREEN)
	shell.box(Vector3(wing_strip_cx, sign_cy - 0.34, 1.029), Vector3(wing_strip_w - 0.04, 0.125, 0.018), C_SIGN_GREEN)
	detail.box(Vector3(-wing_strip_cx, sign_cy + 0.38, 1.029), Vector3(wing_strip_w - 0.04, 0.042, 0.018), C_SIGN_GREEN_HI)
	detail.box(Vector3(wing_strip_cx, sign_cy + 0.38, 1.029), Vector3(wing_strip_w - 0.04, 0.042, 0.018), C_SIGN_GREEN_HI)

	# Large Center Tab turret housing the oversized central E (rises above main box & drops slightly below)
	var tab_w: float = 1.22
	var tab_h: float = 1.36
	var tab_cy: float = sign_cy + 0.04
	var tab_d: float = 1.030 - z_back_embed
	var tab_cz: float = (z_back_embed + 1.030) * 0.5
	# Cobalt 3D center tab cabinet turret + green inner bezel frame (front at z = 1.038)
	shell.box(Vector3(0.0, tab_cy, tab_cz), Vector3(tab_w, tab_h, tab_d), C_SIGN_COBALT)
	detail.box(Vector3(0.0, tab_cy + tab_h * 0.5 + 0.009, tab_cz + 0.01), Vector3(tab_w + 0.04, 0.018, tab_d + 0.02), C_SIGN_COBALT_HI)
	shell.box(Vector3(0.0, tab_cy, 1.034), Vector3(tab_w - 0.08, tab_h - 0.08, 0.008), C_SIGN_GREEN)
	# Center tab cream acrylic face (front face at z = 1.047, +0.009 m proud of green bezel)
	var tab_cream_w: float = tab_w - 0.20
	var tab_cream_h: float = tab_h - 0.20
	shell.box(Vector3(0.0, tab_cy, 1.0425), Vector3(tab_cream_w, tab_cream_h, 0.009), C_SIGN_CREAM)
	# Green bottom pedestal bar inside center tab under the giant E (front at 1.065, +0.010 m proud of 1.055 night glow)
	detail.box(Vector3(0.0, tab_cy - tab_cream_h * 0.5 + 0.055, 1.056), Vector3(tab_cream_w - 0.06, 0.070, 0.018), C_SIGN_GREEN_HI)

	# Night glow for large center tab via lights.signboard(z = 1.037 -> glow at 1.055)
	if lights != null:
		lights.signboard(shell.frame, "E", 0.0, tab_cy, tab_cream_w, tab_cream_h, C_SIGN_CREAM, C_SIGN_RED, 1.037)

	# Steel rear sign tie-back struts anchoring upper sign cabinet to mansard ridge
	detail.box(Vector3(-2.45, sign_cy + 0.44, 0.42), Vector3(0.06, 0.06, 0.34), C_STEEL_DARK)
	detail.box(Vector3(2.45, sign_cy + 0.44, 0.42), Vector3(0.06, 0.06, 0.34), C_STEEL_DARK)

	# Hand-set bold 3D dark-red KWIK-E-MART letters mounted flush into cream acrylic faces
	# Side letters: z = 1.018 .. 1.052 (flush in 1.020 cream face, +0.024 m proud of 1.028 night glow)
	# Center E: z = 1.045 .. 1.084 (flush in 1.047 center tab cream face, +0.029 m proud of 1.055 night glow)
	var lz0: float = 1.018
	var lz1: float = 1.052
	var ez0: float = 1.045
	var ez1: float = 1.084
	var side_y: float = sign_cy + 0.05
	var side_h: float = 0.53
	var side_t: float = 0.104

	# Left wing: K W I K -
	_glyph_k(shell, Vector3(-2.86, side_y - 0.008, 0.0), 0.42, side_h, side_t, lz0, lz1, -1.7)
	_glyph_w(shell, Vector3(-2.26, side_y + 0.009, 0.0), 0.54, side_h, 0.096, lz0, lz1, 1.2)
	_glyph_i(shell, Vector3(-1.78, side_y - 0.006, 0.0), side_t * 1.15, side_h, lz0, lz1, -1.0)
	_glyph_k(shell, Vector3(-1.36, side_y + 0.007, 0.0), 0.42, side_h, side_t, lz0, lz1, 1.5)
	_glyph_dash(shell, Vector3(-0.88, side_y - 0.010, 0.0), 0.23, 0.108, lz0, lz1, -1.3)

	# Central oversized hero E inside large center tab
	_glyph_e(shell, Vector3(0.0, tab_cy + 0.04, 0.0), 0.68, 0.92, 0.148, ez0, ez1, 0.4)

	# Right wing: - M A R T
	_glyph_dash(shell, Vector3(0.85, side_y + 0.008, 0.0), 0.23, 0.108, lz0, lz1, 1.4)
	_glyph_m(shell, Vector3(1.35, side_y - 0.007, 0.0), 0.50, side_h, 0.096, lz0, lz1, -1.2)
	_glyph_a(shell, Vector3(1.94, side_y + 0.009, 0.0), 0.44, side_h, 0.098, lz0, lz1, 1.4)
	_glyph_r(shell, Vector3(2.48, side_y - 0.006, 0.0), 0.41, side_h, 0.100, lz0, lz1, -1.1)
	_glyph_t(shell, Vector3(2.95, side_y + 0.008, 0.0), 0.40, side_h, side_t, lz0, lz1, 1.5)


# Integrates the scene's existing left gutter downpipe at x = -w/2 + 0.45, z = 0.185 with wall brackets
# and canopy soffit scupper hopper, plus an auxiliary painted roof-drain downspout at x = -w/2 + 0.88.
func _build_left_drain_line(shell: RefCounted, detail: RefCounted, half_w: float) -> void:
	var exist_x: float = -half_w + 0.45
	var exist_z: float = 0.185

	# Soffit collector hopper box (above y = 2.30) & angled canopy gutter return leader into existing downpipe
	shell.box(Vector3(exist_x, 2.53, exist_z), Vector3(0.18, 0.22, 0.18), C_DRAIN)
	detail.box(Vector3(exist_x, 2.62, exist_z), Vector3(0.21, 0.036, 0.21), C_DRAIN_DARK)
	detail.box(Vector3(exist_x, 2.60, 0.53), Vector3(0.072, 0.072, 0.56), C_DRAIN)
	detail.box(Vector3(exist_x, 2.62, 0.85), Vector3(0.13, 0.10, 0.11), C_DRAIN_DARK)

	# Three wall-tie standoff brackets & wrap collars anchoring the x = -w/2 + 0.45, z = 0.185 pipe (z <= 0.235 < 0.28)
	var strap_heights: Array[float] = [0.56, 1.36, 2.14]
	for sy: float in strap_heights:
		detail.box(Vector3(exist_x, sy, 0.068), Vector3(0.044, 0.034, 0.136), C_DRAIN_DARK)
		detail.box(Vector3(exist_x, sy, exist_z), Vector3(0.128, 0.036, 0.100), C_DRAIN_DARK)

	# Auxiliary canopy leader drainpipe on left mustard pier (x = -w/2 + 0.88, z <= 0.155 < 0.28)
	var aux_x: float = -half_w + 0.88
	shell.box(Vector3(aux_x, 2.56, 0.064), Vector3(0.13, 0.18, 0.092), C_DRAIN)
	shell.box(Vector3(aux_x, 1.34, 0.058), Vector3(0.056, 2.28, 0.056), C_DRAIN)
	# Bottom cast-iron splash elbow shoe meeting concrete plinth (y = 0.04 .. 0.22, z = 0.05 .. 0.155)
	shell.box(Vector3(aux_x, 0.14, 0.102), Vector3(0.066, 0.16, 0.104), C_DRAIN_DARK)
	for ay_i: int in range(3):
		var ay: float = 0.62 + float(ay_i) * 0.72
		detail.box(Vector3(aux_x, ay, 0.046), Vector3(0.092, 0.028, 0.092), C_DRAIN_DARK)


# Builds a 3-tier convenience-store periodical / newspaper / comic wire-and-steel rack on the right wall
# between the right glass mullion and the payphones, strictly within z <= 0.245 m (< 0.28 m).
func _build_right_rack(shell: RefCounted, detail: RefCounted, glass_outer: float, half_w: float) -> void:
	var rack_cx: float = clampf(glass_outer + 0.48, glass_outer + 0.42, half_w - 1.95)
	var rw: float = 0.68
	var rd: float = 0.205
	var rcz: float = 0.024 + rd * 0.5

	# Sturdy tubular corner uprights resting on ground (y = 0.00 .. 1.24) & wall tie-bars
	var leg_dx: float = rw * 0.5 - 0.016
	shell.box(Vector3(rack_cx - leg_dx, 0.62, 0.042), Vector3(0.028, 1.24, 0.028), C_RACK_FRAME)
	shell.box(Vector3(rack_cx + leg_dx, 0.62, 0.042), Vector3(0.028, 1.24, 0.028), C_RACK_FRAME)
	shell.box(Vector3(rack_cx - leg_dx, 0.56, 0.214), Vector3(0.028, 1.12, 0.028), C_RACK_FRAME)
	shell.box(Vector3(rack_cx + leg_dx, 0.56, 0.214), Vector3(0.028, 1.12, 0.028), C_RACK_FRAME)
	# Side horizontal rails & rear wall-tie brackets connecting rack solidly to wall (z = 0.020)
	for side_s: int in range(2):
		var sx: float = rack_cx + (-leg_dx if side_s == 0 else leg_dx)
		detail.box(Vector3(sx, 0.22, rcz), Vector3(0.022, 0.024, rd - 0.02), C_RACK_FRAME)
		detail.box(Vector3(sx, 0.98, rcz), Vector3(0.022, 0.024, rd - 0.02), C_RACK_FRAME)
		detail.box(Vector3(sx, 1.05, 0.032), Vector3(0.028, 0.028, 0.024), C_RACK_FRAME)

	# Top red marquee header sign on rack ("NEWS", y = 1.13 .. 1.27, flush to wall z = 0.020 .. 0.088)
	shell.box(Vector3(rack_cx, 1.20, 0.054), Vector3(rw, 0.13, 0.068), C_RACK_RED)
	detail.box(Vector3(rack_cx, 1.20, 0.093), Vector3(rw - 0.06, 0.094, 0.010), C_PAPER_YELLOW)
	detail.lettering("NEWS", Vector3(rack_cx, 1.20, 0.107), rw - 0.16, 0.064, C_INK)

	# Three slightly angled periodical display trays stocked with newspapers & colorful comics (z <= 0.242)
	var tray_heights: Array[float] = [0.26, 0.58, 0.90]
	var cover_cols: Array[Color] = [C_PAPER_WHITE, C_GLASS, C_SNACK_YELLOW, C_SNACK_ORANGE, C_PAPER_PINK, C_SNACK_GREEN]
	for t_i: int in range(3):
		var ty: float = tray_heights[t_i]
		var saved: Transform3D = detail.frame
		detail.frame = saved * Transform3D(Basis(Vector3(1.0, 0.0, 0.0), deg_to_rad(14.0)), Vector3(rack_cx, ty, rcz))
		# Steel shelf deck & front retaining lip
		detail.box(Vector3(0.0, 0.0, 0.0), Vector3(rw - 0.04, 0.018, 0.175), C_RACK_FRAME)
		detail.box(Vector3(0.0, 0.026, 0.082), Vector3(rw - 0.04, 0.044, 0.014), C_RACK_RED)
		# Three stacks of papers / magazines per tier
		for col_i: int in range(3):
			var px: float = (float(col_i) - 1.0) * 0.195
			var c_cov: Color = cover_cols[(t_i * 2 + col_i) % 6]
			detail.box(Vector3(px, 0.045, -0.008), Vector3(0.165, 0.068, 0.145), c_cov)
			detail.box(Vector3(px, 0.084, 0.020), Vector3(0.130, 0.010, 0.042), C_INK if t_i == 0 else C_SNACK_RED)
		detail.frame = saved


# Builds the wall-mounted double blue public payphones in a twin acoustic hood near x = 6.0 on the right wall.
# Strictly bounded within z = 0.00 .. 0.270 m (< 0.28 m clearance limit below 2.3 m).
func _build_double_payphones(shell: RefCounted, detail: RefCounted, glass_outer: float, half_w: float) -> void:
	var hood_w: float = 1.22
	var cx: float = clampf(6.00, glass_outer + 1.48, half_w - hood_w * 0.5 - 0.26)
	var y_bot: float = 0.94
	var y_top: float = 1.98
	var hood_h: float = y_top - y_bot
	var hood_cy: float = (y_bot + y_top) * 0.5

	# Heavy steel wall backplate (z = 0.020 .. 0.036) & overhead telephone conduit up to canopy soffit
	shell.box(Vector3(cx, hood_cy, 0.028), Vector3(hood_w - 0.04, hood_h - 0.04, 0.016), C_PHONE_BLUE_DARK)
	detail.box(Vector3(cx + 0.44, 2.32, 0.038), Vector3(0.034, 0.70, 0.034), C_CHROME)
	detail.box(Vector3(cx + 0.44, 2.28, 0.032), Vector3(0.072, 0.024, 0.046), C_STEEL_DARK)

	# Blue acoustic hood outer side cheeks & central privacy divider fin (z = 0.036 .. 0.246)
	var cheek_d: float = 0.210
	var cheek_cz: float = 0.036 + cheek_d * 0.5
	shell.box(Vector3(cx - hood_w * 0.5 + 0.020, hood_cy - 0.02, cheek_cz), Vector3(0.040, hood_h - 0.08, cheek_d), C_PHONE_BLUE)
	shell.box(Vector3(cx + hood_w * 0.5 - 0.020, hood_cy - 0.02, cheek_cz), Vector3(0.040, hood_h - 0.08, cheek_d), C_PHONE_BLUE)
	shell.box(Vector3(cx, hood_cy - 0.03, cheek_cz - 0.012), Vector3(0.036, hood_h - 0.10, cheek_d - 0.024), C_PHONE_BLUE_DARK)

	# Overhead blue marquee brow (y = 1.86 .. 2.00, z = 0.020 .. 0.250)
	shell.box(Vector3(cx, 1.93, 0.135), Vector3(hood_w + 0.02, 0.14, 0.230), C_PHONE_BLUE)
	detail.box(Vector3(cx, 2.005, 0.135), Vector3(hood_w + 0.04, 0.014, 0.236), C_PHONE_BLUE_HI)

	# Stainless steel directory writing shelf across both bays (y = 0.94 .. 0.976, z = 0.036 .. 0.232)
	shell.box(Vector3(cx, 0.958, 0.134), Vector3(hood_w - 0.08, 0.036, 0.196), C_CHROME)
	# Hanging yellow directory binder sleeve attached solidly under left bay shelf
	detail.box(Vector3(cx - 0.30, 0.888, 0.123), Vector3(0.24, 0.106, 0.174), C_STEEL_DARK)
	detail.box(Vector3(cx - 0.30, 0.886, 0.135), Vector3(0.20, 0.084, 0.170), C_PAPER_YELLOW)

	# Twin payphone bays: left (cx - 0.30) and right (cx + 0.30)
	for b_i: int in range(2):
		var px: float = cx + (-0.30 if b_i == 0 else 0.30)
		# White backlit-style "PHONE" marquee plaque on hood brow (flush at 0.250, front at z = 0.259, lettering at z = 0.268 < 0.28)
		detail.box(Vector3(px, 1.93, 0.2545), Vector3(0.46, 0.082, 0.009), C_PAPER_WHITE)
		detail.lettering("PHONE", Vector3(px, 1.93, 0.268), 0.36, 0.052, C_PHONE_BLUE_DARK)

		# Heavy charcoal cast-metal payphone housing box (y = 1.15 .. 1.67, z = 0.036 .. 0.142)
		shell.box(Vector3(px + 0.025, 1.41, 0.089), Vector3(0.21, 0.52, 0.106), C_STEEL_DARK)
		# Brushed chrome faceplate (z = 0.142 .. 0.152) & angled keypad console
		detail.box(Vector3(px + 0.025, 1.44, 0.147), Vector3(0.18, 0.42, 0.010), C_CHROME)
		# Coin slot block, instruction card & recessed coin-return bucket flap (all flush on 0.152, >= 0.008 m proud)
		detail.box(Vector3(px + 0.065, 1.59, 0.157), Vector3(0.056, 0.068, 0.010), C_INK)
		detail.box(Vector3(px - 0.015, 1.57, 0.156), Vector3(0.074, 0.086, 0.008), C_PAPER_WHITE)
		detail.box(Vector3(px + 0.025, 1.43, 0.157), Vector3(0.105, 0.115, 0.010), C_STEEL_DARK)
		detail.box(Vector3(px + 0.025, 1.43, 0.166), Vector3(0.078, 0.088, 0.008), C_CHROME)
		detail.box(Vector3(px + 0.035, 1.24, 0.157), Vector3(0.068, 0.074, 0.010), C_INK)

		# Chrome cradle hook & sculpted blue/charcoal handset on left of phone box
		var hx: float = px - 0.105
		detail.box(Vector3(hx, 1.48, 0.130), Vector3(0.044, 0.054, 0.095), C_CHROME)
		detail.box(Vector3(hx, 1.55, 0.172), Vector3(0.056, 0.064, 0.068), C_PHONE_BLUE_DARK)
		detail.box(Vector3(hx, 1.44, 0.184), Vector3(0.036, 0.180, 0.036), C_INK)
		detail.box(Vector3(hx, 1.33, 0.172), Vector3(0.056, 0.064, 0.068), C_PHONE_BLUE_DARK)
		# Armored metal handset cord looping cleanly from mouthpiece down to bottom of housing (both ends attached)
		detail.box(Vector3(hx + 0.012, 1.21, 0.166), Vector3(0.022, 0.20, 0.022), C_CHROME)
		detail.box(Vector3(hx + 0.055, 1.12, 0.128), Vector3(0.105, 0.022, 0.088), C_CHROME)
		detail.box(Vector3(hx + 0.098, 1.14, 0.092), Vector3(0.024, 0.044, 0.024), C_CHROME)


# Helper: rotates a single box around +Z at center, then restores batch.frame.
func _tilted_box_z(batch: RefCounted, center: Vector3, size: Vector3, angle_deg: float, tint: Color) -> void:
	var saved: Transform3D = batch.frame
	batch.frame = saved * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(angle_deg)), center)
	batch.box(Vector3.ZERO, size, tint)
	batch.frame = saved


# Helper: watertight 6-face sheared 3D prism stroke with flat horizontal top and bottom ends.
func _slant_bar(
	batch: RefCounted,
	xb0: float,
	xb1: float,
	yb: float,
	xt0: float,
	xt1: float,
	yt: float,
	z0: float,
	z1: float,
	c_front: Color,
	c_side: Color
) -> void:
	var f_bl: Vector3 = Vector3(xb0, yb, z1)
	var f_br: Vector3 = Vector3(xb1, yb, z1)
	var f_tr: Vector3 = Vector3(xt1, yt, z1)
	var f_tl: Vector3 = Vector3(xt0, yt, z1)
	var b_bl: Vector3 = Vector3(xb0, yb, z0)
	var b_br: Vector3 = Vector3(xb1, yb, z0)
	var b_tr: Vector3 = Vector3(xt1, yt, z0)
	var b_tl: Vector3 = Vector3(xt0, yt, z0)

	batch.face(f_bl, f_br, f_tr, c_front, f_tl)
	batch.face(b_br, b_bl, b_tl, c_side, b_tr)
	batch.face(f_br, b_br, b_tr, c_side, f_tr)
	batch.face(b_bl, f_bl, f_tl, c_side, b_tl)
	batch.face(f_tl, f_tr, b_tr, c_side, b_tl)
	batch.face(b_bl, b_br, f_br, c_side, f_bl)


# --- Hand-set bold 3D cartoon block letter glyphs for KWIK-E-MART ---

func _glyph_i(batch: RefCounted, center: Vector3, gw: float, gh: float, z0: float, z1: float, tilt_deg: float) -> void:
	var saved: Transform3D = batch.frame
	batch.frame = saved * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(tilt_deg)), center)
	batch.box(Vector3(0.0, 0.0, (z0 + z1) * 0.5), Vector3(gw, gh, z1 - z0), C_SIGN_RED)
	batch.frame = saved


func _glyph_dash(batch: RefCounted, center: Vector3, gw: float, gh: float, z0: float, z1: float, tilt_deg: float) -> void:
	var saved: Transform3D = batch.frame
	batch.frame = saved * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(tilt_deg)), center)
	batch.box(Vector3(0.0, 0.0, (z0 + z1) * 0.5), Vector3(gw, gh, z1 - z0), C_SIGN_RED)
	batch.frame = saved


func _glyph_t(batch: RefCounted, center: Vector3, gw: float, gh: float, t: float, z0: float, z1: float, tilt_deg: float) -> void:
	var saved: Transform3D = batch.frame
	batch.frame = saved * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(tilt_deg)), center)
	var cz: float = (z0 + z1) * 0.5
	var d: float = z1 - z0
	var stem_h: float = gh - t
	batch.box(Vector3(0.0, gh * 0.5 - t * 0.5, cz), Vector3(gw, t, d), C_SIGN_RED)
	batch.box(Vector3(0.0, -gh * 0.5 + stem_h * 0.5, cz), Vector3(t * 1.08, stem_h, d), C_SIGN_RED)
	batch.frame = saved


func _glyph_e(batch: RefCounted, center: Vector3, gw: float, gh: float, t: float, z0: float, z1: float, tilt_deg: float) -> void:
	var saved: Transform3D = batch.frame
	batch.frame = saved * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(tilt_deg)), center)
	var cz: float = (z0 + z1) * 0.5
	var d: float = z1 - z0
	var arm_w: float = gw - t
	var arm_cx: float = -gw * 0.5 + t + arm_w * 0.5
	var mid_w: float = arm_w * 0.82
	var mid_cx: float = -gw * 0.5 + t + mid_w * 0.5
	batch.box(Vector3(-gw * 0.5 + t * 0.5, 0.0, cz), Vector3(t, gh, d), C_SIGN_RED)
	batch.box(Vector3(arm_cx, gh * 0.5 - t * 0.5, cz), Vector3(arm_w, t, d), C_SIGN_RED)
	batch.box(Vector3(mid_cx, 0.0, cz), Vector3(mid_w, t * 0.92, d), C_SIGN_RED)
	batch.box(Vector3(arm_cx, -gh * 0.5 + t * 0.5, cz), Vector3(arm_w, t, d), C_SIGN_RED)
	batch.frame = saved


func _glyph_k(batch: RefCounted, center: Vector3, gw: float, gh: float, t: float, z0: float, z1: float, tilt_deg: float) -> void:
	var saved: Transform3D = batch.frame
	batch.frame = saved * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(tilt_deg)), center)
	var cz: float = (z0 + z1) * 0.5
	var d: float = z1 - z0
	var x_stem_r: float = -gw * 0.5 + t
	batch.box(Vector3(-gw * 0.5 + t * 0.5, 0.0, cz), Vector3(t, gh, d), C_SIGN_RED)
	_slant_bar(batch, x_stem_r, x_stem_r + t * 1.05, 0.0, gw * 0.5 - t * 1.12, gw * 0.5, gh * 0.5, z0, z1, C_SIGN_RED, C_SIGN_RED_SIDE)
	_slant_bar(batch, gw * 0.5 - t * 1.12, gw * 0.5, -gh * 0.5, x_stem_r, x_stem_r + t * 1.05, 0.0, z0, z1, C_SIGN_RED, C_SIGN_RED_SIDE)
	batch.frame = saved


func _glyph_w(batch: RefCounted, center: Vector3, gw: float, gh: float, t: float, z0: float, z1: float, tilt_deg: float) -> void:
	var saved: Transform3D = batch.frame
	batch.frame = saved * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(tilt_deg)), center)
	var cz: float = (z0 + z1) * 0.5
	var d: float = z1 - z0
	var y_val: float = -gh * 0.5 + t * 0.90
	var y_peak: float = gh * 0.22 - t * 0.82
	batch.box(Vector3(-gw * 0.20, -gh * 0.5 + t * 0.45, cz), Vector3(gw * 0.20, t * 0.90, d), C_SIGN_RED)
	batch.box(Vector3(gw * 0.20, -gh * 0.5 + t * 0.45, cz), Vector3(gw * 0.20, t * 0.90, d), C_SIGN_RED)
	batch.box(Vector3(0.0, y_peak + t * 0.41, cz), Vector3(t * 0.96, t * 0.82, d), C_SIGN_RED)
	_slant_bar(batch, -gw * 0.30, -gw * 0.19, y_val, -gw * 0.5, -gw * 0.5 + t * 1.06, gh * 0.5, z0, z1, C_SIGN_RED, C_SIGN_RED_SIDE)
	_slant_bar(batch, -gw * 0.19, -gw * 0.10, y_val, -t * 0.48, 0.0, y_peak, z0, z1, C_SIGN_RED, C_SIGN_RED_SIDE)
	_slant_bar(batch, gw * 0.10, gw * 0.19, y_val, 0.0, t * 0.48, y_peak, z0, z1, C_SIGN_RED, C_SIGN_RED_SIDE)
	_slant_bar(batch, gw * 0.19, gw * 0.30, y_val, gw * 0.5 - t * 1.06, gw * 0.5, gh * 0.5, z0, z1, C_SIGN_RED, C_SIGN_RED_SIDE)
	batch.frame = saved


func _glyph_m(batch: RefCounted, center: Vector3, gw: float, gh: float, t: float, z0: float, z1: float, tilt_deg: float) -> void:
	var saved: Transform3D = batch.frame
	batch.frame = saved * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(tilt_deg)), center)
	var cz: float = (z0 + z1) * 0.5
	var d: float = z1 - z0
	var y_vbot: float = -gh * 0.22
	var y_vjoin: float = y_vbot + t * 0.86
	batch.box(Vector3(-gw * 0.5 + t * 0.5, 0.0, cz), Vector3(t, gh, d), C_SIGN_RED)
	batch.box(Vector3(gw * 0.5 - t * 0.5, 0.0, cz), Vector3(t, gh, d), C_SIGN_RED)
	batch.box(Vector3(0.0, y_vbot + t * 0.43, cz), Vector3(t * 1.04, t * 0.86, d), C_SIGN_RED)
	_slant_bar(batch, -t * 0.52, 0.0, y_vjoin, -gw * 0.5 + t, -gw * 0.5 + t * 1.92, gh * 0.5, z0, z1, C_SIGN_RED, C_SIGN_RED_SIDE)
	_slant_bar(batch, 0.0, t * 0.52, y_vjoin, gw * 0.5 - t * 1.92, gw * 0.5 - t, gh * 0.5, z0, z1, C_SIGN_RED, C_SIGN_RED_SIDE)
	batch.frame = saved


func _glyph_a(batch: RefCounted, center: Vector3, gw: float, gh: float, t: float, z0: float, z1: float, tilt_deg: float) -> void:
	var saved: Transform3D = batch.frame
	batch.frame = saved * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(tilt_deg)), center)
	var cz: float = (z0 + z1) * 0.5
	var d: float = z1 - z0
	var y_apex: float = gh * 0.5 - t * 0.86
	batch.box(Vector3(0.0, gh * 0.5 - t * 0.43, cz), Vector3(t * 1.44, t * 0.86, d), C_SIGN_RED)
	_slant_bar(batch, -gw * 0.5, -gw * 0.5 + t * 1.10, -gh * 0.5, -t * 0.72, 0.0, y_apex, z0, z1, C_SIGN_RED, C_SIGN_RED_SIDE)
	_slant_bar(batch, gw * 0.5 - t * 1.10, gw * 0.5, -gh * 0.5, 0.0, t * 0.72, y_apex, z0, z1, C_SIGN_RED, C_SIGN_RED_SIDE)
	batch.box(Vector3(0.0, -gh * 0.12, cz), Vector3(gw * 0.34, t * 0.80, d), C_SIGN_RED)
	batch.frame = saved


func _glyph_r(batch: RefCounted, center: Vector3, gw: float, gh: float, t: float, z0: float, z1: float, tilt_deg: float) -> void:
	var saved: Transform3D = batch.frame
	batch.frame = saved * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(tilt_deg)), center)
	var cz: float = (z0 + z1) * 0.5
	var d: float = z1 - z0
	var x_stem_r: float = -gw * 0.5 + t
	var bowl_r: float = gw * 0.44
	var top_w: float = bowl_r - x_stem_r
	var top_cx: float = x_stem_r + top_w * 0.5
	var y_mid0: float = -0.02
	var y_mid1: float = y_mid0 + t * 0.86
	var y_top0: float = gh * 0.5 - t * 0.88
	var cheek_h: float = y_top0 - y_mid1
	batch.box(Vector3(-gw * 0.5 + t * 0.5, 0.0, cz), Vector3(t, gh, d), C_SIGN_RED)
	batch.box(Vector3(top_cx, gh * 0.5 - t * 0.44, cz), Vector3(top_w, t * 0.88, d), C_SIGN_RED)
	batch.box(Vector3(top_cx, (y_mid0 + y_mid1) * 0.5, cz), Vector3(top_w, t * 0.86, d), C_SIGN_RED)
	batch.box(Vector3(gw * 0.5 - t * 0.52, y_mid1 + cheek_h * 0.5, cz), Vector3(t * 0.96, cheek_h, d), C_SIGN_RED)
	_slant_bar(batch, gw * 0.5 - t * 1.10, gw * 0.5, -gh * 0.5, 0.0, t * 1.04, y_mid0, z0, z1, C_SIGN_RED, C_SIGN_RED_SIDE)
	batch.frame = saved
