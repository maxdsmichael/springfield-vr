# Walk-in store for the PC street. Local +Z faces the pavement.
# Both counters share one layout so the collision plan stays the same.
# This is the plan of the store, with its shelves and cold cases. A lane is drawn in checkout.gd, what is for sale in goods.gd.
extends RefCounted

const Solids := preload("res://town/exteriors/solids.gd")
const Till := preload("res://town/grocer/register.gd")
const Goods := preload("res://town/opening/goods.gd")
const Checkout := preload("res://town/opening/checkout.gd")

const INK := Goods.INK
const STEEL := Goods.STEEL
const RIM := Goods.RIM
const WALNUT := Goods.WALNUT
const LOUVRE := Color("ddc6a4")
const BRICK := Goods.BRICK
const PEACH := Color("ed8551")
const GOLD := Goods.GOLD
const CREAM := Goods.CREAM
const BLUE := Goods.BLUE
const TEAL := Goods.TEAL
const PINE := Color("c78a52")
const STOCK := Goods.STOCK
# What each colour is painted on (docs/materials.md): the shop itself, its shelves and coolers first.
# Walls, ceiling, roof, the lit sign and everything that glows stay plain.
const MADE := {INK: "painted_metal", TEAL: "painted_metal", BRICK: "painted_metal", GOLD: "painted_metal",
		CREAM: "painted_metal", BLUE: "painted_metal", WALNUT: "painted_metal", LOUVRE: "painted_metal", STEEL: "steel",
		RIM: "steel", Color("ded3a7"): "lino"}
const MADE_MAT := {TEAL: "rubber", INK: "rubber"}
const MADE_STAND := {TEAL: "painted_wood", WALNUT: "pine", PINE: "pine", STEEL: "steel"}
# In the trays, from the street to the back of the shop: the front row, then the one behind it.
const SORTS := [["pears", "apples", "oranges", "aubergines", "peppers", "lemons"],
		["carrots", "grapes", "melons", "bananas", "green apples", "tomatoes"]]
const FRUIT := [Goods.PEAR, Goods.RED, Goods.ORANGE, Goods.AUBERGINE, Goods.PEPPER, GOLD]
const TILT := .16           # how far a tray leans towards the customer

# Large plain shapes go into the two batches of the block. They throw the shadows, and from across the street they are
# enough. The fine things lie just outside them, in batches of their own that are only drawn from nearby.
var _b: RefCounted
var _d: RefCounted
var _goods := Goods.new()
var _lights: Node
var _origin: Transform3D


func build(shell: RefCounted, detail: RefCounted, lights: Node, lot: Dictionary) -> void:
	_b = shell
	_d = detail
	_lights = lights
	_origin = shell.frame
	var prev: Transform3D = detail.frame
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 1
	paint.albedo_color = Color(.99, .99, .99)      # pure white is for what gets wet in the rain (landscape.gd, _twin)
	var windows := lights.get_parent().get_node("Windows")
	_store(lot.rect.size.x * .5, lot.height)
	var till := Checkout.new()
	till.goods = _goods
	for lane in 2:
		_place(-4.22, -2.65-2.59*lane)
		till.lane(lane, shell, lights)
	_goods.b.bake(windows, "Checkouts", paint, 52)
	_goods.b = Solids.new()
	_overhead()
	for i in 2:
		_place(2.04+2.76*i, -4.5)
		_aisle(i)
	_place(7.29, -4.5, -PI/2)
	_produce()
	_place(0, -8.415)
	_chillers()
	_goods.b.bake(windows, "Groceries", paint, 40)
	_made({})      # the next building of the block draws into the same two batches
	shell.frame = _origin
	detail.frame = prev


func _made(table: Dictionary) -> void:
	_b.made = table
	_d.made = table


func _place(x: float, z: float, angle := 0.0) -> void:
	_b.frame = _origin * Transform3D(Basis(Vector3.UP,angle),Vector3(x,0,z))
	_d.frame = _b.frame
	_goods.b.frame = _b.frame


func _box(x: float, y: float, z: float, w: float, h: float, depth: float, tint: Color) -> void:
	_b.box(Vector3(x,y,z),Vector3(w,h,depth),tint)


func _store(edge: float, height: float) -> void:
	_place(0,0)
	var w := edge*2
	_made(MADE)
	_box(0,-.028,-4.5,w,.072,9,Color("ded3a7"))
	_made({})      # the roof
	_box(0,height-.08,-4.5,w,.16,9,INK)
	_made(MADE)
	_box(0,height-.26,-8.93,w,.36,.14,TEAL)
	_box(0,(height-.44)*.5,-8.93,w,height-.44,.14,PEACH)
	for side: int in [-1,1]:
		_box(side*(edge-.07),(height-.16)*.5,-4.43,.14,height-.16,8.86,PEACH)
		_box(side*(edge-.07),height-.32,-4.43,.146,.28,8.868,TEAL)     # its ends stand clear of the wall's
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
	_made({})      # the wall above the windows and the big sign on it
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
	_made(MADE_MAT)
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
	_place(0,0)
	_made(MADE)
	_box(0,3.515,-4.5,15.64,.09,8.76,Color("eda455"))
	for i in 19:
		_box((i-9)*.815,3.461,-4.5,.018,.018,8.72,WALNUT)
	for i in 9:
		_box(0,3.459,-4.5+(i-4)*.97,15.6,.022,.019,WALNUT)
	for at in fixtures():
		_b.box(at,Vector3(2.30,.062,.57),INK)
		_b.box(at-Vector3.UP*.038,Vector3(2.272,.012,.545),Color("cec3ae"))
		_goods.put("lamp",Transform3D(Basis.IDENTITY,at),_lamp,Goods.ALL)


# A rim hangs a little lower than the light, and thin blades end in it. Two catches hold the grid.
func _lamp() -> void:
	var b := _goods.b
	b.made = MADE
	b.frame = Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3.ZERO)      # z looks down
	Checkout.surround(b,Checkout.rect(-1.16,-.295,1.16,.295),.03,.024,-.032,.066,.007,INK)
	for k in 14:
		_blade(b,Vector3((k-6.5)*.156,-.272,.047),Vector3((k-6.5)*.156,.272,.047),.0065,.0145)
	for k in 3:
		_blade(b,Vector3(1.137,(k-1)*.135,.0455),Vector3(-1.137,(k-1)*.135,.0455),.0055,.0175)
	b.edge = .003
	for side: float in [-1.0,1.0]:
		b.box(Vector3(side*.62,-.283,.0665),Vector3(.075,.017,.008),STEEL)
	b.edge = 0.0


# Thinner at its lower edge than at the top.
func _blade(b: Solids, from: Vector3, to: Vector3, half: float, deep: float) -> void:
	var side := from.direction_to(to).cross(Vector3.BACK)*half
	var down := Vector3.BACK*deep
	b.face(from+side,to+side,to+side*.35+down,LOUVRE,from+side*.35+down)
	b.face(to-side,from-side,from-side*.35+down,LOUVRE,to-side*.35+down)
	b.face(from+side*.35+down,to+side*.35+down,to-side*.35+down,LOUVRE,from-side*.35+down)


# --- shelves ----------------------------------------------------------------------------------------

func _aisle(index: int) -> void:
	_b.made = MADE
	_box(0,.09,0,.88,.16,4.16,INK)
	_box(0,.934,0,.08,1.49,4.15,TEAL)
	_box(0,1.693,0,.89,.036,4.17,TEAL)
	var pose: Transform3D = _b.frame
	_goods.put("shelves",Transform3D.IDENTITY,_shelves,Goods.ALL)
	for i in 2:
		_b.frame = pose*Transform3D(Basis(Vector3.UP,PI*(i-.5)),Vector3.ZERO)
		_goods.b.frame = _b.frame
		for row in 4:
			var y := .19+.375*row
			_b.made = MADE
			_box(0,y,.24,4.1,.034,.38,BRICK)
			_b.made = {}
			for j in 6:
				# One product fills a place that is three wide.
				var x := (j-2.5)*.68
				var sort := (i+row*2+index+j)%7
				var h := .305-.026*((j+row*2)%4)
				_goods.put("price tag",Transform3D(Basis.IDENTITY,Vector3(x,y,.4685)),_goods.tag,Goods.ROUND)
				for k in 3:
					var n := k+j*3+row*7+i*5
					_goods.pack(index,sort,h,Transform3D(Basis(Vector3.UP,.045*sin(n*2.3)),Vector3(x+(k-1)*.214,y+.023,.4215+.006*sin(n*4.1))))
				# More of the same in the dark behind them.
				_box(x,y+.02+h*.42,.1,.6,h*.84,.09,(STOCK[sort] as Color).darkened(.4))
	_b.frame = pose
	_goods.b.frame = pose
	for i in 2:
		_goods.poster(index,Transform3D(Basis(Vector3.UP,i*PI),Vector3.ZERO)*Transform3D(Basis.IDENTITY,Vector3(0,.524,2.109)))


# Sheet steel on slotted posts, with a rail for the prices along every shelf.
func _shelves() -> void:
	var b := _goods.b
	b.made = MADE
	Checkout.pad(b,Vector3(-.452,.008,-2.09),Vector3(.452,.18,2.09),.02,.004,INK)
	b.edge = .004
	b.box(Vector3(0,.934,0),Vector3(.092,1.5,4.184),TEAL)
	b.edge = 0.0
	Checkout.pad(b,Vector3(-.4635,1.666,-2.11),Vector3(.4635,1.722,2.11),.035,.014,TEAL)
	for i in 2:
		b.frame = Transform3D(Basis(Vector3.UP,PI*(i-.5)),Vector3.ZERO)
		for k in 5:
			var x := (k-2)*.68
			b.edge = .003
			b.box(Vector3(x,.93,.054),Vector3(.032,1.47,.02),STEEL)
			b.edge = 0.0
			for n in 26:
				b.panel(x,.27+n*.054,.0643,.008,.026,INK)
		for row in 4:
			var y := .19+.375*row
			b.edge = .009
			b.box(Vector3(0,y,.252),Vector3(4.14,.046,.413),BRICK)
			b.edge = .0025
			b.box(Vector3(0,y+.0195,.4605),Vector3(4.09,.007,.009),STEEL)
			b.box(Vector3(0,y-.0195,.4605),Vector3(4.09,.007,.009),STEEL)
			b.edge = 0.0
			b.panel(0,y,.4612,4.083,.032,CREAM)
		b.frame = Transform3D(Basis(Vector3.UP,PI*i),Vector3.ZERO)
		Till.slab(b,Vector3(0,.935,2.067),Vector3(.922,1.5,.04),.03,.009,TEAL)
		Checkout.surround(b,Checkout.rect(-.4155,.505,.4155,1.621),.022,.022,2.1055,2.122,.005,RIM)
	b.frame = Transform3D.IDENTITY


# --- fruit and vegetables ---------------------------------------------------------------------------

func _produce() -> void:
	_b.made = MADE_STAND
	_box(0,.39,0,4.17,.66,.93,TEAL)
	_box(0,.8,-.233,4.13,.13,.48,WALNUT)
	_box(0,.995,-.454,4.16,.48,.05,TEAL)
	_goods.put("stand",Transform3D.IDENTITY,_stand,Goods.ALL)
	for col in 6:
		var x := (col-2.5)*.698
		for row in 2:
			# A tray leans on its lower front edge.
			var tray := Transform3D(Basis(Vector3.RIGHT,TILT),Vector3(x,.747+.136*row,.4265-.439*row))
			_goods.put("tray",tray,_tray,Goods.ROUND)
			_goods.card(SORTS[row][col],FRUIT[(col+row*2)%6],tray*Transform3D(Basis.IDENTITY,Vector3(0,.0585,.0095)))
			_goods.heap(SORTS[row][col],tray*Transform3D(Basis.IDENTITY,Vector3(0,.014,-.2)))


# Joinery: grooved boards between two cheeks, on a plinth that leaves room for the toes.
func _stand() -> void:
	var b := _goods.b
	b.made = MADE_STAND
	Checkout.pad(b,Vector3(-2.075,.008,-.45),Vector3(2.075,.085,.455),.02,.003,WALNUT)
	Checkout.pad(b,Vector3(-2.11,.08,-.49),Vector3(2.11,.747,.49),.035,.011,TEAL)
	Checkout.pad(b,Vector3(-2.12,.628,-.5),Vector3(2.12,.698,.503),.045,.016,WALNUT)
	Checkout.pad(b,Vector3(-2.086,.74,-.489),Vector3(2.086,.8825,.0225),.006,.005,WALNUT)
	Checkout.block(b,Checkout.rect(-2.109,.74,2.109,1.25),[.003,.003,.06,.06],-.4885,-.4195,.012,TEAL)
	for side in 3:
		b.frame = Transform3D(Basis(Vector3.UP,PI*.5*(side-1)),Vector3.ZERO)
		var out := .4904 if side == 1 else 2.1104
		for k in (39 if side == 1 else 9):
			var x := (k-(19 if side == 1 else 4))*.106
			b.panel(x,.356,out,.0045,.525,TEAL.darkened(.45))
			b.panel(x+.0036,.356,out,.0027,.525,TEAL.lightened(.13))
	b.frame = Transform3D.IDENTITY
	for k in 39:
		b.panel((k-19)*.106,1.13,-.4191,.0045,.2,TEAL.darkened(.45))
	for side: float in [-1.0,1.0]:
		b.frame = Transform3D(Basis(Vector3.UP,PI*.5),Vector3(side*2.0985-.011,0,0))
		Checkout.block(b,[Vector2(-.455,.742),Vector2(.424,.742),Vector2(.424,1.105),Vector2(-.012,1.04),Vector2(-.026,.962),
				Vector2(-.455,.884)],[.004,.004,.03,.05,.02,.03],0,.022,.006,WALNUT)
	b.frame = Transform3D.IDENTITY


# One tray. Its origin is the lower front edge, z runs out of the front board.
func _tray() -> void:
	var b := _goods.b
	b.made = MADE_STAND
	Till.slab(b,Vector3(0,.056,-.0095),Vector3(.676,.112,.019),.022,.005,PINE)
	b.edge = .004
	b.box(Vector3(0,.052,-.4075),Vector3(.66,.1,.015),PINE)
	for side: float in [-1.0,1.0]:
		b.box(Vector3(side*.328,.053,-.2075),Vector3(.019,.103,.4),WALNUT)
	b.edge = 0.0
	b.box(Vector3(0,.007,-.2075),Vector3(.65,.014,.4),PINE.darkened(.5))
	for side: float in [-1.0,1.0]:
		for y: float in [.026,.086]:
			b.turn(Vector3(side*.324,y,.0092),Vector3.BACK,[STEEL,Vector2(.0052,0),Vector2(.0042,.0014),Vector2(0,.0019)],10)


# --- the cold wall ----------------------------------------------------------------------------------

func _chillers() -> void:
	_made(MADE)
	_box(0,1.186,-.35,14.40,2.356,.19,TEAL)
	_box(0,.114,.09,14.36,.19,.62,INK)
	_box(0,2.143,.09,14.36,.40,.62,TEAL)
	_goods.put("cold wall",Transform3D.IDENTITY,_cold_wall,Goods.ALL)
	for bay in 6:
		var x := (bay-2.5)*2.4
		_b.made = MADE
		_box(x,1.052,-.238,2.37,1.733,.032,BLUE)
		_goods.put("bay",Transform3D(Basis.IDENTITY,Vector3(x,0,0)),_bay,Goods.ALL)
		_d.made = {}      # the headings are there to be read
		_d.lettering(["DAIRY","JUICE","BUTTER","YOGURT","ICE CREAM","FROZEN"][bay],Vector3(x,2.143,.4505),1.944,.218,TEAL)
		for row in 4:
			var y := .242+row*.412
			_b.made = MADE
			_box(x,y,.05,2.3,.03,.52,RIM)
			_b.made = {}
			for group in 3:
				# Three, three and two of a kind.
				var sort := (bay+row+group)%7
				var h := .314-.037*((bay+row+group)%3)
				var from := group*3
				var to := mini(from+2,7)
				var middle := x+.282*((from+to)*.5-3.5)
				_goods.put("price tag",Transform3D(Basis.IDENTITY,Vector3(middle,y,.3465)),_goods.tag,Goods.ROUND)
				for i in range(from,to+1):
					_goods.chilled(bay,sort,h,Transform3D(Basis.IDENTITY,Vector3(x+.282*(i-3.5),y+.02,.255+.004*sin(i*3.3+row))))
				_box(middle,y+.02+h*.42,-.13,.24+.282*(to-from),h*.84,.1,(STOCK[sort] as Color).darkened(.35))
		_lights.clear(_b.frame,x,1.072,2.336,1.7,.376,false)


# What runs from one end to the other, with the posts between the bays.
func _cold_wall() -> void:
	var b := _goods.b
	b.made = MADE
	Checkout.pad(b,Vector3(-7.2,.008,-.255),Vector3(7.2,.22,.437),.025,.008,INK)
	Checkout.pad(b,Vector3(-7.206,.158,-.255),Vector3(7.206,.2,.452),.03,.011,STEEL)
	Checkout.pad(b,Vector3(-7.2,1.924,-.255),Vector3(7.2,2.363,.4335),.03,.024,TEAL)
	for i in 5:
		Checkout.pad(b,Vector3((i-2)*2.4-.0305,.2195,-.247),Vector3((i-2)*2.4+.0305,1.9245,.425),.012,.002,STEEL)
	for side: float in [-1.0,1.0]:
		Checkout.pad(b,Vector3(side*7.171-.029,.2195,-.255),Vector3(side*7.171+.029,1.9245,.4235),.02,.002,STEEL)


func _bay() -> void:
	var b := _goods.b
	b.made = MADE
	# The warm air comes out below.
	for row in 3:
		for k in 11:
			b.panel((k-5)*.205,.046+row*.036,.4374,.178,.015,INK.darkened(.6))
			b.panel((k-5)*.205,.0365+row*.036,.4376,.178,.003,INK.lightened(.3))
	for row in 4:
		var y := .242+row*.412
		b.edge = .005
		b.box(Vector3(0,y,.061),Vector3(2.324,.039,.553),RIM)
		b.edge = .002
		b.box(Vector3(0,y+.0175,.341),Vector3(2.31,.006,.008),STEEL)
		b.box(Vector3(0,y-.0175,.341),Vector3(2.31,.006,.008),STEEL)
		b.edge = 0.0
		b.panel(0,y,.3402,2.31,.03,CREAM)
	b.panel(0,1.07,.374,.02,1.7,INK)
	for side: float in [-1.0,1.0]:
		_door(b,side)
	b.made = {}
	Till.slab(b,Vector3(0,2.145,.4325),Vector3(2.336,.329,.0165),.05,.006,CREAM)
	Till.border(b,Vector3(0,2.145,.4492),Vector2(2.296,.289),.036,.006,TEAL)


# A door is a frame round a pane, with a seal of black rubber. It turns on the post and is pulled at the middle.
func _door(b: Solids, side: float) -> void:
	var left := .004 if side > 0.0 else -1.166
	var right := left+1.162
	Checkout.surround(b,Checkout.rect(left,.2255,right,1.9185),.03,.046,.37,.4025,.007,RIM)
	Checkout.surround(b,Checkout.rect(left+.045,.2705,right-.045,1.8735),.016,.012,.368,.386,.004,INK)
	b.pipe(Solids.bend([Vector3(side*.028,.871,.4),Vector3(side*.034,.871,.437),Vector3(side*.066,.915,.449),
			Vector3(side*.066,1.299,.449),Vector3(side*.034,1.343,.437),Vector3(side*.028,1.343,.4)],[.018,.05,.05,.018],.3),.0115,.0115,STEEL,12)
	for y: float in [.871,1.343]:
		b.turn(Vector3(side*.028,y,.402),Vector3.BACK,[STEEL,Vector2(.0185,0),Vector2(.0185,.003),Vector2(.0155,.0065),Vector2(.0115,.0075)],14)
	for y: float in [.29,1.854]:
		b.turn(Vector3(side*1.1595,y-.03,.4045),Vector3.UP,[STEEL,Vector2(0,0),Vector2(.0095,0),Vector2(.0105,.002),Vector2(.0105,.058),
				Vector2(.0095,.06),Vector2(0,.06)],10)
