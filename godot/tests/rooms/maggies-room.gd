# Maggie's room's own test, run by tests/test_house.gd (see README.md here): the mobile turns and plays
# its tune, the xylophone's bars play under a fingertip and under the mallet, the blocks stack and get
# knocked over, the pacifier squeaks, nothing stands in the door's way, and "Tidy the room" puts it all back.
extends RefCounted

const ROOM := "maggies-room"
const FLOOR := 2.74   # the room's floor, upstairs
const BLOCKS := ["block red", "block yellow", "block blue", "block green", "block orange", "block purple"]
const LOOSE := BLOCKS + ["pacifier", "xylophone mallet"]

var _homes := {}   # each loose thing's name -> where the room put it, to check "Tidy the room" puts it back


func run(t: Node) -> void:
	for n: String in LOOSE:
		var thing: Carried = t._holdable("Loose " + n, ROOM)
		if thing:
			_homes[n] = thing.body.global_position
	await _mobile(t)
	await _xylophone(t)
	await _blocks(t)
	await _pacifier(t)
	_door_clear(t)
	await t._room_light(ROOM)
	await _tidy(t)


# The mobile: turned round by a hand it plays the lullaby, note by note as it turns; let go turning, it
# spins on and the tune goes on, then stops with it. A hand brushing it sets it turning.
func _mobile(t: Node) -> void:
	var mobile: Node = t._behaviour("mobile (mobile)")
	var spin: Spin = t._holdable("moving mobile", ROOM)
	t.check("the mobile turns (a Spin) and has its behaviour", mobile != null and spin != null)
	if mobile == null or spin == null:
		return
	var low: float = (spin.part.global_transform * (spin.part as MeshInstance3D).mesh.get_aabb()).position.y - FLOOR
	t.check("the mobile hangs over the crib, out of the way of heads but in reach (its lowest at %.2f m)" % low, low > 1.3 and low < 1.6)
	t.check("still, the mobile does no work each frame", not mobile.is_processing())

	var sun := spin.part.find_child("moving mobile sun", true, false) as Node3D
	var at := sun.global_position
	await t._go(t.left, at + Vector3(-0.3, 0, 0))
	await t._go(t.left, at)
	await t._grip(t.left, true)
	t.check("a hand takes the mobile by the sun hanging from it", spin.holder == t.left)
	await t._swing(t.left, spin, at, 240)
	t.check("it turns with the hand (%.0f degrees)" % rad_to_deg(spin.angle()), absf(rad_to_deg(spin.angle()) - 240) < 20)
	t.check("turned round, it plays the music box's notes (%d so far)" % mobile.played, mobile.played >= 3)
	t.check("the tune starts on an E, as Brahms' Lullaby does", mobile.TUNE[0][0] == 4)
	await t._grip(t.left, false)
	await t._go(t.left, at + Vector3(-0.4, -0.3, 0))
	await t._frames(30)

	# Set spinning and left alone, it plays on as it turns, and when it has stopped so does the tune.
	var before: int = mobile.played
	spin.spin_at(3.0)
	await t._frames(144)
	t.check("spinning by itself, it goes on playing (%d more notes)" % (mobile.played - before), mobile.played - before >= 4)
	spin.spin_at(0.0)
	await t._frames(30)
	var after: int = mobile.played
	await t._frames(60)
	t.check("stopped, it is silent and does no work", mobile.played == after and not mobile.is_processing())

	# A hand swept through the sun at the end of its arm pushes it round.
	var turned := spin.angle()
	at = sun.global_position
	await t._go(t.right, at + Vector3(-0.1, 0, 0.3))
	await t._go(t.right, at + Vector3(0, 0, 0.15))
	await t._go(t.right, at + Vector3(0, 0, -0.2), 6)
	await t._frames(20)
	t.check("a hand brushing it sets it turning (%.0f degrees)" % rad_to_deg(spin.angle() - turned), absf(spin.angle() - turned) > deg_to_rad(5))
	await t._go(t.right, at + Vector3(-0.4, -0.4, -0.2))
	spin.spin_at(0.0)


# The xylophone: each bar plays its note under a fingertip, the long one lowest; the mallet strikes
# the bar it comes down on.
func _xylophone(t: Node) -> void:
	var xylo: Node = t._behaviour("xylophone (xylophone)")
	t.check("the xylophone has its behaviour and six bars", xylo != null and xylo.bars.size() == 6)
	if xylo == null or xylo.bars.size() != 6:
		return
	var first: Vector3 = xylo.bars[0].global_position
	var last: Vector3 = xylo.bars[5].global_position
	t.check("its low notes are on the left of someone kneeling at it facing the window", first.x > last.x)
	for i in 6:
		var played: int = xylo.played
		await t._press(t._button("moving xylophone bar %d" % (i + 1), ROOM))
		t.check("a fingertip on bar %d plays its note (%d semitones over C6)" % [i + 1, xylo.NOTES[i]], xylo.played == played + 1 and xylo.last_bar == i)
	t.check("the notes climb a C major scale", xylo.NOTES == [0, 2, 4, 5, 7, 9])

	# The mallet, taken by its handle, comes down on the fourth bar.
	var mallet: Carried = t._holdable("Loose xylophone mallet", ROOM)
	t.check("the xylophone has a mallet beside it", mallet != null)
	if mallet == null:
		return
	var handle := mallet.body.global_transform * mallet.box.get_center() + Vector3(-0.05, 0, 0)
	await t._go(t.left, handle + Vector3(0, 0.3, 0))
	await t._go(t.left, handle)
	await t._grip(t.left, true)
	t.check("a hand takes the mallet", mallet.holder == t.left)
	var bar := xylo.bars[3] as MeshInstance3D
	var top := bar.global_transform * bar.mesh.get_aabb()
	var target := Vector3(top.get_center().x, top.end.y + 0.01, top.get_center().z)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.15, 0), 20)
	# The head comes down first, as a hand strikes: tipped a little below the handle, so the handle can't
	# touch the next bar first (which bar rings is whichever the mallet touches first).
	t.left.global_basis = Basis(Vector3.BACK, deg_to_rad(-10.0)) * t.left.global_basis
	await t._frames(20)
	var head := _mallet_head(mallet)
	var hand_to_head: Vector3 = head - t.left.global_position
	await t._go(t.left, target + Vector3(0, 0.1, 0) - hand_to_head, 30)
	await t._frames(10)
	var played: int = xylo.played
	await t._go(t.left, target + Vector3(0, -0.02, 0) - hand_to_head, 3)
	await t._frames(10)
	t.check("struck with the mallet, the fourth bar rings (bar %d, %d notes)" % [xylo.last_bar + 1, xylo.played - played], xylo.played > played and xylo.last_bar == 3)
	await t._go(t.left, target + Vector3(0, 0.15, 0) - hand_to_head, 20)
	await t._grip(t.left, false)
	await t._frames(40)

	# A block thrown down onto a bar from a hand plays it too: the physics delivers the strike.
	var block: Carried = t._holdable("Loose block purple", ROOM)
	if block == null:
		t.check("there is a purple block to throw", false)
		return
	var at := block.body.global_transform * block.box.get_center()
	await t._go(t.right, at + Vector3(0, 0.3, 0))
	await t._go(t.right, at)
	await t._grip(t.right, true)
	t.check("a hand takes a block to throw at the xylophone", block.holder == t.right)
	var second := xylo.bars[1] as MeshInstance3D
	var over := second.global_transform * second.mesh.get_aabb()
	var above := Vector3(over.get_center().x, over.end.y + 0.2, over.get_center().z)
	await t._go(t.right, at + Vector3(0, 0.3, 0), 20)
	await t._go(t.right, above, 30)
	await t._frames(10)
	played = xylo.played
	await t._go(t.right, above + Vector3(0, -0.08, 0), 2)   # a flick down, and let go
	await t._grip(t.right, false)
	await t._go(t.right, above + Vector3(0, 0.3, 0.2))
	await t._frames(40)
	t.check("thrown down onto the second bar, the block plays it (bar %d, %d notes)" % [xylo.last_bar + 1, xylo.played - played],
			xylo.played > played and xylo.last_bar == 1)


# Where the mallet's head is: the far end of it from where a hand holds it, its red ball.
func _mallet_head(mallet: Carried) -> Vector3:
	var box := mallet.box
	return mallet.body.global_transform * Vector3(box.end.x - 0.015, box.get_center().y, box.get_center().z)


# The blocks: light, small wooden cubes. One set on top of the little tower stays there; one swung
# through the tower knocks it down.
func _blocks(t: Node) -> void:
	var found := BLOCKS.map(func(n: String) -> Carried: return t._holdable("Loose " + n, ROOM))
	t.check("there are six blocks to play with", found.all(func(b) -> bool: return b != null))
	if not found.all(func(b) -> bool: return b != null):
		return
	var red: Carried = found[0]
	t.check("a block is small (%.0f cm) and light (%.2f kg), and wooden" % [red.box.size.x * 100, red.body.mass],
			red.box.size.x > 0.05 and red.box.size.x < 0.07 and red.body.mass < 0.2 and red.kind == Matter.KINDS.wood)
	var blue: Carried = found[2]
	var green: Carried = found[3]
	var tower_top: float = blue.body.global_position.y + blue.box.end.y
	var tower := blue.body.global_position

	# Use the actual collision hand. First reach gently, then sweep through
	# the middle block without gripping anything. Blue has to fall as well.
	var middle: Carried = found[1]
	var centre := middle.body.to_global(middle.box.get_center()) - Hands.KNUCKLES
	var start := centre + Vector3.LEFT * 0.23
	await t._go(t.right, start, 5)
	await t._frames(15)
	await t._go(t.right, centre, 60)
	t.check("a gentle reach leaves the tower standing", middle.body.freeze and blue.body.freeze)
	await t._go(t.right, start, 60)
	await t._go(t.right, centre + Vector3.RIGHT * 0.22, 10)
	await t._frames(72)
	t.check("an empty hand knocks the middle block away and the top falls",
			not t.app.grabber.holding.has(t.right) and middle.body.global_position.distance_to(centre + Hands.KNUCKLES) > 0.06
			and blue.body.global_position.y < tower.y - 0.04)
	for block: Carried in found:
		block.tidy()
	await t._frames(5)

	# Green goes on top of blue.
	var at := green.body.global_transform * green.box.get_center()
	await t._go(t.right, at + Vector3(0, 0.3, 0))
	await t._go(t.right, at)
	await t._grip(t.right, true)
	t.check("a hand takes a block off the floor", green.holder == t.right)
	await t._go(t.right, at + Vector3(0, 0.3, 0), 20)
	var over := Vector3(tower.x, tower_top + green.box.size.y / 2 + 0.01, tower.z)
	await t._go(t.right, over + Vector3(0, 0.15, 0), 30)
	await t._go(t.right, over, 20)
	await t._frames(10)
	await t._grip(t.right, false)
	await t._go(t.right, t.right.global_position + Vector3(0, 0.3, 0.2))
	await t._frames(90)
	var green_bottom: float = green.body.global_position.y + green.box.position.y
	t.check("let go on top of the tower, the block stays on it (its foot %.3f m, the tower's top %.3f m)" % [green_bottom, tower_top],
			absf(green_bottom - tower_top) < 0.01 and green.body.global_basis.y.angle_to(Vector3.UP) < 0.1)
	t.check("the tower is four blocks high, and still stands", absf(blue.body.global_position.y - tower.y) < 0.005)

	# Orange, swung through the tower, knocks it down.
	var orange: Carried = found[4]
	at = orange.body.global_transform * orange.box.get_center()
	await t._go(t.right, at + Vector3(0, 0.3, 0))
	await t._go(t.right, at)
	await t._grip(t.right, true)
	var level := tower.y + 0.03
	var west := Vector3(tower.x - 0.25, level + 0.06, tower.z)
	await t._go(t.right, west + Vector3(0, 0.2, 0), 20)
	await t._go(t.right, west, 15)
	await t._go(t.right, west + Vector3(0.5, 0, 0), 8)   # a quick swipe east through it
	await t._frames(90)
	var fallen: float = green.body.global_position.y
	t.check("swung through the tower, the block knocks it down (the top block from %.2f to %.2f m)" % [over.y, fallen], fallen < over.y - 0.08)
	await t._grip(t.right, false)
	await t._go(t.right, t.right.global_position + Vector3(0, 0.4, 0))


# The pacifier: rubber, small, and it squeaks when taken (squeezed) and when it lands.
func _pacifier(t: Node) -> void:
	var squeaky: Node = t._behaviour("squeaky (pacifier)")
	var dummy: Carried = t._holdable("Loose pacifier", ROOM)
	t.check("the pacifier is a rubber thing that squeaks", squeaky != null and dummy != null and dummy.kind == Matter.KINDS.rubber and squeaky.sound == "pacifier_squeak")
	if squeaky == null or dummy == null:
		return
	t.check("it is pacifier-sized (%.1f cm across its shield, %.1f cm with its ring)" % [dummy.box.size.x * 100, dummy.box.size.z * 100],
			dummy.box.size.x > 0.035 and dummy.box.size.x < 0.06 and dummy.box.size.z < 0.08)
	var before: int = squeaky.squeaks
	var at := dummy.body.global_transform * dummy.box.get_center()
	await t._go(t.left, at + Vector3(0.2, 0.25, 0))
	await t._go(t.left, at)
	await t._grip(t.left, true)
	t.check("squeezed in the hand, it squeaks", dummy.holder == t.left and squeaky.squeaks == before + 1)
	# Lifting Maggie's pacifier to the player's mouth triggers her rhythmic double-suck!
	var mouth_pt: Vector3 = t.app.head.global_transform * squeaky.MOUTH
	await t._carry(t.left, t.left.global_position + (mouth_pt - (dummy.body.global_transform * dummy.box.get_center())), 16)   # your head may be rooms away
	await t._frames(40)
	t.check("brought to the mouth, Maggie's pacifier sucks rhythmically (%d mouth sucks)" % squeaky.mouth_sucks,
			squeaky.mouth_sucks >= 2)
	await t._carry(t.left, at + Vector3(0.6, 0.2, 0), 30)
	before = squeaky.squeaks
	await t._grip(t.left, false)
	await t._frames(90)
	t.check("dropped onto the floor, it squeaks as it lands (%d)" % (squeaky.squeaks - before), squeaky.squeaks > before)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.3, 0))


# The door swings in from its east end: nothing in the room stands where it sweeps.
func _door_clear(t: Node) -> void:
	var door: Door = t._holdable("upstairs hall door", ROOM)
	if door == null:
		t.check("Maggie's room has its door", false)
		return
	var was := door.angle()
	var swept := AABB()
	for step in 11:
		door.set_angle(door.high * step / 10.0)
		var leaf := door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb()
		swept = leaf if step == 0 else swept.merge(leaf)
	door.set_angle(was)
	swept = swept.grow(-0.01)
	var in_way := []
	for mi: MeshInstance3D in _room(t).find_children("*", "MeshInstance3D", true, false):
		var info := House.extras(mi)
		if info.get("kind", "") == "prop" and not String(mi.name).begins_with("upstairs hall") and (mi.global_transform * mi.mesh.get_aabb()).intersects(swept):
			in_way.append(mi.name)
	t.check("nothing stands in the door's swing (%s)" % ", ".join(in_way), in_way.is_empty())


func _tidy(t: Node) -> void:
	t.app.house.tidy()
	await t._frames(5)
	var mobile: Node = t._behaviour("mobile (mobile)")
	var spin: Spin = t._holdable("moving mobile", ROOM)
	if mobile and spin:
		t.check("tidied, the mobile is still and its tune starts again from the top", absf(spin.angle()) < 0.01 and mobile.played == 0)
	var away := BLOCKS.filter(func(n: String) -> bool: return not _home(t, n))
	t.check("tidied, the blocks are back in their places (%s)" % ", ".join(away), away.is_empty())
	var red: Carried = t._holdable("Loose block red", ROOM)
	var yellow: Carried = t._holdable("Loose block yellow", ROOM)
	var blue: Carried = t._holdable("Loose block blue", ROOM)
	if red and yellow and blue:
		var r := red.body.global_position
		var y := yellow.body.global_position
		var b := blue.body.global_position
		t.check("tidied, the tower stands three blocks high again (%.3f, %.3f, %.3f m)" % [r.y - FLOOR, y.y - FLOOR, b.y - FLOOR],
				absf(y.y - r.y - 0.06) < 0.003 and absf(b.y - y.y - 0.06) < 0.003
				and Vector2(y.x - r.x, y.z - r.z).length() < 0.01 and Vector2(b.x - r.x, b.z - r.z).length() < 0.01)
	t.check("tidied, the pacifier is back on the changing table", _home(t, "pacifier"))
	t.check("tidied, the mallet lies by the xylophone again", _home(t, "xylophone mallet"))


# Whether a loose thing is back where the room put it, and lies still there.
func _home(t: Node, n: String) -> bool:
	var thing: Carried = t._holdable("Loose " + n, ROOM)
	return thing != null and _homes.has(n) and thing.body.freeze and thing.body.global_position.distance_to(_homes[n]) < 0.002


func _room(t: Node) -> Node3D:
	return t.app.house.find_child(ROOM, false, false) as Node3D
