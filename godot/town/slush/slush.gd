# PC shop only: the slush machine on the drinks island. +Z faces the customer and x runs towards the front doors.
# The room gives it plain boxes (rooms/kwik/spec.json). The shells here go round them.
#
# With the owner's own episodes, somebody has a word to say when a cup is full. Not at every cup: then the machine
# is only a machine for some minutes.
extends Node3D

const Solids := preload("res://town/exteriors/solids.gd")
const Till := preload("res://town/grocer/register.gd")
const Valve := preload("res://town/slush/valve.gd")
const ShowVoice := preload("res://lib/show_voice.gd")
const FOIL := Color("f9fff7")
const INK := Color("272039")
const VIOLET := Color("605ca3")
const RED := Color("cb313e")
const PLUM := Color("673681")
const PINK := Color("ff8ba2")
const LEAF := Color("689f39")
const STEEL := Color("858699")
const BODY := Color("6765ac")
const HOUSING := Color("7672ce")
const TRAY := Color("343a3e")
const LEVER := Color("393456")
# What each colour is painted on (docs/materials.md): the machine, and the big paper cup on top.
const MADE := {FOIL: "chrome", INK: "dull_plastic", Color("d02945"): "plastic", Color("803aab"): "plastic",
		VIOLET: "enamel", BODY: "enamel", HOUSING: "enamel", TRAY: "dull_plastic", STEEL: "steel", RED: "glass", PLUM: "glass",
		LEVER: "dull_plastic"}
const MADE_CUP := {FOIL: "card", LEAF: "card", PINK: "wax", RED: "plastic"}
const FRONT := Vector3(0, .45, .1)
const AFTER := .7        # seconds from the paddle's click to the voice
const PAUSE := 180.0

var voice: ShowVoice


func setup(app: Node, lots: Array) -> void:
	var index: int = app.index.kwik
	var site: Dictionary = lots[index]
	var rect: Rect2 = site.rect
	var origin := Vector3(rect.position.x, site.floor, rect.end.y)
	transform = Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT),
			origin + Vector3(9.006, .9, -5.85))
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = .64
	voice = ShowVoice.on(self, "kwik/full-cup", FRONT)
	voice.pause = PAUSE
	app.house.tidying.connect(voice.tidy)
	voice.powered = app.grid.has_power(index)
	app.grid.power_changed.connect(func(block: String, on: bool) -> void:
		if block == site.block:
			voice.powered = on)
	var machine := Solids.new()
	machine.made = MADE
	_cabinet(machine)
	for i in 2:
		var x := -.215 + .43*i
		var tint := Color("d02945") if i else Color("803aab")
		var valve := Valve.new()
		valve.name = "Cherry" if i else "Grape"
		valve.position.x = x
		add_child(valve)
		valve.setup(app.grid, index, paint, tint)
		valve.filled.connect(func(): voice.say(AFTER))
		_lever(valve, tint, paint)
		_bowl(machine, x, RED if i else PLUM, "CHERRY" if i else "GRAPE")
		_spout(machine, x, tint)
	machine.made = MADE_CUP
	_cup(machine)
	machine.bake(self,"Dispensers",paint,56)


func _cabinet(b: Solids) -> void:
	Till.shell(b, Vector3(-.42, 0, -.344), Vector3(.42, .297, -.004), .02, .002, BODY)
	Till.shell(b, Vector3(-.417, .297, -.399), Vector3(.417, .665, 0), .03, .01, HOUSING, true)
	Till.shell(b, Vector3(-.38, 0, -.006), Vector3(.38, .04, .146), .02, .003, TRAY)
	# A chrome belt covers the joint of the two, and a lid closes the top.
	b.pipe(Solids.bend([Vector3(0, .297, -.409), Vector3(-.427, .297, -.409), Vector3(-.427, .297, .01), Vector3(.427, .297, .01),
			Vector3(.427, .297, -.409), Vector3(0, .297, -.409)], .028, .3), .0085, .0085, FOIL, 10)
	Till.shell(b, Vector3(-.434, .645, -.425), Vector3(.434, .696, .026), .04, .016, VIOLET, true)
	Till.slab(b, Vector3(0, .184, .002), Vector3(.268, .08, .014), .016, .004, INK)
	Till.border(b, Vector3(0, .184, .0165), Vector2(.254, .066), .01, .0025, FOIL)
	b.lettering("PUSH CUP", Vector3(0, .184, .0168), .206, .036, FOIL)
	# The grille over the drip tray.
	var level := b.frame
	b.frame = level * Transform3D(Basis(Vector3.RIGHT, -PI * .5), Vector3(0, .0412, .074))
	Till.ink(b, Solids.plate(Vector2(.724, .11), .014), .0004, STEEL)
	for i in 19:
		Till.ink(b, Transform2D(0, Vector2((i - 9) * .037, 0)) * Solids.plate(Vector2(.017, .088), .0084), .0009, INK)
	# Air slots under small hoods, on both sides and at the back.
	for side: int in [-1, 1]:
		b.frame = level * Transform3D(Basis(Vector3.UP, side * PI * .5), Vector3(side * .4262, .163, -.17))
		for i in 4:
			_slot(b, .21, i * .032)
	b.frame = level * Transform3D(Basis(Vector3.UP, PI), Vector3(0, .37, -.4098))
	for i in 5:
		_slot(b, .52, i * .04)
	b.frame = level


func _slot(b: Solids, width: float, y: float) -> void:
	Till.ink(b, Transform2D(0, Vector2(0, y)) * Solids.plate(Vector2(width, .015), .007), .001, INK)
	Till.slab(b, Vector3(0, y + .0095, 0), Vector3(width + .008, .009, .0085), .004, .003, VIOLET)


# A bowl of slush behind a round window. The ridges are the ice that the paddle inside keeps turning.
func _bowl(b: Solids, x: float, tint: Color, flavour: String) -> void:
	var at := Vector3(x, .443, .01)
	b.turn(at, Vector3.BACK, [INK, Vector2(.136, 0), Vector2(.136, .009), Vector2(.131, .016), Vector2(.123, .018),
			FOIL, Vector2(.119, .0165), Vector2(.116, .012), tint, Vector2(.112, .021), Vector2(.098, .0325), Vector2(.075, .0425),
			Vector2(.042, .05), Vector2(0, .0525)], 48)
	for arm in 3:
		var ridge: Array = []
		for i in 8:
			var reach := .098 * (1.0 - i / 8.6)
			var way := arm * TAU / 3 + i * .42
			ridge.append(at + Vector3(cos(way) * reach, sin(way) * reach, .0525 * sqrt(1.0 - pow(reach / .1235, 2.0)) - .0035))
		var path := Solids.flow(ridge, 2)
		var run := Solids.length(path)
		b.sweep(path, [tint.lightened(.16), Vector2(0, 0), Vector2(.0035, .012), Vector2(.0078, run * .3), Vector2(.0085, run * .6), Vector2(.005, run * .92), Vector2(0, run)], 10)
	# The shop's lamps in the glass.
	var gloss := PackedVector3Array()
	for i in 6:
		var way := 1.98 + i * .15
		gloss.push_back(at + Vector3(cos(way) * .094, sin(way) * .094, .0315))
	var shine := Solids.length(gloss)
	b.sweep(gloss, [tint.lightened(.68), Vector2(0, 0), Vector2(.0055, .006), Vector2(.0055, shine - .006), Vector2(0, shine)], 8)
	Till.slab(b, Vector3(x, .609, .009), Vector3(.196, .042, .008), .0205, .003, tint)
	Till.border(b, Vector3(x, .609, .0175), Vector2(.187, .033), .016, .002, FOIL)
	b.lettering(flavour, Vector3(x, .609, .0178), .15, .023, FOIL)


# The paddle that a cup pushes back. It takes the place of the valve's own plain plates and moves with it.
func _lever(valve: Node, tint: Color, paint: Material) -> void:
	var plain := valve.find_child("Cup paddle", true, false)
	var b := Solids.new()
	b.made = MADE
	Till.board(b, Vector3(0, .115, .08), Vector3(.061, .116, .0125), .016, .004, LEVER)
	Till.slab(b, Vector3(0, .097, .0922), Vector3(.047, .064, .006), .011, .0025, tint)
	for i in 3:
		Till.slab(b, Vector3(0, .081 + i * .016, .0978), Vector3(.031, .0055, .0022), .0027, .001, tint.darkened(.22))
	b.strut(Vector3(-.034, .1655, .083), Vector3(.034, .1655, .083), .006, STEEL, 12)
	for side: int in [-1, 1]:
		b.ball(Vector3(side * .0355, .1655, .083), Vector3(.0065, .0085, .0085), STEEL, 14, 7)
	b.bake(plain.get_parent(), "Cup lever", paint, 56)
	plain.queue_free()


# The valve: a chrome barrel on a black arm, with a button in the colour of what comes out.
func _spout(b: Solids, x: float, tint: Color) -> void:
	Till.slab(b, Vector3(x, .229, 0), Vector3(.088, .088, .07), .022, .009, INK)
	b.turn(Vector3(x, .229, .066), Vector3.BACK, [FOIL, Vector2(.032, 0), Vector2(.032, .009), Vector2(.029, .012), Vector2(.021, .013), Vector2(.021, .05)], 20)
	b.turn(Vector3(x, .166, Valve.SPOUT.z), Vector3.UP, [INK, Vector2(.0095, .004), Vector2(.0095, 0), Vector2(.0135, 0), Vector2(.0165, .005), Vector2(.0165, .022),
			FOIL, Vector2(.0232, .0222), Vector2(.0262, .0238), Vector2(.0275, .0275), Vector2(.0275, .088), Vector2(.0266, .0947), Vector2(.0241, .1004),
			Vector2(.0203, .1044), Vector2(.015, .1066), Vector2(0, .1075)], 28)
	b.turn(Vector3(x, .229, Valve.SPOUT.z + .02), Vector3.BACK, [FOIL, Vector2(.019, 0), Vector2(.019, .01), Vector2(.0165, .0125),
			tint, Vector2(.0155, .0125), Vector2(.0125, .016), Vector2(.0065, .0185), Vector2(0, .019)], 24)


# The sign everybody sees from the door: a paper cup as big as a bucket, heaped with slush.
func _cup(b: Solids) -> void:
	var foot := Vector3(0, .7, -.204)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for step: Array in [[.004, 0, FOIL], [.1, 1, FOIL], [.17, 1, LEAF], [.245, 1, LEAF], [.268, 1, FOIL], [.292, 1, PINK], [.392, 0, FOIL]]:
		var ring := PackedVector3Array()
		for i in 40:
			var way := TAU * i / 40
			var y: float = step[0] + step[1] * .02 * sin(way * 3.0)
			var r := .181 + y * .144
			ring.push_back(foot + Vector3(cos(way) * r, y, -sin(way) * r))
		rings.push_back(ring)
		tints.push_back(step[2])
	b.skin(rings, tints, Vector3.UP)
	b.turn(foot, Vector3.UP, [FOIL, Vector2(.17, .012), Vector2(.17, 0), Vector2(.181, 0), Vector2(.182, .005)], 40)
	b.turn(foot, Vector3.UP, [FOIL, Vector2(.237, .39), Vector2(.247, .391), Vector2(.254, .398), Vector2(.2555, .408), Vector2(.252, .418),
			Vector2(.243, .423), Vector2(.234, .42), Vector2(.23, .41), PINK, Vector2(.22, .42), Vector2(0, .43)], 40)
	var heap := PackedVector3Array()
	for i in 45:
		var t := i / 44.0
		var reach := .152 * pow(1.0 - t, .85)
		heap.push_back(foot + Vector3(cos(t * 17.0) * reach, .44 + .165 * t, -sin(t * 17.0) * reach))
	var run := Solids.length(heap)
	b.sweep(heap, [PINK, Vector2(0, 0), Vector2(.05, .012), Vector2(.072, .06), PINK.lightened(.1), Vector2(.06, run * .5),
			PINK.lightened(.2), Vector2(.044, run * .85), Vector2(.026, run * .97), Vector2(0, run + .018)], 12)
	# The straw is hollow and striped, and bends over at the top.
	var straw := Solids.bend([foot + Vector3(.07, .43, .02), foot + Vector3(.158, .775, .02), foot + Vector3(.262, .82, .02)], .05, .2)
	var long := Solids.length(straw)
	var bands: Array = [RED, Vector2(.0215, 0)]
	for i in 13:
		bands.append_array([FOIL if i % 3 == 2 else RED, Vector2(.0215, long * (i + 1) / 13)])
	bands.append_array([RED, Vector2(.0175, long), RED.darkened(.5), Vector2(.0175, long - .03), Vector2(0, long - .03)])
	b.sweep(straw, bands, 16)
