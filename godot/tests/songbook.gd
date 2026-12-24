# Optional local check. --run-shot-script res://tests/songbook.gd --media <folder>
# Exercise every attack and turn without waiting for the whole performance.
extends Node

var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		print("BOOK FAIL ", what)
		failures += 1


func _reader() -> void:
	var score := preload("res://lib/midi_score.gd").new()
	score.piano = true
	# A0, C8, drum, note outside the keyboard, then release the two real notes.
	var events := PackedByteArray([0, 144, 21, 90, 0, 159, 108, 99, 0, 153, 60, 90, 0, 144, 20, 65,
			96, 128, 21, 0, 0, 143, 108, 0, 0, 255, 47, 0])
	var midi := "MThd".to_ascii_buffer()
	midi.append_array(PackedByteArray([0, 0, 0, 6, 0, 0, 0, 1, 0, 96]))
	midi.append_array("MTrk".to_ascii_buffer())
	midi.append_array(PackedByteArray([0, 0, 0, events.size()]))
	midi.append_array(events)
	check(score.decode(midi) and score.events.size() == 4 and score.events[0].z == 21
			and score.events[1].z == 108 and score.duration == 500, "keyboard limits, channels and drums")
	check(not score.decode(midi.slice(0, -1)) and score.events.is_empty(), "no partial roll")


func _key(code: Key) -> void:
	for state in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = state
		get_viewport().push_input(key)


func run(app: Node) -> void:
	_reader()
	for i in 6:
		await get_tree().process_frame
	var piano: Node
	for item: Node in app.house.behaviours:
		if item.get_script().resource_path == "res://behaviours/piano.gd":
			piano = item
			break
	if not piano or not piano.roll:
		print("BOOK FAIL supply a local book and a built living room")
		get_tree().quit(1)
		return
	var player: RefCounted = piano.roll
	var book: RefCounted = player.book
	var count: int = book.tunes.size()
	check(book.leaves.size() == 2, "both leaves")
	piano._fold_folio(2.8)
	piano._fold_folio(0.0)
	check(player.active, "opening the cover starts the roll")
	if player.duet:
		check(player._speaker.playing, "local recording started")
	if player.duet and not book.current.score.events.is_empty():
		if not book.current.singers.is_empty():
			var a: AudioStreamPlayer3D = player._seats[0]
			var b: AudioStreamPlayer3D = player._seats[1]
			check(a.playing and b.playing and a.stream != b.stream, "both seats are singing")
			check(a.get_parent().name == "piano bench" and b.get_parent() == a.get_parent(), "on the movable bench")
			check(absf(a.global_position.distance_to(b.global_position) - .47) < .001
					and a.global_position.distance_to(player._speaker.global_position) > .35, "separate positions")
			print("BOOK spatial ", player._speaker.global_position, " seats ", a.global_position, " ", b.global_position)
			player.toggle()
			check(not a.playing and not b.playing and not player._speaker.playing, "pause before the first mix")
			player.toggle()
			check(a.playing and b.playing and player._speaker.playing, "resume the ensemble")
			await get_tree().create_timer(0.18).timeout
			var at: float = player._speaker.get_playback_position()
			check(absf(a.get_playback_position() - at) < .04 and absf(b.get_playback_position() - at) < .04,
					"voices stay on the piano clock")
			player.toggle()
			var frozen: float = player.elapsed
			await get_tree().create_timer(0.08).timeout
			check(not a.playing and not b.playing and frozen == player.elapsed, "pause while singing")
			player.toggle()
		player._advance(book.current.score.events[0].x)
		check(not player._held.is_empty() and not player._voices[0].playing, "no doubled piano")
		player.elapsed = book.current.score.events[0].x / 1000.0
		var stamp: float = player.elapsed
		player.command("second")
		for seat in player._seats:
			check(not seat.playing, "no recording under the sampled keys")
		check(player.active and not player.duet and not player._speaker.playing
				and player._voices[0].playing and player.elapsed == stamp, "same chord on the piano")
		player.command("first")
		check(player.active and player.duet and player._speaker.playing
				and not player._voices[0].playing and player.elapsed == stamp, "same chord on the recording")
	piano._fold_folio(2.7)
	check(not player.active and not player._speaker.playing, "closing stops")
	for seat in player._seats:
		check(not seat.playing, "closing stops both singers")
	piano.tidy()
	PushButton.fake_tips = [[player.buttons.points.play, player.buttons.points.play]]
	await get_tree().process_frame
	await get_tree().process_frame
	PushButton.fake_tips = []
	await get_tree().process_frame
	check(player.active and not player.paused, "one fingertip, one start")
	player.stop()
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	var face: Vector3 = piano._folio.global_position
	camera.look_at_from_position(face + Vector3(3, .3, 0), face)
	_key(KEY_ENTER)
	check(not player.active, "no shortcut from across the room")
	camera.look_at_from_position(face + Vector3(.6, .3, 0), face)
	_key(KEY_ENTER)
	check(player.active, "play at the desk")
	_key(KEY_BACKSPACE)
	check(not player.active, "stop at the desk")
	_key(KEY_PAGEDOWN)
	check(book.index == 1 % count, "another tune at the desk")
	_key(KEY_PAGEUP)
	camera.queue_free()
	for i in count:
		var score: RefCounted = book.current.score
		print("BOOK tune=", i, " events=", score.events.size(), " ms=", score.duration,
				" pages=", book.current.pages.size(), " cues=", book.current.marks.size())
		if score.events.is_empty():
			player.toggle()
			check(player.active and player._speaker.playing, "recording without a roll")
			player.command("next")
			continue
		player.duet = false
		player.toggle()
		player._advance(score.events[0].x)
		if not player._held.is_empty():
			var k: int = player._held.values()[0]
			piano._press(k, 0.4)
			player.toggle()
			check(player.paused and piano.down[k] == 1, "pause leaves the hand")
			player.toggle()
			piano._let_go(k)
			check(piano.down[k] == 1, "the roll still holds the key")
		var far := 0
		for e: Vector4i in score.events:
			if player.active:
				player._advance(e.x)
				far = maxi(far, book.spread)
		check(not player.active and piano.down.max() == 0 and piano.down.min() == 0, "released exactly once")
		check(far == maxi(0, book.current.pages.size() / 2 - 1), "reached the last spread")
		if far:
			player.command("ahead")
			if book.current.recording:
				player.command("second")
			else:
				player.toggle()
			check(book.spread == 1 and player.elapsed > 0.0, "start at the chosen spread")
		player.command("next")
		check(not player.active and book.index == (i + 1) % count, "next song")
	player.toggle()
	piano.lid.set_angle(0.0)
	player.tick(0.1)
	check(not player.active, "lid closes")
	piano.tidy()
	check(book.index == 0 and not player.active and book.spread == 0, "tidy")
	print("BOOK ", "PASS" if not failures else "FAIL", " tunes=", count, " failures=", failures)
	if failures:
		get_tree().quit(1)
		await get_tree().process_frame
