# The red car: its seat, its buttons and what you see of it. How it rolls is chassis.gd.
extends "res://town/vehicle/chassis.gd"

signal driving_changed(active: bool)

const Coachwork := preload("res://town/vehicle/coachwork.gd")
const Family := preload("res://behaviours/marges_car.gd")
const Turner := preload("res://lib/interact/turner.gd")
const Controls := preload("res://town/vehicle/controls.gd")
const DIAL := 8.0         # m/s at the end of the speedometer
const WHEEL_LOCK := 2.38  # radians its steering wheel turns each way
const RUNS_BACK := deg_to_rad(60.0)   # a second for each m/s, up to 4 m/s: the wheel out of your hands
const STANDS := .3        # m/s: slower than this, A changes between forward and back
const WAY_OUT := .8       # seconds A is held to get out, when the left hand is full
const ROLLS := .12        # m/s: faster than this nobody gets out

var driving := false
var own_buttons := true    # in the town the Driver has X, B and the keys, and says which car they are for (driver.gd)
var wheel := Turner.new()
var ask := Controls.new()
var _app: Node
var _player: Player
var _start: Transform3D
var _seat: Transform3D
var _stood := 0.0          # metres from your feet up to your origin, before you got in
var _look: Basis
var _side := -1.0
var _model: Coachwork = load("res://town/vehicle/red_car.gd").new() if Settings.pc_detail else Coachwork.new()
var _marks: Node    # none in the test yard
var _body := StaticBody3D.new()
var _axle := 0.0
var _toggle := false
var _reset := false
var _neutral := false
var _leaving := false     # out as soon as it stands
var _gear := 1            # with a hand on the wheel: 1 forward, -1 back. After the stick it is forward again
var _thumb := -1.0        # seconds A has been held, or -1
var _let_go := false      # hands steered last, and no stick since
var _aboard: Array[PhysicsBody3D] = []   # what you hold in here, and what lies loose in it
var _walk_enabled: bool
var _turn_enabled: bool


func setup(app: Node, start: Vector3) -> void:
	_app = app
	_player = app.player
	process_physics_priority = -101   # before XR Tools moves the body and the hands, or the hands you see trail behind
	_start = Transform3D(Basis(Vector3.UP, -PI/2), start)
	global_transform = _start
	_model.build(self)
	preload("res://lib/car_shade.gd").under(self)
	if "house" in app:
		_marks = app.house.wheel_marks
	if "landscape" in app:
		for paint in _model.finishes():
			paint.set_shader_parameter("coated", true)
			app.landscape.painted.append(paint)
		_paths = app.landscape
	_body.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	_body.collision_mask = 0
	add_child(_body)
	bodies.append(_body)
	_axle = _model.wheels[0].position.y
	var cars: Array[RID] = []
	if "house" in app:
		for one: Node in app.house.behaviours:
			if one is Family:
				for part: CollisionObject3D in one.prop.find_children("*", "CollisionObject3D", true, false):
					cars.append(part.get_rid())
	_prepare(app.get("terrain"), cars)
	whole = AABB(center - size * .5, size)
	var solid := CollisionShape3D.new()
	solid.shape = _test.shape
	solid.position = center
	_body.add_child(solid)
	if _land:
		_feel(start.x, start.z, _start.basis, _heights)
	_model.steering.add_child(wheel)
	wheel.make_wheel(.171, app.grabber)
	wheel.low = -WHEEL_LOCK
	wheel.high = WHEEL_LOCK
	wheel.middle_tick = true
	# On a screen no hand is tracked: there a click on the rim must not stop the keys.
	wheel.allowed = func(c: XRController3D) -> bool: return driving and c.get_has_tracking_data()
	_player.left.button_pressed.connect(_left_button)
	_player.right.button_pressed.connect(_right_button)
	_player.right.button_released.connect(_right_released)
	_player.placed.connect(_placed)
	_app.set_meta("town_driving", false)
	_instruments(0)
	set_physics_process(false)


# This hand holds something else than the wheel. Then its thumb button is that thing's: a hose has its tap there.
func _full(c: XRController3D) -> bool:
	return _app.grabber.held(c) != null and not wheel.held_by(c)


func _left_button(button: String) -> void:
	if own_buttons and button == "ax_button" and not _full(_player.left) and not (_app.get("opening") and _app.opening.active):   # in the film it is a button of the film
		request_toggle()


func _right_button(button: String) -> void:
	if own_buttons and driving and button == "by_button":
		request_reset()
	elif driving and button == "ax_button":
		_thumb = 0.0


func _right_released(button: String) -> void:
	if button != "ax_button" or _thumb < 0:
		return
	if _thumb < WAY_OUT and wheel.hands_on() > 0 and not _full(_player.right) and absf(speed) < STANDS:
		_gear = -_gear
		Haptics.play(_player.right, [[195., .5, .03]] if _gear > 0 else [[195., .5, .03], [0., 0., .09], [195., .5, .03]])   # twice for back
	_thumb = -1.0


func _input(event: InputEvent) -> void:
	if own_buttons and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E:
			request_toggle()
		elif event.keycode == KEY_R:
			request_reset()


# Defer all space queries until the physics step.
func request_toggle() -> void:
	_toggle = true
	set_physics_process(true)


func request_reset() -> void:
	_reset = true
	set_physics_process(true)


func _physics_process(dt: float) -> void:
	var pace := speed
	var was := _player.global_transform
	if _thumb >= 0:
		_thumb += dt
		_toggle = _toggle or _thumb > WAY_OUT and _full(_player.left)
	var halts := _player.pointer.enabled or Controls.headset_off
	if _player.pointer.enabled:
		pass   # the menu is open: nobody gets in or out
	elif _reset:
		_reset_pose()
		pace = speed   # put there at rest, not braked
	elif _toggle and not driving:
		_enter()
	elif _toggle and absf(speed) > ROLLS:
		_leaving = not own_buttons   # in the town it brakes first
	elif _toggle or _leaving and speed == 0 and not Controls.headset_off:   # a headset that lies somewhere stands nobody up
		_leaving = false
		_leave()
	_toggle = false
	_reset = false
	if not driving:
		if not _rock(pace, dt):   # it settles after the driver is out
			set_physics_process(false)
		return
	# Menu dismissal enables both providers again. Driving retains ownership until exit.
	_player.body.enabled = false
	_player.walker.enabled = false
	_player.turner.enabled = false
	var flat := not get_viewport().use_xr
	if halts:
		ask.halt(_player, _app.grabber, wheel, flat)
		_neutral = true
	else:
		ask.read(_player, _app.grabber, wheel, flat)
		_neutral = _neutral and not flat and not ask.idle()
		if _neutral or _leaving:
			ask.stop()
	_obey(dt)
	_rock(pace, dt)
	_ease_eye(dt)
	_player.global_transform = view() * _seat
	_bring(was)


# Do what is asked. A hand on the wheel steers at once, a stick or a key turns the wheel before your eyes.
func _obey(dt: float) -> void:
	if ask.by_hand:
		_let_go = true
		if speed == 0 and _steer != ask.steer:   # the front wheels turn while it stands, too
			_steer = ask.steer
			_instruments(0)
		_steer = ask.steer
		_drive(_steer, ask.gas * _gear, dt, ask.brake)
		return
	if ask.steer != 0:
		_let_go = false
	elif _let_go:
		ask.steer = move_toward(_steer, 0.0, minf(absf(speed), 4.0) * RUNS_BACK / WHEEL_LOCK * dt)
	if ask.stick.y != 0:   # else the gas would brake a car that goes forward, long after a tap on A
		_gear = 1
	_drive(ask.steer, ask.stick.y, dt, ask.brake)   # back brakes, and goes back once it stands


# This one is no wall to the car, and the box round the cabin does not push it out.
func _let_in(thing: Carried) -> void:
	if thing.body in _aboard:
		return
	_aboard.append(thing.body)
	_body.add_collision_exception_with(thing.body)
	ignore(thing.body.get_rid(), true)
	for rider in thing.riders:   # a barbecue has its lid on
		if is_instance_valid(rider) and rider.seat == thing:
			_let_in(rider)


# And all that is where the car is.
func _let_in_all() -> void:
	_test.transform = global_transform.translated_local(center)
	for found in get_world_3d().direct_space_state.intersect_shape(_test):
		var thing := Holdable.of(found.collider) as Carried
		if thing:
			_let_in(thing)


# Player.carrier: it has no floor for what you let go. That falls through onto the road.
func keep(_thing: Carried) -> bool:
	return false


# What you hold comes along.
func _bring(was: Transform3D) -> void:
	for c in _player.hands:
		var thing := _app.grabber.held(c) as Carried
		if thing:
			_let_in(thing)
	if _player.global_transform != was:
		if _player.pointer.enabled:
			carry_panel(_app, was, _player.global_transform)
		_player.carry_held(_player.global_transform * was.affine_inverse(), -global_basis.z * speed)


func _notify_travel() -> void:
	driving_changed.emit(driving)
	_app.set_meta("town_driving", driving)
	if _app.has_meta("town_travel"):
		_app.get_meta("town_travel").driving_changed(driving, Controls.KEYS)


# Metres from there to its nearer door. INF: too far to get in.
func door_from(point: Vector3) -> float:
	var p := to_local(point)
	if absf(p.x) > 2.3 or absf(p.z) > 1.65 or p.y < .3 or p.y > 2.4:
		return INF
	return Vector2(absf(p.x) - size.x * .5, p.z).length()


func _enter() -> void:
	var p := to_local(_player.head.global_position)
	if door_from(_player.head.global_position) == INF:
		return
	if _player.seated or _player._changing or not _player.body.enabled:
		return
	_side = -1 if p.x < 0 else 1
	_walk_enabled = _player.walker.enabled
	_turn_enabled = _player.turner.enabled
	_look = _player.head.basis
	_stood = _player.global_position.y - _player.body.global_position.y
	_player.climber.stop()
	for c in _player.hands:
		var held: Holdable = _app.grabber.held(c)
		if held and not held.roams():   # a letter box stays where it is
			_app.grabber.release(c)
	_let_in_all()   # what you let go in here last time may lie under the car

	if not get_viewport().use_xr:
		_player.head.basis = Basis.IDENTITY
	# The parking collider encloses the whole cabin. Leave tracked hands free inside.
	_body.collision_layer = Layers.WORLD
	driving = true
	Player.carrier = self
	_gear = 1
	_thumb = -1.0
	_neutral = true
	_notify_travel()
	_place_driver()
	_player.placed.emit()   # whatever carried you before, a board perhaps, has lost you


func _place_driver() -> void:
	# Only sample the tracked offset on entry or reset. Turning and leaning stay head tracked.
	var forward := -_player.head.basis.z
	var yaw := Basis(Vector3.UP, -atan2(-forward.x, -forward.z))
	_seat = Transform3D(yaw, eye - yaw * _player.head.position)
	level_eye(true)
	_player.global_transform = view() * _seat
	_player.reset_physics_interpolation()


# You recentred the headset: your eyes are at the seat's again, and you look ahead. In a blink, as in any seat.
func recentre() -> void:
	await _player._fade_to(1.0, Player.QUICK_FADE)
	if driving:
		_place_driver()
	_player._fade_to(0.0, Player.QUICK_FADE)


func _leave() -> void:
	var spot := exit_spot(_side)
	if not spot.is_finite():
		return
	var ahead := -_player.head.global_basis.z     # out there you go on looking where you look now
	_let_out()
	_player.spawn(spot, atan2(-ahead.x, -ahead.z))
	_player.reset_physics_interpolation()
	_notify_travel()
	_instruments(0)


# Somebody else has put you somewhere: left Y held, or the film. The car stands still.
func _placed() -> void:
	if driving and _player.global_position.distance_to((view() * _seat).origin) > .1:
		_let_out()
		_notify_travel()
		_instruments(0)


func _let_out() -> void:
	speed = 0
	_push = 0
	driving = false
	_leaving = false
	level_eye(false)
	Player.carrier = null
	ask.by_hand = false
	_thumb = -1.0
	_body.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	for c in _player.hands:
		if wheel.held_by(c):
			_app.grabber.release(c)
	for body: Variant in _aboard:   # a glass may have broken in here
		if is_instance_valid(body):
			_body.remove_collision_exception_with(body)
			ignore(body.get_rid(), false)
	_aboard.clear()
	_let_in_all()   # but not what still stands in it: the car would push that out, down through the road
	_player.walker.enabled = _walk_enabled
	_player.turner.enabled = _turn_enabled
	_player.body.enabled = true
	if not get_viewport().use_xr:
		_player.head.basis = _look
	# XR Tools teleport preserves the body-to-origin offset. The disabled body stayed behind, and your head may be
	# somewhere else in your room by now: you sat down for real, or recentred. So your head goes over the body first.
	_player.global_transform = _player.body.global_transform * _player.under_head(_stood).affine_inverse()


func _reset_pose() -> void:
	if not driving:
		var p := _start.affine_inverse() * _player.head.global_position
		if absf(p.x) < 1.25 and absf(p.z) < 2.58:
			return
	if _blocked(_start):
		if driving:                      # no, as every other car says it
			for c in _player.hands:
				Haptics.play(c, [[195., .5, .03], [0., 0., .09], [195., .5, .03]])
		return
	speed = 0
	_gear = 1
	_steer = 0
	_tilt = Vector3.ZERO
	_rocking = Vector3.ZERO
	_lean(_tilt)
	go(_start)
	if _land:
		_feel(_start.origin.x, _start.origin.z, _start.basis, _heights)
	reset_physics_interpolation()
	if _marks:
		_model.lift(_marks)
	_instruments(0)
	if driving:
		_neutral = true
		_place_driver()


func _lean(by: Vector3) -> void:
	_model.lean(by)


func _show(distance: float) -> void:
	_instruments(distance)


func _knock(pace: float) -> void:
	for hand in _player.hands:
		Haptics.pulse(hand, clampf(pace / top, .2, 1.), .12, 90.)


func _instruments(distance: float) -> void:
	if not ask.by_hand:
		wheel.show_at(-_steer * WHEEL_LOCK)
	_model.needle.rotation.z = 2.15 - absf(speed) * 4.3 / DIAL
	if _land:
		for i in 4:
			var tyre := _model.wheels[i]
			var k := (0 if tyre.position.x > 0 else 1) + (0 if tyre.position.z < 0 else 2)
			tyre.position.y = _axle + _rise(k, tyre.position)
	for tyre in _model.wheels:
		if tyre.position.z < 0:
			tyre.rotation.y = -_share(_steer) * LOCK
		if distance != 0:
			tyre.get_child(0).rotate_x(-distance / .322)
	if _marks:
		_model.mark(global_transform, _marks, speed, .55 if _locked else 0.0)
