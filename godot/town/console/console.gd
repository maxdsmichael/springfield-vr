# A three-column lunch puzzle, independent of the town's actual power grid.
# Only the existing hand controls and the block's breaker can change the lights.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const ShowVoice := preload("res://lib/show_voice.gd")
const DIALS := [&"moving core dial", &"moving coolant dial", &"moving flow knob"]
const BUTTONS := [&"moving start button", &"moving vent button", &"moving scram button", &"moving klaxon lever"]
const ROUNDS := [Vector3i(1,2,1), Vector3i(2,1,0), Vector3i(1,0,2), Vector3i(0,1,1)]
const LINES := ["start", "wrong", "vent", "hint", "win"]
const SPEAKER := Vector3(10.51, 2.45, -26.98)   # the slots beside the screen that says how it went
const INK := Color("221c37")
const RIM := Color("474064")
const GRAY := Color("a899bd")
const CREAM := Color("ffecba")
const MINT := Color("65ffab")
const ROSE := Color("ff8099")
const GOLD := Color("ffe35a")
const PALE := Color("a9d7d2")
const PLUM := Color("705795")
const LENS := Color("292941")
const LILAC := Color("dba5d7")
const OLIVE := Color("548347")
const RED := Color("dc2542")
const TUBE := Color("112737")
const MASK := Color("14182a")
# What each colour is painted on (docs/materials.md). The lit panes and screens are batches of their own.
const MADE := {INK: "painted_metal", RIM: "painted_metal", GRAY: "painted_metal", CREAM: "painted_metal", PALE: "painted_metal",
		ROSE: "plastic", LILAC: "painted_metal", OLIVE: "plastic", RED: "plastic", GOLD: "plastic", PLUM: "painted_metal", LENS: "glass", TUBE: "glass", MASK: "dull_plastic"}
const MADE_NOTE := {GOLD: "paper", CREAM: "paper"}
const Solids := preload("res://town/exteriors/solids.gd")
const Works := preload("res://town/works/works.gd")    # its mouldings, lids, sheets and screw heads

var picks := Vector3i.ZERO
var round_number := 0
var won := false
var powered := true
var voices := {}   # each of LINES -> its clips from the owner's own episodes. Without them it only beeps
var _district: String
var _dials: Array[Knob] = []
var _lamps: Array[MeshInstance3D] = []
var _screens: Array[MeshInstance3D] = []
var _paint := StandardMaterial3D.new()
var _glow := StandardMaterial3D.new()
var _stops := StaticBody3D.new()
var _case := Solids.new()
var _night := Solids.new()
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
				_selector(node.part, i)
	for node in get_tree().get_nodes_in_group(PushButton.GROUP):
		if node is PushButton and node.part:
			var i := BUTTONS.find(node.part.name)
			if i >= 0:
				node.pressed.connect(_press.bind(i))
	_stops.name = "Console hardware"
	_stops.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	_stops.collision_mask = 0
	add_child(_stops)
	_case.made = MADE
	_cabinet()
	_desktop()
	_rack(6.04, false)
	_rack(9.96, true)
	_bank(-1)
	_bank(1)
	_hanging_screen()
	_case.bake(self, "Panel trim", _paint, 38)
	_case = null
	_overhead = _lit(_night, "Console glow")
	_night = null
	for line: String in LINES:
		voices[line] = ShowVoice.on(self, "plant/console-" + line, SPEAKER)
		app.house.tidying.connect(voices[line].tidy)
	app.grid.power_changed.connect(_power)
	_power(_district, app.grid.has_power(app.index.plant))


# A small scalloped cap in the middle of the large coloured index disc.
# It is a child of the live Knob so the player's wrist, the detents and
# a reset all move the same piece, including when the power is out.
func _selector(part: Node3D, column: int) -> void:
	var b := Solids.new()
	b.made = MADE
	var at := Vector3(0, 0, .03)
	b.turn(at, Vector3.BACK, [INK, Vector2(.042, 0), Vector2(.041, .004),
			GRAY, Vector2(.039, .006), Vector2(.024, .006), INK, Vector2(.019, .008),
			Vector2(.018, .029), GRAY, Vector2(.019, .031), Vector2(.017, .033),
			INK, Vector2(.0145, .034), Vector2(0, .034)], 24)
	for i in 14:
		var p := at + Vector3.UP.rotated(Vector3.BACK, TAU * i / 14) * .0177
		b.strut(p + Vector3.BACK * .007, p + Vector3.BACK * .030, .0018, RIM, 5)
	b.panel(0, .0075, .065, .0047, .014, GOLD if column == 2 else CREAM)
	b.bake(part, "Finger grip", _paint, 9., false)
	# The house prepares the other grips before the town adds these caps.
	# Warm the same triangles GripDrawn uses, so the first pinch is cheap.
	var cap := part.get_child(-1) as MeshInstance3D
	cap.mesh.generate_triangle_mesh()


func _power(block: String, on: bool) -> void:
	if block == _district:
		powered = on
		_show(2 if won else 0)
		for voice: ShowVoice in voices.values():
			voice.powered = on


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
	var line := ""
	match button:
		0:
			won = picks == ROUNDS[round_number]
			mode = 2 if won else 1
			sound = "toaster_ding" if won else "alarm_clock_click"
			# The first START is a beginning, whatever the dials say. After that it is a try.
			var first: bool = voices.start.has_clips() and voices.start.number == 0
			line = "win" if won else "start" if first else "wrong"
		1:
			round_number = (round_number + 1) % ROUNDS.size()
			won = false
			line = "vent"
		2:
			picks = Vector3i.ZERO
			for dial in _dials:
				if dial:
					dial.turn_to(0.0)
			won = false
			voices.start.rewind()
		3:
			mode = 2 if won else 3
			sound = "microwave_ding"
			line = "hint"
	_show(mode)
	Sounds.play(sound, to_global(Vector3(8.78,1.5,-26.92)), -10.0)
	if not (voices.has(line) and voices[line].say()):
		for voice: ShowVoice in voices.values():
			voice.stop()


func _show(mode: int) -> void:
	for i in _lamps.size():
		var row: int = (ROUNDS[round_number] if i >= 3 else picks)[i % 3]
		_lamps[i].position.y = -.28 * row
		_lamps[i].visible = powered
	for i in _screens.size():
		_screens[i].visible = powered and (i == mode or i == 4)
	# The scope's sweep, gain and vertical offset follow the three dials.
	# Transform the trace around the tube centre only on input or power change.
	if _screens.size() > 4:
		var trace := _screens[4]
		trace.scale = Vector3(.91+.08*picks.x,.74+.15*picks.y,1)
		trace.position.y = 2.432+.023*(picks.z-1)
	if _overhead:
		_overhead.visible = powered


func _lit(batch: RefCounted, title: String) -> MeshInstance3D:
	batch.bake(self, title, _glow, 32)
	return get_child(-1) as MeshInstance3D


func _rack(x: float, reference: bool) -> void:
	var b := _case
	# A case with a raised lip. Its words sit on small plates, and nine windows look out of deep bezels.
	Works.mould(b, Vector3(x,1.44,-27.11), Vector2(1.397,1.038), .03, [INK, Vector2(0,0), Vector2(0,.06), Vector2(-.004,.0685), Vector2(-.012,.0735),
			Vector2(-.021,.0725), Vector2(-.027,.066), Vector2(-.029,.058), RIM, Vector2(-9,.058)], 4)
	Works.plate(b, Vector3(x,1.869,-27.052), Vector2(1.19,.08), .02, .02, .004, INK)
	b.lettering("SET POINT" if reference else "ACTUAL", Vector3(x,1.866,-27.031),1.09,.072,CREAM)
	for side: int in [-1,1]:
		Works.head(b, Vector3(x+side*.632,1.869,-27.052), Vector3.BACK, .011, GRAY, 12)
	for i in 3:
		var cx := x + (i - 1) * .45
		Works.plate(b, Vector3(cx,1.001,-27.052), Vector2(.39,.058), .021, .014, .004, INK)
		b.lettering(["CORE", "COOLANT", "FLOW"][i],Vector3(cx,1.003,-27.03),.35,.05,CREAM)
		for row in 3:
			_window(Vector3(cx,1.71-row*.28,-27.052))
		var lit := Solids.new()
		_lens(lit, Vector3(cx,1.71,-27.008), Vector2(.177,.132), .014, GOLD if reference else MINT)
		Works.mould(lit, Vector3(cx,1.747,-27.005), Vector2(.139,.02), .01, [CREAM, Vector2(0,0), Vector2(-9,0)])
		_lamps.append(_lit(lit, "Lunch light"))
	_monitor(x)
	if reference:
		return
	for i in 5:
		var screen := Solids.new()
		var at := Vector3(x-.084 if i == 4 else 9.96-.084,2.432,-26.947)
		if i == 4:
			_trace(screen, Vector3.ZERO, .858, .128, MINT)
		else:
			var tint := [MINT,ROSE,GOLD,MINT][i] as Color
			var title := ["STANDBY","MISMATCH","LUNCH","ALIGN"][i] as String
			var prompt := ["START","CHECK DIALS","VENT FOR NEXT","MATCH ROWS"][i] as String
			screen.lettering(title,at+Vector3.UP*.077,.78,.096,tint)
			screen.panel(at.x,at.y-.013,at.z,.79,.007,tint)
			screen.lettering(prompt,at-Vector3.UP*.095,.67,.058,tint)
		var pane := _lit(screen, "Break display")
		if i == 4:
			pane.position = at
		_screens.append(pane)


func _trace(screen: Solids, at: Vector3, width: float, amplitude: float, tint: Color) -> void:
	for i in 21:
		var x := at.x+width*(i*.05-.5)
		var h := .039 if i%5 == 0 else .018
		for s: int in [-1,1]:
			screen.panel(x,at.y+s*(amplitude+.041),at.z,.006,h,tint)
	var path := PackedVector3Array()
	for i in 81:
		var u := i/80.
		var y := sin(TAU*u*2.5)*.81 + .16*sin(TAU*u*7.5)
		path.append(at+Vector3(width*(u-.5),amplitude*y,0))
	screen.pipe(path,.01,.01,tint,5)


# A dark window in a deep bezel. The lamps move from one to the next, always a finger's breadth behind the lip.
func _window(at: Vector3) -> void:
	Works.mould(_case, at, Vector2(.29,.215), .045, [INK, Vector2(0,0), Vector2(0,.03), Vector2(-.0045,.0395), Vector2(-.013,.0465), Vector2(-.0225,.0475),
			Vector2(-.031,.0425), Vector2(-.0355,.032), Vector2(-.0365,.012)], 6)
	var size := Vector2(.224,.149)
	var glass := at+Vector3.BACK*.0185
	_glass(glass, size, .0205, 8, LENS)
	# One streak of light lies on the glass, pointed at both ends.
	var streak := func(u: float, v: float) -> Vector3:
		var p := Vector2(-.075*cos(u*PI), .047+(v-.5)*.0095*minf(sin(u*PI)*3,1))
		return glass+Vector3(p.x,p.y,_bulge(p,size,.0205)+.0008)
	Works.cloth(_case, 10, 1, streak, GRAY)


# How far the front of a picture tube stands out at one spot.
static func _bulge(p: Vector2, size: Vector2, depth: float) -> float:
	var q := p/size*2
	return depth*(1-q.x*q.x)*(1-q.y*q.y)


# A pane like the front of a picture tube. The bezel covers its square corners.
func _glass(at: Vector3, size: Vector2, depth: float, columns: int, tint: Color) -> void:
	var dome := func(u: float, v: float) -> Vector3:
		var p := Vector2(u-.5,v-.5)*size
		return at+Vector3(p.x,p.y,_bulge(p,size,depth))
	Works.cloth(_case, columns, roundi(columns*size.y/size.x)+1, dome, tint)


# A lit pane, brightest in its middle.
func _lens(b: Solids, at: Vector3, size: Vector2, radius: float, tint: Color, shine := .45) -> void:
	var first := b._points.size()
	Works.mould(b, at, size, radius, [tint, Vector2(0,0), Vector2(-size.y*.08,0), Vector2(-size.y*.2,0), Vector2(-size.y*.34,0), Vector2(-9,0)], 4)
	var local := b.frame.affine_inverse()
	for i in range(first,b._points.size()):
		var p := (local*b._points[i]-at).abs()
		var inside := minf(size.x*.5-p.x,size.y*.5-p.y)/size.y*2
		b._colors[i] = tint.darkened(.1*(1-smoothstep(0,.3,inside))).lightened(shine*smoothstep(0,1,inside))


# A slot out of a press: a rolled lip with the dark behind it.
func _slot(at: Vector3, size: Vector2, lip: Color) -> void:
	Works.mould(_case, at, size, size.y*.5, [lip, Vector2(.005,0), Vector2(.0045,.0025), Vector2(.0015,.0035), Vector2(-.0015,.001),
			INK, Vector2(-.0015,.0008), Vector2(-9,.0008)])


# A tube on a foot: a soft shell in front, a dark body that narrows towards the service aisle, and a screen that bulges.
func _monitor(x: float) -> void:
	var b := _case
	var y := 2.432
	Works.lay(b, Vector3(x,1.998,-27.3), Vector2(.68,.32), .06, [INK, Vector2(0,0), Vector2(0,.018), Vector2(-.006,.027), Vector2(-.018,.031), Vector2(-.06,.036),
			Vector2(-.085,.05), Vector2(-.09,.075)], 4)
	Works.mould(b, Vector3(x,y,0), Vector2(1.43,.731), .07, [INK, Vector2(-9,-27.56), Vector3(-.178,-27.56,.05), Vector3(-.162,-27.555,.058), Vector3(-.148,-27.538,.064),
			Vector3(-.05,-27.37,.08), Vector3(-.022,-27.31,.075), Vector3(-.012,-27.22,.065), Vector2(-.012,-27.075), GRAY, Vector2(-.004,-27.073), Vector2(0,-27.066),
			Vector2(0,-27.036), Vector2(-.006,-27.016), Vector2(-.018,-27.004), Vector2(-.034,-27.001), Vector2(-9,-27.001)], 5)
	Works.mould(b, Vector3(x-.084,y,-27.001), Vector2(1.089,.595), .055, [RIM, Vector2(0,0), Vector2(0,.018), Vector2(-.004,.026), Vector2(-.012,.0305),
			Vector2(-.02,.0295), Vector2(-.03,.019), Vector2(-.0365,.008), Vector2(-.038,.003)], 5)
	_glass(Vector3(x-.084,y,-26.992), Vector2(1.02,.526), .0355, 16, TUBE)
	for i in 7:
		_slot(Vector3(x+.55,2.286+i*.055,-27.001), Vector2(.139,.022), GRAY)
	Works.mould(b, Vector3(x+.55,2.187,-27.001), Vector2(.099,.039), .0194, [RIM, Vector2(.007,0), Vector2(.007,.004), Vector2(.004,.0075), Vector2(0,.007),
			ROSE, Vector2(0,.006), Vector2(-.0015,.0105), Vector2(-.0055,.0145), Vector2(-.012,.017), Vector2(-9,.0178)], 5)
	for side: int in [-1,1]:
		var knob := Vector3(x+.55+side*.038,2.7,-27.001)
		b.turn(knob, Vector3.BACK, [INK, Vector2(.027,0), Vector2(.027,.003), Vector2(.0245,.005), RIM, Vector2(.0225,.005), Vector2(.021,.018),
				Vector2(.0175,.0215), Vector2(0,.0225)], 20)
		Works.stroke(b, knob+Vector3.BACK*.0229, -.5 if side < 0 else .4, .003, .0165, .0035, .0035, CREAM)
	b.frame = Transform3D(Basis(Vector3.UP,PI),Vector3(x,y,-27.56))
	for i in 5:
		_slot(Vector3(0,(i-2)*.05,0), Vector2(.62,.02), RIM)
	b.frame = Transform3D.IDENTITY
	# Its cable drops down the back of the desk and in through a rubber bush.
	b.pipe(Solids.bend([Vector3(x+.36,2.33,-27.55),Vector3(x+.36,2.33,-27.61),Vector3(x+.36,1.98,-27.61),Vector3(x+.36,1.86,-27.53),
			Vector3(x+.36,1.2,-27.53),Vector3(x+.36,1.2,-27.49)], [.028,.12,.12,.028], .2), .011, .011, INK, 10)
	b.turn(Vector3(x+.36,1.2,-27.5), Vector3.FORWARD, [RIM, Vector2(.034,0), Vector2(.034,.004), Vector2(.031,.007), Vector2(.021,.008), Vector2(.0165,.013),
			Vector2(.011,.0135)], 20)


func _cabinet() -> void:
	var b := _case
	for s: int in [-1,1]:
		_grille(8+s*2.864)
	# Rolled rings round everything that turns or gives way. The moving parts themselves are the room's.
	for spot: Vector3 in [Vector3(7.17,1.54,.126),Vector3(7.62,1.54,.126),Vector3(7.24,1.18,.107),Vector3(8.66,1.5,.066),Vector3(8.9,1.5,.066),
			Vector3(9.06,1.7,.087),Vector3(8.77,1.17,.057)]:
		var r := spot.z
		b.turn(Vector3(spot.x,spot.y,-26.982), Vector3.BACK, [INK, Vector2(r+.016,0), Vector2(r+.016,.0095), Vector2(r+.0135,.0145), Vector2(r+.008,.0165),
				Vector2(r+.0025,.0145), Vector2(r,.0095), Vector2(r,0)], 40 if r > .1 else 30)
	_gauge(Vector3(8.2,1.51,-26.982))
	# A taped, off-square reminder in the space between the controls. Its loose corner has begun to curl.
	b.made = MADE_NOTE
	b.frame = Transform3D(Basis(Vector3.BACK,.081),Vector3(7.625,1.184,-26.98))
	var size := Vector2(.315,.286)
	var curl := Vector2(.006,.05)
	Works.sheet(b, size, curl, GOLD)
	var first := b._points.size()
	b.lettering("Homer,",Vector3(0,.058,0),.21,.048,INK)
	b.lettering("Match lights",Vector3(0,-.003,0),.269,.034,INK)
	b.lettering("then START",Vector3(0,-.067,0),.24,.034,INK)
	# The ink follows the paper.
	for i in range(first,b._points.size()):
		var p := b.frame.affine_inverse()*b._points[i]
		b._points[i] = b.frame*Works.on_sheet(Vector2(p.x,p.y), size, curl, .0009)
	# Torn tape: the paper shines through its lower half.
	for half: int in [0,1]:
		var foot := .1155+.0275*half
		var tape := PackedVector2Array([Vector2(0,foot+.01375)])
		for i in 9:
			var up := i%8 if i%8 < 4 else 7-i%8
			tape.push_back(Vector2((.0785+.004*((up+half)%2))*(1 if up == i%8 else -1), foot+.02755/3*up))
		first = b._points.size()
		Works.printed(b, tape, size, curl, .0014, CREAM)
		if half == 0:
			for i in range(first,b._points.size()):
				b._colors[i] = CREAM.lerp(GOLD,.38)
	b.frame = Transform3D.IDENTITY
	b.made = MADE
	for x: float in [6.853,9.145]:
		for y: float in [1.002,1.755]:
			Works.head(b, Vector3(x,y,-26.981), Vector3.BACK, .0145, INK, 16)
			b.frame = Transform3D(Basis(Vector3.BACK,x*9+y*3),Vector3(x,y,-26.9695))
			b.box(Vector3.ZERO, Vector3(.019,.003,.001), GRAY)
			b.frame = Transform3D.IDENTITY
	for i in 4:
		_door(Vector3(7.208+.988*i,.369,-26.602))


# The boiler's dial gets a deep bezel, a printed scale with its danger end, and a cap over the needle's root.
func _gauge(at: Vector3) -> void:
	var b := _case
	b.turn(at, Vector3.BACK, [INK, Vector2(.258,0), Vector2(.258,.046), Vector2(.2555,.056), Vector2(.249,.0625), Vector2(.241,.064), Vector2(.2345,.0605),
			Vector2(.2315,.054), Vector2(.231,.045)], 64)
	var face := at+Vector3.BACK*.0538
	for i in 21:
		var wide := .014 if i%5 == 0 else .006
		Works.stroke(b, face, (i-10)*.228, .15 if i%5 == 0 else .173, .204, wide, wide, INK if i > 3 else ROSE)
	for i in 12:
		var from := Vector3.UP.rotated(Vector3.BACK,-2.31+i*.0675)
		var to := from.rotated(Vector3.BACK,.0675)
		b.face(face+from*.208,face+from*.217,face+to*.217,ROSE,face+to*.208)
	b.turn(at+Vector3.BACK*.052, Vector3.BACK, [RIM, Vector2(.047,0), Vector2(.047,.006), Vector2(.0445,.0115), Vector2(.036,.015), Vector2(.018,.0175),
			Vector2(0,.018)], 32)
	Works.head(b, at+Vector3.BACK*.0695, Vector3.BACK, .0095, GRAY, 14)


# A louvre in a frame. Its blades hang from their upper edges and let the warm air out below.
func _grille(x: float) -> void:
	var b := _case
	Works.mould(b, Vector3(x,1.425,-27.102), Vector2(.152,.772), .018, [INK, Vector2(0,0), Vector2(0,.036), Vector2(-.004,.043), Vector2(-.0095,.0455),
			Vector2(-.015,.0435), Vector2(-.018,.036), Vector2(-.0185,.006), Vector2(-9,.006)])
	b.edge = .004
	for i in 14:
		b.frame = Transform3D(Basis(Vector3.RIGHT,-.75),Vector3(x,1.07+.054*i,-27.077))
		b.box(Vector3.ZERO, Vector3(.117,.042,.007), RIM)
	b.frame = Transform3D.IDENTITY
	b.edge = 0.0


# A steel door in its frame: a rolled border round a sunken field, five pressed louvres, a finger pull, a lock, two hinges.
func _door(at: Vector3) -> void:
	var b := _case
	Works.mould(b, at, Vector2(.95,.605), .018, [RIM, Vector2(0,0), Vector2(0,.02), Vector2(-.005,.0255), Vector2(-.016,.0255), Vector2(-.0195,.021), Vector2(-.02,.008),
			PLUM, Vector2(-.0235,.008), Vector2(-.0235,.028), Vector2(-.0275,.0355), Vector2(-.036,.0385), Vector2(-.066,.0385), Vector2(-.075,.0355),
			Vector2(-.084,.033), Vector2(-9,.033)])
	for j in 5:
		var middle := at+Vector3(0,-.156+j*.048,.033)
		Works.mould(b, middle+Vector3.BACK*.0008, Vector2(.611,.021), .0105, [INK, Vector2(0,0), Vector2(-9,0)])
		Works.run(b, PackedVector3Array([middle-Vector3.RIGHT*.311,middle+Vector3.RIGHT*.311]), Vector3.BACK, [Vector2(0,.0225), Vector2(.0055,.0215),
				Vector2(.0098,.0175), Vector2(.0112,.0115), Vector2(.0092,.0088), Vector2(.004,.0128), Vector2(0,.0138)], PLUM, .004)
	_slot(at+Vector3(0,.2,.033), Vector2(.15,.034), RIM)
	b.turn(at+Vector3(.37,.2,.033), Vector3.BACK, [GRAY, Vector2(.0165,0), Vector2(.0165,.005), Vector2(.0145,.0085), Vector2(.011,.0095), Vector2(0,.0095)], 18)
	b.box(at+Vector3(.37,.2,.0428), Vector3(.003,.013,.001), INK)
	for side: int in [-1,1]:
		var pin := at+Vector3(-.461,side*.19,.0305)
		b.turn(pin-Vector3.UP*.036, Vector3.UP, [RIM, Vector2(0,0), Vector2(.0065,.001), Vector2(.0085,.004), Vector2(.0085,.034), Vector2(.0075,.036), Vector2(.0085,.038),
				Vector2(.0085,.068), Vector2(.0065,.071), Vector2(0,.072)], 12)


# A continuous lavender nosing rounds both inside corners of the desk.
# The extra material at the mitres fills the square gap between the tops.
func _rim() -> void:
	var rail := PackedVector3Array()
	var front := PackedVector3Array()
	var fill := PackedFloat32Array()
	for s: int in [-1,1]:
		if s < 0:
			rail.append(Vector3(5,0,-23.423))
			front.append(Vector3.RIGHT)
			fill.append(.018)
		var hub := Vector3(8+s*2.67,0,-26.17)
		for i in 17:
			var a := (i if s < 0 else 16-i)*PI/32
			var normal := Vector3(-s*cos(a),0,sin(a))
			rail.append(hub-normal*.33)
			front.append(normal)
			fill.append(.018+.33*(cos(a)+sin(a)-1))
		if s > 0:
			rail.append(Vector3(11,0,-23.423))
			front.append(Vector3.LEFT)
			fill.append(.018)
	var profile := [Vector2(-1,.713),Vector2(.019,.713),Vector2(.032,.719),Vector2(.036,.733),
			Vector2(.036,.77),Vector2(.032,.784),Vector2(.017,.796),Vector2(-1,.796)]
	var strip := func(u: float, v: float) -> Vector3:
		var k := roundi(u*(rail.size()-1))
		var p: Vector2 = profile[roundi(v*(profile.size()-1))]
		return rail[k]+Vector3.UP*p.y+front[k]*(p.x if p.x >= 0 else -fill[k])
	Works.cloth(_case,rail.size()-1,profile.size()-1,strip,LILAC)
	for j in [0,rail.size()-1]:
		var left := strip.call(j/float(rail.size()-1),0) as Vector3
		var right := rail[j]+Vector3.UP*.713+front[j]*.034
		var top := Vector3.UP*.079
		if j == 0:
			_case.face(left,right,right+top,LILAC,left+top)
		else:
			_case.face(right,left,left+top,LILAC,right+top)


func _stop(placement: Transform3D, size: Vector3) -> void:
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	hit.shape = box
	hit.transform = placement
	_stops.add_child(hit)


# Under each bend the kickboard stands behind a rolled access panel.
# End the left panel before the two drawer fronts, including their travel.
func _return_panel(s: int) -> void:
	var radius := .505 if s < 0 else .319
	var hub := Vector3(8+s*(3.1-radius),0,-26.6+radius)
	var levels := [Vector2(0,.003),Vector2(0,.054),Vector2(-.016,.056),Vector2(-.021,.066),
			Vector2(-.021,.697),Vector2(-.016,.708),Vector2(0,.716),Vector2(0,.726)]
	var wall := func(u: float,v: float) -> Vector3:
		var a := (u if s < 0 else 1-u)*PI*.5
		var p: Vector2 = levels[roundi(v*(levels.size()-1))]
		return hub-Vector3(-s*cos(a),0,sin(a))*(radius+p.x)+Vector3.UP*p.y
	Works.cloth(_case,14,levels.size()-1,wall,PLUM)
	var stop := Transform3D(Basis(Vector3.UP,-s*PI*.25),wall.call(.5,.5))
	_stop(stop.translated_local(Vector3(0,-.318,-.044)),Vector3(radius*.89,.706,.091))
	# The side cabinets repeat the front's louvres and carry handles.
	_case.frame = Transform3D(Basis(Vector3.UP,-s*PI*.5),Vector3(8+s*3.102,.369,-24.834))
	for x: float in [-.526,.526]:
		_door(Vector3(x,0,0))
	_case.frame = Transform3D.IDENTITY


func _desktop() -> void:
	_rim()
	_return_panel(-1)
	_return_panel(1)
	_shelf(Transform3D(Basis.IDENTITY,Vector3(6.027,.78,-26.576)),1.34,.46,.143)
	for i in 2:
		var at := Vector3(-.484+i*.314,.225,0)
		Works.plate(_case,at,Vector2(.29,.36),.013,.017,.007,INK)
		_meter(at+Vector3.BACK*.013,.127,-.48 if i else .41)
	for i in 6:
		_jewel(Vector3(.12+i%3*.155,.15+float(i/3)*.154,0),.058,RED)
	_shelf(Transform3D(Basis.IDENTITY,Vector3(8.206,.78,-26.59)),.685,.355,.128)
	_fuses(Vector3(0,.121,0),4)
	for i in 5:
		_jewel(Vector3(.122*(i-2),.274,0),.044,RED if i < 3 else GOLD)
	_case.frame = Transform3D.IDENTITY
	_night.frame = Transform3D.IDENTITY
	_phone(Vector3(10.562,.78,-26.769),.232,RED)
	_phone(Vector3(4.58,.78,-24.093),1.242,OLIVE)
	_snack()

# Desk intercoms. The cradle and handset form one fixed part with the
# counter, clear of the lunch pail on the right and the photo on the left.
func _phone(at: Vector3, angle: float, colour: Color) -> void:
	var b := _case
	var base := Transform3D(Basis(Vector3.UP,angle),at)
	b.frame = base
	_stop(base.translated_local(Vector3(0,.078,0)),Vector3(.384,.156,.29))
	_stop(base.translated_local(Vector3(0,.193,-.094)),Vector3(.44,.093,.116))
	Works.lay(b,Vector3.ZERO,Vector2(.393,.312),.042,[MASK,Vector2(-.008,0),Vector2(-.008,.015),colour,Vector2(0,.022),Vector2(0,.055),
			Vector2(-.004,.068),Vector2(-.029,.108),Vector2(-.042,.117),Vector2(-9,.117)])
	for side: int in [-1,1]:
		var seat := Vector3(side*.128,.115,-.09)
		Works.lay(b,seat,Vector2(.072,.096),.011,[colour,Vector2(0,0),Vector2(0,.059),Vector2(-.008,.065),Vector2(-9,.065)])
		var ear := Vector3(side*.176,.118,-.09)
		b.turn(ear,Vector3.UP,[MASK,Vector2(.046,0),Vector2(.05,.008),colour,Vector2(.055,.011),Vector2(.057,.018),Vector2(.047,.045),
				Vector2(.046,.089),Vector2(.042,.105),Vector2(.032,.113),Vector2(0,.115)],20)
	var handle := Solids.flow([Vector3(-.186,.19,-.09),Vector3(-.137,.219,-.09),Vector3(-.089,.228,-.09),Vector3(.089,.228,-.09),
			Vector3(.137,.219,-.09),Vector3(.186,.19,-.09)],3)
	b.pipe(handle,.031,.031,colour,12)
	# The receiver cord drops into a loose, tightly curled loop.
	var cord := PackedVector3Array([Vector3(-.2,.178,-.09)])
	for i in 51:
		var t := i/50.
		var a := t*TAU*10
		cord.append(Vector3(-.233-.084*sin(PI*t)+.009*cos(a),.015+.154*pow(1.-t,3)+.038*t*t*t,
				-.09+.164*t+.009*sin(a)))
	cord.append(Vector3(-.171,.055,.076))
	b.pipe(cord,.0045,.0045,MASK,4)
	b.frame = base*Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(0,.116,.045))
	Works.plate(b,Vector3.ZERO,Vector2(.22,.133),.008,.017,.005,MASK)
	b.edge = .002
	for i in 12:
		var p := Vector3((i%4-1.5)*.047,(1-i/4)*.039,.013)
		b.box(p,Vector3(.042,.034,.01),CREAM if i%4 < 3 else RIM)
	b.edge = 0.0
	b.frame = Transform3D.IDENTITY


# Almost the end of the box. The ring of grease, a few loose sprinkles
# and a coffee stain sit on the counter rather than on the loose mug.
func _snack() -> void:
	var b := _case
	var paper := Color("ffe6c8")
	var box := Color("ec80a3")
	var dough := Color("c27238")
	var icing := Color("ff69a5")
	var base := Transform3D(Basis(Vector3.UP,-.17),Vector3(7.476,.78,-26.72))
	b.frame = base
	_stop(base.translated_local(Vector3(0,.035,0)),Vector3(.448,.07,.266))
	b.made = {paper:"paper",box:"paper",RED:"paper"}
	Works.lay(b,Vector3.ZERO,Vector2(.448,.269),.012,[box,Vector2(0,0),Vector2(0,.053),paper,Vector2(-.005,.053),Vector2(-.005,.008),Vector2(-9,.008)])
	b.frame = base*Transform3D(Basis(Vector3.RIGHT,-.223),Vector3(0,.05,-.132))
	_stop(b.frame.translated_local(Vector3(0,.084,0)),Vector3(.449,.168,.009))
	Works.mould(b,Vector3(0,.084,0),Vector2(.449,.168),.009,[box,Vector2(-9,-.004),Vector2(0,-.004),Vector2(0,.004),paper,Vector2(-.006,.004),Vector2(-9,.004)])
	b.lettering("LARD LAD",Vector3(0,.111,.0057),.32,.041,RED)
	b.lettering("DONUTS",Vector3(0,.057,.0057),.198,.033,RED)
	b.frame = base
	b.made = {}
	for x: float in [-.134,0,.134]:
		b.hoop(Vector3(x,.009,0),Vector3.UP,.046,.006,Color("e7bf96"),18,5)
	# One lopsided, pink-glazed doughnut left. The icing drips unevenly.
	var at := Vector3(.055,.01,.042)
	b.turn(at,Vector3.UP,[dough,Vector2(.022,.019),Vector2(.024,.005),Vector2(.032,0),Vector2(.059,0),Vector2(.073,.009),
			Vector2(.077,.029),Vector2(.069,.051),Vector2(.038,.056),Vector2(.027,.047),Vector2(.022,.019)],28)
	var glaze := func(u: float, v: float) -> Vector3:
		var a := TAU*u
		var t := lerpf(-.5*pow(sin(5*a)+.29*sin(3*a),2),PI,v)
		return at+Vector3.UP*(.034+.03*sin(t))+Vector3(cos(a),0,-sin(a))*(.05+.029*cos(t))
	Works.cloth(b,36,8,glaze,icing)
	for i in 32:
		var u := fmod(i*.618,1.)
		var v := .293+fmod(i*.325,.448)
		var p: Vector3 = glaze.call(u,v)+Vector3.UP*.0008
		var d := Vector3(cos(i*2.),0,-sin(i*2.))*.005
		b.rod(p-d,p+d,.0026,[CREAM,RED,GOLD,PALE,INK][i%5],5)
	for i in 13:
		var p := Vector3(-.11+.063*sin(i*1.65),.012,.072*cos(i*.79))
		b.rod(p,p+Vector3(.009,0,.004*cos(i*5)),.0024,[RED,GOLD,icing][i%3],5)
	b.frame = Transform3D.IDENTITY
	b.hoop(Vector3(8.868,.781,-26.693),Vector3.UP,.054,.003,Color("a47277"),30,5)
	b.made = MADE


# The upper bank rakes back away from the operator. Its lower edge meets
# a second, shallower instrument shelf on top of the existing counter.
func _bank(s: int) -> void:
	var b := _case
	var foot := 8.0+s*3.905
	var ends := PackedVector3Array([Vector3(foot,1.05,-23.55),Vector3(foot,1.05,-26.9)])
	if s > 0:
		ends.reverse()
	Works.run(b, ends, Vector3(-s,0,0), [Vector2(-.02,.656), Vector2(.025,.656), Vector2(.038,.642), Vector2(.041,.63),
			Vector2(.266,0), Vector2(.265,-.013), Vector2(.253,-.021), Vector2(-.02,-.021)], LILAC, .008)
	var right := Vector3(0,0,s)
	var slope := Vector3(s*.225,.63,0).normalized()
	b.frame = Transform3D(Basis(right,slope,right.cross(slope)),Vector3(foot-s*.266,1.05,-25.225))
	_night.frame = b.frame
	_stop(b.frame.translated_local(Vector3(0,.30,-.037)), Vector3(3.33,.62,.104))
	# Different instruments on either side of the stool, following the
	# rhythm of the two big orange needles and the banks of red jewels.
	for i in 3:
		var x := s*(1-i)*1.095
		if i == (0 if s < 0 else 2):
			_meters(Vector3(x,.327,0))
		elif i == 1:
			_lamps_and_fuses(Vector3(x,.328,0), s)
		else:
			_recorder(Vector3(x,.33,0))
	b.frame = Transform3D.IDENTITY
	_night.frame = Transform3D.IDENTITY
	_corner(s)
	# The frame on the west counter and the gooseneck lamp on the east
	# both keep their own flat patches. Leave room to reach the drawers.
	var shelf := Transform3D(Basis(right,Vector3.UP,Vector3(-s,0,0)),Vector3(8+s*3.05,.78,-25.32))
	_shelf(shelf,1.34,.594,.263)
	_recorder(Vector3(.285,.324,0))
	_fuses(Vector3(-.371,.316,.004), 3)
	if s > 0:
		_shelf(shelf.translated_local(Vector3(1.23,0,0)),1.06,.594,.263)
		_meters(Vector3(0,.325,0))
	b.frame = Transform3D.IDENTITY
	_night.frame = Transform3D.IDENTITY


func _meters(at: Vector3) -> void:
	for i in 2:
		var plate := at+Vector3((i-.5)*.46,0,0)
		Works.plate(_case, plate, Vector2(.431,.48),.019,.027,.009,INK)
		_meter(plate+Vector3(0,.025,.019),.175,.64 if i else -.29)
		_slot(plate+Vector3(0,-.184,.019),Vector2(.25,.016),RIM)


# A warm enamel dial with a red sector and a flat needle under its cap.
func _meter(at: Vector3, r: float, angle: float) -> void:
	var b := _case
	b.turn(at,Vector3.BACK,[RIM, Vector2(r,0), Vector2(r,.014), Vector2(r*.93,.023), Vector2(r*.86,.023),
			Vector2(r*.83,.012), CREAM, Vector2(0,.012)],32)
	var pivot := at+Vector3(0,-.25*r,.014)
	for i in 11:
		Works.stroke(b,pivot,(i-5)*.248,.683*r if i%2 else .602*r,.761*r,.045*r,.064*r,INK if i < 8 else RED)
	Works.stroke(b,pivot+Vector3.BACK*.002,angle,-.169*r,.75*r,r*.095,r*.028,RED)
	Works.head(b,pivot+Vector3.BACK*.003,Vector3.BACK,r*.098,INK,12)


func _lamps_and_fuses(at: Vector3, s: int) -> void:
	for i in 10:
		var centre := at+Vector3(s*((i%5-2)*.165),.194-float(i/5)*.154,.002)
		_jewel(centre,.064,RED if i%5 != 4 else ROSE)
	_fuses(at+Vector3(0,-.148,.001), 5)


func _jewel(at: Vector3, r: float, tint: Color) -> void:
	_case.turn(at,Vector3.BACK,[INK,Vector2(r,-.003), Vector2(r,.008),Vector2(.87*r,.013),tint,Vector2(.84*r,.021),
			Vector2(.77*r,.045),Vector2(.55*r,.056),Vector2(0,.058)],12)
	_night.turn(at,Vector3.BACK,[tint.lightened(.15),Vector2(.46*r,.059),Vector2(0,.059)],12)
	Works.head(_case,at+Vector3(-.39*r,.39*r,.056),Vector3.BACK,.139*r,CREAM,8)


func _fuses(at: Vector3, count: int) -> void:
	var b := _case
	var width := count*.154+.046
	Works.plate(b,at,Vector2(width,.185),.013,.019,.007,RIM)
	b.edge = .003
	for i in count:
		var p := at+Vector3((i-(count-1)*.5)*.154,0,.017)
		b.box(p,Vector3(.121,.145,.008),INK)
		for side: int in [-1,1]:
			b.box(p+Vector3(0,side*.029,.011),Vector3(.077,.051,.014),PALE if side < 0 else CREAM)
	b.edge = 0.0


func _recorder(at: Vector3) -> void:
	var b := _case
	Works.plate(b,at,Vector2(.785,.51),.018,.021,.008,RIM)
	for i in 3:
		var spot := at+Vector3(0,.151-.151*i,.018)
		Works.plate(b,spot,Vector2(.705,.126),.009,.011,.004,INK)
		_lens(_night, spot+Vector3.BACK*.011,Vector2(.649,.096),.011,PALE if i == 1 else CREAM)
		for n in 21:
			_night.panel(spot.x+(n-10)*.029,spot.y+.022,spot.z+.013,.004,.037 if n%5 == 0 else .02,INK)
		_night.panel(spot.x+(i-1)*.138+.05,spot.y,spot.z+.014,.009,.081,RED)


# Leave the batches in the raked frame so callers can lay out the gauges
# as if on a vertical panel. The collision shape follows the same tilt.
func _shelf(base: Transform3D, width: float, deep: float, rise: float) -> void:
	var b := _case
	b.frame = base
	Works.run(b,PackedVector3Array([Vector3.LEFT*width*.5,Vector3.RIGHT*width*.5]),Vector3.BACK,
			[Vector2(-deep,rise),Vector2(-deep+.015,rise),Vector2(-.006,.017),Vector2(0,.009),Vector2(0,-.002),Vector2(-deep,-.002)],LILAC,.006)
	var along := Vector3(0,rise-.017,.021-deep)
	b.frame = base*Transform3D(Basis(Vector3.RIGHT,along.normalized(),Vector3.RIGHT.cross(along.normalized())),Vector3(0,.017,-.006))
	_night.frame = b.frame
	_stop(b.frame.translated_local(Vector3(0,along.length()*.5,-.014)), Vector3(width,along.length(),.078))


# One bent cover carries the bank round the inside corner onto the north upstand, over a dark skirt.
func _corner(s: int) -> void:
	var foot := 8.0+s*3.905
	# Each stop is (height, how far the sheet lies back from its front). Two pressed ribs keep it stiff.
	var stops: Array[Vector2] = [Vector2(1.045,.014),Vector2(1.049,.003),Vector2(1.058,0),Vector2(1.176,0),Vector2(1.179,-.002),Vector2(1.184,-.0075),
			Vector2(1.191,-.0075),Vector2(1.196,-.002),Vector2(1.199,0),Vector2(1.531,0),Vector2(1.534,-.002),Vector2(1.539,-.0075),Vector2(1.546,-.0075),
			Vector2(1.551,-.002),Vector2(1.554,0),Vector2(1.657,0),Vector2(1.6725,.0045),Vector2(1.68,.0165),Vector2(1.681,9)]
	var bend := func(u: float, height: float, back: float, lean: float) -> Vector3:
		var k := u if s < 0 else 1-u
		var from := Vector3(foot-s*(.266-lean-back),height,-26.9)
		var to := Vector3(8+s*2.945,height,-27.092-back)
		if back > 1:
			# The lid ends along both walls.
			return Vector3(foot,height,lerpf(-26.9,-27.125,minf(k*2,1))).lerp(Vector3(to.x,height,-27.125),maxf(k*2-1,0))
		var hub := Vector3(from.x,height,to.z)
		return from.lerp(hub,k).lerp(hub.lerp(to,k),k)
	var cover := func(u: float, v: float) -> Vector3:
		var stop := stops[roundi(v*(stops.size()-1))]
		# The ribs run out before they reach the ends.
		var back := stop.y if stop.y >= 0 else stop.y*smoothstep(.08,.14,minf(u,1-u))
		return bend.call(u,stop.x,back,(stop.x-1.05)*(.225/.63))
	var skirt := func(u: float, v: float) -> Vector3:
		return bend.call(u,lerpf(.775,1.05,v),.007,0)
	Works.cloth(_case, 20, stops.size()-1, cover, LILAC)
	Works.cloth(_case, 20, 1, skirt, RIM)
	for u: float in [.05,.95]:
		for height: float in [1.108,1.612]:
			var lean := (height-1.05)*(.225/.63)
			var at: Vector3 = bend.call(u,height,0,lean)
			var across: Vector3 = bend.call(u+.01,height,0,lean)-at
			var up: Vector3 = bend.call(u,height+.01,0,lean+.0035714)-at
			Works.head(_case, at, across.cross(up), .0095, GRAY, 12)


# Two deep, square tubes in a single rack. Their graticules are painted onto
# the phosphor, so they disappear with the traces when the breaker opens.
func _hanging_screen() -> void:
	var b := _case
	var tilt := Transform3D(Basis(Vector3.RIGHT, .51), Vector3(8,3.55,-26.27))
	b.frame = tilt
	_night.frame = tilt
	Works.mould(b, Vector3.ZERO, Vector2(3.24,1.31), .105, [INK, Vector2(-9,-.43), Vector3(-.16,-.43,.09), Vector3(-.13,-.414,.085),
			Vector2(-.01,-.17), Vector2(0,-.12), Vector2(0,.035), Vector2(-.007,.052), RIM, Vector2(-.025,.061), Vector2(-9,.061)], 5)
	for side: int in [-1,1]:
		var cx := side*.775
		var centre := Vector3(cx,0,.06)
		Works.mould(b, centre, Vector2(1.43,1.078), .146, [MASK, Vector2(0,0), Vector2(-.01,.037), Vector2(-.036,.056),
				Vector2(-.059,.056), Vector2(-.075,.043), Vector2(-.086,.009)], 5)
		_glass(centre+Vector3.BACK*.01, Vector2(1.265,.912), .034, 10, TUBE)
		_lens(_night, centre+Vector3.BACK*.049, Vector2(1.267,.916), .074, Color("78bac1"), .21)
		# Strip-light reflections at the upper left of each tube.
		for i in 2:
			var top := Vector3(cx-.50+i*.075,.384,.116)
			_night.face(top,top+Vector3(-.074,-.127,0),top+Vector3(-.047,-.127,0),Color("cceee9"),top+Vector3(.027,0,0))
		if side < 0:
			var centreline := Vector3(cx,0,.12)
			var ink := Color("376775")
			for n in 3:
				var orbit := PackedVector3Array()
				for k in 33:
					var a := TAU*k/32
					var arm := Vector3(.386*cos(a),.128*sin(a),0).rotated(Vector3.BACK,n*PI/3)
					orbit.append(centreline+arm)
				_night.pipe(orbit,.010,.010,ink,5)
				_night.ball(orbit[3+n*5],Vector3.ONE*.037,ink,8,4)
			_night.ball(centreline,Vector3.ONE*.067,ink,12,6)
		else:
			# The unmistakable concave sides of the two towers on the grounds.
			var ink := Color("376775")
			for dx: float in [-.236,.236]:
				var at := Vector3(cx+dx,-.210,.118)
				for s: int in [-1,1]:
					var line := PackedVector3Array()
					for k in 13:
						var f := float(k)/12
						line.append(at+Vector3(s*(.113+.19*pow(f-.68,2)),f*.42,0))
					_night.pipe(line,.011,.011,ink,5)
				_night.panel(at.x,.21,.118,.293,.036,ink)
				_night.panel(at.x,-.21,.118,.416,.026,ink)
			_night.panel(cx,-.269,.118,.965,.011,ink)
		for i in 2:
			Works.head(b, Vector3(1.55*side,.552-i*1.104,.062), Vector3.BACK, .021, GRAY, 10)
		Works.lay(b, Vector3(side*.9,.65,-.106), Vector2(.26,.17), .02, [RIM, Vector2(0,0), Vector2(0,.023), Vector2(-.012,.033), Vector2(-9,.033)])
	for i in 6:
		_slot(Vector3(0,(i-2.5)*.082,.061),Vector2(.083,.016),RIM)
	b.frame = Transform3D.IDENTITY
	_night.frame = Transform3D.IDENTITY
	b.edge = .012
	for x: float in [7.1,8.9]:
		b.box(Vector3(x,4.96,-26.05), Vector3(.094,1.76,.094), INK)
		b.frame = Transform3D(Basis(Vector3.RIGHT, PI/2), Vector3(x,5.83,-26.05))
		Works.mould(b, Vector3.ZERO, Vector2(.21,.21), .03, [RIM, Vector2(0,0), Vector2(0,.055), Vector2(-.006,.069), Vector2(-.02,.077), Vector2(-.04,.08), Vector2(-9,.08)])
		for corner in 4:
			Works.head(b, Vector3(.072*(1 if corner%2 else -1),.072*(1 if corner > 1 else -1),.076), Vector3.BACK, .013, GRAY, 10)
		b.frame = Transform3D.IDENTITY
	b.edge = 0.0
	b.pipe(Solids.flow([Vector3(8.6,3.92,-26.49),Vector3(8.58,4.31,-26.47),Vector3(8.8,4.6,-26.12),Vector3(8.83,5.05,-26.07),
			Vector3(8.83,5.79,-26.07)],5),.018,.018,INK,8)
