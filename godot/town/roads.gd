# Pavement is drawn in batches. The single slab under the roads and the
# walkable rooms share a grade, so a tire cannot catch a seam at a crossing.
extends Node3D

const Batch = preload("res://town/exteriors/batch.gd")
const Grammar = preload("res://town/exteriors/grammar.gd")
const Drains = preload("res://town/runoff/drains.gd")
const Ironwork = preload("res://town/runoff/ironwork.gd")
const G: float = -0.34

# Surface elevations above the common grade G, partitioned so horizontal
# surfaces sit edge-to-edge instead of stacking coplanar layers.
const SKIRT_LOW: float = -0.010
const GRASS_RISE: float = -0.006
const ROAD_RISE: float = 0.007
const RAMP_CURB_RISE: float = 0.012     # level with the walk, or daylight shows under the edge of it
const WALK_RISE: float = 0.012
const PLAZA_RISE: float = 0.0132
const CURB_RISE: float = 0.018
const KERB_FOOT: float = -0.010   # below the gutter, so no daylight shows where the two meet
# The asphalt stops here on each side. The rest of the way to the kerb is the concrete gutter.
const LANE: float = 3.05
const PAN: Color = Color("#9d99a5")
const PAN_JOINT: Color = Color("#75717e")

const ASPHALT: Color = Color("#63668b")   # looks the same as the street at 742, across the join
const PATCH_DARK: Color = Color("#5a5c73")
const PATCH_LIGHT: Color = Color("#73758d")
const TAR_SEAM: Color = Color("#47485b")
# Alpha < 0.75 flags thermoplastic road paint in asphalt.gdshader while remaining opaque.
const ROAD_YELLOW: Color = Color(1.0, 0.7922, 0.3490, 0.5)
const ROAD_WHITE: Color = Color(1.0, 0.9490, 0.7843, 0.5)

const PATH: Color = Color("#b1a49e")
const WALK_JOINT: Color = Color("#8f8481")
const RAMP_TINT: Color = Color("#c2b4a4")
const CURB: Color = Color("#bcb8bc")
const CURB_SIDE: Color = Color("#908c94")
const GRASS: Color = Color("#6bad5bd9")  # opaque turf tag in outdoors.gdshader
const PALE: Color = Color("#fff2c8")
const INK: Color = Color("#322842")
const PAINT: Color = Color("#ffca59")
const COLLAR_CONCRETE: Color = Color("#9e99a2")
const IRON_DARK: Color = Color("#373547")
const IRON_MID: Color = Color("#4e5164")
const IRON_HI: Color = Color("#686c80")
const BRASS_MID: Color = Color("#dca43d")
const BRASS_DARK: Color = Color("#8d6522")

var _road: Batch = Batch.new()
var _marks: Batch = Batch.new()
var _prop: Batch = Batch.new()
var _solid: StaticBody3D = StaticBody3D.new()
var _plan: RefCounted                # where the gutters run and the storm inlets stand
var _inlets: Dictionary = {}         # by kerb: how far along it, and whether it is number 742's own (z)
var _lots: Array
var _drives: Array[Vector2] = []     # where a drive crosses the pavement: west and east edge
var _forecourts: Array[Rect2] = []
var _grass_holes: Array[Rect2] = []


func setup(app: Node, roads: Dictionary, plan: Array) -> void:
	# Everything is laid out on the flat. The land bends it on the way into the mesh.
	var lots: Array = app.terrain.flat_lots(plan)
	for batch: Batch in [_road, _marks, _prop]:
		batch.land = app.terrain
	_road.streets = true
	_marks.streets = true
	_plan = Drains.of(app.terrain, plan)
	for inlet in _plan.inlets:
		var level: bool = inlet.along.y == 0.0
		var at: Vector2 = inlet.at if level else Vector2(inlet.at.y, inlet.at.x)
		var key: Vector2i = _kerb_key(level, at.y)
		if not _inlets.has(key):
			_inlets[key] = []
		_inlets[key].append(Vector3(at.x, 0.0, 1.0 if inlet.home else 0.0))
	_lots = plan
	_solid.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	_solid.collision_mask = 0
	_solid.name = "Street walls"
	add_child(_solid)

	var xs_raw: Array = roads["xs"] as Array
	var zs_raw: Array = roads["zs"] as Array
	var streets_raw: Array = roads["streets"] as Array
	var avenues_raw: Array = roads["avenues"] as Array
	var xs: PackedFloat32Array = PackedFloat32Array()
	var zs: PackedFloat32Array = PackedFloat32Array()
	for v: Variant in xs_raw:
		xs.push_back(float(v))
	for v: Variant in zs_raw:
		zs.push_back(float(v))

	_forecourts = [
		Rect2(-14.1, 85.0, 41.4, 4.10),
		Rect2(91.35, 4.0, 17.15, 7.08),
	]
	_drives.clear()
	_grass_holes.clear()
	# Exclude 742 Evergreen Terrace's built front and back yard ground meshes,
	# commercial forecourts, and thin parking/playground pads owned by sibling modules.
	_grass_holes.append(Rect2(-2.5, -18.0, 19.5, 32.48))
	if roads.has("stairwell"):
		_grass_holes.append(roads.stairwell)
		var roof: Rect2 = roads.shelter_roof
		var centre := roof.get_center()
		_block(Vector3(centre.x, G - roads.roof_depth * .5, centre.y),
				Vector3(roof.size.x, roads.roof_depth, roof.size.y))
	for fc: Rect2 in _forecourts:
		_grass_holes.append(fc)
	_grass_holes.append(Rect2(162.13, 156.0, 10.44, 7.93))
	_grass_holes.append(Rect2(183.93, 156.0, 7.74, 5.07))
	_grass_holes.append(Rect2(81.84, 5.965, 5.36, 2.61))
	_grass_holes.append(Rect2(76.08, -40.99, 8.34, 5.65))
	# The pedestrian lane aligns the two shop windows with the school gates.
	var promenade := Rect2(-132.7,22.88,9.37,21.07)
	_grass_holes.append(promenade)
	_paving(-132.7,-123.33,22.88,43.95,[])
	var parking := Rect2(90.68,23.08,9.48,8.9)
	_grass_holes.append(parking)
	_paving(90.68,100.16,23.08,31.98,[])
	# The grating by the bookshop sits in a paved lane on the west side.
	_grass_holes.append(Rect2(-16.099,74.,2.099,11.))
	_paving(-16.099,-14.001,74.,84.999,[])
	_grass_holes.append(Rect2(-144.0, -33.5, 12.0, 17.0))
	_grass_holes.append(Rect2(-124.0, -33.5, 12.0, 17.0))

	var forecourt_holes_0: Array[Rect2] = []
	var forecourt_holes_1: Array[Rect2] = []

	for lot_val: Variant in lots:
		var lot: Dictionary = lot_val as Dictionary
		var lot_id: String = String(lot["id"])
		var r: Rect2 = lot["rect"] as Rect2
		var is_special: bool = bool(lot["special"])
		var lot_h: float = float(lot["height"])
		if lot_id in ["school", "row-03", "E3-s2"]:
			preload("res://town/opening/bounds.gd").new().install(self, lot)
		elif not is_special:
			_block(Vector3(r.get_center().x, G + lot_h * 0.5, r.get_center().y),
					Vector3(r.size.x, lot_h, r.size.y))
		if is_special:
			_grass_holes.append(r)
		# Portico posts, the bookseller's fence, and two rows of heavy tubs.
		if lot_id == "B3-n2":
			for p: Vector2 in [Vector2(-1.95,1.14), Vector2(3.93,1.14),
					Vector2(-6.71,-7.52), Vector2(-6.71,-1.64)]:
				_block(lot.entry + Vector3(-p.x,1.25,-p.y), Vector3(.28,2.5,.28))
		elif lot_id == "B3-n3":
			for p: Vector2 in [Vector2(-5.56,.72), Vector2(5.56,.72),
					Vector2(7.31,-1.03), Vector2(7.31,-11.97)]:
				_block(lot.entry + Vector3(-p.x,.31,-p.y), Vector3(.58,.62,.58))
				_block(lot.entry + Vector3(-p.x,1.30,-p.y), Vector3(.19,1.36,.19))
		elif lot_id == "E3-n2":
			_block(lot.entry + Vector3(-5.05,1.55,-5.54),Vector3(7.7,3.1,2.28))
			_block(lot.entry + Vector3(3.76,1.095,-3.62),Vector3(3.16,2.19,.20))
			for k in 8:
				_block(lot.entry + Vector3((k-3.5)*17.96/7.,1.412,-.843),Vector3(.14,2.824,.14))
		elif lot_id == "row-15":
			_block(Vector3(-5.045,G+.85,84.77), Vector3(1.9,1.7,.16))
		elif lot["kind"] in Grammar.HOMES:
			# The porch posts that exteriors.gd and neighbors.gd draw.
			var post: float = Grammar.POST
			var ahead: float = 1.0 if lot["front"] == "south" else -1.0
			for x: float in Grammar.porch_posts(lot["kind"]):
				_block(lot.entry + Vector3(x, Grammar.PORCH_UNDER * 0.5, ahead * (_porch_edge(lot) - post * 0.5)),
						Vector3(post, Grammar.PORCH_UNDER, post))
		if Grammar.GARAGES.has(lot["kind"]):
			var garage: Rect2 = Grammar.GARAGES[lot["kind"]]
			var drive := Rect2(lot.entry.x + garage.get_center().x - Grammar.DRIVE * 0.5,
					lot.entry.z + Grammar.FACE + garage.end.y, Grammar.DRIVE, 0.0)
			drive.end.y = float(lot["street"]) - 5.90
			_drives.append(Vector2(drive.position.x, drive.end.x))
			_grass_holes.append(drive)
			_entry_walk(drive.get_center().x, drive.position.y, drive.end.y, Grammar.DRIVE, [])

	for i: int in range(xs.size()):
		for j: int in range(zs.size()):
			var x: float = xs[i]
			var z: float = zs[j]
			_intersection(i, j, xs, zs)
			if j < zs.size() - 1:
				_stretch(x, z, zs[j + 1] - z, false, i, j)
			if i < xs.size() - 1:
				_stretch(z, x, xs[i + 1] - x, true, i, j)
			if i > 0 and j > 0 and i < xs.size() - 1 and j < zs.size() - 1:
				_street_sign(x + 5.5, z + 5.5, String(streets_raw[i]), String(avenues_raw[j]))

	for lot_val: Variant in lots:
		var lot: Dictionary = lot_val as Dictionary
		var lot_id: String = String(lot["id"])
		if lot_id == "home" or lot_id == "plant-office":
			continue
		var a: Vector3 = lot["entry"] as Vector3
		var is_special: bool = bool(lot["special"])
		var street_z: float = float(lot["street"])
		var dir_to_street: float = signf(street_z - a.z)
		var end_z: float = street_z - dir_to_street * 5.90
		var start_z: float = a.z + dir_to_street * (0.065 if is_special else 0.005)
		if lot_id == "E3-n2":
			start_z = 23.08
		if lot_id == "C3-s2":
			start_z = 84.9 # The four park paths cover the rest of this walk.
		var home: bool = lot["kind"] in Grammar.HOMES
		var width: float = 2.80 if is_special and not home else Grammar.WALK
		var mid_pt: Vector2 = Vector2(a.x, (start_z + end_z) * 0.5)
		var in_plaza: bool = _forecourts[0].has_point(mid_pt) or _forecourts[1].has_point(mid_pt)
		var cover_holes: Array[Rect2] = []
		if is_special and not home:
			var cx: float = a.x - 1.18
			var cz: float = a.z + 1.20
			var c_rect: Rect2 = Rect2(cx - 0.19, cz - 0.135, 0.38, 0.27)
			if _forecourts[0].intersects(c_rect):
				forecourt_holes_0.append(c_rect)
				_service_cover(cx, cz, PLAZA_RISE)
			elif _forecourts[1].intersects(c_rect):
				forecourt_holes_1.append(c_rect)
				_service_cover(cx, cz, PLAZA_RISE)
			else:
				cover_holes.append(c_rect)
				_service_cover(cx, cz, WALK_RISE)
		if home:
			# One slab under the porch, wide enough for the posts to stand on. The walk starts at its edge.
			var edge_z: float = a.z + dir_to_street * (_porch_edge(lot) + 0.07)
			var posts: Array = Grammar.porch_posts(lot["kind"])
			var pad := Rect2(a.x + posts[0] - 0.10, minf(start_z, edge_z), posts[1] - posts[0] + 0.20,
					absf(edge_z - start_z))
			_grass_holes.append(pad)
			_slab(_marks, pad.position.x, pad.position.y, pad.end.x, pad.end.y, SKIRT_LOW, WALK_RISE,
					_concrete_tint(roundi(a.x), roundi(a.z), 71), CURB_SIDE, 14 if dir_to_street > 0.0 else 13)
			start_z = edge_z
		if not in_plaza and absf(end_z - start_z) > 0.08:
			var wz0: float = minf(start_z, end_z)
			var wz1: float = maxf(start_z, end_z)
			var w_rect: Rect2 = Rect2(a.x - width * 0.5, wz0, width, wz1 - wz0)
			_grass_holes.append(w_rect)
			_entry_walk(a.x, wz0, wz1, width, cover_holes)

	# School north playground path, stopped short of the interior threshold at z = -10.0.
	var school_walk: Rect2 = Rect2(-128.0 - 1.375, -22.0, 2.75, 11.94)
	_grass_holes.append(school_walk)
	_entry_walk(-128.0, -22.0, -10.06, 2.75, [])
	# From the commons' yard doors to the corner of the nearer play pad.
	_grass_holes.append(Rect2(-109.255, -21.4, 2.75, 7.14))
	_entry_walk(-107.88, -21.4, -14.26, 2.75, [])
	_grass_holes.append(Rect2(-112.0, -21.4, 2.745, 2.75))
	_slab(_marks, -112.0, -21.4, -109.255, -18.65, SKIRT_LOW, WALK_RISE,
			_concrete_tint(-111, -20, 71), CURB_SIDE, 3)

	# Non-overlapping connectors between perimeter sidewalks and the three park path networks.
	_park_connectors()

	# Commercial premises open onto a single-layer tessellated forecourt notched around drains.
	_paving(-14.1, 27.3, 85.0, 89.10, forecourt_holes_0)
	_paving(91.35, 108.5, 4.0, 11.08, forecourt_holes_1)

	# The market path meets the pavement along the three booth windows.
	_grass_holes.append(Rect2(-5.99, 70.0, 8.12, 15.0))
	_paving(-5.99, 2.13, 70.0, 85.0, [])
	_build_disjoint_grass(xs, zs)

	# Fill the shoulders on either side of the narrower restroom wing.
	for x_wing: float in [2.75, 9.25]:
		_block(Vector3(x_wing, G + 1.4, 72.81), Vector3(1.1, 2.8, 5.18))
	for x_tow: float in [166.0, 197.0]:
		var tower: CylinderShape3D = CylinderShape3D.new()
		tower.radius = 8.45
		tower.height = 36.6
		_shape(tower, Vector3(x_tow, G + tower.height * 0.5, 105.0))
	app.terrain.lift_children(_solid)
	for x_lim: float in [-254.0, 314.0]:
		_block(Vector3(x_lim, 4.0, 89.0), Vector3(0.3, 15.0, 506.0))
	for z_lim: float in [-164.0, 342.0]:
		_block(Vector3(30.0, 4.0, z_lim), Vector3(568.0, 15.0, 0.3))

	# The two ground surfaces span the town. Receive shadows without
	# drawing the entire street grid into every indoor light's shadow map.
	_road.bake(self, "Street surface", app.landscape.asphalt, 0.0, false)
	_marks.bake(self, "Walking paths", app.landscape.outdoors, 0.0, false)
	_prop.bake(self, "Street signs", app.landscape.outdoors, 0.0)
	Ironwork.new().build(self, _plan, app.landscape.outdoors)
	_road = null
	_marks = null
	_prop = null
	_drives.clear()
	_grass_holes.clear()


func _hash_u32(a: int, b: int, salt: int) -> int:
	var h: int = (a * 374761393 + b * 668265263 + salt * 1442695041) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return h ^ (h >> 16)


func _concrete_tint(ix: int, iz: int, salt: int, base: Color = PATH) -> Color:
	var h: int = _hash_u32(ix, iz, salt)
	if h % 13 == 0:
		return base.lightened(0.042)
	var step_idx: int = (h % 7) - 3
	var delta: float = float(step_idx) * 0.011
	return Color(
		clampf(base.r + delta * 1.06, 0.0, 1.0),
		clampf(base.g + delta * 0.98, 0.0, 1.0),
		clampf(base.b + delta * 0.88, 0.0, 1.0),
		1.0
	)


func _cut_1d(a0: float, a1: float, cuts: Array[Vector2]) -> Array[Vector2]:
	var spans: Array[Vector2] = [Vector2(a0, a1)]
	for c: Vector2 in cuts:
		var next: Array[Vector2] = []
		for s: Vector2 in spans:
			if c.y <= s.x + 0.0005 or c.x >= s.y - 0.0005:
				next.append(s)
				continue
			if c.x > s.x + 0.0005:
				next.append(Vector2(s.x, c.x))
			if c.y < s.y - 0.0005:
				next.append(Vector2(c.y, s.y))
		spans = next
	return spans


func _cut_rects(base: Rect2, holes: Array[Rect2]) -> Array[Rect2]:
	var pieces: Array[Rect2] = [base]
	for h: Rect2 in holes:
		var hx0: float = h.position.x
		var hz0: float = h.position.y
		var hx1: float = h.end.x
		var hz1: float = h.end.y
		var next: Array[Rect2] = []
		for p: Rect2 in pieces:
			var px0: float = p.position.x
			var pz0: float = p.position.y
			var px1: float = p.end.x
			var pz1: float = p.end.y
			if hx1 <= px0 + 0.0005 or hx0 >= px1 - 0.0005 or hz1 <= pz0 + 0.0005 or hz0 >= pz1 - 0.0005:
				next.append(p)
				continue
			var cx0: float = maxf(px0, hx0)
			var cx1: float = minf(px1, hx1)
			var cz0: float = maxf(pz0, hz0)
			var cz1: float = minf(pz1, hz1)
			if cx0 > px0 + 0.0005:
				next.append(Rect2(px0, pz0, cx0 - px0, pz1 - pz0))
			if cx1 < px1 - 0.0005:
				next.append(Rect2(cx1, pz0, px1 - cx1, pz1 - pz0))
			if cz0 > pz0 + 0.0005:
				next.append(Rect2(cx0, pz0, cx1 - cx0, cz0 - pz0))
			if cz1 < pz1 - 0.0005:
				next.append(Rect2(cx0, cz1, cx1 - cx0, pz1 - cz1))
		pieces = next
	return pieces


func _quad_up(b: Batch, x0: float, z0: float, x1: float, z1: float, rise: float, color: Color) -> void:
	if x1 - x0 <= 0.0004 or z1 - z0 <= 0.0004:
		return
	var y: float = G + rise
	b.face(Vector3(x0, y, z0), Vector3(x0, y, z1), Vector3(x1, y, z1), color, Vector3(x1, y, z0))


# Single top face with optional side risers (1=-Z north, 2=+Z south, 4=-X west, 8=+X east).
# Avoids hidden bottom faces and coplanar double-capped boxes.
func _slab(b: Batch, x0: float, z0: float, x1: float, z1: float,
		r_low: float, r_top: float, top_col: Color, side_col: Color, mask: int = 15) -> void:
	if x1 - x0 <= 0.0004 or z1 - z0 <= 0.0004:
		return
	var y0: float = G + r_low
	var y1: float = G + r_top
	b.face(Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x1, y1, z1), top_col, Vector3(x1, y1, z0))
	if y1 - y0 <= 0.0002 or mask == 0:
		return
	if (mask & 1) != 0:
		b.face(Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), side_col, Vector3(x1, y1, z0))
	if (mask & 2) != 0:
		b.face(Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), side_col, Vector3(x0, y1, z1))
	if (mask & 4) != 0:
		b.face(Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), side_col, Vector3(x0, y1, z0))
	if (mask & 8) != 0:
		b.face(Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), side_col, Vector3(x1, y1, z1))


func _road_rect(hor: bool, lat0: float, lat1: float, along0: float, along1: float, color: Color) -> void:
	if hor:
		_quad_up(_road, along0, lat0, along1, lat1, ROAD_RISE, color)
	else:
		_quad_up(_road, lat0, along0, lat1, along1, ROAD_RISE, color)


func _marks_slab_oriented(hor: bool, lat0: float, lat1: float, along0: float, along1: float,
		r_low: float, r_top: float, top_col: Color, side_col: Color, mask_world: int = 15) -> void:
	if hor:
		_slab(_marks, along0, lat0, along1, lat1, r_low, r_top, top_col, side_col, mask_world)
	else:
		_slab(_marks, lat0, along0, lat1, along1, r_low, r_top, top_col, side_col, mask_world)


func _intersection(i: int, j: int, xs: PackedFloat32Array, zs: PackedFloat32Array) -> void:
	var x: float = xs[i]
	var z: float = zs[j]
	var has_w: bool = i > 0
	var has_e: bool = i < xs.size() - 1
	var has_n: bool = j > 0
	var has_s: bool = j < zs.size() - 1

	# Interior 4-way intersections occasionally host a flush octagonal storm manhole at centre.
	var holes: Array[Rect2] = []
	var pans: Array[Rect2] = []
	if has_w and has_e and has_n and has_s and ((i + j) % 3 == 1):
		var box_r: float = 0.39
		holes.append(Rect2(x - box_r, z - box_r, box_r * 2.0, box_r * 2.0))
		_manhole_cover(x, z)
	# The gutter turns every corner, and runs straight on where there is no side street.
	var wide: float = 3.50 - LANE
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			pans.append(Rect2(x + sx * (LANE + wide * 0.5) - wide * 0.5, z + sz * (LANE + wide * 0.5) - wide * 0.5, wide, wide))
	if not has_w:
		pans.append(Rect2(x - 3.50, z - LANE, wide, LANE * 2.0))
	if not has_e:
		pans.append(Rect2(x + LANE, z - LANE, wide, LANE * 2.0))
	if not has_n:
		pans.append(Rect2(x - LANE, z - 3.50, LANE * 2.0, wide))
	if not has_s:
		pans.append(Rect2(x - LANE, z + LANE, LANE * 2.0, wide))
	for p: Rect2 in _cut_rects(Rect2(x - 3.50, z - 3.50, 7.00, 7.00), holes + pans):
		_quad_up(_road, p.position.x, p.position.y, p.end.x, p.end.y, ROAD_RISE, ASPHALT)
	for p: Rect2 in pans:
		_quad_up(_road, p.position.x, p.position.y, p.end.x, p.end.y, ROAD_RISE, PAN)

	# Close perimeter T-heads so outer sidewalks and curbs stay continuous past dead-end intersections.
	if not has_w:
		_slab(_marks, x - 3.60, z - 3.50, x - 3.50, z + 3.50, KERB_FOOT, CURB_RISE, CURB, CURB_SIDE, 12)
		_sidewalk_run(false, x - 5.90, x - 3.60, z - 3.50, z + 3.50, -1.0, [])
	if not has_e:
		_slab(_marks, x + 3.50, z - 3.50, x + 3.60, z + 3.50, KERB_FOOT, CURB_RISE, CURB, CURB_SIDE, 12)
		_sidewalk_run(false, x + 3.60, x + 5.90, z - 3.50, z + 3.50, 1.0, [])
	if not has_n:
		_slab(_marks, x - 3.50, z - 3.60, x + 3.50, z - 3.50, KERB_FOOT, CURB_RISE, CURB, CURB_SIDE, 3)
		_sidewalk_run(true, z - 5.90, z - 3.60, x - 3.50, x + 3.50, -1.0, [])
	if not has_s:
		_slab(_marks, x - 3.50, z + 3.50, x + 3.50, z + 3.60, KERB_FOOT, CURB_RISE, CURB, CURB_SIDE, 3)
		_sidewalk_run(true, z + 3.60, z + 5.90, x - 3.50, x + 3.50, 1.0, [])

	# Build each 2.40 x 2.40 m corner apron once, eliminating curb-over-sidewalk and corner stacking.
	for sx: float in [-1.0, 1.0]:
		var arm_x: bool = (sx < 0.0 and has_w) or (sx > 0.0 and has_e)
		for sz: float in [-1.0, 1.0]:
			var arm_z: bool = (sz < 0.0 and has_n) or (sz > 0.0 and has_s)
			_corner_apron(x, z, sx, sz, arm_x, arm_z, i, j)


func _corner_apron(x: float, z: float, sx: float, sz: float,
		arm_x: bool, arm_z: bool, i: int, j: int) -> void:
	var x_in: float = minf(x + sx * 3.50, x + sx * 3.60)
	var x_in1: float = maxf(x + sx * 3.50, x + sx * 3.60)
	var z_in: float = minf(z + sz * 3.50, z + sz * 3.60)
	var z_in1: float = maxf(z + sz * 3.50, z + sz * 3.60)
	var x_w0: float = minf(x + sx * 3.60, x + sx * 5.90)
	var x_w1: float = maxf(x + sx * 3.60, x + sx * 5.90)
	var z_w0: float = minf(z + sz * 3.60, z + sz * 5.90)
	var z_w1: float = maxf(z + sz * 3.60, z + sz * 5.90)

	if arm_x and arm_z:
		# Active street corner: full-height nose block, dropped crosswalk curb sills, and full outer wings.
		_slab(_marks, x_in, z_in, x_in1, z_in1, KERB_FOOT, CURB_RISE, CURB.lightened(0.03), CURB_SIDE, 15)
		var xr_lo: float = minf(x + sx * 3.60, x + sx * 5.45)
		var xr_hi: float = maxf(x + sx * 3.60, x + sx * 5.45)
		var xw_lo: float = minf(x + sx * 5.45, x + sx * 5.90)
		var xw_hi: float = maxf(x + sx * 5.45, x + sx * 5.90)
		_slab(_marks, xr_lo, z_in, xr_hi, z_in1, KERB_FOOT, RAMP_CURB_RISE, CURB.darkened(0.04), CURB_SIDE, 15)
		_slab(_marks, xw_lo, z_in, xw_hi, z_in1, KERB_FOOT, CURB_RISE, CURB, CURB_SIDE, 15)

		var zr_lo: float = minf(z + sz * 3.60, z + sz * 5.45)
		var zr_hi: float = maxf(z + sz * 3.60, z + sz * 5.45)
		var zw_lo: float = minf(z + sz * 5.45, z + sz * 5.90)
		var zw_hi: float = maxf(z + sz * 5.45, z + sz * 5.90)
		_slab(_marks, x_in, zr_lo, x_in1, zr_hi, KERB_FOOT, RAMP_CURB_RISE, CURB.darkened(0.04), CURB_SIDE, 15)
		_slab(_marks, x_in, zw_lo, x_in1, zw_hi, KERB_FOOT, CURB_RISE, CURB, CURB_SIDE, 15)

		_corner_four_squares(x_w0, z_w0, x_w1, z_w1, sx, sz, true, i * 4 + int(sx + 1.0), j * 4 + int(sz + 1.0))
	elif arm_x and not arm_z:
		# Outer sidewalk along an E-W perimeter avenue continues straight through the T-junction shoulder.
		var x_all0: float = minf(x + sx * 3.50, x + sx * 5.90)
		var x_all1: float = maxf(x + sx * 3.50, x + sx * 5.90)
		_slab(_marks, x_all0, z_in, x_all1, z_in1, KERB_FOOT, CURB_RISE, CURB, CURB_SIDE, 3)
		_sidewalk_run(true, z_w0, z_w1, x_all0, x_all1, sz, [])
	elif not arm_x and arm_z:
		# Outer sidewalk along a N-S perimeter street continues straight through the T-junction shoulder.
		var z_all0: float = minf(z + sz * 3.50, z + sz * 5.90)
		var z_all1: float = maxf(z + sz * 3.50, z + sz * 5.90)
		_slab(_marks, x_in, z_all0, x_in1, z_all1, KERB_FOOT, CURB_RISE, CURB, CURB_SIDE, 12)
		_sidewalk_run(false, x_w0, x_w1, z_all0, z_all1, sx, [])
	else:
		# Outer corner of the four map corner intersections: wrap the boulevard sidewalk around the corner.
		_slab(_marks, x_in, z_in, x_in1, z_in1, KERB_FOOT, CURB_RISE, CURB, CURB_SIDE, 15)
		_slab(_marks, x_w0, z_in, x_w1, z_in1, SKIRT_LOW, WALK_RISE, _concrete_tint(i * 9, j * 9, 11), CURB_SIDE, 3)
		_slab(_marks, x_in, z_w0, x_in1, z_w1, SKIRT_LOW, WALK_RISE, _concrete_tint(i * 9 + 1, j * 9, 13), CURB_SIDE, 12)
		_corner_four_squares(x_w0, z_w0, x_w1, z_w1, sx, sz, false, i * 4, j * 4)


func _corner_four_squares(x0: float, z0: float, x1: float, z1: float,
		sx: float, sz: float, active_ramps: bool, seed_x: int, seed_z: int) -> void:
	var xm: float = (x0 + x1) * 0.5
	var zm: float = (z0 + z1) * 0.5
	var g: float = 0.011
	var xs_p: Array[Vector2] = [Vector2(x0, xm - g), Vector2(xm + g, x1)]
	var zs_p: Array[Vector2] = [Vector2(z0, zm - g), Vector2(zm + g, z1)]
	var outer_mask_x: int = 8 if sx > 0.0 else 4
	var outer_mask_z: int = 2 if sz > 0.0 else 1

	for xi: int in range(2):
		var near_x_road: bool = (xi == 0 and sx > 0.0) or (xi == 1 and sx < 0.0)
		for zi: int in range(2):
			var near_z_road: bool = (zi == 0 and sz > 0.0) or (zi == 1 and sz < 0.0)
			var base_c: Color = RAMP_TINT if (active_ramps and (near_x_road or near_z_road)) else PATH
			var tint: Color = _concrete_tint(seed_x + xi, seed_z + zi, 29, base_c)
			var mask: int = 0
			if not near_x_road:
				mask |= outer_mask_x
			if not near_z_road:
				mask |= outer_mask_z
			_slab(_marks, xs_p[xi].x, zs_p[zi].x, xs_p[xi].y, zs_p[zi].y,
					SKIRT_LOW, WALK_RISE, tint, CURB_SIDE, mask)

	# Non-overlapping cross of 22 mm mortar joints in the same WALK_RISE plane.
	_quad_up(_marks, xm - g, z0, xm + g, zm - g, WALK_RISE, WALK_JOINT)
	_quad_up(_marks, xm - g, zm + g, xm + g, z1, WALK_RISE, WALK_JOINT)
	_quad_up(_marks, x0, zm - g, x1, zm + g, WALK_RISE, WALK_JOINT)


func _stretch(line: float, start: float, length_m: float, hor: bool, gi: int, gj: int) -> void:
	var is_home_ev: bool = hor and is_equal_approx(line, 16.98) and is_equal_approx(start, -22.0)
	var mid_crossings: PackedFloat32Array = \
			Drains.crossings(line, start, start + length_m, _lots) if hor else PackedFloat32Array()

	# 1. Intersection crosswalk & stop-line zones at both ends of the stretch (3.50..9.60 m from centres).
	_intersection_approach(hor, line, start + 3.50, 1.0)
	_intersection_approach(hor, line, start + length_m - 3.50, -1.0)

	# 2. Mid-block carriageway zones [start + 9.60 .. start + length_m - 9.60].
	var mid_a: float = start + 9.60
	var mid_b: float = start + length_m - 9.60
	var road_cuts: Array[Vector2] = []
	if is_home_ev:
		# 742 Evergreen Terrace owns x in [-1.0, 18.0] (street, kerb, sidewalk, storm drain).
		road_cuts.append(Vector2(-1.0, 18.0))
	for cx: float in mid_crossings:
		road_cuts.append(Vector2(cx - 4.50, cx + 4.50))
		_midblock_crossing_paint(hor, line, cx)

	var mid_spans: Array[Vector2] = _cut_1d(mid_a, mid_b, road_cuts)
	for span_idx: int in range(mid_spans.size()):
		var seg: Vector2 = mid_spans[span_idx]
		_midblock_road_segment(hor, line, seg.x, seg.y, gi * 11 + span_idx, gj * 13 + (1 if hor else 0), is_home_ev)

	# 3. Straight curbs & concrete-square sidewalks [start + 5.90 .. start + length_m - 5.90].
	var walk_a: float = start + 5.90
	var walk_b: float = start + length_m - 5.90
	for side: float in [-1.0, 1.0]:
		# Roof water passes under the walk in a buried pipe, so nothing cuts the paving.
		var curb_cuts: Array[Vector2] = []
		var pan_cuts: Array[Vector2] = []
		for at: Vector3 in _inlets.get(_kerb_key(hor, line + side * 3.50), []):
			if at.x > start and at.x < start + length_m:
				if at.z > 0.0:
					pan_cuts.append(Vector2(at.x - 0.30, at.x + 0.30))
				else:
					# The kerb runs on a little way under the ends of the casting.
					curb_cuts.append(Vector2(at.x - Ironwork.HOOD + 0.01, at.x + Ironwork.HOOD - 0.01))
					pan_cuts.append(Vector2(at.x - Drains.APRON, at.x + Drains.APRON))
		_gutter(hor, line + side * LANE, line + side * 3.50, start + 3.50, start + length_m - 3.50, pan_cuts)
		var walk_cuts: Array[Vector2] = []
		if is_home_ev and side < 0.0:
			curb_cuts.append(Vector2(-1.0, 18.0))
			walk_cuts.append(Vector2(-2.85, 18.80))
			_home_north_sidewalk_transitions(line)

		# Curb segments: drop to flush RAMP_CURB_RISE across mid-block pedestrian crossings and drives.
		var curb_lat0: float = minf(line + side * 3.50, line + side * 3.60)
		var curb_lat1: float = maxf(line + side * 3.50, line + side * 3.60)
		var ramp_cuts: Array[Vector2] = []
		for cx: float in mid_crossings:
			ramp_cuts.append(Vector2(cx - 0.95, cx + 0.95))
		if is_home_ev and side < 0.0:
			# The neighbours' drives cross the kerb too.
			ramp_cuts.append_array(_drives)
		for ramp: Vector2 in ramp_cuts:
			for rs: Vector2 in _cut_1d(ramp.x, ramp.y, curb_cuts):
				_marks_slab_oriented(hor, curb_lat0, curb_lat1, rs.x, rs.y,
						KERB_FOOT, RAMP_CURB_RISE, CURB.darkened(0.04), CURB_SIDE, 15)

		var full_curb_cuts: Array[Vector2] = curb_cuts.duplicate()
		for rc: Vector2 in ramp_cuts:
			full_curb_cuts.append(rc)
		for cs: Vector2 in _cut_1d(walk_a, walk_b, full_curb_cuts):
			_marks_slab_oriented(hor, curb_lat0, curb_lat1, cs.x, cs.y,
					KERB_FOOT, CURB_RISE, CURB, CURB_SIDE, 15)

		# Sidewalk concrete squares, trimmed around Market Square's north entry path at x in [4..8], z >= 22.0.
		var walk_lat0: float = minf(line + side * 3.60, line + side * 5.90)
		var walk_lat1: float = maxf(line + side * 3.60, line + side * 5.90)
		var extra_holes: Array[Rect2] = []
		if is_home_ev and side > 0.0:
			extra_holes.append(Rect2(4.0, 22.0, 4.0, 0.95))
		for ws: Vector2 in _cut_1d(walk_a, walk_b, walk_cuts):
			_sidewalk_run(hor, walk_lat0, walk_lat1, ws.x, ws.y, side, extra_holes)



func _kerb_key(hor: bool, lat: float) -> Vector2i:
	return Vector2i(roundi(lat * 100.0), int(hor))


# The concrete gutter along one kerb, in the three-metre pours it is laid in.
func _gutter(hor: bool, lat0: float, lat1: float, from: float, to: float, cuts: Array[Vector2]) -> void:
	const JOINT: float = 0.011
	var count: int = roundi((to - from) / 3.0)
	var step_m: float = (to - from) / float(count)
	for k: int in range(count):
		var a: float = from + float(k) * step_m
		if cuts.is_empty() or cuts.all(func(c: Vector2) -> bool: return c.y < a or c.x > a + step_m):
			_pan(hor, lat0, lat1, a, a + JOINT, PAN_JOINT)
			_pan(hor, lat0, lat1, a + JOINT, a + step_m, _concrete_tint(roundi(lat0), roundi(a), 31, PAN))
			continue
		for part: Vector2 in _cut_1d(a, a + JOINT, cuts):
			_pan(hor, lat0, lat1, part.x, part.y, PAN_JOINT)
		for part: Vector2 in _cut_1d(a + JOINT, a + step_m, cuts):
			_pan(hor, lat0, lat1, part.x, part.y, _concrete_tint(roundi(lat0), roundi(a), 31, PAN))


func _pan(hor: bool, lat0: float, lat1: float, from: float, to: float, tint: Color) -> void:
	if not (hor and absf(lat0 - 16.98) < 4.0 and to > -1.0 and from < 18.0):
		_road_rect(hor, minf(lat0, lat1), maxf(lat0, lat1), from, to, tint)
		return
	# Number 742 brings its own slab of street. The gutter lies on top of that one, too thin to trip on.
	for part: Vector2 in [Vector2(from, minf(to, -1.0)), Vector2(maxf(from, -1.0), minf(to, 18.0)), Vector2(maxf(from, 18.0), to)]:
		if part.y > part.x:
			var on_home: bool = part.x >= -1.0 and part.y <= 18.0
			var r: Rect2 = _oriented_rect(hor, lat0, lat1, part.x, part.y)
			_slab(_road, r.position.x, r.position.y, r.end.x, r.end.y, 0.0, ROAD_RISE + (0.004 if on_home else 0.0),
					tint, tint, 15 if on_home else 0)


# In-plane intersection crosswalk, buffer, right-hand stop line, and solid yellow approach divider.
# dir = +1.0 steps away from the start intersection; dir = -1.0 steps back from the end intersection.
func _intersection_approach(hor: bool, line: float, edge_s: float, dir: float) -> void:
	var s_buf0: float = minf(edge_s, edge_s + dir * 0.25)
	var s_buf1: float = maxf(edge_s, edge_s + dir * 0.25)
	_road_rect(hor, line - LANE, line + LANE, s_buf0, s_buf1, ASPHALT)

	var s_cw0: float = minf(edge_s + dir * 0.25, edge_s + dir * 2.25)
	var s_cw1: float = maxf(edge_s + dir * 0.25, edge_s + dir * 2.25)
	_zebra_band(hor, line, s_cw0, s_cw1)

	var s_gap0: float = minf(edge_s + dir * 2.25, edge_s + dir * 2.90)
	var s_gap1: float = maxf(edge_s + dir * 2.25, edge_s + dir * 2.90)
	_road_rect(hor, line - LANE, line + LANE, s_gap0, s_gap1, ASPHALT)

	# Approaching traffic drives along -dir toward the intersection.
	# Right-hand lane side in Godot (X east, +Z south):
	# E-W road: westbound (-X, dir=+1) -> north (-Z); eastbound (+X, dir=-1) -> south (+Z) => -dir.
	# N-S road: northbound (-Z, dir=+1) -> east (+X); southbound (+Z, dir=-1) -> west (-X) => +dir.
	var right_lane_sign: float = -dir if hor else dir
	var s_stop0: float = minf(edge_s + dir * 2.90, edge_s + dir * 3.22)
	var s_stop1: float = maxf(edge_s + dir * 2.90, edge_s + dir * 3.22)
	var s_app0: float = minf(edge_s + dir * 3.22, edge_s + dir * 6.10)
	var s_app1: float = maxf(edge_s + dir * 3.22, edge_s + dir * 6.10)
	_stop_and_divider_band(hor, line, s_stop0, s_stop1, s_app0, s_app1, right_lane_sign)


func _zebra_band(hor: bool, line: float, along0: float, along1: float) -> void:
	var cursor: float = line - LANE
	for k: int in range(10):
		var bar_mid: float = line + (float(k) - 4.5) * 0.66
		var bar_lo: float = maxf(bar_mid - 0.17, line - LANE)
		var bar_hi: float = minf(bar_mid + 0.17, line + LANE)
		if bar_lo > cursor + 0.0005:
			_road_rect(hor, cursor, bar_lo, along0, along1, ASPHALT)
		_road_rect(hor, bar_lo, bar_hi, along0, along1, ROAD_WHITE)
		cursor = bar_hi
	if line + LANE > cursor + 0.0005:
		_road_rect(hor, cursor, line + LANE, along0, along1, ASPHALT)


func _stop_and_divider_band(hor: bool, line: float, stop0: float, stop1: float,
		app0: float, app1: float, lane_sign: float) -> void:
	var div_half: float = 0.058
	# Longitudinal slice [stop0..stop1] containing the center yellow tip and right-hand stop bar.
	if lane_sign < 0.0:
		var sb0: float = line - 2.98
		var sb1: float = line - 0.22
		_road_rect(hor, line - LANE, sb0, stop0, stop1, ASPHALT)
		_road_rect(hor, sb0, sb1, stop0, stop1, ROAD_WHITE)
		_road_rect(hor, sb1, line - div_half, stop0, stop1, ASPHALT)
		_road_rect(hor, line - div_half, line + div_half, stop0, stop1, ROAD_YELLOW)
		_road_rect(hor, line + div_half, line + LANE, stop0, stop1, ASPHALT)
	else:
		var sb0: float = line + 0.22
		var sb1: float = line + 2.98
		_road_rect(hor, line - LANE, line - div_half, stop0, stop1, ASPHALT)
		_road_rect(hor, line - div_half, line + div_half, stop0, stop1, ROAD_YELLOW)
		_road_rect(hor, line + div_half, sb0, stop0, stop1, ASPHALT)
		_road_rect(hor, sb0, sb1, stop0, stop1, ROAD_WHITE)
		_road_rect(hor, sb1, line + LANE, stop0, stop1, ASPHALT)

	# Longitudinal slice [app0..app1] carrying the solid yellow approach divider.
	_road_rect(hor, line - LANE, line - div_half, app0, app1, ASPHALT)
	_road_rect(hor, line - div_half, line + div_half, app0, app1, ROAD_YELLOW)
	_road_rect(hor, line + div_half, line + LANE, app0, app1, ASPHALT)


func _midblock_crossing_paint(hor: bool, line: float, cx: float) -> void:
	# West/north side: traffic advancing in +along stops in its right-hand lane (+1 for E-W, -1 for N-S).
	var pos_right: float = 1.0 if hor else -1.0
	_stop_and_divider_band(hor, line, cx - 1.97, cx - 1.65, cx - 4.50, cx - 1.97, pos_right)
	_road_rect(hor, line - LANE, line + LANE, cx - 1.65, cx - 1.00, ASPHALT)
	_zebra_band(hor, line, cx - 1.00, cx + 1.00)
	_road_rect(hor, line - LANE, line + LANE, cx + 1.00, cx + 1.65, ASPHALT)
	_stop_and_divider_band(hor, line, cx + 1.65, cx + 1.97, cx + 1.97, cx + 4.50, -pos_right)


func _midblock_road_segment(hor: bool, line: float, seg_a: float, seg_b: float,
		seed_a: int, seed_b: int, is_home_ev: bool) -> void:
	var seg_len: float = seg_b - seg_a
	if seg_len <= 0.001:
		return
	var dash_half: float = 0.050

	# Centerline strip [line - 0.050 .. line + 0.050]: 1D tiled yellow dashes and asphalt gaps.
	if seg_len < 3.40:
		_road_rect(hor, line - dash_half, line + dash_half, seg_a, seg_b, ASPHALT)
	else:
		var mid: float = (seg_a + seg_b) * 0.5
		var n: int = maxi(1, floori((seg_len - 1.20) / 5.0))
		var cursor: float = seg_a
		for i: int in range(n):
			var d_mid: float = mid + (float(i) - float(n - 1) * 0.5) * 5.0
			var d0: float = maxf(seg_a + 0.45, d_mid - 1.275)
			var d1: float = minf(seg_b - 0.45, d_mid + 1.275)
			if d1 <= d0 + 0.10:
				continue
			if d0 > cursor + 0.0005:
				_road_rect(hor, line - dash_half, line + dash_half, cursor, d0, ASPHALT)
			_road_rect(hor, line - dash_half, line + dash_half, d0, d1, ROAD_YELLOW)
			cursor = d1
		if seg_b > cursor + 0.0005:
			_road_rect(hor, line - dash_half, line + dash_half, cursor, seg_b, ASPHALT)

	# Left and right lanes: place restrained saw-cut asphalt repair patches in one lane
	# and dimensional cast-iron manhole / water-valve hardware in the opposite lane.
	var h: int = _hash_u32(seed_a, seed_b, 97)
	var patch_lane: float = -1.0 if (h % 2 == 0) else 1.0
	for lane_s: float in [-1.0, 1.0]:
		var l0: float = minf(line + lane_s * dash_half, line + lane_s * LANE)
		var l1: float = maxf(line + lane_s * dash_half, line + lane_s * LANE)
		var lane_rect: Rect2 = Rect2(seg_a, l0, seg_len, l1 - l0) if hor else Rect2(l0, seg_a, l1 - l0, seg_len)
		var cutouts: Array[Rect2] = []

		if is_equal_approx(lane_s, patch_lane) and seg_len >= 16.0 and (h % 3 != 0):
			var frac: float = 0.24 + 0.52 * float((h >> 3) % 100) / 100.0
			var p_along: float = lerpf(seg_a + 4.2, seg_b - 4.2, frac)
			if not (is_home_ev and p_along > -4.5 and p_along < 22.5):
				var p_len: float = 2.10 + 2.30 * float((h >> 7) % 100) / 100.0
				var p_wid: float = 1.05 + 0.80 * float((h >> 11) % 100) / 100.0
				var p_lat_c: float = line + lane_s * (0.95 + 0.90 * float((h >> 15) % 100) / 100.0)
				var seam: float = 0.045
				var p_col: Color = PATCH_DARK if ((h >> 5) % 2 == 0) else PATCH_LIGHT
				var pr: Rect2 = _oriented_rect(hor, p_lat_c - p_wid * 0.5, p_lat_c + p_wid * 0.5,
						p_along - p_len * 0.5, p_along + p_len * 0.5)
				var inner_r: Rect2 = pr.grow(-seam)
				cutouts.append(pr)
				for border_p: Rect2 in _cut_rects(pr, [inner_r]):
					_quad_up(_road, border_p.position.x, border_p.position.y,
							border_p.end.x, border_p.end.y, ROAD_RISE, TAR_SEAM)
				_quad_up(_road, inner_r.position.x, inner_r.position.y,
						inner_r.end.x, inner_r.end.y, ROAD_RISE, p_col)

				if seg_len >= 46.0 and ((h >> 9) % 2 == 0):
					var p2_along: float = seg_b - 6.5 if frac < 0.5 else seg_a + 6.5
					if absf(p2_along - p_along) > 8.0 and not (is_home_ev and p2_along > -4.5 and p2_along < 22.5):
						var p2_lat: float = line + lane_s * 2.15
						var pr2: Rect2 = _oriented_rect(hor, p2_lat - 0.58, p2_lat + 0.58, p2_along - 0.95, p2_along + 0.95)
						var in2: Rect2 = pr2.grow(-0.04)
						cutouts.append(pr2)
						for bp2: Rect2 in _cut_rects(pr2, [in2]):
							_quad_up(_road, bp2.position.x, bp2.position.y, bp2.end.x, bp2.end.y, ROAD_RISE, TAR_SEAM)
						var p2_col: Color = PATCH_LIGHT if p_col == PATCH_DARK else PATCH_DARK
						_quad_up(_road, in2.position.x, in2.position.y, in2.end.x, in2.end.y, ROAD_RISE, p2_col)

		elif not is_equal_approx(lane_s, patch_lane) and seg_len >= 19.0:
			var mh_along: float = lerpf(seg_a + 5.8, seg_b - 5.8, 0.30 + 0.40 * float((h >> 6) % 100) / 100.0)
			if not (is_home_ev and mh_along > -4.5 and mh_along < 22.5):
				if (h % 2) == 0:
					var mh_lat: float = line + lane_s * 1.08
					var mr: Rect2 = _oriented_rect(hor, mh_lat - 0.39, mh_lat + 0.39, mh_along - 0.39, mh_along + 0.39)
					cutouts.append(mr)
					if hor:
						_manhole_cover(mh_along, mh_lat)
					else:
						_manhole_cover(mh_lat, mh_along)
				if seg_len >= 32.0 and ((h >> 4) % 3 != 0):
					var vv_along: float = seg_b - 5.2 if mh_along < (seg_a + seg_b) * 0.5 else seg_a + 5.2
					if absf(vv_along - mh_along) > 5.0 and not (is_home_ev and vv_along > -4.5 and vv_along < 22.5):
						var vv_lat: float = line + lane_s * 2.72
						var vr: Rect2 = _oriented_rect(hor, vv_lat - 0.14, vv_lat + 0.14, vv_along - 0.14, vv_along + 0.14)
						cutouts.append(vr)
						if hor:
							_water_valve_lid(vv_along, vv_lat)
						else:
							_water_valve_lid(vv_lat, vv_along)

		for piece: Rect2 in _cut_rects(lane_rect, cutouts):
			_quad_up(_road, piece.position.x, piece.position.y, piece.end.x, piece.end.y, ROAD_RISE, ASPHALT)


func _oriented_rect(hor: bool, lat0: float, lat1: float, along0: float, along1: float) -> Rect2:
	var u0: float = minf(lat0, lat1)
	var u1: float = maxf(lat0, lat1)
	var v0: float = minf(along0, along1)
	var v1: float = maxf(along0, along1)
	if hor:
		return Rect2(v0, u0, v1 - v0, u1 - u0)
	return Rect2(u0, v0, u1 - u0, v1 - v0)


func _home_north_sidewalk_transitions(line: float) -> void:
	# 742 Evergreen Terrace has a 1.40 m tree-lawn sidewalk (z in [11.68, 13.08], rise = 0.010)
	# and a west garden path at x in [-1.95, -1.05], z <= 11.68. Match z = 11.68..13.08 across
	# [-2.05, -1.00] and taper back to the 2.30 m street sidewalk outside [-2.85, 18.80].
	var z_std0: float = line - 5.90
	var z_std1: float = line - 3.60
	var z_hm0: float = 11.68
	var z_hm1: float = 13.08

	_slab(_marks, -2.05, z_hm0, -1.00, z_hm1, SKIRT_LOW, RAMP_CURB_RISE,
			_concrete_tint(-2, 12, 41), CURB_SIDE, 3)

	# West trapezoid taper [-2.85 .. -2.05] (completely west of 742's ground x = -2.5 on its outer half).
	var y_std: float = G + WALK_RISE
	var y_hm: float = G + RAMP_CURB_RISE
	var w_tint: Color = _concrete_tint(-3, 12, 43)
	_marks.face(Vector3(-2.85, y_std, z_std0), Vector3(-2.85, y_std, z_std1),
			Vector3(-2.05, y_hm, z_hm1), w_tint, Vector3(-2.05, y_hm, z_hm0))
	_marks.face(Vector3(-2.05, G + SKIRT_LOW, z_hm0), Vector3(-2.85, G + SKIRT_LOW, z_std0),
			Vector3(-2.85, y_std, z_std0), CURB_SIDE, Vector3(-2.05, y_hm, z_hm0))
	_marks.face(Vector3(-2.85, G + SKIRT_LOW, z_std1), Vector3(-2.05, G + SKIRT_LOW, z_hm1),
			Vector3(-2.05, y_hm, z_hm1), CURB_SIDE, Vector3(-2.85, y_std, z_std1))

	# East trapezoid taper [18.00 .. 18.80] back to standard 2.30 m sidewalk width.
	var e_tint: Color = _concrete_tint(18, 12, 47)
	_marks.face(Vector3(18.00, y_hm, z_hm0), Vector3(18.00, y_hm, z_hm1),
			Vector3(18.80, y_std, z_std1), e_tint, Vector3(18.80, y_std, z_std0))
	_marks.face(Vector3(18.80, G + SKIRT_LOW, z_std0), Vector3(18.00, G + SKIRT_LOW, z_hm0),
			Vector3(18.00, y_hm, z_hm0), CURB_SIDE, Vector3(18.80, y_std, z_std0))
	_marks.face(Vector3(18.00, G + SKIRT_LOW, z_hm1), Vector3(18.80, G + SKIRT_LOW, z_std1),
			Vector3(18.80, y_std, z_std1), CURB_SIDE, Vector3(18.00, y_hm, z_hm1))


func _sidewalk_run(hor: bool, lat0: float, lat1: float, along0: float, along1: float,
		side: float, holes: Array[Rect2]) -> void:
	var total: float = along1 - along0
	if total <= 0.01:
		return
	var count: int = maxi(1, roundi(total / 1.96))
	var step_m: float = total / float(count)
	var joint_half: float = 0.011
	var outer_mask: int = 0
	if hor:
		outer_mask = 2 if side > 0.0 else 1
	else:
		outer_mask = 8 if side > 0.0 else 4

	for k: int in range(count):
		var s0: float = along0 + float(k) * step_m + (0.0 if k == 0 else joint_half)
		var s1: float = along0 + float(k + 1) * step_m - (0.0 if k == count - 1 else joint_half)
		var sq_rect: Rect2 = _oriented_rect(hor, lat0, lat1, s0, s1)
		var ix: int = roundi(sq_rect.get_center().x * 0.5)
		var iz: int = roundi(sq_rect.get_center().y * 0.5)
		var tint: Color = _concrete_tint(ix, iz, 53)
		var mask: int = outer_mask
		if k == 0:
			mask |= (4 if hor else 1)
		if k == count - 1:
			mask |= (8 if hor else 2)
		for p: Rect2 in _cut_rects(sq_rect, holes):
			_slab(_marks, p.position.x, p.position.y, p.end.x, p.end.y,
					SKIRT_LOW, WALK_RISE, tint, CURB_SIDE, mask)

		if k < count - 1:
			var j0: float = along0 + float(k + 1) * step_m - joint_half
			var j1: float = along0 + float(k + 1) * step_m + joint_half
			var j_rect: Rect2 = _oriented_rect(hor, lat0, lat1, j0, j1)
			for jp: Rect2 in _cut_rects(j_rect, holes):
				_slab(_marks, jp.position.x, jp.position.y, jp.end.x, jp.end.y,
						SKIRT_LOW, WALK_RISE, WALK_JOINT, CURB_SIDE, outer_mask)


# How far the front of a porch stands from its plot. Walls you can walk behind start a little further out.
func _porch_edge(lot: Dictionary) -> float:
	return Grammar.PORCH_REACH + Grammar.FACE if lot["special"] else Grammar.PORCH_SHORT


func _entry_walk(cx: float, z0: float, z1: float, width: float, holes: Array[Rect2]) -> void:
	var total: float = z1 - z0
	if total <= 0.02:
		return
	var x0: float = cx - width * 0.5
	var x1: float = cx + width * 0.5
	var count: int = maxi(1, roundi(total / 1.68))
	var step_m: float = total / float(count)
	var g: float = 0.010

	for k: int in range(count):
		var sz0: float = z0 + float(k) * step_m + (0.0 if k == 0 else g)
		var sz1: float = z0 + float(k + 1) * step_m - (0.0 if k == count - 1 else g)
		var sq: Rect2 = Rect2(x0, sz0, width, sz1 - sz0)
		var tint: Color = _concrete_tint(roundi(cx), roundi((sz0 + sz1) * 0.5) + k, 71)
		for p: Rect2 in _cut_rects(sq, holes):
			_slab(_marks, p.position.x, p.position.y, p.end.x, p.end.y,
					SKIRT_LOW, WALK_RISE, tint, CURB_SIDE, 12)
		if k < count - 1:
			var j_rect: Rect2 = Rect2(x0, z0 + float(k + 1) * step_m - g, width, g * 2.0)
			for jp: Rect2 in _cut_rects(j_rect, holes):
				_slab(_marks, jp.position.x, jp.position.y, jp.end.x, jp.end.y,
						SKIRT_LOW, WALK_RISE, WALK_JOINT, CURB_SIDE, 12)


func _park_connectors() -> void:
	# Bridge exact gaps between perimeter sidewalk edges (5.90 m) and parks.gd path endpoints.
	# Market Square E-W axis (z = 56, width = 4.2):
	_add_connector(true, 53.9, 58.1, -16.10, -13.00)
	_add_connector(true, 53.9, 58.1, 51.00, 56.10)
	# Rose Gardens (-55, 134, width = 3.8):
	_add_connector(true, 132.1, 135.9, -82.10, -80.00)
	_add_connector(true, 132.1, 135.9, -30.00, -27.90)
	_add_connector(false, -56.9, -53.1, 100.90, 103.00)
	_add_connector(false, -56.9, -53.1, 165.00, 167.10)
	# Foundry Park (261, 213, width = 3.0):
	_add_connector(true, 211.5, 214.5, 223.90, 226.00)
	_add_connector(true, 211.5, 214.5, 296.00, 298.10)
	_add_connector(false, 259.5, 262.5, 178.90, 181.00)
	_add_connector(false, 259.5, 262.5, 245.00, 247.10)


func _add_connector(hor: bool, lat0: float, lat1: float, along0: float, along1: float) -> void:
	var r: Rect2 = _oriented_rect(hor, lat0, lat1, along0, along1)
	_grass_holes.append(r)
	if hor:
		_sidewalk_run(true, lat0, lat1, along0, along1, 1.0, [])
		# Add north skirt on horizontal park connectors as well so both lawn edges are closed.
		var y0: float = G + SKIRT_LOW
		var y1: float = G + WALK_RISE
		_marks.face(Vector3(along1, y0, lat0), Vector3(along0, y0, lat0),
				Vector3(along0, y1, lat0), CURB_SIDE, Vector3(along1, y1, lat0))
	else:
		_entry_walk((lat0 + lat1) * 0.5, along0, along1, lat1 - lat0, [])


func _paving(left: float, right: float, front: float, back: float, holes: Array[Rect2]) -> void:
	var cols: int = ceili((right - left) / 1.70)
	var rows: int = ceili((back - front) / 1.42)
	var w: float = (right - left) / float(cols)
	var d: float = (back - front) / float(rows)
	var g: float = 0.009
	var joint_col: Color = Color("#736a7c")

	for j: int in range(rows):
		var cz0: float = front + d * float(j)
		var cz1: float = cz0 + d
		var tz0: float = cz0 + (0.0 if j == 0 else g)
		var tz1: float = cz1 - (0.0 if j == rows - 1 else g)
		for i: int in range(cols):
			var cx0: float = left + w * float(i)
			var cx1: float = cx0 + w
			var tx0: float = cx0 + (0.0 if i == 0 else g)
			var tx1: float = cx1 - (0.0 if i == cols - 1 else g)
			var h: int = _hash_u32(i + roundi(left), j + roundi(front), 83)
			var variation: float = 0.022 * float(h % 5)
			var warm: float = 0.008 * float((h >> 3) % 3 - 1)
			var base_tile: Color = Color("#ababbc").darkened(variation)
			var tile_col: Color = Color(
				clampf(base_tile.r + warm, 0.0, 1.0),
				base_tile.g,
				clampf(base_tile.b - warm, 0.0, 1.0),
				1.0
			)
			var mask: int = 0
			if j == 0:
				mask |= 1
			if j == rows - 1:
				mask |= 2
			if i == 0:
				mask |= 4
			if i == cols - 1:
				mask |= 8
			for tp: Rect2 in _cut_rects(Rect2(tx0, tz0, tx1 - tx0, tz1 - tz0), holes):
				_slab(_marks, tp.position.x, tp.position.y, tp.end.x, tp.end.y,
						SKIRT_LOW, PLAZA_RISE, tile_col, CURB_SIDE, mask)
			if i < cols - 1:
				var vj: Rect2 = Rect2(cx1 - g, tz0, g * 2.0, tz1 - tz0)
				for vp: Rect2 in _cut_rects(vj, holes):
					_quad_up(_marks, vp.position.x, vp.position.y, vp.end.x, vp.end.y, PLAZA_RISE, joint_col)
		if j < rows - 1:
			var hj: Rect2 = Rect2(left, cz1 - g, right - left, g * 2.0)
			for hp: Rect2 in _cut_rects(hj, holes):
				_quad_up(_marks, hp.position.x, hp.position.y, hp.end.x, hp.end.y, PLAZA_RISE, joint_col)


# Dimensional 3D cast-iron & brass property utility cover set into a cookie-cut opening.
func _service_cover(cx: float, cz: float, base_rise: float) -> void:
	var x0: float = cx - 0.19
	var x1: float = cx + 0.19
	var z0: float = cz - 0.135
	var z1: float = cz + 0.135
	var rim: float = 0.030
	var frame_top: float = base_rise + 0.0065
	var lid_top: float = base_rise + 0.0040
	var rib_top: float = base_rise + 0.0082

	# 4 non-overlapping cast-iron outer bezel bars with vertical outer and inner reveals.
	_slab(_marks, x0, z0, x1, z0 + rim, SKIRT_LOW, frame_top, IRON_DARK, INK, 15)
	_slab(_marks, x0, z1 - rim, x1, z1, SKIRT_LOW, frame_top, IRON_DARK, INK, 15)
	_slab(_marks, x0, z0 + rim, x0 + rim, z1 - rim, SKIRT_LOW, frame_top, IRON_DARK, INK, 12)
	_slab(_marks, x1 - rim, z0 + rim, x1, z1 - rim, SKIRT_LOW, frame_top, IRON_DARK, INK, 12)

	# Recessed brass cover plate split around a raised central stiffening rib & bolt bosses.
	var lx0: float = x0 + rim
	var lx1: float = x1 - rim
	var lz0: float = z0 + rim
	var lz1: float = z1 - rim
	var rib_r: Rect2 = Rect2(cx - 0.115, cz - 0.018, 0.230, 0.036)
	var b_left: Rect2 = Rect2(cx - 0.135, cz - 0.022, 0.020, 0.044)
	var b_right: Rect2 = Rect2(cx + 0.115, cz - 0.022, 0.020, 0.044)
	for lp: Rect2 in _cut_rects(Rect2(lx0, lz0, lx1 - lx0, lz1 - lz0), [rib_r, b_left, b_right]):
		_quad_up(_marks, lp.position.x, lp.position.y, lp.end.x, lp.end.y, lid_top, BRASS_MID)
	_slab(_marks, rib_r.position.x, rib_r.position.y, rib_r.end.x, rib_r.end.y,
			lid_top, rib_top, PAINT, BRASS_DARK, 15)
	_slab(_marks, b_left.position.x, b_left.position.y, b_left.end.x, b_left.end.y,
			lid_top, rib_top + 0.001, IRON_HI, INK, 15)
	_slab(_marks, b_right.position.x, b_right.position.y, b_right.end.x, b_right.end.y,
			lid_top, rib_top + 0.001, IRON_HI, INK, 15)


# Dimensional 8-sided cast-iron municipal manhole cover & concrete collar filling a 0.78 x 0.78 m road cutout.
func _manhole_cover(cx: float, cz: float) -> void:
	var box_r: float = 0.39
	var r_collar: float = 0.335
	var r_inner: float = 0.278
	var r_hub: float = 0.068
	var y_road: float = G + ROAD_RISE
	var y_col: float = G + 0.0095
	var y_rim: float = G + 0.0160
	var y_lid: float = G + 0.0130
	var y_hub: float = G + 0.0172

	var sq_pts: Array[Vector2] = [
		Vector2(box_r, 0.0),
		Vector2(box_r, box_r),
		Vector2(0.0, box_r),
		Vector2(-box_r, box_r),
		Vector2(-box_r, 0.0),
		Vector2(-box_r, -box_r),
		Vector2(0.0, -box_r),
		Vector2(box_r, -box_r),
	]

	for k: int in range(8):
		var nk: int = (k + 1) % 8
		var a0: float = float(k) * PI * 0.25
		var a1: float = float(nk) * PI * 0.25
		var d0: Vector2 = Vector2(cos(a0), sin(a0))
		var d1: Vector2 = Vector2(cos(a1), sin(a1))
		var q0: Vector2 = sq_pts[k]
		var q1: Vector2 = sq_pts[nk]

		var sq0: Vector3 = Vector3(cx + q0.x, y_col, cz + q0.y)
		var sq1: Vector3 = Vector3(cx + q1.x, y_col, cz + q1.y)
		var co0: Vector3 = Vector3(cx + d0.x * r_collar, y_col, cz + d0.y * r_collar)
		var co1: Vector3 = Vector3(cx + d1.x * r_collar, y_col, cz + d1.y * r_collar)

		# Concrete collar gussets bridging the square asphalt cutout to the octagonal iron ring.
		_marks.face(co0, co1, sq1, COLLAR_CONCRETE, sq0)
		_marks.face(Vector3(sq1.x, y_road, sq1.z), Vector3(sq0.x, y_road, sq0.z), sq0, CURB_SIDE, sq1)

		# Raised cast-iron outer ring wall, top flange, and inner drop wall to recessed lid.
		var ro0: Vector3 = Vector3(co0.x, y_rim, co0.z)
		var ro1: Vector3 = Vector3(co1.x, y_rim, co1.z)
		var ri0: Vector3 = Vector3(cx + d0.x * r_inner, y_rim, cz + d0.y * r_inner)
		var ri1: Vector3 = Vector3(cx + d1.x * r_inner, y_rim, cz + d1.y * r_inner)
		var li0: Vector3 = Vector3(ri0.x, y_lid, ri0.z)
		var li1: Vector3 = Vector3(ri1.x, y_lid, ri1.z)

		_marks.face(co1, co0, ro0, INK, ro1)
		_marks.face(ri0, ri1, ro1, IRON_HI if (k % 2 == 0) else IRON_MID, ro0)
		_marks.face(li0, li1, ri1, INK, ri0)

		# Recessed octagonal lid annulus around a raised 8-sided central stiffening hub.
		var ho0: Vector3 = Vector3(cx + d0.x * r_hub, y_lid, cz + d0.y * r_hub)
		var ho1: Vector3 = Vector3(cx + d1.x * r_hub, y_lid, cz + d1.y * r_hub)
		var hi0: Vector3 = Vector3(ho0.x, y_hub, ho0.z)
		var hi1: Vector3 = Vector3(ho1.x, y_hub, ho1.z)
		var lid_col: Color = IRON_DARK if (k % 2 == 0) else IRON_MID.darkened(0.12)
		_marks.face(ho0, ho1, li1, lid_col, li0)
		_marks.face(ho1, ho0, hi0, INK, hi1)
		_marks.face(Vector3(cx, y_hub, cz), hi1, hi0, IRON_HI)


# Small dimensional cast-iron municipal water-valve access box filling a 0.28 x 0.28 m gutter cutout.
func _water_valve_lid(cx: float, cz: float) -> void:
	var outer: float = 0.14
	var rim_in: float = 0.095
	var cap_in: float = 0.068
	# Outer concrete pad collar:
	_slab(_marks, cx - outer, cz - outer, cx + outer, cz - rim_in, ROAD_RISE, 0.0095, COLLAR_CONCRETE, CURB_SIDE, 13)
	_slab(_marks, cx - outer, cz + rim_in, cx + outer, cz + outer, ROAD_RISE, 0.0095, COLLAR_CONCRETE, CURB_SIDE, 14)
	_slab(_marks, cx - outer, cz - rim_in, cx - rim_in, cz + rim_in, ROAD_RISE, 0.0095, COLLAR_CONCRETE, CURB_SIDE, 4)
	_slab(_marks, cx + rim_in, cz - rim_in, cx + outer, cz + rim_in, ROAD_RISE, 0.0095, COLLAR_CONCRETE, CURB_SIDE, 8)
	# Raised cast-iron valve sleeve & cap:
	_slab(_marks, cx - rim_in, cz - rim_in, cx + rim_in, cz - cap_in, 0.0095, 0.0150, IRON_DARK, INK, 15)
	_slab(_marks, cx - rim_in, cz + cap_in, cx + rim_in, cz + rim_in, 0.0095, 0.0150, IRON_DARK, INK, 15)
	_slab(_marks, cx - rim_in, cz - cap_in, cx - cap_in, cz + cap_in, 0.0095, 0.0150, IRON_DARK, INK, 12)
	_slab(_marks, cx + cap_in, cz - cap_in, cx + rim_in, cz + cap_in, 0.0095, 0.0150, IRON_DARK, INK, 12)
	_slab(_marks, cx - cap_in, cz - cap_in, cx + cap_in, cz + cap_in, 0.0120, 0.0165, Color("#49637a"), INK, 15)


func _build_disjoint_grass(xs: PackedFloat32Array, zs: PackedFloat32Array) -> void:
	var x_min: float = xs[0] - 5.90
	var x_max: float = xs[xs.size() - 1] + 5.90
	var z_min: float = zs[0] - 5.90
	var z_max: float = zs[zs.size() - 1] + 5.90

	# Outer 4.10 m perimeter verge between the outer boulevard sidewalks and the river valley at LIMITS.
	_quad_up(_marks, -254.0, -164.0, 314.0, z_min, GRASS_RISE, GRASS)
	_quad_up(_marks, -254.0, z_max, 314.0, 342.0, GRASS_RISE, GRASS)
	_quad_up(_marks, -254.0, z_min, x_min, z_max, GRASS_RISE, GRASS)
	_quad_up(_marks, x_max, z_min, 314.0, z_max, GRASS_RISE, GRASS)

	# Disjoint block-interior lawns: zero grass triangles exist underneath any road, curb, or sidewalk.
	for bi: int in range(xs.size() - 1):
		var bx0: float = xs[bi] + 5.90
		var bx1: float = xs[bi + 1] - 5.90
		for bj: int in range(zs.size() - 1):
			var bz0: float = zs[bj] + 5.90
			var bz1: float = zs[bj + 1] - 5.90
			var block_rect: Rect2 = Rect2(bx0, bz0, bx1 - bx0, bz1 - bz0)
			var local_holes: Array[Rect2] = []
			for h: Rect2 in _grass_holes:
				if block_rect.intersects(h):
					local_holes.append(h)
			for gp: Rect2 in _cut_rects(block_rect, local_holes):
				_quad_up(_marks, gp.position.x, gp.position.y, gp.end.x, gp.end.y, GRASS_RISE, GRASS)

	# Fill the small lawn strips east of 742's ground (x = 17..18.8) around the clipped sidewalk/kerb.
	_quad_up(_marks, 17.0, 11.08, 18.0, 11.68, GRASS_RISE, GRASS)
	_quad_up(_marks, 17.0, 13.08, 18.0, 13.33, GRASS_RISE, GRASS)
	var gy: float = G + GRASS_RISE
	_marks.face(Vector3(18.0, gy, 11.08), Vector3(18.0, gy, 11.68), Vector3(18.8, gy, 11.08), GRASS)
	_marks.face(Vector3(18.0, gy, 13.08), Vector3(18.0, gy, 13.38), Vector3(18.8, gy, 13.38), GRASS)
	_quad_up(_marks, 18.0, 13.38, 18.8, 13.48, GRASS_RISE, GRASS)
	_quad_up(_marks, -2.85, 13.08, -2.50, 13.38, GRASS_RISE, GRASS)


func _street_sign(x: float, z: float, street: String, avenue: String) -> void:
	var post_col: Color = Color("#636172")
	var plate_col: Color = Color("#15786a")
	_prop.frame = Transform3D(Basis.IDENTITY, Vector3(x, G, z))
	# Grounded cast-iron base collar, post shaft, and cap finial.
	_prop.box(Vector3(0.0, 0.045, 0.0), Vector3(0.155, 0.09, 0.155), IRON_DARK)
	_prop.box(Vector3(0.0, 0.135, 0.0), Vector3(0.112, 0.09, 0.112), post_col.darkened(0.14))
	_prop.box(Vector3(0.0, 1.44, 0.0), Vector3(0.075, 2.52, 0.075), post_col)
	_prop.box(Vector3(0.0, 2.755, 0.0), Vector3(0.092, 0.11, 0.092), post_col)
	_prop.box(Vector3(0.0, 2.825, 0.0), Vector3(0.118, 0.03, 0.118), IRON_DARK)

	for side: int in range(4):
		_prop.frame.basis = Basis(Vector3.UP, float(side) * PI * 0.5)
		var h: float = 2.67 if (side % 2 == 0) else 2.37
		if side < 2:
			_prop.box(Vector3(0.0, h, 0.0), Vector3(1.95, 0.284, 0.068), INK)
		# Non-overlapping pale border bars around the green enamel face (5 mm clear of backing box, 6 mm below text).
		var z_face: float = 0.039
		var z_text: float = 0.045
		var outer_w: float = 1.916
		var outer_h: float = 0.250
		var inner_w: float = 1.876
		var inner_h: float = 0.212
		var bh: float = (outer_h - inner_h) * 0.5
		var bw: float = (outer_w - inner_w) * 0.5
		_prop.panel(0.0, h + (inner_h + bh) * 0.5, z_face, outer_w, bh, PALE)
		_prop.panel(0.0, h - (inner_h + bh) * 0.5, z_face, outer_w, bh, PALE)
		_prop.panel(-(inner_w + bw) * 0.5, h, z_face, bw, inner_h, PALE)
		_prop.panel((inner_w + bw) * 0.5, h, z_face, bw, inner_h, PALE)
		_prop.panel(0.0, h, z_face, inner_w, inner_h, plate_col)
		_prop.lettering(avenue if (side % 2 == 0) else street, Vector3(0.0, h, z_text), 1.78, 0.172, Color.WHITE)
	_prop.frame = Transform3D.IDENTITY


func _shape(shape: Shape3D, at: Vector3) -> void:
	var child: CollisionShape3D = CollisionShape3D.new()
	child.shape = shape
	child.position = at
	_solid.add_child(child)


func _block(at: Vector3, dimensions: Vector3) -> void:
	var box: BoxShape3D = BoxShape3D.new()
	box.size = dimensions
	_shape(box, at)
