# The TV room's own test, run by tests/test_house.gd (see README.md here): the volume knobs on the TV
# and the record player, the TV's remote on the couch's arm, and sitting on the couch. It leaves the
# player standing at the start, as the room tests after it expect.
extends RefCounted

const ROOM := "tv-room"
const PhoneLift := preload("res://tests/phone_lift.gd")


func run(t: Node) -> void:
	var tv: Node = _mine(t, "tv")
	var records: Node = _mine(t, "record_player")
	t.check("the TV and the record player have their behaviours", tv != null and records != null)
	if tv == null or records == null:
		return
	if Settings.pc_detail:
		_pc_lighting(t, tv)
		_pc_furniture(t, tv)
	_antenna_shapes(t, tv)
	_round_arches(t)
	await _volume_knob(t, "the TV's", tv.volume_knob, tv.feed, Vector3(0.03, 0, 0))
	await _volume_knob(t, "the record player's", records.volume_knob, records.feed, Vector3(0, -0.008, 0.02))
	await _remote(t, tv)
	await _phone_to_ear(t)
	var player: Player = t.app.player
	var stick := player.stick
	await _sit(t, tv)
	await _sit_holding(t, tv)
	await _carry_tv(t, tv)
	await _record_lid_and_vhs_eject(t, tv, records)
	await _show_record(t, records)
	await _glow_and_outside(t, tv)
	await t._room_light(ROOM)
	player.stick = stick
	player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
	await t._frames(5)
	var feet := player.body.global_position
	t.check("back at the start, standing (feet at %s)" % feet, not player.seated and player.body.enabled
			and feet.distance_to(t.app.house.spawn_at) < 0.02 and absf(player.head.position.y - 1.6) < 0.001)


# The inner side of an arch is cut in flat strips. Their corners have the normals of the true curve, so it is lit as one
# round face; the walls round it keep their flat ones.
func _round_arches(t: Node) -> void:
	var walls := 0
	for wall: MeshInstance3D in t.app.house.get_node(ROOM).find_children("wall *", "MeshInstance3D", true, false):
		var bent := 0
		for surface in wall.mesh.get_surface_count():
			var arrays := wall.mesh.surface_get_arrays(surface)
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for i in range(0, corners.size(), 3):
				if normals[corners[i]].dot(normals[corners[i + 1]]) < 0.999 or normals[corners[i]].dot(normals[corners[i + 2]]) < 0.999:
					bent += 1
		walls += 1 if bent == 32 else 0   # 16 strips of two triangles
	t.check("the three arches of the TV room are lit as smooth curves (%d are)" % walls, walls == 3)


# The set's light on the room: the steady blue-white without a glow track; with one (tools/media.py), it
# follows the picture, most of the way at once to a bright cut, less of the way back down. Seen from the
# yards through the windows, the TV room is drawn as it is while the set is on, picture and light, and the
# set plays on. Off, the far window is the glass's painted room again.
func _glow_and_outside(t: Node, tv: Node) -> void:
	var house: Node = t.app.house
	var view: RoomView = house.view
	var room: Node3D = tv.get_meta("room")
	var camera := Camera3D.new()
	camera.fov = 90.0
	t.add_child(camera)
	camera.make_current()
	camera.look_at_from_position(Vector3(3.6, 1.6, -2.3), tv.screen_middle())   # in the TV room, facing the set
	house.light(room, false)   # its light shows most in the dark
	var glow := func() -> Color: return house._room_glows.get(room, {}).get("tv", Color.BLACK)
	if tv.on:
		tv._power()
	tv._power()
	await _until_playing(t, tv)
	await t._frames(30)
	t.check("with no glow track beside the episode, the set lights the room the steady blue-white (%s)" % glow.call(),
			tv.on and tv._track.is_empty() and glow.call() == tv.GLOW)
	if Settings.pc_detail:
		var spill := tv.screen.get_node("ScreenLight") as SpotLight3D
		t.check("the set casts blue light in front of its screen", spill.visible and spill.light_color.b > spill.light_color.r
				and -spill.global_basis.z.normalized().dot(tv._screen_plane().normal) > 0.99)

	# A copy of the episode with a glow track beside it: dark for its first half, then a cut to a bright shot.
	var original := String(tv.seasons[tv.season][tv.episode])
	var copy := "user://glow-test/" + original.get_file()
	DirAccess.make_dir_recursive_absolute(copy.get_base_dir())
	DirAccess.copy_absolute(tv.seasons[tv.season][tv.episode], copy)
	var track := PackedByteArray()
	for i in tv.GLOW_RATE:
		track.append_array([16, 18, 30] if i < tv.GLOW_RATE / 2 else [250, 250, 250])
	var file := FileAccess.open(copy.get_basename() + ".glow", FileAccess.WRITE)
	file.store_buffer(track)
	file.close()
	var kept: Dictionary = tv.seasons
	# Cut power during the snow, then turn the knob while the next
	# decoder is still detached. Only the last channel may reach the tube.
	tv._tune()
	tv._snow(0.09)
	var cancelled: Node = tv._cue.player
	tv._power()
	if Settings.pc_detail:
		t.check("cutting power removes the projected light", not tv.screen.get_node("ScreenLight").visible)
	await t._frames(30)
	t.check("a tune interrupted by power off cannot start playing in the dark",
		not tv.on and not tv.video.is_playing() and tv._cue == null and not is_instance_valid(cancelled))
	tv.seasons = {1: [original, copy]}
	tv._power()
	tv.episode = 0
	tv._tune()
	tv._snow(0.09)
	var skipped: Node = tv._cue.player
	tv._step("episode", 1)
	await _until_playing(t, tv)
	t.check("rapid tuning discards the first decoder and connects just the selected channel to the speaker",
		not is_instance_valid(skipped) and tv._cue == null and tv.video.is_playing() and tv.video.stream.file == copy
		and tv.video.bus == tv.feed.bus and tv.feed.source == tv.video and tv.episode == 1)
	t.check("beside the episode, its glow track is read (%d bytes)" % tv._track.size(), tv._track == track)
	tv.video.paused = true
	# One sample at a time, where the picture is: the set's own frames sample nothing meanwhile.
	var sample := func(at: float) -> Color:
		tv.video.stream_position = at
		tv._glow_wait = 0.0
		tv._follow_picture(0.0)
		tv._glow_wait = 99.0
		return glow.call()
	var dark: Color
	for i in 6:
		dark = sample.call(0.2)
	var bright: Color = tv._light_of(Color8(250, 250, 250))
	var cut: Color = sample.call(0.75)
	t.check("a cut to a bright shot: the room's light jumps most of the way at once, blue-white (%s to %s)" % [dark, cut],
			dark.get_luminance() < 0.06 and cut.get_luminance() - dark.get_luminance() > 0.8 * (bright.get_luminance() - dark.get_luminance()) and cut.b > cut.r)
	for i in 6:
		sample.call(0.75)
	var top: Color = glow.call()
	var back: Color = sample.call(0.2)
	t.check("back to a dark one, it eases down (%.3f to %.3f)" % [top.get_luminance(), back.get_luminance()],
			back.get_luminance() < top.get_luminance() and back.get_luminance() > 0.4 * top.get_luminance())

	# From outside. The TV room's window looks onto the back yard; the patio door beside it too. From the
	# front lawn the TV room shows through the living room's bay window and its arch. The set faces east, and
	# all three openings are east of its screen. A visible live screen must survive the distance fade.
	view.set_window_tiers(RoomView.GAME_TIERS)
	var pane: Array = room.find_children("pane_surface", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return m.get_meta("window_pane", false))
	var clear := func() -> bool: return pane.all(func(m: MeshInstance3D) -> bool:
		return m.material_override.get_shader_parameter("screen_plane") != Vector4.ZERO and m.material_override.get_shader_parameter("has_interior") == 1.0)
	t.check("on, its window glass in front of the screen fades to no painted room with distance, yet keeps it for slants and high sills (%d panes)" % pane.size(),
			not pane.is_empty() and clear.call())
	for spot: Array in [["the back yard, 8 m from the TV room's window", Vector3(1.75, 1.6, -13.0), Vector3(1.75, 1.3, -4.66)],
			["the back yard, through the patio door from across the lawn", Vector3(7.5, 1.6, -11.5), Vector3(3.45, 1.2, -4.7)],
			["the front lawn, through the living room", Vector3(2.0, 1.5, 9.5), Vector3(1.9, 1.2, 0.1)]]:
		if not view.rooms.has("back-yard") or not view.rooms.has("front-porch"):
			break
		camera.look_at_from_position(spot[1], spot[2])
		tv.video.stream_position = 0.05   # the test episode lasts a second: well before its end
		tv.video.paused = false
		await t._frames(3)
		var from: float = tv.video.stream_position
		await t._frames(10)
		tv.video.paused = true
		for i in 6:
			dark = sample.call(0.2)
		cut = sample.call(0.75)
		view.settle()   # what went out of view a moment ago is put away, so only what this view draws is counted
		var surfaces := _surfaces(room)   # what drawing the TV room from out here costs: a draw for each surface, about
		print("PERF TV outside %s: tv-room surfaces drawn %d" % [spot[0], surfaces])
		t.check("from %s the set is drawn, playing (%.2f s to %.2f s), and its light follows the picture (%.3f to %.3f)" % [spot[0], from, tv.video.stream_position, dark.get_luminance(), cut.get_luminance()],
				view.drawn.has("room tv-room") and (tv.screen.layers & ~RoomView.PARKED) != 0 and tv.video.stream_position != from and cut.get_luminance() > dark.get_luminance() + 0.1)
	# On the front porch, by the door, the TV room can't be seen: the set plays on, and its light stays, but
	# the room isn't painted again for nobody.
	camera.look_at_from_position(Vector3(5.5, 1.6, 6.6), Vector3(5.5, 1.4, 4.0))
	await t._frames(3)
	var before: Color = sample.call(0.2)
	var unseen: Color = sample.call(0.75)
	tv.video.stream_position = 0.05
	tv.video.paused = false
	var at: float = tv.video.stream_position
	await t._frames(10)
	t.check("on the front porch, with the TV room out of sight, the set plays on (%.2f s to %.2f s) and still lights its room, unpainted (%s)" % [at, tv.video.stream_position, unseen],
			not view.drawn.has("room tv-room") and tv.on and tv.video.stream_position != at and unseen != Color.BLACK and unseen == before)
	# Still out of sight, on to an episode with no glow track (one copied over before tracks, or not named
	# SxxEyy): the room's light goes back to the steady blue-white at once, not the last tracked frame's.
	var stale: Color = glow.call()
	tv.seasons = {1: [original]}
	tv.season = 1
	tv.episode = 0
	tv._tune()
	await _until_playing(t, tv)
	t.check("changing out of sight to an episode with no glow track, the room's light is the steady blue-white again (%s to %s)" % [stale, glow.call()],
			not view.drawn.has("room tv-room") and tv._track.is_empty() and stale != tv.GLOW and glow.call() == tv.GLOW)

	await _live_where_seen(t, tv, room, pane)

	tv._power()
	camera.look_at_from_position(Vector3(1.75, 1.6, -13.0), Vector3(1.75, 1.3, -4.66))
	await t._frames(3)
	view.settle()
	t.check("switched off, from the far back yard the TV room is the glass's painted room again", not view.drawn.has("room tv-room") and view.impostor_rooms.has("tv-room")
			and pane.all(func(m: MeshInstance3D) -> bool: return m.material_override.get_shader_parameter("screen_plane") == Vector4.ZERO))
	view.set_window_tiers("full")
	await t._frames(3)
	view.settle()
	t.check("with the unlimited comparison level, from there the TV room is drawn as itself though its set is off, and its glass paints no room",
			view.drawn.has("room tv-room") and view.impostor_rooms.is_empty() and not pane.is_empty()
			and pane.all(func(m: MeshInstance3D) -> bool: return m.material_override.get_shader_parameter("fade_start") >= 1000.0))
	view.set_window_tiers(RoomView.GAME_TIERS)
	tv.seasons = kept
	house.light(room, true)
	DirAccess.remove_absolute(copy)
	DirAccess.remove_absolute(copy.get_basename() + ".glow")
	camera.queue_free()
	await t._frames(2)


# A live room is drawn from afar only where its screen can be seen (RoomView.set_live): through a window in front
# of the screen, from in front of it. The rumpus room's set faces south, away from its back window onto the back
# yard, so switching it on too costs nothing there; and from the back yard's west corner, behind the plane of the
# TV room's screen, the TV room is the painted room again though its set is on.
func _live_where_seen(t: Node, tv: Node, room: Node3D, pane: Array) -> void:
	var house: House = t.app.house
	var view: RoomView = house.view
	var rumpus: Node = null
	for b: Node in house.behaviours:
		if b.get_script().resource_path == "res://behaviours/tv.gd" and b.get_meta("room").name == "rumpus-room":
			rumpus = b
	if rumpus == null or not view.rooms.has("back-yard"):
		return
	var rumpus_room: Node3D = rumpus.get_meta("room")
	var back: Array = rumpus_room.find_children("pane_surface", "MeshInstance3D", true, false).filter(func(m: Node3D) -> bool:
		return m.get_meta("window_pane", false) and m.global_position.z < -6.5)   # its north window, onto the back yard
	if not rumpus.on:
		rumpus._power()
	var camera := t.get_viewport().get_camera_3d()
	camera.look_at_from_position(Vector3(8.0, 1.6, -15.0), Vector3(7.0, 1.2, -5.0))   # 9 m out in the back yard
	await t._frames(3)
	view.settle()
	t.check("with both sets on, from 9 m out in the back yard the TV room is drawn (%d surfaces) and the rumpus room, its set facing away, is not (%d)" % [_surfaces(room), _surfaces(rumpus_room)],
			view.drawn.has("room tv-room") and not view.drawn.has("room rumpus-room") and view.live.has("rumpus-room") and _surfaces(rumpus_room) < 20)
	t.check("and the rumpus room's back window keeps its painted room at a distance (%d panes)" % back.size(),
			not back.is_empty() and back.all(func(m: MeshInstance3D) -> bool: return m.material_override.get_shader_parameter("screen_plane") == Vector4.ZERO))
	camera.look_at_from_position(Vector3(-2.0, 1.6, -17.5), Vector3(4.0, 1.2, -5.0))   # the west corner: behind the TV room's screen
	await t._frames(3)
	view.settle()
	t.check("from the back yard's west corner, behind the TV room's screen, neither room is drawn (%d, %d surfaces)" % [_surfaces(room), _surfaces(rumpus_room)],
			not view.drawn.has("room tv-room") and not view.drawn.has("room rumpus-room") and view.impostor_rooms.has("tv-room"))
	rumpus._power()
	t.check("switched off, the rumpus room is no longer live", not view.live.has("rumpus-room"))


# The surfaces of a room on their layers now: about one draw each.
static func _surfaces(room: Node3D) -> int:
	var count := 0
	for mi: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
		if (mi.layers & ~RoomView.PARKED) != 0 and mi.is_visible_in_tree() and mi.mesh != null:
			count += mi.mesh.get_surface_count()
	return count


func _pc_furniture(t: Node, tv: Node) -> void:
	var previous := Engine.physics_ticks_per_second
	var steps := Engine.max_physics_steps_per_frame
	for rate: float in [72.0, 80.0, 89.99, 0.0]:
		t.app._pc_rate(rate)
		var expected := 2 * roundi(rate) if rate else 180
		t.check("PC contacts at %.2f Hz use %d steps per second" % [rate, expected],
				Engine.physics_ticks_per_second == expected and Engine.max_physics_steps_per_frame == 4)
	Engine.physics_ticks_per_second = previous
	Engine.max_physics_steps_per_frame = steps
	var room: Node3D = tv.get_meta("room")
	for key in ["tv", "stereo shelf", "speaker left", "speaker right", "lamp shade", "side table with lamp and phone"]:
		var part := room.find_child(key, true, false) as MeshInstance3D
		t.check("the detailed %s uses a single painted surface" % key, part.mesh.get_surface_count() == 1
				and part.mesh.surface_get_array_len(0) > 1000 and part.get_active_material(0) is ShaderMaterial)
	t.check("the curved glass still plays the TV picture", tv.screen.material_override == tv.picture
			and tv.screen.mesh.surface_get_array_len(0) > 1000)
	var button: PushButton = t._button("moving lamp chain", ROOM)
	var pull: Node3D = button.part.get_parent().get_node("PullChain")
	var origin := pull.position
	var rest := button.part.position
	pull.reset()
	pull.position += Vector3.RIGHT * .035
	pull.wake()
	pull._physics_process(1.0 / 90)
	t.check("the pull trails a moving arm", absf(button.part.position.x - rest.x) < .01)
	var radius: float = pull._length
	var swung := false
	for i in 450:
		pull._physics_process(1.0 / 90)
		if button.part.position.x > rest.x + .04:
			swung = true
		if not pull.is_physics_processing():
			break
	t.check("the pull swings past centre and sleeps without stretching", swung and not pull.is_physics_processing()
			and is_equal_approx(pull.global_position.distance_to(button.part.global_position), radius))
	pull.position = origin
	pull.reset()


func _pc_lighting(t: Node, tv: Node) -> void:
	var house: House = t.app.house
	var room: Node3D = tv.get_meta("room")
	var couch := room.get_node("couch") as MeshInstance3D
	var key := room.find_child("WindowLight", true, false) as SpotLight3D
	var bulb := room.get_node("ceiling light").find_child("BulbLight", true, false) as SpotLight3D
	t.check("the piped sofa has one surface at the original width", couch.mesh.get_surface_count() == 1
			and couch.mesh.surface_get_array_len(0) > 10000 and is_equal_approx(couch.get_aabb().size.z, 2.1))
	house.set_time_of_day("night")
	t.check("the window light goes out at night", not key.visible and not t.app.sun.visible)
	house.light(room, false)
	for key_name in ["couch", "floor", "rug", "tv"]:
		var piece := room.find_child(key_name, true, false) as MeshInstance3D
		var paint := piece.get_active_material(0) as ShaderMaterial
		var tint: Variant = paint.get_shader_parameter("tint") if paint else null
		t.check("the %s takes the room's night colour with the lights off" % key_name,
				tint is Color and tint.b > tint.r and tint.r < .5)
	house.light(room, true)
	house.set_time_of_day("day")
	t.check("sunlight returns and casts across the sofa", key.visible and key.shadow_enabled and t.app.sun.visible)
	house.light(room, true)
	var full := bulb.light_energy
	house.dim(room, 0.5)
	t.check("the ceiling light follows the dimmer", full > 0.0 and is_equal_approx(bulb.light_energy, full * 0.5))
	house.light(room, true)


func _until_playing(t: Node, tv: Node) -> void:
	for i in 120:
		if tv.video.is_playing() and tv.static_left <= 0.0:
			return
		await t._frames(1)


func _carry_tv(t: Node, tv: Node) -> void:
	var cabinet: Carried = t._holdable("Loose tv", ROOM)
	t.check("the CRT is a heavy two-hand prop", cabinet != null and cabinet.needs_two_hands and cabinet.body.mass > 20.0)
	if cabinet == null:
		return
	var home := cabinet.body.global_position
	var jack: Vector3 = tv.cord_from
	var centre := cabinet.body.to_global(cabinet.box.get_center())
	await t._go(t.left, centre + Vector3(0.2, 0.0, 0.28), 12)
	await t._go(t.right, centre + Vector3(0.2, 0.0, -0.28), 12)
	t.squeezing[t.left] = true
	t.app.grabber.take(t.left, cabinet)
	await t._go(t.left, t.left.global_position + Vector3(0.35, 0.16, 0.0), 20)
	t.check("a single hand leaves the set on its feet", cabinet.body.global_position.distance_to(home) < 0.04)
	t.squeezing[t.right] = true
	t.app.grabber.take(t.right, cabinet)
	var left_from: Vector3 = t.left.global_position
	var right_from: Vector3 = t.right.global_position
	for i in range(1, 41):
		var offset := Vector3(0.5, 0.28, 0.0) * (i / 40.0)
		t.left.global_position = left_from + offset
		t.right.global_position = right_from + offset
		await t.get_tree().physics_frame
	await t._frames(3)
	var cabinet_move := cabinet.body.global_position.x - home.x
	var jack_move: float = tv.cord_from.distance_to(jack)
	t.check("two hands carry the set (%.2f m) and its cable jack (%.2f m)" % [cabinet_move, jack_move],
			cabinet.second_holder == t.right and cabinet_move > 0.12 and jack_move > 0.12)
	t.check("the speaker stays in the moving set", tv.feed.outs[0].global_position.distance_to(tv.tv.to_global(tv._speaker_at)) < 0.02)
	await t._grip(t.left, false)
	await t._grip(t.right, false)
	t.app.house.tidy()
	await t._frames(3)


# Take the knob, twist the wrist clockwise: louder. Right round anticlockwise: silent. Back: it plays.
func _volume_knob(t: Node, which: String, knob: Knob, feed: SpeakerFeed, hand_off: Vector3) -> void:
	t.check("%s volume knob is there, between two stops, with ticks" % which, knob != null and knob.high > knob.low and knob.ticks > 0)
	if knob == null:
		return
	var as_built := feed.loudness_db()
	t.check("%s volume plays as recorded to start with (%.1f dB)" % [which, as_built], absf(as_built) < 0.01)
	var hand: XRController3D = t.left
	hand.global_basis = Basis.IDENTITY
	await t._go(hand, knob.part.global_position + hand_off * 4.0)
	await t._go(hand, knob.part.global_position + hand_off)
	await t._grip(hand, true)
	t.check("a hand takes %s volume knob (it holds %s)" % [which, t.app.grabber.held(hand).part.name if t.app.grabber.holding.has(hand) else "nothing"], knob.holder == hand)
	await _twist(t, hand, knob, -20.0)   # clockwise, seen from the front
	var louder := feed.loudness_db()
	t.check("twisted clockwise, %s volume goes up (%.1f dB)" % [which, louder], louder > 0.5)
	var steps := []
	await _twist(t, hand, knob, 175.0, steps, feed)   # right round anticlockwise
	t.check("right round anticlockwise, it fades to silent (%.1f dB, knob at %.0f degrees)" % [feed.loudness_db(), rad_to_deg(knob.angle)],
			feed.loudness_db() <= SpeakerFeed.SILENT and is_equal_approx(knob.angle, knob.high))
	var falling := true
	for i in range(1, steps.size()):
		falling = falling and steps[i] <= steps[i - 1] + 0.001
	t.check("and smoothly: it went down a little each frame, %d different levels on the way" % _distinct(steps), falling and _distinct(steps) > 8)
	await t._grip(hand, false)
	await t._frames(3)
	t.check("let go, it stays where it was left", is_equal_approx(knob.angle, knob.high))
	await t._grip(hand, true)
	await _twist(t, hand, knob, -100.0)
	t.check("turned back clockwise, it plays again (%.1f dB)" % feed.loudness_db(), feed.loudness_db() > -20.0)
	await t._grip(hand, false)
	await t._go(hand, knob.part.global_position + hand_off * 6.0)
	t.app.house.tidy()
	await t._frames(2)
	t.check("tidying puts %s volume back as it was" % which, absf(feed.loudness_db()) < 0.01 and absf(knob.angle) < 0.001)


# The hand turns about the knob's axis by that many degrees, a little each frame. `levels` collects the
# loudness each frame, if given.
func _twist(t: Node, hand: XRController3D, knob: Knob, degrees: float, levels = null, feed: SpeakerFeed = null) -> void:
	var rest: Basis = knob.get("_rest")
	var axis := ((knob.part.get_parent() as Node3D).global_basis * (rest * knob.axis)).normalized()
	var start := hand.global_basis
	for i in 30:
		hand.global_basis = Basis(axis, deg_to_rad(degrees) * (i + 1) / 30.0) * start
		await t.get_tree().process_frame
		if levels != null:
			levels.append(feed.loudness_db())
	await t._frames(2)


func _distinct(levels: Array) -> int:
	var seen := {}
	for l: float in levels:
		seen[snappedf(l, 0.01)] = true
	return seen.size()


# The remote lies on the couch's arm. Pick it up; a fingertip of the other hand presses its buttons.
func _remote(t: Node, tv: Node) -> void:
	var remote: Carried = t._holdable("Loose tv remote", ROOM)
	t.check("the TV's remote lies on the couch, a loose thing of plastic", remote != null and tv.remote != null and remote.kind == Matter.of({"material": "plastic"}))
	if remote == null or tv.remote == null:
		return
	var couch: MeshInstance3D = t.app.house.get_node(ROOM).find_child("couch", false, false)
	var arm_top := remote.body.global_position.y
	t.check("on the couch's arm (%.2f m up, by its south end)" % arm_top, absf(arm_top - 0.53) < 0.03 and couch != null
			and (couch.global_transform * couch.mesh.get_aabb()).grow(0.01).has_point(remote.body.global_position))
	var marked := {"power": "power", "channel up": "up", "channel down": "down", "volume up": "plus", "volume down": "minus"}
	t.check("each button is marked for its job (%s)" % [tv.remote.marks], tv.remote.marks == marked and tv.remote.buttons.size() == marked.size())
	var words: Array = tv.remote.labels.map(func(l: Label3D) -> String: return l.text)
	t.check("and the remote is labelled POWER, CH and VOL (%s), the words drawn only near it" % [words],
			words == ["POWER", "CH", "VOL"] and tv.remote.labels.all(func(l: Label3D) -> bool: return l.visibility_range_end > 0.0))
	t.check("lying there, nobody holding it, it does nothing each frame", not tv.remote.is_processing())
	var hand: XRController3D = t.right
	var at := remote.body.global_position
	await t._go(hand, at + Vector3(0, 0.2, 0))
	await t._go(hand, at + Vector3(0, 0.01, 0))
	await t._grip(hand, true)
	t.check("a hand picks up the remote, and it wakes", remote.holder == hand and tv.remote.is_processing())
	await t._go(hand, at + Vector3(-0.3, 0.35, 0), 30)
	await t._frames(20)
	t.check("and lifts it off the arm (%.2f m)" % (remote.body.global_position.y - at.y), remote.body.global_position.y - at.y > 0.25)

	var press := func(key: String) -> void:
		await t._press(tv.remote.buttons[key])
		await t._frames(2)
	var was_on: bool = tv.on
	await press.call("power")
	t.check("its power button switches the set on", tv.on != was_on and tv.on)
	await press.call("power")
	t.check("and off again", not tv.on)
	await press.call("channel up")
	t.check("a channel button switches it on, as the set's own knobs do", tv.on)
	var real_seasons: Dictionary = tv.seasons
	tv.seasons = {1: ["S01E01.ogv", "S01E02.ogv", "S01E03.ogv"]}   # pretend episodes, so the channel can change
	tv.season = 1
	tv.episode = 0
	await press.call("channel up")
	var up: int = tv.episode
	await press.call("channel down")
	var down: int = tv.episode
	tv.static_left = 0.0   # before the pretend episode would start
	tv.seasons = real_seasons
	t.check("channel up goes to the next episode, channel down back (%d, then %d)" % [up, down], up == 1 and down == 0)
	var loud: float = tv.feed.loudness_db()
	var angle: float = tv.volume_knob.angle
	await press.call("volume down")
	var quieter: float = tv.feed.loudness_db()
	t.check("volume down: quieter (%.1f dB), and the set's knob turns with it" % quieter, quieter < loud - 0.5 and tv.volume_knob.angle > angle + 0.1)
	await press.call("volume up")
	t.check("volume up: back as it was (%.1f dB)" % tv.feed.loudness_db(), absf(tv.feed.loudness_db() - loud) < 0.01)
	if Settings.pc_detail:
		await _thumb(t, tv, remote)

	# The trigger of the hand that holds it presses power, once per pull.
	var pulling := [false]
	t.app.grabber.trigger = func(c: XRController3D) -> bool: return pulling[0] and c == hand
	var before: bool = tv.on
	pulling[0] = true
	await t._frames(3)
	t.check("pulling the trigger of the hand holding it presses power", tv.on != before)
	await t._frames(5)
	t.check("once, however long the trigger is held", tv.on != before)
	pulling[0] = false
	await t._frames(2)
	t.app.grabber.trigger = Hands.trigger_pulled
	if tv.on:
		tv._power()

	# Let go over the floor: it falls, lands and lies still.
	await t._grip(hand, false)
	await t._go(hand, hand.global_position + Vector3(0, 0.3, 0), 5)
	await t._frames(180)
	var rest := remote.body.global_position
	t.check("let go, it lands and settles (at %.2f m up, moving %.3f m/s)" % [rest.y, remote.body.linear_velocity.length()],
			rest.y > 0.0 and rest.y < at.y and remote.body.linear_velocity.length() < 0.05)
	t.check("and sleeps again", not tv.remote.is_processing())
	t.check("letting go returns both sticks", t.app.player.turner.enabled and t.app.player.walker.enabled)


func _thumb(t: Node, tv: Node, remote: Carried) -> void:
	var player: Player = t.app.player
	var input := player.thumb
	var axis := [Vector2.ZERO]
	player.thumb = func(_hand: XRController3D) -> Vector2: return axis[0]
	var clicks: Array[String] = []
	var log_key := func(key: String): clicks.append(key)
	tv.remote.pressed.connect(log_key)
	var front := -remote.body.global_basis.x
	t.check("the nose faces forward and the keys face the thumb",
			front.dot(-t.right.global_basis.z) > .90 and remote.body.global_basis.y.dot(t.right.global_basis.y) > .90)
	t.check("holding on the right leaves the walking stick free", player.walker.enabled and not player.turner.enabled)
	var knob: float = tv.volume_knob.angle
	axis[0] = Vector2(-.87, .23)
	await t._frames(6)
	t.check("rocking left turns the volume knob down", clicks == ["volume down"] and tv.volume_knob.angle > knob)
	axis[0] = Vector2.ZERO
	await t._frames(5)
	axis[0] = Vector2.RIGHT
	await t._frames(6)
	t.check("rocking right returns the volume", clicks == ["volume down", "volume up"] and is_equal_approx(knob,tv.volume_knob.angle))
	axis[0] = Vector2.ZERO
	await t._frames(5)
	axis[0] = Vector2(.21, .91)
	await t._frames(Engine.physics_ticks_per_second)
	t.check("holding up changes channel once", clicks == ["volume down", "volume up", "channel up"])
	axis[0] = Vector2.ZERO
	await t._frames(4)
	tv.remote.pressed.disconnect(log_key)
	player.thumb = input


# Lift the phone's handset from its cradle to your ear, sitting on the couch's end cushion and standing
# at the table, turning it as a wrist does on the way up. It leaves the cradle cleanly and stays where the
# hand holds it all the way, touching nothing. It used to lie deep in its cradle's shape and thrash about
# as it was taken (phone.gd, _through_phone), and the floor lamp's arm stood across the way up. The lift
# itself is tests/phone_lift.gd, shared with the parents' bedroom's phone.
func _phone_to_ear(t: Node) -> void:
	var handset: Carried = t._holdable("Loose moving phone handset", ROOM)
	var couch: Node = _mine(t, "couch")
	t.check("the phone's handset and the couch are there", handset != null and couch != null)
	if handset == null or couch == null:
		return
	var cradle := handset.body.to_global(handset.box.get_center())
	var seat: Dictionary = couch.seats[0]
	for s: Dictionary in couch.seats:   # the cushion by the phone
		if (s.eye as Vector3).distance_to(cradle) < (seat.eye as Vector3).distance_to(cradle):
			seat = s
	# Sitting, you face the TV (west): the phone is on your left, so the left hand takes it to your left ear.
	await PhoneLift.to_ear(t, handset, t.left, seat.eye + Vector3(0, -0.03, 0.08), Vector3.LEFT, "sitting on the couch")
	# Standing at the table, facing it (east): the right hand, to your right ear.
	await PhoneLift.to_ear(t, handset, t.right, Vector3(cradle.x - 0.45, 1.55, cradle.z + 0.08), Vector3.RIGHT, "standing at the table")


# Pat a cushion: you sit on it, facing the TV, eyes at a seated height, with the remote in reach. The
# stick stands you up; so does walking away.
func _sit(t: Node, tv: Node) -> void:
	var couch: Node = _mine(t, "couch")
	t.check("the couch has three seats", couch != null and couch.seats.size() == 3)
	if couch == null or couch.seats.is_empty():
		return
	var player: Player = t.app.player
	var remote: Carried = t._holdable("Loose tv remote", ROOM)
	var home: Vector3 = remote.get("_home").origin if remote else Vector3.ZERO
	var seat: Dictionary = couch.seats[0]
	for s: Dictionary in couch.seats:   # the cushion by the arm the remote lies on
		if (s.eye as Vector3).distance_to(home) < (seat.eye as Vector3).distance_to(home):
			seat = s
	var head_before := player.head.global_position
	var cushion: AABB = seat.cushion
	var hand: XRController3D = t.left
	var pat := Vector3(cushion.get_center().x, cushion.position.y + 0.1, cushion.get_center().z)
	await t._go(hand, pat + Vector3(-0.3, 0.3, 0))
	await t._go(hand, pat)
	await t._grip(hand, true)
	await t._frames(int(Player.SIT_FADE * 2.0 * 60.0) + 20)
	var eye := player.head.global_position
	t.check("squeezing on a cushion sits you on it (eyes at %s, the seat's are %s)" % [eye, seat.eye],
			player.seated and eye.distance_to(seat.eye) < 0.01)
	t.check("at a seated height: eyes %.2f m over the floor, standing they were %.2f" % [eye.y, head_before.y], absf(eye.y - 1.15) < 0.02)
	var ahead := -player.head.global_basis.z
	var to_tv: Vector3 = tv.screen_middle() - eye
	var off := rad_to_deg(Vector2(ahead.x, ahead.z).angle_to(Vector2(to_tv.x, to_tv.z)))
	t.check("facing the TV (%.1f degrees off)" % off, absf(off) < 2.0)
	t.check("the couch can't push you: the body is switched off", not player.body.enabled)
	t.check("the remote's place on the arm is in reach (%.2f m from your eyes)" % eye.distance_to(home), eye.distance_to(home) < 0.85)
	await t._grip(hand, false)

	# Sitting down for real after the seat took you: the view is set again, once your head has stayed
	# down a moment. A quick duck, or leaning out to the arm, leaves it alone.
	var real := player.head.position
	var settle := int((Player.RESEAT_STILL + Player.SIT_FADE * 2.0) * 60.0) + 30
	player.head.position = real + Vector3(0, -0.4, 0)
	await t._frames(30)
	player.head.position = real
	await t._frames(settle)
	t.check("a quick duck leaves the view alone (eyes %.3f m from the seat's)" % player.head.global_position.distance_to(seat.eye),
			player.head.global_position.distance_to(seat.eye) < 0.01)
	player.head.position = real + Vector3(0.45, -0.3, 0)
	await t._frames(settle)
	player.head.position = real
	await t._frames(5)
	t.check("so does leaning out to the arm for a while (eyes %.3f m from the seat's)" % player.head.global_position.distance_to(seat.eye),
			player.head.global_position.distance_to(seat.eye) < 0.01 and player.seated)
	player.head.position = real + Vector3(0.05, -0.45, 0.05)   # sat down for real, a little off where you stood
	await t._frames(settle)
	eye = player.head.global_position
	t.check("sitting down for real, the view is set again: eyes at %.2f m over the floor, %.3f m from the seat's" % [eye.y, eye.distance_to(seat.eye)],
			player.seated and eye.distance_to(seat.eye) < 0.01)
	player.head.position = real   # and up again for real
	await t._frames(settle)
	eye = player.head.global_position
	t.check("getting up for real, it is set back (eyes %.3f m from the seat's)" % eye.distance_to(seat.eye), player.seated and eye.distance_to(seat.eye) < 0.01)

	# The stick stands you up, on the floor in front of the couch.
	player.stick = func() -> Vector2: return Vector2(0, 1)
	await t._frames(int(Player.SIT_FADE * 2.0 * 60.0) + 20)
	player.stick = func() -> Vector2: return Vector2.ZERO
	var standing := player.head.global_position
	t.check("pushing the stick stands you up in front of the couch (eyes at %s)" % standing,
			not player.seated and player.body.enabled and absf(standing.y - head_before.y) < 0.03
			and Vector2(standing.x - seat.stand.x, standing.z - seat.stand.z).length() < 0.05)
	await t._frames(30)
	t.check("and you stand on the floor, not in the couch (feet at %.2f m)" % player.body.global_position.y, absf(player.body.global_position.y) < 0.02)

	# Sit again, then walk off in your real room.
	await t._go(hand, pat)
	await t._grip(hand, true)
	await t._frames(int(Player.SIT_FADE * 2.0 * 60.0) + 20)
	await t._grip(hand, false)
	t.check("patting the cushion again sits you again", player.seated)
	player.head.position += Vector3(0.8, 0, 0)
	await t._frames(int(Player.SIT_FADE * 2.0 * 60.0) + 20)
	player.head.position -= Vector3(0.8, 0, 0)
	t.check("walking away in your real room stands you up", not player.seated and player.body.enabled)
	await t._frames(10)   # the body comes back under your head
	player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
	await t._frames(5)


# The remote picked up first, then the other hand pats the middle cushion: you sit with it in your hand.
# The hand moves with you; the remote comes too, not left behind in the couch's arm. Pressed there, it
# switches the TV on, and it is still in your hand when you stand.
func _sit_holding(t: Node, tv: Node) -> void:
	var couch: Node = _mine(t, "couch")
	var remote: Carried = t._holdable("Loose tv remote", ROOM)
	if couch == null or remote == null or tv.remote == null:
		return
	var player: Player = t.app.player
	t.app.house.tidy()
	player.spawn(Vector3(3.55, 0.0, -1.1), PI * 0.5)
	await t._frames(5)
	var hand: XRController3D = t.right
	var at := remote.body.global_position
	await t._go(hand, at + Vector3(0, 0.2, 0))
	await t._go(hand, at + Vector3(0, 0.01, 0))
	await t._grip(hand, true)
	await t._go(hand, at + Vector3(-0.35, 0.3, 0), 20)
	await t._frames(10)
	t.check("the remote is in one hand before you sit", remote.holder == hand)
	var held := hand.global_transform.affine_inverse() * remote.body.global_position   # where it sits in the hand
	var seat: Dictionary = couch.seats[couch.seats.size() / 2]
	var cushion: AABB = seat.cushion
	var pat := Vector3(cushion.get_center().x, cushion.position.y + 0.1, cushion.get_center().z)
	await t._go(t.left, pat + Vector3(0, 0.3, 0))
	await t._go(t.left, pat)
	await t._grip(t.left, true)
	await t._frames(int(Player.SIT_FADE * 2.0 * 60.0) + 20)
	await t._grip(t.left, false)
	var gap := (hand.global_transform * held).distance_to(remote.body.global_position)
	t.check("patting the middle cushion with the other hand sits you, the remote still in your hand (%.3f m from its place in it)" % gap,
			player.seated and player.head.global_position.distance_to(seat.eye) < 0.01 and remote.holder == hand and gap < 0.03)
	# The hand brought up in front of you, as you would to use it.
	var ahead := -player.head.global_basis.z
	await t._go(hand, player.head.global_position + ahead * 0.35 + Vector3(0, -0.3, 0), 20)
	await t._frames(10)
	gap = (hand.global_transform * held).distance_to(remote.body.global_position)
	t.check("brought up in front of you, it comes with the hand (%.3f m)" % gap, remote.holder == hand and gap < 0.03)
	if tv.on:
		tv._power()
	await t._press(tv.remote.buttons["power"])
	await t._frames(2)
	t.check("sitting, its power button switches the TV on", tv.on)
	tv._power()
	if Settings.pc_detail:
		var saved := player.thumb
		var axis := [Vector2(0, 1)]
		player.thumb = func(_c: XRController3D) -> Vector2: return axis[0]
		player.stick = func() -> Vector2: return axis[0]
		t.left.global_transform = hand.global_transform
		t.squeezing[t.left] = true
		t.app.grabber.take(t.left, remote)
		await t._frames(Engine.physics_ticks_per_second / 2)
		t.check("a deflected stick during a pass neither stands up nor switches the TV on",
				remote.holder == t.left and player.seated and not player.walker.enabled and not tv.on)
		axis[0] = Vector2.ZERO
		await t._frames(5)
		t.check("after centring, the free right stick turns again", player.turner.enabled and not player.walker.enabled)
		t.app.grabber.take(hand, remote)
		t.squeezing[t.left] = false
		player.thumb = saved
		player.stick = func() -> Vector2: return Vector2.ZERO
		await t._frames(8)
	player.stick = func() -> Vector2: return Vector2(0, 1)
	await t._frames(int(Player.SIT_FADE * 2.0 * 60.0) + 20)
	player.stick = func() -> Vector2: return Vector2.ZERO
	await t._frames(10)
	gap = (hand.global_transform * held).distance_to(remote.body.global_position)
	t.check("standing up, it is still in your hand (%.3f m)" % gap, not player.seated and remote.holder == hand and gap < 0.03)
	await t._grip(hand, false)
	await t._frames(5)
	t.app.house.tidy()
	await t._frames(5)


func _record_lid_and_vhs_eject(t: Node, tv: Node, records: Node) -> void:
	# 1. Record player dust cover panes are see-through (TRANSPARENCY_ALPHA, CULL_BACK) with no opaque black Ink hull blocking the platter.
	var lid_mi := records.lid as MeshInstance3D
	t.check("the record player has its dust cover lid", lid_mi != null)
	if lid_mi != null:
		var panes: Array[Node] = [lid_mi]
		panes.append_array(lid_mi.find_children("record lid * pane", "MeshInstance3D", false, false))
		var all_clear := true
		var ink_faces := 0
		for p: MeshInstance3D in panes:
			var m := p.get_active_material(0) as BaseMaterial3D
			if m == null or m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED or m.albedo_color.a > 0.40:
				all_clear = false
			for ch in p.get_children():
				if ch is MeshInstance3D and ch.material_override == t.app.house.ink_material and ch.mesh != null:
					ink_faces += ch.mesh.get_faces().size() / 3
		t.check("every record player dust-cover pane is translucent and carries 0 opaque black silhouette faces (%d panes, %d ink faces)" % [panes.size(), ink_faces],
				panes.size() >= 4 and all_clear and ink_faces == 0)

	# 2. VHS cassette loads, ejects ~9 cm out of the VCR flap, and can be grabbed and pulled free without re-swallowing.
	var vcr: Node = tv.tv.get_meta("vcr_behaviour", null)
	t.check("the TV has its VCR deck and 10 VHS cassettes", vcr != null and vcr.tapes.size() == 10)
	if vcr != null and not vcr.tapes.is_empty():
		vcr.tidy()
		await t._frames(3)
		# Every transport key is pressed by a fingertip and reaches the deck.
		var heard := {}
		for b: PushButton in [vcr.btn_rew, vcr.btn_play, vcr.btn_ff]:
			var count := func(_hand): heard[b] = true
			b.pressed.connect(count)
			await t._press(b)
			b.pressed.disconnect(count)
		t.check("the VCR's REW, PLAY and FF keys each take a fingertip press (%d of 3)" % heard.size(), heard.size() == 3)

		# EJECT with nothing in still answers: the slot flap kicks open and falls shut, and the deck stays empty.
		await t._press(vcr.btn_eject)
		var widest := 0.0
		for i in 40:
			widest = minf(widest, vcr._flap_pivot.rotation.x)
			await t._frames(1)
		t.check("pressing EJECT with no tape kicks the slot flap open, then it falls shut (opened %.0f deg, now %.1f deg, state=%s)" % [rad_to_deg(-widest), rad_to_deg(-vcr._flap_pivot.rotation.x), vcr.state],
				widest < deg_to_rad(-15.0) and absf(vcr._flap_pivot.rotation.x) < deg_to_rad(1.0) and vcr.state == "empty")

		var tape1: Dictionary = vcr.tapes[0]
		var tape_c: Carried = tape1.carried
		var tape_body: RigidBody3D = tape1.body
		# In its rack a tape has no live physics. Both hands must still find
		# the spine, with a thumb and fingers on opposite faces.
		var home := tape_body.global_transform
		for hand: XRController3D in [t.left, t.right]:
			var wrap := Hands.fingers(hand)
			var reach := home.translated_local(Vector3.BACK * (tape_c.box.end.z + 0.01))
			var fit := wrap.fit_carried(tape_c, reach)
			wrap.close_round(tape_c.touches, fit)
			var fitted := home.affine_inverse() * fit
			var spine := absf(fitted.origin.z - tape_c.box.end.z)
			t.check("the %s hand takes the parked cassette at the spine" % Hands.side(hand),
					tape1.shape.disabled and spine < 0.05 and wrap.curl.size() == 4 and fitted.basis.z.z > 0.35)
			wrap.open()
		t.check("fitting the hands does not move or turn the parked tape", tape_body.global_transform.is_equal_approx(home))
		vcr.insert_tape(tape1)
		await t._frames(45)
		t.check("inserting Season 1 loads the cassette into the VCR", vcr.state == "loaded" and not vcr.loaded_tape.is_empty())

		await t._press(vcr.btn_eject)
		await t._frames(40)
		t.check("ejecting during loading cannot start the tape after it comes out",
			tv.static_left == 0.0 and tv._cue == null and (tv.video.paused or not tv.video.is_playing()))
		var perch_loc: Vector3 = vcr._slot_frame().affine_inverse() * tape_body.global_position
		t.check("pressing EJECT spits the cassette cleanly out into the perch (state=%s, z=%.3f m)" % [vcr.state, perch_loc.z],
				vcr.state == "perched" and not vcr.perched_tape.is_empty() and perch_loc.z > 0.074)

		# Grab the perched cassette and pause briefly right at the slot mouth: it must NOT be sucked back in!
		var sf: Transform3D = vcr._slot_frame()
		var grab_pt: Vector3 = tape_body.global_position + sf.basis.z * 0.03
		await t._go(t.right, grab_pt + sf.basis.z * 0.16, 6)
		await t._go(t.right, grab_pt, 6)
		await t._grip(t.right, true)
		await t._frames(12)
		t.check("grabbing the ejected cassette holds it in your hand without re-swallowing into the VCR (holder=%s, state=%s)" % [tape_c.holder, vcr.state],
				tape_c.holder == t.right and vcr.state == "empty" and vcr.loaded_tape.is_empty())

		# Pull the cassette 24 cm clear of the slot mouth:
		await t._go(t.right, grab_pt + sf.basis.z * 0.24, 14)
		await t._frames(6)
		t.check("pulling the cassette clear of the VCR mouth keeps it smoothly in hand and clears the eject latch",
				tape_c.holder == t.right and vcr.state == "empty" and vcr._ejected_must_clear.is_empty())
		await t._grip(t.right, false)
		vcr.tidy()
		await t._frames(4)


# Playtest: "some force field hitting" by the antennas. An antenna is a thin bent wire, but its body was
# one box round all of it, so a hand met air and played a knock. Rays through the antenna's box, across
# it both ways, find its body only where the wire is drawn (within 2 cm), and the wire is still solid.
# The record with the show's songs: not there without clips. With four (the project's own recordings) it waits
# on the right speaker, and a hand takes it out of its sleeve, plays it and turns it over.
func _show_record(t: Node, records: Node) -> void:
	t.app.house.tidy()
	var player: AudioStreamPlayer = records.players[0]
	var folder := "user://show-record-test/"
	var lent: bool = not records.show_album   # a local media run has the real one
	if lent:
		t.check("without clips there is no show record and no stand for it", records.stands.size() == 1
				and records.items.size() == 1 + records.sleeves.size() + records.discs.size())
		DirAccess.make_dir_recursive_absolute(folder)
		var songs := {}
		for number: int in [1, 2, 7, 8]:   # the first is over in 0.6 s, the others last
			songs[number] = folder + "%d.ogg" % number
			DirAccess.copy_absolute("res://tests/media/clips/tv-room/phone/1.ogg" if number == 1 else "res://sounds/cooler_hum.ogg", songs[number])
		records._make_show_album(songs)
		records.tidy()
	var disc: Dictionary = records.show_disc
	var speaker: MeshInstance3D = records.shelf.get_parent().find_child("speaker right", true, false)
	var box := speaker.global_transform * speaker.mesh.get_aabb()
	var sleeve_at: Vector3 = records.show_album.body.global_position
	await t._frames(3)
	t.check("the show record stands on the right speaker, and your own album in its old place",
			absf(sleeve_at.x - box.get_center().x) < 0.02 and sleeve_at.y > box.end.y + 0.1 and sleeve_at.y < box.end.y + 0.2
			and records.album.body.global_position.distance_to(records.stands[0].at) < 0.2)
	t.check("the disc shows a little beside its sleeve", disc.body.visible and disc.slide > 0.05 and disc.pocket != null)

	# Out of the sleeve by the edge that shows, and on to the platter.
	records.lid_hinge.set_angle(records.lid_hinge.high)
	var edge: Vector3 = disc.body.global_transform * Vector3(disc.half, 0, 0)
	await t._go(t.left, edge + Vector3(0.1, 0, 0.1))
	await t._go(t.left, edge)
	await t._grip(t.left, true)
	await t._go(t.left, edge + Vector3(0.4, 0, 0), 50)
	t.check("a hand pulls the disc out of its sleeve", records.held.has(t.left) and is_same(records.held[t.left].item, disc)
			and disc.pocket == null and records.show_album.body.freeze)
	await _lay_on(t, records, disc, Basis.IDENTITY)
	t.check("it lies on the platter with its first side up", is_same(records.on_platter, disc) and disc.tracks == disc.sides[0])
	await t._press(t._button("moving record button play", ROOM))
	t.check("the needle runs in the groove before the song", records.needle and not player.playing and records.readout.text == "1 The villain's theme")
	await _until(t, func() -> bool: return player.playing)
	t.check("then the first song plays", player.playing and records.track == 0)
	if lent:
		await _until(t, func() -> bool: return records.track == 1)
		t.check("the next song waits for its groove", not player.playing and records.needle)
		await _until(t, func() -> bool: return player.playing)
		t.check("and follows by itself", player.playing and records.readout.text == "2 The wardrobe song")

	# Off the platter, turned over in the hand, and back on.
	var rim: Vector3 = records._at(records.PLATTER) + Vector3(-0.1, 0.005, 0.05)
	await t._go(t.left, rim + Vector3(0, 0.3, 0.3))
	await t._go(t.left, rim)
	await t._grip(t.left, true)
	await t._go(t.left, rim + Vector3(0, 0.3, 0.3))
	t.check("a hand takes the disc and the music stops", records.on_platter == null and not records.needle and not player.playing)
	await _lay_on(t, records, disc, records.TURNED)
	t.check("turned over, its second side is up", is_same(records.on_platter, disc) and disc.tracks == disc.sides[1]
			and disc.body.global_basis.y.y < -0.99)
	await t._press(t._button("moving record button play", ROOM))
	await _until(t, func() -> bool: return player.playing)
	t.check("and plays its own songs", player.playing and records.readout.text == "1 The garbage men")
	await t._press(t._button("moving record button next", ROOM))
	await _until(t, func() -> bool: return player.playing)
	t.check("the next button goes to the next song", player.playing and records.readout.text == "2 Mambo for a mean boss")
	await t._press(t._button("moving record button stop", ROOM))
	await t._frames(6)
	t.check("the stop button ends it", not records.needle and not player.playing and records.readout.text.is_empty())
	await t._press(t._button("moving record button play", ROOM))
	records.tidy()
	await t._frames(100)
	t.check("tidying puts the record away before its song begins", not player.playing and not records._waiting
			and disc.pocket == records.show_album.pockets[0] and not disc.turned
			and records.show_album.body.global_position.distance_to(sleeve_at) < 0.005)
	t.app.house.tidy()
	await t._go(t.left, rim + Vector3(0, 0.3, 0.5))
	if lent:
		for file in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder + file)
		DirAccess.remove_absolute(folder)


# The left hand holds the disc, turns it this way up and lets the platter take it.
func _lay_on(t: Node, records: Node, disc: Dictionary, way_up: Basis) -> void:
	var grip: Transform3D = disc.carried._grip.affine_inverse()
	var platter: Vector3 = records._at(records.PLATTER)
	t.left.global_transform = Transform3D(way_up, platter + Vector3(0, 0.3, 0.5)) * grip
	await t._frames(20)
	await t._go(t.left, (Transform3D(way_up, platter + Vector3(0, 0.04, 0.4)) * grip).origin, 30)
	await t._go(t.left, (Transform3D(way_up, platter + Vector3(0, 0.03, 0)) * grip).origin, 40)
	await t._frames(10)
	await t._grip(t.left, false)
	t.left.global_transform = Transform3D(Basis.IDENTITY, platter + Vector3(0, 0.4, 0.5))


func _until(t: Node, so: Callable) -> void:   # a few seconds at most
	var end := Time.get_ticks_msec() + 5000
	while not so.call() and Time.get_ticks_msec() < end:
		await t._frames(1)


func _antenna_shapes(t: Node, tv: Node) -> void:
	for ear: Hinge in tv.antennas:
		var mi := ear.part as MeshInstance3D
		var faces := mi.mesh.get_faces()
		var box := mi.global_transform * mi.mesh.get_aabb()
		var space := mi.get_world_3d().direct_space_state
		var air := 0
		var wire := 0
		var on_wire := 0
		for across in [0, 2]:   # along x, then along z
			for i in 20:
				for j in 20:
					var p := box.position + Vector3(0, box.size.y * (i + 0.5) / 20.0, 0)
					p[2 - across] += box.size[2 - across] * (j + 0.5) / 20.0
					var from := p
					from[across] = box.end[across] + 0.3
					var to := p
					to[across] = box.position[across] - 0.3
					var drawn := INF   # how far along the ray it meets the wire you see
					for k in range(0, faces.size(), 3):
						var hit_at: Variant = Geometry3D.segment_intersects_triangle(from, to,
								mi.global_transform * faces[k], mi.global_transform * faces[k + 1], mi.global_transform * faces[k + 2])
						if hit_at != null:
							drawn = minf(drawn, from.distance_to(hit_at))
					var q := PhysicsRayQueryParameters3D.create(from, to, Layers.MOVING | Layers.ITEMS)
					q.exclude = [tv._set_body.body.get_rid()] if tv._set_body else []
					var hit := space.intersect_ray(q)
					var felt: bool = not hit.is_empty() and hit.collider == ear.body
					if drawn < INF:
						wire += 1
						if felt and absf(from.distance_to(hit.position) - drawn) < 0.02:
							on_wire += 1
					elif felt and from.distance_to(hit.position) < drawn - 0.02:
						air += 1
		t.check("%s: a hand meets it only where it is drawn (%d of 800 rays hit air round it)" % [mi.name, air], air <= 8)
		t.check("%s: and the wire itself is solid (%d of %d rays at it meet it)" % [mi.name, on_wire, wire], wire > 0 and on_wire >= wire * 0.8)


# This room's behaviour of that script.
func _mine(t: Node, script: String) -> Node:
	for b: Node in t.app.house.behaviours:
		if b.get_script().resource_path == "res://behaviours/%s.gd" % script and b.get_meta("room").name == ROOM:
			return b
	return null
