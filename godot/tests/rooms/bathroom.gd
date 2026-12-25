# The kids' bathroom's own test, run by tests/test_house.gd (see README.md here): its door and lock, the
# toilet's lid, seat and flush, the sink's taps, the shower curtain, the tub's taps filling the tub, and
# the mirror cabinet, each worked by a hand; then "Tidy the room" puts it all back.
extends RefCounted

const ROOM := "bathroom"
const ToiletShape := preload("res://tests/toilet_shape.gd")
const Toilet := preload("res://behaviours/toilet.gd")
const Spoken := preload("res://tests/spoken.gd")

var heard: Array[String] = []   # the sounds played, by name, newest last (a sound's second or third take counts as it)
var _take := RegEx.create_from_string("_take\\d+$")


func run(t: Node) -> void:
	var listen := func(node: Node):
		if node is AudioStreamPlayer3D and node.stream:
			heard.append(_take.sub(node.stream.resource_path.get_file().get_basename(), ""))
	t.get_tree().node_added.connect(listen)
	await _door(t)
	await _toilet(t)
	await _sink(t)
	await _curtain(t)
	await _tub(t)
	await _cabinet(t)
	await t._room_light(ROOM)
	await _tidy(t)
	t.get_tree().node_added.disconnect(listen)


# How many times that sound has played since `since` sounds were heard.
func _played(sound: String, since: int) -> int:
	return heard.slice(since).count(sound)


# This room's behaviour of that script, picked by `which` if there are several. Not by the node's name:
# the half bath has a "toilet (toilet)" and a "tap (sink)" too, so Godot renames ours.
func _mine(t: Node, script: String, which := Callable()) -> Node:
	for b: Node in t.app.house.behaviours:
		if b.get_script().resource_path == "res://behaviours/%s.gd" % script and b.get_meta("room").name == ROOM \
				and (not which.is_valid() or which.call(b)):
			return b
	return null


func _bath(t: Node) -> Node:
	return _mine(t, "tap", func(b): return b.handles.size() > 0 and String(b.handles[0].part.name).contains("bath"))


func _sink_tap(t: Node) -> Node:
	return _mine(t, "tap", func(b): return b.handles.size() > 0 and not String(b.handles[0].part.name).contains("bath"))


# The door from the upstairs hall swings into the room, and its thumb-turn locks it.
func _door(t: Node) -> void:
	var door: Door = t._holdable("upstairs hall door", ROOM)
	t.check("the bathroom has a door with two knobs and a lock", door != null and door.knobs.size() == 2 and door.lock != null)
	if door == null or door.lock == null:
		return
	var inside: Node3D = door.knobs[0] if door.knobs[0].global_position.z > door.knobs[1].global_position.z else door.knobs[1]   # the room is south of it: +z
	var at: Vector3 = inside.global_position
	await t._go(t.left, at + Vector3(0, 0.1, 0.3))
	await t._go(t.left, at)
	await t._grip(t.left, true)
	t.check("a hand takes the bathroom door by its inside knob", door.holder == t.left)
	await t._swing(t.left, door, at, 80)
	await t._grip(t.left, false)
	await t._frames(20)
	t.check("the door swings open into the bathroom (%.0f degrees)" % rad_to_deg(door.angle()), absf(rad_to_deg(door.angle()) - 80) < 8)
	await t._go(t.left, t.left.global_position + Vector3(0.3, 0.3, 0.3))
	door.set_angle(0.0)
	await t._frames(2)
	door.lock.turn_to(door.lock.high)
	t.check("its thumb-turn locks it", door.locked())
	await t._go(t.left, at + Vector3(0, 0.1, 0.3))
	await t._go(t.left, at)
	await t._grip(t.left, true)
	await t._swing(t.left, door, at, 40)
	t.check("locked, it stays shut in the hand (%.1f degrees)" % rad_to_deg(door.angle()), absf(door.angle()) < 0.01)
	await t._grip(t.left, false)
	await t._go(t.left, at + Vector3(0, 0.3, 0.4))
	door.lock.turn_to(0.0)
	t.check("turned back, it is unlocked", not door.locked())


# The toilet is the half bath's, facing east: lid up, seat up, seat down, lid down; then a flush.
func _toilet(t: Node) -> void:
	var toilet: Node = _mine(t, "toilet")
	var lid: Hinge = t._holdable("moving toilet lid", ROOM)
	var seat: Hinge = t._holdable("moving toilet seat", ROOM)
	t.check("the bathroom's toilet has a lid and a seat on hinges, and its behaviour", toilet != null and lid != null and seat != null)
	if toilet == null or lid == null or seat == null:
		return
	await ToiletShape.check(t, toilet, ROOM)
	t.check("with the lid down, a hand can't get at the seat", not seat.takeable(t.left))
	var lid_front := _front_of(lid)
	await t._go(t.left, lid_front + Vector3(0.2, 0.3, 0))
	await t._go(t.left, lid_front)
	await t._grip(t.left, true)
	t.check("a hand takes the lid by its front edge", lid.holder == t.left)
	await t._swing(t.left, lid, lid_front, 100)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3(0.3, 0.2, 0))
	t.check("the lid lifts and stays up, leaning back toward the west wall (%.0f degrees)" % rad_to_deg(lid.angle()), rad_to_deg(lid.angle()) > 90)
	t.check("lid up, the seat can be taken", seat.takeable(t.left))

	var seat_front := _front_of(seat)
	await t._go(t.left, seat_front + Vector3(0.2, 0.2, 0))
	await t._go(t.left, seat_front)
	await t._grip(t.left, true)
	t.check("a hand takes the seat by its front", seat.holder == t.left)
	await t._swing(t.left, seat, seat_front, 90)
	t.check("the seat lifts (%.0f degrees)" % rad_to_deg(seat.angle()), rad_to_deg(seat.angle()) > 80)
	var since := heard.size()
	await t._swing(t.left, seat, seat_front, 2, rad_to_deg(seat.angle()))
	await t._grip(t.left, false)
	await t._frames(40)
	t.check("brought down and let go, the seat closes onto the bowl, with a clack (%.1f degrees, %d clacks)" % [rad_to_deg(seat.angle()), _played("toilet_clack", since)],
			absf(seat.angle()) < 0.01 and _played("toilet_clack", since) == 1)
	await t._go(t.left, t.left.global_position + Vector3(0.3, 0.2, 0))

	var lifted := _turned(lid, lid_front)
	await t._go(t.left, lifted + Vector3(0.2, 0.1, 0))
	await t._go(t.left, lifted)
	await t._grip(t.left, true)
	t.check("a hand takes the lifted lid", lid.holder == t.left)
	since = heard.size()
	await t._swing(t.left, lid, lid_front, -4, rad_to_deg(lid.angle()))   # a little past shut: the hand took it a few degrees off its front edge
	await t._grip(t.left, false)
	await t._frames(40)
	t.check("brought down and let go, the lid closes onto the seat, with a clack (%.1f degrees, %d clacks)" % [rad_to_deg(lid.angle()), _played("toilet_clack", since)],
			absf(lid.angle()) < 0.01 and _played("toilet_clack", since) == 1)
	await t._go(t.left, t.left.global_position + Vector3(0.3, 0.3, 0))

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
	t.check("then the bowl fills again, with a hiss, and lies still", not toilet.flushing() and water.visible and water.position.is_equal_approx(full)
			and not toilet.whirl.visible and _played("toilet_refill", since) == 1)

	await _coriolis(t, toilet)
	await _shower(t, toilet)


# With episodes a flush takes the cold water from somebody in the parents' shower. Each flush soon after gets a
# worse shout, four in all; then nobody is there for some minutes.
func _shower(t: Node, toilet: Node) -> void:
	var bather: Node = toilet.bather
	toilet.tidy()
	toilet.flush()
	t.check("without episodes a flush is only a flush", toilet.flushing() and not bather.talking())
	toilet.tidy()
	bather.lend([Spoken.CLIP, Spoken.CLIP, Spoken.CLIP, Spoken.CLIP])
	toilet.flush()
	t.check("with them somebody is about to shout", bather.talking() and not bather.player.playing)
	toilet.flush()
	var flushed := Time.get_ticks_msec()
	var head: Node3D = t.app.house.get_node("parents-bathroom").find_child("shower head", true, false)
	var from: Vector3 = bather.player.global_position
	var shouts: bool = await Spoken.begins(t, bather, 1, 9.0)
	# By the lengths of the recordings: on a busy computer the loudspeaker itself runs late.
	var waited := (Time.get_ticks_msec() - flushed) / 1000.0
	var ends := maxf(Sounds.stream("toilet_flush").get_length(), toilet.SWIRL + Sounds.stream("toilet_refill").get_length())
	t.check("not before the rush and the hiss of the filling bowl are over (%.1f s, they end after %.1f)" % [waited, ends], shouts and waited > ends - 0.35)
	t.check("dull, out of this room's wall towards the other bathroom's shower", shouts
			and t.app.house.walls.room_of(from) == "bathroom" and bather.player.max_db < 0.0
			and from.distance_to(head.global_position) < toilet.water.global_position.distance_to(head.global_position))
	for shout in [2, 3, 4]:
		toilet._still()
		toilet._scald()
		bather._due = 0.1   # the rush itself was waited for above
		t.check("flushed again soon, shout %d" % shout, await Spoken.begins(t, bather, shout))
	await Spoken.quiet(t, bather)
	toilet._scald()
	t.check("after the fourth the shower is empty", not bather.talking())
	Toilet._shouted_at -= 60.0
	toilet._scald()
	t.check("a minute later still", not bather.talking())
	Toilet._shouted_at -= Toilet.EMPTY
	toilet._scald()
	bather._due = 0.1
	t.check("some minutes later it begins again with the first", await Spoken.begins(t, bather, 1))
	Toilet._shouted_at -= Toilet.EMPTY
	toilet._scald()
	bather._due = 0.1
	t.check("but never the same shout twice in a row", await Spoken.begins(t, bather, 2))
	toilet.tidy()
	t.check("tidying silences him", not bather.talking() and await Spoken.quiet(t, bather))
	bather.lend([])


func _coriolis(t: Node, toilet: Node) -> void:
	var toggle := t._holdable("moving coriolis switch", ROOM) as FlipSwitch
	t.check("the red tip is a lever with a fixed collar", toggle != null and toggle == toilet.coriolis_switch
			and t._button("moving coriolis switch", ROOM) == null)
	if toggle == null:
		return
	var tip := toggle.part
	var pivot := tip.get_parent_node_3d().global_position
	var up := tip.global_position
	t.check("the lever starts up at USA", up.y > pivot.y + 0.02 and toilet.spin_dir == 1.0 and not toggle.down)
	var hand: XRController3D = t.left
	hand.global_basis = Basis(Vector3.UP, PI)   # facing the north side of the tank
	await t._go(hand, up + Vector3.FORWARD * 0.24, 30)
	var offset := Hands.fingertip(hand) - hand.global_position
	var at := up - offset
	await t._go(hand, at + Vector3.BACK * 0.024)
	await t._go(hand, at)
	t.check("pushing straight into the tank cannot flip it", not toggle.down and tip.global_position.is_equal_approx(up))
	await t._grip(hand, true)
	t.check("the Grabber takes the red tip", toggle.holder == hand)
	await t._go(hand, at + Vector3.DOWN * 0.013, 8)
	t.check("a short stroke tilts the lever without changing the swirl",
			tip.global_position.y < up.y - 0.008 and tip.global_position.y > pivot.y
			and is_equal_approx(tip.global_position.distance_to(pivot), up.distance_to(pivot)) and toilet.spin_dir == 1.0)
	await t._grip(hand, false)
	t.check("released before centre it springs back", tip.global_position.is_equal_approx(up))
	await t._go(hand, at)
	await t._grip(hand, true)
	await t._go(hand, at + Vector3.DOWN * 0.06, 14)
	await t._frames(10)
	await t._grip(hand, false)
	await t._go(hand, at + Vector3(0, -0.06, -0.23))
	var down := tip.global_position
	t.check("one downward flip stays at Australia", down.y < pivot.y - 0.02 and toggle.down
			and toilet.southern_hemisphere and toilet.spin_dir == -1.0)
	hand.global_basis = Basis.IDENTITY

	# A bare fingertip can move it both ways, even while the water is turning.
	toilet.flush()
	var right: XRController3D = t.right
	right.global_basis = Basis(Vector3.UP, PI)
	await t._go(right, down + Vector3.FORWARD * 0.24, 30)
	var start := down - (Hands.fingertip(right) - right.global_position)
	await t._go(right, start + Vector3.DOWN * 0.034)
	await t._go(right, start + Vector3.UP * 0.064, 14)
	var phase: float = toilet._phase
	await t._frames(6)
	t.check("an upward flick reverses a running flush to USA", not toggle.down and tip.global_position.is_equal_approx(up)
			and toilet.spin_dir == 1.0 and toilet._phase > phase)
	await t._go(right, start + Vector3(0, 0.08, -0.20))
	await t._go(right, start + Vector3.UP * 0.078)
	await t._go(right, start + Vector3.DOWN * 0.015, 12)
	t.check("a downward flick selects Australia again", toggle.down and toilet.spin_dir == -1.0)
	await t._go(right, start + Vector3(0, -0.02, -0.24))
	right.global_basis = Basis.IDENTITY
	await t._frames(12)
	t.check("the switch sleeps when both hands leave", not toggle.is_physics_processing())
	t.app.house.tidy()
	t.check("tidying returns the lever and spin to USA", tip.global_position.is_equal_approx(up)
			and not toggle.down and not toilet.southern_hemisphere and toilet.spin_dir == 1.0)


# Where a hand takes a lid or seat that is shut: the middle of its front edge. This toilet faces east (+x).
func _front_of(hinge: Hinge) -> Vector3:
	var box: AABB = hinge.part.global_transform * (hinge.part as MeshInstance3D).mesh.get_aabb()
	return Vector3(box.end.x - 0.02, box.end.y, box.get_center().z)


# Where a point on a shut hinge's part is, with the part turned open as it is now.
func _turned(hinge: Hinge, shut_point: Vector3) -> Vector3:
	var pivot: Vector3 = hinge.get("_pivot")
	return pivot + Basis(hinge.get("_axis"), hinge.angle()) * (shut_point - pivot)


# A hand takes a tap, twists it that many degrees about `axis` (in the world) and lets go. `from` is
# the side the hand comes from.
func _twist(t: Node, knob: Knob, degrees: float, axis: Vector3, from: Vector3) -> void:
	var at: Vector3 = knob.part.global_position
	await t._go(t.left, at + from * 0.3 + Vector3(0, 0.1, 0))
	await t._go(t.left, at + from * 0.03)
	await t._grip(t.left, true)
	t.check("a hand takes the tap %s" % knob.part.name, knob.holder == t.left)
	t.left.global_basis = Basis(axis, deg_to_rad(degrees))
	await t._frames(5)
	await t._grip(t.left, false)
	t.left.global_basis = Basis.IDENTITY
	await t._go(t.left, at + from * 0.3 + Vector3(0, 0.2, 0))


# The pedestal sink's taps, turned by a hand, run water into its basin; turned back, it stops and drains.
func _sink(t: Node) -> void:
	var tap: Node = _sink_tap(t)
	var hot: Knob = t._holdable("moving tap hot", ROOM)
	var cold: Knob = t._holdable("moving tap cold", ROOM)
	t.check("the sink has a tap behaviour and hot and cold taps", tap != null and hot != null and cold != null)
	if tap == null or hot == null or cold == null:
		return
	var basin: Vessel = tap.basins[0]
	t.check("its basin is oval, and drains", basin.round and basin.drains == 1.0)
	t.check("facing the west-wall sink, hot is on the left (CCW) and cold is on the right (CW)",
			hot.part.global_position.z > cold.part.global_position.z
			and (hot.part.global_basis * hot.axis).y > 0.9 and (cold.part.global_basis * cold.axis).y < -0.9)
	for knob: Knob in [hot, cold]:
		var which := "hot" if knob == hot else "cold"
		var on := 80.0 if knob == hot else -80.0   # the hot tap turns one way, the cold the other
		await _twist(t, knob, on, Vector3.UP, Vector3.RIGHT)
		await t._frames(72)
		t.check("turned, the sink's %s tap runs water into its basin (flow %.2f, %.2f l)" % [which, tap.water.flow, basin.water], tap.water.flow > 0.5 and basin.water > 0.02)
		await _twist(t, knob, -on, Vector3.UP, Vector3.RIGHT)
		t.check("turned back by the hand, the sink's %s tap is off" % which, knob.angle == 0.0 and tap.water.flow == 0.0)
		await t._frames(360)
		t.check("shut, the sink's basin drains (%.3f l)" % basin.water, basin.water < 0.01)


# The shower curtain: cloth across the front of the tub, facing into the room (north). Taken by its hem
# and pulled toward the east end, it draws along its rod, and each ring that slides is heard from its own place.
func _curtain(t: Node) -> void:
	var cloth = t._holdable("moving shower curtain", ROOM)
	var curtain: Node = _mine(t, "shower_curtain")
	t.check("the tub has a cloth shower curtain, and its behaviour", cloth is Cloth and not cloth.rag and curtain != null)
	if not cloth is Cloth or curtain == null:
		return
	t.check("the curtain faces into the room, north (%s)" % cloth._out, cloth._out.dot(Vector3.FORWARD) > 0.9)
	var tub: AABB = _tub_inside(t)
	t.check("it hangs inside the tub, its hem below the rim (%.2f m in from the front wall, hem %.2f m below the rim)" % [cloth._corner.z - tub.position.z, tub.end.y - (cloth._corner + cloth._down).y],
			cloth._corner.z > tub.position.z + 0.01 and cloth._corner.z < tub.end.z - 0.3 and (cloth._corner + cloth._down).y < tub.end.y - 0.05)
	await t._frames(72 * 2)   # just hung, it is still swinging
	var spot: Vector3 = cloth._corner + cloth._across.normalized() * 0.25 + cloth._down * 0.55   # near the taps' end, a little over the rim
	var reach := await _reach(t, cloth, spot)
	t.check("drawn across, the curtain stops a hand reaching into the tub (the hand rests %.3f m in front of where it hangs off)" % reach, reach > 0.01)
	var hem: Vector3 = cloth._corner + cloth._across * 0.1 + cloth._down * 0.8
	await t._go(t.left, hem + cloth._out * 0.3, 30)
	await t._go(t.left, hem + cloth._out * 0.03, 20)
	await t._grip(t.left, true)
	t.check("a hand takes the shower curtain by its hem", cloth.holder == t.left)
	var rings_before: Array = cloth._rings.duplicate()
	var since := heard.size()
	var rang := []   # each sound: how far along the rod it was, and how loud
	curtain.rang.connect(func(voice: AudioStreamPlayer3D) -> void:
		rang.append([(voice.global_position - cloth._corner).dot(cloth._across.normalized()), voice.volume_db]))
	await t._go(t.left, t.left.global_position + cloth._across.normalized() * 0.12, 144)   # 6 cm a second
	var slid := []   # the stretch of rod each ring that moved has come along
	for i in rings_before.size():
		if absf(cloth._rings[i] - rings_before[i]) > 0.001:
			slid.append([minf(rings_before[i], cloth._rings[i]) - 0.01, maxf(rings_before[i], cloth._rings[i]) + 0.01])
	var stray := rang.filter(func(r: Array) -> bool: return not slid.any(func(s: Array) -> bool: return r[0] > s[0] and r[0] < s[1]))
	var slow := rang.size()
	t.check("drawn slowly, only the rings that slide are heard, each where it is (%d sounds, %d of %d rings, out of place: %s)" % [slow, slid.size(), rings_before.size(), stray],
			slow >= 1 and slow <= slid.size() * 6 and slid.size() < rings_before.size() / 2 and stray.is_empty())
	var scrape: AudioStreamPlayer3D = curtain.scrape
	var under: float = (scrape.global_position - cloth._corner).dot(cloth._across.normalized())
	var softly := scrape.volume_db
	t.check("under them goes a soft scrape, from among the rings that slide (%.2f m along)" % under,
			scrape.playing and slid.any(func(s: Array) -> bool: return under > s[0]) and slid.any(func(s: Array) -> bool: return under < s[1]))
	await t._go(t.left, hem + cloth._across.normalized() * 1.0 + cloth._out * 0.1, 60)
	var loudest: float = rang.slice(slow).map(func(r: Array) -> float: return r[1]).max()
	t.check("pulled fast, they are many and louder (%d sounds, %.0f against %.0f dB)" % [rang.size() - slow, loudest, rang[0][1]], rang.size() - slow > slow and loudest > rang[0][1] + 6.0)
	t.check("and so is the scrape (%.0f against %.0f dB)" % [scrape.volume_db, softly], scrape.volume_db > softly + 6.0)
	t.check("no player is made for them: they share the room's %d" % curtain.VOICES, curtain.voices.size() == curtain.VOICES
			and not heard.slice(since).any(func(sound: String) -> bool: return sound.begins_with("curtain_ring")))
	await t._frames(36)
	var pace := await _pace(t, cloth)
	t.check("half a second after the hand stops, the gathered curtain has all but swung out (its points move %.0f mm a second)" % pace, pace < 100.0)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + cloth._out * 0.5, 20)
	await t._frames(144)
	pace = await _pace(t, cloth)
	t.check("let go, it is quite still two seconds later (its points move %.1f mm a second)" % pace, pace < 0.1)
	var cuts := _cuts(cloth)
	t.check("it hangs in folds that do not cut through each other (%d places)" % cuts, cuts < 15)
	var moved := 0.0
	for i in rings_before.size():
		moved = maxf(moved, absf(cloth._rings[i] - rings_before[i]))
	t.check("pulled toward the east end and let go, the curtain stays drawn (its rings moved up to %.2f m)" % moved, moved > 0.5)
	var sounds := rang.size()
	await t._frames(72)
	t.check("hanging still, it is silent and does no work", rang.size() == sounds and not scrape.playing and not curtain.is_physics_processing()
			and not curtain.voices.any(func(v: AudioStreamPlayer3D) -> bool: return v.playing))
	for push: float in [0.3, -0.3]:   # every ring jerked in one step, and put back
		sounds = rang.size()
		for i in cloth._rings.size():
			cloth._rings[i] += push
		cloth.drawn.emit()
		var begun := rang.size() - sounds
		for i in 5:
			cloth.drawn.emit()   # as if another ring slid
		t.check("jerked all at once, %d rings are heard and those that waited are not, once they hang still (%d more)" % [begun, rang.size() - sounds - begun],
				begun == curtain.AT_ONCE and rang.size() == sounds + begun)
	var quiet := int(curtain.LEAD * AudioServer.get_mix_rate()) * 2
	t.check("each take begins with a little silence, so that a quick run does not keep the mixer's beat",
			(curtain._slides + curtain._clinks).all(func(take: AudioStreamWAV) -> bool: return take.data.slice(0, quiet).count(0) == quiet and take.data.size() > quiet * 2))
	var covers := 0.0
	for under_rail: float in [0.09, 0.13]:   # where the rings hold the folds, and cloth gives way least
		covers = maxf(covers, await _covers(t, cloth, cloth._corner + cloth._across.normalized() * (cloth._rings.min() + cloth._rings.max()) / 2.0 + Vector3.DOWN * under_rail))
	t.check("a flat hand pressed on the gathered folds, close under the rail, has them all behind it (at most %.0f mm past its middle)" % (covers * 1000.0), covers < 0.005)
	t.check("drawn aside, its rings are gathered off the taps' end (from %.2f m along)" % cloth._rings.min(), cloth._rings.min() > 0.4)
	reach = await _reach(t, cloth, spot)
	t.check("and now a hand reaches into the tub where it hung (%.2f m past it)" % -reach, reach < -0.08)


# How fast the points of a cloth move, in millimetres a second: all of them on average, over a tenth of a second.
func _pace(t: Node, cloth: Cloth) -> float:
	var way := 0.0
	var was := cloth._points().duplicate()
	var began := Engine.get_physics_frames()
	for look in 7:
		await t._frames(1)
		var now := cloth._points()
		for i in now.size():
			way += now[i].distance_to(was[i])
		was = now.duplicate()
	return way / was.size() * 1000.0 * Engine.physics_ticks_per_second / (Engine.get_physics_frames() - began)


# How often a curtain cuts through itself: where one of the rows of its net, seen from above, crosses its own line.
func _cuts(cloth: Cloth) -> int:
	var count := 0
	for row in range(1, cloth._rows):
		var line := PackedVector2Array()
		for column in cloth._columns:
			var at := cloth._pt(row * cloth._columns + column)
			line.append(Vector2(at.dot(cloth._across.normalized()), at.dot(cloth._out)))
		for a in line.size() - 1:
			for b in range(a + 2, line.size() - 1):
				if Geometry2D.segment_intersects_segment(line[a], line[a + 1], line[b], line[b + 1]) != null:
					count += 1
	return count


# A hand reaches into the tub, flat, toward the back wall, through `spot` on the curtain. Where the
# hand you see ends up: how far in front of the curtain's back (+) or past it, into the tub (-).
func _reach(t: Node, cloth: Cloth, spot: Vector3) -> float:
	t.left.global_basis = Basis(-cloth._out, Vector3.DOWN.cross(-cloth._out), Vector3.DOWN)   # palm to the curtain, fingers up
	await t._go(t.left, spot + cloth._out * 0.3, 30)
	await t._frames(20)
	await t._go(t.left, spot - cloth._out * 0.15, 45)   # no further: a hand left 0.25 m behind the real one jumps to it (player.gd)
	await t._frames(20)
	var seen := Hands.collision_hand(t.left).global_position
	await t._go(t.left, spot + cloth._out * 0.3, 30)
	t.left.global_basis = Basis.IDENTITY
	return (seen - cloth._wall).dot(cloth._out)


# A hand pressed flat on the curtain: how far cloth stands out into the room past the middle of one of its balls (lib/pusher.gd).
func _covers(t: Node, cloth: Cloth, spot: Vector3) -> float:
	t.left.global_basis = Basis(-cloth._out, Vector3.DOWN.cross(-cloth._out), Vector3.DOWN)
	await t._go(t.left, spot + cloth._out * 0.3, 30)
	await t._go(t.left, spot - cloth._out * 0.15, 32)   # a metre a second
	await t._frames(40)
	var most := 0.0
	for ball: Pusher in t.get_tree().get_nodes_in_group(Hands.PUSHERS):
		for point in cloth._points():
			var past := (point - ball.global_position).dot(cloth._out)
			if (point - ball.global_position - cloth._out * past).length() < Hands.PUSH * 0.75:
				most = maxf(most, past)
	await t._go(t.left, spot + cloth._out * 0.3, 30)
	t.left.global_basis = Basis.IDENTITY
	return most


# The hollow inside the tub, in the world (Godot's axes), from the bath taps' basin.
func _tub_inside(t: Node) -> AABB:
	var tap: Node = _bath(t)
	return tap.basins[0].global_transform * AABB(Vector3(-tap.basins[0].mouth.x, 0, -tap.basins[0].mouth.y), Vector3(tap.basins[0].mouth.x * 2, tap.basins[0].deep, tap.basins[0].mouth.y * 2))


# The tub's taps, turned by a hand (they face out of the west wall, so the hand turns about east-west),
# run water into the tub. The tub has a plug in: it fills, and keeps its water when the taps are shut,
# letting a little away by its overflow.
func _tub(t: Node) -> void:
	var tap: Node = _bath(t)
	var hot: Knob = t._holdable("moving tap bath hot", ROOM)
	var cold: Knob = t._holdable("moving tap bath cold", ROOM)
	t.check("the tub has a tap behaviour and hot and cold taps", tap != null and hot != null and cold != null)
	if tap == null or hot == null or cold == null:
		return
	var tub: Vessel = tap.basins[0]
	t.check("the tub is square, and has a plug in (drains %.4f a second, each litre counts %.0f)" % [tub.drains, tub.gain], not tub.round and tub.drains < 0.002 and tub.gain > 10.0)
	t.check("facing the west tub wall, hot is on the left (CCW) and cold is on the right (CW)",
			hot.part.global_position.z > cold.part.global_position.z
			and (hot.part.global_basis * hot.axis).x > 0.9 and (cold.part.global_basis * cold.axis).x < -0.9)
	await _twist(t, hot, 80.0, Vector3.RIGHT, Vector3.RIGHT)
	t.check("turned, the tub's hot tap runs (flow %.2f)" % tap.water.flow, tap.water.flow > 0.5)
	await _twist(t, cold, -80.0, Vector3.RIGHT, Vector3.RIGHT)
	t.check("and the cold one too: full on (flow %.2f)" % tap.water.flow, tap.water.flow > 0.99)
	await t._frames(72 * 5)
	var level: float = tub.water / tub.holds
	t.check("in five seconds the tub fills a good way (%.0f%% full, %.0f litres)" % [level * 100, tub.water], level > 0.15 and level < tub.holds)
	t.check("the water falls into the tub, not the sink", _sink_tap(t) == null or _sink_tap(t).basins[0].water < 0.01)
	await _twist(t, hot, -80.0, Vector3.RIGHT, Vector3.RIGHT)
	await _twist(t, cold, 80.0, Vector3.RIGHT, Vector3.RIGHT)
	t.check("turned back, the tub's taps are off", hot.angle == 0.0 and cold.angle == 0.0 and tap.water.flow == 0.0)
	var shut_at: float = tub.water
	await t._frames(72 * 3)
	t.check("shut, the tub keeps its water, seeping away only very slowly (%.1f then %.1f litres in 3 s)" % [shut_at, tub.water], tub.water > shut_at * 0.99 and tub.water < shut_at)
	# Seeping that slowly, it would take hours to see, so: what a minute shut would leave (half in about 12 minutes).
	t.check("a minute after, nearly all of it is still there (%.0f%%)" % (100.0 * exp(-tub.drains * 60.0)), exp(-tub.drains * 60.0) > 0.9)

	# Left full on, it settles just under the brim. Waiting the 45 seconds it takes would make the test
	# slow, so the tub is filled to the brim by hand and left running: it goes down, and spills nothing.
	tub.water = tub.holds * 0.98
	tap.run(true)
	var spilt := 0.0
	for i in 72 * 3:
		await t._frames(1)
		spilt = maxf(spilt, tub._pour.flow)
	t.check("brim-full and running, the tub's overflow brings it down, and nothing spills (%.0f%% full, %.3f spilt)" % [tub.water / tub.holds * 100, spilt],
			tub.water < tub.holds * 0.97 and spilt == 0.0)
	tub.water = tub.holds * tap.BRIM
	await t._frames(72 * 2)
	t.check("just under the brim and running, it stays there (%.1f%% full)" % (tub.water / tub.holds * 100), absf(tub.water / tub.holds - tap.BRIM) < 0.01)
	tap.handles[0].turn_to(tap.handles[0].high * 0.5)   # the one run() turned full on
	tap._set_flow()
	await t._frames(72 * 2)
	t.check("half on, it stays there too: it only fills slower (flow %.2f, %.1f%% full)" % [tap.water.flow, tub.water / tub.holds * 100],
			tap.water.flow < 0.6 and absf(tub.water / tub.holds - tap.BRIM) < 0.01)
	var settles: float = tub.gain * Water.FULL / tap.overflows / tub.holds
	var after: float = settles * (1.0 - exp(-tap.overflows * 25.0))
	if Settings.pc_detail:
		# Only water above the waste runs away before the plug is pulled.
		settles = tub.overflow_at / tub.holds
		after = 25.0 * tub.gain * Water.FULL / tub.holds
		t.check("the overflow is at the marked level and fill time is unchanged",
				is_equal_approx(settles, tap.BRIM) and is_equal_approx(after, tap.NEARLY))
	t.check("full on from empty, it would be %.0f%% full after its 25 seconds and settle at %.0f%%, under the brim" % [after * 100, settles * 100],
			after > 0.7 and settles < 0.9)
	if tap.diverter != null:
		tap.run(true)
		tap.diverter.set_offset(tap.diverter.high)
		tap._sync_shower(false)
		await t._frames(6)
		t.check("pulling up the tub spout's diverter pin sends the stream out of the overhead shower head",
				tap.showering() and tap._shower_spray.visible and tap.water.global_position.y > tub.global_position.y + 1.2)
		tap.run(false)
		t.check("shutting off the taps drops the shower diverter pin back down", not tap.showering() and tap.diverter.offset() < 0.002)
	tap.run(false)
	tub.water = 0.0


# The mirror cabinet's door: taken by its free edge, it swings open off its catch with a click; brought
# back nearly shut and let go, it closes itself and the catch snaps it home.
func _cabinet(t: Node) -> void:
	var door: Hinge = t._holdable("moving cabinet door", ROOM)
	var cabinet: Node = _mine(t, "mirror_cabinet")
	t.check("the mirror cabinet has a door on a hinge, and its behaviour", door != null and cabinet != null and cabinet.doors.has(door))
	if door == null or cabinet == null:
		return
	var box: AABB = door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb()
	var edge := Vector3(box.end.x + 0.01, box.get_center().y, box.position.z + 0.03)   # its free edge is north: -z
	await t._go(t.left, edge + Vector3(0.3, 0, 0))
	await t._go(t.left, edge)
	await t._grip(t.left, true)
	t.check("a hand takes the cabinet door by its free edge", door.holder == t.left)
	var since := heard.size()
	await t._swing(t.left, door, edge, 95)
	t.check("it swings open (%.0f degrees), with the click of its catch" % rad_to_deg(door.angle()), rad_to_deg(door.angle()) > 85 and _played("mirror_cabinet_open", since) == 1)
	var mirror := door.part.find_child("moving cabinet mirror", false, false) as Node3D
	t.check("the mirror rides on the door", mirror != null and mirror.global_position.x > box.end.x + 0.1)
	since = heard.size()
	await t._swing(t.left, door, edge, 2, rad_to_deg(door.angle()))
	await t._grip(t.left, false)
	await t._frames(40)
	t.check("brought back and let go, it shuts with the snap of its catch", absf(door.angle()) < 0.01 and _played("mirror_cabinet_shut", since) == 1)
	await t._go(t.left, t.left.global_position + Vector3(0.4, 0.2, 0))


# "Tidy the room": everything a hand moved here goes back.
func _tidy(t: Node) -> void:
	var door: Door = t._holdable("upstairs hall door", ROOM)
	var toilet: Node = _mine(t, "toilet")
	var bath: Node = _bath(t)
	var sink: Node = _sink_tap(t)
	var cloth = t._holdable("moving shower curtain", ROOM)
	var cabinet: Hinge = t._holdable("moving cabinet door", ROOM)
	if door == null or toilet == null or bath == null or sink == null or not cloth is Cloth or cabinet == null:
		t.check("the bathroom has everything to tidy", false)
		return
	door.set_angle(deg_to_rad(50))
	toilet.lid.set_angle(deg_to_rad(100))
	toilet.seat.set_angle(deg_to_rad(90))
	toilet.flush()
	bath.run(true)
	sink.run(true)
	cabinet.set_angle(deg_to_rad(90))
	cloth._shove(0, 1.2)
	await t._frames(60)
	t.check("before tidying: the door open, the lid and seat up, a flush, the taps running, the tub filling, the cabinet open, the curtain drawn",
			door.angle() > 0.5 and toilet.flushing() and bath.water.flow > 0.5 and sink.water.flow > 0.5 and bath.basins[0].water > 1.0
			and cabinet.angle() > 1.0 and cloth._rings.min() > 0.5)
	t.app.house.tidy()
	await t._frames(40)
	t.check("tidied, the door is shut (%.1f degrees)" % rad_to_deg(door.angle()), absf(door.angle()) < 0.01)
	t.check("the lid and seat are down", absf(toilet.lid.angle()) < 0.01 and absf(toilet.seat.angle()) < 0.01)
	t.check("the toilet's water is still", not toilet.flushing() and not toilet.whirl.visible)
	t.check("the taps are off, and the tub is empty", bath.water.flow == 0.0 and sink.water.flow == 0.0 and bath.basins[0].water < 0.01)
	t.check("the cabinet is shut", absf(cabinet.angle()) < 0.01)
	var off := 0.0   # how far any ring is from where it hangs, evenly along the rod
	for i in cloth._rings.size():
		off = maxf(off, absf(cloth._rings[i] - cloth._across.length() * i / (cloth._rings.size() - 1.0)))
	t.check("the shower curtain hangs across the tub again (rings %.3f m from home)" % off, off < 0.001)
