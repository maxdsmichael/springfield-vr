# Short sound effects, played where they happen.
#
#   Sounds.play("toaster_ding", lever.global_position)
#
# plays sounds/toaster_ding.ogg or .wav once, at that place in the world. A name with no file is
# silent, so a behaviour can ask for a sound before anyone has made or found one: add the file and it
# is heard. Where every file came from is in sounds/README.md.
#
# A sound can have more than one take: toaster_ding, then toaster_ding_take2, toaster_ding_take3 and so
# on. `play` picks one at random each time, so a door shut ten times doesn't make the same noise ten
# times. `stream` always gives the first.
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
static var _takes := {}


# The sound by that name, or null. For a sound that loops or is stopped, give this to a player of your own.
static func stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		_streams[sound] = null
		for ending in ["ogg", "wav"]:
			var file := "res://sounds/%s.%s" % [sound, ending]
			if ResourceLoader.exists(file):
				_streams[sound] = load(file)
				break
	return _streams[sound]


# Every take of the sound: the first, then <name>_take2, _take3 ... for as long as they go on.
static func takes(sound: String) -> Array[AudioStream]:
	if not _takes.has(sound):
		var found: Array[AudioStream] = []
		var next := stream(sound)
		while next != null:
			found.append(next)
			next = stream("%s_take%d" % [sound, found.size() + 1])
		_takes[sound] = found
	return _takes[sound]


# `loud` is in decibels (0 as recorded); `pitch` 1 as recorded, 2 an octave up. Gives back the player, or
# null when there is no such sound.
static func play(sound: String, at: Vector3, loud := 0.0, pitch := 1.0) -> AudioStreamPlayer3D:
	var all := takes(sound)
	var found: AudioStream = all.pick_random() if not all.is_empty() else null
	var tree := Engine.get_main_loop() as SceneTree
	if found == null or tree == null or tree.current_scene == null:
		return null
	var player := AudioStreamPlayer3D.new()
	player.stream = found
	player.volume_db = loud
	player.pitch_scale = pitch
	player.unit_size = CARRY.get(sound, REACH)
	player.finished.connect(player.queue_free)
	tree.current_scene.add_child(player)
	player.global_position = at
	player.play()
	return player


# One recorded note played as another, so a xylophone or a music box needs one sample:
# Sounds.note("piano_c4", key.global_position, 4) plays the piano's C4 four semitones up, an E4.
# Twelve semitones is an octave. The note is shorter as it goes higher, as a real one is.
static func note(sound: String, at: Vector3, semitones := 0.0, loud := 0.0) -> AudioStreamPlayer3D:
	return play(sound, at, loud, pow(2.0, semitones / 12.0))
