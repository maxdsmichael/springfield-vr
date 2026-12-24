# Opposite corners on the approach to the school. Every shop elevation is
# built in its own frame, with local +Z out towards the pavement.
extends RefCounted

const INK := Color("411f45")
const SEAM := Color("a75a42")
const HONEY := Color("ffcc6a")
const AMBER := Color("dd8942")
const PINK := Color("f54b97")
const ROSE := Color("be385e")
const BLUSH := Color("ffb5b8")
const LILAC := Color("b24eac")
const GRAPE := Color("722371")
const NAVY := Color("263762")
const BLUE := Color("5c91da")
const AQUA := Color("42c1bd")
const TEAL := Color("145360")
const MINT := Color("a8e7cd")
const CREAM := Color("fff3bd")

var _b: RefCounted
var _d: RefCounted
var _lights: Node
var _holes: Array[Rect2] = []


func build(shell: RefCounted, detail: RefCounted, lights: Node, lot: Dictionary) -> void:
	_b = shell
	_d = detail
	_lights = lights
	var sweet := str(lot.id) == "B3-n2"
	var front: Transform3D = shell.frame
	var previous: Transform3D = detail.frame
	var size: Vector2 = lot.rect.size
	var height: float = lot.height
	var inward := -1.0 if sweet else 1.0
	for i in 4:
		var normal := Vector3.BACK.rotated(Vector3.UP, inward * i * PI * .5)
		var span := size.x if i%2 == 0 else size.y
		var depth := size.y if i%2 == 0 else size.x
		var base := Vector3.FORWARD*size.y*.5 + normal*depth*.5
		_b.frame = front * Transform3D(Basis(Vector3.UP.cross(normal),Vector3.UP,normal),base)
		_d.frame = _b.frame
		_holes.clear()
		_elevation(span,height,sweet,i<2)
	_b.frame = front
	_d.frame = front
	_box(0,height-.16,-size.y*.5,size.x,.19,size.y,GRAPE if sweet else ROSE)
	for side: float in [-1,1]:
		_box(side*size.x*.247,height+.14,-size.y*.56,1.36,.415,1.59,TEAL)
		_box(side*size.x*.247,height+.372,-size.y*.56,1.431,.061,1.66,MINT)
	shell.frame = front
	detail.frame = previous


func _box(x: float, y: float, z: float, w: float, h: float, depth: float, color: Color) -> void:
	_b.box(Vector3(x,y,z),Vector3(w,h,depth),color)


func _trim(x: float, y: float, w: float, h: float, t: float, color: Color) -> void:
	for side: float in [-1,1]:
		_box(x+side*(w+t)*.5,y,.039,t,h,.078,color)
		_box(x,y+side*(h+t)*.5,.039,w+2*t,t,.078,color)


func _elevation(span: float, h: float, sweet: bool, public_face: bool) -> void:
	var wall := HONEY if sweet else BLUSH
	var accent := AMBER if sweet else ROSE
	var cap := SEAM if sweet else GRAPE
	var edge := span*.5
	var count := 4 if sweet else 3
	var step := (span-1.36)/count
	for i in count:
		var x := step*(i+.5-count*.5)
		var width := 1.24 if sweet else 2.19
		var y := 4.752
		var ht := 1.48 if sweet else 1.81
		_holes.append(Rect2(x-width*.5,y-ht*.5,width,ht))
		_lights.recess(_b.frame,x,y,width,ht,.024,.83)
		_trim(x,y,width,ht,.071,TEAL if sweet else ROSE)
		if sweet:
			_box(x,y,.066,width,.065,.047,TEAL)
		else:
			_box(x,y,.067,.081,ht,.05,TEAL)
		_box(x,y-ht*.5-.109,.068,width+.248,.075,.145,accent)
	_box(0,6.143,.057,span,.076,.114,cap)
	_box(0,6.296,.063,span,.225,.126,accent)
	_box(0,3.263,.047,span,.053,.094,cap)
	_box(0,.151,.034,span,.302,.068,TEAL if sweet else AQUA)
	if sweet:
		for i in ceili(span/.428):
			_d.panel(-edge+.124+i*.428,6.294,.13,.018,.216,SEAM)
		for k in 4:
			var x := (edge-1.04)*(1 if k%2 else -1)
			var y := 3.625 if k<2 else 5.891
			for j in 4:
				_d.panel(x+.179*sin(k*2.1+j*3.4),y-.089*j,.006,.77-.083*((k+j)%4),.019,SEAM)
	else:
		for i in 4:
			var x := step*(i-1.5)
			_box(x,3.212,.075,.308,5.81,.15,ROSE)
			_box(x+.041,3.212,.157,.184,5.78,.026,PINK)
	if public_face:
		if sweet:
			_confectionery(span)
		else:
			_ice_cream(span)
	else:
		for i in count:
			var x := step*(i+.5-count*.5)
			_holes.append(Rect2(x-.65,.98,1.3,1.53))
			_lights.recess(_b.frame,x,1.745,1.3,1.53,.023,.75)
			_trim(x,1.745,1.3,1.53,.077,TEAL)
			_box(x,1.745,.068,1.3,.048,.044,TEAL)
	_b.pierced(0,h*.5,0,span,h,wall,_holes)


func _door(x: float, color: Color) -> void:
	_box(x,1.364,.029,1.64,2.728,.058,INK)
	_box(x,1.339,.067,1.511,2.678,.036,color)
	for s: float in [-1,1]:
		_box(x+s*.327,1.464,.097,.607,2.349,.025,NAVY)
		_d.panel(x+s*.327,1.464,.113,.546,2.277,BLUE)
		_box(x+s*.073,1.103,.144,.047,.371,.075,LILAC)


func _confectionery(span: float) -> void:
	var x := span*.5-4.58
	_door(x-4.26,BLUE)
	_holes.append(Rect2(x-3.08,.535,6.16,2.29))
	_lights.clear(_b.frame,x,1.68,6.16,2.29,.025)
	_trim(x,1.68,6.16,2.29,.097,TEAL)
	_box(x,.368,.079,6.49,.127,.174,TEAL)
	for s: float in [-1,1]:
		_box(x+s*1.789,1.68,.062,.066,2.288,.06,TEAL)
	_display(x,1.68,6.16,2.29,true)
	_d.lettering("CANDY",Vector3(x,2.133,.054),3.372,.625,TEAL)
	_d.lettering("MOST",Vector3(x,1.652,.054),1.271,.22,TEAL)
	_d.lettering("DANDY",Vector3(x,1.182,.054),3.38,.613,TEAL)
	_awning(x)
	_dome(x-4.26)


func _ice_cream(span: float) -> void:
	var step := (span-1.36)/3
	_door(0,TEAL)
	for s: float in [-1,1]:
		var x := step*s
		var w := step-.68
		_holes.append(Rect2(x-.5*w,.69,w,1.898))
		_lights.clear(_b.frame,x,1.639,w,1.898,.022)
		_trim(x,1.639,w,1.898,.08,TEAL)
		_display(x,1.639,w,1.898,false)
		_box(x,.454,.073,w+.157,.304,.146,AQUA)
		_tree(s*(span*.5-1.03))
		_box(s*(step*.25+.33),1.468,.046,step*.5-1.084,2.32,.092,AQUA)
	_box(0,2.91,.163,3.437,.61,.202,GRAPE)
	_box(0,2.91,.262,3.316,.509,.054,CREAM)
	_b.lettering("SCOOPS",Vector3(0,2.91,.297),3.124,.405,ROSE)


func _display(x: float, y: float, w: float, h: float, sweet: bool) -> void:
	var low := y-h*.5
	_box(x,y,-.953,w+.016,h+.012,.035,MINT)
	for side: float in [-1,1]:
		_box(x+side*(w*.5+.014),y,-.468,.028,h,.936,AQUA)
		_box(x,y+side*(h*.5+.014),-.468,w,.028,.936,TEAL)
	_box(x,low+.12,-.556,w-.061,.24,.65,AQUA if sweet else BLUSH)
	var colors := [ROSE,HONEY,BLUE,GRAPE,PINK,TEAL]
	var count := 11 if sweet else 7
	for i in count:
		var cx := x+(i+.5-count*.5)*(w-.08)/count
		var tint: Color = colors[i%6]
		if sweet:
			var base := Vector3(cx,low+.241,-.507)
			var ht := .247+.113*(i%3)
			_turn(base,.168,.168,ht,tint)
			_turn(base+Vector3.UP*ht,.168,.112,.067,CREAM)
			_turn(base+Vector3.UP*(ht+.067),.131,.131,.047,GRAPE)
		else:
			_turn(Vector3(cx,low+.237,-.502),.025,.17,.36,AMBER)
			_ball(Vector3(cx,low+.651,-.502),Vector3(.184,.172,.184),tint)
			if i%2==0:
				_ball(Vector3(cx,low+.869,-.502),Vector3(.164,.156,.164),CREAM)


func _turn(at: Vector3, r: float, top: float, height: float, tint: Color, n := 12) -> void:
	var end := at+Vector3.UP*height
	var a := Vector3.BACK
	for i in range(1,n+1):
		var b := Vector3.BACK.rotated(Vector3.UP,i*TAU/n)
		_d.face(at+a*r,at+b*r,end+b*top,tint,end+a*top)
		_d.face(end,end+a*top,end+b*top,tint)
		a = b


func _ball(at: Vector3, r: Vector3, tint: Color) -> void:
	for j in 6:
		var lo := (j-3)*PI/6
		var hi := (j-2)*PI/6
		var a := at+r*Vector3(cos(lo),sin(lo),0)
		var b := at+r*Vector3(cos(hi),sin(hi),0)
		for k in range(1,11):
			var angle := k*TAU/10
			var c := at+r*Vector3(cos(hi)*cos(angle),sin(hi),cos(hi)*sin(angle))
			var d := at+r*Vector3(cos(lo)*cos(angle),sin(lo),cos(lo)*sin(angle))
			if j==0:
				_d.face(at-Vector3.UP*r.y,b,c,tint)
			elif j==5:
				_d.face(a,at+Vector3.UP*r.y,d,tint)
			else:
				_d.face(a,b,c,tint,d)
			a = d
			b = c


func _tree(x: float) -> void:
	var at := Vector3(x,0,.72)
	_turn(at,.223,.264,.502,GRAPE)
	_turn(at+Vector3.UP*.502,.29,.29,.11,LILAC)
	_turn(at+Vector3.UP*.612,.254,.254,.012,INK)
	_turn(at+Vector3.UP*.624,.093,.067,1.39,SEAM)
	_ball(at+Vector3.UP*2.184,Vector3(.563,.805,.528),Color("538b42"))
	for j in 8:
		var angle := TAU*j/8
		var p := at+Vector3(.392*cos(angle),1.99+.326*sin(2*angle),.346*sin(angle))
		_ball(p,Vector3(.308,.425,.316),Color("83b94e") if j%3 else Color("69a146"))


func _awning(x: float) -> void:
	_b.of(&"cloth")
	var step := 6.78/29
	for j in 29:
		var a := Vector3(x-3.39+j*step,3.13,.012)
		var b := a+Vector3.RIGHT*step
		var c := b+Vector3(0,-.615,1.295)
		var d := a+Vector3(0,-.615,1.295)
		var tint := PINK if j%2==0 else CREAM
		_b.face(a,d,c,tint,b)
		_b.face(a,b,c,tint.darkened(.24),d)
		_box(d.x+step*.5,2.445,d.z,step,.148,.038,tint)
		var center := d+Vector3(step*.5,-.143,.018)
		for k in 7:
			var t0 := PI*k/7
			var t1 := PI*(k+1)/7
			var p := center-Vector3(cos(t0)*step*.5,.091*sin(t0),0)
			var q := center-Vector3(cos(t1)*step*.5,.091*sin(t1),0)
			_d.face(center,p,q,tint)
			_d.face(center,q,p,tint)
	for side: float in [-1,1]:
		var p := Vector3(x+side*3.39,3.13,.012)
		var q := p+Vector3.DOWN*.615
		var r := q+Vector3.BACK*1.295
		_b.face(p,q,r,PINK)
		_b.face(p,r,q,PINK)
		var at := Vector3(x+side*2.94,0,1.14)
		_box(at.x,.193,at.z,.28,.386,.28,GRAPE)
		_turn(at+Vector3.UP*.386,.142,.073,.224,LILAC)
		_turn(at+Vector3.UP*.61,.069,.063,1.735,GRAPE)
		for h: float in [.62,.701,1.27,1.46,2.082,2.19]:
			_turn(at+Vector3.UP*h,.107,.105,.062,LILAC)
		_ball(at+Vector3.UP*1.397,Vector3(.124,.132,.124),GRAPE)
		_turn(at+Vector3.UP*2.264,.079,.162,.24,LILAC)
	_box(x,2.516,1.133,6.73,.071,.13,GRAPE)
	_b.of(&"plaster")


func _dome(x: float) -> void:
	var axis := Vector3(x,2.423,.104)
	for j in 12:
		var angle := j*PI/12
		var next := (j+1)*PI/12
		var prev_a := axis+Vector3.UP*.796
		var prev_b := prev_a
		var color := PINK if j%2 else Color("e53078")
		for i in range(1,7):
			var t := i*PI/12
			var base := axis+Vector3.UP*cos(t)*.796
			var a := base+Vector3(cos(angle)*.945,0,sin(angle)*.986)*sin(t)
			var b := base+Vector3(cos(next)*.945,0,sin(next)*.986)*sin(t)
			if i==1:
				_b.face(prev_a,b,a,color)
			else:
				_b.face(prev_a,prev_b,b,color,a)
			prev_a = a
			prev_b = b
		_b.face(axis,prev_a,prev_b,ROSE)
