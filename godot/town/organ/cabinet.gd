# Local origin at the dais under the front edge of the Great manual.
extends Node3D

const Batch = preload("res://town/exteriors/batch.gd")
const EBONY := Color("241928")
const OAK := Color("984b37")
const EDGE := Color("ce7846")
const WALNUT := Color("582333")
const BOX := Color("361927")
const BRASS := Color("e59c40")
const GOLD := Color("ffe19b")
const IVORY := Color("fff2c9")
const FELT := Color("b3253e")
const JADE := Color("439e8a")
# Ebony has the same close, polished grain as mahogany. The faces of the stops and pistons are ivory, whatever
# their colour.
const MADE := {
	OAK: "oak", EDGE: "oak", WALNUT: "mahogany", BOX: "mahogany", EBONY: "mahogany",
	BRASS: "brass", IVORY: "ivory", GOLD: "ivory", JADE: "ivory", FELT: "velvet"
}
# Only the book: its lines and notes are ink in the colours of the wood.
const MADE_BOOK := {FELT: "leather", IVORY: "paper"}
# The lamps and the gauge. The tubes glow, and the dial and the name plate are there to be read.
const MADE_FITTINGS := {OAK: "oak", BRASS: "brass", EBONY: "painted_metal"}
const MADE_PEDALS := {EDGE: "maple", OAK: "maple", Color("f4b96d"): "maple", EBONY: "mahogany", BOX: "mahogany"}
const MADE_SHOE := {BRASS: "brass", EBONY: "rubber", Color("665260"): "rubber"}
const HEADS := [
	["GREAT","8'"], ["CHOIR","FULL"], ["OCT.","4'"], ["QUINT","2 2/3'"],
	["WOOD","8'"], ["FLUTE","4'"], ["SWELL","FULL"], ["FIFE","2'"],
	["BASS","8'"], ["PEDAL","FULL"], ["SUB","16'"], ["GREAT","8'"],
	["II - I","SW GT"], ["I - P","GT PD"], ["II - P","SW PD"], ["TREM","SW"]
]
const PISTONS := ["SET", "1", "2", "3", "4", "GC", "WIND", "MIDI"]
const DRAW := .042
const SLIP := .065
const SHOE := Vector3(.122,.272,-.319)
const NATURAL := [0,2,4,5,7,9,11]

var knobs: Array[Node3D] = []
var pistons: Array[Node3D] = []
var shoe := Node3D.new()
var needle := Node3D.new()
var cursor := Node3D.new()
var pages: Array[Node3D] = []
var _paint: Material
var _pivots: Array[Transform3D] = []
var _pedals: Array[MultiMesh] = []
var _number: Array[int] = []
var _sharp: Array[int] = []
var _shade := MultiMesh.new()
var _motions := {}
var _lamps: Array[OmniLight3D] = []


func _disc(b: Batch, at: Vector3, radius: float, length: float, rim: Color, top: Color) -> void:
	var old := Vector3.RIGHT * radius
	for i in range(1, 25):
		var edge := old.rotated(Vector3.BACK, TAU / 24)
		var a := at + old
		var c := at + edge
		var back := Vector3.FORWARD * length
		b.face(at, a, c, top)
		b.face(a, a + back, c + back, rim, c)
		old = edge


func _mesh(label: String, b: Batch, count: int) -> MultiMesh:
	var instance := MultiMeshInstance3D.new()
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = b.mesh_with(_paint)
	m.instance_count = count
	instance.name = label
	instance.multimesh = m
	instance.visibility_range_end = 18.
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return m


func build(paint: Material, title := "", artist := "") -> void:
	_paint = paint
	var b := Batch.new()
	b.made = MADE
	b.box(Vector3(0,.956,-.478), Vector3(1.406,.474,.372), WALNUT)
	b.box(Vector3(0,.74,-.226), Vector3(1.439,.061,.481), OAK)
	b.box(Vector3(0,.712,.012), Vector3(1.45,.014,.023), EDGE)
	b.box(Vector3(0,.76,.018), Vector3(.865,.054,.038), WALNUT)
	b.box(Vector3(0,.789,.012), Vector3(.861,.006,.013), BRASS)
	b.box(Vector3(0,.844,-.215), Vector3(.87,.059,.15), WALNUT)
	b.box(Vector3(0,.861,-.137), Vector3(.87,.008,.008), EDGE)
	b.box(Vector3(0,.925,-.275), Vector3(.87,.009,.013), FELT)
	b.box(Vector3(0,.96,-.29), Vector3(.9,.091,.038), OAK)
	b.box(Vector3(0,1.212,-.417), Vector3(1.431,.02,.338), OAK)
	b.box(Vector3(0,1.208,-.244), Vector3(1.46,.014,.018), BRASS)
	b.box(Vector3(0,1.227,-.415), Vector3(1.468,.021,.375), EDGE)
	for i in 2:
		b.box(Vector3(0,.788+.092*i,-.072-.126*i),Vector3(.858,.008,.146),EBONY)
	for s: int in [-1,1]:
		b.box(Vector3(.682*s,.365,-.225),Vector3(.091,.73,.476), WALNUT)
		b.box(Vector3(.682*s,.347,.022),Vector3(.053,.633,.021), OAK)
		b.box(Vector3(.682*s,.063,-.189),Vector3(.117,.089,.534), EDGE)
		b.box(Vector3(.435*s,.806,-.138),Vector3(.02,.059,.279), OAK)
		b.box(Vector3(.435*s,.928,-.198),Vector3(.02,.075,.157), EDGE)
		b.box(Vector3(.703*s,.97,-.214),Vector3(.035,.444,.427), WALNUT)
		b.box(Vector3(.705*s,.96,.003),Vector3(.011,.41,.012), BRASS)
		_jamb(b, s)
	# Split wind chest with six working horizontal shutters.
	b.box(Vector3(0,1.38,-.486),Vector3(1.516,.304,.109), WALNUT)
	for s: int in [-1,1]:
		b.box(Vector3(.731*s,1.38,-.415),Vector3(.045,.31,.067), EDGE)
	b.box(Vector3(0,1.539,-.472),Vector3(1.576,.034,.187), BRASS)
	var blade := Batch.new()
	blade.made = MADE
	blade.box(Vector3.ZERO, Vector3(1.41,.013,.048), OAK)
	blade.box(Vector3(0,0,.02), Vector3(1.409,.012,.01), EDGE)
	_shade = _mesh("Swell shutters", blade, 6)
	_music_desk(b,title,artist)
	b.made = MADE_FITTINGS
	_lamps_over_keys(b)
	_gauge(b)
	b.made = MADE
	_thumb_buttons()
	_footboard(b)
	b.bake(self, "Carved oak console", _paint, 32.)


func _jamb(b: Batch, side: int) -> void:
	var base := Transform3D(Basis(Vector3.UP, -side*.24) * Basis(Vector3.RIGHT, -.22),
			Vector3(side*.578,.979,-.098))
	b.frame = base
	b.box(Vector3(0,0,-.072),Vector3(.239,.445,.144), BOX)
	b.panel(0,0,.001,.221,.42,OAK)
	b.panel(0,0,.002,.214,.414,WALNUT)
	for half in 2:
		var y := .104 - .208*half
		b.panel(0,y,.003,.209,.201,BOX)
		var title: String = ["GREAT  I","SWELL  II","PEDAL","COUPLERS"][half + (0 if side < 0 else 2)]
		b.lettering(title, Vector3(0,y+.089,.004),.144,.013,GOLD)
	for i in 8:
		var x := (-.051 if i % 2 == 0 else .051)
		var y := .142 - .091*(i/2) - .026*(i/4)
		var mount := Vector3(x,y,.005)
		_disc(b,mount,.04,.002,EBONY,BRASS)
		_disc(b,mount+Vector3.BACK*.001,.036,.002,BRASS,EBONY)
		var stem := Node3D.new()
		stem.transform = base.translated_local(mount + Vector3.BACK*.036)
		add_child(stem)
		var k := Node3D.new()
		var caption: Array = HEADS[knobs.size()]
		k.name = "%d %s" % [knobs.size(), caption[0]]
		stem.add_child(k)
		knobs.append(k)
		var hat := Batch.new()
		hat.made = MADE
		_disc(hat,Vector3(0,0,-.017),.012,.063,BRASS,WALNUT)
		_disc(hat,Vector3.ZERO,.033,.025,EBONY,BRASS)
		_disc(hat,Vector3(0,0,.001),.03,.002,BRASS,IVORY if side < 0 else GOLD)
		hat.lettering(caption[0],Vector3(0,.008,.0018),.049,.012,EBONY)
		hat.lettering(caption[1],Vector3(0,-.008,.0018),.044,.013,WALNUT)
		hat.bake(k,"Porcelain",_paint,6.)
	b.frame = Transform3D.IDENTITY


func _thumb_buttons() -> void:
	for i in PISTONS.size():
		var x := (i-3.5)*.089
		var b := Batch.new()
		b.made = MADE
		var part := Node3D.new()
		part.name = PISTONS[i]
		part.position = Vector3(x,.759,.054)
		part.rotation.x = -.39
		add_child(part)
		_disc(b,Vector3.ZERO,.023,.024,EBONY,BRASS)
		_disc(b,Vector3(0,0,.001),.02,.002,GOLD,IVORY if i in [1,2,3,4] else JADE)
		b.lettering(PISTONS[i],Vector3(0,0,.002),.034,.015,EBONY)
		b.bake(part,"Piston",_paint,5.)
		pistons.append(part)


func _lamps_over_keys(b: Batch) -> void:
	# Keep the lamps close to the manuals so the white keys are legible
	# after dark without lighting the windows behind the instrument.
	for side in [-1,1]:
		var x: float = side*.288
		b.box(Vector3(x,1.24,-.144),Vector3(.014,.018,.246),BRASS)
		b.box(Vector3(x,1.233,-.032),Vector3(.246,.022,.041),BRASS)
		b.box(Vector3(x,1.218,-.032),Vector3(.219,.009,.028),IVORY)
		_lamp(Vector3(x,1.16,.068),.89,.45)
	# A shaded strip under the key desk picks out the moving pedal keys.
	b.box(Vector3(0,.697,-.064),Vector3(.824,.025,.05),BRASS)
	b.box(Vector3(0,.683,-.064),Vector3(.799,.009,.039),IVORY)
	_lamp(Vector3(0,.56,.05),.82,.23)


func _lamp(at: Vector3, reach: float, energy: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.omni_range = reach
	lamp.light_color = Color("ffe2af")
	lamp.light_energy = energy
	lamp.light_specular = .14
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 4.
	lamp.distance_fade_length = 2.
	_lamps.append(lamp)
	add_child(lamp)


func lamps(enabled: bool) -> void:
	for lamp in _lamps:
		lamp.visible = enabled


func _gauge(b: Batch) -> void:
	var at := Vector3(-.313,1.078,-.231)
	b.box(at + Vector3(0,0,-.035),Vector3(.167,.18,.06),OAK)
	_disc(b,at,.073,.009,EBONY,BRASS)
	_disc(b,at+Vector3.BACK*.001,.065,.002,BOX,IVORY)
	for i in 11:
		b.frame = Transform3D(Basis(Vector3.BACK,1.25-.25*i),at)
		b.box(Vector3(0,.053,.002),Vector3(.002,.014 if i%5==0 else .008,.001),BOX)
	b.frame = Transform3D.IDENTITY
	b.lettering("WIND",at+Vector3(0,-.024,.003),.069,.015,BOX)
	b.lettering("0           4",at+Vector3(0,.011,.003),.091,.011,BOX)
	needle.position = at + Vector3.BACK*.004
	add_child(needle)
	var hand := Batch.new()
	hand.face(Vector3(-.006,-.009,0),Vector3(.006,-.009,0),Vector3(0,.054,0),FELT)
	_disc(hand,Vector3.BACK*.002,.007,.003,BOX,BOX)
	hand.bake(needle,"Wind pressure",_paint,5.)
	b.box(Vector3(.313,1.078,-.252),Vector3(.167,.18,.048),OAK)
	b.panel(.313,1.078,-.227,.15,.112,BRASS)
	b.panel(.313,1.078,-.226,.142,.104,BOX)
	b.lettering("ST. CECILIA",Vector3(.313,1.1,-.225),.123,.024,GOLD)
	b.lettering("ORGAN WORKS",Vector3(.313,1.074,-.225),.106,.011,IVORY)
	b.lettering("OPUS   742",Vector3(.313,1.05,-.225),.09,.014,GOLD)


func _music_desk(b: Batch, title: String, artist: String) -> void:
	b.frame = Transform3D(Basis(Vector3.RIGHT,-.24),Vector3(0,1.094,-.204))
	b.box(Vector3.ZERO,Vector3(.434,.218,.024),WALNUT)
	b.box(Vector3(0,-.103,.027),Vector3(.45,.014,.063),BRASS)
	b.box(Vector3(0,-.09,.05),Vector3(.435,.016,.01),OAK)
	b.made = MADE_BOOK
	for s: int in [-1,1]:
		var x := s*.097
		b.box(Vector3(x,0,.018),Vector3(.195,.194,.011),FELT)
		b.box(Vector3(x,0,.025),Vector3(.19,.19,.005),IVORY)
		var heading := "VOLUNTARY" if s < 0 else "EVENSONG"
		if not title.is_empty():
			heading = title if s < 0 else (artist if not artist.is_empty() else "RECITAL")
			var page := Node3D.new()
			page.name = "Play or pause" if s < 0 else "Stop"
			page.transform = b.frame.translated_local(Vector3(x,0,.028))
			add_child(page)
			pages.append(page)
			b.panel(x,.05,.028,.169,.021,Color("155045") if s < 0 else Color("792337"))
			b.lettering("PLAY / PAUSE" if s < 0 else "STOP",Vector3(x,.05,.029),.146,.014,IVORY)
		b.lettering(heading.to_upper(),Vector3(x,.075,.028),.168,.016,BOX)
		for line in 3:
			var y := .034 - line*.048 if title.is_empty() else .019 - line*.04
			for j in range(-2,3):
				b.panel(x,y+j*.005,.028,.162,.0012,WALNUT)
			for j in 8:
				var u := x-.071+j*.0198
				var v: float = y+.0025*([0,2,4,7,5,4,3,1][(j+line+(1 if s>0 else 0))%8]-3)
				_disc(b,Vector3(u,v,.0286),.0036,.0004,BOX,BOX)
				var stem := -1. if v > y else 1.
				b.panel(u+stem*.003,v+stem*.008,.0287,.0016,.016,BOX)
			for j in 3:
				b.panel(x-.08+j*.08,y,.0285,.0016,.021,BOX)
	b.frame = Transform3D.IDENTITY


# The congregation's hymn sheet. It stands on the case in a small brass rest, just above the music desk.
func hymn_sheet(sheet: Node3D) -> void:
	add_child(sheet)
	sheet.transform = Transform3D(Basis(Vector3.RIGHT,-.24),Vector3(0,1.314,-.262))
	var b := Batch.new()
	b.made = MADE
	b.box(Vector3(0,-.073,.002),Vector3(.12,.006,.024),BRASS)
	b.box(Vector3(0,-.01,-.012),Vector3(.012,.12,.008),BRASS)
	b.made = MADE_BOOK
	b.box(Vector3(0,0,-.005),Vector3(.212,.144,.006),FELT)
	b.box(Vector3(0,0,-.0015),Vector3(.204,.136,.003),IVORY)
	b.panel(0,.044,.0005,.176,.029,Color("155045"))
	b.lettering("ALL SING",Vector3(0,.044,.001),.146,.018,IVORY)
	for line in 6:   # two verses
		var width := .11 if line % 3 == 2 else .156
		b.panel(-.081+width*.5,.017-line*.0125-.007*(line/3),.0005,width,.0028,BOX)
	b.bake(sheet,"Hymn sheet",_paint,8.)


func _footboard(b: Batch) -> void:
	b.box(Vector3(0,.025,-.087),Vector3(1.282,.047,.776),BOX)
	b.box(Vector3(0,.093,-.456),Vector3(1.278,.122,.055),OAK)
	b.box(Vector3(0,.07,.285),Vector3(1.282,.108,.041),OAK)
	b.box(Vector3(0,.105,.302),Vector3(1.281,.01,.016),BRASS)
	for sharp in 2:
		var d := Batch.new()
		d.made = MADE_PEDALS
		var height := .057 if sharp else .044
		var width := .026 if sharp else .038
		var length := .25 if sharp else .697
		d.box(Vector3(0,-height*.5,length*.5),Vector3(width,height,length),EBONY if sharp else EDGE)
		d.box(Vector3(0,-.005,length*.5),Vector3(width+.002,.012,length),BOX if sharp else Color("f4b96d"))
		d.box(Vector3(0,-.021,length),Vector3(width,.028,.005),EBONY if sharp else OAK)
		_pedals.append(_mesh("Raised pedals" if sharp else "Maple pedals",d,13 if sharp else 19))
	var natural := 0
	for i in 32:
		var sharp := 0 if i%12 in NATURAL else 1
		_sharp.append(sharp)
		_number.append(natural if not sharp else i-natural)
		var x := (natural - .5*sharp - 9.)*SLIP
		var at := Vector3(x,.101+.105*x*x+.052*sharp,-.429)
		_pivots.append(Transform3D(Basis(Vector3.UP,-.125*x),at))
		pedal(i, false)
		if not sharp:
			natural += 1
	var toe := Batch.new()
	add_child(cursor)
	toe.box(Vector3.ZERO,Vector3(.016,.006,.029),JADE)
	toe.bake(cursor,"Pedal selector",_paint,4.)
	add_child(shoe)
	shoe.position = SHOE
	b.box(Vector3(SHOE.x,SHOE.y,-.514),Vector3(.19,.052,.39),WALNUT)
	b.box(SHOE,Vector3(.183,.024,.027),BRASS)
	var pedal_box := Batch.new()
	pedal_box.made = MADE_SHOE
	pedal_box.box(Vector3.ZERO,Vector3(.142,.242,.036),BRASS)
	pedal_box.box(Vector3(0,0,.019),Vector3(.131,.232,.012),EBONY)
	for i in 9:
		pedal_box.box(Vector3(0,(i-4)*.024,.026),Vector3(.113,.009,.005),Color("665260"))
	pedal_box.bake(shoe,"Expression",_paint,8.)


func pedal(index: int, down: bool) -> void:
	var xf := _pivots[index]
	if down:
		xf = xf.rotated_local(Vector3.RIGHT,.064 if _sharp[index] else .029)
	_pedals[_sharp[index]].set_instance_transform(_number[index],xf)


func select(index: int) -> void:
	var xf := _pedals[_sharp[index]].get_instance_transform(_number[index])
	cursor.position = xf * Vector3(0,.006,.209 if _sharp[index] else .643)


func foot_at(at: Vector3) -> int:
	for sharp in [1,0]:
		for i in 32:
			if _sharp[i] != sharp:
				continue
			var p := _pivots[i].affine_inverse() * at
			if absf(p.x) < .019 and p.z >= 0. and p.z < (.252 if sharp else .699) and absf(p.y) < .048:
				return i
	return -1


func swell(value: float) -> void:
	shoe.rotation.x = -.29 - .67*value
	for i in 6:
		_shade.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT,1.46-1.37*value),
				Vector3(0,1.263+i*.048,-.393)))


func draw(mask: int, instantly := false) -> void:
	for i in knobs.size():
		var part := knobs[i]
		var z := DRAW if mask & (1 << i) else 0.
		if _motions.has(part):
			_motions[part].kill()
			_motions.erase(part)
		if instantly:
			part.position.z = z
		elif part.position.z != z:
			var t := create_tween()
			t.tween_property(part, "position:z", z, .093)
			t.tween_callback(func(): _motions.erase(part))
			_motions[part] = t


func push(i: int, latch: bool) -> void:
	var part := pistons[i]
	if _motions.has(part):
		_motions[part].kill()
	var t := create_tween()
	t.tween_property(part, "position:z", .042, .036)
	t.tween_property(part, "position:z", .046 if latch else .054, .113)
	t.tween_callback(func(): _motions.erase(part))
	_motions[part] = t
