extends Node3D
## Snow with a shape of its own: the banks a plough leaves along the kerbs, and icicles under the
## gutters. Both are laid out once at boot and grow in the vertex shader with the depth of the snow.

const Home := preload("res://town/home/home.gd")
const Grammar := preload("res://town/exteriors/grammar.gd")
const Drains := preload("res://town/runoff/drains.gd")
const PIECE := 3.0         # metres of bank in one copy
const OFF := 3.32          # middle of the bank from the centre line: over the pan and the kerb
const CORNER := 7.4        # keep crossings clear
const CLUSTER := 1.5       # metres of gutter one bunch of icicles hangs from
# The opening looks along the kerb from here at the height of a hubcap (opening/drive.gd, _steering). A bank
# would swallow the camera, so the plough leaves this stretch open.
const LOW_SHOT := Rect2(82.0, 11.5, 6.0, 4.0)

var paint := ShaderMaterial.new()


func setup(town: Node) -> void:
	name = "Snow banks"
	paint.shader = preload("res://town/weather/banks.gdshader")
	hide()
	var land: RefCounted = town.terrain
	var gaps := _drives(town.lots, land.midblock)
	# The street crew keeps the storm drains clear, or the thaw would have nowhere to go.
	for inlet: RefCounted in Drains.of(land, town.lots).inlets:
		gaps.append(Rect2(inlet.at, Vector2.ZERO).grow(Drains.APRON - .2))
	gaps.append(LOW_SHOT)
	var bank := _bank()
	for j in land.zs.size():
		_line(bank, land, true, land.zs[j], land.xs[0], land.xs[-1], land.xs, gaps)
	for i in land.xs.size():
		_line(bank, land, false, land.xs[i], land.zs[0], land.zs[-1], land.zs, gaps)
	_corners(bank, land)
	_icicles(town.lots)


func show_snow(depth: float) -> void:
	visible = depth > .3    # a dusting is not worth ploughing


# Rectangles of kerb the plough has to leave open.
func _drives(lots: Array, zebras: PackedVector2Array) -> Array[Rect2]:
	# 742 shovels its own drive (drive_snow.gd).
	var open: Array[Rect2] = [Rect2(Home.DRIVE.x, 10.0, Home.DRIVE.y - Home.DRIVE.x, 7.0)]
	for zebra in zebras:
		open.append(Rect2(zebra.x - 2.4, zebra.y - 5.0, 4.8, 10.0))
	for lot: Dictionary in lots:
		if Grammar.GARAGES.has(lot.kind):
			var garage: Rect2 = Grammar.GARAGES[lot.kind]
			open.append(Rect2(lot.entry.x + garage.get_center().x - 1.7, lot.street - 5.0, 3.4, 5.0))
	return open


func _line(mesh: Mesh, land: RefCounted, east: bool, line: float, from: float, to: float,
		crossings: PackedFloat32Array, gaps: Array[Rect2]) -> void:
	var spots: Array[Transform3D] = []
	var ends: Array[Color] = []
	var lines: PackedFloat32Array = land.zs if east else land.xs
	for side: float in [-1.0, 1.0]:
		# On the edge of town the far kerb goes straight past a side street, and stands between its two ramps.
		var far := line == (lines[0] if side < 0.0 else lines[-1])
		var at := from
		var fresh := true
		while at < to:
			var mid := at + PIECE * .5
			var shut := true
			for crossing in crossings:
				var off := absf(mid - crossing)
				shut = shut and (off > CORNER + PIECE * .5
						or far and crossing != from and crossing != to and off + PIECE * .5 < land.DROPPED[0])
			var a := Vector3(at, 0, line + side * OFF) if east else Vector3(line + side * OFF, 0, at)
			var b := a + (Vector3(PIECE, 0, 0) if east else Vector3(0, 0, PIECE))
			var middle := (a + b) * .5
			for gap in gaps:
				shut = shut and not gap.grow(PIECE * .4).has_point(Vector2(middle.x, middle.z))
			if shut:
				a.y = land.G + land.ground(a.x, a.z)
				b.y = land.G + land.ground(b.x, b.z)
				# Local x runs along the kerb and slopes with it. Local +z faces the walk.
				var out := (Vector3.BACK if east else Vector3.RIGHT) * side
				spots.append(Transform3D(Basis(b - a, Vector3.UP, out), (a + b) * .5))
				ends.append(Color(1.0 if fresh else 0.0, 0, 0))
			elif not ends.is_empty() and not fresh:
				ends[-1].g = 1.0
			fresh = not shut
			at += PIECE
		if not ends.is_empty():
			ends[-1].g = 1.0
	_scatter("Bank %s %d" % ["avenue" if east else "street", roundi(line)], mesh, spots, ends, 0.0)


# The blade swings round a corner and leaves a low heap on the nose, between the two ramps.
# Round a corner of the town there are no ramps, and the bank follows the whole curve.
func _corners(mesh: Mesh, land: RefCounted) -> void:
	var spots: Array[Transform3D] = []
	var ends: Array[Color] = []
	for turn: RefCounted in land.turns:
		var r: float = land.TURN + land.KERB - OFF if turn.block else OFF
		var pieces := 1 if turn.block else 5
		var half: float = .36 if turn.block else PI / 20.0
		for k in pieces:
			var angle := PI / 4.0 + (k - (pieces - 1) * .5) * half * 2.0
			var spot: Vector2 = turn.spot(r, angle)
			var at := Vector3(spot.x, land.G + land.ground(spot.x, spot.y), spot.y)
			var out: Vector2 = turn.way * Vector2(cos(angle), sin(angle))      # to the walk
			var along := Vector3(-out.y, 0, out.x) * 2.0 * r * tan(half)
			spots.append(Transform3D(Basis(along, Vector3.UP * (.62 if turn.block else 1.0), Vector3(out.x, 0, out.y)), at))
			# Blue bends the copy: it is shorter on the inside of the curve.
			ends.append(Color(1.0 if k == 0 else 0.0, 1.0 if k == pieces - 1 else 0.0, -1.0 / r if turn.block else 1.0 / r))
	_scatter("Bank corners", mesh, spots, ends, 0.0)


func _scatter(label: String, mesh: Mesh, spots: Array[Transform3D], custom: Array[Color], reach: float) -> void:
	if spots.is_empty():
		return
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_custom_data = true
	copies.mesh = mesh
	copies.instance_count = spots.size()
	for i in spots.size():
		copies.set_instance_transform(i, spots[i])
		copies.set_instance_custom_data(i, custom[i])
	var part := MultiMeshInstance3D.new()
	part.name = label
	part.multimesh = copies
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if reach > 0.0:
		part.visibility_range_end = reach + copies.get_aabb().size.length() * .5
	part.set_meta(&"no_ink", true)
	add_child(part)


# Steep towards the road, where the blade passed, with a long foot that runs out over the walk.
func _bank() -> ArrayMesh:
	const ALONG := 6
	const ROUND := [Vector2(-.56, 0), Vector2(-.50, .40), Vector2(-.36, .78), Vector2(-.12, .99),
			Vector2(.14, .92), Vector2(.36, .62), Vector2(.58, .32), Vector2(.84, .11), Vector2(1.15, 0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ALONG + 1:
		for k in ROUND.size():
			var p: Vector2 = ROUND[k]
			var before: Vector2 = ROUND[maxi(k - 1, 0)]
			var after: Vector2 = ROUND[mini(k + 1, ROUND.size() - 1)]
			var turn := (after - before).normalized()
			st.set_normal(Vector3(0, turn.x, -turn.y))
			st.set_uv2(Vector2(0, 0))
			st.add_vertex(Vector3(float(i) / ALONG - .5, p.y, p.x))
	var row: int = ROUND.size()
	for i in ALONG:
		for k in row - 1:
			var a := i * row + k
			for n in [a, a + row, a + 1, a + 1, a + row, a + row + 1]:
				st.add_index(n)
	return st.commit()


func _icicles(lots: Array) -> void:
	var bunch := _bunch()
	var blocks := hangs(lots)
	for block: String in blocks:
		_scatter("Icicles " + block, bunch, blocks[block][0], blocks[block][1], 62.0)


# Where the bunches hang, block by block: their places and the numbers for the shader.
static func hangs(lots: Array) -> Dictionary:
	var blocks := {}
	for lot: Dictionary in lots:
		if lot.id == "home" or lot.kind in Grammar.BARE_FRONTS:
			continue
		# exteriors.gd hangs a gutter this wide along the front and the back of every roof.
		var rect: Rect2 = lot.rect
		var home: bool = lot.kind in Grammar.HOMES
		var high: float = lot.floor + (5.4 if lot.kind == "flanders" else float(lot.height)) - .085
		var half: float = rect.get_center().x - lot.outlet.x + .4
		var out: float = absf(lot.outlet.z - rect.get_center().y) + (Grammar.EAVE - .165 if home else 0.0)
		var side := 1.0 if lot.front == "south" else -1.0
		if not blocks.has(lot.block):
			blocks[lot.block] = [[] as Array[Transform3D], [] as Array[Color]]
		var n := floori(absf(half) * 2.0 / CLUSTER)
		for i in n:
			var key := hash(Vector2i(roundi(rect.position.x * 10.0) + i * 977, roundi(rect.position.y * 10.0)))
			if key % 100 > 62:
				continue
			var x := rect.get_center().x + (i - (n - 1) * .5) * CLUSTER
			var turn := Basis(Vector3.UP, PI if key & 128 else 0.0).scaled(Vector3(1, .6 + .7 * ((key >> 8) % 100) / 100.0, 1))
			blocks[lot.block][0].append(Transform3D(turn, Vector3(x, high, rect.get_center().y + side * out)))
			blocks[lot.block][1].append(Color(0, 0, 0))
	return blocks


# Five-sided cones, thick and thin, hanging from y = 0. UV2.x marks them as ice.
func _bunch() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv2(Vector2(1, 0))
	const LONG := [.16, .34, .11, .22, .47, .19, .09, .29, .14, .38, .12]
	for i in LONG.size():
		var x: float = (i - (LONG.size() - 1) * .5) * .125 + .03 * sin(i * 2.4)
		var tall: float = LONG[i]
		var r := .014 + .052 * tall
		for k in 5:
			var a := Vector3(cos(TAU * k / 5.0), 0, sin(TAU * k / 5.0))
			var b := Vector3(cos(TAU * (k + 1) / 5.0), 0, sin(TAU * (k + 1) / 5.0))
			st.set_normal((a + b).normalized())
			st.add_vertex(Vector3(x, 0, 0) + a * r)
			st.add_vertex(Vector3(x, -tall, 0))
			st.add_vertex(Vector3(x, 0, 0) + b * r)
	return st.commit()
