# --headless --xr-mode off --fixed-fps 36 --script res://tests/town/vehicle/cabin_heat.gd
# Run the longplay gesture against the two real dials in the practice lot.
extends SceneTree

class Cabin extends RefCounted:
	var play: Node
	var head: Camera3D
	var grips: RefCounted
	var car: Node3D
	var dash: Dictionary


class Play extends Node:
	const FPS := 36
	var _right: XRController3D
	var _car: Node3D
	var _app: Dictionary
	var _down := {}
	var errors := 0

	func _check(ok: bool, label: String) -> bool:
		if not ok:
			push_error(label)
			errors += 1
		return ok


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var hands = load("res://lib/hands.gd")
	var lot = load("res://town/vehicle/sandbox.tscn").instantiate()
	root.add_child(lot)
	var car = lot.car
	var player = lot.player
	var grab = lot.grabber
	var wheel = car.wheel
	var panel := Node3D.new()
	wheel.part.get_parent().add_child(panel)
	var dash = load("res://lib/car_dashboard.gd").new(true)
	dash.build(panel)
	# The family dashboard rides with the practice car. As on the sedan,
	# exclude its own hardware from the chassis sweep, not the hands.
	for body: CollisionObject3D in panel.find_children("*", "CollisionObject3D", true, false):
		car.ignore(body.get_rid(), true)
	var taken := []
	for dial in [dash.heat, dash.mode]:
		dial.taken.connect(dash.hold_heat.bind(grab))
		dial.taken.connect(func(_c: XRController3D) -> void: taken.append(dial))
	var family = load("res://town/vehicle/family_car.gd")
	wheel.ring = family.RIM
	wheel._rest = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-11.)), Vector3(-.42, .813, -.381))
	var play := Play.new()
	root.add_child(play)
	play._car = car
	play._right = player.right
	play._app = {"grabber":grab, "weather":{"mode":"flurries"}}
	grab.squeeze = func(c: XRController3D, _threshold: float) -> bool: return play._down.get(c, false)
	var cabin := Cabin.new()
	cabin.play = play
	cabin.head = player.head
	cabin.car = car
	cabin.dash = {"dashboard":dash}
	cabin.grips = load("res://town/vehicle/desktop_grip.gd").new()
	await physics_frame
	car.eye = Vector3(-.42, 1.10, -.08)
	car._enter()
	play._check(car.driving, "driver in practice car")
	player.body.enabled = false
	car.go(Transform3D(Basis(Vector3.UP, -PI/2), Vector3(-18, 0, -4)))
	var seated := cabin.head.position
	cabin.grips.enter(car, player)
	var gesture = load("res://tests/town/santa_heat.gd").new(cabin)
	var seen: Node3D = hands.collision_hand(player.right)
	var before := Transform3D.IDENTITY
	var turn := 0.
	var travel := 0.
	var slip := 0.
	var hot := -1
	var defrost := -1
	var dt := 1. / Engine.physics_ticks_per_second
	# Slalom down the clear lane. Exercise the real chassis, wheel, grabber,
	# collision hands and moving dial anchors without loading the town.
	for i in 22 * Engine.physics_ticks_per_second:
		await physics_frame
		var frame := Engine.get_process_frames()
		var current := panel.global_transform.affine_inverse() * seen.global_transform
		if i > 12:
			turn = maxf(turn, before.basis.get_rotation_quaternion().angle_to(current.basis.get_rotation_quaternion()))
			travel = maxf(travel, before.origin.distance_to(current.origin))
			var left: Vector3 = wheel.part.to_local(hands.collision_hand(player.left).global_position)
			slip = maxf(slip, left.distance_to(cabin.grips._grips[player.left].origin))
		before = current
		if i == 20:
			play._app.weather.mode = "blizzard"
		if defrost < 0 and is_equal_approx(dash.mode.angle, dash.mode.high):
			defrost = frame
		if hot < 0 and is_equal_approx(dash.heat.angle, dash.heat.high):
			hot = frame
		if gesture._report >= 0:
			var t: float = float(frame - gesture._report) / play.FPS
			if (t < 6.4 or t >= 8.95) and not play._check(gesture._steering(), "both hands steering during report and laugh"):
				break
		# As in the town, supply the hand pose at physics_frame, before
		# the chassis advances and the desktop driver places the rim.
		cabin.head.position = seated
		cabin.head.rotation = Vector3(-.16, 0, 0)
		if not gesture.tick():
			break
		var speed: float = car.speed
		car._drive(.23 * sin(i * .032), .16, dt)
		car._rock(speed, dt)
		player.global_transform = car.view() * car._seat
		cabin.grips.step(car, player)
		if gesture.done:
			break
	play._check(gesture.done and car.speed > 0., "complete the exchange while rolling")
	play._check(taken == [dash.heat, dash.mode, dash.heat], "three deliberate grabs in order")
	play._check(defrost > gesture._start and gesture._report - defrost >= 2 * play.FPS, "defrost before the report")
	play._check(absi(hot - gesture._report - roundi(8.05 * play.FPS)) <= 1, "hot stop on the final word")
	play._check(slip < .002 and travel < .036 and turn < deg_to_rad(14.), "continuous steering and wrist motion")
	print("CABIN HEAT peak %.2f deg, %.1f mm, steering slip %.2f mm, failures=%d" % [
			rad_to_deg(turn), travel * 1000., slip * 1000., play.errors])
	cabin.grips.leave(car, player)
	car._let_out()
	grab.release_all()
	lot.free()
	quit(1 if play.errors else 0)
