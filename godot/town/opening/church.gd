# Street-facing bell wall and a walkable nave. The middle side bays
# look out into town. Stained glass frames both ends of the aisle.
extends RefCounted

const WHITE := Color("ffdeac")
const PLASTER := Color("ffdeb7")
const WALL := Color("f1bf88")
const TRIM := Color("c7906e")
const TILE := Color("a3412b")
const FOREST := Color("255752")
const ROOF := Color("9a503b")
const INK := Color("322638")
const OAK := Color("965043")
const DARK := Color("572935")
const MAPLE := Color("d1865e")
const BRASS := Color("efb44c")
const LILAC := Color("cf93d3")
const RUG := Color("aa3455")
const LEAD := Color("54243e")
const JEWELS := [Color("f24674ce"),Color("ffab53ce"),Color("ac58bada"),Color("ee4250ce"),Color("f385b6ce")]
const MADE := {"DARK": "wood"}   # stained like the trusses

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
				_window(x,1.121,.92,4.419,true)
			_entrance()
		elif i == 2:
			for j in range(-2,3):
				_window(j*2.083,1.354,.899,5.112-.41*absf(j),true)
		else:
			for j in range(-2,3):
				_window(j*2.842,.914,.946,4.376,abs(j) == 2)
			_side(span)
		_wall(span,height,i == 0)
		if i%2 == 0:
			_gable(i == 0)
	_frame(front)
	_roof()
	_steeple()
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
	if not entry:
		_box(0,6.184,.036,span,.238,.189,WHITE)
		_box(0,6.351,.04,span+.041,.102,.237,TILE)
	for s: int in [-1,1]:
		_box(s*(span*.5-.155),3.282,.024,.299,5.788,.179,WHITE)
		if entry:
			_bricks(s*2.35,.636)
			_bricks(s*5.722,3.46)
		# Low panelling wraps below the sills and stops at the door jambs.
		var width := (span-.36)*.5 - (1.52 if entry else 0.)
		var x := s * (width*.5 + (1.52 if entry else 0.))
		_box(x,.438,-.187,width,.734,.054,OAK)
		_box(x,.803,-.209,width,.067,.081,DARK)
		_box(x,.732,-.222,width,.023,.031,MAPLE)
		_box(x,.15,-.213,width,.133,.062,DARK)
		for j in int(width/.78):
			_box(x+s*(j*.78-width*.5+.33),.453,-.22,.052,.533,.046,MAPLE)


func _bricks(x: float, y: float) -> void:
	for row in 3:
		for col in 2 + row % 2:
			var p := Vector3(x + (col - .5 - .5 * (row % 2)) * .258, y + row*.106, .006)
			_d.panel(p.x, p.y, p.z, .255, .102, OAK)
			_d.panel(p.x, p.y, p.z+.002, .232, .085, TRIM if col == 1 else Color("d68d5f"))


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
		_box(x+s*(r+.124),mid,.056,.047,h,.044,LEAD)
		_box(x+s*(r+.051),mid,-.192,.11,h,.081,OAK)
	_box(x,sill-.046,-.188,2*r+.21,.094,.232,MAPLE)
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
		_strip(_arch(x,y,.059,r+.117,i),_arch(x,y,.059,r+.117,i+1),.047,LEAD)
		var tint: Color = JEWELS[((i>>1)+2)%5]
		_lights.facet(_b.frame,Vector3(x,y,-.077),a+Vector3.FORWARD*.077,b+Vector3.FORWARD*.077,tint)
		if i%2 == 0:
			_lead(Vector3(x,y,-.077),a+Vector3.FORWARD*.077)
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
	# A cantilevered porch. The two posts stand outside the door swings.
	_box(0,3.94,1.036,4.133,.174,2.314,DARK)
	_box(0,4.043,1.036,4.353,.154,2.494,TILE)
	_box(0,4.111,1.036,4.443,.052,2.568,Color("e56b3a"))
	_box(0,3.948,2.2,3.941,.044,.035,BRASS)
	for s: int in [-1,1]:
		var x := s * 1.804
		_box(x,1.933,1.782,.233,3.865,.256,WHITE)
		_box(x,.38,1.782,.353,.76,.39,TRIM)
		_box(x,.773,1.782,.389,.111,.428,TILE)
		_box(x,3.78,1.782,.338,.181,.369,TRIM)
		_box(x,2.26,1.917,.061,2.856,.022,TRIM)
	for i in 9:
		_d.box(Vector3((i-4)*.445,3.817,1.051),Vector3(.094,.079,2.124),OAK)
	_box(0,3.7,1.23,.468,.202,.46,WHITE)
	_box(0,3.596,1.23,.52,.057,.514,BRASS)
	_box(0,3.551,1.23,.36,.08,.349,Color("fff7c6"))
	for i in 4:
		var turn := Basis(Vector3.UP, i*PI*.5)
		var a := Vector3(0,3.512,1.23)+turn*Vector3(-.18,0,.182)
		var c := a+turn.x*.36
		_lights.highlight(_b.frame,a,c,c+Vector3.UP*.065,a+Vector3.UP*.065,Color("ffe99b"))


func _side(span: float) -> void:
	for i in range(-2,4):
		var x := clampf((i-.5)*2.842,-span*.5+.233,span*.5-.233)
		_box(x,2.866,.052,.312,4.863,.263,TRIM)
		_box(x,5.341,.073,.397,.151,.33,WHITE)
		_box(x,.842,.081,.445,.736,.345,WHITE)
	for i in 17:
		_d.box(Vector3((i-8)*.86,6.034,.1),Vector3(.115,.155,.291),TRIM)


func _gable(bell_wall: bool) -> void:
	var a := Vector3(-6.5,6.4,0)
	var b := Vector3(6.5,6.4,0)
	var c := Vector3(0,9.843,0)
	var back := Vector3.FORWARD*.169
	_b.face(a+back,c+back,b+back,PLASTER)
	if bell_wall:
		return
	_b.face(a,b,c,WHITE)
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
		_box(s*6.731,6.263,-7.5,.172,.211,15.634,TILE)
	_box(0,9.892,-7.5,.247,.139,15.689,TILE)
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
	# A high wedge facing the street, with a much narrower return above
	# the roof. The rear stops at the two pitches of the nave ceiling.
	var a := Vector3(-6.51, 6.387, .348)
	var b := Vector3(6.51, 6.387, .348)
	var crown := Vector3(.38, 15.74, .348)
	var right := Vector3(2.527, 14.293, .348)
	var knee := Vector3(right.x, 8.692, .348)
	var back := Vector3.FORWARD * 2.967
	var peak := Vector3(0, 9.904, .348)
	var apron := Vector3(0, 6.387, .348)
	_b.face(a, apron, crown, WALL)
	_b.face(apron, knee, right, WALL, crown)
	_b.face(apron, b, knee, WALL)
	_b.face(a+back,crown+back,peak+back,TRIM)
	_b.face(peak+back,crown+back,right+back,TRIM,knee+back)
	_b.face(a,crown,crown+back,WHITE,a+back)
	_b.face(crown,right,right+back,TILE,crown+back)
	_b.face(right,knee,knee+back,TRIM,right+back)
	_b.face(knee,b,b+Vector3.FORWARD*.35,TILE,knee+Vector3.FORWARD*.35)
	var lip := Vector3.BACK*.013
	_strip(a+lip,crown+lip,.092,DARK)
	_strip(knee+lip,b+lip,.109,TILE)
	_box(0,6.325,.145,13.24,.186,.502,TILE)
	_box(0,6.191,.104,13.11,.116,.351,DARK)
	_box(0,6.395,.381,13.315,.057,.071,Color("e76e41"))
	# Vertical bronze fins step down with the shorter edge.
	for i in 5:
		var x := .595 + i * .426
		var top := 15.74 - (x - .38) * .674 - .155
		var bottom := 9.172 - i * .052
		_box(x, (top+bottom)*.5, .373, .423, top-bottom, .079, Color("856442"))
		_box(x-.193, (top+bottom)*.5, .441, .04, top-bottom, .103, DARK)
		_box(x-.144, (top+bottom)*.5, .444, .052, top-bottom, .119, Color("c69858"))
	# Bring the rose forward of the bell wall. Keep the roof trim below its rim.
	_box(0,5.192,.071,3.568,2.36,.146,WALL)
	var front: Transform3D = _b.frame
	_frame(front.translated_local(Vector3(0, 1.484, .231)))
	_rose()
	_frame(front)


func _rose() -> void:
	var c := Vector3(0,6.367,.191)
	for i in 16:
		var a := Vector3(cos(TAU*i/16),sin(TAU*i/16),0)
		var b := Vector3(cos(TAU*(i+1)/16),sin(TAU*(i+1)/16),0)
		_b.face(c+a*1.092,c+a*1.092+Vector3.FORWARD*.052,c+b*1.092+Vector3.FORWARD*.052,FOREST,c+b*1.092)
		_b.face(c+a*.959,c+a*1.092,c+b*1.092,DARK,c+b*.959)
		_b.face(c,c+a*.96,c+b*.96,JEWELS[i%5])
		_strip(c+Vector3.BACK*.017,c+a+Vector3.BACK*.017,.041,LEAD)
	_box(0,6.369,.248,.127,1.265,.069,WHITE)
	_box(0,6.56,.246,.804,.132,.084,WHITE)


func _nave() -> void:
	_box(0,.021,-7.51,12.821,.112,14.796,MAPLE)
	_box(0,.084,-5.909,2.118,.018,11.539,RUG)
	for s: int in [-1,1]:
		_box(s*.982,.095,-5.822,.031,.008,11.297,BRASS)
		_box(s*.93,.095,-5.822,.012,.008,11.297,WHITE)
		for i in 17:
			_d.box(Vector3(s*(1.14+i*.305),.078,-5.55),Vector3(.009,.002,11.03),OAK)
		for i in 7:
			_pew(s*3.336,-2.251-i*1.264)
	_box(0,.17,-13.022,12.594,.213,3.741,OAK)
	_box(0,.321,-13.352,12.628,.133,2.997,MAPLE)
	_box(0,.255,-11.15,12.59,.04,.038,MAPLE)
	_box(0,.367,-11.852,12.62,.04,.038,BRASS)
	_box(0,.396,-13.426,5.58,.024,2.667,RUG)
	for s: int in [-1,1]:
		_box(s*2.682,.41,-13.426,.044,.006,2.667,BRASS)
		_box(0,.41,-13.426+s*1.24,5.36,.006,.043,BRASS)
	# The chancel cross stands clear of the leaded lights.
	_box(0,2.68,-14.483,.208,4.54,.172,DARK)
	_box(0,3.823,-14.482,2.066,.211,.177,DARK)
	_box(0,2.69,-14.387,.088,4.414,.034,BRASS)
	_box(0,3.823,-14.382,1.972,.093,.039,BRASS)
	_box(0,.506,-14.48,.58,.196,.393,OAK)
	_box(0,.548,-12.678,1.368,.283,.974,DARK)
	_box(0,1.064,-12.678,1.054,.969,.653,OAK)
	_box(0,1.585,-12.678,1.627,.144,.921,DARK)
	_box(0,1.087,-12.339,.721,.827,.055,FOREST)
	_box(0,1.12,-12.299,.05,.531,.032,BRASS)
	_box(0,1.213,-12.296,.32,.064,.047,BRASS)
	_box(0,.722,-12.302,.721,.047,.028,BRASS)
	_box(0,1.591,-12.211,1.577,.029,.017,MAPLE)
	_box(0,1.673,-12.682,1.032,.032,.665,RUG)
	for s: int in [-1,1]:
		_box(s*.253,1.718,-12.68,.476,.062,.621,Color("fff3d6"))
		_box(s*.473,1.083,-12.331,.079,.786,.102,MAPLE)
		for i in 14:
			var w := .287 if i%4 == 3 else .384
			_d.box(Vector3(s*(.049+w*.5),1.75,-12.443-i*.034),Vector3(w,.002,.008),TRIM)
		_flowers(s*1.821)
	_box(.095,1.754,-12.653,.024,.003,.701,RUG)
	_box(.095,1.715,-12.302,.024,.082,.005,RUG)
	_choir()
	_organ()


func _pew(x: float,z: float) -> void:
	_box(x,.529,z,4.232,.116,.568,MAPLE)
	_box(x,.603,z-.016,3.942,.047,.458,Color("b53b45"))
	_box(x,.779,z+.297,4.119,.827,.117,OAK)
	_box(x,1.191,z+.297,4.173,.073,.167,DARK)
	_box(x,1.153,z+.382,4.162,.024,.023,MAPLE)
	_box(x,.807,z+.398,3.78,.192,.126,DARK)
	_box(x,.861,z+.463,3.805,.043,.022,MAPLE)
	for s: int in [-1,1]:
		_box(x+s*2.064,.534,z,.16,.926,.829,OAK)
		_box(x+s*2.064,.992,z,.188,.091,.871,DARK)
		_box(x+s*2.064,.168,z,.212,.158,.876,DARK)
		var edge := x+s*2.151
		_box(edge,.601,z,.033,.622,.669,MAPLE)
		_box(edge+s*.016,.601,z,.033,.539,.582,OAK)
		_box(edge+s*.037,.637,z,.015,.317,.038,BRASS)
		_box(edge+s*.037,.705,z,.015,.041,.213,BRASS)
	for i in 4:
		var cx := x+(i-1.5)*.861+.038*sin(i+z)
		var cover: Color = [RUG,FOREST,LILAC,DARK][(i+int(absf(z)))%4]
		_d.box(Vector3(cx,.944,z+.391),Vector3(.233,.312,.053),cover)
		_d.box(Vector3(cx+.009,1.101,z+.391),Vector3(.207,.005,.037),WHITE)
		_d.box(Vector3(cx,.987,z+.419),Vector3(.019,.114,.005),BRASS)
		_d.box(Vector3(cx,1.01,z+.419),Vector3(.084,.018,.005),BRASS)


func _choir() -> void:
	# A processional banner and a pair of chairs balance the organ.
	var x := -4.47
	var z := -14.194
	_box(x,.452,z,.652,.129,.53,DARK)
	_box(x,2.376,z,.064,3.847,.064,BRASS)
	_box(x,4.263,z,1.872,.061,.064,BRASS)
	_box(x,3.189,z+.051,1.377,2.147,.035,FOREST)
	for side: int in [-1,1]:
		_box(x+.631*side,3.238,z+.074,.022,2.021,.016,BRASS)
		var chair := x+.56*side
		for foot: int in [-1,1]:
			_box(chair+foot*.353,.699,-13.009,.088,.612,.086,DARK)
			_box(chair+foot*.353,1.096,-13.703,.082,1.416,.092,DARK)
		_box(chair,1.417,-13.703,.654,.65,.071,OAK)
		_box(chair,1.799,-13.703,.847,.114,.135,MAPLE)
		_box(chair,.958,-13.354,.83,.104,.797,OAK)
		_box(chair,1.055,-13.331,.779,.107,.678,RUG)
	for i in 15:
		_d.box(Vector3(x+(i-7)*.091,2.085,z+.055),Vector3(.068,.102,.021),BRASS)
	var c := Vector3(x,3.238,z+.079)
	for i in 24:
		var a := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/24)
		var b := Vector3.RIGHT.rotated(Vector3.BACK,TAU*(i+1)/24)
		_b.face(c+a*.466,c+b*.466,c+b*.439,BRASS,c+a*.439)
	_box(x,3.231,z+.09,.083,1.341,.022,WHITE)
	_box(x,3.391,z+.093,.773,.092,.023,WHITE)


func _flowers(x: float) -> void:
	var foot := Vector3(x,.411,-12.971)
	_box(x,.457,foot.z,.428,.092,.416,DARK)
	_tube(foot+Vector3.UP*.084,.308,.198,.136,TRIM)
	_tube(foot+Vector3.UP*.381,.239,.136,.227,BRASS)
	for i in 9:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.401)
		var head := foot + dir*(.144+.037*(i%5)) + Vector3.UP*(.808+.178*cos(i*2.18))
		var stem := foot+Vector3.UP*.554
		var normal := dir.cross(Vector3.UP)*.124
		var leaf := (stem+head)*.5+dir*.164
		_d.face(stem, leaf+normal, head, FOREST, leaf-normal)
		_d.face(stem, leaf-normal, head, Color("468155"), leaf+normal)
		var color: Color = [Color("f15b7b"),Color("fff3d4"),Color("ffac45")][i%3]
		_tube(head,.077,.041,.106,color)
		_tube(head+Vector3.UP*.07,.081,.109,.059,color.lightened(.15))
		_tube(head+Vector3.UP*.149,.018,.037,.024,BRASS)


func _tube(at: Vector3,h: float,low: float,high: float,tint: Color) -> void:
	var top := at+Vector3.UP*h
	for i in 10:
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/10)
		var b := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+1)/10)
		_d.face(at+a*low,at+b*low,top+b*high,tint,top+a*high)
		_d.face(top,top+a*high,top+b*high,tint)


func _organ() -> void:
	_box(4.577,.954,-13.87,2.634,1.158,.672,DARK)
	_box(4.577,.896,-12.429,1.566,.13,.452,OAK)
	_box(4.577,.979,-12.429,1.519,.074,.413,RUG)
	for s: int in [-1,1]:
		_box(4.577+s*1.207,2.124,-13.797,.205,3.407,.615,OAK)
		_box(4.577+s*1.207,3.846,-13.797,.29,.104,.689,BRASS)
		_box(4.577+s*.661,.627,-12.429,.127,.476,.398,DARK)
		_box(4.577+s*1.207,2.549,-13.484,.083,1.852,.043,MAPLE)
		# Two small towers of open flues stand in front of the display pipes.
		_box(4.577+s*.953,1.499,-13.503,.388,.091,.25,OAK)
		_box(4.577+s*.953,1.551,-13.503,.406,.021,.267,BRASS)
		for j in 5:
			var cx := 4.577+s*(.82+j*.069)
			var top := 2.654-j*.098
			_tube(Vector3(cx,1.555,-13.477),.155,.01,.031,Color("adc3d1"))
			_tube(Vector3(cx,1.71,-13.477),top-1.71,.031,.031,Color("dbe1e5"))
			_box(cx,1.74,-13.447,.04,.038,.008,INK)
			_box(cx,1.767,-13.445,.045,.012,.009,BRASS)
			_tube(Vector3(cx,top,-13.477),.014,.034,.034,BRASS)
	for i in 13:
		var x := 4.577+(i-6)*.166
		var h := 1.226+.212*absf(i-6)
		_tube(Vector3(x,1.49,-13.69),h,.078,.075,Color("b7b7ca"))
		_tube(Vector3(x,1.475+h,-13.69),.054,.081,.081,BRASS)
		_box(x,1.686,-13.611,.099,.108,.022,INK)
		_box(x,1.772,-13.607,.122,.046,.018,BRASS)
