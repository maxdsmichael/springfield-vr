# Not a room: the settings panel (menu.gd). Run by
# tests/test_house.gd with the rooms, or alone with --room menu.
# - Every button is whole on the panel, with room to spare, and every value fits its box.
extends RefCounted

const MARGIN := 8.0   # pixels every button keeps from the panel's edge

var t: Node


func run(test: Node) -> void:
	t = test
	t.app._show_menu(true)
	await t._frames(3)
	await _fits()
	t.app._show_menu(false)


func _fits() -> void:   # with a long message at the bottom, two lines of it
	var panel: Control = t.app.panel
	panel.say("Floor found: moved you +12 cm. Fine tune it under Your height if needed. " + "This line is made long on purpose, to wrap.")
	var room := Rect2(Vector2.ZERO, Menu.SIZE).grow(-MARGIN)
	await t._frames(2)   # laid out again round the longer message
	t.check("the message at the bottom wraps onto two lines", panel.hint.get_line_count() == 2)
	t.check("the panel's layout fits its screen (needs %s of %s)" % [panel.get_combined_minimum_size(), Menu.SIZE],
			panel.get_combined_minimum_size().x <= Menu.SIZE.x and panel.get_combined_minimum_size().y <= Menu.SIZE.y)
	var buttons := panel.find_children("*", "Button", true, false)
	var off := buttons.filter(func(b: Button) -> bool: return not room.encloses(b.get_global_rect()))
	t.check("all %d buttons are whole on the panel, %d pixels in from its edge (off: %s)" % [buttons.size(), MARGIN, off.map(func(b: Button) -> String: return b.text if b.text else "an arrow")],
			buttons.size() == Settings.OPTIONS.size() * 2 + 4 and off.is_empty())
	var tall := []   # setting names that take more than two lines
	for l: Label in panel.find_children("*", "Label", true, false):
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF and l != panel.hint and l.get_line_count() > 2:
			tall.append(l.text)
	t.check("every setting's name fits on two lines (%s)" % [tall], tall.is_empty())
	var long := []   # values too wide for their box
	for o: Dictionary in Settings.OPTIONS:
		var l: Label = panel.values[o.key]
		for name: String in o.names:
			panel.show_value(o.key, name)
			if l.get_theme_font("font").get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x:
				long.append(name)
	t.app._apply_settings()   # back to what the settings say
	panel.say("")
	t.check("every value fits its box (%s)" % [long], long.is_empty())
