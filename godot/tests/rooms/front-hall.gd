# The front hall's own test, run by tests/test_house.gd (see README.md here): the front door and its
# deadbolt, the doorbell, and the jackets on their pegs.
extends RefCounted

const ROOM := "front-hall"


func run(t: Node) -> void:
	await _front_door(t)
	await _doorbell(t)
	for jacket in ["moving jacket brown", "moving coat green", "moving jacket red"]:
		await _jacket(t, jacket)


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


# The doorbell: a fingertip pushes the button and the chime rings ding, then dong as it comes back out.
# Something thrown at the button rings it too.
func _doorbell(t: Node) -> void:
	var bell: Node = t._behaviour("doorbell (doorbell)")
	var button: PushButton = t._button("moving doorbell button", ROOM)
	t.check("there is a doorbell with a button", bell != null and button != null)
	if bell == null or button == null:
		return
	var at := button.part.global_position
	t.check("the bell push is by the front door at hand height (%.2f m up)" % at.y, at.y > 1.0 and at.y < 1.3)
	t.check("its sounds have been made", Sounds.stream("doorbell_ding") != null and Sounds.stream("doorbell_dong") != null)
	await t._press(button)
	t.check("pushed in, it rings ding (%d)" % bell.rang, bell.rang == 1)
	await t._frames(40)
	t.check("let out, it rings dong after it (%d)" % bell.donged, bell.donged == 1)
	bell.hit(null, at, 4.0)
	await t._frames(40)
	t.check("something thrown at the button rings it too (%d, %d)" % [bell.rang, bell.donged], bell.rang == 2 and bell.donged == 2)
	bell.hit(null, at + Vector3(0, 0.9, 0), 4.0)
	await t._frames(10)
	t.check("but not something thrown at the chime box", bell.rang == 2)


# A jacket hangs folded over its peg. A hand takes it off, it comes with the hand, and let go it lies on
# the floor. Tidying hangs it back.
func _jacket(t: Node, jacket: String) -> void:
	var rag: Cloth = t._holdable(jacket, ROOM)
	t.check("%s hangs on its peg" % jacket, rag != null and rag.rag and not rag.loose and rag.out_of_place() < 0.05)
	if rag == null:
		return
	var top: Vector3 = rag.soft.get_point_transform(rag._pins[rag._columns])
	t.check("%s hangs from a peg at coat height (%.2f m)" % [jacket, top.y], top.y > 1.55 and top.y < 1.8)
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
