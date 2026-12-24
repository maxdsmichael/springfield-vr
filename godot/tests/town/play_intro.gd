# Play Intro from start to finish: starting, pausing, starting over, skipping, being refused and being
# interrupted, on a window and on the headset's screen. After each, the town must be exactly as it was.
# With "--media <empty folder>" it also checks timing with a temporary copy of a shipped recording.
# With "--views <folder>" it saves what it saw.
extends Node

var _app: Node
var _pilot: Node
var _play: Node
var _count := 0
var _errors := 0


func _check(good: bool, what: String) -> void:
	_count += 1
	if not good:
		_errors += 1
		print("FAIL ", what)


# The film waits when you turn to another window. This test shares its desktop, so it plays on.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _play:
		_play.pause.call_deferred(false)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(done: Callable, limit := 6.0) -> bool:
	var end := Time.get_ticks_msec() + int(limit * 1000.0)
	while not done.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().process_frame
	return true


func _press(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _state() -> Dictionary:
	var env: Environment = _app._env
	var sky: ShaderMaterial = _app.house.sky_materials.back()
	var eye: Camera3D = _app.player.head
	return {"camera": get_viewport().get_camera_3d(), "eye": eye.global_transform, "mask": eye.cull_mask,
			"eye air": eye.environment, "feet": _app.player.body.global_position, "mouse": Input.mouse_mode,
			"hud": _app.travel._hud.visible, "car": _app.car.visible,
			"menu": _app.menu.visible, "paused": get_tree().paused, "weather": _app.weather.mode,
			"rain": _app.weather.visible, "drops": _app.weather.fall.visible, "gutters": _app.channels.visible,
			"time": _app.house.time_of_day, "hour": _app.house.solar_hour, "cloud": _app.house.overcast,
			"sky hour": sky.get_shader_parameter("hour"), "sky cloud": sky.get_shader_parameter("overcast"),
			"light": env.ambient_light_energy, "tint": env.ambient_light_color, "fog": env.fog_density,
			"fog light": env.fog_light_energy, "night": _app._night, "film": _app.house.view.film,
			"rooms": _app.house.view.process_mode, "active": _pilot.active, "stage": _pilot.visible,
			"stage camera": _pilot.camera.get_parent(), "film mask": _pilot.camera.cull_mask,
			"porch": [_app.house._room_levels.get(_app.house.get_node("front-porch"), 1.0), _app._porch],
			"solo": AudioServer.is_bus_solo(_play._mix), "black": _pilot._cards._fade.is_visible_in_tree(),
			"shade": _play._matte.color, "bar": _play._bar.visible, "music": _play._music.playing}


func _same(was: Dictionary, what: String) -> void:
	var now := _state()
	for key: String in was:
		var good: bool = was[key].is_equal_approx(now[key]) if was[key] is Transform3D or was[key] is Vector3 or was[key] is Color else \
				(is_equal_approx(was[key], now[key]) if was[key] is float else was[key] == now[key])
		_check(good, "%s: %s was %s, now %s" % [what, key, was[key], now[key]])


func _resting() -> bool:
	return _play._phase == _play.Phase.REST


func _rolling() -> bool:
	return _play._phase == _play.Phase.RUN


func _shot(name: String) -> void:
	var args := OS.get_cmdline_user_args()
	if not "--views" in args or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(args[args.find("--views") + 1].path_join(name + ".jpg"), 0.95)


func run(app: Node) -> void:
	_app = app
	_pilot = app.get_node("Opening")
	_play = _pilot.playback
	# The mixer can still report the interval that included loading the first picture.
	_check(_play._mix_position(.002667, .051478, 0.0) == 0.0, "the mixer clock before F9 cannot skip frame zero")
	_check(_play._mix_position(.093333, .001654, .012497) < 1.0 / _pilot.RATE, "the first full buffer cannot jump to frame two")
	_check(is_equal_approx(_play._mix_position(.56, .02, .5), .58), "the mix leads by the end of the fade")
	_check(is_equal_approx(_play._mix_position(12.0, .004, 12.0), 12.004), "a running soundtrack keeps its sub-buffer timing")
	# The window and button tests wait for the return fade. The live town
	# has already resumed gusts by then. Use steady air for those comparisons.
	# The storm test compares the exact hand-off before the first live tick.
	app.weather.configure("clear", "summer")
	app.house.set_time_of_day("day")
	await _frames(30)
	_check(not _play.get_children().any(func(n: Node) -> bool: return n is SubViewport),
			"the desktop driveway preview is gone before playback")
	await _window()
	await _hud_button()
	await _weather()
	await _refusals()
	await _sound()
	await _ending()
	await _cinema()
	_app.house.set_time_of_day("day")
	print("INTRO CHECKS ", _count, " failures ", _errors)
	if _errors:
		get_tree().quit(1)


func _window() -> void:
	await _shot("hud")
	var was := _state()
	_press(KEY_F9)
	await _frames(3)
	_check(_play.running() and get_tree().paused, "F9 starts the film and rests the town")
	_check(get_viewport().get_camera_3d() == _pilot.camera, "the film's camera is in the window")
	_check(_pilot.camera.global_position.is_equal_approx(was.eye.origin), "it starts at your own eye")
	_check(_play._matte.color.r + _play._matte.color.g + _play._matte.color.b == 0.0, "the fade is black")
	_press(KEY_ESCAPE)
	_same(was, "left before the first frame")
	_press(KEY_F9)
	_check(await _wait(_rolling), "the film rolls")
	await _wait(func() -> bool: return _play.seconds > 2.0)
	_check(_play._bar.visible, "the controls show at first")
	_press(KEY_SPACE)
	var held: float = _play.seconds
	await _frames(20)
	_check(_play.paused and _play.seconds == held, "a pause holds the frame")
	await _shot("paused")
	_press(KEY_SPACE)
	await _frames(20)
	_check(not _play.paused and _play.seconds > held, "and carries on from there")
	_play.seconds = 3.6   # on to the title
	await _wait(func() -> bool: return _play._shown <= 0.0)
	await _frames(2)
	_check(not _play._bar.visible, "the controls leave the picture")
	await _shot("title")
	_press(KEY_R)
	_check(await _wait(func() -> bool: return _rolling() and _play.seconds < 0.5), "R starts over")
	_press(KEY_F9)
	_check(await _wait(_resting), "F9 leaves")
	_same(was, "left part way")
	# Again at once, and once more while the town is still coming back.
	_press(KEY_F9)
	await _wait(_rolling)
	_press(KEY_ESCAPE)
	await _wait(func() -> bool: return _play._phase == _play.Phase.RETURN)
	_check(not get_tree().paused, "the town moves as it comes back")
	_press(KEY_F9)
	_check(_play._phase == _play.Phase.ENTER, "it can start again before the fade ends")
	_pilot.finish()
	_same(was, "stopped at once")
	_pilot.begin(true)
	_check(_pilot.active and not get_tree().paused and not _play.running(), "single frames need no clock")
	_press(KEY_F9)
	_check(not _play.running(), "Play Intro leaves a capture alone")
	_pilot.finish()
	_same(was, "after single frames")


func _hud_button() -> void:
	var was := _state()
	var button: Button = _app.travel._intro
	var at: Vector2 = button.get_global_transform_with_canvas() * (button.size * 0.5)
	_check(get_viewport().get_visible_rect().encloses(button.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, button.size)), "the button is in the window")
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = at
		click.global_position = at
		click.pressed = down
		get_viewport().push_input(click, true)
	_check(_play.running(), "a mouse click starts it")
	await _wait(_rolling)
	_play.skip()
	await _wait(_resting)
	_same(was, "after the button")


func _weather() -> void:
	_app.player.spawn(Vector3(-128, -.34, 26), 0.)
	_app.house.set_time_of_day("night")
	_app.weather.configure("storm", "summer")
	# Somebody has switched the porch lamp off. The film's morning must not switch it on again.
	var porch: Node3D = _app.house.get_node("front-porch")
	_app.house.light(porch, false)
	await _frames(40)
	await _shot("storm-before")
	_app.weather.strike(1500.0)
	await _frames(2)
	await _shot("lightning")
	var sky: ShaderMaterial = _app.house.sky_materials.back()
	var flash: Vector3 = sky.get_shader_parameter("sky_flash")
	var thunder: float = _app.weather._thunder_in
	_check(flash.z > 0.05 and thunder > 0., "a bolt lit the sky with thunder still on its way")
	var was := _state()
	_play.start(true)   # Classic intro still borrows a clear morning.
	await _wait(_rolling)
	_check(_app.house.overcast == 0.0 and not _app._night, "the film has its clear morning")
	_check(not _app.weather.visible and _app.weather.mode == "storm", "the storm waits, unseen")
	_check(sky.get_shader_parameter("sky_flash") == Vector3.ZERO, "a lightning flash cannot hang over the film")
	await _wait(func() -> bool: return _play.seconds > 0.6)
	_play.seconds = 9.2
	await _frames(4)
	await _shot("storm-film")
	_play.stop()
	for key: String in ["light", "tint"]:   # lightning may strike on the next tick
		_check(was[key].is_equal_approx(_state()[key]) if was[key] is Color else is_equal_approx(was[key], _state()[key]), "storm light: " + key)
	_same(was, "a stormy night")
	_check(flash.is_equal_approx(sky.get_shader_parameter("sky_flash")) and thunder == _app.weather._thunder_in,
		"the lightning and pending thunder continue from the same instant")
	await _frames(10)
	await _shot("storm-after")
	_app.weather.configure("clear", "summer")
	_app.house.set_time_of_day("twilight")
	await _frames(5)
	was = _state()
	_play.start()
	await _wait(_rolling)
	_play.skip()
	await _wait(_resting)
	_same(was, "sunset")
	_app.house.light(porch, true)
	_app.house.set_time_of_day("day")
	await _frames(5)


func _refusals() -> void:
	var was := _state()
	_app.player._changing = true
	_play.start()
	_check(not _play.running() and _play._notice.visible, "sitting down comes first, and it says so")
	await _shot("refused")
	_app.player._changing = false
	_app.set_meta("town_driving", true)
	_play.start()
	_check(not _play.running(), "no film at the wheel")
	_app.set_meta("town_driving", false)
	_app._show_menu(true)
	await _frames(3)
	_app.panel.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Play Intro")[0].pressed.emit()
	_check(_play.running() and not _app.menu.visible, "the settings panel starts it, and closes")
	_play.stop()
	_check(_play._notice.visible == false, "the message goes when the film starts")
	_same(was, "after refusals")


func _sound() -> void:
	if not "--media" in OS.get_cmdline_user_args():
		print("SKIP sound: no --media folder")
		return
	var dir := Media.folder("opening")
	DirAccess.make_dir_recursive_absolute(dir)
	var existing: Media.Ahead = _play._find_track()
	if existing:
		existing.take()
		_check(false, "sound tests require an empty media folder")
		return
	# Any shipped recording shorter than the film will do.
	var track := dir.path_join("intro.ogg")
	if DirAccess.copy_absolute(ProjectSettings.globalize_path("res://sounds/scorchbug_roar.ogg"), track) != OK:
		_check(false, "could not prepare the test recording")
		return
	var was := _state()
	_play.start()
	var ready := await _wait(func() -> bool: return _play._phase in [_play.Phase.FIRST_PICTURE, _play.Phase.RUN])
	_check(ready and _play._phase == _play.Phase.FIRST_PICTURE and _play.seconds == 0.0
			and not _play._music.playing, "the first picture draws before the soundtrack clock starts")
	await _wait(_rolling)
	_check(_play._music.playing, "the recording starts with the film")
	_check(AudioServer.is_bus_mute(0) or AudioServer.is_bus_solo(_play._mix), "the film has the sound to itself")
	var apart: Array[float] = []
	var last := -1.0
	var back := false
	var tried_pause := false
	var deadline := Time.get_ticks_msec() + 12000
	while _play.seconds < 4.0 and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		var heard: float = _play._music.get_playback_position() + AudioServer.get_time_since_last_mix() - _play._late
		if _play.seconds > 0.6:
			apart.append(absf(heard - _play.seconds))
		back = back or _play.seconds < last
		last = _play.seconds
		if last > 2.0 and not tried_pause:
			tried_pause = true
			_play.pause(true)
			await _frames(30)
			_check(_play._music.stream_paused and _play.seconds == last, "pause holds the music and the picture together")
			_play.pause(false)
	_check(_play.seconds >= 4.0 and tried_pause, "sound playback progresses after one pause")
	if apart.is_empty():
		_play.stop()
		DirAccess.remove_absolute(track)
		return
	apart.sort()   # a single slow frame is late by itself, then caught up
	var most: float = apart[int(apart.size() * 0.99)]
	print("INTRO sound: 99%% within %.1f ms, farthest %.1f ms" % [most * 1000.0, apart.back() * 1000.0])
	_check(most < 0.02, "sound and picture keep together")
	_check(not back, "the film never steps back")
	_check(await _wait(func() -> bool: return _play.seconds > 6.5), "a short recording does not stop the film")
	_play.skip()
	await _wait(_resting)
	_same(was, "after sound")
	DirAccess.remove_absolute(track)


func _ending() -> void:
	var was := _state()
	_play.start()
	await _wait(_rolling)
	_play.seconds = _play.length() - 0.2
	await _frames(2)
	_check(_pilot._cards._credit[1].is_visible_in_tree(), "the last card is up")
	_check(await _wait(_resting), "the film ends by itself")
	_same(was, "after the end")


func _tracker(hand: XRController3D) -> XRControllerTracker:
	var tracker := XRControllerTracker.new()
	tracker.name = hand.tracker
	XRServer.add_tracker(tracker)
	return tracker


func ray_at(target: Vector3) -> Transform3D:
	var from: Vector3 = _app.player.head.global_transform * Vector3(0.25, -0.35, -0.3)
	return Transform3D(Basis.looking_at(target - from), from)


func _cinema() -> void:
	var was := _state()
	var eye: Camera3D = _app.player.head
	_play.cinema = true
	_play.start()
	_check(await _wait(_rolling), "the picture house opens")
	var screen: Node3D = _play._screen
	_check(get_viewport().get_camera_3d() == eye, "your own eyes stay yours")
	_check(screen.picture.get_camera_3d() == _pilot.camera and _app.house.view.film == _pilot.camera, "the rooms follow the film")
	_check(eye.cull_mask & 1 == 0, "the town is not drawn for your eyes")
	var far: float = screen.global_position.distance_to(eye.global_position)
	_check(not screen.point(ray_at(screen.global_position)), "resting a hand toward the film brings up nothing")
	_check(far > 3.0 and far < 5.0 and absf(screen.global_basis.y.y - 1.0) < 0.001, "a level screen, at a restful distance")
	var updates := 0
	var last: int = _play._frame
	var begun: float = _play.seconds
	var end := Time.get_ticks_msec() + 6000
	while _play.seconds < begun + 1.0 and Time.get_ticks_msec() < end:
		await get_tree().process_frame
		if _play._frame != last:
			last = _play._frame
			updates += 1
	_check(absi(updates - 24) <= 2, "drawn at the film's own rate, not the headset's: %d" % updates)
	_play.seconds = 7.7
	await _frames(3)
	var info := func(kind: int) -> int: return RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var drawn: int = info.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE)
	var shadows: int = info.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW)
	print("INTRO cinema: your view draws %d, shadows %d" % [drawn, shadows])
	_check(drawn < 20 and shadows == 0, "no second town behind the screen")
	await _wait(func() -> bool: return _play.seconds > 8.4)
	await _shot("cinema")
	# The laser on Pause, and the trigger.
	_play.pause(true)
	await _frames(2)
	var button: Button = screen.bar._pause
	var hand: Node3D = _app.player.right
	var ray: Node3D = _app.player.pointer.get_node("RayCast")
	var face: Vector2 = button.get_global_transform_with_canvas() * (button.size * 0.5) / Vector2(screen._desk.size)
	var extent: Vector2 = screen._desk_quad.mesh.size
	var target: Vector3 = screen._desk_quad.to_global(Vector3((face.x - 0.5) * extent.x, (0.5 - face.y) * extent.y, 0))
	var held := hand.transform
	# Real controllers report through a tracker, which must still arrive while the town is paused.
	var right := _tracker(hand)
	var left := _tracker(_app.player.left)
	var aim := ray_at(target) * (hand.global_transform.affine_inverse() * ray.global_transform).affine_inverse()
	right.set_pose(hand.pose, hand.get_parent().global_transform.affine_inverse() * aim, Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	_check(hand.global_transform.is_equal_approx(aim), "the controller is still tracked")
	await _frames(2)
	await _shot("cinema-paused")
	var lens: Transform3D = _pilot.camera.global_transform
	var held_time: float = _play.seconds
	left.set_input("primary", Vector2(.35, .85))
	right.set_input("primary", Vector2(.65, .2))
	await _frames(5)
	left.set_input("primary", Vector2.ZERO)
	right.set_input("primary", Vector2.ZERO)
	_check(not lens.origin.is_equal_approx(_pilot.camera.global_position) and
			not lens.basis.is_equal_approx(_pilot.camera.global_basis), "sticks fly and turn the paused film camera")
	_check(_play.seconds == held_time and eye.global_transform.is_equal_approx(was.eye), "the frame and headset stay put")
	left.set_input("by_button", true)
	left.set_input("by_button", false)
	await _frames(3)
	var preset: Button = screen.picker._buttons.halloween
	var share: Vector2 = preset.get_global_transform_with_canvas() * (preset.size * .5) / Vector2(screen._choices.size)
	var width: Vector2 = screen._panel.mesh.size
	var point: Vector3 = screen._panel.to_global(Vector3((share.x - .5) * width.x, (.5 - share.y) * width.y, 0))
	_check(screen.point(ray_at(point)), "laser reaches the live panel")
	right.set_input("trigger_click", true)
	right.set_input("trigger_click", false)
	_check(_app.festivals.holiday == "halloween" and _play.seconds == held_time, "laser changes the paused scene")
	left.set_input("by_button", true)
	left.set_input("by_button", false)
	await _frames(3)
	right.set_input("trigger_click", true)
	right.set_input("trigger_click", false)
	_check(not _play.paused, "the laser and trigger press Resume")
	_check(lens.is_equal_approx(_pilot.camera.global_transform), "resume restores the exact shot after flying")
	for on: bool in [true, false]:
		right.set_input("ax_button", true)
		right.set_input("ax_button", false)
		_check(_play.paused == on, "A pauses and resumes")
	eye.rotation.y += 0.8
	var before: Vector3 = screen.global_position
	left.set_input("ax_button", true)
	_check(before.distance_to(screen.global_position) > 1.0, "X brings the screen round to you")
	before = screen.global_position
	eye.rotation.y -= 0.8
	await _frames(3)
	_check(before == screen.global_position, "it stays put when you look away")
	_app._spawn()   # the headset's own recentre
	right.set_input("by_button", true)
	_check(await _wait(_resting), "B leaves")
	XRServer.remove_tracker(right)
	XRServer.remove_tracker(left)
	hand.transform = held
	await _frames(10)
	_check(_app.player.body.global_position.distance_to(was.feet) < 0.05, "a recentred headset still stands in the same place")
	was.eye = eye.global_transform
	was.feet = _app.player.body.global_position
	_same(was, "after the picture house")
	_check(screen.picture.get_camera_3d() == null and
			screen.picture.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"the hidden cinema keeps no camera and stops drawing")
	_play.start()
	await _frames(3)
	_play.skip()
	_same(was, "left as the lights went down")
	_play.cinema = false
	_play.start()
	await _wait(_rolling)
	_play.stop()
	_same(was, "back in the window")
