# Capture a local PC inspection pass. All paths arrive on the command line.
extends Node

func run(app: Node) -> void:
	var args := OS.get_cmdline_user_args()
	if "--frame-check" in args:
		await _frame_check(app)
		return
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
func _bench(place: String, count: int, measure := false) -> void:
	var times := PackedFloat64Array()
	times.resize(count)
	var rid := get_viewport().get_viewport_rid()
	var gpu := PackedFloat64Array()
	var draws := PackedInt32Array()
	var prims := PackedInt32Array()
	if measure:
		gpu.resize(count)
		draws.resize(count)
		prims.resize(count)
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
		if measure:
			gpu[i] = RenderingServer.viewport_get_measured_render_time_gpu(rid)
			draws[i] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			prims[i] = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	times.sort()
	print("BENCH %s n=%d p50=%.3f p95=%.3f p99=%.3f worst=%.3f over90=%d over72=%d" % [
			place,count,times[ceili(.5*count)-1],times[ceili(.95*count)-1],
			times[ceili(.99*count)-1],times[-1],over_90,over_72])
	if measure:
		gpu.sort()
		draws.sort()
		prims.sort()
		var mid := ceili(.5 * count) - 1
		var high := ceili(.95 * count) - 1
		print("SAMPLE %s draws=%d prim=%d median=%.3f p95=%.3f gpu=%.3f gpu95=%.3f" % [
				place, draws[mid], prims[mid], times[mid], times[high], gpu[mid], gpu[high]])


# A fixed desktop workload for comparing two builds. Keep the offscreen
# target independent of the monitor. A single wide camera cannot time XR.
func _frame_check(app: Node) -> void:
	var root := get_tree().root
	if root.use_xr or not Settings.pc_detail or RenderingServer.get_current_rendering_method() != "forward_plus" \
			or RenderingServer.get_rendering_device() == null:
		push_error("The frame check needs a desktop window with PC detail and Forward+.")
		get_tree().quit(1)
		return
	Engine.max_physics_steps_per_frame = 4
	Engine.physics_ticks_per_second = 180
	root.msaa_3d = Viewport.MSAA_2X
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size = Vector2i(4032, 2112)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	app.travel._hud.hide()
	app.player.body.enabled = false
	var camera := Camera3D.new()
	camera.far = 1700.0
	camera.near = .05
	camera.fov = 96.0
	add_child(camera)
	camera.make_current()
	await get_tree().process_frame
	print("MONO frame check ", root.get_texture().get_size(), " scale=", root.scaling_3d_scale,
			" MSAA=2 physics=", Engine.physics_ticks_per_second)
	for shot: Array in CHECKS:
		var eye: Vector3 = shot[1]
		app.player.spawn(eye - Vector3.UP * 1.6, 0.0)
		camera.global_position = eye
		camera.look_at(shot[2])
		app._env.background_color = app.house.set_time_of_day(shot[3], true)
		app.weather.configure(shot[4], "summer")
		app.house.view.look(camera)
		app.house.view.settle()
		for frame in 36:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		await _bench(shot[0], 160, true)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), false)


# Name, eye, aim, time and weather. Keep both dry and wet views of the
# same streets to expose weather cost separately from a change of scene.
const CHECKS := [
	["lawn", Vector3(5.55, 1.32, 11.8), Vector3(5.8, 2.45, 3), "day", "clear"],
	["late", Vector3(5.55, 1.32, 11.8), Vector3(5.8, 2.45, 3), "twilight", "clear"],
	["tv", Vector3(1.15, 1.45, -3.3), Vector3(3.85, .83, -1.44), "day", "clear"],
	["kitchen", Vector3(8.54, 1.6, -.75), Vector3(5.94, 1.1, -4.6), "day", "clear"],
	["kitchennight", Vector3(8.54, 1.6, -.75), Vector3(5.94, 1.1, -4.6), "night", "rain"],
	["tree", Vector3(8.35, 3.68, -15.35), Vector3(7.65, 2.35, -4.2), "night", "rain"],
	["patio", Vector3(7.25, 1.45, -10), Vector3(7.3, 2.25, -3.4), "twilight", "rain"],
	["walking", Vector3(5.55, 1.32, 11.8), Vector3(5.8, 1.45, 3), "day", "rain"],
	["hall", Vector3(5.6, 1.6, 4.8), Vector3(5.4, 1.6, 0), "day", "rain"],
	["sky", Vector3(5.55, 1.32, 11.8), Vector3(-2, 4, 18), "twilight", "clear"],
	["town", Vector3(6, 1.32, 15), Vector3(42, 3, 18), "day", "clear"],
	["square", Vector3(-55, 1.3, 82.4), Vector3(-48, 3, 76), "twilight", "clear"],
	["storm", Vector3(6, 1.32, 15), Vector3(42, 3, 18), "day", "hurricane"],
	["nightstreet", Vector3(136, 1.4, -70), Vector3(91, 1.6, -74), "night", "rain"],
	["duskwalk", Vector3(136, 1.4, -70), Vector3(91, 1.6, -74), "twilight", "storm"],
	["wetporch", Vector3(5.45, .94, 10.45), Vector3(5.13, .32, 5.8), "night", "rain"],
	["wetpatio", Vector3(4.6, 1.2, -8), Vector3(5.75, .22, -4), "night", "rain"],
	["cafe", Vector3(7.86, 1.48, -1.77), Vector3(5.94, .92, -3.9), "night", "rain"],
	["school", Vector3(-128, 1.26, 3.4), Vector3(-128, 1.15, -9), "day", "clear"],
	["playground", Vector3(-128, 1.26, -24), Vector3(-125, 1.8, -8), "day", "rain"],
	["commons", Vector3(-101, 1.86, -10.5), Vector3(-109, .95, -10.9), "day", "clear"],
]


func _v(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])
