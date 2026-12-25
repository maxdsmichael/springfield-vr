extends RefCounted
## The air out of doors: how cold it is, how damp, how hard it blows and how much sun gets through. And
## what comes down from it: rain, sleet or snow, and what kind of snow.
##
## The forecast (lib/weather.gd) says what kind of day it is. This says what that means in degrees. A
## change of weather is a new mass of air arriving: the thermometer follows over some minutes, it does
## not jump. Everything indoors and in the cars reads this one air.

const MoistAir := preload("res://lib/climate/moist_air.gd")

## Seconds for most of a new air mass to arrive. A sharp winter front takes about this long.
const FRONT := 420.0

# The day's middle temperature and how far the afternoon and the small hours swing from it, by season
# and sky. A town in the middle of the continent: hot summers, hard winters.
const AIR := {
	"summer": {"clear": Vector2(24, 7), "cloudy": Vector2(21, 4), "rain": Vector2(18, 2.5),
			"storm": Vector2(20, 3), "hurricane": Vector2(25, 1.5)},
	"spring": {"clear": Vector2(13, 6), "cloudy": Vector2(11, 3.5), "rain": Vector2(9, 2),
			"storm": Vector2(11, 2.5), "hurricane": Vector2(18, 1.5)},
	"autumn": {"clear": Vector2(12, 6), "cloudy": Vector2(10, 3.5), "rain": Vector2(8, 2),
			"storm": Vector2(10, 2.5), "hurricane": Vector2(17, 1.5)},
	# The blizzard is arctic air: about -16 in the afternoon and -24 before dawn, the low the radio gives.
	"winter": {"clear": Vector2(-6, 6), "cloudy": Vector2(-3, 3), "rain": Vector2(3, 1.5),
			"storm": Vector2(5, 2), "hurricane": Vector2(8, 1.5), "flurries": Vector2(-3.5, 2.5),
			"snow": Vector2(-5, 2), "blizzard": Vector2(-20, 4), "snowed_in": Vector2(-14, 3)},
}
# How near the air is to holding all the vapour it can. While snow falls it is all but full, against ice.
# On a dry day this is for the day's middle temperature. The same air is drier in the warm afternoon,
# and all but full before dawn: that is when a clear sky leaves frost on roofs and cars.
const DAMP := {"clear": .62, "cloudy": .74, "rain": .95, "storm": .95, "hurricane": .97,
		"flurries": .92, "snow": .98, "blizzard": .97, "snowed_in": .85}
# Metres a second at the height of a window. A blizzard is one by its wind (15 m/s and more), not its snow.
const WIND := {"clear": 2.0, "cloudy": 3.0, "rain": 4.0, "storm": 9.0, "hurricane": 30.0,
		"flurries": 2.5, "snow": 4.0, "blizzard": 15.0, "snowed_in": 6.0}
# Millimetres of water an hour that come down. Whether as rain or as snow is not in this table: the
# air decides that on the way down (frozen_share).
const FALL := {"rain": 2.5, "storm": 12.0, "hurricane": 40.0,
		"flurries": .3, "snow": 1.5, "blizzard": 4.0, "snowed_in": 2.5}
# Metres of snow that already lie on open ground when a scene begins in this weather. This says what
# the days before were like, as the tables above say what this day is like. From then on the snow
# builds up and melts as the weather makes it.
const LAIN := {"flurries": .024, "snow": .062, "blizzard": .115, "snowed_in": .42}
const STEFAN := 5.67e-8          # W/(m2 K4): what a black surface radiates

# What is coming down, as somebody at a window would call it.
const DRY := &""
const RAIN := &"rain"
const SLEET := &"sleet"          # rain and wet flakes together
const WET_SNOW := &"wet snow"    # big flakes that stick to everything
const SNOW := &"snow"
const POWDER := &"powder"        # small dry crystals that the wind carries off again

var temp := 20.0
var ratio := 0.008
var wind := 2.0            # m/s
var sun := 0.0             # W/m2 on level ground
var falling := 0.0         # kg of water a second on each m2, in any form
var snowfall := 0.0        # as much of that as comes down frozen,
var rainfall := 0.0        # and the rest
var fresh := 100.0         # kg/m3 of the snow as it lands: light in still cold, packed by a gale
var sticks := 0.0          # 0 to 1: how well the flakes cling. Wet snow sticks to a wall, powder slides off glass
var kind := DRY
var cloud := 0.0           # 0 to 1 of the sky that is covered
var lain := 0.0            # m of snow that this weather finds on the ground when a scene begins in it
## W/m2 that a surface as warm as the air loses to the sky. On a clear, still night this is what puts
## frost on a roof and a windscreen while the air is still above its frost point.
var glow := 0.0
var _temp := 20.0          # where the first two are heading
var _relative := .6
var _middle := 20.0        # the day's middle temperature under this sky
var _started := false


## The day's middle temperature under this sky. The ground half a metre down is near it.
func middle() -> float:
	return _middle


## What the thermometer settles at under this sky at this hour.
static func forecast(season: String, mode: String, hour: float) -> float:
	var table: Dictionary = AIR.get(season, AIR.summer)
	var air: Vector2 = table.get(mode, table.clear)
	# Warmest in mid afternoon, coldest twelve hours later.
	return air.x + air.y * cos((hour - 15.0) * TAU / 24.0)


## gust: 0 to 1, the squalls of lib/weather.gd. overcast: 0 to 1.
func aim(season: String, mode: String, hour: float, overcast: float, gust := .5) -> void:
	_temp = forecast(season, mode, hour)
	var table: Dictionary = AIR.get(season, AIR.summer)
	_middle = (table.get(mode, table.clear) as Vector2).x
	_relative = DAMP.get(mode, .62)
	wind = float(WIND.get(mode, 2.0)) * (.7 + .6 * gust)
	# Full sun at noon in summer is near 900 W/m2. Winter's lower sun and any cloud take most of it.
	var height := maxf(0.0, cos((hour - 12.5) * TAU / 24.0)) * (.55 if season == "winter" else .8 if season != "summer" else 1.0)
	sun = 900.0 * height * height * (1.0 - .82 * overcast)
	falling = float(FALL.get(mode, 0.0)) / 3600.0
	lain = float(LAIN.get(mode, 0.0)) if season == "winter" else 0.0
	cloud = overcast
	if not _started:
		settle()
	_look()


func settle() -> void:
	_started = true
	temp = _temp
	ratio = _due()
	_look()


## The same air as another, and heading the same way.
func like(other: RefCounted) -> void:
	temp = other.temp
	ratio = other.ratio
	wind = other.wind
	sun = other.sun
	falling = other.falling
	lain = other.lain
	cloud = other.cloud
	_temp = other._temp
	_relative = other._relative
	_middle = other._middle
	_started = true
	_look()


func advance(dt: float) -> void:
	var share := 1.0 - exp(-dt / FRONT)
	temp += (_temp - temp) * share
	# The damp arrives with the same air. Colder air cannot bring as much.
	ratio += (_due() - ratio) * share
	ratio = minf(ratio, _full(temp))
	_look()


func settled() -> bool:
	return absf(temp - _temp) < .05 and absf(ratio - _due()) < 2e-5


func relative() -> float:
	return MoistAir.relative(temp, ratio)


# The vapour that the arriving air brings. Rain and snow keep the air they fall through near full at any
# hour. Dry air keeps the vapour it has through the day, up to all that it can hold when it is coldest.
func _due() -> float:
	if falling > 0.0:
		return _full(_temp) * _relative
	return minf(_full(_middle) * _relative, _full(_temp))


# What the air as it is now makes of what comes down, and what the sky takes from a roof.
func _look() -> void:
	var wet_bulb := MoistAir.wet_bulb(temp, ratio)
	var frozen := frozen_share(wet_bulb) if falling > 0.0 else 0.0
	# A flake in a hundred that melted, or one that did not, is not a mixture.
	frozen = 1.0 if frozen > .98 else 0.0 if frozen < .02 else frozen
	snowfall = falling * frozen
	rainfall = falling - snowfall
	fresh = fresh_density(temp, wind)
	# A flake near zero is wet on the outside and clings. In hard frost it is dry and does not.
	sticks = clampf(1.0 + wet_bulb / 8.0, .1, 1.0) if frozen > 0.0 else 0.0
	if falling <= 0.0:
		kind = DRY
	elif frozen < .1:
		kind = RAIN
	elif frozen < .9:
		kind = SLEET
	elif wet_bulb > -1.0:
		kind = WET_SNOW
	elif temp < -8.0:
		kind = POWDER
	else:
		kind = SNOW
	# Snow and rain come from low cloud, which is as warm as the air under it. While anything falls,
	# the sky takes nothing from a roof.
	glow = sky_loss(temp, ratio, cloud) if falling <= 0.0 else 0.0


## How much of what falls reaches the ground frozen: 0 to 1. A flake that falls through air above zero
## melts, unless that air is dry: then it cools itself as it starts to melt, as a wet finger does. So the
## number to ask is the wet-bulb temperature, not the thermometer. This is the fit to weather station
## records of Wang and others (Geophysical Research Letters, 2019). Beyond five degrees either way it
## is all one or all the other to five places, and the sum is skipped.
static func frozen_share(wet_bulb: float) -> float:
	if wet_bulb <= -5.0:
		return 1.0
	if wet_bulb >= 5.0:
		return 0.0
	return 1.0 / (1.0 + 6.99e-5 * exp(2.0 * (wet_bulb + 3.97)))


## kg/m3 of snow as it lands. Cold, still air lays it light. Near zero it is heavy, and a gale breaks the
## crystals and packs them. The formula is that of Jordan, Andreas and Makshtas (Journal of Geophysical
## Research, 1999), which holds up to 2.5 degrees.
static func fresh_density(c: float, metres_a_second: float) -> float:
	var blown := .008 * pow(absf(metres_a_second), 1.7)
	if c <= -13.0:
		return 500.0 * (1.0 - .904 * exp(-blown))
	return 500.0 * (1.0 - .951 * exp(-1.4 * pow(5.0 - minf(c, 2.5), -1.15) - blown))


## W/m2 that a surface at the air's temperature loses to the sky. A clear sky is cold. Vapour and cloud
## send most of the loss back. How much a clear sky sends back for a given dew point is from Clark and
## Allen (1978), and what cloud adds is from Walton (1983): the pair that building energy programs use.
static func sky_loss(c: float, damp: float, overcast: float) -> float:
	var clear := .787 + .764 * log((MoistAir.dew_point(damp) + MoistAir.KELVIN) / 273.0)
	var tenths := 10.0 * clampf(overcast, 0.0, 1.0)
	var sky := minf(1.0, clear * (1.0 + .0224 * tenths - .0035 * tenths * tenths + .00028 * tenths * tenths * tenths))
	return .95 * STEFAN * pow(c + MoistAir.KELVIN, 4.0) * (1.0 - sky)


static func _full(c: float) -> float:
	return MoistAir.saturation(c)
