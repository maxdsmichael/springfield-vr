extends PanelContainer
## One layout for the PC window and the laser panel. Nothing animates while choosing.

const Badge := preload("res://town/seasons/badge.gd")
const FIELDS := {"season": "Season", "weather": "Weather", "time": "Time", "holiday": "Decor"}
# The seasons, the holidays and the specials. A row shares out its width, so the fifth
# holiday takes no height from any of the layouts.
const ROWS := [
	["spring", "summer", "fall", "winter"],
	["halloween", "christmas", "hanukkah", "july4", "newyear"],
	["holidays", "night", "blizzard", "hurricane"]
]
var _buttons := {}
var _count: Button
var _active: Label
var _done: Button
var _values := {}


func setup(calendar: Node, desktop := false, film := Callable()) -> void:
	theme = Menu.cartoon(Menu.font())
	var narrow := desktop and film.is_valid()
	custom_minimum_size = Vector2(944, 1140) if narrow else Vector2(1364, 792)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_stylebox_override("panel", Menu._box(Menu.CREAM, 6, 36, 8, Vector2(28, 20)))
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 17)
	add_child(page)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 20)
	page.add_child(heading)
	var title := _label("Intro seasons" if film.is_valid() else "Town seasons", 47)
	heading.add_child(title)
	_active = _label("", 32)
	_active.add_theme_color_override("font_color", Menu.WHITE)
	_active.add_theme_stylebox_override("normal", Menu._box(Menu.TEAL.darkened(.22), 4, 22, 2, Vector2(17, 4)))
	heading.add_child(_active)
	var note := _label("Winter unlocks snow. Storms flash.", 28)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.add_theme_color_override("font_color", Menu.SUBTEXT)
	if narrow:
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		page.add_child(note)
	else:
		heading.add_child(note)
	var line: HBoxContainer
	for row: Array in ROWS:
		line = HBoxContainer.new()
		line.add_theme_constant_override("separation", 14)
		line.size_flags_vertical = Control.SIZE_EXPAND_FILL
		page.add_child(line)
		for id: String in row:
			var name_tag: String = calendar.PRESETS[id][0]
			var choice := _button("", calendar.choose.bind(id))
			choice.accessibility_name = name_tag
			var badge := Badge.new(id)
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			choice.add_child(badge)
			badge.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
			badge.offset_left = 7
			badge.offset_right = 83
			var caption := _label(name_tag, 28 if narrow else 30)
			caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
			choice.add_child(caption)
			caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			caption.offset_left = 78
			caption.offset_right = -8
			caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if narrow:
				choice.custom_minimum_size.y = 126
				badge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
				badge.offset_left = -38
				badge.offset_right = 38
				badge.offset_top = 6
				badge.offset_bottom = 82
				caption.offset_left = 2
				caption.offset_right = -2
				caption.offset_top = 74
			line.add_child(choice)
			_buttons[id] = choice
	var divider := ColorRect.new()
	divider.color = Menu.INK
	divider.custom_minimum_size.y = 4
	page.add_child(divider)
	var dials := GridContainer.new()
	dials.columns = 1 if narrow else 2
	dials.add_theme_constant_override("h_separation", 34)
	dials.add_theme_constant_override("v_separation", 16)
	page.add_child(dials)
	for key: String in FIELDS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dials.add_child(row)
		var caption := _label(FIELDS[key], 32)
		caption.custom_minimum_size.x = 160
		row.add_child(caption)
		row.add_child(_arrow(key, -1, calendar))
		var value := _label("", 34)
		value.add_theme_stylebox_override("normal", Menu._box(Menu.WHITE, 4, 24, 0, Vector2(8, 6)))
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
	if film.is_valid():
		if not narrow:
			var tip := _label("Only this intro changes.", 30)
			tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tip.size_flags_stretch_ratio = 1.7
			tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			actions.add_child(tip)
		_done = _button("Done", film)
		actions.add_child(_done)
		return
	# Under New Year, at the end of the last row. A film has nothing to start.
	_count = _button("Count down", calendar.count_down)
	_count.add_theme_font_size_override("font_size", 34)
	line.add_child(_count)
	var classic := _button("Classic intro", calendar.play.bind(true))
	classic.theme_type_variation = "TabButton"
	actions.add_child(classic)
	var walk := _button("Walk here", calendar.explore)
	walk.theme_type_variation = "PinkButton"
	actions.add_child(walk)
	var play := _button("Play Intro  (F9)" if desktop else "Play Intro", calendar.play.bind(false))
	play.size_flags_stretch_ratio = 1.24
	actions.add_child(play)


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
	_active.text = _buttons[chosen].accessibility_name if _buttons.has(chosen) else "Custom"
	if settings.season() == "summer" and settings.value("weather") == "clear" and settings.value("time") == "day" and holiday == "None":
		_active.text = "Clear day"
	if _count:
		_count.visible = holiday == "New Year"
	for key: String in _values:
		if key == "holiday":
			_values[key].text = holiday
		else:
			_values[key].text = settings.shown(key)
	for id: String in _buttons:
		var button: Button = _buttons[id]
		button.theme_type_variation = "SelectedTab" if id == chosen else "TabButton"
		var text := button.get_child(1) as Label
		text.add_theme_color_override("font_color", Menu.WHITE if id == chosen else Menu.INK)
		text.add_theme_color_override("font_outline_color", Menu.INK)
		text.add_theme_constant_override("outline_size", 6 if id == chosen else 0)
