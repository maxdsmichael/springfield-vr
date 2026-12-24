extends Node
## Exercise the actual desktop and panel buttons, then compare the live town with the
## film. With --views, keep local inspection captures outside the project.

var _app: Node
var _play: Node
var _mix: Node
var _folder := ""
var _count := 0
var _failures := 0


func _check(ok: bool, what: String) -> void:
	_count += 1
	if not ok:
		_failures += 1
		print("FAIL Seasons ", what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _press(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		get_viewport().push_input(event, true)


func _click(button: Button) -> void:
	var view := button.get_viewport()
	var box := button.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, button.size)
	_check(view.get_visible_rect().encloses(box), button.accessibility_name + " fits the window")
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = box.get_center()
		event.global_position = event.position
		event.pressed = down
		view.push_input(event, true)


func _picture(label: String, viewport: Viewport = null) -> void:
	if _folder.is_empty():
		return
	await _frames(3)
	await RenderingServer.frame_post_draw
	var source := viewport if viewport else get_viewport()
	var picture := source.get_texture().get_image()
	_check(picture.save_jpg(_folder.path_join(label + ".jpg"), 0.97) == OK, label + " saved")


func _rolling() -> void:
	# At uncapped desktop rates, 360 frames can finish before the fade
	# to black. Wait for the actual film, with the same five-second limit.
	var deadline := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline:
		if _play._phase == _play.Phase.RUN and _play._age > _play.LIGHTS:
			break
		await get_tree().process_frame
	_check(_play._phase == _play.Phase.RUN and _play._age > _play.LIGHTS,
			"remix reaches the picture after the fade")
	_play.pause(true)
	_check(_play.paused, "can pause the loaded remix")


func _visit(id: String) -> void:
	var preset: Array = _mix.PRESETS[id]
	_click(_mix._window._buttons[id])
	await _frames(2)
	_check(_app.weather.season == preset[1] and _app.weather.mode == preset[2], id + " outdoors")
	_check(_mix.current_preset() == id, id + " recording key")
	_check(_app.house.time_of_day == preset[3] and _app.festivals.holiday == preset[4], id + " hour and holiday")
	var notice: String = preset[1] if preset[4] == "none" else preset[4]
	if id in ["blizzard", "hurricane"]:
		notice = id
	_check(_app.storefronts.notice == notice and _app.storefronts.boards.size() == 2, id + " notice")
	for board: Node in _app.storefronts.boards.values():
		_check(board.message == notice and board.read_row(0) == board._messages[notice][0],
				id + " " + board.name)
	var wet: bool = preset[2] != "clear"
	var kit: RefCounted = _mix.motoring
	_check(not kit._screens[0].visible and not kit._beams[0].visible, "parked car is off")
	_check(kit._screens[1].visible == wet and kit._screens[2].visible == wet, id + " film wipers")
	_check(kit._beams[1].visible == (wet or _app._night), id + " film running lights")
	_check(_app.panel.values.weather.text == _mix._window._values.weather.text, id + " House page agrees")
	_check(_mix._panel._buttons[id].theme_type_variation == "SelectedTab", id + " selected on laser panel")
	_check(_mix._window._count.visible == (preset[4] == "newyear") and _mix._panel._count.visible == (preset[4] == "newyear"),
			id + " offers Count down only for New Year")
	if id == "fall":
		await _picture("season-picker")
	if id == "newyear":    # the fullest page, with Count down on it
		_app.panel.show_tab("Seasons")
		await _frames(4)
		var panel: Control = _app.panel
		for button: Button in panel.find_children("*", "Button", true, false):
			if button.is_visible_in_tree():
				_check(Rect2(Vector2.ZERO, Menu.SIZE).encloses(button.get_global_rect()), "VR target fits")
		await _picture("season-panel", panel.get_viewport())
		panel.show_tab("House")
	var fog: float = _app._env.fog_density
	_press(KEY_F9)
	_check(_play.running() and not _mix.is_open(), id + " F9 closes the picker")
	await _rolling()
	_check(_app.festivals.holiday == preset[4] and _app.house.time_of_day == preset[3], id + " on film")
	if wet:
		var bed: AudioStreamPlayer = _play._ambience._bed
		_check(bed.stream != null and bed.stream_paused, id + " weather track paused")
		_play.pause(false)
		_check(bed.playing and not bed.stream_paused, id + " weather track resumed")
		_play.pause(true)
	var air: ShaderMaterial = _app.opening._cards._air
	_check(is_equal_approx(air.get_shader_parameter("hour"), _app.house.solar_hour), id + " title hour")
	_check(is_equal_approx(air.get_shader_parameter("overcast"), _app.house.overcast), id + " title overcast")
	var held: float = _app.grid.roof_collected_litres
	_play._over.hide()
	for frame: int in [100, 206, 248, 1075, 1279, 1398, 1563]:
		_play.seconds = frame / _app.opening.RATE
		_play._show_frame()
		await _picture("mix-%s-%04d" % [id, frame])
	_check(_app.grid.roof_collected_litres == held, id + " no extra water collected")
	_play._over.show()
	_play.stop()
	_check(is_equal_approx(fog, _app._env.fog_density), id + " returns the exact fog before the next gust")
	_check(not _app.opening.active and not get_tree().paused, id + " back on foot")
	_check(not _play._ambience._bed.playing and not _play._ambience._roll.playing, id + " no film audio left")
	_check(_app.festivals.holiday == preset[4] and _app.weather.mode == preset[2], id + " still active after stop")
	_press(KEY_F10)
	await _frames(2)


func _live_edit() -> void:
	_mix.choose("winter")
	_press(KEY_ESCAPE)
	var selected: Dictionary = _app.settings.chosen.duplicate()
	var drive: Node = _app.weather.fall.drive
	var player: Transform3D = _app.head.global_transform
	_mix.play(true)
	await _rolling()
	var total: float = drive.total
	var removed: float = drive.removed
	var litres: float = _app.grid.roof_collected_litres
	_play.seconds = 10.2
	_play._show_frame()
	var camera: Camera3D = _app.opening.camera
	var shot := camera.global_transform
	_press(KEY_F10)
	await _frames(3)
	_check(_play._picker.visible and _play.paused, "live picker opens on a held shot")
	_click(_play._picker._buttons.hurricane)
	_check(_app.squalls._mode == "hurricane" and _app.weather.mode == "snow", "film storm leaves real snow alone")
	_check(_play._ambience._bed.stream_paused and _app.weather.fall.visible, "paused weather sound and visible rain")
	_click(_play._picker._buttons.christmas)
	_check(_app._night and _app.festivals.holiday == "christmas", "holiday and time while paused")
	_check(_play.seconds == 10.2 and camera.global_transform.is_equal_approx(shot), "live edits hold the frame")
	await _picture("intro-picker")
	_click(_play._picker._done)
	_check(not _play._picking and _play.paused, "Done stays paused")
	var down := InputEventMouseButton.new()
	down.position = Vector2(100, 120)
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	get_viewport().push_input(down, true)
	var drag := InputEventMouseMotion.new()
	drag.relative = Vector2(60, -30)
	drag.position = down.position + drag.relative
	get_viewport().push_input(drag, true)
	down.pressed = false
	get_viewport().push_input(down, true)
	_check(_play._look.moved and not camera.global_basis.is_equal_approx(shot.basis), "drag turns the frozen camera")
	_play._look.move(camera, Vector3.FORWARD, 1.6)
	_press(KEY_F2)
	_check(_app.squalls._mode == "rain" and camera.global_position.distance_to(shot.origin) > 1.5,
			"change the rain without losing the new viewpoint")
	_check(_app.head.global_transform.is_equal_approx(player), "exploring leaves the player in place")
	await _picture("intro-explore")
	_press(KEY_H)
	await _frames(2)
	_check(not _play._bar.visible and _play.paused, "a clean view while exploring")
	_press(KEY_H)
	_press(KEY_SPACE)
	_check(not _play.paused and camera.global_transform.is_equal_approx(shot), "Space restores the lens before advancing")
	if _play._music.playing:
		_play._music.seek(10.2)    # or the picture waits there until the sound has caught up
	await _frames(5)
	_click(_play._bar.seasons)
	await _frames(2)
	_check(_play._picking and not _play.paused, "Seasons on the bar keeps playing")
	var time: float = _play.seconds
	_click(_play._picker._buttons.fall)
	await _frames(4)
	_check(_play.seconds > time and _mix.current_preset() == "fall", "change season on the move")
	_press(KEY_ESCAPE)
	_check(not _play._picking and _play.running(), "Esc closes only the picker")
	_click(_play._bar.explore)
	_check(_play.paused, "Explore pauses playback")
	_play.stop()
	_check(_app.settings.chosen == selected and _mix.current_preset() == "winter", "saved selections survive live edits")
	_check(drive.removed == removed and drive.total == total and _app.grid.roof_collected_litres == litres,
			"tracks, snow and water are unchanged")
	_check(_app.squalls._mode == "snow" and _app.weather.fall.visible and drive.visible, "original precipitation restored")


# The show at Town Hall follows the street's own holiday. A film only borrows the look.
func _new_year() -> void:
	var show: Node3D = _app.get("new_year")
	_mix.choose("spring")
	_mix.step("holiday", _mix.HOLIDAYS.keys().find("newyear"))
	_check(_mix.holiday == "newyear" and _app.festivals.holiday == "newyear" and _app.storefronts.notice == "newyear",
			"New Year as Decor alone")
	_check(_app.weather.season == "spring" and _app.weather.mode == "rain" and _app.house.time_of_day == "day",
			"Decor leaves the wet spring day alone")
	_mix.play(false)
	await _rolling()
	_mix.choose("july4")
	_check(_mix.holiday == "newyear" and _app.festivals.holiday == "july4" and _app.festivals._fireworks.visible,
			"another holiday on film leaves the street's own")
	if show:
		_check(show.state == "ready" and not show.visible, "the show waits out of sight")
	_play.stop()
	_check(_app.festivals.holiday == "newyear" and not _app.festivals._fireworks.visible, "New Year is back after the film")
	if show:
		_check(show.state == "ready" and show.visible, "so is the show")
	_mix.choose("winter")
	_mix.play(false)
	await _rolling()
	_mix.choose("newyear")
	_check(_mix.holiday == "none" and _app.festivals.holiday == "newyear", "New Year on film is only borrowed")
	_check(_play._picker._count == null, "a film has nothing to count down")
	if show:
		_check(show.state == "off" and show.visible, "the film shows the stage and starts nothing")
	_play.stop()
	_check(_mix.holiday == "none" and _app.festivals.holiday == "none", "an ordinary winter after the film")
	if show:
		_check(show.state == "off" and not show.visible, "no show in an ordinary winter")
	_press(KEY_F10)
	await _frames(2)
	_click(_mix._window._buttons.newyear)
	await _count_down(_click.bind(_mix._window._count))
	if show:
		_mix.time_of_day("twilight")
		_mix.choose("newyear")
		_check(show.state == "count", "neither the hour nor the same choice again stops it")
		show.reset()
	_app._show_menu(true)
	await _frames(4)
	_click(_app.panel.tabs.Seasons)
	await _count_down(_unsaved.bind(_click.bind(_mix._panel._count)))
	_mix.choose("christmas")
	_check(not _mix._window._count.visible and (show == null or show.state == "off" and not show.visible),
			"another holiday puts it all away")


# From home, by the button in the desktop window or by the one on the laser page.
func _count_down(press: Callable) -> void:
	_app.player.spawn(_app.destinations.home, 0.0)
	await _frames(4)
	press.call()
	_check(not _mix.is_open() and not _app.menu.visible, "Count down closes its own page")
	await _frames(60)
	var off: Vector3 = _app.head.global_position - _app.destinations.home
	_check(Vector2(off.x, off.z).length() < 1.0, "Count down leaves you where you are")
	var show: Node3D = _app.get("new_year")
	if show:
		_check(show.state == "count", "and starts the show")


# Closing settings writes a profile. Leave the player's saved weather alone.
func _unsaved(close: Callable) -> void:
	var profile := Settings.file
	Settings.file = "user://season-check-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	close.call()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.file))
	Settings.file = profile


# A film that starts just after a storm. It may try any weather: the ground follows at once, and afterwards
# the town goes on from where it was, with every litre still in its gutters.
func _after_a_storm() -> void:
	var land: Node = _app.landscape
	var air: Node = _app.squalls
	_mix.forecast("summer", "storm")
	_app.weather._next_flash = 999.0
	land.pass_time(60.0)
	_app.grid.advance(30.0)
	_mix.forecast("summer", "clear")
	await get_tree().create_timer(1.0).timeout
	_check(air._blend < 1.0 and air._leaving > 0, "the last drops still fall")
	var state := func() -> Array:
		var water: Dictionary = _app.grid.summary()
		return [water.street_gutter_litres, water.storm_outfall_litres, water.roof_film_litres, land.ground.keep(), air._blend,
				air._leaving, _app.weather.fall.visible, _app.weather.fall.drops.multimesh.visible_instance_count, _app._env.fog_density,
				air._sky.get_shader_parameter("closed"), _app.house.overcast]
	var was: Array = state.call()
	_check(was[0] > 100.0, "the gutters run")
	for classic: bool in [false, true]:
		_mix.play(classic)
		await _rolling()
		_mix.step("season", -1)
		while _mix._look.value("weather") != "snow":
			_mix.step("weather", 1)
		_check(_mix._look.season() == "winter" and land.ground.snow > .5, "the arrows bring the snow to the ground as well")
		_mix.step("season", 1)
		_check(land.ground.snow == 0.0, "and take it away again")
		_press(KEY_F3)
		_check(land.ground.wet == 1.0, "a weather key wets the film's streets")
		_mix.choose("clear")
		_play.stop()
		var now: Array = state.call()
		for i in was.size():
			_check(was[i] == now[i] or was[i] is float and is_equal_approx(was[i], now[i]), "the storm goes on clearing: %s was %s, now %s" % [i, was[i], now[i]])
	await get_tree().create_timer(4.0).timeout
	_check(air._blend == 1.0 and not _app.weather.fall.visible, "until it has cleared")
	_mix.choose("clear")


func run(app: Node) -> void:
	_app = app
	_play = app.opening.playback
	_mix = app.seasons
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless":
		# The dummy window starts at 64 by 64. Give the same mouse events
		# a desktop-sized surface, including the two buttons in the corner.
		get_window().size = Vector2i(1280, 720)
	if "--views" in args and DisplayServer.get_name() != "headless":
		_folder = args[args.find("--views") + 1]
	await _frames(14)
	_check(app.travel._area.text.contains("742"), "first location reflects the porch after spawn")
	if not "--seasons" in args:
		_press(KEY_SLASH)
		_check(app.travel._hint.text == app.travel.HELP, "open the desktop control guide")
		await _picture("controls")
		_press(KEY_SLASH)
		_check(app.travel._hint.text == app.travel.GUIDE, "close the desktop control guide")
	if "--seasons" in args:
		_check(_mix.is_open() and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "launch directly into Seasons")
		_press(KEY_ESCAPE)
	_press(KEY_F10)
	await _frames(3)
	_check(_mix.is_open() and not app.travel._hud.visible, "F10 opens and frees the pointer")
	_press(KEY_ESCAPE)
	_check(not _mix.is_open() and app.travel._hud.visible, "Esc returns to the street")
	_click(app.travel._seasons)
	await _frames(3)
	_check(_mix.is_open(), "clicking the Seasons button opens the picker")
	if not _mix.is_open():
		get_tree().quit(1)
		return
	await _live_edit()
	await _after_a_storm()
	_press(KEY_F10)
	await _frames(2)
	for id: String in _mix.PRESETS:
		await _visit(id)
	_press(KEY_ESCAPE)
	app._show_menu(true)
	await _frames(4)
	_click(app.panel.tabs.Seasons)
	await _frames(4)
	_check(app.panel.current == "Seasons" and _mix._panel.visible, "pointer reaches Seasons in settings")
	_click(_mix._panel._buttons.christmas)
	_check(_mix.current_preset() == "christmas", "laser panel selects a preset")
	_unsaved(app._show_menu.bind(false))
	_mix.step("time", -1)
	_mix.step("weather", 1)
	_check(app.weather.mode == "blizzard" and app.house.time_of_day == "twilight" and _mix.holiday == "christmas",
			"custom dusk snowstorm with Christmas lights")
	_check(_mix.current_preset().is_empty(), "custom combinations use the regular track")
	_mix.step("season", 1)
	_check(app.weather.season == "spring" and app.weather.mode == "clear", "spring thaws snow")
	_mix.step("holiday", 1)
	_check(app.festivals.holiday == "hanukkah", "can leave decorations up regardless of weather")
	_press(KEY_F7)
	_press(KEY_F5)
	_check(app.weather.mode == "hurricane" and app.settings.value("weather") == "hurricane", "F7 updates both menus")
	_mix.play(true)
	await _rolling()
	_check(app.festivals.holiday == "none" and not app.weather.visible, "Classic hides seasonal details")
	_check(app.storefronts.notice == "summer" and not _mix.motoring._screens[1].visible and
			not _play._ambience._bed.playing, "Classic summer sign, dry glass and no storm track")
	_play.stop()
	_check(app.festivals.holiday == "hanukkah" and app.weather.mode == "hurricane", "Classic hands the mix back")
	_mix.choose("july4")
	_play.cinema = true
	_mix.play(false)
	await _rolling()
	_check(app.festivals._fireworks.visible and app.house.view.film == app.opening.camera, "fireworks in the cinema")
	_check(get_viewport().get_camera_3d() == app.head, "the film never moves the headset")
	_play.seconds = 10.7
	_play._show_frame()
	await _picture("season-cinema")
	_play._left("by_button")
	await _frames(3)
	_check(_play._screen._panel.visible, "Y opens Seasons next to the picture")
	_click(_play._screen.picker._buttons.blizzard)
	_check(_app.squalls._mode == "blizzard" and _play.paused and _app.head == get_viewport().get_camera_3d(),
			"cinema edit keeps the headset still")
	_click(_play._screen.picker._buttons.july4)
	_play._left("by_button")
	_play.replay()
	await _rolling()
	_check(_play.seconds < 1.5 and app.festivals._fireworks.visible, "replay keeps the mix")
	_play.stop()
	_play.cinema = false
	_mix.choose("spring")
	app.player.head.rotation = Vector3.ZERO
	app.player.spawn(app.car.to_global(Vector3(-1.57,0,0)), PI)
	await _frames(12)
	_press(KEY_E)
	await _frames(6)
	_check(app.car.driving and _mix.motoring._screens[0].visible and _mix.motoring._beams[0].visible,
			"wipers and headlamps as soon as the driver gets in")
	await _picture("spring-drive")
	_press(KEY_F1)
	_check(not _mix.motoring._screens[0].visible and not _mix.motoring._beams[0].visible, "clear windshield at noon")
	_press(KEY_F6)
	_check(_mix.motoring._beams[0].visible, "headlamps at dusk")
	_press(KEY_E)
	await _frames(6)
	_check(not app.car.driving and not _mix.motoring._beams[0].visible, "parked car lights out")
	await _new_year()
	_mix.choose("clear")
	_check(app.weather.mode == "clear" and not app.squalls.is_processing() and not app.festivals._fireworks.visible,
			"clear day switches off the effects")
	print("SEASONS ", _count, " checks, ", _failures, " failures")
	if _failures:
		get_tree().quit(1)
