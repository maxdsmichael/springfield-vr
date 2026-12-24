# The wheels of a thing you can carry, push and throw: a skateboard, a barbecue, a snow blower. Each is a
# part of the prop with "wheel": true in its spec. While it stands on something it turns exactly as far as
# the ground passes under it, whoever moves the prop, and lifted off it spins on for a moment. Outdoors it
# leaves its track (lib/wheel_marks.gd). It works only while the prop moves or is held.
extends Node3D

const COAST := 1.4       # how quickly a lifted wheel runs down, each second
const REST := .25        # radians a second: slower than this it has stopped
const LIMIT := 170.0     # radians a second: a skateboard's small wheels at 4.7 metres a second

class Wheel:
	var part: MeshInstance3D
	var rest: Transform3D
	var axle: Vector3    # in the prop's frame, like rest
	var radius: float
	var width: float
	var marks := true    # one of the wheels that share a track draws it
	var hub := Vector3.INF
	var turned := 0.0
	var spin := 0.0

var wheels: Array[Wheel] = []
var ridden := false      # a rider sets the prop's place (board_ride.gd), so it is frozen and still rolls,
var level := Transform3D.IDENTITY   # and this takes the tilt of the deck out again: the wheels stay on the ground
var _carried: Carried
var _marks: Node
var _ray := PhysicsRayQueryParameters3D.new()


# Fits them to a prop just made loose, if it has any.
static func fit(carried: Carried, marks: Node) -> void:
	var it: Node3D
	for part: Node in carried.looks.get_children():
		if not part is MeshInstance3D or not House.extras(part).has("wheel"):
			continue
		if it == null:
			it = new()
		var size: Vector3 = part.mesh.get_aabb().size
		var wheel := Wheel.new()
		wheel.part = part
		wheel.rest = part.transform
		wheel.axle = Vector3.RIGHT if size.x < size.z else Vector3.BACK
		wheel.radius = size.y * .5
		wheel.width = minf(size.x, size.z)
		for other in it.wheels:
			if absf((other.rest.origin - wheel.rest.origin).dot(wheel.axle)) < .02:
				wheel.marks = false
		it.wheels.append(wheel)
	if it:
		it._start(carried, marks)


func _start(carried: Carried, marks: Node) -> void:
	name = "Wheels"
	_carried = carried
	_marks = marks
	_ray.exclude = [carried.body.get_rid()]
	carried.body.add_child(self)
	var wake := func(_a = null, _b = null, _c = null): set_physics_process(true)
	carried.taken.connect(wake)
	carried.hit.connect(wake)
	carried.body.sleeping_state_changed.connect(wake)
	set_physics_process(false)


func ride(on: bool) -> void:
	ridden = on
	level = Transform3D.IDENTITY
	set_physics_process(true)


func _physics_process(dt: float) -> void:
	var body := _carried.body
	var frame := body.global_transform * level
	var turning := false
	_ray.collision_mask = body.collision_mask
	for wheel in wheels:
		var hub: Vector3 = frame * wheel.rest.origin
		var axle: Vector3 = (frame.basis * wheel.axle).normalized()
		var moved := hub - wheel.hub
		wheel.hub = hub
		var down := Vector3.DOWN - axle * Vector3.DOWN.dot(axle)
		var on_ground := false
		if down.length() > .6:   # lying on its side it touches nothing with its rim
			_ray.from = hub
			_ray.to = hub + down.normalized() * (wheel.radius + .014)
			var met := get_world_3d().direct_space_state.intersect_ray(_ray)
			on_ground = not met.is_empty()
			if on_ground and moved.is_finite() and moved.length() < .5:
				var travel := moved.dot(axle.cross(Vector3.UP).normalized())
				wheel.spin = clampf(travel / wheel.radius / dt, -LIMIT, LIMIT)
				if wheel.marks and _marks and absf(travel) > .0005:
					_marks.roll(wheel.part.get_instance_id(), met.position, wheel.width, travel / dt)
		if not on_ground:
			wheel.spin *= maxf(0.0, 1.0 - COAST * dt)
			if _marks:
				_marks.lift(wheel.part.get_instance_id())
		if absf(wheel.spin) > REST:
			turning = true
			wheel.turned = fmod(wheel.turned + wheel.spin * dt, TAU)
		elif not on_ground:
			wheel.spin = 0.0
		wheel.part.transform = level * Transform3D(Basis(wheel.axle, wheel.turned) * wheel.rest.basis, wheel.rest.origin)
	if not turning and not ridden and _carried.holder == null and (body.sleeping or body.freeze):
		set_physics_process(false)
