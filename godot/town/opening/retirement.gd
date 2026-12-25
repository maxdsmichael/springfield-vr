# North-facing frontage. The bus points toward local +X, right from the street.
extends RefCounted

const BROWN := Color("664036")
const SEAM := Color("422433")
const WALL := Color("daa94c")
const OCHRE := Color("a97637")
const RED := Color("ae2d28")
const SHADE := Color("782127")
const PAPER := Color("ffdfa0")
const CREAM := Color("fff0c8")
const YELLOW := Color("ffb124")
const GOLD := Color("e38812")
const STEEL := Color("8598aa")
const TIRE := Color("282333")
const INK := Color("161522")
const SEAT := Color("487571")
const EDGE := Color("31505a")
const LAMP := Color("ffdd64")
const REAR := Color("ea4030")
# What the colours are painted on (docs/materials.md). Walls, roofs, the face of the board and the number plate stay plain.
const MADE := {
	BROWN: "painted_wood", OCHRE: "painted_wood", RED: "painted_wood", SHADE: "painted_wood",
	PAPER: "painted_wood", SEAM: "painted_wood"
}
const MADE_ENTRY := {OCHRE: "stone", BROWN: "painted_wood", RED: "painted_wood", LAMP: "brass"}
# EDGE is the floor of the bus here. On the wheels it is a hub cap, and between the seats the cushions.
const MADE_BUS := {
	YELLOW: "enamel", GOLD: "enamel", BROWN: "painted_metal", SEAM: "painted_metal", INK: "painted_metal",
	STEEL: "chrome", EDGE: "rubber", CREAM: "glass", REAR: "glass"
}
const MADE_WHEEL := {
	TIRE: "rubber", INK: "rubber", STEEL: "steel", EDGE: "painted_metal", GOLD: "enamel", BROWN: "painted_metal"
}
const MADE_CABIN := {SEAT: "vinyl", EDGE: "vinyl", INK: "painted_metal", TIRE: "dull_plastic"}
const MADE_ENGINE := {
	TIRE: "iron", STEEL: "iron", INK: "iron", YELLOW: "enamel", GOLD: "enamel", OCHRE: "painted_metal"
}
const MADE_HOSES := {INK: "rubber", STEEL: "steel"}      # and the stays that hold the hood up

var _b: RefCounted
var _d: RefCounted
var _lights: Node
var _holes: Array[Rect2] = []


func build(shell: RefCounted, detail: RefCounted, lights: Node, lot: Dictionary) -> void:
	_b = shell
	_d = detail
	_lights = lights
	var front: Transform3D = shell.frame
	var previous: Transform3D = detail.frame
	var size: Vector2 = lot.rect.size
	_made(MADE)
	for i in 4:
		var normal: Vector3 = [Vector3.BACK,Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT][i]
		var w := size.x if i%2==0 else size.y
		var depth := size.y if i%2==0 else size.x
		var origin := Vector3.FORWARD*size.y*.5+normal*depth*.5
		_b.frame = front*Transform3D(Basis(Vector3.UP.cross(normal),Vector3.UP,normal),origin)
		_d.frame = _b.frame
		_elevation(w,lot.height,i)
	_b.frame = front
	_d.frame = front
	_made({})
	_roof(size.x,size.y,lot.height)
	_made(MADE)
	_board()
	_b.frame = front.translated_local(Vector3(5.05,0,5.54))
	_d.frame = _b.frame
	_bus()
	shell.frame = front
	detail.frame = previous
	_made({})      # the next building draws into the same two batches


func _made(table: Dictionary) -> void:
	_b.made = table
	_d.made = table


func _box(x: float, y: float, z: float, w: float, h: float, depth: float, tint: Color) -> void:
	_b.box(Vector3(x,y,z),Vector3(w,h,depth),tint)


func _line(a: Vector3, b: Vector3, size: float, color: Color) -> void:
	var axis := a.direction_to(b)
	var x := axis.cross(Vector3.BACK if absf(axis.z)<.97 else Vector3.RIGHT).normalized()
	_d.frame = _b.frame*Transform3D(Basis(x,axis,x.cross(axis)),(a+b)*.5)
	_d.box(Vector3.ZERO,Vector3(size,a.distance_to(b),size),color)
	_d.frame = _b.frame


func _elevation(w: float, h: float, index: int) -> void:
	_holes.clear()
	var n := 7 if index%2==0 else 5
	var step := (w-1.04)/n
	for row in 2:
		for i in n:
			var x := (i-(n-1)*.5)*step
			if index==0 and row==0 and i==3:
				_entry()
				continue
			var y := 1.684 if row==0 else 4.74
			var width := step*.678
			var ht := 1.346
			_holes.append(Rect2(x-width*.5,y-ht*.5,width,ht))
			_lights.recess(_b.frame,x,y,width,ht,.031,1.06)
			for side: int in [-1,1]:
				_box(x+side*(width+.105)*.5,y,.073,.105,ht,.146,BROWN)
				_box(x,y+side*(ht+.105)*.5,.073,width+.21,.105,.146,BROWN)
			_box(x,y-.795,.092,width+.337,.116,.206,PAPER)
			_box(x,y+.394,.07,width,.037,.064,OCHRE)
			if row==0:
				_box(x,.295,.026,width+.171,.418,.052,OCHRE)
	_b.pierced(0,h*.5,0,w,h,WALL,_holes)
	_box(0,h-.082,.041,w,.164,.082,SEAM)
	_box(0,3.178,.069,w,.104,.138,BROWN)
	if index==0:
		# Continuous covered porch with an unobstructed central bay.
		_box(0,2.944,.559,w-.62,.154,1.118,RED)
		_box(0,2.853,1.074,w-.584,.059,.113,SHADE)
		_box(0,2.84,.506,w-.686,.048,.945,PAPER)
		for i in 8:
			var x := (i-3.5)*step
			_box(x,1.412,.843,.12,2.824,.14,RED)
			_box(x,.222,.843,.199,.444,.223,BROWN)
			_box(x,2.743,.843,.202,.173,.212,SHADE)
	else:
		_box(0,2.956,.076,w,.176,.152,RED)
		_box(0,.109,.029,w,.218,.058,BROWN)


func _entry() -> void:
	_made(MADE_ENTRY)
	_holes.append(Rect2(-1.066,.079,2.132,2.401))
	_lights.recess(_b.frame,0,1.2795,2.132,2.401,.056,1.334)
	_box(0,.049,.11,2.349,.098,.22,OCHRE)
	_box(0,2.564,.094,2.384,.168,.188,BROWN)
	_box(0,1.289,.101,.082,2.39,.134,RED)
	for s: int in [-1,1]:
		_box(s*1.125,1.283,.076,.118,2.408,.152,BROWN)
		_box(s*.551,.316,.107,1.017,.442,.093,RED)
		_box(s*.551,2.096,.101,1.017,.072,.087,RED)
		_box(s*.141,1.151,.19,.044,.447,.108,LAMP)
	_made(MADE)


func _roof(w: float, depth: float, height: float) -> void:
	var run := depth*.5
	for sign_z: int in [-1,1]:
		var side := Vector3(0,0,sign_z*run-run)
		var left := side+Vector3(-w*.5,height,0)
		var right := side+Vector3(w*.5,height,0)
		var ridge := Vector3(0,.822,-sign_z*run)
		if sign_z>0:
			_b.face(left,right,right+ridge,RED,left+ridge)
		else:
			_b.face(right,left,left+ridge,SHADE,right+ridge)
		_box(0,height-.015,side.z,.32+w,.16,.231,RED)
	for sign_x: int in [-1,1]:
		var x := sign_x*w*.5
		_b.face(Vector3(x,height,-run+sign_x*run),Vector3(x,height,-run-sign_x*run),
				Vector3(x,height+.822,-run),WALL)
		for s: int in [-1,1]:
			_line(Vector3(x,height,-run+s*run),Vector3(x,height+.822,-run),.143,SHADE)
	_box(0,height+.83,-run,w+.253,.128,.173,RED)
	for x: float in [-7.072,-5.998]:
		var foot := Vector3(x,height+.575,-run+1.25)
		_line(foot,foot+Vector3(-.289,1.069,.017),.058,INK)
		_line(foot+Vector3(-.559,.668,0),foot+Vector3(.141,.861,0),.047,INK)


func _board() -> void:
	var save: Transform3D = _b.frame
	_b.frame = save.translated_local(Vector3(-3.76,0,3.62))
	_d.frame = _b.frame
	for s: int in [-1,1]:
		_box(s*1.175,.413,-.028,.162,.826,.135,BROWN)
	_box(0,1.402,0,3.158,1.568,.155,SEAM)
	_b.made = {}      # the face is there to be read
	_b.panel(0,1.402,.081,3.07,1.473,WALL)
	_b.panel(0,1.402,.086,2.984,1.395,PAPER)
	for i in 3:
		var line: String = ["SPRINGFIELD","RETIREMENT","CASTLE"][i]
		_b.lettering(line,Vector3(0,1.854-i*.448,.095),2.785,.346,BROWN)
	_b.frame = save
	_d.frame = save


func _bus() -> void:
	var bus: Transform3D = _b.frame
	_made(MADE_BUS)
	_box(0,.51,0,7.397,.26,1.674,INK)
	_box(-.782,.838,0,5.954,.701,2.093,YELLOW)
	_box(-.782,1.191,0,5.934,.049,2.041,EDGE)
	_box(-.782,2.831,0,6.033,.15,2.135,YELLOW)
	_box(-.782,2.928,0,6.007,.112,2.045,YELLOW)
	_box(-.782,3.018,0,5.925,.074,1.779,YELLOW)
	for i in 6:
		_box(-3.194+i*.957,3.056,0,.025,.025,1.586,GOLD)
	for side: int in [-1,1]:
		var pose := bus*Transform3D(Basis(Vector3.UP,0 if side==1 else PI),Vector3.ZERO)
		_b.frame = pose
		_d.frame = pose
		_bus_side(side)
		for x: float in [-2.426,2.793]:
			_wheel(x*side)
		_b.frame = bus*Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3.ZERO)
		_d.frame = _b.frame
		_bus_end(side)
	_b.frame = bus
	_d.frame = bus
	_cabin()
	_hood()


func _bus_side(s: int) -> void:
	_box(-.779*s,1.471,1.023,5.942,.586,.091,YELLOW)
	_box(-1.274*s,.828,1.057,4.951,.031,.022,BROWN)
	_box(-1.274*s,1.279,1.074,4.951,.037,.022,INK)
	_box(-.779*s,1.782,1.037,5.944,.041,.082,GOLD)
	_box(-.779*s,2.751,1.031,5.947,.053,.084,GOLD)
	var start := -3.744
	var step := .984
	for i in 7:
		var x := (start+i*step)*s
		_box(x,2.263,1.021,.091,.923,.094,YELLOW)
		if i==6:
			break
		var cx := x+step*.5*s
		_lights.clear(_b.frame,cx,2.263,step-.091,.923,1.012,false)
		_box(cx,2.508,1.044,step-.091,.022,.022,BROWN)
		for edge: int in [-1,1]:
			_box(cx+edge*(step-.117)*.5,2.263,1.063,.026,.923,.021,SEAM)
	_b.lettering("SPRINGFIELD ELEMENTARY",Vector3(-1.255*s,1.646,1.075),4.474,.183,SEAM)
	_b.lettering("SCHOOL",Vector3(-1.255*s,1.416,1.075),2.301,.179,SEAM)
	# Folding passenger entrance with a pair of grab rails.
	if s>0:
		_box(1.666,1.148,1.073,.917,1.193,.037,GOLD)
		for x: float in [1.254,1.66,2.095]:
			_box(x,1.132,1.097,.025,1.169,.022,BROWN)
		for x: float in [1.47,1.876]:
			_box(x,1.132,1.095,.353,1.078,.017,YELLOW)
		_box(1.66,2.263,1.057,.041,.923,.051,GOLD)
		_box(1.166,1.354,1.115,.039,.568,.039,SEAM)
		for h: float in [1.073,1.626]:
			_box(1.166,h,1.084,.041,.043,.076,SEAM)
	else:
		_d.lettering("05",Vector3(-1.668,1.491,1.086),.54,.34,BROWN)
	_box(2.936*s,1.064,.936,1.483,.683,.207,YELLOW)
	_box(2.936*s,1.423,.954,1.476,.064,.195,GOLD)
	for j in 6:
		_d.panel((3.12+j*.071)*s,1.287,1.045,.034,.145,SEAM)


func _wheel(x: float) -> void:
	var c := Vector3(x,.484,.857)
	_made(MADE_WHEEL)
	_axial(c,.475,.214,TIRE,24)
	_axial(c+Vector3.BACK*.212,.4,.029,INK,24)
	_axial(c+Vector3.BACK*.239,.264,.016,STEEL,20)
	_axial(c+Vector3.BACK*.254,.194,.009,EDGE,20)
	_axial(c+Vector3.BACK*.263,.098,.016,GOLD,14)
	for i in 7:
		var v := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/7)
		_axial(c+v*.147+Vector3.BACK*.261,.024,.014,STEEL,6)
	# Painted wheel-arch lip follows the wheel without filling its centre.
	for i in 16:
		var p := Vector3.RIGHT.rotated(Vector3.BACK,PI*i/16)
		var q := Vector3.RIGHT.rotated(Vector3.BACK,PI*(i+1)/16)
		var offset := c+Vector3.BACK*.252
		_d.face(offset+p*.496,offset+p*.558,offset+q*.558,GOLD,offset+q*.496)
		_d.face(offset+p*.558,offset+p*.576,offset+q*.576,BROWN,offset+q*.558)
	_made(MADE_BUS)


func _axial(p: Vector3, r: float, depth: float, color: Color, count := 12) -> void:
	var d := Vector3.BACK*depth
	for i in count:
		var a := Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/count)*r
		var b := Vector3.RIGHT.rotated(Vector3.BACK,(i+1)*TAU/count)*r
		_d.face(p+a,p+b,p+b+d,color.darkened(.18),p+a+d)
		_d.face(p+d,p+a+d,p+b+d,color)
		_d.face(p,p+b,p+a,color.darkened(.33))


func _bus_end(side: int) -> void:
	var forward := side==1
	var z := 2.166 if forward else 3.744
	_box(0,1.481,z,2.031,.62,.069,YELLOW)
	_box(0,2.258,z,.051,.958,.07,SEAM)
	for s: int in [-1,1]:
		_lights.clear(_b.frame,s*.502,2.263,.949,.939,z,false)
		_box(s*.903,2.855,z+.066,.157,.107,.072,SEAM)
		_axial(Vector3(s*.903,2.855,z+.103),.047,.019,REAR)
	if forward:
		z = 3.68
		for s: int in [-1,1]:
			_line(Vector3(s*.167,1.801,2.235),Vector3(s*.864,1.976,2.235),.026,INK)
		_box(0,1.013,z,2.063,.801,.085,YELLOW)
		_box(0,1.041,z+.052,1.037,.622,.036,INK)
		for i in 8:
			_box(0,.802+.069*i,z+.076,.986,.026,.023,STEEL)
	else:
		_box(0,1.035,z+.055,1.002,1.005,.059,GOLD)
		_box(0,1.037,z+.088,.947,.926,.022,YELLOW)
		_box(.313,1.125,z+.115,.251,.059,.059,INK)
		_box(0,.818,z+.103,.408,.173,.03,PAPER)
		_d.lettering("BUS 05",Vector3(0,.818,z+.124),.349,.095,INK)
	for s: int in [-1,1]:
		_axial(Vector3(s*.787,1.142,z+.055),.143,.035,SEAM)
		_axial(Vector3(s*.787,1.142,z+.087),.102,.026,CREAM if forward else REAR)
		_axial(Vector3(s*.787,.87,z+.062),.059,.022,GOLD if forward else REAR)
	_box(0,.537,3.772,2.164,.223,.136,INK)
	_box(0,.571,3.834,2.09,.068,.031,STEEL)


func _cabin() -> void:
	# High padded backs visible through both banks, with a central aisle.
	_made(MADE_CABIN)
	for i in 6:
		var x := -3.343+i*.898
		for s: int in [-1,1]:
			if i==5 and s==1:
				continue
			var z := .579*s
			_box(x+.24,1.374,z,.19,.322,.233,INK)
			_box(x+.24,1.58,z,.547,.127,.743,EDGE)
			_box(x,1.832,z,.126,.665,.748,SEAT)
			_box(x,2.18,z,.131,.055,.709,EDGE)
	_box(1.923,1.814,-.497,.271,.122,.691,INK)
	_line(Vector3(1.884,1.714,-.481),Vector3(1.579,1.96,-.481),.053,TIRE)
	for i in 12:
		var a := TAU*i/12
		var b := TAU*(i+1)/12
		var at := Vector3(1.579,1.96,-.481)
		var v := Vector3(.11,.132,0)
		var w := Vector3.BACK*.174
		_line(at+v*cos(a)+w*sin(a),at+v*cos(b)+w*sin(b),.025,TIRE)


func _hood() -> void:
	# The hood is propped forward toward the grille, clear of the driver's glass.
	_b.made = MADE_ENGINE
	_d.made = MADE_HOSES
	_box(2.944,1.119,0,1.519,.217,1.889,TIRE)
	_box(2.85,1.337,0,.771,.257,.721,STEEL)
	for i in 5:
		_box(2.542+.134*i,1.496,0,.078,.072,.623,INK)
	for s: int in [-1,1]:
		_line(Vector3(3.581,1.322,.758*s),Vector3(2.996,2.373,.758*s),.031,STEEL)
		_line(Vector3(2.466,1.364,.58*s),Vector3(3.401,1.313,.58*s),.137,INK)
	var saved: Transform3D = _b.frame
	_b.frame = saved*Transform3D(Basis(Vector3.BACK,1.037),Vector3(2.833,2.153,0))
	_box(0,0,0,1.713,.204,1.953,YELLOW)
	_box(0,-.102,0,1.565,.039,1.764,OCHRE)
	for s: int in [-1,1]:
		_box(0,-.129,.598*s,1.457,.055,.062,GOLD)
		_box(0,.101,.924*s,1.607,.022,.061,GOLD)
	_b.frame = saved
