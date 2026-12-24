# A loose pillow's give, for the PC's drawing of one. Held, it hangs from the hand and its ends trail
# behind every move. Thrown or dropped, it flattens against what it meets and plumps up again.
# Only the drawing bends (shaders/soft_flop.gdshaderinc): the body the physics knows stays as it was.
# It works from the first touch until it lies still, then stops.
extends Node

const HANGS := 0.05         # metres: how far a point 30 cm from the hand droops
const MOST := 0.085         # and the furthest it may trail
const LAGS := 0.55          # how much of a change of speed its ends are left behind by
const SPRING := 190.0       # per second squared
const CALMS := 11.0         # per second
const FLAT := 0.5           # the hardest landing takes this share of it
const PINCH := 0.16         # and a closed hand this much

var item: Carried
var look: MeshInstance3D
var _trail := Vector3.ZERO    # in the world, so turning the pillow over drags its ends too
var _trail_speed := Vector3.ZERO
var _way := Vector3.FORWARD   # the direction it is flattened in, in its own frame
var _thin := Vector3.FORWARD  # through it, face to face
var _face := 0.0              # how far along that the struck face is: it stays, and the rest comes to it
var _flat := 0.0
var _flat_speed := 0.0
var _was := Vector3.ZERO


func fit(part: MeshInstance3D) -> void:
	name = "PillowGive"
	look = part
	item = part.get_meta("carried")
	_thin = Vector3.ZERO
	_thin[item.box.size.min_axis_index()] = 1.0
	item.body.add_child(self)
	set_physics_process(false)
	item.taken.connect(_wake.unbind(1))
	item.hit.connect(func(_by: Node3D, at: Vector3, speed: float): _press(at, speed))
	item.body.body_entered.connect(func(other: Node):
		var at := item._met(other)
		if at.is_finite():
			_press(at, item.moving().length()))


func _wake() -> void:
	_was = item.body.linear_velocity
	look.lod_bias = 100.0   # every corner, to bend at
	set_physics_process(true)


func _press(at: Vector3, speed: float) -> void:
	if speed < 0.4:
		return
	# Mostly through its thickness: that is where the stuffing can go.
	var from := item.body.to_local(at).direction_to(item.box.get_center())
	_way = (from + _thin * signf(from.dot(_thin)) * 0.8).normalized()
	_face = item.body.to_local(at).dot(_way)
	_flat_speed = maxf(_flat_speed, minf(speed, 5.0) * 2.4)
	_wake()


func _physics_process(dt: float) -> void:
	var body := item.body
	var held := item.holder != null
	var change := (body.linear_velocity - _was).limit_length(4.0)
	_was = body.linear_velocity
	var rest := Vector3.DOWN * HANGS if held else Vector3.ZERO
	_trail_speed += (rest - _trail) * SPRING * dt - _trail_speed * CALMS * dt - change * LAGS
	_trail = (_trail + _trail_speed * dt).limit_length(MOST)
	var full := PINCH if held else 0.0
	if held and _flat_speed < 0.1:
		_way = _thin
		_face = item.box.get_center().dot(_thin)
	_flat_speed += ((full - _flat) * SPRING - _flat_speed * CALMS) * dt
	_flat = clampf(_flat + _flat_speed * dt, -0.12, FLAT)
	if item.lies_still() and _trail.length() < 0.0008 and _trail_speed.length() < 0.01 and absf(_flat) < 0.003 and absf(_flat_speed) < 0.03:
		_trail = Vector3.ZERO
		_trail_speed = Vector3.ZERO
		_flat = 0.0
		_flat_speed = 0.0
		look.lod_bias = 1.0
		set_physics_process(false)
	var turn := body.global_basis.orthonormalized().inverse()
	if held:
		look.set_instance_shader_parameter(&"flop_from", (body.to_local(item.holder.global_position)).clamp(item.box.position, item.box.end))
	elif item.lies_still():
		look.set_instance_shader_parameter(&"flop_from", item.box.get_center())
	look.set_instance_shader_parameter(&"flop", turn * _trail)
	look.set_instance_shader_parameter(&"squash", Vector4(_way.x, _way.y, _way.z, _flat))
	look.set_instance_shader_parameter(&"squash_from", _face)
