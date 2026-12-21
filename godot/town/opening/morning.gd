extends RefCounted
## The opening happens on a clear morning, whatever the hour and weather in the town. Only the look
## changes. The clocks, the forecast and all it has wet or covered stay, and the same numbers go back.

var _town: Node
var _was := {}
var _cyclones := {}


func _init(town: Node) -> void:
	_town = town


func dress() -> void:
	var house: House = _town.house
	var weather: Node3D = _town.weather
	var env: Environment = _town._env
	if not _was.is_empty() or (house.overcast == 0.0 and House.time_weights(house.solar_hour).x > 0.99
			and not weather.fall.visible and house._sky_flash == Color.BLACK):
		return
	_was = {"hour": house.solar_hour, "time": house.time_of_day, "step": house._cycle_accum, "cloud": house.overcast,
			"light": env.ambient_light_energy, "tint": env.ambient_light_color, "lift": weather._lift, "cast": weather._cast,
			"weather": weather.visible, "gutters": _town.channels.visible}
	weather.hide()   # paused rain would hang in the air
	_town.channels.hide()
	_sky(0.0)
	house.set_time_of_day("day")
	# The weather clock is paused. Hide a bolt without cancelling it or the thunder on its way.
	for sky: ShaderMaterial in house.sky_materials:
		_cyclones[sky] = sky.get_shader_parameter("cyclone")
		sky.set_shader_parameter("cyclone", Vector3.ZERO)
		sky.set_shader_parameter("sky_flash", Vector3.ZERO)
	if weather._flash > 0.0 and Settings.pc_detail:
		weather.lightning_changed.emit(0.0, weather._bearing)


func undress() -> void:
	if _was.is_empty():
		return
	var house: House = _town.house
	var weather: Node3D = _town.weather
	var env: Environment = _town._env
	weather.visible = _was.weather
	_town.channels.visible = _was.gutters
	_sky(_was.cloud)
	house.time_of_day = _was.time
	house.solar_hour = _was.hour
	house._apply_solar_hour(true)   # also restores sky_flash
	for sky: ShaderMaterial in _cyclones:
		sky.set_shader_parameter("cyclone", _cyclones[sky])
	_cyclones.clear()
	if weather._flash > 0.0 and Settings.pc_detail:
		weather.lightning_changed.emit(weather._flash * weather._flash_gain, weather._bearing)
	house._cycle_accum = _was.step
	env.ambient_light_energy = _was.light
	env.ambient_light_color = _was.tint
	weather._lift = _was.lift
	weather._cast = _was.cast
	_was.clear()


func _sky(cloud: float) -> void:
	_town.house.overcast = cloud
	for sky: ShaderMaterial in _town.house.sky_materials:
		sky.set_shader_parameter("overcast", cloud)
	_town.weather._set_light(0.0)
	_town.weather.cloud_cover_changed.emit()
