# The front hall's own test, run by tests/test_house.gd (see README.md here): the front door and its
# deadbolt, the doorbell's chime box, the jackets on their pegs, and the side table clear of the closet
# door. The bell push is outside, on the porch: tests/rooms/front-porch.gd rings it.
extends RefCounted

const ROOM := "front-hall"


func run(t: Node) -> void:
	await _front_door(t)
	_chime(t)
	_coats_look(t)
	for jacket in ["moving jacket brown", "moving coat green", "moving jacket red"]:
		await _jacket(t, jacket)
	_closet_clears_table(t)
	await _console(t)
	await _grandfather(t)


func _console(t: Node) -> void:
	var drawer: Slide = t._holdable("console drawer 1", ROOM)
	var keys: Carried = t._holdable("Loose house keys", ROOM)
	t.check("the console has a drawer and loose keys", drawer and keys)
	if not (drawer and keys):
		return
	var box: AABB = drawer.part.global_transform * (drawer.part as MeshInstance3D).mesh.get_aabb()
	var front := Vector3(box.position.x + 0.01, box.get_center().y, box.get_center().z)
	await t._go(t.left, front + Vector3.LEFT * 0.3)
	await t._go(t.left, front)
	await t._grip(t.left, true)
	await t._pull(t.left, drawer, front, 0.2)
	t.check("the drawer opens towards the runner", drawer.offset() > 0.15)
	await t._grip(t.left, false)
	await t._go(t.left, front + Vector3.LEFT * 0.4)
	drawer.tidy()


func _grandfather(t: Node) -> void:
	var clock: Node = t._behaviour("grandfather_clock", ROOM)
	t.check("the hall has a working grandfather clock", clock != null)
	if clock == null:
		return
	var house: Node = t.app.house
	var before: Dictionary = house.time_dict()
	house.set_time(15, 0)
	t.check("the clock faces west across the hall", clock._axis.dot(Vector3.LEFT) > 0.99)
	t.check("at three the hour hand points right towards the front door", clock.hour_hand.global_position.z > clock._pivot.z + 0.02)
	var bob := clock.pendulum.find_child("moving pendulum bob", false, false) as Node3D
	var first := bob.global_position
	var swing := 0.0
	var depth := 0.0
	for i in 50:
		await t.get_tree().physics_frame
		swing = maxf(swing, absf(bob.global_position.z - first.z))
		depth = maxf(depth, absf(bob.global_position.x - first.x))
	t.check("the pendulum swings along the stair wall", swing > 0.01 and depth < 0.001)
	var top: Vector3 = clock._pivot + Vector3.UP * 0.112 + Vector3.LEFT * 0.01
	await t._go(t.left, top + Vector3.LEFT * 0.15)
	await t._go(t.left, top)
	await t._grip(t.left, true)
	t.check("the minute hand can be taken at its tip", clock.setter.holder == t.left)
	await t._go(t.left, top + Vector3(0, -0.112, 0.113), 24)
	await t._grip(t.left, false)
	var now: Dictionary = house.time_dict()
	t.check("a quarter turn sets the house to quarter past three", now.hour == 15 and abs(now.minute - 15) <= 1)
	await t._go(t.left, top + Vector3.LEFT * 0.28)
	house.set_time(before.hour, before.minute, before.second)


# The front door: taken by its knob it swings open into the hall, and pushed nearly shut it latches.
# Its deadbolt, turned a quarter, keeps it shut; turned back, it opens again.
func _front_door(t: Node) -> void:
	var door: Door = t._holdable("front door", ROOM)
	t.check("the front hall has a front door with two knobs and a deadbolt", door != null and door.knobs.size() == 2 and door.lock != null)
	if door == null or door.lock == null:
		return
	t.check("it starts shut and latched", absf(door.angle()) < 0.001 and door.body.freeze)
	var knob: Node3D = door.knobs.filter(func(k: Node3D) -> bool: return String(k.name).ends_with("knob"))[0]
	var at: Vector3 = knob.global_position
	t.check("its knob is on the hall's side, at hand height (%.2f m up, %.2f m into the hall)" % [at.y, 5.24 - at.z], at.y > 0.85 and at.y < 1.05 and at.z < 5.24)
	var away := Vector3(0, 0, -0.3)   # into the hall
	await t._go(t.left, at + away)
	await t._go(t.left, at)
	await t._grip(t.left, true)
	t.check("a hand takes the front door by its knob", door.holder == t.left)
	await t._swing(t.left, door, at, 60)
	t.check("it swings open into the hall with the hand (%.0f degrees)" % rad_to_deg(door.angle()), absf(rad_to_deg(door.angle()) - 60) < 6)
	t.check("toward the coats on the west wall, round its hinge on the west side", door._pivot.x < at.x)
	await t._swing(t.left, door, at, 150, 60)
	t.check("it opens no further than its stop, before it reaches the coats (%.0f degrees)" % rad_to_deg(door.angle()), rad_to_deg(door.angle()) < 104 and rad_to_deg(door.angle()) > 92)
	await t._swing(t.left, door, at, 3, 100)
	await t._grip(t.left, false)
	await t._frames(60)
	t.check("pushed nearly shut and let go, it latches (%.1f degrees)" % rad_to_deg(door.angle()), absf(door.angle()) < 0.001 and door.body.freeze)
	await t._go(t.left, at + away)

	# The deadbolt: a thumb-turn above the knob.
	var lock := door.lock
	var turn_axis: Vector3 = ((lock.part.get_parent() as Node3D).global_basis * (lock._rest * lock.axis)).normalized()
	var twist := func(degrees: float) -> void:
		t.left.global_basis = Basis.IDENTITY
		await t._go(t.left, lock.part.global_position)
		await t._grip(t.left, true)
		t.left.global_basis = Basis(turn_axis, deg_to_rad(degrees))
		await t._frames(3)
		await t._grip(t.left, false)
		t.left.global_basis = Basis.IDENTITY
		await t._go(t.left, lock.part.global_position + away)
	t.check("the deadbolt is above the knob (%.2f m)" % (lock.part.global_position.y - at.y), lock.part.global_position.y - at.y > 0.1)
	await twist.call(70)
	t.check("the deadbolt turns to locked (%.0f degrees)" % rad_to_deg(lock.angle), door.locked())
	await t._go(t.left, at)
	await t._grip(t.left, true)
	await t._swing(t.left, door, at, 50)
	t.check("locked, the front door stays shut (%.1f degrees)" % rad_to_deg(door.angle()), absf(door.angle()) < 0.001 and door.body.freeze)
	await t._grip(t.left, false)
	await t._go(t.left, at + away)
	await twist.call(-70)
	t.check("turned back, it is unlocked", not door.locked())
	await t._go(t.left, at)
	await t._grip(t.left, true)
	await t._swing(t.left, door, at, 40)
	t.check("and the door opens again (%.0f degrees)" % rad_to_deg(door.angle()), rad_to_deg(door.angle()) > 30)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + away)
	door.tidy()
	t.check("tidying shuts it and unlocks it", absf(door.angle()) < 0.001 and not door.locked())


# The doorbell's chime box hangs high above the front door's latch side. Its bell push is outside the
# front door now, on the porch, so there is none in the hall.
func _chime(t: Node) -> void:
	var chimes: Array = t.app.house.find_children("doorbell chime", "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return t._in_room(n, ROOM))
	t.check("the doorbell's chime box is in the hall", chimes.size() == 1)
	if chimes.size() == 1:
		var at: Vector3 = (chimes[0] as Node3D).global_position
		t.check("high on the wall over the door's latch side (%.2f m up)" % at.y, at.y > 1.8 and at.y < 2.3 and at.z > 5.1)
	t.check("and no bell push inside: it is on the porch", t._button("moving doorbell button", ROOM) == null and t._button("moving doorbell button", "front-porch") != null)


# A jacket hangs folded over its peg. A hand takes it off, it comes with the hand, and let go it lies on
# the floor. Tidying hangs it back.
func _jacket(t: Node, jacket: String) -> void:
	var rag: Cloth = t._holdable(jacket, ROOM)
	t.check("%s hangs on its peg" % jacket, rag != null and rag.rag and not rag.loose and rag.out_of_place() < 0.05)
	if rag == null:
		return
	var top: Vector3 = rag.soft.get_point_transform(rag._pins[rag._columns])
	var collar: Vector3 = rag.soft.get_point_transform(rag._pins[rag._columns + rag._columns / 2])
	var shoulder: Vector3 = rag.soft.get_point_transform((rag._flap + mini(4, rag._rows - 1)) * rag._columns)
	t.check("%s hangs from a peg at coat height (%.2f m), with sloped shoulders below its collar (%.2f -> %.2f m)" % [jacket, collar.y, top.y, shoulder.y],
		top.y > 1.55 and collar.y > 1.675 and collar.y < 1.69 and collar.y - shoulder.y > 0.12)
	var hem: Vector3 = rag.soft.get_point_transform(rag._foot)
	t.check("and hangs clear of the floor (hem %.2f m up)" % hem.y, hem.y > 0.6)
	await t._go(t.left, hem + Vector3(0.4, 0.1, 0), 30)
	await t._go(t.left, hem + Vector3(0.03, 0.05, 0))
	await t._grip(t.left, true)
	t.check("a hand takes %s, and it comes off its peg" % jacket, rag.holder == t.left and rag.loose)
	await t._go(t.left, hem + Vector3(0.6, 0.3, 0), 40)
	await t._frames(20)
	var in_hand: Vector3 = rag.soft.get_point_transform(rag._point)
	t.check("it comes with the hand (%.2f m from it)" % in_hand.distance_to(t.left.global_position), in_hand.distance_to(t.left.global_position) < 0.1)
	await t._grip(t.left, false)
	await t._frames(72 * 2)
	var highest := -INF
	for i in rag._columns * rag._total:
		highest = maxf(highest, rag.soft.get_point_transform(i).y)
	t.check("let go, it falls to the floor (highest point %.2f m)" % highest, highest < 0.25)
	await t._go(t.left, t.left.global_position + Vector3(0.3, 0.6, 0), 20)
	rag.tidy()
	await t._frames(30)
	t.check("tidying hangs %s back on its peg (%.2f m off)" % [jacket, rag.out_of_place()], not rag.loose and rag.out_of_place() < 0.05)


# The jackets are drawn as coats ("look": "coat"): ink down the middle of the front, where the buttons
# do up, and none down the middle of the flap behind the peg. They are adult sizes, and the middle one
# hangs on a longer peg, in front of the two it overlaps.
func _coats_look(t: Node) -> void:
	var rags := {}
	for jacket in ["moving jacket brown", "moving coat green", "moving jacket red"]:
		rags[jacket] = t._holdable(jacket, ROOM)
		var rag: Cloth = rags[jacket]
		if rag == null:
			return
		var picture: Image = rag._paint.get_shader_parameter("picture").get_image()
		var front := (rag._flap + 1.0) / (rag._total - 1.0)
		var at := func(u: float, v: float) -> Color: return picture.get_pixel(int(u * (picture.get_width() - 1)), int(v * (picture.get_height() - 1)))
		var seam: Color = at.call(0.5, front + 0.7 * (1.0 - front))
		var flap: Color = at.call(0.5, front * 0.5)
		t.check("%s is drawn as a coat: a line down its front (%.2f) and a plain flap behind (%.2f)" % [jacket, seam.get_luminance(), flap.get_luminance()],
			seam.get_luminance() < 0.15 and flap.get_luminance() > 0.15)
	var brown: Cloth = rags["moving jacket brown"]
	var green: Cloth = rags["moving coat green"]
	var red: Cloth = rags["moving jacket red"]
	t.check("the grown-ups' coats are 45-55 cm across, the boy's about 36 (%.2f, %.2f, %.2f m)" % [brown._across.length(), green._across.length(), red._across.length()],
		brown._across.length() > 0.45 and green._across.length() > 0.43 and red._across.length() > 0.33)
	t.check("the green coat hangs in front of the other two (%.3f m)" % (green._corner.x - brown._corner.x), green._corner.x - brown._corner.x > 0.03 and green._corner.x - red._corner.x > 0.03)


# The closet door (from the house-shell branch) swings over the west wall. Wide open, it misses the
# side table, with room to spare.
func _closet_clears_table(t: Node) -> void:
	var door: Hinge = t._holdable("closet door 1", ROOM)
	var tables: Array = t.app.house.find_children("side table", "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return t._in_room(n, ROOM))
	t.check("the front hall has its closet door and its side table", door != null and tables.size() == 1)
	if door == null or tables.is_empty():
		return
	var table: MeshInstance3D = tables[0]
	var box: AABB = table.global_transform * table.get_aabb()
	# Check the whole swing. A rotated door's bounding box would include the empty
	# triangle beside the leaf, so compare the corner of the case to the swept radius.
	var clock := t.app.house.find_child("grandfather clock", true, false) as MeshInstance3D
	t.check("the clock case is in the hall", clock != null)
	if clock:
		var cabinet := clock.global_transform * clock.get_aabb()
		var corner := Vector2(cabinet.position.x, cabinet.position.z)
		var hinge := Vector2(door._pivot.x, door._pivot.z)
		var radius := 0.0
		for i in 8:
			var point: Vector3 = door.part.global_transform * (door.part as MeshInstance3D).get_aabb().get_endpoint(i)
			radius = maxf(radius, hinge.distance_to(Vector2(point.x, point.z)))
		var clearance := hinge.distance_to(corner) - radius
		t.check("the clock backs up to the stair wall in line with the console", absf(cabinet.end.x - box.end.x) < 0.02 and cabinet.position.x >= box.position.x)
		t.check("the closet clears the clock by %.0f cm" % (clearance * 100), clearance > 0.04)
	var gap := INF
	for degrees in [60.0, 90.0, rad_to_deg(door.high)]:
		door.set_angle(deg_to_rad(degrees))
		var leaf: AABB = door.part.global_transform * (door.part as MeshInstance3D).get_aabb()
		gap = minf(gap, box.position.z - leaf.end.z)   # the table is south of the door: larger z
	door.tidy()
	t.check("the closet door, swung right open, misses the side table by %.0f cm" % (gap * 100), gap > 0.04)
