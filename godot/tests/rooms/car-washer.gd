# Open the actual cap, use a kitchen cup, and account for the whole wash.
extends RefCounted

const Dishes := preload("res://tests/rooms/freezing.gd")
var dishes := Dishes.new()


func run(t: Node) -> void:
	var mug := dishes._vessel(t, "blue mug")
	var wagon: Node = t._behaviour("marges_car (marges car)")
	var sedan: Node = t._behaviour("homers_car (homers car)")
	t.check("both cars and the kitchen mug exist", mug and wagon and sedan)
	if not mug or not wagon or not sedan:
		return
	if not Settings.pc_detail:
		t.check("the standard cars retain the original washer", not wagon.washer_tank and not sedan.washer_tank)
		return
	t.app.weather.configure("clear", "summer")
	Water.set_auto_dry(false)
	for car: Node in [wagon, sedan]:
		var tank: Node = car.washer_tank
		t.check("a fitted, capped bottle in " + car.prop.name, tank and tank.sealed and tank in Water.vessels)
		if not tank:
			continue
		t.app.player.spawn(car.frame.to_global(Vector3(1.23, 0, -1.81)), 0)
		await t._frames(15)
		t.check("the shut hood blocks the cap", not tank.cap.allowed.call(t.left))
		tank._hood.set_angle(tank._hood.high)
		await t._frames(4)
		var above: Vector3 = tank.to_global(Vector3.UP * tank.deep) + Vector3.UP * .31
		t.check("a closed cap refuses water", tank.catches(above) == -INF)
		await _twist(t, tank, 1.0)
		t.check("the tab swings clear", not tank.sealed and tank.catches(above) > -INF)
		_check_marks(t, tank)
		var start: float = tank.water
		var before := dishes._accounted(t)
		dishes._place(mug, above, Basis(Vector3.RIGHT, PI))
		mug.add(.030)
		await t._frames(85)
		t.check("the upturned mug pours into the open neck (%.4f L)" % tank.water,
				absf(tank.water - start - .030) < .0001 and is_zero_approx(mug.water))
		t.check("the sight strip rises", is_equal_approx(tank.gauge.scale.y, tank.water / tank.holds))
		var drip: Vector3 = car.wash.shed_point(tank.global_position, Vector3.UP)
		var hit: Dictionary = t.app.weather.loose_ice.drops.below(drip)
		t.check("there is ground under the sill", not hit.is_empty())
		if hit.is_empty():
			return
		dishes._place(mug, hit.position + Vector3.UP * .004)
		await t._frames(6)
		tank.add(.42)
		await t._frames(90)
		t.check("what does not fit spills into the waiting mug (%.4f L)" % mug.water,
				is_equal_approx(tank.water, tank.holds) and absf(mug.water - .030) < .0001)
		await _twist(t, tank, -1.0)
		t.check("the tab closes again", tank.sealed and tank.cap.share() == 0.0)
		tank._hood.set_angle(0.0)
		await t._press(car.washer_button)
		await t._frames(8)
		t.check("one real press starts both fans and reserves a measure", tank.jets.multimesh.visible_instance_count > 0
				and is_equal_approx(tank.falling(), tank.SHOT) and is_equal_approx(tank.water, tank.holds - tank.SHOT))
		car._wash_glass(null)
		t.check("holding the button cannot spend another dose", is_equal_approx(tank.falling(), tank.SHOT))
		t.check("even the airborne spray is accounted for", absf(dishes._accounted(t) - before - .45) < .0001)
		await t._frames(Engine.physics_ticks_per_second * 3)
		t.check("the mug catches the wash too (%.4f L)" % mug.water, absf(mug.water - .09) < .0001
				and absf(dishes._accounted(t) - before - .45) < .0001)
		t.check("the fans park and the bottle sleeps", is_zero_approx(tank.falling())
				and not tank.is_physics_processing() and tank.jets.multimesh.visible_instance_count == 0)
		t.check("a full stroke clears the blade arcs", car.wash._clean_strength == 1.0 and car.wash._clean_sweep > .8)
		await _last_drops(t, car, tank)
		t.check("the last short spray adds just 15 mL", absf(mug.water - .105) < .0001)
		await _catch_drip(t, tank, mug, drip)
		await _dashboard(t, car, mug)
		mug.tidy()
		car.tidy()
		tank.tidy()
		t.check("reset restores the original fill, cap and dust", is_equal_approx(tank.water, 3.0 * tank.SHOT)
				and tank.sealed and not tank.low_lamp.visible and car.wash._clean_strength == 0.0)


func _check_marks(t: Node, tank: Node) -> void:
	var initial: float = tank.water
	for share: float in [0.0, .5, 1.0]:
		tank.water = tank.holds * share
		tank._level()
		var height := .034 + .130 * share
		var sight: Vector3 = tank.to_local(tank.gauge.to_global(tank.gauge.get_aabb().end))
		t.check("both sight strips and the open filler agree at %d%%" % (share * 100),
				tank._surface.visible == (share > 0) and tank.gauge.visible == (share > 0)
				and (share == 0 or absf(sight.y - height) < .0001)
				and absf(tank._surface.position.y - height) < .0001
				and tank.surface().is_equal_approx(tank._surface.global_position))
	tank.water = initial
	tank._level()
	# A solid plate behind an apparently open neck can hide the low-water
	# state. Check the actual drawing as well as the two moving meshes.
	var shell := tank.get_node("washer bottle") as MeshInstance3D
	var triangles := shell.mesh.get_faces()
	var top := shell.to_local(tank.to_global(Vector3.UP * tank.deep))
	var floor_mark := shell.to_local(tank.to_global(Vector3.UP * .035))
	var clear := true
	for i in range(0, triangles.size(), 3):
		if Geometry3D.segment_intersects_triangle(top, floor_mark, triangles[i], triangles[i+1], triangles[i+2]) != null:
			clear = false
			break
	t.check("the open filler has a clear view down to the bottom mark", clear)


func _dashboard(t: Node, car: Node, mug: Vessel) -> void:
	var wheel := car.frame.get_node("steering wheel") as MeshInstance3D
	var space := wheel.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(wheel.to_global(Vector3(0,.159,.04)),
			wheel.to_global(Vector3(0,.159,-.035)), Layers.HAND_WORLD)
	var touch := space.intersect_ray(ray)
	ray.from = wheel.to_global(Vector3(0,.105,.04))
	ray.to = wheel.to_global(Vector3(0,.105,-.035))
	t.check("the rim stops fingers and the gap above the horn does not", not touch.is_empty()
			and touch.collider.get_parent() == wheel and space.intersect_ray(ray).is_empty())
	await t._press(car.headlight_button)
	t.check("the cluster lights with the headlights", car.headlights_on and car.dashboard.paint.get_shader_parameter("powered"))
	await t._press(car.radio.keys[0])
	t.check("a preset also lights the tuning scale", car.dashboard.radio_paint.get_shader_parameter("powered"))
	var knob: Knob = car.dashboard.vent
	await t._go(t.right, knob.part.global_position)
	await t._grip(t.right, true)
	t.right.global_basis = Basis(car.frame.global_basis.z, -.6) * t.right.global_basis
	await t._frames(5)
	t.check("turning the vent dial tilts the linked vanes", knob.holder == t.right and car.dashboard._louvers.rotation.x > .1)
	await t._grip(t.right, false)
	var glove: Hinge = car.dashboard.glove_box
	await t._go(t.right, glove.part.to_global(Vector3(0,.040,.019)))
	await t._grip(t.right, true)
	t.check("the ordinary hand takes the glove compartment handle", glove.holder == t.right)
	await t._go(t.right, glove.part.to_global(Vector3(0,-.099,.142)), 40)
	await t._frames(8)
	t.check("the glove compartment folds down into a tray", glove.angle() > deg_to_rad(64))
	await t._grip(t.right, false)
	await t._go(t.right, glove.part.global_position + Vector3.UP * .32)
	var original: Transform3D = mug.body.global_transform
	var tray := glove.body.to_global(Vector3(.146,0,-.009))
	dishes._place(mug, tray + Vector3.UP * .023)
	mug.body.freeze = false
	mug.body.linear_velocity = Vector3.ZERO
	mug.body.angular_velocity = Vector3.ZERO
	mug.body.sleeping = false
	await t._frames(50)
	t.check("the open tray supports a kitchen mug", glove.body.freeze and mug.global_position.distance_to(tray) < .012)
	mug.body.freeze = true
	mug.body.global_transform = original
	car.tidy()
	t.check("tidy closes the glove box, centres the vents and turns off the lights", absf(glove.angle()) < .001
			and is_zero_approx(car.dashboard._louvers.rotation.x)
			and not car.dashboard.paint.get_shader_parameter("powered") and not car.dashboard.radio_paint.get_shader_parameter("powered"))


func _catch_drip(t: Node, tank: Node, mug: Vessel, at: Vector3) -> void:
	var folded := Transform3D(Basis(Vector3.RIGHT, .21), at + Vector3.DOWN * .055)
	var sheet := PaperTowel.make_folded(t.app, folded)
	var wiped := WaterDrain.total_wiped_litres
	var amount := mug.water
	var before := dishes._accounted(t)
	tank._runoff(.018, Water.AMBER)
	await t._frames(Engine.physics_ticks_per_second / 2)
	t.check("a folded kitchen towel over the mug catches and stains from the drip",
			is_equal_approx(sheet.soaked, .018) and sheet._stain.is_equal_approx(Water.AMBER) and is_equal_approx(mug.water, amount))
	t.check("the kitchen paper counts that water once", is_equal_approx(WaterDrain.total_wiped_litres - wiped, .018)
			and absf(dishes._accounted(t) - before - .018) < .0001)
	sheet.body.global_position += Vector3.RIGHT * .25
	tank._runoff(.012, Water.COLOUR)
	await t._frames(Engine.physics_ticks_per_second / 2)
	t.check("sliding the paper away lets the drip through", is_equal_approx(sheet.soaked, .018)
			and absf(mug.water - amount - .012) < .0001)
	sheet.body.queue_free()


func _twist(t: Node, tank: Node, direction: float) -> void:
	var hand: XRController3D = t.left
	var cap: Knob = tank.cap
	await t._go(hand, cap.part.to_global(tank.ARM + Vector3.UP * .011))
	await t._grip(hand, true)
	t.check("the ordinary hand takes the washer cap", cap.holder == hand)
	var start := hand.global_basis
	for i in 12:
		hand.global_basis = Basis(cap.part.global_basis.y, direction * deg_to_rad(6.5 * (i + 1))) * start
		await t.get_tree().process_frame
	await t._grip(hand, false)
	await t._go(hand, cap.part.global_position + Vector3.UP * .30)


func _last_drops(t: Node, car: Node, tank: Node) -> void:
	car.tidy()
	tank.water = tank.SHOT * .25
	car._wash_glass(null)
	await t._frames(Engine.physics_ticks_per_second * 3)
	t.check("the last partial dose leaves dust and lights LOW", tank.low_lamp.visible and not tank.gauge.visible
			and is_equal_approx(car.wash._clean_strength, .5))
	car._wash_glass(null)
	await t._frames(Engine.physics_ticks_per_second / 3)
	t.check("a dry press moves the blades without spraying or lifting dust", car.wash._swept > .1
			and is_equal_approx(car.wash._clean_strength, .5) and not tank.is_physics_processing())
	car.wash.weather("storm", 1.0)
	await t._frames(Engine.physics_ticks_per_second / 3)
	t.check("only the exposed windshield benefits from rain", is_equal_approx(car.wash._clean_strength, 1.0 if car.sedan else .5))
	car.wash.weather("clear", 0.0)
