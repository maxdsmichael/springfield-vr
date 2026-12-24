# Run with --headless --xr-mode off --path godot --script res://tests/town/travel/landing_test.gd
extends SceneTree

const Landing := preload("res://town/travel/landing.gd")
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _box(at: Vector3, size: Vector3, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	body.add_child(collision)
	body.position = at
	root.add_child(body)
	return body


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		push_error(what)


func _run() -> void:
	var landing := Landing.new()
	_box(Vector3(0, -0.1, 0), Vector3(8, 0.2, 8), Layers.WORLD)
	_box(Vector3(2, 1.6, 0), Vector3.ONE * 0.2, Layers.WORLD)
	_box(Vector3(-2, 0.4, 0), Vector3.ONE * 0.8, Layers.FURNITURE)
	var door := _box(Vector3(0, 1, 1), Vector3(1, 2, 0.05), Layers.DOORS)
	await physics_frame
	await physics_frame
	var space := root.world_3d.direct_space_state
	var eye := Vector3(0, 1.6, 2)
	_check(landing.check(space, Vector3.ZERO, 1.6).is_finite(), "clear named jump")
	_check(not landing.check(space, Vector3.ZERO, 1.6, eye).is_finite(), "closed door")
	_check(not landing.check(space, Vector3(2, 0, 0), 1.6).is_finite(), "head clearance")
	_check(not landing.check(space, Vector3(-2, 0.8, 0), 1.6).is_finite(), "tabletop")
	_check(not landing.check(space, Vector3(3.95, 0, 0), 1.6).is_finite(), "ledge")
	_check(not landing.check(space, Vector3(5, 0, 0), 1.6).is_finite(), "no floor")
	# A street at nine in a hundred and a kerb ramp are floors. A roof is not.
	for degrees: float in [5.2, 17.0, 30.0]:
		var slope := _box(Vector3(20 + degrees * 10, 0, 0), Vector3(6, 0.2, 6), Layers.WORLD)
		slope.rotation = Vector3(deg_to_rad(degrees), 0.6, 0)
		await physics_frame
		await physics_frame
		var at := slope.to_global(Vector3(0, 0.1, 0))
		_check(landing.check(root.world_3d.direct_space_state, at, 1.6, at + Vector3(0, 1.6, 2)).is_finite() == (degrees < 20.0), "slope of %s degrees" % degrees)
	door.position.x += 2.0
	await physics_frame
	await physics_frame
	_check(landing.check(root.world_3d.direct_space_state, Vector3.ZERO, 1.6, eye).is_finite(), "open door")
	quit(1 if _failed else 0)
