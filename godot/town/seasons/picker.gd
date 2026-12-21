extends PanelContainer
## One layout for the PC window and the laser panel. Nothing animates while choosing.

const Badge := preload("res://town/seasons/badge.gd")
const FIELDS := {"season": "Season", "weather": "Weather", "time": "Time", "holiday": "Holiday"}
var _buttons := {}
var _values := {}


func setup(calendar: Node, desktop := false) -> void:
	theme = Menu.cartoon(Menu.font())
	custom_minimum_size = Vector2(1364, 792)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_stylebox_override("panel", Menu._box(Menu.CREAM, 6, 36, 8, Vector2(28, 20)))
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 21)
	add_child(page)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 20)
	page.add_child(heading)
	heading.add_child(_label("Town seasons", 49))
	var note := _label("Choose winter for snow. Storms flash.", 29)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.add_theme_color_override("font_color", Menu.SUBTEXT)
	heading.add_child(note)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 17)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(grid)
	for id: String in calendar.PRESETS:
		var name_tag: String = calendar.PRESETS[id][0]
		var choice := _button(name_tag, calendar.choose.bind(id))
		choice.text = ""
		choice.accessibility_name = name_tag
		var badge := Badge.new(id)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		choice.add_child(badge)
		badge.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		badge.offset_left = 10
		badge.offset_right = 82
		var title := _label(name_tag, 31)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		choice.add_child(title)
		title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		title.offset_left = 79
		title.offset_right = -8
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		choice.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid.add_child(choice)
		_buttons[id] = choice
	var dials := GridContainer.new()
	dials.columns = 2
	dials.add_theme_constant_override("h_separation", 34)
	dials.add_theme_constant_override("v_separation", 16)
	page.add_child(dials)
	for key: String in FIELDS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dials.add_child(row)
		var caption := _label(FIELDS[key], 34)
		caption.custom_minimum_size.x = 160
		row.add_child(caption)
		row.add_child(_arrow(key, -1, calendar))
		var value := _label("", 36)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(value)
		_values[key] = value
		row.add_child(_arrow(key, 1, calendar))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 18)
	page.add_child(actions)
	var clear := _button("Clear day", calendar.choose.bind("clear"))
	clear.theme_type_variation = "TabButton"
	actions.add_child(clear)
	var classic := _button("Classic intro", calendar.play.bind(true))
	classic.theme_type_variation = "TabButton"
	actions.add_child(classic)
	var walk := _button("Explore", calendar.explore)
	walk.theme_type_variation = "PinkButton"
	actions.add_child(walk)
	var film := _button("Play remix  (F9)" if desktop else "Play remix", calendar.play.bind(false))
	film.size_flags_stretch_ratio = 1.24
	actions.add_child(film)


func _label(caption: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", font_size)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _button(caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 92
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	return button


func _arrow(key: String, direction: int, calendar: Node) -> Button:
	var button := Menu.Arrow.new()
	button.dir = direction
	button.theme_type_variation = "ArrowButton"
	button.custom_minimum_size = Vector2.ONE * Menu.ARROW
	button.focus_mode = Control.FOCUS_NONE
	button.accessibility_name = ("Previous " if direction < 0 else "Next ") + FIELDS[key]
	button.pressed.connect(calendar.step.bind(key, direction))
	return button


func refresh(settings: Settings, chosen: String, holiday: String) -> void:
	for key: String in _values:
		if key == "holiday":
			_values[key].text = holiday
		elif key == "time" and settings.value(key) == "twilight":
			_values[key].text = "Dusk"
		else:
			_values[key].text = settings.shown(key)
	for id: String in _buttons:
		var button: Button = _buttons[id]
		button.theme_type_variation = "SelectedTab" if id == chosen else "TabButton"
		var text := button.get_child(1) as Label
		text.add_theme_color_override("font_color", Menu.WHITE if id == chosen else Menu.INK)
		text.add_theme_color_override("font_outline_color", Menu.INK)
		text.add_theme_constant_override("outline_size", 9 if id == chosen else 0)
