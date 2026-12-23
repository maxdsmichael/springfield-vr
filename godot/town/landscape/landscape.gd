extends Node3D
## Residential front, side and back gardens in each building's entry frame (+Z faces the street).

const Batch = preload("res://town/exteriors/batch.gd")
const Seasons := preload("res://town/seasons/landscape.gd")
const Layers = preload("res://lib/layers.gd")
const Flora := preload("res://town/flora/flora.gd")
const Backyards := preload("res://town/flora/backyards.gd")
const Models := preload("res://town/landscape/porch_models.gd")    # draws the things. Fences and beds are in yard_models.gd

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
const PARKS: Array[Rect2] = [
	Rect2(-16.0, 20.0, 68.0, 51.2),     # Market Square and greenway paths
	Rect2(-82.0, 100.0, 54.0, 68.0),    # Rose Gardens
	Rect2(224.0, 178.0, 74.0, 70.0),    # Foundry Park
]
const MULCH := Color("#634332")
const IRON := Color("#3b384a")
const RECYCLE_BLUE := Color("#2d639b")
const HOSE_GREEN := Color("#338b4c")
const WATER_BLUE := Color("#74bad6")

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

# What the stepping stones are made of (docs/materials.md). All other things are drawn by _models, with tables of their own.
const MADE := {LIMESTONE: "stone"}

# Jobs that show from the street. The first two are the variants of _yard_work.
const JOBS := ["mowing", "raking", "firewood", "watering"]

# Keep private yard geometry clear of the 6.0..7.5 m municipal streetscape strip,
# entry walks, west downspouts, neighbouring walls and special compounds.
const ROAD_CLEAR := 7.72
const TREE_ROAD_CLEAR := 8.85
const WALK_HALF_CLEAR := 1.3    # misses the porch posts, 1.08 m from the middle of the door
const DRAIN_HALF_CLEAR := 0.76
const NEIGHBOR_WALL_CLEAR := 1.14

# Planting that belongs to a block and not to one house, in world x and z. _yard plants each house by
# itself, which left 38 m of bare lawn through the middle of the block behind 742. Blocks that are not
# listed here get their gardens from town/flora/backyards.gd.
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
	"D1": {
		# The crown of Summit Ridge. One old oak and a bench that looks down over 742 and the town.
		clearing = Rect2(8.5, -121.0, 23.0, 21.0),
		trees = [[20.0, -111.0, 4.3, 0]],
		shrubs = [[17.6, -112.6, 0.55, 0.9], [22.9, -112.4, 0.45, 0.7]],
		things = [["_courtyard_bench", 20.6, -107.3, 0.0]],
		wild = [[20.0, -112.0, 74, 1.6]],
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
var _built: Batch    # fences, walls and beds: seen from as far as _far, but you also walk up to them
var _mid: Batch
var _near: Batch
var _models := Models.new()
var _body: StaticBody3D
var _landscape: Seasons
var _rng := RandomNumberGenerator.new()
var _accent: Color
var green: Flora.Planter    # the street trees join these plants, and streetscape.gd plants them all
var _land: RefCounted
var laundry := []     # [where it hangs, 0 shirt 1 trousers 2 sheet, colour, trim], at the common grade
var lawns: Array[Transform3D] = []     # a clear spot on a front lawn, scaled by the room round it for a sprinkler

var _road_xs := PackedFloat64Array()
var _road_zs := PackedFloat64Array()
var _lot_rects: Array[Rect2] = []
var _lot_ids := PackedStringArray()
var _exclusions: Array[Rect2] = []
var pads: Array[Rect2] = []      # the concrete behind the shops (flora/backyards.gd)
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
	_land = app.terrain
	green = app.green    # the parks have planted in it already
	var yards := Backyards.new(_land, green)
	yards.parks = PARKS
	pads = yards.pads

	_landscape = app.landscape
	var paint := _landscape.outdoors

	var blocks := {}
	var everyone := {}    # every building by block. The yards behind the shops need closing too
	for item in lots:
		if not (item is Dictionary):
			continue
		var lot: Dictionary = item
		var whole := String(lot.get("block", ""))
		if not everyone.has(whole):
			everyone[whole] = []
		everyone[whole].append(lot)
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
		# What a thing is made of costs memory for every corner of its batch. The paths and patches in _far
		# have no use for it, so on the PC they stay apart. The Quest shows none of it and saves the draw call.
		_built = Batch.new() if Stuff.on() else _far
		for batch: Batch in [_far, _built, _mid, _near]:
			batch.land = app.terrain
		_mid.made = MADE
		_models.yard = [_built, _mid, _near]
		_body = StaticBody3D.new()
		# Block walking, vehicle and hand contact without offering low planters as teleport floors.
		_body.collision_layer = Layers.FURNITURE | Layers.HAND_WORLD
		_body.collision_mask = 0
		_body.name = "Gardens " + key
		add_child(_body)

		var raw_list: Array = blocks[key]
		var taken: Array[Rect2] = _exclusions.duplicate()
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
				for box: Rect2 in _placed_local:
					var a := _cur_xf * Vector3(box.position.x, 0.0, box.position.y)
					var b := _cur_xf * Vector3(box.end.x, 0.0, box.end.y)
					taken.append(Rect2(a.x, a.z, b.x - a.x, b.z - a.z).abs())

		_back_gardens(key, float(roads.floor))
		app.terrain.lift_children(_body)
		if key not in ["B2", "D2"]:    # planned by hand above
			if BACK_GARDENS.has(key):
				taken.append(BACK_GARDENS[key].clearing)
			yards.block(self, key, everyone[key], taken, _far)
		_far.bake(_body, "Gardens", paint, FAR_RANGE)
		if _built != _far:
			_built.bake(_body, "Fences and beds", paint, FAR_RANGE)
		_mid.bake(_body, "Yard props", paint, MID_RANGE)
		if Stuff.on() and not _mid._points.is_empty():
			# Without their shadows the chairs and the mowers would float on the lawn.
			(_body.get_child(-1) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_near.bake(_body, "Flowers and trim", paint, NEAR_RANGE)

	# Blocks where nobody lives.
	for key: String in everyone:
		if not blocks.has(key):
			var ground := Batch.new()
			ground.land = app.terrain
			yards.block(self, key, everyone[key], _exclusions.duplicate(), ground)
			ground.bake(self, "Meadow " + key, paint, FAR_RANGE)
	_far = null
	_built = null
	_mid = null
	_near = null
	_models = null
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
	# Unmown grass in a loose ring, thickest close in, with drifts of one flower at a time.
	for ring: Array in plan.get("wild", []):
		for i in int(ring[2]):
			var at: Vector2 = Vector2.RIGHT.rotated(i * 2.4) * (1.0 + 0.62 * ring[3] * sqrt(i)) + Vector2(ring[0], ring[1])
			_plant([&"tuft", &"daisy", &"tuft", &"lavender"][(i / 6) % 4] if i % 3 else &"tuft",
					Vector3(at.x + sin(i * 5.1) * 0.5, 0.0, at.y + cos(i * 3.3) * 0.5), i, 0.85 + 0.35 * absf(sin(i * 1.7)))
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
		Rect2(87.2, -36.0, 25.6, 26.0),     # the drive-in cinema behind it, fences and screen included
		Rect2(-15.0, 70.5, 44.0, 20.5),     # Moe's Tavern, King Toot's and shop apron
		Rect2(-16.1, 53.3, 72.2, 5.4),      # and its walk out to the pavement on both sides
		Rect2(143.5, 102.5, 67.0, 64.5),    # Sector 7G plant, towers and utility yard
		Rect2(79.5, 4.5, 6.5, 4.0),         # Shop parallel parking bay (row-10)
		Rect2(74.8, -42.5, 11.2, 8.2),      # Apartment rear parking court (row-12)
	]:
		_exclusions.append(zone)
	_exclusions.append_array(PARKS)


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
	_built.frame = xf
	_mid.frame = xf
	_near.frame = xf


# Tests a local-frame horizontal footprint against already placed items in this yard,
# the building shell, front walk, west downspout, streetscape strips and neighbour lots.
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

	# Keep the west downspout and the line of its buried pipe clear to the street.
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
	_burn(1)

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
	var open := _lawn_spot(front_limit, 0.55, 0.45)
	if open.is_finite():
		_placed_local.pop_back()    # only looked at, so nothing planted later has to move
		# A sprinkler wets two metres to each side and 1.25 across. Not the wall, the walk or the pavement.
		var room := minf(minf(open.z - .2, front_limit - open.z + .3) / 1.25, (absf(open.x) - WALK_HALF_CLEAR + .5) / 2.0)
		if room > .6:
			lawns.append(_cur_xf * Transform3D(Basis(Vector3.UP, PI * .5) * Basis.from_scale(Vector3.ONE * minf(room, 1.0)), open))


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


# A raised bed. The colour of the curb says what it is built of. Answers how high the soil lies in it.
func _curbed_bed(
	x: float, z: float, w: float, d: float,
	curb_h: float, curb_t: float, curb_col: Color, soil_col: Color,
	add_collider: bool = true
) -> float:
	var soil_y := maxf(0.065, curb_h - 0.032)
	_models.bed(Vector3(x, 0.0, z), Vector2(w, d), curb_h, curb_t, curb_col, soil_col, soil_y)
	if add_collider and curb_h >= 0.16:
		_solid(Vector3(x, curb_h * 0.5, z), Vector3(w, curb_h, d))
	return soil_y


# --- TREES, SHRUBS, HEDGES & FENCES ---

# Garden planting comes from the town's shared flora. Every yard draws its luck from one sequence, so
# whatever the old hand-made leaves drew is still drawn here. Otherwise every fence and scooter behind
# them would have moved.
func _burn(draws: int) -> void:
	for i in draws:
		_rng.randi()


# `at` is in the frame of this yard, on the flat. Plants stand on the real hill.
func _plant(kind: StringName, at: Vector3, yaw: float, size: float, stretch := Vector3.ONE, seed := -1) -> void:
	var spot := _far.frame * at
	spot.y += _land.height(spot.x, spot.z)
	green.add(kind, spot, _far.frame.basis.get_euler().y + yaw, size, absi(hash(spot)) if seed < 0 else seed, stretch)


# `r` is the crown the clearances were worked out for.
func _tree(base: Vector3, r: float, species: int, district: int) -> void:
	var sp := posmod(species, 4)
	var kind: StringName = [&"oak", &"blossom", &"birch", &"pine"][sp]
	var pick := _rng.randi()
	match sp:
		0, 1:
			if sp == 0 and district == 2:
				_burn(1)
			if pick % 3 == 0 and sp == 0 and r < 4.0:    # the one on Summit Ridge is an oak
				kind = &"maple"
			_burn(26 if sp == 0 else 24)
		2:
			_burn(17 if district == 2 else 16)
	var at := _far.frame * base
	var seed := absi(hash(at))
	var plant := Flora.tree(kind, seed, 1.0)
	var size: float = r * [1.12, 1.0, 0.88, 0.95][sp] / plant.canopy
	if sp != 3:
		_landscape.understory.plant(at, 2.9)
	at.y += _land.height(at.x, at.z)
	green.add(kind, at, float(pick % 628) * 0.01, size, seed)
	_solid(base + Vector3.UP * 1.25, Vector3(plant.trunk * size * 1.6, 2.5, plant.trunk * size * 1.6))


func _tree_curb_ring(x: float, z: float, r: float, stone_col: Color) -> void:
	_models.tree_ring(Vector3(x, 0.0, z), r, stone_col)


func _shrub(at: Vector3, size: Vector3, flowering: bool = false, _ground_y: float = -0.025) -> void:
	_burn(11)
	_plant(&"bloom_shrub" if flowering else &"shrub", at, at.x * 3.1 + at.z, size.y,
			Vector3(size.x / 0.55, size.y, size.z / 0.55) / size.y)


func _hedge(x: float, z: float, width: float, h: float, flowering: bool = false) -> void:
	_burn(3 * maxi(2, ceili(width / 0.72)))
	_solid(Vector3(x, h * 0.44, z), Vector3(width - 0.06, h * 0.88, 0.52))
	var pieces := maxi(2, roundi(width / (0.72 if flowering else 0.95)))
	for i in pieces:
		var at := Vector3(x + width * ((i + 0.5) / pieces - 0.5), 0.0, z)
		if flowering:
			_plant(&"bloom_shrub", at, i * 1.9, h * 1.12, Vector3(0.95, 1.0, 0.72))
		else:
			# One seed for the run, or every metre is a green of its own.
			_plant(&"hedge", at, 0.0, 1.0, Vector3(width / pieces, h / 0.86, 1.0), absi(hash(Vector2(x, width))))


func _picket_fence(
	x: float, z: float, width: float, paint: Color,
	scalloped: bool, skip_post_side: int = 0
) -> void:
	_models.picket_fence(Vector3(x, 0.0, z), width, paint, scalloped, skip_post_side)
	_solid(Vector3(x, 0.44, z + 0.02), Vector3(width, 0.88, 0.14))


func _split_rail_fence(x: float, z: float, width: float, wood_col: Color) -> void:
	_models.split_rail_fence(Vector3(x, 0.0, z), width, wood_col)
	_solid(Vector3(x, 0.42, z), Vector3(width, 0.84, 0.15))


func _low_stone_wall(x: float, z: float, width: float, wall_col: Color) -> void:
	_models.stone_wall(Vector3(x, 0.0, z), width, wall_col)
	_solid(Vector3(x, 0.27, z), Vector3(width, 0.54, 0.30))


func _privacy_fence(world_xf: Transform3D, width: float, height: float, wood_col: Color) -> void:
	_set_frame(world_xf)
	_models.privacy_fence(Vector3.ZERO, width, height, wood_col)
	_solid_xf(world_xf, Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, 0.16))


# --- FLOWERS, PLANTERS, PERENNIAL BEDS & BIRDBATHS ---

func _flower_row(x: float, z: float, width: float, stem_h: float, soil_y: float) -> void:
	var count := maxi(3, ceili(width * 2.6))
	_burn(count + 3 * ceili(count / 2.0))
	var clumps := maxi(2, roundi(width / 0.36))
	var kind: StringName = [&"tulip", &"daisy", &"tulip", &"lavender"][absi(hash(Vector2(x, z))) % 4]
	for i in clumps:
		_plant(kind, Vector3(x + width * ((i + 0.5) / clumps - 0.5), soil_y - 0.01, z + 0.05 * sin(i * 3.7)),
				i * 2.1, stem_h / 0.30)


func _planter(x: float, z: float, width: float, masonry_col: Color) -> void:
	var soil_y := _curbed_bed(x, z, width, 0.54, 0.34, 0.085, masonry_col, SOIL)
	_models.coping(Vector3(x, 0.0, z), width, masonry_col)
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
	_models.birdbath(Vector3(x, 0.0, z))
	_solid(Vector3(x, 0.40, z), Vector3(0.66, 0.80, 0.66))


func _birdhouse(x: float, z: float) -> void:
	_models.birdhouse(Vector3(x, 0.0, z), _accent)
	_solid(Vector3(x, 0.90, z), Vector3(0.46, 1.80, 0.46))
	_shrub(Vector3(x, 0.0, z), Vector3(0.32, 0.44, 0.30), false)


# --- DOMESTIC STORIES & LIVED-IN NEIGHBORHOOD VIGNETTES ---

# White painted wood lattice trellis mounted cleanly on a window-free wall pier,
# with a grounded planter trough and climbing rose / clematis vines.
func _lattice_trellis(pier_xf: Transform3D, width: float, height: float, bloom_col: Color) -> void:
	_set_frame(pier_xf)
	var soil_y := _curbed_bed(0.0, 0.21, width + 0.14, 0.34, 0.24, 0.065, CLAY, SOIL, false)
	_models.trellis(Vector3.ZERO, width, height)
	_burn(15)
	for k in 5:
		var t := float(k) / 4.0
		_plant(&"rose", Vector3(sin(t * 3.6 - 0.7) * (width * 0.27), lerpf(soil_y, height - 0.52, t), 0.185),
				0.0, lerpf(0.56, 0.42, t), Vector3(0.8, 1.05, 0.34))
	_solid_xf(pier_xf, Vector3(0.0, height * 0.5, 0.18), Vector3(width + 0.14, height, 0.36))


# Brass wall spigot with either a two-wheeled tubular hose reel cart + watering can
# or a wall-mounted iron hose reel + concrete splash stone.
func _hose_caddy(wall_xf: Transform3D, wheeled: bool) -> void:
	_jobs.append("watering")
	_set_frame(wall_xf)
	_models.garden_tap(Vector3.ZERO)
	if wheeled:
		var cz := 0.46
		_models.hose_cart(Vector3(0.0, 0.0, cz))
		_models.watering_can(Vector3(0.40, 0.0, cz - 0.02), Color("#e05344") if (_rng.randi() % 2 == 0) else Color("#e9b53b"))
		_solid_xf(wall_xf, Vector3(0.08, 0.39, cz), Vector3(0.88, 0.78, 0.56))
	else:
		_models.hose_reel(Vector3.ZERO)
		_solid_xf(wall_xf, Vector3(0.0, 0.44, 0.22), Vector3(0.62, 0.88, 0.44))


# Galvanized steel T-post clothesline with catenary cords and a grounded laundry basket. The washing itself
# moves in the wind and is taken in when it rains, so town/life/life.gd hangs it.
func _clothesline(yard_xf: Transform3D, span: float) -> void:
	_jobs.append("laundry")
	_set_frame(yard_xf)
	var top_y := 1.88
	var sag := 0.065
	_models.clothesline(Vector3.ZERO, span, top_y, sag)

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
		if kind == 1:
			c_main = Color("#3b5d8c")
		laundry.append([yard_xf * Transform3D(Basis.IDENTITY, Vector3(gx, gy, gz)), kind, c_main, c_trim])

	var raw_basket: Color = CLOTH_TINTS[_rng.randi() % CLOTH_TINTS.size()]
	_models.laundry_basket(Vector3(-span * 0.24, 0.0, 0.02), raw_basket.darkened(0.12))
	_solid_xf(yard_xf, Vector3(0.0, 0.95, 0.0), Vector3(span + 0.16, 1.90, 0.84))


# Saturday yard work in progress: a mower with a basket of clippings, or a barrow of soil beside a heap of raked leaves.
func _yard_work(work_xf: Transform3D, variant: int) -> void:
	_jobs.append(JOBS[variant])
	_set_frame(work_xf)
	var paint_col: Color = MOWER_TINTS[_rng.randi() % MOWER_TINTS.size()]
	if variant == 0:
		_models.mower(paint_col)
		_set_frame(work_xf * Transform3D(_any_way(), Vector3(0.56, 0.0, -0.10)))
		_models.grass_basket()
		_solid_xf(work_xf, Vector3(0.16, 0.46, -0.16), Vector3(1.16, 0.92, 1.18))
	else:
		_models.barrow(paint_col)
		_any_way()    # only for its draws: the soil in the barrow had bumps too
		# The rake lies in front of the leaves with its handle on the barrow.
		var head := Vector3(-0.63, 0.035, 0.50)
		var along := (Vector3(-0.19, 0.785, 0.14) - head).normalized()
		var down := (along * along.y - Vector3.UP).normalized()
		_set_frame(work_xf * Transform3D(Basis(along.cross(down), along, down), head))
		_models.rake(paint_col)
		_set_frame(work_xf * Transform3D(_any_way(), Vector3(-0.62, 0.0, 0.08)))
		_models.leaf_pile()
		_solid_xf(work_xf, Vector3(-0.22, 0.38, 0.0), Vector3(1.42, 0.76, 1.32))


# A heap or a sack is turned another way each time. It takes three draws, as many as its bumps once did: everything
# that comes after it in the yard depends on their number.
func _any_way() -> Basis:
	return Basis(Vector3.UP, _rng.randf_range(0.0, TAU) + _rng.randf_range(0.0, TAU) + _rng.randf_range(0.0, TAU))


# Realistic household garbage & recycling setup on a raised concrete utility pad,
# optionally framed by an L-shaped cedar slat privacy screen.
func _garbage_setup(pad_xf: Transform3D, screened: bool, _count: int) -> void:
	_set_frame(pad_xf)
	var pad_w := 1.62
	var pad_d := 0.84
	var slab_top := 0.048
	_models.bin_pad(Vector2(pad_w, pad_d), slab_top, screened)
	var can := pad_xf.translated_local(Vector3(-0.38, slab_top, 0.04))
	_set_frame(can)
	_models.dustbin()
	if _rng.randf() < 0.42:
		_set_frame(can * Transform3D(_any_way(), Vector3(0.02, 0.60, 0.01)))
		_models.sack(0.205, 0.150, false)
		_set_frame(can * Transform3D(Basis(Vector3.BACK, -0.14), Vector3(0.02, 0.728, 0.0)))    # so the lid does not close
	else:
		_set_frame(can.translated_local(Vector3(0.0, 0.698, 0.0)))
	_models.dustbin_lid()
	_set_frame(pad_xf.translated_local(Vector3(0.28, slab_top, 0.02)))
	_models.recycling_cart()
	if _rng.randf() < 0.55:
		_set_frame(pad_xf * Transform3D(_any_way(), Vector3(-0.04, slab_top - 0.004, 0.23)))
		_models.sack(0.172, 0.300, true)
	_solid_xf(pad_xf, Vector3(0.0, 0.52, 0.0), Vector3(pad_w, 1.04, pad_d))


# Raised cedar timber kitchen garden with cabbages, staked tomato bushes & red fruit, and carrot greens.
func _kitchen_garden(x: float, z: float) -> void:
	_jobs.append("vegetables")
	_burn(45)
	_plant(&"vegetables", Vector3(x, 0.0, z), 0.0, 1.0, Vector3(0.77, 1.0, 0.75))
	_models.kitchen_garden(Vector3(x, 0.0, z))
	_solid(Vector3(x, 0.12, z), Vector3(2.44, 0.25, 1.52))


# Shared apartment courtyard bench on a raised stone paver apron.
func _courtyard_bench(bench_xf: Transform3D) -> void:
	_set_frame(bench_xf)
	_models.bench()
	_solid_xf(bench_xf, Vector3(0.0, 0.44, 0.0), Vector3(1.56, 0.88, 0.56))


# --- WHAT PEOPLE LEFT OUT ---
# All of these stand at the origin of their frame and face +Z. Colours come from _rng.

# A slatted porch chair with a cushion. It is narrow, to fit between the front walk and the porch post.
func _porch_chair(xf: Transform3D) -> void:
	_set_frame(xf)
	var wood: Color = [IVORY, HONEY, CEDAR, HOSE_GREEN, RECYCLE_BLUE][_rng.randi() % 5]
	var cloth: Color = CLOTH_TINTS[_rng.randi() % CLOTH_TINTS.size()]
	var back := Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(0.0, 0.400, -0.205))
	_models.porch_chair(wood, cloth, back)
	_solid_xf(xf, Vector3(0.0, 0.22, 0.01), Vector3(0.52, 0.44, 0.50))
	_solid_xf(xf * back, Vector3(0.0, 0.30, 0.0), Vector3(0.46, 0.60, 0.06))


# A coir mat beside the door, with a grown-up's and a child's boots on it. One small boot fell over.
func _boot_mat(xf: Transform3D) -> void:
	_set_frame(xf)
	_models.boot_mat()
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	var big: Color = [HOSE_GREEN.darkened(0.3), IRON, REDWOOD][_rng.randi() % 3]
	var small: Color = [Color("#ffcc53"), Color("#df594e"), WATER_BLUE][_rng.randi() % 3]
	for foot in 2:
		_boot(xf * Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.12, 0.12)),
				Vector3(side * (0.09 + 0.125 * foot), 0.035, 0.26)), 1.0, big, false)
	_boot(xf * Transform3D(Basis(Vector3.UP, side * 0.1), Vector3(side * -0.05, 0.035, 0.25)), 0.72, small, false)
	_boot(xf * Transform3D(Basis(Vector3.UP, side * 0.35) * Basis(Vector3.BACK, side * PI * 0.5),
			Vector3(side * -0.11, 0.072, 0.31)), 0.72, small, true)


# One rubber boot, toe to +Z. At a size of 1 it fits a grown-up. `lies`: it has fallen over and shows its sole.
func _boot(xf: Transform3D, size: float, tint: Color, lies: bool) -> void:
	_set_frame(xf.scaled_local(Vector3.ONE * size))
	_models.boot(tint, lies)


# The morning paper, folded once and dropped.
func _newspaper(xf: Transform3D) -> void:
	_set_frame(xf)
	_models.newspaper()


# A child's kick scooter, either on its stand or dropped on its side.
func _scooter(xf: Transform3D, dropped: bool) -> void:
	# On its side it rests on the wheels and one end of the handlebar.
	xf *= Transform3D(Basis(Vector3.BACK, 1.31), Vector3(0.33, 0.015, 0.0)) if dropped \
			else Transform3D(Basis(Vector3.BACK, 0.12), Vector3.ZERO)
	_set_frame(xf)
	var tint: Color = [MOWER_TINTS[0], WATER_BLUE, Color("#ae8be1"), Color("#ffcc53"), HOSE_GREEN][_rng.randi() % 5]
	var grip: Color = [IRON, Color("#ef688b"), RECYCLE_BLUE][_rng.randi() % 3]
	_models.scooter(tint, grip, not dropped)
	_solid_xf(xf, Vector3(0.0, 0.090, 0.010), Vector3(0.11, 0.18, 0.66))
	_solid_xf(xf, Vector3(0.0, 0.440, 0.200), Vector3(0.10, 0.52, 0.12))


# Split logs stacked against a wall, with the block and the axe in front of them.
func _woodpile(xf: Transform3D) -> void:
	_jobs.append("firewood")
	_set_frame(xf)
	_models.woodpile()
	for row in 4:
		var count := 6 - row % 2
		for i in count:
			var r := _rng.randf_range(0.088, 0.104)
			var at := Vector3((i - (count - 1) * 0.5) * 0.204, 0.160 + row * 0.172, 0.400 + _rng.randf_range(-0.03, 0.03))
			_log(xf.translated_local(at), r, _rng.randf_range(0.0, 0.35))
	_solid_xf(xf, Vector3(0.0, 0.40, 0.21), Vector3(1.34, 0.80, 0.42))
	_solid_xf(xf, Vector3(0.36, 0.17, 0.80), Vector3(0.36, 0.34, 0.36))    # the block


# One of a few logs, turned another way each time. `bleached`: how long it has dried.
func _log(xf: Transform3D, r: float, bleached: float) -> void:
	var turned := Basis(Vector3.BACK, _rng.randf_range(0.0, TAU))
	_set_frame((xf * Transform3D(turned, Vector3.ZERO)).scaled_local(Vector3.ONE * (r / 0.096)))    # drawn at 96 mm
	_models.firewood(int(_rng.randf_range(0.28, 0.48) * 1000.0) % 5, int(bleached / 0.12))
