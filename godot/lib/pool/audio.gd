# Keep impact voices ready. A rack can have dozens of near-simultaneous
# contacts, so play its initial crack once and let the scattered balls speak.
extends Node3D

const Table := preload("res://lib/pool/table.gd")
var _voices: Array[AudioStreamPlayer3D] = []
var _sounds := {}
var _next := 0
var _take := 0
var _return := AudioStreamPlayer3D.new()
var _cloth := AudioStreamPlayer3D.new()
var _burst := 0
var _cooldown := 0.0
var opening := false


func build() -> void:
	for key: String in ["cue", "ball", "pocket", "break", "return", "rail"]:
		_sounds[key] = Sounds.takes("pool_" + key)
	for i in 9:
		var voice := AudioStreamPlayer3D.new()
		voice.unit_size = 1.5
		voice.max_db = 0.0
		add_child(voice)
		_voices.append(voice)
	_return.position = Vector3(-0.77, -0.23, 0.0)
	_return.unit_size = 1.2
	_return.volume_db = -9
	add_child(_return)
	if _sounds["return"].size() > 0:
		_return.stream = _sounds["return"][0]
	_cloth.stream = Sounds.looping("pool_roll")
	_cloth.unit_size = 1.25
	add_child(_cloth)


func roll(table: Table) -> void:
	# A single ball is a moving point source. During a break, weight the
	# position by kinetic energy so we still need just one quiet cloth loop.
	if not table.moving or not _cloth.stream:
		_cloth.stop()
		return
	var energy := 0.0
	var centre := Vector2.ZERO
	for i in 16:
		if table.live[i]:
			var weight := table.roll[i].length_squared()
			energy += weight
			centre += table.pos[i] * weight
	if energy < 0.0025:
		_cloth.stop()
		return
	centre /= energy
	var speed := sqrt(energy)
	_cloth.position = Vector3(centre.x, 0.02, centre.y)
	_cloth.volume_db = -11.0 + linear_to_db(minf(1.0, speed / 1.6))
	_cloth.pitch_scale = clampf(0.65 + speed * 0.24, 0.67, 1.35)
	if not _cloth.playing:
		_cloth.play()


func step(dt: float) -> void:
	_burst = 0
	_cooldown -= dt


func hit(kind: String, p: Vector2, speed: float) -> void:
	var loud := clampf(linear_to_db(maxf(0.012, speed / 2.0)) * 0.7, -23, 0)
	if kind == "ball":
		if opening and speed > 2.4:
			kind = "break"
			_cooldown = 0.075
		elif _cooldown > 0 or _burst >= 3:
			return
		opening = false
		_burst += 1
	elif kind == "pocket":
		loud = maxf(loud, -3.0)
		if not _return.playing and _return.stream:
			_return.play()
	elif kind == "rail":
		loud -= 2.5
	var takes: Array = _sounds[kind]
	if takes.is_empty():
		return
	var voice := _voices[_next]
	_next = (_next + 1) % _voices.size()
	voice.stream = Sounds.decoded(takes[_take % takes.size()])
	_take += 1
	voice.volume_db = loud
	voice.position = Vector3(p.x, 0.03, p.y)
	voice.pitch_scale = randf_range(0.97, 1.03) * (0.96 + 0.04 * minf(1, speed))
	voice.play()
