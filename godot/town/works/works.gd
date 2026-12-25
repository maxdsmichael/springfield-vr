extends Node3D
## Static dressing inside the existing plant. Local north runs along -Z.
const Solids := preload("res://town/exteriors/solids.gd")
const Vendor := preload("res://town/works/vendor.gd")
const INK := Color("#222137")
const IRON := Color("#393a56")
const STEEL := Color("#647e99")
const SILVER := Color("#a4c0c9")
const GOLD := Color("#ffba38")
const COPPER := Color("#d76c42")
const TEAL := Color("#42878c")
const IVORY := Color("#fff2ce")
const RED := Color("#c73646")
# The room's own paints, for the parts of it that get a smooth skin here.
const PIPE := Color("#8e9499")
const BOILER := Color("#6fa06a")
const BOILER_TWO := Color("#5e9a73")
const CAP := Color("#5a6066")
const LAMPS := [Color("#f2c14e"), Color("#4fa35a"), Color("#3f8fd9")]
# What each colour is painted on (docs/materials.md): the steelwork first, then the corner where they have lunch.
const MADE := {IRON: "iron", STEEL: "steel", SILVER: "steel", COPPER: "copper", GOLD: "painted_metal", TEAL: "painted_metal",
		INK: "painted_metal", IVORY: "painted_metal", RED: "painted_metal", PIPE: "painted_metal", BOILER: "painted_metal",
		BOILER_TWO: "painted_metal"}
const MADE_PLATES := {IRON: "painted_metal", TEAL: "painted_metal", COPPER: "painted_metal", GOLD: "painted_metal",
		INK: "painted_metal", STEEL: "steel", SILVER: "glass"}    # signs, and the doors with their panes
const MADE_VENDOR := {Color("e85056"): "plastic", GOLD: "plastic", Color("68d5b6"): "plastic", Color("61aeda"): "plastic",
		Color("ab80cb"): "plastic", IVORY: "plastic", INK: "painted_metal", IRON: "painted_metal", STEEL: "steel", SILVER: "steel",
		CAP: "painted_metal", Color("#f2c14e"): "plastic", Color("#4fa35a"): "plastic", Color("#3f8fd9"): "plastic"}
const MADE_COFFEE := {Color("723c35"): "mahogany", Color("b86a46"): "oak/y", GOLD: "brass", IRON: "painted_metal",
		INK: "dull_plastic", Color("8372ae"): "plastic", TEAL: "plastic", SILVER: "steel", Color("442333"): "glass",
		Color("98bbc4"): "glass", IVORY: "paper", Color("d29c65"): "paper", Color("ed8298"): "paper", Color("87eb97"): "plastic"}
const MADE_BOARD := {Color("6c3c39"): "oak", Color("cc8c56"): "cork", Color("bd3541"): "plastic", IVORY: "paper", INK: "paper",
		Color("ffa6b6"): "paper", Color("a7dad8"): "paper", Color("ffe18c"): "paper", Color("4783bd"): "paper",
		GOLD: "paper", TEAL: "paper", IRON: "paper", SILVER: "paper", COPPER: "paper"}

var _structure := Solids.new()


func setup(app: Node, lots: Array) -> void:
	for lot: Dictionary in lots:
		if lot.id != "plant":
			continue
		var rect: Rect2 = lot.rect
		position = Vector3(rect.position.x, lot.floor, rect.end.y)
		_structure.made = MADE
		_structure.edge = .008
		_steelwork()
		_gallery()
		_mains()
		_feed_pipes()
		_corridor()
		_shift_break(app)
		_windows()
		_structure.bake(self, "Trusses and gallery", app.shells.paint, 62)
		_structure = null
		break


# A rectangle with a moulding round it: a bezel, a plinth, a cushion, a cap. Each stop is (how far out from the
# rectangle, how high along the frame's z). A stop far inside closes it. A Color changes the paint from there on.
# The corners keep one centre, so further in they get sharper. A Vector3 names the radius of its corners as well.
static func mould(b: Solids, at: Vector3, size: Vector2, radius: float, profile: Array, steps := 3) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	for item: Variant in profile:
		if item is Color:
			tint = item
			continue
		var stop := Vector2(item.x, item.y)
		var reach := (size + Vector2.ONE * stop.x * 2.0).max(Vector2.ZERO)
		# A square corner stays square, however far out the moulding goes.
		var r := clampf(item.z if item is Vector3 else radius + stop.x, 0.0, minf(reach.x, reach.y) * .5) if radius > 0.0 else 0.0
		var ring := PackedVector3Array()
		for p in Solids.plate(reach, r, steps if radius > 0.0 else 1):
			ring.push_back(at + Vector3(p.x, p.y, stop.y))
		rings.push_back(ring)
		tints.push_back(tint)
	b.skin(rings, tints, Vector3.RIGHT if size.x > size.y * 1.3 else Vector3.UP)


# The same lying flat, with its heights going up: a lid, a tray, a foot.
static func lay(b: Solids, at: Vector3, size: Vector2, radius: float, profile: Array, steps := 3) -> void:
	var save := b.frame
	b.frame = save * Transform3D(Basis(Vector3.RIGHT, -PI/2), at)
	mould(b, Vector3.ZERO, size, radius, profile, steps)
	b.frame = save


# A plate with round corners and a soft front edge.
static func plate(b: Solids, at: Vector3, size: Vector2, depth: float, radius: float, soft: float, tint: Color) -> void:
	mould(b, at, size, radius, [tint, Vector2.ZERO, Vector2(0, depth-soft), Vector2(-soft*.29, depth-soft*.29),
			Vector2(-soft, depth), Vector2(-9, depth)])


# A bar or a moulding of one section along any line. The section lists (out from the wall, up), from its top at the wall
# round to its foot at the wall. Where it turns sharply, it keeps the edge. `soft` rounds off both ends.
static func run(b: Solids, path: PackedVector3Array, out: Vector3, section: Array, tint: Color, soft := 0.0) -> void:
	var outline := PackedVector2Array()
	var middle := Vector2.ZERO
	for i in section.size():
		var p: Vector2 = section[i]
		var on: Vector2 = section[(i + 1) % section.size()]
		outline.push_back(p)
		if absf((p - section[i - 1]).angle_to(on - p)) > .7:
			outline.push_back(p)
		middle += p / section.size()
	# Each stop at an end is (how far the section has shrunk, how far in from the end). The first one closes it.
	var ends := [Vector2(INF, 0), Vector2(soft, 0), Vector2(soft * .29, soft * .29), Vector2(0, soft)] if soft > 0.0 else [Vector2(INF, 0), Vector2.ZERO]
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var last := path.size() - 1
	for k in path.size():
		var ahead := (path[mini(k + 1, last)] - path[maxi(k - 1, 0)]).normalized()
		var stops := ends if k == 0 or k == last else [Vector2.ZERO]
		for i in stops.size():
			var stop: Vector2 = stops[i if k == 0 else -1 - i]
			var at := path[k] + ahead * (stop.y if k == 0 else -stop.y)
			var ring := PackedVector3Array()
			for p in outline:
				var q := p.move_toward(middle, stop.x)
				ring.push_back(at + out * q.x + out.cross(ahead) * q.y)
			rings.push_back(ring)
			tints.push_back(tint)
	b.skin(rings, tints, path[-1] - path[0])


# Cloth, leather or a bent cover, with soft light all over it. at.call(u, v) tells where it lies, u from left to right
# and v upwards, both from 0 to 1. Returns the first of its corners, so that the folds can be shaded afterwards.
static func cloth(b: Solids, columns: int, rows: int, at: Callable, tint: Color) -> int:
	var first := b._points.size()
	var wide := columns + 1
	var spots := PackedVector3Array()
	for i in wide * (rows + 1):
		spots.push_back(at.call(float(i % wide) / columns, float(i / wide) / rows))
	for i in spots.size():
		var u := i % wide
		var v := i / wide
		var across := spots[i + (1 if u < columns else 0)] - spots[i - (1 if u > 0 else 0)]
		var up := spots[i + (wide if v < rows else 0)] - spots[i - (wide if v > 0 else 0)]
		var normal := across.cross(up)
		b._points.push_back(b.frame * spots[i])
		b._normals.push_back(b.frame.basis * (normal.normalized() if normal.length_squared() > 1e-14 else Vector3.BACK))
		b._colors.push_back(tint)
	for i in wide * rows:
		if i % wide < columns:
			b._triangle(first + i, first + i + 1, first + i + wide + 1)
			b._triangle(first + i, first + i + wide + 1, first + i + wide)
	if b.made:
		b._piece(first, Vector3.UP)
	return first


# The round head of a screw, a rivet or a bolt.
static func head(b: Solids, at: Vector3, axis: Vector3, r: float, tint: Color, sides := 8) -> void:
	b.turn(at, axis, [tint, Vector2(r, 0), Vector2(r*.92, r*.42), Vector2(r*.55, r*.7), Vector2(0, r*.8)], sides)


# A pointer or a stroke on a dial, drawn from the middle outwards and as flat as print.
static func stroke(b: Solids, middle: Vector3, angle: float, from: float, to: float, wide: float, tip: float, tint: Color) -> void:
	var up := Vector3.UP.rotated(Vector3.BACK, angle)
	var side := up.cross(Vector3.BACK) * .5
	b.face(middle+up*from-side*wide, middle+up*from+side*wide, middle+up*to+side*tip, tint, middle+up*to-side*tip)


# Fixtures share the existing static mesh. East wall local X points south,
# local Z measures out from the wall toward the lunch table.
func _shift_break(app: Node) -> void:
	_structure.frame = Transform3D(Basis(Vector3.UP, -PI/2), Vector3(32, 0, -12.29))
	_structure.made = MADE_VENDOR
	_vending_machine(app)
	_structure.made = MADE_COFFEE
	_structure.frame = Transform3D(Basis(Vector3.UP, -PI/2), Vector3(32, 0, -9.8))
	_tea_counter()
	_structure.made = MADE_BOARD
	_shift_board()
	_structure.frame = Transform3D(Basis(Vector3.RIGHT, -PI/2), Vector3(26.85, .781, -7.83))
	_crossword()
	_structure.made = MADE
	_structure.edge = .008
	_structure.frame = Transform3D(Basis(Vector3.UP, PI), Vector3(26.6, 0, -.002))
	_lunch_clock()
	for i in 2:
		var axis := Vector3(4.5, 0, -8.991) if i == 0 else Vector3(4.516, 0, -16.4345)
		_structure.frame = Transform3D(Basis(Vector3.UP, PI/2), axis)
		_boiler_trim(i)
	_structure.frame = Transform3D.IDENTITY


# The room draws a red box with a dark, blind pane. The rolled lid, the bezel, the stock on its shelves and everything
# that a hand would press stand in front of that.
func _vending_machine(app: Node) -> void:
	var b := _structure
	b.edge = .002
	lay(b, Vector3(-.11, 1.846, .445), Vector2(1.06, .83), .03, [SILVER, Vector2(-.03, 0), Vector2(-.012, 0), Vector2(-.007, .004),
			Vector2(-.007, .011), Vector2(-.012, .015), CAP, Vector2(-.004, .015), Vector2(0, .021), Vector2(0, .074),
			Vector2(-.006, .09), Vector2(-.02, .099), Vector2(-.045, .102), Vector2(-9, .102)])
	for x: float in [-.604, .384]:
		b.strut(Vector3(x, 0, .813), Vector3(x, 1.85, .813), .013, SILVER, 12)
	plate(b, Vector3(-.11, .052, .8), Vector2(.97, .1), .032, .004, .003, CAP)
	# The seam round the small door with the keys, its hinges and its lock.
	b.panel(-.338, .92, .8215, .004, 1.63, INK)
	for y: float in [.3, .92, 1.54]:
		b.rod(Vector3(.386, y - .045, .819), Vector3(.386, y + .045, .819), .019, STEEL, 14)
	b.turn(Vector3(-.44, .76, .82), Vector3.BACK, [STEEL, Vector2(.025, 0), Vector2(.025, .005), Vector2(.021, .009),
			Vector2(.015, .009), SILVER, Vector2(.014, .013), Vector2(.011, .015), Vector2(0, .015)], 18)
	b.panel(-.44, .76, .8355, .003, .012, INK)
	mould(b, Vector3(-.11, 1.7985, .82), Vector2(.845, .094), .012, [SILVER, Vector2(0, 0), Vector2(0, .016), Vector2(-.003, .02),
			Vector2(-.008, .02), Vector2(-.012, .015), INK, Vector2(-9, .015)])
	b.lettering("FIZZ  &  CHIPS", Vector3(-.11, 1.7985, .8362), .72, .06, IVORY)
	mould(b, Vector3(0, 1.33, .815), Vector2(.6, .826), .018, [INK, Vector2(0, 0), Vector2(0, .066), Vector2(-.005, .08),
			Vector2(-.018, .088), Vector2(-.038, .088), SILVER, Vector2(-.04, .0895), Vector2(-.048, .0895), Vector2(-.053, .083),
			INK, Vector2(-.056, .06), Vector2(-.06, .0385), Vector2(-9, .0385)], 4)
	_vending_stock()
	_vending_panel()
	var vendor := Vendor.new()
	vendor.name = "Vending machine"
	vendor.transform = b.frame
	add_child(vendor)
	vendor.setup(app, _vending_keys(app.shells.paint))
	# The flap hangs in a rolled mouth. The dark gap below it is where the hand goes in.
	mould(b, Vector3(0, .46, .82), Vector2(.465, .325), .022, [INK, Vector2(0, 0), Vector2(0, .044), Vector2(-.006, .053),
			Vector2(-.016, .057), Vector2(-.026, .055), Vector2(-.033, .046), Vector2(-.037, .035), Vector2(-9, .035)], 4)
	plate(b, Vector3(0, .508, .855), Vector2(.374, .128), .011, .006, .003, STEEL)
	b.rod(Vector3(-.187, .575, .864), Vector3(.187, .575, .864), .007, SILVER, 10)
	b.rod(Vector3(-.187, .446, .864), Vector3(.187, .446, .864), .0085, SILVER, 10)
	for i in 5:
		mould(b, Vector3(-.436, .343 + i*.039, .82), Vector2(.192, .017), .0085, [CAP, Vector2(0, 0), Vector2(-.001, .003),
				Vector2(-.0025, .003), INK, Vector2(-.0035, .001), Vector2(-9, .001)], 4)


# A steel plate for the keys, the price, the coin slot with its button, and the cup for the change.
func _vending_panel() -> void:
	var b := _structure
	plate(b, Vector3(-.45, 1.46, .82), Vector2(.205, .375), .008, .014, .003, SILVER)
	mould(b, Vector3(-.45, 1.203, .82), Vector2(.205, .108), .012, [SILVER, Vector2(0, 0), Vector2(0, .014), Vector2(-.003, .018),
			Vector2(-.008, .018), Vector2(-.012, .012), IRON, Vector2(-9, .012)])
	b.lettering("75c", Vector3(-.45, 1.203, .8334), .142, .06, GOLD)
	plate(b, Vector3(-.44, 1.025, .82), Vector2(.13, .19), .025, .014, .004, SILVER)
	mould(b, Vector3(-.458, 1.027, .845), Vector2(.036, .11), .016, [STEEL, Vector2(0, 0), Vector2(0, .004), Vector2(-.004, .008),
			Vector2(-.008, .008), Vector2(-.013, .002), INK, Vector2(-9, .002)], 4)
	b.turn(Vector3(-.407, 1.062, .845), Vector3.BACK, [STEEL, Vector2(.0165, 0), Vector2(.0165, .004), Vector2(.014, .007),
			Vector2(.012, .004), Color("e85056"), Vector2(.0115, .009), Vector2(.009, .012), Vector2(0, .0125)], 16)
	mould(b, Vector3(-.44, .868, .82), Vector2(.12, .078), .014, [SILVER, Vector2(0, 0), Vector2(0, .014), Vector2(-.003, .019),
			Vector2(-.01, .019), Vector2(-.015, .012), INK, Vector2(-.017, .001), Vector2(-9, .001)])


# The three keys go in under a finger (vendor.gd), so each has a mesh of its own.
func _vending_keys(paint: Material) -> Array[MeshInstance3D]:
	var keys: Array[MeshInstance3D] = []
	for i in 3:
		var b := Solids.new()
		b.made = MADE_VENDOR
		mould(b, Vector3.ZERO, Vector2(.178, .098), .016, [INK, Vector2(0, 0), Vector2(0, .004), Vector2(-.005, .004),
				LAMPS[i], Vector2(-.005, .013), Vector2(-.008, .019), Vector2(-.015, .022), Vector2(-.03, .023), Vector2(-9, .023)], 4)
		var key := MeshInstance3D.new()
		key.name = "Key %d" % i
		key.mesh = b.mesh_with(paint)
		key.position = Vector3(-.45, 1.34 + i*.12, .8275)
		key.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		key.visibility_range_end = 24
		keys.append(key)
	return keys


func _vending_stock() -> void:
	var swatches := [Color("e85056"), GOLD, Color("68d5b6"), Color("61aeda"), Color("ab80cb")]
	for row in 4:
		var base := 1.007 + row*.174
		_structure.box(Vector3(0, base - .001, .872), Vector3(.478, .011, .04), STEEL)
		_structure.box(Vector3(0, base - .002, .8935), Vector3(.478, .02, .005), SILVER)
		for col in 5:
			var x := (col-2)*.092
			_structure.panel(x, base - .002, .8966, .038, .012, IVORY)
			_structure.panel(x - .006, base - .002, .8973, .016, .004, INK)
			var tint: Color = swatches[(col+row*2)%5]
			if (row == 1 and col == 2) or (row == 3 and col == 4):
				_coil(Vector3(x, base + .036, .8555))
			elif row < 2:
				_can(Vector3(x, base + .005, .8737), tint)
			else:
				_bag(Vector3(x, base + .005, .87), tint)


# The wire that pushes the goods out, to be seen where a place is sold out.
func _coil(at: Vector3) -> void:
	var path := PackedVector3Array()
	for i in 61:
		path.push_back(at + Vector3(sin(i * TAU/24) * .0265, cos(i * TAU/24) * .0265, i * .00065))
	_structure.pipe(path, .0028, .0028, SILVER, 6)


# The machine has no depth to spare. An oval can shows its whole lid, where a round one would stick in the back wall.
func _can(at: Vector3, tint: Color) -> void:
	_structure.sweep(PackedVector3Array([at, at + Vector3.UP]), [SILVER, Vector2(.02, .002), Vector2(.0245, 0), Vector2(.027, .003),
			tint, Vector2(.0325, .011), Vector2(.034, .018), Vector2(.034, .09), Vector2(.0325, .097), SILVER, Vector2(.0275, .105),
			Vector2(.0288, .1075), Vector2(.0278, .111), Vector2(.0255, .1085), Vector2(0, .107)], 20, Vector2(1, .57), Vector3.RIGHT)
	_structure.box(at + Vector3(0, .1085, .004), Vector3(.012, .002, .015), STEEL)
	# The stripe and the print run round with the can.
	for i in 10:
		var a := (i - 5) * .27
		_wrap(at, a, a + .27, .053 + a * .018, .053 + (a + .27) * .018, .021, IVORY)
	for i in 4:
		_wrap(at, (i - 2) * .22, (i - 1) * .22, .083, .083, .006, INK)


func _wrap(at: Vector3, from: float, to: float, low: float, high: float, tall: float, tint: Color) -> void:
	var a := at + Vector3(sin(from), 0, cos(from) * .57) * .0346 + Vector3.UP * low
	var c := at + Vector3(sin(to), 0, cos(to) * .57) * .0346 + Vector3.UP * high
	_structure.face(a, c, c + Vector3.UP * tall, tint, a + Vector3.UP * tall)


# A bag of crisps from the foot to the top: height, half its width, half its thickness. Pressed flat at both ends.
const BAG := [Vector3(0, .038, 0), Vector3(0, .038, .0016), Vector3(.01, .038, .0016), Vector3(.015, .0368, .007),
		Vector3(.03, .0352, .0125), Vector3(.059, .0345, .0148), Vector3(.088, .0352, .0125), Vector3(.103, .0368, .007),
		Vector3(.108, .038, .0016), Vector3(.119, .038, .0016), Vector3(.119, .038, 0)]


func _bag(at: Vector3, tint: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for i in BAG.size():
		var stop: Vector3 = BAG[i]
		var ring := PackedVector3Array()
		for j in 18:
			ring.push_back(at + Vector3(cos(j * TAU/18) * stop.y, stop.x, -sin(j * TAU/18) * stop.z))
		rings.push_back(ring)
		tints.push_back(tint.lightened(.37) if i < 3 or i > 8 else tint)
	_structure.skin(rings, tints, Vector3.UP)
	rings = []
	for r: float in [.027, .015, 0.0]:
		var ring := PackedVector3Array()
		for j in 24:
			ring.push_back(_on_bag(at, cos(j * TAU/24) * r, .061 + sin(j * TAU/24) * r, .001))
		rings.push_back(ring)
	_structure.skin(rings, PackedColorArray([IVORY, IVORY, IVORY]))
	for i in 6:
		var x := (i - 3) * .0078
		_structure.face(_on_bag(at, x, .055, .0018), _on_bag(at, x + .0078, .055, .0018), _on_bag(at, x + .0078, .068, .0018),
				tint.darkened(.35), _on_bag(at, x, .068, .0018))


# The place on the front of a bag, so that its print follows the curve.
func _on_bag(at: Vector3, x: float, y: float, lift: float) -> Vector3:
	var i := 2
	while BAG[i + 1].x < y:
		i += 1
	var a: Vector3 = BAG[i]
	var c: Vector3 = BAG[i + 1]
	var cut := a.lerp(c, (y - a.x) / (c.x - a.x))
	return at + Vector3(x, y, sqrt(1.0 - x * x / (cut.y * cut.y)) * cut.z + lift)


func _tea_counter() -> void:
	var walnut := Color("723c35")
	var honey := Color("b86a46")
	var b := _structure
	b.edge = .003
	# A walnut lipping with a full round nose, the carcass under it, and a panelled end on either side.
	lay(b, Vector3(0, .888, .575), Vector2(3.844, 1.098), .036, [walnut, Vector2(-.066, .012), Vector2(-.06, 0), Vector2(-.015, 0),
			Vector2(-.0055, .006), Vector2(-.001, .0165), Vector2(0, .028), Vector2(-.0012, .038), Vector2(-.0055, .0475),
			Vector2(-.013, .0545), Vector2(-.024, .058), Vector2(-.036, .058), Vector2(-.041, .051)], 5)
	b.box(Vector3(0, .066, .965), Vector3(3.6, .13, .014), IRON)
	b.box(Vector3(0, .509, .972), Vector3(3.62, .758, .026), walnut)
	var save := b.frame
	for side: int in [-1, 1]:
		b.box(Vector3(side * 1.8095, .444, .5115), Vector3(.019, .888, .947), walnut)
		b.frame = save * Transform3D(Basis(Vector3.UP, side * PI/2), Vector3(side * 1.819, .49, .51))
		_cupboard_panel(Vector3.ZERO, Vector2(.8, .66), honey)
		b.frame = save
	for i in 6:
		var x := (i-2.5)*.6
		_cupboard_panel(Vector3(x, .427, .985), Vector2(.522, .51), honey)
		mould(b, Vector3(x, .79, .985), Vector2(.522, .139), .006, [honey, Vector2(0, 0), Vector2(0, .012), Vector2(-.003, .017),
				Vector2(-.01, .019), Vector2(-.018, .019), Vector2(-.021, .0155), Vector2(-.026, .0155), Vector2(-.029, .019),
				Vector2(-9, .019)])
		for y: float in [.655, .79]:
			_knob(Vector3(x, y, 1.0035))
		for y: float in [.24, .61]:
			var hinge := x + (-.266 if i % 2 else .266)
			b.rod(Vector3(hinge, y - .022, .992), Vector3(hinge, y + .022, .992), .0055, GOLD, 10)
	# Tray recessed at the back. Leave the loose mug at (.2,.94,.7)
	# and the outlet at (-.5,1.15,0) clear.
	lay(b, Vector3(-1.132, .94, .347), Vector2(1.22, .623), .045, [walnut, Vector2(-.004, 0), Vector2(0, .005), Vector2(0, .015),
			Vector2(-.003, .022), Vector2(-.009, .025), Vector2(-.015, .023), Vector2(-.022, .0196), honey, Vector2(-9, .0196)], 5)
	var brewer := Vector3(-1.38,.96,.326)
	# Only the fixed appliances rise beyond the existing counter collision.
	# Leave the working surface in front and beside the loose mug untouched.
	var tray := StaticBody3D.new()
	tray.name = "Coffee service"
	tray.collision_layer = preload("res://lib/layers.gd").WORLD | preload("res://lib/layers.gd").HAND_WORLD
	tray.collision_mask = 0
	tray.transform = _structure.frame
	add_child(tray)
	_service_shape(tray,brewer+Vector3(0,.286,0),Vector3(.455,.604,.49))
	_service_shape(tray,Vector3(-.938,1.062,.39),Vector3(.253,.233,.108))
	_service_shape(tray,Vector3(-.707,1.025,.44),Vector3(.14,.157,.149))
	_coffee_maker(brewer)
	_cups(Vector3(-1.011, .96, .39), 8)
	_cups(Vector3(-.865, .96, .39), 5)
	_sugar(Vector3(-.707, .96, .44))
	mould(b, Vector3(-1.17, 2.029, 0), Vector2(.947, .675), .04, [IVORY, Vector2(0, 0), Vector2(0, .036), Vector2(-.004, .045),
			Vector2(-.012, .048), Vector2(-.015, .048), INK, Vector2(-.0215, .048), IVORY, Vector2(-9, .048)], 5)
	for x: int in [-1, 1]:
		for y: int in [-1, 1]:
			head(b, Vector3(-1.17 + x * .432, 2.029 + y * .296, .048), Vector3.BACK, .011, SILVER, 10)
	b.lettering("KEEP THIS", Vector3(-1.17, 2.177, .0505), .814, .157, INK)
	b.lettering("AREA CLEAN", Vector3(-1.17, 1.905, .0505), .849, .155, Color("aa3441"))


# A framed door with a raised field, as a joiner makes it.
func _cupboard_panel(at: Vector3, size: Vector2, tint: Color) -> void:
	mould(_structure, at, size, 0, [tint, Vector2(0, 0), Vector2(0, .012), Vector2(-.003, .017), Vector2(-.01, .019), Vector2(-.052, .019),
			Vector2(-.056, .017), Vector2(-.061, .008), Vector2(-.069, .008), Vector2(-.086, .0155), Vector2(-9, .0155)])


func _knob(at: Vector3) -> void:
	_structure.turn(at, Vector3.BACK, [GOLD, Vector2(.0185, 0), Vector2(.018, .003), Vector2(.0085, .005), Vector2(.0075, .013),
			Vector2(.015, .018), Vector2(.0225, .0235), Vector2(.0245, .0295), Vector2(.021, .036), Vector2(.012, .04), Vector2(0, .0412)], 18)


# The foot with its hot plate, a pillar behind, and the head with the lid of the water tank.
func _coffee_maker(at: Vector3) -> void:
	var b := _structure
	var violet := Color("8372ae")
	lay(b, at, Vector2(.453, .484), .055, [INK, Vector2(-.012, 0), Vector2(-.003, .002), Vector2(0, .009), Vector2(0, .016), SILVER,
			Vector2(.0015, .017), Vector2(.0015, .0225), INK, Vector2(0, .0235), Vector2(0, .064), Vector2(-.004, .075),
			Vector2(-.015, .082), Vector2(-9, .082)], 6)
	lay(b, at + Vector3(0, .07, -.161), Vector2(.425, .16), .045, [IRON, Vector2(0, 0), Vector2(0, .365)], 5)
	lay(b, at + Vector3(0, .4265, 0), Vector2(.455, .494), .06, [violet, Vector2(-9, 0), Vector2(-.014, 0), Vector2(-.004, .004),
			Vector2(0, .014), SILVER, Vector2(.002, .0145), Vector2(.002, .0205), violet, Vector2(0, .021), Vector2(0, .143),
			Vector2(-.004, .156), Vector2(-.013, .164), Vector2(-.024, .166), INK, Vector2(-.0245, .162), Vector2(-.0285, .162),
			violet, Vector2(-.029, .167), Vector2(-.034, .1715), Vector2(-.045, .173), Vector2(-9, .173)], 6)
	mould(b, Vector3(-1.38, 1.476, .57), Vector2(.375, .1), .02, [INK, Vector2(0, 0), Vector2(0, .008), Vector2(-.004, .012), Vector2(-9, .012)], 4)
	b.lettering("BREW", Vector3(-1.421, 1.476, .5836), .2, .05, IVORY)
	b.turn(Vector3(-1.237, 1.476, .582), Vector3.BACK, [SILVER, Vector2(.026, 0), Vector2(.026, .004), Vector2(.0225, .006),
			Vector2(.02, .003), Color("87eb97"), Vector2(.019, .008), Vector2(.0145, .0125), Vector2(.008, .0145), Vector2(0, .015)], 20)
	# The filter hangs under the head, straight over the pot.
	b.turn(Vector3(-1.38, 1.389, .382), Vector3.DOWN, [INK, Vector2(.128, 0), Vector2(.128, .009), Vector2(.121, .012), Vector2(.104, .036),
			Vector2(.096, .043), Vector2(.03, .045), Vector2(.026, .053), Vector2(0, .053)], 32)
	b.turn(Vector3(-1.38, 1.041, .382), Vector3.UP, [SILVER, Vector2(.147, 0), Vector2(.147, .01), Vector2(.143, .0155), Vector2(.134, .017),
			Vector2(.127, .012), INK, Vector2(.125, .01), Vector2(0, .01)], 36)
	_pot(Vector3(-1.38, 1.051, .382))
	# The cord runs behind the cups to the outlet on the wall.
	b.pipe(Solids.bend([Vector3(-1.2, 1.0, .12), Vector3(-1.12, 1.0, .12), Vector3(-1.1, .9655, .075), Vector3(-.62, .9655, .075),
			Vector3(-.5, .985, .06), Vector3(-.5, 1.131, .055), Vector3(-.5, 1.131, .02)], .03, .4), .0045, .0045, INK, 8)
	mould(b, Vector3(-.5, 1.131, .006), Vector2(.032, .03), .009, [INK, Vector2(0, 0), Vector2(0, .02), Vector2(-.003, .026),
			Vector2(-.007, .029), Vector2(-9, .029)], 4)


# A glass pot, two thirds full, with a steel band and its beak, a black lid and a handle that a whole hand fits through.
func _pot(at: Vector3) -> void:
	var b := _structure
	b.turn(at, Vector3.UP, [Color("442333"), Vector2(.085, 0), Vector2(.103, .004), Vector2(.117, .015), Vector2(.127, .036),
			Vector2(.1305, .066), Vector2(.128, .1), Vector2(.12, .13), Vector2(.112, .15), Color("98bbc4"), Vector2(.112, .151),
			Vector2(.102, .176), Vector2(.0975, .194), Vector2(.097, .205), SILVER, Vector2(.1, .205), Vector2(.1015, .208),
			Vector2(.1015, .23), Vector2(.1, .233), INK, Vector2(.099, .234), Vector2(.106, .238), Vector2(.108, .245), Vector2(.104, .254),
			Vector2(.09, .26), Vector2(.034, .264), Vector2(.031, .272), Vector2(.025, .277), Vector2(0, .278)], 36)
	var beak := PackedVector2Array([Vector2(.02, .06), Vector2(-.068, .0733)])
	for i in 9:
		beak.push_back(Vector2(-.128, 0) + Vector2.from_angle(PI + (i - 4) * .2059) * .013)
	beak.append_array([Vector2(-.068, -.0733), Vector2(.02, -.06)])
	var save := b.frame
	b.frame = save * Transform3D(Basis(Vector3.RIGHT, -PI/2), at)
	b.raise(beak, Vector2.ZERO, [SILVER, Vector2(.33, .172), Vector2(.13, .197), Vector2(.03, .211), Vector2(0, .221), Vector2(0, .231),
			Vector2(.012, .235), Vector2(.035, .2355), INK, Vector2(.06, .2325), Vector2(1, .2325)])
	b.frame = save
	b.sweep(Solids.bend([at + Vector3(.09, .219, 0), at + Vector3(.193, .219, 0), at + Vector3(.193, .045, 0), at + Vector3(.115, .045, 0)],
			.042, .26), [INK, Vector2(.0155, 0), Vector2(.0155, .32)], 14, Vector2(1, .72), Vector3.BACK)


# Paper cups, one inside the other: only the rims of the lower ones are to be seen.
func _cups(at: Vector3, count: int) -> void:
	var tan := Color("d29c65")
	var line := [IVORY, Vector2(0, .003), Vector2(.036, .003), Vector2(.037, 0), Vector2(.0395, .001)]
	for i in count:
		var y := .089 + i * .021
		line += [IVORY, Vector2(.047, y), tan, Vector2(.0505, y - .0005), Vector2(.0535, y + .0025), Vector2(.0535, y + .0065), Vector2(.0505, y + .0095)]
		if i < count - 1:
			line += [Vector2(.0475, y + .0095), IVORY, Vector2(.045, y + .0098)]
	var top := .089 + count * .021 - .0115
	line += [Vector2(.0465, top - .0015), IVORY, Vector2(.0452, top - .008), Vector2(.0365, top - .085), Vector2(0, top - .085)]
	_structure.turn(at, Vector3.UP, line, 22)


# An open caddy, with its little bags leaning in two rows.
func _sugar(at: Vector3) -> void:
	var b := _structure
	lay(b, at, Vector2(.14, .149), .018, [TEAL, Vector2(-.012, 0), Vector2(-.007, .003), Vector2(-.0055, .01), Vector2(-.001, .085), Vector2(.0005, .0895),
			Vector2(-.0015, .0925), Vector2(-.0055, .092), Vector2(-.0075, .088), Vector2(-.0095, .035), Vector2(-9, .035)], 5)
	b.box(at + Vector3(0, .056, 0), Vector3(.124, .056, .004), TEAL)
	var save := b.frame
	for i in 6:
		b.frame = save * Transform3D(Basis(Vector3.RIGHT, -.16 + i%3 * .09) * Basis(Vector3.BACK, [.03, -.05, .02, -.03, .06, -.02][i]),
				at + Vector3(0, .098 + i%3 * .006, -.049 + i * .0165 + i/3 * .016))
		var tint := IVORY if i < 3 else Color("ed8298")
		mould(b, Vector3.ZERO, Vector2(.098, .07), .003, [tint, Vector2(-9, -.0045), Vector2(-.009, -.0045), Vector2(0, -.0008), Vector2(0, .0008),
				Vector2(-.009, .0045), Vector2(-9, .0045)], 1)
		b.panel(0, .0285, .0024, .09, .0025, tint.darkened(.25))
	b.frame = save


func _service_shape(tray: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.position = center
	collider.shape = shape
	tray.add_child(collider)


func _shift_board() -> void:
	var b := _structure
	b.edge = .002
	mould(b, Vector3(.654, 1.979, 0), Vector2(2.242, 1.288), 0, [Color("6c3c39"), Vector2(0, 0), Vector2(0, .05), Vector2(-.005, .058),
			Vector2(-.013, .061), Vector2(-.033, .061), Vector2(-.04, .057), Vector2(-.045, .048), Vector2(-.054, .046),
			Vector2(-.054, .036), Color("cc8c56"), Vector2(-9, .036)])
	plate(b, Vector3(.275, 2.414, .036), Vector2(1.238, .207), .01, .014, .003, INK)
	for side: int in [-1, 1]:
		head(b, Vector3(.275 + side * .592, 2.414, .046), Vector3.BACK, .009, GOLD, 10)
	b.lettering("SHIFT SWAPS", Vector3(.275, 2.414, .0485), 1.078, .127, IVORY)
	var notes := [IVORY,Color("ffa6b6"),Color("a7dad8"),Color("ffe18c")]
	var curls := [Vector2(.012, .034), Vector2(.036, .01), Vector2(.008, .022), Vector2(.02, .04), Vector2(.032, .012), Vector2(.01, .028)]
	var save := b.frame
	for i in 6:
		var at := Vector3(-.176+(i%3)*.416,1.681+floorf(i/3.0)*.416,.037)
		b.frame = save*Transform3D(Basis(Vector3.BACK, .082 if i%2 else -.12),at)
		var size := Vector2(.303, .342)
		sheet(_structure, size, curls[i], notes[i%4])
		printed(_structure, block(-.028, .093, .179, .027), size, curls[i], .001, IRON)
		for line in 4:
			printed(_structure, block(-.016, -.093+line*.039, .147+.032*((line+i)%3), .008), size, curls[i], .001, STEEL)
		pin(_structure, Vector3(0, .143, .0015), Color("bd3541"))
	b.frame = save * Transform3D(Basis.IDENTITY, Vector3(1.299, 2.013, .037))
	_calendar(Vector2(.644, .903), Vector2(.012, .045))
	b.frame = save


# The picture with the month below it. The last weeks curl away from the board.
func _calendar(size: Vector2, curl: Vector2) -> void:
	sheet(_structure, size, curl * .3, IVORY.darkened(.08))
	_structure.frame *= Transform3D(Basis.IDENTITY, Vector3(0, 0, .002))
	sheet(_structure, size, curl, IVORY)
	printed(_structure, block(0, .171, .584, .472), size, curl, .0008, Color("4783bd"))
	for r: float in [.1, .078]:
		printed(_structure, _ring(Vector2(.146, .292), r, 36), size, curl, .0016 if r > .09 else .0024, GOLD.lightened(.5) if r > .09 else GOLD)
	for i in 2:
		var foot := Vector2(-.0545, -.056) if i == 0 else Vector2(.0685, -.055)
		var hill := PackedVector2Array([foot])
		var top := Vector2(-.05, .371) if i == 0 else Vector2(.0405, .222)
		var half := .2335 if i == 0 else .2195
		# Both slopes run up in a soft curve and meet in a round summit.
		for j in 25:
			var u := j / 12.0 - 1.0
			hill.push_back(foot + Vector2(-u * half + top.x * (1 - absf(u)) * .9, top.y * pow(1.0 - pow(absf(u), 1.35), 1.15)))
		printed(_structure, hill, size, curl, .0032 + i * .0008, IRON if i else TEAL)
	for i in 7:
		for j in 4:
			printed(_structure, block(-.241+i*.08, -.382+j*.082, .067, .062), size, curl, .001, COPPER if i==5 and j==1 else SILVER)
	mould(_structure, Vector3(0, .437, 0), Vector2(.662, .036), .006, [SILVER, Vector2(0, 0), Vector2(0, .007), Vector2(-.003, .01), Vector2(-9, .01)])
	_structure.hoop(Vector3(0, .462, .004), Vector3.BACK, .014, .002, SILVER, 16, 6)
	pin(_structure, Vector3(0, .471, -.001), Color("bd3541"))


# Paper held at its top. Below the middle it lifts from the board, by so much at its left and its right foot.
static func sheet(b: Solids, size: Vector2, curl: Vector2, tint: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for i in 10:
		var y := (minf(maxi(i - 1, 0) * .07, .42) if i < 8 else 1.0) - .5
		var left := on_sheet(Vector2(-.5, y) * size, size, curl, 0)
		var right := on_sheet(Vector2(.5, y) * size, size, curl, 0)
		var thick := Vector3.ZERO if i in [0, 9] else Vector3(0, 0, .0014)
		rings.push_back(PackedVector3Array([right, right, right - thick, right - thick, left - thick, left - thick, left, left]))
		tints.push_back(tint)
	b.skin(rings, tints, Vector3.UP)


static func on_sheet(p: Vector2, size: Vector2, curl: Vector2, lift: float) -> Vector3:
	return Vector3(p.x, p.y, lerpf(curl.x, curl.y, p.x / size.x + .5) * pow(maxf(0, -.08 - p.y / size.y) / .42, 2) + .0014 + lift)


# Ink on such a sheet: a fan of triangles from the first point on.
static func printed(b: Solids, shape: PackedVector2Array, size: Vector2, curl: Vector2, lift: float, tint: Color) -> void:
	for i in range(1, shape.size() - 1):
		b.face(on_sheet(shape[0], size, curl, lift), on_sheet(shape[i], size, curl, lift), on_sheet(shape[i + 1], size, curl, lift), tint)


static func block(x: float, y: float, w: float, h: float) -> PackedVector2Array:
	var half := Vector2(w, h) * .5
	return PackedVector2Array([Vector2(x, y) - half, Vector2(x + half.x, y - half.y), Vector2(x, y) + half, Vector2(x - half.x, y + half.y)])


func _ring(middle: Vector2, r: float, steps: int) -> PackedVector2Array:
	var out := PackedVector2Array([middle])
	for i in steps + 1:
		out.push_back(middle + Vector2.from_angle(i * TAU / steps) * r)
	return out


static func pin(b: Solids, at: Vector3, tint: Color) -> void:
	b.turn(at, Vector3(.12, .2, 1), [tint, Vector2(.0125, 0), Vector2(.013, .003), Vector2(.0095, .006), Vector2(.0065, .011),
			Vector2(.0062, .017), Vector2(.0095, .022), Vector2(.0108, .026), Vector2(.0085, .0292), Vector2(0, .03)], 14)


func _crossword() -> void:
	# Printed insert on the south end of the table, opposite the loose can.
	_structure.panel(0,0,0,.343,.437,IVORY)
	_structure.lettering("LUNCH PUZZLE",Vector3(0,.171,.001),.306,.032,INK)
	_structure.panel(0,-.026,.001,.307,.307,INK)
	for row in 11:
		for col in 11:
			if (row*3+col*7)%13 in [2,6] or (row==5 and col in [1,9]):
				continue
			_structure.panel((col-5)*.0276,(row-5)*.0276-.026,.002,.025,.025,IVORY)


func _lunch_clock() -> void:
	for i in 2:
		var x := -2.8 if i==0 else 2.8
		_vent(x,2.279,2.248,.751)
	_structure.made = {}      # a stripe on the wall, plain like those in the corridor
	_structure.panel(0,1.047,.005,9.46,.109,STEEL)
	_structure.made = MADE
	var center := Vector3(0,2.421,0)
	_structure.turn(center, Vector3.BACK, [IRON, Vector2(.6,0), Vector2(.625,0), Vector2(.634,.012), Vector2(.634,.085), Vector2(.629,.108),
			Vector2(.615,.122), Vector2(.597,.123), SILVER, Vector2(.594,.1245), Vector2(.584,.1235), Vector2(.576,.114), Vector2(.572,.098),
			IVORY, Vector2(.57,.094), Vector2(0,.094)], 72)
	center.z = .0955
	for i in 60:      # one stroke a minute, a bold one for the hour
		var wide := .008 if i%5 else .036 if i%15 == 0 else .026
		stroke(_structure, center, i*TAU/60, .512 if i%5 else .444 if i%15 == 0 else .46, .532, wide, wide, INK)
	_hand(center+Vector3.BACK*.008, atan2(.094,.298), .33, .056, IRON)
	_hand(center+Vector3.BACK*.022, atan2(.364,.233), .44, .038, INK)
	_structure.turn(center, Vector3.BACK, [COPPER, Vector2(.05,0), Vector2(.05,.036), Vector2(.046,.043), Vector2(.034,.049), Vector2(.018,.052),
			Vector2(0,.053)], 28)


# A clock hand: slim at its tail, widest just past the hub, and round at the tip.
func _hand(at: Vector3, angle: float, reach: float, wide: float, tint: Color) -> void:
	var save := _structure.frame
	_structure.frame = save*Transform3D(Basis(Vector3.BACK,angle),at)
	var side := [Vector2(wide*.34,-reach*.24), Vector2(wide*.5,reach*.18), Vector2(wide*.3,reach-wide*.3), Vector2(wide*.21,reach-wide*.09)]
	var outline := PackedVector2Array(side+[Vector2(0,reach)])
	side.reverse()
	for p: Vector2 in side:
		outline.push_back(Vector2(-p.x,p.y))
	_structure.raise(outline, Vector2(-reach*.2,reach-wide*.4), [tint, Vector2(1,0), Vector2(0,0), Vector2(0,.007), Vector2(.25,.0105), Vector2(1,.0115)])
	_structure.frame = save


func _boiler_trim(index: int) -> void:
	# Follow the vessel, including the slight axis offset of the rotated model.
	_boiler_shell(BOILER_TWO if index else BOILER, deg_to_rad(25) * index)
	for height: float in [.262,.843,2.018,2.902]:
		_structure.turn(Vector3.UP*height, Vector3.UP, [IRON, Vector2(.64,-.033), Vector2(.669,-.033), Vector2(.6745,-.026),
				Vector2(.6745,.026), Vector2(.669,.033), Vector2(.64,.033)], 56)
		for k in 14:
			var out := Vector3.BACK.rotated(Vector3.UP,k*TAU/14)
			head(_structure, out*.6735+Vector3.UP*height, out, .021, SILVER, 12)
	mould(_structure, Vector3(0,1.457,.47), Vector2(.829,.762), .03, [INK, Vector2(0,0), Vector2(0,.188), Vector2(-.005,.2),
			Vector2(-.014,.204), Vector2(-.022,.202), Vector2(-.028,.194), IVORY, Vector2(-9,.194)])
	_structure.panel(0,1.6791,.6662,.777,.2658,GOLD)      # three of its edges end in the frame
	_structure.lettering("HOT WATER",Vector3(0,1.669,.6685),.68,.115,INK)
	_structure.lettering("B-01" if index==0 else "B-02",Vector3(0,1.338,.6665),.676,.272,IRON)
	for side: int in [-1,1]:
		for h: float in [1.125,1.79]:
			head(_structure, Vector3(side*.358,h,.665), Vector3.BACK, .015, STEEL, 10)
	var gauge := Vector3(0,2.456,.702)
	_structure.turn(gauge+Vector3.FORWARD*.112, Vector3.BACK, [IRON, Vector2(.234,0), Vector2(.241,.01), Vector2(.241,.104),
			Vector2(.237,.117), Vector2(.227,.124), Vector2(.215,.122), Vector2(.207,.112), IVORY, Vector2(0,.112)], 44)
	gauge.z += .0015
	for i in 21:      # a long mark for every full step, and a red band where it gets too hot
		var turn := (i-10)*.213
		stroke(_structure, gauge, turn, .138 if i%2==0 else .166, .186, .015 if i%2==0 else .006, .015 if i%2==0 else .006,
				COPPER if i<5 else INK)
	for i in 8:
		var a := Vector3.UP.rotated(Vector3.BACK,-10.1*.213+i*.112)
		var b := a.rotated(Vector3.BACK,.112)
		_structure.face(gauge+a*.19,gauge+a*.2,gauge+b*.2,RED,gauge+b*.19)
	var lean := atan2(-.069 if index==0 else .099,.116)
	stroke(_structure, gauge+Vector3.BACK*.008, lean, -.07, .158, .024, .004, RED)
	head(_structure, gauge, Vector3.BACK, .025, IRON, 18)


# A smooth skin over the faceted tank of the room. The drum on its lid takes the feed pipe. The one under the ceiling
# joins the outlet to the stack.
func _boiler_shell(paint: Color, turned: float) -> void:
	var b := _structure
	b.turn(Vector3.ZERO, Vector3.UP, [paint, Vector2(.6,.11), Vector2(.633,.125), Vector2(.633,.25), Vector2(.652,.3),
			Vector2(.652,3.0), Vector2(.676,3.05), Vector2(.676,3.12), Vector2(.666,3.148), Vector2(.636,3.17), Vector2(.4,3.192),
			Vector2(.2,3.2)], 56)
	b.turn(Vector3.ZERO, Vector3.UP, [paint, Vector2(.262,3.19), Vector2(.25,3.212), Vector2(.25,3.64), Vector2(.243,3.662),
			Vector2(.224,3.677), Vector2(.155,3.69), Vector2(.13,3.71), Vector2(.122,3.75), Vector2(.122,3.95), Vector2(.13,3.985),
			Vector2(.155,4.01), Vector2(.205,4.03), Vector2(.226,4.042), Vector2(.234,4.06), Vector2(.234,4.1), Vector2(.227,4.112),
			Vector2(.215,4.116), Vector2(.215,4.53), Vector2(.227,4.534), Vector2(.234,4.546), Vector2(.234,4.586),
			Vector2(.226,4.603), Vector2(.2,4.616), Vector2(.14,4.626), Vector2(0,4.63)], 34)
	var save := b.frame
	b.frame = Transform3D(Basis(Vector3.UP,turned), save.origin)
	b.strut(Vector3(0,4.439,-.1), Vector3(0,4.439,-.74), .131, paint, 26)
	b.turn(Vector3(0,4.439,-.12), Vector3.FORWARD, [paint, Vector2(.158,0), Vector2(.158,.15), Vector2(.152,.162), Vector2(.131,.168)], 26)
	b.turn(Vector3(0,4.439,-.705), Vector3.FORWARD, [paint, Vector2(.131,0), Vector2(.166,.016), Vector2(.174,.024),
			Vector2(.174,.052), IRON, Vector2(.17,.053), Vector2(.17,.06), paint, Vector2(.174,.061), Vector2(.174,.092),
			Vector2(.166,.1), Vector2(0,.1)], 28)
	for i in 6:
		var out := Vector3.UP.rotated(Vector3.BACK,(i+.5)*TAU/6)*.142
		head(b, Vector3(0,4.439,-.805)+out, Vector3.FORWARD, .017, SILVER)
	for side: int in [-1,1]:
		var foot := Vector3(side*.351,3.165,0)
		# On the first boiler the left one comes up through the feed pipe, in a tall sleeve.
		var tall := .455 if side < 0 and turned == 0.0 else .17
		b.turn(foot, Vector3.UP, [paint, Vector2(.112,0), Vector2(.104,.022), Vector2(.104,tall), Vector2(.095,tall+.012),
				Vector2(.07,tall+.017)], 20)
		b.pipe(Solids.bend([foot+Vector3.UP*.1, foot+Vector3.UP*.561, foot+Vector3(0,.561,-.79)], .17, .26), .07, .07, paint, 18)
		b.turn(foot+Vector3(0,.561,-.735), Vector3.FORWARD, [paint, Vector2(.07,0), Vector2(.084,.006), Vector2(.087,.014),
				Vector2(.087,.052), Vector2(.08,.066), Vector2(.06,.075), Vector2(0,.079)], 18)
	_boiler_front(paint)
	b.frame = save


# A bolted cover over the blank dial of the tank, and a louvred door over its service box.
func _boiler_front(paint: Color) -> void:
	var b := _structure
	b.turn(Vector3(0,2.34,.6), Vector3.BACK, [paint, Vector2(.238,0), Vector2(.238,.084), Vector2(.232,.095), Vector2(.222,.099),
			IRON, Vector2(.216,.099), Vector2(.216,.107), paint, Vector2(.222,.108), Vector2(.23,.113), Vector2(.23,.143),
			Vector2(.224,.156), Vector2(.21,.162), Vector2(.166,.164), Vector2(.152,.169), Vector2(.09,.179), Vector2(0,.182)], 40)
	for i in 8:
		head(b, Vector3(0,2.34,.763)+Vector3.UP.rotated(Vector3.BACK,(i+.5)*TAU/8)*.19, Vector3.BACK, .017, SILVER, 10)
	mould(b, Vector3(0,.462,.5), Vector2(.524,.584), .05, [paint, Vector2(0,0), Vector2(0,.186), Vector2(-.006,.201), Vector2(-.02,.209),
			Vector2(-.036,.209), Vector2(-.047,.204), Vector2(-.055,.198), Vector2(-9,.198)], 5)
	mould(b, Vector3(0,.545,.698), Vector2(.35,.272), .02, [paint, Vector2(0,0), Vector2(0,.013), Vector2(-.004,.02), Vector2(-.012,.022),
			Vector2(-.018,.017), Vector2(-.02,.001), INK, Vector2(-9,.001)])
	var save := b.frame
	for i in 4:      # each blade hangs over the slot below it
		b.frame = save*Transform3D(Basis(Vector3.RIGHT,.95), Vector3(0,.545+(i-1.5)*.057,.7085))
		b.box(Vector3.ZERO, Vector3(.312,.008,.05), paint)
	b.frame = save
	for y: float in [.31,.61]:
		b.rod(Vector3(-.264,y-.045,.697), Vector3(-.264,y+.045,.697), .015, STEEL, 12)
	b.turn(Vector3(.158,.298,.698), Vector3.BACK, [STEEL, Vector2(.032,0), Vector2(.032,.006), Vector2(.027,.012), Vector2(0,.0125)], 18)
	plate(b, Vector3(.158,.298,.708), Vector2(.017,.056), .018, .008, .005, SILVER)


func _bar(a: Vector3, b: Vector3, width: float, depth: float, color: Color) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.95 else Vector3.RIGHT).normalized()
	var save := _structure.frame
	_structure.frame = save * Transform3D(Basis(x, y, x.cross(y)), (a + b) / 2)
	_structure.box(Vector3.ZERO, Vector3(width, a.distance_to(b), depth), color)
	_structure.frame = save


func _steelwork() -> void:
	# Clear the light hangers and both ceiling trays. A shallower bridge over
	# the central run leaves the suspended guide signs visible from either end.
	var hall := _structure
	_structure = Solids.new()
	_structure.made = MADE
	_structure.edge = .008
	_structure.box(Vector3(16, 5.681, 0), Vector3(31.98, 0.157, 0.28), IRON)
	_structure.box(Vector3(16, 5.586, 0), Vector3(31.98, 0.045, 0.356), STEEL)
	for side: int in [-1, 1]:
		var center := 16.0 + side * 8.61
		_structure.box(Vector3(center, 4.921, 0), Vector3(14.78, 0.144, 0.226), IRON)
		_structure.box(Vector3(center, 4.841, 0), Vector3(14.792, 0.041, 0.295), STEEL)
		for i in 14:
			var x := center - 7.39 + i * 1.055
			var a := Vector3(x, 4.964 if i % 2 == 0 else 5.59, 0)
			var b := Vector3(x + 1.055, 5.59 if i % 2 == 0 else 4.964, 0)
			_bar(a, b, 0.095, 0.103, STEEL)
		for i in 8:
			var x := center - 7.253 + i * 2.072
			_gusset(Vector3(x, 4.977, 0), PackedVector2Array([Vector2(.15, -.112), Vector2(.15, 0), Vector2(.08, .14),
					Vector2(-.08, .14), Vector2(-.15, 0), Vector2(-.15, -.112)]), .122, IRON)
			if i < 7:
				_gusset(Vector3(center - 6.335 + i * 2.11, 5.53, 0), PackedVector2Array([Vector2(.17, .05), Vector2(-.17, .05),
						Vector2(-.17, -.005), Vector2(-.085, -.125), Vector2(.085, -.125), Vector2(.17, -.005)]), .075, IRON)
			for face: int in [-1, 1]:
				head(_structure, Vector3(x, 4.965, face * .122), Vector3.BACK * face, .034, SILVER, 6)
				if i < 7:
					head(_structure, Vector3(center - 6.335 + i * 2.11, 5.485, face * .075), Vector3.BACK * face, .03, SILVER, 6)
		var brace := 16.0 + side * 1.25
		_bar(Vector3(brace, 4.96, 0), Vector3(16, 5.623, 0), 0.104, 0.163, IRON)
	for z: float in [-1.44, -6.04, -12.83, -19.94, -23.17, -28.57]:
		_structure.stamp(hall, Transform3D(Basis.IDENTITY, Vector3(0, 0, z)))
	_structure = hall


# The plates that the webs of a truss are welded to.
func _gusset(at: Vector3, corners: PackedVector2Array, reach: float, color: Color) -> void:
	var outline := PackedVector2Array()
	for p in corners:      # every point twice, or the light would flow round the corners
		outline.append_array([p, p])
	_structure.frame = Transform3D(Basis.IDENTITY, at)
	_structure.raise(outline, Vector2(-.04, .04), [color, Vector2(1, -reach), Vector2(.08, -reach),
			Vector2(0, -reach + .01), Vector2(0, reach - .01), Vector2(.08, reach), Vector2(1, reach)])
	_structure.frame = Transform3D.IDENTITY


func _gallery() -> void:
	var edge := 30.32
	_structure.box(Vector3(31.146, 3.241, -19.69), Vector3(1.692, 0.164, 13.3), IRON)
	_structure.box(Vector3(31.146, 3.328, -19.69), Vector3(1.695, 0.046, 13.32), STEEL)
	for i in 10:
		var z := -13.09 - i * 1.466
		_structure.rod(Vector3(edge, 3.4, z), Vector3(edge, 4.373, z), .031, GOLD, 14)
		# A clamp with a socket holds each post to the edge of the deck.
		_structure.box(Vector3(edge, 3.36, z), Vector3(0.131, 0.201, 0.163), IRON)
		_structure.turn(Vector3(edge, 3.455, z), Vector3.UP, [IRON, Vector2(.05, 0), Vector2(.05, .03),
				Vector2(.044, .039), Vector2(.03, .041)], 14)
		for side: int in [-1, 1]:
			head(_structure, Vector3(edge - .0655, 3.36 + side * .055, z), Vector3.LEFT, .017, SILVER)
		if i % 2 == 0:
			_bar(Vector3(31.93, 2.494, z), Vector3(30.432, 3.175, z), 0.117, 0.13, STEEL)
			_structure.box(Vector3(31.928, 2.766, z), Vector3(0.127, 0.782, 0.279), IRON)
			for at: Vector2 in [Vector2(-.1, 2.44), Vector2(.1, 2.44), Vector2(-.1, 3.09), Vector2(.1, 3.09)]:
				head(_structure, Vector3(31.8645, at.y, z + at.x), Vector3.LEFT, .023, SILVER)
	# Each rail is one bent tube, let into the wall at both ends.
	for y: float in [3.53, 3.96, 4.373]:
		var r := .037 if y > 4.0 else .03
		_structure.pipe(Solids.bend([Vector3(31.985, y, -13.09), Vector3(edge, y, -13.09), Vector3(edge, y, -26.284),
				Vector3(31.985, y, -26.284)], .07, .26), r, r, GOLD, 14)
		for z: float in [-13.09, -26.284]:
			_structure.turn(Vector3(31.99, y, z), Vector3.LEFT, [IRON, Vector2(.075, 0), Vector2(.075, .01),
					Vector2(.066, .018), Vector2(r, .022)], 18)
	# Looking east, the positive horizontal axis on the wall points south.
	_structure.frame = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(31.988, 0, -19.68))
	_structure.made = MADE_PLATES
	for x: float in [-4.52, 4.52]:
		_gallery_door(x)
	_vent(0, 4.746, 4.52, .858)
	_structure.made = MADE
	_vent(-2.32, 1.574, 2.26, 0.924)
	_vent(0.416, 1.574, 2.26, 0.924)
	_structure.frame = Transform3D.IDENTITY


# A steel frame, the leaf with its pressed panel, a pane set in rubber, three hinges and a pull.
func _gallery_door(x: float) -> void:
	mould(_structure, Vector3(x, 4.38, 0), Vector2(1.57, 2.05), .012, [IRON, Vector2(0, 0), Vector2(0, .062),
			Vector2(-.008, .076), Vector2(-.02, .08), Vector2(-.07, .08), Vector2(-.082, .074), Vector2(-.088, .06),
			Vector2(-.088, .03), INK, Vector2(-.1, .03), TEAL, Vector2(-.1, .046), Vector2(-.106, .054), Vector2(-9, .054)])
	mould(_structure, Vector3(x, 3.93, 0), Vector2(1.06, .66), .05, [TEAL, Vector2(0, .053), Vector2(-.009, .068),
			Vector2(-.024, .068), Vector2(-.036, .053)])
	mould(_structure, Vector3(x, 4.93, 0), Vector2(.845, .56), .07, [INK, Vector2(0, .053), Vector2(0, .066),
			Vector2(-.008, .076), Vector2(-.044, .076), Vector2(-.056, .062), SILVER, Vector2(-9, .062)])
	for y: float in [3.72, 4.38, 5.06]:
		_structure.rod(Vector3(x - .694, y - .06, .07), Vector3(x - .694, y + .06, .07), .021, STEEL, 12)
	for u: float in [.37, .58]:
		_structure.turn(Vector3(x + u, 4.298, .053), Vector3.BACK, [GOLD, Vector2(.03, 0), Vector2(.03, .006),
				Vector2(.024, .012), Vector2(.013, .014)], 14)
	_structure.pipe(Solids.bend([Vector3(x + .37, 4.298, .055), Vector3(x + .37, 4.298, .134), Vector3(x + .58, 4.298, .134),
			Vector3(x + .58, 4.298, .055)], .035, .3), .014, .014, GOLD, 12)


# An enamelled sign: a rolled rim, a face set a little back, a screw in each corner.
func _sign(at: Vector3, size: Vector2, depth: float, rim: Color, face: Color) -> void:
	mould(_structure, at, size, .04, [rim, Vector2(0, 0), Vector2(0, depth - .014), Vector2(-.004, depth - .004),
			Vector2(-.014, depth), Vector2(-.036, depth), Vector2(-.046, depth - .004), Vector2(-.05, depth - .012),
			face, Vector2(-9, depth - .012)])
	for x: int in [-1, 1]:
		for y: int in [-1, 1]:
			head(_structure, at + Vector3(x * (size.x * .5 - .09), y * (size.y * .5 - .09), depth - .012),
					Vector3.BACK, .016, STEEL, 10)


# A pressed frame with a rolled mouth. Six blades lean in it and stop flush with its face.
func _vent(x: float, y: float, w: float, h: float) -> void:
	mould(_structure, Vector3(x, y, 0), Vector2(w, h), .014, [STEEL, Vector2(0, 0), Vector2(0, .064), Vector2(-.004, .073),
			Vector2(-.012, .076), Vector2(-.05, .076), Vector2(-.061, .072), Vector2(-.0665, .061), Vector2(-.0665, .012),
			INK, Vector2(-9, .012)], 2)
	var rise := (h - .154) / 6
	var lean := Vector2(.056, rise * .66)
	var save := _structure.frame
	for i in 6:
		_structure.frame = save * Transform3D(Basis(Vector3.RIGHT, lean.angle()), Vector3(x, y + (i - 2.5) * rise, .043))
		_structure.box(Vector3.ZERO, Vector3(w - .134, .014, lean.length()), SILVER)
	_structure.frame = save
	if w > 3:
		_structure.box(Vector3(x, y, .052), Vector3(.06, h - .132, .05), STEEL)
	for side: int in [-1, 1]:
		for u: float in ([-1.0, 0.0, 1.0] if w > 3 else [-1.0, 1.0]):
			head(_structure, Vector3(x + u * (w * .5 - .034), y + side * (h * .5 - .034), .076), Vector3.BACK, .012, SILVER)


# Two bolted flanges with a seal between them, for a pipe that runs north.
func _joint(r: float, seal: Color) -> Solids:
	var b := Solids.new()
	b.made = MADE
	b.turn(Vector3.ZERO, Vector3.FORWARD, [IRON, Vector2(r, 0), Vector2(r + .021, .008), Vector2(r + .021, .028),
			Vector2(r + .043, .03), Vector2(r + .049, .036), Vector2(r + .049, .067),
			seal, Vector2(r + .056, .067), Vector2(r + .06, .073), Vector2(r + .06, .1), Vector2(r + .056, .106),
			IRON, Vector2(r + .049, .106), Vector2(r + .049, .138), Vector2(r + .043, .144), Vector2(r + .021, .146),
			Vector2(r + .021, .166), Vector2(r, .174)], 26)
	for i in 8:
		var out := Vector3.UP.rotated(Vector3.BACK, (i + .5) * TAU / 8) * (r + .035)
		b.rod(out + Vector3.FORWARD * .018, out + Vector3.FORWARD * .156, .0095, SILVER, 6)
	return b


# Three mains hang under the trusses. Each is one bent tube, from the ceiling and back into it.
func _mains() -> void:
	for i in 3:
		var x := 9.826 + i * 0.531
		var color: Color = [COPPER, TEAL, SILVER][i]
		var radius := 0.171 - i * 0.024
		var y := 4.138 + i * 0.158
		_structure.pipe(Solids.bend([Vector3(x, 5.79, -.198), Vector3(x, y, -.198), Vector3(x, y, -22.458),
				Vector3(x, 5.79, -22.458)], .3, .26), radius, radius, color, 28)
		var joint := _joint(radius, GOLD)
		for j in 8:
			# The last one stops short of the bend.
			joint.stamp(_structure, Transform3D(Basis.IDENTITY, Vector3(x, y, maxf(-0.67 - 3.079 * j, -21.94))))
		for z: float in [-0.198, -22.458]:
			_structure.turn(Vector3(x, 5.79, z), Vector3.DOWN, [STEEL, Vector2(radius + .073, 0), Vector2(radius + .073, .05),
					Vector2(radius + .066, .062), Vector2(radius + .034, .07), Vector2(radius + .027, .084),
					Vector2(radius + .027, .192), Vector2(radius + .02, .202), Vector2(radius, .206)], 28)
		# A strap and a stand carry it on every hanger.
		for z: float in [-6.04, -12.83, -19.94]:
			_structure.turn(Vector3(x, y, z + .036), Vector3.FORWARD, [IRON, Vector2(radius, 0), Vector2(radius + .012, .003),
					Vector2(radius + .012, .069), Vector2(radius, .072)], 28)
			var foot := y - radius - 3.957
			if foot > .02:
				_structure.box(Vector3(x, 3.957 + foot * .5, z), Vector3(.055, foot + .02, .1), STEEL)
				_structure.box(Vector3(x, 3.964, z), Vector3(.17, .022, .13), STEEL)
			for side: int in [-1, 1]:
				_structure.box(Vector3(x + side * (radius + .03), y, z), Vector3(.05, .05, .056), IRON)
				head(_structure, Vector3(x + side * (radius + .034), y - .025, z), Vector3.DOWN, .014, SILVER)
	for z: float in [-6.04, -12.83, -19.94]:
		_structure.box(Vector3(10.285, 3.895, z), Vector3(2.057, 0.124, 0.173), IRON)
		for x: float in [9.344, 11.223]:
			_structure.box(Vector3(x, 4.36, z), Vector3(0.083, 0.952, 0.093), STEEL)
			_structure.turn(Vector3(x, 3.833, z), Vector3.DOWN, [SILVER, Vector2(.045, 0), Vector2(.045, .008), Vector2(.026, .009),
					Vector2(.026, .034), Vector2(0, .036)], 6)


# The spec keeps these runs as square boxes, which is what a hand meets. Round pipe goes over them, only just wide
# enough to hide their corners.
func _feed_pipes() -> void:
	# The steam header along the west wall, closed with a dome at either end.
	var run := [PIPE, Vector2(0, 0), Vector2(.1, .008), Vector2(.19, .032), Vector2(.25, .068), Vector2(.281, .108), Vector2(.288, .14)]
	for i in range(run.size() - 1, 0, -1):
		run.push_back(Vector2(run[i].x, 16.28 - run[i].y))
	_structure.turn(Vector3(.2, 3.5, -4.86), Vector3.FORWARD, run, 32)
	for z: float in [-5.12, -7.98, -11.1, -14.3, -17.55, -20.8]:
		_structure.turn(Vector3(.2, 3.5, z), Vector3.FORWARD, [IRON, Vector2(.286, 0), Vector2(.302, .004), Vector2(.306, .012),
				Vector2(.306, .068), Vector2(.302, .076), Vector2(.286, .08)], 32)
	var joint := _joint(.216, STEEL)
	for z: float in [-7.15, -18.75]:
		_structure.strut(Vector3(.2, 0, z), Vector3(.2, 3.4, z), .216, PIPE, 28)
		joint.stamp(_structure, Transform3D(Basis(Vector3.RIGHT, PI/2), Vector3(.2, 1.92, z)))
		_structure.turn(Vector3(.2, 0, z), Vector3.UP, [IRON, Vector2(.3, 0), Vector2(.3, .02), Vector2(.292, .028),
				Vector2(.25, .032), Vector2(.24, .042), Vector2(.24, .075), Vector2(.216, .085)], 28)
		_structure.turn(Vector3(.2, 3.13, z), Vector3.UP, [PIPE, Vector2(.216, 0), Vector2(.242, .012), Vector2(.242, .25)], 28)
	for z: float in [-9.0, -16.5]:
		# It ends as a dome in the drum on the lid, just past the end of the room's own box.
		_structure.turn(Vector3(.02, 3.4, z), Vector3.RIGHT, [PIPE, Vector2(.216, 0), Vector2(.216, 4.485), Vector2(.205, 4.53),
				Vector2(.16, 4.57), Vector2(.08, 4.587), Vector2(0, 4.59)], 28)
		_structure.turn(Vector3(.56, 3.4, z), Vector3.LEFT, [PIPE, Vector2(.216, 0), Vector2(.242, .012), Vector2(.242, .35)], 28)
		for x: float in [0.818, 1.974, 2.81]:
			joint.stamp(_structure, Transform3D(Basis(Vector3.UP, -PI/2), Vector3(x, 3.4, z)))
		_boiler_riser(z)
	# The crossover from one boiler to the other, with a pair of brass flanges.
	_structure.strut(Vector3(4.5, 2.7, -9.3), Vector3(4.5, 2.7, -16.2), .202, PIPE, 28)
	for z: float in [-10.335, -14.995]:
		_structure.turn(Vector3(4.5, 2.7, z), Vector3.FORWARD, [GOLD, Vector2(.2, -.03), Vector2(.224, -.022), Vector2(.224, 0),
				Vector2(.28, 0), Vector2(.288, .01), Vector2(.288, .16), Vector2(.28, .17), Vector2(.224, .17),
				Vector2(.224, .192), Vector2(.2, .2)], 32)
		for i in 8:
			var out := Vector3.UP.rotated(Vector3.BACK, (i + .5) * TAU / 8) * .253 + Vector3(4.5, 2.7, z)
			_structure.rod(out + Vector3.BACK * .012, out + Vector3.FORWARD * .182, .014, SILVER, 6)


# The stack over a boiler: a gate valve in a copper body, then a rose at the ceiling.
func _boiler_riser(z: float) -> void:
	var at := Vector3(4.5, 4.813, z)
	_structure.strut(Vector3(4.5, 4.5, z), Vector3(4.5, 5.6, z), .14, PIPE, 26)
	_structure.turn(at, Vector3.UP, [COPPER, Vector2(.14, -.012), Vector2(.19, 0), Vector2(.196, .008), Vector2(.196, .034),
			Vector2(.19, .042), Vector2(.166, .044), Vector2(.172, .07), Vector2(.205, .1), Vector2(.215, .138),
			Vector2(.205, .176), Vector2(.172, .206), Vector2(.166, .232), Vector2(.19, .234), Vector2(.196, .242),
			Vector2(.196, .268), Vector2(.19, .276), Vector2(.14, .288)], 30)
	# The bonnet, the stem and the wheel stand out towards the corridor.
	at.y += .138
	_structure.turn(at, Vector3.RIGHT, [COPPER, Vector2(.13, .17), Vector2(.12, .24), Vector2(.1, .262), Vector2(.13, .264),
			Vector2(.13, .288), Vector2(.09, .294), Vector2(.06, .33), Vector2(.042, .34), Vector2(.042, .37),
			SILVER, Vector2(.02, .372), Vector2(.02, .46), Vector2(0, .464)], 20)
	at.x += .43
	_structure.hoop(at, Vector3.RIGHT, .165, .017, RED, 30, 8)
	_structure.turn(at, Vector3.RIGHT, [RED, Vector2(.04, -.016), Vector2(.04, .012), Vector2(.03, .018), Vector2(.02, .018)], 14)
	for i in 4:
		var out := Vector3.UP.rotated(Vector3.RIGHT, (i + .5) * PI/2)
		_structure.strut(at + out * .03, at + out * .16, .012, RED, 8)
	_structure.turn(Vector3(4.5, 5.79, z), Vector3.DOWN, [IRON, Vector2(.34, 0), Vector2(.34, .03), Vector2(.33, .044),
			Vector2(.22, .062), Vector2(.186, .09), Vector2(.18, .2), Vector2(.17, .216), Vector2(.14, .224)], 32)
	for i in 6:
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 6) * .285
		head(_structure, Vector3(4.5, 5.739, z) + out, Vector3.DOWN, .02, SILVER)


func _corridor() -> void:
	# Stay just inside the yellow paint. Shallow, dark expansion seams only.
	_structure.edge = 0.0
	var seam := Color("#593e42")
	for i in 3:
		_structure.box(Vector3(14.291 + i * 1.709, 0.002, -14.226),
				Vector3(0.026, 0.003, 26.524), seam)
	for i in 17:
		var z := -1.718 - 1.562 * i
		_structure.box(Vector3(16, 0.0027, z), Vector3(6.819, 0.003, 0.032), seam)
		for side: int in [-1, 1]:
			var x := 16 + side * 3.22
			_structure.box(Vector3(x, 0.003, z - 0.089), Vector3(0.077, 0.003, 0.078), STEEL)
	_structure.edge = .008
	_structure.made = MADE_PLATES
	for side: int in [-1, 1]:
		# An iron guard is bolted over the end of the lobby wall. It faces the hall.
		_structure.frame = Transform3D(Basis(Vector3.UP, PI), Vector3(16 + side * 5.992, 1.573, -6.8))
		plate(_structure, Vector3.ZERO, Vector2(0.195, 2.849), .03, .012, .005, IRON)
		for i in 4:
			head(_structure, Vector3(0, (i - 1.5) * .84, .03), Vector3.BACK, .014, STEEL, 10)
		_structure.frame = Transform3D.IDENTITY
	for y: float in [.24, 1.055]:
		_structure.panel(16.49, y, -29.984, 11.354, .105, STEEL)
	_security()
	_standpipe()
	_booth()
	_service_doors()
	_executive_door()
	_structure.made = MADE
	_vent_wall()
	_grid_wall()


func _vent_wall() -> void:
	_structure.frame = Transform3D(Basis.IDENTITY, Vector3(28.841, 0, -29.99))
	for y: float in [2.143, 3.494]:
		_vent(0, y, 4.562, 1.13)
	_structure.frame = Transform3D.IDENTITY


func _grid_wall() -> void:
	# Service aisle behind the console. Broad enamel panels give the
	# instruments a quiet background and leave the clerestory clear.
	var b := _structure
	b.frame = Transform3D(Basis.IDENTITY, Vector3(0, 0, -29.993))
	for y: float in [1.45, 3.15]:
		_vent(2.0, y, 1.9, 1.0)
	b.box(Vector3(7.16, 2.388, .014), Vector3(7.40, 4.54, .041), INK)
	for i in 4:
		var x := 4.412 + 1.832 * i
		plate(b, Vector3(x, 2.38, .034), Vector2(1.814, 4.47), .018, .012, .004, TEAL)
		for y: float in [.238, 3.949]:
			for side: int in [-1, 1]:
				head(b, Vector3(x + side * .81, y, .052), Vector3.BACK, .027, STEEL)
	for y: float in [1.046, 3.764, 4.436]:
		b.box(Vector3(7.144, y, .065), Vector3(7.44, .069, .053), IRON)
	b.frame = Transform3D.IDENTITY


# The entry shares the steelwork batch. Leave the centre of the counter
# open for the loose clipboard, and the last clock slot for the player's card.
func _security() -> void:
	var b := _structure
	b.edge = .003
	for side: int in [-1, 1]:
		b.frame = Transform3D(Basis(Vector3.UP, -side * PI/2), Vector3(16 + side * 5.9, 0, -3.40))
		for y: float in [.17, .98, 2.87]:
			b.box(Vector3(0, y, .013), Vector3(6.77, .092, .035), IRON)
		b.box(Vector3(0, 1.066, .012), Vector3(6.77, .066, .026), TEAL)
		if side < 0:
			_clock_rack()
		else:
			_passes()
	# Rolled metal corner trim and a ribbed front below the desk.
	b.frame = Transform3D(Basis.IDENTITY, Vector3(20.15, 0, -3))
	for s: int in [-1, 1]:
		b.box(Vector3(0, .961, s * .404), Vector3(3.108, .083, .017), IRON)
		b.box(Vector3(0, .976, s * .414), Vector3(3.112, .011, .009), SILVER)
		b.box(Vector3(s * 1.552, .96, 0), Vector3(.02, .081, .795), IRON)
		b.box(Vector3(s * 1.352, .504, 0), Vector3(.026, .828, .621), STEEL)
	b.box(Vector3(0, .079, 0), Vector3(2.738, .144, .625), IRON)
	plate(b, Vector3(0, .533, .296), Vector2(2.681, .747), .028, .014, .007, TEAL)
	for i in range(-8, 9):
		if absi(i) > 2:
			b.box(Vector3(.151 * i, .534, .331), Vector3(.053, .664, .031), SILVER)
	b.turn(Vector3(0, .542, .322), Vector3.BACK, [IRON, Vector2(.311, 0), Vector2(.311, .018),
			GOLD, Vector2(.296, .03), INK, Vector2(.268, .034), Vector2(0, .034)], 32)
	_trefoil(Vector3(0, .542, .354), .224, GOLD)
	# A deep little beige CRT, angled towards the guard behind the counter.
	b.frame = Transform3D(Basis(Vector3.UP, PI - .43), Vector3(21.046, 1, -2.986))
	lay(b, Vector3.ZERO, Vector2(.414, .314), .04, [IRON, Vector2(0, 0), Vector2(0, .049),
			STEEL, Vector2(-.045, .073), Vector2(-9, .073)])
	b.box(Vector3(0, .259, -.033), Vector3(.396, .337, .348), SILVER)
	plate(b, Vector3(0, .262, .079), Vector2(.529, .429), .172, .038, .017, IVORY)
	plate(b, Vector3(0, .282, .252), Vector2(.443, .32), .018, .032, .007, IRON)
	plate(b, Vector3(0, .282, .27), Vector2(.406, .287), .008, .047, .005, INK)
	for i in 7:
		b.panel(-.168 + i * .009, .382 - i * .021, .28, .033 + (i % 3) * .04, .006, TEAL)
		b.panel(.096, .382 - i * .021, .28, .043, .006, SILVER)
	b.panel(.182, .086, .254, .036, .017, TEAL)
	for i in 8:
		b.panel(0, .15 + i * .028, -.209, .285, .009, IRON)
	b.frame = Transform3D.IDENTITY
	b.edge = .008


func _passes() -> void:
	var b := _structure
	# Cover the pair of flat poster blocks with the visitor badge rack.
	_sign(Vector3(.3, 1.75, .012), Vector2(2.47, 1.109), .082, IRON, STEEL)
	b.lettering("VISITORS", Vector3(.3, 2.143, .086), 1.124, .144, IVORY)
	for i in 8:
		for j in 2:
			var p := Vector3(i * .274 - .66, 1.851 - j * .354, .096)
			head(b, p + Vector3.UP * .107, Vector3.BACK, .023, IRON)
			if i + 2 * j in [1, 5, 6]:
				continue
			b.panel(p.x, p.y, p.z, .165, .224, IVORY)
			b.panel(p.x, p.y + .058, p.z + .004, .159, .045, RED if j else TEAL)
			b.panel(p.x, p.y + .098, p.z + .009, .047, .055, IRON)
			b.lettering("%02d" % (1 + i + 8 * j), p + Vector3(0, -.043, .006), .121, .077, INK)
	# The extinguisher, with a pressure dial and a hanging rubber hose.
	var at := Vector3(-2.296, .452, .202)
	b.turn(at, Vector3.UP, [IRON, Vector2(0, 0), Vector2(.141, 0), RED, Vector2(.16, .045),
			Vector2(.16, .581), Vector2(.145, .637), Vector2(.077, .691),
			IRON, Vector2(.047, .694), Vector2(.047, .792)], 18)
	b.turn(at, Vector3.UP, [IVORY, Vector2(.163, .23), Vector2(.163, .46)], 18)
	b.box(at + Vector3(0, .228, -.155), Vector3(.396, .1, .128), IRON)
	b.box(at + Vector3(.11, .792, 0), Vector3(.31, .043, .054), RED)
	b.turn(at + Vector3(0, .735, 0), Vector3.BACK, [IRON, Vector2(.056, 0), Vector2(.056, .106),
			IVORY, Vector2(.042, .111), Vector2(0, .111)], 12)
	stroke(b, at + Vector3(0, .735, .114), .78, 0, .034, .009, .003, INK)
	b.pipe(Solids.bend([at + Vector3(0, .747, 0), at + Vector3(-.267, .747, 0),
			at + Vector3(-.20, .31, .105)], .116), .021, .022, INK, 8)
	b.turn(at + Vector3(-.201, .318, .101), Vector3(.121,-1,.2), [INK,
			Vector2(.035, 0), Vector2(.073, .176)], 10)


func _clock_rack() -> void:
	var b := _structure
	# Right on this face points north. The punch clock is at depth 3.60.
	_sign(Vector3(-.31, 1.516, .004), Vector2(1.84, .887), .036, IRON, TEAL)
	for i in 6:
		var x := -1.033 + .099 * i
		if i == 2:
			continue
		b.panel(x, 1.504, .089, .082, .18, IVORY)
		b.panel(x, 1.566, .094, .077, .016, COPPER)
		for j in 3:
			b.panel(x, 1.462 + j * .029, .094, .061, .004, IRON)
	for y: float in [1.42, 1.613]:
		b.box(Vector3(-.7, y, .098), Vector3(.799, .021, .017), STEEL)
	b.lettering("IN", Vector3(-.7, 1.728, .085), .21, .088, IVORY)
	b.lettering("OUT", Vector3(-.7, 1.333, .085), .27, .088, IVORY)
	# Brass edging around the live clock and rubber protection at the slot.
	var dial := Vector3(.2, 1.61, .152)
	b.hoop(dial, Vector3.BACK, .11, .008, SILVER, 20, 5)
	for i in 12:
		stroke(b, dial + Vector3.BACK * .004, i * PI/6, .084, .099, .006, .006, IRON)
	for side: int in [-1, 1]:
		plate(b, Vector3(.2 + side * .061, 1.4, .124), Vector2(.014,.135), .015, .006, .003, STEEL)


# Trim the three blank sides of the riser. The live rain gauge and the
# turning wheel on the east face still have their full contact area.
func _standpipe() -> void:
	var b := _structure
	b.frame = Transform3D(Basis.IDENTITY, Vector3(8.85, 0, -20.5))
	for y: float in [.138, .953, 2.164, 3.31]:
		b.box(Vector3(0, y, 0), Vector3(.546, .083, .65), IRON)
		for s: int in [-1,1]:
			for side: int in [-1,1]:
				head(b, Vector3(.191 * side, y, s * .325), Vector3.BACK * s, .022, STEEL)
	b.strut(Vector3(0, 3.395, 0), Vector3(0, 5.779, 0), .147, COPPER, 14)
	b.turn(Vector3(0, 3.393, 0), Vector3.UP, [IRON, Vector2(.222, 0), Vector2(.222, .089),
			STEEL, Vector2(.189, .103), Vector2(.183, .197), Vector2(.142, .201)], 14)
	for s: int in [-1,1]:
		b.frame = Transform3D(Basis(Vector3.UP, PI if s < 0 else 0.), Vector3(8.85, 0, -20.5 + s*.3))
		plate(b, Vector3(0, 1.555, -.004), Vector2(.396, .919), .024, .025, .005, STEEL)
		plate(b, Vector3(0, 1.706, .021), Vector2(.303, .306), .016, .007, .002, INK)
		_trefoil(Vector3(0, 1.717, .039), .14, GOLD)
		for i in 4:
			b.panel(0, 1.234 + i * .06, .023, .271, .032, INK)
	b.frame = Transform3D.IDENTITY


# The two leaves are already in their pockets. The booth walls, the width
# of the entrance and both sight lines through the sides live in the room spec.
func _booth() -> void:
	var b := _structure
	b.made = MADE
	b.frame = Transform3D(Basis.IDENTITY, Vector3(8, 0, -23.10))
	for y: float in [3.20, 4.36]:
		b.box(Vector3(0, y, .012), Vector3(8.99, .113, .106), IRON)
	b.box(Vector3(0, 3.673, .040), Vector3(3.16, .657, .092), INK)
	for side: int in [-1, 1]:
		b.box(Vector3(2.279 * side, 1.571, .013), Vector3(.116, 3.14, .097), IRON)
		_shutter(3.339 * side, 2.012, 3.035, side)
		_beacon(2.506 * side, 3.628)
		# Opening above the return desk. The inner and outer lips meet
		# through the wall. Nothing stands in the sight line.
		var x := 4.4 * side
		for d: float in [.48, 4.16]:
			b.box(Vector3(x, 2.60, -d), Vector3(.194, 1.564, .111), IRON)
		for y: float in [1.894, 3.30]:
			b.box(Vector3(x, y, -2.35), Vector3(.21, .107, 3.73), IRON)
			b.box(Vector3(x, y + .046, -2.35), Vector3(.222, .02, 3.73), STEEL)
		for d: float in [1.72, 2.99]:
			b.box(Vector3(x, 2.593, -d), Vector3(.144, 1.30, .061), IRON)
		b.box(Vector3(x, 4.365, -2.30), Vector3(.204, .132, 4.52), IRON)
		b.box(Vector3(x, .173, -2.355), Vector3(.172, .118, 4.36), IRON)
		b.box(Vector3(x, 1.30, -2.355), Vector3(.174, .066, 4.36), SILVER)
	# Grid over the operator, with the centre bay clear for the two tubes.
	for i in range(-3, 4):
		b.box(Vector3(i * 1.36, 4.392, -2.334), Vector3(.032, .021, 4.19), IRON)
	for d: float in [.26, 1.3, 2.34, 3.39, 4.44]:
		b.box(Vector3(0, 4.388, -d), Vector3(8.80, .024, .032), IRON)
	for x: float in [-2.72, 2.72]:
		b.box(Vector3(x, 4.353, -2.02), Vector3(.515, .073, 2.804), IRON)
		for off: float in [-.11, .11]:
			b.rod(Vector3(x + off, 4.31, -.72), Vector3(x + off, 4.31, -3.32), .052, IVORY, 8)
	b.frame = Transform3D.IDENTITY


# The black waist band and the three yellow vanes recur on the service
# doors and on the two halves of the entry to the console.
func _shutter(x: float, w: float, h: float, side: int) -> void:
	var b := _structure
	var save := b.frame
	b.frame = save.translated_local(Vector3(x, .035, 0))
	plate(b, Vector3(0, h * .5, .002), Vector2(w, h), .041, .036, .009, IRON)
	plate(b, Vector3(0, h * .5, .041), Vector2(w - .118, h - .118), .026, .022, .006, TEAL)
	b.panel(0, h * .385, .071, w - .119, h * .223, INK)
	# Each painted stripe ends at the edge of the black field.
	for i in 3:
		var dx := w * .227
		var p := Vector3(dx * (i - 1 - side * .369), h * .281, .075)
		var right := Vector3.RIGHT * dx * .266
		var up := Vector3(dx * side * .738, h * .208, 0)
		b.face(p - right, p + right, p + right + up, GOLD, p - right + up)
	_trefoil(Vector3(0, h * .724, .069), minf(w * .27, h * .182), GOLD)
	for edge: int in [-1, 1]:
		for y: float in [.123, h - .134]:
			head(b, Vector3((w * .5 - .128) * edge, y, .067), Vector3.BACK, .02, STEEL)
	var pull := Vector3((.245 - .5 * w) * side, h * .383, .075)
	for s: int in [-1, 1]:
		b.rod(pull + Vector3.UP * s * .167, pull + Vector3(0, s * .167, .078), .023, IRON)
	b.rod(pull + Vector3(0, -.187, .078), pull + Vector3(0, .187, .078), .026, SILVER, 10)
	b.frame = save


func _trefoil(at: Vector3, r: float, color: Color) -> void:
	var b := _structure
	for layer in 2:
		var paint := INK if layer == 0 else color
		var centre := at + Vector3.BACK * .006 * layer
		var delta := layer * .038
		b.turn(centre, Vector3.BACK, [paint, Vector2(r * (.178 - delta), 0), Vector2(0, 0)], 16)
		for k in 3:
			var start := k * TAU / 3 + delta
			var step := (PI / 3 - delta * 2) / 8.
			for j in 8:
				var a := Vector3.RIGHT.rotated(Vector3.BACK, start + j * step) * r
				var z := a.rotated(Vector3.BACK, step)
				var inner := .262 + delta
				b.face(centre + a * inner, centre + a * (1 - delta), centre + z * (1 - delta), paint, centre + z * inner)


func _beacon(x: float, y: float) -> void:
	var b := _structure
	plate(b, Vector3(x, y, 0), Vector2(.372, .193), .133, .036, .017, IRON)
	var p := Vector3(x, y, .217)
	b.turn(p, Vector3.UP, [IRON, Vector2(0, -.128), Vector2(.164, -.128), Vector2(.184, -.104),
			Vector2(.184, -.05), SILVER, Vector2(.167, -.042), Vector2(.167, -.015),
			RED, Vector2(.145, 0), Vector2(.14, .144), Vector2(.125, .18), Vector2(.094, .207), Vector2(0, .22)], 18)
	b.ball(p + Vector3(-.071,.132,.119), Vector3(.022,.05,.012), IVORY, 8, 4)


func _service_doors() -> void:
	var b := _structure
	b.frame = Transform3D(Basis.IDENTITY, Vector3(16, 0, -29.992))
	plate(b, Vector3(0, 1.234, 0), Vector2(2.944, 2.45), .046, .045, .01, INK)
	b.frame.origin.z += .045
	for s: int in [-1, 1]:
		_shutter(s * .692, 1.372, 2.344, s)
		b.box(Vector3(s * 1.492, 1.231, -.006), Vector3(.123, 2.452, .158), STEEL)
	b.frame = Transform3D(Basis.IDENTITY, Vector3(18.06, 0, -29.98))
	_beacon(0, 2.04)
	plate(b, Vector3(0, 1.37, -.025), Vector2(.227, .413), .073, .029, .008, IRON)
	for i in 2:
		b.turn(Vector3(0, 1.45 - i * .16, .05), Vector3.BACK, [STEEL, Vector2(.062, 0),
				Vector2(.056, .018), RED if i else GOLD, Vector2(.041, .02), Vector2(0, .029)], 12)
	b.frame = Transform3D.IDENTITY


# Carry the office joinery out to the landing. A brass fan in the
# pediment picks up the fanlight on the inside of the door.
func _executive_door() -> void:
	const WOOD := Color("62302a")
	const EDGE := Color("9e5734")
	const DARK := Color("321b24")
	var b := _structure
	b.made = {WOOD:"mahogany", DARK:"mahogany", EDGE:"mahogany", GOLD:"brass", INK:"painted_wood"}
	b.frame = Transform3D(Basis.IDENTITY, Vector3(24, 0, -29.759))
	for s: int in [-1, 1]:
		var x := 1.25 * s
		b.box(Vector3(x, 1.453, -.094), Vector3(.416, 2.9, .254), WOOD)
		for i in range(-2, 3):
			b.rod(Vector3(x + i * .065, .29, .024), Vector3(x + i * .065, 2.39, .024), .021, EDGE, 8)
		for y: float in [.18, 2.425]:
			b.box(Vector3(x, y, -.069), Vector3(.463, .262, .287), DARK)
			b.box(Vector3(x, y + .102, -.066), Vector3(.481, .056, .305), EDGE)
			b.box(Vector3(x, y - .044, -.061), Vector3(.471, .018, .299), GOLD)
	b.box(Vector3(0, 2.634, -.04), Vector3(2.975, .50, .19), WOOD)
	b.box(Vector3(0, 2.915, -.058), Vector3(3.19, .153, .307), DARK)
	b.box(Vector3(0, 2.817, .072), Vector3(3.076, .051, .077), EDGE)
	var at := Vector3(0, 2.94, -.17)
	var foot := at + Vector3.BACK * .13
	var arch := PackedVector3Array()
	for i in 25:
		var a := Vector3.RIGHT.rotated(Vector3.BACK, i * PI / 24.)
		arch.append(foot + a * .866)
		if i:
			b.face(foot, arch[i-1], arch[i], DARK)
	b.pipe(arch, .056, .056, EDGE, 8)
	for i in range(-3, 4):
		stroke(b, at + Vector3.BACK * .135, i * PI / 8., .05, .80, .022, .025, GOLD)
	head(b, at + Vector3.BACK * .139, Vector3.BACK, .136, GOLD, 16)
	# The existing runner continues through the door to the office rug.
	for s: int in [-1, 1]:
		for off: float in [.922, .994]:
			b.box(Vector3(s * off, .008, 1.06), Vector3(.027, .003, 2.19), GOLD)
	b.frame = Transform3D.IDENTITY
	b.made = MADE


func _windows() -> void:
	# The executive wing abuts the north wall at x=18. End the
	# clerestory just before it so no pane looks into a solid wall.
	_window(Transform3D(Basis.IDENTITY, Vector3(14.3915, 2.578, -29.996)), 6.717, 2.782, 5)
	_window(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0.006, 3.824, -13.208)), 15.854, 1.637, 10)
	_structure.frame = Transform3D.IDENTITY


func _window(frame: Transform3D, w: float, h: float, panes: int) -> void:
	_structure.frame = frame
	_structure.box(Vector3(0, 0, 0.139), Vector3(w + 0.216, 0.134, 0.275), STEEL)
	_structure.box(Vector3(0, h, 0.098), Vector3(w + 0.176, 0.133, 0.192), IRON)
	_structure.box(Vector3(0, h * 0.464, 0.138), Vector3(w, 0.053, 0.067), IRON)
	for i in panes + 1:
		var x := (float(i) / panes - 0.5) * w
		_structure.box(Vector3(x, h / 2, 0.126), Vector3(0.106, h, 0.104), IRON)
		_structure.box(Vector3(x, h / 2, 0.182), Vector3(0.046, h, 0.032), STEEL)
		for y: float in [0.159, h - 0.161]:
			_structure.box(Vector3(x, y, 0.194), Vector3(0.07, 0.09, 0.02), SILVER)
			head(_structure, Vector3(x, y, 0.204), Vector3.BACK, .02, SILVER)
