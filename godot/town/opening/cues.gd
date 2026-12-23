extends Node3D
## Stage props for the desktop opening. Everything is posed from the edit time,
## so a seek, a skipped frame and a second viewing produce the same result.
const Solids := preload("res://town/exteriors/solids.gd")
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
const HOUSING := Color("694266")
const INK := Color("201832")
const TYRE := Color("291933")
const ROSE := Color("ec3b69")
const STEEL := Color("b8cbe0")
const CABIN := 1 << 17   # what the lamps in the two picture cars shine on (drive.gd)
# What each colour is painted on (docs/materials.md).
const MADE := {ORANGE: "plastic", GOLD: "plastic", DARK: "plastic", WHITE: "plastic", HOUSING: "dull_plastic",
		INK: "dull_plastic"}
const MADE_TEAT := {GOLD: "rubber", ORANGE: "rubber"}
const MADE_BICYCLE := {ROSE: "enamel", STEEL: "chrome", TYRE: "rubber", GOLD: "brass", ORANGE: "plastic", WHITE: "glass"}
const MADE_SADDLE := {TYRE: "leather"}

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
	_checkout(finish)
	_soother(finish)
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


# A round-cornered block, from the back to the front. Each layer is (how far its edge has moved in, height).
static func slab(b: Solids, size: Vector2, radius: float, layers: Array, steps := 4) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	for item: Variant in layers:
		if item is Color:
			tint = item
			continue
		var ring := PackedVector3Array()
		var left: Vector2 = size-Vector2.ONE*item.x*2
		for p in Solids.plate(left,clampf(radius-item.x,0.,left[left.min_axis_index()]*.5),steps):
			ring.push_back(Vector3(p.x,p.y,item.y))
		rings.push_back(ring)
		tints.push_back(tint)
	b.skin(rings,tints)


# A smooth line through a few points of a turned shape.
static func curve(points: Array, steps := 3) -> Array:
	var line := Solids.flow(points.map(func(p: Vector2) -> Vector3: return Vector3(p.x,p.y,0)),steps)
	return Array(line).map(func(p: Vector3) -> Vector2: return Vector2(p.x,p.y))


# A flat sheet of light with a colour of its own at every crossing.
static func sheet(b: Solids, xs: Array, ys: Array, z: float, light: Callable) -> void:
	var first := b._points.size()
	for y: float in ys:
		for x: float in xs:
			b._points.push_back(b.frame*Vector3(x,y,z))
			b._normals.push_back(b.frame.basis.z)
			b._colors.push_back(light.call(Vector2(x,y)))
	var wide := xs.size()
	for j in ys.size()-1:
		for i in wide-1:
			var a := first+j*wide+i
			for n: int in [a,a+wide+1,a+1,a,a+wide,a+wide+1]:
				b._indices.push_back(n)


# In ordinary play this lane's display shows the last total. While the conveyor passes the camera one of these
# two heads sits over it: a moulded housing, and a lit pane set back behind a soft frame.
func _checkout(finish: Material) -> void:
	for head: Array in [[_display,"Subtotal","0.00",Vector2(.214,.066),Color("182959"),Color("bcffff")],
			[_gag,"Override","NRA4EVER",Vector2(.245,.077),Color("3c619c"),Color("d3fcff")]]:
		var prop: Node3D = head[0]
		prop.position = LANE + Vector3(1.27,1.531,.025)
		var b := Solids.new()
		b.made = MADE
		slab(b,Vector2(.318,.174),.034,[HOUSING,Vector2(.087,-.131),Vector2(.014,-.131),Vector2(.0045,-.1285),
				Vector2(0,-.122),Vector2(0,-.012),Vector2(.0018,-.005),Vector2(.006,-.0012),Vector2(.012,0),
				Vector2(.019,0),INK,Vector2(.0196,.0022),Vector2(.0222,.0032),Vector2(.025,.0026),
				Vector2(.027,.0004),Vector2(.028,-.0045)],5)
		b.bake(prop,"Housing",finish,0)
		# The pane glows round its figures and falls off to the corners.
		var pane := Solids.new()
		var glow := func(p: Vector2) -> Color:
			var away := smoothstep(.25,1.2,(p/Vector2(.146,.074)).length())
			return (head[4] as Color).lerp(head[5],.20).lerp((head[4] as Color).darkened(.3),away)
		sheet(pane,range(-11,12).map(func(i: int) -> float: return i*.012),
				range(-5,6).map(func(i: int) -> float: return i*.012),-.0045,glow)
		pane.lettering(head[2],Vector3.BACK*-.0032,head[3].x,head[3].y,head[5])
		pane.bake(prop,head[1],_paint,0,false)
	# The scanner's lamp: a hot line, its glow on the glass, and a faint curtain of light above it.
	var shine := _paint.duplicate() as StandardMaterial3D
	shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shine.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shine.cull_mode = BaseMaterial3D.CULL_DISABLED
	var light := Solids.new()
	var red := Color("ff1545")
	var lamp := func(p: Vector2) -> Color:
		var out := absf(p.y)
		if out < .005:
			return Color(WHITE,1.-smoothstep(.215,.2465,absf(p.x)))
		return Color(red,lerpf(1.,.36,smoothstep(.005,.026,out))*(1.-smoothstep(.02,.06,out))*(1.-smoothstep(.13,.2465,absf(p.x))))
	var along := [-.2465,-.238,-.225,-.205,-.18,-.15,-.12,0.,.12,.15,.18,.205,.225,.238,.2465]
	light.frame.basis = Basis(Vector3.RIGHT,-PI/2)
	sheet(light,along,[-.06,-.042,-.028,-.016,-.008,-.004,.004,.008,.016,.028,.042,.06],.002,lamp)
	light.frame = Transform3D.IDENTITY
	sheet(light,along,[.002,.03,.07,.12],0,func(p: Vector2) -> Color:
			return Color(red,.24*(1.-smoothstep(0.,.12,p.y))*(1.-smoothstep(.13,.2465,absf(p.x)))))
	light.bake(_beam,"Scan",shine,0,false)


# A baby's dummy, turned round one line: a rubber teat, a curved shield with a rolled rim and air holes, and
# a button that holds the pull ring. It fills the picture for seconds, so its curves are fine.
func _soother(finish: Material) -> void:
	var b := Solids.new()
	b.made = MADE_TEAT
	b.turn(Vector3.ZERO,Vector3.BACK,[GOLD]+curve([Vector2(0,-.0955),Vector2(.0165,-.0918),Vector2(.0318,-.079),
			Vector2(.0357,-.0655),Vector2(.0305,-.049),Vector2(.0222,-.0365),Vector2(.0208,-.0285)],2)
			+[ORANGE]+curve([Vector2(.0208,-.0285),Vector2(.0240,-.0215),Vector2(.0345,-.0172),Vector2(.0375,-.0110)],2),28)
	b.made = MADE
	b.turn(Vector3.ZERO,Vector3.BACK,[DARK,Vector2(.0300,-.0118),Vector2(.0640,-.0108),Vector2(.0960,-.0138),
			ORANGE]+curve([Vector2(.0985,-.0142),Vector2(.1070,-.0137),Vector2(.1131,-.0085),Vector2(.1138,-.0010),
			Vector2(.1092,.0056),Vector2(.0985,.0098),Vector2(.0905,.0140),Vector2(.0880,.0172)],2)
			+[GOLD,Vector2(.0868,.0172),Vector2(.0860,.0186),Vector2(.0842,.0190),Vector2(.0820,.0180),
			Vector2(.0790,.0167),Vector2(.0550,.0167),DARK,Vector2(.0530,.0168),Vector2(.0502,.0184),
			Vector2(.0486,.0230),Vector2(.0462,.0362)]
			+[ORANGE]+curve([Vector2(.0462,.0362),Vector2(.0444,.0396),Vector2(.0400,.0418),
			Vector2(.0220,.0428),Vector2(0,.0430)],2),56)
	for a: float in [.62,PI-.62,PI+.62,-.62]:
		b.turn(Vector3(cos(a),sin(a),0)*.0672,Vector3.BACK,[GOLD,Vector2(.0128,.0160),Vector2(.0118,.0184),
				Vector2(.0104,.0191),Vector2(.0090,.0185),DARK.darkened(.6),Vector2(.0084,.0171),Vector2(0,.0171)],18)
	# The ring turns in a barrel across the button.
	b.hoop(Vector3(0,-.067,.052),Vector3.BACK,.069,.012,WHITE,56,13)
	b.turn(Vector3(-.0205,.0002,.0505),Vector3.RIGHT,[ORANGE,Vector2(0,.0004),Vector2(.0135,0),Vector2(.0158,.0008),
			Vector2(.0171,.0030),Vector2(.0174,.0065),Vector2(.0174,.0345),Vector2(.0171,.0380),Vector2(.0158,.0402),
			Vector2(.0135,.0410),Vector2(0,.0406)],24)
	b.bake(_pacifier,"Soother",finish,0)
	# The lamp in the wagon's cabin reaches it too.
	(_pacifier.get_child(-1) as MeshInstance3D).layers |= CABIN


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


# A collar round a bar. Its ends turn down into the bar.
func _sleeve(b: Solids, at: Vector3, axis: Vector3, r: float, long: float, tint: Color) -> void:
	b.turn(at-axis*long*.5,axis,[tint,Vector2(r-.008,0),Vector2(r-.0012,.0020),Vector2(r,.0065),Vector2(r,long-.0065),
			Vector2(r-.0012,long-.0020),Vector2(r-.008,long)],11)


# A bent tube without caps, for when other parts hide its ends.
func _tube(b: Solids, path: PackedVector3Array, start: float, end: float, tint: Color, sides: int) -> void:
	b.sweep(path,[tint,Vector2(start,0),Vector2(end,Solids.length(path))],sides)


# The other side of a bent tube: the same points, mirrored.
func _across(points: Array) -> Array:
	return points.map(func(p: Vector3) -> Vector3: return Vector3(p.x,p.y,-p.z))


# A rack over the back wheel carries the instrument from the music wing. The front is -x, the chain runs on +z.
func _bicycle(finish: Material) -> void:
	add_child(_cycle)
	var rear := Vector3(.496,.302,0)
	var fork := Vector3(-.492,.302,0)
	var crank := Vector3(.052,.27,0)
	var saddle := Vector3(.158,.813,0)
	var steer := Vector3(.2154,.9765,0)   # the line the fork turns about
	var b := Solids.new()
	b.made = MADE_BICYCLE
	_frame(b,rear,fork,crank,saddle,steer)
	_steering_gear(b,fork,steer)
	_saddle(b,saddle)
	_rack(b,rear)
	_chain(b,crank,rear)
	b.bake(_cycle,"Frame",finish,0)
	_pedals(crank,finish)
	var wheel := _wheel().mesh_with(finish)
	for hub: Vector3 in [rear,fork]:
		var turning := Node3D.new()
		_cycle.add_child(turning)
		_wheels.append(turning)
		turning.position = hub
		var part := MeshInstance3D.new()
		part.name = "Wheel"
		part.mesh = wheel
		part.set_meta(&"no_ink",true)
		turning.add_child(part)


# One thick tube for each side of the diamond, thinner pairs behind, and a fork that is bent from a single tube.
func _frame(b: Solids, rear: Vector3, fork: Vector3, crank: Vector3, saddle: Vector3, steer: Vector3) -> void:
	var post := crank.direction_to(saddle)
	b.strut(saddle-post*.035,fork+steer*.487,.0245,ROSE,14)
	b.strut(crank,fork+steer*.400,.0285,ROSE,16)
	# The seat tube ends in a lug, and a bright clamp holds the post.
	b.turn(crank,post,[ROSE,Vector2(.0245,0),Vector2(.0245,.476),Vector2(.0280,.483),Vector2(.0280,.532),
			STEEL,Vector2(.0280,.536),Vector2(.0280,.547),Vector2(.0130,.552)],14)
	# The head: a bearing, two lugs on one tube, then a bearing and a nut that close it round the stem.
	b.turn(fork,steer,[STEEL,Vector2(0,.348),Vector2(.0320,.3515),Vector2(.0335,.3560),Vector2(.0335,.3630),
			ROSE,Vector2(.0325,.3660),Vector2(.0325,.4240),Vector2(.0290,.4300),Vector2(.0290,.4620),Vector2(.0325,.4680),Vector2(.0325,.5060),
			STEEL,Vector2(.0335,.5100),Vector2(.0335,.5190),Vector2(.0310,.5250),Vector2(.0225,.5265),Vector2(.0225,.5345),
			Vector2(.0140,.5380)],16)
	b.turn(fork+steer*.452+Vector3(-steer.y,steer.x,0)*.0240,Vector3(-steer.y,steer.x,0),[GOLD,Vector2(.0145,0),Vector2(.0140,.0060),
			Vector2(0,.0085)],14)
	# The crank turns in a short barrel with a bright cup in each end.
	b.turn(crank-Vector3.BACK*.043,Vector3.BACK,[STEEL,Vector2(0,0),Vector2(.0245,.0020),
			ROSE,Vector2(.0310,.0045),Vector2(.0338,.0085),Vector2(.0338,.0775),Vector2(.0310,.0815),
			STEEL,Vector2(.0245,.0840),Vector2(0,.0860)],16)
	var crown := fork+steer*.341
	var leg := Vector3(0,0,.058)
	var bow := Solids.bend([fork+leg,crown+leg*.92,crown-leg*.92,fork-leg],.040,.262)
	var run := Solids.length(bow)
	b.sweep(bow,[ROSE,Vector2(.0115,-.004),Vector2(.0165,.27),Vector2(.0165,run-.27),Vector2(.0115,run+.004)],11)
	for side: int in [-1,1]:
		var z := Vector3(1,1,side)
		_tube(b,Solids.flow([crank+Vector3(.012,0,.020)*z,Vector3(.180,.281,.037)*z,rear+Vector3(-.005,-.001,.066)*z],2),
				.0135,.0110,ROSE,8)
		_tube(b,Solids.flow([saddle-post*.035+Vector3(.006,0,.014)*z,Vector3(.290,.603,.051)*z,rear+Vector3(-.003,.005,.066)*z],2),
				.0120,.0100,ROSE,8)
		# Each axle is held by a plate and a nut.
		for axle: Array in [[rear,.066],[fork,.058]]:
			b.turn(axle[0]+Vector3(0,0,(axle[1]-.0125)*side),Vector3(0,0,side),[STEEL,Vector2(0,0),Vector2(.0185,.0010),Vector2(.0185,.0245),
					Vector2(.0100,.0262),Vector2(.0100,.0320),Vector2(0,.0340)],10)
	for guard: Array in [[rear,-.45,2.35,-.31],[fork,.62,2.75,2.61]]:
		_mudguard(b,guard[0],guard[1],guard[2])
		for side: int in [-1,1]:
			# A stay ends in the round head of its bolt.
			var from: Vector3 = guard[0]+Vector3(0,0,side*.070)
			var to: Vector3 = guard[0]+Vector3.RIGHT.rotated(Vector3.BACK,guard[3])*.3095+Vector3(0,0,side*.0365)
			run = from.distance_to(to)
			b.turn(from,to-from,[STEEL,Vector2(.0045,0),Vector2(.0045,run-.009),Vector2(.0085,run-.004),Vector2(.0080,run+.004),
					Vector2(0,run+.008)],6)


# Sheet steel over a wheel, from one angle to another: crowned, with round ends.
func _mudguard(b: Solids, hub: Vector3, from: float, to: float) -> void:
	var cuts: Array[Vector2] = []   # (angle, how wide)
	for i in 3:
		cuts.push_back(Vector2(from+.115*(1-cos(PI/6*i)),sin(PI/6*i)))
	var steps := ceili((to-from-.23)/.105)
	for i in steps+1:
		cuts.push_back(Vector2(lerpf(from+.115,to-.115,float(i)/steps),1))
	for i in 3:
		cuts.push_back(Vector2(to-.115*(1-cos(PI/6*(2-i))),sin(PI/6*(2-i))))
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for cut in cuts:
		var ring := PackedVector3Array()
		# Over the outside from edge to edge, then back along the inside.
		for p: Vector2 in [Vector2(1,.0035),Vector2(.55,.0100),Vector2(-.55,.0100),Vector2(-1,.0035),Vector2(-1,-.0010),
				Vector2(0,.0065),Vector2(1,-.0010)]:
			ring.push_back(hub+Vector3.RIGHT.rotated(Vector3.BACK,cut.x)*(.3080+lerpf(.0045,p.y,sqrt(cut.y)))
					+Vector3.BACK*p.x*.036*cut.y)
		rings.push_back(ring)
		tints.push_back(ROSE)
	b.skin(rings,tints,Vector3.UP)


# A swept bar with rubber grips, a bell, a lamp over the fork, and a lever for the front brake. The back wheel brakes
# when you pedal backwards, so it needs no cable.
func _steering_gear(b: Solids, fork: Vector3, steer: Vector3) -> void:
	var ahead := Vector3(-steer.y,steer.x,0)
	var clamp_at := Vector3(-.340,.954,0)
	_tube(b,Solids.bend([fork+steer*.530,fork+steer*.650,clamp_at],.03,.2),.0150,.0150,STEEL,12)
	_sleeve(b,clamp_at,Vector3.BACK,.0225,.048,STEEL)
	var half := Solids.flow([Vector3(-.341,.954,.040),Vector3(-.334,.970,.100),Vector3(-.313,.985,.152),Vector3(-.2875,.9838,.208)],2)
	var bar := _across(Array(half))
	bar.reverse()
	_tube(b,PackedVector3Array(bar)+half,.0140,.0140,STEEL,11)
	for side: int in [-1,1]:
		var z := Vector3(1,1,side)
		b.turn(Vector3(-.291,.9845,.194)*z,(Vector3(.025,-.0065,.095)*z).normalized(),[TYRE,Vector2(.0125,0),Vector2(.0262,.0020),
				Vector2(.0262,.0075),Vector2(.0212,.0130),Vector2(.0236,.0430),Vector2(.0214,.0700),Vector2(.0238,.1120),
				Vector2(.0205,.1185),Vector2(0,.1215)],13)
	# The lever, its cable, and the brake it pulls: one bent arm over the tyre with a rubber block on either side of the rim.
	_sleeve(b,Vector3(-.3065,.985,-.166),Vector3(.25,-.02,-.97).normalized(),.0200,.018,STEEL)
	var blade := Solids.flow([Vector3(-.312,.979,-.166),Vector3(-.338,.972,-.176),Vector3(-.352,.966,-.206),Vector3(-.346,.958,-.262),
			Vector3(-.338,.953,-.300)],2)
	var run := Solids.length(blade)
	b.sweep(blade,[STEEL,Vector2(.0080,0),Vector2(.0080,run-.018),Vector2(.0108,run-.006),Vector2(.0085,run+.002),Vector2(0,run+.005)],8)
	var at := func(s: float, z: float) -> Vector3: return fork+steer*s+ahead*.036+Vector3.BACK*z
	_tube(b,Solids.flow([Vector3(-.316,.980,-.160),Vector3(-.392,.978,-.130),Vector3(-.450,.900,-.084),Vector3(-.458,.780,-.054),
			at.call(.335,-.0475)],4),.0045,.0045,TYRE,6)
	b.turn(at.call(.318,-.0475),steer,[STEEL,Vector2(0,0),Vector2(.0098,.0015),Vector2(.0098,.0230),Vector2(0,.0260)],10)
	_tube(b,Solids.bend([at.call(.246,-.0475),at.call(.349,-.0475),at.call(.349,.0475),at.call(.246,.0475)],.0440,.32),
			.0085,.0085,STEEL,9)
	b.turn(fork+steer*.349+ahead*.030,ahead,[STEEL,Vector2(.0135,0),Vector2(.0135,.0165),Vector2(.0110,.0195),Vector2(0,.0210)],12)
	for side: int in [-1,1]:
		b.turn(at.call(.246,side*.0590),Vector3(0,0,-side),[TYRE,Vector2(0,0),Vector2(.0115,.0015),Vector2(.0125,.0050),Vector2(.0125,.0340)],12)
	var bell := Vector3(-.336,.974,.090)
	b.turn(bell,Vector3(0,.96,-.28),[STEEL,Vector2(.0095,-.004),GOLD,Vector2(.0095,.0050),Vector2(.0270,.0055),Vector2(.0290,.0095),
			Vector2(.0275,.0165),Vector2(.0185,.0260),Vector2(0,.0305)],20)
	b.turn(fork+steer*.400+ahead*.037,Vector3(-1,-.06,0).normalized(),[STEEL,Vector2(.0125,-.022),Vector2(.0125,-.0125),Vector2(.0240,-.0035),
			Vector2(.0315,.0120),Vector2(.0335,.0280),Vector2(.0366,.0320),Vector2(.0360,.0375),Vector2(.0318,.0380),
			WHITE,Vector2(.0312,.0370),Vector2(.0190,.0424),Vector2(0,.0445)],22)


# A padded top, broad behind and narrow in front, on rails and two coil springs.
func _saddle(b: Solids, at: Vector3) -> void:
	b.strut(at-Vector3(.006,.03,0),Vector3(.167,.843,0),.0150,STEEL,12)
	b.turn(Vector3(.165,.829,-.034),Vector3.BACK,[STEEL,Vector2(0,0),Vector2(.0105,.0015),Vector2(.0125,.0055),Vector2(.0125,.0625),
			Vector2(.0105,.0665),Vector2(0,.0680)],10)
	for side: int in [-1,1]:
		var z := Vector3(1,1,side)
		_tube(b,Solids.flow([Vector3(.105,.845,.012)*z,Vector3(.165,.826,.021)*z,Vector3(.262,.802,.050)*z],3),.0058,.0058,STEEL,7)
		var coil := [STEEL,Vector2(0,0),Vector2(.0140,.0005)]
		for i in 2:
			coil += [Vector2(.0180,.0055+i*.0140),Vector2(.0180,.0095+i*.0140),Vector2(.0130,.0145+i*.0140)]
		b.turn(Vector3(.262,.794,.050)*z,Vector3.UP,coil,12)
	b.made = MADE_SADDLE
	var rings: Array[PackedVector3Array] = []
	# Along it: where, half its width, and how high its underside and its top are. It closes in a point at both ends.
	for cut: Vector4 in [Vector4(.0530,0,.852,.852),Vector4(.0555,.013,.843,.862),Vector4(.066,.021,.837,.868),
			Vector4(.100,.028,.832,.872),Vector4(.145,.038,.829,.872),Vector4(.185,.059,.824,.873),
			Vector4(.220,.081,.818,.877),Vector4(.252,.092,.814,.882),Vector4(.272,.088,.815,.882),
			Vector4(.2835,.072,.821,.877),Vector4(.2885,.045,.833,.867),Vector4(.2900,0,.850,.850)]:
		var ring := PackedVector3Array()
		for i in 16:
			var a := -TAU*i/16
			var way := Vector2(cos(a),sin(a))
			ring.push_back(Vector3(cut.x,lerpf(cut.z,cut.w,.5+.5*signf(way.y)*pow(absf(way.y),.70)),
					cut.y*signf(way.x)*pow(absf(way.x),.85)))
		rings.push_back(ring)
	var tints := PackedColorArray()
	tints.resize(rings.size())
	tints.fill(TYRE)
	b.skin(rings,tints)
	b.made = MADE_BICYCLE


# Bent tube on four legs, with a reflector behind.
func _rack(b: Solids, rear: Vector3) -> void:
	var y := .664
	var edge := [Vector3(.762,y,0),Vector3(.762,y,.14),Vector3(.242,y,.14),Vector3(.242,y,-.14),Vector3(.762,y,-.14)]
	_tube(b,Solids.bend(edge+[edge[0]],.045,.32),.0090,.0090,STEEL,7)
	for i in [-1,0,1]:
		b.strut(Vector3(.242,y,i*.068),Vector3(.762,y,i*.068),.0062,STEEL)
	for x: float in [.402,.602]:
		b.strut(Vector3(x,y-.005,-.14),Vector3(x,y-.005,.14),.0062,STEEL)
	for side: int in [-1,1]:
		for x: float in [.400,.640]:
			_tube(b,Solids.bend([rear+Vector3(0,.004,side*.077),Vector3(x,y-.070,side*.138),Vector3(x,y,side*.140)],.05,.262),
					.0072,.0072,STEEL,7)
		b.strut(Vector3(.244,y,side*.050),Vector3(.231,.685,side*.036),.0070,STEEL,7)
	b.frame = Transform3D(Basis(Vector3.FORWARD,Vector3.UP,Vector3.RIGHT),Vector3(.7705,y-.012,0))
	slab(b,Vector2(.092,.040),.014,[STEEL,Vector2(0,-.001),Vector2(0,.0075),ORANGE,Vector2(.0035,.0078),Vector2(.0070,.0115),
			Vector2(.020,.013)],3)
	b.frame = Transform3D.IDENTITY


# The chain runs over the big ring and the back sprocket, under a painted guard.
func _chain(b: Solids, crank: Vector3, rear: Vector3) -> void:
	var z := Vector3.BACK*.05
	# One point for each joint. The upper run is out of sight behind the guard: it is one plain piece.
	var joints := PackedVector3Array()
	for i in 10:
		joints.push_back(crank+z+Vector3.UP.rotated(Vector3.BACK,-.115+(PI+.23)*i/9.)*.0865)
	var below := rear+z+Vector3.DOWN.rotated(Vector3.BACK,.115)*.0330
	for i in range(1,13):
		joints.push_back(joints[9].lerp(below,i/13.))
	for i in 5:
		joints.push_back(rear+z+Vector3.DOWN.rotated(Vector3.BACK,.115+(PI-.23)*i/4.)*.0330)
	joints.push_back(joints[0])
	# Wide links take turns with narrow ones.
	var links: Array = [STEEL.darkened(.55)]
	var run := 0.
	for i in joints.size()-1:
		var long := joints[i].distance_to(joints[i+1])
		var r := .0092 if i%2 else .0062
		links += [Vector2(r,run),Vector2(r,run+long)]
		run += long
	b.sweep(joints,links,6,Vector2(1,.70),Vector3.UP)
	b.turn(rear+Vector3.BACK*.043,Vector3.BACK,[STEEL,Vector2(.0200,0),Vector2(.0315,.0045),Vector2(.0315,.0085),
			Vector2(.0200,.0130)],16)
	var over := PackedVector3Array()
	for i in 8:
		over.push_back(crank+Vector3.BACK*.0615+Vector3.RIGHT.rotated(Vector3.BACK,lerpf(3.45,1.53,i/7.))*.100)
	over.append_array([Vector3(.250,.3610,.0615),Vector3(.452,.3470,.0630)])
	run = Solids.length(over)
	b.sweep(over,[ROSE,Vector2(0,-.014),Vector2(.0110,-.0115),Vector2(.0180,-.0055),Vector2(.0210,.003),Vector2(.0210,run*.45),
			Vector2(.0150,run-.005),Vector2(.0110,run+.0055),Vector2(0,run+.010)],10,Vector2(.27,1),Vector3.BACK)


# The arms stand opposite each other on a toothed ring, with a pedal at each end.
func _pedals(crank: Vector3, finish: Material) -> void:
	_crank.position = crank
	_cycle.add_child(_crank)
	var b := Solids.new()
	b.made = MADE_BICYCLE
	var ring: Array[PackedVector3Array] = []
	# The tips of its teeth stay inside the chain (_chain).
	for edge: Vector2 in [Vector2(0,.0468),Vector2(1,.0468),Vector2(1,.0532),Vector2(0,.0532),Vector2(0,.0468)]:
		var teeth := PackedVector3Array()
		for j in 40:
			teeth.push_back(Vector3.RIGHT.rotated(Vector3.BACK,TAU*j/40.)*lerpf(.0675,.0820 if j%2 else .0880,edge.x)
					+Vector3.BACK*edge.y)
		ring.push_back(teeth)
	b.skin(ring,PackedColorArray([STEEL,STEEL,STEEL,STEEL,STEEL]))
	for j in 5:
		var out := Vector3.UP.rotated(Vector3.BACK,(j+.5)*TAU/5.)
		b.sweep(PackedVector3Array([Vector3.BACK*.05,Vector3.BACK*.05+out*.074]),[STEEL,Vector2(.0140,.010),Vector2(.0085,.044),
				Vector2(.0110,.0715)],6,Vector2(1,.30),Vector3.BACK.cross(out))
	b.turn(Vector3.BACK*-.089,Vector3.BACK,[STEEL,Vector2(0,0),Vector2(.0125,.0015),Vector2(.0140,.005),Vector2(.0140,.123),
			Vector2(.0230,.132),Vector2(.0230,.144),Vector2(.0140,.152),Vector2(.0140,.173),Vector2(.0125,.1765),Vector2(0,.178)],12)
	for side: int in [-1,1]:
		var arm := Vector3(0,0,side*.077)
		b.sweep(PackedVector3Array([arm,arm+Vector3.UP*side]),[STEEL,Vector2(0,-.0205),Vector2(.0125,-.0170),
				Vector2(.0195,-.0040),Vector2(.0135,.0620),Vector2(.0135,.1300),Vector2(.0155,.1480),
				Vector2(.0110,.1620),Vector2(0,.1665)],10,Vector2(1,.44),Vector3.RIGHT)
		b.strut(Vector3(0,.150*side,side*.080),Vector3(0,.150*side,side*.150),.0075,STEEL,8)
	b.bake(_crank,"Crank",finish,0)
	# Two blocks between end plates, with a reflector on both edges.
	var tread := Solids.new()
	tread.made = MADE
	tread.strut(Vector3.BACK*-.040,Vector3.BACK*.040,.0125,GOLD,10)
	for x: int in [-1,1]:
		var out := Vector3.RIGHT*x
		tread.frame = Transform3D(Basis(Vector3.UP.cross(out),Vector3.UP,out),out*.0260)
		slab(tread,Vector2(.090,.024),.007,[GOLD,Vector2(.012,0),Vector2(0,.0015),Vector2(0,.0235),
				ORANGE,Vector2(.0040,.0250),Vector2(.012,.0264)],2)
		out = Vector3.BACK*x
		tread.frame = Transform3D(Basis(Vector3.UP.cross(out),Vector3.UP,out),out*.0435)
		slab(tread,Vector2(.102,.021),.010,[GOLD,Vector2(0,0),Vector2(0,.0065),Vector2(.0025,.009),Vector2(.0105,.0095)],3)
	var mesh := tread.mesh_with(finish)
	for side: int in [-1,1]:
		var pedal := Node3D.new()
		_crank.add_child(pedal)
		pedal.position = Vector3(0,.150*side,side*.138)
		var part := MeshInstance3D.new()
		part.name = "Pedal"
		part.mesh = mesh
		part.set_meta(&"no_ink",true)
		pedal.add_child(part)


# One wheel for both ends: a fat tyre on a deep rim, twelve stout spokes, a brass hub and a reflector.
func _wheel() -> Solids:
	var b := Solids.new()
	b.made = MADE_BICYCLE
	b.turn(Vector3.ZERO,Vector3.BACK,[TYRE,Vector2(.2550,-.0170),Vector2(.2740,-.0280),Vector2(.2925,-.0225),
			Vector2(.3015,-.0085),TYRE.lightened(.09),Vector2(.3015,.0085),TYRE,Vector2(.2925,.0225),Vector2(.2740,.0280),
			Vector2(.2550,.0170),STEEL,Vector2(.2525,.0195),Vector2(.2320,.0085),Vector2(.2320,-.0085),Vector2(.2525,-.0195),
			Vector2(.2550,-.0170)],38)
	b.turn(Vector3.BACK*-.048,Vector3.BACK,[GOLD,Vector2(.0150,0),Vector2(.0155,.0110),Vector2(.0290,.0125),
			Vector2(.0290,.0170),Vector2(.0170,.0225),Vector2(.0170,.0735),Vector2(.0290,.0790),Vector2(.0290,.0835),Vector2(.0155,.0850),
			Vector2(.0150,.0960)],10)
	for i in 12:
		var side := 1. if i%2 else -1.
		var out := Vector3.UP.rotated(Vector3.BACK,(i+.5)*TAU/12.)
		b.strut(out*.0240+Vector3.BACK*side*.0333,out*.2340+Vector3.BACK*side*.003,.0045,STEEL)
	b.pipe(PackedVector3Array([Vector3.DOWN*.234,Vector3.DOWN*.206]),.0050,.0050,STEEL,7)
	b.frame.origin.y = .214
	slab(b,Vector2(.083,.026),.012,[ORANGE,Vector2(.013,-.0085),Vector2(.0020,-.0070),Vector2(0,0),Vector2(.0020,.0070),
			Vector2(.013,.0085)],3)
	b.frame = Transform3D.IDENTITY
	return b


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
