# The front hall's own test, run by tests/test_house.gd (see README.md here): the front door and its
# deadbolt, the doorbell's chime box and its two tubes struck by hand, the jackets on their pegs, the side table clear of the closet
# door, and the light switch with its ceiling lamp. The bell push is outside, on the porch: tests/rooms/front-porch.gd rings it.
extends RefCounted

const ROOM := "front-hall"


func run(t: Node) -> void:
	await _front_door(t)
	_chime(t)
	await _strikes(t)
	await _mittens(t)
	_coats_look(t)
	for jacket in ["moving jacket brown", "moving coat green", "moving jacket red"]:
		await _jacket(t, jacket)
	_closet_clears_table(t)
	await _closet_spares_picture(t)
	await _lights(t)
	await _console(t)
	await _grandfather(t)


func _mittens(t: Node) -> void:
	var rack: Node = t._behaviour("mittens (mitten rail)")
	t.check("two mittens hang between the chime and switches", rack and rack.hooks.size() == 2)
	if not rack or rack.hooks.size() != 2:
		return
	var grab: HandGrabber = t.app.grabber
	for i in 2:
		var c: XRController3D = t.app.hands[i]
		var hook: Holdable = rack.hooks[1 - i]
		var post := hook.get_parent() as MeshInstance3D
		var cuff: Vector3 = hook.part.to_local(post.to_global(post.mesh.get_aabb().get_center()))
		t.check("the brass peg runs through the cuff", absf(cuff.x) < .03 and absf(cuff.y) < .04 and cuff.z > .057 and cuff.z < .1)
		var centre: Vector3 = hook.part.to_global(hook.part.mesh.get_aabb().get_center())
		t.check("a free hand can take either mitten", grab.nearest(c, null, true, [centre]) == hook)
		await t._go(c, centre + Vector3.FORWARD * .02)
		await t._grip(c, true)
		var mitten := Hands.fingers(c).mitten
		t.check("a grip puts it on and frees the hand immediately", mitten.visible and not rack._bare[c].visible
				and not hook.part.visible and grab.held(c) == null)
		t.check("the mitten moves with that hand's skeleton", mitten.get_node(mitten.skeleton) == Hands.skeleton(c)
				and hook.takeable(c) and (i == 1 or not hook.takeable(t.right)))
		await t._grip(c, false)
		await t._go(c, centre + Vector3.FORWARD * .3)
	var peg: MeshInstance3D = rack.hooks[0].part
	await t._go(t.left, peg.global_position + Vector3.UP * .08)
	await t._grip(t.left, true)
	await t._grip(t.left, false)
	t.check("returning to either empty peg leaves the other hand dressed", peg.visible and rack._bare[t.left].visible
			and not Hands.fingers(t.left).mitten.visible and Hands.fingers(t.right).mitten.visible)
	rack.tidy()
	t.check("tidying restores both mittens and both hands", rack.hooks[1].part.visible and rack.hooks[0].part.visible
			and not Hands.fingers(t.right).mitten.visible and rack._bare[t.right].visible)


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
	var bunch: Node = t._behaviour("house_keys", ROOM)
	t.check("two keys and their fob hang independently", bunch and bunch.links.size() == 3)
	if not bunch or bunch.links.size() != 3:
		return
	var ring: MeshInstance3D = keys.looks
	var rest := ring.global_transform * ring.get_aabb().get_center()
	await t._go(t.left, rest + Vector3.UP * 0.12)
	await t._go(t.left, rest)
	await t._grip(t.left, true)
	t.check("the ring comes away in the hand", keys.holder == t.left)
	await t._go(t.left, rest + Vector3.UP * 0.28, 32)
	await t._frames(45)
	var hanging: Array = []
	for link: RigidBody3D in bunch.links:
		var part := ring.find_child(link.name, false, false) as MeshInstance3D
		var below := (ring.global_transform * ring.get_aabb().get_center()).y - (part.global_transform * part.get_aabb().get_center()).y
		hanging.append(snappedf(below, 0.001))
	t.check("the pieces drop under gravity and stay on the ring (%s)" % [hanging],
			hanging.all(func(h: float) -> bool: return h > 0.005 and h < 0.09))
	await t._go(t.left, rest + Vector3.UP * 0.09, 24)
	await t._grip(t.left, false)
	await t._go(t.left, rest + Vector3.UP * 0.3)
	await t._frames(130)
	var bottom := INF
	var top := -INF
	for piece: MeshInstance3D in [ring, ring.get_node("key one"), ring.get_node("key two"), ring.get_node("key fob")]:
		for point: Vector3 in piece.mesh.get_faces():
			var y := (piece.global_transform * point).y
			bottom = minf(bottom, y)
			top = maxf(top, y)
	var table := t.app.house.get_node("front-hall/side table") as MeshInstance3D
	var surface := (table.global_transform * table.get_aabb()).end.y
	t.check("keys settle on the tabletop without sinking (%.4f to %.4f over %.4f)" % [bottom, top, surface],
			bottom >= surface - 0.0005 and bottom < surface + 0.004 and top < surface + 0.065)
	var landed := ring.global_transform * ring.get_aabb().get_center()
	await t._go(t.right, landed + Vector3.UP * 0.14)
	await t._go(t.right, landed)
	await t._grip(t.right, true)
	await t._go(t.right, landed + Vector3.UP * 0.18, 25)
	t.check("the other hand can pick the settled keys back up", keys.holder == t.right
			and (ring.global_transform * ring.get_aabb().get_center()).y > surface + 0.12
			and bunch.links.all(func(link: RigidBody3D) -> bool: return not link.freeze and link.global_position.y > surface + 0.05))
	await t._grip(t.right, false)
	keys.tidy()
	bunch.tidy()
	t.check("tidying lays all three pieces back on the console", bunch.links.all(func(link: RigidBody3D) -> bool:
		return link.freeze and link.global_transform.is_equal_approx(bunch._homes[bunch.links.find(link)])))


func _grandfather(t: Node) -> void:
	var clock: Node = t._behaviour("grandfather_clock", ROOM)
	t.check("the hall has a working grandfather clock", clock != null)
	if clock == null:
		return
	var house: Node = t.app.house
	var before: Dictionary = house.time_dict()
	house.set_time(23, 59, 59)
	house.set_time(0, 0)
	t.check("midnight starts a count of twelve from the dial", clock._remaining == 11 and is_instance_valid(clock._bell)
			and clock._bell.global_position.distance_to(clock._pivot) < 0.001 and clock._bell.pitch_scale < 0.7)
	house.set_time(0, 0, 2)
	t.check("the count only starts once per hour", clock._remaining == 11)
	house.set_time(14, 59, 59)
	t.check("resetting the time cancels the old count", clock._remaining == 0)
	house.set_time(15, 0)
	t.check("three o'clock has three strokes", clock._remaining == 2)
	for i in 2:
		var hand := SurfaceKnocks.new()
		var weight: AABB = clock._weights[i]
		for k in range(6, -2, -1):
			var here := weight.get_center()
			here.x = weight.position.x - 0.04 * k - 0.002
			hand.step(clock.get_world_3d().direct_space_state, Transform3D.IDENTITY, here, 1.0 / 90.0)
		var note: AudioStreamPlayer3D = clock._notes[i]
		t.check("knocking brass weight %d gives its own metal impact" % i,
				note != null and note.global_position.distance_to(weight.get_center()) < 0.001)
	var post: Vector3 = clock._weights[0].get_center() + Vector3(0.0, 0.0, -0.086)
	var ray := PhysicsRayQueryParameters3D.create(post + Vector3.LEFT * 0.25, post, Layers.HAND_WORLD)
	var wood: Dictionary = clock.get_world_3d().direct_space_state.intersect_ray(ray)
	t.check("the wooden post beside the weight still sounds like wood", not wood.is_empty()
			and Matter.knock_on(wood.collider, wood.shape, "", wood.position) == "door_knock")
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
	await t._frames(52)
	t.check("the running clock advances its hourly count", clock._remaining < 2)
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
	t.check("it swings toward the stair side about the east jamb", door._pivot.x > at.x)
	await t._swing(t.left, door, at, 150, 60)
	t.check("it stops clear of the stair rail (%.0f degrees)" % rad_to_deg(door.angle()), absf(rad_to_deg(door.angle()) - 96) < 3)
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


# The doorbell's chime box hangs high above the front door's hinge side. Its bell push is outside the
# front door now, on the porch, so there is none in the hall.
func _chime(t: Node) -> void:
	var chimes: Array = t.app.house.find_children("doorbell chime", "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return t._in_room(n, ROOM))
	t.check("the doorbell's chime box is in the hall", chimes.size() == 1)
	if chimes.size() == 1:
		var at: Vector3 = (chimes[0] as Node3D).global_position
		t.check("high on the wall over the door's latch side (%.2f m up)" % at.y, at.y > 1.8 and at.y < 2.3 and at.z > 5.1)
	t.check("and no bell push inside: it is on the porch", t._button("moving doorbell button", ROOM) == null and t._button("moving doorbell button", "front-porch") != null)


# Each of the chime's two tubes rings its own note when a knuckle raps it, louder the harder, and rings
# on until a fingertip laid on it stops it. A thing thrown at a tube rings it too; the box rings nothing.
func _strikes(t: Node) -> void:
	var chime: Node = t._behaviour("door_chime", ROOM)
	t.check("the chime box has its behaviour, two tubes and a plunger", chime != null and chime.tubes.size() == 2 and chime.plunger != null)
	if chime == null or chime.tubes.size() != 2:
		return
	var long_1: float = chime._boxes[0].size.y
	var long_2: float = chime._boxes[1].size.y
	t.check("tube 1, the higher note, is the shorter tube (%.2f m, %.2f m)" % [long_1, long_2], long_1 < long_2)
	t.check("each tube has its own recorded note", Sounds.stream("doorbell_ding") != null and Sounds.stream("doorbell_dong") != null)
	var scene := t.get_tree().current_scene
	for i in 2:
		var before: int = chime.struck[i]
		await _rap(t, chime, i, 0.04)   # 4 cm a step at 90 steps a second: a hard rap
		var sound: AudioStreamPlayer3D = chime._ringing[i]
		t.check("a knuckle rapping tube %d rings it once (%d)" % [i + 1, chime.struck[i] - before], chime.struck[i] == before + 1)
		t.check("with tube %d's own note, %s" % [i + 1, chime.NOTES[i]], sound != null and chime.NOTES[i] in sound.stream.resource_path)
		t.check("from the tube, and with no metal knock on top", sound != null and sound.global_position.distance_to(chime._boxes[i].get_center()) < 0.01 and scene.get_child(-1) == sound)
	await _rap(t, chime, 1, 0.009)   # under a centimetre a step: a gentle tap
	var soft: float = chime.last_loud
	await _rap(t, chime, 1, 0.04)
	t.check("a harder rap rings louder (%.1f dB against %.1f dB)" % [chime.last_loud, soft], chime.last_loud > soft + 6.0)
	await t._frames(20)
	t.check("a struck tube rings on by itself", chime.ringing(1))
	var face: Vector3 = chime._boxes[1].get_center() + Vector3(0, 0, -chime._boxes[1].size.z / 2.0 - 0.004)   # just off its face, on the hall's side
	PushButton.fake_tips = [[face, face]]
	await t._frames(20)
	PushButton.fake_tips = []
	t.check("a fingertip laid on it stops it", not chime.ringing(1))
	var thrown: int = chime.struck[0]
	chime.hit(null, chime._boxes[0].get_center(), 2.0)
	t.check("a thing thrown at tube 1 rings it", chime.struck[0] == thrown + 1)
	var box := (chime.get_meta("room") as Node).find_child("doorbell chime", true, false) as MeshInstance3D
	chime.hit(null, box.global_transform * box.get_aabb().get_center(), 2.0)
	t.check("one thrown at the box itself rings neither", chime.struck[0] == thrown + 1)
	chime.tidy()


# A knuckle comes at tube `i` from the hall and crosses its face, `step` metres each 90th of a second,
# as the hand does (lib/surface_knocks.gd).
func _rap(t: Node, chime: Node, i: int, step: float) -> void:
	var hand := SurfaceKnocks.new()
	var tube: AABB = chime._boxes[i]
	var face := tube.get_center().z - tube.size.z / 2.0
	var space: PhysicsDirectSpaceState3D = chime.get_world_3d().direct_space_state
	for k in range(6, -2, -1):
		hand.step(space, Transform3D.IDENTITY, Vector3(tube.get_center().x, tube.get_center().y, face - step * k - 0.002), 1.0 / 90.0)
	await t._frames(8)   # longer than the chime's AGAIN, so the next rap counts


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
	var shut: AABB = door.part.global_transform * (door.part as MeshInstance3D).get_aabb()
	t.check("the shut closet door covers its hole, 90 by 205 cm, with no dark crack beside it (%.3f by %.3f m)" % [shut.size.x, shut.size.y],
			shut.size.x > 0.90 and shut.size.y > 2.04)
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


# The valley picture hangs on the west wall, where the closet door comes round. A hand swings the door to
# its stop and past it: the door stops short of the picture, which stays on its nail.
func _closet_spares_picture(t: Node) -> void:
	var door: Hinge = t._holdable("closet door 1", ROOM)
	var picture: Carried = t._holdable("Loose valley picture", ROOM)
	t.check("a picture hangs beside the closet", door != null and picture != null)
	if door == null or picture == null:
		return
	picture.tidy()
	var hung: Transform3D = picture.body.global_transform
	var shut: AABB = door.part.global_transform * (door.part as MeshInstance3D).get_aabb()
	var knob := Vector3(shut.end.x - 0.05, t.app.house.get_node(ROOM).global_position.y + 1.0, shut.end.z)
	await t._go(t.left, knob + Vector3(0, 0, 0.3))
	await t._go(t.left, knob)
	await t._grip(t.left, true)
	await t._swing(t.left, door, knob, 60)
	await t._swing(t.left, door, knob, 110, 60)
	await t._frames(60)
	t.check("a hand swings the closet door to its stop (%.0f degrees)" % rad_to_deg(door.angle()), door.high - door.angle() < 0.02)
	var frame: AABB = picture.looks.global_transform * picture.looks.get_aabb()
	var leaf: AABB = door.part.global_transform * (door.part as MeshInstance3D).get_aabb()
	var gap := leaf.position.x - frame.end.x
	t.check("wide open, it stops %.1f cm short of the picture" % (gap * 100), gap > 0.02)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3(0.3, 0.3, 0.3))
	await t._frames(90)
	var fell: float = picture.body.global_position.distance_to(hung.origin)
	t.check("and the picture stays on its nail (%.3f m off)" % fell, fell < 0.01)
	door.tidy()
	picture.tidy()


# The light switch by the front door puts the hall's ceiling lamp out, and on again, with a soft click
# (playtest: the hall had no light, and the click was far too loud).
func _lights(t: Node) -> void:
	var switch: Node = null
	var lamp: Node = null
	for b: Node in t.app.house.behaviours:
		var path: String = b.get_script().resource_path
		if path.ends_with("/lamp.gd") and b.prop.name == "ceiling lamp" and t._in_room(b.prop, ROOM):
			lamp = b
		if path.ends_with("/light_switch.gd") and t._in_room(b.plate, ROOM) and b.room.name == ROOM:
			switch = b
	t.check("the front hall has a light switch and a ceiling lamp that lights the room", switch != null and lamp != null and lamp.lights_room)
	if switch == null or lamp == null:
		return
	t.check("the hall's ceiling lamp starts lit", lamp.on and switch.on)
	t.check("the switch clicks softly (%.0f dB)" % switch.click.volume_db, switch.click.volume_db <= -12.0)
	var at: Vector3 = switch.touch.points["switch"]
	var off := at + Vector3(0, 0, -0.2)   # back off the south wall, into the hall
	PushButton.fake_tips = [[at, at]]   # nothing tracks the fake hand, so the switch is told where its fingertip is
	await t._frames(3)
	PushButton.fake_tips = [[off, off]]
	await t._frames(3)
	t.check("a fingertip on the switch darkens the hall, and its ceiling lamp goes out", not switch.on and not lamp.on)
	var first_off: AudioStream = switch.click.stream
	t.check("the off stroke plays at the plate", first_off == Sounds.decoded(Sounds.takes("wall_off")[0]) and switch.click.global_position.is_equal_approx(at))
	await t.get_tree().create_timer(TouchPoints.QUIET + 0.1).timeout
	PushButton.fake_tips = [[at, at]]
	await t._frames(3)
	PushButton.fake_tips = []
	await t._frames(3)
	t.check("touched again, it lights the hall again", switch.on and lamp.on)
	t.check("the return stroke has its own recording", switch.click.stream == Sounds.decoded(Sounds.takes("wall_on")[0]) and switch.click.stream != first_off)
	switch.flip()
	t.check("the next throw in the same direction uses another take", switch.click.stream == Sounds.decoded(Sounds.takes("wall_off")[1]) and switch.click.stream != first_off)
	var last: AudioStream = switch.click.stream
	switch.tidy()
	t.check("tidying changes the lights without a fresh click", switch.on and switch.click.stream == last)
