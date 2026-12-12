# A bowling ball rolls on a sphere. The shared Carried still handles taking, letting
# go, impacts and returning every piece to its place.
extends Node3D

var pins: Array[Carried] = []


func setup(prop: Node3D, _app: Node) -> void:
	var ball: Carried = prop.get_meta("carried")
	var collision := ball.body.get_child(0) as CollisionShape3D
	var sphere := SphereShape3D.new()
	sphere.radius = ball.box.size.x / 2.0
	collision.shape = sphere
	collision.position = ball.box.get_center()
	ball.body.physics_material_override.bounce = 0.22
	var room: Node = get_meta("room")
	for pin in room.find_children("bowling pin *", "MeshInstance3D", true, false):
		if pin.has_meta("carried"):
			pins.append(pin.get_meta("carried"))
	tidy()


func tidy() -> void:
	# The first contact must already transfer momentum. A frozen pin would absorb
	# the hit as a fixed wall before the usual knock wakes it on the next frame.
	for pin in pins:
		pin.body.freeze = false
		pin.body.sleeping = true
