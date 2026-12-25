extends Timer
## The clock of all the air: outdoors, in the rooms, in the cars and in the buildings of the town.
##
## Heat and damp are slow. A cold pane takes minutes to mist over and a house takes hours to cool. So
## the air runs faster than the wall clock, by one factor for everything (PACE). The equations and the
## constants are the real ones. Only the clock is quick.
##
## Nothing here runs while nothing changes. A change of weather, a door, a dial or the ignition wakes
## it. It stops again when the weather has arrived and every part says it is at rest.

const Outdoors := preload("res://lib/climate/outdoors.gd")

## Simulated seconds in each real one. A windscreen that takes three minutes to clear takes nine seconds.
const PACE := 20.0
## Real seconds between steps. Each step is four simulated seconds: short against a pane's two minutes.
const TICK := 0.2
const STEP := TICK * PACE

var sky := Outdoors.new()
## The rooms of the house, once they have air of their own (lib/climate/house_air.gd). A car in the
## garage asks it what is round it.
var rooms: RefCounted
## A change of the forecast that takes its time is being made (town/seasons/landscape.gd). If it is a
## new season, the air is that season's at once, as always. But the snow and the ice that lie on the
## ground and on the cars stay, and thaw in that air as fast as it can thaw them.
var eased := false
var _house: Node
var _weather: Node
var _parts: Array = []     # each has advance(seconds) -> bool: true while it still changes, and settle()
var _season := ""


func _init() -> void:
	name = "Climate"
	wait_time = TICK
	# The physics clock, so a film written at a fixed frame rate gets the same glass every time.
	process_callback = Timer.TIMER_PROCESS_PHYSICS
	timeout.connect(_tick)


func setup(house: Node, weather: Node) -> void:
	_house = house
	_weather = weather
	weather.climate_changed.connect(look_up)
	weather.cloud_cover_changed.connect(look_up)
	house.daylight_changed.connect(look_up.unbind(1))
	look_up()


## A part is anything with air of its own. It is stepped while the clock runs.
func enrol(part: Object) -> void:
	if not part in _parts:
		_parts.append(part)
	wake()


func leave(part: Object) -> void:
	_parts.erase(part)


func wake() -> void:
	if is_stopped() and is_inside_tree():
		start()


## The forecast or the hour changed: the air outdoors has somewhere new to go.
func look_up() -> void:
	if _weather == null:
		return
	var mode: String = _weather.mode if _weather.mode != "" else "clear"
	sky.aim(_weather.season, mode, _house.solar_hour, _house.overcast)
	# The day you arrive in has been going on for hours, and a new season is months later. Only a
	# change of weather within a season is a front that comes in.
	if _weather.mode != "" and _weather.season != _season:
		_season = _weather.season
		finish()
	wake()


## Points any outdoor air at the present forecast. A part that works out its own past uses this.
func aim(air: Outdoors) -> void:
	if _weather:
		air.aim(_weather.season, _weather.mode if _weather.mode != "" else "clear", _house.solar_hour, _house.overcast)
	else:
		air.like(sky)


## The air of a plain grey day of this season, at rest: what yesterday was like.
func mild() -> Outdoors:
	var air := Outdoors.new()
	if _weather:
		air.aim(_weather.season, "cloudy", _house.solar_hour, .5)
	else:
		air.like(sky)
	return air


## The weather has been like this for a long time: the air outdoors is there, and everything indoors
## has had its hours to follow. For the first day, and for a scene that is picked whole.
func finish() -> void:
	sky.settle()
	for part in _parts:
		part.settle()
	wake()


## Simulated seconds, in the same steps as the live clock takes. A test or a film that starts in the
## middle of an evening can run the air ahead with this.
func advance(seconds: float) -> void:
	while seconds > 0.0:
		_step(minf(seconds, STEP))
		seconds -= STEP


func _tick() -> void:
	if not _step(STEP):
		stop()


func _step(dt: float) -> bool:
	sky.advance(dt)
	var busy := not sky.settled()
	for part in _parts:
		if part.advance(dt):
			busy = true
	return busy
