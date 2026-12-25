# Move the listening camera. Check the shared shelter map and the actual
# audio buses, including the interior surface of the two rumpus-room panes.
extends RefCounted


func run(t: Node) -> void:
	var app: Node = t.app
	var house: House = app.house
	var weather: Node = app.weather
	var mix: Node = weather.sound
	var saved: Dictionary = app.settings.chosen.duplicate()
	var camera := Camera3D.new()
	t.add_child(camera)
	camera.make_current()
	camera.position = Vector3(5.62, 1.55, 9.9)
	_sky(t, house)
	await _seasons(t)
	await _times(t)
	await _pausing(t)
	await _garden_walk(t, camera)
	app.settings.reset("weather")
	app._apply_settings()
	t.check("clear starts without a weather tick or drops", not weather.is_processing() and not weather.fall.visible)
	app.panel.changed.emit("weather", 1)
	t.check("Cloudy draws overcast without precipitation", weather.mode == "cloudy" and house.overcast > 0.5 and not weather.fall.visible)
	app.panel.changed.emit("weather", 1)
	app.settings.save()
	t.check("Rain applies through the menu and reloads from disk", weather.mode == "rain" and Settings.new().value("weather") == "rain")
	var marks: Node = house.wheel_marks
	for z: float in [-5.04, -7.0]:   # on the patio: under the eaves, and in the open
		marks.clear()
		for i in 40:
			marks.roll(-1, Vector3(3.0 + i * .1, 0, z), .05, 2.0)
		t.check("a wheel %s" % ("finds dry paving under the eaves" if z > -6 else "leaves a wet track in the rain"), (marks.laid == 0) == (z > -6))
	marks.clear()
	await t._frames(22)
	t.check("the yard has visible rain and a playing outdoor recording", weather.fall.visible and weather.fall.drops.multimesh.visible_instance_count > 0
			and mix.players.rain_open.playing and mix.players.rain_open.bus == house.walls.yard_bus
			and house.walls.audible_yard == "front-porch" and AudioServer.get_bus_index(house.walls.yard_bus) > 0)
	# Beads on a window lit warm at night were drawn in their own flat colour, darker than the glow behind
	# them: specks of dirt. Laid on with premultiplied alpha they dim what is behind on their dark side and add
	# light where they shine, so they read as water on any glass (seen in local renders at night and by day).
	var beads: String = (weather.fall.glass as ShaderMaterial).shader.code
	t.check("rain beads add their shine to the glass behind them rather than painting over it",
			beads.contains("blend_premul_alpha") and beads.contains("ALBEDO = own * cover;") and beads.contains("ALPHA = cover * mix(0.45, 0.25, shine);"))
	t.check("open lawn, porch, treehouse interior and exposed roof use the same map as the drops",
			weather.exposed(camera.position) and not weather.exposed(Vector3(5.6, 1.5, 6.3))
			and not weather.exposed(Vector3(8.4, 3.56, -15)) and weather.exposed(Vector3(8.4, 5.6, -15)))
	var leaks := []
	for room: String in house.view.rooms:
		if room in house._yards:
			continue
		var box: AABB = house.view.rooms[room]
		for corner in 8:
			var point := box.get_endpoint(corner).lerp(box.get_center(), 0.03)
			if weather.exposed(point):
				leaks.append(room)
	t.check("the precipitation field excludes every corner of every indoor room %s" % [leaks], leaks.is_empty())
	t.check("rain on its own cannot trigger thunder", weather._thunder_in < 0.0 and not mix.thunder.playing)
	await _through_windows(t, camera)
	await _ears(t, camera, Vector3(6.4, 1.4, -3.97))
	var window: AudioStreamPlayer3D = mix.players.rain_glass
	t.check("the kitchen taps come from the inside face of the sink window", window.playing and window.bus == &"Walls kitchen"
			and window.global_position.distance_to(Vector3(6.385, 1.55, -4.55)) < 0.1)
	await _ears(t, camera, Vector3(13.94, 1.2, -5.67))
	t.check("both rumpus windows have their own 3D impacts (%s, %s)" % [window.bus, mix.players.rain_side.bus],
			window.bus == &"Walls rumpus-room" and mix.players.rain_side.bus == &"Walls rumpus-room"
			and window.playing and mix.players.rain_side.playing)
	mix.nearby(camera.position, Vector2(2, 2), 0.6, weather.runoff.outlets)
	var north: float = mix.levels.rain_glass
	var east: float = mix.levels.rain_side
	mix.nearby(camera.position, Vector2(-2, -2), 0.6, weather.runoff.outlets)
	t.check("a turn of the wind moves the tapping from the north pane to the east", north > mix.levels.rain_glass and east < mix.levels.rain_side)
	await _ears(t, camera, Vector3(8.4, 3.62, -15.2))
	t.check("under the wooden roof the leaves and boards take over", mix.players.rain_wood.playing and mix.players.rain_leaves.playing
			and mix.levels.rain_open < 0.4 and mix.players.rain_wood.global_position.y > camera.position.y)
	await _walls(t, camera)
	await _canopy(t, camera)
	app.panel.changed.emit("weather", 1)
	t.check("Storm adds more drops", weather.mode == "storm" and weather.fall.drops.multimesh.visible_instance_count > weather.fall.DROPS)
	await t._frames(5)
	var ambience: float = app._env.ambient_light_energy
	weather.strike(343.0)
	await t._frames(3)
	t.check("a flash lights sky and a room with windows before the sound arrives", house._sky_flash.b > 0.1 and app._env.ambient_light_energy > ambience
			and weather._thunder_in > 0.0 and not mix.thunder.playing)
	await t._frames(82)
	t.check("thunder follows 343 metres away, through the yard bus", mix.thunder.playing and mix.thunder.bus == house.walls.yard_bus
			and is_equal_approx(app._env.ambient_light_energy, ambience))
	await _lightning(t, camera)
	weather.strike(1550.0)
	weather.configure("clear", "summer")
	t.check("leaving a storm cancels pending thunder and the rain tick", weather._thunder_in < 0.0 and not mix.thunder.playing
			and not weather.fall.visible and not weather.is_processing())
	await t._frames(300)
	t.check("after runoff and fades settle no weather step is running", not weather.runoff.is_physics_processing() and not mix.is_processing())
	await _snow(t, camera)
	app.settings.chosen = saved
	app.settings.save()
	app._apply_settings()
	camera.queue_free()
	app.head.make_current()


# A flash lifts the whole house's ambient light, so only an eye that can see the sky gets it: in a yard or a room
# with a window. In the windowless basement it stays dark. And the weather lays its share on as an offset: a share
# something else has put on the ambient light is still there when the flash has gone.
func _lightning(t: Node, camera: Camera3D) -> void:
	var app: Node = t.app
	var weather: Node = app.weather
	var view: RoomView = app.house.view
	t.check("the rooms a flash is seen from are listed once: the yards and the rooms with windows, not the basement",
			weather._sky_rooms.has("back-yard") and weather._sky_rooms.has("front-porch") and weather._sky_rooms.has("kitchen")
			and not weather._sky_rooms.has("basement"))
	if not view.rooms.has("basement"):
		return
	var cellar: AABB = view.rooms.basement
	camera.global_position = Vector3(cellar.get_center().x, cellar.position.y + 1.5, cellar.get_center().z)
	await t._frames(4)
	var dark: float = app._env.ambient_light_energy
	weather.strike(343.0)
	await t._frames(3)
	t.check("in the windowless basement (eye in %s) a flash lights the sky but not the room (%.3f, then %.3f)" % [view.eye_rooms(), dark, app._env.ambient_light_energy],
			view.eye_rooms().has("basement") and app.house._sky_flash.b > 0.1 and weather._flash > 0.5
			and is_equal_approx(app._env.ambient_light_energy, dark))
	await t._frames(90)   # that flash fades, unseen
	camera.global_position = Vector3(6.0, 1.6, -12.0)   # out on the back lawn
	await t._frames(4)
	app._env.ambient_light_energy += 0.05   # another share of the ambient light, put on by something else
	var base: float = app._env.ambient_light_energy
	weather.strike(343.0)
	await t._frames(3)
	var lit: float = app._env.ambient_light_energy
	await t._frames(90)
	t.check("on the back lawn a flash lifts the light (%.3f to %.3f) and, faded, leaves the other share on it (%.3f)" % [base, lit, app._env.ambient_light_energy],
			view.eye_rooms().has("back-yard") and lit > base + 0.1 and absf(app._env.ambient_light_energy - base) < 1e-4)
	app._env.ambient_light_energy -= 0.05


func _sky(t: Node, house: House) -> void:
	var skies := house.sky_materials
	t.check("the house has skies for windows and the yards", skies.size() > 2)
	if skies.is_empty():
		return
	# The real moon, from a known new moon (2000-01-06 18:14 UTC) and a 29.530588-day month: real new and full
	# moons, one at the anchor and two 24 years on, come out thinnest and full. Waxing, the lit side is the
	# right (moon_waning 0); after full moon it is mirrored to the left.
	var moon := func(date: Dictionary) -> Vector2:
		house.set_moon_date(date)
		return Vector2(skies[0].get_shader_parameter("moon_phase"), skies[0].get_shader_parameter("moon_waning"))
	var new_2000: Vector2 = moon.call({"year": 2000, "month": 1, "day": 6, "hour": 18, "minute": 14})
	var full_2000: Vector2 = moon.call({"year": 2000, "month": 1, "day": 21, "hour": 4, "minute": 40})
	var new_2024: Vector2 = moon.call({"year": 2024, "month": 1, "day": 11, "hour": 11, "minute": 57})
	var full_2024: Vector2 = moon.call({"year": 2024, "month": 1, "day": 25, "hour": 17, "minute": 54})
	t.check("real new moons are the thinnest crescent and real full moons full, 24 years apart too (%.2f, %.2f; %.2f, %.2f)" % [new_2000.x, full_2000.x, new_2024.x, full_2024.x],
			new_2000.x < -0.5 and new_2024.x < -0.5 and full_2000.x > 1.0 and full_2024.x > 1.0)
	var first_quarter: Vector2 = moon.call({"year": 2000, "month": 1, "day": 14, "hour": 13, "minute": 34})
	var last_quarter: Vector2 = moon.call({"year": 2000, "month": 1, "day": 28, "hour": 7, "minute": 57})
	t.check("a waxing moon is lit on the right, a waning one of the same size mirrored on the left (%s, %s)" % [first_quarter, last_quarter],
			first_quarter.y == 0.0 and last_quarter.y == 1.0 and absf(first_quarter.x - last_quarter.x) < 0.05)
	var code: String = house.sky_shader.code if house.sky_shader else ""
	t.check("the sky mirrors the moon's lit side when it wanes", code.contains("point.x = moon_waning > 0.5 ? -point.x : point.x;"))
	house.set_moon_date({"year": 2000, "month": 1, "day": 21, "hour": 4, "minute": 40})
	house.set_time_of_day("night")
	var match_all := true
	for sky in skies:
		match_all = match_all and sky.get_shader_parameter("moon_phase") > 1.0 and sky.get_shader_parameter("moon_waning") == 0.0 \
				and is_equal_approx(sky.get_shader_parameter("hour"), 23.2)
	t.check("the window cards and domes share the lunar phase and the hour", match_all)
	house.set_moon_date(Time.get_date_dict_from_system())


func _through_windows(t: Node, camera: Camera3D) -> void:
	var view: RoomView = t.app.house.view
	var fall: Node = t.app.weather.fall
	var missing := 0
	var covered := {}
	for sheet: MeshInstance3D in fall.panes:
		var i: int = sheet.get_meta("window_index", -1)
		if i < 0 or i >= view.windows.size():
			missing += 1
			continue
		covered[i] = true
		var n: int = sheet.get_meta("room_view", -1)
		if not view._groups[view._key_of[view.windows[i].room]].has(n):
			missing += 1
		for yard: String in view._windows_into:
			if view._windows_into[yard].has(i) and not view._groups[view._key_of[yard]].has(n):
				missing += 1
	t.check("wet panes follow both the indoor view and the yard outside", not view.windows.is_empty()
			and covered.size() == view.windows.size() and missing == 0)
	for yard: String in ["front-porch", "back-yard"]:
		var halo := t.app.house.get_node(yard).find_child("LampHalo", true, false) as MeshInstance3D
		t.check(yard + " has a bulb to reflect", halo != null)
		if not halo:
			continue
		var was_on := halo.visible
		for on in [false, true]:
			halo.visible = on
			var bulb: Vector4 = fall.paving.get_shader_parameter("porch" if yard == "front-porch" else "patio")
			t.check(yard + " reflection follows the bulb", bulb.w == float(on) and Vector3(bulb.x, bulb.y, bulb.z).is_equal_approx(halo.global_position))
		halo.visible = was_on
		var lamp := halo.get_node_or_null("LanternLight") as Light3D
		t.check(yard + " light reaches only yard surfaces and fades with distance",
			lamp != null and not lamp.shadow_enabled and lamp.distance_fade_enabled and lamp.light_cull_mask == House.YARD_SURFACE
			and (lamp is SpotLight3D if Settings.pc_detail else lamp is OmniLight3D))
	var home := camera.transform
	var street: MeshInstance3D
	var patio: MeshInstance3D
	for patch: MeshInstance3D in fall.patches:
		if patch.position.z > 14:
			street = patch
		if patch.position.z < -5 and patch.mesh.get_aabb().size.x > 5:
			patio = patch
	t.check("the street and patio have rain surfaces", street != null and patio != null)
	if not street or not patio:
		return
	# A small step back from the front window used to dry the entire road.
	var front := Vector3(2.08, 1.58, 4.3)
	var road := Vector3(2.1, .2, 12.9)
	for shot in [[front + Vector3.BACK * .33, road], [front, road],
			[front, Vector3(8, .42, 10.8)], [front, Vector3(2, 1.2, 1)], [front, road],
			[Vector3(1.75, 1.58, -3.2), Vector3(1.84, .18, -9.5)],
			[Vector3(2.08, 1.61, -2.7), road]]:
		camera.look_at_from_position(shot[0], shot[1])
		await t._frames(2)
		view.settle()
		fall.nearby(shot[0], Vector2.ZERO, .5)
		if shot[0] == front and shot[1].z < front.z:
			continue  # Face into the room, then look straight back out.
		var rear: bool = shot[1].z < 0
		var yard := "back-yard" if rear else "front-porch"
		var patch := patio if rear else street
		var surface: MeshInstance3D = fall.drive if fall.level > 0 else patch
		t.check("the %s surface stays with %s through the window at %s" % [t.app.weather.mode, yard, shot[0]],
				view.drawn.has("room " + yard) and surface.is_visible_in_tree() and (surface.layers & camera.cull_mask) != 0
				and patch.visible == (fall.level == 0))
	camera.transform = home


func _snow_cover(t: Node, drive: Node) -> void:
	# The lawn stays banked after every flake is scraped away. Probe both
	# seams, including the last few centimetres either side of the concrete.
	var space: PhysicsDirectSpaceState3D = t.app.get_world_3d().direct_space_state
	var leaves: RefCounted = t.app.weather.leaves.ground
	for z: float in [4.6, 6.8, 10.32]:
		var gap := 0.0
		for x: float in [10.8, 11.12, 11.46, 11.48, 16.36, 16.38, 16.92, 17.22, 17.46]:
			var p := Vector3(x, 0, z)
			var height: float = drive.ground_at(p)
			gap = maxf(gap, absf(height - leaves.height(p)))
			for layer: int in [Layers.WORLD, Layers.HAND_WORLD]:
				var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * .1, p + Vector3.DOWN * .5, layer)
				var hit := space.intersect_ray(ray)
				gap = maxf(gap, absf(height - hit.get("position", Vector3.INF).y))
		t.check("feet, hands, snow and leaves meet the same bank at z %.2f (gap %.4f m)" % [z, gap], gap < .005)
	var lip := Vector3(14.7, drive.floor_at(3.87), 3.87)
	t.check("a thinner layer blows under the eave onto the apron and the blade reaches it",
			drive.depth(lip) > .006 and drive.depth(lip) < drive.depth(lip + Vector3.BACK * 1.5)
			and drive.depth(Vector3(14.7, 0, 3.73)) == 0
			and drive.clear_at(lip, .19) > 0 and drive.depth(lip) < .001)
	var top := Vector3(14.7, drive.floor_at(4.96), 4.96)
	var lower := Vector3(15.2, drive.floor_at(10.32), 10.32)
	var grass := Vector3(17.225, lerpf(-.34, lower.y, .5), lower.z)   # halfway down the east bank
	for p: Vector3 in [top, lower, grass, Vector3(4.6, -.34, 9), Vector3(5.64, -.33, 9),
			Vector3(3, -.33, 12), Vector3(2, -.334, 16), Vector3(-1.5, -.33, 3),
			Vector3(6.5, -.328, -7.7), Vector3(7, -.34, -10)]:
		t.check("snow reaches the ground and can be cleared at %s" % p,
				absf(drive.ground_at(p) - p.y) < .012 and drive.depth(p) > .02
				and drive.clear_at(p, .2) > 0 and drive.depth(p) < .001)
	t.check("snow continues past the lawn but stays outside the house and garage",
			drive.depth(Vector3(21, -.34, 9)) > .02 and drive.depth(Vector3(6, 0, 0)) == 0
			and drive.depth(Vector3(14, 0, 3)) == 0 and drive.depth(Vector3(5.6, 0, 6.35)) == 0)
	var across := true
	for i in 24:
		var p := lower + Vector3.RIGHT * .09 * i
		p.y = drive.ground_at(p)
		drive.clear_at(p, .19)
		across = across and drive.depth(p) < .001
	# A cut fills again as fast as snow falls (lib/climate): about 1.3 cm in an hour of the air's time.
	t.app.weather.climate.advance(2.0 * 3600.0)
	drive.advance(.2)
	t.check("one unbroken cut across concrete and grass refills on both sides",
			across and drive.depth(lip) > .001 and drive.depth(lower) > .005
			and is_equal_approx(drive.depth(lower), drive.depth(grass))
			and drive.depth(grass + Vector3.BACK) > drive.depth(grass))
	drive.tidy()


func _snow(t: Node, camera: Camera3D) -> void:
	var app: Node = t.app
	var weather: Node = app.weather
	app.settings.reset("season")
	app.settings.reset("weather")
	app.panel.changed.emit("season", 1)
	app.panel.changed.emit("weather", -1)
	if Settings.pc_detail:
		t.check("PC weather wraps back to Hurricane", weather.mode == "hurricane")
		app.panel.changed.emit("weather", -1)
	t.check("outside winter the arrow skips Snow", weather.mode == "storm")
	app.panel.changed.emit("season", 1)
	app.panel.changed.emit("season", 1)
	app.panel.changed.emit("weather", 1)
	app.settings.save()
	var reloaded := Settings.new()
	t.check("Snow reopens with Winter selected", reloaded.season() == "winter" and reloaded.value("weather") == "snow")
	await t._frames(30)
	var snow_count: int = weather.fall.FLAKES * (3 if Settings.pc_detail else 1)
	t.check("winter flakes drift outside with wind and frost", weather.mode == "snow" and weather.fall.visible
			and weather.fall.drops.multimesh.visible_instance_count == snow_count
			and weather.fall.drive.visible and is_equal_approx(weather.fall.drive.spacing, .075 if Settings.pc_detail else .15)
			and weather.exposed(Vector3(4, 1.4, 10)) and not weather.exposed(Vector3(6, 1.4, -3.6))
			and not weather.fall.glass.get_shader_parameter("wet") and weather.sound.players.wind_winter.playing and weather._rate() == 0.0)
	var fall: Node = weather.fall
	var pane: Node3D = fall.panes[0]
	var drive: Node = fall.drive
	await _through_windows(t, camera)
	_snow_cover(t, drive)
	var on_slope := Vector3(14.8, drive.floor_at(7.48), 7.48)
	var beside := on_slope + Vector3.RIGHT * .6
	var snow: float = drive.depth(on_slope)
	t.check("snow follows the incline and ignores tools in midair", snow > .02 and
			drive.floor_at(5.8) > on_slope.y and on_slope.y > drive.floor_at(9.2)
			and drive.clear_at(on_slope + Vector3.UP, .28) == 0)
	t.check("a cut clears only the blade width", drive.clear_at(on_slope, .28) > 0
			and drive.depth(on_slope) < .001 and drive.depth(beside) == snow)
	if app.house.has_node("garage"):
		var yard: Node = t._behaviour("yard_tools", "garage")
		if yard:
			var body: RigidBody3D = yard.thrower.body
			var home := body.global_transform
			body.global_transform = Transform3D(Basis.IDENTITY, beside - Vector3(0,0,.437))
			yard._throw(1.0)
			t.check("the running blower cuts the actual drive, loads the motor and throws through the chute",
					yard._drive == drive and yard._snow and drive.depth(beside) < .001
					and yard._load_time > 0 and yard._speed[0].x < -2)
			yard.chute.turn_to(PI / 2)
			yard._eject(0, 1.0)
			var ahead: bool = yard._speed[0].z > 5 and absf(yard._speed[0].x) < .5
			yard.chute.turn_to(PI)
			yard._eject(0, 1.0)
			t.check("the chute turns the mouth, hand contact and spray together", ahead and yard._speed[0].x > 5
					and body.to_local(yard.to_global(yard._at[0])).x > .17 and yard.chute.solid.position.x > 0)
			yard.chute.turn_to(0)
			var lawn := Vector3(7.0, -.34, -10)
			body.global_transform = Transform3D(Basis.IDENTITY, lawn - Vector3(0, 0, .437))
			yard._throw(1.0)
			var walk := Vector3(5.6, -.33, 9)
			yard._sweep(yard.tools[3], yard.to_local(walk - Vector3.RIGHT * .1), yard.to_local(walk), .05)
			t.check("the blower clears the back lawn and the shovel clears the walk",
					drive.depth(lawn) < .001 and drive.depth(walk) < .001)
			t.check("the starter and the two motors have their own recordings", yard._starter.stream
					and yard._motors[yard.thrower].stream and yard._motors[yard.blower].stream
					and yard._motors[yard.thrower].stream != yard._motors[yard.blower].stream)
			body.global_transform = home
			beside = on_slope - Vector3.RIGHT * .6
		else:
			t.check("garage tools are present for snow", false)
	app.panel.changed.emit("weather", 1)
	for i in 50:
		fall.nearby(pane.global_position, Vector2.ZERO, .5)
		drive.advance(.2)
	# Nothing tells the glass that it is a blizzard. The cold comes in, and four hours of it
	# (lib/climate) frost the windows of the heated rooms right over.
	weather.climate.advance(4.0 * 3600.0)
	t.check("a blizzard builds frost, drives more flakes and fills tracks", weather.mode == "blizzard"
			and fall.drops.multimesh.visible_instance_count > snow_count and pane.visible
			and fall.frost > .9 and drive.depth(on_slope) > .04 and drive.depth(on_slope) < drive.depth(beside))
	app.panel.changed.emit("weather", 1)
	for i in 50:
		fall.nearby(pane.global_position, Vector2.ZERO, .5)
	weather.climate.advance(3.0 * 3600.0)
	t.check("the tracks know that the snow is lower now", is_equal_approx(t.app.house.wheel_marks._track_paint.get_shader_parameter("fallen"), minf(drive.total, drive.DEPTH[drive.level])))
	t.check("flurries thin the frost and soften the wind", weather.mode == "flurries"
			and fall.drops.multimesh.visible_instance_count < snow_count and fall.wind_scale < .18 and fall.frost < .45)
	app.panel.changed.emit("weather", 1)
	await _snow_play(t, camera)
	app.panel.changed.emit("season", 1)
	t.check("leaving winter clears the snow and updates the menu", weather.mode == "clear" and app.settings.value("weather") == "clear"
			and not weather.fall.visible and not weather.is_processing() and fall.frost == 0.0 and not drive.visible
			and not weather.snow_play.is_physics_processing() and weather.snow_play.marks.count == 0)
	await _melt(t, weather.snow_play)


func _melt(t: Node, play: Node) -> void:
	var grill: Node = t._behaviour("barbecue", "back-yard")
	grill.ignite()
	var flame: Vector3 = grill.flame_points()[0]
	var above := flame + Vector3.UP * .18
	if not Settings.pc_detail:
		t.check("the standard profile leaves frozen contacts asleep", not play.melt_at_fire(above, flame, .015, .01)
				and play._melts.is_empty() and not play.is_physics_processing())
		grill.tidy()
		return
	var start := WaterDrain.summary(t.get_tree())
	var side := Vector3.RIGHT * .4
	t.check("ice missing the fire stays solid", not play.melt_at_fire(above + side, flame + side, .015, .01)
			and not play.is_physics_processing())
	t.check("ice cannot reach the fire through the bottom of the bowl",
			not play.melt_at_fire(flame + Vector3.DOWN * .4, flame, .015, .01) and not play.is_physics_processing())
	t.check("a small piece of ice reaches the coals even outside winter", play.melt_at_fire(above, flame, .015, .012))
	await t._frames(2)
	t.check("the ice shrinks as it melts and dims the fire", play._melting == 1 and play._melts[0].radius < .015
			and play._air.visible_instance_count == 1 and grill._burn_heat > .79 and grill._burn_heat < 1.0)
	await t._frames(14)
	t.check("the last drop of a small piece steams away with the coals still lit", grill.lit
			and is_equal_approx(grill._burn_heat, 1.0 - .012 * 18.0) and not play.is_physics_processing()
			and is_equal_approx(WaterDrain.total_evaporated_litres - start.evaporated_litres, .012))
	t.app.weather.configure("snow", "winter")
	var powder := 2.0 * 4.0 * PI / 3.0 * .02 ** 3 * 90.0
	for i in 2:
		play.contact(above, flame, Vector3.DOWN * 8, play.BLOWER, .02)
	t.check("two clumps hitting the same spot share one melting patch",
			play._melting == 1 and is_equal_approx(play._melts[0].litres, powder))
	await t._frames(14)
	var cooled: float = grill._burn_heat
	t.check("the flame loses only the heat of the two clumps",
			grill.lit and is_equal_approx(cooled, 1.0 - (.012 + powder) * 18.0))
	var ball: float = play.palms[0].RADIUS
	play.launch(above, Vector3.DOWN * 8, ball, play.BALL)
	await t._frames(4)
	t.check("a fast snowball strikes the flame once and melts in stages", play._count == 0
			and play._melting == 1 and grill.lit and grill._burn_heat < cooled and play.marks.count == 0)
	t.app.weather.configure("clear", "spring")
	await t._frames(Engine.physics_ticks_per_second)
	var after := WaterDrain.summary(t.get_tree())
	var steam: float = after.evaporated_litres - start.evaporated_litres
	var wet: float = after.active_surface_litres - start.active_surface_litres
	var total: float = steam + wet + after.falling_litres - start.falling_litres + after.drained_litres - start.drained_litres
	var expected := .012 + powder + 4.0 * PI / 3.0 * ball ** 3 * 320.0
	t.check("the fire goes out and the rest spills even if winter ends (%.5f L steam, %.5f L wet)" % [steam, wet],
			not grill.lit and wet > .02 and absf(total - expected) < .00001)
	t.check("the batch and physics sleep after the last melt", play._melting == 0
			and play._air.visible_instance_count == 0 and not play.is_physics_processing())
	grill.tidy()
	if t.app.house.has_node("living-room"):
		var hearth: Node = t._behaviour("fireplace", "living-room")
		hearth.add_lighter_fluid(.02)
		hearth.ignite()
		var centre: Vector3 = hearth.flame_points()[1]
		var before := WaterDrain.summary(t.get_tree())
		var packed: float = 4.0 * PI / 3.0 * ball ** 3 * play.PACKED
		t.check("packed snow hits the centre flame above the logs",
				play.melt_at_fire(centre + Vector3(.17, .04, 0.), centre, ball, packed))
		await t._frames(Engine.physics_ticks_per_second)
		var cold := WaterDrain.summary(t.get_tree())
		var steam_l: float = cold.evaporated_litres - before.evaporated_litres
		var runoff_l: float = cold.active_surface_litres - before.active_surface_litres
		t.check("the cold hearth keeps the rest of the snowball (%.5f L steam, %.5f L wet)" % [steam_l, runoff_l],
				not hearth.lit and steam_l > .04 and runoff_l > .04
				and absf(steam_l + runoff_l - packed) < .00001)
		hearth.tidy()
	if t.app.house.has_node("dining-room"):
		var candle: Node = t._behaviour("candlestick (dining candlestick south)")
		candle.set_lit(true)
		var wick: Vector3 = candle.flame_points()[0]
		t.check("ice resting against a candle reaches its wick", play.melt_at_fire(wick, wick, .01, .003))
		await t._frames(2)
		t.check("a few drops put out a wick and the cold wick melts nothing",
				not candle.lit and not play.melt_at_fire(wick, wick, .01, .003) and not play.is_physics_processing())
		candle.tidy()


func _snow_play(t: Node, camera: Camera3D) -> void:
	var app: Node = t.app
	var play: Node = app.weather.snow_play
	var drive: Node = play.drive
	var porch: AABB = drive.porch
	var door := Vector3(porch.get_center().x, porch.end.y + .18, porch.position.z + .09)
	var full: float = drive.depth(door)
	t.check("Snowed in starts with a deep bank outside the front door", app.weather.mode == "snowed_in"
			and full > 1 and drive.depth(door + Vector3.FORWARD * .24) == 0)
	drive.clear_at(door, .22, .19)
	t.check("a shovel bite removes only the top layer", absf(drive.depth(door) - full + .19) < .001)
	drive.clear_at(door, .3)
	drive.advance(.2)
	t.check("a second cut reaches the porch", drive.depth(door) < .01)
	# Snow fills it again as fast as it falls: 2 cm an hour, so most of a day. The test lets that much fall at once.
	drive.fall(drive.DEPTH[drive.level])
	drive.advance(.2)
	t.check("the drift can fill back in", drive.depth(door) > 1.3)
	var c := XRController3D.new()
	t.add_child(c)
	var palm: Holdable = play.palms[0]
	var original: XRController3D = palm.hand
	palm.hand = c
	c.global_position = door + Vector3.UP * .65
	palm.advance(.02)
	c.global_position.x += .04
	palm.advance(.02)
	t.check("brushing cuts the bank and either hand can scoop", drive.depth(door) < 1.35 and play.palms.size() == 2
			and app.grabber.nearest(c, play.palms, true, [c.global_position]) == palm)
	app.grabber.take(c, palm)
	t.check("a packed ball is visible in the palm", palm.part.visible and palm.holder == c)
	for i in 5:
		c.global_position.z += .103
		palm.advance(.015)
	var before: int = play._count
	app.grabber.release(c)
	t.check("a released ball keeps the throwing speed", not palm.part.visible and play._count == before + 1
			and play._pieces[before].velocity.z > 5)
	palm.hand = original
	play.tidy()
	var rail: Node = t._behaviour("mittens (mitten rail)")
	for i in 2:
		var scoop: Holdable = play.palms[i]
		var hand: XRController3D = scoop.hand
		var fingers := Hands.fingers(hand)
		var bare_seat := Vector3.ZERO
		for padded in [false, true]:
			if padded:
				app.grabber.take(hand, rail.hooks[i])
			app.grabber.take(hand, scoop)
			var seat := Hands.collision_hand(hand).to_local(scoop.part.global_position)
			var gap := INF
			for finger: String in fingers.curl:
				var samples: Array = fingers._surface._digits[finger]
				var bend := roundi(fingers.curl[finger] * (samples.size() - 1))
				for point: Vector3 in samples[bend]:
					gap = minf(gap, seat.distance_to(point) - scoop.RADIUS)
			t.check("all four digits cup the ball outside the skin", fingers.curl.size() == 4 and gap >= 0 and gap < .014)
			if padded:
				t.check("the ball clears the extra wool", gap > .006 and seat.distance_to(bare_seat) > .006)
			else:
				bare_seat = seat
			var released_at := scoop.part.global_position
			app.grabber.release(hand)
			t.check("the ball leaves the fitted grip and the hand opens", fingers.curl.is_empty()
					and play._pieces[play._count - 1].at.is_equal_approx(released_at))
			play.tidy()
	rail.tidy()
	camera.position = Vector3(2.4, 1.3, 4.6)
	await t._frames(4)
	var fitted := 0
	for sash in app.house.sashes:
		if sash._yard != "" and sash._shapes.size() == sash.panes.size():
			fitted += 1
	t.check("flat windows keep their lift and outdoor sound path", fitted > 0 and fitted == app.house.sashes.size())
	await _window_paths(t, play)
	await _bays(t, camera, c, play)
	camera.position = Vector3(2.4, 1.3, 4.6)
	await t._frames(4)
	play.marks.advance(42)
	var start := Vector3(2.43, 1.12, 8)
	var end := Vector3(2.43, 1.12, 4.9)
	var throw_speed := Vector3.FORWARD * 7.1
	play.contact(start, end, throw_speed, play.BALL, .052)
	play.contact(start + Vector3.UP * .065, end + Vector3.UP * .065, throw_speed, play.BLOWER, .035)
	t.check("blower and hand leave overlapping marks on the fixed picture window", play.marks.count == 2
			and play.marks.spots[0].glass and play.marks.spots[1].glass and play.marks.spots[1].sash == null
			and Sounds.stream("snow_glass") != Sounds.stream("snow_wall"))
	play.contact(Vector3(3.58, 1.4, 8), Vector3(3.58, 1.4, 5), throw_speed, play.BALL, .052)
	t.check("the wall beside the glass takes a solid hit", play.marks.count > 2 and not play.marks.spots[play.marks.count - 1].glass)
	play.marks.advance(42)
	t.check("old marks slide away and melt", play.marks.count == 0 and not play.marks.visible)
	var tree = play.trees.trees[0]
	var load_before: float = tree.load
	play.contact(Vector3(-.509, .85, 8.8), Vector3(-.509, .85, 6.6), Vector3.FORWARD * 1.7, play.BALL, .052)
	var tapped: float = tree.load
	play.contact(Vector3(-.509, 2.88, 9.88), Vector3(-.509, 2.88, 6.68), throw_speed, play.BALL, .052)
	t.check("a tap sheds a little and a hard canopy hit drops most of the rest", tapped < load_before
			and tapped > load_before * .7 and tree.load < tapped * .1 and play._count > 12)
	c.queue_free()
	await _dig_out(t, drive, porch)


func _dig_out(t: Node, drive: Node, porch: AABB) -> void:
	var door: Door = t._holdable("front door", "front-hall")
	if not door:
		t.check("the entrance is present", false)
		return
	var player: Node = t.app.player
	var body: XRToolsPlayerBody = player.body
	var start := body.global_transform
	var actual: Callable = player.stick
	var stick: XRToolsMovementProvider = t.Stick.new()
	body._movement_providers.append(stick)
	player.stick = func(): return stick.push
	door.set_angle(deg_to_rad(95))
	var foot := Vector3(porch.get_center().x, porch.end.y, porch.position.z)
	player.spawn(foot + Vector3.FORWARD, 0)
	await t._frames(20)
	stick.push = Vector2(0, -player.walker.max_speed)
	await t._frames(155)
	var stopped := body.global_position.z
	t.check("the drift stops a walker at the open door", stopped < foot.z and stopped > foot.z - .25)
	for i in 10:
		drive.clear_at(foot + Vector3.BACK * i * .14, .36)
	for i in 280:
		await t.get_tree().physics_frame
		if body.global_position.z > foot.z + 1.2:
			break
	t.check("the same stick pressure walks through the cut", body.global_position.z > foot.z + 1.2)
	player.stick = actual
	body._movement_providers.erase(stick)
	stick.free()
	body.teleport(start)
	door.tidy()


# Compare the actual wood with the bottom of the glass, its wet face and
# the solid barrier. A ray well inside the opening misses a dangling strip.
func _rail_fits(sash: Holdable) -> bool:
	var pane: MeshInstance3D = sash.panes[0]
	var rail := sash.part as MeshInstance3D
	var wet: MeshInstance3D = sash._wet
	if not wet or sash._shapes.is_empty():
		return false
	var local := pane.global_transform.affine_inverse()
	var wood := local * rail.global_transform * rail.get_aabb()
	var rain := local * wet.global_transform * wet.get_aabb()
	var glass := pane.get_aabb()
	var edge: float = glass.position.y + pane.material_override.get_shader_parameter("lift")
	var shape: CollisionShape3D = sash._shapes[0]
	var bottom := (local * shape.global_transform).origin.y - (shape.shape as BoxShape3D).size.y * .5
	return wood.position.x <= glass.position.x + .0001 and wood.end.x >= glass.end.x - .0001 \
			and absf(wood.position.y - edge) < .0001 and absf(rain.position.y - edge) < .0001 \
			and absf(bottom - edge) < .0001 and absf(rain.end.y - glass.end.y) < .0001


# Look through the clear room opening, then move each real side pane with a hand.
func _bays(t: Node, camera: Camera3D, hand: XRController3D, play: Node) -> void:
	var app: Node = t.app
	var space := camera.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = play.MASK
	var home := hand.global_transform
	var names := []
	for bay in app.house.bays:
		names.append(bay.room)
		var center: Vector3 = bay.center.global_position
		var inside: Vector3 = bay.opening.global_position
		var front: Vector3 = bay.center.global_basis.z
		camera.look_at_from_position(inside - front * .54, center)
		await t._frames(5)
		ray.from = inside - front * .19
		ray.to = center + front * .08
		var fixed := space.intersect_ray(ray)
		t.check("%s bay has no inner glass, lift or crossing bars" % bay.room,
				fixed and fixed.collider.get_meta("surface", "") == "glass"
				and fixed.position.distance_to(center) < .01 and center.distance_to(inside) > .4
				and not bay.opening.find_child("sash lift", true, false))
		for leaf in bay.leaves:
			var label: String = bay.room + " " + leaf.part.name
			var curtain: Cloth
			for item in t.get_tree().get_nodes_in_group(Holdable.GROUP):
				if item is Cloth and item._sash == leaf:
					curtain = item
					break
			var pull: Vector3 = leaf._pull.global_position
			var rest: Transform3D = leaf._rest
			var through := rest * Vector3(leaf.free_side * leaf.width * .37, .1, 0)
			ray.from = through - rest.basis.z * .18
			ray.to = through + rest.basis.z * .18
			var hit := space.intersect_ray(ray)
			t.check(label + " seals the angled opening at the glass", hit.get("collider") == leaf.body
					and absf(through.distance_to(hit.position) - .006) < .001)
			hand.global_position = pull
			await t._frames(2)
			t.check(label + " can be selected by its pull", app.grabber.nearest(hand, null, true, [pull]) == leaf)
			app.grabber.take(hand, leaf)
			await t._swing(hand, leaf, pull, leaf.THROW)
			app.grabber.release(hand)
			await t._frames(5)
			var opened: Vector3 = leaf._pull.global_position
			t.check(label + " swings outside and stays reachable", leaf.angle() > deg_to_rad(35)
					and (opened - pull).dot(rest.basis.z) > .2 and absf(opened.y - pull.y) < .005
					and space.intersect_ray(ray).is_empty() and app.house.walls._vents.has(leaf))
			# Only PC weather couples the cloth simulation to open windows.
			if Settings.pc_detail:
				t.check(label + " lets a draft past its own curtain", curtain and curtain._draft)
			else:
				t.check(label + " vents without waking curtain physics", not curtain and leaf.vent_fraction() > 0.0)
			var start := pull.lerp(inside, .25)
			start.y = opened.y
			start -= front * ((start - inside).dot(front) + .15)
			var palm := PhysicsShapeQueryParameters3D.new()
			var ball := SphereShape3D.new()
			ball.radius = .045
			palm.shape = ball
			palm.collision_mask = play.MASK
			palm.exclude = [leaf.body.get_rid()]
			palm.transform = Transform3D(Basis.IDENTITY, start)
			palm.motion = opened - start
			var grip := space.intersect_ray(PhysicsRayQueryParameters3D.create(start, opened, play.MASK))
			t.check(label + " has a clear reach from inside", grip.get("collider") == leaf.body
					and opened.distance_to(grip.position) < .035 and space.cast_motion(palm)[0] == 1.0)
			palm.motion = Vector3.ZERO
			var clear := true
			for step in 15:
				var arc := Basis(leaf._axis, leaf.high * step / 14.0)
				palm.transform.origin = leaf._pivot + arc * (pull - leaf._pivot)
				if not space.intersect_shape(palm, 1).is_empty():
					clear = false
					break
			t.check(label + " clears the jamb through the whole pull", clear)
			t.check(label + " leaves the other lights fixed", bay.center.global_position.is_equal_approx(center)
					and bay.leaves.all(func(other: Hinge) -> bool: return other == leaf or absf(other.angle()) < .001))
			var glass: MeshInstance3D = leaf.panes[0]
			var wet_at := glass.global_position + glass.global_basis.z * .009
			t.check(label + " carries its rain with it", app.weather.fall.panes.any(
					func(sheet: MeshInstance3D) -> bool: return sheet.global_position.distance_to(wet_at) < .002))
			hand.global_position = opened
			t.check(label + " can be taken again", app.grabber.nearest(hand, null, true, [opened]) == leaf)
			app.grabber.take(hand, leaf)
			await t._swing(hand, leaf, pull, 0, leaf.THROW)
			app.grabber.release(hand)
			await t._frames(12)
			t.check(label + " latches and seals the glass", leaf.body.freeze and leaf.vent_fraction() == 0.0
					and space.intersect_ray(ray).get("collider") == leaf.body)
			if Settings.pc_detail:
				t.check(label + " stops the draft when shut", curtain and not curtain._draft)
			leaf.tidy()
	hand.global_transform = home
	t.check("the living and dining rooms both have projecting bays",
			names.size() == 2 and "living-room" in names and "dining-room" in names)


# Find an unobstructed strip on each lower pane around bars and deep sills.
func _window_paths(t: Node, play: Node3D) -> void:
	var space: PhysicsDirectSpaceState3D = play.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = play.MASK
	for open in [false, true]:
		for sash in t.app.house.sashes:
			sash.set_rise(sash.travel if open else 0)
		await t._frames(2)
		for sash in t.app.house.sashes:
			var pane: MeshInstance3D = sash.panes[0]
			var size: Vector2 = pane.mesh.size
			var through := false
			for u in [-.33, -.15, .15, .33]:
				var p := pane.to_global(Vector3(u * size.x, -.20 * size.y, 0))
				ray.from = p + pane.global_basis.z * .96
				ray.to = p - pane.global_basis.z * .12
				var hit: Dictionary = space.intersect_ray(ray)
				if (open and not hit) or (not open and hit and hit.collider.has_meta("sash") and hit.collider.get_meta("sash") == sash):
					through = true
					break
			t.check("%s window at %s responds to snow when %s" % [sash.room, pane.global_position, "raised" if open else "shut"], through)
	for sash in t.app.house.sashes:
		var fits := true
		for fraction in [.35, .82, 1.0, .57, 0.0]:
			sash.set_rise(sash.travel * fraction)
			fits = _rail_fits(sash) and fits
		t.check("%s window at %s keeps the glass and rain seated in the rail both ways" % [
				sash.room, sash.part.global_position], fits)
		sash.tidy()
	await t._frames(2)


func _seasons(t: Node) -> void:
	var app: Node = t.app
	var mix: Node = app.weather.sound
	app.settings.reset("season")
	app.settings.reset("weather")
	app.settings.reset("time")
	app._apply_settings()
	t.check("Auto follows the local calendar including December through February",
			app.weather.season == Settings.local_season(Time.get_date_dict_from_system().month)
			and Settings.local_season(12) == "winter" and Settings.local_season(2) == "winter"
			and Settings.local_season(3) == "spring" and Settings.local_season(6) == "summer"
			and Settings.local_season(9) == "autumn")
	app.panel.changed.emit("season", 1)
	app.settings.save()
	await t._frames(3)
	t.check("the summer setting survives reload and brings the daytime neighbourhood", Settings.new().value("season") == "summer"
			and mix.players.suburb_day.playing and not mix._bird.is_stopped())
	app.house.set_time_of_day("night")
	t.check("night replaces daytime birds with crickets", mix.levels.crickets > 0.0 and mix.levels.suburb_day == 0.0 and mix._bird.is_stopped())
	app.panel.changed.emit("season", 1)
	t.check("autumn has the sound of wind in the leaves", mix.levels.wind_leaves > 0.3 and mix.levels.crickets == 0.0)
	app.panel.changed.emit("season", 1)
	t.check("winter is quieter with a different wind", mix.levels.wind_winter > 0.0 and mix.levels.wind_leaves == 0.0)
	app.panel.changed.emit("season", 1)
	t.check("spring birds return in daylight", app.weather.season == "spring" and not mix._bird.is_stopped())
	app.panel.changed.emit("season", 1)


# The beds follow the house palette's day, dawn, dusk and night weights, not a switch at a set hour.
func _times(t: Node) -> void:
	var app: Node = t.app
	var mix: Node = app.weather.sound
	app.weather.configure("clear", "summer")
	mix.sunlight(13.2)
	var day_birds: float = mix._song_rate()
	mix.sunlight(6.4)
	t.check("the dawn chorus calls far more often than the day's birds, over the waking street",
			mix._song_rate() > 4.0 * day_birds and not mix._bird.is_stopped() and mix.levels.suburb_day > 0.0)
	var steps := PackedFloat32Array()   # summer crickets as the clock runs through dusk, 0.08 h a step as the house moves it
	for i in 50:
		mix.sunlight(16.5 + 0.08 * i)
		steps.append(mix.levels.crickets)
	var jump := 0.0
	for i in range(1, steps.size()):
		jump = maxf(jump, absf(steps[i] - steps[i - 1]))
	mix.sunlight(18.6)
	t.check("at dusk the first crickets come in under the thinning street, a little each step (largest %.3f)" % jump,
			jump < 0.03 and steps[0] == 0.0 and steps[-1] > 0.3 and mix.levels.crickets > 0.0 and mix.levels.crickets < 0.41
			and mix.levels.suburb_day > 0.0 and mix.levels.suburb_day < 0.44)
	app.weather.configure("clear", "spring")
	mix.sunlight(23.2)
	t.check("spring nights have a light bed: fewer, slower crickets and a breeze", mix.levels.crickets > 0.0 and mix.levels.crickets < 0.25
			and mix.players.crickets.pitch_scale < 1.0 and mix.levels.wind_leaves > 0.0 and mix._bird.is_stopped())
	mix.sunlight(app.house.solar_hour)


# A loop that falls silent pauses and later goes on from where it was: none is stopped, so none seeks again.
# A close sound switches on nearer than it switches off.
func _pausing(t: Node) -> void:
	var app: Node = t.app
	var mix: Node = app.weather.sound
	app.weather.configure("clear", "summer")
	mix.sunlight(23.2)
	var crickets: AudioStreamPlayer = mix.players.crickets
	await t._frames(10)
	mix.sunlight(13.2)
	await t._frames(260)   # the fade, then QUIET_S of silence
	var at := crickets.get_playback_position()
	t.check("a loop silent for a while pauses rather than stops", crickets.stream_paused and not crickets.playing
			and crickets.process_mode == Node.PROCESS_MODE_DISABLED and not mix._hush.has("crickets"))
	mix.sunlight(23.2)
	t.check("and goes on from where it paused", crickets.playing and absf(crickets.get_playback_position() - at) < 0.3)
	mix._near.clear()
	var edge: Vector2 = mix.PANE
	var steps_in: Array = [mix._within("pane test", edge.y - 0.1, edge), mix._within("pane test", edge.x - 0.1, edge),
			mix._within("pane test", edge.y - 0.1, edge), mix._within("pane test", edge.y + 0.1, edge)]
	t.check("a window's taps start inside the near distance and stop only past the far one", steps_in == [false, true, true, false])
	mix._near.clear()
	mix.sunlight(app.house.solar_hour)


func _ears(t: Node, camera: Camera3D, eye: Vector3) -> void:
	camera.global_position = eye
	await t._frames(32)


func _walls(t: Node, camera: Camera3D) -> void:
	var walls: SoundWalls = t.app.house.walls
	var bed: AudioStreamPlayer = t.app.weather.sound.players.rain_open
	var door: Door = t._holdable("front door", "front-hall")
	var angle := door.angle()
	door.set_angle(0.0)
	await _ears(t, camera, Vector3(5.6, 1.55, 4.8))
	var shut := walls._bus_db(AudioServer.get_bus_index(bed.bus))
	door.set_angle(1.2)
	await t._frames(40)
	var open := walls._bus_db(AudioServer.get_bus_index(bed.bus))
	t.check("opening the front door brightens the same rain recording (%.1f to %.1f dB)" % [shut, open], open > shut + 6.0)
	door.set_angle(angle)
	await _ears(t, camera, Vector3(8.2, 4.1, -3.9))
	var upstairs := walls._bus_db(AudioServer.get_bus_index(bed.bus))
	await _ears(t, camera, Vector3(4, -1.24, -2.3))
	var cellar := walls._bus_db(AudioServer.get_bus_index(bed.bus))
	t.check("rain through upstairs glass is softer than outside, the cellar quieter still (%.1f, %.1f dB)" % [upstairs, cellar],
			upstairs < -6.0 and cellar < upstairs - 4.0)


func _canopy(t: Node, camera: Camera3D) -> void:
	var weather: Node = t.app.weather
	var umbrella: Node = weather.cover.umbrella
	t.check("the umbrella is connected to the rain", umbrella != null)
	if not umbrella:
		return
	var body: RigidBody3D = umbrella.carried.body
	var home := body.global_transform
	body.global_transform = Transform3D(Basis(Vector3.BACK, 0.18), Vector3(4.4, 1.25, 10.2))
	umbrella._set_cover(true)
	umbrella._dome.scale = Vector3.ONE
	var rim: Transform3D = umbrella.canopy()
	await _ears(t, camera, rim.origin - Vector3.UP * 0.36)
	var levels: Dictionary = weather.sound.levels
	var sheltered: float = levels.rain_open
	var canopy: float = levels.rain_nylon
	t.check("the tilted umbrella shields the listener and an object, with nylon above", not weather.exposed(camera.position)
			and not weather.exposed(rim.origin - weather.cover.upstream * 1.0) and weather.sound.players.rain_nylon.playing
			and weather.sound.players.rain_nylon.global_position.distance_to(rim.origin) < 0.01)
	await _ears(t, camera, camera.position + Vector3.RIGHT * 0.98)
	t.check("leaning out restores open rain but you still hear the umbrella beside you", weather.exposed(camera.position)
			and levels.rain_open > sheltered * 2.5 and levels.rain_nylon < canopy * 0.5 and levels.rain_nylon > 0.0)
	await _on_the_rim(t, camera, umbrella, rim)
	umbrella.tidy()
	body.global_transform = home
	await t._frames(12)
	var mix: Node = weather.sound
	t.check("folding stops cloth hits and restores the normal outdoor path",
			mix.players.rain_open.bus == t.app.house.walls.yard_bus and mix.canopy.pan.pan == 0.0
			and not mix.canopy.voices[0].playing and not mix.canopy.voices[1].playing)


func _on_the_rim(t: Node, camera: Camera3D, umbrella: Node, rim: Transform3D) -> void:
	var weather: Node = t.app.weather
	var cloth = weather.sound.canopy
	var taps := Sounds.takes("nylon_tap")
	t.check("eight recorded taps are ready in memory", taps.size() == 8 and taps.all(
			func(clip): return clip is AudioStreamWAV and clip.format == AudioStreamWAV.FORMAT_16_BITS and not clip.stereo))
	t.check("two reusable voices follow the umbrella", cloth.voices.size() == 2)
	if taps.is_empty() or cloth.voices.size() != 2:
		return
	var sound: AudioStreamPlayer = weather.sound.players.rain_open
	var outlet := AudioServer.get_bus_index(sound.bus)
	t.check("the edge affects the open rain before the yard's walls",
			sound.bus == cloth.BUS and AudioServer.get_bus_send(outlet) == t.app.house.walls.yard_bus)

	# Put the centre of the head exactly on the edge, even in a gust.
	var edge: Vector3 = rim.origin + rim.basis.x * umbrella.radius()
	camera.position = edge - weather.cover.upstream * 0.34
	await t._frames(15)
	var first: float = cloth.pan.pan
	camera.rotation.y = PI
	camera.position = edge - weather.cover.upstream * 0.34
	await t._frames(15)
	t.check("turning in place at the edge changes the open ear", first > 0.24 and cloth.pan.pan < -0.24)
	camera.rotation.y = 0
	await _ears(t, camera, rim.origin - Vector3.UP * 0.34)
	t.check("both ears are under fabric again", absf(cloth.pan.pan) < 0.01)
	# Move the prop during a tap. Its position relative to the rib must stay put.
	cloth._next = 0.13
	var voice: AudioStreamPlayer3D = cloth.voices[cloth._voice]
	cloth._strike(0.5)
	var point := rim.affine_inverse() * voice.global_position
	var take := voice.stream
	var body: RigidBody3D = umbrella.carried.body
	body.global_position += Vector3.RIGHT * 0.16
	body.global_basis = Basis(Vector3.BACK, -0.24)
	await t._frames(2)
	var moved: Transform3D = umbrella.canopy()
	t.check("a hit on the nylon follows the moving panel", point.y > 0 and point.y < umbrella.DROP
			and Vector2(point.x, point.z).length() < umbrella.RADIUS and take in taps
			and voice.global_position.distance_to(moved * point) < 0.006 and voice.bus == &"Walls front-porch")
	var next: AudioStreamPlayer3D = cloth.voices[cloth._voice]
	cloth._strike(0.5)
	t.check("adjacent hits use different recordings", next.stream in taps and next.stream != take)
	body.global_transform = Transform3D(Basis.IDENTITY, Vector3(5.6, 1.1, 6.26))
	await _ears(t, camera, umbrella.canopy().origin - Vector3.UP * 0.36)
	t.check("under the porch the canopy falls quiet", cloth.wet == 0.0 and weather.sound.levels.rain_nylon == 0.0)
	body.global_position.z = 7.65
	await _ears(t, camera, umbrella.canopy().origin - Vector3.UP * 0.36)
	t.check("only the part beyond the eave catches rain", cloth.wet > 0.0 and cloth.wet < 1.0)
	weather.configure("storm", "summer")
	await t._frames(10)
	t.check("storm rain passes the same rim while thunder stays outside",
			weather.sound.players.rain_storm.bus == cloth.BUS and weather.sound.thunder.bus == t.app.house.walls.yard_bus)
	weather.configure("clear", "summer")
	t.check("clearing the weather silences the taps even with the canopy open",
			cloth.wet == 0.0 and cloth.pan.pan == 0.0 and not cloth.voices[0].playing and not cloth.voices[1].playing)
	weather.configure("rain", "summer")
	await t._frames(10)


func _garden_walk(t: Node, camera: Camera3D) -> void:
	var view: RoomView = t.app.house.view
	var walls: SoundWalls = t.app.house.walls
	var weather: Node = t.app.weather
	var home := camera.transform
	weather.configure("clear", "autumn")
	var wind: AudioStreamPlayer = weather.sound.players.wind_leaves
	await _ears(t, camera, Vector3(-1.5, 1.3, 8.0))
	var bus := wind.bus
	var voice := wind.get_stream_playback()
	var continuous := wind.playing
	for way in [-1.0, 1.0]:
		var destination := "back-yard" if way < 0 else "front-porch"
		for z in [8.0, 3.0, -2.0, -4.5, -4.86, -5.1, -5.34, -6.9]:
			var at := Vector3(-1.5, 1.3, z if way < 0 else 1.1 - z)
			camera.look_at_from_position(at, at + Vector3.BACK * way)
			await t._frames(2)
			view.settle()
			t.check("the side path already shows %s from %.2f" % [destination, at.z],
					view.drawn.has("room " + destination) and view.drawn.size() < view.rooms.size())
			continuous = continuous and wind.playing and not wind.stream_paused and wind.bus == bus \
					and wind.get_stream_playback() == voice and absf(walls._bus_db(AudioServer.get_bus_index(bus))) < 0.1
		t.check("the listener reaches " + destination, walls._ears == [destination] and walls.audible_yard == destination)
		var other := "front-porch" if way < 0 else "back-yard"
		t.check("distant point sounds still travel round the house", walls._target[walls._number[other]].x > 0.0)
	t.check("the same autumn recording stays at outdoor level in both directions", continuous)
	camera.transform = home
	await t._frames(24)
