# Two stores on the skate route. Coordinate origin at the centre of the
# shopfront. All signs, bindings and broadcast charts are original geometry.
extends RefCounted

const INK := Color("21152d")
const NAVY := Color("273059")
const PLUM := Color("572050")
const AMBER := Color("c58139")
const GRAPE := Color("7f3892")
const PURPLE := Color("9755a0")
const PINK := Color("f7a4b6")
const ROSE := Color("c74c79")
const MINT := Color("77d9b6")
const TEAL := Color("266266")
const GREEN := Color("65bf96")
const RED := Color("e23737")
const GOLD := Color("ffbe38")
const CREAM := Color("fff3c5")
const WHITE := Color("f4fcff")
const BLUE := Color("508ac9")
const PEWTER := Color("8dacc1")
const COLORS := [Color("fff5d9"), Color("ffdf24"), Color("16ecd6"), Color("51e652"),
		Color("ee4db9"), Color("ff523f"), Color("456cff")]
const CASES := [Color("843578"),Color("39669c"),Color("675782"),Color("278784"),
		Color("bb643b"),Color("494e92"),Color("3b7793"),Color("458755"),
		Color("a44839"),Color("8b508d"),Color("456978"),Color("665391")]
const MADE := {"PLUM": "wood", "TEAL": "wood", "PURPLE": "wood", "MINT": "wood", "AMBER": "wood"}   # painted shopfronts and shelves

var _b: RefCounted
var _d: RefCounted
var _lights: Node
var _cuts: Array[Rect2] = []


func build(shell: RefCounted, detail: RefCounted, lights: Node, lot: Dictionary) -> void:
	_b = shell
	_d = detail
	_lights = lights
	var books := str(lot.id)=="row-15"
	var start: Transform3D = shell.frame
	var saved: Transform3D = detail.frame
	var size: Vector2 = lot.rect.size
	var h: float = lot.height
	for i in 4:
		var axis: Vector3 = [Vector3.BACK,Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT][i]
		var width := size.x if i%2==0 else size.y
		var length := size.y if i%2==0 else size.x
		var base := Vector3.FORWARD*size.y*.5+axis*length*.5
		_b.frame = start*Transform3D(Basis(Vector3.UP.cross(axis),Vector3.UP,axis),base)
		_d.frame = _b.frame
		_cuts.clear()
		if i==0:
			if books:
				_bookshop()
			else:
				_appliances()
		_shell(width,h,books,i==0,books and i==3)
	_b.frame = start
	_d.frame = start
	_box(0,h-.137,-size.y*.5,size.x,.177,size.y,PLUM if books else NAVY)
	for s: int in [-1,1]:
		_box(s*size.x*.243,h+.145,-size.y*.61,1.32,.409,1.27,TEAL)
		_box(s*size.x*.243,h+.373,-size.y*.61,1.41,.064,1.32,PEWTER)
	detail.frame = saved


func _box(x: float, y: float, z: float, w: float, h: float, depth: float, tint: Color) -> void:
	_b.box(Vector3(x,y,z),Vector3(w,h,depth),tint)


func _frame(x: float, y: float, w: float, h: float, t: float, z: float, color: Color) -> void:
	for s: int in [-1,1]:
		_box(x+s*(w+t)*.5,y,z*.5,t,h,z,color)
		_box(x,y+s*(h+t)*.5,z*.5,w+2*t,t,z,color)


func _shell(w: float, h: float, books: bool, street: bool, brick: bool) -> void:
	var tint := PURPLE if books else MINT
	if brick:
		# The west return is the red brick corner leading into the purple storefront.
		tint = Color("ac442f")
		for p: Vector2 in [Vector2(3.2,.41), Vector2(4.61,.86), Vector2(4.36,2.15),
				Vector2(2.48,2.51),Vector2(.56,.78),Vector2(-2.95,.55)]:
			_box(p.x,p.y,.012,.395,.132,.024,Color("673038"))
			_box(p.x,p.y,.029,.369,.106,.016,Color("de7647"))
		_box(w*.5-.126,1.995,.107,.114,4,.106,TEAL)
		for y: float in [.23,1.051,2.84]:
			_box(w*.5-.126,y,.106,.147,.065,.148,INK)
		# A grated rain inlet at the foot of the brickwork.
		_box(3.55,.017,.787,1.21,.044,.598,INK)
		for i in 9:
			_box(3.046+i*.126,.047,.787,.065,.02,.558,Color("626d82"))
	var rim := PLUM if books else TEAL
	var count := floori(w/2.81)
	var step := w/count
	if not books:
		_box(0,4.24,.091,w,.177,.182,TEAL)
		_box(0,4.41,.062,w,.146,.124,CREAM)
	for i in count:
		var x := step*(i+.5)-w*.5
		var rows: Array = [2.17] if books else [2.17,5.91,8.934]
		for y: float in rows:
			if street and y<4:
				continue
			_cuts.append(Rect2(x-.727,y-.933,1.454,1.866))
			_lights.recess(_b.frame,x,y,1.454,1.866,.022,.96)
			_frame(x,y,1.454,1.866,.081,.102,rim)
			_box(x,y,.082,.05,1.866,.05,rim)
			_box(x,y+.216,.087,1.454,.049,.05,rim)
			_box(x,y-1.085,.091,1.799,.142,.182,PLUM if books else ROSE)
	_box(0,h-.141,.085,w,.297,.17,rim)
	_box(0,h-.359,.054,w,.13,.108,tint.lightened(.25))
	_b.pierced(0,h*.5,0,w,h,tint,_cuts)


func _case(x: float, low: float, w: float, h: float, back: Color, side: Color) -> void:
	var cy := low+h*.5
	_cuts.append(Rect2(x-w*.5,low,w,h))
	_lights.clear(_b.frame,x,cy,w,h,.027)
	_box(x,cy,-1.466,w+.04,h+.023,.052,back)
	for s: int in [-1,1]:
		_box(x+s*(w*.5+.022),cy,-.72,.044,h,1.44,side)
		_box(x,cy+s*(h*.5+.026),-.72,w+.084,.052,1.44,side)


func _door(x: float, color: Color) -> void:
	# A solid lower rail and a lock stile separate the two green lights.
	var panels: Array[Rect2] = []
	for y: float in [1.163,2.678]:
		var ht := 1.314 if y<2 else 1.183
		var hole := Rect2(x-.819,y-ht*.5+.04,1.558,ht-.08)
		_cuts.append(hole)
		panels.append(hole)
		_trim_door(x-.04,y,1.558,ht-.08,color)
	_b.pierced(x,1.718,.042,2.132,3.436,PLUM,panels)
	_box(x+.913,1.759,.084,.169,.44,.083,Color("9e5932"))
	_box(x+.913,1.784,.155,.118,.12,.098,GOLD)
	_frame(x,1.733,2.132,3.466,.071,.134,INK)


func _trim_door(x: float, y: float, w: float, h: float, color: Color) -> void:
	_frame(x,y,w,h,.041,.067,INK)
	_lights.clear(_b.frame,x,y,w,h,.081)
	_box(x,y,-.493,w,h,.017,color)
	for s: int in [-1,1]:
		_box(x+s*(w+.024)*.5,y,-.25,.024,h,.50,TEAL)
		_box(x,y+s*(h+.024)*.5,-.25,w,.024,.50,MINT)


func _bookshop() -> void:
	_door(-2.215,GREEN)
	_case(1.05,.99,3.94,2.90,Color("91d6ae"),Color("b1d7b5"))
	_frame(1.05,2.44,3.94,2.90,.092,.127,INK)
	_box(1.05,.858,.096,4.238,.066,.202,PLUM)
	for p: Vector2 in [Vector2(-.682,.489),Vector2(3.482,2.328),Vector2(-3.75,.896),Vector2(-3.637,3.92)]:
		for i in 2:
			var x := p.x+.138*i
			var y := p.y+.137*i
			_box(x,y,.009,.393,.132,.018,INK)
			_d.panel(x,y,.021,.365,.107,Color("d78fc2"))
	# Raised binding stands leave an unobstructed field behind the lettering.
	for i in 3:
		var x := -.106+1.164*i
		_box(x,1.065,-.695,1.035,.15,.843,GOLD)
		_box(x,1.34,-.916,.962,.40,.393,Color("e8972c"))
		_cover(x-.23,1.14,-.401,-.095,i*3)
		_cover(x+.228,1.14,-.429,.073,i*3+1)
		_cover(x,1.54,-.806,.145,i*3+2)
		_box(x,1.053,-.253,.301,.121,.052,CREAM)
		_d.lettering(["2.95","SALE","4.50"][i],Vector3(x,1.051,-.223),.245,.075,INK)
	var saved: Transform3D = _d.frame
	for i in 5:
		var u := i-2.0
		var pos := Vector3(1.05+u*.527,3.227+.069*u-.039*u*u,.042)
		_d.frame = saved*Transform3D(Basis(Vector3.BACK,.136-u*.145),pos)
		_d.lettering("BOOKS"[i],Vector3.ZERO,.535,.687,INK)
		_d.lettering("BOOKS"[i],Vector3(0,0,.012),.467,.611,RED)
	_d.frame = saved
	for h: float in [.381,1.157]:
		_box(4.955,h,-.288,1.89,.136,.059,Color("b97627"))
	for i in 7:
		var x := 4.145+i*.27
		_box(x,.746,-.215,.26,1.492,.108,GOLD)
		var a := Vector3(x-.13,1.492,-.161)
		var b := a+Vector3.RIGHT*.26
		var c := a+Vector3(.13,.208,0)
		var d := Vector3.FORWARD*.108
		_b.face(a,b,c,GOLD)
		_b.face(b+d,a+d,c+d,AMBER)
		_b.face(a,c,c+d,AMBER,a+d)
		_b.face(c,b,b+d,AMBER,c+d)


func _cover(x: float, base: float, z: float, spin: float, index: int) -> void:
	var prev: Transform3D = _d.frame
	var pose := Basis(Vector3.BACK,spin)*Basis(Vector3.RIGHT,-.123)
	var tint: Color = [RED,ROSE,NAVY,PINK,BLUE,GRAPE,AMBER,PLUM,GREEN][index]
	_d.frame = prev*Transform3D(pose,Vector3(x,base+.31,z))
	_d.box(Vector3.ZERO,Vector3(.414,.578,.119),INK)
	_d.box(Vector3(.012,0,.004),Vector3(.395,.542,.117),CREAM)
	_d.box(Vector3(0,0,.068),Vector3(.414,.578,.014),tint)
	_d.panel(-.163,0,.079,.016,.551,GOLD)
	_d.panel(.015,.066,.08,.253,.292,CREAM)
	_d.panel(.015,.066,.086,.216,.255,NAVY)
	_d.lettering(["SKY","SEA","SUN"][index%3],Vector3(.015,.064,.089),.19,.102,CREAM)
	_d.panel(.011,-.177,.085,.184,.018,GOLD)
	_d.frame = prev


func _appliances() -> void:
	_case(0,.44,10.55,2.96,PINK,ROSE)
	_frame(0,1.92,10.55,2.96,.161,.198,TEAL)
	_box(0,.139,.124,10.884,.278,.248,MINT)
	_box(0,.386,.143,10.945,.092,.312,GREEN)
	for s: int in [-1,1]:
		_box(s*5.62,1.983,.077,.33,3.965,.154,GREEN)
		_box(s*5.62,1.983,.159,.22,3.953,.02,MINT)
		_box(s*5.11,1.92,-.943,.121,2.958,.974,ROSE)
		_box(s*9.177,2.113,.067,.447,4.194,.134,TEAL)
	_door(-7.373,GREEN)
	_cuts.append(Rect2(6.048,.731,2.561,2.537))
	_lights.recess(_b.frame,7.3285,1.9995,2.561,2.537,.026,1.19)
	_frame(7.3285,1.9995,2.561,2.537,.085,.096,TEAL)
	_box(7.3285,3.646,.072,2.943,.444,.144,PLUM)
	_b.lettering("RADIO   TV",Vector3(7.3285,3.646,.15),2.633,.286,CREAM)
	for row in 2:
		var y := 1.16+1.46*row
		_box(0,y-.661,-.745,10.092,.117,1.283,PLUM)
		_box(0,y-.658,-.093,10.101,.08,.049,GOLD)
		for column in 6:
			_tube((column-2.5)*1.65,y,column+row*6)


# Rear moulding, curved case edge, front rim, grille, rotary channel
# selectors and raised bolts are all real surfaces in the shop window.
func _tube(x: float, y: float, index: int) -> void:
	var saved: Transform3D = _b.frame
	var pose := saved*Transform3D(Basis.IDENTITY,Vector3(x,y,-.307))
	_b.frame = pose
	_d.frame = pose
	var color: Color = CASES[index]
	_box(0,0,-.589,1.261,.977,.607,color.darkened(.46))
	for s: int in [-1,1]:
		_box(.516*s,-.558,-.384,.249,.089,.521,INK)
	_bevel(Vector2.ZERO,Vector2(.703,.52),Vector2(.776,.57),-.487,-.12,color.darkened(.23))
	_bevel(Vector2.ZERO,Vector2(.776,.57),Vector2(.756,.551),-.12,-.032,INK)
	_bevel(Vector2.ZERO,Vector2(.756,.551),Vector2(.726,.524),-.032,0,color.lightened(.15))
	# A closed face follows the moulding all the way into the corners.
	for i in 32:
		var a := _rim_point(Vector2.ZERO,Vector2(.726,.524),0,i)
		var b := _rim_point(Vector2.ZERO,Vector2(.726,.524),0,i+1)
		_d.face(Vector3.ZERO,a,b,color)
	_bevel(Vector2(-.139,.003),Vector2(.587,.507),Vector2(.576,.486),.001,.044,INK)
	_bevel(Vector2(-.139,.003),Vector2(.576,.486),Vector2(.543,.463),.044,.058,NAVY)
	_d.panel(-.139,.003,.002,1.12,.968,INK)
	_d.panel(.576,.003,.005,.294,.981,color.darkened(.27))
	for i in 2:
		var cy := .37-.236*i
		_knob(.583,cy,.102,INK)
		_knob(.583,cy,.082,PEWTER,.052)
		var angle := .58+index*.31+i*1.6
		_d.frame = pose*Transform3D(Basis(Vector3.BACK,angle),Vector3(.583,cy,.102))
		_d.box(Vector3.ZERO,Vector3(.043,.137,.049),INK)
		_d.frame = pose
		for j in 7:
			var a := j*.396+.32
			_d.panel(.583+.116*cos(a),cy+.116*sin(a),.014,.011,.012,CREAM)
	_knob(.58,-.039,.031,RED if index%3 else GREEN)
	_d.panel(.582,-.302,.012,.234,.302,INK)
	for k in 8:
		_d.panel(.491+k*.026,-.301,.016,.012,.262,PEWTER)
	_pattern(index)
	_b.frame = saved
	_d.frame = saved


func _knob(x: float, y: float, r: float, tint: Color, z := .006) -> void:
	var c := Vector3(x,y,z)
	var up := Vector3.BACK*.047
	var a := Vector3.RIGHT*r
	for i in range(1,15):
		var b := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/14)*r
		_d.face(c+a,c+b,c+b+up,tint.darkened(.41),c+a+up)
		_d.face(c+up,c+a+up,c+b+up,tint)
		a = b


func _rim_point(center: Vector2, r: Vector2, z: float, index: int) -> Vector3:
	var a := TAU*(index%32)/32
	var d := Vector2(cos(a),sin(a))
	var p := center+r*Vector2(signf(d.x)*pow(absf(d.x),.29),signf(d.y)*pow(absf(d.y),.29))
	return Vector3(p.x,p.y,z)


func _bevel(center: Vector2, outer: Vector2, inner: Vector2, z0: float, z1: float, tint: Color) -> void:
	var a := _rim_point(center,outer,z0,0)
	var b := _rim_point(center,inner,z1,0)
	for i in range(1,33):
		var d := _rim_point(center,outer,z0,i)
		var c := _rim_point(center,inner,z1,i)
		_d.face(a,d,c,tint,b)
		a = d
		b = c


# Map the colour bars directly onto a convex face. Adjacent patches
# share the exact same sampled edges, including the four rounded corners.
func _tube_point(u: float, v: float) -> Vector3:
	var u2 := u*u
	var v2 := v*v
	return Vector3(-.139+.546*u*(1-.109*v2*v2),.003+.464*v*(1-.106*u2*u2),
			.058+.067*(1-.49*u2-.49*v2))


func _pattern(index: int) -> void:
	var mode := index%3
	var levels := [-1.0,-.781,-.546,-.412,0.0,.427,.798,1.0]
	for j in 7:
		var u := (j-3.5)/3.5
		var next := (j-2.5)/3.5
		for k in 7:
			var y: float = levels[k]
			var top: float = levels[k+1]
			var color: Color = COLORS[j if mode==0 else (6-j+index)%7]
			if k==0:
				color = Color("e4e4eb").darkened(j*.146)
			elif k==1:
				color = [NAVY,WHITE,PLUM,INK,NAVY,INK,PLUM][(j+index)%7]
			elif k==2:
				color = INK if j%2 else COLORS[6-j]
			elif mode==2 and k==6:
				color = WHITE if j%2 else INK
			var a := _tube_point(u,y)
			var b := _tube_point(next,y)
			var c := _tube_point(next,top)
			var d := _tube_point(u,top)
			_d.face(a,b,c,color,d)
			var bias := Vector3.BACK*.0025
			_lights.highlight(_d.frame,a+bias,b+bias,c+bias,d+bias,color)
