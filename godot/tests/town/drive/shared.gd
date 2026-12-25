# The shared parts of driving, with the town's own player: carried in a seat, out of it again, the hands
# you see, what you hold, recentring, the mouse while you drive, and a car's own leaves on a base that moves.
# What needs no player is in tests/test_interact.gd (_ride_checks).
# --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/drive/shared.gd
extends "res://tests/town/drive/hands.gd"

const CarTrim := preload("res://lib/car_trim.gd")
const SKY := Vector3(60, 60, 0)   # nothing to drive into up here
const EYE := Vector3(-0.4, 1.1, -0.1)

var _cart: Cart
var _placed := 0
var _mouse: Array[Callable] = []   # the mouse's own way to squeeze and pull, given back for its checks


# Stands in for a car. First in the physics step it moves itself, its wall and you.
class Cart extends Node3D:
	var rider: Player
	var speed := 0.0
	var bends := true
	var yaw := 0.0
	var gone := 0.0

	func _init() -> void:
		process_physics_priority = -101

	func _physics_process(dt: float) -> void:
		if bends:
			yaw += 0.78 * sin(gone * 0.25) * dt
		gone += speed * dt
		go(Transform3D(Basis(Vector3.UP, yaw), position - Basis(Vector3.UP, yaw).z * speed * dt))

	func go(pose: Transform3D) -> void:
		global_transform = pose
		for body: Node3D in find_children("*", "CollisionObject3D", true, false):   # else the physics hears of it a step late
			body.force_update_transform()
		rider.ride(pose, pose * EYE)


func run(the_app: Node) -> void:
	_mouse = [the_app.grabber.squeeze, the_app.grabber.trigger]
	await _begin(the_app)
	player.placed.connect(func() -> void: _placed += 1)
	_cart = Cart.new()
	_cart.rider = player
	add_child(_cart)
	_cart.set_physics_process(false)
	await _carried()
	await _finger_at_speed()
	await _out_of_the_seat()
	await _real_leaves()
	await _mouse_while_driving()
	await _mouse_at_speed()
	await _done()


# Which way your eyes look, across the floor.
func _facing() -> float:
	var ahead := -player.head.global_basis.z
	return atan2(-ahead.x, -ahead.z)


func _sit(yaw: float) -> void:
	_cart.yaw = yaw
	_cart.gone = 0.0
	_cart.global_transform = Transform3D(Basis(Vector3.UP, yaw), SKY)
	await player.sit(_cart.global_transform * EYE, yaw, SKY)
	player.ride_from(_cart.global_transform)


# Drives, and says what was over the limit.
func _drive(speed: float, metres: float, limits: Dictionary) -> Array:
	_cart.speed = speed
	var from := _cart.gone
	player.ride_on = true
	_cart.set_physics_process(true)
	await _frames(1)
	meter_start()
	for i in 4000:
		if _cart.gone - from >= metres:
			break
		await get_tree().physics_frame
	var over := meter_stop(limits)
	_cart.set_physics_process(false)
	player.ride_on = false
	return over


func _carried() -> void:
	player.head.rotation.y = 0.5   # nobody sits down looking straight ahead
	_placed = 0
	await _sit(0.8)
	_check(_placed == 1 and player.seated and is_equal_approx(player.seat_yaw, 0.8), "sitting down says placed once, and the seat faces %.2f" % player.seat_yaw)
	_check(absf(angle_difference(_facing(), 0.8)) < 0.001, "and so do you, %.2f" % _facing())
	var over := await _drive(8.0, 50.0, {"drift": 0.01, "tilt": 0.01, "hands": 0.002, "turn": 46.0})
	_check(over.is_empty() and player.seated, "carried 50 m through bends, the eye %.4f m from the seat's, the hands %.4f m from the real ones, turned at %.0f degrees a second %s" % [_worst.drift, _worst.hands, _worst.turn, over])
	_check(absf(angle_difference(player.seat_yaw, _cart.yaw)) < 0.001 and absf(angle_difference(_facing(), _cart.yaw)) < 0.001, "and the seat and you still face the way it goes")

	# A wall of the cabin right beside an empty hand in the lap.
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.HAND_WORLD
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.04, 0.6, 1.2)
	wall.add_child(shape)
	_cart.add_child(wall)
	wall.global_transform = Transform3D(right.global_basis, right.global_transform * Vector3(0.10, 0, 0))
	await _frames(20)
	_check(Hands.collision_hand(right).global_position.distance_to(right.global_position) < 0.002, "the hand rests free beside the wall")
	over = await _drive(12.0, 50.0, {"drift": 0.01, "hands": 0.002})
	_check(over.is_empty(), "at 12 m/s the empty hands stay on the real ones, one beside a wall (%.4f m) %s" % [_worst.hands, over])
	wall.free()

	# Leaning, while it moves.
	player.ride_on = true
	player.head.position.x += 0.8
	await _frames(10)
	_check(player.seated and not player._changing, "leaning out of a moving car does not stand you up")
	player.head.position.x -= 0.8
	player.ride_on = false

	await _recentred_at_speed()
	await _held_at_speed()

	# 10,000 steps far from the middle of the town. The origin's place in the car must be the same after them.
	var pose := Transform3D(Basis(Vector3.UP, 0.3), Vector3(250, 60, 40))
	_cart.go(pose)
	var place := pose.affine_inverse() * player.global_transform
	for i in 10000:
		var yaw := 0.3 + 0.6 * sin(i * 0.004)
		pose = Transform3D(Basis(Vector3.UP, yaw), pose.origin + Vector3(0.05 * sin(i * 0.01), 0, 0.1 * cos(i * 0.007)))
		_cart.go(pose)
	var now := pose.affine_inverse() * player.global_transform
	_check(now.origin.distance_to(place.origin) < 0.0005, "10,000 steps round x %.0f later you sit where you sat, %.3f mm off" % [pose.origin.x, now.origin.distance_to(place.origin) * 1000])
	_check(absf(player.body.global_basis.determinant() - 1.0) < 0.00001, "and your body has kept its size (%.5f)" % player.body.global_basis.determinant())


# Holding the Meta button in a seat: another place and way of your head in the real room, and the seat takes you back.
func _recentred_at_speed() -> void:
	for speed: float in [0.0, 12.0]:
		player.head.position += Vector3(0.3, -0.25, 0.2)
		player.head.rotation.y += 1.1
		_placed = 0
		_cart.speed = speed
		player.ride_on = speed > 0.0
		_cart.set_physics_process(speed > 0.0)
		app._recentred()
		await get_tree().create_timer(0.3).timeout
		await _frames(2)
		_cart.set_physics_process(false)
		player.ride_on = false
		var off := player.head.global_position.distance_to(player.seat_eye)
		var turned := rad_to_deg(absf(angle_difference(_facing(), _cart.yaw)))
		_check(player.seated and not player._changing and _placed == 1 and off < 0.01 and turned < 1.0,
				"recentred in the seat at %.0f m/s: still seated, eye %.4f m off, facing %.2f degrees off" % [speed, off, turned])


# A can in the hand. From here on the hands are controllers with a grip.
func _held_at_speed() -> void:
	await _trackers()
	var can := RigidBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.06, 0.12, 0.06)
	can.add_child(shape)
	add_child(can)
	var thing := Carried.new()
	thing.box = AABB(Vector3(-0.03, -0.06, -0.03), Vector3(0.06, 0.12, 0.06))
	can.add_child(thing)
	can.global_transform = left.global_transform
	await _frames(3)
	await _control(left, "grip", 1.0)
	_check(thing.holder == left, "a hand takes a can")
	await _frames(10)
	var place := left.global_transform.affine_inverse() * can.global_transform
	var off := 0.0
	_cart.speed = 12.0
	_cart.set_physics_process(true)
	player.ride_on = true
	for i in 216:
		await get_tree().physics_frame
		off = maxf(off, (left.global_transform.affine_inverse() * can.global_transform).origin.distance_to(place.origin))
		if i == 40:   # the first squeeze opens at full speed: it stays in the resting hand
			(trackers[left] as XRControllerTracker).set_input("grip", 0.0)
	_check(off < 0.005, "three seconds at 12 m/s through bends, the can is %.4f m off at most" % off)
	_check(thing.holder == left and app.grabber.is_latched(left), "and the grip that opened at 12 m/s has not thrown it")
	_cart.bends = false
	await _control(left, "grip", 1.0)   # the click that frees it
	await _frames(18)
	var slip := can.linear_velocity + _cart.basis.z * 12.0
	_check(thing.holder == null and Vector2(slip.x, slip.z).length() < 0.6 and slip.y < -1.0,
			"let go at 12 m/s it falls beside the hand, not behind the car (%.2f m/s slower, falling at %.1f)" % [Vector2(slip.x, slip.z).length(), -slip.y])
	_cart.set_physics_process(false)
	_cart.bends = true
	player.ride_on = false
	await _control(left, "grip", 0.0)
	can.free()


# A button to press, straight in front of whoever looks along its parent's -z.
func _button_on(base: Node3D, at: Vector3) -> PushButton:
	var key := MeshInstance3D.new()
	key.mesh = BoxMesh.new()
	key.mesh.size = Vector3(0.06, 0.06, 0.03)
	key.position = at
	base.add_child(key)
	return CarTrim.button(key, 0.01)


# A finger on a button of a car that moves. A headset on a PC runs two steps to a picture (main.gd, _pc_rate), and
# each carries hand and button on: a button that is told where the finger was a step ago is missed.
func _finger_at_speed() -> void:
	player.head.rotation = Vector3.ZERO   # first: the seat turns you by it, and the hand must come straight at the button
	await _sit(0.0)
	_cart.bends = false
	var button := _button_on(_cart, EYE + Vector3(0.15, -0.25, -0.45))
	var pressed := []
	button.pressed.connect(func(_hand: XRController3D) -> void: pressed.append(1))
	right.basis = Basis.IDENTITY
	right.global_position = button._out_at() + Vector3(0, 0, 0.35)
	await _frames(60)
	for i in 120:   # the finger comes out as the hand comes near, so its tip is led there bit by bit
		right.global_position += (button._out_at() + button._into * 0.012 - Hands.fingertip(right)) * 0.3
		await get_tree().physics_frame
	var home := right.position
	var off := home + Vector3(0, 0, 0.14)
	await _reach(off)
	player.ride_on = true
	_cart.set_physics_process(true)
	for hz: int in [72, 144]:
		Engine.physics_ticks_per_second = hz
		for speed: float in [6.0, 12.0]:
			_cart.speed = speed
			await _frames(20)
			var got := []
			var late := 0.0
			for n in 4:
				pressed.clear()
				await _reach(home)
				for tip: Array in PushButton.tips():
					if is_same(tip[2], right):
						late = maxf(late, (tip[0] as Vector3).distance_to(Hands.fingertip(right)))
				await _reach(off)
				got.append(pressed.size())
			_check(got == [1, 1, 1, 1] and late < 0.001, "%d steps to 72 pictures, %.0f m/s: a finger presses a button of the car once each time %s, and it is told where the finger is (%.3f m off)" % [hz, speed, got, late])
	Engine.physics_ticks_per_second = 72
	_cart.set_physics_process(false)
	_cart.bends = true
	player.ride_on = false
	button.part.free()


# The right hand goes there beside you in a quarter of a second, and stays as long.
func _reach(to: Vector3) -> void:
	var from := right.position
	var steps := Engine.physics_ticks_per_second / 4
	for i in steps:
		right.position = from.lerp(to, (i + 1.0) / steps)
		await get_tree().physics_frame
	await _frames(steps)


# Up from the seat a ride away from where you sat down: sent home (Y, Tidy), and by standing up.
func _out_of_the_seat() -> void:
	var home: Vector3 = app.destinations.home
	home.y = player._floor_under(home)
	player.head.position = Vector3(0, Player.EYE_HEIGHT, 0)
	player.spawn(home, 0.0)
	await _frames(72)
	var stands := player.head.global_position.y - player.body.global_position.y
	print("     standing, the eye is %.3f m over the feet" % stands)
	for later: int in [1, 72]:
		await _sit(-0.6)
		player.head.rotation.y = 0.4
		await _drive(12.0, 50.0, {})
		_placed = 0
		player.spawn(home, 0.7)
		await get_tree().physics_frame
		for i in later:
			await get_tree().physics_frame
		var feet := player.body.global_position.distance_to(home)
		var eyes := player.head.global_position.y - home.y
		_check(feet < 0.01 and absf(eyes - stands) < 0.01 and _placed == 1,
				"sent home out of the seat, %d steps later: feet %.4f m off, eyes at %.2f m" % [later, feet, eyes])
		_check(rad_to_deg(absf(angle_difference(_facing(), 0.7))) < 1.0, "and facing the way asked for (%.2f)" % _facing())
		_check(player.body.enabled and not player.seated and not player._changing, "on your feet")
	await _sit(0.0)
	await _drive(12.0, 20.0, {})
	player.stand_where(home + Vector3(0.5, 0, 0))
	_placed = 0
	await player.stand()
	await _frames(20)
	var off := player.head.global_position - home - Vector3(0.5, 0, 0)
	_check(_placed == 1 and Vector2(off.x, off.z).length() < 0.01 and absf(player.head.global_position.y - player.body.global_position.y - stands) < 0.02,
			"standing up puts you where stand_where said (%.3f m off)" % Vector2(off.x, off.z).length())


# The pink sedan's own door, trunk and glove box, hung on a base as the driven car will have it.
func _real_leaves() -> void:
	var car: Node = null
	for b: Node in app.house.behaviours:
		if String(b.name).begins_with("homers_car"):
			car = b
	var prop: Node3D = car.prop
	var door: Door = _named(car.doors, "front left")
	app.grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return squeezing.get(c, false)
	trackers.clear()   # back to the short way: these leaves are taken by their edges
	for c: XRController3D in [left, right]:
		XRServer.remove_tracker(XRServer.get_tracker(c.tracker))

	# From the driver's seat you pull the door shut. Your body is off, and stands where it was put: here in the way.
	player.spawn(prop.global_transform * Vector3(-1.9, 0, -0.2), prop.global_rotation.y)
	await _frames(30)
	var top := door.high if door.high > -door.low else door.low
	door.set_angle(top * 0.9)
	await _frames(3)
	await player.sit(prop.global_transform * car.DRIVER_EYE_LOCAL, prop.global_rotation.y, prop.global_transform * car.DRIVER_STAND_LOCAL)
	var handle: Vector3 = door.knobs[0].global_position
	var in_the_way := door._pivot + Basis(door._axis, -top * 0.5) * (handle - door._pivot)
	player.body.global_position = Vector3(in_the_way.x, player.body.global_position.y, in_the_way.z)
	await _go(left, handle)
	await _grip(left, true)
	_check(door.holder == left, "from the seat a hand has the open door by its handle")
	await _swing(left, door, handle, -rad_to_deg(door.angle()))
	await _grip(left, false)
	await _frames(40)
	_check(door.body.freeze and door.angle() == 0.0, "and pulls it shut past the body that is switched off (at %.1f degrees)" % rad_to_deg(door.angle()))
	await player.stand()

	# The base, and the three leaves on it.
	var solids: Node3D = app.house._solids
	var base := RigidBody3D.new()
	base.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	base.freeze = true
	base.collision_layer = 0
	base.collision_mask = 0
	solids.add_child(base)
	base.global_transform = prop.global_transform
	var glove: Hinge = car.dashboard.glove_box
	glove.body.reparent(solids)
	glove._joint.reparent(solids)
	for child: Node in glove.body.get_children():
		if child is RemoteTransform3D:
			child.remote_path = child.get_path_to(glove.part)
	var leaves: Array[Hinge] = [door, _named(car.lids, "trunk"), glove]
	for leaf in leaves:
		leaf.mount_on(base)
	_keep_awake(car)
	for where: String in ["on a base", "100 m on and turned 90 degrees"]:
		player.spawn(base.global_transform * Vector3(0, -0.2, 5), 0.0)
		for leaf in leaves:
			var most := rad_to_deg(leaf.high if leaf.high > -leaf.low else leaf.low)
			var up := await _by_hand(leaf, most * 1.05)
			_check(absf(up.x - most) < 4.0 and absf(up.y - most) < 4.0, "%s: %s opens from shut to its stop, %.1f of %.0f, and rests at %.1f" % [where, leaf.part.name, up.x, most, up.y])
			var down := await _by_hand(leaf, 0.0)
			_check(leaf.body.freeze and down.y == 0.0, "%s: %s shuts and latches, at %.2f" % [where, leaf.part.name, down.y])
		if where == "on a base":
			var from := base.global_transform
			for i in 200:
				var part := (i + 1) / 200.0
				base.global_transform = Transform3D(Basis(Vector3.UP, PI / 2 * part) * from.basis, from.origin + Vector3(60, 60, 53) * part)
				prop.global_transform = base.global_transform
				for leaf in leaves:
					leaf.sync_mount()
				await get_tree().physics_frame
	await _shut_by_themselves(leaves)
	_far_out(base, leaves)


# As a car shuts them before it drives off.
func _shut_by_themselves(leaves: Array[Hinge]) -> void:
	var trunk := leaves[1]
	await _by_hand(trunk, 86.0)
	_check(trunk.body.freeze and trunk.angle() > deg_to_rad(80), "the trunk hangs on its support, frozen")
	var steps := await _swing_shut(trunk)
	_check(steps < 90 and trunk.angle() == 0.0, "from its support it swings shut and latches (%d steps)" % steps)
	for leaf in leaves:
		await _by_hand(leaf, 40.0 * signf(leaf.high + leaf.low))
		var from := rad_to_deg(leaf.angle())
		steps = await _swing_shut(leaf)
		_check(absf(from) > 30 and steps < 50 and leaf.angle() == 0.0, "%s swings shut from %.0f degrees and latches (%d steps)" % [leaf.part.name, from, steps])

	# A tall box in the trunk: it stands where the lid's edge would be at 30 degrees.
	await _by_hand(trunk, 86.0)
	var tall := StaticBody3D.new()
	tall.collision_layer = Layers.ITEMS
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3.ONE * 0.2
	tall.add_child(shape)
	add_child(tall)
	var middle: Vector3 = trunk.body.global_transform * trunk._box.get_center()
	tall.global_position = trunk._pivot + Basis(trunk._axis, deg_to_rad(30) - trunk.angle()) * (middle - trunk._pivot)
	steps = await _swing_shut(trunk)
	var stuck := trunk.angle()
	_check(steps == 200 and stuck > deg_to_rad(10), "a tall box in the way: it never says shut (%d steps, at %.0f degrees)" % [steps, rad_to_deg(stuck)])
	for i in 36:
		trunk.swing_shut(PI / 2)
		await get_tree().physics_frame
	_check(absf(trunk.angle() - stuck) < deg_to_rad(1), "and who asks sees that it gets no nearer (%.2f degrees in half a second)" % rad_to_deg(trunk.angle() - stuck))
	tall.free()
	steps = await _swing_shut(trunk)
	_check(steps < 90 and trunk.angle() == 0.0, "the box taken out, it shuts (%d steps)" % steps)


# Steps until a leaf says it is shut: 200 when it never does.
func _swing_shut(leaf: Hinge) -> int:
	for i in 200:
		if leaf.swing_shut(PI / 2):
			return i
		await get_tree().physics_frame
	return 200


# 10,000 steps far from the middle of the town, and slowly to a stop: nothing is added up, and nothing "nearly
# equal" is left behind.
func _far_out(base: RigidBody3D, leaves: Array[Hinge]) -> void:
	var shut_at: Array[Transform3D] = []
	for leaf in leaves:
		shut_at.append(base.global_transform.affine_inverse() * leaf.body.global_transform)
	var pose := Transform3D(Basis(Vector3.UP, 0.4), Vector3(250, 1, 20))
	for i in 10000:
		var pace := 8.0 / 72 * minf(1.0, (10000 - i) / 500.0)
		pose = Transform3D(Basis(Vector3.UP, 0.4 + 0.5 * sin(i * 0.003)), pose.origin + Vector3(0.1 * sin(i * 0.01), 0, cos(i * 0.007)) * pace)
		base.global_transform = pose
		for leaf in leaves:
			leaf.sync_mount()
	for n in leaves.size():
		var off := 0.0
		for i in 8:
			var corner := leaves[n]._box.get_endpoint(i)
			off = maxf(off, (leaves[n].body.global_transform * corner).distance_to(base.global_transform * shut_at[n] * corner))
		_check(off < 0.0001, "10,000 steps round x %.0f and a slow stop later %s is where the base says (%.3f mm off)" % [pose.origin.x, leaves[n].part.name, off * 1000])


func _named(leaves: Array, what: String) -> Hinge:
	for leaf: Hinge in leaves:
		if what in String(leaf.part.name):
			return leaf
	return null


# The car leaves its garage, and what works in a room rests when nobody is near. C3 gives it a room of its own.
func _keep_awake(car: Node) -> void:
	var view: Node = app.house.view
	for room: String in view._workers:
		var stay := []
		for w: Node in view._workers[room]:
			if w == car or car.is_ancestor_of(w) or car.prop.is_ancestor_of(w):
				w.process_mode = Node.PROCESS_MODE_INHERIT
			else:
				stay.append(w)
		view._workers[room] = stay


# A hand takes a leaf by the edge, goes round to `degrees` and lets go. Its angle in the hand, and after.
func _by_hand(leaf: Hinge, degrees: float) -> Vector2:
	var edge := _edge(leaf)
	right.global_position = edge
	await _frames(3)
	squeezing[right] = true
	app.grabber.take(right, leaf)
	await _swing(right, leaf, edge, degrees - rad_to_deg(leaf.angle()))
	var held := rad_to_deg(leaf.angle()) if leaf.holder else NAN
	await _grip(right, false)
	await _frames(5)
	right.global_position += Vector3.UP
	await _frames(60)
	return Vector2(held, rad_to_deg(leaf.angle()))


# On a screen, while you drive: the keys belong to the car, the mouse still looks, presses and takes.
func _mouse_while_driving() -> void:
	var travel: Node = app.travel
	app.grabber.squeeze = _mouse[0]
	app.grabber.trigger = _mouse[1]
	player.head.rotation = Vector3.ZERO
	player.spawn(app.destinations.home, 0.0)
	await _frames(20)
	var front := Node3D.new()
	add_child(front)
	front.global_transform = player.head.global_transform
	var button := _button_on(front, Vector3(0, 0, -0.6))
	var pressed := []
	button.pressed.connect(func(_hand: XRController3D) -> void: pressed.append(1))

	app.set_meta("town_driving", true)
	travel.driving_changed(true, "W  Push")
	_check(travel._hud.visible and travel._hint.text == "W  Push" and not travel._area.visible, "the hint line shows the keys of what you ride")
	var feet := player.body.global_position
	for code: Key in [KEY_W, KEY_1, KEY_SPACE, KEY_C]:
		_key(code, true)
		await _frames(12)
		_check(travel._keyboard.push == Vector2.ZERO and travel._jump == -1 and not travel._aiming and not travel._bridge, "%s neither walks, jumps, aims nor bridges" % OS.get_keycode_string(code))
		_key(code, false)
	_check(player.body.global_position.distance_to(feet) < 0.01, "you have not moved")
	var yaw := player.head.rotation.y
	var look := InputEventMouseMotion.new()
	look.relative = Vector2(100, 0)
	travel._input(look)
	_check(absf(player.head.rotation.y - yaw) > 0.1, "the mouse still looks")
	look.relative = Vector2(-100, 0)
	travel._input(look)
	_click(true)
	await _frames(12)
	_check(pressed.size() == 1 and not travel._grab, "a click on a button presses it, once (%d)" % pressed.size())
	_click(false)
	await _frames(12)
	button.part.free()
	var cube := RigidBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3.ONE * 0.1
	cube.add_child(shape)
	cube.gravity_scale = 0.0
	cube.collision_layer = Layers.ITEMS
	front.add_child(cube)
	cube.position = Vector3(0, 0, -0.6)
	var thing := Carried.new()
	thing.box = AABB(Vector3.ONE * -0.05, Vector3.ONE * 0.1)
	cube.add_child(thing)
	await _frames(3)
	_click(true)
	await _frames(12)
	_check(thing.holder == right, "a click on anything else takes it")
	_click(false)
	await _frames(12)
	_check(thing.holder == null, "and lets it go")
	_key(KEY_SLASH, true)
	_check(travel._hint.text == travel.HELP and "Car home" in travel.HELP, "/ shows all the keys, the car's too")
	_key(KEY_SLASH, true)
	_key(KEY_H, true)
	_check(not travel._hud.visible, "H hides them")
	_key(KEY_H, true)
	_check(travel._hud.visible, "and shows them")
	app.set_meta("town_driving", false)
	travel.driving_changed(false)
	_check(travel._hud.visible and travel._area.visible and travel._hint.text == travel.GUIDE, "out of the car, the walking keys are back")
	app.set_meta("town_driving", true)
	travel.driving_changed(true)
	_check(not travel._hud.visible, "without a hint, as in a car, everything is hidden")
	_key(KEY_SLASH, true)
	_check(travel._hud.visible and travel._hint.text == travel.HELP, "until you ask with /")
	_key(KEY_SLASH, true)
	_check(not travel._hud.visible, "and / hides it again")
	app.set_meta("town_driving", false)
	travel.driving_changed(false)
	front.free()


# The mouse on a button of a car that moves. 86 steps to 72 pictures is what 72 steps are on a screen of 60 Hz.
func _mouse_at_speed() -> void:
	await _sit(0.0)
	_cart.bends = false
	var button := _button_on(_cart, EYE + Vector3(0, 0, -0.6))
	var pressed := []
	button.pressed.connect(func(_hand: XRController3D) -> void: pressed.append(1))
	app.set_meta("town_driving", true)
	app.travel.driving_changed(true)
	player.ride_on = true
	_cart.set_physics_process(true)
	for hz: int in [72, 86, 144]:
		Engine.physics_ticks_per_second = hz
		for speed: float in [6.0, 12.0]:
			_cart.speed = speed
			await _frames(20)
			var got := []
			for n in 8:
				pressed.clear()
				_click(true)
				await _frames(12)
				_click(false)
				await _frames(25)
				got.append(pressed.size())
			_check(got.count(1) == 8, "%d steps to 72 pictures, %.0f m/s: a click on a button of the car presses it once each time %s" % [hz, speed, got])
	Engine.physics_ticks_per_second = 72
	_cart.set_physics_process(false)
	player.ride_on = false
	app.set_meta("town_driving", false)
	app.travel.driving_changed(false)
	button.part.free()
	await player.stand()


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _click(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	app.travel._input(event)
