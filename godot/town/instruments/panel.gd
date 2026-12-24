extends CanvasLayer
## Optional desktop inspection. The gauges in the rooms work independently.

const LIGHT := Color("f7f3da")
const MINT := Color("84f2cb")
const AMBER := Color("ffcc64")
const DIM := Color("b4cecf")
const SERVICES := ["fresh", "street", "storm", "sanitary", "treated", "rain"]

var _app: Node
var _lots: Array
var _grid: Node
var _timer := Timer.new()
var _card: Panel
var _fields := {}


func setup(app: Node, lots: Array, grid: Node) -> void:
	_app = app
	_lots = lots
	_grid = grid
	hide()
	add_child(_timer)
	_timer.wait_time = .65
	_timer.timeout.connect(_sample)
	_desktop()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_TAB and event.pressed and not event.echo:
		visible = not visible
		get_viewport().set_input_as_handled()
		if visible:
			_sample()
			_timer.start()
		else:
			_timer.stop()


func _sample() -> void:
	var site: int = _app.nearest_site(_app.head.global_position)
	if site >= 0 and site < _lots.size():
		_update_card(site, _app.weather.rainfall())


func _update_card(i: int, rain: float) -> void:
	var lot: Dictionary = _lots[i]
	var place := String(lot.label)
	if place.is_empty():
		place = String(lot.kind).capitalize()
	_write("site", place)
	_write("number", "LOT %03d     /     BLOCK %s" % [i + 1, lot.block])
	var live: bool = _grid.has_power(i)
	_write("power", "POWER ON" if live else "POWER OFF")
	_fields.power.modulate = MINT if live else AMBER
	_write("mode", String(_app.weather.mode).capitalize())
	_write("rate", "%.1f mm/h" % rain)
	_write("roof", "%.2f L/s" % _flow(i))
	var totals: Dictionary = _grid.summary()
	_write("fresh", _amount(totals.reservoir_litres + totals.block_tanks_litres))
	_write("street", _amount(totals.street_film_litres + totals.street_gutter_litres + totals.street_ponded_litres))
	_write("storm", _amount(totals.storm_mains_litres + totals.storm_ponded_litres))
	_write("sanitary", _amount(totals.sewer_mains_litres + totals.waste_stacks_litres + totals.treatment_trunk_litres))
	_write("treated", _amount(totals.treated_outfall_litres))
	_write("rain", _amount(totals.roof_rain_litres + WaterDrain.roof_rain_litres))


func _flow(i: int) -> float:
	return _app.weather.runoff.flow_lps if _lots[i].id == "home" else _grid.litres_per_second(i)


func _write(key: String, text: String) -> void:
	var label: Label = _fields[key]
	if label.text != text:
		label.text = text


func _amount(value: float) -> String:
	if value >= 1000000:
		return "%.2f ML" % (value / 1000000.0)
	if value >= 1000:
		return "%.2f kL" % (value / 1000.0)
	return "%.1f L" % value


func _field(key: String, words: String, x: int, y: int, width: int, height: int,
		pt: int, color: Color, right := false) -> void:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = words
	label.position = Vector2(x,y)
	label.size = Vector2(width,height)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if right:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_font_size_override("font_size", pt)
	label.add_theme_color_override("font_color", color)
	_card.add_child(label)
	if key:
		_fields[key] = label


func _rule(y: int) -> void:
	var line := ColorRect.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.color = Color("486369")
	line.position = Vector2(17, y)
	line.size = Vector2(300, 1)
	_card.add_child(line)


func _desktop() -> void:
	_card = Panel.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_card.size = Vector2(334,389)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("102831eb")
	style.border_color = AMBER
	style.border_width_top = 4
	style.set_corner_radius_all(10)
	style.shadow_size = 5
	style.shadow_color = Color("00000044")
	_card.add_theme_stylebox_override("panel",style)
	_field("", "SPRINGFIELD    /    PUBLIC WORKS", 17, 12, 250, 20, 13, AMBER)
	_field("", "TAB", 267, 12, 50, 20, 12, DIM, true)
	_field("site", "", 17, 32, 301, 31, 20, LIGHT)
	_field("number", "", 17, 62, 207, 19, 12, DIM)
	_field("power", "", 221, 62, 96, 19, 12, Color.WHITE, true)
	_rule(90)
	_field("mode", "", 17, 98, 144, 19, 13, DIM)
	_field("", "Roof runoff", 181, 98, 136, 19, 13, DIM)
	_field("rate", "", 17, 116, 154, 28, 19, LIGHT)
	_field("roof", "", 181, 116, 136, 28, 19, MINT)
	_rule(153)
	_field("", "CITY WATER", 17, 162, 210, 18, 12, AMBER)
	var titles := ["Fresh water", "Street gutters", "Storm drains", "Sanitary sewers", "Treated water", "Rain collected"]
	for i in SERVICES.size():
		_field("", titles[i], 17, 184+i*19, 171, 19, 13, DIM)
		_field(SERVICES[i], "", 188, 184+i*19, 129, 19, 13, LIGHT, true)
	_rule(307)
	_field("", "F1  Clear      F2  Rain      F3  Storm      F4  Snow", 17, 315, 303, 20, 12, LIGHT)
	_field("", "F5  Day / night     F6  Twilight     F7  Hurricane", 17, 336, 303, 20, 12, LIGHT)
	_field("", "F8  Toggle power for the nearest block", 17, 357, 303, 20, 12, AMBER)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var size := get_viewport().get_visible_rect().size
	var factor := clampf(minf((size.x - 28)/334, (size.y - 56)/389), .35, 1.0)
	_card.scale = Vector2.ONE * factor
	_card.position = Vector2(size.x - 334*factor - 14, 14).round()
