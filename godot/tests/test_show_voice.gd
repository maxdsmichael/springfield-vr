# Run with godot --headless --xr-mode off --path godot res://tests/test_show_voice.tscn
# The shared voice helper, with the one short test clip the project has in place of the player's episodes.
extends Node

const ShowVoice := preload("res://lib/show_voice.gd")
const CLIP := "res://tests/media/clips/tv-room/phone/1.ogg"   # 0.6 s

var failures := 0
var room := Node3D.new()
var heard: Array = []   # what `ended` told


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL show voice ", message)


func _ready() -> void:
	add_child(room)
	await get_tree().process_frame
	await _without_clips()
	await _turns()
	await _pauses()
	await _stops()
	await _neighbours()
	await _odd_files()
	room.free()   # with a clip half read: its worker must still be let go
	print("SHOW VOICE tests complete, failures=", failures)
	get_tree().quit(1 if failures else 0)


func make(clips: int, at := Vector3.ZERO) -> ShowVoice:
	var voice: ShowVoice = ShowVoice.on(room, "no-room/no-group", at)
	var paths := []
	for i in clips:
		paths.append(CLIP)
	voice.lend(paths)
	return voice


func seconds(time: float) -> void:
	await get_tree().create_timer(time).timeout


# Says the next one, waits until it is over, and gives back its number.
func whole(voice: ShowVoice) -> int:
	if not voice.say(0.0):
		return 0
	if not await voice.ended:
		return -1
	return voice.number


func _without_clips() -> void:
	var voice := make(0)
	check(not voice.has_clips() and not voice.say() and not voice.toggle(), "without clips it says nothing")
	check(not voice.talking() and not voice.is_processing(), "...and does no work")
	voice.stop()
	voice.tidy()
	voice.player.queue_free()
	await get_tree().process_frame


func _turns() -> void:
	var voice := make(3)
	var order := []
	for i in 4:
		order.append(await whole(voice))
	check(order == [1, 2, 3, 1], "in order, and round again: %s" % [order])
	check(voice.said == 4 and not voice.is_processing() and voice.player.stream == null, "silent, it holds no clip and does no work")
	check(voice._ahead != null and voice._ahead_number == 2, "the next one is read ahead")
	voice.tidy()
	check(await whole(voice) == 1, "tidied, it starts with the first")
	voice.fits = func(n: int) -> bool: return n != 2
	check(await whole(voice) == 3, "one that does not suit now is passed over")
	voice.fits = Callable()
	check(await whole(voice) == 2, "...and still has its turn when it does")
	check(voice.say(0.0, 3) and not voice.say(0.0, 9), "one can be asked for by its number, if it is there")
	voice.shuffled = true
	voice.tidy()
	var last := 0
	for i in 40:   # whose turn it would be, without waiting for the sound
		var n: int = voice._coming()
		check(n != last, "shuffled, never the same twice running")
		voice._row.erase(n)
		voice.number = n
		last = n
	voice.player.queue_free()
	await get_tree().process_frame


func _pauses() -> void:
	var voice := make(2)
	voice.rest = 30.0
	check(await whole(voice) == 1 and await whole(voice) == 2, "no pause inside the row")
	check(not voice.say(), "a rest after its last clip")
	voice.tidy()
	voice.pause = 0.3
	check(voice.say(0.0), "tidied, it may talk again")
	await voice.began
	check(not voice.say() and voice.talking(), "with a pause to keep, a second go leaves the clip alone")
	await voice.ended
	check(not voice.say(), "quiet during its pause")
	await seconds(0.35)
	check(voice.say(), "...and ready after it")
	voice.player.queue_free()
	await get_tree().process_frame


func _stops() -> void:
	var voice := make(3)
	voice.ended.connect(func(all: bool) -> void: heard.append(all))
	check(voice.toggle(0.2), "a touch starts it")
	await seconds(0.1)
	check(voice.talking() and not voice.player.playing, "the thing's own sound comes first")
	await voice.began
	check(voice.player.playing and is_equal_approx(voice.player.volume_db, voice.loud), "then the voice, at its loudness")
	check(not voice.toggle() and not voice.talking() and heard == [false], "a second touch stops it")
	check(voice.player.playing, "...with a fade")
	await seconds(0.15)
	check(voice.player.volume_linear < 0.9, "...that gets quieter: %.2f" % voice.player.volume_linear)
	await seconds(0.2)
	check(not voice.player.playing and voice.player.stream == null, "...to silence")
	check(voice.say(0.0), "the next one")
	await voice.began
	check(voice.number == 2 and is_equal_approx(voice.player.volume_db, voice.loud), "...is as loud as the first")
	check(voice.say(0.0), "asked again while it talks")
	await voice.began
	check(voice.number == 3 and voice.player.playing, "...the one after it follows the fade")
	voice.powered = false
	check(not voice.talking() and not voice.say(), "no power, no voice")
	voice.powered = true
	check(voice.say(5.0), "with power again")
	voice.tidy()
	check(not voice.talking() and not voice.is_processing(), "tidying takes back one that has not begun")
	voice.player.queue_free()
	await get_tree().process_frame


func _neighbours() -> void:
	var near := make(1)
	var other := make(1, Vector3(3, 0, 0))
	var far := make(1, Vector3(40, 0, 0))
	near.say(0.0)
	far.say(0.0)
	await near.began
	other.say(0.0)
	check(not near.talking() and other.talking() and far.talking(), "a new voice quiets the one beside it, not one far off")
	ShowVoice.hush(Vector3(4, 0, 0))
	check(not other.talking() and far.talking(), "so does a thing that talks without the helper")
	var bottle: ShowVoice = ShowVoice.shared(room, "kitchen/none")
	check(bottle == ShowVoice.shared(room, "kitchen/none") and bottle != near, "things alike share one voice")
	for voice: ShowVoice in [near, other, far]:
		voice.player.queue_free()
	await get_tree().process_frame


func _odd_files() -> void:
	var voice := make(1)
	voice.lend(["res://tests/media/clips/not a sound.txt", CLIP])
	check(voice.say(0.0), "a file that can't be read is found out late")
	check(not await voice.ended and not voice.talking(), "...it ends at once")
	check(await whole(voice) == 2, "...and the next one plays")
	await get_tree().process_frame
	voice.lend([CLIP, CLIP])
