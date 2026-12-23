# Aluminum glazing frames the open shop wall. The lot owns the collision. The room owns the racks.
extends RefCounted

const Solids := preload("res://town/exteriors/solids.gd")
const Grammar := preload("res://town/exteriors/grammar.gd")

# Outlines are drawn flat and pushed out along +z. These turn that push another way.
const SIDE := Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0))      # to the right. The street is at the outline's left
const UP := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))        # up. The street is at its foot
const DOWN := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))
# Ink lies this far off its paper, and each colour of a picture this far off the one below.
const PRINT := 0.0014

# Warm ochre masonry & concrete base palette, toned to the lot's #ECAA46 side walls
const C_WALL: Color = Color("#EBAE4A")
const C_WALL_HI: Color = Color("#F3BE63")
const C_WALL_SHADE: Color = Color("#CE9630")
const C_WALL_INNER: Color = Color("#ADB2DA")
const C_PLINTH: Color = Color("#A8A9B8")
const C_PLINTH_TOP: Color = Color("#C2C3D1")
const C_INK: Color = Color("#1C1311")

# Silver storefront mullions & plate glass
const C_FRAME: Color = Color("#636977")
const C_FRAME_HI: Color = Color("#ABB4BC")
const C_GLASS: Color = Color("#9ACFE9")

# Earthy brick-red shingled mansard canopy: near-flat course tints as the show draws it
const C_MANSARD_A: Color = Color("#98492C")
const C_MANSARD_B: Color = Color("#A25130")
const C_MANSARD_C: Color = Color("#8E4227")
const C_MANSARD_SIDE: Color = Color("#7E3A22")
const C_MANSARD_BUTT: Color = Color("#5E2B1B")
const C_FASCIA: Color = Color("#6E2B1D")
const C_FASCIA_CAP: Color = Color("#B5563B")
const C_SOFFIT: Color = Color("#F2E5C6")
const C_SOFFIT_TRIM: Color = Color("#D9C59A")

# Lightbox sign: ivory acrylic face edge to edge, slim pale-blue cabinet returns,
# two kelly-green trim bars & hand-painted TV-red letters
const C_SIGN_CREAM: Color = Color("#F9F4E3")
const C_SIGN_COBALT: Color = Color("#2E5FC0")
const C_SIGN_COBALT_HI: Color = Color("#4479D6")
const C_SIGN_COBALT_DARK: Color = Color("#1C4190")
const C_SIGN_GREEN: Color = Color("#1E8E45")
const C_SIGN_RED: Color = Color("#BF2A1C")
const C_SIGN_RED_SIDE: Color = Color("#83170E")

# Subdued navy double public payphones, drain line & right display rack
const C_PHONE_BLUE: Color = Color("#35558C")
const C_PHONE_BLUE_HI: Color = Color("#46679E")
const C_PHONE_BLUE_DARK: Color = Color("#1E3357")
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
const C_SHELF: Color = Color("#D8D3C8")

# What the front is made of (docs/materials.md). Walls and shingles stay plain.
const MADE := {
	C_PLINTH: "concrete", C_PLINTH_TOP: "concrete",
	C_FRAME: "painted_metal", C_FRAME_HI: "steel", C_CHROME: "steel", C_STEEL_DARK: "painted_metal",
	C_FASCIA: "painted_wood", C_SOFFIT: "painted_wood", C_SOFFIT_TRIM: "painted_metal",
	C_SIGN_COBALT: "painted_metal", C_SIGN_COBALT_HI: "painted_metal", C_SIGN_COBALT_DARK: "painted_metal",
	# Letters and bars are matt. In gloss the sky bleaches them for everybody who stands below.
	C_SIGN_CREAM: "laminate", C_SIGN_GREEN: "dull_plastic", C_SIGN_RED: "dull_plastic", C_SIGN_RED_SIDE: "dull_plastic",
	C_DRAIN: "painted_metal", C_DRAIN_DARK: "iron", C_PAPER_CREAM: "plastic", C_INK: "dull_plastic",
}
# The sheets taped to the glass, with what is printed on them.
const MADE_POSTERS := {
	Color("aee47b"): "paper", Color("62445a"): "paper", Color("f68856"): "paper", Color("953223"): "paper",
	C_PAPER_WHITE: "paper", C_TAPE: "paper", C_SNACK_RED: "paper", C_SIGN_GREEN: "paper",
	C_SIGN_COBALT: "paper", C_INK: "paper", C_GLASS: "plastic",      # the suction cup
}
const MADE_RACK := {
	C_RACK_FRAME: "painted_metal", C_RACK_RED: "painted_metal", C_PAPER_YELLOW: "painted_metal",
	C_PAPER_WHITE: "paper", C_GLASS: "paper", C_SNACK_YELLOW: "paper", C_SNACK_ORANGE: "paper",
	C_PAPER_PINK: "paper", C_SNACK_GREEN: "paper", C_INK: "paper", C_SNACK_RED: "paper",
}
const MADE_PHONES := {
	C_PHONE_BLUE: "painted_metal", C_PHONE_BLUE_HI: "painted_metal", C_PHONE_BLUE_DARK: "painted_metal",
	C_CHROME: "steel", C_STEEL_DARK: "painted_metal", C_INK: "dull_plastic",
	C_PAPER_YELLOW: "paper", C_PAPER_WHITE: "plastic",      # the phone book, the lit plates
}
# The dark blue of the hood is plastic on the handset.
const MADE_HANDSET := {C_PHONE_BLUE_DARK: "dull_plastic", C_INK: "dull_plastic", C_CHROME: "chrome"}

# The case of the sign and the box of its big E: size, and the height of the middle
const SIGN := Vector2(6.76, 1.02)
const SIGN_Y := 3.56
const TAB := Vector2(1.22, 1.36)
const TAB_Y := 3.60
# Every letter has its own height and lean, so the row looks set by hand: x, y, width, height, stroke, degrees.
const LETTERS := [
	["K", -2.86, 0.006, 0.42, 0.55, 0.104, -3.4], ["W", -2.26, 0.035, 0.54, 0.52, 0.096, 2.6],
	["I", -1.78, 0.010, 0.1196, 0.545, 0.0, -2.2], ["K", -1.36, 0.033, 0.42, 0.53, 0.104, 3.1],
	["-", -0.88, 0.004, 0.23, 0.108, 0.0, -2.8], ["-", 0.85, 0.034, 0.23, 0.108, 0.0, 2.7],
	["M", 1.35, 0.008, 0.50, 0.55, 0.096, -2.9], ["A", 1.94, 0.035, 0.44, 0.52, 0.098, 2.4],
	["R", 2.48, 0.009, 0.41, 0.545, 0.100, -2.7], ["T", 2.95, 0.034, 0.40, 0.53, 0.104, 3.5],
]
const BIG_E := ["E", 0.0, 0.040, 0.68, 0.92, 0.148, 5.5]

var _sign: Solids      # drawn once, it hangs on three sides of the store


func build(shell: RefCounted, detail: RefCounted, lights: Node, w: float, h: float) -> void:
	var half_w: float = w * 0.5
	var door_half: float = 1.0
	var door_h: float = 2.30
	var glass_outer: float = 4.36
	var canopy_top: float = maxf(4.35, h + 0.85)

	shell.made = MADE
	detail.made = MADE
	_build_masonry_shell(shell, detail, half_w, h, glass_outer)
	_build_storefront_glazing(shell, detail, lights, door_half, door_h, glass_outer)
	_build_window_interiors(detail, door_half, glass_outer)
	# This roof starts below the top of the wall, and the snow has to know that it is one.
	var top: float = shell.eave
	shell.eave = shell.frame.origin.y + 2.7
	detail.eave = shell.eave
	_build_mansard_canopy(shell, detail, half_w, h, canopy_top, lights)
	_build_lightbox_sign(shell, detail, lights)
	_side_roofs(shell,detail,lights,half_w)
	shell.eave = top
	detail.eave = top
	_build_left_drain_line(shell, detail, half_w)
	_build_right_rack(shell, detail, glass_outer, half_w)
	_build_double_payphones(shell, detail, glass_outer, half_w, lights)
	# The next building of the block draws into the same two batches.
	shell.made = {}
	detail.made = {}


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

	# Subtle warm stucco mid-height reveal band & the open joints of the concrete plinth (detail).
	# Both ends of the band run 1 cm into the pilasters.
	var mid_band_w: float = maxf(0.40, wing_w - pil_w - 0.12)
	detail.box(Vector3(-glass_outer - 0.13 - mid_band_w * 0.5, 0.92, 0.025), Vector3(mid_band_w, 0.028, 0.010), C_WALL_SHADE)
	detail.box(Vector3(glass_outer + 0.13 + mid_band_w * 0.5, 0.92, 0.025), Vector3(mid_band_w, 0.028, 0.010), C_WALL_SHADE)
	for side: float in [-1.0, 1.0]:
		detail.panel(side * (half_w - wing_w * 0.48), 0.065, 0.038, 0.007, 0.130, C_PLINTH.darkened(0.45))


# Builds the floor-to-ceiling black-framed plate glass wings on both sides of the open doors,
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
	var frame_z1: float = 0.102
	var frame_d: float = frame_z1 - frame_z0
	var frame_cz: float = (frame_z0 + frame_z1) * 0.5
	var transom_bar_y0: float = door_h + 0.005
	var transom_bar_y1: float = 2.373
	var post_w: float = 0.080
	var mul_w: float = 0.062

	# Doorway main vertical jamb posts strictly outside x = -1.0 .. +1.0
	var full_frame_h: float = transom_bar_y0
	shell.box(Vector3(-door_half - post_w * 0.5, full_frame_h * 0.5, frame_cz), Vector3(post_w - .008, full_frame_h, frame_d), C_FRAME)
	shell.box(Vector3(door_half + post_w * 0.5, full_frame_h * 0.5, frame_cz), Vector3(post_w - .008, full_frame_h, frame_d), C_FRAME)
	# Front anodized bevel catchlight on doorway jambs
	detail.box(Vector3(-door_half - post_w * 0.5, full_frame_h * 0.5, frame_z1 + 0.005), Vector3(post_w - 0.022, full_frame_h - 0.02, 0.010), C_FRAME_HI)
	detail.box(Vector3(door_half + post_w * 0.5, full_frame_h * 0.5, frame_z1 + 0.005), Vector3(post_w - 0.022, full_frame_h - 0.02, 0.010), C_FRAME_HI)

	# Outer storefront end jambs at +-glass_outer
	shell.box(Vector3(-glass_outer + post_w * 0.5, full_frame_h * 0.5, frame_cz), Vector3(post_w - .008, full_frame_h, frame_d), C_FRAME)
	shell.box(Vector3(glass_outer - post_w * 0.5, full_frame_h * 0.5, frame_cz), Vector3(post_w - .008, full_frame_h, frame_d), C_FRAME)

	# Continuous horizontal transom division bar (y = 2.30 .. 2.38, strictly >= 2.30 over open doorway)
	var span_total: float = glass_outer * 2.0
	shell.box(Vector3(0.0, (transom_bar_y0 + transom_bar_y1) * 0.5, frame_cz), Vector3(span_total, transom_bar_y1 - transom_bar_y0, frame_d), C_FRAME)
	detail.box(Vector3(0.0, (transom_bar_y0 + transom_bar_y1) * 0.5, frame_z1 + 0.005), Vector3(span_total - 0.04, 0.042, 0.008), C_FRAME_HI)

	# Top storefront header rail under mansard soffit (y = 2.635 .. 2.665)
	shell.box(Vector3(0.0, 2.647, frame_cz), Vector3(span_total, 0.04, frame_d), C_FRAME)

	# Automatic-door motion radar sensor mounted on header bar above open doorway (y = 2.31 .. 2.37 > 2.30)
	var sensor := Solids.new()
	sensor.made = MADE
	_slab(sensor, Vector3(0.0, 2.342, frame_z1), Vector2(0.42, 0.056), 0.048, 0.026, 0.016, C_STEEL_DARK, 5)
	_slab(sensor, Vector3(0.0, 2.342, frame_z1 + 0.046), Vector2(0.28, 0.022), 0.006, 0.0105, 0.004, C_INK, 4)
	sensor.stamp(detail)

	# Center vertical mullion dividing the slim glazed transom above the doorway (y = 2.38 .. 2.635)
	var tr_h: float = 2.635 - transom_bar_y1
	var tr_cy: float = transom_bar_y1 + tr_h * 0.5
	shell.box(Vector3(0.0, tr_cy, frame_cz), Vector3(mul_w, tr_h, frame_d), C_FRAME)

	# One room opening behind eight lights, from the outer jamb to its opposite.
	# Keep the glass inside the frame depth and clear of the radar sensor.
	var door_tr_w: float = door_half - mul_w * 0.5
	for edge in [-1, 1]:
		for x: float in [door_half + 0.04, glass_outer - 0.04]:
			shell.box(Vector3(x * edge, tr_cy, frame_cz), Vector3(post_w + .014, tr_h, frame_d), C_FRAME)
	var door_tr_lx: float = -(mul_w * 0.5 + door_tr_w * 0.5)
	var door_tr_rx: float = mul_w * 0.5 + door_tr_w * 0.5
	if lights != null:
		lights.clear(shell.frame, door_tr_lx, tr_cy, door_tr_w, tr_h, -.035)
		lights.clear(shell.frame, door_tr_rx, tr_cy, door_tr_w, tr_h, -.035)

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

		if lights != null:
			lights.clear(shell.frame, bay_cx, 1.195, clear_wing_w, 2.21, .040)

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

		# The lot already provides the lower panes.
		for p_idx: int in range(3):
			var p_dist: float = inner_edge + pane_w * (float(p_idx) + 0.5) + mul_w * float(p_idx)
			var px: float = s * p_dist
			if lights != null:
				lights.clear(shell.frame, px, tr_cy, pane_w, tr_h, -.035)


func _build_window_interiors(detail: RefCounted, door_half: float, glass_outer: float) -> void:
	var post_w: float = 0.080
	var mul_w: float = 0.062
	var inner_edge: float = door_half + post_w
	var outer_edge: float = glass_outer - post_w
	var clear_wing_w: float = outer_edge - inner_edge
	var pane_w: float = (clear_wing_w - 2.0 * mul_w) / 3.0

	var p0: float = inner_edge + pane_w * 0.5
	var p1: float = inner_edge + pane_w * 1.5 + mul_w
	# The broad single sheets on the glass are the two street colour accents.
	_build_crooked_poster(detail,Vector3(-p1,1.49,.046),Vector2(.752,1.03),6.0,
			Color("aee47b"),Color("62445a"),"KWIK SALE","99c")
	_build_hours_sign(detail,Vector3(p0-.216,1.244,.046),-1.8)
	_build_crooked_poster(detail,Vector3(p0+.135,1.874,.046),Vector2(.597,.633),-8.7,
			Color("f68856"),Color("953223"),"SPECIAL","2 FOR 1")


# A sheet of paper on the outside of the glass. Tape holds its upper corners, and one lower corner curls up.
# The glass is 6 mm behind the paper, so the three layers of print on its back stay within 4.2 mm of it.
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
	var b := Solids.new()
	b.made = MADE_POSTERS
	var front := Transform3D(Basis(Vector3.BACK, deg_to_rad(tilt_deg)), at)
	b.frame = front
	_sheet(b, sz, -sz.y * 0.39, paper_col)
	_upright(b, 0)
	# Printed on both sides: shoppers see the back through the glass.
	for turn: float in [PI, 0.0]:
		b.frame = front.rotated_local(Vector3.UP, turn)
		b.panel(0.0, sz.y * 0.31, PRINT, sz.x - 0.04, sz.y * 0.24, accent_col)
		b.panel(0.0, sz.y * 0.17, PRINT, sz.x - 0.04, sz.y * 0.013, accent_col)
		b.lettering(headline, Vector3(0.0, sz.y * 0.31, PRINT * 2.0), sz.x * 0.76, sz.y * 0.16, C_PAPER_WHITE)
		if headline == "SPECIAL":
			_print_donuts(b, Vector2(0.0, sz.y * 0.052), sz.y * 0.092, accent_col, paper_col)
		else:
			_print_cup(b, Vector2(0.0, sz.y * 0.050), sz.y * 0.190, accent_col)
		var price := Vector2(0.0, -sz.y * 0.22)
		var burst := Vector2(sz.x * 0.44, sz.y * 0.165)
		_ink(b, _spot(price + Vector2(0.010, -0.010), burst, 36, 0.87), PRINT, accent_col)
		_ink(b, _spot(price, burst, 36, 0.87), PRINT * 2.0, C_PAPER_WHITE)
		b.lettering(subline, Vector3(price.x, price.y, PRINT * 3.0), sz.x * 0.60, sz.y * 0.17, accent_col)
	for side: float in [-1.0, 1.0]:
		b.frame = front * Transform3D(Basis(Vector3.BACK, -side * 0.72),
				Vector3(side * (sz.x * 0.5 - 0.010), sz.y * 0.5 - 0.010, 0.0))
		b.box(Vector3.ZERO, Vector3(0.105, 0.027, 0.0052), C_TAPE)
	b.stamp(detail)


# Thin paper, flat down to this height. Below it the sheet curls towards the street, most at its right corner.
static func _sheet(b: Solids, size: Vector2, flat: float, tint: Color) -> void:
	var half := size * 0.5
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for k in 10:
		var y := lerpf(-half.y, flat, clampf((k - 1) / 6.0, 0.0, 1.0)) if k < 8 else half.y
		var bend := pow(maxf(flat - y, 0.0) / (flat + half.y), 2.0)
		var thick := 0.0 if k in [0, 9] else 0.0007
		var wide := 0.0 if k in [0, 9] else half.x
		var ring := PackedVector3Array()
		for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)]:
			var curl := bend * (flat + half.y) * (0.40 if corner.x > 0.0 else 0.11)
			var p := Vector3(corner.x * wide, y, corner.y * thick + curl)
			ring.push_back(p)
			ring.push_back(p)
		if k in [0, 9]:
			ring.fill((ring[0] + ring[4]) * 0.5)
		rings.push_back(ring)
		tints.push_back(tint)
	b.skin(rings, tints)


# A paper cup with a lid and a straw.
static func _print_cup(b: Solids, at: Vector2, tall: float, tint: Color) -> void:
	var s := tall / 0.21
	_ink(b, PackedVector2Array([at + Vector2(0.012, 0.03) * s, at + Vector2(0.024, 0.03) * s, at + Vector2(0.052, 0.112) * s,
			at + Vector2(0.040, 0.112) * s]), PRINT, tint)
	_ink(b, PackedVector2Array([at + Vector2(-0.046, -0.098) * s, at + Vector2(0.046, -0.098) * s, at + Vector2(0.063, 0.052) * s,
			at + Vector2(-0.063, 0.052) * s]), PRINT, tint)
	_ink(b, PackedVector2Array([at + Vector2(-0.053, -0.045) * s, at + Vector2(0.053, -0.045) * s, at + Vector2(0.0585, 0.010) * s,
			at + Vector2(-0.0585, 0.010) * s]), PRINT * 2.0, C_PAPER_WHITE)
	_ink(b, _slid(at + Vector2(0.0, 0.062) * s, Vector2(0.146, 0.022) * s, 0.009 * s), PRINT * 2.0, C_PAPER_WHITE)
	for side: float in [-1.0, 1.0]:
		_ink(b, _spot(at + Vector2(side * 0.150, 0.020 * side) * s, Vector2.ONE * 0.034 * s, 8, 0.36), PRINT, C_PAPER_WHITE)


# Two iced donuts side by side.
static func _print_donuts(b: Solids, at: Vector2, r: float, tint: Color, paper: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var hub := at + Vector2(side * r * 1.3, side * r * 0.08)
		_ink(b, _spot(hub, Vector2.ONE * r, 24), PRINT, tint)
		_ink(b, _spot(hub, Vector2.ONE * r * 0.86, 24, 0.93), PRINT * 2.0, C_PAPER_WHITE)
		_ink(b, _spot(hub, Vector2.ONE * r * 0.30, 16), PRINT * 3.0, paper)
		for i in 7:
			var out := Vector2.from_angle(TAU * i / 7.0 + side)
			var half := Vector2(0.115, 0.036) * r
			_ink(b, _tilted(PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]), i * 2.4, hub + out * r * 0.58),
					PRINT * 3.0, tint)


# A stiff card that hangs from a suction cup by two strings.
func _build_hours_sign(detail: RefCounted, at: Vector3, tilt_deg: float) -> void:
	var b := Solids.new()
	b.made = MADE_POSTERS
	var front := Transform3D(Basis(Vector3.BACK, deg_to_rad(tilt_deg)), at)
	b.frame = front.translated_local(Vector3(0.0, 0.0, -0.0030))
	_press(b, Solids.plate(Vector2(0.34, 0.44), 0.024, 6), 0.0036, 0.0012, C_PAPER_WHITE, true)
	b.frame = front
	_ink(b, _slid(Vector2(0.0, 0.135), Vector2(0.310, 0.110), 0.012, 5), PRINT, C_SNACK_RED)
	_ink(b, _slid(Vector2(0.0, 0.025), Vector2(0.310, 0.075), 0.012, 5), PRINT, C_SIGN_GREEN)
	b.lettering("OPEN", Vector3(0.0, 0.135, PRINT * 2.0), 0.24, 0.072, C_PAPER_WHITE)
	b.lettering("24 HRS", Vector3(0.0, 0.025, PRINT * 2.0), 0.26, 0.050, C_PAPER_YELLOW)
	# The days and their hours
	for r: int in range(4):
		var ry: float = -0.055 - float(r) * 0.038
		_ink(b, _slid(Vector2(-0.065, ry), Vector2(0.11, 0.014), 0.0069), PRINT, C_INK)
		_ink(b, _slid(Vector2(0.070, ry), Vector2(0.10, 0.014), 0.0069), PRINT, C_SIGN_COBALT)
	for side: float in [-1.0, 1.0]:
		b.rod(Vector3(0.0, 0.297, 0.0040), Vector3(side * 0.128, 0.200, 0.0), 0.0016, C_TAPE)
		_ink(b, _spot(Vector2(side * 0.128, 0.200), Vector2.ONE * 0.0055, 10), PRINT, C_INK)
	b.turn(Vector3(0.0, 0.297, -0.0050), Vector3.BACK, [C_GLASS, Vector2.ZERO, Vector2(0.022, 0.0), Vector2(0.0215, 0.0015),
			Vector2(0.013, 0.005), Vector2(0.007, 0.0075), Vector2(0.007, 0.0115), Vector2(0.009, 0.0125), Vector2(0.009, 0.0155), Vector2(0.0, 0.016)], 16)
	b.stamp(detail)


# Builds the chunky reddish-brown slanting shingled mansard canopy with 7 stepped 3D horizontal courses
# rising above the roof to 4.35 m, complete with recessed paneled soffit, fascia apron, and closed back/sides.
func _build_mansard_canopy(
	shell: RefCounted,
	detail: RefCounted,
	half_w: float,
	h: float,
	canopy_top: float,
	lights: Node
) -> void:
	var over_x: float = half_w + 0.11
	var z_back: float = -0.090
	var z_eave: float = 0.960
	var z_ridge: float = 0.260
	var y_soffit: float = 2.660
	var y_slope_bot: float = 2.750
	var y_slope_top: float = canopy_top - 0.050

	# Paneled canopy soffit ceiling (y = 2.66 .. 2.75, z = 0.02 .. 0.90) & perimeter fascia beam
	shell.box(Vector3(0.0, 2.685, 0.455), Vector3(over_x * 2.0 - 0.14, 0.050, 0.870), C_SOFFIT)
	# Front eave fascia beam (y = 2.61 .. 2.75, z = 0.89 .. 0.96)
	shell.box(Vector3(0.0, 2.680, 0.925), Vector3(over_x * 2.0, 0.140, 0.070), C_FASCIA)
	# Left and right fascia return beams closing the soffit ends back to z_back
	var side_beam_d: float = z_eave - 0.07 - z_back
	var side_beam_cz: float = (z_eave - 0.07 + z_back) * 0.5
	shell.box(Vector3(-over_x + 0.035, 2.680, side_beam_cz), Vector3(0.070, 0.140, side_beam_d), C_FASCIA)
	shell.box(Vector3(over_x - 0.035, 2.680, side_beam_cz), Vector3(0.070, 0.140, side_beam_d), C_FASCIA)
	# Rear soffit ledger against wall (y = 2.65 .. 2.75, z = -0.09 .. 0.02)
	shell.box(Vector3(0.0, 2.700, -0.035), Vector3(over_x * 2.0 - 0.14, 0.100, 0.110), C_FASCIA)

	# 4 fluorescent light fixtures over the entrance & glass walk. The lenses burn at night.
	var fixture := Solids.new()
	fixture.made = MADE
	fixture.frame = Transform3D(DOWN, Vector3.ZERO)
	_press(fixture, Solids.plate(Vector2(1.18, 0.22), 0.030, 4), 0.022, 0.008, C_SOFFIT_TRIM)
	_slab(fixture, Vector3(0.0, 0.0, 0.020), Vector2(1.06, 0.14), 0.016, 0.040, 0.012, C_PAPER_CREAM, 5)
	for l_idx: int in range(4):
		var lx: float = (float(l_idx) - 1.5) * 3.10
		fixture.stamp(detail, Transform3D(Basis.IDENTITY, Vector3(lx, y_soffit, 0.48)))
		if lights != null:
			var glow := y_soffit - 0.0385
			lights.highlight(shell.frame, Vector3(lx - 0.50, glow, 0.425), Vector3(lx + 0.50, glow, 0.425),
					Vector3(lx + 0.50, glow, 0.535), Vector3(lx - 0.50, glow, 0.535), C_PAPER_CREAM)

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
	var step_kick: float = 0.020
	var prev_z_top: float = z_eave

	for c_idx: int in range(courses):
		var t0: float = float(c_idx) / float(courses)
		var t1: float = float(c_idx + 1) / float(courses)
		var y0: float = lerpf(y_slope_bot, y_slope_top, t0)
		var y1: float = lerpf(y_slope_bot, y_slope_top, t1)
		var z0_base: float = lerpf(z_eave, z_ridge, t0)
		var z1_top: float = lerpf(z_eave, z_ridge, t1)
		var z0_butt: float = z0_base + step_kick
		# Hipped ends: each course pulls in toward the ridge like the show's corner slopes
		var x_bot: float = lerpf(over_x + 0.02, half_w - 0.30, t0)
		var x_top: float = lerpf(over_x + 0.02, half_w - 0.30, t1)
		var tint_front: Color = course_tints[c_idx]
		# End cheeks stay the roof's own brown, only a step darker than the lit front
		var tint_side: Color = tint_front.darkened(0.16)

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
		shell.face(f_br, b_br, b_tr, tint_side, f_tr)
		shell.face(b_bl, f_bl, f_tl, tint_side, b_tl)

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

		# Small spaced shingle joint dashes oriented parallel to course slope (detail)
		var dy_c: float = y1 - y0
		var dz_c: float = z1_top - z0_butt
		var slope_len: float = sqrt(dy_c * dy_c + dz_c * dz_c)
		# Tilt around +X so local +Y aligns with (0, dy_c, dz_c) and local +Z points outward normal (0, -dz_c, dy_c)
		var pitch_rad: float = atan2(-dz_c, dy_c)
		var saved_d: Transform3D = detail.frame
		var mid_y: float = (y0 + y1) * 0.5
		var mid_z: float = (z0_butt + z1_top) * 0.5
		detail.frame = saved_d * Transform3D(Basis(Vector3(1.0, 0.0, 0.0), -pitch_rad), Vector3(0.0, mid_y, mid_z))
		var stagger: float = 0.25 if (c_idx % 2 == 1) else 0.0
		var dash_step: float = 0.68
		var half_span_tabs: float = x_top - 0.30
		var tab_x: float = -half_span_tabs + stagger
		var tab_i: int = 0
		while tab_x <= half_span_tabs:
			# Skip behind the central lightbox cabinet zone (x in -3.46..3.46, courses 1..5) to save triangles
			var in_sign: bool = (absf(tab_x) < 3.46) and (c_idx >= 1 and c_idx <= 5)
			# Drop every fourth dash so the scatter reads hand-drawn, never a mortar grid
			if not in_sign and (tab_i * 5 + c_idx) % 4 != 1:
				# Short spaced shingle joint dash flush on slope, >= 0.008 m proud
				var dash_len: float = slope_len * (0.20 + 0.06 * float((tab_i * 3 + c_idx) % 3))
				var dash_y: float = -slope_len * 0.5 + dash_len * 0.5 \
						+ slope_len * (0.08 + 0.12 * float((tab_i + 2 * c_idx) % 3))
				detail.box(Vector3(tab_x, dash_y, 0.0045), Vector3(0.017, dash_len, 0.011), C_MANSARD_BUTT)
			tab_x += dash_step
			tab_i += 1
		detail.frame = saved_d

	# Chunky top mansard ridge coping cap peaking at canopy_top = 4.35 m (y = 4.30 .. 4.35, z = -0.10 .. +0.32)
	var cap_h: float = canopy_top - y_slope_top
	var cap_cy: float = y_slope_top + cap_h * 0.5
	# The coping follows the hipped top course (half_w - 0.30) with a short overhang
	var cap_w: float = (half_w - 0.21) * 2.0
	shell.box(Vector3(0.0, cap_cy, 0.110), Vector3(cap_w, cap_h, 0.420), C_FASCIA)
	detail.box(Vector3(0.0, canopy_top + 0.005, 0.110), Vector3(cap_w - 0.02, 0.010, 0.390), C_FASCIA_CAP)

	# Rear parapet flashing trim where the mansard meets the h+0.50 (4.00 m) main roof
	var roof_y: float = h + 0.50
	if roof_y < canopy_top - 0.10:
		# Stay inside the hipped parapet width at this height so no trim end floats free
		detail.box(Vector3(0.0, roof_y + 0.03, z_back - 0.012), Vector3((half_w - 0.32) * 2.0, 0.060, 0.024), C_FASCIA)


# The lightbox, once in front and once over each side wall.
func _build_lightbox_sign(shell: RefCounted, detail: RefCounted, lights: Node) -> void:
	if _sign == null:
		_sign = _draw_sign()
	_sign.stamp(shell)
	# Flashing on top, where snow settles, and a drip edge below
	for side: float in [-1.0, 1.0]:
		detail.box(Vector3(side * 1.980, SIGN_Y + SIGN.y * 0.5 + 0.009, 0.660), Vector3(2.840, 0.018, 0.760), C_SIGN_COBALT_HI)
		detail.box(Vector3(side * 1.980, SIGN_Y - SIGN.y * 0.5 - 0.009, 0.660), Vector3(2.830, 0.018, 0.760), C_SIGN_COBALT_DARK)
	detail.box(Vector3(0.0, TAB_Y + TAB.y * 0.5 + 0.009, 0.669), Vector3(TAB.x + 0.04, 0.018, 0.778), C_SIGN_COBALT_HI)
	# At night the acrylic is lit from behind, right up to its frame. The letters stay dark.
	if lights != null:
		lights.signboard(shell.frame, "KWIK-E-MART", 0.0, SIGN_Y, SIGN.x + 0.026, SIGN.y + 0.026, C_SIGN_CREAM, C_SIGN_RED, 0.999)
		lights.signboard(shell.frame, "E", 0.0, TAB_Y, TAB.x - 0.104, TAB.y - 0.104, C_SIGN_CREAM, C_SIGN_RED, 1.0245)


# A steel case with a lip all round, the acrylic set back behind it, and hand-cut letters that lean each their own
# way. The box of the big E stands out in the middle.
func _draw_sign() -> Solids:
	var b := Solids.new()
	b.made = MADE
	var tip := Solids.plate(Vector2.ZERO, 0.0)
	# Each half of the case ends inside the box of the E.
	var half := Vector2(2.82, SIGN.y)
	for side: float in [-1.0, 1.0]:
		b.frame = Transform3D(Basis.IDENTITY, Vector3(side * (SIGN.x - half.x) * 0.5, SIGN_Y, 0.0))
		_loft(b, [C_SIGN_COBALT, [_rim(half, 0.0, 0.022), 0.280], [_rim(half, 0.0, 0.022), 1.022], [_rim(half, 0.0035, 0.0185), 1.0305],
				[_rim(half, 0.012, 0.011), 1.034], [_rim(half, 0.030, 0.009), 1.034], [_rim(half, 0.0335, 0.008), 1.0325],
				[_rim(half, 0.035, 0.0075), 1.029], [_rim(half, 0.035, 0.0075), 1.008], C_SIGN_CREAM, [tip, 1.008]])
		b.frame = Transform3D(Basis.IDENTITY, Vector3(0.0, SIGN_Y, 0.0))
		for up: float in [-1.0, 1.0]:
			_slab(b, Vector3(side * 1.9825, up * 0.424, 1.006), Vector2(2.685, 0.085), 0.023, 0.010, 0.006, C_SIGN_GREEN)
		for x: float in [0.80, 1.65, 2.50, 3.30]:
			for up: float in [-1.0, 1.0]:
				_stud(b, Vector3(side * x, up * 0.4925, 1.0335), Vector3.BACK, 0.0085, C_SIGN_COBALT_HI)
		# The lamps are changed through a hatch at the end of the case.
		b.frame = Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(side * SIGN.x * 0.5, SIGN_Y + 0.06, 0.885))
		_slab(b, Vector3(0.0, 0.0, -0.002), Vector2(0.22, 0.62), 0.010, 0.030, 0.005, C_SIGN_COBALT, 4)
		for corner: Vector2 in [Vector2(-0.085, -0.285), Vector2(0.085, -0.285), Vector2(0.085, 0.285), Vector2(-0.085, 0.285)]:
			_stud(b, Vector3(corner.x, corner.y, 0.007), Vector3.BACK, 0.009, C_SIGN_COBALT_HI)
		b.frame = Transform3D(Basis.IDENTITY, Vector3(0.0, SIGN_Y, 0.0))
	for letter: Array in LETTERS:
		_letter(b, letter, 1.006, 1.052, 0.008)

	b.frame = Transform3D(Basis.IDENTITY, Vector3(0.0, TAB_Y, 0.0))
	_loft(b, [C_SIGN_COBALT, [_rim(TAB, 0.0, 0.026), 0.280], [_rim(TAB, 0.0, 0.026), 1.040], [_rim(TAB, 0.0035, 0.0225), 1.0485],
			[_rim(TAB, 0.012, 0.015), 1.052], [_rim(TAB, 0.035, 0.012), 1.052], [_rim(TAB, 0.0385, 0.011), 1.0505],
			[_rim(TAB, 0.040, 0.010), 1.046], C_SIGN_GREEN, [_rim(TAB, 0.095, 0.012), 1.046], [_rim(TAB, 0.0985, 0.011), 1.0445],
			[_rim(TAB, 0.100, 0.010), 1.041], [_rim(TAB, 0.100, 0.010), 1.034], C_SIGN_CREAM, [tip, 1.034]])
	for x: float in [-0.59, 0.59]:
		for y: float in [-0.66, 0.0, 0.66]:
			_stud(b, Vector3(x, y, 1.0515), Vector3.BACK, 0.0085, C_SIGN_COBALT_HI)
	_letter(b, BIG_E, 1.032, 1.084, 0.011)
	return b


static func _rim(size: Vector2, by: float, radius: float) -> PackedVector2Array:
	return Solids.plate(size - Vector2.ONE * 2.0 * by, radius)


# One letter: [which, x, y, width, height, stroke, lean in degrees]. Its back is buried in the acrylic.
func _letter(b: Solids, letter: Array, back: float, front: float, soft: float) -> void:
	var saved := b.frame
	b.frame = saved * Transform3D(Basis(Vector3.BACK, deg_to_rad(letter[6])), Vector3(letter[1], letter[2], 0.0))
	var lines: Array[PackedVector2Array] = []
	for numbers: Array in _cut(letter[0], letter[3], letter[4], letter[5]):
		var corners := []
		for i in range(0, numbers.size(), 2):
			corners.push_back(Vector2(numbers[i], numbers[i + 1]))
		var outline := _shape(corners, [0.0])
		var layers: Array = [C_SIGN_RED_SIDE, [outline, back]]
		for turn in _turns(soft):
			layers.push_back([_inset(outline, turn.x), front - turn.y])
			layers.push_back(C_SIGN_RED)
		_loft(b, layers)
		# The cut edge rolls over into the flat front without a line.
		for i in range(b._normals.size() - outline.size(), b._normals.size()):
			b._normals[i] = b.frame.basis.z
		lines.push_back(_inset(outline, soft - 0.0003))
	if lines.size() == 1:
		_ink(b, lines[0], front, C_SIGN_RED)
	else:
		# Divide the front through the hole, so that each half is one plain outline.
		for side: float in [-1.0, 1.0]:
			var half := PackedVector2Array([Vector2(0.01, -1.0), Vector2(side, -1.0), Vector2(side, 1.0), Vector2(0.01, 1.0)])
			for part in Geometry2D.intersect_polygons(lines[0], half):
				for piece in Geometry2D.clip_polygons(part, lines[1]):
					_ink(b, piece, front, C_SIGN_RED)
	b.frame = saved


# The corners of a letter as x, y, x, y, counterclockwise, and those of its hole the other way round.
static func _cut(letter: String, w: float, h: float, t: float) -> Array:
	var x := w * 0.5
	var y := h * 0.5
	match letter:
		"T":
			var stem := t * 0.54
			return [[-stem, -y, stem, -y, stem, y - t, x, y - t, x, y, -x, y, -x, y - t, -stem, y - t]]
		"E":
			var b := t - x
			var arm := b + (w - t) * 0.82
			var c := t * 0.46
			return [[-x, -y, x, -y, x, t - y, b, t - y, b, -c, arm, -c, arm, c, b, c, b, y - t, x, y - t, x, y, -x, y]]
		"K":
			var b := t - x
			var e := t * 0.25      # the arms meet the stem over this much, up and down
			var foot := x - t * 1.12
			var neck := b + (foot - b) * e / y
			return [[-x, -y, b, -y, b, -e, neck, -e, foot, -y, x, -y, b + t * 1.05, 0.0, x, y, foot, y, neck, e, b, e, b, y, -x, y]]
		"W":
			var v := t * 0.9 - y
			var p := h * 0.22 - t * 0.82
			var c := t * 0.48
			return [[-w * 0.3, -y, -w * 0.1, -y, -w * 0.1, v, 0.0, p, w * 0.1, v, w * 0.1, -y, w * 0.3, -y, w * 0.3, v, x, y,
					x - t * 1.06, y, w * 0.19, v, c, p, c, p + t * 0.82, -c, p + t * 0.82, -c, p, -w * 0.19, v,
					t * 1.06 - x, y, -x, y, -w * 0.3, v]]
		"M":
			var b := x - t
			var q := -h * 0.22
			var j := q + t * 0.86
			var c := t * 0.52
			var e := t * 0.5
			var neck := b - (b - c) * e / (y - j)
			return [[-x, -y, -b, -y, -b, y - e, -neck, y - e, -c, j, -c, q, c, q, c, j, neck, y - e, b, y - e, b, -y,
					x, -y, x, y, x - t * 1.92, y, 0.0, j, t * 1.92 - x, y, -x, y]]
		"A":
			var top := y - t * 0.86
			var foot := x - t * 1.1
			var low := -h * 0.12 - t * 0.4
			var bar := low + t * 0.8
			var c := t * 0.72
			var wide := foot * (top - low) / (top + y)
			var tight := foot * (top - bar) / (top + y)
			return [[-x, -y, -foot, -y, -wide, low, wide, low, foot, -y, x, -y, c, top, c, y, -c, y, -c, top],
					[-tight, bar, 0.0, top, tight, bar]]
		"R":
			var b := t - x
			var r := x - t * 0.04
			var waist := -0.02
			var low := waist + t * 0.86
			var top := y - t * 0.88
			return [[-x, -y, b, -y, b, waist, 0.0, waist, x - t * 1.1, -y, x, -y, t * 1.04, waist, r - 0.05, waist,
					r, waist + 0.05, r, y - 0.05, r - 0.05, y, -x, y],
					[b, low, b, top, -b - 0.02, top, -b, top - 0.02, -b, low + 0.02, -b - 0.02, low]]
	return [[-x, -y, x, -y, x, y, -x, y]]      # an I or a dash


# The roof water: a leader that bends out of the canopy into a head round the lot's own downpipe, and a second,
# thinner pipe that ends in a cast shoe on the pavement.
func _build_left_drain_line(shell: RefCounted, detail: RefCounted, half_w: float) -> void:
	var big := Solids.new()       # the bodies cast shadows
	var small := Solids.new()     # straps, sleeves and screws do not
	big.made = MADE
	small.made = MADE

	# exteriors.gd stands the round pipe here, with its straps (_drain). It runs up through the head.
	var x: float = -half_w + Grammar.FACE + 0.45
	big.frame = Transform3D(UP, Vector3(x, 0.0, 0.185))
	_loft(big, [C_DRAIN_DARK, [_square(0.122, 0.061), 2.400], [_square(0.148, 0.074), 2.400], [_square(0.152, 0.076), 2.404],
			[_square(0.152, 0.076), 2.426], [_square(0.144, 0.072), 2.432], C_DRAIN, [_square(0.140, 0.070), 2.446], [_square(0.204, 0.024), 2.530],
			[_square(0.204, 0.024), 2.612], C_DRAIN_DARK, [_square(0.216, 0.028), 2.616], [_square(0.224, 0.031), 2.624],
			[_square(0.224, 0.031), 2.642], [_square(0.216, 0.028), 2.650], [_square(0.200, 0.022), 2.652], [_square(0.122, 0.061), 2.652]])
	big.frame = Transform3D.IDENTITY

	var bend_at := Vector3(x, 2.566, 0.800)
	var into_head := Vector3(x, 2.548, 0.260)
	var leader := Solids.bend([Vector3(x, 2.668, 0.800), bend_at, into_head], 0.062, 0.2618)
	big.sweep(leader, [C_DRAIN, Vector2(0.033, 0.0), Vector2(0.033, Solids.length(leader))], 16)
	small.turn(Vector3(x, 2.664, 0.800), Vector3.DOWN, [C_DRAIN_DARK, Vector2(0.062, 0.0), Vector2(0.062, 0.006), Vector2(0.058, 0.010),
			Vector2(0.042, 0.011), Vector2(0.040, 0.021), Vector2(0.0335, 0.024)], 20)
	for i in 3:
		_stud(small, Vector3(x, 2.655, 0.800) + Vector3(0.0, 0.0, 0.050).rotated(Vector3.UP, TAU * (i + 0.5) / 3.0), Vector3.DOWN, 0.007, C_DRAIN_DARK)
	var along := bend_at.direction_to(into_head)
	for far: float in [0.078, 0.408]:
		small.turn(bend_at + along * far, along, _sleeve(0.033, 0.026), 16)
	# A strap from the ceiling carries the middle.
	var hang := bend_at + along * 0.250
	small.turn(hang - along * 0.010, along, _sleeve(0.033, 0.020), 16)
	for side: float in [-0.041, 0.041]:
		small.rod(hang + Vector3(side, 0.0, 0.0), Vector3(hang.x + side, 2.656, hang.z), 0.0050, C_DRAIN_DARK, 8)
		_stud(small, Vector3(hang.x + side * 1.55, 2.6535, hang.z), Vector3.DOWN, 0.007, C_DRAIN_DARK)
	small.frame = Transform3D(DOWN, Vector3(x, 2.662, hang.z))
	_press(small, Solids.plate(Vector2(0.158, 0.034), 0.016), 0.008, 0.002, C_DRAIN_DARK)
	small.frame = Transform3D.IDENTITY

	# The thin pipe on the left pier. It stands off the plinth and turns out over the pavement.
	var ax: float = -half_w + 0.88
	big.frame = Transform3D(UP, Vector3(ax, 0.0, 0.064))
	_loft(big, [C_DRAIN_DARK, [_square(0.036, 0.018), 2.412], [_square(0.072, 0.036), 2.412], [_square(0.072, 0.036), 2.436],
			[_square(0.064, 0.032), 2.440], C_DRAIN, [_square(0.064, 0.032), 2.450], [Solids.plate(Vector2(0.132, 0.084), 0.016, 5), 2.540],
			[Solids.plate(Vector2(0.132, 0.084), 0.016, 5), 2.618], C_DRAIN_DARK, [Solids.plate(Vector2(0.144, 0.090), 0.022, 5), 2.622],
			[Solids.plate(Vector2(0.150, 0.092), 0.025, 5), 2.630], [Solids.plate(Vector2(0.150, 0.092), 0.025, 5), 2.660]])
	big.frame = Transform3D.IDENTITY
	big.strut(Vector3(ax, 0.230, 0.058), Vector3(ax, 2.420, 0.058), 0.028, C_DRAIN, 16)
	for y: float in [0.62, 1.34, 2.06]:
		_slab(small, Vector3(ax, y, 0.018), Vector2(0.112, 0.030), 0.007, 0.014, 0.002, C_DRAIN_DARK)
		small.turn(Vector3(ax, y - 0.013, 0.058), Vector3.UP, _sleeve(0.028, 0.026), 16)
		for side: float in [-0.045, 0.045]:
			_stud(small, Vector3(ax + side, y, 0.0245), Vector3.BACK, 0.006, C_DRAIN_DARK)
	var shoe := Solids.bend([Vector3(ax, 0.252, 0.058), Vector3(ax, 0.137, 0.058), Vector3(ax, 0.1003, 0.1589)], 0.090, 0.2618)
	var run := Solids.length(shoe)
	big.sweep(shoe, [C_DRAIN_DARK, Vector2(0.0285, 0.0), Vector2(0.034, 0.0), Vector2(0.036, 0.003), Vector2(0.036, 0.020), Vector2(0.034, 0.024),
			Vector2(0.0315, 0.027), Vector2(0.0315, run - 0.022), Vector2(0.034, run - 0.010), Vector2(0.0365, run - 0.004), Vector2(0.037, run),
			Vector2(0.0355, run + 0.0025), Vector2(0.033, run + 0.001), C_INK, Vector2(0.0285, run - 0.006), Vector2(0.027, run - 0.036),
			Vector2(0.0, run - 0.036)], 16)
	big.stamp(shell)
	small.stamp(detail)


static func _square(size: float, radius: float) -> PackedVector2Array:
	return Solids.plate(Vector2.ONE * size, radius, 5)


# A ring round a pipe of radius r, as wide as this, with its edges rolled down to the pipe.
static func _sleeve(r: float, wide: float) -> Array:
	return [C_DRAIN_DARK, Vector2(r, 0.0), Vector2(r + 0.0045, 0.0008), Vector2(r + 0.0062, 0.004), Vector2(r + 0.0062, wide - 0.004),
			Vector2(r + 0.0045, wide - 0.0008), Vector2(r, wide)]


# A stand for periodicals between the shop window and the telephones: two bent tubes, three sloping trays with a red
# lip, and the NEWS sign on top. It stays within z < 0.245 m.
func _build_right_rack(shell: RefCounted, detail: RefCounted, glass_outer: float, half_w: float) -> void:
	var rack_cx: float = clampf(glass_outer + 0.48, glass_outer + 0.42, half_w - 1.95)
	var big := Solids.new()       # casts shadows
	var small := Solids.new()
	big.made = MADE_RACK
	small.made = MADE_RACK
	for x: float in [-0.324, 0.324]:
		big.rod(Vector3(x, 0.012, 0.042), Vector3(x, 1.160, 0.042), 0.011, C_RACK_FRAME, 10)
		var leg := Solids.bend([Vector3(x, 0.012, 0.206), Vector3(x, 1.030, 0.206), Vector3(x, 1.105, 0.044)], 0.070, 0.2618)
		big.pipe(leg, 0.011, 0.011, C_RACK_FRAME, 10)
		for z: float in [0.042, 0.206]:
			small.turn(Vector3(x, 0.0, z), Vector3.UP, [C_RACK_FRAME, Vector2(0.0145, 0.0), Vector2(0.0170, 0.004), Vector2(0.0170, 0.020),
					Vector2(0.0145, 0.026), Vector2(0.0108, 0.027)], 12)
	for z: float in [0.042, 0.206]:
		small.rod(Vector3(-0.324, 0.105, z), Vector3(0.324, 0.105, z), 0.007, C_RACK_FRAME, 8)

	var covers: Array[Color] = [C_PAPER_WHITE, C_GLASS, C_SNACK_YELLOW, C_SNACK_ORANGE, C_PAPER_PINK, C_SNACK_GREEN]
	for t_i: int in range(3):
		var ty: float = 0.26 + 0.32 * t_i
		var tray := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(14.0)), Vector3(0.0, ty, 0.1265))
		big.frame = tray
		big.edge = 0.002
		big.box(Vector3(0.0, -0.002, 0.003), Vector3(0.640, 0.008, 0.174), C_RACK_FRAME)
		big.edge = 0.0
		big.frame = tray * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.019, 0.088))
		_press(big, Solids.plate(Vector2(0.676, 0.054), 0.014, 4), 0.0125, 0.005, C_RACK_RED, true)
		for x: float in [-0.324, 0.324]:
			small.rod(Vector3(x, ty - 0.022, 0.206), Vector3(x, ty + 0.019, 0.042), 0.007, C_RACK_FRAME, 8)
		if t_i > 0:
			for up: float in [0.095, 0.180]:     # the magazines lean on these
				small.rod(Vector3(-0.324, ty + up, 0.056), Vector3(0.324, ty + up, 0.056), 0.0042, C_RACK_FRAME, 8)
		for col_i: int in range(3):
			var px: float = (float(col_i) - 1.0) * 0.195
			var cover: Color = covers[(t_i * 2 + col_i) % 6]
			small.frame = tray
			_slab(small, Vector3(px, 0.020, 0.0998), Vector2(0.052, 0.028), 0.0024, 0.005, 0.001, C_PAPER_WHITE, 2)
			small.panel(px, 0.020, 0.1022 + PRINT, 0.032, 0.005, C_SNACK_RED)
			small.frame = Transform3D.IDENTITY
			if t_i == 0:
				_draw_papers(big, small, tray * Transform3D(Basis.IDENTITY, Vector3(px, 0.0025, 0.004)), cover)
			else:
				_draw_magazine(big, small, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-30.0)), tray * Vector3(px, 0.003, 0.070)),
						cover, t_i * 3 + col_i - 3)

	big.frame = Transform3D.IDENTITY
	_slab(big, Vector3(0.0, 1.200, 0.020), Vector2(0.680, 0.130), 0.068, 0.028, 0.012, C_RACK_RED, 7)
	_slab(small, Vector3(0.0, 1.200, 0.086), Vector2(0.624, 0.092), 0.0045, 0.018, 0.002, C_PAPER_YELLOW, 6)
	small.lettering("NEWS", Vector3(0.0, 1.200, 0.0905 + PRINT), 0.52, 0.064, C_INK)
	var at := Transform3D(Basis.IDENTITY, Vector3(rack_cx, 0.0, 0.0))
	big.stamp(shell, at)
	small.stamp(detail, at)


# A pile of folded newspapers. The top one shows its headline, a picture and a few lines.
func _draw_papers(big: Solids, small: Solids, at: Transform3D, cover: Color) -> void:
	big.edge = 0.0040
	for i in 5:
		big.frame = at * Transform3D(Basis(Vector3.UP, [0.02, -0.03, 0.015, -0.01, 0.0][i]), Vector3([0.002, -0.002, 0.003, 0.0, 0.0][i], 0.0062 + 0.0126 * i, 0.0))
		big.box(Vector3.ZERO, Vector3(0.166, 0.0122, 0.142), cover if i % 2 == 0 else cover.darkened(0.08))
	big.edge = 0.0
	small.frame = at * Transform3D(UP, Vector3(0.0, 0.0627 + PRINT, 0.0))
	small.panel(0.0, 0.049, 0.0, 0.136, 0.022, C_INK)
	small.panel(-0.036, -0.003, 0.0, 0.064, 0.056, C_INK.lightened(0.45))
	for line in 5:
		small.panel(0.036, 0.022 - line * 0.0125, 0.0, 0.060, 0.0046, C_INK)
	small.frame = Transform3D.IDENTITY


# Three copies of a magazine, leaning back. The front one shows its cover: a red masthead and one large picture.
func _draw_magazine(big: Solids, small: Solids, at: Transform3D, cover: Color, art: int) -> void:
	var drawn := [big._normals.size(), small._normals.size()]
	for copy in 3:
		big.frame = at * Transform3D(Basis(Vector3.BACK, [0.0, 0.022, -0.030][copy]), Vector3([0.0, 0.004, -0.003][copy], 0.002 * copy, -0.0064 * copy))
		big.box(Vector3(0.0, 0.1175, 0.0), Vector3(0.162, 0.2325, 0.0048), C_PAPER_WHITE)
		big.box(Vector3(0.0, 0.1175, 0.0028), Vector3(0.165, 0.2350, 0.0010), cover)
	small.frame = at
	var z := 0.0033 + PRINT
	_ink(small, _slid(Vector2(0.0, 0.204), Vector2(0.148, 0.040), 0.006), z, C_SNACK_RED)
	small.panel(0.0, 0.030, z, 0.120, 0.007, C_INK)
	small.panel(0.0, 0.017, z, 0.080, 0.006, C_INK)
	var mid := Vector2(0.0, 0.110)
	match art:
		0:      # a planet and its ring
			_ink(small, _tilted(_spot(Vector2.ZERO, Vector2(0.070, 0.015), 24), 0.35, mid), z, C_PAPER_WHITE)
			_ink(small, _spot(mid, Vector2.ONE * 0.042, 32), z + PRINT, C_GLASS)
			_ink(small, _tilted(_spot(Vector2(0.0, -0.007), Vector2(0.044, 0.0055), 16), 0.35, mid), z + PRINT * 2.0, C_PAPER_WHITE)
		1:      # a bang
			_ink(small, _spot(mid, Vector2(0.070, 0.062), 24, 0.70), z, C_PAPER_WHITE)
			_ink(small, _spot(mid, Vector2(0.042, 0.037), 24, 0.70), z + PRINT, C_SNACK_RED)
		2:      # hills and a low sun
			_ink(small, _spot(mid + Vector2(0.034, 0.030), Vector2.ONE * 0.021, 28), z, C_SNACK_YELLOW)
			_ink(small, PackedVector2Array([mid + Vector2(-0.066, -0.045), mid + Vector2(0.034, -0.045), mid + Vector2(-0.016, 0.043)]), z, C_SNACK_GREEN)
			_ink(small, PackedVector2Array([mid + Vector2(-0.012, -0.045), mid + Vector2(0.066, -0.045), mid + Vector2(0.028, 0.012)]), z + PRINT, C_GLASS)
		3:      # a heart
			var heart := PackedVector2Array()
			for i in 44:
				var a := TAU * i / 44.0
				heart.push_back(mid + Vector2(16.0 * pow(sin(a), 3.0), 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) * 0.0033)
			_ink(small, heart, z, C_SNACK_RED)
		4:      # the sun
			_ink(small, _spot(mid, Vector2.ONE * 0.058, 24, 0.74), z, C_SNACK_YELLOW)
			_ink(small, _spot(mid, Vector2.ONE * 0.031, 32), z + PRINT, C_SNACK_ORANGE)
		_:      # a sailing boat
			_ink(small, PackedVector2Array([mid + Vector2(0.004, -0.020), mid + Vector2(0.054, -0.020), mid + Vector2(0.004, 0.056)]), z, C_SNACK_ORANGE)
			_ink(small, PackedVector2Array([mid + Vector2(-0.036, -0.020), mid + Vector2(-0.003, -0.020), mid + Vector2(-0.003, 0.040)]), z, C_SNACK_YELLOW)
			_ink(small, PackedVector2Array([mid + Vector2(-0.038, -0.050), mid + Vector2(0.040, -0.050), mid + Vector2(0.060, -0.027), mid + Vector2(-0.058, -0.027)]), z, C_GLASS)
	small.frame = Transform3D.IDENTITY
	_upright(big, drawn[0])
	_upright(small, drawn[1])


# Two telephones under one steel hood near x = 6.0 on the right wall. Everything stays within z < 0.27 m.
func _build_double_payphones(shell: RefCounted, detail: RefCounted, glass_outer: float, half_w: float, lights: Node) -> void:
	var at := Transform3D(Basis.IDENTITY, Vector3(clampf(6.00, glass_outer + 1.48, half_w - 0.87), 0.0, 0.0))
	var big := Solids.new()       # casts shadows
	var small := Solids.new()
	big.made = MADE_PHONES
	small.made = MADE_PHONES
	_draw_hood(big, small)
	big.stamp(shell, at)
	small.stamp(detail, at)
	big = Solids.new()
	small = Solids.new()
	big.made = MADE_PHONES
	small.made = MADE_PHONES
	_draw_phone(big, small)
	for x: float in [-0.30, 0.30]:
		var bay := at.translated(Vector3(x, 0.0, 0.0))
		big.stamp(shell, bay)
		small.stamp(detail, bay)
		if lights != null:
			# The plates and the lamps under the brow burn at night.
			lights.signboard(shell.frame, "PHONE", bay.origin.x, 1.93, 0.422, 0.152, C_PAPER_WHITE, C_PHONE_BLUE_DARK, 0.2416)
			var lamp := Rect2(bay.origin.x - 0.140, 0.112, 0.280, 0.046)
			lights.highlight(shell.frame, Vector3(lamp.position.x, 1.849, lamp.position.y), Vector3(lamp.end.x, 1.849, lamp.position.y),
					Vector3(lamp.end.x, 1.849, lamp.end.y), Vector3(lamp.position.x, 1.849, lamp.end.y), C_PAPER_CREAM)


# Folded sheet steel: two cheeks, a fin between the bays, a brow with the lit plates, and a shelf with a rolled edge.
# The middle of the hood is x = 0.
func _draw_hood(big: Solids, small: Solids) -> void:
	big.box(Vector3(0.0, 1.42, 0.028), Vector3(1.17, 0.94, 0.016), C_PHONE_BLUE_DARK)
	var cheek := _shape([Vector2(-0.246, 0.938), Vector2(-0.024, 0.938), Vector2(-0.024, 1.880), Vector2(-0.246, 1.880)], [0.045, 0.0, 0.0, 0.0])
	for x: float in [-0.61, 0.57]:
		big.frame = Transform3D(SIDE, Vector3(x, 0.0, 0.0))
		_press(big, cheek, 0.040, 0.012, C_PHONE_BLUE, true)
	big.frame = Transform3D(SIDE, Vector3(-0.018, 0.0, 0.0))
	_press(big, _shape([Vector2(-0.222, 0.970), Vector2(-0.034, 0.970), Vector2(-0.034, 1.870), Vector2(-0.222, 1.870)], [0.0]),
			0.036, 0.010, C_PHONE_BLUE_DARK, true)
	big.frame = Transform3D(SIDE, Vector3(-0.575, 0.0, 0.0))
	_press(big, _shape([Vector2(-0.226, 0.940), Vector2(-0.034, 0.940), Vector2(-0.034, 0.976), Vector2(-0.226, 0.976)],
			[0.0179, 0.0, 0.0, 0.0179]), 1.150, 0.0, C_CHROME.darkened(0.16), false, Vector3.BACK)
	big.frame = Transform3D(UP, Vector3(0.0, 1.860, 0.0))
	_press(big, _shape([Vector2(0.620, -0.250), Vector2(0.620, -0.020), Vector2(-0.620, -0.020), Vector2(-0.620, -0.250)],
			[0.036, 0.0, 0.0, 0.036]), 0.140, 0.010, C_PHONE_BLUE, true)
	big.frame = Transform3D(UP, Vector3(0.0, 1.996, 0.0))
	_press(big, _shape([Vector2(0.631, -0.259), Vector2(0.631, -0.020), Vector2(-0.631, -0.020), Vector2(-0.631, -0.259)],
			[0.045, 0.0, 0.0, 0.045]), 0.016, 0.006, C_PHONE_BLUE_HI, true)
	big.frame = Transform3D.IDENTITY

	for x: float in [-0.30, 0.30]:
		_slab(small, Vector3(x, 1.930, 0.246), Vector2(0.356, 0.086), 0.0095, 0.022, 0.004, C_CHROME, 4)
		_slab(small, Vector3(x, 1.930, 0.252), Vector2(0.330, 0.060), 0.0070, 0.013, 0.003, C_PAPER_WHITE, 4)
		small.lettering("PHONE", Vector3(x, 1.930, 0.259 + PRINT), 0.25, 0.040, C_PHONE_BLUE_DARK)
		# A pierced lining keeps the street out of the call.
		_slab(small, Vector3(x * 0.985, 1.772, 0.034), Vector2(0.500, 0.128), 0.009, 0.018, 0.004, C_PHONE_BLUE, 4)
		for row in 3:
			for i in 13 - row % 2:
				_ink(small, _spot(Vector2(x * 0.985 + (i - 6.0 + 0.5 * (row % 2)) * 0.0355, 1.772 + (row - 1) * 0.0355), Vector2.ONE * 0.0092, 10), 0.043 + PRINT, C_PHONE_BLUE_DARK)
		small.frame = Transform3D(DOWN, Vector3(x, 1.862, 0.135))
		_press(small, Solids.plate(Vector2(0.310, 0.066), 0.032, 5), 0.011, 0.006, C_PAPER_WHITE)
		small.frame = Transform3D.IDENTITY

	# The line comes down from the canopy in a steel conduit.
	small.strut(Vector3(0.44, 2.005, 0.044), Vector3(0.44, 2.664, 0.044), 0.016, C_CHROME, 14)
	small.frame = Transform3D(UP, Vector3(0.44, 2.010, 0.044))
	_press(small, _shape([Vector2(0.0, -0.027), Vector2(0.0234, -0.0135), Vector2(0.0234, 0.0135), Vector2(0.0, 0.027), Vector2(-0.0234, 0.0135), Vector2(-0.0234, -0.0135)], [0.0]),
			0.022, 0.004, C_CHROME)
	small.frame = Transform3D.IDENTITY
	small.turn(Vector3(0.44, 2.664, 0.044), Vector3.DOWN, [C_CHROME, Vector2(0.036, 0.0), Vector2(0.036, 0.004), Vector2(0.032, 0.008), Vector2(0.021, 0.010), Vector2(0.0162, 0.016)], 16)
	_slab(small, Vector3(0.44, 2.280, 0.018), Vector2(0.094, 0.026), 0.007, 0.012, 0.002, C_STEEL_DARK)
	small.turn(Vector3(0.44, 2.267, 0.044), Vector3.UP, [C_STEEL_DARK, Vector2(0.016, 0.0), Vector2(0.0195, 0.0006), Vector2(0.0205, 0.003), Vector2(0.0205, 0.023),
			Vector2(0.0195, 0.0254), Vector2(0.016, 0.026)], 14)
	for side: float in [-0.036, 0.036]:
		_stud(small, Vector3(0.44 + side, 2.280, 0.0245), Vector3.BACK, 0.006, C_CHROME)

	# The phone book lies in an open sleeve under the left shelf, its back to the street.
	small.edge = 0.002
	small.box(Vector3(-0.30, 0.8385, 0.122), Vector3(0.240, 0.007, 0.172), C_STEEL_DARK)
	for x: float in [-0.4165, -0.1835]:
		small.box(Vector3(x, 0.8890, 0.122), Vector3(0.007, 0.106, 0.172), C_STEEL_DARK)
	small.edge = 0.0
	small.rod(Vector3(-0.420, 0.8405, 0.208), Vector3(-0.180, 0.8405, 0.208), 0.0060, C_STEEL_DARK, 10)
	small.frame = Transform3D(SIDE, Vector3(-0.402, 0.0, 0.0))
	_press(small, _shape([Vector2(-0.213, 0.848), Vector2(-0.045, 0.848), Vector2(-0.045, 0.914), Vector2(-0.213, 0.914)], [0.016, 0.0, 0.0, 0.016]),
			0.204, 0.004, C_PAPER_YELLOW, true, Vector3.BACK)
	small.frame = Transform3D.IDENTITY
	_ink(small, _slid(Vector2(-0.300, 0.881), Vector2(0.120, 0.028), 0.005), 0.213 + PRINT, C_PAPER_WHITE)
	small.panel(-0.300, 0.886, 0.213 + PRINT * 2.0, 0.088, 0.0050, C_STEEL_DARK)
	small.panel(-0.300, 0.876, 0.213 + PRINT * 2.0, 0.056, 0.0044, C_STEEL_DARK)


# One telephone: a cast body with a brushed plate, the coin box behind its own door below, and the receiver on a fork
# at its left. The middle of the bay is x = 0.
func _draw_phone(big: Solids, small: Solids) -> void:
	const MID := 0.025
	_slab(big, Vector3(MID, 1.4100, 0.036), Vector2(0.210, 0.520), 0.100, 0.030, 0.016, C_STEEL_DARK, 4)
	_slab(big, Vector3(MID, 1.4825, 0.130), Vector2(0.186, 0.325), 0.018, 0.018, 0.005, C_CHROME.darkened(0.14), 4)
	_slab(big, Vector3(MID, 1.2320, 0.130), Vector2(0.186, 0.138), 0.016, 0.018, 0.006, C_STEEL_DARK.lightened(0.12), 4)

	# How to pay: a card in a frame, with a blue bar and a few lines
	_slab(small, Vector3(-0.015, 1.575, 0.146), Vector2(0.086, 0.098), 0.0050, 0.009, 0.002, C_STEEL_DARK)
	_slab(small, Vector3(-0.015, 1.575, 0.149), Vector2(0.074, 0.086), 0.0030, 0.005, 0.001, C_PAPER_WHITE, 2)
	small.panel(-0.015, 1.606, 0.152 + PRINT, 0.062, 0.014, C_PHONE_BLUE)
	for i in 4:
		small.panel(-0.015 - (0.009 if i == 3 else 0.0), 1.588 - i * 0.0125, 0.152 + PRINT, 0.040 if i == 3 else 0.058, 0.0044, C_STEEL_DARK.lightened(0.3))
	# The coin slot
	_slab(small, Vector3(0.068, 1.590, 0.146), Vector2(0.054, 0.074), 0.0090, 0.015, 0.004, C_STEEL_DARK)
	_slab(small, Vector3(0.068, 1.594, 0.153), Vector2(0.018, 0.048), 0.0060, 0.0082, 0.003, C_CHROME, 4)
	_ink(small, _slid(Vector2(0.068, 1.594), Vector2(0.0050, 0.032), 0.0024), 0.159 + PRINT, C_INK)
	# Twelve keys
	small.made = MADE_HANDSET
	_slab(small, Vector3(MID, 1.425, 0.146), Vector2(0.112, 0.126), 0.0070, 0.014, 0.003, C_INK)
	for row in 4:
		for i in 3:
			_slab(small, Vector3(MID + (i - 1) * 0.0325, 1.425 + (1.5 - row) * 0.0280, 0.151), Vector2(0.0255, 0.0210), 0.0095, 0.0065, 0.003, C_CHROME, 2)
	small.made = MADE_PHONES
	# The coin return under its flap, and the lock of the coin box
	_slab(small, Vector3(-0.016, 1.232, 0.144), Vector2(0.070, 0.064), 0.0070, 0.014, 0.004, C_CHROME)
	_ink(small, _slid(Vector2(-0.016, 1.231), Vector2(0.052, 0.046), 0.008), 0.151 + PRINT, C_INK)
	small.frame = Transform3D(Basis(Vector3.RIGHT, -0.34), Vector3(-0.016, 1.254, 0.1530))
	_slab(small, Vector3(0.0, -0.0165, 0.0), Vector2(0.048, 0.033), 0.0032, 0.006, 0.0012, C_CHROME)
	small.frame = Transform3D.IDENTITY
	small.rod(Vector3(-0.041, 1.254, 0.1535), Vector3(0.009, 1.254, 0.1535), 0.0032, C_CHROME, 8)
	small.turn(Vector3(0.078, 1.232, 0.144), Vector3.BACK, [C_CHROME, Vector2(0.021, 0.0), Vector2(0.021, 0.005), Vector2(0.0190, 0.008), Vector2(0.0145, 0.0085),
			Vector2(0.0135, 0.0068), Vector2(0.0, 0.0068)], 18)
	_ink(small, _slid(Vector2(0.078, 1.232), Vector2(0.0038, 0.0140), 0.0018), 0.1508 + PRINT, C_INK)

	# The receiver is one moulded piece: from the rim of each cup it swings round into a grip with a slight bow.
	const HX := -0.1025
	big.made = MADE_HANDSET
	small.made = MADE_HANDSET
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for i in 21:
		var end := 1.0 if i < 10 else -1.0
		var k := mini(i, 20 - i) - 1      # 0 is the rim, 7 the end of the bend, 9 the middle of the grip
		var t := clampf(k / 7.0, 0.0, 1.0)
		var bend := pow(sin(t * PI * 0.5), 2.0)
		var out := Vector2.from_angle(lerpf(-0.168, PI * 0.5, t))
		var near := lerpf(0.0200, 0.0148, bend)
		var far := 1.0 / sqrt((1.0 - bend) / pow(0.083, 2.0) + bend / pow(0.0464, 2.0))
		var mid := Vector2(0.0598, 0.1829) + out * (near + far) * 0.5 + Vector2(-0.0299, 0.00175) * maxi(k - 7, 0)
		var half := Vector2(lerpf(0.0315, 0.0178, bend), (far - near) * 0.5) - Vector2.ONE * (0.0017 if k < 0 else 0.0)
		rings.push_back(Solids._ring(Vector3(HX, 1.44 + end * mid.x, mid.y), Basis(Vector3.RIGHT, Vector3(0.0, end * out.x, out.y), Vector3.ZERO), half, 20))
		tints.push_back(C_INK)
	big.skin(rings, tints, Vector3.UP)
	for end: float in [-1.0, 1.0]:
		big.turn(Vector3(HX, 1.44 + end * 0.1106, 0.1743), Vector3(0.0, -end * 0.17, -1.0), [C_PHONE_BLUE_DARK, Vector2(0.0298, 0.0), Vector2(0.0298, 0.0095),
				Vector2(0.0288, 0.0160), Vector2(0.0248, 0.0200), Vector2(0.0, 0.0200)], 20)
	# The fork holds the neck. The upper cup sits on it.
	small.turn(Vector3(-0.074, 1.516, 0.100), Vector3.LEFT, [C_CHROME, Vector2(0.0165, 0.0), Vector2(0.0165, 0.010), Vector2(0.0140, 0.0135), Vector2(0.0080, 0.0140),
			Vector2(0.0080, 0.0260), Vector2(0.0050, 0.0285)], 14)
	small.pipe(Solids.bend([Vector3(HX - 0.031, 1.526, 0.212), Vector3(HX - 0.028, 1.516, 0.200), Vector3(HX - 0.028, 1.516, 0.100), Vector3(HX + 0.028, 1.516, 0.100),
			Vector3(HX + 0.028, 1.516, 0.200), Vector3(HX + 0.031, 1.526, 0.212)], 0.014, 0.2618), 0.0052, 0.0052, C_CHROME, 8)
	for side: float in [-0.031, 0.031]:
		small.ball(Vector3(HX + side, 1.5266, 0.2127), Vector3.ONE * 0.0070, C_CHROME, 10, 5)

	# The cord is steel hose. It hangs in one loop and goes back into the body from below.
	big.turn(Vector3(HX, 1.306, 0.180), Vector3.DOWN, [C_CHROME, Vector2(0.0090, 0.0), Vector2(0.0102, 0.003), Vector2(0.0102, 0.013), Vector2(0.0085, 0.017), Vector2(0.0, 0.017)], 12)
	_hose(big, [Vector3(HX, 1.294, 0.180), Vector3(HX - 0.006, 1.215, 0.184), Vector3(HX - 0.004, 1.135, 0.180), Vector3(HX + 0.022, 1.068, 0.166), Vector3(HX + 0.070, 1.036, 0.146),
			Vector3(HX + 0.118, 1.052, 0.120), Vector3(HX + 0.142, 1.098, 0.098), Vector3(HX + 0.146, 1.150, 0.088)], 0.0068, C_CHROME.darkened(0.2))
	big.turn(Vector3(HX + 0.146, 1.158, 0.088), Vector3.DOWN, [C_CHROME, Vector2(0.0160, 0.0), Vector2(0.0160, 0.006), Vector2(0.0125, 0.012), Vector2(0.0088, 0.015), Vector2(0.0, 0.015)], 14)


# Armoured hose along a smooth line. The wound strip shows as a fine ripple.
static func _hose(b: Solids, points: Array, r: float, tint: Color) -> void:
	var line := Solids.flow(points, 10)
	var run := Solids.length(line)
	var count := roundi(run / 0.006)
	var path := PackedVector3Array()
	var i := 0
	var gone := 0.0
	for k in count + 1:
		var want := run * k / count
		while i < line.size() - 2 and gone + line[i].distance_to(line[i + 1]) < want:
			gone += line[i].distance_to(line[i + 1])
			i += 1
		path.push_back(line[i].lerp(line[i + 1], (want - gone) / line[i].distance_to(line[i + 1])))
	var frames := Solids._frames(path, Vector3.ZERO)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for k in path.size():
		rings.push_back(Solids._ring(path[k], frames[k], Vector2.ONE * r * (1.1 if k % 2 else 0.9), 7))
		tints.push_back(tint)
	b.skin(rings, tints)


# The pitched shingle courses continue above the side wall. Keep the drip line
# free of the service gates and the walk from the car park.
func _side_roofs(shell: RefCounted,detail: RefCounted,lights: Node,half_w: float) -> void:
	var saved: Transform3D = shell.frame
	for dir: int in [-1,1]:
		var xf := saved * Transform3D(Basis(Vector3.UP,dir*PI*.5),Vector3(dir*half_w,0,-5.565))
		shell.frame = xf
		detail.frame = xf
		shell.box(Vector3(0,2.681,.415),Vector3(10.86,.145,.916),C_FASCIA)
		shell.box(Vector3(0,2.609,.384),Vector3(10.8,.046,.805),C_SOFFIT)
		for row in 7:
			var y := 2.755+.219*row
			var z := .872-.089*row
			var span := 5.438-row*.044
			var a := Vector3(-span,y,z)
			var edge := Vector3(.044,.219,-.089)
			var c := Vector3(span,y,z)
			var d := c+Vector3(-.044,.219,-.089)
			shell.face(a,c,d,C_MANSARD_A if row%2==0 else C_MANSARD_B,a+edge)
			shell.face(a+edge,d,c,C_MANSARD_SIDE,a)
			shell.box(Vector3(0,y-.006,z-.009),Vector3(span*2,.019,.034),C_MANSARD_BUTT)
			for side: int in [-1,1]:
				var x := side*span
				var f := Vector3(x,y,-.017)
				var g := Vector3(x-side*.044,y+.219,-.017)
				var u := Vector3(x,y,z)
				var v := Vector3(x-side*.044,y+.219,z-.089)
				if side==1:
					shell.face(f,g,v,C_MANSARD_SIDE,u)
				else:
					shell.face(u,v,g,C_MANSARD_SIDE,f)
		shell.box(Vector3(0,4.292,.067),Vector3(10.37,.073,.452),C_FASCIA_CAP)
		shell.box(Vector3(0,4.041,-.024),Vector3(10.31,.477,.068),C_MANSARD_SIDE)
		# Miter the two sloping runs. The forward fascia ends at the
		# same height as the return, with a cap above the gutter.
		var a0 := Vector3(half_w*dir,2.731,-.127)
		var b0 := Vector3((half_w+.871)*dir,2.731,-.127)
		var c0 := Vector3((half_w+.279)*dir,4.294,-.422)
		var d0 := Vector3((half_w-.32)*dir,4.294,-.084)
		var e0 := Vector3((half_w+.13)*dir,2.731,.96)
		var f0 := Vector3((half_w-.299)*dir,4.294,.259)
		shell.frame = saved
		if dir > 0:
			shell.face(e0,b0,c0,C_MANSARD_A,f0)
			shell.face(a0,b0,e0,C_FASCIA)
			shell.face(f0,c0,d0,C_FASCIA_CAP)
		else:
			shell.face(b0,e0,f0,C_MANSARD_A,c0)
			shell.face(e0,b0,a0,C_FASCIA)
			shell.face(d0,c0,f0,C_FASCIA_CAP)
		shell.frame = xf
		_build_lightbox_sign(shell,detail,lights)
		detail.box(Vector3(0,.254,.034),Vector3(10.88,.49,.08),C_WALL_SHADE)
	shell.frame = saved
	detail.frame = saved


# --- Shapes: flat outlines pushed out of their plane ---

# An outline through these corners, counterclockwise. A corner with a radius is round. One without is in there
# twice, which keeps its edge sharp.
static func _shape(corners: Array, radii: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in corners.size():
		var p: Vector2 = corners[i]
		var r: float = radii[i % radii.size()]
		if r <= 0.0:
			out.push_back(p)
			out.push_back(p)
			continue
		var back := p.direction_to(corners[i - 1])
		var on := p.direction_to(corners[(i + 1) % corners.size()])
		var turn := PI - absf(back.angle_to(on))
		var side := signf((-back).cross(on))
		var start := p + back * r * tan(turn * 0.5)
		var hub := start + Vector2(back.y, -back.x) * r * side
		var steps := maxi(2, ceili(turn / (0.53 if r < 0.025 else 0.27)))
		for j in steps + 1:
			out.push_back(hub + (start - hub).rotated(side * turn * j / steps))
	return out


# The same outline, this much smaller all round.
static func _inset(outline: PackedVector2Array, by: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := outline.size()
	for i in n:
		var p := outline[i]
		var a := i
		while outline[a].is_equal_approx(p):
			a = (a + n - 1) % n
		var c := i
		while outline[c].is_equal_approx(p):
			c = (c + 1) % n
		var back := outline[a].direction_to(p)
		var on := p.direction_to(outline[c])
		var lean := back + on
		out.push_back(p + Vector2(-lean.y, lean.x) / (1.0 + back.dot(on)) * by)
	return out


# A quarter round, as (how far the edge has come in, how far it is from the end).
static func _turns(soft: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var steps := 0 if soft <= 0.0 else clampi(ceili(soft / 0.006), 2, 4)
	for i in steps + 1:
		var a := PI * 0.5 * i / maxi(steps, 1)
		out.push_back(Vector2(1.0 - cos(a), 1.0 - sin(a)) * soft)
	return out


# One body from outlines of equal count, each with its height. A Color in between changes the paint.
static func _loft(b: Solids, layers: Array, grain := Vector3.RIGHT) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	for item: Variant in layers:
		if item is Color:
			tint = item
			continue
		var ring := PackedVector3Array()
		for p: Vector2 in item[0]:
			ring.push_back(Vector3(p.x, p.y, item[1]))
		rings.push_back(ring)
		tints.push_back(tint)
	b.skin(rings, tints, grain)


# Push an outline without dents out of its plane. The far edge is soft, and the near one too if it shows.
static func _press(b: Solids, outline: PackedVector2Array, deep: float, soft: float, tint: Color, both := false,
		grain := Vector3.RIGHT) -> void:
	var middle := Vector2.ZERO
	for p in outline:
		middle += p / outline.size()
	var tip := PackedVector2Array()
	tip.resize(outline.size())
	tip.fill(middle)
	var turns := _turns(soft)
	var layers: Array = [tint]
	if both:
		layers.push_back([tip, 0.0])
		for i in range(turns.size() - 1, -1, -1):
			layers.push_back([_inset(outline, turns[i].x), turns[i].y])
	else:
		layers.push_back([outline, 0.0])
	for turn in turns:
		layers.push_back([_inset(outline, turn.x), deep - turn.y])
	layers.push_back([tip, deep])
	var first := b._normals.size()
	_loft(b, layers, grain)
	# A flat face stays flat right up to its round edge.
	var last := b._normals.size() - 1
	for i in outline.size() * 2:
		b._normals[last - i] = b.frame.basis.z
		if both:
			b._normals[first + i] = -b.frame.basis.z


# A plate with round corners that grows from `at` towards the street.
static func _slab(b: Solids, at: Vector3, size: Vector2, deep: float, radius: float, soft: float, tint: Color,
		steps := 3) -> void:
	var saved := b.frame
	b.frame = saved.translated_local(at)
	_press(b, Solids.plate(size, radius, steps), deep, soft, tint)
	b.frame = saved


# Print on a flat front, in any outline without a hole.
static func _ink(b: Solids, outline: PackedVector2Array, z: float, tint: Color) -> void:
	var line := PackedVector2Array()
	for p in outline:
		if line.is_empty() or not p.is_equal_approx(line[-1]):
			line.push_back(p)
	var ids := Geometry2D.triangulate_polygon(line)
	for i in range(0, ids.size(), 3):
		var p := line[ids[i]]
		var q := line[ids[i + 1]]
		var r := line[ids[i + 2]]
		if (q - p).cross(r - p) < 0.0:
			q = line[ids[i + 2]]
			r = line[ids[i + 1]]
		b.face(Vector3(p.x, p.y, z), Vector3(q.x, q.y, z), Vector3(r.x, r.y, z), tint)


# A round spot, or a burst if every second point stays further in.
static func _spot(at: Vector2, reach: Vector2, points: int, inner := 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points:
		out.push_back(at + reach * Vector2.from_angle(TAU * i / points) * (inner if i % 2 else 1.0))
	return out


# Snow does not know of the canopy, so it would settle on paper that leans. What faces the street like a wall stays clean.
static func _upright(b: Solids, first: int) -> void:
	for i in range(first, b._normals.size()):
		b._normals[i] = (b._normals[i] * Vector3(1.0, 0.25, 1.0)).normalized()


# The round head of a screw.
static func _stud(b: Solids, at: Vector3, out: Vector3, r: float, tint: Color) -> void:
	b.turn(at, out, [tint, Vector2(r, 0.0), Vector2(r * 0.86, r * 0.4), Vector2(r * 0.5, r * 0.64), Vector2(0.0, r * 0.7)], 10)


static func _slid(at: Vector2, size: Vector2, radius: float, steps := 3) -> PackedVector2Array:
	return Transform2D(0.0, at) * Solids.plate(size, radius, steps)


static func _tilted(outline: PackedVector2Array, angle: float, at: Vector2) -> PackedVector2Array:
	return Transform2D(angle, at) * outline
