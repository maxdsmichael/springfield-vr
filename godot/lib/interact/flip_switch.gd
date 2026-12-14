# A short toggle has two stops. A fingertip sweeps the tip across centre, or
# the Grabber takes it and the hand carries it up or down. A poke has no travel.
class_name FlipSwitch
extends Holdable

signal flipped(down: bool, hand: XRController3D)

const CATCH := 0.002     # metres beyond centre before the spring takes over
const PAD := 0.025       # fingertip and cap together, across the shaft
const CLEAR := 0.065     # withdraw before another free flick

var down := false
var _pivot: Node3D
var _straight: Basis
var _arm: float
var _throw: float
var _height := 0.0
var _grabber: HandGrabber
var _near := {}          # controller -> last fingertip, only while beside the switch
var _finger: XRController3D
var _clear_of: XRController3D
var _start_y: float


# The shaft points along the pivot's local +Z when straight out.
func build(pivot: Node3D, tip: MeshInstance3D, tilt: float, grabber: HandGrabber) -> void:
	_pivot = pivot
	_straight = pivot.basis
	_arm = pivot.global_position.distance_to(tip.global_position)
	_throw = _arm * sin(tilt)
	_grabber = grabber
	within = 0.045
	locks_hand = false   # the tip turns through twice the tilt under a sliding hand
	tip.add_child(self)
	taken.connect(_take)
	released.connect(_release)
	set_physics_process(false)
	set_down(false)

	# Wake only for a hand near the pivot. The area never blocks the fingers.
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = Layers.HANDS
	area.monitorable = false
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = _arm + 0.10
	area.add_child(shape)
	area.body_entered.connect(_enter)
	area.body_exited.connect(_exit)
	pivot.add_child(area)


func _enter(body: Node3D) -> void:
	var hand := body.get_parent() as XRController3D
	if hand:
		_near[hand] = Hands.fingertip(hand)
		set_physics_process(true)


func _exit(body: Node3D) -> void:
	var hand := body.get_parent() as XRController3D
	_near.erase(hand)
	if _finger == hand:
		_finger = null
		_rest()
	if _clear_of == hand:
		_clear_of = null
	set_physics_process(holder != null or not _near.is_empty())


func _take(hand: XRController3D) -> void:
	_finger = null
	# Keep any travel the fingertip already made before the grip closed.
	_start_y = hand.global_position.y + _stop() - _height
	set_physics_process(true)


func _release(hand: XRController3D) -> void:
	_clear_of = hand
	_rest()
	set_physics_process(not _near.is_empty())


func set_down(value: bool) -> void:
	down = value
	_finger = null
	_rest()


func _rest() -> void:
	_show(_stop())


func _stop() -> float:
	return -_throw if down else _throw


func _show(height: float) -> void:
	if not is_equal_approx(_height, height):
		_height = height
		_pivot.basis = _straight * Basis(Vector3.RIGHT, -asin(height / _arm))


func _drive(hand: XRController3D, y: float) -> void:
	var direction := 1.0 if down else -1.0
	var moved := maxf(0.0, (y - _start_y) * direction)
	if moved < _throw + CATCH:
		_show(_stop() + direction * moved)
		return
	set_down(not down)
	_start_y = y
	_clear_of = hand
	flipped.emit(down, hand)


func _physics_process(_dt: float) -> void:
	if holder:
		_drive(holder, holder.global_position.y)
		return
	for hand: XRController3D in _near:
		var last: Vector3 = _near[hand]
		var point := Hands.fingertip(hand)
		_near[hand] = point
		var tip := part.global_position
		if hand == _clear_of:
			if point.distance_to(tip) > CLEAR:
				_clear_of = null
			continue
		if _finger != null and hand != _finger:
			continue
		var across := Vector2(point.x - tip.x, point.z - tip.z)
		if across.length_squared() > PAD * PAD or _grabber.held(hand) or last.distance_to(point) > 0.12:
			if _finger == hand:
				_finger = null
				_rest()
			continue
		var direction := 1.0 if down else -1.0
		if _finger == null:
			# Cross the exposed end from its raised side, even in one fast frame.
			var from := (last.y - tip.y) * direction
			var to := (point.y - tip.y) * direction
			if from > 0.006 or to <= maxf(0.0, from):
				continue
			_finger = hand
			_start_y = tip.y
		if (point.y - _start_y) * direction < -0.01:
			_finger = null
			_rest()
		else:
			_drive(hand, point.y)
