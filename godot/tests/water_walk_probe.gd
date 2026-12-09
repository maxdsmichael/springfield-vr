# Compare the same sink view on two builds. Match the draw count and reflected frames before comparing timings.
# Run with -- --run-shot-script res://tests/water_walk_probe.gd
extends Node


func run(app: Node) -> void:
	var tap: Node
	var mirror: Node
	for behaviour: Node in app.house.behaviours:
		if str(behaviour.get_meta("room").name) == "half-bath":
			if behaviour.has_method("_set_flow"):
				tap = behaviour
			if behaviour.has_method("reflection_transform"):
				mirror = behaviour
	if tap == null or mirror == null:
		push_error("The water probe needs the half bath.")
		return
	mirror._update_mirror_plane()
	var normal: Vector3 = mirror._mirror_normal
	var eye: Vector3 = mirror._mirror_origin + normal * 0.75
	var floor_y: float = app.house.view.rooms["half-bath"].position.y
	app.player.spawn(Vector3(eye.x, floor_y, eye.z), atan2(normal.x, normal.z))
	if not get_viewport().use_xr:
		app.head.position.y = eye.y - floor_y
	for opening in ["off", "cold", "hot", "off"]:
		for k: Knob in tap.handles:
			k.turn_to(k.high if opening != "off" and opening in String(k.part.name).to_lower() else 0.0)
		tap._set_flow()
		for i in 24:
			await get_tree().process_frame
		var times: Array[float] = []
		var reflected := 0
		var draw := 0.0
		var before := Time.get_ticks_usec()
		for i in 120:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			times.append((now - before) / 1000.0)
			before = now
			if mirror.active_reflection:
				reflected += 1
			draw += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		times.sort()
		# Sample the stream callback outside the frame-timing window, in the physics space.
		var cpu: Array[int] = []
		for i in 32:
			await get_tree().physics_frame
			var tick := Time.get_ticks_usec()
			tap.water._physics_process(1.0 / 90.0)
			cpu.append(Time.get_ticks_usec() - tick)
		cpu.sort()
		print("WATERPROBE %s flow=%.2f mirror=%d/120 steam=%.2f frame median/p95=%.2f/%.2f ms draws=%.0f stream median/p95=%d/%d us" % [opening, tap.water.flow, reflected, mirror.steam_level, times[60], times[114], draw / 120, cpu[16], cpu[30]])
	print("WATERPROBE complete")
