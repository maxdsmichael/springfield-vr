extends Node
## "Picture detail" in the settings panel (town/picture_detail.gd): the town shows the row, each step leaves out what it
## should, and High gives back the town as it was made, also after lightning, another hour and tidying.

var app: Node
var checks := 0
var failures := 0


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("  ok   " if ok else "  FAIL ", what)


# One press of the row's right arrow, as the laser makes it.
func _press() -> void:
	app.panel._arrows.detail[1].pressed.emit()


# All that a step may change. What only the drawing knows (the size of the shadow picture and how softly it is read)
# cannot be asked for.
func _picture() -> Dictionary:
	var sun: DirectionalLight3D = app.sun
	return {"size": get_viewport().scaling_3d_scale, "shade": app._env.ssao_enabled, "glow": app._env.glow_enabled, "mirrors": app.mirrors._every,
		"sun": [sun.shadow_enabled, sun.directional_shadow_mode, sun.directional_shadow_split_1, sun.directional_shadow_split_2,
			sun.directional_shadow_split_3, sun.directional_shadow_max_distance, sun.directional_shadow_blend_splits,
			sun.shadow_bias, sun.shadow_normal_bias, sun.shadow_blur]}


func run(the_app: Node) -> void:
	app = the_app
	Settings.file = "user://test-picture-detail.cfg"
	app.settings.reset("detail")
	app.picture.apply()
	app._env.ssao_enabled = true       # only a window draws it, so say here that the town has it
	app.picture._shade = true
	app.seasons._scene("day", "summer", "clear")
	var made := _picture()
	var panel: Menu = app.panel

	_check(Settings.OPTIONS.filter(func(o: Dictionary) -> bool: return o.key == "detail")[0].default == 0, "everybody starts with High")
	app._show_menu(true)
	panel.show_tab("Picture & sound")
	for i in 4:
		await get_tree().process_frame
	var screen := Rect2(Vector2.ZERO, Menu.SIZE).grow(-8)
	var out := panel.find_children("*", "Control", true, false).filter(func(c: Control) -> bool:
		return (c is Button or c is Label) and c.is_visible_in_tree() and not screen.encloses(c.get_global_rect()))
	_check(panel.values.detail.is_visible_in_tree() and panel.values.detail.text == "High" and out.is_empty(), "the panel shows the row, and its page still fits")
	var tip: Label = panel._tips.detail
	_check(tip.get_minimum_size().x <= tip.size.x, "the help line fits its place")

	_press()
	var medium := _picture()
	_check(panel.values.detail.text == "Medium" and is_equal_approx(medium.size, .85) and not medium.shade, "Medium draws a smaller picture without contact shade")
	_check(medium.sun == made.sun and medium.glow == made.glow, "and leaves the sun's shadow maps and the glow alone")
	_check(made.mirrors == 1 and medium.mirrors == 2, "a car's mirrors take a picture in every second frame")

	_press()
	var low := _picture()
	var sun: DirectionalLight3D = app.sun
	_check(low.mirrors == 0, "a car has still mirrors")
	_check(panel.values.detail.text == "Low" and is_equal_approx(low.size, .7) and not low.shade, "Low draws a smaller one still")
	_check(sun.shadow_enabled and sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			and is_equal_approx(sun.directional_shadow_max_distance, 62.0) and is_equal_approx(sun.directional_shadow_split_1, .15), "its sun has two shadow maps up to 62 m")

	# Whoever sets the same things afterwards must not set them back.
	app.light.flash(1.0, Vector2(1, 0))
	app.light.flash(0.0, Vector2(1, 0))
	_check(_picture().sun == low.sun, "after a flash of lightning the sun has the shadow maps of Low again")
	app.house.set_time_of_day("night")
	app.house.set_time_of_day("day")
	app.tidy()
	app._apply_settings()
	_check(app.settings.value("detail") == "low" and _picture().sun == low.sun and not app._env.ssao_enabled, "night and day, tidying and another setting leave Low as it is")
	app._show_menu(false)
	_check(Settings.new().value("detail") == "low", "the choice is saved")

	# A headset: one step of the physics to a picture on Low, two on the others.
	var steps := Engine.physics_ticks_per_second
	var got := []
	for go in 3:
		for rate: float in [72.0, 89.99, 0.0]:
			app._pc_rate(rate)
			got.append(Engine.physics_ticks_per_second)
		app.settings.step("detail", 1)
	_check(got == [72, 90, 180, 144, 180, 180, 144, 180, 180], "steps a second at 72 Hz, 90 Hz and an unknown rate, on Low, High and Medium: %s" % [got])
	var bell: Node = app.house.find_children("*", "Node", true, false).filter(func(n: Node) -> bool: return "_stuck_until" in n)[0]
	Engine.physics_ticks_per_second = steps
	var clock: float = bell._now()
	Engine.physics_ticks_per_second = steps / 2
	_check(absf(bell._now() - clock) < .1, "the doorbell's clock does not jump when the steps a second change")
	Engine.physics_ticks_per_second = steps

	_check(app.settings.value("detail") == "low", "back on Low")
	_press()
	var back := _picture()
	for key: String in made:
		_check(back[key] == made[key], "High gives back the %s as it was made: %s" % [key, back[key]])
	DirAccess.remove_absolute(Settings.file)

	print("PICTURE DETAIL: %d checks, %d fail" % [checks, failures])
	get_tree().quit(1 if failures else 0)
	await get_tree().create_timer(60).timeout
