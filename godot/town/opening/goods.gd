extends RefCounted
## What the supermarket sells: packs for the shelves and the cold wall, fruit, the shopping on the belt, paper bags and
## magazines. The store is in grocery.gd, its tills are in checkout.gd.
##
## An article is drawn once, as a mould that stands on the origin with its front towards z, and copied from then on. Its
## shape and a picture say what is in it. The only words are those on the shopping and on the covers.

const Solids := preload("res://town/exteriors/solids.gd")
const Till := preload("res://town/grocer/register.gd")      # ink(), oval(), slab() and sheet() are for every shop

const INK := Color("251c30")
const CREAM := Color("fff2c4")
const BRICK := Color("b62e38")
const RED := Color("e44335")
const GOLD := Color("ffbd45")
const BLUE := Color("4a88c0")
const TEAL := Color("327270")
const MINT := Color("99daab")
const INDIGO := Color("243f86")
const WALNUT := Color("73403d")
const PLUM := Color("994d91")
const GREEN := Color("8aba50")
const PINK := Color("ffa8a0")
const RIM := Color("b6dedd")
const STEEL := Color("768aab")
const STOCK := [BRICK, BLUE, GOLD, TEAL, PLUM, RED, GREEN]
# Fruit and vegetables.
const PEAR := Color("97bd43")
const ORANGE := Color("fc903a")
const AUBERGINE := Color("85344d")
const PEPPER := Color("7ba658")
# On the belt and in the bags.
const TIN := Color("efc97b")
const LID := Color("dfa853")
const GLASS := Color("205537")
const LIP := Color("f6d28a")
const PAGES := Color("e3ccad")
const CRUST := Color("d8a563")

# What each colour is painted on (docs/materials.md). Print on card first, then what comes in glass, plastic or paper.
const MADE := {INK: "card", CREAM: "card", BRICK: "card", RED: "card", GOLD: "card", BLUE: "card", TEAL: "card", MINT: "card",
		INDIGO: "card", WALNUT: "card", PLUM: "card", GREEN: "card", PINK: "card", ORANGE: "card", TIN: "card", RIM: "steel",
		STEEL: "steel", LID: "steel", PAGES: "paper"}
const MADE_GLASS := {GOLD: "glass", PLUM: "glass", GLASS: "glass", BRICK: "painted_metal", CREAM: "paper", INK: "paper"}
const MADE_PLASTIC := {RED: "plastic", CREAM: "plastic", BRICK: "plastic", BLUE: "plastic", GOLD: "plastic", TEAL: "plastic",
		PLUM: "plastic", GREEN: "plastic"}
const MADE_PAPER := {TEAL: "paper", CREAM: "paper", CRUST: "paper", Color("bd804b"): "paper", LIP: "paper", WALNUT: "paper"}
const MADE_FRUIT := {PEAR: "wax", RED: "wax", ORANGE: "food", AUBERGINE: "plastic", PEPPER: "wax", GOLD: "food", CREAM: "food",
		WALNUT: "bark", INK: "food"}
const MADE_BREAD := {GOLD: "bread", CRUST: "bread", CREAM: "bread"}

const PLY := .0002       # metres between one colour of a print and the next
const ROUND := -1.0
const ALL := -2.0

var b := Solids.new()                   # where the pen is, and where copies go
var _moulds := {}
var _press := Transform2D.IDENTITY      # a picture fills a square of two by two units round this point
var _ply := PLY
var _strip := 0.0                       # round things: as wide as one of their flat sides
var _folds := PackedFloat32Array()      # bags: the heights where the front bends


# Copy an article, or draw it if this is the first one. Nobody sees what it stands on, nor its back: `back` is how far
# round one can look, as a cosine. ROUND is all the way round, ALL is from below too.
func put(kind: String, at: Transform3D, draw: Callable, back := -.5) -> void:
	if not _moulds.has(kind):
		var shelf := b
		b = Solids.new()
		b.made = MADE
		_ply = PLY
		draw.call()
		_moulds[kind] = _seen(b, back)
		b = shelf
	(_moulds[kind] as Solids).stamp(b, at)


static func _seen(raw: Solids, back: float) -> Solids:
	var out := Solids.new()
	var place := {}
	if raw._own:
		raw._own.resize(raw._points.size() * 4)
	for i in range(0, raw._indices.size(), 3):
		var a := raw._points[raw._indices[i]]
		var away := (raw._points[raw._indices[i + 2]] - a).cross(raw._points[raw._indices[i + 1]] - a).normalized()
		if back > ALL and away.y < -.6 or back > ROUND and away.y < .5 and away.z < back * Vector2(away.x, away.z).length():
			continue
		for k in 3:
			var old := raw._indices[i + k]
			if not place.has(old):
				place[old] = out._points.size()
				out._points.push_back(raw._points[old])
				out._normals.push_back(raw._normals[old])
				out._colors.push_back(raw._colors[old])
				if raw._own:
					out._own.append_array(raw._own.slice(old * 4, old * 4 + 4))
			out._indices.push_back(place[old])
	return out


# --- printing ---------------------------------------------------------------------------------------

func _print(shape: PackedVector2Array, tint: Color) -> void:
	_lay(_press * shape, tint)
	_ply += PLY


# On a round pack every strip of the print lies on one flat side, on a bag it bends where the bag does. So no colour
# sinks into the paper.
func _lay(shape: PackedVector2Array, tint: Color) -> void:
	var pieces: Array[PackedVector2Array] = [shape]
	if _strip > 0.0:
		var from := INF
		var to := -INF
		for p in shape:
			from = minf(from, p.x)
			to = maxf(to, p.x)
		pieces = []
		for k in range(floori(from / _strip + .001), ceili(to / _strip - .001)):
			pieces.append_array(Geometry2D.intersect_polygons(shape, _area(k * _strip, -9, (k + 1) * _strip, 9)))
	elif _folds:
		pieces = []
		for k in _folds.size() - 1:
			pieces.append_array(Geometry2D.intersect_polygons(shape, _area(-9, _folds[k], 9, _folds[k + 1])))
	for piece in pieces:
		Till.ink(b, piece, _ply, tint)


static func _area(left: float, low: float, right: float, high: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(left, low), Vector2(right, low), Vector2(right, high), Vector2(left, high)])


func _spot(x: float, y: float, w: float, h: float, tint: Color, tilt := 0.0, sides := 14) -> void:
	_print(Till.oval(x, y, w, h, tilt, sides), tint)


func _bar(x: float, y: float, w: float, h: float, tint: Color, tilt := 0.0, steps := 2) -> void:
	_print(Transform2D(tilt, Vector2(x, y)) * Solids.plate(Vector2(w, h), minf(w, h) * .498, steps), tint)


func _star(x: float, y: float, outer: float, inner: float, points: int, tint: Color, tilt := 0.0, squash := 1.0) -> void:
	var shape := PackedVector2Array()
	for i in points * 2:
		shape.append(Vector2(x, y) + Vector2.from_angle(tilt + PI * .5 + PI * i / points) * (inner if i % 2 else outer) * Vector2(1, squash))
	_print(shape, tint)


# A line that bends.
func _arc(x: float, y: float, r: float, width: float, from: float, to: float, tint: Color, steps := 6, squash := 1.0) -> void:
	var shape := PackedVector2Array()
	for side: float in [.5, -.5]:
		for i in steps + 1:
			var a := lerpf(from, to, float(i if side > 0.0 else steps - i) / steps)
			shape.append(Vector2(x, y) + Vector2.from_angle(a) * (r + side * width) * Vector2(1, squash))
	_print(shape, tint)


# A stroke from point to point with flat ends.
func _line(a: Vector2, c: Vector2, width: float, tint: Color) -> void:
	var side := (c - a).normalized().orthogonal() * width * .5
	_print(PackedVector2Array([a + side, a - side, c - side, c + side]), tint)


# Words that follow a round pack too.
func _type(words: String, x: float, y: float, width: float, height: float, tint: Color) -> void:
	var text := TextMesh.new()
	text.font = ThemeDB.fallback_font
	text.font_size = 64
	text.curve_step = 1.5
	text.depth = 0
	text.text = words
	var bounds := text.get_aabb()
	var size := minf(width / bounds.size.x, height / bounds.size.y)
	var middle := Vector2(bounds.get_center().x, bounds.get_center().y)
	var corners := text.get_faces()
	for i in range(0, corners.size(), 3):
		var piece := PackedVector2Array()
		for k in 3:
			piece.append(Vector2(x, y) + (Vector2(corners[i + k].x, corners[i + k].y) - middle) * size)
		_lay(piece, tint)
	_ply += PLY


# Print round a thing with so many flat sides. `lean`: how much its radius grows with every metre of height.
func _around(r: float, sides: int, axis: Vector3, draw: Callable, lean := 0.0) -> void:
	var first := b._points.size()
	var step := TAU / sides
	_strip = r * step
	_ply = PLY * 2.0
	draw.call()
	_strip = 0.0
	for i in range(first, b._points.size()):
		var p := b._points[i]
		var a := p.x / r
		var k := floorf(a / step + .0005)
		var from := Vector3(sin(k * step), 0, cos(k * step))
		var to := Vector3(sin((k + 1.0) * step), 0, cos((k + 1.0) * step))
		b._points[i] = axis + from.lerp(to, a / step - k) * (r + lean * p.y) + (from + to).normalized() * p.z + Vector3.UP * p.y
		b._normals[i] = Vector3(sin(a), -lean, cos(a)).normalized()


# Every pack is laid out alike: a plate for the name on top, a picture on a light disc and a lighter wave round its foot.
# `wide` is the paper, `w` what one sees of it from the front. It starts at the height `low`.
func _front(w: float, h: float, tint: Color, food: String, wide := 0.0, low := 0.0) -> void:
	wide = maxf(wide, w) * .5
	_press = Transform2D(0, Vector2(0, low))
	var wave := PackedVector2Array([Vector2(-wide, 0), Vector2(wide, 0)])
	for i in 13:
		var x := wide * (1.0 - i / 6.0)
		wave.append(Vector2(x, h * (.35 + .055 * sin(x * 34.0 - .6))))
	_print(wave, tint.lightened(.2))
	_print(_area(-wide, h * .035, wide, h * .085), INK)
	var r := minf(w * .4, h * .29)
	_press = Transform2D(0, Vector2(r, r), 0, Vector2(0, low + h * .41))
	if _strip == 0.0:
		_spot(.07, -.09, 1, 1, tint.darkened(.3), 0, 20)
	_spot(0, 0, 1, 1, CREAM, 0, 20)
	_picture(food, tint)
	_press = Transform2D(.05, Vector2(0, low + h * .845))
	_print(Solids.plate(Vector2(w * .84, h * .19), .011, 2), CREAM)
	_bar(0, h * .018, w * .6, h * .07, BRICK if tint != BRICK else INK, 0, 1)
	_bar(0, -h * .052, w * .36, h * .025, INK, 0, 1)
	_press = Transform2D.IDENTITY


func _picture(food: String, tint: Color) -> void:
	match food:
		"tomato":
			_spot(0, -.12, .7, .62, RED, 0, 16)
			_spot(-.3, .1, .2, .11, RED.lightened(.4), .6, 8)
			_star(0, .4, .46, .15, 5, GREEN.darkened(.15), .2, .6)
			_bar(.04, .56, .1, .3, GREEN.darkened(.35), -.25, 1)
		"spaghetti":
			_spot(0, 0, .8, .8, CREAM.darkened(.12), 0, 16)
			_spot(0, 0, .66, .6, GOLD)
			for i in 3:
				_arc(0, -.04, .2 + .15 * i, .05, .6 + i * 1.7, 4.2 + i * 1.7, GOLD.darkened(.28), 6)
			_spot(.02, .08, .3, .24, RED, .2, 10)
			_spot(-.06, .16, .1, .06, RED.lightened(.4), .4, 6)
		"honey":
			for i in 4:
				var at := Vector2([-.3, .3, 0, 0][i], [.2, .2, -.32, .72][i])
				_spot(at.x, at.y, .33, .33, GOLD.darkened(.25), PI / 6, 6)
				_spot(at.x, at.y, .24, .24, GOLD if i != 1 else CREAM, PI / 6, 6)
			_spot(-.3, -.42, .12, .17, GOLD.darkened(.1), 0, 8)
		"cup":
			_spot(-.04, -.52, .78, .15, tint.darkened(.35), 0, 12)
			_arc(.44, -.08, .2, .1, -PI * .5, PI * .5, BRICK, 5)
			_print(Till.oval(-.08, .1, .54, .66, 0, 10, PI, TAU), BRICK)
			_spot(-.08, .1, .54, .14, WALNUT.darkened(.35), 0, 12)
			for i in 2:
				_arc(-.24 + i * .3, .42, .14, .07, PI * .5, PI * 1.5, INK.lightened(.45), 4)
				_arc(-.24 + i * .3, .7, .14, .07, -PI * .5, PI * .5, INK.lightened(.45), 4)
		"grapes":
			_bar(.06, .62, .09, .4, WALNUT, -.3, 1)
			for i in 9:
				var row: int = [0, 0, 0, 0, 1, 1, 1, 2, 2][i]
				var at := Vector2([-.51, -.17, .17, .51, -.34, 0, .34, -.17, .17][i], .3 - row * .33)
				_spot(at.x, at.y, .21, .21, PLUM.darkened(.12 * (i % 3)), 0, 8)
			_spot(0, -.68, .2, .2, PLUM, 0, 8)
		"peas":
			_spot(0, 0, .9, .4, GREEN.darkened(.35), .4, 14)
			_spot(-.02, .05, .74, .23, GREEN.darkened(.6), .4, 12)
			for i in 4:
				var at := Vector2.from_angle(.4) * (i - 1.5) * .36
				_spot(at.x, at.y + .03, .18, .18, GREEN.lightened(.2), 0, 10)
		"cocoa balls", "flakes", "hoops", "stars":
			_spot(0, -.62, .4, .09, tint.darkened(.45), 0, 8)
			_print(Till.oval(0, 0, .76, .66, 0, 12, PI, TAU), tint.darkened(.15) if tint != GOLD else BLUE)
			_spot(0, .02, .76, .2, CREAM.darkened(.1), 0, 14)
			for i in 6:
				var at := Vector2([-.45, .42, -.18, .16, -.02, .3][i], [.1, .08, .02, .0, .26, .27][i])
				if food == "cocoa balls":
					_spot(at.x, at.y + .04, .16, .16, WALNUT.darkened(.1 * (i % 3)), 0, 8)
				elif food == "flakes":
					_spot(at.x, at.y + .04, .2, .12, GOLD.darkened(.12 * (i % 3)), i * 1.1, 6)
				elif food == "hoops":
					_spot(at.x, at.y + .04, .18, .16, GOLD.darkened(.15 * (i % 2)), 0, 8)
					_spot(at.x, at.y + .04, .07, .06, WALNUT, 0, 6)
				else:
					_star(at.x, at.y + .05, .2, .1, 5, [GOLD, PINK, MINT][i % 3], i * .5)
		"muesli", "oats":
			_line(Vector2(-.1, -.85), Vector2(.08, .5), .07, GOLD.darkened(.35))
			for i in 7:
				var side := -1.0 if i % 2 else 1.0
				_spot(.02 + side * .17 * float(i < 6), -.32 + .17 * i + .06, .105, .21, GOLD.darkened(.1 if i % 2 else 0.0), -side * .5 * float(i < 6), 8)
		"cocoa":
			_arc(.46, -.18, .2, .11, -PI * .5, PI * .5, BLUE, 5)
			_print(Solids.plate(Vector2(1.0, .94), .14, 2) * Transform2D(0, Vector2(.08, .22)), BLUE)
			_spot(-.08, .25, .5, .14, WALNUT.darkened(.2), 0, 12)
			_bar(-.2, .3, .22, .17, CREAM, .3, 1)
			_bar(.12, .27, .2, .16, CREAM, -.2, 1)
			for i in 2:
				_arc(-.24 + i * .34, .55, .12, .07, PI * .5, PI * 1.5, INK.lightened(.45), 3)
				_arc(-.24 + i * .34, .79, .12, .07, -PI * .5, PI * .5, INK.lightened(.45), 3)
		"cone":
			_print(PackedVector2Array([Vector2(-.36, -.02), Vector2(0, -.95), Vector2(.36, -.02)]), GOLD.darkened(.12))
			_line(Vector2(-.2, -.1), Vector2(.1, -.68), .05, GOLD.darkened(.4))
			_line(Vector2(.2, -.1), Vector2(-.1, -.68), .05, GOLD.darkened(.4))
			_spot(-.22, .12, .3, .28, PINK, 0, 10)
			_spot(.22, .12, .3, .28, MINT, 0, 10)
			_spot(0, .46, .32, .3, CREAM.darkened(.12), 0, 10)
			_spot(.02, .82, .1, .1, RED, 0, 7)
		"strawberry":
			_print(PackedVector2Array([Vector2(0, -.82), Vector2(.36, -.44), Vector2(.62, .06), Vector2(.52, .36), Vector2(.2, .46),
					Vector2(-.2, .46), Vector2(-.52, .36), Vector2(-.62, .06), Vector2(-.36, -.44)]), RED)
			for at: Vector2 in [Vector2(-.28, .1), Vector2(.28, .1), Vector2(0, -.12), Vector2(0, -.5)]:
				_spot(at.x, at.y, .05, .08, GOLD, 0, 4)
			_star(0, .5, .46, .18, 5, GREEN.darkened(.2), .3, .55)
		"slice":
			_spot(0, 0, .86, .86, tint, 0, 16)
			_spot(0, 0, .74, .74, CREAM, 0, 14)
			for i in 6:
				var a := TAU * (i + .5) / 6
				_print(PackedVector2Array([Vector2.from_angle(a) * .1, Vector2.from_angle(a - .42) * .64, Vector2.from_angle(a) * .69,
						Vector2.from_angle(a + .42) * .64]), tint.lightened(.18))
		"snowflake":
			for i in 3:
				var way := Vector2.from_angle(PI * (i / 3.0 + .5))
				_line(way * .9, way * -.9, .13, tint)
				for end: float in [-1.0, 1.0]:
					for side: float in [-.8, .8]:
						_line(way * end * .42, way * end * .42 + (way * end).rotated(side) * .36, .11, tint)
		"cow":
			_spot(-.44, .2, .42, .36, INDIGO, .4, 9)
			_spot(.42, .42, .3, .2, INDIGO, -.5, 8)
			_spot(.3, -.42, .46, .28, INDIGO, .3, 9)


# --- packs for the shelves ---------------------------------------------------------------------------

# Two aisles, seven colours, fourteen things to eat. `kind` is the aisle, the packs of a colour are all alike.
func pack(kind: int, colour: int, h: float, at: Transform3D) -> void:
	var sort: String = [["tin", "box", "jar", "bag", "bottle", "squeeze", "tin"], ["box", "box", "box", "bag", "box", "drum", "drum"]][kind][colour]
	var food: String = [["tomato", "spaghetti", "honey", "cup", "grapes", "tomato", "peas"],
			["cocoa balls", "flakes", "hoops", "muesli", "stars", "cocoa", "oats"]][kind][colour]
	put("%s %s %.3f" % [sort, food, h], at, Callable(self, "_" + sort).bind(h, STOCK[colour], food))


# A carton with its lid tucked in.
func _box(h: float, tint: Color, food: String) -> void:
	b.edge = .004
	b.box(Vector3(0, h * .5, -.1525), Vector3(.204, h, .305), tint)
	b.edge = 0.0
	_flap(Vector3(0, h, 0), .196, tint)
	_front(.196, h, tint, food)


# The edge of the lid on top of a carton, and the half-moon where a thumb opens it.
func _flap(at: Vector3, w: float, tint: Color) -> void:
	var home := b.frame
	b.frame = home * Transform3D(Basis(Vector3.RIGHT, -PI * .5), at)
	Till.ink(b, _area(-w * .5, .016, w * .5, .0185), .0003, tint.darkened(.45))
	Till.ink(b, Till.oval(0, .0185, .017, .012, 0, 8, 0, PI), .0003, tint.darkened(.3))
	b.frame = home


func _tin(h: float, tint: Color, food: String) -> void:
	const R := .097
	var axis := Vector3(0, 0, -R)
	b.turn(axis, Vector3.UP, [RIM, Vector2(R, 0), Vector2(R, .007), Vector2(R - .003, .011), tint, Vector2(R - .003, h - .012), RIM,
			Vector2(R, h - .009), Vector2(R - .002, h), Vector2(R - .009, h - .006), Vector2(0, h - .006)], 20)
	_around(R - .003, 20, axis, _front.bind(.168, h - .026, tint, food, .28, .0125))


# A cardboard tube with a lid that is wider than itself.
func _drum(h: float, tint: Color, food: String) -> void:
	const R := .094
	var axis := Vector3(0, 0, -R - .003)
	b.turn(axis, Vector3.UP, [tint, Vector2(R, 0), Vector2(R, h - .034), CREAM, Vector2(R + .003, h - .034), Vector2(R + .003, h - .005),
			Vector2(R - .002, h), Vector2(R - .011, h - .004), Vector2(0, h - .004)], 20)
	_around(R, 20, axis, _front.bind(.166, h - .036, tint, food, .28))


func _jar(h: float, tint: Color, food: String) -> void:
	const R := .089
	var axis := Vector3(0, 0, -R)
	b.made = MADE_GLASS
	b.turn(axis, Vector3.UP, [tint, Vector2(R - .008, 0), Vector2(R, .011), Vector2(R, h * .64), Vector2(R - .006, h * .72),
			Vector2(R - .024, h * .79), BRICK, Vector2(R - .012, h * .795), Vector2(R - .011, h - .008), Vector2(R - .017, h), Vector2(0, h)], 20)
	b.made = MADE
	_around(R, 20, axis, func() -> void:
		var middle := h * .35
		_press = Transform2D(0, Vector2(0, middle))
		_print(Solids.plate(Vector2(.166, h * .52), .016, 3), BRICK)
		_print(Solids.plate(Vector2(.156, h * .52 - .01), .012, 3), CREAM)
		_bar(0, -h * .19, .09, h * .042, BRICK, 0, 1)
		_press = Transform2D(0, Vector2(h * .19, h * .19), 0, Vector2(0, middle + h * .045))
		_picture(food, tint))


func _bottle(h: float, tint: Color, food: String) -> void:
	const R := .078
	var axis := Vector3(0, 0, -R)
	b.made = MADE_GLASS
	b.turn(axis, Vector3.UP, [tint, Vector2(R - .006, 0), Vector2(R, .008), Vector2(R, h * .52), Vector2(R - .007, h * .6), Vector2(.044, h * .72),
			Vector2(.028, h * .81), Vector2(.024, h * .88), GOLD, Vector2(.03, h * .885), Vector2(.029, h - .004), Vector2(0, h)], 16)
	b.made = MADE
	_around(R, 16, axis, func() -> void:
		_press = Transform2D(0, Vector2(0, h * .28))
		_print(Solids.plate(Vector2(.2, h * .44), .008, 1), CREAM)
		_bar(0, -h * .165, .1, h * .045, BRICK, 0, 1)
		_press = Transform2D(0, Vector2(h * .15, h * .15), 0, Vector2(0, h * .315))
		_picture(food, tint))


# Ketchup: a waist to hold it by and a spout on top.
func _squeeze(h: float, tint: Color, food: String) -> void:
	const R := .076
	var axis := Vector3(0, 0, -R)
	b.made = MADE_PLASTIC
	b.turn(axis, Vector3.UP, [tint, Vector2(R - .007, 0), Vector2(R, .008), Vector2(R, h * .5), Vector2(R - .009, h * .57), Vector2(R - .007, h * .64),
			Vector2(.034, h * .79), CREAM, Vector2(.041, h * .79), Vector2(.041, h * .85), Vector2(.028, h * .875), Vector2(.012, h * .97), Vector2(0, h)], 16)
	b.made = MADE
	_around(R, 16, axis, func() -> void:
		_press = Transform2D(0, Vector2(0, h * .27))
		_print(Solids.plate(Vector2(.15, h * .42), h * .1, 3), CREAM)
		_bar(0, -h * .125, .085, h * .045, BRICK, 0, 1)
		_press = Transform2D(0, Vector2(h * .135, h * .135), 0, Vector2(0, h * .315))
		_picture(food, tint))


# A paper bag that is folded flat at the top.
func _bag(h: float, tint: Color, food: String) -> void:
	b.made = MADE_PAPER
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	_folds = PackedFloat32Array()
	var out := PackedFloat32Array()
	for cut: Vector3 in [Vector3(.089, .059, 0), Vector3(.097, .068, .04), Vector3(.098, .066, .5), Vector3(.096, .042, .76), Vector3(.095, .008, .895), Vector3(.095, .005, 1)]:
		var ring := PackedVector3Array()
		for p in Solids.plate(Vector2(cut.x, cut.y) * 2.0, minf(.028, cut.y * .96), 3):
			ring.append(Vector3(p.x, h * cut.z, -p.y - .072))
		rings.append(ring)
		tints.append(tint)
		_folds.append(h * cut.z)
		out.append(cut.y - .072)
	b.skin(rings, tints, Vector3.UP)
	b.made = MADE
	var first := b._points.size()
	_front(.142, h * .86, tint, food)
	_press = Transform2D.IDENTITY
	for i in 3:
		_print(_area(-.09, h * (.915 + i * .026), .09, h * (.925 + i * .026)), tint.darkened(.3))
	# Bring the print onto the front of the bag, which bulges.
	for i in range(first, b._points.size()):
		var p := b._points[i]
		var k := clampi(_folds.bsearch(p.y - .00001) - 1, 0, _folds.size() - 2)
		b._points[i].z += lerpf(out[k], out[k + 1], clampf((p.y - _folds[k]) / (_folds[k + 1] - _folds[k]), 0, 1))
		b._normals[i] = Vector3(0, out[k] - out[k + 1], _folds[k + 1] - _folds[k]).normalized()
	_folds = PackedFloat32Array()


# --- the cold wall ----------------------------------------------------------------------------------

# One place on a shelf, .257 m wide. The six sorts are those on the headings.
func chilled(bay: int, colour: int, h: float, at: Transform3D) -> void:
	var tint: Color = STOCK[colour]
	var kind := "cold %d %d %.3f" % [bay, colour, h]
	match bay:
		0:
			for side: float in [-.064, .064]:
				put(kind, at.translated_local(Vector3(side, 0, 0)), _milk.bind(h, tint))
		1:
			for side: float in [-.063, .063]:
				put(kind, at.translated_local(Vector3(side, 0, 0)), _juice.bind(h, tint))
		2:
			var count := roundi(h / .077)
			for i in count:
				put(kind, at * Transform3D(Basis(Vector3.UP, .035 * sin(i * 2.6 + colour)), Vector3(.004 * sin(i * 4.1), i * h / count, 0)), _butter.bind(h / count, tint))
		3:
			for i in 4:
				put(kind, at.translated_local(Vector3((i % 2 - .5) * .126, i / 2 * h * .46, 0)), _yogurt.bind(h * .46, tint))
		4:
			for i in 2:
				put(kind, at * Transform3D(Basis(Vector3.UP, .12 * sin(i * 3.0 + colour)), Vector3(0, i * h * .5, 0)), _ice_cream.bind(h * .5, tint))
		_:
			put(kind, at, _frozen.bind(h, tint))


# A carton whose top is folded to a gable. The patches are a cow's.
func _milk(h: float, tint: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray([tint, tint, tint, tint, tint])
	for step: Vector2 in [Vector2(.058, 0), Vector2(.058, h - .062), Vector2(.0035, h - .02), Vector2(.0035, h), Vector2(0, h)]:
		var ring := PackedVector3Array()
		for p in Solids.plate(Vector2(.116, .116), .005, 1):
			ring.append(Vector3(p.x, step.y, clampf(-p.y, -step.x, step.x) - .058))
		rings.append(ring)
	b.skin(rings, tints, Vector3.UP)
	var body := h - .062
	_press = Transform2D.IDENTITY
	_print(_area(-.053, body * .2, .053, body * .86), CREAM)
	_press = Transform2D(0, Vector2(.052, .052), 0, Vector2(0, body * .62))
	_picture("cow", tint)
	_press = Transform2D.IDENTITY
	_bar(0, body * .3, .07, .014, INDIGO, 0, 1)
	_print(_area(-.053, body * .06, .053, body * .1), tint.lightened(.35))


func _juice(h: float, tint: Color) -> void:
	const R := .058
	var axis := Vector3(0, 0, -R)
	b.made = MADE_PLASTIC
	b.turn(axis, Vector3.UP, [CREAM, Vector2(R - .004, 0), Vector2(R, .008), Vector2(R, h * .56), Vector2(R - .007, h * .66), Vector2(.026, h * .82),
			tint, Vector2(.029, h * .83), Vector2(.028, h * .95), Vector2(0, h * .965)], 12)
	b.made = MADE
	_around(R, 12, axis, func() -> void:
		_press = Transform2D.IDENTITY
		_print(_area(-.09, h * .1, .09, h * .5), tint)
		_press = Transform2D(0, Vector2(h * .15, h * .15), 0, Vector2(0, h * .33))
		_spot(0, 0, 1, 1, CREAM, 0, 12)
		_picture("slice", tint)
		_press = Transform2D(0, Vector2(0, h * .135))
		_bar(0, 0, .06, .012, INDIGO, 0, 1))


func _butter(h: float, tint: Color) -> void:
	b.edge = .005
	b.box(Vector3(0, h * .5, -.07), Vector3(.24, h - .001, .14), tint)
	b.edge = 0.0
	_press = Transform2D(0, Vector2(0, h * .5))
	_print(Solids.plate(Vector2(.21, h * .68), h * .33, 3), CREAM)
	_bar(.03, h * .06, .11, h * .19, INDIGO, 0, 1)
	_bar(.02, -h * .15, .07, h * .08, INDIGO, 0, 1)
	# A pat on a plate.
	_press = Transform2D(0, Vector2(h * .3, h * .3), 0, Vector2(-.068, h * .49))
	_spot(0, -.5, .95, .24, BLUE, 0, 8)
	_print(PackedVector2Array([Vector2(-.6, -.45), Vector2(.3, -.6), Vector2(.3, .05), Vector2(-.6, .2)]), GOLD)
	_print(PackedVector2Array([Vector2(.3, -.6), Vector2(.7, -.35), Vector2(.7, .25), Vector2(.3, .05)]), GOLD.darkened(.25))
	_print(PackedVector2Array([Vector2(-.6, .2), Vector2(.3, .05), Vector2(.7, .25), Vector2(-.2, .4)]), GOLD.lightened(.45))


func _yogurt(h: float, tint: Color) -> void:
	const R := .046
	var axis := Vector3(0, 0, -.061)
	b.made = MADE_PLASTIC
	b.turn(axis, Vector3.UP, [CREAM, Vector2(R, 0), Vector2(R + .011, h - .009), tint, Vector2(.0615, h - .007), Vector2(.0615, h - .003),
			Vector2(.056, h), Vector2(0, h)], 12)
	b.made = MADE
	_around(R, 12, axis, func() -> void:
		_press = Transform2D.IDENTITY
		_print(_area(-.072, h * .12, .072, h * .34), tint)
		_press = Transform2D(0, Vector2(h * .28, h * .28), 0, Vector2(0, h * .56))
		_picture("strawberry", tint), .011 / (h - .009))


func _ice_cream(h: float, tint: Color) -> void:
	const R := .1
	var axis := Vector3(0, 0, -.115)
	b.turn(axis, Vector3.UP, [tint, Vector2(R, 0), Vector2(R + .01, h - .024), CREAM, Vector2(.115, h - .024), Vector2(.114, h - .004),
			Vector2(.108, h), Vector2(0, h - .002)], 16)
	_around(R, 16, axis, func() -> void:
		_press = Transform2D.IDENTITY
		_print(_area(-.158, h * .06, .158, h * .2), tint.lightened(.3))
		_press = Transform2D(0, Vector2(h * .36, h * .36), 0, Vector2(0, h * .42))
		_spot(0, 0, 1, 1, CREAM, 0, 16)
		_picture("cone", tint), .01 / (h - .024))


# Flat boxes, one behind the other. The first one shows its face.
func _frozen(h: float, tint: Color) -> void:
	b.edge = .004
	for i in 3:
		b.box(Vector3(0, h * .5 - .001 * i, -.027 - .056 * i), Vector3(.25, h - .002 * i, .052), CREAM if i == 0 else CREAM.darkened(.08))
	b.edge = 0.0
	_press = Transform2D.IDENTITY
	var drift := PackedVector2Array([Vector2(-.121, .004), Vector2(.121, .004)])
	for i in 11:
		drift.append(Vector2(.121 - i * .0242, h * (.6 + .05 * sin(i * 1.3))))
	_print(drift, tint)
	_press = Transform2D(0, Vector2(h * .23, h * .23), 0, Vector2(-.02, h * .33))
	_spot(0, 0, 1.14, 1.14, CREAM, 0, 18)
	_picture("snowflake", tint)
	_press = Transform2D(0, Vector2(0, h * .82))
	_bar(0, h * .03, .16, h * .085, INDIGO, 0, 1)
	_bar(0, -h * .06, .1, h * .035, tint, 0, 1)


# --- fruit and vegetables ---------------------------------------------------------------------------

# A tray full of one sort. `at` is the middle of its floor.
func heap(sort: String, at: Transform3D) -> void:
	match sort:
		"pears":
			_pile(at, sort, _pear, .62)
		"apples":
			_pile(at, sort, _apple.bind(RED), .3)
		"green apples":
			_pile(at, sort, _apple.bind(PEAR), .3)
		"oranges":
			_pile(at, sort, _orange, 1.1)
		"peppers":
			_pile(at, sort, _pepper, .4)
		"lemons":
			_pile(at, sort, _lemon, .35)
		"tomatoes":
			_pile(at, sort, _tomato, .3)
		"aubergines":
			_lie(at, sort, _aubergine, [6, 5], .104, .05, .078)
		"carrots":
			_lie(at, sort, _carrot, [8, 7], .078, .031, .049)
		"grapes":
			for i in 4:
				put(sort, at * Transform3D(Basis(Vector3.UP, .12 * sin(i * 2.3)), Vector3((i - 1.5) * .157, 0, -.012 * (i % 2))), _grapes, ROUND)
		"bananas":
			for i in 4:
				put(sort, at * Transform3D(Basis(Vector3.UP, .1 * sin(i * 3.7)), Vector3((i - 1.5) * .158, 0, .012 * (i % 2))), _bananas, ROUND)
		"melons":
			for i in 6:
				var place := Vector3((i % 3 - 1) * .205, 0, .096 if i < 3 else -.1)
				if i == 1:
					put("half a melon", at * Transform3D(Basis(Vector3.RIGHT, .95), place + Vector3(0, .086, .012)), _half_melon, ROUND)
				else:
					put(sort, at * Transform3D(Basis(Vector3.UP, i * 2.1) * Basis(Vector3.RIGHT, .4 * sin(i * 2.2)), place + Vector3(0, .094, 0)), _melon, ALL)


# Eight at the bottom and three in the hollows between them. No two lie the same way.
func _pile(at: Transform3D, sort: String, draw: Callable, lean: float) -> void:
	const HEART := .066       # its middle, which it is turned round
	for i in 11:
		var place := Vector3((i % 4 - 1.5) * .151, HEART, .091 if i < 4 else -.091)
		if i > 7:
			place = Vector3((i - 9) * .151, HEART + .088, .004)
		var tilt := Basis(Vector3(cos(i * 2.4), 0, sin(i * 2.4)), lean * (.45 + .55 * absf(sin(i * 1.9))))
		put(sort, at * Transform3D(tilt * Basis(Vector3.UP, i * 2.4), place) * Transform3D(Basis.IDENTITY, Vector3.DOWN * HEART), draw, ALL if lean > .35 else ROUND)


# Long things side by side, some of them the other way round. Each row lies in the hollows of the one below.
func _lie(at: Transform3D, sort: String, draw: Callable, rows: Array, wide: float, low: float, up: float) -> void:
	var n := 0
	for row in rows.size():
		for i: int in rows[row]:
			var turned := Basis(Vector3.UP, (PI if n % 5 == 3 else 0.0) + .09 * sin(n * 2.7))
			put(sort, at * Transform3D(turned, Vector3((i - (rows[row] - 1) * .5) * wide, low + row * up, .014 * sin(n * 1.7))), draw, ROUND)
			n += 1


# Turned on a lathe, then dented: (radius, height, how deep the hollows between the lobes are).
func _lathe(profile: Array, tint: Color, sides: int, lobes := 0) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for cut: Vector3 in profile:
		var ring := PackedVector3Array()
		for i in sides:
			var a := TAU * i / sides
			var r := cut.x * (1.0 - cut.z * (.5 + .5 * cos(a * lobes)))
			ring.append(Vector3(cos(a) * r, cut.y, -sin(a) * r))
		rings.append(ring)
		tints.append(tint)
	b.skin(rings, tints, Vector3.UP)


# Paint over what was drawn since `first`. `tone` gets the place and the colour of each corner.
func _blush(first: int, tone: Callable) -> void:
	for i in range(first, b._points.size()):
		b._colors[i] = tone.call(b._points[i], b._colors[i])


func _stalk(points: Array, from: float, to: float, tint: Color, sides := 6) -> void:
	b.pipe(Solids.flow(points, 2), from, to, tint, sides)


func _apple(tint: Color) -> void:
	b.made = MADE_FRUIT
	_lathe([Vector3(.036, .001, .08), Vector3(.059, .020, .05), Vector3(.072, .047, .02), Vector3(.0755, .075, .02), Vector3(.071, .099, .04), Vector3(.058, .1175, .08),
			Vector3(.040, .126, .12), Vector3(.023, .1225, .1), Vector3(.009, .110, 0), Vector3(0, .106, 0)], tint, 20, 5)
	var warm := GOLD if tint == RED else CREAM
	_blush(0, func(p: Vector3, c: Color) -> Color:
		var out := Vector2(p.x, p.z).length()
		var cheek := clampf(.5 + p.x * 9.0 + p.z * 5.0, 0, 1)
		c = c.lerp(c.lightened(.25), cheek * .7).lerp(c.darkened(.3), smoothstep(.05, .0, p.y))
		return c.lerp(warm, .75 * smoothstep(.05, .012, out)) if p.y > .09 else c)
	_stalk([Vector3(0, .104, 0), Vector3(.002, .125, 0), Vector3(.010, .150, 0)], .0032, .0048, WALNUT)


func _pear() -> void:
	b.made = MADE_FRUIT
	b.sweep(PackedVector3Array([Vector3.ZERO, Vector3(0, .07, 0), Vector3(.006, .12, 0), Vector3(.018, .162, 0)]), [PEAR, Vector2(.030, .001), Vector2(.057, .015), Vector2(.0715, .040), Vector2(.0715, .064), Vector2(.060, .087), Vector2(.044, .106), Vector2(.035, .124),
			Vector2(.030, .140), Vector2(.021, .152), Vector2(.009, .157), Vector2(0, .154)], 18)
	_blush(0, func(p: Vector3, c: Color) -> Color:
		c = c.lerp(GOLD, .55 * clampf(.35 + p.z * 9.0, 0, 1)).lerp(RED, .28 * smoothstep(.02, .07, p.z) * smoothstep(.12, .05, p.y))
		return c.lerp(PEPPER.darkened(.2), .5 * smoothstep(.11, .16, p.y)))
	_stalk([Vector3(.016, .15, 0), Vector3(.022, .168, 0), Vector3(.034, .186, 0)], .0032, .0046, WALNUT)


func _orange() -> void:
	b.made = MADE_FRUIT
	_lathe([Vector3(.030, .001, 0), Vector3(.054, .015, 0), Vector3(.070, .040, 0), Vector3(.0745, .069, 0), Vector3(.070, .099, 0), Vector3(.055, .123, 0), Vector3(.032, .1365, 0),
			Vector3(.013, .139, 0), Vector3(0, .1365, 0)], ORANGE, 18)
	_blush(0, func(p: Vector3, c: Color) -> Color:
		return c.lerp(GOLD, .45 * clampf(p.x * 8.0 + .4, 0, 1)).lerp(RED, .16 * smoothstep(.05, 0, p.y)))
	_sepals(Vector3(0, .1375, 0), .0125, 5, PEPPER.darkened(.3), .1)


# A lemon lies on its side.
func _lemon() -> void:
	b.made = MADE_FRUIT
	b.sweep(PackedVector3Array([Vector3(-.082, .066, 0), Vector3(.082, .066, 0)]), [GOLD, Vector2(0, 0), Vector2(.008, .0005), Vector2(.0125, .008), Vector2(.0175, .017), Vector2(.037, .030),
			Vector2(.054, .052), Vector2(.0595, .080), Vector2(.054, .108), Vector2(.038, .130), Vector2(.021, .143), Vector2(.0165, .150), Vector2(.0165, .158), Vector2(.010, .163), Vector2(0, .1635)], 18)
	_blush(0, func(p: Vector3, c: Color) -> Color:
		c = c.lerp(Color("ffe95c"), .62)
		return c.lerp(PEPPER, .35 * smoothstep(.058, .082, absf(p.x))).darkened(.12 * smoothstep(.05, .0, p.y)))
	_lay_star(Vector3(.0815, .066, 0), .0075, PEPPER.darkened(.35))


# The dry end where it hung on the tree.
func _lay_star(at: Vector3, r: float, tint: Color) -> void:
	b.turn(at, Vector3.RIGHT, [tint, Vector2(r, 0), Vector2(r * .6, .0015), Vector2(0, .002)], 6)


func _pepper() -> void:
	b.made = MADE_FRUIT
	_lathe([Vector3(.030, .009, .3), Vector3(.050, .001, .34), Vector3(.066, .018, .26), Vector3(.073, .046, .17), Vector3(.0765, .080, .15), Vector3(.074, .104, .19), Vector3(.062, .121, .26),
			Vector3(.043, .1255, .32), Vector3(.022, .117, .25), Vector3(0, .110, 0)], PEPPER, 20, 4)
	_blush(0, func(p: Vector3, c: Color) -> Color:
		return c.lerp(c.lightened(.3), clampf(p.x * 7.0 + .2, 0, 1) * .6).darkened(.3 * smoothstep(.055, .02, Vector2(p.x, p.z).length()) * float(p.y > .09)))
	b.turn(Vector3(0, .110, 0), Vector3.UP, [PEPPER.darkened(.42), Vector2(.022, .002), Vector2(.018, .007), Vector2(.0115, .010)], 10)
	_stalk([Vector3(0, .118, 0), Vector3(.001, .138, 0), Vector3(.010, .160, .004)], .0095, .0115, PEPPER.darkened(.42), 8)


func _tomato() -> void:
	b.made = MADE_FRUIT
	_lathe([Vector3(.036, .001, .06), Vector3(.061, .014, .05), Vector3(.0755, .038, .03), Vector3(.0775, .060, .03), Vector3(.069, .083, .07), Vector3(.051, .097, .13), Vector3(.030, .1005, .16),
			Vector3(.012, .095, 0), Vector3(0, .093, 0)], RED, 18, 6)
	_blush(0, func(p: Vector3, c: Color) -> Color:
		var out := Vector2(p.x, p.z).length()
		return c.lerp(ORANGE, .4 * clampf(p.z * 9.0 + .3, 0, 1)).lerp(PEPPER, .35 * smoothstep(.04, .01, out) * float(p.y > .08)))
	_sepals(Vector3(0, .0965, 0), .041, 5, PEPPER.darkened(.25), .32)
	_stalk([Vector3(0, .095, 0), Vector3(.001, .108, 0), Vector3(.007, .120, .002)], .0036, .0046, PEPPER.darkened(.35))


# The green star that is left of the flower. Its tips curl up.
func _sepals(at: Vector3, r: float, count: int, tint: Color, curl: float) -> void:
	for i in count:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / count + .3)
		var side := way.rotated(Vector3.UP, PI * .5)
		var foot := at + Vector3.UP * .002
		var wide := at + way * r * .42 + Vector3.UP * (.0055 + curl * .004)
		var tip := at + way * r + Vector3.UP * (curl * r * .45 - r * .06)
		b.face(wide, foot, wide - side * r * .2, tint.darkened(.14), tip)
		b.face(wide + side * r * .2, foot, wide, tint, tip)


# Lying along z with its cap to the back.
func _aubergine() -> void:
	b.made = MADE_FRUIT
	b.sweep(PackedVector3Array([Vector3(0, 0, .13), Vector3(0, 0, -.13)]), [AUBERGINE, Vector2(0, 0), Vector2(.019, .002), Vector2(.037, .014), Vector2(.0485, .040), Vector2(.0505, .075), Vector2(.045, .115),
			Vector2(.036, .155), Vector2(.030, .190), Vector2(.021, .210)], 18)
	var cap := PEPPER.darkened(.22)
	var rings: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for i in 15:
		var a := TAU * i / 15
		var tip := i % 3 == 0
		for k in 4:
			var r: float = [.0365 if tip else .0312, .0325 if tip else .0305, .023, .0095][k]
			var z: float = [-.031 if tip else -.063, -.058 if tip else -.068, -.086, -.096][k]
			rings[k].append(Vector3(cos(a) * r, sin(a) * r, z) * Vector3(-1, 1, 1))
	b.skin(rings, PackedColorArray([cap, cap, cap, cap]), Vector3.BACK)
	b.sweep(PackedVector3Array([Vector3(0, 0, -.094), Vector3(0, .003, -.112), Vector3(.002, .010, -.130)]), [cap.darkened(.15), Vector2(.0095, 0), Vector2(.0085, .02), Vector2(.0105, .036), Vector2(0, .0365)], 8)
	# It hangs a little crooked.
	for i in b._points.size():
		b._points[i].y += 1.6 * b._points[i].z * b._points[i].z - .006
	_blush(0, func(p: Vector3, c: Color) -> Color: return c.lerp(PLUM, .4 * clampf(p.y * 16.0, 0, 1) * smoothstep(-.03, .06, p.z)) if c.r > c.g else c)


func _carrot() -> void:
	b.made = MADE_FRUIT
	var cuts := [ORANGE, Vector2(0, 0), Vector2(.004, .003), Vector2(.0095, .03)]
	for i in 3:
		# Rings where it grew by fits and starts.
		var d := .085 + i * .055
		var r := .0145 + i * .0062
		cuts.append_array([Vector2(r, d - .002), Vector2(r - .0008, d), Vector2(r + .0002, d + .002)])
	cuts.append_array([Vector2(.0325, .235), Vector2(.031, .248), Vector2(.021, .256), Vector2(.010, .2545), Vector2(0, .253)])
	b.sweep(PackedVector3Array([Vector3(0, 0, .13), Vector3(0, 0, -.13)]), cuts, 12)
	_blush(0, func(p: Vector3, c: Color) -> Color:
		var groove := absf(fposmod(.13 - p.z - .085 + .02, .055) - .02) < .001 and p.z > -.07 and p.z < .06
		return c.lerp(GOLD, .3 * clampf(p.x * 20.0 + .3, 0, 1)).darkened(.3 if groove else 0.0))
	for i in 3:
		var way := Vector3(.008 * (i - 1), .005 * (i % 2), 0)
		b.strut(Vector3(0, 0, -.122) + way * .5, Vector3(0, 0, -.144) + way, .0048, PEPPER.darkened(.1 * i), 6)
		b.ball(Vector3(0, 0, -.144) + way, Vector3.ONE * .0048, PEPPER.lightened(.25), 6, 4)


# A bunch that lies on its side with the stalk to the back.
func _grapes() -> void:
	b.made = MADE_FRUIT
	var n := 0
	for layer in 3:
		for row in 6:
			var count: int = [[3, 4, 4, 3, 2, 1], [2, 3, 3, 2, 1, 0], [0, 2, 2, 1, 0, 0]][layer][row]
			for i in count:
				var at := Vector3((i - (count - 1) * .5) * .0325 + .002 * sin(n * 2.1), .018 + layer * .027 + .003 * sin(n * 1.3), -.09 + row * .0325 + .003 * sin(n * 3.1))
				if layer > 0 or row in [0, 4, 5] or i in [0, count - 1]:      # the others are buried
					b.ball(at, Vector3.ONE * (.0175 + .0012 * sin(n * 1.7)), AUBERGINE, 9, 5)
				n += 1
	_blush(0, func(p: Vector3, c: Color) -> Color: return c.lerp(PLUM, .55 * clampf(.35 + .6 * sin(p.x * 46.0 + p.z * 31.0), 0, 1)))
	_stalk([Vector3(0, .062, -.075), Vector3(.002, .076, -.115), Vector3(.012, .080, -.150)], .0035, .0055, WALNUT.lightened(.1))
	_stalk([Vector3(-.018, .0815, -.150), Vector3(.012, .080, -.150), Vector3(.034, .077, -.143)], .005, .0045, WALNUT.lightened(.1))


# A hand of five. It rests on its tips, with the stalk to the back.
func _bananas() -> void:
	b.made = MADE_FRUIT
	for i in 5:
		var x := (i - 2) * .0305
		var path: Array[Vector3] = []
		for k in 8:
			var a := lerpf(2.45, .12, k / 7.0) - .05 * absf(i - 2.0)
			path.append(Vector3(x * lerpf(.35, 1.0, minf(k / 3.0, 1.0)), .012 + .098 * sin(a), .10 - .012 * absf(i - 2.0) - .112 + .112 * cos(a) * 1.05 + .012))
		var spine := PackedVector3Array(path)
		var run := Solids.length(spine)
		b.sweep(spine, [GOLD, Vector2(.0085, 0), Vector2(.0095, .02), Vector2(.0165, .055), Vector2(.0185, .1), Vector2(.0178, run - .07), Vector2(.0135, run - .028), Vector2(.0075, run - .010),
				WALNUT.darkened(.3), Vector2(.0065, run - .004), Vector2(.0055, run), Vector2(0, run)], 9)
	_blush(0, func(p: Vector3, c: Color) -> Color:
		return c.lerp(Color("ffe14f"), .45).lerp(PEPPER, .45 * smoothstep(-.055, -.105, p.z)) if c.g > .5 else c)
	b.ball(Vector3(0, .081, -.092), Vector3(.023, .012, .014), WALNUT, 10, 6)


const STRIPES := 8

# Lying on its side: the stalk was at x.
func _melon() -> void:
	b.made = MADE_FRUIT
	b.ball(Vector3.ZERO, Vector3(.099, .092, .095), PEPPER, 32, 10)
	_blush(0, _rind)
	for i in b._points.size():      # stripes run from end to end, which are now left and right
		b._points[i] = Vector3(b._points[i].y * 1.1, -b._points[i].x * .93, b._points[i].z)
		b._normals[i] = Vector3(b._normals[i].y, -b._normals[i].x, b._normals[i].z)
	b.turn(Vector3(.1, 0, 0), Vector3.RIGHT, [WALNUT.lightened(.2), Vector2(.0055, 0), Vector2(.005, .006), Vector2(0, .0065)], 8)


func _rind(p: Vector3, c: Color) -> Color:
	var a := atan2(-p.z, p.x) / TAU * STRIPES
	return c.darkened(.52) if absf(fposmod(a, 1.0) - .5) > .26 else c.lightened(.16)


# The cut face looks up.
func _half_melon() -> void:
	b.made = MADE_FRUIT
	const R := .096
	_lathe([Vector3(.02, -R * .98, 0), Vector3(.05, -R * .855, 0), Vector3(.076, -R * .61, 0), Vector3(.0915, -R * .3, 0), Vector3(R, -.004, 0), Vector3(R - .0015, 0, 0)], PEPPER, 32)
	_blush(0, _rind)
	var home := b.frame
	b.frame = home * Transform3D(Basis(Vector3.RIGHT, -PI * .5), Vector3.ZERO)
	Till.ink(b, Till.oval(0, 0, R - .0015, R - .0015, 0, 32), 0, PEPPER.lightened(.35))
	Till.ink(b, Till.oval(0, 0, R - .007, R - .007, 0, 28), .0003, CREAM)
	Till.ink(b, Till.oval(0, 0, R - .013, R - .013, 0, 28), .0006, RED)
	Till.ink(b, Till.oval(0, 0, R * .42, R * .42, 0, 16), .0009, RED.lightened(.16))
	for i in 9:
		var at := Vector2.from_angle(TAU * i / 9 + .2) * R * .6
		Till.ink(b, Till.oval(at.x, at.y, .0062, .0036, TAU * i / 9 + .2, 8), .0012, INK)
	b.frame = home


# --- the shopping on the belt -----------------------------------------------------------------------

# Everything the first customer has bought. `at` is the belt at the middle of the lane.
func shopping(at: Transform3D) -> void:
	put("porridge", at.translated_local(Vector3(-.269, 0, .222)), _porridge, ROUND)
	put("rolls", at.translated_local(Vector3(-.192, 0, .3885)), _rolls, ROUND)
	put("belt tin", at * Transform3D(Basis(Vector3.UP, -.12), Vector3(-.081, 0, .193)), _belt_tin, ROUND)
	put("belt tin", at * Transform3D(Basis(Vector3.UP, .3), Vector3(.272, 0, .238)), _belt_tin, ROUND)
	put("pop", at.translated_local(Vector3(.096, 0, .239)), _pop, ROUND)


func _porridge() -> void:
	b.edge = .005
	b.box(Vector3(0, .126, -.063), Vector3(.19, .252, .126), BLUE)
	b.edge = 0.0
	_flap(Vector3(0, .252, 0), .18, BLUE)
	_press = Transform2D.IDENTITY
	var wave := PackedVector2Array([Vector2(-.09, .005), Vector2(.09, .005)])
	for i in 13:
		wave.append(Vector2(.09 - i * .015, .098 + .012 * sin(i * .55)))
	_print(wave, BLUE.lightened(.28))
	_press = Transform2D(0, Vector2(.058, .058), 0, Vector2(0, .106))
	_spot(.06, -.08, 1, 1, BLUE.darkened(.35), 0, 28)
	_spot(0, 0, 1, 1, CREAM, 0, 28)
	# A bowl of porridge with a spoon in it.
	_line(Vector2(.28, .1), Vector2(.74, .82), .12, STEEL)
	_spot(0, -.7, .36, .08, BRICK.darkened(.3), 0, 12)
	_print(Till.oval(0, 0, .72, .7, 0, 16, PI, TAU), BRICK)
	_print(Transform2D(0, Vector2(0, -.26)) * Solids.plate(Vector2(1.1, .1), .04, 1), CREAM)
	_spot(0, .02, .72, .2, GOLD.lightened(.45), 0, 20)
	_spot(-.12, .1, .3, .15, GOLD.lightened(.65), .1, 12)
	_star(-.1, .13, .1, .1, 4, GOLD.darkened(.1))
	for i in 2:
		_arc(-.38 + i * .28, .42, .1, .06, PI * .5, PI * 1.5, BLUE, 6)
		_arc(-.38 + i * .28, .62, .1, .06, -PI * .5, PI * .5, BLUE, 6)
	_press = Transform2D(0, Vector2(0, .205))
	_print(Transform2D(0, Vector2(.0015, -.0035)) * Solids.plate(Vector2(.17, .063), .012, 4), BLUE.darkened(.35))
	_print(Solids.plate(Vector2(.168, .061), .012, 4), GOLD)
	_type("OATS", 0, .205, .142, .038, BRICK)
	_press = Transform2D(0, Vector2(0, .026))
	_print(Solids.plate(Vector2(.151, .024), .006, 2), GOLD)
	_bar(-.032, 0, .062, .0075, BRICK, 0, 1)
	_bar(.036, 0, .05, .0075, BRICK, 0, 1)
	# What is in it, on both narrow sides.
	for side: float in [-1.0, 1.0]:
		var home := b.frame
		b.frame = home * Transform3D(Basis(Vector3.UP, side * PI * .5), Vector3(side * .095, 0, -.063))
		_press = Transform2D(0, Vector2(0, .135))
		_ply = PLY
		_print(Solids.plate(Vector2(.094, .168), .005, 2), CREAM)
		_print(_area(-.041, .06, .041, .074), INK)
		for i in 7:
			_print(_area(-.041, .042 - i * .0165, -.041 + .044 - .007 * (i % 3), .046 - i * .0165), INK)
			_print(_area(.026, .042 - i * .0165, .041, .046 - i * .0165), INK)
		b.frame = home


# Five rolls in a tray of card, striped along its rim.
func _rolls() -> void:
	const W := .307
	const D := .109
	const H := .064
	b.edge = .0018
	b.box(Vector3(0, H * .5, -.0022), Vector3(W, H, .0044), CREAM)
	b.box(Vector3(0, H * .5, -D + .0022), Vector3(W, H, .0044), CREAM)
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(side * (W * .5 - .0022), H * .5, -D * .5), Vector3(.0044, H, D - .006), CREAM)
	b.edge = 0.0
	b.box(Vector3(0, .012, -D * .5), Vector3(W - .006, .004, D - .006), CREAM.darkened(.35))
	for face in 4:
		var home := b.frame
		var wide := W if face % 2 == 0 else D
		b.frame = home * Transform3D(Basis(Vector3.UP, face * PI * .5), Vector3([0, W * .5, 0, -W * .5][face], 0, [0, -D * .5, -D, -D * .5][face]))
		_press = Transform2D.IDENTITY
		_ply = PLY
		var count := 10 if face % 2 == 0 else 4
		for i in count:
			var part := (wide - .006) / count
			var x := (i - count * .5 + .5) * part
			_print(_area(x - part * .5, H - .0095, x + part * .5, H - .0018), RED if i % 2 else GOLD)
		if face % 2 == 0:
			_type("ROLLS", 0, .0265, .19, .036, BRICK)
		b.frame = home
	b.made = MADE_BREAD
	for i in 5:
		var first := b._points.size()
		b.ball(Vector3((i - 2) * .0585, .05, -D * .5), Vector3(.0295, .036, .048), GOLD, 18, 9)
		_blush(first, func(p: Vector3, c: Color) -> Color:
			return c.lerp(CRUST.darkened(.25), .75 * smoothstep(.052, .088, p.y)).lerp(CREAM, .4 * smoothstep(.062, .045, p.y)))
		# The baker's cut, where the crust opened.
		first = b._points.size()
		b.ball(Vector3((i - 2) * .0585, .0785, -D * .5), Vector3(.0065, .0088, .03), CREAM, 10, 6)
		_blush(first, func(_p: Vector3, c: Color) -> Color: return c.lerp(GOLD, .3))


# A tin with ribs, a printed sleeve and a ring to open it by.
func _belt_tin() -> void:
	const R := .069
	const H := .209
	var cuts := [LID, Vector2(R - .005, 0), Vector2(R - .001, .0015), Vector2(R, .004), Vector2(R, .008), Vector2(R - .0025, .0105), Vector2(R - .0025, .0135), TIN, Vector2(R - .0018, .0142),
			Vector2(R - .0018, H - .0142), LID, Vector2(R - .0025, H - .0135), Vector2(R - .0025, H - .0105), Vector2(R, H - .008), Vector2(R, H - .003), Vector2(R - .001, H - .0008), Vector2(R - .003, H),
			Vector2(R - .0048, H - .001), Vector2(R - .006, H - .0055), Vector2(R - .0125, H - .0055), Vector2(R - .0145, H - .0042), Vector2(R - .0165, H - .0055), Vector2(.03, H - .0055), Vector2(.028, H - .0065), Vector2(0, H - .0065)]
	b.turn(Vector3.ZERO, Vector3.UP, cuts, 28)
	b.hoop(Vector3(0, H - .0025, .018), Vector3(0, 1, .12), .0115, .0019, LID.lightened(.2), 18, 6)
	b.turn(Vector3(0, H - .0065, -.002), Vector3.UP, [LID.darkened(.1), Vector2(.0055, 0), Vector2(.0055, .0025), Vector2(.0035, .0045), Vector2(0, .0045)], 12)
	_around(R - .0018, 28, Vector3.ZERO, func() -> void:
		_press = Transform2D.IDENTITY
		var all := PI * (R - .0018) - .0001
		_print(_area(-all, .0145, all, .03), BRICK)
		_print(_area(-all, .034, all, .0365), BRICK)
		_print(_area(-all, H - .03, all, H - .0145), BRICK)
		_print(_area(-all, H - .0365, all, H - .034), BRICK)
		_press = Transform2D(0, Vector2(.044, .044), 0, Vector2(0, .094))
		_spot(0, 0, 1, 1, CREAM, 0, 28)
		_picture("tomato", TIN)
		_press = Transform2D(0, Vector2(0, .156))
		_bar(0, 0, .07, .0125, BRICK, 0, 3)
		_bar(0, -.0125, .042, .005, INK, 0, 2))


# A green bottle under a crown cork.
func _pop() -> void:
	const R := .074
	b.made = MADE_GLASS
	b.turn(Vector3.ZERO, Vector3.UP, [GLASS, Vector2(R - .012, .002), Vector2(R - .005, 0), Vector2(R - .001, .004), Vector2(R, .012), Vector2(R, .196), Vector2(R - .002, .212), Vector2(R - .008, .227), Vector2(R - .019, .243),
			Vector2(.043, .259), Vector2(.034, .276), Vector2(.0285, .295), Vector2(.0268, .318), Vector2(.0268, .326), Vector2(.0305, .3285), Vector2(.0315, .332), Vector2(.0305, .3355), Vector2(.0272, .338),
			Vector2(.0268, .344)], 28)
	# The light goes through where there is no pop.
	_blush(0, func(p: Vector3, c: Color) -> Color: return c.lightened(.16 * smoothstep(.262, .27, p.y) + .1 * clampf(p.x * -14.0, 0, 1)))
	var rings: Array[PackedVector3Array] = []
	for cut: Vector3 in [Vector3(.0335, .3435, .0035), Vector3(.0365, .346, .0028), Vector3(.0348, .3515, .0015), Vector3(.0325, .357, 0), Vector3(.027, .3615, 0), Vector3(.016, .3645, 0), Vector3(0, .365, 0)]:
		var ring := PackedVector3Array()
		for i in 42:
			var a := TAU * i / 42
			ring.append(Vector3(cos(a), 0, -sin(a)) * (cut.x + (cut.z if i % 2 else 0.0)) + Vector3.UP * cut.y)
		rings.append(ring)
	b.skin(rings, PackedColorArray([BRICK, BRICK, BRICK, BRICK, BRICK, BRICK, BRICK]), Vector3.RIGHT)
	b.made = MADE_GLASS
	_around(R, 28, Vector3.ZERO, func() -> void:
		_press = Transform2D(0, Vector2(0, .123))
		_print(Solids.plate(Vector2(.156, .128), .012, 4), CREAM)
		for side: float in [-1.0, 1.0]:
			_print(_area(-.077, side * .052 - .0035, .077, side * .052 + .0035), BRICK)
		_type("POP", 0, .125, .1, .053, INK))


# --- paper bags -------------------------------------------------------------------------------------

# A grocery bag that is .281 m wide and .328 m deep: folded sides, a cuff turned down over the rim and, inside, the shopping.
func paper_bag(second: bool, at: Transform3D) -> void:
	var h := .368 if second else .421
	put("paper bag %s" % second, at, _paper_bag.bind(h, Color("bd804b") if second else CRUST), ROUND)
	var inside := at.translated_local(Vector3(0, h - .30, 0))
	if second:
		put("milk in a bag", inside * Transform3D(Basis(Vector3.UP, .22), Vector3(-.058, .07, .02)), _milk.bind(.29, BLUE), ROUND)
		put("apples", inside * Transform3D(Basis(Vector3.BACK, .5), Vector3(.075, .19, .085)), _apple.bind(RED), ROUND)
		put("apples", inside * Transform3D(Basis(Vector3.RIGHT, -.6), Vector3(.045, .175, -.10)), _apple.bind(RED), ROUND)
		put("bag tin", inside * Transform3D(Basis(Vector3.UP, .4), Vector3(-.055, .055, -.05)), _tin.bind(.215, GREEN, "peas"), ROUND)
	else:
		put("loaf", inside * Transform3D(Basis(Vector3.BACK, .3) * Basis(Vector3.RIGHT, -.16), Vector3(.045, .04, -.055)), _loaf, ROUND)
		put("box in a bag", inside * Transform3D(Basis(Vector3.UP, .1) * Basis(Vector3.BACK, -.06), Vector3(-.028, .02, .115)), _bag_box, ROUND)
		put("bag bottle", inside * Transform3D(Basis(Vector3.BACK, .08), Vector3(-.075, .06, -.02)), _bottle.bind(.3, PLUM, "grapes"), ROUND)


func _bag_box() -> void:
	b.edge = .004
	b.box(Vector3(0, .15, -.035), Vector3(.17, .3, .07), GOLD)
	b.edge = 0.0
	_flap(Vector3(0, .3, 0), .16, GOLD)
	_front(.162, .3, GOLD, "hoops")


func _loaf() -> void:
	b.made = MADE_BREAD
	b.turn(Vector3.ZERO, Vector3.UP, [CRUST, Vector2(.02, 0), Vector2(.032, .03), Vector2(.036, .09), Vector2(.036, .26), Vector2(.033, .32), Vector2(.026, .355), Vector2(.015, .376), Vector2(.005, .383), Vector2(0, .384)], 16)
	_blush(0, func(p: Vector3, c: Color) -> Color: return c.darkened(.16 * clampf(p.z * 20.0, 0, 1) + .12 * smoothstep(.33, .38, p.y)))
	for i in 5:
		var first := b._points.size()
		b.ball(Vector3.ZERO, Vector3(.0075, .029, .0042), CREAM, 10, 6)
		for k in range(first, b._points.size()):
			b._points[k] = b._points[k].rotated(Vector3.BACK, -.75) + Vector3(0, .135 + i * .05, .0345)
			b._normals[k] = b._normals[k].rotated(Vector3.BACK, -.75)
		_blush(first, func(_p: Vector3, c: Color) -> Color: return c.lerp(GOLD, .22))


const HALF := Vector2(.1385, .1625)      # of a paper bag, to its front and to its side

func _paper_bag(h: float, kraft: Color) -> void:
	b.made = MADE_PAPER
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for t: float in [0.0, .018, .14, .3, .46, .62, .78, .9, .97]:
		rings.append(_hem(t, h * t, -.007 if t == 0.0 else 0.0))
		tints.append(kraft)
	b.skin(rings, tints, Vector3.UP)
	# The cuff: up on the outside, over the rim and down inside.
	rings = [_hem(.9, h - .045, .0065), _hem(.96, h - .02, .0068), _hem(1, h - .0035, .0052), _hem(1, h, .002), _hem(1, h - .0035, -.0012), _hem(.95, h - .05, -.003), _hem(.62, h - .16, -.004)]
	var dark := kraft.darkened(.42)
	b.skin(rings, PackedColorArray([LIP, LIP, LIP, LIP, LIP, dark, dark]), Vector3.UP)
	# Bags are cut off with a saw, so the edge has teeth.
	var edge: PackedVector3Array = rings[0]
	for i in edge.size():
		var from := edge[i]
		var to := edge[(i + 1) % edge.size()]
		var count := roundi(from.distance_to(to) / .0128)
		for k in count:
			var left := from.lerp(to, float(k) / count)
			var right := from.lerp(to, float(k + 1) / count)
			b.face(left, (left + right) * .5 + Vector3.DOWN * .0085, right, LIP)
	var floor_y := h - .15
	b.face(Vector3(-.13, floor_y, .15), Vector3(.13, floor_y, .15), Vector3(.13, floor_y, -.15), WALNUT.darkened(.3), Vector3(-.13, floor_y, -.15))
	b.made = MADE_PAPER
	var first := b._points.size()
	_strip = HALF.x * .5
	_ply = PLY * 2.0
	_press = Transform2D(0, Vector2(0, .204))
	_print(Solids.plate(Vector2(.182, .114), .02, 4), TEAL.darkened(.35))
	_print(Solids.plate(Vector2(.174, .106), .017, 4), TEAL)
	var line := Solids.plate(Vector2(.160, .092), .011, 3)
	for i in line.size():
		var next := (i + 1) % line.size()
		_lay(_press * PackedVector2Array([line[i], line[i] * Vector2(.982, .969), line[next] * Vector2(.982, .969), line[next]]), CREAM)
	_ply += PLY
	_type("FRESH", 0, .204, .136, .034, CREAM)
	_strip = 0.0
	for i in range(first, b._points.size()):
		b._points[i].z += HALF.y + _belly(.204 / h) * (1.25 - .5 * absf(b._points[i].x) / HALF.x)


# One slice through the bag, seen from above: a flat front and back, and sides with a fold down the middle that goes in
# deeper towards the top. A point is given twice where the paper keeps its crease.
func _hem(t: float, y: float, out: float) -> PackedVector3Array:
	var w := HALF.x + out
	var d := HALF.y + out
	var fold := lerpf(-.005, .024, smoothstep(.25, 1.0, t))
	var belly := _belly(t)
	var ring := PackedVector3Array()
	for side: float in [1.0, -1.0]:
		var dent := .0022 * sin(t * 17.0 + side) * smoothstep(0, .1, t) * smoothstep(1, .85, t)
		for p: Vector2 in [Vector2(w, d), Vector2(w - fold * .42 + dent, d * .5), Vector2(w - fold, .004), Vector2(w - fold, -.004), Vector2(w - fold * .42 - dent, -d * .5), Vector2(w, -d),
				Vector2(w, -d), Vector2(w * .5, -d - belly), Vector2(0, -d - belly * 1.25), Vector2(-w * .5, -d - belly), Vector2(-w, -d)]:
			ring.append(Vector3(p.x * side, y, p.y * side))
	return ring


# The front and the back stand out a little in the middle.
static func _belly(t: float) -> float:
	return .0045 * sin(PI * clampf(t, 0, 1))


# --- periodicals ------------------------------------------------------------------------------------

const TITLES := ["FRESH", "GAMES", "FIELDS", "MOM", "GOAL", "LIFE", "SCIENCE", "BIKES"]

# A pile of one magazine. It leans back in its pocket, the newest in front. Its foot is at the origin.
func magazine(index: int, cover: Color, field: Color, title: Color, at: Transform3D) -> void:
	for i in 4:
		put("back number " + cover.to_html(), at.translated_local(Vector3(.003 * sin(i * 2.9 + index), .0035 * sin(i * 1.7 + index), -.03 * (i + 1))), _back_number.bind(cover), ROUND)
	put(TITLES[index], at, _magazine.bind(index, cover, field, title), ROUND)


func _back_number(cover: Color) -> void:
	b.edge = .0012
	b.box(Vector3(0, .209, -.0075), Vector3(.281, .414, .011), PAGES)
	b.edge = .0008
	b.box(Vector3(0, .209, -.001), Vector3(.285, .418, .002), cover)
	b.box(Vector3(0, .209, -.014), Vector3(.285, .418, .002), cover)
	b.edge = 0.0


func _magazine(index: int, cover: Color, field: Color, title: Color) -> void:
	_back_number(cover)
	_press = Transform2D.IDENTITY
	_ply = .0002
	# The fold along the spine.
	_print(_area(-.1395, .004, -.136, .414), cover.darkened(.2))
	_type(TITLES[index], 0, .368, .242, .067, title)
	_print(_area(-.106, .317, .106, .325), INK)
	_print(Transform2D(0, Vector2(0, .204)) * Solids.plate(Vector2(.237, .206), .007, 3), field)
	_press = Transform2D(0, Vector2(.09, .09), 0, Vector2(0, .204))
	_cover(index, field)
	_press = Transform2D.IDENTITY
	for i in 3:
		_print(_area(-.112, .076 - i * .0165, -.112 + .15 - .03 * i, .083 - i * .0165), WALNUT if i else title)
	# The stripes for the scanner.
	_print(_area(.066, .028, .118, .068), CREAM.lightened(.5))
	for i in 9:
		var x := .070 + i * .0051
		_print(_area(x, .032, x + .0012 + .0012 * (i * 5 % 3), .064), INK)


# The picture field is 2.6 wide and 2.28 high.
func _cover(index: int, field: Color) -> void:
	match index:
		0:
			_spot(.1, -.86, 1.0, .12, field.darkened(.35), 0, 20)
			_spot(-.42, -.18, .64, .62, RED, 0, 24)
			_spot(-.68, .1, .15, .22, RED.lightened(.45), -.5, 10)
			_spot(-.42, .36, .2, .06, RED.darkened(.35), 0, 10)
			_arc(-.22, .4, .22, .07, PI * .55, PI, WALNUT, 5)
			_spot(.52, -.36, .58, .42, GOLD, .25, 20)
			_spot(1.08, -.2, .1, .08, GOLD, .25, 8)
			_spot(.38, -.2, .2, .08, GOLD.lightened(.5), .3, 8)
			_spot(-.12, .5, .3, .14, GREEN, .5, 12)
		1:
			for i in 2:
				var pose := Transform2D([.25, -.3][i], Vector2([-.48, .56][i], [-.2, .24][i]))
				var home := _press
				_press = home * pose
				_print(Transform2D(0, Vector2(.09, -.1)) * Solids.plate(Vector2(1.02, 1.02), .2, 3), field.darkened(.4))
				_print(Solids.plate(Vector2(1.02, 1.02), .2, 3), CREAM)
				for pip: Vector2 in ([Vector2(-.27, .27), Vector2(.27, .27), Vector2.ZERO, Vector2(-.27, -.27), Vector2(.27, -.27)] if i == 0 else [Vector2(-.26, .26), Vector2.ZERO, Vector2(.26, -.26)]):
					_spot(pip.x, pip.y, .11, .11, BRICK if i == 0 else INDIGO, 0, 12)
				_press = home
		2:
			_print(_area(-1.28, .1, 1.28, 1.08), BLUE.lightened(.25))
			_spot(.55, .42, .36, .36, GOLD, 0, 22)
			_spot(-.62, .66, .34, .13, CREAM, 0, 12)
			_spot(-.4, .74, .22, .14, CREAM, 0, 10)
			var hill := PackedVector2Array([Vector2(-1.28, -1.09), Vector2(1.28, -1.09)])
			for i in 11:
				hill.append(Vector2(1.28 - i * .256, .16 + .14 * sin(i * .55 + .6)))
			_print(hill, GREEN)
			for i in 7:
				var foot := (i - 3) * .62
				_print(PackedVector2Array([Vector2(clampf(foot - .13, -1.28, 1.28), -1.09), Vector2(clampf(foot + .13, -1.28, 1.28), -1.09), Vector2(-.2 + i * .07, .12), Vector2(-.23 + i * .07, .12)]), GREEN.darkened(.35))
		3:
			_heart(.06, -.08, .98, field.darkened(.35))
			_heart(0, 0, .98, RED)
			_heart(0, .02, .62, PINK)
			_spot(-.42, .4, .13, .2, CREAM, .5, 10)
		4:
			for i in 3:
				_line(Vector2(-1.2, .5 - i * .42), Vector2(-.62 + .1 * i, .32 - i * .3), .09, CREAM)
			_spot(.32, -.1, .8, .8, field.darkened(.45), 0, 26)
			_spot(.26, -.02, .8, .8, CREAM, 0, 26)
			_print(Transform2D(0, Vector2(.26, -.02)) * _corners(5, .27, 0), INK)
			for i in 5:
				var a := PI * .5 + TAU * i / 5
				_line(Vector2(.26, -.02) + Vector2.from_angle(a) * .25, Vector2(.26, -.02) + Vector2.from_angle(a) * .52, .05, INK)
				var tip := Vector2(.26, -.02)
				_print(PackedVector2Array([tip + Vector2.from_angle(a) * .5, tip + Vector2.from_angle(a - .3) * .66, tip + Vector2.from_angle(a - .27) * .78, tip + Vector2.from_angle(a) * .8,
						tip + Vector2.from_angle(a + .27) * .78, tip + Vector2.from_angle(a + .3) * .66]), INK)
		5:
			_spot(.06, -.08, .92, .92, field.darkened(.4), 0, 28)
			_spot(0, 0, .92, .92, BLUE, 0, 28)
			_print(PackedVector2Array([Vector2(-.62, .6), Vector2(-.2, .78), Vector2(.04, .62), Vector2(-.12, .4), Vector2(-.2, .14), Vector2(-.42, .1), Vector2(-.56, .28), Vector2(-.76, .3)]), GREEN.lightened(.1))
			_print(PackedVector2Array([Vector2(-.3, .04), Vector2(-.02, -.08), Vector2(.02, -.3), Vector2(-.16, -.72), Vector2(-.28, -.7), Vector2(-.36, -.26)]), GREEN.lightened(.1))
			_print(PackedVector2Array([Vector2(.3, .56), Vector2(.62, .58), Vector2(.82, .3), Vector2(.84, .0), Vector2(.62, -.14), Vector2(.5, -.5), Vector2(.36, -.42), Vector2(.34, -.04), Vector2(.18, .12), Vector2(.22, .4)]), GREEN.lightened(.1))
			_spot(-.4, .48, .3, .06, CREAM, .3, 10)
			_spot(.3, -.6, .28, .06, CREAM, .2, 10)
		6:
			for i in 3:
				var ring := PackedVector2Array()
				var hole := PackedVector2Array()
				ring = Till.oval(0, 0, 1.04, .4, i * PI / 3, 30)
				hole = Till.oval(0, 0, .96, .32, i * PI / 3, 30)
				for k in 30:
					var next := (k + 1) % 30
					_lay(_press * PackedVector2Array([ring[k], ring[next], hole[next], hole[k]]), CREAM)
				_ply += PLY
				var at := Till.oval(0, 0, 1, .36, i * PI / 3, 12)[[1, 7, 10][i]]
				_spot(at.x, at.y, .12, .12, GOLD, 0, 12)
			_spot(0, 0, .24, .24, GOLD, 0, 16)
			_spot(-.07, .08, .08, .06, CREAM, .5, 8)
		7:
			var back := Vector2(-.66, -.34)
			var front := Vector2(.68, -.34)
			_spot(.02, -.86, 1.2, .08, field.darkened(.35), 0, 18)
			for hub: Vector2 in [back, front]:
				_arc(hub.x, hub.y, .46, .1, 0, TAU - .002, INK, 26)
				for i in 4:
					var way := Vector2.from_angle(PI * i / 4 + .2) * .42
					_line(hub - way, hub + way, .018, CREAM)
				_spot(hub.x, hub.y, .07, .07, INK, 0, 10)
			var pedal := Vector2(-.1, -.36)
			var seat := Vector2(-.32, .34)
			var bar := Vector2(.46, .36)
			for tube: Array in [[back, pedal], [back, seat], [pedal, seat], [seat, bar], [pedal, bar], [front, bar + (bar - front) * .22]]:
				_line(tube[0], tube[1], .09, RED)
			_line(seat, seat + Vector2(-.04, .16), .07, INK)
			_bar(-.38, .54, .4, .11, INK, .05)
			_arc(.5, .64, .16, .08, -.9, PI * .5, INK, 5)
			_spot(pedal.x, pedal.y, .15, .15, GOLD, 0, 12)
			_line(pedal, pedal + Vector2(.12, -.24), .06, INK)
			_bar(pedal.x + .14, pedal.y - .25, .2, .06, INK)


static func _corners(count: int, r: float, tilt: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in count:
		out.append(Vector2.from_angle(PI * .5 + tilt + TAU * i / count) * r)
	return out


func _heart(x: float, y: float, size: float, tint: Color) -> void:
	var shape := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28
		shape.append(Vector2(x, y) + Vector2(pow(sin(a), 3), (13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a)) / 16.0 + .1) * size * .92)
	_print(shape, tint)


# A sheaf of postcards in a bulldog clip. The clip hangs on a rail that runs through the origin.
func postcards(tint: Color, at: Transform3D) -> void:
	put("postcards " + tint.to_html(), at, _postcards.bind(tint), ROUND)


func _postcards(tint: Color) -> void:
	for i in 5:
		var home := b.frame
		b.frame = home * Transform3D(Basis(Vector3.BACK, [0, .05, -.035, .02, -.06][i]) * Basis(Vector3.RIGHT, .035 * (2 - i)), Vector3(0, -.05, .004 - i * .0035))
		b.edge = .0006
		b.box(Vector3(0, -.0895, 0), Vector3(.174, .179, .0016), CREAM if i else CREAM.lightened(.4))
		b.edge = 0.0
		if i == 0:
			# The sun goes down over the sea.
			_press = Transform2D(0, Vector2(.0795, .082), 0, Vector2(0, -.0895))
			_ply = .001
			_print(_area(-1, -1, 1, 1), tint)
			_print(_area(-1, -1, 1, -.12), tint.darkened(.3))
			for k in 7:
				var a := PI * (k + .5) / 7
				_print(PackedVector2Array([Vector2(0, -.12) + Vector2.from_angle(a) * .54, Vector2(0, -.12) + Vector2.from_angle(a - .09) * .86, Vector2(0, -.12) + Vector2.from_angle(a + .09) * .86]), GOLD)
			_print(Till.oval(0, -.12, .44, .44, 0, 14, 0, PI), GOLD)
			for k in 3:
				_bar([0, -.25, .3][k], -.3 - k * .2, .8 - k * .12, .07, CREAM, 0, 1)
		b.frame = home
	b.made = {INK: "painted_metal", STEEL: "steel"}
	b.edge = .002
	b.box(Vector3(0, -.052, -.003), Vector3(.05, .034, .026), INK)
	b.edge = 0.0
	b.rod(Vector3(-.026, -.037, -.003), Vector3(.026, -.037, -.003), .0052, INK, 10)
	b.pipe(Solids.bend([Vector3(-.012, -.037, .003), Vector3(-.012, .009, .003), Vector3(.012, .009, .003), Vector3(.012, -.037, .003)], .0115, .4), .0019, .0019, STEEL, 6)
	b.pipe(Solids.bend([Vector3(-.012, -.037, -.009), Vector3(-.014, -.075, -.021), Vector3(.014, -.075, -.021), Vector3(.012, -.037, -.009)], .0115, .4), .0019, .0019, STEEL, 6)


# --- prices and posters -----------------------------------------------------------------------------

# On the rail of a shelf. Its middle is at the origin.
func tag() -> void:
	b.edge = .0012
	b.box(Vector3.ZERO, Vector3(.112, .051, .0045), GOLD)
	b.edge = 0.0
	_press = Transform2D.IDENTITY
	_ply = .0024
	_print(_area(-.047, -.016, .008, .016), CREAM)
	_print(_area(-.041, -.008, .002, .010), BRICK)
	_print(_area(.016, .005, .046, .011), INK)
	_print(_area(.016, -.009, .037, -.004), INK)


# On the front of a tray: a picture of the sort, and its price.
func card(sort: String, tint: Color, at: Transform3D) -> void:
	put("card " + sort, at, _card.bind(tint), ROUND)


func _card(tint: Color) -> void:
	Till.slab(b, Vector3.ZERO, Vector3(.196, .097, .0045), .011, .002, STEEL)
	_press = Transform2D.IDENTITY
	_ply = .0047
	_print(Solids.plate(Vector2(.182, .083), .006, 2), CREAM)
	_spot(-.056, -.003, .0275, .0275, tint, 0, 20)
	_spot(-.065, .008, .008, .005, tint.lightened(.45), .6, 8)
	_spot(-.046, .027, .013, .006, GREEN.darkened(.3), .5, 8)
	_bar(.031, .014, .098, .021, INK, 0, 3)
	_bar(.017, -.018, .07, .011, BRICK, 0, 2)


# The end of an aisle shows what stands in it. The paper is .793 by 1.078 m, its lower edge is at the origin.
func poster(aisle: int, at: Transform3D) -> void:
	put("poster %d" % aisle, at, _poster.bind(aisle), ROUND)


func _poster(aisle: int) -> void:
	const SIZE := Vector2(.793, 1.078)
	var sheet := _area(-SIZE.x * .5, 0, SIZE.x * .5, SIZE.y)
	_press = Transform2D.IDENTITY
	_print(sheet, CREAM)
	var hub := Vector2(0, .56)
	for i in 14:
		var way := TAU * (i + .5) / 14
		for ray in Geometry2D.intersect_polygons(sheet, PackedVector2Array([hub, hub + Vector2.from_angle(way) * 1.2, hub + Vector2.from_angle(way + PI / 14) * 1.2])):
			_lay(ray, GOLD.lightened(.5))
	_ply += PLY
	# A shelf under the packs, and the heading hangs over them like an awning.
	_print(_area(-SIZE.x * .5, .392, SIZE.x * .5, .438), TEAL)
	_print(_area(-SIZE.x * .5, .392, SIZE.x * .5, .4), TEAL.darkened(.35))
	for shade in 2:
		var head := PackedVector2Array([Vector2(SIZE.x * .5, SIZE.y), Vector2(-SIZE.x * .5, SIZE.y)])
		for i in 17:
			var x := (i / 8.0 - 1.0) * SIZE.x * .5
			head.append(Vector2(x, .8 + .034 * pow(x / (SIZE.x * .5), 2) + (-.012 if shade == 0 else 0.0)))
		_print(head, BRICK.darkened(.35) if shade == 0 else BRICK)
	_type(["PANTRY", "CEREAL"][aisle], .004, .935, .68, .107, BRICK.darkened(.45))
	_type(["PANTRY", "CEREAL"][aisle], 0, .941, .68, .107, CREAM)
	var home := b.frame
	var ply := _ply
	for j in 3:
		b.frame = home * Transform3D(Basis(Vector3.BACK, .045 * (1 - j)), Vector3((j - 1) * .235, .436 + .004 * absf(j - 1), 0))
		_ply = ply
		_portrait(aisle, j)
	b.frame = home
	_ply = maxf(_ply, ply)
	_press = Transform2D(0, Vector2(0, .205))
	_star(.006, -.01, .37, .325, 22, GOLD.darkened(.35), 0, .46)
	_star(0, 0, .37, .325, 22, GOLD, 0, .46)
	_type(["2 for 1", "SAVE"][aisle], .004, .199, .56, .15, BRICK.darkened(.45))
	_type(["2 for 1", "SAVE"][aisle], 0, .205, .56, .15, BRICK)


# A pack as a flat picture, .184 by .311 m.
func _portrait(aisle: int, j: int) -> void:
	var tint: Color = STOCK[j + aisle * 3]
	var food: String = [["tomato", "spaghetti", "honey"], ["muesli", "stars", "cocoa"]][aisle][j]
	const W := .184
	const H := .311
	_press = Transform2D(0, Vector2(0, H * .5))
	match food:
		"tomato":
			_spot(0, -H * .5 + .011, W * .5, .012, RIM.darkened(.25), 0, 20)
			_print(_area(-W * .5, -H * .5 + .011, W * .5, H * .5 - .013), tint)
			_spot(0, H * .5 - .013, W * .5, .015, RIM, 0, 24)
			_spot(0, H * .5 - .013, W * .44, .011, RIM.darkened(.2), 0, 24)
		"cocoa":
			_spot(0, -H * .5 + .011, W * .5, .012, tint.darkened(.2), 0, 20)
			_print(_area(-W * .5, -H * .5 + .011, W * .5, H * .5 - .03), tint)
			_print(Transform2D(0, Vector2(0, H * .5 - .024)) * Solids.plate(Vector2(W + .008, .036), .007, 2), CREAM.darkened(.12))
			_spot(0, H * .5 - .008, W * .5, .010, CREAM, 0, 24)
		"honey":
			_print(Solids.plate(Vector2(W, H), .03, 4) * Transform2D(0, Vector2(0, .026)), tint)
			_print(Transform2D(0, Vector2(0, H * .5 - .022)) * Solids.plate(Vector2(W * .84, .044), .009, 2), BRICK)
			_print(Transform2D(0, Vector2(0, H * .5 - .04)) * Solids.plate(Vector2(W * .84, .008), .003, 1), BRICK.darkened(.35))
		"muesli":
			var bag := PackedVector2Array([Vector2(-W * .47, -H * .5), Vector2(W * .47, -H * .5), Vector2(W * .5, -H * .2), Vector2(W * .47, H * .5)])
			for i in 15:
				bag.append(Vector2(W * .47 * (1.0 - i / 7.0), H * .5 - (.006 if i % 2 else 0.0)))
			_print(bag, tint)
			_print(_area(-W * .47, H * .41, W * .47, H * .43), tint.darkened(.35))
		_:
			_print(Solids.plate(Vector2(W, H), .005, 1), tint)
			_print(_area(-W * .5 + .004, H * .5 - .012, W * .5 - .004, H * .5 - .009), tint.darkened(.35))
	_front(W * .9, H * (.8 if food == "honey" else .86), tint, food, 0.0, .012)
