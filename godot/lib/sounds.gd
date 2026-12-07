# Short sound effects, played where they happen.
#
#   Sounds.play("toaster_ding", lever.global_position)
#
# plays sounds/toaster_ding.ogg or .wav once, at that place in the world. A name with no file is
# silent, so a behaviour can ask for a sound before anyone has made or found one: add the file and it
# is heard. Where every file came from is in sounds/README.md.
class_name Sounds
extends RefCounted

static var _streams := {}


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


# `loud` is in decibels (0 as recorded); `pitch` 1 as recorded, 2 an octave up. Gives back the player, or
# null when there is no such sound.
static func play(sound: String, at: Vector3, loud := 0.0, pitch := 1.0) -> AudioStreamPlayer3D:
	var found := stream(sound)
	var tree := Engine.get_main_loop() as SceneTree
	if found == null or tree == null or tree.current_scene == null:
		return null
	var player := AudioStreamPlayer3D.new()
	player.stream = found
	player.volume_db = loud
	player.pitch_scale = pitch
	player.finished.connect(player.queue_free)
	tree.current_scene.add_child(player)
	player.global_position = at
	player.play()
	return player


# One recorded note played as another, so a piano, a xylophone or a music box needs one sample:
# Sounds.note("note_piano", key.global_position, 4) plays the piano's C4 four semitones up, an E4.
# Twelve semitones is an octave. The note is shorter as it goes higher, as a real one is.
static func note(sound: String, at: Vector3, semitones := 0.0, loud := 0.0) -> AudioStreamPlayer3D:
	return play(sound, at, loud, pow(2.0, semitones / 12.0))
