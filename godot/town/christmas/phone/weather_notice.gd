extends Control
## One transient banner over the current app. Dismissal never marks a text read.
signal opened
signal changed

const Art := preload("res://town/christmas/phone/phone_art.gd")
const DURATION := 5.5
const SLIDE := .24
var _art := Art.new(self)
var _face := Menu.font()
var contact := ""
var _sender := ""
var _brief := ""
var _age := 0.
var _top := 0.
var _start := Vector2.INF
var _swiped := false


func _ready() -> void:
	name = "Notification"
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size = Vector2(384, 105)
	clear()


func show_warning(driving: bool) -> void:
	contact = ""
	accessibility_name = "Blizzard Warning for Springfield. Open Weather."
	_show(driving)


func show_message(id: String, sender: String, text: String) -> void:
	contact = id
	_sender = sender
	accessibility_name = sender + ". " + text + " Open Messages."
	_brief = text
	var font := ThemeDB.fallback_font
	while font.get_multiline_string_size(_brief,HORIZONTAL_ALIGNMENT_LEFT,285,18).y > 54.:
		_brief = _brief.trim_suffix("…").rsplit(" ",true,1)[0] + "…"
		if not " " in _brief:
			break
	_show(false)


func _show(driving: bool) -> void:
	queue_redraw()
	_top = 7. if driving else 36.
	_age = 0.
	_start = Vector2.INF
	_swiped = false
	position = Vector2(8, -116)
	show()
	set_process(true)
	changed.emit()


func clear() -> void:
	_start = Vector2.INF
	hide()
	set_process(false)
	changed.emit()


func _process(dt: float) -> void:
	if _start != Vector2.INF:
		return
	_age += dt
	if _age >= DURATION:
		clear()
		return
	var amount := smoothstep(0., SLIDE, minf(_age, DURATION - _age))
	var y := lerpf(-116., _top, amount)
	if position.y != y:
		position.y = y
		changed.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.pressed:
			_start = event.position
			_swiped = false
		elif _start != Vector2.INF:
			var tap := not _swiped and Rect2(Vector2.ZERO, size).has_point(event.position)
			_start = Vector2.INF
			if tap:
				clear()
				opened.emit()
			elif _swiped:
				_age = DURATION - SLIDE
	elif event is InputEventMouseMotion or event is InputEventScreenDrag:
		if _start != Vector2.INF and event.position.y < _start.y - 24.:
			_swiped = true
	else:
		return
	accept_event()


func _draw() -> void:
	_art.box(Rect2(0,5,384,105),Color("150c294c"),25)
	_art.box(Rect2(0,0,384,105),Color("fffef6"),25,2)
	if contact:
		_art.avatar(Vector2(43,49),_sender,contact)
		_art.app(Vector2(65,71),"Messages",.32,Color("51d586"))
		draw_string(_face,Vector2(88,32),_sender,HORIZONTAL_ALIGNMENT_LEFT,232,21,Art.INK)
		draw_string(ThemeDB.fallback_font,Vector2(312,30),"now",HORIZONTAL_ALIGNMENT_RIGHT,52,16,Color("49526b"))
		draw_multiline_string(ThemeDB.fallback_font,Vector2(88,56),_brief,HORIZONTAL_ALIGNMENT_LEFT,285,18,2,Art.INK)
		_art.box(Rect2(170,95,44,4),Color("b1b0bb"),2)
		return
	_art.app(Vector2(42,50),"Weather",.69,Color("64dcf5"),true)
	draw_string(_face,Vector2(87,26),"Weather",HORIZONTAL_ALIGNMENT_LEFT,170,16,Color("49526b"))
	draw_string(ThemeDB.fallback_font,Vector2(269,26),"now",HORIZONTAL_ALIGNMENT_RIGHT,94,16,Color("49526b"))
	draw_string(_face,Vector2(86,56),"Blizzard Warning",HORIZONTAL_ALIGNMENT_LEFT,286,25,Art.INK)
	draw_string(ThemeDB.fallback_font,Vector2(87,83),"Springfield · Whiteouts likely",HORIZONTAL_ALIGNMENT_LEFT,289,19,Art.INK)
	_art.box(Rect2(170,95,44,4),Color("b1b0bb"),2)
