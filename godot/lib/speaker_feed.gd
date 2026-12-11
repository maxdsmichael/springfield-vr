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
class_name SpeakerFeed
extends Node

var bus: String              # play your sound here
var out_bus: String          # what you hear goes through this one
var mono := false
var outs: Array[AudioStreamPlayer3D] = []
var frames_fed := 0          # for tests
var _capture := AudioEffectCapture.new()
var _spots: Array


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
	AudioServer.add_bus_effect(i, _capture)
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
		outs[i].play()


func _process(_dt: float) -> void:
	var count := _capture.get_frames_available()
	var playbacks: Array[AudioStreamGeneratorPlayback] = []
	for p in outs:
		var pb := p.get_stream_playback() as AudioStreamGeneratorPlayback
		if pb == null:
			return
		playbacks.append(pb)
		count = mini(count, pb.get_frames_available())
	if count <= 0:
		return
	var heard := _capture.get_buffer(count)
	frames_fed += count
	var split := outs.size() == 2 and not mono
	var first := PackedVector2Array()
	var second := PackedVector2Array()
	first.resize(count)
	second.resize(count)
	# ponytail: one small loop per sound frame, in script. If it ever shows up in the frame time, move it to a GDExtension.
	for i in count:
		var f := heard[i]
		if split:
			first[i] = Vector2(f.x, f.x)
			second[i] = Vector2(f.y, f.y)
		else:
			var m := (f.x + f.y) * 0.5
			first[i] = Vector2(m, m)
	for i in outs.size():
		playbacks[i].push_buffer(second if split and i == 1 else first)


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
