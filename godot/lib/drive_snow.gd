# A single blanket runs from the front walk to the back fence and on
# to the skyline. Only a cut changes the texture. Snowfall changes one
# number shared by all the vertices, including the distant scenery.
extends MeshInstance3D

const Cover := preload("res://lib/rain_cover.gd")
const SPACING := .15
const DEPTH := [0.0, .024, .062, .115]
const RATE := [0.0, .00035, .0015, .005]
const SHOULDER := .54
var paint := ShaderMaterial.new()
var bounds := AABB()
var slabs: Array[AABB] = []
var total := 0.0
var level := 0
var _drive := AABB()
var _xs := PackedFloat32Array()
var _zs := PackedFloat32Array()
var _ground := Image.new()
var _scrapes := Image.new()
var _tracks: ImageTexture
var _dirty := false
var _last_upload := 0.0
var _last_cut := 0.0


func setup(house: House, cover: Cover, drifts: Texture2D) -> void:
	hide()
	var layout := house.layout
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
	if not slabs.is_empty():
		edges.append_array([_drive.position.x - SHOULDER, _drive.position.x - .06,
				_drive.position.x, _drive.end.x, _drive.end.x + .06, _drive.end.x + SHOULDER])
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
	_scrapes = Image.create_empty(_xs.size(), _zs.size(), false, Image.FORMAT_RF)
	_tracks = ImageTexture.create_from_image(_scrapes)
	paint.shader = preload("res://shaders/snow_ground.gdshader")
	paint.set_shader_parameter("scrapes", _tracks)
	paint.set_shader_parameter("drifts", drifts)
	material_override = paint
	extra_cull_margin = .45
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_meta("no_ink", true)
	house.view.add_yard_visual(self)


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
		var n := ceili((stop - a) / SPACING)
		for i in range(1, n):
			axis.append(lerpf(a, stop, float(i) / n))
		axis.append(stop)
	axis.append(high + 3.0)
	axis.append(high + 60.0)
	return axis


func _build_surface(cover: Cover) -> void:
	# Average coverage once at boot. Snow feathers under an overhang
	# while the middle of a roof still gives complete shelter.
	var shade := cover.heights.duplicate() as Image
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
	var used := 0
	for z in h:
		var north := _zs[z]
		var drive_y := floor_at(north)
		for x in w:
			var i := z * w + x
			var east := _xs[x]
			var uv := (Vector2(east, north) - Cover.ORIGIN) / Cover.CELL
			var exposure := 1.0
			if uv.x >= 0 and uv.y >= 0 and uv.x < Cover.SIZE and uv.y < Cover.SIZE:
				exposure -= smoothstep(.12, .91, shade.get_pixel(int(uv.x), int(uv.y)).r)
			var base := _ground.get_pixel(x, z).r
			var bank := 0.0
			if not slabs.is_empty() and north >= _drive.position.z and north <= _drive.end.z:
				var side := maxf(_drive.position.x - east, east - _drive.end.x)
				if side <= .0001:
					base = maxf(base, drive_y)
					# The apron sits under the eave. Wind carries a thinner
					# layer right up to the shutter, ending at the threshold.
					var from_sill := north - _drive.position.z
					if from_sill < 1.0:
						exposure = maxf(exposure, .30 + .70 * smoothstep(0, 1.0, from_sill))
				elif side < SHOULDER:
					# Wind packs a rounded skirt against the raised side of
					# the concrete. It goes away when the blade reaches it.
					bank = maxf(0, drive_y - base) * (1.0 - smoothstep(0, SHOULDER, side))
			# Wind can still carry flakes under the raised treehouse.
			if under_tree.has_point(Vector2(east, north)):
				exposure = maxf(exposure, .21)
			_ground.set_pixel(x, z, Color(base, exposure, 0))
			points[i] = Vector3(east, base, north)
			texels[i] = Vector2((x + .5) / w, (z + .5) / h)
			shape[i] = Vector2(exposure, bank)
			if x == 0 or z == 0:
				continue
			if exposure == 0.0 and shape[i - 1].x + shape[i - w].x + shape[i - w - 1].x == 0:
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
	var fresh := level == 0 or next == 0
	level = next
	if fresh:
		tidy()


func tidy() -> void:
	if not _tracks:
		return
	_scrapes.fill(Color.BLACK)
	_tracks.update(_scrapes)
	total = DEPTH[level] * .56
	_last_cut = 0.0
	_dirty = false
	paint.set_shader_parameter("fallen", total)


func advance(dt: float) -> void:
	if level == 0:
		return
	_last_upload += dt
	if total < _last_cut + DEPTH[level]:
		total = minf(_last_cut + DEPTH[level], total + dt * RATE[level])
		paint.set_shader_parameter("fallen", total)
	if _dirty and _last_upload > .06:
		_tracks.update(_scrapes)
		_last_upload = 0.0
		_dirty = false


static func _nearest(axis: PackedFloat32Array, pos: float) -> int:
	var i := clampi(axis.bsearch(pos), 1, axis.size() - 1)
	return i - 1 if pos - axis[i - 1] < axis[i] - pos else i


func ground_at(p: Vector3) -> float:
	if _xs.is_empty():
		return bounds.position.y
	return _ground.get_pixel(_nearest(_xs, p.x), _nearest(_zs, p.z)).r


func depth(p: Vector3) -> float:
	if level == 0:
		return 0
	var x := _nearest(_xs, p.x)
	var z := _nearest(_zs, p.z)
	return _ground.get_pixel(x, z).g * clampf(total - _scrapes.get_pixel(x, z).r, 0, DEPTH[level])


# Read and change only the samples within reach of the blade.
func clear_at(p: Vector3, radius: float) -> int:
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
			var y := ground.g * minf(DEPTH[level], total - _scrapes.get_pixel(x, z).r)
			if y < maxf(.002, .006 * ground.g) or dy > y + .065 or dy < -.09:
				continue
			_scrapes.set_pixel(x, z, Color(total, 0, 0))
			bites += 1
	if bites > 0:
		_last_cut = total
		_dirty = true
	return bites
