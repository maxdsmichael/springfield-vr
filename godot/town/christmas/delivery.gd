extends Node3D
## The PC town owns weather, travel, hands and the car. This outing only
## borrows them. No delivery changes a resident's ordinary interactions.

const Round := preload("res://town/christmas/round.gd")
const Guide := preload("res://town/christmas/directions.gd")
const Stop := preload("res://town/christmas/parcels/stop.gd")
const LOOKS := {
	"flanders": Vector2(1.66, 6.02), "row-03": Vector2(-2.32, 3.55),
	"school": Vector2(2.12, 4.42), "moes": Vector2(2.20, 1.94),
	"plant": Vector2(-2.74, 4.13), "kwik": Vector2(1.88, 3.93)
}
var phone := preload("res://town/christmas/handset.gd").new()
var suit := preload("res://town/christmas/costume/suit.gd").new()
var visitors := preload("res://town/christmas/neighbors.gd").new()
var rounds: Round
var parcels := {}
var trunk := preload("res://town/christmas/parcels/trunk.gd").new()
var sedan: Node3D
var _town: Node
var _guide: Guide
var _route_stops: Array[Dictionary] = []
var _stops: Array[Dictionary] = []
var broadcast := preload("res://town/christmas/broadcast.gd").new()
var evening := preload("res://town/christmas/evening.gd").new()
var _clock := Timer.new()
var _notice: Node
var _timeout := Timer.new()
var _parked := false
var _blocks: Array[Dictionary] = []
var _nearby: Array[Dictionary] = []
var _map_cell := Vector2i.MAX
var _last_car := Transform3D.IDENTITY
var _last_speed := -1
var _last_warning := false
var _last_weather := ""
var _last_target := ""


func setup(app: Node, pink: Node3D) -> void:
	_town = app
	sedan = pink
	var testing := "--run-shot-script" in OS.get_cmdline_user_args()
	rounds = Round.new("" if testing else "user://santa-route-v1.json")
	_guide = Guide.new(app.roads)
	_build_map(app.lots)
	add_child(visitors)
	visitors.setup(app.head)
	for id: String in Round.STOPS:
		var stop: Dictionary = Round.STOPS[id].duplicate()
		stop.id = id
		# The phone can open during placement, before the first full sync.
		stop.done = id in rounds.delivered
		stop.bonus = id in rounds.stars
		var lot: Dictionary = app.lots[app.index[id]]
		var at: Vector2 = LOOKS[id]
		var location: Vector3 = app._on_ground(lot.entry + Vector3(at.x,0,at.y))
		location.y += .014
		stop.pos = Vector2(location.x,location.z)
		stop.street = lot.street
		var avenue: String = app.roads.avenues[_guide._nearest(app.roads.zs, lot.street)]
		stop.address = "744 " + avenue if id == "flanders" else avenue
		var prop := Stop.new()
		prop.name = "Gift for " + stop.to
		add_child(prop)
		prop.global_position = location
		prop.setup(app,stop,visitors.visit(stop,location,app.shells.paint))
		prop.offered.connect(_offer)
		prop.lifted.connect(_lifted)
		parcels[id] = prop
		_stops.append(stop)
	for id: String in Round.ROUTE:
		_route_stops.append(_stops[Round.STOPS.keys().find(id)])
	sedan.prop.add_child(trunk)
	trunk.transform = sedan.SEAT.affine_inverse()
	trunk.setup(app, parcels.values(), sedan)
	add_child(phone)
	phone.setup(app, sedan)
	phone.action.connect(act)
	phone.screen.read_changed.connect(rounds.read)
	phone.changed.connect(_display)
	add_child(suit)
	suit.setup(app,trunk)
	_connect_visits()
	_build_notice()
	broadcast.setup(app, sedan._one.radio)
	add_child(_clock)
	_clock.wait_time = .20
	_clock.timeout.connect(_refresh)
	app.player_positioned.connect(_start, CONNECT_ONE_SHOT)


# The same building footprints and spatial index as the town. Store each
# outline just once. Refresh the local list on crossing a 24 m tile edge.
func _build_map(lots: Array) -> void:
	for lot: Dictionary in lots:
		var r: Rect2 = lot.rect
		var p := r.position
		var q := r.end
		_blocks.append({"id":lot.id, "corners":PackedVector2Array([
			p, Vector2(q.x, p.y), q, Vector2(p.x, q.y)]),
			"height":float(lot.height), "bounds":r})


func _around(here: Vector2) -> Array[Dictionary]:
	var tile := Vector2i((here / 24.).floor())
	if tile == _map_cell:
		return _nearby
	_map_cell = tile
	_nearby = []
	var cell := Vector2i((here / 48.).floor())
	var area := Rect2(Vector2(tile) * 24., Vector2(24,24)).grow(120.)
	for x in range(cell.x - 3, cell.x + 4):
		for y in range(cell.y - 3, cell.y + 4):
			var group := Vector2i(x,y)
			if _town._cells.has(group):
				for idx: int in _town._cells[group]:
					var block := _blocks[idx]
					if area.intersects(block.bounds):
						_nearby.append(block)
	return _nearby


func _following(target: String) -> Vector2:
	for stop: Dictionary in _route_stops:
		if stop.id != target and not stop.done:
			return stop.pos
	return Vector2.INF


func _start() -> void:
	# Park the family's actual car on Evergreen Terrace for the outing.
	sedan.go(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(7, -.34, 15)))
	_town.seasons.choose("christmas")
	evening.begin(_town, rounds.delivered.size())
	_sync()
	if not get_viewport().use_xr and rounds.phase == "invite":
		_town.player.spawn(_town._on_ground(Vector3(8.2,0,12.1)), 0.)
		_town.travel._update_area()
		phone.toggle()
	elif get_viewport().use_xr and rounds.phase == "invite":
		Haptics.thud(_town.player.left, .20)


func _connect_visits() -> void:
	# Listen to the real objects. Opening a message alone never earns a star.
	var home: Node = _town.house.get_node("flanders")
	for item in get_tree().get_nodes_in_group(Holdable.GROUP):
		if item is Carried and item.looks and home.is_ancestor_of(item.looks) and String(item.looks.name).begins_with("cocoa mug"):
			item.taken.connect(_bonus.bind("flanders").unbind(1))
	for bed in _town.organ.manuals:
		bed.key_pressed.connect(_bonus.bind("row-03").unbind(2))
	_town.storefronts.boards.school.lid.opened.connect(_bonus.bind("school"))
	var table: Node = _town.house.get_node("moes").find_child("pool bed",true,false)
	table.get_meta("behaviour").table.impact.connect(_pool)
	for knob in _town.console._dials:
		if knob:
			knob.turned.connect(_bonus.bind("plant").unbind(1))
	_town.get_node("Groceries/Register").drawer.opened.connect(_bonus.bind("kwik"))


func _pool(kind: String, _where: Vector2, _speed: float) -> void:
	if kind == "cue":
		_bonus("moes")


func _bonus(id: String) -> void:
	if _town.opening.active or not rounds.bonus(id,_time()):
		return
	_notice.hide()
	Haptics.pulse(_town.player.right,.23,.08,115.)
	_sync()


func _build_notice() -> void:
	if get_viewport().use_xr:
		var note := Label3D.new()
		note.font = Menu.font()
		note.font_size = 30
		note.pixel_size = .00062
		note.position = Vector3(0,-.24,-1.05)
		note.outline_size = 9
		note.no_depth_test = true
		_town.head.add_child(note)
		_notice = note
	else:
		var layer := CanvasLayer.new()
		layer.layer = 9
		add_child(layer)
		var note := Label.new()
		note.add_theme_font_override("font",Menu.font())
		note.add_theme_font_size_override("font_size",18)
		note.add_theme_color_override("font_color",Menu.INK)
		note.add_theme_stylebox_override("normal",Menu._box(Menu.CREAM,3,14,4,Vector2(16,10)))
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(note)
		note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		note.grow_horizontal = Control.GROW_DIRECTION_BOTH
		note.position.y = 24.
		_notice = note
	_notice.hide()
	add_child(_timeout)
	_timeout.one_shot = true
	_timeout.timeout.connect(_notice.hide)


func _notify(text: String) -> void:
	if phone.open or sedan.driven:
		return
	_notice.text = text
	_notice.show()
	_timeout.start(4.2)
	if get_viewport().use_xr:
		Haptics.pulse(_town.player.left,.28,.09,127.)


func _sync() -> void:
	var live := rounds.phase in ["active","done"]
	broadcast.enabled = rounds.phase == "active"
	for stop in _stops:
		stop.done = stop.id in rounds.delivered
		stop.bonus = stop.id in rounds.stars
		var parcel: Stop = parcels[stop.id]
		if not live or (parcel.done and not stop.done):
			parcel.reset()
		elif stop.done and not parcel.done:
			parcel.receive(false)
	trunk.set_active(rounds.phase == "active")
	if not live:
		visitors.clear()
	suit.wear(rounds.santa)
	_display()


func _display() -> void:
	var docked: bool = sedan.driven and rounds.phase == "active"
	phone.dock(docked)
	_clock.wait_time = 1. / 18. if docked else .20
	_last_target = ""
	if phone.open or sedan.driven:
		_notice.hide()
	if phone.open or rounds.phase in ["active","done"]:
		if _clock.is_stopped():
			_clock.start()
	else:
		_clock.stop()
	_refresh()


func _refresh() -> void:
	if rounds.phase in ["active", "done"]:
		evening.step(rounds.delivered.size(), _town.opening.active or _town.menu.visible,
				sedan.driven and absf(sedan.speed) > 1.0)
	broadcast.step()
	if _town.opening.active:
		if not _parked:
			_parked = true
			hide()
			trunk.set_active(false)
			_notice.hide()
		return
	if _parked:
		show()
		trunk.set_active(rounds.phase == "active")
		_parked = false
	var eye: Vector3 = _town.head.global_position
	var driving: bool = sedan.driven
	var warning := rounds.phase == "active" and evening.warning()
	var kmh := roundi(absf(sedan.speed) * 3.6)
	if driving and rounds.phase == "active":
		if _last_car == sedan.global_transform and kmh == _last_speed and _last_target == rounds.target() and _last_warning == warning and _last_weather == _town.weather.mode:
			return
		_last_warning = warning
		_last_weather = _town.weather.mode
		_last_car = sedan.global_transform
		_last_target = rounds.target()
		_last_speed = kmh
	if rounds.phase in ["active","done"]:
		for stop: Dictionary in _stops:
			var place: Stop = parcels[stop.id]
			var d := eye.distance_to(place.global_position)
			visitors.show_guest(stop.id, d, place.done)
			if place.done:
				place.gift.body.visible = visitors.guests[stop.id].get_meta("detail",3) == 0
	if rounds.phase == "active" and not driving:
		trunk.check_distance(eye)
	if not phone.open and not (driving and rounds.phase == "active"):
		return
	var target := rounds.target()
	var near := nearest()
	var base: Node3D = sedan if driving else _town.head
	var here := Vector2(base.global_position.x, base.global_position.z)
	var front := -base.global_basis.z
	var facing := Vector2(front.x,front.z).normalized()
	var time: Dictionary = _town.house.time_dict()
	var data := {"phase":rounds.phase, "replies":rounds.replies, "mail":rounds.mail, "saved":rounds.saved,
		"stops":_route_stops,"target":target,"near":not near.is_empty() and near==target,"santa":rounds.santa,
		"player":here,"heading":atan2(facing.x,-facing.y),"driving":driving,
		"roads":_town.roads, "speed":kmh, "time":"%02d:%02d" % [time.hour,time.minute],
		"distance":0,"turn":"Straight","street":"","turn_distance":0}
	data.buildings = _around(here)
	data.works = _town.lots[_town.index.plant].rect.get_center()
	data.weather = _town.weather.mode
	data.forecast = warning
	var start := here
	if not driving:
		var car := trunk.to_global(trunk.LATCH)
		data.car = Vector2(car.x,car.z)
		start = Vector2(sedan.global_position.x, sedan.global_position.z)
		facing = Vector2(-sedan.global_basis.z.x, -sedan.global_basis.z.z).normalized()
		data.start = start
		data.facing = facing
	if target:
		var stop: Dictionary = _stops[Round.STOPS.keys().find(target)]
		# Preview the same drive while standing beside the car. A door in
		# walking range instead leads from the player's actual position.
		if not driving and here.distance_to(stop.pos) < 25.:
			data.distance = roundi(here.distance_to(stop.pos))
			data.path = PackedVector2Array([here,stop.pos])
		else:
			data.merge(_guide.drive(start, facing, stop.pos, stop.street, _following(target)), true)
	phone.screen.present(data)


func nearest() -> String:
	if rounds.phase != "active" or sedan.driven or _town.opening.active:
		return ""
	for stop: Dictionary in _stops:
		if not stop.done:
			var p: Vector3 = parcels[stop.id].to_local(_town.head.global_position)
			if p.y > -.2 and p.y < 2.7 and p.z > -.6 and Vector2(p.x,p.z).length() <= 2.6:
				return stop.id
	return ""


func _lifted(id: String) -> void:
	# Let the box speak for itself. Only flag a different destination.
	if id != rounds.target():
		_notify("%s   ·   %s" % [Round.STOPS[id].to,Round.STOPS[id].gift])
	else:
		_notice.hide()


func _offer(id: String, hand: XRController3D) -> void:
	var parcel: Stop = parcels[id]
	var at := parcel.gift.where()
	var eye: Vector3 = _town.head.global_position
	if sedan.driven or _town.opening.active or not parcel.in_reach(eye, at) or not rounds.give(id,_time()):
		trunk.stow(Round.STOPS.keys().find(id))
		var other := nearest()
		if other and other != id and parcels[other].in_reach(eye,at):
			visitors.redirect(Round.STOPS[other].merged({"id":other}), Round.STOPS[id].to)
			_notify("Wrong tag   ·   Gift back in the trunk")
		elif eye.distance_to(trunk.to_global(trunk.LATCH)) > 1.65:
			_notify("Back in the trunk   ·   Release over their hand")
		return
	parcel.receive(true)
	Haptics.thud(hand,.28)
	Sounds.play("land_soft", parcel.palm.origin, -19.)
	phone.pocket()
	_sync()
	var stop: Dictionary = _stops[Round.STOPS.keys().find(id)]
	visitors.greet(stop)
	_notice.hide()


func act(id: String) -> void:
	if sedan.driven or _town.opening.active:
		return
	match id:
		"accept","replay":
			broadcast.reset()
			if id == "accept":
				rounds.accept()
			else:
				rounds.replay()
			if rounds.phase == "active":
				_stamp("town")
			if rounds.phase == "active" and _town.seasons.holiday != "christmas":
				_town.seasons.choose("christmas")
			if rounds.phase == "active":
				evening.begin(_town, 0)
		"later":
			rounds.later()
			phone.pocket()
		"close":
			phone.pocket()
			return
		"suit":
			rounds.suit()
		"end":
			broadcast.reset()
			_timeout.stop()
			_notice.hide()
			rounds.retire()
			phone.pocket()
		_:
			if id.begins_with("reply:"):
				_stamp(id.trim_prefix("reply:"))
			elif id.begins_with("pin:"):
				rounds.pin(id.trim_prefix("pin:"),_time())
	_sync()


func _time() -> String:
	var time: Dictionary = _town.house.time_dict()
	return "%02d:%02d" % [time.hour, time.minute]


func _stamp(contact: String) -> void:
	rounds.reply(contact,_time())
