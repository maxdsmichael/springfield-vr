# The dining room's own test, run by tests/test_house.gd (see README.md here): a chair pulled out, the
# hutch's glass doors, a plate and a glass carried and thrown, the drawer and a cupboard door below, the
# carafe taken by its neck, a candlestick carried by its body and by its candle, the chandelier knocked
# by a hand, by a candlestick in the hand and by a thrown one, and the dimmer turned down step by step and back up.
extends RefCounted

const ROOM := "dining-room"


func run(t: Node) -> void:
	await _high_chair(t)
	await _tea(t)
	await _sideboard(t)
	for chair in ["dining chair west south", "dining chair west north", "dining chair east south", "dining chair east north", "dining chair north", "dining chair south"]:
		await t._movable_chair(chair, ROOM, 5.0, 7.0)   # a wooden dining chair: 5 to 7 kg
	await _chair(t)
	await _hutch(t)
	await _candlestick(t)
	await _chandelier(t)
	await _dimmer(t)
	await _tidy(t)


func _high_chair(t: Node) -> void:
	var bowl: Carried = t._holdable("Loose rack bowl", ROOM)
	t.check("the serving bowl still has a hollow centre", bowl and bowl.body.find_children("*", "CollisionShape3D", false, false).size() > 1)
	var chair: Carried = t._holdable("Loose high chair", ROOM)
	var ring: Carried = t._holdable("Loose teething ring", ROOM)
	t.check("the ring sits on the high chair tray", chair and ring and ring.seat == chair)
	if not (chair and ring):
		return
	var at := ring.body.global_transform * ring.box.get_center()
	await t._go(t.right, at + Vector3.UP * 0.24)
	await t._go(t.right, at)
	await t._grip(t.right, true)
	await t._go(t.right, at + Vector3.UP * 0.16)
	t.check("the ring lifts off without moving the chair", ring.holder == t.right and ring.seat == null and chair.holder == null)
	await t._grip(t.right, false)
	await t._go(t.right, at + Vector3.UP * 0.38)
	t.app.house.tidy()
	await t._frames(8)
	t.check("tidying puts the ring back on the tray", ring.seat == chair)


func _tea(t: Node) -> void:
	for place in ["south", "west south", "west north", "north", "east north", "east south"]:
		for item in ["dessert plate", "dessert spoon", "napkin"]:
			var name := "%s %s" % [item, place]
			t.check("the table has a loose " + name, t._holdable("Loose " + name, ROOM) is Carried)

	var tray: Carried = t._holdable("Loose tea tray", ROOM)
	var cup: Carried = t._holdable("Loose tea cup south", ROOM)
	var second: Carried = t._holdable("Loose tea cup north", ROOM)
	var pot: Carried = t._holdable("Loose teapot", ROOM)
	t.check("the tea service is complete", tray and cup and second and pot)
	if not (tray and cup and second and pot):
		return
	var start := cup.body.global_position
	var rim := tray.body.global_transform * (tray.box.get_center() + Vector3(-0.12, 0, 0))
	await t._go(t.left, rim + Vector3.UP * 0.25)
	await t._go(t.left, rim)
	await t._grip(t.left, true)
	t.check("a hand takes the rim of the tray", tray.holder == t.left)
	await t._go(t.left, rim + Vector3(-0.09, 0.22, 0), 30)
	await t._frames(8)
	t.check("the cups and pot ride on the raised tray", cup.seat == tray and second.seat == tray and pot.seat == tray and cup.body.global_position.y > start.y + 0.15)

	var at := cup.body.global_transform * cup.box.get_center()
	await t._go(t.right, at + Vector3.UP * 0.2)
	await t._go(t.right, at)
	await t._grip(t.right, true)
	await t._go(t.right, at + Vector3.UP * 0.16)
	t.check("the other hand takes just one cup", cup.holder == t.right and cup.seat == null and pot.seat == tray and second.seat == tray)
	await t._go(t.right, at)
	await t._grip(t.right, false)
	await t._frames(8)
	t.check("the cup goes back on the tray where it is now", cup.seat == tray and cup.body.global_position.y > start.y + 0.15)
	await t._go(t.right, at + Vector3.UP * 0.3)
	await t._go(t.left, rim, 30)
	await t._grip(t.left, false)
	await t._go(t.left, rim + Vector3.UP * 0.25)
	t.app.house.tidy()
	await t._frames(8)
	t.check("tidying puts the service back together", cup.seat == tray and cup.body.global_position.distance_to(start) < 0.01)


func _sideboard(t: Node) -> void:
	var drawer: Slide = t._holdable("buffet drawer 1", ROOM)
	var linen: Carried = t._holdable("Loose buffet spare napkins south", ROOM)
	t.check("the sideboard has a drawer with spare napkins", drawer and linen)
	if drawer and linen:
		var start := linen.body.global_position
		var box: AABB = drawer.part.global_transform * (drawer.part as MeshInstance3D).mesh.get_aabb()
		var front := Vector3(box.position.x + 0.01, box.get_center().y, box.get_center().z)
		await t._go(t.left, front + Vector3.LEFT * 0.22)
		await t._go(t.left, front)
		await t._grip(t.left, true)
		await t._pull(t.left, drawer, front, 0.16)
		await t._grip(t.left, false)
		await t._frames(10)
		t.check("the napkins come out with the drawer", drawer.offset() > 0.1 and linen.body.global_position.x < start.x - 0.1)
		await t._go(t.left, front + Vector3.LEFT * 0.3)

	var lamp: Node = t._behaviour("lamp (art light)", ROOM)
	var chain: PushButton = t._button("moving art pull chain", ROOM)
	t.check("the picture light has its own chain", lamp and chain and chain.by_grab)
	if lamp and chain:
		await t._press(chain)
		t.check("pulling the chain lights the picture", lamp.on and not lamp.lights_room)
	t.app.house.tidy()
	await t._frames(8)


# A chair, taken by its seat and pulled back from the table, comes out with the hand and stays on the floor.
func _chair(t: Node) -> void:
	var chair: Carried = t._holdable("Loose dining chair west south", ROOM)
	t.check("the dining room has its chairs", chair != null)
	if chair == null:
		return
	var seat: Vector3 = chair.body.global_transform * chair.box.get_center()
	await t._go(t.left, seat + Vector3(-0.3, 0.5, 0))
	await t._go(t.left, seat)
	await t._grip(t.left, true)
	t.check("a hand takes a dining chair", chair.holder == t.left)
	await t._go(t.left, seat + Vector3(-0.3, 0.02, 0), 40)   # back from the table, westward, barely lifted
	await t._grip(t.left, false)
	await t._frames(90)
	var now: Vector3 = chair.body.global_transform * chair.box.get_center()
	t.check("pulled out, the chair comes away from the table (%.2f m)" % (seat.x - now.x), seat.x - now.x > 0.2)
	t.check("and stands on the floor (its middle is %.2f m up, was %.2f)" % [now.y, seat.y], absf(now.y - seat.y) < 0.08)
	await t._go(t.left, now + Vector3(-0.2, 0.8, 0))


# The hutch: a glass door swings open; a plate comes out in the hand and breaks when thrown down hard;
# a glass is carried out whole, then thrown down and breaks. Below, the drawer slides and a cupboard door swings.
func _hutch(t: Node) -> void:
	t.check("the hutch has its sounds", t._behaviour("hutch (hutch)") != null)
	await t._glass_doors(ROOM, "hutch", Vector3.BACK)
	var door: Hinge = t._holdable("moving hutch door west", ROOM)
	t.check("the hutch has a glass door on a hinge", door != null)
	if door == null:
		return
	var box: AABB = door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb()
	var edge := Vector3(box.end.x - 0.04, box.get_center().y, box.end.z)   # the free edge, by the knob, on the front
	await t._go(t.left, edge + Vector3(0, 0, 0.3))
	await t._go(t.left, edge)
	await t._grip(t.left, true)
	t.check("a hand takes the hutch's glass door", door.holder == t.left)
	await t._swing(t.left, door, edge, 95)
	await t._grip(t.left, false)
	await t._frames(30)
	t.check("the glass door swings open and stays (%.0f degrees)" % rad_to_deg(door.angle()), absf(rad_to_deg(door.angle()) - 95) < 10)
	var whole := ["Loose hutch glass 1", "Loose hutch glass 2"].all(func(n): return t._holdable(n, ROOM) and not t._holdable(n, ROOM).broken)
	t.check("the glasses just behind it stay whole as it opens", whole)
	await t._go(t.left, t.left.global_position + Vector3(0, 0, 0.4))

	var plate: Carried = t._holdable("Loose hutch plate west", ROOM)
	t.check("the hutch has plates", plate != null)
	if plate:
		var at: Vector3 = plate.body.global_transform * plate.box.get_center()
		await t._go(t.right, at + Vector3(0, 0, 0.45))
		await t._go(t.right, at)
		await t._grip(t.right, true)
		t.check("a hand takes a plate from the hutch", plate.holder == t.right)
		await t._go(t.right, at + Vector3(0, 0, 0.6), 30)   # straight out through the open door, clear of the glasses below
		await t._go(t.right, at + Vector3(0, -0.2, 0.6), 15)
		var out: Vector3 = plate.body.global_transform * plate.box.get_center()
		t.check("the plate comes out of the hutch in the hand (%.2f m out)" % (out.z - at.z), out.z - at.z > 0.4 and not plate.broken)
		await t._go(t.right, out + Vector3(0, 0.5, 0), 20)   # raised,
		await _throw(t, t.right, out + Vector3(0, -0.9, 0.4))   # and flung down at the floor
		await t._frames(60)
		t.check("thrown down hard, the plate breaks", plate.broken)
		await t._go(t.right, Vector3(out.x, 1.5, out.z + 0.5))

	var glass: Carried = t._holdable("Loose hutch glass 1", ROOM)
	t.check("the hutch has glasses", glass != null)
	if glass:
		var at: Vector3 = glass.body.global_transform * glass.box.get_center()
		await t._go(t.right, at + Vector3(0, 0, 0.45))
		await t._go(t.right, at)
		await t._grip(t.right, true)
		t.check("a hand takes a glass from the hutch", glass.holder == t.right)
		await t._go(t.right, at + Vector3(0, 0.02, 0.5), 40)
		await t._go(t.right, at + Vector3(0, -0.3, 0.5), 30)
		await t._grip(t.right, false)
		await t._frames(30)
		var now: Vector3 = glass.body.global_transform * glass.box.get_center()
		t.check("carried out and let go gently, the glass is whole (%.2f m out)" % (now.z - at.z), now.z - at.z > 0.3 and not glass.broken)
		await t._go(t.right, Vector3(now.x, 1.5, now.z + 0.5))
		# Taken up again where it came to rest and flung at the floor, it breaks too.
		now = glass.body.global_transform * glass.box.get_center()
		await t._go(t.right, now + Vector3(0, 0.4, 0))
		await t._go(t.right, now)
		await t._grip(t.right, true)
		t.check("a hand takes the glass up again (it lay %.2f m up)" % now.y, glass.holder == t.right)
		await t._go(t.right, Vector3(now.x, 1.4, now.z + 0.3), 30)
		await _throw(t, t.right, Vector3(now.x, -0.3, now.z + 0.6))
		await t._frames(60)
		t.check("thrown down hard, the glass breaks", glass.broken)
		await t._go(t.right, Vector3(now.x, 1.5, now.z + 0.8))

	var drawer: Slide = t._holdable("hutch base drawer 1", ROOM)
	t.check("the hutch has a drawer", drawer != null)
	if drawer:
		var front: Vector3 = drawer.part.global_transform * (drawer.part as MeshInstance3D).mesh.get_aabb().get_center()
		front.z = (drawer.part.global_transform * (drawer.part as MeshInstance3D).mesh.get_aabb()).end.z - 0.01
		await t._go(t.left, front + Vector3(0, 0, 0.3))
		await t._go(t.left, front)
		await t._grip(t.left, true)
		t.check("a hand takes the hutch's drawer", drawer.holder == t.left)
		await t._pull(t.left, drawer, front, 0.2)
		await t._grip(t.left, false)
		await t._frames(20)
		t.check("the drawer slides out (%.2f m)" % drawer.offset(), drawer.offset() > 0.15)
		await t._go(t.left, t.left.global_position + Vector3(0, 0.3, 0.3))

	var cupboard: Hinge = t._holdable("hutch base door 1", ROOM)
	t.check("the hutch has cupboard doors below", cupboard != null)
	if cupboard:
		var cbox: AABB = cupboard.part.global_transform * (cupboard.part as MeshInstance3D).mesh.get_aabb()
		var hinge_x: float = cupboard.get("_pivot").x
		var far_x := cbox.position.x + 0.04 if absf(cbox.end.x - hinge_x) < absf(cbox.position.x - hinge_x) else cbox.end.x - 0.04
		var handle := Vector3(far_x, cbox.get_center().y, cbox.end.z)
		await t._go(t.left, handle + Vector3(0, 0, 0.3))
		await t._go(t.left, handle)
		await t._grip(t.left, true)
		t.check("a hand takes a cupboard door of the hutch", cupboard.holder == t.left)
		await t._swing(t.left, cupboard, handle, 80)
		await t._grip(t.left, false)
		await t._frames(20)
		t.check("the cupboard door swings open (%.0f degrees)" % rad_to_deg(cupboard.angle()), rad_to_deg(cupboard.angle()) > 60)
		await t._go(t.left, t.left.global_position + Vector3(0, 0.3, 0.4))

	# The east glass door, opened as far as it goes, stops short of the east wall. Shut, its edge is
	# 0.16 m from the wall (at x 3.04 of 3.2), so wide open it may reach no more than that further east.
	var east: Hinge = t._holdable("moving hutch door east", ROOM)
	t.check("the hutch has an east glass door", east != null)
	if east:
		var shut_x: float = (east.part.global_transform * (east.part as MeshInstance3D).mesh.get_aabb()).end.x
		east.set_angle(east.high)
		await t._frames(2)
		var further: float = (east.part.global_transform * (east.part as MeshInstance3D).mesh.get_aabb()).end.x - shut_x
		t.check("wide open, the east glass door stays off the east wall (%.3f m further east, of 0.16)" % further, further < 0.155)
		east.set_angle(deg_to_rad(80))
		await t._frames(10)

	# The carafe, taken by its neck, comes out whole: its stopper stays in it.
	var carafe: Carried = t._holdable("Loose hutch carafe", ROOM)
	t.check("the hutch has a carafe", carafe != null)
	t.check("its neck and stopper are joined into it, not things of their own", t._holdable("Loose hutch carafe stopper", ROOM) == null and t._holdable("Loose hutch carafe neck", ROOM) == null)
	if carafe:
		var top: Vector3 = carafe.body.global_transform * (carafe.box.get_center() + Vector3(0, carafe.box.size.y / 2, 0))
		var at: Vector3 = top - Vector3(0, 0.06, 0)   # the neck, just under the stopper
		var home: Vector3 = carafe.body.global_position
		await t._go(t.right, at + Vector3(0, 0, 0.45))
		await t._go(t.right, at)
		await t._grip(t.right, true)
		t.check("a hand takes the carafe by its neck", carafe.holder == t.right)
		await t._go(t.right, at + Vector3(0, 0.02, 0.5), 40)
		var out: Vector3 = carafe.body.global_position - home
		t.check("the whole carafe comes out in the hand (%.2f m out)" % out.z, out.z > 0.4)
		await t._go(t.right, at + Vector3(0, 0.02, 0), 40)   # back on its shelf
		await t._grip(t.right, false)
		await t._frames(30)
		t.check("put back, it stands whole on its shelf", not carafe.broken and carafe.body.global_position.distance_to(home) < 0.05)
		await t._go(t.right, at + Vector3(0, 0, 0.5))


# A candlestick lifted off the table and set down again stays on the table.
func _candlestick(t: Node) -> void:
	var stick: Carried = t._holdable("Loose dining candlestick south", ROOM)
	t.check("the table has candlesticks", stick != null)
	if stick == null:
		return
	var at: Vector3 = stick.body.global_transform * stick.box.get_center()
	var home_y := stick.body.global_position.y
	await t._go(t.left, at + Vector3(0, 0.4, 0))
	await t._go(t.left, at)
	await t._grip(t.left, true)
	t.check("a hand takes a candlestick", stick.holder == t.left)
	await t._go(t.left, at + Vector3(0, 0.3, 0), 30)
	t.check("the candlestick lifts", stick.body.global_position.y > home_y + 0.2)
	await t._go(t.left, at + Vector3(0, 0.01, -0.25), 30)   # along the table and down
	await t._grip(t.left, false)
	await t._frames(60)
	t.check("set down, it stands on the table (%.3f m, was %.3f)" % [stick.body.global_position.y, home_y], absf(stick.body.global_position.y - home_y) < 0.03 and stick.body.global_basis.y.angle_to(Vector3.UP) < 0.2)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.5, 0))

	# Taken by the top of its candle, the whole candlestick comes up: the candle is fixed in it.
	t.check("the candle is fixed in the candlestick, not a thing of its own", t._holdable("Loose dining candle south", ROOM) == null)
	var top: Vector3 = stick.body.global_transform * (stick.box.get_center() + Vector3(0, stick.box.size.y / 2 - 0.03, 0))   # the candle's top, joined into the stick
	var low: float = stick.body.global_position.y
	await t._go(t.left, top + Vector3(0, 0.3, 0))
	await t._go(t.left, top)
	await t._grip(t.left, true)
	t.check("a hand takes the candlestick by its candle", stick.holder == t.left)
	await t._go(t.left, top + Vector3(0, 0.3, 0), 30)
	var lifted: float = stick.body.global_position.y - low
	t.check("and the brass stick comes up with the candle (%.2f m)" % lifted, lifted > 0.2)
	await t._go(t.left, top + Vector3(0, 0.01, 0), 30)
	await t._grip(t.left, false)
	await t._frames(60)
	t.check("set down again, it stands on the table", absf(stick.body.global_position.y - home_y) < 0.03 and stick.body.global_basis.y.angle_to(Vector3.UP) < 0.2)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.5, 0))
	var south_candle: Node = t._behaviour("candlestick (dining candlestick south)")
	var north_candle: Node = t._behaviour("candlestick (dining candlestick north)")
	t.check("both dining-room candlesticks have lightable taper wicks", south_candle != null and north_candle != null)
	if south_candle:
		south_candle.set_lit(true)
		t.check("lit, the dining candlestick exposes its flame to Fire.GROUP", south_candle.lit and south_candle.flame_points().size() == 1)
		south_candle.tidy()


# The chandelier: a hand batting it sets it swinging, with a knock and then a rattle, and so does a candlestick thrown
# at it. It is the room's light, and hangs at a real size: arms half a metre across, its foot about 0.9 m
# over the cloth, out of the way of heads by the table.
func _chandelier(t: Node) -> void:
	var lamp: Node = t._behaviour("chandelier (ceiling chandelier)")
	t.check("the chandelier is a lamp, lit at the start", lamp != null and lamp.on)
	var body := t.app.house.find_child("Swinging ceiling chandelier", true, false) as RigidBody3D
	t.check("the chandelier swings", body != null)
	if lamp == null or body == null:
		return
	var arm := lamp.prop.find_child("chandelier arm east west", true, false) as MeshInstance3D
	var foot := lamp.prop.find_child("chandelier finial", true, false) as MeshInstance3D
	var floor_y: float = lamp.room.global_position.y
	if arm and foot:
		var span := (arm.global_transform * arm.mesh.get_aabb()).size.x
		var low := (foot.global_transform * foot.mesh.get_aabb()).position.y - floor_y
		t.check("the chandelier's arms are %.2f m across (0.45-0.6)" % span, span > 0.45 and span < 0.6)
		t.check("and it hangs to %.2f m off the floor (1.55-1.75)" % low, low > 1.55 and low < 1.75)
	else:
		t.check("the chandelier has its arms and foot", false)
	var middle := (lamp.prop.find_child("chandelier body", true, false) as Node3D).global_position
	var west := middle + Vector3(-0.6, 0, 0)   # level with its brass ball, clear of the west candle
	await t._go(t.right, Vector3(west.x, 1.2, west.z))   # in under it, low, then up beside it
	await t._go(t.right, west)
	await t._frames(72 * 2)
	var rest := body.global_transform
	var heard := []   # its sounds: the name, how far from its ball, how loud, and the whole name with the take
	var listen := func(node: Node) -> void:
		if node is AudioStreamPlayer3D and node.stream and "chandelier" in node.stream.resource_path:
			await node.ready   # it is put in its place after that
			(func() -> void: heard.append([node.stream.resource_path.get_file().left(-6), node.global_position.distance_to(middle), node.volume_db, node.stream.resource_path.get_file()])).call_deferred()
	t.get_tree().node_added.connect(listen)
	var before: int = lamp.knocks
	lamp.knock(middle, 1.0)
	await t._frames(40)
	t.check("struck too lightly to swing, it only knocks (%s)" % [heard], lamp.knocks == before + 1 and heard.size() == 1 and heard[0][0] == "chandelier_knock")
	var rattles := func() -> Array: return heard.filter(func(sound: Array) -> bool: return sound[0] == "chandelier_sway").map(func(sound: Array) -> float: return sound[2])
	var struck := {}   # how fast the hand went -> how loud the knock was
	for speed: float in [0.1, 0.55, 1.7]:   # a brush, a tap and a hard blow, in metres a second
		heard.clear()
		var turned: float = await _strike_lamp(t, lamp, west, speed)
		var knocked := heard.filter(func(sound: Array) -> bool: return sound[0] == "chandelier_knock")
		t.check("struck at %.2f m/s it knocks once (%s), and turns %.0f degrees" % [speed, knocked, rad_to_deg(turned)], knocked.size() == 1)
		if knocked.is_empty():
			return
		struck[speed] = knocked[0][2]
		var soft: bool = knocked[0][3] in ["chandelier_knock_1.ogg", "chandelier_knock_2.ogg"]
		t.check("with a recording of a %s" % ("blow" if speed > 1.0 else "tap"), soft == (speed < 1.0))
		var loud: Array = rattles.call()
		if speed == 0.1:
			t.check("a brush doesn't make it rattle", loud.is_empty() and turned < deg_to_rad(1.0))
		elif speed == 1.7:
			var softer := range(1, loud.size()).all(func(i: int) -> bool: return loud[i] < loud[i - 1] - 1.0)
			t.check("after a hard blow it rattles as it swings, each time softer (%s dB)" % [loud], loud.size() >= 2 and loud.size() <= 4 and softer)
		t.check("hanging still it does no work each frame (asleep %s, working %s)" % [body.sleeping, lamp.is_physics_processing()], body.sleeping and not lamp.is_physics_processing())
	t.check("a tap is much softer than a hard blow, and a brush softer still (%s dB)" % [struck], struck[1.7] - struck[0.55] >= 6.0 and struck[1.7] - struck[0.55] <= 14.0 and struck[0.55] - struck[0.1] >= 3.0)
	heard.clear()
	before = lamp.knocks
	await t._go(t.right, middle + Vector3(0.6, 0, 0), 8)   # a quick swipe through a candle and the ball
	await t._frames(10)
	var swung := body.global_basis.get_rotation_quaternion().angle_to(rest.basis.get_rotation_quaternion())
	t.check("batted by a hand, the chandelier swings (%.0f degrees)" % rad_to_deg(swung), swung > deg_to_rad(2.0))
	t.check("and knocks where the hand strikes it (%s)" % [heard], lamp.knocks > before and heard[0][0] == "chandelier_knock" and heard[0][1] < 0.4)
	await t._go(t.right, Vector3(middle.x + 0.6, 1.2, middle.z + 0.6))
	await t._frames(72 * 10)
	t.check("then rattles, but not on and on (%s dB)" % [rattles.call()], rattles.call().size() >= 2 and rattles.call().size() <= 5)
	var off := body.global_basis.y.angle_to(rest.basis.y)
	t.check("then settles back (%.1f degrees off)" % rad_to_deg(off), off < deg_to_rad(3.0))

	# Taken by its foot, held, swung to and fro, and let go.
	var under := middle + Vector3(0, -0.12, 0)
	await t._go(t.right, under + Vector3(0, -0.3, 0))
	await t._go(t.right, under, 40)
	await t._grip(t.right, true)
	t.check("a hand takes hold of the chandelier", lamp._swinging.holder == t.right)
	heard.clear()
	await t._frames(72)
	t.check("held still it is silent (%s)" % [heard], heard.is_empty())
	for side: float in [0.3, -0.3, 0.25]:
		await t._go(t.right, under + Vector3(side, 0.08, 0), 25)
	await t._frames(20)
	var held: Array = rattles.call()
	t.check("swung to and fro it rattles (%s dB)" % [held], held.size() >= 1 and held.size() <= 3)
	await t._grip(t.right, false)
	await t._frames(15)   # it swings away from the hand
	await t._go(t.right, t.right.global_position + Vector3(0, -0.6, 0))
	await t._frames(72 * 10)
	var free: Array = rattles.call().slice(held.size())
	t.check("let go it rattles on as it swings (%s dB)" % [free], free.size() >= 2 and free.size() <= 5 and free[-1] < free[0])
	t.check("and it does no work each frame when it hangs still", body.sleeping and not lamp.is_physics_processing())

	# Its room rests while it swings wide. When the room wakes it has long settled, and must not rattle.
	await _swing_lamp(t, lamp)
	heard.clear()
	lamp.process_mode = Node.PROCESS_MODE_DISABLED
	await t._frames(72 * 8)
	lamp.process_mode = Node.PROCESS_MODE_INHERIT
	await t._frames(20)
	t.check("settled while its room rested, it is silent when the room wakes (%s)" % [heard], heard.is_empty())

	# A candlestick thrown at it from the south-west, between two arms, strikes it and sets it swinging.
	var stick: Carried = t._holdable("Loose dining candlestick north", ROOM)
	t.check("the table has a second candlestick", stick != null)
	if stick == null:
		return
	var struck_by: Array = []
	var struck_at := []   # how far from its ball, and how fast
	var swinging: Swinging = lamp.get("_swinging")
	swinging.hit.connect(func(by: Node3D, spot: Vector3, speed: float):
		struck_by.append(by)
		struck_at.append([spot.distance_to(middle), speed]))
	var at: Vector3 = stick.body.global_transform * stick.box.get_center()

	# First held near its foot and turned by the wrist. The hand stays where it is, but the candle's end strikes fast.
	var low := at + Vector3.DOWN * stick.box.size.y * 0.35
	await t._go(t.left, low + Vector3(-0.3, 0.3, 0))
	await t._go(t.left, low)
	await t._grip(t.left, true)
	t.check("a hand takes the other candlestick near its foot", stick.holder == t.left)
	var beside := middle + Vector3(-stick.box.size.y * 0.8, 0.0, 0.0)
	await t._go(t.left, beside + Vector3(0, 0, 0.6), 30)
	var lying := Basis(Vector3.BACK, -PI / 2)   # the candle points east, at the lamp's middle,
	for i in 30:
		t.left.global_basis = Basis(Vector3.UP, -1.2 * (i + 1) / 30.0) * Basis.IDENTITY.slerp(lying, (i + 1) / 30.0)   # and then south, clear of it
		await t.get_tree().physics_frame
	await t._go(t.left, beside, 30)
	await t._frames(72 * 4)
	before = lamp.knocks
	heard.clear()
	struck_at.clear()
	for i in 30:
		if lamp.knocks > before:
			break
		t.left.global_basis = Basis(Vector3.UP, -1.2 + 7.0 * (i + 1) / 72.0) * lying
		await t.get_tree().physics_frame
	await t._frames(2)
	t.check("struck with the end of a held candlestick (%s)" % [struck_at], struck_at.size() >= 1 and struck_at[0][1] >= 2.0)
	if struck_at.size() and heard.size():
		t.check("it knocks as hard as that end came (%.1f dB), and there" % heard[0][2],
				absf(heard[0][2] - linear_to_db(minf(struck_at[0][1] / 4.0, 1.0))) < 2.0 and absf(heard[0][1] - struck_at[0][0]) < 0.01)
	await t._go(t.left, beside + Vector3(-0.3, 0, 0.3), 20)
	t.left.global_basis = Basis.IDENTITY
	await t._go(t.left, at + Vector3(-0.3, 0.3, 0), 30)
	await t._grip(t.left, false)
	await t._frames(72 * 8)
	stick.tidy()
	await t._frames(5)
	struck_by.clear()

	await t._go(t.left, at + Vector3(0, 0.4, 0))
	await t._go(t.left, at)
	await t._grip(t.left, true)
	t.check("a hand takes the other candlestick", stick.holder == t.left)
	await t._go(t.left, at + Vector3(-0.6, 0.3, 0.6), 30)
	var start := middle + Vector3(-0.6, -0.15, 0.6)
	await t._go(t.left, start, 30)
	rest = body.global_transform
	before = lamp.knocks
	heard.clear()
	await _throw(t, t.left, middle + Vector3(-0.3, -0.075, 0.3))   # the hand stops short; the candlestick flies on
	await t._frames(12)
	swung = body.global_basis.get_rotation_quaternion().angle_to(rest.basis.get_rotation_quaternion())
	t.check("struck by the thrown candlestick", struck_by.has(stick.body))
	t.check("the chandelier swings (%.0f degrees)" % rad_to_deg(swung), swung > deg_to_rad(2.0))
	t.check("and knocks again, at least as loud as from a hard blow of a hand (%s)" % [heard], lamp.knocks > before and heard[0][0] == "chandelier_knock" and heard[0][2] >= struck[1.7])
	t.get_tree().node_added.disconnect(listen)
	await t._go(t.left, start + Vector3(0, -0.4, 0.3))
	await t._frames(72 * 10)


# Pushed so that it swings on its way out, more than 17 degrees from rest.
func _swing_lamp(t: Node, lamp: Node) -> void:
	var body: RigidBody3D = lamp._swinging.body
	lamp._swinging._wake()
	lamp.set_physics_process(true)   # as a knock does
	body.angular_velocity = Vector3(0, 0, 8)
	for i in 72:
		if body.global_basis.y.angle_to(lamp._swinging._rest.basis.y) > 0.3:
			return
		await t.get_tree().physics_frame
	t.check("the chandelier can be pushed", false)


# The hand goes east from beside the lamp at that speed until it knocks, a little further, and back. Then the lamp
# settles. How far it swung.
func _strike_lamp(t: Node, lamp: Node, from: Vector3, speed: float) -> float:
	await t._go(t.right, from)
	await t._frames(72)
	var body: RigidBody3D = lamp._swinging.body
	var rest: Vector3 = lamp._swinging._rest.basis.y   # not where it hangs now: it falls asleep up to 1.7 degrees off
	var before: int = lamp.knocks
	var most := 0.0
	var further := 4
	for i in 72 * 4:
		if lamp.knocks > before:
			further -= 1
		if further == 0:
			break
		t.right.global_position.x += speed / 72.0
		await t.get_tree().physics_frame
	await t._go(t.right, from, 10)
	var unwatched := 0
	for i in 72 * 10:
		var out := body.global_basis.y.angle_to(rest)
		most = maxf(most, out)
		if out > 0.03 and not lamp.is_physics_processing():
			unwatched += 1
		await t.get_tree().physics_frame
	t.check("it is watched for its rattles until it hangs still (%d steps not)" % unwatched, unwatched == 0)
	return most


# The dimmer: twisted anticlockwise it darkens the room step by step; right round, the lights and the
# chandelier are off; back, they are full again.
func _dimmer(t: Node) -> void:
	var dimmer: Node = t._behaviour("dimmer (dimmer)")
	var knob: Knob = t._holdable("moving dimmer knob", ROOM)
	var lamp: Node = t._behaviour("chandelier (ceiling chandelier)")
	t.check("the dining room has a dimmer knob", dimmer != null and knob != null)
	if dimmer == null or knob == null:
		return
	var wall: MeshInstance3D = dimmer.room.find_child("wall*", true, false)
	var paint := wall.get_surface_override_material(0) as BaseMaterial3D
	var full := paint.albedo_color
	var front := knob.part.global_position
	await t._go(t.left, front + Vector3(0.3, 0, 0))
	await t._go(t.left, front + Vector3(0.02, 0, 0))
	await t._grip(t.left, true)
	t.check("a hand takes the dimmer knob", knob.holder == t.left)
	for degrees in [10, 20, 30, 40, 50, 60]:   # a 60 degree twist of the wrist turns the knob 90: halfway
		t.left.global_basis = Basis(Vector3.RIGHT, deg_to_rad(degrees))
		await t._frames(2)
	var half := paint.albedo_color
	t.check("turned halfway, the room is half dimmed (step %d)" % dimmer.step, dimmer.step == 2 and half.v < full.v * 0.95 and half.v > full.v * 0.6)
	t.check("and the chandelier still glows", lamp == null or lamp.on)
	for degrees in [80, 100, 120]:
		t.left.global_basis = Basis(Vector3.RIGHT, deg_to_rad(degrees))
		await t._frames(2)
	t.check("turned right round, the lights are off (step %d)" % dimmer.step, dimmer.step == 4 and paint.albedo_color.v < half.v * 0.9)
	t.check("and the chandelier goes out", lamp == null or not lamp.on)
	for degrees in [60, 0]:
		t.left.global_basis = Basis(Vector3.RIGHT, deg_to_rad(degrees))
		await t._frames(2)
	t.check("turned back, the lights are full again", dimmer.step == 0 and paint.albedo_color.is_equal_approx(full))
	t.check("and the chandelier glows again", lamp == null or lamp.on)
	t.left.global_basis = Basis(Vector3.RIGHT, deg_to_rad(120))   # down to off, for tidying to bring back
	await t._frames(2)
	await t._grip(t.left, false)
	t.left.global_basis = Basis.IDENTITY
	await t._go(t.left, front + Vector3(0.4, 0.2, 0))


# "Tidy the room" puts the room's loose things back, shuts the doors and turns the lights up.
func _tidy(t: Node) -> void:
	var chair: Carried = t._holdable("Loose dining chair west south", ROOM)
	var plate: Carried = t._holdable("Loose hutch plate west", ROOM)
	var door: Hinge = t._holdable("moving hutch door west", ROOM)
	var dimmer: Node = t._behaviour("dimmer (dimmer)")
	var lamp: Node = t._behaviour("chandelier (ceiling chandelier)")
	var rattles := [0]
	var listen := func(node: Node) -> void:
		if node is AudioStreamPlayer3D and node.stream and "chandelier_sway" in node.stream.resource_path:
			rattles[0] += 1
	if lamp:
		await _swing_lamp(t, lamp)
	t.get_tree().node_added.connect(listen)
	t.app.house.tidy()
	await t._frames(20)
	t.get_tree().node_added.disconnect(listen)
	t.check("tidied while it swings, the chandelier hangs still without a rattle", rattles[0] == 0)
	if chair:
		t.check("tidying puts the chair back at the table", chair.body.global_transform.origin.distance_to(chair._home.origin) < 0.01)
	if plate:
		t.check("tidying makes the plate whole, back in the hutch", not plate.broken and plate.body.global_transform.origin.distance_to(plate._home.origin) < 0.01)
	var glass: Carried = t._holdable("Loose hutch glass 1", ROOM)
	if glass:
		t.check("and the glass", not glass.broken and glass.body.global_transform.origin.distance_to(glass._home.origin) < 0.01)
	var stick: Carried = t._holdable("Loose dining candlestick north", ROOM)
	if stick:
		t.check("and puts the thrown candlestick back on the table", stick.body.global_transform.origin.distance_to(stick._home.origin) < 0.01)
	if door:
		t.check("tidying shuts the glass door", absf(door.angle()) < 0.02)
	if dimmer:
		t.check("tidying turns the lights back up", dimmer.step == 0 and is_zero_approx(dimmer.knob.angle) and (lamp == null or lamp.on))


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
