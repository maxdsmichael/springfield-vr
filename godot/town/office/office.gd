# Interior trim only. The room owns all furniture, moving parts and contact surfaces.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const WOOD := Color("723a32")
const CHESTNUT := Color("9d5436")
const WALNUT := Color("522a31")
const SHADOW := Color("352034")
const GILT := Color("e8ad4b")
const BRASS := Color("ba7637")
const LIGHT := Color("ffe39a")
const RUBY := Color("ac2d40")
const SCARLET := Color("d5444a")
const WINE := Color("741f35")
const PURPLE := Color("784f79")
const PLUM := Color("523355")
const INK := Color("271d30")
const IVORY := Color("ffefd3")

var _b := Batch.new()


func setup(_app: Node, lots: Array) -> void:
	for lot: Dictionary in lots:
		if lot.id != "plant-office":
			continue
		# Local x runs east from the southwest corner, local -z runs north.
		var rect: Rect2 = lot.rect
		position = Vector3(rect.position.x, lot.floor, rect.end.y)
		_walls()
		_processional()
		_desk()
		_chairs()
		_drapery()
		_bake("Joinery", false)
		_skyline()
		_bake("Painted glass", true)
		_b = null
		return


func _bake(label: String, luminous: bool) -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .84
	if luminous:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_b.bake(self, label, mat, 42)
	_b = Batch.new()


func _box(x: float, y: float, z: float, w: float, h: float, d: float, color: Color) -> void:
	_b.box(Vector3(x,y,z), Vector3(w,h,d), color)


func _line(a: Vector3, b: Vector3, thickness: float, color: Color) -> void:
	var prev := _b.frame
	var axis := a.direction_to(b)
	var right := axis.cross(Vector3.BACK if absf(axis.z) < .98 else Vector3.RIGHT).normalized()
	var basis := Basis(right, axis, right.cross(axis))
	_b.frame = prev * Transform3D(basis, (a+b)*.5)
	_b.box(Vector3.ZERO, Vector3(thickness,a.distance_to(b),thickness), color)
	_b.frame = prev


# Ellipsoidal upholstery, finials and buttons. A closed ring of flat facets keeps
# the broad shadows readable against the dark velvet.
func _oval(at: Vector3, radii: Vector3, color: Color, sides := 10, bands := 6) -> void:
	var lower := at - Vector3.UP*radii.y
	for j in bands:
		var lo := (float(j)/bands-.5)*PI
		var hi := (float(j+1)/bands-.5)*PI
		var top := at + Vector3.UP*radii.y
		var a := at + radii * Vector3(cos(lo),sin(lo),0)
		var b := at + radii * Vector3(cos(hi),sin(hi),0)
		for i in range(1,sides+1):
			var t := i*TAU/sides
			var c := at + radii * Vector3(cos(t)*cos(hi),sin(hi),sin(t)*cos(hi))
			var d := at + radii * Vector3(cos(t)*cos(lo),sin(lo),sin(t)*cos(lo))
			if j == 0:
				_b.face(lower,b,c,color)
			elif j == bands-1:
				_b.face(a,top,d,color)
			else:
				_b.face(a,b,c,color,d)
			a = d
			b = c


func _frame(x: float, y: float, z: float, w: float, h: float, r: float, color: Color) -> void:
	for s: int in [-1,1]:
		_box(x+s*(w-r)*.5,y,z,r,h,r,color)
		_box(x,y+s*(h-r)*.5,z,w-2*r,r,r,color)


func _panels(start: float, finish: float, count: int, low := true, high := true) -> void:
	var width := (finish-start)/count
	for i in count:
		var x := start+(i+.5)*width
		if low:
			_b.panel(x,.568,.005,width-.1,.763,WOOD)
			_frame(x,.568,.019,width-.10,.763,.048,WALNUT)
			_frame(x,.568,.028,width-.21,.651,.015,BRASS)
		if high:
			_b.panel(x,2.59,.006,width-.16,2.69,CHESTNUT)
			_frame(x,2.59,.022,width-.12,2.74,.057,WALNUT)
			_frame(x,2.59,.041,width-.25,2.61,.022,GILT)
			_frame(x,2.59,.019,width-.34,2.52,.027,WOOD)
			# Truncated corners inside the raised moulding.
			for s: int in [-1,1]:
				for t: int in [-1,1]:
					var p := Vector3(x+s*(width-.265)*.5,2.59+1.295*t,.042)
					_line(p-Vector3(.124*s,0,0),p-Vector3(0,.124*t,0),.018,GILT)
	if low:
		_box((start+finish)/2,1.036,.032,finish-start,.115,.07,WALNUT)
		_box((start+finish)/2,1.093,.044,finish-start,.023,.085,BRASS)
	_box((start+finish)/2,4.12,.036,finish-start,.129,.095,WALNUT)
	_box((start+finish)/2,4.05,.058,finish-start,.025,.119,GILT)
	_box((start+finish)/2,4.25,.057,finish-start,.145,.135,WOOD)


func _walls() -> void:
	# Work in each wall's own frame with local +Z always facing into the room.
	_b.frame = Transform3D(Basis.IDENTITY, Vector3(0,0,-10))
	for x: float in [.63,4.2,7.8,11.37]:
		_panels(x-.59,x+.59,1)
	for x: float in [4.2,7.8]:
		_bracket(x,2.49)
	_b.frame = Transform3D(Basis(Vector3.UP,PI/2),Vector3.ZERO)
	_panels(.05,2.95,2)
	_panels(3.16,6.86,2,false)
	_panels(6.86,9.96,2)
	_bracket(7.635,2.48)
	_b.frame = Transform3D(Basis(Vector3.UP,-PI/2),Vector3(12,0,-10))
	_panels(.05,2.75,2)
	_panels(2.75,5.67,2,true,false)
	_panels(5.67,6.85,1)
	# Leave a clear backing for the removable picture on the east wall.
	_panels(7.04,9.96,1,true,false)
	_frame(1.5+7,1.6,.029,1.35,.99,.04,GILT)
	_bracket(2.075,2.48)
	_b.frame = Transform3D(Basis(Vector3.UP,PI),Vector3(12,0,0))
	_panels(.05,4.95,3,false)
	_panels(7.05,11.95,3,false)
	_box(6,2.43,.045,2.3,.19,.107,WALNUT)
	_box(6,2.535,.07,2.42,.035,.139,GILT)
	_box(6,2.87,.031,1.7,.425,.073,SHADOW)
	_frame(6,2.87,.075,1.7,.425,.021,BRASS)
	_b.lettering("SECTOR 7G",Vector3(6,2.87,.082),1.31,.165,LIGHT)
	# The approach and the reverse view of the portal use the same detailing.
	for back: bool in [false,true]:
		_b.frame = Transform3D(Basis(Vector3.UP,PI),Vector3(12,0,-3.12)) if back else Transform3D(Basis.IDENTITY,Vector3(0,0,-3))
		for x: float in [2,10]:
			_panels(x-1.94,x+1.94,2)
			_bracket(x,2.47)
	_b.frame = Transform3D.IDENTITY


# Two polished brass branches and porcelain finials on a diamond-shaped plate.
func _bracket(x: float, y: float) -> void:
	var p := Vector3(x,y,.099)
	_oval(p,Vector3(.122,.243,.066),BRASS)
	_oval(p+Vector3(0,0,.062),Vector3(.068,.156,.038),GILT)
	for s: int in [-1,1]:
		var elbow := p+Vector3(.14*s,-.067,.163)
		_line(p,elbow,.041,BRASS)
		_line(elbow,elbow+Vector3.UP*.138,.028,GILT)
		_oval(elbow+Vector3.UP*.136,Vector3(.091,.043,.093),GILT)
		_oval(elbow+Vector3.UP*.243,Vector3(.066,.132,.065),IVORY)
		_oval(elbow+Vector3.UP*.381,Vector3(.03,.033,.03),BRASS,8,4)


func _processional() -> void:
	for s: int in [-1,1]:
		for dx: float in [.666,.718,.751]:
			_box(6+dx*s,.015,-3.475,.027 if dx == .718 else .009,.004,6.819,GILT)
		for j in 17:
			var p := Vector3(6+s*.59,.016,-.28-j*.39)
			_line(p-Vector3(0,0,.089),p+Vector3(.056*s,0,0),.009,BRASS)
			_line(p+Vector3(.056*s,0,0),p+Vector3(0,0,.089),.009,BRASS)
		var x := 6+s*1.825
		for z: float in [-3.345,-6.625]:
			for band: Array in [[.13,.26,.56,WALNUT],[.284,.046,.576,BRASS],
					[.365,.105,.51,WOOD],[3.87,.049,.492,GILT],[3.96,.124,.518,WOOD],
					[4.065,.08,.594,BRASS],[4.206,.196,.626,WALNUT]]:
				_box(x,band[0],z,band[2],band[1],band[2],band[3])
			for side: int in [-1,1]:
				for u: float in [-.132,0,.132]:
					_box(x+u,2.117,z+side*.226,.038,3.31,.015,BRASS)
					_box(x+side*.226,2.117,z+u,.015,3.31,.038,BRASS)
		for z: float in [-4.95,-7.55]:
			_box(6,4.144,z+s*.094,11.94,.018,.023,BRASS)
		_box(6+s*1.825,4.242,-6.525,.246,.22,6.71,WALNUT)
		_box(6+s*1.825,4.124,-6.525,.137,.02,6.71,BRASS)


func _desk() -> void:
	# The two pedestals open to the north. Keep their entire drawer travel clear.
	_box(6,.79,-7.09,3.46,.107,.053,PLUM)
	_box(6,.826,-7.057,3.47,.014,.027,GILT)
	_box(6,.743,-7.164,3.29,.068,.244,PURPLE)
	for s: int in [-1,1]:
		_box(6+1.708*s,.79,-7.75,.032,.108,1.32,PLUM)
		_box(6+1.71*s,.825,-7.75,.038,.014,1.32,GILT)
		_box(6+1.504*s,.38,-7.639,.012,.632,.585,PLUM)
		_box(6+1.518*s,.38,-7.639,.024,.552,.505,PURPLE)
		for off: float in [-.409,.409]:
			_box(6+s+off,.386,-7.27,.071,.659,.069,PLUM)
			_box(6+s+off,.386,-7.231,.013,.632,.014,BRASS)
		_box(6+s,.081,-7.26,1.015,.103,.094,PLUM)
		_box(6+s,.398,-7.274,.719,.554,.061,INK)
		_frame(6+s,.398,-7.227,.723,.561,.048,PURPLE)
		_frame(6+s,.398,-7.204,.653,.491,.014,BRASS)
		_box(6+s,.398,-7.228,.548,.378,.039,PLUM)
		_oval(Vector3(6+s,.402,-7.2),Vector3(.065,.065,.035),GILT)
	_box(6,.436,-7.24,.99,.609,.051,PLUM)
	_frame(6,.433,-7.202,.887,.509,.025,BRASS)
	_box(6,.433,-7.187,.757,.357,.039,INK)
	_box(6,.435,-7.149,.407,.15,.037,BRASS)
	_b.lettering("BURNS",Vector3(6,.435,-7.125),.346,.082,SHADOW)
	# Inlaid writing surface and an ink well with a split vane.
	for s: int in [-1,1]:
		_box(6+s*1.472,.842,-7.75,.01,.003,1.03,BRASS)
		_box(6,.842,-7.75+s*.51,2.949,.003,.01,BRASS)
	var base := Vector3(6.998,.852,-7.52)
	_b.box(base,Vector3(.325,.024,.214),SHADOW)
	_b.box(base+Vector3.UP*.017,Vector3(.309,.012,.187),GILT)
	_oval(base+Vector3.UP*.065,Vector3(.071,.062,.068),INK)
	_b.box(base+Vector3.UP*.122,Vector3(.094,.022,.093),BRASS)
	_b.box(base+Vector3.UP*.135,Vector3(.072,.01,.072),INK)
	var root := base+Vector3.UP*.127
	var stem := Vector3(.21,.376,-.066)
	_line(root,root+stem,.009,LIGHT)
	for i in 18:
		var u := .22+.039*i
		var w := .072*sin((u-.18)*PI/.82)
		var a := root+stem*u
		var b := root+stem*(u+.036)
		for side: int in [-1,1]:
			var tip := Vector3(w*side,.04-w*.44*side,0)
			var shade := IVORY if side == -1 else Color("d69c66")
			_b.face(a,b,b+tip*.93,shade,a+tip)
			_b.face(a,a+tip,b+tip*.93,shade,b)


func _chairs() -> void:
	# Bulging leather between recessed diamond stitches. Keep the back far
	# enough behind the desk-eye camera that the front of the view stays clear.
	_oval(Vector3(6,1.816,-9.18),Vector3(.46,.323,.108),WINE,20,10)
	_oval(Vector3(6,1.796,-9.126),Vector3(.412,.29,.094),RUBY,18,8)
	for s: int in [-1,1]:
		_oval(Vector3(6+s*.38,2.067,-9.19),Vector3(.078,.081,.077),GILT)
		_oval(Vector3(6+s*.419,1.205,-9.073),Vector3(.059,.735,.072),RUBY,12,10)
		_oval(Vector3(6+s*.389,.747,-8.797),Vector3(.067,.067,.283),RUBY)
		_box(6+s*.39,.594,-8.61,.065,.266,.071,BRASS)
		_box(6+s*.39,.696,-8.8,.097,.046,.577,WALNUT)
	_oval(Vector3(6,.553,-8.757),Vector3(.417,.068,.256),SCARLET,16,6)
	for row in 36:
		for col in 24:
			var a := _tuft(col,row)
			var b := _tuft(col+1,row)
			var c := _tuft(col+1,row+1)
			var d := _tuft(col,row+1)
			var shade := RUBY.lerp(SCARLET,clampf(((a.z+b.z+c.z+d.z)*.25+9.086)*19,0,1))
			_b.face(a,b,c,shade)
			_b.face(a,c,d,shade)
	for row in 9:
		for col in 6:
			if (row+col)%2 != 0:
				continue
			var at := _tuft(2+col*4,2+row*4)
			_oval(at,Vector3(.013,.013,.012),WINE,8,4)
	for x: float in [3.8,8.2]:
		_oval(Vector3(x,.446,-5.89),Vector3(.305,.061,.301),RUBY)
		_oval(Vector3(x,.997,-5.527),Vector3(.302,.131,.081),RUBY)
		_frame(x,.774,-5.438,.537,.477,.017,BRASS)
		for dx: float in [-.2,0,.2]:
			_oval(Vector3(x+dx,.827,-5.424),Vector3(.021,.021,.013),GILT,8,4)


func _tuft(i: int, j: int) -> Vector3:
	var u := float(i)/24
	var v := float(j)/36
	var crown := .19*sin(PI*u)*v
	var puff := absf(sin((i+j-4)*PI/8)*sin((i-j)*PI/8))
	var depth := .016*sin(PI*u)+.021*puff
	return Vector3(5.594+u*.812,.582+v*1.291+crown,-9.085+depth)


func _drapery() -> void:
	for x: float in [2.4,6,9.6]:
		_box(x,4.182,-9.803,2.316,.061,.085,BRASS)
		_box(x,4.215,-9.792,2.37,.028,.088,GILT)
		for side: int in [-1,1]:
			var end := x+side*.97
			for fold in 4:
				var u := end+(fold-1.5)*.062
				_oval(Vector3(u,2.298,-9.845),Vector3(.043,1.689,.048),
						SCARLET if fold%2 else WINE,8,8)
			_box(end,1.644,-9.808,.284,.108,.087,BRASS)
			_box(end,1.668,-9.756,.297,.022,.022,LIGHT)
			_oval(Vector3(end,1.624,-9.76),Vector3(.054,.064,.035),GILT)
			_line(Vector3(end,1.603,-9.752),Vector3(end,1.425,-9.751),.019,BRASS)
			_oval(Vector3(end,1.398,-9.751),Vector3(.037,.089,.036),GILT)
			_box(x+side*.792,2.393,-9.891,.021,2.93,.034,BRASS)
			_oval(Vector3(x+side*1.198,4.18,-9.805),Vector3(.06,.063,.061),GILT)
		for j in 3:
			var mid := x+(j-1)*.72
			for i in 12:
				var a := Vector3(mid-.36+.06*i,3.983-.134*sin(PI*i/12),-9.787)
				var b := Vector3(mid-.36+.06*(i+1),3.983-.134*sin(PI*(i+1)/12),-9.787)
				_b.face(a,b,Vector3(b.x,4.117,b.z),RUBY,Vector3(a.x,4.117,a.z))
				_line(a,b,.019,GILT)


# Only 10 mm separate the front of each pane from its crossbars. Keep the
# panorama inside that gap, including the dark edge along each tower.
func _skyline() -> void:
	var glass := [2.4,6.0,9.6]
	for i in 3:
		var x: float = glass[i]
		for j in 12:
			var col := Color("b8e6ed").lerp(Color("72b9ec"),j/11.0)
			_b.panel(x,1+(j+.5)*2.8/12,-9.929,1.5,2.8/12,col)
		var side := 1 if i == 1 else -1
		_cloud(x+.28*side,3.408-.09*i,.406)
		_cloud(x-.38*side,2.931+.12*i,.273)
		var start := x-.75
		for j in 10:
			var h := .208+.178*sin(i+2.62*j)+.029*(j%3)
			_b.panel(start+.075,1+h*.5,-9.926,.15,h,Color("7698ad"))
			start += .15
		if i == 1:
			_tower(x-.411,1.39,.307)
			_tower(x+.385,1.106,.291)
		else:
			_tower(x+(.282 if i == 0 else -.282),1.832,.394)
			_tower(x+(-.431 if i == 0 else .431),1.113,.256)
		_b.panel(x,1.058,-9.921,1.5,.116,Color("46566f"))


func _cloud(x: float, y: float, w: float) -> void:
	for puff: Array in [[-.51,.03,.48,.21],[-.14,.19,.36,.36],[.26,.104,.31,.274],[.62,.01,.364,.149]]:
		var center := Vector3(x+w*puff[0],y+w*puff[1],-9.9275)
		var a := center + Vector3.RIGHT*w*float(puff[2])
		for j in range(1,17):
			var t := TAU*j/16
			var b := center+Vector3(w*puff[2]*cos(t),w*puff[3]*sin(t),0)
			_b.face(center,a,b,Color("fff7e7"))
			a = b


func _tower(x: float, height: float, width: float) -> void:
	var shades := ["43546a","707e90","8896a7","9da9b5","adb9bb","8b99ab","636e86","43546a"]
	var divisions := [-1.0,-.925,-.8,-.58,-.24,.23,.72,.925,1.0]
	for j in 8:
		var y := 1+j*height/8
		var r := width*(.576+.81*pow(j/8.0-.721,2))
		var s := width*(.576+.81*pow((j+1)/8.0-.721,2))
		for k in 8:
			var left: float = divisions[k]
			var right: float = divisions[k+1]
			_b.face(Vector3(x+r*left,y,-9.924),Vector3(x+r*right,y,-9.924),
					Vector3(x+s*right,y+height/8,-9.924),Color(shades[k]),
					Vector3(x+s*left,y+height/8,-9.924))
	_b.panel(x,1+height,-9.922,width*1.39,.056,Color("45526a"))
	_b.panel(x,1+height+.019,-9.921,width*1.26,.016,Color("c4c8cc"))
