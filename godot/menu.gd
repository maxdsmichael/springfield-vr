# The settings panel: an ordinary 2D screen that Godot XR Tools shows in the room (Viewport2Din3D).
# You point at it with the right hand's laser and pull the trigger. main.gd fills it and listens to it.
#
# The look is the cartoon's: a blue sky with soft clouds (shaders/menu_sky.gdshader), chunky yellow
# letters, and boxes and buttons with thick ink outlines and round corners, in the house's own colours
# (docs/style.md). Everything is drawn here in code, with a Theme: no pictures. The settings come in
# boxes by their `group` (settings.gd); the first half of the boxes go in the left column.
#
# Nothing on it moves by itself (the sky is still, and drawn once into a picture of its own), so it is
# drawn again only when something changes: the laser moves or clicks, or main.gd writes on it (_changed).
# main.gd sets the panel to draw once.
class_name Menu
extends Control

signal changed(key: String, dir: int)   # an arrow was clicked on a row
signal back_to_start                    # "Back to start" was clicked
signal closed
signal find_floor                       # "Find my floor" was clicked
signal tidy                             # "Tidy the room" was clicked: things you moved go back

const SIZE := Vector2(1440, 1040)   # pixels. main.gd shows it 1.2 m wide, a metre in front of you: 1200 pixels a metre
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
const GROUP_COLOURS := {"Getting around": TEAL, "Look and sound": PURPLE, "Your height": PINK, "The house": ORANGE}

const TEXT := 36          # pixels: ordinary text, 3 cm tall on the panel: easy to read from a metre
const SMALL := 30         # the line at the bottom
const ARROW := 68         # pixels: the round arrow buttons, nearly 6 cm across
const VALUE_WIDTH := 172  # pixels: room for a value's name
const VALUE_TEXT := 34    # pixels: a value's name, smaller if it is too long to fit
const LINE := 6           # pixels: ink outlines

var hint: Label                         # the line at the bottom; main.gd talks to you through it
var values := {}                        # key -> the Label showing the current choice
var _font: Font
var _cursor: Control                    # the dot where the laser is
var _redraws := 0                       # frames left to draw the panel again (_changed)


func setup(options: Array) -> void:
	_font = font()
	theme = _theme()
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
		margin.add_theme_constant_override("margin_" + side, 34)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 34)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 22)
	margin.add_child(page)

	# The title, and Close.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	page.add_child(top)
	var title := _label("SPRINGFIELD VR", 80, YELLOW)
	title.add_theme_constant_override("outline_size", 26)
	title.add_theme_color_override("font_outline_color", INK)
	title.add_theme_color_override("font_shadow_color", INK)
	title.add_theme_constant_override("shadow_offset_x", 5)
	title.add_theme_constant_override("shadow_offset_y", 8)
	title.add_theme_constant_override("shadow_outline_size", 26)
	top.add_child(title)
	var tag := _pill("Settings", PINK, TEXT + 4)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(tag)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	var close := _button("Close", func(): closed.emit())
	close.theme_type_variation = "CloseButton"
	close.custom_minimum_size = Vector2(190, 76)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(close)

	# The boxes, in two columns.
	var groups: Array[String] = []
	for o: Dictionary in options:
		if not o.group in groups:
			groups.append(o.group)
	for g: String in ["Your height", "The house"]:   # the boxes with buttons (_extras), with or without settings
		if not g in groups:
			groups.append(g)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 26)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(columns)
	var column: VBoxContainer
	for i in groups.size():
		if i == 0 or i == ceili(groups.size() / 2.0):
			column = VBoxContainer.new()
			column.add_theme_constant_override("separation", 24)
			column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			columns.add_child(column)
		var rows := _group(groups[i], column)
		for o: Dictionary in options:
			if o.group == groups[i]:
				rows.add_child(_row(o))
		_extras(groups[i], rows)

	# The line at the bottom, in a speech bubble.
	var bubble := PanelContainer.new()
	bubble.add_theme_stylebox_override("panel", _box(WHITE, LINE - 1, 26, 0, Vector2(22, 10)))
	page.add_child(bubble)
	hint = _label("", SMALL, INK)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.y = 50
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bubble.add_child(hint)
	say("")

	_cursor = Cursor.new()
	_cursor.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cursor)


# The buttons that go with a box, under its rows.
func _extras(group: String, rows: VBoxContainer) -> void:
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	match group:
		"Your height":
			buttons.add_child(_button("Find my floor", func(): find_floor.emit()))
		"The house":
			buttons.add_child(_button("Tidy the room", func(): tidy.emit()))
			buttons.add_child(_button("Back to start", func(): back_to_start.emit()))
	if buttons.get_child_count() == 0:
		buttons.free()
		return
	for b in buttons.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_child(buttons)


func say(text: String) -> void:  # empty = the usual how-to line
	hint.text = text if text else "Point with the right hand and pull the trigger. The left menu button closes this."
	_changed()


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
		_cursor.at = event.position
		_cursor.queue_redraw()
	_changed()   # the laser moved or clicked: a button may light up or press


# Something on the panel changed: draw it again, this frame and the next (a new text is laid out a
# frame late). Otherwise the panel's screen keeps its last picture: drawing all 1440 by 1040 pixels,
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

# A box for one group of settings, with a coloured name tag sitting on its top edge. Returns where its
# rows go.
func _group(group: String, column: VBoxContainer) -> VBoxContainer:
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", -26)   # the tag overlaps the box's top edge
	column.add_child(stack)
	var indent := MarginContainer.new()
	indent.add_theme_constant_override("margin_left", 26)
	indent.z_index = 1   # drawn over the box
	stack.add_child(indent)
	var name := _pill(group, GROUP_COLOURS.get(group, TEAL), TEXT - 2)
	name.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	indent.add_child(name)
	var card := PanelContainer.new()
	var style := _box(CREAM, LINE, 30, 8, Vector2(20, 14))
	style.content_margin_top = 34   # below the tag
	card.add_theme_stylebox_override("panel", style)
	stack.add_child(card)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	card.add_child(rows)
	return rows


# One setting: its name, then < value >.
func _row(o: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var name := _label(o.label, TEXT, INK)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name)
	var gap := Control.new()   # a little air between a long name and its arrow
	gap.custom_minimum_size.x = 8
	row.add_child(gap)
	row.add_child(_arrow(-1, func(): changed.emit(o.key, -1)))
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", _box(WHITE, LINE - 2, 18, 0, Vector2(6, 4)))
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var value := _label("", TEXT, INK)
	value.custom_minimum_size = Vector2(VALUE_WIDTH, ARROW - 8 - 2 * (LINE - 2))
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.clip_text = true
	pill.add_child(value)
	row.add_child(pill)
	values[o.key] = value
	row.add_child(_arrow(1, func(): changed.emit(o.key, 1)))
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


func _arrow(dir: int, on_press: Callable) -> Button:
	var b := Arrow.new()
	b.dir = dir
	b.theme_type_variation = "ArrowButton"
	b.custom_minimum_size = Vector2(ARROW, ARROW)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	return b


# A rounded box with an ink outline and a hard ink shadow `drop` pixels below it, like a cartoon cel.
func _box(colour: Color, line: int, round: int, drop: int, pad := Vector2(16, 6)) -> StyleBoxFlat:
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


func _theme() -> Theme:
	var t := Theme.new()
	t.default_font = _font
	t.default_font_size = TEXT
	t.set_color("font_color", "Label", INK)
	for type: String in ["Button", "ArrowButton", "CloseButton"]:
		var round := ARROW / 2 if type == "ArrowButton" else 24
		var rest := PINK if type == "CloseButton" else YELLOW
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
			t.set_color(c, type, INK)
		t.set_font_size("font_size", type, TEXT)
		if type != "Button":
			t.set_type_variation(type, "Button")
	return t


# A round button with a fat ink triangle on it, pointing left (dir -1) or right (dir 1).
class Arrow extends Button:
	var dir := 1

	func _draw() -> void:
		var down := get_draw_mode() == DRAW_PRESSED or get_draw_mode() == DRAW_HOVER_PRESSED
		var c := size / 2.0 + Vector2(0, 6 if down else 0)
		var r := size.x * 0.24
		var tip := Vector2(r * dir, 0)
		var points := PackedVector2Array([c + tip * 1.1, c - tip * 0.75 + Vector2(0, -r), c - tip * 0.75 + Vector2(0, r)])
		draw_colored_polygon(points, INK)


# A dot where the laser meets the panel, drawn over everything, so you can see what you are pointing at.
class Cursor extends Control:
	var at := Vector2(-100, -100)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:   # a ring, so what is under it still shows
		draw_arc(at, 13.0, 0.0, TAU, 32, INK, 6.0, true)
		draw_arc(at, 13.0, 0.0, TAU, 32, Color.WHITE, 2.5, true)
