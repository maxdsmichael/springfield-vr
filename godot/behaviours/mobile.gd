# Behaviour "mobile": the baby's mobile over the crib plays a music-box tune while it turns.
#
# How it feels: give the mobile a push, or take it and turn it round, and a lullaby plays on a music
# box's tines, note by note. Like a real music box, the tune goes as fast as the mobile turns: a gentle
# push plays it slowly, a hard spin rattles through it, and as the mobile slows down the tune slows with
# it and stops where it stops. Spin it again and it carries on from there. "Tidy the room" starts it
# again from the beginning.
#
# With your own episodes, somebody sings to the baby after a good long tune (clips/maggies-room/lullaby,
# docs/audio-and-clips.md): when the mobile has come to rest, so that they never sing over it. Turn it again
# and you hear the music box.
#
# What the spec gives the prop (rooms/maggies-room/spec.json):
#   - "moving mobile": the part that turns, with a "spin" about an upright line. The shared Spin does
#     the turning; this only listens to it.
#
# The tune is Brahms' Lullaby (1868, long out of copyright), played on note_music_box, a real music box's C6.
# It does no work while the mobile is still: it wakes when the Spin says `spun` and sleeps at `stopped`.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
const BEAT := TAU / 6.0   # radians the mobile turns for each beat of the tune: six beats a turn
const LOUD := -14.0       # decibels: a music box is quiet
const GOOD_SPIN := 1.5 * TAU   # radians it must have turned for somebody to sing: nine beats of the tune
const AFTER := 1.4        # seconds from its rest to the first word: the last note rings out
const REST := 90.0        # seconds of quiet after a song
const SOFTLY := -3.0      # decibels: a baby sleeps here
# The tune: each note is [semitones above C6, beats it lasts]. C6 is the recorded music box's own note.
const TUNE := [
	[4, 0.5], [4, 0.5], [7, 1.5], [4, 0.5], [4, 1.0], [7, 2.0], [4, 0.5], [7, 0.5],
	[12, 1.0], [11, 1.5], [9, 0.5], [9, 1.0], [7, 1.0], [2, 0.5], [4, 0.5],
	[5, 1.0], [2, 1.0], [2, 0.5], [4, 0.5], [5, 2.0], [2, 0.5], [5, 0.5],
	[11, 0.5], [9, 0.5], [7, 1.0], [11, 1.0], [12, 2.0], [0, 0.5], [0, 0.5],
	[12, 2.0], [9, 0.5], [5, 0.5], [7, 2.0], [4, 0.5], [0, 0.5], [5, 1.0], [7, 1.0], [9, 1.0], [7, 2.0], [0, 0.5], [0, 0.5],
	[12, 2.0], [9, 0.5], [5, 0.5], [7, 2.0], [4, 0.5], [0, 0.5], [5, 0.5], [4, 0.5], [2, 1.0], [4, 1.0], [0, 3.0],
]

var spin: Spin
var played := 0        # notes played since the room was built: for the room's test
var last_note := -1    # the last note's semitones above C6, or -1
var _at := 0           # the next note in the tune
var _beats := 0.0      # beats turned since the note at _at began
var _sounded := false  # whether the note at _at has sounded yet
var _was := 0.0        # the mobile's angle last frame
var voice: ShowVoice
var _turned := 0.0     # radians it has turned since it last hung still


func setup(prop: Node3D, _main: Node) -> void:
	spin = prop.find_child("moving mobile", true, false).find_children("*", "Spin", false, false)[0]
	voice = ShowVoice.on(spin.part, "maggies-room/lullaby", (spin.part as MeshInstance3D).get_aabb().get_center())
	voice.pause = REST
	voice.player.process_mode = Node.PROCESS_MODE_ALWAYS   # walk away and it is said to its end
	voice.loud = SOFTLY
	voice.player.max_db = SOFTLY
	spin.spun.connect(func(_speed):
		voice.stop()
		_was = spin.angle()
		set_process(true))
	spin.taken.connect(func(_hand):
		voice.stop()
		_was = spin.angle()
		set_process(true))
	spin.stopped.connect(func():
		if _turned > GOOD_SPIN:
			voice.say(AFTER)
		_turned = 0.0
		if spin.holder == null:
			set_process(false))
	spin.released.connect(func(_hand):
		if spin.speed() == 0.0:
			set_process(false))
	set_process(false)


# The tune moves on by however far the mobile turned this frame, either way round, as a music box's
# drum does when it is wound. A note sounds when its beat comes up.
func _process(_dt: float) -> void:
	var now := spin.angle()
	_turned += absf(now - _was)
	_beats += absf(now - _was) / BEAT
	_was = now
	if _beats >= TUNE[_at][1]:   # on to the next note
		_beats = minf(_beats - TUNE[_at][1], 0.5)   # spun very fast, it skips ahead no more than a note a frame
		_at = (_at + 1) % TUNE.size()
		_sounded = false
	if not _sounded and _beats > 0.02:
		_sounded = true
		_play()


func _play() -> void:
	last_note = TUNE[_at][0]
	played += 1
	Sounds.note("note_music_box", spin.part.global_position, last_note, LOUD)


func tidy() -> void:
	_at = 0
	_beats = 0.0
	_sounded = false
	played = 0
	last_note = -1
	_turned = 0.0
	voice.tidy()   # the spin has been stopped just before this
	set_process(false)
