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


func dress() -> void:
	var house: House = _town.house
	var weather: Node3D = _town.weather
	var env: Environment = _town._env
	if not _was.is_empty() or (house.overcast == 0.0 and House.time_weights(house.solar_hour).x > 0.99
			and not weather.fall.visible and weather.season == "summer" and house._sky_flash == Color.BLACK):
		return
	_was = {"hour": house.solar_hour, "time": house.time_of_day, "step": house._cycle_accum, "cloud": house.overcast,
			"light": env.ambient_light_energy, "tint": env.ambient_light_color, "lift": weather._lift, "cast": weather._cast,
			"fog": env.fog_density, "mist": env.fog_light_color, "brightness": env.fog_light_energy,
			"flash": house._sky_flash, "leaves": weather.leaves.art._season,
			"weather": weather.visible, "gutters": _town.channels.visible}
	weather.hide()   # paused rain would hang in the air
	_town.channels.hide()
	# The yard trees and their snow belong to the house itself. Keep the
	# exact load on every branch, including ones the player shook bare.
	weather.leaves.art.season("summer")
	for tree in weather.snow_play.trees.trees:
		for part: MeshInstance3D in tree.coat:
			if part.visible:
				_snow.append(part)
				part.hide()
	for paint: ShaderMaterial in house.crown_materials:
		_crowns[paint] = paint.get_shader_parameter("wind")
		paint.set_shader_parameter("wind", Vector2.ZERO)
	for sky: ShaderMaterial in house.sky_materials:
		_clouds[sky] = sky.get_shader_parameter("cyclone")
		sky.set_shader_parameter("cyclone", Vector3.ZERO)
	house._sky_flash = Color.BLACK
	if weather._flash > 0.0:
		weather.lightning_changed.emit(0.0, weather._bearing)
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
