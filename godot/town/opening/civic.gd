# The civic square. The two porticoes sit in setbacks so the treads end at the lawn.
extends RefCounted

const IVORY := Color("fff2c7")
const STONE := Color("edc688")
const SHADE := Color("b07a51")
const EDGE := Color("673f38")
const SLATE := Color("6a6374")
const BRONZE := Color("805036")
const GOLD := Color("ffbe44")
const BLUE := Color("456786")
const GLINT := Color("a8d6e1")
const CREAM := Color("fff5d6")
# What the colours are painted on (docs/materials.md). Walls, roofs, letters, lamps and the dials of the clock stay plain.
const MADE := {
	IVORY: "stone", STONE: "stone", CREAM: "stone", SHADE: "stone",
	BLUE: "painted_wood", BRONZE: "brass", GOLD: "brass"
}
const MADE_DOOR := {
	IVORY: "stone", STONE: "stone", EDGE: "oak", BRONZE: "oak", SHADE: "oak",
	BLUE: "glass", GLINT: "glass", GOLD: "brass"
}
const MADE_LANTERN := {EDGE: "iron"}
const MADE_CROWN := {BRONZE: "brass", GOLD: "brass"}
const MADE_FLAG := {BLUE: "linen", CREAM: "linen", Color("c64151"): "linen"}

var _b: RefCounted
var _d: RefCounted
var _lights: Node
var _hall: bool
var _wall: Color


func build(shell: RefCounted, detail: RefCounted, lights: Node, lot: Dictionary) -> void:
	_b = shell
	_d = detail
	_lights = lights
	_hall = lot.id == "C3-s2"
	_wall = Color("f8ce87") if _hall else Color("f9e1ac")
	var front: Transform3D = shell.frame
	var previous: Transform3D = detail.frame
	var w: float = lot.rect.size.x
	var depth: float = lot.rect.size.y
	var h: float = lot.height
	var bay := 10.8 if _hall else 9.52
	_made(MADE)
	for i in range(1,4):
		var normal := Vector3.BACK.rotated(Vector3.UP,i*PI*.5)
		var side := i != 2
		var offset := Vector3.FORWARD*depth*.5 + normal*(w if side else depth)*.5
		_frame(front * Transform3D(Basis(Vector3.UP,i*PI*.5),offset))
		_wall_face(0,depth if side else w,h,4 if side else 5)
	_frame(front)
	for s: int in [-1,1]:
		var span := (w-bay)*.5
		_wall_face(s*(bay+span)*.5,span,h,2 if _hall else 0)
		var x := s*bay*.5
		_box(x+s*.055,h*.5,-1.39,.11,h-.008,2.804,_wall.darkened(.14))
		_box(s*(w*.5-.242),h*.5,.071,.334,h-.23,.163,IVORY)
	_box(0,h*.5,-2.787,bay+.08,h,.134,_wall.darkened(.13))
	_box(0,h-.163,-depth*.5,w+.324,.317,depth+.318,IVORY)
	_box(0,h+.008,-depth*.5,w+.158,.064,depth+.169,SLATE)
	_box(0,h-.489,-depth*.5,w+.205,.104,depth+.207,SHADE)
	_door()
	_portico(bay,h)
	if _hall:
		_crown(h,depth)
	else:
		_hip(h,w,depth)
	_b.frame = front
	_d.frame = previous
	_made({})      # the next building draws into the same two batches


func _frame(f: Transform3D) -> void:
	_b.frame = f
	_d.frame = f


func _made(table: Dictionary) -> void:
	_b.made = table
	_d.made = table


func _box(x: float,y: float,z: float,w: float,h: float,d: float,tint: Color) -> void:
	_b.box(Vector3(x,y,z),Vector3(w,h,d),tint)


func _wall_face(x: float, span: float, h: float, count: int) -> void:
	var holes: Array[Rect2] = []
	var floors := 3 if _hall else 2
	var pitch := (h-1.71)/floors
	for level in floors:
		var y := 1.04 + pitch*(level+.49)
		if level:
			_box(x,y-.5*pitch,.045,span-.012,.138,.107,STONE)
		for i in count:
			var dx := (span-.8)/count
			var px := x + dx*(i-(count-1)*.5)
			var width := minf(dx*.62,1.29 if _hall else 1.82)
			var ht := pitch*.608
			holes.append(Rect2(px-width*.5,y-ht*.5,width,ht))
			_lights.recess(_b.frame,px,y,width,ht,.016,.75)
			for s: int in [-1,1]:
				_box(px+s*(width+.087)*.5,y,.032,.091,ht+.122,.094,IVORY)
				_box(px,y+s*(ht+.092)*.5,.047,width+.219,.104,.142,IVORY)
			_box(px,y+ht*.5+.166,.081,width+.31,.081,.191,STONE)
			_box(px,y+ht*.183,.058,width,.064,.057,BLUE)
			_d.panel(px,y,.068,.046,ht,BLUE)
	if not _hall and count:
		for i in range(1,count):
			var center := x+(span-.8)*(float(i)/count-.5)
			_box(center,h*.5,.071,.412,h-.961,.21,IVORY)
			_box(center,.942,.087,.639,.258,.251,STONE)
			_box(center,h-.719,.096,.669,.265,.261,IVORY)
	_b.pierced(x,h*.5,0,span,h,_wall,holes)
	_box(x,.385,.058,span-.011,.77,.16,STONE)
	_box(x,.801,.076,span-.015,.086,.194,IVORY)
	for side: int in [-1,1]:
		_d.panel(x+side*(span*.5-.192),h*.5,.009,.218,h-1.49,IVORY)


func _door() -> void:
	_made(MADE_DOOR)
	_box(0,2.984,-2.655,3.62,4.18,.201,IVORY)
	_box(0,2.978,-2.532,3.34,3.91,.066,EDGE)
	for s: int in [-1,1]:
		var x := s*.803
		_box(x,2.643,-2.484,1.564,3.128,.066,BRONZE)
		_box(x,3.057,-2.448,1.301,1.93,.039,BLUE)
		_d.panel(x,3.665,-2.424,1.207,.594,GLINT)
		_box(x,1.521,-2.442,1.284,.648,.058,SHADE)
		_box(s*.184,2.261,-2.389,.069,.549,.122,GOLD)
		_made(MADE_LANTERN)
		_box(s*2.297,3.331,-2.574,.294,.932,.34,EDGE)
		_box(s*2.297,3.357,-2.374,.231,.664,.108,CREAM)
		_made(MADE_DOOR)
	_box(0,4.565,-2.475,3.166,.511,.109,GLINT)
	_box(0,5.132,-2.562,4.001,.209,.438,STONE)
	if _hall:
		for i in range(-2,3):
			var x := i*1.447
			_box(x,7.515,-2.664,1.265,3.33,.151,IVORY)
			_box(x,7.515,-2.573,1.088,3.11,.071,BLUE)
			for j in 3:
				_d.panel(x,6.525+j*1.016,-2.521,.985,.939,GLINT)
	else:
		_b.lettering("EQUAL JUSTICE UNDER LAW",Vector3(0,5.71,-2.687),4.981,.29,EDGE)
	for i in range(-2,3):
		_box(.6*i,4.565,-2.41,.055,.532,.035,BRONZE)
	_made(MADE)

# Rings share the facade frame. Consecutive sides alternate in depth on a fluted shaft.
func _drum(x: float,z: float,y: float,top: float,r: float,rt: float,tint: Color,flute := false) -> void:
	var n := 32 if flute else 20
	var base := Vector3(x,y,z)
	var cap := Vector3(x,top,z)
	for i in n:
		var a := TAU*i/n
		var b := TAU*(i+1)/n
		var p := Vector3(sin(a),0,cos(a))
		var q := Vector3(sin(b),0,cos(b))
		if flute:
			if i%2:
				p *= .909
			else:
				q *= .909
		var color := tint.darkened(.113) if flute and i%2 else tint
		_b.face(base+p*r,base+q*r,cap+q*rt,color,cap+p*rt)
		_b.face(cap,cap+p*rt,cap+q*rt,tint)
		_b.face(base,base+q*r,base+p*r,tint)


func _portico(bay: float,h: float) -> void:
	for i in 6:
		var end := .431-.243*i
		_box(0,.09+i*.177,(end-2.768)*.5,bay-.049-.031*i,.184,end+2.768,IVORY if i%2 else STONE)
		_d.panel(0,.03+i*.177,end+.007,bay-.11-.031*i,.036,SHADE)
	var ceiling := h-2.422
	for i in 6:
		var x := (i-2.5)*(bay-1.412)/5
		_box(x,1.213,-1.554,1.079,.354,1.074,STONE)
		_drum(x,-1.554,1.362,1.564,.53,.425,IVORY)
		_drum(x,-1.554,1.549,ceiling-.431,.432,.379,CREAM,true)
		_drum(x,-1.554,ceiling-.442,ceiling-.338,.42,.43,STONE)
		_drum(x,-1.554,ceiling-.347,ceiling-.143,.413,.558,IVORY)
		_box(x,ceiling-.065,-1.554,1.172,.179,1.163,STONE)
	_box(0,ceiling+.102,-1.276,bay+.351,.223,2.934,IVORY)
	_box(0,ceiling+.607,-1.294,bay+.144,.816,2.821,STONE)
	_box(0,ceiling+1.082,-1.226,bay+.473,.151,3.061,IVORY)
	var title := "SPRINGFIELD TOWN HALL" if _hall else "SPRINGFIELD COUNTY COURT HOUSE"
	_b.lettering(title,Vector3(0,ceiling+.599,.153),bay-.682,.515,EDGE)
	var y := ceiling+1.131
	var extent := bay*.5+.236
	var a := Vector3(-extent,y,.267)
	var b := Vector3(extent,y,.267)
	var crest := Vector3(0,y+2.061,.267)
	var back := Vector3.FORWARD*3.076
	_b.face(a,b,crest,SHADE)
	_b.face(b+back,a+back,crest+back,STONE)
	_b.made = {}      # these two are the roof
	_b.face(a,crest,crest+back,IVORY,a+back)
	_b.face(crest,b,b+back,IVORY,crest+back)
	_b.made = MADE
	_b.face(a+Vector3(.851,.15,.018),b+Vector3(-.851,.15,.018),crest+Vector3(0,-.174,.018),_wall)
	for side: int in [-1,1]:
		_line(Vector2(side*extent,y),Vector2(0,crest.y),.318+.003*side,.144,IVORY)
	for j in 29:
		_d.box(Vector3((j-14)*bay/29,ceiling+.981,.171),Vector3(.142,.139,.116),IVORY)
	if _hall:
		_round(Vector3(0,y+.854,.301),.602,BRONZE)
		_round(Vector3(0,y+.854,.319),.534,GOLD)
		for j in 16:
			var theta := TAU*j/16
			var ray := Vector2(cos(theta),sin(theta))
			_line(Vector2(0,y+.854)+ray*.159,Vector2(0,y+.854)+ray*.457,.334,.058,BRONZE)
	else:
		_scales(y+.835)


func _line(a: Vector2,b: Vector2,z: float,width: float,tint: Color) -> void:
	var offset := Vector2(b.y-a.y,a.x-b.x).normalized()*width*.5
	_b.face(Vector3(a.x+offset.x,a.y+offset.y,z),Vector3(b.x+offset.x,b.y+offset.y,z),
		Vector3(b.x-offset.x,b.y-offset.y,z),tint,Vector3(a.x-offset.x,a.y-offset.y,z))


func _scales(y: float) -> void:
	# The blindfold is tied across the fulcrum of the scales.
	_round(Vector3(0,y+.422,.333),.238,BRONZE)
	_b.panel(0,y+.441,.392,.569,.101,CREAM)
	_line(Vector2(.216,y+.46),Vector2(.471,y+.579),.401,.079,CREAM)
	_line(Vector2(.236,y+.438),Vector2(.523,y+.388),.405,.064,CREAM)
	_b.panel(0,y,.346,.093,1.105,BRONZE)
	_b.panel(0,y-.526,.361,.741,.103,BRONZE)
	_b.panel(0,y+.293,.365,1.93,.087,BRONZE)
	for side: int in [-1,1]:
		var x := side*.842
		for s: int in [-1,1]:
			_line(Vector2(x,y+.291),Vector2(x+s*.363,y-.251),.361+.003*s,.046,BRONZE)
		_b.face(Vector3(x-.412,y-.221,.377),Vector3(x-.208,y-.397,.377),
			Vector3(x+.208,y-.397,.377),BRONZE,Vector3(x+.412,y-.221,.377))


func _hip(h: float,w: float,depth: float) -> void:
	var edge := Vector3(w*.5,h+.021,0)
	var back := Vector3.FORWARD*depth
	var left := Vector3.LEFT*w
	var peak := Vector3(0,h+1.249,-4.72)
	var far_peak := Vector3(0,h+1.249,4.72-depth)
	_b.face(edge+left,edge,peak,SLATE)
	_b.face(edge,edge+back,far_peak,SLATE,peak)
	_b.face(edge+back,edge+left+back,far_peak,SLATE)
	_b.face(edge+left+back,edge+left,peak,SLATE,far_peak)


func _crown(h: float,depth: float) -> void:
	var z := -depth*.5
	_made(MADE_CROWN)
	_drum(0,z,h+.025,h+.271,3.669,3.588,SHADE)
	_drum(0,z,h+.255,h+.986,3.532,3.438,IVORY)
	for i in 6:
		var a := i*.221
		var b := a+.221
		_drum(0,z,h+.966+2.781*sin(a),h+.966+2.781*sin(b)+.004,3.56*cos(a),3.56*cos(b),STONE)
	_drum(0,z,h+3.438,h+3.731,1.561,1.419,BRONZE)
	_box(0,h+4.694,z,2.178,2.186,2.178,STONE)
	_box(0,h+3.753,z,2.44,.198,2.44,IVORY)
	_box(0,h+5.782,z,2.495,.169,2.495,IVORY)
	var front: Transform3D = _b.frame
	for quarter in 4:
		_frame(front * Transform3D(Basis(Vector3.UP,quarter*PI*.5),Vector3(0,h+4.761,z)))
		_clock()
	_frame(front)
	_drum(0,z,h+5.829,h+6.265,1.457,.812,SLATE)
	_drum(0,z,h+6.249,h+7.324,.833,.114,SLATE)
	_drum(0,z,h+7.192,h+9.163,.053,.044,BRONZE)
	_drum(0,z,h+9.143,h+9.307,.114,.063,GOLD)
	_flag(h+9.104,z)


func _round(center: Vector3,r: float,tint: Color) -> void:
	for i in 28:
		var a := TAU*i/28
		var b := TAU*(i+1)/28
		_b.face(center,center+Vector3(cos(a),sin(a),0)*r,center+Vector3(cos(b),sin(b),0)*r,tint)


func _clock() -> void:
	_round(Vector3(0,0,1.102),.892,BRONZE)
	_round(Vector3(0,0,1.115),.781,CREAM)
	for i in 12:
		var a := TAU*i/12
		var point := Vector2(cos(a),sin(a))
		_line(point*.582,point*.732,1.13,.076 if i%3 == 0 else .042,EDGE)
	_line(Vector2.ZERO,Vector2(-.411,.247),1.149,.094,EDGE)
	_line(Vector2.ZERO,Vector2(.549,.314),1.164,.062,EDGE)
	_round(Vector3(0,0,1.183),.087,GOLD)


func _flag(top: float,z: float) -> void:
	# A folded silhouette from both sides of the tower, without cloth simulation.
	_made(MADE_FLAG)
	for i in 8:
		var start := Vector3(i*.316,top-.135*sin(i*.78)-.026*i,z+.252*sin(i*1.16))
		var finish := Vector3((i+1)*.316,top-.135*sin((i+1)*.78)-.026*(i+1),z+.252*sin((i+1)*1.16))
		var down := Vector3.DOWN*.173
		for j in 7:
			var ink := BLUE if i<3 and j<4 else (CREAM if j%2 else Color("c64151"))
			var a := start+down*j
			var b := finish+down*j
			_b.face(a,a+down,b+down,ink,b)
			_b.face(a,b,b+down,ink,a+down)
