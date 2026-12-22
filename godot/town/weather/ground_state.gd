extends RefCounted
## What the weather has left behind: how wet the town is, how much water stands in the low places
## and how deep the snow lies. It lags the sky. Rain soaks the streets in twenty seconds and they
## take minutes to dry. Tests and the film call `settle` for the end state at once.

const SNOW := {"flurries": .26, "snow": .72, "blizzard": .94, "snowed_in": 1.0}
const RAIN := {"rain": .55, "storm": 1.0, "hurricane": 1.0}

# Change a second towards the target, going up and going down.
const PACE := {
	"rain": Vector2(.30, .22),
	"wet": Vector2(.05, .0055),
	"pool": Vector2(.018, .0042),
	"snow": Vector2(.022, .012),
	"slush": Vector2(.12, .010),
	"cloud": Vector2(.17, .12),
}

var rain := 0.0      # falling now
var wet := 0.0       # the film of water on everything
var pool := 0.0      # standing water
var snow := 0.0
var slush := 0.0     # old snow going grey
var cloud := 0.0     # what the sky shows, easing towards the forecast
var _rain := 0.0
var _snow := 0.0
var _cloud := 0.0


func aim(season: String, mode: String, overcast: float) -> void:
	_rain = RAIN.get(mode, 0.0)
	_snow = SNOW.get(mode, 0.0) if season == "winter" else 0.0
	_cloud = overcast


func thawing() -> bool:
	return snow > _snow


func settled() -> bool:
	return rain == _rain and snow == _snow and cloud == _cloud and slush == 0.0 \
			and wet == (1.0 if _rain > 0.0 else 0.0) and pool == _rain


func settle() -> void:
	rain = _rain
	snow = _snow
	cloud = _cloud
	slush = 0.0
	wet = 1.0 if _rain > 0.0 else 0.0
	pool = _rain


func advance(dt: float) -> void:
	var thaw := thawing()
	_ease(&"rain", _rain, dt)
	_ease(&"cloud", _cloud, dt)
	_ease(&"snow", _snow, dt * (2.5 if _rain > 0.0 else 1.0))    # rain washes snow away
	# Melting snow wets the ground and fills the hollows, then both dry like any shower.
	_ease(&"slush", 1.0 if thaw else 0.0, dt)
	_ease(&"wet", 1.0 if _rain > 0.0 or thaw else 0.0, dt)
	_ease(&"pool", maxf(_rain, .45 if thaw else 0.0), dt * (1.0 if _rain < .9 else 1.7))


func _ease(what: StringName, to: float, dt: float) -> void:
	var from: float = get(what)
	var pace: Vector2 = PACE[what]
	set(what, move_toward(from, to, dt * (pace.x if to > from else pace.y)))


func keep() -> Array:
	return [rain, wet, pool, snow, slush, cloud]


func restore(kept: Array) -> void:
	rain = kept[0]
	wet = kept[1]
	pool = kept[2]
	snow = kept[3]
	slush = kept[4]
	cloud = kept[5]
