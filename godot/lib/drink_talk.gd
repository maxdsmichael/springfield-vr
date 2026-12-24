# What somebody says over the bottles and cans: one remark after the real cap, clink or crash, and then none
# for some minutes, whatever is opened or broken. Only a round of three gets its song all the same. The
# remarks are the groups below in clips/kitchen (docs/audio-and-clips.md); without them nothing is said.
extends RefCounted

const ShowVoice := preload("res://lib/show_voice.gd")
const GROUPS := ["cap", "song", "toast", "spill", "cola", "empty"]
const QUIET := 240.0   # seconds from one remark to the next
const ROUND := 120.0   # three bottles opened within so many seconds are a round

static var _quiet_until := 0.0
static var _opened: Array[float] = []   # when the last bottles were opened


# Lists the folders and reads the first clips, so each bottle and can asks for this while the house loads.
static func fit(main: Node) -> void:
	if main and "house" in main:
		for group: String in GROUPS:
			_voice(main, group)


# A single opening is just the cap and escaping pressure. Save the gag for a round.
static func opened(main: Node, at: Vector3) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_opened.append(now)
	while _opened[0] < now - ROUND:
		_opened.pop_front()
	if _opened.size() < 3:
		return
	_opened.clear()
	if not remark(main, "song", at, 0.9, true):
		remark(main, "cap", at, 0.9)


# The group's next clip, `after` seconds from now, from where the drink is. Gives back whether one comes.
static func remark(main: Node, group: String, at: Vector3, after: float, whatever := false) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if main == null or not "house" in main or (now < _quiet_until and not whatever):
		return false
	var voice := _voice(main, group)
	voice.player.global_position = at
	if not voice.say(after):
		return false
	_quiet_until = now + QUIET
	return true


static func tidy(main: Node) -> void:
	_quiet_until = 0.0
	_opened.clear()
	if main and "house" in main:
		for group: String in GROUPS:
			_voice(main, group).tidy()


static func _voice(main: Node, group: String) -> ShowVoice:
	var voice: ShowVoice = ShowVoice.shared(main.house, "kitchen/" + group)
	if group == "song":
		voice.pause = QUIET
	return voice
