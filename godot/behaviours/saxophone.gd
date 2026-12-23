# Behaviour "saxophone": Lisa's saxophone, which plays when you blow it. The saxophone itself is a loose
# thing from the spec (a grabbable prop); this adds the playing.
#
# How it feels: pick it up and lift it to your mouth, mouthpiece first. Pull the trigger and it plays from
# its bell, with a small buzz in the hand. A hand that holds it by the trigger alone plays it as soon as it
# is at the mouth.
#
# With your own episodes, it plays Lisa's solos from the show's opening (rooms/lisas-room/clips.json, cut
# by `python tools/media.py clips`): each new blow plays the next solo, faded in on its first note. Let go
# of the trigger, take it from your mouth, or reach the solo's end, and it fades away. Only one solo plays
# at a time: a new blow hurries the last one out first. The horns of the school and of the music shop start with
# the clips of their own rooms, and then play Lisa's too.
#
# Without them (a fresh install, the desktop) it plays one recorded note as a short blues line, a note
# every half second while the trigger is kept pulled; letting go stops the note, and each new pull starts
# the next note of the line, so you can play it in your own time.
#
# The trigger is read by the Grabber (HandGrabber.pulling_trigger), never here. It does nothing while
# nobody holds it: it only watches while it is in a hand.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
const LISAS := "lisas-room"
# Where the mouthpiece's tip and the middle of the bell are, in the prop's own frame (metres, Godot axes:
# y up, z south). Measured from models/saxophone.glb at the 0.715 m Lisa's room gives it.
const MOUTHPIECE := Vector3(0, 0.686, 0.171)
const BELL := Vector3(0, 0.376, -0.081)
const MOUTH := Vector3(0.0, -0.09, -0.07)   # your mouth, from the middle of your head (forward is -z)
const AT_MOUTH := 0.13                     # metres: the mouthpiece this near your mouth is in it
const NOTE_TIME := 0.5                     # seconds each note of the line lasts while you keep blowing
const FADE := 0.08                         # seconds a stopped note takes to die away
# The line, in semitones from the recorded note (sax_note, an alto sax's C4): a little blues lick, up and back down.
const LINE := [0, 3, 5, 6, 7, 10, 7, 5, 6, 5, 3, 0, -2, 0]
# The solos. Each clip starts a tenth of a second before its first note, so the fade in is done by then.
const SOLO_LOUD := 0.5                     # the show's mix, the band and all, sits behind the sax (-6 dB)
const SOLO_IN := 0.06                      # seconds to fade a solo in
const SOLO_OUT := 0.4                      # ...and out, when you stop or it ends
const SOLO_HURRY := 0.06                   # a solo still fading when you blow again goes this quickly
const SILENT := 0.001                      # -60 dB: where fades start and end (0 would be minus infinity)

var app: Node
var prop: Node3D
var sax: Carried
var playing: AudioStreamPlayer3D           # the note sounding now, or null
var notes_played := 0                      # how many notes since the room was built, for tests
var solos: Array[AudioStream] = []         # the solos, from your own episodes; empty without them
var solo: AudioStreamPlayer3D              # plays them, from the bell; made only when there are solos
var solos_played := 0                      # for tests
var _next := 0                             # the next note of the line
var _next_solo := 0                        # the next solo
var _held_for := 0.0                       # seconds the note sounding now has lasted
var _blowing := false                      # it was being played last frame
var _ending := true                        # the solo playing now is fading, or there is none
var _fade: Tween
var _reading: Array[Media.Ahead] = []      # the solos, read on worker threads while the house loads


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	sax = prop.get_meta("carried")
	sax.taken.connect(func(_hand): set_process(true))
	sax.released.connect(func(_hand):
		_stop()
		_blowing = false
		set_process(false))
	set_process(false)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/records.gd").sax_stand(prop, self, app.house)
	for path in solo_files():
		_reading.append(Media.Ahead.new(path))


# The solos of its own room, then Lisa's. `find` is another one only in a test, which has no episodes.
func solo_files(find: Callable = ShowVoice.find) -> Array[String]:
	var room: Node = get_meta("room") if has_meta("room") else null
	var own := String(room.name) if room else LISAS
	var files: Array[String] = []
	for owner_room: String in [own] if own == LISAS else [own, LISAS]:
		files.append_array(find.call(owner_room + "/sax").values())
	return files


# Where the mouthpiece is now, in the world.
func mouthpiece() -> Vector3:
	return prop.global_transform * MOUTHPIECE


# Whether the mouthpiece is at the player's mouth.
func at_mouth() -> bool:
	var head: Node3D = app.head
	return head != null and mouthpiece().distance_to(head.global_transform * MOUTH) < AT_MOUTH


func _process(dt: float) -> void:
	var hand: XRController3D = sax.holder
	var blowing: bool = hand != null and at_mouth() and app.grabber.pulling_trigger(hand)
	if not blowing:
		if _blowing:
			_stop()
		_blowing = false
		return
	if _has_solos():
		if not _blowing:   # a new breath: the next solo
			_solo(hand)
		elif not _ending and solo.get_playback_position() >= solo.stream.get_length() - SOLO_OUT:
			_solo_out(SOLO_OUT)   # its end, faded rather than cut
		_blowing = true
		return
	_held_for += dt
	if not _blowing or _held_for >= NOTE_TIME:   # a new breath, or the next note of the line
		_blow(hand)
	_blowing = true


func _blow(hand: XRController3D) -> void:
	_stop()
	playing = Sounds.note("sax_note", prop.global_transform * BELL, LINE[_next])
	_next = (_next + 1) % LINE.size()
	_held_for = 0.0
	notes_played += 1
	Hands.buzz(hand, 0.12, 0.08)


# The note dies away quickly rather than cutting off with a click; a solo fades out.
func _stop() -> void:
	if playing and is_instance_valid(playing):
		var fading := playing
		var tween := fading.create_tween()
		tween.tween_property(fading, "volume_db", -40.0, FADE)
		tween.tween_callback(fading.queue_free)
	playing = null
	_held_for = 0.0
	if solo and not _ending:
		_solo_out(SOLO_OUT)


# The solos read while the house loaded are taken in, once (each reader long since done, so nothing waits).
func _has_solos() -> bool:
	if not _reading.is_empty():
		for ahead in _reading:
			var stream := ahead.take()
			if stream:
				solos.append(stream)
		_reading.clear()
	if solo == null and not solos.is_empty():
		solo = AudioStreamPlayer3D.new()
		solo.unit_size = Sounds.REACH
		prop.add_child(solo)
		solo.position = BELL
	return not solos.is_empty()


# The next solo, faded in. One still sounding is faded out quickly first, so two never play together.
func _solo(hand: XRController3D) -> void:
	ShowVoice.hush(prop.global_position)
	_ending = true
	var tween := _new_fade()
	if solo.playing:
		tween.tween_property(solo, "volume_linear", SILENT, SOLO_HURRY)
	tween.tween_callback(_solo_begin)
	tween.tween_property(solo, "volume_linear", SOLO_LOUD, SOLO_IN)
	Hands.buzz(hand, 0.12, 0.08)


func _solo_begin() -> void:
	solo.stream = solos[_next_solo % solos.size()]
	_next_solo = (_next_solo + 1) % solos.size()
	solo.volume_linear = SILENT
	solo.play()
	solos_played += 1
	_ending = false


func _solo_out(time: float) -> void:
	_ending = true
	var tween := _new_fade()
	tween.tween_property(solo, "volume_linear", SILENT, time)
	tween.tween_callback(solo.stop)


func _new_fade() -> Tween:
	if _fade:
		_fade.kill()   # from wherever the last fade had got to: no jump in level
	_fade = create_tween()
	return _fade


func _exit_tree() -> void:
	for ahead in _reading:   # every worker's task is waited for, even when the house goes
		ahead.take()
	_reading.clear()


func tidy() -> void:
	_stop()
	_blowing = false
	_next = 0
	_next_solo = 0
	set_process(false)
