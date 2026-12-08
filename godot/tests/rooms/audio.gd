# Not a room: sound through walls (lib/sound_walls.gd), run by tests/test_house.gd with the room tests, or
# alone with `--room audio`. The ears are a camera put where the test wants them. What the walls do is read
# from the walls themselves (decibels off, the low-pass's cutoff), not listened to.
extends RefCounted

var t: Node
var walls: SoundWalls
var view: RoomView
var camera: Camera3D
var made: Array[Node] = []


func run(tt: Node) -> void:
	t = tt
	walls = t.app.house.walls
	view = t.app.house.view
	t.check("the sound walls are on, with a bus for each room", walls.on and AudioServer.get_bus_index("Walls tv-room") > 0 and AudioServer.get_bus_index("Walls front-porch") > 0)
	if not walls.on:
		return
	camera = Camera3D.new()
	t.add_child(camera)
	camera.make_current()
	var lisas: Door = t._holdable("upstairs hall door", "lisas-room")
	var barts: Door = t._holdable("upstairs hall door", "barts-room")
	lisas.set_angle(0.0)
	barts.set_angle(0.0)

	var tv_room := await _sound("tv-room")
	await _ears("tv-room")
	var here := walls.through(tv_room)
	t.check("a sound in your own room is as it was (%.1f dB off, low-pass at %.0f Hz)" % [here.x, here.y], here.x < 0.5 and here.y >= 19000.0)
	t.check("a sound plays through its room's walls (%s)" % tv_room.bus, tv_room.bus == &"Walls tv-room")
	t.check("and falls off indoors, as loud as before within 1.5 m (reach %.1f m)" % tv_room.unit_size, tv_room.unit_size < 5.0 and tv_room.unit_size / 1.5 >= db_to_linear(tv_room.max_db))

	await _ears("kitchen")
	var arch := walls.through(tv_room)
	t.check("through the open arch to the kitchen, a little quieter and duller (%.1f dB, %.0f Hz)" % [arch.x, arch.y], arch.x >= 2.0 and arch.x <= 8.0 and arch.y >= 8000.0 and arch.y < 19000.0)

	var barts_room := await _sound("barts-room")
	await _ears("upstairs-hall")
	var shut := walls.through(barts_room)
	t.check("behind Bart's shut door, clearly muffled (%.1f dB, %.0f Hz)" % [shut.x, shut.y], shut.x >= 12.0 and shut.y <= 2500.0 and shut.x > arch.x + 6.0)
	barts.set_angle(deg_to_rad(80.0))
	var between := false
	for i in 30:   # a door opening sweeps the sound open, it doesn't switch it (it is noticed within a few frames)
		await t.get_tree().process_frame
		var v := walls.through(barts_room)
		between = between or (v.x < shut.x - 0.05 and v.x > SoundWalls.DOOR_OPEN.x + 0.3)
	await t._frames(30)
	var open := walls.through(barts_room)
	t.check("open it and the sound comes through (%.1f dB, %.0f Hz)" % [open.x, open.y], open.x <= 8.0 and open.x < shut.x - 6.0 and open.y > shut.y * 4.0)
	t.check("and it glides there rather than jumping", between)
	barts.set_angle(0.0)

	await _ears("lisas-room")
	var above := walls.through(tv_room)
	t.check("upstairs, a sound in the TV room is much quieter and only its bass comes through (%.1f dB, %.0f Hz)" % [above.x, above.y], above.x >= 22.0 and above.y <= 700.0 and above.x > arch.x + 15.0)
	print("SOUND WALLS through (dB off, low-pass Hz): own room %s, open arch %s, shut door %s, the door open %s, upstairs %s" % [here, arch, shut, open, above])

	await _tv()
	await _carried()
	await _cost()

	for n in made:
		if is_instance_valid(n):
			n.queue_free()
	camera.queue_free()
	await t._frames(3)


# The TV turned down is barely heard, if at all, in Lisa's room over it; turned right up, a murmur.
func _tv() -> void:
	var tv: Node = t._behaviour("tv")
	var knob: Knob = tv.volume_knob
	t.check("the TV has a volume knob", knob != null)
	if knob == null:
		return
	var speaker: AudioStreamPlayer3D = tv.feed.outs[0]
	var down := knob.low   # where on the knob it is about 24 dB down: turned well down
	var up := knob.low     # and where it is loudest
	var down_db := INF
	var up_db := -INF
	for i in 101:
		knob.turn_to(lerpf(knob.low, knob.high, i / 100.0))
		var db := SpeakerFeed.volume_from(knob)
		if absf(db + 24.0) < absf(down_db + 24.0):
			down = knob.angle
			down_db = db
		if db > up_db:
			up = knob.angle
			up_db = db
	knob.turn_to(down)
	tv._volume()
	await _ears("tv-room")
	var near := walls.heard_db(speaker)
	t.check("turned down, the TV is still heard in its own room (%.0f dB)" % near, near > -40.0)
	await _ears("lisas-room")
	var quiet := walls.heard_db(speaker)
	t.check("but in Lisa's room over it hardly at all (%.0f dB, knob at %.0f dB)" % [quiet, tv.feed.loudness_db()], quiet < -55.0)
	knob.turn_to(up)
	tv._volume()
	await t._frames(3)
	var loud := walls.heard_db(speaker)
	var dull := walls.through(speaker)
	print("SOUND WALLS the TV heard: turned down, %.0f dB in its room and %.0f dB upstairs; right up, %.0f dB upstairs" % [near, quiet, loud])
	t.check("turned right up, a muffled murmur up there (%.0f dB, knob at %.0f dB, low-pass at %.0f Hz)" % [loud, tv.feed.loudness_db(), dull.y], loud > -45.0 and loud < -15.0 and dull.y <= 700.0)
	knob.turn_to(0.0)
	tv._volume()


# A sound carried from one room to another plays through the new room's walls.
func _carried() -> void:
	var p := await _sound("tv-room")
	var running: AudioStreamOggVorbis = Sounds.stream("water_run").duplicate()
	running.loop = true   # playing until stopped: one that isn't playing is not looked at
	p.stream = running
	p.volume_db = -60.0
	p.play()
	p.global_position = _middle("kitchen", 1.0)
	await t._frames(SoundWalls.LOOK_EVERY + 3)
	t.check("a sound carried into the kitchen goes through the kitchen's walls (%s)" % p.bus, p.bus == &"Walls kitchen")


# What it costs: 120 more sounds playing all over the house, the ears standing still, then walking from
# room to room with a door swinging. Printed in the log; it must be well under 0.1 ms a frame.
func _cost() -> void:
	var names: Array = view.rooms.keys()
	var stream := Sounds.stream("spin_click")
	for i in 120:
		var room: String = names[i % names.size()]
		var p := AudioStreamPlayer3D.new()
		p.stream = stream
		p.volume_db = -60.0
		t.add_child(p)
		made.append(p)
		var box: AABB = view.rooms[room]
		p.global_position = box.position + box.size * Vector3(fmod(i * 0.37, 0.8) + 0.1, 0.4, fmod(i * 0.61, 0.8) + 0.1)
		p.play()
	walls.slowest_us = 0
	await t._frames(3)
	var joining := walls.slowest_us
	var still := await _spend(144, false)
	var walking := await _spend(720, true)
	var ways := Time.get_ticks_usec()
	for i in 100:
		walls._ways(walls._ears)
	ways = Time.get_ticks_usec() - ways
	print("SOUND WALLS cost with %d sounds: standing still %.1f us a frame on average (median %.0f, most %.0f); walking to another room every 72 frames with a door swinging every 36, %.1f us (median %.0f, most %.0f); the ways worked out again %.0f us; %d us the frame 120 sounds started" % [
		walls._sounds.size(), still.x, still.y, still.z, walking.x, walking.y, walking.z, ways / 100.0, joining])
	t.check("the sound walls cost well under 0.1 ms a frame (%.1f us standing, %.1f us walking; medians %.0f, %.0f)" % [still.x, walking.x, still.y, walking.y],
			still.x < 100.0 and walking.x < 100.0 and still.y < 40.0 and walking.y < 40.0)


# Average, median and most microseconds a frame the walls took over `frames` frames, the ears walking
# round the house (a room every 72 frames, half a second here, and Bart's door swinging every 36) or
# standing still.
func _spend(frames: int, walk: bool) -> Vector3:
	var names: Array = view.rooms.keys()
	var barts: Door = t._holdable("upstairs hall door", "barts-room")
	var each := PackedInt32Array()
	for step in frames:
		if walk and step % 72 == 0:
			camera.global_position = _middle(names[(step / 72) % names.size()], 1.6)
		if walk and step % 36 == 0:
			barts.set_angle(deg_to_rad(80.0) if (step / 36) % 2 == 0 else 0.0)
		await t.get_tree().process_frame
		each.append(walls.cost_us)
	barts.set_angle(0.0)
	var total := 0
	for us in each:
		total += us
	each.sort()
	return Vector3(total / float(frames), each[frames / 2], each[frames - 1])


# A sound in the middle of a room, a metre up, once the walls have taken it in.
func _sound(room: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = Sounds.stream("spin_click")
	t.add_child(p)
	made.append(p)
	p.global_position = _middle(room, 1.0)
	await t._frames(2)
	return p


func _ears(room: String) -> void:
	camera.global_position = _middle(room, 1.6)
	await t._frames(30)


func _middle(room: String, high: float) -> Vector3:
	var box: AABB = view.rooms[room]
	return Vector3(box.get_center().x, box.position.y + high, box.get_center().z)
