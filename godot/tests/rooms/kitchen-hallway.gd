# The kitchen hallway's own test, run by tests/test_house.gd (see README.md here): its three doors, the
# broom and the mop in the closet, the light switch and its ceiling lamp, and the stairs down to the
# basement with the light at their foot.
extends RefCounted

const ROOM := "kitchen-hallway"


func run(t: Node) -> void:
	await _doors(t)
	await _broom_and_mop(t)
	_lights(t)
	await _basement_light(t)
	await _stairs(t)


# Each door, taken by its knob on this side and swung, opens; let go nearly shut, it latches again.
func _doors(t: Node) -> void:
	for name in ["back yard door", "moving broom closet door", "moving basement door"]:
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

	# Behind the back door is sky, just beyond the wall: the yard isn't built yet.
	var room: Node = t.app.house.get_node(ROOM)
	var sky: MeshInstance3D = room.find_child("beyond back yard back", true, false)
	t.check("behind the back door is a sky panel", sky != null)


# The closet door opened, the broom and then the mop come out in a hand, head and all, and fall when let go.
func _broom_and_mop(t: Node) -> void:
	var closet: Door = t._holdable("moving broom closet door", ROOM)
	if closet:
		closet.set_angle(closet.high)
		await t._frames(5)
	for name in ["broom", "mop"]:
		var thing: Carried = t._holdable("Loose " + name)   # a loose thing's body is kept apart from its room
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


# The light switch darkens the hallway, and the ceiling lamp goes out with it.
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
	switch.hit(null, Vector3.ZERO, 1.0)
	t.check("the light switch darkens the hallway, and the ceiling lamp goes out", not switch.on and not lamp.on)
	switch.hit(null, Vector3.ZERO, 1.0)
	t.check("and lights it again", switch.on and lamp.on)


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
	if door:
		door.set_angle(deg_to_rad(95))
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
	body._movement_providers.erase(stick)
	stick.free()
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)


# Whether a behaviour is this one. Not by its node's name: two rooms' "light_switch (light switch)" can't
# both keep theirs.
static func _is(b: Node, behaviour: String) -> bool:
	return b.get_script().resource_path.ends_with("/%s.gd" % behaviour)
