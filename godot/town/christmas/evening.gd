extends RefCounted
## The last three visits take Santa through sunset and into the night.
## The clock follows completed deliveries so nobody has to hurry.
const HOURS := [15.4, 16.28, 16.99, 18.82, 20.42, 21.12, 21.5]
# Leave time for the sun to clear the rooftops as the car turns west.
const SECONDS := [1., 78., 84., 205., 85., 60., 45.]

# The forecast is issued on departure. Reading it is always optional.
const NOTICE := 6.2
var _warning_elapsed := -1.
var hour := 0.
var _town: Node
var _last := 0
var _stops := 0
var _minute := -1
var _active := false
var _forecast := "snow"
var _squall := false
var _on_road := 0.
var _stop_at := Vector3.ZERO


func begin(town: Node, delivered: int) -> void:
	_town = town
	_stops = delivered
	_last = Engine.get_physics_frames()
	_minute = -1
	hour = HOURS[_stops]
	_active = true
	_squall = false
	_warning_elapsed = -1.
	_on_road = 0.
	_stop_at = town.head.global_position
	_forecast = town.weather.mode
	_weather()
	town.house.set_time_of_day(str(hour))
	_clocks()


func _weather() -> void:
	# A break in the snowfall lets the setting sun through. Snow on
	# the ground responds gradually. A player's own forecast wins.
	if _town.weather.mode != _forecast or _town.weather.season != "winter":
		return
	var next := "flurries" if _stops >= 2 and _stops < 5 else "snow"
	if _stops == 4 and _squall:
		next = "blizzard"
	if next != _forecast:
		_forecast = next
		_town.seasons.forecast("winter", _forecast)
		_town.house.set_time_of_day(str(hour))


func step(delivered: int, paused: bool, rolling := false) -> void:
	if not _active:
		return
	var house: House = _town.house
	var frame := Engine.get_physics_frames()
	var elapsed := float(frame - _last) / Engine.physics_ticks_per_second
	if paused:
		_last = frame
		return
	if house.time_of_day != "custom" or not is_equal_approx(hour, house.solar_hour):
		_active = false
		return
	if delivered != _stops:
		_stops = delivered
		_warning_elapsed = -1.
		_squall = false
		_stop_at = _town.head.global_position
		_on_road = 0.
		_weather()
		_last = frame
		return
	if elapsed < .2 or _stops < 1:
		return
	_last = frame
	# A long chat or game of pool must not use up the forecast while
	# the car is parked. Walking to the next address works too. Check
	# departure even after the clock has reached this stop's limit.
	if _stops == 4 and not _squall and _town.weather.mode == _forecast and _town.weather.season == "winter":
		if _warning_elapsed >= 0.:
			_warning_elapsed += elapsed
			if _warning_elapsed >= NOTICE:
				_squall = true
				_weather()
		else:
			if rolling:
				_on_road += elapsed
			if _on_road >= .65 or _town.head.global_position.distance_squared_to(_stop_at) > 55. * 55.:
				_warning_elapsed = 0.
	if hour >= HOURS[_stops]:
		return
	var rate: float = (HOURS[_stops] - HOURS[_stops - 1]) / SECONDS[_stops]
	hour = minf(HOURS[_stops], hour + rate * elapsed)
	house.solar_hour = hour
	# The existing day cycle queues room relighting and updates the sky,
	# windows, street lamps and Christmas bulbs from the same hour.
	house._apply_solar_hour(false)
	_clocks()


func warning() -> bool:
	return _active and _warning_elapsed >= 0. and not _squall and _town.weather.mode == _forecast and _town.weather.season == "winter"


func _clocks() -> void:
	var minute := int(hour * 60.)
	if minute != _minute:
		_minute = minute
		_town.house.set_time(minute / 60, minute % 60)
