# All airborne drops share one draw. Glass and wet paving have separate
# surfaces so the clear-weather window shader pays nothing for rain.
extends Node3D

const Cover := preload("res://lib/rain_cover.gd")
const DROPS := 1780
const DOWNPOUR := 2700
const SQUALL := DOWNPOUR * 5
const RAIN_SPEED := 8.0
const FLAKES := 980
const SNOW_SPEED := 1.08
const COUNTS := [0, 365, FLAKES, 2310, 1840]
const FALL_SPEEDS := [RAIN_SPEED, .78, SNOW_SPEED, 1.48, 1.21]
const WIND_SCALES := [1.0, .10, .18, .80, .53]
const RIME := [0.0, .38, .68, 1.0, .94]
var level := 0
var speed := RAIN_SPEED
var wind_scale := 1.0
var frost := 0.0
var cover: Cover
var drops := MultiMeshInstance3D.new()
var air := ShaderMaterial.new()
var glass := ShaderMaterial.new()
var paving := ShaderMaterial.new()
var drive := preload("res://lib/drive_snow.gd").new()
var _snow := false
var _town := false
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
	_town = house.layout.has("town_rooms") and Settings.pc_detail
	cover = shelter
	add_child(drive)
	air.shader = preload("res://shaders/rain.gdshader")
	air.set_shader_parameter("detailed", Settings.pc_detail)
	glass.shader = preload("res://shaders/rain_glass.gdshader")
	glass.set_shader_parameter("detailed", Settings.pc_detail)
	glass.render_priority = 3
	paving.shader = preload("res://shaders/rain_paving.gdshader")
	# Read the two fixed outdoor bulbs once. The same switches that
	# control their halos control the reflections, including power cuts.
	for lamp in house.behaviours:
		if lamp.get_script() != preload("res://behaviours/lamp.gd") or not house._yards.has(String(lamp.room.name)):
			continue
		var halo := lamp.prop.find_child("LampHalo", true, false) as MeshInstance3D
		if halo:
			var key := &"porch" if lamp.room.name == &"front-porch" else &"patio"
			halo.visibility_changed.connect(_bulb_changed.bind(halo, key))
			_bulb_changed(halo, key)
	paving.render_priority = -2   # the ground is under all that is see-through: spray, drops, wheel tracks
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
	drive.setup(house, cover, map)
	for m: ShaderMaterial in [air, paving]:
		m.set_shader_parameter("heights", cover.texture)
		m.set_shader_parameter("field", Vector3(cover.origin.x, cover.origin.y, 1.0 / cover.span_m))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = SQUALL if Settings.pc_detail else DOWNPOUR
	batch.custom_aabb = AABB(Vector3(-15.4, -5.4, -15.4), Vector3(30.8, 11.8, 30.8))
	var rng := RandomNumberGenerator.new()
	rng.seed = 117
	for i in batch.instance_count:
		batch.set_instance_transform(i, Transform3D.IDENTITY)
		batch.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	drops.multimesh = batch
	drops.material_override = air
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drops)
	for i in _view.windows.size():
		var w: Dictionary = _view.windows[i]
		var b: AABB = w.box
		if _bay_glass(house, i, w.room, b.get_center()):
			continue
		var n := Vector3.ZERO
		n[w.axis] = w.out
		var pane := _surface(Vector2(b.size[2 - w.axis], b.size.y), glass)
		pane.transform = Transform3D(Basis.looking_at(-n, Vector3.UP), b.get_center() + n * 0.01)
		_add_sheet(i, pane)
		for sash in house.sashes:
			if sash.room == w.room and sash.panes[0].global_position.distance_to(b.get_center()) < .1:
				var yard := ""
				var outside := b.get_center() + n * .35
				var best := INF
				for key: String in house._yards:
					if _view.rooms.has(key):
						var box: AABB = _view.rooms[key]
						var gap := outside.distance_squared_to(outside.clamp(box.position, box.end))
						if gap < best:
							best = gap
							yard = key
				sash.weather_pane(pane, yard)
				break
	for pair: Array in house.layout.get("paving", []):
		var b := Cover.bounds(pair)
		var patch := _surface(Vector2(b.size.x, b.size.z), paving)
		patch.rotation.x = -PI * 0.5
		patch.position = b.get_center() + Vector3.UP * 0.003
		# The street is still visible from several steps inside the house.
		# Keep the water for as long as the yard itself is drawn.
		_view.add_yard_visual(patch)
		patches.append(patch)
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


# A bay has three sheets for one opening. The same sheet is visible
# from the room and its yard, including when the room is put away.
func _add_sheet(i: int, pane: MeshInstance3D) -> void:
	panes.append(pane)
	pane.set_meta("window_index", i)
	_view.add_window_effect(i, pane)


# Keep the rain under the weather switch. Each sheet follows its own
# light, including the angled returns when they swing open.
func _bay_glass(house: House, i: int, room: String, at: Vector3) -> bool:
	for bay in house.bays:
		if bay.room != room or bay.opening.global_position.distance_squared_to(at) > .01:
			continue
		for light: MeshInstance3D in [bay.center, bay.leaves[0].panes[0], bay.leaves[1].panes[0]]:
			var sheet := _surface(light.mesh.size, glass)
			var follow := RemoteTransform3D.new()
			follow.position.z = .009
			light.add_child(follow)
			follow.remote_path = follow.get_path_to(sheet)
			sheet.global_transform = follow.global_transform
			_add_sheet(i, sheet)
		return true
	return false


func _bulb_changed(halo: MeshInstance3D, key: StringName) -> void:
	var pos := halo.global_position
	paving.set_shader_parameter(key, Vector4(pos.x, pos.y, pos.z, float(halo.is_visible_in_tree())))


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
	set_picture(mode, cover.driving)
	drive.change(level)
	_drip.hide()
	_until_leak = randf_range(2.0, 5.8)


# The opening can borrow the drops without resetting tracks, leaks or snowfall.
func set_picture(mode: String, driving: bool) -> void:
	level = Settings.SNOW_LEVELS.get(mode, 0)
	_snow = level > 0
	speed = FALL_SPEEDS[level]
	wind_scale = WIND_SCALES[level]
	# The open town gets blowing snow. Wind, shelter and flake streaks
	# all follow this same speed, including when the picture is paused.
	var whiteout := _town and mode == "blizzard"
	if whiteout:
		wind_scale = 3.5
	air.set_shader_parameter("whiteout", whiteout)
	frost = maxf(.12, frost) if _snow else 0.0
	glass.set_shader_parameter("frost", frost)
	visible = _snow or mode in ["rain", "storm", "hurricane"]
	air.set_shader_parameter("driving", driving)
	paving.set_shader_parameter("driving", driving)
	air.set_shader_parameter("snow", _snow)
	for patch in patches:
		patch.visible = visible and not _snow
	var count: int = COUNTS[level] if _snow else DOWNPOUR if mode == "storm" else DROPS
	drops.multimesh.visible_instance_count = SQUALL if whiteout else count * 3 if Settings.pc_detail else count


func sunlight(hour: float) -> void:
	var light := 0.52 + 0.48 * smoothstep(4.8, 7.5, hour) * (1.0 - smoothstep(17.5, 20.0, hour))
	air.set_shader_parameter("light", light)
	glass.set_shader_parameter("light", light)
	paving.set_shader_parameter("light", light)
	# A low sun colours the sky in the puddles before the street goes dark.
	var twilight := 1.0 - smoothstep(0.15, 1.85, minf(absf(hour - 6.0), absf(hour - 18.6)))
	paving.set_shader_parameter("twilight", twilight)
	drive.paint.set_shader_parameter("light", light * light)


func show_panes(eye: Vector3) -> void:
	# The glass shader has faded to zero at 14 m. Allow for motion
	# between checks before skipping the draw altogether.
	for pane in panes:
		pane.visible = pane.position.distance_squared_to(eye) < 16.0 * 16.0


# Called at five Hz. Sky cards and impostor windows still get droplets.
func nearby(eye: Vector3, wind: Vector2, gust: float) -> void:
	show_panes(eye)
	if _snow:
		if Settings.pc_detail:
			air.set_shader_parameter("gust", gust)
		# Condensation forms slowly along the cold sash. The same glass
		# pass draws either frost or rain, never both.
		if frost != RIME[level]:
			frost = move_toward(frost, RIME[level], .022)
			glass.set_shader_parameter("frost", frost)
		return
	air.set_shader_parameter("gust", gust)
	if cover.driving:
		# Drawing a shorter prefix of the same drop field avoids a new
		# random pattern every time a band of rain moves across the yard.
		drops.multimesh.visible_instance_count = band_count(gust)
	paving.set_shader_parameter("gust", gust)
	glass.set_shader_parameter("gust", gust)
	glass.set_shader_parameter("wind", wind)


static func band_count(gust: float) -> int:
	return roundi(lerpf(690.0, SQUALL, smoothstep(.0, .92, gust)))


func advance(eye: Vector3, wind: Vector2, dt: float) -> void:
	if _snow:
		drive.advance(dt)
	drops.global_position = eye
	_travel += Vector3(wind.x, -speed, wind.y) * dt
	air.set_shader_parameter("travel", _travel)
	air.set_shader_parameter("upstream", cover.upstream)
	if cover.driving:
		paving.set_shader_parameter("upstream", cover.upstream)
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
