# One position per chair, with separate heads for the three timpani.
# Only currently held or releasing notes need a tick.
extends RefCounted

const Parts := preload("res://town/band/parts.gd")
const Banks := preload("res://town/band/recordings.gd")
const BUS := &"Music room"
const Pulse := preload("res://town/band/pulse.gd")
const LONG := {"boneshort": "bone", "hornshort": "horn", "saxshort": "sax", "spic": "strings"}
# The low and middle registers have a separate recording for every
# key. Reuse the upper bars an octave up as the instrument gets smaller.
const FIRST := Parts.CELESTA_LOW
const LAST := 91
const FRAMES := 115200

# Changing a Polyphonic substream's volume in Godot 4.7 steps the
# waveform at mix boundaries. A 3D player ramps between gains instead.
# Give overlapping bars independent ramps, including under the pedal.
class Bell extends AudioStreamPlayer3D:
	var desk: AudioStreamPlayer3D

	func _init(at: AudioStreamPlayer3D) -> void:
		desk = at
		unit_size = at.unit_size
		max_distance = at.max_distance
		# SoundWalls remembers the dry bus when the source enters the tree.
		bus = at.bus
		at.add_child(self)

	func strike(take: AudioStream, db: float, rate: float) -> void:
		stream = take
		pitch_scale = rate
		level(db)
		play()

	func level(db: float) -> void:
		# Apply the same change to the near-field ceiling, or leaning
		# over the keyboard would cancel the first part of the fade.
		volume_db = desk.volume_db + db
		max_db = desk.max_db + db


var bars: Array[Bell] = []
var available: Array[int] = []
var bells: Array[AudioStreamWAV] = []
var rates := PackedFloat32Array()
var sources: Array[AudioStreamPlayer3D] = []
var outputs: Array[AudioStreamPlayer3D] = []
const Timpani := preload("res://town/band/timpani.gd")
var timpani: Timpani
var mix: Array[AudioStreamPlaybackPolyphonic] = []
var sounding: Array[Parts.Note] = []
var played := 0
var dropped := 0
var following := false
const DrumSounds := preload("res://town/band/drum_sounds.gd")
var drums: DrumSounds
var level := PackedFloat32Array()


func load_celesta() -> bool:
	var wav := load("res://sounds/band_celesta.wav") as AudioStreamWAV
	if not wav or wav.format != AudioStreamWAV.FORMAT_16_BITS or wav.mix_rate != 32000 or wav.stereo:
		return false
	var pcm := wav.data
	var size := FRAMES * 2
	if pcm.size() != (LAST - FIRST + 1) * size:
		return false
	var empty := wav.duplicate() as AudioStreamWAV
	empty.data = PackedByteArray()
	for key in range(FIRST, Parts.CELESTA_HIGH + 1):
		var root := key if key <= LAST else mini(key - 12, LAST)
		if key == root:
			var note := empty.duplicate() as AudioStreamWAV
			note.data = pcm.slice((key - FIRST) * size, (key - FIRST + 1) * size)
			bells.append(note)
		else:
			bells.append(bells[root - FIRST])
		rates.append(pow(2., (key - root) / 12.))
	_room_bus()
	return true


# The keyboard can also be played with no score in the visitor's library.
static func _room_bus() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var bus := AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, BUS)
		# A small shared tail from the panelled room. Keep it low so the
		# direct, localised strike still leads and quick figures stay clear.
		var room := AudioEffectReverb.new()
		room.room_size = .36
		room.damping = .71
		room.predelay_msec = 13.
		room.predelay_feedback = .06
		room.wet = .097
		room.dry = 1.
		AudioServer.add_bus_effect(bus, room)
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -3.
		AudioServer.add_bus_effect(bus, limiter)


func build(parent: Node3D, score: Parts, seats: Array[Vector3]) -> bool:
	_room_bus()
	level.resize(seats.size())
	for seat in seats.size():
		var source := AudioStreamPlayer3D.new()
		source.position = seats[seat]
		source.bus = BUS
		source.unit_size = 4.8
		source.max_db = 2.
		source.max_distance = 30.
		parent.add_child(source)
		sources.append(source)
		if seat == Parts.KEYBOARD and not score.orchestra:
			for i in mini(64, score.lines[seat].size()):
				bars.append(Bell.new(source))
				available.append(i)
			continue
		var voices := AudioStreamPolyphonic.new()
		# Long overlapping tails on a rapid roll. Leave room for queued
		# attacks when the render clock runs faster than the audio device.
		voices.polyphony = 64 if seat in [Parts.SNARE, Parts.BARS] else 32
		if score.orchestra and seat in [Parts.HARP, Parts.KEYBOARD]:
			voices.polyphony = 128
		source.stream = voices
	outputs.assign(sources)
	if timpani:
		# One desk for conducting. The centre speaker and its two
		# neighbours each have their own spatial position and voices.
		var centre := sources[Parts.RIDE]
		for i in 3:
			var channel := Parts.RIDE
			if i != 1:
				var speaker := centre.duplicate(0) as AudioStreamPlayer3D
				speaker.position = timpani.points[i]
				parent.add_child(speaker)
				channel = outputs.size()
				outputs.append(speaker)
			timpani.outputs[i] = channel
		centre.position = timpani.points[1]
		timpani.changed.connect(_tune)
	var clips := {}
	if not score.orchestra:
		for bank: String in Banks.BANKS:
			var wav := load("res://sounds/band_" + bank + ".wav") as AudioStreamWAV
			if not wav or wav.format != AudioStreamWAV.FORMAT_16_BITS or wav.mix_rate != 32000 or wav.stereo:
				push_warning("Reimport the school's " + bank + " recordings as mono 16-bit PCM.")
				return false
			var pcm := wav.data
			var first := 0
			var template := wav.duplicate() as AudioStreamWAV
			template.data = PackedByteArray()
			for entry: Array in Banks.BANKS[bank]:
				var roots := {}
				for key: int in entry[3]:
					var takes: Array[AudioStreamWAV] = []
					for i in entry[2]:
						var clip := template.duplicate() as AudioStreamWAV
						var last: int = first + 2 * entry[1]
						clip.data = pcm.slice(first, last)
						takes.append(clip)
						first = last
					roots[key] = takes
				clips[entry[0]] = roots
			if first != pcm.size():
				push_warning("Bank length mismatch for " + bank)
				return false
	var round_robin := {}
	var loops := {}
	for note in score.notes:
		if not score.orchestra:
			_assign(note, score, clips, round_robin)
		# Only a held wind or arco note may outlive its take under a slow
		# baton. Don't loop an impact, pluck or a short articulation.
		if not note.held and note.program not in [40, 41, 42, 43, 48, 49, 57, 60, 66]:
			continue
		var clip := note.sustain if note.sustain else note.take
		var longest := (note.off - note.beat) * Pulse.SLOW + note.release
		if note.end >= score.duration - .09:
			longest += 2.1  # Room for a fermata before the cutoff.
		if clip.get_length() > 1. and longest * note.rate > clip.get_length() - .12:
			if not loops.has(clip):
				loops[clip] = _loop(clip)
			note.sustain = loops[clip]
	return true


# Match the waveform on both sides of an upward crossing in the stable
# part of the recording. Playback uses the same samples and tuning.
static func _loop(clip: AudioStreamWAV) -> AudioStreamWAV:
	var pcm := clip.data
	var end := pcm.size() / 2 - 4800
	while end > 16000 and (pcm.decode_s16(2 * end) < 0 or pcm.decode_s16(2 * end - 2) >= 0):
		end -= 1
	var first := end / 2
	var best := INF
	for i in range(first - 2400, first + 2400):
		if pcm.decode_s16(2 * i) < 0 or pcm.decode_s16(2 * i - 2) >= 0:
			continue
		var error := 0.
		for j in range(-48, 49, 2):
			var diff := pcm.decode_s16(2 * (i + j)) - pcm.decode_s16(2 * (end + j))
			error += diff * diff
		if error < best:
			best = error
			first = i
	var held := clip.duplicate() as AudioStreamWAV
	held.loop_begin = first
	held.loop_end = end
	held.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return held


func _assign(n: Parts.Note, score: Parts, clips: Dictionary, counts: Dictionary) -> void:
	var key := n.key
	var short := n.end - n.start < .23
	var strength := float(n.velocity) / score.peak
	var level := -9.
	var group := ""
	match n.program:
		-1:
			n.release = .14
			if n.seat == Parts.SNARE:
				group = "snare"
				key = roundi(3. + strength * 6.)
				level = -6.
				n.end = n.start + .23 + strength * .42
			else:
				group = "ride"
				key = int(strength > .82)
				level = -8.
				n.end = n.start + 2.7
				n.release = .4
		8, 10:
			n.take = bells[key - FIRST]
			n.rate = rates[key - FIRST]
			level = -7.
			n.release = .19
		12, 13:
			group = "marimba" if score.marimba else "xylo"
			level = -12. if score.marimba else -14.
			n.end = n.start + (.96 if score.marimba else .67)
			n.release = .21
		42, 43:
			group = "cello"
			n.release = .19
		45:
			group = "basspizz" if key < 42 else ("lowpizz" if key < 55 else "pizz")
			n.release = .15
			# Leave the horn melody audible over repeated three-note plucks.
			level = -10. if key < 55 else -18.
		46:
			group = "harp"
			n.release = .36
		40:
			group = "violin"
		41, 48, 49:
			group = "viola" if key < 55 else ("spic" if short else "strings")
			level = -13.
			n.release = .11
		57:
			group = "boneshort" if short else "bone"
			level = -7.
		60:
			group = "hornshort" if short else "horn"
			level = -6.
		66:
			group = "saxshort" if n.end - n.start < .13 else "sax"
			level = -8.
	n.db = level + linear_to_db(pow(strength, 1.12))
	if group.is_empty():
		return
	var roots: Dictionary = clips[group]
	var root := -1000
	for pitch: int in roots:
		if absi(pitch - key) < absi(root - key):
			root = pitch
	var takes: Array = roots[root]
	var index := group + str(root)
	var pick: int = counts.get(index, 0)
	n.take = takes[pick % takes.size()]
	if n.end >= score.duration - .09 and LONG.has(group) and clips[LONG[group]].has(root):
		# The final chord can be held even when it's written staccato.
		# Use the same root and leave the original take for automatic play.
		n.sustain = clips[LONG[group]][root][0]
	counts[index] = pick + 1
	if n.program != -1:
		n.rate = pow(2., (key - root) / 12.)


func _channel(n: Parts.Note) -> int:
	return timpani.outputs[n.bowl] if n.bowl >= 0 and timpani else n.seat


func _tune(bowl: int, ratio: float) -> void:
	for n in sounding:
		if n.bowl == bowl:
			mix[_channel(n)].set_stream_pitch_scale(n.voice, n.rate * ratio)


func begin(led := false) -> void:
	following = led
	level.fill(0.)
	played = 0
	dropped = 0
	for source in outputs:
		if not source.stream:
			mix.append(null)
			continue
		source.play()
		mix.append(source.get_stream_playback())


func play(n: Parts.Note) -> void:
	var take := n.sustain if following and n.sustain else n.take
	# Kind 0 is the MIDI snare. In the orchestra this seat also plays
	# cymbals, toms and kick. Only its kind 1 strokes use the wires.
	if drums and not drums.engaged and n.seat == Parts.SNARE and n.kind in [0, 1]:
		take = drums.take(&"snare", n.velocity / 127.)
	n.gain = level[n.seat]
	var channel := mix[_channel(n)]
	if channel:
		var rate := n.rate * timpani.ratio[n.bowl] if n.bowl >= 0 and timpani else n.rate
		n.voice = channel.play_stream(take, 0., n.db + n.gain, rate)
	else:
		n.voice = -1 if available.is_empty() else available.pop_back()
		if n.voice >= 0:
			bars[n.voice].strike(take, n.db + n.gain, n.rate)
	if n.voice < 0:
		dropped += 1
		return
	played += 1
	sounding.append(n)


func damp(now: float) -> void:
	for i in range(sounding.size() - 1, -1, -1):
		var n := sounding[i]
		var gate := n.gate if n.gate >= 0. else n.end
		var player := mix[_channel(n)]
		var db := n.db + level[n.seat]
		if now < gate:
			if n.gain == level[n.seat]:
				continue
			n.gain = level[n.seat]
		else:
			var t := (now - gate) / n.release
			var live := player.is_stream_playing(n.voice) if player else bars[n.voice].playing
			if t >= 1. or not live:
				if not player:
					bars[n.voice].stop()
					available.append(n.voice)
				elif live:
					player.stop_stream(n.voice)
				sounding.remove_at(i)
				continue
			db -= 44. * t * t
		if player:
			player.set_stream_volume(n.voice, db)
		else:
			bars[n.voice].level(db)


func pause(on: bool) -> void:
	for source in outputs:
		source.stream_paused = on
	for bar in bars:
		if bar.playing or bar.stream_paused:
			bar.stream_paused = on


func stop() -> void:
	following = false
	level.fill(0.)
	available.clear()
	for i in bars.size():
		bars[i].stop()
		bars[i].stream_paused = false
		available.append(i)
	sounding.clear()
	mix.clear()
	for source in outputs:
		source.stop()
		source.stream_paused = false
