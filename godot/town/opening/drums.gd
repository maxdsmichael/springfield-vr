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
const CARPET := Color("9a4773")


static func snare(resting := true) -> Solids:
	var b := Solids.new()
	var base := .585
	# Head, counter hoop, shell and the same again underneath.
	b.turn(Vector3(0, base, 0), Vector3.UP, [PAPER, Vector2(0, .006), Vector2(.171, .006), SILVER, Vector2(.173, 0),
			Vector2(.187, 0), Vector2(.187, .019), RED, Vector2(.176, .020), Vector2(.176, .062),
			BRASS, Vector2(.179, .063), Vector2(.179, .079), RED, Vector2(.176, .080), Vector2(.176, .122),
			SILVER, Vector2(.187, .123), Vector2(.187, .143), Vector2(.173, .143), PAPER, Vector2(.170, .136),
			Vector2(0, .138)], 23)
	for i in 8:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + .5) / 8)
		var at := out * .184 + Vector3.UP * base
		b.strut(at + Vector3.UP * .010, at + Vector3.UP * .134, .0036, SILVER, 4)
		b.turn(at + Vector3.UP * .040 - out * .004, Vector3.UP, [SILVER, Vector2(0, 0), Vector2(.0095, .004),
				Vector2(.0095, .058), Vector2(0, .062)], 6)
		b.ball(at + Vector3.UP * .147, Vector3(.0058, .0050, .0058), SILVER, 6, 3)
	# The throw-off that tightens the wires, and the wires themselves.
	b.box(Vector3(.190, base + .070, 0), Vector3(.024, .062, .036), SILVER)
	if resting:  # The shop display has a fixed lever. The school strainer moves.
		b.rod(Vector3(.203, base + .086, 0), Vector3(.226, base + .034, 0), .0052, INK)
		b.box(Vector3(0, base - .0005, 0), Vector3(.300, .004, .040), SILVER)
	# Basket arms rise from the post and hook over the lower hoop.
	for i in 3:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 3)
		b.pipe(Solids.bend([Vector3.UP * .470, out * .120 + Vector3.UP * .545, out * .199 + Vector3.UP * .560,
				out * .199 + Vector3.UP * (base + .034)], .020, .8), .0072, .0072, METAL, 6)
		b.turn(out * .199 + Vector3.UP * (base + .016), Vector3.UP, [INK, Vector2(0, -.026), Vector2(.0105, -.022),
				Vector2(.0105, .026), Vector2(0, .030)], 7)
		var foot := out.rotated(Vector3.UP, PI / 3)
		b.pipe(PackedVector3Array([Vector3.UP * .335, foot * .245 + Vector3.UP * .016]), .0085, .0085, METAL, 6)
		b.strut(Vector3.UP * .150, foot * .150 + Vector3.UP * .145, .0062, METAL, 5)
		b.turn(foot * .247, Vector3.UP, [INK, Vector2(.0165, 0), Vector2(.0140, .022), Vector2(0, .024)], 6)
		b.shade(foot * .247, CARPET)
	b.turn(Vector3.ZERO, Vector3.UP, [METAL, Vector2(0, .110), Vector2(.013, .112), Vector2(.013, .315),
			INK, Vector2(.022, .316), Vector2(.022, .356), METAL, Vector2(.0105, .357), Vector2(.0105, .455),
			INK, Vector2(.022, .456), Vector2(.022, .488), Vector2(0, .492)], 9)
	if not resting:
		return b
	_stick(b, Vector3(-.120, base + .1515, .098), Vector3(.150, base + .1430, -.120))
	_stick(b, Vector3(.030, base + .1515, .150), Vector3(-.010, base + .1560, -.215))
	return b


# Butt, taper, shoulder and an olive tip.
static func _stick(b: Solids, butt: Vector3, towards: Vector3) -> void:
	b.turn(butt, towards - butt, [MAPLE, Vector2(0, 0), Vector2(.0066, .004), Vector2(.0078, .012),
			Vector2(.0078, .285), Vector2(.0036, .372), Vector2(.0060, .381),
			Vector2(.0052, .392), Vector2(0, .398)], 8)


# The shell lies along Z on a folding cradle, struck head to +Z and tipped up a little.
static func bass_drum() -> Solids:
	var b := Solids.new()
	var r := .355
	var half := .1675
	var pose := Transform3D(Basis(Vector3.RIGHT, -.16), Vector3(0, .610, 0))
	b.frame = pose
	# From the brass band in the middle of the shell to the ring painted on each head.
	for way: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
		b.turn(Vector3.ZERO, way, [BRASS, Vector2(r + .004, 0), Vector2(r + .004, .032), RED, Vector2(r, .033),
				Vector2(r, half - .023), MAPLE, Vector2(r + .018, half - .022), Vector2(r + .018, half + .024),
				Vector2(r - .008, half + .024), PAPER, Vector2(r - .012, half + .011),
				Vector2(r - .128, half + .0125), NAVY, Vector2(r - .150, half + .012),
				PAPER, Vector2(0, half + .012)], 28)
	for i in 8:
		var out := Vector3.UP.rotated(Vector3.BACK, TAU * (i + .5) / 8)
		var at := out * (r + .026)
		b.strut(at - Vector3.BACK * (half - .010), at + Vector3.BACK * (half + .040), .0046, SILVER, 5)
		b.turn(at - out * .012 - Vector3.BACK * .030, Vector3.BACK, [SILVER, Vector2(0, 0), Vector2(.0125, .004),
				Vector2(.0125, .056), Vector2(0, .060)], 6)
		var along := out.cross(Vector3.BACK)
		for e: float in [-1., 1.]:
			var claw := at + Vector3.BACK * e * (half + .017)
			b.frame = pose * Transform3D(Basis(along, out, along.cross(out)), claw - out * .013)
			b.box(Vector3.ZERO, Vector3(.026, .046, .020), SILVER)
		b.frame = pose
		var key := at + Vector3.BACK * (half + .042)
		b.rod(key - along * .026, key + along * .026, .0058, SILVER, 5)
	b.frame = Transform3D.IDENTITY
	# Cradle: a tube frame each side, crossed underneath, with rubber rests.
	for x: float in [-1., 1.]:
		b.pipe(Solids.bend([Vector3(x * .245, .016, .255), Vector3(x * .245, .400, .120),
				Vector3(x * .245, .400, -.120), Vector3(x * .245, .016, -.255)], .055, .6), .0125, .0125, METAL, 6)
		b.sweep(PackedVector3Array([Vector3(x * .245, .400, -.095), Vector3(x * .245, .400, .095)]),
				[INK, Vector2(.013, 0), Vector2(.0215, .004), Vector2(.0215, .186), Vector2(.013, .190)], 8)
		for z: float in [-1., 1.]:
			b.turn(Vector3(x * .245, 0, z * .257), Vector3.UP, [INK, Vector2(.0200, 0), Vector2(.0165, .030),
					Vector2(0, .032)], 6)
			b.shade(Vector3(x * .245, 0, z * .257), CARPET)
	for z: float in [-1., 1.]:
		b.strut(Vector3(-.245, .150, z * .208), Vector3(.245, .150, z * .208), .0100, METAL)
	return b


# One of a pair of hand cymbals, dome up, with the leather loop it is held by.
static func cymbal(strap := true) -> Solids:
	var b := Solids.new()
	b.turn(Vector3.ZERO, Vector3.UP, [BRONZE, Vector2(0, .030), Vector2(.200, -.001), SHINE, Vector2(.202, .0005),
			BRASS, Vector2(.128, .0105), BRONZE, Vector2(.120, .0112), BRASS, Vector2(.054, .0165),
			SHINE, Vector2(.046, .0225), Vector2(.028, .0350), Vector2(0, .0400)], 30)
	b.turn(Vector3.UP * .036, Vector3.UP, [RED, Vector2(.031, 0), Vector2(.029, .007), Vector2(0, .009)], 12)
	if strap:
		b.hoop(Vector3(.010, .070, .006), Vector3(.25, .45, 1), .0290, .0044, INK, 10, 4)
	return b


static func beater() -> Solids:
	var b := Solids.new()
	b.turn(Vector3.ZERO, Vector3.UP, [MAPLE, Vector2(0, 0), Vector2(.0110, .004), Vector2(.0130, .030),
			Vector2(.0100, .110), Vector2(.0085, .300), INK, Vector2(.0140, .301), Vector2(.0140, .310),
			PAPER, Vector2(.0240, .315), Vector2(.0340, .336), Vector2(.0340, .360), Vector2(.0240, .381),
			Vector2(0, .387)], 10)
	return b


# A bent steel bar that stops short of closing, its loop, and a straight beater.
static func triangle() -> Solids:
	var b := Solids.new()
	b.pipe(Solids.bend([Vector3(-.072, .0050, .056), Vector3(.098, .0050, .056), Vector3(0, .0050, -.114),
			Vector3(-.083, .0050, .030)], .016, .7), .0050, .0050, SILVER, 7)
	b.hoop(Vector3(.006, .0070, -.107), Vector3(.25, 1, 0), .0190, .0018, INK, 10, 4)
	b.rod(Vector3(-.120, .0040, .092), Vector3(.050, .0135, .034), .0035, SILVER)
	return b
