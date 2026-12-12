# A wide outdoor bed goes through SoundWalls, as do the small, close
# recordings of the places rain actually strikes. The latter stay in 3D.
#
# Starting a long Ogg part way in seeks through the file on the main thread: 2 to 3 ms a loop on a desktop,
# which is most of a 72 Hz frame on the Quest. So each loop starts once, at a random point, one a frame while
# the house warms its shaders behind black (_prime), and pauses straight away. After that no loop is stopped:
# one that falls silent pauses once it has been quiet for QUIET_S, and goes on from where it was when it is
# wanted again, which costs a few microseconds.
extends Node

const Cover := preload("res://lib/rain_cover.gd")
const BEDS := ["rain_open", "rain_storm", "wind_leaves", "wind_winter", "suburb_day", "crickets"]
const SURFACES := ["rain_glass", "rain_side", "rain_nylon", "rain_leaves", "rain_wood", "rain_gutter"]
const QUICK := ["rain_nylon", "rain_open", "rain_storm"]   # cross the canopy's rim in a step: a quick fade
const QUIET_S := 2.0   # seconds a loop stays silent before it pauses, so one that comes straight back never does
# On and off distances (metres) for the close sounds: one starts inside the first and stops past the second, so
# standing at the edge doesn't switch it on and off.
const PANE := Vector2(4.9, 5.5)         # taps on the nearest window of each facing
const GUTTER := Vector2(3.3, 3.8)       # a gutter's outlet
const BOARDS := Vector2(4.9, 5.4)       # rain on the treehouse boards and leaves
const UNDER_TREE := Vector2(3.9, 4.5)   # close enough that the boards and leaves take over from the open wind
var players := {}
var levels := {}   # target gains in linear amplitude
var thunder := AudioStreamPlayer.new()
var canopy := preload("res://lib/umbrella_rain.gd").new()
var _at_rim := false
var _walls: SoundWalls
var _cover: Cover
var _windows := []
var _fade: Array[String] = []              # loops moving toward their level, a step a frame
var _hush: Array[String] = []              # loops silent, waiting QUIET_S to pause
var _hush_left := PackedFloat32Array()     # the seconds each has left
var _started := {}                         # loops given their random start (_start)
var _near := {}                            # which of the distance checks are on (_within)
var _bird := Timer.new()
var _mode := ""
var _season := ""
var _day := false
var _wind := "wind_leaves"


func setup(house: House, cover: Cover) -> void:
	_walls = house.walls
	_cover = cover
	_windows = house.view.windows
	for cue: String in BEDS:
		var bed := AudioStreamPlayer.new()
		bed.stream = Sounds.looping(cue)
		add_child(bed)
		players[cue] = bed
		levels[cue] = 0.0
	for cue: String in SURFACES:
		var surface := AudioStreamPlayer3D.new()
		surface.stream = Sounds.looping("rain_glass" if cue == "rain_side" else cue)
		surface.unit_size = 1.6 if cue == "rain_glass" or cue == "rain_side" else 1.15
		surface.max_db = 0.0
		add_child(surface)
		players[cue] = surface
		levels[cue] = 0.0
	add_child(thunder)
	canopy.setup(self, cover, _walls)
	Sounds.takes("thunder_near")
	Sounds.takes("thunder_far")
	Sounds.takes("rain_drip")
	Sounds.takes("birds")
	_bird.one_shot = true
	add_child(_bird)
	_bird.timeout.connect(_song)
	_walls.yard_changed.connect(_route)
	_route(_walls.yard_bus)
	set_process(false)
	_prime()


# Once, from setup: each loop started at its random point and paused, one a frame, while the house warms its
# shaders behind black (House._warm_up). A 3D player only starts in the physics step after play(), so it
# pauses once that step is done. A loop already wanted by then (_resume started it) is left playing.
func _prime() -> void:
	for cue: String in players:
		await get_tree().process_frame
		var p: Variant = players[cue]
		if _started.has(cue) or p.stream == null:
			continue
		_start(cue)
		if p is AudioStreamPlayer3D:
			await get_tree().physics_frame
			await get_tree().process_frame
		if levels[cue] == 0.0 and cue not in _fade:
			_pause(p)


func _start(cue: String) -> void:
	var p: Variant = players[cue]
	_started[cue] = true
	p.volume_db = -80.0
	p.play(randf() * p.stream.get_length())   # the seek: once a loop, ever


# Paused and out of processing: a paused 3D player still works out its panning every physics step, which
# disabling it skips (measured on a desktop, about 3 us a step each paused, half that disabled). Disabling
# a player pauses its stream too; the flag is set as well so that reads plainly.
func _pause(p: Variant) -> void:
	p.stream_paused = true
	p.process_mode = Node.PROCESS_MODE_DISABLED


# A loop wanted again: no longer waiting to pause, and playing on from where it paused.
func _resume(cue: String) -> void:
	var i := _hush.find(cue)
	if i >= 0:
		_hush.remove_at(i)
		_hush_left.remove_at(i)
	var p: Variant = players[cue]
	if not _started.has(cue):   # wanted before _prime came to it: a weather chosen in the first frames
		_start(cue)
	elif p.process_mode == Node.PROCESS_MODE_DISABLED:
		p.process_mode = Node.PROCESS_MODE_INHERIT
		p.stream_paused = false


func _route(bus: StringName) -> void:
	if bus == &"":
		return
	canopy.route(bus)
	for cue: String in BEDS:
		players[cue].bus = canopy.BUS if _at_rim and cue in ["rain_open", "rain_storm"] else bus
	thunder.bus = bus


func roll(metres: float) -> void:
	var takes := Sounds.takes("thunder_near" if metres < 850.0 else "thunder_far")
	if takes.is_empty():
		return
	var next := randi() % takes.size()
	if takes.size() > 1 and takes[next] == thunder.stream:
		next = (next + 1) % takes.size()
	thunder.stream = takes[next]
	thunder.volume_db = lerpf(-1.0, -7.0, minf(1.0, metres / 2000.0))
	thunder.play()


# A new weather or season. Every loop falls silent and pauses (none is stopped), then the new mix wakes the ones it needs.
func change(mode: String, season: String, hour: float) -> void:
	_mode = mode
	_season = season
	_wind = "wind_winter" if season == "winter" else "wind_leaves"
	_day = hour >= 5.7 and hour < 18.3
	_near.clear()
	_bird.stop()
	if mode not in ["rain", "storm"]:
		canopy.stop()
		_at_rim = false
		_route(_walls.yard_bus)
	if mode != "storm":
		thunder.stop()
	for cue: String in BEDS:
		_level(cue, 0.0)
	for cue: String in SURFACES:
		_level(cue, 0.0)
	_ambience()


func sunlight(hour: float) -> void:
	var daylight := hour >= 5.7 and hour < 18.3
	if daylight != _day:
		_day = daylight
		_ambience()


# Only the change of daylight wakes this mix. The recordings loop in the
# audio server. A bird answers from a different branch after a long silence.
func _ambience() -> void:
	if _mode == "snow":
		_level("wind_winter", 0.28)
		return
	if _mode not in ["clear", "cloudy"] or _walls.yard_bus == &"":
		return
	var cloudy := _mode == "cloudy"
	_level("wind_winter", (0.35 if cloudy else 0.18) if _season == "winter" else 0.0)
	var leaves := 0.39 if _season == "autumn" else 0.19 if cloudy else 0.0
	_level("wind_leaves", leaves if _season != "winter" else 0.0)
	_level("suburb_day", (0.31 if cloudy else 0.44) if _day and _season != "winter" else 0.0)
	_level("crickets", 0.41 if not _day and _season == "summer" else 0.0)
	if _day and _season in ["spring", "summer"]:
		_bird.start(randf_range(5.0, 15.0))
	else:
		_bird.stop()


func _song() -> void:
	var yard := String(_walls.yard_bus).trim_prefix(SoundWalls.PREFIX)
	if yard in _walls.view.rooms:
		var b: AABB = _walls.view.rooms[yard]
		var branch := b.get_center() + Vector3(randf_range(-5.0, 5.0), 0.9, randf_range(-2.0, 2.0))
		Sounds.play("birds", branch, -6.0, randf_range(0.97, 1.03))
	_bird.start(randf_range(12.0, 33.0) if _season == "spring" else randf_range(22.0, 49.0))


func _level(cue: String, gain: float, point := Vector3.INF) -> void:
	var p: Variant = players[cue]
	if point != Vector3.INF and p.global_position != point:
		p.global_position = point
	if gain < 0.005:
		gain = 0.0
	if absf(gain - float(levels[cue])) < 0.001:
		return
	levels[cue] = gain
	if p.stream == null:
		return
	if gain > 0.0:
		_resume(cue)
	if cue not in _fade:
		_fade.append(cue)
	set_process(true)


# Only a change in the mix costs script time. Use a quick crossfade at
# the canopy rim and a slower swell as the wind shifts or a cloud passes.
func _process(dt: float) -> void:
	for i in range(_fade.size() - 1, -1, -1):
		var cue := _fade[i]
		var p: Variant = players[cue]
		var target: float = levels[cue]
		var gain := db_to_linear(p.volume_db)
		var rate := 23.0 if cue in QUICK else 4.6
		gain = lerpf(gain, target, 1.0 - exp(-rate * dt))
		if absf(gain - target) < 0.001:
			gain = target
			_fade.remove_at(i)
			if target == 0.0:
				_hush.append(cue)
				_hush_left.append(QUIET_S)
		p.volume_db = linear_to_db(maxf(gain, 0.0001))
	for i in range(_hush.size() - 1, -1, -1):
		_hush_left[i] -= dt
		if _hush_left[i] <= 0.0:
			_pause(players[_hush[i]])
			_hush.remove_at(i)
			_hush_left.remove_at(i)
	if _fade.is_empty() and _hush.is_empty():
		set_process(false)


# Whether a distance check is on, given its on and off distances: on once closer than the first, off once
# further than the second.
func _within(check: String, distance: float, on_off: Vector2) -> bool:
	var was: bool = _near.get(check, false)
	var now := distance < (on_off.y if was else on_off.x)
	if now != was:
		_near[check] = now
	return now


# Follow the rim every frame. You can hold it over something else and
# still hear its patter to one side without quieting the open rain.
func listen(eye: Vector3, right: Vector3, storm: bool, gust: float, dt: float) -> void:
	var disk := _cover.canopy.origin
	var roof := _cover.under_roof(eye)
	var sheltered := canopy.listen(eye, right, roof, storm, gust, dt)
	var near := canopy.wet > 0.0
	if _at_rim != near:
		_at_rim = near
		_route(_walls.yard_bus)
	var tree := _cover.tree
	var in_tree := roof and tree.has_volume() and eye.y < tree.position.y and tree.get_center().distance_squared_to(eye) < 5.5
	var open := (0.66 + 0.26 * gust) * (1.0 - 0.78 * sheltered)
	if in_tree:
		open *= 0.40
	elif roof:
		if not _walls._ears.is_empty() and _walls.view._yards.has(_walls._ears[0]):
			open *= 0.66
	_level("rain_storm" if storm else "rain_open", open)
	# The close microphone picks up the low drum of the fabric. Leave
	# headroom for its peaks as the ambience falls away.
	var nylon := (0.088 + 0.26 * sheltered) * (0.79 + 0.27 * gust) * canopy.wet
	_level("rain_nylon", nylon, disk if near else Vector3.INF)


func nearby(eye: Vector3, wind: Vector2, gust: float, outlets: PackedVector3Array) -> void:
	var tree := _cover.tree
	var leaves := tree.get_center() + Vector3(-1.46, -0.55, 0.33)
	var roof := tree.get_center()
	roof.y = tree.position.y
	var to_tree := eye.distance_to(roof) if tree.has_volume() else INF
	var near_tree := 1.0 - smoothstep(2.4, 5.4, to_tree) if _within("boards", to_tree, BOARDS) else 0.0
	_level("rain_wood", near_tree * (0.69 + 0.18 * gust), roof)
	_level("rain_leaves", near_tree * (0.58 + 0.35 * gust), leaves)
	var outdoors := not _walls._ears.is_empty() and _walls.view._yards.has(_walls._ears[0])
	_level(_wind, 0.0 if _within("under tree", to_tree, UNDER_TREE) else (1.0 - near_tree) * (0.045 + 0.34 * gust * gust))
	var nearest := Vector3.INF
	var distance := GUTTER.y
	for point in outlets:
		var d := point.distance_to(eye)
		if d < distance:
			nearest = point
			distance = d
	var gutter := _within("rain_gutter", distance if outdoors else INF, GUTTER)
	_level("rain_gutter", (1.0 - smoothstep(1.9, 3.8, distance)) * (0.36 + gust * 0.12) if gutter else 0.0, nearest)
	_pane(eye, wind, gust, 2, "rain_glass", outdoors)
	_pane(eye, wind, gust, 0, "rain_side", outdoors)


func _pane(eye: Vector3, wind: Vector2, gust: float, axis: int, cue: String, outdoors: bool) -> void:
	var near := Vector3.INF
	var distance := INF   # outdoors: the yard's own rain covers the glass
	var amount := 0.0
	if not outdoors:
		distance = PANE.y
		for w: Dictionary in _windows:
			if w.axis != axis:
				continue
			var d := eye.distance_to(w.center)
			if d >= distance:
				continue
			distance = d
			near = w.center
			# Impacts excite the pane itself. Hear it on the room side,
			# while the surrounding rain still comes through the yard bus.
			near[axis] -= w.out * 0.11
			var into: float = -w.out * (wind.x if axis == 0 else wind.y)
			amount = clampf(0.13 + 0.24 * gust + 0.29 * maxf(into, 0.0), 0.0, 1.0)
	var heard := _within(cue, distance, PANE)
	_level(cue, (0.046 + amount * 0.20) * (1.0 - smoothstep(3.3, 5.5, distance)) if heard else 0.0, near)
