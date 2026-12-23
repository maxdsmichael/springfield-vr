extends RefCounted
## The fronts of the two neighbours you can visit. All dimensions are metres from the middle of the
## front door, on the face of the wall. Door, porch, roof and trim come from the shared grammar.
const Batch = preload("res://town/exteriors/batch.gd")
const Solids := preload("res://town/exteriors/solids.gd")
const Grammar = preload("res://town/exteriors/grammar.gd")
const Flora := preload("res://town/flora/flora.gd")
const INK := Color("#392635")
const PEARL := Color("#fff1cd")
const HONEY := Color("#ffc76a")
const SALMON := Color("#d99783")
const STUCCO := Color("#e6b4cb")
const GRAPE := Color("#78517d")
const TERRA := Color("#c85d3d")
const BRASS := Color("#d89840")
const SOIL := Color("#5c3f30")
# What the colours are painted on (docs/materials.md). Stucco and roof tiles stay plain.
# The two written out are the woodwork of the halls. build() adds the trim, which has the colour of the house.
const MADE := {INK: "iron", BRASS: "brass", PEARL: "painted_wood", SOIL: "soil",
		Color("#7a4b2a"): "painted_wood", Color("#4a5d80"): "painted_wood"}
const MADE_LANTERN := {INK: "iron", BRASS: "brass", HONEY: "glass"}
const MADE_BELL := {INK: "iron", BRASS: "brass", PEARL: "ivory"}

const STANDING := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)    # plate() grows up from the floor

# The outlines of the woodwork, for surround() and moulding(): out from the opening or the wall, and height.
const CASING := [Vector2(.098, -.002), Vector2(.098, .106), Vector2(.094, .114), Vector2(.086, .1165),
		Vector2(.078, .113), Vector2(.073, .104), Vector2(.068, .098), Vector2(.016, .096), Vector2(.008, .102),
		Vector2(-.003, .102), Vector2(-.010, .094), Vector2(-.010, .045)]
const SASH := [Vector2(.036, 0), Vector2(.012, 0), Vector2(.004, -.003), Vector2(0, -.011), Vector2(0, -.034)]
const JAMB := [Vector2(0, -.5), Vector2(0, .5), Vector2(.078, .5), Vector2(.086, .42), Vector2(.086, .27),
		Vector2(.078, .2), Vector2(.078, .12), Vector2(.086, .06), Vector2(.086, -.06), Vector2(.078, -.12),
		Vector2(.078, -.2), Vector2(.086, -.27), Vector2(.086, -.42), Vector2(.078, -.5)]
const HEADER := [Vector2(-.084, 0), Vector2(-.084, .112), Vector2(.028, .112), Vector2(.033, .108), Vector2(.033, .098),
		Vector2(.026, .092), Vector2(.018, .086), Vector2(.012, .074), Vector2(.008, .064), Vector2(0, .062),
		Vector2(0, .012), Vector2(-.006, .004), Vector2(-.016, 0)]
const DRIP := [Vector2(-.1, 0), Vector2(-.1, .034), Vector2(.012, .030), Vector2(.022, .026), Vector2(.027, .018),
		Vector2(.025, .008), Vector2(.018, .002), Vector2(.004, 0)]
const LOUVRE := [Vector2(-.030, .022), Vector2(-.027, .034), Vector2(.027, -.018), Vector2(.033, -.027),
		Vector2(.029, -.034), Vector2(.020, -.032)]

var _wall: Batch
var _trim: Batch
var _lights: Node
var _bay_glass: StaticBody3D
var _base: Transform3D
var _holes: Array[Rect2] = []
var _paint: Color
var _tiles: Color
var _line: Color
var _made := {}

enum View { ROOM, BAY, UPSTAIRS, CURTAIN }


func build(shell: RefCounted, detail: RefCounted, lights: Node, w: float, h: float,
		flanders: bool, architecture: Node3D) -> void:
	_wall = shell as Batch
	_trim = detail as Batch
	_lights = lights
	_base = _wall.frame
	_holes.clear()
	_paint = SALMON if flanders else STUCCO
	_tiles = GRAPE if flanders else TERRA
	_line = Grammar.trim(_tiles)
	_made = MADE.duplicate()
	_made[_line] = "painted_wood"
	_made[_paint.lightened(0.28)] = "painted_metal"    # the garage door
	_made[PEARL.darkened(0.05)] = "linen"    # drawn curtains, a shade of the painted sills
	_use(_made)
	if flanders:
		_next_door(h, architecture)
		_hall(Color("#f3ccba"), Color("#7a4b2a"))
	else:
		_bay_glass = StaticBody3D.new()
		_bay_glass.name = "Bay glass"
		_bay_glass.collision_layer = Layers.WORLD | Layers.HAND_WORLD
		_bay_glass.collision_mask = 0
		_bay_glass.set_meta("surface", "glass")
		architecture.add_child(_bay_glass)
		_bungalow(h)
		_hall(Color("#c4c3e8"), Color("#4a5d80"))
	_wall.frame = _base
	_trim.frame = _base
	var run := (w - 2.0) * 0.5
	var case: float = Grammar.DOOR_HALF + Grammar.CASING
	var b := _solid()
	for side: int in [-1, 1]:
		_wall.pierced(side * (1.0 + run * 0.5), h * 0.5, 0, run, h, _paint, _holes)
		var x := side * (w / 2 + case) / 2
		_wall.panel(x, 0.17, 0.011, w / 2 - case, 0.34, _paint.darkened(0.31))
		# A sloping board throws the rain off the foot of the wall.
		var end := (w / 2 - case) / 2
		moulding(b, [Vector3(x - end, .36, 0), Vector3(x + end, .36, 0)], [Vector2(0, -.022), Vector2(0, .030),
				Vector2(.024, .020), Vector2(.032, .012), Vector2(.032, -.002), Vector2(.026, -.010),
				Vector2(.014, -.014), Vector2(.012, -.022)], _line)
		_trim.box(Vector3(side * (w / 2 - 0.09), h / 2, 0.013), Vector3(0.18, h, 0.026), _paint.darkened(0.16))
	b.stamp(_trim)
	_wall.pierced(0, (h + 2.3) / 2, 0, 2, h - 2.3, _paint, _holes)
	if flanders:
		_holes.append(Rect2(-case, 0, 2 * case, Grammar.DOOR_TALL + 0.1))
		_clapboards(w, h)
	_doorway()
	_lantern()
	_bell()
	_use({})    # the next house draws into the same two batches


func _use(table: Dictionary) -> void:
	_wall.made = table
	_trim.made = table


# Curved and moulded parts are drawn in here first and then stamped on the wall.
func _solid(more := {}) -> Solids:
	var b := Solids.new()
	b.made = _made.merged(more, true)
	return b


# A plate with round corners that grows out of the wall. Each layer is (how far its edge has moved in, height,
# corner radius), and a Color paints what follows. The last layer gets a lid, unless something else fills it.
static func plate(b: Solids, at: Vector3, size: Vector2, layers: Array, steps := 3, lid := true) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	for layer: Variant in layers + ([Vector3(minf(size.x, size.y) * .5, layers[-1].y, 0)] if lid else []):
		if layer is Color:
			tint = layer
			continue
		var ring := PackedVector3Array()
		for p in Solids.plate(size - Vector2.ONE * layer.x * 2.0, layer.z, steps):
			ring.push_back(at + Vector3(p.x, p.y, layer.y))
		rings.push_back(ring)
		tints.push_back(tint)
	b.skin(rings, tints, Vector3.RIGHT if size.x > size.y else Vector3.UP)


# A mitred frame round an opening. The profile runs from its outer edge over the face and into the opening.
static func surround(b: Solids, at: Vector3, opening: Vector2, profile: Array, tint: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	for p: Vector2 in profile:
		var ring := PackedVector3Array()
		for corner: Vector2 in [Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
			var q := corner * (opening * .5 + Vector2.ONE * p.x)
			ring.append_array([at + Vector3(q.x, q.y, p.y), at + Vector3(q.x, q.y, p.y)])
		rings.push_back(ring)
	b.skin(rings, _one(tint, rings.size()))


# A moulding: an outline carried along a level line, with mitred corners. The outline starts at the bottom of its
# back and runs up, over and down the front. `soft` takes the edge off both ends, and below zero they stay open.
# `flush` ends lie flat on the wall. Answers its rings, for whoever closes the middle.
static func moulding(b: Solids, path: Array, outline: Array, tint: Color, soft := 0.0,
		flush := false) -> Array[PackedVector3Array]:
	var rings: Array[PackedVector3Array] = []
	var last := path.size() - 1
	var hub := Vector2.ZERO
	for p: Vector2 in outline:
		hub += p / outline.size()
	for i in last + 1:
		var before: Vector3 = (path[maxi(i, 1)] - path[maxi(i - 1, 0)]).normalized()
		var after: Vector3 = (path[mini(i + 1, last)] - path[mini(i, last - 1)]).normalized()
		var out := Vector3.RIGHT if flush and i in [0, last] else (before + after).cross(Vector3.UP)
		out /= out.dot(after.cross(Vector3.UP))
		var stops := [[path[i], 0.0]]
		if soft > 0.0 and i == 0:
			stops = [[path[i], soft], [path[i] + after * soft, 0.0]]
		elif soft > 0.0 and i == last:
			stops = [[path[i] - before * soft, 0.0], [path[i], soft]]
		elif i > 0 and i < last:
			stops.append(stops[0])    # twice, which keeps the mitre sharp
		for stop: Array in stops:
			var ring := PackedVector3Array()
			for p: Vector2 in outline:
				var q := p.move_toward(hub, stop[1])
				var at: Vector3 = stop[0] + out * q.x + Vector3.UP * q.y
				ring.append_array([at, at])    # skin() then rounds a gentle turn and keeps a sharp one
			rings.push_back(ring)
	b.skin(rings, _one(tint, rings.size()), path[1] - path[0])
	if soft >= 0.0 and not flush:
		var cut := Geometry2D.triangulate_polygon(PackedVector2Array(outline))
		for ring in [rings[0], rings[-1]]:
			var way: Vector3 = path[0] - path[1] if ring == rings[0] else path[-1] - path[-2]
			for k in range(0, cut.size(), 3):
				Grammar.plate(b, way, tint, ring[cut[k] * 2], ring[cut[k + 1] * 2], ring[cut[k + 2] * 2])
	return rings


static func _one(tint: Color, count: int) -> PackedColorArray:
	var tints := PackedColorArray()
	tints.resize(count)
	tints.fill(tint)
	return tints


# The line of a moulding that comes out of the wall, runs along the front and goes back in.
static func round_the(at: Vector3, half: float, depth: float) -> Array:
	return [at + Vector3(-half, 0, 0), at + Vector3(-half, 0, depth), at + Vector3(half, 0, depth), at + Vector3(half, 0, 0)]


# A bracket with a hollow curve, as an outline that hangs from its line.
static func bracket(reach: float, drop: float) -> Array:
	var outline := [Vector2(0, -drop), Vector2.ZERO, Vector2(reach, 0)]
	for i in 8:
		var a := PI * .5 * (1.0 - i / 7.0)
		outline.append(Vector2(reach - cos(a) * (reach - .034), sin(a) * (drop - .028) - drop))
	return outline


# A round-headed screw with its slot. It looks towards +Z.
static func screw(b: Solids, at: Vector3, r: float, tint: Color) -> void:
	b.turn(at, Vector3.BACK, [tint, Vector2(r, 0), Vector2(r * .9, r * .4), Vector2(r * .55, r * .7), Vector2(0, r * .8)], 12)
	b.box(at + Vector3.BACK * r * .72, Vector3(r * 1.3, r * .26, r * .2), tint.darkened(.6))


# A nail or a bolt with a round head. It looks towards +Z too.
static func nail(b: Solids, at: Vector3, r: float, tint: Color) -> void:
	b.turn(at, Vector3.BACK, [tint, Vector2(r, 0), Vector2(r * .92, r * .35), Vector2(r * .6, r * .65), Vector2(0, r * .8)], 12)


# Lapped boards, up to the door casing. Each leans out over the one below, so its edge throws a line of shade.
func _clapboards(w: float, h: float) -> void:
	var b := _solid({_paint: "painted_wood"})
	for row in range(1, ceili(h / .224)):
		var low := maxf(row * .224, .37)
		var high := minf((row + 1) * .224, h)
		b.pierced(0, low - .006, .0062, w, .012, _paint.darkened(.3), _holes)
		var first := b._points.size()
		b.pierced(0, (low + high) / 2, 0, w, high - low, _paint, _holes)
		for i in range(first, b._points.size()):
			b._points[i].z = lerpf(.019, .004, b._points[i].y / .224 - row)
			b._normals[i] = Vector3(0, .015, .224).normalized()
	b.stamp(_trim)


# The room leaves an opening 2.0 by 2.3. Fill it in round a single door, level with the wall. The leaf
# and the colliders in entrances.gd read the same numbers.
func _doorway() -> void:
	var half: float = Grammar.DOOR_HALF
	var tall: float = Grammar.DOOR_TALL
	var case: float = Grammar.CASING
	var thick: float = Grammar.FACE
	var b := _solid()
	for side: int in [-1, 1]:
		_wall.box(Vector3(side * (1 + half) / 2, 1.15, -thick / 2), Vector3(1 - half, 2.3, thick), _paint)
		_jamb(b, side * (half + case / 2), case, tall)
	_wall.box(Vector3(0, (tall + 2.3) / 2, -thick / 2), Vector3(2 * half, 2.3 - tall, thick), _paint)
	moulding(b, round_the(Vector3(0, tall, 0), half + case + 0.004, 0.086), HEADER, _line)
	# A sill bridges the gap between the hall floor and the porch slab.
	moulding(b, [Vector3(-half, 0, -0.085), Vector3(half, 0, -0.085)], [Vector2(0, -.012), Vector2(0, .014),
			Vector2(.012, .018), Vector2(.146, .018), Vector2(.160, .013), Vector2(.168, .003), Vector2(.170, -.012)],
			_line.darkened(0.3))
	b.box(Vector3(0, 0.0175, 0.052), Vector3(2 * half - 0.01, 0.007, 0.024), BRASS)
	b.stamp(_wall)


# An upright with a bead down its middle. It stands on a plain block that takes the kicks.
func _jamb(b: Solids, x: float, w: float, top: float) -> void:
	b.frame = Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(x, 0, 0))
	moulding(b, [Vector3.ZERO, Vector3(top, 0, 0)],
			JAMB.map(func(p: Vector2) -> Vector2: return Vector2(p.x, p.y * w)), _line, -1.0)
	b.frame = Transform3D.IDENTITY
	b.edge = 0.006
	b.box(Vector3(x + signf(x) * 0.004, 0.09, 0.0475), Vector3(w + 0.008, 0.18, 0.095), _line)


# The same wall seen from the hall, in the room's own paint with its skirting and a door casing.
func _hall(paint: Color, wood: Color) -> void:
	var half: float = Grammar.DOOR_HALF
	var tall: float = Grammar.DOOR_TALL
	var case: float = Grammar.CASING
	for side: int in [-1, 1]:
		_wall.box(Vector3(side * (1 + half) / 2, 1.15, -0.0675), Vector3(1 - half, 2.3, 0.005), paint)
		_trim.box(Vector3(side * (1 + half + case) / 2, 0.05, -0.0775),
				Vector3(1 - half - case, 0.1, 0.015), wood)
		_trim.box(Vector3(side * (half + case / 2), tall / 2, -0.08), Vector3(case, tall, 0.02), wood)
	_wall.box(Vector3(0, (tall + 2.3) / 2, -0.0675), Vector3(2 * half, 2.3 - tall, 0.005), paint)
	_trim.box(Vector3(0, tall + case / 2, -0.08), Vector3(2 * (half + case), case, 0.02), wood)


# The lamp stands between the door and the porch post, where the night light expects it. A cage of brass
# with a pane in each side, an iron roof that lets the heat out at the top, and a plate that holds it to the wall.
func _lantern() -> void:
	var p := Vector3(-0.89, 1.98, 0.125)
	var b := _solid(MADE_LANTERN)
	plate(b, Vector3(0, -.012, -p.z), Vector2(.15, .43), [INK, Vector3(0, 0, .05), Vector3(0, .022, .05),
			Vector3(.004, .027, .046), Vector3(.014, .029, .036)], 5)
	for side: int in [-1, 1]:
		screw(b, Vector3(0, -.012 + side * .186, -p.z + .029), .010, BRASS)
		b.rod(Vector3(0, side * .118, -p.z + .02), Vector3(0, side * .118, -.05), .017, INK, 12)
	b.frame = Transform3D(STANDING, Vector3.ZERO)
	plate(b, Vector3.ZERO, Vector2(.184, .164), [HONEY, Vector3(0, -.115, .01), Vector3(0, .115, .01)], 2, false)
	plate(b, Vector3.ZERO, Vector2(.246, .234), [INK, Vector3(.117, -.166, 0), Vector3(.062, -.166, .02),
			Vector3(.030, -.157, .014), Vector3(.010, -.145, .012), Vector3(.002, -.139, .012), Vector3(0, -.132, .012),
			Vector3(0, -.113, .012), Vector3(.003, -.107, .012), Vector3(.009, -.105, .010)])
	plate(b, Vector3.ZERO, Vector2(.246, .234), [INK, Vector3(.040, .106, .010), Vector3(.004, .106, .012),
			Vector3(0, .110, .012), Vector3(0, .124, .012), Vector3(.004, .130, .012), Vector3(.018, .135, .012),
			Vector3(.038, .144, .014), Vector3(.057, .157, .016), Vector3(.071, .173, .018), Vector3(.078, .190, .020)])
	b.frame = Transform3D.IDENTITY
	b.turn(Vector3.ZERO, Vector3.UP, [INK, Vector2(.034, .186), Vector2(.034, .197), Vector2(.043, .200),
			Vector2(.045, .204), Vector2(.043, .208), Vector2(.028, .216), Vector2(.014, .221), BRASS, Vector2(.010, .222),
			Vector2(.010, .227), Vector2(.015, .231), Vector2(.018, .238), Vector2(.016, .246), Vector2(.009, .253),
			Vector2(0, .256)], 18)
	b.turn(Vector3.ZERO, Vector3.DOWN, [INK, Vector2(.034, .162), Vector2(.031, .173), Vector2(.018, .181), BRASS,
			Vector2(.010, .182), Vector2(.013, .188), Vector2(.014, .194), Vector2(.011, .201), Vector2(0, .206)], 18)
	b.edge = .005
	for x: float in [-.087, .087]:
		for z: float in [-.077, .077]:
			b.box(Vector3(x, 0, z), Vector3(.018, .216, .018), BRASS)
	# The bulb in its brass socket shows through each pane. It is almost flat, or it would poke through the glow
	# that the night puts on the front.
	var bulb := _solid(MADE_LANTERN)
	bulb.sweep(PackedVector3Array([Vector3(0, -.114, 0), Vector3(0, .04, 0)]), [BRASS, Vector2(.029, 0), Vector2(.029, .005),
			Vector2(.025, .009), Vector2(.014, .013), Vector2(.012, .020), Vector2(.012, .050), Vector2(.015, .053),
			Vector2(.015, .061), Vector2(.012, .065), HONEY.lightened(.22), Vector2(.013, .066), Vector2(.020, .076),
			Vector2(.027, .091), Vector2(.029, .105), Vector2(.026, .120), Vector2(.018, .134), Vector2(.009, .145),
			Vector2(0, .152)], 16, Vector2(1, .15), Vector3.RIGHT)
	for turn: int in [-1, 0, 1]:
		var way := Basis(Vector3.UP, turn * PI / 2)
		bulb.stamp(b, Transform3D(way, way * Vector3.BACK * (.092 if turn else .082)))
	b.stamp(_wall, Transform3D(Basis.IDENTITY, p))
	_lights.entry(_base, 0.0, false)
	if not _lights.get("_batch"):
		return
	# That lights the front only. The sides have the same tint, so they come on with it.
	var lit := Color(Color("fff2b4"), (251 + posmod(hash(_base.origin), 4)) / 255.0)
	for side: int in [-1, 1]:
		var a := p + Vector3(side * .097, -.0975, side * .068)
		var c := p + Vector3(side * .097, -.0975, side * -.068)
		_lights.highlight(_base, a, c, c + Vector3.UP * .195, a + Vector3.UP * .195, lit)


func _bell() -> void:
	var b := _solid(MADE_BELL)
	plate(b, Vector3.ZERO, Vector2(.106, .168), [_line, Vector3(0, 0, .012), Vector3(0, .018, .012),
			Vector3(.002, .023, .012), Vector3(.007, .025, .010)])
	plate(b, Vector3(0, 0, .025), Vector2(.074, .132), [BRASS, Vector3(0, 0, .024), Vector3(0, .003, .024),
			Vector3(.002, .006, .022), Vector3(.008, .009, .018), Vector3(.012, .009, .014)], 5)
	for side: int in [-1, 1]:
		screw(b, Vector3(0, side * .050, .034), .0055, BRASS)
	b.turn(Vector3(0, 0, .034), Vector3.BACK, [BRASS, Vector2(.027, 0), Vector2(.027, .003), Vector2(.0245, .007),
			Vector2(.0215, .008), Vector2(.0195, .006), Vector2(.0195, .002), PEARL, Vector2(.0185, .002),
			Vector2(.0185, .008), Vector2(.0165, .0125), Vector2(.0115, .016), Vector2(.006, .0175), Vector2(0, .018)], 28)
	b.stamp(_trim, Transform3D(Basis.IDENTITY, Vector3(.82, 1.15, 0)))


# Tall and tidy: every window lines up over or beside the door, and the garage is a wing to the west.
func _next_door(h: float, architecture: Node3D) -> void:
	# Where flowers stand under a window, its sill is shallower and leaves them room.
	_sash(-2.11, 1.69, 1.29, 1.41, 2, View.ROOM, 0.135)
	_sash(2.25, 1.69, 1.1, 1.41, 2, View.CURTAIN, 0.135)
	var belt := _solid({_tiles: "painted_wood"})    # a board in the colour of the roof
	moulding(belt, [Vector3(-3.565, h / 2 + 0.3, 0), Vector3(3.565, h / 2 + 0.3, 0)], [Vector2(0, -.065),
			Vector2(0, .068), Vector2(.036, .062), Vector2(.047, .057), Vector2(.050, .049), Vector2(.046, .041),
			Vector2(.037, .037), Vector2(.036, -.048), Vector2(.032, -.058), Vector2(.022, -.065)], _tiles)
	belt.stamp(_wall)
	var shutters := {-1: _shutter(1.34, -1), 1: _shutter(1.34, 1)}
	var trough := _trough()
	var green := Flora.Planter.new()
	# The butterflies draw lots among the tulips of the town. These stay out of it, or all of them would move.
	var tulips: Array = Flora.Stock.rooted.get_or_add(&"tulip", [])
	var known := tulips.size()
	for x: float in [-2.11, 2.25]:
		_flower_box(trough, green, x, 0.85)
		_sash(x, 4.15, 1.06, 1.34, 2, View.UPSTAIRS)
		for side: int in [-1, 1]:
			shutters[side].stamp(_wall, Transform3D(Basis.IDENTITY, Vector3(x + side * 0.69, 4.15, 0)))
	_sash(0, 4.265, 1.41, 1.11, 2, View.UPSTAIRS, 0.135)
	_flower_box(trough, green, 0, 3.53)
	tulips.resize(known)
	green.finish(architecture, "Window boxes", 0.0)
	_porch("flanders", h)
	_garage("flanders")


# Low and wide: a hipped porch, a bay window and a garage at the end of a long drive.
func _bungalow(h: float) -> void:
	_sash(-3.81, 1.62, 1.16, 1.52, 1, View.ROOM, 0.0)
	_sash(-2.60, 1.62, 1.16, 1.52, 1, View.ROOM, 0.0)
	# The pair shares its post, its sill and the board under it.
	var pair := _solid()
	pair.edge = 0.012
	pair.box(Vector3(-3.205, 1.62, 0.047), Vector3(0.076, 1.505, 0.094), _line)
	_dress(pair, Vector3(-3.205, 1.62, 0), 2.37, 1.52, 0.2)
	moulding(pair, round_the(Vector3(-3.205, 0.722, 0), 1.2, 0.17), [Vector2(-.16, 0), Vector2(-.16, .1),
			Vector2(.018, .1), Vector2(.022, .092), Vector2(.020, .083), Vector2(.012, .076), Vector2(.006, .062),
			Vector2(0, .054), Vector2(0, .014), Vector2(-.005, .004), Vector2(-.015, 0)], _line)
	for x: float in [-4.16, -3.205, -2.25]:
		moulding(pair, [Vector3(x - .034, 0.722, 0), Vector3(x + .034, 0.722, 0)], bracket(.15, .17), _line, .005)
	pair.stamp(_wall)
	_bay(1.867, 0.998)
	_porch("milhouse", h)
	_garage("milhouse")
	_chime(Vector3(-1.6, 2.29, 1.46))


# Five tubes round a clapper, in the corner of the porch, out of the way of heads.
func _chime(hub: Vector3) -> void:
	var b := _solid()
	b.hoop(hub + Vector3.UP * .192, Vector3.BACK, .015, .0032, INK, 16, 6)
	b.turn(hub, Vector3.UP, [_line, Vector2.ZERO, Vector2(.097, 0), Vector2(.104, .004), Vector2(.106, .011),
			Vector2(.103, .018), Vector2(.095, .021), Vector2(.092, .029), Vector2(.085, .036), Vector2(.074, .039),
			Vector2(0, .039)], 32)
	var metal := _solid({_line: "painted_metal"})
	for i in 5:
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * i / 5) * 0.079
		if i < 3:
			var knot := Vector3.BACK.rotated(Vector3.UP, TAU * i / 3) * .068
			b.strut(hub + knot + Vector3.UP * .034, hub + Vector3.UP * .180, .0022, INK)
		var top := hub + way - Vector3.UP * (0.094 + 0.015 * i)
		b.strut(top - Vector3.UP * .004, hub + way, .0022, INK)
		var long := 0.262 + i * 0.017
		var tint := BRASS if i % 2 else _line
		metal.turn(top, Vector3.DOWN, [tint, Vector2.ZERO, Vector2(.0145, 0), Vector2(.0165, .001), Vector2(.017, .003),
				Vector2(.017, long - .002), Vector2(.0162, long), Vector2(.0142, long), tint.darkened(.6),
				Vector2(.0142, long - .05), Vector2(0, long - .05)], 16)
	b.strut(hub - Vector3.UP * .27, hub, .0022, INK)
	b.turn(hub - Vector3.UP * .262, Vector3.UP, [_line, Vector2.ZERO, Vector2(.030, 0), Vector2(.036, .003),
			Vector2(.038, .009), Vector2(.036, .015), Vector2(.030, .018), Vector2(0, .018)], 20)
	b.stamp(_trim)
	metal.stamp(_trim)


func _porch(id: String, h: float) -> void:
	var xs: Array = Grammar.porch_posts(id)
	var under: float = Grammar.PORCH_UNDER
	var reach: float = Grammar.PORCH_REACH
	var eave: float = Grammar.PORCH_EAVE
	var left: float = xs[0] - Grammar.PORCH_END
	var right: float = xs[1] + Grammar.PORCH_END
	var beam: float = under - Grammar.BEAM
	var z: float = reach - Grammar.POST / 2
	# The corners of a post are planed off between its foot and its head, where people brush past.
	var post := _solid()
	post.frame = Transform3D(STANDING, Vector3.ZERO)
	var layers := [_line]
	for step: Array in [[0, 0, 8], [0, 76, 8], [3, 84, 8], [11, 89, 9], [13, 96, 9], [19, 108, 9], [30, 118, 8],
			[30, 260, 8], [30, 330, 27], [30, 1990, 27], [30, 2060, 8], [30, 2130, 8], [25, 2137, 10], [23, 2146, 10],
			[25, 2155, 10], [30, 2162, 8], [30, 2246, 8], [27, 2272, 8], [18, 2296, 8], [4, 2314, 8], [0, 2322, 8],
			[0, 2372, 8], [4, 2380, 6]]:
		layers.append(Vector3(step[0], step[1], step[2]) * .001)
	plate(post, Vector3.ZERO, Vector2.ONE * (Grammar.POST + 0.06), layers, 2)
	var b := _solid({_tiles: "painted_wood"})
	for side: int in [-1, 1]:
		var x: float = xs[(side + 1) / 2]
		post.stamp(_wall, Transform3D(Basis.IDENTITY, Vector3(x, 0, z)))
		# A curved knee under the beam, above the height of heads.
		var way := Vector3(0, 0, side) * .024
		var at := Vector3(x - side * .055, beam + .004, z)
		moulding(b, [at - way, at + way], bracket(.27, .25), _line, .006)
	moulding(b, [Vector3(left, beam, z - .06), Vector3(right, beam, z - .06)], [Vector2(0, .008), Vector2(0, .12),
			Vector2(.12, .12), Vector2(.12, .038), Vector2(.112, .031), Vector2(.112, .010), Vector2(.104, 0),
			Vector2(.010, 0)], _line, .006)
	# Tongue and groove boards close the roof from below.
	var wide := right - left
	var count := roundi(wide / .12)
	var planks := [Vector2(0, -.008), Vector2.ZERO, Vector2(wide, 0), Vector2(wide, -.008)]
	for i in range(count - 1, 0, -1):
		var seam := wide * i / count
		planks.append_array([Vector2(seam + .007, -.008), Vector2(seam, -.001), Vector2(seam - .007, -.008)])
	moulding(b, [Vector3(left, under, z - .06), Vector3(left, under, 0)], planks, _tiles.darkened(Grammar.UNDER_DARK), -1.0)
	# A hollow strip covers their ends at the wall.
	moulding(b, [Vector3(left, under, 0), Vector3(right, under, 0)], [Vector2(0, -.058), Vector2(0, -.004), Vector2(.056, -.004),
			Vector2(.056, -.013), Vector2(.050, -.017), Vector2(.040, -.022), Vector2(.032, -.031), Vector2(.028, -.043),
			Vector2(.027, -.054), Vector2(.023, -.058)], _line, .004)
	b.stamp(_wall)
	_wall.frame = _base.translated_local(Vector3.UP * under)
	_trim.frame = _wall.frame
	if id == "flanders":
		Grammar.gable(_wall, _trim, Rect2(left, 0, right - left, reach + 0.01),
				Vector4(eave, eave, 0, eave), tan(deg_to_rad(Grammar.PITCH_PORCH)), _tiles, _paint)
	else:
		Grammar.hip(_wall, _trim, left - eave, right + eave, reach + eave,
				Grammar.low_hip(right - left + 2 * eave, h), _tiles)
	_wall.frame = _base
	_trim.frame = _base


# A garage with its gable to the street, as on number 742. Flanders' leans on the house to its east.
func _garage(id: String) -> void:
	var plan: Rect2 = Grammar.GARAGES[id]
	var w := plan.size.x
	var d := plan.size.y
	var h: float = Grammar.GARAGE_WALL
	_wall.frame = _base.translated_local(Vector3(plan.get_center().x, 0, plan.end.y))
	_trim.frame = _wall.frame
	_wall.box(Vector3(0, h / 2, -d / 2), Vector3(w, h, d), _paint)
	_wall.box(Vector3(0, 0.17, -d / 2), Vector3(w + 0.022, 0.34, d + 0.022), _paint.darkened(0.31))
	_trim.box(Vector3(0, 0.355, -d / 2), Vector3(w + 0.034, 0.03, d + 0.034), _line)
	_garage_door()
	_gutter(Vector3(-w / 2, h, -d), d)
	_wall.frame = _wall.frame.translated_local(Vector3.UP * (h + 0.006))
	_trim.frame = _wall.frame
	var peak := Grammar.gable(_wall, _trim, Rect2(-w / 2, -d, w, d), Vector4(Grammar.EAVE,
			0.0 if id == "flanders" else Grammar.EAVE, Grammar.VERGE, Grammar.VERGE),
			tan(deg_to_rad(Grammar.PITCH_PORCH)), _tiles, _paint)
	# A louvred vent, high in the gable.
	var vent := _solid({_tiles: "painted_wood"})
	surround(vent, Vector3.ZERO, Vector2(.42, .36), [Vector2(.05, -.01), Vector2(.05, .042), Vector2(.045, .049),
			Vector2(.036, .051), Vector2(.012, .049), Vector2(.004, .045), Vector2(0, .036), Vector2(0, 0)], _line)
	vent.panel(0, 0, .002, .44, .38, _line.darkened(.5))
	for i in 5:
		var y := (i - 2) * .072
		moulding(vent, [Vector3(-.213, y, .022), Vector3(.213, y, .022)],
				LOUVRE.map(func(p: Vector2) -> Vector2: return p * Vector2(.7, 1.0)), _tiles.darkened(.2), -1.0)
	vent.stamp(_wall, Transform3D(Basis.IDENTITY, Vector3(0, peak * 0.45, 0)))
	if id == "flanders":
		# This long side faces the cross street, so it gets a window too. It is not part of the front
		# wall, so its opening is dropped again.
		_wall.frame = _base * Transform3D(Basis(Vector3.UP, -PI / 2),
				Vector3(plan.position.x, 0, plan.get_center().y))
		_trim.frame = _wall.frame
		_sash(0, 1.62, 1.3, 1.1, 2, View.CURTAIN)
		_holes.pop_back()
	_wall.frame = _base
	_trim.frame = _base


# Five sections of pressed steel that roll up under the roof. The joints between them show the colour of the trim.
func _garage_door() -> void:
	var door := _paint.lightened(0.28)
	var wide: float = Grammar.DRIVE
	var b := _solid()
	b.panel(0, 1.1, 0.006, wide, 2.2, _line.darkened(0.3))
	for side: int in [-1, 1]:
		_jamb(b, side * (wide / 2 + 0.06), 0.12, 2.1)
	moulding(b, round_the(Vector3(0, 2.085, 0), wide / 2 + 0.124, 0.086), HEADER, _line)
	# The handle to lift it by, and the lock.
	plate(b, Vector3(0, .382, .034), Vector2(.224, .046), [INK, Vector3(0, 0, .014), Vector3(0, .003, .014),
			Vector3(.003, .006, .011), Vector3(.007, .0065, .007)], 4)
	b.pipe(Solids.bend([Vector3(-.072, .382, .038), Vector3(-.072, .382, .080), Vector3(.072, .382, .080),
			Vector3(.072, .382, .038)], .024, .262), .009, .009, INK, 12)
	for side: int in [-1, 1]:
		screw(b, Vector3(side * .096, .382, .0405), .006, INK.lightened(.3))
	b.turn(Vector3(0, .633, .034), Vector3.BACK, [BRASS, Vector2(.030, 0), Vector2(.030, .003), Vector2(.027, .007),
			Vector2(.017, .009), Vector2(.015, .013), Vector2(.011, .015), Vector2(0, .0155)], 24)
	b.box(Vector3(0, .633, .0492), Vector3(.0035, .013, .002), INK)
	b.stamp(_wall)
	var seal := _solid({INK: "rubber"})
	seal.edge = 0.007
	seal.box(Vector3(0, 0.007, 0.020), Vector3(wide, 0.026, 0.036), INK)
	seal.stamp(_wall)
	var section := _solid()
	var pressed := []
	for k in 4:
		pressed.append(Rect2((k - 1.5) * wide * 0.24 - wide * 0.105, -0.135, wide * 0.21, 0.27))
	section.pierced(0, 0, .034, wide, .390, door, pressed)
	for part: Rect2 in pressed:
		plate(section, Vector3(part.get_center().x, 0, .034), part.size, [door.darkened(0.16), Vector3.ZERO,
				Vector3(.010, -.012, .014), Vector3(.022, -.012, .014), door.lightened(0.1), Vector3(.046, -.002, .014),
				Vector3(.054, 0, .012)], 2)
	for rim: Array in [[.195, [Vector2.ZERO, Vector2(0, .010), Vector2(.022, .010), Vector2(.030, .0075), Vector2(.034, 0)]],
			[-.195, [Vector2(0, -.010), Vector2.ZERO, Vector2(.034, 0), Vector2(.030, -.0075), Vector2(.022, -.010)]]]:
		moulding(section, [Vector3(-wide / 2, rim[0], 0), Vector3(wide / 2, rim[0], 0)], rim[1], door, -1.0)
	for j in 5:
		section.stamp(_wall, Transform3D(Basis.IDENTITY, Vector3(0, 0.215 + j * 0.418, 0)))


# A gutter with a rolled lip along the open side. Its pipe bends back to the wall and ends in a shoe.
func _gutter(corner: Vector3, d: float) -> void:
	var b := _solid({_line: "painted_metal"})
	var over: float = Grammar.VERGE - .03
	var from := corner + Vector3(.005 - Grammar.EAVE, -.01, -over)
	var to := from + Vector3.BACK * (d + over * 2)
	var front := [Vector2(.122, .040), Vector2(.118, .018), Vector2(.104, -.012), Vector2(.088, -.034),
			Vector2(.080, -.052), Vector2(.070, -.060)]
	moulding(b, [from, to], [Vector2(0, -.060), Vector2(0, .060), Vector2(.004, .060), Vector2(.004, -.054),
			Vector2(.066, -.054), Vector2(.076, -.046), Vector2(.084, -.030), Vector2(.100, -.008), Vector2(.113, .020),
			Vector2(.117, .044), Vector2(.117, .054), Vector2(.122, .061), Vector2(.129, .060), Vector2(.133, .053),
			Vector2(.130, .045)] + front, _line)
	for end: Vector3 in [from, to]:
		moulding(b, [end - Vector3.BACK * .004, end + Vector3.BACK * .004],
				[Vector2(0, -.060), Vector2(0, .056), Vector2(.118, .056)] + front, _line)
	var z := corner.z + d - .24
	var out := corner.x - .064
	var path := Solids.bend([Vector3(from.x - .036, corner.y - .066, z), Vector3(from.x - .036, corner.y - .15, z),
			Vector3(out, corner.y - .43, z), Vector3(out, .19, z), Vector3(out - .10, .085, z)], .085, .262)
	var end := Solids.length(path)
	b.sweep(path, [_line, Vector2(.046, 0), Vector2(.046, .032), Vector2(.0405, .038), Vector2(.0405, end - .030),
			Vector2(.045, end - .024), Vector2(.045, end), Vector2(.040, end), _line.darkened(.6), Vector2(.040, end - .06),
			Vector2(0, end - .06)], 16)
	b.edge = .004
	for y: float in [1.0, corner.y - .62]:
		b.turn(Vector3(out, y - .016, z), Vector3.UP, [_line, Vector2(.040, 0), Vector2(.0455, .0015), Vector2(.047, .006),
				Vector2(.047, .026), Vector2(.0455, .0305), Vector2(.040, .032)], 16)
		b.box(Vector3(corner.x - .009, y, z), Vector3(.018, .032, .160), _line)
	b.stamp(_wall)


func _bay(x: float, w: float) -> void:
	# Two wall openings straddle the foyer pier. Glass sits only on the
	# three outer faces, leaving a single shared bay beyond the pier.
	_holes.append(Rect2(1.09, 1.39, .61, .77))
	_holes.append(Rect2(1.90, 1.04, .74, 1.12))
	var front := 0.422
	var outer := 0.353
	var left := x - w / 2
	var right := x + w / 2
	_wall.frame = _base.translated_local(Vector3(0, 0, front))
	_trim.frame = _wall.frame
	_sash(x, 1.601, w, 1.334, 2, View.BAY)
	for side: int in [-1, 1]:
		var corner := left if side < 0 else right
		var span := Vector2(outer, front).length()
		var pivot := Vector3(corner + side * outer / 2, 0, front / 2)
		var yaw := Basis(Vector3.UP, side * atan2(front, outer))
		_wall.frame = _base * Transform3D(yaw, pivot)
		_trim.frame = _wall.frame
		_sash(0, 1.601, span, 1.334, 1, View.BAY)
	_wall.frame = _base
	_trim.frame = _base
	var b := _solid({TERRA: "clay"})
	# A slim turned column fills each corner, where the casings of two panes stand apart.
	for side: int in [-1, 1]:
		var way := Vector3.BACK + Vector3(side * front, 0, outer).normalized()
		b.turn(Vector3(left if side < 0 else right, .962, front) + way.normalized() * .084, Vector3.UP, [_line,
				Vector2(.058, 0), Vector2(.058, .030), Vector2(.054, .037), Vector2(.058, .045), Vector2(.0595, .053),
				Vector2(.057, .061), Vector2(.049, .068), Vector2(.046, .080), Vector2(.043, .110), Vector2(.043, 1.150),
				Vector2(.045, 1.156), Vector2(.050, 1.160), Vector2(.052, 1.167), Vector2(.050, 1.174), Vector2(.045, 1.178),
				Vector2(.044, 1.200), Vector2(.049, 1.225), Vector2(.058, 1.240), Vector2(.060, 1.248), Vector2(.060, 1.300)], 18)
	# One continuous sill follows all three panes, including the mitres. Rain runs off its slope, and a hollow
	# under its nose makes the drops fall clear of the wall.
	var ledge := PackedVector3Array([
		Vector3(left - outer - 0.234, 0.896, -0.005),
		Vector3(left - 0.094, 0.896, front + 0.2),
		Vector3(right + 0.094, 0.896, front + 0.2),
		Vector3(right + outer + 0.234, 0.896, -0.005)])
	var up := Vector3.UP * 0.076
	var rings := moulding(b, Array(ledge), [Vector2(-.150, -.045), Vector2(-.150, .076), Vector2(-.030, .069),
			Vector2(-.013, .065), Vector2(-.003, .056), Vector2(0, .044), Vector2(-.003, .032), Vector2(-.012, .023),
			Vector2(-.032, .019), Vector2(-.058, .017), Vector2(-.062, .002), Vector2(-.072, -.018), Vector2(-.090, -.034),
			Vector2(-.112, -.043), Vector2(-.124, -.045)], PEARL, -1.0, true)
	b.face(rings[0][2], rings[1][2], rings[3][2], PEARL, rings[5][2])
	b.face(rings[5][0], rings[3][0], rings[1][0], PEARL, rings[0][0])
	for at: float in [left + .10, right - .10]:
		moulding(b, [Vector3(at - .034, .853, 0), Vector3(at + .034, .853, 0)], bracket(.44, .27), _line, .006)
	var slab := ConvexPolygonShape3D.new()
	var points := ledge.duplicate()
	for point in ledge:
		points.append(point + up)
	slab.points = points
	_bay_shape(_base, slab)
	# Hipped red hood over the three projecting window faces, tiled in courses that lap each other.
	var eave := w / 2 + 0.374
	var lip := eave + 0.026    # the lowest course drips clear of the board under it
	var low := [Vector3(x - lip, 2.318, -0.008), Vector3(x - lip, 2.318, 0.651),
			Vector3(x + lip, 2.318, 0.651), Vector3(x + lip, 2.318, -0.008)]
	var peak_left := Vector3(left, 2.711, -0.009)
	var peak_right := Vector3(right, 2.711, -0.009)
	var high := [peak_left, peak_left, peak_right, peak_right]
	for i in 5:
		for k in 3:
			var tint := TERRA.darkened([.14, 0.0, .1][k])
			var a: Vector3 = low[k].lerp(high[k], i / 5.0)
			var c: Vector3 = low[k + 1].lerp(high[k + 1], i / 5.0)
			var over_a: Vector3 = low[k].lerp(high[k], i / 5.0 + .022) + Vector3.UP * .017
			var over_c: Vector3 = low[k + 1].lerp(high[k + 1], i / 5.0 + .022) + Vector3.UP * .017
			b.face(a, c, c + Vector3.UP * .012, TERRA.darkened(.3), a + Vector3.UP * .012)
			b.face(a + Vector3.UP * .012, c + Vector3.UP * .012, over_c, tint.lightened(.12), over_a)
			b.face(over_a, over_c, low[k + 1].lerp(high[k + 1], (i + 1) / 5.0) + Vector3.UP * .002, tint,
					low[k].lerp(high[k], (i + 1) / 5.0) + Vector3.UP * .002)
	Grammar.plate(b, Vector3.DOWN, TERRA.darkened(.4), low[0], low[1], low[2], low[3])    # or the lip would show the wall
	for hip: Array in [[low[1], peak_left], [low[2], peak_right]]:
		b.pipe(PackedVector3Array([hip[0] + Vector3.UP * .012, hip[1] + Vector3.UP * .010]), .024, .020, TERRA.darkened(.1), 14)
		b.ball(hip[0] + Vector3.UP * .014, Vector3.ONE * .030, TERRA.darkened(.1), 16, 8)
	# Lead closes the joint with the wall.
	moulding(b, [peak_left - Vector3.RIGHT * .03, peak_right + Vector3.RIGHT * .03], [Vector2(0, -.03), Vector2(0, .034),
			Vector2(.013, .034), Vector2(.019, .028), Vector2(.019, .010), Vector2(.034, -.012), Vector2(.034, -.03)], _line, .004)
	moulding(b, round_the(Vector3(x, 2.2505, 0), eave, .627), [Vector2(-.060, 0), Vector2(-.060, .069), Vector2(.012, .069),
			Vector2(.018, .064), Vector2(.018, .052), Vector2(.012, .045), Vector2(.005, .036), Vector2(.001, .026),
			Vector2(0, .006), Vector2(-.006, 0)], _line)
	Grammar.plate(b, Vector3.DOWN, _line, Vector3(x - eave + .05, 2.252, 0), Vector3(x + eave - .05, 2.252, 0),
			Vector3(x + eave - .05, 2.252, .577), Vector3(x - eave + .05, 2.252, .577))
	b.stamp(_wall)
	var hood := BoxShape3D.new()
	hood.size = Vector3(eave * 2, .069, .644)
	_bay_shape(_base.translated_local(Vector3(x, 2.285, .305)), hood)


func _bay_shape(at: Transform3D, shape: Shape3D) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = at
	_bay_glass.add_child(collision)


# `sill` is how far the board under the window comes out. At 0 the window has no boards of its own.
func _sash(x: float, y: float, w: float, h: float, panes: int, view := View.ROOM, sill := 0.2) -> void:
	var opening := Vector2(w - .21, h - .21)
	var b := _solid()
	if view != View.BAY:
		_holes.append(Rect2(Vector2(x, y) - opening * .5, opening))
	match view:
		View.ROOM:
			# Match the room's pane collider halfway through its 60 mm wall.
			_lights.clear(_wall.frame, x, y, opening.x, opening.y, -.035)
		View.BAY:
			_lights.clear(_wall.frame, x, y, opening.x, opening.y, .017)
			# Extend each box 2 cm under the corner posts so there is
			# no diagonal gap between panes, even at the mitres.
			var sheet := BoxShape3D.new()
			sheet.size = Vector3(w + .04, h, .016)
			_bay_shape(_wall.frame.translated_local(Vector3(x, y, .017)), sheet)
		View.UPSTAIRS:
			_lights.recess(_wall.frame, x, y, opening.x, opening.y, .017, 1.24)
		View.CURTAIN:
			# The room behind has no opening here, so these curtains stay drawn.
			_lights.recess(_wall.frame, x, y, opening.x, opening.y, .03, .04)
			_curtain(b, opening)
	var back := -.025 if view == View.BAY else -.005
	surround(b, Vector3.ZERO, opening, [Vector2(0, .06), Vector2(0, back), Vector2(.105, back)], _line.darkened(.35))
	surround(b, Vector3.ZERO, opening, CASING, _line)
	# Two frames slide past each other, the upper one in front. Each is (its foot, its head, its face).
	var top := opening.y / 2
	var meet := h * .129
	var frames := [Vector3(-top, meet + .026, .050), Vector3(meet - .026, top, .080)]
	if view == View.BAY:
		frames = [Vector3(-top, top, .080)]    # this one does not open
	b.edge = .012
	for pane: Vector3 in frames:
		var middle := (pane.x + pane.y) / 2
		surround(b, Vector3(0, middle, pane.z), Vector2(opening.x, pane.y - pane.x) - Vector2.ONE * .072, SASH, _line)
		for i in range(1, panes):
			b.box(Vector3(opening.x * (float(i) / panes - .5), middle, pane.z - .017),
					Vector3(.052, pane.y - pane.x - .05, .034), _line)
	if view == View.BAY:
		for side: int in [-1, 1]:
			b.box(Vector3(0, side * opening.y / 6, .061), Vector3(opening.x - .05, .041, .034), _line)
	else:
		b.box(Vector3(0, meet, .068), Vector3(opening.x, .056, .038), _line)
		if sill > 0.0:
			_dress(b, Vector3.ZERO, w, h, sill)
	b.stamp(_wall, Transform3D(Basis.IDENTITY, Vector3(x, y, 0)))


# The board that keeps the rain off a window, and the sill that throws it clear of the wall.
func _dress(b: Solids, at: Vector3, w: float, h: float, sill: float) -> void:
	moulding(b, round_the(at + Vector3.UP * (h / 2 - .010), w / 2 - .004, .108), DRIP, _line)
	var foot := at + Vector3.DOWN * h / 2
	var end := Vector3.RIGHT * (w / 2 + .0245)
	moulding(b, [foot - end, foot + end], [Vector2(-.014, -.036), Vector2(-.014, .038), Vector2(.05, .036),
			Vector2(sill - .026, .027), Vector2(sill - .010, .022), Vector2(sill - .002, .012), Vector2(sill, -.001),
			Vector2(sill - .004, -.013), Vector2(sill - .014, -.021), Vector2(sill - .034, -.023),
			Vector2(sill - .040, -.036)], PEARL, .005)


# Drawn curtains hang in soft folds just behind the glass.
func _curtain(b: Solids, opening: Vector2) -> void:
	var rings: Array[PackedVector3Array] = []
	for y: float in [-opening.y / 2, opening.y / 2]:
		var ring := PackedVector3Array([Vector3(opening.x / 2, y, -.004), Vector3(-opening.x / 2, y, -.004)])
		for i in 65:
			var fold := TAU * i / 8.0
			ring.push_back(Vector3((i / 64.0 - .5) * opening.x, y, .009 + .009 * sin(fold + .8 * sin(fold * .37))))
		rings.push_back(ring)
	b.skin(rings, _one(PEARL.darkened(.05), 2), Vector3.UP)


# A louvred shutter, hooked back against the wall. `side` says on which side of the window it hangs.
func _shutter(height: float, side: int) -> Solids:
	var b := _solid({_tiles: "painted_wood"})
	b.edge = .007
	for edge: int in [-1, 1]:
		b.box(Vector3(edge * .1145, 0, .052), Vector3(.046, height, .078), _tiles)
	for rail: Vector2 in [Vector2(height / 2 - .036, .072), Vector2(0, .066), Vector2(.046 - height / 2, .092)]:
		b.box(Vector3(0, rail.x, .050), Vector3(.19, rail.y, .070), _tiles)
	b.panel(0, 0, .026, .19, height - .12, _tiles.darkened(.55))    # clear of the boards of the wall
	for half: int in [-1, 1]:
		for i in 7:
			var y := half * (.080 + i * .0765)
			moulding(b, [Vector3(-.094, y, .050), Vector3(.094, y, .050)], LOUVRE, _tiles.lightened(.11), -1.0)
	for y: float in [-.46, .46]:
		b.turn(Vector3(-side * .147, y - .038, .078), Vector3.UP, [INK, Vector2.ZERO, Vector2(.0085, 0), Vector2(.011, .003),
				Vector2(.011, .073), Vector2(.0085, .076), Vector2(0, .076)], 12)
		b.box(Vector3(-side * .112, y, .093), Vector3(.070, .036, .007), INK)
	# An iron hook on the wall keeps the wind from slamming it.
	var foot := Vector3(side * .03, -height / 2 - .012, 0)
	b.pipe(Solids.bend([foot, foot + Vector3(0, 0, .104), foot + Vector3(0, .040, .104)], .016, .262), .0055, .0045, INK, 10)
	b.turn(foot, Vector3.BACK, [INK, Vector2(.015, 0), Vector2(.015, .022), Vector2(.012, .026), Vector2(.005, .027)], 14)
	return b


# A trough of painted boards on two brackets, with a round rim and earth in it.
func _trough() -> Solids:
	var b := _solid()
	b.frame = Transform3D(STANDING, Vector3(0, 0, .135))
	plate(b, Vector3.ZERO, Vector2(1.624, .281), [_line, Vector3(.1405, -.091, 0), Vector3(.026, -.091, .008),
			Vector3(.018, -.087, .010), Vector3(.014, -.078, .012), Vector3(.008, -.024, .012),
			_line.darkened(.4), Vector3(.0135, -.019, .012), Vector3(.0135, -.014, .012), Vector3(.007, -.009, .012),
			_line, Vector3(.001, .043, .012), _line.lightened(.21), Vector3(-.011, .043, .014), Vector3(-.0155, .048, .014),
			Vector3(-.016, .054, .014), Vector3(-.016, .084, .014), Vector3(-.0125, .092, .014), Vector3(-.005, .0965, .014),
			Vector3(.013, .0965, .010), Vector3(.020, .093, .008), Vector3(.022, .086, .008), Vector3(.022, .058, .008),
			SOIL, Vector3(.030, .057, .008), Vector3(.060, .064, .008), Vector3(.100, .067, .004)])
	b.frame = Transform3D.IDENTITY
	for x: float in [-.56, .56]:
		moulding(b, [Vector3(x - .026, -.089, 0), Vector3(x + .026, -.089, 0)], bracket(.225, .19), _line, .005)
	return b


# Tulips in two colours over a low cushion that stays green all winter.
func _flower_box(trough: Solids, green: Flora.Planter, x: float, y: float) -> void:
	trough.stamp(_wall, Transform3D(Basis.IDENTITY, Vector3(x, y, 0)))
	# The box is long and narrow, so a clump turns its narrow side to the wall and leans out a little.
	var lean := _base.basis * Basis(Vector3.RIGHT, .08) * Basis.from_scale(Vector3(1, 1, .74))
	for i in 6:
		green.add(&"tulip", _base * Vector3(x + (i - 2.5) * .25, y + .058, .190), deg_to_rad(36 + 180 * (i % 2)),
				.55 + .04 * sin(i * 2.1 + x), 3 * absi(i * 7 + roundi(x * 9)) + (1 if i % 3 else 2), Vector3(1, 1.12, 1), lean)
	for i in 5:
		green.add(&"drift", _base * Vector3(x + (i - 2) * .31, y + .046, .186), i * 1.3, .36,
				Flora.dyed(Flora.Dye.CREAM, i), Vector3.ONE, _base.basis * Basis.from_scale(Vector3(1, .8, .33)))
