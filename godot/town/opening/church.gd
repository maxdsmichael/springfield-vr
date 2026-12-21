# A church with a full-depth nave. The five lights above the platform
# are seen through the clear lower panes on either side of the pews.
extends RefCounted

const WHITE := Color("fff7df")
const PLASTER := Color("f4dcc1")
const WALL := Color("fff1cb")
const TRIM := Color("b4bdad")
const FOREST := Color("236353")
const ROOF := Color("398162")
const INK := Color("322638")
const OAK := Color("965043")
const DARK := Color("572935")
const MAPLE := Color("d1865e")
const BRASS := Color("efb44c")
const LILAC := Color("cf93d3")
const RUG := Color("aa3455")
const LEAD := Color("54243e")
const CLEAR := Color(.55,.79,.9,.12)
const JEWELS := [Color("fd5598ba"),Color("ffad4fca"),Color("ae4ac2c9"),Color("f33474c5"),Color("f6845cb5")]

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
	var depth: float = lot.rect.size.y
	var width: float = lot.rect.size.x
	var height: float = lot.height
	for i in 4:
		var basis := Basis(Vector3.UP,i*PI*.5)
		var span := width if i%2 == 0 else depth
		var center := Vector3.FORWARD*depth*.5 + basis.z*(depth if i%2 == 0 else width)*.5
		_frame(front*Transform3D(basis,center))
		_holes.clear()
		if i == 0:
			for x: float in [-4.137,4.137]:
				_window(x,1.121,.92,4.419,false)
			_entrance()
		elif i == 2:
			for j in range(-2,3):
				_window(j*2.083,1.354,.899,5.112-.41*absf(j),true)
		else:
			for j in range(-2,3):
				_window(j*2.842,.914,.946,4.376,false)
			_side(span)
		_wall(span,height,i == 0)
		if i%2 == 0:
			_gable()
	_frame(front)
	_roof()
	_steeple()
	_board()
	_nave()
	_b.frame = front
	_d.frame = previous


func _frame(f: Transform3D) -> void:
	_b.frame = f
	_d.frame = f


func _box(x: float,y: float,z: float,w: float,h: float,d: float,color: Color) -> void:
	_b.box(Vector3(x,y,z),Vector3(w,h,d),color)


func _wall(span: float,h: float,entry: bool) -> void:
	_b.pierced(0,h*.5,0,span,h,WALL,_holes)
	var f: Transform3D = _b.frame
	var reverse: Array[Rect2] = []
	for r in _holes:
		reverse.append(Rect2(-r.end.x,r.position.y,r.size.x,r.size.y))
	_b.frame = f*Transform3D(Basis(Vector3.UP,PI),Vector3.FORWARD*.168)
	_b.pierced(0,h*.5,0,span-.324,h,PLASTER,reverse)
	_b.frame = f
	if entry:
		for side: int in [-1,1]:
			_box(side*(span+2.64)*.25,.239,.013,(span-2.64)*.5,.471,.186,TRIM)
			_box(side*(span+2.64)*.25,.492,.026,(span-2.64)*.5,.07,.203,WHITE)
	else:
		_box(0,.239,.013,span,.471,.186,TRIM)
		_box(0,.492,.026,span,.07,.203,WHITE)
	_box(0,6.184,.036,span,.238,.189,WHITE)
	_box(0,6.351,.04,span+.041,.102,.237,FOREST)
	for s: int in [-1,1]:
		_box(s*(span*.5-.155),3.282,.024,.299,5.788,.179,WHITE)


func _strip(a: Vector3,b: Vector3,w: float,color: Color,reverse := false) -> void:
	var n := (b-a).cross(Vector3.BACK).normalized()*w*.5
	if reverse:
		_b.face(a-n,b-n,b+n,color,a+n)
	else:
		_b.face(a+n,b+n,b-n,color,a-n)


func _arch(x: float,y: float,z: float,r: float,index: int) -> Vector3:
	var a := PI*index/12
	return Vector3(x+r*cos(a),y+r*sin(a),z)


func _window(x: float,sill: float,r: float,y: float,stained: bool) -> void:
	var h := y-sill
	var mid := y-h*.5
	_holes.append(Rect2(x-r,sill,r*2,h+r))
	for s: int in [-1,1]:
		_box(x+s*(r+.059),mid,-.072,.121,h+.011,.252,TRIM if stained else WHITE)
		_box(x+s*(r+.124),mid,.056,.047,h,.044,FOREST)
	_box(x,sill-.069,-.013,2*r+.421,.147,.449,TRIM)
	_box(x,sill-.164,.038,2*r+.22,.071,.243,WHITE)
	for i in 12:
		var a := _arch(x,y,0,r,i)
		var b := _arch(x,y,0,r,i+1)
		var c := Vector3(b.x,y+r,0)
		var e := Vector3(a.x,y+r,0)
		var back := Vector3.FORWARD*.168
		# Fill both corners of the rectangular cut. The crown meets the wall exactly.
		if i != 6:
			_b.face(a,e,b,WALL)
			_b.face(a+back,b+back,e+back,PLASTER)
		if i != 5:
			_b.face(b,e,c,WALL)
			_b.face(b+back,c+back,e+back,PLASTER)
		_b.face(a,b,b+back,TRIM,a+back)
		_strip(a+Vector3.BACK*.047,b+Vector3.BACK*.047,.189,WHITE)
		_strip(a+back*1.07,b+back*1.07,.121,MAPLE,true)
		_strip(_arch(x,y,.059,r+.117,i),_arch(x,y,.059,r+.117,i+1),.047,FOREST)
		var tint: Color = JEWELS[((i>>1)+2)%5]
		_lights.facet(_b.frame,Vector3(x,y,-.077),a+Vector3.FORWARD*.077,b+Vector3.FORWARD*.077,tint)
		if i%2 == 0:
			_strip(Vector3(x,y,-.064),a+Vector3.FORWARD*.064,.028,LEAD)
	_box(x,y,-.075,2*r,.056,.105,LEAD)
	if stained:
		_mosaic(x,sill,r,h)
	else:
		_lights.clear(_b.frame,x,mid,2*r,h,-.077)
		_box(x,mid,-.084,.066,h,.097,FOREST)
		_box(x,y-.943,-.081,2*r,.068,.106,FOREST)
		for s: int in [-1,1]:
			_box(x+s*(r-.102),mid,-.079,.028,h,.061,LEAD)


func _mosaic(x: float,sill: float,r: float,h: float) -> void:
	# Jitter the internal intersections but leave the perimeter exactly on the reveal.
	var last: Array[Vector3] = []
	for j in 7:
		var row: Array[Vector3] = []
		for i in 5:
			var a := x-r+i*r*.5
			var b := sill+h*j/6
			if i>0 and i<4:
				a += .139*cos(j*4.7+i*1.68+x)
			if j>0 and j<6:
				b += .117*sin(i*1.8+j*2.34+x)
			var p := Vector3(a,b,-.077)
			row.append(p)
			if i and j:
				var tint: Color = JEWELS[(j*3+i*2+int(absf(x)))%5]
				_lights.facet(_b.frame,last[i-1],last[i],p,tint,row[i-1])
				_lead(last[i],p)
				_lead(row[i-1],p)
		last = row


func _lead(a: Vector3,b: Vector3) -> void:
	_strip(a+Vector3.BACK*.012,b+Vector3.BACK*.012,.024,LEAD)
	_strip(a+Vector3.FORWARD*.012,b+Vector3.FORWARD*.012,.024,LEAD,true)

func _entrance() -> void:
	_holes.append(Rect2(-1.32,0,2.64,3.556))
	for s: int in [-1,1]:
		_box(s*1.419,1.902,.034,.208,3.804,.491,DARK)
		_box(s*1.481,1.986,.166,.179,3.76,.274,WHITE)
	_box(0,3.69,.025,2.638,.285,.487,DARK)
	_box(0,3.873,.169,3.453,.175,.396,WHITE)
	_box(0,.034,.192,3.456,.078,.621,TRIM)


func _side(span: float) -> void:
	for i in range(-2,4):
		var x := clampf((i-.5)*2.842,-span*.5+.233,span*.5-.233)
		_box(x,2.866,.052,.312,4.863,.263,TRIM)
		_box(x,5.341,.073,.397,.151,.33,WHITE)
		_box(x,.842,.081,.445,.736,.345,WHITE)
	for i in 17:
		_d.box(Vector3((i-8)*.86,6.034,.1),Vector3(.115,.155,.291),TRIM)


func _gable() -> void:
	var a := Vector3(-6.5,6.4,0)
	var b := Vector3(6.5,6.4,0)
	var c := Vector3(0,9.843,0)
	_b.face(a,b,c,WHITE)
	var back := Vector3.FORWARD*.169
	_b.face(a+back,c+back,b+back,PLASTER)
	for s: int in [-1,1]:
		_strip(Vector3(s*6.73,6.182,.275),Vector3(0,9.745,.275),.204,WHITE)
		_strip(Vector3(s*6.712,6.343,.302),Vector3(0,9.901,.302),.134,FOREST)


func _roof() -> void:
	var back := Vector3.FORWARD*15.576
	var peak := Vector3(0,9.904,.288)
	for s: int in [-1,1]:
		var eave := Vector3(6.792*s,6.306,.288)
		var a := peak if s>0 else eave
		var b := eave if s>0 else peak
		_b.face(a,b,b+back,ROOF,a+back)
		var low := Vector3.DOWN*.142
		_b.face(a+low,a+back+low,b+back+low,PLASTER,b+low)
		_box(s*6.731,6.263,-7.5,.172,.211,15.634,FOREST)
	_box(0,9.892,-7.5,.247,.139,15.689,FOREST)
	for z: float in [-2.212,-5.172,-8.131,-11.07,-14.098]:
		_box(0,6.252,z,12.689,.183,.187,OAK)
		for side: int in [-1,1]:
			var a := Vector3(side*6.321,6.277,z)
			var b := Vector3(0,9.601,z)
			var n := (b-a).cross(Vector3.BACK).normalized()*.096
			var rear := Vector3.FORWARD*.13
			_strip(a,b,.192,OAK)
			_strip(a+rear,b+rear,.192,OAK,true)
			_b.face(a+n,a+n+rear,b+n+rear,DARK,b+n)
			_b.face(b-n,b-n+rear,a-n+rear,DARK,a-n)
		_box(0,7.852,z,.143,3.092,.154,OAK)
		_box(0,5.838,z,.043,.839,.047,DARK)
		_box(0,5.301,z,.374,.362,.373,WHITE)
		_box(0,5.54,z,.454,.113,.45,BRASS)
		for i in 4:
			var face := Basis(Vector3.UP,i*PI*.5)
			var corner := Vector3(0,5.15,z)+face*Vector3(-.154,0,.194)
			var edge := corner+face.x*.308
			_lights.highlight(_b.frame,corner,edge,edge+Vector3.UP*.304,corner+Vector3.UP*.304,Color("ffe7a1"))


func _steeple() -> void:
	# A two-stage belfry rises out of the main ridge at the entrance.
	_box(0,6.91,.054,3.709,6.064,.208,WHITE)
	_box(0,9.382,-1.648,3.687,1.164,3.542,WHITE)
	_box(0,9.907,-1.648,3.97,.249,3.881,TRIM)
	_box(0,10.14,-1.648,4.101,.236,4.016,WHITE)
	_box(0,10.312,-1.648,3.638,.128,3.601,FOREST)
	var f: Transform3D = _b.frame
	for quarter in 4:
		var turn := Basis(Vector3.UP,quarter*PI*.5)
		_frame(f*Transform3D(turn,Vector3(0,0,-1.648)+turn.z*1.477))
		_box(0,11.592,0,2.906,2.477,.197,WHITE)
		_box(0,11.642,.104,1.627,1.982,.099,INK)
		for i in 9:
			_box(0,10.861+i*.199,.169,1.553,.124,.121,TRIM)
		for side: int in [-1,1]:
			_box(side*1.246,11.59,.098,.245,2.49,.189,TRIM)
			_box(side*.879,11.66,.156,.156,2.09,.186,WHITE)
		var tip := Vector3(0,17.211,-1.477)
		_b.face(Vector3(-1.74,13.146,.263),Vector3(1.74,13.146,.263),tip,WHITE)
		_b.face(Vector3(-1.744,13.141,.281),Vector3(-1.584,13.141,.281),tip+Vector3.BACK*.009,TRIM)
	_frame(f)
	_box(0,12.903,-1.648,3.537,.227,3.537,TRIM)
	_box(0,13.079,-1.648,3.689,.172,3.689,FOREST)
	_box(0,17.793,-1.648,.148,2.017,.162,BRASS)
	_box(0,18.149,-1.648,1.236,.161,.169,BRASS)
	_rose()


func _rose() -> void:
	var c := Vector3(0,6.367,.191)
	for i in 16:
		var a := Vector3(cos(TAU*i/16),sin(TAU*i/16),0)
		var b := Vector3(cos(TAU*(i+1)/16),sin(TAU*(i+1)/16),0)
		_b.face(c+a*1.092,c+a*1.092+Vector3.FORWARD*.052,c+b*1.092+Vector3.FORWARD*.052,FOREST,c+b*1.092)
		_b.face(c+a*.959,c+a*1.092,c+b*1.092,FOREST,c+b*.959)
		_b.face(c,c+a*.96,c+b*.96,JEWELS[i%5])
		_strip(c+Vector3.BACK*.017,c+a+Vector3.BACK*.017,.041,LEAD)
	_box(0,6.369,.248,.127,1.265,.069,WHITE)
	_box(0,6.56,.246,.804,.132,.084,WHITE)


func _board() -> void:
	for s: int in [-1,1]:
		_box(4.047+s*1.285,.498,.19,.134,.991,.137,FOREST)
	_box(4.047,1.142,.244,3.427,1.379,.16,FOREST)
	_box(4.047,1.016,.323,3.269,.961,.07,INK)
	_b.lettering("FIRST CHURCH OF SPRINGFIELD",Vector3(4.047,1.658,.337),3.158,.156,WHITE)
	_b.lettering("SUNDAY AT TEN",Vector3(4.047,1.302,.374),2.92,.158,BRASS)
	_b.lettering("COME AS YOU ARE",Vector3(4.047,1.029,.374),2.914,.189,WHITE)
	_b.lettering("STAY FOR THE COFFEE",Vector3(4.047,.756,.374),2.907,.184,WHITE)

func _nave() -> void:
	_box(0,.021,-7.51,12.821,.112,14.796,MAPLE)
	_box(0,.084,-5.909,2.118,.018,11.539,RUG)
	for s: int in [-1,1]:
		_box(s*.982,.095,-5.822,.031,.008,11.297,BRASS)
		for i in 7:
			_pew(s*3.336,-2.251-i*1.264)
	_box(0,.17,-13.022,12.594,.213,3.741,OAK)
	_box(0,.321,-13.352,12.628,.133,2.997,MAPLE)
	_box(0,.396,-13.426,5.58,.024,2.667,RUG)
	_box(0,.548,-12.678,1.368,.283,.974,DARK)
	_box(0,1.064,-12.678,1.054,.969,.653,OAK)
	_box(0,1.585,-12.678,1.627,.144,.921,DARK)
	_box(0,1.087,-12.339,.721,.827,.055,FOREST)
	_box(0,1.12,-12.299,.05,.531,.032,BRASS)
	_box(0,1.213,-12.296,.32,.064,.047,BRASS)
	for s: int in [-1,1]:
		_box(s*.253,1.694,-12.665,.48,.066,.631,WHITE)
		_box(s*1.821,.617,-12.971,.487,.461,.482,TRIM)
		for i in 6:
			var x := s*1.821+.311*cos(i*1.88)
			var z := -12.971+.231*sin(i*1.88)
			var y := .99+.097*cos(i*2.15)
			_d.box(Vector3(x,y,z),Vector3(.356,.467,.319),FOREST)
			_d.box(Vector3(x,y+.231,z+.136),Vector3(.13,.141,.142),RUG if i%2 else BRASS)
	_organ()


func _pew(x: float,z: float) -> void:
	_box(x,.529,z,4.232,.116,.568,MAPLE)
	_box(x,.779,z+.297,4.119,.827,.117,OAK)
	_box(x,1.191,z+.297,4.173,.073,.167,DARK)
	_box(x,.807,z+.398,3.78,.192,.126,DARK)
	for s: int in [-1,1]:
		_box(x+s*2.064,.534,z,.16,.926,.829,OAK)
		_box(x+s*2.064,.992,z,.188,.091,.871,DARK)
	for i in 4:
		_d.box(Vector3(x+(i-1.5)*.861,.944,z+.388),Vector3(.236,.321,.041),LILAC if i%2 else BRASS)


func _organ() -> void:
	_box(4.577,.954,-13.678,2.634,1.158,1.056,DARK)
	_box(4.577,1.421,-13.051,2.518,.179,.448,OAK)
	for s: int in [-1,1]:
		_box(4.577+s*1.207,2.124,-13.797,.205,3.407,.615,OAK)
		_box(4.577+s*1.207,3.846,-13.797,.29,.104,.689,BRASS)
	for i in 13:
		var x := 4.577+(i-6)*.166
		var h := 1.226+.212*absf(i-6)
		_box(x,1.495+h*.5,-13.81,.142,h,.289,TRIM)
		_box(x,1.589+h*.5,-13.659,.031,h-.237,.036,WHITE)
		_box(x,1.676,-13.655,.109,.108,.056,INK)
	for i in 24:
		_d.box(Vector3(3.521+i*.092,1.536,-13.069),Vector3(.088,.056,.374),WHITE)
		if i%7 not in [2,6]:
			_d.box(Vector3(3.566+i*.092,1.583,-13.121),Vector3(.051,.064,.241),INK)
