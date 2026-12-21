extends Node3D
## Two public meter cabinets and a desktop readout. No offscreen viewports.

const Batch := preload("res://town/exteriors/batch.gd")
const INK := Color("162b36")
const PANEL := Color("193d46")
const TEAL := Color("287d7c")
const LIGHT := Color("f7f3da")
const MINT := Color("84f2cb")
const AMBER := Color("ffcc64")
const METAL := Color("adc3bd")
const DIM := Color("b4cecf")
const SERVICES := ["fresh", "storm", "sanitary", "treated", "rain"]

var _app: Node
var _lots: Array
var _grid: Node
var _timer := Timer.new()
var _hud: CanvasLayer
var _card: Panel
var _fields := {}
var _stations: Array[Dictionary] = []
var _paint := StandardMaterial3D.new()


func setup(app: Node, lots: Array, grid: Node) -> void:
	_app = app
	_lots = lots
	_grid = grid
	if grid == null:
		set_process_input(false)
		return
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.roughness = .8
	add_child(_timer)
	_timer.wait_time = .65
	_timer.timeout.connect(_sample)
	if not get_viewport().use_xr:
		_desktop()
	else:
		set_process_input(false)
	for i in lots.size():
		match lots[i].id:
			"home": _station(i, Vector3(3, -.34, 10.73), .28, "EVERGREEN")
			"plant": _station(i, Vector3(173.86, -.34, 161), .42, "SECTOR 7G")


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_TAB and event.pressed and not event.echo:
		_hud.visible = not _hud.visible
		get_viewport().set_input_as_handled()
		_wake()


func _wake() -> void:
	if _hud and _hud.visible:
		_sample()
		_timer.start()
		return
	for station in _stations:
		if station.screen.is_on_screen():
			_sample()
			_timer.start()
			return
	_timer.stop()


func _sample() -> void:
	var eye: Vector3 = _app.head.global_position
	var rain: float = _app.weather._rate()
	if _hud and _hud.visible:
		var site: int = _app.nearest_site(eye)
		if site >= 0 and site < _lots.size():
			_update_card(site, rain)
	for station in _stations:
		if station.screen.is_on_screen() and station.screen.global_position.distance_squared_to(eye) < 100:
			_read_meter(station, rain)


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
	_hud = CanvasLayer.new()
	_hud.visible = false
	add_child(_hud)
	_card = Panel.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_card)
	_card.size = Vector2(334,370)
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
	var titles := ["Fresh water", "Storm drains", "Sanitary sewers", "Treated water", "Rain collected"]
	for i in SERVICES.size():
		_field("", titles[i], 17, 184+i*19, 171, 19, 13, DIM)
		_field(SERVICES[i], "", 188, 184+i*19, 129, 19, 13, LIGHT, true)
	_rule(288)
	_field("", "F1  Clear      F2  Rain      F3  Storm      F4  Snow", 17, 296, 303, 20, 12, LIGHT)
	_field("", "F5  Day / night     F6  Twilight     F7  Hurricane", 17, 317, 303, 20, 12, LIGHT)
	_field("", "F8  Toggle power for the nearest block", 17, 338, 303, 20, 12, AMBER)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var size := get_viewport().get_visible_rect().size
	var factor := clampf(minf((size.x - 28)/334, (size.y - 56)/370), .35, 1.0)
	_card.scale = Vector2.ONE * factor
	_card.position = Vector2(size.x - 334*factor - 14, 14).round()


func _station(i: int, at: Vector3, yaw: float, street: String) -> void:
	var body := StaticBody3D.new()
	body.name = street + " meter"
	body.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	body.position = at
	body.rotation.y = yaw
	add_child(body)
	var shell := Batch.new()
	shell.box(Vector3(0,.06,0),Vector3(.74,.12,.42),METAL)
	shell.box(Vector3(0,.155,0),Vector3(.55,.09,.31),INK)
	shell.box(Vector3(0,.55,0),Vector3(.30,.78,.19),TEAL)
	for x: float in [-.112,.112]:
		shell.box(Vector3(x,.54,.098),Vector3(.023,.65,.023),PANEL)
		shell.box(Vector3(x,.18,.117),Vector3(.053,.06,.057),METAL)
	_collision(body, Transform3D(Basis.IDENTITY, Vector3(0,.5,0)),Vector3(.33,1,.22))
	_collision(body, Transform3D(Basis.IDENTITY, Vector3(0,.093,0)),Vector3(.74,.186,.42))
	var face := Transform3D(Basis(Vector3.RIGHT, -.17),Vector3(0,1.31,0))
	_collision(body, face, Vector3(.93,.76,.263))
	shell.frame = face
	shell.box(Vector3.ZERO,Vector3(.93,.76,.22),INK)
	shell.box(Vector3(0,0,.105),Vector3(.89,.72,.036),TEAL)
	shell.box(Vector3(0,-.015,.121),Vector3(.81,.43,.03),PANEL)
	shell.box(Vector3(0,.373,.026),Vector3(.969,.048,.31),AMBER)
	shell.box(Vector3(0,-.29,.118),Vector3(.78,.075,.019),INK)
	shell.lettering("PUBLIC WORKS",Vector3(0,.278,.126),.63,.066,LIGHT)
	shell.lettering(street + "    /    " + str(_lots[i].block),Vector3(0,-.29,.132),.67,.042,AMBER)
	for x: float in [-.416,.416]:
		for y: float in [-.326,.317]:
			shell.box(Vector3(x,y,.129),Vector3(.023,.023,.012),METAL)
			shell.box(Vector3(x,y,.137),Vector3(.016,.003,.003),INK)
	_dial(shell)
	shell.bake(body, "Enamel cabinet", _paint, 48)
	var meter := Node3D.new()
	meter.transform = face
	body.add_child(meter)
	var needle := Node3D.new()
	needle.position = Vector3(-.205,-.047,.155)
	meter.add_child(needle)
	var arrow := Batch.new()
	arrow.box(Vector3(0,.054,0),Vector3(.011,.142,.006),Color("d14536"))
	arrow.box(Vector3.ZERO,Vector3(.022,.022,.009),INK)
	arrow.bake(needle, "Pointer", _paint, 19)
	var screen := VisibleOnScreenNotifier3D.new()
	screen.aabb = AABB(Vector3(-.5,-.42,-.1),Vector3(1,.84,.32))
	meter.add_child(screen)
	var station := {"site":i, "screen":screen, "needle":needle,
		"rain":_display(meter,.17,.115), "flow":_display(meter,.17,.004),
		"status":_display(meter,.17,-.125)}
	_stations.append(station)
	screen.screen_entered.connect(_wake)
	screen.screen_exited.connect(_wake)
	_read_meter(station, _app.weather._rate())


func _dial(shell: Batch) -> void:
	var center := Vector3(-.205,-.047,.142)
	var last := center + Vector3.UP*.165
	for j in range(1,33):
		var next := center + Vector3.UP.rotated(Vector3.BACK,j*TAU/32)*.165
		shell.face(center,last,next,LIGHT)
		last = next
	for j in 17:
		var a := 1.95 - 3.9*j/16
		var at := center + Vector3.UP.rotated(Vector3.BACK,a)*.139
		var frame := shell.frame
		shell.frame = frame * Transform3D(Basis(Vector3.BACK,a),at)
		shell.box(Vector3.ZERO,Vector3(.007,.027 if j%4 == 0 else .013,.005),INK)
		shell.frame = frame
	shell.lettering("L/s",Vector3(-.205,-.116,.146),.082,.032,INK)
	shell.lettering("0",Vector3(-.302,-.095,.146),.027,.026,INK)
	shell.lettering("20",Vector3(-.112,-.095,.146),.044,.026,INK)


func _display(parent: Node, x: float, y: float) -> Label3D:
	var line := Label3D.new()
	line.font_size = 64
	line.pixel_size = .00071
	line.position = Vector3(x,y,.149)
	line.modulate = MINT
	line.double_sided = false
	line.outline_size = 0
	line.visibility_range_end = 16
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(line)
	return line


func _read_meter(station: Dictionary, rain: float) -> void:
	var i: int = station.site
	var flow: float = _flow(i)
	var live: bool = _grid.has_power(i)
	var power := "POWER ON" if live else "POWER OFF"
	if station.status.text != power:
		station.status.text = power
		station.status.modulate = MINT if live else AMBER
	var rate := "%.1f mm/h" % rain
	if station.rain.text != rate:
		station.rain.text = rate
	var amount := "%.2f L/s" % flow
	if station.flow.text != amount:
		station.flow.text = amount
		station.needle.rotation.z = 1.95 - 3.9*clampf(flow/20,0,1)


func _collision(body: StaticBody3D, pose: Transform3D, size: Vector3) -> void:
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	node.shape = shape
	node.transform = pose
	body.add_child(node)
