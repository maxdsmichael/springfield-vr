# The front porch's own test, run by tests/test_house.gd (see README.md here). The app starts here,
# outside the front door: ring the bell, open the door from outside, walk in, and walk back out. Also the
# front steps, and what is drawn from the porch.
extends RefCounted

const ROOM := "front-porch"
const CLIP := "res://tests/media/clips/tv-room/phone/1.ogg"   # 0.6 s: lent to what talks, since the tests have no episodes
const FACE := 5.48   # Godot z of the house front's outside face (house y -5.48); the hall's own wall is 5.24

var t: Node


# The stick, held forward or back, as test_house.gd's _stairs does it.
class Stick extends XRToolsMovementProvider:
	var push := Vector2.ZERO

	func physics_movement(_dt: float, body: XRToolsPlayerBody, _exclusive: bool) -> bool:
		body.ground_control_velocity = push
		return false


func run(test: Node) -> void:
	t = test
	await _start()
	await _doorbell()
	await _somebody_answers()
	await _door_from_outside()
	await _walk_in_and_out()
	await _front_steps()
	await _what_is_drawn()
	await _no_sky_slabs()
	await _from_the_street()
	await _kept_in_the_yard()
	await _driveway()
	await _mailbox_and_birdbath()
	await _window_streaks_door_panels_and_hand_shadow()
	await t._room_light("front-hall", ROOM)   # the porch light, by its switch inside the front door
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
	await t._frames(10)


# The start: on the front step, facing the front door from about 1.2 m, the bell push near enough to
# reach with a lean.
func _start() -> void:
	var house: House = t.app.house
	t.app.player.spawn(house.spawn_at, house.spawn_yaw)
	await t._frames(20)
	var feet: Vector3 = t.app.player.body.global_position
	t.check("you start on the front porch (%s)" % feet, t.app.house.view.rooms_at(feet + Vector3(0, 1.6, 0)) == ["front-porch"])
	t.check("standing on the front step, level with the hall's floor (%.2f m)" % feet.y, absf(feet.y) < 0.03)
	t.check("facing north, at the door", is_zero_approx(house.spawn_yaw))
	var door: Door = t._holdable("front door", "front-hall")
	if door:   # the door itself, set in its doorway on the hall's side
		var leaf: float = ((door.part as Node3D).global_transform * (door.part as MeshInstance3D).get_aabb().get_center()).z
		t.check("1.2 to 1.5 m from the front door (%.2f m), a metre from the wall (%.2f m)" % [feet.z - leaf, feet.z - FACE],
				feet.z - leaf > 1.15 and feet.z - leaf < 1.5 and feet.z - FACE > 0.9 and absf(feet.x - 5.64) < 0.5)
	var button: PushButton = t._button("moving doorbell button", ROOM)
	if button:
		var to_bell := Vector2(button.part.global_position.x - feet.x, button.part.global_position.z - feet.z).length()
		t.check("the bell push is a lean away (%.2f m)" % to_bell, to_bell < 1.15)


# The bell push is outside, on the house front by the door's latch side. It drives the plunger of the
# chime box inside the front hall: pushed in, the plunger strikes tube 1, ding; let out, tube 2, dong.
# The sound is the tubes', from the hall.
func _doorbell() -> void:
	var bell: Node = t._behaviour("doorbell (doorbell)")
	var button: PushButton = t._button("moving doorbell button", ROOM)
	t.check("there is a doorbell on the porch with a button", bell != null and button != null)
	if bell == null or button == null:
		return
	var at := button.part.global_position
	t.check("the bell push is on the outside of the house front (%.3f)" % at.z, at.z > FACE and at.z < FACE + 0.05)
	t.check("east of the door, by its latch, at hand height above the step (%.2f m up)" % at.y, at.x > 6.2 and at.x < 6.7 and at.y > 1.05 and at.y < 1.35)
	var chime: Node = bell.chime
	t.check("it drives the chime box inside, in the front hall", chime != null and chime.plunger != null and t._in_room(chime.plunger, "front-hall") and chime._boxes[0].get_center().z < 5.24)
	if chime == null or chime.plunger == null:
		return
	var rang: int = bell.rang
	var donged: int = bell.donged
	var ding: int = chime.struck[0]
	var dong: int = chime.struck[1]
	await t._press(button)
	t.check("pushed in, it rings ding (%d)" % (bell.rang - rang), bell.rang == rang + 1)
	t.check("the plunger has struck tube 1, and only tube 1 (%d, %d)" % [chime.struck[0] - ding, chime.struck[1] - dong], chime.struck[0] == ding + 1 and chime.struck[1] == dong)
	t.check("the ding is tube 1's note, ringing in the hall", chime.ringing(0) and "doorbell_ding" in chime._ringing[0].stream.resource_path and chime._ringing[0].global_position.z < 5.24)
	var held: float = (chime.plunger.position - chime._rest).dot(chime._at_1 - chime._rest) / (chime._at_1 - chime._rest).length_squared()
	t.check("the plunger is seen to have gone over to tube 1 (%.2f of the way)" % held, held > 0.5)
	var throw_1: Vector3 = chime.plunger.get_parent().global_basis * (chime._at_1 - chime._rest)
	var throw_2: Vector3 = chime.plunger.get_parent().global_basis * (chime._at_2 - chime._rest)
	t.check("it goes level, 1 to 4 cm each way (%.3f m, %.3f m)" % [throw_1.length(), throw_2.length()],
			absf(throw_1.y) < 0.001 and absf(throw_2.y) < 0.001 and throw_1.length() > 0.01 and throw_1.length() < 0.04 and throw_2.length() > 0.01 and throw_2.length() < 0.04 and throw_1.dot(throw_2) < 0.0)
	await t._frames(50)
	t.check("let out, it rings dong after it (%d)" % (bell.donged - donged), bell.donged == donged + 1)
	t.check("the plunger has sprung back and struck tube 2 (%d, %d)" % [chime.struck[0] - ding, chime.struck[1] - dong], chime.struck[0] == ding + 1 and chime.struck[1] == dong + 1)
	t.check("and come to rest between them", chime.plunger.position.distance_to(chime._rest) < 0.001)
	bell.hit(null, at, 4.0)
	await t._frames(50)
	t.check("something thrown at the button rings it too", bell.rang == rang + 2 and bell.donged == donged + 2 and chime.struck[0] == ding + 2 and chime.struck[1] == dong + 2)
	chime.tidy()


# The front door, from outside: not locked, taken by its outside knob, it swings in, into the hall.
func _door_from_outside() -> void:
	var door: Door = t._holdable("front door", "front-hall")
	t.check("the front door is there, shut and not locked", door != null and absf(door.angle()) < 0.001 and not door.locked())
	if door == null:
		return
	t.check("it is the house's entrance (a setting that opens every door leaves it to you)", door.entrance)
	var others: Array = t.app.get_tree().get_nodes_in_group(Holdable.GROUP).filter(func(h: Node) -> bool: return h is Door and h != door and h.entrance)
	t.check("and no other door is", others.is_empty())
	var outside: Array = door.knobs.filter(func(k: Node3D) -> bool: return String(k.name).ends_with("knob beyond"))
	t.check("it has a knob on its outside face", outside.size() == 1)
	if outside.is_empty():
		return
	var at: Vector3 = outside[0].global_position
	t.check("from the street the knob is on the left of the arch", at.x < 5.34 and door._pivot.x > 6.0)
	var reach: float = outside[0].visibility_range_end
	t.check("the outside knob stays visible from the far sidewalk", reach == 0.0 or reach > 16.0)
	t.check("the outside knob is in the doorway, reachable from the step (%.2f m in, %.2f m up)" % [FACE - at.z, at.y], at.z > 5.24 and at.z < FACE and at.y > 0.85 and at.y < 1.05)
	var back := Vector3(0, 0, 0.35)   # out on the porch
	await t._go(t.left, at + back)
	await t._go(t.left, at)
	await t._grip(t.left, true)
	t.check("a hand takes the front door by its outside knob", door.holder == t.left)
	await t._swing(t.left, door, at, 75)
	t.check("pushed, it swings in with the hand (%.0f degrees)" % rad_to_deg(door.angle()), absf(rad_to_deg(door.angle()) - 75) < 6)
	var middle: Vector3 = (door.part as Node3D).global_transform * (door.part as MeshInstance3D).get_aabb().get_center()
	t.check("into the hall, not out onto the porch (its middle is %.2f m inside)" % (5.24 - middle.z), middle.z < 5.24)
	await t._grip(t.left, false)
	await t._frames(20)
	t.check("let go, it stays open (%.0f degrees)" % rad_to_deg(door.angle()), rad_to_deg(door.angle()) > 60)
	await t._go(t.left, t.left.global_position + back * 2.0)


# With the door open, the stick walks you from the step into the hall, and back out onto the step.
func _walk_in_and_out() -> void:
	var door: Door = t._holdable("front door", "front-hall")
	if door == null:
		return
	door.set_angle(deg_to_rad(95.0))
	var body: XRToolsPlayerBody = t.app.player.body
	var stick := Stick.new()
	body._movement_providers.append(stick)
	t.app.player.spawn(t.app.house.spawn_at, 0.0)
	await t._frames(20)
	stick.push = Vector2(0, t.app.player.walker.max_speed)
	for i in 600:
		await t.app.get_tree().physics_frame
		if body.global_position.z < 4.6:   # in the hall, short of the foot of the stairs
			break
	var at := body.global_position
	t.check("the stick walks you in through the front door to the hall (you are at %s)" % at, at.z < 4.6 and absf(at.y) < 0.03)
	stick.push = Vector2(0, -t.app.player.walker.max_speed)
	for i in 600:
		await t.app.get_tree().physics_frame
		if body.global_position.z > 6.7:
			break
	at = body.global_position
	t.check("and back out onto the front step (you are at %s)" % at, at.z > 6.7 and absf(at.y) < 0.03)
	stick.push = Vector2.ZERO
	body._movement_providers.erase(stick)
	stick.free()
	door.tidy()


# The lawn and the walk are two steps below the house floor. The stick walks you up the front steps
# onto the step by the door, and down again; off the edge of the step, you drop onto the lawn.
func _front_steps() -> void:
	var body: XRToolsPlayerBody = t.app.player.body
	var stick := Stick.new()
	body._movement_providers.append(stick)
	t.app.player.spawn(Vector3(5.64, -0.33, 8.6), 0.0)   # on the front walk, facing the house
	await t._frames(30)
	var at := body.global_position
	t.check("on the front walk you stand two steps down (%.2f m)" % at.y, absf(at.y + 0.33) < 0.03)
	stick.push = Vector2(0, t.app.player.walker.max_speed)
	for i in 400:
		await t.app.get_tree().physics_frame
		if body.global_position.z < 6.6:
			break
	at = body.global_position
	t.check("the stick walks you up the front steps (you are at %s)" % at, at.z < 6.6 and absf(at.y) < 0.03)
	stick.push = Vector2(0, -t.app.player.walker.max_speed)
	for i in 400:
		await t.app.get_tree().physics_frame
		if body.global_position.z > 8.2:
			break
	at = body.global_position
	t.check("and back down them to the walk (you are at %s)" % at, at.z > 8.2 and absf(at.y + 0.33) < 0.03)
	stick.push = Vector2.ZERO
	t.app.player.spawn(Vector3(3.0, -0.34, 9.5), 0.0)   # on the lawn, west of the walk
	await t._frames(30)
	at = body.global_position
	t.check("on the lawn you stand on the grass, not on the slab under the house (%.2f m)" % at.y, absf(at.y + 0.34) < 0.03)
	body._movement_providers.erase(stick)
	stick.free()


# The driveway is part of the yard (outdoors.also): you stand on it at the lawn's level, and the
# sidewalk leads from it round to the front walk.
func _driveway() -> void:
	var body: XRToolsPlayerBody = t.app.player.body
	var stick := Stick.new()
	body._movement_providers.append(stick)
	t.app.player.spawn(Vector3(13.3, -0.33, 12.4), PI / 2)   # on the drive where it meets the sidewalk, facing west
	await t._frames(30)
	var at := body.global_position
	t.check("on the drive you stand at the lawn's level, not on the slab under the house (%.2f m)" % at.y, absf(at.y + 0.33) < 0.03)
	t.check("and you are in the front yard", t.app.house.view.rooms_at(at + Vector3(0, 1.6, 0)) == [ROOM])
	stick.push = Vector2(0, t.app.player.walker.max_speed)
	for i in 900:
		await t.app.get_tree().physics_frame
		if body.global_position.x < 6.0:
			break
	at = body.global_position
	t.check("the sidewalk leads from the drive round to the front walk (you are at %s)" % at, at.x < 6.0 and absf(at.y + 0.33) < 0.03)
	# Cross from the last stepping stone, beside the garage and on either
	# side of the tree. Use the real walker in both directions.
	var drive: Node = t.app.weather.fall.drive
	for point: Vector2 in [Vector2(9.77, 6.8), Vector2(10.79, 4.6), Vector2(17.37, 5.2), Vector2(17.37, 9.9)]:
		# Begin at foot height. Dropping the body from the garage floor
		# height would mix falling onto the bank with walking across it.
		var start := Vector3(point.x, 0, point.y)
		start.y = drive.ground_at(start) + .01
		var west := start.x < 11.47
		var direction := 1.0 if west else -1.0
		var across := 11.85 if west else 16.0
		stick.push = Vector2.ZERO
		t.app.player.spawn(start, -direction * PI / 2)
		await t._frames(35)
		var lawn := body.global_position
		await t._frames(18)
		t.check("standing still beside the drive at %s" % lawn, body.global_position.distance_to(lawn) < .01)
		var biggest_step := 0.0
		for way: float in [direction, -direction]:
			var onto := way == direction
			var target := across if onto else lawn.x
			stick.push = Vector2(0, t.app.player.walker.max_speed * (1 if onto else -1))
			for frame in 180:
				var height := body.global_position.y
				await t.app.get_tree().physics_frame
				biggest_step = maxf(biggest_step, absf(body.global_position.y - height))
				if (body.global_position.x - target) * way >= 0:
					break
			at = body.global_position
			var expected: float = drive.floor_at(at.z) if onto else lawn.y
			t.check("walk %s the driveway at z %.2f without a detour (%s)" % ["onto" if onto else "off", start.z, at],
					absf(at.x - target) < .06 and absf(at.z - start.z) < .15 and absf(at.y - expected) < .03)
		t.check("no jolt crossing the lawn at z %.2f (%.3f m)" % [start.z, biggest_step], biggest_step < .025)
		stick.push = Vector2.ZERO
		await t._frames(5)
		var stopped := body.global_position
		await t._frames(18)
		t.check("let go on the return to %s and stay there" % stopped, body.global_position.distance_to(stopped) < .01)
	body._movement_providers.erase(stick)
	stick.free()


# From the start, the porch is drawn, and of the hall only the shut door's doorway. Open the door and
# the hall is drawn. From the hall, looking out of the open door, the porch is.
func _what_is_drawn() -> void:
	var view: RoomView = t.app.house.view
	var door: Door = t._holdable("front door", "front-hall")
	if not view.on or door == null:
		t.check("the porch is in the house's rooms", false)
		return
	t.check("the porch is one of the house's rooms, with a doorway to the hall", view.rooms.has(ROOM) and "front-hall" in view.neighbours(ROOM))
	var camera := Camera3D.new()
	camera.fov = 90.0
	t.add_child(camera)
	camera.make_current()
	door.set_angle(0.0)
	camera.look_at_from_position(t.app.house.spawn_at + Vector3(0, 1.6, 0), Vector3(5.64, 1.2, 5.48))
	await t._frames(3)
	view.settle()
	t.check("from the start, the porch is drawn", view.drawn.has("room " + ROOM))
	t.check("and the hall isn't, behind the shut door", not view.drawn.has("room front-hall"))
	camera.look_at_from_position(Vector3(5.64, 1.68, 5.18), Vector3(5.64, 1.68, 6.0))
	await t._frames(4)
	view.settle()
	t.check("a close look out through the viewer draws the porch with the door still shut",
			view.drawn.has("room " + ROOM) and absf(door.angle()) < .001)
	camera.look_at_from_position(t.app.house.spawn_at + Vector3(0, 1.6, 0), Vector3(5.64, 1.2, 5.48))
	door.set_angle(deg_to_rad(80.0))
	await t._frames(3)
	t.check("open the door and the hall is drawn", view.drawn.has("room front-hall"))
	camera.look_at_from_position(Vector3(5.4, 1.6, 2.8), Vector3(5.7, 1.1, 8.5))
	await t._frames(3)
	t.check("from the hall, the porch is drawn through the open door", view.drawn.has("room " + ROOM))
	t.app.head.make_current()
	camera.queue_free()
	await t._frames(2)
	door.tidy()


# A window's sky panel stands just outside the house wall. Out front, the porch is there, and the
# panel would stand on the lawn: a blue slab in front of the house, whenever its room is drawn through
# the open door. So the panels out there are hidden: the windows there are clear, and the yard is the view out.
func _no_sky_slabs() -> void:
	var view: RoomView = t.app.house.view
	var porch: AABB = view.rooms.get(ROOM, AABB())
	var hidden := []
	var shown := []
	for room: String in view.rooms:
		if room == ROOM:
			continue
		for mi: MeshInstance3D in t.app.house.get_node(room).find_children("*", "MeshInstance3D", true, false):
			if House.extras(mi).get("kind", "") == "sky" and porch.has_point(mi.global_transform * mi.get_aabb().get_center()):
				(shown if mi.is_visible_in_tree() else hidden).append("%s %s" % [room, mi.name])
	t.check("the sky panels of the front windows are hidden (%d: %s)" % [hidden.size(), ", ".join(hidden)], hidden.size() >= 5 and shown.is_empty())
	var living: Array = t.app.house.get_node("living-room").find_children("sky*", "MeshInstance3D", true, false)
	t.check("the living room's west window beside the fireplace is also clear to the side yard", living.all(func(mi: Node3D) -> bool: return not mi.is_visible_in_tree()))
	var bedroom: Array = t.app.house.get_node("parents-bedroom").find_children("sky*", "MeshInstance3D", true, false)
	t.check("the parents' west window looks past the chimney with no sky panel sticking out",
			bedroom.size() == 2 and bedroom.all(func(mi: Node3D) -> bool: return not mi.is_visible_in_tree()))
	var glass: Array = t.app.house.get_node(ROOM).find_children("glass*", "MeshInstance3D", true, false)
	# The bedroom's side sill shares the side sash batch. Check that
	# opening separately so a missing portal cannot hide a missing frame.
	var west := 0
	for i: int in view._windows_into.get(ROOM, []):
		var w: Dictionary = view.windows[i]
		if w.room == "parents-bedroom" and w.axis == 0 and w.out == -1:
			west += 1
	t.check("the new west bedroom sash opens onto the garden path", west == 1)
	var frames: Array = t.app.house.get_node(ROOM).find_children("* frame sill", "MeshInstance3D", true, false)
	var looked_in: int = view._windows_into.get(ROOM, []).size() - west
	t.check("each of the other %d porch windows is clear with its room looked into (%d), or has sky glass (%d), and those show" % [frames.size(), looked_in, glass.size()],
		frames.size() >= 8 and looked_in >= 5 and looked_in + glass.size() == frames.size() and glass.all(func(mi: Node3D) -> bool: return mi.is_visible_in_tree()))
	for i: int in view._windows_into.get(ROOM, []):   # no glass stands in a window that is looked into
		var corners: Array = view.windows[i].corners
		var hole := AABB(corners[0], corners[7] - corners[0]).grow(RoomView.WALLS)
		t.check("the %s's front window has no glass in it" % view.windows[i].room, not glass.any(func(mi: MeshInstance3D) -> bool: return hole.intersects(mi.global_transform * mi.get_aabb())))
	var door: Door = t._holdable("front door", "front-hall")
	var camera := Camera3D.new()
	camera.fov = 90.0
	t.add_child(camera)
	camera.make_current()
	door.set_angle(deg_to_rad(95.0))
	camera.look_at_from_position(Vector3(6.2, 1.6, 7.6), Vector3(4.6, 1.3, 4.2))   # on the step, the door open, looking in toward the living room
	await t._frames(3)
	t.check("on the step with the door open, the living room is drawn through the hall", view.drawn.has("room living-room"))
	t.app.head.make_current()
	camera.queue_free()
	await t._frames(2)
	door.tidy()


# From the street, or leaning out over the edge of the yard, the eye is still on the porch: its box
# reaches past the yard to the hedge across the street, and a step and a half past each side. Out of
# every room's box, the app would draw every room at once.
func _from_the_street() -> void:
	var view: RoomView = t.app.house.view
	for at: Vector3 in [Vector3(5.64, 1.6, 16.5), Vector3(5.64, 1.6, 21.0), Vector3(5.0, 1.4, 14.2), Vector3(-0.8, 1.4, 9.0), Vector3(11.1, 1.4, 9.0), Vector3(0.5, 1.4, 5.6)]:
		t.check("an eye at %s is on the porch" % at, view.rooms_at(at) == [ROOM])
	t.check("inside the house, the porch's box doesn't reach: not in the living room by its window", not ROOM in view.rooms_at(Vector3(2.1, 1.6, 4.9)))
	var camera := Camera3D.new()
	camera.fov = 90.0
	t.add_child(camera)
	camera.make_current()
	var ground_front := ["living-room", "dining-room"]   # ground-floor front windows visible at eye level from the front walk
	var upper_front := ["parents-bedroom", "bathroom", "maggies-room"]   # 2nd-storey windows (> 1.38 m above ground eye)
	var behind := ground_front + upper_front
	var far := ["kitchen", "kitchen-hallway", "rumpus-room", "garage", "basement", "half-bath", "lisas-room", "barts-room", "parents-bathroom", "tv-room"]
	var game: Dictionary = RoomView.WINDOW_TIERS[RoomView.GAME_TIERS]
	var fades := {}   # window_glass.gdshader's own defaults, which every pane keeps until set_window_tiers
	for key: String in ["fade_start", "fade_end", "graze_start", "high_start"]:
		var found := RegEx.create_from_string("uniform float %s = ([0-9.]+);" % key).search(RoomView.WINDOW_GLASS.code)
		fades[key] = float(found.get_string(1)) if found else -1.0
	t.check("window fades match the active distances and finish before culling (%s)" % fades,
		view.window_tiers == RoomView.GAME_TIERS and view.window_cull_dist > fades.fade_end
		and fades.keys().all(func(k: String) -> bool: return is_equal_approx(fades[k], game[k])))
	view.set_window_tiers("full")
	camera.look_at_from_position(Vector3(5.64, 1.6, 16.5), Vector3(5.64, 2.4, 5.0))   # in the street, looking at the house
	await t._frames(3)
	view.settle()
	var full_rooms: Array = view.drawn.keys().filter(func(k: String) -> bool: return k.begins_with("room "))
	t.check("from the street, with the unlimited comparison level, all 5 front rooms are drawn as themselves and none is painted (%s)" % ", ".join(full_rooms),
		behind.all(func(r: String) -> bool: return view.drawn.has("room " + r)) and view.impostor_rooms.is_empty())
	view.set_window_tiers(RoomView.GAME_TIERS)
	# Mid-yard on the front walk (~5.0 m from the front windows): ground-floor window rooms draw in 3D without chaining
	# into 2nd-hop interior arches, while 2nd-storey windows above eye level use 1-quad 3D Stereoscopic Interior Mapping.
	camera.look_at_from_position(Vector3(5.64, 1.6, 10.2), Vector3(5.64, 2.4, 5.0))
	await t._frames(3)
	view.settle()
	var walk_rooms: Array = view.drawn.keys().filter(func(k: String) -> bool: return k.begins_with("room "))
	t.check("from the front walk, ground-floor window rooms draw in 3D while 2nd-storey windows use 1-quad 3D Interior Mapping without 2nd-hop chaining (%s)" % ", ".join(walk_rooms),
		view.drawn.has("room " + ROOM) and ground_front.all(func(r: String) -> bool: return view.drawn.has("room " + r)) and upper_front.all(func(r: String) -> bool: return not view.drawn.has("room " + r) and view.impostor_rooms.has(r)) and not far.any(func(r: String) -> bool: return view.drawn.has("room " + r)))
	t.check("glimpsing upstairs windows from the yard keeps their indoor script workers asleep", not view.awake.has("maggies-room"))

	# Out in the street (> 6.8 m from the front windows, walking down Evergreen Terrace): 3D interior rooms
	# cull to zero while all 5 front windows switch seamlessly to 1-quad 3D Stereoscopic Interior Mapping.
	camera.look_at_from_position(Vector3(5.64, 1.6, 16.5), Vector3(5.64, 2.4, 5.0))   # in the street, looking at the house
	await t._frames(3)
	view.settle()
	var rooms: Array = view.drawn.keys().filter(func(k: String) -> bool: return k.begins_with("room "))
	var street_panes := 0
	for r: String in behind:
		for pmi: MeshInstance3D in t.app.house.get_node(r).find_children("pane_surface", "MeshInstance3D", true, false):
			if pmi.is_visible_in_tree() and (pmi.layers & camera.cull_mask) != 0:
				street_panes += 1
	t.check("from the street (> 8.5 m), 0 interior rooms draw in 3D while all 5 front windows stay visible via 1-quad 3D Interior Mapping (rooms=%s, impostors=%d, panes=%d)" % [
		", ".join(rooms), view.impostor_rooms.size(), street_panes],
		rooms == ["room " + ROOM] and behind.all(func(r: String) -> bool: return view.impostor_rooms.has(r)) and not far.any(func(r: String) -> bool: return view.drawn.has("room " + r)) and street_panes >= 5)
	view.set_window_tiers(RoomView.GAME_TIERS)
	t.app.head.make_current()
	camera.queue_free()
	await t._frames(2)


# The yard ends at the kerb: the stick walks you down the front walk and stops you there. You don't
# walk out into the street.
func _kept_in_the_yard() -> void:
	var body: XRToolsPlayerBody = t.app.player.body
	var stick := Stick.new()
	body._movement_providers.append(stick)
	t.app.player.spawn(Vector3(5.64, -0.33, 9.5), 0.0)   # on the front walk, facing the house
	await t._frames(30)
	stick.push = Vector2(0, -t.app.player.walker.max_speed)   # backwards, toward the street
	for i in 300:
		await t.app.get_tree().physics_frame
	var at := body.global_position
	t.check("walking toward the street, you stop at the kerb (you are at %s)" % at, at.z > 12.5 and at.z < 13.6 and absf(at.y + 0.33) < 0.05)
	stick.push = Vector2.ZERO
	body._movement_providers.erase(stick)
	stick.free()


func _mailbox_and_birdbath() -> void:
	var door: Hinge = t._holdable("moving mailbox door", ROOM)
	var flag: Hinge = t._holdable("moving mailbox flag", ROOM)
	var paper: Carried = t._holdable("Loose morning newspaper", ROOM)
	t.check("the curbside mailbox has its hinged front door, pivoting red flag and rolled morning newspaper",
			door != null and flag != null and paper != null)
	if door != null and flag != null:
		var reach := (door.part as MeshInstance3D).visibility_range_end
		t.check("a closed mailbox hides its paper even from the far sidewalk", reach == 0.0 or reach > 16.0)
		door.set_angle(door.high * 0.85)
		flag.set_angle(flag.high * 0.9)
		await t._frames(4)
		t.check("the mailbox door folds down and its red flag pivots upright", door.angle() > deg_to_rad(70.0) and flag.angle() > deg_to_rad(70.0))
	# Its post is wood and knocks as wood; the box on it is still galvanized metal.
	var post := t.app.house.get_node(ROOM).find_child("mailbox", false, false) as MeshInstance3D
	var hood := post.find_child("mailbox hood", true, false) as MeshInstance3D if post else null
	var heard := {}
	for part: MeshInstance3D in [post, hood]:
		if part == null:
			continue
		var middle := part.global_transform * part.get_aabb().get_center()
		var ray := PhysicsRayQueryParameters3D.create(middle + Vector3(0.3, 0, 0), middle, Layers.HAND_WORLD)
		var hit := post.get_world_3d().direct_space_state.intersect_ray(ray)
		heard[part] = Matter.knock_on(hit.collider, hit.shape) if hit else ""
	t.check("a knock on the mailbox's post sounds of wood (%s), on its box of metal (%s)" % [heard.get(post), heard.get(hood)],
			heard.get(post) == "door_knock" and heard.get(hood) == "knock_metal")
	var bath_found := false
	for v: Vessel in t.get_tree().get_nodes_in_group(Vessel.GROUP):
		if t._in_room(v, ROOM) and v.get_parent().name == &"birdbath":
			bath_found = true
			v.water = 0.15
			await t._frames(2)
			t.check("the stone birdbath on the front lawn catches and holds water (%.2f L)" % v.water, v.water > 0.05)
			v.water = 0.0
			break
	t.check("the front lawn has its stone birdbath vessel", bath_found)
	t.app.house.tidy()
	await t._frames(3)


func _window_streaks_door_panels_and_hand_shadow() -> void:
	var house: House = t.app.house
	# 1. Every windowed indoor room + the front porch's landing window + the patio door carry cartoon glass panes.
	var windowed_rooms := ["living-room", "dining-room", "barts-room", "parents-bedroom", "parents-bathroom",
		"bathroom", "half-bath", "stairwell", "rumpus-room", "maggies-room", "lisas-room", "kitchen", "tv-room"]
	var missing_panes: Array[String] = []
	for r: String in windowed_rooms:
		var rnode := house.get_node_or_null(r)
		if rnode == null or rnode.find_children("pane_surface", "MeshInstance3D", true, false).is_empty():
			missing_panes.append(r)
	var bare_streaked := true
	for r: String in ["living-room", "dining-room", "barts-room", "stairwell"]:
		var surf := house.get_node(r).find_child("pane_surface", true, false) as MeshInstance3D
		var sm := surf.material_override as ShaderMaterial if surf else null
		if sm == null or float(sm.get_shader_parameter("draw_streaks")) < 0.5:
			bare_streaked = false
	t.check("every window across the house carries its Simpsons cartoon glass & 3D interior-mapping pane (missing=%s, bare_streaks=%s)" % [
		missing_panes, bare_streaked], missing_panes.is_empty() and bare_streaked)

	# 2. A smooth entrance with a real hole, a one-way pane and a moving ring.
	var front: Door = t._holdable("front door", "front-hall")
	var front_lines: MeshInstance3D = null
	if front != null and front.part != null:
		front_lines = front.part.find_child("Lines", false, false) as MeshInstance3D
	var line_tris := 0
	if front_lines != null and front_lines.mesh != null and front_lines.mesh.get_surface_count() > 0:
		line_tris = front_lines.mesh.get_faces().size() / 3
	var lens := front.part.find_child("front viewer glass", true, false) as MeshInstance3D if front else null
	t.check("the inked leaf carries a centred viewer above its ring", lens != null and line_tris >= 32
			and absf(lens.global_position.x - 5.64) < .001 and absf(lens.global_position.y - 1.68) < .001)
	t.check("the front door has its sculpted eagle knocker ring", front != null and front.knocker != null)
	if front != null and front.knocker != null:
		var heard_knocks := [0]
		var on_knock := func(_hard: float): heard_knocks[0] += 1
		front.knocked.connect(on_knock)
		front.knocker.lift_to(deg_to_rad(65.0))
		await t._frames(48)
		front.knocked.disconnect(on_knock)
		t.check("lifting and releasing the brass eagle knocker drops it onto the strike stud and knocks (%d)" % heard_knocks[0],
				heard_knocks[0] >= 1 and front.knocker.angle < 0.02)
		await _knocker_strength_and_carry(front)

	# 3. No floating contact-shadow smudge quads are attached to the VR hands on doors or walls.
	t.check("VR hands have no floating door/wall contact shadow quads", t.app.player.hand_shadows.is_empty())


# The knocker: louder the harder it falls, and with the front door latched, heard in the hall from the
# door's inside face as well as on the porch, carrying as far as the doorbell does.
func _knocker_strength_and_carry(front: Door) -> void:
	var walls := t.get_tree().get_first_node_in_group(SoundWalls.GROUP) as SoundWalls
	var heard: Array = []   # [the room it plays in, its reach] for each knocker sound, read once it is placed
	var listen := func(node: Node) -> void:
		if node is AudioStreamPlayer3D and node.stream != null and node.stream.resource_path.get_file().begins_with("door_knocker"):
			(func() -> void: heard.append([walls.room_of(node.global_position) if walls else "", node.unit_size])).call_deferred()
	var loudest := [-INF]   # the loudest knock of a drop: a hard one bounces and knocks again, quieter
	var on_knock := func(_hard: float) -> void: loudest[0] = maxf(loudest[0], front.knocker.last_loud)
	front.set_angle(0.0)
	await t._frames(4)
	t.get_tree().node_added.connect(listen)
	front.knocked.connect(on_knock)
	front.knocker.lift_to(deg_to_rad(12.0))
	await t._frames(40)
	var light: float = loudest[0]
	var light_heard := heard.duplicate()
	loudest[0] = -INF
	front.knocker.lift_to(deg_to_rad(80.0))
	await t._frames(40)
	var heavy: float = loudest[0]
	front.knocked.disconnect(on_knock)
	t.get_tree().node_added.disconnect(listen)
	t.check("a full drop of the knocker is much louder than a little one (%.1f dB vs %.1f dB)" % [heavy, light], heavy > light + 6.0)
	# Both as heard 3 m away (volume and reach, as Godot works it out). A firm rap of the knuckles, 1.5 m/s,
	# plays at door.gd's own level for it.
	var knocker_3m := heavy + linear_to_db(Sounds.CARRY["door_knocker"] / 3.0)
	var firm := clampf((1.5 - Door.KNOCK_SPEED) / (Door.KNOCK_HARD - Door.KNOCK_SPEED), 0.0, 1.0)
	var knuckles_3m := lerpf(-14.0, 0.0, firm) - 6.0 + linear_to_db(Sounds.REACH / 3.0)
	t.check("a full drop of the knocker is louder than a firm knuckle rap (%.1f dB vs %.1f dB at 3 m)" % [knocker_3m, knuckles_3m], knocker_3m > knuckles_3m + 6.0)
	var rooms := light_heard.map(func(h: Array) -> String: return h[0])
	t.check("the latched front door sounds on both faces: the strike on the porch, the leaf in the hall (%s)" % [rooms],
			front.body.freeze and rooms.size() == 2 and rooms.has("front-hall") and rooms.has("front-porch"))
	t.check("the knocker carries round the house like the doorbell",
			not heard.is_empty() and heard.all(func(h: Array) -> bool: return h[1] >= 5.0))
	# The door shuts at the inside of its wall, so a knuckle rap on its outside face is nearer the hall's
	# box than the porch's. It is still the porch's sound: the shut leaf divides the doorway.
	if walls:
		var mid := front.body.global_transform * front._box.get_center()
		var face := Basis(front._axis, front.angle()) * front._face
		var out := walls.room_of(mid + face * 0.04)
		var into := walls.room_of(mid - face * 0.04)
		t.check("a rap on the shut front door is heard on the side it was knocked (outside: %s, inside: %s)" % [out, into],
				out == "front-porch" and into == "front-hall")


# With clips somebody in the hall answers the bell, once, then keeps quiet for a while. The knocker and a rap are
# answered too. Five quick rings jam the bell. Opening the door silences whoever talks.
func _somebody_answers() -> void:
	var bell: Node = t._behaviour("doorbell (doorbell)")
	var button: PushButton = t._button("moving doorbell button", ROOM)
	var door: Door = t._holdable("front door", "front-hall")
	if bell == null or bell.front == null:
		t.check("the bell knows the front door", false)
		return
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
	bell.tidy()
	await t._press(button)
	await t._frames(60)
	t.check("without episodes nobody answers the bell", bell.voices.values().all(func(v: Node) -> bool: return not v.talking() and not v.has_clips()))
	door.knocked.emit(1.0)
	t.check("nor a knock", not bell._speaking() and not bell.voices.knock.talking() and not bell.voices.answer.talking())
	for title: String in bell.voices:
		bell.voices[title].lend([CLIP, CLIP])
	bell.tidy()
	var answer: Node = bell.voices.answer
	await t._press(button)
	await t._frames(50)
	t.check("the dong comes first, then somebody", answer.talking() and not answer.player.playing)
	t.check("in the hall", await _begins(t, answer, 1) and answer.player.global_position.z < 5.24)
	t.check("the shut door is between you", t.app.house.walls.heard_db(answer.player) < answer.player.volume_db - 10.0)
	# The street is loud, so at the push each voice has to be about as loud as those behind the town's open doors.
	var push := button.part.global_position
	var stood: Vector3 = t.app.head.global_position
	t.app.player.spawn(Vector3(push.x - 0.2, push.y - 1.15, push.z + 0.7), 0.0)
	await t._frames(4)
	var reach := {}
	for title: String in bell.voices:
		var voice: Node = bell.voices[title]
		reach[title] = snappedf(t.app.house.walls.heard_db(voice.player) - voice.player.volume_db + voice.loud, 0.1)   # one that has not spoken yet stands at 0
	t.check("and yet they are heard above the street (dB at the push: %s)" % reach, reach.size() == 3 and reach.values().all(func(db: float) -> bool: return db > -6.0 and db < 2.0))
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
	await t._frames(4)
	await _quiet(t, answer)
	await t._press(button)
	await t._frames(60)
	t.check("the next ring is only the bell", not answer.talking())
	bell._quiet_until = 0.0
	door.knocked.emit(0.1)
	t.check("later a soft knock brings the next answer", await _begins(t, answer, 2))
	await t._press(button)
	await t._frames(60)
	t.check("a ring while they talk silences them, and brings nobody else", not answer.talking() and await _quiet(t, answer))
	bell._quiet_until = 0.0
	door.knocked.emit(0.2)
	door.knocked.emit(0.9)
	t.check("hard knocking has its own answer", bell.voices.knock.talking() and not answer.talking() and await _begins(t, bell.voices.knock, 1))
	await _quiet(t, bell.voices.knock)
	bell.tidy()
	var chimed: int = bell.rang
	for i in 5:
		bell._ding(null)
		await t._frames(4)
		bell._dong()
	t.check("five quick rings jam it: the fifth is the clip's own bell", bell.rang == chimed + 4 and await _begins(t, bell.voices.stuck, 1) and not answer.talking())
	bell._ding(null)
	t.check("the next press brings the end of that", bell.rang == chimed + 4 and await _begins(t, bell.voices.stuck, 2))
	await _quiet(t, bell.voices.stuck)
	bell.tidy()
	door.knocked.emit(0.1)
	await _begins(t, answer, 1)
	door.set_angle(0.6)
	await t._frames(4)
	t.check("opening the door silences them", not answer.talking() and await _quiet(t, answer))
	bell._quiet_until = 0.0
	door.knocked.emit(0.1)
	t.check("nobody calls out through an open door", not answer.talking())
	door.tidy()
	await t._frames(4)
	door.knocked.emit(0.1)
	await _begins(t, answer, 2)
	bell.tidy()
	t.check("tidying silences them", not answer.talking() and await _quiet(t, answer))
	for voice: Node in bell.voices.values():
		voice.lend([])
	bell.chime.tidy()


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
