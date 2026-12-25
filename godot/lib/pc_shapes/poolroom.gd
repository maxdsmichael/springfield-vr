# The pool table at Moe's: bed, rails, pockets, cabinet, legs, the lamp above, buttons, balls and cue.
# Everything is drawn in the frame of lib/pool: x along the bed, y up from the cloth, metres. The balls bounce where
# table.gd says, so the noses of the cushions, their round ends and the holes are exactly there.
const Drawn := preload("res://lib/pc_shapes/drawn.gd")
const Table := preload("res://lib/pool/table.gd")
const INK := Color("#291824")
const WOOD := Color("#8e3d38")
const BRASS := Color("#efb04a")
const IVORY := Color("#fff2c5")
const CLOTH := Color("#218572")
const CUSHION := Color("#125947")
const SKIRT := Color("#99344a")
const SPOT := Color("#b6d3a0")
const BED := Color("#43212b")
const APRON := Color("#943b62")
const LEG := Color("#733533")
const EDGE := Vector2(1.244, .654)     # the outside of the rails
const ROUND := .085                    # and the radius of its corners
const HOLE := .0712                    # how wide the holes in the cloth are
const LIP := .0735                     # and how far from their middle the leather stands
const BACK := .0280                    # from the nose of a cushion to the wood behind it
const LAMP := 1.519                    # the middle of the lamp above the cloth
const FLAT := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)   # turns what faces +z to the ceiling

static var _paint: StandardMaterial3D


# One paint for all of it. It lies on the part and not in the mesh, so that the room's switch dims it. `light` shines by itself.
static func _wear(part: MeshInstance3D, d: Drawn, light: Drawn = null) -> void:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = .8
	var mesh := d.mesh_with(null)
	if light:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, light.mesh_with(null).surface_get_arrays(0))
	part.material_override = null
	part.mesh = mesh
	part.set_surface_override_material(0, _paint)
	Stuff.show(part, 0)
	if light:
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.vertex_color_use_as_albedo = true
		glow.vertex_color_is_srgb = true
		glow.albedo_color = Color(1.25, 1.22, 1.15)
		part.set_surface_override_material(1, glow)


# `top` is the still part of the table and its lamp in one mesh. `furniture`: lib/pool/furniture.gd, with the buttons.
static func table(furniture: Node3D, top: MeshInstance3D) -> void:
	var d := Drawn.new()
	_rails(d)
	_leather(d)
	_holes(d)
	_plates(d)
	_lamp(d)
	# The bed already has soft contact shadows under the balls, around
	# the pockets and under the rails. Bake the falloff from the long
	# lamp into its own lit surface too, so the screen-space shadows
	# don't drag dark trails across the cloth at a shallow angle.
	var lit := Drawn.new()
	_cloth(lit)
	_pane(lit)
	_wear(top, d, lit)
	for i in 6:
		_collar(furniture.rings[i], Table.POCKETS[i])
	for look: Array in [[BRASS, "brass"], [INK, "leather"]]:
		furniture.rings[0].material_override = furniture.paint(look[0])
		Stuff.whole(furniture.rings[0], look[1])
	var cap := Drawn.new()
	cap.frame.basis = FLAT
	_tray(cap, Vector3.ZERO, [[-.0080, Vector2(.0700, .1170), .0095], [.0035, Vector2(.0700, .1170), .0095], [.0060, Vector2(.0690, .1160), .0090],
			[.0074, Vector2(.0668, .1138), .0080], [.0080, Vector2(.0636, .1106), .0066]], 4, true)
	var shape := cap.mesh_with(null)
	var letters: FontFile = ThemeDB.fallback_font.duplicate()
	letters.multichannel_signed_distance_field = true        # sharp under your finger
	letters.generate_mipmaps = true                          # and calm from across the room
	for button: PushButton in furniture.buttons.values():
		var part: MeshInstance3D = button.part
		part.mesh = shape
		Stuff.whole(part, "dull_plastic")
		var word: Label3D = part.get_child(0)
		word.font = letters


# As body() in drawn.gd, but it faces +z and its back is open. Each layer is [how far out, size, radius of the corners].
static func _tray(d: Drawn, at: Vector3, layers: Array, steps: int, shut := false) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	var reach := Vector2.ZERO
	for layer: Variant in layers:
		if layer is Color:
			tint = layer
			continue
		var ring := PackedVector3Array()
		for p in Drawn.plate(layer[1], layer[2], steps):
			ring.push_back(at + Vector3(p.x, p.y, layer[0]))
		rings.push_back(ring)
		tints.push_back(tint)
		reach = reach.max(layer[1])
	if shut:
		var middle := PackedVector3Array()
		middle.resize(rings[0].size())
		middle.fill(at + Vector3.BACK * layers[-1][0])
		rings.push_back(middle)
		tints.push_back(tint)
	d.skin(rings, tints, Vector3.RIGHT if reach.x > reach.y else Vector3.UP)


# A band that runs all the way round: each layer is (how far in from the edge, height), from the bottom up.
static func _around(d: Drawn, half: Vector2, corner: float, layers: Array, steps: int, shut := false) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	for layer: Variant in layers:
		if layer is Color:
			tint = layer
			continue
		var ring := PackedVector3Array()
		for p in Drawn.plate((half - Vector2.ONE * layer.x) * 2.0, maxf(corner - layer.x, .0005), steps):
			ring.push_back(Vector3(p.x, layer.y, -p.y))
		rings.push_back(ring)
		tints.push_back(tint)
	if shut:
		var middle := PackedVector3Array()
		middle.resize(rings[-1].size())
		middle.fill(Vector3(0, rings[-1][0].y, 0))
		rings.push_back(middle)
		tints.push_back(tint)
	d.skin(rings, tints)


# Drawn where x and z are positive, and laid into the other corners too. A mirrored ring runs the other way round.
static func _copies(d: Drawn, rings: Array[PackedVector3Array], tints: PackedColorArray, ways: Array[Vector2], grain := Vector3.RIGHT) -> void:
	for way in ways:
		var copy: Array[PackedVector3Array] = []
		for ring in rings:
			var other := Transform3D(Basis.from_scale(Vector3(way.x, 1, way.y)), Vector3.ZERO) * ring
			if way.x * way.y < 0:
				other.reverse()
			copy.push_back(other)
		d.skin(copy, tints, grain)


# The shade that collects in corners, laid into the paint of all that was drawn since `first`.
static func _shade(d: Drawn, first: int, dark: Callable) -> void:
	var colours := d._colors
	for i in range(first, colours.size()):
		colours[i] = colours[i].darkened(clampf(dark.call(d._points[i]), 0, 1))
	d._colors = colours


# How dark the cloth is at a place: under the noses, and where it goes down into a hole.
static func _cloth_shade(at: Vector3) -> float:
	var p := Vector2(absf(at.x), absf(at.z))
	var side := Vector2(maxf(maxf(Table.SIDE - p.x, p.x - Table.X + Table.CORNER), 0), maxf(Table.Z - p.y, 0)).length()
	var end := Vector2(maxf(Table.X - p.x, 0), maxf(p.y - Table.Z + Table.CORNER, 0)).length()
	var hole := minf(p.distance_to(Vector2(Table.X, Table.Z)), p.distance_to(Vector2(0, Table.Z))) - HOLE
	var near := minf(side, end)
	var lamp := .13 * pow(p.x / Table.X, 2) + .11 * pow(p.y / Table.Z, 2)
	return lamp + .25 * exp(-near / .018) + .16 * exp(-near / .12) + .30 * exp(-maxf(hole, 0) / .010)


static func _cloth(d: Drawn) -> void:
	var felt := CLOTH * Color(.68, .84, .64)
	var spot := SPOT.lerp(felt, .55).darkened(.12)
	var under := .034           # it runs on below the cushions, as far as the wood
	var half := Vector2(Table.X, Table.Z) + Vector2.ONE * under
	var places := PackedVector2Array()
	# Points lie closer together where the shade changes: round the holes and along the noses.
	for pocket: Vector2 in Table.POCKETS:
		for ring: Vector2 in [Vector2(HOLE, 28), Vector2(.084, 26), Vector2(.104, 22), Vector2(.130, 18)]:
			var found := PackedVector2Array()
			for i in int(ring.y):
				found.push_back(pocket + Vector2.from_angle(TAU * i / ring.y) * ring.x)
			for way: float in [-1, 1]:
				var run := way * sqrt(ring.x * ring.x - under * under)
				found.push_back(Vector2(pocket.x + run, signf(pocket.y) * half.y))
				if pocket.x:
					found.push_back(Vector2(signf(pocket.x) * half.x, pocket.y + run))
			for p in found:
				if absf(p.x) < half.x + .0001 and absf(p.y) < half.y + .0001:
					places.push_back(p)
		# And at the ends of the two cushions beside it. Each: where its nose ends, the way along it, the way off it.
		var bed := -pocket.sign()
		var ends := [[pocket + Vector2.RIGHT * Table.SIDE, Vector2.RIGHT, bed], [pocket + Vector2.LEFT * Table.SIDE, Vector2.LEFT, bed]]
		if pocket.x:
			var x := Vector2(bed.x, 0)
			var z := Vector2(0, bed.y)
			ends = [[pocket + x * Table.CORNER, x, z], [pocket + z * Table.CORNER, z, x]]
		for end: Array in ends:
			for along: float in [0, .022, .046, .072]:
				for off: float in [-.010, .003, .016, .034]:
					var p: Vector2 = end[0] + end[1] * along + end[2] * off
					if p.distance_to(pocket) > HOLE + .006:
						places.push_back(p)
	for x: float in [0, .14, .28, .42, .56, .70, .84, .97, 1.045, 1.083, 1.104, 1.12, half.x]:
		for z: float in [0, .15, .30, .41, .485, .523, .544, .56, half.y]:
			for way: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var p := Vector2(x, z) * way
				if way.x < 0 and x == 0 or way.y < 0 and z == 0 or Table.POCKETS.any(func(hole: Vector2) -> bool: return p.distance_to(hole) < .150):
					continue
				# Not quite in rows: points on a perfect grid can be joined in two ways, and that confuses it. The border stays straight.
				var loose := Vector2(float(x < half.x), float(z < half.y)) * .001
				places.push_back(p + Vector2(sin(places.size() * 12.9898), cos(places.size() * 78.233)) * loose)
	for p in places:
		d._points.push_back(Vector3(p.x, 0, p.y))
		d._normals.push_back(Vector3.UP)
		d._colors.push_back(felt)
	var joined := Geometry2D.triangulate_delaunay(places)
	for i in range(0, joined.size(), 3):
		var a := places[joined[i]]
		var b := places[joined[i + 1]]
		var c := places[joined[i + 2]]
		var middle := (a + b + c) / 3.0
		if Table.POCKETS.all(func(hole: Vector2) -> bool: return middle.distance_to(hole) > HOLE):
			var up := (b - a).cross(c - a) < 0
			d._triangle(joined[i], joined[i + 1 if up else i + 2], joined[i + 2 if up else i + 1])
	# Over the edge of the slate it goes down into the holes.
	for pocket: Vector2 in Table.POCKETS:
		var open := asin(under / HOLE) + (PI * .25 if pocket.x else PI * .5)
		var way := (-pocket.sign()).angle()
		var steps := roundi(open / .06)
		for i in steps + 1:
			var out := Vector2.from_angle(way + lerpf(-open, open, float(i) / steps))
			for k in 3:
				var at: Vector2 = pocket + out * (HOLE - [0.0, .0020, .0034][k])
				d._points.push_back(Vector3(at.x, [0.0, -.0022, -.0130][k], at.y))
				d._normals.push_back(Vector3.UP.slerp(Vector3(-out.x, 0, -out.y), [0.0, .6, 1.0][k]))
				d._colors.push_back(felt)
			for k in 2 if i else 0:
				var j := d._points.size() - 3 + k
				d._triangle(j, j - 2, j + 1)
				d._triangle(j, j - 3, j - 2)
	_shade(d, 0, _cloth_shade)
	for end: float in [-.56, .56]:
		d.turn(Vector3(end, 0, 0), Vector3.UP, [spot, Vector2(.0120, .0003), Vector2(0, .0003)], 20)


static func _rails(d: Drawn) -> void:
	var border := BRASS.darkened(.06)     # brushed: right below the lamp a polished flat edge would burn out white
	d.made = {CUSHION: "velvet", WOOD: "oak", INK: "painted_metal", border: "steel", BRASS: "brass", IVORY: "dull_plastic"}
	var corner := PI / 3.0      # how far a round end turns before it runs back into the pocket
	var side := PI * .55
	for half: float in [0.0, PI]:
		d.frame.basis = Basis(Vector3.UP, half)
		_cushion(d, Table.SIDE, Table.X - Table.CORNER, side, corner, Table.Z)
		_cushion(d, Table.CORNER - Table.X, -Table.SIDE, corner, side, Table.Z)
		_plank(d, .084, 1.024, Table.Z + BACK, EDGE.y)
		_plank(d, -1.024, -.084, Table.Z + BACK, EDGE.y)
		d.frame.basis = Basis(Vector3.UP, half + PI * .5)
		_cushion(d, Table.CORNER - Table.Z, Table.Z - Table.CORNER, corner, corner, Table.X)
		_plank(d, -.464, .464, Table.X + BACK, EDGE.x)
	d.frame = Transform3D.IDENTITY
	_around(d, EDGE, ROUND, [INK, Vector2(.0160, -.0160), Vector2(.0095, -.0148), Vector2(.0062, -.0118), Vector2(.0050, -.0070),
			Vector2(.0046, .0000), Vector2(.0030, .0070), Vector2(.0030, .0260), Vector2(.0048, .0310), Vector2(.0090, .0335),
			Vector2(.0200, .0350)], 7)
	# Diamonds let into the wood tell the player where to aim. Below each a brass cap covers the bolt that holds the rail.
	for x: float in [-.84, -.56, -.28, .28, .56, .84]:
		for way: float in [-1, 1]:
			d.frame = Transform3D(FLAT, Vector3(x, .0549, way * .607))
			var shape := PackedVector2Array()
			for p: Vector2 in [Vector2(.0136, 0), Vector2(0, .0136), Vector2(-.0136, 0), Vector2(0, -.0136)]:
				shape.append_array([p, p])
			d.raise(shape, Vector2.ZERO, [border, Vector2(0, 0), Vector2(.03, .0008), Vector2(.17, .0008), IVORY.darkened(.14), Vector2(.18, .0007),
					Vector2(.27, .0012), Vector2(1, .0014)])
			d.frame = Transform3D.IDENTITY
			_bolt(d, Vector3(x, .0165, way * (EDGE.y - .0032)), Vector3.BACK * way)
	for z: float in [-.30, 0, .30]:
		for way: float in [-1, 1]:
			_bolt(d, Vector3(way * (EDGE.x - .0032), .0165, z), Vector3.RIGHT * way)


static func _bolt(d: Drawn, at: Vector3, out: Vector3) -> void:
	d.turn(at, out, [BRASS, Vector2(.0090, 0), Vector2(.0084, .0016), Vector2(.0050, .0038), Vector2(0, .0046)], 16)


# Rubber under cloth. It hangs over the bed, so a ball meets it at the nose. `left` and `right`: how far each round end turns.
static func _cushion(d: Drawn, from: float, to: float, left: float, right: float, nose: float) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var back := nose + BACK + .0015
	for layer: Vector2 in [Vector2(.0046, -.0010), Vector2(.0034, .0085), Vector2(.0020, .0190), Vector2(.0007, .0285), Vector2(0, .0345),
			Vector2(.0010, .0376), Vector2(.0034, .0396), Vector2(.0072, .0410), Vector2(.0160, .0438), Vector2(.0275, .0476)]:
		var r := maxf(Table.JAW - layer.x, .0006)
		var gone := layer.x + r - Table.JAW
		var ends: Array[PackedVector2Array] = []
		for way: float in [-1.0, 1.0]:
			var open := right if way > 0 else left
			var hub := Vector2((to if way > 0 else from) - way * gone * tan(open * .5), nose + Table.JAW + gone)
			var bow := PackedVector2Array()
			for i in 7:
				var a := open * i / 6.0
				bow.push_back(hub + Vector2(way * sin(a), -cos(a)) * r)
			bow.push_back(Vector2(bow[-1].x + way * (back - bow[-1].y) / tan(open), back))
			ends.push_back(bow)
		ends[1].reverse()
		var ring := PackedVector3Array([Vector3(ends[0][-1].x, layer.y, back)])
		for p in ends[1]:
			ring.push_back(Vector3(p.x, layer.y, p.y))
		for i in ends[0].size() - 1:
			ring.push_back(Vector3(ends[0][i].x, layer.y, ends[0][i].y))
		rings.push_back(ring)
		tints.push_back(CUSHION)
	var first := d._points.size()
	d.skin(rings, tints)
	# The nose stands in the light, and the bright bed throws some green up below it.
	var colours := d._colors
	var normals := d._normals
	for i in range(first, colours.size()):
		var y := d._points[i].y
		var low := 1.0 - smoothstep(.0, .032, y)
		colours[i] = CUSHION.lerp(CLOTH, .55 * low + .50 * exp(-pow((y - .0355) / .0040, 2))).darkened(.42 * low)
		normals[i] = (normals[i] + Vector3.UP * .55 * (1.0 - smoothstep(.0340, .0400, y))).normalized()
	d._colors = colours
	d._normals = normals


# The top board of a rail, round towards the player. Beside the cushion it is cut off flat: far away, the light on a thin round
# edge would break up into dots.
static func _plank(d: Drawn, from: float, to: float, a: float, b: float) -> void:
	var rings: Array[PackedVector3Array] = []
	for x: float in [from, to]:
		var ring := PackedVector3Array()
		for p: Vector2 in [Vector2(a, .0360), Vector2(a, .0484), Vector2(a + .0031, .0550), Vector2(a + .0031, .0550),
				Vector2(b - .0105, .0550), Vector2(b - .0060, .0542), Vector2(b - .0025, .0520), Vector2(b - .0005, .0486), Vector2(b, .0444),
				Vector2(b - .0008, .0398), Vector2(b - .0034, .0362), Vector2(b - .0075, .0342), Vector2(b - .0110, .0340), Vector2(a + .010, .0340)]:
			ring.push_back(Vector3(x, p.y, p.x))
		rings.push_back(ring)
	d.skin(rings, PackedColorArray([WOOD, WOOD]))


# Where a line from the middle of a corner pocket leaves the table.
static func _outside(way: Vector2, edge: Vector2, corner: float) -> Vector2:
	var from := Vector2(Table.X, Table.Z)
	var hub := edge - Vector2.ONE * corner
	var p := from + way * ((edge.y - from.y) / way.y if way.y > .001 else 9.0)
	if p.x > hub.x:
		p = from + way * ((edge.x - from.x) / way.x)
		if p.y > hub.y:
			var b := (from - hub).dot(way)
			p = from + way * (sqrt(b * b - (from - hub).length_squared() + corner * corner) - b)
	return p


# Leather over an iron holds the ends of the rails together and lines the hole: a rolled rim, a seam, brass nails.
static func _leather(d: Drawn) -> void:
	d.made = {INK: "leather", BRASS: "brass", IVORY: "linen"}
	var edge := EDGE + Vector2.ONE * .0016
	var flat := asin(BACK / LIP)
	for corner: bool in [true, false]:
		var inner := PackedVector2Array()
		var outer := PackedVector2Array()
		var sink := PackedFloat32Array([.0045, .0012, 0])
		var hole := Vector2(Table.X if corner else 0.0, Table.Z)
		var begin := hole.x - (.105 if corner else .092)
		for x: float in [begin, begin + .0014, begin + .0050]:
			inner.push_back(Vector2(x, Table.Z + BACK))
			outer.push_back(Vector2(x, edge.y))
		var steps := 19 if corner else 10
		for i in steps + 1:
			var t := float(i) / steps
			if corner:
				t += .075 * sin(TAU * t)       # shorter steps where the outside is round
			var a := lerpf(PI - flat, flat - PI * .5 if corner else flat, t)
			var p := hole + Vector2.from_angle(a) * LIP
			inner.push_back(p)
			outer.push_back(Vector2(p.x, edge.y) if a >= PI * .5 or not corner else Vector2(edge.x, p.y) if a <= 0
					else _outside(Vector2.from_angle(a), edge, ROUND + .0016))
			sink.push_back(0)
		for y: float in [.0050, .0014, 0]:
			inner.push_back(Vector2(Table.X + BACK, Table.Z - .105 + y) if corner else Vector2(.092 - y, Table.Z + BACK))
			outer.push_back(Vector2(edge.x, Table.Z - .105 + y) if corner else Vector2(.092 - y, edge.y))
		sink.append_array([0, .0012, .0045])
		var rings: Array[PackedVector3Array] = []
		var tints := PackedColorArray()
		for k in inner.size():
			var wide := inner[k].distance_to(outer[k])
			var way := inner[k].direction_to(outer[k])
			var fit := minf(1, wide / .031)
			var ring := PackedVector3Array()
			for p: Vector2 in [Vector2(0, -.0030), Vector2(0, .0450), Vector2(-.0016, .0502), Vector2(-.0011, .0558), Vector2(.0020, .0593),
					Vector2(.0062, .0602), Vector2(.0102, .0588), Vector2(.0130, .0565), Vector2(.0178, .0580)]:
				var q := inner[k] + way * p.x * fit
				ring.push_back(Vector3(q.x, p.y - (sink[k] if p.y > .04 else 0.0), q.y))
			for p: Vector2 in [Vector2(.0100, .0580), Vector2(.0036, .0558), Vector2(.0004, .0510), Vector2(0, .0330)]:
				var q := outer[k] - way * (p.x + sink[k] * .5) * fit
				ring.push_back(Vector3(q.x, p.y - (sink[k] if p.y > .04 else 0.0), q.y))
			rings.push_back(ring)
			tints.push_back(INK)
		var ways: Array[Vector2] = [Vector2(1, 1), Vector2(-1, -1)]
		if corner:
			ways.append_array([Vector2(-1, 1), Vector2(1, -1)])
		var first := d._points.size()
		_copies(d, rings, tints, ways)
		_shade(d, first, func(p: Vector3) -> float: return .82 * (1.0 - smoothstep(.004, .048, p.y)))
		for way in ways:
			var seam := Curve2D.new()
			for k in range(3, inner.size() - 3):
				seam.add_point(way * (inner[k] + inner[k].direction_to(outer[k]) * .0188 * minf(1, inner[k].distance_to(outer[k]) / .031)))
			var stitches := roundi(seam.get_baked_length() / .0115)
			for i in stitches:
				var from := seam.sample_baked((i + .18) * seam.get_baked_length() / stitches)
				var to := seam.sample_baked((i + .82) * seam.get_baked_length() / stitches)
				var thick := from.direction_to(to).orthogonal() * .0008
				var corners: Array[Vector3] = []
				for p: Vector2 in [from - thick, to - thick, to + thick, from + thick]:
					corners.push_back(Vector3(p.x, .0585, p.y))
				d.face(corners[0], corners[1], corners[2], IVORY, corners[3])
			for at: Vector2 in ([Vector2(1.036, .628), Vector2(1.2035, .6290), Vector2(1.200, .474)] if corner else [Vector2(-.077, .630), Vector2(.077, .630)]):
				d.turn(Vector3(at.x * way.x, .0572, at.y * way.y), Vector3.UP, [BRASS, Vector2(.0076, 0), Vector2(.0070, .0024), Vector2(.0044, .0044),
						Vector2(0, .0053)], 12)


# A throat of dark leather, and in it the net that takes the ball down out of the light. Below the bed it is no wider than
# the room behind the panels of the cabinet.
static func _holes(d: Drawn) -> void:
	d.made = {INK: "leather", IVORY: "linen"}
	var first := d._points.size()
	var bag := [INK, Vector2(.0740, -.0025), Vector2(.0660, -.0180), Vector2(.0590, -.0390), Vector2(.0460, -.0630), Vector2(.0440, -.0900),
			Vector2(.0400, -.1200), Vector2(0, -.1500)]
	for p: Vector2 in Table.POCKETS:
		var at := Vector3(p.x, 0, p.y)
		d.turn(at, Vector3.UP, bag, 16)
		for lean: float in [-1, 1]:
			for i in 10:
				var a := PackedVector3Array()
				for k in 5:                       # the strings that lean left meet those that lean right at each of these heights
					var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + lean * k * .5) / 10.0)
					var knot: Vector3 = at + way * (bag[k + 2].x * .982 - .0006) + Vector3.UP * bag[k + 2].y
					var along := way.cross(Vector3.UP) * .0014
					a.append_array([knot - along, knot + along])
				for k in range(0, a.size() - 2, 2):
					d.face(a[k + 1], a[k], a[k + 2], IVORY.darkened(.35), a[k + 3])
	_shade(d, first, func(p: Vector3) -> float: return 1.0 - .92 * smoothstep(-.115, .004, p.y))


# The rim of a pocket is a button. It lies in the cloth at the mouth and rises to a padded roll at the back.
static func _collar(part: MeshInstance3D, pocket: Vector2) -> void:
	var d := Drawn.new()
	var corner := pocket.x != 0
	var out := Vector3(signf(pocket.x), 0, signf(pocket.y)).normalized()
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for i in 33:
		var a := PI + TAU * i / 32.0      # the seam is in the mouth, where it is thinnest
		var bent := absf(angle_difference(0, a))
		var up := 1.0 - (smoothstep(1.55, 2.40, bent) if corner else smoothstep(.62, 1.35, bent))
		var way := out.rotated(Vector3.UP, a)
		var ring := PackedVector3Array()
		var high := lerpf(-.0082, .0065, up)
		var low := lerpf(-.0110, -.0065, up)
		for turned: float in [0, -90, -180, -225, -270, -315]:         # its under side is never seen
			var b := deg_to_rad(turned)
			ring.push_back(way * (.0645 + .0065 * cos(b)) + Vector3.UP * ((high + low) * .5 + (high - low) * .5 * sin(b)))
		rings.push_back(ring)
		tints.push_back(Color.WHITE)
	d.skin(rings, tints)
	part.mesh = d.mesh_with(null)


# Every button stands in a brass frame that is let into the rail.
static func _plates(d: Drawn) -> void:
	d.made = {BRASS: "steel", INK: "dull_plastic"}
	d.frame.basis = FLAT
	for side: float in [-1.192, 1.192]:
		for i in 6:
			d.frame.origin = Vector3(side, .0546, (i - 2.5) * .142)
			_tray(d, Vector3.ZERO, [BRASS, [0.0, Vector2(.0804, .1274), .0142], [.0020, Vector2(.0790, .1260), .0135], [.0022, Vector2(.0752, .1222), .0116],
					INK, [.0010, Vector2(.0744, .1214), .0112]], 5, true)
	d.frame = Transform3D.IDENTITY


static func _lamp(d: Drawn) -> void:
	d.made = {INK: "painted_wood", BRASS: "steel", SKIRT: "painted_metal"}
	_around(d, Vector2(.869, .470), .004, [INK, Vector2(0, LAMP - .241), Vector2(0, LAMP + .241)], 1)
	# A crown of brass, and a low roof that carries the two pipes.
	_around(d, Vector2(.890, .488), .030, [BRASS, Vector2(.0200, 1.7540), Vector2(.0110, 1.7552), Vector2(.0085, 1.7580), Vector2(.0100, 1.7612),
			Vector2(.0100, 1.7640), Vector2(.0062, 1.7690), Vector2(.0014, 1.7730), Vector2(0, 1.7775), Vector2(.0014, 1.7822), Vector2(.0050, 1.7850),
			Vector2(.0070, 1.7880), Vector2(.0100, 1.7895), INK, Vector2(.0180, 1.7890), Vector2(.0280, 1.7930), Vector2(.0520, 1.8050),
			Vector2(.1100, 1.8180), Vector2(.2000, 1.8250), Vector2(.3000, 1.8270)], 5, true)
	# The skirt opens like a bell round the light.
	_around(d, Vector2(.905, .498), .036, [SKIRT, Vector2(.0420, 1.2500), Vector2(.0400, 1.2440), Vector2(.0120, 1.2425), BRASS, Vector2(.0120, 1.2425),
			Vector2(.0030, 1.2432), Vector2(0, 1.2460), Vector2(.0030, 1.2490), SKIRT, Vector2(.0030, 1.2490), Vector2(.0036, 1.2560),
			Vector2(.0070, 1.2630), Vector2(.0130, 1.2690), Vector2(.0215, 1.2740), Vector2(.0310, 1.2790), Vector2(.0370, 1.2830)], 5)
	for x: float in [-1, 1]:
		for z: float in [-1, 1]:
			d.turn(Vector3(x * .869, 1.2790, z * .4700), Vector3.UP, [BRASS, Vector2(.0195, 0), Vector2(.0195, .0040), Vector2(.0170, .0070),
					Vector2(.0135, .0090), Vector2(.0165, .0130), Vector2(.0165, .0170), Vector2(.0125, .0215), Vector2(.0125, .4560),
					Vector2(.0165, .4600), Vector2(.0165, .4645), Vector2(.0135, .4680), Vector2(.0180, .4720), Vector2(.0195, .4770)], 12)
	# A frame round each picture.
	for i in 4:
		var size := Vector2(1.650, .451) if i % 2 == 0 else Vector2(.915, .385)
		var room := Vector2(.030, .030) if i % 2 == 0 else Vector2(.024, .096)
		d.frame = Transform3D(Basis(Vector3.UP, PI * .5 * i), Vector3(0, LAMP, 0)).translated_local(Vector3(0, 0, .4695 if i % 2 == 0 else .8685))
		var frame := []
		for p: Variant in [INK, Vector2(1, 0), Vector2(1, .0060), Vector2(.90, .0095), Vector2(.70, .0110), Vector2(.50, .0095), Vector2(.42, .0065),
				BRASS, Vector2(.42, .0065), Vector2(.34, .0085), Vector2(.20, .0090), Vector2(.06, .0075), Vector2(0, .0030)]:
			frame.push_back(p if p is Color else [p.y, size + room * p.x, .0004 + .006 * p.x])
		_tray(d, Vector3.ZERO, frame, 2)
	d.frame = Transform3D.IDENTITY
	for x: float in [-.29, .29]:        # bars between the panes
		var bar := Drawn.bend([Vector3(x, 1.2405, .4800), Vector3(x, 1.2400, .4600), Vector3(x, 1.2265, .4380), Vector3(x, 1.2265, -.4380),
				Vector3(x, 1.2400, -.4600), Vector3(x, 1.2405, -.4800)], .012)
		var end := Drawn.length(bar)
		d.sweep(bar, [BRASS, Vector2(0, 0), Vector2(.0055, .0004), Vector2(.0075, .0030), Vector2(.0075, end - .0030), Vector2(.0055, end - .0004), Vector2(0, end)],
				8, Vector2(1, .55), Vector3.RIGHT)
	for x: float in [-.584, .584]:
		d.turn(Vector3(x, 1.8180, 0), Vector3.UP, [BRASS, Vector2(.0420, 0), Vector2(.0420, .0085), Vector2(.0390, .0125), Vector2(.0280, .0160),
				Vector2(.0230, .0230), Vector2(.0225, .0330), Vector2(.0205, .0360), INK, Vector2(.0160, .0360), Vector2(.0160, .2240),
				BRASS, Vector2(.0200, .2240), Vector2(.0220, .2260), Vector2(.0240, .2340), Vector2(.0330, .2430), Vector2(.0480, .2490),
				Vector2(.0520, .2540), Vector2(.0520, .2640)], 16)


# The three opal panes under the lamp. Each is brightest in the middle, below its bulb.
static func _pane(d: Drawn) -> void:
	var first := d._points.size()
	var along := [0.0, .10, .20, .28, .30, .38, .48, .58, .68, .78, .835, .860, .872]
	var across := [0.0, .10, .20, .30, .39, .435, .455, .466]
	for way: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		for i in along.size() - 1:
			for k in across.size() - 1:
				var corners: Array[Vector3] = []
				for p: Vector2 in [Vector2(along[i], across[k]), Vector2(along[i + 1], across[k]), Vector2(along[i + 1], across[k + 1]), Vector2(along[i], across[k + 1])]:
					var rim := minf(.872 - p.x, .466 - p.y)
					corners.push_back(Vector3(p.x * way.x, 1.2285 + .0195 * exp(-rim / .010), p.y * way.y))
				if way.x * way.y < 0:
					corners.reverse()
				d.face(corners[0], corners[1], corners[2], IVORY, corners[3])
	var colours := d._colors
	for i in range(first, colours.size()):
		var p := d._points[i].abs()
		var bulb := minf(p.x, absf(p.x - .58))
		var bright := exp(-bulb * bulb / .045 - p.z * p.z / .11) * (1.0 - .45 * exp(-minf(.872 - p.x, .466 - p.z) / .030))
		colours[i] = Color(lerpf(.90, 1, bright), lerpf(.62, .97, bright), lerpf(.30, .86, bright))
	d._colors = colours


# The boxes below the rails are parts of the room (rooms/moes/spec.json). Each keeps its place, its size and its colour.
static func cabinet(bed: MeshInstance3D) -> void:
	var room := bed.get_parent()
	var d := Drawn.new()
	d.made = {BED: "painted_metal"}
	d.frame.origin.y = .069
	_around(d, Vector2(1.240, .650), .081, [BED, Vector2(.0400, -.0690), Vector2(.0310, -.0682), Vector2(.0245, -.0655), Vector2(.0205, -.0612),
			Vector2(.0180, -.0570), Vector2(.0100, -.0550), Vector2(.0040, -.0500), Vector2(.0008, -.0430), Vector2(0, -.0350), Vector2(.0010, -.0270),
			Vector2(.0046, -.0205), Vector2(.0100, -.0165), Vector2(.0170, -.0150)], 7)
	_wear(bed, d)
	d = Drawn.new()
	d.frame.origin.y = .363
	_apron(d)
	_wear(room.get_node("pool apron"), d)
	d = Drawn.new()
	_leg(d)
	var first: MeshInstance3D
	for part: String in ["south west foot", "north west foot", "south east foot", "north east foot"]:
		var foot: MeshInstance3D = room.get_node(part)
		if first == null:
			_wear(foot, d)
			first = foot
			continue
		foot.mesh = first.mesh
		foot.set_surface_override_material(0, _paint)
		Stuff.show(foot, 0)


# Frames and raised panels between round corner posts. At both ends is the window where the balls come back.
static func _apron(d: Drawn) -> void:
	d.made = {APRON: "painted_wood", BRASS: "steel", INK: "leather"}
	var half := Vector2(1.195, .616)
	var deep := .009             # the panels lie this far back in their frames
	var low := -.363
	var high := -.069
	var window := Vector2(.482, .104)
	var middle := -.188
	for way: float in [-1, 1]:
		d.frame.basis = Basis(Vector3.UP, 0.0 if way > 0 else PI)
		d.panel(0, (low + high) * .5, half.y - deep, 2.30, high - low, APRON)
		for x: float in [-1.1175, -.372, .372, 1.1175]:
			_board(d, Vector3(x, -.2115, half.y - deep), Vector2(.066, .226), deep)
		for x: float in [-.7445, 0, .7445]:
			_field(d, Vector3(x, -.2180, half.y - deep), Vector2(.645, .186), deep)
		d.frame.basis = Basis(Vector3.UP, way * PI * .5)
		d.pierced(0, (low + high) * .5, half.x - deep, 1.14, high - low, APRON, [Rect2(Vector2(0, middle) - window * .5, window)])
		for x: float in [-.5385, -.285, .285, .5385]:
			_board(d, Vector3(x, -.2115, half.x - deep), Vector2(.066 if absf(x) > .4 else .050, .226), deep)
		for x: float in [-.408, .408]:
			_field(d, Vector3(x, -.2180, half.x - deep), Vector2(.152, .186), deep)
		_window(d, Vector3(0, middle, half.x), window, deep)
	d.frame.basis = Basis.IDENTITY
	# Only the outer side of the round posts. The bags of the pockets hang behind them.
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for p: Vector2 in [Vector2(.0450, .0040), Vector2(.0480, .0100), Vector2(.0480, .0150), Vector2(.0450, .0200), Vector2(.0425, .0230),
			Vector2(.0425, .2060), Vector2(.0450, .2090), Vector2(.0480, .2140), Vector2(.0480, .2190), Vector2(.0450, .2250)]:
		var ring := PackedVector3Array()
		for i in 10:
			var a := deg_to_rad(lerpf(105, -15, i / 9.0))
			ring.push_back(Vector3(half.x - .045 + p.x * cos(a), low + .030 + p.y, half.y - .045 + p.x * sin(a)))
		ring.insert(0, ring[0])
		ring.push_back(ring[-1])
		rings.push_back(ring)
		tints.push_back(APRON)
	_copies(d, rings, tints, [Vector2(1, 1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1)], Vector3.UP)
	# A foot moulding below, a frieze above with a line of brass in it.
	_around(d, half, .045, [APRON, Vector2(.0300, low), Vector2(.0020, low), Vector2(-.0030, low + .0030), Vector2(-.0045, low + .0090),
			Vector2(-.0030, low + .0150), Vector2(.0010, low + .0190), Vector2(.0010, low + .0340), Vector2(.0035, low + .0385), Vector2(.0100, low + .0400)], 7)
	_around(d, half, .045, [APRON, Vector2(.0100, high - .0440), Vector2(.0035, high - .0425), Vector2(0, high - .0380), Vector2(0, -.0935), BRASS,
			Vector2(0, -.0935), Vector2(-.0034, -.0922), Vector2(-.0050, -.0895), Vector2(-.0050, -.0845), Vector2(-.0034, -.0818), Vector2(0, -.0805),
			APRON, Vector2(0, -.0805), Vector2(0, high + .004)], 7)
	d.face(Vector3(-1.17, low + .001, -.59), Vector3(1.17, low + .001, -.59), Vector3(1.17, low + .001, .59), APRON.darkened(.5), Vector3(-1.17, low + .001, .59))


# A piece of the frame, with soft edges.
static func _board(d: Drawn, at: Vector3, size: Vector2, thick: float) -> void:
	d.edge = .004
	d.box(at + Vector3.BACK * (thick * .5 - .001), Vector3(size.x, size.y, thick + .002), APRON)
	d.edge = 0


# A raised panel.
static func _field(d: Drawn, at: Vector3, size: Vector2, thick: float) -> void:
	_tray(d, at, [APRON, [-.001, size, .0060], [.0022, size - Vector2.ONE * .0020, .0060], [.0034, size - Vector2.ONE * .0070, .0055],
			[thick - .0022, size - Vector2.ONE * .0400, .0050], [thick - .0002, size - Vector2.ONE * .0500, .0050]], 2, true)


# A tray behind the end of the table, in a brass frame with a lip to rest a ball on.
static func _window(d: Drawn, at: Vector3, size: Vector2, deep: float) -> void:
	var first := d._points.size()
	_tray(d, at, [INK, [-.010, size + Vector2.ONE * .004, .018], [-.050, size + Vector2.ONE * .002, .017], [-.090, size - Vector2(.020, .030), .012]], 3, true)
	var front := d.frame * at
	var out := d.frame.basis.z
	_shade(d, first, func(p: Vector3) -> float: return .75 * clampf((front - p).dot(out) / .06, 0, 1))
	var frame := [BRASS]
	for p: Vector3 in [Vector3(-deep - .001, .024, .026), Vector3(.0026, .024, .026), Vector3(.0050, .0190, .0235), Vector3(.0058, .0120, .021),
			Vector3(.0044, .0036, .018), Vector3(.0008, 0, .016), Vector3(-.012, 0, .016)]:
		frame.push_back([p.x, size + Vector2.ONE * p.y, p.z])
	_tray(d, at, frame, 4)
	d.body(at + Vector3(-.2465, -.047, .008), Vector3.RIGHT, Vector3.UP, [BRASS, [0.0, Vector2(.0170, .0090), .0040], [.0020, Vector2(.0224, .0136), .0060],
			[.0070, Vector2(.0250, .0160), .0070], [.4860, Vector2(.0250, .0160), .0070], [.4910, Vector2(.0224, .0136), .0060], [.4930, Vector2(.0170, .0090), .0040]], 3)


# Turned from one thick post: a square head, a belly, a round foot on an iron pad.
static func _leg(d: Drawn) -> void:
	d.made = {LEG: "mahogany", INK: "iron"}
	d.turn(Vector3.ZERO, Vector3.UP, [INK, Vector2(.0375, 0), Vector2(.0375, .0085), Vector2(.0350, .0100), LEG, Vector2(.0400, .0100),
			Vector2(.0520, .0150), Vector2(.0598, .0260), Vector2(.0620, .0390), Vector2(.0598, .0520), Vector2(.0520, .0630), Vector2(.0400, .0690),
			Vector2(.0390, .0735), Vector2(.0445, .0785), Vector2(.0445, .0870), Vector2(.0370, .0920), Vector2(.0370, .1060),
			Vector2(.0440, .1390), Vector2(.0550, .1790), Vector2(.0600, .2160), Vector2(.0565, .2480), Vector2(.0460, .2780),
			Vector2(.0390, .2960), Vector2(.0520, .3010), Vector2(.0545, .3080), Vector2(.0500, .3170), Vector2(.0460, .3190)], 20)
	d.body(Vector3(0, .3190, 0), Vector3.UP, Vector3.FORWARD, [LEG, [0.0, Vector2(.0980, .0980), .0200], [.0050, Vector2(.1180, .1180), .0180],
			[.0160, Vector2(.1280, .1280), .0120], [.0880, Vector2(.1280, .1280), .0120]], 3)


# --- balls ---

const BALL := """
shader_type spatial;
render_mode specular_disabled;
// Polished resin. No room here has a mirror image of itself to give, so the ball works out what it would show: the long
// pane of the lamp above it, and below the green of the cloth.

uniform sampler2D spots : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 swatches[8] : source_color;
uniform mat4 to_table;
uniform vec3 lamp;        // half its length, its height, half its width
uniform vec3 cloth : source_color;
uniform vec3 pane : source_color;

varying vec3 local;
varying flat int number;

void vertex() {
	local = NORMAL;
	number = INSTANCE_ID;
}

void fragment() {
	vec3 n = normalize(local);
	vec3 white = vec3(0.93, 0.86, 0.70);
	vec3 paint = white;
	if (number > 0) {
		paint = swatches[(number - 1) % 8];
		if (number > 8) {
			float band = abs(n.x);
			float soft = max(fwidth(band), 0.0001);
			paint = mix(paint, white, smoothstep(0.56 - soft, 0.56 + soft, band));
		}
		float cap = abs(n.y);
		float soft = max(fwidth(cap), 0.0001);
		vec2 spot = vec2(n.x * sign(n.y), n.z) * 0.98 + 0.5;
		vec2 cell = vec2(float(number % 4), float(number / 4));
		vec2 at = (cell + clamp(spot, 0.02, 0.98)) * 0.25;
		float word = textureGrad(spots, at, dFdx(n.xz) * 0.245, dFdy(n.xz) * 0.245).a;
		paint = mix(paint, mix(white, vec3(0.012, 0.006, 0.008), word), smoothstep(0.879 - soft, 0.879 + soft, cap));
	}
	mat3 turned = mat3(to_table) * mat3(INV_VIEW_MATRIX);
	vec3 place = (to_table * INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 up = turned * NORMAL;
	vec3 ray = turned * reflect(-VIEW, NORMAL);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	float shine = 0.0;
	if (ray.y > 0.02) {
		vec2 hit = abs(place.xz + ray.xz * (lamp.y - place.y) / ray.y);
		vec2 blur = vec2(0.05) + 0.06 * hit;
		vec2 inside = 1.0 - smoothstep(lamp.xz - blur, lamp.xz + blur, hit);
		shine = inside.x * inside.y;
	}
	float lower = 1.0 - smoothstep(-0.8, 0.25, ray.y);
	float dark = smoothstep(-0.13, 0.0, place.y);                 // on its way down a pocket
	ALBEDO = paint * mix(0.50, 1.0, smoothstep(-1.0, 0.25, up.y)) * dark;
	ROUGHNESS = 0.3;
	EMISSION = (pane * shine * (0.58 + 0.42 * fresnel) + cloth * lower * (0.05 + 0.40 * fresnel) + vec3(0.10, 0.08, 0.10) * fresnel * (1.0 - lower)) * dark;
}
"""


# Rounder balls with the lamp in them, and a soft shade below each.
static func balls(home: Node3D, numbers: SubViewport, palette: Array) -> void:
	var copies := home.find_children("*", "MultiMeshInstance3D", false, false)     # the balls, and what lies under them
	var colours := PackedColorArray()
	for hex: String in palette:
		colours.push_back(Color(hex))
	var ball: SphereMesh = copies[0].multimesh.mesh
	ball.radial_segments = 36
	ball.rings = 19
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = BALL
	paint.set_shader_parameter("swatches", colours)
	paint.set_shader_parameter("to_table", home.global_transform.affine_inverse())
	paint.set_shader_parameter("lamp", Vector3(.863, 1.235, .449))
	paint.set_shader_parameter("cloth", CLOTH)
	paint.set_shader_parameter("pane", IVORY)
	copies[0].material_override = paint
	# A mirror cannot read the shader (behaviours/mirror.gd). It shows each ball in one colour, a striped one paler.
	var racked: MultiMesh = copies[0].multimesh
	racked.instance_count = 0
	racked.use_colors = true
	racked.instance_count = 16
	for i in 16:
		racked.set_instance_color(i, IVORY if i == 0 else colours[(i - 1) % 8].lerp(IVORY, .4 if i > 8 else 0.0))
	copies[0].set_meta("reflection_colour", Color.WHITE)
	var d := Drawn.new()
	var r := Table.R
	d.turn(Vector3.ZERO, Vector3.UP, [Color.WHITE, Vector2(r * 1.70, 0), Vector2(r * 1.35, 0), Vector2(r * 1.05, 0), Vector2(r * .78, 0), Vector2(r * .45, 0),
			Vector2(0, 0)], 24)
	var tints := d._colors
	for i in tints.size():
		var out := Vector2(d._points[i].x, d._points[i].z).length() / r
		tints[i] = Color(.01, .05, .04, .98 * pow(1.0 - smoothstep(.35, 1.70, out), 1.4))
	d._colors = tints
	copies[1].multimesh.mesh = d.mesh_with(null)
	var shade := StandardMaterial3D.new()
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.vertex_color_use_as_albedo = true
	shade.vertex_color_is_srgb = true
	copies[1].material_override = shade
	numbers.size *= 2
	numbers.size_2d_override = numbers.size / 2
	numbers.size_2d_override_stretch = true
	paint.set_shader_parameter("spots", numbers.get_texture())
	_print(numbers, paint)


# Small copies of the numbers keep them calm from across the room. The picture is read back once, before the door opens.
static func _print(numbers: SubViewport, paint: ShaderMaterial) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in 2:
		await RenderingServer.frame_post_draw
	if not is_instance_valid(numbers):
		return
	var picture := numbers.get_texture().get_image()
	if picture and not picture.is_empty():
		picture.generate_mipmaps()
		paint.set_shader_parameter("spots", ImageTexture.create_from_image(picture))
		numbers.queue_free()


# --- cue ---

const TIP := Color("#5b9fd6")
const FERRULE := Color("#fff7dc")
const MAPLE := Color("#eeb675")
const JOINT := Color("#ffd578")
const BUTT := Color("#522435")
const BUMPER := Color("#221927")
const WRAP := Color("#2f2436")


# One long turned piece, from the chalked tip at the origin to the rubber foot.
static func cue(shaft: Node3D) -> void:
	var d := Drawn.new()
	var pearl := FERRULE.darkened(.14)
	d.made = {TIP: "leather", pearl: "dull_plastic", FERRULE: "ivory", MAPLE: "oak", JOINT: "brass", BUTT: "mahogany", BUMPER: "rubber", WRAP: "linen"}
	var profile := [TIP, Vector2(0, 0), Vector2(.0030, .0003), Vector2(.0050, .0016), Vector2(.0060, .0046), Vector2(.0060, .0078),
			BUMPER, Vector2(.0060, .0078), Vector2(.0061, .0092), FERRULE, Vector2(.0061, .0092), Vector2(.0065, .0385),
			BUMPER, Vector2(.0065, .0385), Vector2(.0065, .0410), MAPLE, Vector2(.0065, .0410), Vector2(.0068, .2000), Vector2(.0077, .4200),
			Vector2(.0095, .6600), Vector2(.0123, .9180), BUMPER, Vector2(.0123, .9180), Vector2(.0125, .9225)]
	profile.append_array(_band(.0125, .9225, .9285) + [FERRULE, Vector2(.0125, .9285), Vector2(.0126, .9365)])
	profile.append_array(_band(.0126, .9365, .9590) + _band(.0126, .9590, .9850) + [BUTT, Vector2(.0126, .9850), Vector2(.0140, 1.1180)])
	profile.append_array(_band(.0140, 1.1180, 1.1240) + [WRAP, Vector2(.0140, 1.1240), Vector2(.0147, 1.1275), Vector2(.0152, 1.2865), Vector2(.0148, 1.2900)])
	profile.append_array(_band(.0148, 1.2900, 1.2960) + [BUTT, Vector2(.0148, 1.2960), Vector2(.0154, 1.3400)])
	profile.append_array(_band(.0154, 1.3400, 1.3450) + [FERRULE, Vector2(.0154, 1.3450), Vector2(.0154, 1.3560)])
	profile.append_array(_band(.0154, 1.3560, 1.3610) + [BUTT, Vector2(.0154, 1.3610), Vector2(.0159, 1.4050)])
	profile.append_array([BUMPER, Vector2(.0163, 1.4050), Vector2(.0163, 1.4200), Vector2(.0153, 1.4215), Vector2(.0153, 1.4235), Vector2(.0163, 1.4250),
			Vector2(.0161, 1.4370), Vector2(.0136, 1.4435), Vector2(0, 1.4450)])
	d.turn(Vector3.ZERO, Vector3.BACK, profile, 14)
	# Four long points let into the butt, each with a thin line of brass round it.
	for i in 4:
		for inlay: Array in [[JOINT, 1.1178, .9980, .345, .00020], [pearl, 1.1178, 1.0120, .270, .00034]]:
			var last: Array[Vector3] = []
			for k in 4:
				var z := lerpf(inlay[1], inlay[2], k / 3.0)
				var r: float = lerpf(.0126, .0140, (z - .985) / .133) + inlay[4]
				var row: Array[Vector3] = []
				for a: float in [-1, -.5, 0, .5, 1]:
					row.push_back(Vector3(0, r, z).rotated(Vector3.BACK, TAU * (i + .5) / 4.0 + a * inlay[3] * (1.0 - k / 3.0)))
				if last:
					for j in 4:
						d.face(last[j + 1], last[j], row[j], inlay[0], row[j + 1])
				last = row
	var part := MeshInstance3D.new()
	part.set_meta("no_ink", true)
	_wear(part, d)
	shaft.add_child(part)


# A ring of brass round the cue, a little proud and soft at both edges.
static func _band(r: float, from: float, to: float) -> Array:
	return [JOINT, Vector2(r, from), Vector2(r + .0008, from + .0012), Vector2(r + .0008, to - .0012), Vector2(r, to)]


# The hands of the other player catch the light as yours do. A shirt cuff with a brass link covers the place where they end.
static func hand(rig: Node3D, old: StandardMaterial3D) -> void:
	var skin := ShaderMaterial.new()
	skin.shader = load("res://shaders/pc_hand.gdshader")
	skin.set_shader_parameter("skin_color", old.albedo_color)
	skin.next_pass = old.next_pass
	var left := rig.name.begins_with("Left")
	# The rounder model of the same hand, on the same bones.
	var fine: Node = load("res://addons/godot-xr-tools/hands/model/Hand_Nails_%s.gltf" % ("L" if left else "R")).instantiate()
	var better: MeshInstance3D = fine.find_children("*", "MeshInstance3D", true, false)[0]
	for part: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		part.mesh = better.mesh
		part.skin = better.skin
		part.material_override = skin
	fine.free()
	var d := Drawn.new()
	d.made = {FERRULE: "linen", JOINT: "brass"}
	var wrist := Vector2(.0280, .0420)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	# (how thick, how far along the arm): from the inside round the hem, along the outside with a seam near each end, and in again
	for layer: Vector2 in [Vector2(.0000, .0360), Vector2(.0000, .0135), Vector2(.0008, .0112), Vector2(.0024, .0104), Vector2(.0040, .0114), Vector2(.0046, .0135),
			Vector2(.0047, .0165), Vector2(.0040, .0171), Vector2(.0047, .0177), Vector2(.0052, .0360), Vector2(.0048, .0533), Vector2(.0041, .0539),
			Vector2(.0048, .0545), Vector2(.0045, .0575), Vector2(.0028, .0592), Vector2(.0008, .0580), Vector2(.0000, .0555), Vector2(.0000, .0360), Vector2(-.0420, .0360)]:
		var ring := PackedVector3Array()
		for i in 24:
			var a := TAU * i / 24.0
			ring.push_back(Vector3(cos(a) * maxf(wrist.x + layer.x, 0), sin(a) * maxf(wrist.y + layer.x, 0), layer.y))
		rings.push_back(ring)
		tints.push_back(FERRULE)
	d.skin(rings, tints, Vector3.BACK)
	_shade(d, 0, func(p: Vector3) -> float: return .6 if Vector2(p.x / wrist.x, p.y / wrist.y).length() < 1.02 and p.z > .0136 else 0.0)
	d.turn(Vector3(-.0325, -.0060, .0355), Vector3.LEFT, [JOINT, Vector2(.0062, 0), Vector2(.0062, .0012), Vector2(.0050, .0026), Vector2(.0028, .0036), Vector2(0, .0040)], 12)
	var cuff := MeshInstance3D.new()
	cuff.set_meta("no_ink", true)
	_wear(cuff, d)
	cuff.position = Vector3(.0032 if left else -.0032, -.0024, 0)
	cuff.rotation.z = 0.0 if left else PI      # the link is on the back of the hand
	rig.get_child(0).add_child(cuff)
