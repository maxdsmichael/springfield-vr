extends RefCounted
## What lies in the shop windows: tyres, records, books, a washer, pizza, flowers and bagels.
##
## Every ware is drawn once, standing on the origin with its face to the street (+z), and copied into each window
## that sells it. The wares of a block are one mesh. They are indoors, so no rain or snow may touch them.

const Batch := preload("res://town/exteriors/batch.gd")
const Solids := preload("res://town/exteriors/solids.gd")
const Stock := preload("res://town/flora/stock.gd")
const Growth := preload("res://town/flora/growth.gd")

const INK := Color("#301d30")
const CREAM := Color("#ffedca")
const METAL := Color("#647286")
const GOLD := Color("#f4b347")
const TIMBER := Color("#8a6148")
const BRICK := Color("#ad5745")
const GREEN := Color("#4c923d")
const SOIL := Color("#56392e")
const CRUST := Color("#ffcd78")
const SEED := Color("#fff0c4")
const RED := Color("#c75757")
const SEA := Color("#4f8c94")
const CHROME := Color("#c9d3da")
const BINDING := ["ed9f84", "ffc975", "abd4bc", "df91af", "9ebae2", "dabe97", "c6a5d9", "ffdeb2"]

# Colours that belong to a trade come with the shop, so those tables are made where the ware is drawn.
const MADE_WOOD := {TIMBER: "oak"}
const MADE_LAMP := {CREAM: "glass", METAL: "steel"}
const MADE_TYRE := {INK: "rubber", CREAM: "rubber", METAL: "painted_metal", CHROME: "chrome"}
const MADE_CHOCK := {GOLD: "painted_wood"}
const MADE_RECORD := {INK: "glass", GOLD: "paper", CREAM: "paper"}      # glass is the one gloss without a ripple
const MADE_POT := {BRICK: "clay", SOIL: "soil", GREEN: "leaf"}
const MADE_BAGEL := {CRUST: "food", SEED: "food"}
const MADE_RAIL := {GOLD: "brass"}
const MADE_DOILY := {CREAM: "paper"}

const REACH := 75.0         # metres. The furnishings behind the wares go at about the same distance
const LEAN := .16           # how far a disc on an easel leans back
const GLASS := Color(.55, .79, .9, .12)    # as the panes of lights/windows.gd

var _shown := Batch.new()   # the wares of this block
var _drawn := {}            # name -> the finished ware
var _paint := StandardMaterial3D.new()


func _init() -> void:
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.roughness = 1
	# A hair off white. The seasons take a pure white paint for one that is out in the snow (landscape.gd, _twin).
	_paint.albedo_color = Color(.99, .99, .99)


func bake(windows: Node, block: String) -> void:
	_shown.bake(windows, "Wares " + block, _paint, REACH)
	_shown = Batch.new()


# Dress the window with its middle at (x, y). `frame` lies .45 m behind the wall. `rng` belongs to the building: ask
# it exactly as often as before, or the rest of the street looks different.
func lay(shop: int, frame: Transform3D, x: float, y: float, w: float, h: float, trim: Color, pane: Color,
		rng: RandomNumberGenerator, lights: Node3D) -> void:
	var deck := frame.translated_local(Vector3(x, y - h / 2 + .15, 0))
	var wide := w >= 1.9
	var side := .4 if wide else 0.0
	_shown.frame = deck
	_deck(w - .3)
	_lamp((w - .22) * .91, deck, lights)
	match shop:
		0:
			_bagels(w, trim, hash(frame * Vector3(x, y, 0)), deck, lights)
		1:
			for hand: float in ([-1.0, 1.0] if wide else [0.0]):
				var here := _spot(hand * .45, 0, .115, .30 if hand < 0.0 else -.20)
				_put("tyre", _tyre, here * _spot(0, .301, 0))
				_put("chock", _chock, here)
				_put("chock", _chock, here * _spot(0, 0, 0, PI))
			if wide:
				_put("tin", _tin.bind(trim), _spot(0, 0, .13, .12))
		2:
			var rack := -(w / 2 - .45 if wide else .26)
			_put("rack", _rack, _spot(rack + .255, 0, .165))
			for i in 4:
				_put("sleeve %d" % i, _sleeve.bind(i, trim, pane),
						Transform3D(Basis(Vector3.RIGHT, -.12), Vector3(rack + i * .17, .02, .118 + i * .03)))
			if wide:
				var here := _spot(w / 2 - .6, 0, .10, -.16)
				_put("easel", _easel, here)
				_put("record", _record.bind(trim), here * _leaning(.24))
		3:
			_shelf(.465, w - .5, trim.darkened(.2), "painted_wood")
			_books(int((w - .7) / .13), rng)
		4:
			_put("washer", _washer.bind(trim, pane), _spot(-side, 0, .2))
			_porthole(lights, deck * _spot(-side, .38, .218))
			if wide:
				for i in 3:
					_put("soap %d" % i, _soap.bind(i, trim, pane), _spot([.5, .512, .494][i], .18 * i, .12, [-.06, .09, -.14][i]))
		5:
			var here := _spot(-side, 0, .10, .12)
			_put("easel", _easel, here)
			_put("pizza", _pizza.bind(trim, pane), here * _leaning(.286))
			if wide:
				_put("boxes", _boxes.bind(trim), _spot(.5, 0, -.01, -.1))
		6:
			_shelf(.425, w - .6, TIMBER, "oak")
			var pots := 3 if w >= 1.7 else 2
			for tier in 2:
				for i in pots:
					var kind := (i + tier) % 3
					var here := _spot((i - (pots - 1) * .5) * (w - .9) / pots + .1 * tier, tier * .425, .125, .5 * sin(1.9 * i + 2.3 * tier))
					_put("pot", _pot, here)
					_put("flowers %d" % kind, _flowers.bind(kind, [pane, trim, GOLD][kind]), here * _spot(0, .124, 0))


func _put(ware: String, draw: Callable, at: Transform3D) -> void:
	if not _drawn.has(ware):
		_drawn[ware] = draw.call()
	(_drawn[ware] as Solids).stamp(_shown, at)


static func _spot(x: float, y: float, z: float, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))


# The middle of a disc this big, on the easel.
static func _leaning(r: float) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -LEAN), Vector3(0, .022 + r * cos(LEAN), .03 - r * sin(LEAN)))


# --- shapes -----------------------------------------------------------------------------------------

# As Solids.raise(), but here a layer is (metres the edge has moved in, height), and the edge moves in evenly
# whatever the shape. INF closes it. The outline runs counterclockwise.
func _raise(b: Solids, outline: PackedVector2Array, layers: Array, grain := Vector3.RIGHT) -> void:
	var n := outline.size()
	var reach := Rect2(outline[0], Vector2.ZERO)
	var area := 0.0
	var mean := Vector2.ZERO
	var inward := PackedVector2Array()
	for i in n:
		var p := outline[i]
		var before := outline[i - 1].direction_to(p).orthogonal() * -1.0
		var after := p.direction_to(outline[(i + 1) % n]).orthogonal() * -1.0
		inward.push_back((before + after) / maxf(1.0 + before.dot(after), .25))
		reach = reach.expand(p)
		area += outline[i - 1].cross(p) * .5
		mean += p / n
	# Most shapes close on a line up the long way. A triangle or a star closes on its middle.
	var middle := reach.get_center()
	var free := reach.size * .5 - Vector2.ONE * minf(reach.size.x, reach.size.y) * .5
	if area < reach.get_area() * .6:
		middle = mean
		free = Vector2.ZERO
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	for item: Variant in layers:
		if item is Color:
			tint = item
			continue
		var layer: Vector2 = item
		var ring := PackedVector3Array()
		for i in n:
			var q := outline[i] + inward[i] * layer.x if layer.x < INF else middle + (outline[i] - middle).clamp(-free, free)
			ring.push_back(Vector3(q.x, q.y, layer.y))
		rings.push_back(ring)
		tints.push_back(tint)
	b.skin(rings, tints, grain)


# A closed slab with soft edges, from one height to another.
func _slab(b: Solids, outline: PackedVector2Array, from: float, to: float, soft: float, tint: Color, grain := Vector3.RIGHT) -> void:
	_raise(b, outline, [tint, Vector2(INF, from), Vector2(soft, from), Vector2(0, from + soft), Vector2(0, to - soft),
			Vector2(soft, to), Vector2(INF, to)], grain)


# The same without a back, for what lies on something.
func _plaque(b: Solids, outline: PackedVector2Array, from: float, to: float, soft: float, tint: Color) -> void:
	_raise(b, outline, [tint, Vector2(0, from), Vector2(0, to - soft), Vector2(soft, to), Vector2(INF, to)])


# A flat shape, printed on.
func _print(b: Solids, outline: PackedVector2Array, z: float, tint: Color) -> void:
	_raise(b, outline, [tint, Vector2(0, z), Vector2(INF, z)])


static func _circle(at: Vector2, r: float, steps: int, from := 0.0, turn := TAU) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for i in steps + (0 if turn == TAU else 1):
		outline.push_back(at + Vector2.from_angle(from + turn * i / steps) * r)
	return outline


static func _star(at: Vector2, r: float, inner: float, points: int) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for i in points * 2:
		outline.push_back(at + Vector2.from_angle(PI * (.5 + float(i) / points)) * (inner if i % 2 else r))
	return outline


static func _plate(at: Vector2, size: Vector2, r: float, steps := 3) -> PackedVector2Array:
	return Transform2D(0, at) * Solids.plate(size, r, steps)


# A shape from its corners, rounded off.
static func _rounded(corners: PackedVector2Array, r: float) -> PackedVector2Array:
	var half := (corners[-1] + corners[0]) * .5
	var loop := [Vector3(half.x, half.y, 0)]
	for p in corners:
		loop.push_back(Vector3(p.x, p.y, 0))
	loop.push_back(loop[0])
	var outline := PackedVector2Array()
	for p in Solids.bend(loop, r, .5):
		outline.push_back(Vector2(p.x, p.y))
	outline.remove_at(outline.size() - 1)
	return outline


# The end of a board with a round nose to the street. Its x points to the back.
static func _nosed(deep: float, r: float) -> PackedVector2Array:
	var outline := PackedVector2Array([Vector2(deep * .5, -r), Vector2(deep * .5, r)])
	for i in 7:
		outline.push_back(Vector2(r - deep * .5, 0) + Vector2.from_angle(PI * (.5 + i / 6.0)) * r)
	return outline


# The frame in which _raise() draws from left to right: a board along the window.
static func _along(at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI * .5), at)


# The frame in which _raise() draws upwards. Its y points to the back.
static func _flat(at := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -PI * .5), at)


# A soft bar from one point to another. `wide` lies along `across`.
func _bar(b: Solids, from: Vector3, to: Vector3, wide: float, thick: float, tint: Color, across := Vector3.RIGHT) -> void:
	var up := (to - from).normalized()
	var side := (across - up * across.dot(up)).normalized()
	b.frame = Transform3D(Basis(side, up, side.cross(up)), (from + to) * .5)
	b.box(Vector3.ZERO, Vector3(wide, from.distance_to(to), thick), tint)
	b.frame = Transform3D.IDENTITY


# --- the furniture ----------------------------------------------------------------------------------

# The stage in the window: boards with a round nose, closed down to the floor. That floor falls away to the back.
func _deck(w: float) -> void:
	var b := Solids.new()
	b.made = MADE_WOOD
	b.edge = .003
	for i in 3:
		b.box(Vector3(0, -.011, -.260 + .16 * i), Vector3(w, .022, .157), TIMBER.lightened([.05, 0.0, .08][i]))
	b.frame = _along(Vector3(0, -.011, .22))
	_slab(b, _nosed(.157, .011), -w * .5, w * .5, .003, TIMBER.lightened(.03), Vector3.BACK)
	b.frame = Transform3D.IDENTITY
	var shadow := TIMBER.darkened(.25)
	b.box(Vector3(0, -.067, .276), Vector3(w - .03, .09, .016), shadow)
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(side * (w * .5 - .023), -.107, -.03), Vector3(.016, .17, .60), shadow)
		for i in 8:      # the plugs over the screws
			b.turn(Vector3(side * (w * .5 - .03), .0003, -.260 + .16 * (i >> 1) + (.045 if i % 2 else -.045)), Vector3.UP,
					[TIMBER.darkened(.4), Vector2(.006, 0), Vector2.ZERO], 8)
	b.stamp(_shown)


# The strip that lights the wares from below at night (lights/windows.gd draws the light): a tube in two holders.
func _lamp(w: float, deck: Transform3D, lights: Node3D) -> void:
	var b := Solids.new()
	b.made = MADE_LAMP
	b.edge = .002
	b.strut(Vector3(-w * .5, .045, .281), Vector3(w * .5, .045, .281), .009, CREAM.darkened(.12), 14)
	for side: float in [-1.0, 1.0]:
		b.turn(Vector3(side * (w * .5 - .012), .045, .281), Vector3.RIGHT * side, [METAL, Vector2(.0090, 0), Vector2(.0112, .001),
				Vector2(.0112, .020), Vector2(.0085, .0235), Vector2(0, .0235)], 14)
		b.box(Vector3(side * (w * .5 + .002), .018, .281), Vector3(.016, .036, .014), METAL)
		b.box(Vector3(side * (w * .5 + .002), .002, .276), Vector3(.022, .004, .034), METAL)
	b.stamp(_shown)
	# Its upper side glows too. The strip itself only faces the street.
	for turn: float in [.35, .85]:
		var p := Vector3(-w * .5 + .012, .045 + .0096 * sin(turn), .281 + .0096 * cos(turn))
		var q := Vector3(p.x, .045 + .0096 * sin(turn + .5), .281 + .0096 * cos(turn + .5))
		var run := Vector3.RIGHT * (w - .024)
		lights.highlight(deck, p, p + run, q + run, q, Color("ffdf9b"))


# A shelf on four turned legs. `y` is its top.
func _shelf(y: float, w: float, tint: Color, stuff: String) -> void:
	var b := Solids.new()
	b.made = {tint: stuff}
	b.edge = .003
	b.frame = _along(Vector3(0, y - .015, .115))
	_slab(b, _nosed(.20, .015), -w * .5, w * .5, .003, tint, Vector3.BACK)
	b.frame = Transform3D.IDENTITY
	for z: float in [.042, .185]:
		b.box(Vector3(0, y - .049, z), Vector3(w - .11, .038, .013), tint.darkened(.12))
		for side: float in [-1.0, 1.0]:
			b.turn(Vector3(side * (w * .5 - .045), 0, z), Vector3.UP, [tint, Vector2.ZERO, Vector2(.013, 0),
					Vector2(.0175, .007), Vector2(.0175, .016), Vector2(.0105, .030), Vector2(.0165, y * .45),
					Vector2(.0115, y - .105), Vector2(.0175, y - .092), Vector2(.0175, y - .029)], 12)
	b.stamp(_shown)


# It holds a record or a pizza: a ledge with a lip, two uprights and a leg behind.
func _easel() -> Solids:
	var b := Solids.new()
	b.made = MADE_WOOD
	b.edge = .003
	b.box(Vector3(0, .011, .022), Vector3(.25, .022, .076), TIMBER)
	b.box(Vector3(0, .028, .055), Vector3(.25, .026, .012), TIMBER.lightened(.08))
	var back := Vector3(0, cos(LEAN), -sin(LEAN))
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * .095, .01, -.004)
		_bar(b, foot, foot + back * .40 + Vector3.LEFT * side * .062, .022, .014, TIMBER)
	_bar(b, Vector3(-.075, .15, -.041), Vector3(.075, .15, -.041), .022, .012, TIMBER.darkened(.1), Vector3.UP)
	_bar(b, Vector3(0, .37, -.075), Vector3(0, .004, -.21), .026, .014, TIMBER.darkened(.1))
	return b


# --- tyres and oil ----------------------------------------------------------------------------------

# Its middle is at the origin. Nobody can see the back, so that stays open.
func _tyre() -> Solids:
	var b := Solids.new()
	b.made = MADE_TYRE
	var pit := INK.darkened(.6)
	b.turn(Vector3.ZERO, Vector3.BACK, [pit, Vector2(.289, -.060), Vector2(.289, .060), INK, Vector2(.278, .0735), Vector2(.257, .0825),
			Vector2(.230, .0855), Vector2(.198, .0825), Vector2(.178, .070)], 30)
	b.turn(Vector3.ZERO, Vector3.BACK, [CREAM, Vector2(.2370, .0838), Vector2(.2350, .0868), Vector2(.2180, .0868)], 60)
	# Two rows of blocks lean into a V, and the front row goes over the shoulder. The walls of a block run down to a
	# line in the dark. Along it: how far out the block is, where, and the same for that line.
	const BLOCK := [Vector4(.255, .004, .255, .004), Vector4(.300, .004, .255, .004), Vector4(.301, .046, .256, .046),
			Vector4(.2955, .0655, .262, .054), Vector4(.270, .0832, .264, .068), Vector4(.264, .068, .264, .068)]
	var first := b._points.size()
	var tints := PackedColorArray()
	tints.resize(6)
	tints.fill(INK.lightened(.07))
	for row: float in [-1.0, 1.0]:
		for i in 24:
			var rings: Array[PackedVector3Array] = []
			for place: Vector4 in (BLOCK if row > 0.0 else BLOCK.slice(0, 4)):
				var a := TAU * (i + .25 * row) / 24 + place.y * .9
				var half := .104 * row if place.x > place.z else 0.0
				var ring := PackedVector3Array()
				for turn: float in [-half, -half, half, half]:
					ring.push_back(Vector3(cos(a + turn) * place.x, sin(a + turn) * place.x, place.y * row))
				ring.push_back(Vector3(cos(a) * place.z, sin(a) * place.z, place.w * row))
				rings.push_back(ring)
			b.skin(rings, tints)
	for i in range(first + 4, b._points.size(), 5):
		b._colors[i] = pit
	# The wheel: a bright trim ring, a pressed disc with holes, nuts, a cap and the valve.
	b.turn(Vector3.ZERO, Vector3.BACK, [CHROME, Vector2(.1805, .0700), Vector2(.1800, .0750), Vector2(.1745, .0790), Vector2(.1670, .0750),
			Vector2(.1590, .034)], 44)
	first = b._points.size()
	b.turn(Vector3.ZERO, Vector3.BACK, [METAL.lightened(.12), Vector2(.162, .036), Vector2(.140, .029), Vector2(.112, .046),
			Vector2(.082, .053), Vector2(.064, .046), Vector2(0, .046)], 28)
	for i in range(first, b._points.size()):      # it lies deep, so the light fades towards the rim
		b._colors[i] = b._colors[i].darkened(.45 * smoothstep(.10, .16, Vector2(b._points[i].x, b._points[i].y).length()))
	for i in 6:
		var way := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 6)
		b.turn(way * .126 + Vector3.BACK * .0375, way * .52 + Vector3.BACK * .85, [METAL.lightened(.3), Vector2(.0175, -.0005),
				Vector2(.0135, .002), pit, Vector2(0, .002)], 12)
	for i in 5:
		var way := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + .25) / 5)
		b.turn(way * .049, Vector3.BACK, [CHROME, Vector2(.0088, .045), Vector2(.0084, .055), Vector2(0, .0565)], 6)
	b.turn(Vector3.ZERO, Vector3.BACK, [CHROME, Vector2(.031, .045), Vector2(.030, .055), Vector2(.021, .064), Vector2(0, .067)], 16)
	b.rod(Vector3(.1, .114, .034), Vector3(.095, .108, .056), .0038, INK, 6)
	return b


# A wedge with a hollow face keeps a tyre from rolling away.
func _chock() -> Solids:
	var b := Solids.new()
	b.made = MADE_CHOCK
	var outline := PackedVector2Array([Vector2(.082, 0), Vector2(.204, 0), Vector2(.201, .047), Vector2(.193, .053)])
	for i in 5:
		var x := .171 - .02 * i
		outline.push_back(Vector2(x, .303 - sqrt(.303 * .303 - x * x)))
	_slab(b, outline, -.052, .052, .003, GOLD)
	return b


# A gallon of oil. The seams are rolled as on any tin.
func _tin(paint: Color) -> Solids:
	var b := Solids.new()
	b.made = {paint: "painted_metal", METAL: "steel", CREAM: "card", INK: "card"}
	var steel := METAL.lightened(.3)
	b.frame = _flat()
	_raise(b, Solids.plate(Vector2(.17, .14), .022, 4), [steel, Vector2(INF, 0), Vector2(.001, 0), Vector2(-.0028, .002),
			Vector2(-.0028, .007), Vector2(0, .010), paint, Vector2(0, .072), CREAM, Vector2(0, .078), paint, Vector2(0, .084),
			CREAM, Vector2(0, .196), paint, Vector2(0, .202), CREAM, Vector2(0, .208), paint, Vector2(0, .259),
			steel, Vector2(-.0028, .262), Vector2(-.0028, .267), Vector2(.0005, .2695), Vector2(.0045, .268), Vector2(.0055, .262),
			paint, Vector2(.010, .2605), Vector2(.022, .2635), Vector2(INF, .2635)], Vector3.BACK)
	b.frame = Transform3D(Basis.IDENTITY, Vector3(0, .13, .07))
	var drop := _circle(Vector2.ZERO, .029, 16, -PI * 1.22, PI * 1.44)
	drop.push_back(Vector2(0, .056))
	_print(b, drop, .0004, INK)
	_print(b, _circle(Vector2(-.0125, -.005), .0055, 10), .0007, CREAM)
	# A strap to carry it by, and a cap that a thumb can turn.
	b.frame = Transform3D.IDENTITY
	var strap := Solids.bend([Vector3(-.060, .262, 0), Vector3(-.055, .300, 0), Vector3(.010, .300, 0), Vector3(.015, .262, 0)], .013)
	b.sweep(strap, [steel, Vector2(.006, 0), Vector2(.006, Solids.length(strap))], 8, Vector2(1.5, .35), Vector3.BACK)
	b.turn(Vector3(.052, .2635, 0), Vector3.UP, [steel, Vector2(.022, 0), Vector2(.019, .003), Vector2(.019, .010)], 16)
	b.frame = _flat(Vector3(.052, .270, 0))
	var knurl := PackedVector2Array()
	for i in 36:
		knurl.push_back(Vector2.from_angle(TAU * i / 36) * (.0245 if i % 2 else .0225))
	_raise(b, knurl, [steel, Vector2(0, 0), Vector2(0, .021), Vector2(.003, .0245), Vector2(.006, .0245), Vector2(.008, .023), Vector2(INF, .023)])
	b.frame = Transform3D.IDENTITY
	return b


# --- records ----------------------------------------------------------------------------------------

# Five rails between two ends. A sleeve stands in each gap.
func _rack() -> Solids:
	var b := Solids.new()
	b.made = MADE_WOOD
	b.edge = .002
	b.box(Vector3(0, .012, 0), Vector3(.90, .016, .15), TIMBER)
	for i in 5:
		b.box(Vector3(0, .034, .03 * i - .062), Vector3(.90, .03, .010), TIMBER.lightened(.06 if i % 2 else 0.0))
	b.frame = _along(Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		_slab(b, _plate(Vector2(0, .037), Vector2(.175, .074), .018, 4), side * .458 - .009, side * .458 + .009, .003, TIMBER.darkened(.08))
	b.frame = Transform3D.IDENTITY
	return b


# Pictures, no words. The next sleeve hides the right half of the first three.
func _sleeve(number: int, trim: Color, pane: Color) -> Solids:
	var b := Solids.new()
	b.made = {trim: "card", pane: "card", CREAM: "card", INK: "glass"}
	var tone := pane if number % 2 == 0 else trim.lightened(.15 * number)
	_slab(b, _plate(Vector2(0, .17), Vector2.ONE * .34, .006, 2), -.003, .003, .0015, tone)
	var deep := trim.darkened(.3)
	match number:
		0:      # a rainbow in the corner
			for i in 5:
				var arch := _circle(Vector2(-.160, .010), .285 - .048 * i, 14, 0, PI * .5)
				arch.push_back(Vector2(-.160, .010))
				_print(b, arch, .0032 + .0002 * i, [trim, CREAM, trim.lightened(.35), deep, CREAM][i])
		1:      # the moon over the sea
			_print(b, _circle(Vector2(-.082, .232), .058, 28), .0032, CREAM)
			for i in 3:
				var sea := PackedVector2Array()
				for k in 21:
					sea.push_back(Vector2(-.160 + .016 * k, .010))
				for k in 21:
					var x := .160 - .016 * k
					sea.push_back(Vector2(x, .135 - .04 * i + .011 * sin(x * 38.0 + 2.1 * i)))
				_print(b, sea, .0034 + .0002 * i, [trim.lightened(.45), trim, deep][i])
		2:      # a piano
			_print(b, _plate(Vector2(0, .17), Vector2(.33, .19), .004, 1), .0032, deep)
			for i in 8:
				_print(b, _plate(Vector2(-.14 + .04 * i, .17), Vector2(.037, .176), .004, 2), .0034, CREAM)
				if i not in [2, 6, 7]:
					_print(b, _plate(Vector2(-.12 + .04 * i, .205), Vector2(.022, .106), .003, 2), .0036, deep)
		3:      # a star with its rays
			_print(b, _star(Vector2(0, .17), .150, .088, 14), .0032, CREAM)
			_print(b, _circle(Vector2(0, .17), .098, 40), .0034, trim)
			_print(b, _star(Vector2(0, .166), .080, .035, 5), .0036, pane)
	if number % 2:      # the record looks out
		var first := b._points.size()
		_slab(b, _circle(Vector2(0, .232), .15, 16, PI * .25, PI * .5), -.0012, .0012, .0006, INK)
		for i in range(first, b._points.size()):      # a wedge of light, and turned down a little: it must not mirror the sky
			b._normals[i] = (b._normals[i] + Vector3.DOWN * .3).normalized()
			b._colors[i] = INK.lerp(INK.lightened(.4), pow(maxf(cos((b._points[i].x + .045) * 22.0), 0.0), 6.0))
	return b


# The week's record. Its middle is at the origin.
func _record(trim: Color) -> Solids:
	var b := Solids.new()
	b.made = MADE_RECORD.merged({trim: "paper"})
	var gap := INK.lightened(.16)
	b.turn(Vector3.ZERO, Vector3.BACK, [INK, Vector2(0, -.003), Vector2(.234, -.003), Vector2(.2392, -.0014), Vector2(.2392, .0012),
			Vector2(.2362, .0034), Vector2(.2315, .0027), Vector2(.1985, .0027), gap, Vector2(.1955, .0022), INK, Vector2(.1635, .0027),
			gap, Vector2(.1605, .0022), INK, Vector2(.1285, .0027), gap, Vector2(.1255, .0022), INK, Vector2(.0855, .0027),
			trim, Vector2(.0835, .0033), Vector2(.0745, .0035), GOLD, Vector2(.0365, .0035), CREAM, Vector2(.0335, .0035),
			GOLD, Vector2(.0062, .0035), INK, Vector2(0, .0035)], 56)
	# Light on grooves makes two wedges that meet in the middle. For the sun every band is a little round and leans
	# out. On a flat disc it would flash everywhere at once.
	const BANDS := [.2315, .1985, .1955, .1635, .1605, .1285, .1255, .0855]      # outer edge, inner edge, and so on
	for i in b._points.size():
		var p := b._points[i]
		var out := Vector3(p.x, p.y, 0)
		if p.z > 0.0 and out.length() > .085:
			for k in BANDS.size():
				if b._colors[i] == INK and absf(out.length() - BANDS[k]) < .0002:
					b._normals[i] = (Vector3.BACK + out.normalized() * (.18 if k % 2 else .40)).normalized()
			b._colors[i] = b._colors[i].lerp(INK.lightened(.55), .8 * pow(absf(cos(atan2(p.y, p.x) - 1.05)), 40.0))
	return b


# --- books ------------------------------------------------------------------------------------------

func _books(count: int, rng: RandomNumberGenerator) -> void:
	var b := Solids.new()
	for tier in 2:
		for i in count:
			var tall := .2 + .08 * rng.randf()
			var tone := Color(BINDING[(i + tier) % 8]).darkened(.25)
			var foot := Vector3((i - count * .5) * .13, tier * .465, .195)
			match (i * 3 + tier) % 5:      # one fat book, two thin ones, or one that leans on its neighbour
				0, 3:
					_book(b, foot + Vector3(.064, 0, .003), .124, tall, tone, (i + tier) % 2)
				1:
					_book(b, foot + Vector3(.036, 0, 0), .070, tall, tone, 2)
					_book(b, foot + Vector3(.100, 0, -.005), .054, tall * .93, tone.darkened(.12), 3)
				2:
					_book(b, foot + Vector3(.028, 0, -.006), .054, tall * .95, tone.darkened(.12), 3)
					_book(b, foot + Vector3(.092, 0, .002), .070, tall, tone, 1)
				4:
					_book(b, foot + Vector3(.030, 0, 0), .058, tall, tone, 2)
					_book(b, foot + Vector3(.107, 0, -.010), .040, tall * .92, tone.darkened(.12), 3, asin(.028 / (tall * .92)))
	b.stamp(_shown)


# A hard cover round a block of pages, with its back to the street. `foot` is the middle of the spine.
func _book(b: Solids, foot: Vector3, thick: float, tall: float, tone: Color, style: int, tilt := 0.0) -> void:
	b.made = {CREAM: "paper", GOLD: "brass", tone: "leather"}
	b.frame = Transform3D(Basis(Vector3.BACK, tilt), foot)
	var half := thick * .5
	var deep := .155
	var bulge := minf(half * .42, .014)
	# From the back along one cover, over the hinge, round the spine and back along the other cover.
	var path := PackedVector3Array([Vector3(-half, 0, -deep), Vector3(-half, 0, -bulge - .016), Vector3(.0022 - half, 0, -bulge - .008)])
	var out := PackedVector3Array([Vector3.LEFT, Vector3.LEFT, Vector3.LEFT])
	for i in 7:
		var way := Vector3(-cos(PI * i / 6), 0, sin(PI * i / 6))
		path.push_back(Vector3(way.x * half, 0, way.z * bulge - bulge))
		out.push_back(Vector3(way.x * bulge, 0, way.z * half).normalized())
	for i in 3:
		path.push_back(path[2 - i] * Vector3(-1, 1, 1))
		out.push_back(Vector3.RIGHT)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var up := Vector3.UP * tall
	for i in path.size():
		var inside := path[i] - out[i] * .003
		rings.push_back(PackedVector3Array([path[i], path[i], inside, inside, inside + up, inside + up, path[i] + up, path[i] + up]))
		tints.push_back(tone)
	b.skin(rings, tints, Vector3.UP)
	path = path.slice(3, 10)
	out = out.slice(3, 10)
	# The pages follow the round of the spine.
	var pages := PackedVector2Array()
	for i in path.size():
		var p := path[i] - out[i] * .0045
		pages.push_back(Vector2(p.x, -p.z))
	pages.append_array([Vector2(half - .0045, deep - .006), Vector2(.0045 - half, deep - .006)])
	b.frame = b.frame * _flat()
	_raise(b, pages, [CREAM, Vector2(0, .004), Vector2(0, tall - .005), Vector2(INF, tall - .005)])
	b.frame = Transform3D(Basis(Vector3.BACK, tilt), foot)
	var dark := tone.darkened(.45)
	var face := path.slice(1, 6)      # gilding stays off the edges: from the side it would mirror the dark
	var ahead := out.slice(1, 6)
	match style:
		0:      # raised bands with a title field between them
			_ribbon(b, path, out, tall * .62, tall * .80, dark)
			for y: float in [.16, .38, .60, .82]:
				_cord(b, path, out, tall * y, tone.darkened(.1))
			for y: float in [.05, .93, .655, .765]:
				_ribbon(b, face, ahead, tall * y, tall * y + .003, GOLD, .0014)
		1:      # a gilt frame and a paper label
			for y: float in [.06, .085, .90, .925]:
				_ribbon(b, face, ahead, tall * y, tall * y + .003, GOLD)
			_ribbon(b, path, out, tall * .58, tall * .80, CREAM)
			_ribbon(b, path, out, tall * .67, tall * .71, dark, .0014)
		2:      # a broad stripe top and bottom
			_ribbon(b, path, out, tall * .10, tall * .17, CREAM)
			_ribbon(b, path, out, tall * .82, tall * .89, CREAM)
			_ribbon(b, path, out, tall * .45, tall * .70, dark)
		3:
			_ribbon(b, path, out, tall * .74, tall * .88, dark)
			_ribbon(b, face, ahead, tall * .12, tall * .12 + .003, GOLD)
			_ribbon(b, face, ahead, tall * .90, tall * .90 + .003, GOLD)
	b.frame = Transform3D.IDENTITY


# Print or gilding on the round of a spine. What lies on another print is lifted a little higher.
func _ribbon(b: Solids, path: PackedVector3Array, out: PackedVector3Array, low: float, high: float, tint: Color, lift := .0007) -> void:
	var first := b._points.size()
	for i in path.size():
		for y: float in [low, high]:
			b._points.push_back(b.frame * (path[i] + out[i] * lift + Vector3.UP * y))
			b._normals.push_back(b.frame.basis * out[i])
			b._colors.push_back(tint)
	for i in range(first, first + path.size() * 2 - 2, 2):
		b._triangle(i, i + 2, i + 3)
		b._triangle(i, i + 3, i + 1)
	b._piece(first, Vector3.UP)


# A cord under the leather. It flattens out towards the covers.
func _cord(b: Solids, path: PackedVector3Array, out: PackedVector3Array, y: float, tint: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for i in path.size():
		var ring := PackedVector3Array()
		for p: Vector2 in [Vector2(-.001, -.0055), Vector2(-.001, .0055), Vector2(.0028, .0028), Vector2(.0028, -.0028)]:
			ring.push_back(path[i] + out[i] * p.x * sin(PI * i / 6) + Vector3.UP * (y + p.y))
		rings.push_back(ring)
		tints.push_back(tint)
	b.skin(rings, tints, Vector3.UP)


# --- laundry ----------------------------------------------------------------------------------------

# A front loader with the wash in it. Its front is at z = 0, and the drum is a real hole.
func _washer(trim: Color, pane: Color) -> Solids:
	var b := Solids.new()
	b.made = {CREAM: "enamel", METAL: "painted_metal", CHROME: "chrome", INK: "rubber", trim: "enamel", GOLD: "enamel"}
	b.edge = .003
	for x: float in [-.25, .25]:
		for z: float in [-.06, -.44]:
			b.turn(Vector3(x, 0, z), Vector3.UP, [INK, Vector2(.023, 0), Vector2(.024, .006), Vector2(.018, .020), Vector2(.018, .04)], 12)
	b.box(Vector3(0, .042, -.25), Vector3(.56, .05, .44), METAL.darkened(.4))
	# The outline has points along its sides, so that it can close in on the round door.
	var corners := _plate(Vector2(0, .35), Vector2(.62, .61), .032, 4)
	var outline := PackedVector2Array()
	for i in corners.size():
		var p := corners[i]
		var q := corners[(i + 1) % corners.size()]
		var steps := 9 if p.distance_to(q) > .1 else 1
		for k in steps:
			outline.push_back(p.lerp(q, float(k) / steps))
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for layer: Vector2 in [Vector2(0, -.5), Vector2(0, -.016), Vector2(.005, -.005), Vector2(.016, 0), Vector2(INF, 0)]:
		var ring := PackedVector3Array()
		for p in outline:
			var q := Vector2(0, .38) + Vector2(0, .38).direction_to(p) * .17
			if layer.x < INF:
				q = p.lerp(Vector2(0, clampf(p.y, .345, .355)), layer.x / .31)
			ring.push_back(Vector3(q.x, q.y, layer.y))
		rings.push_back(ring)
		tints.push_back(CREAM)
	b.skin(rings, tints, Vector3.UP)
	b.frame = _flat(Vector3(0, 0, -.25))
	_raise(b, Solids.plate(Vector2(.634, .516), .034, 4), [CREAM.darkened(.03), Vector2(.010, .650), Vector2(0, .654), Vector2(0, .668),
			Vector2(.004, .677), Vector2(.013, .681), Vector2(INF, .681)])
	# The door ring, the rubber lip behind the glass, and the drum, darker the deeper it goes.
	b.frame = Transform3D.IDENTITY
	var at := Vector3(0, .38, 0)
	b.turn(at, Vector3.BACK, [CHROME, Vector2(.189, -.002), Vector2(.1925, .009), Vector2(.188, .021), Vector2(.177, .028),
			Vector2(.163, .027), Vector2(.154, .019), INK, Vector2(.150, .008), Vector2(.138, -.006), Vector2(.140, -.03)], 44)
	var first := b._points.size()
	b.turn(at, Vector3.BACK, [METAL.lightened(.1), Vector2(.205, -.03), Vector2(.21, -.27), Vector2(.19, -.30), Vector2(0, -.30)], 28)
	for i in range(first, b._points.size()):
		b._colors[i] = b._colors[i].darkened(minf(.35 - b._points[i].z, .6))
	for i in 18:
		var spot := Vector2.from_angle(2.4 * i) * .036 * sqrt(i + .5)
		b.turn(at + Vector3(spot.x, spot.y, -.2995), Vector3.BACK, [INK, Vector2(.0065, 0), Vector2.ZERO], 7)
	# Hinges on the left, the catch on the right.
	for y: float in [-.05, .05]:
		b.box(at + Vector3(-.189, y, .009), Vector3(.040, .034, .018), CHROME)
	b.frame = Transform3D(Basis.IDENTITY, at + Vector3(.171, 0, .027))
	_slab(b, Solids.plate(Vector2(.024, .082), .010, 3), -.004, .012, .004, CREAM)
	# The panel: a drawer for the powder, a dial and three buttons.
	b.frame = Transform3D(Basis.IDENTITY, Vector3(0, .610, 0))
	_plaque(b, Solids.plate(Vector2(.565, .068), .016, 4), -.002, .009, .004, METAL.lightened(.15))
	b.frame.origin.x = -.185
	_plaque(b, Solids.plate(Vector2(.155, .046), .008, 3), .004, .016, .003, CREAM)
	_print(b, _plate(Vector2(0, -.004), Vector2(.075, .014), .0065, 4), .0163, INK)
	b.frame.origin.x = .035
	b.turn(Vector3.ZERO, Vector3.BACK, [INK, Vector2(.0275, .008), Vector2(.0275, .012), CREAM, Vector2(.0235, .012), Vector2(.0225, .026),
			Vector2(.020, .029), Vector2(0, .029)], 22)
	b.box(Vector3(0, .012, .0295), Vector3(.004, .017, .002), INK)
	for i in 3:
		b.turn(Vector3(.095 + .042 * i, 0, 0), Vector3.BACK, [INK, Vector2(.0135, .008), Vector2(.0135, .0105),
				[GOLD, trim, CREAM][i], Vector2(.0105, .0105), Vector2(.0100, .017), Vector2(.006, .0195), Vector2(0, .020)], 14)
	b.frame = Transform3D(Basis.IDENTITY, Vector3(.215, .115, 0))      # the lint trap
	_plaque(b, Solids.plate(Vector2(.10, .055), .008, 3), -.002, .004, .002, CREAM.darkened(.05))
	_print(b, Solids.plate(Vector2(.040, .008), .0035, 3), .0043, INK)
	b.frame = Transform3D(Basis.IDENTITY, at)
	_laundry(b, trim, pane)
	b.frame = Transform3D.IDENTITY
	return b


# Three towels, a shirt, and a sock on top. The middle of the door is at the origin.
func _laundry(b: Solids, trim: Color, pane: Color) -> void:
	b.made = {trim: "towel", pane: "linen", GOLD: "towel", RED: "towel"}
	_cloth(b, Vector3(.01, -.075, -.21), Vector3(.135, .080, .075), Vector3(-.2, -1, .1), .14, pane)
	_cloth(b, Vector3(-.098, -.108, -.125), Vector3(.095, .082, .095), Vector3(-1, -.5, .3), .14, trim)
	var heap := [[Vector3(.092, -.106, -.115), Vector3(.098, .090, .090)], [Vector3(-.006, -.100, -.098), Vector3(.094, .068, .072)]]
	_cloth(b, heap[0][0], heap[0][1], Vector3(1, -.7, .2), .14, RED)
	_cloth(b, heap[1][0], heap[1][1], Vector3(.3, -1, -.2), .08, GOLD)
	b.made = {CREAM: "knit", trim: "knit"}
	var path := Solids.flow([Vector3(-.064, -.020, 0), Vector3(-.044, -.050, 0), Vector3(-.018, -.088, 0), Vector3(.018, -.096, 0),
			Vector3(.054, -.088, 0), Vector3(.086, -.070, 0)], 3)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for i in path.size():      # the sock follows what it lies on
		path[i].z = -.056
		for lump: Array in heap:
			var far: Vector3 = (path[i] - lump[0]) / lump[1]
			path[i].z = maxf(path[i].z, lump[0].z + lump[1].z * sqrt(maxf(0.0, 1.0 - far.x * far.x - far.y * far.y)) + .010)
	for i in path.size():
		var along := path[maxi(i - 1, 0)].direction_to(path[mini(i + 1, path.size() - 1)])
		var side := along.cross(Vector3.BACK).normalized()
		var pose := Basis(side, along.cross(side), along)
		var girth: float = [.0235, .0235, .0225, .0205, .0205, .0205, .021, .023, .0245, .0235, .022, .0215, .0215, .0215, .0165, 0.0][i]
		if i == 0:      # the way in
			for r: float in [0.0, .75]:
				rings.push_back(Solids._ring(path[0] + along * .004 * (1.0 - r), pose, Vector2(girth, girth * .5) * r, 12))
				tints.push_back(CREAM.darkened(.6))
		rings.push_back(Solids._ring(path[i], pose, Vector2(girth, girth * .5), 12))
		tints.push_back(trim if i in [3, 5, 7, 8, 9, 13, 14, 15] else CREAM)      # stripes, heel and toe
	b.skin(rings, tints)


# A piece of washing. Its folds run out from the end called `knot`, which lies away from the street.
func _cloth(b: Solids, at: Vector3, size: Vector3, knot: Vector3, depth: float, tint: Color) -> void:
	var pose := Basis(Quaternion(Vector3.DOWN, knot.normalized()))
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for j in 10:
		var tilt := PI * (j / 9.0 - .5)
		var ring := PackedVector3Array()
		for i in 40:      # eight folds, no two of them alike
			var a := TAU * i / 40 + .45 * sin(1.5 * tilt)
			var fold := depth * (1.0 + .5 * sin(1.9 * (i / 5) + at.x * 40.0)) * (absf(sin(PI * i / 5)) - .7) * cos(tilt)
			ring.push_back(at + size * (pose * Vector3(cos(a) * cos(tilt), sin(tilt), -sin(a) * cos(tilt))) * (1.0 + fold))
		rings.push_back(ring)
		tints.push_back(tint)
	var first := b._points.size()
	b.skin(rings, tints)
	for i in range(first, b._points.size()):      # dark down in the folds
		var far := ((b.frame.affine_inverse() * b._points[i] - at) / size).length()
		b._colors[i] = tint.darkened(clampf((1.0 - far) * 3.2, 0.0, .4))


# Real glass in the washer's door.
func _porthole(lights: Node3D, middle: Transform3D) -> void:
	for i in 24:
		var p := Vector2.from_angle(TAU * i / 24) * .155
		var q := Vector2.from_angle(TAU * (i + 1) / 24) * .155
		lights.facet(middle, Vector3.ZERO, Vector3(p.x, p.y, 0), Vector3(q.x, q.y, 0), GLASS)
	for arc: Vector2 in [Vector2(.62, .24), Vector2(.55, .035)]:      # where it catches the sky
		for k in 8:
			var p := Vector2.from_angle(PI * (arc.x + arc.y * k / 8))
			var q := Vector2.from_angle(PI * (arc.x + arc.y * (k + 1) / 8))
			lights.facet(middle, Vector3(p.x, p.y, .01) * .115, Vector3(p.x, p.y, .01) * .130, Vector3(q.x, q.y, .01) * .130,
					Color(1, 1, 1, .36), Vector3(q.x, q.y, .01) * .115)


# A box of soap powder. The higher ones are smaller.
func _soap(number: int, trim: Color, pane: Color) -> Solids:
	var b := Solids.new()
	var tone: Color = [trim, pane, GOLD][number]
	var band: Color = [GOLD, trim, trim][number]
	var wide := .26 - .04 * number
	b.made = {trim: "card", pane: "card", GOLD: "card", CREAM: "card"}
	b.frame = _flat()
	_raise(b, Solids.plate(Vector2(wide, .12), .004, 1), [tone, Vector2(INF, 0), Vector2(.0025, 0), Vector2(0, .0025), band, Vector2(0, .026),
			tone, Vector2(0, .1775), Vector2(.0025, .18), Vector2(INF, .18)], Vector3.BACK)
	b.frame.origin.y = .1803      # the flaps meet on the lid
	for z: float in [-.018, .018]:
		b.panel(0, z, 0, wide - .006, .0016, tone.darkened(.35))
	for side in [1, -1, 0]:      # the suds go round the corners
		var span := .12 if side else wide
		b.frame = Transform3D(Basis(Vector3.UP, side * PI * .5), Vector3(side * (wide * .5 + .0003), .1, 0.0 if side else .0603))
		var foam := PackedVector2Array()
		for k in 25:
			foam.push_back(Vector2((k / 24.0 - .5) * (span - .001), -.074))
		for k in 25:
			foam.push_back(Vector2((.5 - k / 24.0) * (span - .001), -.044 + .010 * absf(sin(PI * k / 24.0 * roundf(span / .062)))))
		_print(b, foam, 0, CREAM)
	_print(b, _circle(Vector2(0, .022), .046, 30), .0002, CREAM)
	_print(b, _circle(Vector2(0, .022), .039, 28), .0004, band)
	for bubble: Vector3 in [Vector3(-.009, .018, .018), Vector3(.014, .034, .011), Vector3(.012, .008, .008)]:
		_print(b, _circle(Vector2(bubble.x, bubble.y), bubble.z, 20), .0006, CREAM)
		_print(b, _circle(Vector2(bubble.x - bubble.z * .35, bubble.y + bubble.z * .35), bubble.z * .26, 10), .0008, band)
	b.frame = Transform3D.IDENTITY
	return b


# --- pizza ------------------------------------------------------------------------------------------

# In its pan, with its middle at the origin.
func _pizza(sauce: Color, crust: Color) -> Solids:
	var b := Solids.new()
	b.made = {sauce: "food", crust: "food", METAL: "steel", INK: "food", GREEN: "food"}
	b.turn(Vector3.ZERO, Vector3.BACK, [METAL.lightened(.45), Vector2(.262, -.022), Vector2(.274, -.016),
			Vector2(.2825, .004), Vector2(.2860, .0080), Vector2(.2825, .0100), Vector2(.266, -.004)], 40)
	# The crust rises where it likes, and it browns where it rises.
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for j in 37:
		var a := TAU * j / 36
		var out := Vector3(cos(a), sin(a), 0)
		var puff := 1.0 + .12 * sin(3 * a + .4) + .08 * sin(7 * a) + .05 * sin(13 * a + 1.0)
		rings.push_back(Solids._ring(out * (.244 + .003 * sin(5 * a)) + Vector3.BACK * .003, Basis(out, Vector3.FORWARD, Vector3.BACK.cross(out)),
				Vector2(.024, .023 * puff), 7))
		tints.push_back(crust)
	var first := b._points.size()
	b.skin(rings, tints)
	var brown := crust.lerp(Color("#a2561f"), .75)
	for i in range(first, b._points.size()):
		var p := b._points[i]
		var a := atan2(p.y, p.x)
		var baked := clampf((Vector2(p.x, p.y).length() - .243) * 24.0 + .45 + .35 * sin(5 * a + 1.0) * sin(11 * a), 0.0, 1.0)
		b._colors[i] = crust.lightened(.22).lerp(brown, baked)
	b.turn(Vector3.ZERO, Vector3.BACK, [sauce, Vector2(.238, .005), Vector2(.19, .006)], 30)
	first = b._points.size()
	var cheese := crust.lightened(.42)
	b.turn(Vector3.ZERO, Vector3.BACK, [cheese, Vector2(.219, .003), Vector2(.213, .0105), Vector2(.15, .012), Vector2(.075, .0115),
			Vector2(0, .012)], 54)
	for i in range(first, b._points.size()):
		var p := b._points[i]
		var a := atan2(p.y, p.x)
		var r := Vector2(p.x, p.y).length()
		if r > .2:      # it melts to a wavy edge
			b._points[i] += Vector3(p.x, p.y, 0) * (.024 * sin(7 * a) + .022 * sin(4 * a + 2.0) - .012)
		b._colors[i] = cheese.lerp(crust.lerp(sauce, .25), .5 + .5 * sin(3 * a + r * 40.0) if r > .01 and r < .2 else .15)
	for slice: Vector3 in [Vector3(-.018, .012, .2), Vector3(.098, .068, 1.4), Vector3(-.052, .128, 2.6), Vector3(-.142, .028, 3.1),
			Vector3(-.088, -.108, 4.4), Vector3(.042, -.132, 5.1), Vector3(.146, -.038, 6.0)]:
		first = b._points.size()
		b.turn(Vector3(slice.x, slice.y, .011), Vector3(cos(slice.z) * .1, sin(slice.z) * .1, 1), [sauce, Vector2(.0360, 0),
				Vector2(.0345, .0056), Vector2(0, .0042)], 16)
		for i in range(first, b._points.size()):      # fried dark along the edge, with oil in the middle
			var far := Vector2(b._points[i].x - slice.x, b._points[i].y - slice.y).length() / .036
			b._colors[i] = sauce.lightened(.16).lerp(sauce.darkened(.22), far)
		for k in 4:
			var fat := Vector2.from_angle(slice.z + 2.4 * k) * (.009 + .0045 * k)
			_print(b, _circle(Vector2(slice.x, slice.y) + fat, .0030 + .0007 * (k % 2), 6),
					.0161 + .04 * fat.length() - .1 * fat.dot(Vector2.from_angle(slice.z)), crust.lightened(.25))
	for olive: Vector2 in [Vector2(.045, .125), Vector2(-.082, .064), Vector2(.066, -.045), Vector2(-.018, -.078), Vector2(.165, .05)]:
		b.turn(Vector3(olive.x, olive.y, .011), Vector3(.12, .08, 1), [INK, Vector2(.0170, 0), Vector2(.0155, .0075),
				Vector2(.0085, .0075), Vector2(.0070, 0)], 12)
	for strip: Vector3 in [Vector3(.036, .066, .4), Vector3(-.118, -.045, 2.2), Vector3(.112, -.092, 4.0)]:      # peppers
		var bow := PackedVector3Array()
		for k in 7:
			var a := strip.z + (k - 3) * .5
			bow.push_back(Vector3(strip.x + cos(a) * .024, strip.y + sin(a) * .024, .0155))
		b.pipe(bow, .0062, .0052, GREEN, 5)
	return b


# Flat boxes for the way home. The lid slips over the tray.
func _boxes(trim: Color) -> Solids:
	var b := Solids.new()
	b.made = {CREAM: "card", trim: "card", INK: "card"}
	var lid := Solids.plate(Vector2(.44, .43), .008, 2)
	for i in 8:
		var card := CREAM.darkened(.05 * (i % 2))
		var place := _spot([0, .006, -.004, .005, -.007, .003, .008, -.002][i], .05 * i, [0, -.004, .003, .006, 0, -.005, .002, .004][i],
				[0, .02, -.015, .01, .025, -.02, 0, .03][i])
		b.frame = place * _flat()
		_raise(b, lid, [card.darkened(.12), Vector2(.005, .001), Vector2(.005, .008), card, Vector2(0, .008), Vector2(0, .018), trim, Vector2(0, .030),
				card, Vector2(0, .0465), Vector2(.0025, .049), Vector2(INF, .049)])
		b.frame = place * _spot(0, .024, .215)
		for side: float in [-1.0, 1.0]:      # the slits beside the front flap, and a hole for the steam
			b.panel(side * .172, .004, .0004, .0022, .036, card.darkened(.45))
			_print(b, _circle(Vector2(side * .196, .014), .0055, 10), .0004, INK)
	# On the top lid: a pizza, printed in one colour.
	b.frame = _spot(-.002, .3993, .004, .03) * _flat()
	_print(b, _circle(Vector2.ZERO, .150, 40), 0, trim)
	_print(b, _circle(Vector2.ZERO, .134, 40), .0003, CREAM)
	for i in 6:
		var way := Vector2.from_angle(TAU * (i + .5) / 6)
		var slice := _circle(way * .012, .112, 8, TAU * i / 6 + .06, TAU / 6 - .12)
		slice.push_back(way * .012)
		_print(b, slice, .0006, trim)
		_print(b, _circle(way * .078, .017, 14), .0009, CREAM)
	b.frame = Transform3D.IDENTITY
	return b


# --- flowers ----------------------------------------------------------------------------------------

func _pot() -> Solids:
	var b := Solids.new()
	b.made = MADE_POT
	b.turn(Vector3.ZERO, Vector3.UP, [BRICK.lightened(.06), Vector2(.061, 0), Vector2(.0755, .010), Vector2(.0785, .0165),
			Vector2(.0755, .0185), Vector2(.069, .011), Vector2(.045, .010)], 24)
	b.turn(Vector3.ZERO, Vector3.UP, [BRICK, Vector2(.049, .009), Vector2(.052, .013), Vector2(.0655, .096), BRICK.lightened(.05),
			Vector2(.0735, .099), Vector2(.0765, .1045), Vector2(.0775, .128), Vector2(.075, .1335), Vector2(.070, .1335),
			BRICK.darkened(.2), Vector2(.0665, .124), SOIL, Vector2(0, .129)], 24)
	return b


# The leaves are those of the town's planter. The blossoms are made for a nose against the glass, and in here they
# last all year.
func _flowers(number: int, petals: Color) -> Solids:
	var b := Solids.new()
	b.made = MADE_POT.merged({petals: "leaf"})
	match number:
		0:
			_tulips(b, Vector2(.112, .212), .22, 0.0, petals)
			_tulips(b, Vector2(.080, .176), .30, 2.0, petals)
		1:      # a rose bush on its canes, with its roses where the street can see them
			_foliage(b, [[Vector3(.040, .076, .018), Vector3(.054, .046, .054)], [Vector3(-.038, .072, .012), Vector3(.054, .044, .054)],
					[Vector3(0, .116, -.008), Vector3(.066, .060, .064)]])
			var ways := PackedVector3Array([Vector3(-.10, .95, .20), Vector3(-.70, .55, .45), Vector3(.62, .50, .60), Vector3(-.08, .22, .97),
					Vector3(-.85, -.08, .50), Vector3(.75, -.08, .65), Vector3(.35, .70, -.62)])
			_strew(b, ways, Vector3(0, .09, 0), .032, func(k: int, at: Vector3, way: Vector3) -> void:
					_rose(b, at - way * .004, way, .031 + .003 * (k % 2), 1.3 * k, petals))
			for foot: Vector3 in [Vector3(.012, 0, .010), Vector3(-.014, 0, .004), Vector3(.002, 0, -.014)]:
				b.strut(foot, foot * 2.4 + Vector3.UP * .07, .0035, SOIL.lightened(.12), 5)
		2:      # a cushion that spills over the rim
			_foliage(b, [[Vector3(0, .026, 0), Vector3(.087, .064, .087)]])
			var ways := PackedVector3Array()
			for k in 27:
				var up := .985 - .031 * k
				ways.push_back(Vector3.RIGHT.rotated(Vector3.UP, 2.4 * k) * sqrt(1.0 - up * up) + Vector3.UP * up)
			_strew(b, ways, Vector3(0, .02, 0), .020, func(k: int, at: Vector3, way: Vector3) -> void:
					_blossom(b, at + way * .001, way, .0190 + .0012 * (k % 3), 1.3 * k, petals))
	return b


# `size` is how far they reach and how tall they are. `foot` makes them that much narrower at the bottom, so that every
# stem comes out of the pot.
func _tulips(b: Solids, size: Vector2, foot: float, yaw: float, petals: Color) -> void:
	var plant := Stock.plant(&"tulip", 2)
	var grown: Array = plant.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = grown[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = grown[Mesh.ARRAY_NORMAL]
	var paints: PackedColorArray = grown[Mesh.ARRAY_COLOR]
	var along: PackedVector2Array = grown[Mesh.ARRAY_TEX_UV]
	var tones: PackedVector2Array = grown[Mesh.ARRAY_TEX_UV2]
	var first := b._points.size()
	var turned := Basis(Vector3.UP, yaw)
	var place := PackedInt32Array()      # what became of each corner of the plant
	var shades := PackedFloat32Array()
	var stems := PackedVector3Array()
	for i in points.size():
		if paints[i].a > .5 and paints[i].a < .7:      # its own blooms are plain eggs, made for a flower bed
			place.push_back(-1)
			continue
		var up: float = points[i].y / plant.height
		var wide: float = size.x / plant.canopy * lerpf(foot, 1.0, smoothstep(0.0, .8, up))
		place.push_back(b._points.size())
		b._points.push_back(turned * Vector3(points[i].x * wide, up * size.y, points[i].z * wide))
		b._normals.push_back(turned * normals[i])
		b._colors.push_back(GREEN)
		shades.push_back(lerpf(.62, 1.0, clampf(tones[i].x + .3 * up, 0.0, 1.0)))
		if along[i].y == 1.0 and points[i].y > .25:      # only stems end this high
			stems.push_back(b._points[-1])
	for i: int in grown[Mesh.ARRAY_INDEX]:
		if place[i] >= 0:
			b._indices.push_back(place[i])
	b._piece(first, Vector3.UP)
	for i in shades.size():      # only now: until here a colour says what a corner is made of
		b._colors[first + i] = GREEN.darkened(1.0 - shades[i])
	for stem in stems:
		_tulip(b, stem, petals)


# The planter's round clouds of leaves. Each one here is its middle and half its size. What lies inside another cloud
# or in the pot is left out.
func _foliage(b: Solids, clouds: Array) -> void:
	Growth.prepare()
	var first := b._points.size()
	var shades := PackedFloat32Array()
	for k in clouds.size():
		var ball: Array = Growth._balls[Vector2i(2, k)]
		var at: Vector3 = clouds[k][0]
		var size: Vector3 = clouds[k][1]
		var points: PackedVector3Array = Transform3D(Basis.from_scale(size), at) * ball[0]
		var normals: PackedVector3Array = ball[1]
		var faces: PackedInt32Array = ball[2]
		var hidden := PackedByteArray()
		for p in points:
			var inside := p.y < 0.0 and Vector2(p.x, p.z).length() < .066
			for j in clouds.size():
				inside = inside or j != k and ((p - clouds[j][0]) / clouds[j][1]).length_squared() < .86
			hidden.push_back(1 if inside else 0)
		var place := {}
		for f in range(0, faces.size(), 3):
			if hidden[faces[f]] and hidden[faces[f + 1]] and hidden[faces[f + 2]]:
				continue
			for j: int in [0, 2, 1]:
				var corner := faces[f + j]
				if not place.has(corner):
					place[corner] = b._points.size()
					b._points.push_back(points[corner])
					b._normals.push_back((normals[corner] / size).normalized())
					b._colors.push_back(GREEN)
					shades.push_back(remap(ball[0][corner].length(), .93, 1.04, .30, .0))
				b._indices.push_back(place[corner])
	b._piece(first, Vector3.UP)
	for i in shades.size():      # the bumps catch the light, and it comes from above
		b._colors[first + i] = GREEN.darkened(clampf(shades[i] + .22 - 1.6 * b._points[first + i].y, 0.0, .45))


# Flowers on the leaves. Each sits where a line from `middle` comes out, and looks the way that the leaves do there. It
# rests on the highest leaf under it, so that none cuts through its petals. `r` is how far those reach.
func _strew(b: Solids, ways: PackedVector3Array, middle: Vector3, r: float, draw: Callable) -> void:
	var faces := PackedVector3Array()
	for i in b._indices:
		faces.push_back(b._points[i])
	var leaves := TriangleMesh.new()
	leaves.create_from_faces(faces)
	for k in ways.size():
		var way := ways[k].normalized()
		var hit := leaves.intersect_ray(middle + way * .3, -way)
		if hit.is_empty():
			continue
		var at: Vector3 = hit.position
		var out: Vector3 = hit.normal
		way = (way + out * signf(out.dot(way))).normalized()
		var lift := 0.0
		for j in 8:
			var under := leaves.intersect_ray(_facing(at, way, TAU * j / 8) * Vector3(r * .9, .1, 0), -way)
			if under:
				lift = maxf(lift, (under.position - at).dot(way) - r * .2)
		draw.call(k, at + way * lift, way)


# The frame of a flower: its y is where it looks.
static func _facing(at: Vector3, way: Vector3, yaw := 0.0) -> Transform3D:
	var side := way.cross(Vector3.BACK).normalized()
	return Transform3D(Basis(side, way, side.cross(way)) * Basis(Vector3.UP, yaw), at)


# Six petals in a cup, every second one a little further out. It leans the way its stem does.
func _tulip(b: Solids, stem: Vector3, tint: Color) -> void:
	var up := (Vector3.UP + Vector3(stem.x, 0, stem.z) * 4.0).normalized()
	b.frame = _facing(stem, up)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	# Reach and height in the middle of a petal, and the same between two.
	for layer: Vector4 in [Vector4(0, -.004, 0, -.004), Vector4(.0115, -.001, .0110, -.001), Vector4(.0170, .010, .0155, .010),
			Vector4(.0165, .024, .0145, .023), Vector4(.0125, .040, .0130, .030), Vector4(0, .008, 0, .008)]:
		var ring := PackedVector3Array()
		for i in 12:
			var r := layer.z if i % 2 else layer.x * (1.06 if i % 4 else .94)
			ring.push_back(Vector3(cos(TAU * i / 12) * r, layer.w if i % 2 else layer.y, -sin(TAU * i / 12) * r))
		rings.push_back(ring)
		tints.push_back(tint)
	var first := b._points.size()
	b.skin(rings, tints, Vector3.UP)
	for i in range(first, b._points.size()):      # paler towards the tips
		b._colors[i] = tint.darkened(.18).lerp(tint.lightened(.18), smoothstep(0.0, .036, (b._points[i] - stem).dot(up)))
	b.frame = Transform3D.IDENTITY


# Five round petals that curl up, and a button in the middle.
func _blossom(b: Solids, at: Vector3, way: Vector3, r: float, yaw: float, tint: Color) -> void:
	b.frame = _facing(at, way, yaw)
	var rings: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for i in 25:
		var a: float = TAU * (i / 5 + [0, .19, .38, .62, .81][i % 5]) / 5
		var reach: float = r * [.57, .90, 1.0, 1.0, .90][i % 5]
		rings[0].push_back(Vector3.DOWN * r * .12)
		rings[1].push_back(Vector3(cos(a), .24, -sin(a)) * reach)
		rings[2].push_back(Vector3.ZERO)
	var first := b._points.size()
	b.skin(rings, PackedColorArray([tint, tint, tint]), Vector3.UP)
	for i in range(first, b._points.size()):      # deeper towards the middle
		b._colors[i] = tint.darkened(.30).lerp(tint.lightened(.12), b._points[i].distance_to(at) / r)
	b.turn(Vector3.ZERO, Vector3.UP, [SOIL, Vector2(.31, .07) * r, Vector2(0, .22) * r], 8)
	b.frame = Transform3D.IDENTITY


# Three cups of five petals, one in the other. It is one skin that folds in and out again, so it has no gaps.
func _rose(b: Solids, at: Vector3, way: Vector3, r: float, yaw: float, tint: Color) -> void:
	b.frame = _facing(at, way, yaw)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	# How far out, how high, how deep the notch between two petals is, and which corner it is on.
	for layer: Vector4 in [Vector4(0, -.10, 0, 0), Vector4(1, .34, .17, 0), Vector4(.60, .22, .08, 0), Vector4(.68, .66, .17, 1),
			Vector4(.36, .52, .08, 1), Vector4(.40, .84, .20, 2), Vector4(0, .62, 0, 0)]:
		var ring := PackedVector3Array()
		for i in 15:
			var notch := layer.z if i % 3 == int(layer.w) else 0.0
			var reach := layer.x * (1.0 - notch)
			ring.push_back(Vector3(cos(TAU * i / 15) * reach, layer.y - notch * .4, -sin(TAU * i / 15) * reach) * r)
		rings.push_back(ring)
		tints.push_back(tint)
	var first := b._points.size()
	b.skin(rings, tints, Vector3.UP)
	var back := b.frame.affine_inverse()
	for i in range(first, b._points.size()):      # dark down between the petals
		var p := back * b._points[i] / r
		var deep := .34 + .95 * (1.0 - Vector2(p.x, p.z).length()) - p.y
		b._colors[i] = tint.lightened(.16).lerp(tint.darkened(.42), clampf(deep * 1.4, 0.0, 1.0))
	b.frame = Transform3D.IDENTITY


# --- bagels -----------------------------------------------------------------------------------------

func _bagels(w: float, trim: Color, pattern: int, deck: Transform3D, lights: Node3D) -> void:
	_shelf(.445, w - .53, trim, "painted_wood")
	_rail(w - .60)
	var count := maxi(2, floori((w - .6) / .285))
	var pitch := (w - .58) / count
	for i in count:
		var dice := (pattern >> i) & 7
		var radius := minf(pitch * .42, .097 + dice * .0026)
		var size := Basis.from_scale(Vector3.ONE * radius)
		var x := (i - (count - 1) * .5) * pitch
		var ware := "bagel %d %d" % [dice, i % 2]
		var draw := _bagel.bind(dice, i % 2 == 0)
		if i != posmod(pattern, count):
			var lean := Transform3D(Basis(Vector3.RIGHT, PI * .5 - .14 - .034 * dice), Vector3(x, .445 + radius * .975, .122))
			lean.basis *= Basis(Vector3.UP, 1.7 * i) * size
			_put(ware, draw, lean)
			_warm(lights, deck * lean, dice, 1.7 * i)
		if i % 2 == 0:
			_put("doily", _doily, _spot(x, 0, .125, .3 * i))
			var stack := 2 + dice % 3
			for j in stack:
				var last := j == stack - 1
				var lie := _spot(x + (.012 if last else .004 * (j % 2)), .0015 + (.345 + j * .67) * radius, .125)
				lie.basis = Basis(Vector3.RIGHT, .08 if last else 0.0) * Basis(Vector3.UP, 2.1 * j + i) * size
				_put(ware, draw, lie)
				if last:
					_warm(lights, deck * lie, dice, 2.1 * j + i)


# Lying flat, one metre in radius: every window has its own size. The top is baked brown, the waist stays pale.
func _bagel(dice: int, seeded: bool) -> Solids:
	var b := Solids.new()
	b.made = MADE_BAGEL
	b.turn(Vector3.ZERO, Vector3.UP, [CRUST, Vector2(.175, 0), Vector2(.30, -.25), Vector2(.54, -.335), Vector2(.72, -.315),
			Vector2(.85, -.245), Vector2(.935, -.145), Vector2(.98, -.030), Vector2(.985, .075), Vector2(.945, .180), Vector2(.865, .265),
			Vector2(.76, .318), Vector2(.64, .343), Vector2(.50, .338), Vector2(.36, .278), Vector2(.235, .160), Vector2(.175, 0)], 28)
	var brown := CRUST.lerp(Color("#b5632a"), .55 + .04 * dice)
	for i in b._points.size():
		var p := b._points[i]
		var a := atan2(p.z, p.x)
		b._points[i] = _by_hand(p, dice)
		b._colors[i] = CRUST.lerp(brown, smoothstep(-.02, .30, p.y) * (.80 + .20 * sin(4 * a + 2.0 * p.y))).darkened(.12 * smoothstep(.05, -.3, p.y))
	for k in 26 if seeded else 0:
		var r := .60 + .22 * sin(k * 5.1)
		var out := Vector3(cos(2.4 * k), 0, sin(2.4 * k))
		var up := (Vector3.UP + out * (r - .60) * 2.2).normalized()
		var side := up.cross(Vector3.BACK.rotated(Vector3.UP, k * 1.9)).normalized()
		b.frame = Transform3D(Basis(side * .052, up * .024, side.cross(up) * .031), out * r + Vector3.UP * (.340 - 1.25 * (r - .60) * (r - .60)))
		b.turn(Vector3.ZERO, Vector3.UP, [SEED, Vector2(1, 0), Vector2(.62, .75), Vector2(0, 1)], 6)
	b.frame = Transform3D.IDENTITY
	return b


# No bagel is quite round.
static func _by_hand(p: Vector3, dice: int) -> Vector3:
	var a := atan2(p.z, p.x)
	return p * Vector3(1.0 + .02 * sin(2 * a + dice), 1.0 + .05 * sin(3 * a + 1.0), 1.0 + .025 * sin(3 * a + 2.0))


# At night the lamp over the display draws a sickle of light along the back of the crust. It goes out with the block.
# Its corners lie on the seams of the bagel's own mesh, so the two never cut into each other.
func _warm(lights: Node3D, bagel: Transform3D, dice: int, yaw: float) -> void:
	var tint := CRUST.darkened(.43 + .026 * dice)
	var start := roundi((PI * 1.1 + yaw) / TAU * 28)
	var before := []
	for j in 12:
		var way := Vector3.RIGHT.rotated(Vector3.DOWN, TAU * (start + j) / 28)
		var wide := sin(PI * j / 11)
		var row := []
		for p: Vector2 in [Vector2(.865, .265).lerp(Vector2(.93, .196), wide), Vector2(.865, .265), Vector2(.865, .265).lerp(Vector2(.76, .318), wide)]:
			row.push_back(_by_hand(way * p.x + Vector3.UP * p.y, dice) + Vector3.UP * .010)
		if before:
			lights.highlight(bagel, before[0], before[1], row[1], row[0], tint)
			lights.highlight(bagel, before[1], before[2], row[2], row[1], tint)
		before = row


# Brass behind the bagels, so that they can lean.
func _rail(w: float) -> void:
	var b := Solids.new()
	b.made = MADE_RAIL
	b.turn(Vector3(-w * .5, .515, .084), Vector3.RIGHT, [GOLD, Vector2(0, -.026), Vector2(.008, -.023), Vector2(.0115, -.014),
			Vector2(.008, -.005), Vector2(.0065, 0), Vector2(.0065, w), Vector2(.008, w + .005), Vector2(.0115, w + .014),
			Vector2(.008, w + .023), Vector2(0, w + .026)], 12)
	var posts := maxi(2, roundi(w / .55) + 1)
	for i in posts:
		b.turn(Vector3((float(i) / (posts - 1) - .5) * (w - .04), .445, .084), Vector3.UP, [GOLD, Vector2(.016, 0), Vector2(.016, .003),
				Vector2(.007, .008), Vector2(.0052, .03), Vector2(.0052, .060), Vector2(.0095, .064), Vector2(.0095, .076),
				Vector2(.004, .081), Vector2(0, .082)], 12)
	b.stamp(_shown)


# Paper under a stack, with a scalloped edge.
func _doily() -> Solids:
	var b := Solids.new()
	b.made = MADE_DOILY
	var edge := PackedVector2Array()
	for i in 56:
		edge.push_back(Vector2.from_angle(TAU * i / 56) * (.120 + .007 * absf(sin(TAU * i / 8))))
	b.frame = _flat()
	_raise(b, edge, [CREAM, Vector2(0, .0002), Vector2(.0008, .0014), Vector2(INF, .0014)])
	b.frame = Transform3D.IDENTITY
	return b


# --- the school's paper boats -----------------------------------------------------------------------

# Cut from board and screwed to the wall of the wing, high enough for Oak Avenue to see them over the yard fence.
func boats(wall: Batch) -> void:
	var b := Solids.new()
	b.made = {SEA: "painted_wood", CREAM: "painted_wood", METAL: "steel"}
	_waves(b, 2.30, 0.0, .002, .018, SEA.darkened(.22))
	var hull := PackedVector2Array([Vector2(-.38, 0), Vector2(.38, 0), Vector2(.72, .36), Vector2(-.72, .36)])
	var sail := PackedVector2Array([Vector2(-.36, .34), Vector2(.36, .34), Vector2(0, .84)])
	for boat: Array in [[-1.3, 1.0, "e8b23a"], [1.55, 1.3, "e06754"], [4.35, 1.08, "3f6fa8"]]:
		var tint := Color(boat[2])
		var s: float = boat[1]
		b.made = {tint: "painted_wood", METAL: "steel"}
		b.frame = Transform3D(Basis.IDENTITY, Vector3(boat[0], 2.16, 0))
		# Folded paper: every facet is a piece of its own, and a dark board shows through the joints.
		var size := Transform2D.IDENTITY.scaled(Vector2.ONE * s)
		_plaque(b, _rounded(size * hull, .014), .016, .026, .002, tint.darkened(.5))
		_plaque(b, _rounded(size * sail, .014), .012, .021, .002, tint.darkened(.5))
		for facet: Array in [[Vector2(-.36, .34), Vector2(0, .34), Vector2(0, .84), tint.lightened(.3), .016, .029],
				[Vector2(0, .34), Vector2(.36, .34), Vector2(0, .84), tint.darkened(.18), .016, .029],
				[Vector2(-.72, .36), Vector2(-.38, 0), Vector2(0, .36), tint.lightened(.10), .022, .036],
				[Vector2(-.38, 0), Vector2(.38, 0), Vector2(0, .36), tint, .022, .036],
				[Vector2(.38, 0), Vector2(.72, .36), Vector2(0, .36), tint.darkened(.12), .022, .036]]:
			var middle: Vector2 = (facet[0] + facet[1] + facet[2]) / 3.0
			var corners := PackedVector2Array()
			for k in 3:
				corners.push_back(facet[k] * s + (middle * s - facet[k] * s).normalized() * .009)
			_plaque(b, _rounded(corners, .011), facet[4], facet[5], .004, facet[3])
		for screw: Vector2 in [Vector2(-.52, .28), Vector2(.52, .28), Vector2(0, .20)]:
			_screw(b, Vector3(screw.x * s, screw.y * s, .036))
	b.made = {SEA: "painted_wood", CREAM: "painted_wood", METAL: "steel"}
	b.frame = Transform3D.IDENTITY
	_waves(b, 2.215, 1.7, .036, .052, SEA)
	b.stamp(wall)


# A long board with waves along the top and a line of foam.
func _waves(b: Solids, y: float, phase: float, from: float, to: float, tint: Color) -> void:
	var outline := PackedVector2Array()
	var steps := 200
	for i in steps + 1:
		outline.push_back(Vector2(-2.6 + 8.17 * i / steps, 1.86))
	for i in range(steps, -1, -1):
		var x := -2.6 + 8.17 * i / steps
		var a := x * TAU / .95 + phase
		outline.push_back(Vector2(x, y + .045 * sin(a) + .016 * sin(2 * a + .9)))
	_plaque(b, outline, from, to, .004, tint)
	var n := outline.size()
	for i in range(steps + 2, n - 2):
		var p := Vector3(outline[i].x, outline[i].y - .010, to + .0006)
		var q := Vector3(outline[i + 1].x, outline[i + 1].y - .010, to + .0006)
		var low := Vector3.DOWN * .028
		b.face(q + low, p + low, p, tint.lightened(.55), q)
	for i in 6:
		_screw(b, Vector3(-2.35 + 1.534 * i, 1.94, to))


func _screw(b: Solids, at: Vector3) -> void:
	b.turn(at, Vector3.BACK, [METAL.lightened(.2), Vector2(.013, 0), Vector2(.0115, .003), Vector2(.006, .0048), Vector2(0, .005)], 10)
