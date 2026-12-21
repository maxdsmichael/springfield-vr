# Fixed retail fittings. All shelf stock shares a small set of immutable surfaces.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const INK := Color("272039")
const CREAM := Color("fff0c4")
const SUN := Color("ffd445")
const RED := Color("cb313e")
const TEAL := Color("086968")
const BLUE := Color("215da3")
const PINK := Color("ff8ba2")
const ICE := Color("c7f1ed")
const LEAF := Color("689f39")
const PLUM := Color("673681")
const ORANGE := Color("ea672e")
const FOIL := Color("f9fff7")
const PACKS := [SUN, ORANGE, BLUE, PLUM, LEAF, RED, RED, LEAF, SUN, BLUE, ORANGE, BLUE, SUN, LEAF]
const GLASS := Color(.3, .75, .94, .22)
const STEEL := Color("858699")
const EGG := Color("f9d995")
const VIOLET := Color("605ca3")

var _b: Batch
var _origin: Vector3
var _labels: Batch


func setup(app: Node, lots: Array) -> void:
	for site: Dictionary in lots:
		if site.id != "kwik":
			continue
		var rect: Rect2 = site.rect
		_origin = Vector3(rect.position.x, site.floor, rect.end.y)
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.roughness = 0.86
		_b = Batch.new()
		_storefront()
		_loose_box(app.house.get_node("kwik/counter snack box"), paint)
		_hot_food()
		_checkout()
		var register := preload("res://town/grocer/register.gd").new()
		register.name = "Register"
		add_child(register)
		register.setup(app, site, _origin, paint)
		_dispenser()
		_news()
		_bakery()
		_b.bake(self, "Counter and window displays", paint, 56)
		_b = Batch.new()
		_cold_cases()
		_b.bake(self, "Cold wall", paint, 42)
		_b = Batch.new()
		_labels = Batch.new()
		_gondolas()
		_b.bake(self, "Aisle stock", paint, 29)
		# Batch has a 12 m return margin. Allow the lettering to wake at 10 m.
		_labels.bake(self, "Shelf labels", paint, 22)
		_labels = null
		_b = null
		return


func _at(x: float, north: float, up: float, face := Vector3.BACK) -> void:
	_b.frame = Transform3D(Basis(Vector3.UP.cross(face), Vector3.UP, face), _origin + Vector3(x, up, -north))


func _type(words: String, x: float, y: float, z: float, width: float, height: float, ink: Color) -> void:
	_b.lettering(words, Vector3(x, y, z), width, height, ink)


func _seal(x: float, y: float, depth: float, radius: float, ink: Color, burst := false) -> void:
	var center := Vector3(x, y, depth)
	var count := 24 if burst else 16
	var last := center + Vector3.RIGHT * radius
	for i in range(1, count + 1):
		var angle := TAU * i / count
		var r := radius * (0.77 if burst and i % 2 == 1 else 1.0)
		var point := center + Vector3(cos(angle), sin(angle), 0) * r
		_b.face(center, last, point, ink)
		last = point


# Tapered sections keep bottle shoulders, feet, cup rims and lids legible
# in stereo. Only the top and bottom of each stack need end caps.
func _lathe(at: Vector3, profile: Array, colors: Array, sides := 10) -> void:
	for i in sides:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / sides)
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / sides)
		var u: Vector2 = profile[0]
		var bottom := at + Vector3.UP * u.y
		_b.face(bottom, bottom + b * u.x, bottom + a * u.x, colors[0])
		for j in range(1, profile.size()):
			var v: Vector2 = profile[j]
			var top := at + Vector3.UP * v.y
			var color: Color = colors[j - 1]
			_b.face(bottom + a * u.x, bottom + b * u.x, top + b * v.x, color, top + a * v.x)
			if j == profile.size() - 1:
				_b.face(top, top + a * v.x, top + b * v.x, color)
			u = v
			bottom = top


func _storefront() -> void:
	# Seen through the entry from the aisle, with its two ends below the till.
	_at(7, .95, .011, Vector3.FORWARD)
	_b.frame.basis *= Basis(Vector3.RIGHT, -PI * .5)
	_b.panel(0, 0, 0, 1.164, 1.869, INK)
	_b.panel(0, 0, .002, 1.067, 1.754, Color("233350"))
	_type("WELCOME", 0, 0, .005, .96, .21, ICE)
	_at(11.45, 9.181, 0)
	_b.box(Vector3(0, 1.184, .002), Vector3(.52, .205, .014), INK)
	_type("KEEP OUT", 0, 1.184, .013, .435, .112, FOIL)
	for i in [-1, 0, 1]:
		_b.panel(i * .093, 1.64, .003, .009, .384, STEEL)
		_b.panel(0, 1.64 + i * .093, .005, .384, .009, STEEL)
	# Slim overhead fluorescent diffusers. The room owns the light switches.
	for x in [2.02, 4.48, 7.05, 9.31, 11.78]:
		for n in [1.86, 4.65, 7.55]:
			_at(x, n, 3.437)
			_b.box(Vector3.ZERO, Vector3(.284, .106, 2.08), STEEL)
			_b.box(Vector3(0, -.071, 0), Vector3(.247, .046, 2.036), FOIL)
			_b.box(Vector3(0, -.096, 0), Vector3(.018, .009, 2.04), ICE)


func _checkout() -> void:
	# +X in this frame points towards the front doors.
	_at(8.8, 2.375, 0, Vector3.LEFT)
	_b.box(Vector3(0, .848, .006), Vector3(3.74, .04, .02), INK)
	_b.box(Vector3(0, .89, .05), Vector3(3.809, .058, .037), EGG)
	_b.box(Vector3(.463, .53, .012), Vector3(.674, .498, .014), FOIL)
	_type("NO", .464, .683, .024, .282, .134, BLUE)
	for i in 3:
		_seal(.225, .568 - i * .097, .025, .014, BLUE)
		_type(["CHECKS", "CREDIT CARDS", "FOOD STAMPS"][i], .494, .568 - i * .097, .025, .439, .064, BLUE)
	# Candy bars in individual sleeves, plus empty slots.
	for j in 3:
		var h := .22 + .188 * j
		_b.box(Vector3(-.757, h, .094), Vector3(1.26, .044, .187), INK)
		for i in 11:
			if i == 3 and j > 0:
				continue
			var x := -1.283 + i * .105
			var tint: Color = [RED, PLUM, BLUE, ORANGE][(i / 3 + j) % 4]
			var height := .105 + .009 * ((i + j) % 4)
			_b.box(Vector3(x, h + .022 + height * .5, .099), Vector3(.094, height, .077), tint)
			_b.panel(x, h + .093, .141, .079, .036, SUN)
			_b.panel(x, h + .09, .144, .047, .018, INK)
		_b.box(Vector3(-.757, h + .025, .183), Vector3(1.242, .032, .018), EGG)
	# Rubber mat inset beside the register.
	_at(9.12, 2.476, .923, Vector3.LEFT)
	_b.frame.basis *= Basis(Vector3.RIGHT, -PI * .5)
	_b.panel(0, .065, 0, .414, .551, Color("847964"))
	_b.panel(0, .065, .001, .39, .51, Color("B9A787"))
	_type("CASH", 0, .059, .002, .324, .113, INK)
	_at(9.03, 2.056, 1.087, Vector3.LEFT)
	_b.panel(0, .023, .004, .276, .095, INK)
	_b.panel(0, .031, .008, .212, .035, CREAM)
	_at(8.897, 3.568, .922, Vector3.LEFT)
	_lathe(Vector3.ZERO, [Vector2(.07, 0), Vector2(.071, .013), Vector2(.071, .178), Vector2(.074, .19)], [STEEL, PINK, STEEL], 16)
	_type("GIVE", 0, .102, .075, .113, .054, INK)
	_b.box(Vector3(0, .191, 0), Vector3(.077, .003, .012), INK)
	# The pink bargain card stands on the small table by the door.
	_at(8.368, 1.224, .737, Vector3.LEFT)
	_b.box(Vector3(0, .232, 0), Vector3(.046, .464, .034), Color("9B5D39"))
	_b.box(Vector3(0, .553, 0), Vector3(.72, .391, .03), PLUM)
	_b.box(Vector3(0, .553, .019), Vector3(.7, .371, .017), PINK)
	var saved := _b.frame
	_b.frame.basis.x *= 1.79
	_seal(0, .566, .033, .183, CREAM, true)
	_b.frame = saved
	_type("BARGAIN", 0, .621, .036, .455, .084, INK)
	_type("TABLE", 0, .52, .036, .365, .082, INK)
	_type("ANY ITEM 10c", 0, .408, .037, .413, .039, PLUM)
	for i in 3:
		_lathe(Vector3(-.366, 0, -.196 + .146 * i), [Vector2(.061, 0), Vector2(.063, .13), Vector2(.063, .145)], [PACKS[i], STEEL])


func _dispenser() -> void:
	_at(11.686, 3.57, .9, Vector3.LEFT)
	_b.box(Vector3(0, .672, -.199), Vector3(.891, .057, .475), VIOLET)
	_b.box(Vector3(0, .295, .003), Vector3(.831, .023, .042), VIOLET)
	for i in 2:
		var x := -.215 + i * .43
		_seal(x, .446, .01, .142, INK)
		_seal(x, .446, .016, .13, RED if i else PLUM)
		_seal(x - .037, .498, .02, .036, PINK if i else VIOLET.lightened(.35))
		_b.box(Vector3(x, .598, .01), Vector3(.202, .057, .018), VIOLET)
		_type("CHERRY" if i else "GRAPE", x, .598, .024, .167, .041, FOIL)
		_b.box(Vector3(x, .218, .048), Vector3(.083, .095, .118), INK)
	# A broad striped paper cup above the twin barrels. All rings share edges.
	var center := Vector3(0, .701, -.204)
	_lathe(center, [Vector2(.181, 0), Vector2(.196, .1), Vector2(.222, .277), Vector2(.238, .395),
		Vector2(.254, .4), Vector2(.254, .429), Vector2(.218, .433), Vector2(.196, .487),
		Vector2(.139, .546), Vector2(.064, .57)], [FOIL, LEAF, FOIL, FOIL, FOIL, PINK, PINK, PINK.lightened(.1), PINK.lightened(.18)], 24)
	var upright := _b.frame
	_b.frame = upright.translated_local(center + Vector3(.033, .546, 0)).rotated_local(Vector3.BACK, -.292)
	_lathe(Vector3.ZERO, [Vector2(.023, 0), Vector2(.023, .297)], [RED])
	_b.frame = upright
	_b.box(Vector3(0, .696, .032), Vector3(.579, .096, .043), VIOLET)
	_type("SQUISHEE", 0, .696, .057, .476, .067, FOIL)
	for i in 5:
		_b.box(Vector3(-.423, .163 + i * .035, -.164), Vector3(.012, .017, .218), INK)
	_at(11.566, 2.68, .9, Vector3.LEFT)
	_b.box(Vector3(0, .382, .019), Vector3(.294, .022, .018), INK)
	_b.box(Vector3(0, .289, -.077), Vector3(.188, .109, .179), Color("4D303B"))
	_b.box(Vector3(.103, .153, -.097), Vector3(.047, .1, .043), INK)
	_type("COFFEE", 0, .462, .02, .237, .052, CREAM)
	for j in 2:
		_at(12.46, 1.855 + j * 1.31, 0, Vector3.LEFT)
		_b.panel(0, 1.21, .006, 1.196, 1.97, INK)
		_b.panel(.163, 1.23, .014, .813, 1.802, TEAL if j else Color("CB2E28"))
		_seal(.165, 1.525, .018, .367, LEAF if j else ORANGE, true)
		_type("NUKE" if j else "BUZZ", .165, 1.495, .024, .722, .34, FOIL)
		_type("COLA", .161, 1.18, .027, .539, .134, SUN)
		for k in 5:
			_b.box(Vector3(-.401, 1.504 - k * .126, .018), Vector3(.192, .095, .045), PACKS[k])
		_b.box(Vector3(.11, .462, .053), Vector3(.68, .198, .092), INK)

func _news() -> void:
	# The magazine stand faces into the store. The opposite bin holds wrapped sandwiches.
	for j in 2:
		var start := 9.27 if j == 0 else 5.673
		var count := 5 if j == 0 else 8
		for row in 2:
			var h := .753 if row else .483
			var n := .359 if row else .561
			for i in count:
				if j == 1 and not row and i >= 4:
					continue
				_at(start - i * .256, n, h, Vector3.FORWARD)
				var tint: Color = PACKS[(i * 5 + row) % 14]
				_b.frame = _b.frame.rotated_local(Vector3.RIGHT, -.23)
				_b.box(Vector3(0, .128, 0), Vector3(.235, .257, .078), EGG if j else tint)
				if j == 0:
					_b.panel(0, .193, .043, .202, .051, SUN)
					_seal(.02, .089, .044, .067, CREAM, true)
					_type(["ZAP!", "SPORTS", "DIRT", "GOSSIP", "RADIO"][i], 0, .194, .048, .178, .044, INK)
				else:
					_b.box(Vector3(0, .121, 0), Vector3(.239, .097, .083), CREAM)
					_b.panel(0, .121, .046, .108, .052, LEAF if i % 3 else RED)
			_at(8.737 if j == 0 else 4.73, n + .061, h, Vector3.FORWARD)
			_b.box(Vector3(0, .031, .002), Vector3(1.351 if j == 0 else 2.18, .073, .016), ORANGE)


func _bakery() -> void:
	_at(12.60, 6.355, 0, Vector3.LEFT)
	for sign_x in [-1.214, 1.214]:
		_b.box(Vector3(sign_x, 1.175, -.592), Vector3(.064, .99, 1.167), VIOLET)
	_b.panel(0, 1.75, .003, 2.396, .139, SUN)
	_type("FRESH DONUTS", 0, 1.75, .008, 1.568, .116, RED)
	for row in 3:
		var h := .693 + row * .303
		var d := -.11 - .22 * row
		_b.box(Vector3(0, h, d - .367), Vector3(2.356, .026, .799), STEEL)
		_b.box(Vector3(0, h + .016, d + .033), Vector3(2.348, .038, .02), EGG)
		for k in 2:
			for i in 12:
				if (i * 9 + row * 5 + k) % 13 == 0:
					continue
				var icing: Color = [PINK, Color("67332B"), CREAM][(row + i / 4) % 3]
				_donut(Vector3((i - 5.5) * .184, h + .05, d - .093 - .177 * k), icing)


func _donut(center: Vector3, icing: Color) -> void:
	var ring := [Vector2(.023, .014), Vector2(.046, .037), Vector2(.072, .028),
			Vector2(.079, -.009), Vector2(.064, -.036), Vector2(.026, -.022)]
	for i in 10:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / 10)
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / 10)
		for j in ring.size():
			var u: Vector2 = ring[j]
			var v: Vector2 = ring[(j + 1) % ring.size()]
			var y := center + Vector3.UP * u.y
			var z := center + Vector3.UP * v.y
			_b.face(y + a * u.x, z + a * v.x, z + b * v.x,
					icing if j <= 2 else Color("C77635"), y + b * u.x)


func _bottle(base: Vector3, tint: Color, label: Color) -> void:
	_lathe(base, [Vector2(.056, 0), Vector2(.062, .031), Vector2(.061, .067),
			Vector2(.061, .184), Vector2(.061, .22), Vector2(.027, .266),
			Vector2(.021, .307), Vector2(.026, .309), Vector2(.026, .334)],
			[tint.darkened(.25), tint, label, tint, tint, tint.lightened(.17), label, label], 8)
	_b.panel(base.x, base.y + .125, base.z + .063, .046, .043, CREAM)


func _cold_cases() -> void:
	# Leave the live cooler cans and crate at the front of the refrigerated shelves.
	_at(.862, 3.2, 0, Vector3.RIGHT)
	for row in 3:
		var height: float = [.422, .962, 1.482][row]
		for i in 19:
			var x := (i - 9) * .164
			if row > 0 and i < 10:
				_bottle(Vector3(x, height, -.412), TEAL if row == 1 else PLUM, SUN if row == 1 else PINK)
			else:
				var tint: Color = BLUE if i < 15 else RED
				_b.box(Vector3(x, height + .145, -.427), Vector3(.142, .29, .137), CREAM)
				_b.box(Vector3(x, height + .308, -.427), Vector3(.123, .036, .086), tint)
				_b.panel(x, height + .162, -.355, .143, .122, tint)
				_b.panel(x, height + .169, -.351, .092, .038, FOIL)
		for i in 5:
			_b.panel((i - 2) * .615, height - .024, .003, .141, .043, SUN)
	_b.panel(0, 2.13, .083, 3.334, .176, Color("425788"))
	_type("ICE COLD", 0, 2.13, .088, 1.396, .137, ICE)
	# Repeated glass-door cases with actual bottle rows and inlaid handles.
	for side in 2:
		var count := 3 if side == 0 else 5
		var width := 1.21 if side == 0 else 1.166
		var top := 2.12 if side == 0 else 2.28
		var bottom := .24 if side == 0 else .21
		for j in count:
			if side == 0:
				_at(.912, 5.74 + j * width, 0, Vector3.RIGHT)
			else:
				_at(4.01 + (j + .5) * width, 8.559, 0)
			var h := (top - bottom) * .5
			var half := width * .5
			for sign_x in [-1, 1]:
				_b.box(Vector3(sign_x * (half - .026), bottom + h, .023), Vector3(.049, h * 2, .035), STEEL)
				_b.box(Vector3(sign_x * (half - .061), bottom + h, .028), Vector3(.021, h * 2, .036), INK)
			_b.box(Vector3(half - .096, 1.156, .097), Vector3(.038, .597, .046), INK)
			for y in [.892, 1.42]:
				_b.box(Vector3(half - .067, y, .062), Vector3(.091, .035, .056), STEEL)
			for r in 5:
				var level := bottom + .015 + r * (top - bottom) * .2
				_b.box(Vector3(0, level, -.227), Vector3(width - .074, .023, .368), STEEL)
				_b.panel(0, level, -.04, width - .082, .022, FOIL)
				var k := (3 * j + r * 2 + 4 * side) % 14
				for i in 7:
					if (i * 2 + j * 7 + r * 3) % 17 == 3:
						continue
					var ink: Color = [Color("52303B"), TEAL, Color("935025"), BLUE][(k + i / 4) % 4]
					_bottle(Vector3((i - 3) * .143, level + .013, -.164), ink, PACKS[(k + i / 4) % PACKS.size()])
	_at(6.925, 8.53, 0)
	_b.panel(0, 2.37, .005, 5.802, .149, INK)
	for i in 5:
		_type(["DAIRY", "SODA", "COLA", "BEER", "JUICE"][i], (i - 2) * 1.166, 2.37, .011, .68, .108, ICE)
	# Transparent sheets are batched separately so they do not obscure other stock.
	var opaque := _b
	_b = Batch.new()
	_at(6.925, 8.552, 1.245)
	_b.panel(0, 0, 0, 5.834, 2.07, FOIL)
	_at(.918, 6.95, 1.18, Vector3.RIGHT)
	_b.panel(0, 0, 0, 3.696, 1.88, FOIL)
	_at(12.62, 6.355, 1.175, Vector3.LEFT)
	_b.panel(0, 0, 0, 2.388, .988, FOIL)
	var tint := StandardMaterial3D.new()
	tint.albedo_color = GLASS
	tint.roughness = .31
	tint.metallic_specular = .08
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_b.bake(self, "Refrigerated glass", tint, 42)
	_b = opaque


# Reserve gaps around the loose items. A stacked group never covers a hand target.
func _reserved(row: int, side: int, tier: int, n: float) -> bool:
	if row == 0 and side < 0:
		return (tier == 0 and absf(n - 6.6) < .46) or (tier == 1 and absf(n - 3.48) < .49) or (tier == 2 and absf(n - 4.67) < .45)
	if row == 0:
		return tier == 1 and absf(n - 3.2) < .39
	if side < 0:
		return tier == 1 and absf(n - 3.35) < .32
	return (tier == 0 and absf(n - 6.2) < .48) or (tier == 1 and absf(n - 4.75) < .36)


func _gondolas() -> void:
	const FOOD := ["BEANS","FLAKES","POP","CHIPS","SOUP","CORN","OATS",
			"COLA","PEAS","FUDGE","SALTS","MINT","JUICE","POPS"]
	const PRICES := ["59c","99c","35c","49c","89c","59c","79c",
			"89c","35c","99c","69c","49c","79c","99c"]
	for j in 2:
		var center := 5.45 if j == 0 else 3.02
		for side: int in [-1, 1]:
			for r in 3:
				var level := .16 + r * .42
				_at(center + side * (.40 - r * .02), 5, level, Vector3.RIGHT * side)
				_labels.frame = _b.frame
				_b.panel(0, -.019, .004, 4.866, .032, EGG)
				for i in 24:
					var along := (i - 11.5) * .202
					if _reserved(j, side, r, 5 + side * along) or (i + j * 7 + r * 9) % 23 == 2:
						continue
					var k := (i / 4 + r * 5 + j * 2 + (3 if side == 1 else 0)) % 14
					var color: Color = PACKS[k]
					var depth := .014 + ((i * 7 + j) % 6) * .01
					if k % 5 == 2:
						_bottle(Vector3(along, 0, -.092 - depth), TEAL, color)
						_labels.lettering(FOOD[k], Vector3(along,.125,-.027-depth), .043, .018, INK)
					elif k % 4 == 0:
						_lathe(Vector3(along, 0, -.1 - depth), [Vector2(.082, 0), Vector2(.082, .02),
								Vector2(.079, .202), Vector2(.081, .216)], [STEEL, color, STEEL])
						_b.panel(along, .115, -.017 - depth, .088, .042, CREAM)
						_labels.lettering(FOOD[k], Vector3(along,.115,-.015-depth), .078, .021, INK)
					else:
						var h := .205 + .028 * (k % 5)
						_b.box(Vector3(along, h * .5, -.109 - depth), Vector3(.185, h, .218), color)
						_b.panel(along, h * .69, .004 - depth, .164, h * .286, CREAM)
						_labels.lettering(FOOD[k], Vector3(along,h*.69,.006-depth), .141, .042, color.darkened(.58))
						_seal(along, h * .293, .008 - depth, .052, SUN if k % 2 else TEAL, k % 3 == 0)
						# Printed motifs are inset from the seal, keeping the box edges legible.
						var y := h * .293
						if k % 2 == 0:
							for n in 3:
								_labels.panel(along+(n-1)*.017, y, .01-depth, .009, .032+.009*(n%2), CREAM)
						else:
							_labels.panel(along, y-.006, .01-depth, .055, .019, RED)
							_labels.panel(along, y+.004, .012-depth, .064, .008, CREAM)
							_labels.panel(along, y+.017, .012-depth, .028, .008, INK)
					if i % 4 == 1:
						_b.panel(along, -.022, .007, .137, .051, SUN)
						_labels.lettering(PRICES[k], Vector3(along,-.021,.009), .096, .031, INK)
		_at(center, 2.5, 0)
		_b.panel(0, .727, .006, .741, 1.285, ORANGE)
		_b.panel(0, .766, .012, .688, 1.011, BLUE if j else PLUM)
		_seal(0, .787, .016, .309, SUN, true)
		_type("CHIPS" if j else "CEREAL", 0, .86, .021, .469, .088, INK)
		_type("49c" if j else "99c", 0, .71, .021, .302, .145, RED)


# Printing lives on the moving mesh, so it stays with a box you pick up.
func _loose_box(carton: MeshInstance3D, paint: Material) -> void:
	var original := _b
	_b = Batch.new()
	var bounds := carton.get_aabb()
	for side in 4:
		var normal := Vector3.BACK.rotated(Vector3.UP, PI * .5 * side)
		var extent := bounds.size.z if side % 2 else bounds.size.x
		var depth := bounds.size.x if side % 2 else bounds.size.z
		_b.frame = Transform3D(Basis(Vector3.UP, PI * .5 * side), bounds.get_center() + normal * depth * .5)
		_b.panel(0, 0, .001, extent - .012, .193, ORANGE)
		_b.panel(0, .046, .002, extent - .013, .062, RED)
		_type("CHIPS", 0, .045, .003, extent - .031, .039, FOIL)
		_seal(0, -.037, .003, .044, CREAM, true)
		_seal(.011, -.04, .004, .022, SUN)
		_b.panel(-.012, -.031, .005, .031, .009, EGG)
	_b.bake(carton, "Carton printing", paint, 24)
	_b = original


func _hot_food() -> void:
	# Roller grill on the window leg of the counter. Clear beneath the glass cover.
	_at(10.414, .672, .921, Vector3.FORWARD)
	_b.box(Vector3(0, .063, -.208), Vector3(.856, .126, .407), INK)
	_b.box(Vector3(0, .076, .004), Vector3(.82, .088, .019), STEEL)
	for x in [-.373, .373]:
		_b.box(Vector3(x, .28, -.19), Vector3(.041, .342, .376), RED)
		_seal(x, .075, .019, .026, INK)
		_seal(x + .004, .078, .022, .015, SUN)
	for i in 10:
		var saved := _b.frame
		_b.frame = saved.translated_local(Vector3((i - 4.5) * .067, .141, -.365)).rotated_local(Vector3.RIGHT, PI * .5)
		_lathe(Vector3.ZERO, [Vector2(.021, 0), Vector2(.021, .32)], [STEEL])
		if i in [0, 1, 2, 4, 7]:
			_lathe(Vector3(.033, .021, -.034), [Vector2(.011, 0), Vector2(.025, .02),
					Vector2(.025, .237), Vector2(.011, .26)], [ORANGE, Color("B44424"), ORANGE])
		_b.frame = saved
	_b.box(Vector3(0, .45, -.197), Vector3(.879, .099, .422), RED)
	_type("HOT DOGS", 0, .45, .021, .615, .071, EGG)
	# Yellow napkin box with a single folded napkin.
	_b.box(Vector3(-.645, .094, -.228), Vector3(.182, .188, .182), EGG)
	_b.panel(-.645, .108, -.132, .134, .086, INK)
	_b.box(Vector3(-.644, .079, -.119), Vector3(.088, .091, .022), FOIL)
	_at(9.035, 2.049, 1.235, Vector3.LEFT)
	_b.panel(0, .048, -.007, .152, .054, INK)
	_type(" 1.99", 0, .05, -.004, .102, .028, LEAF)
	# Counter pies and chilled sandwiches are advertised on the backs of the racks.
	for i in 2:
		_at(4.73 if i == 0 else 8.735, .116, .52)
		var w := 2.053 if i == 0 else 1.268
		_b.panel(0, 0, .004, w, .864, EGG)
		_b.panel(0, 0, .009, w - .061, .811, RED if i == 0 else TEAL)
		_type("LUNCH" if i == 0 else "DAILY NEWS", 0, .178, .013, w - .189, .237, CREAM)
		_type("ANY SUB   99c" if i == 0 else "25c", 0, -.139, .013, w - .201, .196, SUN)
	# Short stacks of returnable cartons occupy the spare bays of the back racks.
	for x: float in [2.85, 12.8]:
		for r in 4:
			var y: float = [.151, .636, 1.111, 1.586][r]
			var right := r % 2 == 0
			_at(x + (.339 if right else -.378), 8.992, y)
			var height := .214 if r == 3 else .305
			_b.box(Vector3(0, height * .5, 0), Vector3(.624, height, .315), Color("B7834B"))
			_b.box(Vector3(0, height * .5, 0), Vector3(.076, height + .002, .32), EGG)
			_b.panel(-.163, height * .55, .164, .21, .116, CREAM)
			_type("12 PK", -.163, height * .55, .168, .143, .057, INK)
