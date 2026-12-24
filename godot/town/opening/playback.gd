extends Node
## Play Intro: starts, times and ends the opening, and gives the town back as it was. director.gd poses
## the frames. The town is paused meanwhile, so nothing in it can move on. This node keeps running.

const Bar := preload("res://town/opening/bar.gd")
const Screen := preload("res://town/opening/screen.gd")
const Picker := preload("res://town/seasons/picker.gd")
const Ride := preload("res://town/opening/ride.gd")
const DIM := 0.75          # seconds from the town to black
const LIGHTS := 0.5        # and from black to the picture, or back
const TILT := 0.30         # radians the desktop view lifts toward the clouds as it darkens
const LINGER := 2.6        # seconds the controls stay once nothing asks for them
const LOUD := -2.0         # decibels
const SYNC_WINDOW := 0.5 / 72.0   # half a display frame at 72 Hz
enum Phase { REST, ENTER, FIRST_PICTURE, RUN, LEAVE, RETURN }

var cinema := false        # for a headset, with your own eyes on it. Set before start()
var ride := true           # then on a cloud through the film, or on a screen in the world
var paused := false
var seconds := 0.0         # how far into the film
var _town: Node
var _tour: Node
var _screen: Screen        # the one in use
var _theater: Screen
var _ride: Ride
var _bar := Bar.new()      # the desktop's. The headset's hangs under its screen
var _over := CanvasLayer.new()
var _matte := ColorRect.new()
var _notice := Label.new()
var _notice_left := 0.0
var _music := AudioStreamPlayer.new()
var _ambience := preload("res://town/opening/ambience.gd").new()
var _track: Media.Ahead
var _mix := -1
var _late := 0.0           # seconds from the mixer to your ears
var _resuming := false
var _picker := Picker.new()
var _picking := false
var _hidden := false
var _look := preload("res://town/opening/look_around.gd").new()
var _classic := false
var _phase := Phase.REST
var _age := 0.0            # seconds in this phase, or since the picture came up from black
var _ran := 0.0            # seconds in this phase
var _fresh := false        # the first tick after a slow one: its time doesn't count
var _again := false        # at the next black, start over instead of leaving
var _frame := -1
var _shown := 0.0          # seconds the controls still have
var _second := -1
var _cursor := Input.MOUSE_MODE_VISIBLE
var _eyes := Vector3.ZERO
var _yaw := 0.0
var _moved := false        # the headset was recentred during the film


func setup(town: Node, tour: Node) -> void:
	_town = town
	_tour = tour
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = -15   # before RoomView, which shows the rooms this frame's camera sees
	set_process(false)
	cinema = get_viewport().use_xr
	ride = town.settings.ride
	add_child(_music)
	_mix = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(_mix, "Opening soundtrack")
	_music.bus = AudioServer.get_bus_name(_mix)
	_music.volume_db = LOUD
	add_child(_ambience)
	_ambience.setup(town)
	_ambience._bed.bus = _music.bus
	_ambience._roll.bus = _music.bus
	_ambience.splashes = _tour._marks.splashes
	add_child(_over)
	_over.layer = 32
	_matte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_matte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_matte.color = Color(0, 0, 0, 0)   # Color.TRANSPARENT is a see-through white
	_over.add_child(_matte)
	_bar.setup({&"pause": "Space", &"seasons": "F10", &"explore": "F", &"replay": "R", &"skip": "Esc"})
	_picker.setup(town.seasons, true, toggle_picker)
	_picker.hide()
	_over.add_child(_picker)
	get_viewport().size_changed.connect(_fit)
	_bar.chosen.connect(_choose)
	_bar.hide()
	_over.add_child(_bar)
	_notice.add_theme_font_override("font", Menu.font())
	_notice.add_theme_font_size_override("font_size", 22)
	_notice.add_theme_color_override("font_color", Menu.INK)
	_notice.add_theme_stylebox_override("normal", Menu._box(Menu.CREAM, 4, 20, 4, Vector2(22, 10)))
	_notice.hide()
	_over.add_child(_notice)
	town.panel.add_intro(start)
	if town.travel._hud:
		town.travel.add_intro(start)
	if cinema:
		_build_screen()
		var headset := XRServer.primary_interface as OpenXRInterface
		if headset:   # the headset came off, or its own menu is over the film
			headset.session_visible.connect(pause.bind(true))
	else:
		Screen.prime_desktop(self)
	town.player.right.button_pressed.connect(_right.bind(true))
	town.player.right.button_released.connect(_right.bind(false))
	town.player.left.button_pressed.connect(_left)


func _exit_tree() -> void:
	if _track:
		_track.take()
		_track = null
	if _mix >= 0:
		AudioServer.remove_bus(_mix)
		_mix = -1


func _build_screen() -> void:
	_theater = Screen.new()
	add_child(_theater)
	_theater.setup(_town.player.head, preload("res://town/sky/suburbs.gdshader"), _town.seasons, toggle_picker)
	_ride = Ride.new()
	add_child(_ride)
	_ride.board(_town, _tour)
	for each: Screen in [_theater, _ride]:
		each.bar.chosen.connect(_choose)


func _open_screen() -> void:
	_screen.open(_tour.camera, [_tour.camera, _tour._cards._fade.get_parent()] as Array[Node])
	_town.house.view.film = null if ride else _tour.camera   # the rooms follow the film, or your own eyes


func _close_screen() -> void:
	_town.house.view.film = null
	_screen.close()


# From the cloud to the screen, or back, at the same moment of the film.
func _change(on: bool) -> void:
	if _phase != Phase.RUN or ride == on:
		return
	ride = on
	_town.settings.ride = on
	_town.settings.save()
	_picking = false
	_look.reset(_tour.camera)
	_close_screen()
	_screen.fade(0.0)   # after it is closed: then no blink is left either
	_screen = _ride if ride else _theater
	_open_screen()
	_frame = -1
	_age = 0.0   # up from black again
	_fresh = true
	_shade(1.0)
	_show_frame()
	_wake()


func running() -> bool:
	return _phase in [Phase.ENTER, Phase.FIRST_PICTURE, Phase.RUN, Phase.LEAVE]


func length() -> float:
	return _tour.FRAMES / _tour.RATE


# ---------- the controls ----------

func start(classic := false) -> void:
	if _phase == Phase.RETURN:   # asked again while the town comes back
		_settle()
	if _phase != Phase.REST or _tour.active:
		return
	var no: String = _tour.refusal()
	if no:
		_say(no)
		return
	_classic = classic
	_town.seasons.close()
	if _town.menu.visible:
		_town._show_menu(false)
	if cinema:
		if not _theater:
			_build_screen()
		_screen = _ride if ride else _theater
	_say("")
	_cursor = Input.mouse_mode
	_eyes = _town.player.head.global_position
	var ahead: Vector3 = _town.player.head.global_basis.z
	_yaw = atan2(ahead.x, ahead.z)
	_moved = false
	_again = false
	_track = _select_track()
	_tour.open()
	get_tree().paused = true
	_town.house.view.process_mode = PROCESS_MODE_ALWAYS
	_town.player.head.get_node("Fade").process_mode = PROCESS_MODE_ALWAYS
	if not cinema:
		# The film's camera takes over exactly where you are looking.
		var eye: Camera3D = _tour._return_camera
		_tour.camera.global_transform = eye.global_transform
		_tour.camera.fov = eye.fov
		_tour.camera.make_current()
		_tour._cards._fade.color = Color(0, 0, 0, 0)
		_tour._cards._fade.show()
	seconds = 0.0
	_enter(Phase.ENTER)


func pause(on: bool) -> void:
	if _phase == Phase.RUN and paused != on:
		if not on:
			_reset_view()
		paused = on
		_hidden = false
		_music.stream_paused = on
		_resuming = not on and _music.playing
		_ambience.pause(on)
		_wake()


func toggle_picker() -> void:
	if _phase != Phase.RUN:
		return
	_hidden = false
	_picking = not _picking
	_look.dragging = false
	if cinema:
		_screen.show_picker(_picking)
	else:
		_fit()
		_picker.visible = _picking
	_wake()


func refresh_picker(settings: Settings, id: String, holiday: String) -> void:
	if cinema:
		for each: Screen in [_theater, _ride]:   # you may change to the other one
			each.picker.refresh(settings, id, holiday)
		_screen.draw_picker()
	else:
		_picker.refresh(settings, id, holiday)


# The song and camera never restart on a change, even midway through a pan.
func remix() -> void:
	_classic = false
	_start_bed()
	_ambience.pause(paused)
	var lens: Transform3D = _tour.camera.global_transform
	var clouds: Transform3D = _tour._cards._clouds.global_transform
	if _tour.lay_tracks():   # it ran the shots to do that
		_tour.pose(_at())
	if _look.moved:
		_tour.camera.global_transform = lens
		_tour._cards._clouds.global_transform = clouds
	elif cinema:
		_screen.follow(_at())
	if cinema:
		_screen.weathered()
	_redraw()
	_wake()


# The film's frame that shows now.
func _at() -> float:
	return float(_frame) if cinema and not ride else seconds * _tour.RATE


func _start_bed() -> void:
	var settings: Settings = _town.seasons._look
	_ambience.start(_classic, _music.stream != null, settings.season(), settings.value("weather"))


func explore() -> void:
	if _phase != Phase.RUN:
		return
	if _picking:
		toggle_picker()
	if not paused:
		pause(true)
	elif _look.moved:
		_reset_view()
	_wake()


func _reset_view() -> void:
	_look.dragging = false
	if _look.moved:
		_look.reset(_tour.camera)
		_tour._cards._fade.visible = seconds < 1.57
		if cinema:
			_screen.follow(_at())   # the cloud goes back too
		_town.house.view.settle()
		_redraw()


func _redraw() -> void:
	if _look.moved:
		_tour._cards._fade.hide()
	_town.squalls.film_frame(_at() / _tour.RATE)
	if cinema:
		_screen.draw_frame()
	if _look.moved and (_screen.bar if cinema else _bar).explore.disabled:
		_second = -1


func replay() -> void:
	if _phase == Phase.RUN:
		_again = true
		_enter(Phase.LEAVE)


func skip() -> void:
	if _phase in [Phase.ENTER, Phase.FIRST_PICTURE]:
		stop()   # nothing has been shown yet, so there is nothing to fade
	elif _phase == Phase.RUN:
		_enter(Phase.LEAVE)
	elif _phase == Phase.LEAVE:
		_again = false


# Hand the town back at once.
func stop() -> void:
	if running():
		_give_back()
		_settle()


# moved: the headset put its own centre somewhere new, which also moves you in the town.
func recenter(moved := false) -> void:
	_moved = _moved or moved
	if cinema and _phase in [Phase.FIRST_PICTURE, Phase.RUN, Phase.LEAVE]:
		_screen.recenter()
		_wake()
		if moved:   # the headset tells where your head is now a moment later
			await get_tree().process_frame
			await get_tree().process_frame
			if _screen.visible:
				_screen.recenter()


func _choose(what: StringName) -> void:
	match what:
		&"pause": pause(not paused)
		&"seasons": toggle_picker()
		&"explore": explore()
		&"replay": replay()
		&"recenter": recenter()
		&"ride": _change(true)
		&"screen": _change(false)
		&"skip": skip()


# True when the film took the key.
func key(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo:
		return false
	if event.keycode == KEY_F9 and not (_tour.active and not running()):
		if running():
			skip()
		else:
			start()
		return true
	if not running():
		return false
	match event.keycode:
		KEY_ESCAPE:
			if _picking:
				toggle_picker()
			elif _look.moved:
				explore()
			else:
				skip()
		KEY_F10: toggle_picker()
		KEY_F: explore()
		KEY_H:
			if paused and not cinema and not _picking:
				_hidden = not _hidden
				_wake()
		KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7:
			if _phase == Phase.RUN:
				_town._input(event)
		KEY_SPACE: pause(not paused)
		KEY_R: replay()
	return true


func _input(event: InputEvent) -> void:
	if not event is InputEventMouse or not running() or cinema:
		return
	_wake()
	if not paused:
		return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var over_bar := _bar.visible and _bar.get_global_rect().has_point(event.position)
		var over_picker := _picking and _picker.get_global_rect().has_point(event.position)
		_look.dragging = event.pressed and not over_bar and not over_picker
	elif event is InputEventMouseMotion and _look.dragging:
		_look.turn(_tour.camera, event.relative * Vector2(.003, -.003))
		_redraw()


func _right(button: String, down: bool) -> void:
	if not running() or not cinema:
		return
	if button == "trigger_click":
		_screen.press(down)
		_wake()
	elif down and button == "ax_button":
		pause(not paused)
	elif down and button == "by_button":
		if _picking:
			toggle_picker()
		elif _look.moved:
			explore()
		else:
			skip()


func _left(button: String) -> void:
	if not running() or not cinema:
		return
	if button == "ax_button":
		recenter()
	elif button == "by_button":
		toggle_picker()
	elif button == "menu_button":
		skip()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not cinema:
		_look.dragging = false
		_hidden = false
		pause(true)


# ---------- the sound ----------

# Select one recording before starting a worker. A remix can substitute a
# private track without adding another player, clock or pause control.
func _select_track() -> Media.Ahead:
	var preset: String = "" if _classic else _town.seasons.current_preset()
	if not preset.is_empty():
		var folder := Media.folder("opening")
		for kind: String in Media.AUDIO_EXTENSIONS:
			var path := folder.path_join(preset + "." + kind)
			if FileAccess.file_exists(path):
				return Media.Ahead.new(path)
	return _find_track()


# The regular recording starts on the film's first frame.
func _find_track() -> Media.Ahead:
	for title: String in ["intro", "soundtrack"]:
		for kind: String in Media.AUDIO_EXTENSIONS:
			var path := Media.folder("opening").path_join(title + "." + kind)
			if FileAccess.file_exists(path):
				return Media.Ahead.new(path)
	return null


func _take_track() -> AudioStream:
	if not _track:
		return null
	var audio := _track.take()
	if _track.path.get_file() == "soundtrack.wav" and (not audio or absf(audio.get_length() * _tour.RATE - _tour.FRAMES) > 0.5):
		push_warning("Opening audio skipped. Use a WAV cut to the length of the tour.")
		audio = null
	_track = null
	if audio is AudioStreamWAV:
		audio.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return audio


# The last mix can predate play(), then the player can report a whole
# buffer at once. Catch up by up to 125 ms over the half-second fade.
# After that the soundtrack leads normally, including after a pause.
static func _mix_position(position: float, since_mix: float, running_for: float) -> float:
	var mixed := position + since_mix
	return minf(mixed, running_for * 1.25) if running_for < LIGHTS else mixed


# The sound leads, since the ear notices a gap before the eye does. Without it, or once it has ended,
# the film keeps its own time. The film never steps back.
func _advance(dt: float) -> void:
	var next := seconds + minf(dt, 0.1)
	if _music.playing:
		var heard := _mix_position(_music.get_playback_position(), AudioServer.get_time_since_last_mix(), _ran) - _late
		var gap := heard - next
		if _resuming:
			# Audio pauses on a mix boundary. Rejoin it once, holding the paused
			# picture until the speakers catch up if the buffer ended early.
			_resuming = heard < seconds
			next = heard
		else:
			# Close a small gap gently: the mixer reports in steps, which would show as a tremble.
			next += gap if absf(gap) > 0.08 else gap * minf(1.0, dt * 4.0)
			# Bound the accumulated audio offset across short successive pauses.
			next = clampf(next, heard - SYNC_WINDOW, heard + SYNC_WINDOW)
	seconds = maxf(seconds, next)


# ---------- the running order ----------

func _enter(phase: Phase) -> void:
	if phase == Phase.LEAVE:
		_clear_controls()
	_phase = phase
	_age = 0.0
	_ran = 0.0
	_fresh = true
	set_process(true)


func _process(dt: float) -> void:
	if _notice.visible:
		_notice_left -= dt
		if _notice_left <= 0.0:
			_notice.hide()
	if _fresh:
		dt = 0.0
		_fresh = false
	_age += dt
	_ran += dt
	match _phase:
		Phase.REST:
			set_process(_notice.visible)
		Phase.ENTER:
			var u := smoothstep(0.0, DIM, _age)
			_shade(u)
			if not cinema:
				var eye: Transform3D = _tour._return_camera.global_transform
				_tour.camera.global_basis = eye.basis * Basis(Vector3.RIGHT, TILT * u * u)
			if _age >= DIM:
				_raise_curtain()
		Phase.FIRST_PICTURE:
			# Frame zero has now drawn behind black. The first draw of a new
			# viewport can take several film frames on a cold start.
			if _music.stream:
				_music.play()
			_enter(Phase.RUN)
		Phase.RUN:
			_shade(1.0 - smoothstep(0.0, LIGHTS, _age))
			if not paused:
				_advance(dt)
				if seconds >= length():
					_enter(Phase.LEAVE)
				else:
					_show_frame()
			elif cinema and ride:
				if _ride.drift(dt, _look):
					_redraw()
			elif _look.step(_tour.camera, _town.player, cinema, dt):
				_redraw()
			_step_bar(dt)
		Phase.LEAVE:
			var u := smoothstep(0.0, LIGHTS, _age)
			_shade(u)
			_music.volume_db = LOUD + linear_to_db(maxf(0.001, 1.0 - u))
			_ambience.fade(1.0 - u)
			if _age >= LIGHTS:
				if _again:
					_roll()
				else:
					_give_back()
					_enter(Phase.RETURN)
		Phase.RETURN:
			_shade(1.0 - smoothstep(0.0, LIGHTS, _age))
			if _age >= LIGHTS:
				_settle()


# Behind the black: the slow work of the change.
func _raise_curtain() -> void:
	_town.seasons.begin_film(_classic)
	_tour.lay_tracks()
	if cinema:
		_open_screen()
	_town.house.view.set_window_tiers("film")
	_music.stream = _take_track()
	# Let the recording supply its own street and room sounds.
	if _music.stream and not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_solo(_mix, true)
	_late = AudioServer.get_output_latency()
	_roll()


# From the first frame.
func _roll() -> void:
	_again = false
	_resuming = false
	paused = false
	_look.reset(_tour.camera)
	seconds = 0.0
	_frame = -1
	_tour._previous = -1
	_start_bed()
	_show_frame()
	_music.stop()
	_music.stream_paused = false
	_music.volume_db = LOUD
	_enter(Phase.FIRST_PICTURE)
	_fit()
	_wake()


# A window shows every moment of the film, and so does the ride. The headset's screen has the film's own
# 24 frames a second, so the town is drawn no more often than that.
func _show_frame() -> void:
	var at: float = seconds * _tour.RATE
	if cinema and not ride:
		var whole := floori(at)
		if whole == _frame:
			return
		_frame = whole
		at = whole
		_screen.draw_frame()
	_tour.pose(at)
	if cinema:
		_screen.follow(at)
	_town.squalls.film_frame(at / _tour.RATE)
	_ambience.frame(at / _tour.RATE, _tour.camera.global_position)


# Still dark, or never darkened: everything back in its place.
# A view you flew to stays until the picture is dark.
func _clear_controls() -> void:
	_look.dragging = false
	_hidden = false
	_picking = false
	_picker.hide()
	_bar.hide()
	if cinema and _screen:
		_screen.show_picker(false)
		_screen.show_bar(false)


func _give_back() -> void:
	_clear_controls()
	_look.reset(_tour.camera)
	_ambience.stop()
	_music.stop()
	_music.stream_paused = false
	_music.stream = null
	AudioServer.set_bus_solo(_mix, false)
	if _track:
		_track.take()   # a worker's task must be waited for
		_track = null
	paused = false
	_town.seasons.end_film()
	if _screen and _screen.visible:
		_close_screen()
	_tour.close()
	_bar.hide()
	if Input.mouse_mode != _cursor:
		Input.mouse_mode = _cursor
	# A menu button still held down would open the settings.
	_town._menu_was_down = _town.player.left.is_button_pressed("menu_button")
	get_tree().paused = false
	if _moved:
		_put_back()
	_town.house.view.process_mode = PROCESS_MODE_INHERIT


# The headset's centre is somewhere else now. Your eyes go back to where they were.
func _put_back() -> void:
	var player: XROrigin3D = _town.player
	var eye: Transform3D = player.head.global_transform
	var turn := Basis(Vector3.UP, player.global_rotation.y + _yaw - atan2(eye.basis.z.x, eye.basis.z.z))
	var at: Vector3 = (player.seat_eye if player.seated else _eyes) - turn * player.head.position
	if not player.seated:
		at.y = player.global_position.y
	player.global_transform = Transform3D(turn, at)
	player.moved_at = Engine.get_physics_frames()


func _settle() -> void:
	_phase = Phase.REST
	_shade(0.0)
	_town.player.head.get_node("Fade").process_mode = PROCESS_MODE_INHERIT


func _shade(level: float) -> void:
	if cinema:
		_screen.fade(level)
	else:
		_matte.color.a = level


# ---------- what is written over it ----------

func _wake() -> void:
	_shown = LINGER
	_second = -1


func _step_bar(dt: float) -> void:
	if cinema and _screen.point(_town.player.pointer.get_node("RayCast").global_transform):
		_shown = maxf(_shown, 0.8)
	if not paused and not _picking:
		_shown -= dt
	var on := not _hidden and (_shown > 0.0 or paused or _picking)
	var bar := _screen.bar if cinema else _bar
	if cinema:
		_screen.show_bar(on)
	else:
		_bar.visible = on
		_bar.modulate.a = 1.0 if paused or _picking else clampf(_shown * 4.0, 0.0, 1.0)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_HIDDEN
	if on and _second != int(seconds * 4.0):
		_second = int(seconds * 4.0)
		bar.show_time(seconds, length(), paused)
		bar.controls(paused, _look.moved, _picking, cinema)
		if cinema:
			_screen.draw_bar()


func _fit() -> void:
	if cinema:
		return
	_place(_bar, 0.58, 0.966)
	var view := get_viewport().get_visible_rect().size
	var extent := _picker.custom_minimum_size
	var reserve := _bar.position.y - 32
	var factor := minf(minf((view.x - 32) / extent.x, reserve / extent.y), maxf(.43, view.x / 2290))
	_picker.scale = Vector2.ONE * maxf(factor, .01)
	_picker.position = Vector2(view.x - extent.x * _picker.scale.x - 18, 16)


# In the middle, standing on a line `foot` of the way down, in step with the window's size.
func _place(item: Control, share: float, foot: float) -> void:
	var window := item.get_viewport_rect().size
	var scale := minf(share * minf(window.y / 900.0, window.x / 1440.0), 2.0)
	item.scale = Vector2.ONE * minf((window.x - 32.0) / maxf(item.size.x, 1.0), maxf(scale, .42))
	item.position = Vector2((window.x - item.size.x * item.scale.x) * 0.5, window.y * foot - item.size.y * item.scale.y)


func _say(text: String) -> void:
	if _town.menu.visible:
		_town.panel.say(text)
	elif not cinema:
		_notice.visible = not text.is_empty()
		if _notice.visible:
			_notice.text = text
			_notice.reset_size()
			_notice_left = LINGER
			_place(_notice, 1.0, 0.8)
			set_process(true)
