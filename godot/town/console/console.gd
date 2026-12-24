# A three-column lunch puzzle, independent of the town's actual power grid.
# Only the existing hand controls and the block's breaker can change the lights.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const DIALS := [&"moving core dial", &"moving coolant dial", &"moving flow knob"]
const BUTTONS := [&"moving start button", &"moving vent button", &"moving scram button", &"moving klaxon lever"]
const ROUNDS := [Vector3i(1,2,1), Vector3i(2,1,0), Vector3i(1,0,2), Vector3i(0,1,1)]
const INK := Color("221c37")
const RIM := Color("474064")
const GRAY := Color("a899bd")
const CREAM := Color("ffecba")
const MINT := Color("65ffab")
const ROSE := Color("ff8099")
const GOLD := Color("ffe35a")
const PALE := Color("a9d7d2")

var picks := Vector3i.ZERO
var round_number := 0
var won := false
var powered := true
var _district: String
var _dials: Array[Knob] = []
var _lamps: Array[MeshInstance3D] = []
var _screens: Array[MeshInstance3D] = []
var _paint := StandardMaterial3D.new()
var _glow := StandardMaterial3D.new()
var _case := Batch.new()
var _night := Batch.new()
var _overhead: MeshInstance3D = null


func setup(app: Node, lot: Dictionary) -> void:
	var rect: Rect2 = lot.rect
	position = Vector3(rect.position.x, lot.floor, rect.end.y)
	_district = lot.block
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_glow.vertex_color_use_as_albedo = true
	_glow.vertex_color_is_srgb = true
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dials.resize(3)
	for node in get_tree().get_nodes_in_group(Holdable.GROUP):
		if node is Knob:
			var i := DIALS.find(node.part.name)
			if i >= 0:
				_dials[i] = node
				node.turned.connect(_turn.bind(i))
	for node in get_tree().get_nodes_in_group(PushButton.GROUP):
		if node is PushButton and node.part:
			var i := BUTTONS.find(node.part.name)
			if i >= 0:
				node.pressed.connect(_press.bind(i))
	_cabinet()
	_rack(6.04, false)
	_rack(9.96, true)
	_bank(-1)
	_bank(1)
	_hanging_screen()
	_case.bake(self, "Panel trim", _paint, 38)
	_case = null
	_overhead = _lit(_night, "Console glow")
	_night = null
	app.grid.power_changed.connect(_power)
	_power(_district, app.grid.has_power(app.index.plant))


func _power(block: String, on: bool) -> void:
	if block == _district:
		powered = on
		_show(2 if won else 0)


func _turn(direction: int, column: int) -> void:
	var row := posmod(picks[column] + direction, 3)
	if column == 2:
		row = roundi(_dials[2].share() * 2.0)
	if picks[column] == row:
		return
	picks[column] = row
	won = false
	_show(0)


func _press(_hand: XRController3D, button: int) -> void:
	if not powered:
		return
	var sound := "knob_click"
	var mode := 0
	match button:
		0:
			won = picks == ROUNDS[round_number]
			mode = 2 if won else 1
			sound = "toaster_ding" if won else "alarm_clock_click"
		1:
			round_number = (round_number + 1) % ROUNDS.size()
			won = false
		2:
			picks = Vector3i.ZERO
			for dial in _dials:
				if dial:
					dial.turn_to(0.0)
			won = false
		3:
			mode = 2 if won else 3
			sound = "microwave_ding"
	_show(mode)
	Sounds.play(sound, to_global(Vector3(8.78,1.5,-26.92)), -10.0)


func _show(mode: int) -> void:
	for i in _lamps.size():
		var row: int = (ROUNDS[round_number] if i >= 3 else picks)[i % 3]
		_lamps[i].position.y = -.28 * row
		_lamps[i].visible = powered
	for i in _screens.size():
		_screens[i].visible = powered and (i == mode or i == 4)
	if _overhead:
		_overhead.visible = powered


func _lit(batch: RefCounted, title: String) -> MeshInstance3D:
	batch.bake(self, title, _glow, 32)
	return get_child(-1) as MeshInstance3D


func _rack(x: float, reference: bool) -> void:
	var tint := GOLD if reference else MINT
	_case.box(Vector3(x,1.44,-27.085),Vector3(1.397,1.038,.056),INK)
	_case.box(Vector3(x,1.44,-27.054),Vector3(1.345,.991,.019),RIM)
	_case.lettering("MATCH THIS" if reference else "YOUR DIALS",
			Vector3(x,1.866,-27.031),1.09,.072,CREAM)
	for i in 3:
		var cx := x + (i - 1) * .45
		_case.lettering(["CORE", "COOLANT", "FLOW"][i],Vector3(cx,1.003,-27.03),.35,.05,CREAM)
		for row in 3:
			var cy := 1.71 - row * .28
			_case.box(Vector3(cx,cy,-27.049),Vector3(.29,.215,.043),INK)
			_case.panel(cx,cy,-27.024,.216,.153,Color("4f485c"))
			_case.panel(cx,cy,-27.02,.183,.133,Color("292941"))
			_case.panel(cx,cy+.047,-27.014,.161,.011,GRAY)
		var lit := Batch.new()
		lit.panel(cx,1.71,-27.008,.177,.132,tint)
		lit.panel(cx,1.747,-27.005,.139,.02,CREAM)
		_lamps.append(_lit(lit, "Lunch light"))
	# Freestanding backs and feet make the screens solid from the service aisle.
	_case.box(Vector3(x,2.038,-27.3),Vector3(.68,.093,.32),INK)
	_case.box(Vector3(x,2.432,-27.30),Vector3(1.43,.731,.524),INK)
	_case.box(Vector3(x,2.432,-27.03),Vector3(1.366,.665,.058),GRAY)
	_case.box(Vector3(x-.084,2.432,-26.994),Vector3(1.089,.595,.048),RIM)
	_case.panel(x-.084,2.432,-26.964,1.015,.524,Color("112737"))
	for i in 7:
		_case.panel(x+.55,2.286+i*.055,-26.989,.139,.022,INK)
	_case.panel(x+.55,2.187,-26.988,.099,.039,ROSE)
	if reference:
		return
	for i in 5:
		var screen := Batch.new()
		var cx := x - .084 if i == 4 else 9.96-.084
		var c := [MINT,ROSE,GOLD,MINT,MINT][i] as Color
		var title := ["BREAK TIME", "NO DONUT", "YOU WIN", "HINT", "LUNCH SHIFT"][i] as String
		var hint := ["PRESS START", "TRY AGAIN", "VENT = NEXT", "MATCH ROWS", "TURN DIALS"][i] as String
		screen.lettering(title,Vector3(cx,2.553,-26.952),.886,.107,c)
		screen.lettering(hint,Vector3(cx,2.273,-26.952),.839,.072,c)
		for n in 30:
			var peak := .018 + .081 * pow(maxf(0.0,cos(n*.59)),6)
			screen.panel(cx+(n-14.5)*.029,2.401,-26.95,.018,peak,c)
		_screens.append(_lit(screen, "Break display"))


func _cabinet() -> void:
	for x in [5.136, 10.864]:
		for i in 14:
			_case.box(Vector3(x,1.07+.054*i,-27.08),Vector3(.126,.026,.052),INK)
	for rect in [Vector3(7.17,1.54,.126),Vector3(7.62,1.54,.126),Vector3(7.24,1.18,.107),
			Vector3(8.2,1.51,.239),Vector3(8.66,1.5,.066),Vector3(8.9,1.5,.066),
			Vector3(9.06,1.7,.087),Vector3(8.77,1.17,.057)]:
		_ring(Vector3(rect.x,rect.y,-26.97),rect.z,.016,INK)
	var center := Vector3(8.2,1.51,-26.923)
	for i in 21:
		var v := Vector3.UP.rotated(Vector3.BACK, (i-10)*.228)
		var tangent := v.cross(Vector3.BACK)*(.007 if i%5==0 else .003)
		var a := center + v * (.143 if i%5==0 else .173)
		var b := center + v * .206
		_case.face(a+tangent,b+tangent,b-tangent,INK if i>3 else ROSE,a-tangent)
	_ring(center,.005,.042,RIM)
	# A taped, off-square reminder in the space between the controls.
	var note := Vector3(7.625,1.184,-26.959)
	_case.frame = Transform3D(Basis(Vector3.BACK,.081),note)
	_case.box(Vector3.ZERO,Vector3(.315,.286,.005),GOLD)
	_case.panel(0,.14,.006,.16,.053,CREAM)
	_case.lettering("LUNCH",Vector3(0,.058,.008),.22,.052,INK)
	_case.lettering("Match lights",Vector3(0,-.003,.008),.269,.034,INK)
	_case.lettering("then START",Vector3(0,-.067,.008),.24,.034,INK)
	_case.frame = Transform3D.IDENTITY
	for x in [6.853,9.145]:
		for y in [1.002,1.755]:
			_case.box(Vector3(x,y,-26.974),Vector3(.025,.025,.019),INK)
	for i in 4:
		var x := 7.208 + .988*i
		_case.box(Vector3(x,.369,-26.591),Vector3(.95,.605,.033),RIM)
		_case.panel(x,.369,-26.563,.905,.565,Color("705795"))
		for j in 5:
			_case.panel(x,.213+j*.048,-26.553,.611,.021,INK)


func _ring(center: Vector3, radius: float, width: float, tint: Color) -> void:
	for i in 40:
		var a := Vector3.RIGHT.rotated(Vector3.BACK, TAU*i/40)
		var b := Vector3.RIGHT.rotated(Vector3.BACK, TAU*(i+1)/40)
		_case.face(center+a*radius,center+a*(radius+width),center+b*(radius+width),
				tint,center+b*radius)


# The east wing mirrors the west, so mirrored quads flip their winding.
func _quad(batch: Batch, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		tint: Color, flip: bool) -> void:
	if flip:
		batch.face(a, d, c, tint, b)
	else:
		batch.face(a, b, c, tint, d)


func _on_bank(fx: float, lx: float, t: float, z: float) -> Vector3:
	return Vector3(lerpf(fx, lx, t), lerpf(1.05, 1.68, t), z)


func _bank(s: int) -> void:
	# A slanted bank leans out of each wing upstand over the counter, facing
	# the seated operator: cream and pale teal bays ringed in ink, with
	# clustered indicator lights, closing the horseshoe without blank boxes.
	var flip := s > 0
	var fx := 8.0 + s * 3.905
	var lx := 8.0 + s * 3.66
	var o := Vector3(-s * 0.932, -0.362, 0.0)
	var z0 := -23.55
	var z1 := -26.9
	_quad(_case, Vector3(fx, 1.05, z0), Vector3(fx, 1.05, z1),
			Vector3(lx, 1.68, z1), Vector3(lx, 1.68, z0), GRAY, flip)
	_quad(_case, Vector3(lx, 1.68, z0), Vector3(lx, 1.68, z1),
			Vector3(fx, 1.68, z1), Vector3(fx, 1.68, z0), INK, flip)
	if flip:
		_case.face(Vector3(fx, 1.05, z0), Vector3(fx, 1.68, z0), Vector3(lx, 1.68, z0), GRAY)
		_case.face(Vector3(fx, 1.05, z1), Vector3(lx, 1.68, z1), Vector3(fx, 1.68, z1), GRAY)
	else:
		_case.face(Vector3(fx, 1.05, z0), Vector3(lx, 1.68, z0), Vector3(fx, 1.68, z0), GRAY)
		_case.face(Vector3(fx, 1.05, z1), Vector3(fx, 1.68, z1), Vector3(lx, 1.68, z1), GRAY)
	for i in 3:
		var za := lerpf(z0, z1, i / 3.0) - 0.1
		var zb := lerpf(z0, z1, (i + 1) / 3.0) + 0.1
		var zc := (za + zb) / 2.0
		_quad(_case, _on_bank(fx, lx, 0.1, za) + o * 0.012,
				_on_bank(fx, lx, 0.1, zb) + o * 0.012,
				_on_bank(fx, lx, 0.9, zb) + o * 0.012,
				_on_bank(fx, lx, 0.9, za) + o * 0.012, INK, flip)
		_quad(_case, _on_bank(fx, lx, 0.16, za - 0.06) + o * 0.02,
				_on_bank(fx, lx, 0.16, zb + 0.06) + o * 0.02,
				_on_bank(fx, lx, 0.84, zb + 0.06) + o * 0.02,
				_on_bank(fx, lx, 0.84, za - 0.06) + o * 0.02,
				CREAM if i == 1 else PALE, flip)
		_quad(_night, _on_bank(fx, lx, 0.62, zc + 0.31) + o * 0.028,
				_on_bank(fx, lx, 0.62, zc - 0.31) + o * 0.028,
				_on_bank(fx, lx, 0.78, zc - 0.31) + o * 0.028,
				_on_bank(fx, lx, 0.78, zc + 0.31) + o * 0.028,
				PALE if i == 1 else CREAM, flip)
		for row in 2:
			var t := 0.25 + row * 0.2
			for k in 3:
				var zd := zc + (k - 1) * 0.26
				var tint: Color = [GOLD, MINT, ROSE, MINT, GOLD, ROSE][(i + row * 3 + k) % 6]
				_quad(_night, _on_bank(fx, lx, t - 0.045, zd + 0.032) + o * 0.028,
						_on_bank(fx, lx, t - 0.045, zd - 0.032) + o * 0.028,
						_on_bank(fx, lx, t + 0.045, zd - 0.032) + o * 0.028,
						_on_bank(fx, lx, t + 0.045, zd + 0.032) + o * 0.028, tint, flip)
	# A twisted quad carries the bank round the inside corner onto the north
	# upstand, reading as a curved chamfer, skirted down to the corner cap.
	var tx := 8.0 + s * 2.7
	var tz := -27.105
	_quad(_case, Vector3(fx, 1.05, z1), Vector3(tx, 1.05, tz),
			Vector3(tx, 1.68, tz), Vector3(lx, 1.68, z1), CREAM, flip)
	_quad(_case, Vector3(fx, 0.775, z1), Vector3(tx, 0.775, tz),
			Vector3(tx, 1.05, tz), Vector3(fx, 1.05, z1), RIM, flip)
	_quad(_case, Vector3(lx, 1.68, z1), Vector3(tx, 1.68, tz),
			Vector3(fx, 1.68, tz), Vector3(fx, 1.68, z1), INK, flip)


func _hanging_screen() -> void:
	# The big angled duty monitor hangs over the bay on two ceiling straps,
	# tipped down toward the stool. Its glow sleeps with the district power.
	var tilt := Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3(8.0, 3.6, -26.3))
	_case.frame = tilt
	_case.box(Vector3.ZERO, Vector3(2.14, 1.32, 0.17), INK)
	_case.box(Vector3(0, 0, 0.05), Vector3(2.02, 1.2, 0.1), RIM)
	_case.box(Vector3(0, 0, 0.075), Vector3(1.94, 1.12, 0.06), Color("112737"))
	_night.frame = tilt
	_night.panel(0, 0.02, 0.108, 1.8, 0.94, Color("163550"))
	for i in 4:
		_night.panel(-0.54 + i * 0.36, 0.02, 0.114, 0.016, 0.94, PALE)
	for i in 3:
		_night.panel(0, -0.28 + i * 0.3, 0.114, 1.8, 0.016, PALE)
	for n in 24:
		_night.panel(-0.69 + n * 0.06, -0.13, 0.12, 0.034,
				0.05 + 0.17 * pow(maxf(0.0, sin(n * 0.7)), 2.0), GOLD)
	_case.frame = Transform3D.IDENTITY
	_night.frame = Transform3D.IDENTITY
	for x: float in [7.2, 8.8]:
		_case.box(Vector3(x, 4.93, -25.93), Vector3(0.075, 1.84, 0.075), INK)
		_case.box(Vector3(x, 5.79, -25.93), Vector3(0.21, 0.08, 0.21), RIM)
