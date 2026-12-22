# The long recording gives the soft drum of the whole umbrella. Short
# impacts come from the cloth itself. The open rain reaches each ear
# separately when the listener leans across the edge.
extends RefCounted

const Cover := preload("res://lib/rain_cover.gd")
const EAR := 0.082  # metres on either side of the tracked centre
const BUS := &"Rain at the rim"

class Tap extends AudioStreamPlayer3D:
	var facet: int
	var reach: float


var voices: Array[Tap] = []
var pan := AudioEffectPanner.new()
var wet := 0.0
var _cover: Cover
var _takes: Array[AudioStream]
var _walls: SoundWalls
var _next := 0.0
var _last := -1
var _voice := 0
var _sample_in := 0.0


func setup(parent: Node, cover: Cover, walls: SoundWalls) -> void:
	_cover = cover
	_walls = walls
	if not cover.umbrella:
		return
	_takes = Sounds.takes("nylon_tap")
	# Two voices cover even the shortest interval between 103 ms drops.
	for i in 2:
		var tap := Tap.new()
		tap.unit_size = 0.50
		tap.max_db = -2.0
		tap.panning_strength = 1.5
		parent.add_child(tap)
		voices.append(tap)
	var index := AudioServer.get_bus_index(BUS)
	if index < 0:
		index = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(index, BUS)
		AudioServer.add_bus_effect(index, pan)
	else:
		pan = AudioServer.get_bus_effect(index, 0)
	pan.pan = 0.0


func route(yard: StringName) -> void:
	if not voices.is_empty():
		AudioServer.set_bus_send(AudioServer.get_bus_index(BUS), yard)


func stop() -> void:
	wet = 0.0
	pan.pan = 0.0
	_sample_in = 0.0
	_next = 0.0
	for tap in voices:
		tap.stop()


func listen(eye: Vector3, right: Vector3, roof: bool, storm: bool, gust: float, dt: float) -> float:
	if _cover.radius < 0.02 or eye.distance_squared_to(_cover.canopy.origin) > 16.0:
		if wet > 0.0 or _sample_in > 0.0:
			stop()
		return 0.0

	# Test each panel separately. Part of the canopy can
	# poke out from under the porch before the listener steps into rain.
	_sample_in -= dt
	if _sample_in <= 0.0:
		_sample_in = 0.08
		var exposed := 0
		for panel in 8:
			var spot: Vector3 = _cover.umbrella.rain_point(panel * 4 + 2, 0.68)
			if not _cover.in_rain_shadow(_cover.canopy * spot):
				exposed += 1
		wet = exposed / 8.0
	var left_ear := 0.0 if roof else _cover.shelter(eye - right * EAR, 0.095)
	var right_ear := 0.0 if roof else _cover.shelter(eye + right * EAR, 0.095)
	var bias := (left_ear - right_ear) * 0.55
	pan.pan = lerpf(pan.pan, bias, 1.0 - exp(-36.0 * dt))

	for tap in voices:
		if tap.playing:
			var at: Vector3 = _cover.canopy * _cover.umbrella.rain_point(tap.facet, tap.reach)
			if tap.global_position != at:
				tap.global_position = at
	if wet > 0.0 and not _takes.is_empty():
		_next -= dt
		if _next <= 0.0:
			_next = 0.065 + randf_range(0.0, 0.42) * (1.0 - 0.57 * gust) * (0.52 if storm else 1.0)
			_strike(gust)
	return (left_ear + right_ear) * 0.5


func _strike(gust: float) -> void:
	# Sample area, not radius. More drops land near the wide hem. On a
	# tilted canopy the side facing the incoming rain takes harder hits.
	var facet := randi_range(0, 31)
	var reach := sqrt(randf_range(0.10, 0.98))
	var spot: Vector3 = _cover.umbrella.rain_point(facet, reach)
	var at := _cover.canopy * spot
	if _cover.in_rain_shadow(at):
		return
	var local_wind := _cover.canopy.basis.transposed() * _cover.upstream.normalized()
	var normal := Vector3(spot.x * 1.37, 1.0, spot.z * 1.37).normalized()
	var pressure := absf(normal.dot(local_wind))
	var skip := _last >= 0 and _takes.size() > 1
	var index := randi_range(0, _takes.size() - 1 - int(skip))
	if skip and index >= _last:
		index += 1
	_last = index
	var tap := voices[_voice]
	tap.facet = facet
	tap.reach = reach
	_voice = (_voice + 1) % voices.size()
	tap.stream = _takes[index]
	tap.global_position = at
	_walls.place(tap)
	tap.volume_db = randf_range(-9.0, -4.0) + 2.0 * gust + linear_to_db(maxf(pressure, 0.12))
	tap.play()
