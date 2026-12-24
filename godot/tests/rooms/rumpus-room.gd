# The rumpus room's own test, run by tests/test_house.gd (see README.md here): the punching bag batted by
# a hand, pulled aside and hit by a thrown block and a thrown teddy bear; the toy box's lid lifted, the toys
# taken out and the lid let down shut; the den's sizes, its TV switched on and off, a cupboard and the
# window seat opened; the curtains drawn; the light switch; then "Tidy the room" puts it all back.
extends RefCounted

const ROOM := "rumpus-room"
const CLIP := "res://tests/media/clips/tv-room/phone/1.ogg"   # 0.6 s: lent to what talks, since the tests have no episodes
const OFFSET := Vector2(11.12, 2.44)   # the room's south-west corner in the house


func run(t: Node) -> void:
	await t._movable_chair("armchair", ROOM, 15.0, 30.0)   # an upholstered armchair
	await t._movable_chair("beanbag", ROOM, 2.0, 7.0)   # a bag of foam beads
	await _armchair_dragged(t)
	_sizes(t)
	await _bag_batted(t)
	await _bag_pulled(t)
	await _toy_box(t)
	await _bag_hit_by_a_block(t)
	await _ball_bounces(t)
	await _den(t)
	await _curtains(t)
	await _bear(t)
	await _switch(t)
	await _tidy(t)


# A room point (x east, y north, z up, from the room's south-west corner) in Godot's axes.
func _at(x: float, y: float, z: float) -> Vector3:
	return Vector3(OFFSET.x + x, z, -(OFFSET.y + y))


# The green armchair is a chair that moves: a hand on its back drags it toward the TV, heavy and slow.
func _armchair_dragged(t: Node) -> void:
	var chair := t._holdable("Loose armchair", ROOM) as Carried
	if chair == null:
		return
	var top := chair.body.global_transform * Vector3(chair.box.get_center().x, chair.box.end.y, chair.box.get_center().z)
	var from := chair.body.global_position
	await t._go(t.left, top + Vector3(0, 0.3, 0))
	await t._go(t.left, top)
	await t._grip(t.left, true)
	t.check("a hand on the green armchair takes it", chair.holder == t.left)
	await t._go(t.left, top + Vector3(0, 0.02, -0.4), 60)   # northward, toward the TV
	await t._frames(20)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.6, 0))
	await t._frames(150)
	var moved := Vector2(chair.body.global_position.x - from.x, chair.body.global_position.z - from.z).length()
	t.check("dragged, the armchair stands %.2f m nearer the TV, upright and asleep" % moved,
			moved > 0.25 and chair.body.global_basis.y.normalized().y > 0.99 and chair.body.sleeping)
	t.app.house.tidy()
	await t._frames(3)
	t.check("tidying puts the armchair back", chair.body.freeze and chair.body.global_transform.origin.distance_to(chair._home.origin) < 0.005)


# Real sizes: a heavy bag 0.38 m across and 1 m long, hanging with its foot about 0.55 m off the floor,
# so a grown-up punches its middle; a toy box under knee height.
func _sizes(t: Node) -> void:
	var bag := t.app.house.get_node(ROOM).find_child("bag", true, false) as MeshInstance3D
	t.check("the rumpus room has a punching bag", bag != null)
	if bag:
		var box: AABB = bag.global_transform * bag.get_aabb()
		t.check("the bag is %.2f m across and %.2f m long (0.3-0.45, 0.9-1.2)" % [box.size.x, box.size.y],
				box.size.x > 0.3 and box.size.x < 0.45 and box.size.y > 0.9 and box.size.y < 1.2)
		t.check("its foot is %.2f m off the floor and its top %.2f m (0.4-0.7, 1.4-1.7)" % [box.position.y, box.end.y],
				box.position.y > 0.4 and box.position.y < 0.7 and box.end.y > 1.4 and box.end.y < 1.7)
	# Its red rope runs from the bag's top up to an eye bolt in a plate on the ceiling (2.44 m).
	var rope := t.app.house.get_node(ROOM).find_child("bag rope", true, false) as MeshInstance3D
	var eye := t.app.house.get_node(ROOM).find_child("bag hook eye", true, false) as MeshInstance3D
	var plate := t.app.house.get_node(ROOM).find_child("bag hook plate", true, false) as MeshInstance3D
	t.check("the bag hangs on a rope from an eye bolt in a ceiling plate", rope != null and eye != null and plate != null)
	if rope and eye and plate:
		var r: AABB = rope.global_transform * rope.get_aabb()
		var e: AABB = eye.global_transform * eye.get_aabb()
		var p: AABB = plate.global_transform * plate.get_aabb()
		t.check("the rope is %.2f m long and %.3f m thick, and meets the eye (rope top %.2f m, eye %.2f-%.2f m)" % [r.size.y, r.size.x, r.end.y, e.position.y, e.end.y],
				r.size.y > 0.7 and r.size.y < 0.85 and r.size.x > 0.025 and r.size.x < 0.05 and r.end.y > e.position.y and r.end.y < e.end.y)
		t.check("the plate is on the ceiling, over the eye (plate %.3f-%.3f m up)" % [p.position.y, p.end.y],
				absf(p.end.y - 2.44) < 0.005 and p.position.y < 2.44 and e.end.y > p.position.y - 0.03 and p.has_point(Vector3(e.get_center().x, p.get_center().y, e.get_center().z)))
	var lid: Hinge = t._holdable("moving toy box lid", ROOM)
	t.check("the toy box has a lid on a hinge", lid != null)
	if lid:
		var box: AABB = lid.part.global_transform * (lid.part as MeshInstance3D).get_aabb()
		t.check("the toy box is %.2f m long, %.2f m deep and %.2f m high (0.8-1.0, 0.4-0.6, 0.45-0.6)" % [box.size.x, box.size.z, box.end.y],
				box.size.x > 0.8 and box.size.x < 1.0 and box.size.z > 0.4 and box.size.z < 0.6 and box.end.y > 0.45 and box.end.y < 0.6)


# A hand swiping through the bag sets it swinging with a thump, and it settles back by itself.
func _bag_batted(t: Node) -> void:
	var bag: Node = t._behaviour("punching_bag (punching bag)")
	var body := t.app.house.find_child("Swinging punching bag", true, false) as RigidBody3D
	t.check("the punching bag swings, and thumps", bag != null and body != null)
	if bag == null or body == null:
		return
	t.check("its thump has been made", Sounds.stream("punching_bag_thump") != null)
	var middle := _at(3.5, 0.9, 1.1)
	await t._go(t.right, middle + Vector3(-0.6, 0.5, 0))   # above and to the west, then down beside it
	await t._go(t.right, middle + Vector3(-0.6, 0, 0))
	await t._frames(30)
	var rest := body.global_transform
	var before: int = bag.thumps
	await t._go(t.right, middle + Vector3(0.5, 0, 0), 8)   # a quick punch through it, west to east
	await t._frames(10)
	var swung := body.global_basis.y.angle_to(rest.basis.y)
	t.check("punched, the bag swings (%.1f degrees)" % rad_to_deg(swung), swung > deg_to_rad(2.0))
	t.check("and thumps (%d)" % (bag.thumps - before), bag.thumps > before)
	await t._go(t.right, middle + Vector3(0.5, -0.8, -1.0), 6)   # down and away north, out of its way
	await t._go(t.right, middle + Vector3(-0.8, -0.5, -1.0))
	var peak := 0.0
	for i in 90:
		await t.get_tree().physics_frame
		peak = maxf(peak, body.global_basis.y.angle_to(rest.basis.y))
	t.check("but it is heavy: a hard punch swings it %.0f degrees at most (5-40)" % rad_to_deg(peak), peak > deg_to_rad(5.0) and peak < deg_to_rad(40.0))
	await t._frames(72 * 12)
	var off := body.global_basis.y.angle_to(rest.basis.y)
	t.check("then it settles back (%.1f degrees off)" % rad_to_deg(off), off < deg_to_rad(3.0))


# A hand takes the bag and pulls it aside; let go, it swings back through where it hung.
func _bag_pulled(t: Node) -> void:
	var swinging: Swinging = t._holdable("Swinging punching bag")
	t.check("a hand can take hold of the bag", swinging != null)
	if swinging == null:
		return
	var rest := swinging.body.global_transform
	var side := _at(3.5, 0.9, 1.0) + Vector3(0, 0, 0.2)   # its south face, a little below the middle
	await t._go(t.left, side + Vector3(0, 0, 0.3))
	await t._go(t.left, side + Vector3(0, 0, 0.02))
	await t._grip(t.left, true)
	t.check("a hand takes the bag by its side", swinging.holder == t.left)
	await t._go(t.left, side + Vector3(0, 0.15, 0.6), 40)
	await t._frames(20)
	var bent := swinging.body.global_basis.y.angle_to(rest.basis.y)
	t.check("pulled south, the bag comes with the hand (%.0f degrees)" % rad_to_deg(bent), bent > deg_to_rad(10.0))
	await t._grip(t.left, false)
	await t._go(t.left, side + Vector3(0.8, 0.5, 0.8), 10)
	var crossed := false
	for i in 120:
		await t.get_tree().physics_frame
		if (swinging.body.global_transform * swinging.box.get_center()).z < (rest * swinging.box.get_center()).z:
			crossed = true
			break
	t.check("let go, it swings back through where it hung", crossed)
	await t._frames(72 * 12)


# The toy box: the lid lifts by its front edge with a creak and stays up against the wall; the blocks
# and the ball come out in a hand; the lid, pushed nearly shut, closes with a thud.
func _toy_box(t: Node) -> void:
	var box: Node = t._behaviour("toy_box (toy box)")
	var lid: Hinge = t._holdable("moving toy box lid", ROOM)
	t.check("the toy box has its behaviour and its lid", box != null and lid != null)
	if box == null or lid == null:
		return
	t.check("its sounds have been made", Sounds.stream("toy_box_creak") != null and Sounds.stream("toy_box_shut") != null)
	t.check("the lid starts shut", absf(lid.angle()) < 0.01)
	var front := _at(1.93, 0.505, 0.505)   # the middle of its front edge
	var away := Vector3(0, 0.1, -0.3)      # out into the room, north
	await t._go(t.left, front + away)
	await t._go(t.left, front)
	await t._grip(t.left, true)
	t.check("a hand takes the lid by its front edge", lid.holder == t.left)
	var creaks: int = box.creaks   # counted from here: another test (door-hands) may have lifted it already
	await t._swing(t.left, lid, front, 80)
	t.check("the lid lifts with the hand (%.0f degrees)" % rad_to_deg(lid.angle()), absf(rad_to_deg(lid.angle()) - 80) < 8)
	t.check("with a creak", box.creaks - creaks == 1)
	await t._swing(t.left, lid, front, 120, 80)
	t.check("it opens no further than its stop, upright by the wall (%.0f degrees)" % rad_to_deg(lid.angle()), rad_to_deg(lid.angle()) < 88)
	var top: AABB = lid.part.global_transform * (lid.part as MeshInstance3D).get_aabb()
	t.check("and stays off the wall behind it (%.3f m)" % (-OFFSET.y - top.end.z), top.end.z < -OFFSET.y)
	await t._swing(t.left, lid, front, 70, 120)   # back a little from the stop, and let go there
	await t._grip(t.left, false)
	var out_from_lid: Vector3 = (t.left.global_position - lid._pivot).normalized()
	await t._go(t.left, t.left.global_position + out_from_lid * 0.3 + Vector3(0, 0, -0.3))   # away from it, never through it
	await t._frames(30)
	t.check("let go, the lid stays up (%.0f degrees)" % rad_to_deg(lid.angle()), rad_to_deg(lid.angle()) > 60)

	# Each toy comes out in the hand, and is set down on the carpet in front of the box.
	var spot := 0
	for toy in ["block red", "block yellow", "block blue", "block orange", "toy ball"]:
		var thing: Carried = t._holdable("Loose " + toy, ROOM)
		t.check("the %s is a loose thing in the toy box" % toy, thing != null)
		if thing == null:
			continue
		var at: Vector3 = thing.body.global_transform * thing.box.get_center()
		t.check("the %s lies inside the box, below its rim (%.2f m up)" % [toy, at.y], at.y < 0.45 and at.z > -(OFFSET.y + 0.5))
		await t._go(t.right, at + Vector3(0, 0.45, 0))
		await t._go(t.right, at)
		await t._grip(t.right, true)
		t.check("a hand takes the %s" % toy, thing.holder == t.right)
		var down := _at(1.5 + spot * 0.18, 0.9, 0.12)
		await t._go(t.right, at + Vector3(0, 0.45, 0), 20)
		await t._go(t.right, down + Vector3(0, 0.1, 0), 25)
		await t._frames(10)
		var out: Vector3 = thing.body.global_transform * thing.box.get_center()
		t.check("it comes out of the box with the hand (%.2f m from it)" % out.distance_to(t.right.global_position), out.distance_to(t.right.global_position) < 0.12)
		await t._grip(t.right, false)
		await t._go(t.right, down + Vector3(0, 0.5, 0))
		await t._frames(40)
		spot += 1
	var red: Carried = t._holdable("Loose block red", ROOM)
	if red:
		t.check("a block set down lies on the carpet (%.2f m up)" % red.body.global_position.y, red.body.global_position.y < 0.1)

	# Pushed nearly shut, the lid closes itself, with a thud.
	await t._go(t.left, front + Vector3(0, 0.5, -0.3))
	var open_front := lid._pivot + Basis(lid._axis, lid.angle()) * (front - lid._pivot)
	await t._go(t.left, open_front)
	await t._grip(t.left, true)
	t.check("a hand takes the open lid", lid.holder == t.left)
	var thuds: int = box.thuds
	await t._swing(t.left, lid, front, 0, rad_to_deg(lid.angle()))   # down to shut: it stops a little short, on the hand
	await t._grip(t.left, false)
	await t._go(t.left, front + Vector3(0, 0, -0.3))   # straight out from its front edge
	await t._frames(60)
	t.check("let go nearly shut, the lid closes (%.1f degrees)" % rad_to_deg(lid.angle()), absf(lid.angle()) < 0.01)
	t.check("with a thud", box.thuds - thuds == 1)

	# A short lid may stand a palm-width above the rim when the fingers slip out.
	lid.set_angle(deg_to_rad(12.0))
	await t._frames(30)
	t.check("it stays up when left a little wider than a hand", rad_to_deg(lid.angle()) > 11.0 and box.thuds == thuds + 1)
	lid.set_angle(deg_to_rad(8.0))
	await t._frames(30)
	t.check("from a hand-width it settles with one more thud", lid.body.freeze and absf(lid.angle()) < 0.01 and box.thuds == thuds + 2)


# A block thrown at the bag strikes it: the bag thumps and moves a little.
func _bag_hit_by_a_block(t: Node) -> void:
	var bag: Node = t._behaviour("punching_bag (punching bag)")
	var block: Carried = t._holdable("Loose block yellow", ROOM)
	var swinging: Swinging = t._holdable("Swinging punching bag")
	if bag == null or block == null or swinging == null:
		return
	var struck := []
	swinging.hit.connect(func(by: Node3D, _at: Vector3, _speed: float): struck.append(by))
	var at: Vector3 = block.body.global_transform * block.box.get_center()
	await t._go(t.right, at + Vector3(0, 0.4, 0))
	await t._go(t.right, at)
	await t._grip(t.right, true)
	t.check("a hand picks the yellow block up off the carpet", block.holder == t.right)
	var start := _at(2.5, 0.9, 1.1)   # a metre west of the bag, level with its middle
	await t._go(t.right, start + Vector3(0, 0.3, 0), 30)
	await t._go(t.right, start, 15)
	var before: int = bag.thumps
	await t.get_tree().create_timer(0.3).timeout   # past the last thump's quiet time
	await _throw(t, t.right, _at(3.0, 0.9, 1.1))
	await t._frames(20)
	t.check("the block thrown at the bag strikes it", struck.has(block.body))
	t.check("and the bag thumps (%d)" % (bag.thumps - before), bag.thumps > before)
	await t._frames(72 * 6)


# The rubber ball bounces: dropped from a metre, it comes back up off the carpet.
func _ball_bounces(t: Node) -> void:
	var ball: Carried = t._holdable("Loose toy ball", ROOM)
	if ball == null:
		return
	var at: Vector3 = ball.body.global_transform * ball.box.get_center()
	await t._go(t.right, at + Vector3(0, 0.3, 0))
	await t._go(t.right, at)
	await t._grip(t.right, true)
	t.check("a hand picks up the ball", ball.holder == t.right)
	var high := _at(0.8, 2.6, 1.1)   # out in the open, west of the TV
	await t._go(t.right, high, 30)
	await t._frames(20)
	await t._grip(t.right, false)
	await t._go(t.right, high + Vector3(0, 0.6, 0), 5)
	var landed := false
	var up_again := 0.0
	for i in 200:
		await t.get_tree().physics_frame
		var y: float = (ball.body.global_transform * ball.box.get_center()).y
		if not landed and y < 0.12:
			landed = true
		elif landed:
			up_again = maxf(up_again, y)
	t.check("let go, the rubber ball bounces back up off the carpet (to %.2f m)" % up_again, landed and up_again > 0.3)


# The TV den (rooms/rumpus-room/sheet.md): real sizes, the set facing the armchair and working, the
# cupboards and the window seat opening, and a teddy bear to throw at the bag.
func _den(t: Node) -> void:
	var room: Node = t.app.house.get_node(ROOM)
	var box := func(part: String) -> AABB:
		var m := room.find_child(part, true, false) as MeshInstance3D
		return m.global_transform * m.get_aabb() if m else AABB()
	var cupboard: AABB = box.call("cupboard west")
	t.check("the built-in cupboards are %.2f m high and %.2f m deep (2.4-2.5, 0.4-0.5)" % [cupboard.end.y, cupboard.size.z],
			cupboard.end.y > 2.4 and cupboard.end.y < 2.5 and cupboard.size.z > 0.4 and cupboard.size.z < 0.5)
	var seat: AABB = box.call("window seat cushion")
	t.check("the window seat is %.2f m high (0.45-0.55)" % seat.end.y, seat.end.y > 0.45 and seat.end.y < 0.55)
	var table: AABB = box.call("tv table top")
	t.check("the TV table is %.2f m high (0.35-0.45)" % table.end.y, table.end.y > 0.35 and table.end.y < 0.45)
	var board: AABB = box.call("dartboard")
	t.check("the dartboard's middle is %.2f m up (1.70-1.76)" % board.get_center().y, board.get_center().y > 1.70 and board.get_center().y < 1.76)
	var bag: AABB = box.call("bag")
	var toy_box: AABB = box.call("toy box front")
	var gaps := [OFFSET.x + 4.4 - bag.get_center().x, -OFFSET.y - bag.get_center().z, bag.get_center().x - toy_box.end.x]
	t.check("the bag hangs %.2f m from the east wall, %.2f m from the south wall and %.2f m from the toy box (0.85 or more)" % gaps, gaps.min() >= 0.85)

	var tv: Node = _mine(t, "tv")
	t.check("the den has a TV", tv != null)
	if tv:
		t.check("it faces south, to the armchair (%s), at two thirds the size of the TV room's (%.2f)" % [tv.front, tv.set_scale],
				tv.front.dot(Vector3.BACK) > 0.9 and absf(tv.set_scale - 0.667) < 0.03)
		var tube: AABB = tv.screen.global_transform * (tv.screen as MeshInstance3D).get_aabb()
		t.check("its screen is on its south face, %.2f m up" % tube.get_center().y, tube.get_center().y > 0.5 and tube.get_center().y < 0.9 and tube.get_center().z > tv.tv.global_position.z)
		await t._press(tv.on_button)
		t.check("its ON button switches it on", tv.on)
		await t._press(tv.off_button)
		t.check("and its OFF button off", not tv.on)

	# A cupboard door and a window seat door, each taken by its knob and swung open.
	for which: Array in [["cupboard west door 1", _at(0.388, 3.92, 1.0)], ["window seat door 1", _at(1.713, 3.92, 0.295)]]:
		var door: Hinge = t._holdable(which[0], ROOM)
		t.check("the %s is on a hinge" % which[0], door != null)
		if door == null:
			continue
		var knob: Vector3 = which[1]
		await t._go(t.left, knob + Vector3(0, 0, 0.3))
		await t._go(t.left, knob)
		await t._grip(t.left, true)
		t.check("a hand takes the %s by its knob" % which[0], door.holder == t.left)
		await t._swing(t.left, door, knob, 70)
		t.check("and it swings open (%.0f degrees)" % rad_to_deg(absf(door.angle())), absf(rad_to_deg(door.angle())) > 50)
		await t._swing(t.left, door, knob, 0, 70)
		await t._grip(t.left, false)
		await t._go(t.left, knob + Vector3(0, 0, 0.3))
		await t._frames(30)
		t.check("shut again, it stays shut (%.1f degrees)" % rad_to_deg(door.angle()), absf(door.angle()) < 0.05)

	# The teddy bear is thrown at the bag, from the north.
	var bear: Carried = t._holdable("Loose teddy bear", ROOM)
	var swinging: Swinging = t._holdable("Swinging punching bag")
	t.check("the teddy bear is a loose thing on the carpet", bear != null)
	if bear and swinging:
		var struck := []
		var note := func(by: Node3D, _where: Vector3, _speed: float): struck.append(by)
		swinging.hit.connect(note)
		var at: Vector3 = bear.body.global_transform * bear.box.get_center()
		await t._go(t.right, at + Vector3(0, 0.4, 0))
		await t._go(t.right, at)
		await t._grip(t.right, true)
		t.check("a hand picks the bear up", bear.holder == t.right)
		var start := _at(3.5, 2.0, 1.1)
		await t._go(t.right, start + Vector3(0, 0.3, 0), 30)
		await t._go(t.right, start, 15)
		await _throw(t, t.right, _at(3.5, 1.5, 1.1))
		await t._frames(20)
		t.check("thrown at the bag, the bear strikes it", struck.has(bear.body))
		swinging.hit.disconnect(note)
		await t._frames(72 * 6)


# Each curtain is cloth, faces into the room, and taken by its hem near the middle of the window
# it draws aside and stays.
func _curtains(t: Node) -> void:
	for side in ["west", "east"]:
		var curtain = t._holdable("moving curtain " + side, ROOM)
		t.check("the window's %s curtain is cloth" % side, curtain is Cloth and not curtain.rag)
		if not curtain is Cloth:
			continue
		var cloth: Cloth = curtain
		t.check("the %s curtain faces into the room, south (%s)" % [side, cloth._out], cloth._out.dot(Vector3.BACK) > 0.9)
		var hand: XRController3D = t.left
		var window_middle := OFFSET.x + 2.2
		var far_end_inner := absf((cloth._corner + cloth._across).x - window_middle) < absf(cloth._corner.x - window_middle)
		var inner := 0.9 if far_end_inner else 0.1
		var aside := (-cloth._across if far_end_inner else cloth._across).normalized()
		var hem := cloth._corner + cloth._across * inner + cloth._down * 0.8
		await t._go(hand, hem + cloth._out * 0.3, 30)
		await t._go(hand, hem + cloth._out * 0.03, 20)
		await t._grip(hand, true)
		t.check("a hand takes the %s curtain by its hem" % side, cloth.holder == hand)
		var rings_before: Array = cloth._rings.duplicate()
		await t._go(hand, hem + aside * 0.3 + cloth._out * 0.1, 60)
		await t._grip(hand, false)
		await t._go(hand, hem + aside * 0.3 + cloth._out * 0.5, 20)
		await t._frames(144)
		var moved := 0.0
		for i in rings_before.size():
			moved = maxf(moved, absf(cloth._rings[i] - rings_before[i]))
		t.check("pulled aside and let go, the %s curtain stays drawn (its rings moved up to %.2f m)" % [side, moved], moved > 0.08)


# The light switch by the arch: a fingertip darkens the room and the ceiling lamp goes out; again, light.
func _switch(t: Node) -> void:
	var switch: Node = _mine(t, "light_switch")
	var ceiling: Node = _mine(t, "lamp", "ceiling lamp")
	t.check("the rumpus room has a light switch", switch != null)
	t.check("and a ceiling lamp that is on", ceiling != null and ceiling.on)
	if switch == null or ceiling == null:
		return
	var plate: Vector3 = switch._middle
	t.check("the switch is beside the arch, at 1.2 m (%.2f m up)" % plate.y, absf(plate.y - 1.2) < 0.05 and plate.x < OFFSET.x + 0.1)
	var out := Vector3.RIGHT   # the plate is on the west wall: out of it is east
	var touch := func(on: bool) -> void:
		PushButton.fake_tips = [[plate + out * 0.01, plate + out * 0.01]] if on else [[plate + out * 0.2, plate + out * 0.2]]
		await t._frames(3)
	await touch.call(true)
	t.check("a fingertip on the switch darkens the room, and the ceiling lamp goes out", not switch.on and not ceiling.on)
	await touch.call(false)
	await t._frames(30)
	await touch.call(true)
	t.check("touched again, it lights the room", switch.on and ceiling.on)
	await touch.call(false)
	await t._frames(30)
	await touch.call(true)
	PushButton.fake_tips = []
	t.check("and a third touch leaves it dark, for tidying to light", not switch.on)


# "Tidy the room" puts the toys back in the box, shuts the lid, stills the bag, spreads the curtains and
# turns the lights back on.
func _tidy(t: Node) -> void:
	var lid: Hinge = t._holdable("moving toy box lid", ROOM)
	if lid:
		lid.set_angle(deg_to_rad(60))
	t.app.house.tidy()
	await t._frames(30)
	for toy in ["block red", "block yellow", "block blue", "block orange", "toy ball"]:
		var thing: Carried = t._holdable("Loose " + toy, ROOM)
		if thing:
			t.check("tidying puts the %s back in the toy box" % toy, thing.body.global_transform.origin.distance_to(thing.get("_home").origin) < 0.001)
	if lid:
		t.check("tidying shuts the toy box lid", absf(lid.angle()) < 0.01)
	var swinging: Swinging = t._holdable("Swinging punching bag")
	if swinging:
		t.check("tidying stills the bag where it hangs", swinging.body.global_transform.origin.distance_to(swinging._rest.origin) < 0.01)
	var switch: Node = _mine(t, "light_switch")
	var ceiling: Node = _mine(t, "lamp", "ceiling lamp")
	if switch and ceiling:
		t.check("tidying switches the rumpus room's lights back on", switch.on and ceiling.on)
	for side in ["west", "east"]:
		var c = t._holdable("moving curtain " + side, ROOM)
		if c is Cloth:
			var off := 0.0
			for i in c._rings.size():
				off = maxf(off, absf(c._rings[i] - c._across.length() * i / (c._rings.size() - 1.0)))
			t.check("tidying hangs the %s curtain back across its rail (rings %.3f m from home)" % [side, off], off < 0.001)


# This room's behaviour of that script, and on that prop if it says which prop it runs.
func _mine(t: Node, script: String, prop_name := "") -> Node:
	for b: Node in t.app.house.behaviours:
		var prop = b.get("prop")
		if b.get_script().resource_path == "res://behaviours/%s.gd" % script and b.get_meta("room").name == ROOM \
				and (prop_name == "" or (prop is Node and prop.name == prop_name)):
			return b
	return null


# The hand swings toward `to` at about 7 metres a second and lets go on the way, as a throw does.
func _throw(t: Node, c: XRController3D, to: Vector3) -> void:
	var from := c.global_position
	var frames := maxi(4, roundi(from.distance_to(to) / 7.0 * Engine.physics_ticks_per_second))
	for i in frames:
		c.global_position = from.lerp(to, float(i + 1) / frames)
		if i == frames - 3:
			t.squeezing[c] = false
		await t.get_tree().physics_frame
	await t._frames(2)


# The bear says its next line when the hand that holds it squeezes, sings when it is held against the chest, and
# falls silent when it is let go.
func _bear(t: Node) -> void:
	var bear: Carried = t._holdable("Loose teddy bear", ROOM)
	var inside: Node = t._behaviour("teddy_bear (teddy bear)")
	t.check("the bear has its behaviour", bear != null and inside != null)
	if bear == null or inside == null:
		return
	bear.tidy()
	var at: Vector3 = bear.body.global_transform * bear.box.get_center()
	t.app.player.spawn(Vector3(at.x, 0, at.z + 0.7), 0.0)
	await t._frames(10)
	t.check("on the carpet it does no work", not inside.is_processing())
	await t._go(t.right, at + Vector3(0, 0.3, 0.1))
	await t._go(t.right, at)
	await t._grip(t.right, true)
	t.check("a hand takes the bear", bear.holder == t.right)
	await t._go(t.right, at + Vector3(0, 0.5, -0.2))
	var heard := []
	var listen := func(node: Node) -> void:
		if node is AudioStreamPlayer3D and node.stream:
			heard.append(node.stream.resource_path.get_file())
	t.get_tree().node_added.connect(listen)
	t.triggering[t.right] = true
	await t._frames(3)
	t.check("without episodes a squeeze only presses it in", inside._squeezed and bear.looks.scale.y < 0.95 and not inside.voice.talking())
	t.triggering[t.right] = false
	await t._frames(3)
	t.check("and it springs back", is_equal_approx(bear.looks.scale.y, 1.0))
	t.get_tree().node_added.disconnect(listen)
	t.check("its filling rustles both ways, heard %s" % [heard], heard.size() == 2 and heard[0].begins_with("bear_squeeze") and heard[1].begins_with("bear_release"))
	inside.voice.lend([CLIP, CLIP])
	inside.song.lend([CLIP])
	for turn in [1, 2]:
		t.triggering[t.right] = true
		await t._frames(3)
		t.check("with them squeeze %d brings line %d" % [turn, turn], await _begins(t, inside.voice, turn))
		t.triggering[t.right] = false
		await t._frames(3)
	t.check("quieter than a person", inside.voice.player.volume_db < -5.0)
	await _quiet(t, inside.voice)
	var head: Transform3D = t.app.head.global_transform
	var chest := head.origin + Vector3(0, -inside.CHEST, -inside.AHEAD)
	await t._go(t.right, t.right.global_position + chest - bear.body.global_transform * bear.box.get_center())
	await t._frames(12)
	t.check("held against the chest", inside.at_chest() and not inside.song.talking())
	t.check("it sings after three seconds", await _until(t, func() -> bool: return inside.song.talking(), 5.0) and inside.hugged >= inside.HUG_TIME)
	await _begins(t, inside.song, 1)
	await _quiet(t, inside.song)
	inside.hugged = 0.0
	await _until(t, func() -> bool: return inside.hugged >= inside.HUG_TIME, 5.0)
	t.check("and not again right away", not inside.song.talking())
	t.triggering[t.right] = true
	await t._frames(3)
	await _until(t, func() -> bool: return inside.voice.player.playing)
	await t._grip(t.right, false)
	t.triggering[t.right] = false
	await t._frames(3)
	t.check("let go, it falls silent and does no work", not inside.voice.talking() and await _quiet(t, inside.voice) and not inside.is_processing())
	inside.voice.lend([])
	inside.song.lend([])
	bear.tidy()
	await _bear_in_hand(t, bear)


# The hand you see closes round the bear wherever it is taken, and stays with your own hand.
func _bear_in_hand(t: Node, bear: Carried) -> void:
	for hand: XRController3D in [t.right, t.left]:
		var side := 1.0 if hand == t.right else -1.0   # it comes from its own side, the palm towards the bear
		for spot: Array in [["arm", Vector3(0.10 * side, 0.03, 0.03)], ["leg", Vector3(0.06 * side, -0.02, 0.09)], ["head", Vector3(0.02 * side, 0.18, 0.0)]]:
			bear.tidy()
			await t._frames(4)
			var at: Vector3 = bear.body.to_global(spot[1])
			await t._go(hand, at + Vector3(0.15 * side, 0.3, 0.1))
			await t._go(hand, at)
			await t._grip(hand, true)
			await t._go(hand, at + Vector3(0, 0.4, 0))
			await t._frames(40)
			var off := Hands.collision_hand(hand).global_position.distance_to(hand.global_position)
			var drawn := bear.looks as MeshInstance3D
			var skin: PackedVector3Array = drawn.global_transform * drawn.mesh.get_faces()
			var tips := ["Middle", "Ring"].map(func(finger: String) -> float:
				var tip := Hands.seen_bone(hand, finger + "_Tip")
				var gap := INF
				for corner in skin:
					gap = minf(gap, corner.distance_to(tip))
				return gap)
			t.check("the %s hand holds the bear by its %s: the seen hand is %.1f cm from your own, two fingertips %.1f and %.1f cm from the plush" % [
					Hands.side(hand), spot[0], off * 100.0, tips[0] * 100.0, tips[1] * 100.0], bear.holder == hand and off < 0.02 and tips.max() < 0.02)
			await t._grip(hand, false)
	bear.tidy()


# Waits for something that takes as long as the sound does.
func _until(t: Node, ok: Callable, seconds := 4.0) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while not ok.call() and Time.get_ticks_msec() < end:
		await t.get_tree().process_frame
	return ok.call()


func _begins(t: Node, voice: Node, number: int) -> bool:
	return await _until(t, func() -> bool: return voice.player.playing and voice.talking() and not voice.is_processing()) and voice.number == number


func _quiet(t: Node, voice: Node) -> bool:
	return await _until(t, func() -> bool: return not voice.talking() and not voice.player.playing)
