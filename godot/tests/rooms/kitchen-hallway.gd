# The kitchen hallway's own test, run by tests/test_house.gd (see README.md here): its two doors, the walls
# round the basement stairs, the broom and the mop in the closet, the light switch and its ceiling lamp, and the stairs down to the
# basement with the light at their foot.
extends RefCounted

const ROOM := "kitchen-hallway"
const WALK_X := 10.355   # centre between the stairwell and the east wall


func run(t: Node) -> void:
	_floor_ink(t)
	await _doors(t)
	await _broom_and_mop(t)
	await _lights(t)
	await _basement_light(t)
	await _walkway(t)
	await _stairs(t)


# The basement lining used to draw an L through the carpet, even with the
# door shut. Check the actual baked lines, including both sides of the arches.
func _floor_ink(t: Node) -> void:
	var kitchen_to_garage := Rect2(8.82, 0.5, 2.32, 0.7)
	var rumpus := Rect2(10.82, 3.25, 0.36, 0.9)
	var stray := []
	var lip := false
	for room in [ROOM, "basement", "kitchen", "garage", "rumpus-room"]:
		if not t.app.house.has_node(room):
			continue
		var lines: MeshInstance3D = t.app.house.get_node(room + "/Lines")
		var points: PackedVector3Array = lines.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, points.size(), 4):   # each strip has two vertices at each end
			var a := lines.global_transform * points[i]
			var b := lines.global_transform * points[i + 2]
			# Include both the recessed lid and the underside of each 2 cm threshold.
			var top := maxf(a.y, b.y)
			if top < -0.021 or top > 0.001:
				continue
			var edge := Rect2(Vector2(a.x, -a.z), Vector2.ZERO).expand(Vector2(b.x, -b.z)).grow(0.001)
			if kitchen_to_garage.intersects(edge) or rumpus.intersects(edge):
				stray.append([room, a, b])
			if room == ROOM and absf(top) < 0.001 and edge.has_point(Vector2(9.43, 4.0)):
				lip = true
	t.check("no ink across the carpet or either arch (%s)" % [stray], stray.is_empty())
	t.check("the true edge of the stair opening still has ink", lip)


# Each door, taken by its knob on this side and swung, opens; let go nearly shut, it latches again.
func _doors(t: Node) -> void:
	for name in ["moving broom closet door", "moving basement door"]:
		var door: Door = t._holdable(name, ROOM)
		t.check("the hallway has a %s that is a door" % name, door != null)
		if door == null:
			continue
		t.check("the %s has a knob and stops the body" % name, not door.knobs.is_empty() and door.body.collision_layer & Layers.DOORS != 0)
		t.check("the %s starts shut and latched" % name, absf(door.angle()) < 0.001 and door.body.freeze)
		var knob: Node3D = door.knobs.filter(func(k: Node3D) -> bool: return String(k.name).ends_with("knob"))[0]
		var at := knob.global_position
		var latched := []
		door.shut.connect(func(): latched.append(true))
		var away := (at - door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb().get_center()).normalized()
		await t._go(t.left, at + away * 0.25)
		await t._go(t.left, at)
		await t._grip(t.left, true)
		t.check("a hand takes the %s by its knob" % name, door.holder == t.left)
		var wide := minf(50.0, rad_to_deg(door.high) - 5.0)
		await t._swing(t.left, door, at, wide)
		t.check("the %s swings open with the hand (%.0f degrees)" % [name, rad_to_deg(door.angle())], absf(rad_to_deg(door.angle()) - wide) < 6)
		await t._swing(t.left, door, at, 3, wide)
		await t._grip(t.left, false)
		await t._frames(40)
		t.check("let go nearly shut, the %s latches (%.1f degrees)" % [name, rad_to_deg(door.angle())], not latched.is_empty() and absf(door.angle()) < 0.01)
		await t._go(t.left, t.left.global_position + Vector3(0, 0.3, 0) - away * 0.3)

	# Opened all the way, each door stops short of the walls: its joint's limit is all that stops it.
	await _wide_open_clear(t)

	# The basement stairs are shut in by walls, floor to ceiling, with the one door at their head: no open
	# rail to look over, and no back door (the hall has no outside wall).
	var room: Node = t.app.house.get_node(ROOM)
	t.check("the hallway has no stair rail and no back door",
		room.find_child("stair rail*", true, false) == null and room.find_child("back yard*", true, false) == null)
	await _stairwell_walls(t)


# The walls round the basement stairs, felt with rays as the body and hands feel them. The build fuses
# touching wall blocks into one mesh so no fake seam line is drawn (build_room.merge_coplanar_walls), and
# that piece keeps whichever block's name sorts first, so the stairwell wall is found by where it is, not
# by its name. A ray through each face of it, at its foot, its middle and up by the ceiling, must stop at
# that face, from outside and from inside the well, both on the body's layer (WORLD) and on the layer
# hands and loose things meet (HAND_WORLD). A missing wall, a gap in it or one that isn't solid lets a ray through.
func _stairwell_walls(t: Node) -> void:
	await t.get_tree().physics_frame   # asked in the physics step, where the space is up to date
	var space: PhysicsDirectSpaceState3D = t.app.house.get_world_3d().direct_space_state
	var west := 9.08   # the hallway's west wall, in the house's x. North is -z
	var heights := [0.05, 1.2, 2.42]   # at the floor (its skirting), its middle, and just under the 2.44 m ceiling
	# The stairwell wall (room x 0 to 0.75, north 1.38 to 4.06) is 6 cm thick round its south end and east
	# side. Its skirting stands 1.5 cm proud at the floor, so a ray that low may stop on that instead.
	# [what, ray from, ray to, where it must stop along the ray's way]
	var rays := []
	for x in [0.02, 0.37, 0.72]:   # its south end, from the west wall to the corner
		rays.append(["south end, from the hallway", Vector3(west + x, 0, -1.2), Vector3(west + x, 0, -1.6), -1.38])
	for x in [0.07, 0.37, 0.67]:
		rays.append(["south end, from inside the well", Vector3(west + x, 0, -1.6), Vector3(west + x, 0, -1.2), -1.44])
	for north in [1.4, 2.7, 4.04]:   # its east side, from the corner to the landing (from 5 cm off it: the ceiling lamp hangs over the walkway)
		rays.append(["east side, from the walkway", Vector3(west + 0.8, 0, -north), Vector3(west + 0.6, 0, -north), west + 0.75])
	for north in [1.6, 2.7, 3.9]:
		rays.append(["east side, from inside the well", Vector3(west + 0.55, 0, -north), Vector3(west + 0.92, 0, -north), west + 0.69])
	# The walls opposite the stair enclosure leave a 1.05 m passage and a 0.90 m turn.
	rays.append(["passage east wall", Vector3(WALK_X, 0, -2.0), Vector3(west + 2.0, 0, -2.0), west + 1.8])
	rays.append(["landing north wall", Vector3(west + 0.2, 0, -4.5), Vector3(west + 0.2, 0, -5.1), -4.96])
	var missed := []
	for r: Array in rays:
		var from: Vector3 = r[1]
		var to: Vector3 = r[2]
		var along := 2 if absf(to.z - from.z) > 0.01 else 0   # the axis the ray runs along
		for h: float in heights:
			for layer: int in [Layers.WORLD, Layers.HAND_WORLD]:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP * h, to + Vector3.UP * h, layer))
				var off := absf(hit.position[along] - float(r[3])) if hit else INF
				if off > (0.02 if h < 0.1 else 0.003) or not hit.collider is StaticBody3D:
					missed.append("%s at %.2f m up on %s (%s)" % [r[0], h, "WORLD" if layer == Layers.WORLD else "HAND_WORLD", "stopped at %s" % hit.position if hit else "went through"])
	t.check("the stair enclosure, passage and landing walls meet body and hands at the expected positions (open: %s)" % [missed],
		missed.is_empty())

	# The basement door's frame (its east jamb up to 2.03 m, its header above) is set in the stairwell
	# wall's east side, flush with its north face. Rays from the landing, every millimetre across where the
	# frame meets that side, must all stop on that face: a gap there, however thin, would let one through.
	for part: Array in [["basement door jamb east", 1.0], ["basement door header", 2.25]]:
		var gaps := []
		for mm in range(-12, 13):   # the jamb ends and the wall's east side begins at room x 0.69
			var x := west + 0.69 + mm * 0.001
			for layer: int in [Layers.WORLD, Layers.HAND_WORLD]:
				var from := Vector3(x, part[1], -4.3)
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 0, 0.6), layer))
				if not hit or absf(hit.position.z + 4.06) > 0.003 or not hit.collider is StaticBody3D:
					gaps.append("x %.3f on %s" % [x, "WORLD" if layer == Layers.WORLD else "HAND_WORLD"])
		t.check("the stairwell wall meets the %s with no gap (open: %s)" % [part[0], gaps], gaps.is_empty())


# The basement door swung to its limit: its leaf and its far knob stay off the west wall. Then it is shut again.
func _wide_open_clear(t: Node) -> void:
	var west := 9.08          # the hallway's west wall, in the house's x
	var door: Door = t._holdable("moving basement door", ROOM)
	door.set_angle(door.high)
	await t._frames(2)
	var leaf := door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb()
	var nearest := leaf.position.x
	for k: Node3D in door.knobs:
		nearest = minf(nearest, k.global_position.x - 0.028)
	t.check("opened to its limit (%.0f degrees), the basement door and its knobs stay off the west wall (%.3f m)" % [rad_to_deg(door.high), nearest - west],
		rad_to_deg(door.high) <= 90.0 and nearest > west)
	door.set_angle(0)
	await t._frames(2)


# The closet door opened, the mop and then the broom come out in a hand, head and all, and fall when let go.
# The mop stands in front of the broom, between it and the door, so it comes out first here; the other
# way round is checked after (_broom_past_mop).
func _broom_and_mop(t: Node) -> void:
	var closet: Door = t._holdable("moving broom closet door", ROOM)
	if closet:
		closet.set_angle(closet.high)
		await t._frames(5)
	for name in ["mop", "broom"]:
		var thing: Carried = t._holdable("Loose " + name, ROOM)   # a loose thing's body is kept apart from its room
		t.check("the %s is a thing to carry" % name, thing != null)
		if thing == null:
			continue
		t.check("the %s is carried as one thing with its head (%.2f m long)" % [name, thing.box.size.y], thing.box.size.y > 1.2)
		var grip := thing.body.global_transform * (thing.box.get_center() + Vector3(0, 0.25, 0))
		await t._go(t.left, grip + Vector3(0, 0, -0.4))
		await t._go(t.left, grip)
		await t._grip(t.left, true)
		t.check("a hand takes the %s" % name, thing.holder == t.left)
		await t._go(t.left, grip + Vector3(0, 0.05, -0.35), 20)   # out of the closet, north into the hallway
		await t._go(t.left, grip + Vector3(0.3, 0.3, -0.6), 20)
		var out := thing.body.global_transform * thing.box.get_center()
		t.check("the %s comes out of the closet with the hand (its middle is %.2f m north of the wall)" % [name, -out.z], -out.z > 0.3)
		await t._grip(t.left, false)
		await t._frames(300)   # it can lean on the wall for a moment before it tips over
		var rests := thing.body.global_transform * thing.box.get_center()
		t.check("let go, the %s falls and comes to rest on this floor, by the hallway, not down the basement stairs (its middle is at %s)" % [name, rests],
			rests.y < out.y - 0.2 and _rests_by_hallway(t, rests) and thing.body.linear_velocity.length() < 0.2)
		await t._go(t.left, t.left.global_position + Vector3(-0.3, 0.3, 0))
		t.check("the %s is wood, and lands like wood" % name, thing.kind == Matter.KINDS["wood"])

	# Tidying stands them back in the closet, where they started.
	t.app.house.tidy()
	await t._frames(2)
	await _broom_past_mop(t, closet)
	t.app.house.tidy()
	await t._frames(2)
	for name in ["broom", "mop"]:
		var thing: Carried = t._holdable("Loose " + name, ROOM)
		if thing == null:
			continue
		var home := thing.body.global_transform * thing.box.get_center()
		var inside := AABB(Vector3(9.08, 0.0, -0.25), Vector3(0.29, 2.1, 0.25))   # inside the broom closet
		t.check("tidying stands the %s back in the broom closet (%s)" % [name, home], inside.has_point(home) and thing.body.freeze)


# The broom taken first and pulled straight out, through where the mop stands in front of it: it pushes
# the mop out ahead of it, no faster than the hand moves, and the mop falls in the hallway. A held thing
# chases the hand as fast as it must to close the gap in one step, so the broom, held back by the mop
# while the hand went on, used to shove it at up to 12 m/s and fling it 9 m/s down the hall onto the
# basement stairs' wall (Carried.NUDGES).
func _broom_past_mop(t: Node, closet: Door) -> void:
	if closet:
		closet.set_angle(closet.high)
		await t._frames(5)
	var broom: Carried = t._holdable("Loose broom", ROOM)
	var mop: Carried = t._holdable("Loose mop", ROOM)
	if broom == null or mop == null:
		return
	var grip := broom.body.global_transform * (broom.box.get_center() + Vector3(0, 0.25, 0))
	await t._go(t.left, grip + Vector3(0, 0, -0.4))
	await t._go(t.left, grip)
	await t._grip(t.left, true)
	t.check("a hand takes the broom from behind the mop", broom.holder == t.left)
	var from: Vector3 = t.left.global_position
	var fastest := 0.0
	for i in 20:   # out of the closet, north into the hallway, as above: about 1.3 m/s
		t.left.global_position = from.lerp(grip + Vector3(0, 0.05, -0.35), (i + 1) / 20.0)
		await t.get_tree().physics_frame
		fastest = maxf(fastest, mop.body.linear_velocity.length())
	await t._grip(t.left, false)
	await t._frames(150)
	var mop_at := mop.body.global_transform * mop.box.get_center()
	t.check("pulled out past the mop, the broom pushes it no faster than the hand (%.1f m/s at most), and it comes to rest by the hallway (%s)" % [fastest, mop_at],
		fastest < 3.0 and _rests_by_hallway(t, mop_at) and mop.body.linear_velocity.length() < 0.2)
	await t._go(t.left, t.left.global_position + Vector3(-0.3, 0.3, 0))


# A fingertip on the light switch darkens the hallway, and the ceiling lamp goes out with it.
func _lights(t: Node) -> void:
	var switch: Node = null
	var lamp: Node = null
	for b: Node in t.app.house.behaviours:
		if _is(b, "lamp") and b.prop.name == "ceiling lamp" and t._in_room(b.prop, ROOM):
			lamp = b
		if _is(b, "light_switch") and t._in_room(b.plate, ROOM):
			switch = b
	t.check("the hallway has a light switch and a ceiling lamp", switch != null and lamp != null)
	if switch == null or lamp == null:
		return
	t.check("the hallway's ceiling lamp starts lit", lamp.on)
	var at: Vector3 = switch.touch.points["switch"]
	var off := at + Vector3(0.2, 0, 0)   # back off the wall, into the hallway
	PushButton.fake_tips = [[at, at]]   # nothing tracks the fake hand, so the switch is told where its fingertip is
	await t._frames(3)
	PushButton.fake_tips = [[off, off]]
	await t._frames(3)
	t.check("a fingertip on the light switch darkens the hallway, and the ceiling lamp goes out", not switch.on and not lamp.on)
	await t.get_tree().create_timer(TouchPoints.QUIET + 0.1).timeout
	PushButton.fake_tips = [[at, at]]
	await t._frames(3)
	PushButton.fake_tips = []
	await t._frames(3)
	t.check("touched again, it lights it again", switch.on and lamp.on)


# The light at the foot of the basement stairs: its pull chain switches the basement's lights.
func _basement_light(t: Node) -> void:
	var chain: PushButton = t._button("moving pull chain", "basement")
	t.check("the basement has a light with a pull chain", chain != null)
	if chain == null:
		return
	var lamp: Node = null
	for b: Node in t.app.house.behaviours:
		if _is(b, "lamp") and b.prop.name == "ceiling light" and t._in_room(b.prop, "basement"):
			lamp = b
	await t._press(chain)
	t.check("pulled, the basement light goes out", lamp != null and not lamp.on)
	await t._press(chain)
	t.check("pulled again, it comes back on", lamp != null and lamp.on)


# The walkway beside the walled stairs: the stick walks it end to end, and the stairwell wall stops the
# body from the walkway side and from the kitchen arch end. Nothing gets onto the stairs but by the door.
func _walkway(t: Node) -> void:
	var body: XRToolsPlayerBody = t.app.player.body
	var stick = load("res://tests/test_house.gd").Stick.new()   # the house test's stick
	body._movement_providers.append(stick)
	var speed: float = t.app.player.walker.max_speed
	var face := 9.08 + 0.765   # the wall's skirting on the walkway side, in the house's x
	# [what, start x, start north, facing, push, a test of where you end up (x, north, up)]
	var walks := [
		["the stick walks you the length of the walkway beside the stairwell, south to north", WALK_X, 0.8, 0.0, Vector2(0, speed),
			func(x: float, north: float, up: float) -> bool: return north > 4.5 and absf(x - WALK_X) < 0.05 and absf(up) < 0.05],
		["pushed at the stairwell wall from the walkway, you stay in the walkway", WALK_X, 2.7, PI, Vector2(speed, 0),
			func(x: float, north: float, up: float) -> bool: return x > face and absf(up) < 0.05],
		["walking north from the kitchen arch, the stairwell wall's south end stops you", 9.43, 0.8, 0.0, Vector2(0, speed),
			func(x: float, north: float, up: float) -> bool: return north < 1.365 and absf(up) < 0.05],
	]
	for w: Array in walks:
		t.app.player.spawn(Vector3(w[1], 0, -w[2]), w[3])
		await t._frames(20)
		stick.push = w[4]
		await t._frames(240)
		stick.push = Vector2.ZERO
		var at := body.global_position
		t.check("%s (you are at x %.2f, north %.2f, up %.2f)" % [w[0], at.x, -at.z, at.y], w[5].call(at.x, -at.z, at.y))
	body._movement_providers.erase(stick)
	stick.free()
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)


# The stick walks the body from the hallway, through the open basement door, down the stairs to the
# basement floor, and back up. Shut, the basement door stops it at the top.
func _stairs(t: Node) -> void:
	var body: XRToolsPlayerBody = t.app.player.body
	var stick = load("res://tests/test_house.gd").Stick.new()   # the house test's stick
	body._movement_providers.append(stick)
	var door: Door = t._holdable("moving basement door", ROOM)
	# Stay facing south. Strafe out through the kitchen arch, back up the
	# passage and turn the corner onto the landing without respawning.
	t.app.player.spawn(Vector3(8.45, 0, -0.75), PI)
	await t._frames(20)
	for target: Vector2 in [Vector2(WALK_X, 0.75), Vector2(WALK_X, 4.51), Vector2(9.43, 4.51)]:
		for i in 500:
			var delta := target - Vector2(body.global_position.x, -body.global_position.z)
			if delta.length() < 0.02:
				break
			stick.push = (-delta * 6.0).limit_length(t.app.player.walker.max_speed)
			await t.get_tree().physics_frame
		stick.push = Vector2.ZERO
		await t._frames(10)
		var feet := body.global_position
		t.check("the stick reaches %s on level floor from the kitchen (%s)" % [target, feet],
			feet.distance_to(Vector3(target.x, 0, -target.y)) < 0.05)
	stick.push = Vector2(0, t.app.player.walker.max_speed)
	await t._frames(120)
	var at := body.global_position
	t.check("the shut basement door stops you at the top of the stairs (you are at %s)" % at, at.z < -4.0 and absf(at.y) < 0.05)
	var walk: Vector2 = stick.push
	stick.push = Vector2.ZERO   # you stop, and open the door
	if door:   # a hand opens it by its knob, as far as it goes, and lets go
		var knob: Node3D = door.knobs.filter(func(k: Node3D) -> bool: return String(k.name).ends_with("knob"))[0]
		var held := knob.global_position
		await t._go(t.left, held + Vector3(0, 0, -0.25))
		await t._go(t.left, held)
		await t._grip(t.left, true)
		await t._swing(t.left, door, held, rad_to_deg(door.high))
		await t._grip(t.left, false)
		await t._go(t.left, t.left.global_position + Vector3(0.3, 0.3, 0))
		await t._frames(30)
		t.check("a hand swings the basement door open, and it stays open (%.0f degrees)" % rad_to_deg(door.angle()), door.angle() > deg_to_rad(70))
	stick.push = walk
	for i in 700:
		await t.get_tree().physics_frame
		if body.global_position.y < -2.7 and body.global_position.z > -1.0:
			break
	at = body.global_position
	t.check("with the door open, the stick walks you down to the basement (you are at %s)" % at, at.y < -2.7 and at.z > -1.0)
	stick.push = Vector2(0, -t.app.player.walker.max_speed)
	for i in 700:
		await t.get_tree().physics_frame
		if body.global_position.y > -0.05 and body.global_position.z < -4.2:
			break
	at = body.global_position
	t.check("and back up them to the hallway (you are at %s)" % at, absf(at.y) < 0.05 and at.z < -4.2)
	if door:
		door.set_angle(0)
	body._movement_providers.erase(stick)
	stick.free()
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)


# Whether a broom or mop let go in the hallway has come to rest where it may: on this floor, in the
# hallway, in a room it opens onto, or in the doorway between. The kitchen arch, right by the closet, is
# open with no door to shut, and a broom that lands across it can roll on through. Where it stops then
# turns on chaotic physics, which a change anywhere in the house can tip: a lamp and a switch added in
# the half bath, 4.5 m away, once sent it on into the kitchen. What it must never do is go down the
# basement stairs or through the floor. Every box here starts at the floor, and the stairs' opening, a
# portal of the hallway's that lies below its floor, is left out and ruled out at any height.
static func _rests_by_hallway(t: Node, at: Vector3) -> bool:
	var layout: Dictionary = t.app.house.layout
	var boxes: Array[AABB] = [_box(layout.rooms[ROOM])]
	for p: Dictionary in layout.portals:
		if not ROOM in p.rooms:
			continue
		var opening := _box(p.box)
		if opening.position.y < 0.0:   # the stairs down
			if at.x > opening.position.x and at.x < opening.end.x and at.z > opening.position.z and at.z < opening.end.z:
				return false
			continue
		boxes.append(opening)
		for other: String in p.rooms:
			if other != ROOM and layout.rooms.has(other):
				boxes.append(_box(layout.rooms[other]))
	return boxes.any(func(b: AABB) -> bool: return b.has_point(at))


# A box from the house's layout (godot/generated/house.json): [[lowest x, y, z], [highest x, y, z]].
static func _box(corners: Array) -> AABB:
	var lo := Vector3(corners[0][0], corners[0][1], corners[0][2])
	return AABB(lo, Vector3(corners[1][0], corners[1][1], corners[1][2]) - lo)


# Whether a behaviour is this one. Not by its node's name: two rooms' "light_switch (light switch)" can't
# both keep theirs.
static func _is(b: Node, behaviour: String) -> bool:
	return b.get_script().resource_path.ends_with("/%s.gd" % behaviour)
