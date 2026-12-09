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
	await _material_audio()
	await _object_contacts()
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
	var bus := AudioServer.get_bus_index(barts_room.bus)
	t.check("a room's bus is turned down by its Amplify effect, which slides across each mix, not by its own volume, which jumps (%.1f dB)" % AudioServer.get_bus_volume_db(bus),
			AudioServer.get_bus_volume_db(bus) == 0.0 and AudioServer.get_bus_effect(bus, 1) is AudioEffectAmplify)
	barts.set_angle(deg_to_rad(80.0))
	var between := false
	var noticed := -1
	for i in 30:   # a door opening sweeps the sound open, it doesn't switch it
		await t.get_tree().process_frame
		var v := walls.through(barts_room)
		between = between or (v.x < shut.x - 0.05 and v.x > SoundWalls.DOOR_OPEN.x + 0.3)
		if noticed < 0 and v.x < shut.x - 0.05:
			noticed = i + 1
	await t._frames(30)
	var open := walls.through(barts_room)
	t.check("open it and the sound comes through (%.1f dB, %.0f Hz)" % [open.x, open.y], open.x <= 8.0 and open.x < shut.x - 6.0 and open.y > shut.y * 4.0)
	t.check("and it glides there rather than jumping", between)
	t.check("a door that moves is noticed straight away (the sound begins to open %d frames on)" % noticed, noticed >= 1 and noticed <= 2)
	barts.set_angle(0.0)

	await _ears("lisas-room")
	var above := walls.through(tv_room)
	t.check("upstairs, a sound in the TV room is much quieter and only its bass comes through (%.1f dB, %.0f Hz)" % [above.x, above.y], above.x >= 22.0 and above.y <= 700.0 and above.x > arch.x + 15.0)
	print("SOUND WALLS through (dB off, low-pass Hz): own room %s, open arch %s, shut door %s, the door open %s, upstairs %s" % [here, arch, shut, open, above])

	await _tv()
	await _carried()
	await _started()
	await _basement()
	await _outdoors()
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
	running.loop = true
	p.stream = running
	p.volume_db = -60.0
	p.play()
	p.global_position = _middle("kitchen", 1.0)
	await t._frames(3)
	t.check("a sound carried into the kitchen goes through the kitchen's walls (%s)" % p.bus, p.bus == &"Walls kitchen")


# A sound that stopped, was carried to another room and started again plays through its new room's
# walls from its first frame (the alarm clock, the phone's beep, the skateboard).
func _started() -> void:
	var p := await _sound("barts-room")
	var running: AudioStreamOggVorbis = Sounds.stream("water_run").duplicate()
	running.loop = true
	p.stream = running
	p.volume_db = -60.0
	p.play()
	await t._frames(3)
	var before := p.bus
	p.stop()
	await t._frames(3)
	p.global_position = _middle("upstairs-hall", 1.0)
	p.play()
	await t.get_tree().physics_frame   # just before the next physics step, the one that starts it
	await t.get_tree().process_frame   # and just after it
	t.check("stopped, carried to the hall and started, a sound plays through the hall's walls at once (%s, then %s)" % [before, p.bus],
			before == &"Walls barts-room" and p.bus == &"Walls upstairs-hall")
	p.stop()


# The basement door at the head of the stairs muffles the basement: the washer behind it shut, and
# heard down the stairs with it open.
func _basement() -> void:
	var door: Door = t._holdable("moving basement door", "kitchen-hallway")
	t.check("the basement door is one of the doors the sound walls follow", door != null and door in walls._doors)
	if door == null:
		return
	var washer := await _sound("basement")
	door.set_angle(0.0)
	await _ears("kitchen-hallway")
	var shut := walls.through(washer)
	door.set_angle(door.high)
	await t._frames(30)
	var open := walls.through(washer)
	door.set_angle(0.0)
	await t._frames(30)
	print("SOUND WALLS the basement from the kitchen hallway: door shut %s, open %s" % [shut, open])
	t.check("the basement behind its shut door is clearly muffled from the kitchen hallway (%.1f dB, %.0f Hz)" % [shut.x, shut.y], shut.x >= 12.0 and shut.y <= 2500.0)
	t.check("and with the door open it comes up the stairs (%.1f dB, %.0f Hz)" % [open.x, open.y], open.x <= 8.0 and open.y > shut.y * 4.0)


# Outside every room (here past the garage's far wall), the nearest room is heard through its outside
# wall, not as if you were in it.
func _outdoors() -> void:
	var garage := await _sound("garage")
	var box: AABB = view.rooms["garage"]
	camera.global_position = Vector3(box.end.x + 1.0, box.position.y + 1.6, box.get_center().z)
	await t._frames(30)
	var outside := view.rooms_at(camera.global_position).is_empty()
	var heard := walls.through(garage)
	print("SOUND WALLS the garage from outside it: %s" % heard)
	t.check("outside every room, the nearest room is heard through its wall (%.1f dB, %.0f Hz; outside every room: %s)" % [heard.x, heard.y, outside],
			outside and heard.x >= 20.0 and heard.y <= 1000.0)


# What it costs: 120 more sounds playing all over the house, the ears standing still, then walking from
# room to room with a door swinging. Printed in the log; it must be well under 0.1 ms a frame.
func _cost() -> void:
	var own := await _spend(144, false)
	var own_sounds := walls._sounds.size()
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
	print("SOUND WALLS cost with the house's own %d sounds: standing still %.1f us a frame on average (median %.0f, most %.0f)" % [own_sounds, own.x, own.y, own.z])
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


# Exercise the same swept knuckle path as the tracked hand, with a real physics collider.
func _material_audio() -> void:
	var house: House = t.app.house
	var oven := t._holdable("moving oven door", "kitchen") as Hinge
	t.check("the split oven door inherits the appliance's metal knock", oven != null and Matter.knock_on(oven.body) == "knock_metal")
	var couch := house.get_node("tv-room").find_child("couch", true, false)
	var found_couch := false
	for solid in house._solids.get_children():
		if solid.has_meta("prop") and solid.get_meta("prop") == couch:
			found_couch = Matter.knock_on(solid) == "knock_cloth"
			break
	t.check("the built couch has the recorded upholstery impact", found_couch)

	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.HAND_WORLD
	var mesh := Node3D.new()
	mesh.set_meta("extras", {"kind": "wall"})
	wall.add_child(mesh)
	wall.set_meta("prop", mesh)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1, 1, 0.2)
	shape.shape = box
	wall.add_child(shape)
	t.add_child(wall)
	wall.global_position = Vector3(60, 1, 60)
	await t._frames(3)
	var tracking := wall.global_transform
	var space := wall.get_world_3d().direct_space_state
	var hand := SurfaceKnocks.new()
	var scene := t.get_tree().current_scene as Node
	var before := scene.get_child_count()
	for z: float in [0.18, 0.14, 0.09, 0.07, 0.09, 0.13]:
		hand.step(space, tracking, Vector3(0, 0, z), 1.0 / 90.0)
	var sound := scene.get_child(-1) as AudioStreamPlayer3D
	t.check("one approach and withdrawal makes one front-door knock at the wall", scene.get_child_count() == before + 1 and sound != null and "door_knock" in sound.stream.resource_path and sound.global_position.distance_to(wall.global_position + Vector3.BACK * 0.1) < 0.02)
	for i in 16:
		hand.step(space, tracking, Vector3(0, 0, 0.19), 1.0 / 90.0)
	hand.step(space, tracking, Vector3(0, 0, 0.09), 1.0 / 90.0)
	t.check("pulling clear and knocking again makes a second impact", scene.get_child_count() == before + 2)
	hand.reset()
	for z: float in [0.30, 0.05, 0.06]:
		hand.step(space, tracking, Vector3(0, 0, z), 1.0 / 90.0)
	t.check("a tracking jump through the wall makes no knock", scene.get_child_count() == before + 2)
	wall.queue_free()
	var fan := Sounds.looping("hood_fan") as AudioStreamWAV
	var tap := Sounds.looping("water_run") as AudioStreamOggVorbis
	t.check("fan and tap repeat in the mixer across the full recording", fan.loop_mode == AudioStreamWAV.LOOP_FORWARD and absf(float(fan.loop_end) / fan.mix_rate - fan.get_length()) < 0.01 and fan.get_length() > 15 and tap.loop and tap.get_length() > 15)


# Check the actual loaded colliders in every room, including scene-built appliance parts.
func _object_contacts() -> void:
	var house: House = t.app.house
	var unresolved: Array[String] = []
	var count := 0
	var by_room := {}
	for obj: Node in house.find_children("*", "CollisionObject3D", true, false):
		var body := obj as CollisionObject3D
		if body.collision_layer & (Layers.HAND_WORLD | Layers.MOVING | Layers.HINGED | Layers.ITEMS) == 0:
			continue
		for owner in body.get_shape_owners():
			if body.is_shape_owner_disabled(owner) or body.shape_owner_get_shape_count(owner) == 0:
				continue
			var shape := body.shape_owner_get_shape_index(owner, 0)
			var part := Matter._struck_part(body, shape)
			var material := Matter.surface(body, shape)
			count += 1
			if Matter.contact_cue(material).is_empty():
				unresolved.append(str(body.get_path()))
			if part and part.get_parent() and part.get_parent().get_parent() == house:
				by_room[str(part.get_parent().name) + "/" + str(part.name)] = material
	print("SURFACES ", count, " collider shapes, unresolved ", unresolved)
	t.check("each touchable house collider has an impact material", count > 500 and unresolved.is_empty())
	for pair in [["garage/floor", "concrete"], ["bathroom/floor", "ceramic"], ["rumpus-room/floor", "carpet"],
			["living-room/fireplace", "concrete"], ["tv-room/couch", "cloth"], ["kitchen/stove", "metal"],
			["front-hall/wall south", "wood"], ["front-porch/driveway", "concrete"]]:
		t.check("%s sounds like %s (got %s)" % [pair[0], pair[1], by_room.get(pair[0])], by_room.get(pair[0]) == pair[1])

	var window := house.get_node("kitchen").find_child("window pane", true, false) as Node3D
	var glass := false
	if window:
		var ray := PhysicsRayQueryParameters3D.create(window.global_position + Vector3.BACK * 0.025, window.global_position + Vector3.FORWARD * 0.025, Layers.HAND_WORLD)
		var hit := window.get_world_3d().direct_space_state.intersect_ray(ray)
		glass = not hit.is_empty() and Matter.knock_on(hit.collider, hit.shape) == "land_glass"
	t.check("a knock at the clear kitchen window meets glass", glass)
	var broom := t._holdable("broom", "kitchen-hallway") as Carried
	if broom:
		var info := House.extras(broom.looks)
		var patches: Array = info.get("contact_boxes", [])
		var names: PackedStringArray = str(info.get("contact_surfaces", "")).split("|")
		var bristles := names.find("cloth")
		var cue := ""
		if bristles >= 0:
			var i := bristles * 6
			var local := Vector3(patches[i] + patches[i + 3], patches[i + 1] + patches[i + 4], patches[i + 2] + patches[i + 5]) * 0.5
			cue = Matter.knock_on(broom.body, 0, "", broom.looks.to_global(local))
		t.check("the bristles on a loose wood broom give a soft impact", cue == "knock_cloth")
	var controller := XRController3D.new()
	t.add_child(controller)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = Vector3.ONE * 0.06
	t.add_child(mesh)
	mesh.global_position = Vector3(60, 2, 61)
	var block := Carried.make(mesh, t, {"material": "wood"})
	for trial in [["wood", "door_knock", false], ["metal", "knock_metal", false], ["cloth", "knock_cloth", true]]:
		var platform := StaticBody3D.new()
		platform.set_meta("surface", trial[0])
		platform.collision_layer = Layers.HAND_WORLD
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(1, 0.08, 1)
		platform.add_child(shape)
		t.add_child(platform)
		platform.global_position = Vector3(60, 1, 61)
		block.body.freeze = true
		block.body.global_position = platform.global_position + Vector3.UP * 0.28
		block.body.linear_velocity = Vector3.ZERO
		await t._frames(4)
		if trial[2]:
			controller.global_transform = block.body.global_transform
			block.holder = controller
			block.taken.emit(controller)
		else:
			block.body.freeze = false
			block.body.linear_velocity = Vector3.DOWN * 2
		var heard := {}
		for i in 17:
			if trial[2]:
				controller.position.y -= 0.025
			await t._frames(1)
			for node in t.get_tree().current_scene.get_children():
				if node is AudioStreamPlayer3D and node.stream and node.global_position.distance_to(platform.global_position) < 0.4:
					heard[node.get_instance_id()] = node.stream.resource_path.get_file()
		t.check("one %s contact from the %s wood block (heard %s)" % [trial[1], "held" if trial[2] else "dropped", heard.values()], heard.size() == 1 and trial[1] in heard.values()[0])
		block.holder = null
		block.body.freeze = true
		platform.queue_free()
		await t._frames(48)
	block.body.queue_free()
	mesh.queue_free()
	controller.queue_free()
