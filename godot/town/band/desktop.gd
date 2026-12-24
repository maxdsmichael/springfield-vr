# A mouse can move independently of the camera at the podium. The arrow
# keys trace the same rebounds. Both move real controllers through the same
# recognition path as VR, with no key for "count a beat".
extends RefCounted
const Pulse := preload("res://town/band/pulse.gd")
const Sections := preload("res://town/band/sections.gd")
const KEYS := [KEY_Z, KEY_X, KEY_C, KEY_V, KEY_U, KEY_I, KEY_O, KEY_P]
const ARROWS := [KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_UP]
const PLANE := Vector2(.04, -.36)
var active := false
var section := -1
var _target := Vector2.ZERO
var _palm := Vector2.ZERO
var _height := 0.
var _speed := 0.
var _stroke := -1
var _swing := 0.
var _period := .5
var _three := false
var _triple := PackedInt32Array([0, 2, 3])


func begin(head: Node3D, facing: Basis) -> void:
	active = true
	section = -1
	_height = 0.
	_stroke = -1
	_target = Vector2(.11, -.33)
	_palm = _target
	head.global_basis = facing * Basis(Vector3.RIGHT, -.205)
	if DisplayServer.get_name() != "headless" and "--run-shot-script" not in OS.get_cmdline_user_args():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func input(event: InputEvent, pulse: Pulse, sections: Sections) -> bool:
	if event is InputEventMouseMotion:
		if _stroke >= 0:
			_stroke = -1
			_target = _palm
		_speed = 4.5
		_target += Vector2(event.relative.x, -event.relative.y) * .00145
		# Leave room above the ready position for the preparatory lift.
		var ceiling := -.078 if pulse.state == Pulse.RAISE else .063
		_target = _target.clamp(Vector2(-.32, -.45), Vector2(.40, ceiling))
		return true
	if event is InputEventMouseButton:
		if event.pressed and section >= 0:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_height = minf(.24, _height + .06)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_height = maxf(-.24, _height - .06)
		return true
	if event is InputEventKey:
		var key: int = event.physical_keycode if event.physical_keycode else event.keycode
		if key not in KEYS and key not in ARROWS:
			return false
		if event.pressed and not event.echo:
			if key in KEYS:
				var next := KEYS.find(key)
				sections.release()
				section = next if next != section else -1
				_height = 0.
				return true
			var index := ARROWS.find(key)
			_stroke = index if pulse.state == Pulse.PLAY or pulse.state == Pulse.PREP else -1
			_swing = -1.
			_period = pulse.period
			var beat := pulse._beat + int(pulse.state == Pulse.PLAY)
			_three = index == 0 and pulse.direction(beat + 1) == Pulse.OUT
			_target = PLANE + Pulse.four(index)
			if key == KEY_UP and _stroke < 0:
				_target = Vector2(.13, .048 if pulse.state == Pulse.READY else -.088)
			# Equal travel time keeps the long outward stroke from dragging.
			_speed = _palm.distance_to(_target) / .090
		return true
	return false


func _sweep(dt: float) -> void:
	if _stroke < 0 or _swing < 0.:
		_palm = _palm.move_toward(_target, dt * _speed)
		if _palm == _target:
			_swing = 0.
		return
	# Wait partway through the rebound until the next arrow. Up
	# marks four inside three, then sweeps up for the next one.
	var until := .72 if _stroke == 1 or _stroke == 2 else .5
	_swing = minf(until, _swing + dt / _period)
	if _three:
		_palm = PLANE + Pulse.trace(_swing, _triple)
	else:
		_palm = PLANE + Pulse.four(_stroke + _swing)


func move(player: Player, facing: Basis, players: Sections.Players, sections: Sections, dt: float) -> void:
	_sweep(dt)
	var eye := player.head.global_position
	# The cork is a little below the tip. Keep the full gesture in view.
	var wrist := facing * Basis(Vector3.UP, .36 - .30 * _palm.x) * Basis(Vector3.RIGHT, -.325)
	player.right.global_transform = Transform3D(wrist, eye + facing * Vector3(.108 + _palm.x, _palm.y, -.56))
	var up := _height if section >= 0 and sections.group == section else 0.
	var left := eye + facing * Vector3(-.32, -.31 + up, -.46)
	if section >= 0:
		var seat: int = sections.groups[section][0]
		player.left.look_at_from_position(left, players.sources[seat].global_position)
	else:
		player.left.global_transform = Transform3D(facing, eye + facing * Vector3(-.29, -.68, -.14))
