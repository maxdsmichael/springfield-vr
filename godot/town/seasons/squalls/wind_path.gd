extends RefCounted
## Integrate wind once, at boot. A drop needs the distance travelled since
## the first frame, even when the viewer jumps straight to the last one.
## Sampling the current wind times the film length would make drops reverse
## whenever the wind eased.

const Weather := preload("res://lib/weather.gd")
const Front := preload("res://lib/storm_front.gd")
const HZ := 10
const STEPS := int(Front.PERIOD * HZ)
var _fair := PackedVector2Array()
var _storm := PackedVector2Array()
var _bands := PackedVector2Array()
var front := Front.new()
var distance := Vector2.ZERO
var wind := Vector2.ZERO
var gust := 0.0


func _init() -> void:
	front.reset()
	_fair.append(Vector2.ZERO)
	_storm.append(Vector2.ZERO)
	_bands.append(Vector2.ZERO)
	for i in STEPS:
		var middle := (i + 0.5) / HZ
		var fair := Weather.breeze_at(middle, false)
		var storm := Weather.breeze_at(middle, true)
		front.time = middle
		front.advance(0.0)
		_fair.append(_fair[i] + Vector2(fair.x, fair.y) / HZ)
		_storm.append(_storm[i] + Vector2(storm.x, storm.y) / HZ)
		_bands.append(_bands[i] + front.wind / HZ)


func sample(mode: String, seconds: float, scale: float) -> void:
	if mode == "hurricane":
		front.time = fposmod(seconds, Front.PERIOD)
		front.advance(0.0)
		wind = front.wind
		gust = front.gust
		# The wind loops. The drops keep their lead across the join.
		distance = _at(_bands, front.time) + _bands[STEPS] * floorf(seconds / Front.PERIOD)
	else:
		var storm := mode == "storm"
		var flow := Weather.breeze_at(seconds, storm)
		wind = Vector2(flow.x, flow.y) * scale
		gust = flow.z
		distance = _at(_storm if storm else _fair, seconds) * scale


func _at(path: PackedVector2Array, seconds: float) -> Vector2:
	var at := minf(seconds * HZ, STEPS)
	var i := mini(floori(at), STEPS - 1)
	return path[i].lerp(path[i+1], at-i)
