# The inside of both family cars, as the driver and the passengers see it. Metres in the car's own frame: x to the
# right, y up from the floor, z to the back. The two sides are alike, so the left one is drawn and then seen in a mirror.
# The dashboard's parts are in millimetres, like lib/car_dashboard.gd.
# A whole cabin has 40,000 triangles to spend. So what grows out of something has no back, and piping is half a cord. A
# curve gets as many steps as keep its corners under .6 mm, which is one dot in the eye's view of it from 60 cm.
const Drawn := preload("res://lib/pc_shapes/drawn.gd")

const CARPET := Color("#493841")
const PIPING := Color("#B97A7B")
const CHARCOAL := Color("#38313C")
const RUBBER := Color("#302A33")
const RIB := Color("#615A65")          # worn by shoes, and it shows in the dark under a dashboard
const WEBBING := Color("#3F3947")
const INK := Color("#241D30")
const SLATE := Color("#524559")
const STEEL := Color("#BEC8CB")
const CHROME := Color("#CBC0B5")
const LEVER := Color("#A19AA0")
const RED := Color("#E65D45")
const SILL := Color("#654851")
const VISOR := Color("#B98271")
const LAMP := Color("#FFF0D6")
const MIRROR := Color("#9DA4A5")      # with the sky in it a quiet grey. The town's live mirrors lie on it (town/vehicle/rear_view.gd)
const LINER := Color("#794F5B")
const ARM := Color("#A77679")
const POCKET := Color("#593444")
const HEM := Color("#BF8179")
const KNOB := Color("#493F47")
const HOUSING := Color("#624754")
const PEDAL_PIN := Vector3(0, .640, -.546)
const LEVER_FOOT := Vector3(0, .5230, -.2205)
const RIM := Color("#39283A")
const MADE := {CARPET: "carpet", PIPING: "vinyl", CHARCOAL: "dull_plastic", RUBBER: "rubber", RIB: "rubber", WEBBING: "denim", INK: "dull_plastic",
		SLATE: "dull_plastic", STEEL: "chrome", CHROME: "chrome", LEVER: "chrome", RED: "plastic", SILL: "vinyl", VISOR: "vinyl", LAMP: "plastic",
		MIRROR: "chrome", LINER: "vinyl", ARM: "vinyl", POCKET: "vinyl", HEM: "vinyl", KNOB: "plastic", HOUSING: "painted_metal"}


static func _drawing(more: Dictionary) -> Drawn:
	var d := Drawn.new()
	var made := MADE.duplicate()
	made.merge(more, true)
	d.made = made
	return d


# The part keeps the paint that the light of its room tints. The corners say what each piece is made of.
static func _wear(drawing: ArrayMesh, part: MeshInstance3D) -> void:
	var paint := part.material_override as BaseMaterial3D
	paint.remove_meta("stuff")
	part.mesh = drawing
	part.material_override = null
	part.set_surface_override_material(0, paint)
	Stuff.show(part, 0)


# A piece that a driver moves: beside `part`, in the same paint, with its origin where it turns.
static func _beside(part: MeshInstance3D, title: String, at: Vector3, d: Drawn) -> void:
	var piece := MeshInstance3D.new()
	piece.name = title
	piece.mesh = d.mesh_with(null)
	piece.transform = part.transform * Transform3D(Basis(), at)
	piece.set_surface_override_material(0, part.get_surface_override_material(0))
	part.get_parent().add_child(piece)
	Stuff.show(piece, 0)


# From now on it is its own mirror image.
static func _mirror(d: Drawn) -> void:
	var glass := Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
	d._points = glass * d._points
	d._normals = glass * d._normals
	for i in range(0, d._indices.size(), 3):
		var other := d._indices[i + 1]
		d._indices[i + 1] = d._indices[i + 2]
		d._indices[i + 2] = other


static func _tip(ring: PackedVector3Array) -> PackedVector3Array:
	var middle := Vector3.ZERO
	for p in ring:
		middle += p / ring.size()
	var tip := PackedVector3Array()
	tip.resize(ring.size())
	tip.fill(middle)
	return tip


# A body from a row of sections, shut at both ends. Each section runs counterclockwise seen from the last one.
static func _loft(d: Drawn, rings: Array[PackedVector3Array], tint: Color, grain: Vector3) -> void:
	var shut: Array[PackedVector3Array] = [_tip(rings[0])]
	shut.append_array(rings)
	shut.push_back(_tip(rings[-1]))
	var tints := PackedColorArray()
	tints.resize(shut.size())
	tints.fill(tint)
	d.skin(shut, tints, grain)


# Like Drawn.body, but it grows out of something, so its first end stays open. A Color behind the last layer paints the face.
static func _shell(d: Drawn, at: Vector3, axis: Vector3, up: Vector3, layers: Array, steps: int) -> void:
	var side := up.cross(axis)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for layer: Variant in layers:
		if layer is Color:
			tints.push_back(layer)
			continue
		if tints.size() == rings.size():
			tints.push_back(tints[-1])
		var ring := PackedVector3Array()
		for p in Drawn.plate(layer[1], layer[2], steps):
			ring.push_back(at + axis * layer[0] + side * p.x + up * p.y)
		rings.push_back(ring)
	if tints.size() == rings.size():
		tints.push_back(tints[-1])
	rings.push_back(_tip(rings[-1]))
	d.skin(rings, tints, axis)


# An open sheet: rows of points, and which way each of them looks. A row runs counterclockwise seen from the last one.
static func _sheet(d: Drawn, rows: Array[PackedVector3Array], leans: Array[PackedVector3Array], tint: Color, grain: Vector3) -> void:
	var first := d._points.size()
	var n := rows[0].size()
	for i in rows.size():
		for j in n:
			d._points.push_back(d.frame * rows[i][j])
			d._normals.push_back((d.frame.basis * leans[i][j]).normalized())
			d._colors.push_back(tint)
	for i in rows.size() - 1:
		for j in n - 1:
			var a := first + i * n + j
			d._triangle(a, a + 1, a + n + 1)
			d._triangle(a, a + n + 1, a + n)
	if d.made:
		d._piece(first, grain)


# Half a cord. The x of a pose points out of the seam, and its z runs along it. Shorter poses make the end of a roll round.
static func _cord(d: Drawn, line: PackedVector3Array, poses: Array[Basis], r: float, tint: Color, faces := 2) -> void:
	var rows: Array[PackedVector3Array] = []
	var leans: Array[PackedVector3Array] = []
	for i in line.size():
		var a := maxi(i - 1, 0)
		var b := mini(i + 1, line.size() - 1)
		var thins := (poses[a].x.length() - poses[b].x.length()) * r / line[a].distance_to(line[b])
		var row := PackedVector3Array()
		var lean := PackedVector3Array()
		for j in faces + 1:
			var way := poses[i] * Vector3.RIGHT.rotated(Vector3.BACK, PI * (float(j) / faces - .5))
			row.push_back(line[i] + way * r)
			lean.push_back(way.normalized() + poses[i].z * thins)
		rows.push_back(row)
		leans.push_back(lean)
	_sheet(d, rows, leans, tint, line[1] - line[0])


# Piping along a line, with a round tip at each end. `out`: which way it looks where it starts.
static func _piping(d: Drawn, line: PackedVector3Array, out: Vector3, r: float, tint: Color, faces := 2) -> void:
	var poses := Drawn._frames(line, out)
	poses.insert(0, Basis(Vector3.ZERO, Vector3.ZERO, poses[0].z))
	poses.push_back(Basis(Vector3.ZERO, Vector3.ZERO, poses[-1].z))
	var path := line.duplicate()
	path[0] += line[0].direction_to(line[1]) * r * .7
	path[-1] += line[-1].direction_to(line[-2]) * r * .7
	path.insert(0, line[0])
	path.push_back(line[-1])
	_cord(d, path, poses, r, tint, faces)


# Piping that meets its own start. The line runs counterclockwise round the edge of a cushion. `lie`: the angle by which
# the piping lies further on the front of it.
static func _loop(d: Drawn, line: PackedVector3Array, front: Vector3, r: float, tint: Color, lie := 0.0) -> void:
	var poses: Array[Basis] = []
	for i in line.size() + 1:
		var on := line[i - 1].direction_to(line[(i + 1) % line.size()])
		var out := on.cross(front) * cos(lie) + front * sin(lie)
		poses.push_back(Basis(out, on.cross(out), on))
	_cord(d, line + PackedVector3Array([line[0]]), poses, r, tint)


# A strip of webbing. Its wide side lies along `across`.
static func _strap(d: Drawn, line: PackedVector3Array, across: Vector3, wide: float) -> void:
	var rings: Array[PackedVector3Array] = []
	var poses := Drawn._frames(line, across)
	for i in line.size():
		var ring := PackedVector3Array()
		for p: Vector3 in [Vector3(wide, -.002, 0), Vector3(wide, .002, 0), Vector3(-wide, .002, 0), Vector3(-wide, -.002, 0)]:
			for twice in 2:              # so it keeps its edges
				ring.push_back(line[i] + poses[i] * p)
		rings.push_back(ring)
	_loft(d, rings, WEBBING, line[-1] - line[0])


# --- seats ------------------------------------------------------------------------------------------------------------

# The section of an upholstered cushion: soft sides, a bolster along each, and between them a flat bed for the pleats.
static func _padded(pose: Transform3D, w: float, low: float, top: float, rise: float) -> PackedVector3Array:
	var k := minf(1.0, (top - low) / .09)
	var a := w - .040
	var bed := minf(.228, w - .100)
	var dip := .013 * k * clampf(rise / .004, 0, 1)          # no bed where the section is flat, at the top of the back
	var half := PackedVector2Array([Vector2(w - .012 * k, low), Vector2(w, low + .030 * k), Vector2(w, top - .040 * k), Vector2(w - .010 * k, top - .016 * k),
			Vector2(a, top + rise * .55), Vector2(lerpf(a, bed, .32), top + rise), Vector2(lerpf(a, bed, .66), top + rise * .5), Vector2(bed, top - dip)])
	var ring := PackedVector3Array()
	for p in half:
		ring.push_back(pose * Vector3(p.x, p.y, 0))
	for i in range(half.size() - 1, -1, -1):
		ring.push_back(pose * Vector3(-half[i].x, half[i].y, 0))
	return ring


# Stuffed pleats, side by side along a line. An end that is drawn in looks round. `ends`: 1 the first, 2 the last, 3 both.
static func _pleats(d: Drawn, line: PackedVector3Array, across: Vector3, wide: float, count: int, high: float, tint: Color, ends: int, near_eye := true) -> void:
	var poses := Drawn._frames(line, across)
	var section := [Vector3(0, 0, 1), Vector3(.16, .72, .55), Vector3(.5, 1, 0), Vector3(.84, .72, -.55), Vector3(1, 0, -1)]
	if not near_eye:
		section = [Vector3(0, 0, 1), Vector3(.24, .84, .42), Vector3(.76, .84, -.42), Vector3(1, 0, -1)]
	for j in count:
		var rows: Array[PackedVector3Array] = []
		var leans: Array[PackedVector3Array] = []
		for i in line.size():
			var before := i if ends & 1 else 9
			var near := mini(before, line.size() - 1 - i if ends & 2 else 9)
			var x: float = wide * [.90, .97, 1.0][mini(near, 2)]
			var y: float = high * [.2, .8, 1.0][mini(near, 2)]
			var tilt: float = [1.2, .5, .0][mini(near, 2)] * (-1.0 if near == before else 1.0)
			var row := PackedVector3Array()
			var lean := PackedVector3Array()
			for p: Vector3 in section:
				row.push_back(line[i] + poses[i] * Vector3(x * (1.0 - 2.0 * (j + p.x) / count), y * p.y, 0))
				lean.push_back(poses[i] * Vector3(p.z, 1, tilt))
			rows.push_back(row)
			leans.push_back(lean)
		_sheet(d, rows, leans, tint, line[-1] - line[0])


# There and back again on the other side.
static func _both(path: PackedVector3Array) -> PackedVector3Array:
	for i in range(path.size() - 1, -1, -1):
		path.push_back(path[i] * Vector3(-1, 1, 1))
	return path


# Piping round the pleats of a seat. The line starts at their round end.
static func _hem(d: Drawn, line: PackedVector3Array, wide: float, out: Vector3) -> void:
	var path := PackedVector3Array()
	for i in range(line.size() - 1, 1, -1):
		path.push_back(line[i] + Vector3(wide, 0, 0))
	var on := line[0].direction_to(line[1])
	for i in range(1, 6):
		var a := PI / 10.0 * i
		path.push_back(line[0] + on * (.025 - .030 * sin(a)) + Vector3(wide - .030 * (1.0 - cos(a)), 0, 0))
	_piping(d, _both(path), out, .0045, PIPING)


# A pocket on a wall, open on top: up its outside, over a rolled hem and down again inside to a dark floor. Each layer is
# (height, how far it stands off the wall, half its width). The hem is `r` thick, and its ends go into the wall.
static func _pouch(d: Drawn, at: Vector3, layers: Array[Vector3], tint: Color, hem: Color, r: float) -> void:
	var top := layers[-1]
	var tints := PackedColorArray([tint])
	for i in layers.size():
		tints.push_back(tint)
	for a: float in [-50, 25, 100, 180]:
		layers.push_back(top + Vector3(sin(deg_to_rad(a)), cos(deg_to_rad(a)), cos(deg_to_rad(a))) * r)
		tints.push_back(hem)
	layers.push_back(top - Vector3(.034, r, r))
	tints.append_array([tint.darkened(.3), INK])
	var rings: Array[PackedVector3Array] = []
	for s in layers:
		var ring := PackedVector3Array()
		for u: float in [-1.0, -.992, -.96, -.88, -.68, .68, .88, .96, .992, 1.0]:
			ring.push_back(at + Vector3(u * s.z, s.x, sqrt(1.0 - pow(absf(u), 8.0)) * s.y))
		rings.push_back(ring)
	rings.insert(0, _tip(rings[0]))
	rings.push_back(_tip(rings[-1]))
	d.skin(rings, tints, Vector3.UP)


# The shoulder of a cushion's sections, where its piping runs.
static func _edge(rings: Array[PackedVector3Array]) -> PackedVector3Array:
	var path := PackedVector3Array()
	for ring in rings:
		path.push_back(ring[3])
	return path


# One seat: x across, y up from the car's floor, z back from the middle of the cushion.
static func _seat(d: Drawn, vinyl: Color, row: int) -> void:
	var place := d.frame
	# The cushion falls away over its front edge, so that it does not press under the knees, and behind into the fold.
	var rings: Array[PackedVector3Array] = []
	var line := PackedVector3Array([Vector3(0, .446, -.2945), Vector3(0, .462, -.2945)])
	for i in 6:
		var a := PI * i / 10.0
		var y := .081 * sin(a)
		var z := -.205 - .087 * cos(a)
		# Its lower edge is round too, or the whole front would end in one hard line.
		rings.push_back(_padded(Transform3D(Basis.IDENTITY, Vector3(0, 0, z)), .330 + .030 * sin(a), .412 + [.028, .012, .002, 0, 0, 0][i], .500 + y, .015 * sin(a)))
		line.push_back(Vector3(0, .487 + y, z) + Vector3(0, sin(a) / .081, -cos(a) / .087).normalized() * .0025)
	# The pleats bend down in small steps and end inside the back.
	for p: Vector3 in [Vector3(.015, .5825, -.060), Vector3(.013, .576, .100), Vector3(.010, .5685, .145), Vector3(.007, .556, .180), Vector3(.003, .537, .212),
			Vector3(0, .485, .292)]:
		rings.push_back(_padded(Transform3D(Basis.IDENTITY, Vector3(0, 0, p.z)), .360, .412, p.y, p.x))
		if p.z < .25:
			line.push_back(Vector3(0, p.y - .0105, p.z))
	_loft(d, rings, vinyl, Vector3.BACK)
	var welt := _edge(rings)
	for step: Vector2 in [Vector2(-.0010, -.0200), Vector2(-.0050, -.0180), Vector2(-.0125, -.0090)]:
		welt.insert(0, welt[0] + Vector3(step.x, step.y, 0))
	for side: float in [1.0, -1.0]:
		_piping(d, Transform3D(Basis.from_scale(Vector3(side, 1, 1)), Vector3.ZERO) * welt, Vector3(side, 0, -1), .004, PIPING)
	_pleats(d, line, Vector3.RIGHT, .222, 5, .011, vinyl, 1, row == 0)
	_hem(d, line, .229, Vector3.UP)
	# A plastic skirt hides the frame, which slides on two rails.
	_shell(d, Vector3(0, .384, .005), Vector3.UP, Vector3.FORWARD, [CHARCOAL, [.0, Vector2(.62, .50), .05], [.036, Vector2(.66, .53), .05]], 2)
	for x: float in [-.2, .2]:
		d.box(Vector3(x, .379, .01), Vector3(.034, .012, .54), LEVER.darkened(.3))

	# The back, straight in its own frame, which leans.
	d.frame = place * Transform3D(Basis(Vector3.RIGHT, .14), Vector3(0, .72, .26))
	rings = []
	for s: Array in [[-.236, .318, .020, .0, -.044], [-.205, .337, .048, .008, -.063], [-.130, .345, .0655, .017, -.069], [.000, .3445, .0650, .018, -.068],
			[.120, .343, .0560, .017, -.063], [.166, .3420, .0502, .012, -.0593], [.186, .3370, .0455, .009, -.0550], [.202, .3262, .0390, .006, -.0490],
			[.2135, .3115, .0295, .002, -.0400], [.2195, .2955, .0185, .0, -.0285], [.222, .277, .008, .0, -.018]]:
		rings.push_back(_padded(Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(0, s[0], 0)), s[1], s[4], s[2], s[3]))
	_loft(d, rings, vinyl, Vector3.UP)
	welt = _edge(rings.slice(0, -1))
	welt[-1].y += .0018
	_piping(d, _both(welt), Vector3(1, 0, -1), .004, PIPING)          # it crosses before the posts
	line = PackedVector3Array([Vector3(0, .152, -.0415), Vector3(0, .144, -.0425), Vector3(0, .126, -.0447), Vector3(0, .000, -.0545), Vector3(0, -.130, -.0552),
			Vector3(0, -.205, -.0378), Vector3(0, -.222, -.0245)])
	_hem(d, line, .229, Vector3.FORWARD)
	line.reverse()
	_pleats(d, line, Vector3.RIGHT, .222, 5, .011, vinyl, 2, row == 0)
	if row == 0:
		# What the passengers behind see: a pocket for maps.
		_pouch(d, Vector3(0, 0, .0620), [Vector3(-.195, .007, .188), Vector3(-.1915, .0155, .207), Vector3(-.181, .0220, .2195), Vector3(-.160, .0250, .2245),
				Vector3(-.004, .0245, .2245)], vinyl, PIPING, .0045)

	# The head rest stands on two posts. The piping runs where its two halves are sewn together, a little sunk in.
	var steps := 6 if row == 0 else 4
	d.body(Vector3(0, .309, -.001), Vector3.BACK, Vector3.UP, [PIPING, [-.066, Vector2(.216, .044), .021], [-.0585, Vector2(.276, .088), .041],
			[-.041, Vector2(.314, .118), .052], [.0, Vector2(.330, .130), .056], [.036, Vector2(.310, .115), .051], [.054, Vector2(.268, .084), .039],
			[.061, Vector2(.206, .040), .019]], steps)
	var seam := PackedVector3Array()
	for p in Drawn.plate(Vector2(.326, .126), .054, steps):
		seam.push_back(Vector3(p.x, p.y + .309, -.001))
	_loop(d, seam, Vector3.BACK, .0055, vinyl)
	for x: float in [-.075, .075]:          # the collars fit on the flat top of the back, behind its piping
		d.turn(Vector3(x, .215, .006), Vector3.UP, [CHROME, Vector2(.0056, 0), Vector2(.0056, .045)], 10)
		d.turn(Vector3(x, .2200, .006), Vector3.UP, [CHARCOAL, Vector2(.0104, 0), Vector2(.0098, .0054), Vector2(.0054, .0070)], 12)
	d.frame = place
	if row == 0:
		# The hinge of the back, with the wheel that tilts it.
		d.turn(Vector3(-.350, .505, .205), Vector3.LEFT, [CHARCOAL, Vector2(.046, 0), Vector2(.0455, .0115), Vector2(.040, .015), Vector2(.028, .015),
				LEVER, Vector2(.0268, .0292), Vector2(0, .031)], 16)


# --- belts, floor and doors' feet -------------------------------------------------------------------------------------

# The left belt of the front seats. It hangs down the pillar between the doors, and its lock stands beside the cushion.
static func _belt(d: Drawn) -> void:
	var out := Vector3(.961, -.276, 0)          # the pillar leans in
	var up := Vector3(.276, .961, 0)
	var plate := Vector3(-.7085, 1.186, .160)
	# The strap comes out of a framed slot in the plate and runs over the frame's lower edge.
	var line := PackedVector3Array([plate + out * .0120 - up * .0125, plate + out * .0175 - up * .0170, plate + out * .0178 - up * .0240])
	line.append_array(Drawn.flow([plate + out * .0165 - up * .0340, Vector3(-.7400, 1.030, .160), Vector3(-.7830, .880, .160), Vector3(-.7925, .800, .160),
			Vector3(-.7920, .560, .163), Vector3(-.7700, .462, .176)], 2))
	_strap(d, line, Vector3.BACK, .023)
	_shell(d, plate, out, up, [CHARCOAL, [.0, Vector2(.071, .060), .021], [.0100, Vector2(.0695, .0585), .0203], [.0130, Vector2(.0650, .0540), .018]], 4)
	d.turn(plate + out * .0125 + up * .0125, out, [CHROME, Vector2(.0100, 0), Vector2(.0088, .0044), Vector2(0, .0062)], 14)
	_shell(d, plate - up * .0125, out, up, [CHROME, [.0125, Vector2(.0560, .0165), .0075], [.0147, Vector2(.0540, .0145), .0068], [.0138, Vector2(.0505, .0110), .0050], INK], 3)
	# The tongue waits half way down.
	_shell(d, Vector3(-.7985, .712, .1605), Vector3.RIGHT, Vector3.UP, [CHARCOAL, [.0, Vector2(.058, .024), .007], [.0115, Vector2(.058, .024), .007],
			[.0145, Vector2(.053, .019), .005]], 3)
	_shell(d, Vector3(-.7895, .679, .1605), Vector3.RIGHT, Vector3.UP, [CHROME, [.0, Vector2(.036, .050), .009], [.0026, Vector2(.036, .050), .009]], 3)
	_shell(d, Vector3(-.7870, .674, .1605), Vector3.RIGHT, Vector3.UP, [INK, [.0004, Vector2(.018, .010), .003]], 3)

	# The lock stands in a sleeve that is sewn into the cushion: a shell round the steel, a red button, and the slot in
	# front of it. The narrow ring inside a flat top keeps the light on it even.
	var lock := d.frame
	d.frame = lock * Transform3D(Basis(Vector3.BACK, -.18) * Basis(Vector3.RIGHT, .04), Vector3(-.111, .5895, .126))
	_shell(d, Vector3.ZERO, Vector3.UP, Vector3.FORWARD, [PIPING, [-.0220, Vector2(.0730, .0870), .032], [.0020, Vector2(.0710, .0850), .031], [.0042, Vector2(.0650, .0790), .029],
			[.0028, Vector2(.0580, .0710), .025], INK], 6)
	d.frame = lock * Transform3D(Basis(Vector3.RIGHT, -.16), Vector3(-.111, .582, .126))
	_shell(d, Vector3.ZERO, Vector3.UP, Vector3.FORWARD, [CHARCOAL, [-.004, Vector2(.0490, .0570), .0150], [.012, Vector2(.052, .062), .016],
			[.0265, Vector2(.0505, .0600), .0155], [.033, Vector2(.0420, .0510), .0120]], 4)
	_shell(d, Vector3(0, .0325, .0075), Vector3.UP, Vector3.FORWARD, [INK, [.0009, Vector2(.0380, .0300), .007]], 3)
	_shell(d, Vector3(0, .0325, .0075), Vector3.UP, Vector3.FORWARD, [RED, [.0009, Vector2(.0345, .0265), .006], [.0056, Vector2(.0342, .0262), .006],
			[.0074, Vector2(.0295, .0215), .0042], [.0074, Vector2(.0265, .0185), .0030]], 4)
	_shell(d, Vector3(0, .0325, -.0165), Vector3.UP, Vector3.FORWARD, [CHROME, [.0, Vector2(.0370, .0110), .0045], [.0018, Vector2(.0370, .0110), .0045]], 3)
	_shell(d, Vector3(0, .0325, -.0165), Vector3.UP, Vector3.FORWARD, [INK, [.0021, Vector2(.0320, .0055), .0020]], 3)
	d.frame = lock


static func _mat(d: Drawn, at: Vector3, size: Vector2, tint: Color) -> void:
	var by := func(cut: float) -> Vector2: return size - Vector2.ONE * cut * 2.0
	_shell(d, at, Vector3.UP, Vector3.FORWARD, [HEM, [.0, size, .045], [.0080, size, .045], [.0105, by.call(.004), .041], [.0085, by.call(.011), .034], tint], 4)


static func _left(d: Drawn, vinyl: Color, mat: Color, sedan: bool) -> void:
	for row in 2:
		d.frame = Transform3D(Basis.IDENTITY, Vector3(-.41, 0, .08 + row * (.74 if sedan else .88)))
		_seat(d, vinyl, row)
	d.frame = Transform3D.IDENTITY
	_belt(d)
	# The sill, with a ribbed plate for shoes under each door.
	d.body(Vector3(-.825, .40, -.785), Vector3.BACK, Vector3.UP, [SILL, [.0, Vector2(.130, .130), .026], [1.950, Vector2(.130, .130), .026]], 3)
	for z: Vector2 in [Vector2(-.27, .66), Vector2(.64, .72)]:
		_shell(d, Vector3(-.822, .4645, z.x), Vector3.UP, Vector3.FORWARD, [STEEL, [.0, Vector2(.079, z.y), .016], [.0018, Vector2(.078, z.y - .003), .0155],
				[.0040, Vector2(.071, z.y - .030), .0120], [.0040, Vector2(.068, z.y - .034), .0110]], 3)          # its ends slope down
		for x: float in [-.022, 0, .022]:
			_piping(d, PackedVector3Array([Vector3(-.822 + x, .4682, z.x - z.y * .5 + .03), Vector3(-.822 + x, .4682, z.x + z.y * .5 - .03)]), Vector3.UP, .0032, STEEL)
	_shell(d, Vector3(-.800, .6265, -.750), Vector3.RIGHT, Vector3.UP, [CARPET, [.0, Vector2(.260, .483), .032], [.050, Vector2(.259, .482), .032],
			[.058, Vector2(.241, .464), .023]], 3)
	# A pad over the wheel, where the back seat ends. In the wagon it stops under the side wall of the boot.
	var high := .454 if sedan else .428
	_shell(d, Vector3(-.740, .370, 1.197), Vector3.UP, Vector3.FORWARD, [vinyl, [.0, Vector2(.170, .186), .034], [high, Vector2(.170, .186), .034],
			[high + .0240, Vector2(.162, .178), .033], [high + .0445, Vector2(.137, .153), .029], [high + .0550, Vector2(.092, .108), .022]], 3)
	var welt := PackedVector3Array()
	for p in Drawn.plate(Vector2(.171, .187), .0345, 3):
		welt.push_back(Vector3(-.740 + p.x, .370 + high, 1.197 - p.y))
	_loop(d, welt, Vector3.UP, .004, PIPING)
	_mat(d, Vector3(-.415, .3725, -.3345), Vector2(.50, .220), mat)          # it ends where the floor starts to climb
	_mat(d, Vector3(-.415, .3725, .435 if sedan else .505), Vector2(.50, .13 if sedan else .27), mat)
	# Heels wear a hole just there, so a rubber pad lies on the front mat.
	_shell(d, Vector3(-.415, .381, -.341), Vector3.UP, Vector3.FORWARD, [RUBBER, [.0, Vector2(.26, .15), .02], [.0045, Vector2(.253, .143), .0165]], 4)
	for i in 5:
		_piping(d, PackedVector3Array([Vector3(-.525, .3855, -.391 + i * .025), Vector3(-.305, .3855, -.391 + i * .025)]), Vector3.UP, .0038, RIB, 3)
	_visor_hooks(d)


# --- the roof ---------------------------------------------------------------------------------------------------------

# How the left one lies under the roof, and the rod it turns on, in that.
const VISOR_LIES := Transform3D(Basis(Vector3.RIGHT, .1), Vector3(-.366, 1.233, -.337))
const VISOR_ROD := Vector3(0, .006, -.079)


# The pad with its rod. The driver of the town folds it down, so its upper side is drawn, too.
static func _visor(d: Drawn, vinyl: Color) -> void:
	d.body(Vector3.ZERO, Vector3.DOWN, Vector3.BACK, [VISOR, [-.0060, Vector2(.373, .162), .037], [-.0050, Vector2(.379, .168), .040], [.0050, Vector2(.379, .168), .040],
			[.0103, Vector2(.366, .155), .034], [.0125, Vector2(.336, .126), .022]], 5)
	var seam := PackedVector3Array()
	for p in Drawn.plate(Vector2(.376, .165), .0385, 5):
		seam.push_back(Vector3(p.x, 0, -p.y))
	_loop(d, seam, Vector3.UP, .0046, vinyl)
	d.rod(VISOR_ROD - Vector3(.205, 0, 0), VISOR_ROD + Vector3(.216, 0, 0), .0045, CHROME, 8)


# What holds the rod: a bracket at the pillar, and near the mirror a hook that goes round it from below.
static func _visor_hooks(d: Drawn) -> void:
	d.frame = VISOR_LIES
	_shell(d, Vector3(-.205, .022, -.079), Vector3.DOWN, Vector3.BACK, [CHARCOAL, [.0, Vector2(.030, .040), .010], [.0260, Vector2(.026, .025), .008]], 3)
	d.turn(Vector3(.209, .022, -.0745), Vector3.DOWN, [CHARCOAL, Vector2(.0125, 0), Vector2(.0118, .0080), Vector2(0, .0094)], 14)
	var hook := PackedVector3Array([Vector3(.209, .016, -.0705)])
	for i in 6:
		hook.push_back(Vector3(.209, .006, -.079) + Vector3(0, 0, .0085).rotated(Vector3.RIGHT, PI * .2 * i))
	hook.push_back(Vector3(.209, .0095, -.0875))
	var run := Drawn.length(hook)
	d.sweep(hook, [CHARCOAL, Vector2(.0036, 0), Vector2(.0036, run - .0022), Vector2(.0024, run - .0006), Vector2(0, run)], 6)
	d.frame = Transform3D.IDENTITY


# Cloth, stretched over bows: it hangs a little between them, and each seam shows as a line across the roof.
static func _roof(d: Drawn, back: float, cloth: Color) -> void:
	var front := -.512
	var bow := cloth.darkened(.24)
	var bays := roundi((back - front) / .26)
	for i in bays:
		var rows: Array[PackedVector3Array] = []
		var leans: Array[PackedVector3Array] = []
		for k in 3:
			var z := lerpf(front, back, (i + k * .5) / bays)
			var row := PackedVector3Array()
			var lean := PackedVector3Array()
			for p: Vector2 in [Vector2(-.668, 0), Vector2(-.52, .8), Vector2(0, 1), Vector2(.52, .8), Vector2(.668, 0)]:
				row.push_back(Vector3(p.x, 1.2585 - (.010 * p.y if k == 1 else 0.0), z))
				lean.push_back(Vector3(0, -1, (k - 1) * .126 * p.y))
			rows.push_back(row)
			leans.push_back(lean)
		_sheet(d, rows, leans, cloth, Vector3.RIGHT)
		if i > 0:
			_piping(d, PackedVector3Array([Vector3(-.660, 1.2585, rows[0][0].z), Vector3(.660, 1.2585, rows[0][0].z)]), Vector3.DOWN, .0034, bow)
	for x: float in [-.664, .664]:
		_piping(d, PackedVector3Array([Vector3(x, 1.2590, front - .004), Vector3(x, 1.2590, back + .004)]), Vector3.DOWN, .0085, bow, 5)
	for z: float in [front, back]:
		_piping(d, PackedVector3Array([Vector3(-.664, 1.2590, z), Vector3(.664, 1.2590, z)]), Vector3.DOWN, .0085, bow, 5)


static func _lamp(d: Drawn) -> void:
	_shell(d, Vector3(0, 1.2590, .345), Vector3.DOWN, Vector3.BACK, [CHROME, [.0, Vector2(.172, .122), .028], [.0072, Vector2(.171, .121), .0275], [.0102, Vector2(.162, .112), .023],
			LAMP, [.0080, Vector2(.1535, .1035), .019], [.0165, Vector2(.1503, .1003), .019], [.0225, Vector2(.136, .086), .018], [.0248, Vector2(.110, .060), .015]], 5)
	for i in range(-3, 4):          # the glass is ribbed, and each rib ends behind the lip of the frame
		var rib := PackedVector3Array()
		for p: Vector2 in [Vector2(-.0509, .0072), Vector2(-.0494, .0162), Vector2(-.0425, .0220), Vector2(-.0300, .0243),
				Vector2(.0300, .0243), Vector2(.0425, .0220), Vector2(.0494, .0162), Vector2(.0509, .0072)]:
			rib.push_back(Vector3(i * .0170, 1.2590 - p.y, .345 + p.x))
		_piping(d, rib, Vector3.FORWARD, .0024, LAMP.darkened(.06), 2)
	# The switch is a small round pin in the frame.
	d.turn(Vector3(.0812, 1.2515, .345), Vector3.DOWN, [CHARCOAL, Vector2(.0036, 0), Vector2(.0034, .0058), Vector2(.0024, .0072), Vector2(0, .0077)], 12)


static func _view_back(d: Drawn) -> void:
	# A foot on the frame of the windscreen, a bent arm, a ball joint and the shell round the glass.
	_shell(d, Vector3(0, 1.2620, -.488), Vector3.DOWN, Vector3.BACK, [CHARCOAL, [.0, Vector2(.051, .037), .012], [.0085, Vector2(.045, .031), .010]], 3)
	d.pipe(Drawn.bend([Vector3(0, 1.258, -.488), Vector3(0, 1.205, -.503), Vector3(0, 1.162, -.489)], .03), .0085, .0070, CHARCOAL, 8)
	d.ball(Vector3(0, 1.160, -.487), Vector3.ONE * .0135, CHROME, 8, 4)
	d.body(Vector3(0, 1.153, -.4385), Vector3.BACK, Vector3.UP, [CHARCOAL, [-.044, Vector2(.110, .026), .012], [-.038, Vector2(.188, .054), .025], [-.020, Vector2(.234, .075), .035],
			[.0008, Vector2(.240, .076), .035], CHROME, [.0027, Vector2(.2335, .0695), .0317], [.0012, Vector2(.2280, .0640), .0290], MIRROR, [.0012, Vector2(.224, .060), .0270]], 6)
	# The small lever that dims the glass at night.
	_shell(d, Vector3(0, 1.1180, -.4560), Vector3.DOWN, Vector3.BACK, [CHARCOAL, [.0, Vector2(.0150, .0075), .0037], [.0060, Vector2(.0155, .0062), .0030],
			[.0125, Vector2(.0215, .0076), .0037], [.0158, Vector2(.0200, .0066), .0032], [.0175, Vector2(.0150, .0036), .0017]], 2)


# --- between the seats ------------------------------------------------------------------------------------------------

static func _console(d: Drawn, vinyl: Color, sedan: bool) -> void:
	var half := [Vector2(.092, .371), Vector2(.0915, .484), Vector2(.0850, .5085), Vector2(.0680, .5215), Vector2(.0200, .5245)]
	var rings: Array[PackedVector3Array] = []
	# It runs into the slope of the carpet in front, and behind the gear lever it is as narrow as the gap between the seats.
	for s: Vector3 in [Vector3(-.600, 1, .97), Vector3(-.270, 1, 1), Vector3(-.207, .78, 1), Vector3(-.160, .575, 1), Vector3(-.125, .53, 1), Vector3(.250, .53, 1),
			Vector3(.261, .50, .91)]:
		var ring := PackedVector3Array()
		for side: float in [1.0, -1.0]:
			for p: Vector2 in half:
				ring.push_back(Vector3(p.x * side * s.y, .371 + (p.y - .371) * s.z, s.x))
			half.reverse()
		rings.push_back(ring)
	_loft(d, rings, CHARCOAL.lightened(.1), Vector3.BACK)
	# A framed tray in front, a padded lid behind it.
	_shell(d, Vector3(0, .5225, -.262), Vector3.UP, Vector3.FORWARD, [CHROME, [-.0160, Vector2(.096, .301), .0245], [.0050, Vector2(.096, .301), .0245],
			[.0066, Vector2(.0925, .2975), .0225], [.0062, Vector2(.0865, .2915), .0195], INK, [.0030, Vector2(.0840, .2890), .0185]], 4)
	_shell(d, Vector3(0, .5220, .084), Vector3.UP, Vector3.FORWARD, [vinyl, [-.0160, Vector2(.088, .311), .0205], [.0185, Vector2(.091, .314), .022],
			[.0262, Vector2(.084, .307), .019], [.0290, Vector2(.068, .291), .014]], 4)
	_shell(d, Vector3(0, .5340, -.0725), Vector3.FORWARD, Vector3.UP, [CHROME, [.0, Vector2(.030, .012), .004], [.0040, Vector2(.027, .009), .003]], 3)
	if sedan:
		for i in 9:           # the gears are on the steering column, so here is room for coins
			_piping(d, PackedVector3Array([Vector3(-.0345, .5255, -.382 + i * .030), Vector3(.0345, .5255, -.382 + i * .030)]), Vector3.UP, .0038, RIB, 3)
		return
	d.turn(Vector3(0, .5240, -.2215), Vector3.UP, [CHROME, Vector2(.0400, 0), Vector2(.0398, .0044), Vector2(.0372, .0062), Vector2(.0340, .0040)], 28)


# The gear lever on the wagon's floor, from the foot of its rubber boot. The boot tips with it, inside the bright ring.
static func _floor_lever(d: Drawn) -> void:
	var lean := Basis(Vector3.RIGHT, -.18)
	d.turn(Vector3.ZERO, lean.y, [RUBBER, Vector2(.0345, 0), Vector2(.0336, .0110), Vector2(.0280, .0152), Vector2(.0292, .0215), Vector2(.0232, .0283), Vector2(.0244, .0350),
			Vector2(.0179, .0418), Vector2(.0192, .0482), Vector2(.0092, .0585)], 18)
	d.frame = Transform3D(lean, Vector3(0, .58, -.23) - LEVER_FOOT)
	d.strut(Vector3(0, -.03, 0), Vector3(0, .09, 0), .0072, LEVER, 12)
	d.turn(Vector3(0, .066, 0), Vector3.UP, [CHARCOAL, Vector2(.0080, 0), Vector2(.0130, .0050), Vector2(.0165, .0240)], 12)
	d.turn(Vector3(-.040, .103, 0), Vector3.RIGHT, [CHARCOAL, Vector2(.0115, 0), Vector2(.0205, .0060), Vector2(.0247, .0260), Vector2(.0245, .0540),
			Vector2(.0195, .0735), Vector2(.0095, .0800), Vector2(0, .0803)], 16)
	d.turn(Vector3(-.039, .103, 0), Vector3.LEFT, [CHROME, Vector2(.0115, 0), Vector2(.0102, .0048), Vector2(0, .0076)], 12)
	d.frame = Transform3D.IDENTITY


# Where the floor climbs to the firewall, from sill to sill.
static func _ramp(d: Drawn) -> void:
	var ramp: Array[PackedVector3Array] = []
	for x: float in [-.775, .775]:
		var ring := PackedVector3Array()
		for p: Vector2 in [Vector2(.620, -.70), Vector2(.620, -.580), Vector2(.560, -.566), Vector2(.500, -.548), Vector2(.440, -.520), Vector2(.396, -.482), Vector2(.374, -.440), Vector2(.365, -.440), Vector2(.365, -.70)]:
			ring.push_back(Vector3(x, p.x, p.y))
		ramp.push_back(ring)
	_loft(d, ramp, CARPET, Vector3.RIGHT)


# One pedal, from the pin that it hangs on under the dashboard.
static func _pedal(d: Drawn, size: Vector2) -> void:
	d.frame = Transform3D(Basis(Vector3.RIGHT, -.28), Vector3(0, .46, -.473) - PEDAL_PIN)
	_shell(d, Vector3.ZERO, Vector3.BACK, Vector3.UP, [CHROME, [.0310, size, .014], [.0368, size, .014], RUBBER, [.0372, size - Vector2.ONE * .004, .012],
			[.0470, size - Vector2.ONE * .006, .012], [.0512, size - Vector2.ONE * .015, .008], [.0482, size - Vector2.ONE * .026, .004]], 4)
	var tall := size.y > size.x
	for i in 5:
		var along := (i - 2) * (.0155 if tall else .0145)
		var reach := (size.x if tall else size.y) * .5 - .0115
		_piping(d, PackedVector3Array([Vector3(-reach, along, .0482), Vector3(reach, along, .0482)] if tall else [Vector3(along, -reach, .0482), Vector3(along, reach, .0482)]),
				Vector3.BACK, .0042, RIB, 3)
	d.frame = Transform3D(Basis(), -PEDAL_PIN)
	d.sweep(Drawn.flow([Vector3(0, .452, -.447), Vector3(0, .478, -.492), Vector3(0, .545, -.526), PEDAL_PIN], 2),
			[LEVER, Vector2(.0100, 0), Vector2(.0120, .20)], 8, Vector2(.62, 1))


# Behind the back seats the sedan has a shelf with two loudspeakers. This is the left half's speaker.
static func _shelf(d: Drawn, vinyl: Color) -> void:
	_shell(d, Vector3(.0, .770, 1.329), Vector3.LEFT, Vector3.UP, [vinyl, [.0, Vector2(.43, .22), .034], [.778, Vector2(.43, .22), .034], [.790, Vector2(.40, .19), .020]], 4)
	var ring := func(cut: float) -> Vector2: return Vector2(.225 - cut * 2.0, .120 - cut * 2.0)
	_shell(d, Vector3(-.52, .8790, 1.342), Vector3.UP, Vector3.FORWARD, [CHARCOAL, [.0, ring.call(.0), .0598], [.0092, ring.call(.0005), .0593], [.0125, ring.call(.005), .0548],
			[.0090, ring.call(.012), .0478], RUBBER], 6)
	for i in range(-6, 7):
		var reach := sqrt(1.0 - pow(absf(i) / 7.6, 2.0)) * .046
		_piping(d, PackedVector3Array([Vector3(-.52 + i * .0140, .8885, 1.342 - reach), Vector3(-.52 + i * .0140, .8885, 1.342 + reach)]), Vector3.UP, .0030, SLATE)


static func cabin(part: MeshInstance3D, sedan: bool) -> void:
	var vinyl := Color("#76485D") if sedan else Color("#A45F50")
	var mat := Color("#6B4256") if sedan else Color("#8A5344")
	var cloth := Color("#D2B9BC") if sedan else Color("#D9BD98")
	var stuffs := {vinyl: "vinyl", mat: "carpet", cloth: "linen"}
	var left := _drawing(stuffs)
	_left(left, vinyl, mat, sedan)
	if sedan:
		_shelf(left, vinyl)
	var d := _drawing(stuffs)
	left.stamp(d)
	_mirror(left)
	left.stamp(d)
	d.edge = .012
	d.box(Vector3(0, .34, .32), Vector3(1.70, .065, 2.92), CARPET)
	# Behind the back seats the wall is covered, in the wagon with a soft roll along its top.
	d.box(Vector3(0, .57, 1.108) if sedan else Vector3(0, .605, 1.262), Vector3(.30, .44 if sedan else .47, .020), CARPET)
	if not sedan:
		d.body(Vector3(-.655, .846, 1.290), Vector3.RIGHT, Vector3.UP, [vinyl, [.0, Vector2(.032, .030), .010], [.008, Vector2(.048, .046), .018], [1.302, Vector2(.048, .046), .018],
				[1.310, Vector2(.032, .030), .010]], 3)
	_roof(d, 1.030 if sedan else 1.990, cloth)
	_lamp(d)
	_view_back(d)
	_console(d, vinyl, sedan)
	_ramp(d)
	_wear(d.mesh_with(null), part)
	for side: float in [-1.0, 1.0]:
		d = _drawing(stuffs)
		d.frame = Transform3D(VISOR_LIES.basis, VISOR_LIES.basis * -VISOR_ROD)
		_visor(d, vinyl)
		if side > 0:
			_mirror(d)
		_beside(part, "visor right" if side > 0 else "visor left", VISOR_LIES * VISOR_ROD * Vector3(-side, 1, 1), d)
	# The wide one stops the car, the tall one drives it.
	for pedal: Array in [["brake pedal", -.49, Vector2(.098, .070)], ["gas pedal", -.335, Vector2(.066, .104)]]:
		d = _drawing(stuffs)
		_pedal(d, pedal[2])
		_beside(part, pedal[0], PEDAL_PIN + Vector3.RIGHT * pedal[1], d)
	if not sedan:
		d = _drawing(stuffs)
		_floor_lever(d)
		_beside(part, "gear lever", LEVER_FOOT, d)


# --- doors ------------------------------------------------------------------------------------------------------------

# The lining of one door. Drawn for the left side: x runs to the front of the car, y up, z from the steel to the people.
static func liner(part: MeshInstance3D, side: float, rear: bool, sedan: bool) -> void:
	var vinyl := Color("#76485D") if sedan else Color("#A45F50")
	var d := _drawing({vinyl: "vinyl"})
	d.frame = Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3(-.825, 0, .66 if rear else -.30))
	var a := -.41
	var b := .43 if rear else .45
	var run := b - a
	_shell(d, Vector3((a + b) * .5, .620, 0), Vector3.BACK, Vector3.UP, [LINER, [.0, Vector2(run, .430), .040], [.0088, Vector2(run, .430), .040],
			[.0125, Vector2(run - .012, .418), .034]], 4)
	# A soft roll for the elbow under the window, with the pin that locks the door.
	var line := PackedVector3Array()
	var poses: Array[Basis] = []
	var out := Vector3(0, .707, .707)
	for i in 8:
		var bend := PI / 6.0 * mini(i, 7 - i)
		line.push_back(Vector3((a + .013 * (1.0 - cos(bend))) if i < 4 else (b - .013 * (1.0 - cos(bend))), .847, .006))
		poses.push_back(Basis(out * sin(bend), Vector3.RIGHT.cross(out) * sin(bend), Vector3.RIGHT))
	_cord(d, line, poses, .013, vinyl, 5)
	d.turn(Vector3(a + .075, .856, .008), Vector3.UP, [CHROME, Vector2(.0070, 0), Vector2(.0060, .005), KNOB, Vector2(.0034, .0055), Vector2(.0036, .0140),
			Vector2(.0065, .0190), Vector2(.0060, .0285), Vector2(0, .0315)], 10)
	# Pleats like those of the seats, in a frame of piping. They stay inside its round corners.
	line = PackedVector3Array()
	for x: float in [a + .028, a + .035, a + .053, b - .053, b - .035, b - .028]:
		line.push_back(Vector3(x, .764, .0135))
	_pleats(d, line, Vector3.UP, .049, 3, .008, vinyl, 3)
	var seam := PackedVector3Array()
	for p in Drawn.plate(Vector2(run - .042, .104), .024, 5):
		seam.push_back(Vector3(p.x + (a + b) * .5, p.y + .764, .0135))
	_loop(d, seam, Vector3.BACK, .0042, PIPING, PI * .5)
	# In front a hand goes all the way round with the crank: between the dash and the rest, over the pocket.
	_arm(d, 0.0 if rear else -.235, .206 if rear else .150)
	_handle(d, .156 if rear else .198)
	_pocket(d, -.04 if rear else -.235, .195 if rear else .150)
	if rear:
		d.frame = d.frame.translated_local(Vector3(.277, .560, 0))
		_crank(d)
	else:
		d.frame = Transform3D.IDENTITY
		_wing(d)
	if side > 0:
		_mirror(d)
	_wear(d.mesh_with(null), part)
	if not rear:
		d = _drawing({})
		d.frame.basis = Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
		_crank(d)
		if side > 0:
			_mirror(d)
		_beside(part, "window crank", CRANK * Vector3(-side, 1, 1), d)


# The middle of a front window's crank, on the left lining.
const CRANK := Vector3(-.825, .585, -.370)


# A padded rest, with a cup in it to pull the door shut. `middle`: along the door.
static func _arm(d: Drawn, middle: float, reach: float) -> void:
	var rings: Array[PackedVector3Array] = []
	for i in 12:
		var bend := lerpf(.14, PI * .5, mini(i, 11 - i) / 5.0)          # its ends are round
		var s := Vector2(.046 * (1.0 - cos(bend)), sin(bend))
		var ring := PackedVector3Array()
		for p: Vector2 in [Vector2(.6890, .010), Vector2(.6920, .032), Vector2(.6880, .052), Vector2(.6740, .0635), Vector2(.6570, .0630), Vector2(.6430, .0510),
				Vector2(.6340, .0300), Vector2(.6300, .010)]:
			ring.push_back(Vector3(middle + (s.x - reach) * (1 if i < 6 else -1), .661 + (p.x - .661) * lerpf(1, s.y, .75), .010 + (p.y - .010) * s.y))
		rings.push_back(ring)
	_loft(d, rings, ARM, Vector3.RIGHT)
	var seam := _edge(rings)          # it runs round both ends into the door
	seam.insert(0, Vector3(seam[0].x, seam[0].y, .006))
	seam.push_back(Vector3(seam[-1].x, seam[-1].y, .006))
	_piping(d, seam, Vector3.LEFT, .0036, HEM)
	_shell(d, Vector3(middle + minf(reach * .35, reach - .12), .6890, .034), Vector3.UP, Vector3.FORWARD, [HEM, [.0, Vector2(.147, .035), .0165], [.0064, Vector2(.1435, .0315), .0150],
			[.0062, Vector2(.134, .022), .0105], INK, [.0030, Vector2(.132, .020), .0095]], 4)


# The lever that opens the door lies in a dish, which stands on the pleats.
static func _handle(d: Drawn, x: float) -> void:
	_shell(d, Vector3(x, .755, .0200), Vector3.BACK, Vector3.UP, [CHROME, [.0, Vector2(.156, .052), .0255], [.0070, Vector2(.1555, .0515), .0255], [.0098, Vector2(.148, .044), .0217],
			[.0080, Vector2(.139, .035), .0172], INK, [.0020, Vector2(.135, .031), .0150]], 5)
	# One smooth piece from the round end on the pivot to the tip. Each section: how far along, how far out, half its
	# height and half its thickness.
	var rings: Array[PackedVector3Array] = []
	for s: Array in [[-.0640, .0340, .0032, .0014], [-.0610, .0345, .0074, .0030], [-.0530, .0355, .0101, .0043], [-.035, .0368, .0108, .0049],
			[.005, .0372, .0096, .0052], [.040, .0337, .0094, .0057], [.053, .0318, .0098, .0060], [.0600, .0310, .0074, .0052], [.0630, .0308, .0032, .0026]]:
		rings.push_back(Drawn._ring(Vector3(x + s[0], .755, s[1]), Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT), Vector2(s[2], s[3]), 8))
	_loft(d, rings, CHROME, Vector3.RIGHT)
	d.turn(Vector3(x + .051, .755, .0210), Vector3.BACK, [CHROME, Vector2(.0070, 0), Vector2(.0070, .011)], 10)
	d.turn(Vector3(x + .051, .755, .0370), Vector3.BACK, [CHROME, Vector2(.0056, 0), Vector2(.0046, .0024), Vector2(0, .0031)], 12)


# A window's crank, about its middle: a stepped boss, a bent arm and a knob that turns in the hand.
static func _crank(d: Drawn) -> void:
	d.turn(Vector3(0, 0, .010), Vector3.BACK, [CHROME, Vector2(.0310, 0), Vector2(.0300, .0054), Vector2(.0195, .0080)], 24)
	d.turn(Vector3(0, 0, .010), Vector3.BACK, [CHROME, Vector2(.0205, .0070), Vector2(.0194, .0140), Vector2(.0125, .0168), Vector2(.0121, .0298), Vector2(.0098, .0322), Vector2(0, .0326)], 14)
	var path := PackedVector3Array([Vector3(.007, 0, .032), Vector3(-.015, 0, .036), Vector3(-.052, 0, .0415), Vector3(-.097, 0, .0420)])
	var run := Drawn.length(path)
	d.sweep(path, [CHROME, Vector2(.0060, 0), Vector2(.0100, .010), Vector2(.0095, run - .012), Vector2(.0062, run - .0025), Vector2(0, run)], 8,
			Vector2(1, .45), Vector3.UP)
	d.turn(Vector3(-.097, 0, .0430), Vector3.BACK, [KNOB, Vector2(.0080, 0), Vector2(.0178, .0062), Vector2(.0195, .0145), Vector2(.0174, .0236), Vector2(.0088, .0305),
			CHROME, Vector2(0, .0322)], 14)


# A pocket for papers, with a stud that holds its hem. It ends above the ribs of the sill.
static func _pocket(d: Drawn, x: float, reach: float) -> void:
	_pouch(d, Vector3(x, 0, .010), [Vector3(.4800, .012, reach - .012), Vector3(.4830, .026, reach - .004), Vector3(.4940, .037, reach), Vector3(.5280, .0405, reach)],
			POCKET, HEM, .0058)
	d.turn(Vector3(x, .5130, .0505), Vector3.BACK, [CHROME, Vector2(.0090, 0), Vector2(.0078, .0036), Vector2(0, .0056)], 12)


# The mirror outside: a round-backed shell with the glass set back in a rubber lip. Its foot is a plate on the sloping
# shoulder of the door. The plate starts inside the steel, so that no gap shows under it.
static func _wing(d: Drawn) -> void:
	d.body(Vector3(-.975, .900, -.680), Vector3.BACK, Vector3.UP, [HOUSING, [-.0600, Vector2(.062, .029), .0140], [-.0555, Vector2(.101, .056), .0265], [-.0445, Vector2(.1310, .0778), .0365],
			[-.0270, Vector2(.1500, .0915), .0425], [-.0060, Vector2(.1590, .0983), .0457], [.050, Vector2(.160, .099), .046],
			KNOB, [.0598, Vector2(.1520, .0910), .0420], [.0578, Vector2(.1430, .0820), .0375], MIRROR, [.0578, Vector2(.1390, .0780), .0355]], 5)
	_shell(d, Vector3(-.921, .8255, -.680), Vector3(-.772, .635, 0), Vector3.BACK, [KNOB, [-.0120, Vector2(.070, .094), .030], [.0055, Vector2(.069, .093), .0295],
			[.0085, Vector2(.060, .083), .0255], [.0125, Vector2(.046, .059), .0200], [.0260, Vector2(.038, .046), .0170], [.0640, Vector2(.036, .044), .0160]], 3)


# --- wipers -----------------------------------------------------------------------------------------------------------

static var _wiper: ArrayMesh          # both wipers of both cars share it


# One wiper, lying along x with the glass below it: a sprung arm, a bow that spreads its push, and the rubber.
static func wiper(part: MeshInstance3D) -> void:
	if _wiper == null:
		_wiper = _draw_wiper()
	_wear(_wiper, part)


static func _draw_wiper() -> ArrayMesh:
	var rubber := Color("#342737")
	var arm := Color("#564951")
	var metal := Color("#BBB5B0")
	var d := _drawing({rubber: "rubber", arm: "painted_metal", metal: "steel"})
	d.turn(Vector3(0, -.012, 0), Vector3.UP, [arm, Vector2(.0165, 0), Vector2(.0163, .0150), Vector2(.0125, .0215), Vector2(0, .0240)], 20)
	d.sweep(PackedVector3Array([Vector3(-.004, .002, 0), Vector3(.030, .010, 0), Vector3(.070, .0185, 0), Vector3(.195, .0250, 0), Vector3(.347, .0225, 0)]),
			[arm, Vector2(.0100, 0), Vector2(.0110, .030), Vector2(.0085, .078), Vector2(.0055, .205), Vector2(.0050, .353)], 8, Vector2(1, .42), Vector3.BACK)
	for side: float in [-1.0, 1.0]:          # the two heads of the pin in its hinge
		d.turn(Vector3(.066, .0172, .0070 * side), Vector3(0, 0, side), [metal, Vector2(.0056, 0), Vector2(.0053, .0034), Vector2(.0036, .0048), Vector2(0, .0053)], 14)
	# A steel saddle goes round the arm and holds the bow.
	d.body(Vector3(.323, .0192, 0), Vector3.RIGHT, Vector3.UP, [metal, [.0, Vector2(.0125, .0108), .0035], [.0016, Vector2(.0150, .0132), .0046], [.0324, Vector2(.0150, .0132), .0046],
			[.034, Vector2(.0125, .0108), .0035]], 3)
	d.sweep(Drawn.flow([Vector3(.156, .0030, 0), Vector3(.216, .0100, 0), Vector3(.340, .0155, 0), Vector3(.464, .0100, 0), Vector3(.524, .0030, 0)], 2),
			[arm, Vector2(.0055, 0), Vector2(.0068, .184), Vector2(.0055, .370)], 6, Vector2(1, .5), Vector3.BACK)
	for x: float in [.156, .524]:
		d.pipe(PackedVector3Array([Vector3(x - .058, -.0015, 0), Vector3(x - .027, .0040, 0), Vector3(x + .027, .0040, 0), Vector3(x + .058, -.0015, 0)]), .0042, .0042, arm, 5)
	var rings: Array[PackedVector3Array] = []
	for x: float in [.090, .590]:  # CarWash.BLADES: the half-metre rubber, from heel to tip
		var ring := PackedVector3Array()
		for p: Vector2 in [Vector2(-.0005, -.0050), Vector2(-.0005, .0050), Vector2(-.0040, .0050), Vector2(-.0050, .0014), Vector2(-.0100, .0006), Vector2(-.0100, -.0006),
				Vector2(-.0050, -.0014), Vector2(-.0040, -.0050)]:
			ring.push_back(Vector3(x, p.x, p.y))
		rings.push_back(ring)
	_loft(d, rings, rubber, Vector3.RIGHT)
	return d.mesh_with(null)


# --- the dashboard, in millimetres ------------------------------------------------------------------------------------

static func _dash(made: Dictionary) -> Drawn:
	var d := Drawn.new()
	d.made = made
	d.frame = Transform3D(Basis.from_scale(Vector3.ONE * .001), Vector3.ZERO)
	return d


# The padded top. It starts under the windscreen, has two slots to clear the glass, and rolls over its front edge.
static func roll(made: Dictionary, pad: Color) -> Drawn:
	var d := _dash(made)
	var rings: Array[PackedVector3Array] = []
	var ends := [Vector2(785, .62), Vector2(782, .79), Vector2(774, .90), Vector2(761, .97), Vector2(742, 1)]
	for i in 10:
		var s: Vector2 = ends[mini(i, 9 - i)] * Vector2(-1 if i < 5 else 1, 1)
		var ring := PackedVector3Array()
		for p: Vector2 in [Vector2(864, -988), Vector2(890, -900), Vector2(911, -760), Vector2(918, -600), Vector2(917.5, -562), Vector2(915, -541), Vector2(910.5, -525.5), Vector2(904, -512.5),
				Vector2(896, -504), Vector2(888, -501), Vector2(881.8, -504), Vector2(878, -511.5), Vector2(877, -524), Vector2(858, -980)]:
			ring.push_back(Vector3(s.x, 890 + (p.x - 890) * s.y, -745 + (p.y + 745) * lerpf(1, s.y, .22)))
		rings.push_back(ring)
	_loft(d, rings, pad, Vector3.RIGHT)
	var out := Vector3(0, 140, -21).normalized()
	for x: float in [-395, 395]:
		_shell(d, Vector3(x, 891.8, -888), out, Vector3.RIGHT.cross(out), [CHARCOAL, [.0, Vector2(384, 27), 13], [4.8, Vector2(382, 25), 12],
				INK, [1.6, Vector2(373, 16), 7.8]], 3)
	return d


# The hood over the dials grows out of the padded top. Its brow comes further forward than its foot and shades the glass.
static func binnacle(made: Dictionary, pad: Color) -> Drawn:
	var d := _dash(made)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for s: Array in [[-800, 300, 800, 896, 40, .0], [-700, 372, 783, 939, 45, .1], [-600, 403, 774, 960, 48, .3], [-486, 413, 771, 970, 48, 1.0], [-467, 411, 772, 969, 47, 1.0],
			[-460, 402, 776.5, 964.5, 42.5, 1.0], [-463, 393.5, 780.7, 960.3, 38.2, 1.0], [-486, 390, 782.5, 958.5, 36.5, .0]]:
		var ring := PackedVector3Array()
		for p in Drawn.plate(Vector2(s[1], s[3] - s[2]), s[4], 7):
			var y: float = p.y + (s[2] + s[3]) * .5
			ring.push_back(Vector3(p.x - 424, y, s[0] + (y - 868) * .13 * s[5]))
		rings.push_back(ring)
		tints.push_back(pad)
	d.skin(rings, tints, Vector3.BACK)
	return d


# The padded frame round the glove box, in one piece with the walls of the box. Behind its lip it is dark, or its corners
# would shine through the gap round the shut lid.
static func glove_box(made: Dictionary, pad: Color, at: Vector3) -> Drawn:
	var d := _dash(made)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for s: Array in [[-80, 506, 154, 19], [-16, 506, 154, 19], [-7, 499, 147.5, 17.5], [-9.5, 490, 142, 15.5], [-17, 482, 136, 13], [-23, 464, 123, 8], [-74, 464, 123, 8]]:
		var ring := PackedVector3Array()
		for p in Drawn.plate(Vector2(s[1], s[2]), s[3], 4):
			ring.push_back(at + Vector3(p.x, p.y, s[0]))
		rings.push_back(ring)
		tints.push_back([pad, pad, pad, pad, pad.darkened(.5), INK, pad.darkened(.3)][tints.size()])          # the black step is a rubber seal
	d.skin(rings, tints, Vector3.RIGHT)
	return d


# A cup holder in the open lid: a bright rim that stands up round the foot of the cup, dark inside.
static func cup(made: Dictionary, pad: Color, trim: Color, at: Vector3) -> Drawn:
	var d := _dash(made)
	d.turn(at, Vector3.BACK, [trim, Vector2(47, -1), Vector2(46.2, 4.4), Vector2(44.4, 6.2), Vector2(42.4, 5.2), pad.darkened(.3), Vector2(40.6, .4), INK, Vector2(0, .4)], 28)
	return d


# The deep frame of an air vent. The slats turn inside it, and their ends are in its walls.
static func vent(made: Dictionary, pad: Color, trim: Color, at: Vector3, width: float) -> Drawn:
	var d := _dash(made)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for s: Array in [[-20, 0, 12, pad], [13, .6, 11.6, pad], [18.5, 2.4, 10.4, pad], [20.2, 5, 9, pad], [22.4, 6.2, 8.2, trim], [21.8, 8.4, 7, trim], [5.5, 9.2, 6.4, INK], [5.5, 9.2, 6.4, INK]]:
		var ring := PackedVector3Array()
		for p in Drawn.plate(Vector2(width, 60) - Vector2.ONE * s[1] * 2.0, s[2], 4):
			ring.push_back(at + Vector3(p.x, p.y, s[0]))
		rings.push_back(ring if rings.size() < 7 else _tip(ring))
		tints.push_back(pad.darkened(.46) if s[3] == pad else s[3])
	d.skin(rings, tints, Vector3.RIGHT)
	return d


# The wheel in its own plane, z to the driver: a rim with bumps for the fingers, leather where the hands lie and punched
# spokes.
static func wheel(made: Dictionary, pad: Color, trim: Color) -> Drawn:
	var d := _dash(made.merged({RIM: "plastic"}))
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for i in 101:
		var leather := ((i + 99) % 100 + 10) % 50 < 20
		if leather and i % 2 == 1:
			continue                          # it is smooth, so half the steps will do
		var a := TAU * i / 100.0
		var out := Vector3(cos(a), sin(a), 0)
		var ring := PackedVector3Array()
		for j in 10:
			var t := TAU * j / 10.0
			# One dent for each finger, inside and behind. The front stays round, for the bright ring that lies in it.
			var bump := 0.0 if leather else 2.6 * pow(maxf(0, cos(t - 4.0)), 2.0) * (.5 - .5 * cos(TAU * i / 5.0))
			ring.push_back(out * (159 + (15 - bump) * sin(t)) + Vector3.BACK * (15 - bump) * cos(t))
		rings.push_back(ring)
		tints.push_back(pad.darkened(.26) if leather else RIM)
	d.skin(rings, tints, Vector3.BACK)
	for i: int in [8, 32, 48, 72]:
		var a := TAU * i / 80.0
		var on := Vector3(-sin(a), cos(a), 0)
		d.turn(Vector3(cos(a), sin(a), 0) * 159 - on * 4, on, [trim, Vector2(14.4, 0), Vector2(17.0, 1.4), Vector2(17.0, 6.6), Vector2(14.4, 8)], 16)
	var inlay := PackedVector3Array()
	for i in 64:
		inlay.push_back(Vector3(149.0, 0, 9.9).rotated(Vector3.BACK, TAU * i / 64.0))
	_loop(d, inlay, Vector3.BACK, 3.0, trim, PI * .75)
	var plane := d.frame
	for s: Array in [[-90.0, 1.0], [90.0, 1.0], [180.0, .82]]:
		d.frame = plane * Transform3D(Basis(Vector3.BACK, deg_to_rad(s[0])), Vector3.ZERO)
		_spoke(d, pad.darkened(.36), trim, s[1])
	d.frame = plane
	# The face of the hub lies above the ends of the spokes and just under the horn.
	d.turn(Vector3.ZERO, Vector3.BACK, [INK, Vector2(39, -38), Vector2(41, -22), SLATE, Vector2(45, -19.5), Vector2(45, -12)], 20)
	d.turn(Vector3.ZERO, Vector3.BACK, [INK, Vector2(45, -12), Vector2(53.8, 3), trim, Vector2(53.4, 6.4), Vector2(50.8, 10), Vector2(48.2, 8.8), INK, Vector2(47.8, 6.4), Vector2(0, 6.4)], 36)
	return d


# What stands still behind the wheel, drawn in the wheel's own plane.
static func column(made: Dictionary) -> Drawn:
	var d := _dash(made)
	_shell(d, Vector3(0, -7, -172), Vector3.BACK, Vector3.UP, [INK, [.0, Vector2(62, 46), 21], [64, Vector2(66, 50), 23], [118, Vector2(82, 69), 32.5], [134, Vector2(78, 66), 31]], 3)
	return d


# A stalk that comes out of the column at `at`, to the left or to the right.
static func stalk(made: Dictionary, side: float, at: Vector3) -> Drawn:
	var d := _dash(made)
	var way := Vector3(side, 0, 0)
	d.turn(at, way, [SLATE, Vector2(14, 0), Vector2(12.4, 9), Vector2(9.4, 16.4), Vector2(6.6, 19), Vector2(4.2, 19.4)], 14)
	d.turn(at + Vector3(10 * side, .5, 0), Vector3(114 * side, 3.5, 6), [STEEL, Vector2(4.8, 0), Vector2(4.4, 118)], 12)
	d.turn(at + Vector3(124 * side, 4, 6), way, [INK, Vector2(5, 0), Vector2(10.2, 5), Vector2(12, 30), SLATE, Vector2(10.4, 31),
			Vector2(10.4, 34), INK, Vector2(11.9, 35), Vector2(11, 48), Vector2(6.4, 55.6), Vector2(0, 57.8)], 12)
	return d


# One spoke, running up from the hub: a padded back and a bright plate with three round holes punched through it.
static func _spoke(d: Drawn, back: Color, trim: Color, wide: float) -> void:
	# At its far end the pad grows wider and climbs, so that it runs out into the rim. Each layer: how far its edge has
	# moved in, and its height.
	var pads: Array[PackedVector3Array] = []
	var backs := PackedColorArray()
	for s: Vector2 in [Vector2(.30, -12), Vector2(0, -2.5), Vector2(.08, 3), Vector2(.26, 5), Vector2(1, 5)]:          # nobody sees its back
		var ring := PackedVector3Array()
		var side := [Vector2(25, 24), Vector2(22.8, 44), Vector2(18.2, 70), Vector2(16.6, 96), Vector2(17.6, 120), Vector2(21, 136), Vector2(26.5, 145), Vector2(32, 149.5)]
		for way: float in [1.0, -1.0]:
			for p: Vector2 in side:
				var climb := 4.6 * pow(maxf(0, p.y - 124) / 25.0, 2.0) * clampf((s.y + 2) / 5.0, 0, 1)
				ring.push_back(Vector3(p.x * wide * way * (1.0 - s.x), maxf(p.y, lerpf(p.y, 52, s.x)), s.y + climb))
			side.reverse()
		pads.push_back(ring)
		backs.push_back(back)
	d.skin(pads, backs, Vector3.UP)
	var w := 10.2 * wide
	var middle := Vector3(0, 96, 0)
	var rim: Array[PackedVector3Array] = []
	for s: Vector2 in [Vector2(1.5, 4.6), Vector2(0, 8.2)]:
		var ring := PackedVector3Array()
		for p in Drawn.plate(Vector2(w + s.x, 46 + s.x) * 2.0, 5 + s.x, 2):
			ring.push_back(middle + Vector3(p.x, p.y, s.y))
		rim.push_back(ring)
	d.skin(rim, PackedColorArray([trim, trim]), Vector3.UP)
	var top := rim[-1]
	var cell := 10.5
	for i in 3:
		var hub := Vector3(0, 74 + 21 * i, 8.2)
		var border := PackedVector3Array()
		var hole := PackedVector3Array()
		for k in 12:
			var along := (k % 3) / 3.0 * 2.0 - 1.0
			var corner: Vector2 = [Vector2(1, along), Vector2(-along, 1), Vector2(-1, -along), Vector2(along, -1)][k / 3]
			border.push_back(hub + Vector3(corner.x * w, corner.y * cell, 0))
			var a := PI * (k / 6.0 - .25)
			hole.push_back(Vector3(cos(a), sin(a), 0))
		var r := 6.0 * lerpf(1, wide, .7)
		var steps: Array[PackedVector3Array] = [border]
		for s: Vector2 in [Vector2(r + .8, 0), Vector2(r, -2.9), Vector2(0, -2.9)]:
			var ring := PackedVector3Array()
			for p in hole:
				ring.push_back(hub + p * s.x + Vector3.BACK * s.y)
			steps.push_back(ring)
		d.skin(steps, PackedColorArray([trim, trim, trim, INK]), Vector3.UP)
	# What is left of the plate at its two ends.
	for end in 2:
		var y := 74 - cell if end == 0 else 116 + cell
		var ring := [Vector3(w, y, 8.2), Vector3(-w, y, 8.2)] if end == 0 else [Vector3(-w, y, 8.2), Vector3(w, y, 8.2)]
		for k in 6:
			ring.push_back(top[(k + (9 if end == 0 else 3)) % 12])
		for k in range(1, ring.size() - 1):
			d.face(ring[0], ring[k], ring[k + 1], trim)


# The button of the horn: a soft dome in a bright ring, with the badge in its middle.
static func horn(made: Dictionary, pad: Color, trim: Color, enamel: Color) -> Drawn:
	var d := _dash(made)
	d.turn(Vector3.ZERO, Vector3.BACK, [INK, Vector2(45.5, -15), Vector2(47, 1), trim, Vector2(46.7, 4.8), Vector2(44.4, 7.8), Vector2(41.8, 6.6),
			pad.darkened(.35), Vector2(39.6, 8.6), Vector2(34, 11.3), Vector2(28, 12.1), Vector2(25.2, 11.4), trim, Vector2(24.6, 13.4), Vector2(22.6, 13.9),
			Vector2(21.4, 12.6), enamel, Vector2(0, 12.8)], 32)
	# A star of four points, each with a ridge.
	var peak := Vector3(0, 0, 14.4)
	for i in 4:
		var tip := Vector3(18.4, 0, 12.9).rotated(Vector3.BACK, i * PI * .5)
		var low := Vector3(4.6, -4.6, 12.9).rotated(Vector3.BACK, i * PI * .5)
		var high := Vector3(4.6, 4.6, 12.9).rotated(Vector3.BACK, i * PI * .5)
		d.face(peak, low, tip, Color("#F7EEE0"))
		d.face(peak, tip, high, trim)
	return d


# The frame of a round instrument: a bright roll and a step down to the printed face.
static func bezel(made: Dictionary, trim: Color, at: Vector3, r: float) -> Drawn:
	var d := _dash(made)
	d.turn(at, Vector3.BACK, [trim, Vector2(r + 2.2, -5), Vector2(r + 1.7, 2), Vector2(r - .9, 4.8), Vector2(r - 4.2, 3.4), SLATE, Vector2(r - 7, 2)], 40 if r > 60 else 32)
	return d


# A knob for two fingers: ribs with sharp ridges that stand on a round foot, a bright ring, and a flat face at 11.8 that is
# set back inside it.
static func knob(made: Dictionary, trim: Color, r: float) -> Drawn:
	var d := _dash(made)
	var rings: Array[PackedVector3Array] = []
	for s: Vector3 in [Vector3(r + .2, -13, 2.4), Vector3(r + .2, 8, 2.4), Vector3(r - 1.8, 10.8, .2)]:
		var ring := PackedVector3Array()
		for i in 72:          # each point twice, so that the ridges stay sharp
			ring.push_back(Vector3(s.x - (s.z if i % 4 < 2 else 0.0), 0, s.y).rotated(Vector3.BACK, TAU * (i / 2) / 36.0))
		rings.push_back(ring)
	d.skin(rings, PackedColorArray([SLATE, SLATE, SLATE]), Vector3.BACK)
	d.turn(Vector3.ZERO, Vector3.BACK, [SLATE, Vector2(r + 1.5, -16), Vector2(r + 1.2, -12.8), Vector2(r - 2.4, -11.6)], 22)
	d.turn(Vector3.ZERO, Vector3.BACK, [trim, Vector2(r - 1.6, 10.4), Vector2(r - 2.1, 12.9), Vector2(r - 3.6, 13.0), Vector2(r - 4.2, 11.8), INK, Vector2(0, 11.8)], 24)
	return d


# --- under the hood ---------------------------------------------------------------------------------------------------

static var _bottle: ArrayMesh


# The washer's bottle is a model. Its hose had one sharp bend and two bare boxes beside it. Here it gets a smooth hose
# instead, held by a clip with a screw.
static func tank(model: Mesh) -> Mesh:
	if _bottle:
		return _bottle
	var d := _drawing({})
	var path := Drawn.bend([Vector3(-.089, .137, .055), Vector3(-.089, .1965, .055), Vector3(-.071, .1945, .130), Vector3(-.071, .1765, .325),
			Vector3(-.085, .1455, .380), Vector3(-.145, .135, .382)], [.026, .10, .06, .024], .22)
	d.pipe(path, .0052, .0052, RUBBER, 12)
	var on := Vector3(.018, -.002, .075).normalized()
	var held := Vector3(-.0785, .1953, .0988)
	d.turn(held - on * .006, on, [STEEL, Vector2(.0052, 0), Vector2(.0068, .0008), Vector2(.0068, .0112), Vector2(.0052, .0120)], 16)
	_shell(d, held + Vector3(.0125, -.0080, .003), Vector3.UP, Vector3.FORWARD, [STEEL, [.0, Vector2(.026, .012), .0055], [.0034, Vector2(.0252, .0112), .0052]], 4)
	d.turn(held + Vector3(.0185, -.0046, .003), Vector3.UP, [STEEL, Vector2(.0046, 0), Vector2(.0044, .0016), Vector2(.0028, .0026), Vector2(0, .0028)], 14)
	_shell(d, held + Vector3(.0185, -.0021, .003), Vector3.UP, Vector3.FORWARD, [INK, [.0004, Vector2(.0060, .0011), .0004]], 1)

	# The model without the old hose and boxes. They are the only dark or steel things there, and the milky tank is not blue.
	var old := model.surface_get_arrays(0)
	var points: PackedVector3Array = old[Mesh.ARRAY_VERTEX]
	var colours: PackedColorArray = old[Mesh.ARRAY_COLOR]
	var indices := PackedInt32Array()
	var all: PackedInt32Array = old[Mesh.ARRAY_INDEX]
	for i in range(0, all.size(), 3):
		var middle := (points[all[i]] + points[all[i + 1]] + points[all[i + 2]]) / 3.0
		var paint := colours[all[i]]
		if paint.b > paint.r and middle.x < -.0395 and (middle.y > .1395 and middle.z > .045 or middle.z > .2):
			continue
		indices.append_array(all.slice(i, i + 3))
	for i in d._indices:
		indices.push_back(points.size() + i)
	var normals: PackedVector3Array = old[Mesh.ARRAY_NORMAL]
	var finish: PackedVector2Array = old[Mesh.ARRAY_TEX_UV]          # the furniture shader reads (roughness, light) there
	for i in d._points.size():
		colours.push_back(d._colors[i].srgb_to_linear())
		finish.push_back(Vector2(.55, 0))
	points.append_array(d._points)
	normals.append_array(d._normals)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV] = finish
	arrays[Mesh.ARRAY_INDEX] = indices
	var kept := Stuff.kept(model, 0)
	if kept:
		var own: PackedFloat32Array = old[Mesh.ARRAY_CUSTOM0]
		d._own.resize(d._points.size() * 4)
		own.append_array(d._own)
		arrays[Mesh.ARRAY_CUSTOM0] = own
	_bottle = ArrayMesh.new()
	_bottle.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, kept)
	return _bottle
