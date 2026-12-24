# Small fittings of the house: window rails and casements, the storm gauge, the door chime and its bell push, a mirror
# frame, the screws of a vent, bulbs with their glow, ball chains, and three small lamps as a whole.
const Drawn := preload("res://lib/pc_shapes/drawn.gd")
const BRASS := Color("d9b44a")
const STEEL := Color("c9d1d6")
const DARK := Color("2b2530")
const PANE := Color("fff2b8")

static var _rails := {}      # width in millimetres -> the mesh of a window rail
static var _chains := {}     # length and size -> the mesh of a ball chain


# The part wears this drawing. A room gives its light to the paint that a part wears, not to the one in its mesh
# (House._paint), so each part gets a copy of its own. Without it a fitting stays bright in a dark room.
static func _wear(d: Drawn, part: MeshInstance3D, house: Node = null) -> void:
	for i in part.get_surface_override_material_count():
		part.set_surface_override_material(i, null)
	d.dress(part)
	_light(part)
	if house:
		_outline(part, house)


# The outlines of a model follow its new shape. The old creases do not fit it.
static func _outline(part: MeshInstance3D, house: Node) -> void:
	for child in part.get_children():
		if child is MeshInstance3D and child.material_override == house.ink_material:
			child.mesh = part.mesh
		elif child is MeshInstance3D and child.material_override == house.line_material:
			child.mesh = ArrayMesh.new()


static func _light(part: MeshInstance3D) -> void:
	var paint := Drawn.paint().duplicate() as StandardMaterial3D
	if paint.has_meta("stuff"):
		paint.remove_meta("stuff")
	part.set_surface_override_material(0, paint)
	Stuff.show(part, 0)


# ---------- shapes that several fittings share ----------

# Points in millimetres. Those of a section run counterclockwise. A point that stands twice keeps a hard edge.
static func _mm(points: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, points.size(), 2):
		out.push_back(Vector2(points[i], points[i + 1]) * .001)
	return out


# A moulding along x. x of its section points to the room, which is -z here, and y points up. Its ends are shut and soft.
static func _moulding(d: Drawn, section: PackedVector2Array, width: float, tint: Color) -> void:
	var middle := Vector2.ZERO
	for p in section:
		middle += p / section.size()
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for stop: Vector2 in [Vector2(0, 1), Vector2(0, .07), Vector2(.002, 0), Vector2(width - .002, 0), Vector2(width, .07), Vector2(width, 1)]:
		var ring := PackedVector3Array()
		for p in section:
			var q := p.lerp(middle, stop.y)
			ring.push_back(Vector3(stop.x - width * .5, q.y, -q.x))
		rings.push_back(ring)
		tints.push_back(tint)
	d.skin(rings, tints, Vector3.RIGHT)


# Four mouldings that meet in mitred corners. The frame lies in the xy plane and looks along z. x of the section is the
# way from the outer edge to the middle, y is its height. `wide`: how much wider the upright and the level ones are.
static func _border(d: Drawn, size: Vector2, section: PackedVector2Array, tint: Color, wide := Vector2.ONE) -> void:
	for side in 4:
		var way := Basis(Vector3.BACK, side * PI * .5)
		var run := size if side % 2 == 0 else Vector2(size.y, size.x)
		var by := wide if side % 2 == 0 else Vector2(wide.y, wide.x)
		var rings: Array[PackedVector3Array] = []
		for end: float in [-1.0, 1.0]:
			var ring := PackedVector3Array()
			for p in section:
				ring.push_back(way * Vector3(end * (run.x * .5 - p.x * by.x), p.x * by.y - run.y * .5, p.y))
			rings.push_back(ring)
		d.skin(rings, PackedColorArray([tint, tint]), way * Vector3.RIGHT)


# The head of a slotted screw at the origin, looking along z: two halves of a low dome over a dark ground.
static func _screw(r: float, tint: Color, stuff: String, steps := 6) -> Drawn:
	var d := Drawn.new()
	d.made = {tint: stuff}
	var ground := r * cos(1.42 / steps)             # as wide as the head: nothing behind it shows at the ends of the slot
	d.turn(Vector3.ZERO, Vector3.BACK, [tint.darkened(.72), Vector2(ground, 0), Vector2(ground, r * .12), Vector2(0, r * .12)], 24)
	var slot := r * .15
	for side: float in [-1.0, 1.0]:
		var rings: Array[PackedVector3Array] = []
		var tints := PackedColorArray()
		for layer: Vector2 in [Vector2(1, 0), Vector2(1, .20), Vector2(.90, .37), Vector2(.62, .49), Vector2(0, .54)]:
			var ring := PackedVector3Array()
			for i in range(-1, steps + 2):       # the first and the last point stand twice: the slot has sharp edges
				var a := lerpf(-1.42, 1.42, clampf(float(i) / steps, 0, 1))
				var p := Vector2(maxf(cos(a) * layer.x * r, slot), sin(a) * layer.x * r) if layer.x > 0 else Vector2(slot + r * .2, 0)
				ring.push_back(Vector3(p.x * side, p.y * side, layer.y * r))
			rings.push_back(ring)
			tints.push_back(tint)
		d.skin(rings, tints, Vector3.UP)
	return d


# A turned shape with two equal ends: half of its profile, and the length of the whole.
static func _both_ends(half: Array, long: float) -> Array:
	var all := half.duplicate()
	var points := []                # with the paint of each
	var paint := Color.WHITE
	for item: Variant in half:
		if item is Color:
			paint = item
		else:
			points.push_front([item, paint])
	for point: Array in points:
		if point[1] != paint:
			paint = point[1]
			all.append(paint)
		all.append(Vector2(point[0].x, long - point[0].y))
	return all


# The part of such a profile that swells evenly to the middle of a grip. So its two halves meet without a corner.
static func _belly(r: float, wide: float, from: float, to: float) -> Array:
	var out := []
	for u: float in [0.0, .22, .46, .7, .94]:
		out.append(Vector2(lerpf(r, wide, sin(u * PI * .5)), lerpf(from, to, u)))
	return out


# A bent rod gets a ring close to both ends of each straight part. So the light runs evenly along the straight parts.
static func _firm(path: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in path.size():
		if i > 0 and path[i].distance_to(path[i - 1]) > .014:
			out.append_array([path[i - 1].move_toward(path[i], .0040), path[i].move_toward(path[i - 1], .0040)])
		out.push_back(path[i])
	return out


# Points on a circle of a profile: x is the radius, y the way along the axis. The angles are in degrees, 0 looks outwards.
static func _arc(middle: Vector2, r: float, from: float, to: float, steps: int) -> Array:
	var out := []
	for i in steps + 1:
		out.append(middle + Vector2.from_angle(deg_to_rad(lerpf(from, to, float(i) / steps))) * r)
	return out


static func _pose(at: Vector3, look := Vector3.BACK, spin := 0.0) -> Transform3D:
	return Transform3D(Basis(Quaternion(Vector3.BACK, look)) * Basis(Vector3.BACK, spin), at)


# ---------- windows ----------

const WOOD := Color("743f35")
const CREAM := Color("f5d49e")
const PLATE := Color("663d35")
const GRIP := Color("ebac48")


# The bottom rail of a sash that slides up. Two grooves set off a painted bead on both faces, the top slopes to the glass,
# and a brass bar on a bronze plate lifts it.
static func sash(part: MeshInstance3D, width: float) -> void:
	var key := roundi(width * 1000.0)
	if not _rails.has(key):
		var d := Drawn.new()
		d.made = {WOOD: "mahogany", CREAM: "painted_wood", PLATE: "copper", GRIP: "brass"}
		_moulding(d, _mm([19.5, -30, 22, -27.5, 22, -10.2, 21, -9.2, 21, -9.2, 16.5, -9.2, 16.5, -9.2, 16.5, 22, 16.5, 22, 21, 22, 21, 22, 22, 23,
				22, 25.4, 20.4, 27.4, 5, 30, -5, 30, -20.4, 27.4, -22, 25.4, -22, 23, -21, 22, -21, 22, -16.5, 22, -16.5, 22,
				-16.5, -9.2, -16.5, -9.2, -21, -9.2, -21, -9.2, -22, -10.2, -22, -27.5, -19.5, -30]), width, WOOD)
		var bead := [13, -7.2, 19.4, -7.2, 21.9, -5.7, 23.1, -2.6, 23.5, 6.4, 23.1, 15.4, 21.9, 18.5, 19.4, 20, 13, 20]
		_moulding(d, _mm(bead), width, CREAM)
		var back := []
		for i in range(bead.size() - 2, -1, -2):
			back.append_array([-bead[i], bead[i + 1]])
		_moulding(d, _mm(back), width, CREAM)
		d.frame = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)       # from here on z points to the room
		d.body(Vector3(0, 0, .0190), Vector3.BACK, Vector3.UP, [PLATE, [0.0, Vector2(.170, .036), .0178],
				[.0062, Vector2(.170, .036), .0178], [.0078, Vector2(.1672, .0332), .0165], [.0084, Vector2(.1620, .0280), .0139]], 9)
		for x: float in [-1.0, 1.0]:
			d.turn(Vector3(.056 * x, 0, .0268), Vector3.BACK, [GRIP, Vector2(.0102, 0), Vector2(.0102, .0015), Vector2(.0097, .0026), Vector2(.0085, .0037),
					Vector2(.0070, .0049), Vector2(.0061, .0066), Vector2(.0058, .0090), Vector2(.0058, .0190), Vector2(.0063, .0240),
					Vector2(.0074, .0295), Vector2(.0077, .0344)], 24)       # it widens up to the middle of the grip and ends in there
			_screw(.0044, GRIP, "brass").stamp(d, _pose(Vector3(.0765 * x, 0, .0272), Vector3.BACK, .5 * x + .3))
		# A ball, a bead and half of the grip: the other end is the same.
		d.turn(Vector3(-.079, 0, .0612), Vector3.RIGHT, _both_ends([GRIP] + _arc(Vector2(0, .0080), .0080, -90, 45, 8) + [Vector2(.0055, .0144)]
				+ _arc(Vector2(.0066, .0176), .0029, -80, 74, 7) + _belly(.0075, .0108, .0216, .0790), .158), 24)
		_rails[key] = d.mesh_with(Drawn.paint())
	part.mesh = _rails[key]
	part.material_override = null
	_light(part)


const LEAF := Color("704025")
const HINGE := Color("bb843f")
const PIN := Color("dc9e45")
const ROSE := Color("95632f")
const PULL := Color("e6ad54")


# A side light of a bay: mitred mouldings with a step around the glass, two hinges with five knuckles on the outside,
# and a cranked pull that is one bent bar. `end`: the side of the hinges.
static func casement(leaf: MeshInstance3D, pull: MeshInstance3D, size: Vector2, end: float, crank: float) -> void:
	var d := Drawn.new()
	d.made = {LEAF: "mahogany", HINGE: "brass", PIN: "brass"}
	# The room is at -z. The step around the glass is round inside and slopes outside, where the rain runs off.
	_border(d, size, _mm([2.6, -19, 25.4, -19, 26.6, -17.6, 28.2, -17.4, 31, -15.4, 32.8, -12, 33.6, -8.4, 36, -7.6, 36, 5.2, 34.8, 6.6,
			28.6, 14.6, 26.8, 15.4, 25.6, 19, 2.6, 19, 0, 16.4, 0, -16.4]), LEAF)
	for y: float in [-size.y * .34, size.y * .34]:
		var edge := Vector3(end * size.x * .5, y, 0)
		d.body(edge + Vector3(-end * .0118, 0, .0180), Vector3.BACK, Vector3.UP, [HINGE, [0.0, Vector2(.0236, .074), .0030],
				[.0040, Vector2(.0236, .074), .0030], [.0052, Vector2(.0214, .0718), .0020]], 3)
		for i in 3:
			_screw(.0033, HINGE, "brass", 5).stamp(d, _pose(edge + Vector3(-end * (.0148 + .003 * (i % 2)), (i - 1) * .0255, .0229), Vector3.BACK, .7 + i))
		var knuckles := [PIN, Vector2.ZERO, Vector2(.0027, .0005), Vector2(.0037, .0024), Vector2(.0030, .0043), Vector2(.0024, .0050)]
		for i in 3:                    # three of the five: _both_ends draws the others
			var from := .0054 + .0143 * i
			knuckles.append_array([Vector2(.0040, from), Vector2(.0050, from + .0010)])
			if i < 2:
				knuckles.append_array([Vector2(.0050, from + .0130), Vector2(.0040, from + .0139)])
		d.turn(edge + Vector3(end * .001, -.041, .0230), Vector3.UP, _both_ends(knuckles, .082), 12)
	_wear(d, leaf)

	d = Drawn.new()
	d.made = {PULL: "brass", ROSE: "brass", HINGE: "brass"}
	var foot := -end * crank
	var path := Drawn.bend([Vector3(foot, .058, .072), Vector3(foot, .058, .031), Vector3(0, .058, .031), Vector3(0, .058, 0),
			Vector3(0, -.058, 0), Vector3(0, -.058, .031), Vector3(foot, -.058, .031), Vector3(foot, -.058, .072)],
			[.013, .012, .015, .015, .012, .013], PI / 12)
	d.pipe(_firm(path), .0064, .0064, PULL, 16)
	for y: float in [-.058, .058]:
		d.turn(Vector3(foot, y, .080), Vector3.FORWARD, [ROSE, Vector2(.0125, 0), Vector2(.0125, .0150), Vector2(.0116, .0172),
				Vector2(.0096, .0182), Vector2(.0092, .0200), Vector2(.0080, .0212), Vector2(.0060, .0216)], 22)
	d.turn(Vector3(0, -.043, 0), Vector3.UP, _both_ends([PULL, Vector2(.0060, 0), Vector2(.0090, .0006), Vector2(.0100, .0026), Vector2(.0092, .0048),
			Vector2(.0076, .0060)] + _belly(.0078, .0106, .0084, .0430), .086), 24)
	_wear(d, pull)


# ---------- the storm gauge ----------

# A ship's instrument: a case with a foot on the wall, a rolled brass rim on a hinge, a sunk enamel dial, raised needles
# and a lamp under a glass button. `dial`: the node of behaviours/storm_gauge.gd, z points out of the wall.
static func gauge(dial: Node3D, case: MeshInstance3D, house: Node) -> void:
	var steel := Color("46525d")
	var ink: Color = dial.INK
	var ivory: Color = dial.IVORY
	var brass: Color = dial.BRASS
	var d := Drawn.new()
	d.made = {steel: "painted_metal", brass: "brass"}
	d.frame = case.global_transform.affine_inverse() * dial.global_transform
	d.turn(Vector3.ZERO, Vector3.BACK, [steel, Vector2(0, -.0520), Vector2(.1370, -.0520), Vector2(.1395, -.0500), Vector2(.1400, -.0470),
			Vector2(.1385, -.0440), Vector2(.1350, -.0428), Vector2(.1310, -.0416), Vector2(.1290, -.0385), Vector2(.1284, -.0340),
			Vector2(.1284, -.0150), Vector2(.1296, -.0115), Vector2(.1322, -.0098), Vector2(.1322, -.0070), brass, Vector2(.1318, -.0066),
			Vector2(.1336, -.0050), Vector2(.1346, -.0015), Vector2(.1342, .0030), Vector2(.1322, .0070), Vector2(.1290, .0094),
			Vector2(.1256, .0100), Vector2(.1238, .0092), Vector2(.1232, .0076), Vector2(.1222, .0066), Vector2(.1206, .0058),
			Vector2(.1192, .0036), Vector2(.1190, .0010)], 56)
	for y: float in [-.0095, 0, .0095]:                       # the hinge of the rim, and the thumb screw that shuts it
		d.turn(Vector3(-.1350, y - .0043, .0010), Vector3.UP, [brass, Vector2(0, 0), Vector2(.0044, 0), Vector2(.0052, .0009), Vector2(.0052, .0077),
				Vector2(.0044, .0086), Vector2(0, .0086)], 10)
	d.turn(Vector3(.1310, 0, .0010), Vector3.RIGHT, [brass, Vector2(.0034, 0), Vector2(.0034, .0060), Vector2(.0056, .0064), Vector2(.0062, .0074),
			Vector2(.0058, .0088), Vector2(.0062, .0102), Vector2(.0056, .0114), Vector2(.0030, .0120), Vector2(0, .0122)], 12)
	_wear(d, case, house)

	d = Drawn.new()
	d.made = {ivory: "enamel", brass: "brass", ink: "painted_metal"}
	d.turn(Vector3.ZERO, Vector3.BACK, [ink, Vector2(.1205, .0010), Vector2(.1180, .0016), ivory, Vector2(.1180, .0016),
			Vector2(.1172, .0022), Vector2(.1155, .0025), Vector2(0, .0025)], 60)
	dial._print(d)
	for x: float in [-.105, .105]:
		d.turn(Vector3(x, 0, .0024), Vector3.BACK, [ink, Vector2(.0066, 0), Vector2(.0066, .0004), Vector2(.0058, .0010), Vector2(0, .0010)], 16)
		_screw(.0050, brass, "brass").stamp(d, _pose(Vector3(x, 0, .0032), Vector3.BACK, 1.1 * signf(x)))
	d.turn(Vector3.ZERO, Vector3.BACK, [brass, Vector2(.0094, .0022), Vector2(.0094, .0038), Vector2(.0088, .0050), Vector2(.0078, .0053),
			Vector2(.0070, .0046), Vector2(.0068, .0030), ink, Vector2(.0068, .0030), Color("38473c"), Vector2(.0066, .0036),
			Vector2(.0058, .0052), Vector2(.0036, .0064), Vector2(0, .0068)], 20)
	_wear(d, dial.get_node("Enamel face"))

	var lens: MeshInstance3D = dial.get_node("Power")
	d = Drawn.new()                                            # brighter in the middle, as a lamp under a button is
	d.turn(Vector3.ZERO, Vector3.BACK, [Color("2fd274"), Vector2(.0068, .0036), Vector2(.0062, .0053), Color("4cff87"), Vector2(.0062, .0053),
			Vector2(.0044, .0065), Color("a4ffbf"), Vector2(.0044, .0065), Vector2(.0024, .0071), Vector2(0, .0072)], 20)
	d.ball(Vector3(-.0022, .0026, .0068), Vector3(.0015, .0011, .0006), Color.WHITE, 8, 4)
	lens.mesh = d.mesh_with(lens.mesh.surface_get_material(0))
	_needle(dial.get_node("Rain"), 1.0, ink, brass, dial.BLUE)
	_needle(dial.get_node("Runoff"), -1.0, ink, brass, dial.RED)


# One needle of the gauge: a dark blade, a ridge of colour on it, and a brass cap. It turns about z.
static func _needle(part: MeshInstance3D, side: float, ink: Color, brass: Color, colour: Color) -> void:
	var d := Drawn.new()
	d.made = {ink: "painted_metal", brass: "brass", colour: "enamel"}
	d.frame = Transform3D(Basis(Vector3.BACK, 0.0 if side > 0 else PI), Vector3.ZERO)
	d.raise(_mm([4.6, 0, 3.7, 34, 0, 68, 0, 68, -3.7, 34, -4.6, 0]), Vector2(0, .068), [ink, Vector2(0, 0), Vector2(0, .0009), Vector2(1, .0010)])
	d.raise(_mm([3.3, 0, 2.5, 34, 0, 62, 0, 62, -2.5, 34, -3.3, 0]), Vector2(0, .062), [colour, Vector2(0, .0008), Vector2(0, .0014), Vector2(1, .0030)])
	d.turn(Vector3.ZERO, Vector3.BACK, [ink, Vector2(.0080, 0), Vector2(.0080, .0026), Vector2(.0072, .0036), Vector2(.0056, .0038),
			brass, Vector2(.0056, .0038), Vector2(.0052, .0054), Vector2(.0036, .0066), Vector2(0, .0071)], 20)
	_wear(d, part)


# ---------- the vent ----------

# It looks out of the wall along y. The thread shows while somebody turns the screw out.
static func vent_screw(part: MeshInstance3D) -> void:
	var d := Drawn.new()
	d.made = {STEEL: "steel"}
	_screw(.0056, STEEL, "steel", 9).stamp(d, _pose(Vector3.ZERO, Vector3.UP))
	d.turn(Vector3.ZERO, Vector3.UP, [STEEL, Vector2(.0020, -.0023), Vector2(.0056, -.0023), Vector2(.0056, .0003)], 20)     # down into the dimple of the grille
	var thread := [STEEL, Vector2(0, -.0250), Vector2(.0012, -.0240)]
	for i in 11:
		thread.append_array([Vector2(.0034, -.0220 + .0021 * i), Vector2(.0024, -.0210 + .0021 * i)])
	d.turn(Vector3.ZERO, Vector3.UP, thread + [Vector2(.0024, .0004)], 8)     # it ends below the slot
	_wear(d, part)


# ---------- the door chime and the bell push ----------

# Two brass tubes on hooks, the coil that pulls the plunger, and the plunger with its soft tips. The office of the school
# has the same tubes in a wooden frame, without a coil: there the plunger hangs from the beam.
static func chime(holder: MeshInstance3D, tubes: Array, plunger: MeshInstance3D, house: Node) -> void:
	var box := holder.global_transform * holder.get_aabb()
	for tube: MeshInstance3D in tubes:
		var own := tube.get_aabb()
		var foot := own.get_center() - Vector3(0, own.size.y * .5, 0)
		var r := minf(own.size.x, own.size.z) * .5
		var tall := box.position.y - tube.to_global(foot).y - .0040       # to the underside of the box
		var shoulder := []                                   # it ends in a collar that is turned in around the hook
		for i in 8:
			shoulder.append(Vector2(lerpf(.0046, r, cos(i * PI / 14)), tall - .0120 + .0100 * sin(i * PI / 14)))
		var d := Drawn.new()
		d.made = {BRASS: "brass", STEEL: "galvanised"}
		d.turn(foot, Vector3.UP, [BRASS.darkened(.62), Vector2(0, .060), Vector2(r - .0018, .060), Vector2(r - .0018, .0014), BRASS,
				Vector2(r - .0018, .0014), Vector2(r - .0010, .0002), Vector2(r, 0), Vector2(r + .0008, .0010), Vector2(r + .0008, .0044),
				Vector2(r, .0058), Vector2(r, tall - .0300), Vector2(r - .0008, tall - .0290), Vector2(r - .0008, tall - .0274), Vector2(r, tall - .0264),
				Vector2(r, tall - .0230), Vector2(r - .0008, tall - .0220), Vector2(r - .0008, tall - .0204), Vector2(r, tall - .0194),
				Vector2(r, tall - .0140)] + shoulder + [Vector2(.0046, tall - .0004), Vector2(.0042, tall), Vector2(.0035, tall),
				Vector2(.0031, tall - .0004), Vector2(.0031, tall - .0030), BRASS.darkened(.8), Vector2(.0031, tall - .0030), Vector2(0, tall - .0030)], 24)
		# A hook holds it: straight up into a beam above, or back into the face of a box behind.
		var top := tube.to_global(foot + Vector3(0, tall - .0040, 0))
		var near := Vector3(clampf(top.x, box.position.x + .010, box.end.x - .010), box.position.y + .012, clampf(top.z, box.position.z + .010, box.end.z - .010))
		var hook := [top, Vector3(top.x, near.y, top.z), near]
		var path := Drawn.bend(hook, .006, PI / 12) if absf(near.x - top.x) + absf(near.z - top.z) > .004 else PackedVector3Array(hook.slice(0, 2))
		d.pipe(tube.global_transform.affine_inverse() * path, .0026, .0026, STEEL, 12)
		_wear(d, tube, house)

	var axis := Vector3.RIGHT if plunger.get_aabb().size.x > plunger.get_aabb().size.z else Vector3.BACK
	var middle := plunger.get_aabb().get_center()
	var long := plunger.get_aabb().size.dot(axis)
	var ivory := Color("f4f1e6")
	var rod := _both_ends([ivory] + _arc(Vector2(0, .0061), .0061, -90, 42, 9) + [STEEL, Vector2(.0045, .0102), Vector2(.0040, .0106)], long)
	var coil := holder.find_child("doorbell chime coil", true, false) as MeshInstance3D
	if coil == null:                     # it hangs from the beam, just below the block that guides it
		middle.y -= .008
	var d := Drawn.new()
	d.made = {STEEL: "steel", ivory: "ivory"}
	d.turn(middle - axis * long * .5, axis, rod, 20)
	if coil == null:
		d.rod(middle, middle + Vector3(0, .011, 0), .0020, STEEL, 10)
		d.turn(middle - axis * .0055, axis, [STEEL, Vector2(.0040, 0), Vector2(.0056, .0004), Vector2(.0060, .0012), Vector2(.0060, .0098), Vector2(.0056, .0106), Vector2(.0040, .0110)], 18)
	else:
		var at := coil.to_local(plunger.to_global(middle))
		_coil(coil, at, coil.to_local(box.position).y - at.y, house)
		var front := Vector3(0, 0, signf(tubes[0].global_position.z - box.get_center().z))
		_wear(_cover(holder.global_transform.affine_inverse() * box, front), holder, house)
	_wear(d, plunger, house)


# The cover of the chime: a back plate, a soft shell of painted tin, and a sunk grille with four slats.
static func _cover(box: AABB, front: Vector3) -> Drawn:
	var cream := Color("f4f1e6")
	var d := Drawn.new()
	d.made = {cream: "painted_metal", DARK: "dull_plastic"}
	var deep := box.size.z
	var at := box.get_center() - front * deep * .5
	var wide := Vector2(box.size.x, box.size.y)
	var hole := wide - Vector2(.076, .080)
	var layers := [cream, [0.0, wide, .009], [.0030, wide, .009], [.0040, wide - Vector2.ONE * .002, .008], [.0040, wide - Vector2.ONE * .008, .012]]
	for step: Vector2 in [Vector2(.0110, .0090), Vector2(.0060, .0100), Vector2(.0026, .0126), Vector2(.0006, .0170), Vector2(0, .0220)]:
		layers.append([deep - step.x, wide - Vector2.ONE * step.y, .013 - step.y * .1])
	layers.append_array([[deep, hole + Vector2.ONE * .003, .0095], [deep - .0012, hole + Vector2.ONE * .0006, .0082], [deep - .0040, hole, .0080],
			DARK, [deep - .0090, hole, .0080]])
	d.body(at, front, Vector3.UP, layers, 5)
	for i in 4:
		var y := hole.y * ((i + .5) / 4 - .5)
		d.body(at + front * (deep - .0050) + Vector3(-hole.x * .5, y, 0), Vector3.RIGHT, Vector3.UP,
				[cream, [0.0, Vector2(.0056, .0092), .0024], [hole.x, Vector2(.0056, .0092), .0024]], 2)
	return d


# Copper wire on a spool between two steel cheeks. The strap behind it is screwed to the box. Two wires come up through
# rubber rings in the bridge and go behind the lower edge of the box, which is `edge` above the middle.
static func _coil(part: MeshInstance3D, at: Vector3, edge: float, house: Node) -> void:
	var copper := Color("b8683a")
	var d := Drawn.new()
	d.made = {copper: "copper", STEEL: "galvanised", DARK: "rubber"}
	var own := part.get_aabb()
	var winding := [copper, Vector2(.0060, .0010), Vector2(.0126, .0010)]
	for i in 7:
		winding.append_array([Vector2(.0136, .0024 + .0033 * i), Vector2(.0128, .0040 + .0033 * i)])
	winding.append_array([Vector2(.0126, .0248), Vector2(.0060, .0250)])
	d.turn(at - Vector3(.0130, 0, 0), Vector3.RIGHT, winding, 20)
	for side: float in [-1.0, 1.0]:
		d.body(at + Vector3(side * .0125, .0015, 0), Vector3.RIGHT * side, Vector3.UP, [STEEL, [0.0, Vector2(.0310, .0330), .0070],
				[.0018, Vector2(.0310, .0330), .0070], [.0025, Vector2(.0296, .0316), .0063]], 4)
	var top := own.end.y - at.y
	d.body(at + Vector3(0, .0160, 0), Vector3.UP, Vector3.BACK, [STEEL, [0.0, Vector2(.0290, .0290), .0030], [.0020, Vector2(.0290, .0290), .0030]], 2)
	var wall := own.end.z - at.z - .0060                                 # the face of the box
	d.body(at + Vector3(0, top * .5 + .010, wall + .0015), Vector3.FORWARD, Vector3.UP, [STEEL, [0.0, Vector2(.0220, top + .008), .0040],
			[.0022, Vector2(.0220, top + .008), .0040], [.0030, Vector2(.0206, top + .0066), .0034]], 3)
	_screw(.0036, STEEL, "steel", 6).stamp(d, _pose(at + Vector3(0, top + .0080, wall - .0015), Vector3.FORWARD, .8))
	for side: float in [-1.0, 1.0]:
		d.pipe(Drawn.flow([at + Vector3(side * .0074, .0085, -.0095), at + Vector3(side * .0078, .0175, -.0100), at + Vector3(side * .0090, .0235, -.0060),
				at + Vector3(side * .0118, .0258, .0050), at + Vector3(side * .0136, edge - .0010, wall + .0030), at + Vector3(side * .0142, edge + .0120, wall + .0110)], 5), .0011, .0011, DARK, 8)
		d.turn(at + Vector3(side * .0078, .0178, -.0100), Vector3.UP, [DARK, Vector2(.0030, 0), Vector2(.0032, .0007), Vector2(.0029, .0014), Vector2(.0021, .0017),
				Vector2(.0014, .0014), Vector2(.0010, .0006)], 14)
	_wear(d, part, house)


# A bevelled plate with two screws, a brass ring, and a button with a dish for the fingertip. All of it looks along z.
# `paint` is the plate's colour and `violet` the button's, for the houses whose bell looks otherwise.
static func bell_push(plate: MeshInstance3D, button: MeshInstance3D, house: Node, paint := Color("663748"), violet := Color("96548b")) -> void:
	var own := plate.get_aabb()
	var at := Vector3(own.get_center().x, own.get_center().y, own.position.z)
	var front := own.size.z
	var wide := Vector2(own.size.x, own.size.y)
	var d := Drawn.new()
	d.made = {paint: "painted_metal", BRASS: "brass"}
	d.body(at, Vector3.BACK, Vector3.UP, [paint, [0.0, wide, .0130], [front - .0070, wide, .0130], [front - .0040, wide - Vector2.ONE * .0014, .0123],
			[front - .0014, wide - Vector2.ONE * .0056, .0102], [front, wide - Vector2.ONE * .0120, .0070]], 6)
	var middle := Vector3(button.get_aabb().get_center().x, button.get_aabb().get_center().y, 0)
	middle = plate.to_local(button.to_global(middle))
	middle.z = own.end.z
	d.turn(middle, Vector3.BACK, [BRASS, Vector2(.0306, -.0004), Vector2(.0306, .0014), Vector2(.0298, .0034), Vector2(.0282, .0046), Vector2(.0268, .0044),
			Vector2(.0260, .0030), Vector2(.0258, .0004), paint.darkened(.7), Vector2(.0258, .0004), Vector2(0, .0004)], 40)
	for y: float in [-1.0, 1.0]:
		_screw(.0044, BRASS, "brass").stamp(d, _pose(at + Vector3(0, y * (wide.y * .5 - .0135), front - .0002), Vector3.BACK, .5 + y))
	_wear(d, plate, house)

	d = Drawn.new()
	d.made = {violet: "plastic"}
	own = button.get_aabb()
	at = Vector3(own.get_center().x, own.get_center().y, own.position.z)
	var r := own.size.x * .5 - .0004
	var tall := own.size.z
	d.turn(at, Vector3.BACK, [violet, Vector2(r, -.002), Vector2(r, tall - .0062), Vector2(r - .0007, tall - .0032), Vector2(r - .0024, tall - .0010),
			Vector2(r - .0050, tall), Vector2(r - .0078, tall - .0006), Vector2(r * .52, tall - .0026), Vector2(r * .26, tall - .0036), Vector2(0, tall - .0040)], 36)
	_wear(d, button, house)


# ---------- the mirror over the basin ----------

# A deep moulding of painted wood: a round back, a cove and a bead. It looks to -x. The mirror draws its picture a little
# smaller than the glass, so the inner edge lies on the glass and reaches just as far.
static func mirror_frame(part: MeshInstance3D, house: Node) -> void:
	var cream := Color("f2e3b8")
	var own := part.get_aabb()
	var d := Drawn.new()
	d.made = {cream: "painted_wood"}
	d.frame = Transform3D(Basis(Vector3.UP, -PI * .5), Vector3(own.end.x, own.get_center().y, own.get_center().z))
	_border(d, Vector2(own.size.z, own.size.y), _mm([1, 0, 30, 0, 30, 40.2, 30, 40.2, 42.6, 40.2, 42.6, 40.2, 43.3, 41.4, 42.8, 42.8, 41.4, 43.6,
			40, 44, 40, 44, 39.4, 46.6, 38, 48.4, 36, 49, 34, 48.4, 32.8, 46.8, 32.6, 45, 32.6, 45, 30, 45.2, 27.6, 46.6, 25.8, 49, 25, 52, 25, 52,
			23.6, 54.8, 20.8, 57, 17, 58, 12.6, 57.6, 8.8, 55.4, 6.2, 52, 5.2, 48, 5.2, 48, 3, 47.2, 1, 45.4, 0, 42.6, 0, 2]), cream, Vector2(1, 1.099))
	_wear(d, part, house)


# ---------- lamps ----------

const GLASS := Color("f4f1e6")
const GOLD := Color("c9a43a")
const OUTSIDE := Color("e2a13f")         # brass that hangs outdoors: warmer, or the shade under the roof makes it olive


# The bulb, the chain and the glow of a lamp. Its stand, shade and holder are drawn in Blender (tools/blender/pc_props), and
# sometimes its bulb too. Three small lamps are drawn here as a whole. `switch`: the node of behaviours/lamp.gd, after the
# rooms got their fittings.
static func lamp(switch: Node3D) -> void:
	var house: Node = switch.app.house
	var named := String(switch.prop.name)
	var bulbs: Array[MeshInstance3D] = []
	var solid: Array[MeshInstance3D] = []        # what a chain or a bulb can meet
	var thread: MeshInstance3D                   # the bare thread of a holder, drawn in Blender: the neck of the bulb goes in there
	var gilt := BRASS                            # the brass of the vanity's bar, for all that is brass on it
	for part: Node in [switch.prop] + switch.prop.find_children("*", "MeshInstance3D", true, false):
		var title := String(part.name)
		if not part is MeshInstance3D or part.mesh == null or part.material_override in [house.ink_material, house.line_material]:
			continue
		if "bulb" in title and part != switch.prop:
			bulbs.append(part)
		elif "socket brass" in title:
			thread = part
		elif not ("chain" in title or "button" in title or "Halo" in title or "Light" in title):
			solid.append(part)
			if "vanity light bar" in title:
				gilt = _tint(part)

	var paints := _paints()
	if named in ["porch light", "back light"]:
		_lantern(switch, solid, paints, house)
	elif named == "star night light":
		_star(switch, paints, house)
	elif named == "vanity ceiling lights":
		_vanity(solid, gilt, house)

	var hang := Vector3.INF                      # where a ring holds the chain
	var through := false                         # it comes out of a lining or a holder there
	for pull: Node3D in switch._pulls:
		var top := pull.global_position
		var cut := _meets(solid, pull.button.part.global_position, top)
		through = not cut.is_empty()
		if through and absf(cut.normal.y) < .7:  # the side of a shade: the chain ends behind the cloth, without a ring
			_chain(pull.cord, top.y - cut.position.y + .012)
		else:
			hang = cut.position if through else top
			_chain(pull.cord, top.y - hang.y)

	for bulb in bulbs:
		var own := bulb.get_aabb()
		var chain := bulb.to_local(hang) if hang.is_finite() else Vector3.INF
		var middle := bulb.to_global(own.get_center())
		var up := _reach(solid, middle, Vector3.UP)
		var down := _reach(solid, middle, Vector3.DOWN)
		var way := Vector3.UP if up < down else Vector3.DOWN      # to the holder
		var d := Drawn.new()
		d.made = {GLASS: "glass", BRASS: "brass", gilt: "brass"}
		var shine: Callable
		if bulb.has_meta("no_batch"):            # its shape comes from Blender. It gets the same glass and the same glow
			if bulb.mesh.get_surface_count() > 1:
				continue
			_again(d, bulb.mesh, way)
			shine = func(at: Vector3) -> float:
				return lerpf(1.45, .62, smoothstep(-.1, 1.0, (at - own.get_center()).dot(way) / own.size.y * 2.0))
		elif "vanity" in String(bulb.name):
			shine = _globe(d, own, gilt)
		elif own.size.z > own.size.x * 3.0:
			shine = _tube(d, own, chain)
		elif switch.room.name == &"barts-room":  # this one lies in a slanted head, around the ball that belongs to the lamp's mesh
			shine = _bulb(d, AABB(Vector3(-.0607, -.0405, -.0399), Vector3.ONE * .1212), Vector3(.5235, .4462, -.7258), .1, chain, true, false)
		elif thread:                             # up to the edge of the thread, and a little into it
			var edge := bulb.global_transform.affine_inverse() * thread.global_transform * thread.get_aabb()
			shine = _bulb(d, own, way, absf((edge.get_center() - own.get_center()).dot(way)) - edge.size.y * .5, chain, through, false, edge.size.x * .5 - .0033)
		elif switch.room.name == &"lisas-room":  # its thread belongs to the stand, and ends inside the rim of the holder
			shine = _bulb(d, own, way, minf(up, down) + .0015, chain, through, false, .0120)
		else:
			shine = _bulb(d, own, way, minf(up, down), chain, through)
		_glows(switch, bulb, d, GLASS, shine, paints, house)

	if named in ["porch light", "back light"]:
		_halo(switch._halos[0], 0.0, .14)
	elif named == "art light":
		_halo(switch._halos[0], 0.0, .08)
	elif bulbs:
		_halo(switch._halos[0], bulbs[0].get_aabb().size.x * .5)
	elif named == "standing lamp":               # its bulb is one paint in the lamp's own mesh: that paint glows white too
		_halo(switch._halos[0], .035)
		for paint: ShaderMaterial in switch._glow_mats[-1]:
			if paint:
				paint.set_shader_parameter("light", Color(1.0, .97, .88))


# Where the line from a to b first meets one of these parts: "position" and "normal" in the world, or nothing. The line runs on
# far behind b: the engine leaves out small triangles when it tests a short line, and the holders are finely drawn.
static func _meets(parts: Array[MeshInstance3D], a: Vector3, b: Vector3) -> Dictionary:
	var best := {}
	var far := a + a.direction_to(b) * 50.0
	for part in parts:
		var own := part.global_transform
		var shell := part.mesh.generate_triangle_mesh()
		var hit := shell.intersect_segment(own.affine_inverse() * a, own.affine_inverse() * far) if shell else {}
		if hit and (not best or a.distance_to(own * (hit.position as Vector3)) < a.distance_to(best.position)):
			best = {"position": own * (hit.position as Vector3), "normal": own.basis * (hit.normal as Vector3)}
	return best if best and a.distance_to(best.position) <= a.distance_to(b) else {}


# How far it is from the middle of a bulb to the edge of its holder. A holder can have a deep mouth: so not only in the middle.
static func _reach(solid: Array[MeshInstance3D], middle: Vector3, way: Vector3) -> float:
	var near := INF
	for x: float in [0.0, .012, .016, .020]:
		var from := middle + Vector3(x, 0, 0)
		var hit := _meets(solid, from, from + way * .16)
		if hit:
			near = minf(near, from.distance_to(hit.position))
	return near


# The paints of the parts that glow: dark, and with the lamp on. The shader of the furniture reads from the corners what
# colour a thing has, how rough it is and how much light comes through it.
static func _paints() -> Array[ShaderMaterial]:
	var off := ShaderMaterial.new()
	off.shader = preload("res://shaders/pc_furniture.gdshader")
	off.set_shader_parameter("tint", Color.WHITE)     # set, so that the room can change it (House._paint_one)
	Stuff.give(off)
	var lit := off.duplicate() as ShaderMaterial
	lit.set_shader_parameter("powered", true)
	return [off, lit]


# The part wears this drawing and glows with the lamp. `shine`: how much light comes through its glass at a point.
static func _glows(switch: Node3D, part: MeshInstance3D, d: Drawn, glass: Color, shine: Callable, paints: Array[ShaderMaterial], house: Node) -> void:
	var lights := PackedVector2Array()
	for i in d._points.size():
		lights.push_back(Vector2(.3, shine.call(d._points[i]) if d._colors[i].is_equal_approx(glass) else 0.0))
		d._colors[i] = d._colors[i].srgb_to_linear()
	d._own.resize(d._points.size() * 4)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = d._points
	arrays[Mesh.ARRAY_NORMAL] = d._normals
	arrays[Mesh.ARRAY_COLOR] = d._colors
	arrays[Mesh.ARRAY_TEX_UV] = lights
	arrays[Mesh.ARRAY_INDEX] = d._indices
	arrays[Mesh.ARRAY_CUSTOM0] = d._own
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	for i in part.get_surface_override_material_count():
		part.set_surface_override_material(i, null)
	part.mesh = mesh
	_outline(part, house)
	if not part.tree_exiting.has_connections():
		part.tree_exiting.connect(func() -> void: part.material_override = null, CONNECT_ONE_SHOT)
	switch.replace_finish(part, paints[0], paints[1])


# The glow around a lit bulb is a flat square that faces the eye. A socket stuck out of it and cut a dark arch into it.
# This disc bends forward around a bulb of radius r, so it lies in front of the socket. Or all of it stands `ahead`.
static func _halo(halo: MeshInstance3D, r: float, ahead := 0.0) -> void:
	var reach: float = halo.mesh.size.x * .5
	var points := PackedVector3Array()
	var spots := PackedVector2Array()
	var corners := PackedInt32Array()
	var rings := [Vector2(0, ahead), Vector2(reach, ahead)] if ahead else [Vector2.ZERO, Vector2(r * 1.02, 0), Vector2(r * 1.25, r * 1.1), Vector2(reach, r * 1.1)]
	for ring: Vector2 in rings:
		for i in 24:
			var out := Vector2.from_angle(TAU * i / 24) * ring.x
			if points.size() >= 24:
				var k := points.size()
				var next := k + 1 if i < 23 else k - 23
				corners.append_array([k - 24, k, next, k - 24, next, next - 24])
			points.push_back(Vector3(out.x, out.y, ring.y))
			spots.push_back(Vector2(.5, .5) + out / reach * .5)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = spots
	arrays[Mesh.ARRAY_INDEX] = corners
	var disc := ArrayMesh.new()
	disc.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	halo.mesh = disc


# Glass on a lathe: `line` runs from the crown on. Around the crown every second corner falls together with the next one,
# because the rings are small there.
static func _blown(d: Drawn, at: Vector3, axis: Vector3, line: Array, tint: Color, sides: int) -> void:
	var across := axis.cross(Vector3.FORWARD if absf(axis.z) < .9 else Vector3.RIGHT).normalized()
	var beside := axis.cross(across).normalized()
	var widest := 0.0
	for p: Vector2 in line:
		widest = maxf(widest, p.x)
	var small := true
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for p: Vector2 in line:
		small = small and p.x < widest * .6
		var ring := PackedVector3Array()
		for i in sides:
			var a := TAU * (i - i % 2 if small else i) / sides
			ring.push_back(at + axis * p.y + (across * cos(a) + beside * sin(a)) * p.x)
		rings.push_back(ring)
		tints.push_back(tint)
	d.skin(rings, tints, across)


# How wide a pear is at a distance y from its crown. r: its globe, tall: where its neck ends.
static func _pear(y: float, r: float, neck: float, tall: float) -> float:
	if y <= r:
		return sqrt(maxf(r * r - (r - y) * (r - y), 0))
	var u := minf((y - r) / (tall - r), 1)
	return lerpf(r, neck, u * u * (3 - 2 * u))


# A bulb that was turned in Blender with few sides: the same line, turned again and smooth from the globe to the neck.
static func _again(d: Drawn, mesh: Mesh, way: Vector3) -> void:
	var own := mesh.get_aabb()
	var middle := own.get_center()
	var tall := own.size.y
	var line: Array[Vector2] = []
	for p: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var high := (p - middle).dot(way)
		line.append(Vector2((p - middle - way * high).length(), high + tall * .5))
	line.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	var clean: Array[Vector2] = []
	for p in line:
		if clean.is_empty() or clean[-1].distance_to(p) > .0004 and not (p.x < .0005 and p.y > tall * .5):     # its end is shut, in the holder
			clean.append(p)
	for turn in 2:                                       # the globe of the kit meets its neck at a slight angle
		var before := clean.duplicate()
		for i in range(1, clean.size() - 1):
			if clean[i].y > tall * .55:
				clean[i] = before[i].lerp((before[i - 1] + before[i + 1]) * .5, .5)
	var curve := Curve2D.new()                           # even steps on a curve through its points, so no corner is left
	curve.bake_interval = .0005
	for i in clean.size():
		var before := clean[i - 1] if i else Vector2(-clean[1].x, clean[1].y)
		var slope := (clean[mini(i + 1, clean.size() - 1)] - before) / 6
		curve.add_point(clean[i], -slope, slope)
	line.clear()
	for i in 19:
		line.append(curve.sample_baked(curve.get_baked_length() * i / 18, true))
	_blown(d, middle - way * tall * .5, way, line, GLASS, 40 if own.size.x > .04 else 28)


# A pear of glass with a neck and a brass thread, in the place of a ball. `way` points from the crown to the holder, whose
# edge is `reach` away. `chain`: where a chain begins, if there is one. `through`: a lining or a holder has it. `ringed`: a
# brass ring closes the holder around the glass. `mouth`: the holder's own thread, and the neck must fit into it.
static func _bulb(d: Drawn, own: AABB, way: Vector3, reach: float, chain: Vector3, through: bool, ringed := true, mouth := 0.0) -> Callable:
	var middle := own.get_center()
	var beside := Vector2(chain.x - middle.x, chain.z - middle.z).length() if chain.is_finite() else INF
	var clip := beside < .01                             # the chain hangs from the crown of the bulb
	var r := own.size.x * .5
	if not clip:
		r = minf(r, beside - .0032)
	var far := own.size.y * .5 - (.0045 if clip else 0.0)
	if reach == INF:
		reach = own.size.y * .5
	var end := clampf(r * 2.25 - far, reach - .005, reach + .012)     # a little of the thread shows, or the neck goes in
	if mouth:
		end = reach + .0030
	r = minf(r, (far + end) / (2.0 if mouth else 2.15))
	var tall := minf(far + end, r * 2.7)
	var crown := middle + way * (end - tall)
	var neck := mouth if mouth else minf(r * .41, .0185)
	var glass := []
	for i in 11:
		glass.append(Vector2(r * sin(PI * i / 20), r * (1 - cos(PI * i / 20))))
	for i in range(1, 9):
		glass.append(Vector2(_pear(lerpf(r, tall, i / 8.0), r, neck, tall), lerpf(r, tall, i / 8.0)))
	_blown(d, crown, way, glass, GLASS, 40 if r < .045 else 48)
	var shows := reach - end
	if shows > 0.0:                                      # a plain lip covers the end of the glass. The thread begins behind it
		var thread := [BRASS, Vector2(neck - .0004, tall - .0020), Vector2(neck + .0008, tall - .0028), Vector2(neck + .0014, tall - .0022), Vector2(neck + .0014, tall - .0008),
				Vector2(neck + .0006, tall + .0002)]
		for i in ceili((shows - .0015) / .0036) * 6:     # as far as the ring hides the rest
			thread.append(Vector2(neck + .0006 - .0007 * cos(TAU * (i + 1) / 6), tall + .0002 + .0006 * (i + 1)))
		d.turn(crown, way, thread, 24)
	var high := .0058 if clip else .0030                 # the ring at the edge of the holder
	var edge := tall + shows
	var girth := maxf(_pear(edge - high, r, neck, tall), neck + .0014 if shows > 0.0 else 0.0)
	if ringed or clip:
		d.turn(crown + way * edge, -way, [BRASS, Vector2(girth - .0010, -.0030), Vector2(girth + .0038, -.0030), Vector2(girth + .0045, -.0024), Vector2(girth + .0045, high - .0020),
				Vector2(girth + .0040, high - .0008), Vector2(girth + .0031, high - .0001), Vector2(girth + .0022, high), Vector2(girth + .0012, high - .0004),
				Vector2(girth + .0004, high - .0012), Vector2(minf(girth - .0008, neck - .0010) if shows > 0.0 else girth - .0008, high - .0018)], 28)
	if clip:                                             # three wires hug the glass and carry the bell of the chain
		var line := []                                   # always as far from the glass, from the ring to the crown
		for i in 7:
			line.append(lerpf(edge - high - .0010, r, i / 6.0))
		for degrees: float in [81.0, 72.0, 63.0, 54.0, 45.0, 36.0, 27.0]:
			line.append(r * (1 - cos(deg_to_rad(degrees))))
		for i in 3:
			var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3 + .4)
			var wire := PackedVector3Array([crown + way * (edge - high + .0030) + out * (girth + .0026)])      # it ends in the ring
			for y: float in line:
				var slope := (_pear(y + .0002, r, neck, tall) - _pear(y - .0002, r, neck, tall)) / .0004
				var off := Vector2(1, -slope).normalized() * .0014
				wire.push_back(crown + way * (y + off.y) + out * (_pear(y, r, neck, tall) + off.x))
			var aside := Vector3(chain.x - middle.x, 0, chain.z - middle.z)      # the bell hangs a little beside the middle
			wire.append_array([crown - way * .0006 + out * .0100 + aside * .4, crown - way * .0013 + out * .0062 + aside * .8, crown - way * .0019 + out * .0020 + aside])
			d.pipe(wire, .0012, .0012, BRASS, 8)
	elif chain.is_finite() and not through:              # an arm from the socket
		d.rod(Vector3(middle.x, chain.y - .001, middle.z), Vector3(chain.x, chain.y - .001, chain.z), .0026, BRASS, 12)
	if chain.is_finite():
		var lift := .0012 if clip else 0.0               # up to the glass
		d.turn(chain + Vector3.UP * (.0036 + lift), Vector3.DOWN, [BRASS, Vector2.ZERO, Vector2(.0024, .0001), Vector2(.0038, .0007), Vector2(.0046, .0019), Vector2(.0047, .0035 + lift),
				Vector2(.0042, .0051 + lift), Vector2(.0039, .0067 + lift), Vector2(.0042, .0083 + lift), Vector2(.0050, .0098 + lift), Vector2(.0058, .0109 + lift), Vector2(.0062, .0118 + lift), Vector2(.0060, .0126 + lift),
				Vector2(.0052, .0127 + lift), Vector2(.0040, .0114 + lift), Vector2(.0028, .0086 + lift)], 16)
	# Darker near its neck: so a lit bulb has a shape and is not a flat white spot.
	return func(at: Vector3) -> float: return lerpf(1.45, .62, smoothstep(.30, 1.02, (at - crown).dot(way) / tall))


# A globe of milk glass that hangs from a brass saucer with three thumb screws.
static func _globe(d: Drawn, own: AABB, gilt: Color) -> Callable:
	var r := own.size.x * .5
	var middle := own.get_center()
	var low := r - .0205                                # the lip of the saucer. What is above it is out of sight
	var glass := []
	for i in 21:
		var a := (PI - acos((low + .0040) / r)) * i / 20
		glass.append(Vector2(sin(a), 1 - cos(a)) * r)
	_blown(d, middle - Vector3(0, r, 0), Vector3.UP, glass, GLASS, 50)
	var rim := sqrt(r * r - low * low)                  # a rolled lip, clear of the glass all around
	d.turn(middle, Vector3.UP, [gilt, Vector2(rim - .0050, low + .0032), Vector2(rim + .0016, low), Vector2(rim + .0037, low + .0016), Vector2(rim + .0026, low + .0044),
			Vector2(rim - .0120, low + .0104), Vector2(.0240, low + .0150)], 32)
	for i in 3:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3 + PI)
		var at := middle + Vector3(0, low + .0024, 0) + out * (rim + .0028)
		d.turn(at, out, [gilt, Vector2(.0056, 0), Vector2(.0056, .0052), Vector2(.0046, .0068), Vector2(0, .0068)], 14)
		var slot := []
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			slot.append(at + out * .0069 + (Vector3.UP.cross(out) * corner.x * .0038 + Vector3.UP * corner.y * .0007).rotated(out, .5 + i))
		d.face(slot[0], slot[1], slot[2], gilt.darkened(.75), slot[3])
	return func(at: Vector3) -> float: return lerpf(1.2, .66, smoothstep(-.75, .80, (at.y - middle.y) / r))


# The long lamp of a picture light, between two brass caps.
static func _tube(d: Drawn, own: AABB, chain: Vector3) -> Callable:
	var r := own.size.x * .5
	var middle := own.get_center()
	d.turn(middle - Vector3(0, 0, own.size.z * .5), Vector3.BACK, _both_ends([BRASS, Vector2.ZERO, Vector2(r * .30, .0002), Vector2(r * .56, .0011), Vector2(r * .77, .0030),
			Vector2(r * .90, .0062), Vector2(r * .95, .0105), Vector2(r * .95, .0190), Vector2(r, .0200), Vector2(r * 1.02, .0220), Vector2(r, .0240), Vector2(r * .95, .0250),
			Vector2(r * .84, .0262), GLASS, Vector2(r * .84, .0262), Vector2(r * .90, .0300), Vector2(r * .92, .0360)], own.size.z), 32)
	if chain.is_finite():
		d.turn(chain + Vector3.UP * .0030, Vector3.DOWN, [BRASS, Vector2.ZERO, Vector2(.0040, .0004), Vector2(.0058, .0020), Vector2(.0050, .0070), Vector2(.0068, .0110),
				Vector2(.0068, .0122), Vector2(.0044, .0110)], 14)
	return func(at: Vector3) -> float: return lerpf(1.35, .75, smoothstep(.5, .95, absf(at.z - middle.z) / own.size.z * 2.0))


# A ball chain: beads on a wire, all of one size however long it is. `low`: how far below its old end it begins.
static func _chain(cord: MeshInstance3D, low: float) -> void:
	var own := cord.get_aabb()
	var key := [own, roundi(low * 1000)]
	if not _chains.has(key):
		var r := maxf(own.size.x * .5 + .0009, .0028)
		var long := own.size.y - low
		var count := roundi(long / (r * 3.4))
		var foot := own.get_center() - Vector3(0, own.size.y * .5, 0)
		var d := Drawn.new()
		d.made = {GOLD: "brass"}
		d.strut(foot, foot + Vector3(0, long, 0), r * .30, GOLD, 5)
		for i in count:
			var at := long * (i + .5) / count
			var near := minf(at, long - at) < .040      # beside the bulb and beside the knob an eye comes close
			d.turn(foot + Vector3(0, at, 0), Vector3.UP, [GOLD] + _arc(Vector2.ZERO, r, -78, 78, 5 if near else 4), 10 if near else 8)
		_chains[key] = d.mesh_with(Drawn.paint())
	for i in cord.get_surface_override_material_count():
		cord.set_surface_override_material(i, null)
	cord.mesh = _chains[key]
	cord.material_override = null
	_light(cord)


# The colour that the build gave to a part. By now the room can have dimmed the paint, and then its own colour stands in "lit".
static func _tint(part: MeshInstance3D) -> Color:
	var paint := part.get_active_material(0) as BaseMaterial3D
	return paint.get_meta("lit", paint.albedo_color)


# ---------- three small lamps, drawn whole ----------

# A lantern on a wall, in place of its boxes: four panes that widen upwards, brass bars on their edges, a swept roof with a
# knob, a foot with a drop, and a plate with two screws. z looks out of the wall. The middle of the panes is the origin.
static func _lantern(switch: Node3D, solid: Array[MeshInstance3D], paints: Array[ShaderMaterial], house: Node) -> void:
	var piece := {}
	for part in solid:
		piece[String(part.name).trim_prefix(String(switch.prop.name) + " ")] = part
	var middle: Vector3 = piece.shade.to_global(piece.shade.get_aabb().get_center())
	var wall: Vector3 = piece.plate.to_global(piece.plate.get_aabb().get_center())
	var front := Vector3(0, 0, signf(middle.z - wall.z))
	var pose := Transform3D(Basis(Vector3.UP.cross(front), Vector3.UP, front), middle)
	var begin := func(part: MeshInstance3D) -> Drawn:
		var d := Drawn.new()
		d.made = {OUTSIDE: "brass", PANE: "glass"}
		d.frame = part.global_transform.affine_inverse() * pose
		return d

	var d: Drawn = begin.call(piece.shade)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for i in 9:
		var ring := PackedVector3Array()
		for side in 4:
			for x: float in [-.88, -.88, -.45, 0, .45, .88, .88]:
				ring.push_back(Vector3(x, 0, 1).rotated(Vector3.UP, side * PI * .5) * lerpf(.0485, .0625, i / 8.0) + Vector3(0, lerpf(-.1, .0985, i / 8.0), 0))
		rings.push_back(ring)
		tints.push_back(PANE)
	d.skin(rings, tints, Vector3.UP)
	var into := pose.affine_inverse() * (piece.shade as MeshInstance3D).global_transform
	_glows(switch, piece.shade, d, PANE, func(at: Vector3) -> float:
		at = into * at
		return lerpf(.96, .60, clampf(pow(absf(at.y + .005) / .105, 2.0) * .6 + pow(minf(absf(at.x), absf(at.z)) / .055, 2.0) * .55, 0, 1)), paints, house)

	d = begin.call(piece.cap)
	for i in 4:                                         # the bars belong to the roof: the panes glow, the bars do not
		var out := Vector3(1, 0, 1).rotated(Vector3.UP, i * PI * .5)
		var low := out * .0478 + Vector3(0, -.103, 0)
		var high := out * .0618 + Vector3(0, .101, 0)
		d.body(low, high - low, Vector3.BACK, [OUTSIDE, [0.0, Vector2(.0112, .0112), .0032], [low.distance_to(high), Vector2(.0112, .0112), .0032]], 3)
	# How wide a rolled rim is at each height: from `low` to `high`, and it bulges out by `bulge`.
	var rolled := func(low: float, high: float, wide: float, bulge: float) -> Array:
		return _arc(Vector2.ZERO, 1, -90, 90, 8).map(func(p: Vector2) -> Vector2: return Vector2(lerpf(low, high, p.y * .5 + .5), wide + 2 * bulge * p.x))
	var roof := [OUTSIDE]
	for layer: Vector2 in [Vector2(0, .140)] + rolled.call(.0, .0112, .1500, .0038) + [Vector2(.0132, .1440), Vector2(.0180, .1230), Vector2(.0255, .1030), Vector2(.0350, .0860), Vector2(.0460, .0740),
			Vector2(.0560, .0680)] + rolled.call(.0560, .0640, .0750, .0030) + [Vector2(.0660, .0600), Vector2(.0690, .0400), Vector2(.0705, .0230)]:
		roof.append([layer.x, Vector2.ONE * layer.y, layer.y * .13])
	d.body(Vector3(0, .0985, 0), Vector3.UP, Vector3.BACK, roof, 8)
	d.turn(Vector3(0, .1670, 0), Vector3.UP, [OUTSIDE, Vector2(.0082, 0), Vector2(.0068, .0028), Vector2(.0062, .0056)] + _arc(Vector2(0, .0168), .0134, -56, 52, 9)
			+ [Vector2(.0058, .0290), Vector2(.0036, .0306), Vector2(.0020, .0318), Vector2(0, .0326)], 28)
	_wear(d, piece.cap, house)

	d = begin.call(piece.foot)
	# A tray with a rolled rim. Below it a step, and then the metal swings in to the drop.
	var tray := [OUTSIDE]
	for layer: Vector2 in [Vector2(0, .1040)] + rolled.call(.0, .0106, .1090, .0036) + [
			Vector2(.0106, .0960), Vector2(.0126, .0940), Vector2(.0150, .0910), Vector2(.0178, .0850), Vector2(.0206, .0760), Vector2(.0236, .0650), Vector2(.0270, .0540),
			Vector2(.0306, .0440), Vector2(.0338, .0370), Vector2(.0350, .0310), Vector2(.0354, .0200)]:
		tray.append([layer.x, Vector2.ONE * layer.y, layer.y * .13])
	d.body(Vector3(0, -.1, 0), Vector3.DOWN, Vector3.BACK, tray, 8)
	d.turn(Vector3(0, -.1345, 0), Vector3.DOWN, [OUTSIDE, Vector2(.0076, 0), Vector2(.0066, .0020), Vector2(.0062, .0040)] + _arc(Vector2(0, .0122), .0106, -52, 48, 8)
			+ [Vector2(.0050, .0218), Vector2(.0030, .0232), Vector2(.0016, .0242), Vector2(0, .0248)], 24)
	_wear(d, piece.foot, house)

	d = begin.call(piece.plate)
	var plate := [OUTSIDE]
	for layer: Vector2 in [Vector2(0, 0), Vector2(.0202, 0), Vector2(.0224, .0010), Vector2(.0238, .0034), Vector2(.0244, .0070), Vector2(.0244, .0160), Vector2(.0264, .0172), Vector2(.0282, .0196),
			Vector2(.0292, .0228), Vector2(.0295, .0262)]:
		plate.append([layer.x, Vector2(.100, .320) - Vector2.ONE * layer.y, .034 - layer.y * .5])
	d.body(Vector3(0, .010, -.100), Vector3.BACK, Vector3.UP, plate, 10)      # it begins at the wall
	for side: float in [-1.0, 1.0]:
		_screw(.0050, OUTSIDE, "brass").stamp(d, _pose(Vector3(0, .010 + side * .1392, -.0706), Vector3.BACK, .6 * side))
	_wear(d, piece.plate, house)

	d = begin.call(piece.arm)                           # a short arm holds the foot
	d.turn(Vector3(0, -.1060, -.0710), Vector3.BACK, [OUTSIDE, Vector2(.0152, 0), Vector2(.0152, .0018), Vector2(.0146, .0030), Vector2(.0132, .0040), Vector2(.0112, .0050),
			Vector2(.0096, .0064), Vector2(.0090, .0084), Vector2(.0090, .0400)], 24)
	_wear(d, piece.arm, house)


# The bar of the vanity: a brass rail with turned ends, on a steel tube under a stepped rose. All its brass is `gilt`.
static func _vanity(solid: Array[MeshInstance3D], gilt: Color, house: Node) -> void:
	for part in solid:
		var own := part.get_aabb()
		var middle := own.get_center()
		var d := Drawn.new()
		d.made = {STEEL: "steel", gilt: "brass"}
		if "rose" in String(part.name):
			var r := own.size.x * .5
			var line := []                                  # from the tube up to the ceiling
			for p: Vector2 in [Vector2(0, 0), Vector2(.285, 0), Vector2(.305, .0088), Vector2(.52, .0126), Vector2(.74, .0186), Vector2(.85, .0274), Vector2(.93, .0296), Vector2(.99, .0322),
					Vector2(1, .0386)]:
				line.append(Vector2(p.x * r, p.y))
			_blown(d, Vector3(middle.x, own.end.y - .0386, middle.z), Vector3.UP, line, gilt, 40)
		elif "bar" in String(part.name):
			var layers := []
			for layer: Array in [[0.0, .046, .020], [.0030, .0665, .0375], [.0095, .0775, .0480], [.0180, .080, .050], [.0310, .080, .050], [.0330, .0755, .0455], [.0350, .080, .050]]:
				layers.append([layer[0], Vector2(layer[1], layer[2]), layer[2] * .36])
			for i in range(layers.size() - 1, -1, -1):
				layers.append([own.size.z - layers[i][0], layers[i][1], layers[i][2]])
			d.body(middle - Vector3(0, 0, own.size.z * .5), Vector3.BACK, Vector3.UP, [gilt] + layers, 4)
		else:
			d.turn(own.position + own.size * Vector3(.5, 0, .5), Vector3.UP, [gilt, Vector2(.0270, -.0010), Vector2(.0270, .0028), Vector2(.0244, .0056), Vector2(.0206, .0074),
					Vector2(.0200, .0150), Vector2(.0160, .0160), STEEL, Vector2(.0160, .0160), Vector2(.0160, own.size.y)], 20)
		_wear(d, part, house)


# The lamp of the nursery: a star like a cushion on a thick disc with a rolled edge, and little stars around it.
static func _star(switch: Node3D, paints: Array[ShaderMaterial], house: Node) -> void:
	for part: MeshInstance3D in switch.glows:
		var own := part.get_aabb()
		var size := own.size.y / 1.809                  # from the middle of the star to its points
		var tint := _tint(part)
		var line := []
		for i in 10:
			var way := Vector2.from_angle(PI * (.5 + i / 5.0)) * size * (1.045 if i % 2 == 0 else .50)
			line.append(Vector3(way.x, way.y, 0))
		line.push_front((line[0] + line[9]) * .5)
		line.append(line[0])
		var bends := []
		for i in 10:
			bends.append(size * (.115 if i % 2 == 0 else .17))
		var edge := Drawn.bend(line, bends, .30 if size > .15 else .5)
		edge.remove_at(edge.size() - 1)
		var d := Drawn.new()
		d.made = {tint: "plastic"}
		d.frame = Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(own.end.x, own.get_center().y - size * .0955, own.get_center().z))
		var rings: Array[PackedVector3Array] = []
		var tints := PackedColorArray()
		for layer: Vector2 in [Vector2(.965, -.16), Vector2(.990, .06), Vector2(1, .24), Vector2(1, .42), Vector2(.990, .58), Vector2(.965, .72), Vector2(.92, .84), Vector2(.84, .925),
				Vector2(.70, .975), Vector2(.48, .995), Vector2(.24, 1), Vector2(0, 1)]:
			var ring := PackedVector3Array()
			for p in edge:
				ring.push_back(Vector3(p.x * layer.x, p.y * layer.x, layer.y * own.size.x))
			rings.push_back(ring)
			tints.push_back(tint)
		d.skin(rings, tints, Vector3.UP)
		var heart := d.frame.origin
		_glows(switch, part, d, tint, func(at: Vector3) -> float:
			return lerpf(1.1, .62, smoothstep(.1, 1.0, Vector2(at.y - heart.y, at.z - heart.z).length() / size)), paints, house)
	switch._halos[0].mesh = null                        # a flat glow would cut through the disc. Its floor glows instead
	var disc: MeshInstance3D = switch.prop.find_child("night light rim", true, false)
	switch.trims[disc] = []
	var own := disc.get_aabb()
	var middle := own.get_center()
	var r := own.size.y * .5
	var tint := _tint(disc)
	var d := Drawn.new()
	d.made = {tint: "plastic"}
	# From the wall, 25 mm behind the old disc, to a floor that the star nearly touches.
	d.turn(Vector3(own.end.x + .025, middle.y, middle.z), Vector3.LEFT, [tint, Vector2(r - .004, 0), Vector2(r, .0050), Vector2(r, .0340), Vector2(r - .0018, .0425),
			Vector2(r - .0068, .0500), Vector2(r - .0145, .0550), Vector2(r - .0225, .0565), Vector2(r - .0300, .0550), Vector2(r - .0345, .0515), Vector2(r - .0365, .0490), Vector2(r - .0400, .0478),
			Vector2(r * .70, .0478), Vector2(r * .55, .0478), Vector2(r * .40, .0478), Vector2(0, .0478)], 72)
	_glows(switch, disc, d, tint, func(at: Vector3) -> float:
		return .85 * (1 - smoothstep(.30, .92, Vector2(at.y - middle.y, at.z - middle.z).length() / r)), paints, house)
