# The driveway is three connected slabs. A small height texture holds
# the snowfall total at each last scrape. Untouched cells need no tick.
extends MeshInstance3D

const Cover := preload("res://lib/rain_cover.gd")
const WIDTH := 40
const LENGTH := 64
const DEPTH := [0.0, .024, .062, .115]
const RATE := [0.0, .00035, .0015, .005]
var paint := ShaderMaterial.new()
var bounds := AABB()
var slabs: Array[AABB] = []
var total := 0.0
var level := 0
var _scrapes := Image.create_empty(WIDTH, LENGTH, false, Image.FORMAT_RF)
var _tracks: ImageTexture
var _dirty := false
var _last_upload := 0.0
var _last_cut := 0.0
var _pitch := Vector2.ZERO


func setup(house: House) -> void:
	hide()
	for yard: Dictionary in house.layout.get("leaf_yards", {}).values():
		for pair: Array in yard.get("drive", []):
			var slab := Cover.bounds(pair)
			bounds = slab if slabs.is_empty() else bounds.merge(slab)
			slabs.append(slab)
	if slabs.is_empty():
		return
	_pitch = Vector2(bounds.size.x / WIDTH, bounds.size.z / LENGTH)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in LENGTH + 1:
		for x in WIDTH + 1:
			var p := bounds.position + Vector3(x * _pitch.x, 0, z * _pitch.y)
			p.y = floor_at(p.z) + .004
			st.set_uv(Vector2(float(x) / WIDTH, float(z) / LENGTH))
			st.add_vertex(p)
			if z < LENGTH and x < WIDTH:
				var i := z * (WIDTH + 1) + x
				for index in [i, i + 1, i + WIDTH + 1, i + 1, i + WIDTH + 2, i + WIDTH + 1]:
					st.add_index(index)
	mesh = st.commit()
	extra_cull_margin = .15
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_meta("no_ink", true)
	_tracks = ImageTexture.create_from_image(_scrapes)
	paint.shader = preload("res://shaders/drive_snow.gdshader")
	paint.set_shader_parameter("scrapes", _tracks)
	material_override = paint
	house.view.add_yard_visual(self)


func floor_at(z: float) -> float:
	for slab in slabs:
		if z >= slab.position.z - .0001 and z <= slab.end.z + .0001:
			return slab.end.y - slab.size.y * clampf((z - slab.position.z) / slab.size.z, 0, 1)
	return bounds.position.y


func change(next: int) -> void:
	if slabs.is_empty():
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
		total += dt * RATE[level]
		paint.set_shader_parameter("fallen", total)
	if _dirty and _last_upload > .06:
		_tracks.update(_scrapes)
		_last_upload = 0.0
		_dirty = false


func _cell(p: Vector3) -> Vector2i:
	var offset := p - bounds.position
	return Vector2i((Vector2(offset.x, offset.z) / _pitch).floor())


func depth(p: Vector3) -> float:
	var key := _cell(p)
	if key.x < 0 or key.x >= WIDTH or key.y < 0 or key.y >= LENGTH:
		return 0
	return clampf(total - _scrapes.get_pixelv(key).r, 0, DEPTH[level])


# Touch only the cells at the blade. Return the number of laden bites for
# the discharge plume and motor load. A lifted machine can't clear a path.
func clear_at(p: Vector3, radius: float) -> int:
	if level == 0 or not bounds.grow(.5).has_point(p):
		return 0
	var low := _cell(p - Vector3.ONE * radius)
	var high := _cell(p + Vector3.ONE * radius)
	var bites := 0
	for z in range(maxi(low.y, 0), mini(high.y + 1, LENGTH)):
		var north := bounds.position.z + (z + .5) * _pitch.y
		var dy := p.y - floor_at(north)
		for x in range(maxi(low.x, 0), mini(high.x + 1, WIDTH)):
			var east := bounds.position.x + (x + .5) * _pitch.x
			if Vector2(east - p.x, north - p.z).length_squared() > radius * radius:
				continue
			var y := minf(DEPTH[level], total - _scrapes.get_pixel(x, z).r)
			if y < .006 or dy > y + .065 or dy < -.09:
				continue
			_scrapes.set_pixel(x, z, Color(total, 0, 0))
			bites += 1
	if bites > 0:
		_last_cut = total
		_dirty = true
	return bites
