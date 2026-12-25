extends RefCounted
## One surface out of doors and what lies on it: loose snow, water, ice that has frozen on hard, and
## hoar frost. A road, a lawn, a roof, the bonnet of a car and each pane of its glass have one.
##
## Nothing sets how deep the snow is. It comes down as fast as the sky says (lib/climate/outdoors.gd).
## The surface under it and the air over it melt it or leave it. Water that is still there when the
## surface falls below zero freezes where it lies, as fast as the cold can take its heat away. Melting
## and freezing hold whatever is changing at zero until all of it has changed.
##
## All amounts are for one square metre. Water is counted: what came down is what lies, what ran off,
## what the air took and what somebody swept away.

const MoistAir := preload("res://lib/climate/moist_air.gd")

const SNOW_SHINE := .85        # of the sun that new snow sends back
const SLUSH_SHINE := .55       # and snow that is wet through
# W/(m2 K) between a surface and what melts or freezes on it. That layer is at zero while it changes.
# The two touch through water, a millimetre of it at most, so the link is a strong one: what limits
# the melting is the heat that reaches the surface from under it.
const TOUCH := 500.0
const CLOSE := 400.0           # W/(m2 K): the most that a thin layer of snow passes. A dusting is no blanket
const SETTLED := 250.0         # kg/m3 that lying snow packs down to under its own weight,
const SETTLING := 130000.0     # in about this many seconds: a day and a half
const SODDEN := 700.0          # kg/m3 of snow that is all but water
const WET := .02               # of its weight in water, and snow is wet through to its foot
const TRACE := 1e-4            # kg/m2: a tenth of a gram of snow is the last flake of a patch
# What the eye makes of it: this much (kg/m2) hides two thirds of the surface.
const SNOW_SEEN := .25         # two or three millimetres of new snow
const ICE_SEEN := .12          # a glaze an eighth of a millimetre thick
const FROST_SEEN := .02        # hoar frost is feathers: far less of it whitens a roof

# What the surface is.
var capacity := 20000.0    # J/(m2 K) of as much of it as follows the weather in minutes
var under := 0.0           # W/(m2 K) to what is below it: deep ground, an engine, a cabin
var shine := .15           # of the sun that the bare surface sends back
var holds := .2            # kg/m2 of water that stays on it bare. More than this runs off
var soaks := .1            # of its own weight that lying snow holds as water before it drains
var owned := true          # false for glass, whose temperature its own pane works out (lib/climate/pane.gd)

var temp := 0.0            # degrees C of the surface
var snow := 0.0            # kg/m2 of loose snow
var bulk := 0.0            # m that it stands
var water := 0.0           # kg/m2: a film on the bare surface, or held in the snow
var ice := 0.0             # kg/m2 frozen on hard: black ice, glaze
var frost := 0.0           # kg/m2 of hoar frost, which the cold surface took from the air as vapour
# The ledger, kg/m2 in all.
var fell := 0.0            # came down as snow or rain
var ran_off := 0.0
var to_air := 0.0          # dried or sublimed, less what the air left as dew and frost
var taken := 0.0           # swept, wiped, blown or slid off
## m of snow that has come down in all, as deep as it stood when it landed. It only grows. Where a
## brush cleared a patch, the snow there is this less what it was then (lib/car_snow.gd).
var fallen := 0.0
var glazed := 0.0          # kg/m2 of ice and hoar frost that have formed in all. It only grows, for the same use
## What the surface under it all meets: W/(m2 K), and towards how many degrees. Glass asks for these.
var face := 0.0
var facing := 0.0
## W/m2 that the surface offered the layer at zero in the last step and that layer had no use for: there
## was less to thaw (above zero) or to freeze (below) than that. Glass takes it back.
var spare := 0.0
var moved := 0.0           # how much the last step changed: kg/m2, and a degree counts as one


## air, ratio: the air over it. film: W/(m2 K) that the wind takes. sun: W/m2 that falls on it.
## glow: W/m2 that a surface at the air's temperature loses to the sky. snowing, raining: kg/(m2 s)
## that land on it. fresh: kg/m3 of the snow as it lands. deep: degrees C of what is under it.
func step(dt: float, air: float, ratio: float, film: float, sun: float, glow: float,
		snowing: float, raining: float, fresh: float, deep: float) -> void:
	var was_temp := temp
	var was := snow + water * 2.0 + ice * 3.0 + frost * 5.0
	if snowing > 0.0:
		snow += snowing * dt
		bulk += snowing * dt / fresh
		fallen += snowing * dt / fresh
		fell += snowing * dt
	if raining > 0.0:
		water += raining * dt
		fell += raining * dt

	# The first snow lies in patches. This share of the surface is under it, and the rest meets the air.
	var cover := white()
	var link := (1.0 - cover) * film                                        # W/(m2 K) from the surface to all that is over it
	var aim := (1.0 - cover) * (film * air + sun * (1.0 - shine) - glow)    # W/m2: each such link times where it leads
	var pack := 0.0            # J/m2 into the snow from the air and the sun: melts it, or (below zero) freezes its water
	# The foot of the snow is at zero where the surface under it is warm, or where the snow is wet through.
	var wet_foot := cover > 0.0 and (temp > 0.0 or water > WET * snow)
	if cover > 0.0:
		var rays := sun * (1.0 - lerpf(SNOW_SHINE, SLUSH_SHINE, minf(1.0, 3.0 * water / (snow + water)))) - glow
		var dense := snow / bulk
		var through := minf(CLOSE, carries(dense) * cover / bulk)      # W/(m2 K) through the snow, where it lies
		var foot := 0.0 if wet_foot else temp
		# The top of the snow, as the air, the sky and the snow under it leave it. It cannot pass zero:
		# what would warm it further melts it.
		var top := (film * air + rays + through * foot) / (film + through)
		if top > 0.0:
			pack = cover * (film * air + rays + through * foot) * dt
			if not wet_foot:
				link += cover * through      # the cold surface draws on the melting top, which is at zero
		elif wet_foot:
			pack = cover * through * top * dt      # the cold above draws on the wet foot
		else:
			var series := 1.0 / (1.0 / film + 1.0 / through)
			link += cover * series
			aim += cover * series * (air + rays / film)
	var latent := 0.0          # W/m2 that dew and frost give the surface, or that drying takes
	if cover < 1.0:
		# The bare part and the air trade vapour: a film dries, and a cold surface takes dew or hoar frost.
		var pace := (1.0 - cover) * MoistAir.vapour_film(film) * (ratio - MoistAir.saturation(temp))    # kg/(m2 s) on to it
		var comes := pace * dt
		if comes >= 0.0:
			if temp > 0.0:
				water += comes
				latent = pace * MoistAir.CONDENSING
			else:
				frost += comes
				glazed += comes
				latent = pace * MoistAir.DEPOSITING
			to_air -= comes
		else:
			var dries := minf(-comes, water)
			var feathers := minf(-comes - dries, frost)
			var hard := minf(-comes - dries - feathers, ice)
			water -= dries
			frost -= feathers
			ice -= hard
			to_air += dries + feathers + hard
			latent = -(dries * MoistAir.CONDENSING + (feathers + hard) * MoistAir.DEPOSITING) / dt

	# Ice on a warm surface thaws, and water on a cold one freezes. Whatever is changing is at zero and
	# touches the surface. A thin film changes all over it. Snow changes where it lies.
	var films := (temp > 0.0 and ice + frost > 0.0) or (temp < 0.0 and water > 0.0)
	var touch := TOUCH if films else TOUCH * cover if wet_foot else 0.0
	face = link + touch
	facing = aim / face
	if owned:
		var hold := capacity / dt
		temp = (hold * temp + aim + under * deep + latent) / (hold + face + under)
	spare = 0.0
	if touch > 0.0:
		var gives := touch * temp * dt        # J/m2 from the surface into the layer at zero
		if gives > 0.0:
			# From the bottom up: hoar frost, hard ice, then the foot of the snow.
			var feathers := minf(gives / MoistAir.FREEZING, frost)
			var hard := minf(gives / MoistAir.FREEZING - feathers, ice)
			frost -= feathers
			ice -= hard
			water += feathers + hard
			var left := gives - (feathers + hard) * MoistAir.FREEZING
			var foot_melts := minf(left / MoistAir.FREEZING, snow)
			_melt(foot_melts)
			_unspent(left - foot_melts * MoistAir.FREEZING, dt)
		elif gives < 0.0:
			var freezes := minf(-gives / MoistAir.FREEZING, water)
			water -= freezes
			ice += freezes
			glazed += freezes
			_unspent(gives + freezes * MoistAir.FREEZING, dt)
	if pack > 0.0 or (snow < TRACE and temp > 0.0):
		# A melting patch shrinks to nothing in the end. Its last flake goes whole.
		_melt(snow if snow < TRACE else pack / MoistAir.FREEZING)
	elif pack < 0.0:
		# Meltwater in the snow freezes again from the top: a crust.
		var crust := minf(-pack / MoistAir.FREEZING, water)
		water -= crust
		snow += crust

	if snow > 0.0:
		# Snow packs down in its own time, and at once as it fills with water.
		var dense := snow / maxf(bulk, 1e-6)
		dense += maxf(0.0, SETTLED - dense) * (1.0 - exp(-dt / SETTLING))
		dense = maxf(dense, lerpf(dense, SODDEN, water / (snow + water)))
		bulk = snow / dense
	else:
		bulk = 0.0
	var room := holds + soaks * snow
	if water > room:
		ran_off += water - room
		water = room
	moved = absf(snow + water * 2.0 + ice * 3.0 + frost * 5.0 - was) + absf(temp - was_temp)


## W/(m K) that snow of this density (kg/m3) carries. Light snow is mostly air and a good blanket. Packed
## snow carries several times more. These are the fits to measured seasonal snow of Sturm and others
## (Journal of Glaciology, 1997).
static func carries(dense: float) -> float:
	if dense < 156.0:
		return .023 + 2.34e-4 * dense
	dense = minf(dense, 600.0)
	return .138 - 1.01e-3 * dense + 3.233e-6 * dense * dense


# kg/m2 of the loose snow turn to water.
func _melt(kg: float) -> void:
	kg = minf(kg, snow)
	snow -= kg
	water += kg


# The layer at zero had less to thaw or to freeze than the surface offered. The surface keeps the rest.
func _unspent(joules: float, dt: float) -> void:
	spare = joules / dt
	if owned:
		temp += joules / capacity


## The bare surface as it stands after a long time like this. `rays`: W/m2 it gains from the sun, less
## what it loses to the sky.
func rest(air: float, film: float, rays: float, deep: float) -> void:
	temp = (film * air + rays + under * deep) / (film + under)
	face = film
	facing = air + rays / film


## Snow that fell before the scene began: kg/m2, and how deep it stands.
func lie(kg: float, metres: float) -> void:
	fell += kg - snow
	snow = kg
	bulk = metres
	fallen = maxf(fallen, metres)


## A brush, a wiper or the wind takes this share of the loose snow, and the water in it. Returns kg/m2.
func sweep(share: float) -> float:
	share = clampf(share, 0.0, 1.0)
	if snow <= 0.0:
		return 0.0
	var goes := (snow + water) * share
	snow -= snow * share
	water -= water * share
	bulk -= bulk * share
	taken += goes
	return goes


## A scraper takes this share of the hard ice and the hoar frost.
func scrape(share: float) -> float:
	share = clampf(share, 0.0, 1.0)
	var goes := (ice + frost) * share
	ice -= ice * share
	frost -= frost * share
	taken += goes
	return goes


## A wiper blade or a hand takes this share of the water from the bare surface.
func wipe(share: float) -> float:
	if snow > 0.0:
		return 0.0
	var goes := water * clampf(share, 0.0, 1.0)
	water -= goes
	taken += goes
	return goes


## All that lies on it, and how warm it is, for somebody who will put it back (a film that shows
## its own weather for a while).
func keep() -> PackedFloat64Array:
	return PackedFloat64Array([temp, snow, bulk, water, ice, frost, fell, ran_off, to_air, taken, fallen, glazed])


func restore(kept: PackedFloat64Array) -> void:
	temp = kept[0]
	snow = kept[1]
	bulk = kept[2]
	water = kept[3]
	ice = kept[4]
	frost = kept[5]
	fell = kept[6]
	ran_off = kept[7]
	to_air = kept[8]
	taken = kept[9]
	fallen = kept[10]
	glazed = kept[11]


func clear() -> void:
	taken += snow + water + ice + frost
	snow = 0.0
	bulk = 0.0
	water = 0.0
	ice = 0.0
	frost = 0.0


func bare() -> bool:
	return snow == 0.0 and water == 0.0 and ice == 0.0 and frost == 0.0


## kg/m2 that are here or are accounted for. A test holds this against `fell`.
func counted() -> float:
	return snow + water + ice + frost + ran_off + to_air + taken


## 0 to 1: how much of the surface the loose snow hides.
func white() -> float:
	return 1.0 - exp(-snow / SNOW_SEEN)


## 0 to 1: how much of it hard ice and hoar frost cover.
func icy() -> float:
	return 1.0 - exp(-ice / ICE_SEEN - frost / FROST_SEEN)


## 0 to 1: how wet the bare surface is, or how much of the lying snow is water.
func wet() -> float:
	return water / (snow + water) if snow > 0.0 else minf(1.0, water / holds)
