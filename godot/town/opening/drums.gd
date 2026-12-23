extends RefCounted
## Percussion for the school band: a snare on its stand with a pair of sticks, a
## concert bass drum on its cradle, hand cymbals and a triangle.
const Solids := preload("res://town/exteriors/solids.gd")
const INK := Color("292138")
const PAPER := Color("fff2cd")
const RED := Color("bd253d")
const NAVY := Color("233779")
const METAL := Color("63677b")
const SILVER := Color("b1b3bd")
const MAPLE := Color("ce944c")
const BRASS := Color("f4bc54")
const BRONZE := Color("e6a141")
const SHINE := Color("ffe486")
# The navy is a ring painted on the skin of the bass drum.
const MADE := {RED: "plastic", PAPER: "paper", NAVY: "paper", MAPLE: "maple", BRASS: "brass",
		METAL: "chrome", SILVER: "chrome", INK: "rubber"}
const MADE_CYMBAL := {BRONZE: "brass", BRASS: "brass", SHINE: "brass", RED: "leather", INK: "leather"}
# A felt head on a wooden stick.
const MADE_BEATER := {MAPLE: "maple", PAPER: "velvet"}
# The loop it hangs from is a thin cord and stays plain.
const MADE_TRIANGLE := {SILVER: "chrome"}


# ---------- Hardware that the stands and the strings share ----------
# A strip of metal or leather bent along a path. `size`: how wide it is along `across`, and how thick.
static func strap(b: Solids, path: PackedVector3Array, across: Vector3, size: Vector2, tint: Color) -> void:
	var cut := size.y * .28
	var whole := Solids.plate(size, cut, 1)
	var less := Solids.plate(size - Vector2.ONE * cut * 2, cut * .5, 1)
	var frames := Solids._frames(path, across)
	var last := path.size() - 1
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var add := func(at: Vector3, pose: Basis, outline: PackedVector2Array, much: float) -> void:
		var ring := PackedVector3Array()
		for p in outline:
			ring.push_back(at + (pose.x * p.x + pose.y * p.y) * much)
		rings.push_back(ring)
		tints.push_back(tint)
	for much: float in [0., 1.]:
		add.call(path[0], frames[0], less, much)
	add.call(path[0] + frames[0].z * cut, frames[0], whole, 1.)
	for i in range(1, last):
		add.call(path[i], frames[i], whole, 1.)
	add.call(path[last] - frames[last].z * cut, frames[last], whole, 1.)
	for much: float in [1., 0.]:
		add.call(path[last], frames[last], less, much)
	b.skin(rings, tints, path[last] - path[0])


# A rubber shoe under a leg.
static func boot(b: Solids, at: Vector3, r: float, tint := INK) -> void:
	b.turn(at, Vector3.UP, [tint, Vector2(r * .94, 0), Vector2(r, r * .30), Vector2(r * .72, r * 1.35),
			Vector2(0, r * 1.60)], 7)


# A clamp screw with five lobes to turn it by.
static func knob(b: Solids, at: Vector3, axis: Vector3, r: float, tint: Color) -> void:
	var out := axis.normalized()
	var side := out.cross(Vector3.UP if absf(out.y) < .9 else Vector3.RIGHT).normalized()
	var over := out.cross(side)
	b.strut(at, at + out * r * 1.3, r * .36, tint, 4)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for stop: Vector2 in [Vector2(.95, 1.15), Vector2(1, 1.85), Vector2(0, 2.12)]:
		var ring := PackedVector3Array()
		for i in 10:
			var a := TAU * i / 10
			ring.push_back(at + out * stop.y * r + (side * cos(a) + over * sin(a)) * r * stop.x * (1.11 if i % 2 else .89))
		rings.push_back(ring)
		tints.push_back(tint)
	b.skin(rings, tints, out)


# ---------- Snare ----------
static func snare() -> Solids:
	var b := Solids.new()
	b.made = MADE
	var base := .585
	# The lower skin, a flanged steel hoop, the shell with its brass band, and the same again on top.
	b.turn(Vector3(0, base, 0), Vector3.UP, [PAPER, Vector2(0, .0062), Vector2(.1735, .0040),
			SILVER, Vector2(.1920, -.0010), Vector2(.1846, .0055), Vector2(.1846, .0170),
			RED, Vector2(.1760, .0195), Vector2(.1760, .0615), BRASS, Vector2(.1786, .0635), Vector2(.1786, .0785),
			RED, Vector2(.1760, .0805), Vector2(.1760, .1225), SILVER, Vector2(.1846, .1245), Vector2(.1846, .1365),
			Vector2(.1925, .1425), Vector2(.1752, .1395), PAPER, Vector2(.1700, .1384),
			Vector2(0, .1380)], 26)
	for i in 8:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + .5) / 8)
		var at := out * .1880 + Vector3.UP * base
		b.strut(at + Vector3.UP * .001, at + Vector3.UP * .143, .0032, SILVER, 4)
		b.turn(at + Vector3.UP * .040, Vector3.UP, [SILVER, Vector2(0, 0), Vector2(.0084, .0040), Vector2(.0084, .0580),
				Vector2(0, .0620)], 6)
		b.strut(at + Vector3.UP * .071, at + Vector3.UP * .071 - out * .0125, .0050, SILVER, 5)
		b.turn(at + Vector3.UP * .1432, Vector3.UP, [SILVER, Vector2(.0066, 0), Vector2(.0042, .0060), Vector2(0, .0100)], 5)
	_strainer(b, base)
	# Basket arms rise from the post and hook over the lower hoop.
	for i in 3:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 3)
		b.pipe(Solids.bend([Vector3.UP * .470, out * .120 + Vector3.UP * .545, out * .199 + Vector3.UP * .560,
				out * .199 + Vector3.UP * (base + .034)], .020, .8), .0072, .0072, METAL, 5)
		b.turn(out * .199 + Vector3.UP * (base + .016), Vector3.UP, [INK, Vector2(.0080, -.028),
				Vector2(.0108, -.022), Vector2(.0108, .026), Vector2(0, .0310)], 7)
		var foot := out.rotated(Vector3.UP, PI / 3)
		b.strut(Vector3.UP * .335, foot * .245 + Vector3.UP * .016, .0085, METAL)
		b.strut(Vector3.UP * .150, foot * .150 + Vector3.UP * .145, .0062, METAL, 5)
		boot(b, foot * .247, .0172)
	b.turn(Vector3.ZERO, Vector3.UP, [METAL, Vector2(0, .110), Vector2(.0130, .113), Vector2(.0130, .315),
			INK, Vector2(.0220, .3175), Vector2(.0220, .3545), METAL, Vector2(.0105, .357), Vector2(.0105, .455),
			INK, Vector2(.0220, .4575), Vector2(.0220, .4870), Vector2(0, .4920)], 8)
	knob(b, Vector3(.019, .336, 0), Vector3.RIGHT, .0115, INK)
	knob(b, Vector3(-.019, .472, 0), Vector3.LEFT, .0100, INK)
	_stick(b, Vector3(-.120, base + .1530, .098), Vector3(.150, base + .1445, -.120))
	_stick(b, Vector3(.030, base + .1530, .150), Vector3(-.010, base + .1575, -.215))
	return b


# The wires under the lower skin, and the lever that lets them go.
static func _strainer(b: Solids, base: float) -> void:
	b.edge = .0045
	b.box(Vector3(.1880, base + .070, 0), Vector3(.022, .060, .036), SILVER)
	b.edge = 0.0
	for s: float in [-1., 1.]:
		b.box(Vector3(.146 * s, base + .0018, 0), Vector3(.016, .0030, .044), SILVER)
	for i in 6:
		var z := (i - 2.5) * .0072
		b.strut(Vector3(-.142, base + .0018, z), Vector3(.142, base + .0018, z), .0016, SILVER, 3)
	b.turn(Vector3(.1880, base + .099, 0), Vector3.UP, [SILVER, Vector2(.0075, 0), Vector2(.0075, .012), Vector2(0, .013)], 7)
	var lever := Solids.flow([Vector3(.196, base + .084, 0), Vector3(.214, base + .072, 0), Vector3(.217, base + .052, 0),
			Vector3(.226, base + .034, 0)], 2)
	var run := Solids.length(lever)
	b.sweep(lever, [SILVER, Vector2(.0060, 0), Vector2(.0050, run * .40), INK, Vector2(.0066, run * .42),
			Vector2(.0060, run), Vector2(0, run + .0025)], 6, Vector2(1, .75), Vector3.BACK)


# Butt, taper, shoulder and an olive tip.
static func _stick(b: Solids, butt: Vector3, towards: Vector3) -> void:
	b.turn(butt, towards - butt, [MAPLE, Vector2(0, 0), Vector2(.0070, .0030), Vector2(.0078, .0120), Vector2(.0078, .285),
			Vector2(.0036, .3745), Vector2(.0061, .3840), Vector2(.0040, .3960), Vector2(0, .3985)], 6)


# ---------- Bass drum ----------
# The shell lies along Z on a folding cradle, struck head to +Z and tipped up a little.
static func bass_drum() -> Solids:
	var b := Solids.new()
	b.made = MADE
	var r := .355
	var half := .1675
	var pose := Transform3D(Basis(Vector3.RIGHT, -.16), Vector3(0, .610, 0))
	b.frame = pose
	# From the brass band in the middle of the shell to the ring painted on the struck head. The other head
	# looks at the wall and is plain.
	var shell := [BRASS, Vector2(r + .004, 0), Vector2(r + .004, .030), RED, Vector2(r, .033), Vector2(r, half - .022),
			MAPLE, Vector2(r + .018, half - .019), Vector2(r + .018, half + .021), Vector2(r - .008, half + .023)]
	b.turn(Vector3.ZERO, Vector3.BACK, shell + [PAPER, Vector2(r - .0095, half + .0118), Vector2(r - .128, half + .0130),
			NAVY, Vector2(r - .150, half + .0128), PAPER, Vector2(0, half + .012)], 30)
	b.turn(Vector3.ZERO, Vector3.FORWARD, shell + [PAPER, Vector2(r - .0095, half + .0118), Vector2(0, half + .012)], 30)
	for i in 8:
		var out := Vector3.UP.rotated(Vector3.BACK, TAU * (i + .5) / 8)
		var along := out.cross(Vector3.BACK)
		var at := out * (r + .028)
		b.strut(at - Vector3.BACK * (half + .010), at + Vector3.BACK * (half + .040), .0042, SILVER, 5)
		# The nut box in the middle stands on a post.
		b.turn(at - Vector3.BACK * .032, Vector3.BACK, [SILVER, Vector2(0, 0), Vector2(.0112, .0045), Vector2(.0112, .0595),
				Vector2(0, .0640)], 6)
		b.strut(at, at - out * .028, .0070, SILVER, 5)
		# A claw hooks over each hoop. Those at the back look at the wall and are plainer.
		for e: float in [-1., 1.]:
			var claw := Solids.bend([out * (r + .002) + Vector3.BACK * e * (half + .0265),
					out * (r + .0225) + Vector3.BACK * e * (half + .0265), out * (r + .0245) + Vector3.BACK * e * (half - .014)],
					.010, .8 if e > 0 else 1.6)
			b.sweep(claw, [SILVER, Vector2(.0125, 0), Vector2(.0125, Solids.length(claw))], 5 if e > 0 else 4,
					Vector2(1, .34), along)
		var key := at + Vector3.BACK * (half + .042)
		b.turn(key - along * .026, along, [SILVER, Vector2(0, -.001), Vector2(.0066, .0040), Vector2(.0048, .0260),
				Vector2(.0066, .0480), Vector2(0, .0530)], 5)
	b.frame = Transform3D.IDENTITY
	# Cradle: a tube frame each side, crossed underneath, with rubber rests.
	for x: float in [-1., 1.]:
		var tube := Solids.bend([Vector3(x * .245, .016, .255), Vector3(x * .245, .400, .120),
				Vector3(x * .245, .400, -.120), Vector3(x * .245, .016, -.255)], .055, .5)
		b.sweep(tube, [METAL, Vector2(.0125, 0), Vector2(.0125, Solids.length(tube))], 6)
		b.sweep(PackedVector3Array([Vector3(x * .245, .400, -.095), Vector3(x * .245, .400, .095)]),
				[INK, Vector2(.0125, 0), Vector2(.0215, .004), Vector2(.0215, .186), Vector2(.0125, .190)], 8)
		for z: float in [-1., 1.]:
			boot(b, Vector3(x * .245, 0, z * .257), .0205)
	for z: float in [-1., 1.]:
		b.strut(Vector3(-.245, .150, z * .208), Vector3(.245, .150, z * .208), .0100, METAL)
	return b


# ---------- Cymbals, beater, triangle ----------
# One of a pair of hand cymbals, dome up, with the leather strap it is held by.
static func cymbal() -> Solids:
	var b := Solids.new()
	b.made = MADE_CYMBAL
	# Thin bronze with a bright edge. The dark lines are grooves that the lathe left.
	b.turn(Vector3.ZERO, Vector3.UP, [BRONZE, Vector2(0, .0385), Vector2(.0460, .0208), Vector2(.0560, .0146),
			Vector2(.1990, -.0012), SHINE, Vector2(.2020, .0002), BRASS, Vector2(.1985, .0018), Vector2(.1300, .0102),
			BRONZE, Vector2(.1270, .0104),
			BRASS, Vector2(.0570, .0165), SHINE, Vector2(.0470, .0226), Vector2(.0260, .0360), Vector2(0, .0400)], 28)
	b.turn(Vector3.UP * .036, Vector3.UP, [RED, Vector2(.0312, .0010), Vector2(.0290, .0070), Vector2(0, .0095)], 12)
	# A flat strap comes up through the dome, turns over and goes down again.
	var flat := Vector3(.25, .45, 1).normalized()
	var side := Vector3.UP.cross(flat).normalized()
	var up := flat.cross(side)
	var foot := Vector3(.002, .0430, .001)
	var strap := Solids.flow([foot - side * .003, foot - side * .017 + up * .016, foot - side * .024 + up * .036,
			foot - side * .013 + up * .053, foot + side * .003 + up * .057, foot + side * .018 + up * .047,
			foot + side * .022 + up * .028, foot + side * .014 + up * .012, foot + side * .003], 2)
	b.sweep(strap, [INK, Vector2(.0078, 0), Vector2(.0078, Solids.length(strap))], 4, Vector2(1, .30), flat)
	return b


static func beater() -> Solids:
	var b := Solids.new()
	b.made = MADE_BEATER
	b.turn(Vector3.ZERO, Vector3.UP, [MAPLE, Vector2(0, 0), Vector2(.0112, .0030), Vector2(.0130, .0180), Vector2(.0100, .110),
			Vector2(.0085, .300), INK, Vector2(.0142, .3020), Vector2(.0142, .3090), PAPER, Vector2(.0265, .3170),
			Vector2(.0345, .3380), Vector2(.0345, .3580), Vector2(.0265, .3795), Vector2(0, .3870)], 12)
	return b


# A bent steel bar that stops short of closing, its loop, and a straight beater.
static func triangle() -> Solids:
	var b := Solids.new()
	b.made = MADE_TRIANGLE
	_steel(b, Solids.bend([Vector3(-.072, .0050, .056), Vector3(.098, .0050, .056), Vector3(0, .0050, -.114),
			Vector3(-.083, .0050, .030)], .016, .4), .0050)
	b.hoop(Vector3(.006, .0070, -.107), Vector3(.25, 1, 0), .0190, .0018, INK, 12, 3)
	_steel(b, PackedVector3Array([Vector3(-.120, .0040, .092), Vector3(.050, .0135, .034)]), .0035)
	return b


# A round bar with its ends dressed.
static func _steel(b: Solids, path: PackedVector3Array, r: float) -> void:
	var run := Solids.length(path)
	b.sweep(path, [SILVER, Vector2(0, 0), Vector2(r, r * .20), Vector2(r, run - r * .20), Vector2(0, run)], 6)
