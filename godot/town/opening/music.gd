extends RefCounted
## Music wing. The street entrance is the origin, with the risers to the north.
## One shell and one detail batch, shared with the rest of the school block.
const Batch := preload("res://town/exteriors/batch.gd")
const WALL := Color("e8bda9")
const CAP := Color("846882")
const PLUM := Color("693e64")
const PIER := Color("b99bbc")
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
var _lights: Node
var _base: Transform3D


func build(shell: RefCounted, detail: RefCounted, lights: Node, lot: Dictionary) -> void:
	_s = shell as Batch
	_d = detail as Batch
	_lights = lights
	_base = _s.frame
	var height: float = lot.height
	_facade(10, height, [Rect2(-4.19, 1.06, 2.6, 1.64), Rect2(1.59, 1.06, 2.6, 1.64)], 0)
	_s.box(Vector3(0, 2.71, .36), Vector3(2.65, .19, .89), PLUM)
	_s.box(Vector3(0, 2.88, .38), Vector3(2.74, .15, .96), PIER)
	_s.lettering("MUSIC", Vector3(0, 3.47, .056), 2.22, .45, PLUM)
	_zone(Vector3(-5, 0, -5.5), -PI/2)
	_facade(11, height, [Rect2(-4.78, 1.22, 3.08, 1.97)], 3.1)
	_zone(Vector3(5, 0, -5.5), PI/2)
	_facade(11, height, [Rect2(-4.4, 1.13, 3.25, 1.82), Rect2(1.11, 1.13, 3.25, 1.82)])
	_zone(Vector3(0, 0, -11), PI)
	_facade(10, height, [Rect2(2.96, 1.42, 1.52, 1.78)])
	_zone()
	_floor()
	_hall()
	_decor()
	_ensemble()
	_zone()


func _zone(origin := Vector3.ZERO, yaw := 0.0) -> void:
	_s.frame = _base * Transform3D(Basis(Vector3.UP, yaw), origin)
	_d.frame = _s.frame


# Exterior and interior faces are clipped separately. The reveals close
# the 12 cm gap around each pane without putting a wall behind the glass.
func _facade(width: float, height: float, panes: Array, door := INF) -> void:
	var holes := panes.duplicate()
	if door != INF:
		var half := 1.0 if door == 0 else 1.1
		holes.append(Rect2(door-half, 0, half*2, 2.5))
		for side: float in [-1, 1]:
			_s.box(Vector3(door+side*(half+.048), 1.25, -.06), Vector3(.096, 2.5, .244), NAVY)
		_s.box(Vector3(door, 2.555, -.06), Vector3(half*2+.26, .11, .27), NAVY)
	for opening: Rect2 in panes:
		var c := opening.get_center()
		_lights.clear(_s.frame, c.x, c.y, opening.size.x, opening.size.y, -.06)
		_surround(opening, false)
	var outer := _s.frame
	var interior := outer * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -.12))
	_s.frame = interior
	var inside: Array[Rect2] = []
	for hole: Rect2 in holes:
		inside.append(Rect2(-hole.end.x, hole.position.y, hole.size.x, hole.size.y))
	_s.pierced(0, 1.96, 0, width-.24, 3.92, ORANGE, inside)
	_s.pierced(0, .108, .018, width-.24, .216, BASE, inside)
	_d.frame = interior
	for i in range(1,16):
		var x := (float(i) / 16 - .5) * (width-.24)
		_d.pierced(x, 2.065, .006, .024, 3.69, Color("b46436"), inside)
	_s.frame = outer
	_d.frame = outer
	for side: float in [-1, 1]:
		var x := side * width * .224
		var w := width * .37
		var upper := Rect2(x-w/2, 4.39, w, 1.19)
		holes.append(upper)
		_lights.recess(outer, x, 4.985, w, 1.19, -.055, .74)
		_surround(upper, true)
	_s.pierced(0, height/2, 0, width, height, WALL, holes)
	_s.pierced(0, .155, .025, width, .31, Color("a57977"), holes)
	_s.panel(0, 3.995, .042, width, .186, PIER)
	_s.panel(0, height-.123, .035, width, .246, CAP)


func _surround(hole: Rect2, upper: bool) -> void:
	var c := hole.get_center()
	var w := hole.size.x
	var h := hole.size.y
	for side: float in [-1, 1]:
		_s.box(Vector3(c.x + side * (w+.096)/2, c.y, -.055), Vector3(.096, h, .212), PLUM)
		_s.box(Vector3(c.x, c.y + side*(h+.095)/2, -.055), Vector3(w+.192, .095, .212), PLUM)
	_s.box(Vector3(c.x, hole.position.y-.149, .04), Vector3(w+.34, .108, .245), PIER)
	var count := maxi(2, roundi(w/.79))
	for i in range(1, count):
		_s.box(Vector3(hole.position.x+w*i/count, c.y, -.059), Vector3(.059, h, .093), PLUM)
	_s.box(Vector3(c.x, c.y+h*.115, -.06), Vector3(w, .063, .116), PLUM)
	if upper:
		_s.box(Vector3(c.x, hole.end.y+.152, .026), Vector3(w+.29, .114, .126), PIER)


func _floor() -> void:
	# Only one skin per tile. Recessed blue joints show in the gaps.
	_s.box(Vector3(0, 3.98, -5.5), Vector3(9.82, .12, 10.82), Color("ffe0a2"))
	_s.frame = _base * Transform3D(Basis(Vector3.RIGHT,-PI/2), Vector3.ZERO)
	_s.panel(0, 5.5, .004, 9.84, 10.84, NAVY)
	for i in 14:
		for j in 15:
			var tint := TILE.lightened(.041 * ((i+j)%2))
			_s.panel((i-6.5)*.70, .10+(j+.5)*.72, .012, .683, .703, tint)
	_zone()
	for x: float in [-3.4, 0, 3.4]:
		for z: float in [-5.39, -8.99]:
			_s.box(Vector3(x, 3.857, z), Vector3(.53, .126, 2.54), METAL)
			_s.box(Vector3(x, 3.773, z), Vector3(.447, .042, 2.39), PAPER)


func _hall() -> void:
	# The west fire exit has one leaf parked against the south return.
	_s.box(Vector3(-4.924, 1.25, -2.975), Vector3(.088, 2.5, 1.05), NAVY)
	_s.box(Vector3(-4.306, 1.25, -1.346), Vector3(1.13, 2.5, .092), NAVY)
	_d.box(Vector3(-4.83, 1.02, -2.975), Vector3(.10, .078, .85), METAL)
	_d.box(Vector3(-4.306, 1.02, -1.45), Vector3(.9, .078, .116), METAL)
	_passage(-3.05, 3.66)
	for z: float in [-1.83, -2.97]:
		_s.box(Vector3(-3.05, 3.053, z), Vector3(3.21, .094, .44), Color("ffda80"))
	_zone(Vector3(-3.06, 0, -3.50))
	_notice(-.84, 1.79, .029, .907, 1.12, Color("b6d09c"), 2)
	_notice(.53, 2.22, .028, .81, .98, Color("ece2a8"), 0)
	_notice(.64, 1.24, .028, .986, .72, Color("cf89a0"), 1)
	_zone(Vector3(-2.40, 0, -1.30), PI)
	_notice(.418, 1.49, .02, .67, 1.42, Color("efbc86"), 3)
	_notice(-.633, 2.04, .018, .74, .92, PAPER, 4)
	_zone()


func _passage(x: float, length: float) -> void:
	for z: float in [-1.24, -3.56]:
		_s.box(Vector3(x, 1.55, z), Vector3(length, 3.1, .12), Color("ea7b32"))
		_s.box(Vector3(x, .085, z), Vector3(length - .002, .17, .164), BASE)
	_s.box(Vector3(x, 3.18, -2.4), Vector3(length, .16, 2.45), ORANGE)


# The hall shot starts back in the band room, where you walk in from the
# street. These walls carry the hall on past the lens, for that shot alone.
func hall_end(parent: Node3D, paint: Material) -> void:
	_s = Batch.new()
	_passage(.09, 2.62)
	_s.bake(parent, "Hall end", paint, 0)


func _decor() -> void:
	# A pair of framed instruments and the pinboard behind the back row.
	_zone(Vector3(0, 0, -10.88))
	_s.box(Vector3(2.526, 2.35, .069), Vector3(3.62, 1.91, .138), Color("981f27"))
	_s.panel(2.526, 2.35, .151, 3.37, 1.67, Color("783224"))
	_notice(1.38, 1.97, .172, .51, .57, PAPER, 0)
	_notice(1.62, 2.77, .172, .38, .46, Color("f6cc85"), 1)
	_notice(2.29, 2.15, .172, .67, .9, Color("d69860"), 2)
	_notice(2.72, 2.79, .172, .54, .35, PAPER, 3)
	_notice(3.21, 2.24, .172, .35, .53, PAPER, 4)
	_notice(3.79, 2.66, .172, .53, .79, Color("c7ded4"), 5)
	_notice(3.8, 1.77, .172, .49, .24, Color("ffdb90"), 1)
	for i in 2:
		var x := -.943 + .99*i
		_s.box(Vector3(x, 2.87, .052), Vector3(.87, 1.15, .104), PLUM)
		_s.panel(x, 2.87, .114, .733, 1.01, INK)
		_note(x, 2.84, .136, .74, BRASS if i else PAPER)
	_s.panel(-2.26, 2.66, .044, .94, 1.36, PAPER)
	for i in 3:
		_d.lettering(["A","B","C"][i], Vector3(-2.566,3.0-i*.34,.057), .129, .149, INK)
		_d.panel(-2.129, 3.0-i*.34, .059, .44-i*.084, .21, [AQUA,RED,BRASS][i])
	_zone(Vector3(-4.88, 0, -5.26), PI/2)
	_s.box(Vector3(0, .72, .32), Vector3(2.84, 1.42, .64), INK)
	for i in 4:
		var x := (i-1.5)*.677
		_s.box(Vector3(x, .734, .655), Vector3(.659, 1.24, .03), RED)
		_d.box(Vector3(x+.216, .85, .701), Vector3(.035, .27, .062), BRASS)
	_notice(.298, 1.017, .684, .266, .315, PAPER, 0)
	_s.box(Vector3(-.184, 2.662, .079), Vector3(3.78, 1.56, .158), OAK)
	_s.panel(-.184, 2.662, .167, 3.649, 1.443, Color("f0d197"))
	for y: float in [2.332, 3.005]:
		for i in 5:
			_s.panel(-.184, y+(i-2)*.105, .183, 3.486, .019, INK)
		for i in 4:
			_d.panel(-1.21+i*.887, y, .19, .024, .445, INK)
	_clef(-1.698, 2.98, .213, .78)
	_note(-1.674, 2.30, .211, .497, INK)
	# A brass metronome takes the place of a figurative ornament.
	_s.box(Vector3(.92,1.476,.35), Vector3(.351,.092,.279), OAK)
	_pipe(Vector3(.92,1.522,.35),Vector3(.92,1.96,.35),.162,.056,BRASS,5)
	_beam(Vector3(.919,1.542,.503), Vector3(.753,2.016,.473), .024, INK)
	_zone()


func _notice(x: float, y: float, z: float, w: float, h: float, color: Color, style: int) -> void:
	_d.panel(x, y, z, w+.028, h+.028, INK)
	_d.panel(x, y, z+.008, w, h, color)
	var n := clampi(int(h/.099), 2, 8)
	for i in n:
		var length := w * (.47 + .113 * ((i+style)%4))
		var line := y + h * (.31 - .69*i/n)
		_d.panel(x-.386*w+length/2, line, z+.015, length, h*.036, BASE if i == 0 else INK)
	_d.box(Vector3(x,y+h*.436,z+.024), Vector3(.046,.042,.031), NAVY)


func _note(x: float, y: float, z: float, size: float, color: Color) -> void:
	_d.box(Vector3(x+.097*size,y,z), Vector3(.067*size,.768*size,.025), color)
	_ball(Vector3(x,y-.326*size,z), Vector3(.176,.116,.04)*size, color)
	_beam(Vector3(x+.118*size,y+.373*size,z),Vector3(x+.316*size,y+.249*size,z),.064*size,color)


func _clef(x: float, y: float, z: float, size: float) -> void:
	var path := [Vector2(-.12,-.45),Vector2(-.104,-.535),Vector2(.03,-.527),Vector2(.079,-.423),
			Vector2(-.066,.34),Vector2(-.034,.483),Vector2(.027,.542),Vector2(.082,.436),
			Vector2(.064,.303),Vector2(-.195,-.056),Vector2(-.175,-.219),Vector2(-.06,-.31),
			Vector2(.098,-.276),Vector2(.167,-.137),Vector2(.13,-.008),Vector2(.03,.042),
			Vector2(-.075,-.026),Vector2(-.049,-.135)]
	for i in range(1,path.size()):
		var a: Vector2 = path[i-1]
		var b: Vector2 = path[i]
		_beam(Vector3(x+a.x*size,y+a.y*size,z),Vector3(x+b.x*size,y+b.y*size,z),.047,INK)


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
			_s.box(Vector3(side*2.295,level/2,z),Vector3(3.43,level,1.664),BASE)
			_s.box(Vector3(side*2.295,level+.019,z),Vector3(3.42,.038,1.659),Color("9a4773"))
			for col in 3:
				var x := side * (1.138 + col*1.129)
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
