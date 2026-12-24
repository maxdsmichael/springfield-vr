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
const CREAM := Color("fff5d6")
const OAK := Color("7a4627")
const WOOD := Color("945934")
const DARK_OAK := Color("57301a")
const BRASS := Color("e2a836")
const DARK_BRASS := Color("b07d22")
const IRON := Color("34333b")
const DARK_IRON := Color("232228")
const PAPER := Color("fbf3df")
const DARK_STONE := Color("cfa368")
# The way in, in the frame of the front: z = 0 is the face of the wings and y = 0 the ground. bounds.gd
# makes the same steps, posts and walls solid.
const BAYS := {"C3-s2": 10.8, "C3-s3": 9.52}    # the width of the portico, from wing to wing
const SETBACK := 2.72       # how far the wall with the doors stands back
const STEPS := 6
const RISE := .177
const TREAD := .243
const FOOT := .431          # the front of the lowest step
const PORCH := STEPS * RISE + .005
const COLUMN_Z := -1.554
const PORTICO := 2.422      # from the ceiling of the porch to the top of the wall
const RAIL := 1.95          # the handrails on both sides of the way to the doors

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
	var bay: float = BAYS[lot.id]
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
	_back(bay,h)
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


func _frame(f: Transform3D) -> void:
	_b.frame = f
	_d.frame = f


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


# Four columns. The middle pair stands clear of the doors, so nothing is in the way of them.
static func columns(bay: float) -> Array[float]:
	var outer := (bay-1.412)*.5
	return [-outer,-outer*.585,outer*.585,outer]


# The wall behind the columns, with real openings: the doors, the light over them and the windows of
# the council chamber. Somebody always leaves the light on in there.
func _back(bay: float,h: float) -> void:
	var tint := _wall.darkened(.13)
	var holes: Array[Rect2] = [Rect2(-1.62,PORCH,3.24,3.79)]
	for x: float in _chamber():
		holes.append(Rect2(x-.5,6.0,1.0,3.03))
	_b.pierced(0,h*.5,-SETBACK,bay+.08,h,tint,holes)
	for hole in holes:
		var at := hole.get_center()
		var z := -SETBACK-.03
		_lights.recess(_b.frame,at.x,at.y,hole.size.x,hole.size.y,z,.9)
		var half := hole.size*.5
		_lights.highlight(_b.frame.translated_local(Vector3(at.x,at.y,z-.86)),Vector3(-half.x,-half.y,0),
			Vector3(half.x,-half.y,0),Vector3(half.x,half.y,0),Vector3(-half.x,half.y,0),Color("ffd283"))


# The middle of each window over the doors. The court house has its motto there.
func _chamber() -> Array[float]:
	if _hall:
		return [-1.447,0.0,1.447]
	return []


func _door() -> void:
	_door_case()
	_fanlight()
	for s: int in [-1, 1]:
		_door_leaf(s)
		_lantern(s * 2.02)
	# Meeting-stile astragal covering the centre seam of the closed pair.
	_box(0, 2.617, -2.507, .046, 3.014, .026, OAK)
	_notice()
	if _hall:
		for x in _chamber():
			for s: int in [-1,1]:
				_box(x+s*.566,7.515,-2.664,.133,3.33,.151,IVORY)
				_box(x,7.515+s*1.59,-2.664,1.0,.15,.151,IVORY)
			for j in 2:
				_box(x,7.007+j*1.016,-2.70,1.0,.055,.05,BLUE)
	else:
		_b.lettering("EQUAL JUSTICE UNDER LAW",Vector3(0,5.71,-2.687),4.981,.29,EDGE)


# Seals the (-1.62..1.62, PORCH..PORCH+3.79) wall cut without touching the z = -2.75 glass.
func _door_case() -> void:
	_box(0, 1.084, -2.586, 3.68, .042, .312, STONE)
	_box(0, 1.072, -2.418, 3.72, .018, .024, DARK_STONE)
	for s: int in [-1, 1]:
		_box(s * 1.67, 1.296, -2.588, .35, .382, .308, STONE)
		_box(s * 1.66, 3.144, -2.626, .32, 3.312, .232, STONE)
		_box(s * 1.62, 3.134, -2.482, .24, 3.292, .056, IVORY)
		_box(s * 1.465, 2.942, -2.622, .07, 3.675, .236, DARK_OAK)
		_door_bracket(s * 1.655)
	_box(0, 4.745, -2.622, 2.86, .07, .236, DARK_OAK)
	_box(0, 4.18, -2.622, 2.86, .10, .232, OAK)
	_box(0, 4.18, -2.49, 2.86, .058, .028, WOOD)
	_box(0, 4.91, -2.626, 3.64, .22, .232, STONE)
	_box(0, 4.865, -2.482, 3.48, .17, .056, IVORY)
	_box(0, 5.052, -2.612, 3.56, .065, .226, DARK_STONE)
	# Tapered keystone locking the architrave into the cornice bed.
	_prism_y(_b, 0, -2.452, 4.745, 5.095, .19, .104, .28, .136, IVORY, true, true)
	_box(0, 5.115, -2.515, 3.88, .06, .42, IVORY)
	_box(0, 5.198, -2.472, 4.04, .106, .505, STONE)
	_box(0, 5.278, -2.45, 4.14, .055, .55, IVORY)
	_box(0, 5.317, -2.458, 4.10, .023, .534, SLATE)


# Console brackets stay behind z = -2.30 while carrying the deeper cornice above.
func _door_bracket(x: float) -> void:
	_box(x, 4.882, -2.418, .15, .405, .074, IVORY)
	_box(x, 5.02, -2.345, .162, .13, .072, STONE)
	_prism_y(_b, x, -2.362, 4.695, 4.955, .136, .038, .15, .112, IVORY, true, false)
	_d.box(Vector3(x, 4.659, -2.398), Vector3(.132, .036, .048), STONE)


# Open sunburst transom so the lit lobby behind z = -2.75 shines straight through.
func _fanlight() -> void:
	for s: int in [-1, 1]:
		_box(s * .92, 4.47, -2.615, .048, .48, .072, OAK)
		_d.box(Vector3(s * 1.175, 4.47, -2.615), Vector3(.462, .032, .056), OAK)
	var hub := Vector3(0, 4.23, 0)
	var steps := 8
	for i in steps:
		var a0 := PI * i / steps
		var a1 := PI * (i + 1) / steps
		var p0 := Vector2(cos(a0) * .17, sin(a0) * .15)
		var p1 := Vector2(cos(a1) * .17, sin(a1) * .15)
		_d.face(Vector3(0, 4.23, -2.582), Vector3(p0.x, 4.23 + p0.y, -2.582),
			Vector3(p1.x, 4.23 + p1.y, -2.582), WOOD)
		_d.face(Vector3(0, 4.23, -2.642), Vector3(p1.x, 4.23 + p1.y, -2.642),
			Vector3(p0.x, 4.23 + p0.y, -2.642), WOOD)
		_d.face(Vector3(p0.x, 4.23 + p0.y, -2.642), Vector3(p1.x, 4.23 + p1.y, -2.642),
			Vector3(p1.x, 4.23 + p1.y, -2.582), DARK_OAK, Vector3(p0.x, 4.23 + p0.y, -2.582))
		var q0 := Vector2(cos(a0) * .875, sin(a0) * .435)
		var q1 := Vector2(cos(a1) * .875, sin(a1) * .435)
		_bar_xy(_d, Vector2(hub.x, hub.y) + q0, Vector2(hub.x, hub.y) + q1, -2.644, -2.584, .04, OAK)
	for k in range(1, 6):
		var ang := PI * k / 6.0
		var dir := Vector2(cos(ang), sin(ang))
		var inner := Vector2(0, 4.23) + Vector2(dir.x * .16, dir.y * .14)
		var outer := Vector2(0, 4.23) + Vector2(dir.x * .865, dir.y * .428)
		_bar_xy(_d, inner, outer, -2.638, -2.59, .028, OAK)


# Each leaf is 6.8 cm thick with real openings so the lit room shows past the reveals.
func _door_leaf(s: int) -> void:
	var lx := s * .7155
	var ly := 2.6175
	var lw := 1.423
	var lh := 3.017
	var z_back := -2.588
	var z_front := -2.52
	var holes: Array[Rect2] = []
	for col in 2:
		var x0 := .194 + col * .56
		var px := x0 if s > 0 else -(x0 + .488)
		holes.append(Rect2(px, 2.425, .488, .73))
		holes.append(Rect2(px, 3.215, .488, .73))
	_b.pierced(lx, ly, z_front, lw, lh, OAK, holes)
	# Outer perimeter thickness of the leaf.
	var x_in := lx - lw * .5
	var x_out := lx + lw * .5
	var y_low := ly - lh * .5
	var y_high := ly + lh * .5
	_b.face(Vector3(x_in, y_low, z_back), Vector3(x_in, y_low, z_front),
		Vector3(x_in, y_high, z_front), DARK_OAK, Vector3(x_in, y_high, z_back))
	_b.face(Vector3(x_out, y_low, z_front), Vector3(x_out, y_low, z_back),
		Vector3(x_out, y_high, z_back), DARK_OAK, Vector3(x_out, y_high, z_front))
	_b.face(Vector3(x_in, y_high, z_front), Vector3(x_out, y_high, z_front),
		Vector3(x_out, y_high, z_back), DARK_OAK, Vector3(x_in, y_high, z_back))
	_b.face(Vector3(x_in, y_low, z_back), Vector3(x_out, y_low, z_back),
		Vector3(x_out, y_low, z_front), DARK_OAK, Vector3(x_in, y_low, z_front))
	for hole in holes:
		_hole_lining(hole, z_back, z_front, DARK_OAK, WOOD)
	for col in 2:
		var cx := s * (.438 + col * .56)
		_raised_panel(cx, 1.748, z_front, -2.49, .468, .775, .046, OAK, WOOD)
	# Brass kick plate and corner screws.
	_d.box(Vector3(lx, 1.222, -2.519), Vector3(1.31, .18, .022), BRASS)
	for sx: int in [-1, 1]:
		for sy: int in [-1, 1]:
			_d.panel(lx + sx * .615, 1.222 + sy * .068, -2.504, .016, .016, DARK_BRASS)
	# Three butt hinges on the outer jamb stile.
	var hx := s * 1.427
	for hy: float in [1.46, 2.62, 3.78]:
		_ring(_d, hx, -2.506, hy - .082, hy + .082, .018, .018, IRON, 6, false, true, true)
		_d.box(Vector3(hx - s * .032, hy, -2.515), Vector3(.052, .145, .014), DARK_IRON)
	_door_pull(s * .125)
	if s < 0:
		_letter_slot(lx, 2.275)


# Rounded brass grip bar at 0.95..1.25 m over the porch floor on a bevelled escutcheon.
func _door_pull(x: float) -> void:
	_d.box(Vector3(x, 2.17, -2.519), Vector3(.082, .44, .022), DARK_BRASS)
	_d.box(Vector3(x, 2.17, -2.504), Vector3(.062, .385, .008), BRASS)
	_d.panel(x, 1.995, -2.497, .016, .032, DARK_IRON)
	for py: float in [2.02, 2.32]:
		_z_drum(_d, x, py, -2.501, -2.415, .023, .016, DARK_BRASS, 8, false)
	var pts: Array[Vector3] = [
		Vector3(x, 1.954, -2.415),
		Vector3(x, 1.972, -2.415),
		Vector3(x, 1.992, -2.415),
		Vector3(x, 2.348, -2.415),
		Vector3(x, 2.368, -2.415),
		Vector3(x, 2.386, -2.415),
	]
	var radii: Array[float] = [.006, .025, .018, .018, .025, .006]
	_yz_tube(_d, pts, radii, 8, BRASS)


func _letter_slot(x: float, y: float) -> void:
	_d.box(Vector3(x, y, -2.518), Vector3(.28, .096, .022), DARK_BRASS)
	_d.panel(x, y - .004, -2.503, .214, .034, DARK_IRON)
	# Weather flap angled slightly outward over the slot mouth.
	var l := x - .112
	var r := x + .112
	_d.face(Vector3(l, y - .014, -2.492), Vector3(r, y - .014, -2.492),
		Vector3(r, y + .03, -2.504), BRASS, Vector3(l, y + .03, -2.504))


# Eye-height card (1.5 m over PORCH) bridged from the right lock stile to the centre mullion.
func _notice() -> void:
	var ny := PORCH + 1.5
	var nx := .455
	_box(nx, ny, -2.518, .55, .256, .028, DARK_OAK)
	for cx: float in [.235, .695]:
		_box(cx, 2.447, -2.52, .048, .044, .022, DARK_OAK)
	var saved_b: Transform3D = _b.frame
	var saved_d: Transform3D = _d.frame
	var tilted := saved_b * Transform3D(Basis(Vector3.BACK, -.024), Vector3(nx, ny, 0))
	_frame(tilted)
	_b.panel(0, 0, -2.499, .506, .218, PAPER)
	for sx: int in [-1, 1]:
		for sy: int in [-1, 1]:
			_d.panel(sx * .234, sy * .093, -2.495, .012, .012, BRASS)
	if _hall:
		for line: Array in [["HOURS 9 TO 5", .062], ["CLOSED FOR LUNCH", 0.0], ["9 TO 5", -.062]]:
			_b.lettering(line[0], Vector3(0, line[1], -2.494), .468, .04, EDGE)
	else:
		_b.lettering("JURY DUTY", Vector3(0, .034, -2.494), .42, .042, EDGE)
		_b.lettering("KNOCK TWICE", Vector3(0, -.032, -2.494), .44, .04, EDGE)
	_b.frame = saved_b
	_d.frame = saved_d


# Iron and brass sconce lantern; front glass at (x, 3.30, -2.38) stays completely clear of bars.
func _lantern(x: float) -> void:
	var zc := -2.47
	_box(x, 3.155, -2.708, .128, .41, .026, IRON)
	_d.box(Vector3(x, 3.155, -2.692), Vector3(.092, .35, .012), DARK_BRASS)
	_box(x, 3.058, -2.59, .036, .034, .236, IRON)
	_d.box(Vector3(x, 3.488, -2.642), Vector3(.026, .024, .156), IRON)
	# Scroll brace under the bracket arm.
	var scroll_pts: Array[Vector3] = [
		Vector3(x, 2.958, -2.696),
		Vector3(x, 2.975, -2.63),
		Vector3(x, 3.012, -2.56),
		Vector3(x, 3.048, -2.505),
	]
	var scroll_r: Array[float] = [.013, .012, .012, .011]
	_yz_tube(_d, scroll_pts, scroll_r, 6, DARK_IRON)
	_d.box(Vector3(x, 3.30, -2.566), Vector3(.208, .356, .018), DARK_IRON)
	_box(x, 3.112, zc, .226, .034, .208, IRON)
	_prism_y(_d, x, zc, 3.052, 3.095, .072, .072, .206, .192, DARK_IRON, true, false)
	_ring(_d, x, zc, 3.005, 3.052, .008, .028, BRASS, 6, false, true, false)
	_box(x, 3.488, zc, .242, .034, .224, IRON)
	_prism_y(_b, x, zc, 3.505, 3.605, .27, .258, .068, .068, IRON, true, true)
	_ring(_d, x, zc, 3.605, 3.662, .026, .006, BRASS, 6, false, false, true)
	# One bright pane in front, which the lamp behind it fills at night, and one on each side.
	_d.panel(x, 3.30, -2.38, .19, .34, CREAM)
	_lights.highlight(_b.frame.translated_local(Vector3(x, 3.30, -2.377)), Vector3(-.09, -.165, 0),
		Vector3(.09, -.165, 0), Vector3(.09, .165, 0), Vector3(-.09, .165, 0), Color("fff2b4"))
	_d.face(Vector3(x - .095, 3.13, -2.55), Vector3(x - .095, 3.13, -2.39),
		Vector3(x - .095, 3.47, -2.39), CREAM, Vector3(x - .095, 3.47, -2.55))
	_d.face(Vector3(x + .095, 3.13, -2.39), Vector3(x + .095, 3.13, -2.55),
		Vector3(x + .095, 3.47, -2.55), CREAM, Vector3(x + .095, 3.47, -2.39))
	for sx: int in [-1, 1]:
		for sz: float in [-2.386, -2.554]:
			_d.box(Vector3(x + sx * .106, 3.30, sz), Vector3(.016, .346, .016), IRON)
		_d.box(Vector3(x + sx * .106, 3.30, zc), Vector3(.014, .014, .162), DARK_IRON)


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
	for i in STEPS:
		var end := FOOT-TREAD*i
		_box(0,.09+i*RISE,(end-2.768)*.5,bay-.049-.031*i,.184,end+2.768,IVORY if i%2 else STONE)
		_d.panel(0,.03+i*RISE,end+.007,bay-.11-.031*i,.036,SHADE)
	var ceiling := h-PORTICO
	var cols := columns(bay)
	_pilasters(bay, ceiling, cols)
	_coffers(ceiling, cols)
	for x in cols:
		_column(x, ceiling)
	_handrails()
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
	_b.face(a,crest,crest+back,IVORY,a+back)
	_b.face(crest,b,b+back,IVORY,crest+back)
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


# Attic torus-scotia-torus base, gentle entasis fluted shaft, and twin-scroll Ionic capital.
func _column(x: float, ceiling: float) -> void:
	_box(x, 1.205, COLUMN_Z, 1.079, .338, 1.074, STONE)
	_box(x, 1.384, COLUMN_Z, 1.015, .024, 1.01, IVORY)
	_ring(_b, x, COLUMN_Z, 1.394, 1.445, .486, .53, IVORY, 12, false, false, false)
	_ring(_b, x, COLUMN_Z, 1.445, 1.492, .53, .464, IVORY, 12, false, false, false)
	_ring(_b, x, COLUMN_Z, 1.49, 1.532, .464, .408, DARK_STONE, 12, false, false, false)
	_ring(_b, x, COLUMN_Z, 1.532, 1.572, .408, .462, DARK_STONE, 12, false, false, false)
	_ring(_b, x, COLUMN_Z, 1.57, 1.626, .462, .426, IVORY, 12, false, false, true)
	var swell_y := lerpf(1.624, ceiling - .52, .38)
	_ring(_b, x, COLUMN_Z, 1.624, swell_y, .426, .434, CREAM, 20, true, false, false)
	_ring(_b, x, COLUMN_Z, swell_y, ceiling - .52, .434, .379, CREAM, 20, true, false, false)
	_ring(_b, x, COLUMN_Z, ceiling - .523, ceiling - .462, .384, .414, STONE, 12, false, true, false)
	_ring(_b, x, COLUMN_Z, ceiling - .464, ceiling - .283, .412, .536, IVORY, 12, false, false, true)
	# Eight chunky 3D keeled leaves hugging the echinus bell.
	for i in 8:
		var ang := TAU * (i + .5) / 8.0
		var dir := Vector3(sin(ang), 0, cos(ang))
		var side := Vector3(cos(ang), 0, -sin(ang)) * .112
		var base := Vector3(x, ceiling - .462, COLUMN_Z) + dir * .408
		var spine := Vector3(x, ceiling - .368, COLUMN_Z) + dir * .518
		var tip := Vector3(x, ceiling - .292, COLUMN_Z) + dir * .558
		_d.face(base - side, spine, tip, STONE)
		_d.face(spine, base + side, tip, IVORY)
		_d.face(base - side, base + side, spine, DARK_STONE)
	_box(x, ceiling - .205, COLUMN_Z, .96, .15, .88, IVORY)
	# Twin Ionic volute bolsters on left and right, showing scrolls on front and back.
	for sx: int in [-1, 1]:
		var vx := x + sx * .442
		var vy := ceiling - .248
		_z_drum(_b, vx, vy, COLUMN_Z - .465, COLUMN_Z + .465, .16, .16, IVORY, 8, true)
		_z_drum(_d, vx, vy, COLUMN_Z - .09, COLUMN_Z + .09, .17, .17, STONE, 8, true)
		for sz: int in [-1, 1]:
			var fz := COLUMN_Z + sz * .461
			var ez := COLUMN_Z + sz * .479
			var bz := COLUMN_Z + sz * .491
			var z0 := fz if sz > 0 else ez
			var z1 := ez if sz > 0 else fz
			_z_drum(_d, vx - sx * .016, vy - .014, z0, z1, .112, .112, STONE, 6, true)
			var b0 := ez if sz > 0 else bz
			var b1 := bz if sz > 0 else ez
			_z_drum(_d, vx - sx * .028, vy - .022, b0, b1, .054, .054, IVORY, 6, true)
	for sz: int in [-1, 1]:
		_d.box(Vector3(x, ceiling - .148, COLUMN_Z + sz * .452), Vector3(.92, .058, .042), STONE)
	_box(x, ceiling - .125, COLUMN_Z, 1.08, .06, 1.08, IVORY)
	_box(x, ceiling - .036, COLUMN_Z, 1.172, .12, 1.163, STONE)


# Flat pilasters <= 8.5 cm proud behind each column, breaking around the court house motto.
func _pilasters(bay: float, ceiling: float, cols: Array[float]) -> void:
	for i in cols.size():
		var x := cols[i]
		_box(x, 1.206, -2.682, .58, .286, .085, STONE)
		_box(x, 1.404, -2.687, .54, .11, .075, IVORY)
		var inner_court := not _hall and (i == 1 or i == 2)
		if inner_court:
			var low_h := 5.44 - 1.459
			_box(x, 1.459 + low_h * .5, -2.696, .50, low_h, .056, IVORY)
			var high_y0 := 6.005
			var high_y1 := ceiling - .36
			if high_y1 > high_y0 + .02:
				_box(x, (high_y0 + high_y1) * .5, -2.696, .50, high_y1 - high_y0, .056, IVORY)
		else:
			var sh := (ceiling - .36) - 1.459
			_box(x, 1.459 + sh * .5, -2.696, .50, sh, .056, IVORY)
		_box(x, ceiling - .32, -2.688, .54, .08, .072, STONE)
		_box(x, ceiling - .21, -2.685, .56, .14, .078, IVORY)
		_box(x, ceiling - .075, -2.68, .60, .13, .088, STONE)
	if not _hall:
		# Shallow stone tablet behind z = -2.687 so the motto letters stand proud and clear.
		_box(0, 5.722, -2.712, 5.32, .456, .02, STONE)
		_box(0, 5.47, -2.688, 5.40, .048, .072, IVORY)
		_box(0, 5.98, -2.688, 5.40, .048, .072, IVORY)
	var spans: Array[Vector2] = [
		Vector2(-bay * .5 + .02, cols[0] - .25),
		Vector2(cols[0] + .25, cols[1] - .25),
		Vector2(cols[1] + .25, -2.07),
		Vector2(2.07, cols[2] - .25),
		Vector2(cols[2] + .25, cols[3] - .25),
		Vector2(cols[3] + .25, bay * .5 - .02),
	]
	for seg in spans:
		var w := seg.y - seg.x
		if w <= .02:
			continue
		var cx := (seg.x + seg.y) * .5
		_box(cx, 5.175, -2.691, w, .13, .066, STONE)
		_box(cx, 5.268, -2.685, w, .056, .078, IVORY)


# Three shallow coffers framed by proud beams (9.3 cm deep) that stop clear of all four capitals.
func _coffers(ceiling: float, cols: Array[float]) -> void:
	var span_w := (cols[3] - cols[0]) + .44
	_box(0, ceiling - .046, -2.47, span_w, .112, .31, STONE)
	_box(0, ceiling - .046, -.64, span_w, .112, .31, STONE)
	for x in cols:
		_box(x, ceiling - .041, -2.226, .44, .098, .178, STONE)
		_box(x, ceiling - .041, -.884, .44, .098, .176, STONE)
	for k in 3:
		var x0 := cols[k] + .594
		var x1 := cols[k + 1] - .594
		var cw := x1 - x0
		if cw <= .18:
			continue
		var cx := (x0 + x1) * .5
		var z0 := -2.315
		var z1 := -.795
		var cd := z1 - z0
		var cz := (z0 + z1) * .5
		_d.box(Vector3(cx, ceiling - .028, z0 + .038), Vector3(cw, .048, .076), IVORY)
		_d.box(Vector3(cx, ceiling - .028, z1 - .038), Vector3(cw, .048, .076), IVORY)
		_d.box(Vector3(x0 + .038, ceiling - .028, cz), Vector3(.076, .048, cd - .152), IVORY)
		_d.box(Vector3(x1 - .038, ceiling - .028, cz), Vector3(.076, .048, cd - .152), IVORY)
		var fy := ceiling - .016
		_b.face(Vector3(x0 + .076, fy, z0 + .076), Vector3(x1 - .076, fy, z0 + .076),
			Vector3(x1 - .076, fy, z1 - .076), DARK_STONE, Vector3(x0 + .076, fy, z1 - .076))


# Slender iron posts and a rounded brass rail 0.9 m over the stair nosing line.
func _handrails() -> void:
	for s: int in [-1, 1]:
		var x := s * RAIL
		_rail_post(x, .62, .003, .922)
		_rail_post(x, -.17, .539, 1.498)
		_rail_post(x, -.84, 1.07, 1.946)
		var pts: Array[Vector3] = [
			Vector3(x, 1.886, -.902),
			Vector3(x, 1.908, -.908),
			Vector3(x, 1.934, -.902),
			Vector3(x, 1.96, -.882),
			Vector3(x, 1.967, -.84),
			Vector3(x, 1.967, -.784),
			Vector3(x, .944, .62),
			Vector3(x, .916, .664),
			Vector3(x, .882, .684),
			Vector3(x, .854, .678),
			Vector3(x, .832, .668),
		]
		var radii: Array[float] = [.006, .036, .022, .025, .027, .027, .027, .025, .022, .036, .006]
		_yz_tube(_b, pts, radii, 6, BRASS)


func _rail_post(x: float, z: float, y0: float, y1: float) -> void:
	_ring(_d, x, z, y0, y0 + .038, .052, .03, IRON, 8, false, false, true)
	_ring(_d, x, z, y0 + .036, y1 - .034, .021, .02, IRON, 6, false, false, false)
	_ring(_d, x, z, y1 - .036, y1, .026, .032, DARK_BRASS, 8, false, true, true)


func _ring(target: RefCounted, x: float, z: float, y0: float, y1: float, r0: float, r1: float,
		tint: Color, sides: int, flute := false, cap_low := false, cap_high := false) -> void:
	var base := Vector3(x, y0, z)
	var cap := Vector3(x, y1, z)
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var p := Vector3(sin(a), 0, cos(a))
		var q := Vector3(sin(b), 0, cos(b))
		if flute:
			if i % 2:
				p *= .906
			else:
				q *= .906
		var color := tint.darkened(.113) if flute and i % 2 else tint
		target.face(base + p * r0, base + q * r0, cap + q * r1, color, cap + p * r1)
		if cap_high:
			target.face(cap, cap + p * r1, cap + q * r1, tint)
		if cap_low:
			target.face(base, base + q * r0, base + p * r0, tint)


func _z_drum(target: RefCounted, x: float, y: float, z0: float, z1: float, r0: float, r1: float,
		tint: Color, sides: int, caps := true) -> void:
	var back := Vector3(x, y, z0)
	var front := Vector3(x, y, z1)
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var p := Vector3(cos(a), sin(a), 0)
		var q := Vector3(cos(b), sin(b), 0)
		target.face(back + p * r0, back + q * r0, front + q * r1, tint, front + p * r1)
		if caps:
			target.face(front, front + p * r1, front + q * r1, tint)
			target.face(back, back + q * r0, back + p * r0, tint)


func _yz_tube(target: RefCounted, pts: Array[Vector3], radii: Array[float], sides: int,
		tint: Color) -> void:
	var count := pts.size()
	var verts := PackedVector3Array()
	for k in count:
		var dir: Vector3
		if k == 0:
			dir = (pts[1] - pts[0]).normalized()
		elif k == count - 1:
			dir = (pts[k] - pts[k - 1]).normalized()
		else:
			dir = ((pts[k] - pts[k - 1]).normalized() + (pts[k + 1] - pts[k]).normalized()).normalized()
		var v := dir.cross(Vector3.RIGHT).normalized()
		for j in sides:
			var ang := TAU * j / sides
			verts.push_back(pts[k] + (Vector3.RIGHT * cos(ang) + v * sin(ang)) * radii[k])
	for k in count - 1:
		var base0 := k * sides
		var base1 := (k + 1) * sides
		for j in sides:
			var j1 := (j + 1) % sides
			target.face(verts[base0 + j], verts[base0 + j1], verts[base1 + j1], tint, verts[base1 + j])
	var last_base := (count - 1) * sides
	for j in sides:
		var j1 := (j + 1) % sides
		target.face(pts[0], verts[j1], verts[j], tint)
		target.face(pts[count - 1], verts[last_base + j], verts[last_base + j1], tint)


func _prism_y(target: RefCounted, cx: float, cz: float, y0: float, y1: float, w0: float, d0: float,
		w1: float, d1: float, tint: Color, cap_low := true, cap_high := true) -> void:
	var hx0 := w0 * .5
	var hz0 := d0 * .5
	var hx1 := w1 * .5
	var hz1 := d1 * .5
	var b_fl := Vector3(cx - hx0, y0, cz + hz0)
	var b_fr := Vector3(cx + hx0, y0, cz + hz0)
	var b_br := Vector3(cx + hx0, y0, cz - hz0)
	var b_bl := Vector3(cx - hx0, y0, cz - hz0)
	var t_fl := Vector3(cx - hx1, y1, cz + hz1)
	var t_fr := Vector3(cx + hx1, y1, cz + hz1)
	var t_br := Vector3(cx + hx1, y1, cz - hz1)
	var t_bl := Vector3(cx - hx1, y1, cz - hz1)
	target.face(b_fl, b_fr, t_fr, tint, t_fl)
	target.face(b_fr, b_br, t_br, tint, t_fr)
	target.face(b_br, b_bl, t_bl, tint, t_br)
	target.face(b_bl, b_fl, t_fl, tint, t_bl)
	if cap_high:
		target.face(t_fl, t_fr, t_br, tint, t_bl)
	if cap_low:
		target.face(b_bl, b_br, b_fr, tint, b_fl)


func _raised_panel(cx: float, cy: float, z0: float, z1: float, w: float, h: float, bevel: float,
		rim: Color, field: Color) -> void:
	var o0 := Vector3(cx - w * .5, cy - h * .5, z0)
	var o1 := Vector3(cx + w * .5, cy - h * .5, z0)
	var o2 := Vector3(cx + w * .5, cy + h * .5, z0)
	var o3 := Vector3(cx - w * .5, cy + h * .5, z0)
	var iw := w - 2.0 * bevel
	var ih := h - 2.0 * bevel
	var i0 := Vector3(cx - iw * .5, cy - ih * .5, z1)
	var i1 := Vector3(cx + iw * .5, cy - ih * .5, z1)
	var i2 := Vector3(cx + iw * .5, cy + ih * .5, z1)
	var i3 := Vector3(cx - iw * .5, cy + ih * .5, z1)
	_b.face(o0, o1, i1, DARK_OAK, i0)
	_b.face(o1, o2, i2, rim, i1)
	_b.face(o2, o3, i3, field, i2)
	_b.face(o3, o0, i0, rim, i3)
	_b.face(i0, i1, i2, field, i3)


func _hole_lining(hole: Rect2, z_back: float, z_front: float, side_tint: Color,
		sill_tint: Color) -> void:
	var x0 := hole.position.x
	var x1 := hole.end.x
	var y0 := hole.position.y
	var y1 := hole.end.y
	_b.face(Vector3(x0, y0, z_front), Vector3(x0, y0, z_back),
		Vector3(x0, y1, z_back), side_tint, Vector3(x0, y1, z_front))
	_b.face(Vector3(x1, y0, z_back), Vector3(x1, y0, z_front),
		Vector3(x1, y1, z_front), side_tint, Vector3(x1, y1, z_back))
	_b.face(Vector3(x0, y0, z_front), Vector3(x1, y0, z_front),
		Vector3(x1, y0, z_back), sill_tint, Vector3(x0, y0, z_back))
	_b.face(Vector3(x0, y1, z_back), Vector3(x1, y1, z_back),
		Vector3(x1, y1, z_front), side_tint, Vector3(x0, y1, z_front))


func _bar_xy(target: RefCounted, a: Vector2, b: Vector2, z0: float, z1: float, width: float,
		tint: Color) -> void:
	var dir := (b - a).normalized()
	var perp := Vector2(-dir.y, dir.x) * (width * .5)
	var p0 := a - perp
	var p1 := b - perp
	var p2 := b + perp
	var p3 := a + perp
	target.face(Vector3(p0.x, p0.y, z1), Vector3(p1.x, p1.y, z1),
		Vector3(p2.x, p2.y, z1), tint, Vector3(p3.x, p3.y, z1))
	target.face(Vector3(p1.x, p1.y, z0), Vector3(p0.x, p0.y, z0),
		Vector3(p3.x, p3.y, z0), tint, Vector3(p2.x, p2.y, z0))
	target.face(Vector3(p0.x, p0.y, z0), Vector3(p1.x, p1.y, z0),
		Vector3(p1.x, p1.y, z1), DARK_OAK, Vector3(p0.x, p0.y, z1))
	target.face(Vector3(p2.x, p2.y, z0), Vector3(p3.x, p3.y, z0),
		Vector3(p3.x, p3.y, z1), DARK_OAK, Vector3(p2.x, p2.y, z1))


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
