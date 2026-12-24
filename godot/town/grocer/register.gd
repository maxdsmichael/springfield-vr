# The two readouts show the same amount, in cents. Only key presses
# and changes to the store's power supply update the LED segments.
extends Node3D

const Solids := preload("res://town/exteriors/solids.gd")
const ShowVoice := preload("res://lib/show_voice.gd")
const KEYS := ["7","8","9","4","5","6","1","2","3","clear","0","cash"]
const MASK := [63, 6, 91, 79, 102, 109, 125, 7, 127, 111]
const POS := [Vector2(0,1),Vector2(.56,.5),Vector2(.56,-.5),Vector2(0,-1),
		Vector2(-.56,-.5),Vector2(-.56,.5),Vector2.ZERO]
const INK := Color("271d2b")
const COIN := Color("c2c0b7")
const BRASS := Color("e3ad54")
const PAPER := Color("fff6df")
const NOTE := Color("acbc8a")
const GREEN := Color("55724d")
const TRAY := Color("61403d")
# The same paints as on the plain boxes in rooms/kwik/spec.json.
const CASE := Color("583835")
const BODY := Color("49312f")
const HEAD := Color("422e36")
const BOARD := Color("382635")
const CAPS := {"clear": Color("d24439"), "cash": Color("ffce54")}
const CAP := Color("fff2d3")
# What each colour is painted on (docs/materials.md): the till, the notes, the coins and the dark readouts.
const MADE := {INK: "dull_plastic", TRAY: "dull_plastic", Color("281f22"): "dull_plastic", BOARD: "dull_plastic",
		CASE: "painted_metal", BODY: "painted_metal", HEAD: "painted_metal", CAP: "plastic",
		Color("d24439"): "plastic", Color("ffce54"): "plastic",
		NOTE: "paper", GREEN: "paper", Color("a9cb90"): "paper", PAPER: "paper",
		BRASS: "brass", COIN: "steel", Color("162529"): "glass"}
# Where the clerk speaks: behind the counter, a step along the aisle from whoever stands at the keys.
const CLERK := Vector3(10.1, 1.55, -3.2)
var drawer: Slide
var clerk: ShowVoice   # from the owner's own episodes. Without them the till only rings
var cents := 0
var _new_sale := true
var _block: String
var _powered := true
var _display := MultiMeshInstance3D.new()
var _segments := MultiMesh.new()
var _keys: Array[PushButton] = []


func setup(app: Node, site: Dictionary, origin: Vector3, paint: Material) -> void:
	global_position = origin
	var register: Node = app.house.get_node("kwik/cash register")
	var tray := register.find_child("moving register drawer",true,false) as MeshInstance3D
	drawer = tray.find_children("*","Slide",false,false)[0] as Slide
	drawer.shut_sound = "till_shut"
	clerk = ShowVoice.on(self, "kwik/till", CLERK)
	drawer.shut.connect(clerk.stop)
	app.house.tidying.connect(clerk.tidy)
	_money(tray, paint)
	for k: String in KEYS:
		var key := register.find_child("moving till key " + k,true,false) as MeshInstance3D
		var button := PushButton.on(key)
		# The rectangular caps are 44 mm apart along the short axis.
		# The default circumscribed targets overlap neighbouring rows.
		button.radius = .021
		_keys.append(button)
		button.pressed.connect(_pressed.bind(k))
		# A hollow cap just as big as the plain box it replaces, so the finger finds it in the same place.
		var bounds := key.mesh.get_aabb()
		var up := Basis(Vector3.FORWARD, Vector3.LEFT, Vector3.UP)
		var cap := Solids.new()
		cap.made = MADE
		cap.frame = Transform3D(up, bounds.get_center() - Vector3.UP * bounds.size.y * .5)
		slab(cap, Vector3.ZERO, Vector3(bounds.size.z, bounds.size.x, bounds.size.y), .006, .004, CAPS.get(k, CAP), .0012)
		key.mesh = cap.mesh_with(paint)
		key.set_surface_override_material(0, null)
		var legend := Solids.new()
		legend.frame = Transform3D(up, bounds.get_center() + Vector3.UP * (bounds.size.y * .5 + .0002))
		legend.lettering(k.to_upper(), Vector3.ZERO, .054, .02, INK)
		legend.bake(key,"Legend",paint,15)
	_readouts(paint)
	_block = site.block
	app.grid.power_changed.connect(_power)
	_power(_block,app.grid.has_power(app.index.kwik))


func _money(tray: MeshInstance3D, paint: Material) -> void:
	# All notes and coin stacks ride in a single insert attached to the sliding mesh.
	var insert := Solids.new()
	insert.made = MADE
	var home := tray.global_transform.affine_inverse() * global_transform
	insert.frame = home
	insert.box(Vector3(9.233,.988,-2.056), Vector3(.295,.014,.302), INK)
	insert.edge = .0015
	for i in 5:
		insert.box(Vector3(9.243,1.01,-1.91 - i * .073),Vector3(.273,.030,.005),TRAY)
	insert.box(Vector3(9.293,1.007,-2.056),Vector3(.008,.028,.299),INK)
	insert.edge = 0.0
	for i in 4:
		var z := -1.9465 - i * .073
		_notes(insert, home * Transform3D(Basis(Vector3.FORWARD, Vector3.LEFT, Vector3.UP), Vector3(9.214, .995, z)), i)
		insert.frame = home
		# A change well is hollow, to scoop the coins out with a finger.
		var well: Array[PackedVector3Array] = []
		for p: Vector2 in [Vector2(9.381, 1.016), Vector2(9.379, 1.005), Vector2(9.372, .9975), Vector2(9.361, .9955),
				Vector2(9.317, .9955), Vector2(9.306, .9975), Vector2(9.299, 1.005), Vector2(9.297, 1.016)]:
			well.append(PackedVector3Array([Vector3(p.x, p.y, z + .034), Vector3(p.x, p.y, z - .034)]))
		sheet(insert, well, [TRAY])
		var coin := BRASS if i == 0 else COIN
		for n in 2:
			_coins(insert, Vector3(9.319+n*.034, .9957, z + (n-.5)*.027), 2 + (i + n * 3) % 6, coin)
		_coins(insert, Vector3(9.32 + i * .001, .9957, z + .0185), 1, coin)
	# The front laps over both cheeks, so no gap shows round it when the till is shut.
	insert.frame = home * Transform3D(Basis(Vector3.UP, PI * .5), Vector3(9.397, .984, -2.056))
	slab(insert, Vector3.ZERO, Vector3(.348, .11, .011), .01, .004, CASE)
	border(insert, Vector3(0, 0, .0115), Vector2(.322, .084), .006, .002, BRASS)
	insert.turn(Vector3(0, .006, .0105), Vector3.BACK, [BRASS, Vector2(.0125, 0), Vector2(.0125, .002), Vector2(.0108, .0036),
			Vector2(.0088, .0036), Vector2(.0078, .0026), Vector2(0, .0026)], 20)
	ink(insert, Transform2D(0, Vector2(0, .006)) * Solids.plate(Vector2(.0028, .0105), .0013), .0136, INK)
	insert.bake(tray,"Change",paint,16)


# A bundle of notes under a wire clip. The two on top lie a little askew.
func _notes(b: Solids, foot: Transform3D, i: int) -> void:
	var h: float = [.013, .009, .021, .015][i]
	b.frame = foot
	slab(b, Vector3.ZERO, Vector3(.059, .128, h), .002, .0006, NOTE)
	b.pipe(Solids.bend([Vector3(-.012, .071, 0), Vector3(-.012, .071, h + .011), Vector3(-.012, -.004, h + .0032),
			Vector3(.012, -.004, h + .0032), Vector3(.012, .071, h + .011), Vector3(.012, .071, 0)], .006, .5), .0019, .0019, BRASS, 8)
	for n in 2:
		b.frame = foot * Transform3D(Basis(Vector3.BACK, (.035 - n * .05) * (1 if i % 2 else -1)), Vector3(0, 0, h + n * .0007))
		slab(b, Vector3.ZERO, Vector3(.057, .126, .0008), .0015, .0003, NOTE.lightened(.05 + n * .08))
	border(b, Vector3(0, 0, .0011), Vector2(.05, .119), .003, .0022, GREEN)
	for side: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		ink(b, oval(side.x * .0175, side.y * .052, .0045, .0045, 0, 10), .0011, GREEN)
	ink(b, oval(0, 0, .0175, .0225, 0, 20), .0011, GREEN)
	ink(b, oval(0, 0, .0148, .0195, 0, 20), .0013, Color("a9cb90"))
	ink(b, oval(0, .005, .0058, .0072, 0, 12), .0015, GREEN)
	ink(b, oval(0, -.0148, .0105, .011, 0, 10, 0, PI), .0015, GREEN)


# Of a stack of coins you see the milled edges and the face of the last one.
func _coins(b: Solids, foot: Vector3, count: int, tint: Color) -> void:
	for c in count:
		var at := foot + Vector3(sin(c * 2.4 + foot.z * 90.0), 0, cos(c * 1.7)) * .0008 + Vector3.UP * c * .002
		var coin := [tint.darkened(.15), Vector2(.0154, 0), Vector2(.016, .0004), Vector2(.016, .0015), tint, Vector2(.0154, .0019)]
		if c == count - 1:
			coin.append_array([Vector2(.0135, .0019), Vector2(.0128, .0014), Vector2(.0082, .0014), Vector2(.0066, .002), Vector2(0, .002)])
		b.turn(at, Vector3.UP, coin, 16)


# The room's plain boxes do the work. These are the castings round them: a rubber foot, two cheeks, the body, the
# keyboard and the display on its post.
func _casing(b: Solids) -> void:
	shell(b, Vector3(9.022, .92, -2.236), Vector3(9.388, .934, -1.876), .012, .003, INK)
	shell(b, Vector3(9.032, 1.038, -2.22), Vector3(9.202, 1.202, -1.892), .01, .009, BODY)
	shell(b, Vector3(9.202, 1.0345, -2.212), Vector3(9.383, 1.093, -1.9), .012, .007, BOARD)
	shell(b, Vector3(9.055, 1.243, -2.227), Vector3(9.153, 1.325, -1.937), .014, .012, HEAD)
	b.turn(Vector3(9.104, 1.2045, -2.107), Vector3.UP, [CASE, Vector2(.036, 0), Vector2(.036, .003), Vector2(.029, .009),
			Vector2(.0255, .02), Vector2(.0255, .04)], 18)
	for side: int in [-1, 1]:
		b.frame = Transform3D(Basis(Vector3.UP, PI * .5 * (1 - side)), Vector3(9.205, .988, -2.056 + side * .158))
		slab(b, Vector3.ZERO, Vector3(.382, .116, .027), .014, .006, CASE)
		border(b, Vector3(0, 0, .0275), Vector2(.352, .086), .008, .002, BRASS)
		# The clerk and the shopper each have a window on the total.
		b.frame = Transform3D(Basis(Vector3.UP, side * PI * .5), Vector3(9.104 + side * .0555, 1.284, -2.082))
		slab(b, Vector3.ZERO, Vector3(.276, .068, .0022), .01, .001, INK)
		slab(b, Vector3(0, 0, .0018), Vector3(.262, .054, .0007), .006, .0003, Color("162529"))
	b.frame = Transform3D(Basis(Vector3.FORWARD, Vector3.LEFT, Vector3.UP), Vector3(9.292, 1.095, -2.056))
	slab(b, Vector3.ZERO, Vector3(.272, .177, .0016), .007, .0008, INK)
	b.frame = Transform3D(Basis(Vector3.UP, PI * .5), Vector3(9.2065, 1.155, -2.056))
	slab(b, Vector3.ZERO, Vector3(.286, .054, .003), .009, .0015, Color("281f22"))
	border(b, Vector3(0, 0, .0034), Vector2(.275, .043), .006, .0016, BRASS)
	b.lettering("KWIK-E-MART", Vector3(0, 0, .0036), .203, .026, BRASS)
	# The back, towards the shopper: air slots and the sticker of the last service.
	b.frame = Transform3D(Basis(Vector3.UP, -PI * .5), Vector3(9.022, .986, -2.056))
	slab(b, Vector3.ZERO, Vector3(.316, .1, .004), .006, .0015, CASE.darkened(.18))
	b.frame = Transform3D(Basis(Vector3.UP, -PI * .5), Vector3(9.0275, 1.112, -2.056))
	slab(b, Vector3.ZERO, Vector3(.276, .095, .0035), .01, .0015, BOARD)
	for i in 8:
		ink(b, Transform2D(0, Vector2(-.112 + i * .018, 0)) * Solids.plate(Vector2(.0085, .062), .0042), .004, INK)
	ink(b, Transform2D(.03, Vector2(.082, .004)) * Solids.plate(Vector2(.068, .044), .004), .004, PAPER)
	for i in 3:
		b.panel(.08 - i * .004, .015 - i * .0105, .0045, .046 - i * .008, .0026, INK)


func _readouts(paint: Material) -> void:
	var surround := Solids.new()
	surround.made = MADE
	_casing(surround)
	# The receipt comes up in front of the display and curls over towards the clerk.
	surround.frame = Transform3D(Basis(Vector3.FORWARD, Vector3.LEFT, Vector3.UP), Vector3(9.1815, 1.2045, -1.972))
	slab(surround, Vector3.ZERO, Vector3(.118, .021, .005), .008, .002, INK)
	surround.frame = Transform3D(Basis(Vector3.UP, PI * .5), Vector3(9.1815, 1.2085, -1.972))
	var front: Array[PackedVector3Array] = []
	var behind: Array[PackedVector3Array] = []
	for p: Vector2 in [Vector2(0, 0), Vector2(-.001, .014), Vector2(-.002, .028), Vector2(0, .038), Vector2(.005, .045),
			Vector2(.012, .048), Vector2(.0195, .0465), Vector2(.025, .042)]:
		front.append(PackedVector3Array([Vector3(-.049, p.y, p.x), Vector3(.049, p.y, p.x)]))
		behind.append(PackedVector3Array([Vector3(.049, p.y, p.x), Vector3(-.049, p.y, p.x)]))
	sheet(surround, front, [PAPER])
	sheet(surround, behind, [PAPER])
	for row in 4:
		var width := .041 + (row%3)*.012
		surround.panel(-.041 + width / 2, .008 + .0062 * row, .0004, width, .0018, INK)
	surround.bake(self,"Readouts",paint,32)
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color = Color("8fffc1")
	var bar := BoxMesh.new()
	bar.size = Vector3.ONE
	bar.material = light
	_segments.transform_format = MultiMesh.TRANSFORM_3D
	_segments.mesh = bar
	_segments.instance_count = 2*(7*5+1)
	_display.multimesh = _segments
	_display.name = "Total"
	_display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_display.visibility_range_end = 24
	add_child(_display)


func _show() -> void:
	var count := 0
	for dir in [-1,1]:
		var value := cents
		var face := Transform3D(Basis(Vector3.UP,dir*PI/2),Vector3(9.104+dir*.0592,1.284,-2.082))
		for digit in 5:
			var mask: int = MASK[value % 10]
			var x := .087 - digit*.042 - (.009 if digit >= 2 else 0.0)
			for i in 7:
				if (mask & (1 << i)) == 0:
					continue
				var span := Vector3(.019,.0035,.002) if i in [0,3,6] else Vector3(.0035,.017,.002)
				var p: Vector2 = POS[i] * .021
				var local := Transform3D(Basis.from_scale(span),Vector3(x+p.x,p.y,0))
				_segments.set_instance_transform(count,face * local)
				count += 1
			value /= 10
			if digit >= 2 and value == 0:
				break
		var dot := Transform3D(Basis.from_scale(Vector3(.005,.005,.002)),Vector3(.02,-.02,0))
		_segments.set_instance_transform(count,face * dot)
		count += 1
	_segments.visible_instance_count = count


func _power(block: String, powered: bool) -> void:
	if block != _block:
		return
	_powered = powered
	_display.visible = powered
	cents = 0
	_new_sale = true
	if powered:
		_show()


func _pressed(_hand: XRController3D, key: String) -> void:
	Sounds.play("till_key", to_global(Vector3(9.29,1.1,-2.056)), -9.0)
	if not _powered:
		return
	if key == "cash":
		if drawer.body.freeze:  # only a shut drawer has a catch to lift
			Sounds.play("till_open", drawer.body.global_position, -4.0)
			clerk.say(.8)   # once the bell has died down
		drawer.spring_open(2.35)
		_new_sale = true
		return
	if _new_sale or key == "clear":
		cents = 0
	_new_sale = false
	if key != "clear" and cents < 10000:
		cents = cents * 10 + int(key)
	_show()


# From here on: the shapes that all fittings of the store share (grocer.gd, town/slush/slush.gd).

# A block with round corners whose front edge is rolled over: a key, a sign, the shell of a machine. `at` is the
# middle of its back, and its front looks along z. A dish makes the front hollow.
static func slab(b: Solids, at: Vector3, size: Vector3, corner: float, soft: float, tint: Color, dish := 0.0) -> void:
	var steps := 1 if soft < .002 else 2 if soft < .007 else 3
	var bends := 2 if corner < .008 else 3 if corner < .012 else 5
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for i in range(-1, steps + 2):
		var a := PI * .5 * clampi(i, 0, steps) / steps
		var inset := soft * (1.0 - cos(a))
		var z := 0.0 if i < 0 else size.z - soft * (1.0 - sin(a)) - (dish if i > steps else 0.0)
		var ring := PackedVector3Array()
		for p in Solids.plate(Vector2(size.x, size.y) - Vector2.ONE * inset * 2.0, maxf(corner - inset, .0001), bends):
			ring.push_back(at + (Vector3(0, 0, z) if i > steps else Vector3(p.x, p.y, z)))
		rings.push_back(ring)
		tints.push_back(tint)
	b.skin(rings, tints, Vector3.RIGHT if size.x > size.y else Vector3.UP)


# The same with a finished back, for what stands free: two halves, back to back.
static func board(b: Solids, at: Vector3, size: Vector3, corner: float, soft: float, tint: Color) -> void:
	var home := b.frame
	for turned: float in [0.0, PI]:
		b.frame = home * Transform3D(Basis(Vector3.UP, turned), at + Vector3(0, 0, size.z * .5))
		slab(b, Vector3.ZERO, Vector3(size.x, size.y, size.z * .5), corner, soft, tint)
	b.frame = home


# A soft skin standing round a plain box of the room, just big enough that the box's edges stay inside. What hangs
# over the edge of something else is rolled in underneath too.
static func shell(b: Solids, low: Vector3, high: Vector3, corner: float, soft: float, tint: Color, hangs := false) -> void:
	var grow := .293 * corner + .202 * soft + .0004
	var middle := (low + high) * .5
	var size := high - low
	var home := b.frame
	for way: int in ([1, -1] if hangs else [1]):
		b.frame = home * Transform3D(Basis(Vector3.RIGHT, -PI * .5 * way), middle if hangs else Vector3(middle.x, low.y, middle.z))
		slab(b, Vector3.ZERO, Vector3(size.x + grow * 2.0, size.z + grow * 2.0, size.y * (.5 if hangs else 1.0) + .3 * soft + .0004), corner, soft, tint)
	b.frame = home


# Something thin and bent, such as paper or foil. Each row runs from left to right and the lowest comes first. One
# colour for each strip between two rows, and the last one goes on.
static func sheet(b: Solids, rows: Array[PackedVector3Array], tints: Array[Color]) -> void:
	var wide := rows[0].size()
	var last := rows.size() - 1
	var normals: Array[PackedVector3Array] = []
	for j in rows.size():
		var line := PackedVector3Array()
		for i in wide:
			var across := rows[j][mini(i + 1, wide - 1)] - rows[j][maxi(i - 1, 0)]
			var up := rows[mini(j + 1, last)][i] - rows[maxi(j - 1, 0)][i]
			line.push_back((b.frame.basis * across.cross(up)).normalized())
		normals.push_back(line)
	for j in last:
		var first := b._points.size()
		for k in [j, j + 1]:
			for i in wide:
				b._points.push_back(b.frame * rows[k][i])
				b._normals.push_back(normals[k][i])
				b._colors.push_back(tints[mini(j, tints.size() - 1)])
		for i in range(first, first + wide - 1):
			b._indices.append_array([i, i + wide + 1, i + 1, i, i + wide, i + wide + 1])
		if b.made:
			b._piece(first, Vector3.UP, true)


# A line round a sign.
static func border(b: Solids, at: Vector3, size: Vector2, corner: float, width: float, tint: Color) -> void:
	var bends := 3 if corner < .012 else 5
	var outer := Solids.plate(size, corner, bends)
	var inner := Solids.plate(size - Vector2.ONE * width * 2.0, maxf(corner - width, .0001), bends)
	for i in outer.size():
		var k := (i + 1) % outer.size()
		b.face(at + Vector3(outer[i].x, outer[i].y, 0), at + Vector3(outer[k].x, outer[k].y, 0),
				at + Vector3(inner[k].x, inner[k].y, 0), tint, at + Vector3(inner[i].x, inner[i].y, 0))


# A flat shape printed on a front. What goes round a tin is cut into upright strips first, for curl() to bend.
static func ink(b: Solids, outline: PackedVector2Array, z: float, tint: Color, strip := 0.0) -> void:
	var pieces: Array[PackedVector2Array] = [outline]
	if strip > 0.0:
		var area := Rect2(outline[0], Vector2.ZERO)
		for p in outline:
			area = area.expand(p)
		pieces = []
		for i in ceili(area.size.x / strip):
			var left := area.position.x + i * strip
			pieces.append_array(Geometry2D.intersect_polygons(outline, PackedVector2Array([Vector2(left, area.position.y - .01),
					Vector2(left + strip, area.position.y - .01), Vector2(left + strip, area.end.y + .01), Vector2(left, area.end.y + .01)])))
	for piece in pieces:
		var first := b._points.size()
		for p in piece:
			b._points.push_back(b.frame * Vector3(p.x, p.y, z))
			b._normals.push_back(b.frame.basis.z.normalized())
			b._colors.push_back(tint)
		# Godot loses its way in shapes of a few millimetres, so it gets this one a hundred times as big.
		var corners := Geometry2D.triangulate_polygon(Transform2D(0, Vector2(100, 100), 0, Vector2.ZERO) * piece)
		for i in range(0, corners.size(), 3):
			b._indices.append_array([first + corners[i], first + corners[i + 2], first + corners[i + 1]])
		if b.made:
			b._piece(first, Vector3.RIGHT, true)


# An ellipse, or the part of it between two angles.
static func oval(x: float, y: float, w: float, h: float, tilt := 0.0, sides := 16, from := 0.0, to := TAU) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in sides + (0 if to - from > 6.28 else 1):
		out.push_back(Vector2(x, y) + (Vector2.from_angle(lerpf(from, to, float(i) / sides)) * Vector2(w, h)).rotated(tilt))
	return out


# Lay what was drawn flat since `first` round an upright tin. Its height over the paper stays.
static func curl(b: Solids, first: int, radius: float, axis := Vector3.ZERO) -> void:
	for i in range(first, b._points.size()):
		var p := b._points[i]
		var a := (p.x - axis.x) / radius
		b._points[i] = Vector3(axis.x, p.y, axis.z) + Vector3(0, 0, radius + p.z).rotated(Vector3.UP, a)
		b._normals[i] = b._normals[i].rotated(Vector3.UP, a)
