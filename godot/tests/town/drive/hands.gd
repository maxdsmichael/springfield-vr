# What every test of driving and riding needs: fake hands, a walk, and the comfort meter. It has no run()
# of its own. A test extends it:
#   func run(the_app: Node) -> void:
#       await _begin(the_app)
#       ...
#       await _done()
# PC town only, --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/drive/NAME.gd
extends Node

const WINDOW := 6         # steps: a pull is the change of speed over this many. One step alone is mostly rounding, far from the middle of the town

var app: Node
var player: Player
var left: XRController3D
var right: XRController3D
var squeezing := {}       # hand -> shut, for the short way: a squeeze without grip or trigger
var pulling := {}         # hand -> trigger pulled, for the short way
var trackers := {}        # hand -> its fake controller, once _trackers() has made them

var _checks := 0
var _failed := 0
var _eyes := PackedVector3Array()   # the comfort meter: your eye in each step,
var _yaws := PackedFloat32Array()   # which way you are turned, without your own head,
var _cuts := {}                     # and the steps you were put somewhere else at once, in the black
var _worst := {}


func _begin(the_app: Node) -> void:
	app = the_app
	Settings.file = "user://drive-check-%d.cfg" % OS.get_process_id()      # what a test drives and learns is not saved in your own settings
	app.settings.learned.clear()
	player = app.player
	left = player.left
	right = player.right
	# On a screen the mouse has the Grabber (travel.gd setup). Take it over once the town is ready.
	app.grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return squeezing.get(c, false)
	app.grabber.trigger = func(c: XRController3D) -> bool: return pulling.get(c, false)
	process_physics_priority = 1000   # the meter reads each step when everybody has moved
	set_physics_process(false)
	player.placed.connect(func() -> void: _cuts[_eyes.size()] = true)
	await _frames(20)


# The last line of a test. A red one ends the run with 1: the app's own ending would say 0.
func _done() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.file))
	for c: XRController3D in trackers:
		XRServer.remove_tracker(trackers[c])
	if _failed == 0:
		print("PASS %d checks" % _checks)
		return
	print("RED %d of %d checks" % [_failed, _checks])
	get_tree().quit(1)
	await get_tree().create_timer(60.0).timeout


func _check(ok: bool, what: String) -> void:
	_checks += 1
	_failed += int(not ok)
	print("ok   " if ok else "FAIL ", what)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
	await get_tree().process_frame


# ---------- the hands ----------

# From here on the hands are two controllers, with half a trigger and all, and the Grabber reads them as it
# reads real ones. _control() moves their buttons, _go() still moves the hands.
func _trackers() -> void:
	app.grabber.squeeze = Hands.squeezing
	app.grabber.grip = Hands.gripping
	app.grabber.trigger_hold = Hands.trigger_holding
	app.grabber.trigger = Hands.trigger_pulled
	for c: XRController3D in [left, right]:
		var tracker := XRControllerTracker.new()
		tracker.name = c.tracker
		tracker.type = XRServer.TRACKER_CONTROLLER
		tracker.hand = XRPositionalTracker.TRACKER_HAND_LEFT if c == left else XRPositionalTracker.TRACKER_HAND_RIGHT
		XRServer.add_tracker(tracker)
		tracker.set_pose(c.pose, c.transform, Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
		trackers[c] = tracker
	await _frames(4)


# `what`: "grip" or "trigger" from 0 to 1, "primary" for a stick, "ax_button" and "by_button" true or false.
func _control(c: XRController3D, what: String, value: Variant) -> void:
	(trackers[c] as XRControllerTracker).set_input(what, value)
	await get_tree().process_frame
	await get_tree().process_frame


func _go(c: XRController3D, to: Vector3, frames := 15) -> void:
	var from := c.global_position
	for i in frames:
		c.global_position = from.lerp(to, float(i + 1) / frames)
		await get_tree().physics_frame
	await get_tree().process_frame


func _grip(c: XRController3D, on: bool) -> void:
	if trackers.has(c):
		await _control(c, "grip", float(on))
		return
	squeezing[c] = on
	await get_tree().process_frame
	await get_tree().process_frame


# The far corner of a leaf from its hinge line: where a hand takes it by the edge.
func _edge(leaf: Hinge) -> Vector3:
	var far := Vector3.ZERO
	var most := -1.0
	for i in 8:
		var corner: Vector3 = leaf.body.global_transform * leaf._box.get_endpoint(i)
		if leaf._from_line(corner) > most:
			most = leaf._from_line(corner)
			far = corner
	return far


# The hand holds a leaf at `at` and goes round its hinge line from there, `degrees` further open.
func _swing(c: XRController3D, leaf: Hinge, at: Vector3, degrees: float, frames := 60) -> void:
	for i in frames:
		c.global_position = leaf._pivot + Basis(leaf._axis, deg_to_rad(degrees) * (i + 1) / frames) * (at - leaf._pivot)
		await get_tree().physics_frame
	await _frames(15)


# A fingertip pushes a button home and comes back out.
func _press(button: PushButton) -> void:
	var out := button._out_at()
	var home := out - button._into * (button._face - button.travel - 0.002)
	var off := out - button._into * (button._face + 0.05)
	for at: Vector3 in [home, off]:
		PushButton.fake_tips = [[at, at]]
		await get_tree().process_frame
		await _frames(3)
	PushButton.fake_tips = []


# ---------- the feet ----------

# On foot along these points, eight seconds at most to each. Only the town on a screen has this stick.
func _walk(goals: Array) -> void:
	player.head.rotation = Vector3.ZERO
	for goal: Vector3 in goals:
		for i in 8 * Engine.physics_ticks_per_second:
			var way := goal - player.body.global_position
			way.y = 0
			if way.length() < 0.1:
				break
			var local := player.head.global_basis.inverse() * way
			app.travel._keyboard.push = Vector2(local.x, -local.z).normalized() * minf(3.2, way.length() * 6)
			await get_tree().physics_frame
	app.travel._keyboard.push = Vector2.ZERO
	await _frames(9)
	var feet := player.body.global_position
	var short := Vector2(goals.back().x - feet.x, goals.back().z - feet.z).length()
	var hit := player.body.get_last_slide_collision() if short > 0.25 and player.body.get_slide_collision_count() else null
	_check(short < 0.25, "walked to %s, %.2f m short%s" % [goals.back(), short, ", met " + str(hit.get_collider()) if hit else ""])


# ---------- the comfort meter ----------

# From now on it writes down your eye in each step.
func meter_start() -> void:
	_eyes.clear()
	_yaws.clear()
	_cuts.clear()
	_worst = {"tilt": 0.0, "drift": 0.0, "hands": 0.0}
	set_physics_process(true)


func _physics_process(_dt: float) -> void:
	_eyes.append(player.head.global_position)
	_yaws.append(player.global_rotation.y)
	_worst.tilt = maxf(_worst.tilt, rad_to_deg(player.global_basis.y.angle_to(Vector3.UP)))
	if player.seated and not player._changing:
		_worst.drift = maxf(_worst.drift, player.head.global_position.distance_to(player.seat_eye))
	for c in player.hands:
		if app.grabber.held(c) == null:   # a hand that holds a thing is drawn on the thing
			_worst.hands = maxf(_worst.hands, Hands.collision_hand(c).global_position.distance_to(c.global_position))


# Stops, and gives back a line for each number that is over its limit. Empty: all is well. In `limits`, any of:
#   tilt   degrees your view leans      turn   degrees a second it is turned for you
#   side   m/s² to the side             brake  m/s² against the way you go
#   gas    m/s² the way you go          up     m/s² up or down
#   drift  metres of your eye from the seat's          hands  metres of a seen, empty hand from the real one
# What it found is in _worst, whatever the limits.
func meter_stop(limits: Dictionary) -> Array:
	set_physics_process(false)
	var hz := float(Engine.physics_ticks_per_second)
	for what: String in ["turn", "side", "brake", "gas", "up"]:
		_worst[what] = 0.0
	for i in range(WINDOW + 1, _eyes.size()):
		var cut := false
		for k in range(i - WINDOW, i + 1):
			cut = cut or _cuts.has(k)
		if cut:
			continue
		_worst.turn = maxf(_worst.turn, rad_to_deg(absf(angle_difference(_yaws[i - WINDOW], _yaws[i]))) * hz / WINDOW)
		var before := (_eyes[i - WINDOW] - _eyes[i - WINDOW - 1]) * hz
		var pull := ((_eyes[i] - _eyes[i - 1]) * hz - before) * hz / WINDOW
		_worst.up = maxf(_worst.up, absf(pull.y))
		pull.y = 0.0
		before.y = 0.0
		if before.length() < 0.1:   # from rest there is no side yet: it all counts as setting off
			_worst.gas = maxf(_worst.gas, pull.length())
			continue
		var ahead := before.normalized()
		_worst.gas = maxf(_worst.gas, pull.dot(ahead))
		_worst.brake = maxf(_worst.brake, -pull.dot(ahead))
		_worst.side = maxf(_worst.side, absf(pull.dot(ahead.cross(Vector3.UP))))
	var over := []
	for what: String in limits:
		if _worst[what] > limits[what]:
			over.append("%s %.3f, at most %.3f" % [what, _worst[what], limits[what]])
	return over
