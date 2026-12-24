# Static landmarks. Coordinates are metres above the street plan's common grade.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const IRON := Color("313744")
const GOLD := Color("efb34f")
const STONE := Color("e4bf89")
const TRIM := Color("fcdfae")
const SLATE := Color("396861")
const GLASS := Color("7db4ca")
const CREAM := Color("fff4cd")
const RED := Color("c24d40")
const BLUE := Color("3177a4")
const STEEL := Color("96b2b9")
const RUBBER := Color("46465a")
const ORANGE := Color("ed8d36")

var _paint := StandardMaterial3D.new()
var _mesh: Batch
var _solid: StaticBody3D


func setup(_app: Node, lots: Array) -> void:
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.roughness = .95
	for lot: Dictionary in lots:
		if lot.id not in ["school", "plant", "mansion"]:
			continue
		_solid = StaticBody3D.new()
		_solid.name = str(lot.id) + " grounds"
		_solid.position.y = lot.floor
		_solid.collision_layer = Layers.WORLD | Layers.HAND_WORLD
		add_child(_solid)
		_mesh = Batch.new()
		match lot.id:
			"school": _playground()
			"plant": _works(lot.outlet.x)
			"mansion": _estate(lot.outlet.x)
		_mesh.bake(_solid, "Grounds", _paint, 150)
	_mesh = null


func _block(center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.transform = Transform3D(basis, center)
	_solid.add_child(collider)


func _box(x: float, y: float, z: float, w: float, h: float, d: float, tint: Color,
		solid := false) -> void:
	var at := Vector3(x, y, z)
	var size := Vector3(w, h, d)
	_mesh.box(at, size, tint)
	if solid:
		_block(at, size)


func _beam(a: Vector3, b: Vector3, width: float, depth: float, tint: Color,
		solid := false, round_bar := false, taper := 1.0) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < .99 else Vector3.RIGHT).normalized()
	var basis := Basis(x, y, x.cross(y))
	var center := (a + b) * .5
	var size := Vector3(width, a.distance_to(b), depth)
	if solid:
		_block(center, size, basis)
	if not round_bar:
		_mesh.frame = Transform3D(basis, center)
		_mesh.box(Vector3.ZERO, size, tint)
		_mesh.frame = Transform3D.IDENTITY
		return
	var p := basis.x * width * .5
	for i in range(1, 9):
		var angle := i * TAU / 8
		var q := (cos(angle) * basis.x * width + sin(angle) * basis.z * depth) * .5
		_mesh.face(a + p, b + p * taper, b + q * taper, tint, a + q)
		_mesh.face(a, a + p, a + q, tint)
		_mesh.face(b, b + q * taper, b + p * taper, tint)
		p = q


func _post(x: float, z: float, y: float, h: float, diameter: float, tint: Color,
		taper := 1.0, solid := false) -> void:
	_beam(Vector3(x,y,z), Vector3(x,y+h,z), diameter, diameter, tint, solid, true, taper)


func _sign(words: String, x: float, y: float, z: float, w: float, h: float,
		paint: Color, ink: Color) -> void:
	_box(x,y,z,w,h,.075,ink)
	_box(x,y,z+.04,w-.09,h-.09,.026,paint)
	_mesh.lettering(words, Vector3(x,y,z+.058), w-.23, h-.18, ink)


func _estate(drain: float) -> void:
	# Leave an inspection gap above the underground run in the west section.
	_rail(-153,-77,drain-.84,-77)
	_rail(drain+.84,-77,-128.67,-77)
	_rail(-121.33,-77,-100,-77)
	_rail(-153,-77,-153,-120)
	_rail(-100,-77,-100,-120)
	_rail(-153,-120,-100,-120)
	for side: int in [-1,1]:
		var x := -125 + 3.65 * side
		_box(x,1.52,-77,.85,3.04,.85,STONE,true)
		for y: float in [.17, .42, 2.51, 2.87, 3.09]:
			_box(x,y,-77,1.03,.12,1.03,TRIM)
		_post(x,-77,3.15,.16,.60,IRON,.61)
		_post(x,-77,3.31,.43,.35,CREAM,1.32)
		_post(x,-77,3.74,.23,.64,SLATE,.08)
		_sign("B",x,1.93,-76.54,.53,.68,SLATE,GOLD)
		# Twin wrought-iron leaves held open inside their piers.
		var hinge := x-side*.53
		_block(Vector3(hinge,1.35,-78.69),Vector3(.12,2.59,2.94))
		for y: float in [.21,.38,1.95]:
			_box(hinge,y,-78.69,.11,.095,2.94,IRON)
		for i in 14:
			var z := -77.28-i*.216
			var top := 2.25+.61*pow(float(i)/13,2)
			_box(hinge,(top+.18)/2,z,.048,top-.18,.052,IRON)
			_post(hinge,z,top,.16,.113,GOLD,.035)
			_post(hinge,z,1.77,.082,.088,GOLD)
		for j in 4:
			var z := -77.57-j*.71
			for dz: float in [-.30,.30]:
				for dy: float in [-.50,.50]:
					_beam(Vector3(hinge,1.13,z+dz),Vector3(hinge,1.13+dy,z),.04,.042,GOLD)
		for z: float in [-81.5,-83.75]:
			_topiary(-125 + 5.2*side,z)
		_box(-125+16.8*side,.36,-93,1.75,.72,21,Color("396747"),true)
		for i in 8:
			_post(-125+16.8*side,-102+i*2.6,.7,.66,1.73,Color("568557"),.78)
	_booth(-117,-80.25,SLATE,STONE,"ESTATE SECURITY")
	_sign("BURNS MANOR",-132.14,1.37,-76.84,4.86,1.02,SLATE,GOLD)


func _topiary(x: float, z: float) -> void:
	_post(x,z,0,.52,.64,STONE,1.43,true)
	_post(x,z,.5,.13,1.0,TRIM)
	_post(x,z,.63,.49,.15,Color("72533e"))
	_post(x,z,.93,.88,1.24,Color("35604b"),.76,true)
	_post(x,z,1.81,.62,.94,Color("578951"),.13)


func _rail(x: float, z: float, ex: float, ez: float) -> void:
	var a := Vector3(x,0,z)
	var run := Vector3(ex-x,0,ez-z)
	var bays := ceili(run.length()/4.8)
	_beam(a+Vector3.UP*.23,a+run+Vector3.UP*.23,.43,.43,STONE)
	_beam(a+Vector3.UP*1.07,a+run+Vector3.UP*1.07,.23,.23,IRON)
	_beam(a+Vector3.UP*1.89,a+run+Vector3.UP*1.89,.082,.082,IRON)
	_block(a+run*.5+Vector3.UP*1.07,run.abs()+Vector3(.32,2.14,.32))
	for i in bays:
		var base := a + run * i / bays
		_box(base.x,1.15,base.z,.49,2.30,.49,STONE)
		_box(base.x,2.31,base.z,.64,.15,.64,TRIM)
		for j in 12:
			var p := base + run * (j+.5)/(12*bays)
			_box(p.x,1.23,p.z,.049,1.66,.049,IRON)
			_post(p.x,p.z,2.06,.15,.111,GOLD,.035)


func _booth(x: float, z: float, trim: Color, wall: Color, label: String) -> void:
	_box(x,1.37,z,3.08,2.74,2.55,wall,true)
	_box(x,.16,z,3.18,.32,2.65,trim)
	_box(x,1.74,z,3.12,1.14,2.61,IRON)
	_box(x,1.74,z,3.14,1.02,2.63,GLASS)
	for side: int in [-1,1]:
		_box(x+side*1.5,1.75,z,.17,1.26,2.72,trim)
		_box(x+side*.52,1.75,z,.073,1.26,2.70,trim)
		_box(x,1.75,z+side*1.26,3.21,1.24,.14,trim)
		_box(x,1.75,z+side*1.34,2.87,1.02,.048,GLASS)
		for dx: float in [-.52,.52]:
			_box(x+dx,1.75,z+side*1.37,.065,1.10,.04,trim)
	_box(x,1.15,z,3.35,.108,2.86,CREAM)
	_box(x,2.76,z,3.57,.24,3.01,trim)
	_box(x,2.92,z,3.32,.094,2.79,wall)
	_box(x,1.07,z-1.39,.84,2.14,.074,trim)
	_box(x-.27,1.05,z-1.46,.15,.055,.081,GOLD)
	_sign(label,x,.73,z+1.30,2.63,.56,trim,CREAM)


func _playground() -> void:
	# Two separate play pads, clear of the through path between school and street.
	_box(-138,.009,-25,12,.018,17,Color("ae7861"))
	_box(-118,.009,-25,12,.018,17,Color("598b87"))
	for x: float in [-138,-118]:
		for s: int in [-1,1]:
			_box(x+s*5.72,.023,-25,.078,.008,16.5,CREAM)
			_box(x,.023,-25+s*8.17,11.42,.008,.075,CREAM)
		_bench(x,-35.32)
		_bench(x,-15.1)
	# Climbing frame with alternating blue and yellow horizontal bars.
	for i in 5:
		for j in 4:
			var x := -141.8 + i*.94
			var z := -23.0 + j*.94
			var h := 2.12 if i in [1,2,3] and j in [1,2] else 1.1
			_post(x,z,0,h,.071,RED,1,true)
			_post(x,z,h-.09,.115,.095,CREAM)
			_post(x,z,0,.09,.152,RUBBER)
			for k in (4 if h > 2 else 2):
				var y := .51*(k+1)
				if i < 4 and (k < 2 or i in [1,2]):
					_box(x+.47,y,z,.94,.054,.054,GOLD,true)
				if j < 3 and (k < 2 or j == 1):
					_box(x,y,z+.47,.054,.054,.94,BLUE,true)
	_slide(-135,-29)
	# Double swing frame. Slightly cupped seats and paired suspensions.
	for x: float in [-121.4,-115.6]:
		for s: int in [-1,1]:
			_beam(Vector3(x,0,-28+s*1.44),Vector3(x,2.86,-28),.114,.114,BLUE,true,true)
			_post(x,-28+s*1.44,0,.13,.23,STEEL)
		_box(x,.94,-28,.089,.093,1.96,GOLD,true)
	_box(-118.5,2.84,-28,6.18,.13,.14,RED,true)
	for x: float in [-120.02,-116.98]:
		_box(x,.46,-28,.49,.067,.28,RUBBER,true)
		for s: int in [-1,1]:
			_beam(Vector3(x+s*.22,.46,-28),Vector3(x+s*.305,.55,-28),.065,.28,RUBBER)
			_beam(Vector3(x+s*.305,.55,-28),Vector3(x+s*.42,2.82,-28),.027,.027,STEEL,true)
			_box(x+s*.42,2.79,-28,.094,.23,.18,IRON)
	# Hopscotch tiles, facing a child approaching from the school doors.
	var count := 1
	for row in 7:
		var pair := row in [2,4,6]
		for i in (2 if pair else 1):
			var x := -117.65 + (i-.5)*.63 if pair else -117.65
			var z := -18.66-row*.66
			_box(x,.025,z,.61,.01,.63,CREAM)
			_box(x,.032,z,.56,.011,.58,RED if pair else BLUE)
			_mesh.frame = Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3(x,.043,z))
			_mesh.lettering(str(count),Vector3.ZERO,.43,.33,CREAM)
			_mesh.frame = Transform3D.IDENTITY
			count += 1


func _slide(x: float, z: float) -> void:
	_box(x,1.88,z,1.48,.16,1.45,RED,true)
	for s: int in [-1,1]:
		for along: int in [-1,1]:
			_post(x+.66*s,z+.66*along,0,2.84,.105,BLUE,1,true)
			_post(x+.66*s,z+.66*along,2.8,.1,.15,GOLD)
		_box(x+.66*s,2.81,z,.094,.092,1.31,BLUE,true)
		for i in 6:
			_post(x+.66*s,z-.5+i*.2,1.96,.84,.047,BLUE)
		_block(Vector3(x+.66*s,2.38,z),Vector3(.08,.83,1.24))
		_beam(Vector3(x+.41*s,0,z-1.46),Vector3(x+.41*s,2.57,z-.44),.083,.083,GOLD,true,true)
	for i in 7:
		_box(x,.25+i*.249,z-1.36+i*.099,.85,.067,.16,RED,true)
	var points := [Vector3(x,1.91,z+.72),Vector3(x,1.84,z+1.16),
		Vector3(x,.54,z+3.61),Vector3(x,.38,z+4.06),Vector3(x,.35,z+4.76)]
	for i in 4:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i+1]
		# Use the same lateral axis through every change in slope.
		var along := (b-a).normalized()
		var basis := Basis(Vector3.RIGHT,along,Vector3.RIGHT.cross(along))
		var center := (a+b)*.5
		var size := Vector3(.80,a.distance_to(b)+.018,.085)
		_mesh.frame = Transform3D(basis,center)
		_mesh.box(Vector3.ZERO,size,STEEL)
		_block(center,size,basis)
		_mesh.frame = Transform3D.IDENTITY
		for s: int in [-1,1]:
			var lip := center+Vector3(s*.405,.084,0)
			_mesh.frame = Transform3D(basis,lip)
			_mesh.box(Vector3.ZERO,Vector3(.075,size.y,.25),RED)
			_block(lip,Vector3(.075,size.y,.25),basis)
			_mesh.frame = Transform3D.IDENTITY
	_box(x,.168,z+4.32,.65,.336,.21,BLUE,true)


func _bench(x: float, z: float) -> void:
	for side: int in [-1,1]:
		_box(x+side*.92,.22,z,.125,.44,.49,SLATE)
		_box(x+side*.92,.56,z-.22,.085,.89,.081,SLATE)
	for j in 4:
		_box(x,.46,z-.18+j*.12,2.48,.069,.104,STONE)
	for j in 3:
		_box(x,.66+j*.137,z-.17,2.48,.117,.062,STONE)
	_block(Vector3(x,.241,z),Vector3(2.48,.48,.49))
	_block(Vector3(x,.75,z-.18),Vector3(2.48,.51,.112))


func _works(drain: float) -> void:
	# Short fence sections on the street side leave the two warehouse drives usable.
	_wire(144.55,104,144.55,164.22)
	_wire(209.48,104,209.48,164.22)
	_wire(144.55,104,155.28,104)
	_wire(176.68,104,178.27,104)
	_wire(181.05,104,186.71,104)
	_wire(207.0,104,209.48,104)
	_wire(154.72,164.22,drain-.94,164.22)
	_wire(drain+.94,164.22,173.36,164.22)
	_wire(180.64,164.22,182.13,164.22)
	_wire(185.87,164.22,196.43,164.22)
	_wire(206.32,164.22,209.48,164.22)
	_booth(184,162.60,BLUE,STEEL,"SECURITY   /   7G")
	_sign("EMPLOYEES ONLY",168.14,1.69,164.45,4.83,.82,IRON,GOLD)
	for x: float in [173.36,180.64]:
		_box(x,1.46,164.22,.52,2.92,.54,IRON,true)
		for i in 7:
			_box(x,.22+.39*i,164.22,.533,.142,.55,ORANGE)
		_post(x,164.22,2.92,.126,.32,IRON)
		_post(x,164.22,3.046,.28,.23,GOLD,.81)
		_box(x,.48,162.79,.68,.96,.75,STEEL,true)
		_box(x,.99,162.79,.45,.14,.44,IRON)
		for i in 10:
			_box(x,1.23+i*.32,162.79,.116,.32,.155,RED if i%2 else CREAM)
		_block(Vector3(x,2.67,162.79),Vector3(.116,3.23,.155))
		_box(x,1.38,164.56,.32,.42,.155,STEEL)
		_box(x,1.45,164.65,.235,.088,.022,SLATE)
	# Twin feed lines enter an elevated distribution rack to the west of the cooling towers.
	for i in 2:
		var x := 149.38+i*2.42
		var color := ORANGE if i == 0 else BLUE
		_post(x,111,0,5.47,1.92,STEEL,1,true)
		_post(x,111,5.47,.57,1.92,STEEL,.21)
		_post(x,111,6.03,.21,.49,IRON)
		for h: float in [.23,1.81,4.42,5.29]:
			_post(x,111,h,.155,2.01,color)
		_post(x,129,0,3.29,.52,color,1,true)
		_beam(Vector3(x,3.29,111.86),Vector3(x,3.29,129),.52,.52,color,true,true)
		_post(x,129,3.28,.26,.52,color,.21)
		for j in 6:
			var z := 113.61+j*2.88
			_beam(Vector3(x,3.29,z),Vector3(x,3.29,z+.13),.63,.63,IRON,false,true)
		_sign("F"+str(11+i),x,4.02,112.02,.92,.54,IRON,CREAM)
	for z: float in [114.1,120.24,126.38]:
		for x: float in [148.27,152.91]:
			_box(x,1.47,z,.234,2.94,.234,IRON,true)
			_box(x,.24,z,.63,.48,.62,STEEL,true)
		_box(150.59,2.94,z,4.93,.18,.26,IRON,true)


func _wire(x: float, z: float, ex: float, ez: float) -> void:
	var a := Vector3(x,0,z)
	var run := Vector3(ex-x,0,ez-z)
	var bays := ceili(run.length()/3.65)
	_block(a+run*.5+Vector3.UP*1.26,run.abs()+Vector3(.151,2.52,.151))
	for i in range(bays+1):
		var base := a + run*i/bays
		_box(base.x,1.32,base.z,.116,2.64,.116,IRON)
		_box(base.x,.162,base.z,.264,.324,.264,STEEL)
		if i == bays:
			break
		var end := base+run/bays
		_beam(base+Vector3.UP*.25,end+Vector3.UP*2.31,.034,.034,STEEL)
		_beam(base+Vector3.UP*2.31,end+Vector3.UP*.25,.034,.034,STEEL)
		for j in 8:
			var p := base+run*(j+.5)/(bays*8)
			_box(p.x,1.28,p.z,.023,2.12,.023,STEEL)
	for h: float in [.21,.81,1.36,1.91,2.31,2.52]:
		var r := .068 if h == .21 or h == 2.31 else .026
		_beam(a+Vector3.UP*h,a+run+Vector3.UP*h,r,r,IRON)
