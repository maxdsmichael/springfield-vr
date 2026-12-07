# The upstairs hall's own test, run by tests/test_house.gd (see README.md here). For now it walks through
# the upstairs doors: each bedroom and bathroom declares its own door, which swings into that room. A
# hand takes each one by its knob on the hall's side (the bedroom's side for their bathroom), pushes it
# open, and brings it back to latch. Opened all the way, each stays inside its room's walls. The two
# bathroom doors lock from inside. Whoever furnishes the hall adds the rest of its test here.
extends RefCounted

# Each door: the room that declares it, its name, and that room's inside, in the house's metres as the
# specs give it (x east, y north): [west, south, east, north]. The rectangles are the specs' offset and size.
const DOORS := [
	["parents-bedroom", "upstairs hall door", [0.0, -5.24, 4.2, 0.36]],
	["lisas-room", "upstairs hall door", [3.44, 0.6, 6.74, 4.6]],
	["barts-room", "upstairs hall door", [6.98, 0.6, 10.28, 4.6]],
	["bathroom", "upstairs hall door", [7.08, -5.24, 8.68, -1.28]],
	["maggies-room", "upstairs hall door", [8.92, -5.24, 11.48, -1.28]],
	["parents-bathroom", "parents bedroom door", [0.0, 0.6, 3.2, 4.6]],
]
const LOCKED := ["bathroom", "parents-bathroom"]


func run(t: Node) -> void:
	for d in DOORS:
		await _door(t, d[0], d[1], d[2])


func _door(t: Node, room: String, name: String, inside: Array) -> void:
	var door: Door = t._holdable(name, room)
	t.check("%s has a door into it (%s)" % [room, name], door != null)
	if door == null:
		return
	t.check("%s: its door has two knobs and stops the body" % room, door.knobs.size() == 2 and door.body.collision_layer & Layers.DOORS != 0)
	t.check("%s: its door starts shut and latched" % room, absf(door.angle()) < 0.001 and door.body.freeze)
	t.check("%s: its door has a lock exactly if it is a bathroom" % room, (door.lock != null) == (room in LOCKED))

	# The knob on the far side from the room: the hall's (or the bedroom's), named "... knob beyond".
	var outside: Node3D = door.knobs.filter(func(k: Node3D) -> bool: return String(k.name).ends_with("beyond"))[0]
	var at := outside.global_position
	var centre := door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb().get_center()
	var away := (at - centre)
	away.y = 0
	away = away.normalized()
	var latched := []
	door.shut.connect(func(): latched.append(true))
	await t._go(t.left, at + away * 0.25)
	await t._go(t.left, at)
	await t._grip(t.left, true)
	t.check("%s: a hand takes its door by the knob outside" % room, door.holder == t.left)
	await t._swing(t.left, door, at, 60)
	t.check("%s: the door swings open with the hand (%.0f degrees)" % [room, rad_to_deg(door.angle())], absf(rad_to_deg(door.angle()) - 60) < 6)
	var leaf := door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb()
	t.check("%s: it swings into the room (its leaf's middle at %s)" % [room, leaf.get_center()], _inside(leaf.get_center(), inside, 0.0))
	await t._swing(t.left, door, at, 3, 60)
	await t._grip(t.left, false)
	await t._frames(40)
	t.check("%s: let go nearly shut, it latches (%.1f degrees)" % [room, rad_to_deg(door.angle())], not latched.is_empty() and absf(door.angle()) < 0.01)
	await t._go(t.left, t.left.global_position + away * 0.4 + Vector3(0, 0.3, 0))

	# Opened to its limit, the leaf and both knobs stay inside the room: the joint's limit is all that stops it.
	# The leaf's back edge stands right at the face of the wall it hangs in, hence the few millimetres.
	door.set_angle(door.high)
	await t._frames(2)
	leaf = door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb()
	var clear := _inside(leaf.position, inside, -0.005) and _inside(leaf.end, inside, -0.005)
	for k: Node3D in door.knobs:
		clear = clear and _inside(k.global_position, inside, 0.03)
	var knobs_at := door.knobs.map(func(k: Node3D) -> Vector3: return k.global_position)
	t.check("%s: opened to its limit (%.0f degrees), the door and its knobs stay off the walls (leaf %s, knobs %s)" % [room, rad_to_deg(door.high), leaf, knobs_at], clear)
	door.set_angle(0.0)
	await t._frames(2)

	if door.lock:
		door.lock.turn_to(door.lock.high)
		t.check("%s: its thumb-turn locks it" % room, door.locked())
		await t._go(t.left, at + away * 0.25)
		await t._go(t.left, at)
		await t._grip(t.left, true)
		await t._swing(t.left, door, at, 40)
		t.check("%s: locked, it stays shut in the hand (%.1f degrees)" % [room, rad_to_deg(door.angle())], absf(door.angle()) < 0.01)
		await t._grip(t.left, false)
		await t._go(t.left, at + away * 0.4 + Vector3(0, 0.3, 0))
		door.lock.turn_to(0.0)
		t.check("%s: turned back, it is unlocked" % room, not door.locked())


# Whether a Godot point is inside a room's rectangle (house metres, y north = Godot -z), at least
# `margin` metres from each wall.
func _inside(p: Vector3, r: Array, margin: float) -> bool:
	var x := p.x
	var y := -p.z
	return x > r[0] + margin and x < r[2] - margin and y > r[1] + margin and y < r[3] - margin
