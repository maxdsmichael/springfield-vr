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
		_reception()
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
			_frame(x,2.59,.041,width-.25,2.61,.022,BRASS)
			_frame(x,2.59,.019,width-.34,2.52,.027,WOOD)
			# Truncated corners inside the raised moulding.
			for s: int in [-1,1]:
				for t: int in [-1,1]:
					var p := Vector3(x+s*(width-.265)*.5,2.59+1.295*t,.042)
					_line(p-Vector3(.124*s,0,0),p-Vector3(0,.124*t,0),.018,BRASS)
	if low:
		_box((start+finish)/2,1.036,.032,finish-start,.115,.07,WALNUT)
		_box((start+finish)/2,1.093,.044,finish-start,.023,.085,BRASS)
	_box((start+finish)/2,4.12,.036,finish-start,.129,.095,WALNUT)
	_box((start+finish)/2,4.05,.058,finish-start,.025,.119,BRASS)
	_box((start+finish)/2,4.25,.057,finish-start,.145,.135,WOOD)


func _walls() -> void:
	# Work in each wall's own frame with local +Z always facing into the room.
	_b.frame = Transform3D(Basis.IDENTITY, Vector3(0,0,-10))
	for x: float in [.63,4.2,7.8,11.37]:
		_panels(x-.59,x+.59,1)
	for x: float in [4.2,7.8]:
		_bracket(x,2.49)
	_b.frame = Transform3D(Basis(Vector3.UP,PI/2),Vector3.ZERO)
	_panels(.13,2.95,2)
	_panels(3.2,6.86,2,false)
	_panels(6.86,9.87,2)
	_bracket(7.635,2.48)
	_b.frame = Transform3D(Basis(Vector3.UP,-PI/2),Vector3(12,0,-10))
	_panels(.13,2.75,2)
	_panels(2.75,5.67,2,true,false)
	_panels(5.67,6.85,1)
	# Leave a clear backing for the removable picture on the east wall.
	_panels(7.04,9.87,1,true,false)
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


# A plain paired sconce: two brass branches and ivory candles on a walnut plate.
func _bracket(x: float, y: float) -> void:
	var p := Vector3(x,y,.099)
	_oval(p,Vector3(.122,.243,.066),WALNUT)
	_oval(p+Vector3(0,0,.062),Vector3(.068,.156,.038),BRASS)
	for s: int in [-1,1]:
		var elbow := p+Vector3(.14*s,-.067,.163)
		_line(p,elbow,.041,BRASS)
		_line(elbow,elbow+Vector3.UP*.138,.028,BRASS)
		_oval(elbow+Vector3.UP*.136,Vector3(.091,.043,.093),BRASS)
		_oval(elbow+Vector3.UP*.243,Vector3(.066,.132,.065),IVORY)
		_oval(elbow+Vector3.UP*.381,Vector3(.034,.052,.034),LIGHT,8,4)


func _processional() -> void:
	for s: int in [-1,1]:
		# Carpet braid sits through the runner's top so neither face fights it.
		for dx: float in [.666,.718,.751]:
			_box(6+dx*s,.011,-3.475,.027 if dx == .718 else .009,.010,6.819,BRASS)
		for j in 17:
			var p := Vector3(6+s*.59,.0155,-.28-j*.39)
			_line(p-Vector3(0,0,.089),p+Vector3(.056*s,0,0),.009,BRASS)
			_line(p+Vector3(.056*s,0,0),p+Vector3(0,0,.089),.009,BRASS)
		var x := 6+s*1.825
		for z: float in [-3.345,-6.625]:
			for band: Array in [[.13,.26,.56,WALNUT],[.284,.046,.576,BRASS],
					[.365,.105,.51,WOOD],[3.87,.049,.492,BRASS],[3.96,.124,.518,WOOD],
					[4.065,.08,.594,BRASS],[4.206,.196,.626,WALNUT]]:
				_box(x,band[0],z,band[2],band[1],band[2],band[3])
			for side: int in [-1,1]:
				for u: float in [-.132,0,.132]:
					_box(x+u,2.117,z+side*.226,.038,3.31,.015,WALNUT)
					_box(x+side*.226,2.117,z+u,.015,3.31,.038,WALNUT)
		for z: float in [-4.95,-7.55]:
			_box(6,4.144,z+s*.094,11.94,.018,.023,BRASS)
		# The architrave runs column cap to column cap and lands on the ceiling
		# and the north wall, so nothing hangs loose overhead.
		_box(6+s*1.825,4.29,-6.555,.246,.22,6.77,WALNUT)
		_box(6+s*1.825,4.172,-6.555,.137,.02,6.77,BRASS)


func _desk() -> void:
	# The two pedestals open to the north. Keep their entire drawer travel clear.
	_box(6,.79,-7.09,3.46,.107,.053,PLUM)
	_box(6,.826,-7.057,3.47,.014,.027,BRASS)
	_box(6,.743,-7.164,3.29,.068,.244,PURPLE)
	for s: int in [-1,1]:
		_box(6+1.708*s,.79,-7.75,.032,.108,1.32,PLUM)
		_box(6+1.71*s,.825,-7.75,.038,.014,1.32,BRASS)
		_box(6+1.504*s,.38,-7.639,.012,.632,.585,PLUM)
		_box(6+1.518*s,.38,-7.639,.024,.552,.505,PURPLE)
	# One broad plum apron over a toe kick, with the measured row of six black
	# recessed panels across the front (S03E11).
	_box(6,.425,-7.283,3.08,.675,.062,PLUM)
	_box(6,.07,-7.25,3.14,.14,.11,SHADOW)
	for i in 6:
		var px := 4.85+.46*i
		_box(px,.45,-7.246,.37,.47,.016,INK)
		_frame(px,.45,-7.232,.43,.53,.044,PLUM)
	# A modest brass nameplate stands on the leather instead of the old front plaque.
	_box(6,.853,-7.32,.44,.03,.1,WALNUT)
	_box(6,.916,-7.33,.40,.1,.022,BRASS)
	_b.lettering("BURNS",Vector3(6,.916,-7.316),.3,.062,SHADOW)
	# Inlaid writing surface; his ivory papers and the ink well with its split
	# vane wait together at his left as he faces the door.
	_box(6.62,.846,-7.42,.30,.013,.215,IVORY)
	_box(6.655,.8555,-7.445,.26,.009,.19,IVORY)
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


# The anteroom's own signatures: a brass visitor rail along the reception
# counter, walnut caps over the records chests (clear of every drawer's
# travel) and a banded waiting table with a drip saucer under the aloe, so
# the storage and planter read as the plant's, not the mansion's.
func _reception() -> void:
	for px: float in [1.75,2.6,3.45]:
		_line(Vector3(px,.975,-2.54),Vector3(px,1.085,-2.54),.016,BRASS)
	_box(2.6,1.095,-2.54,1.86,.028,.028,BRASS)
	for mid: float in [4.575,5.425,6.275]:
		_box(.31,1.35,-mid,.66,.06,.81,WALNUT)
		_box(.315,1.384,-mid,.6,.016,.75,BRASS)
	_box(8.4,.505,-.3,.66,.05,.66,WALNUT)
	_box(8.4,.537,-.3,.63,.018,.63,BRASS)
	_oval(Vector3(8.4,.556,-.3),Vector3(.16,.012,.16),BRASS,14,4)


# Straight, sheer dark side panels under a walnut cornice: the window wall
# reads as the plant office, not the mansion's swagged stage drapes.
func _drapery() -> void:
	for x: float in [2.4,6,9.6]:
		_box(x,4.07,-9.80,2.34,.27,.06,WALNUT)
		_box(x,3.95,-9.795,2.36,.035,.075,BRASS)
		for side: int in [-1,1]:
			var end := x+side
			for fold in 5:
				var u := end+(fold-2)*.056
				_oval(Vector3(u,2.26,-9.85),Vector3(.05,1.69,.052),
						SHADOW if fold%2 else WINE,8,8)


# Only 10 mm separate the front of each pane from its crossbars. The view is
# layered through that gap, every overlapping sheet at least 1.1 mm from the
# next so nothing fights at a slant: sky, clouds, a far ridge, the low plant
# sheds, the pale cooling towers (the big pair framed by the middle window,
# straight behind the chair), their steam, a dark yard silhouette, and last
# the black muntin grid that turns each pane into one giant gridded window.
func _skyline() -> void:
	var glass: Array[float] = [2.4,6.0,9.6]
	for i in 3:
		var x: float = glass[i]
		for j in 12:
			var col := Color("cdeef4").lerp(Color("6fb0e6"),j/11.0)
			_b.panel(x,1+(j+.5)*2.8/12,-9.9285,1.56,2.8/12,col)
		var side := 1 if i == 1 else -1
		_cloud(x+.28*side,3.44-.08*i,.37,-9.9274)
		_cloud(x-.36*side,3.04+.1*i,.25,-9.9274)
		var prev := Vector3.ZERO
		for j in 25:
			var u := x-.78+1.56*j/24
			var h := 1.63+.11*sin(u*2.1+i)+.05*sin(u*5.3)
			var next := Vector3(u,h,-9.9274)
			if j:
				_b.face(Vector3(prev.x,1.2,prev.z),Vector3(next.x,1.2,next.z),
						next,Color("9db6cd"),prev)
			prev = next
		var start := x-.75
		for j in 10:
			var h := .33+.17*sin(i+2.62*j)+.04*(j%3)
			_b.panel(start+.075,1.06+h*.5,-9.9263,.15,h,Color("70879c"))
			start += .15
		if i == 1:
			_tower(x-.36,2.05,.42,-9.9252)
			_tower(x+.38,1.72,.37,-9.9241)
			_cloud(x-.30,3.28,.26,-9.9228,Color("eef5f5"))
			_cloud(x+.44,2.95,.22,-9.9228,Color("e6eff2"))
		else:
			_tower(x+.31*side,1.24,.25,-9.9252)
			_tower(x-.43*side,.98,.2,-9.9241)
			_cloud(x+.27*side,2.5,.18,-9.9228,Color("eef5f5"))
		_b.panel(x,1.07,-9.9219,1.56,.16,Color("38485f"))
		for k in 5:
			var h := .09+.09*((k+i)%2)
			_b.panel(x-.62+.31*k,1.145+h*.5,-9.9219,.09+.05*((k+i)%3),h-.01,Color("38485f"))
		_grid(x)


# The black muntin grid, flat and unlit between the crossbars and the view.
func _grid(x: float) -> void:
	for dx: float in [-.39,.39]:
		_b.box(Vector3(x+dx,2.4,-9.921),Vector3(.045,2.92,.0018),SHADOW)
	for dy: float in [1.68,3.11]:
		for s: int in [-1,1]:
			_b.box(Vector3(x+s*.19725,dy,-9.921),Vector3(.3405,.045,.0018),SHADOW)
			_b.box(Vector3(x+s*.60625,dy,-9.921),Vector3(.3875,.045,.0018),SHADOW)


func _cloud(x: float, y: float, w: float, z: float, col := Color("fff7e7")) -> void:
	var shapes: Array[PackedVector2Array] = []
	for puff: Array in [[-.51,.03,.48,.21],[-.14,.19,.36,.36],[.26,.104,.31,.274],[.62,.01,.364,.149]]:
		shapes.append(_ellipse(x+w*puff[0],y+w*puff[1],w*puff[2],w*puff[3],16))
	_silhouette(shapes,z,col)


func _ellipse(x: float,y: float,rx: float,ry: float,steps := 32) -> PackedVector2Array:
	var contour := PackedVector2Array()
	for j in steps:
		var t := TAU*j/steps
		contour.append(Vector2(x+rx*cos(t),y+ry*sin(t)))
	return contour


# Each successive shape overlaps the previous outline. Trace the combined
# edge once at boot, so the painted sky has only one face per colour layer.
func _silhouette(shapes: Array[PackedVector2Array],z: float,col: Color) -> void:
	var outline := shapes[0]
	for j in range(1,shapes.size()):
		outline = Geometry2D.merge_polygons(outline,shapes[j])[0]
	var indices := Geometry2D.triangulate_polygon(outline)
	for j in range(0,indices.size(),3):
		var a := outline[indices[j]]
		var b := outline[indices[j+1]]
		var c := outline[indices[j+2]]
		_b.face(Vector3(a.x,a.y,z),Vector3(b.x,b.y,z),Vector3(c.x,c.y,z),col)


# Hyperboloid cooling tower in cool pale blues, a sheer dark edge each side.
func _tower(x: float, height: float, width: float, z: float) -> void:
	var shades := ["3d5068","7e96ad","a9bfce","c9d8e0","cfdde2","b2c4d1","647d96","3d5068"]
	var divisions := [-1.0,-.925,-.8,-.58,-.24,.23,.72,.925,1.0]
	for j in 8:
		var y := 1+j*height/8
		var r := width*(.576+.81*pow(j/8.0-.721,2))
		var s := width*(.576+.81*pow((j+1)/8.0-.721,2))
		for k in 8:
			var left: float = divisions[k]
			var right: float = divisions[k+1]
			_b.face(Vector3(x+r*left,y,z),Vector3(x+r*right,y,z),
					Vector3(x+s*right,y+height/8,z),Color(shades[k]),
					Vector3(x+s*left,y+height/8,z))
	_b.panel(x,1+height-.00825,z+.0012,width*1.33,.0335,Color("41536b"))
	_b.panel(x,1+height+.01675,z+.0012,width*1.2,.0165,Color("d6e2e6"))
