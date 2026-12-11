# Not a room: what the house's sounds and the TV room's media cost, run by tests/test_house.gd with the
# room tests, or alone with `--room perf-media`. It prints PERF MEDIA lines, to compare a change with
# what was there before, and checks what must stay true: a speaker that plays nothing does no work, and
# one that plays copies its sound on.
#   idle      the rest of a frame (every _process) standing in the TV room with everything off, in microseconds
#   first     a sound's very first play, for a few kinds that nothing has played yet
#   ogg       starting a short Ogg recording again (a piano note)
#   chord     four piano keys going down in one frame, with their notes
#   moved     a sound's place moved a centimetre (lib/sound_walls.gd), on average
extends RefCounted

var t: Node


func run(tt: Node) -> void:
	t = tt
	var tv: Node = t._behaviour("tv", "tv-room")
	var records: Node = t._behaviour("record_player", "tv-room")
	var piano: Node = t._behaviour("piano", "living-room")
	await t._frames(150)   # two seconds: the house settles, and the sounds have been read
	var camera := Camera3D.new()
	t.add_child(camera)
	camera.make_current()
	camera.global_position = t.app.house.view.rooms["tv-room"].get_center()
	await t._frames(10)

	var feeds: Array[Node] = []
	for f in t.app.house.find_children("*", "SpeakerFeed", true, false):
		feeds.append(f)
	var idle := await _process_us(240)
	var working := feeds.filter(func(f: Node) -> bool: return f.is_processing()).size()
	print("PERF MEDIA idle median_us=%d mean_us=%d feeds=%d working=%d" % [idle.x, idle.y, feeds.size(), working])
	t.check("a speaker with nothing playing does no work (%d of %d working)" % [working, feeds.size()], working == 0)

	var first := 0
	var names := ["duck_squeak", "knock_ceramic", "land_glass", "knock_metal", "fluid_squirt", "piano_a0"]
	for sound: String in names:
		var began := Time.get_ticks_usec()
		var p := Sounds.play(sound, camera.global_position, -80.0)
		first += Time.get_ticks_usec() - began
		if p:
			p.queue_free()
	print("PERF MEDIA first total_us=%d kinds=%d" % [first, names.size()])

	var again := 0
	for i in 20:
		var began := Time.get_ticks_usec()
		var p := Sounds.play("piano_c4", camera.global_position, -80.0)
		again += Time.get_ticks_usec() - began
		if p:
			p.queue_free()
	print("PERF MEDIA ogg per_play_us=%.1f" % (again / 20.0))
	await t._frames(2)

	if piano:
		var keys := [39, 43, 46, 51]
		var began := Time.get_ticks_usec()
		for k: int in keys:
			piano._press(k, 0.5)
		if piano.has_method("_commit_keys"):   # the keys' meshes go up once, at the end of the frame: count that too
			piano._commit_keys()
		var chord := Time.get_ticks_usec() - began
		print("PERF MEDIA chord us=%d keys=%d" % [chord, keys.size()])
		await t._frames(2)
		for k: int in keys:
			piano._let_go(k)
		await t._frames(2)
		t.check("the keys come back up", keys.all(func(k: int) -> bool: return not piano.key_is_down(k)))

	var walls: SoundWalls = t.app.house.walls
	var p3 := AudioStreamPlayer3D.new()
	t.app.add_child(p3)
	p3.global_position = camera.global_position
	await t._frames(2)
	walls.place(p3)
	var began := Time.get_ticks_usec()
	for i in 300:
		walls._source_moved(p3, camera.global_position + Vector3(0.01 * (i % 100), 0, 0))
	print("PERF MEDIA moved per_move_us=%.2f" % ((Time.get_ticks_usec() - began) / 300.0))
	p3.queue_free()

	# The TV: switched on, its speaker copies the episode's sound; switched off, it stops working.
	if tv and not tv.seasons.is_empty() and tv.plugged:
		tv._power()
		await t._frames(60)
		var fed: int = tv.feed.frames_fed
		await t._frames(30)
		t.check("the TV playing, its speaker works and is fed (%d frames)" % (tv.feed.frames_fed - fed), tv.feed.is_processing() and tv.feed.frames_fed > fed)
		var playing := await _process_us(120)
		print("PERF MEDIA tv_on median_us=%d mean_us=%d" % [playing.x, playing.y])
		tv._power()
		await t._frames(90)
		t.check("switched off, it rests again", not tv.feed.is_processing() and not tv.feed.outs[0].playing)
	if records:
		t.check("the record player's speakers rest while no record plays", not records.feed.is_processing())
	camera.queue_free()
	await t._frames(2)


# The middle and the mean of the rest of the frame (every _process), in microseconds, over `count` frames.
func _process_us(count: int) -> Vector2i:
	var times := PackedFloat64Array()
	for i in count:
		await t.get_tree().process_frame
		times.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000000.0)
	var sum := 0.0
	for v in times:
		sum += v
	times.sort()
	return Vector2i(int(times[count / 2]), int(sum / count))
