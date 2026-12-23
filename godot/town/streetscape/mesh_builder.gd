# Procedural vertex-colored mesh accumulator for batched suburban streetscape blocks
# and lightweight articulated tactile street props.
#
# Every primitive emits closed, watertight triangles with explicit outward normals,
# subtle vertical/directional cartoon shading in vertex colors, and verified Godot
# front-face winding ((v2 - v0).cross(v1 - v0).dot(out_normal) > 0) so CULL_BACK
# renders cleanly from every angle, including underneath and close up in VR.
extends RefCounted

const Soft := preload("res://lib/soft_shapes.gd")
const SURF_OPAQUE := 0
const SURF_LANTERN := 1
const SURF_GLASS := 2
const SURF_COUNT := 3

# What each colour is painted on, as in town/exteriors/batch.gd. Set it before drawing.
var made := {}:
	set(table):
		made = table if Stuff.on() else {}
# Cuts back the edges of every box from now on, as in town/exteriors/batch.gd.
var edge := 0.0
var _own: Array[PackedFloat32Array] = []
var _verts: Array[PackedVector3Array] = []
var _norms: Array[PackedVector3Array] = []
var _cols: Array[PackedColorArray] = []
var _idx: Array[PackedInt32Array] = []


func _init() -> void:
	clear()


func clear() -> void:
	_verts.clear()
	_norms.clear()
	_cols.clear()
	_idx.clear()
	_own.clear()
	for _i in SURF_COUNT:
		_verts.append(PackedVector3Array())
		_norms.append(PackedVector3Array())
		_cols.append(PackedColorArray())
		_idx.append(PackedInt32Array())
		_own.append(PackedFloat32Array())


func is_empty() -> bool:
	for s in SURF_COUNT:
		if not _idx[s].is_empty():
			return false
	return true


func triangle_count() -> int:
	var total := 0
	for s in SURF_COUNT:
		total += _idx[s].size() / 3
	return total


## Everything drawn on this surface since it had `first` corners (corners()) is one piece of what `raw` is painted
## on, with its grain along this axis of the frame. The boxes, lathes and tubes below do this themselves. Call it
## after a shape of your own quads.
func piece(first: int, raw: Color, frame: Basis, along := Vector3.UP, surf := SURF_OPAQUE) -> void:
	if made and _verts[surf].size() > first:
		var word := Stuff.find(made, raw)
		if word:
			Stuff.mark(_own[surf], _verts[surf], first, _verts[surf].size(), Stuff.kind(word.get_slice("/", 0)),
					frame, along, _verts[surf][first], false)


func corners(surf := SURF_OPAQUE) -> int:
	return _verts[surf].size()


# Subtle cartoon directional & ambient-occlusion shading baked into vertex colors
# so flat-lit cartoon palettes still separate bevels, soffits, flutes and undersides.
static func shade(base: Color, world_normal: Vector3, ao := 1.0) -> Color:
	var n := world_normal.normalized()
	var dir_f := 1.0 + 0.055 * maxf(n.y, 0.0) - 0.135 * maxf(-n.y, 0.0) + 0.03 * n.x - 0.02 * n.z
	var f := dir_f * ao
	return Color(
		clampf(base.r * f, 0.0, 1.0),
		clampf(base.g * f, 0.0, 1.0),
		clampf(base.b * f, 0.0, 1.0),
		base.a
	)


func add_tri(
	v0: Vector3, v1: Vector3, v2: Vector3,
	n0: Vector3, n1: Vector3, n2: Vector3,
	c0: Color, c1: Color, c2: Color,
	surf := SURF_OPAQUE
) -> void:
	var face := (v2 - v0).cross(v1 - v0)
	if face.length_squared() < 1e-12:
		return
	var avg_n := n0 + n1 + n2
	var vs: PackedVector3Array = _verts[surf]
	var ns: PackedVector3Array = _norms[surf]
	var cs: PackedColorArray = _cols[surf]
	var is_arr: PackedInt32Array = _idx[surf]
	var base := vs.size()
	vs.append(v0)
	vs.append(v1)
	vs.append(v2)
	ns.append(n0)
	ns.append(n1)
	ns.append(n2)
	cs.append(c0)
	cs.append(c1)
	cs.append(c2)
	if face.dot(avg_n) >= 0.0:
		is_arr.append(base)
		is_arr.append(base + 1)
		is_arr.append(base + 2)
	else:
		is_arr.append(base)
		is_arr.append(base + 2)
		is_arr.append(base + 1)


func add_flat_tri(
	v0: Vector3, v1: Vector3, v2: Vector3,
	out_dir: Vector3, col: Color,
	ao0 := 1.0, ao1 := 1.0, ao2 := 1.0,
	surf := SURF_OPAQUE
) -> void:
	var face := (v2 - v0).cross(v1 - v0)
	if face.length_squared() < 1e-12:
		return
	var flip := face.dot(out_dir) < 0.0
	var fn := (-face if flip else face).normalized()
	add_tri(
		v0, v1, v2,
		fn, fn, fn,
		shade(col, fn, ao0), shade(col, fn, ao1), shade(col, fn, ao2),
		surf
	)


func add_quad(
	v0: Vector3, v1: Vector3, v2: Vector3, v3: Vector3,
	n0: Vector3, n1: Vector3, n2: Vector3, n3: Vector3,
	c0: Color, c1: Color, c2: Color, c3: Color,
	surf := SURF_OPAQUE
) -> void:
	var face := (v2 - v0).cross(v1 - v0) + (v3 - v0).cross(v2 - v0)
	if face.length_squared() < 1e-12:
		return
	var avg_n := n0 + n1 + n2 + n3
	var vs: PackedVector3Array = _verts[surf]
	var ns: PackedVector3Array = _norms[surf]
	var cs: PackedColorArray = _cols[surf]
	var is_arr: PackedInt32Array = _idx[surf]
	var base := vs.size()
	vs.append(v0)
	vs.append(v1)
	vs.append(v2)
	vs.append(v3)
	ns.append(n0)
	ns.append(n1)
	ns.append(n2)
	ns.append(n3)
	cs.append(c0)
	cs.append(c1)
	cs.append(c2)
	cs.append(c3)
	if face.dot(avg_n) >= 0.0:
		is_arr.append(base)
		is_arr.append(base + 1)
		is_arr.append(base + 2)
		is_arr.append(base)
		is_arr.append(base + 2)
		is_arr.append(base + 3)
	else:
		is_arr.append(base)
		is_arr.append(base + 2)
		is_arr.append(base + 1)
		is_arr.append(base)
		is_arr.append(base + 3)
		is_arr.append(base + 2)


# Flat-shaded quad where v0..v1 is typically the lower edge and v2..v3 the upper edge.
func add_flat_quad(
	v0: Vector3, v1: Vector3, v2: Vector3, v3: Vector3,
	out_dir: Vector3, col: Color,
	ao_01 := 1.0, ao_23 := 1.0,
	surf := SURF_OPAQUE
) -> void:
	var face := (v2 - v0).cross(v1 - v0) + (v3 - v0).cross(v2 - v0)
	if face.length_squared() < 1e-12:
		return
	var flip := face.dot(out_dir) < 0.0
	var fn := (-face if flip else face).normalized()
	var c_low := shade(col, fn, ao_01)
	var c_high := shade(col, fn, ao_23)
	add_quad(v0, v1, v2, v3, fn, fn, fn, fn, c_low, c_low, c_high, c_high, surf)


# Closed axis-aligned box centered at xf.origin with dimensions `size`.
func add_box(
	xf: Transform3D, size: Vector3, col: Color,
	ao_low := 0.92, ao_high := 1.0,
	surf := SURF_OPAQUE
) -> void:
	var first := corners(surf)
	if edge > 0.0:
		var rounded: Array = Soft.corners(size.abs() * .5, edge)
		for corner: Array in rounded:
			var up: Vector3 = corner[2]
			var ao := ao_high if up.y > 0.0 else ao_low * 0.94 if up.y < 0.0 else ao_high if corner[1].y > 0.0 else ao_low
			var normal := (xf.basis * up).normalized()
			_verts[surf].append(xf * (corner[1] as Vector3))
			_norms[surf].append(normal)
			_cols[surf].append(shade(col, normal, ao))
		var triangles: PackedInt32Array = Soft.triangles.duplicate()
		if xf.basis.determinant() < 0.0:
			triangles.reverse()
		for i in triangles:
			_idx[surf].append(first + i)
		piece(first, col, xf.basis, Basis.IDENTITY[size.abs().max_axis_index()], surf)
		return
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var p000 := xf * Vector3(-hx, -hy, -hz)
	var p100 := xf * Vector3(hx, -hy, -hz)
	var p101 := xf * Vector3(hx, -hy, hz)
	var p001 := xf * Vector3(-hx, -hy, hz)
	var p010 := xf * Vector3(-hx, hy, -hz)
	var p110 := xf * Vector3(hx, hy, -hz)
	var p111 := xf * Vector3(hx, hy, hz)
	var p011 := xf * Vector3(-hx, hy, hz)

	var nx := (xf.basis * Vector3.RIGHT).normalized()
	var ny := (xf.basis * Vector3.UP).normalized()
	var nz := (xf.basis * Vector3.BACK).normalized()

	add_flat_quad(p001, p101, p111, p011, nz, col, ao_low, ao_high, surf)
	add_flat_quad(p100, p000, p010, p110, -nz, col, ao_low, ao_high, surf)
	add_flat_quad(p101, p100, p110, p111, nx, col, ao_low, ao_high, surf)
	add_flat_quad(p000, p001, p011, p010, -nx, col, ao_low, ao_high, surf)
	add_flat_quad(p010, p110, p111, p011, ny, col, ao_high, ao_high, surf)
	add_flat_quad(p001, p101, p100, p000, -ny, col, ao_low * 0.94, ao_low * 0.94, surf)
	piece(first, col, xf.basis, Basis.IDENTITY[size.max_axis_index()], surf)


# Closed box spanning y0..y1 in xf's local Y, centered on local X and Z.
func add_box_y(
	xf: Transform3D, width: float, y0: float, y1: float, depth: float,
	col: Color, ao_low := 0.92, surf := SURF_OPAQUE
) -> void:
	var mid_xf := xf * Transform3D(Basis.IDENTITY, Vector3(0.0, (y0 + y1) * 0.5, 0.0))
	add_box(mid_xf, Vector3(width, y1 - y0, depth), col, ao_low, 1.0, surf)


# Sculpted cartoon block with 45-degree beveled top rim and closed bottom face.
func add_bevel_box_y(
	xf: Transform3D, width: float, y0: float, y1: float, depth: float,
	bevel: float, side_col: Color, top_col: Color,
	ao_low := 0.90, surf := SURF_OPAQUE
) -> void:
	var b := minf(bevel, minf(width, minf(depth, y1 - y0)) * 0.42)
	if b <= 0.001:
		add_box_y(xf, width, y0, y1, depth, side_col, ao_low, surf)
		return
	var first := corners(surf)
	var hx := width * 0.5
	var hz := depth * 0.5
	var ihx := hx - b
	var ihz := hz - b
	var ym := y1 - b

	var b0 := xf * Vector3(-hx, y0, -hz)
	var b1 := xf * Vector3(hx, y0, -hz)
	var b2 := xf * Vector3(hx, y0, hz)
	var b3 := xf * Vector3(-hx, y0, hz)

	var m0 := xf * Vector3(-hx, ym, -hz)
	var m1 := xf * Vector3(hx, ym, -hz)
	var m2 := xf * Vector3(hx, ym, hz)
	var m3 := xf * Vector3(-hx, ym, hz)

	var t0 := xf * Vector3(-ihx, y1, -ihz)
	var t1 := xf * Vector3(ihx, y1, -ihz)
	var t2 := xf * Vector3(ihx, y1, ihz)
	var t3 := xf * Vector3(-ihx, y1, ihz)

	var nx := (xf.basis * Vector3.RIGHT).normalized()
	var ny := (xf.basis * Vector3.UP).normalized()
	var nz := (xf.basis * Vector3.BACK).normalized()

	# Four vertical walls.
	add_flat_quad(b3, b2, m2, m3, nz, side_col, ao_low, 1.0, surf)
	add_flat_quad(b1, b0, m0, m1, -nz, side_col, ao_low, 1.0, surf)
	add_flat_quad(b2, b1, m1, m2, nx, side_col, ao_low, 1.0, surf)
	add_flat_quad(b0, b3, m3, m0, -nx, side_col, ao_low, 1.0, surf)

	# Four 45-degree chamfer strips.
	var bev_col := side_col.lerp(top_col, 0.55)
	add_flat_quad(m3, m2, t2, t3, (nz + ny).normalized(), bev_col, 1.0, 1.02, surf)
	add_flat_quad(m1, m0, t0, t1, (-nz + ny).normalized(), bev_col, 1.0, 1.02, surf)
	add_flat_quad(m2, m1, t1, t2, (nx + ny).normalized(), bev_col, 1.0, 1.02, surf)
	add_flat_quad(m0, m3, t3, t0, (-nx + ny).normalized(), bev_col, 1.0, 1.02, surf)

	# Top cap & closed bottom cap.
	add_flat_quad(t0, t1, t2, t3, ny, top_col, 1.02, 1.02, surf)
	add_flat_quad(b3, b2, b1, b0, -ny, side_col, ao_low * 0.92, ao_low * 0.92, surf)
	piece(first, side_col, xf.basis, Basis.IDENTITY[Vector3(width, y1 - y0, depth).max_axis_index()], surf)


# Closed rotational lathe along local +Y.
# Each entry in `rings` is [y: float, radius: float] or [y: float, radius: float, color: Color]
# or [y: float, radius: float, color: Color, raw_color: bool].
func add_lathe(
	xf: Transform3D, rings: Array, sides: int, default_col: Color,
	smooth := true, cap_bottom := true, cap_top := true,
	surf := SURF_OPAQUE
) -> void:
	var n_rings := rings.size()
	if n_rings < 2 or sides < 3:
		return

	var ys := PackedFloat32Array()
	var rs := PackedFloat32Array()
	var rcols: Array[Color] = []
	var rraw: Array[bool] = []
	for idx_r in n_rings:
		var item: Array = rings[idx_r]
		ys.append(float(item[0]))
		rs.append(maxf(float(item[1]), 0.0))
		rcols.append(item[2] as Color if item.size() > 2 else default_col)
		rraw.append(bool(item[3]) if item.size() > 3 else false)

	var cos_t := PackedFloat32Array()
	var sin_t := PackedFloat32Array()
	for s in sides:
		var ang := TAU * float(s) / float(sides)
		cos_t.append(cos(ang))
		sin_t.append(sin(ang))

	var up_w := (xf.basis * Vector3.UP).normalized()
	# A post is turned from a length of wood. A lid or a seat is wider than it is high, and cut flat.
	var widest := 0.0
	for r in rs:
		widest = maxf(widest, r)
	var grain := Vector3.UP if absf(ys[-1] - ys[0]) > widest * 2.0 else Vector3.RIGHT
	var first := corners(surf)

	for r in n_rings - 1:
		var y0 := ys[r]
		var y1 := ys[r + 1]
		var rad0 := rs[r]
		var rad1 := rs[r + 1]
		if absf(y1 - y0) < 1e-5 and absf(rad1 - rad0) < 1e-5:
			continue
		var col0 := rcols[r]
		var col1 := rcols[r + 1]
		var raw0 := rraw[r]
		var raw1 := rraw[r + 1]
		var dy := y1 - y0
		var dr := rad1 - rad0
		var slope_len := sqrt(dy * dy + dr * dr)
		var ny_local := -dr / maxf(slope_len, 1e-5)
		var nr_local := dy / maxf(slope_len, 1e-5)
		if dy < 0.0:
			ny_local = -ny_local
			nr_local = -nr_local

		for s in sides:
			var sn := (s + 1) % sides
			var p00 := xf * Vector3(cos_t[s] * rad0, y0, sin_t[s] * rad0)
			var p10 := xf * Vector3(cos_t[sn] * rad0, y0, sin_t[sn] * rad0)
			var p11 := xf * Vector3(cos_t[sn] * rad1, y1, sin_t[sn] * rad1)
			var p01 := xf * Vector3(cos_t[s] * rad1, y1, sin_t[s] * rad1)

			var n_s := (xf.basis * Vector3(cos_t[s] * nr_local, ny_local, sin_t[s] * nr_local)).normalized()
			var n_sn := (xf.basis * Vector3(cos_t[sn] * nr_local, ny_local, sin_t[sn] * nr_local)).normalized()
			var n_mid := (n_s + n_sn).normalized()

			if rad0 <= 0.0004 and rad1 > 0.0004:
				var tip_n := n_mid if not smooth else (n_s + n_sn + up_w * signf(ny_local)).normalized()
				var c_tip := col0 if raw0 else shade(col0, tip_n)
				var c10 := col1 if raw1 else shade(col1, n_sn if smooth else n_mid)
				var c01 := col1 if raw1 else shade(col1, n_s if smooth else n_mid)
				add_tri(p00, p11, p01, tip_n, n_sn if smooth else n_mid, n_s if smooth else n_mid, c_tip, c10, c01, surf)
			elif rad1 <= 0.0004 and rad0 > 0.0004:
				var tip_n := n_mid if not smooth else (n_s + n_sn + up_w * signf(ny_local)).normalized()
				var c00 := col0 if raw0 else shade(col0, n_s if smooth else n_mid)
				var c10 := col0 if raw0 else shade(col0, n_sn if smooth else n_mid)
				var c_tip := col1 if raw1 else shade(col1, tip_n)
				add_tri(p00, p10, p01, n_s if smooth else n_mid, n_sn if smooth else n_mid, tip_n, c00, c10, c_tip, surf)
			elif rad0 > 0.0004 or rad1 > 0.0004:
				if smooth:
					var cs0 := col0 if raw0 else shade(col0, n_s)
					var csn0 := col0 if raw0 else shade(col0, n_sn)
					var csn1 := col1 if raw1 else shade(col1, n_sn)
					var cs1 := col1 if raw1 else shade(col1, n_s)
					add_quad(p00, p10, p11, p01, n_s, n_sn, n_sn, n_s, cs0, csn0, csn1, cs1, surf)
				else:
					var cf0 := col0 if raw0 else shade(col0, n_mid)
					var cf1 := col1 if raw1 else shade(col1, n_mid)
					add_quad(p00, p10, p11, p01, n_mid, n_mid, n_mid, n_mid, cf0, cf0, cf1, cf1, surf)
		piece(first, col0, xf.basis, grain, surf)
		first = corners(surf)

	if cap_bottom and rs[0] > 0.0004:
		var bc := xf * Vector3(0.0, ys[0], 0.0)
		var bn := -up_w
		var bcol := rcols[0] if rraw[0] else shade(rcols[0], bn, 0.88)
		for s in sides:
			var sn := (s + 1) % sides
			var p0 := xf * Vector3(cos_t[s] * rs[0], ys[0], sin_t[s] * rs[0])
			var p1 := xf * Vector3(cos_t[sn] * rs[0], ys[0], sin_t[sn] * rs[0])
			add_tri(bc, p0, p1, bn, bn, bn, bcol, bcol, bcol, surf)
		piece(first, rcols[0], xf.basis, grain, surf)
		first = corners(surf)

	var last := n_rings - 1
	if cap_top and rs[last] > 0.0004:
		var tc := xf * Vector3(0.0, ys[last], 0.0)
		var tn := up_w
		var tcol := rcols[last] if rraw[last] else shade(rcols[last], tn, 1.02)
		for s in sides:
			var sn := (s + 1) % sides
			var p0 := xf * Vector3(cos_t[s] * rs[last], ys[last], sin_t[s] * rs[last])
			var p1 := xf * Vector3(cos_t[sn] * rs[last], ys[last], sin_t[sn] * rs[last])
			add_tri(tc, p1, p0, tn, tn, tn, tcol, tcol, tcol, surf)
		piece(first, rcols[last], xf.basis, grain, surf)


# Sweeps a closed tube with parallel-transported frames along a 3D curve (tree trunks,
# forked branches, curved lamp goosenecks, scrolled bench ironwork, catenary overhead wires).
func add_tube(
	points: PackedVector3Array, radii: PackedFloat32Array, sides: int,
	col_start: Color, col_end: Color,
	smooth := true, cap_start := true, cap_end := true,
	surf := SURF_OPAQUE
) -> void:
	var count := points.size()
	if count < 2 or radii.size() < count or sides < 3:
		return

	var first := corners(surf)
	var tangents := PackedVector3Array()
	tangents.resize(count)
	for i in count:
		var t_dir: Vector3
		if i == 0:
			t_dir = points[1] - points[0]
		elif i == count - 1:
			t_dir = points[count - 1] - points[count - 2]
		else:
			t_dir = points[i + 1] - points[i - 1]
		if t_dir.length_squared() < 1e-10:
			t_dir = Vector3.UP
		tangents[i] = t_dir.normalized()

	var t0 := tangents[0]
	var ref := Vector3.FORWARD if absf(t0.dot(Vector3.UP)) > 0.92 else Vector3.UP
	var u := t0.cross(ref).normalized()
	var v := t0.cross(u).normalized()

	var cos_t := PackedFloat32Array()
	var sin_t := PackedFloat32Array()
	for s in sides:
		var ang := TAU * float(s) / float(sides)
		cos_t.append(cos(ang))
		sin_t.append(sin(ang))

	var ring_pts: Array[PackedVector3Array] = []
	var ring_nrms: Array[PackedVector3Array] = []
	var ring_cols: Array[Color] = []

	for i in count:
		if i > 0:
			var prev_t := tangents[i - 1]
			var cur_t := tangents[i]
			var axis := prev_t.cross(cur_t)
			var axis_len := axis.length()
			if axis_len > 1e-5:
				var angle := atan2(axis_len, clampf(prev_t.dot(cur_t), -1.0, 1.0))
				var rot := Basis(axis / axis_len, angle)
				u = (rot * u).normalized()
			u = (u - cur_t * u.dot(cur_t)).normalized()
			v = cur_t.cross(u).normalized()

		var pts_i := PackedVector3Array()
		var nrms_i := PackedVector3Array()
		pts_i.resize(sides)
		nrms_i.resize(sides)
		var r_val := maxf(radii[i], 0.0)
		var p_mid := points[i]
		for s in sides:
			var radial := (u * cos_t[s] + v * sin_t[s]).normalized()
			pts_i[s] = p_mid + radial * r_val
			nrms_i[s] = radial
		ring_pts.append(pts_i)
		ring_nrms.append(nrms_i)
		var frac := float(i) / float(maxi(count - 1, 1))
		ring_cols.append(col_start.lerp(col_end, frac))

	for i in count - 1:
		var p_a: PackedVector3Array = ring_pts[i]
		var p_b: PackedVector3Array = ring_pts[i + 1]
		var n_a: PackedVector3Array = ring_nrms[i]
		var n_b: PackedVector3Array = ring_nrms[i + 1]
		var c_a := ring_cols[i]
		var c_b := ring_cols[i + 1]
		var r_a := radii[i]
		var r_b := radii[i + 1]
		for s in sides:
			var sn := (s + 1) % sides
			if r_b <= 0.0004 and r_a > 0.0004:
				var fn := ((n_a[s] + n_a[sn]) * 0.5).normalized()
				add_tri(
					p_a[s], p_a[sn], points[i + 1],
					n_a[s] if smooth else fn, n_a[sn] if smooth else fn, tangents[i + 1],
					shade(c_a, n_a[s] if smooth else fn),
					shade(c_a, n_a[sn] if smooth else fn),
					shade(c_b, tangents[i + 1]),
					surf
				)
			elif smooth:
				add_quad(
					p_a[s], p_a[sn], p_b[sn], p_b[s],
					n_a[s], n_a[sn], n_b[sn], n_b[s],
					shade(c_a, n_a[s]), shade(c_a, n_a[sn]),
					shade(c_b, n_b[sn]), shade(c_b, n_b[s]),
					surf
				)
			else:
				var fn := ((n_a[s] + n_a[sn] + n_b[s] + n_b[sn]) * 0.25).normalized()
				var ca := shade(c_a, fn)
				var cb := shade(c_b, fn)
				add_quad(p_a[s], p_a[sn], p_b[sn], p_b[s], fn, fn, fn, fn, ca, ca, cb, cb, surf)

	if cap_start and radii[0] > 0.0004:
		var sn0 := -tangents[0]
		var scol := shade(ring_cols[0], sn0, 0.90)
		var p0s: PackedVector3Array = ring_pts[0]
		for s in sides:
			var sn := (s + 1) % sides
			add_tri(points[0], p0s[s], p0s[sn], sn0, sn0, sn0, scol, scol, scol, surf)

	var last := count - 1
	if cap_end and radii[last] > 0.0004:
		var enl := tangents[last]
		var ecol := shade(ring_cols[last], enl, 1.0)
		var pls: PackedVector3Array = ring_pts[last]
		for s in sides:
			var sn := (s + 1) % sides
			add_tri(points[last], pls[sn], pls[s], enl, enl, enl, ecol, ecol, ecol, surf)
	var along := points[last] - points[0]
	piece(first, col_start, Basis.IDENTITY, along if along.length() > .001 else tangents[0], surf)


# Sculpted 3D cartoon foliage puff with deterministic organic harmonic bulges,
# smooth outward normals, and three-tone sunlit-to-underbelly leaf shading.
func add_organic_lobe(
	center: Vector3, radii: Vector3, yaw: float, seed_val: int,
	col_top: Color, col_mid: Color, col_shade: Color,
	rings := 5, segs := 9
) -> void:
	var rot := Basis(Vector3.UP, yaw)
	var ph1 := float((seed_val * 73) & 1023) * 0.00614
	var ph2 := float((seed_val * 197) & 1023) * 0.00614
	var ph3 := float((seed_val * 353) & 1023) * 0.00614

	var grid_pts: Array[PackedVector3Array] = []
	var grid_nrms: Array[PackedVector3Array] = []
	var grid_cols: Array[Color] = []

	for r in rings + 1:
		var v_frac := float(r) / float(rings)
		var phi := PI * (1.0 - v_frac)   # PI (bottom pole) to 0 (top pole)
		var sin_p := sin(phi)
		var cos_p := cos(phi)
		var row_pts := PackedVector3Array()
		var row_nrms := PackedVector3Array()
		row_pts.resize(segs)
		row_nrms.resize(segs)
		for s in segs:
			var theta := TAU * float(s) / float(segs)
			var dir := Vector3(sin_p * cos(theta), cos_p, sin_p * sin(theta))
			# Gentle cartoon cloud-puff scallops without self-intersection.
			var bump := 1.0 \
				+ 0.11 * sin(3.0 * theta + ph1) * sin_p \
				+ 0.07 * cos(2.0 * theta - ph2 + 2.2 * dir.y) \
				+ 0.05 * sin(4.0 * phi + ph3)
			# Slightly flatter sheltered belly underneath, plumper crown on top.
			var y_squash := 0.84 if dir.y < 0.0 else 1.04
			var local_p := Vector3(dir.x * radii.x, dir.y * radii.y * y_squash, dir.z * radii.z) * bump
			var world_p := center + rot * local_p
			var local_n := Vector3(
				dir.x / maxf(radii.x, 0.05),
				dir.y / maxf(radii.y * y_squash, 0.05),
				dir.z / maxf(radii.z, 0.05)
			).normalized()
			var world_n := (rot * local_n).normalized()
			row_pts[s] = world_p
			row_nrms[s] = world_n

			var h_mix := clampf(dir.y * 0.65 + 0.35 * world_n.y, -1.0, 1.0)
			var base_c: Color
			if h_mix >= 0.0:
				base_c = col_mid.lerp(col_top, smoothstep(0.05, 0.82, h_mix))
			else:
				base_c = col_mid.lerp(col_shade, smoothstep(0.0, 0.85, -h_mix))
			grid_cols.append(shade(base_c, world_n, 0.96 if dir.y < -0.3 else 1.0))
		grid_pts.append(row_pts)
		grid_nrms.append(row_nrms)

	for r in rings:
		var p_a: PackedVector3Array = grid_pts[r]
		var p_b: PackedVector3Array = grid_pts[r + 1]
		var n_a: PackedVector3Array = grid_nrms[r]
		var n_b: PackedVector3Array = grid_nrms[r + 1]
		var base_a := r * segs
		var base_b := (r + 1) * segs
		for s in segs:
			var sn := (s + 1) % segs
			if r == 0:
				add_tri(
					p_a[0], p_b[sn], p_b[s],
					n_a[0], n_b[sn], n_b[s],
					grid_cols[base_a], grid_cols[base_b + sn], grid_cols[base_b + s],
					SURF_OPAQUE
				)
			elif r == rings - 1:
				add_tri(
					p_a[s], p_a[sn], p_b[0],
					n_a[s], n_a[sn], n_b[0],
					grid_cols[base_a + s], grid_cols[base_a + sn], grid_cols[base_b],
					SURF_OPAQUE
				)
			else:
				add_quad(
					p_a[s], p_a[sn], p_b[sn], p_b[s],
					n_a[s], n_a[sn], n_b[sn], n_b[s],
					grid_cols[base_a + s], grid_cols[base_a + sn],
					grid_cols[base_b + sn], grid_cols[base_b + s],
					SURF_OPAQUE
				)


func commit(opaque_mat: Material, lantern_mat: Material = null, glass_mat: Material = null) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var mats: Array[Material] = [opaque_mat, lantern_mat, glass_mat]
	var names: Array[String] = ["opaque", "lantern", "glass"]
	for s in SURF_COUNT:
		if _verts[s].is_empty() or _idx[s].is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = _verts[s]
		arr[Mesh.ARRAY_NORMAL] = _norms[s]
		arr[Mesh.ARRAY_COLOR] = _cols[s]
		arr[Mesh.ARRAY_INDEX] = _idx[s]
		var kept := 0
		if _own[s]:
			_own[s].resize(_verts[s].size() * 4)
			arr[Mesh.ARRAY_CUSTOM0] = _own[s]
			kept = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, kept)
		var slot := mesh.get_surface_count() - 1
		mesh.surface_set_name(slot, names[s])
		if mats[s] != null:
			mesh.surface_set_material(slot, mats[s])
	return mesh
