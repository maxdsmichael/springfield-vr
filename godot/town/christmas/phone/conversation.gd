extends Control
## The glass clips the paper. The header, composer and dock stay outside
## this control, so only the messages move under a thumb or mouse wheel.

signal follow_address
signal changed

const Art := preload("res://town/christmas/phone/phone_art.gd")
const Messages := preload("res://town/christmas/phone/messages.gd")
const FONT := 22
const BLUE := Color("1266c1")
const TIME := Color("18385fc9")
const PAPER := Art.WHITE
var _paper := Control.new()
var _ink := Art.new(_paper)
var _body := ThemeDB.fallback_font
var _face := Menu.font()
var _texts: Messages
var _rows := []
var _id := ""
var _layout := 0
var _address := Rect2()
var _finger := Vector2.INF
var _from := 0.
var _drag := false
var _offset := 0.
var _goal := 0.
var _bottom := 0.
var _bar := 0.
var _last := false


func _ready() -> void:
	name = "Conversation"
	clip_contents = true
	position = Vector2(0,96)
	_paper.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_paper)
	_paper.draw.connect(_paint)
	set_process(false)


func leave() -> void:
	_finger = Vector2.INF
	_id = ""
	_drag = false
	set_process(false)
	hide()


func show_thread(texts: Messages, data: Dictionary, bottom: float) -> void:
	_texts = texts
	show()
	var contact := texts.contact
	var entries := texts.history()
	var first: String = "town" if contact == "office" else contact
	var clock := texts.time(data.mail[first].first)
	if clock:
		entries.push_front(["time","Today  " + clock])
	var layout := hash([contact, entries, bottom, texts.visible_link()])
	if layout == _layout and contact == _id:
		return
	var just_opened := _id != contact
	var follow := just_opened or (_finger == Vector2.INF and _goal >= _bottom - 4.)
	_layout = layout
	_id = contact
	size = Vector2(400, bottom-position.y)
	_rows.clear()
	_address = Rect2()
	var y := 11.
	for entry: Array in entries:
		var kind: String = entry[0]
		var text: String = entry[1]
		var frame := Rect2(21,y,358,32)
		match kind:
			"time":
				frame = Rect2(108,y,184,31)
			"link":
				frame = Rect2(18,y,364,98)
				if texts.visible_link():
					_address = frame
			"dots":
				frame = Rect2(21,y,101,50)
			_:
				var w := minf(281.,ceilf(_body.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT).x)+3.)
				var h := ceilf(_body.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,w,FONT).y)
				frame.size = Vector2(w+34.,h+22.)
				if kind != "in":
					frame.position.x = 379. - frame.size.x
		_rows.append([kind,text,frame])
		y = frame.end.y + (33. if kind == "out" else 11.)
	_paper.size = Vector2(400,y)
	_bottom = maxf(0., y-size.y)
	_goal = _bottom if follow else minf(_goal,_bottom)
	if just_opened:
		_finger = Vector2.INF
		_offset = _goal
		_bar = 0.
	else:
		_offset = minf(_bottom,_offset)
		if not is_equal_approx(_offset,_goal):
			set_process(true)
	_set_paper()


func _set_paper() -> void:
	_paper.position.y = -roundf(_offset)
	_paper.queue_redraw()
	changed.emit()


func _process(dt: float) -> void:
	_offset = lerpf(_offset, _goal, 1.-exp(-25.*dt))
	if absf(_offset-_goal) < .6:
		_offset = _goal
	_bar = maxf(_bar-dt,0.)
	set_process(_offset != _goal or _bar > 0.)
	_set_paper()


func _scroll(to: float, snap := false) -> void:
	_goal = clampf(to,0.,_bottom)
	if snap:
		_offset = _goal
	_bar = .65
	set_process(true)
	_set_paper()


func address_box() -> Rect2:
	if not _address.has_area() or _drag or _offset != _goal:
		return Rect2()
	var box := Rect2(_address.position+_paper.position, _address.size)
	if not Rect2(Vector2.ZERO,size).encloses(box):
		return Rect2()
	box.position += position
	return box


func animate() -> void:
	_paper.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventPanGesture:
		_scroll(_goal + event.delta.y * 32.)
		accept_event()
		return
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_scroll(_goal + (-73. if event.button_index == MOUSE_BUTTON_WHEEL_UP else 73.) * event.factor)
		accept_event()
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.pressed:
			_finger = event.position
			_from = _offset
			_drag = false
			_last = address_box().has_point(position + _finger)
		elif _finger.is_finite():
			var follow := _last and _finger.distance_to(event.position) < 10. and address_box().has_point(position + event.position)
			_drag = false
			_finger = Vector2.INF
			changed.emit()
			if follow:
				follow_address.emit()
	elif event is InputEventMouseMotion or event is InputEventScreenDrag:
		if _finger.is_finite() and (_drag or absf(_finger.y-event.position.y) > 8.) and Rect2(Vector2.ZERO,size).has_point(event.position):
			_drag = true
			_scroll(_from+_finger.y-event.position.y,true)
	else:
		return
	accept_event()


func _line(text: String, at: Rect2, font: Font, pixels: int, tint: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var y := at.get_center().y + (font.get_ascent(pixels)-font.get_descent(pixels))*.5
	_paper.draw_string(font,Vector2(at.position.x,roundf(y)),text,align,at.size.x,pixels,tint)


func _paint() -> void:
	if not _texts:
		return
	for row: Array in _rows:
		var box: Rect2 = row[2]
		if box.end.y < _offset-32. or box.position.y > _offset + size.y:
			continue
		match row[0]:
			"time":
				_ink.box(box,TIME,16)
				_line(row[1],box,_face,16,PAPER,HORIZONTAL_ALIGNMENT_CENTER)
			"dots":
				_ink.box(box,PAPER,25,2)
				for i in 3:
					var pulse := maxf(0.,sin(8.*(_texts.elapsed-Messages.WAIT)-i*.94))
					_paper.draw_circle(box.position+Vector2(29+21*i,25.-pulse*5.),6.4,Color("99afc1").lerp(Art.INK,pulse),true,-1,true)
			"link":
				_link(_texts.stop(row[1]),box)
			_:
				var sent: bool = row[0] != "in"
				var fill := BLUE if sent else PAPER
				_ink.box(box,fill,22,2)
				var x := box.end.x if sent else box.position.x
				var y := box.end.y
				var side := 1 if sent else -1
				_ink._shape([x-side*3,y-22,x+side*10,y-3,x-side*24,y-10],fill,0.)
				_ink._line([x-side*2,y-22,x+side*10,y-3,x-side*11,y-5],2.)
				var base := Vector2(box.position.x+17,roundf(box.position.y+11+_body.get_ascent(FONT)))
				_paper.draw_multiline_string(_body,base,row[1],HORIZONTAL_ALIGNMENT_LEFT,box.size.x-34.,FONT,-1,PAPER if sent else Art.INK)
				if row[0]=="out":
					var word := "Sent" if _texts.elapsed < Messages.WAIT else "Read"
					var tag := Rect2(315,box.end.y+4,63,24)
					_ink.box(tag,TIME,12)
					_line(word,tag,_face,15,PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	if _bar > 0. and _bottom > 0.:
		var h := maxf(26.,size.y * size.y/_paper.size.y)
		_ink.box(Rect2(393,_offset + (size.y-h)*_offset/_bottom,4,h),TIME,2)


func _link(stop: Dictionary, box: Rect2) -> void:
	if stop.is_empty():
		return
	var y := box.position.y
	_ink.box(box,PAPER,20,2)
	_ink.app(box.position+Vector2(46,49),"Map",.75,Color("6fc6ff"))
	var street: String = stop.get("address",stop.name)
	_line(stop.name,Rect2(104,y+9,229,33),_face,20,Art.INK)
	var w := _face.get_string_size(street,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
	var color := Color("455470") if stop.done else BLUE
	_line(street,Rect2(104,y+41,235,40),_face,20,color)
	if not stop.done:
		_paper.draw_line(Vector2(104,y+77),Vector2(104+minf(235.,w),y+77),BLUE,1.5,true)
		_ink._line([346,y+38,357,y+49,346,y+60],4.,BLUE)
	else:
		_ink._line([338,y+48,346,y+57,362,y+39],4.,Color("16554c"))
