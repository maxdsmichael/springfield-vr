# The live kit and the score share the same strainer setting. Changing it
# selects the next attack. It never cuts a ringing voice or edits the book.
extends RefCounted

const Parts := preload("res://town/band/parts.gd")
const Takes := preload("res://town/band/drum_takes.gd")
const Banks := preload("res://town/band/recordings.gd")

class Group:
	var clips: Array[AudioStreamWAV] = []
	var layers: int
	var alternates: int
	var next := PackedInt32Array()

	func take(strength: float) -> AudioStreamWAV:
		var layer := clampi(int(strength * layers), 0, layers - 1)
		var index := layer * alternates + next[layer]
		next[layer] = (next[layer] + 1) % alternates
		return clips[index]

var groups := {}
var stick_heads := {}
var engaged := true


func load_hits() -> bool:
	# Reuse the eight wires-on takes that open the school percussion bank.
	var snare: Array = Banks.BANKS.percussion[0]
	if snare[0] != "snare" or not _read("percussion", [[&"snare", snare[1], snare[3].size(), snare[2]]], true):
		return false
	if not _read("drums", Takes.HITS, false):
		return false
	stick_heads = _stick_pair(Media.folder("band").path_join("bongo-sticks"))
	return true


# A private set is all or nothing. Never pair the top of one kit with
# the bottom of another, or trigger a load on the first stroke.
static func _stick_pair(folder: String) -> Dictionary:
	var pair := {}
	for head: StringName in [&"bongoH", &"bongoL"]:
		var name := "high" if head == &"bongoH" else "low"
		var group := Group.new()
		group.layers = 1
		group.alternates = 3
		group.next.resize(1)
		for i in group.alternates:
			var path := folder.path_join("%s-%d.wav" % [name, i + 1])
			if not FileAccess.file_exists(path):
				return {}
			var file := FileAccess.open(path, FileAccess.READ)
			if not file or file.get_length() < 44 or file.get_length() > 512 * 1024:
				return {}
			var clip := AudioStreamWAV.load_from_buffer(file.get_buffer(file.get_length()))
			if not clip or clip.stereo or clip.format != AudioStreamWAV.FORMAT_16_BITS \
					or clip.mix_rate != 32000 or clip.get_length() < .04 or clip.get_length() > 2.:
				return {}
			clip.loop_mode = AudioStreamWAV.LOOP_DISABLED
			group.clips.append(clip)
		pair[head] = group
	return pair


func assign_sticks(score: Parts) -> void:
	if stick_heads.is_empty() or not score.orchestra:
		return
	# Keep time, accents and the chosen head from the book. Selecting
	# takes at setup keeps conducting independent of visitor strikes.
	for seat in [30, 31]:
		for note in score.lines[seat]:
			if note.kind == 8 or note.kind == 9:
				note.take = take(&"bongoH" if note.kind == 8 else &"bongoL", 1., true)


func _read(bank: String, entries: Array, prefix: bool) -> bool:
	var wav := load("res://sounds/band_" + bank + ".wav") as AudioStreamWAV
	if not wav or wav.stereo or wav.mix_rate != 32000 or wav.format != AudioStreamWAV.FORMAT_16_BITS:
		return false
	var bytes := wav.data
	var template := wav.duplicate() as AudioStreamWAV
	template.data = PackedByteArray()
	var start := 0
	for row: Array in entries:
		var group := Group.new()
		var size: int = row[1] * 2
		group.layers = row[2]
		group.alternates = row[3]
		group.next.resize(group.layers)
		for i in group.layers * group.alternates:
			if start + size > bytes.size():
				return false
			var clip := template.duplicate() as AudioStreamWAV
			clip.data = bytes.slice(start, start + size)
			group.clips.append(clip)
			start += size
		groups[row[0]] = group
	return prefix or start == bytes.size()


func take(name: StringName, strength: float, with_stick := false) -> AudioStreamWAV:
	if with_stick and stick_heads.has(name):
		return stick_heads[name].take(strength)
	var group: Group = groups[&"open" if name == &"snare" and not engaged else name]
	return group.take(strength)
