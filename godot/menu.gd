# The settings panel: an ordinary 2D screen that Godot XR Tools shows in the room (Viewport2Din3D).
# You point at it with the right hand's laser and pull the trigger. main.gd fills it and listens to it.
extends Control

signal changed(key: String, dir: int)   # an arrow was clicked on a row
signal back_to_start                    # "Back to start" was clicked
signal closed
signal find_floor                       # "Find my floor" was clicked
signal tidy                             # "Tidy the room" was clicked: things you moved go back

var hint: Label                         # the line at the bottom; main.gd talks to you through it
var values := {}                        # key -> the Label showing the current choice


func setup(options: Array) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.1, 0.16)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 24
	box.offset_top = 16
	box.offset_right = -24
	box.offset_bottom = -16
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	box.add_child(_label("SETTINGS", 34))
	for o: Dictionary in options:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var name := _label(o.label, 26)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name)
		row.add_child(_button("<", func(): changed.emit(o.key, -1), 64))
		var value := _label("", 26)
		value.custom_minimum_size.x = 170
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(value)
		values[o.key] = value
		row.add_child(_button(">", func(): changed.emit(o.key, 1), 64))
		box.add_child(row)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 16)
	last.add_theme_constant_override("separation", 12)
	last.add_child(_button("Back to start", func(): back_to_start.emit(), 190))
	last.add_child(_button("Find my floor", func(): find_floor.emit(), 190))
	last.add_child(_button("Close", func(): closed.emit(), 190))
	box.add_child(last)
	box.add_child(_button("Tidy the room", func(): tidy.emit(), 190))
	hint = _label("", 18)
	box.add_child(hint)
	say("")


func say(text: String) -> void:  # empty = the usual how-to line
	hint.text = text if text else "Point with the right hand, pull the trigger. Left menu button closes."


func show_value(key: String, text: String) -> void:
	values[key].text = text


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	return l


func _button(text: String, on_press: Callable, width: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 56)
	b.add_theme_font_size_override("font_size", 26)
	b.pressed.connect(on_press)
	return b
