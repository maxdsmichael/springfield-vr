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
	if Settings.pc_detail:
		await _deflected_stream()
	t.check("the sound walls are on, with a bus for each room", walls.on and AudioServer.get_bus_index("Walls tv-room") > 0 and AudioServer.get_bus_index("Walls front-porch") > 0)
	if not walls.on:
		return
	camera = Camera3D.new()
	t.add_child(camera)
	camera.make_current()
	await _reflections()
	await _cup_drops()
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
			AudioServer.get_bus_volume_db(bus) == 0.0 and AudioServer.get_bus_effect(bus, AudioServer.get_bus_effect_count(bus) - 1) is AudioEffectAmplify)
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

	await _shell_boundaries()
	await _partition()
	await _tv()
	await _carried()
	await _started()
	await _treble()
	await _basement()
	await _outdoors()
	await _cost()

	for n in made:
		if is_instance_valid(n):
			n.queue_free()
	camera.queue_free()
	await t._frames(3)


# Sample real built boundaries in both directions. The renderer may admit a
# little extra light at an opening for stereo; stay clear of that edge here.
func _shell_boundaries() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/house.json")).layout
	var render := {}
	var holes := {}
	var pieces := 0
	var opaque_pieces := 0
	var missing: Array[String] = []
	for room: String in view.rooms:
		var shell = walls.shells[room]
		holes[room] = House.RoomOccluder.openings(layout, room)
		var instance: OccluderInstance3D = shell.render_shape(holes[room])
		t.check("the fixed shell in %s supplies sound and render faces" % room, shell.acoustic != null and instance != null)
		if instance == null:
			return
		var shape := instance.occluder as ArrayOccluder3D
		var faces := PackedVector3Array()
		var vertices := shape.vertices
		for i in shape.indices:
			faces.append(vertices[i])
		var mesh := TriangleMesh.new()
		mesh.create_from_faces(faces)
		render[room] = mesh
		instance.free()

		# Include the outside faces, ground floors and top ceilings as well as
		# shared boundaries. Pick a real triangle from each imported shell mesh.
		var scene: Node3D = t.app.house.get_node(NodePath(room))
		for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			if House.extras(part).get("kind", "") not in ["wall", "floor", "ceiling"]:
				continue
			var verts := part.global_transform * part.mesh.get_faces()
			var tested := false
			for i in range(0, verts.size(), 3):
				var normal := (verts[i+1] - verts[i]).cross(verts[i+2] - verts[i])
				if normal.length_squared() < 0.00000001:
					continue
				var center := (verts[i] + verts[i+1] + verts[i+2]) / 3.0
				var offset := normal.normalized() * 0.06
				if not tested:
					if not shell.blocks(center-offset, center+offset):
						missing.append("audio %s" % part.get_path())
					pieces += 1
					tested = true
				var in_opening := false
				for box: AABB in holes[room]:
					if box.has_point(center):
						in_opening = true
						break
				if in_opening:
					continue
				# Mixed-material imports have their own per-surface test below.
				var mat := part.get_active_material(0) as BaseMaterial3D
				if part.mesh.get_surface_count() == 1 and mat and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
					opaque_pieces += 1
					if mesh.intersect_segment(scene.to_local(center-offset), scene.to_local(center+offset)).is_empty():
						missing.append("render %s" % part.get_path())
				break
	print("SHELL MESHES ", pieces, " physical pieces, ", opaque_pieces, " opaque pieces sampled outside opening clearances, missing ", missing)
	t.check("every imported structural mesh contributes to the physical shell", pieces > 0 and missing.is_empty())

	var failures: Array[String] = []
	var checked := 0
	for a: String in view.rooms:
		for b: String in view.rooms:
			if b <= a or layout.yards.has(a) or layout.yards.has(b):
				continue
			var one: AABB = view.rooms[a]
			var two: AABB = view.rooms[b]
			for axis in 3:
				var low := one.position.max(two.position)
				var high := one.end.min(two.end)
				var u := (axis + 1) % 3
				var v := (axis + 2) % 3
				if low[axis] - high[axis] < -0.01 or low[axis] - high[axis] > SoundWalls.TOUCH or high[u] - low[u] < 0.3 or high[v] - low[v] < 0.3:
					continue
				for fu: float in [0.18, 0.5, 0.82]:
					for fv: float in [0.18, 0.5, 0.82]:
						var mid := (low + high) * 0.5
						mid[u] = lerpf(low[u], high[u], fu)
						mid[v] = lerpf(low[v], high[v], fv)
						var clearance := Vector3.ZERO
						clearance[axis] = (low[axis] - high[axis]) * 0.5 + 0.4
						var near := mid - clearance
						var far := mid + clearance
						var passage := false
						for hole: AABB in holes[a] + holes[b]:
							if hole.grow(0.02).intersects_segment(near, far) != null:
								passage = true
								break
						if passage:
							continue
						checked += 1
						var audible: bool = walls.shells[a].blocks(near, far) or walls.shells[b].blocks(near, far)
						var visible: bool = not render[a].intersect_segment(near, far).is_empty() or not render[b].intersect_segment(near, far).is_empty()
						if not audible or not visible:
							failures.append("%s/%s %s sound=%s visual=%s" % [a,b,mid,audible,visible])
	print("SHELL COVERAGE ", checked, " solid boundary samples across ", view.rooms.size(), " rooms; gaps ", failures)
	t.check("solid shared walls, floors and ceilings cover the sampled room boundaries", checked > 200 and failures.is_empty())

	var apertures: Array = layout.portals.duplicate()
	for window: Dictionary in layout.windows:
		apertures.append({"rooms": [window.room], "box": window.box})
	var blocked: Array[String] = []
	for opening: Dictionary in apertures:
		var raw: Array = opening.box
		var lo := Vector3(raw[0][0], raw[0][1], raw[0][2])
		var hi := Vector3(raw[1][0], raw[1][1], raw[1][2])
		var center := (lo + hi) * 0.5
		var axis := (hi - lo).min_axis_index()
		var across := Vector3.ZERO
		across[axis] = (hi[axis] - lo[axis]) * 0.5 + 0.025
		for room: String in opening.rooms:
			var scene: Node3D = t.app.house.get_node(NodePath(room))
			var near := center - across
			var far := center + across
			if walls.shells[room].blocks(near, far) or not render[room].intersect_segment(scene.to_local(near), scene.to_local(far)).is_empty():
				blocked.append("%s at %s" % [room,center])
	print("SHELL OPENINGS ", apertures.size(), " declared openings; obstructions ", blocked)
	t.check("the fixed shell leaves each declared passage and window open", blocked.is_empty())

	var fireplace: Node = t._behaviour("fireplace")
	var living: AudioStreamPlayer3D = fireplace._crackle
	t.check("the fireplace crackles at its coals in the living room", walls.room_of(living.global_position) == "living-room" and living.global_position.is_equal_approx(fireplace.coals_world()))
	for tap: Node in t.app.house.behaviours:
		if tap.has_method("_set_flow") and tap.get("water") is Water:
			var water: Water = tap.water
			if water.flow == 0.0:
				t.check("an idle tap keeps its emitter at the spout", water._sound.global_position.is_equal_approx(water.global_position))
	var upper: AABB = view.rooms["parents-bedroom"]
	# Four centimetres above the upstairs floor was also inside the lower room's visual margin.
	camera.global_position = Vector3(upper.get_center().x, upper.position.y + 0.04, upper.get_center().z)
	await t._frames(30)
	var heard := walls.through(living)
	print("SHELL UPSTAIRS living room: ", heard.x, " dB off, ", heard.y, " Hz")
	t.check("the upstairs floor keeps the living room muffled at the seam", walls._ears == ["parents-bedroom"] and heard.x >= 20.0 and heard.y < 1200.0)
	for portal: Dictionary in view.portals:
		t.check("every declared moving barrier resolved", not portal.missing_barrier)


# Renaming and nesting a fixed wall cannot change what it blocks. The two
# speakers share their normal electronics but only one is behind this partition.
func _partition() -> void:
	var room := "living-room"
	var old_shell = walls.shells[room]
	var root := Node3D.new()
	t.add_child(root)
	root.position = _middle(room, 1.4)
	var group := Node3D.new()
	root.add_child(group)
	group.rotation.y = 0.4
	var wall := MeshInstance3D.new()
	wall.name = "Any artist label"
	wall.set_meta("extras", {"kind": "wall", "behaviour": "fixed fixture"})
	wall.mesh = BoxMesh.new()
	wall.mesh.size = Vector3(1.4, 1.2, 0.08)
	group.add_child(wall)
	var shell := House.RoomOccluder.new(root)
	walls.shells[room] = shell
	var empty: Array[AABB] = []
	var render := shell.render_shape(empty)
	t.check("a nested wall with an arbitrary label supplies a visual occluder", render != null)
	if render:
		render.free()
	# Opaque and transparent surfaces can belong to the same mesh.
	var mixed := ArrayMesh.new()
	for x: float in [-1.0, 1.0]:
		var vertices := PackedVector3Array([Vector3(x-0.25, -0.25, 0), Vector3(x+0.25, -0.25, 0), Vector3(x, 0.25, 0)])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		mixed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mixed.surface_set_material(1, glass)
	var sample := MeshInstance3D.new()
	sample.mesh = mixed
	sample.set_meta("extras", {"kind": "wall"})
	var fixture := Node3D.new()
	t.add_child(fixture)
	fixture.add_child(sample)
	var mixed_shell := House.RoomOccluder.new(fixture)
	var mixed_render := mixed_shell.render_shape(empty)
	t.check("a mixed wall keeps exactly its opaque render triangle and both acoustic faces", mixed_render != null and mixed_render.occluder.get_indices().size() == 3 and mixed_shell.acoustic.get_faces().size() == 6)
	if mixed_render:
		mixed_render.free()
	fixture.free()

	var custom := &"Partition test speaker"
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, custom)
	camera.global_position = group.to_global(Vector3(0, 0, -0.45))
	await t._frames(30)
	var sources: Array[AudioStreamPlayer3D] = []
	for z: float in [0.45, -0.3]:
		var p := AudioStreamPlayer3D.new()
		p.bus = custom
		t.add_child(p)
		p.global_position = group.to_global(Vector3(0, 0, z))
		walls.place(p)
		sources.append(p)
	var blocked := walls.through(sources[0])
	var clear := walls.through(sources[1])
	t.check("one partition muffles only the speaker behind it", blocked.x >= SoundWalls.PARTITION.x and clear.x < 0.5 and blocked.y < clear.y)
	sources[0].global_position = sources[1].global_position
	await t._frames(3)
	t.check("a speaker carried past the partition returns to its own bus", sources[0].bus == custom and walls.through(sources[0]).x < 0.5)
	for p in sources:
		p.free()
	var filtered := AudioServer.get_bus_index(SoundWalls.LOCAL_PREFIX + custom)
	if filtered > 0:
		AudioServer.remove_bus(filtered)
	AudioServer.remove_bus(AudioServer.get_bus_index(custom))
	walls.shells[room] = old_shell
	root.free()


# The TV turned down is barely heard, if at all, in Lisa's room over it; turned right up, a murmur.
func _tv() -> void:
	var tv: Node = t._behaviour("tv", "tv-room")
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


# A quiet sound near you keeps its treble: Godot would dull it for being quiet. Behind a shut door it is dull all
# the same, because the walls do that. Far off in the open, only the air takes a little. A loop ends on its last sample
# and meets its beginning.
func _treble() -> void:
	var door: Door = t._holdable("upstairs hall door", "barts-room")
	door.set_angle(0.0)
	await _ears("barts-room")
	var near := Sounds.play("tape_tick", camera.global_position + Vector3(0.0, 0.0, -0.4), -30.0)
	var here := walls.through(near)
	t.check("a very quiet tick beside your ear keeps its treble (%.2f dB off it, low-pass at %.0f Hz)" % [near.attenuation_filter_db, here.y],
			near.attenuation_filter_db > -0.1 and here.y >= 19000.0)
	near.queue_free()
	var own := await _sound("barts-room")
	t.check("so does a player that a script made itself (%.2f dB)" % own.attenuation_filter_db, own.attenuation_filter_db == 0.0)
	await _ears("upstairs-hall")
	var behind := walls.through(own)
	t.check("and behind the shut door it is dull (low-pass at %.0f Hz)" % behind.y, behind.y <= 2500.0)
	var far := Sounds.play("tape_tick", camera.global_position + Vector3(30.0, 0.0, 0.0))
	t.check("the air takes 3 dB of treble at 30 m (%.2f dB)" % far.attenuation_filter_db, absf(far.attenuation_filter_db + 3.0) < 0.1)
	far.queue_free()
	var fan := Sounds.looping("hood_fan") as AudioStreamWAV
	t.check("a loop ends on its last sample, not one past it (%d)" % fan.loop_end, fan.loop_end == roundi(fan.get_length() * fan.mix_rate) - 1)
	var cloth := Sounds.looping("pool_roll") as AudioStreamWAV   # a quarter of a second long, and its recording does not close
	var step := absi(cloth.data.decode_s16((cloth.loop_end - 1) * 2) - cloth.data.decode_s16(0))
	t.check("a very short loop runs from its end into its beginning without a jump (%d of 32768)" % step, step < 400)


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
func _reflections() -> void:
	for name: String in view.rooms:
		t.check(name + " has the right indoor or outdoor response", walls.responses.has(name) != view._yards.has(name))
	if not walls.responses.has("half-bath"):
		return
	var bath: SoundWalls.RoomReverb = walls.responses["half-bath"]
	var bus := AudioServer.get_bus_index("Walls half-bath")
	var cut := AudioServer.get_bus_effect_count(bus) - 2
	t.check("one shared return precedes wall transmission", AudioServer.get_bus_effect(bus, cut - 1) == bath.tail and
			AudioServer.get_bus_effect(bus, cut) is AudioEffectLowPassFilter and bath.tail.dry == 1.0)
	t.check("PC adds two early reflections", (bath.early != null) == Settings.pc_detail and
			(cut == 2 if Settings.pc_detail else cut == 1))
	var door: Door = t._holdable("kitchen hallway door", "half-bath")
	var shut := bath.rt60
	var wet := bath.tail.wet
	door.set_angle(deg_to_rad(30))
	await t._frames(40)
	var partial := bath.rt60
	door.set_angle(deg_to_rad(90))
	await t._frames(45)
	t.check("the opening still grows past the transmission threshold", shut > partial and partial > bath.rt60 and wet > bath.tail.wet)
	door.set_angle(0.0)
	await t._frames(55)
	t.check("closing restores the return and the room sleeps", absf(shut - bath.rt60) < 0.001 and bath not in walls._changing)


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
	wall.set_meta("surface", "plastic")
	var controller := XRController3D.new()
	t.add_child(controller)
	for wet in [false, true, false]:
		controller.set_meta("wet_until_ms", Time.get_ticks_msec() + Water.DAMP_MS if wet else 0)
		hand.reset()
		before = scene.get_child_count()
		for z: float in [0.18, 0.14, 0.09, 0.07, 0.09, 0.13]:
			hand.step(space, tracking, Vector3(0, 0, z), 1.0 / 90.0, Vector3.INF, Vector3.INF, controller)
		sound = scene.get_child(-1) as AudioStreamPlayer3D
		var cue := "bop_hit_2" if wet and Settings.pc_detail else "knock_plastic"
		t.check("one %s on plastic with a %s hand" % [cue, "wet" if wet else "dry"],
				scene.get_child_count() == before + 1 and sound and cue in sound.stream.resource_path)
	controller.queue_free()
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
			["front-hall/wall south", "wood"], ["front-porch/driveway", "concrete"], ["front-hall/floor", "carpet"],
			["dining-room/floor", "carpet"], ["kitchen-hallway/floor", "carpet"], ["front-porch/threshold front", "concrete"], ["back-yard/threshold patio", "concrete"]]:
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
	# The dummy mixer runs in real time even during accelerated physics tests.
	# Separate the drops so a previous take finishing cannot count as a new hit.
	var station := Vector3(60, 1, 61)
	for trial in [["wood", "door_knock", false], ["metal", "knock_metal", false], ["cloth", "knock_cloth", true]]:
		var platform := StaticBody3D.new()
		platform.set_meta("surface", trial[0])
		platform.collision_layer = Layers.HAND_WORLD
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(1, 0.08, 1)
		platform.add_child(shape)
		t.add_child(platform)
		platform.global_position = station
		station.x += 2.0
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
		var recording := Haptics.recording
		if trial[2]:
			Haptics.clear_recorded()
			Haptics.recording = true
		for i in 17:
			if trial[2]:
				controller.position.y -= 0.025
			await t._frames(1)
			for node in t.get_tree().current_scene.get_children():
				if node is AudioStreamPlayer3D and node.stream and node.global_position.distance_to(platform.global_position) < 0.4:
					heard[node.get_instance_id()] = node.stream.resource_path.get_file()
		t.check("one %s contact from the %s wood block (heard %s)" % [trial[1], "held" if trial[2] else "dropped", heard.values()], heard.size() == 1 and trial[1] in heard.values()[0])
		if trial[2]:
			if Settings.pc_detail:
				var pulses := Haptics.recorded.filter(func(p: Dictionary): return p.hand == controller)
				t.check("cloth cushions the held block without a second hard thud",
						pulses.size() == 1 and pulses[0].frequency == 109.0 and pulses[0].strength < 0.32)
			Haptics.recording = recording
			Haptics.clear_recorded()
		block.holder = null
		block.body.freeze = true
		if trial[0] == "wood":
			_wet_landings(block, platform)
		platform.queue_free()
		await t._frames(48)
	block.body.queue_free()
	mesh.queue_free()
	controller.queue_free()


# Match two strikes at the same speed, one in the puddle and one on dry wood beside it.
func _wet_landings(block: Carried, platform: StaticBody3D) -> void:
	var at := platform.global_position + Vector3(0.25, 0.04, 0)
	var pool := Water.place_puddle(t, at, 0.035, Water.COLOUR, platform)
	var scene := t.get_tree().current_scene as Node
	var before := scene.get_child_count()
	for point: Vector3 in [at, at + Vector3.LEFT * 0.5]:
		block.body.global_position = point + Vector3.UP * 0.03
		block.sound_impact(platform, point, 2.0)
	var extra := int(Settings.pc_detail)
	t.check("a block hitting a spill adds one water impact only at the wet spot",
			scene.get_child_count() == before + 2 + extra and (not Settings.pc_detail or
			"puddle_splash_1" in scene.get_child(before).stream.resource_path and scene.get_child(before).global_position.distance_to(at) < 0.02))
	t.check("only PC tabletop water gets a moving crest", (pool in Water._pool.rippling) == Settings.pc_detail)
	var wet := scene.get_child(-2) as AudioStreamPlayer3D
	var damp := scene.get_child(-1) as AudioStreamPlayer3D
	var moved := at + Vector3.LEFT * 0.5
	t.check("the wet corner travels with the block and the other end stays dry",
			block.wet_at(moved) == Settings.pc_detail and not block.wet_at(moved + Vector3.LEFT * 0.15))
	block._wet_until_ms = Time.get_ticks_msec() - 1
	block.body.global_position = moved + Vector3.FORWARD * 0.25 + Vector3.UP * 0.03
	block.sound_impact(platform, moved + Vector3.FORWARD * 0.25, 2.0)
	var dry := scene.get_child(-1) as AudioStreamPlayer3D
	t.check("the wood is audible under water, muffled while damp and back to full level when dry",
			wet and damp and dry and "door_knock" in wet.stream.resource_path and "door_knock" in dry.stream.resource_path
			and "door_knock" in damp.stream.resource_path and is_equal_approx(dry.volume_db - wet.volume_db, 6.0 if Settings.pc_detail else 0.0)
			and is_equal_approx(dry.volume_db - damp.volume_db, 4.0 if Settings.pc_detail else 0.0))
	for i in range(before, scene.get_child_count()):
		scene.get_child(i).queue_free()
	WaterDrain.record_wiped(pool.water)
	pool.queue_free()
	t.check("wiping a pool clears the sound at once", not Water.spilled_at(at))


# Slide the same compound prop under the tap. The first impact changes with the
# material under the stream, while the runoff continues falling into a steel sink.
func _deflected_stream() -> void:
	var sink := Node3D.new()
	sink.set_meta("extras", {"material": "metal"})
	t.add_child(sink)
	sink.position = Vector3(62, 1, 62)
	var basin := Vessel.basin(sink, AABB(Vector3(-1, 0, -1), Vector3(2, 0.2, 2)))
	var prop := MeshInstance3D.new()
	prop.mesh = BoxMesh.new()
	prop.mesh.size = Vector3(0.5, 0.04, 0.1)
	prop.set_meta("extras", {"material": "wood", "contact_boxes": [0, -0.04, -0.1, 0.26, 0.04, 0.1], "contact_surfaces": "metal"})
	sink.add_child(prop)
	prop.position = Vector3(0.15, 0.4, 0)
	var board := Carried.make(prop, sink)
	var tap := Water.new()
	sink.add_child(tap)
	tap.position.y = 0.7
	await t._frames(3)
	tap.flow = 1.0
	await t._frames(3)
	var first := tap._deflection_sound
	var spot := sink.global_position + Vector3.UP * 0.42
	t.check("water patters on wood before falling into the metal basin", first.playing and first.stream == Sounds.looping("water_wood")
			and first.global_position.distance_to(spot) < 0.01 and tap._sound.playing and tap._sound.stream == Sounds.looping("water_run")
			and tap._sound.global_position.y < spot.y - 0.3 and basin.water > 0.0)
	t.check("rinsing the wood leaves the far handle dry", board.wet_at(spot) and not board.wet_at(spot + Vector3.RIGHT * 0.3))
	var lower_db := tap._sound.volume_db
	board.body.position.x = -0.15
	await t._frames(3)
	t.check("the same stream now hits metal", first.stream == Sounds.looping("water_pan") and board.wet_at(spot))
	board.body.position.x = -0.55
	await t._frames(3)
	t.check("moving clear leaves only the basin at its full volume", not first.playing and tap._sound.playing and tap._sound.volume_db > lower_db)
	t.check("the wet end travels with the prop", board.wet_at(spot + Vector3.LEFT * 0.4) and not board.wet_at(spot))
	board.tidy()
	t.check("tidying also dries a rinsed prop", not board.wet_at(spot + Vector3.RIGHT * 0.3))
	await t._frames(3)
	tap.flow = 0.0
	t.check("the tap stops both stream sounds and sleeps", not first.playing and not tap._sound.playing and not tap.is_physics_processing()
			and first.position == Vector3.ZERO and tap._sound.position == Vector3.ZERO)
	basin.tidy()
	sink.queue_free()


# Exercise the real rack glass, the tile and the overlapping safety slab.
func _cup_drops() -> void:
	var glass: Carried = t._holdable("Loose cup", "kitchen")
	var floor_spot := glass.body.global_position + Vector3.BACK
	floor_spot.y = 0.0
	camera.global_position = floor_spot + Vector3.UP * 1.6
	await t._frames(20)
	t.check("soft surfaces still absorb a glass landing", Matter.contact_cue("carpet", "glass") == "knock_cloth"
			and Matter.contact_cue("grass", "glass") == "land_soft")
	for trial in [[0.13, "land_glass"], [0.85, "drop_glass"], [1.55, "break_glass"]]:
		glass.tidy()
		glass.seat = null
		glass.body.global_position = floor_spot + Vector3.UP * trial[0]
		glass.body.linear_velocity = Vector3.ZERO
		glass.body.freeze = false
		glass.body.sleeping = false
		var heard := {}
		var previous := t.get_tree().current_scene.get_children()
		for i in 58:
			await t._frames(1)
			for p in t.get_tree().current_scene.get_children():
				if p is AudioStreamPlayer3D and p.stream and p not in previous and p.global_position.distance_to(floor_spot) < 0.2:
					heard[p.get_instance_id()] = [p.stream.resource_path.get_file(), p.bus]
		var one: Array = heard.values()[0] if heard.size() == 1 else []
		t.check("glass dropped %.2f m onto kitchen tile plays one %s in the kitchen (%s)" % [trial[0], trial[1], heard.values()],
				not one.is_empty() and one[0].begins_with(trial[1]) and one[1] == &"Walls kitchen"
				and glass.broken == (trial[1] == "break_glass"))
	glass.tidy()
