# All airborne drops share one draw. Glass and wet paving have separate
# surfaces so the clear-weather window shader pays nothing for rain.
extends Node3D

const Cover := preload("res://lib/rain_cover.gd")
const DROPS := 1780
const DOWNPOUR := 2700
const RAIN_SPEED := 8.0
const FLAKES := 980
const SNOW_SPEED := 1.08
const COUNTS := [0, 365, FLAKES, 2310]
const FALL_SPEEDS := [RAIN_SPEED, .78, SNOW_SPEED, 1.48]
const WIND_SCALES := [1.0, .10, .18, .80]
const RIME := [0.0, .38, .68, 1.0]
var level := 0
var speed := RAIN_SPEED
var wind_scale := 1.0
var frost := 0.0
var cover: Cover
var drops := MultiMeshInstance3D.new()
var air := ShaderMaterial.new()
var glass := ShaderMaterial.new()
var paving := ShaderMaterial.new()
var powder := ShaderMaterial.new()
var drive := preload("res://lib/drive_snow.gd").new()
var _lawns: Array[MeshInstance3D] = []
var _snow := false
var panes: Array[MeshInstance3D] = []
var patches: Array[MeshInstance3D] = []
var _travel := Vector3.ZERO
var _view: RoomView
var _drip := MeshInstance3D.new()
var _leak := Vector3.ZERO
var _fall := 0.0
var _until_leak := 0.0


func setup(house: House, shelter: Cover) -> void:
	_view = house.view
	cover = shelter
	add_child(drive)
	drive.setup(house)
	air.shader = preload("res://shaders/rain.gdshader")
	glass.shader = preload("res://shaders/rain_glass.gdshader")
	glass.render_priority = 3
	paving.shader = preload("res://shaders/rain_paving.gdshader")
	powder.shader = preload("res://shaders/snow_ground.gdshader")
	# A small fixed patch of noise, shared by all the paving. Sampling it
	# is cheaper than calculating overlapping pools in each eye.
	var noise := FastNoiseLite.new()
	noise.frequency = 0.029
	noise.fractal_octaves = 3
	var pattern := noise.get_seamless_image(192, 192)
	pattern.generate_mipmaps()
	var map := ImageTexture.create_from_image(pattern)
	glass.set_shader_parameter("crystals", map)
	paving.set_shader_parameter("pools", map)
	powder.set_shader_parameter("drifts", map)
	for m: ShaderMaterial in [air, paving, powder]:
		m.set_shader_parameter("heights", cover.texture)
		m.set_shader_parameter("field", Vector3(Cover.ORIGIN.x, Cover.ORIGIN.y, 1.0 / Cover.SPAN))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = DOWNPOUR
	batch.custom_aabb = AABB(Vector3(-8.2, -2.2, -8.2), Vector3(16.4, 9.4, 16.4))
	var rng := RandomNumberGenerator.new()
	rng.seed = 117
	for i in DOWNPOUR:
		batch.set_instance_transform(i, Transform3D.IDENTITY)
		batch.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	drops.multimesh = batch
	drops.material_override = air
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drops)
	for w: Dictionary in _view.windows:
		var b: AABB = w.box
		var n := Vector3.ZERO
		n[w.axis] = w.out
		var pane := _surface(Vector2(b.size[2 - w.axis], b.size.y), glass)
		pane.transform = Transform3D(Basis.looking_at(-n, Vector3.UP), b.get_center() + n * 0.01)
		panes.append(pane)
	for pair: Array in house.layout.get("paving", []):
		var b := Cover.bounds(pair)
		var patch := _surface(Vector2(b.size.x, b.size.z), paving)
		patch.rotation.x = -PI * 0.5
		patch.position = b.get_center() + Vector3.UP * 0.003
		patches.append(patch)
	# One snow surface per yard, including its paths around the house.
	for yard: String in house.layout.get("yards", {}):
		var tiles := ImmediateMesh.new()
		tiles.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for pair: Array in [house.layout.yards[yard]] + house.layout.get("also", {}).get(yard, []):
			var b := Cover.bounds(pair)
			for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
				tiles.surface_add_vertex(b.position + Vector3(b.size.x * corner.x, 0.004, b.size.z * corner.y))
		tiles.surface_end()
		var lawn := MeshInstance3D.new()
		lawn.mesh = tiles
		lawn.material_override = powder
		lawn.set_meta("no_ink", true)
		lawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lawn)
		_lawns.append(lawn)
	var bead := SphereMesh.new()
	bead.radius = 0.009
	bead.height = 0.033
	bead.radial_segments = 6
	bead.rings = 3
	_drip.mesh = bead
	_drip.material_override = Water.paint()
	_drip.set_meta("no_ink", true)
	_drip.hide()
	add_child(_drip)
	hide()


func _surface(size: Vector2, paint: ShaderMaterial) -> MeshInstance3D:
	var surface := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	surface.mesh = quad
	surface.material_override = paint
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.set_meta("no_ink", true)
	add_child(surface)
	return surface


func change(mode: String) -> void:
	level = Settings.SNOW_LEVELS.get(mode, 0)
	_snow = level > 0
	speed = FALL_SPEEDS[level]
	wind_scale = WIND_SCALES[level]
	frost = maxf(.12, frost) if _snow else 0.0
	glass.set_shader_parameter("frost", frost)
	powder.set_shader_parameter("snowfall", RIME[level])
	drive.change(level)
	visible = _snow or mode in ["rain", "storm"]
	air.set_shader_parameter("snow", _snow)
	for lawn in _lawns:
		lawn.visible = _snow
	for pane in panes:
		pane.visible = false
	for patch in patches:
		patch.visible = false
	drops.multimesh.visible_instance_count = COUNTS[level] if _snow else DOWNPOUR if mode == "storm" else DROPS
	_drip.hide()
	_until_leak = randf_range(2.0, 5.8)


func sunlight(hour: float) -> void:
	var light := 0.52 + 0.48 * smoothstep(4.8, 7.5, hour) * (1.0 - smoothstep(17.5, 20.0, hour))
	air.set_shader_parameter("light", light)
	glass.set_shader_parameter("light", light)
	paving.set_shader_parameter("light", light)
	powder.set_shader_parameter("light", light * light)
	drive.paint.set_shader_parameter("light", light * light)


# Called at five Hz. Sky cards and impostor windows still get droplets.
func nearby(eye: Vector3, wind: Vector2, gust: float) -> void:
	for i in panes.size():
		panes[i].visible = panes[i].position.distance_squared_to(eye) < 64.0
	if _snow:
		# Condensation forms slowly along the cold sash. The same glass
		# pass draws either frost or rain, never both.
		if frost != RIME[level]:
			frost = move_toward(frost, RIME[level], .022)
			glass.set_shader_parameter("frost", frost)
		return
	for patch in patches:
		var box := (patch.transform * patch.mesh.get_aabb()).grow(9.0)
		patch.visible = box.has_point(eye)
	air.set_shader_parameter("gust", gust)
	paving.set_shader_parameter("gust", gust)
	glass.set_shader_parameter("gust", gust)
	glass.set_shader_parameter("wind", wind)


func advance(eye: Vector3, wind: Vector2, dt: float) -> void:
	if _snow:
		drive.advance(dt)
	drops.global_position = eye
	_travel += Vector3(wind.x, -speed, wind.y) * dt
	air.set_shader_parameter("travel", _travel)
	air.set_shader_parameter("upstream", cover.upstream)
	if cover.radius > 0.0 or _was_open:
		var p := cover.canopy.origin
		var disk := Vector4(p.x, p.y, p.z, cover.radius)
		air.set_shader_parameter("canopy", disk)
		air.set_shader_parameter("normal_up", cover.canopy.basis.y)
		paving.set_shader_parameter("upstream", cover.upstream)
		paving.set_shader_parameter("canopy", disk)
		paving.set_shader_parameter("normal_up", cover.canopy.basis.y)
		_was_open = cover.radius > 0.0
	if not _snow and cover.tree.has_volume() and eye.distance_squared_to(cover.tree.get_center()) < 18.0:
		_drip_through_boards(dt)
	else:
		_drip.hide()


var _was_open := false


func _drip_through_boards(dt: float) -> void:
	_until_leak -= dt
	if _until_leak <= 0:
		var roof := cover.tree
		_leak = roof.get_center() + Vector3(0.68 if randf() < 0.5 else -0.71, 0, 0.38)
		_leak.y = roof.position.y
		_fall = 0.0
		_until_leak = randf_range(3.2, 11.0)
		_drip.show()
	if not _drip.visible:
		return
	_fall += dt
	_drip.position = _leak - Vector3.UP * 4.905 * _fall * _fall
	if cover.shelter(_drip.position) > 0.0:
		_drip.hide()
	elif _drip.position.y <= _leak.y - 2.18:
		_drip.hide()
		Sounds.play("rain_drip", _leak - Vector3.UP * 2.18, -9.0, randf_range(0.96, 1.04))
