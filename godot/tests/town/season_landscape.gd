extends Node
## Run in the built town. Pass --landscape-views with a private directory
## to inspect an ordinary street and the far park from the same viewpoints.

var _checks := 0
var _errors := 0


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		push_error("LANDSCAPE " + what)


func run(town: Node) -> void:
	for i in 4:
		await get_tree().process_frame
	var scene: Node3D = town.landscape
	var street := town.get_node("Roads/Street surface") as MeshInstance3D
	var paths := town.get_node("Roads/Walking paths") as MeshInstance3D
	var signs := town.get_node("Roads/Street signs") as MeshInstance3D
	_check(street.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and paths.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "street and sidewalk receive shadows only")
	_check(signs.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "street signs still cast shadows")
	var distant := town.get_node("Parks/Foundry Park") as MeshInstance3D
	var house := town.shells.get_node("Buildings D2") as MeshInstance3D
	_check(paths.get_active_material(0) == scene.outdoors, "lawns and sidewalks use outdoor paint")
	_check(distant.get_active_material(0) == scene.outdoors, "park across town uses the same paint")
	_check(street.get_active_material(0) == scene.asphalt, "street uses the shared weather")
	_check(house.get_active_material(0) == scene.roofs, "buildings use the roof mask")
	_check(not scene.is_processing() and not scene.understory.is_processing(), "no landscape tick")
	var lamps := scene.asphalt.get_shader_parameter("lamps") as Texture2D
	_check(lamps != null and lamps == scene.outdoors.get_shader_parameter("lamps"), "road and walks share the lamp map")
	if lamps:
		var field := lamps.get_image()
		var transform: Vector4 = scene.asphalt.get_shader_parameter("lamp_uv")
		var missed := 0
		for at: Vector3 in town.streets.lamp_globes:
			var pair := field.get_pixel(floori(at.x - transform.x), floori(at.z - transform.y))
			var high: bool = at.y - town.terrain.height(at.x, at.z) > 3.4
			if (pair.r if high else pair.g) < .9:
				missed += 1
		_check(town.streets.lamp_globes.size() == town.streets.lamp_mounts.size() and missed == 0, "light under each placed globe")
		for night in [true, false]:
			town._daylight(23.0 if night else 13.0)
			_check(scene.outdoors.get_shader_parameter("lamplight") == float(night) and scene.asphalt.get_shader_parameter("lamplight") == float(night), "lamp pools follow the street lights")
		town._daylight(town.house.solar_hour)
	var axes: PackedVector2Array = scene.asphalt.get_shader_parameter("streets")
	for i in town.roads.xs.size():
		_check(is_equal_approx(axes[i].x, town.roads.xs[i]), "north-south lanes")
	for i in town.roads.zs.size():
		_check(is_equal_approx(axes[i].y, town.roads.zs[i]), "east-west lanes")
	var maple: Node3D = scene.understory.leaves
	var bulbs: Node3D = scene.understory.flowers
	var count := 0
	for patch: MultiMeshInstance3D in maple.get_children():
		count += patch.multimesh.instance_count
		_check(patch.visibility_range_end > 0., "distant leaf litter is culled")
		_check(patch.material_override == scene.understory.paint, "all patches share one paint")
	_check(count > 100 and maple.get_child_count() > 12, "trees distributed across the map")
	_check(maple.get_child_count() == bulbs.get_child_count(), "spring and autumn use the same trunks")
	print("LANDSCAPE ", count, " planted patches in ", maple.get_child_count(), " cells")
	var old_season: String = town.weather.season
	var old_mode: String = town.weather.mode
	var previous := 0.
	for mode: String in ["flurries", "snow", "blizzard", "snowed_in"]:
		town.weather.configure(mode, "winter")
		var cover: float = scene.asphalt.get_shader_parameter("snow")
		_check(cover > previous, "deeper street snow in " + mode)
		_check(scene.outdoors.get_shader_parameter("snow") == cover, "snow on park and lawns")
		_check(scene.roofs.get_shader_parameter("snow") == cover, "snow on roof and chimney")
		_check(not maple.visible and not bulbs.visible, "no falling leaves or new blooms in winter")
		previous = cover
	if Settings.pc_detail:
		for thing: String in ["front-porch/roof", "front-porch/porch roof", "back-yard/house back roof", "front-porch/homers car",
				"front-porch/homers car/moving car hood", "front-porch/homers car/moving car trunk",
				"garage/marges car", "garage/marges car/moving car hood", "garage/marges car/moving car liftgate",
				"back-yard/treehouse deck", "garage/garage door opener/moving garage door section 1"]:
			var film: ShaderMaterial = town.house.get_node(thing).material_overlay
			_check(film != null and film.get_shader_parameter("snow") == previous, "snow on 742's " + thing)
		# By distance alone it would change with the view which of them lies on top: the snow or the window that carries it.
		for title: String in ["front-porch/homers car", "garage/marges car", "garage/marges car/moving car liftgate"]:
			var car: MeshInstance3D = town.house.get_node(title)
			for pane: int in car.get_meta("glass_surfaces"):
				var glass := car.get_active_material(pane)
				var over := glass.next_pass as ShaderMaterial
				var under := over.next_pass as ShaderMaterial if over else null
				_check(over and over.render_priority > glass.render_priority and over.get_shader_parameter("snow") == previous,
						"the snow on a window lies on the glass: " + title)
				_check(under and under.render_priority < glass.render_priority and under.get_shader_parameter("snow") == previous
						and "cull_front" in under.shader.code, "and from inside it is seen through the glass: " + title)
				_check(car.material_overlay.render_priority < glass.render_priority, "the snow on its paint lies behind its windows: " + title)
		if Stuff.on():
			for car in town.family:
				for panel: MeshInstance3D in car._one.wash._coats:
					if panel in scene._coated:
						var film: ShaderMaterial = scene._coated[panel]
						var closed: Transform3D = film.get_shader_parameter("closed_pose")
						_check(film.get_shader_parameter("glass_kind") == int(Stuff.kind("glass")), "skip glass when coating " + panel.name)
						_check(closed.is_equal_approx(car._one.wash._coats[panel].rest), "snow and wash share coordinates on " + panel.name)
	town.weather.configure("clear", "autumn")
	_check(maple.visible and not bulbs.visible, "autumn litter on dry ground")
	town.weather.configure("clear", "spring")
	_check(not maple.visible and bulbs.visible, "spring flowers with unchanged forecast")
	town.weather.configure("storm", "spring")
	await get_tree().process_frame
	_check(scene.asphalt.get_shader_parameter("rain") == 1., "wet asphalt")
	_check(scene.outdoors.get_shader_parameter("snow") == 0., "thaw across town")
	_check(scene.outdoors.get_shader_parameter("wind") == town.weather.wind, "branches follow storm")
	if Settings.pc_detail:      # their own paint shows the rain. The film for the roofs of houses lay on a wing as a pale sheet
		for thing: GeometryInstance3D in [town.house.get_node("front-porch/homers car"), town.house.get_node("garage/marges car"),
				town.car.find_child("Coachwork", true, false)]:
			_check(thing.material_overlay == null, "no film of rain on " + thing.name)
			_check(range(thing.mesh.get_surface_count()).all(func(i: int) -> bool: return thing.get_active_material(i).next_pass == null),
					"and no snow left on its windows")
		_check(town.house.get_node("front-porch/roof").material_overlay != null, "but on the roof of 742")
	town.weather.configure("clear", "summer")
	_check(scene.outdoors.get_shader_parameter("wind") == Vector2.ZERO, "wind stops")
	_check(scene.asphalt.get_shader_parameter("rain") == 0., "no rain rings")
	_check(not maple.visible and not bulbs.visible, "summer reset")
	_check(street.get_active_material(0) == scene.asphalt, "street retained its material")
	var args := OS.get_cmdline_user_args()
	if "--landscape-views" in args:
		await _views(town, args[args.find("--landscape-views") + 1])
	town.weather.configure(old_mode, old_season)
	print("LANDSCAPE CHECKS ", _checks, " failures ", _errors)
	if _errors:
		get_tree().quit(1)


func _views(town: Node, folder: String) -> void:
	var camera := Camera3D.new()
	camera.far = 1700.
	camera.fov = 61.
	add_child(camera)
	camera.make_current()
	town.travel._hud.hide()
	town.house.set_time_of_day("day")
	for shot: Array in [
			["park", Vector3(264, 1.35, 190), Vector3(228, 2., 195)],
			["verge", Vector3(232., .68, 197.7), Vector3(231., -.14, 196.)],
			["street", Vector3(136., 1.4, -70.), Vector3(91., 2.8, -74.)],
			["blocks", Vector3(-79., 24., 84.), Vector3(-50., 1., 67.)],
			["home", Vector3(18., 4., 22.), Vector3(2., 2., 3.)]]:
		var eye: Vector3 = shot[1]
		camera.look_at_from_position(eye, shot[2])
		# Keep the body near the low lens for culling and snow, hands out of frame.
		town.player.spawn(Vector3(eye.x, town.roads.floor, eye.z), camera.rotation.y + PI)
		town.house.view.look(camera)
		town.house.view.settle()
		for state: Array in [["summer", "clear"], ["spring", "clear"], ["autumn", "clear"],
				["winter", "snow"], ["winter", "blizzard"]]:
			town.weather.configure(state[1], state[0])
			for i in 5:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var suffix := "%s-%s-%s.png" % [shot[0], state[0], state[1]]
			_check(get_viewport().get_texture().get_image().save_png(folder.path_join(suffix)) == OK, suffix)
