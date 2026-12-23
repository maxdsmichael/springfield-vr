extends RefCounted
## The seating plan for band rehearsal, with the chairs and stands that go with
## it. Each prop is modelled once and stamped where it is needed, so the whole
## band is one mesh in the street's own paint.
const Batch := preload("res://town/exteriors/batch.gd")
const Solids := preload("res://town/exteriors/solids.gd")
const Winds := preload("res://town/opening/winds.gd")
const Strings := preload("res://town/opening/strings.gd")
const Drums := preload("res://town/opening/drums.gd")
const INK := Color("292138")
const METAL := Color("63677b")
const PAPER := Color("fff2cd")
const RED := Color("bd253d")
const NAVY := Color("233779")
const PLUM := Color("693e64")
const KEY := Color("983e80")
const BRASS := Color("f4bc54")
const SEAT := Color("aa6b37")
const BACK := Color("ce944c")
const WOOD := Color("be7742")
const DARK := Color("963f37")
const CARPET := Color("9a4773")
# The chair, the stool and the double bass stand.
const MADE := {METAL: "chrome", SEAT: "oak", BACK: "oak", PLUM: "vinyl", INK: "rubber"}
# Music stands with a card folder, and the clarinet peg with its felt cone.
const MADE_STAND := {METAL: "painted_metal", INK: "painted_metal", RED: "card", PLUM: "card", KEY: "velvet",
		PAPER: "paper"}
const MADE_PODIUM := {BRASS: "brass", BACK: "maple", RED: "cork"}
const MADE_CASE := {NAVY: "leather", INK: "leather", BRASS: "brass"}
const MADE_METRONOME := {DARK: "mahogany", WOOD: "mahogany/y", BRASS: "brass"}
const MADE_LABEL := {PAPER: "paper"}
# Each side as the conductor sees it, front row first, from the aisle outwards.
const WEST := [["flute", "clarinet", "sax"], ["trumpet", "violin", "trumpet"], ["tuba", "snare", "bass"]]
const EAST := [["clarinet", "flute", "recorder"], ["trumpet", "case", "triangle"], ["tuba", "cymbals", "drum"]]
# A tall alto. The opening tour flies it larger still, at the size it always had.
const SAX := 1.10
# The seat dips below this in the middle and rises above it at the sides.
const REST := Vector3(0, .470, 0)
# Height and tilt of the three kinds of music stand.
const DESKS := [Vector2(.950, .42), Vector2(.900, .50), Vector2(.865, .36)]
const PODIUM := Vector2(1.142, 1.083)
# Where the props that stand on the carpet touch it.
const FEET := {
	"chair": [Vector3(.222, 0, .222), Vector3(-.222, 0, .222), Vector3(.226, 0, -.236), Vector3(-.226, 0, -.236)],
	"stool": [Vector3(0, 0, .247), Vector3(.2139, 0, -.1235), Vector3(-.2139, 0, -.1235)],
	"snare": [Vector3(0, 0, -.247), Vector3(.2139, 0, .1235), Vector3(-.2139, 0, .1235)],
	"bass_drum": [Vector3(.245, 0, .257), Vector3(-.245, 0, .257), Vector3(.245, 0, -.257), Vector3(-.245, 0, -.257)],
	"crutch": [Vector3(.270, 0, -.330), Vector3(-.270, 0, -.330), Vector3(.285, 0, .070), Vector3(-.285, 0, .070)]}

# Where each page of printed music lies, and its size. The room prints them with its other
# sheets, so the notes stay smooth from across the floor.
var scores: Array = []

var _made := {}


func seat(target: Batch) -> void:
	var stands := [stand(0), stand(1), stand(2)]
	for one: Solids in stands:
		one.frame = Transform3D.IDENTITY
		for i in 3:
			one.shade(Vector3.BACK.rotated(Vector3.UP, TAU * i / 3) * .258, CARPET)
	for side: int in [-1, 1]:
		for row in 3:
			for col in 3:
				var part: String = (WEST if side < 0 else EAST)[row][col]
				var order := row * 3 + col + (9 if side > 0 else 0)
				var at := _turned(-side * (.083 + col * .087),
						Vector3(side * (1.092 + col * .985), .117 + row * .218, -6.563 - row * 1.67))
				_place(target, part, at, .06 * sin(order * 2.4))
				# The front corners read from a neighbour's stand, and the bass drum
				# from the cymbal player's.
				if part in ["sax", "recorder", "drum"]:
					continue
				# Stands are pushed aside as if the players had just got up, so the
				# instruments show from the aisle.
				var aside: float = side * [.34, .04, .24][col]
				var kind := order % 3
				var stood := at * _turned(PI + atan2(aside, .65), Vector3(aside, 0, .66))
				stands[kind].stamp(target, stood)
				var desk := stood * _tipped(DESKS[kind])
				if kind == 0:
					_score(desk, Vector2(-.1175, .004), Vector2(.232, .305))
					_score(desk, Vector2(.1175, .004), Vector2(.232, .305))
				elif kind == 1:
					_score(desk, Vector2(.020, .004), Vector2(.236, .312))
				if part == "cymbals":
					# The bass drum's beater waits on the ledge.
					_put(target, Drums.beater, desk
							* Transform3D(Basis(Vector3.BACK, .065 - PI * .5), Vector3(-.21, -.1450, .034)))
	var front := _turned(0, Vector3(0, .012, -4.33))
	podium().stamp(target, front)
	for s: float in [-1., 1.]:
		_score(front * _tipped(PODIUM), Vector2(s * .219, .010), Vector2(.430, .490))


func _score(desk: Transform3D, middle: Vector2, size: Vector2) -> void:
	scores.append([desk.translated_local(Vector3(middle.x, middle.y, .0045)), size])


static func _tipped(desk: Vector2) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -desk.y), Vector3.UP * desk.x)


# One player's place. Everything rests on something, the way it would be left.
func _place(target: Batch, part: String, at: Transform3D, stray: float) -> void:
	match part:
		"snare":
			_put(target, stool, at * _turned(0, Vector3(0, 0, -.18)))
			_put(target, Drums.snare, at * _turned(.35, Vector3(0, 0, .16)))
			return
		"drum":
			_put(target, Drums.bass_drum, at * _turned(-.10, Vector3(-.02, 0, -.12)))
			return
		"bass":
			_put(target, stool, at * _turned(0, Vector3(.44, 0, -.30)))
			var cradle := at * _turned(.20, Vector3(-.04, 0, .02))
			_put(target, crutch, cradle)
			_put(target, Strings.double_bass, cradle * Transform3D(Basis(Vector3.RIGHT, -.10), Vector3.ZERO))
			return
	_put(target, chair, at * _turned(stray, Vector3.ZERO))
	match part:
		"flute":
			_put(target, Winds.flute, at * _turned(.34 + stray, REST + Vector3(.02, .0195, .02)))
		"clarinet":
			_put(target, peg, at * _turned(0, Vector3(-.36, 0, .16)))
			_put(target, Winds.clarinet, at * _turned(.5, Vector3(-.36, .052, .16)))
		"trumpet":
			# On its bell and rear bow, with the second slide kept off the seat.
			_put(target, Winds.trumpet, at * _turned(.42 + stray * 2, REST + Vector3(-.05, .0535, -.045))
					* Transform3D(Basis(Vector3.RIGHT, -.10) * Basis(Vector3.BACK, -PI * .5), Vector3.ZERO))
		"violin":
			_put(target, Strings.violin, at * _laid(-1.45, REST + Vector3(-.195, .0375, -.025)))
			_put(target, Strings.bow, at * _laid(-1.52, REST + Vector3(-.310, .0045, .152))
					* _turned(1.45, Vector3.ZERO))
		"recorder":
			_put(target, Winds.recorder, at * _laid(1.15, REST + Vector3(.150, .0160, .070)))
		"triangle":
			_put(target, Drums.triangle, at * _turned(.5, REST + Vector3(.01, .002, .02)))
		"cymbals":
			_put(target, Drums.cymbal, at * _turned(.7, REST + Vector3(-.02, .004, .035)))
			_put(target, Drums.cymbal, at * Transform3D(Basis(Vector3.RIGHT, 1.30) * Basis(Vector3.UP, 1.1),
					REST + Vector3(.03, .212, -.150)))
		"case":
			_put(target, case, at * _turned(.10, REST + Vector3(0, .004, .01)))
		"tuba":
			_put(target, Winds.tuba, at * Transform3D(Basis(Vector3.UP, -.10) * Basis(Vector3.RIGHT, -.075),
					REST + Vector3(.01, -.004, .045)))
		"sax":
			# The bow takes the weight and the chair's back stops the fall.
			_put(target, Winds.saxophone, at * Transform3D((Basis(Vector3.UP, -.36) * Basis(Vector3.RIGHT, -.28))
					.scaled_local(Vector3.ONE * SAX), REST + Vector3(-.07, -.0155, -.055)))


# Model each prop once, however often it is seen. The carpet of this room is dark under its feet.
func _put(target: Batch, prop: Callable, at: Transform3D) -> void:
	if not _made.has(prop):
		_made[prop] = prop.call()
		for foot: Vector3 in FEET.get(String(prop.get_method()), []):
			_made[prop].shade(foot, CARPET)
	_made[prop].stamp(target, at)


static func _turned(yaw: float, at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), at)


# On its back, for a prop that is modelled upright.
static func _laid(yaw: float, at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI * .5), at)


# ---------- Furniture ----------
# A stacking chair: one bent tube a side, a back leg, and two dished boards.
static func chair() -> Solids:
	var b := Solids.new()
	b.made = MADE
	var shoe := [INK, Vector2(.0172, 0), Vector2(.0125, .034), METAL]
	for s: float in [-1., 1.]:
		var tube := Solids.bend([Vector3(.222 * s, 0, .222), Vector3(.196 * s, .438, .178),
				Vector3(.196 * s, .438, -.178), Vector3(.182 * s, .895, -.268)], .055, .55)
		var run := Solids.length(tube)
		b.sweep(tube, shoe + [Vector2(.0125, run), INK, Vector2(0, run + .005)], 6)
		b.sweep(PackedVector3Array([Vector3(.226 * s, 0, -.236), Vector3(.196 * s, .438, -.090)]),
				shoe + [Vector2(.0125, .462)], 6)
		# Rivets through the seat.
		for z: float in [.105, -.125]:
			b.turn(Vector3(.196 * s, .4712, z), Vector3.UP, [METAL, Vector2(.0086, 0), Vector2(0, .0030)], 6)
	b.strut(Vector3(-.213, .200, -.170), Vector3(.213, .200, -.170), .0085, METAL)
	# The seat rolls down under the knees and its sides turn up.
	var dished := func(p: Vector2) -> float:
		return .20 * p.x * p.x - .0200 * smoothstep(-.110, -.225, p.y) + .0090 * smoothstep(.120, .216, p.y)
	var flat := Transform3D(Basis(Vector3.RIGHT, -PI * .5), Vector3(0, .4640, 0))
	_board(b, flat, Vector2(.468, .432), SEAT, dished, [Vector2(.3, 0)])
	var curved := func(p: Vector2) -> float: return .50 * p.x * p.x
	var back := Transform3D(Basis(Vector3.RIGHT, -.19), Vector3(0, .800, -.2405))
	_board(b, back, Vector2(.455, .240), BACK, curved)
	b.frame = back
	for s: float in [-1., 1.]:
		# The board is bent, so its bolts stand a little askew.
		b.turn(Vector3(.183 * s, .004, .0166), Vector3(-.183 * s, 0, 1), [INK, Vector2(.0100, 0), Vector2(0, .0055)], 7)
	b.frame = Transform3D.IDENTITY
	return b


# Plywood is cut flat, then pressed. The mould says how far each point moves
# forward, and its slope turns the normals to match. `bends` are more rings
# inside the front, for a mould that does not run straight to the middle.
static func _board(b: Solids, at: Transform3D, size: Vector2, tint: Color, mould: Callable, bends := []) -> void:
	# A squared-off oval (its power is 5). These directions keep every side within
	# two millimetres of the curve, so a few points are enough to look round.
	var outline := PackedVector2Array()
	for i in 24:
		var out := Vector2.from_angle(deg_to_rad(90 * (i / 6) + [3, 16, 34, 56, 74, 87][i % 6]))
		var reach := (out * size * .5).abs()
		var whole := pow(pow(reach.x, 5 / 4.) + pow(reach.y, 5 / 4.), 1 / 5.)
		outline.push_back(out.sign() * size * .5 * Vector2(pow(reach.x, 1 / 4.), pow(reach.y, 1 / 4.)) / whole)
	var flat := Solids.new()
	flat.made = b.made
	# The edge shows its light plies, and the front catches the light where it was sanded round.
	flat.raise(outline, Vector2(-.05, .05), [tint, Vector2(1, -.0125), Vector2(0, -.0125),
			tint.lightened(.18), Vector2(0, -.0014), tint, Vector2(.010, 0)] + bends + [Vector2(1, 0)])
	for i in flat._points.size():
		var p := Vector2(flat._points[i].x, flat._points[i].y)
		var z: float = mould.call(p)
		var slope := Vector2(mould.call(p + Vector2(.001, 0)) - z, mould.call(p + Vector2(0, .001)) - z) / .001
		var n := flat._normals[i]
		flat._points[i].z += z
		flat._normals[i] = Vector3(n.x - slope.x * n.z, n.y - slope.y * n.z, n.z).normalized()
	flat.stamp(b, at)


static func stool() -> Solids:
	var b := Solids.new()
	b.made = MADE
	var piping := PLUM.darkened(.3)
	b.turn(Vector3(0, .520, 0), Vector3.UP, [INK, Vector2(0, 0), Vector2(.140, .002), PLUM, Vector2(.166, .024), piping, Vector2(.1704, .038), Vector2(.166, .044), PLUM, Vector2(.162, .064),
			Vector2(.142, .080), Vector2(.060, .0835), Vector2(0, .0755)], 16)
	b.turn(Vector3(0, .5955, 0), Vector3.UP, [piping, Vector2(.0125, 0), Vector2(.0100, .0036), Vector2(0, .0052)], 8)
	b.turn(Vector3.ZERO, Vector3.UP, [METAL, Vector2(.0165, .197), Vector2(.0165, .420), INK, Vector2(.0280, .422),
			Vector2(.0280, .460), METAL, Vector2(.0135, .463), Vector2(.0135, .508), INK, Vector2(.0560, .5205)], 9)
	Drums.knob(b, Vector3(.0250, .441, 0), Vector3.RIGHT, .0135, INK)
	for i in 3:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 3)
		b.strut(Vector3.UP * .440, out * .245 + Vector3.UP * .014, .0110, METAL)
		b.strut(Vector3.UP * .215, out * .140 + Vector3.UP * .195, .0075, METAL, 5)
		Drums.boot(b, out * .247, .0190)
	return b


# A folding concert stand. Origin on the floor, desk facing +Z. It leaves the
# frame on the desk, ready for whatever is put there.
static func _desk(y: float, tilt: float, size: Vector2, reach: float, bar: float) -> Solids:
	var b := Solids.new()
	b.made = MADE_STAND
	for i in 3:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 3)
		var leg := PackedVector3Array([Vector3.UP * .135, out * reach * .55 + Vector3.UP * .088,
				out * reach + Vector3.UP * bar * .72])
		var run := Solids.length(leg)
		b.sweep(leg, [INK, Vector2(bar * .95, 0), Vector2(bar * .68, run), Vector2(0, run + .002)], 5)
	var joint := y * .60
	b.turn(Vector3.ZERO, Vector3.UP, [INK, Vector2(bar * 2.1, .080), Vector2(bar * 2.2, .160),
			METAL, Vector2(bar, .172), Vector2(bar, joint), INK, Vector2(bar * 1.6, joint + .002),
			Vector2(bar * 1.6, joint + .055), METAL, Vector2(bar * .70, joint + .058), Vector2(bar * .70, y - .010)], 6)
	Drums.knob(b, Vector3(bar * 1.5, joint + .029, 0), Vector3.RIGHT, bar, INK)
	b.frame = Transform3D(Basis(Vector3.RIGHT, -tilt), Vector3.UP * y)
	# The desk turns on a barrel and is riveted to a plate.
	b.box(Vector3(0, -.010, -.0105), Vector3(.070, size.y * .42, .009), INK)
	b.turn(Vector3(-.036, -.010, -.0200), Vector3.RIGHT, [INK, Vector2(0, 0), Vector2(.0130, 0), Vector2(.0130, .072),
			Vector2(0, .072)], 6)
	for e: float in [-1., 1.]:
		b.turn(Vector3(0, -.010 + e * size.y * .16, -.0148), Vector3.FORWARD, [METAL, Vector2(.0075, 0),
				Vector2(0, .0030)], 6)
	# Pressed from one sheet with a rolled rim, and a ledge that is bent up in front.
	var k := 4 / (size.x + size.y)
	b.raise(Solids.plate(size, .032), Vector2.ZERO, [METAL, Vector2(1, -.0060), Vector2(0, -.0060),
			INK, Vector2(.0012 * k, .0027), METAL, Vector2(.0060 * k, .0002), Vector2(1, .0002)])
	var low := size.y * -.5
	var wide := size.x - .034
	b.box(Vector3(0, low + .013, .0290), Vector3(wide, .0044, .0580), INK)
	b.box(Vector3(0, low + .0190, .0585), Vector3(wide, .0164, .0050), INK)
	return b


# Three kinds of desk: an open part, a single sheet, and a folder left closed.
static func stand(kind: int) -> Solids:
	var b := _desk(DESKS[kind].x, DESKS[kind].y, Vector2(.505, .345), .265, .0125)
	if kind == 2:
		b.box(Vector3(-.030, -.002, .0044), Vector3(.262, .322, .0022), RED)
		b.box(Vector3(-.030, -.002, .0084), Vector3(.250, .306, .0058), PAPER)
		b.box(Vector3(-.030, -.002, .0124), Vector3(.262, .322, .0022), RED)
		b.turn(Vector3(-.158, -.164, .0086), Vector3.UP, [PLUM, Vector2(0, 0), Vector2(.0064, 0), Vector2(.0064, .324),
				Vector2(0, .324)], 7)
		_label(b, Vector3(-.026, .055, .0140))
	return b


static func podium() -> Solids:
	var b := _desk(PODIUM.x, PODIUM.y, Vector2(1.024, .563), .330, .0190)
	b.made = MADE_PODIUM
	b.box(Vector3(0, .010, .0060), Vector3(.007, .490, .0070), BRASS)
	baton(b, Vector3(.330, -.196, .0170), Vector3(.470, .190, .0130), BACK, RED, 9)
	return b


static func _label(b: Solids, at: Vector3) -> void:
	var before := b.made
	b.made = MADE_LABEL    # the dark lines are ink on the paper
	b.panel(at.x, at.y, at.z, .130, .062, PAPER)
	b.panel(at.x, at.y + .009, at.z + .0006, .092, .007, INK)
	b.panel(at.x, at.y - .009, at.z + .0006, .064, .007, INK)
	b.made = before


# A cork bulb that fits the palm, and a tapered stick.
static func baton(b: Solids, from: Vector3, to: Vector3, stick: Color, grip: Color, sides := 14) -> void:
	var run := from.distance_to(to)
	b.turn(from, to - from, [grip, Vector2(0, 0), Vector2(run * .012, run * .0025), Vector2(run * .021, run * .012),
			Vector2(run * .027, run * .029), Vector2(run * .029, run * .050), Vector2(run * .0265, run * .078),
			Vector2(run * .0205, run * .112), Vector2(run * .0150, run * .146), Vector2(run * .0125, run * .162),
			stick, Vector2(run * .0105, run * .163), Vector2(run * .0055, run * .990), Vector2(run * .0035, run * .998),
			Vector2(0, run)], sides)


# Clarinet peg: a felt-covered cone on three folding feet, turned so that none
# hangs over the step beside the aisle.
static func peg() -> Solids:
	var b := Solids.new()
	b.made = MADE_STAND
	b.turn(Vector3.ZERO, Vector3.UP, [INK, Vector2(.030, .020), Vector2(.034, .028), Vector2(.034, .044),
			Vector2(.026, .0515), KEY, Vector2(.0150, .054), Vector2(.0125, .146), Vector2(.0066, .165), Vector2(0, .168)], 10)
	for i in 3:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3)
		var leg := PackedVector3Array([Vector3.UP * .036, out * .085 + Vector3.UP * .026, out * .150 + Vector3.UP * .0075])
		var run := Solids.length(leg)
		b.sweep(leg, [INK, Vector2(.0085, 0), Vector2(.0066, run), Vector2(0, run + .002)], 5)
	return b


# Double bass stand: a cradle under the lower bouts and a post behind the back.
static func crutch() -> Solids:
	var b := Solids.new()
	b.made = MADE
	for s: float in [-1., 1.]:
		var arm := Solids.bend([Vector3(0, .165, -.265), Vector3(.215 * s, .165, -.265),
				Vector3(.250 * s, .165, .040)], .05, .6)
		var run := Solids.length(arm)
		b.sweep(arm, [METAL, Vector2(.0110, 0), Vector2(.0110, run), Vector2(0, run + .002)], 6)
		for leg: Array in [[Vector3(.215 * s, .165, -.240), Vector3(.270 * s, .012, -.330)],
				[Vector3(.247 * s, .165, .015), Vector3(.285 * s, .012, .070)]]:
			b.strut(leg[0], leg[1], .0110, METAL)
			Drums.boot(b, Vector3(leg[1].x, 0, leg[1].z), .0190)
		b.sweep(PackedVector3Array([Vector3(.238 * s, .166, -.090), Vector3(.248 * s, .166, .035)]),
				[INK, Vector2(.0110, 0), Vector2(.0200, .004), Vector2(.0200, .120), Vector2(.0110, .124)], 8)
	b.strut(Vector3(0, .160, -.265), Vector3(0, .800, -.330), .0120, METAL)
	var yoke := Solids.flow([Vector3(-.120, .815, -.268), Vector3(-.060, .800, -.322), Vector3(.060, .800, -.322),
			Vector3(.120, .815, -.268)], 2)
	var wide := Solids.length(yoke)
	b.sweep(yoke, [INK, Vector2(0, -.001), Vector2(.0145, .006), Vector2(.0145, wide - .006), Vector2(0, wide + .001)], 7)
	return b


# A violin case lying flat, latched, with its handle to the front and a paper tag.
static func case() -> Solids:
	var b := Solids.new()
	b.made = MADE_CASE
	var side := Solids.flow([Vector3(.045, -.396, 0), Vector3(.085, -.390, 0), Vector3(.118, -.372, 0), Vector3(.137, -.336, 0),
			Vector3(.143, -.275, 0), Vector3(.137, -.185, 0), Vector3(.119, -.105, 0), Vector3(.098, -.030, 0),
			Vector3(.084, .060, 0), Vector3(.077, .180, 0), Vector3(.075, .310, 0), Vector3(.069, .356, 0),
			Vector3(.052, .383, 0), Vector3(.025, .392, 0)], 1)
	var outline := PackedVector2Array()
	for p in side:
		outline.push_back(Vector2(p.x, p.y))
	for i in range(side.size() - 1, -1, -1):
		outline.push_back(Vector2(-side[i].x, side[i].y))
	b.frame = _laid(-PI * .5 - .24, Vector3(-.03, 0, .01))
	# A padded lid on a tray. The brass rail in the groove between them is rolled.
	b.raise(outline, Vector2(-.24, .24), [NAVY, Vector2(1, 0), Vector2(.035, .003), Vector2(0, .022), Vector2(0, .048),
			BRASS, Vector2(-.020, .0505), Vector2(-.020, .0595), NAVY, Vector2(0, .0620),
			Vector2(.016, .089), Vector2(.14, .1015), Vector2(1, .108)])
	# The handle turns in two brass eyes.
	var handle := Solids.bend([Vector3(.128, -.213, .055), Vector3(.176, -.205, .055), Vector3(.158, -.085, .055),
			Vector3(.104, -.094, .055)], .020, .55)
	var run := Solids.length(handle)
	b.sweep(handle, [BRASS, Vector2(.0066, 0), Vector2(.0066, .036), INK, Vector2(.0098, .042),
			Vector2(.0098, run - .042), BRASS, Vector2(.0066, run - .036), Vector2(.0066, run)], 7)
	for eye: Array in [[Vector3(.133, -.2125, .055), Vector3(.9867, .1644, 0)], [Vector3(.112, -.0955, .055), Vector3(.965, -.262, 0)]]:
		b.turn(eye[0], eye[1], [BRASS, Vector2(.0135, 0), Vector2(.0120, .0090), Vector2(0, .0105)], 8)
	# A hinged catch over each end of the rail.
	for latch: Array in [[Vector3(.1425, -.290, .055), .04], [Vector3(.0870, .030, .055), -.12]]:
		b.frame = _laid(-PI * .5 - .24, Vector3(-.03, 0, .01)) * Transform3D(Basis(Vector3.BACK, latch[1]), latch[0])
		b.box(Vector3(.0050, 0, .0010), Vector3(.0070, .034, .0360), BRASS)
		b.turn(Vector3(.0080, -.0185, .0130), Vector3.UP, [BRASS, Vector2(0, 0), Vector2(.0040, 0), Vector2(.0040, .037),
				Vector2(0, .037)], 6)
	b.frame = _laid(-PI * .5 - .24, Vector3(-.03, 0, .01))
	_label(b, Vector3(-.005, -.221, .1085))
	return b


# A wind-up metronome in a wooden case, its pendulum caught mid swing.
static func metronome() -> Solids:
	var b := Solids.new()
	b.made = MADE_METRONOME
	var foot := Vector3(.108, .052, .088)
	var top := Vector3(.046, .400, .038)
	# A moulded plinth on four feet, the case with its rounded corners, and a cap.
	_stack(b, [DARK, Vector3(.123, .006, .104), Vector3(.125, .008, .106), Vector3(.125, .034, .106), Vector3(.121, .038, .102),
			Vector3(.119, .044, .100), Vector3(.114, .050, .094), Vector3(.106, .053, .086)])
	_stack(b, [WOOD, Vector3(foot.x, .050, foot.z), top])
	_stack(b, [DARK, Vector3(.050, .398, .042), Vector3(.0555, .401, .0475), Vector3(.056, .404, .048), Vector3(.056, .411, .048),
			Vector3(.0535, .4155, .0455), Vector3(.047, .417, .039)])
	for i in 4:
		b.turn(Vector3([.098, .098, -.098, -.098][i], 0, [.080, -.080, .080, -.080][i]), Vector3.UP, [DARK, Vector2(.0105, 0),
				Vector2(.0125, .002), Vector2(.0125, .007)], 14)
	# The dial lies on the sloping front, a finger's width inside its edges, in a frame of its own.
	var slope := Vector3(0, top.y - foot.y, top.z - foot.z).normalized()
	b.frame = Transform3D(Basis(Vector3.RIGHT, slope, Vector3.RIGHT.cross(slope)), Vector3(0, foot.y, foot.z))
	b.face(Vector3(-.082, .020, .0015), Vector3(.082, .020, .0015), Vector3(.034, .330, .0015),
			INK, Vector3(-.034, .330, .0015))
	Drums.strap(b, Solids.bend([Vector3(-.002, .020, .002), Vector3(.082, .020, .002), Vector3(.034, .330, .002),
			Vector3(-.034, .330, .002), Vector3(-.082, .020, .002), Vector3(.002, .020, .002)], .007, .4), Vector3.BACK,
			Vector2(.0070, .0062), DARK)
	for i in 8:
		b.panel(0, .080 + i * .032, .0025, .052 - i * .003, .006, PAPER)
	b.turn(Vector3(.004, .030, .0015), Vector3.BACK, [BRASS, Vector2(.0095, 0), Vector2(.0095, .010), Vector2(.0075, .0135),
			Vector2(0, .0145)], 14)
	b.turn(Vector3(.004, .030, .010), Vector3(-.056, .350, 0), [BRASS, Vector2(.0034, 0), Vector2(.0034, .353),
			Vector2(.0020, .3545), Vector2(0, .3545)], 8)
	# The weight slides on the rod, wide side up.
	b.frame *= Transform3D(Basis(Vector3.BACK, .152), Vector3(-.030, .235, .011))
	b.raise(PackedVector2Array([Vector2(.0125, -.0150), Vector2(.0145, -.0135), Vector2(.0180, .0125), Vector2(.0165, .0150),
			Vector2(-.0165, .0150), Vector2(-.0180, .0125), Vector2(-.0145, -.0135), Vector2(-.0125, -.0150)]), Vector2.ZERO,
			[BRASS, Vector2(1, -.0065), Vector2(.10, -.0065), Vector2(0, -.0048), Vector2(0, .0048), Vector2(.10, .0065),
			Vector2(1, .0065)])
	b.frame = Transform3D.IDENTITY
	# The key that winds it.
	b.turn(Vector3(.080, .150, -.010), Vector3.RIGHT, [BRASS, Vector2(.0100, 0), Vector2(.0100, .0135), Vector2(.0080, .0155),
			Vector2(.0036, .016), Vector2(.0036, .0270)], 12)
	b.sweep(PackedVector3Array([Vector3(.1035, .150, -.010), Vector3(.1220, .150, -.010)]), [BRASS, Vector2(0, 0),
			Vector2(.55, 0), Vector2(.92, .004), Vector2(1, .010), Vector2(.85, .0155), Vector2(.40, .0185), Vector2(0, .0185)],
			14, Vector2(.0165, .0032), Vector3.UP)
	return b


# Wood with rounded corners, built up from (half width, height, half depth) with the grain upright.
static func _stack(b: Solids, stops: Array) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var first: Vector3 = stops[1]
	var last: Vector3 = stops[-1]
	for stop: Vector3 in [Vector3(0, first.y, 0)] + stops.slice(1) + [Vector3(0, last.y, 0)]:
		var ring := PackedVector3Array()
		for p in Solids.plate(Vector2(maxf(stop.x, .01), maxf(stop.z, .01)) * 2, .007, 3):
			ring.push_back(Vector3(p.x, stop.y, -p.y) if stop.x > 0 else Vector3(0, stop.y, 0))
		rings.push_back(ring)
		tints.push_back(stops[0])
	b.skin(rings, tints, Vector3.UP)
