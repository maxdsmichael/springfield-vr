# The power plant's administrative wing: street-facing front plus two stepped
# upper storeys (sides, rear and roof included). Glazed curtain-wall
# grids in black steel mullions, blue trim, a bronze rounded portico with a
# graphic atom, rooftop equipment, and legible original signage.
# Frame convention: x right from the door's centre, y up from the floor,
# z out toward the street. The doorway x -1..1, y 0..2.30 stays unobstructed.
# The separate gateway uses the lot fixture batch, in the same local axes.
extends RefCounted

const Solids := preload("res://town/exteriors/solids.gd")
const Flora := preload("res://town/flora/flora.gd")

const C_WALL := Color("788fc0")
const C_WALL2 := Color("526999")
const C_TRIM := Color("b1d5da")
const C_TRIM_INK := Color("203052")
const C_PLINTH := Color("384e72")
const C_MULL: Color = Color(0.125, 0.115, 0.105)
const C_PORT: Color = Color(0.808, 0.455, 0.153)
const C_PORT2: Color = Color(0.722, 0.400, 0.141)
const C_PORT_D: Color = Color(0.478, 0.235, 0.071)
const C_SIGN_BG := Color("ffcd43")
const C_SIGN_INK := Color("18152a")
const C_SNOW := Color("edf6ff")
const C_PINE := Color("146343")
const C_BOW := Color("c91d28")
const C_ROOF_GREEN := Color("23624f")
const C_ROOF_DARK := Color("153536")
const PLATE := Vector3(-6.87,1.31,8.365)
const PLATE_SIZE := Vector2(3.78,1.85)
const ARCH_HEIGHT := 2.64
const C_BOARD_G: Color = Color(0.180, 0.361, 0.251)
const C_CREAM_LT: Color = Color(0.949, 0.890, 0.761)
const C_BRONZE: Color = Color(0.541, 0.349, 0.141)
const C_ROOF: Color = Color(0.729, 0.698, 0.600)
const C_SAGE: Color = Color(0.600, 0.639, 0.561)
const C_GALV: Color = Color(0.722, 0.749, 0.741)
const C_DARK: Color = Color(0.157, 0.149, 0.141)
const C_ORANGE: Color = Color(0.898, 0.471, 0.122)
const C_TERRA: Color = Color(0.761, 0.361, 0.200)
const C_TERRA_D: Color = Color(0.600, 0.259, 0.122)
const C_LAMP: Color = Color(0.969, 0.898, 0.631)
const C_ATOM: Color = Color(0.078, 0.231, 0.290)
const C_SOIL: Color = Color(0.275, 0.192, 0.137)
# The gate wears the colours of Grounds.
const C_IRON := Color("313744")
const C_BAND := Color("ed8d36")
const C_GOLD := Color("efb34f")
const C_STEEL := Color("96b2b9")
const C_SCREEN := Color("396861")
const C_RED := Color("c24d40")
const C_BLUE := Color("3177a4")
const C_CREAM := Color("fff4cd")
const C_RUBBER := Color("46465a")

# What the gateway is made of (docs/materials.md).
const MADE_GATE := {
	C_TRIM_INK: "painted_metal", C_PLINTH: "painted_metal", C_GALV: "galvanised", C_ROOF_GREEN: "painted_metal",
	C_ROOF_DARK: "painted_metal", C_IRON: "painted_metal", C_BAND: "painted_metal", C_STEEL: "painted_metal",
	C_RED: "painted_metal", C_CREAM: "painted_metal", C_GOLD: "painted_metal", C_BLUE: "painted_metal", C_SCREEN: "glass",
}
const MADE_OTHER := {C_STEEL: "concrete", C_GOLD: "glass"}      # the foot of a fence post, the lens of a beacon
# On the guard's desk: a radio, a logbook, a flask, and the chair behind it.
const MADE_DESK := {C_IRON: "dull_plastic", C_STEEL: "steel", C_RED: "painted_metal", C_BLUE: "card", C_CREAM: "paper",
	C_RUBBER: "vinyl", C_SCREEN: "vinyl"}
# And the offices. Walls, roofs and the trim high up stay plain. The big plates of the portico are too wide to shine
# like a door knob, so they are painted. The wall lamps and the plaque are real bronze.
const MADE := {
	C_PLINTH: "concrete", C_MULL: "painted_metal", C_DARK: "painted_metal", C_SAGE: "painted_metal", C_GALV: "galvanised",
	C_PORT: "painted_metal", C_PORT2: "painted_metal", C_PORT_D: "painted_metal",
	Color(0.839, 0.494, 0.184): "painted_metal", Color(0.871, 0.533, 0.220): "painted_metal",      # its upper steps
	Color(0.902, 0.573, 0.255): "painted_metal", Color(0.933, 0.612, 0.290): "painted_metal",
	C_BRONZE: "brass", C_TERRA: "clay", C_TERRA_D: "clay", C_SOIL: "soil", C_LAMP: "glass", C_ATOM: "enamel",
	C_ORANGE: "enamel", C_BOARD_G: "enamel", C_CREAM_LT: "enamel",
}


# Permanent gate hardware. Festivals switches the two signs as a pair.
func gateway(b: RefCounted, fine: RefCounted) -> void:
	var gate := _solids(MADE_GATE)
	# Grounds has the lower posts, the barriers, the booth and the fence as plain blocks, which is enough from far away.
	# This is what one sees from near, and what throws the shadows: a skin a few millimetres larger, with round corners,
	# seams and fittings.
	for s: float in [-1.0, 1.0]:
		_striped_post(gate, s * 3.64)
		_reader(gate, s * 3.64)
		_barrier(gate, s * 3.64)
	_booth(gate)
	# Same street runs as Grounds._works, with gaps at the drain and the booth. The last number is the length of
	# one bay between two posts.
	var wire := _solids(MADE_GATE)
	var diamonds := _diamonds()
	var barb := _barb()
	for run: Vector3 in [Vector3(-22.28, -16.49, 2.895), Vector3(-14.61, -3.64, 2.7425), Vector3(3.64, 5.13, 1.49),
			Vector3(8.87, 19.43, 3.52), Vector3(29.32, 32.48, 3.16)]:
		_fence(gate, wire, diamonds, barb, run)
	gate.stamp(b)
	wire.stamp(fine)


# The office puts the greeting up between the two posts for Christmas.
# Keep the edges above the open barriers. Each letter follows the arch.
static func arch(x: float) -> Vector3:
	return Vector3(x, 5.13-.055*x*x, 8.12)


func greeting(paint: Material) -> ArrayMesh:
	var gate := Solids.new()
	var stock := Color(C_SIGN_BG,.86)
	var enamel := Color("b62f23",.94)
	for x in [-3.64,3.64]:
		_mast(gate,x)
	for i in 36:
		var a := arch((i-18)*.2)
		var b := arch((i-17)*.2)
		var top := Vector3.UP * ARCH_HEIGHT
		var back := Vector3.FORWARD * .16
		gate.face(a,b,b+top,stock,a+top)
		gate.face(b+back,a+back,a+back+top,C_GOLD,b+back+top)
		# A few settled drifts on top of the board.
		var u := a + top + Vector3.UP*(.142+.038*sin(i*1.4))
		var v := b + top + Vector3.UP*(.142+.038*sin((i+1)*1.4))
		gate.face(a+top,b+top,v,C_SNOW,u)
		gate.face(u,v,v+back,C_SNOW,u+back)
		gate.face(v+back,u+back,a+top+back,C_SNOW,b+top+back)
		for y in [.015,ARCH_HEIGHT-.02]:
			gate.strut(a+Vector3.UP*y+back*.5,b+Vector3.UP*y+back*.5,.096,C_TRIM_INK,8)
	for x in [-3.6,3.6]:
		gate.box(arch(x) + Vector3(0,ARCH_HEIGHT*.5,-.08),Vector3(.047,ARCH_HEIGHT,.16),C_TRIM_INK)
	var front := Solids.new()
	_line(front, "SEASON'S GREETINGS FROM", Vector3(0,2.21,.022), 6.88, .56, enamel)
	_line(front, "SPRINGFIELD", Vector3(0,1.45,.022), 4.66, .74, enamel)
	_line(front, "NUCLEAR POWER PLANT", Vector3(0,.585,.022), 6.92, .72, enamel)
	for i in front._points.size():
		var p := front._points[i]
		front._points[i] = arch(p.x) + Vector3(0,p.y,p.z)
	front.stamp(gate)
	_greenery(gate)
	return gate.mesh_with(paint)


func _greenery(s: Solids) -> void:
	# Two swags meet at the bow. The small coloured bulbs share the
	# district circuit with the Christmas lights on the roof.
	var lamps := [Color("ffd369"),Color("fd4649"),Color("6eff92"),Color("67a8ff")]
	for side: float in [-1.,1.]:
		var path := PackedVector3Array()
		for i in 25:
			var t := i/24.
			var p := arch(3.55*side*t) + Vector3(0,-.068-.43*sin(PI*t),.032)
			path.append(p)
			if i%2:
				s.ball(p+Vector3(0,-.045,.14),Vector3.ONE*.045,Color(lamps[(i/2)%4],.24),8,4)
		s.pipe(path,.142,.104,C_PINE,8)
		var centre := arch(0) + Vector3(0,-.093,.161)
		var loop := PackedVector3Array()
		for i in 17:
			var a := TAU*i/16.
			loop.append(centre+Vector3(side*.206*(1.-cos(a)),.11*sin(a)+.062*(1.-cos(a)),.066*sin(a)))
		s.pipe(loop,.086,.086,C_BOW,8)
		var start := centre + Vector3(.04*side,-.044,-.041)
		var tail := start + Vector3(side*.20,-.47,.048)
		var w := Vector3(.098*side,.027,0)
		var cut := tail + Vector3.UP*.11
		s.face(start-w,tail-w,cut,C_BOW,start+w)
		s.face(cut,tail+w,start+w,C_BOW)
		s.face(start+w,cut,tail-w,C_RED,start-w)
		s.face(start+w,tail+w,cut,C_RED)
	s.ball(arch(0)+Vector3(0,-.075,.223),Vector3(.139,.166,.114),Color("f63938"),12,8)


# The square post that carries the sign, with a shoe, a cap against the rain and the two clamps.
func _mast(s: Solids, x: float) -> void:
	var at := Vector3(x, 0, 8.04)
	var soft := Vector2.ONE * .035
	_form(s,at,Vector2(.18,.18),soft,[C_TRIM_INK,Vector2(0,2.92),Vector2(0,7.11)])
	_form(s,at,Vector2(.222,.215),soft,[C_GALV,Vector2(0,7.10),Vector2(0,7.15),
			Vector2(.05,7.22),Vector2(INF,7.22)])
	for h: float in [4.69,6.88]:
		_form(s,at,Vector2(.226,.216),soft,[C_PLINTH,Vector2(.024,h-.072),Vector2(0,h-.064),
				Vector2(0,h+.064),Vector2(.024,h+.072)])


# The striped post, with a steel shoe, bands of enamelled sheet and a lamp behind an amber lens.
func _striped_post(s: Solids, x: float) -> void:
	var at := Vector3(x, 0, 8.22)
	var layers := [C_IRON, Vector2(-.018, -.03), Vector2(-.018, .080), Vector2(-.012, .094), Vector2(.002, .102)]
	for i in 7:
		var y := .22 + .39 * i
		layers.append_array([C_IRON, Vector2(0, y-.076), C_BAND, Vector2(-.007, y-.070), Vector2(-.007, y+.070),
				Vector2(0, y+.076)])
	layers.append_array([C_IRON, Vector2(0, 2.795), Vector2(-.016, 2.808), Vector2(-.020, 2.822), Vector2(-.020, 2.896),
			Vector2(-.013, 2.916), Vector2(.004, 2.926), Vector2(INF, 2.930)])
	_form(s, at, Vector2(.56, .577), Vector2.ONE * .04, layers)
	at.y = 2.925
	s.turn(at, Vector3.UP, [C_PLINTH, Vector2(.176, 0), Vector2(.176, .105), Vector2(.171, .117), Vector2(.158, .125),
			Vector2(.130, .127)], 28)
	s.made = MADE_OTHER
	s.turn(at, Vector3.UP, [C_GOLD, Vector2(.130, .127), Vector2(.130, .155), Vector2(.1245, .165), Vector2(.130, .175),
			Vector2(.130, .195), Vector2(.1245, .205), Vector2(.130, .215), Vector2(.130, .235), Vector2(.1245, .245),
			Vector2(.130, .255), Vector2(.130, .335), Vector2(.125, .366), Vector2(.112, .396), Vector2(.090, .422),
			Vector2(.060, .440), Vector2(.030, .449), Vector2(0, .452)], 28)
	s.made = MADE_GATE


# Where the staff show their card: a hood, a lit window, keys and a slot.
func _reader(s: Solids, x: float) -> void:
	var at := Vector3(x, 1.385, 8.50)
	_form(s, at, Vector2(.345, .46), Vector2.ONE * .045, [C_STEEL, Vector2(0, 0), Vector2(0, .142), Vector2(.004, .149),
			Vector2(.013, .153), Vector2(INF, .153)], true)
	_form(s, Vector3(x, 0, 8.598), Vector2(.385, .25), Vector2(0, .05), [C_STEEL, Vector2(INF, 1.610), Vector2(.006, 1.610),
			Vector2(0, 1.616), Vector2(0, 1.627), Vector2(.006, 1.633), Vector2(INF, 1.636)])
	_form(s, Vector3(x, 1.45, 8.65), Vector2(.278, .128), Vector2.ONE * .024, [C_IRON, Vector2(0, 0), Vector2(0, .018),
			Vector2(.004, .024), Vector2(.012, .026), Vector2(.018, .023), Vector2(.020, .016), C_SCREEN, Vector2(.021, .016),
			Vector2(INF, .016)], true)
	s.edge = .004
	for i in 3:      # the slots before its loudspeaker, and what the window shows
		s.box(Vector3(x, 1.542 + i * .018, 8.6525), Vector3(.15, .007, .005), C_IRON)
		s.box(Vector3(x - [.028, .046, .062][i], 1.474 - i * .024, 8.666), Vector3([.144, .108, .076][i], .009, .005), C_SCREEN.lightened(.45))
	for i in 12:
		var tint: Color = {9: C_RED, 11: C_SCREEN}.get(i, C_CREAM)
		s.box(Vector3(x - .088 + (i % 3) * .050, 1.342 - (i / 3) * .042, 8.657), Vector3(.038, .030, .016), tint)
	s.box(Vector3(x + .108, 1.279, 8.658), Vector3(.050, .152, .022), C_IRON)
	s.box(Vector3(x + .108, 1.279, 8.6685), Vector3(.010, .118, .005), C_CREAM)
	s.edge = 0.0


# A cabinet with the motor in it, and the arm that stands up out of it for as long as the plant is open.
func _barrier(s: Solids, x: float) -> void:
	var at := Vector3(x, 0, 6.79)
	_form(s, at, Vector2(.78, .85), Vector2.ONE * .06, [C_IRON, Vector2(0, -.03), Vector2(0, .052), Vector2(.008, .064),
			Vector2(.036, .070)])
	_form(s, at, Vector2(.71, .78), Vector2.ONE * .05, [C_STEEL, Vector2(0, .06), Vector2(0, .938), Vector2(-.012, .946),
			Vector2(-.018, .956), Vector2(-.018, .982), Vector2(-.011, .996), Vector2(.006, 1.004), Vector2(INF, 1.012)])
	_form(s, at, Vector2(.48, .47), Vector2.ONE * .05, [C_IRON, Vector2(0, 1.0), Vector2(0, 1.066), Vector2(.008, 1.080),
			Vector2(.024, 1.086), Vector2(INF, 1.086)])
	var bolt := _bolt(.032, C_GALV, 14)
	for side: float in [-1.0, 1.0]:
		_form(s, at + Vector3(0, 1.225, side * .112), Vector2(.20, .33), Vector2(.02, .095), [C_PLINTH, Vector2(INF, -.017),
				Vector2(.006, -.017), Vector2(0, -.011), Vector2(0, .011), Vector2(.006, .017), Vector2(INF, .017)], true, 6)
		bolt.stamp(s, Transform3D(Basis(Vector3.UP, 0.0 if side > 0 else PI), at + Vector3(0, 1.285, side * .128)))
	var layers := []
	for i in 10:
		layers.append_array([C_IRON if i % 2 else C_GOLD, Vector2(0, 1.07 + .32 * i), Vector2(0, 1.39 + .32 * i)])
	layers.append_array([C_IRON, Vector2(-.007, 4.264), Vector2(-.010, 4.272), Vector2(-.010, 4.318), Vector2(-.004, 4.338),
			Vector2(.018, 4.350), Vector2(INF, 4.353)])
	_form(s, at, Vector2(.134, .173), Vector2.ONE * .028, layers)
	# The door looks at the road.
	s.frame = Transform3D(Basis(Vector3.UP, -PI * .5 * signf(x)), at)
	_form(s, Vector3(0, .50, .352), Vector2(.60, .72), Vector2.ONE * .035, [C_IRON, Vector2(-.008, 0), Vector2(-.008, .0045),
			Vector2(0, .0045), C_STEEL, Vector2(0, .012), Vector2(.004, .018), Vector2(.013, .021), Vector2(INF, .021)], true)
	s.edge = .004
	for i in 4:
		s.box(Vector3(0, .69 + i * .036, .372), Vector3(.34, .015, .010), C_IRON)
	for y: float in [.28, .72]:
		s.rod(Vector3(-.300, y-.045, .366), Vector3(-.300, y+.045, .366), .013, C_IRON, 8)
	s.turn(Vector3(.215, .50, .372), Vector3.BACK, [C_IRON, Vector2(.036, 0), Vector2(.036, .006), Vector2(.030, .011),
			Vector2(0, .011)], 16)
	s.box(Vector3(.215, .50, .390), Vector3(.020, .095, .020), C_IRON)
	s.edge = 0.0
	s.frame = Transform3D.IDENTITY


# The guard's booth: pressed steel walls, a desk that runs out to a sill, and a roof with a drip edge.
func _booth(s: Solids) -> void:
	var at := Vector3(7, 0, 6.6)
	var soft := Vector2.ONE * .035
	_form(s, at, Vector2(3.10, 2.57), soft * .8, [C_STEEL, Vector2(0, .30), Vector2(0, 1.11)])
	for panel: Array in [[PI * .5, 0.0, 2.06, 1.55], [-PI * .5, 0.0, 2.06, 1.55], [PI, -1.02, .76, 1.285], [PI, 1.02, .76, 1.285]]:
		s.frame = Transform3D(Basis(Vector3.UP, panel[0]), at)
		_form(s, Vector3(panel[1], .715, panel[3]), Vector2(panel[2], .46), soft * 1.6, [C_STEEL, Vector2(0, -.004), Vector2(0, .005),
				Vector2(.005, .010), Vector2(.020, .010), Vector2(.025, .005), Vector2(.025, -.004)], true)
	s.frame = Transform3D.IDENTITY
	_form(s, at, Vector2(3.20, 2.67), soft * .74, [C_BLUE, Vector2(0, -.03), Vector2(0, .322), Vector2(.005, .332), Vector2(.055, .350)])
	_form(s, at, Vector2(3.10, 2.57), soft * .8, [C_STEEL, Vector2(0, 2.36), Vector2(0, 2.64)])
	_form(s, at, Vector2(3.25, 2.76), soft * .74, [C_BLUE, Vector2(.10, 2.206), Vector2(.014, 2.207), Vector2(.004, 2.211),
			Vector2(0, 2.220), Vector2(0, 2.358), Vector2(.004, 2.367), Vector2(.014, 2.371), Vector2(.12, 2.372)])
	_form(s, at, Vector2(3.62, 3.06), soft * 2, [C_BLUE, Vector2(.28, 2.630), Vector2(.018, 2.630), Vector2(.005, 2.635),
			Vector2(0, 2.646), Vector2(0, 2.700), Vector2(.008, 2.706), Vector2(.008, 2.722), Vector2(0, 2.728), Vector2(0, 2.862),
			Vector2(.006, 2.878), Vector2(.022, 2.888), Vector2(.127, 2.902), C_STEEL, Vector2(.130, 2.902), Vector2(.130, 2.950),
			Vector2(.136, 2.968), Vector2(.152, 2.976), Vector2(INF, 2.990)])
	for x: float in [-1.0, 1.0]:
		_form(s, at + Vector3(x * 1.5, 0, 0), Vector2(.10, .083), soft * .5, [C_BLUE, Vector2(0, 1.2), Vector2(0, 2.21)])
		for z: float in [-1.26, 1.26]:
			_form(s, at + Vector3(x * 1.5, 0, z), Vector2(.186, .186), soft * .74, [C_BLUE, Vector2(0, 1.2), Vector2(0, 2.21)])
			_form(s, at + Vector3(x * .52, 0, z), Vector2(.077, .104), soft * .5, [C_BLUE, Vector2(0, 1.2), Vector2(0, 2.21)])
	# Bright rails hold the panes.
	s.edge = .006
	for y: float in [1.226, 2.188]:
		for side: float in [-1.0, 1.0]:
			s.box(at + Vector3(0, y, side * 1.26), Vector3(2.9, .040, .050), C_GALV)
			s.box(at + Vector3(side * 1.5, y, 0), Vector3(.050, .040, 2.4), C_GALV)
	s.edge = 0.0
	_roof(s,at)
	_desk(s, at)
	# The door looks at the plant.
	s.frame = Transform3D(Basis(Vector3.UP, PI), at)
	_form(s, Vector3(0, 1.10, 0), Vector2(.98, 2.20), Vector2(0, .03), [C_STEEL, Vector2(0, 1.26), Vector2(0, 1.460),
			Vector2(.004, 1.466), Vector2(.012, 1.469), Vector2(.056, 1.469), Vector2(.062, 1.465), Vector2(.062, 1.4445), C_BLUE,
			Vector2(.066, 1.4445), Vector2(.066, 1.452), Vector2(.069, 1.456), Vector2(INF, 1.456)], true)
	_form(s, Vector3(0, 1.60, 0), Vector2(.46, .62), soft, [C_BLUE.darkened(.2), Vector2(0, 1.45), Vector2(0, 1.468), Vector2(.004, 1.473),
			Vector2(.012, 1.475), Vector2(.030, 1.475), Vector2(.036, 1.470), C_SCREEN, Vector2(.037, 1.462), Vector2(INF, 1.462)], true)
	_form(s, Vector3(0, .22, 0), Vector2(.74, .26), soft * .5, [C_GALV, Vector2(0, 1.45), Vector2(0, 1.460), Vector2(.004, 1.462),
			Vector2(INF, 1.462)], true)
	_form(s, Vector3(.29, 1.05, 0), Vector2(.13, .21), soft, [C_GALV, Vector2(0, 1.45), Vector2(0, 1.463), Vector2(.004, 1.466),
			Vector2(INF, 1.466)], true)
	_form(s, Vector3(.27, 1.05, 0), Vector2(.172, .072), Vector2.ONE * .030, [C_GALV, Vector2(0, 1.46), Vector2(0, 1.501), Vector2(.005, 1.509),
			Vector2(.016, 1.513), Vector2(INF, 1.514)], true)
	for y: float in [.30, 1.10, 1.90]:
		s.rod(Vector3(-.437, y-.05, 1.468), Vector3(-.437, y+.05, 1.468), .013, C_GALV, 10)
	s.frame = Transform3D.IDENTITY


# What lies on the desk behind the glass: a radio, the logbook, a flask, and the back of the chair.
func _desk(s: Solids, at: Vector3) -> void:
	var small := Vector2.ONE * .028
	s.frame = Transform3D(Basis.IDENTITY, at)
	_form(s, Vector3.ZERO, Vector2(3.38, 2.89), small * 1.3, [C_CREAM, Vector2(.16, 1.080), Vector2(.016, 1.082), Vector2(.005, 1.087),
			Vector2(0, 1.096), Vector2(0, 1.194), Vector2(.004, 1.204), Vector2(.014, 1.209), Vector2(INF, 1.210)])
	s.made = MADE_DESK
	_form(s, Vector3(-.63, 1.349, 0), Vector2(.49, .29), small, [C_IRON, Vector2(INF, .832), Vector2(.007, .832), Vector2(0, .840),
			Vector2(0, 1.018), Vector2(.005, 1.027), Vector2(.014, 1.031), Vector2(INF, 1.031)], true)
	_form(s, Vector3(-.63, 1.384, 0), Vector2(.41, .118), small * .7, [C_STEEL, Vector2(0, 1.025), Vector2(0, 1.048), Vector2(.003, 1.052),
			Vector2(.010, 1.053), Vector2(.014, 1.050), C_CREAM, Vector2(.0145, 1.046), Vector2(INF, 1.046)], true)
	s.edge = .002
	for i in 9:
		s.box(Vector3(-.79 + .04 * i, 1.405, 1.046), Vector3(.004, .018 if i % 2 else .032, .002), C_IRON)
	s.box(Vector3(-.49, 1.384, 1.048), Vector3(.009, .078, .005), C_RED)
	for i in 4:
		s.box(Vector3(-.63, 1.244 + .022 * i, 1.031), Vector3(.24, .008, .006), C_STEEL)
	s.edge = 0.0
	for x: float in [-.815, -.445]:
		s.turn(Vector3(x, 1.278, 1.028), Vector3.BACK, [C_STEEL, Vector2(.030, 0), Vector2(.028, .022), Vector2(.022, .027), Vector2(0, .027)], 16)
	s.sweep(Solids.bend([Vector3(-.74, 1.485, .93), Vector3(-.74, 1.54, .93), Vector3(-.44, 1.54, .93), Vector3(-.44, 1.485, .93)], .035, .3),
			[C_STEEL, Vector2(.009, 0), Vector2(.009, .39)], 8, Vector2(1, .6), Vector3.BACK)
	s.turn(Vector3(-.80, 1.47, .92), Vector3.UP, [C_IRON, Vector2(.018, 0), Vector2(.018, .040), Vector2(.012, .046), Vector2(.012, .312),
			Vector2(.017, .318), Vector2(.019, .330), Vector2(.013, .343), Vector2(0, .347)], 12)
	# An open book. Its leaves swell on both sides of the fold.
	_form(s, Vector3(.08, 0, .89), Vector2(.494, .372), small * .5, [C_BLUE, Vector2(0, 1.20), Vector2(0, 1.236), Vector2(.003, 1.241),
			Vector2(INF, 1.242)])
	var pages: Array[PackedVector3Array] = []
	for z: float in [.728, .728, 1.052, 1.052]:
		var ring := PackedVector3Array()
		for q: Vector2 in [Vector2(-.215, 1.24), Vector2(.215, 1.24), Vector2(.215, 1.256), Vector2(.16, 1.269), Vector2(.09, 1.274),
				Vector2(.03, 1.270), Vector2(0, 1.261), Vector2(-.03, 1.270), Vector2(-.09, 1.274), Vector2(-.16, 1.269), Vector2(-.215, 1.256)]:
			ring.push_back(Vector3(.08 + q.x, q.y, z))
		pages.push_back(ring)
	pages[0].fill(Vector3(.08, 1.25, .728))
	pages[3].fill(Vector3(.08, 1.25, 1.052))
	s.skin(pages, PackedColorArray([C_CREAM, C_CREAM, C_CREAM, C_CREAM]))
	s.box(Vector3(.08, 1.262, .89), Vector3(.005, .004, .322), C_CREAM.darkened(.45))
	for i in 7:
		for x: float in [-.035, .195]:
			if x < .1 or i < 3:
				s.box(Vector3(x, 1.2735, .765 + i * .040), Vector3(.115, .004, .006), C_BLUE)
	s.rod(Vector3(.16, 1.282, .98), Vector3(.25, 1.276, .86), .0055, C_RED, 8)
	s.turn(Vector3(.74, 1.204, .94), Vector3.UP, [C_STEEL, Vector2(.069, 0), Vector2(.069, .022), C_RED, Vector2(.0675, .023), Vector2(.0675, .305),
			Vector2(.0655, .322), C_STEEL, Vector2(.0665, .324), Vector2(.0665, .368), Vector2(.063, .380), Vector2(.052, .387), Vector2(0, .389)], 24)
	s.sweep(Solids.bend([Vector3(.80, 1.47, .94), Vector3(.86, 1.47, .94), Vector3(.86, 1.30, .94), Vector3(.80, 1.30, .94)], .03, .3),
			[C_IRON, Vector2(.010, 0), Vector2(.010, .27)], 8, Vector2(1, .6), Vector3.BACK)
	_form(s, Vector3(-.24, 1.45, 0), Vector2(.56, .53), small * 2.3, [C_RUBBER, Vector2(INF, -.550), Vector2(.03, -.550), Vector2(.009, -.543),
			Vector2(0, -.525), Vector2(0, -.435), Vector2(.009, -.418), Vector2(.03, -.411), Vector2(INF, -.411)], true)
	_form(s, Vector3(-.24, 1.46, 0), Vector2(.49, .42), small * 1.7, [C_SCREEN, Vector2(0, -.42), Vector2(0, -.381), Vector2(.006, -.375),
			Vector2(INF, -.375)], true)
	for i in 3:
		_form(s, Vector3(-.24, 1.332 + .128 * i, 0), Vector2(.44, .122), small * 1.4, [C_SCREEN, Vector2(0, -.385), Vector2(0, -.372),
				Vector2(.007, -.358), Vector2(.024, -.349), Vector2(INF, -.345)], true)
	s.made = MADE_GATE
	# The lamp over it.
	_form(s, Vector3(0, 0, .12), Vector2(1.09, .32), small * 1.2, [C_IRON, Vector2(INF, 2.100), Vector2(.018, 2.100), Vector2(.005, 2.104),
			Vector2(0, 2.114), Vector2(0, 2.225)])
	_form(s, Vector3(0, 0, .12), Vector2(1.02, .25), small, [C_CREAM, Vector2(INF, 2.060), Vector2(.03, 2.062), Vector2(.008, 2.068),
			Vector2(0, 2.082), Vector2(0, 2.104)])
	s.frame = Transform3D.IDENTITY


# The guard booth has a dark hipped roof with overhanging eaves.
# A few courses carry the pitch around the corners.
func _roof(s: Solids, at: Vector3) -> void:
	var peak := at + Vector3.UP*4.14
	var corners := [Vector3(-1.96,2.86,1.75),Vector3(1.96,2.86,1.75),
			Vector3(1.96,2.86,-1.75),Vector3(-1.96,2.86,-1.75)]
	for i in 4:
		var a: Vector3 = at + corners[i]
		var b: Vector3 = at + corners[(i+1)%4]
		s.face(a,b,peak,C_ROOF_GREEN if i%2==0 else C_ROOF_DARK)
		s.face(a,at + Vector3.UP*2.86,b,C_ROOF_DARK)
		s.strut(a,b,.075,C_ROOF_DARK)
		s.strut(a,peak,.047,C_ROOF_DARK)
		for j in range(1,5):
			s.strut(a.lerp(peak,.2*j),b.lerp(peak,.2*j),.017,C_ROOF_DARK,4)
	s.box(peak,Vector3(.13,.09,.13),C_ROOF_DARK)


# A small pressed steel plate on the chain link. The two rails catch
# the studs through the mesh. The painted strokes sit above the night wash.
func nameplate(paint: Material) -> ArrayMesh:
	var s := Solids.new()
	var stud := _bolt(.024,C_GALV,8)
	for side in [-1.,1.]:
		var at := PLATE + Vector3(1.74 * side,0,0)
		s.box(at + Vector3.FORWARD * .077,Vector3(.084,2.12,.123),C_IRON)
		for y in [-.79,.79]:
			stud.stamp(s,Transform3D(Basis.IDENTITY,at + Vector3(0,y,.047)))
	_form(s,PLATE,PLATE_SIZE,Vector2(.088,.088),[C_SIGN_INK,Vector2(INF,-.034),
			Vector2(0,-.034),Vector2(0,.039),Vector2(.012,.052),Vector2(.043,.052),
			Color(C_SIGN_BG,.87),Vector2(.049,.037),Vector2(INF,.037)],true)
	# A couple of different weights and a wandering baseline, like the
	# three lines of block lettering on a cel. There is no font texture.
	var centre := PLATE + Vector3.BACK*.043
	_line(s, "SPRINGFIELD", centre + Vector3.UP*.535, 3.24, .44, C_SIGN_INK)
	_line(s, "NUCLEAR", centre, 2.28, .44, C_SIGN_INK)
	_line(s, "POWER PLANT", centre + Vector3.DOWN*.535, 3.29, .44, C_SIGN_INK)
	return s.mesh_with(paint)


# Centre lines of the sign painter's strokes in tenths of a cap height.
# Each pair is a point, starting in the bottom left corner of a letter.
const STROKES := {
	"S":[[6,8.7, 5,9.8, 2.4,10, .6,9.1, 0,7.4, .8,6, 5.2,4.3, 6,2.9, 5.6,1.1, 4,0, 1.4,.1, 0,1.5]],
	"P":[[0,0, 0,10, 3.9,10, 5.6,9, 6,7.3, 5.6,5.7, 4.2,4.7, 0,4.7]],
	"R":[[0,0, 0,10, 4,10, 5.8,8.7, 6,7, 5,5.4, 3,4.8, 0,4.8], [2.6,4.8, 6,0]],
	"I":[[0,10, 0,0]],
	"N":[[0,0, 0,10, 6,0, 6,10]],
	"G":[[6,8.6, 5.1,9.8, 2.2,10, .6,8.7, 0,6, .1,3.2, .8,1.2, 2.5,0, 5,.2, 6,1.1, 6,4.6, 3.5,4.6]],
	"F":[[0,0, 0,10, 5.8,10], [0,5.5, 4.7,5.5]],
	"E":[[5.9,10, 0,10, 0,0, 6,0], [0,5.2, 4.7,5.2]],
	"L":[[0,10, 0,0, 5.8,0]],
	"D":[[0,0, 0,10, 3.5,10, 5.4,8.8, 6,6, 5.9,3, 5,1, 3,0, 0,0]],
	"U":[[0,10, 0,2.7, .6,1, 2.2,0, 4,0, 5.5,1, 6,2.7, 6,10]],
	"C":[[6,8.4, 4.9,9.8, 2.4,10, .6,8.8, 0,6.5, 0,3.1, .7,1.1, 2.4,0, 5,.2, 6,1.8]],
	"A":[[0,0, 2.7,10, 3.7,10, 6.4,0], [1.1,3, 5.4,3]],
	"W":[[0,10, 1.8,0, 4.2,6.9, 6.7,0, 8.5,10]],
	"O":[[3,10, 4.8,9.6, 5.8,8, 6,4.6, 5.7,1.9, 4.4,.3, 2.2,0, .6,1.1, 0,3.6, .1,7.1, 1,9.3, 3,10]],
	"T":[[0,10, 6,10], [3,10, 3,0]],
	"M":[[0,0, 0,10, 3.9,4.5, 7.8,10, 7.8,0]],
	"'":[[.5,10, 0,7.4]]
}


static func _line(s: Solids, words: String, at: Vector3, width: float, h: float, tint: Color) -> void:
	var spacing := {"I":4., "W":12.5, "M":12., "'":4.35, " ":5.}
	var length := -1.5
	for letter in words:
		length += spacing.get(letter,10.)
	var step := width / length
	var x := -width*.5 + step*1.25
	var weight := minf(h*.103,step*1.29)
	var up := (h - 2.*weight)*.1
	for i in words.length():
		var letter := words[i]
		var ink := at + Vector3(x, -5.*up+.15*up*sin(i*2.3+at.y), 0.)
		for stroke: Array in STROKES.get(letter, []):
			var last := Vector3.ZERO
			for j in range(0,stroke.size(),2):
				var p := ink + Vector3(step*(stroke[j]+.19*sin(i*3.)*stroke[j+1]*.1), stroke[j+1]*up,0.)
				if j:
					var out := Vector3.BACK.cross(p-last).normalized()*weight
					s.face(last-out,p-out,p+out,tint,last+out)
				# Rounded joins keep the same bold weight around the bends.
				var a := Vector3.RIGHT*weight
				for k in 8:
					var b := a.rotated(Vector3.BACK,TAU/8.)
					s.face(p,p+a,p+b,tint)
					a = b
				last = p
		x += spacing.get(letter,10.)*step


# One run of the fence: a frame of steel tube, the wire with its fittings, and a coil of barbed wire along the top.
func _fence(tubes: Solids, s: Solids, diamonds: Solids, barb: Solids, run: Vector3) -> void:
	var from := run.x + (.085 if absf(run.x) > 3.7 else .315)      # a striped post is wider than one of the fence
	var to := run.y - (.085 if absf(run.y) > 3.7 else .315)
	var rows := roundi((to - from) / .244)
	var wide := (to - from) / rows
	for i in rows:
		var x := from + wide * i
		diamonds.stamp(s, Transform3D(Basis.from_scale(Vector3(wide / .244, 1, 1)), Vector3(x, 0, 8.297 - _lean(x + wide * .5))))
	for i in floori(rows / 3.0):      # ties on the top rail
		s.box(Vector3(from + wide * (3 * i + 1.5), 2.31, 8.264), Vector3(.012, .086, .080), C_GALV)
	s.edge = .004
	for x: float in [from, to]:
		s.box(Vector3(x, 1.26, 8.297), Vector3(.024, 2.13, .030), C_GALV)
	tubes.edge = .009
	for y: float in [.21, 2.31]:
		tubes.box(Vector3((run.x + run.y) * .5, y, 8.22), Vector3(run.y - run.x, .078, .078), C_IRON)
	tubes.edge = 0.0
	for y: float in [.81, 1.36, 1.91, 2.52]:
		tubes.strut(Vector3(run.x, y, 8.22), Vector3(run.y, y, 8.22), .0195, C_IRON, 12)
	var rivet := _bolt(.012, C_GALV, 8)
	var bays := roundi((run.y - run.x) / run.z)
	for i in bays:
		var a := Vector3(run.x + run.z * i, .25, 8.22)
		var d := a + Vector3(run.z, 2.06, 0)
		tubes.strut(a, d, .0255, C_STEEL, 12)
		tubes.strut(Vector3(a.x, d.y, a.z), Vector3(d.x, a.y, a.z), .0255, C_STEEL, 12)
		for j in 8:
			var x := a.x + run.z * (j + .5) / 8
			tubes.strut(Vector3(x, .21, 8.22), Vector3(x, 2.31, 8.22), .0172, C_STEEL, 12)
		var cross := (a + d) * .5      # a plate joins the braces
		tubes.turn(cross, Vector3.BACK, [C_STEEL, Vector2(0, -.032), Vector2(.066, -.032), Vector2(.070, -.028), Vector2(.070, .028),
				Vector2(.066, .032), Vector2(0, .032)], 20)
		_bolt(.017, C_GALV).stamp(s, Transform3D(Basis.IDENTITY, cross + Vector3.BACK * .032))
	var posts: Array[float] = []
	for i in bays + 1:
		var x := run.x + run.z * i
		if absf(x) < 3.7:      # the coil ends at the side of a striped post
			posts.push_back(3.93 * signf(x))
			continue
		posts.push_back(x)
		var at := Vector3(x, 0, 8.22)
		_form(tubes, at, Vector2(.134, .134), Vector2.ONE * .024, [C_IRON, Vector2(0, .30), Vector2(0, 2.625), Vector2(-.010, 2.632),
				Vector2(-.014, 2.640), Vector2(-.014, 2.660), Vector2(-.006, 2.674), Vector2(.026, 2.690), Vector2(INF, 2.697)], false, 3)
		tubes.made = MADE_OTHER
		_form(tubes, at, Vector2(.286, .286), Vector2.ONE * .03, [C_STEEL, Vector2(0, -.06), Vector2(0, .325), Vector2(.010, .341),
				Vector2(.034, .351), Vector2(.078, .357)], false, 3)
		tubes.made = MADE_GATE
		var side := 0.0 if x > run.x + .1 and x < run.y - .1 else 1.0 if x < run.x + .1 else -1.0
		for y: float in [.50, 1.08, 1.63, 2.12]:
			# A band clamps the end of the wire to its post. Between two bays a tie is enough.
			if side:
				s.box(at + Vector3(0, y, 0), Vector3(.148, .036, .148), C_GALV)
				s.box(at + Vector3(side * .085, y, .077), Vector3(.075, .036, .034), C_GALV)
				rivet.stamp(s, Transform3D(Basis.IDENTITY, at + Vector3(side * .085, y, .093)))
			else:
				s.box(at + Vector3(0, y, .017 - _lean(x) * .5), Vector3(.146, .013, .152 - _lean(x)), C_GALV)
	s.edge = 0.0
	_coil(s, barb, posts)


# The big sign is bolted to the posts, so behind it the wire has to lie back against the rails.
static func _lean(x: float) -> float:
	return .025 * clampf((PLATE_SIZE.x*.5 + .45 - absf(x-PLATE.x)) / .45, 0, 1)


# Two strands of woven wire make a row of diamonds. Each climbs in a flat spiral: across in front, back again behind,
# with a twist at both ends that hooks into its neighbour's.
func _diamonds() -> Solids:
	var s := _solids(MADE_GATE)
	for strand in 2:
		var path := PackedVector3Array()
		for k in 13:
			var right := (k + strand) % 2 == 1
			var knuckle := Vector3(.122 * strand + (.129 if right else -.007), .21 + .175 * k, 0)
			var leaves := Vector3(0, .018, -.007 if right else .007)
			if k > 0:
				path.push_back(knuckle - leaves)
			if k < 12:
				path.push_back(knuckle + leaves)
		s.sweep(path, [C_TRIM_INK, Vector2.ZERO, Vector2(.0062, 0), Vector2(.0062, Solids.length(path)),
				Vector2(0, Solids.length(path))], 3, Vector2.ONE, Vector3.BACK)
	return s


# Leans along the run, so that its loops read from the street as well as along the fence. Over a post between two bays
# it is always at the top of a loop. Otherwise the wire would run through the post.
func _coil(s: Solids, barb: Solids, posts: Array[float]) -> void:
	var long := posts[-1] - posts[0]
	var loops := maxi(2, roundi(long / .5))
	var turned: Array[float] = []      # how often the wire has gone round at each post
	for x in posts:
		turned.push_back(floorf(loops * (x - posts[0]) / long) + .5)
	turned[0] = 0.0
	turned[-1] = loops
	var point := func(turns: float) -> Vector3:
		var k := clampi(turned.bsearch(turns, false), 1, posts.size() - 1)
		return Vector3(remap(turns, turned[k-1], turned[k], posts[k-1], posts[k]) + .163*sin(TAU*turns),
				2.759 - .244*cos(TAU*turns), 8.22 + .206*sin(TAU*turns))
	var path := PackedVector3Array()
	for i in loops*24 + 1:
		path.push_back(point.call(i/24.0))
	s.pipe(path, .0105, .0105, C_TRIM_INK, 4)
	for i in loops*4:
		var turns := (i + .5)/4.0
		var way: Vector3 = point.call(turns + .01) - point.call(turns - .01)
		var pose := Basis(Quaternion(Vector3.BACK, way.normalized())) * Basis(Vector3.BACK, 1.1*i)
		barb.stamp(s, Transform3D(pose, point.call(turns)))
	for i in range(1, loops):      # clipped to the top rail
		var x: float = point.call(float(i)).x
		s.strut(Vector3(x-.018, 2.518, 8.22), Vector3(x+.018, 2.518, 8.22), .026, C_GALV, 8)


# Two short wires, twisted round the long one and cut to a point.
func _barb() -> Solids:
	var s := _solids(MADE_GATE)
	s.strut(Vector3(0, 0, -.016), Vector3(0, 0, .016), .0185, C_PLINTH, 6)
	for k in 2:
		var way := Vector3(cos(PI*.5*k), sin(PI*.5*k), .28*(k*2-1)).normalized()
		s.turn(Vector3(0, 0, .010*(1-k*2)) - way*.072, way, [C_PLINTH, Vector2.ZERO, Vector2(.0095, .072), Vector2(0, .144)], 3)
	return s


func build(shell: RefCounted, detail: RefCounted, lights: Node, w: float, h: float) -> void:
	var half: float = w * 0.5
	shell.made = MADE
	detail.made = MADE
	_ground(shell, detail, lights, half, h)
	_portico(shell, detail, lights)
	_planters(shell, detail, lights)
	_upper(shell, detail, lights, h)
	_rooftop(shell, detail)
	_gate_lights(detail.frame, lights)
	# The next building of the block draws into the same two batches.
	shell.made = {}
	detail.made = {}


# ---------------------------------------------------------------- ground floor

func _ground(shell: RefCounted, detail: RefCounted, lights: Node, half: float, h: float) -> void:
	# The two partitions stop at the heavy posts. Keep the clock
	# and exhausts on a solid spandrel below the eastern clerestory.
	var cuts := [Rect2(-1, 0, 2, 2.3), Rect2(-15.215, 1, 9.08, 4.3),
			Rect2(-5.865, 1, 3.315, 4.3), Rect2(2.55, 1, 3.315, 4.3),
			Rect2(6.135, 3.26, 9.08, 2.04)]
	shell.pierced(0, h * .5, .02, half * 2, h, C_WALL, cuts)
	# Blue corner pilasters, full height. They stop short of z 0.115 so the
	# scene's gutter downpipe at x -15.615, z 0.185 keeps its clearance.
	_slab(shell, Vector3(-half, 0.0, -0.04), Vector3(-half + 0.78, h, 0.10), C_WALL2)
	_slab(shell, Vector3(half - 0.78, 0.0, -0.04), Vector3(half, h, 0.10), C_WALL2)
	# Plinth, broken at the entrance, and the trim band with its ink shadow line.
	_slab(shell, Vector3(-half + 0.78, 0.0, -0.04), Vector3(-1.30, 0.92, 0.10), C_PLINTH)
	_slab(shell, Vector3(1.30, 0.0, -0.04), Vector3(half - 0.78, 0.92, 0.10), C_PLINTH)
	_slab(shell, Vector3(-half + 0.78, h - 0.30, -0.04), Vector3(half - 0.78, h, 0.10), C_TRIM)
	_slab(detail, Vector3(-half + 0.78, h - 0.36, -0.04), Vector3(half - 0.78, h - 0.30, 0.085), C_TRIM_INK)
	# Curtain-wall grids either side of the entrance bay, one mid rail each.
	var mids: PackedFloat32Array = PackedFloat32Array([3.19])
	_grid(shell, detail, lights, -15.215, -6.135, 1.0, h - .5, 6, mids)
	for side: float in [-1.0, 1.0]:
		_grid(shell, detail, lights, 4.2075 * side - 1.6575, 4.2075 * side + 1.6575,
				1.0, h - .5, 2, mids)
	_grid(shell, detail, lights, 6.135, 15.215, 3.26, h - .5, 6, PackedFloat32Array())
	var trim := _solids(MADE)
	# A sloping sill along the plinth throws the rain off, and the feet of the mullions end in it.
	for ends: Vector2 in [Vector2(-half + .78, -2.08), Vector2(2.08, half - .78)]:
		var rings: Array[PackedVector3Array] = []
		for i in 4:
			var ring := PackedVector3Array()
			for q: Vector2 in [Vector2(.02, .848), Vector2(.02, .966), Vector2(.09, .960), Vector2(.146, .938), Vector2(.154, .929),
					Vector2(.154, .862), Vector2(.144, .850)]:
				ring.push_back(Vector3(ends.x if i < 2 else ends.y, q.y, q.x) if i in [1, 2] else Vector3(ends[i / 3], .905, .08))
			rings.push_back(ring)
		trim.skin(rings, PackedColorArray([C_PLINTH, C_PLINTH, C_PLINTH, C_PLINTH]))
	# Standing seams on the blind wall, under the mullions.
	for i in 7:
		_slab(detail, Vector3(6.11 + i * 1.51333, .95, 0), Vector3(6.16 + i * 1.51333, 3.125, .058), C_WALL2)
	# Wall lamps between the pylons and the glass: an opal lens between two bronze caps.
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * 2.32, 0, .078)
		_form(trim, Vector3(s * 2.32, 2.86, .015), Vector2(.20, .44), Vector2.ONE * .05, [C_BRONZE, Vector2(0, 0), Vector2(0, .014),
				Vector2(.004, .019), Vector2(INF, .020)], true)
		_form(trim, at, Vector2(.156, .124), Vector2(0, .062), [C_LAMP, Vector2(0, 2.68), Vector2(0, 3.04)], false, 7)
		_form(trim, at, Vector2(.20, .145), Vector2(0, .072), [C_BRONZE, Vector2(INF, 2.62), Vector2(.050, 2.62), Vector2(.044, 2.632),
				Vector2(.014, 2.650), Vector2(.004, 2.660), Vector2(0, 2.672), Vector2(0, 2.690), Vector2(.008, 2.698), Vector2(.022, 2.698)], false, 7)
		_form(trim, at, Vector2(.20, .145), Vector2(0, .072), [C_BRONZE, Vector2(.022, 3.022), Vector2(.008, 3.022), Vector2(0, 3.030),
				Vector2(0, 3.048), Vector2(.004, 3.060), Vector2(.014, 3.070), Vector2(.044, 3.088), Vector2(.050, 3.100), Vector2(INF, 3.100)], false, 7)
		_form(trim, at, Vector2(.164, .128), Vector2(0, .064), [C_BRONZE, Vector2(.006, 2.846), Vector2(0, 2.850), Vector2(0, 2.870),
				Vector2(.006, 2.874)], false, 7)
		# At night the lens shines.
		var lens := _rim(Vector2(.156, .124), Vector2(0, .062), -.002, false, 7)
		for i in range(16, 40):
			var p := at + Vector3(lens[i % 32].x, 2.70, -lens[i % 32].y)
			var q := at + Vector3(lens[(i + 1) % 32].x, 2.70, -lens[(i + 1) % 32].y)
			for y: Vector2 in [Vector2(0, .146), Vector2(.174, .32)]:
				if p.distance_to(q) > .001:
					lights.highlight(detail.frame, p + Vector3.UP * y.x, q + Vector3.UP * y.x, q + Vector3.UP * y.y, p + Vector3.UP * y.y, _dusk(C_LAMP))
	_camera(trim, Vector3(0, 4.33, .02))
	trim.stamp(detail)


# The porch lamps of the town burn from dusk to dawn (lights/night.gdshader). This is their number.
static func _dusk(tint: Color, more := .25) -> Color:
	return Color(tint.lightened(more), 252 / 255.0)


# The sign has its own district circuit in Festivals. The permanent
# lights on the gate posts and in the booth stay here all year.
func _gate_lights(frame: Transform3D, lights: Node) -> void:
	var gate := frame.translated_local(Vector3.FORWARD * .065)
	# Radius, height, and how bright the lens is from there on. Its ribs stay a shade deeper.
	var lens: Array[Vector3] = [Vector3(.1335, .130, .12)]
	for i in 3:
		lens.append_array([Vector3(.1335, .157 + .04 * i, -.3), Vector3(.1335, .173 + .04 * i, .08 - .03 * i)])
	lens.append_array([Vector3(.1335, .338, -.04), Vector3(.1285, .369, -.06), Vector3(.1155, .400, -.08), Vector3(.0935, .4265, -.10),
			Vector3(.0635, .4445, -.12), Vector3(0, .456, 0)])
	for x: float in [-3.64, 3.64]:
		for i in 28:
			var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 28)
			var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 28)
			for k in lens.size() - 1:
				var low := Vector3(x, 2.925 + lens[k].y, 8.22)
				var high := Vector3(x, 2.925 + lens[k + 1].y, 8.22)
				lights.highlight(gate, low + a * lens[k].x, low + b * lens[k].x, high + b * lens[k + 1].x, high + a * lens[k + 1].x,
						_dusk(C_GOLD, lens[k].z))
		var glass := Vector3(x, 1.45, 8.6672)
		lights.highlight(gate, glass + Vector3(-.117, -.042, 0), glass + Vector3(.117, -.042, 0), glass + Vector3(.117, .042, 0),
				glass + Vector3(-.117, .042, 0), _dusk(C_SCREEN))
	var lamp := Vector3(7, 2.0585, 6.72)
	lights.highlight(gate, lamp + Vector3(-.48, 0, -.095), lamp + Vector3(.48, 0, -.095), lamp + Vector3(.48, 0, .095),
			lamp + Vector3(-.48, 0, .095), _dusk(C_CREAM))


# A security camera high over the entrance (above 2.5 m), on a swivel, under its own little roof.
func _camera(s: Solids, at: Vector3) -> void:
	s.turn(at, Vector3.BACK, [C_DARK, Vector2(.056, 0), Vector2(.056, .010), Vector2(.050, .015), Vector2(0, .015)], 18)
	s.sweep(Solids.bend([at, at + Vector3(0, 0, .105), at + Vector3(0, .055, .125)], .035, .26), [C_DARK, Vector2(.016, 0), Vector2(.016, .150)], 10)
	s.ball(at + Vector3(0, .052, .125), Vector3.ONE * .026, C_DARK, 12, 6)
	s.frame = Transform3D(Basis(Vector3.RIGHT, .26), at + Vector3(0, .125, .035))
	_form(s, Vector3.ZERO, Vector2(.135, .115), Vector2.ONE * .032, [C_DARK, Vector2(INF, 0), Vector2(.014, 0), Vector2(.004, .004), Vector2(0, .014),
			Vector2(0, .205), Vector2(.004, .212), Vector2(.012, .215), Vector2(INF, .215)], true)
	s.turn(Vector3(0, 0, .213), Vector3.BACK, [C_GALV, Vector2(.044, 0), Vector2(.044, .014), Vector2(.040, .018), Vector2(.034, .018), Vector2(.032, .008),
			C_MULL, Vector2(.032, .006), Vector2(.022, .012), Vector2(0, .016)], 18)
	_form(s, Vector3(0, .064, .125), Vector2(.155, .280), Vector2.ONE * .02, [C_DARK, Vector2(INF, 0), Vector2(.003, 0), Vector2(0, .004), Vector2(0, .010),
			Vector2(.003, .014), Vector2(INF, .015)])
	s.frame = Transform3D.IDENTITY


# Two clay tubs by the door: a clipped cypress, and tulips over a low carpet that stays green all winter.
func _planters(shell: RefCounted, detail: RefCounted, lights: Node) -> void:
	var tub := _tub()
	var green := Flora.Planter.new()
	var gold := Flora.Planter.new()      # so few tulips of one planter would all get the same colour
	# The butterflies draw lots among the tulips of the town. These stay out of it, or all of them would move.
	var tulips: Array = Flora.Stock.rooted.get_or_add(&"tulip", [])
	var known := tulips.size()
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * 3.12, 0, .64)
		tub.stamp(detail, Transform3D(Basis.IDENTITY, at))
		# The trim throws no shadow, so a plain block inside the tub does.
		_slab(shell, at + Vector3(-.40, .07, -.32), at + Vector3(.40, .53, .32), C_TERRA)
		var soil: Transform3D = detail.frame * Transform3D(Basis.IDENTITY, at + Vector3.UP * .555)
		green.add(&"cypress", soil.origin, PI * .5 * s, .145, 3, Vector3(1.65, 1, 1.65))
		for i in 5:
			green.add(&"drift", soil * Vector3([-.24, .24, 0, -.24, .24][i], 0, [.17, .17, .19, -.17, -.17][i]), 1.3 * i + s, .42,
					Flora.dyed(Flora.Dye.CREAM, i), Vector3(1, .6, 1))
		for i in 8:
			var way := Vector2.from_angle(TAU * (i + .5) / 8)
			(gold if i % 2 else green).add(&"tulip", soil * Vector3(way.x * .33, 0, way.y * .24), 1.9 * i, .60, 3 * i + i % 2)
	tulips.resize(known)
	green.finish(lights.get_parent(), "Plant entrance", 0.0)
	gold.finish(lights.get_parent(), "Plant tulips", 0.0)


# Fired clay: four feet, sides that widen towards a rolled rim, and a raised frame on the three sides one sees.
func _tub() -> Solids:
	var s := _solids(MADE)
	var size := Vector2(1.0, .84)
	var corner := Vector2.ONE * .10
	_form(s, Vector3.ZERO, size, corner, [C_TERRA, Vector2(INF, .045), Vector2(.090, .045), Vector2(.076, .052), Vector2(.070, .068),
			Vector2(.070, .118), Vector2(.076, .130), Vector2(.086, .136), Vector2(.034, .462), Vector2(.022, .478), Vector2(.018, .492),
			C_TERRA_D, Vector2(-.018, .494), Vector2(-.034, .501), Vector2(-.040, .515), Vector2(-.040, .570), Vector2(-.034, .588),
			Vector2(-.018, .598), Vector2(.014, .600), Vector2(.032, .596), Vector2(.044, .584), Vector2(.050, .568), Vector2(.052, .52)], false, 6)
	_form(s, Vector3.ZERO, size, corner, [C_SOIL, Vector2(.050, .535), Vector2(.12, .552), Vector2(INF, .565)], false, 6)
	for x: float in [-.33, .33]:
		for z: float in [-.25, .25]:
			_form(s, Vector3(x, 0, z), Vector2(.15, .13), Vector2.ONE * .035, [C_TERRA_D, Vector2(.012, -.03), Vector2(0, .010), Vector2(0, .050)], false, 3)
	for side: Array in [[0.0, .42, .70], [PI * .5, .50, .54], [-PI * .5, .50, .54]]:
		s.frame = Transform3D(Basis(Vector3.UP, side[0]) * Basis(Vector3.RIGHT, .158), Vector3.UP * .298
				+ Vector3.BACK.rotated(Vector3.UP, side[0]) * (side[1] - .061))
		_form(s, Vector3.ZERO, Vector2(side[2], .215), Vector2.ONE * .045, [C_TERRA, Vector2(0, -.004), Vector2(0, .006), Vector2(.005, .012), Vector2(.018, .012),
				Vector2(.023, .006), Vector2(.026, .000)], true, 5)
	s.frame = Transform3D.IDENTITY
	return s


# ------------------------------------------------------------------- portico

func _portico(shell: RefCounted, detail: RefCounted, lights: Node) -> void:
	var body := _solids(MADE)
	var fine := _solids(MADE)
	# Bronze jambs and pylons flank the doorway; nothing enters x -1..1.
	for s: float in [-1.0, 1.0]:
		_form(body, Vector3(s * 1.15, 0, .141), Vector2(.26, .318), Vector2(0, .025), [C_PORT2, Vector2(0, .30), Vector2(0, 2.62)])
		_form(fine, Vector3(s * 1.17, 0, .1585), Vector2(.34, .343), Vector2(0, .035), [C_PORT_D, Vector2(0, .006), Vector2(0, .335), Vector2(.005, .350),
				Vector2(.016, .362), Vector2(.042, .380)])
		_form(body, Vector3(s * 1.725, 0, .366), Vector2(.75, .768), Vector2(0, .07), [C_PORT2, Vector2(0, .30), Vector2(0, 2.63)], false, 5)
		_form(fine, Vector3(s * 1.725, 0, .3885), Vector2(.86, .803), Vector2(0, .11), [C_PORT_D, Vector2(0, .006), Vector2(0, .285), Vector2(.005, .302),
				Vector2(.016, .315), Vector2(.058, .340)], false, 5)
		# A joint between two sheets of the cladding.
		_form(fine, Vector3(s * 1.725, 0, .366), Vector2(.75, .768), Vector2(0, .07), [C_PORT_D, Vector2(.004, 1.054), Vector2(-.0015, 1.056),
				Vector2(-.0015, 1.064), Vector2(.004, 1.066)], false, 5)
	# The crown over the door: plates with round ends, each a little lighter and set back from the one below. The dark
	# strip's underside is 2.56, keeping the 2.5 m clearance over the doorway.
	_form(fine, Vector3(0, 0, .3535), Vector2(4.34, .743), Vector2(0, .14), [C_PORT_D, Vector2(INF, 2.56), Vector2(.012, 2.56), Vector2(.003, 2.564),
			Vector2(0, 2.573), Vector2(0, 2.636)], false, 6)
	for step: Array in [[4.40, .78, 2.62, 3.12, .16, C_PORT], [4.04, .745, 3.12, 3.38, .15, Color(0.839, 0.494, 0.184)],
			[3.56, .71, 3.38, 3.60, .14, Color(0.871, 0.533, 0.220)], [2.92, .675, 3.60, 3.77, .13, Color(0.902, 0.573, 0.255)],
			[2.04, .64, 3.77, 3.88, .12, Color(0.933, 0.612, 0.290)]]:
		var front: float = step[1]
		var low: float = step[2]
		var high: float = step[3]
		_form(body, Vector3(0, 0, (front - .018) * .5), Vector2(step[0], front + .018), Vector2(0, step[4]), [step[5], Vector2(INF, low), Vector2(.014, low),
				Vector2(.004, low + .004), Vector2(0, low + .014), Vector2(0, high - .024), Vector2(.007, high - .007), Vector2(.024, high), Vector2(INF, high)], false, 6)
	_raised(fine, "100", Vector3(0.0, 3.49, 0.709), 0.42, 0.16, .017, C_CREAM_LT)
	# Two lamps in the ceiling over the step. They come on at dusk.
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * .62, 2.561, .40)
		fine.turn(at, Vector3.DOWN, [C_BRONZE, Vector2(.092, 0), Vector2(.092, .005), Vector2(.086, .011), Vector2(.074, .012), Vector2(.068, .006),
				C_LAMP, Vector2(.067, .006), Vector2(.040, .009), Vector2(0, .010)], 24)
		for i in 8:
			var spoke := func(k: int) -> Vector3: return at + Vector3(.066 * cos(PI * k / 8), -.012, .066 * sin(PI * k / 8))
			lights.highlight(detail.frame, at + Vector3.DOWN * .012, spoke.call(i * 2), spoke.call(i * 2 + 1), spoke.call(i * 2 + 2), _dusk(C_LAMP))
	# Wayfinding on the left pylon, a dark sign so its letters glow at night.
	_form(fine, Vector3(-1.725, 2.205, 0), Vector2(.65, .66), Vector2.ONE * .05, [C_BOARD_G, Vector2(0, .742), Vector2(0, .781), Vector2(.004, .787),
			Vector2(.012, .790), Vector2(.017, .790), C_CREAM_LT, Vector2(.026, .790), C_BOARD_G, Vector2(INF, .790)], true, 5)
	detail.lettering("SECTOR", Vector3(-1.725, 2.36, .793), .50, .15, C_CREAM_LT)
	detail.lettering("7G", Vector3(-1.725, 2.10, .793), .35, .25, C_CREAM_LT)
	lights.luminous(detail.frame, "SECTOR", Vector3(-1.725, 2.36, .798), .50, .15, C_CREAM_LT)
	lights.luminous(detail.frame, "7G", Vector3(-1.725, 2.10, .798), .35, .25, C_CREAM_LT)
	# The proprietor gets his own cast bronze plaque with polished letters.
	_form(fine, Vector3(1.725, 1.515, 0), Vector2(.63, .53), Vector2.ONE * .03, [C_BRONZE, Vector2(0, .742), Vector2(0, .778), Vector2(.004, .785),
			Vector2(.012, .788), Vector2(.022, .787), Vector2(.028, .782), C_BRONZE.darkened(.38), Vector2(.031, .775), Vector2(INF, .775)], true)
	_raised(fine, "C. MONTGOMERY", Vector3(1.725, 1.655, .774), .46, .072, .011, C_CREAM_LT)
	_raised(fine, "BURNS", Vector3(1.725, 1.515, .774), .49, .128, .011, C_CREAM_LT)
	_raised(fine, "PROPRIETOR", Vector3(1.725, 1.367, .774), .35, .061, .011, C_CREAM_LT)
	var screw := _solids(MADE)
	screw.turn(Vector3.ZERO, Vector3.BACK, [C_BRONZE, Vector2(.0135, 0), Vector2(.0135, .003), Vector2(.010, .0075), Vector2(.005, .0095), Vector2(0, .010)], 14)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			screw.stamp(fine, Transform3D(Basis.IDENTITY, Vector3(-1.725 + x * .280, 2.205 + y * .286, .790)))
			screw.stamp(fine, Transform3D(Basis.IDENTITY, Vector3(1.725 + x * .266, 1.515 + y * .216, .775)))
	body.stamp(shell)
	fine.stamp(detail)


func _upper(shell: RefCounted, detail: RefCounted, lights: Node, h: float) -> void:
	var s2y0: float = h + .012           # Seat in the slab above the room ceiling.
	var s2y1: float = h + 3.35        # 9.15
	var s3y1: float = 12.0
	# Storey 2 shell: front, sides, rear, roof slab. The block is hollow, so
	# the existing lower roof and its vents sit untouched inside it.
	_slab(shell, Vector3(-15.1, s2y1, -30.0), Vector3(15.1, s2y1 + 0.15, -0.42), C_ROOF)
	# Storey 2 parapet with coping. The pieces touch and do not overlap.
	_slab(shell, Vector3(-15.1, 9.30, -0.72), Vector3(15.1, 9.66, -0.42), C_WALL2)
	_slab(detail, Vector3(-15.16, 9.66, -0.78), Vector3(15.16, 9.74, -0.36), C_TRIM)
	for s: float in [-1.0, 1.0]:
		_slab(shell, Vector3(s * 14.95 - 0.15, 9.30, -30.0), Vector3(s * 14.95 + 0.15, 9.66, -0.72), C_WALL2)
		_slab(detail, Vector3(s * 14.95 - 0.21, 9.66, -30.06), Vector3(s * 14.95 + 0.21, 9.74, -0.78), C_TRIM)
	_slab(shell, Vector3(-14.80, 9.30, -30.0), Vector3(14.80, 9.66, -29.70), C_WALL2)
	_slab(detail, Vector3(-14.74, 9.66, -30.06), Vector3(14.74, 9.74, -29.64), C_TRIM)
	# Storey 3 shell, stepped back and in, standing on the storey 2 roof slab.
	_slab(shell, Vector3(-13.5, s3y1, -28.6), Vector3(13.5, s3y1 + 0.15, -1.15), C_ROOF)
	_slab(shell, Vector3(-13.5, 12.15, -1.45), Vector3(13.5, 12.48, -1.15), C_WALL2)
	_slab(detail, Vector3(-13.56, 12.48, -1.51), Vector3(13.56, 12.56, -1.09), C_TRIM)
	for s: float in [-1.0, 1.0]:
		_slab(shell, Vector3(s * 13.35 - 0.15, 12.15, -28.6), Vector3(s * 13.35 + 0.15, 12.48, -1.45), C_WALL2)
		_slab(detail, Vector3(s * 13.35 - 0.21, 12.48, -28.66), Vector3(s * 13.35 + 0.21, 12.56, -1.51), C_TRIM)
	_slab(shell, Vector3(-13.20, 12.15, -28.6), Vector3(13.20, 12.48, -28.30), C_WALL2)
	_slab(detail, Vector3(-13.14, 12.48, -28.66), Vector3(13.14, 12.56, -28.24), C_TRIM)
	# Small vents on the visible front strip of the storey 2 roof.
	for s: float in [-1.0, 1.0]:
		_slab(detail, Vector3(s * 6.0 - 0.25, 9.30, -0.98), Vector3(s * 6.0 + 0.25, 9.72, -0.56), C_SAGE)
		_slab(detail, Vector3(s * 6.0 - 0.31, 9.72, -1.04), Vector3(s * 6.0 + 0.31, 9.80, -0.50), C_DARK)
	# Storey 2 street front: full curtain-wall grid with the big graphic atom.
	_face_front(shell, detail, lights, -0.42, 15.1, 14.2, 6.35, 8.62, 14, s2y0, s2y1)
	_atom_sign(detail, Vector3(0.0, 7.55, -0.42 + .11), 1.05)
	var ss: Transform3D = shell.frame
	var sd: Transform3D = detail.frame
	# High ventilation band. The gate carries the plant name.
	_face_front(shell, detail, lights, -1.15, 13.5, 12.6, 9.72, 10.78, 12, s2y1, s3y1)
	shell.frame = ss * Transform3D(Basis(), Vector3(0.0, 0.0, -1.15))
	detail.frame = sd * Transform3D(Basis(), Vector3(0.0, 0.0, -1.15))
	for bay in 12:
		var x := (bay-5.5)*2.1
		shell.panel(x, 11.25, .022, 1.79, .53, C_TRIM_INK)
		for slat in 4:
			detail.box(Vector3(x, 11.05+slat*.13, .068), Vector3(1.79, .056, .12), C_WALL)
	shell.frame = ss
	detail.frame = sd
	# Ribbon windows along both sides and the rear of each added storey.
	_ribbon(shell, detail, lights, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(15.1, 0.0, -0.42)), 0.9, 28.9, 6.9, 8.4, 9)
	_ribbon(shell, detail, lights, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-15.1, 0.0, -30.0)), 0.9, 28.9, 6.9, 8.4, 9)
	_ribbon(shell, detail, lights, Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, -30.0)), -14.0, 14.0, 6.9, 8.4, 9)
	_ribbon(shell, detail, lights, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(13.5, 0.0, -1.15)), 0.9, 26.5, 9.95, 11.3, 8)
	_ribbon(shell, detail, lights, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-13.5, 0.0, -28.6)), 0.9, 26.5, 9.95, 11.3, 8)
	_ribbon(shell, detail, lights, Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, -28.6)), -12.4, 12.4, 9.95, 11.3, 8)


# Three orbits of steel tube, woven over and under each other round an enamelled nucleus. Pins hold them off the middle
# mullion, whose face is at `at`.
func _atom_sign(b: RefCounted, at: Vector3, r: float) -> void:
	var s := _solids(MADE)
	var middle := at + Vector3.BACK * .165
	var tube := r * .042
	var orbit := func(k: int, turn: float) -> Vector3:
		var flat := Vector2(cos(turn), .38 * sin(turn)) * r
		# Each crosses the next one in front of it, and the last crosses the first.
		return middle + Vector3(0, 0, r * .052 * sin(4 * flat.angle())) + Vector3(flat.x, flat.y, 0).rotated(Vector3.BACK, PI * k / 3)
	for k in 3:
		var rings: Array[PackedVector3Array] = []
		var tints := PackedColorArray()
		for i in 81:
			var turn := TAU * i / 80
			var p: Vector3 = orbit.call(k, turn)
			var along: Vector3 = (orbit.call(k, turn + .02) - orbit.call(k, turn - .02)).normalized()
			var side := (Vector3.BACK - along * along.z).normalized()
			var ring := PackedVector3Array()
			for j in 8:
				ring.push_back(p + side.rotated(along, TAU * j / 8) * tube)
			rings.push_back(ring)
			tints.push_back(C_ATOM)
		s.skin(rings, tints)
		s.ball(orbit.call(k, .8 + 2.1 * k), Vector3.ONE * r * .078, C_ORANGE, 18, 9)
	s.ball(middle, Vector3.ONE * r * .175, C_ORANGE, 28, 14)
	for y: float in [-.635 * r, 0, .635 * r]:
		s.turn(at + Vector3.UP * y, Vector3.BACK, [C_DARK, Vector2(.052, -.004), Vector2(.052, .010), Vector2(.042, .018), Vector2(.020, .020),
				Vector2(.020, .11)], 14)
	s.stamp(b)


func _face_front(shell: RefCounted, detail: RefCounted, lights: Node, zf: float, hw: float, gw: float, gy0: float, gy1: float, bays: int, by0: float, by1: float) -> void:
	# One upper-storey street face: base and head bands, corner piers, grid.
	var ss: Transform3D = shell.frame
	var sd: Transform3D = detail.frame
	var t: Transform3D = Transform3D(Basis(), Vector3(0.0, 0.0, zf))
	shell.frame = ss * t
	detail.frame = sd * t
	# The light bands end at the piers. Farther out their ends would show through at the corners.
	_slab(shell, Vector3(-gw, by0, -0.04), Vector3(gw, by0 + 0.55, 0.07), C_TRIM)
	_slab(shell, Vector3(-gw, by1 - 0.33, -0.04), Vector3(gw, by1, 0.07), C_TRIM)
	_slab(detail, Vector3(-gw, by1 - 0.39, -0.04), Vector3(gw, by1 - 0.33, 0.074), C_TRIM_INK)
	_slab(shell, Vector3(-hw, by0, -0.04), Vector3(-gw, by1, 0.078), C_WALL2)
	_slab(shell, Vector3(gw, by0, -0.04), Vector3(hw, by1, 0.078), C_WALL2)
	shell.pierced(0, (by0 + by1) * .5, 0, 2 * hw, by1 - by0, C_WALL2,
			[Rect2(-gw, gy0, 2 * gw, gy1 - gy0)])
	_grid(shell, detail, lights, -gw, gw, gy0, gy1, bays, PackedFloat32Array())
	shell.frame = ss
	detail.frame = sd


func _ribbon(shell: RefCounted, detail: RefCounted, lights: Node, t: Transform3D, a0: float, a1: float, y0: float, y1: float, bays: int) -> void:
	var ss: Transform3D = shell.frame
	var sd: Transform3D = detail.frame
	shell.frame = ss * t
	detail.frame = sd * t
	_slab(detail, Vector3(a0 - 0.3, y0 - 0.42, 0.0), Vector3(a1 + 0.3, y0 - 0.14, 0.05), C_TRIM)
	var third := y0 > 9
	var bottom := 9.30 if third else 5.812
	var top := 12.0 if third else 9.15
	var extent := (13.5 if third else 15.1) if a0 < 0 else (13.725 if third else 14.79)
	var cx := 0.0 if a0 < 0 else extent
	shell.pierced(cx, (top + bottom) * .5, 0, 2 * extent, top - bottom, C_WALL2,
			[Rect2(a0, y0, a1 - a0, y1 - y0)])
	_grid(shell, detail, lights, a0, a1, y0, y1, bays, PackedFloat32Array())
	shell.frame = ss
	detail.frame = sd


# ------------------------------------------------------------------- rooftop

func _rooftop(shell: RefCounted, detail: RefCounted) -> void:
	# Equipment stands well back from the parapets but shows over them from
	# the street, which sells the "big works" silhouette.
	_slab(shell, Vector3(-3.6, 12.15, -6.0), Vector3(-0.8, 13.7, -3.2), C_WALL2)
	_slab(detail, Vector3(-3.7, 13.7, -6.1), Vector3(-0.7, 13.85, -3.1), C_TRIM)
	# The door to the stairs, in a frame, with a grille and a lever.
	_slab(detail, Vector3(-2.625, 12.15, -3.2), Vector3(-1.775, 13.55, -3.165), C_DARK)
	for s: float in [-1.0, 1.0]:
		_slab(detail, Vector3(-2.2 + s * .46 - .045, 12.15, -3.2), Vector3(-2.2 + s * .46 + .045, 13.55, -3.13), C_TRIM)
	_slab(detail, Vector3(-2.72, 13.52, -3.2), Vector3(-1.68, 13.61, -3.12), C_TRIM)
	for i in 5:
		_slab(detail, Vector3(-2.44, 12.96 + i * .075, -3.165), Vector3(-1.96, 13.00 + i * .075, -3.145), C_SAGE)
	_slab(detail, Vector3(-1.96, 12.76, -3.165), Vector3(-1.83, 12.80, -3.115), C_GALV)
	# Two coolers: louvres in front, fans on top.
	_cooler(shell, detail, Vector3(3.55, 12.15, -4.25), Vector3(2.7, 1.15, 1.9), 2)
	_cooler(shell, detail, Vector3(6.7, 12.15, -4.25), Vector3(1.8, .85, 1.5), 1)
	# The duct between them and the stairs, in three lengths with flanges.
	_slab(detail, Vector3(-0.8, 12.45, -4.6), Vector3(2.2, 12.95, -4.0), C_GALV)
	for x: float in [-.74, .23, 1.20, 2.14]:
		_slab(detail, Vector3(x - .03, 12.41, -4.64), Vector3(x + .03, 12.99, -3.96), C_GALV)
	for x: float in [-.25, 1.65]:
		_slab(detail, Vector3(x - .04, 12.15, -4.56), Vector3(x + .04, 12.45, -4.04), C_DARK)
	var stack := _solids(MADE)
	stack.turn(Vector3.ZERO, Vector3.UP, [C_GALV, Vector2(.35, 0), Vector2(.35, .045), Vector2(.335, .06), Vector2(.262, .07), Vector2(.250, .10),
			Vector2(.250, 1.40), C_ORANGE, Vector2(.262, 1.405), Vector2(.262, 1.645), Vector2(.250, 1.65), C_GALV, Vector2(.250, 2.03),
			C_DARK, Vector2(.300, 2.05), Vector2(.322, 2.07), Vector2(.330, 2.10), Vector2(.322, 2.135), Vector2(.300, 2.16), Vector2(.262, 2.17),
			Vector2(.232, 2.155), Vector2(.222, 2.12), Vector2(.222, 1.95), Vector2(0, 1.95)], 28)
	for x: float in [9.4, 10.3]:
		stack.stamp(shell, Transform3D(Basis.IDENTITY, Vector3(x, 12.15, -4.2)))


# A cooling unit. `at` is the middle of its foot.
func _cooler(shell: RefCounted, detail: RefCounted, at: Vector3, size: Vector3, fans: int) -> void:
	var half := size * .5
	_slab(shell, at + Vector3(-half.x, .08, -half.z), at + Vector3(half.x, size.y, half.z), C_SAGE)
	_slab(detail, at + Vector3(-half.x - .05, size.y - .05, -half.z - .05), at + Vector3(half.x + .05, size.y + .02, half.z + .05), C_SAGE)
	for s: float in [-1.0, 1.0]:
		_slab(detail, at + Vector3(s * (half.x - .25) - .12, 0, -half.z), at + Vector3(s * (half.x - .25) + .12, .10, half.z), C_DARK)
	var top := size.y - .15
	detail.panel(at.x, at.y + (.17 + top) * .5, at.z + half.z + .004, size.x - .3, top - .17, C_DARK)
	var slats := floori((top - .17) / .095)
	for i in slats:
		detail.box(at + Vector3(0, .17 + (i + .5) * (top - .17) / slats, half.z + .022), Vector3(size.x - .3, .05, .04), C_SAGE)
	for s: float in [-1.0, 1.0]:
		_slab(detail, at + Vector3(s * (half.x - .13) - .035, .12, half.z), at + Vector3(s * (half.x - .13) + .035, top + .05, half.z + .055), C_SAGE)
	var fan := _solids(MADE)
	fan.turn(Vector3.ZERO, Vector3.UP, [C_SAGE, Vector2(.56, -.02), Vector2(.56, .10), Vector2(.545, .125), Vector2(.515, .135), Vector2(.49, .125),
			C_DARK, Vector2(.48, .11), Vector2(.48, .01), Vector2(0, .01)], 32)
	fan.turn(Vector3.UP * .01, Vector3.UP, [C_GALV, Vector2(.09, 0), Vector2(.09, .08), Vector2(.07, .10), Vector2(0, .105)], 14)
	for i in 5:
		fan.frame = Transform3D(Basis(Vector3.UP, TAU * i / 5) * Basis(Vector3.RIGHT, .42), Vector3.UP * .055)
		fan.box(Vector3(.27, 0, 0), Vector3(.38, .012, .15), C_GALV)
	fan.frame = Transform3D.IDENTITY
	for reach: float in [.20, .34]:
		fan.hoop(Vector3.UP * .132, Vector3.UP, reach, .009, C_DARK, 24, 4)
	for i in 2:
		var way := Vector3.RIGHT.rotated(Vector3.UP, PI * (.25 + .5 * i)) * .50
		fan.strut(Vector3.UP * .124 - way, Vector3.UP * .124 + way, .010, C_DARK, 5)
	for i in fans:
		fan.stamp(detail, Transform3D(Basis.IDENTITY, at + Vector3((i - (fans - 1) * .5) * 1.28, size.y + .02, 0)))


# ------------------------------------------------------------------- helpers

func _slab(b: RefCounted, lo: Vector3, hi: Vector3, tint: Color) -> void:
	b.box((lo + hi) * 0.5, hi - lo, tint)


static func _solids(made: Dictionary) -> Solids:
	var s := Solids.new()
	s.made = made
	return s


# A part with round corners, built up in layers. A layer is how far the edge has moved in and how high it lies. INF
# closes the end, and a Color paints what follows. The part stands on the floor, or with `facing` it looks at the
# street. `corners` are the radii behind and in front, or with `facing` those below and above.
func _form(s: Solids, at: Vector3, size: Vector2, corners: Vector2, layers: Array, facing := false, steps := 4) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	for item: Variant in layers:
		if item is Color:
			tint = item
			continue
		var ring := PackedVector3Array()
		for q in _rim(size, corners, item.x, facing, steps):
			ring.push_back(at + (Vector3(q.x, q.y, item.y) if facing else Vector3(q.x, item.y, -q.y)))
		rings.push_back(ring)
		tints.push_back(tint)
	s.skin(rings, tints)


static func _rim(size: Vector2, corners: Vector2, inset: float, facing: bool, steps: int) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for i in 4:
		var r := corners.y if (i in [1, 2]) == facing else corners.x
		r = maxf(r - inset, r * .4)
		var hub := (size * .5 - Vector2.ONE * (inset + r)) * Vector2(1 if i < 2 else -1, 1 if i in [1, 2] else -1)
		for j in steps + 1:
			outline.push_back(Vector2.ZERO if inset == INF else hub + Vector2.from_angle(PI * .5 * (i - 1 + float(j) / steps)) * r)
	return outline


# A round bolt head on its washer, looking along z.
func _bolt(r: float, tint: Color, sides := 12) -> Solids:
	var s := _solids(MADE_GATE)
	s.turn(Vector3.ZERO, Vector3.BACK, [tint, Vector2(r * 1.45, 0), Vector2(r * 1.4, r * .22), Vector2(r, r * .28), Vector2(r * .86, r * .74),
			Vector2(r * .46, r * .98), Vector2(0, r * 1.04)], sides)
	return s


# Letters cut out of sheet, as triangles round the middle of the line. Their backs lie against the wall and are left out.
static func _cut(words: String, width: float, height: float, depth: float) -> PackedVector3Array:
	var text := TextMesh.new()
	text.font = ThemeDB.fallback_font
	text.font_size = 64
	text.curve_step = 3.0
	text.depth = 1
	text.text = words
	var bounds := text.get_aabb()
	var fit := minf(width / bounds.size.x, height / bounds.size.y)
	var scale := Vector3(fit, fit, depth)
	var middle := bounds.get_center() - Vector3.BACK * .5
	var points := text.get_faces()
	var out := PackedVector3Array()
	for i in range(0, points.size(), 3):
		if points[i].z + points[i+1].z + points[i+2].z > -1.4:
			for j: int in [i, i+2, i+1]:      # the font's faces run the other way round
				out.push_back((points[j] - middle) * scale)
	return out


func _raised(b: Solids, words: String, at: Vector3, width: float, height: float, depth: float, tint: Color) -> void:
	var points := _cut(words, width, height, depth)
	for i in range(0, points.size(), 3):
		b.face(at + points[i], at + points[i+1], at + points[i+2], tint)


func _grid(shell: RefCounted, detail: RefCounted, lights: Node, x0: float, x1: float, y0: float, y1: float, bays: int, mids: PackedFloat32Array) -> void:
	const POST := .14
	var bw: float = (x1 - x0) / float(bays)
	_slab(detail, Vector3(x0 - 0.055, y0 - 0.126, -0.045), Vector3(x1 + 0.055, y0 + .008, 0.088), C_MULL)
	_slab(detail, Vector3(x0 - 0.055, y1 - .008, -0.045), Vector3(x1 + 0.055, y1 + 0.126, 0.088), C_MULL)
	for m: float in mids:
		_slab(detail, Vector3(x0, m - 0.07, -0.045), Vector3(x1, m + 0.07, 0.088), C_MULL)
	for i: int in range(bays + 1):
		var vx: float = x0 + bw * float(i)
		_slab(detail, Vector3(vx - POST * .5, y0 - 0.14, -0.06), Vector3(vx + POST * .5, y1 + 0.14, 0.11), C_MULL)
	var y := (y0 + y1) * .5
	if y0 < 5.8:
		lights.clear(shell.frame, (x0 + x1) * .5, y, x1 - x0, y1 - y0, -.035)
	else:
		for i in bays:
			var cx := x0 + bw * (i + .5)
			lights.recess(shell.frame, cx, y, bw, y1 - y0, .012, .71, false, false, .21, POST)
