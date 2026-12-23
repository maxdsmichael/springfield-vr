extends RefCounted
## A lane of the supermarket: the counter with its belt, the scanner, the till, the lantern with the lane's number, the
## customer's display and the rack of magazines.
##
## All of it is drawn in the lane's own frame, as town/opening/cues.gd has it: x runs with the belt, z towards the
## customer, y counts from the shop's floor. The film looks at it from half a metre.

const Solids := preload("res://town/exteriors/solids.gd")
const Till := preload("res://town/grocer/register.gd")
const Goods := preload("res://town/opening/goods.gd")

const INK := Goods.INK
const CREAM := Goods.CREAM
const BRICK := Goods.BRICK
const RED := Goods.RED
const GOLD := Goods.GOLD
const BLUE := Goods.BLUE
const TEAL := Goods.TEAL
const INDIGO := Goods.INDIGO
const WALNUT := Goods.WALNUT
const RIM := Goods.RIM
const STEEL := Goods.STEEL
const BLACK := Color("101423")
const SHADE := Color("182959")
const LID := Color("806573")
const PANE := Color("431f38")
const CASE := Color("694266")
const GLOW := Color("bcffff")
const BEAM := Color("ff3342")
# Pure black shows no shape, so rubber is a little lighter than the shadows on it.
const RUBBER := Color("2b2e3b")

# What each colour is painted on (docs/materials.md).
const MADE_COUNTER := {RED: "laminate", TEAL: "laminate", BLACK: "rubber", RUBBER: "rubber", INK: "painted_metal", BRICK: "plastic",
		RIM: "steel", STEEL: "steel", LID: "painted_metal", PANE: "glass"}
const MADE_TILL := {SHADE: "dull_plastic", INDIGO: "dull_plastic", BLUE: "dull_plastic", INK: "dull_plastic", TEAL: "glass",
		RED: "plastic", GOLD: "plastic", STEEL: "plastic", RIM: "plastic", CREAM: "paper", WALNUT: "paper"}
# The number and the display stand on poles. The lantern itself stays plain.
const MADE_POLES := {INK: "painted_metal", BRICK: "painted_metal", STEEL: "steel", CASE: "dull_plastic", SHADE: "glass"}
const MADE_RACK := {BRICK: "painted_metal", RED: "painted_metal", SHADE: "painted_metal", RIM: "steel", STEEL: "steel"}
const MADE_METAL := {STEEL: "steel", RIM: "steel", INK: "dull_plastic"}

var goods: Goods             # draws what is for sale, and holds the batch for all that is only seen from nearby
var b := Solids.new()        # a finished lane


# Both lanes are the same but for the number, the total and the magazines.
func lane(number: int, shell: Solids, lights: Node) -> void:
	if b._points.is_empty():
		_counter()
		_belt()
		_scanner()
		_grille()
		_till()
		_poles()
		_rack()
	b.stamp(goods.b)
	_readings(number, shell, lights)
	_core(shell, number)
	for i in 4:
		var x := -2.022 + i * .33
		var index := i + 4 * number
		goods.magazine(index, [Goods.MINT, GOLD, CREAM, Goods.PINK][(i + number) % 4], Goods.STOCK[(index + 1) % 7] if index != 1 else INDIGO,
				BRICK if i % 2 else INK, Transform3D(Basis(Vector3.RIGHT, -.09), Vector3(x, 1.15, -.216)))
		goods.postcards(Goods.STOCK[(index + 4) % 7], Transform3D(Basis.IDENTITY, Vector3(x, 1.945, -.362)))
	for i in 2:
		goods.paper_bag(i == 1, Transform3D(Basis.IDENTITY, Vector3(1.745 + i * .291, .9385, -.214 + i * .139)))
	if number == 0:
		goods.shopping(Transform3D(Basis.IDENTITY, Vector3(0, .938, 0)))


# A plain lane just inside the fine one. It throws the shadows, and it is what one sees from across the street.
func _core(shell: Solids, number: int) -> void:
	shell.made = MADE_COUNTER
	shell.box(Vector3(0, .094, 0), Vector3(4.33, .17, 1.05), INK)
	shell.box(Vector3(0, .47, 0), Vector3(4.44, .57, 1.09), RED)
	shell.box(Vector3(0, .824, 0), Vector3(4.51, .118, 1.15), RUBBER)
	shell.box(Vector3(0, .9, 0), Vector3(4.51, .026, 1.15), RIM)
	shell.made = MADE_TILL
	shell.box(Vector3(-.235, 1.055, -.3), Vector3(.75, .235, .49), SHADE)
	shell.box(Vector3(-.262, 1.36, -.296), Vector3(.41, .38, .43), INDIGO)
	shell.made = MADE_POLES
	shell.box(Vector3(-.23, 1.78, -.39), Vector3(.06, .44, .06), INK)
	shell.box(Vector3(-.23, 2.188, -.39), Vector3(.30, .32, .30), CREAM)
	shell.box(Vector3(1.27, 1.2, -.05), Vector3(.032, .52, .032), STEEL)
	shell.box(Vector3(1.27, 1.531, -.05), Vector3(.27, .13, .08), CASE)
	shell.made = MADE_RACK
	shell.box(Vector3(-1.53, 1.477, -.49), Vector3(1.38, 1.06, .1), BRICK)
	shell.box(Vector3(-1.53, 2.014, -.358), Vector3(1.38, .018, .36), RED)
	shell.made = {}
	for i in 2:
		shell.box(Vector3(1.745 + i * .291, 1.065 - i * .026, -.214 + i * .139), Vector3(.24, .25 - i * .053, .29), Goods.CRUST)
	if number == 0:
		shell.box(Vector3(-.269, 1.063, .159), Vector3(.176, .238, .112), BLUE)
		shell.box(Vector3(-.192, .966, .334), Vector3(.28, .05, .09), CREAM)
		for at: Vector3 in [Vector3(-.081, 1.036, .193), Vector3(.272, 1.036, .238), Vector3(.096, 1.03, .239)]:
			shell.box(at, Vector3(.092, .18, .092), Goods.TIN)
		shell.box(Vector3(.096, 1.2, .239), Vector3(.034, .16, .034), Goods.GLASS)


# --- shapes that the whole store shares --------------------------------------------------------------

# An outline with its corners rounded off and moved in by `inset`. It always has the same number of points.
static func outline(corners: Array, radii: Variant, inset := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in corners.size():
		var at: Vector2 = corners[i]
		var way := (at - (corners[i - 1] as Vector2)).normalized()
		var on := ((corners[(i + 1) % corners.size()] as Vector2) - at).normalized()
		var r: float = radii[i] if radii is Array else radii
		var turned := way.angle_to(on)
		var left := Vector2(-way.y, way.x)
		var side := signf(turned)
		var small := maxf(r - inset * side, .0002)
		at += (left + Vector2(-on.y, on.x)) * inset / (1.0 + way.dot(on)) - way * small * tan(absf(turned) * .5)
		var steps := maxi(1, ceili(absf(turned) / (.55 if r < .01 else .4 if r < .03 else .27)))
		for j in steps + 1:
			out.append(at + left * small * side + (-left * small * side).rotated(turned * j / steps))
	return out


# A solid body with this outline and rolled edges, from `low` to `high` along z.
static func block(b: Solids, corners: Array, radii: Variant, low: float, high: float, soft: float, tint: Color) -> void:
	var steps := 1 if soft < .003 else 2 if soft < .008 else 3 if soft < .02 else 5
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for i in 2 * steps + 2:
		var a := PI * .5 * (i if i <= steps else 2 * steps + 1 - i) / steps
		var z := low + soft * (1.0 - cos(a)) if i <= steps else high - soft * (1.0 - cos(a))
		var ring := PackedVector3Array()
		for p in outline(corners, radii, soft * (1.0 - sin(a))):
			ring.append(Vector3(p.x, p.y, z))
		rings.append(ring)
	var middle := Vector3.ZERO
	for p: Vector2 in corners:
		middle += Vector3(p.x, p.y, 0) / corners.size()
	for z: float in [low, high]:
		var ring := PackedVector3Array()
		ring.resize(rings[0].size())
		ring.fill(middle + Vector3(0, 0, z))
		if z == low:
			rings.push_front(ring)
		else:
			rings.push_back(ring)
	tints.resize(rings.size())
	tints.fill(tint)
	b.skin(rings, tints)


static func rect(left: float, low: float, right: float, high: float) -> Array:
	return [Vector2(left, low), Vector2(right, low), Vector2(right, high), Vector2(left, high)]


# A block that stands between two corners. `corner` is how round it is seen from above, `soft` its rolled edges.
static func pad(b: Solids, low: Vector3, high: Vector3, corner: Variant, soft: float, tint: Color) -> void:
	var home := b.frame
	b.frame = home * Transform3D(Basis(Vector3.RIGHT, -PI * .5), Vector3.ZERO)
	block(b, rect(low.x, -high.z, high.x, -low.z), corner, low.y, high.y, soft, tint)
	b.frame = home


# A moulding round an opening: a door's frame, the edge of a screen. `width` is how far it reaches inwards.
static func surround(b: Solids, corners: Array, radii: Variant, width: float, low: float, high: float, soft: float, tint: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for cut: Vector2 in [Vector2(0, low), Vector2(0, high - soft), Vector2(soft * .3, high - soft * .3), Vector2(soft, high), Vector2(width - soft, high),
			Vector2(width - soft * .3, high - soft * .3), Vector2(width, high - soft), Vector2(width, low)]:
		var ring := PackedVector3Array()
		for p in outline(corners, radii, cut.x):
			ring.append(Vector3(p.x, p.y, cut.y))
		rings.append(ring)
		tints.append(tint)
	b.skin(rings, tints)


# A flat strip on something level, seen from above.
static func strip(b: Solids, x0: float, x1: float, z0: float, z1: float, y: float, tint: Color) -> void:
	b.face(Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), tint, Vector3(x0, y, z0))


# A screw with a slot. `at` is on the surface, `out` points away from it.
static func screw(b: Solids, at: Vector3, out: Vector3, r: float, tint: Color) -> void:
	b.turn(at, out, [tint, Vector2(r, 0), Vector2(r * .88, r * .28), Vector2(r * .5, r * .42), Vector2(0, r * .45)], 12)
	var home := b.frame
	var across := out.cross(Vector3(.31, .62, .72)).normalized()
	b.frame = home * Transform3D(Basis(across, out.cross(across), out), at + out * r * .46)
	b.panel(0, 0, 0, r * 1.25, r * .24, INK)
	b.frame = home


# --- the counter ------------------------------------------------------------------------------------

func _counter() -> void:
	b.made = MADE_COUNTER
	pad(b, Vector3(-2.18, .008, -.5425), Vector3(2.18, .19, .5425), .05, .004, INK)
	pad(b, Vector3(-2.24, .18, -.563), Vector3(2.24, .77, .563), .075, .006, RED)
	pad(b, Vector3(-2.28, .759, -.6), Vector3(2.28, .889, .6), .085, .022, RUBBER)
	pad(b, Vector3(-2.28, .886, -.6), Vector3(2.28, .9185, .6), .085, .010, RIM)
	pad(b, Vector3(-2.262, .9165, -.586), Vector3(2.262, .9355, -.306), [.07, .07, .012, .012], .005, TEAL)
	# The body is made of panels. A steel rail with a rubber lip keeps the trolleys off them.
	pad(b, Vector3(-2.249, .192, -.572), Vector3(2.249, .25, .572), .082, .006, STEEL)
	pad(b, Vector3(-2.2555, .206, -.5785), Vector3(2.2555, .236, .5785), .088, .007, RUBBER)
	for side: float in [-1.0, 1.0]:
		var home := b.frame
		b.frame = home * Transform3D(Basis(Vector3.UP, PI * .5 - side * PI * .5), Vector3(0, 0, side * .5632))
		for x: float in [-1.12, 0, 1.12]:
			b.panel(x, .5025, 0, .005, .50, RED.darkened(.62))
			b.panel(x + .0042, .5025, 0, .003, .50, RED.lightened(.22))
		for x: float in [-2.1, -1.17, -1.07, -.05, .05, 1.07, 1.17, 2.1]:
			screw(b, Vector3(x, .725, 0), Vector3.BACK, .0085, STEEL)
		b.frame = home
	b.edge = .008
	for z: float in [-.289, .54]:
		b.box(Vector3(0, .9295, z), Vector3(4.536, .023, .026), RIM)
		for i in 7:
			screw(b, Vector3(-2.18 + i * .7267, .941, z), Vector3.UP, .0058, STEEL)
	b.edge = 0.0


# The belt comes up between two steel combs and goes down again before the scanner. Behind that lies a mat for the bags.
func _belt() -> void:
	const TOP := .9378
	const LEFT := -2.213
	const RIGHT := .284
	b.edge = .005
	for x: float in [-2.247, .318, 1.126, 2.247]:
		b.box(Vector3(x, .93, .1255), Vector3(.045, .022, .802), RIM)
	b.edge = 0.0
	var rows: Array[PackedVector3Array] = []
	for end in 2:
		for i in 5:
			var a := PI * .125 * (i if end == 0 else 4 - i)
			var x := .015 * (1.0 - cos(a)) - .001
			rows.append(PackedVector3Array([Vector3(LEFT + x if end == 0 else RIGHT - x, TOP - .0155 + .0155 * sin(a), -.2745),
					Vector3(LEFT + x if end == 0 else RIGHT - x, TOP - .0155 + .0155 * sin(a), .5255)]))
	Till.sheet(b, rows, [RUBBER])
	strip(b, -2.2255, LEFT + .002, -.2745, .5255, .9189, BLACK)
	strip(b, RIGHT - .002, .2965, -.2745, .5255, .9189, BLACK)
	# Shallow ribs, and the steel lacing where the two ends of the belt meet.
	for i in 17:
		var x := -2.115 + i * .1465
		if i != 4:
			strip(b, x - .003, x + .003, -.262, .513, TOP + .0003, RUBBER.lightened(.1))
	var seam := -2.115 + 4 * .1465
	strip(b, seam - .0016, seam + .0016, -.2745, .5255, TOP + .0003, BLACK)
	for i in 28:
		var z := -.2595 + i * .02855
		strip(b, seam - .011, seam + .011, z - .0032, z + .0032, TOP + .0006, STEEL)
	pad(b, Vector3(1.1545, .9165, -.271), Vector3(2.2185, .9365, .522), .018, .004, RUBBER)
	for i in 17:
		var z := -.247 + i * .0465
		strip(b, 1.18, 2.193, z - .004, z + .004, .9368, RUBBER.lightened(.1))


func _scanner() -> void:
	b.made = MADE_COUNTER
	pad(b, Vector3(.3455, .9165, -.2735), Vector3(1.0985, .9475, .5245), .016, .005, INK)
	pad(b, Vector3(.370, .944, -.2485), Vector3(1.078, .9545, .4995), .03, .005, LID)
	for x: float in [.396, 1.052]:
		for z: float in [-.2225, .4735]:
			screw(b, Vector3(x, .9543, z), Vector3.UP, .0105, STEEL)
	var home := b.frame
	b.frame = home * Transform3D(Basis(Vector3.RIGHT, -PI * .5), Vector3(.724, .9542, .119))
	surround(b, rect(-.2735, -.2195, .2735, .2195), .034, .015, 0, .0035, .0018, INK)
	Till.ink(b, Solids.plate(Vector2(.520, .412), .022, 5), .0006, PANE)
	# Red light, not paint: a bright thread in a dull glow.
	b.made = {}
	for i in 3:
		var way := Vector2.from_angle((i - 1) * .55)
		for k in 2:
			var half := Vector2(.215, [.0075, .0021][k])
			Till.ink(b, Transform2D(way.angle(), Vector2.ZERO) * Solids.plate(half * 2.0, half.y * .99, 2), .0009 + .0003 * k + .0001 * i, [BEAM.darkened(.55), BEAM.lightened(.25)][k])
	b.made = MADE_COUNTER
	# The lamp behind the glass sits in a slot of its own.
	surround(b, rect(-.182, .240, .182, .274), .017, .005, 0, .003, .0015, INK)
	b.made = {}
	Till.ink(b, Transform2D(0, Vector2(0, .257)) * Solids.plate(Vector2(.356, .026), .0125, 3), .0005, BEAM.darkened(.5))
	for i in 9:
		Till.ink(b, Transform2D(0, Vector2((i - 4) * .0385, .257)) * Solids.plate(Vector2(.0315, .017), .006, 2), .0008, BEAM)
	b.frame = home


# A guard of round bars for the trolleys, on the front below the belt. Its top rail is a trolley's red handle.
func _grille() -> void:
	const Z := .581
	b.made = MADE_COUNTER
	var loop := Solids.bend([Vector3(-1.2, .262, Z), Vector3(-.262, .262, Z), Vector3(-.262, .72, Z), Vector3(-2.149, .72, Z), Vector3(-2.149, .262, Z), Vector3(-1.2, .262, Z)], .04, .3)
	b.sweep(loop, [STEEL, Vector2(.0095, 0), Vector2(.0095, Solids.length(loop))], 12)
	b.strut(Vector3(-2.149, .488, Z), Vector3(-.262, .488, Z), .0062, STEEL, 10)
	for i in 13:
		var x := -2.05 + i * .145
		b.strut(Vector3(x, .262, Z - .003), Vector3(x - .052, .72, Z - .003), .0052, STEEL, 8)
	for x: float in [-2.149, -.262]:
		for y: float in [.33, .65]:
			b.turn(Vector3(x, y, .5625), Vector3.BACK, [STEEL, Vector2(.0175, 0), Vector2(.0175, .003), Vector2(.0135, .0055), Vector2(.007, .006), Vector2(.007, .018)], 14)
	var rail := PackedVector3Array([Vector3(-1.8155, .726, .584), Vector3(-.5965, .726, .584)])
	var run := Solids.length(rail)
	b.sweep(rail, [INK, Vector2(0, 0), Vector2(.8, .001), Vector2(1.0, .006), Vector2(1.0, .035), BRICK, Vector2(.93, .036), Vector2(.93, run - .036), INK, Vector2(1.0, run - .035),
			Vector2(1.0, run - .006), Vector2(.8, run - .001), Vector2(0, run)], 16, Vector2(.0152, .0225), Vector3.BACK)


# --- the till ---------------------------------------------------------------------------------------

func _till() -> void:
	b.made = MADE_TILL
	pad(b, Vector3(-.635, .9355, -.57), Vector3(.165, 1.09, -.03), .035, .014, SHADE)
	pad(b, Vector3(-.596, 1.085, -.522), Vector3(.126, 1.103, -.066), .02, .002, INK)
	pad(b, Vector3(-.6105, 1.098, -.537), Vector3(.1405, 1.184, -.051), .035, .014, INDIGO)
	block(b, [Vector2(-.582, 1.17), Vector2(.121, 1.17), Vector2(-.053, 1.563), Vector2(-.492, 1.563)], [.02, .02, .045, .055], -.527, -.065, .016, INDIGO)
	pad(b, Vector3(-.455, 1.560, -.497), Vector3(-.092, 1.5685, -.095), .03, .004, BLUE)
	_keys()
	_clipboard()
	_printer()
	# The drawer opens under the keys, towards the clerk.
	var home := b.frame
	b.frame = home * Transform3D(Basis(Vector3.UP, PI * .5), Vector3(.1646, 1.013, -.3))
	Till.slab(b, Vector3.ZERO, Vector3(.462, .118, .002), .012, .0008, INK)
	Till.slab(b, Vector3(0, 0, .001), Vector3(.452, .108, .011), .009, .005, INDIGO.lightened(.06))
	b.turn(Vector3(0, .012, .0118), Vector3.BACK, [RIM, Vector2(.0155, 0), Vector2(.0155, .003), Vector2(.0135, .005), Vector2(.0105, .005), Vector2(.0095, .0035), Vector2(0, .0035)], 20)
	Till.ink(b, Transform2D(0, Vector2(0, .012)) * Solids.plate(Vector2(.0034, .013), .0016, 2), .0156, INK)
	b.pipe(Solids.bend([Vector3(-.085, -.028, .008), Vector3(-.085, -.028, .028), Vector3(.085, -.028, .028), Vector3(.085, -.028, .008)], .014, .4), .0062, .0062, RIM, 10)
	# The side towards the magazines and the back let the warm air out.
	var up := Vector3(.088, .393, 0).normalized()
	b.frame = home * Transform3D(Basis(Vector3.BACK, up, Vector3.BACK.cross(up)), Vector3(-.537, 1.3665, -.296))
	Till.slab(b, Vector3.ZERO, Vector3(.33, .2, .003), .016, .0015, SHADE)
	for i in 9:
		Till.ink(b, Transform2D(0, Vector2((i - 4) * .032, 0)) * Solids.plate(Vector2(.013, .15), .0064, 3), .0032, INK)
	b.frame = home * Transform3D(Basis(Vector3.UP, PI), Vector3(.24, 1.36, -.5268))
	Till.slab(b, Vector3.ZERO, Vector3(.37, .235, .0035), .02, .0018, SHADE)
	for i in 8:
		Till.ink(b, Transform2D(0, Vector2(-.13 + i * .021, .012)) * Solids.plate(Vector2(.0095, .15), .0047, 3), .0037, INK)
	Till.slab(b, Vector3(.106, .042, .003), Vector3(.106, .074, .0016), .006, .0006, RIM)
	for i in 4:
		b.panel(.1 - i % 2 * .008, .064 - i * .0145, .0048, .076 - .016 * (i % 2), .0042, INK)
	for x: float in [-.168, .168]:
		for y: float in [-.1, .1]:
			screw(b, Vector3(x, y, .0033), Vector3.BACK, .0062, STEEL)
	b.turn(Vector3(.105, -.062, .003), Vector3.BACK, [INK, Vector2(.0165, 0), Vector2(.0165, .006), Vector2(.012, .009), Vector2(.0085, .022)], 14)
	b.frame = home
	b.pipe(Solids.bend([Vector3(.135, 1.298, -.545), Vector3(.135, 1.298, -.588), Vector3(.135, .95, -.588)], .024, .3), .0068, .0068, INK, 10)
	b.turn(Vector3(.135, .9355, -.588), Vector3.UP, [INK, Vector2(.0155, 0), Vector2(.0155, .003), Vector2(.0095, .010), Vector2(.0068, .016)], 14)


# Forty-two caps on the slope that faces the clerk. The middle block has the numbers.
func _keys() -> void:
	var home := b.frame
	var foot := Vector3(.121, 1.17, -.065)
	var slope := (Vector3(-.053, 1.563, -.065) - foot).normalized()
	b.frame = home * Transform3D(Basis(Vector3.FORWARD, slope, Vector3.FORWARD.cross(slope)), foot)
	Till.slab(b, Vector3(.231, .2035, 0), Vector3(.426, .373, .0045), .02, .002, INK)
	for row in 6:
		for col in 7:
			var tint: Color = (RED if row == 0 else GOLD) if col == 6 else (STEEL if col < 3 else RIM)
			var x := .06 + .057 * col
			var y := .052 + row * .0535
			Till.slab(b, Vector3(x, y, .004), Vector3(.0475, .0445, .0125), .0075, .005, tint, .0016)
			if col in [3, 4, 5] and row < 4:
				b.lettering([["0", "00", "."], ["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"]][row][col - 3], Vector3(x, y, .0155), .021, .019, INK)
			elif row > 0 or col < 6:
				b.panel(x, y, .0154, [.02, .013, .017][(row * 2 + col) % 3], .0036, CREAM if col < 3 else INK)
			else:
				b.panel(x, y, .0154, .021, .0062, CREAM)
	# The clerk's own window on the total.
	Till.slab(b, Vector3(.231, .368, .004), Vector3(.408, .036, .003), .009, .0014, SHADE)
	Till.ink(b, Transform2D(0, Vector2(.231, .368)) * Solids.plate(Vector2(.394, .024), .005, 3), .0072, TEAL)
	b.frame = home


# The notice hangs from a spring clip, two more sheets behind it.
func _clipboard() -> void:
	Till.slab(b, Vector3(-.4, 1.327, -.066), Vector3(.252, .306, .013), .018, .004, INDIGO.lightened(.12))
	var home := b.frame
	for i in 2:
		b.frame = home * Transform3D(Basis(Vector3.BACK, [.022, -.014][i]), Vector3(-.405, 1.427, -.0528 + i * .0012))
		Till.slab(b, Vector3(0, -.132, 0), Vector3(.187, .264, .001), .002, .0003, CREAM.darkened(.1 - i * .06))
	b.frame = home * Transform3D(Basis.IDENTITY, Vector3(-.405, 1.295, -.0496))
	var rows: Array[PackedVector3Array] = []
	for i in 7:
		# One corner has been turned up by many hands.
		var y := -.132 + [0, .012, .026, .042, .06, .16, .264][i] as float
		var row := PackedVector3Array()
		for x: float in [-.0935, 0, .05, .066, .08, .0935]:
			var curl := maxf(0, (x - .036) * .75 + (-.085 - y))
			row.append(Vector3(x - curl * .12, y + curl * .12, .001 + 5.0 * curl * curl))
		rows.append(row)
	Till.sheet(b, rows, [CREAM])
	b.lettering("CHECKS", Vector3(0, .083, .0014), .157, .029, INK)
	for i in 4:
		var wide := .136 - (i % 3) * .024
		Till.ink(b, Transform2D(0, Vector2(-.007 - (.136 - wide) * .5, .044 - i * .039)) * Solids.plate(Vector2(wide, .0082), .004, 2), .0014, WALNUT)
	b.frame = home
	b.made = MADE_METAL
	Till.slab(b, Vector3(-.405, 1.437, -.0535), Vector3(.118, .034, .0085), .006, .003, STEEL)
	b.turn(Vector3(-.458, 1.4535, -.0435), Vector3.RIGHT, [STEEL, Vector2(0, 0), Vector2(.006, .0005), Vector2(.0072, .003), Vector2(.0072, .103), Vector2(.006, .1055), Vector2(0, .106)], 14)
	Till.slab(b, Vector3(-.405, 1.4685, -.048), Vector3(.058, .036, .0065), .012, .0028, STEEL.lightened(.2))
	Till.ink(b, Till.oval(-.405, 1.474, .0068, .0068, 0, 16), -.0413, INK)
	b.made = MADE_TILL


# It has just printed a receipt, which hangs out of the slot.
func _printer() -> void:
	Till.slab(b, Vector3(-.2, 1.236, -.066), Vector3(.148, .094, .043), .016, .011, RIM)
	Till.slab(b, Vector3(-.2, 1.252, -.0234), Vector3(.12, .016, .0022), .006, .001, INK)
	b.panel(-.2, 1.2435, -.0208, .114, .0022, STEEL)
	Till.slab(b, Vector3(-.2, 1.2855, -.045), Vector3(.12, .01, .013), .004, .003, STEEL)
	for i in 2:
		b.turn(Vector3(-.142 + i * .014, 1.2105, -.0232), Vector3.BACK, [[Goods.GREEN, GOLD][i], Vector2(.0036, 0), Vector2(.003, .0016), Vector2(0, .0022)], 10)
	var front: Array[PackedVector3Array] = []
	var behind: Array[PackedVector3Array] = []
	for p: Vector2 in [Vector2(1.139, .0125), Vector2(1.146, .0065), Vector2(1.158, .0035), Vector2(1.18, .004), Vector2(1.205, .0068), Vector2(1.225, .0105), Vector2(1.24, .0125), Vector2(1.249, .0095), Vector2(1.2525, .001)]:
		front.append(PackedVector3Array([Vector3(-.246, p.x, p.y - .022), Vector3(-.166, p.x, p.y - .022)]))
		behind.append(PackedVector3Array([Vector3(-.166, p.x, p.y - .0222), Vector3(-.246, p.x, p.y - .0222)]))
	Till.sheet(b, front, [CREAM])
	Till.sheet(b, behind, [CREAM])
	for i in 4:
		var y := 1.2015 - i * .0105
		var wide := .034 + .012 * (i % 3)
		b.panel(-.2395 + wide * .5, y, -.022 + .0066 - .00008 * i * 6.0, wide, .0026, INK)


# --- what stands on poles ---------------------------------------------------------------------------

func _poles() -> void:
	b.made = MADE_POLES
	var foot := Vector3(-.23, 0, -.39)
	b.turn(foot, Vector3.UP, [INK, Vector2(.078, 1.566), Vector2(.078, 1.573), Vector2(.070, 1.580), Vector2(.053, 1.584), Vector2(.0465, 1.593), Vector2(.0465, 1.978), Vector2(.053, 1.986),
			Vector2(.092, 1.992), Vector2(.098, 2.006)], 24)
	for y: float in [1.606, 1.962]:
		b.hoop(foot + Vector3.UP * y, Vector3.UP, .0465, .0045, STEEL, 24, 8)
	var low := Vector3(-.395, 2.02, -.555)
	pad(b, low, low + Vector3(.33, .335, .33), .046, .006, CREAM)
	pad(b, Vector3(-.404, 2.3425, -.564), Vector3(-.056, 2.3695, -.216), .055, .011, BRICK)
	pad(b, Vector3(-.355, 2.367, -.515), Vector3(-.105, 2.3795, -.265), .045, .007, BRICK)
	pad(b, Vector3(-.4, 2.004, -.56), Vector3(-.06, 2.0275, -.22), .052, .009, BRICK)
	b.turn(foot, Vector3.UP, [STEEL, Vector2(.021, 2.379), Vector2(.021, 2.384), Vector2(.013, 2.386), Vector2(.013, 2.392), Vector2(.018, 2.397), Vector2(.018, 2.407), Vector2(.012, 2.414), Vector2(0, 2.416)], 16)
	# The customer's display nods on a joint.
	foot = Vector3(1.27, 0, -.05)
	b.turn(foot, Vector3.UP, [STEEL, Vector2(.056, .936), Vector2(.056, .941), Vector2(.050, .946), Vector2(.031, .9495), Vector2(.0255, .958), Vector2(.0255, 1.408)], 20)
	b.turn(foot, Vector3.UP, [INK, Vector2(.0255, 1.396), Vector2(.0315, 1.4), Vector2(.0345, 1.41), Vector2(.0345, 1.434), Vector2(.0285, 1.446), Vector2(.0215, 1.452), Vector2(.0215, 1.47)], 20)
	for side: float in [-1.0, 1.0]:
		b.turn(foot + Vector3(side * .031, 1.422, 0), Vector3.RIGHT * side, [STEEL, Vector2(.0125, 0), Vector2(.0125, .006), Vector2(.0095, .009), Vector2(0, .0095)], 12)
	for i in 3:
		screw(b, foot + Vector3(.041, 0, 0).rotated(Vector3.UP, TAU * i / 3 + .5) + Vector3.UP * .9468, Vector3.UP, .0052, STEEL.lightened(.15))
	Till.board(b, foot + Vector3(0, 1.531, -.05), Vector3(.31, .166, .10), .034, .017, CASE)
	var home := b.frame
	b.frame = home * Transform3D(Basis.IDENTITY, foot + Vector3(0, 1.531, .0495))
	surround(b, rect(-.141, -.0695, .141, .0695), .02, .0125, 0, .0055, .0025, INK)
	Till.ink(b, Solids.plate(Vector2(.259, .116), .009, 4), .0016, SHADE)
	Till.ink(b, PackedVector2Array([Vector2(-.122, .03), Vector2(-.122, .051), Vector2(-.03, .051), Vector2(-.052, .03)]), .0018, SHADE.lightened(.09))
	b.frame = home * Transform3D(Basis(Vector3.UP, PI), foot + Vector3(0, 1.531, -.0496))
	for i in 7:
		Till.ink(b, Transform2D(0, Vector2((i - 3) * .021, .012)) * Solids.plate(Vector2(.0085, .062), .0042, 3), .0004, INK)
	for x: float in [-.118, .118]:
		screw(b, Vector3(x, .012, 0), Vector3.BACK, .0055, STEEL)
	b.turn(Vector3(0, -.05, 0), Vector3.BACK, [INK, Vector2(.0125, 0), Vector2(.0125, .005), Vector2(.0085, .008), Vector2(.0065, .016)], 14)
	b.frame = home
	b.pipe(Solids.bend([foot + Vector3(0, 1.481, -.06), foot + Vector3(0, 1.481, -.088), foot + Vector3(.003, 1.33, -.05), foot + Vector3(.003, 1.24, -.034)], .013, .4), .0052, .0052, INK, 10)
	for y: float in [1.255, 1.31]:
		b.hoop(foot + Vector3(0, y, -.002), Vector3.UP, .0315, .0026, INK, 18, 6)


# What the two lanes do not have in common.
func _readings(number: int, shell: Solids, lights: Node) -> void:
	var out := goods.b
	var home := out.frame
	out.made = MADE_POLES
	for i in 4:
		out.frame = home * Transform3D(Basis(Vector3.UP, i * PI / 2), Vector3(-.23, 2.19, -.39))
		out.lettering(str(4 + number), Vector3(0, 0, .1654), .265, .248, BRICK)
	out.made = {}
	out.frame = home
	var digits := "847.63" if number == 0 else "0.00"
	out.lettering(digits, Vector3(1.27, 1.531, .0018), .218, .073, GLOW)
	lights.luminous(shell.frame, digits, Vector3(1.27, 1.531, .0026), .218, .073, GLOW)
	var foot := Vector3(.121, 1.17, -.065)
	var slope := (Vector3(-.053, 1.563, -.065) - foot).normalized()
	out.frame = home * Transform3D(Basis(Vector3.FORWARD, slope, Vector3.FORWARD.cross(slope)), foot)
	out.lettering(digits, Vector3(.372, .368, .0076), .085, .0175, GLOW)
	out.frame = home


# --- the rack ---------------------------------------------------------------------------------------

# Sheet steel with a pocket of bent wire for each magazine, and a rail above for the postcards.
func _rack() -> void:
	b.made = MADE_RACK
	b.edge = .007
	b.box(Vector3(-1.53, 1.477, -.49), Vector3(1.4, 1.08, .121), BRICK)
	b.box(Vector3(-1.53, 2.014, -.358), Vector3(1.4, .03, .378), RED)
	b.box(Vector3(-1.53, 1.13, -.304), Vector3(1.334, .038, .251), SHADE)
	b.edge = 0.0
	var home := b.frame
	for side: float in [-1.0, 1.0]:
		b.frame = home * Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3(-1.53 + side * .683 - .017, 0, 0))
		block(b, rect(.187, .9415, .44, 2.004), [.05, .004, .004, .012], 0, .034, .006, RED)
	b.frame = home
	for y: float in [1.205, 1.373]:
		var wire := Solids.bend([Vector3(-2.193, y, -.30), Vector3(-2.193, y, -.187), Vector3(-.867, y, -.187), Vector3(-.867, y, -.30)], .022, .35)
		b.pipe(wire, .0068, .0068, RIM, 10)
	for i in 5:
		var x := -2.187 + i * .3285
		b.strut(Vector3(x, 1.148, -.1945), Vector3(x, 1.373, -.1945), .0048, STEEL, 8)
		b.strut(Vector3(x, 1.373, -.1945), Vector3(x, 1.373, -.431), .0048, STEEL, 8)
	# A lip stops the magazines from sliding out below.
	b.edge = .003
	b.box(Vector3(-1.53, 1.152, -.1845), Vector3(1.32, .016, .009), SHADE.lightened(.1))
	b.edge = 0.0
	b.strut(Vector3(-2.2, 1.945, -.362), Vector3(-.86, 1.945, -.362), .0065, STEEL, 12)
	for side: float in [-1.0, 1.0]:
		b.turn(Vector3(-1.53 + side * .666, 1.945, -.362), Vector3.LEFT * side, [STEEL, Vector2(.0165, 0), Vector2(.0165, .004), Vector2(.0125, .009), Vector2(.0065, .0095)], 14)
