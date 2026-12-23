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
# What each colour is painted on (docs/materials.md). One red is leather here and cloth there, so some pieces have
# a table of their own.
const MADE := {WOOD: "mahogany", CHESTNUT: "mahogany", WALNUT: "mahogany", SHADOW: "mahogany",
		GILT: "brass", BRASS: "brass", IVORY: "wax"}
const MADE_BRAID := {BRASS: "carpet"}
const MADE_DESK := {PLUM: "mahogany", PURPLE: "mahogany", INK: "mahogany", SHADOW: "mahogany", WALNUT: "mahogany",
		BRASS: "brass", IVORY: "paper"}
const MADE_INKWELL := {SHADOW: "mahogany", GILT: "brass", BRASS: "brass", INK: "glass"}
const MADE_THRONE := {WINE: "leather", RUBY: "leather", SCARLET: "leather", WALNUT: "mahogany", GILT: "brass", BRASS: "brass"}
const MADE_GUEST := {RUBY: "velvet", GILT: "brass", BRASS: "brass", WALNUT: "mahogany"}
const MADE_DRAPES := {SHADOW: "velvet", WINE: "velvet", RUBY: "velvet", WALNUT: "mahogany", BRASS: "brass"}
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
		_b.made = MADE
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
					WOOD, Vector2(-.085,.012), Vector2(-.115,.024), Vector2(-9,.024)])
		if high:
			# A brass line with cut corners lies in the hollow, and the field inside it is cut to match.
			PlantWorks.mould(_office, Vector3(x,2.59,0), Vector2(width-.12,2.74), .0001, [WALNUT, Vector2(0,0), Vector2(0,.036), Vector2(-.011,.0435),
					Vector2(-.024,.046), Vector2(-.037,.043), Vector2(-.049,.033), Vector2(-.058,.012),
					WOOD, Vector3(-.11,.012,.098), Vector3(-.11,.021,.098), Vector3(-.1235,.0245,.09), Vector3(-.137,.021,.082),
					Vector3(-.137,.006,.082), CHESTNUT, Vector2(-9,.006)], 1)
			PlantWorks.mould(_office, Vector3(x,2.59,.004), Vector2(width-.25,2.61), .124, [BRASS, Vector2(0,0), Vector2(0,.038), Vector3(-.01,.0405,.118),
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
	_panels(3.2,6.86,2,false)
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
	PlantWorks.mould(_office, Vector3(6,2.87,0), Vector2(1.7,.425), .02, [SHADOW, Vector2(0,0), Vector2(0,.052),
			BRASS, Vector2(0,.071), Vector2(-.012,.0755), Vector2(-.024,.071), Vector2(-.024,.062), SHADOW, Vector2(-9,.062)], 4)
	for x: float in [5.215,6.785]:
		for y: float in [2.725,3.015]:
			PlantWorks.head(_office, Vector3(x,y,.062), Vector3.BACK, .013, BRASS, 12)
	_b.lettering("SECTOR 7G",Vector3(6,2.87,.0645),1.31,.165,LIGHT)
	# The approach and the reverse view of the portal use the same detailing.
	for back: bool in [false,true]:
		_b.frame = Transform3D(Basis(Vector3.UP,PI),Vector3(12,0,-3.12)) if back else Transform3D(Basis.IDENTITY,Vector3(0,0,-3))
		for x: float in [2,10]:
			_panels(x-1.94,x+1.94,2)
			_bracket(x,2.47)
	_b.frame = Transform3D.IDENTITY


# A plain paired sconce: two brass branches and ivory candles on a walnut plate.
func _bracket(x: float, y: float) -> void:
	if not _office_sconce:
		_office_sconce = _draw_bracket()
	_office_sconce.stamp(_b, Transform3D(Basis.IDENTITY,Vector3(x,y,0)))


func _draw_bracket() -> OfficeSolids:
	var b := OfficeSolids.new()
	b.made = MADE
	var out := PackedVector3Array([Vector3.ZERO,Vector3.BACK])
	b.sweep(out, [WALNUT, Vector2(.243,0), Vector2(.243,.062), Vector2(.238,.073), Vector2(.226,.08), Vector2(.213,.078), Vector2(.205,.07),
			Vector2(.196,.068), Vector2(.17,.078), Vector2(0,.09)], 52, Vector2(.5,1), Vector3.RIGHT)
	b.sweep(out, [BRASS, Vector2(.156,.07), Vector2(.156,.09), Vector2(.149,.1), Vector2(.13,.106), Vector2(.105,.106), Vector2(.088,.113),
			Vector2(.05,.13), Vector2(0,.136)], 48, Vector2(.44,1), Vector3.RIGHT)
	b.turn(Vector3(0,-.018,.118), Vector3.BACK, [BRASS, Vector2(.03,0), Vector2(.031,.012), Vector2(.026,.024), Vector2(.016,.032), Vector2(.012,.037),
			Vector2(.0135,.043), Vector2(.0095,.05), Vector2(0,.052)], 20)
	for s: int in [-1,1]:
		b.pipe(OfficeSolids.flow([Vector3(.008*s,-.015,.12), Vector3(.05*s,-.08,.19), Vector3(.11*s,-.1,.243), Vector3(.14*s,-.055,.262),
				Vector3(.14*s,.055,.262)], 4), .014, .0105, BRASS, 12)
		# A drip pan with a cup in it, a stout candle whose rim has begun to melt, and the flame.
		b.turn(Vector3(.14*s,.05,.262), Vector3.UP, [BRASS, Vector2(.011,0), Vector2(.021,.009), Vector2(.018,.015), Vector2(.034,.021), Vector2(.066,.026),
				Vector2(.086,.036), Vector2(.092,.047), Vector2(.0895,.05), Vector2(.078,.041), Vector2(.05,.034), Vector2(.05,.056),
				Vector2(.0525,.061), Vector2(.0505,.065), Vector2(.044,.064)], 28)
		b.turn(Vector3(.14*s,.05,.262), Vector3.UP, [IVORY, Vector2(.044,.05), Vector2(.0432,.2), Vector2(.0465,.21), Vector2(.0465,.222),
				Vector2(.041,.23), Vector2(.031,.226), Vector2(.014,.219), Vector2(0,.219)], 20)
		b.turn(Vector3(.14*s,.05,.262), Vector3.UP, [INK, Vector2(.003,.215), Vector2(.003,.236), LIGHT, Vector2(.011,.234), Vector2(.02,.247),
				Vector2(.0225,.263), Vector2(.0185,.284), Vector2(.01,.31), Vector2(.003,.33), Vector2(0,.335)], 14)
	return b


func _processional() -> void:
	for s: int in [-1,1]:
		# Carpet braid sits through the runner's top so neither face fights it.
		_b.made = MADE_BRAID
		for dx: float in [.666,.718,.751]:
			_box(6+dx*s,.011,-3.475,.027 if dx == .718 else .009,.010,6.819,BRASS)
		# The chevrons are woven in: flat strokes that end in a point.
		_b.frame = Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3(6,.0172,0))
		for j in 17:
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


# A stepped foot, a cap that flares towards the ceiling, and three reeds up every side of the shaft.
func _dress_column() -> OfficeSolids:
	var b := OfficeSolids.new()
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
	_quill_and_ink(Vector3(6.998,.84,-7.52))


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
	_quilting()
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


# Where the leather of the back ends: level above the posts, with one soft swell between them.
func _throne_crest(x: float) -> float:
	return 1.873+.095*(1+cos(TAU*clampf(x/.62,-.5,.5)))


# Two walnut posts with gilt caps, the carved rail that rides over them, and a padded reverse with a row of nails.
func _throne_back() -> void:
	var b := _office
	for s: int in [-1,1]:
		PlantWorks.lay(b, Vector3(s*.385,0,-9.185), Vector2(.16,.19), .014, [WALNUT, Vector2(0,.03), Vector2(0,1.88)])
		PlantWorks.lay(b, Vector3(s*.385,1.911,-9.185), Vector2(.16,.17), .014, [GILT, Vector2(-.03,0), Vector2(.012,.001), Vector2(.018,.006), Vector2(.018,.012),
				Vector2(.012,.018), Vector2(.002,.021), Vector2(0,.026), Vector2(0,.117), Vector2(.008,.121), Vector2(.012,.127), Vector2(.012,.133),
				Vector2(.008,.139), Vector2(-.01,.143), Vector2(-.045,.147)])
		b.turn(Vector3(s*.385,2.053,-9.185), Vector3.UP, [GILT, Vector2(.036,0), Vector2(.036,.006), Vector2(.022,.011), Vector2(.02,.018), Vector2(.032,.024),
				Vector2(.045,.034), Vector2(.051,.048), Vector2(.049,.062), Vector2(.039,.077), Vector2(.022,.089), Vector2(.01,.097), Vector2(.0075,.105),
				Vector2(0,.11)], 18)
		# The padded roll that keeps the draught off his ears.
		b.sweep(OfficeSolids.flow([Vector3(s*.392,.57,-9.055), Vector3(s*.4,1.0,-9.05), Vector3(s*.399,1.5,-9.052), Vector3(s*.392,1.868,-9.058)], 5),
				[RUBY, Vector2(0,0), Vector2(.03,.004), Vector2(.046,.02), Vector2(.052,.07), Vector2(.058,.4), Vector2(.06,.75), Vector2(.056,1.1),
				Vector2(.05,1.24), Vector2(.042,1.28), Vector2(.024,1.296), Vector2(0,1.3)], 14)
	var line := PackedVector3Array()
	for i in 27:
		var x := lerpf(-.31,.31,(i-1)/24.0) if i in range(1,26) else signf(i-1)*.476
		line.push_back(Vector3(x,_throne_crest(x),-9.287))
	PlantWorks.run(b, line, Vector3.BACK, [Vector2(0,.02), Vector2(.004,.034), Vector2(.016,.043), Vector2(.05,.047), Vector2(.175,.047), Vector2(.214,.043),
			Vector2(.232,.034), Vector2(.24,.021), Vector2(.239,.01), Vector2(.231,.002), Vector2(.222,-.003), Vector2(.216,-.012), Vector2(.02,-.012),
			Vector2(.008,-.008), Vector2(0,.002)], WALNUT)
	b.pipe(Transform3D(Basis.IDENTITY,Vector3(0,-.012,.235))*line, .006, .006, GILT, 8)
	var save := b.frame
	b.frame = save*Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,-9.27))
	var rim := PackedVector2Array([Vector2(-.305,.06),Vector2(-.305,.06),Vector2(.305,.06),Vector2(.305,.06),Vector2(.305,1)])
	for i in 25:
		var x := lerpf(.305,-.305,i/24.0)
		rim.push_back(Vector2(x,_throne_crest(x)))
	rim.push_back(Vector2(-.305,1))
	b.raise(rim, Vector2(.4,1.6), [WINE, Vector2(0,0), Vector2(0,.004), Vector2(.03,.014), Vector2(.1,.022), Vector2(.35,.028), Vector2(1,.03)])
	for i in 18:
		for s: int in [-1,1]:
			PlantWorks.head(b, Vector3(s*.283,.13+i*.1,.0145), Vector3.BACK, .0115, GILT)
	for i in range(-2,3):
		PlantWorks.head(b, Vector3(i*.1,_throne_crest(i*.1)-.034,.0145), Vector3.BACK, .0115, GILT)
	b.frame = save


# Leather pulled down to its buttons. Each diamond is a cushion with corners of its own, so the folds between them stay
# sharp. Columns are .135 m wide and rows .143 m high; a button sits where the two add up to an even number.
func _quilting() -> void:
	var b := _office
	for row in range(-1,11):
		for column in range(-3,4):
			if (row+column)%2 == 0:
				continue
			var diamond := func(u: float, v: float) -> Vector3:
				var r := maxf(row-cos(PI*v),-.5)
				var half := 1-absf(r-row)
				var a := clampf(lerpf(column-half,column+half,.5-.5*cos(PI*u)),-2.74,2.74)
				return _quilt(a,minf(r,(_throne_crest(a*.135)-.6537)/.14344))
			var first := PlantWorks.cloth(b, 6, 8, diamond, RUBY)
			# The folds are deep red and the crowns catch the light.
			var hub := b.frame.affine_inverse()
			for i in range(first,b._points.size()):
				var p := hub*b._points[i]
				var up := (p.z+9.085-.016*cos(PI*p.x/.812))/.036
				b._colors[i] = WINE.lerp(RUBY,smoothstep(0,.4,up)).lerp(SCARLET,.75*smoothstep(.5,1,up))
	for row in range(1,10):
		for column in range(-2,3):
			if (row+column)%2 == 0:
				b.turn(_quilt(column,row), Vector3.BACK, [WINE, Vector2(.0175,-.002), Vector2(.016,.007), Vector2(.0095,.0115), Vector2(0,.0125)], 12)


func _quilt(a: float, r: float) -> Vector3:
	var x := a*.135
	var y := .6537+.14344*r
	var puff := pow(absf(sin(PI*(a+r)/2)*sin(PI*(a-r)/2)),.7)*smoothstep(0,.05,_throne_crest(x)-y)
	return Vector3(x,y,-9.085+.016*cos(PI*x/.812)+.036*puff)


# A walnut rail that ends in a scroll, on a turned brass post, with a pad to lean on.
func _throne_arm(x: float) -> void:
	var b := _office
	var bar := Array(OfficeSolids.plate(Vector2(.08,.044),.014))
	bar.reverse()
	PlantWorks.run(b, PackedVector3Array([Vector3(x,.692,-9.11),Vector3(x,.692,-8.555)]), Vector3.LEFT, bar, WALNUT)
	b.turn(Vector3(x,.672,-8.555), Vector3.RIGHT, [GILT, Vector2(0,-.0555), Vector2(.0065,-.0545), Vector2(.0105,-.052), Vector2(.0135,-.046), WALNUT, Vector2(.017,-.044), Vector2(.026,-.047),
			Vector2(.036,-.044), Vector2(.0425,-.035), Vector2(.0425,.035), Vector2(.036,.044), Vector2(.026,.047), Vector2(.017,.044), GILT,
			Vector2(.0135,.046), Vector2(.0105,.052), Vector2(.0065,.0545), Vector2(0,.0555)], 24)
	b.turn(Vector3(x,.522,-8.606), Vector3.UP, [BRASS, Vector2(.032,0), Vector2(.032,.007), Vector2(.025,.013), Vector2(.016,.021), Vector2(.015,.029),
			Vector2(.024,.044), Vector2(.029,.062), Vector2(.026,.082), Vector2(.017,.102), Vector2(.0135,.114), Vector2(.021,.12), Vector2(.0235,.128),
			Vector2(.019,.136), Vector2(.015,.15)], 16)
	PlantWorks.lay(b, Vector3(x,.712,-8.852), Vector2(.082,.41), .034, [GILT, Vector2(0,0), Vector2(.006,.001), Vector2(.008,.005), Vector2(.006,.009), Vector2(.001,.011),
			RUBY, Vector2(.004,.013), Vector2(.009,.03), Vector2(.009,.05), Vector2(.003,.072), Vector2(-.01,.088), Vector2(-.026,.096), Vector2(-9,.099)], 5)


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
	var first := PlantWorks.cloth(b, 56, heights.size()-1, pleats, WINE)
	for i in range(first,b._points.size()):
		var p := b._points[i]
		var fold := (p.z+9.832)/lerpf(.05,.034,(p.y-.57)/3.4)
		b._colors[i] = SHADOW.lerp(WINE,smoothstep(0,.35,fold)).lerp(RUBY,.8*smoothstep(.3,1,fold))
		if is_equal_approx(p.y,.658):
			b._colors[i] = b._colors[i].darkened(.45)
	return b


func _grid(x: float) -> void:
	_b.edge = .004
	for dx: float in [-.39,.39]:
		_b.box(Vector3(x+dx,2.4,-9.938),Vector3(.045,2.92,.016),SHADOW)
	for dy: float in [1.68,3.11]:
		for s: int in [-1,1]:
			_b.box(Vector3(x+s*.19725,dy,-9.938),Vector3(.3405,.045,.016),SHADOW)
			_b.box(Vector3(x+s*.60625,dy,-9.938),Vector3(.3875,.045,.016),SHADOW)
	_b.edge = 0.0
