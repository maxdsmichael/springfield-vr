# After building the yards, run with a desktop renderer and a 1440 by 1100 window.
# godot --xr-mode off --resolution 1440x1100 --path godot -- --run-shot-script res://tests/paving_probe.gd
# Look along each boundary with the two eyes on opposite sides of it. Headless
# geometry checks miss a line quad that folds over itself behind the camera.
extends Node


func run(app: Node) -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	app.house.set_time_of_day("day")
	app.weather.configure("clear", "summer")
	app.house.show_ink(0.0035, 2.0)
	await get_tree().create_timer(0.6).timeout
	var passed := true
	for edge in [
		["sidewalk", Vector3(7, 1.29, 11.68), Vector3.RIGHT],
		["kerb", Vector3(7, 1.29, 13.33), Vector3.LEFT],
		["walk", Vector3(5.04, 1.29, 9.8), Vector3.BACK],
		["side path", Vector3(-1.05, 1.29, 1.3), Vector3.FORWARD],
	]:
		var widths := PackedFloat32Array()
		var along: Vector3 = edge[2]
		for side in [-0.032, 0.032]:
			var eye: Vector3 = edge[1] + along.cross(Vector3.UP) * side
			camera.look_at_from_position(eye, eye + along * 2.2 - Vector3.UP * 1.61)
			await get_tree().process_frame
			app.house.view.settle()
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			widths.append(_width(camera.get_viewport().get_texture().get_image()))
		print("PAVING %s at 64 mm, left %.2f px, right %.2f px" % [edge[0], widths[0], widths[1]])
		if widths[0] < 1.0 or widths[0] > 3.0 or absf(widths[1] - widths[0]) > 0.5:
			passed = false
	if not passed:
		push_error("PAVING missing, thick or uneven outlines")
		get_tree().quit(1)
		await get_tree().process_frame
	else:
		print("PAVING ok")


# Daylight grass and concrete are bright green in this channel. Count the
# darker ink across a clear section, averaging rows to allow for antialiasing.
func _width(frame: Image) -> float:
	var total := 0
	var middle := frame.get_width() >> 1
	var radius := roundi(frame.get_height() * 0.029)
	var start := roundi(frame.get_height() * 0.64)
	var stop := roundi(frame.get_height() * 0.9)
	for y in range(start, stop):
		for x in range(middle - radius, middle + radius):
			if frame.get_pixel(x, y).g < 0.4:
				total += 1
	return float(total) / (stop - start)
