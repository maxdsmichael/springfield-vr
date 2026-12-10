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
class_name Sounds
extends RefCounted

# How far a sound carries (AudioStreamPlayer3D.unit_size), in metres. Within 1.5 m it is as loud as Godot's
# default made it (its +3 dB cap), then 6 dB quieter each time the distance doubles: 7 dB down across a
# room, 11 dB at 8 m. A 3D sound of your own left at Godot's default (10, which means no falloff inside a
# house) gets this too.
const REACH := 2.2
# Sounds made to be heard round the house carry further.
const CARRY := {"doorbell_ding": 6.0, "doorbell_dong": 6.0, "laundry_done": 5.0}

static var _streams := {}
static var _loops := {}
static var _takes := {}
static var _last_take := {}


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
			loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
			loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		elif loop is AudioStreamOggVorbis:
			loop.loop = true
		_loops[sound] = loop
	return _loops[sound]


static func _load(sound: String) -> AudioStream:
	for ending in ["ogg", "wav"]:
		var file := "res://sounds/%s.%s" % [sound, ending]
		if ResourceLoader.exists(file):
			return load(file)
	return null


# Every take of the sound. Numbered families start at 1 and continue without gaps.
static func takes(sound: String) -> Array[AudioStream]:
	if not _takes.has(sound):
		var found: Array[AudioStream] = []
		var pattern := "%s_%d" if _load(sound + "_1") else "%s_take%d"
		var next := _load(sound + "_1") if pattern == "%s_%d" else stream(sound)
		while next != null:
			found.append(next)
			next = _load(pattern % [sound, found.size() + 1])
		_takes[sound] = found
	return _takes[sound]


# `loud` is in decibels (0 as recorded); `pitch` 1 as recorded, 2 an octave up. Gives back the player, or
# null when there is no such sound.
static func play(sound: String, at: Vector3, loud := 0.0, pitch := 1.0, bus := &"Master") -> AudioStreamPlayer3D:
	var all := takes(sound)
	var tree := Engine.get_main_loop() as SceneTree
	if all.is_empty() or tree == null or tree.current_scene == null:
		return null
	var index := 0
	if all.size() > 1:
		var previous: int = _last_take.get(sound, -1)
		index = randi_range(0, all.size() - 1 if previous < 0 else all.size() - 2)
		if previous >= 0 and index >= previous:
			index += 1
		_last_take[sound] = index
	var player := AudioStreamPlayer3D.new()
	player.stream = all[index]
	player.bus = bus
	player.volume_db = loud
	player.pitch_scale = pitch
	player.unit_size = CARRY.get(sound, REACH)
	player.finished.connect(player.queue_free)
	tree.current_scene.add_child(player)
	player.global_position = at
	var walls := tree.get_first_node_in_group(SoundWalls.GROUP) as SoundWalls
	if walls:
		walls.place(player)
	player.play()
	return player


# One recorded note played as another, so a xylophone or a music box needs one sample:
# Sounds.note("piano_c4", key.global_position, 4) plays the piano's C4 four semitones up, an E4.
# Twelve semitones is an octave. The note is shorter as it goes higher, as a real one is.
static func note(sound: String, at: Vector3, semitones := 0.0, loud := 0.0) -> AudioStreamPlayer3D:
	return play(sound, at, loud, pow(2.0, semitones / 12.0))
