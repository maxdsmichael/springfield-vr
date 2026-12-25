# Pavement is drawn in batches. The single slab under the roads and the
# walkable rooms share a grade, so a tire cannot catch a seam at a crossing.
extends Node3D

const Batch = preload("res://town/exteriors/batch.gd")
const Grammar = preload("res://town/exteriors/grammar.gd")
const Drains = preload("res://town/runoff/drains.gd")
const Ironwork = preload("res://town/runoff/ironwork.gd")
const Terrain = preload("res://town/terrain/terrain.gd")
const Site = preload("res://town/works/site.gd")
const Home = preload("res://town/home/home.gd")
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
const EDGE: float = Terrain.BAND       # corners are drawn as one piece, out to here from both centre lines
# Paint at a crossing, from its centre line: the zebra lines up with the dropped kerbs.
const ZEBRA := Vector2(4.70, 6.70)
const STOP := Vector2(7.30, 7.62)
const PAN: Color = Color("#9d99a5")
const PAN_JOINT: Color = Color("#75717e")

const ASPHALT: Color = Color("#63668b")
# Repairs are the same asphalt, newer or older, with a thin line of tar round them.
const PATCH_DARK: Color = Color("#606389")
const PATCH_LIGHT: Color = Color("#6b6e92")
const TAR_SEAM: Color = Color("#54567a")
# Alpha < 0.75 flags thermoplastic road paint in asphalt.gdshader while remaining opaque.
const ROAD_YELLOW: Color = Color(1.0, 0.7922, 0.3490, 0.5)
const ROAD_WHITE: Color = Color(1.0, 0.9490, 0.7843, 0.5)

const PATH: Color = Color("#b1a49e")
const WALK_JOINT: Color = Color("#8f8481")
const RAMP_TINT: Color = Color("#c2b4a4")
const DOMES: Color = Color("#c2a063")
const CURB: Color = Color("#bcb8bc")
const CURB_SIDE: Color = Color("#908c94")
const GRASS: Color = Color("#6bad5bd9")  # opaque turf tag in outdoors.gdshader
const PALE: Color = Color("#fff2c8")
const INK: Color = Color("#322842")
const PAINT: Color = Color("#ffca59")
const COLLAR_CONCRETE: Color = Color("#9e99a2")
# Alpha .94 is iron underfoot: no puddle stands on it (outdoors.gdshader).
const IRON_DARK: Color = Color("#373547", .94)
const IRON_MID: Color = Color("#4e5164", .94)
const IRON_HI: Color = Color("#686c80", .94)
const BRASS_MID: Color = Color("#dca43d")
const BRASS_DARK: Color = Color("#8d6522")

var manholes: Array[Vector2] = []
var _road: Batch = Batch.new()
var _marks: Batch = Batch.new()
var _prop: Batch = Batch.new()
var _turn_road: Batch = Batch.new()  # corners know how deep they lie, so nothing lays these over the land
var _turn_walk: Batch = Batch.new()
var _land: RefCounted
var _panels := {}                    # by square of town: where the dimpled panels lie, and the weeds
var _weeds := {}
var _solid: StaticBody3D = StaticBody3D.new()
var _plan: RefCounted                # where the gutters run and the storm inlets stand
var _inlets: Dictionary = {}         # by kerb: how far along it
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
	_land = app.terrain
	for inlet in _plan.inlets:
		var level: bool = inlet.along.y == 0.0
		var at: Vector2 = inlet.at if level else Vector2(inlet.at.y, inlet.at.x)
		var key: Vector2i = _kerb_key(level, at.y)
		if not _inlets.has(key):
			_inlets[key] = []
		_inlets[key].append(at.x)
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
	# 742's lawn, walks and drive go into this same batch, at the end (town/home/home.gd).
	# The other holes are commercial forecourts, and thin parking/playground pads owned by sibling modules.
	var home_built: bool = app.get("house") != null and app.house.has_node("front-porch/ground")
	if home_built:
		_grass_holes.append(Rect2(-2.5, -18.0, 19.5, 29.08))
		_drives.append(Home.DRIVE)
	if roads.has("stairwell"):
		_grass_holes.append(roads.stairwell)
		var roof: Rect2 = roads.shelter_roof
		var centre := roof.get_center()
		_block(Vector3(centre.x, G - roads.roof_depth * .5, centre.y),
				Vector3(roof.size.x, roads.roof_depth, roof.size.y))
	for fc: Rect2 in _forecourts:
		_grass_holes.append(fc)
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

	for turn: RefCounted in _land.turns:
		_corner(turn)
	_copies("Dimpled panels", _dimples(), _panels, app.landscape.outdoors, 60.0)
	_copies("Joint weeds", _weed(), _weeds, app.landscape.outdoors, 38.0)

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
	_entry_walk(-128.0, -22.0, -10.06, 2.75, [], true)
	# From the commons' yard doors to the corner of the nearer play pad.
	_grass_holes.append(Rect2(-109.255, -21.4, 2.75, 7.14))
	_entry_walk(-107.88, -21.4, -14.26, 2.75, [], true)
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
	_works_apron(lots)
	_build_disjoint_grass(xs, zs)
	if home_built:
		Home.grounds(self, app.house, _marks)

	# Fill the shoulders on either side of the narrower restroom wing.
	for x_wing: float in [2.75, 9.25]:
		_block(Vector3(x_wing, G + 1.4, 72.81), Vector3(1.1, 2.8, 5.18))
	app.terrain.lift_children(_solid)
	_perimeter()

	# The two ground surfaces span the town. Receive shadows without
	# drawing the entire street grid into every indoor light's shadow map.
	_road.bake(self, "Street surface", app.landscape.asphalt, 0.0, false)
	_marks.bake(self, "Walking paths", app.landscape.outdoors, 0.0, false)
	_turn_road.bake(self, "Street corners", app.landscape.asphalt, 0.0, false)
	_turn_walk.bake(self, "Walk corners", app.landscape.outdoors, 0.0, false)
	_prop.bake(self, "Street signs", app.landscape.outdoors, 0.0)
	Ironwork.new().build(self, _plan, app.landscape.outdoors)
	_road = null
	_marks = null
	_prop = null
	_turn_road = null
	_turn_walk = null
	_panels.clear()
	_weeds.clear()
	_drives.clear()
	_grass_holes.clear()


func _hash_u32(a: int, b: int, salt: int) -> int:
	var h: int = (a * 374761393 + b * 668265263 + salt * 1442695041) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return h ^ (h >> 16)


func _concrete_tint(ix: int, iz: int, salt: int, base: Color = PATH) -> Color:
	var h: int = _hash_u32(ix, iz, salt)
	if h % 13 == 0:
		return base.lightened(0.02)
	var step_idx: int = (h % 7) - 3
	var delta: float = float(step_idx) * 0.005   # more, and one square looks like a trapdoor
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
	if has_w and has_e and has_n and has_s and ((i + j) % 3 == 1):
		var box_r: float = 0.39
		holes.append(Rect2(x - box_r, z - box_r, box_r * 2.0, box_r * 2.0))
		_manhole_cover(x, z)
	# The four corners of the town have a square of their own. Elsewhere only the middle is left to fill.
	for turn: RefCounted in _land.turns:
		if not turn.block and turn.centre.is_equal_approx(Vector2(x, z)):
			holes.append(Rect2(x, z, LANE, LANE) if turn.way == Vector2.ONE else
					Rect2(x + minf(turn.way.x, 0.0) * LANE, z + minf(turn.way.y, 0.0) * LANE, LANE, LANE))
	for p: Rect2 in _cut_rects(Rect2(x - LANE, z - LANE, LANE * 2.0, LANE * 2.0), holes):
		_quad_up(_road, p.position.x, p.position.y, p.end.x, p.end.y, ROAD_RISE, ASPHALT)

	# On the edge of town the far kerb and its walk go straight past the side street.
	var n: float = EDGE if has_n else 0.0
	var s: float = EDGE if has_s else 0.0
	var w: float = EDGE if has_w else 0.0
	var e: float = EDGE if has_e else 0.0
	if not has_w:
		_far_side(false, x, -1.0, z, n, s)
	if not has_e:
		_far_side(false, x, 1.0, z, n, s)
	if not has_n:
		_far_side(true, z, -1.0, x, w, e)
	if not has_s:
		_far_side(true, z, 1.0, x, w, e)


func _far_side(hor: bool, line: float, side: float, middle: float, before: float, after: float) -> void:
	var from: float = middle - before
	var to: float = middle + after
	_gutter(hor, line + side * LANE, line + side * 3.50, from, to, [])
	var ramps: Array[Vector2] = []
	for way: float in [-1.0, 1.0]:
		if (before if way < 0.0 else after) > 0.0:
			var a: float = middle + way * Terrain.DROPPED[0]
			var b: float = middle + way * EDGE
			ramps.append(Vector2(minf(a, b), maxf(a, b)))
			_panel(hor, line, side, middle + way * (Terrain.DROPPED[1] + EDGE) * 0.5)
	_kerb(hor, line, side, from, to, ramps, [])
	_sidewalk_run(hor, minf(line + side * 3.60, line + side * 5.90), maxf(line + side * 3.60, line + side * 5.90),
			from, to, side, [])


# One straight kerb, flush with the walk along `ramps` and open at `gaps`.
func _kerb(hor: bool, line: float, side: float, from: float, to: float, ramps: Array[Vector2], gaps: Array[Vector2]) -> void:
	var lat0: float = minf(line + side * 3.50, line + side * 3.60)
	var lat1: float = maxf(line + side * 3.50, line + side * 3.60)
	for ramp: Vector2 in ramps:
		for part: Vector2 in _cut_1d(ramp.x, ramp.y, gaps):
			_marks_slab_oriented(hor, lat0, lat1, part.x, part.y, KERB_FOOT, RAMP_CURB_RISE, CURB.darkened(0.04), CURB_SIDE, 15)
	for part: Vector2 in _cut_1d(from, to, gaps + ramps):
		_marks_slab_oriented(hor, lat0, lat1, part.x, part.y, KERB_FOOT, CURB_RISE, CURB, CURB_SIDE, 15)


# A corner of a crossing: road, gutter, kerb and walk in rings about the middle of the kerb's arc.
func _corner(turn: RefCounted) -> void:
	const JOINT: float = 0.012     # radians, so a joint is widest at the kerb
	var stand: float = Terrain.DROPPED_ROUND[1] / Terrain.TURN
	var stops: PackedFloat32Array = turn.angles()
	var joints: Array = [stand, PI * 0.5 - stand] if turn.block else [PI * 0.25]
	var cuts: Array = Array(stops)
	for at: float in joints:
		cuts.append(at + JOINT)
	cuts.append(PI * 0.25 + JOINT * 0.5)      # a joint in the gutter
	cuts.sort()
	var seed_at: Vector2 = turn.centre + turn.way
	var walk: int = turn.FACE + 1
	for k: int in cuts.size() - 1:
		var a: float = cuts[k]
		var b: float = cuts[k + 1]
		if b - a < 0.0001:
			continue
		var mid: float = (a + b) * 0.5
		var out: Vector2 = turn.way * Vector2(cos(mid), sin(mid))      # away from the road
		var flat: bool = turn.block and minf(mid, PI * 0.5 - mid) < stand
		var pan_joint: bool = mid > PI * 0.25 and mid < PI * 0.25 + JOINT * 0.5
		_ring(_turn_road, turn, 0, a, b, ROAD_RISE, ROAD_RISE, true, ASPHALT)
		_ring(_turn_road, turn, 1, a, b, ROAD_RISE, ROAD_RISE, true,
				PAN_JOINT if pan_joint else _concrete_tint(roundi(seed_at.x), roundi(seed_at.y) + int(mid > PI * 0.25), 31, PAN))
		# The kerb: its face, its top and the hair of it that shows above the walk.
		var top: float = RAMP_CURB_RISE if flat else CURB_RISE
		var f0: Vector3 = _land.turn_point(turn, turn.FACE, a, true) + Vector3.UP * KERB_FOOT
		var f1: Vector3 = _land.turn_point(turn, turn.FACE, b, true) + Vector3.UP * KERB_FOOT
		var g0: Vector3 = _land.turn_point(turn, turn.FACE, a, false) + Vector3.UP * top
		var g1: Vector3 = _land.turn_point(turn, turn.FACE, b, false) + Vector3.UP * top
		_facing(_turn_walk, f0, f1, g1, g0, CURB_SIDE, -out)
		_ring(_turn_walk, turn, turn.FACE, a, b, top, top, false, CURB.darkened(0.04) if flat else CURB)
		if not flat:
			var h0: Vector3 = _land.turn_point(turn, walk, a, false)
			var h1: Vector3 = _land.turn_point(turn, walk, b, false)
			_facing(_turn_walk, h0 + Vector3.UP * WALK_RISE, h1 + Vector3.UP * WALK_RISE, h1 + Vector3.UP * top, h0 + Vector3.UP * top,
					CURB_SIDE, out)
		var joint: bool = joints.any(func(at: float) -> bool: return mid > at and mid < at + JOINT)
		var tint: Color = _concrete_tint(roundi(seed_at.x) + int(mid > PI * 0.25), roundi(seed_at.y) + int(flat), 29,
				RAMP_TINT if flat else PATH)
		if turn.block:
			_ring(_turn_walk, turn, walk, a, b, WALK_RISE, WALK_RISE, false, WALK_JOINT if joint else tint)
			# The slab they all fan out from, with a joint round it.
			var low: Vector3 = _land.turn_point(turn, walk + 2, a, false) + Vector3.UP * WALK_RISE
			var rim: Array = [Terrain.TURN - Terrain.SLOPE, Terrain.TURN - Terrain.SLOPE - 0.022].map(func(r: float) -> Array:
				return [a, b].map(func(angle: float) -> Vector3: return _land._sunken(turn.spot(r, angle), false) + Vector3.UP * WALK_RISE))
			_facing(_turn_walk, rim[0][0], rim[0][1], rim[1][1], rim[1][0], WALK_JOINT)
			_facing(_turn_walk, rim[1][0], rim[1][1], _land.turn_point(turn, walk + 2, b, false) + Vector3.UP * WALK_RISE, low,
					_concrete_tint(roundi(seed_at.x), roundi(seed_at.y), 47))
		else:
			_ring(_turn_walk, turn, walk, a, b, WALK_RISE, WALK_RISE, false, WALK_JOINT if joint else tint)
		# The edge of the last slab, down to the lawn.
		var last: int = 5 if turn.block else 4
		var e0: Vector3 = _land.turn_point(turn, last, a, false)
		var e1: Vector3 = _land.turn_point(turn, last, b, false)
		_facing(_turn_walk, e0 + Vector3.UP * SKIRT_LOW, e1 + Vector3.UP * SKIRT_LOW, e1 + Vector3.UP * WALK_RISE, e0 + Vector3.UP * WALK_RISE,
				CURB_SIDE, out)
	if turn.block:
		for angle: float in [Terrain.DROPPED_ROUND[0] * 0.5 / Terrain.TURN, PI * 0.5 - Terrain.DROPPED_ROUND[0] * 0.5 / Terrain.TURN]:
			var at: Vector2 = turn.spot(Terrain.TURN - 0.45, angle)
			_panel_at(at, (turn.centre - at).normalized())


# The band between one ring and the next.
func _ring(batch: Batch, turn: RefCounted, ring: int, a: float, b: float, rise0: float, rise1: float, road: bool, tint: Color) -> void:
	_facing(batch, _land.turn_point(turn, ring, a, road) + Vector3.UP * rise0, _land.turn_point(turn, ring, b, road) + Vector3.UP * rise0,
			_land.turn_point(turn, ring + 1, b, road) + Vector3.UP * rise1, _land.turn_point(turn, ring + 1, a, road) + Vector3.UP * rise1, tint)
	if not road:
		# Lit as one flat slab. The light would pick out every fold of the twisted ramps.
		for k: int in range(maxi(0, batch._normals.size() - 6), batch._normals.size()):
			if batch._normals[k].y > 0.9:
				batch._normals[k] = Vector3.UP


# A four-sided face turned up, or out along `out` in plan if it stands. Two of its corners may be one.
func _facing(batch: Batch, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, out := Vector2.ZERO) -> void:
	var to := Vector3(out.x, 0.0, out.y) if out else Vector3.UP
	for part: Array in [[a, b, c], [a, c, d]]:
		var normal: Vector3 = (part[1] - part[0]).cross(part[2] - part[0])
		if normal.length_squared() < 1e-12:
			continue
		if normal.dot(to) > 0.0:
			batch.face(part[0], part[1], part[2], tint)
		else:
			batch.face(part[0], part[2], part[1], tint)


# --- dimpled panels -------------------------------------------------------------------------------

# At the foot of a dropped kerb on a straight street, in line with a zebra.
func _panel(hor: bool, line: float, side: float, along: float) -> void:
	var at := Vector2(along, line + side * 3.95) if hor else Vector2(line + side * 3.95, along)
	_panel_at(at, Vector2(0.0, side) if hor else Vector2(side, 0.0))


func _panel_at(at: Vector2, inward: Vector2) -> void:
	var key := Vector2i((at / Ironwork.AREA).floor())
	if not _panels.has(key):
		_panels[key] = [] as Array[Transform3D]
	var side := inward.orthogonal() * 0.4
	var middle: Vector3 = _land._sunken(at, false)
	var x: Vector3 = ((_land._sunken(at + side, false) - _land._sunken(at - side, false)) as Vector3).normalized()
	var z: Vector3 = ((_land._sunken(at + inward * 0.25, false) - _land._sunken(at - inward * 0.25, false)) as Vector3).normalized()
	_panels[key].append(Transform3D(x, z.cross(x), z, middle + Vector3.UP * WALK_RISE))


func _dimples() -> Batch:
	var b := Batch.new()
	const WIDE := 0.98
	const DEEP := 0.56
	const THICK := 0.008
	const SIDES := 10
	b.box(Vector3(0, THICK * 0.5 - 0.005, 0), Vector3(WIDE, THICK + 0.01, DEEP), DOMES)
	for i: int in 7:
		for j: int in 4:
			var at := Vector3((i - 3.0) * 0.14, THICK, (j - 1.5) * 0.14)
			for k: int in SIDES:
				var p := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / SIDES)
				var q := Vector3.RIGHT.rotated(Vector3.UP, TAU * (k + 1) / SIDES)
				var up := Vector3.UP * 0.012
				b.face(at + p * 0.044, at + q * 0.044, at + q * 0.030 + up, DOMES.darkened(0.12), at + p * 0.030 + up)
				b.face(at + up, at + p * 0.030 + up, at + q * 0.030 + up, DOMES.lightened(0.16))
	return b


# A tuft of narrow blades that lean apart.
func _weed() -> Batch:
	const BLADES := 7
	var b := Batch.new()
	for k: int in BLADES:
		var turn := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / BLADES + 0.4 * sin(k * 5.0))
		var side := turn.cross(Vector3.UP) * 0.007
		var tall: float = 0.07 + 0.05 * absf(sin(k * 2.3))
		var root := turn * 0.012
		var bend := root + turn * tall * 0.30 + Vector3.UP * tall * 0.72
		var tip := root + turn * tall * 0.75 + Vector3.UP * tall
		var tint: Color = Color(GRASS.darkened(0.10 + 0.06 * (k % 3)), GRASS.a)
		for way: float in [1.0, -1.0]:      # both sides
			b.face(root - side * way, root + side * way, bend + side * way * 0.8, tint, bend - side * way * 0.8)
			b.face(bend - side * way * 0.8, bend + side * way * 0.8, tip, tint)
	# Lit from above like the lawn beside it.
	b._normals.fill(Vector3.UP)
	return b


func _copies(label: String, what: Batch, places: Dictionary, paint: Material, reach: float) -> void:
	var mesh := what.mesh_with(paint)
	for key: Vector2i in places:
		var spots: Array[Transform3D] = places[key]
		var copies := MultiMesh.new()
		copies.transform_format = MultiMesh.TRANSFORM_3D
		copies.mesh = mesh
		copies.instance_count = spots.size()
		for i: int in spots.size():
			copies.set_instance_transform(i, spots[i])
		var part := MultiMeshInstance3D.new()
		part.name = "%s %d %d" % [label, key.x, key.y]
		part.multimesh = copies
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end = reach + copies.get_aabb().size.length() * 0.5
		part.set_meta(&"no_ink", true)
		add_child(part)


func _stretch(line: float, start: float, length_m: float, hor: bool, gi: int, gj: int) -> void:
	var is_home_ev: bool = hor and is_equal_approx(line, 16.98) and is_equal_approx(start, -22.0)
	var mid_crossings: PackedFloat32Array = \
			_plan.crossings(line, start, start + length_m) if hor else PackedFloat32Array()

	# 1. Zebra and stop-line zones at both ends of the stretch, up to 9.60 m from the centres.
	_intersection_approach(hor, line, start, 1.0)
	_intersection_approach(hor, line, start + length_m, -1.0)

	# 2. Mid-block carriageway zones [start + 9.60 .. start + length_m - 9.60].
	var mid_a: float = start + 9.60
	var mid_b: float = start + length_m - 9.60
	var road_cuts: Array[Vector2] = []
	for cx: float in mid_crossings:
		road_cuts.append(Vector2(cx - 4.50, cx + 4.50))
		_midblock_crossing_paint(hor, line, cx)

	var mid_spans: Array[Vector2] = _cut_1d(mid_a, mid_b, road_cuts)
	for span_idx: int in range(mid_spans.size()):
		var seg: Vector2 = mid_spans[span_idx]
		_midblock_road_segment(hor, line, seg.x, seg.y, gi * 11 + span_idx, gj * 13 + (1 if hor else 0), is_home_ev)

	# 3. Straight curbs & concrete-square sidewalks, between the corners.
	var walk_a: float = start + EDGE
	var walk_b: float = start + length_m - EDGE
	for side: float in [-1.0, 1.0]:
		# Roof water passes under the walk in a buried pipe, so nothing cuts the paving.
		var curb_cuts: Array[Vector2] = []
		var pan_cuts: Array[Vector2] = []
		for at: float in _inlets.get(_kerb_key(hor, line + side * 3.50), []):
			if at > start and at < start + length_m:
				# The kerb runs on a little way under the ends of the casting.
				curb_cuts.append(Vector2(at - Ironwork.HOOD + 0.01, at + Ironwork.HOOD - 0.01))
				pan_cuts.append(Vector2(at - Drains.APRON, at + Drains.APRON))
		_gutter(hor, line + side * LANE, line + side * 3.50, walk_a, walk_b, pan_cuts)
		# The kerb is level with the walk at the corners, at the crossings between them and at the drives.
		var ramp_cuts: Array[Vector2] = [Vector2(walk_a, start + Terrain.DROPPED[3]), Vector2(start + length_m - Terrain.DROPPED[3], walk_b)]
		for cx: float in mid_crossings:
			ramp_cuts.append(Vector2(cx - 3.1, cx + 3.1))
			_panel(hor, line, side, cx - 0.5)
			_panel(hor, line, side, cx + 0.5)
		if is_home_ev and side < 0.0:
			ramp_cuts.append_array(_drives)
		_kerb(hor, line, side, walk_a, walk_b, ramp_cuts, curb_cuts)

		# Sidewalk concrete squares.
		var walk_lat0: float = minf(line + side * 3.60, line + side * 5.90)
		var walk_lat1: float = maxf(line + side * 3.60, line + side * 5.90)
		_sidewalk_run(hor, walk_lat0, walk_lat1, walk_a, walk_b, side, [])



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
	_road_rect(hor, minf(lat0, lat1), maxf(lat0, lat1), from, to, tint)


# In-plane intersection crosswalk, buffer, right-hand stop line, and solid yellow approach divider.
# dir = +1.0 steps away from the start intersection; dir = -1.0 steps back from the end intersection.
func _intersection_approach(hor: bool, line: float, centre: float, dir: float) -> void:
	var band := func(from: float, to: float) -> Vector2:
		return Vector2(minf(centre + dir * from, centre + dir * to), maxf(centre + dir * from, centre + dir * to))
	var before: Vector2 = band.call(LANE, ZEBRA.x)
	var zebra: Vector2 = band.call(ZEBRA.x, ZEBRA.y)
	var gap: Vector2 = band.call(ZEBRA.y, STOP.x)
	_road_rect(hor, line - LANE, line + LANE, before.x, before.y, ASPHALT)
	_zebra_band(hor, line, zebra.x, zebra.y)
	_road_rect(hor, line - LANE, line + LANE, gap.x, gap.y, ASPHALT)

	# Approaching traffic drives along -dir toward the intersection.
	# Right-hand lane side in Godot (X east, +Z south):
	# E-W road: westbound (-X, dir=+1) -> north (-Z); eastbound (+X, dir=-1) -> south (+Z) => -dir.
	# N-S road: northbound (-Z, dir=+1) -> east (+X); southbound (+Z, dir=-1) -> west (-X) => +dir.
	var right_lane_sign: float = -dir if hor else dir
	var stop: Vector2 = band.call(STOP.x, STOP.y)
	var app: Vector2 = band.call(STOP.y, 9.60)
	_stop_and_divider_band(hor, line, stop.x, stop.y, app.x, app.y, right_lane_sign)
	_oil(hor, line + right_lane_sign * 1.55, centre + dir * (STOP.y + 2.0))


# Where engines wait. The colour's alpha says how much has dripped there, and the paint draws the spots.
func _oil(hor: bool, lat: float, along: float) -> void:
	const RIM := 12
	var middle := Vector2(along, lat) if hor else Vector2(lat, along)
	for k: int in RIM:
		var p: Vector2 = Vector2.RIGHT.rotated(TAU * k / RIM) * (Vector2(1.9, 0.75) if hor else Vector2(0.75, 1.9))
		var q: Vector2 = Vector2.RIGHT.rotated(TAU * (k + 1) / RIM) * (Vector2(1.9, 0.75) if hor else Vector2(0.75, 1.9))
		_facing(_road, _low(middle, ROAD_RISE + 0.0005), _low(middle + p, ROAD_RISE + 0.0005),
				_low(middle + q, ROAD_RISE + 0.0005), _low(middle + q, ROAD_RISE + 0.0005), ASPHALT)
		_road._colors[_road._colors.size() - 3].a = 0.77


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

	# Cast-iron manholes and water-valve lids sit in one lane and the repairs in the other.
	var h: int = _hash_u32(seed_a, seed_b, 97)
	_wear(hor, line, seg_a, seg_b, h)
	var patch_lane: float = -1.0 if (h % 2 == 0) else 1.0
	for lane_s: float in [-1.0, 1.0]:
		var l0: float = minf(line + lane_s * dash_half, line + lane_s * LANE)
		var l1: float = maxf(line + lane_s * dash_half, line + lane_s * LANE)
		var lane_rect: Rect2 = Rect2(seg_a, l0, seg_len, l1 - l0) if hor else Rect2(l0, seg_a, l1 - l0, seg_len)
		var cutouts: Array[Rect2] = []

		if not is_equal_approx(lane_s, patch_lane) and seg_len >= 19.0:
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


# What the years have done to a street: a patch or two, the trench of a house's new pipe, and lines of
# tar run into its cracks. All of it lies a hair above the asphalt. Where the opening is filmed the
# stretch outside 742 stays clean.
func _wear(hor: bool, line: float, from: float, to: float, h: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = h
	var long: float = to - from
	if long < 12.0:
		return
	var lane: float = -1.0 if h % 2 == 0 else 1.0
	var clean: bool = hor and is_equal_approx(line, 16.98)
	var spot := func(lat: float, along: float) -> Vector2:
		return Vector2(along, line + lat) if hor else Vector2(line + lat, along)
	var fine := func(along: float, reach: float) -> bool:
		return along - reach > from and along + reach < to and not (clean and along > -9.0 and along < 27.0)
	for n: int in 1 + int(long > 45.0):
		var half := Vector2(rng.randf_range(0.40, 0.75), rng.randf_range(0.7, 1.7))
		var at := Vector2(lane * rng.randf_range(1.15, 1.75), rng.randf_range(from + 3.0, to - 3.0))
		if rng.randf() < 0.75 and fine.call(at.y, 2.5):
			_patch(spot, at, half, 0.10, rng)
	if rng.randf() < 0.45:
		# From the kerb out to the main under the crown of the road.
		var along: float = rng.randf_range(from + 4.0, to - 4.0)
		var side: float = -lane
		if fine.call(along, 1.0):
			_patch(spot, Vector2(side * 1.62, along), Vector2(1.42, 0.36), 0.05, rng)
	for n: int in rng.randi_range(1, 2 + int(long > 45.0)):
		var at := Vector2(rng.randf_range(-2.4, 2.4), rng.randf_range(from + 4.0, to - 4.0))
		if not fine.call(at.y, 4.0):
			continue
		var way := Vector2(rng.randf_range(-0.25, 0.25), 1.0) if rng.randf() < 0.7 else Vector2(1.0, rng.randf_range(-0.3, 0.3))
		var points: Array[Vector2] = []
		for k: int in rng.randi_range(6, 11):
			if absf(at.x) > LANE - 0.2:
				break
			points.append(spot.call(at.x, at.y))
			at += way.normalized() * 0.55 + way.orthogonal() * rng.randf_range(-0.16, 0.16)
		_streak(_road, points, 0.022, ROAD_RISE + 0.0008, TAR_SEAM.lightened(0.04))


# A repair with soft corners, a little out of true.
func _patch(spot: Callable, at: Vector2, half: Vector2, soft: float, rng: RandomNumberGenerator) -> void:
	var tint: Color = PATCH_DARK if rng.randf() < 0.65 else PATCH_LIGHT
	var skew: float = rng.randf_range(-0.04, 0.04)
	for ring: Array in [[0.016, 0.0010, TAR_SEAM], [0.0, 0.0020, tint]]:
		var rim := PackedVector2Array()
		for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
			var middle: Vector2 = corner * (half - Vector2.ONE * soft)
			for k: int in 4:
				var arm: Vector2 = Vector2.RIGHT.rotated((k / 3.0) * PI * 0.5) * (soft + ring[0])
				if corner.x * corner.y < 0.0:
					arm = Vector2(arm.y, arm.x)
				var p: Vector2 = middle + arm * corner
				rim.append(spot.call(at.x + p.x + p.y * skew, at.y + p.y))
		_flat_shape(_road, rim, ROAD_RISE + ring[1], ring[2])


# A flat shape with no hollows in its outline.
func _flat_shape(batch: Batch, rim: PackedVector2Array, rise: float, tint: Color) -> void:
	for k: int in range(1, rim.size() - 1):
		_facing(batch, _low(rim[0], rise), _low(rim[k], rise), _low(rim[k + 1], rise), _low(rim[k + 1], rise), tint)


static func _low(p: Vector2, rise: float) -> Vector3:
	return Vector3(p.x, G + rise, p.y)


# A thin line that runs out to a point at both ends.
func _streak(batch: Batch, points: Array[Vector2], half: float, rise: float, tint: Color) -> void:
	for k: int in points.size() - 1:
		var sides: Array[Vector2] = []
		for n: int in [k, k + 1]:
			var way: Vector2 = (points[mini(n + 1, points.size() - 1)] - points[maxi(n - 1, 0)]).normalized().orthogonal()
			sides.append(way * half * (0.0 if n == 0 or n == points.size() - 1 else 1.0))
		_facing(batch, _low(points[k] - sides[0], rise), _low(points[k + 1] - sides[1], rise),
				_low(points[k + 1] + sides[1], rise), _low(points[k] + sides[0], rise), tint)


func _oriented_rect(hor: bool, lat0: float, lat1: float, along0: float, along1: float) -> Rect2:
	var u0: float = minf(lat0, lat1)
	var u1: float = maxf(lat0, lat1)
	var v0: float = minf(along0, along1)
	var v1: float = maxf(along0, along1)
	if hor:
		return Rect2(v0, u0, v1 - v0, u1 - u0)
	return Rect2(u0, v0, u1 - u0, v1 - v0)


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
		if holes.is_empty():
			_age(sq_rect, side, hor)

		if k < count - 1:
			var j0: float = along0 + float(k + 1) * step_m - joint_half
			var j1: float = along0 + float(k + 1) * step_m + joint_half
			var j_rect: Rect2 = _oriented_rect(hor, lat0, lat1, j0, j1)
			for jp: Rect2 in _cut_rects(j_rect, holes):
				_slab(_marks, jp.position.x, jp.position.y, jp.end.x, jp.end.y,
						SKIRT_LOW, WALK_RISE, WALK_JOINT, CURB_SIDE, outer_mask)


# One slab in a dozen has cracked, and weeds find a few of the joints.
func _age(slab: Rect2, side: float, hor: bool) -> void:
	var h: int = _hash_u32(roundi(slab.position.x * 4.0), roundi(slab.position.y * 4.0), 19)
	var rng := RandomNumberGenerator.new()
	rng.seed = h
	if h % 13 == 0 and slab.size.x > 1.5 and slab.size.y > 1.5:
		# From one edge across to the next, with a branch.
		var a := slab.position + slab.size * Vector2(rng.randf_range(0.2, 0.8), 0.0)
		var b := slab.position + slab.size * Vector2(1.0 if h % 2 else 0.0, rng.randf_range(0.45, 0.95))
		var points: Array[Vector2] = [a]
		for k: int in range(1, 6):
			points.append(a.lerp(b, k / 6.0) + (b - a).orthogonal().normalized() * rng.randf_range(-0.09, 0.09))
		points.append(b)
		_streak(_marks, points, 0.009, WALK_RISE + 0.0008, WALK_JOINT)
		var fork: Array[Vector2] = [points[3], points[3] + (b - a).rotated(0.9) * 0.16, points[3] + (b - a).rotated(0.6) * 0.34]
		_streak(_marks, fork, 0.007, WALK_RISE + 0.0008, WALK_JOINT)
	if h % 9 == 1:
		# At the back of the walk or in the joint across it, never where feet have worn it bare.
		var lat: float = rng.randf_range(0.02, 0.30) if h % 2 else rng.randf_range(0.85, 0.99)
		var at := Vector2(slab.position.x, slab.position.y + slab.size.y * (lat if side < 0.0 else 1.0 - lat)) if hor \
				else Vector2(slab.position.x + slab.size.x * (lat if side < 0.0 else 1.0 - lat), slab.position.y)
		var key := Vector2i((at / Ironwork.AREA).floor())
		if not _weeds.has(key):
			_weeds[key] = [] as Array[Transform3D]
		_weeds[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.25)),
				_land._sunken(at, false) + Vector3.UP * 0.006))


# How far the front of a porch stands from its plot. Walls you can walk behind start a little further out.
func _porch_edge(lot: Dictionary) -> float:
	return Grammar.PORCH_REACH + Grammar.FACE if lot["special"] else Grammar.PORCH_SHORT


# A walk leads from a door to a pavement, and both hide its ends. One that stops in a lawn shows its north end.
func _entry_walk(cx: float, z0: float, z1: float, width: float, holes: Array[Rect2], in_lawn := false) -> void:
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
					SKIRT_LOW, WALK_RISE, tint, CURB_SIDE, 13 if in_lawn and k == 0 else 12)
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


# Dimensional cast-iron municipal manhole cover in a 0.78 x 0.78 m road cutout. The asphalt runs right up to
# its round frame.
func _manhole_cover(cx: float, cz: float) -> void:
	const SIDES := 16
	manholes.append(Vector2(cx, cz))
	var box_r: float = 0.39
	var r_collar: float = 0.335
	var r_inner: float = 0.278
	var r_hub: float = 0.068
	var y_road: float = G + ROAD_RISE
	var y_rim: float = G + 0.0160
	var y_lid: float = G + 0.0130
	var y_hub: float = G + 0.0172

	for k: int in SIDES:
		var d0: Vector2 = Vector2.from_angle(TAU * k / SIDES)
		var d1: Vector2 = Vector2.from_angle(TAU * (k + 1) / SIDES)
		var q0: Vector2 = d0 * box_r / maxf(absf(d0.x), absf(d0.y))
		var q1: Vector2 = d1 * box_r / maxf(absf(d1.x), absf(d1.y))

		var sq0: Vector3 = Vector3(cx + q0.x, y_road, cz + q0.y)
		var sq1: Vector3 = Vector3(cx + q1.x, y_road, cz + q1.y)
		var co0: Vector3 = Vector3(cx + d0.x * r_collar, y_road, cz + d0.y * r_collar)
		var co1: Vector3 = Vector3(cx + d1.x * r_collar, y_road, cz + d1.y * r_collar)

		_road.face(co0, co1, sq1, ASPHALT, sq0)

		# Raised cast-iron outer ring wall, top flange, and inner drop wall to recessed lid.
		var ro0: Vector3 = Vector3(co0.x, y_rim, co0.z)
		var ro1: Vector3 = Vector3(co1.x, y_rim, co1.z)
		var ri0: Vector3 = Vector3(cx + d0.x * r_inner, y_rim, cz + d0.y * r_inner)
		var ri1: Vector3 = Vector3(cx + d1.x * r_inner, y_rim, cz + d1.y * r_inner)
		var li0: Vector3 = Vector3(ri0.x, y_lid, ri0.z)
		var li1: Vector3 = Vector3(ri1.x, y_lid, ri1.z)

		_marks.face(co1, co0, ro0, INK, ro1)
		_marks.face(ri0, ri1, ro1, IRON_HI if k / 2 % 2 == 0 else IRON_MID, ro0)
		_marks.face(li0, li1, ri1, INK, ri0)

		# Recessed lid around a raised central stiffening hub.
		var ho0: Vector3 = Vector3(cx + d0.x * r_hub, y_lid, cz + d0.y * r_hub)
		var ho1: Vector3 = Vector3(cx + d1.x * r_hub, y_lid, cz + d1.y * r_hub)
		var hi0: Vector3 = Vector3(ho0.x, y_hub, ho0.z)
		var hi1: Vector3 = Vector3(ho1.x, y_hub, ho1.z)
		var lid_col: Color = IRON_DARK if k / 2 % 2 == 0 else IRON_MID.darkened(0.12)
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


func _perimeter() -> void:
	for x_lim: float in [-254.0, 314.0]:
		_block(Vector3(x_lim, 4.0, 89.0), Vector3(0.3, 15.0, 506.0))
	_block(Vector3(30.0, 4.0, 342.0), Vector3(568.0, 15.0, 0.3))
	# The north boundary returns along the two sides of the fenced yard.
	var west := Site.YARD.position.x
	var east := Site.YARD.end.x
	var north := Site.YARD.end.y
	_block(Vector3((west-254)*.5,4,north), Vector3(west+254,15,.3))
	_block(Vector3((east+314)*.5,4,north), Vector3(314-east,15,.3))
	for side: float in [west, east]:
		_block(Vector3(side,4,Site.YARD.get_center().y), Vector3(.3,15,Site.YARD.size.y))
	_block(Vector3(Site.ENTRY.x,4,Site.YARD.position.y), Vector3(Site.YARD.size.x,15,.3))


# The valley north of the street is normally scenery. Continue the slab
# to the works fence, including the seam between 7G and the office.
func _works_apron(lots: Array) -> void:
	var yard := Site.YARD
	var centre := yard.get_center()
	_block(Vector3(centre.x,G-.5,centre.y), Vector3(yard.size.x,1, yard.size.y))
	yard.end.y = Site.ROAD - 5.90
	var gaps: Array[Rect2] = [
		Rect2(162.13, Site.ENTRY.z, 10.44, 7.93), Rect2(183.73, Site.ENTRY.z, 8.14, 5.07),
		Rect2(Site.ENTRY.x-1.4, Site.ENTRY.z+.065, 2.8, yard.end.y-Site.ENTRY.z-.065)]
	for lot: Dictionary in lots:
		if lot.id in Site.ROOMS:
			gaps.append(lot.rect)
	for slab: Rect2 in _cut_rects(yard, gaps):
		_quad_up(_marks, slab.position.x, slab.position.y, slab.end.x, slab.end.y, .003, ASPHALT)
	# The maintenance road continues through the locked gate to the turbines.
	_quad_up(_marks, 153, -232, 161, yard.position.y, .003, ASPHALT)


func _build_disjoint_grass(xs: PackedFloat32Array, zs: PackedFloat32Array) -> void:
	var x_min: float = xs[0] - 5.90
	var x_max: float = xs[xs.size() - 1] + 5.90
	var z_min: float = zs[0] - 5.90
	var z_max: float = zs[zs.size() - 1] + 5.90

	# Outer 4.10 m perimeter verge between the outer boulevard sidewalks and the river valley at LIMITS.
	_quad_up(_marks, -254.0, -164.0, Site.YARD.position.x, z_min, GRASS_RISE, GRASS)
	_quad_up(_marks, Site.YARD.end.x, -164.0, 314.0, z_min, GRASS_RISE, GRASS)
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


func _street_sign(x: float, z: float, street: String, avenue: String) -> void:
	var post_col: Color = Color("#636172")
	var plate_col: Color = Color("#15786a")
	_prop.frame = Transform3D(Basis.IDENTITY, Vector3(x, G, z))
	# Grounded cast-iron base collar, post shaft, and cap finial.
	_prop.box(Vector3(0.0, 0.045, 0.0), Vector3(0.155, 0.09, 0.155), IRON_DARK)
	_prop.box(Vector3(0.0, 0.135, 0.0), Vector3(0.112, 0.09, 0.112), post_col.darkened(0.14))
	_prop.box(Vector3(0.0, 1.44, 0.0), Vector3(0.075, 2.52, 0.075), post_col)
	_prop.box(Vector3(0.0, 2.755, 0.0), Vector3(0.075, 0.11, 0.075), post_col)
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
