# The kitchen hallway's own test, run by tests/test_house.gd (see README.md here): its two doors, the walls
# round the basement stairs, the broom and the mop in the closet, the light switch and its ceiling lamp, and the stairs down to the
# basement with the light at their foot.
extends RefCounted

const ROOM := "kitchen-hallway"


func run(t: Node) -> void:
	await _doors(t)
	await _broom_and_mop(t)
	await _lights(t)
	await _basement_light(t)
	await _walkway(t)
	await _stairs(t)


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
	var boxes := {}
	for name in ["stairwell wall", "basement door jamb east", "basement door header"]:
		var mesh: MeshInstance3D = room.find_child(name, true, false)
		boxes[name] = mesh.global_transform * mesh.mesh.get_aabb() if mesh else AABB()
	var wall: AABB = boxes["stairwell wall"]   # one piece round the corner: south end and east side
	t.check("the stairwell wall stands from the floor to the ceiling, round the south end and the east side of the stairs (%s)" % wall,
		wall.position.y < 0.01 and wall.end.y > 2.43 and wall.size.x > 0.74 and wall.size.z > 2.6)
	var east := AABB(Vector3(9.08 + 0.69, 0, -4.06), Vector3(0.06, 2.44, 2.62))   # its east side: the door's frame is set in it
	for name in ["basement door jamb east", "basement door header"]:
		var other: AABB = boxes[name]
		t.check("the stairwell wall meets the %s with no gap" % name,
			other.has_volume() and east.grow(0.002).intersects(other) and not east.grow(-0.002).intersects(other))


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


# The closet door opened, the broom and then the mop come out in a hand, head and all, and fall when let go.
func _broom_and_mop(t: Node) -> void:
	var closet: Door = t._holdable("moving broom closet door", ROOM)
	if closet:
		closet.set_angle(closet.high)
		await t._frames(5)
	for name in ["broom", "mop"]:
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
		await t._frames(150)
		var rests := thing.body.global_transform * thing.box.get_center()
		t.check("let go, the %s falls and comes to rest (its middle is %.2f m up)" % [name, rests.y], rests.y < out.y - 0.2 and thing.body.linear_velocity.length() < 0.2)
		await t._go(t.left, t.left.global_position + Vector3(-0.3, 0.3, 0))
		t.check("the %s is wood, and lands like wood" % name, thing.kind == Matter.KINDS["wood"])

	# Tidying stands them back in the closet, where they started.
	t.app.house.tidy()
	await t._frames(2)
	for name in ["broom", "mop"]:
		var thing: Carried = t._holdable("Loose " + name, ROOM)
		if thing == null:
			continue
		var home := thing.body.global_transform * thing.box.get_center()
		var inside := AABB(Vector3(9.08, 0.0, -0.25), Vector3(0.29, 2.1, 0.25))   # inside the broom closet
		t.check("tidying stands the %s back in the broom closet (%s)" % [name, home], inside.has_point(home) and thing.body.freeze)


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
		["the stick walks you the length of the walkway beside the stairwell, south to north", 10.055, 0.8, 0.0, Vector2(0, speed),
			func(x: float, north: float, up: float) -> bool: return north > 4.2 and x > face and absf(up) < 0.05],
		["pushed at the stairwell wall from the walkway, you stay in the walkway", 10.055, 2.7, PI, Vector2(speed, 0),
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
	t.app.player.spawn(Vector3(9.43, 0, -4.4), PI)   # on the landing by the half bath, facing south down the flight
	await t._frames(20)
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


# Whether a behaviour is this one. Not by its node's name: two rooms' "light_switch (light switch)" can't
# both keep theirs.
static func _is(b: Node, behaviour: String) -> bool:
	return b.get_script().resource_path.ends_with("/%s.gd" % behaviour)
