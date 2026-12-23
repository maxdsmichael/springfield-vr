# Two stores on the skate route. Coordinate origin at the centre of the
# shopfront. All signs, bindings and broadcast charts are original geometry.
extends RefCounted

const INK := Color("21152d")
const NAVY := Color("273059")
const PLUM := Color("572050")
const AMBER := Color("c58139")
const GRAPE := Color("7f3892")
const PURPLE := Color("9755a0")
const PINK := Color("f7a4b6")
const ROSE := Color("c74c79")
const MINT := Color("77d9b6")
const TEAL := Color("266266")
const GREEN := Color("65bf96")
const RED := Color("e23737")
const GOLD := Color("ffbe38")
const CREAM := Color("fff3c5")
const WHITE := Color("f4fcff")
const BLUE := Color("508ac9")
const PEWTER := Color("8dacc1")
const COLORS := [Color("fff5d9"), Color("ffdf24"), Color("16ecd6"), Color("51e652"),
		Color("ee4db9"), Color("ff523f"), Color("456cff")]
const CASES := [Color("843578"),Color("39669c"),Color("675782"),Color("278784"),
		Color("bb643b"),Color("494e92"),Color("3b7793"),Color("458755"),
		Color("a44839"),Color("8b508d"),Color("456978"),Color("665391")]
# What each colour is painted on (docs/materials.md): first the woodwork of both shopfronts and their windows.
# Walls, roofs, letters and the pictures on the tubes stay plain.
const MADE := {PLUM: "painted_wood", TEAL: "painted_wood", ROSE: "painted_wood", MINT: "painted_wood",
		GREEN: "painted_wood", PINK: "painted_wood", CREAM: "painted_wood", INK: "painted_wood",
		Color("91d6ae"): "painted_wood", Color("b1d7b5"): "painted_wood", GOLD: "brass"}
# Behind its two lights the door has a plain green backing.
const MADE_DOOR := {PLUM: "painted_wood", INK: "painted_wood", TEAL: "painted_wood", MINT: "painted_wood",
		GOLD: "brass", Color("9e5932"): "brass"}
const MADE_BRICKS := {Color("673038"): "brick", Color("de7647"): "brick", Color("d78fc2"): "brick"}
const MADE_PIPE := {TEAL: "painted_metal", INK: "iron", Color("626d82"): "iron"}    # and the grate
# The stands in the bookshop window, and the yellow pickets beside it.
const MADE_STANDS := {GOLD: "painted_wood/y", AMBER: "painted_wood/y", Color("e8972c"): "painted_wood",
		Color("b97627"): "painted_wood", CREAM: "card"}
# The gold line along the spine is stamped into the leather.
const MADE_BOOKS := {INK: "leather", RED: "leather", ROSE: "leather", NAVY: "leather", PINK: "leather", BLUE: "leather",
		GRAPE: "leather", AMBER: "leather", PLUM: "leather", GREEN: "leather", GOLD: "leather", CREAM: "paper"}
const MADE_PLATES := {CREAM: "paper", NAVY: "paper", GOLD: "leather"}
# Two of the sets have a wooden case. The others are moulded.
const MADE_SETS := {Color("843578"): "dull_plastic", Color("39669c"): "dull_plastic", Color("675782"): "dull_plastic",
		Color("278784"): "dull_plastic", Color("bb643b"): "mahogany", Color("494e92"): "dull_plastic",
		Color("3b7793"): "dull_plastic", Color("458755"): "dull_plastic", Color("a44839"): "mahogany",
		Color("8b508d"): "dull_plastic", Color("456978"): "dull_plastic", Color("665391"): "dull_plastic",
		INK: "dull_plastic", NAVY: "dull_plastic", PEWTER: "steel"}

const Solids := preload("res://town/exteriors/solids.gd")
const Works := preload("res://town/works/works.gd")    # its mouldings, round plates, screws and sheets
const PANEL := Vector3(.583,.003,0)    # the middle of the controls on the face of a set

var _b: RefCounted
var _d: RefCounted
var _parts: Solids       # what all sets have in common
var _lights: Node
var _cuts: Array[Rect2] = []


func build(shell: RefCounted, detail: RefCounted, lights: Node, lot: Dictionary) -> void:
	_b = shell
	_d = detail
	_lights = lights
	var books := str(lot.id)=="row-15"
	var start: Transform3D = shell.frame
	var saved: Transform3D = detail.frame
	var size: Vector2 = lot.rect.size
	var h: float = lot.height
	for i in 4:
		var axis: Vector3 = [Vector3.BACK,Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT][i]
		var width := size.x if i%2==0 else size.y
		var length := size.y if i%2==0 else size.x
		var base := Vector3.FORWARD*size.y*.5+axis*length*.5
		_b.frame = start*Transform3D(Basis(Vector3.UP.cross(axis),Vector3.UP,axis),base)
		_d.frame = _b.frame
		_cuts.clear()
		if i==0:
			if books:
				_bookshop()
			else:
				_appliances()
		_shell(width,h,books,i==0,books and i==3)
	_made({})      # for the roof, and for the next building: it draws into the same two batches
	_b.frame = start
	_d.frame = start
	_box(0,h-.137,-size.y*.5,size.x,.177,size.y,PLUM if books else NAVY)
	for s: int in [-1,1]:
		_soft(s*size.x*.243,h+.145,-size.y*.61,1.32,.409,1.27,TEAL,.02)
		_soft(s*size.x*.243,h+.373,-size.y*.61,1.41,.064,1.32,PEWTER,.02)
	detail.frame = saved


func _made(table: Dictionary) -> void:
	_b.made = table
	_d.made = table


func _box(x: float, y: float, z: float, w: float, h: float, depth: float, tint: Color) -> void:
	_b.box(Vector3(x,y,z),Vector3(w,h,depth),tint)


# For what stands free of the wall. Its edges catch the light.
func _soft(x: float, y: float, z: float, w: float, h: float, depth: float, tint: Color, edge := .009) -> void:
	_b.edge = edge
	_box(x,y,z,w,h,depth,tint)
	_b.edge = 0.0


# Mitred, with soft edges. The inner half lies a step lower, which nobody can see on the upper floors.
func _frame(x: float, y: float, w: float, h: float, t: float, z: float, color: Color, near := true) -> void:
	var soft := minf(.009,t*.2)
	var low := z-.007 if near else z
	var stops := [color,Vector2(t,0),Vector2(t,z-soft),Vector2(t-soft*.3,z-soft*.3),Vector2(t-soft,z)]
	if near:
		stops.append_array([Vector2(t*.45,z),Vector2(t*.45-.008,low)])
	stops.append_array([Vector2(soft,low),Vector2(soft*.3,low-soft*.3),Vector2(0,low-soft),Vector2.ZERO])
	_b.casing(Rect2(x-w*.5,y-h*.5,w,h),stops)


func _shell(w: float, h: float, books: bool, street: bool, brick: bool) -> void:
	var tint := PURPLE if books else MINT
	if brick:
		# The west return is the red brick corner leading into the purple storefront.
		tint = Color("ac442f")
		_made(MADE_BRICKS)
		for p: Vector2 in [Vector2(3.2,.41), Vector2(4.61,.86), Vector2(4.36,2.15),
				Vector2(2.48,2.51),Vector2(.56,.78),Vector2(-2.95,.55)]:
			_box(p.x,p.y,.012,.395,.132,.024,Color("673038"))
			_soft(p.x,p.y,.029,.369,.106,.016,Color("de7647"),.006)
		_made(MADE_PIPE)
		# A squared pipe of folded sheet, with a shoe at its foot that throws the rain clear of the bricks.
		var section := Array(Solids.plate(Vector2(.114,.106),.024))
		section.reverse()
		var pipe := w*.5-.126
		Works.run(_b,Solids.bend([Vector3(pipe,3.995,.107),Vector3(pipe,.092,.107),Vector3(pipe,.062,.275)],.09,.26),
				Vector3.RIGHT,section,TEAL)
		for y: float in [.23,1.051,2.84]:
			_soft(pipe,y,.092,.147,.065,.176,INK,.012)
			for s: int in [-1,1]:
				Works.head(_d,Vector3(pipe+s*.052,y,.18),Vector3.BACK,.011,Color("626d82"),10)
		# A grated rain inlet at the foot of the brickwork.
		_soft(3.55,.017,.787,1.21,.044,.598,INK)
		for i in 9:
			_soft(3.046+i*.126,.047,.787,.065,.02,.558,Color("626d82"),.006)
	_made(MADE)
	var rim := PLUM if books else TEAL
	var count := floori(w/2.81)
	var step := w/count
	if not books:
		_box(0,4.24,.091,w,.177,.182,TEAL)
		_box(0,4.41,.062,w,.146,.124,CREAM)
	for i in count:
		var x := step*(i+.5)-w*.5
		var rows: Array = [2.17] if books else [2.17,5.91,8.934]
		for y: float in rows:
			if street and y<4:
				continue
			_cuts.append(Rect2(x-.727,y-.933,1.454,1.866))
			_lights.recess(_b.frame,x,y,1.454,1.866,.022,.96)
			_frame(x,y,1.454,1.866,.081,.102,rim,y<4)
			_soft(x,y,.082,.05,1.866,.05,rim)
			_soft(x,y+.216,.087,1.454,.049,.05,rim)
			_soft(x,y-1.085,.091,1.799,.142,.182,PLUM if books else ROSE,.014)
	_made({})      # the wall and its top edge
	_box(0,h-.141,.085,w,.297,.17,rim)
	_box(0,h-.359,.054,w,.13,.108,tint.lightened(.25))
	_b.pierced(0,h*.5,0,w,h,tint,_cuts)


func _case(x: float, low: float, w: float, h: float, back: Color, side: Color) -> void:
	var cy := low+h*.5
	_cuts.append(Rect2(x-w*.5,low,w,h))
	_lights.clear(_b.frame,x,cy,w,h,.027)
	_box(x,cy,-1.466,w+.04,h+.023,.052,back)
	for s: int in [-1,1]:
		_box(x+s*(w*.5+.022),cy,-.72,.044,h,1.44,side)
		_box(x,cy+s*(h*.5+.026),-.72,w+.084,.052,1.44,side)


func _door(x: float, color: Color) -> void:
	# A solid lower rail and a lock stile separate the two green lights.
	_made(MADE_DOOR)
	var panels: Array[Rect2] = []
	for y: float in [1.163,2.678]:
		var ht := 1.314 if y<2 else 1.183
		var hole := Rect2(x-.819,y-ht*.5+.04,1.558,ht-.08)
		_cuts.append(hole)
		panels.append(hole)
		_trim_door(x-.04,y,1.558,ht-.08,color)
	_b.pierced(x,1.718,.042,2.132,3.436,PLUM,panels)
	Works.mould(_d,Vector3(x-.04,.272,.042),Vector2(1.6,.35),0,[PLUM,Vector2.ZERO,Vector2(0,.011),Vector2(-.004,.015),
			Vector2(-.014,.015),Vector2(-.024,.007),Vector2(-.056,.004),Vector2(-.08,.013),Vector2(-9,.013)])
	_lock(Vector3(x+.913,1.759,.042))
	_frame(x,1.733,2.132,3.466,.071,.134,INK)
	for y: float in [.3,1.72,3.1]:
		_d.turn(Vector3(x-1.05,y,.052),Vector3.UP,[GOLD,Vector2(0,-.012),Vector2(.008,-.01),Vector2(.009,0),Vector2(.015,.001),
				Vector2(.015,.075),Vector2(.0135,.077),Vector2(.015,.079),Vector2(.015,.153),Vector2(.009,.154),
				Vector2(.008,.164),Vector2(0,.166)],14)
	_made(MADE)


# A brass plate held by two screws, a round knob on its rose, and the keyhole below it.
func _lock(at: Vector3) -> void:
	var plate := Color("9e5932")
	Works.mould(_d,at,Vector2(.169,.44),.036,[plate,Vector2.ZERO,Vector2(0,.012),Vector2(-.003,.017),Vector2(-.009,.0195),
			Vector2(-.015,.0195),Vector2(-.021,.016),Vector2(-9,.016)],6)
	_d.turn(at+Vector3(0,.05,.015),Vector3.BACK,[GOLD,Vector2(.05,0),Vector2(.05,.005),Vector2(.045,.01),Vector2(.028,.014),
			Vector2(.021,.021),Vector2(.02,.036),Vector2(.027,.046),Vector2(.045,.054),Vector2(.057,.066),Vector2(.062,.081),
			Vector2(.059,.096),Vector2(.047,.108),Vector2(.027,.115),Vector2(0,.117)],28)
	_d.turn(at+Vector3(0,-.108,.015),Vector3.BACK,[GOLD,Vector2(.034,0),Vector2(.034,.003),Vector2(.031,.006),
			Vector2(.025,.007),Vector2(0,.007)],24)
	_d.turn(at+Vector3(0,-.099,.0225),Vector3.BACK,[INK,Vector2(.0095,0),Vector2(0,0)],16)
	_d.face(at+Vector3(-.008,-.126,.0225),at+Vector3(.008,-.126,.0225),at+Vector3(.004,-.1,.0225),INK,at+Vector3(-.004,-.1,.0225))
	for s: int in [-1,1]:
		var spot := at+Vector3(0,s*.186,.016)
		Works.head(_d,spot,Vector3.BACK,.012,GOLD,14)
		Works.stroke(_d,spot+Vector3.BACK*.0098,.6*s+.3,-.0085,.0085,.003,.003,INK)


func _trim_door(x: float, y: float, w: float, h: float, color: Color) -> void:
	_frame(x,y,w,h,.041,.067,INK)
	_lights.clear(_b.frame,x,y,w,h,.081)
	_box(x,y,-.493,w,h,.017,color)
	for s: int in [-1,1]:
		_box(x+s*(w+.024)*.5,y,-.25,.024,h,.50,TEAL)
		_box(x,y+s*(h+.024)*.5,-.25,w,.024,.50,MINT)


func _bookshop() -> void:
	_door(-2.215,GREEN)
	_case(1.05,.99,3.94,2.90,Color("91d6ae"),Color("b1d7b5"))
	_frame(1.05,2.44,3.94,2.90,.092,.127,INK)
	_soft(1.05,.858,.096,4.238,.066,.202,PLUM,.014)
	_made(MADE_BRICKS)
	for p: Vector2 in [Vector2(-.682,.489),Vector2(3.482,2.328),Vector2(-3.75,.896),Vector2(-3.637,3.92)]:
		for i in 2:
			var x := p.x+.138*i
			var y := p.y+.137*i
			_box(x,y,.007,.393,.132,.014,INK)
			_d.box(Vector3(x,y,.017),Vector3(.365,.107,.018),Color("d78fc2"))
	_made(MADE_STANDS)
	# Raised binding stands leave an unobstructed field behind the lettering.
	for i in 3:
		var x := -.106+1.164*i
		_soft(x,1.065,-.695,1.035,.15,.843,GOLD)
		_soft(x,1.34,-.916,.962,.40,.393,Color("e8972c"))
		_cover(x-.23,1.14,-.401,-.095,i*3)
		_cover(x+.228,1.14,-.429,.073,i*3+1)
		_cover(x,1.54,-.806,.145,i*3+2)
		# The price is a card pinned to the front of the stand.
		Works.plate(_d,Vector3(x,1.053,-.2735),Vector2(.301,.121),.009,.012,.003,CREAM)
		_d.lettering(["2.95","SALE","4.50"][i],Vector3(x,1.051,-.2625),.215,.069,INK)
		for s: int in [-1,1]:
			Works.head(_d,Vector3(x+s*.132,1.053,-.2645),Vector3.BACK,.0075,AMBER,12)
	_made({})      # the letters are plain
	var saved: Transform3D = _d.frame
	for i in 5:
		var u := i-2.0
		var pos := Vector3(1.05+u*.527,3.227+.069*u-.039*u*u,.046)
		var pose := saved*Transform3D(Basis(Vector3.BACK,.136-u*.145),pos)
		_d.frame = pose
		_d.letters("BOOKS"[i],.535,.687,INK)
		_d.frame = pose.translated_local(Vector3.BACK*.016)
		_d.letters("BOOKS"[i],.467,.611,RED)
	_d.frame = saved
	_made(MADE_STANDS)
	for h: float in [.381,1.157]:
		_soft(4.955,h,-.288,1.89,.136,.059,Color("b97627"))
	var picket := _picket()
	for i in 7:
		picket.stamp(_d,Transform3D(Basis.IDENTITY,Vector3(4.145+i*.27,0,-.269)))


# One sawn board: a point at the top, soft edges all round, and a nail at each rail.
func _picket() -> Solids:
	var out := Solids.new()
	out.made = MADE_STANDS
	var outline := PackedVector2Array()
	for p: Vector2 in [Vector2(.13,0),Vector2(.13,1.492),Vector2(0,1.7),Vector2(-.13,1.492),Vector2(-.13,0)]:
		outline.append_array([p,p])    # twice, so that the corner stays
	out.raise(outline,Vector2(.13,1.492),[GOLD,Vector2(1,0),Vector2(.06,0),Vector2(.018,.002),Vector2(0,.008),Vector2(0,.1),
			Vector2(.018,.106),Vector2(.06,.108),Vector2(1,.108)])
	for y: float in [.381,1.157]:
		for s: int in [-1,1]:
			Works.head(out,Vector3(s*.06,y,.107),Vector3.BACK,.009,AMBER,10)
	return out


func _cover(x: float, base: float, z: float, spin: float, index: int) -> void:
	var prev: Transform3D = _d.frame
	var pose := Basis(Vector3.BACK,spin)*Basis(Vector3.RIGHT,-.123)
	var tint: Color = [RED,ROSE,NAVY,PINK,BLUE,GRAPE,AMBER,PLUM,GREEN][index]
	_d.frame = prev*Transform3D(pose,Vector3(x,base+.31,z))
	_d.made = MADE_BOOKS
	# Two boards stand out over the pages, and a round back joins them.
	for z0: float in [-.0595,.061]:
		Works.plate(_d,Vector3(.0105,0,z0),Vector2(.393,.578),.014,.009,.004,tint)
	_d.box(Vector3(.004,0,.0075),Vector3(.378,.55,.111),CREAM)
	var back := []
	for i in 9:
		var a := PI*(.5-i/8.0)
		back.append(Vector2(.004+.024*cos(a),.0665*sin(a)))
	Works.run(_d,PackedVector3Array([Vector3(-.185,-.289,.0078),Vector3(-.185,.289,.0078)]),Vector3.LEFT,
			[Vector2(-.008,.0665)]+back+[Vector2(-.008,-.0665)],tint,.004)
	_d.panel(-.163,0,.077,.016,.551,GOLD)
	_d.made = MADE_PLATES
	_d.panel(.015,.066,.077,.253,.292,CREAM)
	_d.panel(.015,.066,.079,.216,.255,NAVY)
	_d.lettering(["SKY","SEA","SUN"][index%3],Vector3(.015,.064,.081),.19,.102,CREAM)
	_d.panel(.011,-.177,.077,.184,.018,GOLD)
	_d.frame = prev


func _appliances() -> void:
	_case(0,.44,10.55,2.96,PINK,ROSE)
	_frame(0,1.92,10.55,2.96,.161,.198,TEAL)
	_soft(0,.139,.124,10.884,.278,.248,MINT)
	_soft(0,.386,.143,10.945,.092,.312,GREEN,.016)
	for s: int in [-1,1]:
		_soft(s*5.62,1.983,.077,.33,3.965,.154,GREEN)
		_soft(s*5.62,1.983,.159,.22,3.953,.02,MINT)
		_box(s*5.11,1.92,-.943,.121,2.958,.974,ROSE)
		_soft(s*9.177,2.113,.067,.447,4.194,.134,TEAL)
	_door(-7.373,GREEN)
	_cuts.append(Rect2(6.048,.731,2.561,2.537))
	_lights.recess(_b.frame,7.3285,1.9995,2.561,2.537,.026,1.19)
	_frame(7.3285,1.9995,2.561,2.537,.085,.096,TEAL)
	_made({})      # the board is there to be read
	Works.mould(_b,Vector3(7.3285,3.646,0),Vector2(2.943,.444),.045,[PLUM,Vector2.ZERO,Vector2(0,.135),Vector2(-.003,.141),
			Vector2(-.009,.144),Vector2(-.03,.144),Vector2(-.037,.141),Vector2(-.042,.13),Vector2(-9,.13)],6)
	var wall: Transform3D = _d.frame
	_d.frame = wall.translated_local(Vector3(7.3285,3.646,.146))
	_d.letters("RADIO   TV",2.633,.286,CREAM)
	_d.frame = wall
	_made(MADE)
	for row in 2:
		var y := 1.16+1.46*row
		_box(0,y-.661,-.745,10.092,.117,1.283,PLUM)
		_b.moulding(Vector3(-5.05,y-.658,-.1175),10.1,[Vector2(0,.04),Vector2(.033,.04),Vector2(.043,.035),Vector2(.048,.025),
				Vector2(.05,.01),Vector2(.05,-.01),Vector2(.048,-.025),Vector2(.043,-.035),Vector2(.033,-.04),Vector2(0,-.04)],GOLD)
		for column in 6:
			_tube((column-2.5)*1.65,y,column+row*6)


# The moulded case differs in its colour. What all twelve sets share is drawn once and stamped.
func _tube(x: float, y: float, index: int) -> void:
	if not _parts:
		_parts = _set_parts()
	var saved: Transform3D = _d.frame
	var pose := saved*Transform3D(Basis.IDENTITY,Vector3(x,y,-.307))
	_d.frame = pose
	var color: Color = CASES[index]
	_made(MADE_SETS)
	# From the back: the housing of the tube, the shoulder, a dark joint where both halves of the case meet, the front rim.
	_swell(_d,Vector2.ZERO,[color.darkened(.46),Vector4(0,0,-.8925,0),Vector4(.59,.45,-.8925,0),Vector4(.62,.479,-.884,0),
			Vector4(.6305,.4885,-.86,0),Vector4(.6305,.4885,-.49,0),
			color.darkened(.23),Vector4(.692,.511,-.488,0),Vector4(.706,.523,-.481,0),Vector4(.714,.53,-.466,0),
			Vector4(.77,.5655,-.158,0),Vector4(.7755,.5695,-.138,0),Vector4(.774,.568,-.124,0),
			INK,Vector4(.764,.559,-.12,0),Vector4(.764,.559,-.1,0),Vector4(.774,.568,-.096,0),Vector4(.77,.565,-.058,0),
			Vector4(.76,.555,-.034,0),
			color.lightened(.15),Vector4(.762,.557,-.02,0),Vector4(.758,.553,-.004,0),Vector4(.75,.546,.006,0),
			Vector4(.74,.537,.009,0),Vector4(.731,.529,.006,0),Vector4(.727,.525,0,0),
			color,Vector4(.6,.4,0,0),Vector4(0,0,0,0)])
	_parts.stamp(_d)
	Works.mould(_d,PANEL,Vector2(.25,.9),.055,[color.darkened(.27),Vector2(-.004,.008),Vector2(-9,.008)],6)
	for i in 2:
		_d.frame = pose*Transform3D(Basis(Vector3.BACK,.58+index*.31+i*1.6),Vector3(PANEL.x,.37-.236*i,0))
		Works.mould(_d,Vector3.ZERO,Vector2(.043,.148),.0205,[INK,Vector2(0,.093),Vector2(0,.115),Vector2(-.002,.121),
				Vector2(-.006,.125),Vector2(-.012,.1265),Vector2(-9,.1265)],5)
		_d.panel(0,.042,.1275,.008,.04,CREAM)
	_d.frame = pose
	_d.turn(Vector3(PANEL.x,-.039,.008),Vector3.BACK,[PEWTER,Vector2(.038,0),Vector2(.038,.007),Vector2(.035,.011),
			Vector2(.031,.011),RED if index%3 else GREEN,Vector2(.029,.008),Vector2(.029,.024),Vector2(.0265,.033),
			Vector2(.02,.04),Vector2(.011,.044),Vector2(0,.045)],18)
	_made({})      # the picture glows
	_pattern(index)
	_made(MADE)
	_d.frame = saved


# The rubber round the glass, the rim of the panel, both dials, the grille and the feet.
func _set_parts() -> Solids:
	var out := Solids.new()
	out.made = MADE_SETS
	# The bezel follows the bulge of the glass and laps over its edge.
	_swell(out,Vector2(-.139,.003),[INK,Vector4(.592,.512,0,0),Vector4(.593,.513,.032,0),Vector4(.588,.508,.002,.85),
			Vector4(.579,.499,.01,1),Vector4(.567,.488,.012,1),NAVY,Vector4(.556,.477,.009,1),Vector4(.541,.461,.0055,1),
			Vector4(.533,.453,.0035,1),Vector4(.529,.449,-.004,1)])
	Works.mould(out,PANEL,Vector2(.25,.9),.055,[PEWTER,Vector2(.003,0),Vector2(.003,.009),Vector2(.001,.0115),
			Vector2(-.002,.0115),Vector2(-.0045,.0075)],6)
	for i in 2:
		var hub := Vector3(PANEL.x,.37-.236*i,.008)
		out.turn(hub,Vector3.BACK,[INK,Vector2(.102,0),Vector2(.102,.021),Vector2(.1,.026),Vector2(.096,.029),Vector2(.089,.029),
				Vector2(.085,.026),PEWTER,Vector2(.083,.026),Vector2(.081,.078),Vector2(.079,.084),Vector2(.074,.088),
				Vector2(.067,.089),Vector2(.058,.087),Vector2(0,.087)],32)
		for j in 7:
			Works.stroke(out,hub+Vector3.BACK*.001,j*.396+.32-PI*.5,.108,.121,.008,.008,CREAM)
	Works.mould(out,Vector3(PANEL.x,-.302,.008),Vector2(.204,.256),.018,[INK,Vector2.ZERO,Vector2(0,.006),Vector2(-.003,.009),
			Vector2(-.007,.009),Vector2(-.01,.001),Vector2(-9,.001)],4)
	out.edge = .0035
	for k in 8:
		out.box(Vector3(PANEL.x+(k-3.5)*.0225,-.302,.0145),Vector3(.013,.232,.012),PEWTER)
	out.edge = .014
	for s: int in [-1,1]:
		out.box(Vector3(.516*s,-.558,-.384),Vector3(.249,.089,.521),INK)
	return out


# A body with the outline of a picture tube: round corners and slightly bowed sides. Each stop is half its width, half
# its height, z, and how much of the bulge of the glass comes on top of that. A Color paints what follows.
func _swell(b: Solids, center: Vector2, stops: Array) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	for stop: Variant in stops:
		if stop is Color:
			tint = stop
			continue
		var ring := PackedVector3Array()
		for i in 48:
			var d := Vector2.from_angle(TAU*i/48)
			var way := Vector2(signf(d.x)*pow(absf(d.x),.29),signf(d.y)*pow(absf(d.y),.29))
			var p := center+Vector2(stop.x,stop.y)*way
			ring.append(Vector3(p.x,p.y,stop.z+(stop.w*_bulge(way*Vector2(.533,.453)) if stop.w>0.0 else 0.0)))
		rings.append(ring)
		tints.append(tint)
	b.skin(rings,tints)


# How far the glass stands out at this place, seen from its middle.
func _bulge(p: Vector2) -> float:
	var u := p.x/.546
	var v := p.y/.464
	for i in 3:
		u = p.x/(.546*(1-.109*pow(v,4)))
		v = p.y/(.464*(1-.106*pow(u,4)))
	return .058+.067*(1-.49*u*u-.49*v*v)


# Map the colour bars directly onto a convex face. Adjacent patches
# share the exact same sampled edges, including the four rounded corners.
func _tube_point(u: float, v: float) -> Vector3:
	var u2 := u*u
	var v2 := v*v
	return Vector3(-.139+.546*u*(1-.109*v2*v2),.003+.464*v*(1-.106*u2*u2),
			.058+.067*(1-.49*u2-.49*v2))


func _pattern(index: int) -> void:
	var mode := index%3
	var levels := [-1.0,-.781,-.546,-.412,0.0,.427,.798,1.0]
	for j in 7:
		var u := (j-3.5)/3.5
		var next := (j-2.5)/3.5
		for k in 7:
			var y: float = levels[k]
			var top: float = levels[k+1]
			var color: Color = COLORS[j if mode==0 else (6-j+index)%7]
			if k==0:
				color = Color("e4e4eb").darkened(j*.146)
			elif k==1:
				color = [NAVY,WHITE,PLUM,INK,NAVY,INK,PLUM][(j+index)%7]
			elif k==2:
				color = INK if j%2 else COLORS[6-j]
			elif mode==2 and k==6:
				color = WHITE if j%2 else INK
			var on := func(s: float, t: float) -> Vector3: return _tube_point(lerpf(u,next,s),lerpf(y,top,t))
			Works.cloth(_d,2,2,on,color)
			# At night the same patches glow, a little in front of the glass.
			var bias := Vector3.BACK*.0025
			for i in 4:
				var s := i%2*.5
				var t := i/2*.5
				_lights.highlight(_d.frame,on.call(s,t)+bias,on.call(s+.5,t)+bias,on.call(s+.5,t+.5)+bias,on.call(s,t+.5)+bias,color)
