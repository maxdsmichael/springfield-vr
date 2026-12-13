# The upstairs hall's own test, run by tests/test_house.gd (see README.md here). First it walks through
# the upstairs doors: each bedroom and bathroom declares its own door, which swings into that room. A
# hand takes each one by its knob on the hall's side (the bedroom's side for their bathroom), pushes it
# open, and brings it back to latch. Opened all the way, each stays inside its room's walls. The two
# bathroom doors lock from inside. Then the hall's own things: the linen closet's doors and the towels
# on its shelves, the photos on the side table, the pictures on their nails, the light switch, and
# "Tidy the room" putting it all back.
extends RefCounted

const ROOM := "upstairs-hall"
const TOWELS := ["Loose bath towel teal", "Loose bath towel orange", "Loose hand towel pink"]
const PICTURES := ["family", "landscape", "sailboat", "maggie"]
const FLOOR := 2.74   # the upstairs floor, in Godot's y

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
	await _linen_closet(t)
	await _towels(t)
	await _table_drawer(t)
	await _photos(t)
	await _pictures(t)
	await _switch(t)
	await _tidy(t)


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


# The linen closet's two doors: each is taken by its knob, swings out into the hall, and latches when
# brought back nearly shut. Swung wide, each stays in the hall, clear of the closet's own sides.
func _linen_closet(t: Node) -> void:
	for side in ["west", "east"]:
		var door: Door = t._holdable("moving linen closet door " + side, ROOM)
		t.check("the linen closet has a %s door" % side, door != null)
		if door == null:
			continue
		t.check("its %s door has a knob and starts shut and latched" % side, door.knobs.size() == 1 and absf(door.angle()) < 0.001 and door.body.freeze)
		var at: Vector3 = door.knobs[0].global_position
		var hall := Vector3(0, 0, 0.3)   # out of the closet, into the hall: south
		t.check("its %s knob is at hand height (%.2f m up)" % [side, at.y - FLOOR], at.y - FLOOR > 0.9 and at.y - FLOOR < 1.1)
		var latched := []
		door.shut.connect(func(): latched.append(true))
		await t._go(t.left, at + hall)
		await t._go(t.left, at)
		await t._grip(t.left, true)
		t.check("a hand takes the closet's %s door by its knob" % side, door.holder == t.left)
		await t._swing(t.left, door, at, 80)
		t.check("the %s door swings open with the hand (%.0f degrees)" % [side, rad_to_deg(door.angle())], absf(rad_to_deg(door.angle()) - 80) < 6)
		var leaf := door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb()
		t.check("it swings out into the hall (its middle %.2f m out from the closet)" % (leaf.get_center().z - at.z), leaf.get_center().z > at.z + 0.1)
		await t._swing(t.left, door, at, 3, 80)
		await t._grip(t.left, false)
		await t._frames(40)
		t.check("let go nearly shut, the %s door latches (%.1f degrees)" % [side, rad_to_deg(door.angle())], not latched.is_empty() and absf(door.angle()) < 0.01)
		await t._go(t.left, at + hall + Vector3(0, 0.3, 0))
		# Wide open, it stays in the hall (house y above -1.04, the hall's south wall) and off the closet's side.
		door.set_angle(door.high)
		await t._frames(2)
		leaf = door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb()
		t.check("opened to its limit (%.0f degrees) the %s door stays in the hall (%s)" % [rad_to_deg(door.high), side, leaf], leaf.end.z < 1.04 and rad_to_deg(door.high) > 100)
		door.set_angle(deg_to_rad(95))   # left open for the towels


# The towels: three lie on top of the stacks, loose and made of cloth. One is taken off its shelf,
# carried out of the closet and dropped, and lands on the floor.
func _towels(t: Node) -> void:
	for name in TOWELS:
		var towel: Carried = t._holdable(name, ROOM)
		t.check("%s is a loose thing of cloth, still on its shelf" % name.trim_prefix("Loose "),
				towel != null and towel.kind == Matter.of({"material": "cloth"}) and towel.body.freeze)
	var teal: Carried = t._holdable(TOWELS[0], ROOM)
	if teal == null:
		return
	var middle := teal.body.global_transform * teal.box.get_center()
	await t._go(t.right, middle + Vector3(0, 0.05, 0.35))
	await t._go(t.right, middle)
	await t._grip(t.right, true)
	t.check("a hand takes the teal towel off its shelf", teal.holder == t.right)
	await t._go(t.right, middle + Vector3(0, -0.2, 0.6), 30)
	await t._frames(10)
	var out := teal.body.global_position.z - middle.z
	t.check("and carries it out of the closet (%.2f m)" % out, out > 0.4)
	await t._grip(t.right, false)
	await t._frames(120)
	var rest := teal.body.global_position.y - FLOOR
	t.check("dropped, it lands on the hall floor (%.2f m up)" % rest, rest < 0.1 and rest > -0.02)
	await t._go(t.right, t.right.global_position + Vector3(0, 0.4, 0))


# Open by the knob with one hand and close with the other. The photos rest on the fixed top.
func _table_drawer(t: Node) -> void:
	var drawer: Slide = t._holdable("side table drawer 1", ROOM)
	t.check("the red table has a drawer that opens into the hall", drawer != null and drawer._axis.dot(Vector3.LEFT) > 0.99)
	if drawer == null:
		return
	var frames := {}
	for name in ["marge", "piano", "lisa"]:
		var photo: Carried = t._holdable("Loose photo " + name, ROOM)
		if photo:
			frames[photo] = photo.body.global_transform
	var box: AABB = drawer.part.global_transform * drawer.part.get_aabb()
	var knob := Vector3(box.position.x + 0.02, box.get_center().y, box.get_center().z)
	await t._go(t.right, knob + Vector3.LEFT * 0.3)
	await t._go(t.right, knob)
	await t._grip(t.right, true)
	t.check("the knob takes the right hand", drawer.holder == t.right)
	await t._pull(t.right, drawer, knob, drawer.high + 0.03)
	await t._grip(t.right, false)
	await t._go(t.right, knob + Vector3(-0.5, 0.05, 0.35))
	await t._frames(20)
	t.check("the drawer stays at its stop with an open tray", drawer.offset() > 0.21
			and absf(drawer.offset() - drawer.high) < 0.005 and drawer.body.get_child_count() >= 6)
	var open := knob + Vector3.LEFT * drawer.offset()
	await t._go(t.left, open + Vector3.LEFT * 0.25)
	await t._go(t.left, open)
	await t._grip(t.left, true)
	t.check("the left hand can take the open drawer", drawer.holder == t.left)
	await t._pull(t.left, drawer, open, -drawer.offset() + 0.012)
	await t._grip(t.left, false)
	await t._go(t.left, knob + Vector3.LEFT * 0.35)
	await t._frames(40)
	t.check("the drawer pulls itself shut", drawer.body.freeze and drawer.offset() < 0.003)
	for photo: Carried in frames:
		t.check("the photo stays on the tabletop", photo.seat == null and photo.body.global_transform.is_equal_approx(frames[photo]))


# The photos on the side table: one is carried off, and then thrown by the hand at another, which tilts
# or falls.
func _photos(t: Node) -> void:
	var marge: Carried = t._holdable("Loose photo marge", ROOM)
	var lisa: Carried = t._holdable("Loose photo lisa", ROOM)
	t.check("the side table's photos are loose things", marge != null and lisa != null and t._holdable("Loose photo piano", ROOM) != null)
	if marge == null or lisa == null:
		return
	var middle := marge.body.global_transform * marge.box.get_center()
	await t._go(t.left, middle + Vector3(-0.3, 0.05, 0))
	await t._go(t.left, middle)
	await t._grip(t.left, true)
	t.check("a hand takes a photo off the side table", marge.holder == t.left)
	await t._go(t.left, middle + Vector3(-0.5, 0.1, 0), 30)
	await t._frames(10)
	t.check("and carries it (%.2f m)" % marge.body.global_position.distance_to(middle), marge.body.global_position.distance_to(middle) > 0.3)

	# Still in the hand, it is taken round to the north of the photo of Lisa and thrown south along the
	# table top at it: the hand stops short, and the photo flies on.
	var up := lisa.body.global_basis.y
	var target := lisa.body.global_transform * lisa.box.get_center()
	var north := Vector3(0, 0, -1)
	await t._go(t.left, target + north * 0.45 + Vector3(-0.15, 0.04, 0), 30)
	await t._go(t.left, target + north * 0.45 + Vector3(0, 0.04, 0), 20)
	await t._frames(10)
	await _throw(t, t.left, target + north * 0.22 + Vector3(0, 0.04, 0))
	t.check("the hand lets the photo go as it throws", marge.holder == null)
	await t._go(t.left, t.left.global_position + north * 0.2 + Vector3(-0.2, 0.3, 0))
	await t._frames(60)
	var tilt := rad_to_deg(up.angle_to(lisa.body.global_basis.y))
	t.check("a photo hit by a thrown photo tilts or falls (%.0f degrees, moved %.2f m)" % [tilt, lisa.body.global_position.distance_to(target)],
			tilt > 10 or lisa.body.global_position.distance_to(target) > 0.05)   # knocked: tipped, or slid along the table


# The pictures on their nails. Each hangs level and free, turning 20 degrees either way. One struck by a
# towel thrown by a hand tilts and stays crooked, with a knock; a hand straightens it, and a hand can tilt
# it too. Another, brushed by an open hand, tilts with a knock.
func _pictures(t: Node) -> void:
	var walls: Node = _mine(t, "wall_picture")
	t.check("the hall's pictures have their behaviour, with %d pictures" % (walls.pictures.size() if walls else 0), walls != null and walls.pictures.size() == PICTURES.size())
	for key in PICTURES:
		var h: Hinge = t._holdable("moving picture " + key, ROOM)
		t.check("the %s picture hangs level on its nail, free, turning 20 degrees either way" % key,
				h != null and absf(h.angle()) < 0.001 and not h.body.freeze and absf(rad_to_deg(h.high) - 20) < 0.5 and absf(rad_to_deg(h.low) + 20) < 0.5)
	var h: Hinge = t._holdable("moving picture landscape", ROOM)
	var towel: Carried = t._holdable(TOWELS[1], ROOM)
	if h == null or towel == null or walls == null:
		return
	# The orange towel comes off its shelf (the closet's doors were left open), out into the hall clear of
	# the east door, and over to the landscape on the south wall. Out of that wall is north: Godot's -z.
	# There the hand throws it at the picture, a little east of its middle.
	var out := Vector3(0, 0, -1)
	var middle: Vector3 = h.part.global_position
	var fold := towel.body.global_transform * towel.box.get_center()
	await t._go(t.right, fold + Vector3(0, 0.05, 0.35))
	await t._go(t.right, fold)
	await t._grip(t.right, true)
	t.check("a hand takes the orange towel off its shelf", towel.holder == t.right)
	await t._go(t.right, Vector3(fold.x, middle.y, middle.z + out.z * 0.62), 30)
	var start := middle + out * 0.62 + Vector3(0.08, 0, 0)
	await t._go(t.right, start, 30)
	await t._frames(10)
	var knocks: int = walls.knocks
	await _throw(t, t.right, middle + out * 0.3 + Vector3(0.08, 0, 0))
	t.check("the hand lets the towel go as it throws", towel.holder == null)
	await t._go(t.right, start + Vector3(0, -0.3, 0))
	await t._frames(90)
	var tilted := rad_to_deg(h.angle())
	t.check("struck by a thrown towel, the picture tilts (%.1f degrees) with a knock (%d)" % [tilted, walls.knocks - knocks], absf(tilted) > 3 and walls.knocks > knocks)
	await t._frames(60)
	t.check("and stays crooked (%.1f degrees now), free on its nail" % rad_to_deg(h.angle()), absf(rad_to_deg(h.angle()) - tilted) < 1 and not h.body.freeze)

	# A hand takes the frame by its middle and turns it level, and it stays level.
	var rest: Transform3D = h.get("_rest")
	var shut_point := rest.origin + out * 0.012
	var pivot: Vector3 = h.get("_pivot")
	var axis: Vector3 = h.get("_axis")
	var now := pivot + Basis(axis, h.angle()) * (shut_point - pivot)
	await t._go(t.right, now + out * 0.25)
	await t._go(t.right, now)
	await t._grip(t.right, true)
	t.check("a hand takes the crooked picture by its frame", h.holder == t.right)
	await t._swing(t.right, h, shut_point, 0, rad_to_deg(h.angle()))
	await t._grip(t.right, false)
	await t._go(t.right, t.right.global_position + out * 0.3)
	await t._frames(30)
	t.check("straightened and let go, it hangs level (%.1f degrees)" % rad_to_deg(h.angle()), absf(rad_to_deg(h.angle())) < 1.5)
	# And tilted by hand, it stays where it is left.
	now = pivot + Basis(axis, h.angle()) * (shut_point - pivot)
	await t._go(t.right, now)
	await t._grip(t.right, true)
	await t._swing(t.right, h, shut_point, -12, rad_to_deg(h.angle()))
	await t._grip(t.right, false)
	await t._go(t.right, t.right.global_position + out * 0.3)
	await t._frames(60)
	t.check("tilted by hand and let go, it stays tilted (%.1f degrees)" % rad_to_deg(h.angle()), absf(rad_to_deg(h.angle()) + 12) < 2.5)

	await _brush(t, walls)


# Maggie's picture, on the north wall, brushed by an open hand: the hand comes in from the east, low on
# the frame, and sweeps west across it without gripping. The picture tilts, with a knock, and stays
# crooked; the hand never holds it.
func _brush(t: Node, walls: Node) -> void:
	var h: Hinge = t._holdable("moving picture maggie", ROOM)
	if h == null:
		return
	var out := Vector3(0, 0, 1)   # out of the north wall is south: Godot's +z
	var box := h.part.global_transform * (h.part as MeshInstance3D).mesh.get_aabb()
	var low := box.position.y + box.size.y * 0.25
	var depth := box.end.z - 0.01   # level with the frame's face
	var east := Vector3(box.end.x + 0.15, low, depth)
	var west := Vector3(box.position.x + 0.03, low, depth)
	await t._go(t.right, east + out * 0.3)
	await t._go(t.right, east)
	await t._frames(10)
	var knocks: int = walls.knocks
	await t._go(t.right, west, 8)   # a quick sweep, a third of a metre in a ninth of a second
	t.check("an open hand brushing Maggie's picture does not take it", h.holder == null)
	await t._go(t.right, west + out * 0.3)
	await t._frames(60)
	var tilted := rad_to_deg(h.angle())
	t.check("brushed by an open hand, the picture tilts (%.1f degrees) with one knock (%d)" % [tilted, walls.knocks - knocks], absf(tilted) > 3 and walls.knocks == knocks + 1)
	await t._frames(60)
	t.check("and stays crooked (%.1f degrees now)" % rad_to_deg(h.angle()), absf(rad_to_deg(h.angle()) - tilted) < 1 and not h.body.freeze)


# A throw: the hand moves fast (7 m a second) to `to` and opens three physics frames before it gets
# there, so what it holds flies on with the hand's speed. As the dining room's test throws.
func _throw(t: Node, c: XRController3D, to: Vector3) -> void:
	var from := c.global_position
	var frames := maxi(4, roundi(from.distance_to(to) / 7.0 * Engine.physics_ticks_per_second))
	for i in frames:
		c.global_position = from.lerp(to, float(i + 1) / frames)
		if i == frames - 3:
			t.squeezing[c] = false
		await t.get_tree().physics_frame
	await t._frames(2)


# The light switch at the top of the stairs, on the side of the stair opening: it lies flat on that wall,
# facing west, and a fingertip darkens the hall and both its ceiling lamps, and lights them again.
func _switch(t: Node) -> void:
	var switch: Node = _mine(t, "light_switch")
	var lamps := [_mine(t, "lamp", "ceiling lamp west"), _mine(t, "lamp", "ceiling lamp east")]
	t.check("the hall has a light switch and two ceiling lamps, lit", switch != null and lamps.all(func(l): return l != null and l.on))
	if switch == null or lamps.has(null):
		return
	var plate: Vector3 = switch._middle
	var out := Vector3(-1, 0, 0)   # the plate is on the east side of the stair opening: out of it is west
	# Flat on its wall: thin from front to back, and its back on the wall, which a ray from in front of it
	# meets right behind it. (It once stood out of the wall edge-on, and seemed to float.)
	var box: AABB = switch.plate.global_transform * switch.plate.mesh.get_aabb()
	var space: PhysicsDirectSpaceState3D = t.app.player.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(plate + out * 0.3, plate - out * 0.1, Layers.WORLD))
	t.check("the switch lies flat on a wall, facing west (%.3f thick, %s cm from the wall)" % [box.size.x, "%.1f" % ((hit.position.x - box.end.x) * 100.0) if hit else "no wall"],
			box.size.x < box.size.z and box.size.x < 0.07 and not hit.is_empty() and absf(hit.position.x - box.end.x) < 0.005)
	var touch := func(on: bool) -> void:
		PushButton.fake_tips = [[plate + out * 0.01, plate + out * 0.01]] if on else [[plate + out * 0.2, plate + out * 0.2]]
		await t._frames(3)
	await touch.call(true)
	t.check("a fingertip on the switch darkens the hall, and both ceiling lamps go out", not switch.on and lamps.all(func(l): return not l.on))
	await touch.call(false)
	await t._frames(30)
	await touch.call(true)
	t.check("touched again, it lights them", switch.on and lamps.all(func(l): return l.on))
	await touch.call(false)
	await t._frames(30)
	await touch.call(true)
	PushButton.fake_tips = []
	t.check("and a third touch leaves the hall dark, for tidying to light", not switch.on)


# "Tidy the room" puts back what the tests above moved: the towels and photos, the pictures (level,
# and still free), the closet's doors (shut) and the lights.
func _tidy(t: Node) -> void:
	var drawer: Slide = t._holdable("side table drawer 1", ROOM)
	if drawer:
		drawer.set_offset(drawer.high)
	t.app.house.tidy()
	if drawer:
		t.check("tidying shuts the side table drawer", drawer.offset() < 0.003 and drawer.body.freeze)
	await t._frames(72)
	for name in TOWELS + ["Loose photo marge", "Loose photo lisa"]:
		var thing: Carried = t._holdable(name, ROOM)
		if thing:
			t.check("tidying puts the %s back" % name.trim_prefix("Loose "),
					thing.body.freeze and thing.body.global_transform.origin.distance_to(thing.get("_home").origin) < 0.001)
	for key in PICTURES:
		var h: Hinge = t._holdable("moving picture " + key, ROOM)
		if h:
			t.check("tidying hangs the %s picture level again, still free (%.1f degrees)" % [key, rad_to_deg(h.angle())], absf(h.angle()) < 0.01 and not h.body.freeze)
	for side in ["west", "east"]:
		var door: Door = t._holdable("moving linen closet door " + side, ROOM)
		if door:
			t.check("tidying shuts the closet's %s door" % side, absf(door.angle()) < 0.001 and door.body.freeze)
	var switch: Node = _mine(t, "light_switch")
	if switch:
		t.check("tidying lights the hall again", switch.on)


# This room's behaviour of that script, and on that prop if it says which prop it runs (as the living
# room's test finds its own).
func _mine(t: Node, script: String, prop_name := "") -> Node:
	for b: Node in t.app.house.behaviours:
		var prop = b.get("prop")
		if b.get_script().resource_path == "res://behaviours/%s.gd" % script and b.get_meta("room").name == ROOM \
				and (prop_name == "" or (prop is Node and prop.name == prop_name)):
			return b
	return null
