extends RefCounted
## A body of air that is the same all through: a room, a car's cabin, the inside of a shop.
##
## Each step, whatever touches it says so (`link`, `flow`, `heat`, `vapour`). `finish` then finds the
## temperature and the dampness at the end of the step. Solving for the end keeps it steady however long
## the step is, so a test can jump a minute ahead and a far building can be visited seldom.

const MoistAir := preload("res://lib/climate/moist_air.gd")
const FULL_AT_20 := 0.0147   # kg of vapour that a kg of air at 20 degrees holds when full

var volume := 1.0          # m3
var temp := 20.0           # degrees C
var ratio := 0.0           # kg of vapour in a kg of dry air
## J/K beyond the air's own: the furniture, the plaster, the seats. They warm and cool with the air.
var fabric := 0.0
## Cloth, wood and paper take up vapour and give it back. The air's own store counts this many times,
## for air at 20 degrees.
var buffer := 1.0
## Seconds that store takes to follow the air. 0 is at once, as the seats of a car nearly do. The
## plaster and furniture of a room take about an hour, so a hot tap steams the air long before the walls
## have had their share.
var soak := 0.0
## How damp the slow store is, as the relative humidity it is level with. Wood holds water by how near
## the air is to full, not by how much vapour is in it. So a room that cools keeps damp walls.
var held := 0.0
## Degrees C of that store, where it is not at the air's own temperature: the floor and the stock of an
## unheated shed, which stay mild long after a gale has changed its air.
var store_at := NAN
var _pull := 0.0           # W/K of everything that draws its temperature towards something
var _aim := 0.0            # W: each of those times where it draws to, and the heat put straight in
var _air := 0.0            # kg/s of air coming in (the same leaves)
var _damp := 0.0           # kg/s of vapour coming in with it, and put straight in


func _init(cubic_metres: float, at: float, damp_ratio: float) -> void:
	volume = cubic_metres
	temp = at
	ratio = damp_ratio
	held = relative()


func begin() -> void:
	_pull = 0.0
	_aim = 0.0
	_air = 0.0
	_damp = 0.0


## A wall, a window or a warm seat: W for each degree between the air and it.
func link(watts_per_degree: float, to: float) -> void:
	_pull += watts_per_degree
	_aim += watts_per_degree * to


## Air that comes in from elsewhere and pushes as much out: kg a second, with its warmth and its damp.
func flow(kg_a_second: float, from: float, from_ratio: float) -> void:
	_pull += kg_a_second * MoistAir.HEAT_AIR
	_aim += kg_a_second * MoistAir.HEAT_AIR * from
	_air += kg_a_second
	_damp += kg_a_second * from_ratio


func heat(watts: float) -> void:
	_aim += watts


## A heater on a thermostat: as many watts as the air is under its mark (gain, W for each degree), up to
## what the heater has. Solved for the end of the step with all that has been said so far, so a long step
## cannot overshoot. Say it last before `finish`. Returns the watts it gives.
func thermostat(dt: float, mark: float, gain: float, most: float) -> float:
	if most <= 0.0:
		return 0.0
	var hold := (air() * MoistAir.HEAT_AIR + fabric) / dt
	if (hold * temp + _aim) / (hold + _pull) >= mark:
		return 0.0
	var at := (hold * temp + _aim + gain * mark) / (hold + _pull + gain)
	if gain * (mark - at) > most:
		_aim += most
		return most
	_pull += gain
	_aim += gain * mark
	return gain * (mark - at)


func vapour(kg_a_second: float) -> void:
	_damp += kg_a_second


## kg of dry air in it now.
func air() -> float:
	return MoistAir.density(temp) * volume


func finish(dt: float) -> void:
	var mass := air()
	var hold := (mass * MoistAir.HEAT_AIR + fabric) / dt
	temp = (hold * temp + _aim) / (hold + _pull)
	var store := mass / dt
	if soak <= 0.0 or buffer <= 1.0:
		ratio = maxf(0.0, (store * buffer * ratio + _damp) / (store * buffer + _air))
	else:
		# The air and the slow store, both solved for the end of the step. The store is the same
		# weight of wood at any temperature, so it counts for more beside cold air, which holds less.
		# But vapour crosses the still air on its surface no faster for that.
		var full := MoistAir.saturation(temp if is_nan(store_at) else store_at)
		var slow := mass * (buffer - 1.0) * FULL_AT_20 / full / dt
		var pace := mass * (buffer - 1.0) / soak
		var through := pace * slow / (pace + slow)
		var level := held * full
		ratio = maxf(0.0, (store * ratio + _damp + through * level) / (store + _air + through))
		held = (slow * level + pace * ratio) / ((slow + pace) * full)
	# Air cannot hold more than this. What is over turns to mist in the air and settles on everything.
	ratio = minf(ratio, MoistAir.ratio_at(MoistAir.saturation_pressure(temp)))


func relative() -> float:
	return MoistAir.relative(temp, ratio)


func dew_point() -> float:
	return MoistAir.dew_point(ratio)
