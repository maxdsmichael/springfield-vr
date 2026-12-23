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
const TUBE := Color("112737")
const MASK := Color("14182a")
# What each colour is painted on (docs/materials.md). The lit panes and screens are batches of their own.
const MADE := {INK: "painted_metal", RIM: "painted_metal", GRAY: "painted_metal", CREAM: "painted_metal", PALE: "painted_metal",
		ROSE: "plastic", PLUM: "painted_metal", LENS: "glass", TUBE: "glass", MASK: "dull_plastic"}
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
	for node in get_tree().get_nodes_in_group(PushButton.GROUP):
		if node is PushButton and node.part:
			var i := BUTTONS.find(node.part.name)
			if i >= 0:
				node.pressed.connect(_press.bind(i))
	_case.made = MADE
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
	for line: String in LINES:
		voices[line] = ShowVoice.on(self, "plant/console-" + line, SPEAKER)
		app.house.tidying.connect(voices[line].tidy)
	app.grid.power_changed.connect(_power)
	_power(_district, app.grid.has_power(app.index.plant))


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
	b.lettering("MATCH THIS" if reference else "YOUR DIALS", Vector3(x,1.866,-27.031),1.09,.072,CREAM)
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
	b.lettering("LUNCH",Vector3(0,.058,0),.22,.052,INK)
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


# A slanted bank leans out of each wing over the counter, facing the seated operator: cream and pale teal bays in dark
# bezels, each with a lit scale and six lamps. In the bank's own frame x runs to the operator's right, y up the slope
# and z towards him, so that both wings share one drawing.
func _bank(s: int) -> void:
	var b := _case
	var foot := 8.0+s*3.905
	var ends := PackedVector3Array([Vector3(foot,1.05,-23.55),Vector3(foot,1.05,-26.9)])
	if s > 0:
		ends.reverse()
	# The skin stands a centimetre off the old slope: the room's small wing lights end below it.
	Works.run(b, ends, Vector3(-s,0,0), [Vector2(-.02,.65), Vector2(.234,.65), Vector2(.2475,.6465), Vector2(.255,.638), Vector2(.2555,.6275), Vector2(.0093,-.0036),
			Vector2(.002,-.014), Vector2(-.02,-.014)], GRAY, .008)
	var right := Vector3(0,0,s)
	var slope := Vector3(-s*.245,.63,0).normalized()
	b.frame = Transform3D(Basis(right,slope,right.cross(slope)),Vector3(foot,1.05,-25.225))
	_night.frame = b.frame
	for i in 3:
		var x := s*(1.1167-i*1.1167)
		Works.mould(b, Vector3(x,.338,.01), Vector2(.917,.541), .055, [INK, Vector2(0,0), Vector2(0,.009), Vector2(-.005,.0165), Vector2(-.014,.02), Vector2(-.024,.0185),
				Vector2(-.034,.0115), Vector2(-.04,.003), CREAM if i == 1 else PALE, Vector2(-9,.003)], 7)
		for side: int in [-1,1]:
			for y: float in [.137,.539]:
				Works.head(b, Vector3(x+side*.391,y,.013), Vector3.BACK, .0085, GRAY, 10)
		# The scale: a dark pane that the light covers while there is power.
		Works.mould(b, Vector3(x,.4732,.013), Vector2(.676,.164), .034, [INK, Vector2(0,0), Vector2(0,.0085), Vector2(-.004,.014), Vector2(-.012,.0165), Vector2(-.02,.015),
				Vector2(-.0265,.0095), LENS, Vector2(-9,.0095)], 5)
		_lens(_night, Vector3(x,.4732,.028), Vector2(.62,.1082), .012, PALE if i == 1 else CREAM)
		for n in 21:
			_night.panel(x+(n-10)*.0275, .489 if n%5 == 0 else .4945, .0285, .0042, .036 if n%5 == 0 else .025, INK)
		_night.panel(x+(i-1)*.12+.05, .4732, .029, .007, .084, ROSE)
		for row in 2:
			for k in 3:
				var spot := Vector3(x+s*(k-1)*.26,(.25+row*.2)*.676,.013)
				Works.mould(b, spot, Vector2(.088,.085), .022, [INK, Vector2(0,0), Vector2(0,.0095), Vector2(-.004,.0145), Vector2(-.0115,.012),
						LENS, Vector2(-9,.0132)])
				_lens(_night, spot+Vector3.BACK*.015, Vector2(.064,.0608), .012, [GOLD,MINT,ROSE,MINT,GOLD,ROSE][(i+row*3+k)%6])
	b.frame = Transform3D.IDENTITY
	_night.frame = Transform3D.IDENTITY
	_corner(s)


# One bent cover carries the bank round the inside corner onto the north upstand, over a dark skirt.
func _corner(s: int) -> void:
	var foot := 8.0+s*3.905
	# Each stop is (height, how far the sheet lies back from its front). Two pressed ribs keep it stiff.
	var stops: Array[Vector2] = [Vector2(1.045,.014),Vector2(1.049,.003),Vector2(1.058,0),Vector2(1.176,0),Vector2(1.179,-.002),Vector2(1.184,-.0075),
			Vector2(1.191,-.0075),Vector2(1.196,-.002),Vector2(1.199,0),Vector2(1.531,0),Vector2(1.534,-.002),Vector2(1.539,-.0075),Vector2(1.546,-.0075),
			Vector2(1.551,-.002),Vector2(1.554,0),Vector2(1.657,0),Vector2(1.6725,.0045),Vector2(1.68,.0165),Vector2(1.681,9)]
	var bend := func(u: float, height: float, back: float, lean: float) -> Vector3:
		var k := u if s < 0 else 1-u
		var from := Vector3(foot-s*(lean+.0093-back),height,-26.9)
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
		return bend.call(u,stop.x,back,(stop.x-1.05)*.389)
	var skirt := func(u: float, v: float) -> Vector3:
		return bend.call(u,lerpf(.775,1.05,v),.007,0)
	Works.cloth(_case, 20, stops.size()-1, cover, CREAM)
	Works.cloth(_case, 20, 1, skirt, RIM)
	for u: float in [.05,.95]:
		for height: float in [1.108,1.612]:
			var lean := (height-1.05)*.389
			var at: Vector3 = bend.call(u,height,0,lean)
			var across: Vector3 = bend.call(u+.01,height,0,lean)-at
			var up: Vector3 = bend.call(u,height+.01,0,lean+.00389)-at
			Works.head(_case, at, across.cross(up), .0095, GRAY, 12)


func _hanging_screen() -> void:
	# The big angled duty monitor hangs over the bay on two ceiling straps,
	# tipped down toward the stool. Its glow sleeps with the district power.
	var b := _case
	var tilt := Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3(8.0, 3.6, -26.3))
	b.frame = tilt
	Works.mould(b, Vector3.ZERO, Vector2(2.14,1.32), .09, [INK, Vector2(-9,-.2), Vector3(-.33,-.2,.09), Vector3(-.305,-.193,.1), Vector3(-.288,-.175,.11),
			Vector3(-.215,-.105,.14), Vector3(-.18,-.09,.15), Vector2(-.03,-.085), Vector2(-.01,-.079), Vector2(0,-.065), Vector2(0,.06), Vector2(-.006,.078), Vector2(-.02,.09),
			Vector2(-.038,.094), RIM, Vector2(-.045,.094), Vector2(-.051,.101), Vector2(-.062,.1045), Vector2(-.074,.101), Vector2(-.087,.088), Vector2(-.095,.072)], 6)
	_glass(Vector3(0,0,.071), Vector2(1.96,1.14), .034, 12, TUBE)
	# A matt mask keeps the glare of the lamps off the edge of the picture.
	Works.mould(b, Vector3(0,.02,0), Vector2(1.8,.94), .05, [MASK, Vector2(.11,.066), Vector2(.004,.1052), Vector2(-.002,.1065), Vector2(-.006,.07)], 5)
	for side: int in [-1,1]:
		Works.lay(b, Vector3(side*.8,.655,-.012), Vector2(.23,.13), .02, [RIM, Vector2(0,0), Vector2(0,.017), Vector2(-.004,.024), Vector2(-.012,.027), Vector2(-9,.027)])
		for bolt: int in [-1,1]:
			Works.head(b, Vector3(side*.8+bolt*.08,.68,-.012), Vector3.UP, .016, GRAY, 12)
	_night.frame = tilt
	_lens(_night, Vector3(0, 0.02, 0.108), Vector2(1.8, 0.94), 0.05, Color("163550"), 0.08)
	for i in 4:
		_night.panel(-0.54 + i * 0.36, 0.02, 0.114, 0.016, 0.94, PALE)
	for i in 3:
		_night.panel(0, -0.28 + i * 0.3, 0.114, 1.8, 0.016, PALE)
	for n in 24:
		_night.panel(-0.69 + n * 0.06, -0.13, 0.12, 0.034,
				0.05 + 0.17 * pow(maxf(0.0, sin(n * 0.7)), 2.0), GOLD)
	_case.frame = Transform3D.IDENTITY
	_night.frame = Transform3D.IDENTITY
	b.edge = .012
	for x: float in [7.2, 8.8]:
		b.box(Vector3(x, 4.98, -25.93), Vector3(0.075, 1.74, 0.075), INK)
		b.frame = Transform3D(Basis(Vector3.RIGHT, PI/2), Vector3(x, 5.83, -25.93))
		Works.mould(b, Vector3.ZERO, Vector2(.21,.21), .03, [RIM, Vector2(0,0), Vector2(0,.055), Vector2(-.006,.069), Vector2(-.02,.077), Vector2(-.04,.08), Vector2(-9,.08)])
		for corner in 4:
			Works.head(b, Vector3(.072*(1 if corner%2 else -1),.072*(1 if corner > 1 else -1),.076), Vector3.BACK, .013, GRAY, 10)
		b.frame = Transform3D.IDENTITY
	b.edge = 0.0
	# Its cable climbs the east strap.
	b.pipe(Solids.flow([Vector3(8.42,3.9,-26.36),Vector3(8.56,4.3,-26.2),Vector3(8.72,4.62,-25.99),Vector3(8.745,5.05,-25.95),Vector3(8.745,5.79,-25.95)], 5),
			.013, .013, INK, 10)
