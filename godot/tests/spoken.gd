# For the room tests: waiting for the voice of a thing that answers with a clip (lib/show_voice.gd). The tests
# have no episodes, so they lend it CLIP.
extends RefCounted

const CLIP := "res://tests/media/clips/tv-room/phone/1.ogg"   # 0.6 s
const LONG := "res://sounds/cooler_hum.ogg"   # 30 s: for what somebody stops


# Its clip number `which` begins to sound. In real time, as sound is, whatever the frame rate of the test.
static func begins(t: Node, voice: Node, which: int, seconds := 6.0) -> bool:
	return await _until(t, func() -> bool: return voice.player.playing and voice.talking() and voice.number == which, seconds)


# Nothing sounds, or is about to.
static func quiet(t: Node, voice: Node, seconds := 3.0) -> bool:
	return await _until(t, func() -> bool: return not voice.talking() and not voice.player.playing, seconds)


static func wait(t: Node, seconds: float) -> void:
	await _until(t, func() -> bool: return false, seconds)


static func _until(t: Node, so: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not so.call():
		if Time.get_ticks_msec() > end:
			return false
		await t.get_tree().process_frame
	return true
