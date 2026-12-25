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
const OXBLOOD := Color("4d2029")
const CORDOVAN := Color("921539")
const BOTTLE := Color("13433f")
# What each colour is painted on (docs/materials.md). One red is leather here and cloth there, so some pieces have
# a table of their own.
const MADE := {OXBLOOD: "mahogany", WOOD: "mahogany", CHESTNUT: "mahogany", WALNUT: "mahogany", SHADOW: "mahogany",
		GILT: "brass", BRASS: "brass", IVORY: "linen", LIGHT: "linen"}
const MADE_BRAID := {BRASS: "carpet"}
const MADE_DESK := {PLUM: "mahogany", PURPLE: "mahogany", INK: "mahogany", SHADOW: "mahogany", WALNUT: "mahogany",
		BRASS: "brass", IVORY: "paper"}
const MADE_INKWELL := {SHADOW: "mahogany", GILT: "brass", BRASS: "brass", INK: "glass"}
const MADE_THRONE := {CORDOVAN: "leather", WINE: "leather", RUBY: "leather", SCARLET: "leather", WALNUT: "mahogany", GILT: "brass", BRASS: "brass"}
const MADE_GUEST := {RUBY: "velvet", GILT: "brass", BRASS: "brass", WALNUT: "mahogany"}
const MADE_DRAPES := {BOTTLE: "velvet", WALNUT: "mahogany", BRASS: "brass"}
const OfficeSolids := preload("res://town/exteriors/solids.gd")
const PlantWorks := preload("res://town/works/works.gd")    # its mouldings, lids and sheets of cloth and paper

var _b := Batch.new()
var _office: OfficeSolids       # the same batch as _b, with the round parts. The houses that borrow this script have none.
var _office_sconce: OfficeSolids
var _corners := []    # where the wall that is being panelled meets the next ones


func setup(_app: Node, lots: Array) -> void:
	for lot: Dictionary in lots:
		if lot.id != "plant-office":
			continue
		# Local x runs east from the southwest corner, local -z runs north.
		var rect: Rect2 = lot.rect
		position = Vector3(rect.position.x, lot.floor, rect.end.y)
		_office = OfficeSolids.new()
		_b = _office
		_b.made = MADE
		_walls()
		_processional()
		_desk()
		_chairs()
		_b.made = MADE
		_reception()
		_drapery()
		_b.made = {SHADOW: "painted_wood"}
		for x: float in [2.4, 6.0, 9.6]:
			_grid(x)
		_bake("Joinery", false)
		_b = null
		_office = null
		return


# A moulding of one section, run along the wall from one x to the other.
func _moulding_run(from: float, to: float, y: float, section: Array, color: Color) -> void:
	PlantWorks.run(_office, PackedVector3Array([Vector3(from, y, 0), Vector3(to, y, 0)]), Vector3.BACK, section, color)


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


# A thin bead breaks up into glints three steps away. So the rolls here are broad and the brass is a flat, slightly
# domed strip.
func _panels(start: float, finish: float, count: int, low := true, high := true) -> void:
	var width := (finish-start)/count
	for i in count:
		var x := start+(i+.5)*width
		if low:
			PlantWorks.mould(_office, Vector3(x,.568,0), Vector2(width-.1,.763), 0, [WALNUT, Vector2(0,0), Vector2(0,.031), Vector2(-.01,.0375),
					Vector2(-.021,.0395), Vector2(-.032,.0365), Vector2(-.042,.028), Vector2(-.05,.014), Vector2(-.055,.014),
					BRASS, Vector2(-.055,.0205), Vector2(-.063,.0225), Vector2(-.071,.0205), Vector2(-.071,.012),
					OXBLOOD, Vector2(-.085,.012), Vector2(-.115,.024), Vector2(-9,.024)])
		if high:
			# A raised fillet with cut corners lies in the hollow, and the field inside it is cut to match.
			PlantWorks.mould(_office, Vector3(x,2.59,0), Vector2(width-.12,2.74), .0001, [WALNUT, Vector2(0,0), Vector2(0,.036), Vector2(-.011,.0435),
					Vector2(-.024,.046), Vector2(-.037,.043), Vector2(-.049,.033), Vector2(-.058,.012),
					WOOD, Vector3(-.11,.012,.098), Vector3(-.11,.021,.098), Vector3(-.1235,.0245,.09), Vector3(-.137,.021,.082),
					Vector3(-.137,.006,.082), OXBLOOD, Vector2(-9,.006)], 1)
			PlantWorks.mould(_office, Vector3(x,2.59,.004), Vector2(width-.25,2.61), .124, [CHESTNUT, Vector2(0,0), Vector2(0,.038), Vector3(-.01,.0405,.118),
					Vector3(-.02,.038,.112), Vector3(-.02,0,.112)], 1)
	# The rails run on into a corner of the room, where those of the next wall meet them.
	var from := start
	var to := finish
	for corner: float in _corners:
		if absf(corner-start) < .14:
			from = corner
		if absf(corner-finish) < .14:
			to = corner
	if low:
		_moulding_run(from, to, 1.036, [Vector2(0,.0575), Vector2(.067,.0575), Vector2(.067,.02), Vector2(.0488,.0147), Vector2(.0335,.0045),
				Vector2(.0236,-.0104), Vector2(.02,-.028), Vector2(.02,-.0575), Vector2(0,-.0575)], WALNUT)
		_moulding_run(from, to, 1.0945, [Vector2(0,.0115), Vector2(.0845,.0115), Vector2(.0868,.006), Vector2(.0875,0), Vector2(.0868,-.006),
				Vector2(.0845,-.0115), Vector2(0,-.0115)], BRASS)
	_moulding_run(from, to, 4.12, [Vector2(0,.0645), Vector2(.0835,.0645), Vector2(.0835,-.0645), Vector2(0,-.0645)], WALNUT)
	_moulding_run(from, to, 4.05, [Vector2(0,.0125), Vector2(.1155,.0125), Vector2(.118,.006), Vector2(.1187,0), Vector2(.118,-.006),
			Vector2(.1155,-.0125), Vector2(0,-.0125)], BRASS)
	_moulding_run(from, to, 4.25, [Vector2(0,.0725), Vector2(.1245,.0725), Vector2(.1245,.05), Vector2(.112,.036), Vector2(.101,.014),
			Vector2(.0945,-.012), Vector2(.092,-.04), Vector2(.092,-.0725), Vector2(0,-.0725)], WOOD)


func _walls() -> void:
	# Work in each wall's own frame with local +Z always facing into the room.
	_b.frame = Transform3D(Basis.IDENTITY, Vector3(0,0,-10))
	_corners = [0.0, 12.0]
	for x: float in [.63,4.2,7.8,11.37]:
		_panels(x-.59,x+.59,1)
	for x: float in [4.2,7.8]:
		_bracket(x,2.49)
	_b.frame = Transform3D(Basis(Vector3.UP,PI/2),Vector3.ZERO)
	_corners = [0.0, 3.0, 3.12, 10.0]
	_panels(.13,2.95,2)
	_panels(3.2,6.86,2,false,false)
	_watch_wall()
	_panels(6.86,9.87,2)
	_bracket(7.635,2.48)
	_b.frame = Transform3D(Basis(Vector3.UP,-PI/2),Vector3(12,0,-10))
	_corners = [0.0, 6.88, 7.0, 10.0]
	_panels(.13,2.75,2)
	_panels(2.75,5.67,2,true,false)
	_panels(5.67,6.85,1)
	# Leave a clear backing for the removable picture on the east wall.
	_panels(7.04,9.87,1,true,false)
	PlantWorks.mould(_office, Vector3(1.5+7,1.6,0), Vector2(1.35,.99), 0, [GILT, Vector2(0,0), Vector2(0,.03), Vector2(-.003,.041), Vector2(-.01,.047),
			Vector2(-.018,.046), Vector2(-.025,.038), Vector2(-.029,.03), Vector2(-.034,.03), Vector2(-.038,.024), Vector2(-.04,.012), Vector2(-.04,0)])
	_bracket(2.075,2.48)
	_b.frame = Transform3D(Basis(Vector3.UP,PI),Vector3(12,0,0))
	_corners = [0.0, 12.0]
	_panels(.05,4.95,3,false)
	_panels(7.05,11.95,3,false)
	PlantWorks.mould(_office, Vector3(6,2.43,0), Vector2(2.3,.19), 0, [WALNUT, Vector2(0,0), Vector2(0,.072), Vector2(-.006,.086), Vector2(-.018,.095),
			Vector2(-.035,.0985), Vector2(-9,.0985)])
	PlantWorks.mould(_office, Vector3(6,2.535,0), Vector2(2.42,.035), .006, [GILT, Vector2(0,0), Vector2(0,.122), Vector2(-.004,.134), Vector2(-.012,.1395),
			Vector2(-9,.1395)])
	_fanlight()
	# The approach and the reverse view of the portal use the same detailing.
	for back: bool in [false,true]:
		_b.frame = Transform3D(Basis(Vector3.UP,PI),Vector3(12,0,-3.12)) if back else Transform3D(Basis.IDENTITY,Vector3(0,0,-3))
		for x: float in [2,10]:
			_panels(x-1.94,x+1.94,2)
			_bracket(x,2.47)
	_b.frame = Transform3D.IDENTITY


# The old closed-circuit sets sit in a library built out over the filing
# chests. The channels are miniature drawings in the joinery mesh. No extra
# cameras, render targets or per-frame updates for a room across town.
func _watch_wall() -> void:
	var b := _office
	var saved := b.frame
	var wall := saved*Transform3D(Basis.IDENTITY,Vector3(5.04,1.4,0))
	b.frame = wall
	_box(0,1.27,.06,3.57,2.54,.12,SHADOW)
	for side: int in [-1,1]:
		_box(side*1.755,1.27,.245,.082,2.54,.347,WALNUT)
		_box(side*1.174,.976,.251,.078,1.95,.355,WOOD)
		_box(side*1.755,1.27,.425,.039,2.53,.028,CHESTNUT)
		for row in 4:
			var y := .083+row*.454
			_box(side*1.466,y,.255,.503,.044,.344,WOOD)
			if row == 1+side:
				_ledgers(side*1.466,y+.022,side)
			else:
				_spines(side*1.466,y+.022,6,row*3+side*5)
	for y: float in [.056,1.9,2.476]:
		_box(0,y,.276,3.62,.083,.383,WOOD)
		_box(0,y+.02,.471,3.642,.035,.034,CHESTNUT)
		_box(0,y-.024,.47,3.626,.016,.024,WALNUT)
	_spines(0,1.942,41,5)
	for row in 3:
		for col in 3:
			b.frame = wall*Transform3D(Basis.IDENTITY,Vector3((col-1)*.754,1.561-row*.578,.245))
			_tube(row*3+col)
	b.frame = saved
	b.made = MADE


# Slightly mixed heights and widths with grouped volumes of the same edition.
func _spines(x: float, y: float, count: int, offset: int) -> void:
	var jackets := [Color("4a6575"),OXBLOOD,Color("a84e30"),BOTTLE,PLUM,Color("6b3533"),Color("243451")]
	var unit := (.496 if count == 6 else 3.39)/count
	var edge := x-unit*count*.5
	var editions := [1,1,1,6,0,4,3,3,3,3,5,2,0,0,4,3,2,2,1,6,6,4,2,5,5,5,5,1,2,6,3]
	for i in count:
		var key := absi(i+offset)
		var right := x+unit*(i+1-count*.5)+(.01*sin(key*2.5) if i+1 < count else 0.0)
		var series: int = editions[key%editions.size()]
		var tint: Color = jackets[series]
		var h := .311+.012*series+.008*sin(key)+(.061 if count > 6 else 0.0)
		var z := .387+.009*cos(key*2.1)
		var w := right-edge-.004
		var mid := (right+edge)*.5
		_box(mid,y+h*.5,z-.121,w,h,.242,tint)
		for k: float in [.04,h-.033]:
			_b.panel(mid,y+k,z+.003,w-.008,.009,BRASS)
		_b.panel(mid,y+h-.096,z+.004,w-.012,.063,WALNUT)
		_b.panel(mid,y+h-.09,z+.006,w-.021,.008,LIGHT)
		edge = right


# The large ledgers fit lying flat. Their pages show between the bindings.
func _ledgers(x: float, y: float, side: int) -> void:
	var bindings := [OXBLOOD,BOTTLE,PLUM,WOOD]
	for i in (3 if side < 0 else 4):
		var at := x+side*(.017 if i%2 else -.013)
		var base := y+.082*i
		var w := .407-.019*i
		var tint: Color = bindings[i]
		for height: float in [.005,.077]:
			_box(at,base+height,.265,w,.01,.25,tint)
		_box(at,base+.041,.265,w-.033,.072,.222,Color("e3bb82"))
		_box(at+side*(w*.5-.006),base+.041,.265,.012,.072,.25,tint)


func _tube(channel: int) -> void:
	var b := _office
	var steel := Color("505469")
	var phosphor := [Color("337052"),Color("899ac4"),Color("2a464e"),Color("a5c1bc"),Color("c8ac66"),
			Color("4e759f"),Color("48616d"),Color("827da0"),Color("263943")]
	b.made = {INK:"dull_plastic",steel:"painted_metal"}
	PlantWorks.mould(b,Vector3.ZERO,Vector2(.75,.574),.019,[INK,Vector2(0,-.13),Vector2(0,.17),steel,
			Vector2(-.013,.183),Vector2(-.026,.183),INK,Vector2(-.035,.17),Vector2(-9,.17)],2)
	PlantWorks.mould(b,Vector3(-.018,0,.173),Vector2(.66,.507),.098,[INK,Vector2(0,0),steel,
			Vector2(-.009,.011),phosphor[channel],Vector2(-.024,.021),Vector2(-.045,.024),Vector2(-9,.024)],4)
	for y: float in [-.17,-.095]:
		b.turn(Vector3(.337,y,.173),Vector3.BACK,[steel,Vector2(.025,0),Vector2(.025,.027),INK,Vector2(.021,.032),Vector2(0,.032)],10)
		b.panel(.337,y+.007,.208,.006,.024,IVORY)
	b.panel(.337,.008,.178,.023,.012,SCARLET)
	for i in 6:
		b.panel(.337,.08+i*.02,.177,.039,.006,steel)
	b.frame.origin += b.frame.basis*Vector3(-.018,0,.197)
	b.made = {}
	_channel(channel)
	# A pair of short highlights following the bevel of the curved glass.
	for i in 2:
		PlantWorks.stroke(b,Vector3(-.256+i*.044,.127,.019),-.53,0,.076,.012 if i else .03,.009,Color("aad4ce"))


func _channel(index: int) -> void:
	var b := _office
	var glow := Color("b9ffa3")
	match index:
		0: # The employee who should be monitoring the plant is playing patience.
			for i in 6:
				var x := -.224+i*.089
				for j in (i%4)+1:
					b.panel(x,-.033-j*.031,.002+j*.002,.072,.091,Color("8b343c"))
					b.panel(x,-.033-j*.031,.003+j*.002,.055,.074,Color("dd7361"))
				if i > 1:
					b.panel(x,.132,.003,.074,.102,IVORY)
					PlantWorks.stroke(b,Vector3(x,.132,.005),PI/4,-.016,.016,.032,.032,INK if i%2 else RUBY)
		1: # A paired silhouette from the cooling pond.
			b.panel(0,-.131,.002,.588,.09,BOTTLE)
			for side: int in [-1,1]:
				var axis := Vector3(side*.115,0,.004)
				PlantWorks.stroke(b,axis,0,-.118,.03,.206,.107,SHADOW)
				PlantWorks.stroke(b,axis,0,.03,.135,.107,.139,SHADOW)
				PlantWorks.stroke(b,axis+Vector3.BACK*.002,0,.093,.129,.14,.15,RUBY)
				PlantWorks.stroke(b,axis+Vector3.BACK*.002,0,-.113,.026,.09,.036,Color("ada6b6"))
		2: # The reactor trace.
			for i in range(-4,5):
				b.panel(i*.057,0,.002,.003,.36,Color("4a7871"))
			for i in range(-3,4):
				b.panel(0,i*.055,.003,.542,.003,Color("4a7871"))
			var trace := PackedVector3Array()
			for i in 44:
				trace.append(Vector3(-.267+i*.0124,.12*sin(i*.462)*cos(i*.146),.01))
			b.pipe(trace,.006,.006,glow,4)
		3: # Hallway camera looking into the lift.
			b.panel(.038,-.015,.002,.272,.307,INK)
			for s: int in [-1,1]:
				b.panel(.038+.056*s,-.018,.004,.106,.267,Color("68848a"))
				PlantWorks.stroke(b,Vector3(.038+.08*s,-.141,.006),s*1.09,-.098,0,.011,.011,INK)
			b.panel(.038,.131,.005,.081,.018,LIGHT)
			b.panel(-.139,-.026,.005,.027,.053,INK)
		4: # Radiation warning on the center set.
			b.turn(Vector3.BACK*.003,Vector3.BACK,[INK,Vector2(.038,0),Vector2(0,0)],12)
			for sector in 3:
				for i in 6:
					var angle := sector*TAU/3+i*PI/18
					var a := Vector3.RIGHT.rotated(Vector3.BACK,angle)
					var c := Vector3.RIGHT.rotated(Vector3.BACK,angle+PI/18)
					var z := Vector3.BACK*.003
					b.face(z+a*.055,z+a*.171,z+c*.171,INK,z+c*.055)
		5: # Stock ticker.
			var last := Vector3(-.246,-.098,.007)
			for i in 10:
				var h := .038+.021*i+.021*(i%2)
				b.panel(last.x,-.163+h*.5,.003,.036,h,Color("293960"))
				var next := Vector3(last.x+.048,last.y+(.076 if i%2==0 else -.026),last.z)
				b.strut(last,next,.006,LIGHT,5)
				last = next
		6: # Closed circuit test pattern.
			var bars := [IVORY,LIGHT,Color("6ee0de"),glow,PURPLE,SCARLET,Color("343e87")]
			for i in 7:
				b.panel((i-3)*.08,.032,.003,.08,.301,bars[i])
			b.panel(0,-.15,.003,.524,.061,INK)
		7: # The factory clock.
			b.turn(Vector3.BACK*.002,Vector3.BACK,[INK,Vector2(.194,0),Vector2(.173,0),IVORY,Vector2(0,0)],32)
			for hour in 12:
				PlantWorks.stroke(b,Vector3.BACK*.005,hour*PI/6,.131,.16,.012,.012,INK)
			PlantWorks.stroke(b,Vector3.BACK*.006,1.12,-.02,.101,.018,.012,INK)
			PlantWorks.stroke(b,Vector3.BACK*.008,-.56,-.026,.145,.012,.006,INK)
		8:
			b.panel(0,0,.005,.166,.114,INK)
			b.lettering("7G",Vector3.BACK*.008,.124,.085,glow)


# A semicircular glazed transom over the doors, with radial muntins.
# The original wall and door frame take the entire load.
func _fanlight() -> void:
	var center := Vector3(6,2.53,.064)
	var arch := PackedVector3Array()
	var previous := center+Vector3.RIGHT
	for i in 33:
		var angle := i*PI/32
		var ray := Vector3(cos(angle),sin(angle),0)
		arch.push_back(center+ray*1.064)
		if i:
			_b.face(center,previous,center+ray,Color("598c91") if i <= 8 or i > 24 else Color("84bbbd"))
		previous = center+ray
		if i in [8,24]:
			_line(center,center+ray*1.015,.052,WALNUT)
	_office.pipe(arch,.093,.093,WALNUT,10)
	_office.pipe(Transform3D(Basis.IDENTITY,Vector3.BACK*.091)*arch,.014,.014,CHESTNUT,6)
	_office.turn(center,Vector3.BACK,[WALNUT,Vector2(.141,0),Vector2(.141,.058),Vector2(.125,.076),
			BRASS,Vector2(.084,.076),Vector2(.061,.096),Vector2(0,.096)],16)


# One pleated silk lamp on each pier.
func _bracket(x: float, y: float) -> void:
	if not _office_sconce:
		_office_sconce = _draw_bracket()
	_office_sconce.stamp(_b, Transform3D(Basis.IDENTITY,Vector3(x,y,0)))


func _draw_bracket() -> OfficeSolids:
	var b := OfficeSolids.new()
	b.made = MADE
	b.sweep(PackedVector3Array([Vector3.ZERO,Vector3.BACK]), [WALNUT, Vector2(.202,0), Vector2(.202,.06),
			Vector2(.176,.075), BRASS, Vector2(.151,.075), Vector2(.135,.093), Vector2(.085,.088), Vector2(0,.124)], 20, Vector2(.52,1), Vector3.RIGHT)
	b.pipe(OfficeSolids.flow([Vector3(0,-.032,.09),Vector3(0,-.094,.164),Vector3(0,-.084,.258),Vector3(0,.006,.282)],4),.02,.015,BRASS,8)
	var stem := Vector3(0,0,.282)
	b.turn(stem,Vector3.UP,[BRASS, Vector2(0,-.187),Vector2(.026,-.155),Vector2(.019,-.121),
			Vector2(.016,-.06),Vector2(.061,-.021),Vector2(.063,.003),Vector2(.038,.033),Vector2(.104,.067),
			GILT,Vector2(.157,.067),Vector2(.157,.083),Vector2(.139,.085),Vector2(0,.089)],16)
	var folds: Array[PackedVector3Array] = []
	for layer: Vector2 in [Vector2(.156,.08),Vector2(.118,.212),Vector2(.086,.406)]:
		var loop := PackedVector3Array()
		for i in 32:
			var radius := layer.x-(i%2)*.015
			loop.append(stem+Vector3(radius*cos(i*PI/16),layer.y,-radius*sin(i*PI/16)))
		folds.append(loop)
	b.skin(folds,PackedColorArray([LIGHT,LIGHT,IVORY]),Vector3.UP)
	b.turn(stem,Vector3.UP,[GILT,Vector2(.073,.395),Vector2(.089,.4),Vector2(.09,.414),IVORY,Vector2(0,.414)],16)
	return b


func _processional() -> void:
	_compass_carpet()
	for s: int in [-1,1]:
		# Carpet braid sits through the runner's top so neither face fights it.
		_b.made = MADE_BRAID
		for dx: float in [.666,.718,.751]:
			_box(6+dx*s,.011,-1.88,.027 if dx == .718 else .009,.010,3.62,BRASS)
		# The chevrons are woven in: flat strokes that end in a point.
		_b.frame = Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3(6,.0172,0))
		for j in 9:
			for arm: int in [-1,1]:
				PlantWorks.stroke(_office, Vector3(s*.65,.28+j*.39,0), s*(PI/2+arm*1.01), -.005, .108, .018, .007, BRASS)
		_b.frame = Transform3D.IDENTITY
		_b.made = MADE
		for z: float in [-4.95,-7.55]:
			_box(6,4.144,z+s*.094,11.94,.018,.023,BRASS)
		# The architrave runs column cap to column cap and lands on the ceiling
		# and the north wall, so nothing hangs loose overhead.
		_box(6+s*1.825,4.29,-6.555,.246,.22,6.77,WALNUT)
		_box(6+s*1.825,4.172,-6.555,.137,.02,6.77,BRASS)
	var column := _dress_column()
	for x: float in [4.175,7.825]:
		for z: float in [-3.345,-6.625]:
			column.stamp(_b, Transform3D(Basis.IDENTITY,Vector3(x,0,z)))


# One woven field between the two pairs of columns. The three-way points
# meet along shared edges, so the needlework stays flat from across the room.
func _compass_carpet() -> void:
	var b := _office
	var teal := Color("33847e")
	var indigo := Color("3d2453")
	var gold := Color("eeb555")
	b.made = {teal:"carpet", indigo:"carpet", gold:"carpet", WINE:"carpet", IVORY:"carpet"}
	PlantWorks.lay(b,Vector3(6,.002,-5.17),Vector2(2.94,3.24),0,[indigo,Vector2(0,0),Vector2(0,.02),Vector2(-.1,.02),
			gold,Vector2(-.125,.02),WINE,Vector2(-.217,.02),indigo,Vector2(-.25,.02),teal,Vector2(-9,.02)])
	b.frame = Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3(6,.026,-5.17))
	for i in 8:
		var axis := Vector3.UP.rotated(Vector3.BACK,i*PI/4)
		var tip := axis*(1.11 if i%2 == 0 else .72)
		var left := axis.rotated(Vector3.BACK,PI/8)*.308
		var right := axis.rotated(Vector3.BACK,-PI/8)*.308
		b.face(Vector3.ZERO,right,tip,indigo)
		b.face(Vector3.ZERO,tip,left,PLUM)
		var hub := Vector3.BACK*.004
		b.face(hub,hub+right*.63,hub+axis*.392,gold)
		b.face(hub,hub+axis*.392,hub+left*.63,IVORY if i%2 == 0 else WINE)
	b.turn(Vector3.FORWARD*.002,Vector3.BACK,[indigo,Vector2(.844,0),Vector2(.79,0)],48)
	b.turn(Vector3.BACK*.008,Vector3.BACK,[indigo,Vector2(.093,0),Vector2(.071,0),gold,Vector2(0,0)],16)
	b.frame = Transform3D.IDENTITY


# A stepped foot, a cap that flares towards the ceiling, and three reeds up every side of the shaft.
func _dress_column() -> OfficeSolids:
	var b := OfficeSolids.new()
	# A satin finish under the fluting keeps the bare shaft from reflecting
	# the whole ceiling bulb into the visitor's eyes.
	var shaft := Color("b5865d")
	b.made = {shaft: "stone"}
	b.box(Vector3(0,2.124,0),Vector3(.456,3.445,.456),shaft)
	b.made = MADE
	PlantWorks.lay(b, Vector3.ZERO, Vector2(.56,.56), .02, [WALNUT, Vector2(0,0), Vector2(0,.236), Vector2(-.006,.251), Vector2(-.016,.259),
			BRASS, Vector2(-.004,.261), Vector2(.004,.267), Vector2(.008,.28), Vector2(.005,.296), Vector2(-.005,.306), Vector2(-.022,.308),
			WOOD, Vector2(-.026,.312), Vector2(-.026,.352), Vector2(-.031,.376), Vector2(-.043,.396), Vector2(-.052,.402), Vector2(-.052,.414),
			Vector2(-.062,.418)])
	PlantWorks.lay(b, Vector3.ZERO, Vector2(.56,.56), .02, [BRASS, Vector2(-.062,3.846), Vector2(-.0365,3.846), Vector2(-.033,3.858),
			Vector2(-.032,3.87), Vector2(-.033,3.882), Vector2(-.0365,3.894), WOOD, Vector2(-.05,3.894), Vector2(-.05,3.918), Vector2(-.044,3.95),
			Vector2(-.029,3.982), Vector2(-.021,4.006), Vector2(-.021,4.022), BRASS, Vector2(-.01,4.024), Vector2(.006,4.03), Vector2(.015,4.045),
			Vector2(.018,4.064), Vector2(.015,4.083), Vector2(.006,4.098), Vector2(-.01,4.104), WALNUT, Vector2(-.01,4.106),
			Vector2(.033,4.154), Vector2(.033,4.292), Vector2(.027,4.304)])
	for side in 4:
		b.frame = Transform3D(Basis(Vector3.UP,side*PI/2),Vector3.ZERO)
		for u: float in [-.132,0,.132]:
			PlantWorks.mould(b, Vector3(u,2.117,.2185), Vector2(.038,3.31), .018, [WALNUT, Vector2(0,0), Vector2(0,.008), Vector2(-.005,.0135),
					Vector2(-.012,.015), Vector2(-9,.0155)], 2)
	b.frame = Transform3D.IDENTITY
	return b


func _desk() -> void:
	var b := _office
	b.made = MADE_DESK
	# A thumb moulding with a brass bead goes all round the slab. It ends above the drawers, which open to the north.
	PlantWorks.lay(b, Vector3(6,.7605,-7.75), Vector2(3.4,1.3), .015, [PLUM, Vector2(-.03,.001), Vector2(.012,.001), Vector2(.019,.006), Vector2(.021,.016),
			Vector2(.02,.022), BRASS, Vector2(.021,.0225), Vector2(.0265,.0265), Vector2(.0285,.0325), Vector2(.0265,.0385), Vector2(.021,.0425),
			PLUM, Vector2(.02,.043), Vector2(.02,.056), Vector2(.015,.068), Vector2(.006,.0755), Vector2(-.004,.078), Vector2(-.011,.0755)], 4)
	b.edge = .004
	# The front: a hollow moulding under the slab, one broad plum apron, and a foot in the shadow.
	b.frame = Transform3D(Basis.IDENTITY,Vector3(0,0,-7.255))
	_moulding_run(4.36, 7.64, .7, [Vector2(0,.0605), Vector2(.15,.0605), Vector2(.15,.052), Vector2(.143,.046), Vector2(.12,.041), Vector2(.092,.029),
			Vector2(.069,.008), Vector2(.058,-.018), Vector2(.055,-.036), Vector2(.055,-.05), Vector2(0,-.05)], PURPLE)
	b.frame = Transform3D.IDENTITY
	_box(6,.425,-7.283,3.08,.675,.062,PLUM)
	PlantWorks.mould(b, Vector3(6,.07,-7.305), Vector2(3.14,.14), 0, [SHADOW, Vector2(-9,0), Vector2(0,0), Vector2(0,.092), Vector2(-.008,.104),
			Vector2(-.02,.11), Vector2(-9,.11)])
	# The measured row of six black recessed panels across the front (S03E11).
	for i in 6:
		PlantWorks.mould(b, Vector3(4.85+.46*i,.45,-7.252), Vector2(.43,.53), 0, [PLUM, Vector2(0,0), Vector2(0,.031), Vector2(-.01,.0385), Vector2(-.021,.0405),
				Vector2(-.032,.036), Vector2(-.041,.024), Vector2(-.044,.008), INK, Vector2(-.056,.008), Vector2(-.086,.018), Vector2(-9,.018)])
	for s: int in [-1,1]:
		b.frame = Transform3D(Basis(Vector3.UP,s*PI/2),Vector3(6+1.5*s,.38,-7.639))
		PlantWorks.mould(b, Vector3.ZERO, Vector2(.585,.632), 0, [PLUM, Vector2(0,0), Vector2(0,.016), Vector2(-.004,.022), Vector2(-.012,.024), Vector2(-.036,.024),
				Vector2(-.041,.022), Vector2(-.047,.012), Vector2(-.056,.012), PURPLE, Vector2(-.058,.012), Vector2(-.084,.022), Vector2(-9,.022)])
	b.frame = Transform3D.IDENTITY
	# A modest brass nameplate stands on the leather instead of the old front plaque.
	PlantWorks.lay(b, Vector3(6,.84,-7.32), Vector2(.44,.1), .016, [WALNUT, Vector2(-.003,0), Vector2(0,.004), Vector2(0,.013), Vector2(-.004,.02), Vector2(-.013,.0265),
			Vector2(-.02,.028), Vector2(-9,.028)])
	b.frame = Transform3D(Basis(Vector3.RIGHT,-.14),Vector3(6,.914,-7.334))
	PlantWorks.mould(b, Vector3.ZERO, Vector2(.4,.1), .012, [BRASS, Vector2(-9,-.007), Vector2(-.003,-.007), Vector2(0,-.004), Vector2(0,.007), Vector2(-.003,.0105),
			Vector2(-.008,.011), Vector2(-.0105,.0085), Vector2(-9,.0085)], 4)
	b.lettering("BURNS",Vector3(0,0,.0105),.3,.062,SHADOW)
	b.frame = Transform3D.IDENTITY
	# Inlaid writing surface; his ivory papers and the ink well with its split
	# vane wait together at his left as he faces the door.
	b.edge = 0.0
	for s: int in [-1,1]:
		_box(6+s*1.472,.842,-7.75,.01,.003,1.03,BRASS)
		_box(6,.842,-7.75+s*.51,2.949,.003,.01,BRASS)
	for i in 4:
		var at := Vector3(6.625+[.0,.012,-.006,.03][i],.8402+i*.0032,-7.425-[.0,.004,-.005,.02][i])
		b.frame = Transform3D(Basis(Vector3.UP,[.0,-.05,.035,.01][i])*Basis(Vector3.RIGHT,-PI/2),at)
		var size := Vector2(.26,.19) if i == 3 else Vector2(.292,.21)
		var curl := Vector2(.004,.03) if i == 3 else Vector2(.0008,.0008)
		PlantWorks.sheet(b, size, curl, IVORY)
		if i == 3:
			for line in 6:
				PlantWorks.printed(b, PlantWorks.block(-.012-line%2*.012,.062-line*.021,.18-line%2*.03,.0035), size, curl, .0006, INK)
	b.frame = Transform3D.IDENTITY
	_writing_pad()
	_telephone()
	_quill_and_ink(Vector3(6.998,.84,-7.52))


# The gold corner mounts stay clear of the loose folder and the mug. A
# folded-back corner of the deed catches the light from the windows.
func _writing_pad() -> void:
	var b := _office
	b.made = {BOTTLE: "leather", BRASS: "brass", GILT: "brass", IVORY: "paper", INK: "paper", RUBY: "wax"}
	PlantWorks.lay(b,Vector3(5.9,.84,-7.858),Vector2(.804,.596),.023,[SHADOW,Vector2(0,0),
			Vector2(0,.008),BRASS,Vector2(-.006,.012),BOTTLE,Vector2(-.012,.012),Vector2(-9,.012)])
	b.frame = Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3(5.9,.855,-7.858))
	for side: int in [-1,1]:
		for end: int in [-1,1]:
			var at := Vector3(side*.388,end*.284,0)
			var along := at-Vector3.RIGHT*side*.083
			var down := at-Vector3.UP*end*.083
			b.face(at,along if side == end else down,down if side == end else along,GILT)
	b.frame = Transform3D(Basis(Vector3.UP,PI-.154)*Basis(Vector3.RIGHT,-PI/2),Vector3(5.911,.855,-7.86))
	var size := Vector2(.29,.39)
	var curl := Vector2(.002,.019)
	PlantWorks.sheet(b,size,curl,IVORY)
	for i in 8:
		var span := .14 if i == 0 else (.154 if i == 7 else .224)
		var y := .151 if i == 0 else .122-i*.023
		PlantWorks.printed(b,PlantWorks.block(0,y,span,.011 if i == 0 else .003),size,curl,.0015,INK)
	PlantWorks.printed(b,PlantWorks.block(.038,-.123,.14,.003),size,curl,.0015,INK)
	var wax := PlantWorks.on_sheet(Vector2(-.078,-.118),size,curl,-.0015)
	b.turn(wax,Vector3.BACK,[RUBY,Vector2(.034,0),Vector2(.033,.007),Vector2(.029,.011),
			Vector2(.026,.011),Vector2(.024,.008),Vector2(0,.008)],18)
	b.lettering("B",wax+Vector3.BACK*.011,.021,.028,GILT)
	b.frame = Transform3D.IDENTITY


# Rotary set with the dial canted towards the chair. The cord returns to the
# base on the desk, leaving the moving drawers completely clear.
func _telephone() -> void:
	var b := _office
	var bakelite := Color("302438")
	b.made = {bakelite:"plastic",INK:"dull_plastic",GILT:"brass",BRASS:"brass",IVORY:"paper"}
	var base := Transform3D(Basis(Vector3.UP,PI-.68),Vector3(5.028,.84,-7.62))
	b.frame = base
	PlantWorks.lay(b,Vector3.ZERO,Vector2(.288,.277),.055,[INK,Vector2(-.004,0),Vector2(0,.008),Vector2(0,.024),
			BRASS,Vector2(-.004,.028),bakelite,Vector2(-.004,.034),Vector2(-.017,.052),Vector2(-.039,.063),Vector2(-9,.063)],4)
	PlantWorks.lay(b,Vector3(0,.039,-.066),Vector2(.184,.104),.024,[bakelite,Vector2(0,0),Vector2(-.012,.124),
			Vector2(-.022,.137),Vector2(-9,.137)])
	for s: int in [-1,1]:
		b.turn(Vector3(s*.135,.19,-.068),Vector3.DOWN,[bakelite,Vector2(0,-.036),Vector2(.027,-.029),
				Vector2(.038,-.012),Vector2(.043,.022),Vector2(.056,.046),BRASS,Vector2(.056,.053),
				INK,Vector2(.059,.056),Vector2(.059,.067),Vector2(.046,.075),Vector2(0,.075)],16)
		for z: float in [-.101,-.031]:
			b.turn(Vector3(s*.066,.15,z),Vector3.UP,[bakelite,Vector2(.016,0),Vector2(.01,.055),
					BRASS,Vector2(.013,.06),Vector2(.009,.067),Vector2(0,.07)],8)
	b.sweep(OfficeSolids.flow([Vector3(-.144,.187,-.068),Vector3(-.098,.198,-.068),Vector3(0,.202,-.068),
			Vector3(.098,.198,-.068),Vector3(.144,.187,-.068)],3),[bakelite,Vector2(.033,0),Vector2(.022,.07),
			Vector2(.022,.216),Vector2(.033,.29)],12,Vector2(.93,1.2))
	var cord := OfficeSolids.flow([Vector3(-.167,.165,-.07),Vector3(-.222,.14,-.112),Vector3(-.267,.017,-.125),
			Vector3(-.239,.011,.023),Vector3(-.18,.011,.062),Vector3(-.123,.031,.029)],22)
	for i in range(1,cord.size()-1):
		cord[i] += Vector3(.006*sin(i),.006*cos(i),.004*sin(i))
	b.pipe(cord,.0038,.0038,INK,5)
	# Circular brass finger wheel, paper number card and the return stop.
	b.frame = base*Transform3D(Basis(Vector3.RIGHT,-1.05),Vector3(0,.102,.04))
	b.turn(Vector3.ZERO,Vector3.BACK,[bakelite,Vector2(.088,-.089),Vector2(.098,-.015),Vector2(.094,-.002),
			BRASS,Vector2(.087,.004),GILT,Vector2(.082,.007),Vector2(.041,.007),INK,Vector2(.039,.01),
			Vector2(.032,.01),IVORY,Vector2(.03,.008),Vector2(0,.008)],28)
	for i in 10:
		var at := Vector3(.062,0,.007).rotated(Vector3.BACK,.328+i*.52)
		b.turn(at,Vector3.BACK,[BRASS,Vector2(.013,0),Vector2(.012,.002),INK,Vector2(0,.002)],10)
	PlantWorks.stroke(b,Vector3.BACK*.012,-1.865,.049,.098,.009,.016,BRASS)
	b.lettering("1",Vector3.BACK*.01,.012,.022,INK)
	b.frame = Transform3D.IDENTITY


# A gilt tray in a dark rim, a squat bottle with a brass collar, and the quill.
func _quill_and_ink(at: Vector3) -> void:
	var b := _office
	b.made = MADE_INKWELL
	PlantWorks.lay(b, at, Vector2(.325,.214), .035, [SHADOW, Vector2(-.008,0), Vector2(-.002,.002), Vector2(0,.008), Vector2(0,.014), Vector2(-.004,.0205),
			Vector2(-.012,.024), GILT, Vector2(-.014,.0245), Vector2(-.0165,.029), Vector2(-.021,.029), Vector2(-.0235,.0245), Vector2(-.027,.02),
			Vector2(-9,.02)], 5)
	b.turn(at+Vector3.UP*.02, Vector3.UP, [INK, Vector2(.05,0), Vector2(.066,.003), Vector2(.0735,.014), Vector2(.074,.032), Vector2(.07,.052), Vector2(.058,.069),
			Vector2(.043,.078), Vector2(.036,.085), Vector2(.0345,.093), BRASS, Vector2(.045,.093), Vector2(.0475,.097), Vector2(.0475,.108),
			Vector2(.044,.112), Vector2(.036,.1125), Vector2(.034,.109), INK, Vector2(.033,.1), Vector2(0,.099)], 32)
	var root := at+Vector3(-.012,.108,.004)
	var stem := OfficeSolids.flow([root, root+Vector3(.075,.15,-.024), root+Vector3(.142,.27,-.046), root+Vector3(.228,.372,-.07)], 5)
	b.pipe(stem, .0046, .0014, LIGHT, 8)
	# Each half of the vane is a thin blade. A few barbs have parted and leave a slit.
	for side: int in [-1,1]:
		var rings: Array[PackedVector3Array] = []
		var tints := PackedColorArray()
		var slit := .5 if side > 0 else .68
		for u: float in [.2,.23,.28,.35,.43,slit-.012,slit,slit+.045,.62 if side > 0 else .6,.74 if side > 0 else .77,.82,.9,.96,1.0]:
			var k := minf(u*15,14.999)
			var p := stem[int(k)].lerp(stem[int(k)+1],k-int(k))
			var on := stem[int(k)].direction_to(stem[int(k)+1])
			var across := on.cross(Vector3.BACK).normalized()
			var wide := .068*pow(sin(PI*pow((u-.2)/.8,.66)),.75)*(.6 if u == slit else 1.0)
			var tip := p+across*side*wide+on*wide*.62
			var lift := on.cross(across)*.0016
			var middle := p.lerp(tip,.5)+lift*3.0
			var ring := [tip,tip,middle+lift,p+lift,p-lift,middle-lift]
			if side < 0:
				ring.reverse()
			rings.push_back(PackedVector3Array(ring))
			tints.push_back(IVORY if side < 0 else Color("d69c66"))
		b.skin(rings, tints, stem[-1]-stem[0])


func _chairs() -> void:
	_b.made = MADE_THRONE
	_b.frame = Transform3D(Basis.IDENTITY,Vector3(6,0,0))
	_throne_seat()
	_throne_back()
	for s: int in [-1,1]:
		_throne_arm(s*.41)
	_b.frame = Transform3D.IDENTITY
	var guest := _guest_chair()
	for x: float in [3.8,8.2]:
		guest.stamp(_b, Transform3D(Basis.IDENTITY,Vector3(x,0,0)))


# The room's blocks carry the throne. A plinth, a seat rail and padded fields hide them, with a box cushion on top.
func _throne_seat() -> void:
	var b := _office
	var middle := Vector3(0,0,-8.86)
	PlantWorks.lay(b, middle, Vector2(.9,.82), .02, [WALNUT, Vector2(-.01,0), Vector2(.02,0), Vector2(.024,.004), Vector2(.024,.048), Vector2(.02,.058),
			Vector2(.01,.066), Vector2(-.01,.068)])
	PlantWorks.lay(b, middle, Vector2(.9,.82), .02, [WALNUT, Vector2(-.01,.436), Vector2(.012,.439), Vector2(.02,.446), Vector2(.022,.458), Vector2(.022,.488),
			GILT, Vector2(.023,.4885), Vector2(.0285,.493), Vector2(.0285,.5), Vector2(.023,.5045), WALNUT, Vector2(.02,.505), Vector2(.017,.514),
			Vector2(.006,.5215), Vector2(-.075,.5225)])
	var field := [WALNUT, Vector2(0,0), Vector2(0,.012), Vector2(-.004,.016), Vector2(-.042,.016), Vector2(-.046,.012), GILT, Vector2(-.047,.013),
			Vector2(-.0495,.018), Vector2(-.0535,.0195), Vector2(-.0575,.018), Vector2(-.06,.012), WINE, Vector2(-.061,.009), Vector2(-.067,.018),
			Vector2(-.082,.026), Vector2(-.115,.031), Vector2(-9,.033)]
	PlantWorks.mould(b, Vector3(0,.255,-8.45), Vector2(.932,.4), 0, field)
	var save := b.frame
	for s: int in [-1,1]:
		b.frame = save*Transform3D(Basis(Vector3.UP,s*PI/2),Vector3(s*.45,.255,-8.772))
		PlantWorks.mould(b, Vector3.ZERO, Vector2(.644,.4), 0, field)
	b.frame = save
	PlantWorks.lay(b, Vector3(0,.5,-8.775), Vector2(.752,.565), .05, [SCARLET, Vector2(0,0), Vector2(.008,.03), WINE, Vector2(.0085,.034), Vector2(.0145,.0385),
			Vector2(.0145,.0455), Vector2(.0085,.05), SCARLET, Vector2(.0115,.07), Vector2(.011,.095), Vector2(.007,.112), WINE, Vector2(.0075,.114),
			Vector2(.0135,.119), Vector2(.0135,.126), Vector2(.007,.131), SCARLET, Vector2(0,.134), Vector2(-.03,.143), Vector2(-.09,.151),
			Vector2(-.16,.154), Vector2(-9,.155)], 5)


# The silhouette from the entrance is a shallow, curved back between two much
# taller wings. Keep the old chair and finials inside the new upholstery.
func _throne_back() -> void:
	var b := _office
	PlantWorks.mould(b,Vector3(0,1.064,-9.27),Vector2(.856,2.054),.082,[WINE,Vector2(-9,-.036),Vector2(-.082,-.034),
			Vector2(-.02,-.021),Vector2(0,.012),Vector2(0,.138),CORDOVAN,Vector2(-.019,.167),Vector2(-.06,.192),Vector2(-9,.192)],5)
	for s: int in [-1,1]:
		_wing(s)
	# Four deep pulls leave long, soft creases instead of a grid on the leather.
	var facing := func(u: float, v: float) -> Vector3:
		var x := .37*sin(PI*(u-.5))
		var y := .565+1.5*(.5-.5*cos(PI*v))
		var edge := smoothstep(0,.075,minf(2.065-y,.37-absf(x)))
		var dx := absf(x)-.17
		var dy := absf(y-1.31)-.274
		var pull := .042*exp(-dx*dx/.006-dy*dy/.002)+.014*exp(-dx*dx/.00021-dy*dy/.034)
		return Vector3(x,y,-9.081+edge*(.07-.014*cos(PI*x/.37)-pull))
	PlantWorks.cloth(b,32,36,facing,CORDOVAN)
	for x: float in [-.17,.17]:
		for y: float in [1.036,1.584]:
			b.turn(Vector3(x,y,-9.068),Vector3.BACK,[WINE,Vector2(.018,0),Vector2(.018,.013),Vector2(.012,.02),Vector2(0,.021)],12)


# Horizontal sections of the padded wing. The front edge flares both outwards
# and towards the visitor. A continuous cord follows its rounded nose.
func _wing(side: int) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var piping := PackedVector3Array()
	# Each section gives the height, depth, half-width and outward sweep.
	for section: Vector4 in [Vector4(.047,.24,.092,0),Vector4(.54,.252,.113,0),Vector4(.83,.302,.113,.021),
			Vector4(1.05,.366,.118,.046),Vector4(1.56,.536,.121,.086),Vector4(1.96,.602,.122,.114),
			Vector4(2.076,.612,.119,.124),Vector4(2.166,.571,.106,.119),Vector4(2.235,.438,.082,.104),
			Vector4(2.266,.241,.048,.081),Vector4(2.273,0,0,.045)]:
		var y := section.x
		var depth := section.y
		var half_width := section.z
		var center := -9.30+depth*.5+maxf(0.0,.61-depth)*smoothstep(2.07,2.27,y)*.56
		var loop := PackedVector3Array()
		for p in OfficeSolids.plate(Vector2(half_width*2,depth),half_width*.86,4):
			var fraction := .5-p.y/maxf(depth,.01)
			var x := .39+section.w*fraction
			loop.append(Vector3(side*x+p.x,y,center-p.y))
		rings.append(loop)
		tints.append(CORDOVAN)
		piping.append(Vector3(side*(.39+section.w),y,center+depth*.5))
	_office.skin(rings,tints,Vector3.UP)
	_office.pipe(piping,.01,.007,RUBY,8)


func _throne_arm(x: float) -> void:
	var b := _office
	PlantWorks.lay(b,Vector3(x,.5,-8.777),Vector2(.166,.593),.065,[WINE,Vector2(0,0),CORDOVAN,
			Vector2(.009,.073),Vector2(.008,.213),Vector2(-9,.213)],4)
	b.turn(Vector3(x,.759,-9.081),Vector3.BACK,[CORDOVAN,Vector2(.093,0),Vector2(.109,.432),Vector2(.111,.592),
			WINE,Vector2(.107,.613),Vector2(.112,.617),Vector2(.112,.625),CORDOVAN,Vector2(.101,.635),Vector2(.075,.644),Vector2(0,.651)],20)


# A block with a cushion and a round-shouldered back. Seen from the door it shows a brass frame and three gilt buttons
# that pull its padding in. It faces the desk, so its front is north.
func _guest_chair() -> OfficeSolids:
	var b := OfficeSolids.new()
	b.made = MADE_GUEST
	var seam := RUBY.darkened(.3)
	PlantWorks.lay(b, Vector3(0,0,-5.825), Vector2(.6,.75), .02, [WALNUT, Vector2(-.01,0), Vector2(.012,0), Vector2(.016,.004), Vector2(.016,.048), Vector2(.012,.057),
			Vector2(0,.061), RUBY, Vector2(.003,.063), Vector2(.016,.074), Vector2(.022,.1), Vector2(.022,.28), Vector2(.017,.31), Vector2(.004,.327),
			Vector2(-.02,.331)], 4)
	PlantWorks.lay(b, Vector3(0,.33,-5.905), Vector2(.6,.59), .03, [RUBY, Vector2(0,0), Vector2(.018,.008), Vector2(.025,.03), seam, Vector2(.0255,.035),
			Vector2(.0315,.0395), Vector2(.0315,.0475), Vector2(.0255,.052), RUBY, Vector2(.0275,.07), Vector2(.0275,.1), Vector2(.0235,.118), seam,
			Vector2(.024,.121), Vector2(.03,.1255), Vector2(.03,.1335), Vector2(.0235,.138), RUBY, Vector2(.014,.142), Vector2(-.03,.156),
			Vector2(-.09,.166), Vector2(-.16,.17), Vector2(-9,.171)], 5)
	var outline := PackedVector2Array()
	for i in 4:
		outline.push_back(Vector2(.305,.347)+Vector2.from_angle((i/3.0-1)*PI/2)*.025)
	for i in 7:
		outline.push_back(Vector2(.255,1)+Vector2.from_angle(i*PI/12)*.075)
	for i in range(1,18):
		var x := lerpf(.255,-.255,i/18.0)
		outline.push_back(Vector2(x,1.075+.024*(1+cos(PI*x/.255))))
	for i in range(10,-1,-1):
		outline.push_back(Vector2(-outline[i].x,outline[i].y))
	b.raise(outline, Vector2(.5,.95), [RUBY, Vector2(1,-5.642), Vector2(.4,-5.639), Vector2(.14,-5.63), Vector2(.05,-5.617), Vector2(.012,-5.602), Vector2(0,-5.582),
			Vector2(0,-5.474), Vector2(.012,-5.455), Vector2(.045,-5.441), Vector2(.09,-5.434), Vector2(1,-5.432)])
	for z: float in [-5.607,-5.45]:
		var path := PackedVector3Array()
		for p in outline:
			path.push_back(Vector3(p.x,p.y,z))
		b.pipe(path, .0062, .0062, seam, 6)
	PlantWorks.mould(b, Vector3(0,.774,-5.433), Vector2(.537,.477), .03, [BRASS, Vector2(0,0), Vector2(0,.007), Vector2(-.004,.0125), Vector2(-.0085,.0145),
			Vector2(-.013,.0125), Vector2(-.017,.007), Vector2(-.018,0)], 4)
	var padding := func(u: float, v: float) -> Vector3:
		var p := Vector2(-cos(PI*u)*.251,-cos(PI*v)*.221)
		var rim := clampf(minf(.251-absf(p.x),.221-absf(p.y))/.075,0,1)
		var lift := .031*sqrt(1-pow(1-rim,2))
		for dx: float in [-.2,.0,.2]:
			lift -= .024*exp(-p.distance_squared_to(Vector2(dx,.053))/.0021)
		return Vector3(p.x,p.y+.774,-5.432+maxf(lift,0))
	PlantWorks.cloth(b, 30, 18, padding, RUBY)
	for dx: float in [-.2,.0,.2]:
		b.turn(Vector3(dx,.827,-5.427), Vector3.BACK, [GILT, Vector2(.02,-.002), Vector2(.0215,.004), Vector2(.0185,.0095), Vector2(.0105,.0135), Vector2(0,.0145)], 16)
	return b


# The anteroom's own signatures: a brass visitor rail along the reception
# counter, walnut caps over the records chests (clear of every drawer's
# travel) and a banded waiting table with a drip saucer under the aloe, so
# the storage and planter read as the plant's, not the mansion's.
func _reception() -> void:
	var b := _office
	for px: float in [1.75,2.6,3.45]:
		b.turn(Vector3(px,.98,-2.54), Vector3.UP, [BRASS, Vector2(.023,0), Vector2(.023,.004), Vector2(.019,.0075), Vector2(.012,.01), Vector2(.009,.018),
				Vector2(.0085,.09), Vector2(.0125,.098), Vector2(.0125,.104)], 14)
		b.turn(Vector3(px-.018,1.095,-2.54), Vector3.RIGHT, [BRASS, Vector2(.013,0), Vector2(.0175,.001), Vector2(.0195,.005), Vector2(.0195,.031), Vector2(.0175,.035),
				Vector2(.013,.036)], 16)
	b.turn(Vector3(1.67,1.095,-2.54), Vector3.RIGHT, [BRASS, Vector2(0,0), Vector2(.0115,.003), Vector2(.019,.011), Vector2(.021,.0205), Vector2(.019,.03),
			Vector2(.0125,.038), Vector2(.0135,.042), Vector2(.0135,1.818), Vector2(.0125,1.822), Vector2(.019,1.83), Vector2(.021,1.8395),
			Vector2(.019,1.849), Vector2(.0115,1.857), Vector2(0,1.86)], 16)
	for mid: float in [4.575,5.425,6.275]:
		PlantWorks.lay(b, Vector3(.31,1.32,-mid), Vector2(.66,.81), .016, [WALNUT, Vector2(-.05,0), Vector2(-.016,0), Vector2(-.015,.008), Vector2(-.011,.018),
				Vector2(-.001,.0255), Vector2(.001,.034), Vector2(0,.046), Vector2(-.006,.056), Vector2(-.016,.0605), Vector2(-.029,.0615),
				BRASS, Vector2(-.029,.0685), Vector2(-.0325,.0725), Vector2(-9,.0725)], 4)
	PlantWorks.lay(b, Vector3(8.4,.48,-.3), Vector2(.6,.6), .012, [WALNUT, Vector2(-.02,0), Vector2(.022,.001), Vector2(.029,.007), Vector2(.03,.016), Vector2(.028,.03),
			Vector2(.022,.041), Vector2(.016,.046), BRASS, Vector2(.0165,.0465), Vector2(.0195,.051), Vector2(.0195,.058), Vector2(.0155,.0635),
			Vector2(.006,.0655), Vector2(-.01,.0655)], 4)
	b.turn(Vector3(8.4,.5505,-.3), Vector3.UP, [BRASS, Vector2(.1,0), Vector2(.132,.004), Vector2(.157,.014), Vector2(.163,.0185), Vector2(.1615,.0212), Vector2(.157,.021),
			Vector2(.148,.0165), Vector2(.126,.0085), Vector2(0,.007)], 40)


# Straight, sheer dark side panels under a walnut cornice: the window wall
# reads as the plant office, not the mansion's swagged stage drapes.
func _drapery() -> void:
	_b.made = MADE_DRAPES
	var curtain := _curtain()
	for x: float in [2.4,6,9.6]:
		PlantWorks.lay(_office, Vector3(x,3.93,-9.89), Vector2(2.34,.24), .006, [WALNUT, Vector2(-9,.005), Vector2(-.03,.005), BRASS, Vector2(-.03,0), Vector2(.0055,0),
				Vector2(.0095,.009), Vector2(.0105,.017), Vector2(.0095,.025), Vector2(.0055,.034), WALNUT, Vector2(-.006,.034), Vector2(-.006,.048),
				Vector2(-.001,.056), Vector2(-.001,.15), Vector2(.004,.172), Vector2(.016,.194), Vector2(.032,.21), Vector2(.038,.222), Vector2(.038,.262),
				Vector2(.03,.2725), Vector2(-.06,.275)])
		for side: int in [-1,1]:
			curtain.stamp(_b, Transform3D(Basis.IDENTITY,Vector3(x+side,0,0)))


# One length of velvet in six pleats. They wander a little on the way down and open towards the hem.
func _curtain() -> OfficeSolids:
	var b := OfficeSolids.new()
	b.made = MADE_DRAPES
	var heights: Array[float] = [.586,.573,.575,.59,.652,.658,.664,.9,1.3,1.75,2.2,2.65,3.1,3.55,3.98]
	var pleats := func(u: float, v: float) -> Vector3:
		var y := heights[roundi(v*(heights.size()-1))]
		var t := clampf((u*56-1)/54,0,1)
		var way := TAU*5*t+.55*sin(y*1.7+t*4)*sin(PI*t)
		var fold := pow(.5+.5*cos(way),.8)
		# Both sides and the hem turn back to the wall.
		var z := -9.832+fold*lerpf(.05,.034,(y-.57)/3.4) if u > .001 and u < .999 and v > .001 else -9.985
		return Vector3(lerpf(-.166,.166,t),y,z)
	var first := PlantWorks.cloth(b, 56, heights.size()-1, pleats, BOTTLE)
	for i in range(first,b._points.size()):
		var p := b._points[i]
		var fold := (p.z+9.832)/lerpf(.05,.034,(p.y-.57)/3.4)
		b._colors[i] = Color("0a1721").lerp(BOTTLE,smoothstep(0,.45,fold)).lerp(Color("28705d"),.8*smoothstep(.4,1,fold))
		if is_equal_approx(p.y,.658):
			b._colors[i] = b._colors[i].darkened(.45)
	return b


func _grid(x: float) -> void:
	# Matte painted stops cover the room's glossy centre bars. Butt the
	# rails against the post so their exposed faces never overlap.
	_box(x,2.4,-9.909,.072,2.925,.035,SHADOW)
	for dy: float in [1.68,2.39,3.11]:
		for side: int in [-1,1]:
			_box(x+side*.396,dy,-9.909,.72,.071,.035,SHADOW)
