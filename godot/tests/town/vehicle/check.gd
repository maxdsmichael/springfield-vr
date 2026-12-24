# Run headless with XR disabled. Let physics process the requests, including all space queries.
extends SceneTree

var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, action: String) -> void:
	if not ok:
		push_error("Vehicle check failed at " + action)
		errors += 1


func _step() -> void:
	await physics_frame
	await physics_frame


func _run() -> void:
	var lot = load("res://town/vehicle/sandbox.tscn").instantiate()
	root.add_child(lot)
	await _step()
	var car = lot.car
	var rig = lot.player
	var start: Transform3D = car.global_transform
	_check(not car.is_physics_processing(), "parked sleep")
	car.request_toggle()
	await _step()
	_check(car.driving and not rig.body.enabled and not rig.walker.enabled and not rig.turner.enabled, "entry")
	_check(rig.head.global_position.distance_to(car.to_global(car.EYE)) < .01, "driver pose")
	for i in 115:
		car._drive(.45, 1, 1.0/60)
	await _step()
	_check(car.speed > 0 and absf(car.rotation.y - start.basis.get_euler().y) > .1, "steering")
	_check(rig.head.global_position.distance_to(car.to_global(car.EYE)) < .01, "moving eye")
	car.request_toggle()
	await _step()
	_check(car.driving, "moving exit refused")
	car.request_reset()
	await _step()
	_check(car.speed == 0 and car.global_transform.is_equal_approx(start) and car.driving, "occupied reset")
	for i in 300:
		car._drive(0, 1, 1.0/60)
	_check(car.speed == 0 and car.position.x > 10 and car.position.x < 11, "stop before wall")
	car.request_toggle()
	await _step()
	_check(car.driving, "blocked exits")
	for i in 120:
		car._drive(0, -1, 1.0/60)
	_check(car.speed < 0, "reverse")
	for i in 150:
		car._drive(.55, 0, 1.0/60)
	await _step()
	var parked: Transform3D = car.global_transform
	car.request_toggle()
	await _step()
	_check(not car.driving and rig.body.enabled and rig.walker.enabled and rig.turner.enabled, "exit")
	var eye: Vector3 = car.to_local(rig.head.global_position)
	_check(absf(eye.x + 1.49) < .16 and absf(eye.z) < .2, "driver side clearance")
	car.request_toggle()
	await _step()
	_check(car.driving and car.global_transform.is_equal_approx(parked), "repeat entry")
	lot._block(car.to_global(Vector3(-1.49,.7,0)), Vector3(2.55,1.4,.55), "d49070")
	await _step()
	car.request_toggle()
	await _step()
	_check(car.to_local(rig.head.global_position).x > 1.25, "passenger side fallback")
	car.request_reset()
	await _step()
	_check(not car.driving and car.global_transform.is_equal_approx(start), "empty reset")
	print("Vehicle checks finished with %d failures" % errors)
	quit(1 if errors else 0)
