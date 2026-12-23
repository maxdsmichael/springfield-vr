extends PanelContainer
## Pause, replay and skip for the opening, in the settings panel's style. The same bar lies over the
## picture on a desktop and hangs under the screen in a headset.

signal chosen(what: StringName)

const SIZE := Vector2(1490, 218)
var seasons: Button
var explore: Button
var _hint: Label
var _keys := {}
var _pause: Button
var _time: Label
var _track := Track.new()


class Track extends Control:
	var share := 0.0

	func _draw() -> void:
		var r := size.y * 0.5
		for part: Array in [[Menu.INK, 0.0, 1.0], [Menu.WHITE, 5.0, 1.0], [Menu.YELLOW, 5.0, share]]:
			var inset: float = part[1]
			var end := lerpf(r, size.x - r, part[2])
			draw_circle(Vector2(r, r), r - inset, part[0])
			draw_circle(Vector2(end, r), r - inset, part[0])
			draw_rect(Rect2(r, inset, end - r, size.y - inset * 2.0), part[0])


# keys: what else does the same, under each button. An empty one leaves that button out.
func setup(keys: Dictionary) -> void:
	var face := Menu.font()
	theme = Menu.cartoon(face)
	add_theme_stylebox_override("panel", Menu._box(Menu.CREAM, Menu.LINE, 34, 7, Vector2(26, 14)))
	custom_minimum_size = SIZE + Vector2(200 * maxi(0, keys.size() - 6), 0)
	size = custom_minimum_size
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 29)
	_hint.add_theme_color_override("font_color", Menu.SUBTEXT)
	column.add_child(_hint)
	for what: StringName in [&"pause", &"seasons", &"explore", &"replay", &"recenter", &"ride", &"screen", &"skip"]:
		if not keys.has(what):
			continue
		var pile := VBoxContainer.new()
		pile.add_theme_constant_override("separation", 8)
		pile.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(pile)
		var button := Button.new()
		button.text = String(what).capitalize()
		button.custom_minimum_size = Vector2(184, 80)
		button.add_theme_font_size_override("font_size", 32)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(func() -> void: chosen.emit(what))
		pile.add_child(button)
		var key := Label.new()
		_keys[what] = key
		key.text = keys[what]
		key.add_theme_font_size_override("font_size", 25)
		key.add_theme_color_override("font_color", Menu.SUBTEXT)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pile.add_child(key)
		if what == &"pause":
			_pause = button
		elif what == &"seasons":
			seasons = button
			button.theme_type_variation = "TabButton"
		elif what == &"explore":
			explore = button
			button.add_theme_color_override("font_disabled_color", Menu.SUBTEXT)
			button.theme_type_variation = "TabButton"
		elif what == &"skip":
			button.theme_type_variation = "PinkButton"
	var end := VBoxContainer.new()
	end.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end.alignment = BoxContainer.ALIGNMENT_CENTER
	end.add_theme_constant_override("separation", 12)
	row.add_child(end)
	_time = Label.new()
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time.add_theme_font_size_override("font_size", 32)
	end.add_child(_time)
	_track.custom_minimum_size.y = 22
	end.add_child(_track)


func controls(paused: bool, moved: bool, picking: bool, cinema: bool) -> void:
	seasons.theme_type_variation = "SelectedTab" if picking else "TabButton"
	_keys.skip.text = ("Menu" if cinema else "F9") if picking or moved else ("B" if cinema else "Esc")
	_keys.explore.text = "Point" if cinema else "F"
	var turn := "Right stick up and down" if _keys.has(&"screen") else "Right stick to look"
	explore.text = "Reset view" if paused else "Explore"
	explore.disabled = paused and not moved
	if picking:
		_hint.text = "These changes last for this showing. Your town stays as you left it."
	elif paused:
		_hint.text = "Left stick to fly     %s     A to resume" % turn if cinema else \
				"WASD to fly     Drag to look     Q / E down and up     Shift for speed     H to hide"
	else:
		_hint.text = "Choose Seasons to change the weather, or Explore to pause and fly around."


func show_time(at: float, length: float, paused: bool) -> void:
	_pause.text = "Resume" if paused else "Pause"
	_time.text = "%d:%02d / %d:%02d" % [int(at) / 60, int(at) % 60, int(length) / 60, int(length) % 60]
	_track.share = clampf(at / length, 0.0, 1.0)
	_track.queue_redraw()
