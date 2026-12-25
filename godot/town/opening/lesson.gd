extends Node3D
## Two opening inserts, evaluated at absolute edit time. No physics, timers,
## or camera movement outside the director's shots. Only the hall bell also rings outside the film.
const Fittings := preload("res://town/exteriors/fittings.gd")
const Way := preload("res://town/wayfinding/wayfinding.gd")
const Cues := preload("res://town/opening/cues.gd")
const SLATE := Color("121416")
const CHALK := Color("fff1cb")
const RED := Color("cb352b")
const INK := Color("2c1b28")
const GOLD := Color("ffbe3d")
const METAL := Color("72758b")
const STEEL := Way.STEEL      # screws
const DIAL := Color("ffd289")
const GONG := Color("ed5a38")
const FELT := Color("442f37")
const WOOD := Color("d59548")
const WORN := Color("d4d2cc")
const PLATE := Color("ffe5b8")
const LETTER := Color("ad281d")
const TREFOIL := Color("cd5b26")
const LIP := Color("fd673f")
const INSIDE := Color("a72127")
const FLOOR := Color("561f2a")
const SHELL := Color("e8a939")
const GLASS := Color("b6c7ea")
const SHAFT := Color("c8cad8")
const ARM := Color("ef6b29")
const NEON := Color("b6ff2e")
# What each colour is painted on (docs/materials.md). Chalk lines, lamps and the rod shine by themselves and stay plain.
const MADE_CLASS := {INK: "painted_metal", RED: "enamel", DIAL: "paper", METAL: "steel", STEEL: "steel", GOLD: "brass",
		GONG: "enamel", FELT: "knit", WOOD: "pine", CHALK: "plaster", WORN: "plaster"}
const MADE_STATION := {INK: "painted_metal", GOLD: "painted_metal", METAL: "painted_metal", STEEL: "steel", RED: "enamel",
		PLATE: "enamel", LETTER: "painted_metal", TREFOIL: "painted_metal", LIP: "enamel", INSIDE: "enamel", FLOOR: "enamel",
		CHALK: "painted_metal", SHELL: "plastic", SHAFT: "steel", ARM: "enamel"}
const MADE_PAD := {INK: "rubber"}
# Keep the chalk animation in board coordinates. Its local +X runs north along the west wall.
const CLASS := Vector3(-125.62,1.22,-.68)
## Where the push through the window ends and the lesson begins.
const START := Vector3(-123.15,1.33,-.58)
const AIM := Vector3(-125.62,.83,-3.58)
const FOV := 40.
const BAY := preload("res://town/works/site.gd").ENTRY + Vector3(-8,0,-26)
# The hall bell outside the film.
const Swing := preload("res://town/fronts/swing.gd")
const COMING := 3.0       # seconds from the door until it rings: by then you stand in the hall
const RINGING := 4.1      # seconds the striker works in the recording. The rest of it is the gong's hum
const PEACE := 300000     # milliseconds before it rings again

var _school := Node3D.new()
var _plant := Node3D.new()
var _paint := StandardMaterial3D.new()      # shines by itself
var _solid := StandardMaterial3D.new()
var _chalk := Node3D.new()
var _eraser := Node3D.new()
var _minute := Node3D.new()
var _hammer := Node3D.new()
var _gong := AudioStreamPlayer3D.new()
var _ringing: Tween
var _peace_until := 0
var _track := PackedVector3Array()
var _marks: Array[Node3D] = []
var _hood := Node3D.new()
var _alarm := Node3D.new()
var _slide := Node3D.new()
var _ram: Node3D
var _grip := Node3D.new()
var _jaws: Array[Node3D] = []
var _rod := Node3D.new()


func setup(app: Node) -> void:
	for paint: StandardMaterial3D in [_paint,_solid]:
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_solid.roughness = .8
	_school.position = CLASS
	_school.rotation.y = PI * .5
	_plant.position = BAY
	add_child(_school)
	add_child(_plant)
	_classroom()
	_bell(app)
	_station()


func pose(camera: Camera3D, seconds: float) -> void:
	_school.visible = seconds < 22.2
	_plant.visible = not _school.visible
	if _school.visible:
		_class_pose(camera, seconds)
	else:
		_plant_pose(camera, seconds)


func _view(camera: Camera3D, eye: Vector3, focus: Vector3, degrees: float) -> void:
	if camera is XRCamera3D:
		return
	camera.fov = degrees
	camera.global_transform = Transform3D(Basis.looking_at(focus-eye),eye)


func _batch(made: Dictionary) -> Fittings:
	var b := Fittings.new()
	b.made = made
	return b


func _classroom() -> void:
	var b := Fittings.new()
	b.box(Vector3(.4,-.12,-.008),Vector3(6.598,1.555,.012),SLATE)
	Way.slate(b,Rect2(-2.899,-.8975,6.598,1.555),0,SLATE)
	# Two columns of lines, one sentence to a line, down to the ledge. The
	# short pen strokes are drawn once, with the final word revealed from
	# the same stroke coordinates that guide the moving chalk.
	for col in 2:
		for row in 9:
			_write(b,"I WILL NOT LEAN ON VR TABLES.",-2.52+col*3.17,.555-row*.158,
					22 if col==1 and row==8 else -1)
		var x := -2.68+col*3.17
		Way.stroke(b,[Vector2(x+.002,.588),Vector2(x-.003,-.1),Vector2(x+.001,-.772)],.0115,.006,CHALK)
	b.bake(_school,"Detention",_paint,0)

	b = _batch(MADE_CLASS)
	for x: float in [2.196,2.737,2.902]:      # sticks on the ledge, worn round at one end
		b.turn(Vector3(x,-.884,.045),Vector3(.092,0,.017),[CHALK,Vector2(0,0),Vector2(.0085,0),Vector2(.0105,.0012),
				Vector2(.0110,.0040),Vector2(.0110,.0800),Vector2(.0102,.0866),Vector2(.0078,.0908),Vector2(.0042,.0930),
				Vector2(0,.0936)],16)
	var side := Basis(Vector3.UP,-PI*.5)
	_clock(b,Transform3D(side,Vector3(5.756,.69,2.19)))
	b.frame = Transform3D.IDENTITY
	b.bake(_school,"Classroom things",_solid,0)

	_school.add_child(_chalk)
	var stick := _batch(MADE_CLASS)
	stick.turn(Vector3.ZERO,Vector3(.027,.073,.154),[CHALK,Vector2(0,0),Vector2(.0072,.0007),Vector2(.0112,.0030),
			Vector2(.0136,.0075),Vector2(.0145,.0140),Vector2(.0184,.1480),WORN,Vector2(.0188,.1640),Vector2(.0180,.1690),
			Vector2(.0155,.1717),Vector2(.0110,.1726),Vector2(0,.1728)],24)
	stick.bake(_chalk,"Chalk",_solid,0)

	_school.add_child(_eraser)
	var felt := _batch(MADE_CLASS)
	# Seven strips of felt, glued to a wooden back with a groove for the fingers.
	felt.edge = .0045
	for i in 7:
		felt.box(Vector3((i-3)*.0313,.0242,0),Vector3(.0303,.0484,.075),FELT.lightened(.07) if i%2 else FELT)
	for i in felt._points.size():       # chalk has got into it from below
		felt._colors[i] = felt._colors[i].lerp(CHALK,.42*smoothstep(.022,0.,felt._points[i].y))
	felt.moulding(Vector3(-.1115,0,0),.223,[Vector2(-.031,.0800),Vector2(.031,.0800),Vector2(.0365,.0785),Vector2(.0395,.0745),
			Vector2(.0400,.0700),Vector2(.0390,.0668),Vector2(.0365,.0645),Vector2(.0365,.0605),Vector2(.0390,.0582),
			Vector2(.0400,.0550),Vector2(.0400,.0480),Vector2(-.0400,.0480),Vector2(-.0400,.0550),Vector2(-.0390,.0582),
			Vector2(-.0365,.0605),Vector2(-.0365,.0645),Vector2(-.0390,.0668),Vector2(-.0400,.0700),Vector2(-.0395,.0745),
			Vector2(-.0365,.0785)],WOOD)
	felt.bake(_eraser,"Felt",_solid,0)


# Cover the clock on the corridor wall so the minute hand can reach the hour.
func _clock(b: Fittings, place: Transform3D) -> void:
	b.frame = place
	b.turn(Vector3.ZERO,Vector3.BACK,[INK,Vector2(.262,-.030),Vector2(.262,.010),Vector2(.2600,.0140),RED,Vector2(.2585,.0215),
			Vector2(.2545,.0290),Vector2(.2480,.0345),Vector2(.2400,.0365),Vector2(.2320,.0350),Vector2(.2250,.0305),
			Vector2(.2200,.0250),INK,Vector2(.2170,.0215),DIAL,Vector2(.2140,.0215),Vector2(0,.0215)],72)
	for i in 60:
		var way := Vector2.from_angle(TAU*i/60)
		var hour := i%5 == 0
		Way.stroke(b,[way*(.1995 if hour else .2025),way*.2075],.0055 if hour else .0026,.0222,INK)
	for i in 12:
		var at := Vector3.UP.rotated(Vector3.FORWARD,TAU*i/12)
		b.lettering(str(12 if i==0 else i),at*.166+Vector3.BACK*.0224,.066,.046,INK)
	Way.cut(b,Way.rounded([Vector3(-.036,-.0085,.006),Vector3(.094,-.0135,.012),Vector3(.124,0,.003),Vector3(.094,.0135,.012),
			Vector3(-.036,.0085,.006)],0),.0290,.0335,.0015,INK)
	b.turn(Vector3.ZERO,Vector3.BACK,[INK,Vector2(.0095,.0215),Vector2(.0095,.0470),RED,Vector2(.0215,.0470),Vector2(.0235,.0485),
			Vector2(.0230,.0515),Vector2(.0195,.0545),Vector2(.0110,.0565),Vector2(0,.0570)],28)
	_school.add_child(_minute)
	_minute.transform = b.frame*Transform3D(Basis.IDENTITY,Vector3.BACK*.043)
	var hand := _batch(MADE_CLASS)
	Way.cut(hand,Way.rounded([Vector3(-.0070,-.046,.006),Vector3(.0070,-.046,.006),Vector3(.0098,.138,.010),Vector3(0,.158,.0025),
			Vector3(-.0098,.138,.010)],0),-.0030,.0015,.0015,INK)
	hand.bake(_minute,"Minute",_solid,0)


# The bell belongs to the room, including outside the film. The chassis is
# 66 mm deep behind its origin, flush against the wall by the hinged door.
func _bell(app: Node) -> void:
	var school: Dictionary = app.lots[app.index.school]
	var origin := Vector3(school.rect.position.x, school.floor, school.rect.end.y)
	var mount := Node3D.new()
	mount.name = "Hall bell"
	app.house.get_node("school").add_child(mount)
	mount.global_transform = Transform3D(Basis.IDENTITY, origin + Vector3(13.96, 2.62, -11.414))
	var b := _batch(MADE_CLASS)
	b.casing(Rect2(-.1905,-.163,.381,.326),[INK,Vector2(0,-.066),Vector2(0,.0480),Vector2(-.0022,.0575),Vector2(-.0075,.0638),
			Vector2(-.0150,.0660),Vector2(-INF,.0660)],.038)
	b.turn(Vector3.ZERO,Vector3.BACK,[RED,Vector2(.030,.066),Vector2(.030,.074),Vector2(.1360,.0745),Vector2(.1440,.0755),
			Vector2(.1475,.0800),Vector2(.1465,.0870),Vector2(.1430,.0945),Vector2(.1360,.1030),Vector2(.1270,.1095),
			Vector2(.1210,.1120),INK,Vector2(.1195,.1105),GONG,Vector2(.1175,.1125),Vector2(.1100,.1190),Vector2(.0960,.1262),
			Vector2(.0760,.1322),Vector2(.0520,.1358),Vector2(.0370,.1368),Vector2(.0345,.1368),GOLD,Vector2(.0340,.1375),
			Vector2(.0325,.1440),Vector2(.0270,.1500),Vector2(.0165,.1540),Vector2(0,.1555)],56)
	Way.cut(b,Way.rounded([Vector3(.118,-.163,.012),Vector3(.285,-.168,.022),Vector3(.306,-.141,.022),Vector3(.285,-.114,.022),
			Vector3(.118,-.124,.012)],0),.0655,.0740,.0025,METAL)
	b.turn(Vector3(.277,-.141,.0735),Vector3.BACK,[METAL,Vector2(.0170,0),Vector2(.0170,.0080),Vector2(.0150,.0110),Vector2(.0095,.0115),
			Vector2(.0095,.0400)],20)
	for at: Vector3 in [Vector3(-.163,-.1355,.0655),Vector3(-.163,.1355,.0655),Vector3(.163,.1355,.0655),Vector3(.145,-.1435,.0736)]:
		Way.screw(b,at,.0115,at.x*9+at.y*4)
	b.bake(mount,"Gong",_solid,32)
	mount.add_child(_hammer)
	_hammer.position = Vector3(.277,-.141,.124)
	_school.visibility_changed.connect(_rest_hammer)
	_rest_hammer()
	var striker := _batch(MADE_CLASS)
	striker.turn(Vector3.ZERO,Vector3.BACK,[METAL,Vector2(.0095,-.0100),Vector2(.0185,-.0095),Vector2(.0200,-.0075),Vector2(.0200,.0050),
			Vector2(.0185,.0070),Vector2(0,.0070)],24)
	Way.screw(striker,Vector3(0,0,.0068),.0115,.6)
	var arm := Fittings.flow([Vector3(0,.012,0),Vector3(.001,.070,0),Vector3(.003,.130,.004),Vector3(0,.190,.012),Vector3(0,.216,.012)],5)
	striker.sweep(arm,[METAL,Vector2(.0088,0),Vector2(.0068,.150),INK,Vector2(.0135,.1505),Vector2(.0150,.1540),Vector2(.0150,.1620),
			Vector2(.0120,.1680),Vector2(.0100,.2000)],14)
	striker.ball(Vector3(0,.216,.012),Vector3.ONE*.034,INK,28,16)
	striker.bake(_hammer,"Bell striker",_solid,32)
	_ring_for_you(app, mount, school)


# Once, soon after you come into the school, while the block has power. All of it hangs on the bell in the house and
# not on the film, so it waits while the film has paused the town.
func _ring_for_you(app: Node, mount: Node3D, school: Dictionary) -> void:
	_gong.stream = Sounds.stream("school_bell")
	_gong.unit_size = 8.0      # it carries to the far end of the hall
	_gong.volume_db = -6.0
	_gong.max_db = -6.0        # and is no louder right under it
	mount.add_child(_gong)
	var inside := Area3D.new()
	inside.collision_layer = 0
	inside.collision_mask = Swing.EYE
	var shape := CollisionShape3D.new()
	var rooms := BoxShape3D.new()
	rooms.size = Vector3(school.rect.size.x, school.height, school.rect.size.y)
	shape.shape = rooms
	inside.add_child(shape)
	mount.add_child(inside)
	var middle: Vector2 = school.rect.get_center()
	inside.global_position = Vector3(middle.x, school.floor + school.height * .5, middle.y)
	inside.area_entered.connect(func(_eye: Area3D) -> void:
		if Time.get_ticks_msec() < _peace_until or not app.grid.has_power(app.index.school):
			return
		_peace_until = Time.get_ticks_msec() + PEACE
		_ringing = _gong.create_tween()
		_ringing.tween_interval(COMING)
		_ringing.tween_callback(_gong.play)
		_ringing.tween_method(func(t: float) -> void: _hammer.rotation.z = .5+.119*cos(t*150.),0.,RINGING,RINGING)
		_ringing.tween_callback(_rest_hammer))
	app.grid.power_changed.connect(func(block: String, on: bool) -> void:
		if block == school.block and not on and _ringing:
			_ringing.kill()
			_gong.stop()
			_rest_hammer())


func _rest_hammer() -> void:
	_hammer.rotation.z = .08


# Small baseline shifts break the rows up. The letters are the teacher's (wayfinding.gd).
func _write(board: Fittings, text: String, x: float, y: float, animate: int) -> void:
	for i in text.length():
		if text[i] == " ":
			continue
		var moves := animate >= 0 and i >= animate
		var lay := Transform2D(Vector2(.106,0),Vector2(.008,.106),Vector2(x+i*.1-.008,y-.053+.006*sin(i*1.7+x+y*4)))
		for line in Way.pen(text[i],moves,3):
			var path := lay*line
			if not moves:
				Way.stroke(board,path,.0100,.007,CHALK)
				continue
			var step := path[-1]-path[0]
			var last := Vector3(path[0].x,path[0].y,.007)
			var mark := Node3D.new()
			_school.add_child(mark)
			mark.transform = Transform3D(Basis(Vector3.BACK,step.angle()),last)
			_track.append(last)
			_track.append(last+Vector3(step.x,step.y,0))
			_marks.append(mark)
			var stroke := Fittings.new()
			Way.stroke(stroke,Transform2D(step.angle(),path[0]).affine_inverse()*path,.0100,0,CHALK)
			stroke.bake(mark,"Stroke",_paint,0)


func _class_pose(camera: Camera3D, seconds: float) -> void:
	# Pull back across the desks and turn towards the bell and clock on the right.
	var slide := smoothstep(16.08,17.42,seconds)
	var eye := START.lerp(Vector3(-118.2,1.42,-1.2),slide)
	var focus := AIM.lerp(Vector3(-125.6,1.28,-2.6),slide)
	_view(camera,eye,focus,lerpf(FOV,62.,slide))
	var progress := clampf((seconds-15.055)/.98,0,1)*_marks.size()
	for i in _marks.size():
		_marks[i].visible = progress>i
		_marks[i].scale.x = clampf(progress-i,.002,1)
	var index := mini(int(progress),_marks.size()-1)
	var tip := _track[index*2].lerp(_track[index*2+1], progress-index)
	var ring := maxf(0,seconds-17.33)
	_minute.rotation.z = .105*(1-smoothstep(17.19,17.33,seconds))
	_hammer.rotation.z = .08 if ring == 0 else .32+.299*cos(ring*49.)
	_hammer.rotation.z *= 1.-smoothstep(21.42,21.8,seconds)
	var fall := smoothstep(17.33,17.53,seconds)
	_chalk.position = tip.lerp(Vector3(3.447,-.821,.056),fall*fall)
	var hop := clampf((seconds-17.525)/.406,0,1)
	_eraser.position = Vector3(3.416+.073*hop,-.90+.138*4*hop*(1-hop),.047)
	_eraser.rotation.z = -.43*sin(hop*TAU)
	if seconds>17.53:
		var u := clampf((seconds-17.53)/.954,0,1)
		_chalk.position = Vector3(3.447,-.821,.056).lerp(Vector3(4.04,-1.14,.32),u)
		_chalk.position.y += 3.38*u*(1-u)
		_chalk.position.z += .386*sin(PI*u)
		_chalk.rotation = Vector3(PI*3*u,0,TAU*2*u)
	else:
		_chalk.rotation = Vector3(0,0,-.38+.28*sin(progress*.84))


func _station() -> void:
	for piece: Node3D in [_hood,_grip,_slide,_rod]:
		_plant.add_child(piece)
	var b := _batch(MADE_STATION)
	_bridge(b)
	_warning(b)
	_bin(b)
	b.bake(_plant,"Safety station",_solid,0)
	_shield()
	_carriage()
	_tongs()
	_fuel()


# A bridge spans the existing console without replacing its controls.
func _bridge(b: Fittings) -> void:
	for side: float in [-1,1]:
		var x := side*1.58
		b.post(Vector3(x,0,-.374),[INK,Vector3(.0815,.40,.016),Vector3(.0815,2.80,.016)],-.0125)
		# A cast foot, bolted down.
		b.post(Vector3(x,0,-.36),[METAL,Vector3(.158,0,.030),Vector3(.158,.046,.030),Vector3(.1545,.054,.030),Vector3(.1470,.058,.028),
				Vector3(.1120,.066,.026),Vector3(.1050,.078,.026),Vector3(.0980,.455,.024),Vector3(.1060,.470,.024),Vector3(.1060,.494,.024),
				Vector3(.1020,.504,.022),Vector3(.0700,.506,.020)],.022)
		for out: float in [-1,1]:
			b.turn(Vector3(x+out*.130,.0575,-.2265),Vector3.UP,[STEEL,Vector2(.0185,0),Vector2(.0185,.004),Vector2(.0135,.0045),
					Vector2(.0135,.0140),Vector2(.0110,.0170),Vector2(0,.0175)],12)
		# Danger stripes on a plate that wraps round the front of the post.
		b.casing(Rect2(x-.052,.516,.104,2.18),[GOLD,Vector2(0,-.300),Vector2(0,-.2620),Vector2(-.0025,-.2580),Vector2(-.0070,-.2565),
				Vector2(-INF,-.2565)],.008)
		for j in 13:
			var y := .545+j*.162
			Way.flat(b,PackedVector2Array([Vector2(x-side*.0515,y),Vector2(x+side*.0515,y+.075),Vector2(x+side*.0515,y+.156),
					Vector2(x-side*.0515,y+.081)]),-.2558,INK)
		for y: float in [.60,1.572,2.62]:
			Way.screw(b,Vector3(x,y,-.2556),.0125,y*3)
		# A knee between the post and the beam.
		Way.cut(b,Way.rounded([Vector3(x-side*.06,2.745,.004),Vector3(x-side*.06,2.46,.030),Vector3(x-side*.10,2.46,.030),
				Vector3(x-side*.35,2.70,.030),Vector3(x-side*.35,2.745,.004)],0),-.41,-.335,.006,INK)
		b.turn(Vector3(x-side*.135,2.655,-.336),Vector3.BACK,[STEEL,Vector2(.0200,0),Vector2(.0195,.005),Vector2(.0130,.0110),Vector2(0,.0130)],16)
	# The beam is a girder, with a rail for the carriage in its front.
	b.moulding(Vector3(-1.825,2.7335,-.5315),3.65,[Vector2(0,.303),Vector2(.267,.303),Vector2(.275,.300),Vector2(.279,.292),
			Vector2(.279,.262),Vector2(.275,.254),Vector2(.266,.250),Vector2(.250,.238),Vector2(.250,.065),Vector2(.266,.053),
			Vector2(.275,.049),Vector2(.279,.041),Vector2(.279,.011),Vector2(.275,.003),Vector2(.267,0),Vector2(0,0)],INK)
	b.moulding(Vector3(-1.775,2.8405,-.285),3.55,[Vector2(0,.119),Vector2(.066,.119),Vector2(.0725,.1165),Vector2(.0745,.110),
			Vector2(.0745,.090),Vector2(.0725,.0835),Vector2(.066,.081),Vector2(.054,.078),Vector2(.054,.041),Vector2(.066,.038),
			Vector2(.0725,.0355),Vector2(.0745,.029),Vector2(.0745,.009),Vector2(.0725,.0025),Vector2(.066,0),Vector2(0,0)],METAL)
	for i in 13:
		for y: float in [2.7595,3.0105]:
			b.turn(Vector3((i-6)*.285,y,-.2530),Vector3.BACK,[INK.lightened(.10),Vector2(.0125,0),Vector2(.0112,.0045),Vector2(.0065,.0080),
					Vector2(0,.0090)],12)
	b.edge = .008      # stops at both ends of the rail
	for side: float in [-1,1]:
		b.box(Vector3(side*1.735,2.90,-.205),Vector3(.052,.150,.075),GOLD)
	b.edge = 0.


# The sign over the console, with raised letters, a trefoil and two lamps.
func _warning(b: Fittings) -> void:
	var home := b.frame
	b.frame = home*Transform3D(Basis.IDENTITY,Vector3(-.567,2.343,0))
	Cues.slab(b,Vector2(2.296,.501),.050,[INK,Vector2(.250,-.7155),Vector2(.009,-.7155),Vector2(.002,-.7125),Vector2(0,-.7065),
			Vector2(0,-.6365),Vector2(.0028,-.6290),Vector2(.0085,-.6240),Vector2(.0160,-.6225),Vector2(.0230,-.6250),Vector2(.0275,-.6310),
			PLATE,Vector2(.0290,-.6310),Vector2(.0330,-.6215),Vector2(.0400,-.6175),Vector2(.0480,-.6170),Vector2(.2505,-.6170)],5)
	for x: float in [-1.0955,1.0955]:
		Way.screw(b,Vector3(x,.1985,-.6172),.0105,x*2)
		Way.screw(b,Vector3(x,-.1985,-.6172),.0105,x*3)
	b.frame = home
	var word := _batch(MADE_STATION)
	word.letters("CAUTION",1.331,.312,LETTER)
	word.stamp(b,Transform3D(Basis.IDENTITY,Vector3(-.606,2.343,-.6020)))
	var center := Vector3(-1.467,2.343,-.601)
	for i in 3:
		var blade := PackedVector2Array()
		for j in 13:
			blade.push_back(Vector2(center.x,center.y)+Vector2.from_angle(PI*(.5+i*2/3.)+PI*(j/36.-1/6.))*.173)
		for j in 9:
			blade.push_back(Vector2(center.x,center.y)+Vector2.from_angle(PI*(.5+i*2/3.)-PI*(j/24.-1/6.))*.069)
		Way.cut(b,blade,-.617,-.6050,.0030,TREFOIL)
	b.turn(center,Vector3.BACK,[INK,Vector2(.0425,-.016),Vector2(.0425,-.0055),Vector2(.0395,-.0020),Vector2(.0340,-.0010),Vector2(0,-.0010)],28)
	# Lamps in turned rims. Each lens is brightest where its bulb is.
	var lamps := Fittings.new()
	for i in 2:
		var lamp := Vector3(.324,2.443-i*.2,-.617)
		b.turn(lamp,Vector3.BACK,[INK,Vector2(.0890,0),Vector2(.0890,.0100),Vector2(.0865,.0160),Vector2(.0810,.0195),Vector2(.0750,.0190),
				Vector2(.0705,.0150),Vector2(.0680,.0080)],36)
		_lens(lamps,lamp,.0685,RED if i else Color("41b679"),.35)
	lamps.bake(_plant,"Lamps",_paint,0)
	for x: float in [-1.33,.212]:      # it hangs from the back of the beam
		b.pipe(Fittings.bend([Vector3(x,2.58,-.667),Vector3(x,2.855,-.667),Vector3(x,2.855,-.525)],.05,.26),.0145,.0145,METAL,14)
		b.turn(Vector3(x,2.591,-.667),Vector3.UP,[METAL,Vector2(.0300,0),Vector2(.0300,.0080),Vector2(.0270,.0120),Vector2(.0200,.0145),
				Vector2(.0200,.0300),Vector2(.0170,.0340),Vector2(.0140,.0345)],20)
	_plant.add_child(_alarm)
	var signal_lamp := Fittings.new()
	_lens(signal_lamp,Vector3(.324,2.243,-.6155),.0700,Color("ff8340"),1.)
	signal_lamp.bake(_alarm,"Whistle light",_paint,0)
	var halo := Fittings.new()
	var ring := Color("ff8340")
	halo.turn(Vector3(.324,2.243,-.575),Vector3.BACK,[Color(ring,.0),Vector2(.200,0),Color(ring,.1),Vector2(.150,.0002),Color(ring,.2),
			Vector2(.115,.0004),Color(ring,.3),Vector2(0,.0006)],36)
	_fade(halo,Vector3(.324,2.243,-.575),.200,.55)
	halo.bake(_alarm,"Whistle glow",_haze(),0,false)


# A glass dome that shines from its middle. `lit`: how far the middle turns to pale yellow.
func _lens(b: Fittings, at: Vector3, r: float, tint: Color, lit: float) -> void:
	var first := b._points.size()
	b.turn(at,Vector3.BACK,[tint,Vector2(r,.0060),Vector2(.95*r,.0150),Vector2(.83*r,.0235),Vector2(.65*r,.0300),Vector2(.42*r,.0345),
			Vector2(.20*r,.0365),Vector2(0,.0370)],32)
	for i in range(first,b._points.size()):
		var p := b.frame.affine_inverse()*b._points[i]-at
		var out := Vector2(p.x,p.y).length()/r
		b._colors[i] = tint.darkened(.30).lerp(tint,smoothstep(1.,.62,out)).lerp(Color("ffff99"),lit*smoothstep(.75,.10,out))
	# The window behind the camera, on the glass.
	Way.oval(b,Vector2(at.x-.40*r,at.y+.42*r),Vector2(.17,.11)*r,at.z+.0350,tint.lightened(.75))


# Light that falls off to nothing at the edge.
func _fade(b: Fittings, at: Vector3, r: float, most: float) -> void:
	for i in b._points.size():
		var out := ((b._points[i]-at)*Vector3(1,1,0)).length()/r
		b._colors[i] = Color(b._colors[i],most*pow(clampf(1.-out,0,1),1.6))


# The tray is open at the top. The rod can fall below its lip.
func _bin(b: Fittings) -> void:
	var home := b.frame
	# Cut out of flat plates that lie on each other, so up is the way out of the plate.
	b.frame = home*Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(-.41,0,-.038))
	Cues.slab(b,Vector2(1.49,.756),.085,[RED,Vector2(.300,1.000),Vector2(.020,1.000),Vector2(.008,1.003),Vector2(.0015,1.011),Vector2(0,1.021),
			Vector2(-.001,1.142),LIP,Vector2(-.0065,1.1450),Vector2(-.0095,1.1530),Vector2(-.0100,1.1690),Vector2(-.0070,1.1800),
			Vector2(0,1.1875),Vector2(.0110,1.1905),Vector2(.0230,1.1890),Vector2(.0310,1.1835),Vector2(.0345,1.1760),
			INSIDE,Vector2(.0360,1.1740),Vector2(.0600,1.1280),Vector2(.0680,1.1150),FLOOR,Vector2(.0730,1.1100),Vector2(.0820,1.1070),
			Vector2(.0920,1.1060),Vector2(.378,1.1060)],6)
	Cues.slab(b,Vector2(1.325,.654),.060,[INK,Vector2(.250,.888),Vector2(.012,.888),Vector2(.003,.8915),Vector2(0,.899),Vector2(0,.930),
			Vector2(.006,.936),Vector2(.006,.948),Vector2(0,.954),Vector2(0,1.004)],5)
	b.frame = home*Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(-.41,0,-.033))
	Cues.slab(b,Vector2(1.065,.414),.045,[RED,Vector2(.150,.376),Vector2(.010,.376),Vector2(.002,.379),Vector2(0,.386),Vector2(0,.895)],5)
	Cues.slab(b,Vector2(.965,.340),.040,[INK,Vector2(0,0),Vector2(0,.380)],4)
	b.frame = home
	var word := _batch(MADE_STATION)
	word.letters("7G",.351,.193,CHALK)
	word.stamp(b,Transform3D(Basis.IDENTITY,Vector3(-.406,.752,.1865)))
	for i in 7:
		b.turn(Vector3(-.41+(i-3)*.205,1.062,.3395),Vector3.BACK,[RED,Vector2(.0130,0),Vector2(.0118,.0050),Vector2(.0070,.0085),Vector2(0,.0095)],14)
	for x: float in [-1,1]:
		for y: float in [.440,.840]:
			Way.screw(b,Vector3(-.41+x*.478,y,.1738),.0120,x+y*5)


# The shield that swings up out of the way: a moulded shell, a rubber gasket, a steel rim, and glass with a sheen.
func _shield() -> void:
	var mask := _batch(MADE_STATION)
	Cues.slab(mask,Vector2(.852,.666),.105,[SHELL,Vector2(.300,-.1045),Vector2(.018,-.1045),Vector2(.0060,-.1015),Vector2(.0008,-.0945),
			Vector2(0,-.0860),Vector2(0,.0640),Vector2(.0025,.0780),Vector2(.0095,.0905),Vector2(.0200,.0985),Vector2(.0330,.1015),
			Vector2(.0440,.1000),Vector2(.0505,.0950),Vector2(.0580,.0935),Vector2(.333,.0935)],8)
	mask.frame.origin = Vector3(0,.012,0)
	Cues.slab(mask,Vector2(.744,.538),.062,[INK,Vector2(0,.0600),Vector2(0,.1500),Vector2(.0030,.1620),Vector2(.0095,.1700),Vector2(.0180,.1725),
			METAL,Vector2(.0195,.1725),Vector2(.0200,.1840),Vector2(.0225,.1905),Vector2(.0290,.1940),Vector2(.0480,.1940),Vector2(.0545,.1905),
			Vector2(.0570,.1840),INK,Vector2(.0575,.1810)],7)
	mask.frame.origin = Vector3.ZERO
	for x: float in [-1,1]:
		for y: float in [-.130,.154]:
			Way.screw(mask,Vector3(x*.3335,y,.1938),.0085,x*2+y*7)
		for y: float in [-1,1]:
			Way.screw(mask,Vector3(x*.374,y*.281,.1005),.0130,x+y*2)
		# The hinge, and the arm that lifts it.
		mask.turn(Vector3(x*.3995,0,.0985),Vector3.BACK,[INK,Vector2(.0230,0),Vector2(.0230,.0080),Vector2(.0205,.0120),Vector2(.0150,.0135),
				STEEL,Vector2(.0140,.0135),Vector2(.0125,.0170),Vector2(.0070,.0190),Vector2(0,.0195)],24)
		mask.edge = .009
		mask.box(Vector3(x*.381,.486,-.041),Vector3(.048,.371,.078),METAL)
		mask.edge = 0.
		for y: float in [.372,.420]:
			Way.screw(mask,Vector3(x*.381,y,-.0025),.0120,y*9)
	mask.bake(_hood,"Face shield",_solid,0)
	# Sky above, room below, and the light of two tubes across it.
	var pane := Fittings.new()
	var shine := func(p: Vector2) -> Color:
		var up := smoothstep(-.24,.24,p.y+.22*p.x)
		return GLASS.darkened(.20).lerp(GLASS.lightened(.30),up)
	var first := pane._points.size()
	var outline := Fittings.plate(Vector2(.632,.426),.022,5)
	for ring in 9:
		for p in outline:
			var q := p*(1.-ring/8.)
			pane._points.push_back(Vector3(q.x,q.y+.012,.1815))
			pane._normals.push_back(Vector3.BACK)
			pane._colors.push_back(shine.call(q))
	var n := outline.size()
	for ring in 8:
		for i in n:
			var a := first+ring*n+i
			var c := first+ring*n+(i+1)%n
			pane._triangle(a,c,c+n)
			pane._triangle(a,c+n,a+n)
	for band: Array in [[-.140,.058,.42],[-.076,.020,.34],[.150,.030,.30]]:
		var half: float = band[1]*.5
		for soft: Vector2 in [Vector2(1.,.55),Vector2(.72,1.)]:      # a paler core in a softer edge
			var line := PackedVector2Array()
			for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
				line.push_back(Vector2(band[0]+corner.x*half*soft.x+corner.y*.150,.012+corner.y*.186))
			Way.flat(pane,Way.rounded(line,.012),.1822+.0004*soft.y,GLASS.lightened(.30+band[2]*soft.y))
	pane.bake(_hood,"Glass",_paint,0)


func _carriage() -> void:
	var trolley := _batch(MADE_STATION)
	Cues.slab(trolley,Vector2(.49,.31),.045,[GOLD,Vector2(.120,-.127),Vector2(.012,-.127),Vector2(.003,-.124),Vector2(0,-.116),Vector2(0,.110),
			Vector2(.0030,.1195),Vector2(.0090,.1255),Vector2(.0170,.1270),Vector2(.155,.1270)],5)
	trolley.frame.origin = Vector3(0,.014,0)
	Cues.slab(trolley,Vector2(.371,.185),.036,[RED,Vector2(0,.120),Vector2(0,.1400),Vector2(.0025,.1455),Vector2(.0075,.1485),Vector2(.0140,.1490),
			Vector2(.0925,.1490)],5)
	for x: float in [-.139,.139]:      # wheels on their axles
		trolley.turn(Vector3(x,0,.1480),Vector3.BACK,[INK,Vector2(.0470,0),Vector2(.0470,.0110),Vector2(.0445,.0155),Vector2(.0390,.0175),
				Vector2(.0310,.0165),Vector2(.0275,.0135),METAL,Vector2(.0260,.0135),Vector2(.0240,.0190),Vector2(.0190,.0220),
				Vector2(.0110,.0230),Vector2(0,.0232)],32)
	trolley.frame.origin = Vector3.ZERO
	for x: float in [-1,1]:
		for y: float in [-1,1]:
			Way.screw(trolley,Vector3(x*.2185,y*.1290,.1268),.0095,x*2+y)
	# The collar that guides the shaft.
	trolley.post(Vector3(0,-.211,-.048),[METAL,Vector3(.050,0,.010),Vector3(.0715,0,.014),Vector3(.0755,.004,.016),Vector3(.0755,.030,.016),
			Vector3(.0705,.036,.014),Vector3(.0705,.058,.014),Vector3(.0805,.066,.018),Vector3(.0805,.130,.018)],.0135)
	trolley.bake(_slide,"Carriage",_solid,0)
	# A telescoping shaft extends from the line of travel to the fork pivot. It is stretched, so it is the same all the
	# way along: a square tube with a groove in front.
	var ram := _batch(MADE_STATION)
	var section := [Vector2(-.0455,.061),Vector2(-.020,.061),Vector2(-.020,.061),Vector2(-.014,.053),Vector2(-.014,.053),
			Vector2(.014,.053),Vector2(.014,.053),Vector2(.020,.061),Vector2(.020,.061),Vector2(.0455,.061),
			Vector2(.0595,.047),Vector2(.0595,-.047),Vector2(.0455,-.061),Vector2(-.0455,-.061),Vector2(-.0595,-.047),Vector2(-.0595,.047)]
	var rings: Array[PackedVector3Array] = []
	for y: float in [-1.,0.]:
		var ring := PackedVector3Array()
		for p: Vector2 in section:
			ring.push_back(Vector3(p.x,y,p.y))
		rings.push_back(ring)
	ram.skin(rings,PackedColorArray([SHAFT,SHAFT]),Vector3.UP)
	ram.bake(_slide,"Ram",_solid,0)
	_ram = _slide.get_child(-1) as Node3D


func _tongs() -> void:
	var pivot := _batch(MADE_STATION)
	pivot.turn(Vector3.BACK*-.309,Vector3.BACK,[INK,Vector2(0,0),Vector2(.1120,0),Vector2(.1205,.0035),Vector2(.1240,.0120),Vector2(.1240,.1800),
			Vector2(.1215,.1930),Vector2(.1140,.2020),Vector2(.1050,.2040),GOLD,Vector2(.1010,.2010),Vector2(.0985,.2010),Vector2(.0965,.2070),
			Vector2(.0915,.2100),Vector2(.0560,.2100),Vector2(.0520,.2080),Vector2(.0505,.2050),RED,Vector2(.0460,.2050),Vector2(.0445,.2110),
			Vector2(.0390,.2160),Vector2(.0250,.2200),Vector2(0,.2215)],48)
	for i in 6:
		var at := Vector3.RIGHT.rotated(Vector3.BACK,PI*(i+.5)/3)*.0740
		pivot.turn(at+Vector3.BACK*-.0992,Vector3.BACK,[METAL,Vector2(.0095,0),Vector2(.0088,.0040),Vector2(.0050,.0062),Vector2(0,.0068)],12)
	pivot.bake(_grip,"Swivel",_solid,0)
	for side: float in [-1,1]:
		var jaw := Node3D.new()
		_grip.add_child(jaw)
		_jaws.append(jaw)
		var fork := _batch(MADE_STATION)
		var a := Vector3(side*.037,0,-.166)
		var c := Vector3(side*.288,.076,-.128)
		var d := Vector3(side*.246,.013,.034)
		var tip := Vector3(side*.107,.009,.031)
		# One bent arm with a sleeve at each bend, thinner towards the pad.
		var path := Fittings.bend([a,c,d,tip],[.060,.045],.2)
		var run := Fittings.length(path)
		fork.sweep(path,[RED,Vector2(0,0),Vector2(.0560,0),Vector2(.0480,.375*run),INK,Vector2(.0550,.378*run),Vector2(.0580,.388*run),
				Vector2(.0580,.420*run),Vector2(.0550,.430*run),ARM,Vector2(.0470,.433*run),Vector2(.0500,.700*run),INK,Vector2(.0560,.703*run),
				Vector2(.0580,.712*run),Vector2(.0580,.738*run),Vector2(.0550,.748*run),RED,Vector2(.0460,.751*run),Vector2(.0380,run),
				Vector2(0,run)],22)
		fork.made = MADE_PAD
		fork.edge = .013
		fork.box(tip,Vector3(.054,.14,.141),INK)
		fork.made = MADE_STATION
		fork.edge = .005
		fork.box(tip+Vector3.BACK*.077,Vector3(.040,.092,.018),GOLD)
		fork.edge = 0.
		for y: float in [-.030,.030]:
			Way.screw(fork,tip+Vector3(0,y,.0858),.0080,y*30+side)
		fork.bake(jaw,"Tongs",_solid,0)


# The rod glows, so its light is painted on: brightest along the middle, with a gleam down one side.
func _fuel() -> void:
	var tube := Fittings.new()
	tube.turn(Vector3.ZERO,Vector3.UP,_pill(NEON,.079,.0525),40)
	for i in tube._points.size():
		var p := tube._points[i]
		var facing := tube._normals[i].z
		var deep := NEON.lerp(Color("5fd000"),smoothstep(.75,.05,facing)*.75)
		tube._colors[i] = deep.lerp(NEON.lightened(.30),.8*smoothstep(.80,1.,facing)*smoothstep(.20,.12,absf(p.y)))
	for y: float in [-1,1]:       # a line where each end is sealed
		tube.turn(Vector3.UP*y*.1835,Vector3.UP,[Color("63d414"),Vector2(.0790,-.0050),Vector2(.0802,-.0035),Vector2(.0802,.0035),Vector2(.0790,.0050)],40)
	Way.stroke(tube,[Vector2(-.026,-.128),Vector2(-.026,.128)],.034,.0772,NEON.lightened(.45))
	Way.stroke(tube,[Vector2(-.026,-.128),Vector2(-.026,.128)],.020,.0784,CHALK)
	tube.bake(_rod,"Luminous green",_paint,0)
	# Transparent, double-ended sheaths keep the glow attached to the
	# spinning prop even when the camera looks nearly down its axis.
	var glow := Fittings.new()
	for i in 8:
		var r := .088+i*.0092
		glow.turn(Vector3.ZERO,Vector3.UP,_pill(Color(Color("45ff08"),.075),r,.0525+(r-.079)*1.05),28)
	glow.bake(_rod,"Glow",_haze(),0,false)


# A round bar from .185 below to .185 above, with a dome on each end that is `tall`.
func _pill(tint: Color, r: float, tall: float) -> Array:
	var stops := [tint]
	for i in 8:
		var a := PI*.5*i/7
		stops.append(Vector2(r*sin(a),-.185-tall*cos(a)))
	for i in 8:
		var a := PI*.5*i/7
		stops.append(Vector2(r*cos(a),.185+tall*sin(a)))
	return stops


func _haze() -> StandardMaterial3D:
	var haze := _paint.duplicate() as StandardMaterial3D
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return haze


func _plant_pose(camera: Camera3D, seconds: float) -> void:
	var pull := smoothstep(22.43,23.34,seconds)
	var eye := BAY + Vector3(-.097,1.663,1.533).lerp(Vector3(.068,1.414,2.405),pull)
	var focus := BAY + Vector3(0,1.608,.518).lerp(Vector3(-.124,1.689,-.162),pull)
	_view(camera,eye,focus,lerpf(39,52,pull))
	_hood.position = Vector3(0,1.616+2.253*smoothstep(22.55,23.15,seconds),.481)
	var lift := smoothstep(22.76,23.45,seconds)
	# The long whistle ends with the short metallic release.
	_alarm.visible = seconds >= 24.08 and seconds < 25.65
	var sweep := smoothstep(24.08,25.30,seconds)
	var recoil := smoothstep(25.68,26.19,seconds)
	var toss := smoothstep(25.37,25.71,seconds)
	var x := .647*lift-.992*sweep-.213*toss+.886*recoil
	var y := 1.576+.324*lift+.139*sin(sweep*PI)-.248*toss+.778*recoil
	_slide.position = Vector3(x,2.89,-.224)
	_ram.scale.y = 2.89-y
	_grip.position = Vector3(x,y,0)
	var roll := .68*lift+.831*sweep-.387*toss
	_grip.rotation.z = roll
	var release := smoothstep(25.48,25.67,seconds)
	for i in 2:
		_jaws[i].rotation.y = (i*2-1)*.851*release
	if seconds < 25.59:
		_rod.position = _grip.position
		_rod.rotation.z = roll
	else:
		# Release on the downbeat. Use a constant-gravity arc and let the
		# spent rod bounce once onto its side in the open receptacle.
		var t := seconds-25.59
		var time := minf(t,1.068)
		_rod.rotation.z = 1.132 + (2.5*PI-1.132)*time/1.068
		var height := 1.66 + 4.82*time - 4.91*time*time
		var end := 1.185+.158*absf(cos(_rod.rotation.z))
		if t >= 1.068:
			var bounce := clampf((t-1.068)/.21,0,1)
			height = 1.185+.284*bounce*(1-bounce)
		_rod.position = Vector3(-.553+.289*time,maxf(end,height),0)
