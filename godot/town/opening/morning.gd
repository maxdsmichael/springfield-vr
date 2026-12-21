extends RefCounted
## The opening happens on a clear morning, whatever the hour and weather in the town. Only the look
## changes. The clocks, the forecast and all it has wet or covered stay, and the same numbers go back.

var _town: Node
var _was := {}


func _init(town: Node) -> void:
	_town = town


func dress() -> void:
	var house: House = _town.house
	var weather: Node3D = _town.weather
	var env: Environment = _town._env
	if not _was.is_empty() or (house.overcast == 0.0 and House.time_weights(house.solar_hour).x > 0.99 and not weather.fall.visible):
		return
	_was = {"hour": house.solar_hour, "time": house.time_of_day, "step": house._cycle_accum, "cloud": house.overcast,
			"light": env.ambient_light_energy, "tint": env.ambient_light_color, "lift": weather._lift, "cast": weather._cast,
			"weather": weather.visible, "gutters": _town.channels.visible}
	weather.hide()   # paused rain would hang in the air
	_town.channels.hide()
	_sky(0.0)
	house.set_time_of_day("day")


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
	house._apply_solar_hour(true)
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
		sky.set_shader_parameter("cyclone", Vector3.ZERO)   # the storm sets it again as it goes on
	_town.weather._set_light(0.0)
	_town.weather.cloud_cover_changed.emit()
