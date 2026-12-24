# A pallet opened by two different keyboards still only feeds one pipe.
# Keep the sounding set across changes of registration, including changes
# made in the middle of a chord. The pipes all speak at their own volume.
extends Node3D

signal pressure_changed(value: float)

const Loops = preload("res://town/organ/loops.gd")
const BANKS := ["diapason", "chorus", "wood", "flute", "plenum", "bass", "bombarde"]
const STEP := [3, 3, 2, 2, 2, 3, 3]
const LEVEL := [-10., -12., -10., -14., -13., -9., -11.]
const CHEST := [0, 0, 1, 1, 1, 2, 2]
const BUS := &"Church organ"
const SWELL_BUS := &"Swell box"
const BODY := 96000
const FRAMES := BODY + 40000
const FADE := .048
# Four speaking stops on each division. The octave and mutation stops
# borrow pipes. The two full manual registrations are recorded ensembles.
const BANK := [0, 1, 0, 0, 2, 3, 4, 3, 5, 6, 5, 0]
const TRANSPOSE := [0, 0, 12, 19, 0, 0, 0, 12, 0, 0, -12, 0]
const SW_GT := 12
const GT_PED := 13
const SW_PED := 14
const TREM := 15

class Pipe:
	var player: AudioStreamPlaybackPolyphonic
	var id: int
	var pitch: float
	var db: float
	var tail: AudioStreamWAV
	var remaining := FADE

var bodies := []
var releases := []
var clicks: Array[AudioStreamWAV] = []
var held := {}
var speaking := {}
var stops := 0
var expression := .85
var blower := true
var mains := true
var pressure := 1.
var _air := AudioStreamPlayer3D.new()
var _chests: Array[AudioStreamPlayer3D] = []
var _tails: Array[AudioStreamPlayer3D] = []
var _filter: AudioEffectLowPassFilter
var _fading: Array[Pipe] = []
var _phase := 0.
var _next_click := 0
var _listening := false


func _ready() -> void:
	set_process(false)
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, BUS)
		var limit := AudioEffectHardLimiter.new()
		limit.ceiling_db = -4.
		AudioServer.add_bus_effect(index, limit)
	var swell_index := AudioServer.get_bus_index(SWELL_BUS)
	if swell_index < 0:
		AudioServer.add_bus()
		swell_index = AudioServer.bus_count-1
		AudioServer.set_bus_name(swell_index, SWELL_BUS)
		AudioServer.set_bus_send(swell_index, BUS)
		AudioServer.add_bus_effect(swell_index, AudioEffectLowPassFilter.new())
	_filter = AudioServer.get_bus_effect(swell_index,0)
	for bank in BANKS.size():
		_unpack(bank)
	var action := _load_pcm("stops")
	var data := action.data
	for i in 4:
		clicks.append(_cut(action, data, i * 16000, 16000))
	# Great, Swell, Pedal and the stop action have separate locations.
	for point: Vector3 in [Vector3(-.66,1.88,-.92), Vector3(.65,2.24,-.92),
			Vector3(0,1.19,-1.12), Vector3(0,.91,-.12)]:
		var index := _chests.size()
		_chests.append(_voices(point,index,8 if index == 3 else 96))
		# A rapid run can leave dozens of overlapping room decays. Keep
		# them off the pallets so they never crowd out a fresh attack.
		if index < 3:
			_tails.append(_voices(point,index,64))
	var motor := _load_pcm("blower")
	motor.loop_begin = 32000
	motor.loop_end = motor.data.size() / 2 - 1   # as Sounds.looping has it, or it ticks once a round
	motor.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_air.stream = motor
	_air.volume_db = -38.
	_mount(_air, Vector3(0,.37,-1.1))


func _voices(point: Vector3, chest: int, count: int) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	var voices := AudioStreamPolyphonic.new()
	voices.polyphony = count
	player.stream = voices
	_mount(player, point)
	if chest == 1:
		player.bus = SWELL_BUS
	return player


func _mount(player: AudioStreamPlayer3D, point: Vector3) -> void:
	player.position = point
	player.unit_size = 3.0
	player.max_db = 0.
	player.max_distance = 38.
	player.bus = BUS
	add_child(player)


func _load_pcm(bank: String) -> AudioStreamWAV:
	var wav := load("res://sounds/organ_" + bank + ".wav") as AudioStreamWAV
	assert(wav.format == AudioStreamWAV.FORMAT_16_BITS and wav.mix_rate == 32000 and not wav.stereo)
	return wav


# Split at boot. AudioStreamWAV stores its loop points on the resource,
# so every simultaneous note needs its own region of the recorded bank.
func _cut(source: AudioStreamWAV, pcm: PackedByteArray, first: int, count: int) -> AudioStreamWAV:
	var clip := source.duplicate() as AudioStreamWAV
	clip.data = pcm.slice(first * 2, (first + count) * 2)
	return clip


func _unpack(bank: int) -> void:
	var source := _load_pcm(BANKS[bank])
	var pcm := source.data
	assert(pcm.size() == Loops.END[bank].size() * FRAMES * 2)
	var template := source.duplicate() as AudioStreamWAV
	template.data = PackedByteArray()
	var starts: Array[AudioStreamWAV] = []
	var tails: Array[AudioStreamWAV] = []
	for i in Loops.END[bank].size():
		var body := _cut(template, pcm, i * FRAMES, BODY)
		body.loop_mode = AudioStreamWAV.LOOP_FORWARD
		body.loop_begin = 32000
		body.loop_end = Loops.END[bank][i]
		starts.append(body)
		tails.append(_cut(template, pcm, i * FRAMES + BODY, FRAMES - BODY))
	bodies.append(starts)
	releases.append(tails)


func listen(on: bool) -> void:
	if on == _listening:
		return
	_listening = on
	for player: AudioStreamPlayer3D in _chests + _tails:
		if on:
			player.play()
		else:
			player.stop()
	if not on:
		held.clear()
		speaking.clear()
		_fading.clear()
	_motor()


func click() -> void:
	if _listening:
		var action := _chests[3].get_stream_playback() as AudioStreamPlaybackPolyphonic
		start_sample(action, clicks[_next_click], -19.)
		_next_click = (_next_click + 1) % clicks.size()


# All three kinds of sample start at offset zero. Apply the tuning on
# the first audio block, even with steady wind and inactive expression.
func start_sample(player: AudioStreamPlaybackPolyphonic, take: AudioStreamWAV, db: float, ratio := 1.) -> int:
	return player.play_stream(take, 0., db, ratio)


func supply(powered: bool, switched: bool) -> void:
	mains = powered
	blower = switched
	_motor()


func _motor() -> void:
	var run := mains and blower
	if _listening and run and not _air.playing:
		_air.play()
	elif not (_listening and run):
		_air.stop()
	_wake()


func key(division: int, note: int, down: bool) -> void:
	var id := division * 128 + note
	if down:
		held[id] = true
	else:
		held.erase(id)
	_score()


func register(mask: int) -> void:
	stops = mask
	_score()
	_shutters()


func swell(amount: float) -> void:
	expression = clampf(amount, 0., 1.)
	# The closed wooden shutters take the brilliance off the Swell,
	# including pipes coupled to the Great and their dying sound.
	_filter.cutoff_hz = 1150. * pow(13., expression)
	_shutters()


func _route(wanted: Dictionary, division: int, note: int) -> void:
	for i in range(division * 4, division * 4 + 4):
		if stops & (1 << i):
			var pitch: int = note + TRANSPOSE[i]
			# Fold the top octave of the borrowed high ranks like a mixture.
			while pitch > 100:
				pitch -= 12
			wanted[BANK[i] * 128 + pitch] = true


func _score() -> void:
	var wanted := {}
	if _listening and pressure > .12:
		for id: int in held:
			var division := id / 128
			var note := id % 128
			_route(wanted, division, note)
			if division == 2 and stops & (1 << GT_PED):
				_route(wanted, 0, note)
			if (division == 0 and stops & (1 << SW_GT)) or (division == 2 and stops & (1 << SW_PED)):
				_route(wanted, 1, note)
	for id: int in speaking.keys():
		if not wanted.has(id):
			var pipe: Pipe = speaking[id]
			speaking.erase(id)
			pipe.db += _gain(id)
			_fading.append(pipe)
			if pressure > .12:
				var tails := _tails[CHEST[id/128]].get_stream_playback() as AudioStreamPlaybackPolyphonic
				start_sample(tails, pipe.tail, pipe.db, pipe.pitch * _tuning(id))
	for id: int in wanted:
		if not speaking.has(id):
			_speak(id)
	_wake()


func _speak(id: int) -> void:
	var bank := id / 128
	var step: int = STEP[bank]
	var delta := id % 128 - 36
	var i := clampi(roundi(float(delta) / step), 0, bodies[bank].size() - 1)
	var pipe := Pipe.new()
	pipe.player = _chests[CHEST[bank]].get_stream_playback()
	pipe.tail = releases[bank][i]
	pipe.pitch = pow(2., (delta - i * step) / 12.)
	pipe.db = LEVEL[bank]
	pipe.id = start_sample(pipe.player, bodies[bank][i], pipe.db + _gain(id), pipe.pitch * _tuning(id))
	if pipe.id >= 0:
		speaking[id] = pipe


func _gain(id: int) -> float:
	var db := linear_to_db(maxf(.001, pressure * pressure))
	if CHEST[id / 128] == 1:
		db += (expression - 1.) * 24.
		if stops & (1 << TREM):
			db += 1.8 * sin(_phase)
	return db


func _tuning(id: int) -> float:
	var ratio := 1. - .075 * (1. - pressure)
	if CHEST[id / 128] == 1 and stops & (1 << TREM):
		ratio *= 1. + .0035 * sin(_phase)
	return ratio


func _shutters() -> void:
	for id: int in speaking:
		var pipe: Pipe = speaking[id]
		pipe.player.set_stream_volume(pipe.id, pipe.db + _gain(id))
		pipe.player.set_stream_pitch_scale(pipe.id, pipe.pitch * _tuning(id))


func _wake() -> void:
	set_process(not _fading.is_empty() or pressure != float(mains and blower)
			or (not speaking.is_empty() and stops & (1 << TREM)))


func _process(dt: float) -> void:
	var target := float(mains and blower)
	if pressure != target:
		var old := pressure
		pressure = move_toward(pressure, target, dt * (.74 if target > 0. else .51))
		pressure_changed.emit(pressure)
		if (old > .12) != (pressure > .12):
			_score()
	_phase = fmod(_phase + dt * 5.6 * TAU, TAU)
	if not speaking.is_empty():
		_shutters()
	for i in range(_fading.size() - 1, -1, -1):
		var pipe := _fading[i]
		pipe.remaining -= dt
		if pipe.remaining <= 0.:
			pipe.player.stop_stream(pipe.id)
			_fading.remove_at(i)
		else:
			pipe.player.set_stream_volume(pipe.id, pipe.db + linear_to_db(pipe.remaining / FADE))
	_wake()
