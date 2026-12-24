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

# Where each page of printed music lies, and its size. The room prints them with its other
# sheets, so the notes stay smooth from across the floor.
var scores: Array = []
var desks := {}

var _made := {}


static func place(side: int, row: int, col: int) -> Transform3D:
	return _turned(-side * (.083 + col * .087),
			Vector3(side * (1.092 + col * .985), .117 + row * .218, -6.563 - row * 1.67))


func seat(target: Batch, concert := false) -> void:
	var stands := [] if concert else [stand(0), stand(1), stand(2)]
	for side: int in [-1, 1]:
		for row in 3:
			for col in 3:
				var part: String = (WEST if side < 0 else EAST)[row][col]
				var order := row * 3 + col + (9 if side > 0 else 0)
				var at := place(side, row, col)
				if not concert:
					_place(target, part, at, .06 * sin(order * 2.4))
				elif part == "snare":
					_put(target, stool, at * _turned(PI / 3., Vector3(0, 0, -.393)))
				elif order == 6:
					_put(target, chair, at.translated_local(Vector3(0, 0, -.172)))
				elif side > 0 and row == 2:
					_put(target, chair, at.translated_local(Vector3(0, 0, -.47)))
				elif part != "bass":
					_put(target, chair, at)
				if concert:
					# Let the whole slide pass above the desk, and leave a
					# bow's width beside the larger upright instruments.
					var offset := side * .145
					var high := .879
					if order in [3, 10, 12, 13]:
						offset = .305
						high = .844
					if order in [0, 1, 4, 5, 9]:
						offset = -.133
					if order == 5:
						offset = .253
					if order in [2, 11, 14]:
						offset = side * .329
					if order in [6, 8]:
						offset = -.32
					if order >= 15:
						high = 1.036
						offset = .298
					if order == 7:
						offset = -.19
						music_stand(target, 18, at, .397, .73, 1.29)
					music_stand(target, order, at, offset, .72, high)
					continue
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
	podium(concert).stamp(target, front)
	if concert:
		return
	for s: float in [-1., 1.]:
		_score(front * _tipped(PODIUM), Vector2(s * .219, .010), Vector2(.430, .490))


# One open book per line. The two percussion desks share a player.
func music_stand(target: Batch, index: int, at: Transform3D, x: float, forward: float, height: float) -> void:
	var place_at := at * _turned(PI + atan2(x, forward), Vector3(x, 0, forward))
	var prop := _desk(height, .48, Vector2(.505, .345), .227, .0125)
	# Rolled back edge, tilt hinge, wing nut and rivets.
	prop.box(Vector3(0, .152, -.010), Vector3(.433, .011, .007), METAL)
	prop.rod(Vector3(-.069, -.017, -.036), Vector3(.081, -.017, -.036), .016, METAL, 12)
	prop.rod(Vector3(.07, -.017, -.036), Vector3(.095, -.017, -.036), .009, BRASS, 9)
	prop.box(Vector3(.096, -.017, -.036), Vector3(.009, .047, .014), INK)
	for side: float in [-1., 1.]:
		var at_side := Vector3(.16 * side, .088, -.011)
		prop.rod(Vector3(.033 * side, -.017, -.032), at_side, .005, METAL)
		prop.ball(at_side, Vector3.ONE * .008, BRASS, 8, 5)
	_bind(target, prop, index, place_at)


# The folding music rest fits the top of the celesta. Its book uses
# the same page anchors as the free-standing desks.
func keyboard_stand(target: Batch, index: int, at: Transform3D) -> void:
	var prop := Solids.new()
	prop.box(Vector3.UP * .008, Vector3(.498, .016, .174), INK)
	for side: float in [-1., 1.]:
		var hinge := Vector3(.189 * side, .174, -.013)
		prop.rod(hinge, Vector3(hinge.x, .013, -.078), .006, BRASS, 10)
		prop.rod(hinge, Vector3(hinge.x, .013, .069), .005, BRASS, 10)
		prop.ball(hinge, Vector3.ONE * .012, BRASS, 10, 5)
	prop.frame = _tipped(Vector2(.184, .32))
	prop.box(Vector3(0, 0, -.007), Vector3(.492, .331, .014), INK)
	prop.box(Vector3(0, -.159, .019), Vector3(.492, .009, .049), WOOD)
	_bind(target, prop, index, at)


func _bind(target: Batch, prop: Solids, index: int, place_at: Transform3D) -> void:
	prop.box(Vector3(0, .005, .003), Vector3(.472, .313, .005), NAVY)
	prop.box(Vector3(0, .005, .0065), Vector3(.461, .303, .002), PAPER)
	desks[index] = place_at * prop.frame
	prop.stamp(target, place_at)


func _score(desk: Transform3D, middle: Vector2, size: Vector2) -> void:
	scores.append([desk.translated_local(Vector3(middle.x, middle.y, .0045)), size])


static func _tipped(desk: Vector2) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -desk.y), Vector3.UP * desk.x)


# One player's place. Everything rests on something, the way it would be left.
func _place(target: Batch, part: String, at: Transform3D, stray: float) -> void:
	match part:
		"snare":
			_put(target, stool, at * _turned(0, Vector3(0, 0, -.18)))
			_put(target, Drums.snare.bind(false), at * _turned(.35, Vector3(0, 0, .16)))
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


# Model each prop once, however often it is seen.
func _put(target: Batch, prop: Callable, at: Transform3D) -> void:
	if not _made.has(prop):
		_made[prop] = prop.call()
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
	for s: float in [-1., 1.]:
		var tube := Solids.bend([Vector3(.222 * s, 0, .222), Vector3(.196 * s, .438, .178),
				Vector3(.196 * s, .438, -.178), Vector3(.182 * s, .895, -.268)], .055)
		var run := Solids.length(tube)
		b.sweep(tube, [INK, Vector2(.0175, 0), Vector2(.0125, .034), METAL, Vector2(.0125, run), Vector2(0, run)], 6)
		b.sweep(PackedVector3Array([Vector3(.226 * s, 0, -.236), Vector3(.196 * s, .438, -.090)]),
				[INK, Vector2(.0175, 0), Vector2(.0125, .034), METAL, Vector2(.0125, .46)], 6)
		b.shade(Vector3(.222 * s, 0, .222), CARPET)
		b.shade(Vector3(.226 * s, 0, -.236), CARPET)
	b.strut(Vector3(-.213, .200, -.170), Vector3(.213, .200, -.170), .0085, METAL)
	# The seat rolls down under the knees and its sides turn up.
	var dished := func(p: Vector2) -> float:
		return .20 * p.x * p.x - .0200 * smoothstep(-.110, -.225, p.y) + .0090 * smoothstep(.120, .216, p.y)
	var flat := Transform3D(Basis(Vector3.RIGHT, -PI * .5), Vector3(0, .4640, 0))
	_board(b, flat, Vector2(.468, .432), SEAT, dished)
	var curved := func(p: Vector2) -> float: return .50 * p.x * p.x
	var back := Transform3D(Basis(Vector3.RIGHT, -.19), Vector3(0, .800, -.2405))
	_board(b, back, Vector2(.455, .240), BACK, curved)
	b.frame = back
	for s: float in [-1., 1.]:
		b.turn(Vector3(.183 * s, .004, .0160), Vector3.BACK,
				[INK, Vector2(.0100, 0), Vector2(.0075, .0050), Vector2(0, .0062)], 6)
	return b


# Plywood is cut flat, then pressed. The mould says how far each point moves
# forward, and its slope turns the normals to match.
static func _board(b: Solids, at: Transform3D, size: Vector2, tint: Color, mould: Callable) -> void:
	# A squared-off oval (its power is 5). These directions keep every side within
	# two millimetres of the curve, so a few points are enough to look round.
	var outline := PackedVector2Array()
	for i in 28:
		var out := Vector2.from_angle(deg_to_rad(90 * (i / 7) + [3, 14, 28, 45, 62, 76, 87][i % 7]))
		var reach := (out * size * .5).abs()
		var whole := pow(pow(reach.x, 5 / 4.) + pow(reach.y, 5 / 4.), 1 / 5.)
		outline.push_back(out.sign() * size * .5 * Vector2(pow(reach.x, 1 / 4.), pow(reach.y, 1 / 4.)) / whole)
	var flat := Solids.new()
	flat.raise(outline, Vector2(-.05, .05), [tint, Vector2(1, -.0125), Vector2(0, -.0125), Vector2.ZERO,
			Vector2(.3, 0), Vector2(1, 0)])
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
	b.turn(Vector3(0, .520, 0), Vector3.UP, [METAL, Vector2(0, 0), Vector2(.120, 0), PLUM, Vector2(.150, .006),
			Vector2(.166, .024), Vector2(.166, .056), Vector2(.146, .078), Vector2(.080, .084), Vector2(0, .082)], 16)
	b.turn(Vector3.ZERO, Vector3.UP, [METAL, Vector2(.0165, .200), Vector2(.0165, .420), INK, Vector2(.028, .421),
			Vector2(.028, .462), METAL, Vector2(.0135, .463), Vector2(.0135, .522)], 9)
	for i in 3:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 3)
		b.pipe(PackedVector3Array([Vector3.UP * .440, out * .245 + Vector3.UP * .014]), .0110, .0110, METAL, 6)
		b.strut(Vector3.UP * .215, out * .140 + Vector3.UP * .195, .0075, METAL, 5)
		b.turn(out * .247, Vector3.UP, [INK, Vector2(.0190, 0), Vector2(.0165, .022), Vector2(0, .024)], 6)
		b.shade(out * .247, CARPET)
	return b


# A folding concert stand. Origin on the floor, desk facing +Z. It leaves the
# frame on the desk, ready for whatever is put there.
static func _desk(y: float, tilt: float, size: Vector2, reach: float, bar: float) -> Solids:
	var b := Solids.new()
	for i in 3:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 3)
		var leg := PackedVector3Array([Vector3.UP * .135, out * reach * .55 + Vector3.UP * .088,
				out * reach + Vector3.UP * .010])
		var run := Solids.length(leg)
		b.sweep(leg, [INK, Vector2(bar * .95, 0), Vector2(bar * .62, run), Vector2(0, run)], 5)
	var joint := y * .60
	b.turn(Vector3.ZERO, Vector3.UP, [INK, Vector2(bar * 1.5, .080), Vector2(bar * 2.2, .092),
			Vector2(bar * 2.2, .160), METAL, Vector2(bar, .176), Vector2(bar, joint),
			INK, Vector2(bar * 1.6, joint + .001), Vector2(bar * 1.6, joint + .060),
			METAL, Vector2(bar * .70, joint + .068), Vector2(bar * .70, y - .010)], 7)
	var screw := Vector3(0, joint + .032, 0)
	b.strut(screw, screw + Vector3.RIGHT * bar * 3, bar * .38, INK, 4)
	b.turn(screw + Vector3.RIGHT * bar * 2.8, Vector3.RIGHT, [INK, Vector2(0, 0), Vector2(bar * 1.15, 0),
			Vector2(bar * 1.15, bar * 1.1), Vector2(0, bar * 1.3)], 6)
	b.frame = Transform3D(Basis(Vector3.RIGHT, -tilt), Vector3.UP * y)
	b.box(Vector3(0, -.010, -.022), Vector3(.070, size.y * .42, .026), INK)
	b.raise(Solids.plate(size, .032), Vector2.ZERO,
			[METAL, Vector2(1, -.009), Vector2(0, -.009), INK, Vector2.ZERO, METAL, Vector2(1, 0)])
	b.box(Vector3(0, .010 - size.y * .5, .030), Vector3(size.x - .034, .010, .062), INK)
	b.box(Vector3(0, .0185 - size.y * .5, .058), Vector3(size.x - .034, .012, .006), INK)
	return b


# Three kinds of desk: an open part, a single sheet, and a folder left closed.
static func stand(kind: int) -> Solids:
	var height: Vector2 = DESKS[kind]
	var b := _desk(height.x, height.y, Vector2(.505, .345), .265, .0125)
	var desk := b.frame
	b.frame = Transform3D.IDENTITY
	for i in 3:
		b.shade(Vector3.BACK.rotated(Vector3.UP, TAU * i / 3) * .258, CARPET)
	b.frame = desk
	if kind == 2:
		b.box(Vector3(-.030, -.002, .0085), Vector3(.262, .322, .010), RED)
		b.box(Vector3(-.158, -.002, .0086), Vector3(.012, .324, .0125), PLUM)
		_label(b, Vector3(-.026, .055, .0142))
	return b


static func podium(concert := false) -> Solids:
	var b := _desk(PODIUM.x, PODIUM.y, Vector2(1.024, .563), .330, .0190)
	b.box(Vector3(0, .010, .0060), Vector3(.007, .490, .0070), BRASS)
	if not concert:
		baton(b, Vector3(.330, -.196, .0170), Vector3(.470, .190, .0130), BACK, RED)
	return b


static func _label(b: Solids, at: Vector3) -> void:
	b.panel(at.x, at.y, at.z, .130, .062, PAPER)
	b.panel(at.x, at.y + .009, at.z + .0006, .092, .007, INK)
	b.panel(at.x, at.y - .009, at.z + .0006, .064, .007, INK)


# A cork bulb that fits the palm, and a tapered stick.
static func baton(b: Solids, from: Vector3, to: Vector3, stick: Color, grip: Color) -> void:
	var run := from.distance_to(to)
	b.turn(from, to - from, [grip, Vector2(0, 0), Vector2(run * .021, run * .010), Vector2(run * .029, run * .046),
			Vector2(run * .021, run * .112), Vector2(run * .013, run * .160), stick, Vector2(run * .0105, run * .162),
			Vector2(run * .0055, run)], 9)


# Clarinet peg: a felt-covered cone on three folding feet, turned so that none
# hangs over the step beside the aisle.
static func peg() -> Solids:
	var b := Solids.new()
	b.turn(Vector3.ZERO, Vector3.UP, [INK, Vector2(.030, .022), Vector2(.034, .030), Vector2(.034, .046),
			Vector2(.026, .052), KEY, Vector2(.0150, .053), Vector2(.0125, .150), Vector2(.0060, .166),
			Vector2(0, .168)], 8)
	for i in 3:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3)
		b.pipe(PackedVector3Array([Vector3.UP * .036, out * .085 + Vector3.UP * .026,
				out * .150 + Vector3.UP * .007]), .0085, .0060, INK, 5)
	return b


# Double bass stand: a cradle under the lower bouts and a post behind the back.
static func crutch() -> Solids:
	var b := Solids.new()
	for s: float in [-1., 1.]:
		var arm := Solids.bend([Vector3(0, .165, -.265), Vector3(.215 * s, .165, -.265),
				Vector3(.250 * s, .165, .040)], .05, .8)
		b.pipe(arm, .0110, .0110, METAL, 5)
		b.rod(Vector3(.215 * s, .165, -.240), Vector3(.270 * s, .012, -.330), .0110, METAL, 5)
		b.rod(Vector3(.247 * s, .165, .015), Vector3(.285 * s, .012, .070), .0110, METAL, 5)
		b.shade(Vector3(.270 * s, 0, -.330), CARPET)
		b.shade(Vector3(.285 * s, 0, .070), CARPET)
		b.sweep(PackedVector3Array([Vector3(.238 * s, .166, -.090), Vector3(.248 * s, .166, .035)]),
				[INK, Vector2(.0110, 0), Vector2(.0200, .004), Vector2(.0200, .120), Vector2(.0110, .124)], 7)
	b.strut(Vector3(0, .160, -.265), Vector3(0, .800, -.330), .0120, METAL)
	b.pipe(Solids.flow([Vector3(-.120, .815, -.268), Vector3(-.060, .800, -.322), Vector3(.060, .800, -.322),
			Vector3(.120, .815, -.268)], 2), .0145, .0145, INK, 6)
	return b


# A violin case lying flat, latched, with its handle to the front and a paper tag.
static func case() -> Solids:
	var b := Solids.new()
	var outline := PackedVector2Array([Vector2(.070, -.392), Vector2(.112, -.380), Vector2(.136, -.345),
			Vector2(.143, -.280), Vector2(.138, -.190), Vector2(.120, -.110), Vector2(.098, -.030),
			Vector2(.084, .060), Vector2(.077, .180), Vector2(.075, .320), Vector2(.064, .368), Vector2(.038, .390)])
	for i in range(outline.size() - 1, -1, -1):
		outline.push_back(outline[i] * Vector2(-1, 1))
	b.frame = _laid(-PI * .5 - .24, Vector3(-.03, 0, .01))
	b.raise(outline, Vector2(-.24, .24), [NAVY, Vector2(1, 0), Vector2(.05, 0), Vector2(0, .050), BRASS,
			Vector2(-.022, .051), Vector2(-.022, .059), NAVY, Vector2(0, .060), Vector2(0, .088), Vector2(.10, .102),
			Vector2(1, .108)])
	b.pipe(Solids.bend([Vector3(.126, -.215, .055), Vector3(.176, -.205, .055), Vector3(.158, -.085, .055),
			Vector3(.100, -.095, .055)], .020, .8), .0085, .0085, INK, 6)
	for latch: Vector3 in [Vector3(.143, -.290, .055), Vector3(.089, .030, .055)]:
		b.box(latch, Vector3(.014, .036, .032), BRASS)
	_label(b, Vector3(-.005, -.221, .1090))
	return b


# A wind-up metronome in a wooden case, its pendulum caught mid swing.
static func metronome() -> Solids:
	var b := Solids.new()
	b.box(Vector3(0, .026, 0), Vector3(.250, .052, .212), DARK)
	b.box(Vector3(0, .408, 0), Vector3(.112, .018, .096), DARK)
	var foot := Vector3(.108, .052, .088)
	var top := Vector3(.046, .400, .038)
	for i in 4:
		var here := Vector3([1, 1, -1, -1][i], 1, [1, -1, -1, 1][i])
		var next := Vector3([1, -1, -1, 1][i], 1, [-1, -1, 1, 1][i])
		b.face(foot * here, foot * next, top * next, WOOD, top * here)
	# The dial lies on the sloping front, a finger's width inside its edges.
	var slope := Vector3(0, top.y - foot.y, top.z - foot.z).normalized()
	b.frame = Transform3D(Basis(Vector3.RIGHT, slope, Vector3.RIGHT.cross(slope)), Vector3(0, foot.y, foot.z))
	b.face(Vector3(-.082, .020, .0015), Vector3(.082, .020, .0015), Vector3(.034, .330, .0015),
			INK, Vector3(-.034, .330, .0015))
	for i in 8:
		b.panel(0, .080 + i * .032, .0025, .052 - i * .003, .006, PAPER)
	b.strut(Vector3(.004, .030, .010), Vector3(-.052, .380, .010), .0034, BRASS, 5)
	b.frame *= Transform3D(Basis(Vector3.BACK, .152), Vector3(-.030, .235, .011))
	b.box(Vector3.ZERO, Vector3(.036, .030, .013), BRASS)
	return b
