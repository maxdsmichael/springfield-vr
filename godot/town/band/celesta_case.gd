# Five-octave celesta. Felt heads rise from below. The two ranks let the
# resonators occupy the full width of each bar, including the accidentals.
extends RefCounted
const Shop := preload("res://town/band/workshop.gd")
const S := Shop.S
const CASE := Color("202034")
const PANEL := Color("314052")
const EDGE := Color("485469")
const TRIM := Color("b57439")
const WALNUT := Color("873f2d")
const FELT := Color("ab2b43")
const GOLD := Shop.G
const BRIGHT := Shop.L
const PEARL := Color("ffefce")
const KEY := Color("181422")
const HEIGHT := .748
const FRONT := .319
const WIDTH := .846
const LID := 1.086
const BAR := -.202
const PIN := -.069
const FELT_RADIUS := .011
const HAMMER := Vector3(0, 0, BAR - PIN)
const PEDAL := Vector3(.064, .090, .072)


static func level(dark: bool) -> float:
	return .776 if dark else .922


static func cabinet() -> S:
	var b := S.new()
	# The case stands on four brass swivel forks. The feet and side
	# panels carry the action, with knee space clear of the crossbar.
	for sign_x: float in [-1., 1.]:
		var x := .472 * sign_x
		for z: float in [-.256, .235]:
			var p := Vector3(x, .032, z)
			b.rod(p - Vector3.RIGHT * .012, p + Vector3.RIGHT * .012, .032, KEY, 16)
			b.rod(p - Vector3.RIGHT * .021, p + Vector3.RIGHT * .021, .008, GOLD, 12)
			for s: float in [-1., 1.]:
				b.box(p + Vector3(.016 * s, .016, 0), Vector3(.006, .045, .029), TRIM)
			b.turn(p + Vector3.UP * .033, Vector3.UP, [GOLD, Vector2(.023, 0),
					Vector2(.023, .007), TRIM, Vector2(.012, .011), Vector2(.012, .021)], 12)
		b.box(Vector3(x, .111, -.012), Vector3(.082, .055, .596), CASE)
		b.box(Vector3(x, .136, -.012), Vector3(.084, .006, .598), TRIM)
		b.box(Vector3(x, .409, -.079), Vector3(.061, .543, .429), PANEL)
		for z: float in [-.278, .224]:
			b.box(Vector3(x, .407, z), Vector3(.080, .54, .074), CASE)
			for y: float in [.159, .629]:
				b.box(Vector3(x, y, z), Vector3(.082, .010, .076), TRIM)
			b.box(Vector3(x, .404, z + .037), Vector3(.044, .420, .004), PANEL)
			b.box(Vector3(x, .404, z + .039), Vector3(.008, .370, .003), TRIM)
		b.box(Vector3(x, .620, .161), Vector3(.058, .110, .105), WALNUT)
		b.box(Vector3(x, .179, .161), Vector3(.057, .079, .105), CASE)
		# Recessed side moulding and a brass hand grip.
		var side := x + sign_x * .031
		for z: float in [-.218, .094]:
			b.box(Vector3(side, .405, z), Vector3(.009, .420, .018), CASE)
		for y: float in [.204, .606]:
			b.box(Vector3(side, y, -.062), Vector3(.009, .018, .300), CASE)
		b.box(Vector3(x, .863, -.077), Vector3(.079, .390, .482), CASE)
		b.box(Vector3(x + sign_x * .039, .893, -.080), Vector3(.004, .254, .394), PANEL)
		b.box(Vector3(x + sign_x * .043, .938, -.086), Vector3(.009, .068, .175), KEY)
		for z: float in [-.157, -.015]:
			b.rod(Vector3(x + sign_x * .044, .951, z), Vector3(x + sign_x * .056, .951, z), .010, GOLD, 10)
		b.rod(Vector3(x + sign_x * .056, .951, -.157), Vector3(x + sign_x * .056, .951, -.015), .007, GOLD, 10)
		b.box(Vector3(sign_x * .468, .740, .239), Vector3(.086, .093, .178), CASE)
		b.box(Vector3(sign_x * .468, .785, .239), Vector3(.081, .010, .172), PANEL)
		b.box(Vector3(sign_x * .468, .758, .329), Vector3(.062, .004, .003), GOLD)
		for z: float in [.182, .298]:
			b.ball(Vector3(sign_x * .469, .791, z), Vector3(.004, .0015, .004), GOLD, 8, 4)
	# Lower acoustic panel, edged in warm cherry and relieved with
	# a series of sound slots. The openings run through the case.
	b.box(Vector3(0, .163, -.128), Vector3(.938, .072, .102), CASE)
	b.box(Vector3(0, .614, -.128), Vector3(.938, .098, .090), CASE)
	for s: float in [-1., 1.]:
		b.box(Vector3(s * .393, .384, -.130), Vector3(.110, .397, .061), PANEL)
	for j in 24:
		var x := (j - 11.5) * .029
		b.box(Vector3(x, .383, -.130), Vector3(.021, .372, .031), WALNUT)
		b.box(Vector3(x, .383, -.114), Vector3(.014, .372, .004), TRIM)
	for h: float in [.196, .565]:
		b.box(Vector3(0, h, -.132), Vector3(.872, .026, .099), CASE)
		b.box(Vector3(0, h, -.082), Vector3(.838, .005, .003), GOLD)
	# Damper lever, footboard and trap rod are slightly right of centre.
	b.box(Vector3(0, .098, -.043), Vector3(.878, .049, .137), CASE)
	b.box(Vector3(.064, .121, .023), Vector3(.121, .080, .060), PANEL)
	for side: float in [-1., 1.]:
		b.box(PEDAL + Vector3(.049 * side, .004, -.011), Vector3(.015, .032, .039), TRIM)
	b.rod(PEDAL - Vector3.RIGHT * .065, PEDAL + Vector3.RIGHT * .065, .008, GOLD, 12)
	b.rod(Vector3(.064, .119, -.047), Vector3(.064, .689, -.047), .005, GOLD, 10)
	for y: float in [.155, .590]:
		b.rod(Vector3(.064, y, -.093), Vector3(.064, y, -.046), .007, TRIM, 9)
		b.hoop(Vector3(.064, y, -.047), Vector3.UP, .008, .0025, GOLD)
	# Key slip, felt well and a slim cheek over the balance pins.
	b.box(Vector3(0, .672, -.002), Vector3(1.027, .040, .666), CASE)
	b.box(Vector3(0, .704, .245), Vector3(.858, .024, .170), KEY)
	b.box(Vector3(0, .697, .327), Vector3(.905, .044, .013), PANEL)
	b.box(Vector3(0, .684, .334), Vector3(1.024, .005, .003), GOLD)
	b.box(Vector3(0, .756, .165), Vector3(.860, .012, .004), FELT)
	b.box(Vector3(0, .870, .133), Vector3(.874, .357, .060), CASE)
	b.box(Vector3(0, .889, .164), Vector3(.843, .191, .007), PANEL)
	b.box(Vector3(0, .897, .168), Vector3(.763, .146, .004), CASE)
	for h: float in [.802, .974]:
		b.box(Vector3(0, h, .169), Vector3(.821, .003, .004), TRIM)
	# Brass wordmark, small lozenges and inlaid rays.
	b.lettering("C E L E S T A", Vector3(0, .893, .171), .250, .030, GOLD)
	for s: float in [-1., 1.]:
		b.box(Vector3(.262 * s, .893, .171), Vector3(.159, .002, .002), TRIM)
		var p := Vector3(.158 * s, .893, .172)
		b.hoop(p, Vector3.BACK, .011, .0014, GOLD, 14)
		for i in 4:
			var v := Vector3.UP.rotated(Vector3.BACK, i * PI / 4.) * (.019 if i % 2 == 0 else .008)
			b.rod(p - v, p + v, .0014, GOLD)
	b.box(Vector3(0, 1.05, -.075), Vector3(1.035, .024, .504), PANEL)
	b.box(Vector3(0, 1.062, -.075), Vector3(1.040, .005, .509), GOLD)
	b.box(Vector3(0, 1.075, -.075), Vector3(1.049, .022, .518), CASE)
	for s: float in [-1., 1.]:
		var x := .347 * s
		b.rod(Vector3(x - .050, 1.063, -.331), Vector3(x + .050, 1.063, -.331), .0055, GOLD, 10)
		b.box(Vector3(x, 1.041, -.320), Vector3(.071, .039, .006), TRIM)
	# Rails carry the pins, felt supports and damper guide bushings.
	for dark in [false, true]:
		var y := level(dark)
		b.box(Vector3(0, y - .029, PIN + .016), Vector3(.88, .050, .017), WALNUT)
		b.box(Vector3(0, y + .019, BAR + .024), Vector3(.882, .009, .012), TRIM)
		b.box(Vector3(0, y - .082, -.225), Vector3(.88, .010, .178), CASE)
		b.box(Vector3(0, y - .065, -.306), Vector3(.88, .028, .022), PANEL)
		b.box(Vector3(0, y - .059, -.318), Vector3(.881, .0035, .003), TRIM)
	for s: float in [-1., 1.]:
		b.box(Vector3(s * .431, .865, -.279), Vector3(.013, .343, .067), CASE)
	return b


static func pedal() -> S:
	var b := S.new()
	b.turn(Vector3.LEFT * .016, Vector3.RIGHT, [GOLD, Vector2(.013, 0),
			Vector2(.013, .032), Vector2(.009, .032), Vector2(.009, 0), Vector2(.013, 0)], 16)
	b.rod(Vector3(0, -.002, .011), Vector3(0, -.022, .118), .009, TRIM, 12)
	b.ball(Vector3(0, -.022, .147), Vector3(.022, .009, .055), GOLD, 16, 6)
	for j in 5:
		b.rod(Vector3(-.012, -.013, .133 + j * .006), Vector3(.012, -.013, .133 + j * .006), .001, BRIGHT)
	return b

# A white key narrows around its neighbours. A black key can travel
# its full stroke with both adjacent white keys stationary.
static func key(width: float, depth: float, dark: bool, left: bool, right: bool) -> S:
	var b := S.new()
	if dark:
		b.box(Vector3(0, -.0032, depth * .5), Vector3(width, .020, depth), KEY)
		b.box(Vector3(0, .010, depth * .5), Vector3(width - .001, .007, depth - .001), CASE)
		b.box(Vector3(0, .0135, depth * .5), Vector3(width - .0028, .0006, depth - .004), PANEL)
		return b
	var shoulder := .103
	var cut_l := .0068 if left else 0.
	var cut_r := .0068 if right else 0.
	b.box(Vector3(0, -.008, (depth + shoulder) * .5), Vector3(width, .016, depth - shoulder), PEARL)
	b.box(Vector3((cut_l - cut_r) * .5, -.008, shoulder * .5),
			Vector3(width - cut_l - cut_r, .016, shoulder), PEARL)
	b.box(Vector3(0, -.009, depth), Vector3(width - .0004, .015, .0008), Color("dfc499"))
	return b


# A pair of felted saddles at the quarter points leaves the centre free
# to vibrate. Fit the wood resonator over each steel bar.
static func bar(b: S, x: float, note: int, dark: bool) -> void:
	var y := level(dark)
	var t := (note - 48) / 60.
	var l := lerpf(.185, .087, t)
	var w := .0208
	var ht := lerpf(.040, .018, t) if dark else lerpf(.095, .030, t)
	b.box(Vector3(x, y + .003, BAR), Vector3(w, .006, l), Shop.M)
	for s: float in [-1., 1.]:
		var z := BAR + s * .277 * l
		b.box(Vector3(x, y + .010, z), Vector3(w * .88, .008, .009), FELT)
		b.rod(Vector3(x, y + .001, z), Vector3(x, y + .019, z), .0017, GOLD, 6)
	b.box(Vector3(x, y + .014 + ht * .5, BAR), Vector3(w + .001, ht, l * .83), TRIM)
	b.box(Vector3(x, y + .015 + ht * .5, BAR - l * .415), Vector3(w - .002, ht * .72, .002), WALNUT)
	b.rod(Vector3(x, y + .022 + ht * .25, BAR - l * .415), Vector3(x, y + .022 + ht * .25, BAR - l * .415 - .0012),
			.004 + .003 * (1. - t), KEY, 10)
	b.box(Vector3(x + .007, y - FELT_RADIUS, PIN + .005), Vector3(.003, .009, .017), WALNUT)
	b.rod(Vector3(x - .008, y - FELT_RADIUS, PIN), Vector3(x + .008, y - FELT_RADIUS, PIN), .003, GOLD, 8)
	# Hollow guide. The damper's wire passes through it when the pedal drops.
	b.turn(Vector3(x, y - .077, -.272), Vector3.UP, [TRIM, Vector2(.004, 0),
			Vector2(.004, .029), GOLD, Vector2(.00255, .029), TRIM, Vector2(.00255, 0)], 8)


static func hammer() -> S:
	var b := S.new()
	b.rod(Vector3.FORWARD * .004, HAMMER, .0026, TRIM, 7)
	b.turn(Vector3.LEFT * .005, Vector3.RIGHT, [WALNUT, Vector2(.0053, 0),
			Vector2(.0053, .010), Vector2(.00345, .010), Vector2(.00345, 0),
			Vector2(.0053, 0)], 12)
	b.rod(HAMMER - Vector3.RIGHT * .006, HAMMER + Vector3.RIGHT * .006, .006, FELT, 10)
	b.ball(HAMMER, Vector3(.008, FELT_RADIUS, .010), PEARL, 12, 8)
	return b


static func damper() -> S:
	var b := S.new()
	# The contact face is at the local origin.
	b.box(Vector3(0, -.003, 0), Vector3(.013, .006, .010), FELT)
	b.box(Vector3(0, -.009, -.016), Vector3(.014, .006, .043), WALNUT)
	b.rod(Vector3(0, -.010, -.035), Vector3(0, -.058, -.035), .002, Shop.M)
	return b
