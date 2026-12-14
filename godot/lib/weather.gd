# One wind drives the slant of the drops, shelter and the taps on
# windward windows. All effects are made before the house warms its shaders.
extends Node3D

const Cover := preload("res://lib/rain_cover.gd")
const Fall := preload("res://lib/precipitation.gd")
const Ambience := preload("res://lib/weather_sounds.gd")
const OVERCAST := {"clear": 0.0, "cloudy": 0.53, "rain": 0.78, "storm": 1.0,
		"flurries": 0.40, "snow": 0.72, "blizzard": 0.96, "snowed_in": 0.91}
var mode := ""
var season := "summer"
var cover := Cover.new()
var fall := Fall.new()
var snow_play := preload("res://lib/snow_play.gd").new()
var sound := Ambience.new()
var runoff := preload("res://lib/rain_runoff.gd").new()
var leaves := preload("res://lib/autumn_leaves.gd").new()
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
var _sky_rooms := {}            # room name -> true for the yards and every room with a window: where a flash is seen
var _lift := 0.0                # what the weather adds to the ambient light's energy now: cloud a little less, a flash more...
var _cast := Color(0, 0, 0, 0)  # ...and to its colour: cooler under cloud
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
	add_child(snow_play)
	snow_play.setup(app)
	add_child(sound)
	sound.setup(_house, cover)
	add_child(leaves)
	leaves.setup(app, self, cover)
	# Register the leaf fire before rain records its list of things to douse.
	add_child(runoff)
	runoff.setup(app, self)
	leaves.fires.sources = runoff._sources
	_house.daylight_changed.connect(fall.sunlight)
	_house.daylight_changed.connect(sound.sunlight)
	# Listed once here, so a flash's frames look up names that exist rather than build "room ..." strings.
	for yard: String in _house.layout.get("yards", {}):
		_sky_rooms[yard] = true
	for w: Dictionary in _house.view.windows:
		_sky_rooms[w.room] = true
	set_process(false)


func configure(weather: String, chosen_season: String) -> void:
	if not _set_up:   # the gym: always clear, with nothing to change
		mode = "clear"
		season = chosen_season
		return
	if not OVERCAST.has(weather) or (weather in Settings.SNOW_LEVELS and chosen_season != "winter"):
		weather = "clear"
	if season != chosen_season or mode != weather:
		season = chosen_season
		leaves.change(season == "autumn", weather in ["rain", "storm"])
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
	snow_play.change()
	runoff.set_rain(_rate())
	set_process(fall.visible)


func _rate() -> float:
	if mode != "rain" and mode != "storm":
		return 0.0
	return (30.0 if mode == "storm" else 8.0) * (0.70 + 0.60 * gust)


# The weather's share of the ambient light, laid on whatever the rest of the app has set as an offset: the
# change from the share it last laid is added, never a value written over the top, so anything else that
# shifts the ambient light keeps its own share through clouds and flashes. Written only when it changes.
func _set_light(flash: float) -> void:
	var grey := _house.overcast
	var lift := 0.6 * flash - 0.12 * grey
	if lift != _lift:
		_env.ambient_light_energy += lift - _lift
		_lift = lift
	var cast := (Color(0.83, 0.91, 1.0, 1.0) - Color.WHITE) * grey   # alpha 0: the colour's own alpha is left alone
	if cast != _cast:
		_env.ambient_light_color += cast - _cast
		_cast = cast


func exposed(p: Vector3) -> bool:
	return not cover.under_roof(p) and cover.shelter(p) == 0.0


# A dry autumn day samples the same wind at a slower pace.
func breeze(dt: float) -> void:
	_elapsed += dt
	# The wind veers slowly, with shorter squalls that make the glass sing.
	var storm := mode == "storm"
	var wave := sin(0.34 * _elapsed) * 0.30 + sin(0.89 * _elapsed + 0.5) * 0.15 + sin(0.126 * _elapsed) * 0.12
	gust = clampf(0.48 + wave + (0.24 if storm else 0.0), 0.0, 1.0)
	var bearing := _elapsed * 0.072 + 0.69 * sin(_elapsed * 0.18) + 1.1
	wind = Vector2.from_angle(bearing) * (0.24 + gust * (4.1 if storm else 2.35))


func _process(dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	var storm := mode == "storm"
	breeze(dt)
	var snow := mode in Settings.SNOW_LEVELS
	if snow:
		wind *= fall.wind_scale
	cover.follow(wind, fall.speed)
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
		# Lift the light only where the eye can see the sky: in a yard or a room with a window. The ambient
		# light is the whole house's, so a flash seen from a windowless basement, or from the kitchen hallway
		# looking into a windowed room, would light it too; those stay dark. No extra lights or shadow passes.
		var sees_sky := false
		for room: String in _house.view.eye_rooms():
			if _sky_rooms.has(room):
				sees_sky = true
				break
		_set_light(_flash if sees_sky else 0.0)
	if _thunder_in >= 0.0:
		_thunder_in -= dt
		if _thunder_in <= 0.0:
			_thunder_in = -1.0
			sound.roll(_distance)
