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
	await _set_down(hill)
	await _corner()
	await _still_hand(hill)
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
	var fake = load("res://tests/town/drive/hands.gd").new()
	add_child(fake)
	await fake._begin(_app)
	await fake._trackers()
	await fake._control(player.left, "primary", Vector2(0, .61))     # a good half of the way, past the dead zone
	var spread := 0.0
	var steepest := 0.0
	var level := 1.0
	var jolt := 0.0
	var before := 0.0
	var was := 0.0
	for i in 440:   # it sets off softly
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
	await fake._control(player.left, "primary", Vector2.ZERO)
	for c: XRController3D in fake.trackers:
		XRServer.remove_tracker(fake.trackers[c])
	fake.queue_free()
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


# The red car on its wheels at (x, z), its nose turned by `yaw` from north. False if it cannot stand there.
func _put(x: float, z: float, yaw: float) -> bool:
	var car = _app.car
	var flat := Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0, z))
	car._feel(x, z, flat.basis, car._heights)
	var pose: Transform3D = car._ride(flat)
	if not pose.is_finite():
		return false
	car.speed = 0.0
	car._steer = 0.0
	car.go(pose)
	car._instruments(0)
	return true


# At home the wheels stand on the drive and on the garage floor, not on the lawn that the land has there. They stand on
# them as they are drawn, a little over what is solid. drive/town.gd holds that against the drawing itself.
func _set_down(hill: Vector3) -> void:
	var car = _app.car
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = Layers.WORLD | Layers.STEPS
	ray.exclude = car._beam.exclude   # cars are no ground
	var spots := {
		"the drive": [13.4, 7.5, 0.0, -.15], "the garage": [13.4, 1.0, 0.0, 0.0], "the foot of the drive": [13.0, 10.5, 0.0, -.28],
		"our street": [30.0, _land.zs[2] - 1.76, PI / 2, INF], "a side street": [_land.xs[3] - 1.76, 45.0, PI, INF],
		"the steepest street": [hill.x, hill.z + 1.76, -PI / 2, INF],
	}
	for title: String in spots:
		var spot: Array = spots[title]
		_check(_put(spot[0], spot[1], spot[2]), "the car can stand on " + title)
		var worst := 0.0
		var middle := 0.0
		for wheel: Node3D in car._model.wheels:
			var foot := wheel.global_position - wheel.global_basis.y.normalized() * 0.322
			ray.from = foot + Vector3.UP
			ray.to = foot + Vector3.DOWN
			var hit: Dictionary = _app.get_world_3d().direct_space_state.intersect_ray(ray)
			worst = maxf(worst, absf(foot.y - hit.position.y - car._drawn_over(foot.x, foot.z)) if hit else INF)
			middle += foot.y / 4
		_check(worst < 0.01, "its wheels stand on " + title, worst)
		if is_finite(spot[3]):
			_check(absf(middle - spot[3]) < 0.02, "at the height of " + title, middle)
	car.request_reset()
	await _frames(3)


# The first corner of the way to the tavern: left out of our street. The gas is held and the wheel asked for
# at once, as a beginner does. Each row of FEEL gets round.
func _corner() -> void:
	var car = _app.car
	var street: float = _land.zs[2]
	var into: float = _land.xs[3]
	for row: String in car.FEEL:
		car.use(car.FEEL[row])
		_put(-1.39, street - 1.76, PI / 2)
		var off := 0.0
		var turned := 0.0
		var met := false
		var fast := 0.0
		var slowest := INF
		for i in 72 * 20:
			var bend: bool = car.position.x - 1.39 < into + 3.0
			car._drive(-1.0 if bend else 0.0, 1.0, 1.0 / 72)
			met = met or car.speed == 0.0
			fast = maxf(fast, car.speed)
			if bend:
				slowest = minf(slowest, car.speed)
			off = maxf(off, minf(absf(car.position.z - street), absf(car.position.x - into)) - 3.5)
			turned = rad_to_deg(angle_difference(PI / 2, car.global_rotation.y))
			if met or turned > 85.0:
				break
		_check(turned > 85.0 and off < 1.0 and not met, "round the first corner, " + row,
				"%.0f degrees, %.2f m off the road, from %.1f to %.1f m/s, at %s" % [turned, maxf(off, 0.0), fast, slowest, car.position])
	car.request_reset()
	await _frames(3)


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


# The car tips with the road and you do not. So a hand that is still beside you moves in the cabin, and must not
# turn the wheel by it. Only the springs may do that a little, as the car pulls away.
func _still_hand(hill: Vector3) -> void:
	var car = _app.car
	var player: Player = _app.player
	var fake = load("res://tests/town/drive/hands.gd").new()
	add_child(fake)
	await fake._begin(_app)
	await fake._trackers()
	player.head.rotation = Vector3.ZERO
	player.spawn(car.to_global(Vector3(-1.57, 0, 0)), PI)
	await _frames(12)
	car.request_toggle()
	await _frames(6)
	car.use(car.FEEL.red)
	for c: XRController3D in player.hands:
		var who := "the right hand" if c == player.right else "the left hand"
		var side := 0.0 if c == player.right else 180.0
		_check(_put(hill.x - 42, hill.z + 1.7, -PI / 2), "the car stands before the hill")
		await _frames(4)
		await _on_rim(c, side)
		await fake._control(c, "grip", 1.0)
		var lane: float = car.position.z
		var turned := 0.0
		var aside := 0.0
		var steepest := 0.0
		await fake._control(c, "primary", Vector2(0, 0.75))
		for i in 72 * 14:
			await _frames(1)
			turned = maxf(turned, rad_to_deg(absf(car.wheel.angle)))
			aside = maxf(aside, absf(car.position.z - lane))
			steepest = maxf(steepest, rad_to_deg(absf(car.global_rotation.x)))
			if car.position.x > hill.x + 10:
				break
		_check(car.position.x > hill.x + 10 and steepest > 3 and turned < 1.5 and aside < 0.3, who + " alone and quite still, over the hill",
				"tipped %.1f degrees, wheel %.2f degrees, %.2f m aside, at %s" % [steepest, turned, aside, car.position])
		await fake._control(c, "primary", Vector2.ZERO)
		await fake._control(c, "grip", 0.0)
		# And on the slope it turns the wheel as far as it goes round it.
		_put(hill.x, hill.z + 1.7, -PI / 2)
		await _frames(30)
		await _on_rim(c, side)
		await fake._control(c, "grip", 1.0)
		for i in 45:
			await _on_rim(c, side + i + 1)
		_check(car.wheel.held_by(c) and absf(rad_to_deg(car.wheel.angle) - 45) < 0.5, who + " goes round by 45 degrees on the slope", rad_to_deg(car.wheel.angle))
		await fake._control(c, "grip", 0.0)
	car.request_reset()
	await _frames(3)
	car.request_toggle()
	await _frames(12)
	for c: XRController3D in fake.trackers:
		XRServer.remove_tracker(fake.trackers[c])
	fake.queue_free()


func _on_rim(c: XRController3D, degrees: float) -> void:
	var way := deg_to_rad(degrees)
	c.global_position = _app.car._model.sprung.global_transform * _app.car.wheel._rest * (Vector3(cos(way), sin(way), 0) * 0.171)
	await _frames(1)
