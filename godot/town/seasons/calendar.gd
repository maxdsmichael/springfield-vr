extends Node
## The four choices describe the live town. Filming it never advances the actual weather,
## toggles power or changes what has already collected on the ground.

const Picker := preload("res://town/seasons/picker.gd")
const HOLIDAYS := {
	"none": "None", "halloween": "Halloween", "christmas": "Christmas",
	"hanukkah": "Hanukkah", "holidays": "Holidays", "newyear": "New Year", "july4": "July 4th"
}
# A starting point for the four dials. Decorations can stay up in any weather.
const PRESETS := {
	"spring": ["Spring", "spring", "rain", "day", "none"],
	"summer": ["Summer", "summer", "clear", "twilight", "none"],
	"fall": ["Autumn", "autumn", "clear", "day", "none"],
	"winter": ["Winter", "winter", "snow", "day", "none"],
	"halloween": ["Halloween", "autumn", "clear", "twilight", "halloween"],
	"christmas": ["Christmas", "winter", "snow", "night", "christmas"],
	"hanukkah": ["Hanukkah", "winter", "clear", "night", "hanukkah"],
	"holidays": ["Festive", "winter", "flurries", "twilight", "holidays"],
	"newyear": ["New Year", "winter", "flurries", "night", "newyear"],
	"july4": ["July 4th", "summer", "clear", "night", "july4"],
	"night": ["Night", "summer", "clear", "night", "none"],
	"blizzard": ["Blizzard", "winter", "blizzard", "day", "none"],
	"hurricane": ["Hurricane", "summer", "hurricane", "day", "none"]
}

var holiday := "none"
var motoring := preload("res://town/seasons/motoring.gd").new()
var _town: Node
var _panel := Picker.new()
var _desktop: Control
var _window: Picker
var _cursor := Input.MOUSE_MODE_VISIBLE
var _hud_was_visible := false
var _filming := false
# A separate selection keeps edits on the opening out of the player's saved forecast.
var _look := Settings.new()
var _event := "none"
var _borrowed := false
var _morning: RefCounted


func setup(town: Node) -> void:
	_town = town
	_morning = preload("res://town/opening/morning.gd").new(town)
	motoring.setup(town)
	_panel.setup(self)
	town.panel.add_page("Seasons", _panel)
	town.panel.changed.connect(_house_changed)
	if town.travel._hud:
		town.travel.add_seasons(toggle)
		var layer := CanvasLayer.new()
		layer.layer = 12
		add_child(layer)
		_desktop = Control.new()
		_desktop.hide()
		layer.add_child(_desktop)
		_window = Picker.new()
		_window.setup(self, true)
		_desktop.add_child(_window)
		get_viewport().size_changed.connect(_fit)
		_fit()
		if "--seasons" in OS.get_cmdline_user_args():
			toggle.call_deferred()
	else:
		set_process_input(false)
	_refresh()


func _fit() -> void:
	var view := get_viewport().get_visible_rect().size
	var extent := _window.custom_minimum_size
	var factor := minf(minf((view.x - 32.0) / extent.x, (view.y - 32.0) / extent.y), clampf(view.x / 2270.0, .51, 1.05))
	_desktop.scale = Vector2.ONE * maxf(factor, 0.01)
	_desktop.position = (view - extent * _desktop.scale - Vector2(20, 0)) * Vector2(1, 0.5)


func is_open() -> bool:
	return _desktop != null and _desktop.visible


func toggle() -> void:
	if is_open():
		close()
	elif _desktop and not _town.opening.active and not _town.get_meta("town_driving", false):
		_cursor = Input.mouse_mode
		_hud_was_visible = _town.travel._hud.visible
		_town.travel._cancel()
		_town.travel._hud.hide()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_desktop.show()


func close() -> void:
	if is_open():
		_desktop.hide()
		_town.travel._hud.visible = _hud_was_visible
		Input.mouse_mode = _cursor


func explore() -> void:
	if _town.menu.visible:
		_town._show_menu(false)
	else:
		close()
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# The panel goes first. Whoever asks for it stays where they are: it shows from home too.
func count_down() -> void:
	explore()
	var show: Node3D = _town.get("new_year")
	if show:
		show.start()


func play(classic: bool) -> void:
	_town.opening.playback.start(classic)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or _town.opening.active:
		return
	if event.keycode == KEY_F10 or (is_open() and event.keycode == KEY_ESCAPE):
		if not event.echo:
			toggle()
		get_viewport().set_input_as_handled()
	elif is_open() and not event.keycode in [KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9]:
		get_viewport().set_input_as_handled()


func _house_changed(key: String, _step: int) -> void:
	if key in ["season", "time", "weather"]:
		_refresh()


# The regular House page and the shortcuts must agree with the picker. Use the same saved
# indices and validations, even when a change came from a shortcut instead of a button.
func _select(key: String, value: String) -> void:
	var settings: Settings = _look if _filming else _town.settings
	var index: int = settings._option(key).values.find(value)
	if index >= 0:
		settings.chosen[key] = index


# A change made by hand takes its time: the streets soak, dry or drift over as you watch.
func forecast(season: String, weather: String) -> void:
	_select("season", season)
	_select("weather", weather)
	_ease()


func time_of_day(time: String) -> void:
	_select("time", time)
	_apply()


# A picked scene arrives finished, with its puddles or its snow already there.
func choose(id: String) -> void:
	if id == "clear":
		_set_event("none")
		_scene("day", "summer", "clear")
	elif PRESETS.has(id):
		var p: Array = PRESETS[id]
		_set_event(p[4])
		_scene(p[3], p[1], p[2])


func _scene(time: String, season: String, weather: String) -> void:
	_select("time", time)
	_select("season", season)
	_select("weather", weather)
	_apply()
	_town.landscape.finish()


func _set_event(id: String) -> void:
	if _filming:
		_event = id
		return
	# The show at Town Hall follows the street's own holiday, never one borrowed for the film.
	var was_dressed := holiday == "newyear"
	holiday = id
	var show: Node3D = _town.get("new_year")
	if show and was_dressed != (id == "newyear"):
		show.dress(not was_dressed)


func step(key: String, direction: int) -> void:
	if key == "holiday":
		var ids := HOLIDAYS.keys()
		var index := ids.find(_event if _filming else holiday)
		_set_event(ids[wrapi(index + direction, 0, ids.size())])
	elif _filming:
		_look.step(key, direction)
		# A paused clock cannot animate a 15 minute loop.
		if key == "time" and _look.value(key) == "cycle":
			_look.step(key, direction)
	else:
		_town.settings.step(key, direction)
	_ease()


# Nothing can soak or dry while the film has paused the town, so there a change arrives finished.
func _ease() -> void:
	_town.landscape.easing = not _filming
	_apply()
	_town.landscape.easing = false


func _apply() -> void:
	if _filming:
		if _look.season() != "winter" and _look.value("weather") in Settings.SNOW_LEVELS:
			_look.reset("weather")
		_town.squalls.end_film()
		_preview()
		_town.squalls.begin_film(_town.opening.camera)
		_town.opening.playback.remix()
	else:
		_town._apply_settings()
		if holiday != _town.festivals.holiday:
			_decorate(_town.weather.season, _town.weather.mode, holiday)
			_town.landscape.set_climate(_town.weather.season, _town.weather.mode)   # there may be more snow with it
	_refresh()


func current_preset() -> String:
	var season: String = _look.season() if _filming else _town.weather.season
	var mode: String = _look.value("weather") if _filming else _town.weather.mode
	var event := _event if _filming else holiday
	for id: String in PRESETS:
		var p: Array = PRESETS[id]
		if p[1] == season and p[2] == mode and p[3] == _town.house.time_of_day and p[4] == event:
			return id
	return ""


func _refresh() -> void:
	var chosen := current_preset()
	if _filming:
		_town.opening.playback.refresh_picker(_look, chosen, HOLIDAYS[_event])
		return
	_panel.refresh(_town.settings, chosen, HOLIDAYS[holiday])
	if _window:
		_window.refresh(_town.settings, chosen, HOLIDAYS[holiday])


func _decorate(season: String, mode: String, event: String) -> void:
	_town.landscape.lain = event == "newyear"
	_town.festivals.set_holiday(event)
	_town.storefronts.announce(season, mode, event)
	var show: Node3D = _town.get("new_year")
	if show:
		show.visible = event == "newyear"


func dress(season: String, mode: String, event: String) -> void:
	_decorate(season, mode, event)
	motoring.set_weather(mode)
	# The sky first: the ground reports to it at once, and it has to know which weather that is.
	_town.squalls.set_climate(season, mode)
	_town.landscape.set_climate(season, mode)


func begin_film(classic: bool) -> void:
	_filming = true
	_look.chosen = _town.settings.chosen.duplicate()
	_event = holiday
	if classic:
		_morning.remember()    # before hold(), which finishes the sky it has to give back
	_town.landscape.hold(true)
	if classic:
		_event = "none"
		_select("season", "summer")
		_select("weather", "clear")
		_select("time", "day")
		_preview()
	else:
		_select("season", _town.weather.season)
		_select("weather", _town.weather.mode)
		_set_title()
	_town.squalls.begin_film(_town.opening.camera)
	_refresh()


func _preview() -> void:
	_borrowed = true
	_morning.remember()
	var season := _look.season()
	var mode: String = _look.value("weather")
	dress(season, mode, _event)
	_morning.dress(season, mode, _look.value("time"))
	_set_title()


func _set_title() -> void:
	_town.opening._cards.set_sky(_town.house.solar_hour, _town.house.overcast,
			_look.season(), _look.value("weather"), _event)


func end_film() -> void:
	if not _filming:
		return    # skipped during the first fade
	_filming = false
	_town.squalls.end_film()
	if _borrowed:
		_borrowed = false
		dress(_town.weather.season, _town.weather.mode, holiday)
		_morning.undress()
	_town.opening._cards.set_sky(13.2, 0.0, "summer", "clear", "none")
	_town.landscape.hold(false)
	_refresh()
