# Behaviour "microphone": one you talk into, and the room's loudspeakers answer. The prop is the microphone, or
# the stand that holds it. The room needs boxes or props with "loudspeaker" in their names.
#
#   on the office counter   take it and pull the trigger: a click, and the next announcement comes from the
#                           loudspeakers, not from your hand. Pull again, or put it back, and it is cut off with
#                           a click.
#   on the stage            lift it to your mouth and hold the trigger, in either order, as with the saxophone: the
#                           next number plays over the hall. Let go of the trigger or lower it and it fades.
#
# Without your own episodes, or without power, the trigger only clicks.
#
# It works only while a hand has it.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
const GROUPS := {"microphone": "school/announcements", "stage microphone stand": "school-commons/stage"}
const MOUTH := Vector3(0.0, -0.09, -0.07)   # from the middle of your head (forward is -z), as in saxophone.gd
const AT_MOUTH := 0.10                      # metres from there to the microphone...
const LOWERED := 0.14                       # ...and this far it is no longer there, so a small shake stops nothing
const REACH := 3.5                          # metres a loudspeaker carries at full loudness (unit_size)
const LOUD := -4.0                          # decibels: two loudspeakers at once are louder than one
const OFFICE := [320.0, 4200.0]             # Hz: what a small loudspeaker in a wooden box lets through...
const HALL := [110.0, 9500.0]               # ...and the tall ones beside the stage

var app: Node
var mic: Carried
var voice: ShowVoice
var feed: SpeakerFeed
var _on_stage := false
var _pulled := false
var _singing := false   # on the stage: at the mouth, with the trigger held


func setup(prop: Node3D, main: Node) -> void:
	app = main
	_on_stage = not prop.has_meta("carried")
	mic = (prop.find_child("stage microphone", true, false) if _on_stage else prop).get_meta("carried")
	var room: Node3D = get_meta("room")
	var spots := []
	for box: MeshInstance3D in room.find_children("*loudspeaker*", "MeshInstance3D", true, false):
		spots.append(box.global_transform * box.get_aabb().get_center())
	feed = SpeakerFeed.new(String(room.name) + " loudspeakers", spots, REACH)
	feed.mono = true
	add_child(feed)
	var low_cut := AudioEffectHighPassFilter.new()
	low_cut.cutoff_hz = (HALL if _on_stage else OFFICE)[0]
	var high_cut := AudioEffectLowPassFilter.new()
	high_cut.cutoff_hz = (HALL if _on_stage else OFFICE)[1]
	feed.colour([low_cut, high_cut])
	var line := AudioStreamPlayer.new()
	line.bus = feed.bus
	add_child(line)
	global_position = spots[0]   # the voice's place, for others that talk near it
	feed.source = line
	voice = ShowVoice.through(line, GROUPS[String(prop.name)])
	voice.loud = LOUD
	voice.began.connect(func(_number: int): feed.wake())
	mic.taken.connect(func(_hand): set_process(true))
	mic.released.connect(_released)
	mic.put_back.connect(func():
		if voice.talking():
			_click()
			voice.stop())
	set_process(false)


func _process(_dt: float) -> void:
	var hand: XRController3D = mic.holder
	if hand == null:
		set_process(false)
		return
	var pull: bool = app.grabber.pulling_trigger(hand)
	if pull and not _pulled:
		_click()
		Haptics.tick(hand, 0.2)
		if not _on_stage:
			voice.toggle(0.18)   # let the switch click clear before the PA opens
	_pulled = pull
	if _on_stage and _singing != (pull and at_mouth()):
		_singing = not _singing
		if _singing:
			voice.say(0.2)
		else:
			voice.stop()


func at_mouth() -> bool:
	return mic.reach(app.head.global_transform * MOUTH) < (LOWERED if _singing else AT_MOUTH)


# The town's power (town/main.gd). It counts too while nobody holds the microphone: put down, it plays on.
func district_changed(on: bool) -> void:
	voice.powered = on


func _click() -> void:
	Sounds.play("lamp_click", mic.where(), -9.0, 1.15)


func _released(_hand: XRController3D) -> void:
	set_process(false)
	_pulled = false
	_singing = false
	if _on_stage:
		voice.stop()


func tidy() -> void:
	set_process(false)
	_pulled = false
	_singing = false
	voice.tidy()
