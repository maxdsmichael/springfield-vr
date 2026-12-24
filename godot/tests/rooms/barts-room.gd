# Bart's room's own test, run by tests/test_house.gd (see README.md here): the desk's drawers and the comic
# in one, the toy box's lid that falls shut and the toys in it, the skateboard that rolls on its wheels,
# the bat, the desk lamp's button and the closet door, then "Tidy the room" puts it all back.
# (The door from the upstairs hall is opened by tests/rooms/upstairs-hall.gd.)
extends RefCounted

const ROOM := "barts-room"
const CLIP := "res://tests/media/clips/tv-room/phone/1.ogg"   # 0.6 s: lent to what talks, since the tests have no episodes
const OFFSET := Vector3(6.98, 0.6, 2.74)   # the room's offset in the house (x east, y north, z up)

var _camera: Camera3D   # looking at the toy box with the yard drawn, while the toy box is tested


# A point in the room's own metres (x east, y north, z up), in Godot's axes.
static func at(x: float, y: float, z: float) -> Vector3:
	return Vector3(x + OFFSET.x, z + OFFSET.z, -(y + OFFSET.y))


func run(t: Node) -> void:
	await _drawers(t)
	await _clear_of_the_yard(t)
	await _toy_box(t)
	await _toys(t)
	if _camera:
		_camera.queue_free()
	await _skateboard(t)
	await _bat(t)
	await _slingshot_and_batting(t)
	await _lamp(t)
	await _poster(t)
	await _closet(t)
	var b_clock: Node = _mine(t, "mantel_clock")
	t.check("Bart's bedside table has a working local-time clock", b_clock != null)
	await t._room_light(ROOM)
	await _tidy(t)


# Every drawer of the desk slides out along its line. The comic in the top drawer of the north pedestal
# comes out with its drawer, and a hand takes it out.
func _drawers(t: Node) -> void:
	var names := []
	for pedestal in ["south", "north"]:
		for i in 3:
			names.append("desk pedestal %s drawer %d" % [pedestal, i + 1])
	names.append("desk middle drawer 1")
	var found := names.filter(func(n: String) -> bool: return t._holdable(n, ROOM) is Slide)
	t.check("the desk has seven drawers, three in each pedestal and one in the middle (%d found)" % found.size(), found.size() == 7)
	var comic: Carried = t._holdable("Loose comic book", ROOM)
	t.check("there is a comic book lying in the north pedestal's top drawer",
			comic != null and comic.seat == t._holdable("desk pedestal north drawer 1", ROOM))
	for n in ["desk pedestal north drawer 1", "desk pedestal south drawer 3", "desk middle drawer 1"]:
		var drawer: Slide = t._holdable(n, ROOM)
		if drawer == null:
			continue
		var box: AABB = drawer.part.global_transform * (drawer.part as MeshInstance3D).mesh.get_aabb()
		var front := box.get_center()
		front.x = box.position.x + 0.01   # its front faces west, into the room
		var comic_was := comic.body.global_position if comic else Vector3.ZERO
		await t._go(t.left, front + Vector3(-0.3, 0, 0))
		await t._go(t.left, front)
		await t._grip(t.left, true)
		t.check("a hand takes the %s by its front" % n, drawer.holder == t.left)
		await t._pull(t.left, drawer, front, 0.25)
		await t._grip(t.left, false)
		await t._frames(20)
		t.check("the %s slides out toward the room (%.2f m)" % [n, drawer.offset()], drawer.offset() > 0.2 and drawer._axis.dot(Vector3.LEFT) > 0.99)
		if comic and n == "desk pedestal north drawer 1":
			var moved := comic_was.x - comic.body.global_position.x
			t.check("the comic comes out with its drawer (%.2f m)" % moved, moved > 0.2)
			var middle := comic.body.global_transform * comic.box.get_center()
			await t._go(t.left, middle + Vector3(-0.1, 0.25, 0))
			await t._go(t.left, middle)
			await t._grip(t.left, true)
			t.check("a hand takes the comic out of the drawer", comic.holder == t.left)
			await t._go(t.left, middle + Vector3(-0.4, 0.3, 0), 30)
			t.check("and lifts it out (%.2f m up)" % (comic.body.global_position.y - middle.y), comic.body.global_position.y - middle.y > 0.2)
			await t._grip(t.left, false)
			await t._frames(40)
		await t._go(t.left, t.left.global_position + Vector3(-0.3, 0.3, 0))


# The back yard is drawn whenever it can be seen, through Bart's window say, and what it builds is solid to
# hands all the time. The rumpus wing's roof once ran on into this room and filled the toy box. Looked at
# with the yard drawn and with it not drawn, nothing of the yard is inside the room. The yard stays drawn
# for the toy box's own tests after this, which open it and take the toys out.
func _clear_of_the_yard(t: Node) -> void:
	var yard: Node = t.app.house.get_node_or_null("back-yard")
	if yard == null:
		return   # not built in this checkout
	var view: RoomView = t.app.house.view
	_camera = Camera3D.new()
	_camera.fov = 90.0
	t.add_child(_camera)
	_camera.make_current()
	var looks := [["away from the window, to the door", at(2.0, 3.0, 1.6), at(1.87, -1.0, 1.0), false],
			["at the toy box and the window over it", at(1.6, 0.8, 1.6), at(1.8, 4.0, 0.8), true]]
	for look in looks:
		_camera.look_at_from_position(look[1], look[2])
		await t._frames(3)
		view.settle()
		t.check("looking %s, the yard is %s" % [look[0], "drawn" if look[3] else "not drawn"], view.drawn.has("room back-yard") == look[3])
		var query := PhysicsShapeQueryParameters3D.new()
		var inside := BoxShape3D.new()
		inside.size = Vector3(3.3 - 0.04, 2.44 - 0.04, 4.0 - 0.04)   # the room's inside, walls to walls and floor to ceiling, 2 cm in
		query.shape = inside
		query.transform = Transform3D(Basis(), at(1.65, 2.0, 1.22))
		query.collision_mask = Layers.HAND_WORLD
		var in_room := []
		for hit in t.get_world_3d().direct_space_state.intersect_shape(query, 1024):
			if not hit.collider.has_meta("prop"):
				continue
			var mesh: Node = hit.collider.get_meta("prop")
			if mesh and yard.is_ancestor_of(mesh):
				in_room.append(String(mesh.name))
		t.check("and nothing of the yard is inside Bart's room (%s)" % ", ".join(in_room), in_room.is_empty())


# The toy box's lid: lifted part way and let go, it falls shut with a thud; pushed back past upright, it
# stays open; knocked while part open, it falls.
func _toy_box(t: Node) -> void:
	var chest: Node = _mine(t, "toy_chest")
	var lid: Hinge = t._holdable("moving toy box lid", ROOM)
	t.check("the toy box has its behaviour and a lid on a hinge, shut", chest != null and lid != null and absf(lid.angle()) < 0.01)
	if chest == null or lid == null:
		return
	t.check("shut, the toy box does no work each frame", not chest.is_physics_processing())
	var edge := at(2.6, 3.47, 0.475)   # the middle of its front edge, away from the hinge by the bed
	await t._go(t.right, edge + Vector3(0.3, 0.1, 0))
	await t._go(t.right, edge)
	await t._grip(t.right, true)
	t.check("a hand takes the toy box lid by its front edge", lid.holder == t.right)
	await t._swing(t.right, lid, edge, 50)
	t.check("the lid lifts with the hand (%.0f degrees), and creaks as it opens" % rad_to_deg(lid.angle()),
			absf(rad_to_deg(lid.angle()) - 50) < 6 and chest.creaks == 1)
	await t._grip(t.right, false)
	await t._go(t.right, t.right.global_position + Vector3(0.4, 0.2, 0), 5)
	await t._frames(90)
	t.check("let go part way up, it falls shut and latches with a thud (%.1f degrees, %d fall, %d thud)" % [rad_to_deg(lid.angle()), chest.falls, chest.thuds],
			absf(lid.angle()) < deg_to_rad(1) and lid.body.freeze and chest.falls == 1 and chest.thuds == 1)
	t.check("shut again, it does no work each frame", not chest.is_physics_processing())

	# Pushed right back past upright, it rests open.
	await t._go(t.right, edge + Vector3(0.3, 0.1, 0))
	await t._go(t.right, edge)
	await t._grip(t.right, true)
	await t._swing(t.right, lid, edge, 96)
	await t._grip(t.right, false)
	await t._go(t.right, t.right.global_position + Vector3(-0.3, 0.3, 0), 10)   # up and back over the hinge, off the lid's face
	await t._frames(60)
	t.check("pushed back past upright and let go, it stays open (%.0f degrees)" % rad_to_deg(lid.angle()), rad_to_deg(lid.angle()) > 97 and chest.thuds == 1 and chest.falls == 1 and not chest.is_physics_processing())

	# Knocked while it stands part open, it falls.
	lid.set_angle(deg_to_rad(60))
	await t._frames(5)
	lid.hit.emit(null, lid.part.global_position, 2.0)
	await t._frames(90)
	t.check("knocked part open, it falls shut (%.1f degrees, %d thuds)" % [rad_to_deg(lid.angle()), chest.thuds], absf(lid.angle()) < deg_to_rad(1) and chest.thuds == 2)
	lid.set_angle(deg_to_rad(96))   # open, for the toys
	await t._frames(5)


# The toys in the box: the tank, the slingshot and the ball are each taken out and carried.
func _toys(t: Node) -> void:
	var lid: Hinge = t._holdable("moving toy box lid", ROOM)
	for n in ["Loose tank", "Loose slingshot", "Loose toy ball"]:
		var toy: Carried = t._holdable(n, ROOM)
		t.check("the %s is a loose thing in the toy box" % n.trim_prefix("Loose "), toy != null)
		if toy == null:
			continue
		var middle := toy.body.global_transform * toy.box.get_center()
		var inside := Rect2(at(2.16, 3.86, 0).x, at(2.16, 3.86, 0).z, 0.42, 0.78)   # the box's inside, from above (x, Godot z)
		t.check("the %s starts inside the toy box" % n.trim_prefix("Loose "), inside.has_point(Vector2(middle.x, middle.z)) and middle.y < at(0, 0, 0.46).y)
		await t._go(t.right, middle + Vector3(0.1, 0.4, 0))
		if lid:   # the hand on its way here sweeps the standing lid over its balance point, and it falls shut: open it right back
			lid.set_angle(lid.high)
			await t._frames(2)
		await t._go(t.right, middle)
		await t._grip(t.right, true)
		t.check("a hand takes the %s" % n.trim_prefix("Loose "), toy.holder == t.right)
		await t._go(t.right, middle + Vector3(0, 0.6, 0), 20)   # up out of the box first: drawn out through its side, it stays in the box
		await t._go(t.right, middle + Vector3(0.6, 0.6, 0.3), 15)
		await t._frames(10)
		t.check("and lifts it out of the box (it rose %.2f m)" % (toy.body.global_position.y - middle.y), toy.body.global_position.y - middle.y > 0.4)
		await t._grip(t.right, false)
		await t._frames(60)
		await t._go(t.right, t.right.global_position + Vector3(0, 0.3, 0))


# The skateboard: carried like anything else; set rolling along its length on its wheels it rolls on and
# rumbles, slowing to a stop; pushed across its length it hardly moves; upside down it slides like a plank.
func _skateboard(t: Node) -> void:
	var board: Carried = t._holdable("Loose skateboard", ROOM)
	var sk: Node = _mine(t, "skateboard")
	t.check("the skateboard is a loose thing, wood, with its behaviour", board != null and sk != null and board.kind == Matter.KINDS.wood)
	if board == null or sk == null:
		return
	t.check("a real board's size (%s)" % board.box.size, absf(board.box.size.x - 0.8) < 0.03 and absf(board.box.size.z - 0.2) < 0.02)
	t.check("lying still, it does no work each frame", not sk.is_physics_processing())

	# Carried.
	var middle := board.body.global_transform * board.box.get_center()
	await t._go(t.left, middle + Vector3(0, 0.4, 0))
	await t._go(t.left, middle)
	await t._grip(t.left, true)
	t.check("a hand takes the skateboard", board.holder == t.left)
	await t._go(t.left, middle + Vector3(0, 0.5, 0), 20)
	t.check("and lifts it (%.2f m)" % (board.body.global_position.y - middle.y), board.body.global_position.y - middle.y > 0.35)
	await t._go(t.left, middle + Vector3(0, 0.05, 0), 20)
	await t._grip(t.left, false)
	await t._go(t.left, middle + Vector3(0, 0.6, 0.4), 10)
	await t._frames(60)
	t.check("let go just above the floor, it lands on its wheels and comes to rest (%.2f m/s)" % board.body.linear_velocity.length(),
			board.body.global_basis.y.dot(Vector3.UP) > 0.95 and board.body.linear_velocity.length() < 0.05)

	# Carried low and let go while the hand still moves west along its length: it rolls on by itself.
	middle = board.body.global_transform * board.box.get_center()
	await t._go(t.left, middle + Vector3(0, 0.4, 0))
	await t._go(t.left, middle)
	await t._grip(t.left, true)
	t.check("a hand takes the skateboard again", board.holder == t.left)
	await t._go(t.left, middle + Vector3(0.1, 0.03, 0), 10)   # just off the floor, ready to swing it west
	var from: Vector3 = t.left.global_position
	var swing_to: Vector3 = from + Vector3(-0.7, -0.01, 0)
	var let_go := Vector3.ZERO
	var speed_at_let_go := 0.0
	for i in 30:
		t.left.global_position = from.lerp(swing_to, (i + 1) / 30.0)
		if i == 22:   # let go mid-swing, the hand still moving
			t.squeezing[t.left] = false
			let_go = board.body.global_position
			speed_at_let_go = -board.body.linear_velocity.x
		await t.get_tree().physics_frame
	await t._go(t.left, t.left.global_position + Vector3(0, 0.5, 0.3), 10)
	t.check("let go mid-swing, it leaves the hand moving west (%.2f m/s)" % speed_at_let_go, board.holder == null and speed_at_let_go > 0.4)
	await t._frames(15)
	var rumbled: bool = sk.on_wheels() and sk._rumble.playing
	await t._frames(300)
	var after := let_go.x - board.body.global_position.x
	t.check("it lands on its wheels and rolls on west by itself (%.2f m past where it was let go), rumbling, then stops" % after,
			after > 0.3 and rumbled and board.body.global_basis.y.dot(Vector3.UP) > 0.95 and board.body.linear_velocity.length() < 0.02)

	# Set rolling west along its length: it rolls on, rumbling, and slows to a stop.
	var start := _put_down(board, at(1.6, 1.95, 0.0), false)
	await t._frames(10)
	_push(board, Vector3(-0.8, 0, 0))
	await t._frames(20)
	t.check("set rolling along its length on its wheels, it rolls and its wheels rumble", sk.on_wheels() and sk._rumble.playing)
	var off := _wheels_off(t, board)
	t.check("each wheel is on the floor you see, or on the rug (%.1f mm off)" % off, off < 1.0)
	await t._frames(300)
	var rolled := start.distance_to(board.body.global_position)
	var off_line := absf(board.body.global_position.z - start.z)
	t.check("it rolls on along its length (%.2f m), keeps to its line (%.2f m off it) and stops quietly" % [rolled, off_line],
			rolled > 0.6 and off_line < 0.05 and board.body.linear_velocity.length() < 0.02 and not sk._rumble.playing)
	t.check("come to rest, it does no work each frame", not sk.is_physics_processing())

	# Pushed across its length just as hard, its wheels grip and it hardly moves.
	start = _put_down(board, at(1.6, 1.95, 0.0), false)
	await t._frames(10)
	_push(board, Vector3(0, 0, -0.8))
	await t._frames(120)
	var slid := start.distance_to(board.body.global_position)
	t.check("pushed across its length, its wheels grip and it moves only %.2f m" % slid, slid < 0.12)

	# Upside down it is a plank of wood: pushed along its length, it slides only a little.
	start = _put_down(board, at(1.6, 1.95, 0.0), true)
	await t._frames(20)
	_push(board, Vector3(-0.8, 0, 0))
	await t._frames(120)
	slid = start.distance_to(board.body.global_position)
	t.check("upside down, it is off its wheels and slides only %.2f m like wood" % slid, not sk.on_wheels() and slid < 0.25)
	await _slaps(t, board)


# The most that the lowest point of a wheel is over or under what a hand would feel there, in millimetres.
func _wheels_off(t: Node, board: Carried) -> float:
	var most := 0.0
	for wheel in board.body.get_node("Wheels").wheels:
		var low: Vector3 = wheel.part.global_position + Vector3.DOWN * wheel.radius
		var ray := PhysicsRayQueryParameters3D.create(low + Vector3.UP * 0.03, low + Vector3.DOWN * 0.05, Layers.WORLD | Layers.HAND_WORLD, [board.body.get_rid()])
		var met: Dictionary = t.app.get_world_3d().direct_space_state.intersect_ray(ray)
		most = maxf(most, absf(low.y - met.position.y) * 1000.0 if met else INF)
	return most


# Is it real? A hand swings its tail at the floor: one sound each time, the harder the louder, and the hand feels it. On this
# carpet it is a thud. How it slaps on stone and on wood: tests/town/drive/board.gd.
func _slaps(t: Node, board: Carried) -> void:
	var middle := _put_down(board, at(1.4, 1.2, 0.0), false)
	await t._frames(30)
	var rail := middle + Vector3(0.1, board.box.end.y - 0.04, 0.1)
	await t._go(t.left, rail + Vector3(0, 0.4, 0))
	await t._go(t.left, rail)
	await t._grip(t.left, true)
	t.check("a hand takes the skateboard by its rail", board.holder == t.left)
	if board.holder != t.left:
		return
	var stands := Basis(Vector3(0.8, 0.6, 0), Vector3(-0.6, 0.8, 0), Vector3.BACK)   # its nose up in the air
	var tail := Vector3.ZERO
	var looks := board.looks as MeshInstance3D
	for i in looks.mesh.get_surface_count():
		for point: Vector3 in looks.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			if (stands * point).y < (stands * tail).y:
				tail = point
	var heard := []
	var listen := func(n: Node) -> void:
		if n is AudioStreamPlayer3D and n.stream and not n.stream.resource_path.contains("bell"):   # the front door's rings by itself
			heard.append([n.stream.resource_path.get_file(), n.volume_db])
	t.get_tree().node_added.connect(listen)
	var wield := func(high: float) -> void:
		t.left.global_transform = Transform3D(stands, at(1.0, 1.2, high) - stands * tail) * board._grip.affine_inverse()
	Haptics.recording = true
	var loud := []
	for fast: float in [1.0, 2.0, 4.0]:
		var from: float = board.body.global_transform.translated_local(tail).origin.y - at(0, 0, 0).y
		for i in 30:
			wield.call(lerpf(from, 0.25, (i + 1) / 30.0))
			await t.get_tree().physics_frame
		await t._frames(10)
		heard.clear()
		Haptics.clear_recorded()
		var high := 0.25
		var speed := 0.0
		while high > -0.05:
			speed = minf(speed + 40.0 / 72.0, fast)
			high -= speed / 72.0
			wield.call(high)
			await t.get_tree().physics_frame
		await t._frames(6)
		var under := (at(0, 0, 0).y - board.body.global_transform.translated_local(tail).origin.y) * 1000.0
		var felt := Haptics.recorded.any(func(one: Dictionary) -> bool: return one.hand == t.left)
		t.check("the tail slapped on the floor at %.0f m/s: one sound %s, it stops there (%.1f mm under) and the hand feels it" % [fast, heard, under],
				heard.size() == 1 and heard[0][0].begins_with("knock_cloth") and under < 4.0 and felt)
		loud.append(heard[0][1] if heard else NAN)
	t.check("and the harder, the louder (%s dB)" % [loud], loud[0] < loud[1] and loud[1] < loud[2])
	Haptics.recording = false
	t.get_tree().node_added.disconnect(listen)
	await t._grip(t.left, false)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.4, 0.3))
	await t._frames(40)


# A knock that sets the board moving: a foot, a thrown ball.
func _push(board: Carried, velocity: Vector3) -> void:
	board.hit.emit(null, board.body.global_position, velocity.length())
	board.body.sleeping = false
	board.body.linear_velocity = velocity


# Put the board on the floor at a point, the right way up or upside down, still. Gives back where it is.
func _put_down(board: Carried, floor_point: Vector3, upside_down: bool) -> Vector3:
	board.body.freeze = false
	var turn := Basis(Vector3.RIGHT, PI) if upside_down else Basis.IDENTITY
	var lift := (board.box.size.y if upside_down else 0.0) + 0.005
	board.body.global_transform = Transform3D(turn, floor_point + Vector3(0, lift, 0) - turn * Vector3(board.box.get_center().x, board.box.position.y, board.box.get_center().z))
	board.body.linear_velocity = Vector3.ZERO
	board.body.angular_velocity = Vector3.ZERO
	return board.body.global_position


# The bat leaning in the corner is picked up.
func _bat(t: Node) -> void:
	var bat: Carried = t._holdable("Loose bat", ROOM)
	t.check("the bat is a loose thing, wood", bat != null and bat.kind == Matter.KINDS.wood)
	if bat == null:
		return
	var grip := bat.body.global_transform * bat.box.get_center()
	await t._go(t.left, grip + Vector3(-0.3, 0.1, 0))
	await t._go(t.left, grip)
	await t._grip(t.left, true)
	t.check("a hand takes the bat", bat.holder == t.left)
	await t._go(t.left, grip + Vector3(-0.5, 0.5, 0), 30)
	await t._frames(10)
	var held := bat.body.global_transform * bat.box.get_center()   # where the hand took it: its foot rises less, the more upright it hangs
	t.check("and lifts it (%.2f m)" % (held.y - grip.y), held.y - grip.y > 0.3)
	await _grip_off_bat(t)


func _grip_off_bat(t: Node) -> void:
	await t._grip(t.left, false)
	await t._frames(60)
	await t._go(t.left, t.left.global_position + Vector3(-0.3, 0.3, 0))


# Bart's slingshot loads a marble one-handed with the top thumb button, stretches its rubber bands to the
# off-hand, and launches on release, a dozen times; dropped and tidied, its pouch and bands stay on it.
# Swinging Bart's bat cracks the yellow toy ball across the room.
func _slingshot_and_batting(t: Node) -> void:
	t.app.player.spawn(at(1.5, 1.8, 0.0), 0.0)
	await t._frames(6)
	var sling_b: Node = _mine(t, "slingshot")
	var sling_c: Carried = t._holdable("Loose slingshot", ROOM)
	t.check("Bart's slingshot has its elastic launch behaviour", sling_b != null and sling_c != null)
	if sling_b and sling_c:
		var s_at := sling_c.body.global_transform * sling_c.box.get_center()
		# The bat lies close by, in its place or where it was dropped, and a hand takes the nearest thing: with
		# the controller put at the slingshot's middle, its reach can find the bat first. Lay the bat aside, 0.8 m
		# west, while the slingshot is tested; it goes back in its place for the batting after.
		var bat_aside: Carried = t._holdable("Loose bat", ROOM)
		if bat_aside:
			bat_aside.tidy()
			await t._frames(2)
			bat_aside.body.global_position += Vector3(-0.8, 0, 0)
			await t._frames(2)
		await t._go(t.left, s_at + Vector3(0, 0.35, 0))
		await t._go(t.left, s_at)
		await t._grip(t.left, true)
		var hold_at := at(1.6, 2.2, 1.15)
		# The dropped fork can land beside the toy box. Lift clear of its lid
		# before moving across the room, just as when taking the toys out.
		await t._go(t.left, Vector3(s_at.x, hold_at.y, s_at.z), 28)
		await t._go(t.left, hold_at, 16)
		await t._frames(6)
		t.check("the hand still holds the slingshot before loading", sling_c.holder == t.left)
		t.thumbing[t.left] = true
		await t._frames(3)
		t.thumbing[t.left] = false
		await t._frames(2)
		t.check("tapping the holding hand's top thumb button pops a marble into the slingshot pouch",
				sling_b.loaded_item != null and not sling_b.marbles.is_empty())
		var marble: Carried = sling_b.loaded_item
		var pouch_pt: Vector3 = sling_b._pouch_node.global_position
		await t._go(t.right, pouch_pt, 8)
		await t._grip(t.right, true)
		t.check("the off-hand pinches the slingshot's leather pouch", sling_b.pouch_grip.holder == t.right)
		await t._go(t.right, pouch_pt + Vector3(0.0, -0.04, 0.36), 14)
		await t._frames(4)
		await t._grip(t.right, false)
		await t._frames(4)
		t.check("releasing the drawn pouch twangs the bands and launches the marble fast (shots=%d, %.1f m/s)" % [sling_b.shots, marble.body.linear_velocity.length() if marble else 0.0],
				sling_b.shots == 1 and marble != null and marble.body.linear_velocity.length() > 6.0)
		# More shots than it has marbles: the first ones fired come back to the pouch. Nothing is made for a
		# shot, so no outline is added (or left behind by a marble taken away).
		var made_before: int = sling_b.get_child_count()
		var ink_before: int = t.app.house.ink_nodes.size()
		for i in sling_b.MAX_MARBLES + 1:
			await t._go(t.right, at(1.9, 1.9, 1.0), 6)
			t.thumbing[t.left] = true
			await t._frames(3)
			t.thumbing[t.left] = false
			await t._frames(2)
			var at_pouch: Vector3 = sling_b._pouch_node.global_position
			await t._go(t.right, at_pouch, 8)
			await t._grip(t.right, true)
			await t._go(t.right, at_pouch + Vector3(0.0, -0.04, 0.36), 14)
			await t._frames(2)
			await t._grip(t.right, false)
			await t._frames(4)
		t.check("%d shots in all, with %d marbles taken in turn: nothing made, no outline added (%d things, was %d; %d outlines, was %d)" % [
				sling_b.shots, sling_b.marbles.size(), sling_b.get_child_count(), made_before, t.app.house.ink_nodes.size(), ink_before],
				sling_b.shots == sling_b.MAX_MARBLES + 2 and sling_b.marbles.size() == sling_b.MAX_MARBLES
				and sling_b.get_child_count() == made_before and t.app.house.ink_nodes.size() == ink_before)
		await t._grip(t.left, false)
		await t._frames(40)
		t.check("dropped, the slingshot takes its pouch and bands down with it (%s)" % _sling_strays(sling_b), _sling_strays(sling_b) == "")
		# "Tidy the room" now, not only at the end: a dozen marbles about the room (one may knock the desk
		# lamp's plug out of the wall) would spoil the tests after this one.
		t.app.house.tidy()
		await t._frames(30)
		var out := sling_b.get_children().filter(func(m: Node) -> bool: return m is RigidBody3D and (m as RigidBody3D).is_visible_in_tree())
		t.check("tidying puts the slingshot's marbles away, its pouch and bands back on it (%d marbles still out%s)" % [
				out.size(), "; " + _sling_strays(sling_b) if _sling_strays(sling_b) else ""],
				out.is_empty() and sling_b.marbles.is_empty() and _sling_strays(sling_b) == "")

	var bat_b: Node = _mine(t, "bat")
	var bat_c: Carried = t._holdable("Loose bat", ROOM)
	var ball_c: Carried = t._holdable("Loose toy ball", ROOM)
	t.check("Bart's wooden bat has its batting behaviour", bat_b != null and bat_c != null and ball_c != null)
	if bat_b and bat_c and ball_c:
		bat_c.tidy()   # back in its place from where the slingshot's test laid it
		await t._frames(2)
		var tee := at(1.55, 2.10, 0.95)
		await t._go(t.left, bat_c.body.global_transform * bat_c.box.get_center(), 8)
		await t._grip(t.left, true)
		await t._go(t.left, tee + Vector3(0.36, 0.0, 0.0), 12)
		await t._frames(6)
		var hits_before: int = bat_b.hits
		ball_c.body.freeze = false
		ball_c.body.sleeping = false
		ball_c.body.gravity_scale = 0.0
		ball_c.body.linear_velocity = Vector3.ZERO
		ball_c.body.global_position = tee - ball_c.body.global_basis * ball_c.box.get_center()
		await t._go(t.left, tee + Vector3(-0.38, 0.02, 0.0), 6)
		await t._frames(4)
		ball_c.body.gravity_scale = 1.0
		t.check("swinging Bart's bat through the ball cracks it across the room (hits=%d, %.1f m/s)" % [bat_b.hits - hits_before, ball_c.body.linear_velocity.length()],
				bat_b.hits > hits_before and ball_c.body.linear_velocity.length() > 3.0)
		await t._grip(t.left, false)
		await t._frames(10)
	t.app.player.spawn(t.app.house.spawn_at, t.app.house.spawn_yaw)
	await t._frames(4)


func _lamp(t: Node) -> void:
	var lamp: Node = _mine(t, "lamp", "desk lamp")
	var button: PushButton = t._button("moving lamp button", ROOM)
	t.check("the desk lamp has a button, and starts off", lamp != null and button != null and not lamp.on)
	if lamp == null or button == null:
		return
	await t._press(button)
	t.check("pressing its button lights it", lamp.on)
	await t._press(button)
	t.check("pressing it again puts it out", not lamp.on)
	await t._press(button)   # left on, for tidying to put out


func _closet(t: Node) -> void:
	var door: Hinge = t._holdable("closet door 1", ROOM)
	t.check("the closet has a door on a hinge", door != null)
	if door == null:
		return
	var box: AABB = door.part.global_transform * (door.part as MeshInstance3D).mesh.get_aabb()
	t.check("the shut closet door covers its hole, 80 by 205 cm, up to the skirting beside it (%.3f by %.3f m)" % [box.size.x, box.size.y],
			box.size.x > 0.78 and box.size.y > 2.04)
	var hinge_x: float = door.get("_pivot").x
	var handle := Vector3(box.end.x - 0.06 if absf(box.end.x - hinge_x) > absf(box.position.x - hinge_x) else box.position.x + 0.06, at(0, 0, 1.0).y, box.position.z)
	await t._go(t.left, handle + Vector3(0, 0, -0.3))
	await t._go(t.left, handle)
	await t._grip(t.left, true)
	t.check("a hand takes the closet door", door.holder == t.left)
	await t._swing(t.left, door, handle, 70)
	await t._grip(t.left, false)
	await t._frames(20)
	t.check("the closet door swings open (%.0f degrees)" % rad_to_deg(door.angle()), rad_to_deg(door.angle()) > 55)
	await t._go(t.left, t.left.global_position + Vector3(0, 0.3, -0.3))


# "Tidy the room" puts back what the tests above left about.
func _tidy(t: Node) -> void:
	t.app.house.tidy()
	await t._frames(30)
	for n in ["Loose tank", "Loose slingshot", "Loose toy ball", "Loose bat", "Loose skateboard", "Loose comic book"]:
		var thing: Carried = t._holdable(n, ROOM)
		if thing:
			t.check("tidying puts the %s back" % n.trim_prefix("Loose "),
					thing.body.freeze and thing.body.global_transform.origin.distance_to(thing.get("_home").origin) < 0.001)
	var lid: Hinge = t._holdable("moving toy box lid", ROOM)
	if lid:
		t.check("tidying shuts the toy box", absf(lid.angle()) < 0.001)
	var drawer: Slide = t._holdable("desk pedestal north drawer 1", ROOM)
	if drawer:
		t.check("tidying shuts the desk drawers", drawer.offset() < 0.001)
	var lamp: Node = _mine(t, "lamp", "desk lamp")
	if lamp:
		t.check("tidying puts the desk lamp out", not lamp.on)
	var sk: Node = _mine(t, "skateboard")
	var chest: Node = _mine(t, "toy_chest")
	if sk and chest:
		t.check("tidied, the skateboard and the toy box do no work each frame", not sk.is_physics_processing() and not chest.is_physics_processing())


# What of the slingshot's pouch and bands is not on it, at rest: the pouch between the fork tips, each band
# from its tip to the pouch. And any outline of its things filed apart from its part with the room view,
# which would be left drawn when its part is put out of sight. "" when all is as it should be.
static func _sling_strays(s: Node) -> String:
	var prop: Node3D = s.prop
	var rest := prop.to_global(s._pouch_rest_local)
	var out := []
	var off: float = (s._pouch_node as Node3D).global_position.distance_to(rest)
	if off > 0.005:
		out.append("pouch %.2f m off" % off)
	for band: Array in [[s._band_l, s._fork_l_local], [s._band_r, s._fork_r_local]]:
		var mi: MeshInstance3D = band[0]
		var gap := maxf((mi.global_transform * Vector3(0, -0.5, 0)).distance_to(prop.to_global(band[1])),
				(mi.global_transform * Vector3(0, 0.5, 0)).distance_to(rest))
		if gap > 0.005:
			out.append("%s %.2f m off" % [mi.name, gap])
	for ink: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false) + s.find_children("*", "MeshInstance3D", true, false):
		var part := ink.get_parent()
		var is_ink: bool = ink.material_override == s.app.house.ink_material or ink.material_override == s.app.house.line_material
		if is_ink and part is MeshInstance3D and ink.has_meta("room_view") != part.has_meta("room_view"):
			out.append("outline of %s drawn apart from it" % part.name)
	return ", ".join(out)


# This room's behaviour of that script, and on that prop if it says which prop it runs.
func _mine(t: Node, script: String, prop_name := "") -> Node:
	for b: Node in t.app.house.behaviours:
		var prop = b.get("prop")
		if b.get_script().resource_path == "res://behaviours/%s.gd" % script and b.get_meta("room").name == ROOM \
				and (prop_name == "" or (prop is Node and prop.name == prop_name)):
			return b
	return null


# The poster over the bed answers a knuckle, once the knock is over. The rest of the same knock doesn't stop it, a
# later one does. In the dark it has something else to say.
func _poster(t: Node) -> void:
	var poster: Node = t._behaviour("knock_answer (krusty poster)")
	t.check("the poster has its behaviour", poster != null)
	if poster == null:
		return
	var picture := t.app.house.get_node(ROOM).find_child("krusty poster", true, false) as MeshInstance3D
	var face := picture.global_transform * picture.get_aabb().get_center()
	var room: Node3D = t.app.house.get_node(ROOM)
	t.app.player.spawn(face + Vector3(1.0, 0, 0) - Vector3(0, face.y - OFFSET.z, 0), PI / 2)
	await _rap(t, face, Vector3.RIGHT)
	t.check("without episodes a knock on it is only a knock", poster._rapped_at > 0.0 and not poster.voice.talking() and not poster.dark.talking())
	poster.voice.lend([CLIP, CLIP])
	poster.dark.lend([CLIP])
	poster.tidy()
	await _rap(t, face, Vector3.RIGHT)
	t.check("with them it is about to speak, after the knock", poster.voice.talking() and not poster.voice.player.playing)
	t.check("and speaks from where it hangs", await _begins(t, poster.voice, 1) and poster.voice.player.global_position.distance_to(face) < 0.05)
	poster._rapped_at = Time.get_ticks_msec() / 1000.0
	await _rap(t, face, Vector3.RIGHT)
	t.check("the end of the same knock doesn't stop it", poster.voice.talking())
	poster._rapped_at = -10.0
	await _rap(t, face, Vector3.RIGHT)
	t.check("another knock does", not poster.voice.talking() and await _quiet(t, poster.voice))
	poster._rapped_at = -10.0
	await _rap(t, face, Vector3.RIGHT)
	t.check("the next brings the next line", await _begins(t, poster.voice, 2) and await _quiet(t, poster.voice))
	t.app.house.light(room, false)
	poster._rapped_at = -10.0
	await _rap(t, face, Vector3.RIGHT)
	t.check("in the dark it tells the other one", not poster.voice.talking() and await _begins(t, poster.dark, 1) and await _quiet(t, poster.dark))
	poster.dark._quiet_until = 0.0   # minutes later
	poster._rapped_at = -10.0
	await _rap(t, face, Vector3.RIGHT)
	t.check("but never twice running, however long you wait", not poster.dark.talking() and await _begins(t, poster.voice, 1) and await _quiet(t, poster.voice))
	poster._rapped_at = -10.0
	await _rap(t, face, Vector3.RIGHT)
	t.check("after a usual line it tells it again", await _begins(t, poster.dark, 1) and await _quiet(t, poster.dark))
	for line in [2, 1]:
		poster._rapped_at = -10.0
		await _rap(t, face, Vector3.RIGHT)
		t.check("right after it only the usual lines come (%d)" % line, not poster.dark.talking() and await _begins(t, poster.voice, line) and await _quiet(t, poster.voice))
	poster.dark._quiet_until = 0.0
	poster._rapped_at = -10.0
	await _rap(t, face, Vector3.RIGHT)
	await _begins(t, poster.dark, 1)
	t.app.house.light(room, true)
	poster.tidy()
	t.check("tidying silences it", not poster.dark.talking() and await _quiet(t, poster.dark))
	t.app.player.clear_singe()   # as tidying the whole house does
	t.check("after tidying each hand still raps with its finger, not with the air before it",
			[t.left, t.right].all(func(hand: XRController3D) -> bool: return is_instance_valid(t.app.player._surface_knocks[hand].finger)))
	poster.voice.lend([])
	poster.dark.lend([])


# A knuckle comes at a point from `out` and crosses it, as the hand does (lib/surface_knocks.gd).
func _rap(t: Node, face: Vector3, out: Vector3) -> void:
	var hand := SurfaceKnocks.new()
	var space: PhysicsDirectSpaceState3D = t.app.house.get_world_3d().direct_space_state
	for i in 6:
		hand.step(space, Transform3D.IDENTITY, face + out * (0.06 - 0.02 * i), 1.0 / 90.0)
	await t._frames(2)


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
