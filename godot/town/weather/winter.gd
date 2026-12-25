extends Node3D
## Snow with a shape of its own: the banks a plough leaves along the kerbs, and icicles under the
## gutters. Both are laid out once at boot and grow in the vertex shader with the depth of the snow.

const Home := preload("res://town/home/home.gd")
const Grammar := preload("res://town/exteriors/grammar.gd")
const Drains := preload("res://town/runoff/drains.gd")
const PIECE := 3.0         # metres of bank in one copy
const OFF := 3.32          # middle of the bank from the centre line: over the pan and the kerb
const CORNER := 7.4        # keep crossings clear
const CLUSTER := 1.5       # metres of gutter one bunch of icicles hangs from
const ALONG := 6
const ROUND: Array[Vector2] = [Vector2(-.56, 0), Vector2(-.50, .40), Vector2(-.36, .78), Vector2(-.12, .99),
		Vector2(.14, .92), Vector2(.36, .62), Vector2(.58, .32), Vector2(.84, .11), Vector2(1.15, 0)]
# The opening looks along the kerb from here at the height of a hubcap (opening/drive.gd, _steering). A bank
# would swallow the camera, so the plough leaves this stretch open.
const LOW_SHOT := Rect2(82.0, 11.5, 6.0, 4.0)

var paint := ShaderMaterial.new()
var _town: Node
var _land: RefCounted
var _xs := PackedFloat32Array()
var _zs := PackedFloat32Array()
var _x_from := 0.0
var _x_to := 0.0
var _z_from := 0.0
var _z_to := 0.0
var _nx := 0
var _nz := 0
var _ave_flags := PackedByteArray()
var _ave_ay := PackedFloat32Array()
var _ave_by := PackedFloat32Array()
var _str_flags := PackedByteArray()
var _str_ay := PackedFloat32Array()
var _str_by := PackedFloat32Array()
var _corner_bins: Array = []
var _corner_xf: Array[Transform3D] = []
var _corner_custom := PackedColorArray()
var _blobs := PackedFloat32Array()
var _blob_w := 256


func setup(town: Node) -> void:
	name = "Snow banks"
	paint.shader = preload("res://town/weather/banks.gdshader")
	hide()
	var land: RefCounted = town.terrain
	_town = town
	_land = land
	_xs = land.xs
	_zs = land.zs
	_x_from = _xs[0]
	_x_to = _xs[-1]
	_z_from = _zs[0]
	_z_to = _zs[-1]
	_nx = maxi(1, ceili((_x_to - _x_from) / PIECE))
	_nz = maxi(1, ceili((_z_to - _z_from) / PIECE))
	_ave_flags.resize(_zs.size() * 2 * _nx)
	_ave_ay.resize(_zs.size() * 2 * _nx)
	_ave_by.resize(_zs.size() * 2 * _nx)
	_str_flags.resize(_xs.size() * 2 * _nz)
	_str_ay.resize(_xs.size() * 2 * _nz)
	_str_by.resize(_xs.size() * 2 * _nz)
	_corner_bins.resize(_xs.size() * _zs.size())
	for ci in _corner_bins.size():
		_corner_bins[ci] = PackedInt32Array()
	var gaps := _drives(town.lots, land.midblock)
	# The street crew keeps the storm drains clear, or the thaw would have nowhere to go.
	for inlet: RefCounted in Drains.of(land, town.lots).inlets:
		gaps.append(Rect2(inlet.at, Vector2.ZERO).grow(Drains.APRON - .2))
	gaps.append(LOW_SHOT)
	var bank := _bank()
	for j in land.zs.size():
		_line(bank, land, true, j, land.zs[j], land.xs[0], land.xs[-1], land.xs, gaps)
	for i in land.xs.size():
		_line(bank, land, false, i, land.xs[i], land.zs[0], land.zs[-1], land.zs, gaps)
	_corners(bank, land)
	_icicles(town.lots)
	_ensure_blobs.call_deferred()


func show_snow(depth: float) -> void:
	visible = depth > .3    # a dusting is not worth ploughing


# Rectangles of kerb the plough has to leave open.
func _drives(lots: Array, zebras: PackedVector2Array) -> Array[Rect2]:
	# 742 shovels its own drive (drive_snow.gd).
	var open: Array[Rect2] = [Rect2(Home.DRIVE.x, 10.0, Home.DRIVE.y - Home.DRIVE.x, 7.0)]
	for zebra in zebras:
		open.append(Rect2(zebra.x - 2.4, zebra.y - 5.0, 4.8, 10.0))
	for lot: Dictionary in lots:
		if Grammar.GARAGES.has(lot.kind):
			var garage: Rect2 = Grammar.GARAGES[lot.kind]
			open.append(Rect2(lot.entry.x + garage.get_center().x - 1.7, lot.street - 5.0, 3.4, 5.0))
	return open


func _line(mesh: Mesh, land: RefCounted, east: bool, line_idx: int, line: float, from: float, to: float,
		crossings: PackedFloat32Array, gaps: Array[Rect2]) -> void:
	var spots: Array[Transform3D] = []
	var ends: Array[Color] = []
	var slots_of_spots := PackedInt32Array()
	var n_slots := _nx if east else _nz
	var flags := _ave_flags if east else _str_flags
	var ay_arr := _ave_ay if east else _str_ay
	var by_arr := _ave_by if east else _str_by
	var lines: PackedFloat32Array = land.zs if east else land.xs
	for s_idx in 2:
		var side := -1.0 if s_idx == 0 else 1.0
		# On the edge of town the far kerb goes straight past a side street, and stands between its two ramps.
		var far := line == (lines[0] if side < 0.0 else lines[-1])
		var at := from
		var fresh := true
		var k := 0
		while at < to:
			var mid := at + PIECE * .5
			var shut := true
			for crossing in crossings:
				var off := absf(mid - crossing)
				shut = shut and (off > CORNER + PIECE * .5
						or far and crossing != from and crossing != to and off + PIECE * .5 < land.DROPPED[0])
			var a := Vector3(at, 0, line + side * OFF) if east else Vector3(line + side * OFF, 0, at)
			var b := a + (Vector3(PIECE, 0, 0) if east else Vector3(0, 0, PIECE))
			var middle := (a + b) * .5
			for gap in gaps:
				shut = shut and not gap.grow(PIECE * .4).has_point(Vector2(middle.x, middle.z))
			if shut:
				a.y = land.G + land.ground(a.x, a.z)
				b.y = land.G + land.ground(b.x, b.z)
				# Local x runs along the kerb and slopes with it. Local +z faces the walk.
				var out := (Vector3.BACK if east else Vector3.RIGHT) * side
				spots.append(Transform3D(Basis(b - a, Vector3.UP, out), (a + b) * .5))
				ends.append(Color(1.0 if fresh else 0.0, 0, 0))
				var slot := (line_idx * 2 + s_idx) * n_slots + k
				slots_of_spots.append(slot)
				ay_arr[slot] = a.y
				by_arr[slot] = b.y
			elif not ends.is_empty() and not fresh:
				ends[-1].g = 1.0
			fresh = not shut
			at += PIECE
			k += 1
		if not ends.is_empty():
			ends[-1].g = 1.0
	for s in slots_of_spots.size():
		var f := 1
		if ends[s].r > 0.5:
			f |= 2
		if ends[s].g > 0.5:
			f |= 4
		flags[slots_of_spots[s]] = f
	_scatter("Bank %s %d" % ["avenue" if east else "street", roundi(line)], mesh, spots, ends, 0.0)


# The blade swings round a corner and leaves a low heap on the nose, between the two ramps.
# Round a corner of the town there are no ramps, and the bank follows the whole curve.
func _corners(mesh: Mesh, land: RefCounted) -> void:
	var spots: Array[Transform3D] = []
	var ends: Array[Color] = []
	for turn: RefCounted in land.turns:
		var r: float = land.TURN + land.KERB - OFF if turn.block else OFF
		var pieces := 1 if turn.block else 5
		var half: float = .36 if turn.block else PI / 20.0
		for k in pieces:
			var angle := PI / 4.0 + (k - (pieces - 1) * .5) * half * 2.0
			var spot: Vector2 = turn.spot(r, angle)
			var at := Vector3(spot.x, land.G + land.ground(spot.x, spot.y), spot.y)
			var out: Vector2 = turn.way * Vector2(cos(angle), sin(angle))      # to the walk
			var along := Vector3(-out.y, 0, out.x) * 2.0 * r * tan(half)
			var xf := Transform3D(Basis(along, Vector3.UP * (.62 if turn.block else 1.0), Vector3(out.x, 0, out.y)), at)
			# Blue bends the copy: it is shorter on the inside of the curve.
			var custom := Color(1.0 if k == 0 else 0.0, 1.0 if k == pieces - 1 else 0.0, -1.0 / r if turn.block else 1.0 / r)
			spots.append(xf)
			ends.append(custom)
			var cid := _corner_xf.size()
			_corner_xf.append(xf)
			_corner_custom.append(custom)
			var ci: int = land._nearest(_zs, at.z) * _xs.size() + land._nearest(_xs, at.x)
			var bin: PackedInt32Array = _corner_bins[ci]
			bin.append(cid)
			_corner_bins[ci] = bin
	_scatter("Bank corners", mesh, spots, ends, 0.0)


func snow_level() -> float:
	if _town == null or _town.landscape == null:
		return 0.0
	var ground: RefCounted = _town.landscape.ground
	return 0.0 if ground.snow <= .30 else ground.snow - .25 * ground.slush


func near_bank(p: Vector3) -> bool:
	if snow_level() <= 0.0 or _xs.is_empty() or _zs.is_empty():
		return false
	var dx := absf(p.x - _xs[_land._nearest(_xs, p.x)])
	var dz := absf(p.z - _zs[_land._nearest(_zs, p.z)])
	return (dx >= 2.2 and dx <= 5.9) or (dz >= 2.2 and dz <= 5.9)


func _ensure_blobs() -> bool:
	if not _blobs.is_empty():
		return true
	if _town == null or _town.landscape == null or _town.landscape._noise == null:
		return false
	var img: Image = _town.landscape._noise
	_blob_w = img.get_width()
	_blobs.resize(_blob_w * img.get_height())
	for y in img.get_height():
		var row := y * _blob_w
		for x in _blob_w:
			_blobs[row + x] = img.get_pixel(x, y).r
	return true


func _blob(uv: Vector2) -> float:
	var px := uv.x * _blob_w - 0.5
	var py := uv.y * _blob_w - 0.5
	var x0 := floori(px)
	var y0 := floori(py)
	var fx := px - x0
	var fy := py - y0
	var xa := posmod(x0, _blob_w)
	var xb := (xa + 1) % _blob_w
	var ya := posmod(y0, _blob_w) * _blob_w
	var yb := ((posmod(y0, _blob_w) + 1) % _blob_w) * _blob_w
	return lerpf(
		lerpf(_blobs[ya + xa], _blobs[ya + xb], fx),
		lerpf(_blobs[yb + xa], _blobs[yb + xb], fx),
		fy
	)


static func _profile(z: float) -> float:
	if z < ROUND[0].x or z > ROUND[-1].x:
		return 0.0
	for k in ROUND.size() - 1:
		var a := ROUND[k]
		var b := ROUND[k + 1]
		if z <= b.x:
			return lerpf(a.y, b.y, (z - a.x) / (b.x - a.x))
	return 0.0


func _ring_high(foot_x: float, foot_z: float, vx: float, tap_a: bool, tap_b: bool, snow: float, slush: float) -> float:
	var lump := _blob(Vector2(foot_x * .083, foot_z * .083)) * .7 + _blob(Vector2(foot_z * .27, foot_x * .27)) * .3
	var deep := smoothstep(.30, .95, snow)
	var nose := 1.0
	if tap_a:
		nose = minf(nose, smoothstep(0.0, .9, vx + .5))
	if tap_b:
		nose = minf(nose, smoothstep(0.0, .9, .5 - vx))
	var heap := smoothstep(.36, .66, _blob(Vector2(foot_x * .052 + .4, foot_z * .052 + .4)))
	return (.05 + deep * (.02 + .40 * heap + .20 * lump)) * nose * smoothstep(.30, .45, snow) * (1.0 - .25 * slush)


func _ring_wide(foot_x: float, foot_z: float, vx: float, tap_a: bool, tap_b: bool, snow: float) -> float:
	var deep := smoothstep(.30, .95, snow)
	var nose := 1.0
	if tap_a:
		nose = minf(nose, smoothstep(0.0, .9, vx + .5))
	if tap_b:
		nose = minf(nose, smoothstep(0.0, .9, .5 - vx))
	var heap := smoothstep(.36, .66, _blob(Vector2(foot_x * .052 + .4, foot_z * .052 + .4)))
	return (.55 + .35 * deep) * (.60 + .55 * heap) * (.4 + .6 * nose)


func _straight_top(east: bool, line_idx: int, line: float, side: float, coord_along: float, coord_across: float, snow: float, slush: float) -> float:
	var from := _x_from if east else _z_from
	var n_slots := _nx if east else _nz
	var k := floori((coord_along - from) / PIECE)
	if k < 0 or k >= n_slots:
		return -INF
	var s_idx := 0 if side < 0.0 else 1
	var slot := (line_idx * 2 + s_idx) * n_slots + k
	var flags := _ave_flags if east else _str_flags
	var f := flags[slot]
	if f == 0:
		return -INF
	var ay := _ave_ay[slot] if east else _str_ay[slot]
	var by := _ave_by[slot] if east else _str_by[slot]
	var piece_at := from + k * PIECE
	var vx := (coord_along - piece_at) / PIECE - 0.5
	var vz_def := (coord_across - (line + side * OFF)) * side
	var tap_a := (f & 2) != 0
	var tap_b := (f & 4) != 0
	var t := clampf((vx + 0.5) * ALONG, 0.0, float(ALONG))
	var m0 := mini(floori(t), ALONG - 1)
	var m1 := m0 + 1
	var frac := t - m0
	var vx0 := float(m0) / ALONG - 0.5
	var vx1 := float(m1) / ALONG - 0.5
	var along0 := piece_at + (vx0 + 0.5) * PIECE
	var along1 := piece_at + (vx1 + 0.5) * PIECE
	var across := line + side * OFF
	var fx0 := along0 if east else across
	var fz0 := across if east else along0
	var fx1 := along1 if east else across
	var fz1 := across if east else along1
	var high := lerpf(_ring_high(fx0, fz0, vx0, tap_a, tap_b, snow, slush), _ring_high(fx1, fz1, vx1, tap_a, tap_b, snow, slush), frac)
	var wide := lerpf(_ring_wide(fx0, fz0, vx0, tap_a, tap_b, snow), _ring_wide(fx1, fz1, vx1, tap_a, tap_b, snow), frac)
	var vz_raw := vz_def / maxf(wide, 0.001)
	if vz_raw < ROUND[0].x or vz_raw > ROUND[-1].x:
		return -INF
	return lerpf(ay, by, vx + 0.5) + _profile(vz_raw) * high - 0.02


func _piece_top(foot_x: float, foot_y: float, foot_z: float, vx: float, vz_deformed: float, tap_a: bool, tap_b: bool, curve_z: float, scale_y: float, snow: float, slush: float) -> float:
	var high := _ring_high(foot_x, foot_z, vx, tap_a, tap_b, snow, slush)
	var wide := _ring_wide(foot_x, foot_z, vx, tap_a, tap_b, snow)
	if curve_z < 0.0:
		var vz_w := vz_deformed
		var clod := _blob(Vector2(foot_x * .61 + vz_w * .35, foot_z * .61 + vz_w * .35))
		vz_w = vz_deformed / (.75 + .5 * clod)
		clod = _blob(Vector2(foot_x * .61 + vz_w * .35, foot_z * .61 + vz_w * .35))
		vz_w = vz_deformed / (.75 + .5 * clod)
		var vz_raw := vz_w / maxf(wide, 0.001)
		if vz_raw < ROUND[0].x or vz_raw > ROUND[-1].x:
			return -INF
		return foot_y + scale_y * (_profile(vz_raw) * high - .02) * (.55 + .9 * clod)
	var vz_raw := vz_deformed / maxf(wide, 0.001)
	if vz_raw < ROUND[0].x or vz_raw > ROUND[-1].x:
		return -INF
	return foot_y + scale_y * (_profile(vz_raw) * high - .02)


## World height of the top of the ploughed snow bank at (x, z), or -INF if none lies there.
func bank_top_at(x: float, z: float) -> float:
	if _town == null or _town.landscape == null or _xs.is_empty():
		return -INF
	var ground: RefCounted = _town.landscape.ground
	var snow: float = ground.snow
	if snow <= .30 or not _ensure_blobs():
		return -INF
	var i: int = _land._nearest(_xs, x)
	var j: int = _land._nearest(_zs, z)
	var dx := absf(x - _xs[i])
	var dz := absf(z - _zs[j])
	if (dx < 2.5 and dz < 2.5) or (dx > 5.8 and dz > 5.8):
		return -INF
	var slush: float = ground.slush
	var top := -INF
	if dz >= 2.65 and dz <= 4.65 and x >= _x_from and x < _x_to + PIECE:
		var side := -1.0 if z < _zs[j] else 1.0
		top = maxf(top, _straight_top(true, j, _zs[j], side, x, z, snow, slush))
	if dx >= 2.65 and dx <= 4.65 and z >= _z_from and z < _z_to + PIECE:
		var side := -1.0 if x < _xs[i] else 1.0
		top = maxf(top, _straight_top(false, i, _xs[i], side, z, x, snow, slush))
	if dx < 5.8 and dz < 5.8:
		var bin: PackedInt32Array = _corner_bins[j * _xs.size() + i]
		for cid in bin:
			var xf := _corner_xf[cid]
			var custom := _corner_custom[cid]
			var rel_x := x - xf.origin.x
			var rel_z := z - xf.origin.z
			var vz_def := rel_x * xf.basis.z.x + rel_z * xf.basis.z.z
			var vx_def := (rel_x * xf.basis.x.x + rel_z * xf.basis.x.z) / xf.basis.x.length_squared()
			var bend := 1.0 + vz_def * custom.b
			if bend <= 0.05:
				continue
			var vx := vx_def / bend
			if vx < -0.5 or vx > 0.5:
				continue
			var foot := xf.origin + xf.basis.x * vx
			top = maxf(top, _piece_top(foot.x, foot.y, foot.z, vx, vz_def, custom.r > 0.5, custom.g > 0.5, custom.b, xf.basis.y.y, snow, slush))
	return top


## Height of the ploughed snow bank standing above a ground point, in metres. Zero in gaps and light snow.
func bank_at(point: Vector3) -> float:
	if _town == null or _town.landscape == null or _town.landscape.ground.snow <= .30:
		return 0.0
	var top := bank_top_at(point.x, point.z)
	if not is_finite(top) or top <= point.y:
		return 0.0
	if absf(point.y - (_land.G + _land.ground(point.x, point.z))) > .8:
		return 0.0
	return top - point.y


func _scatter(label: String, mesh: Mesh, spots: Array[Transform3D], custom: Array[Color], reach: float) -> void:
	if spots.is_empty():
		return
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_custom_data = true
	copies.mesh = mesh
	copies.instance_count = spots.size()
	for i in spots.size():
		copies.set_instance_transform(i, spots[i])
		copies.set_instance_custom_data(i, custom[i])
	var part := MultiMeshInstance3D.new()
	part.name = label
	part.multimesh = copies
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if reach > 0.0:
		part.visibility_range_end = reach + copies.get_aabb().size.length() * .5
	part.set_meta(&"no_ink", true)
	add_child(part)


# Steep towards the road, where the blade passed, with a long foot that runs out over the walk.
func _bank() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ALONG + 1:
		for k in ROUND.size():
			var p: Vector2 = ROUND[k]
			var before: Vector2 = ROUND[maxi(k - 1, 0)]
			var after: Vector2 = ROUND[mini(k + 1, ROUND.size() - 1)]
			var turn := (after - before).normalized()
			st.set_normal(Vector3(0, turn.x, -turn.y))
			st.set_uv2(Vector2(0, 0))
			st.add_vertex(Vector3(float(i) / ALONG - .5, p.y, p.x))
	var row: int = ROUND.size()
	for i in ALONG:
		for k in row - 1:
			var a := i * row + k
			for n in [a, a + row, a + 1, a + 1, a + row, a + row + 1]:
				st.add_index(n)
	return st.commit()


func _icicles(lots: Array) -> void:
	for lot: Dictionary in lots:
		if lot.id == "plant":
			_tower_ice(lot)
			break
	var bunch := _bunch()
	var blocks := hangs(lots)
	for block: String in blocks:
		_scatter("Icicles " + block, bunch, blocks[block][0], blocks[block][1], 62.0)


# Where the bunches hang, block by block: their places and the numbers for the shader.
static func hangs(lots: Array) -> Dictionary:
	var blocks := {}
	for lot: Dictionary in lots:
		if lot.id == "home" or lot.kind in Grammar.BARE_FRONTS:
			continue
		# exteriors.gd hangs a gutter this wide along the front and the back of every roof.
		var rect: Rect2 = lot.rect
		var home: bool = lot.kind in Grammar.HOMES
		var high: float = lot.floor + (5.4 if lot.kind == "flanders" else float(lot.height)) - .085
		var half: float = rect.get_center().x - lot.outlet.x + .4
		var out: float = absf(lot.outlet.z - rect.get_center().y) + (Grammar.EAVE - .165 if home else 0.0)
		var side := 1.0 if lot.front == "south" else -1.0
		if not blocks.has(lot.block):
			blocks[lot.block] = [[] as Array[Transform3D], [] as Array[Color]]
		var n := floori(absf(half) * 2.0 / CLUSTER)
		for i in n:
			var key := hash(Vector2i(roundi(rect.position.x * 10.0) + i * 977, roundi(rect.position.y * 10.0)))
			if key % 100 > 62:
				continue
			var x := rect.get_center().x + (i - (n - 1) * .5) * CLUSTER
			var turn := Basis(Vector3.UP, PI if key & 128 else 0.0).scaled(Vector3(1, .6 + .7 * ((key >> 8) % 100) / 100.0, 1))
			blocks[lot.block][0].append(Transform3D(turn, Vector3(x, high, rect.get_center().y + side * out)))
			blocks[lot.block][1].append(Color(0, 0, 0))
	return blocks


# Scallops over the concrete lips. The same shader that grows the icicles
# scales them from rim height as snow settles or melts. Leave the mouths open.
func _tower_ice(lot: Dictionary) -> void:
	const Station := preload("res://town/exteriors/power_station.gd")
	const STEPS := 96
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv2(Vector2(1, 0))
	for i in STEPS:
		var a := TAU * i / STEPS
		var arm := Vector3(cos(a), 0, sin(a))
		var wave := .5 + .5 * sin(12.*a + 1.2*sin(5.*a))
		var drop := 1.12 + .42*cos(7.*a) + 1.96*wave*wave
		var swell := .09 * sin(9.*a)
		# Inside edge, crest, rounded shoulder and a lip turned back into the wall.
		for p: Vector2 in [Vector2(-1.,-.12), Vector2(-.75,.36+swell), Vector2(.08,.38+swell),
				Vector2(.39,.04), Vector2(.23,-drop), Vector2(-1.,-drop+.28)]:
			st.add_vertex(arm * (Station.RIM+p.x) + Vector3.UP * p.y)
		for j in 5:
			var left := i*6+j
			var right := (i+1)%STEPS*6+j
			for k: int in [left, right+1, right, left, left+1, right+1]:
				st.add_index(k)
	st.generate_normals()
	var spots: Array[Transform3D] = []
	var shades: Array[Color] = []
	for centre: Vector2 in Station.TOWERS:
		var at := Station.origin(lot) + Vector3(centre.x, Station.HEIGHT+.012, centre.y)
		spots.append(Transform3D(Basis(Vector3.UP, .017*centre.x), at))
		shades.append(Color.BLACK)
	_scatter("Tower rims", st.commit(), spots, shades, 0.)


# Five-sided cones, thick and thin, hanging from y = 0. UV2.x marks them as ice.
func _bunch() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv2(Vector2(1, 0))
	const LONG := [.16, .34, .11, .22, .47, .19, .09, .29, .14, .38, .12]
	for i in LONG.size():
		var x: float = (i - (LONG.size() - 1) * .5) * .125 + .03 * sin(i * 2.4)
		var tall: float = LONG[i]
		var r := .014 + .052 * tall
		for k in 5:
			var a := Vector3(cos(TAU * k / 5.0), 0, sin(TAU * k / 5.0))
			var b := Vector3(cos(TAU * (k + 1) / 5.0), 0, sin(TAU * (k + 1) / 5.0))
			st.set_normal((a + b).normalized())
			st.add_vertex(Vector3(x, 0, 0) + a * r)
			st.add_vertex(Vector3(x, -tall, 0))
			st.add_vertex(Vector3(x, 0, 0) + b * r)
	return st.commit()
