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
const STEEL := Color("858699")
const EGG := Color("f9d995")
const VIOLET := Color("605ca3")

var _b: Batch
var _origin: Vector3
var _labels: Batch


func setup(app: Node, lots: Array) -> void:
	var goods := preload("res://town/grocer/goods.gd").new()
	goods.name = "Market goods"
	add_child(goods)
	goods.setup(lots[app.index["E3-s2"]], app.shells.paint)
	app.house.tidying.connect(goods.tidied, CONNECT_DEFERRED)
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
		var hum := preload("res://town/grocer/hum.gd").new()
		hum.name = "Hum"
		add_child(hum)
		hum.setup(app, site, _origin)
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
		_small_goods()
		_snacks()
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
# One flat facet faces local +Z, so a label lies on it instead of standing off.
func _lathe(at: Vector3, profile: Array, colors: Array, sides := 10) -> void:
	for i in sides:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * (i - .5) / sides)
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i + .5) / sides)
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
	# Fine suspended-ceiling seams match the long light boxes.
	_at(7,4.61,3.453)
	for i in 14:
		_b.box(Vector3(i-.5-6.,0,0),Vector3(.014,.009,9.16),Color("b6a3a3"))
	for i in 9:
		_b.box(Vector3(0,.003,i-4),Vector3(13.96,.01,.016),Color("b6a3a3"))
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
	for x: float in [-1.396, -.118]:
		_b.box(Vector3(x, .47, .1), Vector3(.018, .584, .2), INK)
	# Rubber mat inset beside the register.
	_at(9.12, 2.476, .923, Vector3.LEFT)
	_b.frame.basis *= Basis(Vector3.RIGHT, -PI * .5)
	_b.panel(0, .065, 0, .414, .551, TEAL)
	_b.panel(0, .065, .001, .39, .51, EGG)
	_type("CASH", 0, .059, .002, .366, .147, TEAL)
	_at(9.03, 2.056, 1.087, Vector3.LEFT)
	_b.panel(0, .023, .004, .276, .095, INK)
	_b.panel(0, .031, .008, .212, .035, CREAM)
	_at(8.897, 3.568, .922, Vector3.LEFT)
	_lathe(Vector3.ZERO, [Vector2(.07, 0), Vector2(.071, .013), Vector2(.071, .178), Vector2(.074, .19)], [STEEL, PINK, STEEL], 16)
	var tin := _b.frame
	for i in 4:
		_b.frame = tin.rotated_local(Vector3.UP, (i - 1.5) * .37)
		_type("GIVE"[i], 0, .102, .0735, .03, .038, INK)
	_b.frame = tin
	_b.box(Vector3(0, .191, 0), Vector3(.077, .003, .012), INK)
	# The pink bargain card stands on the small table by the door.
	_at(8.368, 1.0, .737, Vector3.LEFT)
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
		_lathe(Vector3(-.24, 0, -.196 + .146 * i), [Vector2(.061, 0), Vector2(.063, .13), Vector2(.063, .145)], [PACKS[i], STEEL])


func _dispenser() -> void:
	# The drinks island stands on the shop floor, north of the till, for customers.
	_at(9.006, 5.85, .9, Vector3.LEFT)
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
		for side in [-1, 1]:
			_b.box(Vector3(side * .423, .163 + i * .035, -.164), Vector3(.012, .017, .218), INK)
		# The back shows from the beer aisle.
		_b.box(Vector3(0, .37 + i * .045, -.404), Vector3(.52, .02, .012), INK)
	_at(8.964, 6.62, .9, Vector3.LEFT)
	_b.box(Vector3(0, .43, .004), Vector3(.342, .016, .012), INK)
	_b.box(Vector3(0, .345, -.13), Vector3(.17, .15, .15), Color("4D303B"))
	_b.box(Vector3(0, .245, -.13), Vector3(.05, .05, .05), INK)
	_b.box(Vector3(.1, .13, -.13), Vector3(.05, .1, .03), INK)
	_type("COFFEE", 0, .466, .004, .237, .046, CREAM)
	for j in 2:
		_at(13.09, 3.055 + j * 1.31, 0, Vector3.LEFT)
		_b.panel(0, 1.21, .006, 1.196, 1.97, INK)
		_b.panel(.163, 1.23, .014, .813, 1.802, TEAL if j else Color("CB2E28"))
		_seal(.165, 1.525, .018, .367, LEAF if j else ORANGE, true)
		_type("NUKE" if j else "BUZZ", .163, 1.495, .024, .66, .32, FOIL)
		_type("COLA", .161, 1.18, .027, .539, .134, SUN)
		for k in 5:
			_b.box(Vector3(-.401, 1.504 - k * .126, .018), Vector3(.192, .095, .045), PACKS[k])
		_b.box(Vector3(.11, .462, .053), Vector3(.68, .198, .092), INK)
		_b.box(Vector3(-.401, .822, .016), Vector3(.13, .15, .02), STEEL)
		_b.box(Vector3(-.401, .85, .028), Vector3(.012, .052, .006), INK)
		_b.box(Vector3(-.401, .776, .028), Vector3(.07, .026, .006), INK)


func _news() -> void:
	# Both bins stand under the west window and face into the store.
	for j in 2:
		var center := 3.32 if j == 0 else 4.93
		var count := 5 if j == 0 else 7
		for row in 2:
			var h := .753 if row else .483
			var n := .359 if row else .561
			for i in count:
				if j == 1 and not row and i >= 4:
					continue
				_at(center + (count * .5 - .5 - i) * .256, n, h, Vector3.FORWARD)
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
			_at(center, n + .061, h, Vector3.FORWARD)
			_b.box(Vector3(0, .031, .002), Vector3(1.32 if j == 0 else 1.82, .073, .016), ORANGE)


func _bakery() -> void:
	# The narrow end is seen from the aisle. The long side faces out through
	# the shop window, so let the front row of each tray show between the posts.
	_at(10.30, .60, 0, Vector3.LEFT)
	for side: float in [-1,1]:
		_b.box(Vector3(.329*side,1.054,-1.016),Vector3(.041,.736,.04),VIOLET)
		var saved := _b.frame
		_b.frame = saved.translated_local(Vector3(side*.333,1.045,-.136)).rotated_local(Vector3.RIGHT,-.304)
		_b.box(Vector3.ZERO,Vector3(.032,.779,.032),VIOLET)
		_b.frame = saved
	# The hot dog case hides this end, so the name is on the clerk's side.
	_b.panel(0,1.455,.004,.692,.088,PINK)
	for row in 3:
		var h := .695+row*.241
		var z := -.047-.087*row
		_b.box(Vector3(0,h,(z-1.039)/2),Vector3(.633,.024,z+1.039),STEEL)
		_b.box(Vector3(0,h+.013,z),Vector3(.633,.036,.02),EGG)
		for k in 4:
			for i in 3:
				if (k==2 and row==1 and i==1) or (row==2 and k==3):
					continue
				var center := Vector3((i-1)*.196,h+.051,z-.109-.194*k)
				var glaze: Color = [PINK, Color("67332B"), CREAM][(row+k)%3]
				_donut(center,glaze)
				for j in 7:
					var angle := j*TAU/7+i*.4+k*.17
					var crumb := center+Vector3(.054*sin(angle),.036,.054*cos(angle))
					_b.box(crumb,Vector3(.008,.008,.016),PACKS[(j+i)%PACKS.size()])
	_at(10.85,.95,0,Vector3.FORWARD)
	_b.panel(0,1.455,.006,1.09,.09,PINK)
	_type("DONUTS",0,1.455,.011,.57,.072,INK)
	_at(10.85,.25,0)
	_b.panel(0,1.455,.006,1.09,.09,PINK)
	_type("FRESH DONUTS",0,1.455,.011,.904,.072,INK)
	# A crooked card with marker pen lettering on a wire holder.
	_at(10.865,.61,1.5,Vector3.LEFT)
	_b.box(Vector3(0,.149,0),Vector3(.019,.298,.018),STEEL)
	_b.frame = _b.frame.translated_local(Vector3(0,.346,0)).rotated_local(Vector3.BACK,-.097)
	_b.box(Vector3.ZERO,Vector3(.52,.24,.019),PLUM)
	_b.box(Vector3(0,0,.011),Vector3(.502,.221,.009),PINK)
	_type("DONUTS",0,-.03,.019,.456,.097,INK)
	_type("2 FOR 1",0,.065,.019,.273,.05,PLUM)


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
	_b.panel(base.x, base.y + .125, base.z + .0575, .045, .043, CREAM)


func _cold_cases() -> void:
	# Leave the live cooler cans and crate at the front of the refrigerated shelves.
	_at(.862, 3.2, 0, Vector3.RIGHT)
	for row in 3:
		var height: float = [.422, .962, 1.482][row]
		for i in 19:
			var x := (i - 9) * .164
			if row == 0 and i in [3, 4, 5]:
				continue  # the loose bottle crate stands here
			if row > 0 and i < 10:
				_bottle(Vector3(x, height, -.412), TEAL if row == 1 else PLUM, SUN if row == 1 else PINK)
			else:
				var tint: Color = BLUE if i < 15 else RED
				_b.box(Vector3(x, height + .145, -.427), Vector3(.142, .29, .137), CREAM)
				_b.box(Vector3(x, height + .308, -.427), Vector3(.123, .036, .086), tint)
				_b.panel(x, height + .162, -.355, .143, .122, tint)
				_b.panel(x, height + .169, -.351, .092, .038, FOIL)
		for i in 5:
			_b.panel((i - 2) * .615, height - .021, -.02 if row == 0 else -.06, .141, .036, SUN)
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
	_at(10.30,.60,0,Vector3.LEFT)
	var a := Vector3(-.327,.695,-.014)
	var c := Vector3(.327,1.41,-.241)
	_b.face(a,Vector3(-a.x,a.y,a.z),c,FOIL,Vector3(-c.x,c.y,c.z))
	for side: int in [-1,1]:
		var x := side*.332
		_b.face(Vector3(x,.697,-1.033), Vector3(x,.697,a.z), Vector3(x,c.y,c.z),
				FOIL,Vector3(x,c.y,-1.033))
	_at(9.9,.47,.92)
	_b.panel(0,.369,.198,.573,.411,FOIL)
	_b.panel(0,.369,-.194,.573,.411,FOIL)
	var tint := StandardMaterial3D.new()
	tint.albedo_color = Color(.52,.82,.98,.145)
	tint.cull_mode = BaseMaterial3D.CULL_DISABLED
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
						_labels.lettering(FOOD[k], Vector3(along,.125,-.033-depth), .04, .018, INK)
					elif k % 4 == 0:
						# The paper band goes right round the can.
						_lathe(Vector3(along, 0, -.1 - depth), [Vector2(.082, 0), Vector2(.082, .02),
								Vector2(.08, .078), Vector2(.08, .148), Vector2(.079, .202), Vector2(.081, .216)],
								[STEEL, color, CREAM, color, STEEL], 8)
						_labels.lettering(FOOD[k], Vector3(along,.113,-.0245-depth), .056, .024, INK)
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
		for north in 2:
			_at(center, 7.5 if north else 2.5, 0, Vector3.FORWARD if north else Vector3.BACK)
			_b.panel(0, .727, .006, .741, 1.285, ORANGE)
			_b.panel(0, .766, .012, .688, 1.011, BLUE if j else PLUM)
			_seal(0, .787, .016, .309, SUN, true)
			_type("CHIPS" if j else "CEREAL", 0, .86, .021, .469, .088, INK)
			_type("49c" if j else "99c", 0, .71, .021, .302, .145, RED)


# Small goods on the shelves behind the till. They face the clerk.
func _small_goods() -> void:
	const NAMES := ["FILM", "TAPE", "ASPIRIN", "COMBS", "GLUE", "MINTS", "CELLS", "PENS", "SOAP", "GUM"]
	for r in 3:
		_at(11.54, 2.59, [.9, 1.225, 1.485][r], Vector3.LEFT)
		_labels.frame = _b.frame
		if r > 0:
			_b.panel(0, -.0125, .023, 3.17, .021, EGG)
		for i in 22:
			if (i * 5 + r * 3) % 11 == 4:
				continue
			var k := (i / 2 + r * 3) % 10
			var along := (i - 10.5) * .142
			var h: float = [.152, .118, .136, .104][k % 4] * (1.3 if r == 0 else 1.0)
			var z := -.075 - .008 * ((i * 3 + r) % 3)
			_b.box(Vector3(along, h * .5, z), Vector3(.124, h, .1), PACKS[k])
			_b.panel(along, h * .6, z + .052, .108, h * .34, CREAM)
			_labels.lettering(NAMES[k], Vector3(along, h * .6, z + .054), .094, .026, INK)
	# The other side of the shelves faces the vending machines.
	for i in 3:
		_at(11.74, 1.56 + i * 1.03, 1.28, Vector3.RIGHT)
		_b.box(Vector3(0, -.01, .004), Vector3(.6, .68, .008), FOIL)
		_b.panel(0, .2, .01, .56, .27, [BLUE, RED, LEAF.darkened(.3)][i])
		_type(["ICE", "MILK", "BREAD"][i], 0, .2, .013, .44, .16, FOIL)
		_seal(0, -.14, .011, .17, SUN, true)
		_type(["99c", "1.09", "79c"][i], 0, -.14, .014, .2, .09, INK)


# Crisps on the back of the drinks island, towards the beer case.
func _snacks() -> void:
	const NAMES := ["CHIPS", "PUFFS", "RINGS", "CORN", "NUTS"]
	for r in 3:
		_at([9.86, 9.84, 9.82][r], 6.45, [.16, .525, .845][r], Vector3.RIGHT)
		_labels.frame = _b.frame
		_b.panel(0, -.013, .004, 2.15, .022, EGG)
		for i in 20:
			var row := i / 10
			if (i * 3 + r * 5) % 13 == 4:
				continue
			var k := ((i % 10) / 2 + r * 2) % 5
			var at := Vector3((i % 10 - 4.5) * .213, 0, -.07 - row * .085)
			_bag(at, .198, .25 + .012 * (k % 3), [RED, SUN, BLUE, LEAF, PLUM][k], CREAM if k != 1 else ORANGE)
			if row == 0 or (i % 10 * 3 + r * 5) % 13 == 4:  # the back row shows in a gap
				_labels.lettering(NAMES[k], at + Vector3(0, .13, .047), .108, .05, INK)


# A pillow pack: thin at both seams, full and flat where the name goes.
func _bag(at: Vector3, w: float, h: float, tint: Color, band: Color) -> void:
	const RISE := [0.0, .05, .3, .7, .95, 1.0]
	const FULL := [.08, .25, 1.0, 1.0, .25, .08]
	const HALF := [.5, .48, .46, .46, .48, .5]
	var rows := []
	for i in 6:
		var y := RISE[i] as float * h
		var z := FULL[i] as float * .045
		var x := HALF[i] as float * w
		rows.append([at + Vector3(-x, y, -.012), at + Vector3(-x, y, z * .3), at + Vector3(-w * .3, y, z),
				at + Vector3(w * .3, y, z), at + Vector3(x, y, z * .3), at + Vector3(x, y, -.012)])
	for i in 5:
		for j in 5:
			var ink := band if i == 2 and j == 2 else tint.darkened(.18) if i % 4 == 0 else tint
			_b.face(rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], ink, rows[i + 1][j])
	for j in range(1, 5):
		_b.face(rows[5][0], rows[5][j], rows[5][j + 1], tint)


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
	_at(9.90,.675,.921,Vector3.FORWARD)
	_b.box(Vector3(0,.077,-.204),Vector3(.585,.154,.385),INK)
	_b.box(Vector3(0,.085,-.008),Vector3(.565,.108,.016),STEEL)
	for x: float in [-.273,.273]:
		for z: float in [-.376,-.025]:
			_b.box(Vector3(x,.362,z),Vector3(.024,.422,.025),RED)
		_seal(x*.86,.085,.005,.036,INK)
		_seal(x*.86,.085,.012,.025,ORANGE)
	for i in 8:
		var saved := _b.frame
		_b.frame = saved.translated_local(Vector3((i-3.5)*.064,.177,-.369)).rotated_local(Vector3.RIGHT,PI*.5)
		_lathe(Vector3.ZERO,[Vector2(.022,0),Vector2(.022,.32)],[STEEL])
		if i in [0,1,3,4,6]:
			_lathe(Vector3(.032,.016,-.038),[Vector2(0,0),Vector2(.029,.02),
					Vector2(.029,.263),Vector2(0,.282)],[ORANGE,Color("c14729"),ORANGE])
		_b.frame = saved
	_b.box(Vector3(0,.618,-.203),Vector3(.605,.129,.431),Color("d3592a"))
	_b.panel(0,.616,.017,.591,.113,Color("ef9873"))
	_type("HOT DOGS",0,.616,.021,.526,.083,INK)
	_at(9.9,.258,1.539)
	_b.panel(0,0,.008,.592,.114,Color("f2835c"))
	_type("HOT DOGS",0,0,.015,.514,.083,INK)
	_at(9.242,1.025,.92,Vector3.LEFT)
	_b.box(Vector3(0,.094,0),Vector3(.182,.188,.182),EGG)
	_b.panel(0,.108,.096,.134,.086,INK)
	_b.box(Vector3(.001,.079,.109),Vector3(.088,.091,.022),FOIL)
	# Blue sheet-metal bins face inward. Leave their backs low and unprinted.
	for side in 2:
		var w := 1.8 if side == 0 else 1.3
		_at(4.93 if side == 0 else 3.32, .116, .56)
		_b.box(Vector3.ZERO,Vector3(w,.97,.025),Color("3279a9") if side else Color("51709c"))
		for i in 4:
			_b.box(Vector3((i-1.5)*w*.245,0,.017),Vector3(.018,.946,.014),Color("6885af"))
		_b.box(Vector3(0,.475,.021),Vector3(w+.01,.035,.057),Color("98b4c7"))
	# Short stacks of returnable cartons occupy the spare bays of the stock racks.
	for rack in 2:
		for r in 4:
			var y: float = [.151, .636, 1.111, 1.586][r]
			if rack == 0:
				_at(2.85, 8.972, y)
			else:
				_at(13.717, 1.31, y, Vector3.LEFT)
			var x := .339 if r % 2 == 0 else -.378
			var height := .214 if r == 3 else .305
			_b.box(Vector3(x, height * .5, 0), Vector3(.624, height, .315), Color("B7834B"))
			_b.box(Vector3(x, height * .5, 0), Vector3(.076, height + .002, .32), EGG)
			_b.panel(x - .163, height * .55, .164, .21, .116, CREAM)
			_type("12 PK", x - .163, height * .55, .168, .143, .057, INK)
