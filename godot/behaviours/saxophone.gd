# Behaviour "saxophone": Lisa's saxophone, which plays when you blow it. The saxophone itself is a loose
# thing from the spec (a grabbable prop drawn from shapes); this adds the playing.
#
# How it feels: pick it up and lift it to your mouth, mouthpiece first. Pull the trigger and it plays a
# note from its bell, with a small buzz in the hand. Keep the trigger pulled and it goes on through a
# short blues line, a note every half second; let go of the trigger, or take it from your mouth, and the
# note stops. Each new pull starts the next note of the line, so you can play it in your own time. A
# hand that holds it by the trigger alone plays it as soon as it is at the mouth.
#
# The trigger is read by the Grabber (HandGrabber.pulling_trigger), never here. It does nothing while
# nobody holds it: it only watches while it is in a hand.
extends Node3D

# Where the mouthpiece's tip and the middle of the bell are, in the prop's own frame (metres, Godot axes:
# y up, z south). Measured from the spec: the saxophone stands at its place with its mouthpiece to the
# south, 0.75 m up, and its bell 0.10 m north of its body, 0.44 m up.
const MOUTHPIECE := Vector3(0.0, 0.75, 0.155)
const BELL := Vector3(0.0, 0.44, -0.10)
const MOUTH := Vector3(0.0, -0.09, -0.07)   # your mouth, from the middle of your head (forward is -z)
const AT_MOUTH := 0.13                     # metres: the mouthpiece this near your mouth is in it
const NOTE_TIME := 0.5                     # seconds each note of the line lasts while you keep blowing
const FADE := 0.08                         # seconds a stopped note takes to die away
# The line, in semitones from the recorded note (sax_note, a C4): a little blues lick, up and back down.
const LINE := [0, 3, 5, 6, 7, 10, 7, 5, 6, 5, 3, 0, -2, 0]

var app: Node
var prop: Node3D
var sax: Carried
var playing: AudioStreamPlayer3D           # the note sounding now, or null
var notes_played := 0                      # how many notes since the room was built, for tests
var _next := 0                             # the next note of the line
var _held_for := 0.0                       # seconds the note sounding now has lasted
var _blowing := false                      # it was being played last frame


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


# The note dies away quickly rather than cutting off with a click.
func _stop() -> void:
	if playing and is_instance_valid(playing):
		var fading := playing
		var tween := fading.create_tween()
		tween.tween_property(fading, "volume_db", -40.0, FADE)
		tween.tween_callback(fading.queue_free)
	playing = null
	_held_for = 0.0


func tidy() -> void:
	_stop()
	_blowing = false
	_next = 0
	set_process(false)
