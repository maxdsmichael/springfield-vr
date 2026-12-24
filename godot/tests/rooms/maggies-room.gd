# Maggie's room. Exercise the instruments, changing table, pacifier and toy shelf
# with the house hands, then check that Tidy restores the room.
extends RefCounted

const ROOM := "maggies-room"
const Spoken := preload("res://tests/spoken.gd")
const FLOOR := 2.74   # the room's floor, upstairs
const BLOCKS := ["block red", "block yellow", "block blue", "block green", "block orange", "block purple"]
const DRAWER_ITEMS := ["coral teether", "folded bibs", "mint teether", "changing cloths", "", "", "crib sheets"]
const TOYS := ["nursery duck", "bowling pin 1", "bowling pin 2", "bowling pin 3",
	"nursery ball", "play star", "play cylinder", "play cube"]
const SUPPLIES := ["powder bottle", "closed pin south", "closed pin north"]
const LOOSE := BLOCKS + TOYS + SUPPLIES + ["pacifier", "xylophone mallet", "coral teether",
	"folded bibs", "mint teether", "changing cloths", "crib sheets"]

var _homes := {}   # each loose thing's name -> where the room put it, to check "Tidy the room" puts it back


func run(t: Node) -> void:
	for n: String in LOOSE:
		var thing: Carried = t._holdable("Loose " + n, ROOM)
		if thing:
			_homes[n] = thing.body.global_position
	# Check the layout before play and after tidying. The bowling test can roll the ball to the door.
	_door_clear(t)
	await _mobile(t)
	await _lullaby(t)
	await _xylophone(t)
	await _blocks(t)
	await _drawers(t)
	await _supplies(t)
	await _shelf(t)
	await _pacifier(t)
	await t._room_light(ROOM)
	await _tidy(t)
	_door_clear(t)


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


# With episodes somebody sings to the baby after a good long tune, never over it.
func _lullaby(t: Node) -> void:
	var mobile: Node = t._behaviour("mobile (mobile)")
	var spin: Spin = t._holdable("moving mobile", ROOM)
	var voice: Node = mobile.voice
	var still := func() -> bool: return not spin._spinning and spin.holder == null
	spin.spin_at(8.0)
	await Spoken._until(t, still, 20.0)
	t.check("without episodes nobody sings", not voice.talking() and voice.said == 0 and not mobile.is_processing())
	voice.lend([Spoken.LONG, Spoken.CLIP])
	spin.spin_at(2.0)
	await Spoken._until(t, still, 20.0)
	t.check("a short push gets only the music box", not voice.talking())
	spin.spin_at(8.0)
	await t._frames(120)
	t.check("nobody sings while the tune plays", mobile.is_processing() and not voice.talking())
	await Spoken._until(t, still, 20.0)
	var notes: int = mobile.played
	t.check("after a good long tune somebody will, once the last note has rung out", voice.talking() and not voice.player.playing)
	t.check("softly, from over the crib", await Spoken.begins(t, voice, 1) and mobile.played == notes and voice.player.max_db < 0.0
			and voice.player.global_position.distance_to(spin.part.global_position) < 0.6)
	spin.spin_at(2.0)
	t.check("turned again, the music box has its turn", not voice.talking() and mobile.is_processing() and await Spoken.quiet(t, voice))
	spin.spin_at(8.0)
	await Spoken._until(t, still, 20.0)
	t.check("for some time there is only the tune", voice.pause >= 60.0 and not voice.talking())
	voice._quiet_until = 0.0   # that time is over
	spin.spin_at(8.0)
	await Spoken._until(t, still, 20.0)
	t.check("then the next song", await Spoken.begins(t, voice, 2))
	await Spoken.quiet(t, voice)
	voice._quiet_until = 0.0
	spin.spin_at(8.0)
	await Spoken._until(t, still, 20.0)
	await Spoken.begins(t, voice, 1)
	t.app.house.tidy()
	t.check("tidying silences it", not voice.talking() and await Spoken.quiet(t, voice) and voice.number == 0)
	spin.spin_at(8.0)
	await t._frames(180)
	t.app.house.tidy()   # which stops the mobile, after a good turn
	t.check("and a mobile stopped by tidying gets no song", still.call() and not voice.talking())
	voice.lend([])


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


# Take each front at a real knob. The two pulls on a broad front belong to one drawer.
func _drawers(t: Node) -> void:
	var drawers: Array[Slide] = []
	var teether: Carried = t._holdable("Loose coral teether", ROOM)
	for i in DRAWER_ITEMS.size():
		var slide: Slide = t._holdable("changing chest drawer %d" % (i + 1), ROOM)
		t.check("drawer %d is a separate slide" % (i + 1), slide != null)
		if slide == null:
			return
		drawers.append(slide)
	for i in drawers.size():
		var slide := drawers[i]
		var label := String(slide.part.name)
		var front := slide.part.global_position + Vector3.RIGHT * 0.052
		if i >= 3:
			front.z += 0.1565 if i % 2 else -0.1565
		var item: Carried
		if DRAWER_ITEMS[i] != "":
			item = t._holdable("Loose " + DRAWER_ITEMS[i], ROOM)
			t.check(label + " contains " + DRAWER_ITEMS[i], item != null and item.seat == slide)
			t.check(label + " keeps its contents out of reach while shut", item != null and not item.takeable(t.right))
		else:
			t.check(label + " has room to put things away", slide.riders.is_empty())
		await t._go(t.left, front + Vector3.RIGHT * 0.44)
		await t._go(t.left, front)
		await t._grip(t.left, true)
		t.check(label + " takes the hand at its knob", slide.holder == t.left)
		var reach := slide.high + 0.02
		await t._pull(t.left, slide, front, reach)
		t.check(label + " opens fully (%.3f m)" % slide.offset(), absf(slide.offset() - 0.345) < 0.006)
		for other in drawers:
			if other != slide and absf(other.offset()) > 0.003:
				t.check(label + " also moved " + String(other.part.name), false)
		if item:
			var delta: Vector3 = item.body.global_position - _homes[DRAWER_ITEMS[i]]
			t.check(label + " carries its contents", delta.distance_to(Vector3.RIGHT * slide.offset()) < 0.004)
			t.check(label + " exposes its contents when open", item.takeable(t.right))
		if i == 0 and item:
			var ring := item.body.to_global(item.box.get_center())
			await t._go(t.right, ring + Vector3.UP * 0.25)
			await t._go(t.right, ring)
			await t._grip(t.right, true)
			t.check("the hand on the ring cannot drive the drawer into the row below",
					Hands.collision_hand(t.right) in slide.body.get_collision_exceptions())
			await t._go(t.right, ring + Vector3.UP * 0.25, 24)
			t.check("the drawer feels that hand again once clear",
					not Hands.collision_hand(t.right) in slide.body.get_collision_exceptions())
			t.check("the other hand can take the ring out", item.holder == t.right and item.seat == null
					and item.body.to_global(item.box.get_center()).y > ring.y + 0.20)
		if i == 4 and teether:
			# Put the ring from the top row in the empty middle drawer.
			var into := slide.part.global_position + Vector3(-0.14, -0.026, 0)
			var grip: Vector3 = t.right.global_position - teether.body.to_global(teether.box.get_center())
			await t._go(t.right, into + grip + Vector3.UP * 0.34, 36)
			await t._go(t.right, into + grip, 30)
			await t._frames(10)
			await t._grip(t.right, false)
			await t._go(t.right, into + Vector3.UP * 0.32, 24)
			t.check("the empty drawer takes the teether", teether.seat == slide)
		await t._pull(t.left, slide, front + Vector3.RIGHT * reach, -reach)
		await t._grip(t.left, false)
		await t._go(t.left, front + Vector3.RIGHT * 0.44)
		t.check(label + " latches shut at %.4f" % slide.offset(), absf(slide.offset()) < 0.003 and slide.body.freeze)
		if i == 0 and item:
			t.check("shutting the drawer leaves the ring in hand", item.holder == t.right)
			await t._go(t.right, front + Vector3(0.65, 0.35, 0))
		if i == 4 and teether:
			var where := teether.body.to_global(teether.box.get_center())
			t.check("the ring rides in its new drawer when shut", teether.seat == slide
					and slide.holds(where) and where.x < slide.part.global_position.x - 0.06)
			var mint: Carried = t._holdable("Loose mint teether", ROOM)
			t.check("putting the ring away leaves the teether in the drawer above undisturbed",
					mint != null and mint.seat == drawers[2] and _home(t, "mint teether"))


func _supplies(t: Node) -> void:
	for n in SUPPLIES:
		var loose: Carried = t._holdable("Loose " + n, ROOM)
		if not loose:
			t.check(n + " is separate from the changing table", false)
			continue
		var centre := loose.body.to_global(loose.box.get_center())
		var above := centre + Vector3.UP * 0.18
		await t._go(t.left, above)
		await t._go(t.left, centre)
		await t._grip(t.left, true)
		await t._go(t.left, above, 18)
		t.check(n + " lifts clear of the deck", loose.holder == t.left
				and loose.body.to_global(loose.box.get_center()).y > centre.y + 0.15)
		await t._go(t.left, centre, 18)
		await t._grip(t.left, false)
		await t._go(t.left, above)


func _shelf(t: Node) -> void:
	var light: Node = t._behaviour("lamp (star night light)")
	var star: PushButton = t._button("moving star shade", ROOM)
	t.check("the star is a separate night light", light != null and star != null
			and not light.lights_room and not light.on)
	if light != null and star != null:
		await t._press(star)
		t.check("pressing the big star lights all four", light.on and light.glows.size() == 4)
	for toy in TOYS:
		t.check(toy + " is loose on the shelf", _homes.has(toy))
	var ball: Carried = t._holdable("Loose nursery ball", ROOM)
	if ball:
		var at := ball.body.to_global(ball.box.get_center())
		await t._go(t.right, at + Vector3.LEFT * 0.4)
		await t._go(t.right, at)
		await t._grip(t.right, true)
		await t._go(t.right, at + Vector3.LEFT * 0.4, 25)
		t.check("the ball comes out through the open shelf", ball.holder == t.right
				and ball.body.to_global(ball.box.get_center()).x < at.x - 0.35)
		# Roll it along the shelf, just clear of the duck. The pins must be
		# free to move on first contact, like the large ones downstairs.
		var above := at + Vector3(-0.05, 0.29, -0.22)
		await t._go(t.right, above + Vector3.LEFT * 0.35, 25)
		await t._go(t.right, above, 25)
		await t._frames(6)
		await t._grip(t.right, false)
		ball.body.linear_velocity = Vector3.FORWARD * 2.4
		ball.body.angular_velocity = Vector3.LEFT * (2.4 / 0.072)
		await t._frames(85)
		var set_up: Node = t._behaviour("bowling (nursery ball)")
		t.check("a roll can knock the pins down", set_up != null and set_up.pins.size() == 3
				and set_up.pins.any(func(pin: Carried) -> bool: return pin.body.global_basis.y.y < 0.65))
	var duck: Node = t._behaviour("rubber_duck (nursery duck)")
	if duck:
		var at: Vector3 = duck.body.global_position
		await t._go(t.left, at + Vector3.UP * 0.25)
		await t._go(t.left, at)
		await t._grip(t.left, true)
		var before: int = duck.squeaks
		var trigger: Callable = t.app.grabber.trigger
		t.app.grabber.trigger = func(hand: XRController3D) -> bool: return hand == t.left
		await t._frames(4)
		t.check("the duck squeaks when squeezed", duck.squeezed and duck.squeaks == before + 1)
		t.app.grabber.trigger = trigger
		await t._grip(t.left, false)
	else:
		t.check("the duck has its squeeze behaviour", false)


# The pacifier only makes its pair of sounds at the mouth. A drop still has a normal impact.
func _pacifier(t: Node) -> void:
	var squeaky: Node = t._behaviour("squeaky (pacifier)")
	var dummy: Carried = t._holdable("Loose pacifier", ROOM)
	t.check("the pacifier has a rubber body and a mouth cue", squeaky != null and dummy != null and dummy.kind == Matter.KINDS.rubber and squeaky.sound == "pacifier_squeak")
	if squeaky == null or dummy == null:
		return
	t.check("it is pacifier-sized (%.1f cm across its shield, %.1f cm with its ring)" % [dummy.box.size.x * 100, dummy.box.size.z * 100],
			dummy.box.size.x > 0.035 and dummy.box.size.x < 0.06 and dummy.box.size.z < 0.08)
	var heard: Array[String] = []
	var listen := func(node: Node):
		if node is AudioStreamPlayer3D and node.stream:
			heard.append(node.stream.resource_path.get_file().get_basename())
	t.get_tree().node_added.connect(listen)
	var before: int = squeaky.squeaks
	var at := dummy.body.global_transform * dummy.box.get_center()
	await t._go(t.left, at + Vector3(0.2, 0.25, 0))
	await t._go(t.left, at)
	await t._grip(t.left, true)
	t.check("the hand takes the pacifier without a squeak", dummy.holder == t.left
			and squeaky.squeaks == before and not squeaky._player.playing and not heard.has(squeaky.sound))
	dummy.hit.emit(t.right, at, 2.5)
	t.check("a knock cannot trigger the mouth sound", squeaky.squeaks == before and not heard.has(squeaky.sound))
	var mouth_pt: Vector3 = t.app.head.global_transform * squeaky.MOUTH
	await t._carry(t.left, t.left.global_position + (mouth_pt - (dummy.body.global_transform * dummy.box.get_center())), 16)   # your head may be rooms away
	await t._frames(40)
	t.check("brought to the mouth, Maggie's pacifier pulses twice (%d)" % squeaky.mouth_sucks,
			squeaky.mouth_sucks == 2)
	if squeaky.pairs.is_empty():
		t.check("without clips the two soft squeaks still work", squeaky.pairs_played == 0 and squeaky.squeaks == before + 2)
	else:
		t.check("one whole local pair plays at normal pitch, without squeaks", squeaky.pairs_played == 1
				and squeaky.squeaks == before and squeaky._player.pitch_scale == 1.0)
	await t._frames(35)
	t.check("the next pair starts after a pause", squeaky.pairs.is_empty() or squeaky.pairs_played == 2)
	await t._carry(t.left, at + Vector3(0.6, 0.2, 0), 30)
	var count: int = squeaky.mouth_sucks
	await t._frames(45)
	t.check("moving away stops the sound and cancels any pending tap", not squeaky._player.playing
			and squeaky.mouth_sucks == count and not squeaky._near)
	# Lean back in so the real drop starts in the nursery, halfway through a pair.
	var head: XRCamera3D = t.app.head
	var saved := head.global_transform
	head.global_position += dummy.body.global_transform * dummy.box.get_center() - head.global_transform * squeaky.MOUTH
	# Release on the first pulse. Clip timings differ and a slow render frame
	# can outlast a short sound in a headless run.
	for step in 18:
		await t.get_tree().physics_frame
		if squeaky.mouth_sucks > count:
			break
	t.check("the first beat is playing before release", squeaky._player.playing and squeaky.mouth_sucks == count + 1)
	before = squeaky.squeaks
	heard.clear()
	var dropped := Engine.get_physics_frames()
	await t._grip(t.left, false)
	head.global_transform = saved
	t.check("letting go stops the pair immediately", not squeaky._player.playing and not squeaky._near)
	await t._frames(90)
	t.get_tree().node_added.disconnect(listen)
	t.check("at rest the pacifier is silent and idle", not squeaky.is_physics_processing()
			and not squeaky._player.playing and squeaky.mouth_sucks == count + 1)
	t.check("the dropped pacifier makes contact without a toy squeak", dummy.holder == null
			and not dummy._hits.is_empty() and dummy._hits[-1].step >= dropped and squeaky.squeaks == before and not heard.has(squeaky.sound))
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
		# The visible leaf follows through RemoteTransform3D on the next frame.
		var leaf := door.body.global_transform * (door.part as MeshInstance3D).mesh.get_aabb()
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
	var light: Node = t._behaviour("lamp (star night light)")
	t.check("tidied, the night light is off", light != null and not light.on)
	# The pins must remain dynamic for the first roll. Give the physics engine
	# time to settle them onto the shelf and put them to sleep.
	await t._frames(90)
	var missing := LOOSE.filter(func(n: String) -> bool: return not _home(t, n))
	t.check("tidied, toys and changing supplies are home (%s)" % ", ".join(missing), missing.is_empty())
	for i in DRAWER_ITEMS.size():
		var drawer: Slide = t._holdable("changing chest drawer %d" % (i + 1), ROOM)
		var count := 0
		if drawer:
			for item in drawer.riders:
				if item.seat == drawer:
					count += 1
		t.check("tidied, drawer %d is shut and stocked" % (i + 1), drawer != null
				and absf(drawer.offset()) < 0.003 and count == (0 if DRAWER_ITEMS[i] == "" else 1))


# Whether a loose thing is back where the room put it, and lies still there.
func _home(t: Node, n: String) -> bool:
	var thing: Carried = t._holdable("Loose " + n, ROOM)
	if not thing or not _homes.has(n) or thing.body.global_position.distance_to(_homes[n]) >= 0.002:
		return false
	if n.begins_with("bowling pin "):
		return thing.body.sleeping and thing.body.global_basis.y.y > 0.99
	return thing.body.freeze


func _room(t: Node) -> Node3D:
	return t.app.house.find_child(ROOM, false, false) as Node3D
