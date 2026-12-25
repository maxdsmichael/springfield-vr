## The pocket and the vent clip share a single 400 by 720 screen. The town owns
## the outing, the route and the clock. Local taps change pages or make a request.
extends Control

signal action(id: String)
signal read_changed(id: String, unread: bool)
signal changed
signal tax_reaction

const Round := preload("res://town/christmas/round.gd")
const Guide := preload("res://town/christmas/directions.gd")
const Art := preload("res://town/christmas/phone/phone_art.gd")
const StreetMap := preload("res://town/christmas/phone/street_map.gd")
const INK := Art.INK
const WHITE := Art.WHITE
const BLUE := Color("1467c6")
const MUTED := Color("455470")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const APPS := {
	"Messages": ["Messages", Color("51d586")],
	"Route": ["Stops", Color("ffaf3c")],
	"Map": ["Maps", Color("6fc6ff")],
	"Weather": ["Weather", Color("64dcf5")],
	"Car": ["Find Car", Color("b8a3ff")],
	"Suit": ["Wardrobe", Color("ffda53")]
}
const PAPER := Menu.WHITE
const GOLD := Menu.YELLOW
const PINE := Color("16554c")
const MINT := Color("b2e3d0")
const TABS := ["Messages", "Route", "Map"]
const ROWS := 6
var _face := Menu.font()
var _body := ThemeDB.fallback_font
var _art := Art.new(self)
var _sky := ColorRect.new()
var _sky_paint := ShaderMaterial.new()
var _texts := preload("res://town/christmas/phone/messages.gd").new()
var _conversation := preload("res://town/christmas/phone/conversation.gd").new()
var awake := true
var _announced := {}
var _preview := ""
var _from := ""
var _distance := 0
var _answering := false
var _map := StreetMap.new()
var units := preload("res://town/christmas/phone/units.gd").new()
var notice := preload("res://town/christmas/phone/weather_notice.gd").new()
var _forecast := false
var _reading := false
var _buttons := {}
var _data := {}
var _page := "Home"
var _driving := false
var _phase := ""
var _route_open := false
var _review := ""
var _last_frame := 0
var _target := {}
var _near := false
var _delivered := 0


func _ready() -> void:
	clip_contents = true
	set_process(false)
	_sky.name = "Town sky"
	_sky_paint.shader = preload("res://town/christmas/phone/wallpaper.gdshader")
	_sky_paint.set_shader_parameter("cloud_atlas",preload("res://textures/clouds.png"))
	_sky.material = _sky_paint
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky.show_behind_parent = true
	_sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_sky)
	_sky.hide()
	add_child(_map)
	_map.hide()
	add_child(_conversation)
	_conversation.hide()
	_conversation.changed.connect(_paper_changed)
	_conversation.follow_address.connect(_activate.bind("address"))
	# Let native buttons handle press, release and drag-off cancellation.
	# The ink, icons and labels share the same drawing as the page.
	var clear := StyleBoxEmpty.new()
	var ids := ["go","units", "alert", "directions", "close", "accept", "later", "replay", "suit", "finish", "end", "resume", "Home", "address", "reply"] + APPS.keys()
	for i in ROWS:
		ids.append(str(i))
	for id: String in _texts.LINES:
		ids.append("thread_"+id)
	for id: String in ids:
		var b := Button.new()
		b.name = id
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(state, clear)
		b.mouse_entered.connect(_refresh)
		b.mouse_exited.connect(_refresh)
		b.button_down.connect(_refresh)
		b.button_up.connect(_refresh)
		b.pressed.connect(_activate.bind(id))
		b.hide()
		add_child(b)
		_buttons[id] = b
	_buttons.address.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(notice)
	notice.opened.connect(_open_notice)
	notice.changed.connect(_refresh)
	notice.visibility_changed.connect(_warning_link)


func _refresh() -> void:
	queue_redraw()
	changed.emit()


func sleep_phone() -> void:
	awake = false
	_last_frame = 0
	notice.clear()
	_drop_preview()


func _process(dt: float) -> void:
	var before := _texts.elapsed
	var arrivals := _texts.tick(dt)
	set_process(not _texts._pending.is_empty())
	for id: String in arrivals:
		if not _reading_text(id):
			read_changed.emit(id,true)
			_announce()
	if not awake:
		if arrivals:
			_last_frame = 0
		return
	if _driving:
		return
	if _page == "Chat":
		if _texts.contact == "town" and not _texts._sent.has("beard") and before < _texts.REACT and _texts.elapsed >= _texts.REACT:
			tax_reaction.emit()
		for at: float in [_texts.WAIT,_texts.READ,_texts.ATTACH,_texts.COMPOSE,_texts.ENCLOSED,_texts.TYPED]:
			if before < at and _texts.elapsed >= at:
				_layout()
				break
		_conversation.animate()
		_refresh()
	elif _page == "Messages" or arrivals:
		_refresh()


func _reading_text(id: String) -> bool:
	return awake and not _driving and _page == "Chat" and _texts.contact == id


func _announce() -> void:
	if not awake or _driving or notice.visible or _forecast:
		return
	var seen := false
	for id: String in _texts.threads:
		var record: Dictionary = _data.mail[id]
		if not record.unread or _announced.get(id) == record.seq:
			continue
		_announced[id] = record.seq
		if _reading_text(id):
			read_changed.emit(id,false)
		elif _page != "Messages" and not seen:
			notice.show_message(id,_texts.who(id),_texts.preview(id))
		# The newest unopened message gets one banner. Older texts have badges.
		seen = true


func _open_notice() -> void:
	if notice.contact:
		_open_thread(notice.contact)
	else:
		_activate("alert")


func _open_thread(id: String) -> void:
	if _driving or id not in _texts.threads:
		return
	_drop_preview()
	_texts.select(id)
	_page = "Chat"
	read_changed.emit(id,false)
	present(_data)


func _paper_changed() -> void:
	var rect := _conversation.address_box()
	_place("address",rect,"Preview address in Maps",rect.has_area() and not _driving and _page == "Chat" and _texts.visible_link())
	_refresh()


func present(data: Dictionary) -> void:
	var prior := _phase
	_phase = data.phase
	var driving: bool = data.driving and _phase == "active"
	if not driving or not _driving or prior != _phase:
		_texts.present(data, prior != _phase and _phase != "done")
	if prior != _phase:
		_drop_preview()
		_announced.clear()
		notice.clear()
		_page = "Map" if _phase == "active" else "Home"
		if _phase == "active" and _answering:
			_page = "Chat"
			_texts._sent.erase("town")
			_texts.send("town")
		elif _phase == "later":
			_texts.select("town")
			_page = "Chat"
		set_process(not _texts._pending.is_empty())
		_answering = false
	_route_open = _phase in ["active", "done"]
	var forecast: bool = data.get("forecast", false)
	if not driving or (not forecast and data.get("weather", "") not in ["blizzard", "snowed_in"]):
		_reading = false
	if forecast and not _forecast and (driving or _page != "Weather"):
		notice.show_warning(driving)
	elif notice.visible:
		if notice.contact:
			if driving or _page == "Messages" or _reading_text(notice.contact) or not data.mail.has(notice.contact):
				notice.clear()
		elif not forecast or driving != _driving or (not driving and _page == "Weather"):
			notice.clear()
	_forecast = forecast
	_driving = driving
	_data = data
	if driving or (_preview and (_phase != "active" or _texts.stop(_preview).get("done",true))):
		_drop_preview()
	_announce()
	_target = {}
	_delivered = 0
	var destination: String = _preview if _preview else data.target
	for stop: Dictionary in data.stops:
		if stop.done:
			_delivered += 1
			if stop.id == _review:
				_target = stop
		elif stop.id == destination:
			_target = stop
	_near = data.near and not driving and destination == data.target and _phase == "active" and not _target.is_empty()
	# Room and car position updates need no new picture in Messages or Route.
	var frame := hash([_phase,_driving,_near,_page,_review,_preview,data.stops,data.target,data.santa,_texts.contact,
			data.get("replies",{}),data.mail,data.get("time",""),data.get("saved",true)])
	frame ^= hash([_forecast, _reading, data.get("weather", "snow")])
	if _driving or _page in ["Map","Car"]:
		frame ^= hash(data.get("car"))
		frame ^= hash([data.player, data.heading, data.distance, data.get("path")])
	if _driving:
		frame ^= hash([data.turn, data.turn_distance, data.street, data.get("then_turn"), data.get("road"), data.get("speed")])
	if frame == _last_frame:
		return
	_last_frame = frame
	_layout()
	_refresh()


func _drop_preview() -> void:
	_review = ""
	_preview = ""
	_from = ""


func _show_stop(stop: Dictionary) -> void:
	_drop_preview()
	_from = _page
	if stop.done:
		_review = stop.id
	else:
		_preview = stop.id
	_page = "Map"
	present(_data)


func _directions() -> Dictionary:
	if not _preview or _preview == _data.target:
		return _data
	var info := _data.duplicate()
	info.target = _preview
	info.near = false
	var walk: float = info.player.distance_to(_target.pos)
	if walk < 25. or info.get("roads",{}).is_empty():
		info.distance = roundi(walk)
		info.path = PackedVector2Array([info.player,_target.pos])
	else:
		var after := Vector2.INF
		for stop: Dictionary in info.stops:
			if stop.id != _preview and not stop.done:
				after = stop.pos
				break
		var guide := Guide.new(info.roads)
		info.merge(guide.drive(info.get("start",info.player),info.get("facing",Vector2.UP),_target.pos,_target.street,after),true)
	return info


func go_home() -> void:
	if not _driving:
		_drop_preview()
		_page = "Home"
		present(_data)


func _activate(id: String) -> void:
	if id == "units":
		units.toggle()
		_layout()
		_refresh()
		return
	if id in ["alert", "directions"]:
		if _driving:
			_reading = id == "alert"
		else:
			_drop_preview()
			_page = "Weather"
		present(_data)
		return
	if _driving:
		return
	if id in ["accept","later"]:
		if _phase in ["invite","later"] and _page == "Chat" and not _answering:
			_answering = id == "accept"
			action.emit(id)
		return
	if id == "address":
		if _page == "Chat" and _texts.visible_link() and _buttons.address.visible:
			_show_stop(_texts.stop(_texts.contact))
		return
	if id == "go":
		if _page=="Map" and _preview and _phase=="active" and not _target.done:
			var chosen := _preview
			_drop_preview()
			action.emit("pin:"+chosen)
			present(_data)
		return
	if id == "reply":
		if _page == "Chat" and _texts.can_reply():
			var reply := "beard" if _texts.contact == "town" else _texts.contact
			_texts.send(reply)
			set_process(true)
			_layout()
			_refresh()
			action.emit("reply:"+reply)
		return
	if id.begins_with("thread_"):
		_open_thread(id.trim_prefix("thread_"))
		return
	if id=="Home" and _page=="Chat":
		id = "Messages"
	elif id=="Home" and _from:
		id = _from
	if id in APPS or id in ["finish", "resume", "Home", "Chat"]:
		_drop_preview()
		_page = "Suit" if id == "resume" else id
		present(_data)
	elif id.is_valid_int():
		_show_stop(_data.stops[id.to_int()])
	else:
		action.emit(id)


func _layout() -> void:
	var active := _phase == "active"
	var message := _page == "Chat"
	var inbox := _page == "Messages"
	var route := _page == "Route"
	var home := _page == "Home"
	var nav := _driving or _page in ["Map","Car"]
	_sky.visible = not _driving and (message or _page in ["Home", "Suit", "Weather"])
	if _sky.visible:
		var minutes := str(_data.get("time", "15:24")).get_slice(":",1).to_float()
		_sky_paint.set_shader_parameter("hour", _hour()+minutes/60.)
		_sky_paint.set_shader_parameter("messages", message)
	_map.visible = nav and not _reading
	if not message or _driving:
		_conversation.leave()
	var units_action := "Switch to imperial units" if units.metric else "Switch to metric units"
	if _driving:
		# Do not hide a button between press and release on an 18 Hz map.
		for id: String in _buttons:
			if id not in ["units", "alert", "directions"]:
				_buttons[id].hide()
		_place("units", Rect2(299,616,98,101), units_action)
		_place("directions", Rect2(36,514,328,72), "Back to Maps", _reading)
		_warning_link()
		if not _reading:
			_map.show_route(Rect2(0,174,400,438), _data, _target)
		return
	_buttons.directions.hide()
	_buttons.alert.hide()
	_place("go",Rect2(288,529,96,69),"Go",not _preview.is_empty() and _page == "Map" and active)
	_place("units",Rect2(247,33,74,59),units_action,nav)
	if nav:
		var box := Rect2(0,96,400,358)
		if _page == "Car":
			var parking := _data.duplicate()
			parking.stops = []
			parking.path = PackedVector2Array()
			parking.near = true
			_map.show_route(box, parking, {})
		else:
			var info := _directions()
			_distance = info.distance
			_map.show_route(box,info,_target)
	_place("close",Rect2(322,31,72,61),"Put phone away")
	_place("Home",Rect2(4,31,61,61),"Messages" if message else ("Back" if _from else "Apps"),not home and _page != "finish")
	_place("accept", Rect2(13,506,244,90), Round.ACCEPT, message and not _route_open)
	_place("later", Rect2(267,518,120,66), "Later", message and not _route_open)
	_place("replay", Rect2(18,526,364,61), "Deliver again", _phase == "done" and _page == "Suit")
	_place("suit", Rect2(18,431,228 if active else 364,63),
			"Santa suit " + ("on" if _data.santa else "off"), _page == "Suit" and _route_open)
	_place("finish",Rect2(258,431,124,63),"End route",active and _page == "Suit")
	_place("end",Rect2(234,368,148,65),"End route",_page == "finish")
	_place("resume",Rect2(18,368,203,65),"Keep going",_page == "finish")
	var send := message and _texts.can_reply()
	var caption := str(_texts.LINES[_texts.contact][1]) if send else "Reply"
	if _texts.contact == "town":
		_place("reply", Rect2(311,520,69,75),Round.BEARD,send)
	else:
		_place("reply",Rect2(27,527,346,66),caption,send)
	if message:
		var bottom := 615.
		if not _route_open or send:
			bottom = 482.
		if _texts.draft():
			bottom = 445.
		_conversation.show_thread(_texts,_data,bottom)
		_paper_changed()
	else:
		_buttons.address.hide()
	for id: String in _texts.LINES:
		var row := _texts.threads.find(id)
		_place("thread_"+id,Rect2(0,98+64*row,400,64),_texts.who(id),inbox and row >= 0)
	var col := 0
	for id: String in APPS:
		var unlocked := _route_open or id in ["Messages","Weather","Car"]
		if id == "Car" and not _data.has("car"):
			unlocked = false
		if home and unlocked:
			_place(id,Rect2(16+(col%3)*125,205+floorf(col/3.)*138,117,124),APPS[id][0])
			col += 1
		elif not home and id in _dock() and unlocked and _page != "finish":
			_place(id,Rect2(6+_dock().find(id)*130,620,128,96),APPS[id][0])
		else:
			_buttons[id].hide()
	for i in ROWS:
		var b: Button = _buttons[str(i)]
		b.visible = route and i < _data.stops.size()
		if b.visible:
			var stop: Dictionary = _data.stops[i]
			b.disabled = stop.done and active
			_place(str(i),Rect2(0,99+i*85,400,85),stop.name + ", " + stop.to)


func _place(id: String, box: Rect2, caption: String, shown := true) -> void:
	var b: Button = _buttons[id]
	b.visible = shown
	if shown:
		b.position = box.position
		b.size = box.size
		b.accessibility_name = caption


func _colour(id: String, resting: Color) -> Color:
	match _buttons[id].get_draw_mode():
		BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED:
			return Color("ffb345")
		BaseButton.DRAW_HOVER:
			return resting.lightened(.12) if resting != WHITE else Color("d6e9ff")
	return resting


func _button(id: String, fill: Color, pixels := 23, send := false) -> void:
	var b: Button = _buttons[id]
	if b.visible:
		var box := b.get_rect()
		var paint := _colour(id,fill)
		var tint := WHITE if fill==BLUE and paint.r<.79 else INK
		_art.box(box,paint,roundi(box.size.y*.49),2)
		if send:
			var at := Vector2(box.end.x-36,box.get_center().y)
			_art.box(Rect2(at-Vector2(19,19),Vector2(38,38)),tint,19)
			draw_line(at+Vector2(0,10),at-Vector2(0,10),paint,4.,true)
			draw_polyline(PackedVector2Array([at+Vector2(-9,-1),at-Vector2(0,10),at+Vector2(9,-1)]),paint,4.,true)
			box.size.x -= 55
		if id == "accept":
			_paragraph(b.accessibility_name,box.grow_individual(-27,-10,-2,-10),20,tint,_face)
		else:
			_label(b.accessibility_name,box.grow(-9),pixels,tint,CENTER)


func _label(words: String, box: Rect2, pixels: int, colour := INK, align := HORIZONTAL_ALIGNMENT_LEFT, font: Font = null) -> void:
	var f := font if font else _face
	while pixels > 12 and f.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x > box.size.x:
		pixels -= 1
	var y := box.get_center().y + (f.get_ascent(pixels) - f.get_descent(pixels))*.5
	draw_string(f,Vector2(box.position.x,roundf(y)),words,align,box.size.x,pixels,colour)


func _paragraph(words: String, box: Rect2, pixels: int, colour := INK, font: Font = null) -> void:
	var f := font if font else _body
	var extent := f.get_multiline_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,box.size.x,pixels)
	while pixels > 13 and extent.y > box.size.y:
		pixels -= 1
		extent = f.get_multiline_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,box.size.x,pixels)
	var baseline := box.get_center().y - extent.y*.5 + f.get_ascent(pixels)
	draw_multiline_string(f,Vector2(box.position.x,roundf(baseline)),words,HORIZONTAL_ALIGNMENT_LEFT,box.size.x,pixels,-1,colour)


func _draw() -> void:
	if _data.is_empty():
		return
	if not _sky.visible:
		draw_rect(Rect2(0,0,400,720),WHITE)
	if _driving:
		_navigation()
		return
	match _page:
		"Home":
			_home()
		"Messages":
			_texts.draw_inbox(self)
		"Chat":
			_messages()
		"Suit":
			_art.app(Vector2(200,219),"Suit",1.9,APPS.Suit[1])
			_label("Santa suit" if _data.santa else "Everyday clothes",Rect2(20,308,360,63),30,WHITE,CENTER)
			_controls()
		"Weather":
			_weather()
		"Route":
			_stops()
		"Map","Car":
			_destination()
		"finish":
			_label("End this route?",Rect2(24,172,352,65),33,INK,CENTER)
			_paragraph("Next time, all six presents go back in the trunk.",Rect2(35,245,330,95),23)
			_button("resume",BLUE)
			_button("end",WHITE)
	_header()
	if _page not in ["Home","finish"]:
		_tabs()


func _hour() -> int:
	return int(str(_data.get("time","15:24")).get_slice(":",0))


func _clock() -> String:
	var h := _hour()
	return "%d:%s %s" % [(h+11)%12+1, str(_data.get("time","15:24")).get_slice(":",1), "PM" if h>=12 else "AM"]


func _header() -> void:
	draw_rect(Rect2(0,0,400,31),INK)
	for i in 4:
		_art.box(Rect2(14+i*6,20-i*4,4,5+i*4),WHITE,1)
	_label("SpringBell" if _data.get("saved",true) else "Save failed",Rect2(46,0,96,30),15,WHITE if _data.get("saved",true) else GOLD)
	_label(_clock(),Rect2(140,0,120,30),17,WHITE,CENTER)
	_art.box(Rect2(349,8,34,16),INK,4,2,WHITE)
	_art.box(Rect2(353,12,21,8),Color("69e8a6"),1)
	_art.box(Rect2(384,12,3,8),WHITE,1)
	if _page != "Home":
		draw_rect(Rect2(0,31,400,63),WHITE)
		draw_rect(Rect2(0,94,400,2),INK)
		if _page != "finish":
			_chevron(Vector2(35,62),-PI/2,_colour("Home",INK))
		if _page=="Chat":
			var title := _texts.who(_texts.contact)
			_art.avatar(Vector2(101,62),title,_texts.contact)
			_label(title,Rect2(138,33,184,57),27)
		else:
			var title := "Deliveries" if _page == "finish" else str(APPS[_page][0])
			if _page == "Route":
				title = "Stops  %d/%d" % [_delivered,_data.stops.size()]
			if _page in ["Map", "Car"]:
				_label(title,Rect2(66,34,177,55),26,INK,CENTER)
				_art.box(Rect2(249,40,69,44),_colour("units",Color("deedff")),14)
				_label("km" if units.metric else "mi",Rect2(251,39,65,45),22,BLUE,CENTER)
			else:
				_label(title,Rect2(66,34,253,55),26,INK,CENTER)
	# A down chevron puts the handset away. Back opens the app grid.
	_chevron(Vector2(360,62),PI,_colour("close",WHITE if _page == "Home" else INK))


func _chevron(at: Vector2, angle: float, tint: Color) -> void:
	draw_set_transform(at,angle)
	draw_polyline(PackedVector2Array([Vector2(-12,5),Vector2(0,-7),Vector2(12,5)]),tint,5.,true)
	draw_set_transform(Vector2.ZERO)


func _home() -> void:
	_label(_clock(),Rect2(10,58,380,85),58,WHITE,CENTER)
	_label("Christmas Eve",Rect2(15,151,370,37),23,WHITE,CENTER)
	for id: String in APPS:
		var b: Button = _buttons[id]
		if not b.visible:
			continue
		var r := b.get_rect()
		_icon(id,r.get_center()-Vector2(0,17),1.)
		var p := Vector2(r.position.x,r.end.y-8)
		draw_string_outline(_face,p,b.accessibility_name,CENTER,r.size.x,18,5,INK)
		draw_string(_face,p,b.accessibility_name,CENTER,r.size.x,18,WHITE)


# A dismissed alert leaves a way back to Weather on the mounted map.
func _warning_link() -> void:
	var show_link := _driving and not _reading and _warning() and not notice.visible
	_place("alert", Rect2(6,180,79,79), "Open Weather warning", show_link)
	if _map.weather_link != show_link:
		_map.weather_link = show_link
		_map.queue_redraw()


func _warning() -> bool:
	return _forecast or _data.get("weather","") in ["blizzard","snowed_in"]


func _bulletin() -> String:
	return "Heavy snow is moving in. Gusts could cut visibility to zero." if _forecast else "Blowing snow is causing whiteouts across Springfield."


func _weather_detail(y: float) -> void:
	var low := "−24°C" if units.metric else "−11°F"
	var sky := "Flurries now" if _forecast else "Blowing snow"
	_art.box(Rect2(17,y,366,266),WHITE,25,2)
	_art.app(Vector2(64,y+46),"Weather",.6,APPS.Weather[1],true)
	_label("Blizzard Warning",Rect2(109,y+15,253,39),25,Color("922736"))
	_label("Springfield  ·  Tonight",Rect2(109,y+51,250,28),19,MUTED)
	draw_line(Vector2(39,y+95), Vector2(361,y+95),Color("d5d7df"),2.)
	_paragraph(_bulletin(),Rect2(40,y+100,321,104),22)
	_label(sky,Rect2(40,y+209,183,37),21)
	_label("Low " + low,Rect2(210,y+209,150,37),21,BLUE,HORIZONTAL_ALIGNMENT_RIGHT)


func _weather() -> void:
	var mode: String = _data.get("weather","snow")
	_label("Springfield",Rect2(16,121,368,53),34,WHITE,CENTER)
	if _warning():
		_art.flurries(Vector2(200,236))
		_weather_detail(310.)
		return
	var description := mode.replace("_"," ").capitalize()
	_label(description,Rect2(20,191,360,76),42,WHITE,CENTER)
	if mode in ["flurries","snow"]:
		_art.flurries(Vector2(200,335))
	else:
		_art.app(Vector2(200,335),"Weather",1.32,APPS.Weather[1])
	_art.box(Rect2(27,422,346,82),WHITE,22,2)
	_label("No active warnings",Rect2(43,429,314,68),22,MUTED,CENTER)


func _icon(id: String, at: Vector2, factor: float) -> void:
	_art.app(at,id,factor,_colour(id,APPS[id][1]))
	if id != "Messages":
		return
	var unread := 0
	for key: String in _texts.threads:
		if _data.mail[key].unread:
			unread += 1
	if unread > 0:
		var size := 34. if factor > .8 else 26.
		var box := Rect2(at+Vector2(33,-32)*factor-Vector2.ONE*size*.5,Vector2.ONE*size)
		_art.box(box,Color("d92943"),int(size*.5),2,WHITE)
		_label(str(unread),box,20 if factor > .8 else 16,WHITE,CENTER)


func _messages() -> void:
	if _texts.draft():
		_texts.draw_draft(self)
	elif not _route_open or _texts.can_reply():
		draw_rect(Rect2(0,482,400,133),WHITE)
		draw_line(Vector2(0,482),Vector2(400,482),INK,2.,true)
		if _route_open:
			_label("Reply",Rect2(27,491,350,30),19,MUTED)
			_button("reply",BLUE,21,true)
		else:
			_label("Reply",Rect2(22,482,356,24),16,MUTED)
			_button("accept",BLUE,23,true)
			_button("later",WHITE,23)


func _controls() -> void:
	draw_rect(Rect2(0,413,400,207),WHITE)
	draw_line(Vector2(0,413),Vector2(400,413),INK,2.,true)
	var r: Rect2 = _buttons.suit.get_rect()
	var centre := r.get_center().y
	var x := r.end.x-79
	_art.box(r,_colour("suit",Color("dee9f8")),18)
	_label("Santa suit",Rect2(31,centre-21,x-35,42),21)
	var on: bool = _data.santa
	_art.box(Rect2(x,centre-18,66,36),PINE if on else MUTED,18)
	draw_circle(Vector2(x+(48 if on else 18),centre),14,WHITE,true,-1,true)
	_button("finish",WHITE,18)
	_button("replay",BLUE)
	if _phase == "active" and not _target.is_empty():
		_label("Next stop",Rect2(24,514,350,30),17,MUTED)
		_label(_target.name,Rect2(24,541,350,47),26)


func _stops() -> void:
	for i in mini(ROWS,_data.stops.size()):
		var stop: Dictionary = _data.stops[i]
		var b: Rect2 = _buttons[str(i)].get_rect()
		var y := b.get_center().y
		var chosen: bool = stop.id == _data.target
		var paint := Color("ddecff") if chosen else WHITE
		draw_rect(b, _colour(str(i),paint))
		if i > 0:
			draw_line(b.position+Vector2(82,0),b.position+Vector2(400,0),Color("c6cad3"),1.)
		var at := Vector2(44,y)
		var tint := PINE if stop.done else (BLUE if chosen else Color("e2e9f4"))
		draw_circle(at,25,tint,true,-1,true)
		if stop.done:
			_tick(at,WHITE,1.22)
		else:
			_label(str(i+1),Rect2(20,y-21,48,42),24,WHITE if chosen else INK,CENTER)
		_label(stop.name,Rect2(85,y-34,257,35),23,INK)
		_label(stop.to+"  ·  "+stop.gift,Rect2(85,y+2,275,28),18,MUTED,HORIZONTAL_ALIGNMENT_LEFT,_body)
		if not stop.done or _phase=="done":
			_chevron(Vector2(370,y),PI/2,BLUE)


func _destination() -> void:
	var y := _map.get_rect().end.y
	draw_rect(Rect2(0,y,400,2),INK)
	if _page == "Car":
		var d := roundi(_data.player.distance_to(_data.car))
		_art.app(Vector2(59,y+74),"Car",.88,APPS.Car[1])
		_label("Pink sedan",Rect2(115,y+22,264,44),27)
		_label("Right here" if d<=3 else units.distance(d) + " to the trunk",Rect2(115,y+68,272,43),24,BLUE)
		return
	if _target.is_empty():
		_label("Everyone’s home",Rect2(21,y+11,358,45),29)
		_paragraph("Tap a stop to see what you can try there.",Rect2(21,y+60,358,76),21)
		return
	var distance := _distance
	if _review:
		distance = roundi(_data.player.distance_to(_target.pos))
	_label(_target.name,Rect2(21,y+10,264,42),27)
	_label(units.distance(distance),Rect2(284,y+10,97,42),24,BLUE,HORIZONTAL_ALIGNMENT_RIGHT)
	if _preview:
		_label(_target.to+"  ·  "+_target.gift,Rect2(21,y+55,256,34),20)
		_label(_target.get("address",_target.name),Rect2(21,y+96,255,43),20,MUTED)
		_button("go",BLUE,27)
		return
	_label(_target.to+"  ·  "+_target.gift,Rect2(21,y+54,358,31),21,INK)
	var note: String = _target.hint
	if not _target.done:
		note = "Next stop   ·   " + _target.get("address",_target.name)
		if _near:
			note = "Arrived   ·   " + _target.get("address",_target.name)
	_paragraph(note,Rect2(21,y+90,358,61),19,MUTED)


func _dock() -> Array:
	return TABS if _route_open else ["Messages","Weather","Car"]


func _tabs() -> void:
	draw_rect(Rect2(0,615,400,105),Color("eef4fa"))
	draw_line(Vector2(0,615),Vector2(400,615),Color("aabad1"),2.)
	for id: String in _dock():
		if not _buttons[id].visible:
			continue
		var box: Rect2 = _buttons[id].get_rect()
		var at := box.get_center()-Vector2(0,12)
		_icon(id,at,.64)
		_label(APPS[id][0],Rect2(at.x-61,at.y+26,122,31),18,BLUE if id==_page else INK,CENTER)
		if _page==id or (_page=="Chat" and id=="Messages"):
			_art.box(Rect2(at.x-31,614,62,5),BLUE,2)

# Shallow, high-contrast guidance bands keep the junction visible on the vent.
func _turn_icon(turn: String, at: Vector2, scale_by: float, tint: Color) -> void:
	draw_set_transform(at, 0, Vector2(-1 if turn == "Left" else 1, 1) * scale_by)
	if turn == "Arrived":
		_tick(Vector2.ZERO, tint, 4.0)
	elif turn == "Turn around":
		draw_arc(Vector2.ZERO, 25, PI, TAU, 24, tint, 15, true)
		draw_line(Vector2(25, 0), Vector2(25, 41), tint, 15)
		draw_colored_polygon(PackedVector2Array([Vector2(-47,-3), Vector2(-25,30), Vector2(-3,-3)]), tint)
	elif turn in ["Right", "Left"]:
		draw_line(Vector2(-24,41), Vector2(-24,4), tint, 17, true)
		draw_arc(Vector2(-4,4), 20, PI, PI*1.5, 12, tint, 17, true)
		draw_line(Vector2(-4,-16), Vector2(13,-16), tint, 17, true)
		draw_colored_polygon(PackedVector2Array([Vector2(10,-45), Vector2(49,-16), Vector2(10,13)]), tint)
	else:
		draw_line(Vector2(0,41), Vector2(0,-11), tint, 17, true)
		draw_colored_polygon(PackedVector2Array([Vector2(-31,-9), Vector2(0,-47), Vector2(31,-9)]), tint)
	draw_set_transform(Vector2.ZERO)


func _navigation() -> void:
	var ocean := Color("0a4a49")
	draw_rect(Rect2(0, 0, 400, 174), ocean)
	var turn: String = _data.turn
	var distance := units.distance(_data.turn_distance) if _data.turn_distance > 2 else "Now"
	if turn == "Arrived":
		distance = "Park here"
	elif turn == "Turn around":
		distance = "Turn around"
	if not notice.visible or notice.position.y < 0.:
		_turn_icon(turn, Vector2(63, 63), 1.06, PAPER)
		_label(distance, Rect2(132, 2, 252, 73), 62, PAPER)
		_label(_data.street, Rect2(133, 69, 254, 47), 33, MINT)
	var after: String = _data.get("then_turn", "")
	draw_rect(Rect2(0, 120, 400, 54), PINE)
	if notice.visible:
		# Keep the next manoeuvre visible below the temporary banner.
		_turn_icon(turn, Vector2(29, 146), .39, GOLD)
		_label(distance, Rect2(61,119,114,53), 26, PAPER)
		_label(_data.street, Rect2(177,119,207,53), 22, MINT, HORIZONTAL_ALIGNMENT_RIGHT)
	elif after in ["Left", "Right"]:
		_label(turn, Rect2(22, 119, 148, 53), 26, PAPER)
		_label("Then", Rect2(178, 119, 78, 53), 22, MINT)
		_turn_icon(after, Vector2(272, 147), .4, GOLD)
		_label(after, Rect2(307, 119, 84, 53), 23, GOLD)
	else:
		var hint := "Continue straight" if turn == "Straight" else "Turn " + turn.to_lower()
		if turn == "Arrived":
			hint = "Take the gift to the door"
		elif turn == "Turn around":
			hint = "When clear"
		_label(hint, Rect2(19, 119, 362, 53), 25, PAPER)
	if _reading:
		draw_rect(Rect2(0,174,400,438), Color("203955"))
		_weather_detail(215.)
		_button("directions", WHITE)
	draw_rect(Rect2(0, 612, 400, 108), PAPER)
	draw_rect(Rect2(0, 612, 400, 5), Color("87b5b4"))
	if not _target.is_empty():
		_label(_target.name, Rect2(17, 621, 275, 47), 33, INK)
		var remaining := units.distance(_data.distance) + " to go" if turn != "Arrived" else "You’re here"
		_label(remaining, Rect2(18, 665, 274, 43), 27, PINE)
	draw_circle(Vector2(347,666), 43, ocean, true, -1, true)
	_label(units.speed(_data.get("speed", 0)), Rect2(305, 626, 84, 50), 39, PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	_label(units.speed_unit(), Rect2(305, 672, 84, 24), 17, MINT, HORIZONTAL_ALIGNMENT_CENTER)


func _tick(at: Vector2, tint: Color, factor := 1.0) -> void:
	draw_polyline(PackedVector2Array([at + Vector2(-8,0)*factor, at + Vector2(-2,6)*factor,
			at + Vector2(9,-6)*factor]), tint, 4 * factor, true)
