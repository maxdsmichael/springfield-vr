# Fixed retail fittings. All shelf stock shares a small set of immutable surfaces: a pack is drawn once and copied.
# The till draws itself (register.gd), and so does the slush machine (town/slush/slush.gd).
extends Node3D

const Solids := preload("res://town/exteriors/solids.gd")
const Till := preload("res://town/grocer/register.gd")
const INK := Color("272039")
const CREAM := Color("fff0c4")
const SUN := Color("ffd445")
const RED := Color("cb313e")
const TEAL := Color("086968")
const BLUE := Color("215da3")
const PINK := Color("ff8ba2")
const ICE := Color("c7f1ed")
const LEAF := Color("689f39")
const PLUM := Color("673681")
const ORANGE := Color("ea672e")
const FOIL := Color("f9fff7")
const PACKS := [SUN, ORANGE, BLUE, PLUM, LEAF, RED, RED, LEAF, SUN, BLUE, ORANGE, BLUE, SUN, LEAF]
const STEEL := Color("858699")
const EGG := Color("f9d995")
const VIOLET := Color("605ca3")
const CHOC := Color("67332B")
const DOUGH := Color("C77635")
const HOOD := Color("8E63B8")
const ALL := -2.0
# What each colour is painted on (docs/materials.md): shelves, signs and stands first, then the goods and machines.
# FOIL is the glowing diffuser of a lamp, a paper notice at the till and the label on a carton.
const MADE := {INK: "painted_metal", ORANGE: "painted_metal", RED: "painted_metal", EGG: "painted_metal",
		VIOLET: "painted_metal", PINK: "painted_metal", STEEL: "steel", FOIL: "paper", Color("b6a3a3"): "painted_metal",
		Color("d3592a"): "painted_metal", Color("ef9873"): "painted_metal", Color("f2835c"): "painted_metal",
		Color("3279a9"): "painted_metal", Color("51709c"): "painted_metal", Color("6885af"): "painted_metal",
		Color("98b4c7"): "painted_metal", HOOD: "painted_metal", Color("973D27"): "painted_metal", Color("B35436"): "painted_metal"}
const MADE_MAT := {INK: "rubber", Color("233350"): "carpet"}
const MADE_LAMPS := {STEEL: "painted_metal"}
const MADE_GOODS := {SUN: "card", ORANGE: "card", BLUE: "card", PLUM: "card", LEAF: "card", RED: "card", PINK: "card",
		TEAL: "card", CREAM: "card", EGG: "card", INK: "card", FOIL: "card", STEEL: "steel",
		Color("9B5D39"): "pine", Color("B7834B"): "cardboard", Color("F2C830"): "card", CHOC: "card"}
const MADE_COUNTER := {TEAL: "rubber", EGG: "rubber", INK: "dull_plastic", CREAM: "paper", PINK: "paper", STEEL: "steel",
		RED: "paper", Till.BRASS: "brass"}
const MADE_DISPENSER := {VIOLET: "enamel", INK: "dull_plastic", RED: "glass", Color("4D303B"): "plastic", STEEL: "steel",
		Color("F49D39"): "enamel", Color("DE6627"): "enamel", Color("48525A"): "painted_metal", Color("4A2C1D"): "glass"}
const MADE_VENDOR := {INK: "enamel", TEAL: "enamel", Color("CB2E28"): "enamel", STEEL: "steel", SUN: "plastic",
		ORANGE: "plastic", BLUE: "plastic", PLUM: "plastic", LEAF: "plastic"}
const MADE_FOOD := {PINK: "wax", CREAM: "wax", CHOC: "wax", DOUGH: "bread", Color("c14729"): "wax", STEEL: "steel",
		EGG: "painted_metal", FOIL: "paper"}
const MADE_COLD := {TEAL: "glass", PLUM: "glass", BLUE: "glass", Color("52303B"): "glass", Color("935025"): "glass",
		SUN: "paper", ORANGE: "paper", LEAF: "paper", RED: "paper", PINK: "paper", CREAM: "paper",
		STEEL: "steel", INK: "dull_plastic", Color("425788"): "enamel", Color("2A8F56"): "enamel"}
const MADE_BAGS := {RED: "plastic", SUN: "plastic", BLUE: "plastic", LEAF: "plastic", PLUM: "plastic", CREAM: "plastic",
		ORANGE: "plastic", EGG: "card"}

var _b: Solids
var _origin: Vector3
var _labels: Solids
var _moulds := {}                      # kind of pack -> [its shape, its name]
var _press := Transform2D.IDENTITY     # where a small picture is being printed, how high up, and on how round a thing
var _ply := 0.0
var _strip := 0.0


func setup(app: Node, lots: Array) -> void:
	for site: Dictionary in lots:
		if site.id != "kwik":
			continue
		var rect: Rect2 = site.rect
		_origin = Vector3(rect.position.x, site.floor, rect.end.y)
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.roughness = 0.86
		_b = Solids.new()
		_storefront()
		_furniture()
		_loose_box(app.house.get_node("kwik/counter snack box"), paint)
		_hot_food()
		_checkout()
		var register := Till.new()
		register.name = "Register"
		add_child(register)
		register.setup(app, site, _origin, paint)
		var hum := preload("res://town/grocer/hum.gd").new()
		hum.name = "Hum"
		add_child(hum)
		hum.setup(app, site, _origin)
		_dispenser()
		_news()
		_bakery()
		_b.bake(self, "Counter and window displays", paint, 56)
		_b = Solids.new()
		_cold_cases()
		_b.bake(self, "Cold wall", paint, 42)
		_b = Solids.new()
		_labels = Solids.new()
		_gondolas()
		_small_goods()
		_snacks()
		_b.bake(self, "Aisle stock", paint, 29)
		# Batch has a 12 m return margin. Allow the lettering to wake at 10 m.
		_labels.bake(self, "Shelf labels", paint, 22)
		_labels = null
		_b = null
		_moulds.clear()
		return


func _at(x: float, north: float, up: float, face := Vector3.BACK) -> void:
	_b.frame = Transform3D(Basis(Vector3.UP.cross(face), Vector3.UP, face), _origin + Vector3(x, up, -north))


# The same place lying on its back: x to the right, y away from the viewer, z up.
func _lay(x: float, north: float, up: float, face := Vector3.BACK) -> void:
	_at(x, north, up, face)
	_b.frame.basis *= Basis(Vector3.RIGHT, -PI * .5)


func _type(words: String, x: float, y: float, z: float, width: float, height: float, ink: Color) -> void:
	_b.lettering(words, Vector3(x, y, z), width, height, ink)


func _seal(x: float, y: float, depth: float, radius: float, tint: Color, burst := false) -> void:
	var outline := PackedVector2Array()
	var count := 20 if radius < .05 and not burst else 28 if burst or radius < .1 else 36
	for i in count:
		outline.push_back(Vector2(x, y) + Vector2.from_angle(TAU * i / count) * radius * (.8 if burst and i % 2 else 1.0))
	Till.ink(_b, outline, depth, tint)


# A pack is drawn once, standing on the origin with its front towards z. From then on it is copied.
# Nobody sees its back, so faces that look further round than `limit` (a cosine) are left out. From the end of
# an aisle you look far round a bottle: only a strip of 50 degrees stays hidden there. ALL keeps everything.
func _put(kind: String, at: Vector3, draw: Callable, limit := -.906) -> void:
	if not _moulds.has(kind):
		var shelf := _b
		var type := _labels
		_b = Solids.new()
		_labels = Solids.new()
		_b.made = MADE_GOODS
		draw.call()
		if limit != ALL:
			var seen := PackedInt32Array()
			for i in range(0, _b._indices.size(), 3):
				var corners := _b._indices.slice(i, i + 3)
				var a := _b._points[corners[0]]
				var out := (_b._points[corners[1]] - a).cross(_b._points[corners[2]] - a).normalized()
				if out.dot(_b._normals[corners[0]]) < 0.0:
					out = -out
				if out.y > .5 or out.z > limit * Vector2(out.x, out.z).length():
					seen.append_array(corners)
			_b._indices = seen
		_moulds[kind] = [_b, _labels]
		_b = shelf
		_labels = type
	var pose := Transform3D(Basis.IDENTITY, at)
	(_moulds[kind][0] as Solids).stamp(_b, pose)
	(_moulds[kind][1] as Solids).stamp(_labels if _labels else _b, pose)


func _storefront() -> void:
	# Seen through the entry from the aisle, with its two ends below the till.
	_b.made = MADE_MAT
	_lay(7, .95, 0, Vector3.FORWARD)
	Till.slab(_b, Vector3.ZERO, Vector3(1.164, 1.869, .013), .045, .005, INK)
	Till.ink(_b, Solids.plate(Vector2(1.067, 1.754), .03), .0133, Color("233350"))
	Till.border(_b, Vector3(0, 0, .0136), Vector2(.99, 1.677), .02, .012, ICE.darkened(.35))
	_type("WELCOME", 0, 0, .014, .86, .19, ICE)
	_b.made = MADE
	_at(11.45, 9.181, 0)
	for x: float in [-.236, .236]:
		for y: float in [1.106, 1.262]:
			_b.turn(Vector3(x, y, -.024), Vector3.BACK, [STEEL, Vector2(.006, 0), Vector2(.006, .034), Vector2(.0105, .034), Vector2(.0105, .037), Vector2(.007, .0405), Vector2(0, .0415)], 12)
	Till.slab(_b, Vector3(0, 1.184, .001), Vector3(.52, .205, .008), .022, .002, INK)
	Till.border(_b, Vector3(0, 1.184, .0093), Vector2(.496, .181), .014, .0035, FOIL)
	_type("KEEP OUT", 0, 1.184, .0096, .38, .098, FOIL)
	# Round bars, let into the window frame.
	for i in [-1, 0, 1]:
		_b.strut(Vector3(i * .095, 1.42, 0), Vector3(i * .095, 1.86, 0), .0065, STEEL, 10)
		_b.strut(Vector3(-.22, 1.64 + i * .095, .008), Vector3(.22, 1.64 + i * .095, .008), .0065, STEEL, 10)
	for side: int in [-1, 1]:
		for i in [-1, 0, 1]:
			_b.ball(Vector3(side * .22, 1.64 + i * .095, 0), Vector3(.012, .012, .018), STEEL, 10, 4)
			_b.ball(Vector3(i * .095, 1.64 + side * .22, -.003), Vector3(.012, .012, .014), STEEL, 10, 4)
	# Fine suspended-ceiling seams match the long light boxes.
	_at(7,4.61,3.453)
	for i in 14:
		_b.box(Vector3(i-.5-6.,0,0),Vector3(.014,.009,9.16),Color("b6a3a3"))
	for i in 9:
		_b.box(Vector3(0,.003,i-4),Vector3(13.96,.01,.016),Color("b6a3a3"))
	# Slim overhead fluorescent diffusers. The room owns the light switches.
	for x in [2.02, 4.48, 7.05, 9.31, 11.78]:
		for n in [1.86, 4.65, 7.55]:
			_at(x, n, 3.437)
			_put("lamp", Vector3.ZERO, _lamp, ALL)


func _lamp() -> void:
	_b.made = MADE_LAMPS
	_b.edge = .008
	_b.box(Vector3.ZERO, Vector3(.284, .106, 2.08), STEEL)
	_b.edge = 0.0
	# The lens hangs through between two end caps.
	var cut := Vector2(.122, .056)
	_b.sweep(PackedVector3Array([Vector3(0, -.052, -.99), Vector3(0, -.052, .99)]), [FOIL, Vector2(.97, 0), Vector2(.97, 1.98)], 24, cut, Vector3.RIGHT)
	for side: int in [-1, 1]:
		_b.sweep(PackedVector3Array([Vector3(0, -.052, side * .97), Vector3(0, -.052, side * 1.032)]), [STEEL, Vector2(.96, 0), Vector2(1.03, .003),
				Vector2(1.03, .05), Vector2(.93, .06), Vector2(0, .062)], 24, cut, Vector3.RIGHT)


func _checkout() -> void:
	_b.made = MADE
	_nose(.92, [Vector2(9.57, 2.4), Vector2(9.57, 4.29), Vector2(8.755, 4.29), Vector2(8.755, .46), Vector2(9.57, .46), Vector2(9.57, .236),
			Vector2(10.25, .236), Vector2(10.25, .691), Vector2(9.57, .691), Vector2(9.57, 2.4)])
	_nose(.9, [Vector2(9.53, 5.36), Vector2(9.53, 5.3), Vector2(8.76, 5.3), Vector2(8.76, 7.6), Vector2(9.53, 7.6), Vector2(9.53, 7.54)])
	_nose(.9, [Vector2(11.73, .97), Vector2(11.2, .97), Vector2(11.2, 4.25), Vector2(11.73, 4.25)])
	# +X in this frame points towards the front doors.
	_at(8.8, 2.375, 0, Vector3.LEFT)
	_b.box(Vector3(0, .848, .006), Vector3(3.74, .04, .02), INK)
	Till.slab(_b, Vector3(.463, .53, .0004), Vector3(.674, .498, .004), .012, .0015, FOIL)
	Till.border(_b, Vector3(.463, .53, .0047), Vector2(.636, .46), .012, .005, BLUE)
	for x: float in [-.32, .32]:
		for y: float in [-.232, .232]:
			_b.turn(Vector3(.463 + x, .53 + y, .004), Vector3.BACK, [STEEL, Vector2(.0085, 0), Vector2(.0075, .003), Vector2(.004, .005), Vector2(0, .0055)], 12)
	_type("NO", .464, .683, .0047, .27, .118, BLUE)
	for i in 3:
		_seal(.225, .568 - i * .097, .0047, .014, BLUE)
		_type(["CHECKS", "CREDIT CARDS", "FOOD STAMPS"][i], .488, .568 - i * .097, .0047, .426, .062, BLUE)
	# Candy bars stand in the trays they came in, plus empty places.
	for j in 3:
		var h := .22 + .188 * j
		_b.edge = .005
		_b.box(Vector3(-.757, h, .094), Vector3(1.26, .044, .187), INK)
		_b.made = MADE_GOODS
		for i in 11:
			if i == 3 and j > 0:
				continue
			var x := -1.283 + i * .105
			var tint: Color = [RED, PLUM, BLUE, ORANGE][(i / 3 + j) % 4]
			var height := .105 + .009 * ((i + j) % 4)
			_put("candy %s %d" % [tint.to_html(), (i + j) % 4], Vector3(x, h + .022, .099), _candy.bind(tint, height))
		_b.made = MADE
		_b.box(Vector3(-.757, h + .025, .183), Vector3(1.242, .032, .018), EGG)
		_b.edge = 0.0
	var counter := _b.frame
	for x: float in [-1.396, -.118]:
		_b.frame = counter * Transform3D(Basis(Vector3.UP, PI * .5), Vector3(x, .47, .1))
		Till.board(_b, Vector3(0, 0, -.009), Vector3(.2, .584, .018), .03, .004, INK)
	# Rubber mat inset beside the register.
	_b.made = MADE_COUNTER
	_lay(9.12, 2.476, .92, Vector3.LEFT)
	Till.slab(_b, Vector3(0, .065, 0), Vector3(.414, .551, .005), .024, .002, TEAL)
	Till.ink(_b, Transform2D(0, Vector2(0, .065)) * Solids.plate(Vector2(.386, .523), .014), .0053, EGG)
	Till.border(_b, Vector3(0, .065, .0056), Vector2(.366, .503), .01, .003, TEAL)
	_type("CASH", 0, .059, .0056, .3, .12, TEAL)
	_at(8.897, 3.568, .922, Vector3.LEFT)
	_put("tin", Vector3.ZERO, _collecting_tin, ALL)
	# The pink bargain card stands on the small table by the door.
	_b.made = MADE_GOODS
	_at(8.368, 1.0, .737, Vector3.LEFT)
	_b.edge = .004
	_b.box(Vector3(0, .011, 0), Vector3(.17, .022, .12), Color("9B5D39"))
	_b.box(Vector3(0, .232, 0), Vector3(.046, .464, .034), Color("9B5D39"))
	_b.edge = 0.0
	Till.board(_b, Vector3(0, .553, -.015), Vector3(.72, .391, .03), .03, .007, PLUM)
	Till.slab(_b, Vector3(0, .553, .0148), Vector3(.692, .363, .004), .02, .0015, PINK)
	for x: float in [-.318, .318]:
		for y: float in [.406, .7]:
			_b.turn(Vector3(x, y, .0186), Vector3.BACK, [STEEL, Vector2(.008, 0), Vector2(.007, .003), Vector2(0, .005)], 12)
	var saved := _b.frame
	_b.frame.basis.x *= 1.79
	_seal(.004, .572, .0191, .162, PINK.darkened(.28), true)
	_seal(0, .58, .0194, .162, CREAM, true)
	_b.frame = saved
	_type("BARGAIN", 0, .626, .0197, .4, .072, INK)
	_type("TABLE", 0, .54, .0197, .31, .07, INK)
	_type("ANY ITEM 10c", 0, .3955, .0197, .413, .036, PLUM)
	for i in 3:
		_put("small tin %d" % i, Vector3(-.24, 0, -.196 + .146 * i), _tin.bind(.0615, .145, PACKS[i], ["BEANS", "SOUP", "PEAS"][i], false), ALL)


# For good causes. Somebody's last coin sticks in the slot.
func _collecting_tin() -> void:
	_b.made = MADE_COUNTER
	_b.turn(Vector3.ZERO, Vector3.UP, [STEEL, Vector2(.066, 0), Vector2(.0715, .002), Vector2(.0722, .007), Vector2(.0702, .011), PINK, Vector2(.0702, .172),
			STEEL, Vector2(.0725, .176), Vector2(.0738, .182), Vector2(.0728, .1885), Vector2(.0695, .1905), Vector2(.067, .1885), Vector2(.066, .184),
			STEEL.lightened(.14), Vector2(.03, .184), Vector2(0, .184)], 32)
	var first := _b._points.size()
	Till.ink(_b, Transform2D(0, Vector2(0, .1)) * Solids.plate(Vector2(.15, .082), .012, 4), .0004, CREAM, .009)
	_type("GIVE", 0, .113, .0008, .1, .036, INK)
	var heart := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20
		heart.push_back(Vector2(pow(sin(a), 3.0) * .0115, .0755 + .0008 * (12.0 * cos(a) - 4.5 * cos(2 * a) - 1.8 * cos(3 * a) - .8 * cos(4 * a))))
	Till.ink(_b, heart, .0008, RED, .008)
	Till.curl(_b, first, .0702)
	_b.frame = Transform3D(Basis(Vector3.RIGHT, -PI * .5), Vector3(0, .184, 0))
	Till.slab(_b, Vector3.ZERO, Vector3(.052, .013, .003), .0062, .0012, STEEL)
	Till.ink(_b, Solids.plate(Vector2(.044, .0055), .0026), .0033, INK)
	_b.frame = Transform3D.IDENTITY
	_b.turn(Vector3(.004, .1905, -.0009), Vector3.BACK, [Till.BRASS, Vector2(0, 0), Vector2(.0118, 0), Vector2(.0125, .0004), Vector2(.0125, .0014), Vector2(.0118, .0018), Vector2(0, .0018)], 18)


func _dispenser() -> void:
	# The drinks island stands on the shop floor, north of the till, for customers.
	_b.made = MADE_DISPENSER
	_at(9.006, 5.85, .9, Vector3.LEFT)
	Till.board(_b, Vector3(0, .698, .018), Vector3(.62, .108, .04), .05, .01, VIOLET.darkened(.35))
	Till.border(_b, Vector3(0, .698, .0583), Vector2(.592, .08), .038, .0045, FOIL)
	_type("SQUISHEE", 0, .698, .0585, .47, .054, FOIL)
	_coffee()
	_b.made = MADE_VENDOR
	for j in 2:
		_at(13.09, 3.055 + j * 1.31, 0, Vector3.LEFT)
		_vendor(TEAL if j else Color("CB2E28"), LEAF if j else ORANGE, "NUKE" if j else "BUZZ")


# The laminate of a counter is rolled over its edge. Corners are in the room's own metres, x and north.
func _nose(top: float, corners: Array) -> void:
	var way := []
	for corner: Vector2 in corners:
		way.push_back(Vector3(corner.x, corner.y, top - .0292))
	_edging(way, Vector2(.0298, .022), Vector3.UP, EGG, 16)


# A rounded strip over the sharp edge of a board of the room. `way` is x, north and up in the room's own metres.
# The strip is `cut.x` thick to both sides along `flat`, and `cut.y` deep. ZERO starts to the east and turns with the way.
func _edging(way: Array, cut: Vector2, flat: Vector3, tint: Color, sides := 12) -> void:
	_at(0, 0, 0)
	var edge := []
	for p: Vector3 in way:
		edge.push_back(Vector3(p.x, p.z, -p.y))
	# A tight bend: the room's sharp corner must stay under the roll.
	var path := Solids.bend(edge, .01, .3)
	var run := Solids.length(path)
	_b.sweep(path, [tint, Vector2(0, 0), Vector2(1, 0), Vector2(1, run), Vector2(0, run)], sides, cut, flat)


# The room's shelves are plain boxes. Their boards get round edges in their own colours.
func _furniture() -> void:
	const BOARD := Color("973D27")
	_b.made = MADE
	for center: float in [5.45, 3.02]:
		for n: float in [2.525, 7.475]:
			_edging([Vector3(center - .4, n, 0), Vector3(center - .4, n, 1.4), Vector3(center + .4, n, 1.4), Vector3(center + .4, n, 0)],
					Vector2(.027, .014), Vector3.BACK, BOARD)
		for x: float in [center - .327, center + .327]:
			_edging([Vector3(x, 2.55, 1.38), Vector3(x, 7.45, 1.38)], Vector2(.0225, .012), Vector3.UP, Color("B35436"))
	# One strip runs up, round the back and down again on the crisps. Then the shelves behind the till with their cap.
	_edging([Vector3(9.86, 5.3545, 0), Vector3(9.86, 5.3545, 1.17), Vector3(9.5345, 5.3545, 1.17), Vector3(9.5345, 7.5455, 1.17),
			Vector3(9.86, 7.5455, 1.17), Vector3(9.86, 7.5455, 0)], Vector2(.012, .0255), Vector3.ZERO, BOARD, 16)
	for n: float in [.9825, 4.1975]:
		_edging([Vector3(11.523, n, .9), Vector3(11.523, n, 1.67)], Vector2(.0145, .01), Vector3.BACK, BOARD)
	_edging([Vector3(11.65, .96, 1.675), Vector3(11.5, .96, 1.675), Vector3(11.5, 4.22, 1.675), Vector3(11.75, 4.22, 1.675),
			Vector3(11.75, .96, 1.675), Vector3(11.6, .96, 1.675)], Vector2(.0172, .012), Vector3.UP, BOARD)
	# The backs of the magazine and the bread rack.
	_at(0, 0, 0)
	for reach: Vector2 in [Vector2(2.66, 3.98), Vector2(4.02, 5.84)]:
		Till.shell(_b, Vector3(reach.x, 1.0, -.227), Vector3(reach.y, 1.06, -.116), .014, .009, BOARD)


func _coffee() -> void:
	const BROWN := Color("4D303B")
	const POT := Color("4A2C1D")
	_at(8.964, 6.62, .9, Vector3.LEFT)
	Till.shell(_b, Vector3(-.16, 0, -.41), Vector3(.16, .42, -.25), .022, .003, Color("F49D39"))
	Till.shell(_b, Vector3(-.15, 0, -.25), Vector3(.15, .03, -.01), .03, .008, Color("48525A"))
	Till.shell(_b, Vector3(-.17, .42, -.42), Vector3(.17, .5, 0), .04, .014, Color("DE6627"), true)
	Till.border(_b, Vector3(0, .46, .0152), Vector2(.3, .062), .02, .0025, CREAM)
	_type("COFFEE", 0, .46, .0153, .215, .036, CREAM)
	# The filter basket slides out by its handle.
	var middle := Vector3(0, 0, -.13)
	_b.turn(middle, Vector3.UP, [INK, Vector2(0, .236), Vector2(.013, .236), Vector2(.0175, .24), Vector2(.0185, .262), BROWN, Vector2(.043, .262),
			Vector2(.05, .268), Vector2(.071, .345), STEEL, Vector2(.0775, .349), Vector2(.0785, .354), Vector2(.0785, .363), Vector2(.0775, .368),
			BROWN, Vector2(.074, .371), Vector2(.076, .42)], 32)
	_b.pipe(Solids.flow([Vector3(0, .336, -.07), Vector3(0, .334, -.035), Vector3(0, .33, .002), Vector3(0, .328, .022)], 3), .0085, .013, INK, 12)
	_b.ball(Vector3(0, .328, .022), Vector3(.0135, .0135, .0135), INK, 12, 6)
	# Glass pot, half full. The room's own pot is the coffee in it.
	_b.turn(middle, Vector3.UP, [STEEL, Vector2(.097, .032), Vector2(.097, .0355), Vector2(.094, .0375), Vector2(0, .0375)], 32)
	_b.turn(middle, Vector3.UP, [POT, Vector2(.076, .0375), Vector2(.0835, .043), Vector2(.0862, .055), Vector2(.0862, .138), POT.lightened(.3), Vector2(.0862, .141),
			POT.lightened(.16), Vector2(.0855, .175), Vector2(.0835, .204), STEEL, Vector2(.085, .205), Vector2(.0855, .2085), Vector2(.0855, .2145), Vector2(.084, .218),
			INK, Vector2(.08, .22), Vector2(.066, .2255), Vector2(.04, .2285), Vector2(0, .2285)], 32)
	_b.pipe(Solids.bend([Vector3(.08, .209, -.13), Vector3(.139, .209, -.13), Vector3(.139, .078, -.13), Vector3(.082, .066, -.13)], .026, .26), .0095, .0095, INK, 12)
	# Switch and pilot lamp on the foot.
	Till.slab(_b, Vector3(-.085, .0155, .0005), Vector3(.05, .018, .003), .005, .001, INK)
	Till.slab(_b, Vector3(-.094, .0155, .003), Vector3(.02, .012, .003), .003, .0012, RED)
	_b.turn(Vector3(-.0705, .0155, .003), Vector3.BACK, [STEEL, Vector2(.0055, 0), Vector2(.005, .0015), RED, Vector2(.0038, .0018), Vector2(0, .003)], 12)


# A soda machine: a door with a cushioned panel, five big buttons, a coin plate and a flap.
func _vendor(tint: Color, glow: Color, drink: String) -> void:
	# A chrome strip hides the sharp corner of the cabinet.
	_b.pipe(Solids.bend([Vector3(-.643, 0, -.003), Vector3(-.643, 2.237, -.003), Vector3(.643, 2.237, -.003), Vector3(.643, 0, -.003)], .014, .3), .012, .012, STEEL, 12)
	Till.slab(_b, Vector3(0, 1.21, 0), Vector3(1.2, 1.97, .03), .05, .012, INK)
	var middle := Vector3(.163, 1.23, 0)
	var face := Vector2(.813, 1.802)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for step: Vector2 in [Vector2(0, .028), Vector2(.002, .037), Vector2(.01, .0445), Vector2(.028, .048), Vector2(INF, .048)]:
		var ring := PackedVector3Array()
		for p in Solids.plate(face - Vector2.ONE * minf(step.x, .1) * 2.0, .05 - minf(step.x, .03), 5):
			ring.push_back(middle + (Vector3(p.x, p.y, step.y) if step.x < INF else Vector3(0, 0, step.y)))
		rings.push_back(ring)
		tints.push_back(tint)
	_b.skin(rings, tints, Vector3.UP)
	var rim := PackedVector3Array()
	for p in Solids.plate(face + Vector2.ONE * .006, .053, 5):
		rim.push_back(middle + Vector3(p.x, p.y, .032))
	rim.push_back(rim[0])
	_b.pipe(rim, .0075, .0075, STEEL, 8)
	# Printed on it: rays, a star with the name, and bubbles that rise.
	var hub := Vector2(.165, 1.525)
	var flat := Transform2D(0, Vector2(.163, 1.23)) * Solids.plate(face - Vector2.ONE * .062, .03, 5)
	for i in 14:
		var a := TAU * (i + .5) / 14
		var ray := PackedVector2Array([hub, hub + Vector2.from_angle(a - .11) * 1.8, hub + Vector2.from_angle(a + .11) * 1.8])
		for piece in Geometry2D.intersect_polygons(flat, ray):
			Till.ink(_b, piece, .0482, tint.lightened(.09))
	for i in 11:
		var at := Vector2(-.1 + .057 * i + .02 * sin(i * 4.0), .7 + .19 * absf(sin(i * 1.7)) + .06 * (i % 3))
		var r := .014 + .009 * ((i * 5) % 4)
		_seal(at.x, at.y, .0484, r, tint.lightened(.32))
		_seal(at.x, at.y, .0487, r * .8, tint.lightened(.12))
		Till.ink(_b, Till.oval(at.x - r * .35, at.y + r * .38, r * .24, r * .14, .7, 8), .049, tint.lightened(.6))
	_seal(hub.x + .012, hub.y - .016, .0486, .362, tint.darkened(.4), true)
	_seal(hub.x, hub.y, .049, .362, glow, true)
	_type(drink, .171, 1.489, .0493, .6, .28, INK)
	_type(drink, .163, 1.498, .0496, .6, .28, FOIL)
	_type("COLA", .167, 1.115, .0486, .5, .124, tint.darkened(.45))
	_type("COLA", .161, 1.121, .0489, .5, .124, SUN)
	Till.slab(_b, Vector3(-.401, 1.252, .026), Vector3(.232, .65, .009), .026, .003, STEEL)
	for k in 5:
		var y := 1.504 - k * .126
		Till.slab(_b, Vector3(-.401, y, .0345), Vector3(.2, .104, .003), .022, .001, INK)
		Till.slab(_b, Vector3(-.401, y, .036), Vector3(.184, .088, .022), .018, .009, PACKS[k])
		# A small tumbler with a straw says what the button does.
		var ink: Color = FOIL if k != 0 else INK
		Till.ink(_b, PackedVector2Array([Vector2(-.413, y - .022), Vector2(-.389, y - .022), Vector2(-.384, y + .012), Vector2(-.418, y + .012)]), .0583, ink)
		Till.ink(_b, PackedVector2Array([Vector2(-.4, y + .015), Vector2(-.395, y + .015), Vector2(-.386, y + .029), Vector2(-.391, y + .029)]), .0583, ink)
	Till.slab(_b, Vector3(-.401, .815, .026), Vector3(.17, .19, .008), .018, .003, STEEL)
	_b.turn(Vector3(-.401, .856, .033), Vector3.BACK, [STEEL.lightened(.12), Vector2(.034, 0), Vector2(.034, .004), Vector2(.03, .008), Vector2(0, .008)], 24)
	Till.ink(_b, Transform2D(0, Vector2(-.401, .856)) * Solids.plate(Vector2(.0065, .036), .003), .0413, INK)
	_b.turn(Vector3(-.345, .8, .033), Vector3.BACK, [INK, Vector2(.0115, 0), Vector2(.0115, .009), Vector2(.0095, .012), Vector2(0, .0125)], 16)
	Till.slab(_b, Vector3(-.413, .768, .0335), Vector3(.092, .052, .002), .012, .0008, INK)
	Till.slab(_b, Vector3(-.413, .774, .035), Vector3(.074, .03, .005), .006, .002, STEEL.darkened(.12))
	# The tray where the can drops, behind a flap that you push.
	Till.slab(_b, Vector3(.163, .487, .04), Vector3(.68, .21, .02), .035, .009, STEEL)
	Till.slab(_b, Vector3(.163, .487, .0585), Vector3(.62, .15, .0025), .02, .001, INK.darkened(.4))
	var home := _b.frame
	_b.frame = home * Transform3D(Basis(Vector3.RIGHT, -.13), Vector3(.163, .546, .064))
	Till.board(_b, Vector3(0, -.06, -.002), Vector3(.59, .118, .014), .014, .004, INK.lightened(.1))
	_b.rod(Vector3(-.26, -.107, .013), Vector3(.26, -.107, .013), .007, STEEL, 12)
	_b.frame = home
	_b.rod(Vector3(-.14, .547, .071), Vector3(.466, .547, .071), .0085, STEEL, 14)
	for i in 4:
		Till.ink(_b, Transform2D(0, Vector2(0, .066 + i * .036)) * Solids.plate(Vector2(.86, .017), .008, 4), .0006, INK)


func _news() -> void:
	# Both bins stand under the west window and face into the store.
	for j in 2:
		var center := 3.32 if j == 0 else 4.93
		var count := 5 if j == 0 else 7
		for row in 2:
			var h := .753 if row else .483
			var n := .359 if row else .561
			for i in count:
				if j == 1 and not row and i >= 4:
					continue
				_at(center + (count * .5 - .5 - i) * .256, n, h, Vector3.FORWARD)
				_b.frame = _b.frame.rotated_local(Vector3.RIGHT, -.23)
				if j == 0:
					var tint: Color = PACKS[(i * 5 + row) % 14]
					_put("magazine %d %d" % [i, row], Vector3.ZERO, _magazine.bind(i, tint))
				else:
					_put("loaf %d" % mini(i % 3, 1), Vector3.ZERO, _loaf.bind(LEAF if i % 3 else RED))
			_b.made = MADE
			_at(center, n + .061, h, Vector3.FORWARD)
			var wide := 1.32 if j == 0 else 1.82
			_b.edge = .004
			_b.box(Vector3(0, .029, .002), Vector3(wide, .069, .014), ORANGE)
			_b.edge = 0.0
			_b.pipe(PackedVector3Array([Vector3(-wide * .5, .064, .002), Vector3(wide * .5, .064, .002)]), .0095, .0095, ORANGE.lightened(.08), 12)


# A pile of one magazine. The copies behind have slipped a little.
func _magazine(i: int, tint: Color) -> void:
	for n in range(5, -1, -1):
		var slip := Vector3(.0025 * sin(n * 2.3 + i), .0022 * n + .002 * cos(n * 1.9 + i), .036 - .0135 * n) if n else Vector3(0, 0, .036)
		_b.box(Vector3(0, .1285, -.007) + slip, Vector3(.226, .252, .011), FOIL)
		_b.box(Vector3(0, .1285, 0) + slip, Vector3(.235, .257, .0022), tint if n % 2 == 0 else PACKS[(i * 3 + n) % 14])
	var front := .0374
	Till.ink(_b, Transform2D(0, Vector2(0, .224)) * Solids.plate(Vector2(.219, .05), .005), front, SUN)
	_type(["ZAP!", "SPORTS", "DIRT", "GOSSIP", "RADIO"][i], 0, .224, front + .0004, .195, .04, INK)
	_press = Transform2D(0, Vector2(.068, .068), 0, Vector2(.022, .108))
	_ply = front
	_strip = 0.0
	match i:
		0:
			_seal(.022, .108, front + .0002, .088, CREAM, true)
			_stamp(PackedVector2Array([Vector2(.3, 1), Vector2(-.55, -.12), Vector2(-.06, -.12), Vector2(-.3, -1), Vector2(.55, .2), Vector2(.06, .2)]), INK)
			_stamp(PackedVector2Array([Vector2(.2, .84), Vector2(-.4, -.04), Vector2(.04, -.04), Vector2(-.18, -.76), Vector2(.4, .13), Vector2(-.02, .13)]), SUN)
		1:
			_stamp(Till.oval(0, 0, 1, 1, 0, 28), INK)
			_stamp(Till.oval(0, 0, .94, .94, 0, 28), FOIL)
			for side: int in [-1, 1]:
				var seam := PackedVector2Array()
				for n in 20:
					var a := lerpf(-.8, .8, (n if n < 10 else 19 - n) / 9.0)
					seam.push_back(Vector2(side * (1.32 - (.8 if n < 10 else .74) * cos(a)), .8 * sin(a)))
				_stamp(seam, RED)
		2:
			_stamp(PackedVector2Array([Vector2(.36, -.5), Vector2(.52, -.34), Vector2(1.02, -.9), Vector2(.88, -1.04)]), INK)
			_stamp(Till.oval(-.1, .16, .8, .8, 0, 24), INK)
			_stamp(Till.oval(-.1, .16, .66, .66, 0, 24), ICE)
			for n in 5:
				_spot(-.36 + .13 * n, .5 - .05 * absf(n - 1.6), .052, .07, CHOC)
			_spot(-.1, .02, .26, .3, CHOC)
		3:
			for side: int in [1, -1]:
				var ink := PINK if side > 0 else FOIL
				var at := Vector2(side * .28, .3 - .3 * side)
				_stamp(PackedVector2Array([at + Vector2(-.3 * side, -.2), at + Vector2(.1 * side, -.3), at + Vector2(.44 * side, -.78)]), ink)
				_stamp(Transform2D(0, at) * Solids.plate(Vector2(1.25, .74), .33, 5), ink)
				for n in 3:
					_spot(at.x + (n - 1) * .3, at.y, .09, .09, INK)
		4:
			_stamp(PackedVector2Array([Vector2(.5, .38), Vector2(.58, .38), Vector2(.86, 1.06), Vector2(.79, 1.08)]), INK)
			_stamp(Solids.plate(Vector2(2, 1.2), .2, 4), INK)
			_stamp(Solids.plate(Vector2(1.86, 1.06), .15, 4), ORANGE)
			_stamp(Till.oval(-.42, -.05, .4, .4, 0, 20), INK)
			_ringed(-.42, -.05, .3, .24, CREAM)
			_ringed(-.42, -.05, .16, .1, CREAM)
			_stamp(Transform2D(0, Vector2(.42, .2)) * Solids.plate(Vector2(.72, .24), .05, 2), CREAM)
			_spot(.24, -.25, .13, .13, CREAM)
			_spot(.62, -.25, .13, .13, CREAM)
	for n in 3:
		_b.panel(-.082 + [0, .006, -.004][n], .17 - n * .012, front + .0003, .046 + [0, .012, -.008][n], .005, CREAM)
	_b.panel(-.084, .03, front + .0003, .044, .032, FOIL)
	for n in 5:
		_b.panel(-.1 + n * .008, .03, front + .0006, .002 + .002 * (n % 2), .024, INK)


# Bread in its paper band, seen from the heel.
func _loaf(tag: Color) -> void:
	_b.made = {EGG: "bread", CREAM: "paper", LEAF: "paper", RED: "paper"}
	var slice := PackedVector2Array()
	for p in Solids.flow([Vector3(.106, 0, 0), Vector3(.112, .012, 0), Vector3(.111, .1, 0), Vector3(.108, .158, 0), Vector3(.115, .176, 0), Vector3(.1175, .2, 0),
			Vector3(.109, .225, 0), Vector3(.088, .243, 0), Vector3(.048, .254, 0), Vector3(0, .257, 0)], 3):
		slice.push_back(Vector2(p.x, p.y))
	for i in range(slice.size() - 2, -1, -1):
		slice.push_back(Vector2(-slice[i].x, slice[i].y))
	var crust := EGG.darkened(.3)
	_b.raise(slice, Vector2(.09, .14), [crust, Vector2(.05, -.041), Vector2(0, -.03), Vector2(0, .025), Vector2(.025, .034), Vector2(.09, .04),
			EGG.darkened(.12), Vector2(.13, .0405), Vector2(.4, .0425), Vector2(1, .043)])
	# The band follows the loaf round its sides.
	var band: Array[PackedVector3Array] = []
	for y: float in [.066, .124]:
		var row := PackedVector3Array()
		for p: Vector2 in [Vector2(-.1135, -.03), Vector2(-.1135, .026), Vector2(-.1085, .038), Vector2(-.096, .0438), Vector2(0, .0452),
				Vector2(.096, .0438), Vector2(.1085, .038), Vector2(.1135, .026), Vector2(.1135, -.03)]:
			row.push_back(Vector3(p.x, y, p.y))
		band.push_back(row)
	Till.sheet(_b, band, [CREAM])
	Till.slab(_b, Vector3(0, .095, .0448), Vector3(.1, .043, .0014), .008, .0006, tag)
	Till.border(_b, Vector3(0, .095, .0464), Vector2(.092, .035), .005, .002, CREAM)
	for i in 3:
		_ear(Vector2((i - 1) * .017, .083), .026)


func _ear(foot: Vector2, tall: float) -> void:
	_press = Transform2D(0, Vector2(tall, tall), 0, foot)
	_ply = .0463
	_strip = 0.0
	_spot(0, .4, .035, .42, SUN)
	for i in 5:
		var side := -1 if i % 2 else 1
		_lens(side * .13, .5 + i * .1, .17, .08, SUN, PI * .5 - side * .55)


func _bakery() -> void:
	# The narrow end is seen from the aisle. The long side faces out through
	# the shop window, so let the front row of each tray show between the posts.
	_b.made = MADE
	_at(10.30, .60, 0, Vector3.LEFT)
	var case := _b.frame
	Till.shell(_b, Vector3(-.35, 1.41, -1.1), Vector3(.35, 1.5, 0), .024, .012, HOOD, true)
	_b.pipe(Solids.bend([Vector3(.35, .68, -1.09), Vector3(.35, .68, 0), Vector3(-.35, .68, 0), Vector3(-.35, .68, -1.09)], .014, .4), .012, .012, VIOLET, 12)
	_b.edge = .006
	for side: float in [-1,1]:
		_b.box(Vector3(.329*side,1.054,-1.016),Vector3(.041,.736,.04),VIOLET)
		_b.frame = case.translated_local(Vector3(side*.333,1.045,-.136)).rotated_local(Vector3.RIGHT,-.304)
		_b.box(Vector3.ZERO,Vector3(.032,.779,.032),VIOLET)
		_b.frame = case
	_b.edge = 0.0
	# The hot dog case hides this end, so the name is on the clerk's side.
	Till.slab(_b, Vector3(0, 1.455, .009), Vector3(.62, .066, .005), .022, .002, PINK)
	var donuts: Array[Solids] = [_donut(PINK), _donut(CHOC), _donut(CREAM)]
	for row in 3:
		var h := .695+row*.241
		var z := -.047-.087*row
		_b.made = MADE_FOOD
		_b.edge = .004
		_b.box(Vector3(0,h,(z-1.039)/2),Vector3(.633,.024,z+1.039),STEEL)
		_b.edge = 0.0
		Till.slab(_b, Vector3(0, h + .013, z - .004), Vector3(.633, .038, .016), .01, .006, EGG)
		_b.frame = case * Transform3D(Basis(Vector3.RIGHT, -PI * .5), Vector3(0, h + .012, (z - 1.039) / 2 - .012))
		Till.ink(_b, Solids.plate(Vector2(.594, z + .97), .014), .0006, FOIL)
		_b.frame = case
		for k in 4:
			for i in 3:
				if (k==2 and row==1 and i==1) or (row==2 and k==3):
					continue
				var turned := Basis(Vector3.UP, i * 2.1 + k * 1.37 + row)
				donuts[(row+k)%3].stamp(_b, Transform3D(turned, Vector3((i-1)*.196,h+.0442,z-.109-.194*k)))
	_b.made = MADE
	_at(10.85,.95,0,Vector3.FORWARD)
	_sign(Vector3(0, 1.455, .009), Vector2(1.06, .068), PINK)
	_type("DONUTS",0,1.455,.0148,.5,.05,INK)
	_at(10.85,.25,0)
	_sign(Vector3(0, 1.455, .009), Vector2(1.06, .068), PINK)
	_type("FRESH DONUTS",0,1.455,.0148,.84,.05,INK)
	# A crooked card with marker pen lettering in a wire holder.
	_b.made = MADE_GOODS
	_at(10.865,.61,1.5,Vector3.LEFT)
	_b.turn(Vector3(0, .0135, 0), Vector3.UP, [STEEL, Vector2(.05, 0), Vector2(.05, .003), Vector2(.045, .006), Vector2(.012, .009), Vector2(0, .009)], 24)
	_b.strut(Vector3(0, .02, -.007), Vector3(0, .3, -.007), .0045, STEEL, 10)
	_b.frame = _b.frame.translated_local(Vector3(0,.346,0)).rotated_local(Vector3.BACK,-.097)
	Till.board(_b, Vector3(0, 0, -.003), Vector3(.52, .24, .008), .018, .002, PLUM)
	Till.slab(_b, Vector3(0, 0, .0048), Vector3(.498, .218, .002), .012, .0008, PINK)
	for side: int in [-1, 1]:
		_b.hoop(Vector3(side * .02, -.103, .001), Vector3.RIGHT, .014, .0025, STEEL, 16, 8)
	_type("DONUTS",0,-.03,.0071,.43,.09,INK)
	_type("2 FOR 1",0,.065,.0071,.273,.05,PLUM)


func _sign(at: Vector3, size: Vector2, tint: Color) -> void:
	Till.slab(_b, at, Vector3(size.x, size.y, .005), size.y * .3, .002, tint)
	Till.border(_b, at + Vector3(0, 0, .0053), size - Vector2.ONE * .012, size.y * .22, .0025, tint.darkened(.3))


# A ring of dough with a pale belt from the frying, and icing that ran down a little before it set.
func _donut(glaze: Color) -> Solids:
	const RING := .051
	const FAT := Vector2(.028, .0345)
	var b := Solids.new()
	b.made = MADE_FOOD
	var outside: Array = [DOUGH.darkened(.12)]
	for a: float in [-1.571, -1.1, -.7, -.34]:
		outside.push_back(Vector2(RING + FAT.x * cos(a), maxf(FAT.y * sin(a), -.0315)))
	outside.append_array([DOUGH.lightened(.38), Vector2(RING + FAT.x * cos(-.02), 0), DOUGH, Vector2(RING + FAT.x * cos(.5), FAT.y * sin(.5))])
	b.turn(Vector3.ZERO, Vector3.UP, outside, 32)
	var inside: Array = [DOUGH]
	for a: float in [2.4, 2.9, 3.4, 4.0, 4.712]:
		inside.push_back(Vector2(RING + FAT.x * cos(a), maxf(FAT.y * sin(a), -.0315)))
	b.turn(Vector3.ZERO, Vector3.UP, inside, 32)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for step: Vector2 in [Vector2(0, -.001), Vector2(.035, .0022), Vector2(.16, .0031), Vector2(.36, .003), Vector2(.56, .003), Vector2(.76, .003), Vector2(.94, .0024), Vector2(1, -.001)]:
		var ring := PackedVector3Array()
		for i in 32:
			var way := TAU * i / 32
			var from := .2 - .19 * sin(way * 5.0) - .12 * sin(way * 3.0 + 1.0)
			var to := 3.0 + .16 * sin(way * 4.0)
			var a := lerpf(from, to, step.x)
			var r := RING + (FAT.x + step.y) * cos(a)
			ring.push_back(Vector3(cos(way) * r, (FAT.y + step.y) * sin(a), -sin(way) * r))
		rings.push_back(ring)
		tints.push_back(glaze)
	b.skin(rings, tints, Vector3.RIGHT)
	if glaze == CREAM:
		# Chocolate, drawn over it in a zigzag.
		var line := PackedVector3Array()
		for i in 109:
			var way := TAU * i / 108
			var a := PI * .5 + .82 * sin(way * 12.0)
			var r := RING + (FAT.x + .0036) * cos(a)
			line.push_back(Vector3(cos(way) * r, (FAT.y + .0036) * sin(a), -sin(way) * r))
		b.pipe(line, .0021, .0021, CHOC, 5)
		return b
	for i in 17:
		var way := i * 2.39996
		var a := PI * .5 + .85 * sin(i * 1.9)
		var out := Vector3(cos(way) * cos(a), sin(a), -sin(way) * cos(a))
		var at := Vector3(cos(way), 0, -sin(way)) * RING + Vector3(out.x * (FAT.x + .0042), out.y * (FAT.y + .0042), out.z * (FAT.x + .0042))
		var along := out.cross(Vector3.UP.rotated(Vector3.RIGHT, .3)).normalized().rotated(out, i * 1.3) * .0052
		b.pipe(PackedVector3Array([at - along, at + along]), .002, .002, PACKS[i % PACKS.size()], 6)
	return b


func _hot_food() -> void:
	# Roller grill on the window leg of the counter. Clear beneath the glass cover.
	_b.made = MADE
	_at(9.90,.675,.921,Vector3.FORWARD)
	Till.shell(_b, Vector3(-.284, .012, -.388), Vector3(.284, .15, -.02), .022, .008, INK)
	for x: float in [-.235, .235]:
		for z: float in [-.345, -.065]:
			_b.turn(Vector3(x, 0, z), Vector3.UP, [INK.lightened(.12), Vector2(.017, 0), Vector2(.02, .003), Vector2(.018, .014)], 16)
	Till.slab(_b, Vector3(0, .083, -.0125), Vector3(.545, .104, .008), .014, .002, STEEL)
	for x: float in [-.258, .258]:
		for y: float in [.045, .121]:
			_b.turn(Vector3(x, y, -.0047), Vector3.BACK, [STEEL.darkened(.25), Vector2(.0048, 0), Vector2(.0042, .002), Vector2(0, .003)], 10)
	for x: float in [-.195, .195]:
		var at := Vector3(x, .083, -.0046)
		_b.turn(at, Vector3.BACK, [INK, Vector2(.0365, 0), Vector2(.0365, .003), Vector2(.035, .0045), Vector2(0, .0045)], 28)
		_b.turn(at, Vector3.BACK, [ORANGE, Vector2(.0275, .0045), Vector2(.0275, .008), Vector2(.024, .011), Vector2(.0225, .026), Vector2(.0205, .0285), Vector2(0, .0285)], 24)
		Till.slab(_b, at + Vector3(0, .007, .028), Vector3(.0062, .029, .003), .002, .001, INK)
		for i in 7:
			var a := PI * (1.25 - i * .25)
			var tick := Transform2D(a, Vector2(x, .083) + Vector2.from_angle(a) * .0315)
			Till.ink(_b, tick * Solids.plate(Vector2(.0055, .0018), .0006, 1), .0002, FOIL)
	_b.turn(Vector3(0, .083, -.0046), Vector3.BACK, [STEEL, Vector2(.0135, 0), Vector2(.0125, .003), RED, Vector2(.0105, .0035), Vector2(.0085, .0065), Vector2(0, .0085)], 18)
	_b.edge = .005
	for x: float in [-.273,.273]:
		for z: float in [-.376,-.025]:
			_b.box(Vector3(x,.362,z),Vector3(.024,.422,.025),RED)
	_b.edge = 0.0
	_b.made = MADE_FOOD
	# The tray that catches the fat, and the bars that carry the rollers.
	_lay(9.90, .471, 1.0738, Vector3.FORWARD)
	Till.ink(_b, Solids.plate(Vector2(.53, .33), .012), .0008, STEEL.darkened(.3))
	_at(9.90,.675,.921,Vector3.FORWARD)
	_b.edge = .003
	for z: float in [-.362, -.046]:
		_b.box(Vector3(0, .165, z), Vector3(.53, .02, .012), STEEL)
	_b.edge = 0.0
	for i in 8:
		var x := (i-3.5)*.064
		_b.turn(Vector3(x,.177,-.369), Vector3.BACK, [STEEL.darkened(.35), Vector2(0, 0), Vector2(.018, 0), STEEL, Vector2(.0205, .0008), Vector2(.022, .003), Vector2(.022, .317),
				Vector2(.0205, .3192), Vector2(.018, .32), STEEL.darkened(.35), Vector2(0, .32)], 20)
		if i in [0,1,3,4,6]:
			var grill := _b.frame
			_b.frame = grill * Transform3D(Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP) * Basis(Vector3.UP, .5 * sin(i * 2.4)), Vector3(x + .032, .215, -.353))
			_put("sausage", Vector3.ZERO, _sausage, ALL)
			_b.frame = grill
	_b.made = MADE
	Till.shell(_b, Vector3(-.291, .5575, -.407), Vector3(.291, .679, .001), .034, .012, Color("d3592a"), true)
	_sign(Vector3(0, .618, .0125), Vector2(.545, .092), Color("ef9873"))
	_type("HOT DOGS",0,.618,.0183,.46,.06,INK)
	_at(9.9,.258,1.539)
	Till.board(_b, Vector3(0, 0, -.002), Vector3(.592, .114, .01), .022, .003, Color("f2835c"))
	Till.border(_b, Vector3(0, 0, .0083), Vector2(.568, .09), .014, .003, Color("d3592a"))
	_type("HOT DOGS",0,0,.0085,.46,.062,INK)
	# Paper napkins, one of them pulled halfway out.
	_at(9.242,1.025,.92,Vector3.LEFT)
	Till.shell(_b, Vector3(-.081, 0, -.081), Vector3(.081, .182, .081), .022, .014, EGG)
	Till.shell(_b, Vector3(-.0865, 0, -.0865), Vector3(.0865, .012, .0865), .024, .003, STEEL)
	Till.slab(_b, Vector3(0, .106, .0896), Vector3(.142, .098, .004), .016, .0018, STEEL)
	Till.slab(_b, Vector3(0, .106, .0926), Vector3(.118, .074, .002), .01, .0008, INK)
	for side in 2:
		var rows: Array[PackedVector3Array] = []
		for p: Vector2 in [Vector2(.128, .093), Vector2(.1275, .1), Vector2(.123, .108), Vector2(.113, .1125), Vector2(.098, .1135), Vector2(.08, .1145), Vector2(.0655, .1185), Vector2(.0635, .1215)]:
			var row := PackedVector3Array([Vector3(-.045, p.x, p.y), Vector3(0, p.x + .001, p.y + .0012), Vector3(.045, p.x, p.y)])
			if side == 0:
				row.reverse()
			rows.push_back(row)
		Till.sheet(_b, rows, [FOIL])
	# Blue sheet-metal bins face inward. Leave their backs low and unprinted.
	for side in 2:
		var w := 1.8 if side == 0 else 1.3
		var sheet := Color("3279a9") if side else Color("51709c")
		_at(4.93 if side == 0 else 3.32, .116, .56)
		_b.edge = .005
		_b.box(Vector3.ZERO,Vector3(w,.97,.025),sheet)
		_b.edge = 0.0
		for i in 4:
			Till.slab(_b, Vector3((i-1.5)*w*.245, 0, .011), Vector3(.034, .9, .012), .016, .008, Color("6885af"))
		_b.pipe(PackedVector3Array([Vector3(-w * .5 - .005, .478, .012), Vector3(w * .5 + .005, .478, .012)]), .021, .021, Color("98b4c7"), 14)
	# Short stacks of returnable cartons occupy the spare bays of the stock racks.
	for rack in 2:
		for r in 4:
			var y: float = [.151, .636, 1.111, 1.586][r]
			if rack == 0:
				_at(2.85, 8.972, y)
			else:
				_at(13.717, 1.31, y, Vector3.LEFT)
			_put("crate %d" % (r / 3), Vector3(.339 if r % 2 == 0 else -.378, 0, 0), _crate.bind(.214 if r == 3 else .305))


# Standing on its end, browned in stripes on the side that will be up.
func _sausage() -> void:
	const MEAT := Color("c14729")
	_b.made = MADE_FOOD
	_b.turn(Vector3.ZERO, Vector3.UP, [MEAT.darkened(.3), Vector2(0, -.003), Vector2(.004, -.002), MEAT, Vector2(.0065, .002), Vector2(.0165, .0055), Vector2(.0245, .0125),
			Vector2(.0285, .024), Vector2(.0292, .05), Vector2(.0292, .23), Vector2(.0285, .258), Vector2(.0245, .2695), Vector2(.0165, .2765), Vector2(.0065, .28),
			MEAT.darkened(.3), Vector2(.004, .284), Vector2(0, .285)], 24)
	var first := _b._points.size()
	for i in 4:
		Till.ink(_b, Transform2D(.42, Vector2(0, .066 + i * .05)) * Solids.plate(Vector2(.052, .0075), .0037), .0004, MEAT.darkened(.5), .005)
	Till.curl(_b, first, .0292)


# A corrugated box, taped over the flaps, with a hole to carry it by.
func _crate(h: float) -> void:
	const BOARD := Color("B7834B")
	_b.edge = .004
	_b.box(Vector3(0, h * .5, 0), Vector3(.624, h, .315), BOARD)
	_b.edge = 0.0
	var tape := EGG.darkened(.06)
	var over: Array[PackedVector3Array] = []
	for p: Vector2 in [Vector2(h * .68, .1581), Vector2(h - .003, .1581), Vector2(h + .0006, .1545), Vector2(h + .0006, -.157)]:
		over.push_back(PackedVector3Array([Vector3(-.036, p.x, p.y), Vector3(.036, p.x, p.y)]))
	Till.sheet(_b, over, [tape])
	for i in 8:
		var x := -.0315 + i * .009
		_b.face(Vector3(x, h * .68 - .006, .1581), Vector3(x + .0045, h * .68 + .0002, .1581), Vector3(x - .0045, h * .68 + .0002, .1581), tape)
	Till.slab(_b, Vector3(-.17, h * .54, .1576), Vector3(.21, .118, .0014), .008, .0005, CREAM)
	_b.panel(-.17, h * .54 + .043, .1593, .194, .014, BLUE)
	_type("12 PK", -.17, h * .54 - .008, .1593, .143, .057, INK)
	# The hole, with the shadow of the board's thickness along its top.
	Till.ink(_b, Transform2D(0, Vector2(.17, h * .72)) * Solids.plate(Vector2(.098, .032), .0155, 5), .1579, BOARD.darkened(.45))
	Till.ink(_b, Transform2D(0, Vector2(.17, h * .72 - .003)) * Solids.plate(Vector2(.095, .024), .0118, 5), .1582, INK)
	for i in 2:
		var x := .13 + i * .075
		Till.ink(_b, PackedVector2Array([Vector2(x - .006, h * .2), Vector2(x + .006, h * .2), Vector2(x + .006, h * .36), Vector2(x + .017, h * .36),
				Vector2(x, h * .36 + .026), Vector2(x - .017, h * .36), Vector2(x - .006, h * .36)]), .1579, BOARD.darkened(.35))
	_b.panel(.1675, h * .2 - .012, .1579, .12, .006, BOARD.darkened(.35))


func _cold_cases() -> void:
	# Leave the live cooler cans and crate at the front of the refrigerated shelves.
	_at(.862, 3.2, 0, Vector3.RIGHT)
	for row in 3:
		var height: float = [.422, .962, 1.482][row]
		for i in 19:
			var x := (i - 9) * .164
			if row == 0 and i in [3, 4, 5]:
				continue  # the loose bottle crate stands here
			if row > 0 and i < 10:
				var sort := row - 1
				_put("cold drink %d" % sort, Vector3(x, height, -.412), _bottle.bind([TEAL, PLUM][sort], [SUN, PINK][sort]), -.5)
			else:
				_put("milk %d" % mini(i / 15, 1), Vector3(x, height, -.3585), _milk.bind(BLUE if i < 15 else RED))
		_b.made = MADE_GOODS
		var lip := -.0218 if row == 0 else -.0618
		Till.slab(_b, Vector3(0, height - .022, lip), Vector3(3.26, .034, .007), .005, .003, STEEL)
		for i in 5:
			var x := (i - 2) * .615
			Till.slab(_b, Vector3(x, height - .0215, lip + .007), Vector3(.141, .04, .002), .005, .0008, SUN)
			for n in 9:
				_b.panel(x + .012 + n * .0055, height - .0215, lip + .0094, .0015 + .0012 * (n * 5 % 3), .022, INK)
			_b.panel(x - .034, height - .0215, lip + .0094, .046, .014, RED)
	_b.made = MADE_COLD
	Till.shell(_b, Vector3(-1.72, 2.02, -.862), Vector3(1.7, 2.24, .078), .02, .008, Color("2A8F56"), true)
	Till.slab(_b, Vector3(-.01, 2.136, .0855), Vector3(3.334, .172, .012), .03, .005, Color("425788"))
	Till.border(_b, Vector3(-.01, 2.136, .0978), Vector2(3.29, .13), .018, .005, ICE)
	_type("ICE COLD", 0, 2.136, .0979, 1.2, .098, ICE)
	# Frost has crept over its lower edge and hangs down in round drops.
	var frost: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(.06, -.009), Vector2(0, .001), Vector2(.12, .0105), Vector2(.5, .014), Vector2(.9, .0115), Vector2(1, 0)]:
		var row := PackedVector3Array()
		for i in 361:
			var x := (i / 360.0 - .5) * 3.4 - .01
			var drop := pow(.5 + .5 * cos(x * 72.0 + 1.4 * sin(x * 5.3)), 1.4) * (.016 + .026 * absf(sin(x * 2.9 + .6)) + .008 * sin(x * 13.0))
			row.push_back(Vector3(x, lerpf(2.024 - drop, 2.052 + .003 * sin(x * 11.0) + .0015 * sin(x * 37.0), step.x), .0975 + step.y))
		frost.push_back(row)
	Till.sheet(_b, frost, [FOIL])
	# Repeated glass-door cases with actual bottle rows and tubular handles.
	for side in 2:
		var count := 3 if side == 0 else 5
		var width := 1.21 if side == 0 else 1.166
		var top := 2.12 if side == 0 else 2.28
		var bottom := .24 if side == 0 else .21
		for j in count:
			if side == 0:
				_at(.912, 5.74 + j * width, 0, Vector3.RIGHT)
			else:
				_at(4.01 + (j + .5) * width, 8.559, 0)
			_put("door %d" % side, Vector3.ZERO, _cold_door.bind(width, bottom, top), ALL)
			for r in 5:
				var level := bottom + .015 + r * (top - bottom) * .2
				var k := (3 * j + r * 2 + 4 * side) % 14
				for i in 7:
					if (i * 2 + j * 7 + r * 3) % 17 == 3:
						continue
					var ink: Color = [Color("52303B"), TEAL, Color("935025"), BLUE][(k + i / 4) % 4]
					var label: Color = PACKS[(k + i / 4) % PACKS.size()]
					_put("bottle " + ink.to_html() + label.to_html(), Vector3((i - 3) * .143, level + .0125, -.164), _bottle.bind(ink, label), -.5)
	_at(6.925, 8.53, 0)
	_b.made = MADE_COLD
	for i in 5:
		var x := (i - 2) * 1.166
		Till.slab(_b, Vector3(x, 2.37, .0004), Vector3(1.13, .142, .01), .03, .004, INK)
		Till.border(_b, Vector3(x, 2.37, .0107), Vector2(1.098, .11), .02, .003, ICE.darkened(.25))
		_type(["DAIRY", "SODA", "COLA", "BEER", "JUICE"][i], x, 2.37, .0108, .5, .078, ICE)
	# Transparent sheets are batched separately so they do not obscure other stock.
	var opaque := _b
	_b = Solids.new()
	_at(6.925, 8.552, 1.245)
	_b.panel(0, 0, 0, 5.834, 2.07, FOIL)
	_at(.918, 6.95, 1.18, Vector3.RIGHT)
	_b.panel(0, 0, 0, 3.696, 1.88, FOIL)
	_at(10.30,.60,0,Vector3.LEFT)
	var a := Vector3(-.327,.695,-.014)
	var c := Vector3(.327,1.41,-.241)
	_b.face(a,Vector3(-a.x,a.y,a.z),c,FOIL,Vector3(-c.x,c.y,c.z))
	for side: int in [-1,1]:
		var x := side*.332
		_b.face(Vector3(x,.697,-1.033), Vector3(x,.697,a.z), Vector3(x,c.y,c.z),
				FOIL,Vector3(x,c.y,-1.033))
	_at(9.9,.47,.92)
	_b.panel(0,.357,.171,.522,.415,FOIL)
	_b.panel(0,.357,-.18,.522,.415,FOIL)
	var tint := StandardMaterial3D.new()
	tint.albedo_color = Color(.52,.82,.98,.145)
	tint.cull_mode = BaseMaterial3D.CULL_DISABLED
	tint.roughness = .31
	tint.metallic_specular = .08
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_b.bake(self, "Refrigerated glass", tint, 42)
	_b = opaque


# A steel door with a rubber seal round the glass, and the five shelves behind it.
func _cold_door(width: float, bottom: float, top: float) -> void:
	_b.made = MADE_COLD
	var h := (top - bottom) * .5
	var half := width * .5
	var middle := bottom + h
	_b.edge = .006
	for side: int in [-1, 1]:
		_b.box(Vector3(side * (half - .026), middle, .023), Vector3(.049, h * 2 - .004, .035), STEEL)
		_b.box(Vector3(0, middle + side * (h - .03), .0225), Vector3(width - .098, .056, .034), STEEL)
	_b.edge = .004
	for side: int in [-1, 1]:
		_b.box(Vector3(side * (half - .061), middle, .024), Vector3(.021, h * 2 - .116, .03), INK)
		_b.box(Vector3(0, middle + side * (h - .068), .0235), Vector3(width - .143, .02, .029), INK)
	for r in 5:
		var level := bottom + .015 + r * h * .4
		_b.box(Vector3(0, level, -.227), Vector3(width - .074, .023, .368), STEEL)
		_b.box(Vector3(0, level, -.0415), Vector3(width - .082, .026, .009), FOIL)
	_b.edge = 0.0
	var x := half - .096
	_b.pipe(PackedVector3Array([Vector3(x, .858, .098), Vector3(x, 1.4545, .098)]), .0165, .0165, INK, 16)
	for side: int in [-1, 1]:
		_b.turn(Vector3(x, 1.156 + side * .2985, .098), Vector3.UP * side, [STEEL, Vector2(.0185, -.03), Vector2(.0185, .002), Vector2(.016, .006), Vector2(0, .0075)], 16)
		var foot := Vector3(half - .03, 1.156 + side * .264, .04)
		_b.turn(foot, Vector3.BACK, [STEEL, Vector2(.0165, 0), Vector2(.0165, .003), Vector2(.0135, .006), Vector2(.0095, .0065)], 16)
		_b.strut(foot, foot + Vector3(0, 0, .052), .0095, STEEL, 12)
		_b.strut(foot + Vector3(0, 0, .05), Vector3(x, foot.y, .098), .0095, STEEL, 12)
		# The hinges are on the other side.
		_b.rod(Vector3(-half + .012, middle + side * (h - .13) - .035, .043), Vector3(-half + .012, middle + side * (h - .13) + .035, .043), .0085, STEEL, 12)


# Reserve gaps around the loose items. A stacked group never covers a hand target.
func _reserved(row: int, side: int, tier: int, n: float) -> bool:
	if row == 0 and side < 0:
		return (tier == 0 and absf(n - 6.6) < .46) or (tier == 1 and absf(n - 3.48) < .49) or (tier == 2 and absf(n - 4.67) < .45)
	if row == 0:
		return tier == 1 and absf(n - 3.2) < .39
	if side < 0:
		return tier == 1 and absf(n - 3.35) < .32
	return (tier == 0 and absf(n - 6.2) < .48) or (tier == 1 and absf(n - 4.75) < .36)


func _gondolas() -> void:
	const FOOD := ["BEANS","FLAKES","POP","CHIPS","SOUP","CORN","OATS",
			"COLA","PEAS","FUDGE","SALTS","MINT","JUICE","POPS"]
	const PRICES := ["59c","99c","35c","49c","89c","59c","79c",
			"89c","35c","99c","69c","49c","79c","99c"]
	for j in 2:
		var center := 5.45 if j == 0 else 3.02
		for side: int in [-1, 1]:
			for r in 3:
				var level := .16 + r * .42
				_at(center + side * (.40 - r * .02), 5, level, Vector3.RIGHT * side)
				_labels.frame = _b.frame
				_b.made = MADE_GOODS
				_rail(4.894)
				for i in 24:
					var along := (i - 11.5) * .202
					if _reserved(j, side, r, 5 + side * along) or (i + j * 7 + r * 9) % 23 == 2:
						continue
					var k := (i / 4 + r * 5 + j * 2 + (3 if side == 1 else 0)) % 14
					var color: Color = PACKS[k]
					var depth := .014 + ((i * 7 + j) % 6) * .01
					if k % 5 == 2:
						_put(FOOD[k], Vector3(along, 0, -.092 - depth), _bottle.bind(TEAL, color, FOOD[k]))
					elif k % 4 == 0:
						_put(FOOD[k], Vector3(along, 0, -.1 - depth), _tin.bind(.0805, .216, color, FOOD[k]))
					else:
						_put(FOOD[k], Vector3(along, 0, -depth), _carton.bind(k, FOOD[k]))
					if i % 4 == 1:
						Till.slab(_b, Vector3(along, -.021, .0088), Vector3(.137, .05, .0022), .006, .0009, SUN)
						_b.panel(along, -.0405, .0113, .122, .003, RED)
						_labels.lettering(PRICES[k], Vector3(along,-.0185,.0115), .09, .029, INK)
		_b.made = MADE_GOODS
		for north in 2:
			_at(center, 7.5 if north else 2.5, 0, Vector3.FORWARD if north else Vector3.BACK)
			_poster(BLUE if j else PLUM, "CHIPS" if j else "CEREAL", "49c" if j else "99c", "CHIPS" if j else "FLAKES")


# The channel along the edge of a shelf that holds the prices.
func _rail(wide: float) -> void:
	Till.slab(_b, Vector3(0, -.02, 0), Vector3(wide, .038, .009), .005, .003, EGG)
	for y: float in [-.0325, -.0075]:
		_b.panel(0, y, .0092, wide - .012, .0022, EGG.darkened(.3))


func _poster(tint: Color, words: String, price: String, food: String) -> void:
	Till.slab(_b, Vector3(0, .727, 0), Vector3(.741, 1.285, .012), .035, .005, ORANGE)
	var sheet := Vector2(.688, 1.16)
	Till.slab(_b, Vector3(0, .743, .0118), Vector3(sheet.x, sheet.y, .0016), .02, .0006, tint)
	var middle := Transform2D(0, Vector2(0, .743))
	var flat := middle * Solids.plate(sheet - Vector2.ONE * .002, .019)
	for i in 14:
		var a := TAU * (i + .5) / 14
		var hub := Vector2(0, .86)
		for piece in Geometry2D.intersect_polygons(flat, PackedVector2Array([hub, hub + Vector2.from_angle(a - .11) * 1.4, hub + Vector2.from_angle(a + .11) * 1.4])):
			Till.ink(_b, piece, .0136, tint.lightened(.12))
	_seal(.01, .846, .0139, .305, tint.darkened(.4), true)
	_seal(0, .86, .0143, .305, SUN, true)
	_type(words, 0, .925, .0147, .43, .08, INK)
	_type(price, 0, .785, .0147, .29, .135, RED)
	_seal(0, .345, .0143, .152, CREAM)
	_seal(0, .345, .0146, .14, SUN if food == "CHIPS" else TEAL)
	_picture(food, 0, .345, .0149, .112)
	for x: float in [-.345, .345]:
		for y: float in [.112, 1.342]:
			_b.turn(Vector3(x, y, .0118), Vector3.BACK, [STEEL, Vector2(.0095, 0), Vector2(.0085, .003), Vector2(.0045, .0055), Vector2(0, .006)], 14)


# Small goods on the shelves behind the till. They face the clerk.
func _small_goods() -> void:
	_b.made = MADE_GOODS
	for r in 3:
		_at(11.54, 2.59, [.9, 1.225, 1.485][r], Vector3.LEFT)
		_labels.frame = _b.frame
		if r > 0:
			Till.slab(_b, Vector3(0, -.0125, .0202), Vector3(3.186, .025, .006), .005, .002, EGG)
		for i in 22:
			if (i * 5 + r * 3) % 11 == 4:
				continue
			var k := (i / 2 + r * 3) % 10
			var along := (i - 10.5) * .142
			var h: float = [.152, .118, .136, .104][k % 4] * (1.3 if r == 0 else 1.0)
			var z := -.025 - .008 * ((i * 3 + r) % 3)
			_put("small %d %d" % [k, mini(r, 1)], Vector3(along, 0, z), _small.bind(k, h))
	# The other side of the shelves faces the vending machines.
	for i in 3:
		_at(11.74, 1.56 + i * 1.03, 1.28, Vector3.RIGHT)
		_b.made = MADE_GOODS
		var ink: Color = [BLUE, RED, LEAF.darkened(.3)][i]
		Till.slab(_b, Vector3(0, -.01, .0004), Vector3(.6, .68, .004), .012, .0015, FOIL)
		var head := PackedVector2Array([Vector2(.284, .314), Vector2(-.284, .314)])
		for n in 13:
			head.push_back(Vector2(-.284 + n * .568 / 12, .085 + .014 * sin(n * 1.05)))
		Till.ink(_b, head, .0047, ink)
		_type(["ICE", "MILK", "BREAD"][i], 0, .212, .005, .44, .14, FOIL)
		_seal(.126, -.156, .0047, .135, ink.lightened(.45), true)
		_seal(.12, -.148, .005, .135, SUN, true)
		_type(["99c", "1.09", "79c"][i], .12, -.148, .0053, .17, .076, INK)
		_advert(i, ink)
		for x: float in [-.28, .28]:
			for y: float in [-.33, .31]:
				var tape := _b.frame
				_b.frame = tape * Transform3D(Basis(Vector3.BACK, PI * .25 * signf(x * (y + .01))), Vector3(x, y, .005))
				_b.panel(0, 0, .0004, .034, .095, CREAM.darkened(.1))
				_b.frame = tape


func _advert(i: int, ink: Color) -> void:
	_press = Transform2D(0, Vector2(.12, .12), 0, Vector2(-.15, -.14))
	_ply = .0047
	_strip = 0.0
	if i == 0:
		# Ice cubes, a little askew.
		for n in 3:
			var at := Vector2([-.45, .5, .05][n], [-.6, -.5, .45][n])
			var pose := Transform2D([.14, -.2, .3][n], at)
			_stamp(pose * Solids.plate(Vector2(.92, .92), .16), ICE.darkened(.35))
			_stamp(pose * (Transform2D(0, Vector2(-.05, .06)) * Solids.plate(Vector2(.76, .76), .12)), ICE)
			_stamp(pose * PackedVector2Array([Vector2(-.33, .06), Vector2(-.33, .34), Vector2(-.05, .34)]), FOIL)
	elif i == 1:
		_stamp(PackedVector2Array([Vector2(-.5, -1.05), Vector2(.5, -1.05), Vector2(.66, .95), Vector2(-.66, .95)]), ink.lightened(.45))
		_stamp(PackedVector2Array([Vector2(-.44, -.98), Vector2(.44, -.98), Vector2(.54, .45), Vector2(-.54, .45)]), CREAM)
		_spot(0, .45, .54, .1, FOIL)
		_stamp(PackedVector2Array([Vector2(-.36, -.7), Vector2(-.27, -.7), Vector2(-.33, .25), Vector2(-.42, .25)]), FOIL)
	else:
		for n in 2:
			var shape := PackedVector2Array([Vector2(.82, -.85), Vector2(.82, .22), Vector2(.98, .42), Vector2(.86, .74), Vector2(.45, .9), Vector2(0, .95),
					Vector2(-.45, .9), Vector2(-.86, .74), Vector2(-.98, .42), Vector2(-.82, .22), Vector2(-.82, -.85)])
			_stamp(Transform2D(0, Vector2(1 - n * .16, 1 - n * .16), 0, Vector2(0, .01 * n)) * shape, EGG if n else DOUGH)


# Crisps on the back of the drinks island, towards the beer case.
func _snacks() -> void:
	const NAMES := ["CHIPS", "PUFFS", "RINGS", "CORN", "NUTS"]
	for r in 3:
		_at([9.86, 9.84, 9.82][r], 6.45, [.16, .525, .845][r], Vector3.RIGHT)
		_labels.frame = _b.frame
		_b.made = MADE_GOODS
		Till.slab(_b, Vector3(0, -.0125, 0), Vector3(2.15, .025, .007), .005, .0025, EGG)
		for i in 20:
			var row := i / 10
			if (i * 3 + r * 5) % 13 == 4:
				continue
			var k := ((i % 10) / 2 + r * 2) % 5
			# From the coffee you look down behind the top row, so those bags are round.
			_put("bag %d %d" % [k, r / 2], Vector3((i % 10 - 4.5) * .213, 0, -.07 - row * .085),
					_bag.bind(k, .25 + .012 * (k % 3), [RED, SUN, BLUE, LEAF, PLUM][k], CREAM if k != 1 else ORANGE, NAMES[k], 1 + r / 2),
					ALL if r == 2 else -.906)


# Printing lives on the moving mesh, so it stays with a box you pick up.
func _loose_box(carton: MeshInstance3D, paint: Material) -> void:
	const YELLOW := Color("F2C830")
	var original := _b
	_b = Solids.new()
	_b.made = MADE_GOODS
	var bounds := carton.get_aabb()
	# Soft card just outside the room's sharp box.
	var size := bounds.size + Vector3.ONE * .004
	_b.edge = .0035
	_b.frame.origin = bounds.get_center()
	_b.box(Vector3.ZERO, size, YELLOW)
	_b.edge = 0.0
	for side in 4:
		var normal := Vector3.BACK.rotated(Vector3.UP, PI * .5 * side)
		var extent := size.z if side % 2 else size.x
		var depth := size.x if side % 2 else size.z
		_b.frame = Transform3D(Basis(Vector3.UP, PI * .5 * side), bounds.get_center() + normal * depth * .5)
		Till.ink(_b, Solids.plate(Vector2(extent - .014, .184), .008), .0003, ORANGE)
		Till.ink(_b, Transform2D(0, Vector2(0, .048)) * Solids.plate(Vector2(extent - .014, .066), .008), .0006, RED)
		_type("CHIPS", 0, .047, .0009, extent - .034, .037, FOIL)
		_seal(.0015, -.0395, .0006, .046, ORANGE.darkened(.35), true)
		_seal(0, -.037, .0009, .046, CREAM, true)
		_picture("CHIPS", 0, -.037, .0011, .029)
	_b.frame = Transform3D(Basis(Vector3.RIGHT, -PI * .5), bounds.get_center() + Vector3.UP * size.y * .5)
	_b.panel(0, 0, .0003, size.x - .006, .0018, YELLOW.darkened(.4))
	Till.ink(_b, Solids.plate(Vector2(size.x - .05, .034), .004), .0006, CREAM)
	_b.bake(carton, "Carton printing", paint, 24)
	_b = original


# A tin with rolled rims, a sunk lid and a paper label right round it.
func _tin(r: float, h: float, tint: Color, food: String, named := true) -> void:
	_b.turn(Vector3.ZERO, Vector3.UP, [STEEL, Vector2(r * 1.02, .001), Vector2(r, .011), tint, Vector2(r, h * .22),
			CREAM, Vector2(r, h * .84), tint, Vector2(r, h - .013), STEEL, Vector2(r * 1.02, h - .008), Vector2(r * 1.015, h - .001),
			Vector2(r * .96, h), STEEL.darkened(.25), Vector2(r * .93, h - .006), STEEL.lightened(.15), Vector2(0, h - .006)], 22)
	var first := _b._points.size()
	_picture(food, 0, h * (.42 if named else .53), .0004, r * (.42 if named else .58), .011)
	Till.curl(_b, first, r)
	if named:
		_labels.lettering(food, Vector3(0, h * .7, .0007), .08, .026, INK)
		Till.curl(_labels, 0, r)


# A soda bottle with a crown cap. Blue and plum are glass in the table, but a label in those colours is paper.
func _bottle(glass: Color, label: Color, drink := "") -> void:
	_b.made = {label: "paper", CREAM: "paper", glass: "glass"}
	var edge := label.darkened(.25)
	_b.turn(Vector3.ZERO, Vector3.UP, [glass.darkened(.3), Vector2(.052, 0), Vector2(.0605, .013), glass, Vector2(.061, .057),
			edge, Vector2(.061, .064), label, Vector2(.061, .176), edge, Vector2(.061, .183), glass, Vector2(.0605, .208),
			Vector2(.0525, .238), Vector2(.036, .262), glass.lightened(.2), Vector2(.0245, .286), Vector2(.0215, .309)], 16)
	var first := _b._points.size()
	if drink:
		Till.ink(_b, Transform2D(0, Vector2(0, .127)) * Solids.plate(Vector2(.07, .036), .01), .0005, CREAM, .012)
		Till.ink(_b, Transform2D(0, Vector2(0, .1)) * Solids.plate(Vector2(.08, .005), .002), .0005, CREAM, .012)
		_labels.lettering(drink, Vector3(0, .127, .0008), .056, .024, INK)
		Till.curl(_labels, 0, .061)
	else:
		Till.ink(_b, Till.oval(0, .12, .029, .029, 0, 20), .0005, CREAM, .012)
		var star := PackedVector2Array()
		for i in 10:
			star.push_back(Vector2(0, .119) + Vector2.from_angle(PI * (.5 + i * .2)) * (.0095 if i % 2 else .0225))
		Till.ink(_b, star, .0008, edge, .012)
	Till.curl(_b, first, .061)
	_b.made = {label: "painted_metal"}
	_b.turn(Vector3.ZERO, Vector3.UP, [label, Vector2(.0272, .309), Vector2(.0268, .322), Vector2(.0232, .3325), Vector2(0, .334)], 12)


# Cereal and the like: a tuck flap on top, a wave of colour round the foot, the name and what is in it.
func _carton(k: int, food: String) -> void:
	var tint: Color = PACKS[k]
	var dark := tint.darkened(.3)
	var h := .205 + .028 * (k % 5)
	_b.edge = .0035
	_b.box(Vector3(0, h * .5, -.109), Vector3(.185, h, .218), tint)
	_b.edge = 0.0
	var wave := PackedVector2Array([Vector2(-.089, .0035), Vector2(.089, .0035)])
	for i in 9:
		var x := .089 - i * .02225
		wave.push_back(Vector2(x, h * .17 + .011 * sin(x * 34.0 + k)))
	Till.ink(_b, wave, .0003, dark)
	for side: int in [-1, 1]:
		var x := side * .0928
		var up := h * .17 + .011 * sin(side * .089 * 34.0 + k)
		var near := -.0035 if side > 0 else -.2145
		var far := -.2145 if side > 0 else -.0035
		_b.face(Vector3(x, .0035, near), Vector3(x, .0035, far), Vector3(x, up, far), dark, Vector3(x, up, near))
		near = -.045 if side > 0 else -.173
		far = -.173 if side > 0 else -.045
		x += side * .0002
		_b.face(Vector3(x, h * .36, near), Vector3(x, h * .36, far), Vector3(x, h * .84, far), CREAM, Vector3(x, h * .84, near))
		# What is in it, in lines too small to read.
		for i in 5:
			var y := h * (.76 - i * .075)
			var tall := h * (.05 if i == 0 else .02)
			var a := Vector3(x + side * .0003, y, lerpf(near, far, .1))
			var b := Vector3(a.x, y, lerpf(near, far, [.6, .9, .82, .9, .5][i]))
			_b.face(a, b, b + Vector3(0, tall, 0), dark, a + Vector3(0, tall, 0))
	var r := minf(.076, h * .28)
	_seal(0, h * .35, .0006, r, CREAM)
	_seal(0, h * .35, .0009, r * .93, SUN if k % 2 else TEAL, k % 3 == 0)
	_picture(food, 0, h * .35, .0012, r * .74)
	var band := Vector2(.164, h * .25)
	Till.ink(_b, Transform2D(0, Vector2(0, h * .785)) * Solids.plate(band, .012), .0005, CREAM)
	Till.border(_b, Vector3(0, h * .785, .0008), band - Vector2.ONE * .006, .009, .0018, dark)
	_labels.lettering(food, Vector3(0, h * .785, .001), .134, h * .25 - .022, tint.darkened(.58))
	_b.frame = Transform3D(Basis(Vector3.RIGHT, -PI * .5), Vector3(0, h, -.109))
	_b.panel(0, -.012, .0003, .179, .0016, dark)
	Till.ink(_b, Till.oval(0, -.012, .034, .026, 0, 10, PI, TAU), .0005, tint.lightened(.2))
	_b.panel(0, -.012, .0007, .06, .0022, dark)
	_b.frame = Transform3D.IDENTITY


# A milk carton with a folded gable.
func _milk(tint: Color) -> void:
	_b.edge = .003
	_b.box(Vector3(0, .125, -.0685), Vector3(.142, .25, .137), CREAM)
	_b.edge = .0015
	_b.box(Vector3(0, .3125, -.0685), Vector3(.137, .029, .007), CREAM)
	_b.edge = 0.0
	_b.face(Vector3(-.0705, .2485, -.0008), Vector3(.0705, .2485, -.0008), Vector3(.068, .3, -.0655), tint, Vector3(-.068, .3, -.0655))
	for side: int in [-1, 1]:
		var near := Vector3(side * .0705, .2485, -.0008)
		var far := Vector3(side * .0705, .2485, -.1362)
		var tip := Vector3(side * .068, .3, -.0685)
		var fold := Vector3(side * .037, .292, -.0685)
		var sides := [[near, far, fold], [near, fold, tip], [far, tip, fold]]
		for i in 3:
			var p: Array = sides[i]
			if side < 0:
				p.reverse()
			_b.face(p[0], p[1], p[2], tint.darkened(.12 * i))
	var wave := PackedVector2Array([Vector2(-.068, .003), Vector2(.068, .003)])
	for i in 9:
		wave.push_back(Vector2(.068 - i * .017, .06 + .013 * sin(i * .95)))
	Till.ink(_b, wave, .0003, tint)
	_seal(0, .155, .0003, .05, tint)
	var drop := PackedVector2Array([Vector2(0, .195)])
	for i in 11:
		drop.push_back(Vector2(0, .1455) + Vector2.from_angle(2.75 + i * .378) * .0245)
	Till.ink(_b, drop, .0006, FOIL)
	Till.ink(_b, Till.oval(-.009, .142, .0035, .009, .35, 8), .0009, tint.lightened(.55))


# A pillow pack: flat crimped ends, and full where the name goes.
func _bag(k: int, h: float, tint: Color, band: Color, food: String, halves: int) -> void:
	const W := .198
	_b.made = MADE_BAGS
	var rows: Array[PackedVector3Array] = []
	for v: float in [0.0, .06, .16, .29, .44, .59, .74, .86, .95, 1.0]:
		var row := PackedVector3Array()
		var end := pow(1.0 - sin(PI * v), 2.0)
		for i in 15:
			var u := sin((i - 7) * PI / 14)
			var y := .013 + v * (h - .028) + (.006 * sin(u * 4.0 + k) if v in [.29, .74] else 0.0)
			var at := Vector3(u * W * .5 * (1.0 - .05 * sin(PI * v)), y, 0)
			# The foil gathers into folds where it is sealed.
			at.z = _swell(at.x, y, h) + end * (1.0 - u * u) * (.0026 if i % 2 else -.0026) * (0.0 if v in [0.0, 1.0] else 1.0)
			row.push_back(at)
		rows.push_back(row)
	for half in halves:
		_b.frame.basis = Basis(Vector3.UP, PI * half)
		Till.sheet(_b, rows, [tint, tint, tint, band, band, band, tint, tint, tint])
		for top in 2:
			for i in 18:
				var a := Vector3((i - 9) * .011, h - .015 if top else 0.0, .0009 if i % 2 else -.0009)
				var b := Vector3(a.x + .011, a.y, -a.z)
				var tall := Vector3(0, .0135, 0)
				var notch := Vector3(0, .002, 0)
				_b.face(a, b, b + tall + (notch if top and i % 2 else Vector3.ZERO), tint.darkened(.1 if i % 2 else .2),
						a + tall + (Vector3.ZERO if i % 2 or not top else notch))
	_b.frame = Transform3D.IDENTITY
	var first := _b._points.size()
	_picture(food, 0, h * .385, .0008, .033, .011)
	_drape(_b, first, h)
	_labels.lettering(food, Vector3(0, h * .61, .001), .12, .038, INK)
	_drape(_labels, 0, h)


func _swell(x: float, y: float, h: float) -> float:
	var u := minf(absf(x) / .099, 1.0)
	var v := clampf(absf((y - .013) / (h - .028) * 2.0 - 1.0), 0, 1)
	return .044 * pow(1.0 - pow(u, 3.4), .6) * pow(1.0 - pow(v, 3.4), .7)


# Lay a flat print on the full side of a bag.
func _drape(b: Solids, first: int, h: float) -> void:
	for i in range(first, b._points.size()):
		var p := b._points[i]
		var here := _swell(p.x, p.y, h)
		b._normals[i] = Vector3((here - _swell(p.x + .001, p.y, h)) * 1000.0, (here - _swell(p.x, p.y + .001, h)) * 1000.0, 1).normalized()
		b._points[i].z += here


# What hangs, stands and lies behind the till. All of it fills the same hand's width of shelf.
func _small(k: int, h: float) -> void:
	const NAMES := ["FILM", "TAPE", "ASPIRIN", "COMBS", "GLUE", "MINTS", "CELLS", "PENS", "SOAP", "GUM"]
	var tint: Color = PACKS[k]
	var dark := tint.darkened(.3)
	var name_at := Vector3(0, h * .6, .0006)
	match k:
		0, 8:
			# Two little boxes: film with its can beside it, soap with a second bar on top.
			var film := k == 0
			_b.edge = .003
			_b.box(Vector3(-.018 if film else 0.0, h * (.5 if film else .245), -.05), Vector3(.088 if film else .124, h * (1.0 if film else .49), .1), tint)
			if film:
				_b.edge = 0.0
				_b.turn(Vector3(.045, 0, -.02), Vector3.UP, [INK, Vector2(.0165, 0), Vector2(.0165, .046), EGG, Vector2(.0182, .0465),
						Vector2(.0182, .056), Vector2(.0165, .058), Vector2(0, .058)], 14)
				name_at = Vector3(-.018, h * .72, .0006)
				_seal(-.018, h * .33, .0004, .03, RED)
				_seal(-.018, h * .33, .0008, .012, CREAM)
				Till.ink(_b, Transform2D(0, Vector2(-.018, h * .72)) * Solids.plate(Vector2(.078, h * .3), .006), .0003, CREAM)
			else:
				_b.box(Vector3(.004, h * .745, -.052), Vector3(.12, h * .49, .096), tint)
				_b.edge = 0.0
				name_at = Vector3(.004, h * .745, -.0034)
				for i in 2:
					var y := h * (.245 + i * .5)
					Till.ink(_b, Transform2D(0, Vector2(.004 * i, y)) * Solids.plate(Vector2(.108, h * .36), .012), .0003 - .004 * i, CREAM)
				for i in 4:
					_seal([-.034, -.008, .016, .036][i], h * [.235, .25, .225, .26][i], .0006 + .0002 * i, [.01, .015, .009, .006][i], PINK.lightened([0.0, .35, .1, 0.0][i]))
		1:
			# A roll of tape stands in an open box.
			_b.edge = .003
			_b.box(Vector3(0, h * .3, -.05), Vector3(.124, h * .6, .1), tint)
			_b.edge = 0.0
			for i in 2:
				var r := h * .4
				_b.turn(Vector3(0, h * .6, -.034 - i * .04), Vector3.BACK, [EGG, Vector2(r, -.013), Vector2(r, .013), EGG.darkened(.14),
						Vector2(r * .72, .013), CREAM, Vector2(r * .62, .0145), Vector2(r * .52, .0125), INK, Vector2(r * .5, -.01), Vector2(0, -.01)], 24)
			name_at.y = h * .31
			Till.ink(_b, Transform2D(0, Vector2(0, h * .31)) * Solids.plate(Vector2(.108, h * .4), .006), .0003, CREAM)
		2:
			# Tablets.
			_b.turn(Vector3(0, 0, -.052), Vector3.UP, [tint, Vector2(.048, 0), Vector2(.052, .005), CREAM, Vector2(.052, h * .1), Vector2(.052, h * .68),
					tint, Vector2(.05, h * .73), Vector2(.036, h * .79), CREAM, Vector2(.041, h * .795), Vector2(.041, h * .97), Vector2(.038, h), Vector2(0, h)], 20)
			var first := _b._points.size()
			Till.ink(_b, PackedVector2Array([Vector2(-.05, h * .12), Vector2(.05, h * .12), Vector2(.05, h * .2), Vector2(-.05, h * .2)]), .0004, dark, .011)
			Till.curl(_b, first, .052, Vector3(0, 0, -.052))
			_labels.lettering(NAMES[k], Vector3(0, h * .45, .0007), .088, .026, INK)
			Till.curl(_labels, 0, .052, Vector3(0, 0, -.052))
			return
		3, 6:
			# A card on a hook, with the comb or the batteries under the name.
			_b.edge = .0015
			for i in 3:
				_b.box(Vector3(0, h * .5, -.012 - i * .032), Vector3(.12, h, .003), tint.darkened(.12 * i))
			_b.edge = 0.0
			name_at = Vector3(0, h * .74, -.0098)
			Till.ink(_b, Transform2D(0, Vector2(0, h * .74)) * Solids.plate(Vector2(.108, h * .27), .006), -.0101, CREAM)
			Till.ink(_b, Transform2D(0, Vector2(0, h * .94)) * Solids.plate(Vector2(.03, .007), .0034), -.0101, INK)
			if k == 3:
				Till.slab(_b, Vector3(0, h * .46, -.0104), Vector3(.1, h * .1, .005), .003, .001, SUN)
				for i in 14:
					var x := (i - 6.5) * .0069
					_b.face(Vector3(x - .0022, h * .12, -.0075), Vector3(x + .0022, h * .12, -.0075), Vector3(x + .0022, h * .42, -.0062), SUN, Vector3(x - .0022, h * .42, -.0062))
			else:
				for side: int in [-1, 1]:
					_b.turn(Vector3(side * .022, h * .08, -.0015), Vector3.UP, [STEEL, Vector2(.012, 0), INK, Vector2(.0125, .001), Vector2(.0125, h * .36),
							SUN, Vector2(.0125, h * .44), STEEL, Vector2(.012, h * .445), Vector2(.0045, h * .45), Vector2(.0045, h * .48), Vector2(0, h * .48)], 12)
		4:
			# Glue: a flat bottle with a pointed nozzle.
			_b.made = {tint: "plastic", ORANGE: "plastic", CREAM: "paper"}
			_b.sweep(PackedVector3Array([Vector3(0, 0, -.05), Vector3(0, h, -.05)]), [tint, Vector2(.94, 0), Vector2(1, .005), Vector2(1, h * .56),
					Vector2(.9, h * .64), Vector2(.55, h * .7), Vector2(.4, h * .71), ORANGE, Vector2(.42, h * .715), Vector2(.4, h * .78),
					Vector2(.17, h * .85), Vector2(.13, h * .98), Vector2(0, h)], 20, Vector2(.054, .046), Vector3.RIGHT)
			var first := _b._points.size()
			Till.ink(_b, Transform2D(0, Vector2(0, h * .34)) * Solids.plate(Vector2(.066, h * .36), .008), .0006, CREAM, .011)
			Till.curl(_b, first, .063, Vector3(0, 0, -.067))
			_labels.lettering(NAMES[k], Vector3(0, h * .34, .001), .054, .026, INK)
			Till.curl(_labels, 0, .063, Vector3(0, 0, -.067))
			return
		5:
			# Three round tins of mints.
			_b.made = {tint: "painted_metal", CREAM: "paper", STEEL: "steel"}
			for i in 3:
				_b.turn(Vector3([-.004, .005, 0][i], h * i / 3.0, -.056), Vector3.UP, [STEEL, Vector2(.052, 0), Vector2(.055, .003), CREAM if i == 1 else tint, Vector2(.055, h * .19),
						tint, Vector2(.0572, h * .2), Vector2(.0572, h * .3), Vector2(.054, h * .33), Vector2(.036, h * .33), CREAM, Vector2(0, h * .335)], 20)
			_labels.lettering(NAMES[k], Vector3(.005, h * .432, .0006), .07, h * .15, INK)
			Till.curl(_labels, 0, .055, Vector3(.005, 0, -.056))
			return
		7, 9:
			# An open box with a low front: pens, or packets of gum.
			var low := h * .56
			_b.edge = .0025
			_b.box(Vector3(0, low * .5, -.003), Vector3(.124, low, .006), tint)
			_b.box(Vector3(0, h * .42, -.097), Vector3(.124, h * .84, .006), dark)
			for side: int in [-1, 1]:
				_b.box(Vector3(side * .0595, low * .5, -.05), Vector3(.005, low, .09), tint)
			_b.edge = 0.0
			_b.box(Vector3(0, low * .78, -.05), Vector3(.114, .002, .088), INK)
			for i in (6 if k == 7 else 4):
				if k == 7:
					var foot := Vector3(-.045 + i * .018, low * .7, -.03 - .018 * (i * 2 % 3))
					var tip := foot + Vector3(.006 * sin(i * 2.1), h * (.46 - .05 * (i % 3)), -.006)
					_b.strut(foot, foot.lerp(tip, .55), .0042, FOIL, 8)
					_b.rod(foot.lerp(tip, .55), tip, .0052, [RED, BLUE, INK][i % 3], 8)
				else:
					_b.edge = .0015
					_b.box(Vector3(0, low * .78 + h * .15 + .004 * i, -.02 - .02 * i), Vector3(.106 - .003 * i, h * .3, .012), [PINK, CREAM, LEAF, PINK][i])
					_b.edge = 0.0
					_b.panel(0, low + h * .055 + .004 * i, -.0137 - .02 * i, .1, .004, RED)
			name_at.y = low * .52
			Till.ink(_b, Transform2D(0, Vector2(0, low * .52)) * Solids.plate(Vector2(.108, low * .66), .006), .0003, CREAM)
	_labels.lettering(NAMES[k], name_at, .088 if k != 0 else .066, .026, INK)


# Chocolate bars stand one behind the other in the tray they came in.
func _candy(tint: Color, h: float) -> void:
	var dark := tint.darkened(.35)
	var front := h * .62
	_b.edge = .0025
	_b.box(Vector3(0, front * .5, .036), Vector3(.094, front, .005), tint)
	_b.box(Vector3(0, h * .46, -.036), Vector3(.094, h * .92, .005), dark)
	_b.edge = 0.0
	for side: int in [-1, 1]:
		var wall := [Vector3(side * .047, 0, .0375), Vector3(side * .047, 0, -.0375), Vector3(side * .047, h * .92, -.0375), Vector3(side * .047, front, .0375)]
		if side < 0:
			wall.reverse()
		_b.face(wall[0], wall[1], wall[2], tint, wall[3])
	_b.box(Vector3(0, front * .72, 0), Vector3(.088, .002, .07), INK)
	Till.ink(_b, Transform2D(0, Vector2(0, front * .5)) * Solids.plate(Vector2(.08, front * .62), .008), .0388, SUN)
	# What is in it: a chocolate bar, half out of its wrapper.
	var wrap: Color = {RED: SUN, PLUM: ORANGE, BLUE: RED, ORANGE: BLUE}[tint]
	var bar := Transform2D(.2, Vector2(front * .3, front * .3), 0, Vector2(0, front * .5))
	Till.ink(_b, bar * Solids.plate(Vector2(3.3, 1.3), .16, 2), .039, CHOC.darkened(.35))
	for i in 6:
		Till.ink(_b, bar * (Transform2D(0, Vector2(.06 + i / 2 * .54, .31 - i % 2 * .62)) * Solids.plate(Vector2(.46, .54), .1, 1)), .0393, CHOC)
	Till.ink(_b, bar * PackedVector2Array([Vector2(-1.72, -.74), Vector2(-.3, -.74), Vector2(-.02, -.42), Vector2(-.26, -.12), Vector2(.04, .2), Vector2(-.22, .46), Vector2(-.04, .74), Vector2(-1.72, .74)]),
			.0396, wrap if wrap != SUN else ORANGE)
	_b.made = MADE_BAGS
	for i in 4:
		var z := .0255 - .0168 * i
		var top := h * (.92 + .026 * i) - .0095
		var rings: Array[PackedVector3Array] = []
		for step: Vector2 in [Vector2(1, front * .72), Vector2(1, top - .005), Vector2(.12, top)]:
			var ring := PackedVector3Array()
			for p in Solids.plate(Vector2(.081, .0135), .0055, 2):
				ring.push_back(Vector3(p.x, step.y, z - p.y * step.x))
			rings.push_back(ring)
		_b.skin(rings, PackedColorArray([wrap, wrap, wrap]), Vector3.UP)
		_b.panel(0, top - .0125, z + .007, .07, .006, FOIL if wrap != SUN else RED)
		for n in 12:
			var a := Vector3(-.0405 + n * .00675, top - .001, z + (.0009 if n % 2 else -.0009))
			var b := Vector3(a.x + .00675, a.y, z * 2 - a.z)
			var tall := Vector3(0, .0105, 0)
			_b.face(a, b, b + tall, wrap.lightened(.16 if n % 2 else .04), a + tall)


# One colour of a small print. The shape comes in units of the picture, which is about two wide and two high.
func _stamp(shape: PackedVector2Array, tint: Color) -> void:
	_ply += .0003
	Till.ink(_b, _press * shape, _ply, tint, _strip)


func _spot(x: float, y: float, w: float, h: float, tint: Color, tilt := 0.0) -> void:
	_stamp(Till.oval(x, y, w, h, tilt, 12 if w + h > .3 else 8), tint)


# A leaf, a grain, a pod: pointed at both ends.
func _lens(x: float, y: float, w: float, h: float, tint: Color, tilt := 0.0) -> void:
	var shape := PackedVector2Array()
	for i in 12:
		var t := i / 6.0
		shape.push_back(Vector2(x, y) + Vector2(w * (1.0 - 2.0 * t if t < 1 else 2.0 * t - 3.0), h * sin(PI * t)).rotated(tilt))
	_stamp(shape, tint)


func _ringed(x: float, y: float, outer: float, inner: float, tint: Color) -> void:
	var shape := Till.oval(x, y, outer, outer, 0, 16, .02, TAU - .02)
	var hole := Till.oval(x, y, inner, inner, 0, 16, .02, TAU - .02)
	hole.reverse()
	shape.append_array(hole)
	_stamp(shape, tint)


# What is inside, for people who do not stop to read.
func _picture(food: String, x: float, y: float, z: float, size: float, strip := 0.0) -> void:
	_press = Transform2D(0, Vector2(size, size), 0, Vector2(x, y))
	_ply = z
	_strip = strip
	match food:
		"FLAKES", "SOUP":
			var soup := food == "SOUP"
			_spot(0, -.62, .3, .09, RED.darkened(.3) if soup else BLUE.darkened(.3))
			_stamp(Till.oval(0, .04, .8, .7, 0, 14, PI, TAU), RED if soup else BLUE)
			_stamp(PackedVector2Array([Vector2(-.74, -.2), Vector2(.74, -.2), Vector2(.66, -.36), Vector2(-.66, -.36)]), CREAM)
			_spot(0, .04, .8, .2, FOIL)
			_spot(0, .04, .69, .14, ORANGE if soup else CREAM)
			for i in 5:
				if not soup:
					_spot(-.46 + i * .23, .1 + .1 * (i % 2), .17, .1, ORANGE, i * 1.3)
			if soup:
				for i in 3:
					var way := PackedVector2Array()
					for n in 14:
						var up := (n if n < 7 else 13 - n) / 6.0
						way.push_back(Vector2((i - 1) * .34 + .07 * sin(up * 6.0) + (.05 if n < 7 else -.05) * (1.1 - up), .3 + up * .6))
					_stamp(way, EGG.darkened(.12))
		"CHIPS":
			for i in 3:
				var tilt: float = [.45, -.5, .1][i]
				var chip := Vector2([-.38, .4, .02][i], [-.3, -.22, .34][i])
				_spot(chip.x, chip.y, .52, .37, ORANGE, tilt)
				_spot(chip.x, chip.y, .45, .3, SUN.lightened(.3), tilt)
				for n in 3:
					var at := chip + Vector2(0, (n - 1) * .14).rotated(tilt)
					_spot(at.x, at.y, .3 - .08 * absi(n - 1), .02, ORANGE, tilt)
		"CORN":
			_spot(0, .1, .37, .82, ORANGE)
			_spot(0, .1, .32, .77, SUN)
			for i in 3:
				_spot((i - 1) * .15, .12, .012, .66 - .12 * absi(i - 1), ORANGE)
			for i in 6:
				_spot(0, -.32 + i * .19, .27 - .012 * i, .014, ORANGE)
			_lens(-.3, -.42, .55, .17, LEAF, 2.1)
			_lens(.3, -.42, .55, .17, LEAF, 1.04)
			_lens(0, -.6, .42, .15, LEAF.darkened(.2), PI * .5)
		"OATS":
			_spot(0, -.25, .03, .62, EGG)
			for i in 3:
				for side: int in [-1, 1]:
					_lens(side * .2, -.12 + i * .26, .24, .1, SUN if i % 2 else EGG, PI * .5 - side * .62)
			_lens(0, .7, .25, .1, SUN, PI * .5)
		"FUDGE":
			for i in 3:
				var at := Vector2([-.37, .37, 0][i], [-.28, -.28, .3][i])
				var l := at + Vector2(-.37, .2)
				var r := at + Vector2(.37, .2)
				var foot := Vector2(0, .42)
				_stamp(PackedVector2Array([l, l - foot, at - foot, at]), ORANGE.darkened(.6))
				_stamp(PackedVector2Array([at, at - foot, r - foot, r]), ORANGE.darkened(.72))
				_stamp(PackedVector2Array([at, r, at + Vector2(0, .4), l]), ORANGE.darkened(.42))
		"SALTS":
			_stamp(PackedVector2Array([Vector2(-.42, -.72), Vector2(.42, -.72), Vector2(.3, .3), Vector2(-.3, .3)]), FOIL)
			_stamp(PackedVector2Array([Vector2(-.39, -.46), Vector2(.39, -.46), Vector2(.35, -.1), Vector2(-.35, -.1)]), RED)
			_stamp(Till.oval(0, .28, .35, .44, 0, 10, 0, PI), EGG.darkened(.25))
			for i in 3:
				_spot((i - 1) * .15, .47 + .08 * (1 - absi(i - 1)), .04, .04, INK)
		"MINT":
			for i in 3:
				var tilt: float = [2.5, .62, 1.57][i]
				var out := Vector2.from_angle(tilt) * .38 + Vector2(0, -.1)
				_lens(out.x, out.y, .5, .25, LEAF.darkened(.12 * i), tilt)
				_spot(out.x, out.y, .4, .02, CREAM, tilt)
			_spot(0, -.32, .32, .32, FOIL)
			for i in 3:
				_stamp(PackedVector2Array([Vector2(0, -.32), Vector2(0, -.32) + Vector2.from_angle(i * 2.09) * .31,
						Vector2(0, -.32) + Vector2.from_angle(i * 2.09 + .7) * .31]), RED)
		"POPS":
			for i in 2:
				var at := Vector2(-.27 + i * .55, .3 - i * .22)
				_spot(at.x * .72, at.y - .62, .035, .52, FOIL, -.15 + i * .3)
				_spot(at.x, at.y, .37, .37, PLUM if i else RED)
				_ringed(at.x, at.y, .28, .19, PINK if i else CREAM)
				_spot(at.x, at.y, .09, .09, PINK if i else CREAM)
		"BEANS":
			for i in 3:
				var bean := PackedVector2Array()
				for p in Till.oval(0, 0, .42, .25, 0, 14):
					bean.push_back((p + Vector2(0, p.x * p.x * .8)).rotated([.3, -.4, 2.9][i]) + Vector2([-.4, .42, .02][i], [-.2, -.26, .3][i]))
				_stamp(bean, RED.darkened(.12 * i))
				_spot([-.5, .3, .1][i], [-.05, -.08, .4][i], .1, .035, PINK, [.5, -.2, -.1][i])
		"PEAS":
			_lens(0, 0, .95, .42, LEAF.darkened(.25), .3)
			for i in 4:
				_spot(-.45 + i * .3, -.14 + i * .093, .19, .19, LEAF.lightened(.3))
			_lens(.04, -.16, .9, .17, LEAF, .3)
		"PUFFS":
			for i in 3:
				var at := Vector2([-.45, .45, 0][i], [-.22, -.18, .3][i])
				for n in 4:
					_spot(at.x + .17 * cos(n * 1.57 + i), at.y + .15 * sin(n * 1.57 + i), .24, .23, CREAM.darkened(.05 * (i % 2)))
		"RINGS":
			for i in 3:
				var at := Vector2([-.42, .42, 0][i], [-.22, -.18, .3][i])
				_ringed(at.x, at.y, .43, .22, ORANGE.darkened(.12 * (i % 2)))
				_ringed(at.x - .01, at.y + .03, .37, .31, SUN)
		"NUTS":
			for i in 2:
				var tilt: float = [.6, -.75][i]
				for n in 2:
					var at := Vector2(-.12 + i * .3, .22 - i * .42) + Vector2.from_angle(tilt) * (.27 if n else -.27)
					_spot(at.x, at.y, .34, .27, ORANGE, tilt)
				for n in 2:
					var at := Vector2(-.12 + i * .3, .22 - i * .42) + Vector2.from_angle(tilt) * (.27 if n else -.27)
					_spot(at.x, at.y, .29, .22, EGG, tilt)
					_spot(at.x, at.y, .16, .02, ORANGE, tilt)
