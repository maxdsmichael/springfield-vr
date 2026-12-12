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
	app.settings.reset("weather")
	app._apply_settings()
	t.check("clear starts without a weather tick or drops", not weather.is_processing() and not weather.fall.visible)
	app.panel.changed.emit("weather", 1)
	t.check("Cloudy draws overcast without precipitation", weather.mode == "cloudy" and house.overcast > 0.5 and not weather.fall.visible)
	app.panel.changed.emit("weather", 1)
	app.settings.save()
	t.check("Rain applies through the menu and reloads from disk", weather.mode == "rain" and Settings.new().value("weather") == "rain")
	await t._frames(22)
	t.check("the yard has visible rain and a playing outdoor recording", weather.fall.visible and weather.fall.drops.multimesh.visible_instance_count > 0
			and mix.players.rain_open.playing and mix.players.rain_open.bus == &"Walls front-porch")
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
	await _ears(t, camera, Vector3(6.4, 1.4, -3.97))
	var window: AudioStreamPlayer3D = mix.players.rain_glass
	t.check("the kitchen taps come from the inside face of the sink window", window.playing and window.bus == &"Walls kitchen"
			and window.global_position.distance_to(Vector3(6.385, 1.55, -4.55)) < 0.1)
	await _ears(t, camera, Vector3(13.34, 1.2, -5.67))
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
	weather.strike(1550.0)
	weather.configure("clear", "summer")
	t.check("leaving a storm cancels pending thunder and the rain tick", weather._thunder_in < 0.0 and not mix.thunder.playing
			and not weather.fall.visible and not weather.is_processing())
	await t._frames(300)
	t.check("after runoff and fades settle no weather step is running", not weather.runoff.is_physics_processing() and not mix.is_processing())
	await _snow(t)
	app.settings.chosen = saved
	app.settings.save()
	app._apply_settings()
	camera.queue_free()
	app.head.make_current()


func _sky(t: Node, house: House) -> void:
	var skies := house.sky_materials
	t.check("the house has skies for windows and the yards", skies.size() > 2)
	if skies.is_empty():
		return
	house.set_moon_date({"year": 1970, "month": 1, "day": 1})
	var slim: float = skies[0].get_shader_parameter("moon_phase")
	house.set_moon_date({"year": 1970, "month": 1, "day": 16})
	house.set_time_of_day("night")
	var match_all := slim < 0.0
	for sky in skies:
		match_all = match_all and sky.get_shader_parameter("moon_phase") > 1.0 and is_equal_approx(sky.get_shader_parameter("hour"), 23.2)
	t.check("the window cards and domes share the lunar phase and the hour", match_all)
	house.set_moon_date(Time.get_date_dict_from_system())


func _snow(t: Node) -> void:
	var app: Node = t.app
	var weather: Node = app.weather
	app.settings.reset("season")
	app.settings.reset("weather")
	app.panel.changed.emit("season", 1)
	app.panel.changed.emit("weather", -1)
	t.check("outside winter the arrow skips Snow", weather.mode == "storm")
	app.panel.changed.emit("season", 1)
	app.panel.changed.emit("season", 1)
	app.panel.changed.emit("weather", 1)
	app.settings.save()
	var reloaded := Settings.new()
	t.check("Snow reopens with Winter selected", reloaded.season() == "winter" and reloaded.value("weather") == "snow")
	await t._frames(30)
	t.check("winter flakes drift outside, with wind and dry glass", weather.mode == "snow" and weather.fall.visible
			and weather.fall.drops.multimesh.visible_instance_count == weather.fall.FLAKES and weather.fall._lawns[0].visible
			and weather.exposed(Vector3(4, 1.4, 10)) and not weather.exposed(Vector3(6, 1.4, -3.6))
			and not weather.fall.panes[0].visible and weather.sound.players.wind_winter.playing and weather._rate() == 0.0)
	app.panel.changed.emit("season", 1)
	t.check("leaving winter clears the snow and updates the menu", weather.mode == "clear" and app.settings.value("weather") == "clear"
			and not weather.fall.visible and not weather.is_processing())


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
