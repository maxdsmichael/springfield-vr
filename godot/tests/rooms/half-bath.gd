# The half bath's own test, run by tests/test_house.gd (see README.md here): its door and lock, the
# toilet's lid, seat and flush, the sink's taps, the hand towel and the paper roll, each worked by a hand;
# then "Tidy the room" puts it all back.
extends RefCounted

const ROOM := "half-bath"
const ToiletShape := preload("res://tests/toilet_shape.gd")

var heard: Array[String] = []   # the sounds played, by name, newest last
var _take := RegEx.create_from_string("_(?:take)?\\d+$")   # paper_tear_2 is a take of paper_tear


func run(t: Node) -> void:
	var listen := func(node: Node):
		if node is AudioStreamPlayer3D and node.stream:
			heard.append(_take.sub(node.stream.resource_path.get_file().get_basename(), ""))
	t.get_tree().node_added.connect(listen)
	await _door(t)
	await _toilet(t)
	await _sink(t)
	await _towel(t)
	await _paper(t)
	await _mirror_and_soap(t)
	await t._room_light(ROOM)
	await _tidy(t)
	t.get_tree().node_added.disconnect(listen)


# How many times that sound has played since `since` sounds were heard.
func _played(sound: String, since: int) -> int:
	return heard.slice(since).count(sound)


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
	await ToiletShape.check(t, toilet, ROOM)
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
	var since := heard.size()
	await t._swing(t.left, seat, seat_front, 2, rad_to_deg(seat.angle()))
	await t._grip(t.left, false)
	await t._frames(40)
	t.check("brought down and let go, the seat closes onto the bowl, with a clack", absf(seat.angle()) < 0.01 and _played("toilet_clack", since) == 1)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.2, 0.3))

	var lifted := _turned(lid, lid_front)
	await t._go(t.left, lifted + Vector3(0, 0.1, 0.2))
	await t._go(t.left, lifted)
	await t._grip(t.left, true)
	t.check("a hand takes the lifted lid", lid.holder == t.left)
	since = heard.size()
	await t._swing(t.left, lid, lid_front, 2, rad_to_deg(lid.angle()))
	await t._grip(t.left, false)
	await t._frames(40)
	t.check("brought down and let go, the lid closes onto the seat, with a clack", absf(lid.angle()) < 0.01 and _played("toilet_clack", since) == 1)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.3, 0.3))

	# The lid lifted only part way: the seat lifted under it stops just short of it, not through it.
	await t._go(t.left, lid_front + Vector3(0, 0.3, 0.2))
	await t._go(t.left, lid_front)
	await t._grip(t.left, true)
	await t._swing(t.left, lid, lid_front, 70)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.2, 0.3))
	t.check("the lid lifted part way stays there (%.0f degrees)" % rad_to_deg(lid.angle()), absf(rad_to_deg(lid.angle()) - 70) < 6)
	await t._go(t.left, seat_front + Vector3(0, 0.2, 0.2))
	await t._go(t.left, seat_front)
	await t._grip(t.left, true)
	t.check("a hand takes the seat under it", seat.holder == t.left)
	t.check("held, the seat may go only as high as just under the lid (%.0f degrees, lid %.0f)" % [rad_to_deg(seat.high), rad_to_deg(lid.angle())],
			absf(seat.high - (lid.angle() - toilet.GAP)) < 0.01)
	await t._swing(t.left, seat, seat_front, 75)
	t.check("lifted further, the seat stops under the lid (seat %.0f, lid %.0f degrees)" % [rad_to_deg(seat.angle()), rad_to_deg(lid.angle())],
			seat.angle() < lid.angle() - deg_to_rad(1.0) and rad_to_deg(seat.angle()) > 55)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.1, 0.4))
	seat.set_angle(0.0)   # both put down again for the flush, as above
	lid.set_angle(0.0)
	await t._frames(2)

	var handle: PushButton = t._button("moving toilet handle", ROOM)
	t.check("the toilet has a flush handle", handle != null)
	if handle == null:
		return
	var water: Node3D = toilet.water
	var full: Vector3 = water.position
	since = heard.size()
	await t._press(handle)
	t.check("pushed down by a fingertip, the handle flushes it, with a rush", toilet.flushing() and toilet.flushes == 1 and _played("toilet_flush", since) == 1)
	await t._frames(72)
	var surface: AABB = toilet.whirl.global_transform * toilet.whirl.mesh.get_aabb()
	var pool: AABB = water.global_transform * water.mesh.get_aabb()
	t.check("the visible whirlpool dips inside the bowl while its rim stays oval",
			toilet.whirl.visible and not water.visible and absf(toilet._phase) > 0.1
			and surface.position.y < pool.position.y - 0.01 and surface.position.y > pool.position.y - 0.085
			and surface.size.x < pool.size.x and surface.size.z < pool.size.z)
	await t._press(handle)
	t.check("pressed again mid-flush, it doesn't start over", toilet.flushes == 1)
	await t._frames(int(72 * (toilet.SWIRL + toilet.REFILL)))
	t.check("then the bowl fills again, with a hiss, and lies still", not toilet.flushing() and water.visible and water.position.is_equal_approx(full) and not toilet.is_processing()
			and not toilet.whirl.visible and _played("toilet_refill", since) == 1)
	toilet.flush()
	var first: AABB = toilet.whirl.global_transform * toilet.whirl.mesh.get_aabb()
	t.check("even before the next frame the flush is fitted to the full bowl",
			toilet.whirl.visible and pool.grow(0.001).encloses(first))
	toilet.tidy()


# Where a hand takes a lid or seat that is shut: the middle of its front edge (south is +z).
func _front_of(hinge: Hinge) -> Vector3:
	var box: AABB = hinge.part.global_transform * (hinge.part as MeshInstance3D).mesh.get_aabb()
	return Vector3(box.get_center().x, box.end.y, box.end.z - 0.02)


# Where a point on a shut hinge's part is, with the part turned open as it is now.
func _turned(hinge: Hinge, shut_point: Vector3) -> Vector3:
	var pivot: Vector3 = hinge.get("_pivot")
	return pivot + Basis(hinge.get("_axis"), hinge.angle()) * (shut_point - pivot)


# Each tap, turned by a hand, runs water into the basin; turned back by the hand, it stops and the
# basin drains. The basin is oval, and so is its water.
func _sink(t: Node) -> void:
	var tap: Node = t._behaviour("tap (sink)")
	var hot: Knob = t._holdable("moving tap hot", ROOM)
	var cold: Knob = t._holdable("moving tap cold", ROOM)
	t.check("the sink has a tap behaviour and hot and cold taps", tap != null and hot != null and cold != null)
	if tap == null or hot == null or cold == null:
		return
	var basin: Vessel = tap.basins[0]
	t.check("its basin is oval", basin.round)
	t.check("facing the east-wall sink, hot is on the left (CCW) and cold is on the right (CW)",
			hot.part.global_position.z < cold.part.global_position.z
			and (hot.part.global_basis * hot.axis).y > 0.9 and (cold.part.global_basis * cold.axis).y < -0.9)
	for knob: Knob in [hot, cold]:
		var which := "hot" if knob == hot else "cold"
		var on := 80.0 if knob == hot else -80.0   # the hot tap turns one way, the cold the other
		await _twist(t, knob, on)
		await t._frames(72)
		t.check("turned, the %s tap runs water into the basin (flow %.2f, %.2f l)" % [which, tap.water.flow, basin.water], tap.water.flow > 0.5 and basin.water > 0.02)
		await _twist(t, knob, -on)
		t.check("turned back by the hand, the %s tap is off" % which, knob.angle == 0.0 and tap.water.flow == 0.0)
		await t._frames(360)
		t.check("shut, the basin drains (%.3f l)" % basin.water, basin.water < 0.01)


# A hand takes a tap from above, twists it that many degrees about the up line and lets go.
func _twist(t: Node, knob: Knob, degrees: float) -> void:
	var at: Vector3 = knob.part.global_position
	await t._go(t.left, at + Vector3(-0.3, 0.1, 0))
	await t._go(t.left, at + Vector3(0, 0.03, 0))
	await t._grip(t.left, true)
	t.check("a hand takes the tap", knob.holder == t.left)
	t.left.global_basis = Basis(Vector3.UP, deg_to_rad(degrees))
	await t._frames(5)
	await t._grip(t.left, false)
	t.left.global_basis = Basis.IDENTITY
	await t._go(t.left, at + Vector3(-0.3, 0.2, 0))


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


# The paper roll: turned by a hand, paper unrolls, and turned back it rolls up again; the strip's end
# pulled gently comes out with the hand; a sharp tug tears it off, into the hand, and so does pulling it
# out further than a metre, however gently.
func _paper(t: Node) -> void:
	var paper: Node = t._behaviour("paper_roll (paper holder)")
	var roll: Spin = t._holdable("moving paper roll", ROOM)
	t.check("the paper holder has a roll that spins, and its behaviour", paper != null and roll != null)
	if paper == null or roll == null:
		return
	var front: Vector3 = paper._front
	var start: float = paper.length
	var on_roll: Vector3 = paper._centre + Vector3.UP * paper._radius - front * 0.03   # on top of the roll, toward the wall
	await t._go(t.left, on_roll + Vector3(0, 0.25, 0.1))
	await t._go(t.left, on_roll)
	await t._grip(t.left, true)
	t.check("a hand on top of the roll takes the roll, not the paper", roll.holder == t.left and paper.end.holder == null)
	var turn: float = 270.0 * paper._unrolls
	await t._swing(t.left, roll, on_roll, turn)
	var unrolled: float = paper.length
	t.check("turned the right way by the hand, paper unrolls (%.2f to %.2f m)" % [start, unrolled], unrolled > start + 0.15)
	await t._swing(t.left, roll, on_roll, 0.0, turn)
	t.check("turned back, it rolls up again (%.2f m)" % paper.length, paper.length < unrolled - 0.15)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.2, 0.3))
	await t._frames(30)
	roll.tidy()
	paper.tidy()
	await t._frames(2)

	var tip: Vector3 = paper.end.part.global_position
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
	var since := heard.size()
	await t._go(t.left, low + Vector3(0, -0.2, 0) + front * 0.1, 3)
	await t._frames(3)
	var held = t.app.grabber.held(t.left)
	t.check("a sharp tug tears it off: the hand holds a loose piece (%d pieces, holding %s, %.2f m left hanging)" % [paper.pieces.size(), held, paper.length],
			paper.pieces.size() == 1 and held == paper.pieces[0] and paper.length == paper.END)
	t.check("it rustles as it comes out, and rips", _played("paper_tear", since) == 1 and heard.has("paper_rustle"))
	await t._grip(t.left, false)
	var dropped_from: float = paper.pieces[0].body.global_position.y if paper.pieces.size() > 0 else 0.0
	await t._frames(90)
	t.check("let go, the torn piece falls", paper.pieces.size() > 0 and paper.pieces[0].body.global_position.y < dropped_from - 0.1)

	# Pulled slowly out into the room, past a metre: it tears by itself.
	await t._go(t.left, t.left.global_position + Vector3(0, 0.3, 0))
	tip = paper.end.part.global_position
	await t._go(t.left, tip + front * 0.3 + Vector3(0, 0.1, 0))
	await t._go(t.left, tip + front * 0.01)
	await t._grip(t.left, true)
	t.check("a hand takes the short end again", paper.end.holder == t.left)
	await t._go(t.left, tip + front * 0.92 + Vector3(0, -0.45, 0), 160)
	await t._frames(3)
	held = t.app.grabber.held(t.left)
	t.check("pulled gently out past a metre, it tears (%d pieces, holding %s)" % [paper.pieces.size(), held],
			paper.pieces.size() == 2 and held == paper.pieces[1] and paper.length == paper.END)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.4, 0))
	await t._frames(30)


# Zero-lag 3D bathroom mirror (hot-tap steam fogging!) and slippery wet soap bar squirting out of a fist.
func _mirror_and_soap(t: Node) -> void:
	var mirror_b: Node = null
	var soap_b: Node = null
	for b: Node in t.app.house.behaviours:
		if not b.has_meta("room") or b.get_meta("room").name != ROOM:
			continue
		var sp: String = b.get_script().resource_path
		if sp.ends_with("/mirror.gd"):
			mirror_b = b
		elif sp.ends_with("/soap_bar.gd"):
			soap_b = b
	var soap_c: Carried = t._holdable("Loose soap bar", ROOM)
	t.check("the half bath has its 3D mirror behaviour and a pink soap bar on the sink ledge",
			mirror_b != null and mirror_b.glass_mesh != null and soap_b != null and soap_c != null)
	if mirror_b:
		var hot: Knob = t._holdable("moving tap hot", ROOM)
		if hot:
			hot.turn_to(deg_to_rad(80.0))
			hot.turned.emit(1)
			await t._frames(40)
			t.check("running the hot tap steams up the bathroom mirror (steam=%.2f)" % mirror_b.steam_level,
					mirror_b.steam_level > 0.05)
			hot.turn_to(0.0)
			hot.turned.emit(0)
			mirror_b.tidy()
	if soap_b and soap_c:
		var pulled := {}
		var real_trig: Callable = t.app.grabber.trigger
		t.app.grabber.trigger = func(c: XRController3D) -> bool: return pulled.get(c, false)
		var s_at := soap_c.body.global_transform * soap_c.box.get_center()
		await t._go(t.left, s_at + Vector3(-0.2, 0.1, 0), 8)
		await t._go(t.left, s_at, 6)
		await t._grip(t.left, true)
		await t._go(t.left, s_at + Vector3(-0.22, 0.12, 0), 22)
		await t._frames(5)
		soap_b.wet(1.0)
		var since := heard.size()
		pulled[t.left] = true
		await t._frames(4)
		pulled[t.left] = false
		t.app.grabber.trigger = real_trig
		t.check("squeezing a wet bar of soap shoots it out of your fist with a cartoon slip (%d slips)" % soap_b.slips,
				soap_b.slips == 1 and soap_c.holder == null and _played("soap_slip", since) == 1)
		await t._grip(t.left, false)
		soap_c.tidy()
		soap_b.tidy()
		await t._frames(4)


# "Tidy the room": everything a hand moved here goes back. Twice: with the door standing open, then
# with it locked.
func _tidy(t: Node) -> void:
	var door: Door = t._holdable("kitchen hallway door", ROOM)
	var toilet: Node = t._behaviour("toilet")
	var tap: Node = t._behaviour("tap (sink)")
	var towel: Cloth = t._holdable("moving hand towel", ROOM)
	var paper: Node = t._behaviour("paper_roll (paper holder)")
	if door == null or toilet == null or tap == null or towel == null or paper == null:
		t.check("the half bath has everything to tidy", false)
		return
	door.set_angle(deg_to_rad(50))
	toilet.lid.set_angle(deg_to_rad(100))
	toilet.seat.set_angle(deg_to_rad(90))
	toilet.flush()
	tap.run(true)
	paper.roll.spin_at(paper._unrolls * 6.0)
	await t._frames(30)
	t.check("before tidying: the door open, the lid and seat up, a flush, a tap running, the towel off, torn paper about",
			door.angle() > 0.5 and toilet.flushing() and tap.water.flow > 0.5 and towel.loose and paper.pieces.size() > 0 and paper.length > paper.END)
	t.app.house.tidy()
	await t._frames(40)
	t.check("tidied, the door is shut (%.1f degrees)" % rad_to_deg(door.angle()), absf(door.angle()) < 0.01)
	t.check("the lid and seat are down", absf(toilet.lid.angle()) < 0.01 and absf(toilet.seat.angle()) < 0.01)
	t.check("the water is still", not toilet.flushing() and not toilet.whirl.visible)
	t.check("the taps are off", tap.water.flow == 0.0)
	t.check("the towel hangs on its ring again (%.2f m off)" % towel.out_of_place(), not towel.loose and towel.out_of_place() < 0.05)
	t.check("the torn paper is gone and a short end hangs from a still roll", paper.pieces.is_empty() and paper.length == paper.END and absf(paper.roll.angle()) < 0.01)
	door.lock.turn_to(door.lock.high)
	t.check("locked", door.locked())
	t.app.house.tidy()
	await t._frames(5)
	t.check("tidied again, the door is unlocked", not door.locked())
