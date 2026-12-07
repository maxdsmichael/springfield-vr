# One of the balls a hand pushes cloth with (Hands.add_pusher): solid, and felt only by cloth.
# Each step it goes to its spot on the hand, before any cloth looks at it: a curtain then moves it
# out of what the curtain hangs in front of (Cloth._keep_off).
class_name Pusher
extends AnimatableBody3D

var spot: Node3D   # where on the hand it belongs


func _init() -> void:
	top_level = true
	sync_to_physics = false   # or it stays behind in the physics world when it is moved
	collision_layer = Layers.PUSHERS
	collision_mask = 0
	process_physics_priority = -1
	add_to_group(Hands.PUSHERS)
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = Hands.PUSH
	add_child(shape)


func _physics_process(_dt: float) -> void:
	global_position = spot.global_position
