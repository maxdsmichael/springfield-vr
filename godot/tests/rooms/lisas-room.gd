# Lisa's room's own test, run by tests/test_house.gd (see README.md here): its door, the books that slide
# out of the top shelf and the ones that come out of the bottom shelf and go back, the globe, the chest's
# drawers, the bedside lamp's pull chain and the saxophone, which plays at the mouth while the trigger is
# pulled; then "Tidy the room" puts it all back.
extends RefCounted

const ROOM := "lisas-room"

var heard: Array[String] = []   # the sounds played, by name, newest last
var _listen: Callable


func run(t: Node) -> void:
	_listen = func(node: Node):
		if node is AudioStreamPlayer3D and node.stream:
			heard.append(node.stream.resource_path.get_file().get_basename())
	t.get_tree().node_added.connect(_listen)
	await _door(t)
	await _sliding_book(t)
	await _loose_book(t)
	await _globe(t)
	await _chest(t)
	await _lamp(t)
	var sw: Node = null
	for b: Node in t.app.house.behaviours:
		var sp: String = b.get_script().resource_path
		if sp.ends_with("/light_switch.gd") and b.has_meta("room") and b.get_meta("room").name == ROOM:
			sw = b
			break
	t.check("Lisa's room has a working wall light switch beside her door", sw != null and sw.on)
	if sw != null:
		sw.flip()
		t.check("flipping Lisa's light switch darkens her room", not sw.on)
		sw.flip()
		t.check("flipping it back lights Lisa's room again", sw.on)
	await _saxophone(t)
	await _tidy(t)
	t.get_tree().node_added.disconnect(_listen)


# How many times that sound has played since `since` sounds were heard.
func _played(sound: String, since: int) -> int:
	return heard.slice(since).count(sound)


# A point in the room's own frame (metres from its south-west corner, x east, y north, z up), in the house.
func _at(x: float, y: float, z: float) -> Vector3:
	return Vector3(3.44 + x, 2.74 + z, -(0.6 + y))


func _box(part: Node3D) -> AABB:
	return part.global_transform * (part as MeshInstance3D).mesh.get_aabb()


# The door from the upstairs hall swings in, all the way to its 100 degrees, clear of the furniture.
func _door(t: Node) -> void:
	var door: Door = t._holdable("upstairs hall door", ROOM)
	t.check("Lisa's room has its door from the hall, with two knobs", door != null and door.knobs.size() == 2)
	if door == null:
		return
	var inside: Node3D = door.knobs[0] if door.knobs[0].global_position.z < door.knobs[1].global_position.z else door.knobs[1]   # north is -z
	var at: Vector3 = inside.global_position
	await t._go(t.left, at + Vector3(0, 0.1, -0.3))
	await t._go(t.left, at)
	await t._grip(t.left, true)
	t.check("a hand takes Lisa's door by its knob", door.holder == t.left)
	await t._swing(t.left, door, at, 98)
	await t._grip(t.left, false)
	await t._frames(20)
	t.check("it swings into the room to its stop (%.0f degrees)" % rad_to_deg(door.angle()), rad_to_deg(door.angle()) > 90)
	await t._go(t.left, t.left.global_position + Vector3(-0.3, 0.3, 0))
	door.set_angle(0.0)


# A book on the top shelf comes out by its spine, and pushed back nearly home it closes itself.
func _sliding_book(t: Node) -> void:
	var book: Slide = t._holdable("moving book 4", ROOM)
	var count := 0
	for i in 8:
		if t._holdable("moving book %d" % (i + 1), ROOM) is Slide:
			count += 1
	t.check("the bookcase's top shelf has eight books that slide (%d)" % count, count == 8)
	if book == null:
		return
	var box := _box(book.part)
	var spine := Vector3(box.end.x - 0.01, box.get_center().y, box.get_center().z)   # the books face east, into the room
	var since := heard.size()
	await t._go(t.left, spine + Vector3(0.3, 0, 0))
	await t._go(t.left, spine)
	await t._grip(t.left, true)
	t.check("a hand takes a book by its spine", book.holder == t.left)
	await t._pull(t.left, book, spine, 0.13)
	await t._grip(t.left, false)
	await t._frames(20)
	t.check("the book slides out of the shelf (%.2f m)" % book.offset(), book.offset() > 0.1)
	t.check("with a papery scrape", _played("lisa_book_slide", since) == 1)
	var out := spine + book._axis * book.offset()
	await t._go(t.left, out + Vector3(0.1, 0.1, 0))
	await t._go(t.left, out)
	await t._grip(t.left, true)
	await t._pull(t.left, book, out, -(book.offset() - 0.01))
	await t._grip(t.left, false)
	await t._frames(40)
	t.check("pushed back, it goes home (%.3f m)" % book.offset(), book.offset() < 0.003)
	await t._go(t.left, t.left.global_position + Vector3(0.3, 0.2, 0))


# A book on the bottom shelf comes right out; let go near its gap, it goes back in.
func _loose_book(t: Node) -> void:
	var book: Carried = t._holdable("Loose loose book 3", ROOM)
	t.check("the bottom shelf has books that come out", book != null and t._holdable("Loose loose book 7", ROOM) != null)
	if book == null:
		return
	var home: Transform3D = book.body.global_transform
	var at: Vector3 = book.body.global_transform * book.box.get_center()
	var since := heard.size()
	await t._go(t.right, at + Vector3(0.3, 0.05, 0))
	await t._go(t.right, at)
	await t._grip(t.right, true)
	t.check("a hand takes a book from the bottom shelf", book.holder == t.right)
	await t._go(t.right, at + Vector3(0.3, 0, 0), 30)    # out of the shelf
	await t._go(t.right, at + Vector3(0.3, 0.6, 0), 30)  # and up to look at
	t.check("it comes out of the shelf (%.2f m)" % book.body.global_position.distance_to(home.origin), book.body.global_position.distance_to(home.origin) > 0.4)
	t.check("drawn out with a papery scrape", _played("lisa_book_slide", since) == 1)
	var back := [false]
	var on_back := func(): back[0] = true
	book.put_back.connect(on_back)
	await t._go(t.right, at + Vector3(0.3, 0, 0), 30)
	await t._go(t.right, at + Vector3(0.02, 0, 0), 30)   # nearly into its gap
	await t._grip(t.right, false)
	await t._frames(10)
	book.put_back.disconnect(on_back)
	t.check("let go at its gap, it goes back in", back[0] and book.body.global_position.distance_to(home.origin) < 0.01)
	t.check("with a soft knock", _played("lisa_book_shelve", since) == 1)
	await t._go(t.right, t.right.global_position + Vector3(0.3, 0.2, 0))


# The globe on the top shelf turns with the hand, ticking, and spins on.
func _globe(t: Node) -> void:
	var globe: Spin = t._holdable("moving globe", ROOM)
	t.check("the bookcase has a globe that spins", globe != null)
	if globe == null:
		return
	var box := _box(globe.part)
	var side := Vector3(box.end.x - 0.01, box.get_center().y, box.get_center().z)
	var since := heard.size()
	await t._go(t.left, side + Vector3(0.3, 0, 0))
	await t._go(t.left, side)
	await t._grip(t.left, true)
	t.check("a hand takes the globe", globe.holder == t.left)
	await t._swing(t.left, globe, side, 150)
	await t._grip(t.left, false)
	t.check("it turns with the hand (%.0f degrees)" % rad_to_deg(absf(globe.angle())), absf(globe.angle()) > deg_to_rad(90))
	t.check("ticking as it goes (%d ticks)" % _played("lisa_globe_tick", since), _played("lisa_globe_tick", since) >= 2)
	await t._go(t.left, t.left.global_position + Vector3(0.3, 0.2, 0))


# The chest of drawers under the window: its drawers pull out.
func _chest(t: Node) -> void:
	var drawer: Slide = t._holdable("chest drawer 1", ROOM)
	t.check("the chest has three drawers", drawer != null and t._holdable("chest drawer 3", ROOM) != null)
	if drawer == null:
		return
	var front: Vector3 = _box(drawer.part).get_center()
	front.z = _box(drawer.part).end.z - 0.01   # it faces south, which is +z
	await t._go(t.left, front + Vector3(0, 0, 0.3))
	await t._go(t.left, front)
	await t._grip(t.left, true)
	t.check("a hand takes the chest's top drawer", drawer.holder == t.left)
	await t._pull(t.left, drawer, front, 0.2)
	await t._grip(t.left, false)
	await t._frames(20)
	t.check("the drawer slides out (%.2f m)" % drawer.offset(), drawer.offset() > 0.15)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.3, 0.3))


# The bedside lamp's pull chain switches it on and off.
func _lamp(t: Node) -> void:
	var lamp: Node = t._behaviour("lamp (bedside lamp)")
	var chain: PushButton = t._button("moving pull chain", ROOM)
	t.check("the bedside lamp has a pull chain", lamp != null and chain != null)
	if lamp == null or chain == null:
		return
	t.check("it starts off", not lamp.on)
	await t._press(chain)
	await t._frames(5)
	t.check("a pull on the chain switches it on", lamp.on)
	await t._press(chain)
	await t._frames(5)
	t.check("and another switches it off", not lamp.on)


# The saxophone: carried to the mouth, it plays while the trigger is pulled, and stops when it isn't,
# or when it leaves the mouth.
func _saxophone(t: Node) -> void:
	var sax: Carried = t._holdable("Loose saxophone", ROOM)
	var player: Node = t._behaviour("saxophone")
	t.check("Lisa's saxophone is there to pick up, with its behaviour", sax != null and player != null)
	if sax == null or player == null:
		return
	var where := _at(0.73, 1.5, 0.0)   # its place on its stand
	t.check("its mouthpiece is where the behaviour thinks (%.3f m off)" % player.mouthpiece().distance_to(where + Vector3(0, 0.75, 0.155)),
			player.mouthpiece().distance_to(where + Vector3(0, 0.75, 0.155)) < 0.01)
	var pulled := {}
	var real_trigger: Callable = t.app.grabber.trigger
	t.app.grabber.trigger = func(c: XRController3D) -> bool: return pulled.get(c, false)
	var head: Node3D = t.app.head
	t.app.player.spawn(_at(1.5, 1.3, 0.0), PI / 2)   # standing by the music stand, facing west
	await t._frames(20)
	print("LISA head at %s, floor %s" % [head.global_position, _at(1.5, 1.3, 0.0)])

	var at: Vector3 = sax.body.global_transform * sax.box.get_center()
	await t._go(t.right, at + Vector3(0.3, 0.1, 0))
	await t._go(t.right, at)
	await t._grip(t.right, true)
	t.check("a hand takes the saxophone", sax.holder == t.right)
	var since := heard.size()
	pulled[t.right] = true
	await t._go(t.right, at + Vector3(0.3, 0.3, 0), 20)
	await t._frames(10)
	t.check("away from the mouth, the trigger plays nothing", player.notes_played == 0 and _played("sax_note", since) == 0)
	pulled[t.right] = false
	for i in 3:   # the hand goes where the mouthpiece meets the mouth; the saxophone follows it there
		await t._go(t.right, t.right.global_position + (head.global_transform * player.MOUTH - player.mouthpiece()), 25)
		await t._frames(10)
	t.check("lifted to the mouth (%.2f m off)" % player.mouthpiece().distance_to(head.global_transform * player.MOUTH), player.at_mouth())
	await t._frames(10)
	t.check("at the mouth without the trigger, it is silent", player.notes_played == 0)
	pulled[t.right] = true
	await t._frames(6)
	t.check("pulling the trigger at the mouth plays a note", player.notes_played == 1 and _played("sax_note", since) == 1)
	await t._frames(70)
	t.check("kept pulled, it goes on to the next notes of its line (%d notes)" % player.notes_played, player.notes_played >= 2)
	pulled[t.right] = false
	await t._frames(3)
	t.check("letting go of the trigger stops the note", player.playing == null)
	var before: int = player.notes_played
	pulled[t.right] = true
	await t._frames(3)
	t.check("a new pull plays again", player.notes_played == before + 1)
	pulled[t.right] = false
	await t._frames(10)
	await _solos(t, player, pulled)
	await t._go(t.right, t.right.global_position + Vector3(0.3, -0.4, 0), 20)
	pulled[t.right] = true
	before = player.notes_played
	await t._frames(20)
	t.check("taken from the mouth, it is silent again", player.notes_played == before)
	pulled[t.right] = false
	await t._grip(t.right, false)
	await t._frames(30)
	t.app.grabber.trigger = real_trigger
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
	await t._frames(5)


# With solos cut from your own episodes, each blow plays the next one, faded in and out, never two at once.
# The test has none of the show's audio: two plain tones made here stand in for them. Held at the mouth.
func _solos(t: Node, player: Node, pulled: Dictionary) -> void:
	var first := _tone(440.0, 1.0)
	var second := _tone(660.0, 1.0)
	player.solos.assign([first, second])
	var notes: int = player.notes_played
	pulled[t.right] = true
	await t._frames(2)
	t.check("with solos, a blow plays the first, from the bell", player.solo != null and player.solo.playing
			and player.solo.stream == first and player.solo.global_position.distance_to(player.prop.global_transform * player.BELL) < 0.001)
	t.check("faded in, not started at full", player.solo.volume_linear < player.SOLO_LOUD)
	await t._frames(13)
	t.check("up to its level within a few frames (%.2f)" % player.solo.volume_linear, is_equal_approx(player.solo.volume_linear, player.SOLO_LOUD))
	t.check("and not the blues line", player.notes_played == notes)
	pulled[t.right] = false
	await t._frames(3)
	t.check("letting go fades it out", player.solo.playing and player.solo.volume_linear < player.SOLO_LOUD)
	await t._frames(40)
	t.check("then it stops", not player.solo.playing)
	pulled[t.right] = true
	await t._frames(3)
	t.check("a new blow plays the next solo", player.solo.playing and player.solo.stream == second)
	pulled[t.right] = false
	await t._frames(2)
	pulled[t.right] = true
	await t._frames(1)
	t.check("blown again while it fades, it is still the one solo, hurried out", player.solo.stream == second and player.solos_played == 2)
	await t._frames(12)
	t.check("then the next begins (the first again: they go round)", player.solo.playing and player.solo.stream == first and player.solos_played == 3)
	await t._frames(80)
	t.check("kept blowing, the solo fades at its end and stops, with nothing after it", not player.solo.playing and player.solos_played == 3)
	pulled[t.right] = false
	await t._frames(3)
	player.solos.clear()   # back to no solos: the blues line again
	pulled[t.right] = true
	await t._frames(3)
	t.check("without solos, a blow plays the blues line again", player.notes_played == notes + 1)
	pulled[t.right] = false
	await t._frames(10)


# A plain sine tone, as a 16-bit mono recording made in memory.
func _tone(hz: float, seconds: float) -> AudioStreamWAV:
	var rate := 22050
	var data := PackedByteArray()
	data.resize(int(rate * seconds) * 2)
	for i in data.size() / 2:
		data.encode_s16(i * 2, int(12000.0 * sin(TAU * hz * i / rate)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav


# Tidy the room: the books, the globe, the drawer, the lamp and the saxophone go back.
func _tidy(t: Node) -> void:
	var slide: Slide = t._holdable("moving book 2", ROOM)
	var book: Carried = t._holdable("Loose loose book 5", ROOM)
	var globe: Spin = t._holdable("moving globe", ROOM)
	var drawer: Slide = t._holdable("chest drawer 2", ROOM)
	var sax: Carried = t._holdable("Loose saxophone", ROOM)
	var lamp: Node = t._behaviour("lamp (bedside lamp)")
	var door: Door = t._holdable("upstairs hall door", ROOM)
	if slide == null or book == null or globe == null or drawer == null or sax == null or lamp == null or door == null:
		t.check("Lisa's room has everything to tidy", false)
		return
	t.app.house.tidy()   # the saxophone was dropped where it was played
	await t._frames(5)
	var book_home: Vector3 = book.body.global_position
	var sax_home: Vector3 = sax.body.global_position
	slide.set_offset(0.12)
	drawer.set_offset(0.2)
	globe.spin_at(6.0)
	door.set_angle(deg_to_rad(70))
	await t._press(t._button("moving pull chain", ROOM))
	for thing: Carried in [book, sax]:   # carried off and dropped on the floor
		var at: Vector3 = thing.body.global_transform * thing.box.get_center()
		await t._go(t.right, at)
		await t._grip(t.right, true)
		await t._go(t.right, _at(1.6, 1.7, 0.5), 30)
		await t._grip(t.right, false)
		await t._go(t.right, t.right.global_position + Vector3(0, 0.4, 0))
	await t._frames(40)
	t.check("before tidying: a book out, a drawer open, the globe turning, the lamp on, a book and the saxophone on the floor",
			slide.offset() > 0.05 and drawer.offset() > 0.1 and absf(globe.speed()) > 0.1 and lamp.on
			and book.body.global_position.distance_to(book_home) > 0.3 and sax.body.global_position.distance_to(sax_home) > 0.3)
	t.app.house.tidy()
	await t._frames(40)
	t.check("tidied, the book is back in the shelf and the drawer shut", slide.offset() < 0.003 and drawer.offset() < 0.003)
	t.check("the globe is still", absf(globe.speed()) < 0.01 and absf(globe.angle()) < 0.01)
	t.check("the lamp is off", not lamp.on)
	t.check("the loose book is back in its gap (%.3f m off)" % book.body.global_position.distance_to(book_home), book.body.global_position.distance_to(book_home) < 0.01)
	t.check("the saxophone is back on its stand (%.3f m off)" % sax.body.global_position.distance_to(sax_home), sax.body.global_position.distance_to(sax_home) < 0.01)
	t.check("the door is shut", absf(door.angle()) < 0.01)
