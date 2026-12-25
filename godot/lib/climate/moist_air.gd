extends RefCounted
## Damp air, in real units. Nothing here knows about the game.
##
## Temperatures are degrees Celsius. Dampness is a ratio: kilograms of water vapour in each kilogram of
## dry air. A ratio does not change when air is warmed, cooled or carried through a door, so it is the
## number to keep. Relative humidity is worked out from it when somebody asks.

const PRESSURE := 101325.0       # Pa: the weight of the air at street level
const GAS_AIR := 287.05          # J/(kg K): the gas constant of dry air
const HEAT_AIR := 1006.0         # J/(kg K): what warms a kilogram of air by one degree
const VAPOUR_SHARE := 0.62198    # a molecule of water weighs this much of a molecule of air
const CONDENSING := 2.501e6      # J/kg: given off when vapour turns to water
const FREEZING := 3.34e5         # J/kg: when water turns to ice
const DEPOSITING := CONDENSING + FREEZING   # vapour straight to frost
const HEAT_ICE := 2100.0         # J/(kg K): to warm a kilogram of snow by one degree
# Heat and vapour cross the still layer of air on a surface at almost the same pace (the Lewis relation).
# This is Le^(2/3) for water vapour in air.
const LEWIS := 0.9
const KELVIN := 273.15


## Pa: the most vapour air can hold over water (Alduchov and Eskridge, 1996).
static func saturation_pressure(c: float) -> float:
	return 610.94 * exp(17.625 * c / (c + 243.04))


## Pa: the same over ice. Below freezing it is lower, which is why frost grows where no dew would.
static func saturation_pressure_ice(c: float) -> float:
	return 611.21 * exp(22.587 * c / (c + 273.86))


static func ratio_at(pressure: float) -> float:
	return VAPOUR_SHARE * pressure / (PRESSURE - pressure)


static func pressure_of(ratio: float) -> float:
	return ratio * PRESSURE / (VAPOUR_SHARE + ratio)


## The ratio of air that touches a wet surface at this temperature: water above freezing, ice at and below.
static func saturation(c: float) -> float:
	return ratio_at(saturation_pressure(c) if c > 0.0 else saturation_pressure_ice(c))


## Relative humidity as the weather report gives it: always against water, 0 to 1.
static func relative(c: float, ratio: float) -> float:
	return pressure_of(ratio) / saturation_pressure(c)


static func ratio_of(c: float, relative_humidity: float) -> float:
	return ratio_at(relative_humidity * saturation_pressure(c))


## How cold a surface must be before this air leaves water on it. Below freezing this is the frost point.
static func dew_point(ratio: float) -> float:
	var pressure := maxf(pressure_of(ratio), 1.0)
	if pressure >= 611.21:
		var wet := log(pressure / 610.94)
		return 243.04 * wet / (17.625 - wet)
	var icy := log(pressure / 611.21)
	return 273.86 * icy / (22.587 - icy)


## The temperature a wet surface takes in a stream of this air. It cools until all the heat the air
## gives it goes into drying it. A wet mat under a hot vent is far cooler than the vent's air, and that
## sets how fast it steams.
static func wet_bulb(c: float, ratio: float) -> float:
	var low := -60.0
	var high := c
	for i in 14:
		var mid := (low + high) * .5
		if mid + CONDENSING / (HEAT_AIR * LEWIS) * (saturation(mid) - ratio) > c:
			high = mid
		else:
			low = mid
	return (low + high) * .5


## kg of air in a cubic metre. Cold air is heavier.
static func density(c: float) -> float:
	return PRESSURE / (GAS_AIR * (c + KELVIN))


## From a surface's heat film (W per m2 and degree) to its vapour film: kg of water a second on each m2,
## for each unit of difference in ratio between the air and the surface.
static func vapour_film(heat_film: float) -> float:
	return heat_film / (HEAT_AIR * LEWIS)


## W per m2 and degree that moving air takes from a surface. Still air leaves only its own slow rise.
## These are the Jurges fits that building and car heat tables still use, with 4 W more for heat that
## leaves as radiation.
static func wind_film(metres_a_second: float) -> float:
	var v := absf(metres_a_second)
	return 4.0 + (5.8 + 3.9 * v if v < 5.0 else 7.1 * pow(v, 0.78))
