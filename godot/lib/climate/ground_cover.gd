extends RefCounted
## The snow, the water and the ice that the weather leaves on the ground: a square metre of open
## ground and a square metre of road, under the same sky as the houses and the cars.
##
## Snow builds up as fast as it falls, and no faster. It lies while the ground and the air are cold,
## packs down in its own time, and melts as fast as the air, the sun and the ground under it can melt
## it (lib/climate/surface.gd). So the first flakes melt on a road that is still warm from a mild day,
## snow that lies stays when the sky clears in frost, and a wet road freezes over when the cold comes.
##
## The town's paints and the blanket on the drive show one number from 0 to 1 (town/weather/
## ground_state.gd). That number is this depth, read off the scale below.

signal changed       # the look, the thaw or the ice is not what it was
signal deepened(metres: float)     # the snow on open ground is this much deeper than a step ago

const MoistAir := preload("res://lib/climate/moist_air.gd")
const Surface := preload("res://lib/climate/surface.gd")

# Metres of snow on open ground, and the cover that the paints show for it. Each kind of snowy
# weather was drawn at one of these depths, so a scene that begins in that weather looks as it did.
const LOOKS := [Vector2(0.0, 0.0), Vector2(.024, .26), Vector2(.062, .72), Vector2(.115, .94), Vector2(.42, 1.0)]
const LAIN := 150.0          # kg/m3 at least: snow that fell some hours ago has packed a little
const SEEN := 1.0 / 512.0    # the paints are told when the look has changed by this much
const RESTS := .00005        # kg/m2, or degrees, in one step: less than this and nothing is changing
const SODDEN := .03          # of the lying snow is water: it is thawing, and looks it
const DRAINED := .01
const SOIL_DAYS := 2.0       # the soil under the grass and the road follows the air this slowly

var sky: RefCounted          # lib/climate/outdoors.gd
var _clock: Node             # lib/climate/climate.gd
var open := Surface.new()    # a lawn, a verge, a field
var road := Surface.new()    # asphalt
var look := 0.0              # 0 to 1: the cover that the paints show
var ice := 0.0               # 0 to 1: how much of the road hard ice covers
var thaw := false            # the lying snow is wet through and going
var kind := &""              # what falls now: powder, snow, wet snow, sleet, rain or nothing (the sky's word)
var soil := 5.0              # degrees C a hand's depth down


func fit(clock: Node) -> void:
	_clock = clock
	sky = clock.sky
	# Grass. Snow lies on the blades, which are light and stand in the air. The thatch under them keeps
	# most of the soil's warmth from them, so the first snow lies on a lawn long before it lies on a road.
	open.capacity = 5000.0
	open.under = 1.5
	open.shine = .2
	open.holds = .3
	# The top five centimetres of asphalt. It is dark, and sheds its water to the gutter.
	road.capacity = 90000.0
	road.under = 3.0
	road.shine = .1
	road.holds = .15
	settle()
	clock.enrol(self)


func advance(dt: float) -> bool:
	var film := MoistAir.wind_film(sky.wind)
	# The soil keeps the warmth of the days before, and does not freeze at this depth here.
	soil = maxf(.5, soil + (sky.temp - soil) * (1.0 - exp(-dt / (SOIL_DAYS * 86400.0))))
	var was := open.bulk
	open.step(dt, sky.temp, sky.ratio, film, sky.sun, sky.glow, sky.snowfall, sky.rainfall, sky.fresh, soil)
	if open.bulk > was:
		deepened.emit(open.bulk - was)
	road.step(dt, sky.temp, sky.ratio, film, sky.sun, sky.glow, sky.snowfall, sky.rainfall, sky.fresh, soil)
	_show()
	return sky.falling > 0.0 or open.moved > RESTS or road.moved > RESTS


## As a scene finds it that begins in this weather: under the snow of the days before.
func settle() -> void:
	if _clock.eased:
		return      # the forecast changes in its own time: what lies here stays, and thaws or builds
	lay(sky.lain)


## This many metres of snow lie, and the ground under them is as this air leaves it.
func lay(metres: float) -> void:
	var film := MoistAir.wind_film(sky.wind)
	soil = maxf(.5, sky.middle())      # this weather has lasted for days
	for top: Surface in [open, road]:
		top.clear()
		top.rest(sky.temp, film, sky.sun * (1.0 - top.shine) - sky.glow, soil)
		if metres > 0.0:
			top.temp = minf(top.temp, 0.0)      # it has lain there for days
			top.lie(metres * maxf(sky.fresh, LAIN), metres)
	_show()


## What lies now, for the film to put back when it has shown its own weather (landscape.hold).
func keep() -> Array:
	return [soil, open.keep(), road.keep()]


func restore(kept: Array) -> void:
	soil = kept[0]
	open.restore(kept[1])
	road.restore(kept[2])
	_show()
	_clock.wake()


func _show() -> void:
	var cover := snappedf(look_of(open.bulk), SEEN)
	var iced := snappedf(road.icy(), 1.0 / 32.0)
	var wet := open.wet() if open.snow > 0.0 else 0.0
	var going := wet > (DRAINED if thaw else SODDEN)
	if cover != look or iced != ice or going != thaw or kind != sky.kind:
		look = cover
		ice = iced
		thaw = going
		kind = sky.kind
		changed.emit()


## The cover that the paints show for this many metres of snow.
static func look_of(metres: float) -> float:
	for i in range(1, LOOKS.size()):
		if metres <= LOOKS[i].x:
			return remap(metres, LOOKS[i - 1].x, LOOKS[i].x, LOOKS[i - 1].y, LOOKS[i].y)
	return 1.0
