# One wind drives the slant of the drops, shelter and the taps on
# windward windows. All effects are made before the house warms its shaders.
extends Node3D

const Cover := preload("res://lib/rain_cover.gd")
const Fall := preload("res://lib/precipitation.gd")
const Ambience := preload("res://lib/weather_sounds.gd")
const OVERCAST := {"clear": 0.0, "cloudy": 0.53, "rain": 0.78, "storm": 1.0, "snow": 0.72}
var mode := ""
var season := "summer"
var cover := Cover.new()
var fall := Fall.new()
var sound := Ambience.new()
var runoff := preload("res://lib/rain_runoff.gd").new()
var wind := Vector2.ZERO
var gust := 0.0
var _house: House
var _env: Environment
var _elapsed := 0.0
var _refresh := 0.0
var _next_flash := 0.0
var _flash := 0.0
var _thunder_in := -1.0
var _distance := 0.0
var _dry := PackedVector3Array()
var _set_up := false   # stays false in the gym (setup)


func setup(app: Node) -> void:
	_house = app.house
	_env = app._env
	# The gym (house.gd) loads one test room with no layout: no yards or roofs to bake shelter from, so
	# rain would fall through its ceiling and put out every flame. It stays clear, with nothing set up.
	if _house.layout.is_empty():
		set_process(false)
		return
	_set_up = true
	cover.bake(_house)
	add_child(fall)
	fall.setup(_house, cover)
	add_child(sound)
	sound.setup(_house, cover)
	add_child(runoff)
	runoff.setup(app, self)
	_house.daylight_changed.connect(fall.sunlight)
	_house.daylight_changed.connect(sound.sunlight)
	set_process(false)


func configure(weather: String, chosen_season: String) -> void:
	if not _set_up:   # the gym: always clear, with nothing to change
		mode = "clear"
		season = chosen_season
		return
	if not OVERCAST.has(weather) or (weather == "snow" and chosen_season != "winter"):
		weather = "clear"
	if season != chosen_season or mode != weather:
		season = chosen_season
		sound.change(weather, season, _house.solar_hour)
		_refresh = 0.0
	if mode == weather:
		return
	mode = weather
	_flash = 0.0
	_thunder_in = -1.0
	_next_flash = randf_range(4.0, 9.0)
	_refresh = 0.0
	var overcast: float = OVERCAST[mode]
	_house.overcast = overcast
	for sky in _house.sky_materials:
		sky.set_shader_parameter("overcast", overcast)
	_set_light(0.0)
	fall.change(mode)
	runoff.set_rain(_rate())
	set_process(fall.visible)


func _rate() -> float:
	if mode != "rain" and mode != "storm":
		return 0.0
	return (30.0 if mode == "storm" else 8.0) * (0.70 + 0.60 * gust)


func _set_light(flash: float) -> void:
	var grey := _house.overcast
	_env.ambient_light_color = Color.WHITE.lerp(Color(0.83, 0.91, 1.0), grey)
	_env.ambient_light_energy = 0.8 - 0.12 * grey + 0.6 * flash


func exposed(p: Vector3) -> bool:
	return not cover.under_roof(p) and cover.shelter(p) == 0.0


func _process(dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	_elapsed += dt
	# The wind veers slowly, with shorter squalls that make the glass sing.
	var storm := mode == "storm"
	var wave := sin(0.34 * _elapsed) * 0.30 + sin(0.89 * _elapsed + 0.5) * 0.15 + sin(0.126 * _elapsed) * 0.12
	gust = clampf(0.48 + wave + (0.24 if storm else 0.0), 0.0, 1.0)
	var bearing := _elapsed * 0.072 + 0.69 * sin(_elapsed * 0.18) + 1.1
	wind = Vector2.from_angle(bearing) * (0.24 + gust * (4.1 if storm else 2.35))
	var snow := mode == "snow"
	if snow:
		wind *= 0.18
	cover.follow(wind, Fall.SNOW_SPEED if snow else Fall.RAIN_SPEED)
	_refresh -= dt
	if _refresh <= 0.0:
		_refresh = 0.2
		fall.nearby(eye, wind, gust)
		if not snow:
			runoff.set_rain(_rate())
			sound.nearby(eye, wind, gust, runoff.outlets if runoff.flow_lps > 0.0 else _dry)
	fall.advance(eye, wind, dt)
	if not snow:
		sound.listen(eye, camera.global_basis.x, storm, gust, dt)
	if storm:
		_storm(dt)


func strike(metres: float) -> void:
	if mode != "storm":
		return
	_distance = metres
	_thunder_in = metres / 343.0
	_next_flash = randf_range(14.0, 39.0)
	_flash = 1.0
	var bearing := Vector2.from_angle(randf() * TAU)
	for sky in _house.sky_materials:
		sky.set_shader_parameter("strike_dir", bearing)
	_house.flash_sky(Color(0.56, 0.65, 0.86), 7.5)


func _storm(dt: float) -> void:
	_next_flash -= dt
	if _next_flash <= 0.0:
		strike(randf_range(260.0, 1850.0))
	if _flash > 0.0:
		_flash *= exp(-dt * 7.5)
		if _flash < 0.006:
			_flash = 0.0
		# Lift the light where the sky can be seen. A windowless
		# basement stays dark. No extra lights or shadow passes.
		var outside := false
		for yard: String in _house._yards:
			if _house.view.drawn.has("room " + yard):
				outside = true
				break
		if not outside:
			for w: Dictionary in _house.view.windows:
				if _house.view.drawn.has("room " + w.room):
					outside = true
					break
		_set_light(_flash if outside else 0.0)
	if _thunder_in >= 0.0:
		_thunder_in -= dt
		if _thunder_in <= 0.0:
			_thunder_in = -1.0
			sound.roll(_distance)
