extends "res://town/streetscape/mesh_builder.gd"
## Reusable fixtures in metres. The front faces +Z. Lamps share the paint's
## surface, with vertex alpha reserved for the ornament shader.

const EDGE := Color("34243d")
const BRASS := Color("e39935")
const GOLD := Color("ffcc4a")
const RED := Color("d92946")
const BLUE := Color("285fbf")
const PEARL := Color("fff2d4")
const MINT := Color("5cf5b4")
const LIT_MINT := Color("14c47e")    # a bulb washes out, so it starts deeper than paper
const AMBER := Color("ffa51e")
const BULBS := {
	"christmas": [Color("ff2327"), GOLD, Color("32eb76"), Color("6babff"), Color("ff526b"), GOLD],
	"hanukkah": [BLUE, PEARL, Color("4bcfff"), PEARL, BLUE, PEARL],
	"halloween": [Color("ff7411"), Color("c359ff"), Color("7cdb51")],
	"july4": [Color("ff2f31"), PEARL, Color("377eff")],
	"newyear": [AMBER, LIT_MINT],
}
const SPAN := 2.4
const STAGE := .56    # the height of the stage under a display in the square, and its widest half
const STAGE_HALF := .72
const DRAPE := {"christmas": RED, "hanukkah": BLUE, "halloween": Color("552062"), "july4": BLUE, "newyear": Color("17755a")}


func build(id: String, shape: String, paint: Material) -> ArrayMesh:
	clear()
	match shape:
		"Glass":
			# Just outside the octagonal lantern panes in the square.
			_lathe(Vector3.ZERO, [[-.239, .236], [.238, .296]], _lamp(Color("ffd185"), .43))
		"Strand":
			_lights(BULBS[id])
		"Plinth":
			_plinth(DRAPE[id], BULBS[id])
		"Badge":
			match id:
				"christmas": _wreath()
				"hanukkah": _star_of_david()
				"halloween": _bat()
				"july4": _bunting()
				"newyear": _midnight()
		"Display":
			match id:
				"christmas": _fir()
				"hanukkah": _menorah()
				"halloween": _pumpkin()
				"july4": _pennant()
				"newyear": _toast()
	return commit(paint)


func _lamp(colour: Color, glow := 1.0) -> Color:
	return Color(colour, 1.0 - glow)


func _tube(points: PackedVector3Array, radius: float, colour: Color, sides := 5) -> void:
	var widths := PackedFloat32Array()
	widths.resize(points.size())
	widths.fill(radius)
	add_tube(points, widths, sides, colour, colour)


func _lathe(at: Vector3, rings: Array, colour: Color, sides := 8) -> void:
	add_lathe(Transform3D(Basis.IDENTITY, at), rings, sides, colour)


func _box(at: Vector3, size: Vector3, colour: Color) -> void:
	add_box(Transform3D(Basis.IDENTITY, at), size, colour)


# Give the cutouts a painted edge and a back. Many hang over the pavement.
func _cutout(at: Vector3, points: PackedVector2Array, depth: float, paint: Color) -> void:
	var triangles := Geometry2D.triangulate_polygon(points)
	var back := Vector3.FORWARD * depth
	var rim := PackedVector3Array()
	for p in points:
		rim.append(at + Vector3(p.x, p.y, 0))
	for i in range(0, triangles.size(), 3):
		var a := rim[triangles[i]]
		var b := rim[triangles[i + 1]]
		var c := rim[triangles[i + 2]]
		add_flat_tri(a, b, c, Vector3.BACK, paint)
		add_flat_tri(a + back, b + back, c + back, Vector3.FORWARD, paint)
	var axis := Vector3.FORWARD if Geometry2D.is_polygon_clockwise(points) else Vector3.BACK
	for i in rim.size():
		var a := rim[i - 1]
		var b := rim[i]
		add_flat_quad(a, b, b + back, a + back, (b - a).cross(axis), EDGE)


# An eight-sided bandstand for one, with cloth round it and a bulb at every corner. y = 0 is the floor of it.
func _plinth(cloth: Color, palette: Array) -> void:
	_lathe(Vector3.ZERO, [[-STAGE - .02, .68, PEARL], [-STAGE + .07, .68, PEARL], [-STAGE + .09, .62, BRASS],
			[-STAGE + .11, .60, cloth], [-.13, .58, cloth], [-.12, .61, BRASS], [-.09, .61, BRASS],
			[-.075, STAGE_HALF, PEARL], [0, STAGE_HALF, PEARL]], PEARL)
	for i in 8:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8)
		_lathe(out * (STAGE_HALF + .02) - Vector3.UP * .038, [[-.045, 0], [0, .045], [.045, 0]],
				_lamp(palette[i % palette.size()]), 6)


func _star(at: Vector3, radius: float, colour: Color, depth := .038) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(Vector2(0, radius if i % 2 == 0 else radius * .44).rotated(i * TAU / 10))
	_cutout(at, points, depth, colour)


func _lights(palette: Array) -> void:
	var wire := PackedVector3Array()
	for i in 8:
		var u := clampf((i - .5) / 6.0, 0.0, 1.0)
		var p := Vector3((u - .5) * SPAN, -.14 * sin(PI * u), .078)
		wire.append(p)
		if i == 0 or i == 7:
			# A metal clip hooks back onto the fascia or gutter.
			_box(p + Vector3(0, 0, -.045), Vector3(.026, .053, .11), BRASS)
		else:
			_box(p - Vector3.UP * .025, Vector3(.049, .064, .049), EDGE)
			_lathe(p, [[-.168, 0], [-.096, .061], [-.048, .028]],
					_lamp(palette[(i - 1) % palette.size()]), 6)
	_tube(wire, .012, EDGE, 4)


# A twisted evergreen ring with three clusters of berries and a tied bow.
func _wreath() -> void:
	var pine := _lamp(Color("208352"), .057)
	var ring := PackedVector3Array()
	for i in 19:
		ring.append(Vector3(.343 * cos(i * TAU / 18), .343 * sin(i * TAU / 18), .112))
	_tube(ring, .112, pine, 8)
	for i in 18:
		var p := ring[i]
		var radial := Vector3(p.x, p.y, 0).normalized()
		var fringe := p + radial * .148 - Vector3.BACK.cross(radial) * .039
		_tube([p + Vector3.BACK * .071, fringe], .052, pine.lightened(.08), 4)
		var at := p + Vector3.BACK * .114
		if i % 6 == 0:
			for j in 3:
				var point := at + Vector3(.04, .02, 0).rotated(Vector3.BACK, j * TAU / 3)
				_lathe(point, [[-.042, 0], [0, .042], [.042, 0]], _lamp(RED, .7), 6)
		else:
			_lathe(at, [[-.034, 0], [0, .037], [.034, 0]], _lamp(GOLD), 5)
	var bow := Vector3(0, -.29, .275)
	for side: float in [-1, 1]:
		_cutout(bow, [Vector2.ZERO, Vector2(side * .18, .117), Vector2(side * .24, .068),
				Vector2(side * .21, -.098), Vector2(side * .095, -.046), Vector2(side * .18, -.263),
				Vector2(side * .102, -.225), Vector2(side * .052, -.296)], .085, _lamp(RED, .25))
	_box(bow, Vector3(.115, .123, .119), _lamp(RED.lightened(.14), .33))


func _fir() -> void:
	_lathe(Vector3.ZERO, [[0, .215], [.105, .215], [.114, .094], [.56, .07]], Color("804034"))
	for tier in 4:
		var y := .41 + tier * .47
		var radius := .89 - tier * .146
		var tip := 1.04 if tier < 3 else .88
		var green := _lamp(Color("126444").lightened(.044 * tier), .057)
		_lathe(Vector3.UP * y, [[-.11, .10], [0, radius], [tip, 0]], green, 12)
		var wire := PackedVector3Array()
		for i in 25:
			var dir := Vector3.BACK.rotated(Vector3.UP, TAU * i / 24)
			var h := .165 + .087 * sin(i * PI / 4)
			var p := dir * (radius * (1.0 - h / tip) + .022) + Vector3.UP * (y + h)
			wire.append(p)
			if i < 24 and i % 2 == 0:
				var tint: Color = BULBS.christmas[(i / 2 + tier) % 6]
				_lathe(p, [[-.105, 0], [-.058, .056], [.01, 0]], _lamp(tint), 6)
		_tube(wire, .017, GOLD)
	_star(Vector3(0, 2.84, .049), .32, _lamp(GOLD), .098)


# Two interlocked blue and white triangles on a projecting bracket.
func _star_of_david() -> void:
	_box(Vector3(0, .218, .054), Vector3(.083, .08, .132), BRASS)
	for side: int in [-1, 1]:
		var shape := PackedVector3Array()
		for i in 4:
			var p := Vector3.UP.rotated(Vector3.BACK, i * TAU / 3) * (.482 * side)
			shape.append(p + Vector3.BACK * (.105 + .035 * side))
		_tube(shape, .044, _lamp(Color("3186ff") if side > 0 else PEARL), 6)


# Eight lights on one level. The ninth, the shamash, stands above them.
func _menorah() -> void:
	_lathe(Vector3.ZERO, [[0, .225], [.087, .225], [.146, .103], [.247, .061], [1.41, .042]], BRASS, 12)
	_lathe(Vector3.UP * .119, [[0, .144], [.057, .144]], BLUE)
	for i in range(-4, 5):
		var x := i * .266
		var y := 1.143 if i != 0 else 1.41
		if i != 0:
			var arm := PackedVector3Array()
			for j in 9:
				var theta := j * PI / 16
				arm.append(Vector3(x * sin(theta), y - absf(x) * .75 * cos(theta), 0))
			_tube(arm, .039, GOLD, 8)
		var base := Vector3(x, y, 0)
		_lathe(base, [[-.045, .05], [.048, .101], [.086, .101]], BRASS)
		_lathe(base, [[.08, .058], [.317, .058]], _lamp(BLUE if i % 2 else PEARL, .19))
		_lathe(base, [[.307, .023], [.366, .061], [.433, .056], [.583, 0]], _lamp(Color("ffb334")))


func _bat() -> void:
	var wing := [Vector2(.056, .083), Vector2(.208, .289), Vector2(.294, .236),
			Vector2(.611, .275), Vector2(.465, .101), Vector2(.408, -.08),
			Vector2(.286, -.035), Vector2(.183, -.221), Vector2(.101, -.137), Vector2(.048, -.16)]
	_lathe(Vector3.BACK * .086, [[-.245, 0], [-.026, .115], [.156, .093], [.177, 0]], EDGE)
	for side: int in [-1, 1]:
		var mirrored := PackedVector2Array()
		for p: Vector2 in wing:
			mirrored.append(Vector2(side * p.x, p.y))
		_cutout(Vector3.BACK * .107, mirrored, .049, _lamp(Color("7525a3"), .19))
		_lathe(Vector3(side * .056, .1, .087), [[0, .058], [.17, 0]], EDGE, 5)
		_lathe(Vector3(side * .045, .062, .178), [[-.04, 0], [0, .033], [.04, 0]], _lamp(GOLD), 6)


# Carved lantern with a high-crowned hat. Recess the lantern panes into
# the painted dark borders so an unlit face still reads at noon.
func _pumpkin() -> void:
	var orange := Color("ef651d")
	var gold := _lamp(Color("ffbe29"))
	_lathe(Vector3.ZERO, [[0, .38], [.084, .594], [.322, .751], [.757, .751],
			[1.052, .592], [1.16, .34]], _lamp(orange, .12), 16)
	for i in range(2, 11):
		var outward := Vector3.BACK.rotated(Vector3.UP, i * TAU / 12)
		var path := PackedVector3Array()
		for p: Vector2 in [Vector2(.56, .084), Vector2(.712, .322), Vector2(.712, .757),
				Vector2(.557, 1.052), Vector2(.32, 1.125)]:
			path.append(outward * p.x + Vector3.UP * p.y)
		_tube(path, .072, orange.lightened(.041), 6)
	for side: int in [-1, 1]:
		var eye := Vector3(side * .273, .739, .762)
		_cutout(eye, [Vector2(-.168, -.118), Vector2(.168, -.118), Vector2(side * .024, .157)], .198, EDGE)
		_cutout(eye + Vector3.BACK * .012, [Vector2(-.12, -.096), Vector2(.12, -.096),
				Vector2(side * .022, .106)], .022, gold)
	var grin := PackedVector2Array([Vector2(-.49, .481), Vector2(-.276, .415), Vector2(-.27, .318),
			Vector2(-.151, .305), Vector2(-.137, .401), Vector2(.248, .412), Vector2(.483, .506),
			Vector2(.287, .223), Vector2(.143, .181), Vector2(.142, .281), Vector2(.019, .269),
			Vector2(.023, .163), Vector2(-.212, .185)])
	_cutout(Vector3.BACK * .756, grin, .258, EDGE)
	for i in grin.size():
		grin[i] = grin[i].lerp(Vector2(0, .306), .14)
	_cutout(Vector3.BACK * .768, grin, .027, gold)
	_lathe(Vector3.UP * 1.074, [[0, .893], [.089, .875], [.107, .527], [.647, .23]], Color("552062"), 12)
	_lathe(Vector3.UP * 1.18, [[0, .546], [.157, .459]], EDGE, 12)
	_box(Vector3(0, 1.257, .513), Vector3(.206, .143, .049), _lamp(GOLD, .35))
	_box(Vector3(0, 1.257, .54), Vector3(.122, .079, .023), EDGE)
	add_tube([Vector3(0, 1.69, 0), Vector3(-.05, 1.948, 0), Vector3(-.221, 2.10, 0),
			Vector3(-.455, 2.106, 0)], [.244, .158, .107, .008], 9, Color("552062"), EDGE)


# Folded fan with a corded top and a five-pointed star on its rosette.
func _bunting() -> void:
	_box(Vector3(0, .229, .065), Vector3(1.145, .035, .151), BRASS)
	var origin := Vector3(0, .228, .124)
	_pleats(origin, PI, 20, [.028, .206, .295, .384, .473, .562], [BLUE, PEARL, RED, PEARL, RED], .18)
	_star(origin + Vector3(0, -.054, .064), .133, _lamp(PEARL), .077)


# Folded paper around a point, from the left and underneath. Each colour is one band.
func _pleats(origin: Vector3, turn: float, folds: int, radii: Array, colours: Array, glow: float) -> void:
	for i in folds:
		var a := Vector3.LEFT.rotated(Vector3.BACK, turn * i / folds)
		var b := Vector3.LEFT.rotated(Vector3.BACK, turn * (i + 1) / folds)
		a.z = .12 if i % 2 == 0 else .012
		b.z = .012 if i % 2 == 0 else .12
		for band in colours.size():
			var colour: Color = colours[band]
			if i % 2 == 0:
				colour = colour.darkened(.094)
			var tint := _lamp(colour, glow)
			var p: Vector3 = origin + a * radii[band]
			var q: Vector3 = origin + b * radii[band]
			var s: Vector3 = origin + b * radii[band + 1]
			var t: Vector3 = origin + a * radii[band + 1]
			add_flat_quad(p, q, s, t, Vector3.BACK, tint)
			add_flat_quad(p, q, s, t, Vector3.FORWARD, tint)


func _pennant() -> void:
	_lathe(Vector3.ZERO, [[0, .223], [.093, .223], [.177, .131], [.246, .045]], BRASS)
	for i in range(-1, 2):
		var tip := Vector3(i * .713, 1.773 - abs(i) * .653, 0)
		var shade: Color = [RED, PEARL, BLUE][i + 1]
		_tube([Vector3.UP * .089, tip], .033, BRASS)
		_star(tip + Vector3.BACK * .065, .523, _lamp(shade, .57), .13)
		_star(tip + Vector3.BACK * .084, .312, _lamp(GOLD, .85))


# A paper rosette with two ribbons. The lit clock in the middle stands at twelve.
func _midnight() -> void:
	for side: int in [-1, 1]:
		_cutout(Vector3(0, -.33, .03 + .02 * side), [Vector2(side * .02, 0), Vector2(side * .19, -.02),
				Vector2(side * .29, -.33), Vector2(side * .2, -.28), Vector2(side * .13, -.36)],
				.02, _lamp(MINT if side > 0 else AMBER, .3))
	_pleats(Vector3.BACK * .05, TAU, 24, [.25, .4, .53], [AMBER, MINT], .34)
	_cutout(Vector3.BACK * .15, _round(.285, 24), .07, _lamp(PEARL, .4))
	for i in 12:
		var out := Vector3.UP.rotated(Vector3.BACK, TAU * i / 12)
		_lathe(out * .285 + Vector3.BACK * .155, [[-.04, 0], [0, .04], [.04, 0]], _lamp(GOLD), 6)
	# The long hand covers the short one. Only its two shoulders show.
	_cutout(Vector3.BACK * .172, [Vector2(-.022, -.09), Vector2(.022, -.09), Vector2(.022, .07), Vector2(.056, .12),
			Vector2(.018, .18), Vector2(0, .255), Vector2(-.018, .18), Vector2(-.056, .12), Vector2(-.022, .07)],
			.02, EDGE)
	_cutout(Vector3.BACK * .18, _round(.044, 10), .02, _lamp(AMBER, .5))


func _round(radius: float, sides: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in sides:
		points.append(Vector2.RIGHT.rotated(TAU * i / sides) * radius)
	return points


# One tall glass of something fizzy. The bubbles climb out of it on fine wires.
func _toast() -> void:
	var stem := _lamp(PEARL, .16)
	_lathe(Vector3.ZERO, [[0, .36], [.05, .36], [.1, .12], [.18, .045], [.66, .04], [.76, .09]], stem, 12)
	_lathe(Vector3.UP * .76, [[0, .09, _lamp(Color("ff8d12"), .18)], [.16, .24, _lamp(Color("ff9d18"), .22)],
			[.5, .33, _lamp(AMBER, .27)], [1.1, .34, _lamp(GOLD, .33)]], AMBER, 14)
	_lathe(Vector3.UP * 1.86, [[0, .34], [.24, .315]], _lamp(PEARL, .3), 14)
	var dice := RandomNumberGenerator.new()
	dice.seed = 18841    # this throw keeps the bubbles apart
	for i in 14:
		var out := Vector3.RIGHT.rotated(Vector3.UP, dice.randf() * TAU)
		var size := dice.randf_range(.045, .105)
		var at := out * .325 + Vector3.UP * dice.randf_range(1.06, 1.72)
		if i >= 7:
			at = out * dice.randf_range(.15, .4) + Vector3.UP * dice.randf_range(2.25, 2.85)
			_tube([Vector3.UP * 2.0 + out * .1, at], .01, BRASS, 4)
		_lathe(at, [[-size, 0], [-.7 * size, .7 * size], [0, size], [.7 * size, .7 * size], [size, 0]],
				_lamp([LIT_MINT, PEARL, GOLD][dice.randi() % 3]), 8)
