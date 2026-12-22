# Procedural geometry generators for all suburban streetscape props:
#   - Varied detailed roadside trees (5 species architectures x 6 cartoon palettes)
#   - Trimmed boxwood hedges & scalloped flowering shrubs
#   - Cast-iron & cedar slat park/sidewalk benches
#   - Fluted municipal fire hydrants
#   - Curbside rural mailboxes (static & hollow tactile) + corner blue postal drop-boxes
#   - Creosote timber utility poles, crossarms, insulators, transformers & catenary wires
#   - Boulevard gooseneck & heritage acorn street lamp posts with emissive night globes
#   - Slatted park litter receptacles & ribbed galvanized curbside trash cans
#   - Cantilevered barrel-vault suburban bus shelters with benches & route drums
#
# Local prop frame convention:
#   Origin (0, 0, 0) sits at ground level (`roads.floor`), +Y is up, +Z faces forward
#   toward the adjacent sidewalk and road center, and +X points right along the sidewalk.
extends RefCounted

const MeshBuilder := preload("res://town/streetscape/mesh_builder.gd")
const Seasons := preload("res://town/seasons/landscape.gd")

# Six three-stop cartoon foliage palettes: [sunlit_crown, mid_leaf, under_canopy_shade].
const TREE_PALETTES := [
	[Color("#5AB44F"), Color("#3E8E3A"), Color("#275E28")],   # 0: Classic Springfield shade green
	[Color("#6FC64D"), Color("#4FA33B"), Color("#316F29")],   # 1: Bright boulevard linden green
	[Color("#7CB13D"), Color("#5B8D2E"), Color("#3B601E")],   # 2: Warm olive sycamore green
	[Color("#439773"), Color("#2F7659"), Color("#1E4F3D")],   # 3: Deep cypress / spruce teal-green
	[Color("#D87D93"), Color("#9E4860"), Color("#65293C")],   # 4: Ornamental flowering plum accent
	[Color("#F1B242"), Color("#D0742D"), Color("#934722")],   # 5: Golden-russet maple accent
]

const MAILBOX_COLORS := [
	Color("#CFD6DD"),   # Galvanized brushed steel
	Color("#2E4A62"),   # Suburban slate navy
	Color("#35684D"),   # Hunter green
	Color("#EFECE2"),   # Classic cream enamel
	Color("#7A3E2E"),   # Barn red-brown
]


# Builds one of 5 distinct roadside tree architectures and returns trunk collider radius.
static func add_tree(
	mb: RefCounted, xf: Transform3D,
	species: int, palette_idx: int, scale_f: float, seed_val: int
) -> float:
	var pal: Array = TREE_PALETTES[posmod(palette_idx, TREE_PALETTES.size())]
	var c_top: Color = pal[0]
	var c_mid: Color = pal[1]
	var c_shd: Color = pal[2]
	var s := clampf(scale_f, 0.85, 1.16)
	var sp := posmod(species, 5)
	var tag := .78 if sp == 2 else Seasons.crown(seed_val, sp == 1 or sp == 3, sp == 4)
	c_top.a = tag
	c_mid.a = tag
	c_shd.a = tag
	var lean_x := float((seed_val % 11) - 5) * 0.018 * s
	var lean_z := float(((seed_val / 11) % 7) - 3) * 0.012 * s
	var yaw_off := float(seed_val % 360) * 0.0174533

	if sp == 0:
		# Species 0: Broad Suburban Shade Oak (flared roots, forked boughs, 6 lush puffs).
		var bark_lo := Color("#5A3921")
		var bark_hi := Color("#744B2D")
		var trunk_pts := PackedVector3Array([
			xf * Vector3(0.0, -0.06, 0.0),
			xf * Vector3(lean_x * 0.2, 0.36 * s, lean_z * 0.2),
			xf * Vector3(lean_x * 0.7, 1.25 * s, lean_z * 0.6),
			xf * Vector3(lean_x, 2.15 * s, lean_z),
		])
		var trunk_r := PackedFloat32Array([0.34 * s, 0.26 * s, 0.22 * s, 0.18 * s])
		mb.add_tube(trunk_pts, trunk_r, 7, bark_lo, bark_hi, true, false, true)

		var fork_top := Vector3(lean_x, 2.10 * s, lean_z)
		var branches := [
			[Vector3(-0.62, 2.85, -0.32), Vector3(-1.12, 3.55, -0.52)],
			[Vector3(0.66, 2.80, 0.28), Vector3(1.14, 3.50, 0.44)],
			[Vector3(-0.22, 2.95, 0.56), Vector3(-0.38, 3.65, 0.92)],
			[Vector3(0.24, 3.05, -0.52), Vector3(0.36, 3.85, -0.84)],
		]
		for bi in branches.size():
			var br: Array = branches[bi]
			var b1: Vector3 = (br[0] as Vector3) * s
			var b2: Vector3 = (br[1] as Vector3) * s
			mb.add_tube(
				PackedVector3Array([xf * fork_top, xf * b1, xf * b2]),
				PackedFloat32Array([0.14 * s, 0.10 * s, 0.055 * s]),
				5, bark_hi, bark_lo, true, false, true
			)

		# Lowest lobe bottom stays >= 2.42 m above ground for clear pedestrian headroom.
		var lobes := [
			[Vector3(-1.05, 3.72, -0.46), Vector3(1.12, 0.96, 1.04)],
			[Vector3(1.06, 3.68, 0.40), Vector3(1.10, 0.94, 1.02)],
			[Vector3(-0.34, 3.82, 0.86), Vector3(1.04, 0.95, 1.02)],
			[Vector3(0.34, 3.92, -0.78), Vector3(1.06, 0.98, 1.00)],
			[Vector3(-0.42, 4.75, 0.12), Vector3(1.18, 1.08, 1.12)],
			[Vector3(0.36, 4.95, -0.10), Vector3(1.22, 1.14, 1.16)],
		]
		for li in lobes.size():
			var lb: Array = lobes[li]
			var lc: Vector3 = xf * ((lb[0] as Vector3) * s)
			var lr: Vector3 = (lb[1] as Vector3) * s
			mb.add_organic_lobe(lc, lr, yaw_off + float(li) * 1.1, seed_val + li * 31, c_top, c_mid, c_shd)
		return 0.25 * s

	elif sp == 1:
		# Species 1: Boulevard Linden / Elm (vase-forked limbs, symmetric layered crown).
		var bark_lo := Color("#63422Ad3")
		var bark_hi := Color("#7C5538d3")
		mb.add_tube(
			PackedVector3Array([
				xf * Vector3(0.0, -0.06, 0.0),
				xf * Vector3(0.0, 0.42 * s, 0.0),
				xf * Vector3(lean_x * 0.5, 1.40 * s, lean_z * 0.5),
				xf * Vector3(lean_x * 0.8, 2.28 * s, lean_z * 0.8),
			]),
			PackedFloat32Array([0.29 * s, 0.22 * s, 0.18 * s, 0.15 * s]),
			7, bark_lo, bark_hi, true, false, true
		)
		var base_f := Vector3(lean_x * 0.8, 2.22 * s, lean_z * 0.8)
		for k in 3:
			var ang := yaw_off + TAU * float(k) / 3.0
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			mb.add_tube(
				PackedVector3Array([
					xf * base_f,
					xf * (base_f + dir * (0.48 * s) + Vector3(0.0, 0.72 * s, 0.0)),
					xf * (base_f + dir * (0.86 * s) + Vector3(0.0, 1.38 * s, 0.0)),
				]),
				PackedFloat32Array([0.12 * s, 0.085 * s, 0.05 * s]),
				5, bark_hi, bark_lo, true, false, true
			)
			var puff_c := xf * (base_f + dir * (0.84 * s) + Vector3(0.0, 1.56 * s, 0.0))
			_twigs(mb, xf * (base_f + (dir * .86 + Vector3.UP * 1.38) * s),
					xf.basis * dir, 1.51 * s, bark_lo)
			mb.add_organic_lobe(puff_c, Vector3(0.98, 0.94, 0.98) * s, ang, seed_val + k * 19, c_top, c_mid, c_shd)

		mb.add_organic_lobe(
			xf * Vector3(lean_x, 4.45 * s, lean_z),
			Vector3(1.26, 1.06, 1.22) * s, yaw_off + 0.5, seed_val + 71, c_top, c_mid, c_shd
		)
		mb.add_organic_lobe(
			xf * Vector3(lean_x * 0.6, 5.32 * s, lean_z * 0.6),
			Vector3(0.96, 0.92, 0.96) * s, yaw_off + 1.4, seed_val + 109, c_top, c_mid, c_shd
		)
		return 0.21 * s

	elif sp == 2:
		# Species 2: Columnar Poplar / Cypress (tall vertical accent silhouette).
		var bark_lo := Color("#543A28")
		var bark_hi := Color("#6E4E38")
		mb.add_tube(
			PackedVector3Array([
				xf * Vector3(0.0, -0.06, 0.0),
				xf * Vector3(0.0, 0.50 * s, 0.0),
				xf * Vector3(lean_x * 0.4, 2.10 * s, 0.0),
				xf * Vector3(lean_x * 0.7, 3.80 * s, 0.0),
			]),
			PackedFloat32Array([0.24 * s, 0.18 * s, 0.14 * s, 0.09 * s]),
			6, bark_lo, bark_hi, true, false, true
		)
		var tiers := [
			[3.28, Vector3(1.06, 0.96, 1.04)],
			[4.38, Vector3(1.12, 1.10, 1.10)],
			[5.58, Vector3(0.92, 1.08, 0.92)],
			[6.68, Vector3(0.62, 0.96, 0.62)],
		]
		for ti in tiers.size():
			var tr: Array = tiers[ti]
			var ty := float(tr[0]) * s
			var trad: Vector3 = (tr[1] as Vector3) * s
			mb.add_organic_lobe(
				xf * Vector3(lean_x * (0.3 + 0.2 * float(ti)), ty, 0.0),
				trad, yaw_off + float(ti) * 0.85, seed_val + ti * 43, c_top, c_mid, c_shd
			)
		return 0.18 * s

	elif sp == 3:
		# Species 3: Twin-Forked Pale Sycamore / Birch (forks parallel to street along +-X).
		var bark_base := Color("#6E6254d3")
		var bark_pale := Color("#C5B9A5d3")
		mb.add_tube(
			PackedVector3Array([
				xf * Vector3(0.0, -0.06, 0.0),
				xf * Vector3(0.0, 0.45 * s, 0.0),
				xf * Vector3(0.0, 1.38 * s, 0.0),
			]),
			PackedFloat32Array([0.28 * s, 0.22 * s, 0.18 * s]),
			7, bark_base, bark_pale, true, false, true
		)
		for side_i in [-1.0, 1.0]:
			var sx: float = side_i
			_twigs(mb, xf * (Vector3(sx * .82, 3.25, -sx * .10) * s),
					xf.basis.x * sx, 1.35 * s, bark_pale)
			_twigs(mb, xf * (Vector3(sx * .24, 3.10, sx * .46) * s),
					xf.basis.z * sx, 1.16 * s, bark_pale)
			mb.add_tube(
				PackedVector3Array([
					xf * Vector3(0.0, 1.30 * s, 0.0),
					xf * Vector3(sx * 0.44 * s, 2.25 * s, 0.06 * sx * s),
					xf * Vector3(sx * 0.82 * s, 3.25 * s, -0.10 * sx * s),
				]),
				PackedFloat32Array([0.14 * s, 0.105 * s, 0.065 * s]),
				6, bark_pale, bark_pale.lightened(0.06), true, false, true
			)
			mb.add_tube(
				PackedVector3Array([
					xf * Vector3(sx * 0.44 * s, 2.25 * s, 0.06 * sx * s),
					xf * Vector3(sx * 0.24 * s, 3.10 * s, 0.46 * sx * s),
				]),
				PackedFloat32Array([0.08 * s, 0.045 * s]),
				5, bark_pale, bark_pale, true, false, true
			)

		var syc_lobes := [
			[Vector3(-0.92, 3.56, -0.12), Vector3(1.02, 0.88, 0.96)],
			[Vector3(0.94, 3.52, 0.10), Vector3(1.00, 0.86, 0.95)],
			[Vector3(-0.28, 3.66, -0.52), Vector3(0.92, 0.84, 0.88)],
			[Vector3(0.28, 3.70, 0.50), Vector3(0.90, 0.85, 0.88)],
			[Vector3(0.02, 4.58, 0.0), Vector3(1.18, 1.02, 1.08)],
		]
		for li in syc_lobes.size():
			var sl: Array = syc_lobes[li]
			mb.add_organic_lobe(
				xf * ((sl[0] as Vector3) * s),
				(sl[1] as Vector3) * s,
				yaw_off + float(li) * 0.95, seed_val + li * 29, c_top, c_mid, c_shd
			)
		return 0.21 * s

	else:
		# Species 4: Compact Ornamental Street Plum / Crabapple (airy sprays & visible twigs).
		var bark_lo := Color("#4D2D23")
		var bark_hi := Color("#683F32")
		mb.add_tube(
			PackedVector3Array([
				xf * Vector3(0.0, -0.06, 0.0),
				xf * Vector3(0.0, 0.38 * s, 0.0),
				xf * Vector3(lean_x * 0.6, 1.88 * s, lean_z * 0.5),
			]),
			PackedFloat32Array([0.22 * s, 0.165 * s, 0.13 * s]),
			6, bark_lo, bark_hi, true, false, true
		)
		var crown_fork := Vector3(lean_x * 0.6, 1.84 * s, lean_z * 0.5)
		var sprays := [
			Vector3(-0.74, 1.24, -0.26),
			Vector3(0.76, 1.20, 0.22),
			Vector3(-0.14, 1.32, 0.64),
			Vector3(0.18, 1.36, -0.60),
		]
		for si in sprays.size():
			var off: Vector3 = (sprays[si] as Vector3) * s
			var mid_b := crown_fork + off * 0.55 + Vector3(0.0, 0.14 * s, 0.0)
			var end_b := crown_fork + off
			mb.add_tube(
				PackedVector3Array([xf * crown_fork, xf * mid_b, xf * end_b]),
				PackedFloat32Array([0.095 * s, 0.068 * s, 0.04 * s]),
				5, bark_hi, bark_lo, true, false, true
			)
			mb.add_organic_lobe(
				xf * (end_b + Vector3(0.0, 0.18 * s, 0.0)),
				Vector3(0.78, 0.68, 0.76) * s,
				yaw_off + float(si) * 1.3, seed_val + si * 37, c_top, c_mid, c_shd
			)
		mb.add_organic_lobe(
			xf * (crown_fork + Vector3(0.0, 2.02 * s, 0.0)),
			Vector3(0.92, 0.78, 0.88) * s,
			yaw_off + 0.7, seed_val + 151, c_top, c_mid, c_shd
		)
		return 0.17 * s


# Thin forks inside a summer lobe form the silhouette once the leaves fall.
# The alpha tag on their bark lets them sway without changing colour.
static func _twigs(mb: RefCounted, root: Vector3, out: Vector3, height: float, bark: Color) -> void:
	var side := out.cross(Vector3.UP)
	var fork := root + (out * .15 + Vector3.UP * .36) * height
	var tip := fork + (side * .19 - out * .18 + Vector3.UP * .33) * height
	mb.add_tube(PackedVector3Array([root, fork, tip, tip + (Vector3.UP * .39 - side * .13) * height]),
			PackedFloat32Array([.054, .04, .024, 0]), 4, bark, bark.darkened(.21))
	for s: float in [-1., 1.]:
		var start := fork if s < 0. else tip
		var bend := start + (out * .19 + side * s * .28 + Vector3.UP * .16) * height
		mb.add_tube(PackedVector3Array([start, bend, bend + (side * s * .12 + Vector3.UP * .24) * height]),
				PackedFloat32Array([.027, .019, 0]), 4, bark, bark.darkened(.17))


# Builds a trimmed boxwood hedge run (style 0) or scalloped flowering garden shrub row (style 1).
static func add_hedge(
	mb: RefCounted, xf: Transform3D,
	length: float, height: float, depth: float,
	style: int, seed_val: int
) -> void:
	var stem_col := Color("#4A3523")
	var shd_col := Color("#275A27c7")
	var body_col := Color("#387C37c7")   # matches docs/style.md shrub green
	var top_col := Color("#4FA247c7")

	if posmod(style, 2) == 0:
		# Style 0: Pillowed architectural boxwood hedge with recessed stem skirt.
		mb.add_box_y(xf, length - 0.10, -0.05, 0.11, depth - 0.10, stem_col, 0.86)
		var bays := maxi(2, roundi(length / 0.82))
		var bay_w := length / float(bays)
		for b in bays:
			var cx := -length * 0.5 + bay_w * (float(b) + 0.5)
			var b_xf := xf * Transform3D(Basis.IDENTITY, Vector3(cx, 0.0, 0.0))
			var h_var := height * (0.97 + 0.03 * float((seed_val + b) % 3))
			mb.add_bevel_box_y(b_xf, bay_w - 0.025, 0.08, h_var, depth, 0.09, body_col, top_col, 0.88)
			if b < bays - 1:
				var seam_xf := xf * Transform3D(Basis.IDENTITY, Vector3(cx + bay_w * 0.5, 0.0, 0.0))
				mb.add_box_y(seam_xf, 0.05, 0.09, h_var - 0.06, depth - 0.06, shd_col, 0.85)
	else:
		# Style 1: Scalloped evergreen mounds with cheerful 3D cartoon blossom puffs.
		mb.add_box_y(xf, length * 0.78, -0.05, 0.10, depth * 0.65, stem_col, 0.85)
		var mounds := maxi(3, roundi(length / 0.68))
		var step_x := (length - depth * 0.55) / float(maxi(mounds - 1, 1))
		var blossom_palettes := [
			Color("#FED90F"),   # Forsythia yellow
			Color("#E98FB0"),   # Springfield pink blossom
			Color("#F6F3E8"),   # Snowball white
		]
		var bloom_col: Color = blossom_palettes[posmod(seed_val, blossom_palettes.size())]
		for m in mounds:
			var mx := -0.5 * (length - depth * 0.55) + float(m) * step_x
			var mz := (0.04 if (m % 2 == 0) else -0.04)
			var mh := height * (1.04 if (m % 2 == 1) else 0.93)
			var rx := depth * 0.62
			var ry := mh * 0.52
			var rz := depth * 0.54
			var mc := xf * Vector3(mx, mh * 0.50, mz)
			mb.add_organic_lobe(mc, Vector3(rx, ry, rz), float(m) * 0.9, seed_val + m * 17, top_col, body_col, shd_col, 4, 8)
			# Two small 3D blossom clusters per shrub mound on upper/roadward crown.
			for bi in 2:
				var bang := float(seed_val + m * 3 + bi) * 1.7
				var boff := Vector3(cos(bang) * rx * 0.45, ry * (0.58 + 0.14 * float(bi)), absf(sin(bang)) * rz * 0.52 + 0.04)
				var b_xf := xf * Transform3D(Basis.IDENTITY, Vector3(mx, mh * 0.50, mz) + boff)
				mb.add_bevel_box_y(b_xf, 0.085, -0.035, 0.045, 0.085, 0.025, bloom_col.darkened(0.12), bloom_col)


# Builds a cast-iron & beveled-wood park/sidewalk bench facing +Z toward the sidewalk.
static func add_bench(mb: RefCounted, xf: Transform3D, wood_variant := 0) -> void:
	var iron := Color("#2D343C")
	var iron_dark := Color("#20252B")
	var bolt := Color("#858E98")
	var wood := Color("#BA6D36") if posmod(wood_variant, 2) == 0 else Color("#9C5229")
	var wood_top := wood.lightened(0.08)

	# Three cast-iron frame stanchions (left, center spine, right).
	var frame_xs := [-0.66, 0.0, 0.66]
	for fi in frame_xs.size():
		var fx: float = float(frame_xs[fi])
		var is_end := fi != 1
		var f_xf := xf * Transform3D(Basis.IDENTITY, Vector3(fx, 0.0, 0.0))

		# Front and rear bolted cast-iron foot pads.
		mb.add_bevel_box_y(f_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.19)), 0.075, -0.04, 0.03, 0.10, 0.012, iron_dark, iron)
		mb.add_bevel_box_y(f_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.21)), 0.075, -0.04, 0.03, 0.10, 0.012, iron_dark, iron)

		# Front leg, seat bearer, and continuous angled backrest stanchion.
		mb.add_tube(
			PackedVector3Array([
				f_xf * Vector3(0.0, 0.02, 0.19),
				f_xf * Vector3(0.0, 0.24, 0.18),
				f_xf * Vector3(0.0, 0.42, 0.19),
			]),
			PackedFloat32Array([0.026, 0.023, 0.024]),
			5, iron_dark, iron, false, false, true
		)
		mb.add_tube(
			PackedVector3Array([
				f_xf * Vector3(0.0, 0.02, -0.21),
				f_xf * Vector3(0.0, 0.42, -0.19),
				f_xf * Vector3(0.0, 0.64, -0.245),
				f_xf * Vector3(0.0, 0.85, -0.295),
			]),
			PackedFloat32Array([0.027, 0.025, 0.023, 0.020]),
			5, iron_dark, iron, false, false, true
		)
		# Under-seat cast-iron bearer bar.
		mb.add_box(f_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.41, 0.0)), Vector3(0.042, 0.036, 0.44), iron)

		if is_end:
			# Curved scrolled armrest loop joining backrest upright to front leg.
			mb.add_tube(
				PackedVector3Array([
					f_xf * Vector3(0.0, 0.60, -0.235),
					f_xf * Vector3(0.0, 0.625, -0.04),
					f_xf * Vector3(0.0, 0.615, 0.17),
					f_xf * Vector3(0.0, 0.56, 0.225),
					f_xf * Vector3(0.0, 0.43, 0.19),
				]),
				PackedFloat32Array([0.021, 0.022, 0.022, 0.024, 0.021]),
				5, iron, iron_dark, true, true, true
			)

	# Full-width lower steel stretcher bar tying all three frames together.
	mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.18, -0.01)), Vector3(1.36, 0.032, 0.032), iron_dark)

	# Four contoured beveled wood seat slats (y ~ 0.425..0.460).
	var seat_zs := [-0.15, -0.04, 0.07, 0.18]
	var seat_ys := [0.424, 0.420, 0.424, 0.428]
	for si in seat_zs.size():
		var sz: float = float(seat_zs[si])
		var sy: float = float(seat_ys[si])
		var s_xf := xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, sz))
		mb.add_bevel_box_y(s_xf, 1.54, sy, sy + 0.034, 0.092, 0.008, wood, wood_top)
		for bx: float in [-0.66, 0.66]:
			mb.add_box_y(xf * Transform3D(Basis.IDENTITY, Vector3(bx, 0.0, sz)), 0.022, sy + 0.034, sy + 0.040, 0.022, bolt)

	# Three tilted backrest wood slats with carriage bolts.
	var back_tilt := Basis(Vector3.RIGHT, deg_to_rad(-13.0))
	var back_rows := [
		Vector3(0.0, 0.565, -0.222),
		Vector3(0.0, 0.680, -0.250),
		Vector3(0.0, 0.795, -0.278),
	]
	for br_pos: Vector3 in back_rows:
		var b_xf := xf * Transform3D(back_tilt, br_pos)
		mb.add_bevel_box_y(b_xf, 1.54, -0.044, 0.044, 0.032, 0.007, wood, wood_top)
		for bx: float in [-0.66, 0.66]:
			var bolt_xf := xf * Transform3D(back_tilt, br_pos + Vector3(bx, 0.0, 0.019))
			mb.add_box(bolt_xf, Vector3(0.022, 0.022, 0.010), bolt)


# Builds a municipal cast-iron fire hydrant with steamer & side hose nozzles.
static func add_hydrant(mb: RefCounted, xf: Transform3D, yellow_bonnet := false) -> void:
	var pad_col := Color("#A5A7BA")
	var red_main := Color("#D83B2D")
	var red_dark := Color("#A9291E")
	var bonnet_col := Color("#F0C432") if yellow_bonnet else red_main
	var cap_col := Color("#DCE2E8")
	var bolt_col := Color("#8D959E")

	# Concrete curb pad & octagonal bolted base flange.
	mb.add_lathe(xf, [[-0.05, 0.21], [0.02, 0.20]], 8, pad_col, false, false, true)
	mb.add_lathe(xf, [
		[0.02, 0.172, red_dark],
		[0.068, 0.166, red_main],
		[0.085, 0.124, red_main],
		[0.52, 0.114, red_main],
		[0.535, 0.148, red_dark],
		[0.575, 0.148, bonnet_col],
		[0.64, 0.126, bonnet_col],
		[0.70, 0.064, bonnet_col],
		[0.705, 0.038, cap_col],
	], 8, red_main, false, false, true)

	# Six base anchor bolts & four vertical barrel flute ribs.
	for i in 6:
		var ang := TAU * float(i) / 6.0
		var b_xf := xf * Transform3D(Basis.IDENTITY, Vector3(cos(ang) * 0.142, 0.0, sin(ang) * 0.142))
		mb.add_box_y(b_xf, 0.024, 0.068, 0.088, 0.024, bolt_col)
	for i in 4:
		var ang := TAU * float(i) / 4.0 + PI * 0.25
		var r_xf := xf * Transform3D(Basis(Vector3.UP, -ang), Vector3(cos(ang) * 0.114, 0.0, sin(ang) * 0.114))
		mb.add_box_y(r_xf, 0.024, 0.09, 0.52, 0.024, red_dark)

	# Pentagon operating nut on crown.
	mb.add_lathe(xf, [[0.70, 0.038], [0.76, 0.033]], 5, cap_col, false, false, true)

	# Left & right 2.5-inch side hose nozzles (+-X).
	for side_s: float in [-1.0, 1.0]:
		var n_basis := Basis(Vector3.FORWARD, -side_s * PI * 0.5)
		var n_xf := xf * Transform3D(n_basis, Vector3(side_s * 0.095, 0.43, 0.0))
		mb.add_lathe(n_xf, [
			[0.0, 0.052, red_dark],
			[0.048, 0.048, red_main],
			[0.050, 0.054, cap_col],
			[0.082, 0.050, cap_col],
		], 6, cap_col, false, false, true)
		mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(side_s * 0.162, 0.43, 0.0)), Vector3(0.022, 0.122, 0.024), cap_col)

	# Front 4.5-inch steamer pumper nozzle (+Z toward street).
	var f_basis := Basis(Vector3.RIGHT, PI * 0.5)
	var f_xf := xf * Transform3D(f_basis, Vector3(0.0, 0.34, 0.092))
	mb.add_lathe(f_xf, [
		[0.0, 0.074, red_dark],
		[0.052, 0.070, red_main],
		[0.055, 0.078, cap_col],
		[0.094, 0.072, cap_col],
	], 8, cap_col, false, false, true)
	# Three pumper wrench lugs on front cap.
	for li in 3:
		var lang := TAU * float(li) / 3.0 - PI * 0.5
		var l_off := Vector3(cos(lang) * 0.074, 0.34 + sin(lang) * 0.074, 0.168)
		mb.add_box(xf * Transform3D(Basis.IDENTITY, l_off), Vector3(0.024, 0.024, 0.026), bolt_col)


# Builds a static merged curbside rural mailbox (post, brace, arched tunnel box, door & red flag).
static func add_rural_mailbox_static(
	mb: RefCounted, xf: Transform3D,
	box_color: Color, flag_up: bool
) -> void:
	add_rural_mailbox_body(mb, xf, box_color, false)
	# Static closed door at front (+Z = +0.24).
	var door_xf := xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.01, 0.24))
	append_mailbox_door_geometry(mb, door_xf, box_color)
	# Static red signal flag at side (+X = +0.118, Y = 1.11, Z = +0.12).
	var flag_rot := Basis(Vector3.RIGHT, -PI * 0.5 if flag_up else 0.0)
	var flag_xf := xf * Transform3D(flag_rot, Vector3(0.118, 1.11, 0.12))
	append_mailbox_flag_geometry(mb, flag_xf)


# Builds the timber post, cross-brace, mounting board, and vaulted steel mailbox shell.
# When `hollow_interior` is true (for hero tactile mailboxes), builds a double-walled
# dark interior cavity with a stamped envelope resting inside!
static func add_rural_mailbox_body(
	mb: RefCounted, xf: Transform3D,
	box_color: Color, hollow_interior: bool
) -> void:
	var post_col := Color("#5D4129")
	var post_top := Color("#745337")
	var trim_col := box_color.darkened(0.18)
	var inside_col := Color("#2B3038")

	# 4x4 chamfered cedar post & 45-degree front diagonal brace.
	var post_xf := xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.06))
	mb.add_bevel_box_y(post_xf, 0.10, -0.05, 0.96, 0.10, 0.014, post_col, post_top)
	mb.add_tube(
		PackedVector3Array([
			xf * Vector3(0.0, 0.68, -0.02),
			xf * Vector3(0.0, 0.96, 0.15),
		]),
		PackedFloat32Array([0.036, 0.036]),
		4, post_col, post_top, false, true, true
	)
	# Horizontal cedar mounting board.
	mb.add_bevel_box_y(xf, 0.18, 0.96, 1.00, 0.44, 0.010, post_col, post_top)
	# Rolled steel bottom crimp rails.
	for sx: float in [-0.104, 0.104]:
		mb.add_box_y(xf * Transform3D(Basis.IDENTITY, Vector3(sx, 0.0, 0.0)), 0.018, 0.995, 1.015, 0.48, trim_col)

	# Arched mailbox tunnel profile: 7 points from bottom-left (-0.11, 1.00) over arch crown (0, 1.25) to (+0.11, 1.00).
	var arch_segs := 5
	var outer_prof := PackedVector2Array()
	outer_prof.append(Vector2(-0.11, 1.00))
	for a in arch_segs + 1:
		var ang := PI - PI * float(a) / float(arch_segs)
		outer_prof.append(Vector2(cos(ang) * 0.11, 1.14 + sin(ang) * 0.11))
	outer_prof.append(Vector2(0.11, 1.00))

	var z_back := -0.24
	var z_front := 0.24
	var p_count := outer_prof.size()

	# Outer curved walls & floor pan.
	for i in p_count - 1:
		var a2 := outer_prof[i]
		var b2 := outer_prof[i + 1]
		var seg_d := b2 - a2
		var out_local := Vector3(-seg_d.y, seg_d.x, 0.0).normalized()
		var v0 := xf * Vector3(a2.x, a2.y, z_back)
		var v1 := xf * Vector3(a2.x, a2.y, z_front)
		var v2 := xf * Vector3(b2.x, b2.y, z_front)
		var v3 := xf * Vector3(b2.x, b2.y, z_back)
		mb.add_flat_quad(v0, v1, v2, v3, (xf.basis * out_local).normalized(), box_color, 0.96, 1.02)

	# Bottom pan of steel box.
	mb.add_flat_quad(
		xf * Vector3(-0.11, 1.00, z_back),
		xf * Vector3(0.11, 1.00, z_back),
		xf * Vector3(0.11, 1.00, z_front),
		xf * Vector3(-0.11, 1.00, z_front),
		-(xf.basis * Vector3.UP).normalized(), trim_col, 0.88, 0.88
	)

	# Rear end wall (z = -0.24) closed completely by fan from bottom-center (0, 1.00, -0.24).
	var back_c := xf * Vector3(0.0, 1.00, z_back)
	var back_n := -(xf.basis * Vector3.BACK).normalized()
	for i in p_count - 1:
		var a2 := outer_prof[i]
		var b2 := outer_prof[i + 1]
		mb.add_flat_tri(
			back_c,
			xf * Vector3(a2.x, a2.y, z_back),
			xf * Vector3(b2.x, b2.y, z_back),
			back_n, trim_col
		)

	if hollow_interior:
		# Recessed dark interior cavity + front rim annulus + letter inside!
		var wall_t := 0.012
		var z_in := z_back + 0.015
		var inner_prof := PackedVector2Array()
		inner_prof.append(Vector2(-(0.11 - wall_t), 1.00 + wall_t))
		for a in arch_segs + 1:
			var ang := PI - PI * float(a) / float(arch_segs)
			inner_prof.append(Vector2(cos(ang) * (0.11 - wall_t), 1.14 + sin(ang) * (0.11 - wall_t)))
		inner_prof.append(Vector2(0.11 - wall_t, 1.00 + wall_t))

		var fwd_n := (xf.basis * Vector3.BACK).normalized()
		for i in p_count - 1:
			var ia := inner_prof[i]
			var ib := inner_prof[i + 1]
			var oa := outer_prof[i]
			var ob := outer_prof[i + 1]
			var seg_d := ib - ia
			var in_local := Vector3(seg_d.y, -seg_d.x, 0.0).normalized()
			mb.add_flat_quad(
				xf * Vector3(ia.x, ia.y, z_in),
				xf * Vector3(ia.x, ia.y, z_front),
				xf * Vector3(ib.x, ib.y, z_front),
				xf * Vector3(ib.x, ib.y, z_in),
				(xf.basis * in_local).normalized(), inside_col, 0.85, 0.92
			)
			# Front lip annulus bridging outer wall to inner cavity.
			mb.add_flat_quad(
				xf * Vector3(oa.x, oa.y, z_front),
				xf * Vector3(ob.x, ob.y, z_front),
				xf * Vector3(ib.x, ib.y, z_front),
				xf * Vector3(ia.x, ia.y, z_front),
				fwd_n, trim_col
			)
		# Inner floor & inner back wall.
		mb.add_flat_quad(
			xf * Vector3(-(0.11 - wall_t), 1.00 + wall_t, z_in),
			xf * Vector3(0.11 - wall_t, 1.00 + wall_t, z_in),
			xf * Vector3(0.11 - wall_t, 1.00 + wall_t, z_front),
			xf * Vector3(-(0.11 - wall_t), 1.00 + wall_t, z_front),
			(xf.basis * Vector3.UP).normalized(), inside_col, 0.90, 0.95
		)
		var in_back_c := xf * Vector3(0.0, 1.00 + wall_t, z_in)
		for i in p_count - 1:
			var ia := inner_prof[i]
			var ib := inner_prof[i + 1]
			mb.add_flat_tri(
				in_back_c,
				xf * Vector3(ia.x, ia.y, z_in),
				xf * Vector3(ib.x, ib.y, z_in),
				fwd_n, inside_col
			)
		# Stamped cream letter lying at a gentle angle inside the hollow mailbox!
		var env_xf := xf * Transform3D(Basis(Vector3.UP, 0.14), Vector3(0.0, 1.018, 0.03))
		mb.add_box_y(env_xf, 0.125, 0.0, 0.011, 0.21, Color("#F6F2E4"))
		mb.add_box_y(env_xf * Transform3D(Basis.IDENTITY, Vector3(0.038, 0.0, 0.072)), 0.026, 0.011, 0.013, 0.030, Color("#3F8FD9"))


# Appends arched mailbox door geometry around door hinge origin (0, 0, 0) = mailbox local (0, 1.01, +0.24).
static func append_mailbox_door_geometry(mb: RefCounted, door_xf: Transform3D, box_color: Color) -> void:
	var door_col := box_color.lightened(0.04)
	var back_col := box_color.darkened(0.22)
	var latch_col := Color("#8A929A")
	var arch_segs := 5
	var prof := PackedVector2Array()
	prof.append(Vector2(-0.106, 0.0))
	for a in arch_segs + 1:
		var ang := PI - PI * float(a) / float(arch_segs)
		prof.append(Vector2(cos(ang) * 0.106, 0.13 + sin(ang) * 0.106))
	prof.append(Vector2(0.106, 0.0))

	var z0 := -0.006
	var z1 := 0.009
	var fn := (door_xf.basis * Vector3.BACK).normalized()
	var fc := door_xf * Vector3(0.0, 0.0, z1)
	var bc := door_xf * Vector3(0.0, 0.0, z0)
	for i in prof.size() - 1:
		var a2 := prof[i]
		var b2 := prof[i + 1]
		mb.add_flat_tri(fc, door_xf * Vector3(a2.x, a2.y, z1), door_xf * Vector3(b2.x, b2.y, z1), fn, door_col)
		mb.add_flat_tri(bc, door_xf * Vector3(a2.x, a2.y, z0), door_xf * Vector3(b2.x, b2.y, z0), -fn, back_col)
		var seg_d := b2 - a2
		var rim_n := (door_xf.basis * Vector3(-seg_d.y, seg_d.x, 0.0)).normalized()
		mb.add_flat_quad(
			door_xf * Vector3(a2.x, a2.y, z0),
			door_xf * Vector3(a2.x, a2.y, z1),
			door_xf * Vector3(b2.x, b2.y, z1),
			door_xf * Vector3(b2.x, b2.y, z0),
			rim_n, back_col
		)
	mb.add_flat_quad(
		door_xf * Vector3(-0.106, 0.0, z0),
		door_xf * Vector3(0.106, 0.0, z0),
		door_xf * Vector3(0.106, 0.0, z1),
		door_xf * Vector3(-0.106, 0.0, z1),
		-(door_xf.basis * Vector3.UP).normalized(), back_col
	)
	# Rolled front pull-tab latch at door-local (0.0, 0.21, +0.022).
	mb.add_box(door_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.21, 0.020)), Vector3(0.044, 0.020, 0.024), latch_col)
	# Bottom hinge knuckle barrel.
	mb.add_box(door_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.004, 0.002)), Vector3(0.12, 0.014, 0.016), latch_col)


# Appends red signal flag geometry around pivot origin (0, 0, 0) = mailbox local (+0.118, 1.11, +0.12).
# Rest angle (0 deg) points forward along +Z; rotating -90 deg around +X raises flag upright (+Y).
static func append_mailbox_flag_geometry(mb: RefCounted, flag_xf: Transform3D) -> void:
	var red_flag := Color("#E23B2B")
	var boss_col := Color("#D9B44A")
	# Brass side pivot stud.
	mb.add_box(flag_xf * Transform3D(Basis.IDENTITY, Vector3(0.002, 0.0, 0.0)), Vector3(0.018, 0.028, 0.028), boss_col)
	# Flag stem extending forward along +Z.
	mb.add_box(flag_xf * Transform3D(Basis.IDENTITY, Vector3(0.007, 0.0, 0.082)), Vector3(0.009, 0.020, 0.180), red_flag)
	# Flag pennant paddle at tip.
	mb.add_box(flag_xf * Transform3D(Basis.IDENTITY, Vector3(0.007, 0.032, 0.138)), Vector3(0.010, 0.048, 0.070), red_flag.lightened(0.05))


# Builds a classic US blue municipal corner mail drop-box (0.52 x 0.48 x 1.18 m).
static func add_postal_dropbox(mb: RefCounted, xf: Transform3D, include_static_chute := true) -> void:
	var blue_main := Color("#2B5B9E")
	var blue_dark := Color("#1E4276")
	var blue_top := Color("#396EB8")
	var card_col := Color("#F4F1E6")
	var stripe_red := Color("#D83B2D")
	var throat_dark := Color("#19202B")

	# Four splayed corner legs with bolted foot flanges.
	for sx: float in [-0.21, 0.21]:
		for sz: float in [-0.19, 0.19]:
			var l_xf := xf * Transform3D(Basis.IDENTITY, Vector3(sx, 0.0, sz))
			mb.add_bevel_box_y(l_xf, 0.08, -0.05, 0.02, 0.08, 0.01, blue_dark, blue_main)
			mb.add_box_y(l_xf, 0.055, 0.02, 0.17, 0.055, blue_dark)

	# Main lower cabinet body (y = 0.16..0.92).
	mb.add_bevel_box_y(xf, 0.52, 0.16, 0.93, 0.48, 0.018, blue_main, blue_top)
	# Recessed dark letter-slot throat on upper front face (so pulling tactile chute open shows a real slot!).
	mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.93, 0.21)), Vector3(0.38, 0.15, 0.075), throat_dark)

	# Vaulted domed hood (y = 0.92..1.18) swept front-to-back across X.
	var hood_segs := 5
	for i in hood_segs:
		var a0 := PI * float(i) / float(hood_segs)
		var a1 := PI * float(i + 1) / float(hood_segs)
		var z0 := -cos(a0) * 0.24
		var y0 := 0.92 + sin(a0) * 0.25
		var z1 := -cos(a1) * 0.24
		var y1 := 0.92 + sin(a1) * 0.25
		var out_l := Vector3(0.0, sin((a0 + a1) * 0.5), -cos((a0 + a1) * 0.5)).normalized()
		mb.add_flat_quad(
			xf * Vector3(-0.26, y0, z0),
			xf * Vector3(0.26, y0, z0),
			xf * Vector3(0.26, y1, z1),
			xf * Vector3(-0.26, y1, z1),
			(xf.basis * out_l).normalized(), blue_top
		)
		# Close left & right arched gable cheeks of hood.
		var hc_l := xf * Vector3(-0.26, 0.92, 0.0)
		var hc_r := xf * Vector3(0.26, 0.92, 0.0)
		mb.add_flat_tri(hc_l, xf * Vector3(-0.26, y0, z0), xf * Vector3(-0.26, y1, z1), -(xf.basis * Vector3.RIGHT).normalized(), blue_main)
		mb.add_flat_tri(hc_r, xf * Vector3(0.26, y0, z0), xf * Vector3(0.26, y1, z1), (xf.basis * Vector3.RIGHT).normalized(), blue_main)

	# Front collection schedule card & red/white postal eagle-stripe bar.
	mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, 0.244)), Vector3(0.26, 0.20, 0.012), card_col)
	mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.76, 0.244)), Vector3(0.42, 0.032, 0.012), stripe_red)
	mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.792, 0.244)), Vector3(0.42, 0.022, 0.012), card_col)

	if include_static_chute:
		var chute_xf := xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.85, 0.255))
		append_dropbox_chute_geometry(mb, chute_xf)


# Appends pull-down letter chute hopper around hinge origin (0, 0, 0) = dropbox local (0.0, 0.85, +0.255).
static func append_dropbox_chute_geometry(mb: RefCounted, chute_xf: Transform3D) -> void:
	var blue_chute := Color("#356BB3")
	var baffle_col := Color("#7D8690")
	var handle_col := Color("#D5DCE2")
	# Front tilted hopper face.
	mb.add_bevel_box_y(chute_xf, 0.36, 0.0, 0.165, 0.036, 0.008, blue_chute, blue_chute.lightened(0.08))
	# Left & right hopper side wings & anti-theft inner mail shelf baffle (visible when pulled open!).
	for sx: float in [-0.165, 0.165]:
		mb.add_box(chute_xf * Transform3D(Basis.IDENTITY, Vector3(sx, 0.075, -0.048)), Vector3(0.016, 0.13, 0.095), baffle_col)
	mb.add_box(chute_xf * Transform3D(Basis(Vector3.RIGHT, 0.38), Vector3(0.0, 0.045, -0.048)), Vector3(0.32, 0.014, 0.095), baffle_col)
	# Chrome pull handle bar at chute-local (0.0, 0.145, +0.038).
	mb.add_box(chute_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.145, 0.036)), Vector3(0.16, 0.022, 0.028), handle_col)


# Builds a tapered creosote timber utility pole with double crossarms, steel V-braces,
# porcelain insulators, and optional pole-top transformer. Returns the 5 world-space
# insulator wire tie points [upper_0, upper_1, upper_2, lower_0, lower_1].
static func add_utility_pole(mb: RefCounted, xf: Transform3D, has_transformer: bool) -> PackedVector3Array:
	var pole_dark := Color("#4A301D")
	var pole_mid := Color("#5F3F27")
	var arm_col := Color("#4E331F")
	var steel := Color("#838B94")
	var steel_dark := Color("#5B626B")
	var ins_teal := Color("#71B8C4")
	var ins_porc := Color("#E8EEF0")

	# Tapered 8-sided timber shaft (y = -0.06..7.36 m) + galvanized base kick-band.
	mb.add_lathe(xf, [
		[-0.06, 0.148, pole_dark],
		[0.02, 0.146, steel_dark],
		[0.34, 0.144, steel],
		[0.35, 0.142, pole_mid],
		[4.20, 0.122, pole_mid],
		[7.28, 0.102, pole_mid],
		[7.38, 0.040, pole_dark],
	], 8, pole_mid, true, false, true)

	# Alternating steel pole-climbing steps (y = 2.6..5.3 m, safe above pedestrian reach).
	for st in 6:
		var sy := 2.60 + float(st) * 0.52
		var side_s := -1.0 if (st % 2 == 0) else 1.0
		mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(side_s * 0.16, sy, 0.0)), Vector3(0.11, 0.022, 0.022), steel_dark)

	# Crossarms run along local +-Z (perpendicular to street/wires along +-X!).
	# Upper primary crossarm at y = 6.94 m, lower secondary crossarm at y = 6.30 m.
	var arm_specs := [
		[6.94, 1.62, 0.112],
		[6.30, 1.36, 0.116],
	]
	for ai in arm_specs.size():
		var spec: Array = arm_specs[ai]
		var ay := float(spec[0])
		var span_z := float(spec[1])
		var off_x := float(spec[2])
		var arm_xf := xf * Transform3D(Basis.IDENTITY, Vector3(off_x, 0.0, 0.0))
		mb.add_bevel_box_y(arm_xf, 0.095, ay - 0.055, ay + 0.055, span_z, 0.012, pole_dark, arm_col)
		# Through-bolt plate & twin diagonal galvanized steel V-braces attached cleanly to pole.
		mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, ay, 0.0)), Vector3(0.30, 0.036, 0.036), steel)
		for sz_s: float in [-1.0, 1.0]:
			mb.add_tube(
				PackedVector3Array([
					xf * Vector3(off_x * 0.85, ay - 0.44, 0.0),
					xf * Vector3(off_x * 0.95, ay - 0.03, sz_s * span_z * 0.36),
				]),
				PackedFloat32Array([0.014, 0.014]),
				4, steel_dark, steel, false, true, true
			)

	# Optional pole-top cylindrical distribution transformer mounted on block-interior side (-Z).
	if has_transformer:
		var tr_xf := xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.30))
		mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 5.44, -0.15)), Vector3(0.09, 0.06, 0.24), steel_dark)
		mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 4.98, -0.15)), Vector3(0.09, 0.06, 0.24), steel_dark)
		mb.add_lathe(tr_xf, [
			[4.84, 0.205, steel_dark],
			[4.90, 0.215, steel],
			[5.54, 0.215, steel],
			[5.60, 0.225, steel_dark],
			[5.64, 0.195, ins_porc],
		], 10, steel, true, true, true)
		# Two high-voltage ceramic bushings & vertical pole riser conduit.
		for bx: float in [-0.08, 0.08]:
			var bush_xf := tr_xf * Transform3D(Basis.IDENTITY, Vector3(bx, 0.0, 0.0))
			mb.add_lathe(bush_xf, [[5.62, 0.034], [5.78, 0.026], [5.83, 0.016]], 6, ins_porc, false, false, true)
		mb.add_box_y(xf * Transform3D(Basis.IDENTITY, Vector3(-0.125, 0.0, -0.05)), 0.032, 0.0, 5.50, 0.032, steel_dark)

	# Five ceramic pin insulators (3 upper, 2 lower) returning exact world tie centers.
	var ties := PackedVector3Array()
	var upper_zs := [-0.68, -0.06, 0.68]
	for uz: float in upper_zs:
		var i_xf := xf * Transform3D(Basis.IDENTITY, Vector3(0.112, 0.0, uz))
		mb.add_lathe(i_xf, [
			[6.99, 0.022, steel_dark],
			[7.03, 0.044, ins_teal],
			[7.08, 0.030, ins_teal],
			[7.13, 0.038, ins_porc],
		], 6, ins_teal, false, false, true)
		ties.append(i_xf * Vector3(0.0, 7.10, 0.0))

	var lower_zs := [-0.52, 0.52]
	for lz: float in lower_zs:
		var i_xf := xf * Transform3D(Basis.IDENTITY, Vector3(0.116, 0.0, lz))
		mb.add_lathe(i_xf, [
			[6.35, 0.020, steel_dark],
			[6.39, 0.040, ins_porc],
			[6.46, 0.032, ins_teal],
		], 6, ins_porc, false, false, true)
		ties.append(i_xf * Vector3(0.0, 6.44, 0.0))

	return ties


# Strings catenary-sagging overhead wires between matching insulator tie points of two poles.
static func add_wire_span(
	mb: RefCounted, ties_a: PackedVector3Array, ties_b: PackedVector3Array, sag_scale := 1.0
) -> void:
	var wire_dark := Color("#23262D")
	var wire_mid := Color("#323640")
	var count := mini(ties_a.size(), ties_b.size())
	var segs := 6
	for w in count:
		var pa := ties_a[w]
		var pb := ties_b[w]
		var span := pa.distance_to(pb)
		if span < 1.0:
			continue
		var base_sag := clampf(span * 0.0155, 0.20, 0.58) * sag_scale * (1.12 if w >= 3 else 1.0)
		var pts := PackedVector3Array()
		var rads := PackedFloat32Array()
		var r_wire := 0.017 if w < 3 else 0.015
		for s in segs + 1:
			var t := float(s) / float(segs)
			var sag := 4.0 * t * (1.0 - t) * base_sag
			var p := pa.lerp(pb, t) - Vector3(0.0, sag, 0.0)
			pts.append(p)
			rads.append(r_wire)
		mb.add_tube(pts, rads, 4, wire_dark, wire_mid, false, false, false)


# Builds either a gooseneck boulevard lamp post (style 0) or a heritage acorn park lamp (style 1),
# emitting its glowing glass globe into SURF_LANTERN for O(1) `set_night(on)` toggling!
static func add_lamp_post(mb: RefCounted, xf: Transform3D, style := 0) -> void:
	var brass := Color("#D9B44A")
	var globe_amber := Color("#F4C86A")
	var globe_core := Color("#FFFCE6")

	if posmod(style, 2) == 0:
		# Style 0: Classic Suburban Gooseneck Boulevard Lamp (height 4.54 m).
		var iron := Color("#2B4336")
		var iron_dark := Color("#1E3027")
		var hood_inner := Color("#F7F1DC")

		# Octagonal fluted cast-iron pedestal & tapered round column.
		mb.add_lathe(xf, [
			[-0.05, 0.185, iron_dark],
			[0.08, 0.175, iron],
			[0.14, 0.145, iron],
			[0.68, 0.112, iron],
			[0.76, 0.128, brass],
			[0.83, 0.082, iron],
		], 8, iron, false, false, true)

		mb.add_lathe(xf, [
			[0.82, 0.074, iron],
			[2.40, 0.060, iron],
			[3.84, 0.050, iron],
			[3.90, 0.066, brass],
			[3.96, 0.048, iron],
		], 8, iron, true, false, true)

		# Curved 6-segment shepherd's-crook arm arching forward (+Z) toward sidewalk.
		mb.add_tube(
			PackedVector3Array([
				xf * Vector3(0.0, 3.94, 0.0),
				xf * Vector3(0.0, 4.30, 0.06),
				xf * Vector3(0.0, 4.50, 0.20),
				xf * Vector3(0.0, 4.54, 0.38),
				xf * Vector3(0.0, 4.44, 0.51),
				xf * Vector3(0.0, 4.26, 0.55),
			]),
			PackedFloat32Array([0.044, 0.038, 0.034, 0.032, 0.030, 0.032]),
			6, iron, iron_dark, true, false, true
		)

		# Radial bell reflector hood & brass top finial at (0, 4.24, +0.55).
		var lamp_xf := xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.55))
		mb.add_lathe(lamp_xf, [
			[4.18, 0.215, iron],
			[4.24, 0.115, iron],
			[4.28, 0.052, brass],
			[4.34, 0.012, brass],
		], 10, iron, true, false, true)
		# Warm cream inner reflector disc facing downward around globe neck.
		mb.add_lathe(lamp_xf, [[4.178, 0.08], [4.182, 0.205]], 10, hood_inner, false, true, false)

		# Teardrop emissive glass lantern globe in SURF_LANTERN (raw unshaded gradient colors).
		mb.add_lathe(lamp_xf, [
			[3.92, 0.018, globe_amber, true],
			[3.97, 0.088, globe_core, true],
			[4.07, 0.124, globe_core, true],
			[4.16, 0.096, globe_amber, true],
			[4.20, 0.064, globe_amber, true],
		], 10, globe_core, true, true, true, MeshBuilder.SURF_LANTERN)
	else:
		# Style 1: Heritage Acorn Post-Top Park Lamp (height 3.68 m).
		var iron := Color("#323842")
		var iron_dark := Color("#23272F")

		mb.add_lathe(xf, [
			[-0.05, 0.180, iron_dark],
			[0.10, 0.168, iron],
			[0.72, 0.108, iron],
			[0.80, 0.124, brass],
			[0.88, 0.076, iron],
			[2.98, 0.056, iron],
			[3.05, 0.092, brass],
			[3.13, 0.118, iron_dark],
		], 8, iron, false, false, true)

		# Upright faceted acorn emissive lantern globe in SURF_LANTERN.
		mb.add_lathe(xf, [
			[3.12, 0.098, globe_amber, true],
			[3.22, 0.142, globe_core, true],
			[3.36, 0.146, globe_core, true],
			[3.48, 0.106, globe_amber, true],
			[3.53, 0.056, globe_amber, true],
		], 10, globe_core, true, true, true, MeshBuilder.SURF_LANTERN)

		# Four slender dark-iron corner lantern cage ribs & spire finial cap.
		for ci in 4:
			var cang := TAU * float(ci) / 4.0 + PI * 0.25
			var cdir := Vector3(cos(cang), 0.0, sin(cang))
			mb.add_tube(
				PackedVector3Array([
					xf * (cdir * 0.114 + Vector3(0.0, 3.12, 0.0)),
					xf * (cdir * 0.152 + Vector3(0.0, 3.30, 0.0)),
					xf * (cdir * 0.112 + Vector3(0.0, 3.52, 0.0)),
				]),
				PackedFloat32Array([0.011, 0.011, 0.011]),
				4, iron_dark, iron, false, false, false
			)
		mb.add_lathe(xf, [
			[3.51, 0.132, iron_dark],
			[3.58, 0.052, iron],
			[3.68, 0.008, brass],
		], 8, iron, false, true, true)


# Builds either a slatted municipal park litter bin (style 0) or a fluted galvanized
# curbside steel trash can (style 1). When `include_lid == false` on style 1, builds
# a hollow dark interior drum so lifting the tactile lid shows the inside of the can!
static func add_refuse_can(
	mb: RefCounted, xf: Transform3D,
	style := 0, include_lid := true
) -> void:
	if posmod(style, 2) == 0:
		# Style 0: Slatted Wood & Dark-Green Iron Municipal Park Litter Receptacle.
		var iron := Color("#2B4336")
		var liner := Color("#20242A")
		var slat_a := Color("#A25E30")
		var slat_b := Color("#8D4F26")

		mb.add_lathe(xf, [
			[-0.04, 0.22, iron],
			[0.05, 0.22, iron],
			[0.06, 0.192, liner],
			[0.72, 0.198, liner],
		], 10, liner, false, false, true)
		# Bottom and top dark-green iron retaining hoops.
		mb.add_lathe(xf, [[0.08, 0.232], [0.13, 0.232]], 10, iron, true, true, true)
		mb.add_lathe(xf, [[0.67, 0.238], [0.73, 0.238]], 10, iron, true, true, true)

		# Ten vertical beveled oak slats around liner drum.
		for si in 10:
			var ang := TAU * float(si) / 10.0
			var s_xf := xf * Transform3D(Basis(Vector3.UP, -ang), Vector3(cos(ang) * 0.216, 0.0, sin(ang) * 0.216))
			var sc := slat_a if (si % 2 == 0) else slat_b
			mb.add_box_y(s_xf, 0.032, 0.06, 0.74, 0.095, sc)

		# Four arched hood uprights & domed rain cover leaving open 360-degree throw-in throat.
		for hi in 4:
			var hang := TAU * float(hi) / 4.0 + PI * 0.25
			var hdir := Vector3(cos(hang), 0.0, sin(hang))
			mb.add_tube(
				PackedVector3Array([
					xf * (hdir * 0.224 + Vector3(0.0, 0.72, 0.0)),
					xf * (hdir * 0.210 + Vector3(0.0, 0.89, 0.0)),
				]),
				PackedFloat32Array([0.016, 0.015]),
				4, iron, iron, false, false, false
			)
		mb.add_lathe(xf, [
			[0.87, 0.246, iron],
			[0.94, 0.160, iron],
			[0.98, 0.035, Color("#D9B44A")],
		], 10, iron, true, true, true)
	else:
		# Style 1: Fluted Galvanized Curbside Steel Trash Can.
		var galv := Color("#9BA3AB")
		var galv_rib := Color("#7C848E")
		var galv_dark := Color("#5F666E")
		var cavity := Color("#23272D")

		if include_lid:
			mb.add_lathe(xf, [
				[-0.04, 0.195, galv_dark],
				[0.04, 0.198, galv],
				[0.69, 0.224, galv],
				[0.72, 0.236, galv_rib],
			], 12, galv, false, false, true)
		else:
			# Outer drum + rolled rim + deep hollow dark cavity for hero tactile lid!
			mb.add_lathe(xf, [
				[-0.04, 0.195, galv_dark],
				[0.04, 0.198, galv],
				[0.69, 0.224, galv],
				[0.72, 0.236, galv_rib],
				[0.72, 0.204, galv_dark],
				[0.10, 0.180, cavity],
			], 12, galv, false, false, true)

		# Twelve vertical cartoon corrugation ribs & two side carry handles.
		for ri in 12:
			var rang := TAU * float(ri) / 12.0
			var r_xf := xf * Transform3D(Basis(Vector3.UP, -rang), Vector3(cos(rang) * 0.214, 0.0, sin(rang) * 0.214))
			mb.add_box_y(r_xf, 0.020, 0.07, 0.67, 0.026, galv_rib)
		for side_s: float in [-1.0, 1.0]:
			mb.add_tube(
				PackedVector3Array([
					xf * Vector3(side_s * 0.218, 0.59, -0.055),
					xf * Vector3(side_s * 0.258, 0.57, -0.045),
					xf * Vector3(side_s * 0.258, 0.57, 0.045),
					xf * Vector3(side_s * 0.218, 0.59, 0.055),
				]),
				PackedFloat32Array([0.011, 0.011, 0.011, 0.011]),
				4, galv_dark, galv_rib, false, false, false
			)

		if include_lid:
			var tilt := Basis(Vector3.BACK, deg_to_rad(2.5))
			var lid_xf := xf * Transform3D(tilt, Vector3(0.0, 0.72, -0.225))
			append_trash_lid_geometry(mb, lid_xf)


# Appends stepped conical galvanized trash can lid around rear rim hinge origin (0, 0, 0)
# = can local (0.0, 0.72, -0.225), so lid center sits at lid-local (0.0, 0.0, +0.225).
static func append_trash_lid_geometry(mb: RefCounted, lid_xf: Transform3D) -> void:
	var galv := Color("#A4ACB4")
	var galv_dark := Color("#6E7680")
	var c_xf := lid_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.225))
	mb.add_lathe(c_xf, [
		[-0.015, 0.244, galv_dark],
		[0.022, 0.242, galv],
		[0.055, 0.175, galv],
		[0.088, 0.085, galv],
		[0.095, 0.0, galv],
	], 12, galv, false, true, false)
	# Top central U-handle loop along +-X.
	mb.add_tube(
		PackedVector3Array([
			c_xf * Vector3(-0.065, 0.085, 0.0),
			c_xf * Vector3(-0.055, 0.132, 0.0),
			c_xf * Vector3(0.055, 0.132, 0.0),
			c_xf * Vector3(0.065, 0.085, 0.0),
		]),
		PackedFloat32Array([0.012, 0.012, 0.012, 0.012]),
		5, galv_dark, galv, false, false, false
	)


# Builds a cantilevered barrel-vault suburban bus shelter (3.06 m wide x 1.18 m deep x 2.50 m tall)
# facing +Z toward the sidewalk, complete with full-thickness vaulted roof & soffit, double-sided
# lower wainscoting, framed translucent glass windscreens with cartoon glint bars, cantilevered
# cedar waiting bench, and transit route drum clevis mounts.
static func add_bus_shelter(mb: RefCounted, xf: Transform3D, include_static_drum := false) -> void:
	var steel_teal := Color("#2B5C68")
	var steel_dark := Color("#1E424B")
	var panel_fill := Color("#396F7C")
	var roof_top := Color("#326977")
	var soffit := Color("#EAE5D7")
	var stripe_yel := Color("#FED90F")
	var stripe_org := Color("#E0672B")
	var wood := Color("#BA6D36")
	var wood_top := wood.lightened(0.08)
	var glint := Color("#F4F9FD")
	var glass_tint := Color(0.56, 0.79, 0.94, 0.30)

	# Four corner tubular columns + two intermediate rear mullions + bolted base plates.
	var posts := [
		Vector2(-1.46, -0.50),
		Vector2(1.46, -0.50),
		Vector2(-1.46, 0.50),
		Vector2(1.46, 0.50),
		Vector2(-0.48, -0.50),
		Vector2(0.48, -0.50),
	]
	for p2: Vector2 in posts:
		var p_xf := xf * Transform3D(Basis.IDENTITY, Vector3(p2.x, 0.0, p2.y))
		mb.add_bevel_box_y(p_xf, 0.15, -0.05, 0.025, 0.15, 0.012, steel_dark, steel_teal)
		mb.add_lathe(p_xf, [[0.02, 0.048], [2.25, 0.048]], 8, steel_teal, true, false, true)

	# Front & rear horizontal roof header beams & side tie beams.
	mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.24, 0.50)), Vector3(3.04, 0.09, 0.09), steel_dark)
	mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.24, -0.50)), Vector3(3.04, 0.09, 0.09), steel_dark)
	for sx: float in [-1.46, 1.46]:
		mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(sx, 2.24, 0.0)), Vector3(0.09, 0.09, 1.08), steel_dark)

	# Bold Springfield yellow & orange transit stripe across front header fascia (+Z = +0.555).
	mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.255, 0.552)), Vector3(2.96, 0.036, 0.018), stripe_yel)
	mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.222, 0.552)), Vector3(2.96, 0.024, 0.018), stripe_org)

	# Full-thickness 6-segment barrel-vaulted roof (y = 2.26..2.50, z = -0.60..+0.60, width = 3.12 m):
	# separate outer roof deck, inner cream soffit, front/back drip edges, and closed arched end gables.
	var arch_n := 6
	var half_w := 1.56
	var thick := 0.055
	var z_pts := PackedFloat32Array()
	var y_in := PackedFloat32Array()
	var y_out := PackedFloat32Array()
	for i in arch_n + 1:
		var t := float(i) / float(arch_n)
		var z_val := lerpf(-0.60, 0.60, t)
		var arch_h := 4.0 * t * (1.0 - t) * 0.19
		z_pts.append(z_val)
		y_in.append(2.26 + arch_h)
		y_out.append(2.26 + arch_h + thick)

	for i in arch_n:
		var z0 := z_pts[i]
		var z1 := z_pts[i + 1]
		var yi0 := y_in[i]
		var yi1 := y_in[i + 1]
		var yo0 := y_out[i]
		var yo1 := y_out[i + 1]
		var dz := z1 - z0
		var dy := yo1 - yo0
		var up_n := (xf.basis * Vector3(0.0, dz, -dy)).normalized()
		# Outer steel roof sheet.
		mb.add_flat_quad(
			xf * Vector3(-half_w, yo0, z0),
			xf * Vector3(half_w, yo0, z0),
			xf * Vector3(half_w, yo1, z1),
			xf * Vector3(-half_w, yo1, z1),
			up_n, roof_top
		)
		# Inner cream ceiling soffit (visible when standing or sitting inside shelter!).
		mb.add_flat_quad(
			xf * Vector3(-half_w, yi0, z0),
			xf * Vector3(half_w, yi0, z0),
			xf * Vector3(half_w, yi1, z1),
			xf * Vector3(-half_w, yi1, z1),
			-up_n, soffit
		)
		# Left & right arched gable fascia walls.
		mb.add_flat_quad(
			xf * Vector3(-half_w, yi0, z0),
			xf * Vector3(-half_w, yi1, z1),
			xf * Vector3(-half_w, yo1, z1),
			xf * Vector3(-half_w, yo0, z0),
			-(xf.basis * Vector3.RIGHT).normalized(), steel_teal
		)
		mb.add_flat_quad(
			xf * Vector3(half_w, yi0, z0),
			xf * Vector3(half_w, yi1, z1),
			xf * Vector3(half_w, yo1, z1),
			xf * Vector3(half_w, yo0, z0),
			(xf.basis * Vector3.RIGHT).normalized(), steel_teal
		)
		# Four standing-seam arch ribs on top of roof.
		for rx_rib: float in [-1.46, -0.48, 0.48, 1.46]:
			var rib_mid := Vector3(rx_rib, (yo0 + yo1) * 0.5 + 0.012, (z0 + z1) * 0.5)
			var rib_ang := atan2(yo1 - yo0, z1 - z0)
			mb.add_box(
				xf * Transform3D(Basis(Vector3.RIGHT, -rib_ang), rib_mid),
				Vector3(0.045, 0.026, sqrt(dz * dz + dy * dy) + 0.005),
				steel_dark
			)

	# Close front (+Z = +0.60) and rear (-Z = -0.60) roof drip eaves.
	mb.add_flat_quad(
		xf * Vector3(-half_w, y_in[0], z_pts[0]),
		xf * Vector3(half_w, y_in[0], z_pts[0]),
		xf * Vector3(half_w, y_out[0], z_pts[0]),
		xf * Vector3(-half_w, y_out[0], z_pts[0]),
		-(xf.basis * Vector3.BACK).normalized(), steel_dark
	)
	mb.add_flat_quad(
		xf * Vector3(-half_w, y_in[arch_n], z_pts[arch_n]),
		xf * Vector3(half_w, y_in[arch_n], z_pts[arch_n]),
		xf * Vector3(half_w, y_out[arch_n], z_pts[arch_n]),
		xf * Vector3(-half_w, y_out[arch_n], z_pts[arch_n]),
		(xf.basis * Vector3.BACK).normalized(), steel_dark
	)

	# Rear wall (3 bays between x = -1.46, -0.48, +0.48, +1.46 at z = -0.50).
	var rear_bays := [
		[-1.41, -0.53],
		[-0.43, 0.43],
		[0.53, 1.41],
	]
	for bay: Array in rear_bays:
		var bx0 := float(bay[0])
		var bx1 := float(bay[1])
		var bcx := (bx0 + bx1) * 0.5
		var bw := bx1 - bx0
		# Lower wainscoting rail + double-sided embossed kick panel (y = 0.14..0.78).
		mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(bcx, 0.16, -0.50)), Vector3(bw, 0.05, 0.055), steel_dark)
		mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(bcx, 0.78, -0.50)), Vector3(bw, 0.05, 0.055), steel_dark)
		mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(bcx, 0.47, -0.50)), Vector3(bw, 0.58, 0.030), steel_teal)
		mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(bcx, 0.47, -0.50)), Vector3(bw - 0.12, 0.44, 0.042), panel_fill)
		# Translucent windscreen pane (y = 0.805..2.19) in SURF_GLASS + diagonal cartoon glint ribbon.
		mb.add_box(
			xf * Transform3D(Basis.IDENTITY, Vector3(bcx, 1.50, -0.50)),
			Vector3(bw - 0.02, 1.38, 0.014),
			glass_tint, 1.0, 1.0, MeshBuilder.SURF_GLASS
		)
		var glint_xf := xf * Transform3D(Basis(Vector3.BACK, deg_to_rad(32.0)), Vector3(bcx - 0.06, 1.54, -0.50))
		mb.add_box(glint_xf, Vector3(0.038, 0.52, 0.018), glint)

	# Partial left & right windbreak side panels (z = -0.45..+0.45 at x = +-1.46).
	for sx: float in [-1.46, 1.46]:
		var sw := 0.90
		mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(sx, 0.16, 0.0)), Vector3(0.055, 0.05, sw), steel_dark)
		mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(sx, 0.78, 0.0)), Vector3(0.055, 0.05, sw), steel_dark)
		mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(sx, 0.47, 0.0)), Vector3(0.030, 0.58, sw), steel_teal)
		mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(sx, 0.47, 0.0)), Vector3(0.042, 0.44, sw - 0.12), panel_fill)
		mb.add_box(
			xf * Transform3D(Basis.IDENTITY, Vector3(sx, 1.50, 0.0)),
			Vector3(0.014, 1.38, sw - 0.02),
			glass_tint, 1.0, 1.0, MeshBuilder.SURF_GLASS
		)
		var s_glint := xf * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-32.0)), Vector3(sx, 1.52, 0.04))
		mb.add_box(s_glint, Vector3(0.018, 0.48, 0.036), glint)

	# Cantilevered interior 3-slat cedar waiting bench (x = -0.92..+0.92, y = 0.45, z = -0.40..-0.06).
	for bx: float in [-0.72, 0.0, 0.72]:
		var br_xf := xf * Transform3D(Basis.IDENTITY, Vector3(bx, 0.0, 0.0))
		mb.add_box(br_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.415, -0.26)), Vector3(0.045, 0.040, 0.44), steel_dark)
		mb.add_tube(
			PackedVector3Array([
				br_xf * Vector3(0.0, 0.22, -0.47),
				br_xf * Vector3(0.0, 0.41, -0.10),
			]),
			PackedFloat32Array([0.020, 0.020]),
			4, steel_dark, steel_teal, false, true, true
		)
	for sz: float in [-0.36, -0.24, -0.12]:
		mb.add_bevel_box_y(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, sz)), 1.84, 0.43, 0.464, 0.092, 0.008, wood, wood_top)
	# Lumbar backrest rail against rear mullions.
	mb.add_bevel_box_y(xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.45)), 1.84, 0.66, 0.74, 0.036, 0.007, wood, wood_top)

	# Interior right-hand clevis mounting brackets for rotating 3-sided Transit Route Drum
	# centered at shelter-local (+1.32, 1.36, +0.02)!
	var brass := Color("#D9B44A")
	for by: float in [1.135, 1.585]:
		mb.add_box(xf * Transform3D(Basis.IDENTITY, Vector3(1.39, by, 0.02)), Vector3(0.16, 0.024, 0.042), steel_dark)
		mb.add_lathe(xf * Transform3D(Basis.IDENTITY, Vector3(1.32, 0.0, 0.02)), [[by - 0.018, 0.026], [by + 0.018, 0.026]], 6, brass, false, true, true)

	if include_static_drum:
		var drum_xf := xf * Transform3D(Basis.IDENTITY, Vector3(1.32, 1.36, 0.02))
		append_timetable_drum_geometry(mb, drum_xf)


# Appends the 3-sided triangular Transit Route Map Prism around drum-local (0, 0, 0)
# = shelter-local (+1.32, 1.36, +0.02), spinning about local +Y.
static func append_timetable_drum_geometry(mb: RefCounted, drum_xf: Transform3D) -> void:
	var frame_col := Color("#244C56")
	var card_col := Color("#F6F2E4")
	var brass := Color("#D9B44A")
	var route_cols := [
		Color("#FED90F"),   # Route 1: Yellow Line
		Color("#E0672B"),   # Route 2: Orange Line
		Color("#2F8C74"),   # Route 3: Teal Line
	]

	# Central brass axle spindle & triangular end caps (y = -0.20..+0.20).
	mb.add_lathe(drum_xf, [[-0.225, 0.014], [0.225, 0.014]], 6, brass, true, true, true)
	mb.add_lathe(drum_xf, [
		[-0.20, 0.106, frame_col],
		[-0.175, 0.106, frame_col],
		[0.175, 0.106, frame_col],
		[0.20, 0.106, frame_col],
	], 3, frame_col, false, true, true)

	# Three embossed route-diagram display cards on the three prism faces!
	# For a 3-sided lathe with vertices at angles 0, 120, 240 deg, face midpoints sit at 60, 180, 300 deg
	# at apothem r * cos(60 deg) = 0.106 * 0.5 = 0.053 m.
	var apothem := 0.106 * 0.5
	for fi in 3:
		var mid_ang := TAU * (float(fi) + 0.5) / 3.0
		var out_dir := Vector3(cos(mid_ang), 0.0, sin(mid_ang))
		# Face basis with +Z pointing outward along out_dir and +Y up.
		var right_dir := Vector3.UP.cross(out_dir).normalized()
		var face_basis := Basis(right_dir, Vector3.UP, out_dir)
		var face_xf := drum_xf * Transform3D(face_basis, out_dir * (apothem + 0.003))
		var r_col: Color = route_cols[fi]
		mb.add_box(face_xf, Vector3(0.146, 0.31, 0.006), card_col)
		# Header color banner & schematic transit route line + 3 station stop dots!
		mb.add_box(face_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.122, 0.004)), Vector3(0.132, 0.040, 0.005), r_col)
		mb.add_box(face_xf * Transform3D(Basis.IDENTITY, Vector3(-0.022, -0.020, 0.004)), Vector3(0.014, 0.19, 0.005), r_col)
		mb.add_box(face_xf * Transform3D(Basis.IDENTITY, Vector3(0.012, 0.025, 0.004)), Vector3(0.068, 0.014, 0.005), r_col)
		for stop_y: float in [-0.095, -0.015, 0.065]:
			mb.add_box(face_xf * Transform3D(Basis.IDENTITY, Vector3(-0.022, stop_y, 0.006)), Vector3(0.026, 0.026, 0.005), frame_col)
