# A roll has its own fingers. Its release takes one owner off a key, never the player's hand.
# Recorded performances move the very same keys silently. The recording is the clock in that mode.
extends RefCounted

const Book := preload("res://lib/songbook.gd")
const SIZE := Vector2(0.139, 0.163)
const VOICES := 16
const ACTIONS := ["previous", "play", "stop", "first", "second", "next"]
var book := Book.new()
var active := false
var paused := false
var duet := false
var elapsed := 0.0
var buttons: TouchPoints
var _piano: Node
var _music: Carried
var _cursor := 0
var _held := {}  # channel and pitch -> key index
var _keys := PackedInt32Array()
var _speaker: AudioStreamPlayer3D
var _seats: Array[AudioStreamPlayer3D] = []
var _soundboard: Vector3
var _samples: Array[AudioStream] = []
var _pitch := PackedFloat32Array()
var _voices: Array[AudioStreamPlayer3D] = []
var _voice_key := PackedInt32Array()
var _next_voice := 0
var _latency := 0.0


func setup(piano: Node) -> bool:
	if not piano._leaf or not book.load_library():
		return false
	_piano = piano
	_music = piano._folio.get_meta("carried")
	_music.taken.connect(func(_hand): stop())
	# Each leaf leans with the rack and tips a little forward at the fore edge.
	for side in 2:
		var sign_z := 1.0 if side == 0 else -1.0
		var across := Vector3(-0.08177 * sign_z, 0, -1).normalized()
		var up := Vector3(-0.15283, 1, 0).normalized()
		var face := Basis(across, up, across.cross(up).normalized())
		var center := Vector3(0.00655, 0.0875, 0.0768 * sign_z)
		var local := Transform3D(face, center)
		if side == 0:
			local = piano._leaf_rest.affine_inverse() * local
		book.leaf(piano._leaf if side == 0 else piano._folio, local, SIZE)
	var points := {}
	for i in ACTIONS.size():
		points[ACTIONS[i]] = book.leaves[i / 3].to_global(Vector3((i % 3 - 1) * 0.044, -0.070, 0.004))
	for i in 2:
		points["back" if i == 0 else "ahead"] = book.leaves[i].to_global(Vector3(-0.056 if i == 0 else 0.056, 0.069, 0.004))
	buttons = TouchPoints.new(points, 0.022)
	_keys.resize(109)
	for k in piano.midi.size():
		var note: int = piano.midi[k]
		_keys[note] = k
		var sample: Array = piano.sample_for(note)
		_samples.append(Sounds.stream(sample[0]))
		_pitch.append(pow(2.0, float(sample[1]) / 12.0))
	_speaker = _player()
	_speaker.finished.connect(stop)
	_soundboard = piano.prop.to_local(piano._centre + piano._frame.basis * Vector3(0, 0.20, -0.27))
	for tune in book.tunes:
		if not tune.singers.is_empty():
			_place_singers()
			break
	_voice_key.resize(VOICES)
	_voice_key.fill(-1)
	for i in VOICES:
		_voices.append(_player())
	duet = book.current.recording != null
	return true


func _player() -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.unit_size = 3.0
	player.max_db = 0.0
	player.bus = _piano._room()
	player.position = _piano.prop.to_local(_piano._centre)
	_piano.prop.add_child(player)
	return player


# In the keyboard frame X runs along the keys and Z points out towards the player.
# These emitters belong to the loose bench, so moving it carries the harmony with it.
func _place_singers() -> void:
	var bench := _piano.prop.get_parent().find_child("piano bench", true, false) as MeshInstance3D
	var frame: Basis = _piano._frame.basis
	var mouths: Vector3 = _piano._centre + frame * Vector3(0, 0.48, 0.36)
	if bench and bench.mesh:
		var box := bench.mesh.get_aabb()
		mouths = bench.to_global(box.get_center()) + frame.y * (box.size.y * bench.global_basis.y.length() * 0.5 + 0.76)
	for side: float in [-1.0, 1.0]:
		var player := _player()
		if bench:
			player.reparent(bench, false)
		player.global_position = mouths + frame.x * (side * 0.235)
		# Voices do not pass through the muffled cabinet EQ.
		player.bus = &"Master"
		player.volume_db = -3.5
		_seats.append(player)


func on_desk() -> bool:
	return _music.body.freeze and _music.holder == null and _piano.lid_open()


func poll() -> void:
	if not on_desk() or _piano._leaf_angle > 0.14 or _piano._leaf_grip.holder:
		return
	for action: String in buttons.poll(_piano.app.hands):
		command(action)


func shortcut(key: Key) -> bool:
	if not on_desk() or _piano._leaf_angle > 0.14 or _piano._leaf_grip.holder:
		return false
	match key:
		KEY_PAGEUP: command("previous")
		KEY_PAGEDOWN: command("next")
		KEY_ENTER, KEY_KP_ENTER: command("play")
		KEY_BACKSPACE: command("stop")
		KEY_COMMA: command("first")
		KEY_PERIOD: command("second")
		_: return false
	return true


func command(action: String) -> void:
	match action:
		"play":
			toggle()
		"stop":
			stop()
		"previous", "next":
			stop()
			book.choose(-1 if action == "previous" else 1)
			duet = book.current.recording != null
		"first", "second":
			if book.current.recording and not book.current.score.events.is_empty():
				_mode(action == "first")
			else:
				_turn(-1 if action == "first" else 1)
		"back", "ahead":
			_turn(-1 if action == "back" else 1)


func _turn(delta: int) -> void:
	var target := book.spread + delta
	if target >= 0 and target * 2 < book.current.pages.size():
		stop()
		book.show_spread(target)


# Keep the same beat and the same fingers when listening back to a chord in the other take.
func _mode(recorded: bool) -> void:
	if not active:
		duet = recorded
		toggle()
		return
	if paused:
		toggle()
	if duet == recorded:
		return
	duet = recorded
	if duet:
		for voice in _voices:
			voice.stop()
		_voice_key.fill(-1)
		_recording()
	else:
		_stop_recording()
		for k: int in _held.values():
			_strike(k, 72)


func _recording() -> void:
	_latency = AudioServer.get_output_latency()
	var singers := book.current.singers
	_speaker.position = _soundboard if not singers.is_empty() else _piano.prop.to_local(_piano._centre)
	_speaker.volume_db = 2.0 if not singers.is_empty() else 0.0
	_speaker.stream = book.current.recording
	# Start on the same physics frame. The case is the sole transport clock.
	for i in singers.size():
		_seats[i].stream = singers[i]
		_seats[i].play(elapsed)
	_speaker.play(elapsed)


func _stop_recording() -> void:
	_speaker.stop()
	for seat in _seats:
		seat.stop()


func toggle() -> void:
	if not on_desk():
		return
	if active:
		paused = not paused
		# A 3D player can still be waiting for its first physics tick. Pausing
		# that pending start has no effect. Cancel it and restart all parts together.
		if duet:
			if paused:
				_stop_recording()
			else:
				_recording()
		for voice in _voices:
			voice.stream_paused = paused
		for k: int in _held.values():
			_finger(k, not paused)
		return
	active = true
	paused = false
	var ms := book.start_ms()
	elapsed = ms * 0.001
	var events := book.current.score.events
	_cursor = 0
	while _cursor < events.size() and events[_cursor].x < ms:
		_cursor += 1
	if duet:
		_recording()
	_advance(ms)


func stop() -> void:
	if not paused:
		for k: int in _held.values():
			_finger(k, false)
	_held.clear()
	for voice in _voices:
		voice.stream_paused = false
		voice.stop()
	_voice_key.fill(-1)
	_stop_recording()
	active = false
	paused = false
	elapsed = 0.0
	book.show_spread(0)


func tick(dt: float) -> void:
	if not on_desk():
		stop()
		return
	if paused:
		return
	if duet:
		# Audio advances in blocks. Never go backwards at a mixer boundary.
		var stamp := _speaker.get_playback_position() + AudioServer.get_time_since_last_mix()
		elapsed = maxf(elapsed, stamp - _latency)
	else:
		elapsed += dt
		for i in VOICES:
			var k := _voice_key[i]
			if k != -1 and _piano.down[k] == 0:
				var voice := _voices[i]
				voice.volume_db -= dt * 150.0
				if voice.volume_db < -48.0:
					voice.stop()
					_voice_key[i] = -1
	_advance(roundi(elapsed * 1000.0))


func _advance(ms: int) -> void:
	var events := book.current.score.events
	while _cursor < events.size() and events[_cursor].x <= ms:
		var e := events[_cursor]
		_cursor += 1
		var id := (e.y & 15) * 128 + e.z
		var k := _keys[e.z]
		if _held.has(id):
			_finger(k, false)
			_held.erase(id)
		if e.y >> 4 == 9 and e.w > 0:
			_held[id] = k
			_finger(k, true)
			if not duet:
				_strike(k, e.w)
	book.follow(ms)
	if not duet and _cursor == events.size():
		stop()


func _finger(k: int, press: bool) -> void:
	if press:
		_piano.down[k] += 1
		if _piano.down[k] == 1:
			_piano._show_key(k, true)
	else:
		_piano._let_go(k)


func _strike(k: int, velocity: int) -> void:
	var slot := _voice_key.find(k)
	if slot < 0:
		slot = _voice_key.find(-1)
	if slot < 0:
		slot = _next_voice
		_next_voice = (_next_voice + 1) % VOICES
	var player := _voices[slot]
	_voice_key[slot] = k
	player.stream = _samples[k]
	player.pitch_scale = _pitch[k]
	player.volume_db = lerpf(-20.0, -1.5, velocity / 127.0)
	player.global_position = _piano.key_top(k)
	player.play()
