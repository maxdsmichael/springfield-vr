# Bottles with their carton, and small things that come in cans, cases, boxes and rolls. All sizes are in millimetres.
const Drawn := preload("res://lib/pc_shapes/drawn.gd")
const Pack := preload("res://behaviours/six_pack.gd")
const STEEL := Color("c9d1d6")
const WHITE := Color("f4f1e6")
const DARK := Color("17141a")          # inside a hole
const LINER := Color("d9d3c0")
const AMBER := Color("8a4f22")
const SPLINTER := Color("c98a4b")
const CASE := Color("2b2230")
const GOLD := Color("e8b93c")
const TIN := Color("ced6dc")
const FOAM := Color("f7fcff")

static var _kept := {}    # what stands more than once is drawn once
static var _amber: StandardMaterial3D


# ---------- the bottle ----------

# The outside of the glass, from the lip down to the foot, as (radius, height). It stays clear of the drink's own shape.
const LIP := [Vector2(11.4, 104), Vector2(12.6, 105), Vector2(14, 104.8), Vector2(15, 103.4), Vector2(15, 98.4), Vector2(14.3, 96.8), Vector2(15.5, 95), Vector2(15.5, 92.4),
		Vector2(14.4, 90.6), Vector2(14.4, 82)]
const SHOULDER := [Vector2(15.1, 68), Vector2(16.7, 56), Vector2(19.5, 46), Vector2(23.7, 37), Vector2(28, 28.4), Vector2(31.3, 18.6), Vector2(33, 9.4), Vector2(33.4, 5)]
const FOOT := [Vector2(33, 3.4), Vector2(33, -86), Vector2(33.4, -87.6), Vector2(33.4, -95), Vector2(32.9, -99.4), Vector2(31.4, -102.8), Vector2(28.8, -104.7), Vector2(26, -105),
		Vector2(23.4, -104.2), Vector2(20, -101.4), Vector2(0, -100.4)]


static func glass() -> ArrayMesh:
	return _once("glass", func() -> ArrayMesh:
		var d := _start({})
		_hole(d, 26)
		d.turn(Vector3.ZERO, Vector3.DOWN, (LIP + _flow(SHOULDER, 2) + FOOT).map(func(p: Vector2) -> Vector2: return Vector2(p.x, -p.y)), 26)
		return d.mesh_with(null))


# The dark in the mouth, just under the lip. It comes first: glass writes no depth, so the near side has to be drawn over it.
# Glass is darkest where its surface turns away from the eye, and this floor always does.
static func _hole(d: Drawn, sides: int) -> void:
	d.turn(Vector3.ZERO, Vector3.DOWN, [Vector2(0, -101.4), Vector2(11.2, -101.4), Vector2(11.4, -104)], sides)
	for i in sides * 2:
		d._normals[i] = Vector3.DOWN


# A crown cap: 21 teeth that grow out of a smooth shoulder, a step around the top and a soft liner inside. The teeth and
# the top lap over each other by a ring where both are still round, so that no seam shows between them.
static func cap(part: MeshInstance3D) -> void:
	_wear(part, _once("cap", func() -> ArrayMesh:
		var gold := Bottle.CAP_GOLD
		var d := _start({gold: "brass", LINER: "dull_plastic"})
		d.turn(Vector3.ZERO, Vector3.UP, [LINER, Vector2(0, 2.3), Vector2(11.4, 1.7), Vector2(13, 2.4), gold, Vector2(14.4, 1.3)], 24)
		# A tooth is an arch between two sharp valleys. Each valley is there twice, once for either side.
		var ways: Array = range(105).map(func(i: int) -> float: return TAU / 21 * (floori(i / 5.0) + (i % 5) * .25 - .5))
		var teeth := func(way: float, row: Vector3) -> Vector2:
			var off := 2 * absf(fposmod(way / TAU * 21 + .5, 1) - .5)
			return Vector2(row.x + row.z * (1 - 2 * pow(off, 2.4)), row.y)
		_wavy(d, [gold, Vector3(14.1, 1.4, 0), Vector3(15.4, -4.75, .8), Vector3(16.1, -4.95, .85), Vector3(15.9, -2.6, .66), Vector3(15.55, -.4, .36), Vector3(15.18, 1.2, .1),
				Vector3(14.8, 2.5, 0), Vector3(13.6, 3.95, 0), Vector3(12.4, 4.3, 0)], ways, teeth)
		d.turn(Vector3.ZERO, Vector3.UP, [gold, Vector2(14.7, 2.4), Vector2(13.6, 3.95), Vector2(12.2, 4.5), Vector2(11.3, 4.4), Vector2(10.5, 4), Vector2(9.6, 4.35), Vector2(0, 5)], 28)
		return d.mesh_with(Drawn.paint())))


# The paper around the belly. Without a picture it is plain, and gets a red band between two lines.
static func label(paint: StandardMaterial3D) -> ArrayMesh:
	var tall := 48 if paint.albedo_texture else 64
	return _once("label %d" % tall, func() -> ArrayMesh: return _sleeve([Vector2(0, tall)], 33.5, true))


static func stripes() -> ArrayMesh:
	return _once("stripes", func() -> ArrayMesh: return _sleeve([Vector2(0, 18), Vector2(13.6, 1.6), Vector2(-13.6, 1.6)], 34))


# Bands of (middle, height). Each laps over itself at the seam. A picture lies on it as on a CylinderMesh, which keeps
# its side in the upper half of the picture. `lined`: one can look at its back, through the glass.
static func _sleeve(bands: Array[Vector2], wide: float, lined := false) -> ArrayMesh:
	const SIDES := 44
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for band in bands:
		for i in SIDES + 2:           # the last one goes down to the glass at the seam
			var u := minf(float(i) / SIDES, 1)
			var out := Vector3(sin(TAU * u), 0, cos(TAU * u))
			for row: Vector3 in [Vector3(-.5, .5, 1), Vector3(0, .5 - .15 / band.y, .3), Vector3(0, .15 / band.y - .5, -.3), Vector3(-.5, -.5, -1)]:
				st.set_uv(Vector2(u, .25 - row.y * .5))
				st.set_normal((out + Vector3.UP * row.z * 1.2).normalized() if i <= SIDES else Vector3(out.z, 0, -out.x))
				st.add_vertex((out * (wide + (.4 * u + row.x if i <= SIDES else -.5)) + Vector3.UP * (band.x + row.y * band.y)) * .001)
			if i:
				for k in 3:
					var a := n + i * 4 + k
					for corner: int in [a - 4, a, a - 3, a, a + 1, a - 3]:
						st.add_index(corner)
		n += (SIDES + 2) * 4
		if lined:
			for i in SIDES + 1:
				var out := Vector3(sin(TAU * i / SIDES), 0, cos(TAU * i / SIDES))
				for up: float in [.5, -.5]:
					st.set_uv(Vector2(.03, .03))          # plain: the ground of the print
					st.set_normal(-out)
					st.add_vertex((out * (wide - .5) + Vector3.UP * (band.x + up * band.y)) * .001)
				if i:
					var a := n + i * 2
					for corner: int in [a - 2, a - 1, a, a, a - 1, a + 1]:
						st.add_index(corner)
			n += (SIDES + 1) * 2
	return st.commit()


# What stays in the hand of a smashed bottle. The break runs up and down around the shoulder. `clear` is the glass that one
# looks through: the near wall. Its far wall shows its inside, and the thick broken edge catches the light.
static func neck(root: Node3D, clear: Material) -> void:
	const SIDES := 36
	const BREAK := [-16, 1, 13, 2, -9, 8, 19, 11, -4, -22, -6, 9, 4, 17, 22, 6, -3, 7, 12, -8, -19, -2, 15, 9, 20, 3, -12, -1, 10, 18, 5, -7, 6, 21, 14, 0]
	var wall := LIP + _flow(SHOULDER, 2) + FOOT
	var reach := func(y: float) -> float:
		for i in range(1, wall.size()):
			if wall[i].y <= y:
				return remap(y, wall[i - 1].y, wall[i].y, wall[i - 1].x, wall[i].x) if wall[i - 1].y > wall[i].y else wall[i].x
		return 0
	# A row is (what the wall loses, height, how far it follows the break).
	var shape := func(way: float, row: Vector3) -> Vector2:
		var y := lerpf(row.y, BREAK[roundi(way / TAU * SIDES) % SIDES], row.z)
		return Vector2(reach.call(y) - row.x, y + (row.x * .5 if row.z == 1.0 else 0.0))
	if _amber == null:
		_amber = StandardMaterial3D.new()
		_amber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_amber.albedo_color = Color(AMBER, .5)
		_amber.roughness = .15
		_amber.render_priority = -1            # behind the near wall
	var far := MeshInstance3D.new()
	root.add_child(far)
	far.material_override = _amber
	far.mesh = _once("neck far", func() -> ArrayMesh:
		var d := _start({})
		_wavy(d, [Vector3(3.8, 101.4, 0), Vector3(3, 88, 0), Vector3(3, 66, 0), Vector3(3, 48, 0), Vector3(3, 36, 0), Vector3(3, 36, .5), Vector3(2.7, 36, 1)], SIDES, shape)
		return d.mesh_with(null))
	var near := MeshInstance3D.new()
	root.add_child(near)
	near.material_override = clear
	near.mesh = _once("neck near", func() -> ArrayMesh:
		var d := _start({})
		_hole(d, SIDES)
		var rows: Array = [Vector3(0, 36, 1), Vector3(0, 36, .5)]
		for i in range(wall.size() - 1, -1, -1):
			if wall[i].y >= 36:
				rows.push_back(Vector3(reach.call(wall[i].y) - wall[i].x, wall[i].y, 0))
		_wavy(d, rows, SIDES, shape)
		return d.mesh_with(null))
	var edge := MeshInstance3D.new()
	root.add_child(edge)
	_wear(edge, _once("neck edge", func() -> ArrayMesh:
		var d := _start({SPLINTER: "glass"})
		_wavy(d, [SPLINTER, Vector3(2.7, 36, 1), Vector3(0, 36, 1)], SIDES, shape)
		return d.mesh_with(Drawn.paint())))


# ---------- the carton of six ----------

# One folded sleeve of board with raw edges, a divider for each row, and a riser whose hand hole was pushed out: the flap
# lies folded behind the grip. The printed panels come from the behaviour.
static func carton(part: MeshInstance3D) -> void:
	var printed := part.mesh.get_surface_count() > 1
	var d := _start({Pack.RED: "card", Pack.CREAM: "card", Pack.GOLD: "card", Pack.INK: "card", Pack.KRAFT: "cardboard"})
	# The ends rise towards the handle, the sides sink a little.
	var top := func(p: Vector2) -> float:
		return lerpf(77 + 3 * pow(absf(p.y) / 112, 2.5), 85 + 5 * cos(PI * p.x / 74), smoothstep(109, 114, absf(p.y)))
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for row: Array in [[1.4, 0, Pack.KRAFT], [0, 1.4, Pack.KRAFT], [0, 12, Pack.RED], [0, 18, Pack.CREAM], [0, 64, Pack.RED], [0, 70, Pack.CREAM],
			[0, 99.1, Pack.RED], [.8, 100, Pack.RED], [2.4, 100, Pack.KRAFT], [3, 99.3, Pack.KRAFT], [3, 4, Pack.KRAFT]]:      # from 90 on, the height counts from the upper edge at 100
		var corners := Drawn.plate(Vector2(156, 234) - Vector2.ONE * 2 * row[0], 7 - row[0], 5)
		var ring := PackedVector3Array()
		for i in corners.size():
			var steps := 9 if i % 6 == 5 else 1       # a long wall, whose upper edge bends
			for k in steps:
				var p := corners[i].lerp(corners[(i + 1) % corners.size()], float(k) / steps)
				ring.push_back(Vector3(p.x, row[1] if row[1] < 90 else row[1] - 100 + top.call(p), -p.y))
		rings.push_back(ring)
		tints.push_back(row[2])
	for y: float in [0.0, 4.0]:
		var point := PackedVector3Array()
		point.resize(rings[0].size())
		point.fill(Vector3(0, y, 0))
		rings.insert(rings.size() if y else 0, point)
		tints.insert(tints.size() if y else 0, Pack.KRAFT)
	d.skin(rings, tints, Vector3.BACK)

	for z: float in [-39.0, 39.0]:       # the dividers dip between the wall and the riser
		var board: Array = [Vector2(-74.8, 4), Vector2(74.8, 4)]
		for i in 25:
			var x := 74.8 - 149.6 * i / 24
			board.push_back(Vector2(x, 66 - 9 * pow(sin(PI * absf(x) / 74.8), 2)))
		d.frame = _at(Vector3(0, 0, z))
		_board(d, PackedVector2Array(board), Vector2(0, 30), 3, Pack.KRAFT)

	# The riser, seen from the side: x runs along the carton.
	d.frame = _at(Vector3.ZERO, Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT))
	var half := func(y: float) -> float: return lerpf(114, 84, smoothstep(116, 174, y))
	var side: Array = []
	for y: float in [116.0, 122.0, 128.0, 134.0, 140.0, 146.0, 153.0]:
		side.push_back(Vector2(half.call(y) - (.4 if y > 141 else 0.0), y))
	_board(d, PackedVector2Array([Vector2(-114, 4), Vector2(114, 4)] + side + _mirrored(side)), Vector2(0, 70), 3, Pack.KRAFT)

	side = []
	for y: float in [147.5, 153.0, 158.0, 163.0, 168.0, 174.0]:
		side.push_back(Vector2(half.call(y), y))
	side += _in_plane(Drawn.bend([Vector3(84, 180, 0), Vector3(84, 243, 0), Vector3(0, 243, 0)], 15, .27)).slice(0, -1)
	var foot: Array = []
	for i in range(-6, 7):
		foot.push_back(Vector2(15.5 * i, 141 + 6 * pow(i / 6.0, 2)))
	var outline := PackedVector2Array(foot + side + _mirrored(side))
	var hub := Vector2(0, 190)
	var hole := PackedVector2Array(Array(Drawn.plate(Vector2(116, 62), 25, 9)).map(func(p: Vector2) -> Vector2: return p + hub))
	var ways := _ways(outline + hole, hub)
	var o := func(inset: float) -> PackedVector2Array: return _meet(_inset(outline, inset), hub, ways)
	var h := func(inset: float) -> PackedVector2Array: return _meet(_inset(hole, -inset), hub, ways)
	_loops(d, [[o.call(6.6), -3], Pack.CREAM, [o.call(5), -3], Pack.RED, [o.call(.7), -3], [o.call(0), -2.3], [o.call(0), -1.4],
			Pack.KRAFT, [o.call(0), 1.4], Pack.RED, [o.call(0), 2.3], [o.call(.7), 3], [o.call(5), 3], Pack.CREAM, [o.call(6.6), 3],
			Pack.RED, [h.call(.7), 3], [h.call(0), 2.3], [h.call(0), 1.4], Pack.KRAFT, [h.call(0), -1.4], Pack.RED, [h.call(0), -2.3],
			[h.call(.7), -3], [o.call(6.6), -3]])
	var flap := func(u: float, v: float) -> Vector3:
		var x := 41 * sin(PI * (u - .5))
		var tall := lerpf(8, 15.5, sqrt(maxf(0, 1 - pow(maxf(0, absf(x) - 33) / 8, 2))))
		var fold := minf(v * 3, 1) * PI
		return Vector3(x, 221.4 - 1.2 * sin(fold) + maxf(0, v - .33) * 1.5 * tall, 3.4 - 1.3 * cos(fold) + maxf(0, v - .33) * 1.2)
	_sheet(d, 12, 7, 1, Pack.KRAFT, flap)

	for face: float in [-1.0, 1.0]:
		for z: float in ([-89.0, 89.0] if printed else [0.0]):
			d.frame = _at(Vector3(78 * face, 41, z), Basis(Vector3.FORWARD * face, Vector3.UP, Vector3.RIGHT * face))
			_six(d, .6 if printed else 1.0)
	var mesh := d.mesh_with(Drawn.paint())
	var picture: Material
	if printed:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part.mesh.surface_get_arrays(1))
		picture = part.get_surface_override_material(1)
	_wear(part, mesh)
	if printed:
		part.set_surface_override_material(1, picture)


# The badge with the number. A six is one stroke: the tail comes down and closes the bowl.
static func _six(d: Drawn, k: float) -> void:
	d.turn(Vector3.ZERO, Vector3.BACK, [Pack.INK, Vector2(34 * k, 0), Vector2(33.7 * k, .5), Vector2(31 * k, .5), Pack.GOLD, Vector2(30.4 * k, .8), Vector2(26.8 * k, .8),
			Pack.CREAM, Vector2(26 * k, .5), Vector2(0, .5)], 32)
	var line: Array[Vector3] = [Vector3(5, 18.6, 3.1), Vector3(.4, 15.6, 3.6), Vector3(-3.8, 11, 3.9), Vector3(-7, 5.4, 4), Vector3(-8.7, -.6, 4)]
	for i in 20:
		var a := TAU * (i / 19.0 + .47)
		line.push_back(Vector3(9 * cos(a), -6 + 9 * sin(a), 4))
	var last: Array[Vector3] = []
	for i in line.size():
		var p := Vector3(line[i].x * k, line[i].y * k, .7)
		var on := line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
		var off := Vector3(-on.y, on.x, 0).normalized() * line[i].z * k
		var pair: Array[Vector3] = [p - off, p + off]
		if last:
			d.face(last[0], pair[0], pair[1], Pack.INK, last[1])
		else:
			for j in 6:                 # the round end of the stroke
				d.face(p, p + off.rotated(Vector3.BACK, PI * j / 6), p + off.rotated(Vector3.BACK, PI * (j + 1) / 6), Pack.INK)
		last = pair


# ---------- cans ----------

# The cans of the bathroom cabinet, by their name. The spray leaves where the behaviour says.
static func spray_can(part: MeshInstance3D) -> void:
	if part.name == &"hairspray":
		_hairspray(part)
	elif part.name == &"shaving cream":
		_shaving_cream(part)


static func _hairspray(part: MeshInstance3D) -> void:
	var low := Color("69c9ea")
	var high := Color("3f8fd9")
	var d := _start({low: "enamel", high: "enamel", WHITE: "enamel", STEEL: "chrome"})
	var wave := func(way: float, row: Vector3) -> Vector2:
		return Vector2(row.x, row.y + row.z * (4.2 * sin(2 * way + .5) + 1.3 * sin(5 * way)))
	_wavy(d, [STEEL, Vector3(0, -70, 0), Vector3(20, -73.4, 0), Vector3(22.6, -75, 0), Vector3(24.6, -74.9, 0), Vector3(25.4, -73.8, 0), Vector3(25.3, -71.8, 0), Vector3(24.4, -71.1, 0),
			low, Vector3(24.7, -70.3, 0), Vector3(25, -69.2, 0), Vector3(25, -1, 1), WHITE, Vector3(25, 1.2, 1), high, Vector3(25, 81.6, 0), Vector3(24.6, 82.8, 0),
			STEEL, Vector3(24.2, 83.2, 0), Vector3(25.2, 84, 0), Vector3(25.4, 85.2, 0), Vector3(24.8, 86.6, 0), Vector3(23.5, 86.7, 0), Vector3(22.4, 88.6, 0), Vector3(20.6, 90.7, 0), Vector3(18, 92, 0)], 32, wave)
	for star: Vector3 in [Vector3(-8, 40, 9), Vector3(7, 55, 5.4), Vector3(8, 30, 3.6)]:       # x, y, size: they shine towards the room
		_patch(d, _star(star.z), 25, PI + star.x / 25, star.y, WHITE)
	d.made = {WHITE: "plastic", DARK: "wax"}
	d.turn(Vector3.ZERO, Vector3.UP, [WHITE, Vector2(19, 90.1), Vector2(20, 91.2), Vector2(20, 95.2), Vector2(19.4, 96), Vector2(19.4, 96.8), Vector2(19.8, 97.5), Vector2(19, 119.4),
			Vector2(18.2, 121.2), Vector2(16.6, 122), Vector2(15, 121.4), Vector2(13.4, 118.6), Vector2(12, 117.6), Vector2(6, 117.6)], 32)
	d.turn(Vector3.ZERO, Vector3.UP, [WHITE, Vector2(7.6, 117.4), Vector2(6.8, 119.2), Vector2(6.4, 130.9), Vector2(5.9, 131.8), Vector2(5, 131.9), Vector2(3.2, 130.9), Vector2(0, 130.5)], 20)
	d.turn(Vector3(0, 127, 0), Vector3.LEFT, [WHITE, Vector2(3.4, 5.2), Vector2(3.4, 7), Vector2(2.8, 7.7), Vector2(2, 7.7), DARK, Vector2(1.7, 6.8), Vector2(0, 6.8)], 14)
	_wear(part, d.mesh_with(Drawn.paint()))


static func _shaving_cream(part: MeshInstance3D) -> void:
	var teal := Color("3bafa2")
	var d := _start({teal: "enamel", WHITE: "enamel", STEEL: "chrome"})
	d.turn(Vector3.ZERO, Vector3.UP, [STEEL, Vector2(0, 5), Vector2(22, 1.8), Vector2(25.2, 0), Vector2(27.4, .1), Vector2(28.4, 1.2), Vector2(28.3, 3.2), Vector2(27.4, 3.9),
			teal, Vector2(27.7, 4.7), Vector2(28, 5.8), Vector2(28, 13), WHITE, Vector2(28, 15.4), teal, Vector2(28, 18), WHITE, Vector2(28, 19.2), teal, Vector2(28, 128), WHITE, Vector2(28, 129.2),
			teal, Vector2(28, 131.8), WHITE, Vector2(28, 134.2), teal, Vector2(28, 145.8), Vector2(27.6, 147), STEEL, Vector2(27.2, 147.4), Vector2(28.2, 148.2), Vector2(28.4, 149.4), Vector2(27.8, 150.8), Vector2(26.4, 151),
			Vector2(25.2, 154), Vector2(22.8, 158), Vector2(19, 161), Vector2(15, 162)], 32)
	# A round field with a heap of foam, on the side of the spout.
	_patch(d, _circle(Vector2.ZERO, Vector2(17, 21), 32), 28, PI, 73, WHITE)
	for heap: Array in [[Vector2(0, -8), Vector2(12, 5.4)], [Vector2(-.8, -1), Vector2(9.2, 5)], [Vector2(.6, 5.4), Vector2(6.2, 4.4)]]:
		_patch(d, _circle(heap[0], heap[1], 20), 28.3, PI, 73, teal)
	_patch(d, PackedVector2Array([Vector2(-3.4, 8), Vector2(3.8, 8), Vector2(3.4, 10.6), Vector2(1.2, 12.8), Vector2(-2.6, 14.6), Vector2(-1.2, 11.6)]), 28.3, PI, 73, teal)
	d.made = {WHITE: "plastic", DARK: "wax"}
	d.turn(Vector3.ZERO, Vector3.UP, [WHITE, Vector2(16, 160.3), Vector2(17, 161.3), Vector2(17, 164.8), Vector2(16.4, 165.6), Vector2(16.4, 166.4), Vector2(16.8, 167.1), Vector2(15.7, 184),
			Vector2(14.8, 186), Vector2(13, 187), Vector2(10.6, 187), Vector2(6, 185.4), Vector2(0, 184.6)], 32)
	var path := Drawn.flow([Vector3(-6, 176.2, 0), Vector3(-16, 177, 0), Vector3(-25, 176, 0), Vector3(-34.3, 172.6, 0)], 3)
	var far := Drawn.length(path)
	d.sweep(path, [WHITE, Vector2(6.4, 0), Vector2(5.1, far - 1), Vector2(4.4, far), Vector2(3.5, far), DARK, Vector2(3, far - 1), Vector2(0, far - 5)], 18, Vector2(1.05, 1), Vector3.BACK)
	_wear(part, d.mesh_with(Drawn.paint()))


# The mouth of a can whose tab was pulled. The can is a model with a scored line in its lid, and this lies on that line: a
# pressed rim, the dark inside, and the panel that hangs in it at the side of the tab.
static func mouth(part: MeshInstance3D) -> void:
	_wear(part, _once("mouth", func() -> ArrayMesh:
		var d := _start({TIN: "chrome", DARK: "wax"})
		d.frame = _at(Vector3.ZERO, Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP))        # as seen from above
		var egg := func(a: float, k: float) -> Vector2: return Vector2(cos(a) * 9.1, sin(a) * (8.3 - .9 * cos(a))) * k
		var ring := func(k: float) -> PackedVector2Array: return PackedVector2Array(range(32).map(func(i: int) -> Vector2: return egg.call(TAU * i / 32, k)))
		_loops(d, [TIN, [ring.call(1.2), -3.6], [ring.call(1.15), -2], [ring.call(1.1), -1.4], [ring.call(1.05), -1.3], [ring.call(1), -1.6],
				DARK, [ring.call(.98), -1.9], [ring.call(0), -1.9]])
		var bent := func(i: int, far: float) -> Vector3:
			var p: Vector2 = egg.call(PI * (.6 + .08 * i), .97)
			return Vector3(p.x + far * sin(PI * i / 10), p.y, -1.84)
		for i in 10:
			d.face(bent.call(i, 0), bent.call(i + 1, 0), bent.call(i + 1, 5.8), TIN.darkened(.4), bent.call(i, 5.8))
		return d.mesh_with(Drawn.paint())))


# ---------- lipstick and soap ----------

# A lacquered case with a gold band and a sleeve that is open at the top, and a cap that is hollow.
static func lipstick(case: MeshInstance3D, lid: MeshInstance3D) -> void:
	var made := {CASE: "enamel", GOLD: "brass"}
	var d := _start(made)
	d.turn(Vector3.ZERO, Vector3.UP, [CASE, Vector2(0, .7), Vector2(7, .7), Vector2(7.6, 0), Vector2(8.8, 0), Vector2(9.6, .3), Vector2(10, 1.2), Vector2(10, 3),
			GOLD, Vector2(10.25, 3.3), Vector2(10.25, 4.3), Vector2(10, 4.6), CASE, Vector2(10, 30.6), Vector2(9.7, 31.4), Vector2(9.4, 31.7),
			GOLD, Vector2(10, 32), Vector2(10.5, 32.7), Vector2(10.5, 35), Vector2(10.1, 35.7), Vector2(9.4, 28), Vector2(8.8, 28), Vector2(8.5, 36.5), Vector2(8.5, 52.2), Vector2(8.8, 52.6), Vector2(8.8, 55),
			Vector2(8.5, 55.8), Vector2(7.9, 56), Vector2(7.2, 55.8), Vector2(6.8, 55), Vector2(6.7, 40), Vector2(0, 40)], 28)
	_wear(case, d.mesh_with(Drawn.paint()))
	if lid:
		d = _start(made)
		d.turn(Vector3.ZERO, Vector3.UP, [CASE, Vector2(0, 17), Vector2(8.6, 17), Vector2(8.9, 15), Vector2(9, -20), Vector2(9.2, -20.8), Vector2(9.6, -21), Vector2(10, -20.6), Vector2(10, -19),
				Vector2(10, 17.6), Vector2(9.7, 19.4), Vector2(8.9, 20.5), Vector2(7.7, 20.9), Vector2(6.9, 20.7), GOLD, Vector2(6.6, 20.4), Vector2(6, 20.6), Vector2(4, 20.9), Vector2(0, 21)], 28)
		_wear(lid, d.mesh_with(Drawn.paint()))


# The stick is cut on a slant and its edges are round. Its foot is the origin, and it is highest at -z.
static func stick() -> ArrayMesh:
	var d := _start({})
	# A row is (share of the radius, how far under the cut, how much of the cut it follows).
	var cut := func(way: float, row: Vector3) -> Vector2:
		var r := 5.8 * row.x * lerpf(1, .87, (1 + sin(way)) * .5 * row.z)
		return Vector2(r, lerpf(row.y, 15.37 + .926 * r * sin(way) - row.y, row.z))
	_wavy(d, [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 5, .4), Vector3(1, 2.6, 1), Vector3(.985, 1.1, 1), Vector3(.93, .3, 1), Vector3(.84, 0, 1), Vector3(.5, -.4, 1), Vector3(0, -.6, 1)], 24, cut)
	return d.mesh_with(null)


# Lather: two soft heaps with bubbles that grow out of them, and a few stray ones. The bars lie along x or along z.
static func lather(root: Node3D, bar: AABB) -> void:
	var d := _start({FOAM: "wax"})
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var half := bar.size * 500
	var spot := func(along: float, across: float) -> Vector3:
		var y := half.y * 2 * (1 - .42 * pow(minf(Vector2(along, across).length(), 1), 3.2)) - 1
		return Vector3(along * half.x, y, across * half.z) if half.x > half.z else Vector3(across * half.x, y, along * half.z)
	var heap_line := func(way: float, row: Vector2) -> Vector2:
		return Vector2(row.x * (1 + .1 * sin(3 * way + 1) + .05 * sin(5 * way)), row.y)
	var bubble := func(at: Vector3, r: float) -> void:
		var big := r > 4
		var line: Array = [FOAM]
		for a: float in ([-30, 0, 30, 60, 90] if big else [-30, 15, 55, 90]):
			line.push_back(Vector2(cos(deg_to_rad(a)), sin(deg_to_rad(a))) * r)
		d.turn(at, Vector3.UP, line, 14 if big else 9)
	for heap: Vector3 in [Vector3(-.34, .1, 1), Vector3(.42, -.16, .82)]:       # along, across, size
		d.frame = _at(spot.call(heap.x, heap.y), Basis.from_scale(Vector3.ONE * heap.z))
		_wavy(d, [FOAM, Vector2(13.4, -3), Vector2(14, -.4), Vector2(12.2, 2.4), Vector2(8, 4.6), Vector2(0, 5.8)], 30, heap_line)
		d.frame = _at(Vector3.ZERO)
		for i in 10:
			var way := i * 2.4                       # the angle of a sunflower: no two bubbles line up
			var far := sqrt((i + .2) / 10)
			var r := lerpf(6.4, 2.2, far) * heap.z * dice.randf_range(.85, 1.15)
			var at: Vector3 = spot.call(heap.x + cos(way) * far * .3 * heap.z, heap.y + sin(way) * far * .5 * heap.z)
			bubble.call(at + Vector3.UP * (4.6 * heap.z * (1 - far * far) + r * .1), r)
	for stray: Vector3 in [Vector3(.02, .5, 2.2), Vector3(-.78, -.2, 2.6), Vector3(.1, -.62, 1.7), Vector3(.8, .3, 2), Vector3(.05, .06, 1.6)]:
		bubble.call(spot.call(stray.x, stray.y), stray.z)
	var part := MeshInstance3D.new()
	part.set_meta(&"no_ink", true)
	root.add_child(part)
	part.position = bar.get_center() - Vector3.UP * bar.size.y * .5
	_wear(part, d.mesh_with(Drawn.paint()))


# ---------- paper ----------

# Where the lines of a tissue and of a torn sheet lie: some stand close together, for a pressed line.
const TISSUE := [0, .05, .0657, .082, .11, .2, .3, .4, .5, .6, .7, .8, .89, .918, .9343, .95, 1]
const SHEET := [0, .05, .17, .33, .475, .5, .525, .67, .83, .95, 1]


static func _spread(share: float, places: Array) -> float:
	var at := clampf(share, 0, 1) * (places.size() - 1)
	var i := mini(int(at), places.size() - 2)
	return lerpf(places[i], places[i + 1], at - i)


# A tissue that was just pulled, with a pressed line along its border. It is flat enough to lie on a table.
static func tissue() -> ArrayMesh:
	return _once("tissue", func() -> ArrayMesh:
		var d := _start({})
		var lie := func(u: float, v: float) -> Vector3:
			var x := 140 * _spread(u, TISSUE) - 70
			var y := 140 * _spread(v, TISSUE) - 70
			var z := 1.7 * sin(x * .052 + y * .021 + .6) * cos(y * .037) + .8 * sin(y * .083 - x * .04) + 1.1 * exp(-absf(x + 2) / 7) - exp(-absf(y - 3) / 7)
			z += 2.6 * pow(absf(x * y) / 4900, 4) * signf(x * y + 1)
			if absf(maxf(absf(x), absf(y)) - 60.8) < .1:
				z -= .9
			return Vector3(x + 1.6 * sin(y * .07 + 1), y + 1.6 * sin(x * .06 + 2), z)
		_sheet(d, 16, 16, .5, Color.WHITE, lie)
		return d.mesh_with(null))


# The paper that hangs from a roll, from its upper end down (+y). The behaviour stretches it to its length, so it is drawn
# in shares. Its front is flush with the roll. `front`: 1 where the room is on the +z side.
static func strip(part: MeshInstance3D, wide: float, front: float) -> void:
	var hang := func(u: float, v: float) -> Vector3:
		return Vector3((u - .5) * wide * 1000, (v - .5) * 50, front * (_bow(u) * smoothstep(0, .7, v) - 2.2))
	part.mesh = _shares(Vector3(wide * 1000, 50, 2), 12, 6, .6, hang)
	part.set_meta(&"no_ink", true)
	Stuff.whole(part, "paper")
	if wide < .2:
		_torn(wide)                # ready before the first tear


static func _bow(u: float) -> float:
	return 1.4 * pow(absf(2 * u - 1), 4) + .35 * sin(u * 17)


# The last few millimetres of the strip keep their size: torn along the holes, and curled.
static func hem(tail: Node3D, paint: Material, wide: float, front: float) -> void:
	var d := _start({})
	var teeth := mini(roundi(wide * 1000 / 5), 34)
	var curl := func(u: float, v: float) -> Vector3:
		var tooth := absf(fposmod(u * teeth, 1.0) - .5) * 2.4 * smoothstep(.5, 1, v)
		return Vector3((u - .5) * wide * 1000, v * 9 - tooth, front * (_bow(u) - 2.2 + 3 * v * v))
	_sheet(d, teeth * 2, 2, .6, Color.WHITE, curl)
	var part := MeshInstance3D.new()
	part.mesh = d.mesh_with(null)
	part.material_override = paint
	part.set_meta(&"no_ink", true)
	tail.add_child(part)
	Stuff.whole(part, "paper")


# A piece torn from a narrow roll. All pieces share one drawing, stretched to their length.
static func torn(part: MeshInstance3D, size: Vector3) -> void:
	part.mesh = _torn(size.x)
	part.scale.y = size.y
	part.set_meta(&"no_ink", true)
	Stuff.whole(part, "paper")


static func _torn(wide: float) -> ArrayMesh:
	return _once("torn %.3f" % wide, func() -> ArrayMesh:
		var teeth := roundi(wide * 1000 / 6)
		var wave := func(u: float, v: float) -> Vector3:
			v = _spread(v, SHEET)
			var tooth := absf(fposmod(u * teeth, 1.0) - .5) * 2.4
			var z := 1.7 * sin(v * 7.4 + u * 1.6) * (.7 + .3 * cos(u * 5)) + .5 * _bow(u)
			if absf(v - .5) < .004:                 # the holes to the next sheet
				z -= .8
			return Vector3((u - .5) * wide * 1000 + .8 * sin(v * 9), (v - .5) * (168 - 2 * tooth), z)
		return _shares(Vector3(1000, 168, 1000), teeth * 2, 10, .6, wave))


# ---------- how it is drawn ----------

static func _start(made: Dictionary) -> Drawn:
	var d := Drawn.new()
	d.frame = _at(Vector3.ZERO)
	d.made = made
	return d


static func _at(middle: Vector3, turned := Basis.IDENTITY) -> Transform3D:
	return Transform3D(turned * .001, middle * .001)


static func _once(key: String, draw: Callable) -> ArrayMesh:
	if not _kept.has(key):
		_kept[key] = draw.call()
	return _kept[key]


# The house puts the light of a room only into paints that the parts wear themselves. So each shape has a copy of its own.
static func _wear(part: MeshInstance3D, mesh: ArrayMesh) -> void:
	if not mesh.has_meta(&"paint"):
		var paint := Drawn.paint().duplicate() as StandardMaterial3D
		paint.remove_meta(&"stuff")
		mesh.set_meta(&"paint", paint)
	for i in part.get_surface_override_material_count():
		part.set_surface_override_material(i, null)
	part.mesh = mesh
	part.material_override = null
	part.set_surface_override_material(0, mesh.get_meta(&"paint"))
	Stuff.show(part, 0)
	for child in part.get_children():          # with ink on, the new shape gives the outline
		if child is MeshInstance3D and child.name.begins_with("Ink"):
			child.mesh = mesh
		elif child is MeshInstance3D and child.name.begins_with("Lines"):
			child.mesh = ArrayMesh.new()


# A smooth line through all the points.
static func _flow(points: Array, steps: int) -> Array:
	return _in_plane(Drawn.flow(points.map(func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, 0)), steps))


static func _in_plane(path: PackedVector3Array) -> Array:
	return Array(path).map(func(p: Vector3) -> Vector2: return Vector2(p.x, p.y))


# The left side of an outline whose right side is given from the foot to the top.
static func _mirrored(side: Array) -> Array:
	var other := side.map(func(p: Vector2) -> Vector2: return Vector2(-p.x, p.y))
	other.reverse()
	return other


static func _circle(middle: Vector2, half: Vector2, sides: int) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in sides:
		line.push_back(middle + Vector2.from_angle(TAU * i / sides) * half)
	return line


# Four long rays, as light on something new.
static func _star(size: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in 16:
		line.push_back(Vector2.from_angle(TAU * i / 16) * size * float([1.0, .42, .27, .42][i % 4]))
	return line


# An outline moved inwards by so much.
static func _inset(line: PackedVector2Array, by: float) -> PackedVector2Array:
	return Geometry2D.offset_polygon(line, -by, Geometry2D.JOIN_MITER)[0] if by else line


# The directions from `hub` to these points, all the way around.
static func _ways(line: PackedVector2Array, hub: Vector2) -> Array[float]:
	var ways: Array[float] = []
	for p in line:
		var way := (p - hub).angle()
		if ways.all(func(w: float) -> bool: return absf(w - way) > .012):
			ways.push_back(way)
	ways.sort()
	return ways


# Where the lines from `hub` in these directions leave an outline.
static func _meet(line: PackedVector2Array, hub: Vector2, ways: Array[float]) -> PackedVector2Array:
	var out := PackedVector2Array()
	for way in ways:
		var on := Vector2.from_angle(way)
		var far := 0.0
		for i in line.size():
			var a := line[i - 1] - hub
			var along := line[i] - line[i - 1]
			var turn := on.cross(along)
			if absf(turn) > 1e-6:
				var share := a.cross(on) / turn
				if share > -.0001 and share < 1.0001:
					far = maxf(far, a.cross(along) / turn)
		out.push_back(hub + on * far)
	return out


# Rings of one flat outline each, [outline, height], from the back to the front. A Color changes the paint from there on.
static func _loops(d: Drawn, rows: Array, grain := Vector3.RIGHT) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	for row: Variant in rows:
		if row is Color:
			tint = row
			continue
		var ring := PackedVector3Array()
		for p: Vector2 in row[0]:
			ring.push_back(Vector3(p.x, p.y, row[1]))
		rings.push_back(ring)
		tints.push_back(tint)
	d.skin(rings, tints, grain)


# A board with soft edges. Every point of its outline can be seen from `hub`.
static func _board(d: Drawn, line: PackedVector2Array, hub: Vector2, thick: float, tint: Color) -> void:
	var ways := _ways(line, hub)
	var o := func(inset: float) -> PackedVector2Array: return _meet(_inset(line, inset), hub, ways)
	var point := PackedVector2Array()
	point.resize(ways.size())
	point.fill(hub)
	var h := thick * .5
	_loops(d, [tint, [point, -h], [o.call(.7), -h], [o.call(0), .7 - h], [o.call(0), h - .7], [o.call(.7), h], [point, h]])


# A turned body that is not quite round: `shape` answers (radius, height) for an angle and a row. A Color changes the paint.
# `sides`: how many equal steps around, or the angles themselves.
static func _wavy(d: Drawn, rows: Array, sides: Variant, shape: Callable) -> void:
	var ways: Array = sides if sides is Array else range(sides).map(func(i: int) -> float: return TAU * i / sides)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	for row: Variant in rows:
		if row is Color:
			tint = row
			continue
		var ring := PackedVector3Array()
		for way: float in ways:
			var p: Vector2 = shape.call(way, row)
			ring.push_back(Vector3(cos(way) * p.x, p.y, -sin(way) * p.x))
		rings.push_back(ring)
		tints.push_back(tint)
	d.skin(rings, tints, Vector3.UP)


# A flat shape laid around a can of this radius, at an angle and a height. The edge of a big round one follows the 32 sides
# of the can, or it would look uneven from above.
static func _patch(d: Drawn, line: PackedVector2Array, r: float, way: float, y: float, tint: Color) -> void:
	const HALF := PI / 32
	var follows := line.size() > 30
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var middle := Vector2.ZERO
	for p in line:
		middle += p / line.size()
	for step: Vector2 in [Vector2(1, -.1), Vector2(.985, .2), Vector2(.66, .3), Vector2(.33, .3), Vector2(0, .3)]:
		var ring := PackedVector3Array()
		for p in line:
			var q := middle.lerp(p, step.x)
			var a := way + q.x / r
			var out := step.y + (r * cos(HALF) / cos(fposmod(a, 2 * HALF) - HALF) if follows and step.x > .9 else r)
			ring.push_back(Vector3(cos(a) * out, y + q.y, -sin(a) * out))
		rings.push_back(ring)
		tints.push_back(tint)
	d.skin(rings, tints)


# A thin sheet with two sides and an edge. `place` says where the point (u, v) of it lies, both from 0 to 1.
static func _sheet(d: Drawn, across: int, along: int, thick: float, tint: Color, place: Callable) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for row in range(-1, along + 2):
		var v := clampf(float(row) / along, 0, 1)
		var half := thick * .5 if row >= 0 and row <= along else 0.0      # it closes at both ends
		var front := PackedVector3Array()
		var back := PackedVector3Array()
		for i in across + 1:
			var u := float(i) / across
			var p: Vector3 = place.call(u, v)
			var right: Vector3 = place.call(minf(u + .01, 1), v) - place.call(maxf(u - .01, 0), v)
			var on: Vector3 = place.call(u, minf(v + .01, 1)) - place.call(u, maxf(v - .01, 0))
			var out := right.cross(on).normalized() * half
			front.push_back(p + out)
			back.push_back(p - out)
		back.reverse()
		rings.push_back(front + back)
		tints.push_back(tint)
	d.skin(rings, tints)


# A sheet drawn at its usual size and kept as shares of that size, for a part that is stretched.
static func _shares(size: Vector3, across: int, along: int, thick: float, place: Callable) -> ArrayMesh:
	var d := _start({})
	_sheet(d, across, along, thick, Color.WHITE, place)
	for i in d._points.size():
		d._points[i] /= size * .001
		d._normals[i] = (d._normals[i] * size).normalized()
	return d.mesh_with(null)
