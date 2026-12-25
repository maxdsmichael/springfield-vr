extends Node3D
## Fixtures along the front walks. Local zero is the centre of the threshold.
const Solids := preload("res://town/exteriors/solids.gd")
const Grammar = preload("res://town/exteriors/grammar.gd")
const Flora := preload("res://town/flora/flora.gd")
const Notices := preload("res://town/lots/notices.gd")
const Layers = preload("res://lib/layers.gd")
const UP := Vector3.UP
const FLAT := Basis(Vector3.RIGHT, -PI / 2)    # lays a plate from the wall on the ground
const ARC := PI / 12                           # one step of a bent pipe
const INK := Color("#33263b")
const BLUE := Color("#326d97")
const RED := Color("#c63847")
const GOLD := Color("#ffba3e")
const CREAM := Color("#ffefcf")
const WOOD := Color("#975039")
const TEAL := Color("#2a7964")
const STEEL := Color("#728297")
const ROAD := Color("#64637b")
const SLAB := Color("#b5a8a4")
const SOIL := Color("#6b4636")
# What the fixtures are made of (docs/materials.md). One table for each place, because a colour here is paint on
# one thing and cloth on the next.
const MADE_STOPS := {STEEL: "concrete", INK: "iron"}
const MADE_SHOP := {BLUE: "painted_metal", RED: "painted_metal", INK: "painted_metal", STEEL: "steel", CREAM: "paper"}
const MADE_CHURCH := {INK: "painted_metal", STEEL: "painted_metal", Color("a55340"): "clay", Color("d58556"): "clay",
	SOIL: "soil", SLAB: "concrete"}
const MADE_SCHOOL := {STEEL: "painted_metal", GOLD: "brass", BLUE: "painted_metal", SLAB: "concrete", CREAM: "linen"}
const MADE_FLAGS := {BLUE: "linen", GOLD: "linen", RED: "linen", CREAM: "linen"}
const MADE_PLANT := {GOLD: "painted_metal", INK: "iron", SLAB: "concrete"}
const MADE_MAIL := {WOOD: "timber", RED: "painted_metal", TEAL: "painted_metal", Color("763d59"): "painted_metal",
	STEEL: "steel", SLAB: "concrete"}
const MADE_BEDS := {WOOD: "timber", TEAL: "painted_wood", Color("763d59"): "painted_wood", SOIL: "soil"}

var _mesh: Solids
var _fine: Solids
var _body: StaticBody3D
var _green: Flora.Planter    # what grows here is planted with the rest of the street
var _paint := StandardMaterial3D.new()
var boards: Dictionary[String, Node] = {}
var notice := ""


func setup(glass: Node, lots: Array, green := Flora.Planter.new()) -> void:
	_green = green
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.roughness = 0.93
	for lot: Dictionary in lots:
		if lot.id not in ["kwik", "school", "row-03", "plant", "mansion", "flanders", "milhouse"]:
			continue
		_body = StaticBody3D.new()
		_body.position = lot.entry
		_body.name = str(lot.id) + " fixtures"
		_body.collision_layer = Layers.WORLD | Layers.HAND_WORLD
		_body.collision_mask = 0
		add_child(_body)
		_mesh = Solids.new()
		_fine = Solids.new()
		match lot.id:
			"kwik":
				_market()
				preload("res://town/opening/garden.gd").new().build(self, glass)
			"school": _school()
			"row-03": _churchyard()
			"plant": _plant()
			"flanders", "milhouse": _garden(lot.id == "flanders")
		_mesh.bake(_body, "Entrance", _paint, 112)
		if _body.has_node("Entrance"):
			# Racks and fences would float on the lawn without their shadows.
			_body.get_node("Entrance").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_fine.bake(_body, "Close detail", _paint, 62)
	announce("summer", "clear", "none")
	_mesh = null
	_fine = null
	_green = null


func _solid(at: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = Transform3D(basis, at)
	_body.add_child(collider)


func _box(at: Vector3, size: Vector3, color: Color) -> void:
	_mesh.box(at, size, color)
	_solid(at, size)


# How many sides a round thing needs before its corners are gone: 12 for a finger, 32 for a drum.
static func _sides(radius: float) -> int:
	return roundi(7 + 40 * sqrt(radius))


func _rod(a: Vector3, b: Vector3, radius: float, tint: Color, top := 1.0, sides := 0) -> void:
	var run := a.distance_to(b)
	_mesh.turn(a, b - a, [tint, Vector2.ZERO, Vector2(radius, 0), Vector2(radius * top, run), Vector2(0, run)],
			maxi(sides, 6) if sides else _sides(radius * maxf(top, 1)))


func _bud(at: Vector3, size: Vector3, color: Color, sides := 12) -> void:
	_mesh.ball(at, size, color, maxi(sides, 8), 6)


# Real plants join the planter of the whole town, so season, wind, rain and snow reach them.
func _grow(kind: StringName, at: Vector3, yaw: float, size: float, seed: int, stretch := Vector3.ONE,
		lean := Basis.IDENTITY) -> void:
	_green.add(kind, _body.position + at, yaw, size, seed, stretch, lean)


# A plate with round corners, pressed out of `at` towards its z. Each layer is (how far the edge has moved in,
# height) in metres, else as for Solids.raise(). One metre in closes it.
static func _pressed(b: Solids, at: Transform3D, size: Vector2, radius: float, layers: Array, steps := 6) -> void:
	var was := b.frame
	b.frame = was * at
	if size.x > size.y:      # the spine of raise() stands upright
		b.frame *= Transform3D(Basis(Vector3.BACK, PI / 2), Vector3.ZERO)
		size = Vector2(size.y, size.x)
	var half := size.x / 2
	var shares := []
	for layer: Variant in layers:
		shares.append(layer if layer is Color else Vector2(minf(layer.x / half, 1), layer.y))
	b.raise(Solids.plate(size, radius, steps), Vector2(half - size.y / 2, size.y / 2 - half), shares)
	b.frame = was


# The layers of a block from `back` to `front`, with both ends rounded by r.
static func _round(tint: Color, back: float, front: float, r: float) -> Array:
	return [tint, Vector2(1, back), Vector2(r, back), Vector2(r * .3, back + r * .3), Vector2(0, back + r),
			Vector2(0, front - r), Vector2(r * .3, front - r * .3), Vector2(r, front), Vector2(1, front)]


# An outline that is the same on both sides. `half` climbs the right one.
static func _mirrored(half: Array[Vector2]) -> PackedVector2Array:
	var outline := PackedVector2Array(half)
	for i in range(half.size() - 1, -1, -1):
		outline.append(half[i] * Vector2(-1, 1))
	return outline


# A tube with domed ends.
static func _bar(b: Solids, from: Vector3, to: Vector3, r: float, tint: Color) -> void:
	var run := from.distance_to(to)
	b.turn(from, to - from, [tint, Vector2(0, r * -.6), Vector2(r * .5, r * -.52), Vector2(r * .87, r * -.3), Vector2(r, 0),
			Vector2(r, run), Vector2(r * .87, run + r * .3), Vector2(r * .5, run + r * .52), Vector2(0, run + r * .6)], _sides(r))


static func _bolt(b: Solids, at: Vector3, axis: Vector3, r: float, tint: Color) -> void:
	b.turn(at, axis, [tint, Vector2(r, 0), Vector2(r * .9, r * .45), Vector2(r * .5, r * .8), Vector2(0, r * .9)], _sides(r))


# Bolt heads in a ring round a flange.
static func _bolts(b: Solids, at: Vector3, reach: float, count: int, r: float, tint: Color) -> void:
	for i in count:
		_bolt(b, at + Vector3.BACK.rotated(UP, TAU * (i + .5) / count) * reach, UP, r, tint)


func _parking(center: float, count: int, width: float, length: float, stripe: Color) -> void:
	_mesh.made = MADE_STOPS
	var start := center - width * count / 2
	var stop := _wheel_stop(stripe)
	_mesh.box(Vector3(center, 0.004, length / 2), Vector3(count * width + 0.4, 0.008, length), ROAD)
	for i in count + 1:
		var x := start + i * width
		_mesh.box(Vector3(x, 0.016, length * 0.622), Vector3(0.09, 0.004, length * 0.73), stripe)
		if i == count:
			continue
		x += width / 2
		stop.stamp(_mesh, Transform3D(Basis.IDENTITY, Vector3(x, 0, 1.86)))
		_solid(Vector3(x, 0.075, 1.86), Vector3(1.68, 0.15, 0.22))
	_mesh.made = {}


# Cast in a mould, so its sides and its ends lean in. Two iron pins hold it down.
static func _wheel_stop(stripe: Color) -> Solids:
	var b := Solids.new()
	b.made = MADE_STOPS
	b.frame.basis = Basis(UP, PI / 2)      # drawn along z
	b.raise(_mirrored([Vector2(.11, 0), Vector2(.11, 0), Vector2(.107, .05), Vector2(.082, .125), Vector2(.072, .142),
			Vector2(.055, .15)]), Vector2(0, .07), [STEEL, Vector2(1, -.84), Vector2(.2, -.84), Vector2(.07, -.832),
			Vector2(0, -.805), Vector2(0, -.725), stripe, Vector2(0, -.535), STEEL, Vector2(0, .535), stripe,
			Vector2(0, .725), STEEL, Vector2(0, .805), Vector2(.07, .832), Vector2(.2, .84), Vector2(1, .84)])
	for z: float in [-.38, .38]:
		b.turn(Vector3(0, .149, z), UP, [INK, Vector2(.024, 0), Vector2(.021, .006), Vector2(0, .009)], 12)
	return b


func _market() -> void:
	for side in [-1, 1]:
		_parking(side * 3.95, 2, 2.06, 6.99, CREAM)
	# The glass is clear. Keep both wings solid for bodies, thrown cans and hands.
	for side in [-1, 1]:
		_solid(Vector3(side * 2.72, 1.15, 0.081), Vector3(3.28, 2.3, 0.06))
	# Glass fronts are sealed. The open shelf with the loose cans stays accessible.
	_solid(Vector3(-6.1, 1.17, -6.95), Vector3(.042, 1.89, 3.7))
	_solid(Vector3(-.075, 1.245, -8.569), Vector3(5.839, 2.068, .032))
	_solid(Vector3(6.104, 1.24, -7.015), Vector3(.05, 2.08, 3.93))
	_solid(Vector3(3.85, 1.045, -.6), Vector3(1.1, .73, .7))
	_solid(Vector3(2.9, 1.26, -.47), Vector3(.6, .68, .42))
	_mesh.made = MADE_SHOP
	_newsstand(Vector3(-5.34, 0, .625), BLUE, "SPRINGFIELD")
	_newsstand(Vector3(-4.61, 0, .625), RED, "SHOPPER")
	_mesh.frame = Transform3D.IDENTITY
	_fine.frame = Transform3D.IDENTITY
	# Black bicycle stand, raked towards the glass, outside the sliding track.
	for z: float in [.578, 1.205]:
		_bar(_mesh, Vector3(1.41, .055, z), Vector3(3.37, .055, z), .035, INK)
		for x: float in [1.555, 3.225]:
			_pressed(_mesh, Transform3D(FLAT, Vector3(x, 0, z)), Vector2(.11, .17), .025, _round(INK, 0, .024, .005))
			for side: float in [-.06, .06]:
				_bolt(_fine, Vector3(x, .024, z + side), UP, .012, STEEL)
	var loop := Solids.new()
	loop.made = MADE_SHOP
	loop.pipe(Solids.bend([Vector3(0, .055, 1.205), Vector3(0, .66, .615), Vector3(0, .055, .578)], .05, ARC),
			.023, .023, INK, 13)
	for i in 7:
		loop.stamp(_mesh, Transform3D(Basis.IDENTITY, Vector3(1.46 + .31 * i, 0, 0)))
	_bar(_mesh, Vector3(1.43, .622, .629), Vector3(3.35, .622, .629), .03, INK)
	_solid(Vector3(2.39, .315, .887), Vector3(1.95, .63, .67))
	_mesh.made = {}    # garden.gd draws into the same batch, in colours of its own


# A box that sells newspapers: folded sheet metal, a window with today's front page, a bar to pull and a slot for
# the coins.
func _newsstand(at: Vector3, paint: Color, title: String) -> void:
	_solid(at + Vector3(0, .24, .002), Vector3(.48, .48, .467))
	_solid(at + UP * .79, Vector3(.661, .62, .567))
	var b := _mesh
	b.frame = Transform3D(Basis.IDENTITY, at)
	_fine.frame = b.frame
	_pressed(b, Transform3D(FLAT, Vector3.ZERO), Vector2(.56, .545), .045, [paint.darkened(.3), Vector2(0, 0),
			Vector2(0, .012), Vector2(.005, .016), Vector2(1, .016)])
	_pressed(b, Transform3D(FLAT, Vector3.ZERO), Vector2(.48, .467), .035, [paint.darkened(.13), Vector2(0, .016),
			Vector2(0, .49)])
	_pressed(b, Transform3D(Basis.IDENTITY, UP * .79), Vector2(.661, .62), .05, _round(paint, -.2835, .2835, .016))
	_pressed(b, Transform3D(FLAT, UP * 1.0985), Vector2(.685, .59), .055, _round(paint.lightened(.16), 0, .063, .022))
	# The door hangs from a hinge under the coin plate. The window sits in it with a rubber lip.
	_pressed(b, Transform3D(Basis.IDENTITY, Vector3(0, .736, .2835)), Vector2(.612, .488), .035, [paint, Vector2(0, 0),
			Vector2(0, .007), Vector2(.004, .011), Vector2(1, .011)])
	_pressed(b, Transform3D(Basis.IDENTITY, Vector3(0, .771, .2945)), Vector2(.578, .412), .035, [paint.lightened(.16),
			Vector2(0, 0), Vector2(0, .009), Vector2(.005, .014), Vector2(.013, .014), INK,
			Vector2(.019, .010), Vector2(.021, .001), Vector2(1, .001)], 5)
	_pressed(b, Transform3D(Basis.IDENTITY, Vector3(0, .767, .295)), Vector2(.492, .354), .003, [CREAM, Vector2(0, 0),
			Vector2(0, .005), Vector2(.001, .006), Vector2(1, .006)], 1)
	b.rod(Vector3(-.27, .988, .291), Vector3(.27, .988, .291), .008, STEEL, 10)
	b.pipe(Solids.bend([Vector3(-.19, .512, .29), Vector3(-.19, .512, .345), Vector3(.19, .512, .345),
			Vector3(.19, .512, .29)], .035, ARC), .017, .017, INK, 13)
	for side: float in [-.19, .19]:
		b.turn(Vector3(side, .512, .2945), Vector3.BACK, [INK, Vector2(.03, 0), Vector2(.028, .006), Vector2(.017, .008)], 16)
	_pressed(b, Transform3D(Basis.IDENTITY, Vector3(.2, 1.038, .2835)), Vector2(.165, .082), .016, [STEEL, Vector2(0, 0),
			Vector2(0, .006), Vector2(.004, .01), Vector2(1, .01)])
	_pressed(b, Transform3D(Basis.IDENTITY, Vector3(.2, 1.038, .2935)), Vector2(.107, .032), .012, [STEEL, Vector2(0, 0),
			Vector2(.001, .005), Vector2(.005, .006), INK, Vector2(.0055, .001), Vector2(1, .001)])
	_fine.made = MADE_SHOP
	for x: float in [-.255, .255]:
		for z: float in [-.248, .248]:
			_bolt(_fine, Vector3(x, .016, z), UP, .011, STEEL)
	_fine.made = {}
	_fine.lettering(title, Vector3(0, .884, .304), .438, .074, INK)
	_fine.panel(-.09, .727, .304, .218, .16, STEEL)
	for j in 4:
		_fine.panel(.128, .794 - .042 * j, .304, .165, .018, ROAD)


func announce(season: String, mode: String, holiday: String) -> void:
	var next := holiday if Notices.SCHOOL.has(holiday) else season
	if mode in ["blizzard", "snowed_in", "hurricane"]:
		next = "hurricane" if mode == "hurricane" else "blizzard"
	if notice == next or not Notices.SCHOOL.has(next):
		return
	notice = next
	for board: Node in boards.values():
		board.post(notice)


func _churchyard() -> void:
	_mesh.made = MADE_CHURCH
	_fine.made = MADE_CHURCH
	_floodlight(Vector3(5.94, 0, 3.76), Vector3(-.62, .91, -.91).normalized())
	for side: int in [-1, 1]:
		var x := side * 4.092
		_solid(Vector3(x, .123, .81), Vector3(3.87, .246, .786))
		_pressed(_mesh, Transform3D(FLAT, Vector3(x, 0, .81)), Vector2(3.87, .786), .05, [Color("a55340"),
				Vector2(-.014, 0), Vector2(-.014, .05), Vector2(0, .064), Vector2(0, .23)])
		_coping(Transform3D(FLAT, Vector3(x, .22, .81)), Vector2(3.96, .87), .06, .074, .095, Color("d58556"))
		for i in 6:
			_grow(&"shrub", Vector3(x + (i - 2.5) * .6, .26, .7), i * 1.9 + side, .62, 14, Vector3(1, 1, .72))
			_grow(&"drift", Vector3(x + (i - 2.5) * .6, .27, 1.0), i * 1.3, .72,
					Flora.dyed([Flora.Dye.PINK, Flora.Dye.CREAM, Flora.Dye.YELLOW][i % 3], i))
		_solid(Vector3(x, .54, .81), Vector3(3.67, .511, .71))
	_fine.made = {}


# The rim of a planter and the soil inside it.
func _coping(at: Transform3D, size: Vector2, radius: float, height: float, width: float, tint: Color) -> void:
	_pressed(_mesh, at, size, radius, [tint, Vector2(.05, 0), Vector2(.004, 0), Vector2(0, .004), Vector2(0, height - .014),
			Vector2(.004, height - .004), Vector2(.014, height), Vector2(width - .012, height), Vector2(width - .002, height - .006),
			Vector2(width, height - .02), SOIL, Vector2(1, height - .012)])


# The hood faces the board. Keep the stem out of the work space under the lid.
func _floodlight(foot: Vector3, aim: Vector3) -> void:
	_solid(foot + Vector3(-.06, .23, -.058), Vector3(.234, .46, .254))
	var lamp := foot + UP * .31
	var hub := lamp + aim * .1
	var across := UP.cross(aim).normalized()
	foot += Vector3(aim.x, 0, aim.z) * .1      # the stem stands under the middle of the yoke
	_mesh.turn(foot, UP, [SLAB, Vector2(.125, -.02), Vector2(.125, .01), Vector2(.122, .015), Vector2(.115, .018),
			Vector2(0, .018)], 28)
	_mesh.turn(foot, UP, [INK, Vector2(.075, .018), Vector2(.075, .026), Vector2(.069, .032), Vector2(.034, .036),
			Vector2(.024, .05), Vector2(.02, .2), Vector2(.028, .204), Vector2(.028, .226), Vector2(.02, .234), Vector2(0, .236)], 20)
	_bolts(_fine, foot + UP * .032, .055, 4, .0085, STEEL)
	# A bent yoke, with a knob on either side to set the angle.
	_mesh.pipe(Solids.bend([hub + across * .132, hub + across * .132 + Vector3.DOWN * .147,
			hub - across * .132 + Vector3.DOWN * .147, hub - across * .132], .05, ARC), .013, .013, INK, 11)
	for side: float in [-1.0, 1.0]:
		_mesh.turn(hub + across * side * .115, across * side, [INK, Vector2(.026, 0), Vector2(.026, .024), Vector2(.02, .03),
				Vector2(.013, .031), Vector2(.013, .046), Vector2(.008, .05), Vector2(0, .05)], 14)
	# A spun housing with cooling fins round its back, and a rolled rim that holds the glass.
	_mesh.turn(lamp, aim, [STEEL, Vector2(0, -.05), Vector2(.034, -.046), Vector2(.062, -.03), Vector2(.078, -.006),
			Vector2(.082, .012), Vector2(.096, .014), Vector2(.096, .021), Vector2(.084, .024), Vector2(.086, .034),
			Vector2(.1, .036), Vector2(.1, .043), Vector2(.088, .046), Vector2(.09, .056), Vector2(.104, .058), Vector2(.104, .065),
			Vector2(.092, .068), Vector2(.112, .15), Vector2(.119, .205), INK, Vector2(.127, .208),
			Vector2(.131, .216), Vector2(.131, .248), Vector2(.127, .256), Vector2(.117, .258), Vector2(.108, .254),
			Vector2(.107, .244), CREAM, Vector2(.07, .254), Vector2(0, .259)], 32)
	# The eyebrow keeps the light out of the eyes of whoever comes down the walk.
	var brow: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for face: float in [1.0, -1.0]:
		for i in 21:
			var turn := face * (i - 10) * PI / 23
			var out := aim.cross(across).rotated(aim, turn)
			var far := .262 + .085 * cos(turn)
			for j in 4:
				brow[j].push_back(lamp + out * (.1325 + (.002 * face if j in [1, 2] else 0.0)) + aim * [.22, .22, far - .003, far][j])
	_mesh.skin(brow, PackedColorArray([INK, INK, INK, INK]), across)


func _school() -> void:
	# Low bushes shoulder to shoulder under each row of windows. The west end stays clear of the drain.
	for side: float in [-1.0, 1.0]:
		for i in 8:
			var size := .94 + .12 * sin(i * 1.93 + side)
			_grow(&"shrub", Vector3(side * (7.2 + (i - 3.5) * .72), 0, .6), i * 2.3 + side, size, 14 + i % 2, Vector3(1, 1, .85))
	_flagpole(Vector3(8.5, 0, 3.5))
	# One tube bent into a hoop on two bolted feet, six times.
	var hoop := Solids.new()
	var fixings := Solids.new()
	hoop.made = MADE_SCHOOL
	fixings.made = MADE_SCHOOL
	hoop.pipe(Solids.bend([Vector3(0, 0, .39), Vector3(0, 1.09, .39), Vector3(0, 1.09, -.39), Vector3(0, 0, -.39)], .39, PI / 22),
			.039, .039, BLUE, 16)
	hoop.strut(Vector3(0, .4, -.38), Vector3(0, .4, .38), .024, BLUE, 13)
	for side: float in [-.39, .39]:
		var foot := Vector3(0, 0, side)
		hoop.turn(foot, UP, [SLAB, Vector2(.14, -.02), Vector2(.14, .012), Vector2(.13, .022), Vector2(0, .022)], 22)
		hoop.turn(foot, UP, [BLUE, Vector2(.092, .022), Vector2(.092, .032), Vector2(.086, .038), Vector2(.056, .041),
				Vector2(.045, .048), Vector2(.039, .062)], 20)
		_bolts(fixings, foot + UP * .037, .071, 4, .0105, STEEL.lightened(.3))
	for i in 6:
		var at := Transform3D(Basis.IDENTITY, Vector3(2.52 + i * 0.71, 0, 2.36))
		hoop.stamp(_mesh, at)
		fixings.stamp(_fine, at)
		_solid(at.origin + UP * 0.54, Vector3(0.08, 1.08, 0.84))


# A tapered pole. Its rope runs from the pulley under the ball down to a cleat and carries the three pennants.
func _flagpole(at: Vector3) -> void:
	_solid(at + UP * 3.9, Vector3(0.16, 7.8, 0.16))
	_mesh.frame = Transform3D(Basis.IDENTITY, at)
	_fine.frame = _mesh.frame
	_mesh.made = MADE_SCHOOL
	_fine.made = MADE_SCHOOL
	_mesh.turn(Vector3.ZERO, UP, [SLAB, Vector2(.39, -.02), Vector2(.39, .1), Vector2(.384, .114), Vector2(.37, .12),
			Vector2(0, .12)], 32)
	_mesh.turn(Vector3.ZERO, UP, [STEEL, Vector2(.27, .12), Vector2(.27, .134), Vector2(.262, .143), Vector2(.21, .156),
			Vector2(.16, .186), Vector2(.125, .238), Vector2(.109, .296), Vector2(.107, .31), Vector2(.101, .318),
			Vector2(.085, .32)], 32)
	_mesh.turn(Vector3.ZERO, UP, [STEEL, Vector2(.087, .3), Vector2(.0755, 2.62), Vector2(.0815, 2.63), Vector2(.0815, 2.69),
			Vector2(.0752, 2.7), Vector2(.0635, 5.02), Vector2(.0695, 5.03), Vector2(.0695, 5.09), Vector2(.0632, 5.1),
			Vector2(.0505, 7.58), Vector2(.066, 7.6), Vector2(.07, 7.612), Vector2(.07, 7.655), Vector2(.062, 7.668),
			Vector2(.03, 7.69), Vector2(.03, 7.72)], 22)
	_mesh.ball(UP * 7.8, Vector3.ONE * 0.13, GOLD, 24, 12)
	_bolts(_fine, UP * .147, .236, 6, .014, STEEL.lightened(.2))
	var way := Vector3(.5, 0, .866)       # where the rope hangs
	var beside := UP.cross(way)
	_mesh.turn(way * .05 + UP * 7.63, way, [STEEL, Vector2(.014, 0), Vector2(.014, .085), Vector2(0, .085)], 10)
	_fine.turn(way * .115 + beside * .014 + UP * 7.6, -beside, [GOLD, Vector2(0, 0), Vector2(.03, 0), Vector2(.03, .006),
			Vector2(.022, .012), Vector2(.022, .016), Vector2(.03, .022), Vector2(.03, .028), Vector2(0, .028)], 14)
	for side: float in [-.024, .024]:
		_fine.rod(way * .115 + beside * side + UP * 7.6, way * .122 + beside * side * .5 + UP * 1.24, .0055, CREAM, 6)
	# The cleat, and the rest of the rope hung over it in a coil.
	_fine.box(way * .09 + UP * 1.22, Vector3(.03, .05, .05), STEEL)
	_fine.sweep(Solids.flow([way * .112 + UP * 1.115, way * .118 + UP * 1.19, way * .118 + UP * 1.25, way * .112 + UP * 1.325], 3),
			[STEEL, Vector2(0, 0), Vector2(.009, .004), Vector2(.014, .1), Vector2(.009, .207), Vector2(0, .211)], 10)
	for i in 4:
		var top := way * (.128 + .009 * i) + UP * 1.262
		var low := top + Vector3.DOWN * (.43 - .03 * (i % 3))
		var wide := beside * (.034 + .006 * (i % 2))
		_fine.pipe(Solids.bend([top, top - wide, low - wide * 1.2, low + wide * 1.2, top + wide, top], .032, .5),
				.0055, .0055, CREAM, 6)
	_mesh.made = MADE_FLAGS
	for i in 3:
		var p := UP * (7.57 - i * 0.82)
		_pennant(p + way * .118, p + Vector3(1.76 - i * 0.23, -0.56, 0.29), [BLUE, GOLD, RED][i], i * 2.1)
		for end: float in [-.03, -.69]:
			_fine.hoop(p + way * .118 + UP * end, beside, .017, .0045, GOLD, 10, 6)
	_mesh.frame = Transform3D.IDENTITY
	_fine.frame = Transform3D.IDENTITY
	_fine.made = {}


# Thin cloth, .72 high at the pole. It hangs in waves that grow towards the tip.
func _pennant(top: Vector3, tip: Vector3, tint: Color, phase: float) -> void:
	var out := (tip - top).cross(UP).normalized()
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for j in 19:
		# The first strip is the canvas band that takes the wear of the hooks.
		var s: float = [0.0, .004, .035, .035][j] if j < 4 else lerpf(.035, 1.0, (j - 3) / 15.0)
		var ring := PackedVector3Array()
		for face: float in [1.0, -1.0]:
			for k in 5:
				var t := k / 4.0 if face > 0 else 1 - k / 4.0
				var p := top.lerp(tip, s) + Vector3.DOWN * .72 * t * (1 - s * .97)
				p += out * sin(s * 8.2 + phase - t * .9) * .09 * sqrt(s) + Vector3.DOWN * .05 * sin(PI * s)
				ring.push_back(p + out * face * (.005 if j > 0 and j < 18 else 0.0))
		rings.push_back(ring)
		tints.push_back(CREAM if j < 3 else tint)
	_mesh.skin(rings, tints, tip - top)


func _plant() -> void:
	_parking(-9.65, 4, 2.51, 7.93, GOLD)
	_parking(10.8, 3, 2.58, 5.07, GOLD)
	var station := preload("res://town/fronts/station.gd").new()
	station.gateway(_mesh, _fine)
	# The booth walls are in Grounds. Give the pitched cap its own slope.
	var roof := ConvexPolygonShape3D.new()
	roof.points = PackedVector3Array([Vector3(5.04,2.86,4.85), Vector3(8.96,2.86,4.85),
			Vector3(8.96,2.86,8.35),Vector3(5.04,2.86,8.35),Vector3(7,4.14,6.6)])
	var cap := CollisionShape3D.new()
	cap.shape = roof
	_body.add_child(cap)
	var rail := Solids.new()
	var fixings := Solids.new()
	_handrail(rail, fixings)
	for side in [-1, 1]:
		var at := Transform3D(Basis.IDENTITY, Vector3(side * 2.14, 0, 0))
		rail.stamp(_mesh, at)
		fixings.stamp(_fine, at)
		_solid(Vector3(side * 2.14, 0.54, 2.91), Vector3(0.12, 1.08, 4.63))


# One long tube bent down at both ends, with two posts and a lower rail between them. Cast sleeves clamp every joint.
static func _handrail(b: Solids, fixings: Solids) -> void:
	const HIGH := 1.08
	const NEAR := .93      # clear of the plinth of the portico
	const FAR := 5.18
	b.made = MADE_PLANT
	fixings.made = MADE_PLANT
	var cast := GOLD.darkened(.12)
	b.pipe(Solids.bend([Vector3(0, .02, NEAR), Vector3(0, HIGH, NEAR), Vector3(0, HIGH, FAR), Vector3(0, .02, FAR)], .18, PI / 18),
			.056, .056, GOLD, 16)
	b.strut(Vector3(0, .53, NEAR), Vector3(0, .53, FAR), .046, GOLD, 16)
	for z: float in [NEAR, 2.16, 3.67, FAR]:
		var inner := z != NEAR and z != FAR
		if inner:
			b.strut(Vector3(0, .02, z), Vector3(0, HIGH, z), .056, GOLD, 16)
			_sleeve(b, Vector3(0, HIGH, z - .085), Vector3.BACK, .17, .068, cast)
			_sleeve(b, Vector3(0, .93, z), UP, .1, .068, cast)
		_sleeve(b, Vector3(0, .455, z), UP, .15, .068, cast)
		_sleeve(b, Vector3(0, .53, z if z == NEAR else z - .1), Vector3.BACK, .2 if inner else .1, .058, cast)
		for y: float in [.485, .575]:
			for side: float in [-1.0, 1.0]:
				_bolt(fixings, Vector3(side * .066, y, z), Vector3.RIGHT * side, .011, INK)
		var foot := Vector3(0, 0, z)
		b.turn(foot, UP, [SLAB, Vector2(.145, -.02), Vector2(.145, .01), Vector2(.135, .018), Vector2(0, .018)], 22)
		b.turn(foot, UP, [INK, Vector2(.107, .018), Vector2(.107, .03), Vector2(.101, .037), Vector2(.078, .04),
				Vector2(.07, .05), Vector2(.068, .14), Vector2(.064, .148), Vector2(.056, .15)], 20)
		_bolts(fixings, foot + UP * .036, .09, 4, .012, INK.lightened(.25))


# A short cast sleeve round a tube.
static func _sleeve(b: Solids, from: Vector3, axis: Vector3, run: float, r: float, tint: Color) -> void:
	b.turn(from, axis, [tint, Vector2(r - .012, 0), Vector2(r - .003, .003), Vector2(r, .011), Vector2(r, run - .011),
			Vector2(r - .003, run - .003), Vector2(r - .012, run)], 15)


func _garden(narrow: bool) -> void:
	var trim := Color("#763d59") if narrow else TEAL
	# Fence and mailbox stand by the pavement, whose edge is 5.6 m from the door.
	var near := 4.6
	_mailbox(Vector3(-1.96 if narrow else 2.061, 0, 5.2), trim, "744" if narrow else "316")
	var timber := GOLD.lightened(0.24) if narrow else CREAM
	# Flanders has bare boards. Milhouse's fence and trellis are painted white.
	var fence := {timber: "timber/y", GOLD: "timber/y"} if narrow else {timber: "painted_wood/y"}
	fence[STEEL] = "steel"
	_mesh.made = fence
	_fine.made = fence
	# The downspout by the west corner stays clear, so the fence stops short of it.
	_pickets(-2.8 if narrow else -4.2, -1.0, near, timber)
	if narrow:
		_pickets(1.0, 3.4, near, timber)
		_side_fence(timber)
	else:
		_trellis(Vector3(3.97, 0, 0.12))
	_fine.made = {}
	# One planted bed under each window.
	var beds := [Vector2(-2.75, -1.5), Vector2(1.5, 3.1)] if narrow else \
			[Vector2(-4.2, -2.3), Vector2(1.3, 2.75), Vector2(3.25, 4.7)]
	_mesh.made = MADE_BEDS
	for run: Vector2 in beds:
		_bed(run.x, run.y, trim)
	var hedge := Vector3(-2.25 if narrow else -3.69, 0, 2.07)
	# One tall bush with two smaller ones grown into its flanks.
	var lean := .18 if narrow else -.18
	_grow(&"shrub", hedge, 4.1 if narrow else 3.4, 1.12, 15, Vector3(.72, 1.02, .72))
	_grow(&"shrub", hedge + Vector3(lean, .3, .2), 2.6, .56, 14)
	_grow(&"shrub", hedge + Vector3(-lean, .12, .22), .4, .6, 14)
	_solid(hedge + UP * 0.49, Vector3(0.79, 0.98, 0.82))
	# Garage plans are measured from the outer wall, which stands outside the threshold.
	var garage: Rect2 = Grammar.GARAGES["flanders" if narrow else "milhouse"]
	garage.position.y += Grammar.FACE
	var middle := garage.get_center()
	_solid(Vector3(middle.x, Grammar.GARAGE_WALL / 2, middle.y),
			Vector3(garage.size.x, Grammar.GARAGE_WALL, garage.size.y))


# A country mailbox: a vault of sheet metal with a door that drops open, on a braced post.
func _mailbox(at: Vector3, trim: Color, number: String) -> void:
	_solid(at + UP * 0.52, Vector3(0.14, 1.04, 0.14))
	_solid(at + UP * 1.085, Vector3(0.45, 0.27, 0.61))
	var b := _mesh
	var here := Transform3D(Basis.IDENTITY, at)
	b.frame = here
	b.made = MADE_MAIL
	b.turn(Vector3.ZERO, UP, [SLAB, Vector2(.15, -.02), Vector2(.15, .012), Vector2(.14, .022), Vector2(0, .022)], 22)
	b.edge = .014
	b.box(UP * .465, Vector3(.14, .93, .14), WOOD)
	b.edge = .009
	b.box(UP * .932, Vector3(.36, .036, .54), WOOD.darkened(.1))
	for side: float in [-1.0, 1.0]:
		b.frame = here * Transform3D(Basis(Vector3.RIGHT, side * .68), Vector3(0, .806, side * .147))
		b.box(Vector3.ZERO, Vector3(.075, .29, .055), WOOD.darkened(.05))
	b.edge = 0
	var vault := PackedVector2Array()
	for i in 5:
		vault.append(Vector2(.195, .03) + Vector2.from_angle(PI * (i / 8.0 - .5)) * .03)
	for i in 29:
		vault.append(Vector2.from_angle(PI * i / 28) * .225 + Vector2(0, .27))
	for i in 5:
		vault.append(Vector2(-.195, .03) + Vector2.from_angle(PI * (i / 8.0 + 1)) * .03)
	var spine := Vector2(.225, .27)
	b.frame = here * Transform3D(Basis.IDENTITY, UP * .95)
	# The back is crimped on, and the open end is rolled over a wire.
	b.raise(vault, spine, [trim, Vector2(1, -.296), Vector2(.09, -.296), Vector2(.06, -.304), Vector2(-.02, -.304),
			Vector2(-.04, -.297), Vector2(-.04, -.286), Vector2(-.02, -.28), Vector2(0, -.279), Vector2(0, .25), Vector2(-.02, .252),
			Vector2(-.04, .259), Vector2(-.04, .268), Vector2(-.02, .275), Vector2(.03, .276), trim.lightened(.06),
			Vector2(-.045, .279), Vector2(-.06, .285), Vector2(-.06, .294), Vector2(-.045, .301), Vector2(.02, .305),
			Vector2(.075, .305), Vector2(.1, .301), Vector2(.125, .301), Vector2(.15, .306), Vector2(1, .306)])
	_pressed(b, Transform3D(Basis.IDENTITY, Vector3(0, .315, .306)), Vector2(.35, .078), .022, [trim.darkened(.12), Vector2(0, 0),
			Vector2(0, .006), Vector2(.004, .01), Vector2(.012, .01), Vector2(.0165, .006), INK,
			Vector2(.018, .001), Vector2(1, .001)])
	b.pipe(Solids.bend([Vector3(-.04, .425, .3), Vector3(-.04, .425, .332), Vector3(.04, .425, .332), Vector3(.04, .425, .3)],
			.016, ARC), .0065, .0065, STEEL, 9)
	# The flag turns on a bolt. It is up: there is a letter to collect.
	var flag := PackedVector2Array()
	for i in 7:
		flag.append(Vector2.from_angle(PI * (1.1 + .8 * i / 6)) * .028)
	flag.append_array([Vector2(.018, .04), Vector2(.018, .418), Vector2(.015, .43), Vector2(.005, .437), Vector2(-.164, .437),
			Vector2(-.174, .433), Vector2(-.178, .423), Vector2(-.178, .339), Vector2(-.174, .329), Vector2(-.164, .325),
			Vector2(-.026, .325), Vector2(-.019, .317), Vector2(-.018, .305), Vector2(-.018, .04)])
	b.frame = here * Transform3D(Basis(UP, PI / 2), Vector3(.234, 1.168, .11))
	b.raise(flag, Vector2(0, .38), [RED, Vector2(1, 0), Vector2(.05, 0), Vector2(0, .003), Vector2(0, .011), Vector2(.05, .014),
			Vector2(1, .014)])
	b.frame = here
	b.turn(Vector3(.223, 1.168, .11), Vector3.RIGHT, [trim.darkened(.2), Vector2(.036, 0), Vector2(.034, .009), Vector2(.02, .011)], 18)
	_bolt(b, Vector3(.248, 1.168, .11), Vector3.RIGHT, .015, STEEL)
	b.frame = Transform3D.IDENTITY
	_fine.lettering(number, at + Vector3(0, 1.122, 0.312), 0.33, 0.12, CREAM)


func _pickets(from: float, to: float, z: float, timber: Color) -> void:
	var width := to - from
	var middle := (from + to) / 2
	_mesh.edge = .008
	for y: float in [0.25, 0.61]:
		_mesh.box(Vector3(middle, y, z + .012), Vector3(width, 0.081, 0.07), timber.darkened(0.13))
	for x: float in ([from, middle, to] if width > 2.2 else [from, to]):
		_post(Vector3(x, 0, z - .01), 1.0, timber)
	_mesh.edge = 0
	# One sawn board with planed edges, nailed on again and again.
	var board := Solids.new()
	board.made = _mesh.made
	board.raise(_mirrored([Vector2(.065, .02), Vector2(.065, .02), Vector2(.065, .79), Vector2(.061, .806), Vector2(.014, .918),
			Vector2(.006, .928)]), Vector2(.085, .8), [timber, Vector2(1, 0), Vector2(.1, 0), Vector2(.03, .002), Vector2(0, .008),
			Vector2(0, .044), Vector2(.03, .05), Vector2(.1, .052), Vector2(1, .052)])
	var nails := Solids.new()
	nails.made = _fine.made
	for y: float in [.25, .61]:
		_bolt(nails, Vector3(0, y, .051), Vector3.BACK, .008, STEEL)
	var count := ceili(width / 0.213)
	for j in count + 1:
		var at := Transform3D(Basis.IDENTITY, Vector3(from + width * j / count, 0, z + .046))
		board.stamp(_mesh, at)
		nails.stamp(_fine, at)
	_solid(Vector3(middle, 0.429, z + 0.036), Vector3(width + 0.13, 0.858, 0.154))


# A square post under a low cap that sheds the rain.
func _post(at: Vector3, high: float, timber: Color) -> void:
	_mesh.box(at + UP * (high - .04) / 2, Vector3(.088, high - .04, .088), timber.darkened(.06))
	_pressed(_mesh, Transform3D(FLAT, at + UP * (high - .04)), Vector2(.122, .122), .01, [timber, Vector2(1, 0), Vector2(.004, 0),
			Vector2(0, .004), Vector2(0, .014), Vector2(.006, .02), Vector2(1, .042)], 2)


# The boards turn into the side yard before the downspout.
func _side_fence(timber: Color) -> void:
	_mesh.edge = .008
	for y: float in [0.225, 0.718]:
		_mesh.box(Vector3(-3.369, y, 2.452), Vector3(0.076, 0.08, 4.341), GOLD.darkened(0.11))
	for z: float in [.325, 2.452, 4.579]:
		_post(Vector3(-3.37, 0, z), 1.04, timber)
	_mesh.edge = 0
	var board := Solids.new()
	board.made = _mesh.made
	board.raise(_mirrored([Vector2(.164, .015), Vector2(.164, .015), Vector2(.164, .895), Vector2(.159, .912), Vector2(.126, .95),
			Vector2(.11, .958)]), Vector2(.17, .8), [timber, Vector2(1, -.033), Vector2(.05, -.033), Vector2(.015, -.031),
			Vector2(0, -.024), Vector2(0, .003), Vector2(.015, .01), Vector2(.05, .012), Vector2(1, .012)])
	var nails := Solids.new()
	nails.made = _fine.made
	for y: float in [0.225, 0.718]:
		for x: float in [-.09, .09]:
			_bolt(nails, Vector3(x, y, -.032), Vector3.FORWARD, .009, STEEL)
	for i in 12:
		var at := Transform3D(Basis(UP, PI / 2), Vector3(-3.407, 0, 0.447 + i * 0.365))
		board.stamp(_mesh, at)
		nails.stamp(_fine, at)
	_solid(Vector3(-3.389, 0.479, 2.452), Vector3(0.105, 0.958, 4.345))


# Two sleepers high, with a painted seat round the soil.
func _bed(from: float, to: float, trim: Color) -> void:
	var length := to - from
	var bed := Vector3((from + to) / 2, 0, 0.62)
	_solid(bed + UP * 0.1, Vector3(length, 0.2, 0.62))
	_pressed(_mesh, Transform3D(FLAT, bed), Vector2(length, .62), .012, [WOOD, Vector2(0, 0), Vector2(0, .094), Vector2(.007, .1),
			Vector2(0, .106), Vector2(0, .195)], 2)
	_coping(Transform3D(FLAT, bed + UP * .19), Vector2(length + .053, .66), .016, .05, .07, trim)
	var plants := ceili(length / .53)
	for j in plants:
		var x := bed.x + length * ((j + 0.5) / plants - 0.5)
		_grow(&"shrub", Vector3(x, .2, .54), j * 1.9, .5, 14, Vector3(1, 1, .74))
		_grow(&"drift", Vector3(x, .2, .74), j * 1.3, .6, Flora.dyed([Flora.Dye.PINK, Flora.Dye.YELLOW, Flora.Dye.RED][j % 3], j))


# A climber on the plain wall where a garage used to stand.
func _trellis(at: Vector3) -> void:
	_mesh.edge = .005
	for i in 5:
		_mesh.box(at + Vector3((i - 2) * 0.26, 1.2, 0), Vector3(0.045, 1.9, 0.03), CREAM)
	for i in 6:
		_mesh.box(at + Vector3(0, 0.4 + i * 0.34, 0.025), Vector3(1.16, 0.045, 0.026), CREAM)
		for j in 5:
			_bolt(_fine, at + Vector3((j - 2) * .26, .4 + i * .34, .038), Vector3.BACK, .007, STEEL)
	for x: float in [-.52, .52]:      # blocks that hold it off the wall
		for y: float in [.45, 1.95]:
			_mesh.box(at + Vector3(x, y, -.045), Vector3(.07, .07, .07), CREAM.darkened(.08))
	_mesh.edge = 0
	# Three canes tied to it, bushy at the foot and thinner as they climb: x, y of each knot.
	var number := 0
	for cane: Array in [[Vector2(-.12, .02), Vector2(-.38, .5), Vector2(-.42, 1.02), Vector2(-.18, 1.52), Vector2(-.16, 2.0)],
			[Vector2(.06, .02), Vector2(.03, .6), Vector2(-.04, 1.12)],
			[Vector2(.2, .02), Vector2(.39, .54), Vector2(.36, 1.1), Vector2(.25, 1.66)]]:
		for k in cane.size() - 1:
			var run: Vector2 = cane[k + 1] - cane[k]
			var spot: Vector2 = (cane[k] + cane[k + 1]) / 2
			number += 1
			# A quarter turn round its own length: its shoots spread along the trellis, not towards the wall.
			_grow(&"climber", at + Vector3(spot.x, spot.y, .08), 0, run.length() * (1.3 - .13 * k),
					Flora.dyed(Flora.Dye.PINK, number), Vector3.ONE,
					Basis(Vector3.BACK, run.angle()) * Basis(Vector3.RIGHT, PI / 2))
