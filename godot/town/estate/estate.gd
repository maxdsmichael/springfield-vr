# Share the office's batched joinery primitives. All poses below are in the
# mansion's own Godot frame, relative to its southwest floor corner.
extends "res://town/office/office.gd"

const Solids := preload("res://town/exteriors/solids.gd")
const Front := preload("res://town/fronts/manor.gd")    # the street side of this house: its mouldings and flowers
const Home := preload("res://town/home/home.gd")
const MARBLE := Color("f4dbad")
const ROSE := Color("ae5260")
const AZURE := Color("386073")
const JADE := Color("42695f")
const GLASS := Color("c1e8eb")
const FLAME := Color("fff1b2")
# The painter's box.
const MOON := Color("ffd886")
const SAGE := Color("95a895")
const STORM := Color("586d72")
const NIGHT := Color("263843")
# What each colour is painted on (docs/materials.md): the house first, then the pieces that use its colours otherwise.
const MADE_MANOR := {MARBLE: "veined_marble", JADE: "veined_marble", WOOD: "mahogany", WALNUT: "mahogany",
		WINE: "painted_wood", ROSE: "painted_wood", IVORY: "painted_wood", GILT: "brass", BRASS: "brass"}
const MADE_LIGHTS := {MARBLE: "plaster", IVORY: "glass", GLASS: "glass", GILT: "brass", BRASS: "brass"}
const MADE_CANDLE := {IVORY: "wax", INK: "linen"}    # and its wick
const MADE_GILDING := {GILT: "painted_wood", BRASS: "painted_wood"}    # gold leaf on carved wood. So close to a lamp, brass would blaze.
const MADE_CANVAS := {AZURE: "linen"}    # the other paints go over it
const MADE_SEATS := {RUBY: "velvet", WINE: "velvet", ROSE: "velvet", WALNUT: "mahogany", GILT: "brass", BRASS: "brass"}
const MADE_MANTEL := {MARBLE: "veined_marble", IVORY: "veined_marble", SHADOW: "iron", GILT: "brass", BRASS: "brass"}
const MADE_BOOKS := {JADE: "leather", AZURE: "leather", WINE: "leather", WOOD: "leather", PLUM: "leather",
		WALNUT: "leather", ROSE: "leather", IVORY: "paper", GILT: "brass", BRASS: "brass"}
const MADE_RUG := {JADE: "carpet", WINE: "carpet", RUBY: "carpet", GILT: "carpet", BRASS: "carpet"}    # and its braid
const MADE_CURTAIN := {RUBY: "velvet", WINE: "velvet", GILT: "velvet", BRASS: "velvet"}    # and its ties
# The model of the room holds plain blocks where the pieces below stand. From corner to corner, as (east, up, north)
# from the south-west corner of the floor.
const BLOCKS := [
	[Vector3(10.05,3.85,5.55), Vector3(11.95,5.65,7.45)],    # chandelier
	[Vector3(8.52,1.19,13.39), Vector3(9.49,2.27,13.53)],    # the rails of the gallery
	[Vector3(12.51,1.19,13.39), Vector3(13.48,2.27,13.53)],
	[Vector3(8.52,1.19,15.77), Vector3(13.48,2.27,15.91)],
	[Vector3(8.52,1.19,13.39), Vector3(8.68,2.27,15.91)],
	[Vector3(13.32,1.19,13.39), Vector3(13.48,2.27,15.91)],
	[Vector3(1.88,-.02,9.88), Vector3(2.8,1.17,10.62)],      # chairs
	[Vector3(1.88,-.02,6.38), Vector3(2.8,1.17,7.12)],
	[Vector3(19.78,-.02,9.58), Vector3(20.7,1.17,10.32)],
	[Vector3(21.49,.23,3.13), Vector3(21.91,2.5,5.47)],      # books
	[Vector3(21.49,.23,6.73), Vector3(21.91,2.5,9.07)],
]
var _s: Solids       # the same batch as _b, with the round parts
var _glow := Solids.new()    # flames, cut glass and the lit bowls. They shine by themselves.
var _wall_lamp: Array[Solids] = []
var _armchair: Solids


func setup(_app: Node, lots: Array) -> void:
	for lot: Dictionary in lots:
		if lot.id != "mansion":
			continue
		var rect: Rect2 = lot.rect
		position = Vector3(rect.position.x,lot.floor,rect.end.y)
		_clear_blocks(_app.house)
		_vessels(_app.house)
		_s = Solids.new()
		_s.edge = .004
		_s.made = MADE_MANOR
		_b = _s
		_hall()
		_chandeliers()
		_parlor()
		_library()
		_gallery()
		_bake("Manor trim",false)
		_b = _glow
		_bake("Candle glass",true)
		_b = null
		_s = null
		_glow = null
		_wall_lamp.clear()
		_armchair = null
		return


# The plain blocks keep their bodies, to walk against. Their faces and their outlines go.
func _clear_blocks(house: Node) -> void:
	var room := house.get_node("mansion") as Node3D
	var spaces := BLOCKS.duplicate()
	# The rails of the stairs end flush with the marble steps. The steps stay, so these spaces keep just clear of them.
	for s: int in [-1,1]:
		var x := 11+s*1.5
		spaces.append([Vector3(x-s*.004,-.02,10.98), Vector3(x-s*.12,2.27,13.42)])
		spaces.append([Vector3(x+s*.01,-.02,10.98), Vector3(x-s*.12,.21,10.998)])
		spaces.append([Vector3(x+s*.01,-.02,10.98), Vector3(x+s*.0005,.21,11.2)])
		for j in 6:
			spaces.append([Vector3(x+s*.01,.205+.2*j,10.98+.48*j), Vector3(x-s*.12,2.27,11.475+.48*j)])
	var solid: Array[AABB] = []
	for ends: Array in spaces:
		solid.append(AABB(position+ends[0]*Vector3(1,1,-1),Vector3.ZERO).expand(position+ends[1]*Vector3(1,1,-1)))
	for part: MeshInstance3D in room.find_children("*","MeshInstance3D",true,false):
		var reach := part.global_transform*part.get_aabb()
		var within := func(b: AABB) -> bool: return b.grow(.01).encloses(reach)
		if part.get_meta(&"batched",false) and solid.any(within):
			part.visible = false
	for merged: MeshInstance3D in room.find_children("StaticBatch*","MeshInstance3D",false,false) \
			+ room.find_children("Lines","MeshInstance3D",false,false) \
			+ house.get_node("Ink mansion").find_children("Ink","MeshInstance3D",true,false):
		var blocks: Array[AABB] = []
		for b in solid:
			blocks.append(merged.global_transform.affine_inverse()*b)
		merged.mesh = Home._sift(merged.mesh,func(p: Vector3) -> bool:
			for b in blocks:
				if b.has_point(p):
					return false
			return true)


# The brass urns by the front door and the two cups are loose blocks. They keep their bodies and their paint, and get
# a turned shape that fits the same space.
func _vessels(house: Node) -> void:
	var urn := _draw_urn()
	var cup := _draw_cup()
	for part: MeshInstance3D in house.get_node("mansion").find_children("*","MeshInstance3D",true,false):
		var model: Solids = urn if part.name.begins_with("brass urn") else cup if part.name.begins_with("trophy cup") else null
		if not model:
			continue
		var paint := part.get_active_material(0)
		for i in part.get_surface_override_material_count():
			part.set_surface_override_material(i,null)
		part.mesh = model.mesh_with(paint)
		part.set_surface_override_material(0,paint)
		Stuff.show(part,0)
		for child in part.get_children():
			if child is MeshInstance3D and child.material_override == house.ink_material:
				child.mesh = part.mesh
			elif child is MeshInstance3D and child.material_override == house.line_material:
				child.mesh = ArrayMesh.new()


func _draw_urn() -> Solids:
	var s := Solids.new()
	s.made = MADE_MANOR
	Front.course(s,Vector3.ZERO,Vector2(.17,.17),[GILT,Vector2(0,0),Vector2(.004,.004),Vector2(.004,.022),Vector2(-.004,.03)],.006)
	s.turn(Vector3.ZERO,Vector3.UP,[GILT,Vector2(.072,.028),Vector2(.077,.038),Vector2(.07,.048),Vector2(.046,.056),Vector2(.031,.07),Vector2(.027,.084),
			Vector2(.036,.09),Vector2(.041,.098),Vector2(.036,.106),Vector2(.03,.11)],32)
	# Round lobes round the foot of the belly.
	var rings: Array[PackedVector3Array] = []
	for stop: Vector3 in [Vector3(.03,.106,0),Vector3(.062,.114,.06),Vector3(.094,.134,.11),Vector3(.118,.162,.11),Vector3(.13,.19,.05),Vector3(.131,.198,0)]:
		var ring := PackedVector3Array()
		for i in 64:
			ring.push_back(Vector3(stop.x*(1.0-stop.z*(1.0-absf(sin(PI*i/4)))),stop.y,0).rotated(Vector3.UP,TAU*i/64))
		rings.push_back(ring)
	s.skin(rings,PackedColorArray([GILT,GILT,GILT,GILT,GILT,GILT]))
	s.turn(Vector3.ZERO,Vector3.UP,[GILT,Vector2(.128,.196),Vector2(.139,.2),Vector2(.142,.208),Vector2(.139,.216),Vector2(.128,.221),Vector2(.126,.234),
			Vector2(.116,.258),Vector2(.098,.28),Vector2(.084,.296),Vector2(.092,.302),Vector2(.092,.312),Vector2(.083,.318),Vector2(.083,.334),
			Vector2(.092,.356),Vector2(.11,.378),Vector2(.132,.392),Vector2(.147,.4),Vector2(.151,.408),Vector2(.147,.416),Vector2(.138,.419),
			Vector2(.126,.41),Vector2(.1,.38),Vector2(.076,.34),Vector2(.074,.3),Vector2(0,.27)],44)
	for side: int in [-1,1]:
		s.pipe(Solids.flow([Vector3(.12*side,.226,0),Vector3(.148*side,.236,0),Vector3(.153*side,.27,0),Vector3(.146*side,.318,0),Vector3(.118*side,.34,0),
				Vector3(.088*side,.334,0)],4),.0085,.0065,GILT,10)
		s.ball(Vector3(.151*side,.29,0),Vector3(.0085,.012,.013),GILT,10,6)
	return s


func _draw_cup() -> Solids:
	var s := Solids.new()
	s.made = MADE_MANOR
	s.turn(Vector3.ZERO,Vector3.UP,[GILT,Vector2(0,0),Vector2(.066,0),Vector2(.07,.004),Vector2(.07,.024),Vector2(.064,.03),Vector2(.057,.032),Vector2(.057,.05),
			Vector2(.05,.056),Vector2(.032,.062),Vector2(.018,.074),Vector2(.012,.09),Vector2(.012,.104),Vector2(.021,.11),Vector2(.024,.118),
			Vector2(.021,.126),Vector2(.013,.131),Vector2(.018,.14),Vector2(.042,.153),Vector2(.061,.176),Vector2(.07,.204),Vector2(.071,.212),
			Vector2(.075,.216),Vector2(.075,.224),Vector2(.071,.228),Vector2(.072,.262),Vector2(.076,.292),Vector2(.083,.31),Vector2(.085,.316),
			Vector2(.082,.32),Vector2(.077,.317),Vector2(.07,.292),Vector2(.064,.22),Vector2(.04,.165),Vector2(0,.155)],32)
	for side: int in [-1,1]:
		s.pipe(Solids.flow([Vector3(.072*side,.268,0),Vector3(.086*side,.288,0),Vector3(.095*side,.277,0),Vector3(.0945*side,.24,0),Vector3(.084*side,.2,0),
				Vector3(.06*side,.178,0)],4),.0055,.0045,GILT,8)
	return s


# One piece of cut glass, a double pyramid a unit long and wide. Each flat face has a tint of its own, as if it
# caught another part of the room.
func _crystal(sides: int, belt: float) -> Solids:
	var g := Solids.new()
	var tints := [GLASS,GLASS.lightened(.7),GLASS.darkened(.25),GLASS.lightened(.35),FLAME]
	for i in sides:
		var a := Vector3(.5,belt,0).rotated(Vector3.UP,TAU*i/sides)
		var b := Vector3(.5,belt,0).rotated(Vector3.UP,TAU*(i+1)/sides)
		g.face(a,b,Vector3.UP*.5,tints[i*2%5])
		g.face(b,a,Vector3.DOWN*.5,tints[(i*3+1)%5])
	return g


# Hang a string of cut glass between two points. The pieces grow towards its middle, and each is turned another way.
func _string(g: Solids, bead: Solids, a: Vector3, b: Vector3, sag: float, count: int, size: float) -> void:
	for i in count:
		var spots: Array[Vector3] = []
		for t: float in [i/float(count),(i+1.0)/count]:
			spots.append(a.lerp(b,t)+Vector3.DOWN*4.0*sag*t*(1.0-t))
		var along := spots[1]-spots[0]
		var wide := size*(.62+.38*sin((i+.5)/count*PI))
		bead.stamp(g,Transform3D(Basis(Quaternion(Vector3.UP,along.normalized()))*Basis(Vector3.UP,i*1.3)
				*Basis.from_scale(Vector3(wide,along.length(),wide)),(spots[0]+spots[1])*.5))


# Every lamp comes in two batches: what the light of the room falls on, and what shines by itself.
func _hang(lamp: Array[Solids], at: Transform3D) -> void:
	lamp[0].stamp(_b,at)
	_glow.frame = _b.frame
	lamp[1].stamp(_glow,at)
	_glow.frame = Transform3D.IDENTITY


# A candle in its brass cup, with prisms round the rim. The arm of the lamp ends at the origin. `near`: people come
# close to it. The ones up in a chandelier do with less, and no lamp lights them from outside: their wax shines by itself.
func _candle(near: bool) -> Array[Solids]:
	var s := Solids.new()
	var g := Solids.new()
	s.made = MADE_LIGHTS
	s.turn(Vector3.ZERO,Vector3.UP,[BRASS,Vector2(0,-.034),Vector2(.022,-.031),Vector2(.029,-.018),Vector2(.023,-.002),
			Vector2(.118,.03),GILT,Vector2(.128,.04),Vector2(.1275,.052),Vector2(.115,.055),
			BRASS,Vector2(.069,.034),GILT,Vector2(.065,.075),Vector2(.069,.086),Vector2(.065,.094),Vector2(.05,.092)],22 if near else 16)
	var prism := _crystal(6,-.2)
	for i in 6:
		var at := Vector3(.114,.024,0).rotated(Vector3.UP,TAU*(i+.5)/6)
		if near:
			s.ball(at,Vector3.ONE*.007,GILT,6,3)
		prism.stamp(g,Transform3D(Basis.from_scale(Vector3(.03,.08,.03)),at+Vector3.DOWN*.043))
	s.made = MADE_CANDLE
	var body := s if near else g
	var wax := body._points.size()
	body.turn(Vector3.ZERO,Vector3.UP,[IVORY,Vector2(.052,.085),Vector2(.052,.2),Vector2(.052,.3),Vector2(.049,.322),Vector2(.042,.329)]
			+([Vector2(.03,.322),Vector2(0,.312)] if near else [Vector2(0,.33)]),14 if near else 10)
	if near:
		for run: Vector2 in [Vector2(.3,.13),Vector2(2.6,.075),Vector2(4.4,.05)]:
			s.turn(Vector3(cos(run.x)*.05,.318-run.y,sin(run.x)*.05),Vector3.UP,[IVORY,Vector2(0,-.006),Vector2(.0095,-.001),Vector2(.012,.007),
					Vector2(.006,.032),Vector2(.006,run.y),Vector2(0,run.y+.004)],5)
	# Under the flame the wax glows through.
	var foot := IVORY.lerp(LIGHT,.25) if near else IVORY.lerp(BRASS,.55)
	for i in range(wax,body._points.size()):
		body._colors[i] = foot.lerp(LIGHT if near else IVORY.lerp(LIGHT,.5),smoothstep(.12,.33,body._points[i].y))
	s.strut(Vector3(0,.3,0),Vector3(.004,.356,0),.0045,INK,5)
	# The flame leans a little. Behind its bright body stands the far side of a wider one that is turned inside out:
	# so it has an amber rim from everywhere.
	var line := PackedVector3Array([Vector3(0,.336,0),Vector3(0,.4,0),Vector3(.004,.47,0),Vector3(.0125,.525,0),Vector3(.008,.57,0)])
	var reach := Solids.length(line)
	for shell: Array in [[1.0,Vector2.ONE,FLAME,Color("ffcd61")],[1.32,Vector2(1,-1),Color("ffcd61"),GILT]]:
		var first := g._points.size()
		var profile := [FLAME]
		for p: Vector2 in _curve([Vector2(0,0),Vector2(.018,.02),Vector2(.029,.08),Vector2(.036,.18),Vector2(.0375,.28),Vector2(.033,.42),
				Vector2(.024,.56),Vector2(.0145,.7),Vector2(.007,.85),Vector2(0,1)],2 if near else 1):
			profile.append(Vector2(p.x*shell[0],(p.y*1.1-.03 if shell[0] > 1.0 else p.y)*reach))
		g.sweep(line,profile,10 if near else 8,shell[1])
		for i in range(first,g._points.size()):
			g._colors[i] = shell[2].lerp(shell[3],smoothstep(.45,1.0,(g._points[i].y-.336)/.234))
	return [s,g]


# A chandelier in the Empire style, as large as the one in the hall: strings of cut glass hang like a tent from a
# crown to the ring that carries the candles.
func _lustre() -> Array[Solids]:
	var s := Solids.new()
	var g := Solids.new()
	s.made = MADE_LIGHTS
	var bead := _crystal(4,0)
	var drop := _crystal(6,-.2)
	# The hub with the bowl under it, the stem like an urn on top, and the loop for the chain.
	s.turn(Vector3.ZERO,Vector3.UP,[GILT,Vector2(.255,-.262),Vector2(.278,-.26),Vector2(.288,-.244),Vector2(.274,-.228),
			BRASS,Vector2(.19,-.205),Vector2(.115,-.15),Vector2(.1,-.095),GILT,Vector2(.155,-.085),Vector2(.186,-.045),Vector2(.186,.015),
			Vector2(.15,.06),BRASS,Vector2(.075,.1),Vector2(.05,.16)],24)
	s.turn(Vector3.ZERO,Vector3.UP,[BRASS,Vector2(.05,.16),Vector2(.042,.25),
			GILT,Vector2(.072,.262),Vector2(.072,.285),Vector2(.05,.3),Vector2(.072,.328),Vector2(.1,.386),Vector2(.118,.45),Vector2(.117,.505),
			Vector2(.099,.555),Vector2(.06,.59),
			BRASS,Vector2(.034,.62),Vector2(.026,.8),Vector2(.034,.95),GILT,Vector2(.07,.97),Vector2(.15,.99),Vector2(.15,1.01),Vector2(.05,1.035),
			Vector2(.04,1.07),Vector2(.055,1.1),Vector2(.04,1.135),Vector2(0,1.145)],18)
	var bowl := [FLAME,Vector2(0,-.5),Vector2(.06,-.496),Vector2(.13,-.47),Vector2(.2,-.418),Vector2(.244,-.345),Vector2(.262,-.258)]
	g.turn(Vector3.ZERO,Vector3.UP,bowl,28)
	for i in g._points.size():
		g._colors[i] = GILT.lerp(FLAME,smoothstep(-.26,-.45,g._points[i].y))
	s.turn(Vector3.ZERO,Vector3.UP,[GILT,Vector2(0,-.545),Vector2(.04,-.54),Vector2(.056,-.524),Vector2(.056,-.508),Vector2(.04,-.492)],14)
	_crystal(8,.4).stamp(g,Transform3D(Basis.from_scale(Vector3(.092,.2,.092)),Vector3(0,-.63,0)))
	# The crown.
	var rings: Array[PackedVector3Array] = []
	for stop: Vector3 in [Vector3(.14,.985,0),Vector3(.158,.985,0),Vector3(.19,1.05,.045),Vector3(.18,1.054,.045),Vector3(.146,1.0,0),Vector3(.14,.985,0)]:
		var ring := PackedVector3Array()
		for i in 32:
			ring.push_back(Vector3(stop.x,stop.y+stop.z*absf(cos(TAU*i/8)),0).rotated(Vector3.UP,TAU*i/32))
		rings.push_back(ring)
	s.skin(rings,PackedColorArray([GILT,GILT,GILT,GILT,GILT,GILT]))
	# The ring with the candles, and the small one that the arms carry.
	s.turn(Vector3.ZERO,Vector3.UP,[GILT,Vector2(.775,-.036),Vector2(.8,-.046),Vector2(.824,-.036),BRASS,Vector2(.822,-.03),Vector2(.822,.022),
			GILT,Vector2(.832,.03),Vector2(.835,.04),Vector2(.83,.05),Vector2(.784,.05),Vector2(.775,-.036)],48)
	for i in 32:
		var out := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+.5)/32)
		s.turn(out*.82+Vector3.DOWN*.004,out,[GILT,Vector2(.0165,0),Vector2(.0125,.0095),Vector2(0,.0155)],10)
	s.turn(Vector3.DOWN*.14,Vector3.UP,[BRASS,Vector2(.454,-.022),Vector2(.482,-.022),Vector2(.492,0),Vector2(.482,.022),
			Vector2(.454,.022),Vector2(.454,-.022)],36)
	var candle := _candle(false)
	var bow := Solids.flow([Vector3(.13,.01,0),Vector3(.28,-.115,0),Vector3(.47,-.187,0),Vector3(.655,-.165,0),Vector3(.775,-.08,0),Vector3(.818,.01,0)],2)
	for i in 8:
		s.frame = Transform3D(Basis(Vector3.UP,TAU*i/8),Vector3.ZERO)
		g.frame = s.frame
		s.pipe(bow,.025,.016,GILT,8)
		drop.stamp(g,Transform3D(Basis.from_scale(Vector3(.07,.2,.07)),Vector3(.56,-.3,0)))
		var at := Transform3D(Basis(Vector3.UP,i*1.9),Vector3(.82,.026,0))
		candle[0].stamp(s,at)
		candle[1].stamp(g,at)
		_string(g,bead,Vector3(.835,-.02,0),Vector3(.835,-.02,0).rotated(Vector3.UP,TAU/8),.18,11,.052)
		g.frame = Transform3D(Basis(Vector3.UP,TAU*(i+.5)/8),Vector3.ZERO)
		_string(g,bead,Vector3(.165,1.0,0),Vector3(.785,.05,0),.12,17,.045)
		drop.stamp(g,Transform3D(Basis.from_scale(Vector3(.05,.13,.05)),Vector3(.468,-.225,0)))
	s.frame = Transform3D.IDENTITY
	g.frame = Transform3D.IDENTITY
	return [s,g]


# The plaster rose on the ceiling, seen from below: down is away from the ceiling.
func _ceiling_rose() -> Solids:
	var s := Solids.new()
	s.made = MADE_LIGHTS
	s.turn(Vector3.ZERO,Vector3.DOWN,[MARBLE,Vector2(0,-.01),Vector2(.765,-.01),Vector2(.765,.012),GILT,Vector2(.758,.026),Vector2(.73,.038),
			Vector2(.702,.026),MARBLE,Vector2(.698,.01)],48)
	# A shell of twenty flutes between the gilt rings. The lamp lights it straight from below, so their hollows are
	# painted darker.
	var rings: Array[PackedVector3Array] = []
	var stops := [Vector3(.7,.01,0),Vector3(.685,.012,.012),Vector3(.64,.016,.034),Vector3(.52,.03,.03),Vector3(.445,.05,.012),Vector3(.425,.05,0)]
	for stop: Vector3 in stops:
		var ring := PackedVector3Array()
		for i in 120:
			ring.push_back(Vector3(stop.x,-stop.y-stop.z*absf(sin(PI*i/6)),0).rotated(Vector3.DOWN,TAU*i/120))
		rings.push_back(ring)
	var first := s._points.size()
	s.skin(rings,PackedColorArray([MARBLE,MARBLE,MARBLE,MARBLE,MARBLE,MARBLE]))
	for i in range(first,s._points.size()):
		s._colors[i] = MARBLE.darkened(.26*(1.0-absf(sin(PI*((i-first)%120)/6))))
	s.turn(Vector3.ZERO,Vector3.DOWN,[GILT,Vector2(.428,.02),Vector2(.428,.06),Vector2(.41,.078),Vector2(.39,.07),MARBLE,Vector2(.38,.062),
			Vector2(.262,.095),GILT,Vector2(.258,.106),Vector2(.24,.114),Vector2(.222,.108),BRASS,Vector2(.205,.1),Vector2(.15,.13),
			Vector2(.075,.165),Vector2(.045,.172),Vector2(.034,.2),Vector2(0,.205)],32)
	return s


func _chandeliers() -> void:
	var lustre := _lustre()
	var rose := _ceiling_rose()
	_s.made = MADE_LIGHTS
	for lamp: Array in [[Vector3(11,4.03,-6.5),1.0],[Vector3(3.6,3.89,-8.5),.66],[Vector3(18.2,3.87,-6.3),.7]]:
		var pose := Transform3D(Basis.from_scale(Vector3.ONE*lamp[1]),lamp[0])
		var ceiling := Vector3(pose.origin.x,5.6,pose.origin.z)
		rose.stamp(_b,Transform3D(Basis.IDENTITY,ceiling))
		_hang(lustre,pose)
		# As many links as fill the gap.
		var top := ceiling.y-.195
		var run: float = top-(pose*Vector3(0,1.135,0)).y
		var links := maxi(1,roundi(run/.085))
		for i in links:
			_s.frame = Transform3D(Basis(Vector3.UP,PI*.5*(i%2))*Basis.from_scale(Vector3(1,(run/links*.5+.012)/.027,1)),
					Vector3(ceiling.x,top-(i+.5)*run/links,ceiling.z))
			_s.hoop(Vector3.ZERO,Vector3.BACK,.027,.0075,GILT if i%2 else BRASS,12,6)
		_s.frame = Transform3D.IDENTITY
	_s.made = MADE_MANOR


# Two arms on a moulded plate. The wall is at z = 0. The plate stands off, clear of the mouldings of the panels.
func _draw_sconce() -> Array[Solids]:
	var s := Solids.new()
	var g := Solids.new()
	s.made = MADE_LIGHTS
	var half := [Vector3(0,-.3,0),Vector3(.03,-.272,0),Vector3(.044,-.236,0),Vector3(.09,-.212,0),Vector3(.128,-.15,0),Vector3(.134,-.08,0),
			Vector3(.12,-.01,0),Vector3(.13,.07,0),Vector3(.14,.13,0),Vector3(.122,.19,0),Vector3(.07,.222,0),Vector3(.044,.246,0),
			Vector3(.03,.28,0),Vector3(0,.305,0)]
	var outline := PackedVector2Array()
	var right := Solids.flow(half,3)
	for p in right:
		outline.push_back(Vector2(p.x,p.y))
	for i in range(right.size()-2,0,-1):
		outline.push_back(Vector2(-right[i].x,right[i].y))
	s.made = MADE_GILDING
	s.raise(outline,Vector2(-.16,.16),[BRASS,Vector2(.25,-.004),Vector2(0,.058),Vector2(0,.068),Vector2(.05,.078),
			Vector2(.14,.082),Vector2(.22,.075),GILT,Vector2(.26,.074),Vector2(.34,.083),Vector2(1,.105)])
	Front.rosette(s,Vector3(0,.125,.103),.06,8,BRASS,.55)
	s.made = MADE_LIGHTS
	for end: int in [-1,1]:
		s.turn(Vector3(0,.29*end,.066),Vector3.UP*end,[BRASS,Vector2(.012,-.01),Vector2(.021,.004),Vector2(.012,.016),GILT,Vector2(.02,.026),Vector2(.027,.042),
				Vector2(.021,.06),Vector2(.009,.072),Vector2(0,.088)],12)
	s.turn(Vector3(0,-.07,.09),Vector3.BACK,[BRASS,Vector2(.056,0),Vector2(.058,.014),Vector2(.046,.024),GILT,Vector2(.044,.036),Vector2(.045,.048),
			Vector2(.036,.062),Vector2(.018,.07),Vector2(0,.072)],18)
	var candle := _candle(true)
	var drop := _crystal(6,-.2)
	s.made = MADE_GILDING
	for side: int in [-1,1]:
		var way := Vector3(.7*side,0,.714)
		var low := Vector3(.118*side,-.147,.205)
		s.pipe(Solids.flow([Vector3(.014*side,-.07,.13),Vector3(.062*side,-.125,.162),low,Vector3(.168*side,-.092,.25),
				Vector3(.187*side,.055,.264)],5),.015,.0115,GILT,10)
		# The scroll leaves the arm at its lowest point and curls up below it.
		var curl := PackedVector3Array()
		for i in 26:
			var t := i/25.0
			curl.push_back(low+Vector3.DOWN*.05+(Vector3.UP*cos(t*8.2)+way*sin(t*8.2))*lerpf(.05,.014,t))
		s.pipe(curl,.0105,.0055,BRASS,6)
		s.ball(curl[25],Vector3.ONE*.013,GILT,8,4)
		drop.stamp(g,Transform3D(Basis.from_scale(Vector3(.045,.12,.045)),low+Vector3.DOWN*.155))
		var at := Transform3D(Basis(Vector3.UP,2.0*side),Vector3(.187*side,.078,.264))
		candle[0].stamp(s,at)
		candle[1].stamp(g,at)
	return [s,g]


func _sconce(x: float, h := 2.55) -> void:
	if _wall_lamp.is_empty():
		_wall_lamp = _draw_sconce()
	_hang(_wall_lamp,Transform3D(Basis.IDENTITY,Vector3(x,h,0)))


# A mitred moulding with a round face instead of four square bars.
func _frame(x: float, y: float, z: float, w: float, h: float, r: float, color: Color) -> void:
	var e := r*.5
	var path := PackedVector3Array()
	for p: Vector2 in [Vector2(1,-1),Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)]:
		path.push_back(Vector3(x+p.x*w*.5,y+p.y*h*.5,z))
	Front.mould(_s,path,Vector3.BACK,PackedVector2Array([Vector2(0,-e),Vector2(r,-e),Vector2(r,.3*e),Vector2(.8*r,.8*e),Vector2(.5*r,e),
			Vector2(.2*r,.8*e),Vector2(0,.3*e)]),color)


# Every point twice: so the corners of a moulding stay sharp where it really turns, and the hollows stay round.
func _crisp(section: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for p: Vector2 in section:
		points.append_array([p,p])
	return points


# A moulding along the wall. Its section lists (up, out), from the upper back edge round the front to the lower one.
func _run(from: float, to: float, y: float, section: Array, tint: Color) -> void:
	Front.mould(_s,PackedVector3Array([Vector3(from,y,0),Vector3(to,y,0)]),Vector3.BACK,_crisp(section),tint)


# The cornice runs round a whole room in one piece, with a mitre in every corner. `way`: the corners as (east,
# north), counterclockwise. The sections list (into the room, up).
func _crown(way: Array[Vector2]) -> void:
	var path := PackedVector3Array()
	for i in way.size()+1:
		var p := way[i%way.size()]
		path.push_back(Vector3(p.x,0,-p.y))
	for band: Array in [
			[IVORY,[Vector2(0,5.148),Vector2(.056,5.148),Vector2(.068,5.154),Vector2(.082,5.168),Vector2(.088,5.182),Vector2(.088,5.19),Vector2(0,5.19)]],
			[BRASS,[Vector2(0,5.19),Vector2(.08,5.19),Vector2(.092,5.194),Vector2(.098,5.206),Vector2(.092,5.218),Vector2(.08,5.222),
					Vector2(.068,5.23),Vector2(.068,5.302),Vector2(0,5.302)]],
			[WALNUT,[Vector2(0,5.3),Vector2(.112,5.3),Vector2(.116,5.306),Vector2(.116,5.324),Vector2(.104,5.33),Vector2(.104,5.346),
					Vector2(.107,5.39),Vector2(.115,5.432),Vector2(.128,5.468),Vector2(.146,5.494),Vector2(.158,5.504),Vector2(.158,5.518),
					Vector2(.166,5.526),Vector2(.172,5.544),Vector2(.172,5.602),Vector2(0,5.602)]]]:
		Front.mould(_s,path,Vector3.UP,_crisp(band[1]),band[0])
	# A row of small blocks carries it. They sit in its shade: a cut edge would not show.
	_s.edge = 0
	for i in way.size():
		var on := path[i].direction_to(path[i+1])
		var into := Vector3.UP.cross(on)
		var run := path[i].distance_to(path[i+1])
		var count := roundi((run-.24)/.11)
		for j in count:
			_s.box(path[i]+on*lerpf(.12,run-.12,(j+.5)/count)+into*.085+Vector3.UP*5.268,(on.abs()*.06+into.abs()*.04+Vector3.UP*.058),BRASS)
	_s.edge = .004


# The rail on top of the low marble panels.
func _chair_rail(lo: float, hi: float) -> void:
	_run(lo+.006,hi-.006,1.1585,[Vector2(.099,0),Vector2(.099,.1),Vector2(.088,.1),Vector2(.08,.092),Vector2(.066,.074),Vector2(.052,.063),
			Vector2(.042,.06),Vector2(.038,.068),Vector2(.028,.072),Vector2(.018,.068),Vector2(.014,.058),Vector2(0,.055),Vector2(0,0)],IVORY)
	_run(lo+.012,hi-.012,1.2535,[Vector2(.033,0),Vector2(.033,.106),Vector2(.027,.1155),Vector2(.0165,.1195),Vector2(.006,.1155),
			Vector2(0,.106),Vector2(0,0)],GILT)


func _finish_wall(lo: float, hi: float, bays: int, skirt := true) -> void:
	var w := (hi-lo)/bays
	if skirt:
		_box((lo+hi)/2,.665,.021,hi-lo,1.04,.048,MARBLE)
		_chair_rail(lo,hi)
		_run(lo+.006,hi-.006,0,[Vector2(.2465,0),Vector2(.2465,.052),Vector2(.238,.056),Vector2(.226,.068),Vector2(.212,.084),Vector2(.197,.092),
				Vector2(.186,.096),Vector2(.174,.09),Vector2(.17,.096),Vector2(0,.096),Vector2(0,0)],IVORY)
	for j in bays:
		var x := lo+w*(j+.5)
		if skirt:
			_frame(x,.69,.054,w-.112,.812,.052,IVORY)
			_frame(x,.69,.068,w-.218,.706,.017,BRASS)
		_frame(x,3.21,.025,w-.127,3.62,.066,WINE)
		_frame(x,3.21,.049,w-.225,3.520,.023,GILT)
		_frame(x,3.21,.024,w-.34,3.406,.036,ROSE)
		Front.rosette(_s,Vector3(x,4.796,.012),.093,6,BRASS)


# A green stone in a moulded ring. The house's letter goes on some of them.
func _medallion(at: Vector3, r: float, rim: Color) -> void:
	var profile := []
	for stop: Variant in [rim,Vector2(.985,0),Vector2(1,.07),Vector2(.985,.14),Vector2(.94,.19),Vector2(.89,.19),Vector2(.85,.15),
			GILT,Vector2(.845,.17),Vector2(.82,.21),Vector2(.785,.21),Vector2(.765,.17),JADE,Vector2(.76,.15),Vector2(.66,.185),Vector2(.4,.205),Vector2(0,.21)]:
		profile.append(stop*r if stop is Vector2 else stop)
	_s.turn(at,Vector3.BACK,profile,40)


# The letter of the house, cut from a plate of metal. `at`: the middle of its back.
func _initial(at: Vector3, height: float) -> void:
	var text := TextMesh.new()
	text.font = ThemeDB.fallback_font
	text.font_size = 64
	text.curve_step = 1.0
	text.depth = .03
	text.text = "B"
	var bounds := text.get_aabb()
	var back := bounds.get_center()*Vector3(1,1,0)+Vector3.BACK*bounds.position.z
	var corners := text.get_faces()
	for i in range(0,corners.size(),3):
		var p: Array[Vector3] = []
		for j: int in [0,2,1]:
			p.append(at+(corners[i+j]-back)*height/bounds.size.y)
		var front := (p[1]-p[0]).cross(p[2]-p[0]).normalized().z
		if front > -.5:
			_b._face(p[0],p[1],p[2],LIGHT if front > .5 else BRASS,Vector3.INF)


# A doorway between two rooms: fluted pilasters, a lintel with a flower over each of them, and a gilt arch on top,
# entirely above the opening that people walk through.
func _portal(x: float, width: float) -> void:
	var shaft := [Vector2(.0795,-.02),Vector2(.0795,.1),Vector2(.0735,.106)]
	for groove: float in [.041,0.0,-.041]:
		for p: Vector2 in [Vector2(.0145,.106),Vector2(.011,.097),Vector2(0,.0925),Vector2(-.011,.097),Vector2(-.0145,.106)]:
			shaft.append(p+Vector2(groove,0))
	shaft.append_array([Vector2(-.0735,.106),Vector2(-.0795,.1),Vector2(-.0795,-.02)])
	for s: int in [-1,1]:
		var edge := x+s*(width*.5+.083)
		Front.course(_s,Vector3(edge,0,.045),Vector2(.2,.16),[MARBLE,Vector2(0,0),Vector2(0,.1),Vector2(-.008,.108)],.006)
		Front.course(_s,Vector3(edge,.108,.045),Vector2(.172,.132),[BRASS,Vector2(.014,0),Vector2(.026,.006),Vector2(.032,.018),Vector2(.03,.032),
				Vector2(.02,.042),Vector2(.008,.046),Vector2(.004,.056),Vector2(.008,.066),Vector2(.018,.07),Vector2(.022,.08),Vector2(.018,.09),
				Vector2(.004,.096),Vector2(-.002,.112)],.006)
		Front.mould(_s,PackedVector3Array([Vector3(edge,.21,0),Vector3(edge,2.9,0)]),Vector3.BACK,_crisp(shaft),MARBLE)
		Front.course(_s,Vector3(edge,2.888,.045),Vector2(.166,.126),[BRASS,Vector2(-.002,0),Vector2(.01,.004),Vector2(.014,.012),Vector2(.01,.02),
				Vector2(0,.026),Vector2(.002,.05),Vector2(.01,.074),Vector2(.026,.092),Vector2(.036,.1),Vector2(.036,.12)],.006)
		_box(edge,3.094,.066,.178,.172,.176,MARBLE)
		Front.rosette(_s,Vector3(edge,3.094,.158),.066,8,BRASS,.6)
	_run(x-width*.5-.22,x+width*.5+.22,3.0075,[Vector2(.172,-.03),Vector2(.172,.142),Vector2(.164,.15),Vector2(.15,.15),Vector2(.142,.14),
			Vector2(.134,.136),Vector2(.084,.136),Vector2(.078,.13),Vector2(.078,.122),Vector2(0,.122),Vector2(0,-.03)],MARBLE)
	Front.course(_s,Vector3(x,3.178,.04),Vector2(width+.378,.16),[GILT,Vector2(0,0),Vector2(.034,0),Vector2(.036,.01),Vector2(.046,.014),Vector2(.052,.026),
			Vector2(.064,.036),Vector2(.074,.04),Vector2(.078,.046),Vector2(.078,.056),Vector2(.07,.063)],.006,1,-.015)
	var arch := PackedVector3Array()
	for i in 41:
		var a := PI*i/40
		arch.push_back(Vector3(x+cos(a)*width*.53,3.234+.85*sin(a),0))
	Front.mould(_s,arch,Vector3.BACK,_crisp([Vector2(.042,0),Vector2(.042,.05),Vector2(.034,.058),Vector2(.022,.058),Vector2(.018,.068),
			Vector2(.006,.082),Vector2(-.012,.088),Vector2(-.028,.084),Vector2(-.036,.074),Vector2(-.042,.07),Vector2(-.042,0)]),GILT)
	Front.wedge(_s,Vector3(x,3.584,0),Vector2(.435,.6),Vector2(PI*.5-.11,PI*.5+.11),Vector2(0,.112),BRASS,.01)
	_medallion(Vector3(x,3.594,.03),.285,BRASS)
	_initial(Vector3(x,3.594,.086),.251)


# Marble covers the thickness of the wall in such a doorway. The side of the hall draws it.
func _lining(x: float, width: float) -> void:
	for s: int in [-1,1]:
		_box(x+s*(width*.5-.003),1.498,-.06,.012,2.996,.124,MARBLE)
	_box(x,2.997,-.06,width,.012,.124,MARBLE)


# A moulded frame round an opening. The path runs round it counterclockwise.
func _architrave(path: Array, size: float, deep: float, tint: Color) -> void:
	var section := []
	for p: Vector2 in [Vector2(.5,0),Vector2(.5,.48),Vector2(.44,.6),Vector2(.35,.62),Vector2(.28,.52),Vector2(.25,.52),Vector2(.22,.68),Vector2(-.16,.72),
			Vector2(-.21,.82),Vector2(-.28,.95),Vector2(-.39,1),Vector2(-.47,.95),Vector2(-.5,.8),Vector2(-.5,0)]:
		section.append(p*Vector2(size,deep))
	Front.mould(_s,PackedVector3Array(path),Vector3.BACK,_crisp(section),tint)


# An arched window in a square frame of dark wood: a gilt bead follows the arch, and a flower fills each corner.
# `foot`: where the frame stands. The stone reveals are part of the exterior batch.
func _arched(x: float, foot: float, spring: float, r: float) -> void:
	var half := r+.036
	var top := spring+half
	_architrave([Vector3(x+half,foot,0),Vector3(x+half,top,0),Vector3(x-half,top,0),Vector3(x-half,foot,0)],.108,.088,WALNUT)
	Front.mould(_s,Front.arc(Vector3(x,spring,0),r-.01,0,PI,32),Vector3.BACK,_crisp([Vector2(.016,0),Vector2(.016,.022),Vector2(.008,.032),
			Vector2(-.004,.032),Vector2(-.012,.022),Vector2(-.016,.012),Vector2(-.016,0)]),GILT)
	for side: int in [-1,1]:
		Front.rosette(_s,Vector3(x+side*r*.835,spring+r*.835,.004),r*.125,8,GILT,.7)


# The room side of a bay: a tall window with a small one over it.
func _french_casing(x: float) -> void:
	for arch: Vector3 in [Vector3(.56,2.90,.60),Vector3(3.90,4.60,.42)]:
		_arched(x,arch.x,arch.y,arch.z)
		for side: int in [-1,1]:
			Front.course(_s,Vector3(x+side*(arch.z+.036),arch.y,.042),Vector2(.112,.1),[BRASS,Vector2(0,0),Vector2(.012,.006),Vector2(.016,.018),Vector2(.01,.028),
					Vector2(.006,.034),Vector2(.017,.044),Vector2(.017,.056),Vector2(.004,.062)],.006,1,-.01)
		# The sideboard ends 10 cm short of the parlour opening.
		Front.course(_s,Vector3(x,arch.x-.118,.04),Vector2(2*arch.z+.06,.104),[MARBLE,Vector2(-.01,0),Vector2(.004,.006),Vector2(.012,.024),Vector2(.028,.042),Vector2(.032,.056),
				BRASS,Vector2(.044,.058),Vector2(.05,.066),Vector2(.05,.076),Vector2(.044,.084),MARBLE,Vector2(.05,.086),Vector2(.052,.096),
				Vector2(.052,.114),Vector2(.044,.124),Vector2(.02,.126)],.008,1,-.015)


# Side and rear lights keep a broad, uninterrupted view below the transom.
func _casement(x: float,w: float) -> void:
	# Cover 6 mm of reveal on all four edges, including the two jambs.
	var half := w*.5+.09
	_architrave([Vector3(x+half,1.2,0),Vector3(x+half,4.22,0),Vector3(x-half,4.22,0),Vector3(x-half,1.2,0),Vector3(x+half,1.2,0)],.096,.083,WALNUT)
	_frame(x,2.71,.06,w+.112,2.952,.024,GILT)
	Front.course(_s,Vector3(x,1.119,.05),Vector2(w+.186,.126),[MARBLE,Vector2(-.02,0),Vector2(.004,.006),Vector2(.012,.022),Vector2(.026,.036),Vector2(.034,.042),
			Vector2(.04,.05),Vector2(.05,.054),Vector2(.052,.062),Vector2(.052,.1),Vector2(.044,.11),Vector2(.01,.112)],.008,1,-.015)
	_box(x,3.521,.021,w+.016,.042,.059,BRASS)
	for side: int in [-1,1]:
		_box(x+side*w*.21,3.836,.021,.033,.588,.05,WALNUT)
	Front.course(_s,Vector3(x,4.225,.035),Vector2(w+.26,.09),[IVORY,Vector2(0,0),Vector2(.02,.002),Vector2(.026,.012),Vector2(.026,.05),Vector2(.034,.056),
			Vector2(.036,.07),GILT,Vector2(.044,.076),Vector2(.05,.092),Vector2(.062,.106),Vector2(.07,.112),Vector2(.0725,.12),Vector2(.0725,.132),
			Vector2(.064,.14)],.006,1,-.013)
	# On the shelf stands a green stone between two scrolls, far forward: from below the shelf would hide them.
	_medallion(Vector3(x,4.488,.098),.13,BRASS)
	for side: int in [-1,1]:
		var scroll := []
		for p: Vector2 in [Vector2(.108,.075),Vector2(.158,.118),Vector2(.22,.112),Vector2(.275,.066),Vector2(.33,.026),Vector2(.39,.017),Vector2(.432,.044),
				Vector2(.424,.084),Vector2(.39,.092),Vector2(.374,.068),Vector2(.391,.053)]:
			scroll.append(Vector3(x+side*p.x,4.365+p.y,.118))
		_s.pipe(Solids.flow(scroll,3),.019,.0095,GILT,8)
		_s.ball(scroll[-1],Vector3.ONE*.016,GILT,10,6)


func _hall() -> void:
	_crown([Vector2(7,0),Vector2(15,0),Vector2(15,17),Vector2(7,17)])
	# Both faces of the long partitions. Local x runs north on the west wall.
	_b.frame = Transform3D(Basis(Vector3.UP,PI/2),Vector3(7,0,0))
	_finish_wall(.04,2.065,1)
	_portal(3.7,3)
	_lining(3.7,3)
	_finish_wall(5.39,16.94,6)
	_sconce(7.25)
	_sconce(10.75)
	_picture(9.075,3.15,1.45,2.12,_peaks)
	_picture(14.08,3.15,1.57,2.12,_fields)
	_b.frame = Transform3D(Basis(Vector3.UP,-PI/2),Vector3(15,0,-17))
	_finish_wall(.06,2.33,1)
	_portal(3.75,2.5)
	_lining(3.75,2.5)
	_finish_wall(5.18,11.61,4)
	_portal(13.3,3)
	_lining(13.3,3)
	_finish_wall(14.94,16.96,1)
	_sconce(6.25)
	_sconce(9.75)
	# The front windows are in the long wall opposite the gallery. A
	# narrower pier keeps the switch and outlet below the two sconces.
	_b.frame = Transform3D(Basis(Vector3.UP,PI),Vector3(22,0,0))
	for side: int in [-1,1]:
		_french_casing(11+side*3.1)
		_sconce(11+side*1.79)
		_frame(11+side*1.79,3.03,.033,1.088,2.527,.051,GILT)
		# The low panels by the door leave room for the switch and the outlet.
		_chair_rail(11+side*1.88-.52,11+side*1.88+.52)
		_box(11+side*1.88,.755,.0255,.9,.6,.03,MARBLE)
		_frame(11+side*1.88,.755,.044,1.0,.7,.052,IVORY)
		_frame(11+side*1.88,.755,.058,.894,.594,.017,BRASS)
		# The round windows.
		var eye := Vector3(11+side*2.05,4.85,0)
		_frame(eye.x,eye.y,.028,.56,.56,.08,WALNUT)
		Front.mould(_s,Front.arc(eye,.231,0,TAU,32),Vector3.BACK,_crisp([Vector2(.013,0),Vector2(.013,.02),Vector2(.004,.029),Vector2(-.007,.026),
				Vector2(-.013,.014),Vector2(-.013,0)]),GILT)
		for i in 4:
			var stud := Vector3(.2,.2,.004).rotated(Vector3.BACK,PI*.5*i)
			_s.ball(eye+stud,Vector3(.022,.022,.014),GILT,12,6)
	# Round the front door: a frame of wood, a shelf over it, and the fan window that stands on the shelf.
	_architrave([Vector3(12.056,0,0),Vector3(12.056,2.36,0),Vector3(9.944,2.36,0),Vector3(9.944,0,0)],.1,.056,WALNUT)
	Front.course(_s,Vector3(11,2.309,.03),Vector2(2.16,.08),[BRASS,Vector2(0,0),Vector2(.02,.005),Vector2(.025,.017),Vector2(.034,.023),Vector2(.042,.038),
			Vector2(.056,.052),Vector2(.064,.058),Vector2(.066,.066),Vector2(.066,.082),Vector2(.056,.094)],.006,1,-.015)
	_arched(11,2.4,2.41,.8)
	_frame(11,4.115,.058,1.763,1.56,.077,GILT)
	_medallion(Vector3(11,4.115,.03),.682,WALNUT)
	for i in 44:
		_s.ball(Vector3(11,4.115,.16)+Vector3(.624,0,0).rotated(Vector3.BACK,TAU*i/44),Vector3(.018,.018,.016),GILT,8,4)
	_initial(Vector3(11,4.115,.165),.64)
	_b.frame = Transform3D.IDENTITY
	for z: float in [-2.15,-5.26,-8.81,-12.14,-15.27]:
		Front.mould(_s,PackedVector3Array([Vector3(7.01,5.423,z),Vector3(14.99,5.423,z)]),Vector3.UP,_crisp([Vector2(-.0855,.17),Vector2(-.0855,.05),
				Vector2(-.074,.044),Vector2(-.06,.016),Vector2(-.052,0),Vector2(.052,0),Vector2(.06,.016),Vector2(.074,.044),Vector2(.0855,.05),
				Vector2(.0855,.17)]),WALNUT)
		_s.strut(Vector3(7.01,5.421,z),Vector3(14.99,5.421,z),.015,BRASS,12)
	for s: int in [-1,1]:
		_b.made = MADE_RUG
		for d: float in [.627,.682,.752]:
			_box(11+s*d,.015,-5.468,.026 if d == .682 else .011,.004,10.816,GILT)
		_b.made = MADE_MANOR
		_plinth(Vector3(11+s*2.85,0,-1.65))


# The brass on the marble block that carries an urn: a foot, a cap, and a panel with a flower on every side.
func _plinth(at: Vector3) -> void:
	Front.course(_s,at,Vector2(.72,.72),[BRASS,Vector2(.026,0),Vector2(.034,.006),Vector2(.034,.052),Vector2(.03,.062),Vector2(.034,.074),Vector2(.034,.086),
			Vector2(.018,.098),Vector2(.013,.114),Vector2(.018,.13),Vector2(.023,.14),Vector2(.021,.156),Vector2(.01,.17),Vector2(-.006,.19)],.008)
	Front.course(_s,at+Vector3.UP*.981,Vector2(.72,.72),[BRASS,Vector2(-.006,0),Vector2(.008,.004),Vector2(.013,.014),Vector2(.024,.026),Vector2(.031,.034),
			Vector2(.033,.044),Vector2(.033,.056),Vector2(.026,.066),Vector2(-.004,.07)],.008)
	for i in 4:
		_s.frame = Transform3D(Basis(Vector3.UP,PI*.5*i),at)
		_frame(0,.59,.354,.52,.614,.032,GILT)
		Front.rosette(_s,Vector3(0,.59,.352),.1,8,GILT,.5)
	_s.frame = Transform3D.IDENTITY


# A painting in a carved frame. `paint` draws its canvas: a size, then the shapes from the back to the front.
func _picture(x: float, y: float, w: float, h: float, paint: Callable) -> void:
	var wall := _b.frame
	var hung := wall.translated_local(Vector3(x,y,0))
	_b.frame = hung
	var around := func(wide: float) -> PackedVector3Array:
		var half := Vector3(w+wide,h+wide,0)*.5
		return PackedVector3Array([half*Vector3(1,-1,0),half,half*Vector3(-1,1,0),-half,half*Vector3(1,-1,0)])
	Front.mould(_s,around.call(.118),Vector3.BACK,_crisp([Vector2(.05,.02),Vector2(.05,.074),Vector2(.036,.088),Vector2(.016,.106),Vector2(-.008,.118),Vector2(-.03,.119),
			Vector2(-.043,.11),Vector2(-.05,.094),Vector2(-.05,.02)]),WALNUT)
	Front.mould(_s,around.call(.047),Vector3.BACK,_crisp([Vector2(.0235,.07),Vector2(.0235,.098),Vector2(.018,.103),Vector2(.006,.105),Vector2(-.002,.113),
			Vector2(-.012,.121),Vector2(-.02,.12),Vector2(-.0235,.112),Vector2(-.0235,.07)]),GILT)
	Front.mould(_s,around.call(-.022),Vector3.BACK,_crisp([Vector2(.0095,.068),Vector2(.0095,.096),Vector2(.005,.101),Vector2(-.0095,.102),Vector2(-.0095,.068)]),IVORY)
	for i in 4:
		# A block hides each mitre and carries a flower.
		_b.frame = hung.translated_local(Vector3((w+.1)*(.5 if i%2 else -.5),(h+.1)*(.5 if i > 1 else -.5),0))
		_s.raise(Solids.plate(Vector2(.142,.142),.012,2),Vector2.ZERO,[GILT,Vector2(0,.02),Vector2(0,.12),Vector2(.05,.128),Vector2(.16,.128),Vector2(.2,.124),Vector2(1,.124)])
		Front.rosette(_s,Vector3.BACK*.125,.052,8,GILT,.7)
	# A small plate for a name, still blank.
	_b.frame = hung.translated_local(Vector3(0,-(h+.118)*.5-.012,.108))
	_s.raise(Solids.plate(Vector2(.24,.052),.012,2),Vector2.ZERO,[BRASS,Vector2(0,0),Vector2(0,.013),Vector2(.06,.0155),Vector2(1,.0155)])
	for side: int in [-1,1]:
		_s.ball(Vector3(.104*side,0,.0155),Vector3(.005,.005,.003),GILT,8,4)
	_b.frame = hung.translated_local(Vector3.BACK*.07)
	_b.made = MADE_CANVAS
	paint.call(Vector2(w,h))
	_b.frame = wall
	_b.made = MADE_MANOR


# One flat shape of a painting. The outline is in parts of the canvas, from its middle. The paint runs from `high`
# at its top to `low` at its foot.
func _daub(size: Vector2, layer: int, outline: Array, high: Color, low: Color) -> void:
	var reach := Rect2(outline[0],Vector2.ZERO)
	for p: Vector2 in outline:
		reach = reach.expand(p)
	for points in Geometry2D.intersect_polygons(PackedVector2Array(outline),
			PackedVector2Array([Vector2(-.5,-.5),Vector2(.5,-.5),Vector2(.5,.5),Vector2(-.5,.5)])):
		var ids := Geometry2D.triangulate_polygon(points)
		for i in range(0,ids.size(),3):
			var corner: Array[Vector3] = []
			for j in 3:
				corner.append(Vector3(points[ids[i+j]].x*size.x,points[ids[i+j]].y*size.y,layer*.0022))
			if (corner[1]-corner[0]).cross(corner[2]-corner[0]).z < 0:
				corner.reverse()
			_b.face(corner[0],corner[1],corner[2],AZURE)
			for j in 3:
				_b._colors[_b._colors.size()-3+j] = low.lerp(high,(corner[j].y/size.y-reach.position.y)/reach.size.y)


# The sky, from the top of the canvas to its foot. In one piece its middle would come out lighter than the mix of the
# two colours, and every glow on it would show a dark edge.
func _sky(size: Vector2, high: Color, low: Color) -> void:
	for i in 12:
		var a := i/12.0
		var b := (i+1)/12.0
		_daub(size,0,[Vector2(-.5,a-.5),Vector2(.5,a-.5),Vector2(.5,b-.5),Vector2(-.5,b-.5)],low.lerp(high,b),low.lerp(high,a))


# The sun or the moon, or its glow: a round of `core` that fades into the sky behind it. A glow is large and fades
# in steps, fast at first and then slowly. So its edge does not show.
func _orb(size: Vector2, layer: int, at: Vector2, r: float, core: Color, high: Color, low: Color) -> void:
	var hub := Vector3(at.x*size.x,at.y*size.y,layer*.0022)
	var sides := 36 if r > .01 else 8
	var steps := 5 if r > .1 else 1
	for j in steps:
		for i in sides:
			var rim: Array[Vector3] = []
			for at_rim: Vector2i in [Vector2i(i,j),Vector2i(i,j+1),Vector2i(i+1,j+1),Vector2i(i+1,j)]:
				rim.append(hub+Vector3(cos(TAU*at_rim.x/sides),sin(TAU*at_rim.x/sides),0)*r*size.y*at_rim.y/steps)
			if j:
				_b.face(rim[0],rim[1],rim[2],AZURE,rim[3])
			else:
				rim.pop_back()
				_b.face(rim[0],rim[1],rim[2],AZURE)
			var first := _b._colors.size()-rim.size()
			for k in rim.size():
				_b._colors[first+k] = low.lerp(high,rim[k].y/size.y+.5).lerp(core,pow(1.0-rim[k].distance_to(hub)/(r*size.y),2.0))


# A soft line through these points, for hills and sails.
func _curve(points: Array, steps := 5) -> Array:
	var line := [points[0]]
	for i in points.size()-1:
		for j in range(1,steps+1):
			line.append(points[i].cubic_interpolate(points[i+1],points[maxi(i-1,0)],points[mini(i+2,points.size()-1)],float(j)/steps))
	return line


# Land or water from this line down to the foot of the canvas.
func _land(size: Vector2, layer: int, line: Array, high: Color, low: Color) -> void:
	_daub(size,layer,_curve(line)+[Vector2(.5,-.5),Vector2(-.5,-.5)],high,low)


# A tree drawn as one outline: its right side from the top down, then the same on the left. `foot`: where it stands.
func _tree(size: Vector2, layer: int, foot: Vector2, tall: float, side: Array, high: Color, low: Color) -> void:
	var shape := []
	for p: Vector2 in side:
		shape.append(foot+Vector2(p.x*size.y/absf(size.x),p.y)*tall)
	for i in range(side.size()-1,-1,-1):
		if side[i].x > 0.0:
			shape.append(foot+Vector2(-side[i].x*size.y/absf(size.x),side[i].y)*tall)
	_daub(size,layer,shape,high,low)


# Light on water: short strokes under the sun or the moon, wider as they come nearer.
func _glints(size: Vector2, layer: int, at: Vector2, tint: Color) -> void:
	for i in 6:
		var wide := .035+.012*i+(.018 if i%2 else 0.0)
		var p := at+Vector2(.012*(i%3-1),-.022*i-.0016*i*i)
		_daub(size,layer,[p+Vector2(-wide,0),p+Vector2(-wide*.3,-.0045),p+Vector2(wide*.6,-.0035),p+Vector2(wide,0),p+Vector2(wide*.3,.0045),p+Vector2(-wide*.6,.0035)],tint,tint)


# Night over a mountain lake.
func _peaks(size: Vector2) -> void:
	var high := NIGHT.lerp(AZURE,.45)
	var low := AZURE.lerp(SAGE,.75)
	_sky(size,high,low)
	for i in 26:
		var at := Vector2(fposmod(i*.755+.1,1.0)*.94-.47,.475-.32*fposmod(i*.57+.3,1.0))
		if at.distance_to(Vector2(-.2,.27)) > .2:
			_orb(size,1,at,.0025+.0015*(i%3),MOON.lightened(.6),MOON,MOON)
	_orb(size,1,Vector2(-.2,.27),.23,AZURE.lerp(MOON,.45),high,low)
	_orb(size,2,Vector2(-.2,.27),.082,MOON.lightened(.35),MOON,MOON)
	_land(size,3,[Vector2(-.5,-.02),Vector2(-.36,.07),Vector2(-.24,.0),Vector2(-.1,.1),Vector2(.02,.03),Vector2(.2,.12),Vector2(.36,.05),Vector2(.5,.13)],
			STORM.lerp(SAGE,.35),AZURE.lerp(SAGE,.7))
	# The great peak: its light side, its shadow, and the snow on both.
	_daub(size,4,[Vector2(-.46,-.3),Vector2(-.28,-.08),Vector2(-.2,-.05),Vector2(-.04,.13),Vector2(.02,.15),Vector2(.14,.31),Vector2(.22,.2),Vector2(.27,.2),
			Vector2(.4,0),Vector2(.5,-.06),Vector2(.5,-.3)],SAGE.lerp(STORM,.35),STORM.lerp(SAGE,.4))
	_daub(size,5,[Vector2(.14,.31),Vector2(.22,.2),Vector2(.27,.2),Vector2(.4,0),Vector2(.5,-.06),Vector2(.5,-.3),Vector2(.1,-.3),Vector2(.17,-.12),
			Vector2(.1,0),Vector2(.16,.09),Vector2(.112,.2)],STORM.lerp(NIGHT,.35),STORM.lerp(NIGHT,.1))
	_daub(size,6,[Vector2(.14,.31),Vector2(.05,.19),Vector2(.066,.165),Vector2(.082,.193),Vector2(.098,.15),Vector2(.112,.2)],MOON.lightened(.75),MOON.lightened(.5))
	_daub(size,6,[Vector2(.14,.31),Vector2(.112,.2),Vector2(.135,.17),Vector2(.152,.202),Vector2(.178,.155),Vector2(.196,.2),Vector2(.216,.205)],SAGE.lightened(.4),SAGE.lightened(.1))
	# The lake with the light of the moon on it.
	_land(size,7,[Vector2(-.5,-.19),Vector2(.5,-.19)],AZURE.lerp(SAGE,.75),AZURE)
	_glints(size,8,Vector2(-.2,-.215),MOON.lerp(SAGE,.15))
	_daub(size,8,_curve([Vector2(-.5,-.07),Vector2(-.38,-.1),Vector2(-.3,-.15),Vector2(-.27,-.192)])+[Vector2(-.5,-.2)],JADE,JADE.lerp(NIGHT,.5))
	_daub(size,8,_curve([Vector2(.02,-.2),Vector2(.14,-.17),Vector2(.3,-.12),Vector2(.5,-.08)])+[Vector2(.5,-.21)],JADE,JADE.lerp(NIGHT,.5))
	var fir := [Vector2(0,1),Vector2(.1,.77),Vector2(.05,.79),Vector2(.16,.51),Vector2(.08,.54),Vector2(.21,.24),Vector2(.1,.28),Vector2(.25,-.01),Vector2(.03,.04),Vector2(.03,-.05)]
	for spot: Vector3 in [Vector3(.12,-.2,.12),Vector3(.2,-.19,.16),Vector3(.29,-.18,.13),Vector3(.38,-.19,.19),Vector3(.45,-.17,.15),Vector3(-.36,-.18,.13),Vector3(-.45,-.18,.17)]:
		_tree(size,9,Vector2(spot.x,spot.y),spot.z,fir,JADE.lerp(NIGHT,.25),NIGHT.lerp(JADE,.35))
	for spot: Vector3 in [Vector3(-.3,-.44,.27),Vector3(.33,-.44,.32),Vector3(-.4,-.47,.4),Vector3(.43,-.47,.44)]:
		_tree(size,10,Vector2(spot.x,spot.y),spot.z,fir,NIGHT.lerp(JADE,.4),NIGHT)
	_land(size,11,[Vector2(-.5,-.37),Vector2(-.3,-.4),Vector2(-.05,-.46),Vector2(.2,-.42),Vector2(.5,-.36)],NIGHT.lerp(JADE,.35),NIGHT.darkened(.25))


# A road through green fields, with a farm on the hill.
func _fields(size: Vector2) -> void:
	var high := AZURE.lerp(SAGE,.4)
	var low := MOON.lerp(SAGE,.2)
	_sky(size,high,low)
	_orb(size,1,Vector2(.2,.17),.25,MOON.lightened(.3),high,low)
	_orb(size,2,Vector2(.2,.17),.062,MOON.lightened(.65),MOON.lightened(.45),MOON.lightened(.45))
	for cloud: Vector3 in [Vector3(-.22,.34,1.0),Vector3(.26,.4,.7),Vector3(-.36,.2,.6)]:
		var shape := []
		for p: Vector2 in _curve([Vector2(-.2,0),Vector2(-.15,.016),Vector2(-.09,.012),Vector2(-.05,.04),Vector2(.02,.046),Vector2(.06,.022),Vector2(.13,.02),Vector2(.2,0)],4):
			shape.append(Vector2(cloud.x,cloud.y)+p*cloud.z)
		_daub(size,3,shape,MOON.lightened(.7),MOON.lerp(SAGE,.25))
	_land(size,4,[Vector2(-.5,.05),Vector2(-.32,.12),Vector2(-.12,.06),Vector2(.1,.11),Vector2(.32,.06),Vector2(.5,.12)],STORM.lerp(SAGE,.75),SAGE)
	_land(size,5,[Vector2(-.5,-.03),Vector2(-.28,.03),Vector2(-.02,-.02),Vector2(.24,.03),Vector2(.5,-.02)],SAGE.lerp(JADE,.35),JADE)
	# The farm: a barn and a house with red roofs.
	for house: Vector3 in [Vector3(-.3,.015,.9),Vector3(-.19,.0,.62)]:
		var at := Vector2(house.x,house.y)
		_daub(size,6,[at+Vector2(-.05,0)*house.z,at+Vector2(.05,0)*house.z,at+Vector2(.05,.036)*house.z,at+Vector2(-.05,.036)*house.z],MOON.lightened(.6),MOON.lerp(SAGE,.2))
		_daub(size,7,[at+Vector2(-.062,.033)*house.z,at+Vector2(.062,.033)*house.z,at+Vector2(.032,.062)*house.z,at+Vector2(-.032,.062)*house.z],ROSE,ROSE.darkened(.25))
		_daub(size,7,[at+Vector2(-.012,.0)*house.z,at+Vector2(.012,.0)*house.z,at+Vector2(.012,.022)*house.z,at+Vector2(-.012,.022)*house.z],STORM,NIGHT)
	_land(size,8,[Vector2(-.5,-.16),Vector2(-.24,-.11),Vector2(.06,-.17),Vector2(.3,-.12),Vector2(.5,-.17)],JADE.lerp(SAGE,.45),JADE.darkened(.15))
	# Rows of a crop on the near hill follow its slope.
	for i in 5:
		var y := -.185-.034*i
		_daub(size,9,_curve([Vector2(.16+.012*i,y-.02),Vector2(.32,y+.012),Vector2(.5,y-.022)],4)+[Vector2(.5,y-.022-.004-.002*i),Vector2(.32,y+.006-.002*i)],MOON.lerp(SAGE,.35),SAGE)
	var left := _curve([Vector2(-.24,-.5),Vector2(-.08,-.39),Vector2(.03,-.31),Vector2(-.02,-.24),Vector2(-.15,-.185),Vector2(-.17,-.135)])
	var right := _curve([Vector2(-.15,-.133),Vector2(-.115,-.18),Vector2(.045,-.23),Vector2(.115,-.31),Vector2(.06,-.39),Vector2(.0,-.5)])
	_daub(size,10,left+right,MOON.lerp(SAGE,.35),MOON.lightened(.35))
	var cypress := _curve([Vector2(0,1),Vector2(.05,.84),Vector2(.095,.56),Vector2(.1,.28),Vector2(.06,.07),Vector2(.018,.03)],3)+[Vector2(.018,-.04)]
	for spot: Vector3 in [Vector3(-.2,-.17,.12),Vector3(-.03,-.17,.15),Vector3(.1,-.235,.22),Vector3(-.17,-.28,.25),Vector3(.21,-.37,.38),Vector3(.33,-.33,.3),Vector3(-.36,-.4,.42)]:
		_tree(size,11,Vector2(spot.x,spot.y),spot.z,cypress,JADE.lerp(NIGHT,.2),NIGHT)
	_daub(size,12,_curve([Vector2(-.5,-.36),Vector2(-.4,-.39),Vector2(-.3,-.445),Vector2(-.24,-.5)])+[Vector2(-.5,-.5)],JADE.darkened(.2),NIGHT)
	_daub(size,12,_curve([Vector2(.08,-.5),Vector2(.2,-.44),Vector2(.36,-.385),Vector2(.5,-.37)])+[Vector2(.5,-.5)],JADE.darkened(.2),NIGHT)


# A sailing boat on its way home.
func _boat(size: Vector2) -> void:
	var high := AZURE.darkened(.12)
	var low := MOON.lerp(ROSE,.3)
	_sky(size,high,low)
	_orb(size,1,Vector2(-.19,.04),.3,MOON.lerp(ROSE,.12),high,low)
	_orb(size,2,Vector2(-.19,.04),.085,MOON.lightened(.55),MOON.lightened(.2),MOON.lightened(.2))
	for line: Vector3 in [Vector3(-.12,.24,.3),Vector3(.24,.3,.22),Vector3(.12,.19,.16),Vector3(-.32,.36,.15)]:
		_daub(size,3,_curve([Vector2(line.x-line.z*.5,line.y),Vector2(line.x-line.z*.1,line.y+.012),Vector2(line.x+line.z*.5,line.y+.003)],4)+[Vector2(line.x,line.y-.006)],
				ROSE.lerp(MOON,.45),ROSE.lerp(AZURE,.3))
	_land(size,3,[Vector2(-.5,.08),Vector2(-.36,.13),Vector2(-.24,.05),Vector2(-.02,.075),Vector2(.16,.045),Vector2(.34,.15),Vector2(.5,.09)],AZURE.lerp(ROSE,.25),AZURE.lerp(SAGE,.55))
	_land(size,4,[Vector2(-.5,.02),Vector2(-.3,.045),Vector2(-.1,.012),Vector2(.2,.02),Vector2(.38,.055),Vector2(.5,.03)],JADE.lerp(AZURE,.4),JADE.lerp(NIGHT,.4))
	_land(size,5,[Vector2(-.5,0),Vector2(.5,0)],SAGE.lerp(MOON,.45),AZURE.darkened(.35))
	_glints(size,6,Vector2(-.19,-.02),MOON.lightened(.35))
	for i in 9:
		var p := Vector2(fposmod(i*.618+.3,1.0)*.8-.4,-.14-.036*i)
		var wide := .05+.008*i
		_daub(size,6,[p+Vector2(-wide,0),p+Vector2(0,-.004),p+Vector2(wide,0),p+Vector2(0,.004)],AZURE.lerp(SAGE,.7),AZURE.lerp(SAGE,.6))
	# The sails, and what the water gives back of them.
	var hull := Vector2(.1,-.16)
	var main := _curve([Vector2(-.012,.5),Vector2(-.1,.3),Vector2(-.17,.06)],8)+[Vector2(-.012,.045)]
	var jib := _curve([Vector2(.012,.45),Vector2(.08,.24),Vector2(.19,.055)],8)+[Vector2(.012,.05)]
	for sail: Array in [main,jib]:
		var image := []
		var shape := []
		for p: Vector2 in sail:
			shape.append(hull+p)
			image.append(hull+Vector2(p.x*1.04,-.07-p.y*.46))
		_daub(size,7,image,SAGE.lerp(MOON,.4),AZURE.lerp(SAGE,.35))
		_daub(size,8,shape,MOON.lightened(.8),MOON.lerp(ROSE,.12).lightened(.25) if sail == jib else MOON.lightened(.4))
	_daub(size,9,[hull+Vector2(-.004,.0),hull+Vector2(.004,.0),hull+Vector2(.003,.535),hull+Vector2(-.003,.535)],WOOD,WALNUT)
	_daub(size,9,[hull+Vector2(-.003,.535),hull+Vector2(-.003,.508),hull+Vector2(-.075,.516)],ROSE,ROSE)
	_daub(size,10,_curve([Vector2(-.09,-.158),Vector2(.1,-.17),Vector2(.31,-.138)],5)+_curve([Vector2(.27,-.19),Vector2(.2,-.222),Vector2(.0,-.224),Vector2(-.06,-.2)],4),WOOD.lightened(.12),NIGHT)
	_daub(size,11,_curve([Vector2(-.092,-.156),Vector2(.1,-.168),Vector2(.312,-.136)],5)+[Vector2(.304,-.148),Vector2(.1,-.18),Vector2(-.084,-.168)],MOON.lightened(.4),MOON)
	# Reeds on the near bank.
	_daub(size,11,_curve([Vector2(-.5,-.38),Vector2(-.36,-.42),Vector2(-.2,-.465),Vector2(-.06,-.5)])+[Vector2(-.5,-.5)],JADE.darkened(.25),NIGHT)
	for i in 9:
		var foot := Vector2(-.47+.036*i,-.43-.007*i)
		var tip := foot+Vector2(.03+.012*(i%4),.2-.055*(i%3)+.02*(i%2))
		_daub(size,12,_curve([foot+Vector2(-.007,0),foot.lerp(tip,.55)+Vector2(-.02,.0),tip],5)+_curve([foot.lerp(tip,.55)+Vector2(-.008,0),foot+Vector2(.007,0)],3),JADE.lerp(NIGHT,.15),NIGHT)


# A wing chair with a buttoned back. It looks to +z and stands on the origin.
func _wing_chair() -> Solids:
	var s := Solids.new()
	s.made = MADE_SEATS
	# Turned feet in brass cups.
	for x: int in [-1,1]:
		for z: float in [.255,-.355]:
			s.turn(Vector3(.27*x,0,z),Vector3.UP,[BRASS,Vector2(.021,0),Vector2(.025,.012),Vector2(.024,.032),WALNUT,Vector2(.026,.036),
					Vector2(.037,.054),Vector2(.039,.068),Vector2(.029,.09),Vector2(.036,.1),Vector2(.036,.114)],10)
	# The seat: a rail of wood, a padded front with a row of nails, and a loose cushion with piping.
	Front.course(s,Vector3(0,.108,-.05),Vector2(.63,.7),[WALNUT,Vector2(0,0),Vector2(.008,.004),Vector2(.01,.016),Vector2(.004,.024),
			WINE,Vector2(.004,.026),Vector2(.014,.05),Vector2(.017,.13),Vector2(.008,.19),Vector2(-.02,.2)],.05,3)
	for i in 13:
		s.ball(Vector3(lerpf(-.27,.27,i/12.0),.147,.312),Vector3(.0095,.0095,.007),GILT,6,3)
	Front.course(s,Vector3(0,.3,.02),Vector2(.5,.64),[RUBY,Vector2(-.012,0),Vector2(.004,.01),Vector2(.009,.03),ROSE,Vector2(.015,.034),Vector2(.018,.04),Vector2(.014,.046),
			RUBY,Vector2(.01,.05),Vector2(.013,.085),Vector2(.009,.118),ROSE,Vector2(.015,.122),Vector2(.018,.128),Vector2(.013,.135),
			RUBY,Vector2(.004,.139),Vector2(-.04,.158),Vector2(-.12,.172),Vector2(-.2,.176)],.06,3)
	# Arms that roll outwards, with a button in front.
	for x: int in [-1,1]:
		Front.course(s,Vector3(.312*x,.28,-.02),Vector2(.066,.62),[WINE,Vector2(0,0),Vector2(.007,.012),Vector2(.007,.26),Vector2(0,.3)],.02,2)
		s.turn(Vector3(.318*x,.606,-.34),Vector3.BACK,[RUBY,Vector2(0,0),Vector2(.062,0),Vector2(.071,.012),Vector2(.071,.626),ROSE,Vector2(.077,.631),
				Vector2(.079,.638),Vector2(.075,.645),Vector2(.064,.646),Vector2(.05,.656),Vector2(.022,.66),BRASS,Vector2(.021,.668),Vector2(.012,.675),Vector2(0,.677)],20)
	# The back leans a little. A shell of dark velvet holds the buttoned front and goes down into the seat. Behind, a
	# piping follows its edge: the chairs turn their backs to the door.
	var lean := Transform3D(Basis(Vector3.RIGHT,-.12),Vector3(0,.4,-.285))
	s.frame = lean
	var top := _curve([Vector2(.3,.5),Vector2(.299,.62),Vector2(.284,.695),Vector2(.24,.752),Vector2(.165,.79),Vector2(.085,.812),Vector2(0,.82)],2)
	var outline := PackedVector2Array([Vector2(.3,-.16),Vector2(.3,-.16)])
	for p: Vector2 in top:
		outline.push_back(p)
	for i in range(top.size()-2,-1,-1):
		outline.push_back(Vector2(-top[i].x,top[i].y))
	outline.append_array([Vector2(-.3,-.16),Vector2(-.3,-.16)])
	s.raise(outline,Vector2(.1,.55),[WINE,Vector2(1,-.148),Vector2(.2,-.146),ROSE,Vector2(.193,-.152),Vector2(.18,-.155),Vector2(.167,-.152),
			WINE,Vector2(.16,-.145),Vector2(.05,-.128),Vector2(0,-.1),Vector2(0,-.02),
			ROSE,Vector2(-.018,-.013),Vector2(-.024,-.002),Vector2(-.018,.009),Vector2(0,.014),RUBY,Vector2(.05,.012),Vector2(1,.0)])
	_buttoned(s,.274,.05,.79,.118)
	# The wings keep the draught away. They open a little, and their front edge sweeps down into the arm.
	var side := _curve([Vector2(-.1,.735),Vector2(-.04,.746),Vector2(.035,.716),Vector2(.094,.642),Vector2(.118,.55),Vector2(.106,.46),Vector2(.084,.385),
			Vector2(.088,.32),Vector2(.125,.272),Vector2(.18,.24)],2)
	side.append_array([Vector2(.18,.2),Vector2(-.1,.2)])
	for x: int in [-1,1]:
		var wing := PackedVector2Array()
		for p: Vector2 in side:
			wing.push_back(Vector2(-p.x*x,p.y))
		if x < 0:
			wing.reverse()
		s.frame = lean*Transform3D(Basis(Vector3.UP,.15*x)*Basis(Vector3.FORWARD*x,Vector3.UP,Vector3.RIGHT*x),Vector3(.298*x,0,.045))
		s.raise(wing,Vector2(.36,.6),[RUBY,Vector2(1,-.034),Vector2(.4,-.036),Vector2(.14,-.031),Vector2(.04,-.022),Vector2(0,-.012),ROSE,Vector2(-.03,-.007),Vector2(-.04,0),
				Vector2(-.03,.007),WINE,Vector2(0,.012),Vector2(.05,.022),Vector2(.16,.029),Vector2(1,.031)])
	s.frame = Transform3D.IDENTITY
	return s


# The padded front of the back: a net with three steps from button to button, so that its folds run along its edges.
# The folds would come out ragged if every square were cut the same way.
func _buttoned(s: Solids, wide: float, low: float, tall: float, drop: float) -> void:
	var across := 18
	var up := 24
	var puff := func(i: float, j: float) -> float:
		return sqrt(absf(sin(PI*(i+j)/6.0)*sin(PI*(i-j)/6.0)))
	var at := func(i: float, j: float) -> Vector3:
		var p := i/across*2.0-1.0
		var q := j/up
		var rim := smoothstep(0.0,.14,1.0-absf(p))*smoothstep(0.0,.1,q)*smoothstep(0.0,.1,1.0-q)
		return Vector3(p*wide,low+q*(tall-low-drop*pow(absf(p),2.6)),.008+(.03*puff.call(i,j)+.02*(1.0-p*p))*rim)
	var first := s._points.size()
	for j in up+1:
		for i in across+1:
			var over: Vector3 = at.call(i+.3,j)-at.call(i-.3,j)
			var on: Vector3 = at.call(i,j+.3)-at.call(i,j-.3)
			s._points.push_back(s.frame*(at.call(i,j) as Vector3))
			s._normals.push_back((s.frame.basis*over.cross(on)).normalized())
			s._colors.push_back(RUBY)
	for j in up:
		for i in across:
			var a := first+j*(across+1)+i
			var c := a+across+1
			if (i/3+j/3)%2:
				s._triangle(a,a+1,c)
				s._triangle(a+1,c+1,c)
			else:
				s._triangle(a,a+1,c+1)
				s._triangle(a,c+1,c)
	if s.made:
		s._piece(first,Vector3.UP)
	# The folds are painted darker, so that they show in a dim room too.
	for i in (across+1)*(up+1):
		s._colors[first+i] = WINE.darkened(.12).lerp(RUBY,smoothstep(.1,.75,puff.call(i%(across+1),i/(across+1))))
	for j in range(1,8):
		for i in range(1,6):
			if (i+j)%2 == 0:
				s.turn(at.call(i*3,j*3),Vector3.BACK,[GILT,Vector2(.0125,0),Vector2(.0095,.0075),Vector2(0,.0125)],10)


# Turned towards the fire.
func _chair(x: float, north: float) -> void:
	if not _armchair:
		_armchair = _wing_chair()
	_armchair.stamp(_b,Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(x,0,-north)))


# The chimney piece, and a brass screen before the fire. The wall is at z = 0.
func _mantel() -> void:
	_b.made = MADE_MANTEL
	for x: float in [7.605,9.395]:
		_box(x,.704,.035,.666,1.262,.09,MARBLE)
		_frame(x,.72,.09,.5,.9,.04,BRASS)
		Front.rosette(_s,Vector3(x,.72,.08),.12,10,BRASS,.5)
		Front.course(_s,Vector3(x,0,.05),Vector2(.7,.12),[IVORY,Vector2(.012,0),Vector2(.012,.15),Vector2(.018,.156),Vector2(.018,.17),Vector2(.008,.184),Vector2(-.002,.206),
				Vector2(-.004,.222),Vector2(-.02,.228)],.006,1,0)
		Front.course(_s,Vector3(x,1.185,.045),Vector2(.68,.1),[BRASS,Vector2(-.004,0),Vector2(.008,.004),Vector2(.012,.014),Vector2(.006,.024),
				Vector2(0,.032),Vector2(.002,.056),Vector2(.012,.084),Vector2(.028,.106),Vector2(.036,.114),Vector2(.036,.134)],.006,1,0)
	# The mouldings of the shelf go round its ends to the wall behind the chimney breast. Its top stays free for things.
	Front.course(_s,Vector3(8.5,1.296,.04),Vector2(2.5,.16),[MARBLE,Vector2(0,0),Vector2(0,.014),Vector2(.014,.02),Vector2(.026,.034),Vector2(.034,.056)],.006,1,-.01)
	Front.course(_s,Vector3(8.5,1.368,-.21),Vector2(2.8,.78),[GILT,Vector2(-.004,0),Vector2(.012,.001),Vector2(.023,.01),Vector2(.027,.025),Vector2(.023,.04),
			Vector2(.012,.049),Vector2(-.004,.05)],.012,2,-.6)
	Front.course(_s,Vector3(8.5,1.452,-.21),Vector2(2.8,.78),[MARBLE,Vector2(-.004,0),Vector2(.014,.001),Vector2(.027,.009),Vector2(.032,.021),Vector2(.029,.034),
			Vector2(.02,.043),Vector2(.006,.0475),Vector2(-.004,.03)],.014,2,-.6)
	# A marble frame closes the brickwork of the opening.
	_architrave([Vector3(9.04,.07,0),Vector3(9.04,1.31,0),Vector3(7.96,1.31,0),Vector3(7.96,.07,0)],.1,.05,IVORY)
	_frame(8.5,.59,.30,1.08,.92,.05,BRASS)
	_b.panel(8.5,.59,.284,1.03,.87,SHADOW)
	# A net of brass wire over the dark sheet.
	for way: int in [-1,1]:
		for i in 15:
			var x := -.91+.13*i
			var from := maxf(-.435,-.515-x)
			var to := minf(.435,.515-x)
			if to-from > .02:
				_s.strut(Vector3(8.5+x+from,.59+way*from,.291),Vector3(8.5+x+to,.59+way*to,.291),.0035,BRASS,5)
	_s.pipe(Solids.flow([Vector3(8.39,1.065,.3),Vector3(8.415,1.105,.3),Vector3(8.5,1.125,.3),Vector3(8.585,1.105,.3),Vector3(8.61,1.065,.3)],4),.0095,.0095,GILT,10)
	for s: int in [-1,1]:
		_s.turn(Vector3(8.5+s*.54,1.045,.30),Vector3.UP,[GILT,Vector2(.028,0),Vector2(.031,.008),Vector2(.026,.016),Vector2(.013,.022),Vector2(.013,.028),Vector2(.027,.042),
				Vector2(.031,.057),Vector2(.025,.073),Vector2(.01,.084),Vector2(.006,.092),Vector2(0,.097)],16)
		for t: int in [-1,1]:
			_s.pipe(Solids.flow([Vector3(8.5+s*.54,.18,.30),Vector3(8.5+s*.54,.15,.30+t*.022),Vector3(8.5+s*.54,.118,.30+t*.06),Vector3(8.5+s*.54,.089,.30+t*.088),
					Vector3(8.5+s*.54,.087,.30+t*.112)],3),.018,.011,BRASS,10)
			_s.ball(Vector3(8.5+s*.54,.088,.30+t*.115),Vector3(.019,.018,.021),GILT,12,8)
	_b.made = MADE_MANOR


func _parlor() -> void:
	# The cornice goes round the chimney breast too.
	_crown([Vector2(0,0),Vector2(6.88,0),Vector2(6.88,17),Vector2(0,17),Vector2(0,9.8),Vector2(.6,9.8),Vector2(.6,7.2),Vector2(0,7.2)])
	_b.frame = Transform3D(Basis(Vector3.UP,PI/2),Vector3.ZERO)
	_finish_wall(.09,3.46,2)
	_casement(4.19,1.16)
	_finish_wall(4.92,7.11,1)
	_finish_wall(9.91,15.0,2,false)
	_casement(15.73,1.16)
	_sconce(5.31)
	_sconce(11.095)
	_picture(2.66,3.12,1.34,1.98,_boat)
	# On the chimney face, leave room for the movable flowers on the mantel.
	_b.frame.origin.x = .60
	_picture(8.5,3.18,1.86,2.19,_fields)
	_mantel()
	# Wall opposite the sofa and the shorter wall by the tea service.
	_b.frame = Transform3D(Basis(Vector3.UP,-PI/2),Vector3(6.88,0,-17))
	_finish_wall(.11,11.61,5)
	_portal(13.3,3)
	_finish_wall(15,16.92,1)
	_sconce(3.56)
	_sconce(8.16)
	_picture(5.86,3.05,1.81,1.895,_peaks)
	_b.frame = Transform3D(Basis.IDENTITY,Vector3(0,0,-17))
	_casement(1.40,1.36)
	_finish_wall(2.23,4.63,1)
	_casement(5.46,1.36)
	_picture(3.44,3.2,1.85,2.01,_boat)
	_b.frame = Transform3D(Basis(Vector3.UP,PI),Vector3(6.88,0,0))
	_finish_wall(.08,1.994,1)
	_sconce(1.08)
	_french_casing(2.78)
	_frame(4.68,2.022,.034,1.55,1.592,.059,GILT)
	_b.frame = Transform3D.IDENTITY
	for z: float in [6.75,10.25]:
		_chair(2.25,z)
	_band(Vector3(4.15,.43,-8.5),Vector2(1.1,1.2),.016)
	for i in 4:
		Front.course(_s,Vector3(3.7 if i%2 else 4.6,.299,-9.0 if i > 1 else -8.0),Vector2(.12,.12),[BRASS,Vector2(-.004,0),Vector2(.007,.002),Vector2(.0125,.008),
				Vector2(.0125,.016),Vector2(.005,.022),Vector2(.005,.03),Vector2(.0095,.036),Vector2(.0095,.043),Vector2(-.004,.049)],.006)


# A gilt bead round the edge of a table top. `at`: its middle, level with the bead.
func _band(at: Vector3, size: Vector2, high: float) -> void:
	var profile := [GILT,Vector2(-.004,-.5*high)]
	for i in 7:
		var t := PI*(i/6.0-.5)
		profile.append(Vector2(cos(t)*high*.55,sin(t)*high*.5))
	profile.append(Vector2(-.004,.5*high))
	Front.course(_s,at,size,profile,.004)


# A bound book. It stands on the origin, and its round back looks to +z. `dress`: how the back is finished.
func _bound(tint: Color, wide: float, tall: float, dress: int, deep := .2) -> Solids:
	var s := Solids.new()
	s.made = MADE_BOOKS
	# One sheet of leather goes round: a board, the back, the other board. First its outside, then its inside.
	var bends := 10
	var hide := func(inset: float) -> PackedVector2Array:
		var line := PackedVector2Array([Vector2(inset-wide*.5,-deep)])
		for i in bends+1:
			var a := PI*i/bends
			line.push_back(Vector2(-cos(a)*(wide*.5-inset),-.012-inset+.016*sin(a)))
		line.push_back(Vector2(wide*.5-inset,-deep))
		return line
	var skin_out: PackedVector2Array = hide.call(0.0)
	var skin_in: PackedVector2Array = hide.call(.0045)
	var rings: Array[PackedVector3Array] = []
	for level: Vector2 in [Vector2(.5,0),Vector2(0,0),Vector2(0,tall),Vector2(.5,tall)]:
		var ring := PackedVector3Array()
		for i in bends+3:
			var p := skin_out[i].lerp(skin_in[i],level.x)
			ring.push_back(Vector3(p.x,level.y,p.y))
		for i in range(bends+2,-1,-1):
			var p := skin_in[i].lerp(skin_out[i],level.x)
			ring.push_back(Vector3(p.x,level.y,p.y))
		rings.push_back(ring)
	s.skin(rings,PackedColorArray([tint,tint,tint,tint]),Vector3.UP)
	s.box(Vector3(0,tall*.5,-.004-deep*.5),Vector3(wide-.009,tall-.014,deep-.02),IVORY)
	# What is on the back follows its curve: (height, how far it stands out) from below, and its colour. The cords run
	# out towards the boards.
	var trim := []
	var cords := [.2,.41,.62,.83] if dress != 1 else [.1,.9]
	for at: float in cords:
		trim.append([tint.darkened(.12),Vector2(at*tall-.007,-.001),Vector2(at*tall,.0048),Vector2(at*tall+.007,-.001)])
	for at: float in ([.045,.955] if dress != 1 else [.16,.185,.815,.84]):
		trim.append([GILT,Vector2(at*tall-.0035,.0012),Vector2(at*tall+.0035,.0012)])
	if dress < 2:
		var middle := .725*tall if dress == 0 else .6*tall
		trim.append([IVORY if dress else BRASS,Vector2(middle-.026,.0012),Vector2(middle+.026,.0012)])
	var way := func(i: int) -> Vector3:
		var a := PI*(i-1)/bends
		return Vector3(-cos(a)*.016,0,sin(a)*wide*.5).normalized()
	var over := func(i: int, stop: Vector2) -> Vector3:
		var out := stop.y if stop.y < .002 else lerpf(-.001,stop.y,pow(sin(PI*(i-1)/bends),.4))
		return Vector3(skin_out[i].x,stop.x,skin_out[i].y)+way.call(i)*out
	for band: Array in trim:
		for j in range(1,band.size()-1):
			for i in range(1,bends+1):
				var first := s._points.size()
				s.face(over.call(i,band[j]),over.call(i+1,band[j]),over.call(i+1,band[j+1]),band[0],over.call(i,band[j+1]))
				# As round as the back below it.
				var tilt := s._normals[first].y
				for k in 4:
					s._normals[first+k] = way.call(i+1 if k in [1,2] else i)*sqrt(1.0-tilt*tilt)+Vector3.UP*tilt
	return s


# One shelf of books. Most of them stand, one leans on its neighbour, and a few lie in a pile.
func _shelf(stock: Array, x: float, y: float, row: int) -> void:
	var at := -1.195
	var count := 0
	while at < 1.1:
		var dice := hash(Vector3(x,row,count))
		var leans := count == 11+row*3
		var book: Array = stock[dice%(7 if leans else stock.size())]    # a small one, so that its neighbour can hold it
		var squeeze := Vector3(1,minf(1.0,.316/book[2]) if row == 3 else 1.0,1)
		var tall: float = book[2]*squeeze.y
		var z := .527-.006*(dice/64%3)
		if count == 5+row*4:
			# A pile, the largest book at the bottom.
			var height := 0.0
			for i in 3:
				var low: Array = stock[(dice+i*5)%stock.size()]
				var pose := Basis(Vector3.UP,.05*(i-1))*Basis(Vector3.UP,Vector3.LEFT,Vector3.BACK)*Basis.from_scale(Vector3(.8,.92-.09*i,1))
				(low[0] as Solids).stamp(_b,Transform3D(pose,Vector3(x+at+.39-.02*i,y+height+low[1]*.4,z-.01*i)))
				height += low[1]*.8+.001
			at += .41
		elif leans:
			var lean := .2
			(book[0] as Solids).stamp(_b,Transform3D(Basis(Vector3.BACK,lean)*Basis.from_scale(squeeze),
					Vector3(x+at+book[1]*.5*cos(lean)+tall*sin(lean),y+book[1]*.5*sin(lean),z)))
			at += book[1]*cos(lean)+tall*sin(lean)+.012
		else:
			(book[0] as Solids).stamp(_b,Transform3D(Basis.from_scale(squeeze),Vector3(x+at+book[1]*.5,y,z)))
			at += book[1]+.0015
		count += 1


# The joinery round the rows of the room's two bookcases, and the books on them.
func _bookcases() -> void:
	var binding := [JADE,AZURE,WINE,WOOD,PLUM,WALNUT,ROSE]
	var stock := []
	for i in 21:
		var wide: float = [.058,.076,.096][(i+i/7)%3]
		var tall: float = [.335,.375,.418][i/7]
		stock.append([_bound(binding[i%7],wide,tall,i%3),wide,tall])
	var reeds := []
	for p: Vector2 in [Vector2(.0225,.636),Vector2(.0225,.656),Vector2(.0195,.663),Vector2(.0125,.663),Vector2(.0085,.656),Vector2(.0055,.665),Vector2(-.0055,.665),
			Vector2(-.0085,.656),Vector2(-.0125,.663),Vector2(-.0195,.663),Vector2(-.0225,.656),Vector2(-.0225,.636)]:
		reeds.append(p)
	var wall := _b.frame
	for x: float in [9.1,12.7]:
		Front.course(_s,Vector3(x,2.52,.32),Vector2(2.6,.64),[WOOD,Vector2(.004,0),Vector2(.012,.006),Vector2(.014,.022),Vector2(.018,.028),Vector2(.018,.05),
				Vector2(.024,.056),Vector2(.032,.076),Vector2(.05,.096),Vector2(.062,.102),Vector2(.066,.108),Vector2(.066,.124),GILT,Vector2(.071,.126),Vector2(.075,.133),
				Vector2(.071,.14),WOOD,Vector2(.06,.142),Vector2(.02,.15)],.006,1,0)
		for side: int in [-1,1]:
			var post := x+side*1.257
			Front.mould(_s,PackedVector3Array([Vector3(post,.15,0),Vector3(post,2.45,0)]),Vector3.BACK,_crisp(reeds),BRASS)
			for end: Vector2 in [Vector2(.08,.075),Vector2(2.44,.08)]:
				_box(post,end.x+end.y*.5,.652,.066,end.y,.034,BRASS)
				Front.rosette(_s,Vector3(post,end.x+end.y*.5,.668),.024,8,GILT,.5)
			# A panel on each end of the case.
			_b.frame = wall*Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3(x+side*1.3,0,.32))
			_frame(0,1.29,.006,.5,2.22,.045,WOOD)
			_frame(0,1.29,.01,.408,2.128,.013,BRASS)
			_b.frame = wall
		for j in 4:
			var y := .24+.65*j
			_run(x-1.215,x+1.215,y-.032,[Vector2(.032,.59),Vector2(.032,.619),Vector2(.028,.6255),Vector2(.016,.6285),Vector2(.004,.6255),Vector2(0,.619),Vector2(0,.59)],GILT)
			_shelf(stock,x,y,j)


func _library() -> void:
	_crown([Vector2(15.12,0),Vector2(22,0),Vector2(22,17),Vector2(15.12,17)])
	_b.frame = Transform3D(Basis(Vector3.UP,-PI/2),Vector3(22,0,-17))
	_finish_wall(.11,4.67,2,false)
	_casement(5.4,1.16)
	_finish_wall(6.13,7.66,1,false)
	_picture(3.004,3.08,1.44,2.025,_fields)
	_sconce(6.704)
	_casement(15.50,1.16)
	_sconce(10.9,3.49)
	_bookcases()
	_b.frame = Transform3D(Basis(Vector3.UP,PI/2),Vector3(15.12,0,0))
	_finish_wall(.12,2.04,1)
	_portal(3.7,3)
	_finish_wall(5.39,11.81,3,false)
	_portal(13.25,2.5)
	_finish_wall(14.659,16.911,1)
	_sconce(6.46)
	_picture(8.60,3.426,1.695,2.125,_boat)
	_b.frame = Transform3D(Basis.IDENTITY,Vector3(0,0,-17))
	_casement(16.5,1.36)
	_casement(20.5,1.36)
	_frame(18.5,1.9,.045,1.306,1.18,.074,GILT)
	_b.frame = Transform3D(Basis(Vector3.UP,PI),Vector3(22,0,0))
	_finish_wall(.081,3.32,1,false)
	_picture(1.70,2.87,1.9,2.257,_peaks)
	_french_casing(4.10)
	_finish_wall(4.88,6.78,1,false)
	_b.frame = Transform3D.IDENTITY
	_chair(20.15,9.95)
	_b.made = MADE_RUG
	_box(18.2,.009,-6.3,4.383,.013,3.726,JADE)
	for s: int in [-1,1]:
		_box(18.2+s*2.061,.018,-6.3,.037,.006,3.416,BRASS)
		_box(18.2,.018,-6.3+s*1.727,4.151,.006,.038,BRASS)
	_b.made = MADE_MANOR
	_band(Vector3(18.2,.733,-6.3),Vector2(2.4,1.8),.03)
	# A reading pile left on the rug corner keeps the library lived-in.
	var height := .0165
	for book: Array in [[_bound(WINE,.075,.36,0,.25),.075,.36,.06],[_bound(JADE,.048,.33,1,.23),.048,.33,-.2],[_bound(WALNUT,.034,.3,2,.21),.034,.3,.16]]:
		var lie := Transform3D(Basis(Vector3.UP,Vector3.LEFT,Vector3.BACK),Vector3(book[2]*.5,book[1]*.5,.11))
		(book[0] as Solids).stamp(_b,Transform3D(Basis(Vector3.UP,book[3]),Vector3(19.9,height,-7.7))*lie)
		height += book[1]+.001


# The runner climbs the marble steps in one piece, from the carpet of the hall to the back of the gallery. A brass
# rod holds it down at the foot of every riser.
func _stair_carpet() -> void:
	var way := [Vector3(11,0,-10.905)]
	var bends := []
	for j in 6:
		way.append_array([Vector3(11,.2*j,-11-.48*j),Vector3(11,.2*j+.2,-11-.48*j)])
		bends.append_array([.014,.022])
	way.append(Vector3(11,1.2,-15.786))
	var line := Solids.bend(way,bends)
	_b.made = MADE_RUG
	for band: Array in [[0.0,1.606,.008,WINE],[0.0,1.41,.0105,RUBY],[-.732,.036,.014,GILT],[.732,.036,.014,GILT]]:
		Front.mould(_s,line,Vector3.RIGHT,Front.strip(Vector2(band[2],band[1]),Vector2(band[2]*.5,band[0]),.003),band[3])
	_b.made = MADE_MANOR
	for j in range(1,6):
		var at := Vector3(11,.2*j+.022,-10.978-.48*j)
		_s.rod(at-Vector3.RIGHT*.86,at+Vector3.RIGHT*.86,.008,BRASS,8)
		for s: int in [-1,1]:
			_s.ball(at+Vector3.RIGHT*.87*s,Vector3(.022,.016,.016),GILT,10,6)


# A square post with raised panels and a ball on its cap. `top`: the upper edge of the cap.
func _newel(at: Vector3, top: float, width: float, ball: float) -> void:
	var h := top-at.y
	Front.course(_s,at,Vector2(width,width),[GILT,Vector2(.018,0),Vector2(.018,.06),Vector2(.013,.069),Vector2(.004,.076),Vector2(0,.088),
			Vector2(0,h-.05),Vector2(.006,h-.04),Vector2(.02,h-.026),Vector2(.022,h-.012),Vector2(.018,h-.002),Vector2(0,h+.004)],.008,3)
	for turned: Vector3 in [Vector3(.56,1,0),Vector3(0,1,.56)]:
		_s.box(at+Vector3.UP*(h*.5-.006),Vector3(width*turned.x if turned.x else width+.01,h-.27,width*turned.z if turned.z else width+.01),BRASS)
	var profile := [GILT,Vector2(ball*.42,0),Vector2(ball*.46,.012),BRASS,Vector2(ball*.3,.024),Vector2(ball*.26,.036),Vector2(ball*.4,.044),
			GILT,Vector2(ball*.36,.046)]
	for i in 14:
		var t := lerpf(-1.15,PI*.5,i/13.0)
		profile.append(Vector2(cos(t)*ball,.046+ball*(1.0+1.08*sin(t))))
	_s.turn(at+Vector3.UP*h,Vector3.UP,profile,28)


# A hand rail between two newels, and where its balusters stand. `spots`: how far along (0..1), and the height of the
# step or the floor there. The rail runs along the points of a and b with its upper face.
func _rail(stick: Solids, a: Vector3, b: Vector3, spots: PackedVector2Array) -> void:
	var way := a.direction_to(b)
	var out := way.cross(Vector3.UP).normalized()
	var up := out.cross(way)
	Front.mould(_s,PackedVector3Array([a-up*.029,b-up*.029]),out,PackedVector2Array([Vector2(-.029,-.022),Vector2(-.014,-.025),
			Vector2(-.006,-.036),Vector2(.008,-.038),Vector2(.02,-.031),Vector2(.028,-.014),Vector2(.029,0),Vector2(.028,.014),Vector2(.02,.031),
			Vector2(.008,.038),Vector2(-.006,.036),Vector2(-.014,.025),Vector2(-.029,.022)]),GILT)
	for spot in spots:
		var head := a.lerp(b,spot.x)-Vector3.UP*(.058/up.y-.004)
		stick.stamp(_b,Transform3D(Basis.IDENTITY,head))
		# The square foot is as long as the step asks for.
		var foot := head.y-.735-spot.y
		_s.box(Vector3(head.x,spot.y+foot*.5,head.z),Vector3(.046,foot,.046),GILT)


func _rails() -> void:
	var stick := Solids.new()
	stick.made = MADE_MANOR
	stick.turn(Vector3.ZERO,Vector3.UP,[GILT,Vector2(.021,-.742),Vector2(.0225,-.728),Vector2(.0135,-.71),Vector2(.0125,-.694),
			Vector2(.0165,-.662),Vector2(.0232,-.615),Vector2(.0268,-.572),Vector2(.0255,-.532),Vector2(.0195,-.485),Vector2(.0135,-.446),Vector2(.0115,-.43),
			BRASS,Vector2(.0185,-.422),Vector2(.0215,-.41),Vector2(.0185,-.396),GILT,Vector2(.0165,-.388),Vector2(.0105,-.07),
			BRASS,Vector2(.0165,-.061),Vector2(.019,-.05),Vector2(.0165,-.038),GILT,Vector2(.0125,-.028),Vector2(.015,.01)],16)
	for s: int in [-1,1]:
		# The stairs. Four balusters stand on every step, and the first step carries the newel too. The rail ends inside
		# both newels.
		var low := Vector3(11+s*1.45,1.1217,-11.1)
		var high := Vector3(11+s*1.45,2.1369,-13.435)
		var spots := PackedVector2Array()
		for i in range(1,20):
			spots.push_back(Vector2((.12*i-.04)/2.335,.2+.2*(i/4)))
		_rail(stick,low,high,spots)
		_newel(Vector3(11+s*1.435,.2,-11.068),1.18,.09,.086)
		_newel(Vector3(11+s*1.47,1.2,-13.476),2.18,.114,.086)
	# Round the gallery, on a brass sill.
	for run: Array in [[Vector2(8.6,13.465),Vector2(9.53,13.465)],[Vector2(12.47,13.465),Vector2(13.4,13.465)],[Vector2(8.6,15.835),Vector2(13.4,15.835)],
			[Vector2(8.6,13.465),Vector2(8.6,15.835)],[Vector2(13.4,13.465),Vector2(13.4,15.835)]]:
		var a := Vector3(run[0].x,1.2,-run[0].y)
		var b := Vector3(run[1].x,1.2,-run[1].y)
		var count := roundi((a.distance_to(b)-.09)/.12)
		var spots := PackedVector2Array()
		for i in count:
			spots.push_back(Vector2(lerpf(.045,a.distance_to(b)-.045,(i+.5)/count)/a.distance_to(b),1.2))
		_rail(stick,a+Vector3.UP*.9,b+Vector3.UP*.9,spots)
		Front.mould(_s,PackedVector3Array([a,b]),Vector3.UP,Front.strip(Vector2(.064,.018),Vector2(0,.008)),BRASS)
	for corner: Vector2 in [Vector2(8.6,13.465),Vector2(13.4,13.465),Vector2(8.6,15.835),Vector2(13.4,15.835)]:
		_newel(Vector3(corner.x,1.2,-corner.y),2.16,.09,.056)


func _gallery() -> void:
	_stair_carpet()
	_rails()
	for s: int in [-1,1]:
		_frame(11+s*2.008,.609,-13.381,.789,.922,.051,BRASS)
	_b.frame = Transform3D(Basis.IDENTITY,Vector3(11,0,-16.866))
	# The deep lining joins the existing proscenium to the real wall.
	for side: int in [-1,1]:
		_box(side*3.025,3.25,-.071,.164,3.286,.153,WALNUT)
		_box(0,3.25+side*1.725,-.071,6.214,.164,.153,WALNUT)
	_frame(0,3.25,0,6.36,3.764,.083,WALNUT)
	_frame(0,3.25,.024,6.192,3.597,.049,GILT)
	_frame(0,3.25,.033,5.948,3.388,.055,BRASS)
	for x: float in [-1.79,1.79]:
		_box(x,3.25,.018,.052,3.32,.083,WALNUT)
		_box(x,3.25,.063,.016,3.325,.016,BRASS)
	_box(0,4.458,.01,5.919,.051,.074,WALNUT)
	_box(0,1.392,.029,6.60,.153,.264,MARBLE)
	_s.rod(Vector3(-3.7,5.262,.085),Vector3(3.7,5.262,.085),.034,BRASS,16)
	for side: int in [-1,1]:
		_drape(side)
		_s.turn(Vector3(side*3.69,5.262,.085),Vector3.RIGHT*side,[BRASS,Vector2(.034,0),Vector2(.052,.006),Vector2(.056,.018),Vector2(.05,.03),Vector2(.032,.038),
				Vector2(.03,.05),GILT,Vector2(.05,.058),Vector2(.082,.086),Vector2(.094,.122),Vector2(.09,.158),Vector2(.068,.192),Vector2(.036,.21),
				Vector2(.02,.216),Vector2(.018,.226),Vector2(0,.24)],20)
	_b.frame = Transform3D.IDENTITY


# A velvet curtain at one end of the window. It hangs in folds from rings on the pole, and a cord with a tassel
# draws it in.
func _drape(side: int) -> void:
	_b.made = MADE_CURTAIN
	var rings: Array[PackedVector3Array] = []
	var folds := PackedFloat32Array()
	for j in 27:
		# The rows lie closer where the cord draws the cloth in.
		var up := (j-10)/16.0 if j > 10 else (j-10)/10.0
		var y := 2.334+(2.866 if j > 10 else 1.434)*signf(up)*pow(absf(up),1.5)
		var tie := exp(-pow((y-2.334)/(.62 if y > 2.334 else .34),2.0))
		var wide := lerpf(lerpf(.31,.27,smoothstep(2.4,5.2,y)),.155,tie)
		var deep := lerpf(.062,.03,tie)
		var x := side*(3.349+.075*tie)
		# At its foot the cloth hangs out over the marble sill.
		var out := .075+.02*tie+.095*smoothstep(1.95,1.5,y)
		var ring := PackedVector3Array()
		for i in 31:
			var t := i/30.0
			var fold := absf(sin(PI*5.0*t))**.7
			ring.push_back(Vector3(x+wide*(2.0*t-1.0),y,out+deep*2.0*fold*(1.0-.35*pow(absf(2.0*t-1.0),3.0))))
			folds.push_back(fold)
		for i in 5:
			ring.push_back(Vector3(x+wide*(1.0-.5*i),y,.05))
			folds.push_back(0.0)
		rings.push_back(ring)
	var tints := PackedColorArray()
	tints.resize(rings.size())
	tints.fill(RUBY)
	var first := _s._points.size()
	_s.skin(rings,tints,Vector3.UP)
	for i in range(first,_s._points.size()):
		_s._colors[i] = WINE.darkened(.2).lerp(RUBY,folds[(i-first)%36])
	# A cord of two strands goes round the waist, up to a knob on the wall. Its tassel hangs in front, at the lowest point.
	for strand in 2:
		var cord := PackedVector3Array()
		for i in 73:
			var a := TAU*i/72
			var turn := a*9.0+PI*strand
			cord.push_back(Vector3(side*3.424+cos(a)*.163,2.316+.035*pow(cos(a)*side+.35,2.0),.1+sin(a)*.082)
					+(Vector3(cos(a),0,sin(a))*cos(turn)+Vector3.UP*sin(turn))*.0105)
		_s.pipe(cord,.0115,.0115,GILT,7)
	_s.turn(Vector3(side*3.61,2.385,0),Vector3.BACK,[BRASS,Vector2(.034,0),Vector2(.038,.008),Vector2(.026,.016),Vector2(.011,.024),Vector2(.01,.09),
			GILT,Vector2(.024,.098),Vector2(.029,.112),Vector2(.022,.126),Vector2(0,.133)],14)
	_s.turn(Vector3(side*3.367,2.3,.207),Vector3.DOWN,[GILT,Vector2(0,-.031),Vector2(.0165,-.027),Vector2(.0285,-.016),Vector2(.034,0),Vector2(.0315,.016),
			Vector2(.0245,.029),Vector2(.017,.036),BRASS,Vector2(.021,.039),Vector2(.0235,.046),Vector2(.021,.053),
			GILT,Vector2(.0195,.056),Vector2(.029,.064),Vector2(.035,.076),Vector2(.036,.09),Vector2(.032,.102),Vector2(.027,.109),
			BRASS,Vector2(.031,.112),Vector2(.033,.118),Vector2(.031,.124),Vector2(.024,.127)],20)
	# Its threads hang close together.
	var fringe: Array[PackedVector3Array] = []
	for stop: Vector2 in [Vector2(.026,.12),Vector2(.032,.145),Vector2(.039,.2),Vector2(.046,.272),Vector2(.03,.268),Vector2(0,.23)]:
		var ring := PackedVector3Array()
		for i in 36:
			var a := TAU*i/36
			ring.push_back(Vector3(side*3.367,2.3-stop.y-(.006 if i%4 == 0 and stop.y > .25 else 0.0),.207)+Vector3(cos(a),0,sin(a))*stop.x*(1.0 if i%2 else .87))
		fringe.push_back(ring)
	_s.skin(fringe,PackedColorArray([GILT,GILT,GILT,GILT,GILT,GILT]),Vector3.UP)
	_b.made = MADE_MANOR
	for i in 6:
		_s.hoop(Vector3(side*3.349+.27*(i-2.5)/2.5,5.25,.085),Vector3.RIGHT,.05,.0075,GILT,14,6)
