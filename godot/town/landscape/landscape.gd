extends Node3D
## Residential front, side and back gardens in each building's entry frame (+Z faces the street).

const Batch = preload("res://town/exteriors/batch.gd")
const Seasons := preload("res://town/seasons/landscape.gd")
const Layers = preload("res://lib/layers.gd")

const BARK := Color("#68402c")
const PALE_BARK := Color("#b8ac99")
const CEDAR := Color("#9c5a38")
const REDWOOD := Color("#824432")
const HONEY := Color("#c28750")
const WEATHERED := Color("#b7977d")
const IVORY := Color("#f9efd6")
const CREAM := Color("#ffedbe")
const STONE := Color("#b49a8c")
const LIMESTONE := Color("#dfd5c5")
const CLAY := Color("#bc5d3e")
const BRICK := Color("#a85240")
const SOIL := Color("#4c3228")
const MULCH := Color("#634332")
const CONCRETE := Color("#a9abb8")
const IRON := Color("#3b384a")
const STEEL := Color("#6d7788")
const GALVANIZED := Color("#b8c2cb")
const BRASS := Color("#d8a944")
const RUBBER := Color("#252433")
const RECYCLE_BLUE := Color("#2d639b")
const HOSE_GREEN := Color("#338b4c")
const WATER_BLUE := Color("#74bad6")

const OAK_GREENS := [
	Color("#357a46"), Color("#488236"), Color("#3f924f"),
	Color("#5d8c38"), Color("#34785e"), Color("#6ca142"),
]
const PINE_GREENS := [
	Color("#2b6857"), Color("#347551"), Color("#295c4e"), Color("#3d7d63"),
]
const ORCHARD_TINTS := [
	Color("#c65b77"), Color("#d6893c"), Color("#74ad44"), Color("#b8546e"),
]
const SHRUB_GREENS := [
	Color("#347644"), Color("#448036"), Color("#39854d"),
	Color("#588637"), Color("#32725b"), Color("#4e9140"),
]
const PETALS := [
	Color("#ef688b"), Color("#ffcc53"), Color("#df594e"),
	Color("#fff0d4"), Color("#ae8be1"), Color("#f48c46"),
]
const CLOTH_TINTS := [
	Color("#fff4dc"), Color("#7ec4e6"), Color("#f07c6c"),
	Color("#f7cf5c"), Color("#b996df"), Color("#8ad1a0"),
]
const MOWER_TINTS := [
	Color("#d64436"), Color("#3b8e48"), Color("#e0722e"),
]

# Jobs that show from the street. The first two are the variants of _yard_work.
const JOBS := ["mowing", "raking", "firewood", "watering"]

# Keep private yard geometry clear of the 6.0..7.5 m municipal streetscape strip,
# entry walks, west roof-drain channels, neighbouring walls and special compounds.
const ROAD_CLEAR := 7.72
const TREE_ROAD_CLEAR := 8.85
const WALK_HALF_CLEAR := 1.3    # misses the porch posts, 1.08 m from the middle of the door
const DRAIN_HALF_CLEAR := 0.76
const NEIGHBOR_WALL_CLEAR := 1.14

# Planting that belongs to a block and not to one house, in world x and z. _yard plants each house by
# itself, which left 38 m of bare lawn through the middle of the block behind 742.
const BACK_GARDENS := {
	"D2": {
		# Both ends, height, wood. The boards face right of the run. A side fence stops 2.5 m short of the
		# back one, and the back one has a gap, so the way through stays open.
		fences = [
			[-14.0, -32.1, 2.0, -32.1, 1.8, HONEY],
			[13.5, -32.3, 2.2, -32.3, 1.7, WEATHERED],
			[16.0, -32.0, 36.9, -32.0, 1.76, CEDAR],
			[54.0, -32.2, 37.1, -32.2, 1.82, HONEY],
			[-11.5, -29.6, -11.5, -18.1, 1.8, HONEY],
			[19.2, -17.6, 19.2, -29.2, 1.66, WEATHERED],
			[32.4, -29.7, 32.4, -13.6, 1.74, HONEY],
			[45.4, -14.8, 45.4, -29.4, 1.8, CEDAR],
			[2.0, -44.0, 2.0, -34.6, 1.72, WEATHERED],
			[37.0, -34.6, 37.0, -44.0, 1.8, HONEY],
		],
		# Crown radius, then species as in _tree.
		trees = [
			[-13.3, -30.9, 2.0, 2], [-7.5, -33.9, 2.5, 0], [0.4, -30.4, 2.1, 1], [8.0, -34.3, 2.7, 2],
			[17.4, -30.4, 2.3, 0], [24.5, -33.8, 2.6, 3], [34.3, -30.2, 2.0, 1], [41.0, -34.1, 2.7, 0],
			[49.5, -30.6, 2.3, 2], [-5.4, -23.6, 1.9, 1], [36.6, -20.4, 2.3, 0],
		],
		# Half width and height. They hide the ends of the fences and break up the long runs.
		shrubs = [
			[-12.2, -27.4, 0.5, 0.85], [-12.1, -26.3, 0.36, 0.6], [-12.2, -20.6, 0.46, 0.75],
			[-11.4, -17.5, 0.42, 0.9], [-11.4, -30.1, 0.4, 0.8], [-3.3, -31.4, 0.5, 0.7],
			[5.6, -31.6, 0.55, 0.95], [6.8, -31.5, 0.4, 0.6], [12.9, -31.5, 0.45, 0.85],
			[16.6, -31.2, 0.5, 0.95], [19.3, -29.8, 0.45, 0.8], [19.1, -17.0, 0.4, 0.75],
			[26.2, -31.3, 0.5, 0.8], [27.4, -31.4, 0.38, 0.55], [32.5, -13.0, 0.42, 0.85],
			[31.7, -24.5, 0.5, 0.8], [39.6, -31.4, 0.55, 0.9], [45.3, -30.1, 0.42, 0.8],
			[46.1, -20.2, 0.5, 0.75], [52.4, -31.5, 0.45, 0.8],
		],
		# Stepping stones from one street to the other, through the gap in the back fence.
		path = [
			Vector2(16.3, -61.3), Vector2(16.8, -46.0), Vector2(14.8, -32.2), Vector2(17.5, -17.6), Vector2(18.7, 10.5),
		],
		beds = [[-7.2, -19.5], [-3.9, -19.5]],
		# The two houses beside 742, which _yard skips: helper, x, z, turn, its other arguments.
		things = [
			["_porch_chair", -6.87, 5.95, 0.16],
			["_newspaper", -5.05, 8.9, 2.0],
			["_yard_work", -3.9, 7.6, 0.5, 1],
			["_boot_mat", 38.16, 5.48, 0.0],
			["_scooter", 36.7, 7.9, 2.3, true],
			["_woodpile", 34.0, 2.2, -PI * 0.5],
		],
	},
	"B2": {
		# These frame the manor gates from the school playground. A 12 m slot stays open in line with the gates.
		trees = [
			[-139.0, -55.0, 2.3, 0], [-134.4, -58.0, 2.1, 3], [-117.8, -55.5, 2.3, 0], [-113.6, -51.0, 2.1, 2],
			# The front court, then the gap to the house on the west.
			[-103.6, 2.2, 2.0, 0], [-98.2, 6.0, 2.2, 2], [-111.4, 7.2, 1.7, 3], [-142.1, -3.0, 1.8, 0],
			# These keep Oak Avenue out of the playground.
			[-104.0, -19.0, 2.2, 0], [-99.6, -25.5, 2.4, 2], [-109.7, -27.5, 2.0, 3],
		],
		# The kitchen's yard. Its gate opens on Oak Avenue, clear of the children's paths.
		fences = [
			[-98.8, -12.4, -95.9, -12.4, 1.8, CEDAR],
			[-95.9, -3.3, -98.8, -3.3, 1.8, CEDAR],
			[-95.9, -12.4, -95.9, -9.0, 1.8, CEDAR],
			[-95.9, -6.0, -95.9, -3.3, 1.8, CEDAR],
		],
	},
}

const FAR_RANGE := 216.0
const MID_RANGE := 128.0
const NEAR_RANGE := 74.0

var _far: Batch
var _mid: Batch
var _near: Batch
var _body: StaticBody3D
var _landscape: Seasons
var _rng := RandomNumberGenerator.new()
var _accent: Color
var _leaf: Color

var _road_xs := PackedFloat64Array()
var _road_zs := PackedFloat64Array()
var _lot_rects: Array[Rect2] = []
var _lot_ids := PackedStringArray()
var _exclusions: Array[Rect2] = []
var _placed_local: Array[Rect2] = []

var _cur_xf := Transform3D.IDENTITY
var _cur_id := ""
var _cur_half := 5.0
var _cur_depth := 10.0
var _cur_west_dir := -1.0
var _jobs: Array[String] = []        # what people are busy with in this yard
var _next_door: Array[String] = []   # and in the last one along the street


func _init() -> void:
	set_process(false)
	set_physics_process(false)


func setup(app: Node, roads: Dictionary, plan: Array) -> void:
	var lots: Array = app.terrain.flat_lots(plan)
	set_process(false)
	set_physics_process(false)
	_prepare_plan(roads, lots)

	_landscape = app.landscape
	var paint := _landscape.outdoors

	var blocks := {}
	for item in lots:
		if not (item is Dictionary):
			continue
		var lot: Dictionary = item
		if bool(lot.get("special", false)):
			continue
		var kind_s := String(lot.get("kind", ""))
		if kind_s != "house" and kind_s != "apartment":
			continue
		var bkey := String(lot.get("block", ""))
		if not blocks.has(bkey):
			blocks[bkey] = []
		(blocks[bkey] as Array).append(lot)

	var block_keys: Array[String] = []
	for k in blocks.keys():
		block_keys.append(String(k))
	block_keys.sort()

	for key: String in block_keys:
		_far = Batch.new()
		_mid = Batch.new()
		_near = Batch.new()
		for batch: Batch in [_far, _mid, _near]:
			batch.land = app.terrain
		_body = StaticBody3D.new()
		# Block walking, vehicle and hand contact without offering low planters as teleport floors.
		_body.collision_layer = Layers.FURNITURE | Layers.HAND_WORLD
		_body.collision_mask = 0
		_body.name = "Gardens " + key
		add_child(_body)

		var raw_list: Array = blocks[key]
		for front_name: String in ["north", "south"]:
			var row_lots: Array[Dictionary] = []
			for entry in raw_list:
				var d: Dictionary = entry
				if String(d.get("front", "south")) == front_name:
					row_lots.append(d)
			row_lots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return _as_rect(a.get("rect", Rect2())).position.x < _as_rect(b.get("rect", Rect2())).position.x
			)
			var last_fence := -99
			var last_story := -99
			var last_species := -99
			_jobs = []
			for idx in row_lots.size():
				var state := _yard(row_lots[idx], idx, last_fence, last_story, last_species)
				last_fence = state.x
				last_story = state.y
				last_species = state.z

		_back_gardens(key, float(roads.floor))
		app.terrain.lift_children(_body)
		_far.bake(_body, "Gardens", paint, FAR_RANGE)
		_mid.bake(_body, "Yard props", paint, MID_RANGE)
		_near.bake(_body, "Flowers and trim", paint, NEAR_RANGE)

	_far = null
	_mid = null
	_near = null
	_body = null
	_placed_local.clear()


# Each piece has its own seed, so moving one leaves the others as they were.
func _back_gardens(key: String, ground: float) -> void:
	var plan: Dictionary = BACK_GARDENS.get(key, {})
	for f: Array in plan.get("fences", []):
		var from := Vector3(f[0], ground, f[1])
		var run := Vector3(f[2], ground, f[3]) - from
		_privacy_fence(Transform3D(Basis(Vector3.UP, atan2(-run.z, run.x)), from + run * 0.5), run.length(), f[4], f[5])
	_set_frame(Transform3D(Basis.IDENTITY, Vector3.UP * ground))
	for tree: Array in plan.get("trees", []):
		_rng.seed = hash(tree)
		_tree(Vector3(tree[0], 0.0, tree[1]), tree[2], tree[3], _district_of(key))
	for s: Array in plan.get("shrubs", []):
		_rng.seed = hash(s)
		_leaf = SHRUB_GREENS[_rng.randi() % SHRUB_GREENS.size()]
		_accent = PETALS[_rng.randi() % PETALS.size()]
		_shrub(Vector3(s[0], 0.0, s[1]), Vector3(s[2], s[3], s[2]), _rng.randf() < 0.4)
	var path: Array = plan.get("path", [])
	_rng.seed = hash(path)
	for i in path.size() - 1:
		var from: Vector2 = path[i]
		var run: Vector2 = path[i + 1] - from
		var count := roundi(run.length() / 0.74)
		for j in count:
			var at := from + run * ((j + 0.5) / count) + run.orthogonal().normalized() * _rng.randf_range(-0.09, 0.09)
			_tilted_box(_mid, Transform3D(Basis(Vector3.UP, run.angle_to(Vector2.DOWN) + _rng.randf_range(-0.3, 0.3)),
					Vector3(at.x, 0.005, at.y)), Vector3(_rng.randf_range(0.46, 0.6), 0.05, 0.4),
					LIMESTONE.darkened(_rng.randf_range(0.0, 0.12)))
	for bed: Array in plan.get("beds", []):
		_rng.seed = hash(bed)
		_kitchen_garden(bed[0], bed[1])
	for thing: Array in plan.get("things", []):
		_rng.seed = hash(thing)
		callv(thing[0], [Transform3D(Basis(Vector3.UP, thing[3]), Vector3(thing[1], ground, thing[2]))] + thing.slice(4))


func _prepare_plan(roads: Dictionary, lots: Array) -> void:
	_road_xs = _sorted_coords(roads.get("xs", []) if roads != null else [],
			[-244.0, -166.0, -88.0, -22.0, 62.0, 136.0, 218.0, 304.0])
	_road_zs = _sorted_coords(roads.get("zs", []) if roads != null else [],
			[-154.0, -68.0, 16.98, 95.0, 173.0, 253.0, 332.0])

	_lot_rects.clear()
	_lot_ids.clear()
	for item in lots:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var r := _as_rect(d.get("rect", Rect2()))
		if r.size.x > 0.1 and r.size.y > 0.1:
			_lot_rects.append(r)
			_lot_ids.append(String(d.get("id", "")))

	_exclusions.clear()
	# Special compounds, public greenways, parks, schoolyard and parking courts.
	for zone: Rect2 in [
		Rect2(-3.2, -19.2, 21.8, 34.5),     # 742 Evergreen Terrace yards and driveway
		Rect2(-13.7, -4.5, 11.7, 16.0),     # Flanders house, front garden and garage on the west
		Rect2(33.2, -13.6, 14.5, 25.1),     # Milhouse house, front garden and garage behind
		Rect2(-144.8, -36.8, 51.0, 42.8),   # Springfield Elementary, its commons and north playground
		Rect2(-130.0, -23.0, 4.5, 14.0),    # School playground connector path
		Rect2(-154.5, -122.0, 56.0, 46.5),  # Burns Manor walled grounds
		Rect2(90.5, -10.5, 19.0, 22.5),     # Kwik-E-Mart forecourt and parking
		Rect2(-15.0, 70.5, 44.0, 20.5),     # Moe's Tavern, King Toot's and shop apron
		Rect2(-16.0, 20.0, 68.0, 51.2),     # Market Square and greenway paths
		Rect2(143.5, 102.5, 67.0, 64.5),    # Sector 7G plant, towers and utility yard
		Rect2(-82.0, 100.0, 54.0, 68.0),    # Rose Gardens park
		Rect2(224.0, 178.0, 74.0, 70.0),    # Foundry Park
		Rect2(79.5, 4.5, 6.5, 4.0),         # Shop parallel parking bay (row-10)
		Rect2(74.8, -42.5, 11.2, 8.2),      # Apartment rear parking court (row-12)
	]:
		_exclusions.append(zone)


static func _sorted_coords(raw: Variant, fallback: Array[float]) -> PackedFloat64Array:
	var vals: Array[float] = []
	if raw is Array or raw is PackedFloat64Array or raw is PackedFloat32Array:
		for v in raw:
			vals.append(float(v))
	if vals.is_empty():
		vals.assign(fallback)
	vals.sort()
	var out := PackedFloat64Array()
	for f: float in vals:
		out.append(f)
	return out


static func _as_rect(raw: Variant) -> Rect2:
	if raw is Rect2:
		return raw
	if raw is Array and (raw as Array).size() >= 4:
		var a: Array = raw
		return Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
	return Rect2()


static func _as_vec3(raw: Variant) -> Vector3:
	if raw is Vector3:
		return raw
	if raw is Array and (raw as Array).size() >= 3:
		var a: Array = raw
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO


static func _district_of(block_name: String) -> int:
	if block_name.length() < 2:
		return 1
	var col := clampi(block_name.unicode_at(0) - 65, 0, 6)
	var row := clampi(int(block_name.substr(1)) - 1, 0, 5)
	if col <= 2 and row <= 1:
		return 0   # Northwest Manor & School Hills: crisp pickets, stone walls, pines, rose trellises
	if col >= 2 and col <= 4 and (row == 1 or row == 2):
		return 1   # Evergreen Terrace heartland: classic family lawns, mowers, hoses, clotheslines
	if col <= 2 and row >= 2:
		return 2   # Southwest Rose-Garden ranch belt: split-rail, kitchen gardens, birches, wheelbarrows
	return 3       # Eastside working neighborhoods & courts: practical fences, bin corrals, hardy elms


func _set_frame(xf: Transform3D) -> void:
	_far.frame = xf
	_mid.frame = xf
	_near.frame = xf


# Tests a local-frame horizontal footprint against already placed items in this yard,
# the building shell, front walk, west drain channel, streetscape strips and neighbour lots.
func _spot_ok(
	lx: float, lz: float, hw: float, hd: float,
	pad_local: float = 0.14, road_extra: float = 0.0,
	allow_wall_touch: bool = false, reserve: bool = true
) -> bool:
	var local_box := Rect2(lx - hw, lz - hd, hw * 2.0, hd * 2.0)
	var wall_pad := 0.015 if allow_wall_touch else 0.12
	var house_box := Rect2(-_cur_half - wall_pad, -_cur_depth - wall_pad,
			(_cur_half + wall_pad) * 2.0, _cur_depth + wall_pad * 2.0)
	if local_box.intersects(house_box):
		return false

	# Keep the 1.35 m front walk and porch canopy entry corridor open.
	if absf(lx) - hw < WALK_HALF_CLEAR and lz + hd > -0.08:
		return false

	# Keep the west downspout shoe and open concrete storm channel clear to the street grate.
	var drain_x := _cur_west_dir * (_cur_half - 0.45)
	if absf(lx - drain_x) - hw < DRAIN_HALF_CLEAR and lz + hd > -0.32:
		return false

	for prev: Rect2 in _placed_local:
		if local_box.grow(pad_local).intersects(prev):
			return false

	var wp: Vector3 = _cur_xf * Vector3(lx, 0.0, lz)
	var world_box := Rect2(wp.x - hw, wp.z - hd, hw * 2.0, hd * 2.0)
	var road_lim := ROAD_CLEAR + road_extra
	for rx: float in _road_xs:
		if absf(wp.x - rx) - hw < road_lim:
			return false
	for rz: float in _road_zs:
		if absf(wp.z - rz) - hd < road_lim:
			return false

	for zone: Rect2 in _exclusions:
		if world_box.intersects(zone):
			return false

	for i in _lot_rects.size():
		if _lot_ids[i] == _cur_id:
			continue
		if world_box.intersects(_lot_rects[i].grow(NEIGHBOR_WALL_CLEAR)):
			return false

	if reserve:
		_placed_local.append(local_box)
	return true


# Measures clear side-yard reach to the nearest same-street neighbour on World East and World West.
func _measure_side_gaps(rect: Rect2) -> Vector2:
	var east_gap := 4.6
	var west_gap := 4.6
	for i in _lot_rects.size():
		if _lot_ids[i] == _cur_id:
			continue
		var o: Rect2 = _lot_rects[i]
		if o.end.y < rect.position.y - 6.0 or o.position.y > rect.end.y + 6.0:
			continue
		if o.position.x >= rect.end.x - 0.05:
			east_gap = minf(east_gap, o.position.x - rect.end.x)
		elif o.end.x <= rect.position.x + 0.05:
			west_gap = minf(west_gap, rect.position.x - o.end.x)
	for rx: float in _road_xs:
		if rx > rect.end.x:
			east_gap = minf(east_gap, (rx - ROAD_CLEAR) - rect.end.x + NEIGHBOR_WALL_CLEAR)
		elif rx < rect.position.x:
			west_gap = minf(west_gap, rect.position.x - (rx + ROAD_CLEAR) + NEIGHBOR_WALL_CLEAR)
	var usable_east := clampf(minf(east_gap * 0.58, east_gap - NEIGHBOR_WALL_CLEAR), 0.0, 2.25)
	var usable_west := clampf(minf(west_gap * 0.34, west_gap - NEIGHBOR_WALL_CLEAR), 0.0, 0.85)
	return Vector2(usable_east, usable_west)


# Finds a guaranteed window-free, door-free, quoin-free wall pier matching exteriors.gd's layout.
func _find_wall_pier(
	span: float, is_front: bool, is_house: bool,
	prefer_sign: float, min_width: float, avoid_drain_x: float
) -> float:
	var blocked: Array[Vector2] = []
	var half_span := span * 0.5
	# Corner quoins (0.18 m at both ends).
	blocked.append(Vector2(-half_span, -half_span + 0.24))
	blocked.append(Vector2(half_span - 0.24, half_span))

	if is_front:
		# Central doorway, sconce and porch canopy brackets.
		blocked.append(Vector2(-1.38, 1.38))
		blocked.append(Vector2(avoid_drain_x - 0.42, avoid_drain_x + 0.42))
		var bay := 3.45 if is_house else 2.65
		for side: int in [-1, 1]:
			var run := half_span - 1.95
			if run < 0.94:
				continue
			var bays := maxi(1, roundi(run / bay))
			var bsize := run / float(bays)
			for j in bays:
				var wx := float(side) * (1.37 + (float(j) + 0.5) * bsize)
				var ww := minf(1.45, bsize - (0.72 if is_house else 0.22))
				var pad := ww * 0.5 + (0.36 if is_house else 0.14)
				blocked.append(Vector2(wx - pad, wx + pad))
	else:
		var bay := 3.45 if is_house else 2.65
		var count := maxi(2, floori((span - 1.0) / bay))
		var pitch := (span - 1.0) / float(count)
		var ww := minf(1.45, pitch * 0.61)
		var pad := ww * 0.5 + (0.36 if is_house else 0.14)
		for i in count:
			var wx := pitch * (float(i) - float(count - 1) * 0.5)
			blocked.append(Vector2(wx - pad, wx + pad))

	blocked.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var merged: Array[Vector2] = []
	for seg: Vector2 in blocked:
		if merged.is_empty() or seg.x > merged[merged.size() - 1].y:
			merged.append(seg)
		else:
			merged[merged.size() - 1].y = maxf(merged[merged.size() - 1].y, seg.y)

	var best_x := INF
	var best_score := -INF
	for i in merged.size() - 1:
		var lo := merged[i].y
		var hi := merged[i + 1].x
		var gap_w := hi - lo
		if gap_w < min_width:
			continue
		var mid := (lo + hi) * 0.5
		var score := gap_w + (0.8 if mid * prefer_sign > 0.0 else 0.0)
		if score > best_score:
			best_score = score
			best_x = clampf(mid + prefer_sign * minf(0.18, (gap_w - min_width) * 0.35),
					lo + min_width * 0.5, hi - min_width * 0.5)
	return best_x


func _yard(lot: Dictionary, lot_order: int, prev_fence: int, prev_story: int, prev_species: int) -> Vector3i:
	_cur_id = String(lot.get("id", ""))
	_rng.seed = hash("garden/v2/" + _cur_id)
	_placed_local.clear()
	_next_door = _jobs
	_jobs = []

	var district := _district_of(String(lot.get("block", "D2")))
	var is_flat := String(lot.get("kind", "house")) == "apartment"
	var is_south := String(lot.get("front", "south")) == "south"
	var rect := _as_rect(lot.get("rect", Rect2()))
	var entry := _as_vec3(lot.get("entry", Vector3.ZERO))
	var street_z := float(lot.get("street", entry.z + 12.0))

	_cur_half = rect.size.x * 0.5
	_cur_depth = rect.size.y
	_cur_west_dir = -1.0 if is_south else 1.0
	var east_dir := -_cur_west_dir

	var front_basis := Basis.IDENTITY if is_south else Basis(Vector3.UP, PI)
	_cur_xf = Transform3D(front_basis, entry)
	_set_frame(_cur_xf)

	_accent = PETALS[_rng.randi() % PETALS.size()]
	_leaf = SHRUB_GREENS[_rng.randi() % SHRUB_GREENS.size()]
	_leaf.a = .78

	var front_limit := absf(street_z - entry.z) - ROAD_CLEAR
	var side_gaps := _measure_side_gaps(rect)
	var east_reach := side_gaps.x
	var west_reach := side_gaps.y
	var drain_x := _cur_west_dir * (_cur_half - 0.45)

	# Deliberate neighborhood exceptions: ~24% of houses keep a clean open minimalist front lawn,
	# while ~16% are avid gardener showpieces; consecutive lots never repeat fence, tree or story.
	var archetype := (_rng.randi() + lot_order * 2) % 7
	var minimalist := (not is_flat) and (archetype == 0)
	var gardener := (not is_flat) and (archetype == 3)

	var fence_style := _pick_fence_style(district, is_flat, minimalist, front_limit, prev_fence)
	var tree_species := _pick_tree_species(district, prev_species)
	var story_id := _pick_story(district, is_flat, minimalist, gardener, prev_story)

	var wood_paint := IVORY if (district == 0 or _rng.randf() < 0.62) else CREAM
	if district == 2 and _rng.randf() < 0.45:
		wood_paint = CEDAR.lightened(0.08)
	elif district == 3 and _rng.randf() < 0.52:
		wood_paint = CEDAR

	var tree_side := 1 if _rng.randf() < 0.5 else -1
	if _cur_half < 4.3:
		tree_side = int(east_dir)
	var front_tree_planted := false

	# --- 1. FRONT GARDEN & FOUNDATION ---
	if front_limit >= 1.85:
		var walk_gap := maxf(_rng.randf_range(1.16, 1.42), WALK_HALF_CLEAR + 0.01)
		# Optional white wood lattice trellis on a verified window-free front wall pier.
		var front_trellis_x := INF
		if not is_flat and (gardener or district in [0, 2] or story_id == 4) and _rng.randf() < 0.68:
			front_trellis_x = _find_wall_pier(_cur_half * 2.0, true, true, east_dir, 0.96, drain_x)
			if is_finite(front_trellis_x):
				if _spot_ok(front_trellis_x, 0.22, 0.52, 0.20, 0.08, 0.0, true):
					_lattice_trellis(_cur_xf * Transform3D(Basis.IDENTITY, Vector3(front_trellis_x, 0.0, 0.0)),
							0.88, 2.02, _accent)
					_set_frame(_cur_xf)

		for side: int in [-1, 1]:
			var is_west_side := float(side) * _cur_west_dir > 0.0
			var outer := _cur_half - (1.22 if is_west_side else 0.24)
			var span := outer - walk_gap
			if span < 0.88:
				continue
			var mid_x := float(side) * (outer + walk_gap) * 0.5

			# Front boundary fence / low wall / shrub border (set well back from 6.0..7.5 m streetscape strip).
			if fence_style > 0 and front_limit >= 2.75:
				var fz := front_limit - 0.24
				var fw := minf(span, 4.8)
				var fx := float(side) * (walk_gap + 0.06 + fw * 0.5)
				if fence_style == 1 or fence_style == 2:
					if _spot_ok(fx, fz, fw * 0.5 + 0.06, 0.14, 0.08):
						_picket_fence(fx, fz, fw, wood_paint, fence_style == 2)
						# Short corner side-return wing framing into the existing outer corner post.
						if not is_west_side and front_limit >= 3.45 and fw >= 1.8:
							var ret_len := minf(1.38, fz - 1.25)
							var rx_edge := fx + float(side) * (fw * 0.5 - 0.0725)
							var wing_z := fz - 0.075 - ret_len * 0.5
							if ret_len >= 0.85 and _spot_ok(rx_edge, wing_z, 0.12, ret_len * 0.5, 0.05):
								var wing_xf := _cur_xf * Transform3D(Basis(Vector3.UP, float(side) * PI * 0.5),
										Vector3(rx_edge, 0.0, wing_z))
								_set_frame(wing_xf)
								_picket_fence(0.0, 0.0, ret_len, wood_paint, false, -side)
								_set_frame(_cur_xf)
				elif fence_style == 3:
					if _spot_ok(fx, fz, fw * 0.5 + 0.06, 0.14, 0.08):
						_split_rail_fence(fx, fz, fw, CEDAR)
				elif fence_style == 4:
					if _spot_ok(fx, fz, fw * 0.5 + 0.06, 0.20, 0.08):
						_low_stone_wall(fx, fz, fw, STONE if district != 0 else LIMESTONE.darkened(0.08))
				elif fence_style == 5:
					if _spot_ok(fx, fz - 0.08, fw * 0.5, 0.30, 0.10):
						_hedge(fx, fz - 0.08, fw, 0.68 if is_flat else 0.58, gardener or district == 0)

			# Foundation planting below the 0.80 m window sills (skipping any pier holding the front trellis).
			var bed_w := minf(span - 0.22, 3.25)
			var skip_foundation := is_finite(front_trellis_x) and absf(front_trellis_x - mid_x) < bed_w * 0.55 + 0.45
			if not skip_foundation and bed_w >= 0.92:
				if is_flat or district == 0:
					if _spot_ok(mid_x, 0.56, bed_w * 0.44, 0.30, 0.08):
						_planter(mid_x, 0.56, bed_w * 0.86, BRICK if is_flat else STONE)
				elif minimalist:
					if _spot_ok(mid_x, 0.58, bed_w * 0.45, 0.28, 0.08):
						_hedge(mid_x, 0.58, bed_w * 0.88, 0.52, false)
				else:
					if _spot_ok(mid_x, 0.58, bed_w * 0.46, 0.31, 0.08):
						_curbed_flowerbed(mid_x, 0.58, bed_w * 0.90, 0.58,
								BRICK if district == 1 else (STONE if district == 2 else CEDAR))

			# Front lawn trees & lived-in focal vignettes.
			var lawn_z := clampf(front_limit * 0.50, 1.55, 3.15)
			if side == tree_side and not is_flat and front_limit >= 3.25 and span >= 1.65:
				var tr := clampf(minf(span * 0.54, front_limit - 1.55), 1.55, 2.25)
				if _spot_ok(mid_x, lawn_z, 0.55, 0.55, 0.35, TREE_ROAD_CLEAR - ROAD_CLEAR):
					_tree(Vector3(mid_x, 0.0, lawn_z), tr, tree_species, district)
					if district == 0 and tr >= 1.75 and _spot_ok(mid_x, lawn_z, 0.72, 0.72, 0.05, 0.0, false, false):
						_tree_curb_ring(mid_x, lawn_z, 0.64, STONE)
					front_tree_planted = true
			elif is_flat and front_limit >= 3.10 and span >= 1.85 and side == int(east_dir):
				# Apartment front courtyard bench on a raised paver apron facing the walk.
				if _spot_ok(mid_x, lawn_z, 0.92, 0.52, 0.16):
					var b_xf := _cur_xf * Transform3D(Basis(Vector3.UP, -float(side) * PI * 0.5),
							Vector3(mid_x, 0.0, lawn_z))
					_courtyard_bench(b_xf)
					_set_frame(_cur_xf)
			elif not minimalist and front_limit >= 2.85 and span >= 1.35:
				# Asymmetric front-yard story on the non-tree side so lawns aren't mirror twins.
				if story_id == 1 and not is_flat and not is_west_side and front_limit >= 3.20 and span >= 1.65:
					# Saturday mowing or wheelbarrow & raking project on the front lawn, visible from car & sidewalk.
					var work_var := 1 if (district == 2 and (_rng.randi() % 2 == 0)) else 0
					if _is_new_job(JOBS[work_var]) and _spot_ok(mid_x, lawn_z, 0.80, 0.74, 0.16):
						var m_xf := _cur_xf * Transform3D(Basis(Vector3.UP, 0.32 * float(side)),
								Vector3(mid_x, 0.0, lawn_z))
						_yard_work(m_xf, work_var)
						_set_frame(_cur_xf)
				elif story_id == 2 and not is_flat and not is_west_side and span >= 1.45:
					# Wheeled garden hose cart & watering can on a verified window-free front pier.
					var hose_pier_x := _find_wall_pier(_cur_half * 2.0, true, true, float(side), 0.96, drain_x)
					var pier_ok := is_finite(hose_pier_x) and hose_pier_x * float(side) > 0.0 \
							and (not is_finite(front_trellis_x) or absf(hose_pier_x - front_trellis_x) > 0.92)
					if pier_ok and _is_new_job("watering") and _spot_ok(hose_pier_x, 0.48, 0.48, 0.44, 0.12, 0.0, true):
						_hose_caddy(_cur_xf * Transform3D(Basis.IDENTITY, Vector3(hose_pier_x, 0.0, 0.0)), true)
						_set_frame(_cur_xf)
				elif (gardener or district in [0, 2]) and _rng.randf() < 0.58:
					if _spot_ok(mid_x, lawn_z, 0.52, 0.52, 0.14):
						_birdbath(mid_x, lawn_z)
				elif not is_flat and _rng.randf() < 0.44:
					if _spot_ok(mid_x, lawn_z, 0.42, 0.42, 0.14):
						_birdhouse(mid_x, lawn_z)
				elif _rng.randf() < 0.65:
					var iw := minf(1.38, span * 0.68)
					if _spot_ok(mid_x, lawn_z, iw * 0.52, 0.46, 0.12):
						_perennial_island(mid_x, lawn_z, iw)

	# --- 2. SIDE YARD (WORLD EAST STRIP + OPTIONAL WEST WALL TRELLIS) ---
	# Use the drain-free eastern strip so a walkable passage and the west gutter stay clear.
	if east_reach >= 0.82:
		var side_face_xf := _cur_xf * Transform3D(Basis(Vector3.UP, east_dir * PI * 0.5),
				Vector3(east_dir * _cur_half, 0.0, -_cur_depth * 0.5))
		# Prefer the streetward half (-east_dir in side_face_xf local X -> lz closer to 0) so drivers spot it.
		var side_pier_local := _find_wall_pier(_cur_depth, false, not is_flat, -east_dir, 1.05, 999.0)
		var side_pier_z := -_cur_depth * 0.5 - east_dir * side_pier_local if is_finite(side_pier_local) else -2.35

		var placed_side_feature := false
		if (story_id == 0 or is_flat or district == 3) and east_reach >= 1.12:
			var gz := side_pier_z if is_finite(side_pier_local) else clampf(-2.35, -_cur_depth + 1.6, -1.55)
			var gx := east_dir * (_cur_half + 0.58)
			if _spot_ok(gx, gz, 0.44, 0.86, 0.14):
				var pad_xf := _cur_xf * Transform3D(Basis(Vector3.UP, east_dir * PI * 0.5),
						Vector3(gx, 0.0, gz))
				_garbage_setup(pad_xf, district in [0, 1] or is_flat, 2)
				_set_frame(_cur_xf)
				placed_side_feature = true
		elif story_id == 2 and not is_flat and is_finite(side_pier_local) and east_reach >= 0.88:
			var hx := east_dir * (_cur_half + 0.34)
			if _spot_ok(hx, side_pier_z, 0.34, 0.50, 0.12, 0.0, true):
				var h_xf := side_face_xf * Transform3D(Basis.IDENTITY, Vector3(side_pier_local, 0.0, 0.0))
				_hose_caddy(h_xf, east_reach >= 1.15)
				_set_frame(_cur_xf)
				placed_side_feature = true
		elif not is_flat and is_finite(side_pier_local) and (gardener or story_id == 4 or district in [0, 2]):
			var tx := east_dir * (_cur_half + 0.22)
			if _spot_ok(tx, side_pier_z, 0.22, 0.54, 0.10, 0.0, true):
				var t_xf := side_face_xf * Transform3D(Basis.IDENTITY, Vector3(side_pier_local, 0.0, 0.0))
				_lattice_trellis(t_xf, 0.94, 2.04, _accent)
				_set_frame(_cur_xf)
				placed_side_feature = true

		# Fill remaining side-yard bays with grounded shrubs without blocking passage.
		var shrub_slots := 3 if placed_side_feature else 4
		for i in shrub_slots:
			var sz := -_cur_depth * (0.24 + float(i) * 0.21)
			var sx := east_dir * (_cur_half + minf(0.56, east_reach * 0.48))
			if _spot_ok(sx, sz, 0.38, 0.48, 0.12):
				_shrub(Vector3(sx, 0.0, sz), Vector3(0.36, _rng.randf_range(0.48, 0.94), 0.46),
						gardener and (i % 2 == 0))

	# Occasional flat white lattice trellis on a streetward west wall pier if the west gap is generous.
	if west_reach >= 0.55 and not is_flat and gardener:
		var west_pier := _find_wall_pier(_cur_depth, false, true, -_cur_west_dir, 1.0, 999.0)
		if is_finite(west_pier):
			var wz := -_cur_depth * 0.5 - _cur_west_dir * west_pier
			var wx := _cur_west_dir * (_cur_half + 0.20)
			if wz < -1.1 and _spot_ok(wx, wz, 0.20, 0.54, 0.10, 0.0, true):
				var w_xf := _cur_xf * Transform3D(Basis(Vector3.UP, _cur_west_dir * PI * 0.5),
						Vector3(_cur_west_dir * _cur_half, 0.0, -_cur_depth * 0.5))
				var west_bloom: Color = PETALS[(_rng.randi() + 2) % PETALS.size()]
				_lattice_trellis(w_xf * Transform3D(Basis.IDENTITY, Vector3(west_pier, 0.0, 0.0)),
						0.88, 1.98, west_bloom)
				_set_frame(_cur_xf)

	# --- 3. BACK YARD (BACKGROUND TREES, VARIED FENCES/HEDGES & DOMESTIC STORIES) ---
	var busy := not _jobs.is_empty()   # with something in view of the street
	var back_tree_side := -tree_side
	var back_tree_x := float(back_tree_side) * _cur_half * 0.52
	var back_tree_z := -_cur_depth - 3.15
	if (not front_tree_planted or _rng.randf() < 0.78) and _spot_ok(
			back_tree_x, back_tree_z, 0.65, 0.65, 0.35, TREE_ROAD_CLEAR - ROAD_CLEAR):
		var back_sp := (tree_species + (1 if district == 0 else 0)) % 4
		if district in [0, 3] and _rng.randf() < 0.38:
			back_sp = 3   # Tall rounded/conifer skyline contrast visible over the roofline from the street.
		_tree(Vector3(back_tree_x, 0.0, back_tree_z), _rng.randf_range(2.05, 2.58), back_sp, district)

	# Varied rear/side yard enclosure (privacy cedar fence, split-rail, hedge, or open greenway exception).
	var rear_enclosure := (_rng.randi() + district) % 5
	var rear_w := minf(_cur_half * 0.88, 5.4)
	var rear_x := float(tree_side) * _cur_half * 0.44
	var rear_z := -_cur_depth - 5.15
	if not _spot_ok(rear_x, rear_z, rear_w * 0.5, 0.32, 0.12, 0.0, false, false):
		rear_z = -_cur_depth - 3.85
	if rear_enclosure in [0, 1] and not is_flat:
		if _spot_ok(rear_x, rear_z, rear_w * 0.5 + 0.08, 0.16, 0.12):
			var pf_xf := _cur_xf * Transform3D(Basis.IDENTITY, Vector3(rear_x, 0.0, rear_z))
			_privacy_fence(pf_xf, rear_w, _rng.randf_range(1.46, 1.66),
					CEDAR if rear_enclosure == 0 else REDWOOD)
			_set_frame(_cur_xf)
	elif rear_enclosure == 2:
		if _spot_ok(rear_x, rear_z, rear_w * 0.5 + 0.06, 0.15, 0.12):
			_split_rail_fence(rear_x, rear_z, rear_w, CEDAR)
	elif rear_enclosure == 3 or is_flat:
		var hz_back := -_cur_depth - 0.95
		var hw_back := minf(_cur_half * 0.74, 4.2)
		if _spot_ok(rear_x, hz_back, hw_back * 0.5, 0.34, 0.12):
			_hedge(rear_x, hz_back, hw_back, _rng.randf_range(0.68, 1.08), district in [0, 2])

	# Backyard domestic story; offset clotheslines toward the open east side-back so they peek down side gaps.
	var story_x := float(tree_side) * _cur_half * 0.46
	var story_z := -_cur_depth - 2.65
	if is_flat:
		if _spot_ok(story_x, -_cur_depth - 1.85, 0.95, 0.55, 0.18):
			var cb_xf := _cur_xf * Transform3D(Basis(Vector3.UP, PI), Vector3(story_x, 0.0, -_cur_depth - 1.85))
			_courtyard_bench(cb_xf)
			_set_frame(_cur_xf)
	elif (story_id == 3 or (district in [1, 3] and _rng.randf() < 0.42)) and _is_new_job("laundry"):
		var line_span := clampf(_cur_half * 0.66, 2.85, 3.55)
		var peek_x := east_dir * (_cur_half - 0.60)
		var use_x := peek_x if _spot_ok(peek_x, story_z, line_span * 0.5 + 0.20, 0.56, 0.20, 0.0, false, false) else story_x
		if _spot_ok(use_x, story_z, line_span * 0.5 + 0.20, 0.56, 0.20):
			var cl_xf := _cur_xf * Transform3D(Basis(Vector3.UP, 0.08 * float(tree_side)),
					Vector3(use_x, 0.0, story_z))
			_clothesline(cl_xf, line_span)
			_set_frame(_cur_xf)
	elif (story_id == 5 or gardener or (district == 2 and _rng.randf() < 0.55)) and _is_new_job("vegetables"):
		if _spot_ok(story_x, story_z, 1.30, 0.84, 0.18):
			_kitchen_garden(story_x, story_z)
	elif story_id == 1 or _rng.randf() < 0.36:
		var work := 1 if story_id == 1 else _rng.randi() % 2
		if not _is_new_job(JOBS[work]):
			work = 1 - work
		if _is_new_job(JOBS[work]) and _spot_ok(story_x, story_z, 0.86, 0.78, 0.18):
			var yw_xf := _cur_xf * Transform3D(Basis(Vector3.UP, -0.45 * float(tree_side)),
					Vector3(story_x, 0.0, story_z))
			_yard_work(yw_xf, work)
			_set_frame(_cur_xf)
	elif story_id == 0 and east_reach < 1.12:
		var bz := -_cur_depth - 0.78
		var bx := east_dir * (_cur_half - 1.10)
		if _spot_ok(bx, bz, 0.86, 0.48, 0.14):
			var gp_xf := _cur_xf * Transform3D(Basis(Vector3.UP, PI), Vector3(bx, 0.0, bz))
			_garbage_setup(gp_xf, false, 2)
			_set_frame(_cur_xf)

	if not is_flat:
		_signs_of_life(front_limit, east_dir, busy)
	return Vector3i(fence_style, story_id, tree_species)


func _is_new_job(job: String) -> bool:
	return job not in _jobs and job not in _next_door


# A free place on the front lawn, or INF if this yard has none.
func _lawn_spot(front_limit: float, hw: float, hd: float) -> Vector3:
	for i in 8:
		var x := _rng.randf_range(WALK_HALF_CLEAR + hw, _cur_half - hw) * (1.0 if i % 2 == 0 else -1.0)
		var z := _rng.randf_range(1.0 + hd, front_limit - hd)
		if _spot_ok(x, z, hw, hd, 0.12):
			return Vector3(x, 0.0, z)
	return Vector3.INF


# What each front needs to look lived in: one thing by the door, one job in view of the street and one trace
# of a person. All of it stands beside the front walk and never on it. It comes last and has its own seed,
# so the garden round it stays as it was.
func _signs_of_life(front_limit: float, east_dir: float, busy: bool) -> void:
	_rng.seed = hash("people/" + _cur_id)
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	if _rng.randf() < 0.5:
		_porch_chair(_cur_xf * Transform3D(Basis(Vector3.UP, -side * 0.16), Vector3(side * 0.87, 0.0, 0.47)))
	else:
		_boot_mat(_cur_xf * Transform3D(Basis.IDENTITY, Vector3(side * 0.84, 0.0, 0.0)))

	# The first job that fits and that nobody next door is doing.
	var first := _rng.randi() % JOBS.size()
	for i in JOBS.size():
		var job := (first + i) % JOBS.size()
		if busy or not _is_new_job(JOBS[job]):
			continue
		if job < 2:
			var at := _lawn_spot(front_limit, 0.80, 0.74)
			busy = at.is_finite()
			if busy:
				_yard_work(_cur_xf * Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.4, 0.4)), at), job)
		elif _spot_ok(east_dir * (_cur_half + 0.52), -0.9, 0.5, 0.69, 0.08, 0.0, true):
			busy = true
			var wall := _cur_xf * Transform3D(Basis(Vector3.UP, east_dir * PI * 0.5), Vector3(east_dir * _cur_half, 0.0, -0.9))
			if job == 2:
				_woodpile(wall)
			else:
				_hose_caddy(wall, true)

	var turn := Basis(Vector3.UP, _rng.randf_range(0.0, TAU))
	var spot := _lawn_spot(front_limit, 0.42, 0.42) if _rng.randf() < 0.3 else Vector3.INF
	if spot.is_finite():
		_scooter(_cur_xf * Transform3D(turn, spot), _rng.randf() < 0.6)
	else:
		_newspaper(_cur_xf * Transform3D(turn, Vector3(side * _rng.randf_range(0.9, 1.02), 0.0,
				_rng.randf_range(1.85, clampf(front_limit - 0.3, 1.9, 3.6)))))


func _pick_fence_style(district: int, is_flat: bool, minimalist: bool, front_limit: float, prev: int) -> int:
	if minimalist or front_limit < 2.75:
		return 0
	var pool: Array[int] = [0, 1, 2, 3, 5]
	if is_flat:
		pool = [4, 5, 0]
	elif district == 0:
		pool = [1, 2, 4, 5, 0]
	elif district == 1:
		pool = [0, 1, 2, 3, 0, 5]
	elif district == 2:
		pool = [3, 2, 4, 0, 5]
	else:
		pool = [0, 3, 1, 5, 0]
	var pick: int = pool[_rng.randi() % pool.size()]
	if pick == prev and pick != 0:
		pick = pool[(_rng.randi() + 2) % pool.size()]
	return pick


func _pick_tree_species(district: int, prev: int) -> int:
	var pool: Array[int] = [0, 0, 1, 2]
	if district == 0:
		pool = [0, 1, 3, 0, 2]
	elif district == 1:
		pool = [0, 0, 1, 2, 0]
	elif district == 2:
		pool = [2, 1, 0, 2, 1]
	else:
		pool = [0, 2, 3, 0, 1]
	var pick: int = pool[_rng.randi() % pool.size()]
	if pick == prev:
		pick = (pick + 1 + (_rng.randi() % 3)) % 4
	return pick


func _pick_story(district: int, is_flat: bool, minimalist: bool, gardener: bool, prev: int) -> int:
	if is_flat:
		return 0
	if minimalist:
		return 6
	if gardener:
		return 4 if _rng.randf() < 0.55 else 5
	# 0: garbage setup, 1: yard work, 2: hose & caddy, 3: laundry line, 4: lattice trellis, 5: kitchen garden
	var pool: Array[int] = [0, 1, 2, 3, 4, 5]
	if district == 0:
		pool = [4, 2, 5, 0, 1]
	elif district == 1:
		pool = [1, 2, 3, 0, 4, 5]
	elif district == 2:
		pool = [4, 5, 1, 2, 3]
	else:
		pool = [0, 3, 1, 2, 5]
	var pick: int = pool[_rng.randi() % pool.size()]
	if pick == prev:
		pick = pool[(_rng.randi() + 1) % pool.size()]
	return pick


# --- SHARED GEOMETRY & COLLISION PRIMITIVES ---

func _solid(at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var fixture := CollisionShape3D.new()
	fixture.shape = shape
	fixture.transform = _far.frame.translated_local(at)
	_body.add_child(fixture)


func _solid_xf(world_xf: Transform3D, local_center: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var fixture := CollisionShape3D.new()
	fixture.shape = shape
	fixture.transform = world_xf.translated_local(local_center)
	_body.add_child(fixture)


func _tilted_box(batch: Batch, rel_xf: Transform3D, size: Vector3, tint: Color) -> void:
	var saved := batch.frame
	batch.frame = saved * rel_xf
	batch.box(Vector3.ZERO, size, tint)
	batch.frame = saved


# Tapered N-sided prism tube with non-degenerate basis for any axis direction and optional end caps.
func _tube(
	batch: Batch, a: Vector3, b: Vector3,
	r_a: float, r_b: float, tint: Color,
	sides: int = 6, cap_a: bool = false, cap_b: bool = true
) -> void:
	var diff := b - a
	var len_v := diff.length()
	if len_v < 0.0005:
		return
	var along := diff / len_v
	var ref := Vector3.BACK if absf(along.x) > 0.82 else Vector3.RIGHT
	var u := along.cross(ref).normalized()
	var v := along.cross(u).normalized()

	var hi_col := tint.lightened(0.08)
	var lo_col := tint.darkened(0.14)
	var prev_dir := u
	for i in sides:
		var ang := TAU * float(i + 1) / float(sides)
		var next_dir := u * cos(ang) + v * sin(ang)
		var mid_dir := (prev_dir + next_dir).normalized()
		var shade := lo_col.lerp(hi_col, clampf(mid_dir.y * 0.5 + 0.55, 0.0, 1.0))
		var p0 := a + prev_dir * r_a
		var p1 := a + next_dir * r_a
		var q1 := b + next_dir * r_b
		var q0 := b + prev_dir * r_b
		batch.face(p0, p1, q1, shade, q0)
		if cap_a and r_a > 0.001:
			batch.face(a, p1, p0, lo_col)
		if cap_b and r_b > 0.001:
			batch.face(b, q0, q1, hi_col)
		prev_dir = next_dir


# Four-band cel-shaded rounded foliage puff. When `grounded` is true, tucks a base ring
# into the soil at `base_y` so shrubs and mounds never hover above the lawn.
func _dome_puff(
	batch: Batch, center: Vector3, radii: Vector3,
	top_col: Color, mid_col: Color, shd_col: Color,
	sides: int = 8, grounded: bool = false, base_y: float = -0.025
) -> void:
	var yaw := _rng.randf_range(0.0, TAU)
	var phase_a := _rng.randf_range(0.0, TAU)
	var phase_b := _rng.randf_range(0.0, TAU)

	var y_levels: Array[float] = [
		base_y if grounded else (center.y - radii.y * 0.72),
		center.y - radii.y * (0.34 if grounded else 0.36),
		center.y + radii.y * 0.08,
		center.y + radii.y * 0.54,
	]
	var r_scales: Array[float] = [
		0.62 if grounded else 0.54,
		0.95,
		1.00,
		0.68,
	]
	var band_cols: Array[Color] = [
		shd_col,
		mid_col,
		mid_col.lerp(top_col, 0.48),
	]

	var rings: Array[PackedVector3Array] = []
	for b_idx in 4:
		var ring := PackedVector3Array()
		var rs: float = r_scales[b_idx]
		var yv: float = y_levels[b_idx]
		for i in sides + 1:
			var idx := i % sides
			var ang := yaw + TAU * float(idx) / float(sides)
			var wobble := 1.0 + 0.075 * sin(ang * 3.0 + phase_a + float(b_idx) * 0.7) \
					+ 0.045 * cos(ang * 2.0 + phase_b)
			var dir := Vector3(sin(ang), 0.0, cos(ang))
			ring.append(Vector3(
				center.x + dir.x * radii.x * rs * wobble,
				yv + (0.0 if (grounded and b_idx == 0) else radii.y * 0.03 * sin(ang * 2.0 + phase_a)),
				center.z + dir.z * radii.z * rs * wobble
			))
		rings.append(ring)

	var apex := Vector3(center.x, center.y + radii.y * 0.88, center.z)
	var nadir := Vector3(center.x, center.y - radii.y * 0.86, center.z)

	for i in sides:
		if not grounded:
			batch.face(nadir, rings[0][i + 1], rings[0][i], shd_col.darkened(0.08))
		for b_idx in 3:
			batch.face(rings[b_idx][i], rings[b_idx][i + 1],
					rings[b_idx + 1][i + 1], band_cols[b_idx], rings[b_idx + 1][i])
		batch.face(rings[3][i], rings[3][i + 1], apex, top_col)


# Raised 4-wall masonry or timber garden curb with a recessed inner soil surface (zero coplanar faces).
func _curbed_bed(
	x: float, z: float, w: float, d: float,
	curb_h: float, curb_t: float, curb_col: Color, soil_col: Color,
	add_collider: bool = true
) -> float:
	var h_full := curb_h + 0.025
	var cy := (curb_h - 0.025) * 0.5
	var inner_w := maxf(0.16, w - curb_t * 2.0)
	var inner_d := maxf(0.16, d - curb_t * 2.0)
	var cap_col := curb_col.lightened(0.10)

	# Front & back curb walls (full width), left & right curb walls (fitted strictly between).
	_far.box(Vector3(x, cy, z + (d - curb_t) * 0.5), Vector3(w, h_full, curb_t), cap_col)
	_far.box(Vector3(x, cy, z - (d - curb_t) * 0.5), Vector3(w, h_full, curb_t), curb_col)
	_far.box(Vector3(x - (w - curb_t) * 0.5, cy, z), Vector3(curb_t, h_full, inner_d), curb_col)
	_far.box(Vector3(x + (w - curb_t) * 0.5, cy, z), Vector3(curb_t, h_full, inner_d), cap_col)

	var soil_y := maxf(0.065, curb_h - 0.032)
	var hx := inner_w * 0.5
	var hz := inner_d * 0.5
	_far.face(
		Vector3(x - hx, soil_y, z - hz),
		Vector3(x - hx, soil_y, z + hz),
		Vector3(x + hx, soil_y, z + hz),
		soil_col,
		Vector3(x + hx, soil_y, z - hz)
	)
	if add_collider and curb_h >= 0.16:
		_solid(Vector3(x, curb_h * 0.5, z), Vector3(w, curb_h, d))
	return soil_y


# --- TREES, SHRUBS, HEDGES & FENCES ---

func _tree(base: Vector3, r: float, species: int, district: int) -> void:
	var sp := posmod(species, 4)
	if sp == 3:
		_pine_tree(base, r)
		return

	var base_leaf: Color = OAK_GREENS[_rng.randi() % OAK_GREENS.size()]
	if sp == 1:
		base_leaf = ORCHARD_TINTS[_rng.randi() % ORCHARD_TINTS.size()]
	elif district == 2 and _rng.randf() < 0.22:
		base_leaf = ORCHARD_TINTS[1]
	var at := _cur_xf * base
	base_leaf.a = Seasons.crown(hash(at), false, sp == 1)
	_landscape.understory.plant(at, 2.9)
	var top_col := base_leaf.lightened(0.16)
	var shd_col := base_leaf.darkened(0.24)

	if sp == 2:
		# Twin-stemmed pale sycamore / birch with grounded root collar and airy crown.
		var collar := base + Vector3(0.0, 0.44, 0.0)
		_tube(_far, base - Vector3.UP * 0.03, collar, r * 0.165, r * 0.125, PALE_BARK.darkened(0.18), 7, false, false)
		_solid(base + Vector3.UP * 1.25, Vector3(0.24 * r, 2.5, 0.24 * r))
		var yaw_b := _rng.randf_range(0.0, TAU)
		for stem_i: int in [-1, 1]:
			var dir_s := Vector3(sin(yaw_b), 0.0, cos(yaw_b)) * float(stem_i)
			var mid_s := collar + dir_s * (0.20 * r) + Vector3.UP * 1.05
			var top_s := collar + dir_s * (0.42 * r) + Vector3.UP * 2.15
			_tube(_far, collar - Vector3.UP * 0.05, mid_s, r * 0.095, r * 0.072, PALE_BARK, 6, false, false)
			_tube(_far, mid_s, top_s, r * 0.072, r * 0.042, PALE_BARK.lightened(0.06), 6, false, true)
			_dome_puff(_far, top_s + Vector3.UP * (0.22 * r), Vector3(0.58, 0.50, 0.56) * r,
					top_col, base_leaf, shd_col, 8)
			var twig := mid_s + dir_s.rotated(Vector3.UP, 1.15) * (0.36 * r) + Vector3.UP * 0.92
			_tube(_far, mid_s, twig, r * 0.052, r * 0.028, PALE_BARK, 5, false, true)
			_dome_puff(_far, twig + Vector3.UP * (0.16 * r), Vector3(0.48, 0.44, 0.48) * r,
					top_col, base_leaf.lightened(0.04), shd_col, 7)
		var crown_top := collar + Vector3(0.0, 2.55 + 0.34 * r, 0.0)
		_dome_puff(_far, crown_top, Vector3(0.66, 0.54, 0.64) * r, top_col, base_leaf, shd_col, 8)
		return

	# Broad rounded shade oak (sp == 0) or compact ornamental plum/crabapple (sp == 1).
	var bark_col := BARK.darkened(0.08) if sp == 1 else BARK
	var trunk_h := _rng.randf_range(1.92, 2.28) if sp == 1 else _rng.randf_range(2.38, 2.86)
	var ankle := base + Vector3(0.0, 0.36, 0.0)
	var fork := base + Vector3(_rng.randf_range(-0.10, 0.10), trunk_h, _rng.randf_range(-0.08, 0.08))
	_tube(_far, base - Vector3.UP * 0.03, ankle, r * 0.185, r * 0.125, bark_col.darkened(0.08), 7, false, false)
	_tube(_far, ankle, fork, r * 0.125, r * 0.086, bark_col, 7, false, false)
	# Central leader continues directly into the upper crown so the top puff never floats.
	var leader_top := fork + Vector3.UP * (0.86 * r)
	_tube(_far, fork - Vector3.UP * 0.08, leader_top, r * 0.072, r * 0.034, bark_col, 6, false, true)
	_solid(base + Vector3.UP * (trunk_h * 0.5), Vector3(0.24 * r, trunk_h, 0.24 * r))

	var yaw := _rng.randf_range(0.0, TAU)
	var limb_count := 4 if sp == 1 else 5
	for i in limb_count:
		var ang := yaw + TAU * float(i) / float(limb_count)
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		var elbow := fork + (dir * 0.27 + Vector3.UP * 0.24) * r
		var end_pt := fork + (dir * 0.48 + Vector3.UP * _rng.randf_range(0.46, 0.64)) * r
		_tube(_far, fork - Vector3.UP * 0.10, elbow, r * 0.068, r * 0.048, bark_col, 6, false, false)
		_tube(_far, elbow, end_pt, r * 0.048, r * 0.026, bark_col, 5, false, true)
		var l_col := base_leaf.lightened(0.025 * float(i % 3))
		_dome_puff(_far, end_pt + Vector3.UP * (0.10 * r), Vector3(0.56, 0.52, 0.55) * r,
				top_col, l_col, shd_col, 8)
		if sp == 1:
			# Crisp 3D blossom clusters anchored right on the outer ornamental crown surface.
			var b_pos := end_pt + dir * (0.42 * r) + Vector3.UP * (0.20 * r)
			_near.box(b_pos, Vector3(0.14, 0.11, 0.14), top_col.lightened(0.18))

	_dome_puff(_far, fork + Vector3.UP * (0.82 * r), Vector3(0.74, 0.64, 0.73) * r,
			top_col, base_leaf, shd_col, 9)


func _pine_tree(base: Vector3, r: float) -> void:
	var green: Color = PINE_GREENS[_rng.randi() % PINE_GREENS.size()]
	green.a = .78
	var total_h := clampf(r * 2.25, 4.2, 5.6)
	var trunk_top := base + Vector3.UP * (total_h * 0.72)
	_tube(_far, base - Vector3.UP * 0.03, trunk_top, r * 0.14, r * 0.05, REDWOOD.darkened(0.12), 7, false, true)
	_solid(base + Vector3.UP * 1.35, Vector3(0.24 * r, 2.7, 0.24 * r))

	var tiers := 4
	var sides := 8
	for t in tiers:
		var frac := float(t) / float(tiers)
		var y_low := 0.72 + frac * (total_h - 1.55)
		var y_high := y_low + (total_h - 0.72) * (0.44 - frac * 0.06)
		var rad := r * (0.78 - frac * 0.155)
		var yaw := float(t) * 0.39
		var top_pt := base + Vector3.UP * minf(total_h, y_high)
		var under_pt := base + Vector3.UP * (y_low + 0.12)
		var tier_col := green.lightened(0.06 * float(t))
		var under_col := green.darkened(0.28)
		for i in sides:
			var a0 := yaw + TAU * float(i) / float(sides)
			var a1 := yaw + TAU * float(i + 1) / float(sides)
			var r0 := rad * (0.94 + 0.06 * float(i % 2))
			var r1 := rad * (0.94 + 0.06 * float((i + 1) % 2))
			var p0 := base + Vector3(sin(a0) * r0, y_low, cos(a0) * r0)
			var p1 := base + Vector3(sin(a1) * r1, y_low, cos(a1) * r1)
			_far.face(p0, p1, top_pt, tier_col)
			_far.face(under_pt, p1, p0, under_col)


func _tree_curb_ring(x: float, z: float, r: float, stone_col: Color) -> void:
	var sides := 8
	var h_top := 0.095
	var y_mulch := 0.062
	var center_m := Vector3(x, y_mulch, z)
	for i in sides:
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var mid_a := (a0 + a1) * 0.5
		var seg_len := 2.0 * r * sin(PI / float(sides)) + 0.03
		var bx := x + sin(mid_a) * r
		var bz := z + cos(mid_a) * r
		_tilted_box(_mid, Transform3D(Basis(Vector3.UP, mid_a), Vector3(bx, (h_top - 0.025) * 0.5, bz)),
				Vector3(seg_len, h_top + 0.025, 0.11), stone_col.lightened(0.05 * float(i % 2)))
		var m0 := Vector3(x + sin(a0) * (r - 0.05), y_mulch, z + cos(a0) * (r - 0.05))
		var m1 := Vector3(x + sin(a1) * (r - 0.05), y_mulch, z + cos(a1) * (r - 0.05))
		_mid.face(center_m, m0, m1, MULCH)


func _shrub(at: Vector3, size: Vector3, flowering: bool = false, ground_y: float = -0.025) -> void:
	var top_c := _leaf.lightened(0.15)
	var shd_c := _leaf.darkened(0.24)
	var center := at + Vector3(0.0, size.y * 0.48, 0.0)
	_dome_puff(_far, center, Vector3(size.x, size.y * 0.54, size.z),
			top_c, _leaf, shd_c, 7, true, ground_y)
	for side: int in [-1, 1]:
		var sub := at + Vector3(float(side) * size.x * 0.46, size.y * 0.36,
				_rng.randf_range(-0.14, 0.14) * size.z)
		_dome_puff(_far, sub, Vector3(size.x * 0.62, size.y * 0.40, size.z * 0.66),
				top_c.lightened(0.04), _leaf.lightened(0.05), shd_c, 6, true, ground_y)
	if flowering:
		for k in 3:
			var bx := at.x + float(k - 1) * size.x * 0.42
			var by := at.y + size.y * (0.76 if k == 1 else 0.62)
			var bz := at.z + (0.14 if k == 1 else -0.08) * size.z
			_bloom_head(Vector3(bx, by, bz), 0.075, _accent if k != 1 else IVORY)


func _hedge(x: float, z: float, width: float, h: float, flowering: bool = false) -> void:
	var pieces := maxi(2, ceili(width / 0.72))
	var dx := width / float(pieces)
	# Recessed woody stem base stays strictly inside the rounded foliage skirt so no box corners poke out.
	var stem_h := minf(0.18, h * 0.28)
	_far.box(Vector3(x, (stem_h - 0.025) * 0.5, z),
			Vector3(maxf(0.24, width - 0.28), stem_h + 0.025, 0.24), BARK.darkened(0.15))
	_solid(Vector3(x, h * 0.44, z), Vector3(width - 0.06, h * 0.88, 0.52))

	var top_c := _leaf.lightened(0.15)
	var shd_c := _leaf.darkened(0.24)
	for i in pieces:
		var px := x - width * 0.5 + (float(i) + 0.5) * dx
		var mh := h * (0.96 + 0.07 * float(i % 2))
		var pz := z + (0.025 if (i % 2 == 0) else -0.025)
		_dome_puff(_far, Vector3(px, mh * 0.52, pz),
				Vector3(dx * 0.66, mh * 0.54, 0.31), top_c, _leaf, shd_c, 7, true, -0.025)
		if flowering and (i % 2 == 0):
			_bloom_head(Vector3(px - 0.08, mh * 0.84, pz + 0.14), 0.068, _accent)
			_bloom_head(Vector3(px + 0.10, mh * 0.78, pz + 0.16), 0.060, IVORY)


func _picket_fence(
	x: float, z: float, width: float, paint: Color,
	scalloped: bool, skip_post_side: int = 0
) -> void:
	var post_w := 0.145
	var post_h := 0.88
	var half_span := width * 0.5 - post_w * 0.5
	var left_edge := x - width * 0.5 + (0.0 if skip_post_side == -1 else post_w)
	var right_edge := x + width * 0.5 - (0.0 if skip_post_side == 1 else post_w)
	var rail_w := maxf(0.20, right_edge - left_edge)
	var rail_cx := (left_edge + right_edge) * 0.5

	for side: int in [-1, 1]:
		if side == skip_post_side:
			continue
		var px := x + float(side) * half_span
		_far.box(Vector3(px, (post_h - 0.03) * 0.5, z), Vector3(post_w, post_h + 0.03, post_w), paint)
		_mid.box(Vector3(px, post_h + 0.028, z), Vector3(post_w + 0.052, 0.056, post_w + 0.052), paint.lightened(0.06))

	var rail_col := paint.darkened(0.14)
	for ry: float in [0.22, 0.58]:
		_far.box(Vector3(rail_cx, ry, z), Vector3(rail_w, 0.068, 0.064), rail_col)
	_solid(Vector3(x, 0.44, z + 0.02), Vector3(width, 0.88, 0.14))

	var clear_w := maxf(0.20, rail_w - 0.06)
	var pieces := maxi(2, floori(clear_w / 0.195))
	var pitch := clear_w / float(pieces)
	var pz_front := z + 0.053
	for i in pieces:
		var px := rail_cx - clear_w * 0.5 + (float(i) + 0.5) * pitch
		var frac := float(i) / float(maxi(1, pieces - 1))
		var h := (0.82 - 0.15 * sin(PI * frac)) if scalloped else 0.78
		var bot := 0.04
		_far.box(Vector3(px, (h + bot) * 0.5, pz_front), Vector3(0.112, h - bot, 0.038), paint)
		var apex := Vector3(px, h + 0.088, pz_front)
		var c0 := Vector3(px - 0.056, h, pz_front + 0.019)
		var right := Vector3.RIGHT * 0.112
		var back := Vector3.FORWARD * 0.038
		_near.face(c0, c0 + right, apex, paint.lightened(0.05))
		_near.face(c0 + right, c0 + right + back, apex, paint)
		_near.face(c0 + right + back, c0 + back, apex, paint.darkened(0.08))
		_near.face(c0 + back, c0, apex, paint)


func _split_rail_fence(x: float, z: float, width: float, wood_col: Color) -> void:
	var bays := maxi(1, roundi(width / 1.95))
	var bay_w := width / float(bays)
	var post_w := 0.135
	var post_h := 0.84
	for i in bays + 1:
		var px := x - width * 0.5 + float(i) * bay_w
		_far.box(Vector3(px, (post_h - 0.03) * 0.5, z), Vector3(post_w, post_h + 0.03, post_w), wood_col.darkened(0.10))
		_mid.box(Vector3(px, post_h + 0.022, z), Vector3(post_w + 0.034, 0.044, post_w + 0.034), wood_col.lightened(0.08))
		if i < bays:
			var rx := px + bay_w * 0.5
			var rw := maxf(0.15, bay_w - post_w)
			_far.box(Vector3(rx, 0.30, z), Vector3(rw, 0.078, 0.056), wood_col)
			_far.box(Vector3(rx, 0.62, z), Vector3(rw, 0.078, 0.056), wood_col.lightened(0.05))
	_solid(Vector3(x, 0.42, z), Vector3(width, 0.84, 0.15))


func _low_stone_wall(x: float, z: float, width: float, wall_col: Color) -> void:
	var pier_w := 0.30
	var pier_h := 0.54
	var wall_h := 0.43
	var body_w := maxf(0.20, width - pier_w * 2.0)
	for side: int in [-1, 1]:
		var px := x + float(side) * (width * 0.5 - pier_w * 0.5)
		_far.box(Vector3(px, (pier_h - 0.03) * 0.5, z), Vector3(pier_w, pier_h + 0.03, pier_w), wall_col.darkened(0.08))
		_mid.box(Vector3(px, pier_h + 0.028, z), Vector3(pier_w + 0.05, 0.056, pier_w + 0.05), LIMESTONE)
	_far.box(Vector3(x, (wall_h - 0.03) * 0.5, z), Vector3(body_w, wall_h + 0.03, 0.24), wall_col)
	_far.box(Vector3(x, wall_h + 0.028, z), Vector3(body_w, 0.056, 0.30), LIMESTONE)
	_solid(Vector3(x, 0.27, z), Vector3(width, 0.54, 0.30))


func _privacy_fence(world_xf: Transform3D, width: float, height: float, wood_col: Color) -> void:
	_set_frame(world_xf)
	var bays := maxi(1, roundi(width / 2.15))
	var bay_w := width / float(bays)
	var post_w := 0.13
	var post_h := height + 0.06
	for i in bays + 1:
		var px := -width * 0.5 + float(i) * bay_w
		_far.box(Vector3(px, (post_h - 0.03) * 0.5, -0.02), Vector3(post_w, post_h + 0.03, post_w), wood_col.darkened(0.16))
		_mid.box(Vector3(px, post_h + 0.024, -0.02), Vector3(post_w + 0.04, 0.048, post_w + 0.04), wood_col.lightened(0.08))
		if i < bays:
			var rx := px + bay_w * 0.5
			var rw := maxf(0.20, bay_w - post_w)
			for ry: float in [0.28, height * 0.54, height - 0.18]:
				_far.box(Vector3(rx, ry, -0.018), Vector3(rw, 0.072, 0.052), wood_col.darkened(0.14))
			var boards := maxi(3, floori(rw / 0.182))
			var pitch := rw / float(boards)
			for b in boards:
				var bx := rx - rw * 0.5 + (float(b) + 0.5) * pitch
				var shade := wood_col.lightened(0.035 * float((b + i) % 3) - 0.03)
				_far.box(Vector3(bx, (height - 0.02) * 0.5, 0.026),
						Vector3(pitch - 0.014, height + 0.02, 0.032), shade)
	_mid.box(Vector3(0.0, height + 0.022, 0.012), Vector3(width - 0.04, 0.044, 0.115), wood_col.lightened(0.07))
	_solid_xf(world_xf, Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, 0.16))


# --- FLOWERS, PLANTERS, PERENNIAL BEDS & BIRDBATHS ---

func _bloom_head(at: Vector3, r: float, petal_col: Color) -> void:
	var top := at + Vector3.UP * (r * 0.58)
	var foot := at - Vector3.UP * (r * 0.52)
	var sides := 6
	var prev := Vector3.RIGHT * r
	for j in sides:
		var next := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(j + 1) / float(sides)) * r
		_near.face(at + prev, at + next, top, petal_col.lightened(0.12))
		_near.face(foot, at + next, at + prev, petal_col.darkened(0.08))
		prev = next


func _flower_row(x: float, z: float, width: float, stem_h: float, soil_y: float) -> void:
	var count := maxi(3, ceili(width * 2.6))
	for i in count:
		var px := x + width * ((float(i) + 0.5) / float(count) - 0.5)
		var pz := z + 0.065 * sin(float(i) * 3.7)
		var base := Vector3(px, soil_y - 0.015, pz)
		var h := stem_h * _rng.randf_range(0.76, 1.15)
		var tip := Vector3(px + 0.02 * cos(float(i) * 2.3), soil_y + h, pz)
		# Solid 4-sided 3D stem prism and chunky basal foliage puff (no 2D flat ribbons).
		_tube(_near, base, tip, 0.016, 0.012, _leaf.darkened(0.06), 4, false, false)
		if i % 2 == 0:
			_dome_puff(_mid, Vector3(px, soil_y + 0.055, pz), Vector3(0.11, 0.075, 0.11),
					_leaf.lightened(0.10), _leaf, _leaf.darkened(0.20), 5, true, soil_y - 0.01)
		var col := IVORY if (i % 4 == 3) else (_accent.lightened(0.06) if (i % 2 == 1) else _accent)
		_bloom_head(tip, 0.068, col)


func _planter(x: float, z: float, width: float, masonry_col: Color) -> void:
	var soil_y := _curbed_bed(x, z, width, 0.54, 0.34, 0.085, masonry_col, SOIL)
	# Continuous 4-sided overhanging coping lip sitting cleanly on top of y = 0.34.
	var lip_hi := masonry_col.lightened(0.14)
	var lip_lo := masonry_col.lightened(0.09)
	_mid.box(Vector3(x, 0.362, z + 0.245), Vector3(width + 0.06, 0.044, 0.11), lip_hi)
	_mid.box(Vector3(x, 0.362, z - 0.245), Vector3(width + 0.06, 0.044, 0.11), lip_lo)
	for sx: int in [-1, 1]:
		_mid.box(Vector3(x + float(sx) * (width * 0.5 - 0.025), 0.362, z),
				Vector3(0.11, 0.044, 0.38), lip_lo)
	_flower_row(x, z, maxf(0.30, width - 0.24), 0.22, soil_y)


func _curbed_flowerbed(x: float, z: float, width: float, depth: float, curb_col: Color) -> void:
	var soil_y := _curbed_bed(x, z, width, depth, 0.13, 0.085, curb_col, SOIL)
	_flower_row(x, z, maxf(0.35, width - 0.26), 0.28, soil_y)


func _perennial_island(x: float, z: float, width: float) -> void:
	var soil_y := _curbed_bed(x, z, width, 0.86, 0.12, 0.09, STONE, MULCH)
	_shrub(Vector3(x, soil_y, z - 0.10), Vector3(width * 0.34, _rng.randf_range(0.52, 0.78), 0.26),
			true, soil_y - 0.015)
	_flower_row(x, z + 0.19, maxf(0.35, width - 0.30), 0.26, soil_y)


func _birdbath(x: float, z: float) -> void:
	var base := Vector3(x, 0.0, z)
	_tube(_mid, base - Vector3.UP * 0.03, base + Vector3.UP * 0.10, 0.26, 0.23, STONE.darkened(0.08), 8, false, true)
	_tube(_mid, base + Vector3.UP * 0.09, base + Vector3.UP * 0.68, 0.125, 0.092, LIMESTONE.darkened(0.05), 8, false, false)
	_tube(_mid, base + Vector3.UP * 0.67, base + Vector3.UP * 0.75, 0.16, 0.34, LIMESTONE, 10, false, false)

	var rim_r := 0.35
	var inner_r := 0.28
	var rim_y := 0.79
	var water_y := 0.762
	var center_w := Vector3(x, water_y, z)
	var sides := 10
	for i in sides:
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var o0 := Vector3(x + sin(a0) * rim_r, rim_y, z + cos(a0) * rim_r)
		var o1 := Vector3(x + sin(a1) * rim_r, rim_y, z + cos(a1) * rim_r)
		var b0 := Vector3(x + sin(a0) * 0.33, 0.745, z + cos(a0) * 0.33)
		var b1 := Vector3(x + sin(a1) * 0.33, 0.745, z + cos(a1) * 0.33)
		var i0 := Vector3(x + sin(a0) * inner_r, rim_y, z + cos(a0) * inner_r)
		var i1 := Vector3(x + sin(a1) * inner_r, rim_y, z + cos(a1) * inner_r)
		var w0 := Vector3(x + sin(a0) * inner_r, water_y, z + cos(a0) * inner_r)
		var w1 := Vector3(x + sin(a1) * inner_r, water_y, z + cos(a1) * inner_r)
		_mid.face(b0, b1, o1, LIMESTONE.darkened(0.06), o0)
		_mid.face(i0, o0, o1, LIMESTONE.lightened(0.06), i1)
		_near.face(w0, i0, i1, STONE.darkened(0.16), w1)
		_mid.face(center_w, w0, w1, WATER_BLUE)
	_solid(Vector3(x, 0.40, z), Vector3(0.66, 0.80, 0.66))


func _birdhouse(x: float, z: float) -> void:
	var post_top := 1.28
	_far.box(Vector3(x, (post_top - 0.03) * 0.5, z), Vector3(0.105, post_top + 0.03, 0.105), BARK)
	_mid.box(Vector3(x, post_top + 0.026, z), Vector3(0.48, 0.052, 0.52), IVORY)

	var body_y := post_top + 0.242
	_mid.box(Vector3(x, body_y, z), Vector3(0.36, 0.38, 0.36), _accent)
	# Proud dark entry aperture and dowel perch (no 6 mm coplanar disc).
	_near.box(Vector3(x, body_y + 0.04, z + 0.192), Vector3(0.11, 0.11, 0.024), IRON)
	_near.box(Vector3(x, body_y - 0.065, z + 0.235), Vector3(0.036, 0.036, 0.13), IVORY)

	var eave_y := body_y + 0.19
	var peak_y := eave_y + 0.165
	for sz: int in [-1, 1]:
		var fz := z + float(sz) * 0.18
		if sz > 0:
			_mid.face(Vector3(x - 0.18, eave_y, fz), Vector3(x + 0.18, eave_y, fz),
					Vector3(x, peak_y, fz), _accent.lightened(0.05))
		else:
			_mid.face(Vector3(x + 0.18, eave_y, fz), Vector3(x - 0.18, eave_y, fz),
					Vector3(x, peak_y, fz), _accent.darkened(0.06))
	var slope_angle := atan2(0.165, 0.18)
	for sx: int in [-1, 1]:
		_tilted_box(_mid, Transform3D(Basis(Vector3.BACK, -float(sx) * slope_angle),
				Vector3(x + float(sx) * 0.125, eave_y + 0.072, z)),
				Vector3(0.275, 0.042, 0.50), CEDAR.darkened(0.12))
	_mid.box(Vector3(x, peak_y + 0.024, z), Vector3(0.072, 0.048, 0.51), CEDAR)
	_solid(Vector3(x, 0.90, z), Vector3(0.46, 1.80, 0.46))
	_shrub(Vector3(x, 0.0, z), Vector3(0.32, 0.44, 0.30), false)


# --- DOMESTIC STORIES & LIVED-IN NEIGHBORHOOD VIGNETTES ---

# White painted wood lattice trellis mounted cleanly on a window-free wall pier,
# with a grounded planter trough and climbing rose / clematis vines.
func _lattice_trellis(pier_xf: Transform3D, width: float, height: float, bloom_col: Color) -> void:
	_set_frame(pier_xf)
	var post_x := width * 0.5
	var soil_y := _curbed_bed(0.0, 0.21, width + 0.14, 0.34, 0.24, 0.065, CLAY, SOIL, false)

	for sx: int in [-1, 1]:
		var px := float(sx) * post_x
		_mid.box(Vector3(px, (height - 0.03) * 0.5, 0.145), Vector3(0.058, height + 0.03, 0.058), IVORY)
		for cy: float in [0.52, height - 0.16]:
			_mid.box(Vector3(px, cy, 0.072), Vector3(0.052, 0.052, 0.092), IVORY.darkened(0.10))

	_mid.box(Vector3(0.0, height + 0.028, 0.145), Vector3(width + 0.16, 0.056, 0.074), IVORY)
	_mid.box(Vector3(0.0, height + 0.072, 0.150), Vector3(width + 0.26, 0.036, 0.115), IVORY.lightened(0.04))
	_mid.box(Vector3(0.0, 0.32, 0.145), Vector3(width - 0.05, 0.044, 0.048), IVORY.darkened(0.06))

	# Stepped 3D lattice grid: vertical laths at z = 0.136, horizontal laths at z = 0.154 (zero coplanar faces).
	var inner_w := width - 0.06
	var v_count := maxi(3, floori(inner_w / 0.165))
	for i in v_count:
		var lx := -inner_w * 0.5 + (float(i) + 0.5) * (inner_w / float(v_count))
		_near.box(Vector3(lx, (height + 0.34) * 0.5, 0.136), Vector3(0.028, height - 0.34, 0.016), IVORY.darkened(0.05))
	var h_span := height - 0.42
	var h_count := maxi(4, floori(h_span / 0.185))
	for j in h_count:
		var ly := 0.40 + (float(j) + 0.5) * (h_span / float(h_count))
		_near.box(Vector3(0.0, ly, 0.154), Vector3(inner_w, 0.028, 0.016), IVORY)

	var vine_green: Color = SHRUB_GREENS[2]
	for k in 5:
		var t := float(k) / 4.0
		var vx := sin(t * 3.6 - 0.7) * (width * 0.27)
		var vy := lerpf(soil_y + 0.14, height - 0.22, t)
		var vr := lerpf(0.20, 0.145, t)
		_dome_puff(_mid, Vector3(vx, vy, 0.195), Vector3(vr * 1.15, vr, 0.095),
				vine_green.lightened(0.16), vine_green, vine_green.darkened(0.22), 6)
		_bloom_head(Vector3(vx + 0.04 * cos(float(k) * 2.1), vy + 0.03, 0.265),
				0.058, bloom_col if (k % 2 == 0) else IVORY)
	_solid_xf(pier_xf, Vector3(0.0, height * 0.5, 0.18), Vector3(width + 0.14, height, 0.36))


# Brass wall spigot with either a two-wheeled tubular hose reel cart + watering can
# or a wall-mounted iron hose reel + concrete splash stone.
func _hose_caddy(wall_xf: Transform3D, wheeled: bool) -> void:
	_jobs.append("watering")
	_set_frame(wall_xf)
	_mid.box(Vector3(-0.22, 0.56, 0.036), Vector3(0.09, 0.09, 0.024), IRON)
	_tube(_near, Vector3(-0.22, 0.56, 0.045), Vector3(-0.22, 0.56, 0.145), 0.022, 0.020, BRASS, 6, false, true)
	_near.box(Vector3(-0.22, 0.605, 0.115), Vector3(0.075, 0.022, 0.024), BRASS.lightened(0.12))

	if wheeled:
		var cz := 0.46
		for sx: int in [-1, 1]:
			var wx := float(sx) * 0.225
			_tube(_mid, Vector3(wx - 0.026, 0.120, cz - 0.08), Vector3(wx + 0.026, 0.120, cz - 0.08),
					0.126, 0.126, RUBBER, 8, true, true)
			_tube(_near, Vector3(wx - 0.030, 0.120, cz - 0.08), Vector3(wx + 0.030, 0.120, cz - 0.08),
					0.055, 0.055, GALVANIZED, 6, true, true)
			_tube(_mid, Vector3(wx * 0.84, -0.02, cz + 0.13), Vector3(wx * 0.84, 0.32, cz),
					0.018, 0.018, STEEL, 5, false, false)
			_tube(_mid, Vector3(wx * 0.88, 0.120, cz - 0.08), Vector3(wx * 0.84, 0.78, cz - 0.18),
					0.018, 0.018, STEEL, 5, false, true)
		_mid.box(Vector3(0.0, 0.010, cz + 0.13), Vector3(0.38, 0.032, 0.036), RUBBER)
		_mid.box(Vector3(0.0, 0.78, cz - 0.18), Vector3(0.40, 0.036, 0.038), CLAY)

		var axle_y := 0.33
		_tube(_mid, Vector3(-0.18, axle_y, cz - 0.02), Vector3(0.18, axle_y, cz - 0.02),
				0.075, 0.075, GALVANIZED.darkened(0.12), 8, true, true)
		for c_idx in 4:
			var cx := -0.115 + float(c_idx) * 0.076
			_hose_ring(Vector3(cx, axle_y, cz - 0.02), Vector3.RIGHT, 0.145, 0.026,
					HOSE_GREEN.lightened(0.03 * float(c_idx % 2)))
		_tube(_near, Vector3(-0.22, 0.54, 0.135), Vector3(-0.17, axle_y + 0.08, cz - 0.02),
				0.020, 0.020, HOSE_GREEN.darkened(0.08), 5, false, false)
		_tube(_near, Vector3(0.12, axle_y + 0.145, cz + 0.02), Vector3(0.18, axle_y + 0.19, cz + 0.10),
				0.020, 0.014, BRASS, 6, false, true)

		var can_base := Vector3(0.40, 0.0, cz - 0.02)
		var can_col := Color("#e05344") if (_rng.randi() % 2 == 0) else Color("#e9b53b")
		_tube(_mid, can_base - Vector3.UP * 0.02, can_base + Vector3.UP * 0.27, 0.115, 0.105, can_col, 8, false, true)
		_tube(_near, can_base + Vector3(0.0, 0.09, 0.09), can_base + Vector3(0.0, 0.29, 0.25),
				0.026, 0.018, can_col.darkened(0.08), 5, false, false)
		_tube(_near, can_base + Vector3(0.0, 0.28, 0.24), can_base + Vector3(0.0, 0.31, 0.28),
				0.018, 0.042, IVORY, 6, false, true)
		_near.box(can_base + Vector3(0.0, 0.31, -0.02), Vector3(0.028, 0.085, 0.17), can_col.darkened(0.10))
		_solid_xf(wall_xf, Vector3(0.08, 0.39, cz), Vector3(0.88, 0.78, 0.56))
	else:
		_mid.box(Vector3(0.02, 0.01, 0.28), Vector3(0.56, 0.06, 0.42), CONCRETE)
		_mid.box(Vector3(0.08, 0.68, 0.038), Vector3(0.14, 0.24, 0.028), IRON)
		_mid.box(Vector3(0.08, 0.68, 0.14), Vector3(0.06, 0.06, 0.20), IRON)
		_tube(_mid, Vector3(0.08, 0.68, 0.12), Vector3(0.08, 0.68, 0.27), 0.185, 0.185, STEEL, 8, true, true)
		for r_idx in 3:
			_hose_ring(Vector3(0.08, 0.68, 0.15 + float(r_idx) * 0.042), Vector3.BACK, 0.165, 0.024,
					HOSE_GREEN.lightened(0.03 * float(r_idx % 2)))
		_tube(_near, Vector3(-0.22, 0.55, 0.135), Vector3(-0.06, 0.64, 0.17), 0.020, 0.020, HOSE_GREEN, 5, false, false)
		_hose_ring(Vector3(0.04, 0.062, 0.29), Vector3.UP, 0.135, 0.022, HOSE_GREEN.darkened(0.06))
		_solid_xf(wall_xf, Vector3(0.0, 0.44, 0.22), Vector3(0.62, 0.88, 0.44))


func _hose_ring(center: Vector3, axis: Vector3, major_r: float, tube_r: float, tint: Color) -> void:
	var n := axis.normalized()
	var ref := Vector3.BACK if absf(n.x) > 0.82 else Vector3.RIGHT
	var u := n.cross(ref).normalized()
	var v := n.cross(u).normalized()
	var segs := 8
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p0 := center + (u * cos(a0) + v * sin(a0)) * major_r
		var p1 := center + (u * cos(a1) + v * sin(a1)) * major_r
		_tube(_near, p0, p1, tube_r, tube_r, tint, 5, false, false)


# Galvanized steel T-post clothesline with catenary cords, shaped 3D cloth garments
# (sleeved shirts, separate-leg trousers, folded sheets) and a grounded laundry basket.
func _clothesline(yard_xf: Transform3D, span: float) -> void:
	_jobs.append("laundry")
	_set_frame(yard_xf)
	var half_s := span * 0.5
	var top_y := 1.88
	var bar_half := 0.36

	for sx: int in [-1, 1]:
		var px := float(sx) * half_s
		_tube(_mid, Vector3(px, -0.03, 0.0), Vector3(px, top_y, 0.0), 0.034, 0.032, GALVANIZED, 6, false, true)
		_tube(_mid, Vector3(px, top_y, -bar_half - 0.04), Vector3(px, top_y, bar_half + 0.04),
				0.026, 0.026, GALVANIZED, 6, true, true)
		for sz: int in [-1, 1]:
			_tube(_near, Vector3(px, top_y - 0.38, 0.0), Vector3(px, top_y - 0.02, float(sz) * 0.25),
					0.015, 0.015, STEEL, 4, false, false)

	var sag := 0.065
	var line_zs: Array[float] = [-0.28, 0.28]
	for lz: float in line_zs:
		var segs := 4
		for i in segs:
			var t0 := float(i) / float(segs)
			var t1 := float(i + 1) / float(segs)
			var x0 := lerpf(-half_s, half_s, t0)
			var x1 := lerpf(-half_s, half_s, t1)
			var y0 := top_y - sag * 4.0 * t0 * (1.0 - t0)
			var y1 := top_y - sag * 4.0 * t1 * (1.0 - t1)
			_tube(_near, Vector3(x0, y0, lz), Vector3(x1, y1, lz), 0.011, 0.011, IVORY.darkened(0.18), 4, false, false)

	var slots: Array[Vector3] = [
		Vector3(-0.33, 0.0, -0.28),
		Vector3(0.24, 1.0, -0.28),
		Vector3(-0.18, 2.0, 0.28),
		Vector3(0.32, 0.0, 0.28),
	]
	for s_idx in slots.size():
		var sl := slots[s_idx]
		var frac := sl.x + 0.5
		var gx := sl.x * (span - 0.55)
		var gy := top_y - sag * 4.0 * frac * (1.0 - frac)
		var gz := sl.z
		var kind := int(sl.y)
		var c_main: Color = CLOTH_TINTS[(_rng.randi() + s_idx * 2) % CLOTH_TINTS.size()]
		var c_trim: Color = CLOTH_TINTS[(_rng.randi() + s_idx * 2 + 1) % CLOTH_TINTS.size()]
		if kind == 0:
			_garment_shirt(Vector3(gx, gy, gz), c_main, c_trim)
		elif kind == 1:
			_garment_pants(Vector3(gx, gy, gz), Color("#3b5d8c") if (s_idx % 2 == 1) else Color("#52687a"))
		else:
			_garment_sheet(Vector3(gx, gy, gz), c_main, c_trim)

	var b_at := Vector3(-span * 0.24, 0.0, 0.02)
	var raw_basket: Color = CLOTH_TINTS[_rng.randi() % CLOTH_TINTS.size()]
	var folded_cloth: Color = CLOTH_TINTS[1]
	_curbed_bed(b_at.x, b_at.z, 0.52, 0.36, 0.27, 0.045, raw_basket.darkened(0.12), IVORY, false)
	_mid.box(b_at + Vector3(0.0, 0.26, 0.0), Vector3(0.38, 0.06, 0.24), folded_cloth)
	_solid_xf(yard_xf, Vector3(0.0, 0.95, 0.0), Vector3(span + 0.16, 1.90, 0.84))


func _clothespins(pin_at: Vector3, half_span_x: float) -> void:
	for sx: int in [-1, 1]:
		_near.box(pin_at + Vector3(float(sx) * half_span_x, 0.014, 0.0),
				Vector3(0.022, 0.058, 0.028), CREAM.darkened(0.18))


func _garment_shirt(hang: Vector3, body_col: Color, trim_col: Color) -> void:
	_clothespins(hang, 0.17)
	_mid.box(hang + Vector3(0.0, -0.14, 0.008), Vector3(0.42, 0.26, 0.028), body_col)
	_tilted_box(_mid, Transform3D(Basis(Vector3.RIGHT, -0.11), hang + Vector3(0.0, -0.39, 0.024)),
			Vector3(0.43, 0.27, 0.028), body_col.darkened(0.04))
	_near.box(hang + Vector3(0.0, -0.035, 0.010), Vector3(0.17, 0.048, 0.034), trim_col)
	for sx: int in [-1, 1]:
		_tilted_box(_mid, Transform3D(Basis(Vector3.BACK, float(sx) * 0.46),
				hang + Vector3(float(sx) * 0.255, -0.13, 0.008)),
				Vector3(0.17, 0.15, 0.026), body_col.lightened(0.04))
		_tilted_box(_near, Transform3D(Basis(Vector3.BACK, float(sx) * 0.46),
				hang + Vector3(float(sx) * 0.32, -0.165, 0.008)),
				Vector3(0.04, 0.154, 0.030), trim_col)


func _garment_pants(hang: Vector3, denim_col: Color) -> void:
	_clothespins(hang, 0.14)
	_mid.box(hang + Vector3(0.0, -0.075, 0.006), Vector3(0.36, 0.15, 0.030), denim_col.darkened(0.08))
	for sx: int in [-1, 1]:
		var lx := float(sx) * 0.102
		_tilted_box(_mid, Transform3D(Basis(Vector3.RIGHT, -0.08 * float(sx)),
				hang + Vector3(lx, -0.39, 0.016 * float(sx))),
				Vector3(0.148, 0.50, 0.028), denim_col)
		_near.box(hang + Vector3(lx, -0.63, 0.036 * float(sx)),
				Vector3(0.154, 0.042, 0.032), denim_col.lightened(0.18))


func _garment_sheet(hang: Vector3, sheet_col: Color, stripe_col: Color) -> void:
	_clothespins(hang, 0.25)
	_mid.box(hang + Vector3(0.0, -0.022, 0.0), Vector3(0.64, 0.048, 0.046), sheet_col.lightened(0.05))
	for sz: int in [-1, 1]:
		_tilted_box(_mid, Transform3D(Basis(Vector3.RIGHT, -float(sz) * 0.075),
				hang + Vector3(0.0, -0.36, float(sz) * 0.038)),
				Vector3(0.64, 0.66, 0.022), sheet_col if sz > 0 else sheet_col.darkened(0.06))
		_tilted_box(_near, Transform3D(Basis(Vector3.RIGHT, -float(sz) * 0.075),
				hang + Vector3(0.0, -0.59, float(sz) * 0.055)),
				Vector3(0.644, 0.062, 0.026), stripe_col)


# Saturday yard work in progress: either a rotary push mower + clippings basket
# or a contractor wheelbarrow + raked 3D leaf mound + leaning fan rake.
func _yard_work(work_xf: Transform3D, variant: int) -> void:
	_jobs.append(JOBS[variant])
	_set_frame(work_xf)
	var paint_col: Color = MOWER_TINTS[_rng.randi() % MOWER_TINTS.size()]

	if variant == 0:
		_mid.box(Vector3(0.0, 0.132, 0.04), Vector3(0.50, 0.10, 0.62), paint_col)
		_mid.box(Vector3(0.0, 0.242, 0.06), Vector3(0.28, 0.13, 0.30), STEEL.darkened(0.14))
		_near.box(Vector3(0.0, 0.328, 0.08), Vector3(0.17, 0.055, 0.18), paint_col.lightened(0.06))
		_near.box(Vector3(0.09, 0.278, -0.05), Vector3(0.085, 0.075, 0.085), RUBBER)

		for sx: int in [-1, 1]:
			for wz: float in [-0.20, 0.26]:
				var wx := float(sx) * 0.268
				_tube(_mid, Vector3(wx - 0.024, 0.090, wz), Vector3(wx + 0.024, 0.090, wz),
						0.096, 0.096, RUBBER, 8, true, true)
				_tube(_near, Vector3(wx - 0.028, 0.090, wz), Vector3(wx + 0.028, 0.090, wz),
						0.042, 0.042, IVORY, 6, true, true)
			_tube(_near, Vector3(float(sx) * 0.20, 0.17, -0.24), Vector3(float(sx) * 0.20, 0.95, -0.78),
					0.017, 0.017, GALVANIZED, 5, false, true)
		_near.box(Vector3(0.0, 0.95, -0.78), Vector3(0.43, 0.034, 0.034), RUBBER)
		_near.box(Vector3(0.0, 0.62, -0.55), Vector3(0.40, 0.026, 0.026), GALVANIZED)
		_tilted_box(_mid, Transform3D(Basis(Vector3.RIGHT, 0.28), Vector3(0.0, 0.30, -0.42)),
				Vector3(0.32, 0.24, 0.40), CREAM.darkened(0.14))

		var bag := Vector3(0.56, 0.0, -0.10)
		var clip_mid: Color = OAK_GREENS[2]
		var clip_dark: Color = OAK_GREENS[0]
		_tube(_mid, bag - Vector3.UP * 0.02, bag + Vector3.UP * 0.46, 0.18, 0.22, CEDAR.lightened(0.14), 8, false, false)
		_dome_puff(_mid, bag + Vector3.UP * 0.47, Vector3(0.21, 0.12, 0.21),
				clip_mid.lightened(0.14), clip_mid, clip_dark.darkened(0.16), 7)
		_solid_xf(work_xf, Vector3(0.16, 0.46, -0.16), Vector3(1.16, 0.92, 1.18))
	else:
		_tube(_mid, Vector3(-0.032, 0.154, 0.50), Vector3(0.032, 0.154, 0.50), 0.160, 0.160, RUBBER, 8, true, true)
		_tube(_near, Vector3(-0.036, 0.154, 0.50), Vector3(0.036, 0.154, 0.50), 0.068, 0.068, STEEL, 6, true, true)
		for sx: int in [-1, 1]:
			var fx := float(sx)
			_tube(_mid, Vector3(fx * 0.065, 0.154, 0.50), Vector3(fx * 0.24, 0.52, -0.62),
					0.024, 0.026, CEDAR.lightened(0.10), 5, true, true)
			_tube(_mid, Vector3(fx * 0.19, 0.34, -0.22), Vector3(fx * 0.21, -0.02, -0.20),
					0.017, 0.017, STEEL, 4, false, false)
			_tube(_mid, Vector3(fx * 0.17, 0.26, 0.04), Vector3(fx * 0.21, -0.02, -0.20),
					0.017, 0.017, STEEL, 4, false, false)
		_tilted_box(_mid, Transform3D(Basis(Vector3.RIGHT, -0.14), Vector3(0.0, 0.42, 0.04)),
				Vector3(0.54, 0.25, 0.76), paint_col)
		_dome_puff(_mid, Vector3(0.0, 0.54, 0.03), Vector3(0.22, 0.11, 0.29),
				SOIL.lightened(0.10), SOIL, SOIL.darkened(0.15), 7)

		var pile := Vector3(-0.62, 0.13, 0.08)
		_dome_puff(_mid, pile, Vector3(0.42, 0.22, 0.38),
				Color("#eb9b38"), Color("#c8642d"), Color("#8e4324"), 7, true, -0.025)

		var rake_head := Vector3(-0.56, 0.07, -0.18)
		var rake_top := Vector3(-0.18, 0.70, 0.16)
		var rake_neck := rake_head.lerp(rake_top, 0.22)
		_tube(_near, rake_neck, rake_top, 0.018, 0.018, CREAM.darkened(0.22), 5, true, true)
		for t_i in 5:
			var spread := float(t_i - 2) * 0.068
			_tube(_near, rake_neck, rake_head + Vector3(spread, -0.03, -0.06), 0.010, 0.008, paint_col, 4, false, true)
		_solid_xf(work_xf, Vector3(-0.22, 0.38, 0.0), Vector3(1.42, 0.76, 1.32))


# Realistic household garbage & recycling setup on a raised concrete utility pad,
# optionally framed by an L-shaped cedar slat privacy screen.
func _garbage_setup(pad_xf: Transform3D, screened: bool, _count: int) -> void:
	_set_frame(pad_xf)
	var pad_w := 1.62
	var pad_d := 0.84
	var slab_top := 0.048
	_far.box(Vector3(0.0, (slab_top - 0.025) * 0.5, 0.0), Vector3(pad_w, slab_top + 0.025, pad_d), CONCRETE)

	if screened:
		var scr_h := 1.08
		var z_back := -pad_d * 0.5 + 0.045
		var x_end := pad_w * 0.5 - 0.045
		for px: float in [-pad_w * 0.5 + 0.05, x_end]:
			_mid.box(Vector3(px, (scr_h - 0.03) * 0.5, z_back), Vector3(0.075, scr_h + 0.03, 0.075), CEDAR.darkened(0.14))
		_mid.box(Vector3(x_end, (scr_h - 0.03) * 0.5, pad_d * 0.5 - 0.06), Vector3(0.075, scr_h + 0.03, 0.075), CEDAR.darkened(0.14))
		for row in 4:
			var sy := 0.22 + float(row) * 0.24
			_mid.box(Vector3(0.0, sy, z_back + 0.038), Vector3(pad_w - 0.06, 0.14, 0.026), CEDAR.lightened(0.04 * float(row % 2)))
			_mid.box(Vector3(x_end + 0.038, sy, -0.01), Vector3(0.026, 0.14, pad_d - 0.10), CEDAR)

	var can_pos := Vector3(-0.38, slab_top - 0.005, 0.04)
	_tube(_mid, can_pos, can_pos + Vector3.UP * 0.70, 0.215, 0.245, GALVANIZED.darkened(0.06), 10, false, true)
	_tube(_near, can_pos + Vector3.UP * 0.34, can_pos + Vector3.UP * 0.38, 0.236, 0.238, STEEL, 10, false, false)
	_tube(_near, can_pos + Vector3.UP * 0.65, can_pos + Vector3.UP * 0.69, 0.252, 0.254, STEEL, 10, false, false)
	var ajar := _rng.randf() < 0.42
	if ajar:
		_dome_puff(_near, can_pos + Vector3(0.03, 0.70, 0.02), Vector3(0.19, 0.11, 0.19),
				IRON.lightened(0.10), IRON, IRON.darkened(0.18), 7)
	var lid_tilt := Basis(Vector3.BACK, -0.14) if ajar else Basis.IDENTITY
	var lid_center := can_pos + Vector3(0.02 if ajar else 0.0, 0.74 if ajar else 0.71, 0.0)
	var saved := _mid.frame
	_mid.frame = saved * Transform3D(lid_tilt, lid_center)
	_near.frame = _mid.frame
	_tube(_mid, Vector3.ZERO, Vector3.UP * 0.065, 0.262, 0.16, GALVANIZED.lightened(0.06), 10, true, true)
	_near.box(Vector3(0.0, 0.082, 0.0), Vector3(0.14, 0.034, 0.032), IRON)
	_mid.frame = saved
	_near.frame = saved

	var cart_x := 0.28
	_mid.box(Vector3(cart_x, slab_top + 0.41, 0.02), Vector3(0.46, 0.82, 0.48), RECYCLE_BLUE)
	_mid.box(Vector3(cart_x, slab_top + 0.84, 0.02), Vector3(0.50, 0.056, 0.52), RECYCLE_BLUE.darkened(0.20))
	_near.box(Vector3(cart_x, slab_top + 0.81, -0.25), Vector3(0.42, 0.038, 0.055), IRON)
	for sx: int in [-1, 1]:
		var wx := cart_x + float(sx) * 0.245
		_tube(_near, Vector3(wx - 0.022, slab_top + 0.10, -0.18), Vector3(wx + 0.022, slab_top + 0.10, -0.18),
				0.10, 0.10, RUBBER, 8, true, true)

	if _rng.randf() < 0.55:
		var bag_at := Vector3(-0.04, slab_top + 0.16, 0.22)
		_dome_puff(_mid, bag_at, Vector3(0.17, 0.19, 0.16),
				IRON.lightened(0.12), IRON, IRON.darkened(0.20), 7, true, slab_top - 0.005)
		_near.box(bag_at + Vector3(0.0, 0.18, 0.0), Vector3(0.065, 0.055, 0.065), IRON.lightened(0.16))

	_solid_xf(pad_xf, Vector3(0.0, 0.52, 0.0), Vector3(pad_w, 1.04, pad_d))


# Raised cedar timber kitchen garden with cabbages, staked tomato bushes & red fruit, and carrot greens.
func _kitchen_garden(x: float, z: float) -> void:
	_jobs.append("vegetables")
	var w := 2.44
	var d := 1.52
	var soil_y := _curbed_bed(x, z, w, d, 0.25, 0.095, CEDAR, SOIL)
	for sx: int in [-1, 1]:
		for sz: int in [-1, 1]:
			_mid.box(Vector3(x + float(sx) * (w * 0.5 - 0.048), 0.14, z + float(sz) * (d * 0.5 - 0.048)),
					Vector3(0.13, 0.32, 0.13), CEDAR.darkened(0.12))

	var cab_z := z + 0.42
	for i in 5:
		var cx := x - 0.84 + float(i) * 0.42
		_dome_puff(_mid, Vector3(cx, soil_y + 0.09, cab_z), Vector3(0.16, 0.11, 0.16),
				Color("#95d878"), Color("#6bb856"), Color("#3c7e3a"), 6, true, soil_y - 0.01)

	var tom_z := z
	var red_tom := Color("#df3c30")
	var tom_top: Color = OAK_GREENS[2]
	var tom_mid: Color = OAK_GREENS[1]
	var tom_shd: Color = OAK_GREENS[0]
	for i in 4:
		var tx := x - 0.78 + float(i) * 0.52
		_tube(_mid, Vector3(tx, soil_y - 0.02, tom_z), Vector3(tx, soil_y + 0.82, tom_z),
				0.020, 0.016, CREAM.darkened(0.24), 5, false, true)
		_dome_puff(_mid, Vector3(tx, soil_y + 0.34, tom_z), Vector3(0.21, 0.28, 0.20),
				tom_top.lightened(0.12), tom_mid, tom_shd.darkened(0.20), 6, true, soil_y - 0.01)
		_near.box(Vector3(tx + 0.11, soil_y + 0.38, tom_z + 0.12), Vector3(0.072, 0.068, 0.072), red_tom)
		_near.box(Vector3(tx - 0.10, soil_y + 0.24, tom_z - 0.10), Vector3(0.068, 0.065, 0.068), red_tom.lightened(0.06))

	var car_z := z - 0.42
	for i in 6:
		var rx := x - 0.85 + float(i) * 0.34
		_near.box(Vector3(rx, soil_y + 0.022, car_z), Vector3(0.056, 0.045, 0.056), Color("#ed7a2c"))
		_dome_puff(_near, Vector3(rx, soil_y + 0.11, car_z), Vector3(0.11, 0.12, 0.10),
				Color("#78c44c"), Color("#4f9c38"), Color("#346e28"), 5, false)


# Shared apartment courtyard bench on a raised stone paver apron.
func _courtyard_bench(bench_xf: Transform3D) -> void:
	_set_frame(bench_xf)
	_far.box(Vector3(0.0, 0.012, 0.04), Vector3(1.74, 0.064, 0.86), LIMESTONE.darkened(0.12))
	for sx: int in [-1, 1]:
		var lx := float(sx) * 0.64
		_mid.box(Vector3(lx, 0.24, 0.0), Vector3(0.095, 0.42, 0.44), IRON)
		_mid.box(Vector3(lx, 0.62, -0.19), Vector3(0.075, 0.52, 0.075), IRON)
	for i in 3:
		_mid.box(Vector3(0.0, 0.46, -0.14 + float(i) * 0.14), Vector3(1.52, 0.055, 0.115), CEDAR.lightened(0.06))
		_mid.box(Vector3(0.0, 0.60 + float(i) * 0.13, -0.15), Vector3(1.52, 0.10, 0.048), CEDAR)
	_solid_xf(bench_xf, Vector3(0.0, 0.44, 0.0), Vector3(1.56, 0.88, 0.56))


# --- WHAT PEOPLE LEFT OUT ---
# All of these stand at the origin of their frame and face +Z. Colours come from _rng.

# A slatted porch chair with a cushion. It is narrow, to fit between the front walk and the porch post.
func _porch_chair(xf: Transform3D) -> void:
	_set_frame(xf)
	var wood: Color = [IVORY, HONEY, CEDAR, HOSE_GREEN, RECYCLE_BLUE][_rng.randi() % 5]
	var cloth: Color = CLOTH_TINTS[_rng.randi() % CLOTH_TINTS.size()]
	var dark := wood.darkened(0.14)
	for side: int in [-1, 1]:
		var x := side * 0.222
		_mid.box(Vector3(x, 0.300, 0.205), Vector3(0.046, 0.640, 0.056), dark)
		_mid.box(Vector3(x, 0.200, -0.200), Vector3(0.046, 0.440, 0.056), dark)
		_mid.box(Vector3(x, 0.365, 0.0), Vector3(0.028, 0.060, 0.360), dark)
		_mid.box(Vector3(x, 0.634, -0.005), Vector3(0.082, 0.028, 0.540), wood)
	_mid.box(Vector3(0.0, 0.365, 0.215), Vector3(0.400, 0.066, 0.026), dark)
	var seat := Transform3D(Basis(Vector3.RIGHT, -0.07), Vector3(0.0, 0.408, 0.0))
	for i in 4:
		_tilted_box(_mid, seat.translated_local(Vector3(0.0, 0.0, (i - 1.5) * 0.114)), Vector3(0.450, 0.020, 0.100), wood)
	_tilted_box(_mid, seat.translated_local(Vector3(0.0, 0.032, 0.02)), Vector3(0.390, 0.044, 0.370), cloth.darkened(0.10))
	_tilted_box(_mid, seat.translated_local(Vector3(0.0, 0.062, 0.02)), Vector3(0.340, 0.022, 0.320), cloth)
	var back := Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(0.0, 0.400, -0.205))
	for i in 5:
		var tall := 0.600 - 0.024 * (i - 2) * (i - 2)
		_tilted_box(_mid, back.translated_local(Vector3((i - 2) * 0.086, tall * 0.5, 0.0)), Vector3(0.070, tall, 0.020), wood)
	for y: float in [0.120, 0.420]:
		_tilted_box(_mid, back.translated_local(Vector3(0.0, y, -0.021)), Vector3(0.410, 0.050, 0.022), dark)
	_solid_xf(xf, Vector3(0.0, 0.22, 0.01), Vector3(0.52, 0.44, 0.50))
	_solid_xf(xf * back, Vector3(0.0, 0.30, 0.0), Vector3(0.46, 0.60, 0.06))


# A coir mat beside the door, with a grown-up's and a child's boots on it. One small boot fell over.
func _boot_mat(xf: Transform3D) -> void:
	_set_frame(xf)
	_mid.box(Vector3(0.0, 0.014, 0.34), Vector3(0.620, 0.036, 0.400), MULCH)
	_mid.box(Vector3(0.0, 0.017, 0.34), Vector3(0.550, 0.036, 0.330), WEATHERED.darkened(0.08))
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	var big: Color = [HOSE_GREEN.darkened(0.3), IRON, REDWOOD][_rng.randi() % 3]
	var small: Color = [Color("#ffcc53"), Color("#df594e"), WATER_BLUE][_rng.randi() % 3]
	for foot in 2:
		_boot(xf * Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.12, 0.12)),
				Vector3(side * (0.09 + 0.125 * foot), 0.035, 0.26)), 1.0, big)
	_boot(xf * Transform3D(Basis(Vector3.UP, side * 0.1), Vector3(side * -0.05, 0.035, 0.25)), 0.72, small)
	_boot(xf * Transform3D(Basis(Vector3.UP, side * 0.35) * Basis(Vector3.BACK, side * PI * 0.5),
			Vector3(side * -0.11, 0.072, 0.31)), 0.72, small)


# One rubber boot of a grown-up's size, toe to +Z.
func _boot(xf: Transform3D, size: float, tint: Color) -> void:
	_set_frame(xf.scaled_local(Vector3.ONE * size))
	var rings: Array[PackedVector3Array] = []
	# From heel to toe: how far along, half width, height.
	for s: Vector3 in [Vector3(-0.056, 0.040, 0.060), Vector3(0.015, 0.042, 0.106), Vector3(0.095, 0.052, 0.086),
			Vector3(0.160, 0.047, 0.064), Vector3(0.190, 0.028, 0.042)]:
		var half := PackedVector3Array([Vector3(s.y, 0.0, s.x), Vector3(s.y, 0.016, s.x),
				Vector3(s.y * 0.95, s.z * 0.62, s.x), Vector3(s.y * 0.52, s.z, s.x)])
		var ring := PackedVector3Array()
		for v: Vector3 in half:
			ring.append(v * Vector3(-1.0, 1.0, 1.0))
		half.reverse()
		ring.append_array(half)
		rings.append(ring)
	for i in 4:
		for j in 8:
			var k := (j + 1) % 8
			_near.face(rings[i][j], rings[i + 1][j], rings[i + 1][k],
					RUBBER if j in [0, 6, 7] else tint.lightened(0.08 * (3 - absi(j - 3))), rings[i][k])
	var heel := rings[0]
	var toe := rings[4]
	for j in 3:
		var skin := RUBBER if j == 0 else tint
		_near.face(heel[j], heel[j + 1], heel[6 - j], skin, heel[7 - j])
		_near.face(toe[7 - j], toe[6 - j], toe[j + 1], skin, toe[j])
	_tube(_near, Vector3(0.0, 0.050, -0.010), Vector3(0.0, 0.275, -0.016), 0.047, 0.056, tint, 7, false, false)
	_tube(_near, Vector3(0.0, 0.275, -0.016), Vector3(0.0, 0.300, -0.016), 0.060, 0.060, RUBBER, 7)


# The morning paper, folded once and dropped. The printing is only bars and a grey picture.
func _newspaper(xf: Transform3D) -> void:
	_set_frame(xf)
	var paper := IVORY
	var edge := IVORY.darkened(0.22)
	# From the fold to the open edge: how far along and how high the upper half lies.
	var page: Array[Vector2] = [Vector2(-0.140, 0.020), Vector2(-0.098, 0.056), Vector2(0.066, 0.044), Vector2(0.136, 0.022)]
	_near.box(Vector3(0.0, 0.006, 0.0), Vector3(0.284, 0.026, 0.340), edge)
	for i in 3:
		var a := page[i]
		var b := page[i + 1]
		_near.face(Vector3(a.x, a.y, 0.17), Vector3(b.x, b.y, 0.17), Vector3(b.x, b.y, -0.17),
				paper.darkened(0.10) if i == 0 else paper, Vector3(a.x, a.y, -0.17))
		for z: float in [0.17, -0.17]:
			var p := [Vector3(a.x, 0.018, z), Vector3(b.x, 0.018, z), Vector3(b.x, b.y, z), Vector3(a.x, a.y, z)]
			if z > 0.0:
				_near.face(p[0], p[1], p[2], edge, p[3])
			else:
				_near.face(p[1], p[0], p[3], edge, p[2])
	# The page reads from the open edge down to the fold.
	_print(page[2], page[3], 0.25, 0.80, -0.14, 0.14, IRON)
	_print(page[1], page[2], 0.10, 0.74, -0.14, -0.01, STEEL)
	for row in 5:
		_print(page[1], page[2], 0.08 + row * 0.15, 0.15 + row * 0.15, 0.015, 0.14, STEEL.lightened(0.25))


# One bar of printing on the sloping page between two of its edges, as shares of the way from a to b.
func _print(a: Vector2, b: Vector2, from: float, to: float, z0: float, z1: float, ink: Color) -> void:
	var p := a.lerp(b, from)
	var q := a.lerp(b, to)
	_near.face(Vector3(p.x, p.y + 0.002, z1), Vector3(q.x, q.y + 0.002, z1), Vector3(q.x, q.y + 0.002, z0),
			ink, Vector3(p.x, p.y + 0.002, z0))


# A child's kick scooter, either on its stand or dropped on its side.
func _scooter(xf: Transform3D, dropped: bool) -> void:
	# On its side it rests on the wheels and one end of the handlebar.
	xf *= Transform3D(Basis(Vector3.BACK, 1.31), Vector3(0.33, 0.015, 0.0)) if dropped \
			else Transform3D(Basis(Vector3.BACK, 0.12), Vector3.ZERO)
	_set_frame(xf)
	var tint: Color = [MOWER_TINTS[0], WATER_BLUE, Color("#ae8be1"), Color("#ffcc53"), HOSE_GREEN][_rng.randi() % 5]
	var grip: Color = [IRON, Color("#ef688b"), RECYCLE_BLUE][_rng.randi() % 3]
	for z: float in [-0.255, 0.275]:
		_tube(_mid, Vector3(-0.016, 0.076, z), Vector3(0.016, 0.076, z), 0.076, 0.076, RUBBER, 9, true, true)
		_tube(_near, Vector3(-0.020, 0.076, z), Vector3(0.020, 0.076, z), 0.040, 0.040, IVORY, 6, true, true)
	_mid.box(Vector3(0.0, 0.086, -0.035), Vector3(0.106, 0.026, 0.370), tint)
	_near.box(Vector3(0.0, 0.092, -0.045), Vector3(0.078, 0.020, 0.290), IRON)
	_tilted_box(_mid, Transform3D(Basis(Vector3.RIGHT, 0.30), Vector3(0.0, 0.150, -0.262)), Vector3(0.056, 0.012, 0.130), tint)
	_tube(_mid, Vector3(0.0, 0.088, 0.130), Vector3(0.0, 0.215, 0.236), 0.020, 0.020, tint, 5)
	for side: int in [-1, 1]:
		_tube(_mid, Vector3(side * 0.027, 0.076, 0.275), Vector3(side * 0.024, 0.190, 0.252), 0.009, 0.010, STEEL, 4)
		_tube(_mid, Vector3(side * 0.090, 0.670, 0.156), Vector3(side * 0.170, 0.670, 0.150), 0.021, 0.021, grip, 6, true, true)
	_mid.box(Vector3(0.0, 0.192, 0.252), Vector3(0.066, 0.022, 0.040), tint)
	_tube(_mid, Vector3(0.0, 0.185, 0.253), Vector3(0.0, 0.440, 0.202), 0.020, 0.020, tint, 6)
	_tube(_mid, Vector3(0.0, 0.440, 0.202), Vector3(0.0, 0.678, 0.154), 0.014, 0.014, GALVANIZED, 6)
	_tube(_mid, Vector3(-0.095, 0.670, 0.156), Vector3(0.095, 0.670, 0.156), 0.013, 0.013, GALVANIZED, 5)
	if not dropped:
		_tube(_near, Vector3(0.030, 0.080, -0.060), Vector3(0.105, 0.004, -0.075), 0.007, 0.007, STEEL, 4)
	_solid_xf(xf, Vector3(0.0, 0.090, 0.010), Vector3(0.11, 0.18, 0.66))
	_solid_xf(xf, Vector3(0.0, 0.440, 0.200), Vector3(0.10, 0.52, 0.12))


# Split logs stacked against a wall, with the block and the axe in front of them.
func _woodpile(xf: Transform3D) -> void:
	_jobs.append("firewood")
	_set_frame(xf)
	for z: float in [0.08, 0.32]:
		_mid.box(Vector3(0.0, 0.020, z), Vector3(1.340, 0.080, 0.070), CEDAR.darkened(0.25))
	for side: int in [-1, 1]:
		_mid.box(Vector3(side * 0.645, 0.400, 0.200), Vector3(0.050, 0.840, 0.070), CEDAR)
	# Keeps daylight out of the gaps between the logs.
	_mid.box(Vector3(0.0, 0.360, 0.190), Vector3(1.160, 0.560, 0.260), BARK.darkened(0.45))
	for row in 4:
		var count := 6 - row % 2
		for i in count:
			var r := _rng.randf_range(0.088, 0.104)
			var at := Vector3((i - (count - 1) * 0.5) * 0.204, 0.160 + row * 0.172, 0.400 + _rng.randf_range(-0.03, 0.03))
			_log(at, r, 0.38, BARK.lerp(PALE_BARK, _rng.randf_range(0.0, 0.35)))
	var stump := Vector3(0.36, 0.0, 0.80)
	_tube(_mid, stump - Vector3.UP * 0.02, stump + Vector3.UP * 0.34, 0.205, 0.185, BARK, 8)
	_tube(_mid, stump + Vector3.UP * 0.34, stump + Vector3.UP * 0.344, 0.155, 0.155, HONEY.lightened(0.25), 8)
	# The axe stands with its edge in the block.
	var axe := Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, -0.55), stump + Vector3(0.0, 0.40, 0.0))
	_mid.frame = xf * axe
	_tube(_mid, Vector3(0.0, 0.0, -0.05), Vector3(0.0, 0.02, 0.56), 0.016, 0.019, HONEY, 5, true, true)
	_mid.box(Vector3(0.0, -0.015, 0.0), Vector3(0.034, 0.150, 0.062), MOWER_TINTS[0])
	_mid.box(Vector3(0.0, -0.075, 0.0), Vector3(0.018, 0.060, 0.090), GALVANIZED)
	_solid_xf(xf, Vector3(0.0, 0.40, 0.21), Vector3(1.34, 0.80, 0.42))
	_solid_xf(xf, stump + Vector3.UP * 0.17, Vector3(0.36, 0.34, 0.36))


# A six-sided log that runs back from `at`: bark outside, pale wood inside.
func _log(at: Vector3, r: float, long: float, bark: Color) -> void:
	var turn := _rng.randf_range(0.0, TAU)
	var rim := PackedVector3Array()
	var wood := PackedVector3Array()
	for i in 6:
		var d := Vector3(cos(turn + TAU * i / 6.0), sin(turn + TAU * i / 6.0), 0.0)
		rim.append(at + d * r)
		wood.append(at + d * r * 0.80 + Vector3.BACK * 0.002)
	for i in 6:
		var a := rim[i]
		var b := rim[(i + 1) % 6]
		_mid.face(a, a - Vector3.BACK * long, b - Vector3.BACK * long, bark.lightened(0.10 * signf(a.y + b.y - at.y * 2.0)), b)
	var pale := HONEY.lightened(_rng.randf_range(0.28, 0.48))
	for ring: Array in [[rim, bark.darkened(0.15)], [wood, pale]]:
		var p: PackedVector3Array = ring[0]
		_mid.face(p[0], p[1], p[2], ring[1], p[3])
		_mid.face(p[0], p[3], p[4], ring[1], p[5])
