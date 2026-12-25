extends RefCounted
## What the weather has left behind: how wet the town is, how much water stands in the low places
## and how deep the snow lies. It lags the sky. Rain soaks the streets in twenty seconds and they
## take minutes to dry. Tests and the film call `settle` for the end state at once.

const SNOW := {"flurries": .26, "snow": .72, "blizzard": .94, "snowed_in": 1.0}
const RAIN := {"rain": .55, "storm": 1.0, "hurricane": 1.0}

# Of a wall that stands square to a wind of SQUARE metres a second in full rain, SOAKING gets wet each second.
# Meanwhile DRYING of it dries. So drizzle never soaks a wall through, and the lee of a house stays dry
# until the wind turns.
const SQUARE := 4.0
const SOAKING := .05
const DRYING := .0035
const SOAKED := {"rain": .45, "storm": .72, "hurricane": .85}    # where that ends once the wind has been all round

# Change a second towards the target, going up and going down.
const PACE := {
	"rain": Vector2(.30, .22),
	"wet": Vector2(.05, .0055),
	"pool": Vector2(.018, .0042),
	"snow": Vector2(.022, .012),
	"slush": Vector2(.12, .010),
	"cloud": Vector2(.17, .12),
	"flakes": Vector2(.17, .12),
}

var rain := 0.0      # falling now
var wet := 0.0       # the film of water on everything
var pool := 0.0      # standing water
var snow := 0.0
var slush := 0.0     # old snow going grey
var cloud := 0.0     # what the sky shows, easing towards the forecast
var flakes := 0.0    # how thick the snow in the air is, of this weather's own: it thickens as a shower does
## How much rain the wind has driven into the walls that face east, west, south and north, 0 to 1.
var soak := Vector4.ZERO
var spell := Vector2.ZERO    # where the drips run this time. Every new shower draws them elsewhere
var _rain := 0.0
var _snow := 0.0
var _cloud := 0.0
var _mode := ""
## With this, the snow is no longer eased towards a number for the weather. It is as deep as the
## weather has made it (lib/climate/ground_cover.gd), and `snow` shows that depth. Without it, a test's
## ground eases as it always did.
var cover: RefCounted
var ice := 0.0       # 0 to 1: hard ice on the road
var held := false    # the film shows finished weather for a take (landscape.gd): the true ground waits
var _thaw := false


func aim(season: String, mode: String, overcast: float) -> void:
	_mode = mode
	_rain = RAIN.get(mode, 0.0)
	_snow = SNOW.get(mode, 0.0) if season == "winter" else 0.0
	_cloud = overcast


func thawing() -> bool:
	return _thaw if cover and not held else snow > _snow


func settled() -> bool:
	if cover and not held:
		# The snow keeps its own time. The rest has come to where this weather and this thaw leave it.
		return rain == _rain and cloud == _cloud and flakes == float(_snow > 0.0) and slush == float(_thaw) \
				and wet == (1.0 if _rain > 0.0 or _thaw else 0.0) and pool == maxf(_rain, .45 if _thaw else 0.0)
	return rain == _rain and snow == _snow and cloud == _cloud and slush == 0.0 \
			and wet == (1.0 if _rain > 0.0 else 0.0) and pool == _rain


## The true ground has changed: how much cover its snow shows, whether it thaws, and the ice on the road.
func lie(look: float, thaw: bool, iced: float) -> void:
	if held:
		return
	snow = look
	_thaw = thaw
	ice = iced


func settle() -> void:
	rain = _rain
	snow = _snow
	cloud = _cloud
	flakes = float(_snow > 0.0)
	slush = 0.0
	_thaw = false
	if cover and not held:
		# A scene that begins in this weather finds the snow of the days before.
		cover.lay(float(cover.sky.LAIN.get(_mode, 0.0)) if _snow > 0.0 else 0.0)
		snow = cover.look
		ice = cover.ice
	_begin()
	wet = 1.0 if _rain > 0.0 else 0.0
	pool = _rain
	# No wind has blown here, so let the shower itself say which side had the worst of it.
	var most: float = SOAKED.get(_mode, 0.0)
	var from := Vector2.from_angle(spell.x * TAU) * .25 * most
	soak = Vector4(most + from.x, most - from.x, most + from.y, most - from.y)


func advance(dt: float, wind := Vector2.ZERO) -> void:
	var thaw := thawing()
	_begin()
	_drive(dt, wind)
	_ease(&"rain", _rain, dt)
	_ease(&"cloud", _cloud, dt)
	_ease(&"flakes", float(_snow > 0.0), dt)
	if cover == null or held:
		_ease(&"snow", _snow, dt * (2.5 if _rain > 0.0 else 1.0))    # rain washes snow away
	# Melting snow wets the ground and fills the hollows, then both dry like any shower.
	_ease(&"slush", 1.0 if thaw else 0.0, dt)
	_ease(&"wet", 1.0 if _rain > 0.0 or thaw else 0.0, dt)
	_ease(&"pool", maxf(_rain, .45 if thaw else 0.0), dt * (1.0 if _rain < .9 else 1.7))


# The walls are dry: the next rain finds its own ways down.
func _begin() -> void:
	if wet == 0.0:
		soak = Vector4.ZERO
		spell = Vector2(randf(), randf())


func _drive(dt: float, wind: Vector2) -> void:
	var push := wind * rain / SQUARE
	soak = Vector4(_soaked(soak.x, -push.x, dt), _soaked(soak.y, push.x, dt),
			_soaked(soak.z, -push.y, dt), _soaked(soak.w, push.y, dt))


# Exact for a step of any length, so a test can jump a minute ahead.
func _soaked(now: float, push: float, dt: float) -> float:
	var gain := clampf(push, 0.0, 1.0) * SOAKING
	var end := gain / (gain + DRYING)
	return end + (now - end) * exp(-(gain + DRYING) * dt)


func _ease(what: StringName, to: float, dt: float) -> void:
	var from: float = get(what)
	var pace: Vector2 = PACE[what]
	set(what, move_toward(from, to, dt * (pace.x if to > from else pace.y)))


func keep() -> Array:
	return [rain, wet, pool, snow, slush, cloud, soak, spell, flakes]


func restore(kept: Array) -> void:
	rain = kept[0]
	wet = kept[1]
	pool = kept[2]
	snow = kept[3]
	slush = kept[4]
	cloud = kept[5]
	soak = kept[6]
	spell = kept[7]
	flakes = kept[8]
