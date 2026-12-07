# The living room's own test, run by tests/test_house.gd (see README.md here): the piano's keys and lid,
# the standing lamp's pull chain, the photos and the poker, the light switch and the mantel clock.
# The bay curtains are cloth, which the house test already pushes and draws, with every curtain in the house.
extends RefCounted

const ROOM := "living-room"


func run(t: Node) -> void:
	await _piano(t)
	await _lamp(t)
	await _poker_and_photos(t)
	await _switch(t)
	_clock(t)
	await _curtains(t)


func _piano(t: Node) -> void:
	var piano: Node = _mine(t, "piano")
	t.check("the piano has its behaviour, with 88 keys", piano != null and piano.midi.size() == 88)
	if piano == null:
		return
	var lid: Hinge = t._holdable("moving piano lid", ROOM)
	t.check("the piano has a lid over its keys, standing open (%.0f degrees)" % (rad_to_deg(lid.angle()) if lid else 0.0),
			lid != null and absf(rad_to_deg(lid.angle()) - 92) < 3)
	var c4: int = piano.midi.find(60)
	var c_sharp: int = piano.midi.find(61)
	t.check("its white keys run A0 to C8, middle C the 24th, and C sharp is a black key",
			piano.midi[0] == 21 and piano.midi[51] == 108 and c4 == 23 and c_sharp >= 52)

	# A fingertip pushed into middle C plays it, and holds the key down until it lifts.
	PushButton.fake_tips = [[piano.key_top(c4, 0.008), piano.key_top(c4, 0.008)]]
	await t._frames(3)
	t.check("a fingertip pressing middle C plays it (note %d) and the key goes down" % piano.last_note, piano.last_note == 60 and piano.key_is_down(c4))
	PushButton.fake_tips = [[piano.key_top(c4, -0.05), piano.key_top(c4, -0.05)]]
	await t._frames(3)
	t.check("lifted off, the key comes back up", not piano.key_is_down(c4))
	PushButton.fake_tips = [[piano.key_top(c_sharp, 0.008), piano.key_top(c_sharp, 0.008)]]
	await t._frames(3)
	t.check("the black key behind it plays C sharp (note %d)" % piano.last_note, piano.last_note == 61 and piano.key_is_down(c_sharp))
	PushButton.fake_tips = [[piano.key_top(c_sharp, -0.05), piano.key_top(c_sharp, -0.05)]]
	await t._frames(3)
	# Resting on a key's top, not pushing, plays nothing.
	piano.last_note = -1
	var a0: int = 0
	PushButton.fake_tips = [[piano.key_top(a0, 0.001), piano.key_top(a0, 0.001)]]
	await t._frames(3)
	t.check("a fingertip resting on a key plays nothing", piano.last_note == -1)
	PushButton.fake_tips = []
	await t._frames(2)

	if lid == null:
		return
	# The lid, taken by its front edge and brought down part way, falls shut when let go, and latches.
	var shut_edge := _lid_front(lid)
	var shut_count := [0]
	lid.shut.connect(func(): shut_count[0] += 1)
	await t._go(t.left, _at_angle(lid, shut_edge, 92) + Vector3(0.15, 0, 0))
	await t._go(t.left, _at_angle(lid, shut_edge, 92))
	await t._grip(t.left, true)
	t.check("a hand takes the piano's lid", lid.holder == t.left)
	await t._swing(t.left, lid, shut_edge, 55, 92)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3(0.3, 0.2, 0), 10)
	await t._frames(60)
	t.check("let go below upright, the lid falls shut and latches (%.1f degrees, %d thud)" % [rad_to_deg(lid.angle()), shut_count[0]],
			absf(lid.angle()) < deg_to_rad(1) and lid.body.freeze and shut_count[0] == 1)
	PushButton.fake_tips = [[piano.key_top(c4, 0.008), piano.key_top(c4, 0.008)]]
	piano.last_note = -1
	await t._frames(3)
	t.check("with the lid shut, the keys play nothing", piano.last_note == -1)
	PushButton.fake_tips = []

	# Lifted past upright, it stays open.
	await t._go(t.left, shut_edge + Vector3(0.15, 0.05, 0))
	await t._go(t.left, shut_edge)
	await t._grip(t.left, true)
	await t._swing(t.left, lid, shut_edge, 94)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3(0.3, 0.1, 0), 10)
	await t._frames(60)
	t.check("lifted past upright and let go, the lid stays open (%.0f degrees)" % rad_to_deg(lid.angle()), rad_to_deg(lid.angle()) > 85)

	# Something thrown onto the keys plays the one it lands on.
	piano.last_note = -1
	piano.hit(null, piano.key_top(c4, -0.01), 3.0)
	t.check("a thing thrown onto middle C plays it", piano.last_note == 60)
	await t._frames(20)
	t.check("and the key bobs back up", not piano.key_is_down(c4))


# The lid's front edge, in the world, when it is shut: as far again from the hinge line as its middle.
func _lid_front(lid: Hinge) -> Vector3:
	var rest: Transform3D = lid.get("_rest")
	var middle := rest * (lid.part as MeshInstance3D).mesh.get_aabb().get_center()
	var pivot: Vector3 = lid.get("_pivot")
	var axis: Vector3 = lid.get("_axis")
	var on_line := pivot + axis * axis.dot(middle - pivot)
	return on_line + (middle - on_line) * 1.9


func _at_angle(lid: Hinge, shut_point: Vector3, degrees: float) -> Vector3:
	var pivot: Vector3 = lid.get("_pivot")
	var axis: Vector3 = lid.get("_axis")
	return pivot + Basis(axis, deg_to_rad(degrees)) * (shut_point - pivot)


func _lamp(t: Node) -> void:
	var lamp: Node = _mine(t, "lamp", "standing lamp")
	var chain: PushButton = t._button("moving lamp chain", ROOM)
	t.check("the standing lamp has a pull chain, and starts off", lamp != null and chain != null and not lamp.on)
	if lamp == null or chain == null:
		return
	await t._press(chain)
	t.check("pulling its chain lights it", lamp.on)
	await t._press(chain)
	t.check("pulling it again puts it out", not lamp.on)


func _poker_and_photos(t: Node) -> void:
	# The poker lifts out of its stand and is carried.
	var poker: Carried = t._holdable("Loose poker")
	t.check("the poker is a loose thing, metal", poker != null and poker.kind == Matter.of({"material": "metal"}))
	if poker:
		var handle := poker.body.global_transform * Vector3(poker.box.get_center().x, poker.box.end.y - 0.05, poker.box.get_center().z)
		var start := poker.body.global_position
		await t._go(t.right, handle + Vector3(0.2, 0, 0))
		await t._go(t.right, handle)
		await t._grip(t.right, true)
		t.check("a hand takes the poker by its handle", poker.holder == t.right)
		await t._go(t.right, handle + Vector3(0.35, 0.3, 0), 30)
		await t._frames(20)
		t.check("and lifts it out of the stand (it rose %.2f m)" % (poker.body.global_position.y - start.y), poker.body.global_position.y - start.y > 0.2)
		await t._grip(t.right, false)
		await t._frames(40)

	# A photo on the mantel is carried off it.
	var aunts: Carried = t._holdable("Loose photo aunts")
	t.check("the photos on the mantel are loose things", aunts != null)
	if aunts:
		var middle := aunts.body.global_transform * aunts.box.get_center()
		await t._go(t.left, middle + Vector3(0.25, 0.05, 0))
		await t._go(t.left, middle)
		await t._grip(t.left, true)
		t.check("a hand takes a photo off the mantel", aunts.holder == t.left)
		await t._go(t.left, middle + Vector3(0.5, -0.1, 0), 30)
		await t._frames(10)
		t.check("and carries it (%.2f m)" % aunts.body.global_position.distance_to(middle), aunts.body.global_position.distance_to(middle) > 0.3)
		await t._grip(t.left, false)
		await t._frames(10)

	# A photo struck by something thrown is knocked loose: it tilts, and topples.
	var lisa: Carried = t._holdable("Loose photo lisa")
	if lisa and poker:
		var up := lisa.body.global_basis.y
		var target := lisa.body.global_transform * lisa.box.get_center()
		poker.body.freeze = false
		poker.body.global_transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), target + Vector3(0.0, 0.0, -0.35))   # lying flat, just north of it
		poker.body.linear_velocity = Vector3(0, 0, 4.0)   # thrown south at it
		poker.body.angular_velocity = Vector3.ZERO
		await t._frames(60)
		var tilt := rad_to_deg(up.angle_to(lisa.body.global_basis.y))
		t.check("a photo hit by a thrown poker tilts or falls (%.0f degrees, moved %.2f m)" % [tilt, lisa.body.global_position.distance_to(target)],
				not lisa.body.freeze and (tilt > 10 or lisa.body.global_position.distance_to(target) > 0.1))
	t.app.house.tidy()
	await t._frames(5)
	if aunts:
		t.check("tidying puts the photos back on the mantel", aunts.body.freeze and aunts.body.global_transform.origin.distance_to(aunts.get("_home").origin) < 0.001)


func _switch(t: Node) -> void:
	var switch: Node = _mine(t, "light_switch")
	var ceiling: Node = _mine(t, "lamp", "ceiling lamp")
	t.check("the living room has a light switch by the front hall arch", switch != null)
	t.check("and a ceiling lamp that is on (%s)" % (ceiling.on if ceiling else "missing"), ceiling != null and ceiling.on)
	if switch == null or ceiling == null:
		return
	switch.hit(null, Vector3.ZERO, 1.0)
	t.check("the switch darkens the room, and the ceiling lamp goes out with it", not switch.on and not ceiling.on)
	switch.hit(null, Vector3.ZERO, 1.0)
	t.check("and lights it again", switch.on and ceiling.on)


func _clock(t: Node) -> void:
	var clock: Node = _mine(t, "mantel_clock")
	t.check("the mantel clock has its behaviour", clock != null)
	if clock == null:
		return
	clock.show_time({"hour": 15, "minute": 0, "second": 0})
	var hour := rad_to_deg(clock.hand_angle(clock.hour_hand, clock._hour_rest))
	var minute := rad_to_deg(clock.hand_angle(clock.minute_hand, clock._minute_rest))
	t.check("at three o'clock its hour hand points to three (%.0f degrees round) and its minute hand to twelve (%.0f)" % [hour, minute],
			absf(hour - 90) < 1 and (minute < 1 or minute > 359))
	# Seen from the front (from the east), three o'clock is to the right: north, which is -z.
	var tip: Vector3 = clock.hour_hand.global_transform * Vector3.ZERO
	t.check("and three is on the right as you face the clock (the hand's middle is %.3f m north of the face's)" % (clock._pivot.z - tip.z), clock._pivot.z - tip.z > 0.01)
	clock.show_time(Time.get_time_dict_from_system())


func _curtains(t: Node) -> void:
	for side in ["west", "east"]:
		var curtain = t._holdable("moving curtain " + side, ROOM)
		t.check("the bay window's %s curtain is cloth" % side, curtain is Cloth and not curtain.rag)
		await t._frames(1)


# This room's behaviour of that script, and on that prop if it says which prop it runs. Not by the
# node's name: a second "light_switch (light switch)" in the house is renamed by Godot.
func _mine(t: Node, script: String, prop_name := "") -> Node:
	for b: Node in t.app.house.behaviours:
		var prop = b.get("prop")
		if b.get_script().resource_path == "res://behaviours/%s.gd" % script and b.get_meta("room").name == ROOM \
				and (prop_name == "" or (prop is Node and prop.name == prop_name)):
			return b
	return null
