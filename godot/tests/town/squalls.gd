# Run with --pc-detail --run-shot-script res://tests/town/squalls.gd.
# A seek may move the weather in the picture, never the live simulation.
extends Node

var _app: Node
var _play: Node
var _weather: Node
var _fall: Node
var _sky: ShaderMaterial
var _errors := 0
var _checks := 0


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		print("FAIL ", label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func run(app: Node) -> void:
	_app = app
	_weather = app.weather
	_fall = _weather.fall
	_sky = app.get_node("Skyline").mesh.material
	_play = app.opening.playback
	app.seasons.choose("clear")
	await _frames(5)
	_check(not app.squalls.is_processing(), "a dry town needs no wind tick")
	var unsheltered := PackedStringArray()
	var clipped := PackedStringArray()
	var field := Rect2(_weather.cover.origin, Vector2.ONE * _weather.cover.span_m)
	for lot: Dictionary in app.lots:
		if not field.encloses(lot.rect):
			clipped.append(lot.id)
		var c: Vector2 = lot.rect.get_center()
		if not _weather.cover.under_roof(Vector3(c.x, 1.25, c.y)):
			unsheltered.append(lot.id)
	_check(unsheltered.is_empty(), "building centres outside the rain map %s" % [unsheltered])
	_check(clipped.is_empty(), "building edges outside the rain map %s" % [clipped])
	_check(not _weather.cover.under_roof(Vector3(-128, 1.2, 14.8)), "the road outside school is open to rain")
	app.seasons.choose("winter")
	await _frames(6)
	var normal: float = app._env.fog_density
	await _film("blizzard")
	_check(app._env.fog_density > normal * 1.6, "blowing snow shortens the view")
	await _classic()
	await _film("hurricane")
	await _classic()
	app.seasons.choose("clear")
	await _frames(4)
	_check(not app.squalls.is_processing() and not _fall.visible and app._env.fog_density < normal,
			"return to clear air stops the batch and wind")
	print("SQUALL CHECKS ", _checks, " failures ", _errors)
	if _errors:
		get_tree().quit(1)


func _live() -> Array:
	return [_weather.mode, _weather.wind, _weather.hurricane.time, _weather._elapsed, _weather._next_flash,
			_weather._outage_age, _fall._travel, _fall.frost, _weather.cover.upstream, _app.grid.roof_collected_litres,
			WaterDrain.roof_rain_litres, WaterDrain.roof_transit_litres]


func _look() -> Array:
	var result := [_fall.drops.visible, _fall.drops.global_position, _fall.drops.multimesh.visible_instance_count,
			_fall.air.get_shader_parameter("travel"), _fall.air.get_shader_parameter("upstream"),
			_fall.air.get_shader_parameter("cabins"), _sky.get_shader_parameter("sky_flash"),
			_sky.get_shader_parameter("cyclone"), _app._env.ambient_light_energy, _app._env.fog_density,
			_app._env.fog_light_energy, _app._env.fog_light_color, _weather.leaves.art._season]
	for pane in _fall.panes:
		result.append(pane.visible)
	for tree in _weather.snow_play.trees.trees:
		for coat in tree.coat:
			result.append(coat.visible)
	for crown: ShaderMaterial in _app.house.crown_materials:
		result.append(crown.get_shader_parameter("wind"))
	return result


func _seek(seconds: float) -> void:
	_play.seconds = seconds
	_play._show_frame()


func _views(mode: String) -> void:
	var args := OS.get_cmdline_user_args()
	if not "--views" in args or DisplayServer.get_name() == "headless":
		return
	var path := args[args.find("--views") + 1]
	_play._over.hide()
	for at: float in [8.26, 8.97, 10.6, 17.5, 20.8, 44.8, 51.1, 54.6, 58.3, 62.2]:
		_seek(at)
		await _frames(3)
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		_check(image.save_jpg(path.path_join("%s-%.2f.jpg" % [mode, at]), 0.97) == OK, "saved view")
	_play._over.show()


func _start(classic: bool) -> void:
	_play.start(classic)
	for i in 240:
		if _play._phase == _play.Phase.RUN:
			break
		await get_tree().process_frame
	_play.pause(true)
	_check(_play.paused, "the film reaches the pause control")


func _classic() -> void:
	var before := _look()
	await _start(true)
	_seek(10.0)
	_check(not _weather.visible and _app._env.fog_density < 0.002 and _weather.leaves.art._season == "summer",
			"the classic shows a dry summer morning")
	_play.stop()
	_check(before == _look(), "classic restores sky, wind, branches and fog in " + _weather.mode)


func _film(mode: String) -> void:
	_app.seasons.choose(mode)
	await _frames(8)
	var live := _live()
	var before := _look()
	await _start(false)
	_check(not _fall.drops.visible, "the title stage has no airborne drops")
	_seek(8.26)
	_check(_fall.drops.visible and _fall.drops.global_position == _app.opening.camera.global_position,
			"weather follows the high camera in " + mode)
	if mode == "hurricane":
		var flash: Vector3 = _sky.get_shader_parameter("sky_flash")
		_check(flash.z > 0.17, "the storm front lights the sky")
	_seek(10.6)
	_check(_fall.drops.global_position == _app.opening.camera.global_position
			and _app.landscape._wind == _app.get_node("Cooling towers").steam.get_shader_parameter("wind"),
			"school, street and towers share one gust")
	var held := _look()
	await _frames(4)
	_check(_look() == held, "paused wind and rain stand still")
	_seek(17.5)
	_check(_weather.cover.under_roof(_fall.drops.global_position), "the classroom is sheltered")
	_check(_app._env.fog_density < held[9], "less mist inside than outside")
	_seek(44.8)
	_check(_fall.air.get_shader_parameter("cabins") == 1, "the sedan cabin has cover")
	_seek(54.6)
	_check(_fall.air.get_shader_parameter("cabins") == 2, "the wagon cabin has cover")
	if mode == "hurricane":
		_seek(20.0)
		var front: Vector2 = _app.landscape._wind
		_seek(58.0)
		_check(_app.landscape._wind.length() < 0.5 and _fall.drops.multimesh.visible_instance_count < 1000,
				"the hurricane eye reaches the camera")
		_seek(70.0)
		_check(front.dot(_app.landscape._wind) < 0.0, "the back wall reverses the wind")
	else:
		_seek(22.0)
		_check(_fall.air.get_shader_parameter("whiteout") and _fall.drops.multimesh.visible_instance_count > 10000
				and _app.landscape._wind.length() > 3.0, "the blizzard drives snow sideways")
	_seek(75.0)
	_check(not _fall.drops.visible, "the credits stay clear")
	_seek(10.6)
	_check(_look() == held, "rewinding returns to the same gust, sky and rain pattern")
	await _views(mode)
	_check(_live() == live, "weather clocks, power and water stayed paused")
	_play.stop()
	_check(_look() == before and _live() == live, "the town gets its original weather back")
