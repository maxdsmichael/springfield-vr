extends RefCounted
## The handset's own ink and cel colours. The same little drawings are used
## on the home screen, dock and contact badges. All sizes are phone pixels.

const INK := Color("21192b")
const WHITE := Color("fffef8")
const YELLOW := Color("ffdf21")
const PINK := Color("ff8cab")
const RED := Color("ef404d")
const BLUE := Color("3186e0")
var _c: Control
var _boxes := {}


func _init(surface: Control) -> void:
	_c = surface


func box(at: Rect2, fill: Color, radius: int, border := 0, line := INK) -> void:
	var key := [fill, radius, border, line]
	if not _boxes.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.set_corner_radius_all(radius)
		style.set_border_width_all(border)
		style.border_color = line
		style.corner_detail = 10
		_boxes[key] = style
	_c.draw_style_box(_boxes[key], at)


func _points(p: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, p.size(), 2):
		out.append(Vector2(p[i], p[i+1]))
	return out


func _shape(p: Array, fill: Color, width := 2., line := INK) -> void:
	var outline := _points(p)
	_c.draw_colored_polygon(outline, fill)
	if width > 0.:
		outline.append(outline[0])
		_c.draw_polyline(outline, line, width, true)


func _line(p: Array, width := 2., colour := INK) -> void:
	_c.draw_polyline(_points(p), colour, width, true)


func _dot(x: float, y: float, r: float, fill: Color, border := 0.) -> void:
	var centre := Vector2(x,y)
	if border > 0.:
		_c.draw_circle(centre, r, INK, true, -1, true)
	_c.draw_circle(centre, r - border, fill, true, -1, true)


func _hall() -> void:
	_line([0,-15,0,-32],2.5)
	_shape([0,-33,15,-31,12,-27,15,-24,0,-26],RED,2.)
	_dot(0,-7,14,Color("69d3bc"),2.5)
	_line([-10,-12,-6,-16,-3,-17],2.5,Color("bef6cd"))
	_shape([-24,-3,0,-12,24,-3,24,1,-24,1],Color("ffcb72"),2.6)
	box(Rect2(-21,1,42,21),WHITE,1,2)
	for x in [-13,-5,3,11]:
		box(Rect2(x,4,3,15),INK,1)
	box(Rect2(-25,20,50,6),Color("ffcb72"),2,2)


func avatar(at: Vector2, sender: String, contact := "") -> void:
	_c.draw_set_transform(at,0,Vector2.ONE*.78)
	_dot(0,0,33,YELLOW,2.8)
	if contact == "town" or sender == preload("res://town/christmas/round.gd").MAYOR:
		_hall()
	elif contact == "plant":
		_dot(0,0,25,Color("c98345"),2.3)
		_dot(0,-2,21,PINK)
		_dot(0,-2,8,YELLOW,2.6)
		for p: Vector2 in [Vector2(8,-15),Vector2(-16,0),Vector2(-7,10),Vector2(12,8),Vector2(-9,-16)]:
			_c.draw_line(p,p+Vector2(5,3),WHITE,3.,true)
	elif contact == "moes":
		box(Rect2(6,-9,19,24),YELLOW,7,4)
		box(Rect2(-19,-15,33,36),Color("ea9b34"),5,3)
		for x in [-11,-1,7]:
			_line([x,-3,x,14],2.,Color("fff988"))
		for x in [-13,-5,3,10]:
			_dot(x,-12-(x%3),9,WHITE,1.5)
	elif contact == "kwik":
		box(Rect2(-20,-14,40,35),WHITE,3,2)
		box(Rect2(-14,1,14,12),Color("85cfd6"),2,2)
		box(Rect2(5,0,10,20),Color("8ee0d9"),1,2)
		for x in range(-20,21,10):
			box(Rect2(x-5,-17,11,15),RED if x%20==0 else WHITE,3,2)
	elif contact == "row-03":
		for x in [-13,8]:
			_dot(x,11,8,INK)
			_line([x+6,11,x+6,-15],4.)
		_shape([-7,-13,15,-19,15,-11,-7,-5],INK)
	elif contact == "flanders":
		box(Rect2(6,-9,19,24),YELLOW,7,4)
		box(Rect2(-20,-10,35,29),Color("ec8347"),8,3)
		for x in [-8,2]:
			_line([x,-13,x-3,-18,x+2,-22],2.6)
	elif sender == "Marge" or sender == "Lisa":
		_shape([-21,-5,-19,-12,-13,-16,-7,-15,0,-8,6,-15,13,-16,20,-11,21,-3,16,6,0,20,-16,6],RED,2.5)
	else:
		_icon("Messages")
	_c.draw_set_transform(Vector2.ZERO)


func app(at: Vector2, name: String, scale_by: float, colour: Color, badge := false) -> void:
	_c.draw_set_transform(at,0,Vector2.ONE*scale_by)
	box(Rect2(-40,-37,80,80),INK,20)
	box(Rect2(-40,-40,80,80),colour,20,3)
	_line([-26,-29,-19,-32,12,-32],3.,colour.lightened(.44))
	_icon(name)
	if badge:
		_dot(33,-33,14,RED,2.)
		_line([33,-41,33,-31],4.,WHITE)
		_dot(33,-26,2.2,WHITE)
	_c.draw_set_transform(Vector2.ZERO)


func _icon(id: String) -> void:
	match id:
		"Messages":
			box(Rect2(-28,-19,56,38),WHITE,17,3)
			_shape([-15,16,-18,27,0,17], WHITE,0.)
			_line([-15,18,-18,27,0,17],3.)
			for x in [-12,0,12]:
				_dot(x,0,3.4,INK)
		"Route":
			box(Rect2(-20,-24,40,51),WHITE,5,3)
			box(Rect2(-10,-28,20,10),Color("b4cadc"),3,2)
			for y in [-8,4,16]:
				_line([-13,y,-10,y+3,-5,y-4],3.4,Color("13826d"))
				_line([-1,y,13,y],3.)
		"Map":
			_shape([-30,8,-11,2,8,9,24,2,30,22,8,27,-12,20,-29,25],Color("b6e786"),3.)
			_line([-11,4,-12,19],2.)
			_line([9,10,8,26],2.)
			_pin()
		"Weather":
			for i in 8:
				var v := Vector2.UP.rotated(i*PI*.25)
				_c.draw_line(Vector2(5,-6)+v*20, Vector2(5,-6)+v*27,INK,4.,true)
			_dot(5,-6,17,YELLOW,3.)
			box(Rect2(-29,4,47,20),WHITE,10,3)
			_dot(-9,5,13,WHITE,3.)
			_dot(-9,8,10,WHITE)
		"Car":
			for x in [-20,20]:
				box(Rect2(x-5,10,10,14),INK,3)
			_shape([-25,0,-18,-20,17,-20,24,0],PINK,3.)
			_shape([-17,-3,-13,-16,13,-16,17,-3],Color("72d0e8"),2.)
			box(Rect2(-28,-3,56,21),PINK,5,3)
			box(Rect2(-9,3,18,9),INK,2)
			for x in [-18,18]:
				_dot(x,6,6,YELLOW,2.5)
		"Suit":
			_shape([-24,9,-16,-12,-6,-22,4,-23,14,-18,26,1,14,-3,17,12],RED,3.)
			box(Rect2(-28,6,49,16),WHITE,7,3)
			_dot(24,1,8,WHITE,3.)


func flurries(at: Vector2) -> void:
	_c.draw_set_transform(at)
	for i in 6:
		var ray := Vector2.UP.rotated(i*TAU/6.)
		var side := ray.rotated(PI/2.)
		_c.draw_line(Vector2.ZERO,ray*44,WHITE,5.,true)
		for s in [-1,1]:
			_c.draw_line(ray*25,ray*36+side*12*s,WHITE,5.,true)
	_c.draw_set_transform(Vector2.ZERO)


func _pin() -> void:
	_shape([-16,-8,-16,-16,-12,-23,-4,-27,5,-27,13,-22,17,-14,16,-7,0,17],RED,3.)
	_dot(0,-12,7,WHITE,2.3)
