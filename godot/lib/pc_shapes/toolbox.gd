# What scripts build of the tools, the toys of the yard and the winter things, drawn for the PC: the knitted mittens, the
# tape measure, the vials of the level, the slingshot, the chuck of the drill, the umbrella, the fittings of the hose,
# leaves and snow. All measures are millimetres unless a comment says metres.
const Drawn := preload("res://lib/pc_shapes/drawn.gd")
const WEST := Basis(Vector3.UP, -PI * .5)  # turns a drawing: its front looks to -x
static var _shaders := {}


# --- What the drawings share -----------------------------------------------------------------------------------------------

# An empty drawing in millimetres: x to the right, y up, z out of it.
static func _start(made: Dictionary, turned := Basis.IDENTITY, at := Vector3.ZERO) -> Drawn:
	var d := Drawn.new()
	d.frame = Transform3D(turned * .001, at * .001)
	d.made = made
	return d


# The part wears this drawing from now on. The lamps of a room darken its paints, so every room has its own copy.
static func _wear(part: MeshInstance3D, mesh: ArrayMesh) -> void:
	part.mesh = mesh
	part.material_override = null
	var room: Node = part
	while room.get_parent() and not room.get_parent() is House:
		room = room.get_parent()
	var house := room.get_parent() as House
	if room.has_meta("room"):              # a behaviour stands beside its room
		room = room.get_meta("room")
	if not room.has_meta("drawn_paint"):
		var paint := Drawn.paint().duplicate() as StandardMaterial3D
		if paint.has_meta("stuff"):
			paint.remove_meta("stuff")
		room.set_meta("drawn_paint", paint)
	part.set_surface_override_material(0, room.get_meta("drawn_paint"))
	Stuff.show(part, 0)
	for child in part.get_children():      # with ink on, the new shape gives the outline
		if house and child is MeshInstance3D and child.material_override in [house.ink_material, house.line_material]:
			child.mesh = mesh if child.material_override == house.ink_material else ArrayMesh.new()


# A paint with a shader of its own. The lamps of a room change its "tint".
static func _own_paint(code: String) -> ShaderMaterial:
	if not _shaders.has(code):
		_shaders[code] = Shader.new()
		_shaders[code].code = code
	var paint := ShaderMaterial.new()
	paint.shader = _shaders[code]
	paint.set_shader_parameter("tint", Color.WHITE)
	return paint


# A body through rings of points, shut at both ends.
static func _solid(d: Drawn, rings: Array[PackedVector3Array], tint: Color, grain: Vector3) -> void:
	for end in 2:
		var ring := rings[-end]
		var middle := Vector3.ZERO
		for p in ring:
			middle += p / ring.size()
		var point := PackedVector3Array()
		point.resize(ring.size())
		point.fill(middle)
		rings.insert(rings.size() if end else 0, point)
	var tints := PackedColorArray()
	tints.resize(rings.size())
	tints.fill(tint)
	d.skin(rings, tints, grain)


# A place so far along a path. x runs across the path, y out of it and z along it.
static func _on(path: PackedVector3Array, far: float, across: Vector3) -> Transform3D:
	var k := 0
	var gone := 0.0
	while k < path.size() - 2 and gone + path[k].distance_to(path[k + 1]) < far:
		gone += path[k].distance_to(path[k + 1])
		k += 1
	var t := (far - gone) / path[k].distance_to(path[k + 1])
	var way := (path[k + 1] - path[k]).normalized()
	var a := (way + (path[k] - path[k - 1]).normalized()).normalized() if k > 0 else way
	var b := (way + (path[k + 2] - path[k + 1]).normalized()).normalized() if k + 2 < path.size() else way
	var on := a.lerp(b, clampf(t, 0, 1)).normalized()
	return Transform3D(Basis(across, on.cross(across).normalized(), on), path[k].lerp(path[k + 1], t))


# A strap along a path, with soft edges. Each stop: [how far along, its width, its underside, its upper side].
static func _strip(d: Drawn, path: PackedVector3Array, across: Vector3, stops: Array, tint: Color, r: float, steps := 1) -> void:
	var places := PackedFloat32Array()
	for stop: Array in stops:
		places.append(stop[0])
	var gone := 0.0
	for k in range(1, path.size() - 1):
		gone += path[k].distance_to(path[k - 1])
		if gone > places[0] and gone < stops[-1][0]:
			places.append(gone)
	places.sort()
	var rings: Array[PackedVector3Array] = []
	var last := -INF
	for far in places:
		if far - last < .1:
			continue
		last = far
		var i := 0
		while i < stops.size() - 2 and stops[i + 1][0] < far:
			i += 1
		var t: float = (far - stops[i][0]) / (stops[i + 1][0] - stops[i][0])
		var wide := lerpf(stops[i][1], stops[i + 1][1], t)
		var low := lerpf(stops[i][2], stops[i + 1][2], t)
		var high := lerpf(stops[i][3], stops[i + 1][3], t)
		var pose := _on(path, far, across)
		var ring := PackedVector3Array()
		for p in Drawn.plate(Vector2(wide, high - low), minf(r, (high - low) * .49), steps):
			ring.append(pose * Vector3(p.x, p.y + (low + high) * .5, 0))
		rings.append(ring)
	_solid(d, rings, tint, path[-1] - path[0])


# A turned grip with flutes. z of the pose is its axis. Each stop: [how far along, radius, how deep the flutes are].
static func _fluted(d: Drawn, pose: Transform3D, stops: Array, flutes: int, tint: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for stop: Array in stops:
		var ring := PackedVector3Array()
		for i in flutes * 4:
			var r: float = stop[1] - stop[2] * [0.0, .3, 1.0, .3][i % 4]
			var a := TAU * i / (flutes * 4)
			ring.append(pose * Vector3(cos(a) * r, sin(a) * r, stop[0]))
		rings.append(ring)
		tints.append(tint)
	d.skin(rings, tints, pose.basis.z)


# Cloth or a leaf: rows of points, smooth all over. Seen from outside the points run to the right and the rows upwards.
# tints[j + 1] is the colour between row j and the next one.
static func _sheet(d: Drawn, rows: Array[PackedVector3Array], tints: PackedColorArray, grain: Vector3) -> void:
	var n := rows[0].size()
	var first := d._points.size()
	var below := 0
	for j in rows.size() - 1:
		if j == 0 or tints[j] != tints[j + 1]:
			below = _row(d, rows, j, tints[j + 1])
		var above := _row(d, rows, j + 1, tints[j + 1])
		for i in n - 1:
			d._triangle(below + i, below + i + 1, above + i + 1)
			d._triangle(below + i, above + i + 1, above + i)
		below = above
	if d.made:
		d._piece(first, grain)


static func _row(d: Drawn, rows: Array[PackedVector3Array], j: int, tint: Color) -> int:
	var first := d._points.size()
	var n := rows[j].size()
	for i in n:
		var right := rows[j][mini(i + 1, n - 1)] - rows[j][maxi(i - 1, 0)]
		var up := rows[mini(j + 1, rows.size() - 1)][i] - rows[maxi(j - 1, 0)][i]
		d._points.append(d.frame * rows[j][i])
		d._normals.append((d.frame.basis * right.cross(up)).normalized())
		d._colors.append(tint)
	return first


# The height at x of a line through these corners.
static func _read(line: Array, x: float) -> float:
	var i := 1
	while i < line.size() - 1 and line[i].x < x:
		i += 1
	return remap(clampf(x, line[i - 1].x, line[i].x), line[i - 1].x, line[i].x, line[i - 1].y, line[i].y)


# --- The mitten ------------------------------------------------------------------------------------------------------------
# It is worn on the hand that one sees all day in winter, so it is really knitted: every stitch is a V, and the star is made
# of stitches. x comes out of the back of the hand, y is the side of the thumb, z runs up the arm.

const RED := Color("#DB3046")
const RIB := Color("#982640")
const CREAM := Color("#FFF1C7")
const STITCH := Vector2i(24, 20)           # pixels of one stitch
const PATTERN := Vector2i(48, 68)          # stitches round the hand, and rows from the cuff to the tip. The last eleven rows are white
const GAUGE := Vector2(5.2, 4.0)           # size of a stitch
const STAR := [                            # one quarter, from the middle
	".........",
	"..####...",
	".#.####..",
	".##.####.",
	".###.####",
	".####....",
	"..###....",
	"...##....",
	"....#....",
]
# Along the middle of the hand: place, half of its depth and width, how far it leans with the fingers, the bone that pulls.
# The fingers share one pocket. It follows the index, or the others pull it into a spike when the index points.
const HAND := [
	[Vector3(10, 0, 62), Vector2(31, 42), 0.0, "Wrist"],
	[Vector3(10, 0, 51), Vector2(29, 42), 0.0, "Wrist"],
	[Vector3(12, 0, 17), Vector2(27, 48), 0.0, "Wrist"],
	[Vector3(15, 0, -26), Vector2(24, 51), 0.0, "Wrist"],
	[Vector3(15, 0, -49), Vector2(22, 52), .15, "Index_Proximal"],
	[Vector3(8, 0, -74), Vector2(20, 52), .54, "Index_Intermediate"],
	[Vector3(-8, 0, -94), Vector2(19, 48), .95, "Index_Distal"],
	[Vector3(-27, 0, -104), Vector2(19, 46), 1.27, "Index_Distal"],
	[Vector3(-46, 0, -110), Vector2(19, 43), 1.36, "Index_Distal"],
]
const THUMB := [
	[Vector3(-4, 47, 14), Vector2(22, 19.6), 0.0, "Thumb_Proximal"],
	[Vector3(-18, 65, -19), Vector2(21, 18), 0.0, "Thumb_Distal"],
	[Vector3(-29, 76, -44), Vector2(18, 15.4), 0.0, "Thumb_Distal"],
	[Vector3(-36, 82, -58), Vector2(18, 15.4), 0.0, "Thumb_Distal"],
]


# Cloth over the bones of a hand. A place is kept once, so the light runs on over the seams of the pattern.
class Shell:
	var at := PackedVector3Array()
	var pull: Array[Dictionary] = []       # of each place: bone -> weight
	var up := PackedVector3Array()         # and its normal, added up from the faces round it
	var place := PackedInt32Array()        # of each corner: its place, its stitch, its yarn
	var stitch := PackedVector2Array()
	var yarn := PackedColorArray()
	var faces := PackedInt32Array()

	func add(p: Vector3, bones: Dictionary) -> int:
		at.append(p)
		up.append(Vector3.ZERO)
		pull.append(bones)
		return at.size() - 1

	func corner(n: int, where: Vector2, tint: Color) -> int:
		place.append(n)
		stitch.append(where / Vector2(PATTERN))
		yarn.append(tint)
		return place.size() - 1

	# a and b follow each other in a row, d and c lie above them in the next one.
	func patch(a: int, b: int, c: int, d: int) -> void:
		for three: Array in [[a, b, c], [a, c, d]]:
			var p := at[place[three[0]]]
			var lean := (at[place[three[2]]] - p).cross(at[place[three[1]]] - p)
			if lean.length_squared() < 1e-6:
				continue
			for n: int in three:
				up[place[n]] += lean
				faces.append(n)

	# The left hand is the right one in a mirror.
	func sew(side: float, paint: Material) -> ArrayMesh:
		var cloth := SurfaceTool.new()
		cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
		cloth.set_material(paint)
		var mirror := Vector3(side, 1, 1)
		for n in place.size():
			var p := place[n]
			var bones := PackedInt32Array(pull[p].keys())
			var weights := PackedFloat32Array(pull[p].values())
			bones.resize(4)
			weights.resize(4)
			cloth.set_bones(bones)
			cloth.set_weights(weights)
			cloth.set_normal((up[p] * mirror).normalized())
			cloth.set_uv(stitch[n])
			cloth.set_color(yarn[n])
			cloth.add_vertex(at[p] * mirror * .001)
		for i in range(0, faces.size(), 3):
			cloth.add_index(faces[i])
			cloth.add_index(faces[i + (1 if side > 0 else 2)])
			cloth.add_index(faces[i + (2 if side > 0 else 1)])
		cloth.generate_tangents()
		return cloth.commit()


# The yarn: a picture of all stitches with their colours, and one of their relief.
static func wool(ink: Material) -> StandardMaterial3D:
	var w := STITCH.x
	var h := STITCH.y
	var high := PackedFloat32Array()       # a stitch: two legs that lean against each other,
	var tone := PackedFloat32Array()       # dark where they meet the next ones,
	var from := PackedInt32Array()         # and reaching into the rows before and after
	for y in h:
		for x in w:
			var top := 0.0
			var ply := 0.0
			var row := 0
			for step in [-1, 0, 1]:
				for leg: float in [-1.0, 1.0]:
					var way := Vector2(leg * .62, 1.0).normalized()
					var off := Vector2(((x + .5) / w - .5 - leg * .25) * 1.3, (y + .5) / h - .5 - step)
					var along := off.dot(way)
					var over := way.cross(off)
					var d := pow(along / .86, 2.0) + pow(over / .24, 2.0)
					if d < 1.0 and sqrt(1.0 - d) > top:
						top = sqrt(1.0 - d)
						row = step
						ply = sin((along - over * 1.6 * leg) * TAU * 3.0)
			high.append(top)
			tone.append((.54 + .46 * pow(minf(top * 1.25, 1.0), .8)) * (1.0 + .05 * ply))
			from.append(row)
	var tiles: Array[Image] = []           # bit 0: the stitch before is cream, 1: this one, 2: the next one. Number 8 is white
	for kind in 9:
		var tile := Image.create(w, h, false, Image.FORMAT_RGB8)
		for y in h:
			for x in w:
				var n := y * w + x
				var tint := Color.WHITE if kind == 8 else CREAM if kind >> (from[n] + 1) & 1 else RED
				tile.set_pixel(x, y, (tint.srgb_to_linear() * tone[n]).linear_to_srgb())
		tiles.append(tile)
	var bump := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			var across := high[y * w + (x + 1) % w] - high[y * w + (x + w - 1) % w]
			var down := high[(y + 1) % h * w + x] - high[(y + h - 1) % h * w + x]
			var n := Vector3(-across * 1.7, down * 1.7, 1.0).normalized()
			bump.set_pixel(x, y, Color(n.x * .5 + .5, n.y * .5 + .5, n.z * .5 + .5))
	var knit := Image.create(w * PATTERN.x, h * PATTERN.y, false, Image.FORMAT_RGB8)
	var relief := Image.create(w * PATTERN.x, h * PATTERN.y, false, Image.FORMAT_RGB8)
	var whole := Rect2i(Vector2i.ZERO, STITCH)
	for row in PATTERN.y:
		for col in PATTERN.x:
			var kind := 8
			if row < 57:
				kind = int(_pale(col, row - 1)) + int(_pale(col, row)) * 2 + int(_pale(col, row + 1)) * 4
			knit.blit_rect(tiles[kind], whole, Vector2i(col, row) * STITCH)
			relief.blit_rect(bump, whole, Vector2i(col, row) * STITCH)
	knit.generate_mipmaps()
	relief.generate_mipmaps(true)
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = ImageTexture.create_from_image(knit)
	paint.normal_enabled = true
	paint.normal_texture = ImageTexture.create_from_image(relief)
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 1.0
	paint.metallic_specular = .15
	paint.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	paint.rim_enabled = true               # the nap of the wool along its edge
	paint.rim = .25
	paint.rim_tint = .8
	paint.next_pass = ink
	return paint


# Which stitches are cream: a star on the back of the hand between two rows of small crosses.
static func _pale(col: int, row: int) -> bool:
	var x := absi(col - 24)
	var y := absi(row - 15)
	if maxi(x, y) <= 8:
		return STAR[y][x] == "#"
	if col > 36 and col < 44 and row < 15:   # the thumb grows here
		return false
	return absi(posmod(col + 4, 8) - 4) + mini(absi(row - 5), absi(row - 25)) <= 1


static func mitten(hand: Skeleton3D, side: float, paint: Material) -> ArrayMesh:
	var cloth := Shell.new()
	var n := PATTERN.x
	var marks := _marks(HAND)
	var round_from := marks[6] - 8.0       # from here on the pocket closes in a round tip
	var stops := PackedFloat32Array([0, 6, 11])
	for k in 13:
		stops.append(16.0 + k * 5.0)
	for k in range(1, 13):
		stops.append(lerpf(76.0, round_from, k / 12.0))
	for k in range(1, 8):
		stops.append(round_from + (marks[8] - round_from) * sin(PI * .5 * k / 7.0))
	var grid: Array[PackedInt32Array] = []
	var rows: Array[PackedInt32Array] = []
	for j in stops.size():
		var s := stops[j]
		var body := _along(HAND, marks, s)
		var tight := _tip((s - round_from) / (marks[8] - round_from))
		var size: Vector2 = body.size * tight
		var across := Vector3(cos(body.lean), 0, -sin(body.lean))
		var line := PackedInt32Array()
		for p in _oval(n, size):
			line.append(cloth.add(body.at + across * p.x + Vector3.UP * p.y, _bones(hand, body.pull)))
		line.append(line[0])
		grid.append(line)
		var row := PackedInt32Array()
		var shade := lerpf(.55, 1.0, clampf(s / 16.0, 0, 1))      # under the roll of the cuff
		for i in n:                            # towards the tip the stitches keep their width, and vanish at the sides
			var middle := 0 if i < 12 else 24 if i < 36 else 48
			for k: int in [i, i + 1]:
				row.append(cloth.corner(line[k], Vector2(middle + (k - middle) * tight + .5, 3.0 + (s - 11.0) / GAUGE.y), Color(shade, shade, shade)))
		rows.append(row)
	const LEFT := 34                       # the window of the thumb: twelve stitches wide, from this one on
	const FIRST := 3                       # and twelve rows long
	for j in rows.size() - 1:
		for i in n:
			if i < LEFT or i >= LEFT + 12 or j < FIRST or j >= FIRST + 12:
				cloth.patch(rows[j][2 * i], rows[j][2 * i + 1], rows[j + 1][2 * i + 1], rows[j + 1][2 * i])

	# The thumb. Each line starts flat in the cloth of the hand, turns out of it and ends along the thumb.
	marks = _marks(THUMB)
	var tip := marks[3]
	var cap := marks[2] - 6.0
	var start := _along(THUMB, marks, 12.0)
	var ring := _oval(n, start.size)
	var pose := _thumb_frame(marks, 12.0)
	var wrist := _bones(hand, {"Wrist": 1.0})
	var hold := _bones(hand, {"Thumb_Metacarpal": 1.0})
	var lines: Array[Array] = []           # of each line: its places, and how far along they are
	const TURN := [0.0, .13, .27, .40, .50, .61, .74, .87, 1.0]
	for k in n:
		var cell := Vector2i(clampi(k - 6, 0, 12) - clampi(k - 30, 0, 12),
				6 - clampi(k, 0, 6) + clampi(k - 18, 0, 12) - clampi(k - 42, 0, 6))
		var i := LEFT + cell.x
		var j := FIRST + cell.y
		var a := cloth.at[grid[j][i]]
		var inward := Vector2(6 - cell.x, 6 - cell.y) * Vector2(GAUGE.x, 5.0)
		inward = inward.normalized()
		var on := ((cloth.at[grid[j][i + 1]] - cloth.at[grid[j][i - 1]]).normalized() * inward.x
				+ (cloth.at[grid[j + 1][i]] - cloth.at[grid[j - 1][i]]).normalized() * inward.y).normalized()
		# The oval starts at the palm. The line in the middle of the left side ends at the back of the thumb.
		var b: Vector3 = pose * Vector3(ring[(k + n / 2) % n].x, ring[(k + n / 2) % n].y, 0)
		var reach := maxf(a.distance_to(b) * 1.1, 17.0)
		var places := PackedInt32Array([grid[j][i]])
		var walked := PackedFloat32Array([0.0])
		for t: float in TURN.slice(1):
			var p := a * (1 + 2 * t) * (1 - t) * (1 - t) + b * t * t * (3 - 2 * t) \
					+ on * reach * t * (1 - t) * (1 - t) - pose.basis.z * reach * t * t * (t - 1)
			walked.append(walked[-1] + p.distance_to(cloth.at[places[-1]]))
			places.append(cloth.add(p, _mix(wrist, hold, t * 2.0) if t < .5 else _mix(hold, _bones(hand, start.pull), t * 2.0 - 1.0)))
		lines.append([places, walked, Vector2(i + .5, 3.0 + (stops[j] - 11.0) / GAUGE.y), inward])
	var further := PackedFloat32Array()
	for k in range(1, 8):
		further.append(lerpf(12.0, cap, k / 7.0))
	for k in range(1, 7):
		further.append(cap + (tip - cap) * sin(PI * .5 * k / 6.0))
	for s in further:
		var body := _along(THUMB, marks, s)
		ring = _oval(n, body.size * _tip((s - cap) / (tip - cap), 2.0))
		pose = _thumb_frame(marks, s)
		for k in n:
			var p: Vector3 = pose * Vector3(ring[(k + n / 2) % n].x, ring[(k + n / 2) % n].y, 0)
			lines[k][1].append(lines[k][1][-1] + p.distance_to(cloth.at[lines[k][0][-1]]))
			lines[k][0].append(cloth.add(p, _bones(hand, body.pull)))
	# Its lower half still shows the stitches of the hand. Then the thumb has its own, which run round it.
	var before := PackedInt32Array()
	for m: int in lines[0][0].size() + 1:
		var own := m > 4
		var at: int = m - 1 if own else m
		var row := PackedInt32Array()
		for k in n + 1:
			var line: Array = lines[k % n]
			var where: Vector2 = line[2] + line[3] * line[1][at] / GAUGE
			if own:
				where = Vector2(k * .5, 55.6 - (line[1][-1] - line[1][at]) / GAUGE.y)
			row.append(cloth.corner(line[0][at], where, Color.WHITE if at != 4 else Color(.8, .8, .8)))
		if before and m != 5:
			for k in n:
				cloth.patch(before[k], before[k + 1], row[k + 1], row[k])
		before = row

	# The cuff is a sleeve: up the inside, over a rolled edge, down the ribs and round a second roll. [out, up, ribs, yarn]
	const COLS := 72
	var sleeve := [[-99.0, 66.0, 0.0, RIB.darkened(.86)], [-1.0, 65.0, 0.0, RIB.darkened(.82)], [0.0, 76.0, 0.0, RIB.darkened(.62)],
			[-.5, 95.5, 0.0, RIB.darkened(.4)]]
	for k in 8:
		sleeve.append(_roll(Vector2(3.2, 97.0), 6.2, 215.0 - k * 41.5))
	for ribs: Array in [[5.2, 92.6, .3, .5], [6.0, 89.0, 1.2, .9], [6.5, 80.0, 1.6, 1.0], [6.0, 71.5, 1.2, .9], [5.0, 67.8, .3, .5]]:
		sleeve.append([ribs[0], ribs[1], ribs[2], RIB * Color(ribs[3], ribs[3], ribs[3])])
	for k in 7:
		sleeve.append(_roll(Vector2(2.9, 62.6), 5.8, 62.0 - k * 32.0))
	before = PackedInt32Array()
	var run := 58.0
	var last := Vector2.ZERO
	for m in sleeve.size():
		var out: float = sleeve[m][0]
		var place := Vector2(out, sleeve[m][1])
		var row := PackedInt32Array()
		var line := PackedInt32Array()
		var oval := _oval(COLS, Vector2(31, 41) + Vector2.ONE * out if out > -50 else Vector2.ZERO)
		run = 58.0 if m in [0, 4, 12, 17] else run + place.distance_to(last) / GAUGE.y if m > 1 else run
		last = place
		for i in COLS + 1:
			var wave: float = [1.0, .3, -1.1, .3][i % 4]
			if i < COLS:
				var p: Vector2 = oval[i] + oval[i].normalized() * wave * sleeve[m][2]
				line.append(cloth.add(Vector3(10.0 + p.x, p.y, place.y), wrist))
			var dark: float = 1.0 if sleeve[m][2] == 0.0 else [1.0, .88, .5, .88][i % 4]
			row.append(cloth.corner(line[i % COLS], Vector2(i * .75, run), sleeve[m][3] * Color(dark, dark, dark)))
		if before and not m in [4, 12, 17]:
			for i in COLS:
				cloth.patch(before[i], before[i + 1], row[i + 1], row[i])
		before = row
	return cloth.sew(side, paint)


static func _roll(at: Vector2, r: float, degrees: float) -> Array:
	var p := at + Vector2.from_angle(deg_to_rad(degrees)) * r
	var shade := .72 + .28 * clampf(sin(deg_to_rad(clampf(degrees, -90, 90) * .5 + 60)), 0, 1)
	return [p.x, p.y, 0.0, CREAM * Color(shade, shade, shade)]


# How far along the middle of a line its places are.
static func _marks(line: Array) -> PackedFloat32Array:
	var marks := PackedFloat32Array([0.0])
	for k in range(1, line.size()):
		marks.append(marks[-1] + line[k][0].distance_to(line[k - 1][0]))
	return marks


# A smooth line through the places. Halfway between two bones both pull.
static func _along(line: Array, marks: PackedFloat32Array, s: float) -> Dictionary:
	var k := 0
	while k < marks.size() - 2 and marks[k + 1] < s:
		k += 1
	var a: Array = line[k]
	var b: Array = line[k + 1]
	var before := maxi(k - 1, 0)
	var after := mini(k + 2, marks.size() - 1)
	var t := (s - marks[k]) / (marks[k + 1] - marks[k])
	var times := [marks[k + 1] - marks[k], marks[before] - marks[k], marks[after] - marks[k]]
	var pull := {a[3]: 1.0 - t}
	pull[b[3]] = pull.get(b[3], 0.0) + t
	return {
		at = a[0].cubic_interpolate_in_time(b[0], line[before][0], line[after][0], t, times[0], times[1], times[2]),
		size = a[1].cubic_interpolate_in_time(b[1], line[before][1], line[after][1], t, times[0], times[1], times[2]),
		lean = cubic_interpolate_in_time(a[2], b[2], line[before][2], line[after][2], t, times[0], times[1], times[2]),
		pull = pull,
	}


# x comes out of the back of the thumb, y points away from the fingers, z to the hand.
static func _thumb_frame(marks: PackedFloat32Array, s: float) -> Transform3D:
	var at: Vector3 = _along(THUMB, marks, s).at
	var ahead := minf(s + 2.0, marks[-1])
	var on: Vector3 = (_along(THUMB, marks, ahead).at - _along(THUMB, marks, ahead - 4.0).at).normalized()
	var back := Vector3(.918, 0, -.392)
	back = (back - on * back.dot(on)).normalized()
	return Transform3D(Basis(back, back.cross(on), -on), at)


static func _bones(hand: Skeleton3D, pull: Dictionary) -> Dictionary:
	var out := {}
	for bone: String in pull:
		if pull[bone] > 0.0:
			out[Hands.bone_index(hand, bone)] = pull[bone]
	return out


static func _mix(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for bone: int in a:
		out[bone] = a[bone] * (1.0 - t)
	for bone: int in b:
		out[bone] = out.get(bone, 0.0) + b[bone] * t
	return out


# How wide a round tip still is: 1 where it starts, 0 at its end.
static func _tip(t: float, power := 2.2) -> float:
	return pow(1.0 - pow(clampf(t, 0, 1), power), 1.0 / power)


# Points round an oval, evenly spaced: from the palm over the little finger, the back and the thumb, or the stitches of the
# narrow sides would be half as wide as the others.
static func _oval(n: int, size: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(n)
	if size.x < .01:
		return out
	const FINE := 160
	var line := PackedVector2Array([Vector2(-size.x, 0)])
	var run := PackedFloat32Array([0.0])
	for k in range(1, FINE + 1):
		var a := TAU * (float(k) / FINE - .5)
		line.append(Vector2(cos(a) * size.x, sin(a) * size.y))
		run.append(run[-1] + line[-1].distance_to(line[-2]))
	var at := 0
	for i in n:
		var goal := run[-1] * i / n
		while run[at + 1] < goal:
			at += 1
		out[i] = line[at].lerp(line[at + 1], (goal - run[at]) / (run[at + 1] - run[at]))
	return out


# --- The tape measure ------------------------------------------------------------------------------------------------------
# The case is a model. Here are the lip of its mouth, the lock, the hook with its tab, and the printed ribbon.

const STEEL := Color("#C2CCD4")
const RUBBER := Color("#2C2A2E")
const PIT := Color("#0D0C0E")              # what you see in a hole
const RIBBON := """
shader_type spatial;
render_mode cull_disabled;

uniform float extended_m = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D digits : filter_linear_mipmap_anisotropic, repeat_disable;

// Lines across the ribbon, one every `apart` metres. A line thinner than a pixel gets pale and does not flicker.
float lines(float m, float apart, float thick, float pixel) {
	float off = abs(fract(m / apart + 0.5) - 0.5) * apart;
	return clamp((thick * 0.5 - off) / pixel + 0.5, 0.0, 1.0) * min(1.0, thick / pixel);
}

void fragment() {
	float m = UV.x * extended_m;
	float v = UV.y;
	float pixel = max(fwidth(m), 0.00001);
	float fine = max(fwidth(v), 0.0001);
	vec3 col = vec3(0.90, 0.58, 0.035);
	vec3 ink = vec3(0.020, 0.018, 0.022);
	vec3 red = vec3(0.56, 0.030, 0.022);

	// centimetres along the upper edge
	float upper = 1.0 - smoothstep(-0.5, 0.5, (v - 0.21) / fine);
	float five = 1.0 - smoothstep(-0.5, 0.5, (v - 0.31) / fine);
	float ten = 1.0 - smoothstep(-0.5, 0.5, (v - 0.41) / fine);
	col = mix(col, ink, max(lines(m, 0.01, 0.0010, pixel) * upper, lines(m, 0.05, 0.0012, pixel) * five));
	col = mix(col, red, lines(m, 0.1, 0.0018, pixel) * ten);

	// inches along the lower one, and before each line its number
	float half_inch = smoothstep(-0.5, 0.5, (v - 0.84) / fine);
	float inch = smoothstep(-0.5, 0.5, (v - 0.74) / fine);
	float foot = smoothstep(-0.5, 0.5, (v - 0.50) / fine);
	col = mix(col, ink, max(lines(m, 0.0127, 0.0008, pixel) * half_inch, lines(m, 0.0254, 0.0011, pixel) * inch));
	col = mix(col, red, lines(m, 0.3048, 0.0018, pixel) * foot);
	float n = ceil(m / 0.0254);
	float back = (n * 0.0254 - m - 0.0015) / 0.0036;
	float place = floor(back);
	float high = (v - 0.455) / 0.33;
	vec2 across = vec2(dFdx(m) / 0.036, dFdx(v) / 0.33);
	vec2 down = vec2(dFdy(m) / 0.036, dFdy(v) / 0.33);
	float value = place < 0.5 ? mod(n, 10.0) : floor(n / 10.0);
	if (back > 0.0 && high > 0.0 && high < 1.0 && (place < 0.5 || place < 1.5 && n > 9.5)) {
		vec2 at = vec2((value + 1.0 - fract(back)) / 10.0, high);
		col = mix(col, mod(n, 12.0) < 0.5 ? red : ink, textureGrad(digits, at, across, down).a);
	}

	float rim = min(v, 1.0 - v);
	col = mix(ink, col, smoothstep(-0.5, 0.5, (rim - 0.03) / fine));
	if (!FRONT_FACING) {
		col = vec3(0.80, 0.62, 0.24);
	}
	ALBEDO = col * tint.rgb;
	ROUGHNESS = 0.36;
	SPECULAR = 0.42;
}
"""
static var _ribbon: ArrayMesh              # every tape has the same one
static var _numbers: ImageTexture


static func tape(mouth: MeshInstance3D, lock: MeshInstance3D, hook: MeshInstance3D, tab: MeshInstance3D, blade: MeshInstance3D) -> void:
	var d := _start({RUBBER: "rubber", PIT: "rubber"}, WEST)
	d.body(Vector3(0, .9, 0), Vector3.BACK, Vector3.UP, [RUBBER, [-1.0, Vector2(23.6, 10), 3.0], [1.9, Vector2(23.6, 10), 3.0],
			[2.6, Vector2(22.8, 9.2), 2.6], [2.9, Vector2(21.8, 7.6), 2.0], [2.6, Vector2(20.8, 5.8), 1.6], PIT, [2.0, Vector2(20.4, 4.8), 1.5],
			[-.7, Vector2(20.4, 4.8), 1.5]])
	_wear(mouth, d.mesh_with(Drawn.paint()))

	# The nose leans back where the lock slides. Three ribs for the thumb.
	var lean := deg_to_rad(15.6)
	d = _start({}, Basis(Vector3.BACK, Vector3(sin(lean), cos(lean), 0), Vector3(-cos(lean), sin(lean), 0)))
	d.body(Vector3.ZERO, Vector3.BACK, Vector3.UP, [[-5.0, Vector2(16.4, 13.4), 3.0], [1.2, Vector2(17.6, 14.6), 3.4], [2.2, Vector2(17.2, 14.2), 3.3],
			[2.9, Vector2(15.8, 12.8), 2.8], [3.2, Vector2(13.6, 10.6), 2.2]])
	for y: float in [-3.8, 0.0, 3.8]:
		d.sweep(PackedVector3Array([Vector3(-5.6, y, 3), Vector3(5.6, y, 3)]),
				[Vector2.ZERO, Vector2(.8, .2), Vector2(1.15, .9), Vector2(1.15, 10.3), Vector2(.8, 11), Vector2(0, 11.2)], 10)
	d.dress(lock, "plastic")

	# The hook: a stamped plate with a slot for a nail. Its tab lies on the ribbon with three rivets.
	d = _start({}, WEST)
	var rings: Array[PackedVector3Array] = []
	for layer: Array in [[true, 0.0, .9], [true, .3, .5], [false, -.5, .5], [false, 0.0, .9], [false, 0.0, 1.5], [false, -.5, 1.9], [true, .3, 1.9],
			[true, 0.0, 1.6], [true, 0.0, .9]]:
		var nail: bool = layer[0]
		var more: float = layer[1]
		var ring := PackedVector3Array()
		for p in Drawn.plate((Vector2(3.6, 7.4) if nail else Vector2(21, 21.5)) + Vector2.ONE * more * 2.0, (1.8 if nail else 4.5) + more, 4):
			ring.append(Vector3(p.x, p.y - (5.2 if nail else .25), layer[2]))
		rings.append(ring)
	var tints := PackedColorArray()
	tints.resize(rings.size())
	tints.fill(STEEL)
	d.skin(rings, tints, Vector3.UP)
	d.dress(hook, "steel")
	d = _start({}, Basis.IDENTITY, Vector3(-6, -4, 0))
	rings = []
	for at: Vector2 in [Vector2(-2.2, 8.2), Vector2(11, 8.2), Vector2(12.8, 7.4), Vector2(13.8, 5.6), Vector2(14.2, 3)]:
		var ring := PackedVector3Array()
		for k: Vector2 in [Vector2(-1, .4), Vector2(-.93, 1.1), Vector2(-.5, 1.15), Vector2(0, 1.15), Vector2(.5, 1.15), Vector2(.93, 1.1), Vector2(1, .4),
				Vector2(1, 0), Vector2(.5, 0), Vector2(0, 0), Vector2(-.5, 0), Vector2(-1, 0)]:
			ring.append(Vector3(at.x, _hump(k.x * at.y) + k.y, k.x * at.y))
		rings.append(ring)
	_solid(d, rings, STEEL, Vector3.RIGHT)
	for at: Vector2 in [Vector2(3.4, -4.7), Vector2(3.4, 4.7), Vector2(9.2, 0)]:
		d.turn(Vector3(at.x, _hump(at.y) + 1.0, at.y), Vector3.UP, [STEEL, Vector2(2.1, 0), Vector2(2.1, .4), Vector2(1.6, .95), Vector2(.9, 1.2), Vector2(0, 1.3)], 14)
	d.dress(tab, "steel")

	if _ribbon == null:
		_ribbon = _draw_ribbon()
		_numbers = _draw_numbers()
	blade.mesh = _ribbon
	var paint := blade.material_override as ShaderMaterial
	paint.shader = _own_paint(RIBBON).shader
	paint.set_shader_parameter("tint", Color.WHITE)
	paint.set_shader_parameter("digits", _numbers)


# The upper side of the bent ribbon, so far from its middle.
static func _hump(z: float) -> float:
	return 2.0 - 1.8 * z * z / 90.0


# A ribbon of one metre in -x, bent like a gutter. In metres, as tape_measure.gd stretches it.
static func _draw_ribbon() -> ArrayMesh:
	var steel := SurfaceTool.new()
	steel.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var t := i / 4.0 - 1.0
		for x: float in [-1.0, 0.0]:
			steel.set_normal(Vector3(0, 1, .0036 * t / .0095).normalized())
			steel.set_uv(Vector2(x + 1.0, i / 8.0))
			steel.add_vertex(Vector3(x, .0018 * (1.0 - t * t), t * .0095))
	for i in 8:
		for k: int in [0, 1, 2, 1, 3, 2]:
			steel.add_index(i * 2 + k)
	return steel.commit()


# 0 to 9 side by side, from the font of the game.
static func _draw_numbers() -> ImageTexture:
	const CELL := Vector2i(40, 60)
	const SIZE := Vector2i(72, 0)
	var strip := Image.create(CELL.x * 10, CELL.y, false, Image.FORMAT_RGBA8)
	strip.fill(Color(1, 1, 1, 0))
	var text := TextServerManager.get_primary_interface()
	var font: RID = ThemeDB.fallback_font.get_rids()[0]
	for n in 10:
		var glyph := text.font_get_glyph_index(font, SIZE.x, 48 + n, 0)
		text.font_render_glyph(font, SIZE, glyph)
		var sheet := text.font_get_glyph_texture_idx(font, SIZE, glyph)
		if sheet < 0:
			continue
		var cut := text.font_get_texture_image(font, SIZE, sheet).get_region(Rect2i(text.font_get_glyph_uv_rect(font, SIZE, glyph)))
		cut.convert(Image.FORMAT_RGBA8)
		var small := minf(36.0 / cut.get_width(), 56.0 / cut.get_height())
		cut.resize(roundi(cut.get_width() * small), roundi(cut.get_height() * small), Image.INTERPOLATE_LANCZOS)
		strip.blit_rect(cut, Rect2i(Vector2i.ZERO, cut.get_size()), Vector2i(n * CELL.x, 0) + (CELL - cut.get_size()) / 2)
	strip.generate_mipmaps()
	return ImageTexture.create_from_image(strip)


# --- The vials of the level ------------------------------------------------------------------------------------------------
# A tube of green spirit is pale where you look straight through it and dark along its edges. So is the bubble in it.

const SPIRIT := """
shader_type spatial;
render_mode depth_draw_never;

uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	float edge = smoothstep(0.12, 0.80, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
	vec3 col = mix(vec3(0.50, 0.86, 0.02), vec3(0.05, 0.19, 0.0), edge);
	float glint = 1.0 - COLOR.r;           // the light of a window on the glass
	ALBEDO = mix(col, vec3(0.92, 1.0, 0.70), glint) * tint.rgb;
	EMISSION = ALBEDO * mix(0.22, 0.5, glint);
	ALPHA = mix(mix(0.50, 0.96, edge), 0.80, glint);
	ROUGHNESS = 0.12;
	SPECULAR = 0.5;
}
"""
const AIR := """
shader_type spatial;

uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	float edge = smoothstep(0.42, 0.74, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
	vec3 col = mix(vec3(1.0, 1.0, 0.86), vec3(0.03, 0.11, 0.0), edge);
	ALBEDO = mix(vec3(0.010, 0.010, 0.012), col, COLOR.r) * tint.rgb;      // black: the marks round the glass
	EMISSION = ALBEDO * 0.25 * COLOR.r;
	ROUGHNESS = 0.3;
	SPECULAR = 0.5;
}
"""


# The bubbles stay where the script moves them. `poses` in metres, sizes as in spirit_level.gd: [.., .., length, radius, ..]
static func vials(prop: Node3D, poses: Array[Transform3D], sizes: Array, bubbles: MultiMeshInstance3D) -> void:
	var marks := _start({})
	var glass := _start({})
	for i in poses.size():
		var long: float = sizes[i][2] * 1000.0
		var r: float = sizes[i][3] * 1000.0
		for d: Drawn in [marks, glass]:
			d.frame = poses[i] * Transform3D(Basis.from_scale(Vector3.ONE * .001), Vector3.ZERO)
		glass.turn(Vector3.DOWN * long * .5, Vector3.UP, [Vector2(r, 0), Vector2(r, long)], 30)
		for side: float in [-1.0, 1.0]:
			marks.turn(Vector3.UP * side * r * 1.15, Vector3.UP, [Color.BLACK, Vector2(r - .1, -.6), Vector2(r + .3, -.5), Vector2(r + .3, .5), Vector2(r - .1, .6)], 30)
			# A narrow glint above in front and above behind
			var rows: Array[PackedVector3Array] = []
			for j in 13:
				var t := j / 6.0 - 1.0
				var row := PackedVector3Array()
				for k in 5:
					var a := PI - side * PI * .28 - (k * .5 - 1.0) * maxf(.13 * sqrt(1.0 - pow(absf(t), 5.0)), .01)
					row.append(Vector3(cos(a), 0, sin(a)) * (r + .12) + Vector3.UP * (t * .27 + .1) * long)
				rows.append(row)
			var tints := PackedColorArray()
			tints.resize(13)
			tints.fill(Color.BLACK)
			_sheet(glass, rows, tints, Vector3.UP)
	var air := _own_paint(AIR)
	bubbles.material_override = air        # the marks wear it too: the lamps of a room only reach the paints of single parts
	for spec: Array in [["Vials", glass, _own_paint(SPIRIT)], ["Vial marks", marks, air]]:
		var part := MeshInstance3D.new()
		part.name = spec[0]
		part.mesh = spec[1].mesh_with(null)
		part.material_override = spec[2]
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		prop.add_child(part)


# --- The slingshot ---------------------------------------------------------------------------------------------------------
# A strap of leather, cream stitches along both edges, and a cord round each of its ears. The fork is a model.

const HIDE := Color("#6B3E24")
const THREAD := Color("#E7CFA0")
const GUM := Color("#E2A83C")
const STRAP := [Vector2(0, 28.5), Vector2(8, 26), Vector2(14.5, 19.5), Vector2(20.2, 10.4), Vector2(22.4, 7.4), Vector2(24.6, 11), Vector2(26.4, 10.5),
		Vector2(27.6, 7)]                  # from its middle to an ear: place, width
static var _marble: ArrayMesh


# The leather as it hangs in the fork, and as it lies round a marble while it is drawn. Answers the second one, still hidden.
static func pouch(slack: MeshInstance3D) -> MeshInstance3D:
	var flat := PackedVector3Array()
	var bent := PackedVector3Array()
	for i in 15:
		var x := (i - 7) * 4.0
		flat.append(Vector3(x, .0076 * x * x, 1.5 - .0075 * x * x))
		bent.append(Vector3(sin(x / 21.0) * 21.0, 0, cos(x / 21.0) * 21.0 - 20.0))
	var drawn := MeshInstance3D.new()
	drawn.name = "pouch drawn"
	drawn.visible = false
	slack.get_parent().add_child(drawn)
	_wear(slack, _leather(flat, true).mesh_with(Drawn.paint()))
	_wear(drawn, _leather(bent, false).mesh_with(Drawn.paint()))
	return drawn


# With `keeper` a loop behind the middle holds the bands, which run through it.
static func _leather(path: PackedVector3Array, keeper: bool) -> Drawn:
	var d := _start({HIDE: "leather", THREAD: "linen"})
	var half := Drawn.length(path) * .5
	var stops := []
	for i in range(STRAP.size() - 1, -STRAP.size(), -1):
		var at: Vector2 = STRAP[absi(i)]
		stops.append([half - at.x * signf(i), at.y, -1.4, 1.4])
	_strip(d, path, Vector3.UP, stops, HIDE, 1.2, 2)
	for k in 9:
		for side: float in [-1.0, 1.0]:
			var stitch := PackedVector3Array()
			for e: float in [-1.4, 1.4]:
				var far := (k - 4) * 4.4 + e
				stitch.append(_on(path, half + far, Vector3.UP) * Vector3(side * (_read(STRAP, absf(far)) * .5 - 2.7), 1.45, 0))
			d.sweep(stitch, [THREAD, Vector2.ZERO, Vector2(.5, .25), Vector2(.55, 1.4), Vector2(.5, 2.5), Vector2(0, 2.8)], 6)
	for side: float in [-1.0, 1.0]:
		var ear := _on(path, half + side * 22.4, Vector3.UP)
		for k in 2:
			d.hoop(ear * Vector3(0, 2.9, k * 2.4 - 1.2), ear.basis.z, 5.6, 1.25, THREAD, 16, 6)
	if keeper:
		var over := Drawn.flow([Vector3(0, -12.5, 2.7), Vector3(0, -9.4, 2.8), Vector3(0, -6.8, 5.2), Vector3(0, -3.6, 8.8), Vector3(0, 0, 10),
				Vector3(0, 3.6, 8.8), Vector3(0, 6.8, 5.2), Vector3(0, 9.4, 2.8), Vector3(0, 12.5, 2.7)], 2)
		var run := Drawn.length(over)
		_strip(d, over, Vector3.LEFT, [[.2, 13.0, -.9, .9], [1.0, 14.0, -.9, .9], [run - 1.0, 14.0, -.9, .9], [run - .2, 13.0, -.9, .9]], HIDE, .8, 2)
		for y: float in [-10.9, 10.9]:
			for x: float in [-4.2, 0.0, 4.2]:
				d.sweep(PackedVector3Array([Vector3(x - 1.4, y, 3.8), Vector3(x + 1.4, y, 3.8)]),
						[THREAD, Vector2.ZERO, Vector2(.5, .25), Vector2(.55, 1.4), Vector2(.5, 2.5), Vector2(0, 2.8)], 6)
	return d


# The same rubber is wound twice round each arm of the fork. The tips in metres.
static func ties(prop: Node3D, left: Vector3, right: Vector3) -> void:
	var d := _start({GUM: "vinyl"})
	var middle := (left + right) * .5
	for tip: Vector3 in [left, right]:
		var out := Vector3(tip.x - middle.x, 0, tip.z - middle.z).normalized()
		var arm := out * .63 + Vector3.UP * .776
		for k in 2:
			d.hoop(tip * 1000.0 + out * 2.1 + Vector3.DOWN * 1.5 + arm * (k * 4.4 - 2.4), arm, 10.1, 2.4, GUM, 28, 10)
	var part := MeshInstance3D.new()
	part.name = "band ties"
	prop.add_child(part)
	_wear(part, d.mesh_with(Drawn.paint()))


# Glass with a white and a dark ribbon turned into it
static func marble(part: MeshInstance3D) -> void:
	if _marble == null:
		const BLUE := Color("#3B9AE8")
		var d := _start({BLUE: "glass"})
		d.ball(Vector3.ZERO, Vector3.ONE * 17.0, BLUE, 44, 22)
		for i in d._points.size():
			var p := d._points[i] / .017
			var wave := sin(atan2(p.z, p.x) * 3.0 + p.y * 3.6)
			d._colors[i] = BLUE.lerp(Color("#1C58AE"), smoothstep(.1, .8, -wave) * .85).lerp(Color("#EAF8FF"), smoothstep(.62, .92, wave))
		_marble = d.mesh_with(Drawn.paint())
	_wear(part, _marble)


# --- The drill -------------------------------------------------------------------------------------------------------------
# Its body is a model. What turns: a steel collar, the grip with its flutes, a steel ring, the nose with three jaws. It has
# to hide the chuck of the model, a cone that is 51 mm wide at the top and 36 mm at the end.

static func chuck(part: MeshInstance3D) -> void:
	const GRIP := Color("#4A4F57")
	var d := _start({GRIP: "dull_plastic", STEEL: "steel", PIT: "rubber"})
	var top := Vector3.UP * 29.0
	d.turn(top, Vector3.DOWN, [STEEL, Vector2(22, 0), Vector2(26.4, .1), Vector2(27.2, 1), Vector2(27.2, 5.4), Vector2(26.2, 6.4), GRIP, Vector2(25.2, 6.6),
			Vector2(25.2, 8.2), Vector2(26.6, 9), Vector2(27, 10.2), Vector2(27, 12), Vector2(26.2, 13), Vector2(25.4, 13.4)], 30)
	_fluted(d, Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), top), [[13.0, 25.0, 0.0], [14.2, 26.6, .3], [16.6, 27.0, 2.4], [35.2, 26.2, 2.4],
			[38.0, 25.6, .3], [39.4, 24.2, 0.0]], 14, GRIP)
	d.turn(top, Vector3.DOWN, [STEEL, Vector2(23.6, 39), Vector2(24.8, 40.2), Vector2(24.8, 44.6), Vector2(23.8, 45.6), GRIP, Vector2(22.8, 45.8), Vector2(22.4, 50),
			Vector2(20.8, 55), Vector2(18.6, 58.4), Vector2(16.4, 59.7), Vector2(14.4, 59.8), PIT, Vector2(13.8, 58), Vector2(9, 57.2)], 30)
	for k in 3:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 3.0)
		d.body(top + Vector3.DOWN * 56.0 + out * 13.0, Vector3.DOWN, out, [STEEL, [0.0, Vector2(7.4, 6.4), 1.2], [6.4, Vector2(7, 5.4), 1.2], [9.0, Vector2(6, 3.4), 1.0], [9.8, Vector2(4.6, 2.2), .8]], 3)
	_wear(part, d.mesh_with(Drawn.paint()))


# The bolt that turns the drill the other way: round, with a groove near each end. Its length in metres
static func selector(part: MeshInstance3D, long: float) -> void:
	var d := _start({})
	var n := long * 1000.0
	var half := [Vector2.ZERO, Vector2(3.4, .2), Vector2(5.4, 1.2), Vector2(6.1, 3), Vector2(6.1, 5.2), Vector2(5.2, 5.9), Vector2(5.2, 6.9), Vector2(6.1, 7.6)]
	var line := half.duplicate()
	for i in range(half.size() - 1, -1, -1):
		line.append(Vector2(half[i].x, n - half[i].y))
	d.turn(Vector3.LEFT * n * .5, Vector3.RIGHT, line, 22)
	d.dress(part, "plastic")


# --- The flash of the revolver ---------------------------------------------------------------------------------------------
# Tongues of fire: a long one the way the shot goes, a crown round it and a flat one close to the barrel.

static func flash(part: MeshInstance3D, aim: Vector3) -> void:
	const CORE := Color("#FFF8D8")
	const FLAME := Color("#FFB31F")
	const EDGE := Color("#FF5410")
	var d := _start({})
	var side := aim.cross(Vector3.UP).normalized()
	var up := side.cross(aim)
	for crown: Array in [[1, 0.0, 80.0, 13.0], [6, 48.0, 54.0, 8.5], [5, 92.0, 36.0, 6.5]]:
		var many: int = crown[0]
		var long: float = crown[2]
		var wide: float = crown[3]
		for k in many:
			var a := TAU * k / many + float(crown[1])
			var way := aim.rotated(side * cos(a) + up * sin(a), deg_to_rad(crown[1]))
			d.turn(Vector3.ZERO, way, [CORE, Vector2.ZERO, Vector2(wide * .72, long * .1), Vector2(wide, long * .26), FLAME, Vector2(wide * .92, long * .42),
					Vector2(wide * .72, long * .58), EDGE, Vector2(wide * .42, long * .78), Vector2(wide * .16, long * .93), Vector2(0, long)], 12)
	part.mesh = d.mesh_with(null)
	var paint := part.material_override as StandardMaterial3D
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.albedo_color = Color(1.5, 1.5, 1.5)
	paint.cull_mode = BaseMaterial3D.CULL_BACK


# --- The umbrella ----------------------------------------------------------------------------------------------------------
# In metres. The cloth follows the curve of umbrella.gd, so rain and shelter still fit it. A sewn hem runs round the edge,
# a rib lies under every seam, and the stretchers are hinged to the ribs and to the brass runner on the pole.

const SPAR := Color("#422D48")
const STAY := Color("#91A2B6")
const GOLD := Color("#EBB84C")
const HEM := Color("#832432")
const STRIPE := Color("#FFE9AD")
const REDS := [Color("#E6433D"), Color("#C53241")]


static func umbrella(part: MeshInstance3D, cloth: Callable) -> void:
	var d := Drawn.new()
	d.made = {REDS[0]: "linen", REDS[1]: "linen", STRIPE: "linen", HEM: "linen", SPAR: "painted_metal", STAY: "steel", GOLD: "brass"}
	for panel in 8:
		var along: Vector3 = cloth.call(4.0 * panel + 2.0, 1.0)
		for under: bool in [false, true]:
			var rows: Array[PackedVector3Array] = []
			var tints := PackedColorArray()
			for u: float in [.03, .16, .3, .43, .55, .67, .78, .86, .925, .97, 1.0]:
				var row := PackedVector3Array()
				for k in 9:
					var p: Vector3 = cloth.call(4.0 * panel + (8 - k if under else k) * .5, u)
					row.append(p + Vector3.DOWN * .0016 if under else p)
				rows.append(row)
				tints.append(STRIPE if u == .97 else REDS[panel % 2])
			_sheet(d, rows, tints, along)
	var hem := PackedVector3Array()
	for k in 65:
		hem.append(cloth.call(k * .5, 1.0))
	d.pipe(hem, .0022, .0022, HEM, 5)
	for i in 8:
		var rib := PackedVector3Array()
		var seam := PackedVector3Array()
		for u: float in [.02, .12, .24, .36, .48, .6, .7, .8, .9, .985]:
			var p: Vector3 = cloth.call(4.0 * i, u)
			rib.append(p + Vector3.DOWN * .0055)
			seam.append(p + Vector3.UP * .0002)
		d.pipe(rib, .0027, .0023, SPAR, 5)
		d.pipe(seam, .0024, .0022, SPAR, 5)
		var hold: Vector3 = cloth.call(4.0 * i, .55)
		hold += Vector3.DOWN * .0058
		var out := Vector3(hold.x, 0, hold.z).normalized()
		var root := out * .0172 + Vector3.DOWN * .2125
		d.strut(root, hold, .0025, STAY, 8)
		var across := out.cross(Vector3.UP)
		for at: Vector3 in [root, hold]:
			d.turn(at - across * .0044, across, [STAY, Vector2.ZERO, Vector2(.0032, .0002), Vector2(.0039, .0012), Vector2(.0039, .0076), Vector2(.0032, .0086),
					Vector2(0, .0088)], 10)
		var tip: Vector3 = cloth.call(4.0 * i, 1.0)
		var before: Vector3 = cloth.call(4.0 * i, .97)
		var way := (tip - before).normalized()
		d.turn(tip + Vector3.DOWN * .0018 - way * .009, way, [GOLD, Vector2.ZERO, Vector2(.0036, .0004), Vector2(.0038, .004), Vector2(.0029, .0115), Vector2(.0036, .014),
				Vector2(.005, .0162), Vector2(.0052, .0182), Vector2(.0038, .0208), Vector2(0, .022)], 10)
	d.turn(Vector3.DOWN * .257, Vector3.UP, [GOLD, Vector2(.0095, 0), Vector2(.0165, .0002), Vector2(.0186, .0016), Vector2(.0186, .0062), Vector2(.0168, .0078),
			Vector2(.0138, .0096), Vector2(.0138, .0352), Vector2(.0172, .038), Vector2(.0186, .0402), Vector2(.0186, .0484), Vector2(.0168, .05), Vector2(.0095, .0502)], 26)
	_wear(part, d.mesh_with(Drawn.paint()))


# --- In the yard -----------------------------------------------------------------------------------------------------------

# A strip of masking tape, torn off by hand at both ends. It is as long and as wide as the name on it needs.
static func masking_tape(part: MeshInstance3D) -> void:
	const TORN := [0.0, 1.9, .3, 2.6, .8, 2.1, .2, 1.7, .4]
	var d := _start({})
	var rings: Array[PackedVector3Array] = []
	for layer: Vector2 in [Vector2(0, -1), Vector2(0, .5), Vector2(.4, .9)]:
		var ring := PackedVector3Array()
		for side: float in [1.0, -1.0]:
			for k in TORN.size():
				ring.append(Vector3(side * (71.0 - TORN[k] - layer.x), side * (k - 4) * (3.62 - layer.x * .25), layer.y))
		rings.append(ring)
	_solid(d, rings, Color.WHITE, Vector3.RIGHT)
	d.dress(part, "paper")


# A maple leaf that lies hollow, a little darker towards its edge. The copies bring the colour.
static func leaf() -> ArrayMesh:
	const EDGE := [Vector3(0, 5, -78), Vector3(6, 6, -63), Vector3(14, 8, -56), Vector3(21, 9, -59), Vector3(17, 6, -45), Vector3(15, 4, -31), Vector3(27, 6, -37),
			Vector3(41, 9, -45), Vector3(56, 13, -41), Vector3(50, 9, -30), Vector3(52, 9, -18), Vector3(42, 6, -9), Vector3(29, 3, -1), Vector3(41, 4, 4),
			Vector3(52, 8, 14), Vector3(41, 5, 20), Vector3(31, 3, 27), Vector3(17, 2, 28), Vector3(7, 3, 35), Vector3(0, 4, 37)]
	const HEART := [-78, -68, -58, -50, -38, -22, -6, 4, 10, 13, 16, 18, 20, 23, 26, 28, 30, 32, 35, 37]      # where on the middle vein its places hang
	const VEINS := [8, 14]                 # the tips of its lobes
	var d := _start({})
	for side: float in [1.0, -1.0]:
		var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
		for i in EDGE.size():
			var n := i if side > 0 else EDGE.size() - 1 - i
			var edge: Vector3 = EDGE[n]
			var heart := Vector3(0, 4, HEART[n])
			var mid := heart.lerp(edge, .55) + Vector3.UP * (3.0 if n in VEINS else 6.5)
			rows[0].append(heart)
			rows[1].append(Vector3(mid.x * side, mid.y, mid.z))
			rows[2].append(Vector3(edge.x * side, edge.y, edge.z))
		var first := d._points.size()
		var white := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
		_sheet(d, rows, white, Vector3.BACK)
		for i in d._points.size() - first:
			var n := i % EDGE.size() if side > 0 else EDGE.size() - 1 - i % EDGE.size()
			var vein := n in VEINS
			d._colors[first + i] = [Color(1, .98, .88), Color(1, .98, .9) if vein else Color(.95, .91, .86), Color(.93, .85, .76) if vein else Color(.87, .77, .69)][i / EDGE.size()]
	d.pipe(Drawn.flow([Vector3(0, 3.6, 30), Vector3(1, 3.4, 46), Vector3(4, 3.6, 61), Vector3(9, 5, 75)], 2), 1.5, 1.9, Color(.72, .5, .4), 6)
	return d.mesh_with(null)


# --- Snow ------------------------------------------------------------------------------------------------------------------

# Snow is not round: pressed by a hand, or torn off by a blade.
static func _lump(d: Drawn, at: Vector3, size: Vector3, sides: int, bands: int, rough: float, dice: float) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for j in bands + 1:
		var tilt := PI * (float(j) / bands - .5)
		var ring := PackedVector3Array()
		for i in sides:
			var a := TAU * i / sides
			var n := Vector3(cos(a) * cos(tilt), sin(tilt), -sin(a) * cos(tilt))
			ring.append(at + size * n * (1.0 + rough * _dents(n, dice)))
		rings.append(ring)
		tints.append(Color.WHITE)
	d.skin(rings, tints)


static func _dents(n: Vector3, dice: float) -> float:
	return sin(n.x * 3.1 + n.y * 2.3 + dice) * cos(n.z * 2.9 - n.x * 1.7 + dice * 1.7) + .5 * sin(n.y * 5.3 + n.z * 4.1 - dice)


# A piece in the air, one metre in radius. Its copies are small.
static func snow_piece(paint: Material) -> ArrayMesh:
	var d := Drawn.new()
	_lump(d, Vector3.ZERO, Vector3.ONE, 20, 12, .1, 1.3)
	return d.mesh_with(paint)


# What the snow blower throws: a clump, and powder that follows it. In metres
static func clump() -> ArrayMesh:
	var d := Drawn.new()
	_lump(d, Vector3.ZERO, Vector3(.056, .04, .056), 24, 14, .15, 2.1)
	for i in 6:
		var a := 2.4 * i
		var size := .39 - i * .048
		_lump(d, Vector3(sin(a), sin(i * 3.9) * .84, cos(a)) * (.054 + i * .023), Vector3(.056, .042, .056) * size, 12, 7, .13, i * 1.7)
	return d.mesh_with(null)


# The ball in the hand, one metre in radius: pressed flat by the palms, with crumbs that stick out. Hollows are blue.
static func snowball() -> ArrayMesh:
	var d := Drawn.new()
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	const SIDES := 48
	const BANDS := 26
	for j in BANDS + 1:
		var tilt := PI * (float(j) / BANDS - .5)
		var ring := PackedVector3Array()
		for i in SIDES:
			var a := TAU * i / SIDES
			var n := Vector3(cos(a) * cos(tilt), sin(tilt), -sin(a) * cos(tilt))
			var r := 1.0 + .03 * _dents(n, .6)
			for press: Vector3 in [Vector3(.3, .5, .81), Vector3(-.88, .1, -.46), Vector3(.62, -.72, -.3), Vector3(-.2, .93, -.3), Vector3(.1, -.4, .91), Vector3(.95, .2, -.2)]:
				r -= .085 * smoothstep(.70, .93, n.dot(press))
			var crumb := sin(n.x * 13.0 + n.z * 5.0) * sin(n.y * 12.0 - n.x * 4.0) * sin(n.z * 11.0 + n.y * 3.0)
			r += .035 * smoothstep(.30, .8, crumb)
			ring.append(n * r)
		rings.append(ring)
		tints.append(Color.WHITE)
	d.skin(rings, tints)
	for i in d._points.size():
		d._colors[i] = Color("#B9DAF3").lerp(Color.WHITE, smoothstep(.88, 1.0, d._points[i].length()))
	var snow := StandardMaterial3D.new()
	snow.vertex_color_use_as_albedo = true
	snow.vertex_color_is_srgb = true
	snow.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	snow.roughness = .9
	snow.rim_enabled = true
	snow.rim = .15
	snow.rim_tint = .5
	return d.mesh_with(snow)


# --- The hose --------------------------------------------------------------------------------------------------------------
# The rubber itself is garden_hose.gd's. Here are the metal parts at its ends.

const ZINC := Color("#98A5B0")
const WORN := Color("#77848F")


# A smooth line along these points. A loop runs on a little past its start, so its two ends lie in each other.
static func smooth(points: PackedVector3Array, loop: bool) -> PackedVector3Array:
	var n := points.size()
	points = points.duplicate()
	for step in 8:                         # in and out again: that takes the corners away and leaves the size
		var was := points.duplicate()
		for i in range(0 if loop else 1, n if loop else n - 1):
			points[i] += ((was[i - 1 if i else n - 1] + was[(i + 1) % n]) * .5 - was[i]) * (-.53 if step % 2 else .5)
	var all := Array(points)
	if loop:
		all.push_front(points[-1])
		all.append_array([points[0], points[1], points[2]])
	var path := Drawn.flow(all, 3)
	return path.slice(3, path.size() - 3) if loop else path


# The metre of hose at the hand lies in steps of ten centimetres. Finer ones, for no corners to show there.
static func finer(points: PackedVector3Array, into: Vector3) -> void:
	var n := points.size()
	points.insert(n - 1, points[n - 1] - into * minf(.04, points[n - 2].distance_to(points[n - 1]) * .4))
	var from := maxi(n - 9, 0)
	var line := Drawn.flow(Array(points.slice(from)), 3)
	points.resize(from)
	points.append_array(line)


# From where the hose goes in to where the water comes out: a coupling, a grip with flutes, a long cone, a flared rim. The
# places in metres.
static func nozzle(part: MeshInstance3D, back: Vector3, mouth: Vector3) -> void:
	var d := _start({ZINC: "steel", WORN: "steel", PIT: "rubber"}, Basis(Quaternion(Vector3.BACK, (mouth - back).normalized())), back * 1000.0)
	var n := back.distance_to(mouth) * 1000.0
	_fluted(d, Transform3D.IDENTITY, [[-9.0, 22.8, 0.0], [-8.6, 25.4, .2], [-7.0, 26.6, 1.5], [8.6, 26.6, 1.5], [10.2, 25.6, .2], [11.0, 23.4, 0.0]], 16, WORN)
	d.turn(Vector3.ZERO, Vector3.BACK, [ZINC, Vector2(23.6, 10.8), Vector2(22.6, 12), Vector2(22.6, 14.8), Vector2(26, 16.6), Vector2(31, 19), Vector2(33.4, 21.6),
			Vector2(33.4, 23.4)], 36)
	_fluted(d, Transform3D.IDENTITY, [[22.6, 32.6, 0.0], [23.4, 34.2, .2], [25.4, 35.0, 1.9], [46.0, 35.0, 1.9], [48.0, 34.2, .2], [48.8, 32.6, 0.0]], 22, WORN)
	d.turn(Vector3.ZERO, Vector3.BACK, [ZINC, Vector2(33.2, 48), Vector2(32.6, 50.4), Vector2(30.8, 55), Vector2(28.2, 74), Vector2(25.2, 98), Vector2(22.8, 118),
			Vector2(21.6, 130), Vector2(21.4, 132), WORN, Vector2(23.4, 132.8), Vector2(24.4, 134.6), Vector2(24.4, 138.4), Vector2(23.4, 140.2), Vector2(21.2, 141),
			ZINC, Vector2(20.4, 143), Vector2(20.2, n - 12), Vector2(21.4, n - 7), Vector2(23, n - 3.6), Vector2(23.2, n - 1.8), Vector2(22, n - .3), Vector2(19.6, n),
			Vector2(17.4, n - 1.2), Vector2(11, n - 9), PIT, Vector2(9.4, n - 11), Vector2(9, n - 20), Vector2(0, n - 20)], 36)
	_wear(part, d.mesh_with(Drawn.paint()))


# The tap in the garage. x runs to the wall. Its handle turns above the bend, and the hose is screwed on below.
static func tap(body: MeshInstance3D, handle: MeshInstance3D) -> void:
	var d := _start({ZINC: "steel", WORN: "steel", PIT: "rubber"})
	var wall := Vector3(156, 755.5, 76)
	d.turn(wall, Vector3.LEFT, [ZINC, Vector2(37, 0), Vector2(37, 3.4), Vector2(35.8, 5.6), Vector2(32.4, 6.8), Vector2(25, 8), Vector2(21, 11), Vector2(18.4, 17), Vector2(16.5, 21)], 32)
	var path := Drawn.bend([Vector3(142, 755.5, 76), Vector3(-121, 755.5, 76), Vector3(-121, 682, 76)], 48, .2)
	var run := Drawn.length(path)
	d.sweep(path, [ZINC, Vector2(16.5, 0), Vector2(16.5, 196), Vector2(18.4, 201), Vector2(18.4, run - 34), Vector2(17.6, run - 30), Vector2(20, run - 28.4),
			Vector2(22.6, run - 26.6), Vector2(23.4, run - 24), Vector2(23.4, run - 20)], 26)
	_nut(d, Transform3D(Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT), Vector3(-75, 755.5, 76)), [[-1.4, 19.0], [0.0, 22.6], [15.0, 22.6], [16.4, 19.0]], WORN)
	_fluted(d, Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3(-121, 706, 76)), [[-.6, 23.4, 0.0], [.6, 25.6, .2], [2.6, 26.6, 1.5], [21.6, 26.6, 1.5],
			[23.4, 25.6, .2], [24.0, 24.4, 0.0], [23.2, 22.6, 0.0], [16.0, 22.2, 0.0]], 16, WORN)
	d.turn(Vector3(-96.2, 744, 76.1), Vector3.UP, [ZINC, Vector2(21, 0), Vector2(21, 14), Vector2(20, 18), Vector2(17, 21), Vector2(13.6, 22.4), WORN, Vector2(13.6, 24), Vector2(14.4, 25),
			Vector2(14.4, 28.6), Vector2(13.4, 29.6), Vector2(8, 30), Vector2(6, 30.4), Vector2(6, 36)], 24)
	_wear(body, d.mesh_with(Drawn.paint()))

	# A handle with two wings, and the screw that holds it
	d = _start({ZINC: "steel", WORN: "steel", PIT: "rubber"})
	d.turn(Vector3.ZERO, Vector3.UP, [ZINC, Vector2(7, -3), Vector2(11.4, -2.8), Vector2(12.8, -1.4), Vector2(12.8, 5), Vector2(11.6, 7.4), Vector2(9, 8.6), Vector2(6.4, 8.8), WORN,
			Vector2(6.4, 9.6), Vector2(5.6, 11), Vector2(3, 11.9), Vector2(0, 12)], 24)
	d.box(Vector3(0, 11.9, 0), Vector3(8, .5, 1.5), PIT)
	for side: float in [-1.0, 1.0]:
		var wing := Drawn.flow([Vector3(0, 1, side * 6), Vector3(0, 1.6, side * 24), Vector3(0, 3, side * 42), Vector3(0, 5, side * 56.6)], 3)
		var long := Drawn.length(wing)
		d.sweep(wing, [ZINC, Vector2(6.4, 0), Vector2(5.6, 8), Vector2(6.6, 18), Vector2(9.4, 30), Vector2(10.6, 38), Vector2(9.8, long - 6), Vector2(7.2, long - 2), Vector2(3.6, long - .4),
				Vector2(0, long)], 16, Vector2(1, .5), Vector3.RIGHT)
	_wear(handle, d.mesh_with(Drawn.paint()))


# A nut: six sides with soft corners. z of the pose is its axis. Each stop: [how far along, radius].
static func _nut(d: Drawn, pose: Transform3D, stops: Array, tint: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for stop: Array in stops:
		var ring := PackedVector3Array()
		for i in 36:
			var a := TAU * i / 36.0
			var r: float = stop[1] * minf(cos(PI / 6.0) / cos(fposmod(a, PI / 3.0) - PI / 6.0), .965)
			ring.append(pose * Vector3(cos(a) * r, sin(a) * r, stop[0]))
		rings.append(ring)
		tints.append(tint)
	d.skin(rings, tints, pose.basis.z)
