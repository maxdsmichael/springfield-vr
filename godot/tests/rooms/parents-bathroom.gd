# Homer and Marge's bathroom's own test, run by tests/test_house.gd (see README.md here): its door and
# lock, the toilet's lid, seat and flush, the shower curtain, the bath's taps and drain, the mirror
# cabinet and what is in it, and the rubber duck (squeezed, thrown, floating), each worked by a hand;
# then "Tidy the room" puts it all back.
extends RefCounted

const ROOM := "parents-bathroom"

var heard: Array[String] = []   # the sounds played, by name, newest last (a sound's second or third take counts as it)
var _take := RegEx.create_from_string("_take\\d+$")


func run(t: Node) -> void:
	var listen := func(node: Node):
		if node is AudioStreamPlayer3D and node.stream:
			heard.append(_take.sub(node.stream.resource_path.get_file().get_basename(), ""))
	t.get_tree().node_added.connect(listen)
	await _door(t)
	await _toilet(t)
	await _curtain(t)
	await _bath(t)
	await _cabinet(t)
	await _duck(t)
	await _tidy(t)
	t.get_tree().node_added.disconnect(listen)


# How many times that sound has played since `since` sounds were heard.
func _played(sound: String, since: int) -> int:
	return heard.slice(since).count(sound)


# This room's behaviour of that script (the half bath has a toilet and a tap too). By its script, not its
# name: two behaviours called "toilet (toilet)" can't both keep the name.
func _mine(t: Node, script_name: String) -> Node:
	for b: Node in t.app.house.behaviours:
		if b.get_script().resource_path.get_file().get_basename() == script_name and b.has_meta("room") and b.get_meta("room").name == ROOM:
			return b
	return null


func _centre(part: Node3D) -> Vector3:
	return part.global_transform * (part as MeshInstance3D).mesh.get_aabb().get_center()


# The door from the bedroom swings into the bathroom, and its thumb-turn locks it from inside.
func _door(t: Node) -> void:
	var door: Door = t._holdable("parents bedroom door", ROOM)
	t.check("the bathroom has a door with two knobs and a lock", door != null and door.knobs.size() == 2 and door.lock != null)
	if door == null or door.lock == null:
		return
	var inside: Node3D = door.knobs.filter(func(k: Node3D) -> bool: return not String(k.name).ends_with("beyond"))[0]
	var at: Vector3 = inside.global_position
	await t._go(t.left, at + Vector3(0, 0.1, -0.3))
	await t._go(t.left, at)
	await t._grip(t.left, true)
	t.check("a hand takes the bathroom door by its inside knob", door.holder == t.left)
	await t._swing(t.left, door, at, 80)
	await t._grip(t.left, false)
	await t._frames(20)
	t.check("the door swings open into the bathroom (%.0f degrees)" % rad_to_deg(door.angle()), absf(rad_to_deg(door.angle()) - 80) < 8)
	await t._go(t.left, t.left.global_position + Vector3(0.3, 0.3, -0.3))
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


# The toilet faces west, its tank on the east wall: the half bath's, turned. Lid up, seat up, seat
# down, lid down; then the handle flushes it.
func _toilet(t: Node) -> void:
	var toilet: Node = _mine(t, "toilet")
	var lid: Hinge = t._holdable("moving toilet lid", ROOM)
	var seat: Hinge = t._holdable("moving toilet seat", ROOM)
	t.check("the toilet has a lid and a seat on hinges, and the toilet behaviour", toilet != null and lid != null and seat != null)
	if toilet == null or lid == null or seat == null:
		return
	t.check("with the lid down, a hand can't get at the seat", not seat.takeable(t.left))
	var lid_front := _front_of(lid)
	await t._go(t.left, lid_front + Vector3(-0.2, 0.3, 0))
	await t._go(t.left, lid_front)
	await t._grip(t.left, true)
	t.check("a hand takes the lid by its front edge", lid.holder == t.left)
	await t._swing(t.left, lid, lid_front, 100)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3(-0.3, 0.2, 0))
	t.check("the lid lifts toward the wall and stays up (%.0f degrees)" % rad_to_deg(lid.angle()), rad_to_deg(lid.angle()) > 90)
	t.check("lid up, the seat can be taken", seat.takeable(t.left))

	var seat_front := _front_of(seat)
	await t._go(t.left, seat_front + Vector3(-0.2, 0.2, 0))
	await t._go(t.left, seat_front)
	await t._grip(t.left, true)
	t.check("a hand takes the seat by its front", seat.holder == t.left)
	await t._swing(t.left, seat, seat_front, 90)
	t.check("the seat lifts (%.0f degrees)" % rad_to_deg(seat.angle()), rad_to_deg(seat.angle()) > 80)
	var since := heard.size()
	await t._swing(t.left, seat, seat_front, 2, rad_to_deg(seat.angle()))
	await t._grip(t.left, false)
	await t._frames(40)
	t.check("brought down and let go, the seat closes onto the bowl, with a clack", absf(seat.angle()) < 0.01 and _played("toilet_clack", since) == 1)
	await t._go(t.left, t.left.global_position + Vector3(-0.3, 0.2, 0))

	await _take_open(t, lid, lid_front)
	t.check("a hand takes the lifted lid", lid.holder == t.left)
	since = heard.size()
	await t._swing(t.left, lid, lid_front, 2, rad_to_deg(lid.angle()))
	await t._grip(t.left, false)
	await t._frames(40)
	t.check("brought down and let go, the lid closes onto the seat, with a clack (%.1f degrees, %d clacks)" % [rad_to_deg(lid.angle()), _played("toilet_clack", since)],
			absf(lid.angle()) < 0.01 and _played("toilet_clack", since) == 1)
	await t._go(t.left, t.left.global_position + Vector3(-0.3, 0.3, 0))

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
	await t._frames(int(72 * (toilet.SWIRL + toilet.REFILL)))
	t.check("then the bowl fills again, with a hiss, and lies still", not toilet.flushing() and water.visible and water.position.is_equal_approx(full) and _played("toilet_refill", since) == 1)


# Where a hand takes a lid or seat that is shut: the middle of its front edge. The toilet faces west (-x).
func _front_of(hinge: Hinge) -> Vector3:
	var box: AABB = hinge.part.global_transform * (hinge.part as MeshInstance3D).mesh.get_aabb()
	return Vector3(box.position.x + 0.02, box.end.y, box.get_center().z)


# A hand takes an open lid or door by the point that was `shut_point` when it was shut. It comes at it
# edge on, from beyond that point, so it doesn't push the thing further open on the way: a hand that
# did would take it further round than the test then swings it back.
func _take_open(t: Node, hinge: Hinge, shut_point: Vector3) -> void:
	var at := _turned(hinge, shut_point)
	var outward: Vector3 = (at - hinge.get("_pivot")).slide(hinge.get("_axis")).normalized()
	await t._go(t.left, at + outward * 0.2)
	await t._go(t.left, _turned(hinge, shut_point))
	await t._grip(t.left, true)


# Where a point on a shut hinge's part is, with the part turned open as it is now.
func _turned(hinge: Hinge, shut_point: Vector3) -> Vector3:
	var pivot: Vector3 = hinge.get("_pivot")
	return pivot + Basis(hinge.get("_axis"), hinge.angle()) * (shut_point - pivot)


# The shower curtain, taken by its hem and drawn along its rail, slides on its rings with a rattle, and
# stays drawn back: the bath behind it is open to the hands.
func _curtain(t: Node) -> void:
	var rail: Node = _mine(t, "shower_curtain")
	var curtain: Cloth = t._holdable("moving shower curtain", ROOM)
	t.check("the bath has a cloth shower curtain on a rail, and its behaviour", rail != null and curtain != null and not curtain.rag)
	if rail == null or curtain == null:
		return
	await t._frames(30)
	var along := curtain._across.normalized()
	var far := 1.0 if along.x < 0.0 else 0.0   # it gathers at the west end, by the wall, away from the taps
	var from := 1.0 - far
	var hem: Vector3 = curtain._corner + curtain._across * (0.08 + 0.84 * from) + curtain._down * 0.8
	var since := heard.size()
	await t._go(t.left, hem + curtain._out * 0.3, 30)
	await t._go(t.left, hem + curtain._out * 0.03, 20)
	await t._grip(t.left, true)
	t.check("a hand takes the shower curtain", curtain.holder == t.left)
	var to: Vector3 = curtain._corner + curtain._across * (0.1 + 0.8 * far) + curtain._down * 0.8 + curtain._out * 0.1
	await t._go(t.left, to, 90)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + curtain._out * 0.4, 20)
	await t._frames(144)
	var rings: Array[float] = curtain._rings
	var gathered: float = rings.max() if far == 0.0 else curtain._across.length() - rings.min()
	t.check("drawn along the rail and let go, the curtain gathers at the wall and stays (its rings within %.2f m of the end)" % gathered, gathered < 0.6)
	t.check("its rings rattle along the rail (%d rattles)" % rail.rattles, rail.rattles >= 2 and _played("shower_curtain_rings", since) >= 2)


# Each tap, turned by a hand, runs water into the bath, which keeps it: its plug is in. Turned
# off, the water stays. The drain lever turned over, it clunks, gurgles, and the bath empties.
func _bath(t: Node) -> void:
	var tap: Node = _mine(t, "tap")
	var hot: Knob = t._holdable("moving tap hot", ROOM)
	var cold: Knob = t._holdable("moving tap cold", ROOM)
	var lever: Knob = t._holdable("moving drain lever", ROOM)
	t.check("the bath has a tap behaviour, hot and cold taps and a drain lever", tap != null and hot != null and cold != null and lever != null)
	if tap == null or hot == null or cold == null or lever == null:
		return
	var bath: Vessel = tap.basins[0]
	t.check("the bath holds about 300 litres to its brim (%.0f)" % bath.holds, bath.holds > 250 and bath.holds < 350)
	t.check("its drain starts shut: the plug is in, and it keeps its water (drains %.4f a second)" % bath.drains, not tap.draining() and bath.drains < 0.002)
	t.check("facing the east tub wall, hot is on the left (CCW) and cold is on the right (CW)",
			hot.part.global_position.z < cold.part.global_position.z
			and (hot.part.global_basis * hot.axis).x < -0.9 and (cold.part.global_basis * cold.axis).x > 0.9)
	var before := bath.water
	for knob: Knob in [hot, cold]:
		var which := "hot" if knob == hot else "cold"
		var on := -80.0 if knob == hot else 80.0   # facing +X (east): hot turns CCW (-X), cold turns CW (+X)
		await _twist(t, knob, on)
		await t._frames(144)
		t.check("turned, the %s tap runs into the bath, fast (flow %.2f, %.0f litres)" % [which, tap.water.flow, bath.water], tap.water.flow > 0.5 and bath.water > before + 5.0)
		await _twist(t, knob, -on)
		t.check("turned back by the hand, the %s tap is off" % which, knob.angle == 0.0 and tap.water.flow == 0.0)
		before = bath.water
	await t._frames(144)
	t.check("off, the bath keeps its water (%.0f litres)" % bath.water, bath.water > before - 0.5 and bath.water > 10.0)
	var surface := bath.surface().y
	t.check("its water stands in the bath (%.3f m up)" % (surface - bath.global_position.y), surface > bath.global_position.y + 0.01)
	var since := heard.size()
	await _twist(t, lever, 80.0)
	t.check("the drain lever turned over, the bath drains, with a clunk and a gurgle",
			tap.draining() and _played("drain_lever", since) == 1 and _played("drain_gurgle", since) == 1)
	await t._frames(72 * 25)
	t.check("and empties (%.1f litres)" % bath.water, bath.water < 1.0)
	since = heard.size()
	await _twist(t, lever, -80.0)
	t.check("turned back, the drain is shut again, with a clunk", not tap.draining() and _played("drain_lever", since) == 1)

	# Full to the brim with a tap left on, its overflow takes the extra: it spills nothing, and goes down.
	bath.water = bath.holds
	tap.run(true)
	var spilt := 0.0
	for i in 144:
		await t._frames(1)
		spilt = maxf(spilt, bath._pour.flow)
	t.check("full with a tap on, the bath's overflow brings it down, and nothing spills (%.0f%% full, %.3f spilt)" % [bath.water / bath.holds * 100, spilt],
			bath.water < bath.holds and spilt == 0.0)
	tap.run(false)
	bath.water = 0.0
	if tap.diverter != null:
		tap.run(true)
		tap.diverter.set_offset(tap.diverter.high)
		tap._sync_shower(false)
		await t._frames(6)
		t.check("pulling up the tub spout's diverter pin sends the stream out of the overhead shower head",
				tap.showering() and tap._shower_spray.visible and tap.water.global_position.y > bath.global_position.y + 1.2)
		tap.run(false)
		t.check("shutting off the taps drops the shower diverter pin back down", not tap.showering() and tap.diverter.offset() < 0.002)
		bath.water = 0.0


# A hand takes a handle on the tub's end wall from the room's side, twists it that many degrees about
# its east-west line and lets go.
func _twist(t: Node, knob: Knob, degrees: float) -> void:
	var at: Vector3 = knob.part.global_position
	await t._go(t.left, at + Vector3(-0.3, 0.1, 0))
	await t._go(t.left, at + Vector3(-0.03, 0, 0))
	await t._grip(t.left, true)
	t.check("a hand takes %s" % knob.part.name, knob.holder == t.left)
	t.left.global_basis = Basis(Vector3.RIGHT, deg_to_rad(degrees))
	await t._frames(5)
	await t._grip(t.left, false)
	t.left.global_basis = Basis.IDENTITY
	await t._go(t.left, at + Vector3(-0.3, 0.2, 0))


# The mirror cabinet's door swings open off its catch, with a click; the hairspray comes off the shelf
# in a hand; the door swung back shuts with a click.
func _cabinet(t: Node) -> void:
	var door: Hinge = t._holdable("moving cabinet door", ROOM)
	var spray: Carried = t._holdable("Loose hairspray")
	var pills: Carried = t._holdable("Loose pill bottle")
	var paste: Carried = t._holdable("Loose toothpaste")
	t.check("the mirror cabinet has a door on a hinge, and hairspray, pills and toothpaste inside", door != null and spray != null and pills != null and paste != null)
	if door == null or spray == null:
		return
	var box: AABB = door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb()
	var edge := Vector3(box.position.x, box.get_center().y, box.end.z - 0.03)   # its free edge: the south end (+z), on the mirror's face
	var since := heard.size()
	await t._go(t.left, edge + Vector3(-0.3, 0, 0))
	await t._go(t.left, edge)
	await t._grip(t.left, true)
	t.check("a hand takes the cabinet door by its free edge", door.holder == t.left)
	await t._swing(t.left, door, edge, 95)
	await t._grip(t.left, false)
	await t._frames(20)
	t.check("it swings open into the room and stays (%.0f degrees), with a click" % rad_to_deg(door.angle()),
			absf(rad_to_deg(door.angle()) - 95) < 8 and _played("mirror_cabinet_open", since) == 1)
	await t._go(t.left, t.left.global_position + Vector3(-0.2, 0, 0))   # off the open door's free edge, to the west...
	await t._go(t.left, t.left.global_position + Vector3(0, 0, 0.35))   # ...then out to the south. Straight there would cut the door's edge and push it
	t.check("the hand let go, the door stays open (%.0f degrees)" % rad_to_deg(door.angle()), rad_to_deg(door.angle()) > 85)

	var home := spray.body.global_position
	await t._go(t.left, home + Vector3(-0.3, 0.05, 0))
	await t._go(t.left, home + Vector3(-0.01, 0.02, 0))
	await t._grip(t.left, true)
	t.check("a hand takes the hairspray off the shelf", spray.holder == t.left)
	await t._go(t.left, home + Vector3(-0.45, 0.05, 0), 30)
	t.check("it comes out with the hand (%.2f m out)" % (home.x - spray.body.global_position.x), home.x - spray.body.global_position.x > 0.3)
	await t._grip(t.left, false)
	await t._frames(60)

	await _take_open(t, door, edge)
	t.check("a hand takes the open door", door.holder == t.left)
	since = heard.size()
	await t._swing(t.left, door, edge, 3, rad_to_deg(door.angle()))
	await t._grip(t.left, false)
	await t._frames(40)
	t.check("swung back and let go, it shuts on its catch, with a click and a rattle (%.1f degrees)" % rad_to_deg(door.angle()),
			absf(door.angle()) < 0.01 and _played("mirror_cabinet_shut", since) == 1)
	await t._go(t.left, t.left.global_position + Vector3(-0.4, 0, 0))


# The rubber duck squeaks when a hand squeezes it and when it lands hard. Let go over the bath's water,
# it floats there, upright, on the surface.
func _duck(t: Node) -> void:
	var duck: Node = _mine(t, "rubber_duck")
	var held: Carried = t._holdable("Loose rubber duck")
	var tap: Node = _mine(t, "tap")
	t.check("the rubber duck is a carried thing, with its behaviour", duck != null and held != null)
	if duck == null or held == null or tap == null:
		return
	var home := held.body.global_position
	await _duck_by_curtain(t, duck, held, home)
	var since := heard.size()
	var squeaked: int = duck.squeaks
	await t._go(t.left, home + Vector3(-0.3, 0.1, 0.2))
	await t._go(t.left, home + Vector3(0, 0.01, 0))
	await t._grip(t.left, true)
	t.check("a hand takes the duck quietly, without an accidental squeak", held.holder == t.left and duck.squeaks == squeaked and _played("duck_squeak", since) == 0)
	var pulled := {}
	var real_trigger: Callable = t.app.grabber.trigger
	t.app.grabber.trigger = func(c: XRController3D) -> bool: return pulled.get(c, false)
	pulled[t.left] = true
	await t._frames(3)
	t.check("squeezed in the hand with the trigger, the duck squashes and squeaks once",
			duck.squeezed and duck.squeaks == squeaked + 1 and _played("duck_squeak", since) == 1)
	pulled[t.left] = false
	await t._frames(3)
	t.check("un-squeezed, it recovers its shape quietly", not duck.squeezed and _played("duck_squeak", since) == 1)
	t.app.grabber.trigger = real_trigger
	# Thrown down at the floor in front of the bath: one or two bounce squeaks, never machine-gun rolling.
	var throw_since := heard.size()
	await t._go(t.left, home + Vector3(0.3, 0.6, 0.6), 30)
	var throw_from: Vector3 = t.left.global_position
	await t._go(t.left, throw_from + Vector3(0.1, -0.38, 0.1), 4)
	await t._grip(t.left, false)
	await t._frames(72 * 3)   # rubber: it bounces a while
	var bounce_squeaks := _played("duck_squeak", throw_since)
	t.check("thrown at the floor, it bounces with one or two squeaks and no more (%d heard)" % bounce_squeaks,
			bounce_squeaks >= 1 and bounce_squeaks <= 2)
	for i in 72 * 6:   # until it lies still on the floor
		if held.body.sleeping:
			break
		await t._frames(1)
	await t._frames(36)
	t.check("come to rest on the floor, away from any water, it stops looking for some", held.body.sleeping and not duck.watching())
	await t._go(t.left, t.left.global_position + Vector3(0, 0.4, 0))

	# The bath half full: let go above it, the duck drops in and floats.
	var bath: Vessel = tap.basins[0]
	bath.water = bath.holds * 0.45
	await t._frames(2)
	var over := bath.surface() + Vector3(-0.2, 0.25, 0)
	var at: Vector3 = held.body.global_position
	await t._go(t.left, at + Vector3(0, 0.3, 0), 20)
	await t._go(t.left, at + Vector3(0, 0.01, 0))
	await t._grip(t.left, true)
	t.check("a hand picks the duck up again", held.holder == t.left)
	await t._go(t.left, over, 40)
	await t._grip(t.left, false)
	await t._go(t.left, over + Vector3(0, 0.4, 0.3))
	await t._frames(72 * 4)
	var bottom: float = duck._bottom()
	var up := held.body.global_basis.y.normalized().dot(Vector3.UP)
	t.check("let go over the bath, it floats on the water (its bottom %.3f m under the surface, upright %.2f)" % [bath.surface().y - bottom, up],
			duck.floating() and absf(bath.surface().y - bottom - duck.DRAFT) < 0.03 and up > 0.9)
	t.check("and sits still on it (%.2f m/s)" % held.body.linear_velocity.length(), held.body.linear_velocity.length() < 0.1)
	t.check("settled, it stops working each step and waits for the water to move", duck.resting() and not duck.is_physics_processing() and duck.waiting_on() == bath and not duck.watching())
	var high := held.body.global_position.y
	bath.water = bath.holds * 0.2
	await t._frames(72 * 3)
	t.check("as the water goes down, so does the duck (%.3f m)" % (high - held.body.global_position.y), high - held.body.global_position.y > 0.05 and duck.floating())
	await t._frames(72 * 2)
	t.check("and settles again, lower", duck.resting())
	bath.water = 0.0
	await t._frames(72 * 4)
	t.check("the bath empty, it lies on the bottom and waits, with nothing running, for the bath to fill (watching %s, each step %s)" % [duck.watching(), duck.is_physics_processing()],
			not duck.floating() and not duck.watching() and not duck.is_physics_processing() and duck.waiting_on() == bath)
	bath.water = bath.holds * 0.3
	await t._frames(72 * 3)
	t.check("and the bath filled round it, it floats up again", duck.floating())
	var y := held.body.global_position.y
	await t._go(t.left, held.body.global_position + Vector3(0, 0.3, 0), 20)
	await t._go(t.left, held.body.global_position + Vector3(0, 0.01, 0))
	await t._grip(t.left, true)
	t.check("a hand takes it off the water", held.holder == t.left and not duck.floating() and duck.waiting_on() == null)
	await t._go(t.left, held.body.global_position + Vector3(0, 0.15, 0), 20)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.4, 0.3))
	await t._frames(72 * 4)
	t.check("let go over the water again, it floats and settles (%.3f m from where it was)" % absf(held.body.global_position.y - y), duck.floating() and duck.resting())


# The duck sits on the tub's front rim, a few centimetres in front of the hanging curtain, so a hand at the
# duck has its fingertip in the curtain. Whichever way the hand points, it takes the duck; the curtain
# stays where it hangs. A hand on the curtain away from the duck still takes the curtain.
func _duck_by_curtain(t: Node, duck: Node, held: Carried, home: Vector3) -> void:
	var curtain: Cloth = t._holdable("moving shower curtain", ROOM)
	curtain.tidy()   # hung again across the bath: the curtain test left it drawn back
	await t._frames(30)
	var ways := {
		"fingers north": [Basis.IDENTITY, Vector3.ZERO],
		"fingers north, 4 cm nearer the room": [Basis.IDENTITY, Vector3(0, 0, 0.04)],
		"fingers down": [Basis.from_euler(Vector3(deg_to_rad(-90), 0, 0)), Vector3.ZERO],
		"fingers south": [Basis.from_euler(Vector3(0, PI, 0)), Vector3.ZERO],
		"fingers west": [Basis.from_euler(Vector3(0, deg_to_rad(90), 0)), Vector3.ZERO],
	}
	for way: String in ways:
		var at: Vector3 = home + ways[way][1]
		t.right.global_basis = ways[way][0]
		await t._go(t.right, at + Vector3(0, 0.3, 0.3), 20)
		await t._go(t.right, at, 10)
		var tip := Hands.fingertip(t.right)
		await t._grip(t.right, true)
		t.check("%s, the fingertip %.0f cm from the curtain, a hand takes the duck and not the curtain" % [way, 100.0 * curtain.reach(tip)],
				held.holder == t.right and curtain.holder == null)
		await t._grip(t.right, false)
		await t._go(t.right, at + Vector3(0, 0.3, 0.3), 10)
		held.tidy()
		duck.tidy()
		curtain.tidy()
		await t._frames(20)
	var hem: Vector3 = curtain._corner + curtain._across * ((home.x - 0.35 - curtain._corner.x) / curtain._across.x) + curtain._down * 0.8 + curtain._out * 0.02
	t.right.global_basis = Basis.IDENTITY
	await t._go(t.right, hem + curtain._out * 0.3, 20)
	await t._go(t.right, hem, 10)
	await t._grip(t.right, true)
	t.check("a hand on the curtain a little way from the duck takes the curtain", curtain.holder == t.right and held.holder == null)
	await t._grip(t.right, false)
	await t._go(t.right, hem + curtain._out * 0.4, 10)
	curtain.tidy()
	await t._frames(20)


# "Tidy the room": everything a hand moved here goes back.
func _tidy(t: Node) -> void:
	var door: Door = t._holdable("parents bedroom door", ROOM)
	var toilet: Node = _mine(t, "toilet")
	var tap: Node = _mine(t, "tap")
	var curtain: Cloth = t._holdable("moving shower curtain", ROOM)
	var cabinet: Hinge = t._holdable("moving cabinet door", ROOM)
	var spray: Carried = t._holdable("Loose hairspray")
	var duck: Node = _mine(t, "rubber_duck")
	var held: Carried = t._holdable("Loose rubber duck")
	var pills: Carried = t._holdable("Loose pill bottle")
	var paste: Carried = t._holdable("Loose toothpaste")
	if door == null or toilet == null or tap == null or curtain == null or cabinet == null or spray == null or duck == null or pills == null or paste == null:
		t.check("the bathroom has everything to tidy", false)
		return
	door.set_angle(deg_to_rad(50))
	toilet.lid.set_angle(deg_to_rad(100))
	toilet.seat.set_angle(deg_to_rad(90))
	toilet.flush()
	tap.run(true)
	tap.drain.turn_to(tap.drain.high)
	cabinet.set_angle(deg_to_rad(80))
	for thing: Carried in [pills, paste]:   # knocked off the shelves onto the floor
		thing.body.freeze = false
		thing.body.global_position = thing.body.global_position + Vector3(-0.8, -1.0, 0)
	await t._frames(30)
	t.check("before tidying: the door and cabinet open, the lid and seat up, a flush, a tap running, the duck, hairspray, pills and toothpaste out",
			door.angle() > 0.5 and cabinet.angle() > 0.5 and toilet.flushing() and tap.water.flow > 0.5
			and held.body.global_position.distance_to(held._home.origin) > 0.1 and spray.body.global_position.distance_to(spray._home.origin) > 0.1
			and pills.body.global_position.distance_to(pills._home.origin) > 0.1 and paste.body.global_position.distance_to(paste._home.origin) > 0.1)
	t.app.house.tidy()
	await t._frames(40)
	t.check("tidied, the door is shut (%.1f degrees)" % rad_to_deg(door.angle()), absf(door.angle()) < 0.01)
	t.check("the lid and seat are down and the water still", absf(toilet.lid.angle()) < 0.01 and absf(toilet.seat.angle()) < 0.01 and not toilet.flushing())
	t.check("the taps are off, the drain shut and the bath empty", tap.water.flow == 0.0 and not tap.draining() and tap.basins[0].water == 0.0)
	t.check("the curtain hangs across the bath again", curtain._rings[0] < 0.001)
	t.check("the cabinet is shut, the hairspray back on its shelf", absf(cabinet.angle()) < 0.01 and spray.body.global_position.distance_to(spray._home.origin) < 0.01)
	t.check("the pill bottle and the toothpaste are back on the top shelf",
			pills.body.global_position.distance_to(pills._home.origin) < 0.01 and paste.body.global_position.distance_to(paste._home.origin) < 0.01)
	t.check("the duck is back on the rim of the bath, floating on nothing and not looking for water",
			held.body.global_position.distance_to(held._home.origin) < 0.01 and not duck.floating() and not duck.watching())
