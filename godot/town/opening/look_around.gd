extends RefCounted
## Only the film camera moves. Its transform can include a banked turn, so
## keep the complete basis until the first time the viewer turns the lens.

var moved := false
var dragging := false
var _start := Transform3D.IDENTITY
var _yaw := 0.0
var _pitch := 0.0


func reset(camera: Camera3D) -> void:
	dragging = false
	if moved:
		camera.global_transform = _start
		moved = false


func _remember(camera: Camera3D) -> void:
	if not moved:
		_start = camera.global_transform
		_yaw = camera.global_rotation.y
		_pitch = camera.global_rotation.x
		moved = true


func turn(camera: Camera3D, by: Vector2) -> void:
	_remember(camera)
	_yaw -= by.x
	_pitch = clampf(_pitch + by.y, -1.54, 1.54)
	camera.global_rotation = Vector3(_pitch, _yaw, 0)


func move(camera: Camera3D, direction: Vector3, distance: float) -> void:
	_remember(camera)
	var offset := camera.global_basis.x * direction.x + Vector3.UP * direction.y + camera.global_basis.z * direction.z
	camera.global_position += offset.limit_length() * distance


func step(camera: Camera3D, player: Node, cinema: bool, dt: float) -> bool:
	var direction := Vector3.ZERO
	var speed := 3.4
	var changed := false
	dt = minf(dt, .05)
	if cinema:
		var stick: Vector2 = player.left.get_vector2("primary")
		var aim: Vector2 = player.right.get_vector2("primary")
		if stick.length_squared() > .04:
			direction = Vector3(stick.x, 0, -stick.y)
		if aim.length_squared() > .04:
			turn(camera, aim * dt * 1.6)
			changed = true
	else:
		direction.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		direction.y = float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
		direction.z = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		if Input.is_key_pressed(KEY_SHIFT):
			speed *= 5.0
	if not direction.is_zero_approx():
		move(camera, direction, speed * dt)
		changed = true
	return changed
