# Short sound effects, played where they happen.
#
#   Sounds.play("toaster_ding", lever.global_position)
#
# plays sounds/toaster_ding.ogg or .wav once, at that place in the world. A name with no file is
# silent, so a behaviour can ask for a sound before anyone has made or found one: add the file and it
# is heard. Where every file came from is in sounds/README.md.
#
# A sound can have numbered takes (`toaster_ding_1`, `_2`, etc.). The bare name and `_take2`
# conventions are also supported. `play` avoids repeating the preceding take.
#
# Sounds fall off with distance, and walls, doors and floors muffle them (lib/sound_walls.gd).
#
# While the house loads, `warm` lists every file once and has them all read on worker threads, so playing
# a sound never waits for the disk. Each short Ogg is then decoded on a worker, once, into plain samples,
# and those are what plays: an Ogg sets up its decoder each time it starts, about a millisecond on a
# Quest, and a chord or a clatter starts several in one frame. They are the same sound, and say they are
# the same file.
class_name Sounds
extends RefCounted

# How far a sound carries (AudioStreamPlayer3D.unit_size), in metres. Within 1.5 m it is as loud as Godot's
# default made it (its +3 dB cap), then 6 dB quieter each time the distance doubles: 7 dB down across a
# room, 11 dB at 8 m. A 3D sound of your own left at Godot's default (10, which means no falloff inside a
# house) gets this too.
const REACH := 2.2
# Sounds made to be heard round the house carry further. A front-door knocker is heard from the back of
# the house, as the doorbell is.
const CARRY := {"doorbell_ding": 6.0, "doorbell_dong": 6.0, "laundry_done": 5.0, "door_knocker": 5.0,
		"fireball_surge": 5.0}

# Godot takes the treble from a 3D sound by how softly it plays, not by how far away it is: left alone, a quiet
# click beside your ear is as dull as one down the street. So that filter is off for every sound (clear). Walls,
# doors and floors muffle instead (lib/sound_walls.gd). Only the air is left: a far sound loses this many decibels
# at 5 kHz for each metre, and twice as many far above it. In a room you do not hear it. At 30 m it is 3 dB.
const AIR := 0.1
const GODOTS_FILTER := -24.0   # what a player has when nobody chose. One that chose its own keeps it

# An Ogg up to this long, in seconds, is decoded to samples: every one but the running water, which
# plays as a loop (looping) and starts once a stream.
const QUICK_UP_TO := 5.0
const SHORT_LOOP := 1.0   # seconds: an Ogg loop shorter than this is closed by hand (_closed)

static var _streams := {}
static var _loops := {}
static var _takes := {}
static var _last_take := {}
static var _files := {}                  # sound name -> its file, from warm's one look at res://sounds
static var _held := {}                   # file -> its stream, once read
static var _asked: Array[String] = []    # files being read, in the order they were asked for
static var _short: Array[AudioStreamOggVorbis] = []   # short Oggs read, to decode
static var _decoding := -1               # the worker decoding them
static var _decoded := {}                # what it made: an Ogg -> its samples. Looked at only once it is done
static var _quick := {}                  # the same, for play to use
static var _warmed := false
static var _warm_began := 0


# Once, as the house starts loading (SoundWalls). Safe to call again: it does nothing.
static func warm() -> void:
	if not _files.is_empty():
		return
	for f: String in ResourceLoader.list_directory("res://sounds"):   # in an exported app too, by the files' own names
		var ending := f.get_extension()
		if ending == "ogg" or (ending == "wav" and not _files.has(f.get_basename())):   # an .ogg wins over a .wav, as _load had it
			_files[f.get_basename()] = "res://sounds/" + f
	_warm_began = Time.get_ticks_msec()
	for file: String in _files.values():
		# The PC church unpacks these banks itself. Keep them in the index
		# for direct requests without reading 40 MB into the standalone house.
		if file.begins_with("res://sounds/organ_") or file.begins_with("res://sounds/drive_"):   # and only the town drives
			continue
		if ResourceLoader.load_threaded_request(file) == OK:
			_asked.append(file)


# Every frame from SoundWalls until it is all done, and with `wait` when the house goes: takes in what the
# readers have read, then has the short Oggs decoded. A worker's task must be waited for once, before the
# app quits. Most frames this does nothing.
static func finish_warming(wait := false) -> void:
	if _warmed or _files.is_empty():   # done, or not begun
		return
	while not _asked.is_empty() and (wait or ResourceLoader.load_threaded_get_status(_asked[0]) != ResourceLoader.THREAD_LOAD_IN_PROGRESS):
		var file: String = _asked.pop_front()
		var sound := ResourceLoader.load_threaded_get(file) as AudioStream
		_held[file] = sound
		if sound is AudioStreamOggVorbis and sound.get_length() <= QUICK_UP_TO:
			_short.append(sound)
	if not _asked.is_empty():
		return
	if _decoding < 0:
		var todo := _short.duplicate()
		var made := _decoded
		_decoding = WorkerThreadPool.add_task(func() -> void: _decode(todo, made))
	if wait or WorkerThreadPool.is_task_completed(_decoding):
		WorkerThreadPool.wait_for_task_completion(_decoding)
		_quick = _decoded
		_short.clear()
		_warmed = true
		print("SOUNDS %d files read and %d short Oggs decoded, %d ms after the house began" % [_held.size(), _quick.size(), Time.get_ticks_msec() - _warm_began])


# On a worker thread. It touches nothing but what it is given.
static func _decode(oggs: Array[AudioStreamOggVorbis], made: Dictionary) -> void:
	for ogg in oggs:
		var samples := _as_samples(ogg)
		if samples:
			made[ogg] = samples


# A sound (an Ogg, mostly) decoded, as the mixer would play it, into 16-bit samples at the mix rate: a WAV in memory.
static func _as_samples(sound: AudioStream) -> AudioStreamWAV:
	var rate := int(AudioServer.get_mix_rate())
	var playback := sound.instantiate_playback()
	playback.start(0.0)
	var data := playback.mix_audio(1.0, ceili(sound.get_length() * rate)).to_byte_array()   # 32-bit float, left and right
	var head := PackedByteArray()   # a WAV file's header, for float stereo at that rate
	head.resize(44)
	head.encode_u32(0, 0x46464952)    # "RIFF"
	head.encode_u32(4, 36 + data.size())
	head.encode_u32(8, 0x45564157)    # "WAVE"
	head.encode_u32(12, 0x20746d66)   # "fmt "
	head.encode_u32(16, 16)
	head.encode_u16(20, 3)            # IEEE float
	head.encode_u16(22, 2)            # two channels
	head.encode_u32(24, rate)
	head.encode_u32(28, rate * 8)
	head.encode_u16(32, 8)
	head.encode_u16(34, 32)
	head.encode_u32(36, 0x61746164)   # "data"
	head.encode_u32(40, data.size())
	# Every Ogg here is mono: its two channels are the same, and mono keeps them so at half the size.
	var wav := AudioStreamWAV.load_from_buffer(head + data, {"force/mono": true, "force/8_bit": false, "force/max_rate": false,
			"edit/trim": false, "edit/normalize": false, "edit/loop_mode": 1, "compress/mode": 0})
	if wav:
		wav.set_path_cache(sound.resource_path)   # without taking over the file in the resource cache
	return wav


# The sound by that name, or null. For a sound that loops or is stopped, give this to a player of your own.
static func stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		_streams[sound] = null
		_streams[sound] = _load(sound)
		if _streams[sound] == null:
			_streams[sound] = _load(sound + "_1")
	return _streams[sound]


# Let the mixer wrap at the sample boundary. Waiting for finished adds a frame of silence.
static func looping(sound: String) -> AudioStream:
	if not _loops.has(sound):
		var source := stream(sound)
		if source == null:
			return null
		var loop := source.duplicate() as AudioStream
		if loop is AudioStreamWAV:
			loop.loop_begin = 0
			# The mixer still plays the sample AT loop_end. One past the last it finds nothing there, and that ticks.
			loop.loop_end = roundi(loop.get_length() * loop.mix_rate) - 1
			loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		elif loop is AudioStreamOggVorbis:
			loop.loop = true
			if loop.get_length() < SHORT_LOOP:
				loop = _closed(source)
		_loops[sound] = loop
	return _loops[sound]


# A loop of a quarter of a second whose end does not meet its beginning ticks four times a second (a pool ball on
# its cloth). So its last fifth is faded over into its first, once, as it is read: what follows the end is then
# what the recording has there.
static func _closed(ogg: AudioStreamOggVorbis) -> AudioStreamWAV:
	var wav := _as_samples(ogg)
	if wav == null:
		return null
	var data := wav.data   # 16 bits, one channel
	var fade := data.size() / 10
	var length := data.size() / 2 - fade
	for i in fade:
		var part := PI / 2.0 * i / fade
		var mixed := sin(part) * data.decode_s16(i * 2) + cos(part) * data.decode_s16((length + i) * 2)
		data.encode_s16(i * 2, clampi(roundi(mixed), -32768, 32767))
	wav.data = data.slice(0, length * 2) + data.slice(0, 2)   # and the first sample once more: the mixer reads it at loop_end
	wav.loop_begin = 0
	wav.loop_end = length
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return wav


static func _load(sound: String) -> AudioStream:
	if _files.is_empty():   # not warmed (a scene with no house): ask the disk
		for ending in ["ogg", "wav"]:
			var file := "res://sounds/%s.%s" % [sound, ending]
			if ResourceLoader.exists(file):
				return load(file)
		return null
	var file: String = _files.get(sound, "")
	if file == "":
		return null
	var held: AudioStream = _held.get(file)
	return held if held else load(file)   # not taken in yet: now (if a reader has it, this waits for that and shares it)


# Every take of the sound. Numbered families start at 1 and continue without gaps.
static func takes(sound: String) -> Array[AudioStream]:
	if not _takes.has(sound):
		if sound == "pan_clang":
			# The first three are a dropped metal lid. The fourth is a
			# much larger sheet of metal and would dwarf a saucepan.
			_takes[sound] = takes("land_sheet_metal").slice(0, 3)
			return _takes[sound]
		var found: Array[AudioStream] = []
		var pattern := "%s_%d" if _load(sound + "_1") else "%s_take%d"
		var next := _load(sound + "_1") if pattern == "%s_%d" else stream(sound)
		while next != null:
			found.append(next)
			next = _load(pattern % [sound, found.size() + 1])
		_takes[sound] = found
	return _takes[sound]


# The take to give a player of your own: its decoded samples once warm() has made them (a short Ogg starts
# without decoding on the audio thread), or the take itself until then.
static func decoded(take: AudioStream) -> AudioStream:
	return _quick.get(take, take)


# `loud` is in decibels (0 as recorded); `pitch` 1 as recorded, 2 an octave up. Gives back the player, or
# null when there is no such sound. At arm's length everything from -8 up is equally loud (the +3 dB cap), so
# a small click that must stay small asks for -14 or less.
static func play(sound: String, at: Vector3, loud := 0.0, pitch := 1.0, bus := &"Master") -> AudioStreamPlayer3D:
	var all := takes(sound)
	if all.is_empty():
		return null
	var index := 0
	if all.size() > 1:
		var previous: int = _last_take.get(sound, -1)
		index = randi_range(0, all.size() - 1 if previous < 0 else all.size() - 2)
		if previous >= 0 and index >= previous:
			index += 1
		_last_take[sound] = index
	return play_stream(decoded(all[index]), at, loud, pitch, bus, CARRY.get(sound, REACH))


# One take, already chosen, played once at a point. To hear the take `play` chose from a second place
# as well (a knock on both faces of a door), give it that player's stream and reach.
static func play_stream(sound: AudioStream, at: Vector3, loud := 0.0, pitch := 1.0, bus := &"Master", reach := REACH) -> AudioStreamPlayer3D:
	var tree := Engine.get_main_loop() as SceneTree
	if sound == null or tree == null or tree.current_scene == null:
		return null
	var player := AudioStreamPlayer3D.new()
	player.stream = sound
	player.bus = bus
	player.volume_db = loud
	player.pitch_scale = pitch
	player.unit_size = reach
	player.finished.connect(player.queue_free)
	tree.current_scene.add_child(player)
	player.global_position = at
	var camera := player.get_viewport().get_camera_3d()
	clear(player, at.distance_to(camera.global_position) if camera else 0.0)
	var walls := tree.get_first_node_in_group(SoundWalls.GROUP) as SoundWalls
	if walls:
		walls.place(player)
	player.play()
	return player


# A player keeps its treble however softly it plays. `metres` is how far off you are as it starts, for the air.
# SoundWalls does this for every player that a script made itself.
static func clear(player: AudioStreamPlayer3D, metres := 0.0) -> void:
	if is_equal_approx(player.attenuation_filter_db, GODOTS_FILTER):
		player.attenuation_filter_db = -minf(AIR * metres, 12.0)


# One recorded note played as another, so a xylophone or a music box needs one sample:
# Sounds.note("piano_c4", key.global_position, 4) plays the piano's C4 four semitones up, an E4.
# Twelve semitones is an octave. The note is shorter as it goes higher, as a real one is.
static func note(sound: String, at: Vector3, semitones := 0.0, loud := 0.0) -> AudioStreamPlayer3D:
	return play(sound, at, loud, pow(2.0, semitones / 12.0))
