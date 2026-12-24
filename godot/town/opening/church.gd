# Street-facing bell wall and a walkable nave. The middle side bays
# look out into town. Stained glass frames both ends of the aisle.
extends RefCounted

const Solids := preload("res://town/exteriors/solids.gd")
const Fittings := preload("res://town/exteriors/fittings.gd")
const Stone := preload("res://town/fronts/manor.gd")
const Cut := preload("res://town/fronts/tavern.gd")
const Growth := preload("res://town/flora/growth.gd")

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
const RED := Color("b53b45")
const PAPER := Color("fff3d6")
const LEAF := Color("468155")
const PINK := Color("f15b7b")
const LILY := Color("fff3d4")
const GOLD := Color("ffac45")
const JEWELS := [Color("f24674ce"),Color("ffab53ce"),Color("ac58bada"),Color("ee4250ce"),Color("f385b6ce")]
# Walls, plaster, stained glass, lead and lamps stay plain.
const MADE := {
	OAK: "oak", DARK: "oak", MAPLE: "maple", BRASS: "brass", FOREST: "painted_wood", RUG: "velvet",
	RED: "velvet", PAPER: "paper",
	Color("adc3d1"): "steel/y", Color("dbe1e5"): "steel/y", Color("b7b7ca"): "steel/y"
}
# The gold and white lines on a rug are woven in.
const MADE_FLOOR := {MAPLE: "floorboards", RUG: "carpet", BRASS: "carpet", WHITE: "carpet"}
# The altar cloth and the banner. Their gold is thread.
const MADE_CLOTH := {FOREST: "linen", BRASS: "linen", WHITE: "linen"}
const MADE_BOOKS := {RUG: "leather", FOREST: "leather", LILAC: "leather", DARK: "leather", WHITE: "paper", BRASS: "brass"}
const MADE_BRICKS := {OAK: "brick", TRIM: "brick", Color("d68d5f"): "brick"}
const MADE_VASE := {DARK: "oak", TRIM: "clay", BRASS: "brass", LEAF: "leaf", PINK: "leaf", LILY: "leaf", GOLD: "leaf"}

# Sections for Stone.mould() and _band(): (to the left of the path, out), counterclockwise.
const BEAD := [Vector2(-.017,-.002),Vector2(.017,-.002),Vector2(.017,.008),Vector2(.012,.0155),Vector2(.004,.018),Vector2(-.006,.0155),
		Vector2(-.014,.008),Vector2(-.017,.002)]
const CAP := [Vector2(.012,-.086),Vector2(.012,.086),Vector2(.005,.092),Vector2(-.018,.092),Vector2(-.030,.085),Vector2(-.036,.070),
		Vector2(-.036,-.070),Vector2(-.030,-.085),Vector2(-.018,-.092),Vector2(.005,-.092)]
# Sections for moulding(): (z, y), clockwise.
const NOSE := [Vector2(-.05,.002),Vector2(.006,.002),Vector2(.015,-.002),Vector2(.020,-.012),Vector2(.015,-.022),Vector2(.006,-.026),
		Vector2(-.05,-.026)]
const SEAT := [Vector2(.25,.587),Vector2(.25,.545),Vector2(-.262,.545),Vector2(-.278,.550),Vector2(-.286,.560),Vector2(-.286,.572),
		Vector2(-.278,.582),Vector2(-.262,.587)]
const RAIL := [Vector2(.2135,1.163),Vector2(.2135,1.205),Vector2(.221,1.219),Vector2(.238,1.2262),Vector2(.297,1.228),
		Vector2(.356,1.2262),Vector2(.373,1.219),Vector2(.3805,1.205),Vector2(.3805,1.163),Vector2(.374,1.1545),Vector2(.220,1.1545)]
const RAIL_BEAD := [Vector2(.244,1.132),Vector2(.226,1.132),Vector2(.219,1.139),Vector2(.219,1.150),Vector2(.226,1.158),Vector2(.244,1.158)]
const RAIL_BEAD_BACK := [Vector2(.350,1.158),Vector2(.368,1.158),Vector2(.375,1.150),Vector2(.375,1.139),Vector2(.368,1.132),Vector2(.350,1.132)]
const RACK := [Vector2(.350,.790),Vector2(.444,.790),Vector2(.444,.874),Vector2(.449,.880),Vector2(.458,.880),Vector2(.463,.874),
		Vector2(.463,.742),Vector2(.452,.727),Vector2(.432,.722),Vector2(.350,.722)]
const RACK_LIP := [Vector2(.460,.874),Vector2(.471,.874),Vector2(.476,.868),Vector2(.476,.852),Vector2(.471,.846),Vector2(.460,.846)]
# Seen from its foot: the fore-edge is at -x and the spine at +x.
const COVER := [Vector2(-.1165,.0265),Vector2(-.1165,.0225),Vector2(.100,.0225),Vector2(.1095,.012),Vector2(.1095,-.012),
		Vector2(.100,-.0225),Vector2(-.1165,-.0225),Vector2(-.1165,-.0265),Vector2(.102,-.0265),Vector2(.112,-.017),
		Vector2(.1165,0),Vector2(.112,.017),Vector2(.102,.0265)]
# Where the curve of an open page has its corners, from the edge to the spine.
const PAGE := [.491,.42,.34,.26,.19,.13,.10,.07,.045,.022,.001]
# Flowers for _bloom().
const ROSE := [Vector4(0,-.10,0,0),Vector4(1,.34,.26,0),Vector4(.60,.22,.12,0),Vector4(.70,.66,.26,2),Vector4(.36,.52,.12,2),
		Vector4(.42,.84,.26,4),Vector4(0,.62,0,0)]
const DAISY := [Vector4(0,-.10,0,0),Vector4(1,.14,.42,0),Vector4(.30,.12,.05,0),Vector4(0,.08,0,0)]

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
	# The whole block shares these two batches. Hand them back as they came.
	var shell_made: Dictionary = shell.made
	var detail_made: Dictionary = detail.made
	_made(MADE)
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
	_made({})      # nobody comes close to the steeple
	_steeple()
	_made(MADE)
	_nave()
	_b.frame = front
	_d.frame = previous
	shell.made = shell_made
	detail.made = detail_made


func _frame(f: Transform3D) -> void:
	_b.frame = f
	_d.frame = f


func _made(table: Dictionary) -> void:
	_b.made = table
	_d.made = table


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
	_made(MADE_BRICKS)
	for row in 3:
		for col in 2 + row % 2:
			var p := Vector3(x + (col - .5 - .5 * (row % 2)) * .258, y + row*.106, .006)
			_d.panel(p.x, p.y, p.z, .255, .102, OAK)
			_d.panel(p.x, p.y, p.z+.002, .232, .085, TRIM if col == 1 else Color("d68d5f"))
	_made(MADE)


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
	# Its roof ends inside the wall. The plaster of the nave is at z -.169.
	_box(0,4.043,1.0915,4.353,.154,2.383,TILE)
	_box(0,4.111,1.105,4.443,.052,2.43,Color("e56b3a"))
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


# --- shapes -----------------------------------------------------------------------------------------

# A prop on the workbench. It is stamped where it stands.
func _work(table: Dictionary = MADE) -> Fittings:
	var s := Fittings.new()
	s.made = table
	s.edge = .006
	return s


# A Latin cross. `at` is where the bar meets the post, `half` is half the width of the post and of the bar.
static func _cross(at: Vector2, up: float, down: float, arm: float, half: Vector2) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for p: Vector2 in [Vector2(-half.x,-down),Vector2(half.x,-down),Vector2(half.x,-half.y),Vector2(arm,-half.y),
			Vector2(arm,half.y),Vector2(half.x,half.y),Vector2(half.x,up),Vector2(-half.x,up),
			Vector2(-half.x,half.y),Vector2(-arm,half.y),Vector2(-arm,-half.y),Vector2(-half.x,-half.y)]:
		outline.push_back(at+p)
	return outline


# Raise it to a bevelled front. The first layer is its colour.
static func _relief(s: Fittings, outline: PackedVector2Array, layers: Array) -> void:
	Cut.fill(s,Cut.rise(s,outline,layers,false),layers[-1].y,layers[0])


static func _arched(half: float, low: float, spring: float) -> PackedVector2Array:
	var outline := PackedVector2Array([Vector2(half,low)])
	for i in 17:
		outline.push_back(Vector2(0,spring)+Vector2.from_angle(PI*i/16)*half)
	outline.push_back(Vector2(-half,low))
	return outline


# A field under a round arch, with a bead round it. All the joinery in here has it.
static func _field(s: Fittings, half: float, low: float, spring: float, z: float) -> void:
	var path := PackedVector3Array()
	for p in _arched(half,low,spring):
		path.push_back(Vector3(p.x,p.y,z))
	path.push_back(path[0])
	Stone.mould(s,path,Vector3.BACK,PackedVector2Array(BEAD),MAPLE)
	Cut.rise(s,_arched(half-.040,low+.040,spring),[OAK,Vector2(0,z-.002),Vector2(0,z+.004),Vector2(.014,z+.012)],true,Vector3.UP)


# A moulding round something square. The section is (inwards, up).
static func _band(s: Fittings, at: Vector3, half: Vector2, section: Array, tint: Color) -> void:
	var path := PackedVector3Array()
	for p: Vector2 in [Vector2(-1,1),Vector2(1,1),Vector2(1,-1),Vector2(-1,-1),Vector2(-1,1)]:
		path.push_back(at+Vector3(p.x*half.x,0,p.y*half.y))
	Stone.mould(s,path,Vector3.UP,PackedVector2Array(section),tint)


# A pad with piping round it. `at` is the middle of its underside.
static func _cushion(s: Fittings, at: Vector3, size: Vector3, tint: Color, steps := 3) -> void:
	var h := size.y
	var r := minf(.10,1.1*h)
	var base := s.frame
	s.frame = base*Transform3D(Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP),at)
	Cut.rise(s,Solids.plate(Vector2(size.x,size.z),r,steps),[tint,Vector2(.28*h,0),Vector2(.06*h,.14*h),
			Vector2(0,.30*h),Vector2(0,.42*h),tint.darkened(.2),Vector2(-.08*h,.48*h),Vector2(-.08*h,.57*h),Vector2(.02*h,.63*h),
			tint,Vector2(.10*h,.78*h),Vector2(.33*h,.90*h),Vector2(.62*r,.97*h),Vector2(.95*r,h)])
	s.frame = base


# How far a hanging cloth stands out: flat behind its cross, with a little life at the sides and the hem.
static func _curl(across: float, down: float) -> float:
	return down*(.030*pow(absf(across),5.0)+.006*cos(across*7.0))


# A cloth that hangs from `at`, with a cord and a fringe at its hem.
static func _cloth(s: Fittings, at: Vector3, half: float, drop: float) -> void:
	var rings: Array[PackedVector3Array] = []
	for j in 7:
		var ring := PackedVector3Array()
		for face: float in [1.0,-1.0]:
			for i in 25:
				var u := (i-12)/12.0*face
				ring.push_back(at+Vector3(u*half,(j/6.0-1.0)*drop,_curl(u,1.0-j/6.0)+face*.003))
		rings.push_back(ring)
	var tints := PackedColorArray()
	tints.resize(7)
	tints.fill(FOREST)
	s.skin(rings,tints,Vector3.UP)
	var cord := PackedVector3Array()
	for i in 13:
		cord.push_back(at+Vector3((i-6)/6.0*half,.012-drop,_curl((i-6)/6.0,1.0)+.003))
	s.pipe(cord,.0085,.0085,BRASS,8)
	# Every second thread hangs back, so the fringe is one pleated ribbon.
	var threads := roundi(half/.011)
	rings = []
	for stop: Vector2 in [Vector2(.070,1.25),Vector2(.035,1.1),Vector2(-.018,1)]:
		var ring := PackedVector3Array()
		for i in threads+1:
			var u := 2.0*i/threads-1.0
			ring.push_back(at+Vector3(u*half,-drop-stop.x-.006*(i%2),_curl(u,1.0)+(.0055-.006*(i%2))*stop.y))
		for u: float in [1.0,-1.0]:
			ring.push_back(at+Vector3(u*half,-drop-stop.x,_curl(u,1.0)-.004))
		rings.push_back(ring)
	var first := s._points.size()
	s.skin(rings,PackedColorArray([BRASS,BRASS,BRASS]),Vector3.UP)
	for i in range(first,s._points.size()):
		if (i-first)%(threads+3)%2:
			s._colors[i] = BRASS.darkened(.38)


# --- inside -----------------------------------------------------------------------------------------

func _nave() -> void:
	_made(MADE_FLOOR)
	_box(0,.021,-7.51,12.821,.112,14.796,MAPLE)
	_box(0,.084,-5.909,2.118,.018,11.539,RUG)
	for s: int in [-1,1]:
		_box(s*.982,.095,-5.822,.031,.008,11.297,BRASS)
		_box(s*.93,.095,-5.822,.012,.008,11.297,WHITE)
		for i in 17:
			_d.box(Vector3(s*(1.14+i*.305),.078,-5.55),Vector3(.009,.002,11.03),OAK)
	_box(0,.396,-13.426,5.58,.024,2.667,RUG)
	var woven := _work(MADE_FLOOR)
	_band(woven,Vector3(0,.408,-13.426),Vector2(2.682,1.24),[Vector2(.022,-.002),Vector2(.022,.005),Vector2(-.022,.005),Vector2(-.022,-.002)],BRASS)
	woven.stamp(_b)
	_made(MADE)
	_box(0,.17,-13.022,12.594,.213,3.741,OAK)
	_box(0,.321,-13.352,12.628,.133,2.997,MAPLE)
	var nose := _work()
	nose.moulding(Vector3(-6.29,.2765,-11.1515),12.58,NOSE,MAPLE,1)
	nose.moulding(Vector3(-6.29,.3875,-11.8535),12.58,NOSE,BRASS,1)
	nose.stamp(_b)
	_pews()
	_altar()
	_vases()
	_choir()
	_organ()


# Two rows of seven, with four books in the rack of each.
func _pews() -> void:
	var pew := _pew()
	var books := [RUG,FOREST,LILAC,DARK].map(_hymnal)
	for i in 7:
		var z := -2.251-i*1.264
		for s: int in [-1,1]:
			pew.stamp(_b,Transform3D(Basis.IDENTITY,Vector3(s*3.336,0,z)))
			for j in 4:
				var cx := s*3.336+(j-1.5)*.861+.038*sin(j+z)
				var lean := Basis(Vector3.BACK,.045*sin(3.1*j+2.0*z))*Basis(Vector3.RIGHT,-.026)
				books[(j+int(absf(z)))%4].stamp(_d,Transform3D(lean,Vector3(cx,.791,z+.391)))


func _pew() -> Fittings:
	var s := _work()
	# The end boards, seen from the aisle: the arm in front sweeps up to the back.
	var line := Solids.bend([Vector3(.388,.10,0),Vector3(.388,1.0,0),Vector3(-.02,1.0,0),Vector3(-.20,1.19,0),
			Vector3(-.388,1.19,0),Vector3(-.388,.10,0)],[.085,.12,.12,.085],.3)
	for side: float in [-1.0,1.0]:
		s.frame = Transform3D(Basis(Vector3.FORWARD*side,Vector3.UP,Vector3.RIGHT*side),Vector3(side*2.064,0,0))
		var outline := PackedVector2Array()
		for p in line:
			outline.push_back(Vector2(p.x*side,p.y))
		if side < 0:
			outline.reverse()
		Cut.rise(s,outline,[OAK,Vector2(.008,-.06),Vector2(0,-.052),Vector2(0,.052),Vector2(.008,.06)],true,Vector3.UP)
		var cap := PackedVector3Array()
		for p in outline:
			cap.push_back(Vector3(p.x,maxf(p.y,.80 if p.x*side > 0 else .98),0))
		Stone.mould(s,cap,Vector3.BACK,PackedVector2Array(CAP),DARK)
		s.post(Vector3(0,.077,0),[DARK,Vector3(.106,0,.010),Vector3(.106,.104,.010),Vector3(.100,.118,.010),Vector3(.090,.124,.010),
				Vector3(.086,.140,.010),Vector3(.076,.158,.008),Vector3(.0598,.174,.004)],.328)
		_field(s,.262,.30,.62,.060)
		_relief(s,_cross(Vector2(0,.705),.0905,.2265,.1065,Vector2(.020,.0205)),[BRASS,Vector2(0,.068),Vector2(0,.077),Vector2(.006,.082)])
	s.frame = Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,.2385))
	for i in 4:
		var x := (i-1.5)*.985
		Cut.rise(s,PackedVector2Array([Vector2(x-.455,.685),Vector2(x+.455,.685),Vector2(x+.455,1.095),Vector2(x-.455,1.095)]),
				[OAK,Vector2(0,-.002),Vector2(0,.004),Vector2(.020,.013)])
	s.frame = Transform3D.IDENTITY
	s.box(Vector3(0,.77,.297),Vector3(4.01,.81,.117),OAK)
	for part: Array in [[MAPLE,SEAT],[DARK,RAIL],[MAPLE,RAIL_BEAD],[MAPLE,RAIL_BEAD_BACK]]:
		s.moulding(Vector3(-1.985,0,0),3.97,part[1],part[0],1)
	s.box(Vector3(0,.504,-.222),Vector3(4.01,.086,.030),OAK)
	for x: float in [-.68,.68]:
		s.box(Vector3(x,.31,.02),Vector3(.058,.47,.44),DARK)
	for i in 4:
		_cushion(s,Vector3((i-1.5)*.985,.583,-.016),Vector3(.980,.0435,.458),RED,2)
	# The rack is a trough: a hymn book stands in it.
	s.moulding(Vector3(-1.885,0,0),3.77,RACK,DARK,1)
	s.moulding(Vector3(-1.885,0,0),3.77,RACK_LIP,MAPLE,1)
	for x: float in [-1.888,1.888]:
		s.box(Vector3(x,.802,.405),Vector3(.024,.176,.122),DARK)
	return s


# Cloth boards round a block of paper. It stands at its foot and shows its front.
func _hymnal(cover: Color) -> Fittings:
	var s := _work(MADE_BOOKS)
	s.edge = 0.0
	Cut.run(s,Vector3.ZERO,Vector3.UP*.312,COVER,cover,.0015)
	s.box(Vector3(.003,.156,0),Vector3(.213,.302,.0445),WHITE)
	_relief(s,_cross(Vector2(0,.222),.034,.080,.042,Vector2(.0095,.009)),[BRASS,Vector2(0,.0262),Vector2(.002,.0288)])
	return s


# The chancel cross stands clear of the leaded lights. The pulpit is in front of it.
func _altar() -> void:
	var s := _work()
	s.frame.origin = Vector3(0,0,-14.483)
	var outline := _cross(Vector2(0,3.823),1.127,3.413,1.033,Vector2(.104,.1055))
	_relief(s,outline,[DARK,Vector2(.014,-.086),Vector2(0,-.072),Vector2(0,.072),Vector2(.014,.086)])
	Cut.fill(s,outline,-.080,DARK,true)
	_relief(s,_cross(Vector2(0,3.823),1.074,3.40,.986,Vector2(.044,.0465)),[BRASS,Vector2(0,.080),Vector2(0,.098),Vector2(.012,.113)])
	s.post(Vector3(0,.4065,.003),[OAK,Vector3(.1965,0,.012),Vector3(.1965,.080,.012),Vector3(.188,.094,.012),Vector3(.166,.100,.012),
			Vector3(.160,.112,.012),Vector3(.160,.170,.012),Vector3(.150,.187,.012),Vector3(.128,.196,.012),Vector3(0,.196,0)],.0935)
	s.frame.origin = Vector3(0,0,-12.678)
	s.post(Vector3(0,.4065,0),[DARK,Vector3(.487,0,.016),Vector3(.487,.148,.016),Vector3(.477,.164,.016),Vector3(.450,.170,.016),
			Vector3(.442,.190,.016),Vector3(.418,.216,.016),Vector3(.394,.226,.016),Vector3(.384,.250,.016),Vector3(.345,.283,.016),
			Vector3(0,.283,0)],.197)
	s.post(Vector3(0,.68,0),[OAK,Vector3(.3265,0,.014),Vector3(.3265,.85,.014)],.2005)
	s.post(Vector3(0,1.500,0),[DARK,Vector3(0,0,0),Vector3(.352,0,.014),Vector3(.374,.008,.014),Vector3(.386,.028,.014),
			Vector3(.424,.050,.014),Vector3(.450,.060,.014),Vector3(.4605,.078,.014),Vector3(.4605,.128,.014),Vector3(.451,.147,.014),
			Vector3(.432,.157,.014),Vector3(0,.157,0)],.353)
	_band(s,Vector3(0,1.603,0),Vector2(.8135,.4605),[Vector2(.012,-.014),Vector2(.012,.014),Vector2(-.004,.012),Vector2(-.010,.006),
			Vector2(-.012,0),Vector2(-.010,-.006),Vector2(-.004,-.012)],MAPLE)
	for x: float in [-.473,.473]:
		for z: float in [-.3265,.3265]:
			s.turn(Vector3(x,.6895,z),Vector3.UP,[MAPLE,Vector2(.058,0),Vector2(.062,.010),Vector2(.062,.022),Vector2(.055,.034),
					Vector2(.046,.040),Vector2(.043,.054),Vector2(.041,.070),Vector2(.037,.690),Vector2(.045,.698),Vector2(.047,.708),
					Vector2(.042,.718),Vector2(.043,.734),Vector2(.055,.764),Vector2(.062,.774),Vector2(.062,.812)],16)
	for pose: Vector3 in [Vector3(PI*.5,0,.527),Vector3(-PI*.5,0,.527),Vector3(PI,-.215,.3265),Vector3(PI,.215,.3265)]:
		s.frame = Transform3D(Basis(Vector3.UP,pose.x),Vector3(0,0,-12.678)).translated_local(Vector3(pose.y,0,0))
		_field(s,.185,.80,1.20,pose.z)
	s.frame = Transform3D(Basis.IDENTITY,Vector3(0,1.657,-12.682))
	_bible(s)
	s.stamp(_b)
	var cloth := _work(MADE_CLOTH)
	_cloth(cloth,Vector3(0,1.512,.340),.3605,.745)
	_relief(cloth,_cross(Vector2(0,1.213),.1725,.3585,.16,Vector2(.026,.031)),[BRASS,Vector2(0,.338),Vector2(0,.352),Vector2(.007,.359)])
	cloth.stamp(_b,Transform3D(Basis.IDENTITY,Vector3(0,0,-12.678)))


# How high a page lies at this distance from the spine.
static func _page(x: float) -> float:
	return .063-(.018*pow((x-.13)/.361,2.0) if x > .13 else .043*pow((.13-x)/.13,3.0))


# An open book on the desk, with a ribbon that hangs out of it.
static func _bible(s: Fittings) -> void:
	s.box(Vector3(0,.005,0),Vector3(.060,.010,.655),RUG)
	for side: float in [-1.0,1.0]:
		s.box(Vector3(side*.266,.007,0),Vector3(.500,.014,.665),RUG)
		var outline := PackedVector2Array([Vector2(side*.001,.012),Vector2(side*.491,.012)])
		for x: float in PAGE:
			outline.push_back(Vector2(side*x,_page(x)))
		if side < 0:
			outline.reverse()
		Cut.rise(s,outline,[PAPER,Vector2(.003,-.3105),Vector2(0,-.3075),Vector2(0,.3075),Vector2(.003,.3105)])
		for i in 14:
			# A short line ends early on both pages: at the edge on the right one, at the spine on the left one.
			var width := .287 if i%4 == 3 else .384
			var from := .064 if side > 0 else .448-width
			for k in 10:
				var ends := []
				for x: float in [PAGE[k+1],PAGE[k]]:
					var u := clampf(x,from,from+width)
					ends.push_back(Vector3(side*u,remap(u,PAGE[k+1],PAGE[k],_page(PAGE[k+1]),_page(PAGE[k]))+.001,.239-i*.034))
				if side < 0:
					ends.reverse()
				if ends[0].x < ends[1].x:
					s.face(ends[0],ends[1],ends[1]+Vector3.FORWARD*.008,TRIM,ends[0]+Vector3.FORWARD*.008)
	var ribbon := Solids.bend([Vector3(.095,_page(.095)+.002,-.3105),Vector3(.095,_page(.095)+.002,.314),Vector3(.098,.004,.338),
			Vector3(.112,.004,.420)],[.018,.018],.4)
	s.sweep(ribbon,[RUG,Vector2(0,0),Vector2(.012,0),Vector2(.012,Solids.length(ribbon)),Vector2(0,Solids.length(ribbon))],6,
			Vector2(1,.12),Vector3.RIGHT)


# A processional banner and a pair of chairs balance the organ.
func _choir() -> void:
	var chair := _chair()
	for side: float in [-.56,.56]:
		chair.stamp(_b,Transform3D(Basis.IDENTITY,Vector3(side-4.47,0,-13.354)))
	var s := _work()
	s.post(Vector3(0,.3875,0),[DARK,Vector3(.265,0,.014),Vector3(.265,.066,.014),Vector3(.257,.082,.014),Vector3(.236,.089,.014),
			Vector3(.228,.104,.014),Vector3(.204,.129,.014),Vector3(0,.129,0)],.061)
	s.turn(Vector3.ZERO,Vector3.UP,[BRASS,Vector2(.085,.512),Vector2(.085,.524),Vector2(.078,.532),Vector2(.050,.538),Vector2(.038,.556),
			Vector2(.027,.572),Vector2(.027,1.860),Vector2(.034,1.868),Vector2(.036,1.884),Vector2(.034,1.900),Vector2(.027,1.908),
			Vector2(.027,4.300),Vector2(.037,4.308),Vector2(.037,4.322),Vector2(.022,4.334),Vector2(.020,4.350),Vector2(.036,4.366),
			Vector2(.046,4.392),Vector2(.046,4.412),Vector2(.034,4.442),Vector2(.014,4.460),Vector2(0,4.464)],18)
	var bar := [BRASS]
	var knob := [Vector2(0,0),Vector2(.022,.006),Vector2(.034,.024),Vector2(.034,.036),Vector2(.022,.054),Vector2(.0175,.062),
			Vector2(.0245,.068),Vector2(.0255,.078)]
	bar.append_array(knob)
	for i in 8:
		bar.append(Vector2(knob[7-i].x,1.89-knob[7-i].y))
	s.turn(Vector3(-.945,4.263,0),Vector3.RIGHT,bar,16)
	s.stamp(_b,Transform3D(Basis.IDENTITY,Vector3(-4.47,0,-14.194)))
	var cloth := _work(MADE_CLOTH)
	cloth.turn(Vector3(-.6885,4.263,0),Vector3.RIGHT,[FOREST,Vector2(.027,0),Vector2(.036,0),Vector2(.036,1.377),Vector2(.027,1.377)],18)
	_cloth(cloth,Vector3(0,4.263,.034),.6885,2.159)
	for side: float in [-1.0,1.0]:
		var line := PackedVector3Array()
		for i in 9:
			line.push_back(Vector3(side*.631,4.249-i*.2525,.037+_curl(.917,i/8.0)))
		cloth.sweep(line,[BRASS,Vector2(.011,0),Vector2(.011,2.02)],6,Vector2(1,.4),Vector3.RIGHT)
	cloth.hoop(Vector3(0,3.238,.041),Vector3.BACK,.4525,.0115,BRASS,48,6)
	_relief(cloth,_cross(Vector2(0,3.391),.5105,.8305,.3865,Vector2(.0415,.046)),[WHITE,Vector2(0,.034),Vector2(0,.049),Vector2(.010,.058)])
	cloth.stamp(_b,Transform3D(Basis.IDENTITY,Vector3(-4.47,0,-14.194)))


func _chair() -> Fittings:
	var s := _work()
	for side: float in [-1.0,1.0]:
		s.post(Vector3(side*.353,.3875,.345),[DARK,Vector3(.030,0,.006),Vector3(.032,.010,.006),Vector3(.043,.40,.008),Vector3(.043,.53,.006)],.001)
		s.post(Vector3(side*.353,.3875,-.349),[DARK,Vector3(.034,0,.006),Vector3(.046,.40,.008),Vector3(.046,1.40,.006)],-.005)
		s.box(Vector3(side*.353,.56,0),Vector3(.036,.055,.66),DARK)
	s.box(Vector3(0,.56,.06),Vector3(.69,.055,.036),DARK)
	s.post(Vector3(0,.906,0),[OAK,Vector3(0,0,0),Vector3(.392,0,.014),Vector3(.3985,.008,.014),Vector3(.3985,.072,.014),
			Vector3(.404,.080,.014),Vector3(.404,.096,.014),Vector3(.396,.104,.014),Vector3(0,.104,0)],.0165)
	_cushion(s,Vector3(0,1.0015,.023),Vector3(.779,.107,.678),RUG)
	s.box(Vector3(0,1.42,-.349),Vector3(.64,.68,.045),OAK)
	_field(s,.232,1.170,1.405,-.3265)
	var crest := PackedVector2Array([Vector2(-.4235,1.742),Vector2(.4235,1.742)])
	for i in 13:
		var a := lerpf(.396,-.396,i/12.0)
		crest.push_back(Vector2(sin(a),cos(a))*1.0975+Vector2(0,.7925))
	Cut.rise(s,crest,[MAPLE,Vector2(.012,-.4165),Vector2(0,-.4045),Vector2(0,-.2935),Vector2(.012,-.2815)])
	return s


# Two brass bowls of flowers on turned stands.
func _vases() -> void:
	var stand := _work(MADE_VASE)
	stand.post(Vector3.ZERO,[DARK,Vector3(.208,0,.012),Vector3(.208,.056,.012),Vector3(.202,.068,.012),Vector3(.190,.073,.012),
			Vector3(.186,.082,.012),Vector3(.176,.092,.012),Vector3(0,.092,0)],.006)
	stand.turn(Vector3.ZERO,Vector3.UP,[TRIM,Vector2(.150,.090),Vector2(.172,.092),Vector2(.186,.102),Vector2(.190,.114),Vector2(.186,.126),
			Vector2(.172,.136),Vector2(.158,.140),Vector2(.152,.152),Vector2(.143,.172),Vector2(.135,.206),Vector2(.131,.250),
			Vector2(.133,.294),Vector2(.141,.330),Vector2(.153,.352),Vector2(.165,.360),Vector2(.169,.372),Vector2(.165,.386),
			Vector2(.150,.394),Vector2(.120,.396)],26)
	stand.turn(Vector3.ZERO,Vector3.UP,[BRASS,Vector2(.128,.392),Vector2(.132,.404),Vector2(.126,.414),Vector2(.114,.420),Vector2(.114,.430),
			Vector2(.140,.446),Vector2(.174,.476),Vector2(.200,.516),Vector2(.213,.556),Vector2(.216,.570),Vector2(.223,.576),
			Vector2(.223,.586),Vector2(.217,.592),Vector2(.221,.608),Vector2(.232,.618),Vector2(.238,.626),Vector2(.236,.635),
			Vector2(.227,.638),Vector2(.216,.632),BRASS.darkened(.35),Vector2(.208,.600),Vector2(0,.580)],28)
	var bunch := _work(MADE_VASE)
	_bouquet(bunch)
	for side: float in [-1.0,1.0]:
		stand.stamp(_b,Transform3D(Basis.IDENTITY,Vector3(side*1.821,.411,-12.971)))
		bunch.stamp(_b,Transform3D(Basis(Vector3.UP,1.4*side),Vector3(side*1.821,.411,-12.971)))


# The planter's round clouds of leaves, and flowers that stand a little out of them.
static func _bouquet(s: Fittings) -> void:
	Growth.prepare()
	var clouds := [[Vector3(0,.665,0),Vector3(.240,.095,.240)],[Vector3(.090,.765,.055),Vector3(.150,.125,.145)],
			[Vector3(-.090,.775,-.045),Vector3(.150,.125,.145)],[Vector3(.005,.855,.005),Vector3(.135,.115,.135)]]
	for k in 4:
		var ball: Array = Growth._balls[Vector2i(2,k)]
		var first := s._points.size()
		s._points.append_array(Transform3D(Basis.from_scale(clouds[k][1]),clouds[k][0])*(ball[0] as PackedVector3Array))
		for normal: Vector3 in ball[1]:
			s._normals.push_back((normal/clouds[k][1]).normalized())
			s._colors.push_back(LEAF)
		for f in range(0,ball[2].size(),3):
			s._indices.append_array([first+ball[2][f],first+ball[2][f+2],first+ball[2][f+1]])
		s._piece(first,Vector3.UP)
		for i in ball[0].size():      # the bumps catch the light, and it comes from above
			var deep := remap(ball[0][i].length(),.93,1.04,.24,-.10)+1.1*(.80-s._points[first+i].y)
			s._colors[first+i] = LEAF.lightened(.06).darkened(clampf(deep,0,.4))
	var heart := Vector3(0,.70,0)
	for k in 16:
		var up := .985-.064*k
		var way := Vector3.UP*up+Vector3.RIGHT.rotated(Vector3.UP,2.4*k+.5)*sqrt(1.0-up*up)
		var reach := 0.0      # where this line leaves the leaves
		for cloud: Array in clouds:
			var p: Vector3 = (heart-cloud[0])/cloud[1]
			var d: Vector3 = way/cloud[1]
			var b := p.dot(d)
			reach = maxf(reach,(sqrt(maxf(b*b-d.length_squared()*(p.length_squared()-1.0),0))-b)/d.length_squared())
		var seat := heart+way*(reach+.012+.012*(k%2))
		s.strut(seat-way*.05,seat,.007,LEAF.darkened(.2),5)
		way = (way+Vector3.UP*.25).normalized()
		match k%3:
			0:
				_bloom(s,seat,way,.086,5,ROSE,PINK,.42)
			1:
				_bloom(s,seat,way,.092,7,DAISY,LILY,.14)
				s.turn(seat+way*.006,way,[GOLD,Vector2(.028,0),Vector2(.025,.012),Vector2(.014,.019),Vector2(0,.021)],10)
			2:
				_bloom(s,seat,way,.076,5,ROSE,GOLD,.42)


# One skin that folds in and out again, so a flower has no gaps. A layer is how far out, how high, how deep the notch
# between two petals is, and how far it is turned, in fifths of a petal.
static func _bloom(s: Fittings, at: Vector3, way: Vector3, r: float, petals: int, layers: Array, tint: Color, shade: float) -> void:
	var side := way.cross(Vector3.BACK).normalized()
	s.frame = Transform3D(Basis(side,way,side.cross(way)),at)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for layer: Vector4 in layers:
		var ring := PackedVector3Array()
		for i in petals*5:
			var a := TAU*i/(petals*5)
			var notch: float = layer.z*[1.0,.22,0,0,.22][(i+int(layer.w))%5]
			ring.push_back(Vector3(cos(a)*layer.x*(1.0-notch),layer.y-notch*.4,-sin(a)*layer.x*(1.0-notch))*r)
		rings.push_back(ring)
		tints.push_back(tint)
	var first := s._points.size()
	s.skin(rings,tints,Vector3.UP)
	var back := s.frame.affine_inverse()
	for i in range(first,s._points.size()):      # dark down between the petals
		var p := back*s._points[i]/r
		var deep := .34+.95*(1.0-Vector2(p.x,p.z).length())-p.y
		s._colors[i] = tint.lightened(.14).lerp(tint.darkened(shade),clampf(deep*1.4,0,1))
	s.frame = Transform3D.IDENTITY


# The pipes stand behind the console (town/organ/cabinet.gd).
func _organ() -> void:
	var s := _work()
	s.post(Vector3(0,.375,-13.87),[DARK,Vector3(.352,0,.012),Vector3(.352,.120,.012),Vector3(.342,.136,.012),Vector3(.336,.150,.012),
			Vector3(.336,1.070,.012),Vector3(.344,1.080,.012),Vector3(.350,1.098,.012),Vector3(.350,1.134,.012),Vector3(.342,1.150,.012),
			Vector3(.325,1.158,.012),Vector3(0,1.158,0)],.981)
	for side: float in [-1.0,1.0]:
		s.frame = Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3(0,0,-13.87))
		_field(s,.20,.62,1.05,1.317)
		s.frame = Transform3D.IDENTITY
		var tower := Vector3(side*1.207,.4205,-13.797)
		s.post(tower,[OAK,Vector3(.325,0,.010),Vector3(.325,.150,.010),Vector3(.3075,.172,.010),Vector3(.3075,3.290,.010),
				Vector3(.317,3.300,.010),Vector3(.317,3.318,.010),Vector3(.324,3.334,.010),Vector3(.338,3.350,.010),Vector3(.338,3.372,.010),
				BRASS,Vector3(.3445,3.380,.010),Vector3(.3445,3.452,.010),Vector3(.334,3.468,.010),Vector3(.30,3.4775,.010),Vector3(0,3.4775,0)],-.2025)
		s.turn(tower+Vector3.UP*3.47,Vector3.UP,[BRASS,Vector2(.056,0),Vector2(.058,.012),Vector2(.046,.022),Vector2(.026,.030),
				Vector2(.024,.046),Vector2(.044,.066),Vector2(.060,.100),Vector2(.060,.118),Vector2(.046,.150),Vector2(.022,.172),
				Vector2(.012,.196),Vector2(0,.204)],18)
		s.frame.origin = Vector3(side*1.207,0,-13.4895)
		s.casing(Rect2(-.036,1.66,.072,1.80),[MAPLE,Vector2(.006,-.002),Vector2(.006,.008),Vector2(0,.016),Vector2(-.010,.018),Vector2(-INF,.018)])
		# Two small towers of open flues stand in front of the display pipes.
		s.frame.origin = Vector3(side*.953,1.456,-13.538)
		s.corbel(Vector3(.070,.150,.130),MAPLE)
		s.frame = Transform3D.IDENTITY
		s.box(Vector3(side*.953,1.499,-13.503),Vector3(.388,.091,.250),OAK)
		s.box(Vector3(side*.953,1.551,-13.503),Vector3(.406,.021,.267),BRASS)
		for i in 5:
			_flue(s,Vector3(side*(.82+i*.069),1.558,-13.477),.031,.150,1.110-i*.098,12,Color("adc3d1"),Color("dbe1e5"))
	for i in 13:
		_flue(s,Vector3((i-6)*.166,1.525,-13.69),.078,.165,1.230+.212*absf(i-6),20,Color("b7b7ca"),Color("b7b7ca"))
	# A rail stays the tall pipes.
	s.box(Vector3(0,2.36,-13.591),Vector3(2.21,.078,.032),OAK)
	for i in 12:
		s.turn(Vector3((i-5.5)*.166,2.36,-13.576),Vector3.BACK,[BRASS,Vector2(.013,0),Vector2(.013,.004),Vector2(.009,.009),Vector2(0,.011)],12)
	# The bench: two shaped ends, a stretcher between them and a board with a cushion.
	var end := PackedVector2Array([Vector2(.082,.424),Vector2(.100,.3875),Vector2(.210,.3875),Vector2(.206,.425),Vector2(.170,.505),
			Vector2(.154,.620),Vector2(.168,.740),Vector2(.206,.838)])
	for i in 8:
		end.push_back(Vector2(-end[7-i].x,end[7-i].y))
	end.append_array([Vector2(-.045,.448),Vector2(0,.456),Vector2(.045,.448)])
	for side: float in [-1.0,1.0]:
		s.frame = Transform3D(Basis(Vector3.UP,PI*.5),Vector3(side*.661,0,-12.429))
		Cut.rise(s,end,[DARK,Vector2(.010,-.0425),Vector2(0,-.0325),Vector2(0,.0325),Vector2(.010,.0425)],true,Vector3.UP)
	s.frame = Transform3D(Basis.IDENTITY,Vector3(0,0,-12.429))
	s.box(Vector3(0,.60,0),Vector3(1.30,.085,.046),OAK)
	s.post(Vector3(0,.835,0),[OAK,Vector3(0,0,0),Vector3(.206,0,.014),Vector3(.219,.010,.014),Vector3(.226,.028,.014),Vector3(.226,.098,.014),
			Vector3(.219,.116,.014),Vector3(.206,.126,.014),Vector3(0,.126,0)],.557)
	_cushion(s,Vector3(0,.955,0),Vector3(1.519,.061,.413),RUG)
	s.stamp(_b,Transform3D(Basis.IDENTITY,Vector3(4.577,0,0)))


# An organ pipe: the foot, the mouth that it speaks through, the body and a rolled rim.
static func _flue(s: Fittings, foot: Vector3, r: float, low: float, h: float, sides: int, toe: Color, tint: Color) -> void:
	s.turn(foot,Vector3.UP,[toe,Vector2(.32*r,0),Vector2(.96*r,low),Vector2(r,low+.15*r),tint,Vector2(r,low+.15*r),Vector2(r,h-.72*r),
			BRASS,Vector2(r,h-.72*r),Vector2(1.07*r,h-.64*r),Vector2(1.09*r,h-.5*r),Vector2(1.09*r,h-.14*r),Vector2(1.05*r,h-.03*r),
			Vector2(.96*r,h),INK,Vector2(.90*r,h-.05*r),Vector2(.88*r,h-1.3*r),Vector2(0,h-1.3*r)],sides)
	var lip := PackedVector3Array()
	var arch := PackedVector3Array()
	for i in 7:
		var a := (i-3)*.24
		var out := foot+Vector3(sin(a),0,cos(a))*r*1.012
		lip.push_back(out+Vector3.UP*(low+.30*r))
		arch.push_back(out+Vector3.UP*(low+(.95+.95*(1.0-pow(absf(i-3)/3.0,1.7)))*r))
		if i:
			s.face(lip[i-1],lip[i],arch[i],INK,arch[i-1])
	s.pipe(lip,.085*r,.085*r,BRASS,6)
	if r > .05:
		s.pipe(arch,.055*r,.055*r,BRASS,6)
