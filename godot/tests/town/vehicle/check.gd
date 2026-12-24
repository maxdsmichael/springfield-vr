# Run headless with XR disabled. Let physics process the requests, including all space queries.
extends SceneTree

var errors := 0
var trackers := {}   # hand -> its fake controller


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, action: String) -> void:
	if not ok:
		push_error("Vehicle check failed at " + action)
		errors += 1


func _step() -> void:
	await physics_frame
	await physics_frame


func _hold(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


# The car moves before XR Tools moves the hands you see. So at speed they lie on your real ones.
func _hands(lot: Node) -> void:
	var car = lot.car
	var rig = lot.player
	rig.spawn(car.to_global(Vector3(-1.5, 0, 0)), PI)
	for i in 10:
		await physics_frame
	car.request_toggle()
	await _step()
	_check(car.driving, "entry for the hands")
	for c: XRController3D in rig.hands:
		c.position = rig.head.position + Vector3(-.2 if c == rig.left else .2, -.45, -.35)
	car.go(Transform3D(car.global_basis, Vector3(-18, 0, -5)))
	car.speed = 8.0
	_hold(KEY_W, true)
	var worst := 0.0
	var hands = load("res://lib/hands.gd")   # by name it would be read before the project's own names are known
	for i in 60:
		await physics_frame
		if i > 15:   # they came along from the door first
			for c: XRController3D in rig.hands:
				worst = maxf(worst, hands.collision_hand(c).global_position.distance_to(c.global_position))
	_hold(KEY_W, false)
	print("At %.1f m/s the seen hands are at most %.5f m off, at x %.1f" % [car.speed, worst, car.position.x])
	_check(car.speed > 7.9 and car.position.x > -14 and worst < .002, "the seen hands at speed")
	car.request_reset()
	await _step()


# Pushed .1 m into the end of the bay, straight and askew, as it drives here and as it drives in the town.
func _in_a_wall(car: Node3D) -> void:
	for hz: float in [72.0, 180.0]:
		for askew: float in [0.0, .04, -.04]:
			if hz > 100:
				car.use(car.FEEL.red)
			var stuck := Transform3D(Basis(Vector3.UP, -PI / 2 + askew), Vector3(12.88 + .1 - 2.265, 0, 0))
			car.go(stuck)
			car.speed = 0.0
			car._steer = 0.0
			_check(car._blocked(stuck), "it stands in the wall")
			for i in 60:
				car._drive(0, 1, 1.0 / hz)
			_check(car.global_transform.is_equal_approx(stuck), "no deeper into the wall")
			var quickest := 0.0
			for i in 3 * int(hz):
				if car._blocked(car.global_transform):
					quickest = maxf(quickest, absf(car.speed))
				car._drive(0, -1, 1.0 / hz)
			print("Out of the wall, askew %.2f, %.0f steps: at x %.2f, %.2f m/s at most while in it" % [askew, hz, car.position.x, quickest])
			_check(not car._blocked(car.global_transform) and car.position.x < 9 and quickest > 0 and quickest <= 1.0, "out of a wall backwards")


# With a row of FEEL every push grows, the brake wins over the gas, and it slows down for a tight bend. Its circles here pass
# close by walls, and it would slow for them, too. So it does not look ahead: tests/town/drive/soft.gd does that.
func _soft(car: Node3D) -> void:
	car._way.collision_mask = 0
	for row: String in car.FEEL:
		car.use(car.FEEL[row])
		car.go(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-20, 0, -5)))
		car.speed = 0.0
		car._steer = 0.0
		var most := 0.0
		var before := 0.0
		for i in 72:
			var was: float = car.speed
			car._drive(0, 1, 1.0 / 72)
			most = maxf(most, (car.speed - was) * 72 - before)
			before = (car.speed - was) * 72
		_check(car.speed > .8 and most < car.gas / car.soft / 72 + .001, row + ": a push grows")
		car.speed = 5.0
		for i in int(72 * (5.0 / car.brake + car.soft)):
			car._drive(0, 1, 1.0 / 72, 1.0)
		_check(car.speed == 0, row + ": the brake wins over the gas")
		car.go(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-20, 0, -5)))
		car.speed = 6.0
		var aside := 0.0
		for i in 72 * 3:
			var yaw: float = car.global_rotation.y
			car._drive(-1, 1, 1.0 / 72)
			aside = maxf(aside, absf(angle_difference(yaw, car.global_rotation.y)) * 72 * absf(car.speed))
		_check(aside < car.side + .01 and absf(car.speed - car._fits(-1)) < .05, "%s: %.2f m/s2 to the side at most, %.2f m/s in the bend" % [row, aside, car.speed])


func _control(c: XRController3D, what: String, value: Variant) -> void:
	trackers[c].set_input(what, value)
	await process_frame
	await process_frame


# Round the rim of the wheel, from `from` to `to` degrees, 0 at its right side. `off` metres outside it.
func _round(car: Node3D, c: XRController3D, from: float, to: float, steps: int, off := 0.0) -> void:
	for i in steps:
		var way := deg_to_rad(lerpf(from, to, float(i + 1) / steps))
		c.global_position = car._model.sprung.global_transform * car.wheel._rest * (Vector3(cos(way), sin(way), 0) * (.171 + off))
		await physics_frame


# The red car by hand: the right trigger is gas, the left one the brake, and each hand can do it all alone.
func _by_hand(lot: Node) -> void:
	var car = lot.car
	var rig = lot.player
	var grabber = lot.grabber
	for c: XRController3D in rig.hands:
		var tracker := XRControllerTracker.new()
		tracker.name = c.tracker
		tracker.type = XRServer.TRACKER_CONTROLLER
		tracker.hand = XRPositionalTracker.TRACKER_HAND_LEFT if c == rig.left else XRPositionalTracker.TRACKER_HAND_RIGHT
		XRServer.add_tracker(tracker)
		tracker.set_pose(c.pose, c.transform, Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
		trackers[c] = tracker
	await _step()
	car.request_reset()
	await _step()
	rig.spawn(car.to_global(Vector3(-1.5, 0, 0)), PI)
	for i in 10:
		await physics_frame
	await _round(car, rig.right, 0, 0, 1)
	await _control(rig.right, "grip", 1.0)
	_check(car.wheel.hands_on() == 0, "nobody takes the wheel from the street")
	await _control(rig.right, "grip", 0.0)
	await _control(rig.left, "ax_button", true)
	await _control(rig.left, "ax_button", false)
	await _step()
	_check(car.driving and grabber.resting.is_empty(), "X gets in, and no hand rests")
	var column: Transform3D = car._model.sprung.get_node("Column").transform

	await _round(car, rig.right, 0, 0, 2)
	await _control(rig.right, "trigger", .5)
	await _step()
	_check(car.wheel.hands_on() == 0 and car.speed == 0, "a trigger alone is no pedal")
	await _control(rig.right, "grip", 1.0)
	await _step()
	print("Half a trigger, and then the grip: gas %.3f, brake %.3f" % [car.ask.gas, car.ask.brake])
	_check(car.wheel.held_by(rig.right) and absf(car.ask.gas - .5) < .005 and car.ask.brake == 0 and car.speed > 0, "half a trigger is half the gas")
	await _control(rig.right, "trigger", 0.0)
	await _control(rig.right, "grip", 0.0)
	car.request_reset()
	await _step()

	for c: XRController3D in [rig.right, rig.left]:
		car.go(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-20, 0, 2)))
		car.speed = 0.0
		var side := 0.0 if c == rig.right else 180.0
		var who := "the right hand" if c == rig.right else "the left hand"
		await _round(car, c, side, side, 3)
		await _control(c, "grip", 1.0)
		await _control(c, "primary", Vector2(0, 1))
		for i in 72:
			await physics_frame
		_check(car.wheel.held_by(c) and car.speed > 1.0 and car.ask.stick == Vector2.ZERO, who + " alone starts it with its stick")
		var yaw: float = car.global_rotation.y
		await _round(car, c, side, side + 60, 40)
		var turned := rad_to_deg(car.wheel.angle)
		_check(absf(turned - 60) < .5 and absf(car._steer + car.wheel.angle / car.WHEEL_LOCK) < .02, "%s turns the wheel by 60 degrees, it is at %.2f" % [who, turned])
		_check(angle_difference(yaw, car.global_rotation.y) > .05, who + " steers to the left")
		_check(car._model.sprung.get_node("Column").transform == column and absf(car._model.steering.basis.get_euler().z - deg_to_rad(60)) < .01, "the wheel turns, its column does not")
		await _control(c, "primary", Vector2(0, -1))
		for i in 200:
			await physics_frame
		print("%s alone: turned by %.0f degrees, then %.2f m/s" % [who.capitalize(), rad_to_deg(angle_difference(yaw, car.global_rotation.y)), car.speed])
		_check(car.speed == 0 and car.wheel.held_by(c), who + " alone stops it, and it does not go back")
		await _control(c, "primary", Vector2.ZERO)
		# A, while it stands: back.
		await _control(rig.right, "ax_button", true)
		await _control(rig.right, "ax_button", false)
		await _control(c, "primary", Vector2(0, 1))
		for i in 30:
			await physics_frame
		_check(car.speed < -.3, who + " goes back after a tap on A")
		await _control(c, "primary", Vector2.ZERO)
		if c == rig.left:
			await _control(c, "trigger", 1.0)
			_check(car.ask.brake == 1.0 and car.ask.gas == 0, "the left trigger is the brake")
			await _control(c, "trigger", 0.0)
		while car.speed != 0:
			await physics_frame
		await _control(rig.right, "ax_button", true)
		await _control(rig.right, "ax_button", false)
		_check(car._gear == 1, "and forward again after another")
		await _control(c, "grip", 0.0)
		turned = car.wheel.angle
		await _step()
		_check(car.wheel.hands_on() == 0 and car.wheel.angle == turned and turned > 1, "let go while it stands, the wheel stays")
		car.speed = 4.0
		var steps := 0
		while absf(car.wheel.angle) > .001 and steps < 200:
			await physics_frame
			steps += 1
		print("The wheel ran back from 60 degrees in %d steps while it rolled" % steps)
		_check(steps > 10 and steps < 40, "let go while it rolls, the wheel runs back")
		car.speed = 0.0

	# Back by hand, then on with the stick, then a hand on the wheel again: the gas goes forward.
	car.go(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-20, 0, 2)))
	await _round(car, rig.right, 0, 0, 3)
	await _control(rig.right, "grip", 1.0)
	await _control(rig.right, "ax_button", true)
	await _control(rig.right, "ax_button", false)
	for i in 30:   # longer than a tap, which would rest the hand on it
		await physics_frame
	_check(car._gear == -1, "back again")
	await _control(rig.right, "grip", 0.0)
	await _control(rig.left, "primary", Vector2(0, 1))
	for i in 100:
		await physics_frame
	await _round(car, rig.right, 0, 0, 2)
	await _control(rig.right, "grip", 1.0)
	await _control(rig.left, "primary", Vector2.ZERO)
	await _control(rig.right, "trigger", 1.0)
	var pace: float = car.speed
	for i in 72:
		await physics_frame
	print("With the stick to %.2f m/s, then the right trigger: %.2f m/s" % [pace, car.speed])
	_check(pace > 2 and car.wheel.held_by(rig.right) and car.speed > pace, "after the stick the gas goes forward")
	await _control(rig.right, "trigger", 0.0)
	while car.speed != 0:
		await physics_frame
	await _control(rig.right, "ax_button", true)
	await _control(rig.right, "ax_button", false)
	car.request_reset()
	await _step()
	_check(car._gear == 1, "and also after it was put back at its place")
	await _control(rig.right, "grip", 0.0)

	# Both hands steer, and one that the headset has lost is not there.
	await _round(car, rig.right, 0, 0, 2)
	await _control(rig.right, "grip", 1.0)
	await _control(rig.right, "trigger", 1.0)
	XRServer.remove_tracker(trackers[rig.right])
	await _step()
	car.ask.read(rig, grabber, car.wheel, false)
	_check(car.wheel.held_by(rig.right) and not car.ask.by_hand and car.ask.gas == 0, "a lost hand gives no gas")
	car.ask.stop()
	_check(car.ask.gas == 0 and car.ask.brake == .6 and car.ask.stick == Vector2.ZERO, "stop asks for the brake")
	_check(car.ask.corner(Vector2(.7071, -.7071)).is_equal_approx(Vector2(1, -1)) and car.ask.corner(Vector2(0, .5)).is_equal_approx(Vector2(0, .5)) and car.ask.corner(Vector2.ZERO) == Vector2.ZERO, "a stick at its corner is full on both")
	grabber.release_all()
	XRServer.remove_tracker(trackers[rig.left])
	car.request_reset()
	await _step()
	car.request_toggle()
	await _step()
	_check(not car.driving, "out again")


func _run() -> void:
	var lot = load("res://town/vehicle/sandbox.tscn").instantiate()
	root.add_child(lot)
	await _step()
	var car = lot.car
	var rig = lot.player
	var start: Transform3D = car.global_transform
	_check(not car.is_physics_processing(), "parked sleep")
	var placed := [0]
	rig.placed.connect(func() -> void: placed[0] += 1)
	car.request_toggle()
	await _step()
	_check(placed[0] == 1, "getting in ends whatever carried you")
	_check(car.driving and not rig.body.enabled and not rig.walker.enabled and not rig.turner.enabled, "entry")
	_check(rig.head.global_position.distance_to(car.to_global(car.EYE)) < .01, "driver pose")
	_check(not car.wheel.takeable(rig.right), "on a screen a click on the rim takes nothing")
	for i in 115:
		car._drive(.45, 1, 1.0/60)
	await _step()
	_check(car.speed > 0 and absf(car.rotation.y - start.basis.get_euler().y) > .1, "steering")
	_check(rig.head.global_position.distance_to(car.to_global(car.EYE)) < .01, "moving eye")
	car.request_toggle()
	await _step()
	_check(car.driving, "moving exit refused")
	car.request_reset()
	await _step()
	_check(car.speed == 0 and car.global_transform.is_equal_approx(start) and car.driving, "occupied reset")
	for i in 300:
		car._drive(0, 1, 1.0/60)
	_check(car.speed == 0 and car.position.x > 10 and car.position.x < 11, "stop before wall")
	var behind: Vector3 = car.to_local(car.exit_spot())
	_check(absf(behind.x) < .9 and behind.z > car._bumper(-1.0) + .3, "no room beside it, so out behind it")
	lot._block(car.to_global(Vector3(0, .7, car._bumper(-1.0) + .6)), Vector3(.8, 1.4, 6), "d49070")
	await _step()
	car.request_toggle()
	await _step()
	_check(car.driving, "blocked exits")
	lot.get_child(-1).free()             # what stood behind it
	await _step()
	for i in 120:
		car._drive(0, -1, 1.0/60)
	_check(car.speed < 0, "reverse")
	for i in 150:
		car._drive(.55, 0, 1.0/60)
	await _step()
	var parked: Transform3D = car.global_transform
	car.request_toggle()
	await _step()
	_check(not car.driving and rig.body.enabled and rig.walker.enabled and rig.turner.enabled, "exit")
	var eye: Vector3 = car.to_local(rig.head.global_position)
	_check(absf(eye.x + 1.49) < .16 and absf(eye.z) < .2, "driver side clearance")
	car.request_toggle()
	await _step()
	_check(car.driving and car.global_transform.is_equal_approx(parked), "repeat entry")
	lot._block(car.to_global(Vector3(-1.49,.7,0)), Vector3(2.55,1.4,.55), "d49070")
	await _step()
	car.request_toggle()
	await _step()
	_check(car.to_local(rig.head.global_position).x > 1.25, "passenger side fallback")
	car.request_reset()
	await _step()
	_check(not car.driving and car.global_transform.is_equal_approx(start), "empty reset")
	await _by_hand(lot)
	await _hands(lot)
	_in_a_wall(car)
	_soft(car)
	print("Vehicle checks finished with %d failures" % errors)
	quit(1 if errors else 0)
