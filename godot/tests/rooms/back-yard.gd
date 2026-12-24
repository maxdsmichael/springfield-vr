# The back yard's own test, run by tests/test_house.gd:
# - Walking out from the TV room through the glazed see-through patio door onto the back patio and lawn.
# - All rear house windows (including the kitchen sink window!) have their flat sky cards hidden so looking
#   out from the kitchen shows the real 3D back yard and distant sky dome, never a flat card against the glass.
# - Homer's relocated kettle barbecue grill on the patio: fast/small items thrown downward into the bowl stay
#   inside on the charcoal bed without clipping out the bottom; lighter fluid + piezo lighter triggers the
#   Treehouse of Horror I mushroom fireball; and water from the outdoor patio tap / garden bucket extinguishes
#   the burning coals systemically via Fire.douse!
# - Sitting in Homer's hammock between the two shade trees and swinging open the slanted cellar bulkhead doors.
extends RefCounted

const ROOM := "back-yard"
const CLIP := "res://tests/media/clips/tv-room/phone/1.ogg"   # 0.6 s: lent to what talks, since the tests have no episodes
const LONG := "res://sounds/cooler_hum.ogg"   # 30 s
const OFFSET := Vector3(0.0, -0.34, -4.84)   # house (0, 4.84, -0.34) -> Godot (x, z, -y)


static func at(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, -0.34 + z, -(4.84 + y))


func run(t: Node) -> void:
	await _patio_door_and_kitchen_window_sky(t)
	await _west_path_and_treehouse_climb(t)
	await _lantern(t)
	await _club_answers(t)
	await _barbecue_retention_fireball_and_water_douse(t)
	await _barbecue_stream_and_trail(t)
	await _barbecue_in_the_rain(t)
	await _barbecue_weight_and_clang(t)
	await _barbecue_lid(t)
	await _barbecue_hangs_heavy(t)
	await _barbecue_voices(t)
	await _hammock_cellar_and_yard_props(t)
	await t._room_light("tv-room", ROOM)   # the back light, by its switch inside the patio door
	t.app._spawn()
	await t._frames(8)


func _patio_door_and_kitchen_window_sky(t: Node) -> void:
	var view: RoomView = t.app.house.view
	var pdoor: Door = t._holdable("moving patio door", "tv-room")
	t.check("the back yard is in the house's rooms, connected to the TV room by its hinged patio door",
			view.rooms.has(ROOM) and "tv-room" in view.neighbours(ROOM) and pdoor != null)
	if pdoor == null:
		return

	# 1. Verify the TV room patio door's porthole has one pane of window glass over the whole oval hole
	# ([3.262..3.638] x [1.235..1.728]), and both indoor + outdoor knobs. A smaller second layer of glass drew
	# a light rectangle in the oval with a darker band round it.
	var pmi := pdoor.part as MeshInstance3D
	var patio_see_thru := false
	if pmi != null:
		var pane := pmi.find_child("patio door glass", false, false) as MeshInstance3D
		var sm := pane.material_override as ShaderMaterial if pane != null else null
		if sm != null and sm.shader != null and sm.shader.resource_path.ends_with("window_glass.gdshader"):
			var size: Vector2 = sm.get_shader_parameter("pane_size")
			patio_see_thru = size.x > 0.376 and size.y > 0.493 and pane.get_child_count() == 0
	t.check("the TV room patio door's porthole has one clear window glass pane over all of it, and indoor/outdoor knobs (%d knobs)" % pdoor.knobs.size(),
			patio_see_thru and pdoor.knobs.size() >= 2)

	# 2. Verify NO opaque purple cap blocks the kitchen window frame and NO flat sky slab stands outside any rear window!
	var kitchen_frame := t.app.house.get_node("kitchen").find_child("window frame and curtains", true, false) as MeshInstance3D
	var kitchen_frame_clear := true
	if kitchen_frame and kitchen_frame.mesh is ArrayMesh:
		for s in (kitchen_frame.mesh as ArrayMesh).get_surface_count():
			var m := kitchen_frame.get_surface_override_material(s)
			if m != null and m.resource_name.begins_with("cap "):
				kitchen_frame_clear = false
	var rear_sky_hidden := []
	var rear_sky_shown := []
	for rname in ["kitchen", "tv-room", "lisas-room", "barts-room", "half-bath", "rumpus-room"]:
		var rnode: Node3D = t.app.house.get_node_or_null(rname)
		if rnode == null:
			continue
		for mi: MeshInstance3D in rnode.find_children("sky*", "MeshInstance3D", true, false):
			if House.extras(mi).get("kind", "") == "sky":
				var c := mi.global_transform * mi.get_aabb().get_center()
				if c.z < -4.7:   # north/rear side of the house
					(rear_sky_shown if mi.is_visible_in_tree() else rear_sky_hidden).append("%s:%s" % [rname, mi.name])
	t.check("the kitchen window has no opaque cap and every rear window hides its flat sky card in favour of the 3D back yard and distant sky dome (%d hidden, shown=%s)" % [
			rear_sky_hidden.size(), rear_sky_shown],
			kitchen_frame_clear and rear_sky_hidden.size() >= 6 and rear_sky_shown.is_empty())

	# 3. Looking out the kitchen sink window draws the back yard (and its 44.5 m sky dome) straight through the clear glass!
	var camera := Camera3D.new()
	camera.fov = 90.0
	t.add_child(camera)
	camera.make_current()
	camera.look_at_from_position(Vector3(6.36, 1.55, -3.5), Vector3(6.36, 1.55, -8.0))
	# RoomView updates in _process. Several physics ticks can pass before the new camera is drawn.
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	view.settle()
	var dome_vis := false
	for mi: MeshInstance3D in t.app.house.get_node(ROOM).find_children("*", "MeshInstance3D", true, false):
		if House.extras(mi).get("dome", false) and mi.is_visible_in_tree() and (mi.layers & camera.cull_mask) != 0:
			dome_vis = true
	t.check("from the kitchen sink, looking out the window draws the 3D back yard and distant sky dome",
			view.drawn.has("room " + ROOM) and dome_vis)

	# 4. Open the patio door, verify visibility AND physically walk the player out through the patio doorway onto the patio.
	pdoor.set_angle(deg_to_rad(88.0))
	camera.look_at_from_position(Vector3(3.45, 1.6, -3.6), Vector3(3.45, 1.4, -7.5))
	await t._frames(3)
	t.check("opening the patio door draws the back yard from the TV room", view.drawn.has("room " + ROOM))
	t.app.head.make_current()
	camera.queue_free()

	var p_stick: XRToolsMovementProvider = t.Stick.new()
	t.app.player.body._movement_providers.append(p_stick)
	t.app.player.spawn(Vector3(3.45, 0.0, -3.8), 0.0)
	p_stick.push = Vector2(0, 1.5)
	for _step in 120:
		await t.get_tree().physics_frame
		if t.app.player.body.global_position.z < -5.35:
			break
	var out_feet: Vector3 = t.app.player.body.global_position
	p_stick.push = Vector2.ZERO
	t.app.player.body._movement_providers.erase(p_stick)
	p_stick.free()
	t.check("with the patio door open, the player walks straight out of the TV room onto the back patio without hitting an invisible doorframe box (%s)" % out_feet,
			out_feet.z < -5.35)

	pdoor.tidy()
	await t._frames(3)


# A hand takes the board at its middle, or `up` metres above it (a tall grip).
func _take_rung(t: Node, hand: XRController3D, rung: Holdable, up := 0.0) -> bool:
	if rung == null:
		t.check("the climbable board exists", false)
		return false
	var box: AABB = (rung.part as MeshInstance3D).get_aabb()
	var point := rung.part.to_global(Vector3(box.get_center().x, box.get_center().y + up, box.end.z + 0.024))
	await t._go(hand, point)
	await t._grip(hand, true)
	t.check("gripping takes %s" % rung.part.name, rung.holder == hand)
	return rung.holder == hand


func _west_path_and_treehouse_climb(t: Node) -> void:
	var player: Player = t.app.player
	var body: XRToolsPlayerBody = player.body

	# 1. Walk along the west garden path from the front yard past the brick chimney into the back yard:
	var stick: XRToolsMovementProvider = t.Stick.new()
	body._movement_providers.append(stick)
	player.spawn(Vector3(-1.50, -0.34, 5.8), 0.0)
	stick.push = Vector2(0, 2.0)
	for i in 700:
		await t.get_tree().physics_frame
		if body.global_position.z < -7.7:
			break
	var feet := body.global_position
	stick.push = Vector2.ZERO
	t.check("the west side garden path reaches the backyard lawn at the same height (%s)" % feet,
			feet.z < -7.7 and absf(feet.y + 0.34) < 0.04 and ROOM in t.app.house.view.rooms_at(feet + Vector3.UP))
	body._movement_providers.erase(stick)
	stick.free()

	# 2. Verify all 8 bolted treehouse rungs are built and seated against the swept oak trunk:
	var space: PhysicsDirectSpaceState3D = t.get_world_3d().direct_space_state
	for i in range(1, 9):
		var rung: Holdable = t._holdable("treehouse rung %02d" % i, ROOM)
		if rung == null:
			t.check("rung %d is built" % i, false)
			continue
		var rbox: AABB = (rung.part as MeshInstance3D).get_aabb()
		var middle := rbox.get_center()
		var face := rung.part.to_global(Vector3(middle.x, middle.y, rbox.end.z))
		var behind := rung.part.to_global(Vector3(middle.x, middle.y, rbox.position.z))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(face, behind, Layers.WORLD))
		t.check("rung %d is seated in the oak trunk" % i, not hit.is_empty() and face.distance_to(hit.position) <= 0.14)

	# 3. Hand-over-hand VR climbing up Bart's treehouse ladder rungs + landing grip onto the deck and into the clubhouse:
	player.spawn(Vector3(8.4, -0.34, -12.92), 0.0)
	await t._frames(12)
	var hand: XRController3D = t.left
	var other: XRController3D = t.right
	for number in [3, 4, 5, 7, 8]:
		var rung: Holdable = t._holdable("treehouse rung %02d" % number, ROOM)
		if not await _take_rung(t, hand, rung):
			break
		await t._grip(other, false)
		var height := body.global_position.y
		hand.position.y -= 0.46
		await t._frames(31)
		t.check("pulling down on rung %d raises the body (%s)" % [number, body.global_position],
				absf(body.global_position.y - height - 0.46) < 0.045)
		var previous := hand
		hand = other
		other = previous

	# The top: one pull on a landing grip, from the shoulder down to the hip, as a real arm pulls. That
	# leaves your feet just under the deck and your body beside its edge. Let go and you are lifted onto it
	# (the mantle in lib/interact/climb_movement.gd) within half a second, your head through nothing on
	# the way, and not dropped back to the lawn.
	var rail: Holdable = t._holdable("landing east grip", ROOM)
	if await _take_rung(t, hand, rail, 0.25):
		await t._grip(other, false)
		hand.position.y = 0.9
		await t._frames(33)
		var hung := body.global_position
		await t._grip(hand, false)
		var clipped := []
		for i in 36:
			await t.get_tree().physics_frame
			if _in_wall(t, player.head.global_position, 0.1):
				clipped.append(player.head.global_position)
		var landed := body.global_position
		t.check("letting go at the top of the ladder, hanging %.2f m under the deck and %.2f m short of its edge, stands you on it within half a second (%s)" % [
				2.48 - hung.y, hung.z + 13.31, landed],
				landed.z < -13.52 and absf(landed.y - 2.48) < 0.062 and body.on_ground)
		t.check("and your head goes through nothing on the way, nor your body where it lands (head in a wall at %s)" % [clipped],
				clipped.is_empty() and not _body_in_wall(t, body))

		var walk_in: XRToolsMovementProvider = t.Stick.new()
		walk_in.push = Vector2(0, 1.25)
		body._movement_providers.append(walk_in)
		await t._frames(112)
		body._movement_providers.erase(walk_in)
		walk_in.free()
		t.check("the front doorway leads inside Bart's treehouse clubhouse (%s)" % body.global_position,
				body.global_position.z < -14.45 and absf(body.global_position.y - 2.48) < 0.062)
	var block_r: Carried = t._holdable("Loose wooden block red", ROOM)
	t.check("Bart's treehouse interior has grabbable wooden toy blocks", block_r != null)
	t.app.grabber.release_all()
	await t._grip(t.left, false)
	await t._grip(t.right, false)

	# 4. And back down: on the landing with your back to the edge, take a grip, push it away (your body goes
	# back over the edge) and up, then down the rungs hand over hand, each pushed up from the chest, to the lawn.
	player.spawn(Vector3(8.4, 2.44, -13.45), 0.0)
	await t._frames(20)
	hand = t.left
	other = t.right
	if await _take_rung(t, hand, rail):
		await _push(t, hand, Vector3(0, 0, -0.5))
		await _push(t, hand, Vector3(0, 0.6, 0))
		var held := _middle(rail).y
		for i in 8:
			if body.global_position.y < -0.3:
				break
			var next: Holdable = null
			for number in range(8, 0, -1):
				var rung: Holdable = t._holdable("treehouse rung %02d" % number, ROOM)
				if rung != null and _middle(rung).y < held - 0.1 and _middle(rung).y - player.global_position.y < 1.2:
					next = rung
					break
			if next == null or not await _take_rung(t, other, next):
				break
			held = _middle(next).y
			await t._grip(hand, false)
			await _push(t, other, Vector3(0, 1.75 - other.position.y, 0))
			var previous := hand
			hand = other
			other = previous
		await t._grip(hand, false)
		await t._grip(other, false)
		await t._frames(72)
		t.check("climbing back down the ladder puts you on the lawn (%s)" % body.global_position,
				absf(body.global_position.y + 0.34) < 0.05 and body.on_ground)
	t.app.grabber.release_all()
	await t._grip(t.left, false)
	await t._grip(t.right, false)

	# 5. Let go a little above a floor, facing away from the hold: you drop straight down onto that floor.
	# The mantle is for nothing under you; a floor up to its lowest step below your feet (MANTLE_DROP) is
	# where you land, not a spot to be slid across to. Off the bottom rung facing along the lawn, and on
	# the landing facing the clubhouse door: each used to slide you 0.3 m sideways.
	await _let_go_just_above(t, "of rung 3 at the foot of the ladder, facing east", t._holdable("treehouse rung 03", ROOM),
			Vector3(8.4, -0.34, -12.92), -PI / 2.0, 0.2)
	await _let_go_just_above(t, "of the landing grip, facing the clubhouse door", rail, Vector3(8.4, 2.44, -13.45), 0.0, 0.12)
	t.app.grabber.release_all()
	await t._grip(t.left, false)
	await t._grip(t.right, false)


# Stood on a floor at `spawn_at` facing `yaw`, take `hold` and pull down `over` metres, so your feet are
# that far over the floor, then let go: you come down where you are, not to one side.
func _let_go_just_above(t: Node, what: String, hold: Holdable, spawn_at: Vector3, yaw: float, over: float) -> void:
	var player: Player = t.app.player
	var body: XRToolsPlayerBody = player.body
	player.spawn(spawn_at, yaw)
	await t._frames(20)
	if not await _take_rung(t, t.left, hold):
		await t._grip(t.left, false)
		return
	t.left.position.y -= over
	await t._frames(31)
	var hung := body.global_position
	await t._grip(t.left, false)
	await t._frames(36)
	var landed := body.global_position
	var across := Vector2(landed.x - hung.x, landed.z - hung.z).length()
	t.check("let go %s with your feet %.2f m over the floor, you drop straight down onto it (moved %.2f m across, to %s)" % [
			what, hung.y - spawn_at.y, across, landed],
			hung.y - spawn_at.y > over - 0.05 and across < 0.03 and absf(landed.y - spawn_at.y) < 0.05 and body.on_ground)


func _middle(rung: Holdable) -> Vector3:
	return rung.part.to_global((rung.part as MeshInstance3D).get_aabb().get_center())


# The hand moves at a real hand's pace, in your room (the origin's frame).
func _push(t: Node, hand: XRController3D, by: Vector3) -> void:
	var from := hand.position
	var n := ceili(by.length() / 0.02)
	for i in n:
		hand.position = from + by * (i + 1.0) / n
		await t.get_tree().physics_frame
	await t._frames(8)


func _in_wall(t: Node, at: Vector3, radius: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = radius
	q.shape = ball
	q.transform = Transform3D(Basis.IDENTITY, at)
	q.collision_mask = Layers.WORLD
	return not t.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# The body's capsule, lifted off the floor it stands on, overlaps nothing it bumps into.
func _body_in_wall(t: Node, body: XRToolsPlayerBody) -> bool:
	for n in body.get_children(true):
		if n is CollisionShape3D:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = n.shape
			q.transform = n.global_transform.translated(Vector3.UP * 0.03)
			q.collision_mask = body.collision_mask
			q.exclude = [body.get_rid()]
			return not t.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
	return false


# The kettle grill weighs what a real 22-inch one does, and so does its domed lid. Each is sheet steel:
# dropped onto the patio, or knocked over, it rings out (land_sheet_metal), not the concrete's knock.
func _barbecue_weight_and_clang(t: Node) -> void:
	var bbq: Carried = t._holdable("Loose barbecue", ROOM)
	var lid: Carried = t._holdable("Loose barbecue lid", ROOM)
	t.check("the barbecue has its body and its lid", bbq != null and lid != null)
	if bbq == null or lid == null:
		return
	t.check("the kettle grill weighs %.1f kg (12 to 16) and its lid %.1f kg (2.3 to 3.2)" % [bbq.body.mass, lid.body.mass],
			bbq.body.mass >= 12.0 and bbq.body.mass <= 16.0 and lid.body.mass >= 2.3 and lid.body.mass <= 3.2)
	t.check("both are sheet steel", bbq.kind == Matter.KINDS.sheet_metal and lid.kind == Matter.KINDS.sheet_metal)
	t.check("the clang is a real recording in the build (%d takes)" % Sounds.takes("land_sheet_metal").size(), Sounds.takes("land_sheet_metal").size() >= 2)
	var heard: Array[String] = []
	var take_re := RegEx.create_from_string("_(?:take)?\\d+$")
	var listen := func(node: Node):
		if node is AudioStreamPlayer3D and node.stream:
			heard.append(take_re.sub(node.stream.resource_path.get_file().get_basename(), ""))
	t.get_tree().node_added.connect(listen)
	# The lid comes off and falls half a metre onto the patio, west of the grill; then the grill itself
	# is lifted a little and let fall. The lid is held still by then: it wobbles for more than a second,
	# and its ringing beside the grill once hid that the grill itself only thudded.
	for drop: Array in [[lid, at(5.8, 1.6, 0.5)], [bbq, bbq.body.global_position + Vector3(0, 0.3, 0)]]:
		var thing: Carried = drop[0]
		thing.hit.emit(thing.body, thing.body.global_position, 0.0)   # knocked loose, off its seat
		await t._frames(2)
		thing.body.global_position = drop[1]
		thing.body.linear_velocity = Vector3.ZERO
		thing.body.angular_velocity = Vector3.ZERO
		if thing == bbq:
			thing.body.rotate_x(0.15)   # its metal legs first: its wheels are rubber, and land softly
			lid.body.freeze = true
		heard.clear()
		await t._frames(70)
		t.check("the %s dropped on the patio clangs like sheet metal (heard %s)" % [thing.looks.name, heard],
				heard.has("land_sheet_metal") and not heard.has("knock_concrete") and not heard.has("land_soft"))
	t.get_tree().node_added.disconnect(listen)
	t.app.house.tidy()
	await t._frames(4)
	t.check("tidying puts the lid back on the grill", lid.seat == bbq and bbq.body.global_transform.origin.distance_to(bbq._home.origin) < 0.005)


func _barbecue_lid(t: Node) -> void:
	var grill: Carried = t._holdable("Loose barbecue", ROOM)
	var lid: Carried = t._holdable("Loose barbecue lid", ROOM)
	var bbq: Node = t._behaviour("barbecue", ROOM)
	var hook := lid.body.global_transform
	var handle := Vector3(0, 0.046, 0.145)
	# The lid hangs 12 degrees off vertical. These are the centre of the lower lip and
	# the direction out of the dome in the hanging mesh.
	var flat := Basis(Vector3.RIGHT, deg_to_rad(-78))
	var lip := flat.inverse() * Vector3(0, -0.081, -0.0155)
	var rim: Vector3 = bbq.coals_world() + Vector3.UP * 0.248
	var start: Basis = t.left.global_basis
	await t._go(t.left, hook * handle)
	await t._grip(t.left, true)
	t.check("the left hand lifts the lid by its handle", lid.holder == t.left)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.8, 0.18), 48)
	var turn := Basis(Vector3.UP, 0.6) * flat
	for i in 40:
		t.left.global_basis = Basis.IDENTITY.slerp(turn, (i + 1) / 40.0) * start
		await t._frames(1)
	var over := rim + turn * (handle - lip) + Vector3.RIGHT * 0.045
	await t._go(t.left, over + Vector3.UP * 0.24, 42)
	await t._go(t.left, over + Vector3.DOWN * 0.06, 42)
	await t._frames(10)
	var gap := (lid.body.global_transform * lip).y - rim.y
	t.check("held down against the rim, the lid stops there (%.1f mm)" % (gap * 1000), absf(gap) < 0.012)
	await t._grip(t.left, false)
	await t._frames(30)
	t.check("let go slightly off centre, the lid sits level on the rim and keeps its turn",
			lid.seat == grill and lid.body.freeze and (lid.body.global_transform * lip).distance_to(rim) < 0.003
			and lid.body.global_basis.get_rotation_quaternion().angle_to(turn.get_rotation_quaternion()) < 0.02)
	grill.body.global_position += Vector3.LEFT * 0.38
	await t._frames(4)
	t.check("the lid rides on the moved grill", (lid.body.global_transform * lip).distance_to(rim + Vector3.LEFT * 0.38) < 0.003)
	await t._go(t.right, lid.body.global_transform * handle)
	await t._grip(t.right, true)
	t.check("the other hand can take the lid off again", lid.holder == t.right and lid.seat == null)
	var grip: Vector3 = t.right.global_position
	var right_start: Basis = t.right.global_basis
	await t._go(t.right, grip + Vector3.UP * 0.24)
	t.right.global_basis = Basis(Vector3.RIGHT, deg_to_rad(16)) * right_start
	await t._go(t.right, grip + Vector3.UP * 0.14)
	await t._frames(10)
	await t._grip(t.right, false)
	t.check("released slightly tilted above the moved rim, the lid settles again",
			lid.seat == grill and (lid.body.global_transform * lip).distance_to(rim + Vector3.LEFT * 0.38) < 0.003)
	t.right.global_basis = right_start
	bbq.add_lighter_fluid(0.18)
	bbq.ignite()
	await t._frames(6)
	t.check("the fireball knocks the closed lid free", lid.seat == null and lid.body.linear_velocity.y > 1.0)
	var first: AudioStreamPlayer3D = bbq._surge
	var plume: Node = bbq._fireball_pool
	var field: Texture3D = plume._cap_mat.get_shader_parameter("lattice")
	plume.age = plume.life * 0.75
	plume._step_visuals(0.0)
	t.check("the smoke keeps the shape and noise of the three solid batches as it breaks up",
		plume._lobes.size() == 3 and field != null and plume._fading
		and plume._cap_mat.get_shader_parameter("lattice") == field
		and plume._cap_mat.get_shader_parameter("dissolve") > 0.0)
	bbq.add_lighter_fluid(0.18)
	t.check("another flash starts solid again", not plume._fading and plume._cap_mat.get_shader_parameter("dissolve") == 0.0)
	t.check("a second fireball replaces the previous tail with the other take",
			is_instance_valid(first) and not first.playing and is_instance_valid(bbq._surge)
			and first.stream.resource_path != bbq._surge.stream.resource_path)
	t.app.house.tidy()
	await t._frames(4)
	t.check("tidying stops the blast and the cloud", not is_instance_valid(bbq._surge) and not bbq._fireball_pool.visible)
	bbq.add_lighter_fluid(0.02)
	bbq.ignite()
	t.check("a cooking fire keeps the short cue", bbq.lit and not is_instance_valid(bbq._surge))
	bbq.tidy()
	await t._go(t.right, hook * handle)
	await t._grip(t.right, true)
	await t._go(t.right, t.right.global_position + Vector3(0, 0.88, 0.18), 40)
	await t._go(t.right, t.right.global_position + Vector3(0, 0, -0.95), 38)
	await t._grip(t.right, false)
	await t._frames(15)
	t.check("released away from the bowl, it falls freely", lid.seat == null and not lid.body.freeze)
	t.left.global_basis = start
	t.app.house.tidy()
	await t._frames(4)
	t.check("tidying hangs it back on its hook", lid.seat == grill and lid.body.global_transform.is_equal_approx(hook))


# Held in one hand, the 14 kg grill hangs several centimetres below the hand (Carried._heft); a second
# hand takes most of that back. A light thing still sits exactly in the hand. How low it hangs is
# measured from the real hand (the controller), not from where the thing's grip puts it: a grip taken
# afresh at each change of hands moves with it, so it would never show the grill sinking.
func _barbecue_hangs_heavy(t: Node) -> void:
	var bbq: Carried = t._holdable("Loose barbecue", ROOM)
	var bone: Carried = t._holdable("Loose chew bone", ROOM)
	if bbq == null or bone == null:
		return
	t.check("a light thing (the %.2f kg chew bone) doesn't hang at all" % bone.body.mass, bone._heft() == 0.0)
	var b := bbq.box
	var side := func(x: float) -> Vector3:   # the side of the bowl, below the lid's rim
		return bbq.body.global_transform * Vector3(x, lerpf(b.position.y, b.end.y, 0.55), b.get_center().z)
	await t._go(t.left, side.call(b.end.x) + Vector3(0.2, 0, 0))
	await t._go(t.left, side.call(b.end.x))
	await t._grip(t.left, true)
	t.check("a hand at the side of the bowl takes the grill", bbq.holder == t.left)
	if bbq.holder != t.left:
		await t._grip(t.left, false)
		return
	# Taken where it stands, the hand holds it there. How far it then hangs is how much further below the
	# hand it comes to be.
	var held_at: float = t.left.global_position.y - bbq.body.global_position.y
	var hangs := func() -> float: return t.left.global_position.y - bbq.body.global_position.y - held_at
	await t._go(t.left, t.left.global_position + Vector3(0, 0.4, 0), 40)
	await t._frames(150)
	var one: float = hangs.call()
	await t._go(t.right, side.call(b.position.x) + Vector3(0, 0.4, 0) + Vector3(-0.2, 0, 0))
	await t._go(t.right, side.call(b.position.x))
	await t._grip(t.right, true)
	await t._frames(150)
	var two: float = hangs.call()
	t.check("in one hand the grill hangs %.1f cm low (5 to 9), in two %.1f cm (under 3.5): the second hand lifts it" % [one * 100.0, two * 100.0],
			one > 0.05 and one < 0.09 and bbq.second_holder == t.right and two < 0.035 and two < one - 0.02)
	# The second hand lets go and takes hold again: the grill comes back to the same heights, and doesn't
	# sink a little further each time.
	await t._grip(t.right, false)
	await t._frames(150)
	var one_again: float = hangs.call()
	await t._go(t.right, side.call(b.position.x))
	await t._grip(t.right, true)
	await t._frames(150)
	var two_again: float = hangs.call()
	t.check("let go by the second hand and taken again, it hangs as before (%.1f then %.1f cm, was %.1f then %.1f)" % [
			one_again * 100.0, two_again * 100.0, one * 100.0, two * 100.0],
			bbq.second_holder == t.right and absf(one_again - one) < 0.005 and absf(two_again - two) < 0.005)
	# Now the first hand lets go and the second keeps it: it comes down below that hand by what the second
	# hand had taken back, no more.
	var under_right: float = t.right.global_position.y - bbq.body.global_position.y
	await t._grip(t.left, false)
	await t._frames(150)
	var drop: float = t.right.global_position.y - bbq.body.global_position.y - under_right
	t.check("the first hand lets go: in the other hand alone it hangs %.1f cm lower (as one hand to two: %.1f)" % [drop * 100.0, (one - two) * 100.0],
			bbq.holder == t.right and absf(drop - (one - two)) < 0.005)
	await t._grip(t.right, false)
	await t._go(t.left, t.left.global_position + Vector3(0.5, 0.3, 0))
	await t._go(t.right, t.right.global_position + Vector3(-0.5, 0.3, 0))
	t.app.house.tidy()
	await t._frames(4)


func _lantern(t: Node) -> void:
	var lamp: Node = t._behaviour("lantern", ROOM)
	var item: Carried = t._holdable("Loose treehouse lantern", ROOM)
	t.check("the treehouse lantern is a loose metal prop with a home", lamp != null and item != null and item.has_place)
	if lamp == null or item == null:
		return
	var body := item.body
	var clip: Vector3 = body.global_transform * lamp.BAIL
	var start := body.global_position
	t.check("the globe glows and one short-range light illuminates the toys without a shadow map",
			lamp.lit and lamp._globe_surface >= 0 and lamp.prop.get_surface_override_material(lamp._globe_surface) == lamp._glow
			and lamp._glow.get_shader_parameter("lit") and lamp.light.visible and lamp.light.omni_range <= 2.5
			and not lamp.light.shadow_enabled and lamp.light.distance_fade_enabled and not lamp._boards.is_empty())
	var swing := 0.0
	var drift := 0.0
	for i in 8:
		await t._frames(12)
		swing = maxf(swing, start.distance_to(body.global_position))
		drift = maxf(drift, clip.distance_to(body.global_transform * lamp.BAIL))
	t.check("the lantern drifts in the breeze while its handle stays in the clip", swing > 0.006 and swing < 0.10 and drift < 0.001)

	var grip := body.to_global(Vector3(0.082, 0.28, 0))
	await t._go(t.right, grip)
	await t._grip(t.right, true)
	t.check("grabbing the handle takes the lantern off its hanger", item.holder == t.right and not lamp.hanging)
	var lower := grip + Vector3(-0.37, -0.51, 0.03)
	await t._go(t.right, lower, 32)
	await t._frames(4)
	t.check("light and cage shadows follow the hand down",
			body.global_position.y < start.y - 0.44 and lamp.light.global_position.distance_to(body.to_global(lamp.GLOBE)) < 0.01
			and not lamp._boards.is_empty() and (lamp._boards[0].get_shader_parameter("world_to_globe") * lamp.light.global_position).length() < 0.01)
	t.triggering[t.right] = true
	await t._frames(5)
	t.check("one trigger pull turns off both the light and its reflection on the planks",
			not lamp.lit and not lamp.light.visible and not lamp._glow.get_shader_parameter("lit")
			and not lamp._boards.is_empty() and not lamp._boards[0].get_shader_parameter("lit"))
	t.triggering[t.right] = false
	await t._frames(3)
	t.triggering[t.right] = true
	await t._frames(3)
	t.triggering[t.right] = false
	t.check("the next trigger pull relights the lantern", lamp.lit and lamp.light.visible)

	await t._go(t.right, grip, 32)
	await t._grip(t.right, false)
	await t._frames(8)
	t.check("letting go at the clip hangs it back up", lamp.hanging and body.freeze and clip.distance_to(body.global_transform * lamp.BAIL) < 0.001)
	await t._grip(t.right, true)
	await t._go(t.right, lower, 32)
	await t._frames(6)
	await t._grip(t.right, false)
	await t._frames(80)
	t.check("away from the clip the lantern lands on the clubhouse floor and stays lit",
			not lamp.hanging and lamp.lit and body.global_position.y < at(0, 0, 3.18).y and body.global_position.y > at(0, 0, 2.75).y)
	t.app.house.tidy()
	await t._frames(4)
	t.check("Tidy restores the lit lantern to its clip", lamp.hanging and lamp.lit and body.freeze and clip.distance_to(body.global_transform * lamp.BAIL) < 0.001)


func _barbecue_retention_fireball_and_water_douse(t: Node) -> void:
	var bbq_b: Node = null
	var fluid_b: Node = null
	var lighter_b: Node = null
	var tap_b: Node = null
	for b: Node in t.app.house.behaviours:
		if b.get_meta("room").name != ROOM:
			continue
		var sp: String = b.get_script().resource_path
		if sp.ends_with("/barbecue.gd"):
			bbq_b = b
		elif sp.ends_with("/lighter_fluid.gd"):
			fluid_b = b
		elif sp.ends_with("/grill_lighter.gd"):
			lighter_b = b
		elif sp.ends_with("/tap.gd"):
			tap_b = b
	var lid_c: Carried = t._holdable("Loose barbecue lid", ROOM)
	var lighter_c: Carried = t._holdable("Loose patio lighter", ROOM)
	var bone_c: Carried = t._holdable("Loose chew bone", ROOM)
	var bucket_c: Carried = t._holdable("Loose yard bucket", ROOM)
	t.check("the back yard patio has Homer's kettle barbecue, removable lid, lighter fluid, piezo lighter, outdoor hose bib and bucket",
			bbq_b != null and lid_c != null and fluid_b != null and lighter_b != null and lighter_c != null and tap_b != null and bucket_c != null and bone_c != null)
	if bbq_b == null or fluid_b == null or lighter_b == null or lighter_c == null:
		return

	t.app.player.spawn(at(5.2, 2.4, 0.02), 0.0)
	await t._frames(4)

	# 1. Throw both a small slender prop (chew bone) and the lighter fluid bottle FAST downward & off-center
	#    into the open kettle bowl: neither may clip out the bottom or leak through the bowl walls!
	var coals: Vector3 = bbq_b.coals_world()
	for entry in [[bone_c, Vector3(0.11, 0.36, -0.09), Vector3(-0.4, -6.2, 0.3)], [fluid_b.carried, Vector3(-0.12, 0.40, 0.10), Vector3(0.3, -5.8, -0.4)]]:
		var prop_c: Carried = entry[0]
		if prop_c == null:
			continue
		prop_c.body.freeze = false
		prop_c.body.sleeping = false
		prop_c.body.global_position = coals + (entry[1] as Vector3)
		prop_c.body.linear_velocity = entry[2] as Vector3
		prop_c.body.angular_velocity = Vector3(2.0, 1.0, -1.5)
	await t._frames(65)
	for prop_c: Carried in [bone_c, fluid_b.carried]:
		if prop_c == null:
			continue
		var p := prop_c.body.global_position
		var radial := Vector2(p.x - coals.x, p.z - coals.z).length()
		t.check("%s thrown fast into the kettle barbecue stays inside on the charcoal bed without clipping out the bottom (y=%.2f vs coals %.2f, r=%.2f m)" % [
				prop_c.looks.name, p.y, coals.y, radial],
				p.y > coals.y - 0.08 and p.y < coals.y + 0.24 and radial < 0.42)
	t.app.house.tidy()
	await t._frames(4)

	# 1b. Verify sculpted charcoal grate + pillowed briquettes + live lighter-fluid stream, sight gauge,
	#     full-bottle `fluid_squirt` SFX, and empty-bottle `fluid_empty` SFX!
	var bbq_prop := bbq_b.prop as MeshInstance3D
	var has_briquettes := bbq_prop != null and bbq_prop.find_child("PillowedBriquettes", true, false) != null and bbq_prop.find_child("CharcoalGrate", true, false) != null
	t.check("Homer's crimson kettle barbecue has a wire charcoal grate and sculpted pillowed charcoal briquettes", has_briquettes)

	var fluid_c: Carried = fluid_b.carried
	var stream_mi := fluid_b.find_child("FluidStreamArc", false, false) as MeshInstance3D
	var squirt_loop := fluid_b.find_child("FluidSquirtLoop", false, false) as AudioStreamPlayer3D
	var gauge_mi := (fluid_b.prop as Node3D).find_child("FluidSightGauge", false, false) as MeshInstance3D
	var f_at := fluid_c.body.global_transform * fluid_c.box.get_center()
	await t._go(t.left, f_at, 6)
	await t._grip(t.left, true)
	# Pointing the bottle upside-down without squeezing must NOT auto-drain the bottle:
	t.left.global_basis = Basis(Vector3.RIGHT, PI)
	await t._frames(6)
	t.check("pointing the lighter-fluid bottle downward without squeezing does not auto-pour fluid",
			is_equal_approx(fluid_b.fluid_left, fluid_b.CAPACITY) and stream_mi != null and not stream_mi.visible)
	t.left.global_basis = Basis.IDENTITY
	await t._frames(2)

	var full_gauge_h := gauge_mi.scale.y if gauge_mi != null else 0.0
	t.triggering[t.left] = true
	await t._frames(6)
	var stream_shown := stream_mi != null and stream_mi.visible and bool(stream_mi.get_meta("no_ink", false))
	var squirt_sfx := false
	for p_snd in t.get_tree().current_scene.get_children():
		if p_snd is AudioStreamPlayer3D and (p_snd as AudioStreamPlayer3D).stream != null:
			if "fluid_squirt" in (p_snd as AudioStreamPlayer3D).stream.resource_path:
				squirt_sfx = true
	var loop_running := squirt_loop != null and squirt_loop.playing
	var drained_gauge_h := gauge_mi.scale.y if gauge_mi != null else 0.0
	var after_first_pump: float = fluid_b.fluid_left
	t.check("squeezing a full lighter fluid bottle renders the continuous clear no_ink stream, drains the sight gauge, and plays fluid_squirt + continuous squirt loop",
			stream_shown and squirt_sfx and loop_running and drained_gauge_h < full_gauge_h and after_first_pump > 0.30)
	t.triggering[t.left] = false
	await t._frames(3)
	var glug_players := 0
	for p_snd in t.get_tree().current_scene.get_children():
		if p_snd is AudioStreamPlayer3D and (p_snd as AudioStreamPlayer3D).stream != null:
			if "fluid_glug" in (p_snd as AudioStreamPlayer3D).stream.resource_path:
				glug_players += 1
	t.check("releasing a still-filled lighter fluid bottle stops the stream/loop, preserves remaining fluid, and plays fluid_glug",
			glug_players >= 1 and squirt_loop != null and not squirt_loop.playing and not stream_mi.visible and is_equal_approx(fluid_b.fluid_left, after_first_pump))

	# Second squeeze-and-release pump works cleanly back-to-back:
	t.triggering[t.left] = true
	await t._frames(5)
	var second_pump_active: bool = stream_mi != null and stream_mi.visible and float(fluid_b.fluid_left) < after_first_pump - 0.001   # 5 ticks of a thin stream: about 2 ml
	t.triggering[t.left] = false
	await t._frames(3)
	t.check("pumping the lighter-fluid bottle a second time squeezes out another burst and stops cleanly on release",
			second_pump_active and not stream_mi.visible and float(fluid_b.fluid_left) > 0.20)

	# Empty the bottle and squeeze again -> stream & gauge hide, `fluid_empty` plays, and releasing adds NO wet glug!
	fluid_b.fluid_left = 0.0
	fluid_b._update_fluid_gauge()
	t.triggering[t.left] = true
	await t._frames(4)
	var empty_sfx := false
	for p_snd in t.get_tree().current_scene.get_children():
		if p_snd is AudioStreamPlayer3D and (p_snd as AudioStreamPlayer3D).stream != null:
			if "fluid_empty" in (p_snd as AudioStreamPlayer3D).stream.resource_path:
				empty_sfx = true
	var stream_hidden_when_empty := stream_mi != null and not stream_mi.visible and (gauge_mi == null or not gauge_mi.visible)
	t.check("squeezing an empty lighter fluid bottle hides the fluid stream and sight gauge and plays fluid_empty",
			empty_sfx and stream_hidden_when_empty and not squirt_loop.playing)
	var glugs_before_empty_release := 0
	for p_snd in t.get_tree().current_scene.get_children():
		if p_snd is AudioStreamPlayer3D and (p_snd as AudioStreamPlayer3D).stream != null:
			if "fluid_glug" in (p_snd as AudioStreamPlayer3D).stream.resource_path:
				glugs_before_empty_release += 1
	t.triggering[t.left] = false
	await t._frames(3)
	var glugs_after_empty_release := 0
	for p_snd in t.get_tree().current_scene.get_children():
		if p_snd is AudioStreamPlayer3D and (p_snd as AudioStreamPlayer3D).stream != null:
			if "fluid_glug" in (p_snd as AudioStreamPlayer3D).stream.resource_path:
				glugs_after_empty_release += 1
	t.check("releasing an empty lighter fluid bottle does not play fluid_glug",
			glugs_after_empty_release <= glugs_before_empty_release)
	await t._grip(t.left, false)
	t.app.house.tidy()
	await t._frames(4)

	# 2. Soak the coals with lighter fluid and ignite with the patio piezo lighter -> Treehouse of Horror I fireball + fluid_ignite!
	fluid_b.squirt(0.26, bbq_b)
	var l_at := lighter_c.body.global_transform * lighter_c.box.get_center()
	await t._go(t.left, l_at, 6)
	await t._grip(t.left, true)
	t.thumbing[t.left] = true
	await t._frames(3)
	t.thumbing[t.left] = false
	await t._go(t.left, bbq_b.coals_world() + Vector3(0.0, 0.10, 0.0), 10)
	await t._frames(3)
	var ignite_sfx := false
	for p_snd in t.get_tree().current_scene.get_children():
		if p_snd is AudioStreamPlayer3D and (p_snd as AudioStreamPlayer3D).stream != null:
			if "fluid_ignite" in (p_snd as AudioStreamPlayer3D).stream.resource_path:
				ignite_sfx = true
	await t._frames(5)
	t.check("igniting fluid-soaked coals on the back patio layers fluid_ignite into Homer's mushroom fireball",
			bbq_b.lit and bbq_b.fireball_count == 1 and ignite_sfx)
	var surge: AudioStreamPlayer3D = bbq_b._surge
	t.check("the full fireball has a long recorded surge at the coals", is_instance_valid(surge)
			and "fireball_surge_" in surge.stream.resource_path and surge.stream.get_length() > 2.9
			and surge.global_position.distance_to(bbq_b.coals_world()) < 0.01 and surge.unit_size > Sounds.REACH)
	t.check("the initial blast leaves the hanging lid on its hook", lid_c.seat == bbq_b.carried and lid_c.body.freeze)
	await t._grip(t.left, false)

	# 3. Systemic water-puts-out-fire: pouring water from the filled yard bucket onto the burning barbecue
	#    coals extinguishes the grill fire via Water -> Fire.douse!
	if bucket_c != null and bucket_c.looks != null:
		var vessel: Vessel = null
		for ch in bucket_c.looks.get_children():
			if ch is Vessel:
				vessel = ch
				break
		t.check("the yard bucket is a water-holding Vessel", vessel != null)
		if vessel != null:
			vessel.water = vessel.holds * 0.9
			bucket_c.body.freeze = true
			# Tip the filled bucket upside-down right over the burning barbecue coals so its Water stream pours onto them:
			bucket_c.body.global_transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(135.0)), bbq_b.coals_world() + Vector3(0.0, 0.34, 0.0))
			await t._frames(40)
			t.check("pouring water from the garden bucket onto the burning barbecue extinguishes its coals systemically", not bbq_b.lit)

	t.app.house.tidy()
	await t._frames(5)


# The playtest: the stream "seems to hit a hitbox above and in front" of the grill. It stopped wherever it
# first came into the fire's bed (Fire.BED), up to 26 cm above the coals, and went through the kettle
# itself (a loose thing). Aimed at the coals from the front (west, where the player comes from) and from
# above, it lands on them where you see them. Then a trail poured round the rim and down the inside of the
# bowl to coals with a little fluid on them, lit a metre along, burns to them and lights them; poured the
# same way with the coals dry, it burns down beside them and they stay unlit. (A trail on the patio can't
# climb the grill's legs to its coals, as in life.)
func _barbecue_stream_and_trail(t: Node) -> void:
	var LF: GDScript = load("res://tests/rooms/lighter-fluid.gd")
	var bbq: Node = null
	var lf: Node = null
	var lighter: Node = null
	for b: Node in t.app.house.behaviours:
		if b.get_meta("room").name != ROOM:
			continue
		var sp: String = b.get_script().resource_path
		if sp.ends_with("/barbecue.gd"):
			bbq = b
		elif sp.ends_with("/lighter_fluid.gd"):
			lf = b
		elif sp.ends_with("/grill_lighter.gd"):
			lighter = b
	if bbq == null or lf == null or lighter == null:
		return
	t.app.player.spawn(at(5.2, 2.4, 0.02), 0.0)
	await t._frames(4)
	var f_at: Vector3 = lf.carried.body.global_transform * lf.carried.box.get_center()
	await t._go(t.left, f_at, 6)
	await t._grip(t.left, true)
	t.check("a hand takes the lighter fluid by the barbecue", lf.carried.holder == t.left)
	if lf.carried.holder != t.left:
		return
	var c: Vector3 = bbq.coals_world()
	var trail := FluidTrail.for_house(t.app.house, t.app)
	var coals_root: Node3D = bbq.prop.get_node("CharcoalBed")
	var seen := [bbq.prop, coals_root.get_node("AshBed"), coals_root.get_node("CharcoalGrate"), coals_root.get_node("PillowedBriquettes")]
	for aim in [["from the front", c + Vector3(-0.65, 0.45, 0.0), c + Vector3(0.0, 0.12, 0.0)],
			["from above", c + Vector3(-0.05, 0.6, 0.1), c + Vector3(0.0, 0.03, 0.0)]]:
		LF.hold(t.left, lf, aim[1], aim[2])
		await t._frames(10)
		t.triggering[t.left] = true
		await t._frames(6)
		var tip: Vector3 = LF.stream_tip(lf)
		var want: Vector3 = LF.seen_landing(lf, seen)
		t.triggering[t.left] = false
		await t._frames(3)
		t.check("aimed at the grill's coals %s, the stream lands on them where you see them (%.1f cm off, at %s from the coals)" % [aim[0], tip.distance_to(want) * 100.0, want - c],
				want != Vector3.INF and Fire.in_bed(c, want) and tip.distance_to(want) < 0.03)
	_streams_onto_the_coals(t, bbq, lf)
	# Up at the underside of the bowl, from low down beside the grill: it lands on the bowl, and drips off
	# onto the patio under it rather than going nowhere.
	trail.tidy()
	LF.hold(t.left, lf, c + Vector3(-0.55, -0.32, 0.0), c + Vector3(-0.12, -0.08, 0.0))
	await t._frames(10)
	t.triggering[t.left] = true
	await t._frames(6)
	var on_bowl: Vector3 = LF.stream_tip(lf)
	t.triggering[t.left] = false
	await t._frames(3)
	var ground: float = t.app.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(on_bowl, on_bowl + Vector3.DOWN * 2.0, Layers.WORLD)).get("position", Vector3.INF).y
	var dripped := trail.nodes.filter(func(nd: Dictionary) -> bool: return absf((nd.pos as Vector3).y - ground) < 0.02 and Vector2((nd.pos as Vector3).x - on_bowl.x, (nd.pos as Vector3).z - on_bowl.z).length() < 0.05)
	var off_middle := Vector2(on_bowl.x - c.x, on_bowl.z - c.z).length()
	t.check("sprayed up at the underside of the bowl (it lands %.0f cm above the patio, %.0f cm from the bowl's middle), it drips off onto the patio under it (%d of %d places there)" % [(on_bowl.y - ground) * 100.0, off_middle * 100.0, dripped.size(), trail.nodes.size()],
			on_bowl.y - ground > 0.38 and off_middle < 0.25 and dripped.size() > 0 and dripped.size() == trail.nodes.size())
	bbq.tidy()
	trail.tidy()
	lf.fluid_left = lf.CAPACITY

	# The review's probe: fluid squirted onto the rim lies on the grill, and goes with it. The grill moved
	# 60 cm out onto the lawn wet, then lit and moved 60 cm on to the west, every spot is still on the grill,
	# none left hanging in the air where the rim was, and none of what was poured is lost.
	var spilt: float = lf.spilt_litres
	var full: float = lf.fluid_left
	var rim_at := c + Vector3(-0.36, 0.25, 0.0)
	LF.hold(t.left, lf, rim_at + Vector3(0.1, 0.3, 0.0), rim_at)
	await t._frames(10)
	t.triggering[t.left] = true
	await t._frames(10)
	t.triggering[t.left] = false
	await t._frames(3)
	var poured: float = full - lf.fluid_left
	var held := 0.0
	for nd in trail.nodes:
		held += float(nd.fuel)
	t.check("squirted onto the grill's rim, the fluid lies on the grill (%d of %d places), holding %.1f of the %.1f ml poured, %.1f ml spilt" % [_on_grill(bbq, trail), trail.nodes.size(), held * 1000.0, poured * 1000.0, (lf.spilt_litres - spilt) * 1000.0],
			trail.nodes.size() > 0 and _on_grill(bbq, trail) == trail.nodes.size() and absf(held - poured) < 0.00001 and lf.spilt_litres == spilt)
	var body: RigidBody3D = bbq.carried.body
	var grill_home := body.global_transform
	for lit in [false, true]:
		if lit and not trail.nodes.is_empty():
			var lighter_home: Vector3 = lighter.prop.global_position
			lighter.set_lit(true)
			lighter.prop.global_position += (trail.nodes[0].pos as Vector3) + Vector3(0, 0.03, 0) - lighter.flame_points()[0]
			await t._frames(10)
			lighter.set_lit(false)
			lighter.prop.global_position = lighter_home
		body.global_position += Vector3(-0.6, 0, 0) if lit else Vector3(0, 0, -0.6)   # north, out onto the lawn; then west
		body.linear_velocity = Vector3.ZERO
		await t._frames(12)
		var burning := trail.nodes.filter(func(nd: Dictionary) -> bool: return nd.burning).size()
		t.check("the grill moved 60 cm with the fluid on it %s, every spot went with it (%d of %d still on the grill)" % ["burning (%d places)" % burning if lit else "wet", _on_grill(bbq, trail), trail.nodes.size()],
				trail.nodes.size() > 0 and _on_grill(bbq, trail) == trail.nodes.size() and (burning > 0 if lit else burning == 0))
	body.global_transform = grill_home
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	bbq.tidy()
	trail.tidy()
	lf.fluid_left = lf.CAPACITY
	await t._frames(3)

	for soaked in [true, false]:
		# From the coals' edge (or the bowl's side just above them) up the inside of the bowl to its west rim,
		# then round the rim through north for a metre, the bottle held 30 cm up and 10 cm in from where it lands.
		var rim := func(a: float) -> Vector3: return c + Vector3(cos(a) * 0.36, 0.25, sin(a) * 0.36)
		var path := func(k: float) -> Vector3:
			if k < 0.3:
				return (c + (Vector3(-0.15, 0.03, 0.0) if soaked else Vector3(-0.27, 0.06, 0.0))).lerp(rim.call(PI), k / 0.3)
			return rim.call(lerpf(PI, PI + 1.0 / 0.36, (k - 0.3) / 0.7))
		var over := func(p: Vector3) -> Vector3: return p + (Vector3(c.x, p.y, c.z) - p).normalized() * 0.1 + Vector3(0, 0.3, 0)
		LF.hold(t.left, lf, over.call(path.call(0.0)), path.call(0.0))
		await t._frames(10)
		t.triggering[t.left] = true
		if soaked:
			await t._frames(8)   # about 3 ml on the coals
		for k in 70:
			var p: Vector3 = path.call(k / 69.0)
			LF.hold(t.left, lf, over.call(p), p)
			await t._frames(1)
		t.triggering[t.left] = false
		await t._frames(3)
		var far := {}
		for nd in trail.nodes:
			if far.is_empty() or (nd.pos as Vector3).distance_to(path.call(0.0)) > (far.pos as Vector3).distance_to(path.call(0.0)):
				far = nd
		var wet: float = bbq.fluid_litres
		t.check("%s, a trail lies round the rim and down into the bowl (%d places), its flame reaching them (%s)" % ["a little fluid on the coals (%.1f ml)" % (wet * 1000.0) if soaked else "the coals dry",
				trail.nodes.size(), LF.reaches(trail, c)],
				not far.is_empty() and LF.reaches(trail, c) and ((wet > 0.0 and wet < 0.01) if soaked else wet == 0.0) and not bbq.lit)
		if far.is_empty():
			continue
		var home: Vector3 = lighter.prop.global_position
		lighter.set_lit(true)
		lighter.prop.global_position += (far.pos as Vector3) + Vector3(0, 0.03, 0) - lighter.flame_points()[0]
		await t._frames(10)
		lighter.set_lit(false)
		lighter.prop.global_position = home
		await t._frames(100)
		var burnt := trail.nodes.filter(func(nd: Dictionary) -> bool: return nd.burning).size()
		if soaked:
			t.check("lit a metre along the rim, the trail burns down to the coals and lights them (%d of %d places burning, grill %s)" % [burnt, trail.nodes.size(), "lit" if bbq.lit else "out"], bbq.lit)
		else:
			t.check("lit a metre along the rim, the trail burns down beside the dry coals and they stay unlit (%d of %d places burning, grill %s)" % [burnt, trail.nodes.size(), "lit" if bbq.lit else "out"],
					not bbq.lit and burnt == trail.nodes.size())
			# The review's probe, at the grill: fluid reaching the dry coals while the trail beside them
			# still burns lights them. 4 ml, handed over as a stream landing on them does (_feed): less than
			# the grill's own flame check waits for (5 ml).
			var burning_by: bool = LF.reaches(trail, c, true)
			bbq.add_lighter_fluid(0.004)
			await t._frames(30)
			t.check("then 4 ml reaching the dry coals while the trail beside them still burns (%s) lights them (grill %s)" % [burning_by, "lit" if bbq.lit else "out"],
					burning_by and bbq.lit)
		bbq.tidy()
		trail.tidy()
		lf.fluid_left = lf.CAPACITY
		await t._frames(3)
	await t._grip(t.left, false)
	t.app.house.tidy()
	await t._frames(4)


# Streams went through the coals that you see (scorch_patch.gd, meet), and one aim can hit by luck. So the bottle's
# nozzle is put at 3,000 places above the bowl, the same ones each run, pointed at a spot of the coals, and squeezed
# for one tick that pours nothing. Each stream should end where it first meets what you see of the grill, in its bed.
# That place is found in millimetres, as lighter-fluid.gd does it (seen_landing).
func _streams_onto_the_coals(t: Node, bbq: Node, lf: Node) -> void:
	var LF: GDScript = load("res://tests/rooms/lighter-fluid.gd")
	var c: Vector3 = bbq.coals_world()
	var to_mm := Transform3D(Basis.from_scale(Vector3.ONE * 1000.0), c * -1000.0)
	var faces := PackedVector3Array()
	for mi: MeshInstance3D in bbq._seen:
		faces.append_array(to_mm * mi.global_transform * mi.mesh.get_faces())
	var seen := TriangleMesh.new()
	seen.create_from_faces(faces)
	var rng := RandomNumberGenerator.new()
	rng.seed = 34
	var home: Transform3D = lf.prop.global_transform
	var through := 0
	var beside := 0
	for i in 3000:
		var from := c + Vector3(rng.randf_range(0.0, 0.5), rng.randf_range(0.5, 0.8), 0.0).rotated(Vector3.UP, rng.randf_range(0.0, TAU))
		var to := c + Vector3(rng.randf_range(0.0, 0.2), 0.03, 0.0).rotated(Vector3.UP, rng.randf_range(0.0, TAU))
		var turn := Basis(Quaternion(Vector3.UP, (to - from).normalized()))   # the nozzle is the bottle's +y (spout_dir)
		lf.prop.global_transform = Transform3D(turn, from - turn * lf._spout_local)
		lf._update_continuous_stream(0.9, 0.0, 0.0, 0.0)
		var tip: Vector3 = LF.stream_tip(lf)
		var start: Vector3 = lf.spout_world() + lf.spout_dir() * 0.006
		var prev := start
		var hit := {}
		for k in range(1, lf.STREAM_STEPS + 1):
			var secs := k * 0.024
			var nxt: Vector3 = start + lf.spout_dir() * lerpf(lf.JET_SPEED_MIN, lf.JET_SPEED_MAX, 0.9) * secs + Vector3.DOWN * 4.9 * secs * secs
			hit = seen.intersect_segment(to_mm * prev, to_mm * nxt)
			if hit:
				break
			prev = nxt
		if not Fire.in_bed(c, tip):
			beside += 1
		elif hit.is_empty() or (to_mm * tip).distance_to(hit.position) > 5.0:
			through += 1
	lf.prop.global_transform = home
	t.check("of 3,000 streams aimed at the grill's coals, %d go through a coal that you see and %d end outside the bed" % [through, beside],
			through + beside < 30)


# How many spots of the trail lie on what you see of the grill: its drawn faces within 3 cm of each, along
# the face it was laid on.
static func _on_grill(bbq: Node, trail: FluidTrail) -> int:
	var on := 0
	for nd in trail.nodes:
		var p: Vector3 = nd.pos
		var n: Vector3 = nd.normal
		if not bbq.fluid_hit(p + n * 0.03, p - n * 0.03).is_empty():
			on += 1
	return on


# Rain puts out a barbecue under the open sky (lib/rain_runoff.gd, Fire.douse), lit the way the trail code
# lights it: coals with a little fluid on them, caught from fluid burning on the bowl beside them (on the
# grill itself, so it goes with it). It goes out in a few seconds of rain, its coals no longer wet, and
# the trail doesn't light it again.
func _barbecue_in_the_rain(t: Node) -> void:
	var LF: GDScript = load("res://tests/rooms/lighter-fluid.gd")
	var bbq: Node = t._behaviour("barbecue", ROOM)
	if bbq == null:
		return
	var weather: Node = t.app.weather
	var mode: String = weather.mode
	var season: String = weather.season
	weather.configure("clear", "summer")
	var trail := FluidTrail.for_house(t.app.house, t.app)
	var c: Vector3 = bbq.coals_world()
	bbq.add_lighter_fluid(0.004)
	trail.deposit(c + Vector3(-0.25, 0.06, 0.0), Vector3.RIGHT, 0.01, true, bbq.prop)   # on the bowl's side, its flame licking over the coals
	t.check("fluid burning on the bowl beside coals with a little fluid on them lights them (grill %s)" % ("lit" if bbq.lit else "out"), bbq.lit)
	weather.configure("rain", "summer")
	var out_after := -1.0
	for k in 8 * Engine.physics_ticks_per_second:
		await t._frames(1)
		if not bbq.lit:
			out_after = float(k) / Engine.physics_ticks_per_second
			break
	t.check("rain puts the barbecue out (after %.1f s), its coals no longer wet (%.1f ml)" % [out_after, bbq.fluid_litres * 1000.0], not bbq.lit and bbq.fluid_litres == 0.0)
	await t._frames(Engine.physics_ticks_per_second)
	t.check("and it stays out in the rain (grill %s, %d places of fluid burning)" % ["lit" if bbq.lit else "out", trail.nodes.filter(func(nd: Dictionary) -> bool: return nd.burning).size()], not bbq.lit)
	weather.configure(mode, season)
	await LF._rain_drained(t)
	bbq.tidy()
	trail.tidy()
	await t._frames(3)


func _hammock_cellar_and_yard_props(t: Node) -> void:
	var hammock_b: Node = null
	for b: Node in t.app.house.behaviours:
		if b.get_meta("room").name == ROOM and b.get_script().resource_path.ends_with("/hammock.gd"):
			hammock_b = b
			break
	var cellar_w: Hinge = t._holdable("moving cellar door west", ROOM)
	var cellar_e: Hinge = t._holdable("moving cellar door east", ROOM)
	var pail: Carried = t._holdable("Loose sand bucket", ROOM)
	t.check("the back yard has Homer's sittable hammock, two hinged cellar bulkhead doors and Maggie's sandbox pail",
			hammock_b != null and hammock_b.seat != null and cellar_w != null and cellar_e != null and pail != null)
	if cellar_w and cellar_e:
		cellar_w.set_angle(cellar_w.high * 0.85)
		cellar_e.set_angle(cellar_e.high * 0.85)
		await t._frames(4)
		t.check("both slanted steel cellar bulkhead doors swing open over the basement well",
				cellar_w.angle() > deg_to_rad(55.0) and cellar_e.angle() > deg_to_rad(55.0))
	if hammock_b and hammock_b.seat:
		var player: Player = t.app.player
		var hprop := hammock_b.prop as MeshInstance3D
		var spot := hprop.get_node_or_null("hammock seat") as Node3D
		var pat: Vector3 = spot.global_position if spot != null else (hprop.global_transform * hprop.mesh.get_aabb()).get_center()
		player.spawn(pat + Vector3(0.85, -0.59, 0.0), -PI * 0.5)
		await t._frames(6)
		await t._go(t.left, pat + Vector3(0.3, 0.25, 0), 8)
		await t._go(t.left, pat, 6)
		await t._grip(t.left, true)
		await t._frames(int(Player.SIT_FADE * 2.0 * 60.0) + 20)
		await t._grip(t.left, false)
		t.check("patting Homer's striped canvas hammock reclines you in it facing the treehouse", player.seated)
		var real_stick: Callable = player.stick
		player.stick = func() -> Vector2: return Vector2(0, 1)
		await t._frames(int(Player.SIT_FADE * 2.0 * 60.0) + 20)
		player.stick = real_stick
		t.check("pushing the stick stands you back up onto the backyard grass beside the hammock",
				not player.seated and absf(player.body.global_position.y + 0.34) < 0.05)
		await _hammock_talk(t, hammock_b, pat)
	t.app.house.tidy()
	await t._frames(4)


# With episodes somebody talks to you once you lie in the hammock, and stops when you get up.
func _hammock_talk(t: Node, hammock: Node, pat: Vector3) -> void:
	var player: Player = t.app.player
	var voice: Node = hammock.voice
	t.check("without episodes nobody talks at the hammock, and it does no work", voice.said == 0 and not voice.talking() and not hammock.is_processing())
	voice.lend([LONG, CLIP])
	await _lie_down(t, pat)
	t.check("with them it stays quiet until you see again", player.seated and voice.talking() and not voice.player.playing and player._fade < 0.01)
	t.check("then somebody talks, in front of you", await _begins(t, voice, 1) and voice.player.global_position.distance_to(player.seat_eye) < 1.2)
	await _get_up(t)
	t.check("getting up ends it", not player.seated and not voice.talking() and await _quiet(t, voice) and not hammock.is_processing())
	await _lie_down(t, pat)
	t.check("lie down again at once and it is quiet", player.seated and voice.pause >= 60.0 and not voice.talking() and not hammock.is_processing())
	await _get_up(t)
	voice._quiet_until = 0.0   # some minutes later
	await _lie_down(t, pat)
	t.check("minutes later there is the next talk", await _begins(t, voice, 2))
	await _quiet(t, voice)
	await t._frames(4)
	t.check("over, the hammock does no work, and you still lie there", player.seated and not hammock.is_processing())
	await _get_up(t)
	voice._quiet_until = 0.0
	await _lie_down(t, pat)
	await _begins(t, voice, 1)
	t.app.house.tidy()
	t.check("tidying silences it", not voice.talking() and await _quiet(t, voice) and voice.number == 0)
	await _get_up(t)
	voice.lend([])


func _lie_down(t: Node, pat: Vector3) -> void:
	await t._go(t.left, pat + Vector3(0.3, 0.25, 0), 8)
	await t._go(t.left, pat, 6)
	await t._grip(t.left, true)
	await _until(t, func() -> bool: return t.app.player.seated and not t.app.player._changing)
	await t._grip(t.left, false)


func _get_up(t: Node) -> void:
	t.app.player.stand()
	await _until(t, func() -> bool: return not t.app.player.seated and not t.app.player._changing)
	await t._frames(6)


# With episodes a dancing line comes by over the lawn once per lighting. Shutting the lid or dousing the coals
# ends it. Dropping the lid or knocking the grill over starts an argument instead, but not the blast's own work.
func _barbecue_voices(t: Node) -> void:
	var bbq: Node = t._behaviour("barbecue", ROOM)
	var grill: Carried = t._holdable("Loose barbecue", ROOM)
	var lid: Carried = t._holdable("Loose barbecue lid", ROOM)
	var lights := func() -> void:
		bbq.add_lighter_fluid(0.02)
		bbq.ignite()
	lights.call()
	t.check("without episodes nobody comes by", bbq.lit and not bbq.dancers.talking())
	t.app.house.tidy()
	await t._frames(3)
	bbq.dancers.lend(["res://sounds/cooler_hum.ogg"])   # 30 s
	bbq.builder.lend([CLIP, CLIP])
	lights.call()
	t.check("with them the fire is heard first", bbq.dancers.talking() and not bbq.dancers.player.playing)
	bbq.dancers._due = 0.1
	t.check("then a dancing line comes by, from the lawn", await _begins(t, bbq.dancers, 1)
			and bbq.dancers.player.global_position.distance_to(bbq.coals_world()) > 4.0)
	var from: Vector3 = bbq.dancers.player.global_position
	await t._frames(72)
	t.check("and moves on over it (%.2f m)" % from.distance_to(bbq.dancers.player.global_position),
			from.distance_to(bbq.dancers.player.global_position) > 0.1)
	lights.call()
	t.check("more fluid doesn't start it over", bbq.dancers.said == 1 and bbq.dancers.player.playing)
	var rim: Vector3 = bbq.coals_world() + Vector3.UP * 0.249
	lid.knock_free()
	lid.body.freeze = false
	lid.body.linear_velocity = Vector3.ZERO
	lid.body.global_transform = Transform3D(bbq.LID_FLAT, rim - bbq.LID_LIP + Vector3.UP * 0.01)
	lid._hand_speed = 0.0   # the last hand on it may have thrown it
	lid._hand_speed_was = 0.0
	bbq._place_lid(t.left)
	t.check("shutting the lid ends it", lid.seat == grill and not bbq.dancers.talking() and await _quiet(t, bbq.dancers))
	t.app.house.tidy()
	await t._frames(3)
	lights.call()
	bbq.dancers._due = 0.1
	await _begins(t, bbq.dancers, 1)
	bbq.douse_at(bbq.coals_world(), 0.05, 0.2)
	t.check("and so does dousing the coals", not bbq.lit and not bbq.dancers.talking() and await _quiet(t, bbq.dancers))

	# Thrown off by a knock, and then dropped by a hand.
	lights.call()
	bbq.dancers._due = 0.1
	await _begins(t, bbq.dancers, 1)
	for by_hand in [false, true]:
		lid.knock_free()
		lid.body.freeze = false
		lid.body.global_position = at(5.8, 1.6, 0.8)
		lid.body.linear_velocity = Vector3.ZERO
		lid.body.angular_velocity = Vector3.ZERO
		if by_hand:
			lid.released.emit(t.left)
		await t._frames(60)
		t.check("a lid that a hand dropped starts an argument" if by_hand else "a lid that only fell off says nothing",
				bbq.builder.talking() == by_hand)
	t.check("in place of the dancers, by the grill", not bbq.dancers.talking() and await _begins(t, bbq.builder, 1)
			and bbq.builder.player.global_position.distance_to(grill.body.global_position) < 1.5)
	await _quiet(t, bbq.builder)
	lid.body.global_position = at(5.8, 1.6, 0.8)
	lid.body.linear_velocity = Vector3.ZERO
	lid.released.emit(t.left)
	await t._frames(60)
	t.check("but not every time", not bbq.builder.talking())
	t.app.house.tidy()
	await t._frames(3)
	grill.body.freeze = false
	grill.body.global_transform = Transform3D(Basis(Vector3.FORWARD, deg_to_rad(70)), at(5.0, 3.5, 0.55))
	grill.hit.emit(grill.body, grill.body.global_position, 0.0)
	t.check("the grill knocked over starts it too", await _begins(t, bbq.builder, 1) and grill.body.global_basis.y.y < 0.5)
	await t._frames(60)
	t.check("once, however long it rolls about", bbq.builder.said == 2 and not bbq._watch.is_stopped())
	t.app.house.tidy()
	t.check("tidying silences it", not bbq.builder.talking() and await _quiet(t, bbq.builder))
	bbq.dancers.lend([])
	bbq.builder.lend([])
	await t._frames(4)


# Somebody in the treehouse answers a knock on its boards from outside, and stops at the next. A visitor inside
# hears nobody.
func _club_answers(t: Node) -> void:
	var club: Node = t._behaviour("knock_answer (entrance header)")
	t.check("the treehouse has its behaviour", club != null)
	if club == null:
		return
	var board := at(7.4, 9.08, 4.0)   # a plank left of the doorway, from the deck
	var before := at(7.4, 8.7, 2.8)
	t.app.player.spawn(before, 0.0)
	await t._frames(10)
	await _rap(t, board, Vector3.BACK)
	t.check("without episodes a knock on it is only a knock", club._rapped_at > 0.0 and not club.voice.talking())
	club.voice.lend([CLIP, CLIP])
	club.tidy()
	await _rap(t, board, Vector3.BACK)
	t.check("with them somebody is about to answer, after the knock", club.voice.talking() and not club.voice.player.playing)
	t.check("from inside", await _begins(t, club.voice, 1) and club._club.has_point(club.voice.player.global_position))
	# The shouts in the clips reach full scale (+0.8 dB), and each ear gets 3 dB less of them than that.
	t.check("they call out, but not so loud that it cracks close by", club.voice.player.volume_db > 3.0 and club.voice.player.max_db <= 2.0)
	club._rapped_at = -10.0
	await _rap(t, board, Vector3.BACK)
	t.check("another knock stops them", not club.voice.talking() and await _quiet(t, club.voice))
	club._rapped_at = -10.0
	await _rap(t, at(8.4, 9.02, 5.02), Vector3.BACK)
	t.check("the board over the door answers too, with the next", await _begins(t, club.voice, 2))
	club.tidy()
	t.check("tidying silences them", not club.voice.talking() and await _quiet(t, club.voice))
	t.app.player.spawn(at(8.4, 10.2, 2.83), 0.0)
	await t._frames(10)
	club._rapped_at = -10.0
	club._knocked(board, 2.0)
	t.check("from inside nobody answers", club._club.has_point(t.app.head.global_position) and not club.voice.talking())
	club.voice.lend([])
	t.app._spawn()
	await t._frames(8)


# A knuckle comes at a point from `out` and crosses it, as the hand does (lib/surface_knocks.gd).
func _rap(t: Node, face: Vector3, out: Vector3) -> void:
	var hand := SurfaceKnocks.new()
	var space: PhysicsDirectSpaceState3D = t.app.house.get_world_3d().direct_space_state
	for i in 6:
		hand.step(space, Transform3D.IDENTITY, face + out * (0.06 - 0.02 * i), 1.0 / 90.0)
	await t._frames(2)


# Waits for something that takes as long as the sound does.
func _until(t: Node, ok: Callable, seconds := 4.0) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while not ok.call() and Time.get_ticks_msec() < end:
		await t.get_tree().process_frame
	return ok.call()


func _begins(t: Node, voice: Node, number: int) -> bool:
	return await _until(t, func() -> bool: return voice.player.playing and voice.talking() and not voice.is_processing()) and voice.number == number


func _quiet(t: Node, voice: Node) -> bool:
	return await _until(t, func() -> bool: return not voice.talking() and not voice.player.playing)
