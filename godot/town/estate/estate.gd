# Share the office's batched joinery primitives. All poses below are in the
# mansion's own Godot frame, relative to its southwest floor corner.
extends "res://town/office/office.gd"

const MARBLE := Color("f4dbad")
const ROSE := Color("ae5260")
const AZURE := Color("386073")
const JADE := Color("42695f")
const GLASS := Color("c1e8eb")
const FLAME := Color("fff1b2")
var _fires := PackedVector3Array()


func setup(_app: Node, lots: Array) -> void:
	for lot: Dictionary in lots:
		if lot.id != "mansion":
			continue
		var rect: Rect2 = lot.rect
		position = Vector3(rect.position.x,lot.floor,rect.end.y)
		_hall()
		_chandelier(Vector3(11,4.03,-6.5),1.0)
		_chandelier(Vector3(3.6,3.89,-8.5),.66)
		_chandelier(Vector3(18.2,3.87,-6.3),.7)
		_parlor()
		_library()
		_gallery()
		_bake("Manor trim",false)
		for p in _fires:
			_flame(p)
		_vista()
		_bake("Panorama and candle glass",true)
		_b = null
		return


func _ring(center: Vector3, radius: float, thickness: float, col: Color, segments := 24) -> void:
	var a := center+Vector3.RIGHT*radius
	for j in range(1,segments+1):
		var p := center+Vector3.RIGHT.rotated(Vector3.UP,TAU*j/segments)*radius
		_line(a,p,thickness,col)
		a = p


func _candle(at: Vector3) -> void:
	_oval(at,Vector3(.169,.063,.169),BRASS)
	_oval(at+Vector3.UP*.035,Vector3(.167,.04,.167),GILT)
	# The sleeve circumscribes the square candle already built into the hall.
	_oval(at+Vector3.UP*.184,Vector3(.141,.222,.141),IVORY,12,8)
	_ring(at+Vector3.UP*.065,.122,.022,GILT,12)
	_fires.append(_b.frame*(at+Vector3.UP*.386))


func _flame(p: Vector3) -> void:
	# Faceted amber drop, wider than the original block at the wick.
	_oval(p,Vector3(.105,.153,.105),Color("ffcd61"),12,8)
	for i in 12:
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/12)
		var b := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+1)/12)
		_b.face(p+a*.105,p+b*.105,p+Vector3(.031,.235,0),FLAME)
	_oval(p+Vector3(0,-.025,.073),Vector3(.052,.09,.045),FLAME,8,6)


func _chandelier(center: Vector3, scale_factor: float) -> void:
	var drop := 5.6-center.y
	_line(center,center+Vector3.UP*drop,.063,BRASS)
	for i in 7:
		_oval(center+Vector3.UP*drop*i/7,Vector3(.07,.094,.07),GILT,8,4)
	for r: float in [.24,.41,.73]:
		_ring(center+Vector3.UP*(drop-.047),r,.061,GILT)
	_oval(center+Vector3.UP*(drop-.046),Vector3(.38,.177,.38),MARBLE)
	var s := scale_factor
	_oval(center,Vector3(.496,.252,.496)*s,GILT,16,8)
	_oval(center-Vector3.UP*.118*s,Vector3(.391,.233,.391)*s,BRASS,16,8)
	_oval(center-Vector3.UP*.301*s,Vector3(.26,.175,.26)*s,IVORY)
	_oval(center-Vector3.UP*.52*s,Vector3(.111,.19,.111)*s,GLASS)
	_ring(center,.805*s,.06,GILT)
	_ring(center-Vector3.UP*.14*s,.472*s,.048,BRASS)
	for i in 8:
		var radial := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/8)
		var tip := center+radial*.82*s
		var low := center+(radial*.647-Vector3.UP*.204)*s
		_line(center,low,.062,GILT)
		_line(low,tip,.056,GILT)
		_line(tip,center+Vector3.UP*drop*.68,.022,BRASS)
		_candle(tip+Vector3.UP*.026)
		_oval(low-Vector3.UP*.086,Vector3(.048,.114,.048),GLASS,8,4)
		for j in range(1,6):
			var u := j/6.0
			var bead := center+radial.rotated(Vector3.UP,u*TAU/8)*.799*s
			bead.y -= sin(u*PI)*.19*s+.053
			_oval(bead,Vector3(.046,.058,.046),GLASS,6,4)
	_b.frame = Transform3D.IDENTITY


func _sconce(x: float, h := 2.55) -> void:
	var base := Vector3(x,h,.09)
	_oval(base,Vector3(.171,.319,.084),BRASS)
	_oval(base+Vector3.BACK*.067,Vector3(.112,.249,.062),GILT)
	for s: int in [-1,1]:
		var elbow := base + Vector3(.175*s,-.105,.174)
		var tip := elbow + Vector3(.012*s,.183,0)
		_line(base,elbow,.051,BRASS)
		_line(elbow,tip,.039,GILT)
		_candle(tip)
		_oval(elbow-Vector3.UP*.086,Vector3(.046,.112,.046),GLASS,8,4)


func _finish_wall(lo: float, hi: float, bays: int, skirt := true) -> void:
	var mid := (lo+hi)/2
	var length_m := hi-lo
	var w := length_m/bays
	for band: Array in [[5.451,.295,.18,WALNUT],[5.25,.133,.157,BRASS],[5.169,.042,.116,IVORY]]:
		_box(mid,band[0],.038,length_m,band[1],band[2],band[3])
	if skirt:
		_box(mid,.665,.025,length_m,1.04,.04,MARBLE)
		_box(mid,1.208,.047,length_m,.099,.095,IVORY)
		_box(mid,1.27,.062,length_m,.033,.115,GILT)
		_box(mid,.202,.053,length_m,.089,.086,IVORY)
	for j in bays:
		var x := lo+w*(j+.5)
		if skirt:
			_frame(x,.69,.054,w-.112,.812,.052,IVORY)
			_frame(x,.69,.068,w-.218,.706,.017,BRASS)
		_frame(x,3.21,.025,w-.127,3.62,.066,WINE)
		_frame(x,3.21,.049,w-.225,3.520,.023,GILT)
		_frame(x,3.21,.024,w-.34,3.406,.036,ROSE)
		_oval(Vector3(x,4.796,.061),Vector3(.093,.093,.023),BRASS,8,4)


func _portal(x: float, width: float) -> void:
	for s: int in [-1,1]:
		var edge := x+s*(width*.5+.083)
		_box(edge,1.537,.044,.159,3.074,.134,MARBLE)
		_box(edge,1.593,.119,.048,2.715,.026,IVORY)
		for y: float in [.165,2.943,3.081]:
			_box(edge,y,.065,.234,.111,.178,BRASS)
	_box(x,3.095,.061,width+.44,.175,.185,MARBLE)
	_box(x,3.209,.091,width+.534,.064,.213,GILT)
	# Segmental gilded pediment, entirely above the walkable opening.
	for i in 22:
		var a := i*PI/22
		var b := (i+1)*PI/22
		_line(Vector3(x+cos(a)*width*.53,3.234+.85*sin(a),.063),
				Vector3(x+cos(b)*width*.53,3.234+.85*sin(b),.063),.083,GILT)
	_oval(Vector3(x,3.594,.046),Vector3(.28,.29,.068),BRASS)
	_oval(Vector3(x,3.594,.098),Vector3(.211,.221,.059),JADE)
	_b.lettering("B",Vector3(x,3.594,.163),.198,.251,LIGHT)


func _hall() -> void:
	# Both faces of the long partitions. Local x runs north on the west wall.
	_b.frame = Transform3D(Basis(Vector3.UP,PI/2),Vector3(7,0,0))
	_finish_wall(.04,2.065,1)
	_portal(3.7,3)
	_finish_wall(5.39,16.94,6)
	_sconce(7.25)
	_sconce(10.75)
	_picture(9.075,3.15,1.45,2.12)
	_picture(14.08,3.15,1.57,2.12)
	_b.frame = Transform3D(Basis(Vector3.UP,-PI/2),Vector3(15,0,-17))
	_finish_wall(.06,2.33,1)
	_portal(3.75,2.5)
	_finish_wall(5.18,11.61,4,false)
	_portal(13.3,3)
	_finish_wall(14.94,16.96,1)
	_sconce(6.25)
	_sconce(9.75)
	_frame(8,.684,.04,1.10,.822,.042,BRASS)
	_box(8,1.217,.054,5.4,.073,.095,BRASS)
	# Keep the switch and wall outlet beside the front opening exposed.
	_b.frame = Transform3D(Basis(Vector3.UP,PI),Vector3(22,0,0))
	for x: float in [8.53,13.47]:
		_finish_wall(x-1.42,x+1.42,2,false)
		_sconce(x)
		_picture(x,3.99,1.84,1.27)
	_box(11,2.408,.052,2.28,.213,.16,BRASS)
	_box(11,2.552,.064,2.53,.083,.193,IVORY)
	_frame(11,3.738,.058,1.763,1.78,.077,GILT)
	_oval(Vector3(11,3.738,.058),Vector3(.676,.687,.097),WALNUT,20,10)
	_oval(Vector3(11,3.738,.107),Vector3(.588,.593,.083),JADE,20,10)
	_b.lettering("B",Vector3(11,3.738,.195),.519,.668,LIGHT)
	_b.frame = Transform3D.IDENTITY
	for s: int in [-1,1]:
		for d: float in [.627,.682,.752]:
			_box(11+s*d,.015,-5.468,.026 if d == .682 else .011,.004,10.816,GILT)
		var x := 11+s*2.85
		for y: float in [.075,.156,1.016]:
			_box(x,y,-1.65,.763,.07,.767,BRASS)
		_frame(x,.59,-1.292,.52,.614,.032,GILT)
		if s == -1:
			continue
		for z: float in [-2.15,-5.26,-8.81,-12.14,-15.27]:
			_box(11,5.506,z,7.97,.166,.171,WALNUT)
			_box(11,5.414,z,7.97,.023,.029,BRASS)


# Small landscapes are drawn on the wall with the same vertex colours as the trim.
func _picture(x: float, y: float, w: float, h: float) -> void:
	var save := _b.frame
	_frame(x,y,.074,w+.118,h+.118,.099,WALNUT)
	_frame(x,y,.107,w+.047,h+.047,.047,GILT)
	_frame(x,y,.124,w-.022,h-.022,.019,IVORY)
	_b.frame = save.translated_local(Vector3(x,y,.085))
	_b.panel(0,0,0,w,h,AZURE)
	_disc2(-w*.195,h*.175,.006,minf(w,h)*.127,Color("ffd886"))
	_b.face(Vector3(-.49*w,-.22*h,.014),Vector3(.476*w,-.22*h,.014),
			Vector3(.143*w,.291*h,.014),Color("95a895"))
	_b.face(Vector3(.143*w,.291*h,.019),Vector3(.132*w,-.21*h,.019),
			Vector3(.476*w,-.21*h,.019),Color("586d72"))
	_b.panel(0,-.298*h,.023,w,h*.404,JADE)
	for i in 6:
		var cx := w*(-.357+.152*i)
		var r := h*(.137+.078*sin(i*1.8+x))
		_b.face(Vector3(cx-.082*w,-.318*h,.03),Vector3(cx+.082*w,-.318*h,.03),
				Vector3(cx,r-.09*h,.03),Color("263843"))
	_b.frame = save


func _disc2(x: float, y: float, z: float, r: float, color: Color, ratio := 1.0) -> void:
	var mid := Vector3(x,y,z)
	var a := mid+Vector3.RIGHT*r
	for j in range(1,33):
		var angle := TAU*j/32
		var b := mid+Vector3(cos(angle)*r,sin(angle)*r*ratio,0)
		_b.face(mid,a,b,color)
		a = b


func _chair(x: float, north: float) -> void:
	_oval(Vector3(x,.436,-north),Vector3(.371,.08,.345),RUBY,14,8)
	_oval(Vector3(x+.429,1.062,-north),Vector3(.102,.221,.361),WINE,16,8)
	_oval(Vector3(x+.338,.833,-north),Vector3(.093,.378,.341),RUBY,16,8)
	for side: int in [-1,1]:
		var z := -north+.32*side
		_box(x+.053,.56,z,.591,.189,.076,WALNUT)
		_oval(Vector3(x,.658,z),Vector3(.33,.09,.067),ROSE)
		_oval(Vector3(x-.313,.641,z),Vector3(.038,.063,.047),BRASS,8,4)
		_box(x,.072,z,.714,.078,.072,WALNUT)
	for j in 3:
		_oval(Vector3(x+.244,.925,-north+.141*(j-1)),Vector3(.019,.022,.023),GILT,8,4)


func _parlor() -> void:
	_b.frame = Transform3D(Basis(Vector3.UP,PI/2),Vector3.ZERO)
	_finish_wall(.09,7.11,4)
	_finish_wall(9.91,16.95,3,false)
	_sconce(5.31)
	_sconce(11.095)
	_picture(2.72,3.12,1.34,1.98)
	# On the chimney face, leave room for the movable flowers on the mantel.
	_b.frame.origin.x = .60
	_picture(8.5,3.18,1.86,2.19)
	for x: float in [7.605,9.395]:
		_box(x,.704,.035,.666,1.262,.09,MARBLE)
		_frame(x,.695,.096,.51,.993,.043,BRASS)
		_box(x,.188,.092,.722,.191,.173,IVORY)
		_box(x,1.251,.094,.732,.132,.153,BRASS)
	_box(8.5,1.394,.183,2.844,.05,.047,GILT)
	_box(8.5,1.487,.169,2.913,.044,.073,MARBLE)
	# A folding brass fire screen stands on the hearth between the jambs.
	_frame(8.5,.59,.30,1.08,.92,.05,BRASS)
	_b.panel(8.5,.59,.292,1.0,.83,SHADOW)
	for s: int in [-1,1]:
		_box(8.5+s*.5,.08,.30,.06,.16,.2,BRASS)
		_oval(Vector3(8.5+s*.515,1.07,.30),Vector3(.034,.05,.034),GILT,8,4)
	# Wall opposite the sofa and the shorter wall by the tea service.
	_b.frame = Transform3D(Basis(Vector3.UP,-PI/2),Vector3(6.88,0,-17))
	_finish_wall(.11,11.61,5)
	_portal(13.3,3)
	_finish_wall(15,16.92,1)
	_sconce(3.56)
	_sconce(8.16)
	_picture(5.86,3.05,1.81,1.895)
	_b.frame = Transform3D(Basis.IDENTITY,Vector3(0,0,-17))
	_finish_wall(.12,6.762,3)
	_picture(3.44,3.2,1.85,2.01)
	_b.frame = Transform3D(Basis(Vector3.UP,PI),Vector3(6.88,0,0))
	_finish_wall(.08,3.21,2)
	_sconce(1.634)
	_frame(4.68,2.022,.034,1.55,1.592,.059,GILT)
	_b.frame = Transform3D.IDENTITY
	for z: float in [6.75,10.25]:
		_chair(2.25,z)
	for s: int in [-1,1]:
		_box(4.15+s*.55,.43,-8.5,.012,.013,1.195,GILT)
		_box(4.15,.43,-8.5+s*.60,1.097,.013,.012,GILT)
		for t: int in [-1,1]:
			_box(4.15+s*.45,.324,-8.5+t*.50,.145,.049,.146,BRASS)


func _library() -> void:
	_b.frame = Transform3D(Basis(Vector3.UP,-PI/2),Vector3(22,0,-17))
	_finish_wall(.11,7.66,4,false)
	_picture(3.004,3.08,1.44,2.025)
	_sconce(6.704)
	_finish_wall(14.12,16.91,2)
	_sconce(10.9,3.49)
	# Book bindings project from the spec's solid rows without extending past shelf edges.
	var binding := [JADE,AZURE,WINE,WOOD,PLUM,WALNUT,ROSE]
	for x: float in [9.1,12.7]:
		_box(x,2.622,.351,2.744,.087,.73,WOOD)
		_box(x,2.66,.701,2.755,.023,.026,GILT)
		for side: int in [-1,1]:
			_box(x+side*1.257,1.308,.652,.045,2.508,.028,BRASS)
		for j in 4:
			var y := .24+.65*j
			_box(x,y-.017,.61,2.43,.022,.032,GILT)
			for k in 21:
				var h := .372+.062*sin(j*17+k*2.8+x)
				if j == 3:
					h = .318
				else:
					h = maxf(h,.334)
				var pos := x+(k-10)*.112
				var color: Color = binding[(j*4+k*k+k*3+int(x))%binding.size()]
				_box(pos,y+h*.5,.461,.108,h,.161,color)
				_b.panel(pos,y+h-.054,.544,.092,.014,GILT)
				_b.panel(pos,y+.033,.544,.082,.009,BRASS)
				if k%3:
					_b.panel(pos,y+.148,.544,.069,.054,IVORY if k%4 else BRASS)
	_b.frame = Transform3D(Basis(Vector3.UP,PI/2),Vector3(15.12,0,0))
	_finish_wall(.12,2.04,1)
	_portal(3.7,3)
	_finish_wall(5.39,11.81,3,false)
	_portal(13.25,2.5)
	_finish_wall(14.659,16.911,1)
	_sconce(6.46)
	_picture(8.60,3.426,1.695,2.125)
	_b.frame = Transform3D(Basis.IDENTITY,Vector3(0,0,-17))
	_finish_wall(15.25,17.76,1)
	_finish_wall(19.24,21.91,1)
	_frame(18.5,1.9,.045,1.306,1.18,.074,GILT)
	_b.frame = Transform3D(Basis(Vector3.UP,PI),Vector3(22,0,0))
	_finish_wall(.081,6.78,3,false)
	_picture(3.433,2.87,1.9,2.257)
	_b.frame = Transform3D.IDENTITY
	_chair(20.15,9.95)
	_box(18.2,.009,-6.3,4.383,.013,3.726,JADE)
	for s: int in [-1,1]:
		_box(18.2+s*2.061,.018,-6.3,.037,.006,3.491,BRASS)
		_box(18.2,.018,-6.3+s*1.727,4.151,.006,.038,BRASS)
		_box(18.2+s*1.201,.733,-6.3,.023,.027,1.82,GILT)
		_box(18.2,.733,-6.3+s*.902,2.402,.027,.023,GILT)
	# A reading pile left on the rug corner keeps the library lived-in.
	_box(19.9,.053,-7.7,.36,.075,.26,WINE)
	_box(19.86,.112,-7.66,.33,.048,.24,JADE)
	_box(19.94,.147,-7.73,.3,.03,.22,WOOD)


func _gallery() -> void:
	# Continue the runner up each marble tread without changing the stair physics.
	for j in 6:
		var z := -11.2-j*.4
		var y := .2*(j+1)
		_box(11,y+.005,z,1.606,.009,.404,WINE)
		_box(11,y-.097,z+.204,1.606,.205,.009,RUBY)
		for s: int in [-1,1]:
			_box(11+s*.732,y+.011,z,.035,.005,.40,GILT)
			_box(11+s*.732,y-.097,z+.211,.035,.204,.006,BRASS)
	_box(11,1.206,-14.594,1.606,.011,2.384,WINE)
	for s: int in [-1,1]:
		_box(11+s*.732,1.214,-14.594,.036,.005,2.38,BRASS)
		_frame(11+s*2.008,.609,-13.381,.789,.922,.051,BRASS)
		_oval(Vector3(11+1.45*s,1.237,-11.05),Vector3(.102,.127,.101),GILT)
		_oval(Vector3(11+1.45*s,2.246,-13.35),Vector3(.102,.127,.101),GILT)
	_b.frame = Transform3D(Basis.IDENTITY,Vector3(11,0,-16.866))
	_frame(0,3.25,0,6.36,3.764,.083,WALNUT)
	_frame(0,3.25,.024,6.192,3.597,.049,GILT)
	_frame(0,3.25,.033,5.948,3.388,.055,BRASS)
	for x: float in [-1.79,1.79]:
		_box(x,3.25,.018,.052,3.32,.083,WALNUT)
		_box(x,3.25,.063,.016,3.325,.016,BRASS)
	_box(0,4.458,.01,5.919,.051,.074,WALNUT)
	_box(0,1.392,.029,6.60,.153,.264,MARBLE)
	for side: int in [-1,1]:
		var x := side*3.349
		for j in 5:
			_oval(Vector3(x+side*.095*(j-2),3.041,.096),Vector3(.095,2.15,.161),
					RUBY if j%2 else WINE,8,10)
		_box(x,2.334,.174,.583,.114,.199,GILT)
		_oval(Vector3(x,2.276,.271),Vector3(.049,.203,.059),BRASS)
		_oval(Vector3(side*3.745,5.261,.085),Vector3(.128,.129,.125),GILT)
	_box(0,5.262,.075,7.453,.087,.089,BRASS)
	_b.frame = Transform3D.IDENTITY


# A layered mountain lake fills the old flat rectangle. Draw the silhouette of
# each ridge as a strip so the view holds up from the gallery at arm's length.
func _vista() -> void:
	_b.frame = Transform3D(Basis.IDENTITY,Vector3(11,0,-16.898))
	for j in 32:
		var u := float(j)/31.0
		var sky := Color("ffbb86").lerp(Color("75c4de"),smoothstep(.23,.97,u))
		_b.panel(0,1.60+(j+.5)*3.30/32,0,5.90,3.30/32,sky)
	_disc2(.821,3.811,.002,.401,Color("fff09a"))
	for cloud: Array in [[-1.31,4.155,.57],[1.834,4.632,.46],[-2.36,3.728,.33],[1.57,3.71,.357]]:
		var x: float = cloud[0]
		var y: float = cloud[1]
		var r: float = cloud[2]
		_silhouette([_ellipse(x,y,r,r*.114),
				_ellipse(x-r*.23,y+.049,r*.361,r*.361*.513),
				_ellipse(x+r*.153,y+.057,r*.264,r*.132)],.004,IVORY)
	for k in 3:
		var col := [Color("99859a"),Color("646886"),Color("387481")]
		var prev := Vector3.ZERO
		for j in 97:
			var x := -2.95+5.9*j/96
			var h := 2.19+(.22-k*.042)*absf(x)+(.58-.225*k)
			h += .152*sin(x*3.97+k*6.83)+.065*sin(x*9+k*12)+.023*sin(21*x+k)
			var next := Vector3(x,h,.006+.002*k)
			if j:
				_b.face(Vector3(prev.x,1.6,prev.z),Vector3(next.x,1.6,next.z),next,col[k],prev)
			prev = next
	_b.panel(0,1.97,.013,5.9,.74,Color("75b3bc"))
	for j in 16:
		_b.panel(.821+.089*sin(j*12),2.319-j*.044,.015,.32+.083*cos(j*1.8),.018,Color("ffe5ab"))
	for s: int in [-1,1]:
		var trees: Array[PackedVector2Array] = []
		for j in 26:
			var u := float(j)/25
			var x := s*(2.722-u*1.571)
			var h := 1.121-u*.576+.126*sin(j*.774+s)
			for row in 3:
				var width := .209-.038*row
				var y := 1.768+row*.172
				trees.append(PackedVector2Array([Vector2(x-width,y),Vector2(x+width,y),
						Vector2(x,y+h*(1-.15*row))]))
		_silhouette(trees,.018,Color("275462"))
		var shrubs: Array[PackedVector2Array] = []
		for j in 8:
			shrubs.append(_ellipse(s*(2.61-j*.271),1.741+.05*sin(j),.326,.326*.47))
		_silhouette(shrubs,.02,Color("436c51"))
	for j in 4:
		var p := Vector3(-.616+.234*j,3.601+.138*sin(j),.021)
		for s: int in [-1,1]:
			var tip := p+Vector3(.109*s,.051,.0)
			var wing := p+Vector3(.04*s,.046,0)
			_b.face(p,tip if s > 0 else wing,wing if s > 0 else tip,INK)
