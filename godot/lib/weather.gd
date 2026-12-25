# One wind drives the slant of the drops, shelter and the taps on
# windward windows. All effects are made before the house warms its shaders.
extends Node3D

signal cloud_cover_changed
signal climate_changed
signal lightning_changed(strength: float, bearing: Vector2)
signal supply_changed(on: bool)     # a strike cuts the power, for everybody

const Cover := preload("res://lib/rain_cover.gd")
const Fall := preload("res://lib/precipitation.gd")
const Ambience := preload("res://lib/weather_sounds.gd")
const Climate := preload("res://lib/climate/climate.gd")
const HouseAir := preload("res://lib/climate/house_air.gd")
const GroundCover := preload("res://lib/climate/ground_cover.gd")
const OVERCAST := {"clear": 0.0, "cloudy": 0.53, "rain": 0.78, "storm": 1.0, "hurricane": 1.0,
		"flurries": 0.40, "snow": 0.72, "blizzard": 0.96, "snowed_in": 0.91}
const CLOSE_STRIKE := 560.0   # metres
const POWER_RETRY := 0.38     # seconds after the strike
const POWER_TRIP := 1.05
const POWER_RESTORED := 10.0
var mode := ""
var season := "summer"
var cover := Cover.new()
var fall := Fall.new()
# What the weather means in degrees and damp, for the rooms, the cars and all glass (lib/climate/).
var climate := Climate.new()
# The snow, the water and the ice that it leaves on the ground (lib/climate/ground_cover.gd).
var ground := GroundCover.new()
var snow_play := preload("res://lib/snow_play.gd").new()
var loose_ice: Node
var sound := Ambience.new()
var runoff := preload("res://lib/rain_runoff.gd").new()
var leaves := preload("res://lib/autumn_leaves.gd").new()
var wind := Vector2.ZERO
var gust := 0.0
var hurricane: RefCounted
var yard_gusts: Node
var _house: House
var _env: Environment
var _elapsed := 0.0
var _refresh := 0.0
var _next_flash := 0.0
var _flash := 0.0
var _bearing := Vector2.ZERO
var _flash_gain := 0.0
var _thunder_in := -1.0
var _distance := 0.0
var _approach := 0
var _outage_age := -1.0
var supplied := true
var melt := 0.0        # mm an hour of melting snow: the town's gutters run with it (landscape.gd)
var _dry := PackedVector3Array()
var _sky_rooms := {}            # room name -> true for the yards and every room with a window: where a flash is seen
var _lift := 0.0                # what the weather adds to the ambient light's energy now: cloud a little less, a flash more...
var _cast := Color(0, 0, 0, 0)  # ...and to its colour: cooler under cloud
var _in_town := false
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
	_in_town = _house.layout.has("town_rooms")
	cover.bake(_house)
	add_child(fall)
	fall.setup(_house, cover)
	add_child(climate)
	climate.setup(_house, self)
	HouseAir.new().setup(_house, climate, fall)
	ground.fit(climate)
	fall.drive.weathered = true
	ground.deepened.connect(fall.drive.fall)
	# The flakes in the air are the kind that this air makes: fine powder in hard frost, big wet ones near zero.
	ground.changed.connect(func() -> void: fall.set_kind(ground.kind))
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
	if Settings.pc_detail:
		hurricane = preload("res://lib/storm_front.gd").new()
		for item in get_tree().get_nodes_in_group(Holdable.GROUP):
			if item is Cloth and not item.rag:
				item.find_window(_house, self)
		yard_gusts = preload("res://lib/yard_gusts.gd").new()
		add_child(yard_gusts)
		yard_gusts.setup(app, self)
		_house.tidying.connect(_reset_storm)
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
	if not OVERCAST.has(weather) or (weather == "hurricane" and not hurricane) \
			or (weather in Settings.SNOW_LEVELS and chosen_season != "winter"):
		weather = "clear"
	var changing := mode != weather
	if not changing and season == chosen_season:
		return
	mode = weather
	season = chosen_season
	leaves.change(season == "autumn", mode == "rain" or stormy())
	sound.change(mode, season, _house.solar_hour)
	_refresh = 0.0
	if not changing:
		climate_changed.emit()   # a new season can keep the same sky
		return
	var severe := mode == "hurricane"
	if severe:
		hurricane.reset()
	if yard_gusts:
		yard_gusts.change(severe)
		for canopy in _house.crown_materials:
			canopy.set_shader_parameter("wind", hurricane.wind if severe else Vector2.ZERO)
	_reset_storm()
	cover.driving = severe
	var overcast: float = OVERCAST[mode]
	_house.overcast = overcast
	cloud_cover_changed.emit()
	for sky in _house.sky_materials:
		sky.set_shader_parameter("overcast", overcast)
		if hurricane:
			sky.set_shader_parameter("cyclone", Vector3.ZERO)
	_set_light(0.0)
	fall.change(mode)
	if hurricane:
		# Do not leave a hurricane's last gust in the next shower,
		# or keep deflecting the drops under a now-closed umbrella.
		wind = Vector2.ZERO
		gust = 0.0
		if fall.visible:
			breeze(0.0)
			wind *= fall.wind_scale
		cover.follow(wind, fall.speed)
	snow_play.change()
	runoff.set_rain(_rate())
	set_process(fall.visible)
	climate_changed.emit()


func stormy() -> bool:
	return mode == "storm" or mode == "hurricane"


# What there is to run off, in mm an hour.
func _rate() -> float:
	return rainfall() if mode == "rain" or stormy() else melt


# What falls from the sky, for the gauges.
func rainfall() -> float:
	if mode == "hurricane":
		return hurricane.rain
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


# The town has set the ambient light afresh, cloud and all, and any flash with it. Lay the flash again
# from here, or its end would take away light that is no longer there.
func relit() -> void:
	_lift = -0.12 * _house.overcast


func exposed(p: Vector3) -> bool:
	return not cover.in_rain_shadow(p) and cover.shelter(p) == 0.0


# A dry autumn day samples the same wind at a slower pace.
func breeze(dt: float) -> void:
	if mode == "hurricane":
		hurricane.advance(dt)
		wind = hurricane.wind
		gust = hurricane.gust
		return
	_elapsed += dt
	var sample := breeze_at(_elapsed, mode == "storm")
	wind = Vector2(sample.x, sample.y)
	gust = sample.z


# A film can sample the same wind at any frame without advancing the
# weather, touching the shelter map or pouring water into a gutter.
static func breeze_at(seconds: float, storm: bool) -> Vector3:
	# The wind veers slowly, with shorter squalls that make the glass sing.
	var wave := sin(0.34 * seconds) * 0.30 + sin(0.89 * seconds + 0.5) * 0.15 + sin(0.126 * seconds) * 0.12
	var strength := clampf(0.48 + wave + (0.24 if storm else 0.0), 0.0, 1.0)
	var bearing := seconds * 0.072 + 0.69 * sin(seconds * 0.18) + 1.1
	var flow := Vector2.from_angle(bearing) * (0.24 + strength * (4.1 if storm else 2.35))
	return Vector3(flow.x, flow.y, strength)


func _process(dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	var storm := stormy()
	breeze(dt)
	var snow := mode in Settings.SNOW_LEVELS
	if snow:
		wind *= fall.wind_scale
	if mode == "hurricane":
		var moved: Vector2 = hurricane.travel * .009
		var clouds := Vector3(moved.x, moved.y, hurricane.strength)
		for sky in _house.sky_materials:
			sky.set_shader_parameter("cyclone", clouds)
		for canopy in _house.crown_materials:
			canopy.set_shader_parameter("wind", wind)
	cover.follow(wind, fall.speed)
	_refresh -= dt
	if _refresh <= 0.0:
		_refresh = 0.2
		if mode == "hurricane":
			_bands()
		fall.nearby(eye, wind, gust)
		if not snow:
			runoff.set_rain(_rate())
			sound.nearby(eye, wind, gust, runoff.outlets if runoff.flow_lps > 0.0 else _dry)
	fall.advance(eye, wind, dt)
	if not snow:
		sound.listen(eye, camera.global_basis.x, storm, gust, dt)
	if storm:
		_storm(dt)


func _bands() -> void:
	if is_equal_approx(_house.overcast, hurricane.overcast):
		return
	for sky in _house.sky_materials:
		sky.set_shader_parameter("overcast", hurricane.overcast)
	_house.overcast = hurricane.overcast
	_set_light(0.0)
	cloud_cover_changed.emit()


func _reset_storm() -> void:
	if _flash > 0.0:
		_set_light(0.0)
		if Settings.pc_detail:
			lightning_changed.emit(0.0, _bearing)
	_flash = 0.0
	_thunder_in = -1.0
	_next_flash = randf_range(4.0, 9.0)
	_approach = 0
	if _outage_age >= 0.0:
		_outage_age = -1.0
		_supply(true)


func strike(metres: float) -> void:
	if not stormy():
		return
	_distance = metres
	_thunder_in = metres / 343.0
	_next_flash = randf_range(14.0, 39.0)
	_flash = 1.0
	_bearing = Vector2.from_angle(randf() * TAU)
	for sky in _house.sky_materials:
		sky.set_shader_parameter("strike_dir", _bearing)
	_house.flash_sky(Color(0.56, 0.65, 0.86), 7.5)
	if Settings.pc_detail:
		_flash_gain = clampf(CLOSE_STRIKE / maxf(metres, 1.0), 0.2, 1.0)
		lightning_changed.emit(_flash_gain, _bearing)
	if Settings.pc_detail and metres <= CLOSE_STRIKE and _outage_age < 0.0:
		_outage_age = 0.0
		_supply(false)


func _supply(on: bool, retry := false) -> void:
	_house.set_mains(on, retry)
	if on != supplied:
		supplied = on
		supply_changed.emit(on)


func _storm(dt: float) -> void:
	# One attempt to restore the line, then a longer outage. No delayed
	# callbacks can switch the lights again after a weather change or Tidy.
	if _outage_age >= 0.0:
		_outage_age += dt
		if _outage_age >= POWER_RESTORED:
			_outage_age = -1.0
			_supply(true)
		else:
			_supply(_outage_age >= POWER_RETRY and _outage_age < POWER_TRIP, true)
	if mode != "hurricane" or hurricane.overcast > .99:
		_next_flash -= dt
	if _next_flash <= 0.0:
		# On PC, hear the storm approach before the first nearby strike.
		# Once overhead, distance alone decides which flashes cut the power.
		if Settings.pc_detail and _approach == 0:
			strike(randf_range(1200.0, 1850.0))
			_next_flash = randf_range(7.0, 11.0)
			_approach = 1
		elif Settings.pc_detail and _approach == 1:
			strike(randf_range(260.0, CLOSE_STRIKE))
			_approach = 2
		else:
			strike(randf_range(260.0, 1850.0))
	if _flash > 0.0:
		_flash *= exp(-dt * 7.5)
		if _flash < 0.006:
			_flash = 0.0
		if Settings.pc_detail:
			lightning_changed.emit(_flash * _flash_gain, _bearing)
		# Lift the light only where the eye can see the sky: in a yard or a room with a window. The ambient
		# light is the whole house's, so a flash seen from a windowless basement, or from the kitchen hallway
		# looking into a windowed room, would light it too. PC window lights work independently of this lift.
		# Out in the town every place with open sky over it is outdoors, not only 742's own yards.
		var sees_sky: bool = _in_town and not cover.under_roof(get_viewport().get_camera_3d().global_position)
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
