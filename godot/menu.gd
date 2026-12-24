# The settings panel: an ordinary 2D screen that Godot XR Tools shows in the room (Viewport2Din3D).
# You point at it with the right hand's laser and pull the trigger. main.gd fills it and listens to it.
#
# The look is the cartoon's: a blue sky with soft clouds (shaders/menu_sky.gdshader), chunky yellow
# letters, and boxes and buttons with thick ink outlines and round corners, in the house's own colours
# (docs/style.md). Everything is drawn here in code, with a Theme: no pictures. The tabs come from
# the groups in settings.gd. Switching tabs only changes which controls are visible.
#
# Nothing on it moves by itself (the sky is still, and drawn once into a picture of its own), so it is
# drawn again only when something changes: a button lights up or clicks, or main.gd writes on it (_changed).
# main.gd sets the panel to draw once.
class_name Menu
extends Control

signal changed(key: String, dir: int)   # an arrow was clicked on a row
signal back_to_start                    # "Return to porch" was clicked
signal closed
signal guide_opened
signal cancel_floor
signal find_floor                       # "Find my floor" was clicked
signal tidy                             # put things back after confirmation

const SIZE := Vector2(1440, 1240)   # Keep the same physical size and pixel density on every page.
# A cartoon font to use instead of Godot's own, for example "res://fonts/<name>.ttf" (it must be OFL or
# CC0, with its licence next to it). Empty: Godot's own font, made bolder.
const FONT := ""

# Colours, from docs/style.md: the ink lines, the house's pink, the carpet's teal, the doors' purple,
# the kitchen's orange, and the family's yellow.
const INK := Color("1a1010")
const YELLOW := Color("fed90f")
const PINK := Color("e98fb0")
const TEAL := Color("2f8c74")
const PURPLE := Color("8e63b8")
const ORANGE := Color("e0672b")
const CREAM := Color("fff4d6")      # the boxes
const WHITE := Color("fffdf5")      # what a value is written on
const HOVER := Color("ff9b3d")      # a button the laser is on
const PRESSED := Color("e0672b")    # a button being clicked
const TABS := ["House", "Comfort", "Picture & sound", "Controls"]
const Icon := preload("res://lib/menu_icon.gd")
const TEXT := 38
const SMALL := 30
const ARROW := 90
const VALUE_WIDTH := 288
const VALUE_TEXT := 38
const LINE := 6
const SUBTEXT := Color("56403a")

var hint: Label                         # the line at the bottom; main.gd talks to you through it
var values := {}                        # key -> the Label showing the current choice
var _font: Font
var _cursor: MeshInstance3D   # one ring on the 3D panel, moved without redrawing its texture
var _warming := false
var _redraws := 0                       # frames left to draw the panel again (_changed)
var tabs := {}
var pages := {}
var _nav: HBoxContainer
var current := "House"
var _last_settings := "House"
var _resume: Button
var _tidy: Button
var _porch: Button
var _actions: HBoxContainer   # the big buttons under the House rows
var _floor: Button
var _floor_help: Label
var _confirming := false
var _measuring := false
var _first_visit := false
var _holding: Label
var _tips := {}
var _arrows := {}


func setup(options: Array) -> void:
	_font = font()
	theme = cartoon(_font)
	# The sky is drawn once, into a picture of its own, and the panel shows that picture. Its clouds are
	# sixty round puffs worked out for every pixel: drawn with the panel, they cost the headset a few
	# milliseconds every frame the laser moves over it.
	var sky_screen := SubViewport.new()
	sky_screen.size = Vector2i(SIZE)
	sky_screen.transparent_bg = true   # outside the board's round corners is clear
	sky_screen.gui_disable_input = true
	sky_screen.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(sky_screen)
	var sky := ColorRect.new()
	sky.size = SIZE
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.material = ShaderMaterial.new()
	sky.material.shader = load("res://shaders/menu_sky.gdshader")
	sky.material.set_shader_parameter("size", SIZE)
	sky.material.set_shader_parameter("ink", INK)
	sky_screen.add_child(sky)
	var sky_picture := TextureRect.new()
	sky_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky_picture.texture = sky_screen.get_texture()
	# The picture holds its colours already multiplied by how see-through they are (round corners'
	# soft edges): drawn as such, it comes out as the sky drawn straight onto the panel did.
	sky_picture.material = CanvasItemMaterial.new()
	sky_picture.material.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	add_child(sky_picture)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 38)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 24)
	margin.add_child(page)

	var top := HBoxContainer.new()
	page.add_child(top)
	var title := _label("SPRINGFIELD VR", 76, YELLOW)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_constant_override("outline_size", 26)
	title.add_theme_color_override("font_outline_color", INK)
	title.add_theme_color_override("font_shadow_color", INK)
	title.add_theme_constant_override("shadow_offset_x", 5)
	title.add_theme_constant_override("shadow_offset_y", 8)
	title.add_theme_constant_override("shadow_outline_size", 26)
	top.add_child(title)
	_resume = _button("Resume", func(): closed.emit())
	_resume.custom_minimum_size = Vector2(408, 94)
	_resume.add_theme_font_size_override("font_size", 44)
	_resume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_resume)

	_nav = HBoxContainer.new()
	_nav.add_theme_constant_override("separation", 20)
	page.add_child(_nav)
	for tab: String in TABS:
		var content := _build_guide() if tab == "Controls" else _settings_page(tab, options)
		add_page(tab, content)

	# Reserve both lines so a message cannot shift the targets under the laser.
	var bubble := PanelContainer.new()
	bubble.add_theme_stylebox_override("panel", _box(WHITE, LINE - 1, 28, 0, Vector2(22, 6)))
	bubble.custom_minimum_size.y = 100
	page.add_child(bubble)
	hint = _label("", SMALL, INK)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bubble.add_child(hint)
	show_tab("House")
	_resume.mouse_entered.connect(_changed)
	_resume.mouse_exited.connect(_changed)


# The PC town adds its own page. Keep the standalone panel's four tabs and targets unchanged.
func add_page(tab: String, content: Control) -> void:
	var button := _button(tab, show_tab.bind(tab))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 92
	button.size_flags_stretch_ratio = 1.42 if tab == "Picture & sound" else 1.0
	_nav.add_child(button)
	tabs[tab] = button
	content.hide()
	var page := _nav.get_parent()
	page.add_child(content)
	if hint:
		page.move_child(content, hint.get_parent().get_index())
	pages[tab] = content
	button.mouse_entered.connect(_changed)
	button.mouse_exited.connect(_changed)
	for item: BaseButton in content.find_children("*", "BaseButton", true, false):
		item.mouse_entered.connect(_changed)
		item.mouse_exited.connect(_changed)


func fit_cursor(screen: XRToolsViewport2DIn3D) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * (36.0 * screen.screen_size.x / SIZE.x)
	var ring := ShaderMaterial.new()
	ring.shader = preload("res://shaders/menu_cursor.gdshader")
	ring.render_priority = screen.material.render_priority + 1
	_cursor = MeshInstance3D.new()
	_cursor.name = "LaserRing"
	_cursor.mesh = quad
	_cursor.material_override = ring
	_cursor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cursor.hide()
	screen.add_child(_cursor)


func _settings_page(tab: String, options: Array) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 20)
	var card := PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _box(CREAM, LINE, 34, 7, Vector2(32, 14)))
	page.add_child(card)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	card.add_child(rows)
	for option: Dictionary in options:
		if option.group != tab:
			continue
		if rows.get_child_count():
			var rule := ColorRect.new()
			rule.color = Color("d8bd91")
			rule.custom_minimum_size.y = 3
			rows.add_child(rule)
		rows.add_child(_row(option))
	if tab == "House":
		_actions = HBoxContainer.new()
		_actions.add_theme_constant_override("separation", 24)
		page.add_child(_actions)
		_tidy = _button("Tidy the house", _tidy_pressed)
		_porch = _button("Return to porch", _porch_pressed)
		for button in [_tidy, _porch]:
			button.custom_minimum_size.y = 96
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_actions.add_child(button)
		_tidy.theme_type_variation = "PinkButton"
	elif tab == "Comfort":
		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 22)
		page.add_child(actions)
		var note := PanelContainer.new()
		note.add_theme_stylebox_override("panel", _box(CREAM, LINE, 26, 0, Vector2(18, 6)))
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(note)
		_floor_help = _label(_floor_instructions(), 32, INK)
		_floor_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_floor_help.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		note.add_child(_floor_help)
		_floor = _button("Find my floor", _floor_pressed)
		_floor.custom_minimum_size = Vector2(476, 94)
		actions.add_child(_floor)
	return page


# The town has an opening to play; the house alone does not.
func add_intro(on_press: Callable) -> void:
	var button := _button("Play Intro", on_press)
	button.custom_minimum_size.y = 96
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_entered.connect(_changed)
	button.mouse_exited.connect(_changed)
	_actions.add_child(button)
	_actions.move_child(button, 0)


func open(first_visit: bool) -> void:
	_first_visit = first_visit
	_resume.text = "Start exploring" if first_visit else "Resume"
	show_tab("Controls" if first_visit else _last_settings)


# Prepare text and icon drawing on the hidden panel during XR startup. Never
# visit the guide, change the saved tab or get in the way of an early Menu press.
func warm_pages() -> void:
	_warming = true
	# Let the PC town finish adding its own page before the first hidden draw.
	await get_tree().process_frame
	if not _warming:
		return
	for tab: String in pages:
		if tab == current:
			continue
		_display_page(tab)
		_changed()
		await get_tree().process_frame
		await get_tree().process_frame
		if not _warming:
			return
	_display_page(current)
	_changed()
	_warming = false


func _display_page(tab: String) -> void:
	for name: String in pages:
		pages[name].visible = name == tab
		tabs[name].theme_type_variation = "SelectedTab" if name == tab else "TabButton"


func show_tab(tab: String) -> void:
	_warming = false
	if current == "Comfort" and _measuring:
		cancel_floor.emit()
	_confirm_tidy(false)
	current = tab
	_display_page(tab)
	if tab == "Controls":
		guide_opened.emit()
	else:
		_last_settings = tab
	say("")


# Keep Cancel under the original button. A stray double click must not reset the house.
func _confirm_tidy(on: bool) -> void:
	_confirming = on
	_tidy.text = "Cancel" if on else "Tidy the house"
	_porch.text = "Yes, tidy the house" if on else "Return to porch"


func _step(key: String, dir: int) -> void:
	_confirm_tidy(false)
	changed.emit(key, dir)


func _tidy_pressed() -> void:
	_confirm_tidy(not _confirming)
	say("")


func _porch_pressed() -> void:
	if _confirming:
		_confirm_tidy(false)
		tidy.emit()
	else:
		back_to_start.emit()


func _floor_pressed() -> void:
	if _measuring:
		cancel_floor.emit()
		say("Floor check cancelled. Your height has not changed.")
	else:
		find_floor.emit()


func _floor_instructions() -> String:
	return "Rest a controller on the floor for %d seconds." % Settings.FIND_FLOOR_SECONDS


func floor_countdown(seconds: int) -> void:
	_measuring = seconds > 0
	_floor.text = "Cancel floor check" if _measuring else "Find my floor"
	if _measuring:
		_floor_help.text = "Hold still on the floor…   %d" % seconds
		say("Keep one controller on the floor until the check finishes.")
	else:
		_floor_help.text = _floor_instructions()
		say("")


func _build_guide() -> VBoxContainer:
	var guide := VBoxContainer.new()
	guide.size_flags_vertical = Control.SIZE_EXPAND_FILL
	guide.add_theme_constant_override("separation", 20)
	guide.alignment = BoxContainer.ALIGNMENT_CENTER
	var welcome := PanelContainer.new()
	welcome.add_theme_stylebox_override("panel", _box(CREAM, LINE, 34, 8, Vector2(34, 22)))
	guide.add_child(welcome)
	var first := HBoxContainer.new()
	first.add_theme_constant_override("separation", 34)
	welcome.add_child(first)
	var door := FrontDoor.new()
	door.custom_minimum_size = Vector2(200, 224)
	door.mouse_filter = Control.MOUSE_FILTER_IGNORE
	first.add_child(door)
	var intro := VBoxContainer.new()
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.alignment = BoxContainer.ALIGNMENT_CENTER
	first.add_child(intro)
	intro.add_child(_label("Welcome to Evergreen Terrace", 50, INK))
	_guide_text(intro, "Ring the bell to the right of the door. Hold the side grip on the knob and push inward.")

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 20)
	guide.add_child(grid)
	_guide_text(_guide_box(grid, "Move & turn", TEAL), "Walk with the left stick. Turn with the right. Open Comfort to change how you move.")
	_holding = _guide_text(_guide_box(grid, "Pick things up", PURPLE), "")
	_guide_text(_guide_box(grid, "Use your hands", ORANGE), "Press buttons with a finger. Hold the grip to pull a drawer or turn a faucet.")
	_guide_text(_guide_box(grid, "Find your way", PINK), "Press left Menu to change settings. Hold Y for one second to return to the porch.")
	return guide


func _guide_text(parent: Control, text: String) -> Label:
	var label := _label(text, 36, INK)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _guide_box(grid: GridContainer, heading: String, colour: Color) -> VBoxContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _box(CREAM, LINE, 28, 7, Vector2(26, 13)))
	grid.add_child(card)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	card.add_child(rows)
	var tag := _pill(heading, colour, TEXT)
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rows.add_child(tag)
	return rows


func say(text: String) -> void:
	if _confirming:
		text = "Put loose items back and clear spills? This resets the whole house."
	if text.is_empty():
		text = "Point at Start exploring and pull the right trigger to begin." if _first_visit else "Point with the right controller and pull the trigger. Press left Menu to close."
	hint.text = text
	_changed()


func refresh(settings: Settings) -> void:
	for option: Dictionary in Settings.OPTIONS:
		if not values.has(option.key):   # the town's own row
			continue
		show_value(option.key, settings.shown(option.key))
		for i in 2:
			var disabled := false
			if option.key == "turn_speed":
				disabled = settings.value("turn") != "smooth"
			elif option.key in ["floor", "floor_fine"]:
				disabled = settings.chosen[option.key] == (0 if i == 0 else option.values.size() - 1)
			_arrows[option.key][i].disabled = disabled
	if not is_zero_approx(settings.floor_measured) and is_zero_approx(float(settings.value("floor"))):
		show_value("floor", "Calibrated")
	_tips.floor.text = "10 cm steps. Total adjustment is %+d cm." % roundi(settings.height_offset() * 100.0)
	var smooth: bool = settings.value("turn") == "smooth"
	_tips.turn_speed.text = "How fast you turn with the right stick." if smooth else "Set Turning to Smooth to adjust this."
	values.turn_speed.modulate = Color.WHITE if smooth else Color("ffffff77")
	_tips.season.text = "Auto uses your calendar. It’s %s here." % settings.season() if settings.value("season") == "auto" else "Changes the trees and the yard."
	_tips.weather.text = "Snowed in? Dig out by hand." if settings.season() == "winter" else "Storms flash. Snow needs winter."
	if settings.value("weather") == "hurricane":
		_tips.weather.text = "The eye is calm. Wind returns."
	match settings.value("holding"):
		"hold_both":
			_tips.holding.text = "Hold grip or trigger. Release to drop."
			_holding.text = "Hold grip or trigger to carry. Release to drop. Grip keeps your trigger free."
		"both_latch":
			_tips.holding.text = "Click grip or trigger. Click again to drop."
			_holding.text = "Click grip or trigger to carry. Click again to drop. Grip keeps your trigger free."
		_:
			_tips.holding.text = "Click grip to carry. Click again to drop."
			_holding.text = "Click grip to carry, then again to drop. Pull the trigger to use what you hold."


# Writes a value on its row, smaller if it is too long to fit.
func show_value(key: String, text: String) -> void:
	var l: Label = values[key]
	l.text = text
	var size := VALUE_TEXT
	while size > 18 and _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > VALUE_WIDTH - 10:
		size -= 2
	l.add_theme_font_size_override("font_size", size)
	_changed()


# The laser has left the panel: nothing is under it any more.
func pointer_left() -> void:
	var away := InputEventMouseMotion.new()
	away.position = Vector2(-1000, -1000)
	away.global_position = away.position
	get_viewport().push_input(away)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if _cursor:
			var at: Vector2 = event.position
			_cursor.visible = Rect2(Vector2.ZERO, SIZE).has_point(at)
			var pixel := (_cursor.mesh as QuadMesh).size.x / 36.0
			_cursor.position = Vector3(at.x - SIZE.x * 0.5, SIZE.y * 0.5 - at.y, 0.001) * pixel
	elif event is InputEventMouseButton or event is InputEventKey:
		_changed()


# Something on the panel changed: draw it again, this frame and the next (a new text is laid out a
# frame late). Otherwise the panel's screen keeps its last picture: drawing all 1440 by 1240 pixels,
# with the sky's clouds, every frame costs the headset for nothing.
func _changed() -> void:
	_redraws = 2
	set_process(true)


func _process(_dt: float) -> void:
	var screen := get_viewport() as SubViewport
	if screen and _redraws > 0:
		screen.render_target_update_mode = SubViewport.UPDATE_ONCE
	_redraws -= 1
	if _redraws <= 0:
		set_process(false)


# The font everything is written in: FONT if there is one, otherwise Godot's own, bolder.
static func font() -> Font:
	if FONT != "" and ResourceLoader.exists(FONT):
		return load(FONT)
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_embolden = 0.8
	return f


# ---------- the pieces ----------

# A little porch sign drawn with the same ink as the buttons.
class FrontDoor extends Control:
	func _draw() -> void:
		var ink := Menu.INK
		draw_set_transform(Vector2(0, (size.y - 224) * 0.5))
		draw_rect(Rect2(20, 10, 144, 202), ink)
		draw_rect(Rect2(28, 18, 128, 187), Menu.PINK)
		draw_rect(Rect2(36, 26, 112, 179), ink)
		draw_rect(Rect2(43, 33, 98, 172), Color("b9743e"))
		draw_circle(Vector2(92, 87), 39, ink)
		draw_circle(Vector2(92, 87), 32, Color("9bceeb"))
		draw_rect(Rect2(48, 87, 88, 50), Color("b9743e"))
		draw_line(Vector2(53, 87), Vector2(131, 87), ink, 7)
		draw_circle(Vector2(124, 128), 12, ink)
		draw_circle(Vector2(124, 128), 6, Menu.YELLOW)
		draw_rect(Rect2(172, 96, 26, 46), ink)
		draw_rect(Rect2(177, 101, 16, 36), Menu.YELLOW)
		draw_circle(Vector2(185, 119), 6, ink)
		draw_line(Vector2(8, 211), Vector2(180, 211), ink, 10)

# Keep all arrows in the same two lanes, including when the help text changes.
func _row(o: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 18)
	var icon := Icon.new(o.key)
	icon.custom_minimum_size.x = 96
	row.add_child(icon)
	var labels := VBoxContainer.new()
	labels.add_theme_constant_override("separation", 0)
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(labels)
	labels.add_child(_label(o.label, 40, INK))
	var tip := _label(o.help, 29, SUBTEXT)
	labels.add_child(tip)
	_tips[o.key] = tip
	var up_down: bool = o.key in ["floor", "floor_fine"]
	var previous := _arrow(-1, up_down, _step.bind(o.key, -1))
	var next := _arrow(1, up_down, _step.bind(o.key, 1))
	row.add_child(previous)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", _box(WHITE, LINE - 2, 24, 0, Vector2(8, 6)))
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var value := _label("", TEXT, INK)
	value.custom_minimum_size = Vector2(VALUE_WIDTH, 68)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.clip_text = true
	pill.add_child(value)
	row.add_child(pill)
	values[o.key] = value
	row.add_child(next)
	_arrows[o.key] = [previous, next]
	return row


func _label(text: String, size: int, colour: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	return l


# A name tag: white letters with an ink outline on a coloured, ink-edged pill.
func _pill(text: String, colour: Color, size: int) -> PanelContainer:
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", _box(colour, LINE - 1, 22, 0, Vector2(18, 2)))
	var l := _label(text, size, Color.WHITE)
	l.add_theme_constant_override("outline_size", 12)
	l.add_theme_color_override("font_outline_color", INK)
	tag.add_child(l)
	return tag


func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 72)
	b.focus_mode = Control.FOCUS_NONE   # the laser clicks; there is no keyboard to move a focus box about
	b.pressed.connect(on_press)
	return b


func _arrow(dir: int, up_down: bool, on_press: Callable) -> Button:
	var b := Arrow.new()
	b.dir = dir
	b.up_down = up_down
	b.theme_type_variation = "ArrowButton"
	b.custom_minimum_size = Vector2(ARROW, ARROW)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	return b


# A rounded box with an ink outline and a hard ink shadow `drop` pixels below it, like a cartoon cel.
static func _box(colour: Color, line: int, round: int, drop: int, pad := Vector2(16, 6)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = colour
	s.border_color = INK
	s.set_border_width_all(line)
	s.set_corner_radius_all(round)
	s.corner_detail = 12
	s.anti_aliasing_size = 1.5
	if drop > 0:
		s.shadow_color = INK
		s.shadow_size = 1
		s.shadow_offset = Vector2(0, drop)
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	return s


# The panel's buttons, for anything else that wants to look like it (town/opening/bar.gd).
static func cartoon(face: Font) -> Theme:
	var t := Theme.new()
	t.default_font = face
	t.default_font_size = TEXT
	t.set_color("font_color", "Label", INK)
	for type: String in ["Button", "ArrowButton", "PinkButton", "SelectedTab", "TabButton"]:
		var round := ARROW / 2 if type == "ArrowButton" else 24
		var rest: Color = {"PinkButton": PINK, "TabButton": WHITE, "SelectedTab": TEAL}.get(type, YELLOW)
		var pressed := _box(PRESSED, LINE, round, 0)
		pressed.expand_margin_top = -6   # pushed down into its shadow
		pressed.expand_margin_bottom = 6
		t.set_stylebox("normal", type, _box(rest, LINE, round, 6))
		var hover := _box(HOVER, LINE + 2, round, 6)
		hover.set_expand_margin_all(4)   # it swells a little under the laser
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("hover_pressed", type, pressed)
		t.set_stylebox("disabled", type, _box(CREAM, LINE, round, 0))
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			# The selected label has a thick ink outline, even while the pointer is over it.
			t.set_color(c, type, WHITE if type == "SelectedTab" else INK)
		if type == "SelectedTab":
			t.set_color("font_outline_color", type, INK)
			t.set_constant("outline_size", type, 10)
		t.set_font_size("font_size", type, TEXT)
		if type != "Button":
			t.set_type_variation(type, "Button")
	return t


# A round button with a fat ink triangle on it, pointing left (dir -1) or right (dir 1).
class Arrow extends Button:
	var dir := 1
	var up_down := false

	func _draw() -> void:
		var down := get_draw_mode() == DRAW_PRESSED or get_draw_mode() == DRAW_HOVER_PRESSED
		var c := size / 2.0 + Vector2(0, 6 if down else 0)
		var r := size.x * 0.24
		var tip := (Vector2.DOWN if up_down else Vector2.RIGHT) * r * dir
		var side := tip.orthogonal()
		var points := PackedVector2Array([c + tip * 1.1, c - tip * 0.75 - side, c - tip * 0.75 + side])
		draw_colored_polygon(points, Color("aa9982") if disabled else INK)
