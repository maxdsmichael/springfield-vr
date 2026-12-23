# The school and King Toot's draw from the same instrument makers. Use one
# static surface for the displays. The loose alto belongs to the room spec.
extends Node3D

const Solids := preload("res://town/exteriors/solids.gd")
const Band := preload("res://town/opening/band.gd")
const Guitars := preload("res://town/taproom/guitars.gd")
const Winds := Band.Winds
const Strings := Band.Strings
const Drums := Band.Drums
const INK := Color("30243b")
const WOOD := Color("723332")
const MAPLE := Color("de8f53")
const PAPER := Color("ffe8b4")
const GOLD := Color("ffbe4f")
const TIN := Color("8996a6")
const MINT := Color("95d2c2")
const TEAL := Color("166565")
const BLUE := Color("3e6784")
# What each colour is painted on (docs/materials.md). Most colours stand for several things in here, so a prop
# often has a table of its own. The signs, the printed notes and the lamp covers stay plain.
const MADE := {WOOD: "mahogany", MAPLE: "maple", GOLD: "brass", TIN: "steel", Color("a75431"): "mahogany"}
# The steps, the sill, the price cards and the open score.
const MADE_WINDOW := {TEAL: "painted_wood", MINT: "painted_wood", BLUE: "painted_wood", PAPER: "card",
		Color("fff5dc"): "paper"}
const MADE_STAND := {INK: "painted_metal", TIN: "chrome", GOLD: "brass"}
const MADE_BELLOWS := {INK: "linen", PAPER: "linen", WOOD: "linen"}
const MADE_ACCORDION := {Band.RED: "plastic", INK: "plastic", PAPER: "ivory", GOLD: "brass"}
# The glass front of the counter, with the light drawn across it.
const MADE_CASE := {MINT: "glass", Color("d5efe0"): "glass", Color("639e98"): "painted_metal"}
const MADE_COVERS := {BLUE: "card", TEAL: "card", Band.RED: "card", WOOD: "card", MAPLE: "card", PAPER: "card"}
const MADE_TILL := {BLUE: "enamel", INK: "glass", TIN: "steel", PAPER: "dull_plastic", GOLD: "dull_plastic"}
const RIGHT_WALL := Transform3D(Basis(Vector3.UP,-PI/2),Vector3(9,0,0))
const LEFT_WALL := Transform3D(Basis(Vector3.UP,PI/2),Vector3.ZERO)

var _made := {}
var _stock := StaticBody3D.new()
var b := Solids.new()


func setup(lot: Dictionary, paint: Material) -> void:
	position = Vector3(lot.rect.position.x, lot.floor, lot.rect.end.y)
	_stock.collision_layer = Layers.HAND_WORLD | Layers.FURNITURE
	_stock.collision_mask = 0
	add_child(_stock)
	b.made = MADE_WINDOW
	_window()
	b.made = MADE
	_floor()
	_counter()
	_walls()
	b.bake(self, "Instruments and fittings", paint, 42)
	_made.clear()
	b = null


func _put(model: Callable, at: Vector3, yaw := 0., tilt := 0.) -> void:
	if not _made.has(model):
		var item: Solids = model.call()
		var bounds := AABB(item._points[0],Vector3.ZERO)
		for p in item._points:
			bounds = bounds.expand(p)
		_made[model] = [item,bounds]
	var pose := Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,tilt),at)
	_made[model][0].stamp(b,pose)
	# Simple colliders let the player rest the loose sax against a display
	# without baking every valve and string into the physics mesh.
	var bounds: AABB = _made[model][1]
	var block := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = bounds.size.max(Vector3.ONE*.015)
	block.shape = box
	block.transform = b.frame * pose.translated_local(bounds.get_center())
	_stock.add_child(block)


# The window features a gold sax and a turquoise snare. Change the
# finishes on these two copies only, keeping the band's parts intact. Each part
# stays made of what it was: a key in another lacquer is still brass.
static func _finish(item: Solids, colour: Dictionary) -> Solids:
	for i in item._colors.size():
		var original := item._colors[i]
		if colour.has(original):
			item._colors[i] = colour[original]
	return item


static func _gold_sax() -> Solids:
	return _finish(Winds.saxophone(), {Winds.AQUA:Winds.BRASS, Winds.PALE:Winds.SHINE,
			Winds.KEY:Winds.THROAT, Winds.PEARL:Band.PAPER, Winds.TEAL:Winds.VALVE})


static func _blue_snare() -> Solids:
	return _finish(Drums.snare(), {Drums.RED:Color("399fa6")})


func _window() -> void:
	_bass(Vector3(1.37,.39,-.52),.24)
	# Two staggered steps bring the small brass up to the height of the score.
	b.box(Vector3(2.405,.591,-.58),Vector3(.91,.402,.74),TEAL)
	b.box(Vector3(2.405,.809,-.58),Vector3(.94,.034,.76),MINT)
	_put(_gold_sax,Vector3(2.145,.842,-.54),-.34,-.13)
	_cradle(Vector3(2.145,.826,-.54),-.34)
	_put(Winds.trumpet,Vector3(2.67,1.101,-.48),.27,PI/2)
	_score(Vector3(3.32,.39,-.72),-.08)
	_put(_blue_snare,Vector3(3.965,.39,-.444),.12)
	_cymbals(Vector3(4.42,.39,-.773))
	# Low stand with two splayed supports for the guitar.
	var foot := Vector3(5.024,.39,-.508)
	b.made = MADE_STAND
	for s in [-1,1]:
		b.rod(foot+Vector3(s*.19,0,.093), foot+Vector3(0,.63,-.204),.017,INK)
		b.rod(foot+Vector3(s*.19,0,-.247),foot+Vector3(0,.63,-.204),.014,INK)
		b.rod(foot+Vector3(s*.112,.115,-.205),foot+Vector3(s*.112,.115,.082),.018,INK)
	b.made = MADE_WINDOW
	_put(Guitars.acoustic,foot+Vector3(0,.098,0),-.18,-.136)
	_accordion(Vector3(5.691,.39,-.456),-.24)
	b.box(Vector3(3.43,.417,-1.163),Vector3(5.677,.054,.034),BLUE)
	for x in [1.195,2.257,3.952,5.048,5.741]:
		b.box(Vector3(x,.437,-.175),Vector3(.19,.094,.01),PAPER)
		b.panel(x,.455,-.168,.129,.012,INK)
		b.panel(x,.424,-.168,.084,.009,WOOD)


func _cradle(at: Vector3, yaw: float) -> void:
	var base := b.frame
	var made := b.made
	b.frame = base * Transform3D(Basis(Vector3.UP,yaw),at)
	b.made = MADE_STAND
	for s in [-1,1]:
		b.rod(Vector3(-.07,.32,-.126),Vector3(.104*s,.01,-.138),.011,INK)
		b.rod(Vector3(.104*s,.01,-.138),Vector3(.105*s,.01,.108),.012,INK)
		b.rod(Vector3(-.07,.32,-.126),Vector3(s*.054,.32,.003),.009,INK)
		b.rod(Vector3(.084*s,.036,-.136),Vector3(.084*s,.036,.076),.01,INK)
	b.frame = base
	b.made = made


func _accordion(at: Vector3, yaw: float) -> void:
	var base := b.frame
	var made := b.made
	b.frame = base * Transform3D(Basis(Vector3.UP,yaw),at)
	b.made = MADE_BELLOWS
	b.box(Vector3(0,.207,0),Vector3(.374,.345,.188),INK)
	for i in 15:
		b.box(Vector3((i-7)*.022,.207,0),Vector3(.012,.359,.229),PAPER if i%4 == 0 else WOOD)
	b.made = MADE_ACCORDION
	for s in [-1,1]:
		var x: float = s*.233
		b.box(Vector3(x,.207,0),Vector3(.151,.411,.251),Band.RED)
		b.box(Vector3(x,.207,.126),Vector3(.122,.376,.024),INK)
		for y in [.039,.375]:
			b.panel(x,y,.14,.116,.009,GOLD)
	for j in 12:
		b.box(Vector3(-.241,.067+j*.025,.147),Vector3(.093,.023,.02),PAPER)
		if j%7 in [1,2,4,5,6]:
			b.box(Vector3(-.221,.055+j*.025,.164),Vector3(.056,.012,.017),INK)
	for j in 3:
		for k in 9:
			b.ball(Vector3(.205+.028*j,.08+.031*k+.009*j,.144),Vector3.ONE*.008,PAPER,6,3)
	b.frame = base
	b.made = made


func _score(at: Vector3, yaw: float) -> void:
	var base := b.frame
	b.frame = base * Transform3D(Basis(Vector3.UP,yaw),at)
	Band.stand(0).stamp(b)
	b.frame = b.frame * Transform3D(Basis(Vector3.RIGHT,-Band.DESKS[0].y),Vector3.UP*Band.DESKS[0].x)
	for s in [-1,1]:
		b.panel(s*.117,.004,.004,.229,.301,Color("fff5dc"))
		for line in 4:
			_staff(s*.117,.107-.07*line,.197,.006,.006,line)
	b.frame = base


func _bass(at: Vector3, yaw: float) -> void:
	_put(Band.crutch,at,yaw)
	_put(Strings.double_bass,at,yaw,-.1)


func _cymbals(at: Vector3) -> void:
	var made := b.made
	b.made = MADE_STAND
	for j in 3:
		var foot := Vector3.BACK.rotated(Vector3.UP,TAU*j/3)*.203
		b.rod(at+foot,at+Vector3.UP*.155,.011,TIN)
	b.rod(at+Vector3.UP*.105,at+Vector3.UP*1.10,.013,INK)
	b.made = made
	_put(Drums.cymbal,at+Vector3.UP*.98,0,-.16)
	_put(Drums.cymbal,at+Vector3.UP*1.038,0,-.16)


func _floor() -> void:
	# A tuba, sax and tarnished brass supports face the two aisles.
	_put(Winds.tuba,Vector3(4.095,.581,-7.78),1.14)
	_put(Winds.saxophone,Vector3(4.094,.58,-6.99),1.51,-.17)
	_cradle(Vector3(4.094,.57,-6.99),1.51)
	b.made = MADE_STAND
	for x in [3.89,4.27]:
		_put(Winds.trumpet,Vector3(x,.845,-6.361),.65,PI/2)
		b.rod(Vector3(x,.57,-6.361),Vector3(x,.701,-6.361),.036,INK)
	b.made = MADE
	# The rear riser is a percussion display. Leave the end of the counter clear.
	for i in 2:
		var center := 3.046 + 2.555*i
		_put(Drums.bass_drum,Vector3(center,.16,-9.531),-.05 if i else .12)
		_put(Drums.snare,Vector3(center-.737,.16,-9.286),-.19)
		_cymbals(Vector3(center+.752,.16,-9.443))
	_put(Band.stool,Vector3(7.137,.16,-9.451),.29)
	for i in 3:
		_bass(Vector3(.648,.16,-6.967-i*1.169),1.07+i*.207)
	# Instruments on the long maple counter on the left wall.
	for i in 3:
		var z := -2.525-.362*i
		_put(Band.peg, Vector3(.422,.76,z))
		_put(Winds.clarinet,Vector3(.422,.812,z),1.24-.16*i)
	for i in 2:
		_put(Winds.flute,Vector3(.325+.123*i,.781,-3.91),1.57)
	_put(Band.case,Vector3(.382,.765,-4.901),1.57)
	_put(Band.metronome,Vector3(.316,.76,-5.577),1.25)
	for place in [Vector3(4.08,.46,-3.59),Vector3(4.08,.323,-6.01)]:
		b.box(place,Vector3(.693,.209,.026),GOLD)
		b.panel(place.x,place.y,place.z+.016,.647,.171,WOOD)
		var label := "ALTO SAX" if place.z > -5. else "BRASS"
		b.lettering(label,place+Vector3.BACK*.022,.53,.105,PAPER)


func _counter() -> void:
	# The counter's mint panels are backed, with reflections and inset rails.
	b.frame = RIGHT_WALL
	b.made = MADE_CASE
	for i in 4:
		var x := -3.965-i*1.25
		b.panel(x,.584,2.216,1.16,.704,INK)
		b.panel(x,.584,2.22,1.11,.663,MINT)
		for j in 2:
			var a := Vector3(x-.34+.156*j,.292,2.225)
			var c := a+Vector3(.307,.58,0)
			var d := Vector3.RIGHT*(.032 if j else .09)
			b.face(a,a+d,c+d,Color("d5efe0"),c)
		b.box(Vector3(x,.578,2.231),Vector3(1.114,.027,.035),Color("639e98"))
	b.made = MADE
	for y in [.185,.961]:
		b.box(Vector3(-5.84,y,2.217),Vector3(5,.058,.04),MAPLE)
	for i in 6:
		var x := -3.81-.818*i
		b.panel(x,.643,.408,.752,.88,MAPLE)
		b.box(Vector3(x,.832,.444),Vector3(.19,.038,.058),GOLD)
		# Sheet music bins behind the till.
		b.made = MADE_COVERS
		for j in 5:
			var height := .235+.041*((i+j*3)%4)
			var cover: Color = [BLUE,TEAL,Band.RED,WOOD,MAPLE][(i+j)%5]
			b.box(Vector3(x-.241+.108*j,1.16+height*.5,.209),Vector3(.1,height,.255),cover)
			b.panel(x-.241+.108*j,1.261,.338,.071,.082,PAPER)
		b.made = MADE
	b.made = MADE_TILL
	b.box(Vector3(-7.59,1.437,1.732),Vector3(.488,.143,.243),BLUE)
	b.panel(-7.59,1.445,1.858,.391,.084,INK)
	b.lettering("0.00",Vector3(-7.54,1.445,1.862),.257,.071,MINT)
	b.box(Vector3(-7.59,1.167,2.05),Vector3(.481,.148,.061),BLUE)
	b.box(Vector3(-7.59,1.179,2.091),Vector3(.092,.032,.04),TIN)
	b.frame = RIGHT_WALL * Transform3D(Basis(Vector3.RIGHT,-.89),Vector3(-7.59,1.351,1.988))
	b.box(Vector3.ZERO,Vector3(.461,.24,.043),BLUE)
	for row in 3:
		for column in 6:
			b.box(Vector3((column-2.5)*.063,(row-1)*.063,.034),Vector3(.051,.048,.032),
					GOLD if column == 5 else PAPER)
	b.frame = Transform3D.IDENTITY
	_put(Band.metronome,Vector3(7.118,1.064,-4.071),-1.11)
	_put(Drums.triangle,Vector3(7.26,1.072,-5.229),.12)
	b.made = MADE_COVERS
	for i in 3:
		b.box(Vector3(7.247,1.084+.037*i,-6.648),Vector3(.343,.037,.415),[WOOD,PAPER,TEAL][i])
	b.made = MADE
	b.panel(7.22,.571,-3.331,.74,.674,MINT)
	b.panel(7.22,.57,-3.328,.687,.62,TEAL)
	b.lettering("REEDS",Vector3(7.22,.691,-3.321),.536,.104,PAPER)
	b.lettering("& STRINGS",Vector3(7.22,.477,-3.321),.592,.086,PAPER)


func _walls() -> void:
	# Five-line frieze continues above the window, racks and drum display.
	for wall: Transform3D in [Transform3D.IDENTITY, LEFT_WALL, RIGHT_WALL,
			Transform3D(Basis(Vector3.UP,PI),Vector3(9,0,0))]:
		b.frame = wall
		var along := wall == LEFT_WALL or wall == RIGHT_WALL
		var w := 10 if along else 9
		var x := -w*.5 if wall == RIGHT_WALL else w*.5
		b.panel(x,3.082,.008,w,.538,PAPER)
		for y in [2.795,3.369]:
			b.box(Vector3(x,y,.024),Vector3(w,.047,.048),WOOD)
		for part in 3:
			_staff(x+(part-1)*w/3.,3.082,w/3.,.071,.012,part)
	# The register is framed by the guitar row on the clerk's right.
	b.frame = RIGHT_WALL
	b.box(Vector3(-5.725,2.53,.055),Vector3(6.81,.105,.109),WOOD)
	var models := [Guitars.acoustic,Guitars.cherry,Guitars.banjo,Guitars.cobalt,
			Guitars.acoustic,Guitars.cherry,Guitars.cobalt,Guitars.banjo,Guitars.acoustic]
	for j in models.size():
		var x := -2.807-.728*j
		var y := 1.622 if j%2 == 0 else 1.503
		_hanger(x,y+.878,.219)
		_put(models[j],Vector3(x,y,.218))
	b.frame = LEFT_WALL
	# Recessed drawers beneath the woodwind display.
	for column in 4:
		var middle := 2.695+column*.887
		for row in 2:
			var height := .221+.302*row
			b.box(Vector3(middle,height,.709),Vector3(.81,.266,.018),Color("a75431"))
			b.box(Vector3(middle,height+.04,.736),Vector3(.186,.029,.04),GOLD)
	b.box(Vector3(4.036,2.293,.055),Vector3(3.618,.115,.11),WOOD)
	for j in 6:
		var x := 2.57+j*.58
		_hanger(x,2.249,.135)
		_put(Strings.violin,Vector3(x,1.742,.134))
		_put(Strings.bow,Vector3(x+.168,1.646,.108))
	b.frame = Transform3D(Basis.IDENTITY,Vector3(0,0,-10))
	b.box(Vector3(4.306,1.936,.06),Vector3(4.251,.744,.12),WOOD)
	b.panel(4.306,1.936,.123,4.134,.632,BLUE)
	b.lettering("DRUM CENTER",Vector3(4.306,1.936,.126),3.82,.406,PAPER)
	b.frame = Transform3D.IDENTITY
	for j in 11:
		b.box(Vector3(4.5,3.582,-j),Vector3(9,.035,.024),MAPLE)
	for j in 10:
		b.box(Vector3(j,3.581,-5),Vector3(.024,.035,10),MAPLE)
	for at in fixtures():
		b.box(at,Vector3(1.95,.054,.59),TIN)
		b.box(at-Vector3.UP*.038,Vector3(1.86,.022,.528),PAPER)
	# High suspension points keep the sales floor clear of instruments at head height.
	b.made = MADE_STAND
	for i in 4:
		var p := Vector3(2.75+i*1.127,2.48,-5.033)
		var yaw := .88 if i%2 else -.69
		var tilt := PI*.448
		var top := p + Basis(Vector3.UP,yaw) * Basis(Vector3.RIGHT,tilt) * Vector3(.021,.048,-.212)
		b.rod(top,Vector3(top.x,3.60,top.z),.006,INK)
		b.hoop(top, Vector3.RIGHT.rotated(Vector3.UP,yaw),.021,.004,GOLD)
		_put(Winds.trumpet,p,yaw,tilt)


static func fixtures() -> Array[Vector3]:
	var places: Array[Vector3] = []
	for x in [2.5,6.5]:
		for z in [-1.5,-4.5,-7.5]:
			places.append(Vector3(x,3.534,z))
	return places


func _hanger(x: float, y: float, depth: float) -> void:
	b.box(Vector3(x,y,.05),Vector3(.14,.119,.1),INK)
	for side in [-1,1]:
		b.box(Vector3(x+side*.039,y-.022,depth*.5+.051),Vector3(.016,.015,depth),GOLD)


func _staff(x: float, y: float, width: float, step: float, z: float, tune: int) -> void:
	for i in 5:
		b.panel(x,y+(i-2)*step,z,width,step*.095,INK)
	for i in 9:
		var pitch: int = [1,4,6,5,2,0,4,6,3,1,2][(i+tune*2)%11]
		var p := Vector3(x+(i-4)*width/9.65,y+(pitch-3)*step*.5,z+.0004)
		var up := 1 if pitch < 4 else -1
		b.panel(p.x+step*.52*up,p.y+step*1.21*up,p.z,step*.161,step*2.41,INK)
		b.ball(p,Vector3(.646,.436,.161)*step,INK,8,3)
		if i%3 == 1:
			b.panel(p.x+step*.904*up,p.y+step*2.23*up,p.z,step*.748,step*.351,INK)
