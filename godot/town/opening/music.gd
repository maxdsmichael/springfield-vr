extends RefCounted
## Rehearsal furniture inside the school's west wing. The spec owns the
## partitions, doors, risers and windows. The shot and the playable room
## share the same frame, looking south from the north wall.
const ROOM := Transform3D(Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD), Vector3(-134.66, -.34, -10))
const Batch := preload("res://town/exteriors/batch.gd")
const Fittings := preload("res://town/exteriors/fittings.gd")
const Way := preload("res://town/wayfinding/wayfinding.gd")
const Band := preload("res://town/opening/band.gd")
const Winds := preload("res://town/opening/winds.gd")
const PLUM := Color("693e64")
const ORANGE := Color("ed923b")
const OAK := Color("be7742")
const BASE := Color("963f37")
const TILE := Color("475aaa")
const METAL := Color("63677b")
const PAPER := Color("fff2cd")
const RED := Color("bd253d")
const NAVY := Color("233779")
const BRASS := Color("f4bc54")
# What each colour is painted on (docs/materials.md). The orange lining, the ceiling and the light covers stay plain.
# The three written out are the pinboard's frame, its cork and the risers' carpet.
const MADE := {BASE: "painted_wood", PLUM: "painted_wood", RED: "painted_wood", OAK: "oak", TILE: "lino",
		METAL: "painted_metal", BRASS: "brass", Color("981f27"): "painted_wood", Color("783224"): "cork",
		Color("9a4773"): "carpet", Way.STEEL: "steel"}
# The horn of the solo. Its colours are lacquer: bare metal would show the sky in stripes.
const LACQUER := {Winds.AQUA: "enamel", Winds.PALE: "enamel", Winds.KEY: "enamel", Winds.BRASS: "brass", Winds.PEARL: "ivory",
		Winds.REED: "pine"}
# Sections of the woodwork. Skirting and sill: (off the wall, up), from the top at the wall round to the foot.
const SKIRTING := [Vector2(0, .216), Vector2(.0070, .216), Vector2(.0100, .2140), Vector2(.0110, .2090), Vector2(.0118, .2020),
		Vector2(.0150, .1965), Vector2(.0175, .1890), Vector2(.0180, .1800), Vector2(.0180, 0), Vector2(0, 0)]
const SILL := [Vector2(0, .080), Vector2(.1660, .080), Vector2(.1745, .0775), Vector2(.1795, .0710), Vector2(.1810, .0630),
		Vector2(.1795, .0550), Vector2(.1745, .0485), Vector2(.1660, .0460), Vector2(.0540, .0460), Vector2(.0470, .0430),
		Vector2(.0430, .0350), Vector2(.0370, .0230), Vector2(.0290, .0130), Vector2(.0250, .0040), Vector2(.0220, 0), Vector2(0, 0)]
# Frames: (in from the outer edge, off the wall), from the wall outside over the front to the lip round the picture.
const BOARD_FRAME := [Vector2(0, 0), Vector2(0, .1420), Vector2(.0035, .1535), Vector2(.0110, .1605), Vector2(.0230, .1630),
		Vector2(.0780, .1630), Vector2(.0850, .1655), Vector2(.0950, .1690), Vector2(.1060, .1685), Vector2(.1145, .1645),
		Vector2(.1195, .1575), Vector2(.1210, .1490)]
const PRINT_FRAME := [Vector2(0, 0), Vector2(0, .1000), Vector2(.0030, .1130), Vector2(.0100, .1215), Vector2(.0200, .1245),
		Vector2(.0300, .1225), Vector2(.0370, .1165), Vector2(.0410, .1140), Vector2(.0460, .1150), Vector2(.0530, .1165),
		Vector2(.0610, .1150), Vector2(.0660, .1110), Vector2(.0685, .1040)]
const SCORE_FRAME := [Vector2(0, 0), Vector2(0, .1480), Vector2(.0030, .1610), Vector2(.0100, .1700), Vector2(.0200, .1735),
		Vector2(.0300, .1720), Vector2(.0370, .1670), Vector2(.0420, .1655), Vector2(.0500, .1665), Vector2(.0560, .1640),
		Vector2(.0590, .1580)]

var _s: Fittings
var _d: Fittings
var _prints: SurfaceTool


func build(shell: Fittings, detail: Fittings, parent: Node3D, paint: Material) -> void:
	_s = shell
	_d = detail
	var saved := shell.frame
	# Both meshes go on to the next building, so they get their own tables back.
	var shell_made := shell.made
	var detail_made := detail.made
	shell.made = MADE
	detail.made = MADE
	# Orange acoustic lining stops at the school window reveals and
	# at the pair of working doors to the central locker hallway.
	_zone(Vector3(0, 0, -10.86))
	_panels(8.64)
	_zone(Vector3(0, 0, -.02), PI)
	_panels(8.64)
	_zone(Vector3(4.32, 0, -5.44), -PI/2)
	_panels(10.84, [Rect2(-3.41,1.32,2.72,1.86), Rect2(-.29,1.32,2.72,1.86)])
	_zone(Vector3(-4.32, 0, -5.44), PI/2)
	_panels(10.84, [Rect2(-4.04,0,2.1,2.5)])
	_zone()
	_floor()
	_prints = SurfaceTool.new()
	_prints.begin(Mesh.PRIMITIVE_TRIANGLES)
	_prints.set_material(preload("res://town/opening/music_prints.tres"))
	_hall()
	_decor()
	_risers()
	# The players' things are one mesh of their own. It drops out down the
	# street, long before the walls around it do.
	var band := Batch.new()
	band.frame = ROOM
	var players := Band.new()
	players.seat(band)
	band.bake(parent, "School band", paint, 48)
	# Late in the day the sun comes in low and lays its shadow across the floor.
	(parent.get_node("School band") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for i in players.scores.size():
		_d.frame = ROOM * players.scores[i][0]
		_sheet(Vector3.ZERO, players.scores[i][1], Rect2(1440+304*(i%2),1816,288,216))
	var paper := MeshInstance3D.new()
	paper.name = "Music room prints"
	paper.mesh = _prints.commit()
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paper.set_meta(&"no_ink", true)
	parent.add_child(paper)
	shell.frame = saved
	detail.frame = saved
	shell.made = shell_made
	detail.made = detail_made


func _zone(origin := Vector3.ZERO, yaw := 0.0) -> void:
	_s.frame = ROOM * Transform3D(Basis(Vector3.UP, yaw), origin)
	_d.frame = _s.frame


func _panels(width: float, holes: Array[Rect2] = []) -> void:
	_s.pierced(0, 1.98, 0, width, 3.96, ORANGE, holes)
	# The skirting runs from door to door.
	var from := -width*.5
	for cut in holes:
		if cut.position.y <= 0:
			_s.moulding(Vector3(from,0,0),cut.position.x-from,SKIRTING,BASE,1)
			from = cut.end.x
	_s.moulding(Vector3(from,0,0),width*.5-from,SKIRTING,BASE,1)
	for i in range(1,16):
		var x := (float(i) / 16 - .5) * width
		var low := .21
		for cut in holes:
			if x > cut.position.x-.02 and x < cut.end.x+.02:
				_batten(x,low,cut.position.y)
				low = cut.end.y
		_batten(x,low,3.91)
	for cut in holes:
		if cut.position.y <= 0:
			continue
		var mid := cut.get_center()
		# The casing laps the lining and the reveal. The bars are seen from
		# the lawn too, and one lies a millimetre behind the other.
		var half := cut.size*.5 - Vector2(.02,.024)
		_s.casing(Rect2(mid-half,half*2),[PLUM,Vector2(0,-.039),Vector2(.088,-.039),Vector2(.088,.0460),Vector2(.0855,.0545),
				Vector2(.0790,.0600),Vector2(.0700,.0615),Vector2(.0610,.0595),Vector2(.0560,.0540),Vector2(.0510,.0515),
				Vector2(.0180,.0490),Vector2(.0090,.0450),Vector2(.0040,.0380),Vector2(.0020,.0280),Vector2(0,.0260),Vector2(0,-.039)])
		_s.casing(Rect2(mid.x,mid.y-half.y-.001,0,half.y*2+.002),[PLUM,Vector2(0,-.0515),Vector2(.0190,-.0515),Vector2(.0270,-.0450),
				Vector2(.0270,-.0010),Vector2(.0205,.0030),Vector2(.0190,.0090),Vector2(.0130,.0135),Vector2(0,.0140)])
		_s.casing(Rect2(mid.x-half.x-.001,mid.y+.19,half.x*2+.002,0),[PLUM,Vector2(0,-.0505),Vector2(.0165,-.0505),Vector2(.0245,-.0440),
				Vector2(.0245,-.0020),Vector2(.0180,.0020),Vector2(.0165,.0080),Vector2(.0110,.0125),Vector2(0,.0130)])
		_s.moulding(Vector3(mid.x-1.49,1.194,-.003),2.98,SILL,OAK)


# A slat over the joint between two sheets of the lining.
func _batten(x: float, low: float, high: float) -> void:
	_d.casing(Rect2(x,low,0,high-low),[Color("b46436"),Vector2(.012,0),Vector2(.012,.0036),Vector2(.0095,.0060),Vector2(0,.0060)])


func _floor() -> void:
	_s.box(Vector3(0, 3.955, -5.44), Vector3(8.67, .07, 10.87), Color("ffe0a2"))
	_s.frame = ROOM * Transform3D(Basis(Vector3.RIGHT,-PI/2), Vector3.ZERO)
	_s.panel(0, 5.44, .004, 8.64, 10.84, NAVY)
	for i in 12:
		for j in 15:
			var tint := TILE.lightened(.041 * ((i+j)%2))
			_s.panel((i-5.5)*.72, .04+(j+.5)*.72, .012, .703, .703, tint)
	_zone()
	var lamp := _light()
	for x: float in [-3.1, 0, 3.1]:
		for z: float in [-5.39, -8.99]:
			lamp.stamp(_s,Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(x,3.92,z)))


# A metal tray under the ceiling and a round-cornered cover of milk glass, held by two straps. Its z points down.
func _light() -> Fittings:
	var b := Fittings.new()
	b.made = MADE
	b.casing(Rect2(-.265,-1.27,.53,2.54),[METAL,Vector2(0,0),Vector2(0,.1000),Vector2(-.0030,.1130),Vector2(-.0100,.1215),
			Vector2(-.0200,.1245),Vector2(-.0300,.1225),Vector2(-.0360,.1160),Vector2(-.0370,.1080),PAPER,Vector2(-.0385,.1080),
			Vector2(-.0395,.1300),Vector2(-.0450,.1460),Vector2(-.0570,.1580),Vector2(-.0750,.1645),Vector2(-.1100,.1680),
			Vector2(-.1700,.1695),Vector2(-INF,.1700)],.055)
	for y: float in [-.78,.78]:
		var path := Fittings.flow([Vector3(-.2290,y,.1080),Vector3(-.2275,y,.1310),Vector3(-.2210,y,.1475),Vector3(-.2080,y,.1600),
				Vector3(-.1880,y,.1670),Vector3(-.1500,y,.1705),Vector3(0,y,.1725),Vector3(.1500,y,.1705),Vector3(.1880,y,.1670),
				Vector3(.2080,y,.1600),Vector3(.2210,y,.1475),Vector3(.2275,y,.1310),Vector3(.2290,y,.1080)],1)
		var run := Fittings.length(path)
		b.sweep(path,[METAL,Vector2(.0032,0),Vector2(.0032,run)],8,Vector2(4.2,1),Vector3.UP)
	return b



func _hall() -> void:
	# Sign faces the lockers. Notes and concert announcements face each
	# other, just as they appear on the walk from the podium to the exit.
	_zone(Vector3(-4.51, 0, -2.45), -PI/2)
	# The room's board is behind it: a rolled frame, a line of paint and raised letters.
	_d.casing(Rect2(-.87,2.69,1.74,.355),[NAVY,Vector2(.0045,-.050),Vector2(.0045,-.0020),Vector2(.0015,.0055),Vector2(-.0045,.0085),
			Vector2(-.0110,.0065),Vector2(-.0150,.0005),Vector2(-.0165,-.0100)])
	_d.casing(Rect2(-.838,2.722,1.676,.291),[PAPER,Vector2(.0045,-.0070),Vector2(0,-.0070)],.016)
	var word := Fittings.new()
	word.letters("MUSIC",1.22,.218,PAPER)
	word.stamp(_d,Transform3D(Basis.IDENTITY,Vector3(0,2.864,.0065)))
	for side: float in [-1,1]:
		Way.screw(_d,Vector3(side*.8355,2.8675,-.0075),.0105,side)
	_zone()
	_s.edge = .012
	for z: float in [-1.46, -3.44]:
		_s.box(Vector3(-2.77, .085, z), Vector3(3.098, .17, .155), BASE)
	for z: float in [-1.88, -3.02]:
		_s.box(Vector3(-2.74, 3.053, z), Vector3(2.77, .094, .44), Color("ffda80"))
	_s.edge = 0.
	_zone(Vector3(-2.70, 0, -3.50))
	_sheet(Vector3(-.74, 1.79, .0015), Vector2(.935, 1.148), Rect2(1680, 16, 352, 444))
	_tack(Vector3(-.74, 2.2865, .0015), .0275, NAVY)
	_poster(Vector3(.53, 2.22, .0015), Vector2(.80, .986), Rect2(848, 16, 800, 986))
	_poster(Vector3(.64, 1.24, .0015), Vector2(.986, .72), Rect2(16, 1030, 986, 720))
	_zone(Vector3(-2.70, 0, -1.40), PI)
	_sheet(Vector3(.518, 1.49, .0015), Vector2(.698, 1.448), Rect2(1680, 496, 272, 500))
	_tack(Vector3(.518, 2.1272, .0015), .0275, NAVY)
	_poster(Vector3(-.633, 2.04, .0015), Vector2(.80, .986), Rect2(16, 16, 800, 986))
	_zone()


# A sheet held by two tacks.
func _poster(at: Vector3, size: Vector2, crop: Rect2) -> void:
	_sheet(at,size,crop)
	for side: float in [-1,1]:
		_tack(at+Vector3(side*(size.x*.5-.036),size.y*.5-.036,0),.0125,NAVY)


# A tack with a domed head. On two of the sheets it covers the one in the print.
func _tack(at: Vector3, r: float, tint: Color) -> void:
	_d.turn(at,Vector3.BACK,[tint,Vector2(r,0),Vector2(r,.10*r),Vector2(.95*r,.22*r),Vector2(.80*r,.36*r),Vector2(.55*r,.48*r),
			Vector2(.28*r,.54*r),Vector2(0,.56*r)],20)


# One face per sheet. The paper, type and ink share a depth even when viewed
# along the wall. The crops are in the 2048 by 2048 viewBox of music_prints.svg.
func _sheet(at: Vector3, size: Vector2, crop: Rect2, tint := Color.WHITE) -> void:
	_prints.set_color(tint)
	_prints.set_normal(_d.frame.basis.z)
	for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE,
			Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
		var offset := size * (corner - Vector2(.5, .5))
		_prints.set_uv((crop.position + corner * crop.size) / 2048.)
		_prints.add_vertex(_d.frame * (at + Vector3(offset.x, -offset.y, 0)))


func _decor() -> void:
	# A pair of framed instruments and the pinboard behind the back row.
	_zone(Vector3(-.18, 0, -10.86))
	_frame(Vector3(2.526, 2.35, 0), Vector2(3.62, 1.91), BOARD_FRAME, Color("981f27"))
	_s.panel(2.526, 2.35, .151, 3.38, 1.67, Color("783224"))
	_notice(1.38, 1.97, .151, .51, .57, PAPER, 0)
	_notice(1.62, 2.77, .151, .38, .46, Color("f6cc85"), 1)
	_notice(2.29, 2.15, .151, .67, .9, Color("d69860"), 2)
	_notice(2.72, 2.84, .151, .54, .35, PAPER, 3)
	_notice(3.21, 2.24, .151, .35, .53, PAPER, 4)
	_notice(3.79, 2.66, .151, .53, .79, Color("c7ded4"), 5)
	_notice(3.8, 1.77, .151, .49, .24, Color("ffdb90"), 1)
	for i in 2:
		var x := -.943 + .99*i
		_frame(Vector3(x, 2.87, 0), Vector2(.87, 1.15), PRINT_FRAME, PLUM)
		_s.panel(x, 2.87, .1040, .74, 1.02, PLUM)
		_sheet(Vector3(x, 2.87, .106), Vector2(.733, 1.01), Rect2(1440 + i*286, 1460, 248, 340))
	_sheet(Vector3(-2.26, 2.66, .0075), Vector2(.94, 1.36), Rect2(1040, 1460, 380, 550))
	# The chart hangs from a nail, with a wooden rod at its head and its foot.
	for y: float in [3.336,1.984]:
		_d.turn(Vector3(-2.75,y,.0140),Vector3.RIGHT,[OAK,Vector2(0,0),Vector2(.0120,0),Vector2(.0165,.0030),Vector2(.0180,.0080),Vector2(.0165,.0130),
				Vector2(.0125,.0165),Vector2(.0125,.9635),Vector2(.0165,.9670),Vector2(.0180,.9720),Vector2(.0165,.9770),Vector2(.0120,.9800),Vector2(0,.98)],18)
	for side: float in [-1,1]:
		_d.strut(Vector3(-2.26+side*.36,3.345,.0140),Vector3(-2.26,3.560,.0115),.0028,NAVY,8)
	_tack(Vector3(-2.26,3.563,0),.0130,BRASS)
	_zone(Vector3(-4.32, 0, -5.26), PI/2)
	for i in 4:
		var x := (i-1.5)*.677
		_door(x)
	_notice(.298, 1.017, .670, .266, .315, PAPER, 0)
	_zone(Vector3(-4.32, 0, -5.73), PI/2)
	_frame(Vector3(-.184, 2.662, 0), Vector2(3.78, 1.56), SCORE_FRAME, OAK)
	_s.panel(-.184, 2.662, .1580, 3.67, 1.45, PAPER)
	_sheet(Vector3(-.184, 2.662, .160), Vector2(3.649, 1.443), Rect2(1040, 1040, 992, 390))
	# A metronome takes the place of a figurative ornament.
	Band.metronome().stamp(_d, Transform3D(Basis(Vector3.UP,.22),Vector3(.92,1.43,.36)))
	_zone()


func _frame(at: Vector3, size: Vector2, section: Array, tint: Color) -> void:
	var saved := _s.frame
	_s.frame = saved*Transform3D(Basis.IDENTITY,at)
	Way.mitred(_s,size,section,tint)
	_s.frame = saved


# A cupboard door: a routed line round its middle, two hinges, and a bar to pull that is bent from one rod.
func _door(x: float) -> void:
	_s.casing(Rect2(x-.3295,.114,.659,1.24),[RED,Vector2(0,.640),Vector2(0,.6655),Vector2(-.0015,.6690),Vector2(-.0050,.6700),
			Vector2(-.0480,.6700),RED.darkened(.22),Vector2(-.0505,.6655),Vector2(-.0555,.6630),Vector2(-.0605,.6655),RED,Vector2(-.0630,.6700),
			Vector2(-INF,.6700)])
	for y: float in [.32,1.15]:
		_d.turn(Vector3(x-.3385,y-.040,.6680),Vector3.UP,[BRASS,Vector2(0,0),Vector2(.0045,.0010),Vector2(.0080,.0050),Vector2(.0080,.0265),
				Vector2(.0066,.0275),Vector2(.0080,.0285),Vector2(.0080,.0515),Vector2(.0066,.0525),Vector2(.0080,.0535),Vector2(.0080,.0750),
				Vector2(.0045,.0790),Vector2(0,.0800)],14)
	_d.pipe(Fittings.bend([Vector3(x+.216,.735,.668),Vector3(x+.216,.735,.7195),Vector3(x+.216,.965,.7195),Vector3(x+.216,.965,.668)],.030,.24),
			.0125,.0125,BRASS,16)
	for y: float in [.735,.965]:
		_d.turn(Vector3(x+.216,y,.6700),Vector3.BACK,[BRASS,Vector2(.0230,0),Vector2(.0230,.0025),Vector2(.0205,.0055),Vector2(.0165,.0070),
				Vector2(.0145,.0110),Vector2(.0125,.0115)],22)


func _notice(x: float, y: float, z: float, w: float, h: float, color: Color, style: int) -> void:
	_sheet(Vector3(x, y, z+.0015), Vector2(w+.028, h+.028), Rect2(16 + 242*(style%4), 1780, 215, 240), color)
	# Only the pushpin stands proud of a note on the bulletin board.
	Way.pin(_d, Vector3(x, y+h*.39, z+.0015), NAVY, 1.7)


func _risers() -> void:
	# A clear aisle splits both sets of risers. The spec has the solid steps.
	# The carpet is rolled over their edges.
	_s.edge = .012
	for side: float in [-1, 1]:
		for row in 3:
			_s.box(Vector3(side*2.105,.098+row*.218,-6.40-row*1.67),Vector3(2.96,.038,1.659),Color("9a4773"))
	_s.edge = 0.


# In the hall one horn fills the picture. It has the plan and the size of the one on the first chair (winds.gd), but it is
# drawn for that: fewer and larger parts, and all of them round.
func solo(parent: Node3D, paint: Material) -> void:
	var sax := Batch.new()
	_horn().stamp(sax, Transform3D(Basis.from_scale(Vector3.ONE*1.45),Vector3(0,-.016,.03)))
	sax.bake(parent,"Solo",paint,0)


# How thick the body is at a height. It widens evenly from the neck to the bow.
func _bore(y: float) -> float:
	return remap(y,.7745,.1665,.0280,.0535)


# A rolled ring round a tube.
func _ferrule(r: float, at: float, half: float) -> Array:
	return [Vector2(r-.0065,at-half),Vector2(r-.0014,at-half*.72),Vector2(r,at),Vector2(r-.0014,at+half*.72),Vector2(r-.0065,at+half)]


# The body runs down to the bow and back up into the bell on +x. The neck turns the other way, to the player. The keys look
# to +z.
func _horn() -> Fittings:
	var b := Fittings.new()
	b.made = LACQUER
	var knee := Vector3(.16,.345,0)
	var lean := Vector3(.40,.84,.36).normalized()
	var path := Fittings.bend([Vector3(0,.80,0),Vector3(0,.070,0),Vector3(.16,.070,0),knee,knee+lean*.205],[.08,.08,.2],.262)
	var end := Fittings.length(path)
	var down := .65              # where the bow begins and ends
	var up := down+PI*.08
	b.sweep(path,[Winds.PALE,Vector2(.0230,-.0055)]+_ferrule(.0358,.0095,.0155)+[Winds.AQUA,Vector2(.0280,.0255),Vector2(.0535,down-.0155),
			Winds.PALE]+_ferrule(.0632,down+.001,.0165)+[Winds.AQUA,Vector2(.0555,down+.0180),Vector2(.0660,up-.0165),
			Winds.PALE]+_ferrule(.0765,up,.0170),18)
	# The bell has more sides. It leaves the ring, rolls over at the rim and runs back down inside.
	var first := b._points.size()
	b.sweep(path,[Winds.AQUA,Vector2(.0680,up+.0100),Vector2(.0750,end-.1460),Vector2(.0850,end-.0850),Vector2(.0985,end-.0470),
			Vector2(.1185,end-.0160),Vector2(.1400,end+.0005),Winds.PALE,Vector2(.1482,end),Vector2(.1535,end+.0045),
			Vector2(.1545,end+.0105),Vector2(.1510,end+.0160),Vector2(.1450,end+.0172),Vector2(.1392,end+.0135),
			Winds.KEY,Vector2(.1200,end-.0060),Vector2(.0985,end-.0400),Vector2(.0825,end-.0880),Vector2(.0725,end-.1460),
			Vector2(.0645,up+.0120),Vector2(0,up+.0080)],44)
	# Down in the bore the colour sinks into the dark.
	for i in range(first,b._points.size()):
		if b._colors[i] == Winds.KEY:
			b._colors[i] = Winds.KEY.lerp(Winds.INK.darkened(.45),smoothstep(.03,.21,(path[-1]-b._points[i]).dot(lean)))
	_horn_neck(b)
	_horn_keys(b)
	return b


func _horn_neck(b: Fittings) -> void:
	var neck := Fittings.flow([Vector3(0,.788,0),Vector3(.002,.872,0),Vector3(-.024,.938,0),Vector3(-.082,.966,0),Vector3(-.152,.950,0),
			Vector3(-.212,.912,0)],2)
	var end := Fittings.length(neck)
	b.made = LACQUER.merged({Winds.REED: "cork"},true)
	b.sweep(neck,[Winds.AQUA,Vector2(.0255,.004),Vector2(.0178,end-.0400),Winds.PALE]+_ferrule(.0220,end-.0320,.0080)
			+[Winds.REED,Vector2(.0172,end-.0245),Vector2(.0172,end)],14)
	# The mouthpiece slides over the cork: a round shank, and a top that slopes to a flat tip. The reed lies along its underside.
	var tip := neck[-1].direction_to(Vector3(-.36,.812,0))
	var top := Vector3(tip.y,-tip.x,0)
	var start := neck[-1]-tip*.014
	b.frame = Transform3D(Basis(Vector3.FORWARD,tip,top),start)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for cut: Vector4 in [Vector4(0,.0160,.0160,-.0160),Vector4(0,.0230,.0230,-.0230),Vector4(.0045,.0245,.0245,-.0245),
			Vector4(.062,.0245,.0245,-.0235),Vector4(.092,.0235,.0225,-.0225),Vector4(.114,.0220,.0160,-.0221),Vector4(.134,.0200,.0070,-.0215),
			Vector4(.148,.0172,-.0060,-.0205),Vector4(.1525,0,-.0155,-.0155)]:
		var ring := PackedVector3Array()
		for i in 16:
			var a := TAU*i/16
			ring.push_back(Vector3(cos(a)*cut.y,cut.x,lerpf(cut.w,cut.z,.5-.5*sin(a))))
		rings.push_back(ring)
		tints.push_back(Winds.INK)
	b.made = Winds.MADE_BEAK
	b.skin(rings,tints,Vector3.UP)
	b.made = LACQUER
	b.frame = Transform3D(Basis(Vector3.BACK,tip,Vector3.BACK.cross(tip)),start-top*.0228+tip*.104)
	b.raise(Fittings.plate(Vector2(.031,.086),.0135,4),Vector2(-.028,.028),[Winds.REED,Vector2(0,-.004),Vector2(0,.0008),Vector2(.14,.0022),
			Vector2(1,.0032)])
	b.frame = Transform3D.IDENTITY
	# A clamp holds the reed: a band with a waist, closed by two screws under it.
	b.turn(start,tip,[Winds.BRASS,Vector2(.0235,.0300),Vector2(.0274,.0322),Vector2(.0288,.0370),Vector2(.0266,.0432),
			Vector2(.0266,.0493),Vector2(.0288,.0555),Vector2(.0274,.0603),Vector2(.0235,.0625)],16)
	for s: float in [.0370,.0555]:
		b.turn(start+tip*s-top*.0290,Vector3.BACK,[Winds.BRASS,Vector2(0,-.0195),Vector2(.0056,-.0165),Vector2(.0056,.0085),
				Vector2(.0090,.0105),Vector2(.0090,.0165),Vector2(0,.0198)],10)
	# The octave key: a cup on the crest, and a lever down to a ring that turns on the neck.
	_pad(b,Vector3(-.074,.984,0),Vector3(-.12,1,0).normalized(),.0135,12)
	_pipe(b,Fittings.flow([Vector3(-.074,.990,0),Vector3(-.030,.990,.004),Vector3(.014,.953,.008),Vector3(.0325,.895,.008),Vector3(.0310,.838,.004)],2),
			.0056,Winds.KEY,8)
	b.hoop(Vector3(0,.838,0),Vector3.UP,.0300,.0062,Winds.KEY,18,6)


# A bent rod without caps. Other parts hide its ends.
func _pipe(b: Fittings, path: PackedVector3Array, r: float, tint: Color, sides: int) -> void:
	b.sweep(path,[tint,Vector2(r,0),Vector2(r,Fittings.length(path))],sides)


# A padded cup. Six of them have a pearl for the finger.
func _pad(b: Fittings, at: Vector3, out: Vector3, r: float, sides: int, pearl := false) -> void:
	var cup := [Winds.KEY,Vector2(1,-.45)*r,Vector2(1,.30)*r,Vector2(.86,.55)*r]
	if pearl:
		cup += [Vector2(.68,.60)*r,Winds.PEARL,Vector2(.40,.82)*r,Vector2(0,.90)*r]
	else:
		cup += [Vector2(.50,.74)*r,Vector2(0,.82)*r]
	b.turn(at,out,cup,sides)


# A rod that keys turn on, with a round collar at both ends. It is thicker than their arms, so that an arm ends on it.
func _pivot(b: Fittings, from: Vector3, to: Vector3) -> void:
	var run := from.distance_to(to)
	b.turn(from,to-from,[Winds.BRASS,Vector2(0,-.0095),Vector2(.0068,-.0068),Vector2(.0104,0),Vector2(.0080,.0070),
			Vector2(.0080,run-.0070),Vector2(.0104,run),Vector2(.0068,run+.0068),Vector2(0,run+.0095)],10)
	for t: float in [.018,run-.018]:
		var at := from+from.direction_to(to)*t
		b.strut(at*Vector3(.55,1,.55),at,.0050,Winds.BRASS,8)


# A bent rod that keeps a cup from being knocked.
func _guard(b: Fittings, from: Vector3, to: Vector3, out: Vector3, high: float) -> void:
	_pipe(b,Fittings.bend([from,from+out*high,to+out*high,to],.024,.262),.0066,Winds.BRASS,8)


func _horn_keys(b: Fittings) -> void:
	# The two hands' stacks. The holes grow with the bore, and an arm joins each cup to the rod beside it.
	var out := Vector3(.30,0,.954).normalized()
	var side := Vector3(out.z,0,-out.x)
	var rail := func(y: float) -> Vector3: return Vector3(0,y,0)+out*(_bore(y)*.72+.010)+side*(_bore(y)*.62+.021)
	var stack := [Vector2(.738,.0155),Vector2(.694,.0165),Vector2(.646,.0195),Vector2(.596,.0205),Vector2(.544,.0215),Vector2(.462,.0240),
			Vector2(.406,.0250),Vector2(.348,.0260),Vector2(.284,.0280),Vector2(.214,.0305)]
	for i in stack.size():
		var y: float = stack[i].x
		var r: float = stack[i].y
		_pad(b,Vector3(0,y,0)+out*_bore(y),out,r,16 if r > .022 else 14,i >= 2 and i <= 7)
		b.strut(Vector3(0,y,0)+out*(_bore(y)+r*.10)+side*r*.6,rail.call(y),.0044,Winds.KEY,7)
	_pivot(b,rail.call(.758),rail.call(.528))
	_pivot(b,rail.call(.478),rail.call(.196))
	# Low B and B flat sit on the bell and low C on the bow, each behind a guard.
	var flank := Vector3(.42,0,.91).normalized()
	for y: float in [.196,.270]:
		_pad(b,Vector3(.16,y,0)+flank*.0675,flank,.0325,18)
	_guard(b,Vector3(.16,.167,0)+flank*.0668,Vector3(.16,.319,0)+flank*.0722,flank,.0325)
	var under := Vector3(-.30,-.34,.89).normalized()
	var ends := (Vector3(1,-1,0)-under*under.dot(Vector3(1,-1,0))).normalized()*.046
	_pad(b,Vector3(.036,.098,0)+under*.0625,under,.031,18)
	_guard(b,Vector3(.036,.098,0)+under*.054-ends,Vector3(.036,.098,0)+under*.054+ends,under,.044)
	# On the back: three keys for the palm, and two long ones for the side of the hand.
	var back := Vector3(-.18,0,-.984).normalized()
	var over := Vector3(back.z,0,-back.x)
	for i in 3:
		var y := .752-i*.046
		var r := _bore(y)
		_pad(b,Vector3(0,y,0)+back*r,back,.0145,12)
		var touch := Vector3(0,y-.098+i*.016,0)+back*(r+.024)+over*(i-1)*.026
		_pipe(b,Fittings.flow([Vector3(0,y,0)+back*(r+.007),Vector3(0,y-.038,0)+back*(r+.017)+over*(i-1)*.010,touch],2),.0050,Winds.KEY,7)
		_touch(b,touch,back,Vector2(.0125,.0215))
	for i in 2:
		var x := over*(.015-i*.030)
		var low := Vector3(0,.418-i*.048,0)+back*(_bore(.40)+.015)+x
		_pivot(b,Vector3(0,.600,0)+back*(_bore(.600)+.013)+x,low)
		_pad(b,Vector3(0,.634-i*.052,0)+back*_bore(.61)-x*.9,back,.0160,12)
		_touch(b,low+back*.011+Vector3.UP*.034,back,Vector2(.0115,.0270))
	# The little finger's table between body and bell.
	b.rod(Vector3(.028,.525,-.046),Vector3(.041,.225,-.052),.0056,Winds.BRASS,8)
	for i in 3:
		b.frame = Transform3D(Basis(Vector3.UP,.55),Vector3(.030,.500-i*.030,-.050))
		b.raise(Fittings.plate(Vector2(.050 if i != 1 else .058,.027),.0085,3),Vector2.ZERO,
				[Winds.KEY,Vector2(1,-.0062),Vector2(.13,-.0050),Vector2(0,-.0015),Vector2(0,.0015),Vector2(.13,.0050),Vector2(1,.0062)])
	b.frame = Transform3D.IDENTITY
	# A ring brace holds the bell off the body. A ring for the strap and a hook for the thumb are on the player's side.
	var left := _bore(.322)
	var hub := Vector3((left+.092)*.5,.322,0)
	b.hoop(hub,Vector3.BACK,.0165,.0064,Winds.BRASS,18,7)
	b.strut(Vector3(left-.004,.322,0),hub-Vector3.RIGHT*.0165,.0050,Winds.BRASS,7)
	b.strut(hub+Vector3.RIGHT*.0165,Vector3(.094,.322,0),.0050,Winds.BRASS,7)
	b.hoop(Vector3(-_bore(.53)-.0115,.53,0),Vector3.BACK,.0135,.0048,Winds.BRASS,16,6)
	var hook := Fittings.flow([Vector3(-.035,.392,0),Vector3(-.064,.392,0),Vector3(-.078,.374,0),Vector3(-.074,.350,0)],2)
	var run := Fittings.length(hook)
	b.sweep(hook,[Winds.BRASS,Vector2(.0080,0),Vector2(.0072,run-.004),Vector2(.0052,run+.001),Vector2(0,run+.003)],10)


# What a finger presses: a flat, round button, longer than it is wide.
func _touch(b: Fittings, at: Vector3, out: Vector3, size: Vector2) -> void:
	var side := Vector3.UP.cross(out)
	b.frame = Transform3D(Basis(side,out,side.cross(out)),at)
	b.ball(Vector3.ZERO,Vector3(size.x,.0068,size.y),Winds.KEY,12,5)
	b.frame = Transform3D.IDENTITY
