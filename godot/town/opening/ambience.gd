extends Node
## Play the town's own outdoor recordings without moving the listener or
## unpausing a single live loop. The optional private music stays in charge of time.

var _bed := AudioStreamPlayer.new()
var _roll := AudioStreamPlayer.new()
var _town: Node
var _level := 0.0
var _last := -1.0
var _thunder_at := INF
var _storm := false
var _outdoors := 1.0
var _gain := 0.0


func setup(town: Node) -> void:
	_town = town
	add_child(_bed)
	add_child(_roll)
	var takes := Sounds.takes("thunder_far")
	if not takes.is_empty():
		_roll.stream = takes[0]


func start(classic: bool, music: bool) -> void:
	stop()
	if classic:
		return
	var weather: Node = _town.weather
	var cue := ""
	_storm = weather.stormy()
	if _storm:
		cue = "rain_storm"
	elif weather.mode == "rain":
		cue = "rain_open"
	elif weather.season == "winter":
		cue = "wind_winter"
	elif weather.season == "autumn":
		cue = "wind_leaves"
	elif _town._night:
		cue = "crickets"
	elif weather.season == "spring":
		cue = "suburb_day"
	if cue.is_empty():
		return
	# The outdoor mix has already warmed and looped these streams at boot.
	_bed.stream = weather.sound.players[cue].stream
	if not _bed.stream:
		return
	_last = 0.0
	_thunder_at = INF
	_gain = 0.125 if music else 0.38
	if cue == "wind_winter" and weather.mode != "blizzard":
		_gain *= 0.52
	_outdoors = 1.0
	_bed.volume_db = -80.0
	_bed.play()


func frame(t: float, eye: Vector3) -> void:
	if not _bed.playing:
		return
	var step := clampf(t - _last, 0.0, 0.1)
	_last = t
	var stage := eye.y > 200.0
	var inside: bool = not stage and _town.weather.cover.under_roof(eye)
	_outdoors = move_toward(_outdoors, 0.21 if inside else 1.0, 3.0 * step)
	var sky := 1.0
	if _storm:
		if _town.squalls._last_flash > 0.01 and _thunder_at == INF:
			_thunder_at = t + 1.65
		if t >= _thunder_at:
			_thunder_at = INF
			if _roll.stream and not stage:
				_roll.play()
		if not stage:
			sky = 0.22 + 0.93 * _town.squalls._path.gust
	var intro := smoothstep(0.6, 3.2, t)
	_level = _gain * intro * _outdoors * sky * (0.5 if stage else 1.0)
	fade(1.0)


func fade(fraction: float) -> void:
	if _bed.playing:
		_bed.volume_db = linear_to_db(maxf(0.0001, _level * fraction))
	if _roll.playing:
		_roll.volume_db = linear_to_db(maxf(0.0001, _gain * _outdoors * fraction))


func pause(on: bool) -> void:
	_bed.stream_paused = on
	_roll.stream_paused = on


func stop() -> void:
	_bed.stop()
	_roll.stop()
	pause(false)
