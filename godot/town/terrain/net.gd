extends Area3D
## Under every cellar in town. Whoever slips through the ground lands here, and is set down at the
## nearest front door. It costs nothing until then.

const TOP := -8.0
const DEEP := 60.0

var _app: Node
var _places: Dictionary


func setup(app: Node, places: Dictionary) -> void:
	_app = app
	_places = places
	var box := BoxShape3D.new()
	box.size = Vector3(2000, DEEP, 2000)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = TOP - DEEP / 2
	add_child(shape)
	collision_layer = 0
	collision_mask = app.player.body.collision_layer
	monitorable = false
	body_entered.connect(_caught)


func _caught(who: Node3D) -> void:
	if who != _app.player.body:
		return
	var best := Vector3.INF
	for at: Vector3 in _places.values():
		if Vector2(at.x - who.global_position.x, at.z - who.global_position.z).length() \
				< Vector2(best.x - who.global_position.x, best.z - who.global_position.z).length():
			best = at
	push_warning("fell through the ground near %s" % who.global_position)
	# Not inside the physics callback: the body is still being moved.
	_app.player.spawn.call_deferred(best, who.global_rotation.y)
	who.set_deferred(&"velocity", Vector3.ZERO)
