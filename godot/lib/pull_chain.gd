# A weighted pull, measured from the existing cord. The switch still decides
# how far the chain has been pulled and when it clicks. Keep its actual grip
# on the swinging bead, including when someone picks up or tips the lamp.
extends Node3D

var button: PushButton
var cord: MeshInstance3D
var _length: float
var _gap: float
var _bob: Vector3
var _velocity: Vector3
var _last: Vector3
var _grip_offset: Vector3


func attach(switch: PushButton, string: MeshInstance3D) -> void:
	name = "PullChain"
	button = switch
	cord = string
	var box := cord.get_aabb()
	var top := cord.to_global(box.get_center() + Vector3.UP * box.size.y * .5)
	button.part.get_parent().add_child(self)
	global_position = top
	_length = top.distance_to(button.part.global_position)
	_gap = _length - box.size.y
	button.grip.taken.connect(_take)
	button.grip.released.connect(wake.unbind(1))
	button.stroke_changed.connect(wake)
	set_notify_transform(true)
	reset()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and button != null:
		wake()


func _take(hand: XRController3D) -> void:
	_grip_offset = _bob - hand.global_position
	wake()


func wake() -> void:
	set_physics_process(true)


func reset() -> void:
	_last = global_position
	_velocity = Vector3.ZERO
	_bob = _last + Vector3.DOWN * (_length + button.depth)
	_pose()
	set_physics_process(false)


func _physics_process(dt: float) -> void:
	var anchor := global_position
	if _last.distance_squared_to(anchor) > .0625 or dt > .08:
		reset()
		return
	var hand := button.grip.holder
	var radius := _length + button.depth
	var old := _bob
	var goal := anchor + Vector3.DOWN * radius
	if hand:
		var reach := hand.global_position + _grip_offset - anchor
		reach.y = minf(reach.y, -.025)
		_bob = anchor + reach.normalized() * radius
	else:
		# Constrain the end mass to a sphere. A moving support imparts its
		# velocity through the string, a stationary support costs no ticks.
		_velocity = _velocity * exp(-2.7 * dt) + Vector3.DOWN * (9.81 * dt)
		var next := _bob + _velocity * dt - anchor
		_bob = anchor + next.normalized() * radius
	_velocity = ((_bob - old) / maxf(dt, .0001)).limit_length(2.5)
	if not hand and _last.is_equal_approx(anchor) and _bob.distance_squared_to(goal) < .000001 \
			and _velocity.length_squared() < .0001:
		reset()
		return
	_last = anchor
	_pose()


func _pose() -> void:
	button.part.global_position = _bob
	var along := global_position - _bob
	var up := along.normalized()
	var basis_up := Basis(Quaternion(Vector3.UP, up))
	var stretch := (along.length() - _gap) / (_length - _gap)
	basis_up.y *= stretch
	cord.global_transform = Transform3D(basis_up, (_bob + global_position + up * _gap) * .5)
