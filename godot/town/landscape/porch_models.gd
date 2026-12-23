extends "res://town/landscape/yard_models.gd"
## What people leave beside their doors and in their yards: the chair, the boots, the scooter, the bins, the mower, the
## barrow and the firewood. landscape.gd says where each of them stands and in which colours. In its own frame a thing
## stands at the origin and faces +Z.

const Leaf := preload("res://lib/leaf_art.gd")

const RECYCLE_BLUE := Color("#2d639b")
const LEAF_TINTS := [Color("#eb9b38"), Color("#d97e32"), Color("#c8642d"), Color("#8e4324")]
const GRASS_TINTS: Array[Color] = [Color("#58a463"), Color("#3f924f")]
const BARK_TINTS := [Color("#6c4531"), Color("#76523f"), Color("#7f5f4c")]    # firewood bleaches while it dries

const MADE_CHAIR := {
	IVORY: "painted_wood", HOSE_GREEN: "painted_wood", RECYCLE_BLUE: "painted_wood", HONEY: "oak", CEDAR: "oak", STEEL: "steel",
	Color("#fff4dc"): "velvet", Color("#7ec4e6"): "velvet", Color("#f07c6c"): "velvet",
	Color("#f7cf5c"): "velvet", Color("#b996df"): "velvet", Color("#8ad1a0"): "velvet",
}
const MADE_MAT := {MULCH: "carpet", WEATHERED: "carpet"}
const MADE_BOOT := {
	HOSE_GREEN: "rubber", IRON: "rubber", REDWOOD: "rubber", WATER_BLUE: "rubber", RUBBER: "rubber",
	Color("#ffcc53"): "rubber", Color("#df594e"): "rubber",
}
const MADE_PAPER := {IVORY: "paper", IRON: "paper", STEEL: "paper"}
const MADE_SCOOTER := {
	Color("#d64436"): "painted_metal", WATER_BLUE: "painted_metal", Color("#ae8be1"): "painted_metal",
	Color("#ffcc53"): "painted_metal", HOSE_GREEN: "painted_metal",
	IRON: "rubber", Color("#ef688b"): "rubber", RECYCLE_BLUE: "rubber", RUBBER: "rubber",    # the grips and the deck
	IVORY: "plastic", STEEL: "steel", GALVANIZED: "chrome",
}
const MADE_WOODPILE := {
	BARK: "bark", Color("#6c4531"): "bark", Color("#76523f"): "bark", Color("#7f5f4c"): "bark",
	HONEY: "pine", CEDAR: "timber", Color("#d64436"): "painted_metal", GALVANIZED: "steel",
}
const MADE_BENCH := {CEDAR: "timber", IRON: "iron", GALVANIZED: "galvanised", LIMESTONE: "stone"}
const MADE_BINS := {
	CONCRETE: "concrete", CEDAR: "timber", GALVANIZED: "galvanised", STEEL: "galvanised",
	RECYCLE_BLUE: "dull_plastic", IRON: "plastic", RUBBER: "rubber",    # IRON is the black foil of the sacks
}
const MADE_MOWER := {
	Color("#d64436"): "painted_metal", Color("#3b8e48"): "painted_metal", Color("#e0722e"): "painted_metal",
	STEEL: "steel", GALVANIZED: "galvanised", RUBBER: "rubber", IVORY: "plastic", CREAM: "denim", CEDAR: "wicker",
	Color("#3f924f"): "lawn", Color("#58a463"): "lawn",
}
const MADE_BARROW := {
	Color("#d64436"): "painted_metal", Color("#3b8e48"): "painted_metal", Color("#e0722e"): "painted_metal",
	STEEL: "steel", RUBBER: "rubber", CEDAR: "timber", CREAM: "pine", SOIL: "soil",
}
const MADE_BED := {
	CEDAR: "timber", IVORY: "painted_wood", HONEY: "pine", STEEL: "steel",
	# The vegetables on the signs: leaves, a cabbage from the outside in, a tomato and a carrot.
	Color("#4d9440"): "painted_wood", Color("#7cc05e"): "painted_wood", Color("#a5d97e"): "painted_wood", Color("#d8f0bd"): "painted_wood",
	Color("#df3c30"): "painted_wood", Color("#ee8a2e"): "painted_wood",
}


# --- BESIDE THE DOOR ---

# `back` is where its back stands: landscape.gd puts the collision there too.
func porch_chair(wood: Color, cloth: Color, back: Transform3D) -> void:
	_put("chair " + wood.to_html(), MADE_CHAIR, _draw_porch_chair.bind(wood, back), Vector3.ZERO)
	_put("cushion " + cloth.to_html(), MADE_CHAIR, _draw_cushion.bind(cloth), Vector3.ZERO)


func _draw_porch_chair(wood: Color, back: Transform3D) -> void:
	var dark := wood.darkened(.14)
	_mid.edge = .006
	for side: float in [-1.0, 1.0]:
		var x := side * .222
		_timber(_mid, _up(x, -.02, .205), Vector2(.046, .056), .640, dark, .006)
		_mid.box(Vector3(x, .200, -.200), Vector3(.046, .440, .056), dark)
		_timber(_mid, Transform3D(Basis.IDENTITY, Vector3(x, .365, -.18)), Vector2(.028, .060), .360, dark, .005)
		# The arm is a paddle, broad where the hand lies.
		_rise(_mid, _up(x, .620, -.005), _both([Vector2(.020, -.272), Vector2(.036, -.262), Vector2(.046, -.240), Vector2(.050, -.205), Vector2(.049, -.140),
				Vector2(.041, -.010), Vector2(.032, .130), Vector2(.029, .262), Vector2(.023, .270)]),
				[wood, Vector2(INF, 0), Vector2(.004, 0), Vector2(0, .004), Vector2(0, .021), Vector2(.007, .028), Vector2(INF, .028)], Vector3.UP)
		for z: float in [.191, .219]:
			_nail(Vector3(x, .648, z), Vector3.UP, .0065, STEEL)
	_timber(_mid, _along(-.200, .365, .215), Vector2(.026, .066), .400, dark, .005)
	for i in 4:
		_mid.frame = Transform3D(Basis(Vector3.RIGHT, -.07), Vector3(0, .408, 0)).translated_local(Vector3(0, 0, (i - 1.5) * .114))
		_mid.box(Vector3.ZERO, Vector3(.450, .022, .103), wood)
	# The slats of the back spread like the fingers of a hand.
	_mid.frame = back
	_mid.box(Vector3(0, .205, -.021), Vector3(.490, .050, .022), dark)
	_mid.box(Vector3(0, .425, -.021), Vector3(.400, .050, .022), dark)
	_mid.frame = Transform3D.IDENTITY
	for i in 5:
		var k := i - 2
		var tall := .600 - .024 * k * k
		var slat := back * Transform3D(Basis(Vector3.BACK, k * -.035), Vector3(k * .080, 0, 0))
		var outline := PackedVector2Array([Vector2(.032, 0)])
		for j in 9:
			outline.push_back(Vector2(0, tall - .038) + Vector2.from_angle(PI * j / 8) * .038)
		outline.push_back(Vector2(-.032, 0))
		_rise(_mid, slat, outline, [wood, Vector2(INF, -.010), Vector2(0, -.010), Vector2(0, .005), Vector2(.005, .010), Vector2(INF, .010)], Vector3.UP)
		_near.frame = slat
		for y: float in [.205, .425]:
			_nail(Vector3(0, y, .010), Vector3.BACK, .0065, STEEL)
	_near.frame = Transform3D.IDENTITY


# A plump cushion with a piped seam and one button.
func _draw_cushion(cloth: Color) -> void:
	var piping := cloth.darkened(.10)
	var outline := Solids.plate(Vector2(.408, .388), .060, 7)
	_mid.frame = Transform3D(Basis(Vector3.RIGHT, -.07), Vector3(0, .408, 0)) * _up(0, .011, .024)
	_mid.raise(outline, Vector2.ZERO, [piping, Vector2(.12, 0), Vector2(.02, .009), Vector2(0, .024),
			cloth, Vector2(.03, .041), Vector2(.12, .056), Vector2(.32, .066), Vector2(.66, .068), Vector2(.88, .058), Vector2(1, .048)])
	var seam := PackedVector3Array()
	for p in outline:
		seam.push_back(Vector3(p.x, p.y, .024))
	_cord(_mid, seam, Vector3.BACK, .006, piping, 5)
	_mid.turn(Vector3(0, 0, .050), Vector3.BACK, [piping, Vector2(.013, 0), Vector2(.0095, .006), Vector2(0, .008)], 9)
	_mid.frame = Transform3D.IDENTITY


# A coir mat with a woven border.
func boot_mat() -> void:
	_put("mat", MADE_MAT, _draw_boot_mat, Vector3.ZERO)


func _draw_boot_mat() -> void:
	_rise(_mid, _up(0, 0, .34), Solids.plate(Vector2(.620, .400), .030, 3), [MULCH, Vector2(0, -.004), Vector2(0, .020), Vector2(.010, .030), Vector2(INF, .030)])
	_rise(_mid, _up(0, 0, .34), Solids.plate(Vector2(.550, .330), .016, 2), [WEATHERED.darkened(.08), Vector2(0, .028), Vector2(.004, .035), Vector2(INF, .035)],
			Vector3.RIGHT)
	for x: float in [-.2525, -.2305, .2195, .2415]:
		_near.face(Vector3(x, .0362, .499), Vector3(x + .011, .0362, .499), Vector3(x + .011, .0362, .181), MULCH.lightened(.06), Vector3(x, .0362, .181))


# One rubber boot of a grown-up's size, toe to +Z. `lies`: it has fallen over and shows its sole.
func boot(rubber: Color, lies: bool) -> void:
	_put("boot %s %s" % [rubber.to_html(), lies], MADE_BOOT, _draw_boot.bind(rubber, lies), Vector3.ZERO)


func _draw_boot(rubber: Color, lies: bool) -> void:
	# From the dark inside over the rim and down to the toe. The front and the back of the boot as seen from the side
	# (along, height), half its width, and how far its widest place has sunk towards the sole.
	var stops := [
			[Vector2(-.015, .170), Vector2(-.015, .170), 0.0, 1.0], [Vector2(.039, .294), Vector2(-.069, .294), .052, 1.0],
			[Vector2(.043, .301), Vector2(-.073, .301), .056, 1.0], [Vector2(.047, .297), Vector2(-.077, .297), .060, 1.0],
			[Vector2(.047, .272), Vector2(-.077, .272), .060, 1.0], [Vector2(.042, .268), Vector2(-.072, .268), .055, 1.0],
			[Vector2(.031, .158), Vector2(-.0565, .135), .044, 1.05], [Vector2(.039, .131), Vector2(-.061, .075), .043, 1.1],
			[Vector2(.058, .112), Vector2(-.0605, .038), .043, 1.2], [Vector2(.084, .098), Vector2(-.040, .0125), .044, 1.3],
			[Vector2(.116, .087), Vector2(.015, .010), .049, 1.45]]
	for t: float in [0.0, .45, .85, 1.2, PI * .5]:    # the toe is round
		stops.append([Vector2(.149 + .045 * sin(t), .022 + .052 * cos(t)), Vector2(.090 + .104 * sin(t), .022 - .012 * cos(t)), .052 * cos(t), 1.5])
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for s: Array in stops:
		var ring := PackedVector3Array()
		for i in 16:
			var a := TAU * i / 16
			var p: Vector2 = s[1].lerp(s[0], pow(.5 + .5 * sin(a), s[3]))
			ring.push_back(Vector3(s[2] * cos(a), p.y, p.x))
		rings.push_back(ring)
		tints.push_back(RUBBER if rings.size() < 7 else rubber)
	_mid.skin(rings, tints)
	# The sole stands out all round. Under it are a heel and a pad for the ball of the foot.
	var close := [Vector2(INF, .007)] if lies else []
	_rise(_mid, _up(), _both([Vector2(.0075, -.2050), Vector2(.0215, -.2005), Vector2(.0340, -.1905), Vector2(.0445, -.1755), Vector2(.0525, -.1545),
			Vector2(.0567, -.1290), Vector2(.0565, -.1030), Vector2(.0525, -.0660), Vector2(.0465, -.0150), Vector2(.0460, .0250), Vector2(.0430, .0420),
			Vector2(.0360, .0565), Vector2(.0250, .0665), Vector2(.0110, .0718)]), [RUBBER] + close + [Vector2(0, .007), Vector2(0, .021), Vector2(.020, .028)])
	close = [Vector2(INF, 0)] if lies else []
	_rise(_mid, _up(), _both([Vector2(.044, .004), Vector2(.044, .028), Vector2(.034, .057), Vector2(.012, .070)]), [RUBBER] + close + [Vector2(0, 0), Vector2(0, .008)])
	_rise(_mid, _up(), _both([Vector2(.014, -.198), Vector2(.034, -.186), Vector2(.049, -.158), Vector2(.055, -.117), Vector2(.050, -.070)]),
			[RUBBER] + close + [Vector2(0, 0), Vector2(0, .008)])


# The morning paper, folded once and dropped. The printing is only bars, and a grey picture of hills under the sun.
func newspaper() -> void:
	_put("paper", MADE_PAPER, _draw_newspaper, Vector3.ZERO)


# How high the page lies, from the fold at the left to the open edge at the right. One corner has curled up.
static func _page(x: float, z: float) -> float:
	var curl := maxf(x - .075, 0) * maxf(z - .050, 0) * 1.8
	return .058 - .036 * smoothstep(-.13, .15, x) - .30 * pow(maxf(-.095 - x, 0), 1.5) + curl


func _draw_newspaper() -> void:
	# A thick sheet that comes back over itself. Its edges show the pages.
	var out: Array[Vector2] = [Vector2(.136, 0), Vector2(-.118, 0), Vector2(-.137, .006), Vector2(-.148, .021), Vector2(-.146, .038), Vector2(-.133, .051)]
	var inside: Array[Vector2] = [Vector2(.136, .010), Vector2(-.112, .010), Vector2(-.127, .015), Vector2(-.135, .024), Vector2(-.133, .034), Vector2(-.124, .043)]
	for x: float in [-.095, -.03, .05, .136]:
		out.push_back(Vector2(x, _page(x, 0) - .002))
		inside.push_back(Vector2(x, _page(x, 0) - .012))
	for i in out.size() - 1:
		_quad(_mid, out[i + 1], out[i], .17, -.17, IVORY)
	var pages := [IVORY.darkened(.10), IVORY.darkened(.26), IVORY.darkened(.14)]
	for k in 3:
		var low := k / 3.0
		var high := (k + 1) / 3.0
		_quad(_mid, out[0].lerp(inside[0], high), out[0].lerp(inside[0], low), .17, -.17, pages[k])
		_quad(_mid, out[-1].lerp(inside[-1], low), out[-1].lerp(inside[-1], high), .17, -.17, pages[k])
		for i in out.size() - 1:
			var p := out[i].lerp(inside[i], low)
			var q := out[i + 1].lerp(inside[i + 1], low)
			var r := out[i + 1].lerp(inside[i + 1], high)
			var s := out[i].lerp(inside[i], high)
			_mid.face(Vector3(s.x, s.y, .17), Vector3(r.x, r.y, .17), Vector3(q.x, q.y, .17), pages[k], Vector3(p.x, p.y, .17))
			_mid.face(Vector3(p.x, p.y, -.17), Vector3(q.x, q.y, -.17), Vector3(r.x, r.y, -.17), pages[k], Vector3(s.x, s.y, -.17))
	# The front page is a sheet of its own. It has slipped a little.
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for x: float in [-.133, -.115, -.085, -.03, .03, .08, .105, .125, .143]:
		var ring := PackedVector3Array()
		var row := [.172, .140, .105, .050, -.167]
		for z: float in row:
			ring.push_back(Vector3(x, _page(x, z), z))
		row.reverse()
		for z: float in row:
			ring.push_back(Vector3(x, _page(x, z) - .0016, z))
		rings.push_back(ring)
		tints.push_back(IVORY.lightened(.10))
	_mid.skin(rings, tints)
	# It reads from the open edge down to the fold.
	_ink(.112, .131, -.150, .150, IRON)
	_ink(.099, .102, -.150, .150, STEEL)
	_ink(.076, .090, -.150, .112, IRON)
	for column in 2:
		for row in 7:
			var from := .010 + .073 * column
			_ink(.053 - .0225 * row, .062 - .0225 * row, from, from + (.040 if row == 6 and column else .065), STEEL.lightened(.25))
	var land := STEEL.darkened(.15)
	_ink(-.060, .062, -.150, -.006, STEEL.lightened(.30))
	_ink(-.096, -.060, -.150, -.006, land)
	var hills := [-.052, -.030, -.018, -.034, -.058, -.048, -.036]
	for i in 6:
		var z0 := -.150 + .024 * i
		var spots: Array[Vector3] = []
		for p: Vector2 in [Vector2(-.0605, z0 + .024), Vector2(hills[i + 1], z0 + .024), Vector2(hills[i], z0), Vector2(-.0605, z0)]:
			spots.append(Vector3(p.x, _page(p.x, p.y) + .0016, p.y))
		_mid.face(spots[0], spots[1], spots[2], land, spots[3])
	_mid.turn(Vector3(.026, _page(.026, 0) + .0014, -.046), Vector3(.19, 1, 0), [IVORY, Vector2(.015, 0), Vector2.ZERO], 12)


# A strip of paper from z0 to z1 that lies along the line from p to q.
static func _quad(b: Solids, p: Vector2, q: Vector2, z1: float, z0: float, tint: Color) -> void:
	b.face(Vector3(p.x, p.y, z1), Vector3(q.x, q.y, z1), Vector3(q.x, q.y, z0), tint, Vector3(p.x, p.y, z0))


# One bar of printing on the page.
func _ink(x0: float, x1: float, z0: float, z1: float, tint: Color) -> void:
	var steps := ceili((x1 - x0) / .055)
	for i in steps:
		var a := lerpf(x0, x1, float(i) / steps)
		var c := lerpf(x0, x1, float(i + 1) / steps)
		_mid.face(Vector3(a, _page(a, z1) + .0008, z1), Vector3(c, _page(c, z1) + .0008, z1), Vector3(c, _page(c, z0) + .0008, z0), tint,
				Vector3(a, _page(a, z0) + .0008, z0))


# --- THE SCOOTER ---

func scooter(paint: Color, grip: Color, standing: bool) -> void:
	_put("scooter " + paint.to_html(), MADE_SCOOTER, _draw_scooter.bind(paint), Vector3.ZERO)
	_put("grips " + grip.to_html(), MADE_SCOOTER, _draw_grips.bind(grip), Vector3.ZERO)
	if standing:
		_put("stand", MADE_SCOOTER, _draw_stand, Vector3.ZERO)


func _draw_scooter(paint: Color) -> void:
	for z: float in [-.255, .275]:
		var axle := Vector3(0, .076, z)
		_mid.turn(axle, Vector3.RIGHT, [IVORY, Vector2(0, -.0085), Vector2(.0400, -.0065), Vector2(.0490, -.0130), RUBBER, Vector2(.0660, -.0155), Vector2(.0752, -.0080),
				Vector2(.0752, .0080), Vector2(.0660, .0155), Vector2(.0490, .0130), IVORY, Vector2(.0400, .0065), Vector2(0, .0085)], 22)
		_near.strut(axle + Vector3.LEFT * .030, axle + Vector3.RIGHT * .030, .0085, STEEL)
		for side: float in [-1.0, 1.0]:
			var out := Vector3.RIGHT * side
			for i in 5:
				_near.turn(axle + Vector3.UP.rotated(Vector3.RIGHT, TAU * i / 5) * .0275 + out * .0082, out, [IVORY.darkened(.55), Vector2(.0066, 0), Vector2.ZERO], 7)
			_nail(axle + out * (.0335 if z > 0 else .0345), out, .010, STEEL)
	# The board and its neck are one piece: flat where the foot stands, round where it is welded to the head.
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for s: Array in [[-.166, .086, 0.0, .002, .002], [-.166, .086, 0.0, .086, .016], [-.158, .086, 0.0, .102, .024], [-.140, .086, 0.0, .110, .026],
			[.075, .086, 0.0, .110, .026], [.100, .0868, .12, .100, .0266], [.122, .0915, .36, .082, .028], [.144, .1025, .64, .063, .031], [.168, .1235, .86, .047, .036],
			[.196, .157, .92, .040, .0398], [.240, .215, .92, .040, .0398]]:
		var pose := Transform3D(Basis(Vector3.RIGHT, -s[2]), Vector3(0, s[1], s[0]))
		var ring := PackedVector3Array()
		for p in Solids.plate(Vector2(s[3], s[4]), minf(s[3], s[4]) * .499, 2):
			ring.push_back(pose * Vector3(p.x, p.y, 0))
		rings.push_back(ring)
		tints.push_back(paint)
	_mid.skin(rings, tints)
	_rise(_near, _up(0, .0985, -.036), Solids.plate(Vector2(.086, .218), .018, 2), [IRON, Vector2(0, 0), Vector2(.0008, .0025), Vector2(INF, .0025)])
	# Two arms hold the back wheel, and the mudguard over it is the brake.
	_mid.edge = .003
	for side: float in [-1.0, 1.0]:
		_mid.box(Vector3(side * .029, .081, -.212), Vector3(.011, .024, .128), paint)
	rings = []
	tints = []
	for k in 9:
		var a := lerpf(.36, 2.15, clampf((k - 1) / 6.0, 0, 1))
		var way := Vector3(0, sin(a), cos(a))
		var ring := PackedVector3Array()
		for p in Solids.plate(Vector2(.054, .007), .0034, 1):
			ring.push_back(Vector3(0, .076, -.255) + way * (.086 + maxf(a - 1.7, 0) * .022 + (p.y if k % 8 else 0.0)) + Vector3.LEFT * (p.x if k % 8 else 0.0))
		rings.push_back(ring)
		tints.push_back(paint)
	_mid.skin(rings, tints)
	for k in 3:
		var strip: Array[Vector3] = []
		for a: float in [1.05 + .25 * k, 1.27 + .25 * k]:
			strip.append(Vector3(0, .076, -.255) + Vector3(0, sin(a), cos(a)) * (.0905 + maxf(a - 1.7, 0) * .022))
		var reach := Vector3.RIGHT * .019
		_near.face(strip[0] - reach, strip[0] + reach, strip[1] + reach, IRON, strip[1] - reach)
	# The fork, the head and the column. A clamp holds the thin tube that sets the height.
	var up := Vector3(0, .255, -.051).normalized()
	var foot := Vector3(0, .172, .2556)
	for side: float in [-1.0, 1.0]:
		var top := Vector3(side * .025, .182, .256)
		var low := Vector3(side * .028, .070, .276)
		var line := (top - low).normalized()
		_mid.frame = Transform3D(Basis(Vector3.RIGHT, line, Vector3.RIGHT.cross(line)).orthonormalized(), (top + low) * .5)
		_mid.box(Vector3.ZERO, Vector3(.009, .128, .022), STEEL)
	_mid.frame = Transform3D(Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up)), foot)
	_mid.edge = .006
	_mid.box(Vector3(0, .009, 0), Vector3(.068, .026, .054), paint)
	_mid.edge = 0.0
	_near.frame = _mid.frame
	_mid.turn(Vector3.ZERO, Vector3.UP, [GALVANIZED, Vector2(.0268, .021), Vector2(.0268, .030), paint, Vector2(.0240, .033), Vector2(.0240, .094),
			GALVANIZED, Vector2(.0275, .096), Vector2(.0275, .104), paint, Vector2(.0200, .108), Vector2(.0200, .256)], 13)
	_near.turn(Vector3.ZERO, Vector3.UP, [STEEL, Vector2(.0195, .250), Vector2(.0250, .2515), Vector2(.0250, .276), Vector2(.0140, .280)], 13)
	_mid.turn(Vector3.ZERO, Vector3.UP, [GALVANIZED, Vector2(.0140, .256), Vector2(.0140, .494), STEEL, Vector2(.0185, .496), Vector2(.0185, .522), Vector2(0, .528)], 12)
	for k in 3:
		_near.turn(Vector3(0, .315 + .045 * k, -.0136), Vector3.FORWARD, [IVORY.darkened(.7), Vector2(.0045, .0010), Vector2(0, .0010)], 8)
	_near.edge = .0025
	_near.box(Vector3(.031, .252, .004), Vector3(.007, .044, .013), STEEL)
	_near.edge = 0.0
	_near.turn(Vector3(.0245, .265, .004), Vector3.RIGHT, [STEEL, Vector2(.007, 0), Vector2(.007, .011), Vector2(0, .013)], 6)
	_mid.frame = Transform3D.IDENTITY
	_near.frame = Transform3D.IDENTITY
	_tube(_mid, PackedVector3Array([Vector3(-.166, .672, .147), Vector3(-.070, .670, .156), Vector3(.070, .670, .156), Vector3(.166, .672, .147)]), .0125, GALVANIZED, 10)
	# A bell for the thumb.
	_near.turn(Vector3(-.058, .680, .158), Vector3(0, 1, -.2), [GALVANIZED, Vector2(.007, 0), Vector2(.0185, .006), Vector2(.0178, .013), Vector2(.0110, .0200), Vector2(0, .0230)], 12)


func _draw_grips(grip: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var from := Vector3(side * .088, .6705, .1543)
		_mid.turn(from, Vector3(side * .170, .672, .1467) - from, [grip, Vector2(.0125, 0), Vector2(.0268, .0015), Vector2(.0268, .0065),
				Vector2(.0195, .0120), Vector2(.0203, .0600), Vector2(.0240, .0790), Vector2(.0185, .0870), Vector2(0, .0880)], 12)


func _draw_stand() -> void:
	_tube(_near, Solids.bend([Vector3(.012, .074, -.052), Vector3(.044, .070, -.056), Vector3(.108, .004, -.076)], .018, .3), .0063, STEEL, 6)
	_near.turn(Vector3(.093, .0195, -.0713), Vector3(.015, -.0155, -.0047), [RUBBER, Vector2(.0062, 0), Vector2(.0095, .002), Vector2(.0095, .022), Vector2(0, .026)], 7)


# --- FIREWOOD ---

# The rack, the chopping block with the axe in it, and the thin branches that fill the ends of the short rows.
func woodpile() -> void:
	_put("woodpile", MADE_WOODPILE, _draw_woodpile, Vector3.ZERO)


func _draw_woodpile() -> void:
	_mid.box(Vector3(0, .020, .080), Vector3(1.340, .080, .070), CEDAR.darkened(.25))
	_mid.edge = .006
	_mid.box(Vector3(0, .020, .320), Vector3(1.340, .080, .070), CEDAR.darkened(.25))
	for side: float in [-1.0, 1.0]:
		_mid.box(Vector3(side * .645, .400, .200), Vector3(.050, .840, .070), CEDAR)
	_mid.edge = 0.0
	# Keeps daylight out of the gaps between the logs.
	_mid.box(Vector3(0, .350, .160), Vector3(.880, .540, .200), BARK.darkened(.55))
	for side: float in [-1.0, 1.0]:
		for row: int in [1, 3]:
			_mid.turn(Vector3(side * .566, .148 + row * .172, .025 + side * .012 * row), Vector3.BACK, [BARK_TINTS[row / 2], Vector2(.050, 0), Vector2(.050, .357),
					BARK_TINTS[row / 2].darkened(.15), Vector2(.043, .361), HONEY.lightened(.38), Vector2(0, .361)], 10)
	# The foot of the block spreads into roots.
	var stump := Vector3(.36, 0, .80)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for s: Array in [[.224, -.02, BARK], [.199, .06, BARK], [.190, .326, BARK], [.180, .339, BARK.darkened(.15)], [.166, .340, BARK.darkened(.15)],
			[0.0, .340, HONEY.lightened(.34)]]:
		var ring := PackedVector3Array()
		for i in 24:
			var a := TAU * i / 24
			var r: float = s[0] * (1.0 + .030 * sin(a * 3 + 1) + .020 * sin(a * 7)) + maxf(.06 - s[1], 0) * .32 * maxf(sin(a * 5), 0)
			ring.push_back(stump + Vector3(sin(a) * r, s[1], cos(a) * r))
		rings.push_back(ring)
		tints.push_back(s[2])
	_mid.skin(rings, tints, Vector3.UP)
	# Marks of older blows.
	for cut: Vector3 in [Vector3(-.075, .30, .055), Vector3(.070, -.65, .045), Vector3(-.035, 1.25, .040)]:
		var at := stump + Vector3(cut.x, .3412, cut.x * -.6 - .02)
		var along := Vector3(cos(cut.y), 0, sin(cut.y)) * cut.z
		var side := Vector3(-along.z, 0, along.x).normalized() * .0035
		_near.face(at - along, at + side, at + along, HONEY.darkened(.35), at - side)
	# The axe stands with its edge in the block.
	_mid.frame = Transform3D(Basis(Vector3.UP, .7) * Basis(Vector3.RIGHT, -.55), stump + Vector3(0, .40, 0))
	var haft := PackedVector3Array([Vector3(0, .004, -.052), Vector3(0, .002, .10), Vector3(0, .015, .22), Vector3(0, .016, .33), Vector3(0, .006, .46), Vector3(0, -.014, .56)])
	var run := Solids.length(haft)
	_mid.sweep(haft, [HONEY, Vector2.ZERO, Vector2(.016, .001), Vector2(.0150, run - .09), Vector2(.0215, run - .012), Vector2(.018, run), Vector2(0, run)],
			11, Vector2(.72, 1.12), Vector3.RIGHT)
	rings = []
	tints = []
	# From the poll down to the edge: how far down, half as thick, from where to where it reaches along the haft, and if it is ground bright.
	for s: Array in [[.060, .0165, -.024, .024, 0], [.054, .0195, -.030, .030, 0], [.018, .0225, -.031, .031, 0], [-.022, .0195, -.031, .031, 0],
			[-.052, .0115, -.038, .040, 0], [-.074, .0065, -.047, .052, 0], [-.104, .0010, -.055, .062, 1]]:
		var ring := PackedVector3Array()
		for p: Vector2 in [Vector2(1, .7), Vector2(.7, 1), Vector2(-.7, 1), Vector2(-1, .7), Vector2(-1, -.7), Vector2(-.7, -1), Vector2(.7, -1), Vector2(1, -.7)]:
			ring.push_back(Vector3(p.x * s[1], s[0], lerpf(s[2], s[3], .5 + .5 * p.y)))
		rings.push_back(ring)
		tints.push_back(GALVANIZED if s[4] else Color("#d64436"))
	var poll := PackedVector3Array()
	poll.resize(8)
	poll.fill(Vector3(0, .060, 0))
	rings.push_front(poll)
	tints.push_back(tints[-1])
	_mid.skin(rings, tints)
	_mid.frame = Transform3D.IDENTITY


# A log of 96 mm that runs back from the origin. There are five of them, and two of those are split.
func firewood(kind: int, bark: int) -> void:
	_put("log %d %d" % [kind, bark], MADE_WOODPILE, _draw_log.bind(kind, BARK_TINTS[bark]), Vector3.ZERO)


func _draw_log(kind: int, bark: Color) -> void:
	var from := 0.0
	for angle: float in [[TAU], [TAU], [TAU], [PI, PI], [2.0, 2.2, TAU - 4.2]][kind]:
		var whole := angle == TAU
		var steps := 20 if whole else roundi(angle / .36)
		var middle := from + angle * .5
		var apart := Vector2.ZERO if whole else Vector2.from_angle(middle) * .055
		var outline := PackedVector2Array()
		for i in steps + (0 if whole else 1):
			var a := from + angle * i / steps
			outline.push_back(Vector2.from_angle(a) * (.98 + .025 * sin(a * 2 + kind * 2) + .025 * sin(a * 3 + kind)) + apart)
		var heart := Vector2(.10, .06)
		if not whole:
			outline.push_back(apart)
			heart = apart + Vector2.from_angle(middle) * .45
		var rings: Array[PackedVector3Array] = []
		var tints := PackedColorArray()
		# How far in from the bark, and how far along. Nobody sees the back end, so two corners share a place there.
		for s: Array in [[0.0, -.35, bark], [0.0, -.008, bark], [.11, 0.0, bark.darkened(.15)], [1.0, 0.0, HONEY.lightened(.30 + .05 * (kind * 2 % 4))]]:
			var ring := PackedVector3Array()
			for i in outline.size():
				var q := outline[i - i % 2 if rings.is_empty() and i < steps else i].lerp(heart, s[0]) * .096
				ring.push_back(Vector3(q.x, q.y, s[1]))
			rings.push_back(ring)
			tints.push_back(s[2])
		_mid.skin(rings, tints, Vector3.BACK)
		from += angle


# --- THE BENCH AND THE BINS ---

# Slats on two cast ends, on an apron of paving stones.
func bench() -> void:
	_put("bench", MADE_BENCH, _draw_bench, Vector3.ZERO)


func _draw_bench() -> void:
	_far.edge = .007
	for i in 8:
		_far.box(Vector3((i % 4 - 1.5) * .435, .010, .04 + (i / 4 - .5) * .43), Vector3(.430, .068, .425),
				LIMESTONE.darkened([.12, .07, .15, .10, .08, .14, .09, .13][i]))
	# The back leg runs up behind the slats, and the front leg turns over into the arm.
	for x: float in [-.64, .64]:
		var post := Solids.flow([Vector3(x, .052, -.262), Vector3(x, .170, -.215), Vector3(x, .400, -.182), Vector3(x, .640, -.196), Vector3(x, .905, -.236)], 2)
		var run := Solids.length(post)
		_mid.sweep(post, [IRON, Vector2(.020, 0), Vector2(.0150, .10), Vector2(.0140, run), Vector2(0, run)], 8, Vector2(1.55, 1), Vector3.RIGHT)
		var arm := Solids.flow([Vector3(x, .052, .262), Vector3(x, .160, .212), Vector3(x, .330, .192), Vector3(x, .500, .224)], 2)
		arm.append_array(Solids.flow([Vector3(x, .500, .224), Vector3(x, .585, .232), Vector3(x, .645, .190), Vector3(x, .660, .120)], 3).slice(1))
		arm.append_array(PackedVector3Array([Vector3(x, .656, -.020), Vector3(x, .640, -.196)]))
		_mid.sweep(arm, [IRON, Vector2(.020, 0), Vector2(.0145, .10), Vector2(.0185, .62), Vector2(.0135, Solids.length(arm))], 8, Vector2(1.55, 1), Vector3.RIGHT)
		_timber(_mid, Transform3D(Basis.IDENTITY, Vector3(x, .421, -.191)), Vector2(.038, .026), .390, IRON, .004)
		for z: float in [-.262, .262]:
			_near.turn(Vector3(x, .042, z), Vector3.UP, [IRON, Vector2(.040, 0), Vector2(.040, .008), Vector2(.014, .020)], 12)
		_mid.hoop(Vector3(x, .250, 0), Vector3.RIGHT, .080, .011, IRON, 18, 5)
		for side: float in [-1.0, 1.0]:
			_mid.strut(Vector3(x, .250, side * .080), Vector3(x, .250, side * .200), .011, IRON, 6)
		_mid.strut(Vector3(x, .330, 0), Vector3(x, .412, 0), .011, IRON, 6)
	_mid.edge = .009
	for i in 3:
		_mid.frame = Transform3D(Basis(Vector3.RIGHT, [-.05, .02, .10][i]), Vector3(0, [.459, .461, .466][i], -.140 + i * .140))
		_mid.box(Vector3.ZERO, Vector3(1.520, .052, .122), CEDAR.lightened([.03, .08, .05][i]))
		_near.frame = _mid.frame
		for x: float in [-.64, .64]:
			_near.turn(Vector3(x, .026, 0), Vector3.UP, [GALVANIZED, Vector2(.0140, 0), Vector2(.0110, .0050), Vector2(0, .0072)], 8)
		_mid.frame = Transform3D(Basis(Vector3.RIGHT, -.05 - .05 * i), Vector3(0, .600 + i * .130, [-.156, -.168, -.186][i]))
		_mid.box(Vector3.ZERO, Vector3(1.520, .106, .044), CEDAR.lightened([0.0, .05, .02][i]))
		_near.frame = _mid.frame
		for x: float in [-.64, .64]:
			_near.turn(Vector3(x, 0, .022), Vector3.BACK, [GALVANIZED, Vector2(.0140, 0), Vector2(.0110, .0050), Vector2(0, .0072)], 8)
	_mid.frame = Transform3D.IDENTITY
	_near.frame = Transform3D.IDENTITY


# The slab that the bins stand on, and a screen of boards round two sides of it.
func bin_pad(size: Vector2, high: float, screened: bool) -> void:
	_put("bin pad %s %s" % [size, high], MADE_BINS, _draw_bin_pad.bind(size, high), Vector3.ZERO)
	if screened:
		_put("bin screen %s" % size, MADE_BINS, _draw_bin_screen.bind(size), Vector3.ZERO)


func _draw_bin_pad(size: Vector2, high: float) -> void:
	_far.edge = .008
	_far.box(Vector3(0, (high - .025) * .5, 0), Vector3(size.x, high + .025, size.y), CONCRETE)


func _draw_bin_screen(size: Vector2) -> void:
	var high := 1.08
	var back := size.y * -.5 + .045
	var end := size.x * .5 - .045
	var post := CEDAR.darkened(.14)
	for foot: Vector2 in [Vector2(size.x * -.5 + .05, back), Vector2(end, back), Vector2(end, size.y * .5 - .06)]:
		_timber(_mid, _up(foot.x, -.03, foot.y), Vector2(.075, .075), high + .03, post, .006)
		_rise(_mid, _up(foot.x, high, foot.y), Solids.plate(Vector2(.098, .098), .006, 1), [post, Vector2(INF, -.004), Vector2(0, -.004), Vector2(0, .012), Vector2(INF, .036)])
	_mid.edge = .006
	for row in 4:
		var y := .22 + .24 * row
		_mid.box(Vector3(0, y, back + .050), Vector3(size.x - .03, .15, .024), CEDAR.lightened([.03, .10, 0.0, .07][row]))
		_mid.box(Vector3(end + .050, y, -.01), Vector3(.024, .15, size.y - .07), CEDAR.lightened([.08, 0.0, .05, .02][row]))
		for side: float in [-.036, .036]:
			for x: float in [size.x * -.5 + .05, end - .02]:
				_nail(Vector3(x, y + side, back + .0622), Vector3.BACK, .0055, IRON)
			for z: float in [back + .09, size.y * .5 - .06]:
				_nail(Vector3(end + .0622, y + side, z), Vector3.RIGHT, .0055, IRON)


func dustbin() -> void:
	_put("dustbin", MADE_BINS, _draw_dustbin, Vector3.ZERO)


func _draw_dustbin() -> void:
	var tin := GALVANIZED.darkened(.06)
	# Between its hoops the sheet is pressed into ribs, which stiffen it.
	for wall: Array in [[Vector2(.2150, .022), Vector2(.2262, .346)], [Vector2(.2279, .330), Vector2(.2405, .650)]]:
		var rings: Array[PackedVector3Array] = []
		for s: Vector2 in wall:
			var ring := PackedVector3Array()
			for i in 64:
				var a: float = TAU * (i / 4 + [.10, .42, .58, .94][i % 4]) / 16
				ring.push_back(Vector3(sin(a), 0, cos(a)) * (s.x - (.012 if i % 4 > 1 else 0.0)) + Vector3.UP * s.y)
			rings.push_back(ring)
		var first := _mid._colors.size()
		_mid.skin(rings, PackedColorArray([tin, tin]), Vector3.UP)
		for i in range(first, _mid._colors.size()):
			if (i - first) % 4 > 1:    # hardly any light gets into the grooves
				_mid._colors[i] = tin.darkened(.30)
	# Every hoop ends flush with the ribs.
	_mid.turn(Vector3.ZERO, Vector3.UP, [tin, Vector2(.2110, 0), Vector2(.2170, .004), Vector2(.2195, .028), Vector2(.2174, .046)], 32)
	_mid.turn(Vector3.ZERO, Vector3.UP, [tin, Vector2(.2268, .322), Vector2(.2340, .334), Vector2(.2350, .354), Vector2(.2312, .374)], 32)
	_mid.turn(Vector3.ZERO, Vector3.UP, [tin, Vector2(.2410, .626), Vector2(.2460, .642), Vector2(.2465, .676), Vector2(.2530, .685), Vector2(.2470, .698),
			Vector2(.2380, .691), tin.darkened(.6), Vector2(.2240, .650), Vector2(0, .610)], 32)
	for side: float in [-1.0, 1.0]:
		var out := Vector3.RIGHT * side
		_near.edge = .003
		_near.box(out * .2435 + Vector3.UP * .560, Vector3(.010, .052, .115), STEEL)
		_near.edge = 0.0
		_tube(_near, Solids.bend([out * .246 + Vector3(0, .566, -.044), out * .268 + Vector3(0, .562, -.050), out * .274 + Vector3(0, .500, -.050),
				out * .274 + Vector3(0, .500, .050), out * .268 + Vector3(0, .562, .050), out * .246 + Vector3(0, .566, .044)], .015, .8), .0055, STEEL.darkened(.12), 6)


# The lid is pressed in a step and has a strap to lift it by. Its origin is on the rim of the can.
func dustbin_lid() -> void:
	_put("dustbin lid", MADE_BINS, _draw_dustbin_lid, Vector3.ZERO)


func _draw_dustbin_lid() -> void:
	var tin := GALVANIZED.darkened(.03)
	_mid.turn(Vector3.ZERO, Vector3.UP, [tin.darkened(.6), Vector2(0, .016), Vector2(.2500, -.008), tin, Vector2(.2590, -.018), Vector2(.2650, -.012), Vector2(.2640, .002),
			Vector2(.2480, .012), Vector2(.2310, .013), Vector2(.2230, .005), Vector2(.2110, .023), Vector2(.1500, .049), Vector2(.0760, .063), Vector2(0, .067)], 32)
	var strap := Solids.bend([Vector3(-.082, .0635, 0), Vector3(-.058, .0690, 0), Vector3(-.047, .110, 0), Vector3(.047, .110, 0), Vector3(.058, .0690, 0),
			Vector3(.082, .0635, 0)], .018, .7)
	var run := Solids.length(strap)
	_near.sweep(strap, [IRON, Vector2.ZERO, Vector2(.0085, 0), Vector2(.0085, run), Vector2(0, run)], 6, Vector2(.5, 1.7), Vector3.UP)
	for side: float in [-1.0, 1.0]:
		_nail(Vector3(side * .071, .0696, 0), Vector3.UP, .0065, STEEL)


# A sack of black foil. The folds run up into the neck, which is tied and opens into a tuft.
func sack(wide: float, high: float, tied: bool) -> void:
	_put("sack %s %s %s" % [wide, high, tied], MADE_BINS, _draw_sack.bind(wide, high, tied), Vector3.ZERO)


func _draw_sack(wide: float, high: float, tied: bool) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	# How wide, how high, and how deep the folds are.
	var stops := [[0.0, 0.0, 0.0], [.66, 0.0, .02], [.93, .08, .03], [1.0, .26, .045], [.95, .48, .06], [.77, .69, .09], [.48, .85, .14], [.23, .95, .18]]
	stops.append_array([[.125, 1.0, .10], [.20, 1.07, .25], [.34, 1.16, .32], [.30, 1.165, .32], [.05, 1.03, 0.0]] if tied else [[0.0, .98, 0.0]])
	for s: Array in stops:
		var ring := PackedVector3Array()
		for i in 20:
			var a := TAU * i / 20
			var r: float = wide * s[0] * (1.0 + s[2] * (sin(a * 5 + s[1] * 1.5) + .35 * sin(a * 3 + 1)) + .05 * sin(a * 2 + .6))
			ring.push_back(Vector3(sin(a) * r + .022 * s[1] * s[1], high * s[1], cos(a) * r * .94))
		rings.push_back(ring)
		tints.push_back(IRON.lightened(.04))
	_mid.skin(rings, tints, Vector3.UP)
	if tied:
		_near.hoop(Vector3(.022, high, 0), Vector3.UP, wide * .135, .006, GALVANIZED.lightened(.2), 10, 4)


# A moulded cart on two wheels. It is narrow at the foot, and its lid is hinged on the bar you pull it by.
func recycling_cart() -> void:
	_put("recycling cart", MADE_BINS, _draw_recycling_cart, Vector3.ZERO)


func _draw_recycling_cart() -> void:
	var blue := RECYCLE_BLUE
	var shade := blue.darkened(.12)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	# Width, depth, how far it has moved to the front, height.
	for s: Array in [[.340, .330, .020, 0.0], [.374, .374, .006, .014], [.386, .392, .004, .150], [.430, .445, 0.0, .660], [.436, .452, 0.0, .712], [.470, .488, 0.0, .726],
			[.474, .492, 0.0, .742], [.474, .492, 0.0, .806]]:
		var ring := PackedVector3Array()
		for p in Solids.plate(Vector2(s[0], s[1]), .055, 4):
			ring.push_back(Vector3(p.x, s[3], s[2] - p.y))
		rings.push_back(ring)
		tints.push_back(blue)
	_mid.skin(rings, tints)
	# The lid laps over the rim, with a lip in front for the fingers.
	var lid := blue.darkened(.20)
	_rise(_mid, _up(), Solids.plate(Vector2(.504, .524), .062, 4), [lid.darkened(.3), Vector2(.022, .802), lid, Vector2(.002, .798), Vector2(0, .803), Vector2(0, .828), Vector2(.009, .842),
			Vector2(.036, .849), Vector2(.044, .858), Vector2(.110, .868), Vector2(INF, .870)])
	_mid.edge = .007
	_mid.box(Vector3(0, .808, .268), Vector3(.190, .018, .040), lid)
	# The bar and its two hinges.
	_near.rod(Vector3(-.224, .812, -.292), Vector3(.224, .812, -.292), .0155, IRON, 10)
	for side: float in [-1.0, 1.0]:
		_mid.box(Vector3(side * .150, .800, -.268), Vector3(.044, .050, .072), shade)
	# Wheels, their axle and the box it runs in.
	_mid.box(Vector3(0, .110, -.205), Vector3(.330, .075, .060), shade)
	_near.strut(Vector3(-.235, .100, -.205), Vector3(.235, .100, -.205), .009, IRON, 6)
	for side: float in [-1.0, 1.0]:
		_small_wheel(Vector3(side * .237, .100, -.205), Vector3.RIGHT * side, .100, .023, IRON.lightened(.10), 20)
	# Three arrows that chase each other, moulded into the front.
	var spot := Transform3D(Basis(Vector3.RIGHT, .044), Vector3(0, .440, .2142))
	for i in 3:
		_near.frame = spot * Transform3D(Basis(Vector3.BACK, TAU * i / 3), Vector3.ZERO)
		_draw_arrow(blue.lightened(.42))
	_near.frame = Transform3D.IDENTITY


# A band that runs up one side of a triangle, folds over the corner and ends in a point.
func _draw_arrow(tint: Color) -> void:
	var left: Array[Vector3] = [Vector3(-.0424, .0405, 0), Vector3(-.0216, .0766, 0), Vector3(.0216, .0766, 0), Vector3(.0355, .0525, 0)]
	var right: Array[Vector3] = [Vector3(-.0130, .0235, 0), Vector3(-.0020, .0426, 0), Vector3(.0020, .0426, 0), Vector3(.0061, .0355, 0)]
	for i in 3:
		_near.face(right[i], right[i + 1], left[i + 1], tint.darkened(.10 if i == 1 else 0.0), left[i])
	_near.face(Vector3(.0496, .0607, 0), Vector3(-.0081, .0273, 0), Vector3(.0388, .0128, 0), tint)


# A tyre and its dished disc, turned as one piece, and a cap on the axle.
func _small_wheel(at: Vector3, out: Vector3, r: float, half: float, disc: Color, sides: int) -> void:
	_mid.turn(at, out, [RUBBER, Vector2(0, -half), Vector2(r, half * -.55), Vector2(r, half * .45), Vector2(r * .90, half), Vector2(r * .63, half * .86),
			disc, Vector2(r * .53, half * .42), Vector2(0, half * .62)], sides)
	_mid.turn(at, out, [disc, Vector2(r * .15, half * .50), Vector2(r * .14, half * 1.20), Vector2(0, half * 1.28)], 8)


# --- WORK IN THE YARD ---

func mower(paint: Color) -> void:
	_put("mower " + paint.to_html(), MADE_MOWER, _draw_mower.bind(paint), Vector3.ZERO)


func _draw_mower(paint: Color) -> void:
	# The deck is pressed from one sheet, with a rolled hem.
	_rise(_mid, _up(0, 0, .04), Solids.plate(Vector2(.496, .620), .105, 4), [paint, Vector2(-.002, .072), Vector2(-.004, .092), Vector2(.006, .100), Vector2(.012, .158),
			Vector2(.040, .185), Vector2(.094, .198), Vector2(INF, .200)], Vector3.RIGHT)
	# The engine, under a cowl with a grille for the fan.
	var iron := STEEL.darkened(.30)
	_rise(_mid, _up(0, 0, .065), Solids.plate(Vector2(.262, .286), .070, 3), [RUBBER, Vector2(0, .190), Vector2(0, .212),
			iron, Vector2(0, .283), Vector2(.018, .301), Vector2(INF, .302)], Vector3.RIGHT)
	var light := paint.lightened(.06)
	_near.turn(Vector3(0, .300, .075), Vector3.UP, [light, Vector2(.094, 0), Vector2(.092, .025), Vector2(.079, .039), Vector2(.063, .041),
			RUBBER, Vector2(.060, .034), Vector2(.031, .034), light, Vector2(.028, .042), Vector2(0, .046)], 18)
	for i in 4:
		var way := Vector3.BACK.rotated(Vector3.UP, PI * (.25 + .5 * i))
		var side := Vector3.UP.cross(way) * .005
		var from := Vector3(0, .3408, .075) + way * .026
		_near.face(from - side, from + side, from + side + way * .038, light, from - side + way * .038)
	# Air filter, tank cap, silencer and spark plug.
	_near.edge = .012
	_near.box(Vector3(.150, .250, .030), Vector3(.062, .080, .120), RUBBER)
	_near.edge = 0.0
	_nail(Vector3(.181, .250, .030), Vector3.RIGHT, .014, GALVANIZED)
	_near.turn(Vector3(-.082, .298, -.030), Vector3.UP, [RUBBER, Vector2(.026, 0), Vector2(.026, .018), Vector2(0, .023)], 11)
	_near.turn(Vector3(-.158, .236, .010), Vector3.BACK, [GALVANIZED.darkened(.12), Vector2.ZERO, Vector2(.032, .006), Vector2(.032, .114), Vector2(0, .12)], 12)
	_near.turn(Vector3(0, .258, .203), Vector3.BACK, [IVORY, Vector2(.010, 0), Vector2(.010, .016), RUBBER, Vector2(.013, .017), Vector2(.013, .036), Vector2(0, .040)], 7)
	_tube(_near, Solids.flow([Vector3(0, .258, .236), Vector3(.030, .285, .232), Vector3(.070, .296, .170)], 2), .0045, RUBBER, 4)
	for side: float in [-1.0, 1.0]:
		var out := Vector3.RIGHT * side
		for z: float in [-.20, .26]:
			_small_wheel(Vector3(side * .270, .092, z), out, .096, .024, IVORY, 20)
		_near.edge = .004
		_near.box(Vector3(side * .200, .190, -.232), Vector3(.036, .052, .060), iron)
		_near.edge = 0.0
		_near.turn(Vector3(side * .212, .560, -.511), out, [RUBBER, Vector2(.012, 0), Vector2(.021, .007), Vector2(.019, .018), Vector2(0, .021)], 7)
	# One tube, bent twice. Under its grip hangs the bar that stops the engine.
	_tube(_mid, Solids.bend([Vector3(-.200, .180, -.247), Vector3(-.200, .950, -.780), Vector3(.200, .950, -.780), Vector3(.200, .180, -.247)], .060, .32), .0150, GALVANIZED, 9)
	_mid.rod(Vector3(-.142, .950, -.780), Vector3(.142, .950, -.780), .0225, RUBBER, 10)
	_mid.strut(Vector3(-.200, .620, -.5516), Vector3(.200, .620, -.5516), .011, GALVANIZED, 7)
	_tube(_near, Solids.bend([Vector3(-.198, .815, -.712), Vector3(-.176, .905, -.795), Vector3(.176, .905, -.795), Vector3(.198, .815, -.712)], .030, .9), .0055, STEEL, 4)
	_tube(_near, PackedVector3Array([Vector3(.200, .815, -.712), Vector3(.220, .690, -.595), Vector3(.224, .560, -.470), Vector3(.206, .360, -.280), Vector3(.110, .300, -.060)]), .0042, RUBBER, 4)
	# The bag for the grass hangs behind the deck.
	var cloth := CREAM.darkened(.14)
	var hang := Transform3D(Basis(Vector3.RIGHT, .28), Vector3(0, .300, -.420))
	_rise(_mid, hang, Solids.plate(Vector2(.318, .238), .060, 3), [cloth, Vector2(INF, -.212), Vector2(.052, -.207), Vector2(.010, -.170), Vector2(-.004, -.072),
			cloth.darkened(.16), Vector2(-.006, -.046), cloth, Vector2(.004, .165),
			RUBBER, Vector2(-.007, .168), Vector2(-.007, .190), Vector2(INF, .196)], Vector3.RIGHT)
	_near.frame = hang
	var strap := Solids.bend([Vector3(0, .117, -.100), Vector3(0, .150, -.080), Vector3(0, .150, .030), Vector3(0, .117, .050)], .024, 1.2)
	_near.sweep(strap, [cloth.darkened(.16), Vector2(.010, 0), Vector2(.010, Solids.length(strap))], 5, Vector2(1.5, .45), Vector3.RIGHT)
	_near.frame = Transform3D.IDENTITY


# Clippings in a wicker basket with a rolled rim and two handles.
func grass_basket() -> void:
	_put("grass basket", MADE_MOWER, _draw_grass_basket, Vector3.ZERO)


func _draw_grass_basket() -> void:
	var cane := CEDAR.lightened(.14)
	var dark := cane.darkened(.14)
	_mid.turn(Vector3.ZERO, Vector3.UP, [dark, Vector2(.178, -.02), Vector2(.188, .004), Vector2(.188, .026), cane, Vector2(.181, .034), Vector2(.200, .232),
			dark, Vector2(.209, .240), Vector2(.210, .260), cane, Vector2(.203, .267), Vector2(.215, .438), dark, Vector2(.227, .445), Vector2(.231, .459), Vector2(.223, .473),
			Vector2(.208, .472), Vector2(.200, .440)], 24)
	for side: float in [-1.0, 1.0]:
		_tube(_near, Solids.flow([Vector3(side * .216, .420, -.080), Vector3(side * .234, .505, -.066), Vector3(side * .240, .545, 0), Vector3(side * .234, .505, .066),
				Vector3(side * .216, .420, .080)], 3), .0100, dark, 7)
	_heap(_mid, Vector3(0, .440, 0), Vector3(.188, .112, .188), GRASS_TINTS[1], 18, 2.4)
	# Cut blades lie over the heap like thatch and hang over the rim. They are lit like the heap, or they would glitter.
	for i in 96:
		var a := i * 2.4
		var t := sqrt((i + .5) / 96.0) * PI * .5
		var out := Vector3(sin(a), 0, cos(a))
		var up := (out * sin(t) * .11 + Vector3.UP * cos(t) * .19).normalized()
		var down := (out.rotated(Vector3.UP, .7 * sin(i * 5.0)) * cos(t) * .19 + Vector3.DOWN * sin(t) * .11).normalized()
		var root := Vector3(0, .440, 0) + out * .190 * sin(t) + Vector3.UP * .108 * cos(t)
		var side := up.cross(down) * .007
		var tip := root + down * (.055 + .015 * (i % 4)) + up * (.020 + .011 * (i % 3))
		var tint := GRASS_TINTS[0] if i % 3 == 1 else GRASS_TINTS[1].lightened(.06 + .05 * (i % 4))
		var first := _near._normals.size()
		_near.face(root + side, root - side, tip, tint)
		_near.face(root - side, root + side, tip, tint)
		for k in 6:
			_near._normals[first + k] = up


# A soft heap. `rough`: how lumpy it is.
static func _heap(b: Solids, at: Vector3, size: Vector3, tint: Color, sides: int, rough := 1.0) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for s: Vector2 in [Vector2(1, 0), Vector2(.96, .22), Vector2(.80, .58), Vector2(.48, .88), Vector2(0, 1)]:
		var ring := PackedVector3Array()
		for i in sides:
			var a := TAU * i / sides
			var r := s.x * (1.0 + rough * (.055 * sin(a * 3 + s.y * 4) + .035 * sin(a * 5 + 1 - s.y * 6)))
			ring.push_back(at + size * Vector3(sin(a) * r, s.y * (1.0 + rough * .06 * sin(a * 2 + s.y * 3) * s.x), cos(a) * r))
		rings.push_back(ring)
		tints.push_back(tint)
	b.skin(rings, tints, Vector3.UP)


func barrow(paint: Color) -> void:
	_put("barrow " + paint.to_html(), MADE_BARROW, _draw_barrow.bind(paint), Vector3.ZERO)


# Where the tray is, for a corner of a plate: `out` from the edge of its floor (0) to its rim (1), and `up` likewise.
static func _tray(p: Vector2, out: float, up: float) -> Vector3:
	var low := Vector3(p.x * .58, 0, p.y * -.50 + .01)
	low.y = .180 + (.50 - low.z) * .327
	var rim := Vector3(p.x, 0, .03 - p.y)
	rim.y = .540 + rim.z * .125
	var at := low.lerp(rim, out)
	at.y = lerpf(low.y, rim.y, up)
	return at


func _draw_barrow(paint: Color) -> void:
	var hub := Vector3(0, .158, .50)
	_mid.turn(hub, Vector3.RIGHT, [RUBBER, Vector2(.100, -.0260), Vector2(.140, -.0330), Vector2(.1595, -.0170), Vector2(.1595, .0170), Vector2(.140, .0330),
			Vector2(.100, .0260)], 28)
	_near.strut(hub + Vector3.LEFT * .110, hub + Vector3.RIGHT * .110, .0085, STEEL, 7)
	var wood := CEDAR.lightened(.10)
	for side: float in [-1.0, 1.0]:
		var out := Vector3.RIGHT * side
		_mid.turn(hub, out, [STEEL.lightened(.12), Vector2(.105, .0255), Vector2(.096, .0290), Vector2(.088, .0120), Vector2(.030, .0185), STEEL.darkened(.1), Vector2(.022, .0480), Vector2(0, .0490)], 18)
		# Two shafts of wood carry everything. They run from a sleeve on the axle to the grips.
		var from := Vector3(side * .080, .160, .506)
		var to := Vector3(side * .240, .520, -.620)
		var run := from.distance_to(to)
		_mid.turn(from, to - from, [STEEL.darkened(.15), Vector2(0, -.030), Vector2(.0265, -.026), Vector2(.0275, .056), wood, Vector2(.0245, .058), Vector2(.0245, run - .180), Vector2(.0205, run - .138),
				RUBBER, Vector2(.0250, run - .134), Vector2(.0232, run - .070), Vector2(.0250, run - .012), Vector2(.0180, run), Vector2(0, run)], 11)
		_near.turn(hub + out * .100, out, [STEEL, Vector2(.0150, 0), Vector2(.0150, .012), Vector2(0, .015)], 6)
		# A bent tube on each side to stand on.
		_tube(_mid, Solids.bend([Vector3(side * .150, .305, .055), Vector3(side * .205, .013, -.120), Vector3(side * .215, .013, -.235), Vector3(side * .198, .405, -.300)], .040, .30),
				.0140, STEEL, 8)
	_mid.strut(Vector3(-.190, .110, -.075), Vector3(.190, .110, -.075), .010, STEEL, 7)
	# The tray is one sheet with a rolled rim. Inside, it is drawn as far down as the soil.
	var plate := PackedVector2Array()
	var corners := Solids.plate(Vector2(.540, .760), .095, 4)
	for i in corners.size():
		plate.push_back(corners[i])
		var next := corners[(i + 1) % corners.size()]
		if absf(next.y - corners[i].y) > .2:    # the long sides are warped, so they need corners in between
			plate.append_array([corners[i].lerp(next, .33), corners[i].lerp(next, .67)])
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	# `out` and `up` for _tray(), then how far the edge rolls out and up from there. The ring at .72 keeps the soil behind the warped wall.
	for s: Array in [[0.0, 0.0, 0.0, 0.0], [.14, .03, 0.0, 0.0], [.27, .14, 0.0, 0.0], [.72, .675, 0.0, 0.0], [.96, .96, 0.0, 0.0], [1.0, 1.0, .010, -.004],
			[1.0, 1.0, .017, .004], [1.0, 1.0, .013, .013], [1.0, 1.0, .003, .014], [.97, 1.0, 0.0, .004], [.675, .66, 0.0, 0.0]]:
		var ring := PackedVector3Array()
		for p in plate:
			ring.push_back(_tray(p, s[0], s[1]) + Vector3(p.x / .27, 0, p.y / -.38).limit_length() * s[2] + Vector3.UP * s[3])
		rings.push_back(ring)
		tints.push_back(paint if rings.size() < 11 else paint.darkened(.12))
	var middle := PackedVector3Array()
	middle.resize(plate.size())
	middle.fill(_tray(Vector2.ZERO, 0, 0))
	rings.push_front(middle)
	tints.push_back(tints[-1])
	_mid.skin(rings, tints)
	# The soil fills the tray from wall to wall and is heaped up in the middle.
	rings = []
	tints = []
	var heart := _tray(Vector2.ZERO, .712, .70)
	for s: Vector2 in [Vector2(0, 0), Vector2(.10, .020), Vector2(.32, .078), Vector2(.60, .118), Vector2(.82, .132), Vector2(1, .134)]:
		var ring := PackedVector3Array()
		for i in plate.size():
			var a := TAU * i / plate.size()
			ring.push_back(_tray(plate[i], .712, .70).lerp(heart, s.x) + Vector3.UP * s.y * (1.0 + (1.0 - s.x) * (.16 * sin(a * 3 + 1) + .10 * sin(a * 5))))
		rings.push_back(ring)
		tints.push_back(SOIL.lightened(.06))
	_mid.skin(rings, tints, Vector3.UP)
	for i in 6:
		var a := i * 2.4 + .5
		var r := .42 + .07 * (i % 3)
		var spot := heart + Vector3(sin(a) * .190 * r, .134 * (1.04 - r * r * .9), cos(a) * .270 * r)
		_near.ball(spot, Vector3(.032, .022, .027) * (.7 + .2 * (i % 3)), [SOIL.lightened(.10), SOIL.darkened(.12), SOIL][i % 3], 7, 3)


# A fan of springy tines with bent tips. The handle is y, and the tips point along z.
func rake(paint: Color) -> void:
	_put("rake " + paint.to_html(), MADE_BARROW, _draw_rake.bind(paint), Vector3.ZERO)


func _draw_rake(paint: Color) -> void:
	_mid.turn(Vector3.UP * .185, Vector3.UP, [CREAM.darkened(.22), Vector2(.0125, 0), Vector2(.0140, .650), Vector2(.0100, .664), Vector2(0, .667)], 10)
	_mid.turn(Vector3.UP * .165, Vector3.UP, [STEEL, Vector2.ZERO, Vector2(.020, .004), Vector2(.0165, .060), Vector2(.0125, .062)], 10)
	for i in 11:
		var a := (i - 5) * .118
		var way := Vector3(sin(a), -cos(a), 0)
		var from := Vector3(.0022 * (i - 5), .185, 0)
		var line := PackedVector3Array([from, from + way * .205, from + way * .224 + Vector3.BACK * .010, from + way * .230 + Vector3.BACK * .036])
		_mid.sweep(line, [paint, Vector2(.0036, 0), Vector2(.0050, .08), Vector2(.0042, Solids.length(line))], 4, Vector2(1.25, .45), Vector3(cos(a), sin(a), 0))
	var band := PackedVector3Array()
	for i in 9:
		var a := (i - 4) * .152
		band.push_back(Vector3(sin(a) * .128, .185 - cos(a) * .128, 0))
	_near.pipe(band, .0046, .0046, STEEL, 5)


# Raked together. Every leaf is the one that falls from the trees, folded along its middle.
func leaf_pile() -> void:
	_put("leaf pile", MADE_BARROW, _draw_leaf_pile, Vector3.ZERO)


func _draw_leaf_pile() -> void:
	_heap(_mid, Vector3(0, -.03, 0), Vector3(.350, .205, .320), LEAF_TINTS[2], 16)
	for i in 70:
		var a := i * 2.399963
		var lies := i > 61    # the last few have blown away
		var far := 1.20 + .05 * (i % 5) if lies else sqrt((i + .5) / 62.0)
		var spot := Vector3(sin(a) * .400 * far, .010, cos(a) * .365 * far)
		var up := Vector3(sin(a * 5) * .12, 1, cos(a * 7) * .12)
		if not lies:
			# The outermost lean on the heap with one half in the grass.
			var high := sqrt(1.0 - far * far * .96)
			spot.y = maxf(-.022 + .205 * high, .020)
			up = Vector3(sin(a) * far, maxf(high * 1.9, .75), cos(a) * far).normalized() + Vector3(sin(a * 5), 0, cos(a * 7)) * .14
		# Light ones on top and dark ones round the foot.
		var shade := clampi(int(far * 3.1 + (i * 7 % 5) * .28 - .45), 0, 3)
		_draw_leaf(spot, up.normalized(), a * 1.7, .160 + .015 * (i % 4), LEAF_TINTS[shade])


func _draw_leaf(at: Vector3, up: Vector3, turn: float, size: float, tint: Color) -> void:
	var ahead := up.cross(Vector3.RIGHT.rotated(Vector3.UP, turn)).normalized()
	var pose := Transform3D(Basis(ahead.cross(up), up, -ahead) * size, at)
	var heart := pose * Vector3(0, 0, .035)
	for side: float in [-1.0, 1.0]:
		var line: Array[Vector3] = []
		for i: int in [0, 2, 3, 4, 6, 7, 8, 9, 11]:
			var p: Vector3 = Leaf.EDGE[i]
			line.append(pose * Vector3(p.x * side, p.x * .32, p.z))
		for k in 8:
			if side > 0:
				_near.face(heart, line[k + 1], line[k], tint.lightened(.08))
			else:
				_near.face(heart, line[k], line[k + 1], tint)
	_near.face(pose * Vector3(-.026, .006, .24), pose * Vector3(.020, .006, .46), pose * Vector3(.026, .006, .24), tint.darkened(.25))


# --- THE KITCHEN GARDEN ---

# What a gardener adds to the bed itself (town/flora/growth.gd): a rail to sit on, posts at the corners and a sign for every row.
func kitchen_garden(at: Vector3) -> void:
	_put("kitchen garden", MADE_BED, _draw_kitchen_garden, at)


func _draw_kitchen_garden() -> void:
	_mid.edge = .007
	for side: float in [-1.0, 1.0]:
		_mid.box(Vector3(0, .238, side * .742), Vector3(2.330, .026, .100), CEDAR.lightened(.10))
		_mid.box(Vector3(side * 1.192, .238, 0), Vector3(.100, .026, 1.390), CEDAR.lightened(.04))
		for z: float in [-.742, .742]:
			_mid.box(Vector3(side * 1.192, .130, z), Vector3(.108, .310, .108), CEDAR.darkened(.08))
	_near.edge = .002
	for row in 3:
		_near.frame = Transform3D(Basis(Vector3.UP, .16 * (row - 1)) * Basis(Vector3.RIGHT, -.12), Vector3(1.055, .13, [.600, .150, -.330][row]))
		_near.box(Vector3(0, .080, -.006), Vector3(.016, .200, .007), HONEY)
		_rise(_near, Transform3D(Basis.IDENTITY, Vector3(0, .205, 0)), Solids.plate(Vector2(.105, .080), .014, 3), [IVORY, Vector2(INF, -.003), Vector2(0, -.003), Vector2(0, .003),
				Vector2(.002, .005), Vector2(INF, .005)])
		_draw_vegetable(row, Vector3(0, .200, .0055))
	# A trowel, left in the soil.
	_near.edge = 0.0
	_near.frame = Transform3D(Basis(Vector3.UP, .9) * Basis(Vector3.RIGHT, .40), Vector3(1.060, .150, -.080))
	_rise(_near, Transform3D(Basis.IDENTITY, Vector3(0, .012, -.002)), PackedVector2Array([Vector2(.020, -.060), Vector2(.030, .010), Vector2(.030, .042), Vector2(.018, .058),
			Vector2(-.018, .058), Vector2(-.030, .042), Vector2(-.030, .010), Vector2(-.020, -.060)]), [STEEL, Vector2(INF, 0), Vector2(0, 0), Vector2(0, .003), Vector2(INF, .003)])
	_tube(_near, Solids.bend([Vector3(0, .055, .001), Vector3(0, .085, .016), Vector3(0, .135, .016)], .02, .3), .0055, STEEL, 6)
	_near.turn(Vector3(0, .125, .016), Vector3.UP, [STEEL, Vector2(.0125, 0), Vector2(.0125, .012), HONEY, Vector2(.0150, .030), Vector2(.0135, .070), Vector2(.0165, .098),
			Vector2(.0110, .112), Vector2(0, .115)], 10)
	_near.frame = Transform3D.IDENTITY


# What grows in the row, painted on its sign: a cabbage, a tomato, a carrot.
func _draw_vegetable(row: int, at: Vector3) -> void:
	var green := Color("#4d9440")
	match row:
		0:
			_near.turn(at, Vector3.BACK, [green, Vector2(.029, 0), Vector2.ZERO], 14)
			_near.turn(at + Vector3(0, .002, .0005), Vector3.BACK, [Color("#7cc05e"), Vector2(.022, 0), Vector2.ZERO], 12)
			_near.turn(at + Vector3(0, .005, .0010), Vector3.BACK, [Color("#a5d97e"), Vector2(.013, 0), Vector2.ZERO], 10)
			for a: float in [-.75, 0.0, .75]:
				var way := Vector3(sin(a), cos(a), 0)
				var foot := at + Vector3(0, -.026, .0015)
				var side := way.cross(Vector3.BACK) * .0012
				_near.face(foot + side, foot - side, foot + way * .034, Color("#d8f0bd"))
		1:
			_near.turn(at + Vector3(0, -.004, 0), Vector3.BACK, [Color("#df3c30"), Vector2(.024, 0), Vector2.ZERO], 14)
		2:
			_near.face(at + Vector3(0, -.030, 0), at + Vector3(.014, .008, 0), at + Vector3(.007, .015, 0), Color("#ee8a2e"), at + Vector3(-.007, .015, 0))
			_near.face(at + Vector3(0, -.030, 0), at + Vector3(-.007, .015, 0), at + Vector3(-.014, .008, 0), Color("#ee8a2e"))
	if row:
		for a: float in [-.8, 0.0, .8]:
			var root := at + Vector3(0, .013, .0005)
			_near.face(root + Vector3(-.005, 0, 0), root + Vector3(.005, 0, 0), root + Vector3(sin(a), cos(a), 0) * .018, green)


# --- MORE SHAPES ---

# A closed outline from its right half, which runs from the bottom to the top.
static func _both(half: Array) -> PackedVector2Array:
	var outline := PackedVector2Array(half)
	for i in range(half.size() - 1, -1, -1):
		outline.push_back(half[i] * Vector2(-1, 1))
	return outline


# A cord round a closed line of points that lie in one plane.
static func _cord(b: Solids, line: PackedVector3Array, up: Vector3, r: float, tint: Color, sides: int) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var n := line.size()
	for i in n + 1:
		var way := (line[(i + 1) % n] - line[(i + n - 1) % n]).normalized()
		rings.push_back(Solids._ring(line[i % n], Basis(up, way.cross(up), way), Vector2(r, r), sides))
		tints.push_back(tint)
	b.skin(rings, tints)
