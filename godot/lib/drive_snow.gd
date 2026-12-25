# A single blanket runs from the front walk to the back fence and on
# to the skyline. Only a cut changes the texture. Snowfall changes one
# number shared by all the vertices, including the distant scenery.
extends MeshInstance3D

signal cut(at: Vector3, radius: float)   # snow was taken away here
signal fell(deep: float)                 # it lies this deep now where nothing was taken away

const Cover := preload("res://lib/rain_cover.gd")
const SPACING := .15
var spacing := SPACING * .5 if Settings.pc_detail else SPACING
const DEEP := 4
const DEPTH := [0.0, .024, .062, .115, .42]
const RATE := [0.0, .00035, .0015, .005, .0045]
# With weather (lib/weather.gd) the blanket deepens by what the snow on open ground deepens by
# (lib/climate/ground_cover.gd), on the clock that the air keeps. The rates above are then not used:
# they are for a blanket with no weather, in a test.
var weathered := false
var _told := 0.0       # the depth that the paint and the tracks were last told
var _verges := preload("res://lib/drive_verges.gd").new()
var paint := ShaderMaterial.new()
var bounds := AABB()
var slabs: Array[AABB] = []
var total := 0.0
var level := 0
var _drive := AABB()
var porch := AABB()
var removed := 0.0
# In the town, how far the deep snow stands up at each point (town/home/home.gd). There all other snow is
# painted on the ground. Empty in the house app, where every snowfall has its height.
var lift := PackedFloat32Array()
var _xs := PackedFloat32Array()
var _zs := PackedFloat32Array()
var _ground := Image.new()
var _scrapes := Image.new()
var _tracks: ImageTexture
var _dirty := false
var _last_upload := 0.0
var _last_cut := 0.0
var _blocks: Array[CollisionShape3D] = []
var _next_check := 0.0
var _check_drift := false


func setup(house: House, cover: Cover, drifts: Texture2D) -> void:
	hide()
	var layout := house.layout
	_verges.setup(layout)
	var yards: Dictionary = layout.get("yards", {})
	if yards.is_empty():
		return
	for room: String in yards:
		var yard := Cover.bounds(yards[room])
		bounds = yard if bounds.size.x == 0 else bounds.merge(yard)
		# The view includes the street. Also include the connecting side garden.
		bounds = bounds.merge(Cover.bounds(layout.rooms[room]))
		for pair: Array in layout.get("also", {}).get(room, []):
			bounds = bounds.merge(Cover.bounds(pair))
		for pair: Array in layout.get("leaf_yards", {}).get(room, {}).get("drive", []):
			var slab := Cover.bounds(pair)
			_drive = slab if slabs.is_empty() else _drive.merge(slab)
			slabs.append(slab)
	var edges := PackedFloat32Array()
	var breaks := PackedFloat32Array()
	# The landing is an obstacle to leaves. Snow can sit on its top.
	for portal: Dictionary in layout.get("portals", []):
		if not "front-porch" in portal.rooms or not "front-hall" in portal.rooms:
			continue
		var door := Cover.bounds(portal.box)
		for pair: Array in layout.leaf_yards["front-porch"].edges:
			var step := Cover.bounds(pair)
			if step.grow(.01).has_point(Vector3(door.get_center().x, door.position.y, door.end.z)):
				porch = step
				edges.append_array([step.position.x, step.end.x])
				breaks.append_array([step.position.z - .012, step.position.z, step.end.z])
				break
	if not slabs.is_empty():
		edges.append_array([_drive.position.x, _drive.end.x])
		for point: Array in _verges.across:
			edges.append(point[0])
		for point: Array in _verges.along:
			breaks.append(point[0])
		# Keep the last dry row inside the sill, even with a coarse grid.
		breaks.append(_drive.position.z - .01)
		for slab in slabs:
			breaks.append(slab.position.z)
			breaks.append(slab.end.z)
	_xs = _axis(bounds.position.x, bounds.end.x, edges)
	_zs = _axis(bounds.position.z, bounds.end.z, breaks)
	_ground = Image.create_empty(_xs.size(), _zs.size(), false, Image.FORMAT_RGF)
	_ground.fill(Color(bounds.position.y, 0, 0))
	for yard: Dictionary in layout.get("leaf_yards", {}).values():
		for path: Dictionary in yard.paths:
			var b := Cover.bounds(path.box)
			if path.up == "":
				var a := Vector2i(_xs.bsearch(b.position.x), _zs.bsearch(b.position.z))
				var end := Vector2i(_xs.bsearch(b.end.x, false), _zs.bsearch(b.end.z, false))
				_ground.fill_rect(Rect2i(a, end - a), Color(b.end.y, 0, 0))
	_build_surface(cover)
	_scrapes = Image.create_empty(_xs.size(), _zs.size(), false, Image.FORMAT_RGF)
	_tracks = ImageTexture.create_from_image(_scrapes)
	paint.shader = preload("res://shaders/snow_ground.gdshader")
	paint.set_shader_parameter("detailed", Settings.pc_detail)
	paint.set_shader_parameter("scrapes", _tracks)
	paint.set_shader_parameter("drifts", drifts)
	material_override = paint
	extra_cull_margin = 1.65
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_meta("no_ink", true)
	house.view.add_yard_visual(self)
	_setup_drift()


# Only the high part of the drift resists stick walking. Use the same
# layer as furniture so a hand can still reach in and dig. The player
# already guards against turning this layer on inside an obstacle.
func _setup_drift() -> void:
	var bank := StaticBody3D.new()
	bank.collision_layer = Layers.FURNITURE
	bank.collision_mask = 0
	add_child(bank)
	if porch.size.x == 0:
		return
	var block := BoxShape3D.new()
	block.size = Vector3(.184, .49, .184)
	for row in 7:
		for col in range(-4, 5):
			var shape := CollisionShape3D.new()
			shape.shape = block
			shape.disabled = true
			shape.position = Vector3(porch.get_center().x + col * .185, porch.end.y + .245,
					porch.position.z + (row + .5) * .185)
			bank.add_child(shape)
			_blocks.append(shape)


func _refresh_drift() -> void:
	for shape in _blocks:
		var clear := level != DEEP or depth(shape.position) < .50
		if shape.disabled != clear:
			shape.disabled = clear
	_check_drift = false
	_next_check = .12


# A close grid in reach of the tools, then only a few wide rows to
# the edge of the dome. Keep vertices on both lips of the driveway.
func _axis(low: float, high: float, stops: PackedFloat32Array) -> PackedFloat32Array:
	var axis := PackedFloat32Array([low - 60.0, low - 3.0, low - .6])
	stops.append(high + .6)
	stops.sort()
	for stop in stops:
		var a := axis[-1]
		if stop - a < .001:
			continue
		var n := ceili((stop - a) / spacing)
		for i in range(1, n):
			axis.append(lerpf(a, stop, float(i) / n))
		axis.append(stop)
	axis.append(high + 3.0)
	axis.append(high + 60.0)
	return axis


func _build_surface(cover: Cover) -> void:
	# Average coverage once at boot. Snow feathers under an overhang
	# while the middle of a roof still gives complete shelter.
	# The town's map covers every block. Only the 48 m around the house are wanted here.
	var shade := cover.heights.get_region(Rect2i(
			Vector2i(((Cover.ORIGIN - cover.origin) / cover.pitch).round()), Vector2i.ONE * Cover.SIZE))
	shade.convert(Image.FORMAT_R8)
	shade.resize(Cover.SIZE >> 3, Cover.SIZE >> 3, Image.INTERPOLATE_TRILINEAR)
	shade.resize(Cover.SIZE, Cover.SIZE, Image.INTERPOLATE_BILINEAR)
	var tree := cover.tree
	var under_tree := Rect2(tree.position.x, tree.position.z, tree.size.x, tree.size.z)
	var w := _xs.size()
	var h := _zs.size()
	var points := PackedVector3Array()
	var texels := PackedVector2Array()
	var shape := PackedVector2Array()
	var indices := PackedInt32Array()
	points.resize(w * h)
	texels.resize(w * h)
	shape.resize(w * h)
	indices.resize((w - 1) * (h - 1) * 6)
	var weights := PackedFloat32Array()
	for east in _xs:
		weights.append(_verges.sample(_verges.across, east))
	var used := 0
	for z in h:
		var north := _zs[z]
		var drive_y := floor_at(north)
		var rise := _verges.sample(_verges.along, north)
		for x in w:
			var i := z * w + x
			var east := _xs[x]
			var uv := (Vector2(east, north) - Cover.ORIGIN) / Cover.CELL
			var exposure := 1.0
			if uv.x >= 0 and uv.y >= 0 and uv.x < Cover.SIZE and uv.y < Cover.SIZE:
				exposure -= smoothstep(.12, .91, shade.get_pixel(int(uv.x), int(uv.y)).r)
			var base := _ground.get_pixel(x, z).r
			if not slabs.is_empty():
				var side := maxf(_drive.position.x - east, east - _drive.end.x)
				var from_sill := north - _drive.position.z
				if side > .0001:
					base = maxf(base, bounds.position.y + weights[x] * rise)
				elif from_sill >= 0 and north <= _drive.end.z:
					base = maxf(base, drive_y)
				# Wind carries some snow under the eave. Fade it onto the
				# adjoining grass, ending at the shutter and garage walls.
				if from_sill >= 0 and from_sill < 1.0 and side < .55:
					var blown := .30 + .70 * smoothstep(0, 1.0, from_sill)
					exposure = maxf(exposure, blown * (1.0 - smoothstep(0, .55, side)))
			# Wind can still carry flakes under the raised treehouse.
			if under_tree.has_point(Vector2(east, north)):
				exposure = maxf(exposure, .21)
			# A negative weight marks a sheltered drift, present only
			# in Snowed in. The highest part is against the door.
			if porch.size.x > 0 and north >= porch.position.z and north <= porch.end.z and east >= porch.position.x and east <= porch.end.x:
				base = porch.end.y
				var edge := absf(east - porch.get_center().x) / (.5 * porch.size.x)
				var distance := (north - porch.position.z) / porch.size.z
				var ridge := (1.0 - smoothstep(.25, 1, edge)) * (1.0 - smoothstep(.04, 1, distance))
				exposure = -(.68 + 2.65 * ridge)
			_ground.set_pixel(x, z, Color(base, exposure, 0))
			points[i] = Vector3(east, base, north)
			texels[i] = Vector2((x + .5) / w, (z + .5) / h)
			shape[i] = Vector2(exposure, 0)
			if x == 0 or z == 0:
				continue
			if exposure == 0.0 and shape[i - 1].x == 0 and shape[i - w].x == 0 and shape[i - w - 1].x == 0:
				continue
			indices[used] = i - w - 1
			indices[used + 1] = i - w
			indices[used + 2] = i - 1
			indices[used + 3] = i - w
			indices[used + 4] = i
			indices[used + 5] = i - 1
			used += 6
	indices.resize(used)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = texels
	arrays[Mesh.ARRAY_TEX_UV2] = shape
	arrays[Mesh.ARRAY_INDEX] = indices
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = surface


func floor_at(z: float) -> float:
	for slab in slabs:
		if z >= slab.position.z - .0001 and z <= slab.end.z + .0001:
			return slab.end.y - slab.size.y * clampf((z - slab.position.z) / slab.size.z, 0, 1)
	return bounds.position.y


func change(next: int) -> void:
	if not _tracks:
		return
	visible = next > 0
	paint.set_shader_parameter("ceiling", DEPTH[next])
	var fresh := level == 0 or next == 0 or (level == DEEP) != (next == DEEP)
	paint.set_shader_parameter("snowed_in", next == DEEP)
	level = next
	if fresh:
		tidy()
	else:
		_deepen()   # the tracks have to know the new depth


func tidy() -> void:
	if not _tracks:
		return
	_scrapes.fill(Color.BLACK)
	_tracks.update(_scrapes)
	total = DEPTH[level] * (.82 if level == DEEP else .56)
	_last_cut = 0.0
	_dirty = false
	_deepen()
	_refresh_drift()


func advance(dt: float) -> void:
	if level == 0:
		return
	_last_upload += dt
	if not weathered and total < _last_cut + DEPTH[level]:
		total = minf(_last_cut + DEPTH[level], total + dt * RATE[level])
		_deepen()
		_check_drift = level == DEEP
	if level == DEEP and _check_drift:
		_next_check -= dt
		if _next_check <= 0:
			_refresh_drift()
	if _dirty and _last_upload > (.033 if Settings.pc_detail else .06):
		_tracks.update(_scrapes)
		_last_upload = 0.0
		_dirty = false


## The snow on open ground is this many metres deeper. A cut fills again as fast as snow truly falls.
func fall(metres: float) -> void:
	if level == 0 or total >= _last_cut + DEPTH[level]:
		return
	total = minf(_last_cut + DEPTH[level], total + metres)
	# True snowfall takes minutes to fill it. The paint and the tracks hear of each half millimetre.
	if total - _told >= .0005 or total == _last_cut + DEPTH[level]:
		_deepen()
	_check_drift = level == DEEP


func _deepen() -> void:
	_told = total
	paint.set_shader_parameter("fallen", total)
	fell.emit(minf(total, DEPTH[level]))


static func _nearest(axis: PackedFloat32Array, pos: float) -> int:
	var i := clampi(axis.bsearch(pos), 1, axis.size() - 1)
	return i - 1 if pos - axis[i - 1] < axis[i] - pos else i


func ground_at(p: Vector3) -> float:
	if _xs.is_empty():
		return bounds.position.y
	if p.x < _drive.position.x or p.x > _drive.end.x:
		var rise := _verges.rise(p.x, p.z)
		if rise > 0:
			return bounds.position.y + rise
	return _ground.get_pixel(_nearest(_xs, p.x), _nearest(_zs, p.z)).r


func depth(p: Vector3) -> float:
	if level == 0:
		return 0
	var x := _nearest(_xs, p.x)
	var z := _nearest(_zs, p.z)
	var cut := _scrapes.get_pixel(x, z)
	return _weight(_ground.get_pixel(x, z).g) * clampf(total - cut.r, 0, DEPTH[level]) + cut.g


# How much of the snowfall stays here and stands up: little under a tree or an eave.
func share(p: Vector3) -> float:
	var x := _nearest(_xs, p.x)
	var z := _nearest(_zs, p.z)
	if not lift.is_empty():
		return lift[z * _xs.size() + x] if paint.get_shader_parameter("snowed_in") else 0.0
	return _weight(_ground.get_pixel(x, z).g)


# How high the snow stands at a point, as it is drawn now.
func heap(p: Vector3) -> float:
	if lift.is_empty():
		return depth(p)
	var cut := _scrapes.get_pixel(_nearest(_xs, p.x), _nearest(_zs, p.z))
	var here: Variant = paint.get_shader_parameter("share")   # of a drift that is still rising or melting
	return (share(p) * _whole(cut.r) + cut.g) * (here if here != null else 1.0)


# In the town: how much of its snow is still here, from 1 to 0 where somebody dug.
func left(p: Vector3) -> float:
	var whole := _whole(0.0)
	if whole <= 0:
		return 1.0
	var cut := _scrapes.get_pixel(_nearest(_xs, p.x), _nearest(_zs, p.z))
	return clampf(_whole(cut.r) / whole + cut.g / .04, 0, 1)


func _whole(gone: float) -> float:
	var fallen: Variant = paint.get_shader_parameter("fallen")
	return clampf(fallen - gone, 0, paint.get_shader_parameter("ceiling")) if fallen != null else 0.0


func _weight(exposure: float) -> float:
	return absf(exposure) if level == DEEP else maxf(exposure, 0)


# Deposits are extra depth on top of the snowfall. A blade removes both.
func deposit(p: Vector3, metres: float) -> void:
	if level == 0 or metres <= 0 or not bounds.grow(.5).has_point(p):
		return
	var x := _nearest(_xs, p.x)
	var z := _nearest(_zs, p.z)
	var ground := _ground.get_pixel(x, z)
	if _weight(ground.g) <= 0 or p.y < ground.r - .12:
		return
	if Settings.pc_detail:
		# Four times as many samples. Spread the old cell's volume in a
		# small mound, with a peak where the clump struck and softer sides.
		for row in range(maxi(0, z-1), mini(_zs.size(), z+2)):
			for col in range(maxi(0, x-1), mini(_xs.size(), x+2)):
				if _weight(_ground.get_pixel(col, row).g) <= 0:
					continue
				var weight := (1.0 if row == z else .5) * (1.0 if col == x else .5)
				_pile(col, row, metres * weight)
	else:
		_pile(x, z, metres)
	_dirty = true
	_check_drift = true


func _pile(x: int, z: int, metres: float) -> void:
	var cut := _scrapes.get_pixel(x, z)
	cut.g = minf(.24, cut.g + metres)
	_scrapes.set_pixel(x, z, cut)


# Read and change only the samples within reach of the blade.
func clear_at(p: Vector3, radius: float, bite := INF) -> int:
	removed = 0
	if level == 0 or radius <= 0 or not bounds.grow(.5).has_point(p):
		return 0
	var left := _xs.bsearch(p.x - radius)
	var right := _xs.bsearch(p.x + radius, false)
	var bites := 0
	for z in range(_zs.bsearch(p.z - radius), _zs.bsearch(p.z + radius, false)):
		var dz := _zs[z] - p.z
		for x in range(left, right):
			var dx := _xs[x] - p.x
			if dx * dx + dz * dz > radius * radius:
				continue
			var ground := _ground.get_pixel(x, z)
			var dy := p.y - ground.r
			var weight := _weight(ground.g)
			var cut := _scrapes.get_pixel(x, z)
			var y := weight * minf(DEPTH[level], total - cut.r) + cut.g
			if weight <= 0 or y < .002 or dy > y + .065 or dy < -.09:
				continue
			var take := minf(bite, y)
			var left_over := minf(y - take, weight * DEPTH[level])
			_scrapes.set_pixel(x, z, Color(total - left_over / weight, maxf(0, y - take - left_over), 0))
			removed += take
			bites += 1
	if bites > 0:
		_last_cut = total
		_dirty = true
		_check_drift = true
		cut.emit(p, radius)
	return bites
