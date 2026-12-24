# Springfield VR: walk around the house in VR. This scene wires the pieces together:
#   player.gd    you (headset, hands, body), from Godot XR Tools
#   house.gd     the rooms built by tools/build.py, their collision, outlines and prop behaviours
#   settings.gd  what the settings panel changes, saved between launches
#   menu.gd      the settings panel itself
#   lib/doorways.gd  "Doors: all open" in the settings
#   _set_lights      "Lights: all off" in the settings
# Controls: left stick walks, right stick turns, the left menu button opens the settings panel (point
# with the right hand, pull the trigger), hold Y for one second to go back to the start.
extends Node3D

signal player_positioned   # both startup spawns are over, including the one after tracking settles

const RESET_HOLD := 1.0          # seconds Y must be held, so a stray press doesn't send you back
const HEIGHT_TRACK_SECONDS := 2.0 # seconds the open menu rides up or down with you after a height step
# 2016 by 2112 pixels per eye on Quest 3. Limit distant work to keep nearby ink
# and text sharp (docs/decisions.md R10). PC VR keeps its runtime's own size.
const EYE_SCALE := 1.2

var settings := Settings.new()
var house := House.new()
var weather := preload("res://lib/weather.gd").new()
var player := Player.new()
var grabber := HandGrabber.new()   # decides what each hand holds (docs/interactions.md)
var doorways := Doorways.new()     # opens and shuts every door in a doorway, for the settings
var perf_hud := PerfHud.new()      # view-space VR performance HUD + rolling frame-spike file logger
var menu: XRToolsViewport2DIn3D
var panel: Control        # the menu.tscn instance inside `menu`
var _reset_held := 0.0
var _menu_was_down := false
var _guide_visited := false
var _menu_player_y := 0.0
var _height_track_left := 0.0
var _slowest_frame := 0.0
var _env: Environment
var sun: DirectionalLight3D
var _start_at_tv := false
var _time_applied := ""   # the Time of day setting the house was last set to (_apply_settings),
var _time_mode := ""      # and the house's mode and hour just after
var _time_hour := 0.0
var _ink_applied := Vector2(-1, -1)

# Behaviours read these, and `grabber`.
var head: XRCamera3D:
	get: return player.head
var hands: Array[XRController3D]:
	get: return player.hands


func _ready() -> void:
	process_physics_priority = 1   # after XRToolsPlayerBody moves XROrigin3D, so the open menu follows height steps in the same tick
	var xr := XRServer.find_interface("OpenXR")
	if xr and xr.is_initialized():
		get_viewport().use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)   # the headset paces frames
		_configure_quest_xr(xr)
	else:
		push_warning("OpenXR not initialised; running flat")
	_lights()
	add_child(house)
	player.build(house.ink_material, grabber)
	add_child(player)
	player.grabber = grabber
	grabber.hands = player.hands
	PushButton.hands = player.hands
	PushButton.grabber = grabber
	add_child(grabber)
	house.build(self)
	add_child(weather)
	weather.setup(self)
	add_child(house.wheel_marks)
	house.wheel_marks.setup(self)
	doorways.you = player.body
	add_child(doorways)
	doorways.find(house)
	if settings.value("doors") == "open":
		doorways.set_all(true, true)
	if settings.value("lights") == "off":
		_set_lights(false)
	var cmd_args := OS.get_cmdline_user_args()
	var is_test_or_shot := ("--shot" in cmd_args) or ("--run-shot-script" in cmd_args) or (get_parent() != get_tree().root)
	player.head.add_child(perf_hud)
	# Preserve the last walk when the bench or a test is launched.
	var tour := "--bench" in cmd_args or FileAccess.file_exists(Media.quest_dir() + "bench")
	var walk := (OS.has_feature("android") or (Settings.pc_detail and get_viewport().use_xr)) and not tour and not is_test_or_shot
	_start_at_tv = Settings.pc_detail and "--start-tv" in cmd_args and house.has_node("tv-room") and not tour
	perf_hud.setup(self, walk, (Media.diagnostics and not is_test_or_shot and not tour) or "--perf-log" in cmd_args)
	_build_menu()
	_apply_settings()
	if get_viewport().use_xr and not is_test_or_shot:
		panel.warm_pages()
	_next_midnight()
	player.floor_countdown.connect(panel.floor_countdown)
	player.floor_found.connect(func(message: String, measured: bool):
		panel.say(message)
		if measured:
			_height_track_left = HEIGHT_TRACK_SECONDS
			_apply_settings()
			settings.save())
	# Head tracking isn't live on the first frames, so place the player now and again a second later.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_spawn()
	if xr:
		xr.pose_recentered.connect(_recentred)
	await get_tree().create_timer(1.0).timeout
	_spawn()
	_start_at_tv = false   # subsequent resets still take you to the usual start
	player_positioned.emit()
	_dev_shot()
	if tour:
		add_child(load("res://tests/bench.gd").new())   # the benchmark tour: tests/bench.gd
	elif get_viewport().use_xr and not is_test_or_shot and not settings.welcomed and not menu.visible:
		# Wait for tracking and the last spawn before anchoring a panel in the room.
		if house.layout.get("rooms", {}).has("front-porch"):
			_show_menu(true, true)


# Looking at the app without a headset: a picture from any spot, then quit. Points are in house
# coordinates (x east, y north, z up), like a room spec's cameras.
#   godot --xr-mode off --path godot -- --shot C:/somewhere/shot.png --eye 1.5,0.6,1.6 --look 1.5,3,1 [--open] [--taps] [--after 2]
# With no --eye, the eye is at the start, at standing eye height. With no --look, it looks ahead the way you start facing.
# --open swings every hinged thing to 60 degrees first, and pulls every drawer most of the way out. --doors
# opens every door in a doorway, as "Doors: all open" does. --taps turns every tap on. --after waits that many seconds.
# --only "west drawer 2" with --open opens only the parts with that in their name: one drawer of a chest, to see into it.
# --hold 5.6,4.3,1 puts the right hand at that point and squeezes, so it takes what is there. Its fingers point
# north and its palm faces west; --turn 90,0,0 turns it first (degrees: to its left, nose up, rolled).
# --hand 1.5,1.4,1.93 puts the right hand there open instead, its index fingertip on that point: a button or a
# pull chain the fingertip is in is pushed, and stays pushed for the picture. --turn turns it too.
# --to 5.6,4.6,1 then moves the hand there over a second: a hand through a curtain.
# --menu opens the settings panel where the headset would put it for an eye at --eye looking toward --look.
# --hover 0.9,0.3 points the right hand's laser at that spot on it (0 to 1 across, 0 to 1 down), so the
# shot shows the laser and what it lights up. --near 0.5 takes the picture from that many metres in front of
# the panel, straight on. --panel C:/somewhere/panel.png also saves the panel's own flat picture.
# --sit 3.7,1.25,0.3 sits you on the seat nearest that point (behaviours/couch.gd), and the picture is from your
# eyes there, looking at --look if given. Leave out --eye, and give --after 2 or more for the fade. Given
# before --sit, --hold takes its thing first and you sit with it in your hand; given after, you sit, then
# take it. --pull pulls the right hand's trigger once (after --to), as if to press what it holds: a remote's power.
func _dev_shot() -> void:
	var args := OS.get_cmdline_user_args()
	if "--run-shot-script" in args:
		var runner: Node = load(args[args.find("--run-shot-script") + 1]).new()
		add_child(runner)
		await runner.run(self)
		# A test that failed has already asked to quit with its own code. Quitting again in the same
		# frame would report success, so only a test that did not ask gets as far as this.
		await get_tree().process_frame
		await get_tree().process_frame
		get_tree().quit()
		return
	if not "--shot" in args:
		return
	var value := func(key: String) -> String: return args[args.find(key) + 1]
	var point := func(key: String) -> Vector3:
		var v: PackedFloat64Array = value.call(key).split_floats(",")
		return Vector3(v[0], v[2], -v[1])
	if "--open" in args:
		var only: String = value.call("--only") if "--only" in args else ""
		for h in get_tree().get_nodes_in_group(Holdable.GROUP):
			if only != "" and not only in String(h.part.name):
				continue
			if h is Hinge:
				h.set_angle(deg_to_rad(60.0))
			elif h is Slide:
				h.set_offset(h.high * 0.8)
			elif h is Spin:   # a wheel, a fan: set going, so the picture shows it turned
				h.spin_at(6.0)
	if "--doors" in args:
		doorways.set_all(true, true)
	if "--time" in args:
		var sky := house.set_time_of_day(value.call("--time"))
		if _env:
			_env.background_color = sky
	if "--weather" in args or "--season" in args:
		weather.configure(value.call("--weather") if "--weather" in args else weather.mode,
				value.call("--season") if "--season" in args else settings.season())
	if "--taps" in args:
		for b in house.behaviours:
			if b.has_method("run"):
				b.run(true)
	var sit_first: bool = "--sit" in args and not ("--hold" in args and args.find("--hold") < args.find("--sit"))
	if sit_first:
		await _shot_sit(point.call("--sit"))
	var turn: PackedFloat64Array = value.call("--turn").split_floats(",") if "--turn" in args else PackedFloat64Array([0, 0, 0])
	var turned := Basis.from_euler(Vector3(deg_to_rad(turn[1]), deg_to_rad(turn[0]), deg_to_rad(turn[2])))
	if "--hold" in args:
		player.right.global_transform = Transform3D(turned, point.call("--hold"))
		await get_tree().create_timer(0.3).timeout   # the hand you see gets there
		grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return c == player.right
		await get_tree().create_timer(0.3).timeout   # it is in the hand
	if "--sit" in args and not sit_first:
		await _shot_sit(point.call("--sit"))
	if "--hand" in args:
		var tip: Vector3 = point.call("--hand")
		player.right.global_transform = Transform3D(turned, tip)
		await get_tree().create_timer(0.3).timeout
		player.right.global_position += tip - Hands.fingertip(player.right)   # the fingertip, not the palm, on the point
		await get_tree().create_timer(0.3).timeout
		PushButton.fake_tips = [[tip, Hands.seen_bone(player.right, "Index_Tip")]]   # nothing tracks the hand, so tell the buttons
	if "--to" in args:
		create_tween().tween_property(player.right, "global_position", point.call("--to"), 1.0)
	if "--pull" in args:   # then the right hand's trigger, once: what it holds does its trigger's work (a remote's power)
		await get_tree().create_timer(1.2 if "--to" in args else 0.2).timeout
		grabber.trigger = func(c: XRController3D) -> bool: return c == player.right
		await get_tree().create_timer(0.2).timeout
		grabber.trigger = Hands.trigger_pulled
	var camera := Camera3D.new()
	add_child(camera)
	var eye: Vector3 = point.call("--eye") if "--eye" in args else house.spawn_at + Vector3(0, Player.EYE_HEIGHT, 0)   # the start, what you see first
	var ahead := Basis(Vector3.UP, house.spawn_yaw) * Vector3(0, -0.35, -1.0)
	camera.look_at_from_position(eye, point.call("--look") if "--look" in args else eye + ahead)
	camera.make_current()
	if "--perf-hud" in args:
		perf_hud.attach_to_camera(camera)
		perf_hud.set_mode(value.call("--perf-hud"))
	if "--menu" in args or "--welcome" in args:
		_show_menu(true, "--welcome" in args)
		_place_menu(camera.global_transform)
		if "--hover" in args:   # the right hand below and to the right of the eye, its laser on that spot
			var f: PackedFloat64Array = value.call("--hover").split_floats(",")
			var spot := menu.global_transform * Vector3((f[0] - 0.5) * menu.screen_size.x, (0.5 - f[1]) * menu.screen_size.y, 0)
			var hand := camera.global_transform * Vector3(0.18, -0.3, -0.3)
			var aim := Transform3D(Basis.looking_at(spot - hand), hand)   # where the laser's own ray should be
			var ray: Node3D = player.pointer.get_node("RayCast")
			player.right.global_transform = aim * (player.right.global_transform.affine_inverse() * ray.global_transform).affine_inverse()
		if "--near" in args:
			camera.look_at_from_position(menu.global_transform * Vector3(0, 0, float(value.call("--near"))), menu.global_position)
	await get_tree().create_timer(float(value.call("--after")) if "--after" in args else 0.5).timeout
	if "--sit" in args:   # from your eyes, wherever sitting put them: looking at --look, or straight ahead
		camera.global_transform = player.head.global_transform
		if "--look" in args:
			camera.look_at(point.call("--look"))
		await get_tree().create_timer(0.3).timeout   # the room view catches up: the camera came from the start, maybe outdoors
	# How much this view costs to draw: draw calls in the last frame, and the rooms drawn.
	print("SHOT draws=%d rooms=%s" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		",".join(house.view.drawn.keys().filter(func(k: String) -> bool: return k.begins_with("room ")).map(func(k: String) -> String: return k.trim_prefix("room ")))])
	get_viewport().get_texture().get_image().save_png(value.call("--shot"))
	if "--panel" in args:
		menu.get_node("Viewport").get_texture().get_image().save_png(value.call("--panel"))
	get_tree().quit()


# Shot mode's --sit: the seat nearest that point (behaviours/couch.gd), taken as a patting hand would.
func _shot_sit(near: Vector3) -> void:
	var seats := get_tree().get_nodes_in_group("seats")
	seats.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(near) < b.global_position.distance_to(near))
	if not seats.is_empty():
		grabber.take(player.left, seats[0].get_meta("seat").holdable)
		grabber.release(player.left)
		await get_tree().create_timer(Player.SIT_FADE * 2.0 + 0.2).timeout   # sat, and the view faded in again


# Holding the Meta button to recentre also puts you back at the start. In a seat it keeps you there: a
# car may be far from the start, and on the move.
func _recentred() -> void:
	if player.seated:
		player.reseat(true)
	else:
		_spawn()


func _spawn() -> void:
	for hand: XRController3D in grabber.holding.keys():
		var held: Holdable = grabber.held(hand)
		if is_instance_valid(held) and held.part.has_meta(ClimbMovement.ANCHOR):
			grabber.release(hand)
	if _start_at_tv:
		var room := house.get_node("tv-room") as Node3D
		player.spawn(room.to_global(Vector3(1.40, 0.0, -2.25)), deg_to_rad(-102.0))
	else:
		player.spawn(house.spawn_at, house.spawn_yaw)
	if menu.visible:
		_place_menu(player.head.global_transform)
	_height_track_left = 0.0
	_menu_player_y = player.global_position.y


# Mostly ambient light so colours stay flat, and a weak sun so walls differ slightly in shade.
func _lights() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.56, 0.79, 0.94)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color.WHITE
	_env.ambient_light_energy = 0.8
	var world := WorldEnvironment.new()
	world.environment = _env
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.light_energy = 0.35
	sun.rotation = Vector3(deg_to_rad(-60), deg_to_rad(30), 0)
	add_child(sun)


# Quest 3 / Meta OpenXR hardware tuning: the eye pictures' size (EYE_SCALE), crisp compositor layer sharpening
# and quality filtering for 2 px cartoon ink lines.
func _configure_quest_xr(xr: XRInterface) -> void:
	if Settings.pc_detail and xr is OpenXRInterface:
		var pc := xr as OpenXRInterface
		get_viewport().msaa_3d = Viewport.MSAA_2X
		pc.session_focussed.connect(_pc_focus.bind(pc))
		pc.refresh_rate_changed.connect(_pc_rate)
		if pc.get_session_state() == OpenXRInterface.SESSION_STATE_FOCUSED:
			_pc_focus(pc)
		else:
			_pc_rate(0.0)
		return
	# OpenXR starts before any scene does, so the size is asked for after the fact. The headset takes it at the
	# next frame it draws (a bigger picture than its swapchain makes a new one), as the benchmark's levels do.
	# Only on a Quest (Android), where it was measured. On PC VR the runtime already picks the size, and SteamVR
	# may have scaled it up for the GPU it found: 1.2 on top of that is 44% more pixels nobody has measured.
	if xr is OpenXRInterface and OS.get_name() == "Android":
		# Four samples pushed the runtime below the requested resolution during
		# busy crossings. Keep the full eye target and use two samples on Quest.
		get_viewport().msaa_3d = Viewport.MSAA_2X
		var headset := xr as OpenXRInterface
		headset.render_target_size_multiplier = EYE_SCALE
		headset.session_focussed.connect(_quest_focus.bind(headset))
		if headset.get_session_state() == OpenXRInterface.SESSION_STATE_FOCUSED:
			_quest_focus(headset)
	if Engine.has_singleton("OpenXRFbCompositionLayerSettingsExtension"):
		var layer_ext: Object = Engine.get_singleton("OpenXRFbCompositionLayerSettingsExtension")
		if layer_ext and layer_ext.call("is_enabled"):
			layer_ext.call("set_projection_layer_sharpening_mode", 2)      # SHARPENING_MODE_QUALITY
			layer_ext.call("set_projection_layer_supersampling_mode", 2)   # SUPERSAMPLING_MODE_QUALITY, as project.godot


# Crossing a doorway wakes several rooms at once. Request sustained CPU
# performance on focus, including after sleep. Leave GPU scheduling to the runtime.
func _quest_focus(headset: OpenXRInterface) -> void:
	headset.set_cpu_level(OpenXRInterface.PERF_SETTINGS_LEVEL_SUSTAINED_HIGH)


func _pc_focus(headset: OpenXRInterface) -> void:
	# Some desktop runtimes only expose the refresh control in their own app.
	var best := 0.0
	for rate: float in headset.get_available_display_refresh_rates():
		if roundi(rate) in [72, 80, 90]:
			best = maxf(best, rate)
	var current := headset.display_refresh_rate
	_pc_rate(current)
	if best > 0.0 and absf(current - best) > 0.5:
		print("PC VR requesting %.2f Hz" % best)
		headset.display_refresh_rate = best


func _pc_rate(rate: float) -> void:
	# Some PC runtimes never report a display rate. Use the target for
	# physics in that case, but leave the measured display rate unknown.
	var target := roundi(rate) if roundi(rate) in [72, 80, 90] else 90
	Engine.max_physics_steps_per_frame = 4
	Engine.physics_ticks_per_second = 2 * target
	print("PC VR runtime reports %.2f Hz" % rate if rate > 0.0 else "PC VR refresh set by the runtime")


func _next_midnight() -> void:
	house.set_moon_date(Time.get_date_dict_from_system())
	var local := Time.get_time_dict_from_system()
	var seconds: int = 86401 - 3600 * local.hour - 60 * local.minute - local.second
	var midnight := get_tree().create_timer(seconds)
	midnight.timeout.connect(func():
		if settings.value("season") == "auto" and settings.season() != weather.season:
			_apply_settings()
		_next_midnight())


func _apply_settings() -> void:
	Water.set_auto_dry(settings.value("spills") == "dry")
	var ink: Array = settings.value("ink")
	# A weather click should not walk the outline of every prop in the house.
	var widths := Vector2(ink[0], ink[1])
	if widths != _ink_applied:
		house.show_ink(widths.x, widths.y)
		_ink_applied = widths
	# Setting the time of day repaints every room in the house, and this runs on every click on the panel
	# and every floor found: only when the setting changed, or the house's time was set some other way.
	var time := String(settings.value("time"))
	var sky: Color
	if time != _time_applied or house.time_of_day != _time_mode or (not house.time_of_day in ["local", "cycle"] and house.solar_hour != _time_hour):
		sky = house.set_time_of_day(time, menu.visible)
		_time_applied = time
		_time_mode = house.time_of_day
		_time_hour = house.solar_hour
	else:
		sky = house._palette_for_hour(house.solar_hour).sky   # what set_time_of_day would give
	if _env:
		_env.background_color = sky
	if settings.value("weather") in Settings.SNOW_LEVELS and settings.season() != "winter":
		settings.reset("weather")
	weather.configure(settings.value("weather"), settings.season())
	grabber.set_grip_mode(String(settings.value("holding")))
	player.apply(settings, ink[0])
	if perf_hud != null:
		perf_hud.set_mode(String(settings.value("perf_hud")))
	panel.refresh(settings)


func _build_menu() -> void:
	# XR Tools binds the live texture once the viewport is in the tree. Leave its
	# screen bare until then to avoid sampling an unbound placeholder on startup.
	menu = preload("res://menu_screen.tscn").instantiate()
	# 1.2 m wide, a metre away: about 62 degrees of your view across, so all of it is in sight at once,
	# and its text is big. 1200 pixels a metre is about as sharp as the headset shows at that distance.
	menu.viewport_size = Menu.SIZE
	menu.screen_size = Vector2(1.2, 1.2 * Menu.SIZE.y / Menu.SIZE.x)
	menu.scene = load("res://menu.tscn")
	menu.update_mode = XRToolsViewport2DIn3D.UpdateMode.UPDATE_ONCE   # drawn again only when it changes (menu.gd _changed)
	var on_top := StandardMaterial3D.new()   # the panel is drawn over the room, so furniture never cuts through it
	on_top.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	on_top.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA   # its corners are round: outside them is clear
	on_top.no_depth_test = true
	on_top.render_priority = 10
	menu.material = on_top
	add_child(menu)
	panel = menu.get_scene_instance()
	var town := Settings.pc_detail and has_meta("town")
	panel.setup(Settings.OPTIONS.filter(func(o: Dictionary) -> bool: return town or not o.has("town")))
	panel.fit_cursor(menu)
	panel.guide_opened.connect(func(): _guide_visited = true)
	panel.changed.connect(func(key: String, by: int):
		player.cancel_finding_floor()
		PerfHud.mark_event("menu_" + key)
		settings.step(key, by)
		panel.say("")
		if key == "floor" or key == "floor_fine":
			_height_track_left = HEIGHT_TRACK_SECONDS
		if key == "doors":   # only when this one changes: other settings leave the doors where they are
			doorways.set_all(settings.value("doors") == "open")
			panel.say("Opening interior doors, including locked ones." if settings.value("doors") == "open" else "Closing interior doors.")
		if key == "lights":   # the same: only when this one changes
			_set_lights(settings.value("lights") == "on")
			panel.say("Every light in the house is on." if settings.value("lights") == "on" else "Every light in the house is off.")
		if key == "weather" and settings.value("weather") == "storm":
			panel.say("Storm brings flashes of lightning and thunder.")
		if key == "weather" and settings.value("weather") == "hurricane":
			panel.say("Lightning flashes. Wind reverses after the eye.")
		if key == "season" and settings.value("season") == "auto":
			panel.say("Auto follows the calendar. It's " + settings.season() + " here.")
		elif key == "season" and settings.season() == "winter":
			panel.say("Try Flurries, Snow or Blizzard under Weather.")
		_apply_settings())
	panel.back_to_start.connect(func():
		_show_menu(false)
		_spawn())
	panel.find_floor.connect(player.start_finding_floor)
	panel.cancel_floor.connect(player.cancel_finding_floor)
	panel.tidy.connect(func():
		tidy()
		panel.say("The house is tidy. Your settings are unchanged."))
	menu.pointer_event.connect(func(event: XRToolsPointerEvent):
		if event.event_type == XRToolsPointerEvent.Type.EXITED:
			panel.pointer_left())
	panel.closed.connect(_show_menu.bind(false))
	menu.visible = false
	menu.enabled = false
	player.pointer.visible = false


# "Tidy the house" on the settings panel: everything let go and put back, then the doors and lights as the
# settings say. The benchmark tour tidies with this too between its detail levels (tests/bench.gd), so each
# level runs in the house a player would have, not one with every light on.
func tidy() -> void:
	grabber.release_all()
	house.tidy()
	weather.leaves.tidy()   # the first scatter and full branches again; does nothing in the gym, which has no leaves
	weather.fall.drive.tidy()
	weather.snow_play.tidy()
	if settings.value("doors") == "open":   # tidying shuts the doors; the setting says open
		doorways.set_all(true, true)
	if settings.value("lights") == "off":   # tidying lights the rooms; the setting says off
		_set_lights(false)


# Every light you can switch, off or on: wall switches, the dimmer, ceiling lamps, the chandelier and the
# lamps by beds and chairs. Each goes through its own behaviour (set_lights), so levers, knobs and bulbs
# look as a hand would have left them, and a resting room (RoomView) is already right when it wakes.
# Not the TV, the stove, the range hood's lamp, the fridge, fire or candles: those aren't room lights.
func _set_lights(on: bool) -> void:
	for b in house.behaviours:
		if b.has_method("set_lights"):
			b.set_lights(on)


func _show_menu(on: bool, guide := false) -> void:
	if not on and menu.visible and _guide_visited:
		settings.welcomed = true
	menu.visible = on
	menu.enabled = on
	player.pointer.enabled = on
	player.refresh_sticks()
	player.pointer.visible = on   # its laser line otherwise stays drawn
	grabber.resting.assign([player.right] if on else [])   # its trigger is choosing in the menu, not grabbing
	if on:
		panel.open(guide)
		_place_menu(player.head.global_transform)
	else:
		panel.pointer_left()
		player.cancel_finding_floor()
		settings.save()


# A metre in front of the eye, a little below it, facing it.
func _place_menu(eye: Transform3D) -> void:
	var ahead := Vector3(-eye.basis.z.x, 0, -eye.basis.z.z).normalized()
	if ahead.is_zero_approx():
		ahead = -player.global_basis.z
	menu.global_position = eye.origin + ahead - Vector3(0, 0.15, 0)
	menu.look_at(eye.origin, Vector3.UP, true)
	_menu_player_y = player.global_position.y


func _physics_process(dt: float) -> void:
	var now_y := player.global_position.y
	var dy := now_y - _menu_player_y
	_menu_player_y = now_y
	if _height_track_left <= 0.0:
		return
	_height_track_left = maxf(_height_track_left - dt, 0.0)
	if menu and menu.visible and absf(dy) > 0.00001:
		menu.global_position.y += dy
		var body_node := menu.get_node_or_null("StaticBody3D") as CollisionObject3D
		if body_node:
			body_node.force_update_transform()
		if player.pointer and player.pointer.enabled:
			if player.pointer.last_target == body_node:
				player.pointer.last_collided_at.y += dy
			var ray := player.pointer.get_node_or_null("RayCast") as RayCast3D
			if ray:
				ray.force_raycast_update()


func _process(dt: float) -> void:
	var menu_down := player.left.is_button_pressed("menu_button")
	if menu_down and not _menu_was_down:
		_show_menu(not menu.visible)
	_menu_was_down = menu_down
	_reset_held = _reset_held + dt if player.left.is_button_pressed("by_button") else 0.0
	if _reset_held >= RESET_HOLD:
		_reset_held = -INF   # once per hold
		_spawn()
	player.find_floor(dt, settings)
	if Media.diagnostics:
		_log_performance(dt)


# Once a second in the log (adb logcat on the Quest): tracked heights, frame rate, slowest frame, physics
# cost, and how much is drawn: draw calls, and how many rooms (lib/room_view.gd), and the most the sound
# walls took in a frame, in microseconds (lib/sound_walls.gd). When the frame rate drops, the number that
# grew says where to look.
func _log_performance(dt: float) -> void:
	_slowest_frame = maxf(_slowest_frame, dt)
	if Engine.get_process_frames() % 90 != 0:
		return
	var gpu_ms := perf_hud.gpu_time_ms()
	var gpu_extra := " gpu_ms=%.1f" % gpu_ms if gpu_ms >= 0.0 else ""
	print("POSE head=%.2f left_hand=%.2f right_hand=%.2f fps=%d slowest_ms=%.0f physics_ms=%.1f draws=%d rooms=%d awake=%d sound_us=%d%s" % [
		player.head.position.y, player.left.position.y, player.right.position.y, Engine.get_frames_per_second(),
		_slowest_frame * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		house.view.drawn.keys().filter(func(k: String) -> bool: return k.begins_with("room ")).size(), house.view.awake.size(), house.walls.slowest_us, gpu_extra])
	_slowest_frame = 0.0
	house.walls.slowest_us = 0
