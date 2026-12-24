extends Node3D
## Stage props for the desktop opening. Everything is posed from the edit time,
## so a seek, a skipped frame and a second viewing produce the same result.
const Batch := preload("res://town/exteriors/batch.gd")
# Seconds from the start of the film, including the black leader.
const BELT := [28.59,28.88,29.215,29.57,29.90,30.23]
const CONDUCTOR := [35.11,35.81,36.46,37.195,37.90,38.755,39.88,40.52,40.94,41.31]
const SOLO := [41.78,42.24,42.47,42.95,43.11,43.44,43.66]
const WHEEL := [54.74,56.725,58.09,58.715,59.33]
const COUCH := [69.76,70.06,70.62,70.945]
const INSIDE := 66.274532   # the driveway shot goes into the wagon
const MUSIC := preload("res://town/opening/music.gd").ROOM
const LANE := Vector3(94.78,-.34,80.75)
const ORANGE := Color("f68026")
const GOLD := Color("ffca47")
const DARK := Color("842840")
const WHITE := Color("fff6d2")

var _paint := StandardMaterial3D.new()
var _pacifier := Node3D.new()
var _sax := Node3D.new()
var _baton := Node3D.new()
var _display := Node3D.new()
var _gag := Node3D.new()
var _beam := Node3D.new()
var _bundle := Node3D.new()
var _cycle := Node3D.new()
var _wheels: Array[Node3D] = []
var _crank := Node3D.new()
var _board := Node3D.new()
var _rod := Node3D.new()
var _group: Array[Node3D] = [_rod,_board,_pacifier,_sax,_bundle]


func setup(deck: Node3D, capsule: Node3D, bag: MeshInstance3D, finish: Material) -> void:
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for prop: Node3D in [_pacifier,_sax,_baton,_display,_gag,_beam,_bundle,_board,_rod]:
		add_child(prop)
	_checkout()
	_soother()
	_bicycle(finish)
	var wing := preload("res://town/opening/music.gd").new()
	wing.solo(_sax, finish)
	var stick := preload("res://town/exteriors/solids.gd").new()
	preload("res://town/opening/band.gd").baton(stick,Vector3(0,-.014,0),Vector3(0,.440,0),WHITE,DARK)
	stick.bake(_baton,"Baton",_paint,0)
	# These copies share the exact meshes and materials. Keep the originals
	# on their own stages, including the lamp on the moving fuel rod.
	_copy(_board,deck)
	_copy(_rod,capsule)
	var sack := MeshInstance3D.new()
	sack.mesh = bag.mesh
	sack.position = Vector3(-.25,-.524,0)
	_bundle.add_child(sack)


func _copy(target: Node3D, original: Node3D) -> void:
	for piece: Node in original.get_children():
		if piece is MeshInstance3D:
			var part := MeshInstance3D.new()
			part.mesh = piece.mesh
			part.transform = piece.transform
			target.add_child(part)


func _checkout() -> void:
	# In ordinary play the static total stays lit. The two inserts cover
	# the digits on this lane only while the conveyor passes the camera.
	var at := LANE + Vector3(1.27,1.531,.025)
	var price := Batch.new()
	price.panel(0,0,0,.264,.124,Color("182959"))
	price.lettering("0.00",Vector3.BACK*.002,.214,.066,Color("bcffff"))
	price.bake(_display,"Subtotal",_paint,0)
	_display.position = at
	var flash := Batch.new()
	flash.panel(0,0,0,.264,.124,Color("3c619c"))
	flash.lettering("NRA4EVER",Vector3.BACK*.002,.245,.077,Color("d3fcff"))
	flash.bake(_gag,"Override",_paint,0)
	_gag.position = at
	var light := Batch.new()
	light.box(Vector3.ZERO,Vector3(.493,.003,.059),Color("ff1545"))
	light.box(Vector3.UP*.002,Vector3(.491,.003,.012),WHITE)
	light.bake(_beam,"Scan",_paint,0)


func _soother() -> void:
	var b := Batch.new()
	# Profile the rubber shield around its axis, with a raised button
	# and a hanging pull ring. The same silhouette recurs after the scan.
	const RINGS := [Vector2(.004,-.094),Vector2(.036,-.075),Vector2(.021,-.024),
		Vector2(.112,-.011),Vector2(.114,.001),Vector2(.087,.018),
		Vector2(.05,.018),Vector2(.044,.041),Vector2(.0,.042)]
	const TINT := [GOLD,ORANGE,DARK,ORANGE,ORANGE,GOLD,DARK,ORANGE]
	for i in 32:
		var a := Vector3.UP.rotated(Vector3.BACK,i*TAU/32)
		var c := Vector3.UP.rotated(Vector3.BACK,(i+1)*TAU/32)
		for j in TINT.size():
			var p: Vector2 = RINGS[j]
			var q: Vector2 = RINGS[j+1]
			b.face(a*p.x+Vector3.BACK*p.y,c*p.x+Vector3.BACK*p.y,
					c*q.x+Vector3.BACK*q.y,TINT[j],a*q.x+Vector3.BACK*q.y)
		var hub := Vector3(0,-.067,.052)
		for j in 8:
			var u := Vector2.from_angle(TAU*j/8)
			var v := Vector2.from_angle(TAU*(j+1)/8)
			var p := hub + Vector3.BACK*u.y*.012
			var q := hub + Vector3.BACK*v.y*.012
			b.face(p+a*(.069+u.x*.012),p+c*(.069+u.x*.012),
					q+c*(.069+v.x*.012),WHITE if j<4 else DARK,q+a*(.069+v.x*.012))
	b.bake(_pacifier,"Soother",_paint,0)


func _click(t: float, hit: float) -> float:
	# Quick compression and a longer rubber rebound.
	return smoothstep(hit-.06,hit,t) - smoothstep(hit,hit+.126,t)


func _accents(t: float, hits: Array) -> float:
	var pulse := 0.
	for hit: float in hits:
		pulse += _click(t,hit)
	return pulse


func _belt(frame: float, t: float) -> void:
	_display.visible = frame < 741
	_gag.visible = frame >= 741 and frame < 746
	# Three tones are six frames apart. The last one carries over the
	# camera cut to the trolley, where the total is visible on the left.
	var phase := fposmod(frame-735.,6.)
	_beam.visible = frame >= 735 and phase < 2.45
	_beam.position = LANE + Vector3(.724,.968,.245-.102*phase)
	var pulse := _accents(t,BELT)
	# Keep the little ring in front of the cereal, then lift straight up
	# on the left of the display so no part of the lettering is covered.
	var pass_by := smoothstep(659.,731.5,frame)
	var enter := smoothstep(27.79,28.54,t)
	var lift := smoothstep(30.84,31.22,t)
	var aisle := smoothstep(29.70,30.31,t)
	var x := -2.85+1.315*enter+2.63*pass_by-.371*smoothstep(28.75,30.16,t)
	_pacifier.position = LANE + Vector3(x-.072*lift,
		1.13+.059*(1.-pulse)+.065*sin(PI*pass_by)+.74*lift,.48-.361*aisle)
	_pacifier.rotation = Vector3(-.27+.26*pulse,.21-.72*lift,-.25+.61*pulse+TAU*lift)
	_pacifier.scale = Vector3.ONE*(1.-pulse*.16)


func _solo(t: float) -> void:
	var kick := _accents(t,SOLO)
	var run := clampf((t-41.49)/2.12,0,1)
	# Let the leaf swing clear of the bell before crossing the jamb.
	var exit := 2.17+1.99*run+1.66*smoothstep(.756,.999,run)
	var turn := smoothstep(.12,.73,run)
	_sax.position = MUSIC * Vector3(-exit,.69+.146*kick,-2.54-.42*turn)
	_sax.rotation = Vector3(.16,PI+1.02+.26*sin(11.*t),.14+.25*kick)
	_sax.scale = Vector3.ONE*.83


func _bar(b: Batch, a: Vector3, end: Vector3, width: float, paint: Color) -> void:
	var y := a.direction_to(end)
	var x := y.cross(Vector3.BACK).normalized()
	b.frame = Transform3D(Basis(x,y,x.cross(y)),(a+end)*.5)
	b.box(Vector3.ZERO,Vector3(width,a.distance_to(end),width),paint)
	b.frame = Transform3D.IDENTITY


# A rack over the back wheel carries the instrument from the music wing.
func _bicycle(finish: Material) -> void:
	add_child(_cycle)
	var ink := Color("291933")
	var rose := Color("ec3b69")
	var steel := Color("b8cbe0")
	var frame := Batch.new()
	var rear := Vector3(.496,.302,0)
	var fork := Vector3(-.492,.302,0)
	var neck := Vector3(-.383,.796,0)
	var saddle := Vector3(.158,.813,0)
	var crank := Vector3(.052,.27,0)
	_bar(frame,rear,crank,.042,rose)
	_bar(frame,rear,saddle,.041,rose)
	_bar(frame,crank,saddle,.044,rose)
	_bar(frame,crank,neck,.054,rose)
	_bar(frame,saddle,neck,.047,rose)
	_bar(frame,fork,neck,.044,rose)
	_bar(frame,neck,Vector3(-.34,.942,0),.03,steel)
	frame.box(Vector3(-.34,.954,0),Vector3(.042,.043,.55),steel)
	for side: int in [-1,1]:
		frame.box(Vector3(-.34,.954,side*.244),Vector3(.053,.053,.125),ink)
	frame.box(Vector3(.17,.84,0),Vector3(.233,.076,.174),ink)
	_bar(frame,rear,Vector3(.63,.652,0),.018,steel)
	_bar(frame,saddle,Vector3(.344,.652,0),.022,steel)
	frame.box(Vector3(.502,.652,0),Vector3(.52,.036,.28),steel)
	frame.bake(_cycle,"Frame",finish,0)
	# The arms stand opposite each other on a toothed ring, with a pedal at each end.
	_crank.position = crank
	_cycle.add_child(_crank)
	var arms := Batch.new()
	for j in 18:
		_bar(arms,.088*Vector3.UP.rotated(Vector3.BACK,j*TAU/18.)+Vector3(0,0,.05),.088*Vector3.UP.rotated(Vector3.BACK,(j+1)*TAU/18.)+Vector3(0,0,.05),.014,steel)
		if j%6 == 0:
			_bar(arms,Vector3(0,0,.05),.088*Vector3.UP.rotated(Vector3.BACK,j*TAU/18.)+Vector3(0,0,.05),.012,steel)
	for side: int in [-1,1]:
		arms.box(Vector3(0,.075*side,side*.077),Vector3(.022,.165,.018),steel)
	arms.box(Vector3.ZERO,Vector3(.034,.034,.168),steel)
	arms.bake(_crank,"Crank",finish,0)
	for side: int in [-1,1]:
		var pedal := Node3D.new()
		_crank.add_child(pedal)
		pedal.position = Vector3(0,.150*side,side*.138)
		var tread := Batch.new()
		tread.box(Vector3.ZERO,Vector3(.105,.024,.105),GOLD)
		tread.bake(pedal,"Pedal",finish,0)
	for hub: Vector3 in [rear,fork]:
		var wheel := Node3D.new()
		_cycle.add_child(wheel)
		_wheels.append(wheel)
		wheel.position = hub
		var rim := Batch.new()
		for j in 36:
			var a := Vector3.UP.rotated(Vector3.BACK,j*TAU/36.)
			var c := Vector3.UP.rotated(Vector3.BACK,(j+1)*TAU/36.)
			_bar(rim,.277*a,.277*c,.052,ink)
			_bar(rim,.246*a,.246*c,.018,steel)
			if j%3 == 0:
				_bar(rim,Vector3.ZERO,.246*a,.008,steel)
		rim.box(Vector3.ZERO,Vector3(.047,.047,.104),GOLD)
		rim.box(Vector3(0,.214,0),Vector3(.083,.023,.014),ORANGE)
		rim.bake(wheel,"Wheel",finish,0)


# How far out from the drive's middle it swings: to the pavement, and clear of the mailbox.
func _bend(x: float) -> float:
	return 1.95*smoothstep(18.3,24.5,x)+2.35*(1.-smoothstep(10.6,15.2,x))


# The drive lies a little above the pavement on either side of it.
func _floor(x: float) -> float:
	return -.258-.08*smoothstep(17.,17.5,x)-.075*(1.-smoothstep(11.6,14.8,x))


func _pass_car(t: float) -> void:
	# Along the pavement, over the foot of the drive, and out again round the hedge.
	var distance := 7.25*(t-64.38)
	var x := 13.86-distance
	var front := _floor(x-.492)
	var rear := _floor(x+.496)
	_cycle.position = Vector3(x,(front+rear)*.5,9.915+_bend(x))
	_cycle.rotation = Vector3(0,atan((_bend(x-.05)-_bend(x+.05))/.1),atan((rear-front)/.988))
	for wheel in _wheels:
		wheel.rotation.z = distance/.302
	_crank.rotation.z = distance/.302/2.6   # geared up
	for pedal in _crank.get_children():
		if pedal is not MeshInstance3D:
			pedal.rotation.z = -_crank.rotation.z   # a pedal stays level
	_sax.position = _cycle.to_global(Vector3(.49,.654,0))
	_sax.rotation = Vector3(.08,-.24,.08+.132*_click(t,64.41))
	_sax.scale = Vector3.ONE*.58


# Leave the bicycle's track across the drive (director.gd, lay_tracks).
func roll(marks: Node, t: float) -> void:
	if t >= INSIDE:
		return
	_pass_car(t)
	for wheel in _wheels:
		marks.roll(wheel.get_instance_id(),_cycle.to_global(wheel.position+Vector3.DOWN*.302),.052,7.25)


func _couch(t: float) -> void:
	# Five familiar props rush in from the back yard, past the front of the sofa,
	# hesitate, then jump together. Their lowest points meet the cushions at 71.72.
	var jump := clampf((t-71.16)/.56,0,1)
	var thump := _click(t,71.72)
	var bob := maxf(0.,sin(PI*clampf((t-71.72)/.20,0,1)))
	var pulse := _accents(t,COUCH)
	for i in _group.size():
		var prop := _group[i]
		var pass_by := smoothstep(68.23+i*.103,69.47+i*.088,t)
		var late := maxf(0.,69.47+i*.088-t)   # seconds before it stops
		var z := -1.75+(2-i)*.318-5.4*late*late/(late+.6)
		var y := .171 + .144*absf(sin((t-68.26)*PI*5.6))*(1.-pass_by)
		y += jump*(.268-.171)+1.62*jump*(1.-jump)+.048*bob
		y -= .33*(1.-smoothstep(-6.,-5.6,z))   # the yard lies lower than the step
		var pivot := Vector3(lerpf(3.42,3.067,smoothstep(-4.3,-3.,z))+.55*jump,y,z)   # through the middle of the door
		var lean := (pass_by-1.)*.71+.115*sin(i*2.6+3.*t)+.18*thump
		var size := 1.
		var height := .0
		match i:
			0:
				size = 1.37
				height = .158
			1:
				size = .81
				height = .50
			2:
				size = 1.16+.36*pulse
				height = .138
				pivot.y += .18*(1.-jump)+.06*pulse
			3:
				size = .455
			4:
				size = .675
		prop.scale = Vector3.ONE*size
		prop.rotation = Vector3(0,-PI/2,lean)
		if prop == _board:
			prop.rotation = Vector3(0,-1.28,PI/2+lean)
		elif prop == _sax:
			prop.rotation.y += .18
		elif prop == _pacifier:
			prop.rotation.x = -.22*pulse
		if prop == _board or prop == _rod:
			# Let the deck and rod lean about their lower ends.
			pivot += prop.basis.y*height if prop == _rod else prop.basis.x*height
		else:
			pivot.y += height*size
		prop.position = pivot


func pose(frame: float, t: float, shot: int, cart: Node3D, wagon: Node3D) -> void:
	var home := shot == 1629
	_pacifier.visible = shot == 647 or (shot == 747 and t >= 32.58) or home or shot == 1297
	_cycle.visible = shot == 1454 and t < INSIDE
	_sax.visible = shot == 996 or home or _cycle.visible
	_baton.visible = shot == 839 or shot == 935
	_board.visible = home
	_rod.visible = home
	_bundle.visible = home
	_display.hide()
	_gag.hide()
	_beam.hide()
	if shot == 647:
		_belt(frame,t)
	elif shot == 747:
		var up := smoothstep(32.78,33.21,t)
		var pulse := _click(t,33.72)+_click(t,33.99)+_click(t,34.46)
		_pacifier.position = cart.to_global(Vector3(.252,1.02+.465*up+.072*pulse,.128))
		_pacifier.rotation = Vector3(.54,-.48,.32-.59*pulse)
		_pacifier.scale = Vector3.ONE*(1.24-.19*pulse)
	elif _baton.visible:
		var beat := _accents(t,CONDUCTOR)
		_baton.position = MUSIC * Vector3(.16+.19*sin(6.4*t),1.55-.18*beat,-4.19)
		_baton.rotation = Vector3(-.24,PI,.41+.46*sin(t*7.)+.67*beat)
	elif shot == 996:
		_solo(t)
	elif shot == 1297 and _pacifier.visible:
		var pulse := _accents(t,WHEEL)
		_pacifier.transform = wagon.global_transform * Transform3D(
			Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,-.12-.42*pulse)*Basis(Vector3.BACK,.18+.33*pulse),
			Vector3(.4,1.207+.039*pulse,-.161-.048*pulse))
		_pacifier.scale = Vector3.ONE*(.73-.19*pulse)
	elif _cycle.visible:
		_pass_car(t)
	elif home:
		_couch(t)
