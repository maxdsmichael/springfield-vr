# A known wind in the real yard, independent of the turn of the storm.
extends RefCounted

const LAWN := Vector3(7.0, -0.34, -10.0)


func run(t: Node) -> void:
	var weather: Node = t.app.weather
	var gusts: Node = weather.yard_gusts
	if not Settings.pc_detail:
		t.check("the standard house has no gust simulation", gusts == null)
		return
	t.check("the PC house registers the backyard toys", gusts and gusts._items.size() == 6)
	if not gusts or gusts._items.size() != 6:
		return
	var mode: String = weather.mode
	var season: String = weather.season
	var hz := Engine.physics_ticks_per_second
	var pail: Carried = t._holdable("Loose sand bucket", "back-yard")
	var bone: Carried = t._holdable("Loose chew bone", "back-yard")
	var block: Carried = t._holdable("Loose wooden block red", "back-yard")
	var yellow: Carried = t._holdable("Loose wooden block yellow", "back-yard")
	var bucket: Carried = t._holdable("Loose yard bucket", "back-yard")
	var home := pail.body.global_transform
	var kitchen: AABB = t.app.house.view.rooms["kitchen"]
	weather.configure("storm", "summer")
	t.check("a regular thunderstorm leaves the toys alone", not gusts.is_physics_processing())

	# Start where the toys are built. The sand pail catches the first band.
	_wind(weather, Vector2(4.0, 12.0))
	await t._frames(hz)
	t.check("the pail scoots across the sandbox but the treehouse shelters its blocks",
			pail.body.global_position.z > home.origin.z + 0.04 and block.body.freeze)
	t.app.house.tidy()
	await t._frames(20)
	t.check("tidy returns the pail to the sand even in a hurricane",
			pail.body.freeze and pail.body.global_transform.is_equal_approx(home))
	weather.configure("clear", "summer")
	t.check("ending the storm puts the gust simulation to sleep", not gusts.is_physics_processing())
	await t._frames(5)

	_place(pail, LAWN)
	_place(bone, kitchen.get_center())
	_place(bucket, LAWN + Vector3.BACK)
	_place(block, LAWN + Vector3.BACK + Vector3.UP * 0.4)
	_place(yellow, Vector3(-1.45, -0.328, -7.2))   # on the path behind the west fence
	block._take_seat(bucket, bucket.body.global_transform.affine_inverse() * block.body.global_transform)
	_wind(weather, Vector2.ZERO)
	await t._frames(ceili(0.2 * hz))
	t.check("the calm eye does not wake a toy", gusts.is_physics_processing() and pail.body.freeze)
	var start := pail.body.global_position
	_wind(weather, Vector2(14, 0))
	var peak := 0.0
	for i in ceili(2.0 * hz / 3.0):
		await t.get_tree().physics_frame
		peak = maxf(peak, pail.body.linear_velocity.length())
	var travel := pail.body.global_position - start
	t.check("a gust sends the pail downwind (%.2f m, peak %.2f m/s)" % [travel.x, peak],
			travel.x > 0.04 and absf(travel.z) < travel.x and peak <= gusts.MAX_SPEED + 0.05)
	t.check("a seated block, indoor bone and heavy yard bucket stay put",
			block.seat == bucket and block.body.freeze and bone.body.freeze and bucket.body.freeze)
	t.check("the west fence shelters a loose block behind it", yellow.body.freeze)
	_wind(weather, Vector2(-14, 0))
	await t._frames(ceili(2.5 * hz))
	t.check("the wind turns, the block slides west and sleeps against the fence",
			yellow.body.global_position.x < -2.1 and yellow.body.global_position.x > -2.38 and yellow.body.sleeping)
	block._leave_seat()
	block.body.remove_collision_exception_with(bucket.body)
	weather.configure("clear", "summer")
	t.app.house.tidy()
	await t._frames(5)

	# Repeat on the same lawn with a load of water. The vessel adds to the
	# actual rigid body mass, so there is no special rain flag to simulate.
	_place(pail, LAWN)
	for child in pail.looks.get_children():
		if child is Vessel:
			child.add(child.holds * 0.8)
	await t._frames(5)
	_wind(weather, Vector2(14, 0))
	await t._frames(ceili(0.3 * hz))
	t.check("a water-filled pail stays put", pail.body.mass > gusts.MAX_MASS and pail.body.freeze)
	weather.configure("clear", "summer")
	t.app.house.tidy()
	await t._frames(5)

	_place(pail, LAWN + Vector3.UP)
	t.app.player.spawn(LAWN + Vector3.BACK * 0.5, 0.0)
	await t._frames(8)
	await t._go(t.right, pail.body.global_transform * pail.box.get_center())
	await t._grip(t.right, true)
	await t._frames(5)
	start = pail.body.global_position
	_wind(weather, Vector2(14, 0))
	await t._frames(ceili(0.3 * hz))
	t.check("the pail stays in the hand through a gust",
			pail.holder == t.right and pail.body.global_position.distance_to(start) < 0.01)
	await t._grip(t.right, false)
	await t._frames(hz)
	t.check("the wind catches it again when dropped", pail.body.global_position.x > start.x + 0.04)
	weather.configure("clear", "summer")
	t.app.house.tidy()
	weather.configure(mode, season)


func _wind(weather: Node, value: Vector2) -> void:
	weather.configure("hurricane", "summer")
	weather.set_process(false)   # pin the wind while the house runs normally
	weather.wind = value
	weather.cover.follow(value, weather.fall.speed)


func _place(item: Carried, ground: Vector3) -> void:
	var box := item.body.global_transform * item.box
	var bottom := box.get_center() - Vector3.UP * box.size.y * 0.5
	item.body.global_position += ground + Vector3.UP * 0.003 - bottom
