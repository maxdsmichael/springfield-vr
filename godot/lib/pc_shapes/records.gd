# The record player with its album, the keys of the piano and the organ, the keys and curly cords of the telephones, and the
# stand of the saxophone.
# Drawn in millimetres. Whoever draws a cord or lays out keys hands over metres.
const Drawn := preload("res://lib/pc_shapes/drawn.gd")

const DECK := Color(0.09, 0.27, 0.31)          # the old paints
const STAND := Color(0.45, 0.2, 0.5)
const SIGN := Color(0.16, 0.1, 0.3)
const STEEL := Color("#C3C9D0")
const BLACK := Color("#211D28")
const RUBBER := Color("#2B2730")
const BRASS := Color("#D9A441")
const FELT := Color("#8F6BA6")
const CREAM := Color("#F6EBCB")                # the prints on the album
const ORANGE := Color("#E8892B")
const RED := Color("#C8452F")
const TEAL := Color("#1E8C8C")
const RAW := Color("#D9CBA6")                  # the cut edge of card
const FIXINGS := {DECK: "dull_plastic", STEEL: "chrome", BLACK: "plastic", RUBBER: "rubber", BRASS: "brass", RED: "plastic", CREAM: "plastic"}

const PANEL := 1.5        # half as thick as one panel of the cover
const BAG := 1.1          # and as a paper sleeve
const WINDOW := 52.0      # the round hole in a sleeve

static var _meshes := {}  # drawings that more than one part wears
static var _paints := {}  # one for each room: its lamps dim it (House._paint)


class Sketch extends "res://lib/pc_shapes/drawn.gd":
	func _init(table := {}) -> void:
		made = table
		look(Vector3.RIGHT, Vector3.UP)

	# From now on x runs `across` and y runs `up`, for somebody who looks at that side of the part.
	func look(across: Vector3, up: Vector3, at := Vector3.ZERO) -> void:
		frame = Transform3D(Basis(across, up, across.cross(up)) * .001, at * .001)

	# Outlines above each other, as [how far it is moved in, height], and a Color changes the paint from there on.
	func stack(outline: PackedVector2Array, layers: Array, shut := true) -> void:
		_pile(layers, func(by: float) -> PackedVector2Array: return inset(outline, by), shut)

	# The same for a rectangle. Its corners stay round, however far its edge moves in.
	func slab(size: Vector2, radius: float, layers: Array, at := Vector2.ZERO, shut := true) -> void:
		_pile(layers, func(by: float) -> PackedVector2Array:
				return moved(plate(size - Vector2.ONE * by * 2.0, maxf(radius - by, minf(radius, 2.0)), 5), at), shut)

	func _pile(layers: Array, outline: Callable, shut: bool) -> void:
		var rings: Array[PackedVector3Array] = []
		var tints := PackedColorArray()
		var tint := Color.WHITE
		for layer: Variant in layers:
			if layer is Color:
				tint = layer
			else:
				rings.push_back(lift(outline.call(layer[0]), layer[1]))
				tints.push_back(tint)
		if shut:
			rings.push_back(tip(rings[-1]))
			tints.push_back(tint)
		skin(rings, tints)

	# A flat piece at this height.
	func flat(outline: PackedVector2Array, height: float, tint: Color, under := false) -> void:
		var first := _points.size()
		var out := frame.basis.z.normalized() * (-1.0 if under else 1.0)
		for p in outline:
			_points.push_back(frame * Vector3(p.x, p.y, height))
			_normals.push_back(out)
			_colors.push_back(tint)
		var corners := Geometry2D.triangulate_polygon(outline)
		if corners.is_empty():
			push_error("records.gd: an outline crosses itself, so this side of the part is open.")
		for i in range(0, corners.size(), 3):
			var a := corners[i]
			var b := corners[i + 1]
			var c := corners[i + 2]
			var left := (outline[b] - outline[a]).cross(outline[c] - outline[a]) > 0.0
			_indices.append_array([first + a, first + c, first + b] if left != under else [first + a, first + b, first + c])
		if made:
			_piece(first, Vector3.RIGHT, true)

	# A board with this outline and soft edges. Its corners must be rounder than its edges are soft.
	func board(outline: PackedVector2Array, back: float, front: float, soft: float, tint: Color) -> void:
		stack(outline, [tint, [soft + .3, back], [soft, back], [soft * .3, back + soft * .3], [0.0, back + soft], [0.0, front - soft],
				[soft * .3, front - soft * .3], [soft, front], [soft + .3, front]], false)
		var middle := inset(outline, soft + .3)
		flat(middle, back, tint, true)
		flat(middle, front, tint)

	# A strip that lies bent around something round: (wide, thick, long), with round edges. `place` answers where a spot of
	# it is: how far across, how far out, how far along.
	func bent(size: Vector3, tint: Color, place: Callable) -> void:
		var soft := size.y * .49
		var cut := fine(plate(Vector2(size.x, size.y), soft, 2), 9.0)
		var rings: Array[PackedVector3Array] = []
		var tints := PackedColorArray()
		var steps := ceili(size.z / 11.0)
		for k in range(-3, steps + 4):             # three rings round off each end
			var over := absi(k - clampi(k, 0, steps)) * PI / 6.0
			var along := lerpf(soft, size.z - soft, clampf(float(k) / steps, 0.0, 1.0)) + signf(k) * soft * sin(over)
			var ring := PackedVector3Array()
			for p in inset(cut, soft * (1.0 - cos(over))):
				ring.push_back(place.call(p.x, p.y, along - size.z * .5))
			rings.push_back(ring)
			tints.push_back(tint)
		skin(rings, tints)

	# One letter that is this tall, with no more corners than such a small one needs.
	func sign_of(letter: String, at: Vector3, tall: float, tint: Color) -> void:
		var text := TextMesh.new()
		text.font = ThemeDB.fallback_font
		text.font_size = 64
		text.curve_step = 4.0
		text.depth = 0
		text.text = letter
		var bounds := text.get_aabb()
		var by := tall / maxf(bounds.size.x, bounds.size.y)
		var corners := text.get_faces()
		for i in corners.size():
			corners[i] = at + (corners[i] - bounds.get_center()) * by
		for i in range(0, corners.size(), 3):
			face(corners[i], corners[i + 2], corners[i + 1], tint)

	# The same outline with points that are not too far apart.
	static func fine(outline: PackedVector2Array, step: float) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in outline.size():
			var to := outline[(i + 1) % outline.size()]
			var steps := maxi(1, ceili(outline[i].distance_to(to) / step))
			for k in steps:
				out.push_back(outline[i].lerp(to, float(k) / steps))
		return out

	static func lift(outline: PackedVector2Array, height: float) -> PackedVector3Array:
		var ring := PackedVector3Array()
		for p in outline:
			ring.push_back(Vector3(p.x, p.y, height))
		return ring

	# The middle of a ring, as often as it has points: that shuts a body.
	static func tip(ring: PackedVector3Array) -> PackedVector3Array:
		var middle := Vector3.ZERO
		for p in ring:
			middle += p / ring.size()
		var point := PackedVector3Array()
		point.resize(ring.size())
		point.fill(middle)
		return point

	static func inset(outline: PackedVector2Array, by: float) -> PackedVector2Array:
		if by == 0.0:
			return outline
		var out := PackedVector2Array()
		for i in outline.size():
			var along := (outline[(i + 1) % outline.size()] - outline[i - 1]).normalized()
			out.push_back(outline[i] + Vector2(-along.y, along.x) * by)
		return out

	# An outline with round corners. One radius serves every corner, or give one for each.
	static func round_off(points: Array, radius: Variant, step := .35) -> PackedVector2Array:
		var corners := points.map(func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, 0))
		var start: Vector3 = (corners[0] + corners[-1]) * .5
		var out := PackedVector2Array()
		for p in bend([start] + corners + [start], radius, step):
			out.push_back(Vector2(p.x, p.y))
		out.remove_at(out.size() - 1)
		return out

	static func circle(at: Vector2, radius: float, sides: int) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in sides:
			out.push_back(at + Vector2.from_angle(TAU * i / sides) * radius)
		return out

	static func oblong(from: Vector2, to: Vector2) -> PackedVector2Array:
		return PackedVector2Array([from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)])

	static func moved(outline: PackedVector2Array, by: Vector2) -> PackedVector2Array:
		return Transform2D(0.0, by) * outline

	static func mirrored(outline: PackedVector2Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p in outline:
			out.push_back(Vector2(-p.x, p.y))
		out.reverse()
		return out


# The part wears this drawing from now on. A room gives its light to the paints that its parts wear themselves.
static func _wear(part: MeshInstance3D, mesh: Mesh, owner: Node, house: Node = null) -> void:
	for i in part.get_surface_override_material_count():
		part.set_surface_override_material(i, null)
	part.mesh = mesh
	part.material_override = null
	var room: String = owner.get_meta("room").name if owner.has_meta("room") else ""
	if not _paints.has(room):
		_paints[room] = Drawn.paint().duplicate()
		_paints[room].remove_meta("stuff")
	part.set_surface_override_material(0, _paints[room])
	Stuff.show(part, 0)
	if house:
		_outline(part, house)


# The ink follows the new shape. The old creases do not fit it.
static func _outline(part: MeshInstance3D, house: Node) -> void:
	for child in part.get_children():
		if child is MeshInstance3D and child.material_override == house.ink_material:
			child.mesh = part.mesh
		elif child is MeshInstance3D and child.material_override == house.line_material:
			child.mesh = ArrayMesh.new()


# A place on the shelf, as the part has it.
static func _mm(shelf: Node3D, part: Node3D, at: Vector3) -> Vector3:
	return part.global_transform.affine_inverse() * (shelf.global_transform * at) * 1000.0


# A screw with a slot, `big` times as wide as 9 mm. The slot lies across `up`.
static func _screw(d: Sketch, at: Vector3, out: Vector3, up: Vector3, big: float, paint: Color) -> void:
	d.turn(at, out, [paint, Vector2(4.6, -.2) * big, Vector2(4.4, .7) * big, Vector2(3.2, 1.5) * big, Vector2(1.4, 1.9) * big, Vector2(0, 1.9) * big], 12 if big < .8 else 16)
	d.body(at + out * 1.3 * big, out, up, [BLACK, [0.0, Vector2(6.4, 1.0) * big, .2 * big], [.66 * big, Vector2(6.4, 1.0) * big, .2 * big]], 1)


# ---------- the record player ----------

static func player(r: Node) -> void:
	_lid(r)
	_deck(r)
	_tone_arm(r)
	_rest(r)
	_bezel(r)
	_stand(r, r.stands[0])
	for key: String in r.BUTTONS:
		_sign(r._part("moving record button " + key).get_node("sign"), r)
	_album(r)


# A cover blown out of one sheet of acrylic. Its edges are denser and catch the light, as in the real thing.
static func _lid(r: Node) -> void:
	var lid: MeshInstance3D = r.lid
	var d := Sketch.new()
	d.look(Vector3.RIGHT, Vector3.FORWARD)
	var face := Color(.64, .63, .64, .7)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for layer: Array in [[9.0, -1.0, face], [5.0, -2.4, face], [3.5, -6.0, face], [3.5, -76.8, face], [2.7, -77.5, Color.WHITE], [.8, -77.5, Color.WHITE],
			[0.0, -76.7, Color.WHITE], [0.0, -4.0, face], [.7, -1.0, Color.WHITE], [2.4, 1.2, Color.WHITE], [5.0, 2.5, Color.WHITE]]:
		rings.push_back(Sketch.lift(Sketch.plate(Vector2(504, 348) - Vector2.ONE * 2.0 * layer[0], 18.0 - layer[0], 6), layer[1]))
		tints.push_back(layer[2])
	rings.push_front(Sketch.tip(rings[0]))
	tints.insert(0, face)
	rings.push_back(Sketch.tip(rings[-1]))
	tints.push_back(face)
	d.skin(rings, tints)
	d.look(Vector3.RIGHT, Vector3.UP)
	d.body(Vector3(0, -74, 172), Vector3.BACK, Vector3.UP, [Color.WHITE, [0.0, Vector2(96, 5), 2.4], [6.0, Vector2(94, 5), 2.4], [8.6, Vector2(88, 3.6), 1.8],
			[9.6, Vector2(82, 1.6), .8]], 3)
	var paint := lid.get_surface_override_material(0) as StandardMaterial3D
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.albedo_color = Color(.72, .76, .86, .38)
	paint.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	paint.roughness = .3                       # any sharper, and the light on its thin edge breaks up into dashes
	lid.mesh = d.mesh_with(null)
	lid.set_surface_override_material(0, paint)
	lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outline(lid, r.app.house)
	for pane: MeshInstance3D in lid.find_children("record lid * pane", "MeshInstance3D", false, false):
		pane.hide()

	# What was its whole back is a slim rail now. It stands on a round bar, and the lid turns about the middle of that bar. So
	# the bar lies half in the deck at every angle, and no light comes through between them.
	var rail := lid.find_child("record lid hinge rail", false, false) as MeshInstance3D
	if rail == null:
		return
	var plum := Color("#48424F")
	d = Sketch.new({plum: "dull_plastic", STEEL: "chrome", BLACK: "dull_plastic"})
	var axis := _mm(r.shelf, rail, r.HINGE)
	axis.x = _mm(r.shelf, rail, r.DECK).x
	d.turn(axis + Vector3(-232, 0, 0), Vector3.RIGHT, [plum, Vector2(0, 0), Vector2(5.4, 0), Vector2(6.4, 1.0), Vector2(6.4, 463), Vector2(5.4, 464), Vector2(0, 464)], 24)
	d.body(Vector3(axis.x - 232, -28.3, .65), Vector3.RIGHT, Vector3.UP, [plum, [0.0, Vector2(4.7, 9.6), 1.6], [1.4, Vector2(7.1, 12), 1.8], [4.0, Vector2(7.7, 12.6), 1.8],
			[460.0, Vector2(7.7, 12.6), 1.8], [462.6, Vector2(7.1, 12), 1.8], [464.0, Vector2(4.7, 9.6), 1.6]], 3)
	d.body(Vector3(axis.x - 230, -34, -1.7), Vector3.RIGHT, Vector3.UP, [plum, [0.0, Vector2(2.9, 8), .4], [460.0, Vector2(2.9, 8), .4]], 1)       # joins the two: the lid's bright edge lies behind it
	for side: float in [-HINGES, HINGES]:         # the leaf of the lid goes round the foot of the rail to its knuckles
		var x := axis.x + side
		d.body(Vector3(x, -28.75, 4.2), Vector3.BACK, Vector3.UP, [STEEL, [0.0, Vector2(40, 12.6), 2.4], [1.2, Vector2(40, 12.6), 2.4], [1.7, Vector2(39, 11.6), 2.0]], 4)
		d.body(Vector3(x, -34.4, .95), Vector3.DOWN, Vector3.BACK, [STEEL, [0.0, Vector2(40, 8.9), .8], [.65, Vector2(40, 8.9), .8]], 2)
		for way: float in [-12.0, 12.0]:
			_screw(d, Vector3(x + way, -28.7, 5.8), Vector3.BACK, Vector3(way * .02, 1, 0).normalized(), .7, STEEL)
		for k: int in [1, 3]:
			_knuckle(d, Vector3(x, axis.y, axis.z), k)
	_wear(rail, d.mesh_with(null), r, r.app.house)


# One of the five rolls of a hinge. The first, the middle and the last one belong to the deck.
const HINGES := 146.0     # how far a hinge is from the middle

static func _knuckle(d: Sketch, at: Vector3, k: int) -> void:
	d.turn(at + Vector3(-20.0 + 8.15 * k, 0, 0), Vector3.RIGHT, [STEEL, Vector2(6.3, 0), Vector2(7.1, .5), Vector2(7.1, 6.9), Vector2(6.3, 7.4)], 18)


# The plate that everything stands on. It lies a hair above the case below it.
static func _deck(r: Node) -> void:
	var deck: MeshInstance3D = r.get_node("record deck")
	var d := Sketch.new(FIXINGS)
	d.look(Vector3.RIGHT, Vector3.FORWARD)
	var line := DECK.darkened(.5)
	var pale := DECK.lightened(.1)
	# the corners of the case below are sharp: rounder ones than these would let them look out
	d.slab(Vector2(499, 351), 5.5, [DECK, [0.0, -4.0], [0.0, 3.4], [.45, 4.5], [1.5, 5.25], [3.0, 5.5], [8.0, 5.5], line, [8.3, 5.0], [9.3, 5.0], DECK, [9.6, 5.5]])
	# a collar round the platter, and a gap for it to turn in
	var hub := _mm(r.shelf, deck, r.PLATTER)
	d.turn(Vector3(hub.x, -hub.z, 0), Vector3.BACK, [BLACK, Vector2(140, 5.62), Vector2(150.4, 5.62), STEEL, Vector2(150.6, 7.2), Vector2(151.1, 8.1), Vector2(152.2, 8.5), Vector2(153.3, 8.1),
			Vector2(153.7, 7.5), DECK.lightened(.2), Vector2(153.9, 7.5), Vector2(158.6, 7.5), Vector2(160.8, 7.1), Vector2(162.0, 6.4), Vector2(162.6, 5.4)], 80)
	# A lower board carries the arm, and in the far corner lies the ring for records with a large hole.
	var pivot := _mm(r.shelf, deck, r.PIVOT)
	d.slab(Vector2(62, 212), 15, [pale, [0.0, 5.3], [.2, 6.1], [.9, 6.6], [2.0, 6.7]], Vector2(pivot.x, -pivot.z - 68))
	d.turn(Vector3(-205, 124, 0), Vector3.BACK, [BLACK, Vector2(20.4, 5.62), Vector2(18.6, 5.62), STEEL, Vector2(18.6, 9.0), Vector2(17.8, 9.9), Vector2(10.4, 10.5), Vector2(9.4, 10.0),
			Vector2(4.4, 10.0), Vector2(3.8, 9.4), BLACK, Vector2(3.8, 5.7), Vector2(0, 5.7)], 32)
	# the fixed leaves of the hinges
	var axis := _mm(r.shelf, deck, r.HINGE)
	for x: float in [-HINGES, HINGES]:
		d.slab(Vector2(40, 24), 3.4, [STEEL, [0.0, 5.3], [0.0, 5.9], [.2, 6.2], [.6, 6.3]], Vector2(x, -axis.z - 13.3))
		for way: float in [-12.0, 12.0]:
			_screw(d, Vector3(x + way, -axis.z - 18.6, 6.2), Vector3.BACK, Vector3(way * -.03, 1, 0).normalized(), .7, STEEL)
		for k: int in [0, 2, 4]:
			_knuckle(d, Vector3(x, -axis.z, axis.y), k)
	for x: float in [-240.0, 240.0]:
		d.turn(Vector3(x, -166, 0), Vector3.BACK, [RUBBER, Vector2(4.0, 5.4), Vector2(4.0, 6.4), Vector2(3.0, 7.2), Vector2(0, 7.3)], 14)
	_wear(deck, d.mesh_with(null), r, r.app.house)


# A tube with an S bend, so that the head follows the groove all the way in. A round weight balances it behind the pivot.
static func _tone_arm(r: Node) -> void:
	var arm: MeshInstance3D = r.arm
	arm.set_meta("user_model", true)          # the case has a model of an arm: it does not come over this one (PCDetail)
	var foot := _mm(r.shelf, arm, r.PIVOT)
	var needle := _mm(r.shelf, arm, r.STYLUS)
	var high := foot.y + 11.8                  # the middle of the tube
	var on := Vector3(-.5, 0, .866)           # the way the head points
	var side := Vector3(.866, 0, .5)
	var head := Vector3(needle.x, high, needle.z) - on * 34.0
	var d := Sketch.new(FIXINGS)
	var x := foot.x
	var z := foot.z
	d.pipe(Sketch.bend([Vector3(x, high, z), Vector3(x - 1.2, high, z + 55), head - on * 72.0, head], [160, 70], .1), 4.7, 4.3, STEEL, 16)
	# the pivot: a drum with a cap, and the two pins that the tube rocks on
	d.turn(Vector3(x, foot.y - .2, z), Vector3.UP, [BLACK, Vector2(16.4, 0), Vector2(16.4, 1.6), STEEL, Vector2(15.6, 2.2), Vector2(15.6, 16.6), Vector2(14.8, 18.4), Vector2(13.0, 19.2),
			Vector2(7.2, 19.4), BLACK, Vector2(6.8, 18.8), Vector2(5.6, 18.8), STEEL, Vector2(5.4, 19.8), Vector2(4.4, 20.4), Vector2(0, 20.5)], 32)
	for way: float in [-1.0, 1.0]:
		d.turn(Vector3(x + 15.0 * way, high, z), Vector3(way, 0, 0), [STEEL, Vector2(4.6, 0), Vector2(4.6, 2.6), Vector2(3.8, 3.4), Vector2(2.0, 3.4), BLACK, Vector2(1.8, 2.8), Vector2(0, 2.8)], 14)
	# the weight, with the ring of its scale
	d.rod(Vector3(x, high, z), Vector3(x + .8, high, z - 24), 3.6, STEEL, 12)
	d.turn(Vector3(x + .7, high, z - 19.5), Vector3(.03, 0, -1), [BLACK, Vector2(5, 0), Vector2(11.2, 0), Vector2(11.8, .6), CREAM, Vector2(12.2, .8), Vector2(12.2, 4.6), Vector2(11.6, 5.2), BLACK,
			Vector2(10.8, 5.4), Vector2(10.8, 6.4), STEEL, Vector2(13.8, 6.6), Vector2(14.8, 7.6), Vector2(14.8, 20.0), Vector2(13.8, 21.4), Vector2(11.8, 22.0), BLACK, Vector2(11.2, 21.4),
			Vector2(5.4, 21.4), STEEL, Vector2(5.0, 22.4), Vector2(0, 22.6)], 32)
	for i in 12:                               # marks on it
		var a := TAU * i / 12.0
		var out := Vector3(cos(a), sin(a), .03 * cos(a))
		var at := Vector3(x + .8, high, z - 22.2) + out * 12.25
		var wide := Vector3(-sin(a), cos(a), 0) * .35
		var far := Vector3(0, 0, 1.0 if i % 3 else 1.7)
		d.face(at - wide - far, at + wide - far, at + wide + far, BLACK, at - wide + far)
	# the head: a collar to unscrew, the shell, the cartridge with its needle, and a lift for a finger
	d.turn(head - on * 13.0, on, [BLACK, Vector2(4.6, 0), Vector2(6.0, .3), Vector2(6.6, 1.2), Vector2(6.6, 4.2), STEEL, Vector2(6.2, 4.5), Vector2(6.2, 8.8), BLACK, Vector2(6.6, 9.1), Vector2(6.6, 11.8),
			Vector2(6.0, 12.7), Vector2(4.0, 13)], 20)
	d.body(head + Vector3(0, .6, 0), on, Vector3.UP, [BLACK, [-.5, Vector2(8.6, 6.6), 3.0], [3.0, Vector2(9.4, 7.0), 3.0], [8.0, Vector2(15.0, 7.4), 3.0], [11.5, Vector2(18.4, 7.4), 2.8],
			[15.0, Vector2(19.4, 7.2), 2.6], [38.0, Vector2(19.4, 5.8), 2.2], [42.4, Vector2(18.2, 5.0), 2.0], [44.6, Vector2(15.4, 3.4), 1.5]], 4)
	d.body(head + Vector3(0, -4.8, 0), on, Vector3.UP, [BLACK, [19.0, Vector2(12.0, 6.6), 1.2], [19.8, Vector2(13.6, 7.4), 1.4], [37.6, Vector2(13.6, 7.4), 1.4], [38.4, Vector2(12.4, 6.6), 1.2]], 3)
	d.body(head + Vector3(0, -7.6, 0), on, Vector3.UP, [RED, [26.0, Vector2(8.6, 3.6), 1.0], [26.6, Vector2(9.6, 4.2), 1.2], [38.6, Vector2(9.0, 3.6), 1.1], [40.4, Vector2(7.4, 2.4), .8]], 3)
	d.pipe(PackedVector3Array([head + on * 28.0 + Vector3(0, -9.0, 0), needle + Vector3(0, 1.5, 0) + on * .4]), .75, .55, STEEL, 8)
	d.pipe(PackedVector3Array([needle + Vector3(0, 2.4, 0), needle + Vector3(0, .9, 0), needle]), .8, .12, STEEL, 8)
	d.pipe(Sketch.flow([head + on * 26.0 + side * 8.0 + Vector3(0, 1.4, 0), head + on * 29.5 + side * 13.0 + Vector3(0, 1.8, 0), head + on * 33.0 + side * 17.6 + Vector3(0, 3.8, 0),
			head + on * 36.0 + side * 22.0 + Vector3(0, 8.6, 0), head + on * 37.4 + side * 25.4 + Vector3(0, 11.0, 0)], 4), 1.5, 1.3, STEEL, 10)
	d.ball(head + on * 37.4 + side * 25.4 + Vector3(0, 11.0, 0), Vector3.ONE * 1.7, STEEL, 12, 6)
	for w: float in [-5.6, 5.6]:
		d.turn(head + on * 27.0 + side * w + Vector3(0, 3.8, 0), Vector3.UP, [STEEL, Vector2(2.0, 0), Vector2(1.7, .7), Vector2(.8, 1.0), Vector2(0, 1.0)], 10)
	_wear(arm, d.mesh_with(null), r, r.app.house)


# A post with a cradle that is lined with rubber. Its side to the record is low, so that the arm gets over it.
static func _rest(r: Node) -> void:
	var rest := r.shelf.find_child("tone arm rest", true, false) as MeshInstance3D
	if rest == null:
		return
	var foot := _mm(r.shelf, rest, r.PIVOT) + Vector3(2.3, -14.4, 72)
	var tube := Vector3(foot.x, foot.y + 26.2, foot.z)
	var d := Sketch.new(FIXINGS)
	d.turn(foot, Vector3.UP, [STEEL, Vector2(8.6, -1), Vector2(8.6, .8), Vector2(7.8, 1.8), Vector2(4.6, 2.6), Vector2(3.6, 3.8), Vector2(3.4, 6.0), Vector2(3.4, 13.4), Vector2(4.6, 13.9),
			Vector2(5.0, 14.6), Vector2(5.0, 18.6)], 20)
	d.look(Vector3(.979, 0, -.2045), Vector3.UP, tube)        # square to the tube
	for part: Array in [[5.8, 8.6, 4.4, .9, STEEL], [4.9, 6.2, 5.2, .25, RUBBER]]:
		var near: float = part[0]
		var far: float = part[1]
		var tip := (far - near) * .5
		var cut := PackedVector2Array()
		for k in 13:                                          # outside, from the low lip under the tube to the high side
			cut.push_back(Vector2.from_angle(deg_to_rad(198.0 + 13.5 * k)) * far)
		for k in 5:
			cut.push_back(Vector2(near + tip, 5.5 if near > 5.0 else 4.6) + Vector2.from_angle(PI * k / 4.0) * tip)
		for k in 13:
			cut.push_back(Vector2.from_angle(deg_to_rad(360.0 - 13.5 * k)) * near)
		for k in range(1, 4):
			cut.push_back(Vector2.from_angle(deg_to_rad(198.0)) * (near + tip) + Vector2.from_angle(deg_to_rad(18.0 + 45.0 * k)) * tip)
		d.board(cut, -part[2], part[2], part[3], part[4])
	_wear(rest, d.mesh_with(null), r, r.app.house)


# A frame round the display, over the seam between its glass and the front of the case.
static func _bezel(r: Node) -> void:
	var frame := MeshInstance3D.new()
	frame.name = "display frame"
	var glass: Vector2 = r.DISPLAY_SIZE * 1000.0
	var d := Sketch.new(FIXINGS)
	# Wide enough for the dark plate that the case has here, which is larger than the glass and sits higher. Clear of the raised
	# line below it. Its inner edge lies over the glass.
	d.slab(glass + Vector2(8.4, 6.4), 2.3, [STEEL, [0.0, -1.4], [0.0, .8], [.3, 1.5], [.9, 1.8], [2.3, 1.8], [2.8, 1.5], BLACK, [2.9, 1.1], [4.0, .5], [4.7, .1]], Vector2(0, .4), false)
	r.readout.add_child(frame)
	_wear(frame, d.mesh_with(null), r)
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# The boards of the stand in one piece: a lip with a scoop, so that the front of a cover shows, and felt for it to stand on.
static func _stand(r: Node, stand: Dictionary) -> void:
	var boards: Array = stand.body.find_children("*", "MeshInstance3D", false, false)
	var d := Sketch.new({STAND: "painted_wood", FELT: "velvet", BRASS: "brass", BLACK: "dull_plastic"})
	d.look(Vector3.RIGHT, Vector3.FORWARD)
	d.stack(Sketch.moved(Sketch.plate(Vector2(334, 104), 9, 5), Vector2(0, 3)), [STAND, [1.2, 0.0], [0.0, 1.4], [0.0, 12.6], [.8, 14.3], [2.6, 15.0]])
	d.stack(Sketch.moved(Sketch.plate(Vector2(304, 64), 5, 4), Vector2(0, -12)), [FELT, [0.0, 14.8], [0.0, 15.5], [.5, 15.8]])
	d.look(Vector3.RIGHT, Vector3.UP)
	d.board(Sketch.round_off([Vector2(-170, 0), Vector2(170, 0), Vector2(170, 30), Vector2(92, 30), Vector2(62, 20), Vector2(-62, 20), Vector2(-92, 30), Vector2(-170, 30)],
			[4, 4, 11, 34, 34, 34, 34, 11], .2), 47, 55, 2.2, STAND)
	for x: float in [-136.0, 136.0]:
		_screw(d, Vector3(x, 15, 55), Vector3.BACK, Vector3(-.4, 1, 0).normalized(), 1.0, BRASS)
		# a bracket behind the back
		d.look(Vector3.FORWARD, Vector3.UP, Vector3(x * .82, 0, 0))
		d.board(Sketch.round_off([Vector2(28, 13), Vector2(52, 13), Vector2(49.5, 78), Vector2(44, 78)], 1.8), -5, 5, 1.2, STAND)
		d.look(Vector3.RIGHT, Vector3.UP)
	var back := Basis(Vector3.RIGHT, -.26)
	d.look(back.x, back.y, Vector3(0, 75, -45))
	d.board(Sketch.round_off([Vector2(-160, -66), Vector2(160, -66), Vector2(160, 65), Vector2(-160, 65)], [3, 3, 26, 26], .2), -4, 4, 2.2, STAND)
	_wear(boards[0], d.mesh_with(null), r, r.app.house)
	boards[0].transform = Transform3D(Basis.from_scale(Vector3(stand.width / r.STAND_WIDTH, 1, 1)), Vector3.ZERO)
	boards[1].hide()
	boards[2].hide()


# The symbols on a button in one piece, a little raised, with blunt corners.
static func _sign(symbol: Node3D, owner: Node) -> void:
	var d := Sketch.new({SIGN: "dull_plastic"})
	for part: MeshInstance3D in symbol.get_children():
		var size: Vector3 = part.mesh.size * 1000.0
		var half := Vector2(size.x, size.y) * .5
		var corners := [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(0, half.y)] if part.mesh is PrismMesh else \
				[Vector2(-half.x, -half.y), Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]
		var radius := .9 if part.mesh is PrismMesh else minf(half.x * .7, 1.0)
		d.frame = part.transform * Transform3D(Basis.from_scale(Vector3.ONE * .001), Vector3.ZERO)
		d.stack(Sketch.round_off(corners, radius, .5), [SIGN, [0.0, -.7], [0.0, .2], [.12, .38], [.4, .45]])
	var worn: MeshInstance3D = symbol.get_child(0)
	for i in range(symbol.get_child_count() - 1, 0, -1):
		symbol.get_child(i).free()
	worn.transform = Transform3D.IDENTITY
	_wear(worn, d.mesh_with(null), owner)


# ---------- the album ----------

const RECORD := """
shader_type spatial;
// A pressed record. One groove is finer than a hair, so what shows is the light on all of them: fans that stay by the window
// while the disc turns below them. Between two tracks and round the label it is smooth. The label is printed here too.

uniform vec4 tint : source_color;        // the light of the room (House._paint)
uniform vec4 vinyl : source_color;
uniform vec4 paper : source_color;
uniform bool pictured = false;           // a picture of its own lies on the label
uniform float starts[12];                // where a track begins, metres from the hole
uniform int gaps = 0;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

// The light that grooves of this direction throw back: sharp along them, wide across.
float fan(vec3 light, vec3 view, vec3 up, vec3 along, vec3 out_, float sharp) {
	vec3 h = normalize(light + view);
	float top = max(dot(up, h), 0.1);
	float a = dot(along, h) / (top * sharp);
	float b = dot(out_, h) / (top * 1.2);
	return exp(-a * a - b * b) * smoothstep(-0.05, 0.3, dot(up, light));
}

// Some rings are lighter than others. Finer than a pixel they melt away.
float rings(float r, float every, float pixel) {
	return (fract(sin(floor(r / every) * 78.233) * 43758.5453) - 0.5) * (1.0 - smoothstep(0.25, 0.7, pixel / every));
}

float line(float off, float half_wide, float pixel) {
	return clamp((half_wide - off) / pixel + 0.5, 0.0, 1.0) * min(half_wide * 2.0 / pixel, 1.0);
}

float bar(vec2 p, vec2 half_size, float pixel) {
	vec2 off = abs(p) - half_size;
	return clamp(0.5 - max(off.x, off.y) / pixel, 0.0, 1.0);
}

void fragment() {
	float r = length(at.xz);
	float pixel = max(fwidth(r), 0.000001);
	float side = at.y < 0.0 ? -1.0 : 1.0;
	mat3 to_eye = mat3(VIEW_MATRIX);
	mat3 turned = to_eye * mat3(MODEL_MATRIX);
	vec3 up = normalize(turned * vec3(0.0, side, 0.0));
	vec3 out_ = normalize(turned * vec3(at.x, 0.0, at.z));
	vec3 along = cross(up, out_);
	vec3 n = normalize(NORMAL);

	float cut = smoothstep(0.0605 - pixel, 0.0605 + pixel, r) * (1.0 - smoothstep(0.1455 - pixel, 0.1455 + pixel, r));
	for (int i = 0; i < gaps; i++) {
		cut *= 1.0 - line(abs(r - starts[i]), 0.0007, pixel);
	}
	// the last groove winds in to the label
	float lap = (r - 0.0530) / 0.0040 - atan(at.z * side, at.x) / TAU;
	float last = line(abs(fract(lap + 0.5) - 0.5) * 0.0040, 0.00022, pixel) * step(0.0528, r) * step(r, 0.0605);

	float light = fan(normalize(to_eye * vec3(0.80, 0.45, 0.40)), VIEW, up, along, out_, 0.17)
			+ 0.5 * fan(normalize(to_eye * vec3(-0.90, 0.50, -0.10)), VIEW, up, along, out_, 0.13);
	float grain = 1.0 + 1.3 * rings(r, 0.0067, pixel) + 0.9 * rings(r, 0.0021, pixel) + 0.9 * rings(r, 0.0007, pixel);
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n);
	float rim = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	float window = smoothstep(0.88, 1.0, dot(ray, vec3(-0.55, 0.35, 0.758)));
	vec3 sky = vec3(0.79, 0.88, 1.0);
	vec3 paint = vinyl.rgb + sky * (0.006 * grain * cut + cut * light * grain * 0.24 + (1.0 - cut) * (0.012 + light * 0.05) + last * (0.03 + light * 0.2)
			+ 0.10 * window * (1.0 - cut) + 0.08 * rim * rim * rim);
	float rough = mix(0.24, 0.42, cut);
	float shine = mix(0.28, 0.12, cut);      // a lamp shows in the fans, not as a round spot as well

	float label = 1.0 - smoothstep(0.0502 - pixel, 0.0502 + pixel, r);
	if (!pictured && label > 0.0) {
		vec2 p = vec2(at.x * side, -at.z) * 1000.0;
		float dot_ = pixel * 1000.0;
		float far = r * 1000.0;
		float beams = smoothstep(-dot_, dot_, cos(atan(p.x, p.y) * 10.0) * far / 10.0);
		float ink = beams * smoothstep(-dot_, dot_, p.y - 2.4) * smoothstep(-dot_, dot_, far - 12.0) * smoothstep(-dot_, dot_, 41.0 - far);
		ink = max(ink, line(abs(far - 45.0), 0.7, dot_));
		ink = max(ink, bar(p - vec2(0.0, 0.0), vec2(41.0, 1.2), dot_) * smoothstep(-dot_, dot_, far - 12.0));
		ink = max(ink, bar(p - vec2(0.0, -17.0), vec2(22.0, 1.7), dot_));
		ink = max(ink, bar(p - vec2(0.0, -24.0), vec2(15.0, 1.1), dot_));
		ink = max(ink, bar(p - vec2(0.0, -29.5), vec2(15.0, 1.1), dot_));
		vec3 printed = mix(paper.rgb, paper.rgb * vec3(0.80, 0.22, 0.42), ink);
		float dent = (far - 17.5) / 0.7;                       // the ring that the press leaves
		printed *= 1.0 - 0.10 * exp(-dent * dent) * min(1.4 / dot_, 1.0);
		paint = mix(paint, printed, label);
		rough = mix(rough, 0.62, label);
		shine = mix(shine, 0.3, label);
	}
	ALBEDO = paint * tint.rgb;
	ROUGHNESS = rough;
	SPECULAR = shine;
}
"""


# Drawn once the plain album is there with its pictures and its tracks.
static func _album(r: Node) -> void:
	_panel(r.album.body, r, r.COVER_COLOUR, [_sunrise.bind(1.0), _back])
	_panel(r.cover, r, r.COVER_COLOUR, [_front, _sunrise.bind(-1.0)])
	for i in r.sleeves.size():
		_sleeve(r.sleeves[i], r, r.LABEL_COLOURS[i])
	for i in r.discs.size():
		_record(r.discs[i].body, r, r.LABEL_COLOURS[i], _starts(r, r.discs[i].tracks.size()))


# The show's record, its sleeve and its stand. Their pictures are drawn already (lib/show_record_art.gd).
static func show_album(r: Node) -> void:
	_panel(r.show_album.body, r, r.ShowArt.GROUND, [])
	_record(r.show_disc.body, r, r.ShowArt.PAPER, _starts(r, r.show_disc.tracks.size()))
	if r.stands.size() > 1:
		_stand(r, r.stands[1])


# How far from the middle each track but the first begins.
static func _starts(r: Node, count: int) -> PackedFloat32Array:
	var middle: Vector2 = r._flat(r._at(r.PLATTER))
	var starts := PackedFloat32Array()
	for k in range(1, mini(count, 13)):
		starts.push_back(r._flat(r._stylus(lerpf(r.swing_first, r.swing_last, float(k) / count))).distance_to(middle))
	return starts


# What _slab() of the record player made for one flat thing: its body, and what lies on its two sides.
static func _layers(home: Node3D) -> Array:
	return home.find_children("*", "MeshInstance3D", false, false)


static func _record(home: Node3D, r: Node, label: Color, starts: PackedFloat32Array) -> void:
	var parts := _layers(home)
	var disc: MeshInstance3D = parts[0]
	if not _meshes.has("record"):
		var d := Sketch.new()
		d.turn(Vector3.ZERO, Vector3.UP, [Color.WHITE, Vector2(3.7, -.7), Vector2(50.4, -.7), Vector2(51.2, -.5), Vector2(146, -.5), Vector2(147.4, -.6), Vector2(150.4, -.6),
				Vector2(150.75, -.485), Vector2(150.97, -.185), Vector2(150.97, .185), Vector2(150.75, .485), Vector2(150.4, .6), Vector2(147.4, .6), Vector2(146, .5),
				Vector2(51.2, .5), Vector2(50.4, .7), Vector2(3.7, .7), Vector2(3.7, -.7)], 72)
		_meshes.record = d.mesh_with(null)
		_meshes.vinyl = Shader.new()
		_meshes.vinyl.code = RECORD
	var paint := ShaderMaterial.new()
	paint.shader = _meshes.vinyl
	paint.set_shader_parameter("tint", Color.WHITE)
	paint.set_shader_parameter("vinyl", r.VINYL_COLOUR)
	paint.set_shader_parameter("paper", label)
	paint.set_shader_parameter("gaps", starts.size())
	starts.resize(12)
	paint.set_shader_parameter("starts", starts)
	paint.set_shader_parameter("pictured", parts[1].mesh is PlaneMesh)
	disc.mesh = _meshes.record
	disc.material_override = paint
	_outline(disc, r.app.house)
	for face: MeshInstance3D in parts.slice(1):
		if not face.mesh is PlaneMesh:         # the plain round label: this one is printed on
			face.free()


# One panel of the cover: a pocket of card, printed on both sides where no picture of yours lies.
static func _panel(home: Node3D, r: Node, ground: Color, prints: Array) -> void:
	var parts := _layers(home)
	var d := Sketch.new({ground: "card", CREAM: "card", ORANGE: "card", RED: "card", TEAL: "card", RAW: "paper"})
	var half: float = r.JACKET * 500.0
	var sheet := _pocket(d, half, PANEL, ground, RAW)
	if home == r.album.body:                   # the spine: it shuts the gap between the two panels, open or closed
		d.rod(Vector3(-half, 1 - half, PANEL + .2), Vector3(-half, half - 1, PANEL + .2), 1.45, ground, 12)
	for i in 2:
		var face: MeshInstance3D = parts[1 + i]
		if (face.material_override as StandardMaterial3D).albedo_texture:
			_picture(face, parts[0], sheet, half, PANEL, i == 1)
			continue
		face.free()
		d.look(Vector3.LEFT if i else Vector3.RIGHT, Vector3.FORWARD)
		prints[i].call(d, Sketch.mirrored(sheet) if i else sheet, ground)
	_wear(parts[0], d.mesh_with(null), r, r.app.house)


# A paper sleeve. Its round windows show the label, and the ring round them says which disc belongs in it.
static func _sleeve(it: Dictionary, r: Node, label: Color) -> void:
	var parts := _layers(it.body)
	var paper: Color = r.SLEEVE_COLOUR
	var d := Sketch.new({paper: "paper", label: "paper"})
	var half: float = r.SLEEVE * 500.0
	var pictured := parts.slice(1).any(func(face: MeshInstance3D) -> bool: return face.material_override.albedo_texture != null)
	it.window = not pictured
	var sheet := _pocket(d, half, BAG, paper, paper.lightened(.3), 0.0 if pictured else WINDOW)
	for i in 2:
		var face: MeshInstance3D = parts[1 + i]
		if (face.material_override as StandardMaterial3D).albedo_texture:
			_picture(face, parts[0], sheet, half, BAG, i == 1)
			continue
		face.free()
		d.look(Vector3.LEFT if i else Vector3.RIGHT, Vector3.FORWARD)
		if not pictured:
			d.turn(Vector3.ZERO, Vector3.BACK, [label, Vector2(WINDOW + 6.0, BAG + .06), Vector2(WINDOW + 2.6, BAG + .06)], 64)
		if i:            # the flaps that hold it together are glued on behind
			var seam := paper.darkened(.16)
			for line: Array in [[Vector2(-half + 1, half - 17), Vector2(half - 20, half - 16.2)], [Vector2(-half + 1, -half + 16.2), Vector2(half - 20, -half + 17)],
					[Vector2(half - 20, -half + 16.2), Vector2(half - 19.2, half - 16.2)]]:
				d.flat(Sketch.oblong(line[0], line[1]), BAG + .05, seam)
	_wear(parts[0], d.mesh_with(null), r, r.app.house)


# Two sheets, and the fold that joins them on three sides. The right side is open. Answers the outline of a sheet.
static func _pocket(d: Sketch, half: float, thick: float, paint: Color, raw: Color, window := 0.0) -> PackedVector2Array:
	var card := .3
	var edge := half - thick
	d.look(Vector3.RIGHT, Vector3.FORWARD)
	var fold := Sketch.bend([Vector3(half, edge, 0), Vector3(-edge, edge, 0), Vector3(-edge, -edge, 0), Vector3(half, -edge, 0)], 2.0)
	var dark := paint.darkened(.55)
	_fold(d, fold, thick, card, paint, raw)
	var line := PackedVector2Array()
	for p in fold:
		line.push_back(Vector2(p.x, p.y))
	if window:                                    # and a dip for a thumb
		for i in 25:
			var t := i / 12.0 - 1.0
			line.push_back(Vector2(half - 4.8 * (1.0 + cos(t * PI)), 33.0 * t))
	var sheet := Sketch.fine(line, 26.0)          # points not too far apart, for the round window
	for up: Vector3 in [Vector3.FORWARD, Vector3.BACK]:
		d.look(Vector3.RIGHT, up)
		var low := Sketch.lift(sheet, thick - card)
		var high := Sketch.lift(sheet, thick)
		var rings: Array[PackedVector3Array] = [Sketch.tip(low), low, high, Sketch.tip(high)]
		if window:
			var hole := PackedVector2Array()
			for p in sheet:
				hole.push_back(p.normalized() * window)
			rings[0] = Sketch.lift(hole, thick - card)
			rings[3] = Sketch.lift(hole, thick)
			rings.push_back(rings[0])
		d.skin(rings, PackedColorArray([dark, dark, raw, paint, raw]).slice(0, rings.size()))
	return sheet


# The fold of a pocket along this line: half a tube of card, open towards the inside.
static func _fold(d: Sketch, line: PackedVector3Array, thick: float, card: float, paint: Color, raw: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	for i in line.size():
		var along := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var ring := PackedVector3Array()
		for k in 10:
			var a := PI * .5 - PI * .25 * (k if k < 5 else 9 - k)
			ring.push_back(line[i] + (Vector3(along.y, -along.x, 0) * cos(a) + Vector3.BACK * sin(a)) * (thick if k < 5 else thick - card))
		rings.push_back(ring)
	for i in 2:                                   # the cut ends
		var middle := PackedVector3Array()
		for k in 10:
			middle.push_back((rings[-i][k] + rings[-i][9 - k]) * .5)
		rings.insert(rings.size() if i else 0, middle)
	var tints := _same(paint, rings.size())
	for i: int in [0, 1, -1]:
		tints[i] = raw
	d.skin(rings, tints)


# Your picture on a panel or a sleeve, in the shape of the sheet that it is printed on.
static func _picture(face: MeshInstance3D, on: MeshInstance3D, sheet: PackedVector2Array, half: float, thick: float, under: bool) -> void:
	var side := -1.0 if under else 1.0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var places := PackedVector2Array()
	for p in sheet:
		points.push_back(Vector3(p.x, (thick + .05) * side, -p.y) * .001)
		normals.push_back(Vector3(0, side, 0))
		places.push_back(Vector2(p.x * side + half, half - p.y) / (half * 2.0))
	var corners := Geometry2D.triangulate_polygon(sheet)
	for i in range(0, corners.size(), 3):
		var left := (sheet[corners[i + 1]] - sheet[corners[i]]).cross(sheet[corners[i + 2]] - sheet[corners[i]]) > 0.0
		if left != under:
			var b := corners[i + 1]
			corners[i + 1] = corners[i + 2]
			corners[i + 2] = b
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = places
	arrays[Mesh.ARRAY_INDEX] = corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	face.mesh = mesh
	face.transform = on.transform
	Stuff.whole(face, "card")


# A shape printed on a sheet. Whatever hangs over the edge is cut off.
static func _print(d: Sketch, shape: PackedVector2Array, sheet: PackedVector2Array, tint: Color, layer := 1) -> void:
	for piece in Geometry2D.intersect_polygons(shape, sheet):
		d.flat(piece, PANEL + .04 * layer, tint)


# A road of four colours comes up from below, turns the corner and runs over the edge on to the back.
static func _road(d: Sketch, sheet: PackedVector2Array, mirror: bool) -> void:
	var hub := Vector2(8, -22)
	var tints := [RED, ORANGE, CREAM, TEAL]
	for i in 4:
		var near := 36.0 + 23.0 * i
		var band := PackedVector2Array([Vector2(hub.x - near, -200)])
		for k in 33:
			band.push_back(hub + Vector2.from_angle(PI - PI * .5 * k / 32.0) * near)
		band.append_array([Vector2(200, hub.y + near), Vector2(200, hub.y + near + 23.0)])
		for k in 33:
			band.push_back(hub + Vector2.from_angle(PI * .5 + PI * .5 * k / 32.0) * (near + 23.0))
		band.push_back(Vector2(hub.x - near - 23.0, -200))
		_print(d, Sketch.mirrored(band) if mirror else band, sheet, tints[i])


static func _front(d: Sketch, sheet: PackedVector2Array, ground: Color) -> void:
	_road(d, sheet, false)
	var sun := Vector2(72, -76)
	_print(d, Sketch.circle(sun, 54, 48), sheet, TEAL)
	_print(d, Sketch.circle(sun, 46.5, 48), sheet, ground, 2)
	_print(d, Sketch.circle(sun, 43.5, 48), sheet, TEAL, 3)
	_print(d, Sketch.circle(sun, 19, 32), sheet, CREAM, 4)
	_print(d, Sketch.circle(sun, 4, 16), sheet, RED, 5)
	_print(d, Sketch.oblong(Vector2(-151.4, -200), Vector2(-150.6, 200)), sheet, ground.darkened(.22))      # where it folds


static func _back(d: Sketch, sheet: PackedVector2Array, ground: Color) -> void:
	_road(d, sheet, true)
	for row in 7:                                 # the list of songs, without words
		var y := -8.0 - 16.0 * row
		var long: float = [72, 96, 84, 58, 92, 70, 80][row]
		var bar := func(x: float, wide: float, tint: Color) -> void:
			_print(d, Sketch.round_off([Vector2(x, y), Vector2(x + wide, y), Vector2(x + wide, y + 5), Vector2(x, y + 5)], 2.4, .5), sheet, tint)
		if row:
			bar.call(-138, 7, TEAL)
			bar.call(-125, long, RED)
		else:
			bar.call(-138, 100, TEAL)
	_print(d, Sketch.oblong(Vector2(150.6, -200), Vector2(151.4, 200)), sheet, ground.darkened(.22))


# Both halves of the open cover show one sunrise. Its middle is where they meet.
static func _sunrise(d: Sketch, sheet: PackedVector2Array, ground: Color, side: float) -> void:
	var hub := Vector2(-157.5 * side, -157.5)
	var rays := ground.lightened(.35)
	for k in 5:
		var a := deg_to_rad(5.0 + 20.0 * k)
		var b := a + deg_to_rad(10.0)
		var ray := PackedVector2Array([hub, hub + Vector2(cos(a) * side, sin(a)) * 480.0, hub + Vector2(cos(b) * side, sin(b)) * 480.0])
		if side < 0.0:
			ray.reverse()
		_print(d, ray, sheet, rays)
	var tints := [TEAL, CREAM, ORANGE, RED]
	for i in 4:
		_print(d, Sketch.circle(hub, 152.0 - 30.0 * i, 80), sheet, tints[i], 2 + i)


# ---------- keys of a piano ----------

const IVORY := Color(0.96, 0.95, 0.9)
const EBONY := Color(0.15, 0.135, 0.17)

# All keys of one keyboard in one mesh. Answers the first corner of each key, and where all the last one ends.
static func keys(bed: Node3D) -> PackedInt32Array:
	var wide: float = (bed.white_wide - bed.GAP) * 500.0
	var long: float = bed.depth * 1000.0
	var foot: float = -maxf(bed.high - bed.KEYBED_CLEAR, .012) * 1000.0
	# A white key ends in a lip that stands out over its front. Its top edges are just soft enough to catch the light.
	var white := Sketch.new({IVORY: "ivory"})
	var rings: Array[PackedVector3Array] = []
	for cut: Array in [[0.0, wide - .8, -1.4, -1.4, 0.0], [0.0, wide - .8, -.8, -2.0, .3], [-.25, wide - .3, -.28, -2.5, .6], [-.9, wide, 0.0, -2.7, .9], [-1.8, wide, 0.0, -2.7, .9],
			[-1.8, wide, 0.0, foot, .9], [-long, wide, 0.0, foot, .9]]:
		rings.push_back(_key_cut(cut[0], cut[1], cut[1], cut[2], cut[3], cut[4]))
	white.skin(rings, _same(IVORY, rings.size()), Vector3.BACK)
	# A black key is narrower at the top and slopes down to the player. It reaches down between the white ones.
	var black := Sketch.new({EBONY: "plastic"})
	var half: float = bed.white_wide * bed.BLACK_WIDE * 500.0
	var high: float = bed.BLACK_HIGH * 1000.0
	var nose: float = (bed.BLACK_LONG - bed.depth) * 1000.0
	var slope := .16
	var low := -9.0
	rings = []
	var cuts := PackedVector2Array()
	for t: float in [0.0, .33, .66, 1.0]:         # its front is a little round: a flat one is one patch of light from edge to edge
		cuts.push_back(Vector2(lerpf(nose + 4.4, nose - 6.2, t), lerpf(low, high - 1.6, t)) + Vector2(.88, .48) * 3.6 * t * (1.0 - t))
	cuts.append_array([Vector2(nose - 7.4, high - .45), Vector2(nose - 9.6, high), Vector2(nose - 12.0, high), Vector2(-long, high)])
	for cut in cuts:
		var ring := _key_cut(cut.x, half - low * slope, half - (cut.y - 1.2) * slope, cut.y, low, 1.2)
		if rings.size() < 4:                      # the slope: its two side edges are soft as well
			for i in 8:
				ring[i].z -= [1.4, 1.4, .4, 0.0, 0.0, .4, 1.4, 1.4][i]
			if rings.is_empty():
				for i in 8:
					ring[i].y = low
					ring[i].x = (half - low * slope - [0.0, 0.0, .4, 1.4, 1.4, .4, 0.0, 0.0][i]) * (-1.0 if i < 4 else 1.0)
		rings.push_back(ring)
	black.skin(rings, _same(EBONY, rings.size()), Vector3.BACK)
	var all := Drawn.new()
	var starts := PackedInt32Array()
	for k: int in bed.midi.size():
		starts.push_back(all._points.size())
		(white if k < bed.white_count else black).stamp(all, Transform3D(Basis.IDENTITY, Vector3((bed.spans[k].x + bed.spans[k].y) * .5, 0, 0)))
	starts.push_back(all._points.size())
	bed.keys.set_meta("points", all._points)
	_wear(bed.keys, all.mesh_with(null), bed)
	bed.keys.custom_aabb = bed.keys.mesh.get_aabb().grow(.012)
	# The felt below them gets a dark edge behind them: else the paint of the case shines through the slits.
	var felt: MeshInstance3D = bed.keys.get_node("piano keybed felt")
	var size: Vector3 = felt.mesh.size * 1000.0
	var tall: float = size.y - foot - .5
	var dark := Sketch.new()
	dark.look(Vector3.RIGHT, Vector3.FORWARD)
	dark.slab(Vector2(size.x, size.z), .5, [[0.0, -size.y * .5], [0.0, size.y * .5 - .4], [.4, size.y * .5]])
	dark.look(Vector3.RIGHT, Vector3.UP, Vector3(0, (tall - size.y) * .5, -size.z * .5))
	dark.slab(Vector2(size.x, tall), .2, [[0.0, -1.2], [0.0, -.2]])
	dark.dress(felt, "velvet")
	return starts


# A cut through a key at z: its half width below and above, its top, its foot, and how round its upper edges are.
static func _key_cut(z: float, wide: float, top_wide: float, top: float, foot: float, soft: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for p: Vector2 in [Vector2(wide, foot), Vector2(top_wide, top - soft), Vector2(top_wide - soft * .3, top - soft * .3), Vector2(top_wide - soft, top)]:
		ring.push_back(Vector3(-p.x, p.y, z))
	for i in range(3, -1, -1):
		ring.push_back(ring[i] * Vector3(-1, 1, 1))
	return ring


static func _same(tint: Color, count: int) -> PackedColorArray:
	var tints := PackedColorArray()
	tints.resize(count)
	tints.fill(tint)
	return tints


# One key goes down or comes up. Only its own corners go to the graphics card, past the mesh: when that says that it changed,
# the keys lose their grain (Stuff.show).
static func move_key(drawn: MeshInstance3D, from: int, to: int, at: Transform3D) -> void:
	var points: PackedVector3Array = drawn.get_meta("points")
	RenderingServer.mesh_surface_update_vertex_region(drawn.mesh.get_rid(), 0, from * 12, (at * points.slice(from, to)).to_byte_array())


# ---------- the stand of the saxophone ----------

const IRON := Color("#2A2630")
const HORN := Vector3(5, 156.5, -19)      # the middle of the horn's lower bend, from the middle of the foot...
const BOW := Vector2(49.1, 56.7)          # ...how far its tube runs round that, along the floor and up...
const TUBE := 36.2                        # ...and how thick it is, with the guard below it and a hair of air
const NECK := Vector3(5, 430, 30)         # the straight tube, where it leans on the stand
const NECK_ROUND := 24.0

# The room built it from four boxes. One drawing on the foot takes the place of all of them: a heavy plate, a cradle that
# follows the bend of the horn, and a post with a rest for its straight tube. Both of those are lined with felt.
static func sax_stand(prop: Node3D, owner: Node, house: Node) -> void:
	var foot := prop.get_parent().find_child("sax stand foot", true, false) as MeshInstance3D
	if foot == null:
		return
	var d := Sketch.new({IRON: "painted_metal", STEEL: "chrome", BLACK: "plastic", FELT: "velvet"})
	d.look(Vector3.RIGHT, Vector3.FORWARD)
	d.stack(Sketch.plate(Vector2(260, 260), 46, 9), [IRON, [2.0, 0.0], [0.0, 2.0], [0.0, 17.0], [1.0, 20.6], [3.6, 23.2], [7.2, 24.6], [12.0, 25.0]])
	d.look(Vector3.RIGHT, Vector3.UP)
	d.body(Vector3(HORN.x, 24.5, HORN.z), Vector3.UP, Vector3.FORWARD, [IRON, [0.0, Vector2(116, 156), 24], [3.0, Vector2(116, 156), 24], [4.5, Vector2(112.6, 152.6), 22.4], [4.8, Vector2(94, 134), 21],
			[6.2, Vector2(81, 120), 20], [9.0, Vector2(70, 105), 19], [13.0, Vector2(60, 91), 17.5], [19.0, Vector2(52, 79), 16], [27.0, Vector2(46, 70), 15], [36.5, Vector2(42, 62), 14]], 6)
	for x: float in [-48.0, 48.0]:
		for z: float in [-67.0, 67.0]:
			_screw(d, HORN * Vector3(1, 0, 1) + Vector3(x, 29.2, z), Vector3.UP, Vector3(x, 0, 30).normalized(), .9, STEEL)
	for part: Array in [[Vector3(68, 4.4, 162), 6.0, IRON], [Vector3(60, 5.0, 154), 2.5, FELT]]:
		d.bent(part[0], part[2], func(across: float, out: float, along: float) -> Vector3:
			var a := along / 92.0
			var b := across / 40.0
			var down := Vector3(0, -cos(a) / BOW.y, sin(a) / BOW.x).normalized()
			return HORN + Vector3(0, -cos(a) * BOW.y, sin(a) * BOW.x) + (down * cos(b) + Vector3.LEFT * sin(b)) * (TUBE + part[1] + out))
	# the post: a tube that slides in a wider one, and a screw with a knob to hold it there
	var post := Vector3(-100, 24.5, 30)
	d.turn(post, Vector3.UP, [IRON, Vector2(16, 0), Vector2(16, 3), Vector2(14.8, 4.3), Vector2(12.4, 5.0), Vector2(10.6, 7.6), Vector2(10, 12), Vector2(10, 236), Vector2(12.6, 237.6), Vector2(13.4, 239.6),
			Vector2(13.4, 257), Vector2(12.6, 258.8), Vector2(11, 259.5), Vector2(7.4, 259.5), STEEL, Vector2(7.2, 259.5), Vector2(7.2, 416), Vector2(6.6, 416.6)], 24)
	var way := Vector3(-.6, 0, .8)
	d.turn(post + Vector3(0, 248, 0) + way * 12.0, way, [STEEL, Vector2(3.4, 0), Vector2(3.4, 7), BLACK, Vector2(5, 7), Vector2(9, 7.6), Vector2(9.8, 9), Vector2(9.8, 14), Vector2(8.8, 15.6), Vector2(5, 16.4), Vector2(0, 16.4)], 20)
	d.turn(post + Vector3(0, 390, 0), Vector3.UP, [IRON, Vector2(7.4, 0), Vector2(10.6, .4), Vector2(12, 2.2), Vector2(12, 28), Vector2(11.4, 31), Vector2(9.4, 33.8), Vector2(5.8, 35.5), Vector2(0, 36)], 24)
	d.body(Vector3(post.x + 6, NECK.y, NECK.z), Vector3.RIGHT, Vector3.UP, [IRON, [0.0, Vector2(12, 18), 5.5], [34.0, Vector2(11, 15), 5.2], [54.0, Vector2(13, 18), 6], [66.5, Vector2(20, 26), 8], [70.0, Vector2(20, 26), 8]])
	for part: Array in [[Vector3(43, 3.4, 44), 5.0, IRON], [Vector3(38, 4.0, 39), 2.0, FELT]]:
		d.bent(part[0], part[2], func(across: float, out: float, along: float) -> Vector3:
			var b := across / 30.0
			return NECK + Vector3(0, along, 0) + (Vector3.LEFT * cos(b) + Vector3.FORWARD * sin(b)) * (NECK_ROUND + part[1] + out))
	var boxes: Array[MeshInstance3D] = [foot]
	for box in ["cup", "post", "yoke"]:
		boxes.append(prop.get_parent().find_child("sax stand " + box, true, false))
	_unink(boxes, house)
	for box: MeshInstance3D in boxes.slice(1):
		for body: Node in house._solids.get_children():        # what touches them touches the stand
			if body.has_meta("prop") and body.get_meta("prop") == box:
				body.set_meta("prop", foot)
		box.get_parent().remove_child(box)
		box.queue_free()
	foot.set_meta("user_model", true)          # no other drawing comes over this one (PCDetail)
	_wear(foot, d.mesh_with(null), owner, house)
	house.outline(foot)


# The ink of a room's fixed parts is one mesh for all of them. Takes the ink of these parts out of it.
static func _unink(parts: Array[MeshInstance3D], house: Node) -> void:
	var room := parts[0].get_parent()
	while room.get_parent() != house:
		room = room.get_parent()
	for ink: MeshInstance3D in house.get_node("Ink " + room.name).find_children("Ink", "MeshInstance3D", true, false) + room.find_children("Lines", "MeshInstance3D", false, false):
		var gone: Array[AABB] = []
		for part in parts:
			gone.append((ink.global_transform.affine_inverse() * part.global_transform * part.get_aabb()).grow(.002))
		ink.mesh = load("res://town/home/home.gd")._sift(ink.mesh, func(p: Vector3) -> bool:
			return not gone.any(func(box: AABB) -> bool: return box.has_point(p)))


# ---------- telephones ----------

const KEY := Color(244 / 255.0, 239 / 255.0, 216 / 255.0)       # the paints of textures/phone_keypad.png
const INK := Color(26 / 255.0, 16 / 255.0, 16 / 255.0)
const PLATE := Color(143 / 255.0, 184 / 255.0, 216 / 255.0)
const TV_STUB := Vector3(-.15, .4775, .147)      # where the cord starts in the TV room's telephone, in the frame of its table
const TV_END := Vector3(-.05, .529, .188)        # and in its handset

# Twelve round keys in place of the picture of them, where the fingers find them. Their frame goes round the whole `panel` that
# the telephone has there, and stands on a foot in the paint of the telephone.
static func keypad(face: MeshInstance3D, panel: MeshInstance3D, size: Vector2, paint: Color, owner: Node) -> void:
	var corners := panel.mesh.get_faces()
	var held := face.global_transform.affine_inverse() * panel.global_transform
	var box := AABB(held * corners[0], Vector3.ZERO)
	for p in corners:
		box = box.expand(held * p)
	box = AABB(box.position * 1000.0, box.size * 1000.0)
	var like := "keypad %.1v %.1v %s" % [box.position, box.size, paint.to_html()]
	if not _meshes.has(like):
		var d := Sketch.new({PLATE: "plastic", KEY: "plastic", INK: "dull_plastic", paint: "plastic"})
		var middle := box.get_center()
		d.slab(Vector2(box.size.x, box.size.y) + Vector2(2, 2), 3.0, [paint.darkened(.25), [0.0, box.position.z - 6.0], [0.0, -.8], INK, [0.0, -.7], [0.0, .3], [.3, .85], [.9, 1.05], [1.6, .9], [1.9, .5], PLATE, [1.9, .5]],
				Vector2(middle.x, middle.y))
		var pitch := size * 1000.0 / Vector2(3, 4)
		var r := minf(pitch.x, pitch.y) * .335
		var high := .5 + r * .3
		for i in 12:
			var at := Vector3((i % 3 - 1) * pitch.x, (1.5 - i / 3) * pitch.y, 0)
			d.turn(at, Vector3.BACK, [INK, Vector2(r + 1.1, .4), Vector2(r + .1, 1.0), KEY, Vector2(r, high - .8), Vector2(r - .9, high - .1), Vector2(0, high + .1)], 16)
			var words: String = "123456789*0#"[i]
			var tall := r * (.6 if words == "*" else 1.08)
			d.sign_of(words, at + Vector3(0, 0, high + .12), tall, INK)
		_meshes[like] = d.mesh_with(null)
	_wear(face, _meshes[like], owner)


# A curly cord, in metres. A round stopper holds it in each thing. There it wears a sleeve with ribs, so that it does not break.
const TURNS := 26
const AROUND := 14.5            # points in one turn. The half sets those of the next turn between them: in line they look like ridges
const SIDES := 6                # of the wire
const ROUND := 12               # and of the sleeves
const PITCH := .0053            # from turn to turn, when nothing pulls
const COIL := .0068             # the radius of the coil, to the middle of the wire
const WIRE := .0021
# How far along, how wide, and how much its surface looks along the cord.
const SLEEVE: Array[Vector3] = [Vector3(0, .0066, 0), Vector3(.0088, .0066, .2), Vector3(.0100, .0060, .7), Vector3(.0105, .0050, .95), Vector3(.0106, .0033, .3),
		Vector3(.0116, .0033, 0), Vector3(.0119, .0042, 0), Vector3(.0139, .0040, .2), Vector3(.0142, .0031, 0), Vector3(.0152, .0031, 0), Vector3(.0155, .0039, 0),
		Vector3(.0175, .0037, .2), Vector3(.0178, .0030, 0), Vector3(.0188, .0030, 0), Vector3(.0191, .0036, 0), Vector3(.0212, .0033, .3), Vector3(.0220, .0027, .8),
		Vector3(.0222, 0, 1)]
const LEAD := .022              # so far it goes straight on, before it bends
const HIDDEN := .004            # so deep the wire begins in its sleeve
const BENDS := 32               # points of its middle line between those two
static var _hoop := PackedVector3Array()          # one ring of the wire, a flat side out: so its turns look round against the light
static var _sleeve_hoop := PackedVector3Array()
static var _corners := PackedInt32Array()         # which ones make each triangle: the same for every cord


# On the wall the cord leaves the telephone and the handset downwards. On a table it comes out of the telephone's side, and
# up to the cup of the handset that hangs over there. Call it once the models of the PC are in their places (PCDetail).
static func lay(line: Node3D, front: Vector3, tv: bool) -> void:
	var body: Node3D = line._ends[0]
	var handset: Node3D = line._ends[1]
	var box := (body as MeshInstance3D).mesh.get_aabb()
	var held := body.global_transform.affine_inverse() * handset.global_transform
	var low := (held * (handset as MeshInstance3D).mesh.get_aabb()).position.y
	var end := body.to_local(handset.to_global(line._at[1]))
	end.y = low + .012                        # its stopper sits in the cup, the ribs look out
	var side := Vector3.DOWN
	var down := Vector3.DOWN
	if absf(front.y) < .3:
		line._at[0].y = box.position.y + .016
		_step_back(body.get_node("KeypadFace") as MeshInstance3D, body as MeshInstance3D)
		var foot := PackedVector3Array()
		for p in held * (handset as MeshInstance3D).mesh.get_faces():
			if p.y < low + .004:
				foot.push_back(p)
		var round_foot := AABB(foot[0], Vector3.ZERO)
		for p in foot:
			round_foot = round_foot.expand(p)
		end = round_foot.get_center()
		end.y = low + .021                    # both stoppers hide: the model has cups of its own there
	else:
		if tv:
			side = Vector3.BACK
			line._at[0] = TV_STUB
			end = TV_END
		else:
			var out := end - box.get_center()
			side = Vector3(signf(out.x), 0, 0) if absf(out.x) > absf(out.z) else Vector3(0, 0, signf(out.z))
			var across := Vector3(front.x, 0, front.z).normalized()
			var stub := box.get_center() + side * (absf(box.size.dot(side)) * .5 - .008)
			line._at[0] = stub + across * (across.dot(end - stub) + .085)       # far enough for a wide bend
			line._at[0].y = box.position.y + .0115
		line.table = body.to_global(line._at[0]).y - .0115
		down += side * .27                    # off the telephone, for the same reason
	line._at[1] = handset.to_local(body.to_global(end))
	var ways: Array[Vector3] = [side, handset.global_basis.inverse() * (body.global_basis * down)]
	line.ways = ways
	line._rest = maxf(line._rest, TURNS * PITCH + SLEEVE[-1].x * 2.0)


# The PC model of the wall telephone has keys of its own. Where they stand out through this plate, the plate hides.
static func _step_back(plate: MeshInstance3D, body: MeshInstance3D) -> void:
	var to_plate := plate.transform.affine_inverse()
	var middle := plate.mesh.get_aabb().size * .3
	for p in body.mesh.get_faces():
		var q := to_plate * p
		if q.z > .001 and q.z < .006 and absf(q.x) < middle.x and absf(q.y) < middle.y:
			plate.hide()
			return


# The arrays of a cord from a to b that leaves them in these two directions. It hangs, or lies on the table.
static func cord(a: Vector3, b: Vector3, from: Vector3, to: Vector3, rest: float, table: float) -> Array:
	var count := int(TURNS * AROUND) + 1 + SLEEVE.size() * 2
	if _hoop.is_empty():
		for k in SIDES:
			_hoop.push_back(Vector3(cos(TAU * (k + .5) / SIDES), sin(TAU * (k + .5) / SIDES), 0))
		for k in ROUND:
			_sleeve_hoop.push_back(Vector3(cos(TAU * k / ROUND), sin(TAU * k / ROUND), 0))
		var here := 0
		for i in count:
			var sides := ROUND if mini(i, count - 1 - i) < SLEEVE.size() else SIDES
			if i + 1 != SLEEVE.size() and i + 1 != count - SLEEVE.size() and i + 1 != count:
				for k in sides:
					var on := (k + 1) % sides
					_corners.append_array([here + k, here + sides + k, here + on, here + on, here + sides + k, here + sides + on])
			here += sides
	from = from.normalized()
	to = to.normalized()
	var free_a := a + from * LEAD
	var free_b := b + to * LEAD
	var gap := free_a.distance_to(free_b)
	var length := maxf(rest - LEAD * 2.0, gap * 1.04)
	var reach := sqrt(length * length - gap * gap) * .45 + .012
	var near_a := free_a + from * reach
	var near_b := free_b + (to + Vector3.DOWN * .6 * (1.0 + minf(to.y, 0.0))).normalized() * reach       # its weight pulls it down
	var bed := minf(table + COIL + WIRE, minf(free_a.y, free_b.y))
	near_a.y = maxf(near_a.y, bed)
	near_b.y = maxf(near_b.y, bed)
	var line := PackedVector3Array([a, a.lerp(free_a, .5)])
	for i in BENDS + 1:
		line.push_back(free_a.bezier_interpolate(near_a, near_b, free_b, float(i) / BENDS))
	line.push_back(b.lerp(free_b, .5))
	line.push_back(b)
	var last := line.size() - 1
	var far := PackedFloat32Array([0.0])      # how far along each of its points is
	var ways := PackedVector3Array([from])
	for i in range(1, last + 1):
		far.push_back(far[-1] + maxf(line[i].distance_to(line[i - 1]), .00001))
		ways.push_back((line[mini(i + 1, last)] - line[i - 1]).normalized())
	var loose := SLEEVE[-1].x
	var run := far[-1] - (loose - HIDDEN) * 2.0
	# The wire of one turn is as long as ever: pulled out, the turns get narrower.
	var wide := sqrt(maxf(pow(TAU * COIL, 2.0) + PITCH * PITCH - pow(run / TURNS, 2.0), 0.0)) / TAU
	var side := ways[0].cross(Vector3.UP if absf(ways[0].y) < .9 else Vector3.RIGHT)
	var points := PackedVector3Array()
	var outward := PackedVector3Array()
	var onward := PackedVector3Array()
	var thick := PackedFloat32Array()
	var part := 0
	for i in count:
		var grip := mini(i, count - 1 - i)
		var at := SLEEVE[mini(grip, SLEEVE.size() - 1)].x
		var turn := clampf(float(i - SLEEVE.size()) / AROUND, 0.0, TURNS)
		if grip < SLEEVE.size():
			thick.push_back(SLEEVE[grip].y)
			at = at if i == grip else far[-1] - at
		else:
			thick.push_back(WIRE)
			at += run * turn / TURNS - HIDDEN
		while part > 0 and far[part] > at:        # the wire begins behind the end of its sleeve
			part -= 1
		while part < last - 1 and far[part + 1] < at:
			part += 1
		var t := (at - far[part]) / (far[part + 1] - far[part])
		var along := ways[part].lerp(ways[part + 1], t).normalized()
		side = (side - along * side.dot(along)).normalized()
		var out := side * cos(turn * TAU) + side.cross(along) * sin(turn * TAU)
		points.push_back(line[part].lerp(line[part + 1], t) + out * wide * smoothstep(-.001, .009, minf(at, far[-1] - at) - loose))
		outward.push_back(out)
		onward.push_back(along)
	var corners := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in count:
		var grip := mini(i, count - 1 - i)
		var in_sleeve := grip < SLEEVE.size()
		var along := onward[i] if in_sleeve else (points[i + 1] - points[i - 1]).normalized()
		var out := (outward[i] - along * outward[i].dot(along)).normalized()
		var pose := Basis(out, along.cross(out), along)
		var hoop := _sleeve_hoop if in_sleeve else _hoop
		corners.append_array(Transform3D(pose * thick[i], points[i]) * hoop)
		var tilt := SLEEVE[grip].z if in_sleeve else 0.0
		var flat := sqrt(1.0 - tilt * tilt)
		normals.append_array(Transform3D(Basis(pose.x * flat, pose.y * flat, along), along * (tilt if i == grip else -tilt)) * hoop)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = _corners
	return arrays
