# The tavern and the music shop on Walnut Street. Local +Z faces the curb.
extends RefCounted

const Batch := preload("res://town/exteriors/batch.gd")
const WOOD := Color("723b77")
const EDGE := Color("361e40")
const STONE := Color("e2ae99")
const MORTAR := Color("b17a68")
const RED := Color("ed2d34")
const COPPER := Color("c65832")

var wall: Batch
var trim: Batch
var lamps: Node


func build(shell: Batch, detail: Batch, lights: Node, w: float, music: bool) -> void:
	wall = shell
	trim = detail
	lamps = lights
	if music:
		_music(w)
		return
	# The wider west end houses the existing office and bathroom.
	var east := 4.865
	var west := east - w
	var run := -4.76 - west
	_service_wall(west + run/2,run)
	for s: float in [-1,1]:
		var end := 4.76 if s < 0 else east
		# The room origin is 4.8 m west of the doorway. These two cuts
		# match the south wall openings over the booths in rooms/moes.
		var x := s * 2.1
		var hole := Rect2(x - .94, 1.21, 1.88, 1.04)
		var center := s * (end + .994) / 2
		wall.pierced(center, 1.41, .035, end - .994, 2.82, STONE, [hole])
		wall.box(Vector3(center, 2.975, -.025), Vector3(end - .994, .31, .12), STONE)
		var corner := Vector3(s * end, 0, .035)
		var back := Vector3.FORWARD * (.012 if s < 0 else .053)
		var high := Vector3.UP * 2.82
		if s < 0:
			wall.face(corner, corner + high, corner + high + back, STONE, corner + back)
		else:
			wall.face(corner, corner + back, corner + back + high, STONE, corner + high)
		wall.box(Vector3(s*(end+1)/2,.128,.044),Vector3(end-1,.232,.065),MORTAR)
		_diamonds(x, 1.73, 1.88, 1.04)
		_bricks(s*2.72,.61,s)
		_bricks(s*(1.64 if s < 0 else 3.56),2.69,s)
	wall.box(Vector3(0,2.718,-.025),Vector3(1.988,.824,.12),STONE)
	_parapet()
	wall.box(Vector3(0,2.97,.315),Vector3(2.69,1.21,.22),EDGE)
	wall.panel(0,2.97,.432,2.59,1.11,WOOD)
	trim.panel(0,2.97,.442,2.48,1.0,Color("c18fba"))
	_sign(0,2.97,.46,2.12,.72)
	for x in [-.873,.873]:
		wall.box(Vector3(x,1.15,.01),Vector3(.254,2.30,.165),EDGE)
		trim.box(Vector3(x,1.15,.082),Vector3(.217,2.30,.074),WOOD)
	wall.box(Vector3(0,2.327,.06),Vector3(2.025,.074,.17),EDGE)


func _service_wall(x: float,w: float) -> void:
	# The extra room width ends behind the bottle crates. Treat this as
	# a low utility wing so only the entrance has a shopfront.
	wall.box(Vector3(x,1.64,-.035),Vector3(w,3.28,.116),MORTAR)
	wall.box(Vector3(x,3.27,.033),Vector3(w+.04,.16,.24),EDGE)
	wall.box(Vector3(x,.19,.055),Vector3(w-.02,.36,.10),Color("85545a"))
	var vent := x+1.26
	wall.box(Vector3(vent,2.19,.068),Vector3(1.31,.81,.12),EDGE)
	trim.panel(vent,2.19,.14,1.22,.73,Color("453245"))
	for i in 6:
		trim.box(Vector3(vent,1.885+.118*i,.153),Vector3(1.17,.071,.071),Color("796274"))
	_bricks(x-.85,1.72,-1)
	_bricks(x+.35,.85,1)


func _parapet() -> void:
	# The two outside rafters run all the way to the corners. Vertical
	# mitres keep adjacent boards from overlapping at each joint.
	wall.box(Vector3(.052,4.185,.027),Vector3(9.625,2.16,.32),STONE)
	wall.box(Vector3(.052,5.30,.07),Vector3(9.80,.205,.49),WOOD)
	wall.box(Vector3(.052,3.15,.17),Vector3(9.66,.204,.205),WOOD)
	trim.box(Vector3(.052,3.226,.277),Vector3(9.67,.035,.018),Color("b16b93"))
	var start := Vector3(-4.74,5.15,.292)
	for i in 3:
		var joint := Vector3((i-1)*2.70,3.31,.292)
		var end := Vector3(4.84 if i == 2 else joint.x+1.35,5.15,.292)
		_brace(start,joint)
		_brace(joint,end)
		wall.box(Vector3(joint.x,4.22,.208),Vector3(.23,2.05,.19),WOOD)
		start = end


func _brace(a: Vector3,b: Vector3) -> void:
	var up := Vector3.UP*.126
	var back := Vector3.FORWARD*.12
	wall.face(a-up,b-up,b+up,WOOD,a+up)
	wall.face(a+up,b+up,b+up+back,WOOD,a+up+back)
	wall.face(a-up+back,b-up+back,b-up,EDGE,a-up)


# A small crooked sign built from individual strokes, with the painted returns
# left visible behind the luminous face of each character.
func _sign(x: float,y: float,z: float,w: float,h: float) -> void:
	var glyphs := ["M","O","E","'","S"]
	var root := trim.frame
	for i in glyphs.size():
		var size := h if i != 3 else h*.45
		var dx: float = [-.805,-.282,.17,.435,.73][i]
		var angle: float = [.058,-.056,.041,-.28,-.08][i]
		var center := Vector3(x+dx*w/2,y+(.18 if i==3 else 0),z)
		trim.frame = root * Transform3D(Basis(Vector3.BACK,angle),center)
		for offset in [Vector3(-.017,.02,0),Vector3(.027,-.022,.002)]:
			trim.lettering(glyphs[i],offset,.545,size,EDGE)
		trim.lettering(glyphs[i],Vector3.BACK*.015,.545,size,RED)
		lamps.luminous(trim.frame,glyphs[i],Vector3.BACK*.026,.545,size,Color("ff4945"))
	trim.frame = root


func _bricks(x: float,y: float,s: float) -> void:
	for j in 2:
		var sx := x + .372*s*j
		var sy := y + .14*j
		trim.panel(sx,sy,.059,.408,.13,Color("814338"))
		trim.panel(sx,sy,.067,.367,.096,Color("c07843"))


# Each frame surrounds a real hole. The rails finish at the sides of the
# stiles, so no two front faces overlap in the corners.
func _frame(x: float, y: float, w: float, h: float, rim: float,
		back: float, front: float, paint: Color) -> void:
	var z := (front + back) * 0.5
	for s: float in [-1, 1]:
		wall.box(Vector3(x + s * (w + rim) / 2, y, z), Vector3(rim, h, front - back), paint)
		wall.box(Vector3(x, y + s * (h + rim) / 2, z), Vector3(w + rim * 2, rim, front - back), paint)


func side_light(shell: Batch, detail: Batch, lights: Node, hole: Rect2) -> void:
	wall = shell
	trim = detail
	lamps = lights
	_diamonds(hole.get_center().x, hole.get_center().y, hole.size.x, hole.size.y)


func _diamonds(x: float, y: float, w: float, h: float) -> void:
	_frame(x, y, w, h, .122, -.005, .129, EDGE)
	_frame(x, y, w + .05, h + .05, .078, .129, .162, WOOD)
	trim.box(Vector3(x, y - h/2 - .079, .197), Vector3(w + .278, .076, .07), WOOD)
	# Local zero sits 65 mm outside the room. Place the glass halfway
	# through the 60 mm wall, in the same plane as the generated collider.
	var dx := w / 5
	var dy := h / 4
	var right := Vector3.RIGHT * dx * .5
	var up := Vector3.UP * dy * .5
	var corners := [right, up, -right, -up]
	for j in 4:
		for i in 5:
			var mid := Vector3(x - w/2 + dx*(i+.5), y - h/2 + dy*(j+.5), -.035)
			var green := Color("73b842") if (i + 2*j) % 3 else Color("8ed455")
			green.a = .47
			lamps.facet(wall.frame, mid - up*.88, mid + right*.88, mid + up*.88, green, mid - right*.88)
			# Four ruby corners, a lead border and one green centre tile
			# partition each cell. No stacked glass or night overlay.
			for k in 4:
				var a: Vector3 = corners[k]
				var b: Vector3 = corners[(k + 1) % 4]
				var red := Color("ed5031") if (i + j + k) % 2 else Color("e9412c")
				red.a = .39
				lamps.facet(wall.frame, mid+a, mid+a+b, mid+b, red)
				var p := mid + a
				var q := mid + b
				var r := mid + b*.88
				var t := mid + a*.88
				var lip := Vector3.BACK * .006
				wall.face(p+lip, q+lip, r+lip, EDGE, t+lip)
				wall.face(t-lip, r-lip, q-lip, EDGE, p-lip)
				wall.face(p-lip, q-lip, q+lip, EDGE, p+lip)
				wall.face(r-lip, t-lip, t+lip, Color("70405a"), r+lip)


func _music(w: float) -> void:
	# Let the front wrap slightly beyond the side panels facing the alley.
	# The top trim also clears the flat roof slab at 4.985 m.
	var cuts: Array[Rect2] = [Rect2(-.685, .12, 1.37, 2.325)]
	for s: float in [-1, 1]:
		cuts.append(Rect2(s * 3.29 - 2.18, .596, 4.36, 1.9))
	wall.pierced(0, 2.5, 0, w + .048, 5, COPPER, cuts)
	wall.box(Vector3(0,3.03,.079),Vector3(w+.09,.136,.21),Color("8b3931"))
	wall.box(Vector3(0,4.88,.096),Vector3(w+.12,.16,.23),Color("ffc04f"))
	wall.lettering("KING TOOT'S", Vector3(0,4.235,.06),7.8,.84,EDGE)
	wall.lettering("M U S I C   S T O R E", Vector3(0,3.506,.06),6.6,.39,EDGE)
	for s: float in [-1,1]:
		var x := s*3.29
		_frame(x, 1.546, 4.36, 1.90, .13, -.008, .109, Color("ffba52"))
		_frame(x, 1.546, 4.36, 1.90, .055, .109, .14, EDGE)
		lamps.recess(wall.frame, x, 1.546, 4.36, 1.9, .115, 1.24)
		# The sleeves and hanging records sit behind the shop glass.
		var front := trim.frame
		trim.frame = front.translated_local(Vector3.FORWARD * .39)
		for i in 10:
			var rx := x+(i-4.5)*.428
			var cover := Color.from_hsv(fmod(.142*i+.69*s+1,1),.58,.88)
			trim.panel(rx,.865,.147,.42,.417,cover)
			trim.panel(rx,.931,.155,.33,.039,EDGE)
			trim.panel(rx,.868,.158,.27,.027,Color.WHITE)
		trim.box(Vector3(x,.587,.158),Vector3(4.35,.158,.18),EDGE)
		trim.box(Vector3(x,.648,.254),Vector3(4.34,.032,.012),Color("ffba52"))
		for i in 3:
			var cx := x+(i-1)*1.17
			trim.box(Vector3(cx, 2.404, .157), Vector3(.022, .34, .012), EDGE)
			_disc(Vector3(cx,1.77,.166),.489,EDGE)
			_disc(Vector3(cx,1.77,.174),.161,Color("ffd556") if i != 1 else RED)
			_disc(Vector3(cx,1.77,.181),.032,EDGE)
		trim.frame = front
		var ex := s*4.88
		trim.box(Vector3(ex,4,.055),Vector3(1.39,1.22,.12),Color("f7b83e"))
		trim.panel(ex,4,.136,1.27,1.08,Color("9a3231"))
		_disc(Vector3(ex-.14,3.84,.161),.196,Color("ffe97f"))
		trim.panel(ex+.01,4.09,.168,.093,.56,Color("ffe97f"))
		trim.panel(ex+.15,4.34,.177,.3,.104,Color("ffe97f"))
	_frame(0, 1.2825, 1.37, 2.325, .095, -.008, .179, EDGE)
	lamps.recess(wall.frame, 0, 1.2825, 1.37, 2.325, .173, 1.38)
	# A short stack of amplifiers at the back of the shop entrance.
	for i in 2:
		var y := .285 + .559 * i
		trim.box(Vector3(-.304, y, -.87), Vector3(.81, .543, .456), EDGE)
		for side: float in [-1, 1]:
			var foot := .092 if i == 0 else .016
			trim.box(Vector3(-.304 + side*.292, y - .2715 - foot/2, -.87),
					Vector3(.11, foot, .371), Color("412938"))
		trim.panel(-.304, y-.045, -.633, .735, .37, Color("76576a"))
		trim.panel(-.304, y+.186, -.632, .734, .064, Color("fac365"))
		for knob in 5:
			_disc(Vector3(-.579 + knob*.108, y+.186, -.622), .023, EDGE)
	wall.panel(0,1.58,.19,.84,.29,EDGE)
	trim.lettering("BACK IN 5",Vector3(0,1.58,.20),.74,.17,Color.WHITE)
	trim.box(Vector3(.53,1.14,.233),Vector3(.077,.54,.09),Color("f3cb59"))


func _disc(c: Vector3, r: float, color: Color) -> void:
	for i in 28:
		var a := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/28)
		var b := Vector3.RIGHT.rotated(Vector3.BACK,TAU*(i+1)/28)
		trim.face(c,c+a*r,c+b*r,color)
