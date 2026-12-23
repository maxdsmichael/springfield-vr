extends Node3D

signal driving_changed(active: bool)

const Coachwork := preload("res://town/vehicle/coachwork.gd")
const EYE := Vector3(-.40, 1.17, 0)
const SIZE := Vector3(1.89, 1.34, 4.53)
const CENTER := Vector3(0, .82, 0)
const SOLID := Layers.WORLD | Layers.FURNITURE | Layers.STEPS | Layers.DOORS
const MAX_SPEED := 8.0
const WHEEL := Vector2(.781, 1.39)
const ROLL := .7          # rounder than the tyre, so a kerb is a gentle bump
const STEPS := [0.0, -.14, .14, -.28, .28, -.42, .42]
const DROP := .3          # a wheel does not climb or drop further than this at once: that is a wall

var driving := false
var speed := 0.0
var _steer := 0.0
var _locked := false          # braking so hard that the tyres slide
var _app: Node
var _player: Player
var _start: Transform3D
var _seat: Transform3D
var _walking_offset: Transform3D
var _look: Basis
var _side := -1.0
var _model := Coachwork.new()
var _marks: Node    # none in the test yard
var _tilt := Vector3.ZERO     # how the body leans on its springs, and how fast that changes
var _rocking := Vector3.ZERO
var _body := StaticBody3D.new()
var _test := PhysicsShapeQueryParameters3D.new()
var _clearance := PhysicsShapeQueryParameters3D.new()
var _floor := PhysicsRayQueryParameters3D.new()
var _land: RefCounted      # the hills, if there are any
var _heights := PackedFloat32Array([0, 0, 0, 0])
var _axle := 0.0
var _toggle := false
var _reset := false
var _neutral := false
var _walk_enabled: bool
var _turn_enabled: bool


func setup(app: Node, start: Vector3) -> void:
	_app = app
	_land = app.get("terrain")
	_player = app.player
	_start = Transform3D(Basis(Vector3.UP, -PI/2), start)
	global_transform = _start
	_model.build(self)
	if "house" in app:
		_marks = app.house.wheel_marks
	if "landscape" in app:
		for paint in _model.finishes():
			paint.set_shader_parameter("coated", true)
			app.landscape.painted.append(paint)
	_body.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	_body.collision_mask = 0
	add_child(_body)
	var shape := BoxShape3D.new()
	shape.size = SIZE
	var solid := CollisionShape3D.new()
	solid.shape = shape
	solid.position = CENTER
	_body.add_child(solid)
	_test.shape = shape
	_test.collision_mask = SOLID
	_axle = _model.wheels[0].position.y
	_test.exclude = [_body.get_rid()]
	if _land:
		_test.exclude = [_body.get_rid()] + _land.solid   # the wheels feel the hills themselves
		_feel(start.x, start.z, _start.basis, _heights)
	var space := BoxShape3D.new()
	space.size = Vector3(.54, 1.95, .54)
	_clearance.shape = space
	_clearance.collision_mask = SOLID
	_floor.collision_mask = Layers.WORLD | Layers.STEPS
	_player.left.button_pressed.connect(_left_button)
	_player.right.button_pressed.connect(_right_button)
	_app.set_meta("town_driving", false)
	set_physics_process(false)


func _left_button(button: String) -> void:
	if button == "ax_button" and not (_app.get("opening") and _app.opening.active):   # in the film it is a button of the film
		request_toggle()


func _right_button(button: String) -> void:
	if driving and button == "by_button":
		request_reset()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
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
	if _player.pointer.enabled:
		speed = 0
		_neutral = true
		_instruments(0)
	elif _app.grabber.holding.is_empty():
		if _reset:
			_reset_pose()
			pace = speed   # put there at rest, not braked
		elif _toggle:
			if driving:
				_leave()
			else:
				_enter()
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
	if _app.grabber.resting.size() != 2:
		_app.grabber.resting.assign(_player.hands)
	if not _player.pointer.enabled:
		var stick := _player.left.get_vector2("primary")
		stick.x += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		stick.y += float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
		if _neutral and (not get_viewport().use_xr or stick.length() < .16):
			_neutral = false
		if not _neutral:
			_drive(_axis(stick.x), _axis(stick.y), dt)
	_rock(pace, dt)
	_player.global_transform = _level() * _seat


func _axis(value: float) -> float:
	return signf(value) * clampf((absf(value) - .14) / .86, 0, 1)


func _notify_travel() -> void:
	driving_changed.emit(driving)
	_app.set_meta("town_driving", driving)
	if _app.has_meta("town_travel"):
		_app.get_meta("town_travel").driving_changed(driving)


func _enter() -> void:
	var p := to_local(_player.head.global_position)
	if absf(p.x) > 2.3 or absf(p.z) > 1.65 or p.y < .3 or p.y > 2.4:
		return
	if _player.seated or _player._changing or not _player.body.enabled:
		return
	_side = -1 if p.x < 0 else 1
	_walk_enabled = _player.walker.enabled
	_turn_enabled = _player.turner.enabled
	_look = _player.head.basis
	_walking_offset = _player.body.global_transform.affine_inverse() * _player.global_transform
	_player.climber.stop()
	if not get_viewport().use_xr:
		_player.head.basis = Basis.IDENTITY
	# The parking collider encloses the whole cabin. Leave tracked hands free inside.
	_body.collision_layer = Layers.WORLD
	driving = true
	_notify_travel()
	_place_driver()


# The cabin pitches and rolls with the road. Your view stays upright: a tilted horizon makes people ill.
func _level() -> Transform3D:
	var turned := Basis(Vector3.UP, global_rotation.y)
	return Transform3D(turned, to_global(EYE) - turned * EYE)


func _place_driver() -> void:
	# Only sample the tracked offset on entry or reset. Turning and leaning stay head tracked.
	var forward := -_player.head.basis.z
	var yaw := Basis(Vector3.UP, -atan2(-forward.x, -forward.z))
	_seat = Transform3D(yaw, EYE - yaw * _player.head.position)
	_player.global_transform = _level() * _seat
	_player.reset_physics_interpolation()
	_neutral = true


func _leave() -> void:
	if absf(speed) > .12:
		return
	for side: float in [_side, -_side]:
		for offset: float in [0.0, .65, -.65]:
			var spot := _exit_point(side, offset)
			if not spot.is_finite():
				continue
			speed = 0
			driving = false
			_body.collision_layer = Layers.WORLD | Layers.HAND_WORLD
			_app.grabber.resting.clear()
			_player.walker.enabled = _walk_enabled
			_player.turner.enabled = _turn_enabled
			_player.body.enabled = true
			if not get_viewport().use_xr:
				_player.head.basis = _look
			# XR Tools teleport preserves the body-to-origin offset. The disabled body
			# stayed behind, so restore the walking offset before it is sampled.
			_player.global_transform = _player.body.global_transform * _walking_offset
			_player.spawn(spot, global_rotation.y)
			_player.reset_physics_interpolation()
			_notify_travel()
			_instruments(0)
			return


func _exit_point(side: float, offset: float) -> Vector3:
	var spot := to_global(Vector3(1.49 * side, 0, offset))
	var world := get_world_3d().direct_space_state
	_floor.from = spot + Vector3.UP * .35
	_floor.to = spot - Vector3.UP * .30
	_floor.collision_mask = Layers.WORLD | Layers.STEPS
	var hit := world.intersect_ray(_floor)
	if hit.is_empty() or hit.normal.y < .86:
		return Vector3.INF
	spot = hit.position
	# Include the gap to the door so a narrow wall cannot be crossed on dismount.
	_clearance.transform = Transform3D(Basis(Vector3.UP, global_rotation.y),
			spot + Vector3.UP * (1.01 + .38 * sqrt(1.0 / (hit.normal.y * hit.normal.y) - 1.0)))
	if not world.intersect_shape(_clearance, 1).is_empty():
		return Vector3.INF
	_floor.from = to_global(Vector3(side * .96, .84, offset))
	_floor.to = spot + Vector3.UP * .84
	_floor.collision_mask = SOLID
	if not world.intersect_ray(_floor).is_empty():
		return Vector3.INF
	return spot


func _blocked(pose: Transform3D) -> bool:
	_test.transform = pose.translated_local(CENTER)
	return not get_world_3d().direct_space_state.intersect_shape(_test, 1).is_empty()


func _reset_pose() -> void:
	if not driving:
		var p := _start.affine_inverse() * _player.head.global_position
		if absf(p.x) < 1.25 and absf(p.z) < 2.58:
			return
	if _blocked(_start):
		return
	speed = 0
	_steer = 0
	_tilt = Vector3.ZERO
	_rocking = Vector3.ZERO
	_model.lean(_tilt)
	global_transform = _start
	if _land:
		_feel(_start.origin.x, _start.origin.z, _start.basis, _heights)
	reset_physics_interpolation()
	if _marks:
		_model.lift(_marks)
	_instruments(0)
	if driving:
		_place_driver()


func _drive(steer: float, pedal: float, dt: float) -> void:
	if speed == 0 and pedal == 0 and _steer == steer:
		return
	_steer = move_toward(_steer, steer, dt * 2.4)
	var target := pedal * (MAX_SPEED if pedal > 0 else 3.2)
	var rate := 5.4 if target * speed < 0 else (1.95 if target == 0 else 2.7)
	_locked = target * speed < 0 and absf(pedal) > .9 and absf(speed) > 2.0   # the pedal to the floor
	speed = move_toward(speed, target, dt * rate)
	# Bicycle model. Bound each step even on a long frame, including bumper swing.
	var steps := maxi(1, ceili(absf(speed * dt) / .075))
	var distance := speed * dt / steps
	for i in steps:
		if distance == 0:
			break
		var yaw := clampf(-speed * tan(_steer * .55) / 2.78, -.78, .78) * dt / steps
		var next := Transform3D(Basis(Vector3.UP, global_rotation.y), global_position).translated_local(Vector3(0, 0, 1.39))
		next = next.rotated_local(Vector3.UP, yaw).translated_local(Vector3(0, 0, -1.39 - distance))
		next = _ride(next)
		if not next.is_finite() or _blocked(next):
			if absf(speed) > .5:   # felt in both hands, and the nose dips
				for hand: XRController3D in [_player.left, _player.right]:
					Haptics.pulse(hand, clampf(absf(speed) / MAX_SPEED, .2, 1.), .12, 90.)
			speed = 0
			break
		global_transform = next
		_instruments(distance)
	if speed == 0:
		_instruments(0)


# How high each wheel stands: front right, front left, back right, back left.
func _feel(x: float, z: float, turned: Basis, into: PackedFloat32Array) -> void:
	var ahead := -turned.z
	for i in 4:
		var side := turned.x * (WHEEL.x if i % 2 == 0 else -WHEEL.x) + ahead * (WHEEL.y if i < 2 else -WHEEL.y)
		var top := -INF
		for step: float in STEPS:
			top = maxf(top, _land.ground(x + side.x + ahead.x * step, z + side.z + ahead.z * step)
					+ sqrt(ROLL * ROLL - step * step) - ROLL)
		into[i] = top + _land.G


# Set the car down on its four wheels. No answer means a wheel met a wall or an edge.
func _ride(flat: Transform3D) -> Transform3D:
	if not _land:
		return flat
	var next := PackedFloat32Array([0, 0, 0, 0])
	_feel(flat.origin.x, flat.origin.z, flat.basis, next)
	for i in 4:
		if absf(next[i] - _heights[i]) > DROP:
			return Transform3D(Basis(), Vector3.INF)
	var rise := (next[0] + next[1] - next[2] - next[3]) / (4 * WHEEL.y)
	var lean := (next[0] + next[2] - next[1] - next[3]) / (4 * WHEEL.x)
	var ahead := (Vector3.UP * rise - flat.basis.z).normalized()
	var across := (flat.basis.x + Vector3.UP * lean).normalized()
	var up := across.cross(ahead).normalized()
	var pose := Transform3D(Basis(ahead.cross(up), up, -ahead), flat.origin)
	pose.origin.y = (next[0] + next[1] + next[2] + next[3]) / 4
	# The bumpers reach well past the wheels, and meet a garden wall first.
	for corner: Vector3 in [Vector3(-.9, .35, -2.2), Vector3(.9, .35, -2.2), Vector3(-.9, .35, 2.2), Vector3(.9, .35, 2.2)]:
		var at := pose * corner
		if _land.ground(at.x, at.z) + _land.G > at.y:
			return Transform3D(Basis(), Vector3.INF)
	_heights = next
	return pose


# The body on its springs: it squats as the car pulls away, dips as it brakes and leans out of a bend.
# Only speed and steering push it. True until it is still again.
func _rock(before: float, dt: float) -> bool:
	if speed == before and speed == 0 and _tilt == Vector3.ZERO and _rocking == Vector3.ZERO:
		return false
	var pull := clampf((speed - before) / dt, -40., 40.)
	var bend := -speed * speed * tan(_steer * .55) / 2.78
	var rest := Vector3(.0042 * pull, 0, -.0042 * clampf(bend, -6.3, 6.3))
	_rocking += (68. * (rest - _tilt) - 7.4 * _rocking) * dt
	_tilt = (_tilt + _rocking * dt).clampf(-.04, .04)
	if speed == 0 and _tilt.length() < .0004 and _rocking.length() < .004:
		_tilt = Vector3.ZERO
		_rocking = Vector3.ZERO
	_model.lean(_tilt)
	return true


func _instruments(distance: float) -> void:
	_model.steering.rotation.z = -_steer * 2.38
	_model.needle.rotation.z = 2.15 - absf(speed) * 4.3 / MAX_SPEED
	if _land:
		# One wheel on a kerb rises by itself.
		for i in 4:
			var wheel := _model.wheels[i]
			var k := (0 if wheel.position.x > 0 else 1) + (0 if wheel.position.z < 0 else 2)
			var plane := to_global(Vector3(wheel.position.x, 0, wheel.position.z)).y
			wheel.position.y = _axle + clampf(_heights[k] - plane, -.1, .1)
	for wheel in _model.wheels:
		if wheel.position.z < 0:
			wheel.rotation.y = -_steer * .55
		if distance != 0:
			wheel.get_child(0).rotate_x(-distance / .322)
	if _marks:
		_model.mark(global_transform, _marks, speed, .55 if _locked else 0.0)
