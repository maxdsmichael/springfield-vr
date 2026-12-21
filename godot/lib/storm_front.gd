# The PC hurricane crosses town in two minutes. Front and back share
# the same storm clock, so the clouds, rain and gusts turn together.
extends RefCounted

const PERIOD := 120.0
const EYE_IN := 53.0
const EYE_OUT := 63.0
var time := 0.0
var strength := 0.0        # pressure of this rain band, before individual gusts
var gust := 0.0
var wind := Vector2.ZERO   # east and south in metres per second
var rain := 0.0            # millimetres per hour
var travel := Vector2.ZERO # displacement of the storm clouds over town
var overcast := 1.0


func reset() -> void:
	time = 0.0
	travel = Vector2.ZERO
	advance(0.0)


func advance(dt: float) -> void:
	time = fposmod(time + dt, PERIOD)
	# Break a little between bands. Wind swings round as the first
	# wall passes, dies briefly, then gusts from the opposite yard.
	var bands := 1.0 - smoothstep(43.0, EYE_IN, time) + smoothstep(EYE_OUT, 74.0, time)
	var swell := smoothstep(0.0, 15.0, time) * (1.0 - smoothstep(102.0, PERIOD, time))
	strength = bands * (.46 + .54 * swell)
	var phase := time * TAU / PERIOD
	var eddies := sin(phase * 13.0) * .13 + sin(phase * 31.0 + .75) * .07 + sin(phase * 5.0) * .07
	gust = strength * clampf(.79 + eddies, .47, 1.0)
	var turn := smoothstep(49.0, 67.0, time) + smoothstep(97.0, PERIOD, time)
	var bearing := 1.25 + PI * turn + .30 * sin(phase * 3.0) + .08 * sin(phase * 17.0)
	wind = Vector2.from_angle(bearing) * (.45 + 5.0 * strength + 8.5 * gust)
	travel += wind * dt
	rain = 1.6 + 26.0 * strength + 58.0 * gust
	overcast = .42 + .58 * bands
