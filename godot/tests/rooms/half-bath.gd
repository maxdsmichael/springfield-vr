# The half bath's own test, run by tests/test_house.gd (see README.md here): its door and lock, the
# toilet's lid, seat and flush, the sink's taps, the hand towel and the paper roll, each worked by a hand.
extends RefCounted

const ROOM := "half-bath"


func run(t: Node) -> void:
	await _door(t)
	await _toilet(t)
	await _sink(t)
	await _towel(t)
	await _paper(t)


# The door from the kitchen hallway swings into the room, and its thumb-turn locks it.
func _door(t: Node) -> void:
	var door: Door = t._holdable("kitchen hallway door", ROOM)
	t.check("the half bath has a door with two knobs and a lock", door != null and door.knobs.size() == 2 and door.lock != null)
	if door == null or door.lock == null:
		return
	var inside: Node3D = door.knobs[0] if door.knobs[0].global_position.z < door.knobs[1].global_position.z else door.knobs[1]   # north is -z
	var at: Vector3 = inside.global_position
	await t._go(t.left, at + Vector3(0, 0.1, -0.3))
	await t._go(t.left, at)
	await t._grip(t.left, true)
	t.check("a hand takes the half bath door by its knob", door.holder == t.left)
	await t._swing(t.left, door, at, 60)
	await t._grip(t.left, false)
	await t._frames(20)
	t.check("the door swings open into the half bath (%.0f degrees)" % rad_to_deg(door.angle()), absf(rad_to_deg(door.angle()) - 60) < 8)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.3, -0.3))
	door.set_angle(0.0)
	await t._frames(2)
	door.lock.turn_to(door.lock.high)
	t.check("its thumb-turn locks it", door.locked())
	await t._go(t.left, at + Vector3(0, 0.1, -0.3))
	await t._go(t.left, at)
	await t._grip(t.left, true)
	await t._swing(t.left, door, at, 40)
	t.check("locked, it stays shut in the hand (%.1f degrees)" % rad_to_deg(door.angle()), absf(door.angle()) < 0.01)
	await t._grip(t.left, false)
	await t._go(t.left, at + Vector3(0, 0.3, -0.4))
	door.lock.turn_to(0.0)
	t.check("turned back, it is unlocked", not door.locked())


# Lid up, seat up, seat down, lid down; then the handle flushes it.
func _toilet(t: Node) -> void:
	var toilet: Node = t._behaviour("toilet")
	var lid: Hinge = t._holdable("moving toilet lid", ROOM)
	var seat: Hinge = t._holdable("moving toilet seat", ROOM)
	t.check("the toilet has a lid and a seat on hinges, and its behaviour", toilet != null and lid != null and seat != null)
	if toilet == null or lid == null or seat == null:
		return
	t.check("with the lid down, a hand can't get at the seat", not seat.takeable(t.left))
	var lid_front := _front_of(lid)
	await t._go(t.left, lid_front + Vector3(0, 0.3, 0.2))
	await t._go(t.left, lid_front)
	await t._grip(t.left, true)
	t.check("a hand takes the lid by its front edge", lid.holder == t.left)
	await t._swing(t.left, lid, lid_front, 100)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.2, 0.3))
	t.check("the lid lifts and stays up (%.0f degrees)" % rad_to_deg(lid.angle()), rad_to_deg(lid.angle()) > 90)
	t.check("lid up, the seat can be taken", seat.takeable(t.left))

	var seat_front := _front_of(seat)
	await t._go(t.left, seat_front + Vector3(0, 0.2, 0.2))
	await t._go(t.left, seat_front)
	await t._grip(t.left, true)
	t.check("a hand takes the seat by its front", seat.holder == t.left)
	await t._swing(t.left, seat, seat_front, 90)
	t.check("the seat lifts (%.0f degrees)" % rad_to_deg(seat.angle()), rad_to_deg(seat.angle()) > 80)
	t.check("seat up, the lid stays where it is", not lid.takeable(t.right))
	await t._swing(t.left, seat, seat_front, 2, rad_to_deg(seat.angle()))
	await t._grip(t.left, false)
	await t._frames(40)
	t.check("brought down and let go, the seat closes onto the bowl", absf(seat.angle()) < 0.01)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.2, 0.3))

	var lifted := _turned(lid, lid_front)
	await t._go(t.left, lifted + Vector3(0, 0.1, 0.2))
	await t._go(t.left, lifted)
	await t._grip(t.left, true)
	t.check("a hand takes the lifted lid", lid.holder == t.left)
	await t._swing(t.left, lid, lid_front, 2, rad_to_deg(lid.angle()))
	await t._grip(t.left, false)
	await t._frames(40)
	t.check("brought down and let go, the lid closes onto the seat", absf(lid.angle()) < 0.01)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.3, 0.3))

	var handle: PushButton = t._button("moving toilet handle", ROOM)
	t.check("the toilet has a flush handle", handle != null)
	if handle == null:
		return
	var water: Node3D = toilet.water
	var full: Vector3 = water.position
	await t._press(handle)
	t.check("pushed down by a fingertip, the handle flushes it", toilet.flushing() and toilet.flushes == 1)
	await t._frames(72)
	t.check("the water swirls round and sinks (%.3f m down)" % (full.y - water.position.y),
			water.position.y < full.y - 0.01 and not water.basis.is_equal_approx(Basis.IDENTITY))
	await t._press(handle)
	t.check("pressed again mid-flush, it doesn't start over", toilet.flushes == 1)
	await t._frames(int(72 * (toilet.SWIRL + toilet.REFILL)))
	t.check("then the bowl fills again and lies still", not toilet.flushing() and water.position.is_equal_approx(full) and not toilet.is_processing())


# Where a hand takes a lid or seat that is shut: the middle of its front edge (south is +z).
func _front_of(hinge: Hinge) -> Vector3:
	var box: AABB = hinge.part.global_transform * (hinge.part as MeshInstance3D).mesh.get_aabb()
	return Vector3(box.get_center().x, box.end.y, box.end.z - 0.02)


# Where a point on a shut hinge's part is, with the part turned open as it is now.
func _turned(hinge: Hinge, shut_point: Vector3) -> Vector3:
	var pivot: Vector3 = hinge.get("_pivot")
	return pivot + Basis(hinge.get("_axis"), hinge.angle()) * (shut_point - pivot)


# The hot tap, turned by a hand, runs water into the basin; turned back, it stops.
func _sink(t: Node) -> void:
	var tap: Node = t._behaviour("tap (sink)")
	var hot: Knob = t._holdable("moving tap hot", ROOM)
	t.check("the sink has a tap behaviour and a hot tap", tap != null and hot != null)
	if tap == null or hot == null:
		return
	var at: Vector3 = hot.part.global_position
	await t._go(t.left, at + Vector3(-0.3, 0.1, 0))
	await t._go(t.left, at + Vector3(0, 0.03, 0))
	await t._grip(t.left, true)
	t.check("a hand takes the hot tap", hot.holder == t.left)
	t.left.global_basis = Basis(Vector3.UP, deg_to_rad(80))
	await t._frames(5)
	await t._grip(t.left, false)
	t.left.global_basis = Basis.IDENTITY
	await t._frames(72)
	var basin: Vessel = tap.basins[0]
	t.check("turned, the hot tap runs water into the basin (flow %.2f, %.2f l)" % [tap.water.flow, basin.water], tap.water.flow > 0.5 and basin.water > 0.02)
	await t._go(t.left, at + Vector3(-0.3, 0.2, 0))
	tap.run(false)
	await t._frames(360)
	t.check("shut, the basin drains (%.3f l)" % basin.water, tap.water.flow == 0.0 and basin.water < 0.01)


# The hand towel hangs over its ring, and comes off it in the hand.
func _towel(t: Node) -> void:
	var towel: Cloth = t._holdable("moving hand towel", ROOM)
	t.check("the towel ring has a cloth towel", towel != null and towel.rag)
	if towel == null:
		return
	await t._frames(20)
	t.check("the towel hangs on its ring (%.2f m off)" % towel.out_of_place(), not towel.loose and towel.out_of_place() < 0.05)
	var hem: Vector3 = towel.soft.get_point_transform(towel._foot)
	await t._go(t.left, hem + Vector3(-0.4, 0.1, 0), 30)
	await t._go(t.left, hem + Vector3(-0.02, 0.05, 0))
	await t._grip(t.left, true)
	t.check("a hand takes the towel, and it comes off its ring", towel.holder == t.left and towel.loose)
	await t._go(t.left, hem + Vector3(-0.5, 0.3, 0), 40)
	await t._frames(10)
	var in_hand: Vector3 = towel.soft.get_point_transform(towel._point)
	t.check("it comes with the hand (%.2f m from it)" % in_hand.distance_to(t.left.global_position), in_hand.distance_to(t.left.global_position) < 0.1)
	await t._grip(t.left, false)
	await t._frames(30)


# The paper roll: spun, paper unrolls; the strip's end pulled gently comes out with the hand; a sharp
# tug tears it off, into the hand.
func _paper(t: Node) -> void:
	var paper: Node = t._behaviour("paper_roll")
	var roll: Spin = t._holdable("moving paper roll", ROOM)
	t.check("the paper holder has a roll that spins, and its behaviour", paper != null and roll != null)
	if paper == null or roll == null:
		return
	var start: float = paper.length
	roll.spin_at(paper._unrolls * 8.0)
	await t._frames(40)
	t.check("spun the right way, paper unrolls (%.2f to %.2f m)" % [start, paper.length], paper.length > start + 0.1)
	roll.tidy()
	paper.tidy()
	await t._frames(2)
	var tip: Vector3 = paper.end.part.global_position
	var front: Vector3 = paper._front
	await t._go(t.left, tip + front * 0.3 + Vector3(0, 0.1, 0))
	await t._go(t.left, tip + front * 0.01)
	await t._grip(t.left, true)
	t.check("a hand takes the end of the paper", paper.end.holder == t.left)
	var turned: float = roll.angle()
	var low := tip + Vector3(0, -0.2, 0) + front * 0.1
	await t._go(t.left, low, 60)
	await t._frames(5)
	t.check("pulled gently, the paper comes out with the hand (%.2f m off the roll)" % paper.length, paper.length > 0.2 and paper.pieces.is_empty())
	t.check("and the roll turns to let it go (%.1f radians)" % (roll.angle() - turned), absf(roll.angle() - turned) > 1.0)
	await t._go(t.left, low + Vector3(0, -0.2, 0) + front * 0.1, 3)
	await t._frames(3)
	var held = t.app.grabber.holding.get(t.left, {}).get("thing")
	t.check("a sharp tug tears it off: the hand holds a loose piece (%d pieces, holding %s, %.2f m left hanging)" % [paper.pieces.size(), held, paper.length],
			paper.pieces.size() == 1 and held == paper.pieces[0] and paper.length == paper.END)
	await t._grip(t.left, false)
	var dropped_from: float = paper.pieces[0].body.global_position.y if paper.pieces.size() > 0 else 0.0
	await t._frames(90)
	t.check("let go, the torn piece falls", paper.pieces.size() > 0 and paper.pieces[0].body.global_position.y < dropped_from - 0.1)
	paper.tidy()
	t.check("tidied, the torn paper is gone and a short end hangs again", paper.pieces.is_empty() and paper.length == paper.END)
