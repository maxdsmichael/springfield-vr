extends Node3D
## Static dressing inside the existing plant. Local north runs along -Z.
const Batch = preload("res://town/exteriors/batch.gd")
const INK := Color("#222137")
const IRON := Color("#393a56")
const STEEL := Color("#647e99")
const SILVER := Color("#a4c0c9")
const GOLD := Color("#ffba38")
const COPPER := Color("#d76c42")
const TEAL := Color("#42878c")
const IVORY := Color("#fff2ce")

var _structure := Batch.new()
var _vista := Batch.new()
var _sky := StandardMaterial3D.new()


func setup(app: Node, lots: Array) -> void:
	for lot: Dictionary in lots:
		if lot.id != "plant":
			continue
		var rect: Rect2 = lot.rect
		position = Vector3(rect.position.x, lot.floor, rect.end.y)
		_steelwork()
		_gallery()
		_mains()
		_corridor()
		_shift_break()
		_windows()
		_structure.bake(self, "Trusses and gallery", app.shells.paint, 62)
		_sky.vertex_color_use_as_albedo = true
		_sky.vertex_color_is_srgb = true
		_sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_vista.bake(self, "River valley beyond the glass", _sky, 62)
		app.house.daylight_changed.connect(_daylight)
		_daylight(app.house.solar_hour)
		_structure = null
		_vista = null
		break


# Fixtures share the existing static mesh. East wall local X points south,
# local Z measures out from the wall toward the lunch table.
func _shift_break() -> void:
	_structure.frame = Transform3D(Basis(Vector3.UP, -PI/2), Vector3(32, 0, -12.29))
	_vending_stock()
	_structure.frame = Transform3D(Basis(Vector3.UP, -PI/2), Vector3(32, 0, -9.8))
	_tea_counter()
	_shift_board()
	_structure.frame = Transform3D(Basis(Vector3.RIGHT, -PI/2), Vector3(26.85, .781, -7.83))
	_crossword()
	_structure.frame = Transform3D(Basis(Vector3.UP, PI), Vector3(26.6, 0, -.002))
	_lunch_clock()
	for i in 2:
		var axis := Vector3(4.5, 0, -8.991) if i == 0 else Vector3(4.516, 0, -16.4345)
		_structure.frame = Transform3D(Basis(Vector3.UP, PI/2), axis)
		_boiler_trim(i)
	_structure.frame = Transform3D.IDENTITY


func _vending_stock() -> void:
	# The original glass is opaque. Place the shallow display between its
	# front surface and the inner lip of the 20 mm bezel.
	var swatches := [Color("e85056"), GOLD, Color("68d5b6"), Color("61aeda"), Color("ab80cb")]
	for row in 4:
		var base := 1.007 + row*.174
		_structure.box(Vector3(0, base, .859), Vector3(.47, .015, .017), SILVER)
		for col in 5:
			if (row == 1 and col == 2) or (row == 3 and col == 4):
				continue
			var x := (col-2)*.092
			var tint: Color = swatches[(col+row*2)%5]
			if row < 2:
				_structure.box(Vector3(x, base+.066, .856), Vector3(.068, .115, .012), tint)
				for h: float in [.014, .12]:
					_structure.panel(x, base+h, .865, .064, .009, SILVER)
				_bar(Vector3(x-.032,base+.042,.865), Vector3(x+.032,base+.078,.865), .018,.003,IVORY)
				_structure.panel(x, base+.095, .866, .033, .007, INK)
			else:
				_structure.box(Vector3(x, base+.064, .857), Vector3(.074, .112, .013), tint)
				for h: float in [.015, .114]:
					_structure.panel(x, base+h, .865, .078, .012, tint.lightened(.37))
				_pipe(Vector3(x,base+.07,.864),Vector3(x,base+.07,.866),.028,IVORY)
				_structure.panel(x, base+.072, .868, .047, .014, tint.darkened(.35))
	_structure.panel(-.11, 1.8, .827, .825, .096, INK)
	_structure.lettering("FIZZ  &  CHIPS", Vector3(-.11,1.8,.834),.72,.068,IVORY)
	_structure.panel(-.45, 1.203, .828, .19, .095, IRON)
	_structure.lettering("75c", Vector3(-.45,1.203,.836),.142,.062,GOLD)
	_structure.panel(-.44, 1.027, .844, .009, .093, SILVER)
	_structure.panel(0, .466, .854, .387, .205, INK)
	_structure.box(Vector3(0,.504,.866), Vector3(.369,.101,.02),STEEL)
	_structure.panel(0, .46, .879, .364, .012, SILVER)
	for i in 5:
		_structure.panel(-.436,.343+i*.039,.826,.192,.017,IRON)


func _tea_counter() -> void:
	var walnut := Color("723c35")
	var honey := Color("b86a46")
	_structure.box(Vector3(0,.918,1.101),Vector3(3.796,.05,.016),walnut)
	_structure.box(Vector3(0,.066,.971),Vector3(3.595,.13,.026),IRON)
	for i in 6:
		var x := (i-2.5)*.6
		_structure.box(Vector3(x,.515,.973),Vector3(.589,.759,.027),walnut)
		_structure.panel(x,.427,.991,.522,.51,honey)
		_structure.panel(x,.79,.991,.522,.139,honey)
		for y: float in [.625,.79]:
			_pipe(Vector3(x,y,.99),Vector3(x,y,1.031),.025,GOLD)
	# Tray recessed at the back. Leave the loose mug at (.2,.94,.7)
	# and the outlet at (-.5,1.15,0) clear.
	_structure.box(Vector3(-1.132,.948,.347),Vector3(1.22,.016,.623),walnut)
	_structure.box(Vector3(-1.132,.957,.347),Vector3(1.173,.005,.577),honey)
	var brewer := Vector3(-1.38,.96,.326)
	# Only the fixed appliances rise beyond the existing counter collision.
	# Leave the working surface in front and beside the loose mug untouched.
	var tray := StaticBody3D.new()
	tray.name = "Coffee service"
	tray.collision_layer = preload("res://lib/layers.gd").WORLD | preload("res://lib/layers.gd").HAND_WORLD
	tray.collision_mask = 0
	tray.transform = _structure.frame
	add_child(tray)
	_service_shape(tray,brewer+Vector3(0,.286,0),Vector3(.455,.604,.49))
	_service_shape(tray,Vector3(-.938,1.062,.39),Vector3(.253,.233,.108))
	_service_shape(tray,Vector3(-.707,1.025,.44),Vector3(.14,.157,.149))
	_structure.box(brewer+Vector3(0,.286,-.161),Vector3(.425,.57,.16),IRON)
	_structure.box(brewer+Vector3(0,.041,0),Vector3(.453,.082,.484),INK)
	_structure.box(brewer+Vector3(0,.509,0),Vector3(.455,.165,.494),Color("8372ae"))
	_structure.panel(-1.38,1.47,.578,.395,.105,INK)
	_structure.lettering("BREW",Vector3(-1.421,1.47,.585),.2,.05,IVORY)
	_structure.panel(-1.237,1.47,.586,.048,.04,Color("87eb97"))
	_pipe(Vector3(-1.38,1.346,.382),Vector3(-1.38,1.391,.382),.085,INK)
	_pipe(Vector3(-1.38,1.042,.382),Vector3(-1.38,1.082,.382),.142,SILVER)
	_pipe(Vector3(-1.38,1.082,.382),Vector3(-1.38,1.244,.382),.127,Color("442333"))
	_pipe(Vector3(-1.38,1.244,.382),Vector3(-1.38,1.292,.382),.11,Color("98bbc4"))
	_pipe(Vector3(-1.38,1.292,.382),Vector3(-1.38,1.315,.382),.123,INK)
	for y: float in [1.104,1.264]:
		_bar(Vector3(-1.291,y,.382),Vector3(-1.181,y,.382),.026,.032,INK)
	_bar(Vector3(-1.181,1.104,.382),Vector3(-1.181,1.264,.382),.028,.032,INK)
	for i in 2:
		var p := Vector3(-1.011+i*.146,.96,.39)
		_pipe(p,p+Vector3.UP*(.245-i*.063),.049,IVORY)
		for j in 8-i*3:
			var rim := p+Vector3.UP*(.089+j*.021)
			_pipe(rim,rim+Vector3.UP*.009,.054,Color("d29c65"))
		var top := p+Vector3.UP*(.245-i*.063)
		_pipe(top,top+Vector3.UP*.002,.041,walnut)
	_structure.box(Vector3(-.707,1.006,.44),Vector3(.14,.092,.149),TEAL)
	for i in 6:
		_structure.box(Vector3(-.707,1.06,.386+i*.021),Vector3(.104,.061+i%3*.01,.016),IVORY if i<3 else Color("ed8298"))
	_structure.box(Vector3(-1.17,2.029,.023),Vector3(.947,.675,.048),IVORY)
	_structure.lettering("KEEP THIS",Vector3(-1.17,2.177,.055),.814,.157,INK)
	_structure.lettering("AREA CLEAN",Vector3(-1.17,1.905,.055),.849,.155,Color("aa3441"))


func _service_shape(tray: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.position = center
	collider.shape = shape
	tray.add_child(collider)


func _shift_board() -> void:
	_structure.box(Vector3(.654,1.979,.028),Vector3(2.242,1.288,.061),Color("6c3c39"))
	_structure.panel(.654,1.979,.064,2.134,1.179,Color("cc8c56"))
	_structure.panel(.275,2.414,.069,1.238,.207,INK)
	_structure.lettering("SHIFT SWAPS",Vector3(.275,2.414,.076),1.078,.127,IVORY)
	var notes := [IVORY,Color("ffa6b6"),Color("a7dad8"),Color("ffe18c")]
	for i in 6:
		var save := _structure.frame
		var at := Vector3(-.176+(i%3)*.416,1.681+floorf(i/3.0)*.416,.074)
		_structure.frame = save*Transform3D(Basis(Vector3.BACK, .082 if i%2 else -.12),at)
		_structure.panel(0,0,0,.303,.342,notes[i%4])
		_structure.panel(-.028,.093,.003,.179,.027,IRON)
		for line in 4:
			_structure.panel(-.016,-.093+line*.039,.003,.147+.032*((line+i)%3),.008,STEEL)
		_pipe(Vector3(0,.143,.002),Vector3(0,.143,.023),.016,Color("bd3541"))
		_structure.frame = save
	_structure.panel(1.299,2.013,.077,.644,.903,IVORY)
	_structure.panel(1.299,2.184,.083,.584,.472,Color("4783bd"))
	_pipe(Vector3(1.445,2.305,.085),Vector3(1.445,2.305,.088),.078,GOLD)
	_structure.face(Vector3(1.011,1.957,.09),Vector3(1.478,1.957,.09),Vector3(1.195,2.328,.09),TEAL)
	_structure.face(Vector3(1.148,1.958,.094),Vector3(1.587,1.958,.094),Vector3(1.408,2.18,.094),IRON)
	for i in 7:
		for j in 4:
			_structure.panel(1.058+i*.08,1.631+j*.082,.084,.067,.062,COPPER if i==5 and j==1 else SILVER)


func _crossword() -> void:
	# Printed insert on the south end of the table, opposite the loose can.
	_structure.panel(0,0,0,.343,.437,IVORY)
	_structure.lettering("LUNCH PUZZLE",Vector3(0,.171,.001),.306,.032,INK)
	_structure.panel(0,-.026,.001,.307,.307,INK)
	for row in 11:
		for col in 11:
			if (row*3+col*7)%13 in [2,6] or (row==5 and col in [1,9]):
				continue
			_structure.panel((col-5)*.0276,(row-5)*.0276-.026,.002,.025,.025,IVORY)


func _lunch_clock() -> void:
	for i in 2:
		var x := -2.8 if i==0 else 2.8
		_vent(x,2.279,2.248,.751)
	_structure.panel(0,1.047,.005,9.46,.109,STEEL)
	var center := Vector3(0,2.421,0)
	_pipe(center,center+Vector3.BACK*.105,.634,IRON)
	center.z = .109
	_pipe(center-Vector3.BACK*.008,center,.572,IVORY)
	for i in 12:
		var axis := Vector3.UP.rotated(Vector3.BACK,i*TAU/12)
		_bar(center+axis*.454,center+axis*.532,.028,.014,INK)
	center.z += .021
	_bar(center,center+Vector3(-.094,.298,0),.048,.02,IRON)
	_bar(center,center+Vector3(-.364,.233,.013),.031,.016,INK)
	_pipe(center,center+Vector3.BACK*.033,.056,COPPER)


func _boiler_trim(index: int) -> void:
	# Follow the vessel, including the slight axis offset of the rotated model.
	# Keep the two existing service ports on the sides of each shell clear.
	for height: float in [.262,.843,2.018,2.902]:
		for k in 28:
			var a := Vector3.BACK.rotated(Vector3.UP,k*TAU/28)*.657+Vector3.UP*height
			var d := Vector3.BACK.rotated(Vector3.UP,(k+1)*TAU/28)*.657+Vector3.UP*height
			_bar(a,d,.066,.035,IRON)
			if k%2==0:
				var radial := (a-Vector3.UP*height).normalized()
				_pipe(a,a+radial*.032,.021,SILVER)
	_structure.box(Vector3(0,1.457,.597),Vector3(.829,.762,.142),INK)
	_structure.panel(0,1.457,.672,.772,.705,IVORY)
	_structure.panel(0,1.669,.676,.766,.246,GOLD)
	_structure.lettering("HOT WATER",Vector3(0,1.669,.684),.705,.119,INK)
	_structure.lettering("B-01" if index==0 else "B-02",Vector3(0,1.338,.687),.676,.272,IRON)
	for side: int in [-1,1]:
		for h: float in [1.125,1.79]:
			_pipe(Vector3(side*.362,h,.674),Vector3(side*.362,h,.69),.014,STEEL)
	var gauge := Vector3(0,2.456,.623)
	_pipe(gauge,gauge+Vector3.BACK*.086,.241,IRON)
	gauge.z = .716
	_pipe(gauge-Vector3.BACK*.009,gauge,.203,IVORY)
	for i in 11:
		var axis := Vector3.UP.rotated(Vector3.BACK,(i-5)*.426)
		_bar(gauge+axis*.138,gauge+axis*.186,.015,.008,COPPER if i<3 else INK)
	gauge.z += .012
	_bar(gauge,gauge+Vector3(.069 if index==0 else -.099,.116,0),.016,.008,Color("c73646"))
	_pipe(gauge,gauge+Vector3.BACK*.012,.023,IRON)


func _daylight(hour: float) -> void:
	var day := smoothstep(5.8, 7.4, hour) * (1.0 - smoothstep(17.3, 19.4, hour))
	_sky.albedo_color = Color("#354069").lerp(Color("#fffaf1"), day)


func _bar(a: Vector3, b: Vector3, width: float, depth: float, color: Color) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.95 else Vector3.RIGHT).normalized()
	var save := _structure.frame
	_structure.frame = save * Transform3D(Basis(x, y, x.cross(y)), (a + b) / 2)
	_structure.box(Vector3.ZERO, Vector3(width, a.distance_to(b), depth), color)
	_structure.frame = save


func _steelwork() -> void:
	# Clear the light hangers and both ceiling trays. A shallower bridge over
	# the central run leaves the suspended guide signs visible from either end.
	for z: float in [-1.44, -6.04, -12.83, -19.94, -23.17, -28.57]:
		_structure.box(Vector3(16, 5.681, z), Vector3(31.98, 0.157, 0.28), IRON)
		_structure.box(Vector3(16, 5.586, z), Vector3(31.98, 0.045, 0.356), STEEL)
		for side: int in [-1, 1]:
			var center := 16.0 + side * 8.61
			_structure.box(Vector3(center, 4.921, z), Vector3(14.78, 0.144, 0.226), IRON)
			_structure.box(Vector3(center, 4.841, z), Vector3(14.792, 0.041, 0.295), STEEL)
			for i in 14:
				var x := center - 7.39 + i * 1.055
				var a := Vector3(x, 4.964 if i % 2 == 0 else 5.59, z)
				var b := Vector3(x + 1.055, 5.59 if i % 2 == 0 else 4.964, z)
				_bar(a, b, 0.095, 0.103, STEEL)
			for i in 8:
				var x := center - 7.253 + i * 2.072
				_structure.box(Vector3(x, 4.977, z), Vector3(0.265, 0.224, 0.245), IRON)
				for face: int in [-1, 1]:
					_structure.panel(x, 4.953, z + face * 0.13, 0.06, 0.063, SILVER)
			var brace := 16.0 + side * 1.25
			_bar(Vector3(brace, 4.96, z), Vector3(16, 5.623, z), 0.104, 0.163, IRON)


func _gallery() -> void:
	var edge := 30.32
	_structure.box(Vector3(31.146, 3.241, -19.69), Vector3(1.692, 0.164, 13.3), IRON)
	_structure.box(Vector3(31.146, 3.328, -19.69), Vector3(1.695, 0.046, 13.32), STEEL)
	for i in 10:
		var z := -13.09 - i * 1.466
		_structure.box(Vector3(edge, 3.848, z), Vector3(0.066, 1.092, 0.066), GOLD)
		_structure.box(Vector3(edge, 3.36, z), Vector3(0.131, 0.201, 0.163), IRON)
		if i % 2 == 0:
			_bar(Vector3(31.93, 2.494, z), Vector3(30.432, 3.175, z), 0.117, 0.13, STEEL)
			_structure.box(Vector3(31.928, 2.766, z), Vector3(0.127, 0.782, 0.279), IRON)
	for y: float in [3.53, 3.96, 4.373]:
		_structure.box(Vector3(edge, y, -19.69), Vector3(0.074, 0.063, 13.32), GOLD)
		for z: float in [-13.09, -26.284]:
			_structure.box(Vector3(31.143, y, z), Vector3(1.67, 0.068, 0.068), GOLD)
	# Looking east, the positive horizontal axis on the wall points south.
	_structure.frame = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(31.988, 0, -19.68))
	for x: float in [-4.52, 4.52]:
		_structure.box(Vector3(x, 4.38, 0.036), Vector3(1.57, 2.05, 0.072), IRON)
		_structure.panel(x, 4.36, 0.077, 1.374, 1.998, TEAL)
		_structure.panel(x, 4.93, 0.086, 0.845, 0.56, INK)
		_structure.panel(x, 4.93, 0.096, 0.728, 0.448, SILVER)
		_structure.box(Vector3(x + 0.475, 4.298, 0.134), Vector3(0.23, 0.076, 0.079), GOLD)
	_structure.panel(0, 4.521, 0.052, 5.296, 1.17, IRON)
	_structure.lettering("EAST GALLERY", Vector3(0, 4.775, 0.075), 4.43, 0.49, IVORY)
	_vent(-2.32, 1.574, 2.26, 0.924)
	_vent(0.416, 1.574, 2.26, 0.924)
	_structure.frame = Transform3D.IDENTITY


func _vent(x: float, y: float, w: float, h: float) -> void:
	_structure.box(Vector3(x, y, 0.038), Vector3(w, h, 0.076), STEEL)
	_structure.panel(x, y, 0.081, w - 0.133, h - 0.134, INK)
	for i in 6:
		_structure.box(Vector3(x, y + (i - 2.5) * (h - 0.154) / 6, 0.109),
				Vector3(w - 0.159, 0.066, 0.074), SILVER)


func _pipe(a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var axis := (b - a).normalized()
	var first := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.95 else Vector3.UP).normalized()
	var p := first * radius
	for i in 12:
		var q := first.rotated(axis, TAU * (i + 1) / 12) * radius
		_structure.face(a + p, a + q, b + q, color, b + p)
		_structure.face(a, a + q, a + p, color)
		_structure.face(b, b + p, b + q, color)
		p = q


func _mains() -> void:
	for i in 3:
		var x := 9.826 + i * 0.531
		var color: Color = [COPPER, TEAL, SILVER][i]
		var radius := 0.171 - i * 0.024
		var y := 4.138 + i * 0.158
		_pipe(Vector3(x, y, -0.04), Vector3(x, y, -22.582), radius, color)
		for j in 8:
			var p := Vector3(x, y, -0.67 - 3.079 * j)
			_pipe(p, p + Vector3.FORWARD * 0.174, radius + 0.049, IRON)
			_pipe(p - Vector3.BACK * 0.069, p + Vector3.FORWARD * 0.104, radius + 0.059, GOLD)
		for z: float in [-0.198, -22.458]:
			var p := Vector3(x, y, z)
			_pipe(p, Vector3(x, 5.78, z), radius, color)
			_pipe(Vector3(x, 5.58, z), Vector3(x, 5.786, z), radius + 0.073, STEEL)
	for z: float in [-6.04, -12.83, -19.94]:
		_structure.box(Vector3(10.285, 3.895, z), Vector3(2.057, 0.124, 0.173), IRON)
		for x: float in [9.344, 11.223]:
			_structure.box(Vector3(x, 4.36, z), Vector3(0.083, 0.952, 0.093), STEEL)
	# Dress the rectangular feed headers already present in the spec.
	for z: float in [-9.0, -16.5]:
		for x: float in [0.818, 1.974, 2.81]:
			_pipe(Vector3(x, 3.4, z), Vector3(x + 0.142, 3.4, z), 0.242, IRON)
		_pipe(Vector3(4.5, 4.813, z), Vector3(4.5, 5.089, z), 0.215, COPPER)
		_pipe(Vector3(4.5, 5.566, z), Vector3(4.5, 5.79, z), 0.34, IRON)



func _corridor() -> void:
	# Stay just inside the yellow paint. Shallow, dark expansion seams only.
	var seam := Color("#593e42")
	for i in 3:
		_structure.box(Vector3(14.291 + i * 1.709, 0.002, -14.226),
				Vector3(0.026, 0.003, 26.524), seam)
	for i in 17:
		var z := -1.718 - 1.562 * i
		_structure.box(Vector3(16, 0.0027, z), Vector3(6.819, 0.003, 0.032), seam)
		for side: int in [-1, 1]:
			var x := 16 + side * 3.22
			_structure.box(Vector3(x, 0.003, z - 0.089), Vector3(0.077, 0.003, 0.078), STEEL)
	for side: int in [-1, 1]:
		var axis := Vector3.RIGHT * side
		var center := Vector3(16 + side * 5.992, 0, -6.815)
		_structure.box(center + Vector3.UP * 1.573, Vector3(0.195, 2.849, 0.03), IRON)
		for i in 7:
			_structure.panel(center.x, 0.352 + i * 0.372, center.z + 0.026, 0.185, 0.175, GOLD)
		_structure.frame = Transform3D(Basis(Vector3.UP, -side * PI / 2),
				Vector3(16, 0, -5.86) + axis * 5.887)
		_structure.box(Vector3(0, 1.573, 0.035), Vector3(1.462, 0.976, 0.072), IRON)
		_structure.panel(0, 1.573, 0.08, 1.354, 0.871, TEAL if side > 0 else COPPER)
		_structure.lettering("EAST" if side > 0 else "WEST", Vector3(0, 1.76, 0.092), 1.139, 0.269, IVORY)
		_structure.lettering("GALLERY" if side > 0 else "TANK HALL",
				Vector3(0, 1.392, 0.092), 1.163, 0.162, IVORY)
		_structure.frame = Transform3D.IDENTITY
	# A continuous datum on the far wall makes the tall blue surfaces legible.
	for y: float in [0.24, 1.055]:
		_structure.panel(16.49, y, -29.984, 11.354, 0.105, STEEL)
	_structure.panel(16.49, 1.743, -29.969, 4.853, 0.882, IRON)
	_structure.panel(16.49, 1.743, -29.959, 4.746, 0.781, TEAL)
	_structure.lettering("NORTH HALL", Vector3(16.49, 1.743, -29.946), 3.988, 0.489, IVORY)
	_vent_wall()
	_grid_wall()


func _vent_wall() -> void:
	_structure.frame = Transform3D(Basis.IDENTITY, Vector3(28.841, 0, -29.99))
	for y: float in [2.143, 3.494]:
		_vent(0, y, 4.562, 1.13)
	_structure.frame = Transform3D.IDENTITY


func _grid_wall() -> void:
	# A blue service grid behind the 7G bay, with twin intake vents to its
	# west. The chunky bars part around the hung sector sign, never across it.
	_structure.frame = Transform3D(Basis.IDENTITY, Vector3(0, 0, -29.99))
	for y: float in [1.45, 3.15]:
		_vent(2.0, y, 1.9, 1.0)
	for i in 7:
		var x := 3.55 + i * 1.22
		if x > 6.5 and x < 10.5:
			_grid_bar(x, 0.25, 2.55)
			_grid_bar(x, 3.85, 5.3)
		else:
			_grid_bar(x, 0.25, 5.3)
	for y: float in [1.35, 4.0, 4.95]:
		_structure.box(Vector3(7.21, y, 0.018), Vector3(7.5, 0.07, 0.036), STEEL)
	_structure.frame = Transform3D.IDENTITY


func _grid_bar(x: float, a: float, b: float) -> void:
	_structure.box(Vector3(x, (a + b) / 2, 0.024), Vector3(0.075, b - a, 0.048), STEEL)


func _windows() -> void:
	# The frames are real geometry. Beyond them, silhouettes occupy a shallow
	# recess, so a glance from the side still sees the mullions in front.
	_window(Transform3D(Basis.IDENTITY, Vector3(16.486, 2.578, -29.996)), 10.906, 2.782, 7)
	_window(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0.006, 3.824, -13.208)), 15.854, 1.637, 10)
	_structure.frame = Transform3D.IDENTITY


func _window(frame: Transform3D, w: float, h: float, panes: int) -> void:
	_structure.frame = frame
	_vista.frame = frame
	_vista.panel(0, h / 2, 0.008, w, h, Color("#95ceed"))
	_vista.panel(0, h * 0.183, 0.018, w, h * 0.366, Color("#c4dfeb"))
	var dx := w / 16
	for i in 16:
		var x := -w / 2 + dx * i
		var ridge := Vector3(x + dx * 0.451, h * (0.405 + 0.155 * sin(i * 7.326)), 0.026)
		var a := Vector3(x, 0, 0.026)
		_vista.face(a, a + Vector3.RIGHT * dx, ridge, Color("#7c81a0"))
		var height := h * (0.142 + 0.049 * sin(i * 4.148))
		_vista.panel(x + dx / 2, height / 2, 0.036, dx, height, Color("#4c657b"))
		for j in 3:
			_vista.panel(x + dx * (0.25 + j * 0.25), height * 0.616, 0.041,
					dx * 0.117, height * 0.217, Color("#d8bf84"))
	for i in 3:
		var x := w * (0.204 + 0.071 * i)
		var height := h * (0.479 + 0.088 * i)
		_vista.panel(x, height / 2, 0.052, 0.122, height, IRON)
		for j in 3:
			_vista.panel(x, height - 0.102 - j * 0.227, 0.061, 0.127, 0.106, COPPER)
	_tower(-w * 0.314, h * 0.758)
	_tower(-w * 0.104, h * 0.922)
	_structure.box(Vector3(0, 0, 0.139), Vector3(w + 0.216, 0.134, 0.275), STEEL)
	_structure.box(Vector3(0, h, 0.098), Vector3(w + 0.176, 0.133, 0.192), IRON)
	_structure.box(Vector3(0, h * 0.464, 0.138), Vector3(w, 0.053, 0.067), IRON)
	for i in panes + 1:
		var x := (float(i) / panes - 0.5) * w
		_structure.box(Vector3(x, h / 2, 0.126), Vector3(0.106, h, 0.104), IRON)
		_structure.box(Vector3(x, h / 2, 0.182), Vector3(0.046, h, 0.032), STEEL)
		for y: float in [0.159, h - 0.161]:
			_structure.box(Vector3(x, y, 0.201), Vector3(0.067, 0.067, 0.033), SILVER)
		if i < panes and i % 3 != 1:
			var p := Vector3(x + 0.116, h * 0.563, 0.089)
			var q := p + Vector3(w / panes * 0.424, h * 0.312, 0)
			var offset := Vector3(0.092, 0, 0)
			_vista.face(p, p + offset, q + offset, Color("#cfebee"), q)


func _tower(x: float, height: float) -> void:
	var profile := [Vector2(0.322, 0), Vector2(0.25, 0.236), Vector2(0.199, 0.534),
			Vector2(0.188, 0.739), Vector2(0.202, 0.9), Vector2(0.224, 1)]
	for i in profile.size() - 1:
		var a: Vector2 = profile[i] * height
		var b: Vector2 = profile[i + 1] * height
		for j in 3:
			var start := [-1.0, -0.311, 0.675, 1.0]
			var color: Color = [Color("#81889f"), Color("#b1b4c1"), Color("#e4dccd")][j]
			_vista.face(Vector3(x + a.x * start[j], a.y, 0.067),
					Vector3(x + a.x * start[j + 1], a.y, 0.067),
					Vector3(x + b.x * start[j + 1], b.y, 0.067), color,
					Vector3(x + b.x * start[j], b.y, 0.067))
	_vista.panel(x, height * 0.984, 0.077, height * 0.459, height * 0.03, IRON)
