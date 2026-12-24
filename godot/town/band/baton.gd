# The cork is the handle, so reaching over the desk for a page does
# not pick up the tip. The Grabber owns both latching and releasing.
extends Holdable
const CORK := AABB(Vector3(-.014, 0, -.014), Vector3(.028, .076, .028))
const POSE := Basis(Vector3.RIGHT, -1.16)
# Drumsticks use the same grip and return motion with a longer handle.
var handle := CORK
var length := .412
var balance := .033
var automatic: Transform3D
var _returning := false
var _return_time := 0.
var _from: Transform3D
var _pick: AnimatableBody3D


func _ready() -> void:
	latchable = true
	locks_hand = false
	within = .082
	priority = 1
	set_process(false)
	taken.connect(_take)
	released.connect(_return)
	# The desktop hand stops on the first surface under the cursor.
	# In VR the tracked palm can already reach the cork directly.
	if not get_viewport().use_xr:
		_pick = AnimatableBody3D.new()
		_pick.sync_to_physics = false
		_pick.collision_layer = 0
		_pick.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = handle.size + Vector3.ONE * .015
		shape.position = handle.get_center()
		_pick.add_child(shape)
		part.add_child(_pick)


func present(on: bool) -> void:
	enabled = on
	if _pick:
		_pick.collision_layer = Layers.HAND_WORLD if on and not holder else 0


func _reach_box() -> AABB:
	return handle


func reach(point: Vector3) -> float:
	var p := part.to_local(point)
	return p.distance_to(p.clamp(handle.position, handle.end))


func guide(at: Transform3D) -> void:
	automatic = at
	if not holder and not _returning:
		part.transform = automatic


func _take(_hand: XRController3D) -> void:
	# The desktop picking shape mustn't push the fingers off their cork.
	if _pick:
		_pick.collision_layer = 0
	_returning = false
	set_process(true)
	_process(0.)


func _return(_hand: XRController3D) -> void:
	if _pick and enabled:
		_pick.collision_layer = Layers.HAND_WORLD
	_from = part.transform
	_returning = true
	_return_time = 0.
	set_process(true)


func tidy() -> void:
	if not holder:
		_returning = false
		part.transform = automatic
		set_process(false)


# The podium reads this frame's tracked tip even if the stick mesh is
# drawn later in tree order. Don't put an extra frame in the downbeat.
func tip() -> Vector3:
	return holder.global_transform * (POSE.y * (length - balance))


func _process(dt: float) -> void:
	if holder:
		# Draw the cork in the palm that stopped at the desk, while
		# tip() still samples the tracked hand without a physics tick of lag.
		var palm := Hands.collision_hand(holder)
		var at := palm.global_transform if palm else holder.global_transform
		part.global_transform = at * Transform3D(POSE, -POSE.y * balance)
	elif _returning:
		_return_time += dt
		var f := smoothstep(0., .39, _return_time)
		part.transform = _from.interpolate_with(automatic, f)
		part.position.y += .115 * sin(PI * f)
		if f == 1.:
			tidy()
