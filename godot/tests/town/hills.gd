# Standing, sitting, driving and dropping things on the hills.
# --headless --xr-mode off --path godot res://town/main.tscn -- --run-shot-script res://tests/town/hills.gd
extends Node

const Landing := preload("res://town/travel/landing.gd")
var _app: Node
var _land: RefCounted
var _bad := 0


func _check(ok: bool, what: String, detail: Variant = "") -> void:
	print("  ok   " if ok else "  FAIL ", what, "  ", detail)
	_bad += 0 if ok else 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _at(x: float, z: float) -> Vector3:
	return Vector3(x, _land.G + _land.ground(x, z), z)


# The steepest stretch of street that runs east and west.
func _hill() -> Vector3:
	var best := Vector3.ZERO
	var most := 0.0
	for j in _land.zs.size():
		for x in range(int(_land.xs[0]) + 20, int(_land.xs[-1]) - 20, 2):
			var rise: float = absf(_land.along_avenue(j, x + 4) - _land.along_avenue(j, x - 4))
			if rise > most:
				most = rise
				best = _at(x, _land.zs[j])
	print("  the steepest street: ", snappedf(most / 8 * 100, 0.1), "% at ", best)
	return best


func run(app: Node) -> void:
	_app = app
	_land = app.terrain
	await _frames(20)
	var hill := _hill()
	await _stand(hill)
	await _sit(hill)
	await _drive(hill)
	await _drop(hill)
	print("HILLS ", "PASSED" if _bad == 0 else "FAILED %d" % _bad)
	get_tree().quit(1 if _bad else 0)


func _stand(hill: Vector3) -> void:
	var space: PhysicsDirectSpaceState3D = _app.get_world_3d().direct_space_state
	var landing := Landing.new()
	var refused := []
	# Every street and both of its kerbs, all over town.
	for j in _land.zs.size():
		for x in range(int(_land.xs[0]) + 12, int(_land.xs[-1]) - 12, 7):
			for across: float in [0.0, 3.25, 5.0]:
				var at := _at(x, _land.zs[j] + across)
				if not landing.check(space, at + Vector3.UP * 0.06, 1.6).is_finite():
					refused.append(at)
	_check(refused.size() < 12, "streets, kerbs and walks can be landed on", "%d refused (a pole, a car), %s" % [refused.size(), refused.slice(0, 6)])
	var wrong := []
	for key: String in _app.destinations:
		var at: Vector3 = _app.destinations[key]
		if key not in ["roof", "cooler", "home", "music"] and absf(at.y - _at(at.x, at.z).y) > 0.06:
			wrong.append([key, at, _at(at.x, at.z).y])
		if not landing.check(space, at, 1.6).is_finite():
			wrong.append([key, at, "refused"])
	_check(wrong.is_empty(), "every arrival stands on the ground", wrong)
	_app.player.spawn(hill, 0)
	await _frames(40)
	var feet: Vector3 = _app.player.body.global_position
	_check(feet.distance_to(hill) < 0.05, "you do not slide down a street", feet - hill)


func _sit(hill: Vector3) -> void:
	var player: Player = _app.player
	var eye := hill + Vector3(0, 1.15, 0)
	var up: Vector3 = _at(hill.x + 6, hill.z)
	player.sit(eye, 0, up)
	await get_tree().create_timer(0.9).timeout
	_check(player.seated and player.head.global_position.distance_to(eye) < 0.02, "seated eye")
	player.stand()
	await get_tree().create_timer(0.9).timeout
	await _frames(20)
	_check(player.body.global_position.distance_to(up) < 0.08, "you stand up on ground that is not level with the seat", player.body.global_position - up)


func _drive(hill: Vector3) -> void:
	var car = _app.car
	var parked: Transform3D = car.global_transform
	var player: Player = _app.player
	player.spawn(Vector3(7, -0.34, 13.3), 0)
	await _frames(4)
	car.request_toggle()
	await _frames(3)
	_check(car.driving, "in the car")
	# Set it on the street, and let it drive along, then turn off over the kerb.
	car.global_transform = Transform3D(Basis(Vector3.UP, -PI / 2), hill + Vector3(-18, 0, 1.7))
	car._feel(car.position.x, car.position.z, car.basis, car._heights)
	var spread := 0.0
	var steepest := 0.0
	var level := 1.0
	var jolt := 0.0
	var before := 0.0
	var was := 0.0
	for i in 400:
		car._drive(0, 0.55, 1.0 / 72)
		await _frames(1)
		for wheel: Node3D in car._model.wheels:
			var foot := wheel.global_position - wheel.global_basis.y.normalized() * 0.322
			spread = maxf(spread, absf(foot.y - _at(foot.x, foot.z).y))
		steepest = maxf(steepest, absf(car.global_rotation.x))
		level = minf(level, player.global_basis.y.y)
		var speed: float = car.global_position.y - was
		if i > 1:
			jolt = maxf(jolt, absf(speed - before))
		before = speed
		was = car.global_position.y
	_check(car.speed > 4.0 and car.position.x > hill.x + 3, "it climbs", car.position - hill)
	_check(spread < 0.03, "the wheels stay on the road", spread)
	_check(steepest > 0.05, "the car leans with the hill", rad_to_deg(steepest))
	_check(level > 0.9999, "your view stays upright", level)
	print("  the largest change of rise in one step: ", jolt)
	for i in 260:
		car._drive(0, 0, 1.0 / 72)
	var here: Vector3 = car.global_position
	await _frames(40)
	_check(car.speed == 0.0 and car.global_position == here, "it holds still on a hill")
	var from: float = car.position.y
	var highest := 0.0
	for i in 330:
		car._drive(-0.9, 0.3, 1.0 / 72)
		highest = maxf(highest, car.position.y - _at(car.position.x, _land.zs[_nearest(car.position.z)]).y)
	print("  turned over the kerb to ", car.position, " speed ", car.speed, " raised ", highest)
	for i in 120:
		car._drive(0, 0, 1.0 / 72)
	car.request_toggle()
	await _frames(20)
	var feet: Vector3 = player.body.global_position
	_check(not car.driving and absf(feet.y - _at(feet.x, feet.z).y) < 0.1, "you get out onto the ground", feet)
	await _frames(20)
	player.spawn(_app.destinations.home, 0)
	await _frames(4)
	car.request_reset()
	await _frames(3)
	_check(car.global_transform.is_equal_approx(parked), "it goes back to where it was parked")


func _nearest(z: float) -> int:
	return _land._nearest(_land.zs, z)


# Thin things from the house, let go over sloping streets and lawns. They must not sink through.
func _drop(hill: Vector3) -> void:
	var things: Array[Carried] = []
	for node in _app.house.find_children("*", "Node", true, false):
		var item := node as Carried
		if item and item.body and not item.has_place and item.seat == null and item.body.mass < 1.0 and String(item.body.name).begins_with("Loose") and item.body.name != &"Loose house keys" and item.box.get_shortest_axis_size() < 0.04:
			things.append(item)
	_check(things.size() > 8, "thin things to drop", things.size())
	var spots := [hill, _at(hill.x + 4, hill.z + 10), _at(-50, 262), _at(-125, 214), _at(-122, 200), _at(-203, -28), _at(60, 40), _at(230, 212)]
	var let_go := {}
	for i in mini(things.size(), 40):
		var spot: Vector3 = spots[i % spots.size()] + Vector3(i / spots.size() * 0.5, 0.6, 0)
		var body := things[i].body
		body.freeze = false
		body.sleeping = false
		body.global_position = spot
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		let_go[things[i]] = spot
	await _frames(700)
	var lost := []
	for item: Carried in let_go:
		var end := item.body.global_position
		if absf(end.y - _at(end.x, end.z).y) > 0.3 or item.body.linear_velocity.length() > 0.1 or end.distance_to(let_go[item]) > 3.0:
			lost.append([item.body.name, let_go[item], end])
	_check(lost.is_empty(), "%d dropped things lie on the ground" % let_go.size(), lost)
