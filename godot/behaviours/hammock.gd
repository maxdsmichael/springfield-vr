# Behaviour "hammock": Homer's backyard canvas hammock strung between two shade trees near Flanders' fence.
#
# Pat or grab the canvas sling to lounge back in the hammock facing east across the lawn toward Bart's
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
	var box := prop.global_transform * prop.mesh.get_aabb()
	var center := box.get_center()
	var parent_node := prop.get_parent() as Node3D
	var floor_y: float = parent_node.global_position.y if parent_node != null else -0.338
	var eye := Vector3(center.x, floor_y + 1.02, center.z)
	var stand := Vector3(center.x + 0.78, floor_y, center.z)

	var spot := Node3D.new()
	spot.name = "hammock seat"
	prop.add_child(spot)
	spot.global_position = center

	seat = Holdable.new()
	seat.locks_hand = false
	seat.priority = -1
	seat.within = 0.28
	seat.measure = func(p: Vector3) -> float:
		var grab_box := AABB(center - Vector3(0.45, 0.26, 0.85), Vector3(0.90, 0.52, 1.70))
		return p.distance_to(p.clamp(grab_box.position, grab_box.end))
	seat.allowed = func(_hand: XRController3D) -> bool:
		return not eye.is_equal_approx(app.player.seat_eye)
	seat.taken.connect(func(_hand: XRController3D):
		app.player.sit(eye, -PI * 0.5, stand))
	spot.add_child(seat)
	spot.add_to_group("seats")
