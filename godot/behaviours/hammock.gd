# Behaviour "hammock": Homer's backyard canvas hammock strung between two shade trees near Flanders' fence.
#
# Pat or grab the canvas sling to lounge back in the hammock facing across the lawn toward Bart's
# treehouse and the barbecue patio; push the stick to hop out onto the grass beside it.
extends Node3D

var app: Node
var prop: MeshInstance3D
var seat: Holdable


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
		app.player.sit(eye, yaw, stand))
	spot.add_child(seat)
	spot.add_to_group("seats")
	spot.set_meta("seat", {"holdable": seat})
