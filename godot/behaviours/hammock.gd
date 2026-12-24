# Behaviour "hammock": Homer's backyard canvas hammock strung between two shade trees near Flanders' fence.
#
# Pat or grab the canvas sling to lounge back in the hammock facing across the lawn toward Bart's
# treehouse and the barbecue patio; push the stick to hop out onto the grass beside it.
#
# The canvas and its cords swing about the line between the two hooks when somebody gets in or out,
# brushes past or throws something into it. Only what you see swings: the eye of whoever lies in it
# never moves, which would make a headset sickening. It stops working as soon as it hangs still.
# Its name in the spec starts with "moving ", so the cords bring their own outline along.
extends Node3D

const PULL := 13.0      # how hard its weight brings it back
const FRICTION := 0.85
const STRETCH := 0.045  # how much deeper it hangs with somebody in it, as a share

var app: Node
var prop: MeshInstance3D
var seat: Holdable
var _canvas: Array[Node3D] = []        # the sling and its cords
var _still: Array[Transform3D] = []
var _hook: Vector3                     # a point on the line it swings about
var _along: Vector3
var _angle := 0.0
var _speed := 0.0
var _load := 0.0
var _eye: Vector3
var _look := Timer.new()               # while somebody lies in it: are they still there?


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop as MeshInstance3D
	if prop == null or prop.mesh == null:
		return
	var ex := House.extras(prop)
	var at: Vector3
	var stand: Vector3
	var eye: Vector3
	var yaw: float
	if ex.has("hammock_seat"):
		var data: Array = ex.hammock_seat
		at = prop.to_global(Vector3(data[0], data[2], -data[1]))
		stand = prop.to_global(Vector3(data[3], data[5], -data[4]))
		eye = at + Vector3.UP * 0.74
		var out := (stand - at).slide(Vector3.UP).normalized()
		yaw = atan2(-out.x, -out.z)
	else:
		var box := prop.global_transform * prop.mesh.get_aabb()
		at = box.get_center()
		var parent_node := prop.get_parent() as Node3D
		var floor_y: float = parent_node.global_position.y if parent_node != null else -0.34
		eye = Vector3(at.x, floor_y + 1.02, at.z)
		stand = Vector3(at.x + 0.78, floor_y, at.z)
		yaw = -PI * 0.5

	var spot := Node3D.new()
	spot.name = "hammock seat"
	prop.add_child(spot)
	spot.global_position = at

	seat = Holdable.new()
	seat.locks_hand = false
	seat.priority = -1
	seat.within = 0.32
	seat.allowed = func(_hand: XRController3D) -> bool:
		return not app.player.seated and not eye.is_equal_approx(app.player.seat_eye)
	seat.taken.connect(func(_hand: XRController3D):
		app.player.sit(eye, yaw, stand)
		_push(0.75)
		_look.start())
	spot.add_child(seat)
	spot.add_to_group("seats")
	spot.set_meta("seat", {"holdable": seat})
	_eye = eye
	_hang_free()


func _hang_free() -> void:
	set_process(false)
	var cords := prop.get_parent().get_node_or_null(NodePath(String(prop.name) + " cords")) as MeshInstance3D
	if cords == null:
		return
	var box := cords.global_transform * cords.mesh.get_aabb()
	_hook = Vector3(box.get_center().x, box.end.y, box.get_center().z)
	_along = Vector3.BACK if box.size.z > box.size.x else Vector3.RIGHT
	for node: Node3D in [prop, cords]:
		_canvas.append(node)
		_still.append(node.global_transform)
	_look.wait_time = 0.25
	_look.timeout.connect(_check_seat)
	add_child(_look)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = (prop.global_transform * prop.mesh.get_aabb()).size
	var near := Area3D.new()
	near.collision_layer = 0
	near.collision_mask = FoliageTouch.PLAYER | Layers.ITEMS
	near.monitorable = false
	near.add_child(shape)
	add_child(near)
	near.global_position = (prop.global_transform * prop.mesh.get_aabb()).get_center()
	near.body_entered.connect(_brushed)


func _brushed(by: Node3D) -> void:
	var going := Vector3.ZERO
	if by is CharacterBody3D:
		going = by.velocity
	elif by is RigidBody3D:
		going = by.linear_velocity * minf(by.mass, 1.0)
	# Below its hooks, a push toward +X turns it the positive way about Z.
	_push(clampf(_along.cross(Vector3.DOWN).dot(going) * 0.35, -0.8, 0.8))


func _push(speed: float) -> void:
	if _canvas.is_empty() or absf(speed) < 0.03:
		return
	_speed += speed
	set_process(true)


func _occupied() -> bool:
	return app.player.seat_eye.is_equal_approx(_eye)


func _check_seat() -> void:
	if not _occupied() and not app.player._changing:
		_look.stop()
		_push(-0.75)   # they pushed off it to get out


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_speed -= (PULL * _angle + FRICTION * _speed) * dt
	_angle += _speed * dt
	var heavy := 1.0 if _occupied() else 0.0
	_load = lerpf(_load, heavy, 1.0 - exp(-4.0 * dt))
	if absf(_angle) < 0.0015 and absf(_speed) < 0.004 and absf(_load - heavy) < 0.01:
		_angle = 0.0
		_speed = 0.0
		_load = heavy
		set_process(false)
	_pose()


func _pose() -> void:
	var swing := Basis(_along, _angle)
	if _load > 0.0:
		swing *= Basis.from_scale(Vector3(1, 1 + STRETCH * _load, 1))
	var about := Transform3D(swing, _hook - swing * _hook)
	for i in _canvas.size():
		_canvas[i].global_transform = about * _still[i]


func tidy() -> void:
	_look.stop()
	_angle = 0.0
	_speed = 0.0
	_load = 0.0
	set_process(false)
	_pose()
