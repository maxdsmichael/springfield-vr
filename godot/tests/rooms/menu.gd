# Not a room: the settings panel (menu.gd) and its "Doors: all open" (lib/doorways.gd). Run by
# tests/test_house.gd with the rooms, or alone with --room menu.
# - Every button is whole on the panel, with room to spare, and every value fits its box.
# - Clicking the Doors arrow swings every doorway door open (a locked one is unlocked first) and the
#   rooms behind them are drawn. Closet doors stay shut, and so does the front door: you open that one
#   yourself, after ringing the bell. The choice is saved.
# - Clicking again shuts them all, except a door a hand holds, which is left alone.
# - A door never swings into you: it stops short.
# - Clicking the Lights arrow switches every room light off, through each one's own behaviour: wall
#   switches turn over, the dimmer turns to its stop, lamps and the chandelier go dark, every room with
#   a light is painted dark, a resting room too, and it is still dark when a hand wakes it. Tidying the
#   house (main.gd tidy, which the benchmark's detail levels use too) leaves them off. Clicking again
#   lights them all.
extends RefCounted

const MARGIN := 8.0   # pixels every button keeps from the panel's edge

var t: Node


func run(test: Node) -> void:
	t = test
	var panel: Menu = t.app.panel
	var visited: bool = t.app._guide_visited
	await panel.warm_pages()
	t.check("warming hidden tabs leaves the welcome and the selected page alone",
		not t.app.menu.visible and panel.current == "House" and panel.pages.House.visible
		and panel.pages.values().filter(func(page: Control) -> bool: return page.visible).size() == 1
		and t.app._guide_visited == visited)
	panel.warm_pages()
	await _welcome()
	t.app._show_menu(true)
	await t._frames(3)
	await _laser()
	await _fits()
	await _tab("Comfort")
	await _turn_speed()
	await _holding_mode()
	await _floor_check()
	await _height_tracks_menu()
	await _tab("Picture & sound")
	await _perf_hud_toggle()
	await _tab("House")
	await _time_of_day()
	await _doors()
	await _lights()
	await _click_row("spills")
	t.app._show_menu(false)
	t.check("automatic drying applies and saves", Water.auto_dry and Settings.new().value("spills") == "dry")
	t.app._show_menu(true)
	await t._frames(3)
	await _click_row("spills")
	t.app._show_menu(false)
	t.check("spills stay until wiped by default", not Water.auto_dry and Settings.new().value("spills") == "stay")
	t.app._show_menu(true)
	await t._frames(3)
	await _house_actions()


func _laser() -> void:
	var panel: Menu = t.app.panel
	var screen := panel.get_viewport()
	var motion := InputEventMouseMotion.new()
	motion.position = panel.tabs.House.get_global_rect().get_center()
	screen.push_input(motion, true)
	await t._frames(4)
	var centre := panel._cursor.position
	motion.position += Vector2(12, 6)
	screen.push_input(motion, true)
	t.check("moving the laser over one button moves the ring without painting the whole menu",
		panel._cursor.visible and panel._cursor.position.is_equal_approx(centre + Vector3(0.010, -0.005, 0)) and panel._redraws == 0)
	panel.pointer_left()
	t.check("leaving the panel hides the laser ring", not panel._cursor.visible)


func _welcome() -> void:
	var app: Node = t.app
	var panel: Menu = app.panel
	app._show_menu(true, true)
	await t._frames(4)
	t.check("the guide opens without moving the player", panel.current == "Controls" and panel.pages.Controls.visible and not app.player.walker.enabled and not app.player.turner.enabled)
	var screen := Rect2(Vector2.ZERO, Menu.SIZE).grow(-MARGIN)
	var sample := Settings.new()
	var tips := []
	for mode in ["grip_latch", "hold_both", "both_latch"]:
		panel.refresh(sample)
		tips.append(panel._holding.text)
		sample.step("holding", 1)
		await t._frames(3)
		var fits := true
		for c: Control in panel.find_children("*", "Control", true, false):
			if (c is Button or c is Label) and c.is_visible_in_tree():
				fits = fits and screen.encloses(c.get_global_rect())
		t.check("the whole guide fits for " + mode, fits)
	t.check("the guide describes the selected grip mode", "Click grip to carry" in tips[0] and "Hold grip or trigger" in tips[1] and "Click grip or trigger" in tips[2])
	app._apply_settings()
	await _tab("Comfort")
	t.check("first visit allows a comfort change before starting", panel.values.turn.is_visible_in_tree() and panel._resume.text == "Start exploring")
	await _tab("Controls")
	await _click_button(panel._resume)
	t.check("Start exploring saves the welcome and restores movement", not app.menu.visible and app.player.walker.enabled and app.player.turner.enabled and Settings.new().welcomed)
	app._show_menu(true)
	await t._frames(3)
	t.check("reopening returns to the last settings tab and offers Resume", panel.current == "Comfort" and panel._resume.text == "Resume")
	app._show_menu(false)
	for key in ["floor", "floor_fine"]:
		sample.step(key, 100)
		var low: float = sample.value(key)
		sample.step(key, 1)
		t.check(key + " stops at the low end", low < 0 and sample.value(key) == low)
		sample.step(key, -100)
		var high: float = sample.value(key)
		sample.step(key, -1)
		t.check(key + " stops at the high end", high > 0 and sample.value(key) == high)


func _tab(tab: String) -> void:
	var panel: Menu = t.app.panel
	await _click_button(panel.tabs[tab])
	await t._frames(3)
	t.check(tab + " is the only page visible", panel.current == tab and panel.pages[tab].is_visible_in_tree()
			and panel.pages.values().filter(func(c: Control) -> bool: return c.is_visible_in_tree()).size() == 1)


func _fits() -> void:
	var panel: Menu = t.app.panel
	var room := Rect2(Vector2.ZERO, Menu.SIZE).grow(-MARGIN)
	var seen := []
	for tab: String in Menu.TABS:
		await _tab(tab)
		var selected: Button = panel.tabs[tab]
		var outline := selected.get_theme_color("font_outline_color")
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			t.check(tab + " label stays legible under the pointer in " + state, selected.get_theme_color(state).get_luminance() > outline.get_luminance() + 0.5)
		var before: Rect2 = panel._resume.get_global_rect()
		panel.say("Floor found. Your view moved up by 12 cm. Use Fine tune for small changes. This line is made long on purpose, to wrap.")
		await t._frames(3)
		t.check(tab + " wraps a two-line message without moving Resume", panel.hint.get_line_count() == 2 and panel._resume.get_global_rect() == before)
		t.check(tab + " fits on the panel", panel.get_combined_minimum_size().x <= Menu.SIZE.x and panel.get_combined_minimum_size().y <= Menu.SIZE.y)
		var buttons := panel.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree())
		var off := []
		for c: Control in panel.find_children("*", "Control", true, false):
			if (c is Button or c is Label) and c.is_visible_in_tree() and not room.encloses(c.get_global_rect()):
				off.append(c.text)
		t.check(tab + " keeps labels and buttons inside the screen (%s)" % [off], off.is_empty())
		var rows := 0
		for o: Dictionary in Settings.OPTIONS:
			var l: Label = panel.values[o.key]
			if not l.is_visible_in_tree():
				continue
			rows += 1
			seen.append(o.key)
			var arrows: Array = panel._arrows[o.key]
			t.check(o.key + " is reachable on its tab with two large targets", tab == o.group and arrows.all(func(b: Button) -> bool:
				return b.is_visible_in_tree() and b.size.x >= 90 and b.size.y >= 90))
			for name: String in o.names:
				panel.show_value(o.key, name)
				var size := l.get_theme_font_size("font_size")
				t.check(o.key + " value fits at a readable size: " + name, size >= 28 and l.get_theme_font("font").get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= l.size.x)
		var extra := 2 + int(panel.can_choose_start) if tab == "House" else (1 if tab == "Comfort" else 0)
		t.check(tab + " only shows its own controls", buttons.size() == Menu.TABS.size() + 1 + rows * 2 + extra)
		t.app._apply_settings()
		panel.say("")
	t.check("all options are available once", seen.size() == Settings.OPTIONS.size() and Settings.OPTIONS.all(func(o: Dictionary) -> bool: return seen.count(o.key) == 1))


func _turn_speed() -> void:
	var panel: Menu = t.app.panel
	await _click_row("turn_speed")
	t.check("snap turning leaves the smooth speed untouched", panel._arrows.turn_speed[1].disabled and t.app.settings.value("turn_speed") == 90)
	await _click_row("turn")
	await _click_row("turn")
	await _click_row("turn_speed")
	t.check("smooth turning enables the speed setting", t.app.settings.value("turn") == "smooth" and t.app.settings.value("turn_speed") == 120)
	await _click_button(panel._arrows.turn_speed[0])
	await _click_row("turn")


func _floor_check() -> void:
	var app: Node = t.app
	var panel: Menu = app.panel
	var player: Player = app.player
	await _click_button(panel._floor)
	t.check("floor measurement can be cancelled", panel._measuring and panel._floor.text == "Cancel floor check")
	await _click_button(panel._floor)
	t.check("Cancel stops measurement", player._find_floor_left == 0 and not panel._measuring)
	await _click_button(panel._floor)
	await _tab("House")
	t.check("changing tabs cannot leave a hidden floor check", player._find_floor_left == 0 and panel._floor.text == "Find my floor")
	await _tab("Comfort")
	await _click_button(panel._floor)
	app._show_menu(false)
	player.find_floor(7.0, app.settings)
	t.check("closing cancels the check without changing height", not panel._measuring and is_zero_approx(app.settings.height_offset()))
	app._show_menu(true)
	await t._frames(3)
	await _click_button(panel._floor)
	player._lowest_controller = Player.CONTROLLER_REST - 0.08
	player.find_floor(7.0, app.settings)
	t.check("the measured correction persists once the countdown finishes", not panel._measuring and is_equal_approx(Settings.new().height_offset(), 0.08)
			and panel.values.floor.text == "Calibrated" and "+8 cm" in panel._tips.floor.text)
	app.settings.floor_measured = 0
	app._apply_settings()
	app.settings.save()


func _house_actions() -> void:
	var panel: Menu = t.app.panel
	var resets := []
	panel.tidy.connect(func(): resets.append(true))
	if panel.can_choose_start:
		await _click_button(panel._next_start)
		t.check("choosing the tavern saves the next start and leaves this session alone",
			Settings.new().start_at_moes and not t.app.house.has_node("moes") and panel._next_start.text == "Start at 742")
		await _click_button(panel._next_start)
		t.check("the next launch can return to the porch", not Settings.new().start_at_moes and panel._next_start.text == "Start at Moe's")
	await _click_button(panel._tidy)
	if panel.can_choose_start:
		t.check("tidy confirmation cannot also change the next destination", panel._next_start.disabled)
	t.check("tidying needs confirmation", resets.is_empty() and panel._tidy.text == "Cancel" and panel._porch.text == "Yes, tidy the house")
	await _click_button(panel._tidy)
	t.check("a double click cancels the reset", resets.is_empty() and not panel._confirming)
	await _click_button(panel._tidy)
	await _tab("Controls")
	await _tab("House")
	t.check("leaving House clears the confirmation", not panel._confirming and panel._porch.text == "Return to porch")
	await _click_button(panel._tidy)
	await _click_button(panel._porch)
	t.check("confirmation tidies exactly once and restores both buttons", resets.size() == 1 and not panel._confirming)
	await _click_button(panel._porch)
	t.check("the porch button exits and leaves the house alone", not t.app.menu.visible and t.app.player.walker.enabled and resets.size() == 1)


# The arrow on a row (`key`), clicked as the laser clicks: a press and a release on the panel.
func _click_row(key: String) -> void:
	var panel: Control = t.app.panel
	var row: Control = panel.values[key].get_parent().get_parent()
	var arrow: Button = row.get_children().filter(func(c: Node) -> bool: return c is Button).back()
	await _click_button(arrow)


func _click_button(button: Button) -> void:
	var at: Vector2 = button.get_global_rect().get_center()
	var viewport: SubViewport = t.app.menu.get_node("Viewport")
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = at
		click.global_position = at
		viewport.push_input(click)
		await t._frames(1)


func _click_doors() -> void:
	await _click_row("doors")


func _holding_mode() -> void:
	var app: Node = t.app
	t.check("the grip latches by default", app.settings.value("holding") == "grip_latch" and app.grabber.grip_mode == "grip_latch")
	await _click_row("holding")
	t.check("holding can switch to holding either button", app.settings.value("holding") == "hold_both" and app.grabber.grip_mode == "hold_both")
	await _click_row("holding")
	t.check("holding can switch to clicking either button", app.settings.value("holding") == "both_latch" and app.grabber.grip_mode == "both_latch")
	await _click_row("holding")
	t.check("cycling the grip setting returns to the default", app.settings.value("holding") == "grip_latch" and app.grabber.grip_mode == "grip_latch")
	app.settings.save()


func _perf_hud_toggle() -> void:
	var app: Node = t.app
	t.check("Dev stats defaults to Off", app.settings.value("perf_hud") == "off" and not app.perf_hud.visible)
	await _click_row("perf_hud")
	t.check("clicking Dev stats turns on Compact view-space HUD", app.settings.value("perf_hud") == "compact" and app.perf_hud.visible and app.perf_hud.mode == "compact")
	await _click_row("perf_hud")
	t.check("clicking Dev stats again switches to Detailed HUD", app.settings.value("perf_hud") == "detailed" and app.perf_hud.visible and app.perf_hud.mode == "detailed")
	await _click_row("perf_hud")
	t.check("clicking Dev stats a third time turns it Off again", app.settings.value("perf_hud") == "off" and not app.perf_hud.visible)
	app.settings.save()


func _aim_laser_at_arrow(key: String, dir: int) -> Vector2:
	var app: Node = t.app
	var row: Control = app.panel.values[key].get_parent().get_parent()
	var arrows := row.get_children().filter(func(c: Node) -> bool: return c is Button)
	var arrow: Button = arrows[0] if dir < 0 else arrows.back()
	var px: Vector2 = arrow.get_global_rect().get_center()
	var uv := Vector2(px.x / Menu.SIZE.x, px.y / Menu.SIZE.y)
	var spot: Vector3 = app.menu.global_transform * Vector3((uv.x - 0.5) * app.menu.screen_size.x, (0.5 - uv.y) * app.menu.screen_size.y, 0.0)
	var hand: Vector3 = app.player.head.global_transform * Vector3(0.18, -0.3, -0.3)
	var aim := Transform3D(Basis.looking_at(spot - hand), hand)
	var ray: RayCast3D = app.player.pointer.get_node("RayCast")
	app.player.right.global_transform = aim * (app.player.right.global_transform.affine_inverse() * ray.global_transform).affine_inverse()
	ray.force_raycast_update()
	await t._frames(2)
	return px


func _pull_laser_trigger() -> void:
	var pointer: XRToolsFunctionPointer = t.app.player.pointer
	pointer._button_pressed()
	await t._frames(2)
	pointer._button_released()
	await t._frames(3)


func _height_tracks_menu() -> void:
	var app: Node = t.app
	app.settings.floor_measured = 0.0
	app.settings.reset("floor")
	app.settings.reset("floor_fine")
	app._apply_settings()
	await t._frames(20)
	app._place_menu(app.player.head.global_transform)
	await t._frames(3)

	var ray: RayCast3D = app.player.pointer.get_node("RayCast")
	var menu_body: Node = app.menu.get_node("StaticBody3D")
	var start_player_y: float = app.player.global_position.y
	var start_menu_y: float = app.menu.global_position.y

	# Aim the right controller's 3D laser ONCE at the "My height" down arrow ('>'), then spam 6 clicks (-60 cm)
	# mid-fall without ever re-aiming the hand in local tracking space.
	var down_px := await _aim_laser_at_arrow("floor", 1)
	for _i in 6:
		await _pull_laser_trigger()
	await t._frames(35)
	ray.force_raycast_update()
	var player_drop: float = app.player.global_position.y - start_player_y
	var menu_drop: float = app.menu.global_position.y - start_menu_y
	var hit_down_px: Vector2 = menu_body.call("global_to_viewport", ray.get_collision_point()) if ray.is_colliding() else Vector2(-999, -999)
	t.check("spamming My height down 6 times with a stationary hand clicks every step to -60 cm (got %s)" % [app.settings.shown("floor")],
			is_equal_approx(float(app.settings.value("floor")), -0.6))
	t.check("the open menu tracks the player's %.2f m height drop 1:1 (menu moved %.2f m, laser drift %.2f px)" % [player_drop, menu_drop, hit_down_px.distance_to(down_px)],
			absf(player_drop + 0.6) < 0.03 and absf(menu_drop - player_drop) < 0.002 and hit_down_px.distance_to(down_px) < 3.0)

	# Aim ONCE at the "My height" up arrow ('<'), then spam 6 clicks (+60 cm) back up to As tracked without re-aiming.
	var up_px := await _aim_laser_at_arrow("floor", -1)
	for _i in 6:
		await _pull_laser_trigger()
	await t._frames(25)
	ray.force_raycast_update()
	var hit_up_px: Vector2 = menu_body.call("global_to_viewport", ray.get_collision_point()) if ray.is_colliding() else Vector2(-999, -999)
	t.check("spamming My height back up 6 times returns to As tracked with the laser still on the arrow (drift %.2f px)" % hit_up_px.distance_to(up_px),
			is_zero_approx(float(app.settings.value("floor"))) and absf((app.menu.global_position.y - start_menu_y) - (app.player.global_position.y - start_player_y)) < 0.002 and hit_up_px.distance_to(up_px) < 3.0)

	# Fine tune arrows track height the same way.
	var fine_up_px := await _aim_laser_at_arrow("floor_fine", -1)
	for _i in 4:
		await _pull_laser_trigger()
	await t._frames(15)
	ray.force_raycast_update()
	var hit_fine_px: Vector2 = menu_body.call("global_to_viewport", ray.get_collision_point()) if ray.is_colliding() else Vector2(-999, -999)
	t.check("spamming Fine tune up 4 times steps to +4 cm without laser drift (%.2f px)" % hit_fine_px.distance_to(fine_up_px),
			is_equal_approx(float(app.settings.value("floor_fine")), 0.04) and hit_fine_px.distance_to(fine_up_px) < 3.0)
	await _aim_laser_at_arrow("floor_fine", 1)
	for _i in 4:
		await _pull_laser_trigger()
	await t._frames(15)
	t.check("spamming Fine tune back down 4 times returns to 0", is_zero_approx(float(app.settings.value("floor_fine"))))
	app.settings.save()


func _time_of_day() -> void:
	var app: Node = t.app
	var porch: Node3D = app.house.get_node("front-porch")
	var porch_mesh: MeshInstance3D = porch.find_child("ground*", true, false)
	if porch_mesh == null:
		porch_mesh = porch.find_children("*", "MeshInstance3D", true, false)[0]
	var porch_mat := porch_mesh.get_surface_override_material(0) as BaseMaterial3D
	var day_col := porch_mat.albedo_color
	await _click_row("time")
	t.check("clicking Time of day steps to Twilight", app.settings.value("time") == "twilight" and app.house.time_of_day == "twilight")
	await _click_row("time")
	t.check("clicking again steps to Night, cooling and darkening the yard",
			app.settings.value("time") == "night" and porch_mat.albedo_color.v < day_col.v * 0.75)
	# Local appliance glow in a dark room at night lifts the room's flat colours.
	var kitchen: Node3D = app.house.get_node("kitchen")
	var kwall: MeshInstance3D = kitchen.find_child("wall*", true, false)
	var kmat := kwall.get_surface_override_material(0) as BaseMaterial3D
	app.house.light(kitchen, false)
	var dark_night := kmat.albedo_color
	app.house.set_glow(kitchen, "fridge", Color(0.18, 0.15, 0.08))
	t.check("an open fridge in a dark kitchen at night warms the room's walls", kmat.albedo_color.r > dark_night.r + 0.10)
	app.house.set_glow(kitchen, "fridge", Color.BLACK)
	app.house.light(kitchen, true)
	await _click_row("time")
	t.check("clicking Time of day steps to Local time", app.settings.value("time") == "local" and app.house.time_of_day == "local")
	await _click_row("time")
	t.check("clicking Time of day steps to 15m cycle", app.settings.value("time") == "cycle" and app.house.time_of_day == "cycle")
	var h_before: float = app.house.solar_hour
	await t._frames(15)
	t.check("the 15m cycle advances the sky's solar hour smoothly", app.house.solar_hour != h_before and not app.house.sky_materials.is_empty())
	await _click_row("time")
	t.check("clicking Time of day again returns to Day", app.settings.value("time") == "day" and porch_mat.albedo_color.is_equal_approx(day_col))
	# Several clicks can arrive before the hidden rooms finish. The latest
	# choice must win, even in a room the player never entered.
	await t._frames(32)
	var settled := kmat.albedo_color
	var caught_up: bool = app.house._repaint_queue.is_empty()
	app.house.set_time_of_day("day")
	t.check("a rapid change of sky leaves no room painted for the previous hour",
		caught_up and kmat.albedo_color.is_equal_approx(settled))
	app.settings.save()


func _doors() -> void:
	var app: Node = t.app
	var doorways: Doorways = app.doorways
	var named := doorways.doors.map(func(d: Door) -> String: return String(d.part.name))
	var closets := ["moving broom closet door", "moving linen closet door west", "moving linen closet door east"]
	var front: Door = t._holdable("front door", "front-hall")
	t.check("10 doors stand in doorways, the basement door among them, and no closet's, nor the front door (%s)" % [named],
			doorways.doors.size() == 10 and "moving basement door" in named and not closets.any(func(c: String) -> bool: return c in named) and front != null and not front in doorways.doors)
	var bathroom: Door = t._holdable("upstairs hall door", "bathroom")
	bathroom.lock.turn_to(bathroom.lock.high)
	t.check("the bathroom door starts locked", bathroom.locked())

	await _click_doors()
	t.check("clicking the Doors arrow chooses All open", app.settings.value("doors") == "open" and app.panel.values["doors"].text == "All open")
	await t._frames(150)
	var shut := doorways.doors.filter(func(d: Door) -> bool: return absf(d.angle() - d.high) > deg_to_rad(2.0))
	t.check("every doorway door swings open to its stop (not: %s)" % [shut.map(func(d: Door) -> String: return String(d.part.name))], shut.is_empty())
	t.check("the locked bathroom door was unlocked and opened", not bathroom.locked() and absf(bathroom.angle() - bathroom.high) < deg_to_rad(2.0))
	var closet_angles := closets.map(func(c: String) -> float: return absf((t._holdable(c) as Door).angle()))
	t.check("closet doors stay shut", closet_angles.all(func(a: float) -> bool: return a < 0.01))
	t.check("the front door stays shut: you open it yourself (%.1f degrees)" % rad_to_deg(front.angle()), absf(front.angle()) < 0.01)
	app.settings.save()
	t.check("the choice is saved for next time", Settings.new().value("doors") == "open")

	# The rooms behind the open doors are drawn: from the upstairs hall, looking along it.
	var view: RoomView = app.house.view
	var camera := Camera3D.new()
	camera.fov = 90.0
	t.add_child(camera)
	camera.make_current()
	camera.look_at_from_position(Vector3(5.0, 4.3, 0.35), Vector3(9.5, 4.0, -0.4))
	await t._frames(3)
	t.check("from the upstairs hall, Bart's room is drawn through his open door", view.drawn.has("room barts-room"))
	app.head.make_current()
	camera.queue_free()

	# A door in a hand is left alone when the rest shut.
	var lisa: Door = t._holdable("upstairs hall door", "lisas-room")
	var knob: Vector3 = lisa.knobs[0].global_position
	await t._go(t.left, knob, 30)
	await t._grip(t.left, true)
	await t._frames(5)
	t.check("a hand takes Lisa's open door by its knob", lisa.holder == t.left)
	var held_at := lisa.angle()
	await _click_doors()
	await t._frames(150)
	t.check("clicking again chooses All shut", app.settings.value("doors") == "shut")
	var open := doorways.doors.filter(func(d: Door) -> bool: return d != lisa and absf(d.angle()) > 0.01)
	t.check("every other doorway door shuts and latches (not: %s)" % [open.map(func(d: Door) -> String: return String(d.part.name))],
			open.is_empty() and doorways.doors.all(func(d: Door) -> bool: return d == lisa or d.body.freeze))
	t.check("the held door is left where the hand has it (%.0f degrees, was %.0f)" % [rad_to_deg(lisa.angle()), rad_to_deg(held_at)],
			absf(lisa.angle() - held_at) < deg_to_rad(3.0) and lisa.holder == t.left)
	t.check("shutting leaves the bathroom door unlocked", not bathroom.locked())
	await t._grip(t.left, false)
	await t._go(t.left, knob + Vector3(0, 0.4, 0), 10)
	await t._go(t.left, Vector3(2, 1.5, -2), 30)
	doorways.set_all(false)
	await t._frames(150)
	t.check("let go, it shuts with the rest", absf(lisa.angle()) < 0.01)

	# Standing in a door's swing, it stops short of you instead of shoving you.
	var maggie: Door = t._holdable("upstairs hall door", "maggies-room")
	var pivot: Vector3 = maggie._pivot
	var middle: Vector3 = maggie.body.global_transform * maggie._box.get_center()
	var spot := pivot + (Basis(maggie._axis, maggie.high * 0.6) * (middle - pivot)) * 1.3
	app.player.spawn(Vector3(spot.x, 2.74, spot.z), 0.0)
	await t._frames(10)
	var stood: Vector3 = app.player.body.global_position
	doorways.set_all(true)
	await t._frames(150)
	t.check("a door you stand in the way of stops short of you (%.0f of %.0f degrees)" % [rad_to_deg(maggie.angle()), rad_to_deg(maggie.high)],
			maggie.angle() > deg_to_rad(10.0) and maggie.angle() < maggie.high * 0.6)
	t.check("and you were not moved", app.player.body.global_position.distance_to(stood) < 0.05)
	doorways.set_all(false, true)
	app.settings.save()   # All shut, as the other tests expect
	app._spawn()
	await t._frames(10)


func _lights() -> void:
	var app: Node = t.app
	var house: House = app.house
	var view: RoomView = house.view
	var lights: Array = house.behaviours.filter(func(b: Node) -> bool: return b.has_method("set_lights"))
	var switches := lights.filter(func(b: Node) -> bool: return "plate" in b)
	var lamps := lights.filter(func(b: Node) -> bool: return "lights_room" in b)
	var dimmers := lights.filter(func(b: Node) -> bool: return "knob" in b)
	var rooms := {}   # every room whose own light a switch, a ceiling lamp or a dimmer works
	for b: Node in switches + dimmers + lamps.filter(func(l: Node) -> bool: return l.lights_room):
		rooms[b.room] = true
	var lamp_lit := func(l: Node) -> bool:   # a lamp's bulb shows lit: its halo, and a bedside lamp's glow in its room
		return l._halos.all(func(h: MeshInstance3D) -> bool: return h.visible) and (l.lights_room or house._room_glows.get(l.room, {}).has("lamp_" + String(l.prop.name)))
	var lamp_dark := func(l: Node) -> bool:
		return l._halos.all(func(h: MeshInstance3D) -> bool: return not h.visible) and not house._room_glows.get(l.room, {}).has("lamp_" + String(l.prop.name))
	t.check("the house has wall switches, lamps, the chandelier and the dimmer to switch (%d switches, %d lamps, %d dimmers)" % [switches.size(), lamps.size(), dimmers.size()],
			switches.size() >= 6 and lamps.size() >= 12 and dimmers.size() == 1 and lamps.any(func(l: Node) -> bool: return String(l.prop.name) == "ceiling chandelier"))
	var was := {}   # how each was, to put back after: the bedside lamps start off
	for b: Node in switches + lamps:
		was[b] = b.on
	var plates := {}
	for s: Node in switches:
		plates[s] = s.plate.global_transform
	view.settle()
	var resting: Node = null   # a wall switch in a room that rests: nobody is near it
	for s: Node in switches:
		if not view.awake.has(String(s.home.name)) and s.home == s.room and not s.can_process():
			resting = s
			break
	t.check("a room with a light switch rests (awake: %s)" % [view.awake.keys()], resting != null)

	await _click_row("lights")
	t.check("clicking the Lights arrow chooses All off", app.settings.value("lights") == "off" and app.panel.values["lights"].text == "All off")
	var lit := switches.filter(func(s: Node) -> bool: return s.on or s.plate.global_transform.is_equal_approx(plates[s])) + lamps.filter(func(l: Node) -> bool: return l.on or not lamp_dark.call(l))
	t.check("every switch turns over and every lamp goes dark (not: %s)" % [lit.map(func(b: Node) -> String: return "%s %s" % [b.room.name, (b.plate if "plate" in b else b.prop).name])], lit.is_empty())
	t.check("the dimmer turns to its off stop", dimmers.all(func(d: Node) -> bool: return d.step == d.STEPS and is_equal_approx(d.knob.angle, d.knob.high)))
	var bright := rooms.keys().filter(func(r: Node3D) -> bool: return house._room_levels.get(r, 1.0) > 0.0)
	t.check("every room with a light is dark (not: %s)" % [bright.map(func(r: Node3D) -> String: return String(r.name))], bright.is_empty() and not rooms.is_empty())
	if resting != null:
		var name := String(resting.room.name)
		t.check("%s went dark while it rested" % name, not view.awake.has(name) and not resting.on and house._room_levels.get(resting.room) == 0.0)
		await t._go(t.left, view._woken[view._number[name]].get_center(), 1)
		await t._frames(2)
		t.check("a hand wakes %s, and it is still dark" % name, view.awake.has(name) and resting.can_process() and not resting.on and house._room_levels.get(resting.room) == 0.0)
		await t._go(t.left, Vector3(2, 1.5, -2), 1)
		await t._frames(2)
	app.settings.save()
	t.check("the choice is saved for next time", Settings.new().value("lights") == "off")
	app.tidy()   # house.tidy() lights every room; the Tidy the menu and the benchmark use puts "All off" back
	await t._frames(2)
	var relit := rooms.keys().filter(func(r: Node3D) -> bool: return house._room_levels.get(r, 1.0) > 0.0)
	t.check("tidying the house leaves every light off, as the setting says (lit: %s)" % [relit.map(func(r: Node3D) -> String: return String(r.name))], relit.is_empty())

	await _click_row("lights")
	t.check("clicking again chooses All on", app.settings.value("lights") == "on")
	var dark := switches.filter(func(s: Node) -> bool: return not s.on or not s.plate.global_transform.is_equal_approx(plates[s])) \
			+ lamps.filter(func(l: Node) -> bool: return l.plugged and not (l.on and lamp_lit.call(l)))
	t.check("every switch turns back and every plugged-in lamp lights (not: %s)" % [dark.map(func(b: Node) -> String: return "%s %s" % [b.room.name, (b.plate if "plate" in b else b.prop).name])], dark.is_empty())
	t.check("the dimmer turns back to full", dimmers.all(func(d: Node) -> bool: return d.step == 0 and is_equal_approx(d.knob.angle, d.knob.low)))
	var dim := rooms.keys().filter(func(r: Node3D) -> bool: return house._room_levels.get(r, 1.0) < 1.0)
	t.check("every room with a light is lit again (not: %s)" % [dim.map(func(r: Node3D) -> String: return String(r.name))], dim.is_empty())
	for b: Node in was:   # the bedside lamps off again, as the other tests expect
		b.set_lights(was[b])
	app.settings.save()
