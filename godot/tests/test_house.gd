# Drives the real house with fake hands, without a headset: the record player, the fridge, a chair,
# the coffee maker and a TV knob, then each room's own test in tests/rooms/. Needs a built house (tools/build.py). Run by tools/test_godot.py, or:
#   godot --headless --xr-mode off --path godot res://tests/test_house.tscn -- --media <this folder>/media
# Add --room garage to run only that room's own test, or --room tv-room,upstairs-hall for a few.
# The hands are the player's own controllers, which stay wherever the test puts them when nothing tracks them.
extends Node3D

var app: Node
var failed := 0
var squeezing := {}
var triggering := {}
var thumbing := {}
var left: XRController3D
var right: XRController3D


func _ready() -> void:
	Settings.file = "user://test-house-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	app = load("res://main.tscn").instantiate()
	add_child(app)
	await get_tree().create_timer(2.0).timeout
	if app.settings.value("doors") == "open":   # "Doors: all open" saved from playing: the tests expect them as built
		app.settings.step("doors", 1)
		app.doorways.set_all(false, true)
		app._apply_settings()
	app.grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return squeezing.get(c, false)
	app.grabber.trigger = func(c: XRController3D) -> bool: return triggering.get(c, false)
	app.grabber.thumb = func(c: XRController3D) -> bool: return thumbing.get(c, false)
	left = app.hands[0]
	right = app.hands[1]
	for c in app.hands:
		c.global_position = Vector3(2, 1.5, -2)
	var args := OS.get_cmdline_user_args()
	var only := args[args.find("--room") + 1] if "--room" in args else ""   # --room garage: just that room's own test, quickly
	var wanted := only.split(",") if only != "" else PackedStringArray()
	if only == "" or "core" in wanted:
		await _curtains()
		await _record_player()
		await _fridge()
		await _loose_things()
		await _tv()
		await _lights()
		_switches_flat()
		_made_parts_on()
		_feet_set_in()
		await _kitchen_things()
	if only == "" or "view" in wanted:   # --room view: just this
		await _room_view()
	await _rooms(only)
	if only == "" or "stairs" in wanted:
		await _stairs()   # last: it moves the body, and the hands with it
	print("HOUSE TEST %s" % ("ok" if failed == 0 else "%d FAILED" % failed))
	app.process_mode = Node.PROCESS_MODE_DISABLED
	# From here and not from the app: Sounds.play hangs its players on the running scene, which is this test. One that still
	# rings when the game ends counts as a leak.
	for p in find_children("*", "AudioStreamPlayer3D", true, false):
		(p as AudioStreamPlayer3D).stop()
	for p in app.find_children("*", "AudioStreamPlayer", true, false):
		(p as AudioStreamPlayer).stop()
	for p in app.find_children("*", "VideoStreamPlayer", true, false):
		(p as VideoStreamPlayer).stop()
	var end := Time.get_ticks_msec() + 100   # real time: the audio thread lets go of them, and it does not know the test's fast clock
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
	if FileAccess.file_exists(Settings.file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.file))
	get_tree().quit(1 if failed else 0)


func _record_player() -> void:
	var rp: Node = _behaviour("record_player")
	check("the test album has two discs", rp.discs.size() == 2 and rp.sleeves.size() == 2)
	if rp.discs.size() != 2:
		return

	# The lid, by its front edge, up to 60 degrees.
	var hinge: Hinge = rp.lid_hinge
	var lid_box: AABB = rp.lid.mesh.get_aabb()
	var front: Vector3 = rp.lid.global_transform * Vector3(lid_box.get_center().x, lid_box.end.y, lid_box.end.z)
	await _go(left, front)
	await _grip(left, true)
	check("a hand takes the lid", hinge.holder == left)
	await _swing(left, hinge, front, 72)
	check("the lid lifts with the hand, to %.0f degrees" % rad_to_deg(hinge.angle()), absf(rad_to_deg(hinge.angle()) - 72) < 6)
	await _grip(left, false)
	await _frames(30)
	check("and stays up when let go, at %.0f" % rad_to_deg(hinge.angle()), rad_to_deg(hinge.angle()) > 62)
	await _go(left, front + Vector3(0, 0.1, 0.5))   # away to the front: a hand going through the lid would push it shut

	# The album off its stand, carried a little way.
	var album: Dictionary = rp.album
	var start: Vector3 = album.body.global_position
	await _go(left, start + Vector3(0, 0, 0.05))
	await _grip(left, true)
	check("a hand takes the album off the stand", rp.held.has(left) and rp.held[left].kind == "item" and album.carried.holder == left)
	await _go(left, start + Vector3(0, 0.15, 0.4), 40)
	check("the album comes with the hand (%.2f m from where it should be)" % album.body.global_position.distance_to(start + Vector3(0, 0.15, 0.35)), album.body.global_position.distance_to(start + Vector3(0, 0.15, 0.35)) < 0.05)

	# The other hand at the cover's open edge: a pull along the cover slides a sleeve out, then free.
	var edge: Vector3 = rp.cover.global_transform * Vector3(rp.JACKET, 0, 0)
	var out: Vector3 = rp.cover.global_basis.x
	await _go(right, edge)
	await _grip(right, true)
	check("the other hand takes the album's open edge, not the album", rp.held.has(right) and rp.held[right].kind == "edge" and album.carried.holder == left)
	await _go(right, edge + out * 0.06, 10)
	check("a pull along the cover starts a sleeve sliding", rp.held.has(right) and rp.held[right].kind == "slide")
	await _go(right, edge + out * 0.42, 50)
	var sleeve = rp.held[right].get("item") if rp.held.has(right) else null
	check("pulled most of the way, the sleeve is free in the hand", sleeve != null and rp.held[right].kind == "item" and sleeve.kind == "sleeve" and sleeve.pocket == null)
	if sleeve == null:
		return
	await _grip(left, false)   # the album drops
	await _frames(10)

	# The disc out of the sleeve the right hand holds.
	var mouth: Vector3 = sleeve.body.global_transform * Vector3(sleeve.half, 0, 0)
	var along: Vector3 = sleeve.body.global_basis.x
	await _go(left, mouth)
	await _grip(left, true)
	check("the free hand takes the disc at the sleeve's mouth", rp.held.has(left) and rp.held[left].kind == "slide")
	await _go(left, mouth + along * 0.4, 50)
	var disc = rp.held[left].get("item") if rp.held.has(left) else null
	check("the disc comes out of its sleeve", disc != null and rp.held[left].kind == "item" and disc.kind == "disc")
	if disc == null:
		return
	await _grip(right, false)
	await _frames(5)

	# Brought in level from the front, under the open lid, it drops onto the platter over the spindle.
	var platter: Vector3 = rp._at(rp.PLATTER)
	var grip: Transform3D = disc.carried._grip
	left.global_transform = Transform3D(Basis.IDENTITY, platter + Vector3(0, 0.3, 0.5)) * grip.affine_inverse()
	await _frames(20)
	await _go(left, (Transform3D(Basis.IDENTITY, platter + Vector3(0, 0.04, 0.4)) * grip.affine_inverse()).origin, 30)
	await _go(left, (Transform3D(Basis.IDENTITY, platter + Vector3(0, 0.03, 0)) * grip.affine_inverse()).origin, 40)
	await _frames(10)
	check("a disc held level over the spindle sits on the platter (it is %s from it, lid at %.0f)" % [disc.body.global_position - platter, rad_to_deg(hinge.angle())],
			rp.on_platter != null and is_same(rp.on_platter, disc) and not rp.held.has(left))
	await _grip(left, false)

	# The tone arm, swung in over the record and let go: the needle drops and it plays.
	var pivot: Vector3 = rp._at(rp.PIVOT)
	var stylus: Vector3 = rp._stylus(rp.swing)
	await _go(left, stylus + Vector3(0, 0.3, 0.3))
	await _go(left, stylus)
	await _grip(left, true)
	check("a hand takes the tone arm", rp.held.has(left) and rp.held[left].kind == "arm")
	var over: Vector3 = pivot + Basis(Vector3.UP, -(rp.swing_first + 0.1)) * (stylus - pivot)
	await _go(left, over, 30)
	await _grip(left, false)
	await _sounding(rp.players[0])
	check("let go over the record, the needle is down and a track plays", rp.needle and rp.players[0].playing)
	check("the display on its front names the track: \"%s\"" % rp.readout.text, rp.readout.text.begins_with("1 ") and rp.feed.outs.size() == 2)
	await _frames(12)
	check("and its sound reaches the speakers (%d frames)" % rp.feed.frames_fed, rp.feed.frames_fed > 0)

	# With the lid up, the disc comes off the platter, and the music stops.
	var on_disc := platter + Vector3(-0.1, 0.005, 0.05)
	await _go(left, on_disc + Vector3(0, 0.3, 0.3))
	await _go(left, on_disc)
	await _grip(left, true)
	check("the disc comes off the platter and the music stops", rp.on_platter == null and not rp.needle and rp.held.has(left) and rp.held[left].kind == "item")
	await _frames(6)
	check("a disc stays in your hand until it clears the spindle", rp.on_platter == null and rp.held.has(left))
	await _go(left, on_disc + Vector3(0, 0.3, 0.3))
	await _grip(left, false)

	# The four buttons on the front: stop lifts the needle, play puts it back at the start.
	await _go(left, stylus + Vector3(0, 0.3, 0.3))
	rp._put_on_platter(disc)
	PushButton.on(rp._part("moving record button play")).press()
	await _sounding(rp.players[0])
	check("the play button starts the record", rp.needle and rp.players[0].playing)
	PushButton.on(rp._part("moving record button stop")).press()
	check("the stop button lifts the needle", not rp.needle)

	app.grabber.release_all()
	app.house.tidy()
	await _frames(5)
	check("tidying puts every disc back in its sleeve, the album on the stand and the lid down",
			rp.discs.all(func(d): return d.pocket != null) and rp.sleeves.all(func(s): return s.pocket != null)
			and album.body.global_position.distance_to(start) < 0.01 and absf(hinge.angle()) < 0.01)
	check("each sleeve shows a little at its pocket, so you can see where it is", rp.sleeves.all(func(s): return s.body.visible and s.slide > 0.0))

	# Lifted slowly off the stand, the album comes with the hand from the start: it doesn't catch on the lip.
	await _go(left, start + Vector3(0, 0, 0.05))
	await _grip(left, true)
	await _frames(10)
	var behind := 0.0
	var before: Vector3 = album.body.global_position - left.global_position
	for i in 144:
		left.global_position += Vector3(0, 0.0005, 0.001)
		await get_tree().physics_frame
		behind = maxf(behind, (album.body.global_position - left.global_position).distance_to(before))
	check("the album lifted slowly off its stand stays in the hand (at most %.3f m behind)" % behind, behind < 0.01)
	await _grip(left, false)
	app.house.tidy()
	await _frames(5)


# A worker thread reads a recording, so it starts a moment after the needle lands.
func _sounding(player: AudioStreamPlayer) -> void:
	for i in 30:
		if player.playing:
			return
		await get_tree().process_frame


func _fridge() -> void:
	var hinge: Hinge = _holdable("moving fridge door")
	var door := hinge.part as MeshInstance3D
	var middle: Vector3 = door.global_transform * door.mesh.get_aabb().get_center()
	var heard := []
	hinge.shut.connect(func(): heard.append("shut"))
	await _go(left, middle + Vector3(-0.3, 0, 0))
	await _go(left, middle)
	await _grip(left, true)
	check("a hand takes the fridge door", hinge.holder == left)
	await _swing(left, hinge, middle, 70)
	check("the fridge door swings to %.0f degrees" % rad_to_deg(hinge.angle()), absf(rad_to_deg(hinge.angle()) - 70) < 6)
	await _swing(left, hinge, middle, 3, 70)
	await _grip(left, false)
	await _frames(40)
	check("let go nearly shut, it closes itself", absf(hinge.angle()) < 0.01 and heard == ["shut"])


func _loose_things() -> void:
	# A chair lifted and let go lands back on the floor, and stays in the room.
	var chair: Carried = _holdable("Loose chair south")
	var seat := chair.body.global_transform * chair.box.get_center()
	await _go(left, seat + Vector3(0, 0.6, 0))
	await _go(left, seat)
	await _grip(left, true)
	check("a hand takes a chair", chair.holder == left)
	await _go(left, seat + Vector3(0, 0.4, 0), 30)
	check("the chair lifts", chair.body.global_position.y > 0.3)
	await _grip(left, false)
	await _frames(90)
	var rests := chair.body.global_transform * chair.box.get_center()
	check("let go, it lands on the floor (its middle is %.2f m up)" % rests.y, rests.y > 0.15 and rests.y < 0.7)

	# Chairs move; the couch and the beds stay put (the user's wish: "not the couch, not beds").
	var fixed_loose: Array[String] = []
	for h: Holdable in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Carried and (h as Carried).looks and String((h as Carried).looks.name) in ["couch", "bed"]:
			fixed_loose.append(str((h as Carried).looks.get_path()))
	check("the couch and the beds are fixed, not loose things %s" % [fixed_loose], fixed_loose.is_empty())

	# The coffee maker lifted off the counter and put back stays on the counter.
	var kettle: Carried = _holdable("Loose coffee maker")
	var home := kettle.body.global_position
	var body_middle := kettle.body.global_transform * kettle.box.get_center()
	await _go(left, body_middle + Vector3(-0.3, 0.3, 0))
	await _go(left, body_middle)
	await _grip(left, true)
	await _go(left, body_middle + Vector3(0, 0.1, 0), 15)
	await _grip(left, false)
	await _frames(60)
	check("the coffee maker put down stays on the counter (%.2f m, was %.2f)" % [kettle.body.global_position.y, home.y], absf(kettle.body.global_position.y - home.y) < 0.05)
	await _go(left, Vector3(2, 1.5, -2))


func _tv() -> void:
	var knob: Knob = _holdable("moving tv knob top", "tv-room")
	var tv: Node = _behaviour("tv", "tv-room")
	await _go(left, knob.part.global_position + Vector3(0.3, 0, 0))
	await _go(left, knob.part.global_position + Vector3(0.03, 0, 0))
	await _grip(left, true)
	check("a hand takes a TV knob", knob.holder == left)
	left.global_basis = Basis(Vector3.RIGHT, deg_to_rad(-25))
	await _frames(5)
	check("twisting it clicks it on and switches the set on", absf(knob.angle) > 0.1 and tv.on)
	left.global_basis = Basis.IDENTITY
	await _grip(left, false)
	check("its sound goes to its one speaker, and the readout names a season or stays dark without episodes",
			tv.video.bus == tv.feed.bus and tv.feed.outs.size() == 1 and (tv.seasons.is_empty() or tv.lines[0].text.begins_with("SEASON")))

	# An antenna swung out of its middle spoils the picture, and stays where it is left.
	var ear: Hinge = _holdable("moving tv antenna north", "tv-room")
	var tip: Vector3 = ear.part.global_transform * (ear.part as MeshInstance3D).mesh.get_aabb().get_center()
	await _go(left, tip + Vector3(0.3, 0.1, 0))
	await _go(left, tip)
	await _grip(left, true)
	check("a hand takes an antenna", ear.holder == left)
	await _swing(left, ear, tip, 30)
	await _grip(left, false)
	await _go(left, tip + Vector3(0.4, 0.3, 0))
	await _frames(20)
	check("an antenna left out of place detunes the picture (%.0f degrees, detune %.2f)" % [rad_to_deg(ear.angle()), tv.detune], tv.detune > 0.9 and absf(rad_to_deg(ear.angle()) - 30) < 6)
	ear.set_angle(deg_to_rad(4.0))
	ear.body.freeze = false
	await _frames(40)
	check("near its middle it catches there, and the picture is clear", absf(ear.angle()) < 0.01 and tv.detune < 0.01)

	# Where an episode starts, by the "Episodes start" setting, from tools/media.py's starts.json.
	var kept: Dictionary = tv.starts
	tv.starts = {"S03E09": {"intro": 0.0, "couch": 66.2, "show": 78.6}, "S04E05": null,
			"S03E07": {"intro": 42.5, "couch": 108.7, "show": 121.1}}
	var at := func(file: String, intro: String) -> float: return tv.start_at("user://episodes/" + file, intro)
	check("with the opening, an episode starts at its beginning", at.call("S03E09.ogv", "full") == 0.0)
	check("at the couch gag, or after the opening, where starts.json says",
			at.call("S03E09.ogv", "couch") == 66.2 and at.call("S03E09.ogv", "show") == 78.6 and tv._jump_at < 0.0)
	check("one with no opening found starts at its beginning", at.call("S04E05.ogv", "show") == 0.0)
	check("a scene before the opening plays first, and the opening is to be jumped over",
			at.call("S03E07.ogv", "show") == 0.0 and tv._jump_at == 42.5 and tv._jump_to == 121.1)
	check("a short clip starts.json doesn't know starts at its beginning", at.call("S01E01 Test Signal.ogv", "show") == 0.0)
	tv.starts = kept
	for i in 60:
		if tv.video.is_playing() and tv.static_left <= 0.0:
			break
		await _frames(1)
	tv._jump_at = 0.0   # the test signal is a second long: its "opening" comes at once, and is jumped to 0.6 s
	tv._jump_to = 0.6
	await _frames(2)
	check("playing, it jumps over the opening when it comes (at %.2f s)" % tv.video.stream_position,
			tv._jump_at < 0.0 and tv.video.stream_position >= 0.55)

	# The plug pulled from the wall: the set goes off and stays dead until it is back in.
	check("the set is on and plugged in", tv.on and tv.plugged)
	await _go(left, tv.socket + Vector3(0.3, 0.2, 0.3))
	await _go(left, tv.socket)
	await _grip(left, true)
	check("a hand takes the plug, and the set goes off", tv.plug.holder == left and not tv.plugged and not tv.on)
	await _go(left, tv.socket + Vector3(0.3, 0.1, 0.2), 30)
	tv._power()
	check("unplugged, the ON button does nothing", not tv.on)
	await _go(left, tv.socket + Vector3(3, 0.5, 0), 120)
	check("the cord is only so long: the plug leaves the hand (%.2f m from the set)" % tv.plug.body.global_position.distance_to(tv.cord_from), tv.plug.holder == null and tv.plug.body.global_position.distance_to(tv.cord_from) < tv.CORD + 0.05)
	await _grip(left, false)
	await _frames(40)
	await _go(left, tv.plug.body.global_position + Vector3(0, 0.3, 0), 60)
	await _go(left, tv.plug.body.global_position)
	await _grip(left, true)
	check("picked up off the floor", tv.plug.holder == left)
	await _go(left, tv.socket + Vector3(0.2, 0, 0), 60)
	await _go(left, tv.socket + Vector3(0.01, 0, 0), 20)
	await _frames(5)
	check("pushed back into the outlet it stays there", tv.plugged and tv.plug.holder == null and tv.plug.body.global_position.distance_to(tv.socket) < 0.01)
	await _grip(left, false)
	tv._power()
	check("and the set switches on again", tv.on)
	tv._power()
	await _frames(60)
	check("switched off, the picture has collapsed and gone dark", not tv.on and tv.off_left <= 0.0 and tv.picture.get_shader_parameter("mode") == 0)
	await _go(left, Vector3(2, 1.5, -2), 40)


func _lights() -> void:
	var switch: Node = app.house.behaviours.filter(func(b: Node) -> bool:   # one that lights its own room: the porch light's lights a yard
		return String(b.name).begins_with("light_switch") and b.room == b.home)[0]
	var wall: MeshInstance3D = switch.room.find_child("wall*", true, false)
	var paint := wall.get_surface_override_material(0) as BaseMaterial3D
	var lit := paint.albedo_color
	switch.hit(null, Vector3.ZERO, 1.0)
	check("a light switch that is hit darkens its room", not switch.on and paint.albedo_color.v < lit.v * 0.7)
	app.house.light(switch.room, true)   # as a ceiling lamp's pull chain does
	check("the lights switched on by something else, the switch follows", switch.on and paint.albedo_color.is_equal_approx(lit))
	switch.hit(null, Vector3.ZERO, 1.0)
	check("and its next touch switches them off", not switch.on and paint.albedo_color.v < lit.v * 0.7)
	app.house.tidy()
	check("tidying switches the lights back on", switch.on and paint.albedo_color.is_equal_approx(lit))


# Every light switch lies flat on a wall: thin from front to back, with a wall right behind its back.
# One turned the wrong way stands out of the wall edge-on, and seems to float.
func _switches_flat() -> void:
	var space: PhysicsDirectSpaceState3D = app.player.get_world_3d().direct_space_state
	for switch: Node in app.house.behaviours.filter(func(b): return b.get_script().resource_path.ends_with("/light_switch.gd")):
		var box: AABB = switch.plate.global_transform * switch.plate.mesh.get_aabb()
		var thin := box.size.min_axis_index()
		var flat := false
		for side in [-1.0, 1.0]:   # its front faces one way or the other along its thin side
			var out := Vector3.ZERO
			out[thin] = side
			var middle: Vector3 = switch._middle
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(middle + out * 0.3, middle - out * 0.1, Layers.WORLD))
			var back := box.position[thin] if side > 0.0 else box.end[thin]   # the face away from the front
			flat = flat or (not hit.is_empty() and absf(hit.position[thin] - back) < 0.005)
		check("the light switch in %s lies flat on its wall" % switch.home.name, thin != Vector3.AXIS_Y and flat)


# Every part a behaviour makes for a hand to press or pinch sits on the thing it is part of: its back on that
# thing, or in it. One placed by a guessed number floats beside it instead (the blender's button did, by
# 2 cm; the tissue box's pop-up tissue hung 1.5 cm over the tissue in it). The build's own parts are cut out of the
# thing, so they are left out. Looked for from the middle of its front and halfway to each edge, along the
# way it is pushed (a pinched part: down, into what it rises from), since its back may be sunk in the thing:
# one of them must meet the thing no more than 2 mm past its back.
func _made_parts_on() -> void:
	var parts := []   # [the part, the way into its thing, in its parent's frame]
	for pb: PushButton in get_tree().get_nodes_in_group(PushButton.GROUP):
		parts.append([pb.part, pb._push])
	for h: Node in get_tree().get_nodes_in_group(Holdable.GROUP):
		if not (h is Carried) and h.get_parent() is MeshInstance3D:
			var pinched := h.get_parent() as MeshInstance3D
			# Follow each mounting axis. World down misses a dashboard or a tilted lever.
			var into := (pinched.get_parent() as Node3D).global_basis.inverse() * Vector3.DOWN
			if h is Knob:
				into = pinched.basis * h.axis
			elif h is FlipSwitch:
				into = -pinched.position   # back along the shaft to its pivot
			parts.append([pinched, into])
	for entry in parts:
		var btn := entry[0] as MeshInstance3D
		if btn == null or btn.mesh == null or not House.extras(btn).is_empty():
			continue
		var host: Node = btn.get_parent()
		while host != null and not (host is MeshInstance3D and (host as MeshInstance3D).mesh != null):
			host = host.get_parent()
		if host == null:
			continue
		var push := (btn.basis.inverse() * (entry[1] as Vector3)).normalized()   # in the part's own frame
		var box := btn.mesh.get_aabb()
		var half := 0.0
		for i in 8:
			half = maxf(half, (box.get_endpoint(i) - box.get_center()).dot(push))
		var front := box.get_center() - push * half
		var starts: Array[Vector3] = [front]
		var along := push.abs().max_axis_index()
		for axis in 3:
			for way: float in [-0.25, 0.25]:
				if axis != along:
					var spot := front
					spot[axis] += box.size[axis] * way
					starts.append(spot)
		var gap := INF
		for other: MeshInstance3D in [host] + host.find_children("*", "MeshInstance3D", true, false):
			if other == btn or btn.is_ancestor_of(other) or other.mesh == null or _is_ink(other):
				continue
			var faces := other.mesh.generate_triangle_mesh()
			var to_other := other.global_transform.affine_inverse() * btn.global_transform
			# Short segments miss small triangles on the switch shaft. A unit ray
			# finds them, and the measured gap still decides whether they touch.
			var ray := (to_other.basis * push).normalized()
			for start in starts:
				var hit := faces.intersect_ray(to_other * start, ray)
				if not hit.is_empty():
					gap = minf(gap, (to_other.affine_inverse() * hit.position - start).length() - 2.0 * half)
		check("%s sits on %s (%.1f mm off it)" % [btn.name, host.name, gap * 1000.0], gap <= 0.002)


# A cap across the bottom of a loose thing is set 2 mm up into it (tools/blender/build_room.py `set_foot_in`). Left
# in the plane the thing stands on, it flickers with the counter it is put down on, wherever it shows from
# above: through the blender's glass jug, into its hollow base. A room built before that fails here until
# it is built again.
func _feet_set_in() -> void:
	var flat: Array[String] = []
	for c in get_tree().get_nodes_in_group(Holdable.GROUP):
		if not (c is Carried and c.looks is MeshInstance3D):
			continue
		var mesh: Mesh = (c.looks as MeshInstance3D).mesh
		var lowest := mesh.get_aabb().position.y
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s)
			if mat == null or not mat.resource_name.begins_with("cap "):
				continue
			var arrays := mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(verts.size()))
			for i in range(0, idx.size(), 3):
				if verts[idx[i]].y < lowest + 0.001 and verts[idx[i + 1]].y < lowest + 0.001 and verts[idx[i + 2]].y < lowest + 0.001:
					flat.append(String(c.looks.name))
					break
	check("no loose thing has a cap in the plane it stands on (%s)" % ", ".join(flat), flat.is_empty())


func _is_ink(mi: MeshInstance3D) -> bool:
	return mi.material_override == app.house.ink_material or mi.material_override == app.house.line_material


# The player's own hand on the house's own curtains.
func _curtains() -> void:
	await _frames(72 * 3)   # just hung, they are still swinging
	for cloth: Cloth in get_tree().get_nodes_in_group(Holdable.GROUP).filter(func(h): return h is Cloth and not h.rag):
		var middle := cloth._corner + cloth._across / 2.0 + cloth._down * 0.6
		var hung := []
		for i in cloth._columns * cloth._rows:
			hung.append(cloth.soft.get_point_transform(i))
		var down := Vector3.DOWN   # the left palm (its +X) to the curtain, fingers (its -Z) up
		left.global_basis = Basis(-cloth._out, down.cross(-cloth._out), down)
		await _go(left, middle + cloth._out * 0.3, 30)
		await _frames(20)   # the hand you see has come round the furniture
		await _go(left, middle - cloth._out * 0.15, 45)   # an open hand, flat onto it and on into the wall
		await _frames(20)
		var forward := 0.0   # how far any of it has come out from where it hung: beside the hand it puckers a little
		var through := 0     # points in front of one of the hand's balls
		for i in hung.size():
			var point: Vector3 = cloth.soft.get_point_transform(i)
			forward = maxf(forward, (point - hung[i]).dot(cloth._out))
			for ball: Node3D in get_tree().get_nodes_in_group(Hands.PUSHERS):
				var off := point - ball.global_position
				if off.dot(cloth._out) > 0.0 and (off - cloth._out * off.dot(cloth._out)).length() < Hands.PUSH * 0.8 and off.length() < 0.3:
					through += 1
		check("an open hand pressed on the %s does not go through it: no cloth is in front of the hand (%d points), and none whips out (%.3f m forward)" % [cloth._pattern.name, through, forward], through == 0 and forward < 0.08)
		var seen := Hands.collision_hand(left).global_position
		check("and the hand rests on it: it stops where the curtain hangs (%.3f m past the wall)" % -(seen - cloth._wall).dot(cloth._out), (seen - cloth._wall).dot(cloth._out) > 0.01)
		await _go(left, middle + cloth._out * 0.3, 30)
	left.global_basis = Basis.IDENTITY
	# Taken by its hem and pulled along the wall, a curtain is drawn: its rings slide, and it stays.
	var curtain: Cloth = get_tree().get_nodes_in_group(Holdable.GROUP).filter(func(h): return h is Cloth and not h.rag)[0]
	var hem := curtain._corner + curtain._across * 0.1 + curtain._down * 0.8
	await _go(left, hem + curtain._out * 0.3, 30)
	await _go(left, hem + curtain._out * 0.03, 20)
	await _grip(left, true)
	check("a hand takes the curtain", curtain.holder == left)
	await _go(left, hem + curtain._across.normalized() * 0.3 + curtain._out * 0.1, 60)
	await _grip(left, false)
	await _go(left, hem + curtain._out * 0.5, 20)
	await _frames(144)
	var drawn: float = (curtain.soft.get_point_transform((curtain._rows - 1) * curtain._columns) - curtain._corner).dot(curtain._across.normalized())
	check("pulled aside and let go, the curtain stays drawn (its edge %.2f m along, its first ring %.2f m)" % [drawn, curtain._rings[0]], drawn > 0.08 and curtain._rings[0] > 0.08)
	curtain.tidy()
	await _frames(72)
	check("tidied, it hangs across its rail again", curtain._rings[0] < 0.001)


func _kitchen_things() -> void:
	# A plate out of the dish rack, and a shaker off the stove.
	for part_name in ["Loose cup", "Loose salt shaker"]:
		var thing: Carried = _holdable(part_name)
		var middle := thing.body.global_transform * thing.box.get_center()
		var beside := middle + Vector3(-0.04, 0.03, -0.04)   # the left palm is on its west side, facing it
		left.global_basis = Basis.IDENTITY
		await _go(left, beside + Vector3(0, 0.3, 0.3), 30)
		await _go(left, beside)
		await _grip(left, true)
		await _go(left, beside + Vector3(0, 0.2, 0.2), 20)
		check("a hand lifts the %s" % part_name, thing.holder == left and thing.body.global_position.distance_to(middle + Vector3(0, 0.2, 0.2)) < 0.12)
		var fingers := Hands.fingers(left)
		var shut: float = fingers.curl.get("Middle", 0.0)
		check("its fingers have shut on the %s, not into a fist (%.2f of the way)" % [part_name, shut], shut > 0.1 and shut < 1.0)
		await _frames(10)   # it has caught the hand up, and the fingers have closed
		var on_it := [false]   # read as the fingers are drawn: afterwards the skeleton gives the pose without them
		fingers.modification_processed.connect(func() -> void: on_it[0] = ["Middle_Intermediate", "Middle_Distal", "Middle_Tip"].any(
				func(bone: String) -> bool: return thing.touches(Hands.seen_bone(left, bone), 0.015)), CONNECT_ONE_SHOT)
		await _frames(2)
		check("and the middle finger you see is on it", on_it[0])
		await _grip(left, false)
		check("let go, the hand is its own again", fingers.curl.is_empty())
		await _frames(60)
		check("let go, it falls and comes to rest above the floor (%.2f m up)" % thing.body.global_position.y, thing.body.global_position.y > 0.0 and thing.body.global_position.y < 1.2)
	await _go(left, Vector3(6, 1.5, -2), 30)

	# A cup on the floor is nothing the walking body can climb, and it is made of something.
	var cup: Carried = _holdable("Loose cup")
	check("a loose cup is not ground the body stands on", cup.body.collision_layer & (Layers.WORLD | Layers.FURNITURE) == 0)
	check("a cup is glass: it lands dead (%.2f kg)" % cup.body.mass, cup.body.physics_material_override.bounce < 0.2 and cup.body.mass >= 0.05)
	check("a chair still stops the walking body", _holdable("Loose chair south").body.collision_layer & Layers.FURNITURE != 0)

	# The pot sits in the coffee maker and goes where it goes, until a hand takes it.
	var maker: Carried = _holdable("Loose coffee maker")
	var pot: Carried = _holdable("Loose coffee pot")
	maker.tidy()
	pot.tidy()
	await _frames(5)
	var apart := pot.body.global_position - maker.body.global_position
	var top := maker.body.global_transform * (maker.box.get_center() + Vector3(0, maker.box.size.y * 0.5, 0))
	await _go(left, top + Vector3(0, 0.3, 0), 30)
	await _go(left, top)
	await _grip(left, true)
	await _go(left, top + Vector3(0, 0.2, 0), 20)
	await _frames(10)
	check("a hand lifts the coffee maker by its top", maker.holder == left)
	check("the pot rides in it", (pot.body.global_position - maker.body.global_position).distance_to(apart) < 0.02)
	await _go(left, top + Vector3(0, 0.02, 0), 40)
	await _grip(left, false)
	await _frames(60)
	var glass := pot.body.global_transform * pot.box.get_center()
	await _go(left, glass + Vector3(-0.3, 0, 0), 30)
	await _go(left, glass)
	await _grip(left, true)
	await _go(left, glass + Vector3(-0.3, 0.1, 0), 20)
	check("a hand takes the pot out of the coffee maker", pot.holder == left and pot.seat == null and pot.body.global_position.distance_to(maker.body.global_position) > 0.2)
	var back := [false]
	pot.put_back.connect(func(): back[0] = true, CONNECT_ONE_SHOT)
	await _go(left, glass + Vector3(-0.03, 0.02, 0), 30)
	await _grip(left, false)
	await _frames(30)
	check("let go at its place, the pot goes back into the coffee maker", back[0] and pot.seat == maker and (pot.body.global_position - maker.body.global_position).distance_to(apart) < 0.02)

	# The toaster: the lever goes down and stays, then pops up by itself.
	var lever := PushButton.on(app.house.find_child("moving toaster lever", true, false))
	lever.press()
	await _frames(10)
	check("the toaster's lever stays down (%.3f m)" % lever.depth, lever.stays and lever.depth > 0.03)
	await _frames(72 * 2 + 20)
	check("and two seconds later pops up", not lever.stays and is_zero_approx(lever.depth))
	check("the microwave has a door on a hinge", _holdable("moving microwave door") is Hinge)
	check("the stove has six dials that turn", get_tree().get_nodes_in_group(Holdable.GROUP).filter(func(h): return h is Knob and String(h.part.name).begins_with("moving stove dial")).size() == 6)

	# Glass breaks when it lands hard, and is whole again when the room is tidied.
	var tumbler: Carried = _holdable("Loose cup")
	tumbler.tidy()
	await _frames(2)
	var rack := tumbler.body.global_position
	var floor_spot := Vector3(rack.x, 1.3, rack.z + 1.0)
	check("set down gently, a glass stays whole", not tumbler.broken)
	tumbler.seat = null   # off the rack, as a hand would take it
	tumbler.body.freeze = false
	tumbler.body.global_position = floor_spot
	tumbler.body.linear_velocity = Vector3(0, -4, 0)
	await _frames(40)
	check("a glass that lands hard breaks", tumbler.broken and not tumbler.looks.visible and is_instance_valid(tumbler._shards))
	tumbler.tidy()
	await _frames(2)
	check("tidying makes it whole, back in the rack", not tumbler.broken and tumbler.looks.visible and tumbler.body.global_position.distance_to(rack) < 0.01)

	# Water: the tap runs into the basin, which drains. A glass under it fills, and pours out when tipped.
	var tap := _behaviour("tap", "kitchen")
	var spout: Hinge = _holdable("moving spout", "kitchen")   # waits to one side, over the other basin, and swings across both
	var basin: Vessel = tap.basins[0]
	var vessel: Vessel = tumbler.looks.find_children("*", "Vessel", false, false)[0]
	check("a glass upside down in the rack catches nothing", vessel.catches(vessel.global_position + Vector3(0, 0.3, 0)) == -INF)
	tap.run(true)
	await _frames(72)
	var under_it: Vessel = tap.basins[1]
	check("the tap on, water runs into the basin under its spout (%.2f l)" % under_it.water, tap.water.flow == 1.0
			and under_it.water > 0.05 and under_it._surface.visible and basin.water < 0.01)
	spout.set_angle(deg_to_rad(-35.0))   # swing over the middle of the left bowl so the glass stands clear of the centre divider
	await _frames(4)
	tumbler.seat = null
	var stands := basin.global_position + Vector3(0, vessel.deep / 2.0 + 0.002, 0)   # on the basin's floor...
	stands.x = tap.water.global_position.x                                           # ...under the spout, mouth up
	stands.z = tap.water.global_position.z
	tumbler.body.global_transform = Transform3D(Basis(Vector3.RIGHT, PI), stands)
	check("a glass stands under the spout with room to spare (%.3f m)" % (tap.water.global_position.y - stands.y - vessel.deep / 2.0), tap.water.global_position.y - stands.y - vessel.deep / 2.0 > 0.1)
	await _frames(72 * 3)
	check("a glass under the tap fills to the brim (%.2f of %.2f l)" % [vessel.water, vessel.holds], vessel.water > vessel.holds * 0.9 and vessel._surface.visible)
	check("and what runs over goes into the basin (%.2f l)" % basin.water, basin.water > 0.05)
	tap.run(false)
	await _frames(72 * 5)
	check("the tap off, the basin drains (%.3f l)" % basin.water, tap.water.flow == 0.0 and basin.water < 0.01)
	spout.set_angle(0.0)
	await _frames(4)
	var spout_end: Vector3 = tap.water.global_position
	await _go(left, spout_end + Vector3(-0.3, 0.02, 0), 30)
	await _go(left, spout_end + Vector3(0.3, 0.02, 0), 40)   # an open hand knocks through it
	await _go(left, spout_end + Vector3(-0.3, 0.02, 0), 40)
	check("a knock does not swing the spout (%.1f degrees)" % rad_to_deg(spout.angle()), absf(spout.angle()) < deg_to_rad(1.0))
	await _go(left, spout_end + Vector3(0, 0.02, 0), 20)
	await _grip(left, true)
	await _swing(left, spout, spout_end + Vector3(0, 0.02, 0), 40.0)
	await _grip(left, false)
	await _go(left, spout_end + Vector3(0, 0.3, 0.3), 20)
	await _frames(30)
	check("taken in a hand it swings, and stays where it is left (%.1f degrees)" % rad_to_deg(spout.angle()), absf(rad_to_deg(spout.angle()) - 40.0) < 8.0)
	spout.set_angle(deg_to_rad(45))
	tap.run(true)
	await _frames(72)
	check("the spout swung across, water runs into the other basin (%.2f l)" % tap.basins[1].water, tap.basins[1].water > 0.05 and basin.water < 0.01)
	tap.run(false)
	spout.tidy()
	await _frames(10)
	check("tidied, the centered spout points straight ahead over the middle divider", absf(spout.angle()) < 0.001 and not tap.water._find_divider_split(Vector3(tap.water.global_position.x, basin.global_position.y + basin.deep, tap.water.global_position.z)).is_empty())
	# Room under the spout: a tall glass or a pot fits. The handles stand well apart from the spout, so a
	# hand on a handle takes the handle, never the spout, and turns it.
	var under: float = tap.water.global_position.y - basin.global_position.y
	check("the spout is high over the basin's floor (%.2f m)" % under, under >= 0.2)
	var spout_box: AABB = spout.part.global_transform * (spout.part as MeshInstance3D).mesh.get_aabb()
	for knob: Knob in tap.handles:
		var handle_box: AABB = knob.part.global_transform * (knob.part as MeshInstance3D).mesh.get_aabb()
		var clearance := maxf(handle_box.position.x - spout_box.end.x, spout_box.position.x - handle_box.end.x)
		check("the %s handle stands clear of the spout (%.2f m)" % [knob.part.name, clearance], clearance >= 0.1)
		left.global_basis = Basis.IDENTITY
		await _go(left, handle_box.get_center() + Vector3(0, 0.15, 0.15), 15)
		await _go(left, handle_box.get_center(), 15)
		await _grip(left, true)
		check("a hand on the %s handle takes it, not the spout" % knob.part.name, knob.holder == left and spout.holder == null)
		for i in 20:   # the hand turns, as on a tap
			left.global_basis = Basis(knob.part.global_basis * knob.axis.normalized(), deg_to_rad(40.0) * (i + 1) / 20.0)
			await _frames(1)
		check("turned, it runs the water (%.2f)" % tap.water.flow, tap.water.flow > 0.3)
		await _grip(left, false)
		left.global_basis = Basis.IDENTITY
		await _go(left, handle_box.get_center() + Vector3(0, 0.3, 0.3), 15)
		tap.run(false)
		await _frames(2)
	var full := vessel.water
	tumbler.body.global_transform = Transform3D(Basis(Vector3.RIGHT, PI) * Basis(Vector3.FORWARD, deg_to_rad(110)), floor_spot)
	await _frames(108)
	check("tipped, the glass pours out (%.2f l left of %.2f)" % [vessel.water, full], vessel.water < 0.02 and full > 0.15)
	check("and leaves a puddle on the floor", not get_tree().get_nodes_in_group(Water.PUDDLES).is_empty())
	await _frames(72 * 8)
	check("the spill stays until cleaned", not get_tree().get_nodes_in_group(Water.PUDDLES).is_empty())
	app.settings.step("spills", 1)
	app._apply_settings()
	await _frames(72 * 8)
	check("which dries with automatic drying", get_tree().get_nodes_in_group(Water.PUDDLES).is_empty())
	app.settings.reset("spills")
	app._apply_settings()
	tumbler.tidy()

	# The phone: lifting the handset picks up, putting it back hangs up.
	var phone := _behaviour("phone")
	var handset: Carried = _holdable("Loose moving phone handset")
	var cradle := handset.body.global_transform * handset.box.get_center()
	await _go(left, cradle + Vector3(0, 0.3, 0), 30)
	await _go(left, cradle)
	await _grip(left, true)
	await _go(left, cradle + Vector3(-0.2, 0.1, 0), 20)   # up and out to the room
	check("lifting the handset picks up the phone", handset.holder == left and phone.off_hook and phone.voice.playing)
	await _go(left, cradle + Vector3(0, 0.03, 0), 20)
	await _grip(left, false)
	await _frames(10)
	check("putting it back hangs up", not phone.off_hook and not phone.voice.playing and handset.body.freeze)
	await _go(left, Vector3(6, 1.5, -2), 30)

	# What moves carries its own outline: none is left behind on the wall or in the air.
	for part_name in ["lamp shade", "light switch"]:
		var part: Node = app.house.get_node("kitchen").find_child(part_name, true, false)
		check("the %s carries its own outline" % part_name, part.find_children("Ink*", "MeshInstance3D", false, false).size() == 1)

	# Cloth. The rag on the oven door comes away in the hand, and dropped it lies on the floor.
	var rag: Cloth = _holdable("moving oven rag")
	var hem: Vector3 = rag.soft.get_point_transform(rag._foot)
	check("the rag hangs on the oven door", not rag.loose and rag.out_of_place() < 0.05)
	# It is folded over the door's bar itself: one row just behind the bar's top, the next just in front. (The bar, from the kitchen's spec.)
	var bar_box := AABB(Vector3(4.44 + 2.626, 0.693, -3.961), Vector3(0.538, 0.024, 0.013))
	var back_row: Vector3 = rag.soft.get_point_transform(rag._pins[0])
	var front_row: Vector3 = rag.soft.get_point_transform(rag._pins[rag._columns])
	check("the rag lies on top of the bar (%.3f m above it)" % (front_row.y - bar_box.end.y), absf(front_row.y - bar_box.end.y) < 0.005 and absf(back_row.y - bar_box.end.y) < 0.005)
	check("and hangs down both sides of it (%.3f m in front, %.3f m behind)" % [front_row.z - bar_box.end.z, bar_box.position.z - back_row.z],
			front_row.z - bar_box.end.z > 0.0 and front_row.z - bar_box.end.z < 0.01 and bar_box.position.z - back_row.z > 0.0 and bar_box.position.z - back_row.z < 0.01)
	check("in line with the bar's length", front_row.x > bar_box.position.x and front_row.x < bar_box.end.x)
	# The oven door drops open, and the rag on its bar goes with it.
	var oven: Hinge = _holdable("moving oven door")
	for i in 72:
		oven.set_angle(deg_to_rad(85.0 * (i + 1) / 72.0))
		await get_tree().physics_frame
	await _frames(72)
	var bar: Vector3 = rag.soft.get_point_transform(rag._pins[0])
	var hangs: Vector3 = rag.soft.get_point_transform(rag._foot)
	check("the oven door opens downward (its bar is %.2f m off the floor)" % bar.y, bar.y < 0.4 and bar.y > 0.15)
	check("the rag stays on the bar and hangs from it (hem %.2f m below)" % (bar.y - hangs.y), not rag.loose and bar.y - hangs.y > 0.1)
	for i in 72:
		oven.set_angle(deg_to_rad(85.0 * (71 - i) / 72.0))
		await get_tree().physics_frame
	await _frames(72 * 2)
	check("shut again, the rag hangs as it did (%.2f m off)" % rag.out_of_place(), not rag.loose and rag.out_of_place() < 0.06)
	hem = rag.soft.get_point_transform(rag._foot)
	await _go(left, hem + Vector3(0, 0.1, 0.4), 30)
	await _go(left, hem + Vector3(0, 0.05, 0.02))
	await _grip(left, true)
	check("a hand takes the rag, and it comes off its rail", rag.holder == left and rag.loose)
	await _go(left, hem + Vector3(0, 0.6, 0.5), 40)
	await _frames(20)
	var in_hand: Vector3 = rag.soft.get_point_transform(rag._point)
	check("it comes with the hand (%.2f m from it)" % in_hand.distance_to(left.global_position), in_hand.distance_to(left.global_position) < 0.1)
	await _grip(left, false)
	await _frames(72 * 2)
	var lies := 0.0
	var lowest := INF
	for i in rag._columns * rag._total:
		lies = maxf(lies, rag.soft.get_point_transform(i).y)
		lowest = minf(lowest, rag.soft.get_point_transform(i).y)
	check("and is drawn clear of the floor, so the two don't flicker (lowest point %.3f m)" % lowest, lowest + rag._paint.get_shader_parameter("lift") > 0.004)
	check("let go, it lies on the floor (highest point %.2f m)" % lies, lies < 0.15 and lies > -0.02)
	await _go(left, Vector3(6, 1.5, -2), 30)

	# A curtain pulled aside is put back by tidying (that it stays drawn until then is in _curtains).
	var curtain: Cloth = _holdable("moving curtain east")
	hem = curtain.soft.get_point_transform(curtain._foot)
	await _go(left, hem + Vector3(0, 0.3, 0.3), 30)
	await _go(left, hem + Vector3(0, 0.1, 0.02))
	await _grip(left, true)
	check("a hand takes a curtain", curtain.holder == left)
	await _go(left, hem + Vector3(-0.25, 0.2, 0.25), 30)
	check("the curtain is pulled aside (%.2f m)" % curtain.soft.get_point_transform(curtain._foot).distance_to(hem), curtain.soft.get_point_transform(curtain._foot).distance_to(hem) > 0.1)
	await _grip(left, false)
	await _go(left, Vector3(6, 1.5, -2), 30)
	curtain.tidy()
	await _frames(72 * 4)
	check("let go and tidied, it hangs straight again (%.2f m off)" % curtain.soft.get_point_transform(curtain._foot).distance_to(hem), curtain.soft.get_point_transform(curtain._foot).distance_to(hem) < 0.06)

	# Things that swing: knocked, they move; left alone, they come back to rest where they were.
	for body_name in ["Swinging hanging lamp", "Swinging hanging fruit basket", "Swinging moving plant stem", "Swinging moving plant leaf top"]:
		var body := app.house.find_child(body_name, true, false) as RigidBody3D
		check("%s is there" % body_name, body != null)
		if body == null:
			continue
		var rest := body.global_transform
		check("%s hangs still" % body_name, body.global_position.distance_to(rest.origin) < 0.005 and body.linear_velocity.length() < 0.05)
		body.apply_impulse(Vector3(0.6, 0, 0.3), Vector3(0, -0.2 * body.gravity_scale, 0))
		await _frames(15)
		var swung := body.global_basis.get_rotation_quaternion().angle_to(rest.basis.get_rotation_quaternion())
		check("knocked, %s swings (%.0f degrees)" % [body_name, rad_to_deg(swung)], swung > deg_to_rad(2.0))
		await _frames(72 * 12)
		var left_over := body.global_basis.y.angle_to(rest.basis.y)
		check("%s settles back (%.1f degrees off)" % [body_name, rad_to_deg(left_over)], left_over < deg_to_rad(3.0))
	# A hanging thing knocked at a wall stops at it.
	var basket := app.house.find_child("Swinging hanging fruit basket", true, false) as RigidBody3D
	var wall: float = basket.global_position.x - 0.32   # the kitchen's west wall: the basket hangs 32 cm from it
	var nearest := INF
	basket.apply_impulse(Vector3(-3, 0, 0), Vector3(0, -0.5, 0))
	for i in 72:
		await get_tree().physics_frame
		nearest = minf(nearest, basket.global_position.x - wall)
	check("the fruit basket knocked at the wall stops at it (its foot comes within %.2f m)" % nearest, nearest > 0.0 and nearest < 0.25)

	# A leaf of the plant bends in the hand and springs back.
	var leaf: Swinging = _holdable("Swinging moving plant leaf east")
	var upright := leaf.body.global_basis
	var tip := leaf.body.global_transform * (leaf.box.get_center() + Vector3(leaf.box.size.x * 0.4, 0, 0))
	await _go(left, tip + Vector3(0, 0.3, 0.3), 30)
	await _go(left, tip)
	await _grip(left, true)
	check("a hand takes a leaf of the plant", leaf.holder == left)
	await _go(left, tip + Vector3(0, -0.12, 0), 30)
	await _frames(20)
	var bent := leaf.body.global_basis.get_rotation_quaternion().angle_to(upright.get_rotation_quaternion())
	check("the leaf bends with the hand (%.0f degrees)" % rad_to_deg(bent), bent > deg_to_rad(8.0))
	await _grip(left, false)
	await _go(left, Vector3(2, 1.5, -2), 30)
	await _frames(72 * 8)
	bent = leaf.body.global_basis.y.angle_to(upright.y)
	check("let go, it springs back (%.1f degrees off)" % rad_to_deg(bent), bent < deg_to_rad(3.0))
	app.house.tidy()
	await _frames(30)
	check("tidying hangs the rag back on the oven door", not rag.loose and rag.out_of_place() < 0.05)


# Each room's own test, if it has one: every script in tests/rooms/, in name order (tests/rooms/README.md).
# Each gets this node, so it can use check, _go, _grip, _frames, _holdable, _behaviour, app, left and right.
func _rooms(only := "") -> void:
	const FOLDER := "res://tests/rooms/"
	if not DirAccess.dir_exists_absolute(FOLDER):
		return
	var files := Array(DirAccess.get_files_at(FOLDER)).filter(func(f: String) -> bool: return f.ends_with(".gd"))
	files.sort()
	if only != "":
		files = files.filter(func(f: String) -> bool: return f.get_basename() in only.split(","))   # --room a,b: those, in name order
	for file: String in files:
		var before := failed
		var script := load(FOLDER + file) as GDScript
		if script == null or not script.can_instantiate():   # a room test that doesn't even load must not pass
			check("the room test %s loads (a script error?)" % file, false)
			print("ROOM TEST %s FAILED: it does not load" % file.get_basename())
			continue
		var test = script.new()   # untyped, so `run` is found when called
		if test is Node:
			add_child(test)
		await test.run(self)
		print("ROOM TEST %s %s" % [file.get_basename(), "ok" if failed == before else "%d FAILED" % (failed - before)])
		if test is Node:
			test.queue_free()
		app.grabber.release_all()
		for c in app.hands:
			squeezing[c] = false
			c.global_basis = Basis.IDENTITY
		await _go(left, Vector3(2, 1.5, -2))
		await _go(right, Vector3(2, 1.5, -2))
		app.house.tidy()
		await _frames(5)


# A wall spans four square metres. Cutting a centred one-metre opening must
# retain exactly three, even when a triangle crosses several faces of the box.
func _occlusion_opening() -> void:
	var cut := AABB(Vector3(-0.5, -0.5, -0.1), Vector3(1, 1, 0.2))
	var corners := PackedVector3Array([Vector3(-1,-1,0), Vector3(1,-1,0), Vector3(1,1,0), Vector3(-1,1,0)])
	var remains: Array[PackedVector3Array] = []
	for triangle in [[0,1,2], [0,2,3]]:
		House.RoomOccluder._outside(PackedVector3Array([corners[triangle[0]], corners[triangle[1]], corners[triangle[2]]]), cut, remains)
	var area := 0.0
	var opening_clear := true
	for piece in remains:
		for i in range(1, piece.size() - 1):
			area += (piece[i] - piece[0]).cross(piece[i+1] - piece[0]).length() * 0.5
			var ray: Variant = Geometry3D.ray_intersects_triangle(Vector3(0.1, 0.1, 1), Vector3.FORWARD, piece[0], piece[i], piece[i+1])
			if ray != null:
				opening_clear = false
	check("the wall occluder preserves the doorway and the wall around it", opening_clear and is_equal_approx(area, 3.0))


# A Quest on its stand can face down or be rolled on its side. The costly view
# must still point at the house, even when the head is offset from the origin.
func _bench_pose() -> void:
	var tour := preload("res://tests/bench.gd").new()
	tour.app = app
	tour._plan_walkthrough()
	var step: Dictionary = tour._steps.filter(func(s: Dictionary) -> bool: return s.name == "treehouse menu")[0]
	var head: Node3D = app.player.head
	var origin: Node3D = head.get_parent()
	var kept_origin := origin.global_transform
	var kept_head := head.transform
	head.transform = Transform3D(Basis.from_euler(Vector3(-1.1, 0.5, 0.8)), Vector3(0.14, 1.1, -0.26))
	tour._place(step)
	var eye: Vector3 = step.path[0]
	var look: Vector3 = step.path[1]
	var target := Transform3D(Basis.looking_at(look - eye), eye)
	check("the treehouse replay cancels tracked offset, pitch, yaw and roll", step.menu and head.global_transform.is_equal_approx(target))
	origin.global_transform = kept_origin
	head.transform = kept_head
	tour.free()


# Only what can be seen is drawn, and rooms nobody is near rest (lib/room_view.gd). Points here are in
# house coordinates (x east, y north, z up), as in a spec; upstairs is 2.74 higher.
func _room_view() -> void:
	_bench_pose()
	_occlusion_opening()
	var view: RoomView = app.house.view
	var at := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, z, -y)
	check("the house knows its rooms and the openings between them", view.on and view.rooms.size() == 20 and view.portals.size() >= 20)
	var camera := Camera3D.new()
	camera.fov = 90.0
	add_child(camera)
	camera.make_current()
	var drawn_in := func(room: String) -> int:   # how many of the room's own meshes are drawn: a mesh that only throws a shadow never is
		return app.house.get_node(room).find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return (m.layers & camera.cull_mask) != 0 and m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY).size()

	# In the upstairs hall, looking east along it, past Bart's shut door.
	var door: Door = _holdable("upstairs hall door", "barts-room")
	door.set_angle(0.0)
	camera.look_at_from_position(at.call(5.0, -0.35, 4.3), at.call(9.5, 0.4, 4.0))
	await _frames(3)
	view.settle()   # what went out of view is put away after half a second: now, for the count
	if Settings.pc_detail:
		check("the active camera excludes parked geometry", (camera.cull_mask & RoomView.PARKED) == 0)
		check("the yard lighting layer alone never draws a batch", (camera.cull_mask & House.YARD_SURFACE) == 0)
		var parked_yards := 0
		for i in view._nodes.size():
			if view._layers[i] & House.YARD_SURFACE and not view._shown[i]:
				var mask: int = view._nodes[i].layers
				check("hidden yard stays paired with its lantern", (mask & House.YARD_SURFACE) != 0 and (mask & camera.cull_mask) == 0)
				parked_yards += 1
		check("the upstairs view parks outdoor batches", parked_yards > 0)
	check("from the upstairs hall the basement isn't drawn", not view.drawn.has("room basement") and drawn_in.call("basement") == 0)
	check("nor the garage", not view.drawn.has("room garage") and drawn_in.call("garage") == 0)
	check("nor Bart's room, behind its shut door", not view.drawn.has("room barts-room"))
	check("but his door is, with its frame", (door.part.layers & camera.cull_mask) != 0 and view.drawn.has("door %d barts-room" % view.portals.find(view.portals.filter(func(p: Dictionary) -> bool: return p.door == door)[0])))
	door.set_angle(deg_to_rad(80.0))
	await _frames(3)
	check("open the door and Bart's room is drawn", view.drawn.has("room barts-room") and drawn_in.call("barts-room") > 20)
	door.set_angle(0.0)
	await _frames(3)
	check("shut it and it isn't", not view.drawn.has("room barts-room"))

	# Up the front stairs from their foot: the stairwell and the hall beyond it show through the hole.
	camera.look_at_from_position(at.call(6.24, -4.7, 1.6), at.call(6.24, -1.5, 3.6))
	await _frames(3)
	check("from the foot of the front stairs the stairwell and the upstairs hall are drawn", view.drawn.has("room stairwell") and view.drawn.has("room upstairs-hall"))
	check("and the bedrooms upstairs aren't", not view.drawn.has("room maggies-room") and not view.drawn.has("room parents-bedroom"))
	# Down the basement stairs from the kitchen hallway.
	var basement_door: Door = _holdable("moving basement door", "kitchen-hallway")
	if basement_door:
		basement_door.set_angle(deg_to_rad(85.0))
	camera.look_at_from_position(at.call(9.95, 4.3, 1.65), at.call(9.4, 1.2, -1.4))
	await _frames(3)
	check("from the kitchen hallway the basement shows down its stairs", view.drawn.has("room basement") and drawn_in.call("basement") > 20)
	# Out of view, it stays drawn for half a second, then is put away a few hundred things a frame.
	camera.look_at_from_position(at.call(5.0, -0.35, 4.3), at.call(9.5, 0.4, 4.0))
	await get_tree().process_frame   # two frames: well inside the half second, however fast the test runs
	await get_tree().process_frame
	check("looking away, the basement is still drawn for a moment", not view.drawn.has("room basement") and drawn_in.call("basement") > 20)
	await _frames(60)
	check("and then put away", drawn_in.call("basement") == 0)
	if basement_door:
		basement_door.set_angle(0.0)

	# Through windows: the upstairs stairwell's street-facing window opens straight onto the front yard,
	# and where the house bends round, another room's outside wall shows through the glass.
	camera.look_at_from_position(at.call(5.64, -4.5, 4.3), at.call(5.64, -10.5, 1.5))
	await _frames(3)
	check("out of the stairwell's street window the front yard is drawn, not a sky box", view.drawn.has("room front-porch") and not "front-porch" in view.neighbours("stairwell"))
	camera.look_at_from_position(at.call(15.2, 5.2, 1.6), at.call(16.2, 2.3, 1.0))
	await _frames(3)
	check("and out of the rumpus room's east window, the garage's", view.drawn.has("room garage") and not "garage" in view.neighbours("rumpus-room"))
	# But a room over or under the one beyond a window does not show through it: only the part of its box
	# out past the window's wall counts, and it must line up with the window's opening.
	camera.look_at_from_position(at.call(5.6, -3.0, 1.6), at.call(2.0, -3.1, 1.2))
	await _frames(3)
	check("from the front hall, looking out of the living room's windows, the bedroom over it isn't drawn", view.drawn.has("room living-room") and not view.drawn.has("room parents-bedroom"))
	camera.look_at_from_position(at.call(8.4, 0.5, 1.6), at.call(6.3, 4.8, 1.4))
	await _frames(3)
	check("nor the half bath, from the kitchen out of its window", view.drawn.has("room kitchen") and not view.drawn.has("room half-bath"))

	# In through windows, from the yard: on the front lawn, looking at the living room's bay window.
	check("all six front windows open on the porch (%d)" % view._windows_into.get("front-porch", []).size(), view._windows_into.get("front-porch", []).size() >= 6)
	camera.look_at_from_position(at.call(2.2, -8.0, 1.3), at.call(2.1, -5.3, 1.6))
	await _frames(3)
	check("from the front lawn the living room is drawn through its bay window", view.drawn.has("room front-porch") and view.drawn.has("room living-room") and drawn_in.call("living-room") > 20)
	var bay: Dictionary = view.windows.filter(func(w: Dictionary) -> bool: return w.room == "living-room" and w.axis == 2)[0]
	var hole := AABB(bay.corners[0], bay.corners[7] - bay.corners[0]).grow(RoomView.WALLS)   # the window, through both walls and a little out
	var panes := []   # glass or a sky panel drawn across it would hide the room
	for mi: MeshInstance3D in app.house.find_children("*", "MeshInstance3D", true, false):
		var info := House.extras(mi)
		if info.get("kind", "") == "sky" and not info.get("dome", false) and mi.is_visible_in_tree() and (mi.layers & camera.cull_mask) != 0 and hole.intersects(mi.global_transform * mi.get_aabb()):
			panes.append(String(mi.name))
	check("and nothing stands in the window to hide it (%s)" % ", ".join(panes), panes.is_empty())
	check("the TV room shows on through the living room's arch", view.drawn.has("room tv-room"))
	camera.look_at_from_position(at.call(2.2, -8.0, 1.3), at.call(2.2, -13.0, 1.3))
	await _frames(3)
	check("looking at the street, only the porch is drawn", view.drawn.keys() == ["room front-porch"])

	# Each yard's scene holds half of the outside of the house. From the back lawn, with the side path out of view,
	# the front half of the roof stands over the back one. The PC draws it, and nothing else of the front yard.
	camera.look_at_from_position(at.call(14.6, 13.0, 1.3), at.call(14.5, 3.0, 4.5))
	await _frames(3)
	view.settle()
	var seen := func(part: String) -> bool: return (app.house.get_node(part).layers & camera.cull_mask) != 0
	var shell := ["front-porch/StaticBatch", "front-porch/roof", "front-porch/garage roof"]
	check("from the back lawn the front yard is out of view", view.drawn.has("room back-yard") and not view.drawn.has("room front-porch"))
	check("and the front half of the house is %s" % ("whole" if Settings.pc_detail else "not drawn in the light look"),
			shell.all(func(part: String) -> bool: return seen.call(part) == Settings.pc_detail))
	check("but not the porch, nor the car", not seen.call("front-porch/porch roof") and not seen.call("front-porch/homers car"))

	# A room that comes into view is awake in the frame it is first drawn. From the garage, everything
	# upstairs rests. Then from the foot of the front stairs the upstairs hall is drawn, though it is not
	# next to the front hall, nor near the head (on the front porch) or the hands (in the TV room).
	camera.look_at_from_position(at.call(13.0, 0.5, 1.6), at.call(15.0, 0.5, 1.2))
	await _frames(3)
	view.settle()
	check("from the garage the upstairs hall rests", not view.awake.has("upstairs-hall") and not view.drawn.has("room upstairs-hall"))
	var phones: Array = app.house.behaviours.filter(func(b: Node) -> bool: return b.get_script().resource_path.ends_with("/phone.gd"))
	check("the %d telephones rest with their rooms" % phones.size(), phones.size() >= 3
			and phones.any(func(phone: Node) -> bool: return not phone.can_process())
			and phones.all(func(phone: Node) -> bool: return phone.can_process() == view.awake.has(String(phone.room.name))))
	camera.look_at_from_position(at.call(6.24, -4.7, 1.6), at.call(6.24, -1.5, 3.6))
	await get_tree().process_frame   # one frame: RoomView looked from here, then the frame was drawn
	var asleep := []   # rooms drawn this frame that are not awake, or have a worker that can't work
	for g: String in view.drawn:
		var room := g.trim_prefix("room ")
		if g.begins_with("room ") and not (view.awake.has(room) and view._workers[room].all(func(w: Node) -> bool: return w.can_process())):
			asleep.append(room)
	check("the first frame the upstairs hall is drawn, it is awake (not next to the front hall)", view.drawn.has("room upstairs-hall") and not "upstairs-hall" in view.neighbours("front-hall") and not view._workers["upstairs-hall"].is_empty() and asleep.is_empty())

	# Resting: the garage is far from the player (head on the front porch, hands in the TV room) and out of sight.
	camera.look_at_from_position(at.call(5.0, -0.35, 4.3), at.call(9.5, 0.4, 4.0))
	await _frames(3)
	view.settle()   # rooms go to rest one a frame: all of them, now
	var garage_door: Holdable = _holdable("kitchen hallway door", "garage")
	check("the garage rests while nobody is near it", not view.awake.has("garage") and not garage_door.can_process())
	await _go(left, at.call(13.0, 0.5, 1.2))
	await _frames(2)
	check("a hand in the garage wakes it", view.awake.has("garage") and garage_door.can_process())
	await _go(left, Vector3(2, 1.5, -2))
	await _frames(2)
	view.settle()
	check("and it rests again when the hand goes", not garage_door.can_process())

	# A rag carried out of its room is drawn where it is, not with its room, and goes on following the
	# hand where its own room is neither drawn nor awake. The player stands in the front hall, which is
	# not next to the kitchen, and carries the kitchen's rag there through the dining room.
	var rag: Cloth = _holdable("moving oven rag")
	var roaming := get_tree().get_nodes_in_group(Holdable.GROUP).filter(func(h: Holdable) -> bool: return h is Carried or (h is Cloth and h.rag))
	check("every loose thing and every rag can leave its room, and is drawn where it is", roaming.size() > 50 and roaming.all(func(h: Holdable) -> bool: return h.roams() and view._entry_of.has(h)))
	check("curtains, doors, drawers and knobs stay in their rooms", get_tree().get_nodes_in_group(Holdable.GROUP).filter(func(h: Holdable) -> bool: return h.roams()).size() == roaming.size())
	# What draws a loose thing is switched by that thing alone. One that rides on another hangs under it
	# (the coffee pot in its maker, the lid on the barbecue): switched with that too, it went out in your
	# hand when the room the maker was left in went out of view. Nor is it in a room's or a doorway's list.
	var draws_loose := {}   # a thing RoomView switches for a loose thing -> true
	var twice := []
	for entry: Dictionary in view._loose:
		for n in entry.nodes:
			if draws_loose.has(n):
				twice.append(String(view._nodes[n].get_parent().name) + "/" + String(view._nodes[n].name))
			draws_loose[n] = true
	for g: String in view._groups:
		for n in view._groups[g]:
			if draws_loose.has(n):
				twice.append("%s in '%s'" % [view._nodes[n].name, g])
	var pot: Holdable = _holdable("Loose coffee pot", "kitchen")
	check("a loose thing's meshes are switched by that thing alone, the coffee pot's too, in its maker (%d switched twice: %s)" % [twice.size(), ", ".join(twice.slice(0, 4))],
			twice.is_empty() and pot != null and not view._entry_of[pot].nodes.is_empty())
	app.player.spawn(at.call(5.6, -2.0, 0.0), 0.0)
	await _frames(5)
	await _go(right, at.call(5.0, -2.0, 1.2), 5)   # the other hand with the player
	var hem: Vector3 = rag.soft.get_point_transform(rag._foot)
	await _go(left, hem + Vector3(0, 0.1, 0.4), 30)
	await _go(left, hem + Vector3(0, 0.05, 0.02))
	await _grip(left, true)
	check("a hand takes the kitchen's rag", rag.holder == left and rag.loose)
	for p: Vector3 in [Vector3(7.94, 1.7, -2.5), Vector3(7.94, 1.7, -0.5), Vector3(7.94, 1.7, 1.0), Vector3(7.7, 1.7, 4.8), Vector3(6.2, 1.7, 4.8), Vector3(5.6, 1.6, 3.2)]:
		await _go(left, p, 40)
	camera.look_at_from_position(at.call(5.0, -0.8, 1.6), at.call(5.6, -4.0, 0.6))
	await _frames(3)
	view.settle()
	check("carried to the front hall, the kitchen is neither drawn nor awake (drawn %s, awake %s, flying %s)" % [view.drawn.keys(), view.awake.keys(), view._flying.map(func(e: Dictionary) -> String: return "%s at %s" % [e.thing.seen().name, e.thing.where()])],
			not view.drawn.has("room kitchen") and not view.awake.has("kitchen"))
	check("but the rag in the hand is drawn", (rag.soft.layers & camera.cull_mask) != 0)
	await _go(left, Vector3(5.2, 1.5, 3.7), 40)
	await _frames(10)
	var in_hand: Vector3 = rag.soft.get_point_transform(rag._point)
	check("and it follows the hand there (%.2f m from it)" % in_hand.distance_to(left.global_position), in_hand.distance_to(left.global_position) < 0.1)
	await _grip(left, false)
	await _go(left, Vector3(5.2, 1.5, 1.0), 10)
	await _frames(72 * 3)
	view.settle()
	var lies: Vector3 = rag.where()
	check("let go, it lies on the front hall's floor (%s)" % lies, view.rooms["front-hall"].has_point(lies + Vector3(0, 0.05, 0)) and lies.y < 0.2)
	check("and is drawn with the front hall, while that is in view", view.drawn.has("room front-hall") and (rag.soft.layers & camera.cull_mask) != 0)
	check("a thing a hair below the front hall's floor still lies in the front hall", view._room_of(Vector3(lies.x, -0.001, lies.z)) == "front-hall")
	camera.look_at_from_position(at.call(13.0, 0.5, 1.6), at.call(15.0, 0.5, 1.2))
	await _frames(3)
	# Out of view, the hall's own things stay on for half a second, and so does the rag: or a head at the
	# edge of a doorway switched a room's loose things off and on at every turn.
	check("just out of view, the rag stays drawn as long as the front hall's own things", not view.drawn.has("room front-hall") and view._held.has("room front-hall") and (rag.soft.layers & camera.cull_mask) != 0)
	view.settle()
	var lying: Dictionary = view._entry_of[rag]
	check("from the garage, neither the front hall nor the rag on its floor is drawn (hall drawn %s; the rag lies in \"%s\", flying %s, at %s)" % [view.drawn.has("room front-hall"), lying.at, lying.flying, rag.where()],
			not view.drawn.has("room front-hall") and (rag.soft.layers & camera.cull_mask) == 0)
	app.house.tidy()
	await _frames(30)
	check("tidying hangs it back on the oven door, drawn only when the kitchen is", not rag.loose and rag.out_of_place() < 0.05 and ((rag.soft.layers & camera.cull_mask) != 0) == view.drawn.has("room kitchen"))
	app.player.spawn(app.house.spawn_at, app.house.spawn_yaw)
	await _frames(5)
	await _go(left, Vector3(2, 1.5, -2), 5)
	await _go(right, Vector3(2, 1.5, -2), 5)

	app.head.make_current()
	camera.queue_free()
	await _frames(2)


# The stick, held forward or back: what XR Tools' own walker hands the body each step.
class Stick extends XRToolsMovementProvider:
	var push := Vector2.ZERO

	func physics_movement(_dt: float, body: XRToolsPlayerBody, _exclusive: bool) -> bool:
		body.ground_control_velocity = push
		return false


# The stairs: the stick walks the body from the front hall up to the upstairs hall, and back down.
func _stairs() -> void:
	var body: XRToolsPlayerBody = app.player.body
	var stick := Stick.new()
	body._movement_providers.append(stick)
	app.player.spawn(Vector3(6.24, 0, 4.7), 0)   # in the front hall, facing north up the flight
	await _frames(20)
	stick.push = Vector2(0, app.player.walker.max_speed)
	for i in 700:
		await get_tree().physics_frame
		if body.global_position.z < 0.8:   # in the upstairs hall
			break
	var at := body.global_position
	check("the stick walks you up the stairs to the floor above (you are at %s)" % at, at.z < 0.8 and absf(at.y - 2.74) < 0.05)
	stick.push = Vector2(0, -app.player.walker.max_speed)
	for i in 700:
		await get_tree().physics_frame
		if body.global_position.z > 4.6:
			break
	at = body.global_position
	check("and back down them to the front hall (you are at %s)" % at, at.z > 4.6 and absf(at.y) < 0.05)
	await _stairs_hold_still(body, stick)
	app.player.spawn(Vector3(6.24, 0, 0.6), PI)   # behind the flight, facing south into its back
	await _frames(20)
	stick.push = Vector2(0, app.player.walker.max_speed)
	await _frames(150)
	at = body.global_position
	check("the back of the stairs is solid to the body (you are at %s)" % at, at.z > 1.0 and at.z < 1.2 and absf(at.y) < 0.05)
	app.player.spawn(Vector3(5.0, 0, 2.6), -PI / 2)   # beside it, facing east into its side
	await _frames(20)
	await _frames(150)
	at = body.global_position
	check("and so is its side (you are at %s)" % at, at.x > 5.3 and at.x < 5.6 and absf(at.y) < 0.05)
	body._movement_providers.erase(stick)
	stick.free()
	app.player.spawn(app.house.spawn_at, app.house.spawn_yaw)


# No stair escalator: on every flight in the house (each slope on the STEPS layer), the stick walks you
# up to the middle; let go and you stop there, and five seconds later you have not moved a millimetre.
# The same again walking down to the middle. Then the stick still climbs from there.
func _stairs_hold_still(body: XRToolsPlayerBody, stick: Stick) -> void:
	var speed: float = app.player.walker.max_speed
	var flights := 0
	for slope in app.house.find_child("Solids", false, false).get_children():
		if not (slope is StaticBody3D and slope.collision_layer == Layers.STEPS):
			continue
		flights += 1
		var faces: PackedVector3Array = slope.get_child(0).shape.get_faces()   # as house.gd makes them: foot, top, the far side's top
		var foot: Vector3 = slope.global_transform * ((faces[0] + faces[5]) / 2)   # faces[5] is the far side's foot
		var top: Vector3 = slope.global_transform * ((faces[1] + faces[2]) / 2)
		var up := Vector3(top.x - foot.x, 0, top.z - foot.z).normalized()
		var yaw := atan2(-up.x, -up.z)
		var mid := (foot + top) / 2
		for from_top in [false, true]:
			app.player.spawn(foot.lerp(top, 0.85 if from_top else 0.15) + Vector3(0, 0.02, 0), yaw)   # on the slope, near one end
			await _frames(20)
			stick.push = Vector2(0, -speed if from_top else speed)
			for i in 700:
				await get_tree().physics_frame
				if (body.global_position.y < mid.y) if from_top else (body.global_position.y > mid.y):
					break
			stick.push = Vector2.ZERO
			var let_go := body.global_position
			await _frames(36)   # half a second to come to rest
			var rest := body.global_position
			var furthest := 0.0
			for i in 360:   # five seconds
				await get_tree().physics_frame
				furthest = maxf(furthest, body.global_position.distance_to(rest))
			var where := "flight %d (foot %s), walking %s" % [flights, foot, "down" if from_top else "up"]
			check("%s: you got to the middle of it (you are at %s, the middle is %s)" % [where, rest, mid], absf(rest.y - mid.y) < 0.5)
			check("%s: let go, you stop within a step (you went on %.3f m)" % [where, let_go.distance_to(rest)], let_go.distance_to(rest) < 0.3)
			check("%s: and you don't move a millimetre in five seconds (you moved %.4f m)" % [where, furthest], furthest < 0.001)
			print("STAIRS %s: coast %.3f m, then moved %.5f m in 5 s" % [where, let_go.distance_to(rest), furthest])
		stick.push = Vector2(0, speed)   # from the middle, where you stopped, the stick still climbs
		var before := body.global_position.y
		# The drive now climbs only 4.4 cm per metre. Allow time to
		# cover half the remaining distance at a walk, plus acceleration.
		var seconds := maxf(1.0, .5 * mid.distance_to(top) / speed + .30)
		await _frames(ceili(72 * seconds))
		check("flight %d: the stick still climbs from the middle (rose %.2f m in %.2f s from %.2f toward %.2f)" % [
				flights, body.global_position.y - before, seconds, before, top.y],
				body.global_position.y - before > minf(0.3, (top.y - before) * 0.5))
		stick.push = Vector2.ZERO
	var built := 2 if app.house.has_node("basement") else 1   # a house with only the stairs' own rooms built has no basement
	check("the house has its flights of stairs, the front hall's and (if it is built) the basement's (%d found, %d built)" % [flights, built], flights >= built)


func check(what: String, ok: bool) -> void:
	if not ok:
		failed += 1
		print("FAILED: ", what)


func _behaviour(script_name: String, room := "") -> Node:
	for b: Node in app.house.behaviours:
		if String(b.name).begins_with(script_name) and (room == "" or b.get_meta("room").name == room):
			return b
	return null


# The holdable on the part or body with this name; with a room, only that room's (two rooms may both
# have a "closet door").
func _holdable(part_name: String, room := "") -> Holdable:
	for h: Holdable in get_tree().get_nodes_in_group(Holdable.GROUP):
		var seen: Node = (h as Carried).looks if h is Carried and (h as Carried).looks else h.part   # a loose thing's body lives outside its room, and two of the same name get renamed; what you see stays in its room, named as in the spec
		var name_is: String = "Loose " + seen.name if seen != h.part else String(h.part.name)
		if name_is == part_name and _in_room(seen, room):
			return h
	return null


# A chair: a loose thing a hand can drag, tip and carry, as heavy as a real one. It waits frozen where
# the room put it. Knocked loose and let fall 3 cm, it lands upright on the floor, where it stood (not in
# a table, not through the floor), and goes to sleep: no jitter. "Tidy the room" puts it back.
func _movable_chair(part_name: String, room: String, low_kg: float, high_kg: float) -> void:
	var chair := _holdable("Loose " + part_name, room) as Carried
	check("the %s is a loose thing a hand can move" % part_name, chair != null)
	if chair == null:
		return
	app.house.tidy()   # where the room put it, whatever an earlier test did with it
	await _frames(3)
	check("the %s weighs as a real one does (%.1f kg)" % [part_name, chair.body.mass], chair.body.mass >= low_kg and chair.body.mass <= high_kg)
	check("the %s waits frozen where the room put it" % part_name, chair.body.freeze)
	var home := chair.body.global_transform
	chair.body.freeze = false
	chair.body.global_position += Vector3(0, 0.03, 0)
	await _frames(150)
	var now := chair.body.global_transform
	var aside := Vector2(now.origin.x - home.origin.x, now.origin.z - home.origin.z).length()
	check("let fall, the %s lands upright where it stood and sleeps (%.3f m from its height, %.3f m aside, asleep: %s)" % [part_name, now.origin.y - home.origin.y, aside, chair.body.sleeping],
			chair.body.sleeping and absf(now.origin.y - home.origin.y) < 0.015 and aside < 0.03 and now.basis.y.normalized().y > 0.99)
	chair.body.global_position += Vector3(0, 0.25, 0)   # somewhere else, for tidying to bring it back from
	app.house.tidy()
	await _frames(3)
	check("tidying puts the %s back where it was" % part_name, chair.body.freeze and chair.body.global_position.distance_to(home.origin) < 0.005)


# The push button on the part with this name, and a room as for _holdable.
func _button(part_name: String, room := "") -> PushButton:
	for b: PushButton in get_tree().get_nodes_in_group(PushButton.GROUP):
		if b.part.name == part_name and _in_room(b.part, room):
			return b
	return null


func _in_room(node: Node, room: String) -> bool:
	return room == "" or app.house.get_node_or_null(room) != null and app.house.get_node(room).is_ancestor_of(node)


# A fingertip pushes a button home and lifts off again. Nothing tracks the fake hands, so the buttons are
# told where the fingertip is (PushButton.fake_tips).
func _press(button: PushButton) -> void:
	if button.by_grab:   # a pull chain: a hand takes its ball and pulls it down, then lets go
		var ball := button.part.global_position
		await _go(left, ball + Vector3(0, 0, 0.15))
		await _go(left, ball)
		await _grip(left, true)
		await _go(left, ball + button._into * (button.travel + 0.01), 10)
		await _frames(3)
		await _grip(left, false)
		await _go(left, ball + Vector3(0, 0, 0.15))
		await _frames(6)
		return
	var out := button._out_at()
	var home := out - button._into * (button._face - button.travel - 0.002)
	var off := out - button._into * (button._face + 0.05)
	PushButton.fake_tips = [[home, home]]
	await get_tree().process_frame   # wakes a sleeping room via RoomView._rest before reading the button
	await _frames(3)
	PushButton.fake_tips = [[off, off]]
	await get_tree().process_frame
	await _frames(3)
	PushButton.fake_tips = []


# The hand moves in a straight line, a little each physics frame, as a real one does.
func _go(c: XRController3D, to: Vector3, frames := 15) -> void:
	var from := c.global_position
	for i in frames:
		c.global_position = from.lerp(to, float(i + 1) / frames)
		await get_tree().physics_frame
	await get_tree().process_frame


# The hand taken far in a straight line, through walls: a test's shortcut for walking you there by the
# doors. What it holds comes along, as when the house moves you (Player.moved_at); with `_go`, a held thing
# stops at the first wall (Carried._walled_off).
func _carry(c: XRController3D, to: Vector3, frames := 15) -> void:
	var from := c.global_position
	for i in frames:
		c.global_position = from.lerp(to, float(i + 1) / frames)
		Player.moved_at = Engine.get_physics_frames()
		await get_tree().physics_frame
	await get_tree().process_frame


func _grip(c: XRController3D, on: bool) -> void:
	squeezing[c] = on
	await get_tree().process_frame
	await get_tree().process_frame


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
	await get_tree().process_frame


# A room's light, for a room test: the wall switch in `room` and the lamp it puts out, in `lit`, the room it
# lights (its own, or a yard: the porch light's switch is in the hall). At night a fingertip on the switch
# puts the lamp out and the room's light level down, and the room is drawn darker; touched again, all of it
# comes back. The house is left as it was: lit, at its own time of day.
func _room_light(room: String, lit := "") -> void:
	lit = room if lit == "" else lit
	var house: House = app.house
	var switch: Node = null
	var lamp: Node = null
	for b: Node in house.behaviours:
		var script := String(b.get_script().resource_path)
		if script.ends_with("/light_switch.gd") and b.home.name == room and b.room.name == lit:
			switch = b
		elif script.ends_with("/lamp.gd") and b.lights_room and b.room.name == lit:
			lamp = b
	check("%s has a light switch for %s's lamp" % [room, lit], switch != null and lamp != null)
	if switch == null or lamp == null:
		return
	var level := func() -> float: return house._room_levels.get(switch.room, 1.0)
	check("%s's lamp and its switch start on, and its light is up" % lit, switch.on and lamp.on and level.call() == 1.0)
	var was: String = house.time_of_day if house.time_of_day != "custom" else str(house.solar_hour)
	house.set_time_of_day("night")
	var wall := switch.room.find_child("wall*", true, false) as MeshInstance3D
	var paint := wall.get_surface_override_material(0) as BaseMaterial3D if wall else null
	check("%s has a painted wall to see its light by" % lit, paint != null)
	if paint == null:
		house.set_time_of_day(was)
		return
	var bright := paint.albedo_color
	var at: Vector3 = switch._middle
	var away := at + Vector3(0, -0.4, 0)   # off the plate: 40 cm under it
	PushButton.fake_tips = [[at, at]]   # nothing tracks the fake hand, so the switch is told where its fingertip is
	await _frames(3)
	PushButton.fake_tips = [[away, away]]
	await _frames(3)
	var dark := paint.albedo_color
	check("at night a fingertip on the switch puts out %s's lamp, and its light goes down (wall %.2f to %.2f)" % [lit, bright.v, dark.v],
			not switch.on and not lamp.on and level.call() == 0.0 and dark.v < bright.v * 0.8)
	await get_tree().create_timer(TouchPoints.QUIET + 0.1).timeout
	PushButton.fake_tips = [[at, at]]
	await _frames(3)
	PushButton.fake_tips = []
	await _frames(3)
	check("touched again, %s's lamp and its light come back" % lit, switch.on and lamp.on and level.call() == 1.0 and paint.albedo_color.is_equal_approx(bright))
	house.set_time_of_day(was)


# Aim at the two close knobs from the table. In a pinch the index finger
# can already be on the other door while the palm is over the right pull.
func _glass_doors(room: String, cabinet: String, out: Vector3) -> void:
	var west := _holdable("moving " + cabinet + " door west", room) as Hinge
	var east := _holdable("moving " + cabinet + " door east", room) as Hinge
	check(room + " has two glazed doors with separate pulls", west and east and west._pull and east._pull)
	if not (west and east and west._pull and east._pull):
		return
	for door: Hinge in [west, east]:
		var hand := left if door == west else right
		var other := east if door == west else west
		var grip := door._pull.global_position + out * 0.03
		var pane := door.part.get_node("hutch door glass") as MeshInstance3D
		var closed := pane.global_position
		check(room + " has a pane within the frame", pane.mesh.get_aabb().size.x > 0.29 and pane.mesh.get_aabb().size.y > 1.0)
		check(room + " chooses the knob under the palm when the fingertip crosses the seam",
				app.grabber.nearest(hand, [other, door], true, [grip, other._pull.global_position]) == door)
		await _go(hand, grip + out * 0.32)
		await _go(hand, grip)
		await _grip(hand, true)
		check(room + " takes " + door.part.name, door.holder == hand and other.holder == null)
		await _go(hand, grip + out * 0.25, 24)
		await _frames(6)
		check(room + " opens just that pane with a straight pull",
				door.angle() > deg_to_rad(18) and other.body.freeze and pane.global_position.distance_to(closed) > 0.055)
		await _swing(hand, door, grip, 88, rad_to_deg(door.angle()))
		await _grip(hand, false)
		await _go(hand, hand.global_position + out * 0.25)
		check(room + " leaves the door wide open after release", door.angle() > deg_to_rad(75))
		door.tidy()
		await _frames(4)
		check(room + " puts the knob back with the closed door", door.body.freeze and door._pull.global_position.distance_to(grip - out * 0.03) < 0.002)


# The hand goes round a hinge (a door, a lid) or a spin (a wheel), from where it holds the part at
# `from_degrees` open to `degrees` open. `shut_point` is where the hand held it at 0 degrees.
func _swing(c: XRController3D, hinge: Holdable, shut_point: Vector3, degrees: float, from_degrees := 0.0) -> void:
	var pivot: Vector3 = hinge.get("_pivot")
	var axis: Vector3 = hinge.get("_axis")
	for i in 30:
		var a := deg_to_rad(lerpf(from_degrees, degrees, (i + 1) / 30.0))
		c.global_position = pivot + Basis(axis, a) * (shut_point - pivot)
		await get_tree().physics_frame
	await _frames(15)


# The hand, holding a drawer or a sliding door at `at`, moves `metres` along its line (back toward shut
# when less than 0).
func _pull(c: XRController3D, slide: Slide, at: Vector3, metres: float) -> void:
	for i in 20:
		c.global_position = at + slide._axis * metres * (i + 1) / 20.0
		await get_tree().physics_frame
	await _frames(15)
