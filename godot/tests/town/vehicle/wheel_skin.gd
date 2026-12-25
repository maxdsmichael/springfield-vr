# Run with --headless --xr-mode off --fixed-fps 60. Sample the deformed
# surface after all hand modifiers, since knuckles alone cannot prove a grip.
extends SceneTree

var hands
var wheel
var heat: Node3D
var turning: XRController3D
var sample := false
var readings := {}
var errors := 0

class Reach extends Node:
	var _reaching := false
	var _pick := false
	var _poke := false
	var _grab := false
	var _use := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, action: String) -> void:
	if not ok:
		errors += 1
		push_error(action)


func _read(hand: XRController3D) -> void:
	if not sample or (heat and hand != turning):
		return
	var bones: Skeleton3D = hands.skeleton(hand)
	var model: MeshInstance3D = hands.model(hand).find_children("*", "MeshInstance3D", true, false)[0]
	var arrays := model.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var width := int(indices.size() / points.size())
	var part: Node3D = heat if heat else wheel.part
	var base := part.global_transform.affine_inverse() * bones.global_transform
	var poses: Array[Transform3D] = []
	var names: Array[String] = []
	for i in model.skin.get_bind_count():
		var bone := model.skin.get_bind_bone(i)
		if bone < 0:
			bone = bones.find_bone(model.skin.get_bind_name(i))
		names.append(String(bones.get_bone_name(bone)))
		poses.append(base * bones.get_bone_global_pose(bone) * model.skin.get_bind_pose(i))
	var gaps := {}
	var behind := {}
	var tips := {}
	for i in points.size():
		var p := Vector3.ZERO
		var first := i * width
		var top := first
		for k in range(first, first + width):
			if weights[k] > weights[top]:
				top = k
			if weights[k] > 0:
				p += (poses[indices[k]] * points[i]) * weights[k]
		var bone_name := names[indices[top]]
		var digit := bone_name.get_slice("_", 0)
		if digit == "Little" or digit == "Wrist":
			continue
		var radius: float = Vector2(p.x, p.y).length() - wheel.ring
		var gap: float = Vector2(radius, p.z).length() - wheel.TUBE
		if heat:
			# The pinched lip is 17 mm across the radius and 13 mm forward.
			var r := Vector2(p.x,p.y).length()
			gap = maxf(r-.017,p.z-.013)
			if r < .032:
				_check(p.z > .010, "finger outside the printed temperature scale")
		gaps[digit] = minf(gaps.get(digit, INF), snappedf(gap * 1000, .1))
		if bone_name.get_slice("_", 1) == "Distal":
			tips[digit] = minf(tips.get(digit, INF), snappedf(gap * 1000, .1))
		behind[digit] = minf(behind.get(digit, INF), snappedf(p.z * 1000, .1))
	readings[hand] = [gaps, behind, tips]


# Move the dashboard between samples. A wrist on the controller rather than
# the rotating dial would fall behind on the first physics tick.
func _heater(player: Node) -> void:
	var panel := Node3D.new()
	root.add_child(panel)
	var dash = load("res://lib/car_dashboard.gd").new(true)
	dash.build(panel)
	heat = dash.heat.part
	var grab = player.grabber
	dash.heat.taken.connect(dash.hold_heat.bind(grab))
	var old: Callable = grab.squeeze
	grab.squeeze = func(c: XRController3D, _threshold: float) -> bool: return c == turning
	for hand: XRController3D in player.hands:
		var side: String = hands.side(hand)
		turning = hand
		dash.heat.turn_to(dash.COOL)
		hand.global_transform = heat.global_transform
		grab.take(hand,dash.heat)
		var first: Basis = heat.basis * grab.anchor_of(hand).basis
		var cuff: Vector3 = heat.basis * (grab.anchor_of(hand).transform * Vector3(0, 0, .112))
		_check(cuff.y < -.06, "wrist approaches the heater from below")
		for i in 3:
			panel.position = Vector3(11.,0.,-1.1*i)
			hand.global_transform = panel.global_transform * Transform3D(Basis(Vector3.FORWARD, dash.COOL + .9*i), heat.position)
			readings.clear()
			for frame in 12:
				sample = frame==11
				await process_frame
			sample = false
			_check(readings.has(hand), side + " hand measured on heat control")
			if readings.has(hand):
				var gaps: Dictionary = readings[hand][0]
				var tips: Dictionary = readings[hand][2]
				print("HEAT ", side, " ", dash.heat.angle, " tip gaps (mm) ", tips)
				for digit: String in ["Index","Thumb"]:
					_check(absf(tips.get(digit,INF)) < .65, side + " " + digit + " touching HEAT")
				for gap: float in gaps.values():
					_check(gap > -.65, "finger outside HEAT cap")
		_check(is_equal_approx(dash.heat.angle,dash.HEAT_LIMIT), "reach hot end stop")
		grab.release(hand)
		_check(hands.fingers(hand).curl.is_empty(), "let go of HEAT")
		grab.take(hand,dash.heat)
		var next: Basis = heat.basis * grab.anchor_of(hand).basis
		_check(first.is_equal_approx(next), "second pinch starts with the wrist unwound")
		_check(is_equal_approx(dash.heat.angle,dash.HEAT_LIMIT), "regrip leaves HEAT at hot")
		grab.release(hand)
	turning = null
	grab.squeeze = old
	heat = null
	panel.free()


# The starter makes the speed needle jump in an idle tween, between
# physics ticks. It must never redraw the wheel under a stationary palm.
func _starter(family: Script, car: Node3D, player: Node, grip: RefCounted) -> void:
	var dash = family.new()
	dash.wheel = wheel
	dash._needle = Node3D.new()
	for child: Node in [dash.base, dash.cargo, dash._rests, dash._needle]:
		dash.add_child(child)
	car._steer = .35
	dash._steer = car._steer
	dash._dials()
	grip.step(car, player)
	await physics_frame
	await physics_frame
	var tween := create_tween()
	tween.tween_method(dash._flick_needle, 0., .16, .05)
	tween.tween_method(dash._flick_needle, .16, 0., .35)
	var worst := 0.0
	var peak := 0.0
	for i in 40:
		await physics_frame
		peak = maxf(peak, dash._flick)
		for hand: XRController3D in player.hands:
			var seen: Vector3 = wheel.part.to_local(hands.collision_hand(hand).global_position)
			worst = maxf(worst, seen.distance_to(grip._grips[hand].origin))
		car.position.z += .106
		dash._dials()
		grip.step(car, player)
	print("Starter peak %.3f, max slip %.3f mm" % [peak, worst * 1000])
	_check(peak > .1 and worst < .002, "ignition needle leaves the wheel in the driver's hands")
	tween.kill()
	dash.free()


# Exercise the one-step key corrections on a straight road. Neither a held
# wheel nor the actual steering used to drive the car goes through this filter.
func _corrections(car: Node3D, player: Node, grip: RefCounted) -> void:
	# The practice lot spawns the player standing, still settling to the floor.
	# During this test they sit in the car, as when driving.
	var walking: bool = player.body.enabled
	player.body.enabled = false
	var tap := 2.4 / Engine.physics_ticks_per_second
	var peak := 0.
	var slip := 0.
	var settled := 0.
	var previous: float = wheel.angle
	for i in 36:
		var steer := tap if i < 24 and i % 2 == 0 else 0.
		car._steer = steer
		grip.step(car, player)
		_check(car._steer == steer, "rim easing leaves the tyres alone")
		var angle: float = wheel.angle
		peak = maxf(peak, absf(angle - previous))
		if i >= 10 and i < 24:
			settled = maxf(settled, absf(angle + tap * grip.LOCK * .5))
		previous = angle
		await physics_frame
		for hand: XRController3D in player.hands:
			var seen: Vector3 = wheel.part.to_local(hands.collision_hand(hand).global_position)
			slip = maxf(slip, seen.distance_to(grip._grips[hand].origin))
	print("Steering taps: peak %.3f deg, slip %.3f mm" % [rad_to_deg(peak), slip * 1000.])
	_check(peak < tap * .18 and settled < .00001, "small taps make a smooth correction")
	_check(slip < .002 and is_zero_approx(wheel.angle), "both hands follow the rim back to centre")
	player.body.enabled = walking


# Sweep both ways through the steering range as the palm leaves the rim.
# Interpolating directly to the dial used to change the direction of roll
# mid-gesture when the wheel passed the opposite angle.
func _reach_heat(hand: XRController3D, grip: RefCounted) -> void:
	var gesture = load("res://tests/town/santa_heat.gd")
	var dash = load("res://lib/car_dashboard.gd")
	var cold: Basis = Basis(Vector3.FORWARD, dash.COOL) * dash.heater_grip(false, dash.COOL).basis
	var hot: Basis = Basis(Vector3.FORWARD, (1. - gesture.FIRST) * (dash.HEAT_LIMIT - dash.COOL)) * cold
	var peak := 0.
	for back: bool in [false, true]:
		for way: float in [-1., 1.]:
			var previous := Quaternion.IDENTITY
			for i in 28:
				var t := i / 27.
				var turn: float = (2. * t - 1.) * way * grip.LOCK
				var rim: Basis = wheel._rest.basis * Basis(wheel.axis, turn) * grip._grips[hand].basis
				var out := smoothstep(0., 1., 1. - t if back else t)
				var pose: Basis = gesture.wrist_at(rim, hot if back else cold, Basis.IDENTITY, out, back)
				var now := pose.get_rotation_quaternion()
				if i > 0:
					peak = maxf(peak, previous.angle_to(now))
				previous = now
	print("Moving wheel to heater: peak %.2f deg" % rad_to_deg(peak))
	_check(peak < deg_to_rad(17.), "wrist stays continuous during a turn")


func _run() -> void:
	hands = load("res://lib/hands.gd")
	var grip = load("res://town/vehicle/desktop_grip.gd").new()
	var lot = load("res://town/vehicle/sandbox.tscn").instantiate()
	root.add_child(lot)
	var travel := Reach.new()
	lot.add_child(travel)
	lot.set_meta("town_travel", travel)
	var player = lot.player
	var car = lot.car
	wheel = car.wheel
	# Use the practice lot's two full hand rigs and Turner, with the family
	# car's radius, column tilt and hub position from the PC dashboard.
	var family = load("res://town/vehicle/family_car.gd")
	wheel.ring = family.RIM
	wheel.high = family.WHEEL_LOCK
	wheel.low = -family.WHEEL_LOCK
	wheel._rest = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-11.0)), Vector3(-.42, .813, -.381))
	for i in 6:
		await process_frame
	var modes := {}
	for hand: XRController3D in player.hands:
		modes[hand] = hands.collision_hand(hand).mode
		hands.skeleton(hand).skeleton_updated.connect(_read.bind(hand))
	grip.enter(car, player)
	await physics_frame
	await _corrections(car, player, grip)
	_reach_heat(player.right, grip)
	for steer: float in [0.0, .5, 1.0, -.5, -1.0]:
		readings.clear()
		for i in 20:
			car.global_transform = Transform3D(Basis(Vector3.UP, steer), Vector3(58.0, 1.0, 94.0) * steer)
			car._steer = steer
			grip.step(car, player)
			sample = i == 19
			await process_frame
		sample = false
		_check(is_equal_approx(wheel.angle, -steer * grip.LOCK), "steering in both directions")
		_check(wheel.hands_on() == 0 and player.grabber.holding.is_empty(), "no synthetic grabs")
		var rest: Transform3D = wheel.part.get_parent().global_transform * wheel._rest
		for hand: XRController3D in player.hands:
			var side: String = hands.side(hand)
			var wrist: Vector3 = rest.affine_inverse() * hands.seen_bone(hand, "Wrist")
			_check(wrist.x < 0 if hand == player.left else wrist.x > 0, side + " wrist stays on its side")
			_check(readings.has(hand), side + " hand was sampled")
			if not readings.has(hand):
				continue
			var gaps: Dictionary = readings[hand][0]
			var behind: Dictionary = readings[hand][1]
			var tips: Dictionary = readings[hand][2]
			print(steer, " ", side, " tip gaps (mm) ", tips, " whole finger (mm) ", gaps)
			for digit: String in ["Index", "Middle", "Ring", "Thumb"]:
				_check(absf(tips.get(digit, INF)) <= .5, side + " " + digit + " tip on rim")
				_check(absf(gaps.get(digit, INF)) <= .5, side + " " + digit + " clear of rim interior")
				if digit != "Thumb":
					_check(behind.get(digit, INF) < -15.0, side + " " + digit + " around rim")
	await _starter(family, car, player, grip)
	travel._pick = true
	grip.step(car, player)
	_check(hands.fingers(player.right).curl.is_empty() and grip._grips.has(player.left), "click frees just the right hand")
	travel._pick = false
	travel._reaching = true
	player.right.position = Vector3.ZERO
	grip.step(car, player)
	_check(player.right.position == Vector3.ZERO, "dashboard reach stays free")
	travel._reaching = false
	grip.step(car, player)
	_check(grip._grips.size() == 2, "the hand returns after a reach")
	player.pointer.enabled = true
	grip.step(car, player)
	_check(grip._grips.is_empty(), "the settings panel frees both hands")
	player.pointer.enabled = false
	grip.step(car, player)
	_check(grip._grips.size() == 2, "both hands return after settings")
	var item = load("res://lib/interact/holdable.gd").new()
	item.locks_hand = false
	lot.add_child(item)
	player.grabber.take(player.left, item)
	grip.step(car, player)
	_check(player.grabber.held(player.left) == item and not grip._grips.has(player.left), "existing hold wins")
	player.grabber.release(player.left)
	grip.step(car, player)
	grip.leave(car, player)
	for hand: XRController3D in player.hands:
		_check(hands.fingers(hand).curl.is_empty(), "release on exit")
		_check(hands.collision_hand(hand).mode == modes[hand], "restore collisions")
	player.left.position = Vector3.ZERO
	grip.step(car, player)
	_check(player.left.position == Vector3.ZERO, "phone hand stays free on foot")
	var tracker := XRControllerTracker.new()
	tracker.name = player.left.tracker
	tracker.type = XRServer.TRACKER_CONTROLLER
	tracker.hand = XRPositionalTracker.TRACKER_HAND_LEFT
	XRServer.add_tracker(tracker)
	tracker.set_pose(player.left.pose, player.left.transform, Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	await physics_frame
	await physics_frame
	wheel.show_at(family.WHEEL_LOCK)
	grip.enter(car, player)
	_check(player.left.get_has_tracking_data() and grip._grips.is_empty() and is_equal_approx(wheel.angle, family.WHEEL_LOCK), "tracked lock stays untouched")
	grip.leave(car, player)
	XRServer.remove_tracker(tracker)
	await _heater(player)
	print("Desktop steering failures: ", errors)
	quit(1 if errors else 0)
