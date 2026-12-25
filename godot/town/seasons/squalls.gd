extends Node3D
## On foot the town shares the house's real wind, shelter map and rain.
## In the film only their picture moves. The weather clock, power, sound
## and every litre of water stay paused in the town.

const Weather := preload("res://lib/weather.gd")
const Fall := preload("res://lib/precipitation.gd")
const CHANGE := 4.0     # seconds for the air and the drops of one weather to give way to the next
const SNOW_HAZE := [0.0, 0.12, 0.44, 0.96, 0.77]
var _town: Node
var _driver: Node      # knows which car you sit in
var _weather: Weather
var _fall: Fall
var _env: Environment
var _sky: ShaderMaterial
var _steam: ShaderMaterial
var _mode := ""
var _wet := false
var _wind := Vector2.INF
var _cabins := 0
var _sedan_pose := Transform3D.IDENTITY
var _wagon_pose := Transform3D.IDENTITY

var _camera: Camera3D
var _path := preload("res://town/seasons/squalls/wind_path.gd").new()
var _phase := 0.0
var _saved := {}
var _paints := {}
var _panes := PackedByteArray()
var _last_eye := Vector3.INF
var _last_flash := -1.0
var _thick := 1.0      # how much of this weather's haze has gathered
var _dawn := 0.0
var _day := 1.0
var _blend := 1.0      # how far the last change of weather has got
var _shown := {}       # the air as it is drawn now, and as it was when the weather changed
var _from := {}
var _aim := {"snow_air": 0.0, "closed": 0.0, "density": 0.0012, "energy": 1.0, "colour": Color.WHITE}
var _count := 0        # drops of this weather when it is in full swing
var _leaving := 0      # and of the one before, still coming down after it
var _gone := ""        # which weather that was
var _held := []        # a change that the film has interrupted
var _shower := false   # the wet came from rain, not from melting snow


func setup(town: Node) -> void:
	_town = town
	_driver = town.get_meta("town_driver")
	_weather = town.weather
	_fall = _weather.fall
	_env = town._env
	_sky = town.get_node("Skyline").mesh.material
	_steam = town.get_node("Cooling towers").steam
	_fall.air.set_shader_parameter("cabins", 0)
	process_priority = _weather.process_priority + 1
	set_process(false)


func set_climate(_season: String, mode: String) -> void:
	var changed := mode != _mode
	if changed and _town.landscape.easing:
		_from = _shown.duplicate()
		_blend = 0.0
	var was := _mode
	var wet := _wet
	_mode = mode
	_count = _drops(mode)
	_wet = mode in Settings.SNOW_LEVELS or mode in ["rain", "storm", "hurricane"]
	_blow(_weather.wind if _wet else Vector2.ZERO)
	if changed:
		_leaving = 0
		if not _town.landscape.easing:
			arrive()
		elif wet and not _wet:
			_trail(was)
	set_process(_wet or _blend < 1.0)


# The last drops of a shower still come down when it is over. fall.change() has hidden them all.
func _trail(was: String) -> void:
	_gone = was
	var level: int = Settings.SNOW_LEVELS.get(was, 0)
	_leaving = _drops(was)
	_fall.speed = _fall.fall_speed(level)
	_fall.air.set_shader_parameter("snow", level > 0)
	_fall.air.set_shader_parameter("whiteout", was == "blizzard")
	for pane in _fall.panes:
		pane.hide()
	_fall.show()


# As many as fall.change() draws in the town.
func _drops(mode: String) -> int:
	if mode == "blizzard":
		return Fall.SQUALL
	return 3 * (Fall.COUNTS[Settings.SNOW_LEVELS[mode]] if mode in Settings.SNOW_LEVELS else Fall.DOWNPOUR if mode == "storm" else Fall.DROPS)


# The new weather is there: at once for a scene that was picked, or at the end of a change.
func arrive() -> void:
	var late := _blend < 1.0
	_blend = 1.0
	if _leaving > 0:
		_fall.hide()
	_leaving = 0
	set_process(_wet)
	_draw_air(late)


# The film shows the finished weather. Afterwards the change goes on from where it was.
func hold(on: bool) -> void:
	if on:
		_held = [_blend, _from, _leaving, _gone]
	arrive()
	if on or _held.is_empty():
		return
	if _held[0] < 1.0:
		_blend = _held[0]
		_from = _held[1]
		if _held[2] > 0:
			_trail(_held[3])
			_fall.drops.multimesh.visible_instance_count = roundi(_leaving * (1.0 - _blend))
		set_process(true)
		_draw_air()
	_held = []


# The ground and the sky change together (landscape.gd): while a shower gathers the cloud closes in
# and the haze thickens, and as it leaves the sun comes out on wet streets.
func ground_changed(ground: RefCounted) -> void:
	var full: float = ground.RAIN.get(_mode, 0.0)
	if full > 0.0:
		_thick = ground.rain / full
	elif _wet:
		# Snow that lies as deep as it has fallen takes minutes to gather. The flakes in the air do not.
		_thick = ground.flakes if ground.cover and not ground.held else minf(1.0, 3.0 * ground.snow / ground.SNOW[_mode])
	_aim.snow_air = SNOW_HAZE[Settings.SNOW_LEVELS.get(_mode, 0)] * _thick
	_sky.set_shader_parameter("showers", ground.rain)
	if _wet and _mode != "hurricane":    # that one brings its rain in bands (precipitation.gd)
		_fall.drops.multimesh.visible_instance_count = roundi(_count * maxf(0.05, _thick))
	# A hurricane opens and shuts its own sky (weather.gd).
	_aim.closed = 0.0 if _mode == "hurricane" else \
			maxf(smoothstep(0.0, 0.5, ground.rain) * 0.92, 0.8 * _thick * float(_mode in Settings.SNOW_LEVELS and _mode != "flurries"))
	_draw_air(_blend < 1.0)
	_town.landscape.air.rain(ground.rain > 0.02)
	var house: House = _town.house
	if _mode != "hurricane" and not is_equal_approx(house.overcast, ground.cloud):
		house.overcast = ground.cloud
		for sky in house.sky_materials:
			sky.set_shader_parameter("overcast", ground.cloud)
		_town._daylight(house.solar_hour)
	_low_air(ground)


# Mist lies in the hollows once the rain is over, and at dawn on a still day. A rainbow needs a
# wet town, a clearing sky and the sun.
func _low_air(ground: RefCounted) -> void:
	var over := 1.0 - smoothstep(0.0, 0.35, ground.rain)
	var haze: float = 0.85 * ground.wet * over * (1.0 - ground.snow)
	if not _wet:
		haze = maxf(haze, 0.9 * _dawn)
	var tint := Color(0.62, 0.74, 0.86).lerp(Color(0.10, 0.13, 0.25), 1.0 - _day)
	_town.landscape.air.set_mist(maxf(haze, 0.22 * ground.rain), tint.lerp(Color(0.95, 0.72, 0.62), 0.45 * _dawn))
	if ground.rain > 0.3:
		_shower = true
	elif ground.wet == 0.0 or ground.snow > 0.0:
		_shower = false
	_sky.set_shader_parameter("rainbow", 0.0 if not _shower else smoothstep(0.25, 0.55, ground.wet) * over * _day
			* (1.0 - smoothstep(0.05, 0.45, ground.cloud)) * (1.0 - smoothstep(0.0, 0.1, ground.snow)))


# Called after the town has set the base light and fog for this hour.
func set_hour(hour: float) -> void:
	_weather.relit()
	var part := House.time_weights(hour)
	_dawn = part.y
	_day = smoothstep(0.3, 0.9, part.x)
	_town.landscape.sunlight(hour, _town.house.overcast)
	_low_air(_town.landscape.ground)
	_aim.colour = _env.fog_light_color
	_aim.energy = _env.fog_light_energy
	if _mode in Settings.SNOW_LEVELS:
		var light := smoothstep(5.5, 7.5, hour) * (1.0 - smoothstep(17.5, 19.7, hour))
		# A little of the sunrise or the sunset gets through the snow.
		_aim.colour = Color("8290b6").lerp(Color("d1e3f3"), light).lerp(_aim.colour, 0.35 * clampf(part.y + part.z, 0.0, 1.0))
		_aim.energy = lerpf(0.21, 0.82, light)
	_clear = _env.fog_density
	_draw_air()


# The haze and the colour of the air, on their way from the last weather to this one. Without a change on its
# way the fog waits for set_hour() or _process(): the classic film borrows it and puts it back (morning.gd).
func _draw_air(fog := true) -> void:
	_aim.density = _haze(_weather.gust, _fall.drops.global_position) if _wet else _clear
	var share := smoothstep(0.0, 1.0, _blend)
	for key: String in _aim:
		_shown[key] = lerp(_from[key], _aim[key], share) if _blend < 1.0 else _aim[key]
	_sky.set_shader_parameter("snow_air", _shown.snow_air)
	_sky.set_shader_parameter("closed", _shown.closed)
	if fog:
		_env.fog_light_color = _shown.colour
		_env.fog_light_energy = _shown.energy
		_env.fog_density = _shown.density


var _clear := 0.0012    # the haze of a dry day at this hour

func _haze(gust: float, eye: Vector3) -> float:
	return lerpf(_clear, _density(gust) * _exposure(eye), _thick)


func _density(gust: float) -> float:
	match _mode:
		"blizzard": return 0.012 + 0.014 * gust
		"snowed_in": return 0.010 + 0.006 * gust
		"snow": return 0.005 + 0.002 * gust
		"flurries": return 0.0025
		"hurricane": return 0.002 + 0.010 * gust
		"storm": return 0.004 + 0.004 * gust
		_: return 0.0036


# Fade from a clear room to the mist outside over about two metres.
# Interpolating the four corners keeps a doorway smooth on a seek as
# well as on foot. These are lookups in the existing roof map.
func _exposure(eye: Vector3) -> float:
	var x := floorf(eye.x * 0.5) * 2.0
	var z := floorf(eye.z * 0.5) * 2.0
	var step_x := smoothstep(x, x + 2.0, eye.x)
	var step_z := smoothstep(z, z + 2.0, eye.z)
	var cover := _weather.cover
	var nw := float(cover.under_roof(Vector3(x, eye.y, z)))
	var ne := float(cover.under_roof(Vector3(x + 2.0, eye.y, z)))
	var sw := float(cover.under_roof(Vector3(x, eye.y, z + 2.0)))
	var se := float(cover.under_roof(Vector3(x + 2.0, eye.y, z + 2.0)))
	var inside := lerpf(lerpf(nw, ne, step_x), lerpf(sw, se, step_x), step_z)
	return 1.0 - 0.78 * inside


# What stands over the listener, a few times a second while something falls.
func _surroundings(eye: Vector3) -> void:
	var mix: Node = _weather.sound
	var under := _weather.cover.under_roof(eye) and _weather.sound._walls.outside()
	var shop := under and str(_town.lots[_town.nearest_site(eye)].kind) in ["shop", "moes", "kwik"]
	mix.awning = 1.0 if shop else 0.0
	mix.porch = 1.0 if under and not shop else 0.0
	mix.exposure = clampf(1.0 + 0.14 * _town.terrain.height(eye.x, eye.z), 0.8, 1.9)
	# Only the trees in this 64 m cell. One just over its edge is not heard until you cross it.
	var near := INF
	for tree: Vector4 in _town.landscape.trees.get(Vector2i((Vector2(eye.x, eye.z) / 64.0).floor()), PackedVector4Array()):
		near = minf(near, Vector2(tree.x - eye.x, tree.z - eye.z).length())
	mix.branches = 0.0 if under else 1.0 - smoothstep(1.4, 3.6, near)


var _look := 0.0

func _process(dt: float) -> void:
	if _blend < 1.0:
		_blend = minf(1.0, _blend + dt / CHANGE)
		_draw_air()
		if _leaving > 0:
			_fall.drops.multimesh.visible_instance_count = roundi(_leaving * (1.0 - _blend))
			_fall.advance(get_viewport().get_camera_3d().global_position, _weather.wind, dt)
		if _blend == 1.0:
			arrive()
	if not _wet:
		return
	_look -= dt
	if _look <= 0.0:
		_look = 0.25
		_surroundings(_fall.drops.global_position)
	_blow(_weather.wind, _fall._travel)
	var eye := _fall.drops.global_position
	_cars(eye, _driver.dry_sedan(eye), _driver.wagon.prop)
	var density: float = _shown.density if _blend < 1.0 else _haze(_weather.gust, eye)
	if absf(density - _env.fog_density) > 0.00005:
		_env.fog_density = density
		_shown.density = density


func _blow(wind: Vector2, travel := Vector3.ZERO) -> void:
	if _wind == wind:
		return
	_wind = wind
	_steam.set_shader_parameter("wind", wind)
	_town.landscape.set_wind(wind, Vector2(travel.x, travel.z))


# The rain batch extends 15 m either side of the camera. Only upload
# cabin transforms when the cars are in reach and have actually moved.
func _cars(eye: Vector3, sedan: Node3D, wagon: Node3D) -> void:
	var mask := 0
	if sedan and sedan.visible and sedan.global_position.distance_squared_to(eye) < 18.0 * 18.0:
		mask |= 1
		if (_cabins & 1) == 0 or _sedan_pose != sedan.global_transform:
			_sedan_pose = sedan.global_transform
			_fall.air.set_shader_parameter("to_sedan", _sedan_pose.affine_inverse())
	if wagon and wagon.visible and wagon.global_position.distance_squared_to(eye) < 18.0 * 18.0:
		mask |= 2
		if (_cabins & 2) == 0 or _wagon_pose != wagon.global_transform:
			_wagon_pose = wagon.global_transform
			_fall.air.set_shader_parameter("to_wagon", _wagon_pose.affine_inverse())
	if mask != _cabins:
		_cabins = mask
		_fall.air.set_shader_parameter("cabins", mask)


func _keep(paint: ShaderMaterial, names: Array) -> void:
	var values := {}
	for key: String in names:
		values[key] = paint.get_shader_parameter(key)
	_paints[paint] = values


func _exit_tree() -> void:
	if _camera:
		RenderingServer.global_shader_parameter_set(&"town_film_time", -1.0)


func begin_film(camera: Camera3D) -> void:
	if _camera:
		return
	_camera = camera
	RenderingServer.global_shader_parameter_set(&"town_film_time", 0.0)
	if not _wet:
		return
	_phase = _weather.hurricane.time if _mode == "hurricane" else 0.0
	_last_eye = Vector3.INF
	_last_flash = -1.0
	_saved = {"position": _fall.drops.global_position, "count": _fall.drops.multimesh.visible_instance_count,
			"visible": _fall.drops.visible, "fog": _env.fog_density, "light": _env.ambient_light_energy,
			"wind": _wind, "cabins": _cabins, "sedan": _sedan_pose, "wagon": _wagon_pose}
	_keep(_fall.air, ["gust", "upstream", "travel", "cabins", "to_sedan", "to_wagon"])
	_keep(_fall.glass, ["wind", "gust"])
	_keep(_fall.paving, ["upstream", "gust"])
	_keep(_sky, ["sky_flash", "strike_dir", "overcast", "cyclone"])
	for crown: ShaderMaterial in _town.house.crown_materials:
		_keep(crown, ["wind"])
	for pane in _fall.panes:
		_panes.append(int(pane.visible))
	if _weather._flash > 0.0:
		_weather.lightning_changed.emit(0.0, _weather._bearing)


func film_frame(seconds: float) -> void:
	if not _camera:
		return
	RenderingServer.global_shader_parameter_set(&"town_film_time", seconds)
	_town.landscape.lamps_near(_camera.global_position)
	if not _wet:
		return
	var eye := _camera.global_position
	# The flat titles and end card are on a separate stage above the sky.
	var stage := eye.y > 200.0
	_fall.drops.visible = not stage
	if stage:
		_env.fog_density = 0.0
		return
	_path.sample(_mode, _phase + seconds, _fall.wind_scale)
	var wind := _path.wind
	var gust := _path.gust
	_blow(wind, Vector3(_path.distance.x, 0, _path.distance.y))
	var drive: Node3D = _town.opening._drive
	_cars(eye, drive._saloon.body if drive.visible else null, drive._wagon.body if drive.visible else null)
	# Drop positions wrap in world space, even on a cut across town.
	_fall.drops.global_position = eye
	var upstream := Vector3(-wind.x / _fall.speed, 1.0, -wind.y / _fall.speed)
	var travel := Vector3(_path.distance.x, -seconds * _fall.speed, _path.distance.y)
	_fall.air.set_shader_parameter("travel", travel)
	_fall.air.set_shader_parameter("upstream", upstream)
	_fall.air.set_shader_parameter("gust", gust)
	if _last_eye.distance_squared_to(eye) > 1.5 * 1.5:
		_fall.show_panes(eye)
		_last_eye = eye
	if _fall.level == 0:
		_fall.glass.set_shader_parameter("wind", wind)
		_fall.glass.set_shader_parameter("gust", gust)
		_fall.paving.set_shader_parameter("gust", gust)
		_fall.paving.set_shader_parameter("upstream", upstream)
	# The densest blown snow and spray hug the street below the rooftops.
	_env.fog_density = _density(gust) * _exposure(eye) * (1.0 - 0.59 * smoothstep(7.0, 38.0, eye.y))
	if _mode == "hurricane":
		_fall.drops.multimesh.visible_instance_count = Fall.band_count(gust)
		var clouds := _path.distance * 0.009
		_sky.set_shader_parameter("cyclone", Vector3(clouds.x, clouds.y, _path.front.strength))
		_sky.set_shader_parameter("overcast", _path.front.overcast)
		for crown: ShaderMaterial in _town.house.crown_materials:
			crown.set_shader_parameter("wind", wind)
	if _mode == "hurricane" or _mode == "storm":
		_lightning(seconds, eye)


func _lightning(seconds: float, eye: Vector3) -> void:
	# A distant fork and one short blue pulse. Never call strike() here:
	# that would trip the player's mains and start a real thunder timer.
	var interval := 13.65
	var age := fposmod(seconds - 8.2, interval)
	var flash := 0.0
	if age < 0.75 and (_mode == "storm" or _path.front.overcast > 0.99):
		var turn := floorf((seconds - 8.2) / interval)
		_sky.set_shader_parameter("strike_dir", Vector2.from_angle(-1.42 + 2.6 * turn))
		flash = 0.68 * smoothstep(0.0, 0.055, age) * exp(-7.5 * age)
	if flash == 0.0 and _last_flash == 0.0:
		return
	_last_flash = flash
	_sky.set_shader_parameter("sky_flash", Vector3(0.56, 0.65, 0.86) * flash)
	# A live strike can still be lighting the room as playback begins.
	var lift := maxf(0.0, _weather._lift + 0.12 * _town.house.overcast) if _weather._flash > 0.0 else 0.0
	_env.ambient_light_energy = _saved.light - lift + (0.39 * flash if flash > 0.0 and not _weather.cover.under_roof(eye) else 0.0)


func end_film() -> void:
	if not _camera:
		return
	_camera = null
	RenderingServer.global_shader_parameter_set(&"town_film_time", -1.0)
	if _saved.is_empty():
		return
	_env.fog_density = _saved.fog
	_env.ambient_light_energy = _saved.light
	if _weather._flash > 0.0:
		_weather.lightning_changed.emit(_weather._flash * _weather._flash_gain, _weather._bearing)
	_fall.drops.global_position = _saved.position
	_fall.drops.multimesh.visible_instance_count = _saved.count
	_fall.drops.visible = _saved.visible
	_cabins = _saved.cabins
	_sedan_pose = _saved.sedan
	_wagon_pose = _saved.wagon
	_blow(_saved.wind)
	for paint: ShaderMaterial in _paints:
		for key: String in _paints[paint]:
			paint.set_shader_parameter(key, _paints[paint][key])
	for i in _panes.size():
		_fall.panes[i].visible = bool(_panes[i])
	_saved.clear()
	_paints.clear()
	_panes.clear()
