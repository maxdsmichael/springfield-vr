# Full double horn. Work in the plane of the wrap, viewed from the
# stop arms. Chair tips the whole instrument from the mouthpiece.
extends RefCounted
const S := preload("res://town/exteriors/solids.gd")
const G := Color("f0b345")
const DARK := Color("d5822c")
const GOLD := Color("ffdb70")
const WHITE := Color("c1c4cd")
const STEEL := Color("77788b")
const INK := Color("301d27")
const MOUTH := Vector3(0, 0, .190)
const BELL := Vector3(.389, -.225, .295)
const BANK := Vector3(.214, .078, .190)
const SPACING := .032
const TOUCH := .240
const LINK := Vector3(-.016, 0, .004)
const PIN := Vector3(.009, 0, .016)


static func mount(i: int) -> Basis:
	var frame := Basis(Vector3.BACK, 2.045)
	# The left thumb curls behind the hand. Its lever points across
	# the short side of the wrap, clear of the first finger.
	if i == 3:
		return Basis(Vector3.BACK, 2.90) * Basis(Vector3.RIGHT, PI)
	return frame


static func _center(i: int) -> Vector3:
	return BANK + mount(0).y * (SPACING * (-2 if i == 3 else i - 1))


static func pivot(i: int) -> Vector3:
	var side := mount(i)
	return _center(i) + side.x * .033 + side.z * (.072 if i == 3 else .062)


static func hub(i: int) -> Vector3:
	return _center(i) + mount(i).z * .043


static func _collar(b: S, p: Vector3, axis: Vector3, r: float) -> void:
	b.turn(p, axis, [STEEL, Vector2(r * .64, -.009), Vector2(r, -.009), WHITE, Vector2(r * 1.14, -.008),
			Vector2(r * 1.14, -.006), Vector2(r, -.005), Vector2(r, .005),
			STEEL, Vector2(r * 1.12, .006), WHITE, Vector2(r * 1.12, .008), Vector2(r, .009), Vector2(r * .64, .009)], 12)


# The first and third slides turn back under the valves. The second
# slide is the shortest. Each bank has its own set of tuning crooks.
static func _loop(b: S, p: Vector3, i: int, near: bool) -> void:
	var side := mount(0)
	var d := -side.x
	var cross := side.y
	var reach: float = [.112, .059, .139][i] if near else [.090, .050, .118][i]
	var a := p + cross * .008
	var z := p - cross * .008
	var e := p + d * reach
	var splay := (.012 if i == 2 else .005) * cross * (1. if i == 2 else -1.)
	var path := S.flow([a, a + d * .024, a + d * (reach - .019),
			e + cross * .010 + splay, e + d * .011 + splay, e - cross * .010 + splay,
			z + d * (reach - .019), z + d * .024, z], 4)
	b.pipe(path, .0069, .0069, G, 10)
	for at: Vector3 in [a, z]:
		var stop := at + d * reach * .53
		b.rod(at, stop, .00785, GOLD, 10)
		_collar(b, stop, d, .0076)


static func _rotors(b: S) -> void:
	var face := mount(0)
	for i in 4:
		var at := _center(i)
		b.turn(at, Vector3.BACK, [WHITE, Vector2(0, -.043), Vector2(.012, -.043),
				STEEL, Vector2(.0148, -.040), G, Vector2(.015, -.036), Vector2(.015, .036),
				WHITE, Vector2(.0156, .037), Vector2(.0156, .039), STEEL, Vector2(.014, .040),
				GOLD, Vector2(.012, .042), DARK, Vector2(.009, .043), Vector2(0, .043)], 20)
		var cap := at - mount(i).z * .043
		b.turn(cap, -mount(i).z, [GOLD, Vector2(.012, -.003), Vector2(.012, 0), Vector2(.011, .002),
				G, Vector2(.006, .003), WHITE, Vector2(.003, .0035), Vector2(0, .0035)], 12)
		if i < 3:
			_loop(b, at + Vector3.BACK * .022, i, true)
			_loop(b, at - Vector3.BACK * .022, i, false)
			b.rod(at, at - face.y * SPACING, .008, G, 10)
	# A common spindle, stop posts and the separate thumb saddle.
	var a := pivot(0) - face.y * .016
	var z := pivot(2) + face.y * .016
	b.rod(a, z, .0026, STEEL, 10)
	for at: Vector3 in [a, z, pivot(3)]:
		var side := mount(3) if at == pivot(3) else face
		var foot := at - side.z * .042
		b.pipe(S.bend([foot - side.x * .033, foot, at], .007), .0038, .0038, G, 8)
		b.ball(at, Vector3.ONE * .0045, WHITE, 10, 5)
	b.pipe(S.flow([z, z + face.y * .017, z + face.x * .022 + face.y * .027,
			z + face.x * .035 + face.y * .016, z + face.x * .031 + face.y * .008], 4),
			.003, .0038, GOLD, 9)


static func body() -> S:
	var b := S.new()
	var lip := Vector3(.78, .626, 0).normalized()
	b.turn(MOUTH, lip, [INK, Vector2(0, .012), WHITE, Vector2(.009, .002),
			Vector2(.0116, 0), Vector2(.0125, .001), Vector2(.012, .005),
			Vector2(.005, .032), Vector2(.0048, .060), STEEL, Vector2(.006, .061),
			GOLD, Vector2(.0064, .063), Vector2(.0064, .081)], 20)
	# Leadpipe, main tuning slide and the B-flat return inside the hoop.
	var lead := S.flow([MOUTH + lip * .077, Vector3(.138, .109, .19),
			Vector3(.19, .144, .19), Vector3(.264, .151, .19), Vector3(.324, .118, .19),
			Vector3(.361, .051, .19), Vector3(.354, -.017, .19), Vector3(.32, -.079, .19),
			Vector3(.261, -.112, .19), Vector3(.198, -.113, .19), Vector3(.139, -.089, .19),
			Vector3(.105, -.025, .19), Vector3(.114, .041, .19), Vector3(.147, .073, .19),
			Vector3(.190, .063, .19)], 5)
	b.pipe(lead, .0064, .008, G, 12)
	for j: int in [8, 33, 47, 58]:
		_collar(b, lead[j], lead[j + 1] - lead[j - 1], .0079)
	var branch := S.flow([_center(3), Vector3(.316, .101, .166),
			Vector3(.337, .049, .160), Vector3(.33, -.018, .160),
			Vector3(.296, -.052, .160), Vector3(.268, -.036, .160),
			Vector3(.275, .032, .161), Vector3(.306, .056, .159),
			Vector3(.311, .004, .160), Vector3(.252, -.076, .156),
			Vector3(.175, -.084, .156), Vector3(.129, -.031, .156),
			Vector3(.139, .026, .156), _center(2)], 5)
	b.pipe(branch, .0076, .009, GOLD, 10)
	for j: int in [12, 27, 47, 56]:
		_collar(b, branch[j], branch[j + 1] - branch[j - 1], .009)
	_rotors(b)
	# A broad bell tail wraps over the crown before flaring down and
	# away from the right shoulder. The inside follows the throat.
	var tail := S.flow([_center(3), Vector3(.318, .093, .219), Vector3(.343, .024, .219),
			Vector3(.326, -.049, .219), Vector3(.266, -.102, .219),
			Vector3(.186, -.112, .219), Vector3(.115, -.083, .218),
			Vector3(.078, -.016, .216), Vector3(.086, .072, .217),
			Vector3(.147, .143, .220), Vector3(.236, .175, .221),
			Vector3(.319, .154, .222), Vector3(.376, .094, .225),
			Vector3(.397, .006, .232), Vector3(.395, -.086, .246),
			Vector3(.391, -.172, .274), BELL], 5)
	var run := S.length(tail)
	b.sweep(tail, [G, Vector2(.009, 0), Vector2(.011, run - .8), Vector2(.014, run - .55),
			Vector2(.018, run - .41), Vector2(.022, run - .32), Vector2(.028, run - .24),
			Vector2(.036, run - .168), Vector2(.049, run - .105), Vector2(.064, run - .067),
			Vector2(.081, run - .041), Vector2(.102, run - .021), Vector2(.124, run - .008),
			GOLD, Vector2(.148, run), Vector2(.152, run + .002), Vector2(.152, run + .004),
			Vector2(.150, run + .005), Vector2(.146, run + .004), G, Vector2(.123, run - .004),
			Vector2(.100, run - .017), Vector2(.078, run - .038), Vector2(.061, run - .065),
			DARK, Vector2(.046, run - .104), Color("9a5128"), Vector2(.032, run - .17),
			Color("613024"), Vector2(.022, run - .245), INK, Vector2(.016, run - .32),
			Vector2(0, run - .33)], 36)
	_collar(b, tail[23], tail[24] - tail[22], .012)
	_collar(b, tail[39], tail[40] - tail[38], .0155)
	_collar(b, tail[55], tail[56] - tail[54], .021)
	# The F tuning slide doubles back into the lower-left opening.
	var slide := S.flow([_center(2), Vector3(.146, .055, .218), Vector3(.117, .026, .223),
			Vector3(.125, -.009, .224), Vector3(.175, -.108, .225), Vector3(.205, -.126, .225),
			Vector3(.230, -.107, .225), Vector3(.222, -.069, .225), _center(2)], 4)
	b.pipe(slide, .008, .008, G, 10)
	for j: int in [13, 26]:
		_collar(b, slide[j], slide[j + 1] - slide[j - 1], .0087)
	for pair in [[10, 47], [22, 64], [37, 20], [52, 30]]:
		b.rod(lead[pair[0]], tail[pair[1]], .0037, GOLD, 9)
	return b


static func key(thumb := false) -> S:
	var b := S.new()
	b.rod(Vector3.DOWN * .010, Vector3.UP * .010, .0046, GOLD, 12)
	var pad := Vector3(.032 if thumb else .039, 0, .007)
	b.pipe(S.flow([LINK, Vector3.ZERO, Vector3(.019, 0, .004), pad], 3), .003, .0031, WHITE, 9)
	b.ball(pad, Vector3(.016, .013 if thumb else .010, .0036), WHITE, 16, 8)
	b.ball(LINK, Vector3.ONE * .0038, STEEL, 9, 5)
	for i in 4:
		b.hoop(Vector3.UP * (-.009 + i * .0017), Vector3.UP, .0048, .0008, STEEL, 12, 5)
	return b


static func crank() -> S:
	var b := S.new()
	b.rod(Vector3.ZERO, Vector3.BACK * .011, .005, STEEL, 12)
	b.rod(Vector3.BACK * .011, PIN, .0037, WHITE, 9)
	b.ball(PIN, Vector3.ONE * .005, GOLD, 10, 5)
	return b


static func rod() -> S:
	var b := S.new()
	b.rod(Vector3.ZERO, Vector3.UP, .002, WHITE, 8)
	return b
