extends RefCounted
## The string instruments: a violin with its bow, and a double bass. Both share a
## body, neck, scroll and strings, each to its own outline.
const Solids := preload("res://town/exteriors/solids.gd")
const INK := Color("292138")
const PAPER := Color("fff2cd")
const OAK := Color("be7742")
const SEAT := Color("aa6b37")
const BASE := Color("963f37")
const MAPLE := Color("ffda80")
const PINE := Color("50b2a2")
const RIB := Color("378c80")
const BRASS := Color("f4bc54")
const METAL := Color("63677b")

# Right half of each front, from the bottom button to the neck, for a body one
# unit long. The repeated points are the four sharp corners of the waist. A bass
# slopes at the shoulder where a violin is round.
const VIOLIN := [Vector2(.055, .001), Vector2(.140, .014), Vector2(.220, .052), Vector2(.272, .112),
		Vector2(.291, .185), Vector2(.284, .255), Vector2(.262, .308), Vector2(.272, .336), Vector2(.272, .336),
		Vector2(.222, .358), Vector2(.180, .410), Vector2(.160, .478), Vector2(.164, .548), Vector2(.190, .606),
		Vector2(.234, .638), Vector2(.234, .638), Vector2(.222, .668), Vector2(.234, .728), Vector2(.234, .800),
		Vector2(.206, .878), Vector2(.146, .944), Vector2(.066, .984)]
const DOUBLE_BASS := [Vector2(.060, .001), Vector2(.150, .010), Vector2(.236, .042), Vector2(.292, .100),
		Vector2(.312, .176), Vector2(.304, .248), Vector2(.276, .306), Vector2(.286, .334), Vector2(.286, .334),
		Vector2(.232, .358), Vector2(.190, .412), Vector2(.172, .478), Vector2(.178, .540), Vector2(.206, .592),
		Vector2(.250, .618), Vector2(.250, .618), Vector2(.236, .650), Vector2(.242, .704), Vector2(.226, .768),
		Vector2(.186, .834), Vector2(.126, .896), Vector2(.074, .946), Vector2(.050, .984)]


# Fill in between the points above wherever a straight side would show.
static func _curve(half: Array, size: float) -> Array[Vector2]:
	var line: Array[Vector2] = [half[0]]
	for i in range(1, half.size()):
		var a: Vector2 = half[i - 1]
		var c: Vector2 = half[i]
		if a != c:
			var before: Vector2 = half[i - 2] if i > 1 and half[i - 2] != a else a * 2 - c
			var after: Vector2 = half[i + 1] if i + 1 < half.size() and half[i + 1] != c else c * 2 - a
			var mid := a.cubic_interpolate(c, before, after, .5)
			if mid.distance_to((a + c) * .5) * size > .0014:
				line.push_back(mid)
		line.push_back(c)
	return line


# How proud of the ribs the front stands at a point. It mirrors the layers in _body.
static func _arch(half: Array, p: Vector2, rise: float) -> float:
	var edge := .01
	for i in range(1, half.size()):
		if half[i].y >= p.y:
			edge = lerpf(half[i - 1].x, half[i].x, inverse_lerp(half[i - 1].y, maxf(half[i].y, half[i - 1].y + .0001),
					p.y))
			break
	return rise * sin(PI * .5 * clampf(1 - absf(p.x) / edge, 0, 1))


# The body lies in the XY plane with its front to +Z and its button at the origin.
static func _body(b: Solids, half: Array, size: float, depth: float, front: Color, ribs: Color) -> void:
	var right := _curve(half, size)
	var outline := PackedVector2Array()
	for p in right:
		outline.push_back(p * size)
	for i in range(right.size() - 1, -1, -1):
		outline.push_back(right[i] * Vector2(-size, size))
	var lip := size * .016
	var rise := size * .034
	b.raise(outline, Vector2(.20, .80) * size, [front, Vector2(1, -depth - rise * .7), Vector2(0, -depth),
			Vector2(0, -depth + lip), ribs, Vector2(.055, -depth + lip), Vector2(.055, -lip), front, Vector2(0, -lip),
			Vector2(0, 0), Vector2(.10, rise * .16), Vector2(.42, rise * .61), Vector2(1, rise)])


# A closed bar through a list of (y, half width, back, front) sections.
static func _bar(b: Solids, sections: Array, tint: Color, round_back := false) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for i in sections.size():
		var s: Vector4 = sections[i]
		var ring := PackedVector3Array()
		var mid := (s.z + s.w) * .5
		var shape := [Vector2(1, s.w - (s.w - s.z) * .3), Vector2(.55, s.w), Vector2(-.55, s.w),
				Vector2(-1, s.w - (s.w - s.z) * .3),
				Vector2(-1 if not round_back else -.8, s.z if not round_back else lerpf(s.z, s.w, .3)),
				Vector2(-.35, s.z), Vector2(.35, s.z),
				Vector2(1 if not round_back else .8, s.z if not round_back else lerpf(s.z, s.w, .3))]
		# Points run counterclockwise seen from above, the way the bar climbs.
		shape.reverse()
		var closing := PackedVector3Array()
		for p: Vector2 in shape:
			ring.push_back(Vector3(p.x * s.y, s.x, p.y))
			closing.push_back(Vector3(0, s.x, mid))
		if i == 0:
			rings.push_back(closing)
		rings.push_back(ring)
		if i == sections.size() - 1:
			rings.push_back(closing)
	tints.resize(rings.size())
	tints.fill(tint)
	b.skin(rings, tints)


# The back of the peg box runs up and over into the scroll, which winds inwards
# while it thins and ends in an eye on each side.
static func _scroll(b: Solids, neck: Vector3, r: float, width: float, tint: Color) -> void:
	var at := neck + Vector3(0, .46, .84) * r
	var path := PackedVector3Array([neck - Vector3(0, .5, -.12) * r])
	var profile := [tint, Vector2(r * .46, 0)]
	var run := 0.0
	for i in 14:
		var a := -2.07 + i * .58
		var reach := r * (.96 - .68 * i / 13.)
		path.push_back(at + Vector3(0, cos(a) * reach, sin(a) * reach))
		run += path[i].distance_to(path[i + 1])
		profile.push_back(Vector2(r * lerpf(.46, .20, i / 13.), run))
	b.sweep(path, profile, 7, Vector2(width / (r * .46), 1), Vector3.RIGHT)
	b.turn(at - Vector3.RIGHT * width * 1.4, Vector3.RIGHT, [tint, Vector2(0, -.03 * r), Vector2(r * .26, 0),
			Vector2(r * .26, width * 2.8), Vector2(0, width * 2.8 + .03 * r)], 8)


static func _f_holes(b: Solids, half: Array, size: float, tint: Color) -> void:
	var line: Array[Vector2] = [Vector2(.100, .505), Vector2(.078, .492), Vector2(.072, .466), Vector2(.092, .420),
			Vector2(.114, .376), Vector2(.112, .346), Vector2(.090, .334)]
	var wide: Array[float] = [.006, .008, .010, .014, .010, .008, .006]
	for s: float in [-1., 1.]:
		var left := PackedVector3Array()
		var right := PackedVector3Array()
		for i in line.size():
			var before := line[maxi(i - 1, 0)]
			var after := line[mini(i + 1, line.size() - 1)]
			var away := (after - before).normalized().orthogonal() * wide[i]
			for e: float in [-1., 1.]:
				var p: Vector2 = (line[i] + away * e) * Vector2(s, 1)
				var z := _arch(half, p, size * .034) + size * .004
				(left if e < 0 else right).push_back(Vector3(p.x * size, p.y * size, z))
		for i in range(1, line.size()):
			if s > 0:
				b.face(left[i - 1], right[i - 1], right[i], tint, left[i])
			else:
				b.face(right[i - 1], left[i - 1], left[i], tint, right[i])
		for e: Vector2 in [line[0], line[-1]]:
			var p := e * Vector2(s, 1)
			b.turn(Vector3(p.x * size, p.y * size, _arch(half, p, size * .034)), Vector3.BACK,
					[tint, Vector2(size * .017, 0), Vector2(size * .017, size * .005), Vector2(0, size * .005)], 8)


# A flat oval knob, as on a peg.
static func _button(b: Solids, at: Vector3, normal: Vector3, size: Vector2, thick: float, tint: Color) -> void:
	b.sweep(PackedVector3Array([at, at + normal]), [tint, Vector2(0, -thick), Vector2(.78, -thick), Vector2(1, 0),
			Vector2(.78, thick), Vector2(0, thick)], 9, size, Vector3.RIGHT)


# A bridge cut from a flat board: two feet, a waist and a curved top.
static func _bridge(b: Solids, y: float, base: float, half: float, tall: float, thick: float) -> void:
	var outline := PackedVector2Array([Vector2(1, 0), Vector2(1, .16), Vector2(.66, .42), Vector2(.72, .78),
			Vector2(.36, .95), Vector2(0, 1), Vector2(-.36, .95), Vector2(-.72, .78), Vector2(-.66, .42),
			Vector2(-1, .16), Vector2(-1, 0), Vector2(-.5, 0), Vector2(-.34, .24), Vector2(.34, .24), Vector2(.5, 0)])
	for i in outline.size():
		outline[i] *= Vector2(half, tall)
	var home := b.frame
	b.frame = home * Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3(0, y, base))
	b.raise(outline, Vector2(tall * .5, tall * .6), [MAPLE, Vector2(1, -thick), Vector2(0, -thick), Vector2(0, thick),
			Vector2(1, thick)])
	b.frame = home


# ---------- Violin ----------
# Along +Y, front to +Z. Origin at the button under the chin rest.
static func violin(strung := true, cello := false) -> Solids:
	var b := Solids.new()
	var size := .358
	var rise := size * .034
	_body(b, VIOLIN, size, .055 if cello else .034, OAK, SEAT)
	_f_holes(b, VIOLIN, size, INK)
	var bridge := size * .418
	var crown := rise + .036
	_bridge(b, bridge, rise * .72, .021, .038, .0025)
	# Neck, then the board above it running out over the body.
	_bar(b, [Vector4(size * .955, .0160, -.0365, .008), Vector4(size * 1.004, .0150, -.0350, .012),
			Vector4(size + .016, .0122, -.010, .015), Vector4(.484, .0112, .001, .018),
			Vector4(.498, .0108, -.002, .018)], OAK, true)
	_bar(b, [Vector4(.206, .0205, .021, .029), Vector4(.490, .0122, .017, .0235)], INK)
	b.box(Vector3(0, .4925, .0200), Vector3(.0240, .0050, .0085), MAPLE)
	# Peg box and scroll lean back.
	_bar(b, [Vector4(.494, .0110, -.003, .016), Vector4(.530, .0098, -.010, .006),
			Vector4(.566, .0082, -.018, -.002)], OAK)
	_scroll(b, Vector3(0, .566, -.0100), .0162, .0078, OAK)
	for i in 4:
		var side := -1 if i % 2 else 1
		var y := .508 + i * .0135
		var z := .004 - i * .0050
		b.turn(Vector3(-.012 * side, y, z), Vector3.RIGHT * side, [INK, Vector2(.0030, 0), Vector2(.0044, .026),
				Vector2(.0030, .030)], 6)
		_button(b, Vector3(.026 * side, y, z), Vector3.BACK, Vector2(.0098, .0082), .0034, INK)
	# Tailpiece, saddle and chin rest.
	_bar(b, [Vector4(.012, .0085, .012, .017), Vector4(.098, .0195, .022, .029),
			Vector4(.104, .0170, .023, .028)], INK)
	b.strut(Vector3(0, .014, .013), Vector3(0, -.006, -.010), .0035, INK, 5)
	b.ball(Vector3(0, -.004, -.014), Vector3(.006, .006, .006), INK, 7, 4)
	if cello:
		return b  # The concert cello has a spike instead of a chin rest.
	b.sweep(PackedVector3Array([Vector3(-.054, .034, 0), Vector3(-.054, .034, 1)]), [INK, Vector2(.70, .008),
			Vector2(1, .014), Vector2(.94, .0195), Vector2(.60, .0165), Vector2(0, .0145)], 16, Vector2(.036, .026),
			Vector3.RIGHT)
	b.strut(Vector3(-.036, .012, .013), Vector3(-.036, .005, -.030), .0040, METAL, 5)
	for i in (4 if strung else 0):
		var x := (i - 1.5) / 1.5
		b.strut(Vector3(x * .0125, .100, .0285), Vector3(x * .0145, bridge, crown - absf(x) * .003), .0011, PAPER, 3)
		b.strut(Vector3(x * .0145, bridge, crown - absf(x) * .003), Vector3(x * .0075, .4935, .0245), .0011, PAPER, 3)
	return b


# Along +Y with the hair to -Z.
static func bow() -> Solids:
	var b := Solids.new()
	b.pipe(Solids.flow([Vector3(0, 0, 0), Vector3(0, .20, -.0035), Vector3(0, .46, -.0050),
			Vector3(0, .69, .0005)], 2), .0048, .0036, BASE, 7)
	b.turn(Vector3(0, -.018, 0), Vector3.UP, [PAPER, Vector2(0, 0), Vector2(.0050, .001), Vector2(.0050, .017),
			INK, Vector2(.0056, .018), Vector2(.0056, .074), Vector2(.0046, .075)], 8)
	_bar(b, [Vector4(.010, .0060, -.024, -.002), Vector4(.056, .0060, -.021, -.002)], INK)
	_bar(b, [Vector4(.676, .0044, -.006, .003), Vector4(.692, .0048, -.021, .004),
			Vector4(.700, .0036, -.021, .001)], BASE)
	b.box(Vector3(0, .3700, -.0195), Vector3(.0085, .650, .0016), PAPER)
	return b


# ---------- Double bass ----------
# Upright on its spike, front to +Z. Origin on the floor under the button.
const SPIKE := .115


static func double_bass(strung := true) -> Solids:
	var b := Solids.new()
	var size := 1.04
	var rise := size * .034
	var depth := .185
	b.frame = Transform3D(Basis.IDENTITY, Vector3.UP * SPIKE)
	_body(b, DOUBLE_BASS, size, depth, PINE, RIB)
	_f_holes(b, DOUBLE_BASS, size, INK)
	var bridge := size * .418
	var crown := rise + .138
	_bridge(b, bridge, rise * .70, .074, .142, .0095)
	_bar(b, [Vector4(size * .900, .0560, -depth - .004, .010), Vector4(size * .990, .0520, -depth + .002, .046),
			Vector4(size + .034, .0360, -.070, .060), Vector4(size + .110, .0290, .008, .064),
			Vector4(1.470, .0250, .010, .050), Vector4(1.520, .0250, -.002, .050)], OAK, true)
	_bar(b, [Vector4(.640, .0480, .092, .118), Vector4(1.505, .0270, .046, .066)], INK)
	b.box(Vector3(0, 1.512, .054), Vector3(.054, .015, .030), MAPLE)
	_bar(b, [Vector4(1.510, .0270, -.004, .046), Vector4(1.590, .0260, -.026, .026),
			Vector4(1.690, .0220, -.056, -.006)], OAK)
	_scroll(b, Vector3(0, 1.690, -.0310), .0510, .0215, OAK)
	# Geared tuners: a brass plate each side, a worm and a flat wing.
	for side: int in [-1, 1]:
		b.frame = Transform3D(Basis(Vector3.RIGHT, -.27), Vector3(.0265 * side, SPIKE + 1.608, -.016))
		b.box(Vector3.ZERO, Vector3(.0060, .150, .036), BRASS)
		for e: float in [-1., 1.]:
			var post := Vector3(.004 * side, .038 * e, 0)
			# Carry the winding barrel through the cheek of the pegbox.
			b.rod(post - Vector3.RIGHT * .031 * side, post + Vector3.RIGHT * .052 * side,
					.0065, BRASS, 10)
			b.turn(post, Vector3.RIGHT * side, [BRASS, Vector2(.014, -.003),
					Vector2(.015, -.002), Vector2(.0165, .001)], 14)
			for j in 3:
				b.hoop(post - Vector3.RIGHT * (.011 + j * .004) * side,
						Vector3.RIGHT, .0067, .00135, PAPER, 12, 5)
			_button(b, post + Vector3(.066 * side, 0, 0), Vector3.BACK, Vector2(.025, .019), .0065, BRASS)
			b.turn(post, Vector3.RIGHT * side, [BRASS, Vector2(.0165, 0), Vector2(.0165, .009), Vector2(0, .009)], 9)
	b.frame = Transform3D(Basis.IDENTITY, Vector3.UP * SPIKE)
	_bar(b, [Vector4(.030, .0230, .034, .050), Vector4(.275, .0510, .080, .102),
			Vector4(.292, .0450, .082, .100)], INK)
	b.strut(Vector3(0, .040, .042), Vector3(0, -.004, -.020), .0080, INK)
	for i in (4 if strung else 0):
		var x := (i - 1.5) / 1.5
		var over := Vector3(x * .049, bridge, crown - absf(x) * .012)
		b.strut(Vector3(x * .034, .284, .100), over, .0034, PAPER, 4)
		b.strut(over, Vector3(x * .0185, 1.512, .0705), .0034, PAPER, 4)
	# Spike, collar and rubber tip.
	b.turn(Vector3(0, .014, -depth * .5), Vector3.DOWN, [INK, Vector2(.026, 0), Vector2(.022, .034),
			METAL, Vector2(.0072, .035), Vector2(.0072, SPIKE - .006), INK, Vector2(.0125, SPIKE - .005),
			Vector2(.0110, SPIKE + .014), Vector2(0, SPIKE + .014)], 9)
	b.frame = Transform3D.IDENTITY
	return b
