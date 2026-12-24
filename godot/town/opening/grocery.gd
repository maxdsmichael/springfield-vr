# Walk-in store for the PC street. Local +Z faces the pavement.
# Both counters share one layout so the collision plan stays the same.
extends RefCounted

const INK := Color("251c30")
const BLACK := Color("101423")
const STEEL := Color("768aab")
const RIM := Color("b6dedd")
const WALNUT := Color("73403d")
const LOUVRE := Color("ddc6a4")
const BRICK := Color("b62e38")
const RED := Color("e44335")
const PEACH := Color("ed8551")
const GOLD := Color("ffbd45")
const CREAM := Color("fff2c4")
const INDIGO := Color("243f86")
const SHADE := Color("182959")
const BLUE := Color("4a88c0")
const TEAL := Color("327270")
const MINT := Color("99daab")
const Stock := preload("res://town/grocer/stock.gd")
# Plain made-up lines. A word goes with a colour, so one product looks the same everywhere.
const BOXES := [["RICE","OATS","PASTA","CRACKERS","TEA","BEANS","BARLEY"],["BRAN","FLAKES","PUFFS","WHEAT","MALT","CORN","CRISPS"]]
const JARS := ["JAM","PLUM","HONEY","OLIVES","BEETS","SAUCE","PICKLES"]
const COLD := ["MILK","JUICE","SALTED","PLAIN","VANILLA","PEAS"]
const PRICES := ["39¢","35¢","29¢","49¢","45¢","25¢"]
const STOCK := [BRICK, BLUE, GOLD, TEAL, Color("994d91"), RED, Color("8aba50")]

var _b: RefCounted
var _d: RefCounted
var _lights: Node
var _origin: Transform3D
var _rng := RandomNumberGenerator.new()
var _made := {}    # each product is drawn once, then copied along its shelf


func build(shell: RefCounted, detail: RefCounted, lights: Node, lot: Dictionary) -> void:
	_b = shell
	_d = detail
	_lights = lights
	_rng.seed = 742   # the film and every visit see the same shelves
	_origin = shell.frame
	var prev: Transform3D = detail.frame
	_store(lot.rect.size.x * .5, lot.height)
	_overhead()
	for lane in 2:
		_place(-4.22, -2.65-2.59*lane)
		_checkout(lane)
	for i in 2:
		_place(2.04+2.76*i, -4.5)
		_aisle(i)
	_place(7.29, -4.5, -PI/2)
	_produce()
	_place(0, -8.415)
	_chillers()
	shell.frame = _origin
	detail.frame = prev


func _place(x: float, z: float, angle := 0.0) -> void:
	_b.frame = _origin * Transform3D(Basis(Vector3.UP,angle),Vector3(x,0,z))
	_d.frame = _b.frame


func _box(x: float, y: float, z: float, w: float, h: float, depth: float, tint: Color) -> void:
	_b.box(Vector3(x,y,z),Vector3(w,h,depth),tint)


func _stroke(a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var dir := a.direction_to(b)
	var x := dir.cross(Vector3.BACK if absf(dir.z)<.94 else Vector3.RIGHT).normalized()
	_d.frame = _b.frame * Transform3D(Basis(x,dir,x.cross(dir)),(a+b)*.5)
	_d.box(Vector3.ZERO,Vector3(width,a.distance_to(b),width),tint)
	_d.frame = _b.frame


# Two radii give the same inexpensive profile for bottles, cartons and lamps.
func _round(at: Vector3, r: float, top: float, h: float, tint: Color, n := 10) -> void:
	var high := at+Vector3.UP*h
	var a := Vector3.BACK
	for k in range(1,n+1):
		var b := Vector3.BACK.rotated(Vector3.UP,k*TAU/n)
		_d.face(at+a*r,at+b*r,high+b*top,tint,high+a*top)
		_d.face(high,high+a*top,high+b*top,tint)
		a = b


func _store(edge: float, height: float) -> void:
	_place(0,0)
	var w := edge*2
	_box(0,-.028,-4.5,w,.072,9,Color("ded3a7"))
	_box(0,height-.08,-4.5,w,.16,9,INK)
	_box(0,height-.26,-8.93,w,.36,.14,TEAL)
	_box(0,(height-.44)*.5,-8.93,w,height-.44,.14,PEACH)
	for side: int in [-1,1]:
		_box(side*(edge-.07),(height-.16)*.5,-4.43,.14,height-.16,8.86,PEACH)
		_box(side*(edge-.07),height-.32,-4.43,.146,.28,8.86,TEAL)
		_box(side*(edge-.15),.217,-4.5,.02,.42,8.72,TEAL)
		_box(side*(edge-.15),2.679,-4.5,.022,.143,8.72,BRICK)
		_box(side*(edge-.15),2.823,-4.5,.022,.071,8.72,GOLD)
		var end := edge-.14
		var middle := side*(end+1)*.5
		_box(middle,.28,-.07,end-1,.56,.14,TEAL)
		_box(middle,.577,-.07,end-1,.034,.14,CREAM)
		_box(middle,2.675,-.07,end-1,.47,.14,TEAL)
		_box(side*1.064,1.517,-.07,.128,1.846,.14,INK)
		_box(side*(end-.125),1.517,-.07,.25,1.846,.14,INK)
		var step := (end-.25-1.128)/4
		for j in 4:
			var x := side*(1.128+step*(j+.5))
			_lights.clear(_b.frame,x,1.517,step,1.846,-.076)
			if j>0:
				_box(side*(1.128+j*step),1.517,-.07,.061,1.846,.137,INK)
		_box(side*(1.128+2*step),2.075,-.039,4*step,.048,.063,STEEL)
		_box(middle,2.516,-.068,end-1.012,.106,.14,GOLD)
		# The two fixed sidelights bracket the two-metre entrance.
		_box(side*1.066,1.22,-.152,.12,2.44,.024,STEEL)
		_box(side*1.065,1.22,.002,.118,2.44,.018,RIM)
	_box(0,2.675,-.07,2,.47,.14,TEAL)
	_d.lettering("OPEN",Vector3(0,2.66,.003),1.02,.235,CREAM)
	_box(0,(height+2.75)*.5,-.084,w-.28,height-3.07,.106,PEACH)
	_box(0,3.17,-.069,w,.32,.13,BRICK)
	_box(0,5.168,-.077,w-.28,1.444,.111,INK)
	_box(0,5.168,-.021,w-.56,1.294,.036,TEAL)
	_b.lettering("SPRINGFIELD GROCERY",Vector3(0,5.168,.003),13.66,1.05,CREAM)
	_lights.luminous(_b.frame,"SPRINGFIELD GROCERY",Vector3(0,5.168,.01),13.66,1.05,CREAM)
	_box(0,height-.305,-.071,w,.29,.134,TEAL)
	# Ceramic mosaic. Keep the asphalt and shop floor at different depths.
	for i in 17:
		_d.box(Vector3(0,.009,-.5-i*.5),Vector3(w-.29,.002,.01),Color("baab96"))
	for i in 31:
		_d.box(Vector3((i-15)*.5,.009,-4.5),Vector3(.01,.0024,8.71),Color("baab96"))
	_box(0,.014,-.682,1.946,.008,1.097,TEAL)
	for i in 11:
		_d.box(Vector3(0,.019,-.215-i*.093),Vector3(1.86,.002,.02),INK)


static func fixtures() -> PackedVector3Array:
	var centers := PackedVector3Array()
	for row in 3:
		for column in 6:
			centers.append(Vector3((column-2.5)*2.445, 3.421, -1.59-row*2.91))
	return centers


func _overhead() -> void:
	# Seat the suspended ceiling inside all four walls. End the T-bars
	# against the plaster so no daylight can flicker along the perimeter.
	_box(0,3.515,-4.5,15.64,.09,8.76,Color("eda455"))
	for i in 19:
		_box((i-9)*.815,3.461,-4.5,.018,.018,8.72,WALNUT)
	for i in 9:
		_box(0,3.459,-4.5+(i-4)*.97,15.6,.022,.019,WALNUT)
	for at in fixtures():
		_b.box(at,Vector3(2.32,.066,.59),INK)
		_b.box(at-Vector3.UP*.038,Vector3(2.272,.012,.545),Color("cec3ae"))
		for k in 14:
			_d.box(at+Vector3((k-6.5)*.156,-.049,0),Vector3(.011,.014,.55),LOUVRE)
		for k in 3:
			_d.box(at+Vector3(0,-.054,(k-1)*.135),Vector3(2.27,.018,.009),LOUVRE)


func _checkout(lane: int) -> void:
	_box(0,.094,0,4.36,.172,1.085,INK)
	_box(0,.469,0,4.48,.579,1.126,RED)
	_box(0,.827,0,4.56,.137,1.2,BLACK)
	_box(0,.907,0,4.56,.023,1.2,RIM)
	_box(0,.927,-.449,4.559,.017,.302,TEAL)
	_box(0,.928,.119,4.49,.019,.812,BLACK)
	for x: float in [-2.247,.318,1.126,2.247]:
		_box(x,.929,.12,.045,.022,.846,RIM)
	for z: float in [-.289,.54]:
		_box(0,.93,z,4.536,.021,.026,RIM)
	# The registered red light sits under a bevelled scanner lid.
	_box(.724,.943,.119,.756,.014,.801,INK)
	_box(.724,.952,.119,.708,.005,.755,Color("806573"))
	_box(.724,.956,.119,.523,.004,.415,Color("431f38"))
	for angle: float in [-.55,0,.55]:
		var radius := Vector3(.215,0,0).rotated(Vector3.UP,angle)
		var center := Vector3(.724,.96,.119)
		_stroke(center-radius,center+radius,.006,Color("ff3342"))
	for k in 9:
		_d.box(Vector3(.722,.958,-.128+k*.006),Vector3(.34,.004,.002),RED)
	# An inset cart grille below the belt stays within the counter footprint.
	for i in 13:
		var x := -2.05+i*.145
		_stroke(Vector3(x,.265,.575),Vector3(x-.052,.72,.575),.014,STEEL)
	for y: float in [.262,.488,.72]:
		_box(-1.205,y,.581,1.887,.023,.02,STEEL)
	_box(-1.206,.726,.584,1.219,.047,.029,BRICK)
	_periodicals(lane)
	_register(lane)


func _register(lane: int) -> void:
	# Wedge-shaped till with a real sloping key bed facing the clerk.
	_box(-.235,1.015,-.3,.8,.158,.54,SHADE)
	_box(-.235,1.133,-.294,.751,.098,.486,INDIGO)
	var a := Vector3(-.58,1.182,-.065)
	var b := Vector3(.119,1.182,-.065)
	var c := Vector3(-.053,1.563,-.065)
	var d := Vector3(-.492,1.563,-.065)
	var back := Vector3.FORWARD*.462
	_b.face(a,b,c,INDIGO,d)
	_b.face(d+back,c+back,b+back,SHADE,a+back)
	_b.face(a,d,d+back,SHADE,a+back)
	_b.face(d,c,c+back,BLUE,d+back)
	_b.face(b,b+back,c+back,INK,c)
	var saved: Transform3D = _d.frame
	var slope := (c-b).normalized()
	_d.frame = saved*Transform3D(Basis(Vector3.FORWARD,slope,Vector3.FORWARD.cross(slope)),b)
	for row in 6:
		for col in 7:
			var key: Color = (RED if row==0 else GOLD) if col==6 else (STEEL if col<3 else RIM)
			_d.box(Vector3(.057+.057*col,.042+row*.055,.009),Vector3(.047,.045,.019),key)
	_d.box(Vector3(.229,.383,.006),Vector3(.412,.042,.012),TEAL)
	_d.frame = saved
	_box(-.409,1.339,-.058,.331,.291,.041,INDIGO)
	_box(-.405,1.432,-.036,.212,.018,.009,INK)
	_box(-.405,1.295,-.024,.187,.264,.012,CREAM)
	_d.lettering("CHECKS",Vector3(-.405,1.39,-.016),.157,.029,INK)
	for i in 4:
		_d.panel(-.412,1.345-i*.039,-.016,.136-(i%3)*.024,.008,WALNUT)
	for s: int in [-1,1]:
		_d.panel(-.405+s*.079,1.419,-.015,.013,.013,STEEL)
	_box(-.2,1.234,-.046,.144,.09,.045,RIM)
	_d.panel(-.2,1.241,-.021,.11,.013,INK)
	_d.panel(-.21,1.217,-.021,.085,.009,STEEL)
	_round(Vector3(-.23,1.562,-.39),.046,.046,.454,INK)
	_box(-.23,2.188,-.39,.33,.35,.33,CREAM)
	_box(-.23,2.358,-.39,.348,.023,.348,BRICK)
	_box(-.23,2.017,-.39,.336,.022,.336,BRICK)
	for i in 4:
		_d.frame = saved*Transform3D(Basis(Vector3.UP,i*PI/2),Vector3(-.23,2.19,-.39))
		_d.lettering(str(4+lane),Vector3(0,0,.171),.265,.248,BRICK)
	_d.frame = saved
	_round(Vector3(1.27,.938,-.05),.025,.025,.537,STEEL)
	_box(1.27,1.439,-.05,.068,.068,.061,INK)
	_box(1.27,1.531,-.05,.31,.166,.10,Color("694266"))
	_box(1.27,1.531,.003,.275,.139,.012,INK)
	_d.panel(1.27,1.531,.011,.252,.104,SHADE)
	var digits := "847.63" if lane==0 else "0.00"
	_d.lettering(digits,Vector3(1.27,1.531,.015),.229,.075,Color("bcffff"))
	_lights.luminous(_b.frame,digits,Vector3(1.27,1.531,.018),.229,.075,Color("bcffff"))


func _periodicals(lane: int) -> void:
	_box(-1.53,1.477,-.49,1.4,1.08,.121,BRICK)
	for side: int in [-1,1]:
		_box(-1.53+side*.683,1.472,-.308,.034,1.061,.242,RED)
	_box(-1.53,2.014,-.358,1.368,.03,.378,RED)
	var titles := ["FRESH","GAMES","FIELDS","MOM","GOAL","LIFE","SCIENCE","BIKES"]
	for i in 4:
		var x := -2.022+i*.33
		var index := i+4*lane
		var cover: Color = [MINT,GOLD,CREAM,Color("ffa8a0")][(i+lane)%4]
		_box(x,1.358,-.323,.285,.418,.212,Color("e3ccad"))
		_d.panel(x,1.358,-.214,.279,.414,cover)
		_d.lettering(titles[index],Vector3(x,1.517,-.21),.242,.067,BRICK if i%2 else INK)
		_d.panel(x,1.46,-.208,.212,.012,INK)
		_d.panel(x,1.343,-.209,.237,.178,STOCK[(index+1)%7])
		_d.face(Vector3(x-.116,1.258,-.205),Vector3(x+.116,1.258,-.205),Vector3(x-.022,1.394,-.205),cover)
		for j in 3:
			_d.panel(x-.009*j,1.225-j*.015,-.206,.201-.018*j,.006,WALNUT)
		# Postcards hung by clips on the higher rail.
		_box(x,1.809,-.377,.174,.179,.115,STOCK[(index+4)%7])
		_box(x,1.905,-.348,.036,.057,.098,INK)
		_d.panel(x,1.841,-.317,.143,.034,CREAM)
		_d.panel(x,1.772,-.316,.048,.05,GOLD)
	_box(-1.53,1.13,-.304,1.334,.038,.251,SHADE)
	for y: float in [1.205,1.373]:
		_box(-1.53,y,-.191,1.338,.014,.017,RIM)
	for j in 5:
		_box(-2.195+j*.3325,1.26,-.194,.012,.244,.019,STEEL)


func _aisle(index: int) -> void:
	_box(0,.096,0,.94,.176,4.22,INK)
	_box(0,.934,0,.092,1.50,4.184,TEAL)
	_box(0,1.693,0,.927,.054,4.22,TEAL)
	var pose: Transform3D = _b.frame
	for i in 2:
		var across := pose*Transform3D(Basis(Vector3.UP,PI*(i-.5)),Vector3.ZERO)
		_b.frame = across
		_d.frame = across
		for row in 4:
			var y := .19+.375*row
			_box(0,y,.252,4.14,.046,.413,BRICK)
			_d.panel(0,y,.461,4.083,.032,CREAM)
			for j in 6:
				var x := (j-2.5)*.68
				_d.panel(x,y,.466,.112,.051,GOLD)
				_facing(x,y+.023,(i+row*2+index+j)%7,(i+j+row*2+index)%4,j+row*2,index)
	_b.frame = pose
	_d.frame = pose
	for i in 2:
		var cap := pose*Transform3D(Basis(Vector3.UP,i*PI),Vector3.ZERO)
		_b.frame = cap
		_d.frame = cap
		_box(0,.935,2.087,.922,1.5,.04,TEAL)
		_d.panel(0,1.063,2.109,.793,1.078,CREAM)
		_d.panel(0,1.465,2.112,.793,.26,BRICK)
		_d.lettering("PANTRY" if index==0 else "CEREAL",Vector3(0,1.465,2.116),.68,.107,CREAM)
		_d.lettering("2 for 1" if index==0 else "SAVE",Vector3(0,.742,2.117),.67,.173,BRICK)
		for j in 3:
			_d.panel((j-1)*.225,1.119,2.115,.184,.311,STOCK[j+index*3])
			_d.panel((j-1)*.225,1.126,2.119,.149,.081,CREAM)
	_b.frame = pose
	_d.frame = pose


# One product across three facings. Shoppers have turned a few, taken others
# and pushed the rest to the back, so no two lengths of shelf repeat.
func _facing(x: float, y: float, line: int, kind: int, step: int, aisle: int) -> void:
	var tint: Color = STOCK[line]
	if kind%2==1:
		var jars := kind==3
		for k in 4 if jars else 5:
			for n in 1 if jars or _rng.randf()>.72 else 2:
				var at := Vector3(x+((k-1.5)*.15 if jars else (k-2)*.124)+_rng.randf_range(-.006,.006),
						y+n*.122,.394+_rng.randf_range(-.03,.012))
				# People leave a jar with its label not quite to the front.
				_set_down("jar" if jars else "tin",line,at,_rng.randf_range(-.35,.35))
		# The next cases stand behind them in the shade.
		_d.box(Vector3(x,y+.1,.2),Vector3(.6,.2,.17),tint.darkened(.5))
		return
	for k in 3:
		if _rng.randf()<.09:
			continue
		var lean := 0.
		if _rng.randf()<.08:
			lean = -.13 if k==2 else .13 if k==0 else 0.
		# A leaning box turns on its lower edge and rests on the one beside it.
		var foot := Vector3(-.09*signf(lean)*(1-cos(lean)),sin(absf(lean))*.09,0)
		var at := Vector3(x+(k-1)*.216,y,.262+_rng.randf_range(-.035,.028))
		_set_down("box %d %d" % [aisle,step%4],line,at+foot,_rng.randf_range(-.075,.075),lean)


func _set_down(kind: String, line: int, at: Vector3, turned: float, lean := 0.) -> void:
	var key := "%s/%d" % [kind,line]
	if not _made.has(key):
		_made[key] = _ware(kind,line)
	_made[key].stamp(_d,Transform3D(Basis(Vector3.UP,turned)*Basis(Vector3.BACK,-lean),at))


func _ware(kind: String, line: int) -> Stock:
	var b := Stock.new()
	var tint: Color = STOCK[line]
	var pale := tint.get_luminance()>.42
	match kind.get_slice(" ",0):
		"box":
			var size := Vector3(.184,.305-.026*int(kind.get_slice(" ",2)),.305)
			b.packet(size,tint)
			b.box(Vector3(0,size.y+.0005,.02),Vector3(.172,.0015,.005),tint.darkened(.45))
			_front(b,size,BOXES[int(kind.get_slice(" ",1))][line],tint,line%3)
		"tin":
			b.tin(.052,.12,tint,12)
			b.band(.03,.052,.0535,CREAM,12)
			b.band(.05,.012,.0545,tint.darkened(.25),12)
		"jar":
			b.jar(.066,.2,tint.lerp(GOLD,.2),CREAM if line%2 else BRICK,14)
			b.band(.036,.076,.0668,CREAM,14)
			b.band(.036,.01,.0674,tint.darkened(.2),14)
			b.wrapped(JARS[line],.08,.0678,.094,.026,INK)
		"carton":
			b.carton(Vector3(.196,.335,.196),tint,Color("f4efe0"))
			b.lettering(COLD[int(kind.get_slice(" ",1))],Vector3(0,.166,.1015),.124,.034,INK)
		"bottle":
			b.bottle(.078,.325,tint.lerp(GOLD,.35),CREAM,14)
			b.band(.055,.09,.0788,CREAM,14)
			b.wrapped("JUICE",.1,.0798,.1,.034,INK)
		"butter":
			b.packet(Vector3(.226,.082,.3),tint.lerp(CREAM,.25),.007)
			b.panel(0,.041,.151,.17,.044,CREAM)
			b.lettering(COLD[2] if line%2 else "BUTTER",Vector3(0,.041,.152),.14,.026,BRICK)
		"yogurt":
			b.tub(.062,.112,Color("f4efe0"),tint)
			b.band(.036,.034,.0585,tint,12)
			b.wrapped(COLD[3],.053,.0594,.062,.018,INDIGO if pale else CREAM)
		"tub":
			b.tub(.116,.168,tint,CREAM,16)
			b.band(.05,.062,.111,CREAM,16)
			b.wrapped(COLD[4],.081,.1122,.15,.034,BRICK)
		"frozen":
			var size := Vector3(.238,.314-.055*(line%3),.13)
			b.packet(size,tint)
			_front(b,size,["PEAS","CORN","FRIES","PIES","BEANS","PIZZA","SPINACH"][line],tint,(line+1)%3)
	# A shelf hides the back and the foot of everything on it. The limit allows for
	# a jar that is turned a little.
	var seen := PackedInt32Array()
	for i in range(0,b._indices.size(),3):
		var normal := (b._normals[b._indices[i]]+b._normals[b._indices[i+1]]+b._normals[b._indices[i+2]])/3
		if normal.z>-.4 and normal.y>-.7:
			seen.append_array(b._indices.slice(i,i+3))
	b._indices = seen
	return b


# Three plain fronts: a name on a card, a sun over a stripe, a slanted flash.
func _front(b: Stock, size: Vector3, name: String, tint: Color, layout: int) -> void:
	var z := size.z*.5+.001
	var w := size.x
	var dark: Color = INK if tint.get_luminance()>.3 else tint.darkened(.45)
	match layout:
		0:
			b.panel(0,.64*size.y,z,w*.84,size.y*.36,CREAM)
			b.lettering(name,Vector3(0,.68*size.y,z+.001),w*.74,size.y*.17,BRICK)
			b.panel(0,.535*size.y,z+.001,w*.5,.006,INK)
			b.panel(0,.2*size.y,z,w*.9,size.y*.1,dark)
		1:
			b.turn(Vector3(0,.64*size.y,z-.001),Vector3.BACK,[GOLD if tint!=GOLD else BRICK,Vector2(w*.33,0),Vector2(w*.33,.002),Vector2(0,.002)],16)
			b.panel(0,.3*size.y,z+.0015,w*.94,size.y*.24,CREAM)
			b.lettering(name,Vector3(0,.3*size.y,z+.0025),w*.8,size.y*.16,dark if tint!=GOLD else INK)
			b.panel(0,.1*size.y,z,w*.6,.007,CREAM)
		2:
			var low := size.y*.2
			var high := size.y*.52
			b.face(Vector3(-w*.47,low,z),Vector3(w*.47,low+size.y*.16,z),Vector3(w*.47,high+size.y*.16,z),CREAM,Vector3(-w*.47,high,z))
			b.face(Vector3(-w*.47,low-.014,z),Vector3(w*.47,low+size.y*.16-.014,z),Vector3(w*.47,low+size.y*.16-.004,z),dark,Vector3(-w*.47,low-.004,z))
			b.lettering(name,Vector3(0,.84*size.y,z),w*.8,size.y*.16,INK if tint.get_luminance()>.3 else CREAM)
			for i in 2:
				b.ball(Vector3((i-.5)*w*.3,.44*size.y+(i-.5)*size.y*.05,z),Vector3(w*.1,w*.1,.002),[BRICK,TEAL][i] if tint!=BRICK else [GOLD,TEAL][i],10,4)


func _produce() -> void:
	_box(0,.377,0,4.22,.738,.98,TEAL)
	_box(0,.813,-.233,4.218,.137,.512,WALNUT)
	_box(0,.995,-.454,4.214,.51,.069,TEAL)
	for col in 6:
		var x := (col-2.5)*.698
		for row in 2:
			var h := .745+.136*row
			var z := .226-.439*row
			_box(x,h+.056,z+.211,.676,.112,.019,Color("c78a52"))
			for s: int in [-1,1]:
				_box(x+s*.328,h+.055,z,.019,.11,.401,WALNUT)
			_box(x,h+.004,z,.65,.01,.41,INK)
			_d.panel(x,h+.059,z+.225,.182,.083,CREAM)
			var kind := (col+row*2)%6
			_d.lettering(Stock.FRUIT[kind].to_upper(),Vector3(x,h+.084,z+.226),.13,.018,BRICK)
			_d.lettering(PRICES[kind],Vector3(x,h+.049,z+.226),.13,.036,INK)


func _chillers() -> void:
	_box(0,1.186,-.35,14.40,2.356,.19,TEAL)
	_box(0,.114,.096,14.40,.212,.682,INK)
	_box(0,2.143,.094,14.40,.438,.679,TEAL)
	for bay in 6:
		var x := (bay-2.5)*2.4
		_box(x,1.052,-.238,2.37,1.733,.032,BLUE)
		_d.panel(x,2.145,.437,2.336,.329,CREAM)
		var aisle: String = ["DAIRY","JUICE","BUTTER","YOGURT","ICE CREAM","FROZEN"][bay]
		_d.lettering(aisle,Vector3(x,2.143,.44),1.944,.218,TEAL)
		if bay>0:
			_box(x-1.2,1.075,.089,.061,1.712,.672,STEEL)
		for row in 4:
			var y := .242+row*.412
			_box(x,y,.061,2.324,.039,.553,RIM)
			# The rows behind are only a dark mass through the glass.
			_box(x,y+.12,-.12,2.2,.2,.15,(STOCK[(bay+row)%7] as Color).darkened(.55))
			for i in 8:
				if _rng.randf()<.07:
					continue
				_chilled(bay,(bay+row+int(i/3.0))%7,Vector3(x+.282*(i-3.5),y+.02,.1+_rng.randf_range(-.035,.03)))
		_lights.clear(_b.frame,x,1.072,2.336,1.7,.376)
		_box(x,1.069,.387,.041,1.708,.051,INK)
		for side: int in [-1,1]:
			_box(x+side*.066,1.107,.421,.028,.472,.046,STEEL)
	for side: int in [-1,1]:
		_box(side*7.171,1.07,.075,.058,1.702,.697,STEEL)


func _chilled(bay: int, line: int, at: Vector3) -> void:
	var turned := _rng.randf_range(-.06,.06)
	match bay:
		0:
			_set_down("carton 0",line,at,turned)
		1:
			if line%2:
				_set_down("carton 1",line,at,turned)
			else:
				_set_down("bottle",line,at,turned*4)
		2:
			for n in _rng.randi_range(1,3):
				_set_down("butter",line,at+Vector3(0,n*.082,0),_rng.randf_range(-.05,.05))
		3:
			for side: float in [-.066,.066]:
				for n in _rng.randi_range(1,2):
					_set_down("yogurt",line,at+Vector3(side,n*.112,.05),turned*4)
		4:
			for n in _rng.randi_range(1,2):
				_set_down("tub",line,at+Vector3(0,n*.168,0),turned*4)
		5:
			_set_down("frozen",line,at,turned)
