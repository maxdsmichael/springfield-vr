extends RefCounted
## Rehearsal furniture inside the school's west wing. The spec owns the
## partitions, doors, risers and windows. The shot and the playable room
## share the same frame, looking south from the north wall.
const ROOM := Transform3D(Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD), Vector3(-134.66, -.34, -10))
const Batch := preload("res://town/exteriors/batch.gd")
const PLUM := Color("693e64")
const ORANGE := Color("ed923b")
const OAK := Color("be7742")
const BASE := Color("963f37")
const TILE := Color("475aaa")
const INK := Color("292138")
const METAL := Color("63677b")
const PAPER := Color("fff2cd")
const RED := Color("bd253d")
const NAVY := Color("233779")
const BRASS := Color("f4bc54")
const AQUA := Color("8de1da")
const KEY := Color("983e80")

var _s: Batch
var _d: Batch
var _prints: SurfaceTool


func build(shell: Batch, detail: Batch, parent: Node3D) -> void:
	_s = shell
	_d = detail
	var saved := shell.frame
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
	var paper := MeshInstance3D.new()
	paper.name = "Music room prints"
	paper.mesh = _prints.commit()
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paper.set_meta(&"no_ink", true)
	parent.add_child(paper)
	_ensemble()
	shell.frame = saved
	detail.frame = saved


func _zone(origin := Vector3.ZERO, yaw := 0.0) -> void:
	_s.frame = ROOM * Transform3D(Basis(Vector3.UP, yaw), origin)
	_d.frame = _s.frame


func _panels(width: float, holes: Array[Rect2] = []) -> void:
	_s.pierced(0, 1.98, 0, width, 3.96, ORANGE, holes)
	_s.pierced(0, .108, .018, width, .216, BASE, holes)
	for i in range(1,16):
		var x := (float(i) / 16 - .5) * width
		_d.pierced(x, 2.065, .006, .024, 3.69, Color("b46436"), holes)
	for cut in holes:
		if cut.position.y <= 0:
			continue
		var mid := cut.get_center()
		for side: float in [-1,1]:
			_s.box(Vector3(mid.x + side * 1.397, mid.y, .018), Vector3(.072,2,.082), PLUM)
			_s.box(Vector3(mid.x, mid.y + side * .965, .02), Vector3(2.72,.068,.086), PLUM)
			_s.box(Vector3(mid.x + side*.680,mid.y+.19,-.019),Vector3(1.331,.049,.065),PLUM)
		_s.box(Vector3(mid.x,mid.y,-.019),Vector3(.054,1.86,.065),PLUM)
		_s.box(Vector3(mid.x, 1.234, .077), Vector3(2.98,.08,.202), OAK)


func _floor() -> void:
	_s.box(Vector3(0, 3.955, -5.44), Vector3(8.64, .07, 10.84), Color("ffe0a2"))
	_s.frame = ROOM * Transform3D(Basis(Vector3.RIGHT,-PI/2), Vector3.ZERO)
	_s.panel(0, 5.44, .004, 8.64, 10.84, NAVY)
	for i in 12:
		for j in 15:
			var tint := TILE.lightened(.041 * ((i+j)%2))
			_s.panel((i-5.5)*.72, .04+(j+.5)*.72, .012, .703, .703, tint)
	_zone()
	for x: float in [-3.1, 0, 3.1]:
		for z: float in [-5.39, -8.99]:
			_s.box(Vector3(x, 3.857, z), Vector3(.53, .126, 2.54), METAL)
			_s.box(Vector3(x, 3.773, z), Vector3(.447, .042, 2.39), PAPER)


func _hall() -> void:
	# Sign faces the lockers. Notes and concert announcements face each
	# other, just as they appear on the walk from the podium to the exit.
	_zone(Vector3(-4.51, 0, -2.45), -PI/2)
	_d.lettering("MUSIC",Vector3(0,2.864,.012),1.22,.218,PAPER)
	_zone()
	for z: float in [-1.46, -3.44]:
		_s.box(Vector3(-2.77, .085, z), Vector3(3.098, .17, .155), BASE)
	for z: float in [-1.88, -3.02]:
		_s.box(Vector3(-2.74, 3.053, z), Vector3(2.77, .094, .44), Color("ffda80"))
	_zone(Vector3(-2.70, 0, -3.50))
	_sheet(Vector3(-.74, 1.79, .0015), Vector2(.935, 1.148), Rect2(1680, 16, 352, 444))
	_sheet(Vector3(.53, 2.22, .0015), Vector2(.80, .986), Rect2(848, 16, 800, 986))
	_sheet(Vector3(.64, 1.24, .0015), Vector2(.986, .72), Rect2(16, 1030, 986, 720))
	_zone(Vector3(-2.70, 0, -1.40), PI)
	_sheet(Vector3(.518, 1.49, .0015), Vector2(.698, 1.448), Rect2(1680, 496, 272, 500))
	_sheet(Vector3(-.633, 2.04, .0015), Vector2(.80, .986), Rect2(16, 16, 800, 986))
	_zone()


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
	_s.box(Vector3(2.526, 2.35, .069), Vector3(3.62, 1.91, .138), Color("981f27"))
	_s.panel(2.526, 2.35, .151, 3.37, 1.67, Color("783224"))
	_notice(1.38, 1.97, .151, .51, .57, PAPER, 0)
	_notice(1.62, 2.77, .151, .38, .46, Color("f6cc85"), 1)
	_notice(2.29, 2.15, .151, .67, .9, Color("d69860"), 2)
	_notice(2.72, 2.79, .151, .54, .35, PAPER, 3)
	_notice(3.21, 2.24, .151, .35, .53, PAPER, 4)
	_notice(3.79, 2.66, .151, .53, .79, Color("c7ded4"), 5)
	_notice(3.8, 1.77, .151, .49, .24, Color("ffdb90"), 1)
	for i in 2:
		var x := -.943 + .99*i
		_s.box(Vector3(x, 2.87, .052), Vector3(.87, 1.15, .104), PLUM)
		_sheet(Vector3(x, 2.87, .106), Vector2(.733, 1.01), Rect2(1440 + i*286, 1460, 248, 340))
	_sheet(Vector3(-2.26, 2.66, .0075), Vector2(.94, 1.36), Rect2(1040, 1460, 380, 550))
	_zone(Vector3(-4.32, 0, -5.26), PI/2)
	for i in 4:
		var x := (i-1.5)*.677
		_s.box(Vector3(x, .734, .655), Vector3(.659, 1.24, .03), RED)
		_d.box(Vector3(x+.216, .85, .701), Vector3(.035, .27, .062), BRASS)
	_notice(.298, 1.017, .670, .266, .315, PAPER, 0)
	_zone(Vector3(-4.32, 0, -5.73), PI/2)
	_s.box(Vector3(-.184, 2.662, .079), Vector3(3.78, 1.56, .158), OAK)
	_sheet(Vector3(-.184, 2.662, .160), Vector2(3.649, 1.443), Rect2(1040, 1040, 992, 390))
	# A brass metronome takes the place of a figurative ornament.
	_s.box(Vector3(.92,1.476,.35), Vector3(.351,.092,.279), OAK)
	_pipe(Vector3(.92,1.522,.35),Vector3(.92,1.96,.35),.162,.056,BRASS,5)
	_beam(Vector3(.919,1.542,.503), Vector3(.753,2.016,.473), .024, INK)
	_zone()


func _notice(x: float, y: float, z: float, w: float, h: float, color: Color, style: int) -> void:
	_sheet(Vector3(x, y, z+.0015), Vector2(w+.028, h+.028), Rect2(16 + 242*(style%4), 1780, 215, 240), color)
	# Only the pushpin stands proud of a note on the bulletin board.
	_d.box(Vector3(x, y+h*.39, z+.009), Vector3(.031, .028, .015), NAVY)


# Compact mesh helpers for tapered bells, curved tubing and solid key caps.
func _pipe(a: Vector3, b: Vector3, r: float, end: float, color: Color, sides := 8) -> void:
	var axis := (b-a).normalized()
	var start := axis.cross(Vector3.BACK if absf(axis.z)<.95 else Vector3.RIGHT).normalized()
	for i in sides:
		var p := start.rotated(axis, TAU*i/sides)
		var q := start.rotated(axis, TAU*(i+1)/sides)
		_d.face(a+p*r, a+q*r, b+q*end, color, b+p*end)
		_d.face(a, a+q*r, a+p*r, color)
		_d.face(b, b+p*end, b+q*end, color)


func _beam(a: Vector3, b: Vector3, diameter: float, color: Color) -> void:
	var axis := (b-a).normalized()
	var right := axis.cross(Vector3.BACK if absf(axis.z)<.95 else Vector3.RIGHT).normalized()
	var saved := _d.frame
	_d.frame = saved * Transform3D(Basis(right,axis,right.cross(axis)),(a+b)*.5)
	_d.box(Vector3.ZERO,Vector3(diameter,a.distance_to(b),diameter),color)
	_d.frame = saved


func _ball(center: Vector3, size: Vector3, tint: Color) -> void:
	var up := Vector3.UP * size.y
	for i in 10:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU*i/10)*size
		var b := Vector3.BACK.rotated(Vector3.UP, TAU*(i+1)/10)*size
		var p := center + a
		var q := center + b
		var r := center + (b+up)*.694
		var s := center + (a+up)*.694
		_d.face(center-up,q,p,tint)
		_d.face(p,q,r,tint,s)
		_d.face(s,r,center+up,tint)


func _ensemble() -> void:
	# A clear aisle splits both sets of risers. Instruments rest on chairs
	# or sit on floor cradles, so they read naturally without performers.
	for side: float in [-1, 1]:
		for row in 3:
			var z := -6.40 - row*1.67
			var level := .079 + row*.218
			_s.box(Vector3(side*2.105,level+.019,z),Vector3(2.96,.038,1.659),Color("9a4773"))
			for col in 3:
				var x := side * (1.092 + col*.985)
				var y := level+.038
				var at := Vector3(x,y,z-.163)
				_zone(at, -side*(.083+col*.087))
				_chair()
				if row == 0 and col == 2 and side < 0:
					_sax()
				elif row == 2 and col == 0:
					_tuba()
				elif row == 2 and col == 2:
					_bass()
				elif (row+col)%2 == 1:
					_trumpet()
				else:
					_flute()
				_zone()
				if col != 2 or row > 0:
					_stand(Vector3(x+side*.235,y,z+.479),false)
	_stand(Vector3(0,.012,-4.33), true)


func _chair() -> void:
	for s: float in [-1, 1]:
		for d: float in [-1, 1]:
			_beam(Vector3(.241*s,0,.223*d),Vector3(.197*s,.48,.18*d),.039,METAL)
		_beam(Vector3(.191*s,.464,-.204),Vector3(.191*s,.916,-.265),.034,METAL)
	_s.box(Vector3(0,.456,0),Vector3(.513,.064,.461),Color("aa6b37"))
	_s.box(Vector3(0,.859,-.237),Vector3(.543,.277,.061),Color("ce944c"))
	for s: float in [-1,1]:
		_d.box(Vector3(s*.19,.86,-.199),Vector3(.029,.028,.017),INK)


func _stand(at: Vector3, conductor: bool) -> void:
	_zone(at, 0 if conductor else PI)
	var y := 1.142 if conductor else .934
	var w := 1.024 if conductor else .526
	var h := .563 if conductor else .373
	_pipe(Vector3.ZERO,Vector3.UP*.065,.24,.154,INK)
	_pipe(Vector3.UP*.059,Vector3.UP*y,.037,.026,METAL)
	_pipe(Vector3.UP*.571,Vector3.UP*.647,.056,.056,INK)
	_s.frame = _s.frame * Transform3D(Basis(Vector3.RIGHT, -1.083 if conductor else -.524), Vector3.UP*y)
	_d.frame = _s.frame
	_s.box(Vector3.ZERO,Vector3(w,h,.043),INK)
	_s.panel(0,0,.029,w-.026,h-.029, METAL)
	_s.box(Vector3(0,-h/2,.053),Vector3(w+.008,.032,.073),METAL)
	for s: float in [-1,1]:
		var page := s*w*.214
		_d.panel(page,0,.037,w*.419,h*.856,PAPER)
		if not conductor:
			for row in 4:
				_d.panel(page,(row-1.5)*.061,.041,w*.35,.014,METAL)
			continue
		for row in 2:
			var center := (row-.5)*.209
			for k in 5:
				_d.panel(page,center+(k-2)*.019,.042,w*.349,.007,INK)
			for k in 8:
				var x := page-.148+k*.041
				var height := center+.009*((k*7+row*3)%8-4)
				_d.box(Vector3(x,height,.049),Vector3(.024,.017,.007),INK)
				_d.panel(x+.009,height+.032,.051,.006,.067,INK)
	if conductor:
		_beam(Vector3(.32,-.167,.109),Vector3(.487,.206,.068),.018,RED)
	_zone()


func _flute() -> void:
	var a := Vector3(-.324,.519,-.104)
	var b := Vector3(.324,.519,.126)
	_pipe(a,b,.032,.032,Color("5bada6"))
	for i in 7:
		var p := a.lerp(b,.12+i*.11)
		_d.box(p+Vector3.UP*.03,Vector3(.03,.024,.052),PAPER)


func _trumpet() -> void:
	var tint := BRASS
	var start := Vector3(.011,.644,-.161)
	var corner := Vector3(.011,.644,.214)
	_pipe(start,corner,.032,.036,tint)
	_pipe(corner,corner+Vector3.BACK*.15,.036,.147,tint,12)
	_pipe(corner+Vector3.BACK*.149,corner+Vector3.BACK*.155,.132,.132,Color("844724"),12)
	_pipe(Vector3(-.046,.512,-.142),Vector3(-.046,.512,.169),.025,.025,tint)
	for i in 3:
		var p := Vector3(-.041,.513,-.082+i*.078)
		_pipe(p,p+Vector3.UP*.194,.034,.034,tint)
		_d.box(p+Vector3.UP*.211,Vector3(.061,.022,.058),PAPER)


func _bass() -> void:
	var finish := Color("318678")
	_ball(Vector3(0,.715,.025),Vector3(.328,.25,.123),finish)
	_ball(Vector3(0,1.023,.025),Vector3(.25,.276,.102),finish)
	_beam(Vector3(0,.75,.093),Vector3(.181,1.891,.048),.095,OAK)
	_ball(Vector3(.183,1.947,.051),Vector3(.104,.121,.086),finish)
	_d.box(Vector3(0,.759,.162),Vector3(.194,.055,.046),INK)
	for side: float in [-1,1]:
		_beam(Vector3(side*.033,.779,.174),Vector3(.164+side*.033,1.87,.107),.012,PAPER)
		for i in 2:
			_d.box(Vector3(.19+side*.109,1.855+i*.104,.046),Vector3(.087,.046,.067),BRASS)


func _tuba() -> void:
	for i in 2:
		var margin := i*.101
		var x := .296-margin
		var bottom := .563+margin
		_pipe(Vector3(-x,bottom,0),Vector3(x,bottom,0),.071,.071,BRASS)
		for s: float in [-1,1]:
			_pipe(Vector3(x*s,bottom-.048,0),Vector3(x*s,1.392-margin,0),.067,.064,BRASS)
		_pipe(Vector3(-x,1.36-margin,0),Vector3(x,1.36-margin,0),.059,.059,BRASS)
	for i in 3:
		var x := (i-1)*.13
		_pipe(Vector3(x,.756,.1),Vector3(x,1.119,.1),.054,.054,Color("e6a141"))
		_d.box(Vector3(x,1.133,.1),Vector3(.092,.031,.083),PAPER)
	var p := Vector3(.295,1.34,0)
	var axis := Vector3(-.117,.964,.237).normalized()
	_pipe(p,p+axis*.47,.091,.196,BRASS,12)
	_pipe(p+axis*.458,p+axis*.75,.192,.398,BRASS,14)
	_pipe(p+axis*.737,p+axis*.804,.427,.434,Color("ffe486"),14)
	_pipe(p+axis*.801,p+axis*.812,.375,.375,Color("ad6530"),14)


# The hall shot uses the same instrument as the first chair.
func solo(parent: Node3D, paint: Material) -> void:
	_d = Batch.new()
	_d.frame = Transform3D(Basis.IDENTITY,Vector3.DOWN*.487)
	_sax()
	_d.bake(parent,"Solo",paint,0)


func _sax() -> void:
	# Bent neck, hooked bow, lilac palm keys and a broad upturned bell.
	var path := [
		Vector3(-.343,1.58,.037), Vector3(-.225,1.61,.034), Vector3(-.184,1.807,.024),
		Vector3(-.113,1.886,.024), Vector3(-.039,1.857,.024), Vector3(-.016,1.724,.024),
		Vector3(-.164,.769,.045), Vector3(-.131,.632,.069), Vector3(-.035,.591,.086),
		Vector3(.079,.632,.101), Vector3(.151,.761,.122), Vector3(.168,.936,.125)]
	var widths := [.026,.037,.046,.056,.064,.067,.093,.104,.106,.107,.104,.112]
	for i in range(1,path.size()):
		var a: Vector3 = path[i-1]
		var b: Vector3 = path[i]
		var overlap := (b-a).normalized()*.019
		_pipe(a-overlap,b+overlap,widths[i-1],widths[i],INK if i == 1 else AQUA)
	var bell := Vector3(.168,.924,.125)
	var axis := Vector3(.419,.792,.447).normalized()
	var rim := bell+axis*.257
	_pipe(bell,rim,.107,.201,AQUA,14)
	_pipe(rim-axis*.021,rim+axis*.016,.223,.224,Color("b2f1dd"),14)
	_pipe(rim+axis*.012,rim+axis*.026,.186,.186,KEY,14)
	_pipe(rim+axis*.024,rim+axis*.036,.139,.139,INK,14)
	for i in 8:
		var p := Vector3(-.045-i*.018,1.543-i*.099,.111)
		_pipe(p-Vector3.BACK*.024,p+Vector3.BACK*.025,.034,.034,KEY)
		_d.box(p+Vector3.BACK*.029,Vector3(.025,.021,.012),Color("f6a1c3"))
	_ball(Vector3(.067,.709,.189),Vector3(.077,.091,.033),KEY)
	_ball(Vector3(-.126,.647,.157),Vector3(.066,.072,.037),KEY)
