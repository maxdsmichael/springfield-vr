# Capture exactly the same location tour as desktop F9. Frames stay outside the project.
extends Node


func run(app: Node) -> void:
	var args := OS.get_cmdline_user_args()
	var dir := args[args.find("--views")+1]
	var recipe: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("frames.json")))
	var pilot: Node = app.get_node("Opening")
	var old_camera := get_viewport().get_camera_3d()
	var old_feet: Vector3 = app.player.body.global_position
	# A preset from the season picker films the same shots in that weather.
	var preset: String = recipe.get("preset","")
	if preset:
		app.seasons.choose(preset)
	else:
		app.house.set_time_of_day("day")
		app.weather.configure("clear","summer")
	for i in 20:
		await get_tree().process_frame
	pilot.begin(true)
	if not pilot.active or pilot.camera != get_viewport().get_camera_3d():
		push_error("The desktop tour did not start")
		get_tree().quit(1)
		return
	if preset:
		app.seasons.begin_film(false)
	var frames: Array = recipe.get("frames",[])
	if frames.is_empty():
		frames = range(pilot.FRAMES)
	for index in frames:
		var f := int(index)
		pilot.pose(float(f))
		if preset:
			app.squalls.film_frame(f / pilot.RATE)
		if pilot.CUTS.has(f):
			print("CUT ", f, " ", pilot.camera.global_position)
		for j in int(recipe.get("hold",1)):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		if shot.save_jpg(dir.path_join("view-%05d.jpg"%f),.974) != OK:
			push_error("Failed to save review frame")
			get_tree().quit(1)
			return
	if preset:
		app.seasons.end_film()
	pilot.finish()
	await get_tree().process_frame
	if old_camera != get_viewport().get_camera_3d() or not app.player.body.global_position.is_equal_approx(old_feet):
		push_error("Tour did not hand control back in place")
		get_tree().quit(1)
		return
	print("TOUR PASS ",frames.size()," frames, camera restored")
