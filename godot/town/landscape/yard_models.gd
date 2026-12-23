extends RefCounted
## The fences, beds and ornaments of the yards. landscape.gd says where they stand. Each is drawn once for every
## size and colour it comes in, and copied from then on. In its own frame x runs to the right, y is up from the
## lawn and z comes out of its front.

const Batch := preload("res://town/exteriors/batch.gd")
const Solids := preload("res://town/exteriors/solids.gd")

const BARK := Color("#68402c")
const CEDAR := Color("#9c5a38")
const REDWOOD := Color("#824432")
const HONEY := Color("#c28750")
const WEATHERED := Color("#b7977d")
const IVORY := Color("#f9efd6")
const CREAM := Color("#ffedbe")
const STONE := Color("#b49a8c")
const LIMESTONE := Color("#dfd5c5")
const CLAY := Color("#bc5d3e")
const BRICK := Color("#a85240")
const SOIL := Color("#4c3228")
const MULCH := Color("#634332")
const CONCRETE := Color("#a9abb8")
const IRON := Color("#3b384a")
const STEEL := Color("#6d7788")
const GALVANIZED := Color("#b8c2cb")
const BRASS := Color("#d8a944")
const RUBBER := Color("#252433")
const HOSE_GREEN := Color("#338b4c")
const WATER_BLUE := Color("#74bad6")
const SKY_CLOTH := Color("#7ec4e6")

# What the colours are painted on (docs/materials.md).
const MADE := {
	CEDAR: "timber", REDWOOD: "timber", HONEY: "timber", WEATHERED: "timber",
	Color(0.642824, 0.404706, 0.282039): "timber",    # CEDAR.lightened(0.08), which a fence shades again
	IVORY: "painted_wood", CREAM: "painted_wood",
	STONE: "stone", LIMESTONE: "stone", BRICK: "brick", CLAY: "clay", SOIL: "soil", MULCH: "soil", IRON: "iron",
}
const MADE_BATH := {STONE: "stone", LIMESTONE: "stone", WATER_BLUE: "glass"}
const MADE_BIRDHOUSE := {
	BARK: "timber", CEDAR: "timber", IVORY: "painted_wood",
	Color("#ef688b"): "painted_wood", Color("#ffcc53"): "painted_wood", Color("#df594e"): "painted_wood",
	Color("#fff0d4"): "painted_wood", Color("#ae8be1"): "painted_wood", Color("#f48c46"): "painted_wood",
}
const MADE_HOSE := {
	HOSE_GREEN: "rubber", RUBBER: "rubber", CLAY: "rubber", BRASS: "brass", IRON: "iron", STEEL: "painted_metal",
	GALVANIZED: "galvanised", CONCRETE: "concrete", IVORY: "painted_metal", WATER_BLUE: "glass",
	Color("#e05344"): "painted_metal", Color("#e9b53b"): "painted_metal",
}
const MADE_LINE := {GALVANIZED: "galvanised", STEEL: "galvanised", IVORY: "denim"}    # the line is rope

var yard: Array[Batch] = []    # the block that is being planted: what is seen from afar, from near and from close by
var _far: Solids               # the same three for the prop that is being drawn
var _mid: Solids
var _near: Solids
var _drawn := {}


func _put(label: String, made: Dictionary, draw: Callable, at: Vector3) -> void:
	if not _drawn.has(label):
		var parts: Array[Solids] = [Solids.new(), Solids.new(), Solids.new()]
		for part in parts:
			part.made = made
		_far = parts[0]
		_mid = parts[1]
		_near = parts[2]
		draw.call()
		_drawn[label] = parts
	for i in 3:
		var part: Solids = _drawn[label][i]
		if part._points:
			part.stamp(yard[i], Transform3D(Basis.IDENTITY, at))


# --- FENCES AND WALLS ---

func picket_fence(at: Vector3, width: float, paint: Color, scalloped: bool, skip_post: int) -> void:
	_put("pickets %.3f %s %s %d" % [width, paint.to_html(), scalloped, skip_post], MADE,
			_draw_picket_fence.bind(width, paint, scalloped, skip_post), at)


func _draw_picket_fence(width: float, paint: Color, scalloped: bool, skip_post: int) -> void:
	var post := .145
	var from := width * -.5 + (0.0 if skip_post == -1 else post)
	var to := width * .5 - (0.0 if skip_post == 1 else post)
	for side: int in [-1, 1]:
		if side != skip_post:
			_rise(_far, _up(side * (width - post) * .5), Solids.plate(Vector2.ONE * post, .010, 1), [
					paint, Vector2(-.011, -.03), Vector2(-.011, .068), Vector2(0, .085), Vector2(0, .815),
					Vector2(-.007, .823), Vector2(-.007, .833), Vector2(0, .841), Vector2(0, .866),
					paint.lightened(.06), Vector2(-.015, .882), Vector2(-.026, .887), Vector2(-.026, .903),
					Vector2(-.020, .910), Vector2(INF, .936)])
	var rails: Array[float] = [.22, .58]
	for y in rails:
		_timber(_far, _along(from, y, 0), Vector2(.064, .068), to - from, paint.darkened(.14), .012)
	var clear := to - from - .06
	var pieces := maxi(2, floori(clear / .195))
	for i in pieces:
		var x := (from + to) * .5 + clear * ((i + .5) / pieces - .5)
		var h := .82 - .15 * sin(PI * i / (pieces - 1)) if scalloped else .78
		var half: Array[Vector2] = [Vector2(.056, .04), Vector2(.056, h - .008), Vector2(.0505, h + .010),
				Vector2(.0110, h + .0775), Vector2(.0055, h + .0855)]
		var outline := PackedVector2Array(half)
		outline.push_back(Vector2(0, h + .088))
		for k in range(half.size() - 1, -1, -1):
			outline.push_back(Vector2(-half[k].x, half[k].y))
		_rise(_far, Transform3D(Basis.IDENTITY, Vector3(x, 0, .034)), outline, [paint, Vector2(INF, 0), Vector2.ZERO,
				Vector2(0, .032), Vector2(.006, .038), Vector2(INF, .038)], Vector3.UP)
		for y in rails:
			_nail(Vector3(x, y, .072), Vector3.BACK, .0075, paint.darkened(.16))


func split_rail_fence(at: Vector3, width: float, wood: Color) -> void:
	_put("split rails %.3f %s" % [width, wood.to_html()], MADE, _draw_split_rail_fence.bind(width, wood), at)


# Posts and rails as an axe leaves them: no two corners alike, and the rails cut down to a tenon that sits in the post.
func _draw_split_rail_fence(width: float, wood: Color) -> void:
	var bays := maxi(1, roundi(width / 1.95))
	var bay := width / bays
	var hewn := PackedVector2Array([Vector2(1, -.70), Vector2(1, .66), Vector2(.72, 1), Vector2(-.62, 1),
			Vector2(-1, .74), Vector2(-1, -.58), Vector2(-.68, -1), Vector2(.76, -1)])
	var split := PackedVector2Array()    # a wedge out of a log: five flat sides
	var corners: Array[Vector2] = [Vector2(.028, -.029), Vector2(.022, .021), Vector2(.001, .039), Vector2(-.028, .024), Vector2(-.023, -.039)]
	for i in 5:
		split.push_back(corners[i].move_toward(corners[i - 1], .005))
		split.push_back(corners[i].move_toward(corners[(i + 1) % 5], .005))
	var cut := wood.lightened(.08)
	for i in bays + 1:
		var x := width * -.5 + i * bay
		_rise(_far, _up(x), Transform2D(PI * .5 * (i * 3 % 4), Vector2.ONE * .0675, 0, Vector2.ZERO) * hewn, [
				wood.darkened(.10), Vector2(-.003, -.03), Vector2(.002, .15), Vector2(-.003, .46), Vector2(.001, .75),
				Vector2(0, .835), cut, Vector2(.006, .850), Vector2(.020, .873), Vector2(.029, .879),
				wood, Vector2(.035, .880), cut, Vector2(INF, .884)])
		if i == bays:
			break
		var long := bay - .135 + .05
		for k in 2:
			var y: float = [.30, .62][k]
			var bow := Vector2(.010 * _odd(i, k), .012 * _odd(k + 5, i))
			var rings: Array[PackedVector3Array] = []
			var tints := PackedColorArray()
			# How far along, and how wide and how high it is there.
			for stop: Vector3 in [Vector3(0, .80, .56), Vector3(.045, .82, .58), Vector3(.18, 1, 1), Vector3(long * .36, 1.03, 1.05),
					Vector3(long * .7, .96, .96), Vector3(long - .20, 1.02, 1.02), Vector3(long - .045, .82, .58), Vector3(long, .80, .56)]:
				var ring := PackedVector3Array()
				var off := bow * sin(PI * stop.x / long)
				for p in split:
					var q := p.rotated(PI * ((i + k) % 2) + .12 * _odd(i + 9, k) * sin(PI * stop.x / long)) * Vector2(stop.y, stop.z) + off
					ring.push_back(Vector3(q.x, q.y, stop.x))
				rings.push_back(ring)
				tints.push_back(wood.lightened(.05 * k))
			_far.frame = _along(x + .0675 - .025, y, 0)
			_far.skin(rings, tints, Vector3.BACK)
			_far.frame = Transform3D.IDENTITY
			for side: float in [-1.0, 1.0]:    # the hole that the tenon sits in
				_rise(_near, Transform3D(Basis(Vector3.UP, side * PI * .5), Vector3(x + bay * .5 - side * (bay * .5 - .0675), y, 0)),
						Solids.plate(Vector2(.056, .060), .012, 1), [wood.darkened(.58), Vector2(0, .0015), Vector2(INF, .0015)])


func stone_wall(at: Vector3, width: float, tone: Color) -> void:
	_put("wall %.3f %s" % [width, tone.to_html()], MADE, _draw_stone_wall.bind(width, tone), at)


# Rough stones in three courses round a core of mortar, under a coping of flat slabs.
func _draw_stone_wall(width: float, tone: Color) -> void:
	var body := maxf(.20, width - .60)
	var mortar := tone.darkened(.38)
	_far.box(Vector3(0, .195, 0), Vector3(body + .06, .45, .204), mortar)
	_far.edge = .015
	var beds: Array[float] = [-.03, .150, .294, .428]
	for c in 3:
		var n := maxi(1, roundi(body / .40) + c % 2)
		var cuts := _cuts(body * -.5, body * .5, n, c)
		for i in n:
			var dice := _odd(c + 11, i)
			_stone(Vector3((cuts[i] + cuts[i + 1]) * .5, (beds[c] + beds[c + 1]) * .5, 0),
					Vector3(cuts[i + 1] - cuts[i] - .010, beds[c + 1] - beds[c] - .009, .241 + .007 * dice),
					tone.darkened(.045 * (absi(hash(Vector2i(c, i))) % 4) - .05), dice)
	var slabs := maxi(1, roundi(body / .60))
	var joints := _cuts(body * -.5, body * .5, slabs, 7)
	_far.edge = .011
	for i in slabs:
		_far.box(Vector3((joints[i] + joints[i + 1]) * .5, .458, 0), Vector3(joints[i + 1] - joints[i] - .006, .056, .30),
				LIMESTONE.darkened(.03 * (i * 2 % 3)))
	for side: int in [-1, 1]:
		var x := side * (width * .5 - .15)
		_far.edge = 0.0
		_far.box(Vector3(x, .25, 0), Vector3(.272, .57, .272), mortar)
		_far.edge = .015
		var high: Array[float] = [-.03, .172, .358, .540]
		for c in 3:
			for half: int in [-1, 1]:    # two stones to a course, and the next course lies across them
				var part := .30 * (.5 + .11 * half) - .008
				var off := half * (.30 - part) * .5
				var lies := c % 2 == 0
				_stone(Vector3(x + (off if lies else 0.0), (high[c] + high[c + 1]) * .5, 0.0 if lies else off),
						Vector3(part if lies else .30, high[c + 1] - high[c] - .009, .30 if lies else part),
						tone.darkened(.03 + .05 * ((c + half + side + 2) % 3)), 0.0)
		_far.edge = 0.0
		_rise(_far, _up(x), Solids.plate(Vector2.ONE * .35, .014, 1), [LIMESTONE, Vector2(.03, .538), Vector2(.006, .540),
				Vector2(0, .547), Vector2(0, .571), Vector2(.008, .580), Vector2(INF, .597)])


func privacy_fence(at: Vector3, width: float, height: float, wood: Color) -> void:
	_put("boards %.3f %.3f %s" % [width, height, wood.to_html()], MADE, _draw_privacy_fence.bind(width, height, wood), at)


func _draw_privacy_fence(width: float, height: float, wood: Color) -> void:
	var bays := maxi(1, roundi(width / 2.15))
	var bay := width / bays
	var post := .13
	var clear := bay - post
	for i in bays + 1:
		var x := width * -.5 + i * bay
		_rise(_far, _up(x, 0, -.02), Solids.plate(Vector2.ONE * post, .010, 1), [wood.darkened(.16), Vector2(0, -.03),
				Vector2(0, height + .048), wood.lightened(.08), Vector2(-.012, height + .060), Vector2(-.020, height + .064),
				Vector2(-.020, height + .080), Vector2(-.015, height + .086), Vector2(INF, height + .108)])
		if i == bays:
			break
		var rails: Array[float] = [height - .18, height * .54, .28]
		for y in rails:
			_timber(_far, _along(x + post * .5, y, -.018), Vector2(.052, .072), clear, wood.darkened(.14), .009)
		_timber(_far, _along(x + post * .5, .062, .053), Vector2(.022, .150), clear, wood.darkened(.08), .007)
		var boards := maxi(3, floori(clear / .182))
		var pitch := clear / boards
		for b in boards:
			var at := x + post * .5 + (b + .5) * pitch
			_timber(_far, _up(at, -.02, .026), Vector2(pitch - .014, .032), height + .02,
					wood.lightened(.035 * ((b + i) % 3) - .03), .008)
			for r in 2:
				for side: float in [-1.0, 1.0]:
					_nail(Vector3(at + side * pitch * .27, rails[r], .042), Vector3.BACK, .0065, wood.darkened(.45))
		_mid.edge = .009
		_mid.box(Vector3(x + bay * .5, height + .022, .012), Vector3(bay - .004, .044, .115), wood.lightened(.07))
		_mid.edge = 0.0


# --- BEDS ---

# A kerb of the stuff that `kerb` is the colour of, with a low mound of soil inside.
func bed(at: Vector3, size: Vector2, high: float, thick: float, kerb: Color, soil: Color, soil_y: float) -> void:
	_put("bed %s %.3f %s %s" % [size, high, kerb.to_html(), soil.to_html()], MADE,
			_draw_bed.bind(size, high, thick, kerb, soil, soil_y), at)


func _draw_bed(size: Vector2, high: float, thick: float, kerb: Color, soil: Color, soil_y: float) -> void:
	match kerb:
		CLAY:
			_draw_trough(size, high, thick, kerb, soil_y)
		CEDAR:
			_draw_sleepers(size, high, thick, kerb)
		BRICK when high < .2:
			_core(size, -.025, high - .066, thick, kerb.darkened(.42))
			_lay(size, -.004, high - .067, 1, .235, kerb, 0.0)
			_kerbstones(size, high - .065, high, thick, .235, kerb, .008, 0.0)
		BRICK:
			_core(size, -.025, high, thick, kerb.darkened(.42))
			_lay(size, 0.0, high, 4, .255, kerb, 0.0)
		_ when high < .2:
			_kerbstones(size, -.025, high, thick, .285, kerb, .020, 1.0)
		_:
			_core(size, -.025, high, thick, kerb.darkened(.36))
			_lay(size, 0.0, high, 2, .42, kerb, .022)
	_draw_soil(size - Vector2.ONE * (thick * 2.0 - .03), soil_y, soil)


# Four plain walls that carry the faces of the stones and fill the joints.
func _core(size: Vector2, low: float, high: float, thick: float, tone: Color) -> void:
	var y := (low + high) * .5
	var out := size - Vector2.ONE * .02
	for side: float in [-1.0, 1.0]:
		_far.box(Vector3(0, y, side * (out.y - thick + .01) * .5), Vector3(out.x, high - low, thick - .01), tone)
		_far.box(Vector3(side * (out.x - thick + .01) * .5, y, 0), Vector3(thick - .01, high - low, size.y - thick * 2.0), tone)


# Courses of brick or cut stone on the four outer faces of the core. Every second course begins with half a piece.
# Only the faces are drawn, for nobody sees the rest.
func _lay(size: Vector2, low: float, high: float, courses: int, long: float, tone: Color, round_off: float) -> void:
	var rise := (high - low) / courses
	for side in 4:
		var wide := size.x if side % 2 == 0 else size.y
		var turn := Transform3D(Basis(Vector3.UP, side * PI * .5), Vector3.ZERO)
		var out := (size.y if side % 2 == 0 else size.x) * .5
		var whole := maxi(1, roundi(wide / long))
		for c in courses:
			for i in whole + c % 2:
				var a := wide * (maxf(i - .5 * (c % 2), 0) / whole - .5)
				var b := wide * (minf(i + 1 - .5 * (c % 2), whole) / whole - .5)
				var half := Vector2(b - a, rise) * .5 - Vector2.ONE * .005
				var face := Solids.plate(half * 2.0, round_off, 2) if round_off > 0.0 else PackedVector2Array(
						[Vector2(half.x, -half.y), half, Vector2(-half.x, half.y), -half])
				for k in face.size():    # where two sides of the bed meet, a round stone would leave a hole
					if i == (whole + c % 2 - 1 if face[k].x > 0.0 else 0):
						face[k] = half * face[k].sign()
				_rise(_far, turn * Transform3D(Basis.IDENTITY, Vector3((a + b) * .5, low + rise * (c + .5), out - .010)), face,
						[_shade(tone, side * 31 + c, i), Vector2(0, 0), Vector2(.006, .010), Vector2(INF, .010)], Vector3.RIGHT)


# One row of whole stones or bricks. `loose`: how unevenly they are cut and set.
func _kerbstones(size: Vector2, low: float, high: float, thick: float, long: float, tone: Color, soft: float, loose: float) -> void:
	_far.edge = soft
	for side in 4:
		var wide := size.x if side % 2 == 0 else size.y - thick * 2.0
		var out := (size.y if side % 2 == 0 else size.x) * .5 - thick * .5
		var n := maxi(1, roundi(wide / long))
		var cuts := _cuts(wide * -.5, wide * .5, n, side + 3, loose)
		_far.frame = Transform3D(Basis(Vector3.UP, side * PI * .5), Vector3.ZERO)
		for i in n:
			var dice := _odd(side + 21, i) * loose
			_stone(Vector3((cuts[i] + cuts[i + 1]) * .5, (low + high + .008 * dice) * .5, out + .003 * dice),
					Vector3(cuts[i + 1] - cuts[i] - .008, high - low + .008 * dice, thick), _shade(tone, side, i), dice * 1.5)
	_far.frame = Transform3D.IDENTITY
	_far.edge = 0.0


# Two boards on edge between short posts, bolted through.
func _draw_sleepers(size: Vector2, high: float, thick: float, wood: Color) -> void:
	var reach := (size - Vector2.ONE * thick) * .5
	var stops: Array[float] = [-reach.x, reach.x]
	if size.x > 1.9:
		stops.insert(1, 0.0)
	for z: float in [-reach.y, reach.y]:
		for i in stops.size():
			_rise(_far, _up(stops[i], 0, z), Solids.plate(Vector2.ONE * thick, .010, 1), [wood, Vector2(0, -.03),
					Vector2(0, high + .008), wood.lightened(.10), Vector2(.012, high + .020), Vector2(INF, high + .023)])
			_bolt(Vector3(stops[i], high * .55, z + signf(z) * thick * .5), Vector3(0, 0, z))
			if i:
				_boards(Vector3(stops[i - 1], 0, z), Vector3(stops[i], 0, z), high, thick, wood, i)
	for x: float in [-reach.x, reach.x]:
		_boards(Vector3(x, 0, -reach.y), Vector3(x, 0, reach.y), high, thick, wood, 3)
		for z: float in [-reach.y, reach.y]:
			_bolt(Vector3(x + signf(x) * thick * .5, high * .55, z), Vector3(x, 0, 0))


func _boards(from: Vector3, to: Vector3, high: float, thick: float, wood: Color, seed: int) -> void:
	var long := from.distance_to(to) - thick
	_far.edge = .009
	for row in 2:
		var tall := (high + .025) * .5 - .003
		_far.frame = Transform3D(Basis(Vector3.UP, 0.0 if absf(to.x - from.x) > absf(to.z - from.z) else PI * .5), (from + to) * .5)
		_far.box(Vector3(0, -.025 + tall * .5 + row * (tall + .006), 0), Vector3(long + .01, tall, thick - .022),
				wood.lightened(.05 * ((row + seed) % 3)))
	_far.frame = Transform3D.IDENTITY
	_far.edge = 0.0


# A clay trough: a thick rolled rim, walls that lean in a little, and two feet that keep it off the grass.
func _draw_trough(size: Vector2, high: float, thick: float, clay: Color, soil_y: float) -> void:
	_far.edge = .010
	for side: float in [-1.0, 1.0]:
		_far.box(Vector3(side * (size.x * .5 - .16), -.002, 0), Vector3(.11, .056, size.y - .05), clay.darkened(.16))
	_far.edge = 0.0
	_rise(_far, _up(), Solids.plate(size, .050, 4), [clay, Vector2(INF, .020), Vector2(.034, .020), Vector2(.026, .028),
			Vector2(.013, high - .056), clay.lightened(.06), Vector2(.002, high - .046), Vector2(0, high - .038),
			Vector2(0, high - .010), Vector2(.008, high), Vector2(thick - .022, high), Vector2(thick - .012, high - .010),
			clay.darkened(.10), Vector2(thick - .008, soil_y - .01)])


# A loaf of earth, a little uneven. It touches the kerb all round and rises towards the middle.
func _draw_soil(size: Vector2, y: float, tone: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var steps := maxi(4, ceili(size.x / .26))
	for i in steps + 1:
		var z := size.x * i / steps
		var swell := sqrt(sin(PI * clampf(i, .35, steps - .35) / steps))
		var ring := PackedVector3Array([Vector3(size.y * .5, y - .03, z)])
		for k in 5:
			var lift := (.020 * swell + .005 * _odd(i, k + 40)) * sin(PI * k / 4.0)
			ring.push_back(Vector3(size.y * (.5 - k / 4.0), y - .004 + lift, z))
		ring.push_back(Vector3(size.y * -.5, y - .03, z))
		rings.push_back(ring)
		tints.push_back(tone)
	_far.frame = _along(size.x * -.5, 0, 0)
	_far.skin(rings, tints, Vector3.BACK)
	_far.frame = Transform3D.IDENTITY


# The lip on a planter: flat stones with their joints, 3 cm proud of the wall.
func coping(at: Vector3, width: float, tone: Color) -> void:
	_put("coping %.3f %s" % [width, tone.to_html()], MADE, _draw_coping.bind(width, tone), at)


func _draw_coping(width: float, tone: Color) -> void:
	var n := maxi(2, roundi((width + .06) / .46))
	_mid.edge = .010
	for side: float in [-1.0, 1.0]:
		for i in n:
			var long := (width + .06) / n
			_mid.box(Vector3((i + .5 - n * .5) * long, .362, side * .245), Vector3(long - .006, .044, .11),
					tone.lightened(.09 + .025 * ((i * 2 + (1 if side > 0 else 0)) % 3)))
		_mid.box(Vector3(side * (width * .5 - .025), .362, 0), Vector3(.11, .044, .374), tone.lightened(.10))
	_mid.edge = 0.0


func tree_ring(at: Vector3, r: float, tone: Color) -> void:
	_put("tree ring %.3f %s" % [r, tone.to_html()], MADE, _draw_tree_ring.bind(r, tone), at)


func _draw_tree_ring(r: float, tone: Color) -> void:
	var n := roundi(TAU * r / .26)
	_far.edge = .018
	for i in n:
		var dice := _odd(i, 3)
		_far.frame = Transform3D(Basis(Vector3.UP, TAU * i / n), Vector3.ZERO)
		_stone(Vector3(0, .035 + .004 * dice, r), Vector3(TAU * r / n - .010, .12 + .008 * dice, .11), _shade(tone, i, 5), dice * 2.0)
	_far.frame = Transform3D.IDENTITY
	_far.edge = 0.0
	_far.turn(Vector3.ZERO, Vector3.UP, [MULCH, Vector2(r - .02, .030), Vector2(r - .07, .062), Vector2(r * .5, .082), Vector2(0, .096)], 24)


# --- ORNAMENTS ---

func birdbath(at: Vector3) -> void:
	_put("birdbath", MADE_BATH, _draw_birdbath, at)


func _draw_birdbath() -> void:
	_mid.turn(Vector3.ZERO, Vector3.UP, [STONE.darkened(.08), Vector2(.260, -.03), Vector2(.262, .034), Vector2(.254, .047),
			Vector2(.240, .051), Vector2(.231, .057), Vector2(.228, .080), Vector2(.214, .096), Vector2(.140, .104)], 28)
	# A pillar with a round foot, a slender waist and a ring under the bowl.
	_mid.turn(Vector3.ZERO, Vector3.UP, [LIMESTONE.darkened(.05), Vector2(.150, .094), Vector2(.158, .101), Vector2(.161, .111),
			Vector2(.158, .121), Vector2(.149, .130), Vector2(.136, .138), Vector2(.127, .148), Vector2(.121, .164), Vector2(.116, .192),
			Vector2(.110, .245), Vector2(.099, .370), Vector2(.090, .560), Vector2(.092, .578), Vector2(.100, .587), Vector2(.110, .593),
			Vector2(.116, .602), Vector2(.117, .612), Vector2(.112, .622), Vector2(.102, .630), Vector2(.096, .641), Vector2(.101, .657),
			Vector2(.130, .690)], 24)
	_mid.turn(Vector3.ZERO, Vector3.UP, [LIMESTONE, Vector2(.105, .660), Vector2(.18, .680), Vector2(.262, .706), Vector2(.322, .740),
			Vector2(.345, .762), LIMESTONE.lightened(.06), Vector2(.352, .774), Vector2(.350, .784), Vector2(.341, .791),
			Vector2(.302, .792), Vector2(.290, .787), Vector2(.283, .776), STONE.darkened(.16), Vector2(.276, .752)], 36)
	# The water is paler where it is shallow.
	_mid.turn(Vector3.ZERO, Vector3.UP, [WATER_BLUE.lightened(.22), Vector2(.281, .762), Vector2(.262, .7622), WATER_BLUE,
			Vector2(.242, .7622), WATER_BLUE.darkened(.06), Vector2(0, .7622)], 36)


func birdhouse(at: Vector3, paint: Color) -> void:
	_put("birdhouse " + paint.to_html(), MADE_BIRDHOUSE, _draw_birdhouse.bind(paint), at)


func _draw_birdhouse(paint: Color) -> void:
	_timber(_far, _up(0, -.03, 0), Vector2.ONE * .105, 1.32, BARK, .013)
	for i in 4:
		_mid.frame = Transform3D(Basis(Vector3.UP, i * PI * .5), Vector3.ZERO)
		var from := Vector3(0, 1.110, .035)
		var to := Vector3(0, 1.290, .190)
		_timber(_mid, Transform3D(Basis.looking_at(to - from, Vector3.UP, true), from), Vector2(.040, .034), from.distance_to(to), BARK.lightened(.06), .007)
	_mid.frame = Transform3D.IDENTITY
	_rise(_mid, _up(0, 1.28, 0), Solids.plate(Vector2(.48, .52), .030, 3), [IVORY, Vector2(INF, 0), Vector2(.010, 0),
			Vector2(0, .010), Vector2(0, .042), Vector2(.010, .052), Vector2(INF, .052)])

	# The walls are one piece, and the front has a real hole in it.
	var eye := Vector2(0, 1.562)
	var wall := PackedVector2Array([Vector2(.172, 1.330), Vector2(.18, 1.338), Vector2(.18, 1.562), Vector2(.18, 1.712),
			Vector2(.18, 1.712), Vector2(0, 1.877), Vector2(-.18, 1.712), Vector2(-.18, 1.712), Vector2(-.18, 1.562),
			Vector2(-.18, 1.338), Vector2(-.172, 1.330), Vector2(-.09, 1.330), Vector2(0, 1.330), Vector2(.09, 1.330)])
	var rings: Array[PackedVector3Array] = []
	for stop: Vector2 in [Vector2(1, -.18), Vector2(.03, -.18), Vector2(0, -.172), Vector2(0, .172), Vector2(.03, .18)]:
		var ring := PackedVector3Array()
		for p in wall:
			var q := p.lerp(eye, stop.x)
			ring.push_back(Vector3(q.x, q.y, stop.y))
		rings.push_back(ring)
	for stop: Vector2 in [Vector2(.062, .18), Vector2(.062, .10), Vector2(0, .10)]:
		var ring := PackedVector3Array()
		for p in wall:
			var q := eye + (p - eye).normalized() * stop.x
			ring.push_back(Vector3(q.x, q.y, stop.y))
		rings.push_back(ring)
	var dark := IRON.darkened(.7)
	_mid.skin(rings, PackedColorArray([paint, paint, paint, paint, paint, paint, dark, dark]), Vector3.UP)
	_near.turn(Vector3(0, eye.y, .177), Vector3.BACK, [IVORY, Vector2(.080, 0), Vector2(.080, .008), Vector2(.073, .015),
			Vector2(.060, .015), Vector2(.053, .008), Vector2(.053, -.04)], 22)
	_near.turn(Vector3(0, 1.457, .172), Vector3.BACK, [IVORY, Vector2(.0155, 0), Vector2(.0155, .100), Vector2(.0200, .106),
			Vector2(.0200, .118), Vector2(.0130, .127), Vector2(0, .128)], 10)

	# Three rows of thick shingles on a board, a pale board along each gable, and a round ridge.
	var slope := atan2(.165, .18)
	for side: int in [-1, 1]:
		var down := Transform3D(Basis(Vector3.BACK, -side * slope), Vector3(side * .125, 1.784, 0))
		_mid.edge = .004
		_mid.frame = down
		_mid.box(Vector3(0, -.012, 0), Vector3(.275, .018, .488), CEDAR.darkened(.26))
		for end: float in [-1.0, 1.0]:
			_mid.box(Vector3(side * -.019, -.020, end * .244), Vector3(.302, .042, .016), IVORY)    # the two meet at the peak
		_mid.edge = .006
		for row in 3:
			var n := 4 - row % 2
			var cuts := _cuts(-.258, .258, n, row + side * 5, .6)
			for i in n:
				var low := .146 - row * .088 + .005 * _odd(row + side, i)
				_mid.frame = down * Transform3D(Basis(Vector3.BACK, side * .175), Vector3(side * (low - .054), .013, (cuts[i] + cuts[i + 1]) * .5))
				_mid.box(Vector3.ZERO, Vector3(.108, .017, cuts[i + 1] - cuts[i] - .005), CEDAR.darkened(.07 + .06 * (absi(hash(Vector3i(row, i, side))) % 3)))
	_mid.frame = Transform3D.IDENTITY
	_mid.edge = 0.0
	_rise(_mid, Transform3D(Basis.IDENTITY, Vector3(0, 1.902, -.265)), Solids.plate(Vector2(.080, .050), .021, 3), [CEDAR,
			Vector2(INF, 0), Vector2(.009, 0), Vector2(0, .009), Vector2(0, .521), Vector2(.009, .530), Vector2(INF, .530)])


func trellis(at: Vector3, width: float, height: float) -> void:
	_put("trellis %.3f %.3f" % [width, height], MADE, _draw_trellis.bind(width, height), at)


func _draw_trellis(width: float, height: float) -> void:
	_mid.edge = .008
	for side: float in [-1.0, 1.0]:
		var x := side * (width * .5 - .013)    # clear of the rim of the trough
		_timber(_mid, _up(x, .15, .145), Vector2.ONE * .058, height - .14, IVORY, .009)
		for y: float in [.52, height - .16]:
			_mid.box(Vector3(x, y, .054), Vector3(.050, .050, .128), IVORY.darkened(.10))    # holds it to the wall
	_mid.box(Vector3(0, height + .072, .150), Vector3(width + .26, .036, .115), IVORY.lightened(.04))
	_mid.edge = 0.0
	# The beam under the top board has its ends sawn to a curve.
	var end := width * .5 + .08
	var half: Array[Vector2] = [Vector2(end - .062, 0), Vector2(end - .034, .005), Vector2(end - .013, .018), Vector2(end - .002, .038), Vector2(end, .060)]
	var beam := PackedVector2Array(half)
	for k in range(half.size() - 1, -1, -1):
		beam.push_back(Vector2(-half[k].x, half[k].y))
	_rise(_mid, Transform3D(Basis.IDENTITY, Vector3(0, height, .108)), beam, [IVORY, Vector2(INF, 0), Vector2(.006, 0),
			Vector2(0, .006), Vector2(0, .068), Vector2(.006, .074), Vector2(INF, .074)], Vector3.RIGHT)
	_timber(_mid, _along(width * -.5, .32, .145), Vector2(.036, .044), width, IVORY.darkened(.06), .007)

	# Upright laths, then the ones across them, and a nail where they meet.
	var inner := width - .06
	var uprights := maxi(3, floori(inner / .165))
	var span := height - .42
	var rows := maxi(4, floori(span / .185))
	for i in uprights:
		var x := inner * ((i + .5) / uprights - .5)
		_timber(_near, _up(x, .33, .136), Vector2(.030, .018), height - .32, IVORY.darkened(.05), .005)
		for j in rows:
			_nail(Vector3(x, .40 + (j + .5) * span / rows, .162), Vector3.BACK, .0065, IVORY.darkened(.24))
	for j in rows:
		_timber(_near, _along(inner * -.5 - .01, .40 + (j + .5) * span / rows, .154), Vector2(.018, .030), inner + .02, IVORY, .005)


# --- THE HOSE ---

func garden_tap(at: Vector3) -> void:
	_put("tap", MADE_HOSE, _draw_garden_tap, at)


func _draw_garden_tap() -> void:
	var x := -.22
	_mid.turn(Vector3(x, .56, -.003), Vector3.BACK, [IRON.lightened(.24), Vector2(.045, 0), Vector2(.045, .012), Vector2(.040, .018),
			Vector2(.026, .019), Vector2(.014, .030)], 22)
	for side: float in [-1.0, 1.0]:
		_near.turn(Vector3(x + side * .032, .56, .0145), Vector3.BACK, [STEEL, Vector2(.0055, 0), Vector2(0, .003)], 8)
	var spout := Solids.bend([Vector3(x, .56, .015), Vector3(x, .56, .146), Vector3(x, .484, .152)], .030, .27)
	_near.sweep(spout, [BRASS, Vector2(.0145, 0), Vector2(.0140, Solids.length(spout))], 11)
	_near.turn(Vector3(x, .56, .074), Vector3.BACK, [BRASS, Vector2(.0140, 0), Vector2(.0215, .007), Vector2(.0225, .019), Vector2(.0215, .031), Vector2(.0140, .038)], 16)
	_near.turn(Vector3(x, .566, .093), Vector3.UP, [BRASS, Vector2(.0165, 0), Vector2(.0165, .014), Vector2(.0135, .019), Vector2(.0080, .021), Vector2(.0080, .040)], 14)
	var grip := PackedVector2Array()    # four soft lobes
	for i in 24:
		grip.push_back(Vector2.from_angle(TAU * i / 24) * (.0300 + .0060 * cos(TAU * i / 6)))
	_rise(_near, _up(x, .600, .093), grip, [BRASS.lightened(.12), Vector2(INF, 0), Vector2(.004, 0), Vector2(0, .004),
			Vector2(0, .010), Vector2(.004, .014), Vector2(INF, .014)])
	_near.turn(Vector3(x, .505, .1505), Vector3.DOWN, [BRASS.darkened(.10), Vector2(.0140, 0), Vector2(.0215, .003), Vector2(.0225, .012), Vector2(.0215, .021), Vector2(.0180, .025)], 16)


# The cart that the hose is wound on. Its middle is under the reel, and the wall is 46 cm behind it.
func hose_cart(at: Vector3) -> void:
	_put("hose cart", MADE_HOSE, _draw_hose_cart, at)


func _draw_hose_cart() -> void:
	var axle := Vector3(0, .33, -.02)
	# Two bent tubes: one goes up to the grip, one down to the foot.
	_tube(_mid, Solids.bend([Vector3(-.183, .120, -.080), Vector3(-.190, .780, -.180), Vector3(.190, .780, -.180), Vector3(.183, .120, -.080)], .060, .27),
			.0145, STEEL, 9)
	_tube(_mid, Solids.bend([Vector3(-.180, .335, -.020), Vector3(-.180, .014, .130), Vector3(.180, .014, .130), Vector3(.180, .335, -.020)], .050, .27),
			.0135, STEEL, 8)
	_mid.turn(Vector3(-.128, .78, -.18), Vector3.RIGHT, [CLAY, Vector2(.0140, 0), Vector2(.0215, .006), Vector2(.0185, .024),
			Vector2(.0185, .232), Vector2(.0215, .250), Vector2(.0140, .256)], 11)
	_mid.turn(Vector3(-.120, .014, .130), Vector3.RIGHT, [RUBBER, Vector2(.0130, 0), Vector2(.0195, .005), Vector2(.0195, .235), Vector2(.0130, .240)], 9)
	_mid.strut(Vector3(-.215, .124, -.080), Vector3(.215, .124, -.080), .010, STEEL, 7)
	for side: float in [-1.0, 1.0]:
		_mid.strut(axle + Vector3(side * .184, 0, 0), Vector3(side * .185, .350, -.115), .011, STEEL, 7)
		_wheel(Vector3(side * .225, .124, -.080), Vector3(side, 0, 0))
	_draw_reel(axle)

	# From the tap it hangs to the back of the reel. The loose end sticks up at the front with its nozzle on.
	_tube(_near, Solids.bend([Vector3(-.220, .490, -.3085), Vector3(-.220, .395, -.306), Vector3(-.110, .340, -.190), Vector3(-.110, .205, -.100)],
			.10, .27), .0195, HOSE_GREEN.darkened(.08), 9)
	_tube(_near, Solids.flow([Vector3(.108, .470, -.060), Vector3(.108, .492, .010), Vector3(.108, .514, .062), Vector3(.112, .535, .115)], 2),
			.0195, HOSE_GREEN, 9)
	_near.turn(Vector3(.1115, .532, .108), Vector3(.07, .40, .92), [BRASS, Vector2(.0190, 0), Vector2(.0245, .004), Vector2(.0245, .022), Vector2(.0165, .028),
			Vector2(.0135, .075), Vector2(.0180, .083), Vector2(.0180, .096), Vector2(.0110, .098), Vector2(.0090, .080)], 14)


# Two flanges with a rolled edge, five turns of hose between them, and a crank on the right.
func _draw_reel(axle: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		var out := Vector3(side, 0, 0)
		_mid.turn(axle + out * .143, out, [GALVANIZED, Vector2(.148, -.004), Vector2(.178, -.005), Vector2(.1840, 0),
				Vector2(.178, .006), GALVANIZED.darkened(.10), Vector2(.040, .004)], 28)
		_near.turn(axle + out * .143, out, [GALVANIZED, Vector2(.056, .003), Vector2(.047, .014), Vector2(.022, .019), Vector2(.022, .050), Vector2(0, .052)], 16)
		for i in 5:
			var spot := axle + out * .1495 + Basis(out, TAU * (i + .25) / 5) * Vector3(0, .112, 0)
			_rise(_near, Transform3D(Basis(Vector3.UP, side * PI * .5), spot), _circle(.021, 12), [STEEL.darkened(.45), Vector2(0, 0), Vector2(INF, 0)])
	var coils: Array = [HOSE_GREEN, Vector2(.146, 0)]
	for k in 5:
		coils.append(HOSE_GREEN.lightened(.03 * (k % 2)))
		for p: Vector2 in [Vector2(.1645, .0115), Vector2(.1715, .0275), Vector2(.1645, .0435), Vector2(.146, .055)]:
			coils.append(p + Vector2(0, .055 * k))
	_mid.turn(axle + Vector3.LEFT * .1375, Vector3.RIGHT, coils, 24)
	var before := _near.frame
	_near.frame = before * Transform3D(Basis(Vector3.RIGHT, .9), axle + Vector3.RIGHT * .200)
	_near.edge = .003
	_near.box(Vector3(0, .042, 0), Vector3(.009, .112, .022), STEEL.lightened(.10))
	_near.edge = 0.0
	_near.turn(Vector3(.002, .084, 0), Vector3.RIGHT, [CLAY, Vector2(.0090, 0), Vector2(.0140, .006), Vector2(.0165, .030), Vector2(.0130, .046), Vector2(0, .050)], 12)
	_near.turn(Vector3(-.004, 0, 0), Vector3.RIGHT, [GALVANIZED, Vector2(.0150, 0), Vector2(.0150, .012), Vector2(.0080, .017), Vector2(0, .017)], 8)
	_near.frame = before


# Where there is no room for the cart: the same reel on a bracket on the wall, and a stone under the tap.
func hose_reel(at: Vector3) -> void:
	_put("hose reel", MADE_HOSE, _draw_hose_reel, at)


func _draw_hose_reel() -> void:
	_mid.edge = .010
	_mid.box(Vector3(.02, .01, .28), Vector3(.56, .06, .42), CONCRETE)
	_mid.edge = .005
	_mid.box(Vector3(.08, .68, .022), Vector3(.14, .24, .048), IRON)
	_mid.edge = 0.0
	var turned := Transform3D(Basis(Vector3.UP, -PI * .5), Vector3(.08, .68, .23))
	_mid.frame = turned
	_near.frame = turned
	_draw_reel(Vector3.ZERO)
	_mid.frame = Transform3D.IDENTITY
	_near.frame = Transform3D.IDENTITY
	_tube(_near, Solids.bend([Vector3(-.220, .490, .1515), Vector3(-.220, .320, .165), Vector3(-.078, .320, .195), Vector3(-.078, .660, .200)],
			.070, .27), .0195, HOSE_GREEN.darkened(.08), 9)


# A fat rubber tyre on a pressed steel wheel. `out` points away from the cart.
func _wheel(at: Vector3, out: Vector3) -> void:
	_mid.turn(at, out, [RUBBER, Vector2(.080, -.018), Vector2(.114, -.023), Vector2(.126, -.009), Vector2(.126, .009),
			Vector2(.114, .023), Vector2(.084, .019)], 22)
	_mid.turn(at, out, [GALVANIZED.darkened(.18), Vector2(0, -.010), Vector2(.086, -.012)], 12)
	_near.turn(at, out, [GALVANIZED, Vector2(.088, .016), Vector2(.070, .006), Vector2(.036, .010), Vector2(.024, .028), Vector2(0, .033)], 14)


func watering_can(at: Vector3, paint: Color) -> void:
	_put("can " + paint.to_html(), MADE_HOSE, _draw_watering_can.bind(paint), at)


func _draw_watering_can(paint: Color) -> void:
	# Two rolled rims, and it is two thirds full.
	_mid.turn(Vector3.ZERO, Vector3.UP, [paint, Vector2(.104, -.018), Vector2(.1145, -.004), Vector2(.1145, .012), Vector2(.1090, .022),
			Vector2(.1035, .236), Vector2(.1090, .243), Vector2(.1090, .253), Vector2(.1035, .259), Vector2(.0985, .253),
			paint.darkened(.42), Vector2(.0985, .176), WATER_BLUE, Vector2(0, .176)], 28)
	var spout := Solids.flow([Vector3(0, .058, .096), Vector3(0, .110, .150), Vector3(0, .215, .205), Vector3(0, .292, .256)], 4)
	_near.sweep(spout, [paint.darkened(.08), Vector2(.0270, 0), Vector2(.0150, Solids.length(spout))], 11)
	_near.turn(spout[-2], Vector3(0, .60, .80), [IVORY, Vector2(.0150, .002), Vector2(.0190, .016), Vector2(.0390, .040), Vector2(.0415, .048), Vector2(.0370, .053),
			IVORY.darkened(.10), Vector2(0, .055)], 18)
	_near.strut(Vector3(0, .222, .100), Vector3(0, .226, .208), .0060, paint.darkened(.08), 6)
	# The strap runs from low on the back, over the top and down the outside of the rim. Both ends are in the wall.
	var strap := Solids.flow([Vector3(0, .078, -.096), Vector3(0, .165, -.168), Vector3(0, .290, -.150), Vector3(0, .356, -.060), Vector3(0, .338, .050), Vector3(0, .262, .1145),
			Vector3(0, .196, .0990)], 3)
	_near.sweep(strap, [paint.darkened(.10), Vector2(.0095, 0), Vector2(.0095, Solids.length(strap))], 8, Vector2(1.5, .8), Vector3.RIGHT)


# --- THE WASHING LINE ---

# The washing itself moves in the wind: town/life/life.gd hangs it on these two cords.
func clothesline(at: Vector3, span: float, top: float, sag: float) -> void:
	_put("line %.3f" % span, MADE_LINE, _draw_clothesline.bind(span, top, sag), at)


func _draw_clothesline(span: float, top: float, sag: float) -> void:
	var cord := IVORY.darkened(.18)
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * span * .5, 0, 0)
		_mid.turn(foot, Vector3.UP, [STEEL, Vector2(.054, -.03), Vector2(.054, .024), Vector2(.047, .034), Vector2(.034, .038)], 16)
		_mid.turn(foot, Vector3.UP, [GALVANIZED, Vector2(.034, 0), Vector2(.032, top - .045), STEEL, Vector2(.0385, top - .041), Vector2(.0400, top - .034),
				Vector2(.0400, top + .020), Vector2(.0330, top + .031), Vector2(0, top + .036)], 14)
		_mid.turn(foot + Vector3(0, top, -.405), Vector3.BACK, [GALVANIZED, Vector2(0, 0), Vector2(.0180, .003), Vector2(.0260, .014), Vector2(.0260, .796), Vector2(.0180, .807), Vector2(0, .810)], 12)
		_near.turn(foot + Vector3.UP * (top - .405), Vector3.UP, [STEEL, Vector2(.0325, 0), Vector2(.0390, .005), Vector2(.0390, .047), Vector2(.0325, .052)], 14)
		for out: float in [-1.0, 1.0]:
			_near.pipe(Solids.bend([Vector3(foot.x, top - .38, out * .030), Vector3(foot.x, top - .20, out * .040), Vector3(foot.x, top - .012, out * .250)], .20, .2), .0125, .0125, STEEL, 9)
			_near.turn(foot + Vector3(0, top, out * .28 - .022), Vector3.BACK, [cord, Vector2(.0250, 0), Vector2(.0345, .005), Vector2(.0365, .011), Vector2(.0300, .021),
					Vector2(.0365, .031), Vector2(.0345, .037), Vector2(.0250, .042)], 13)    # tied with two turns
	for z: float in [-.28, .28]:
		var path := PackedVector3Array()
		for i in 13:
			var t := i / 12.0
			path.push_back(Vector3(span * (t - .5), top - sag * 4.0 * t * (1.0 - t), z))
		_near.pipe(path, .011, .011, cord, 7)


func laundry_basket(at: Vector3, plastic: Color) -> void:
	_put("basket " + plastic.to_html(), {plastic: "plastic", IVORY: "linen", SKY_CLOTH: "towel"}, _draw_laundry_basket.bind(plastic), at)


func _draw_laundry_basket(plastic: Color) -> void:
	_rise(_mid, _up(), Solids.plate(Vector2(.52, .36), .080, 7), [plastic, Vector2(.062, .002), Vector2(.050, .014),
			Vector2(.017, .236), Vector2(.004, .242), Vector2(0, .250), Vector2(0, .262), Vector2(.007, .270), Vector2(.016, .270), Vector2(.022, .262),
			plastic.darkened(.16), Vector2(.034, .185)])
	# Slots all round and a hole to carry it by at both ends. The wall leans out, and so do they.
	var lean := atan2(.033, .218)
	for side in 4:
		var end := side % 2 == 1
		var wall := (.26 if end else .18) - .0335
		var pose := Transform3D(Basis(Vector3.UP, side * PI * .5), Vector3.ZERO) * Transform3D(Basis(Vector3.RIGHT, lean), Vector3(0, .127, wall + .0012))
		var n := 4 if end else 7
		for i in n:
			_rise(_near, pose * Transform3D(Basis.IDENTITY, Vector3((i + .5 - n * .5) * .050, -.030 if end else -.008, 0)), Solids.plate(Vector2(.017, .092 if end else .126), .008, 2),
					[plastic.darkened(.42), Vector2(0, 0), Vector2(INF, 0)])
		if end:
			_rise(_near, pose * Transform3D(Basis.IDENTITY, Vector3(0, .072, 0)), Solids.plate(Vector2(.120, .034), .016, 3), [plastic.darkened(.42), Vector2(0, 0), Vector2(INF, 0)])
	# A heap of sheets, and two towels on it. Each is folded over once, so it shows two layers.
	_rise(_mid, _up(0, .19, 0), Solids.plate(Vector2(.462, .302), .060, 4), [IVORY, Vector2(0, 0), Vector2(.002, .034), Vector2(.022, .056), Vector2(.070, .066), Vector2(INF, .068)])
	for i in 4:
		var top := i / 2
		var long := .38 - .03 * top - .012 * (i % 2)
		var turn := Transform3D(Basis(Vector3.UP, .10 - .16 * top), Vector3(.012 * top, .262 + .0165 * i, .004 + .004 * (i % 2))) * _along(long * -.5, 0, 0)
		_rise(_mid, turn, Solids.plate(Vector2(.236 - .020 * top - .008 * (i % 2), .0175), .0080, 2), [SKY_CLOTH.lightened(.10 * top), Vector2(INF, 0), Vector2(.005, 0),
				Vector2(0, .005), Vector2(0, long - .005), Vector2(.005, long), Vector2(INF, long)])


# --- SHAPES ---

# Drawn upwards from here: the y of an outline points to the back.
static func _up(x := 0.0, y := 0.0, z := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -PI * .5), Vector3(x, y, z))


# Drawn from left to right: the x of an outline points to the back.
static func _along(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI * .5), Vector3(x, y, z))


# Raises an outline along the z of `pose`. A layer is (metres its edge has moved in, height), and INF closes it. The
# edge moves in evenly on all sides of a long shape, which Solids.raise() does not do.
static func _rise(s: Solids, pose: Transform3D, outline: PackedVector2Array, layers: Array, grain := Vector3.BACK) -> void:
	var reach := Rect2(outline[0], Vector2.ZERO)
	for p in outline:
		reach = reach.expand(p)
	var thin := minf(reach.size.x, reach.size.y) * .5
	var free := reach.size * .5 - Vector2.ONE * thin
	var middle := reach.get_center()
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	for item: Variant in layers:
		if item is Color:
			tint = item
			continue
		var layer: Vector2 = item
		var ring := PackedVector3Array()
		for p in outline:
			var q := p.lerp(middle + (p - middle).clamp(-free, free), minf(layer.x / thin, 1.0))
			ring.push_back(Vector3(q.x, q.y, layer.y))
		rings.push_back(ring)
		tints.push_back(tint)
	var before := s.frame
	s.frame = before * pose
	s.skin(rings, tints, grain)
	s.frame = before


# A length of timber with soft edges. Its ends stay open, for they are always in or under something. Every corner
# faces the way of the broad side it ends. If the sides shared their normals, a thin lath would look like a pipe.
static func _timber(s: Solids, pose: Transform3D, size: Vector2, long: float, tint: Color, soft: float) -> void:
	var first := s._normals.size()
	_rise(s, pose, Solids.plate(size, soft, 1), [tint, Vector2(0, 0), Vector2(0, long)])
	var turned := s.frame.basis * pose.basis
	for i in s._normals.size() - first:
		s._normals[first + i] = turned * Basis(Vector3.BACK, PI * .5 * (i % 8 / 2 + i % 2 - 1)).x


# A bent tube with open ends, for they are always inside something.
static func _tube(s: Solids, path: PackedVector3Array, r: float, tint: Color, sides: int) -> void:
	s.sweep(path, [tint, Vector2(r, 0), Vector2(r, Solids.length(path))], sides)


func _stone(at: Vector3, size: Vector3, tint: Color, tilt: float) -> void:
	var before := _far.frame
	_far.frame = before * Transform3D(Basis(Vector3.BACK, tilt * .008) * Basis(Vector3.UP, tilt * .010), at)
	_far.box(Vector3.ZERO, size, tint)
	_far.frame = before


func _nail(at: Vector3, out: Vector3, r: float, tint: Color) -> void:
	_near.turn(at, out, [tint, Vector2(r, 0), Vector2(0, r * .45)], 6)


func _bolt(at: Vector3, out: Vector3) -> void:
	_near.turn(at, out, [IRON, Vector2(.0140, 0), Vector2(.0120, .005), Vector2(0, .008)], 8)


static func _circle(r: float, sides: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in sides:
		out.push_back(Vector2.from_angle(TAU * i / sides) * r)
	return out


# From -1 to 1, and always the same for the same piece. The luck of the yards (_rng in landscape.gd) stays theirs.
static func _odd(a: int, b: int) -> float:
	return float(absi(hash(Vector2i(a, b))) % 2001) * .001 - 1.0


static func _shade(tone: Color, a: int, b: int) -> Color:
	return tone.lightened(.045 * (absi(hash(Vector2i(a, b))) % 4))


# Where a run of `n` stones is cut. The pieces are uneven, but the run ends where it should.
static func _cuts(from: float, to: float, n: int, seed: int, loose := 1.0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in n + 1:
		out.push_back(lerpf(from, to, (i + (.24 * loose * _odd(seed, i + 60) if i % n else 0.0)) / n))
	return out
