# Capture a local PC inspection pass. All paths arrive on the command line.
extends Node

func run(app: Node) -> void:
	var args := OS.get_cmdline_user_args()
	if "--views" not in args:
		return
	var folder := args[args.find("--views")+1]
	var book: Array = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("views.json")))
	var camera := Camera3D.new()
	camera.far = 1700
	camera.near = .05
	camera.fov = 65
	add_child(camera)
	camera.make_current()
	app.travel._hud.hide()
	var t := Time.get_ticks_msec()
	var frame_index := 0
	for shot: Dictionary in book:
		# Optional key names mapped to capture frames for a repeatable moving drawer check.
		var presses: Dictionary = shot.get("keys", {})
		var till = app.get_node_or_null("Groceries/Register")
		if shot.has("preset"):
			app.seasons.choose(shot.preset)
		else:
			app.seasons.choose("clear")
			app.house.set_time_of_day(shot.get("time","day"))
			app.weather.configure(shot.get("weather","clear"),shot.get("season","summer"))
		# Heights count from the street outside 742. "land" counts them from the ground under each point.
		var eye := _v(shot.eye)
		var look := _v(shot.look)
		var land: float = app.terrain.height(eye.x, eye.z)
		if shot.get("land", false):
			eye.y += land
			look.y += app.terrain.height(look.x, look.z)
		# A low inspection lens is independent of the player's standing eye
		# height. Keep the actual body on the street for culling and weather.
		app.player.spawn(Vector3(eye.x, shot.get("floor", app.roads.floor + land), eye.z), 0.0)
		camera.position = eye
		camera.look_at(look)
		camera.fov = float(shot.get("fov",65))
		app.house.view.look(camera)
		app.house.view.settle()
		for frame in int(shot.get("frames",12)):
			await get_tree().process_frame
		if shot.has("strike"):
			# Lightning ahead of the lens, this many seconds old.
			app.weather.strike(1500.0)
			app.weather._bearing = Vector2(look.x - eye.x, look.z - eye.z).normalized()
			for sky in app.house.sky_materials:
				sky.set_shader_parameter("strike_dir", app.weather._bearing)
			await get_tree().create_timer(shot.strike).timeout
		await RenderingServer.frame_post_draw
		if shot.has("weather"):
			var site: int = app.nearest_site(eye)
			print("CHANNEL ", app.lots[site].id, " L/s ", app.grid.litres_per_second(site),
					" shown ", app.channels._last[site], " head ", app.head.global_position)
		var count := int(shot.get("benchmark", 0))
		if count > 0:
			await _bench(shot.name, count)
		if shot.has("end_eye"):
			# Dolly passes use real geometry, weather and proximity sensors.
			# Set --fixed-fps to the intended capture rate.
			var length := int(shot.duration)
			var first := frame_index
			for step in length:
				if not presses.is_empty() and presses.has(str(step)):
					var k := str(presses[str(step)])
					if till and k in till.KEYS:
						till._keys[till.KEYS.find(k)].press()
					else:
						push_error("Unknown checkout key " + k)
						get_tree().quit(1)
						return
				var u := (step + .5) / length
				var blend := lerpf(u, smoothstep(0, 1, u), .32)
				var at := eye.lerp(_v(shot.end_eye), blend)
				camera.position = at
				camera.look_at(_v(shot.look).lerp(_v(shot.end_look), blend))
				app.player.spawn(Vector3(at.x, app.roads.floor + app.terrain.ground(at.x, at.z), at.z), camera.rotation.y)
				app.house.view.look(camera)
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var path := folder.path_join("view-%05d.jpg" % frame_index)
				if get_viewport().get_texture().get_image().save_jpg(path, .965) != OK:
					push_error("Could not save local inspection frame")
					get_tree().quit(1)
					return
				frame_index += 1
			print("DOLLY ", shot.name, " from ", first, " to ", frame_index - 1)
			continue
		var img := get_viewport().get_texture().get_image()
		var status := img.save_png(folder.path_join(shot.name+".png"))
		print("VIEW ",shot.name, " saved=",status," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				" size=", img.get_size(),
				" elapsed=",Time.get_ticks_msec()-t)


# Only time engine draw intervals between warm-up and readback. This is a
# desktop regression indicator. Stereo timing needs the headset compositor.
func _bench(place: String, count: int) -> void:
	var times := PackedFloat64Array()
	times.resize(count)
	var over_72 := 0
	var over_90 := 0
	var previous := Time.get_ticks_usec()
	for i in count:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var ms := float(now - previous) / 1000.0
		previous = now
		times[i] = ms
		over_72 += int(ms > 1000.0/72)
		over_90 += int(ms > 1000.0/90)
	times.sort()
	print("BENCH %s n=%d p50=%.3f p95=%.3f p99=%.3f worst=%.3f over90=%d over72=%d" % [
			place,count,times[ceili(.5*count)-1],times[ceili(.95*count)-1],
			times[ceili(.99*count)-1],times[-1],over_90,over_72])


func _v(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])
