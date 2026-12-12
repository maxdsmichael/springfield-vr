# Sound that comes out of real spots in the room: the two stereo speakers, the television's one small
# speaker.
#
# Play anything on `bus` (an AudioStreamPlayer or a VideoStreamPlayer with its bus set to it). That bus is
# silent by itself. Every frame, what went into it is copied to a sound source at each spot:
#   two spots:  the left channel comes from the first, the right channel from the second
#   one spot, or `mono`:  both channels mixed, the same from every spot
# So a stereo record really has its left side in the left speaker, wherever you stand or face, and a
# mono record sounds the same from both.
#
# Effects that colour the sound (a small tinny speaker) go on `out_bus`.
#
# The feed works only while something plays: tell it what plays into `bus` (`source`, an AudioStreamPlayer
# or a VideoStreamPlayer) and call `wake()` whenever you start or resume it. It goes back to sleep by itself
# once that stops or pauses: no copying, no capture, its speakers stopped. Idle, it costs nothing a frame.
class_name SpeakerFeed
extends Node

const MIDDLE := 0    # the in bus's effects: both channels to their middle (only for a one-voice feed),
const CAPTURE := 1   # the copy that is taken, and then the hush

var bus: String              # play your sound here
var out_bus: String          # what you hear goes through this one
var mono := false
var outs: Array[AudioStreamPlayer3D] = []
var source: Node             # what plays into `bus`; the feed sleeps while it doesn't
var frames_fed := 0          # for tests
var _capture := AudioEffectCapture.new()
var _spots: Array
var _awake := false
var _split := false          # two speakers, a channel each
var _playbacks: Array[AudioStreamGeneratorPlayback] = []


# `spots` are points in the world. `reach` is how far it carries (AudioStreamPlayer3D.unit_size).
func _init(feed_name: String, spots: Array, reach := 3.0) -> void:
	name = feed_name
	_spots = spots
	var in_idx := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(in_idx, feed_name + " in")
	bus = AudioServer.get_bus_name(in_idx)   # keeps Godot's disambiguated name when a second room also has a TV
	var out_idx := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(out_idx, feed_name + " out")
	out_bus = AudioServer.get_bus_name(out_idx)
	var i := AudioServer.get_bus_index(bus)
	# Mixing both channels to their middle on the bus itself (pan_pullout 0 makes each (L+R)/2) lets a
	# one-voice feed copy what it hears as it is, with no loop over every sound frame in script.
	var middle := AudioEffectStereoEnhance.new()
	middle.pan_pullout = 0.0
	middle.time_pullout_ms = 0.0
	AudioServer.add_bus_effect(i, middle)
	AudioServer.add_bus_effect(i, _capture)
	AudioServer.set_bus_effect_enabled(i, CAPTURE, false)   # asleep until something plays
	var hush := AudioEffectAmplify.new()   # after the copy is taken, nothing goes on to your ears from here
	hush.volume_db = -80.0
	AudioServer.add_bus_effect(i, hush)
	for at: Vector3 in spots:
		var p := AudioStreamPlayer3D.new()
		var live := AudioStreamGenerator.new()
		live.mix_rate = AudioServer.get_mix_rate()
		live.buffer_length = 0.1
		p.stream = live
		p.unit_size = reach
		p.bus = out_bus
		add_child(p)
		outs.append(p)


func _ready() -> void:
	for i in outs.size():
		outs[i].global_position = _spots[i]
	set_process(false)


# Something has started or carried on playing into `bus`: copy it to the speakers until it stops.
func wake() -> void:
	if _awake or not is_inside_tree():
		return
	_awake = true
	_split = outs.size() == 2 and not mono
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_effect_enabled(i, MIDDLE, not _split)
	AudioServer.set_bus_effect_enabled(i, CAPTURE, true)
	_capture.clear_buffer()   # nothing old, from before it slept, comes out first
	_playbacks.clear()
	for p in outs:
		p.play()
		_playbacks.append(p.get_stream_playback() as AudioStreamGeneratorPlayback)
	set_process(true)


func _sleep() -> void:
	_awake = false
	set_process(false)   # first: a stopped speaker has no playback to push to
	for p in outs:
		p.stop()
	_playbacks.clear()
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(bus), CAPTURE, false)
	_capture.clear_buffer()


func _playing() -> bool:
	if source is VideoStreamPlayer:
		return source.is_playing() and not source.paused
	if source is AudioStreamPlayer:
		return source.playing and not source.stream_paused
	return source != null


func _process(_dt: float) -> void:
	if not _playing():
		_sleep()
		return
	var count := _capture.get_frames_available()
	for pb in _playbacks:
		count = mini(count, pb.get_frames_available())
	if count <= 0:
		return
	var heard := _capture.get_buffer(count)
	frames_fed += count
	if not _split:   # already both channels mixed, by the bus
		for pb in _playbacks:
			pb.push_buffer(heard)
		return
	var first := PackedVector2Array()
	var second := PackedVector2Array()
	first.resize(count)
	second.resize(count)
	# ponytail: one small loop per sound frame, in script, only while a stereo record plays. If it ever shows up in the frame time, move it to a GDExtension.
	for i in count:
		var f := heard[i]
		first[i] = Vector2(f.x, f.x)
		second[i] = Vector2(f.y, f.y)
	_playbacks[0].push_buffer(first)
	_playbacks[1].push_buffer(second)


# How loud it is, as a volume knob sets it: decibels, 0 as played. At or below SILENT it is shut off.
const SILENT := -60.0

func loudness(db: float) -> void:
	var i := AudioServer.get_bus_index(out_bus)
	AudioServer.set_bus_volume_db(i, maxf(db, SILENT))
	AudioServer.set_bus_mute(i, db <= SILENT)


func loudness_db() -> float:
	var i := AudioServer.get_bus_index(out_bus)
	return SILENT if AudioServer.is_bus_mute(i) else AudioServer.get_bus_volume_db(i)


# What a volume knob (a Knob with "turns") asks for, in decibels. As the room built it, it plays as
# recorded. Clockwise is louder, as on any radio: right round to its stop is LOUDEST. Anticlockwise it
# fades smoothly to nothing at its other stop.
const LOUDEST := 6.0

static func volume_from(knob: Knob) -> float:
	var loud := 1.0 - knob.share()                 # clockwise is a negative turn, toward its low stop
	var as_built := knob.high / (knob.high - knob.low)
	if loud >= as_built:
		return LOUDEST * (loud - as_built) / maxf(1.0 - as_built, 0.001)
	return maxf(40.0 * log(maxf(loud / as_built, 0.0001)) / log(10.0), SILENT - 1.0)   # the square of the share: an even fade to the ear


# Swap the effects on what you hear (a list of AudioEffect, in order).
func colour(effects: Array) -> void:
	var i := AudioServer.get_bus_index(out_bus)
	while AudioServer.get_bus_effect_count(i) > 0:
		AudioServer.remove_bus_effect(i, 0)
	for e: AudioEffect in effects:
		AudioServer.add_bus_effect(i, e)
