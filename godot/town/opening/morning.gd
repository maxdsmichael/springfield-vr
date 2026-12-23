extends RefCounted
## Classic intro borrows a clear morning, whatever the hour and weather in the town. Only the look
## changes. The clocks, the forecast and all it has wet or covered stay, and the same numbers go back.

var _town: Node
var _was := {}
var _clouds := {}
var _crowns := {}
var _snow: Array[MeshInstance3D] = []


func _init(town: Node) -> void:
	_town = town


func dress(season := "summer", mode := "clear", hour := "day") -> void:
	var house: House = _town.house
	var weather: Node3D = _town.weather
	remember()
	weather.visible = mode in ["rain", "storm", "hurricane"] or mode in Settings.SNOW_LEVELS
	_town.channels.hide()
	weather.leaves.art.season(season)
	var fall: Node3D = weather.fall
	fall.set_picture(mode, mode == "hurricane")
	fall._drip.hide()
	# Paint the driveway without filling, melting or erasing the player's snow.
	var drive: Node3D = fall.drive
	drive.visible = fall.level > 0
	if drive.visible:
		var depth: float = drive.DEPTH[fall.level]
		drive.paint.set_shader_parameter("ceiling", depth)
		drive.paint.set_shader_parameter("fallen", depth * .56)
		drive.paint.set_shader_parameter("snowed_in", fall.level == drive.DEEP)
	for part in _snow:
		part.visible = drive.visible
	house._sky_flash = Color.BLACK
	if weather._flash > 0.0:
		weather.lightning_changed.emit(0.0, weather._bearing)
	_sky(weather.OVERCAST[mode])
	house.set_time_of_day(hour)


# The first call counts, until undress() has given it all back.
func remember() -> void:
	if not _was.is_empty():
		return
	var house: House = _town.house
	var weather: Node3D = _town.weather
	var env: Environment = _town._env
	var fall: Node3D = weather.fall
	var drive: Node3D = fall.drive
	_was = {"hour": house.solar_hour, "time": house.time_of_day, "step": house._cycle_accum, "cloud": house.overcast,
			"light": env.ambient_light_energy, "tint": env.ambient_light_color, "lift": weather._lift, "cast": weather._cast,
			"fog": env.fog_density, "mist": env.fog_light_color, "brightness": env.fog_light_energy,
			"lamp": house._room_levels.get(house.get_node("front-porch"), 1.0), "porch": _town._porch,
			"flash": house._sky_flash, "leaves": weather.leaves.art._season,
			"weather": weather.visible, "gutters": _town.channels.visible,
			"drops": fall.drops.multimesh.visible_instance_count, "drip": fall._drip.visible,
			"frost": fall.frost, "drive": drive.visible, "ceiling": drive.paint.get_shader_parameter("ceiling"),
			"fallen": drive.paint.get_shader_parameter("fallen"), "deep": drive.paint.get_shader_parameter("snowed_in")}
	for tree in weather.snow_play.trees.trees:
		for part: MeshInstance3D in tree.coat:
			if part.visible:
				_snow.append(part)
	for paint: ShaderMaterial in house.crown_materials:
		_crowns[paint] = paint.get_shader_parameter("wind")
		paint.set_shader_parameter("wind", Vector2.ZERO)
	for sky: ShaderMaterial in house.sky_materials:
		_clouds[sky] = sky.get_shader_parameter("cyclone")
		sky.set_shader_parameter("cyclone", Vector3.ZERO)


func undress() -> void:
	if _was.is_empty():
		return
	var house: House = _town.house
	var weather: Node3D = _town.weather
	var env: Environment = _town._env
	var fall: Node3D = weather.fall
	fall.set_picture(weather.mode, weather.cover.driving)
	fall.drops.multimesh.visible_instance_count = _was.drops
	fall.frost = _was.frost
	fall.glass.set_shader_parameter("frost", _was.frost)
	fall._drip.visible = _was.drip
	fall.drive.visible = _was.drive
	fall.drive.paint.set_shader_parameter("ceiling", _was.ceiling)
	fall.drive.paint.set_shader_parameter("fallen", _was.fallen)
	fall.drive.paint.set_shader_parameter("snowed_in", _was.deep)
	weather.visible = _was.weather
	_town.channels.visible = _was.gutters
	for part in _snow:
		part.show()
	for paint: ShaderMaterial in _crowns:
		paint.set_shader_parameter("wind", _crowns[paint])
	for sky: ShaderMaterial in _clouds:
		sky.set_shader_parameter("cyclone", _clouds[sky])
	_snow.clear()
	_crowns.clear()
	_clouds.clear()
	house._sky_flash = _was.flash
	if weather._flash > 0.0:
		weather.lightning_changed.emit(weather._flash * weather._flash_gain, weather._bearing)
	_sky(_was.cloud)
	house.time_of_day = _was.time
	house.solar_hour = _was.hour
	weather.leaves.art.season(_was.leaves)
	house._apply_solar_hour(true)
	house._cycle_accum = _was.step
	# The film's hours worked the lamp at 742's door. Leave it as somebody had switched it.
	_town._porch = _was.porch
	house.dim(house.get_node("front-porch"), _was.lamp)
	env.ambient_light_energy = _was.light
	env.ambient_light_color = _was.tint
	env.fog_density = _was.fog
	env.fog_light_color = _was.mist
	env.fog_light_energy = _was.brightness
	weather._lift = _was.lift
	weather._cast = _was.cast
	_was.clear()


func _sky(cloud: float) -> void:
	_town.house.overcast = cloud
	for sky: ShaderMaterial in _town.house.sky_materials:
		sky.set_shader_parameter("overcast", cloud)
	_town.weather._set_light(0.0)
	_town.weather.cloud_cover_changed.emit()
