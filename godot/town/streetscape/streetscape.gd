# Procedural batched suburban streetscape for Springfield VR.
#
# Built once at boot via `setup(app: Node, roads: Dictionary, lots: Array)`:
#   - Merges shaded, vertex-colored procedural geometry per city block into a single
#     frustum-culled `MeshInstance3D` per block using only 3 shared `StandardMaterial3D`s
#     across the entire town (opaque shaded vertex color, night-emissive lantern glass,
#     and translucent bus-shelter windscreen glass).
#   - Populates varied multi-species roadside trees, boxwood & flowering hedges, cast-iron
#     & cedar benches, fire hydrants, curbside rural mailboxes & corner blue postal drop-boxes,
#     creosote utility poles with transformers & catenary-sagging overhead wires, gooseneck &
#     acorn street lamp posts, slatted & galvanized refuse cans, and barrel-vault bus shelters.
#   - Enforces all road/sidewalk clearances (>= 2.0 m clear pedestrian sidewalk path, setbacks
#     strictly in 6.0..7.5 m off road centers), lot entry walks (+-1.6 m around `entry.x`),
#     roof drain lines (+-0.7 m around `outlet.x`), building footprints (`lot.rect`),
#     742 Evergreen Terrace (`x: -11..21, z: -25..23`), and cooling towers (`(166,105)`,
#     `(197,105)` r=9).
#   - Exposes `set_night(share: float)` to fade warm emissive lantern globes in O(1) material
#     updates with zero dynamic lights and zero scene-tree walks.
extends Node3D

const MeshBuilder := preload("res://town/streetscape/mesh_builder.gd")
const StreetProps := preload("res://town/streetscape/street_props.gd")
const TactileProps := preload("res://town/streetscape/tactile_props.gd")
const Flora := preload("res://town/flora/flora.gd")

const DEFAULT_XS := [-244.0, -166.0, -88.0, -22.0, 62.0, 136.0, 218.0, 304.0]
const DEFAULT_ZS := [-154.0, -68.0, 16.98, 95.0, 173.0, 253.0, 332.0]
const DEFAULT_FLOOR := -0.34

const SIDEWALK_OUTER := 5.9
const SETBACK_MIN := 6.0
const SETBACK_MAX := 7.5
const CORNER_INSET := 8.3

const ENTRY_HALF_CLEAR := 1.6
const OUTLET_HALF_CLEAR := 0.7

const KEEP_CLEAR_742 := Rect2(-11.0, -25.0, 32.0, 48.0)

# KEEP_CLEAR_742 keeps poles and wires away from the house, and it left Evergreen Terrace without one
# street tree. These are placed by eye. Crowns start above head height, so they close the sky over the
# road and leave every door in view. By block: x, z, species, size, seed.
const TERRACE_TREES := {
	Vector2i(3, 1): [
		[-3.7, 9.7, 4, 1.0, 17],     # inside the picket fence next door
		[33.25, 9.98, 3, 1.0, 40],
	],
	Vector2i(3, 2): [
		[-10.9, 24.1, 4, 0.95, 26],   # low, so the clock on Town Hall shows over it from 742
		[-0.4, 23.8, 3, 1.0, 95],
		[11.6, 24.2, 1, 1.06, 63],
		[34.1, 24.2, 4, 1.0, 8],
		[51.5, 24.4, 1, 0.92, 132],
	],
}
# What each species number above and in _build_block plants, and how wide its crown was drawn at size 1.
const STREET_TREES: Array[StringName] = [&"oak", &"maple", &"poplar", &"birch", &"blossom"]
const CROWNS := [2.45, 2.2, 1.22, 2.1, 2.0]
const TOWER_A := Vector2(166.0, 105.0)
const TOWER_B := Vector2(197.0, 105.0)
const TOWER_RADIUS := 9.0

const MAX_HERO_MAILBOXES := 8
const MAX_HERO_DROPBOXES := 2
const MAX_HERO_TRASH_CANS := 2

# The pole can move around driveways. Keep the final mount for seasonal lights.
var lamp_mounts: Array[Transform3D] = []
# The globe of each: on an arm over the walk by a street, on top of the post beside a park.
var lamp_globes := PackedVector3Array()
var wires: Array[PackedVector3Array] = []      # both ends of the top wires, where birds sit
var shelters := PackedVector3Array()      # the foot of each bus shelter
var lamp_sites := PackedInt32Array()      # and the building whose district feeds it (main.gd, feeder)

var _app: Node
var _shine := 0.0
var _road_floor := DEFAULT_FLOOR
var _xs := PackedFloat64Array()
var _zs := PackedFloat64Array()

var _opaque_material: StandardMaterial3D
var _lantern_material: StandardMaterial3D
var _lantern_out: StandardMaterial3D      # the same glass without power
var _glass := {}      # district -> its globes: [mesh, surface]
var _glass_material: StandardMaterial3D

var _pole_shape: CylinderShape3D
var _lamp_shape: CylinderShape3D
var _mailbox_shape: CylinderShape3D
var _tree_slim_shape: CylinderShape3D
var _tree_wide_shape: CylinderShape3D

var _green: Flora.Planter
var _keep_off_rects: Array[Rect2] = []
var _sign_rects: Array[Rect2] = []     # the ground in front of a shop's sign, where no crown may hang
var _church_sign := Vector3.INF
var _building_rects: Array[Rect2] = []
var _hero_mailboxes := 0
var _hero_dropboxes := 0
var _hero_trash_cans := 0


func _init() -> void:
	name = "Streetscape"
	# Prevent House auto-outline hooks from duplicating full-block merged meshes if parented under House.
	set_meta("no_ink", true)
	set_process(false)
	set_physics_process(false)
	_ensure_shared_resources()


func setup(app: Node, roads: Dictionary, lots: Array) -> void:
	_app = app
	_ensure_shared_resources()
	_clear_previous_build()
	# Reserve a place to stand under an open lid and read from the pavement.
	# Moving a lot takes this clearance with its sign.
	var fixtures: Node = app.get("storefronts")
	_church_sign = Vector3.INF
	if fixtures:
		for board: Node3D in fixtures.boards.values():
			var at := board.global_position
			_keep_off_rects.append(Rect2(at.x - 1.76, at.z - .22, 3.52, 3.66))
		if fixtures.boards.has("row-03"):
			_church_sign = fixtures.boards["row-03"].global_position

	var raw_xs: Variant = roads.get("xs", DEFAULT_XS) if roads != null else DEFAULT_XS
	var raw_zs: Variant = roads.get("zs", DEFAULT_ZS) if roads != null else DEFAULT_ZS
	_xs = _to_sorted_floats(raw_xs, DEFAULT_XS)
	_zs = _to_sorted_floats(raw_zs, DEFAULT_ZS)
	_road_floor = float(roads.get("floor", DEFAULT_FLOOR)) if roads != null else DEFAULT_FLOOR

	if _xs.size() < 2 or _zs.size() < 2:
		return

	var cols := _xs.size() - 1
	var rows := _zs.size() - 1
	var parsed_lots := _parse_lots_and_corridors(lots, cols, rows)
	var block_lots: Array = parsed_lots[0]
	var block_flags: Array = parsed_lots[1]

	_hero_mailboxes = 0
	_hero_dropboxes = 0
	_hero_trash_cans = 0
	lamp_mounts.clear()
	lamp_globes.clear()
	lamp_sites.clear()
	shelters.clear()
	_glass.clear()

	# Build Evergreen-Terrace-adjacent blocks first in hero tactile allocation priority,
	# while creating block nodes in deterministic (ix, iz) grid order.
	var block_order: Array[Vector2i] = []
	for iz in rows:
		for ix in cols:
			block_order.append(Vector2i(ix, iz))
	var evergreen_focus := Vector2(8.0, 16.98)
	block_order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var ca := Vector2(0.5 * (_xs[a.x] + _xs[a.x + 1]), 0.5 * (_zs[a.y] + _zs[a.y + 1]))
		var cb := Vector2(0.5 * (_xs[b.x] + _xs[b.x + 1]), 0.5 * (_zs[b.y] + _zs[b.y + 1]))
		return ca.distance_squared_to(evergreen_focus) < cb.distance_squared_to(evergreen_focus)
	)

	var gardens: Node = app.get_node("Gardens")
	_green = gardens.green    # one planter for streets and gardens halves what is drawn
	for cell: Vector2i in block_order:
		var idx := cell.y * cols + cell.x
		var lots_in_block: Array = block_lots[idx]
		var flags: Dictionary = block_flags[idx]
		_build_block(cell.x, cell.y, lots_in_block, flags)
	_green.finish(self, "Town plants", 0.0)
	_green = null
	gardens.green = null

	_apply_lantern_state()


# Warms the lantern globes across all street lamp posts, 0 to 1, in O(1) without lights or tree walks.
func set_night(share: float) -> void:
	_shine = share
	_ensure_shared_resources()
	_apply_lantern_state()


## A mesh of lamp globes on one district. valley.gd hangs its own here too.
func hang(mesh: ArrayMesh, surface: int, site: int) -> void:
	_glass.get_or_add(_app.lots[site].block, []).append([mesh, surface])


func set_power(block: String, on: bool) -> void:
	for glass: Array in _glass.get(block, []):
		glass[0].surface_set_material(glass[1], _lantern_material if on else _lantern_out)


# Resets any articulated tactile street props (mailbox doors/flags, chutes, lids, route drums).
func tidy() -> void:
	for n: Node in find_children("*", "Holdable", true, false):
		if n.has_method("tidy"):
			n.tidy()


func _ensure_shared_resources() -> void:
	if _opaque_material == null:
		_opaque_material = StandardMaterial3D.new()
		_opaque_material.resource_name = "StreetscapeOpaque"
		_opaque_material.albedo_color = Color.WHITE
		_opaque_material.vertex_color_use_as_albedo = true
		_opaque_material.vertex_color_is_srgb = true
		_opaque_material.roughness = 1.0
		_opaque_material.metallic = 0.0
		_opaque_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_opaque_material.cull_mode = BaseMaterial3D.CULL_BACK

	if _lantern_material == null:
		_lantern_material = StandardMaterial3D.new()
		_lantern_material.resource_name = "StreetscapeLanternGlobe"
		_lantern_material.vertex_color_use_as_albedo = true
		_lantern_material.vertex_color_is_srgb = true
		_lantern_material.roughness = 0.45
		_lantern_material.metallic = 0.0
		_lantern_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_lantern_material.cull_mode = BaseMaterial3D.CULL_BACK
		# Keep emission enabled permanently from boot and modulate energy so toggling
		# day/night at runtime never triggers a GLSL shader variant compilation hitch.
		_lantern_material.emission_enabled = true
		_lantern_material.emission = Color("#FFC94A")
		_lantern_out = _lantern_material.duplicate()
		_lantern_out.albedo_color = Color("#F5EDD6")
		_lantern_out.emission_energy_multiplier = 0.0
		_apply_lantern_state()

	if _glass_material == null:
		_glass_material = StandardMaterial3D.new()
		_glass_material.resource_name = "StreetscapeShelterGlass"
		_glass_material.albedo_color = Color.WHITE
		_glass_material.vertex_color_use_as_albedo = true
		_glass_material.vertex_color_is_srgb = true
		_glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_glass_material.roughness = 0.30
		_glass_material.metallic = 0.0
		_glass_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	if _pole_shape == null:
		_pole_shape = CylinderShape3D.new()
		_pole_shape.radius = 0.15
		_pole_shape.height = 3.2
	if _lamp_shape == null:
		_lamp_shape = CylinderShape3D.new()
		_lamp_shape.radius = 0.14
		_lamp_shape.height = 2.8
	if _mailbox_shape == null:
		_mailbox_shape = CylinderShape3D.new()
		_mailbox_shape.radius = 0.06
		_mailbox_shape.height = 0.96
	if _tree_slim_shape == null:
		_tree_slim_shape = CylinderShape3D.new()
		_tree_slim_shape.radius = 0.18
		_tree_slim_shape.height = 2.5
	if _tree_wide_shape == null:
		_tree_wide_shape = CylinderShape3D.new()
		_tree_wide_shape.radius = 0.25
		_tree_wide_shape.height = 2.5


func _apply_lantern_state() -> void:
	if _lantern_material == null:
		return
	_lantern_material.albedo_color = Color("#F5EDD6").lerp(Color("#FFF4B8"), _shine)
	_lantern_material.emission = Color("#FFD052")
	_lantern_material.emission_energy_multiplier = 1.55 * _shine


func _clear_previous_build() -> void:
	_keep_off_rects.clear()
	_sign_rects.clear()
	# The greenway, tavern alley and loading aprons are used by pedestrians.
	# The last two are the drives of the houses on either side of 742.
	for bounds: Rect2 in [Rect2(-6,84.8,25,6.6), Rect2(-6,70,8.2,15), Rect2(92,4,16,7.3),
			Rect2(4,21,4,53), Rect2(161,156,32,10.9),
			Rect2(-12.6,4,2.6,9.5), Rect2(44.2,4,2.6,9.5)]:
		_keep_off_rects.append(bounds)
	_building_rects.clear()
	for child in get_children():
		remove_child(child)
		child.free()


static func _to_sorted_floats(raw: Variant, fallback: Array) -> PackedFloat64Array:
	var vals: Array[float] = []
	if raw is Array or raw is PackedFloat32Array or raw is PackedFloat64Array or raw is PackedInt32Array or raw is PackedInt64Array:
		for v in raw:
			vals.append(float(v))
	if vals.is_empty():
		for v in fallback:
			vals.append(float(v))
	vals.sort()
	var out := PackedFloat64Array()
	for f: float in vals:
		out.append(f)
	return out


func _find_block_index(val: float, grid: PackedFloat64Array) -> int:
	for i in grid.size() - 1:
		if val >= grid[i] and val <= grid[i + 1]:
			return i
	if val < grid[0]:
		return 0
	return grid.size() - 2


func _front_road_z(z_ref: float, front: String) -> float:
	if front == "north":
		var best_n := _zs[0]
		for rz: float in _zs:
			if rz <= z_ref + 1.0:
				best_n = rz
		return best_n
	elif front == "south":
		for rz: float in _zs:
			if rz >= z_ref - 1.0:
				return rz
		return _zs[_zs.size() - 1]
	return _nearest_road(z_ref, _zs)


static func _nearest_road(val: float, grid: PackedFloat64Array) -> float:
	var best := grid[0]
	var best_d := absf(val - best)
	for r: float in grid:
		var d := absf(val - r)
		if d < best_d:
			best_d = d
			best = r
	return best


# Parses all lot dictionaries, assigns each lot to its grid block, and registers strict
# 2D keep-off corridors for every building footprint, entry walk (+-1.6m x), and drain outlet (+-0.7m x).
func _parse_lots_and_corridors(lots: Array, cols: int, rows: int) -> Array:
	var per_block: Array = []
	var block_flags: Array = []
	for _i in cols * rows:
		per_block.append([])
		block_flags.append({"has_park": false, "has_industrial": false, "lot_count": 0})

	if lots == null:
		return [per_block, block_flags]

	for item in lots:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var rect: Rect2 = d.get("rect", Rect2()) if d.get("rect") is Rect2 else Rect2()
		var id_s := String(d.get("id", ""))
		var kind_s := String(d.get("kind", "")).to_lower()
		var id_low := id_s.to_lower()
		var front_s := String(d.get("front", "south")).to_lower()
		var special_b := bool(d.get("special", false))
		var has_rect := rect.size.x > 0.1 and rect.size.y > 0.1

		var is_park := ("square" in kind_s) or ("park" in kind_s) or ("plaza" in kind_s) \
			or ("square" in id_low) or ("park" in id_low) or ("plaza" in id_low)
		var is_industrial := ("plant" in kind_s) or ("nuclear" in kind_s) or ("indust" in kind_s) \
			or ("factory" in kind_s) or ("plant" in id_low)
		var is_commercial := special_b or ("shop" in kind_s) or ("store" in kind_s) or ("mart" in kind_s) \
			or ("tavern" in kind_s) or ("bar" in kind_s) or ("burger" in kind_s) or ("school" in kind_s) \
			or ("civic" in kind_s) or ("hall" in kind_s) or ("church" in kind_s) or ("office" in kind_s) \
			or ("commercial" in kind_s) or (has_rect and rect.size.x > 34.0)

		if has_rect and not is_park:
			_building_rects.append(rect.grow(0.42))
		elif has_rect and is_park:
			# Keep off any central monument/paved plaza rect while allowing perimeter setback framing if outside rect.
			_building_rects.append(rect.grow(0.20))

		var has_entry := d.has("entry") and (d.get("entry") is Vector3)
		var entry_v: Vector3 = d.get("entry", Vector3.ZERO) if has_entry else Vector3(
			rect.get_center().x,
			_road_floor,
			rect.end.y if front_s == "south" else rect.position.y
		)
		var rz_front := _front_road_z(entry_v.z, front_s)

		if (has_entry or has_rect) and not is_nan(entry_v.x) and not is_inf(entry_v.x):
			var z_lo := minf(entry_v.z, rz_front)
			var z_hi := maxf(entry_v.z, rz_front)
			if has_rect:
				if front_s == "south":
					z_lo = minf(z_lo, rect.end.y - 1.0)
				elif front_s == "north":
					z_hi = maxf(z_hi, rect.position.y + 1.0)
			_keep_off_rects.append(Rect2(
				entry_v.x - ENTRY_HALF_CLEAR,
				z_lo - 1.2,
				ENTRY_HALF_CLEAR * 2.0,
				(z_hi - z_lo) + 2.4
			))

			if kind_s in ["shop", "kwik", "moes"]:
				_sign_rects.append(Rect2(entry_v.x - 3.0, z_lo, 6.0, z_hi - z_lo))

		if d.has("outlet") and (d.get("outlet") is Vector3):
			var outlet_v: Vector3 = d.get("outlet")
			if not is_nan(outlet_v.x) and not is_inf(outlet_v.x) and not is_nan(outlet_v.z) and not is_inf(outlet_v.z):
				var rz_out := _nearest_road(outlet_v.z, _zs)
				var oz_lo := minf(outlet_v.z, minf(rz_out, rz_front))
				var oz_hi := maxf(outlet_v.z, maxf(rz_out, rz_front))
				_keep_off_rects.append(Rect2(
					outlet_v.x - OUTLET_HALF_CLEAR,
					oz_lo - 1.0,
					OUTLET_HALF_CLEAR * 2.0,
					(oz_hi - oz_lo) + 2.0
				))

		var ref_pt := rect.get_center() if has_rect else Vector2(entry_v.x, entry_v.z)
		var ix := _find_block_index(ref_pt.x, _xs)
		var iz := _find_block_index(ref_pt.y, _zs)
		var b_idx := iz * cols + ix
		var parsed := {
			"id": id_s,
			"kind": kind_s,
			"rect": rect,
			"has_rect": has_rect,
			"front": front_s,
			"entry": entry_v,
			"has_entry": has_entry,
			"special": special_b,
			"is_park": is_park,
			"is_industrial": is_industrial,
			"is_commercial": is_commercial,
			"is_residential": not is_park and not is_industrial and not is_commercial,
		}
		(per_block[b_idx] as Array).append(parsed)
		var fl: Dictionary = block_flags[b_idx]
		fl["lot_count"] = int(fl["lot_count"]) + 1
		if is_park:
			fl["has_park"] = true
		if is_industrial:
			fl["has_industrial"] = true

	return [per_block, block_flags]


# Deterministic hash helper so streetscape layouts never jitter between runs.
static func _hash_int(a: int, b: int, salt: int) -> int:
	var h := (a * 73856093) ^ (b * 19349663) ^ (salt * 83492791)
	return absi(h)


# Builds a right-handed local-to-world Transform3D at ground level with +Z facing `to_road`.
func _make_edge_xf(px: float, pz: float, to_road: Vector3) -> Transform3D:
	var fwd := Vector3(to_road.x, 0.0, to_road.z).normalized()
	var right := Vector3.UP.cross(fwd).normalized()
	return Transform3D(Basis(right, Vector3.UP, fwd), Vector3(px, _floor_at(px, pz), pz))


func _floor_at(x: float, z: float) -> float:
	return _road_floor + _app.terrain.height(x, z)


# Comprehensive clearance test for any candidate prop at `(px, pz)`:
#   - `half_along`, `half_perp`: horizontal extents along sidewalk (+-X local) and perpendicular (+-Z local)
#   - `roadward_ground_r`: pedestrian-height extent toward the sidewalk (must leave full 2.4m sidewalk clear!)
#   - `outer_r`: full 3D bounding radius (including tree crown overhang / lamp arm!) tested against
#     742 Evergreen Terrace, cooling towers, entry walks (+-1.6m), drain outlets (+-0.7m), and buildings.
func _is_spot_clear(
	px: float, pz: float, to_road: Vector3,
	own_road_coord: float, is_ew_edge: bool,
	half_along: float, half_perp: float,
	roadward_ground_r: float, outer_r: float,
	placed: Array, corner_margin := CORNER_INSET, beside_742 := false
) -> bool:
	# 1. Prop center must sit strictly inside the 6.0..7.5 m setback strip off its own road center,
	#    and its pedestrian-height geometry must stay completely off the 3.5..5.9 m sidewalk (>= 5.95 m).
	var own_coord := pz if is_ew_edge else px
	var setback := absf(own_coord - own_road_coord)
	if setback < SETBACK_MIN - 0.001 or setback > SETBACK_MAX + 0.001:
		return false
	if setback - roadward_ground_r < SIDEWALK_OUTER + 0.05:
		return false

	# 2. Stay clear of every other road's carriageway, 2.4 m sidewalk, and corner intersection apron.
	for rx: float in _xs:
		var dx := absf(px - rx)
		if is_ew_edge:
			if dx < maxf(corner_margin, SETBACK_MIN + half_along):
				return false
		else:
			if absf(rx - own_road_coord) > 0.05 and dx < SETBACK_MIN + half_perp:
				return false
	for rz: float in _zs:
		var dz := absf(pz - rz)
		if not is_ew_edge:
			if dz < maxf(corner_margin, SETBACK_MIN + half_along):
				return false
		else:
			if absf(rz - own_road_coord) > 0.05 and dz < SETBACK_MIN + half_perp:
				return false

	# 3. Hard exclusion: 742 Evergreen Terrace (x -11..21, z -25..23) including full canopy overhang.
	#    Only the hand-placed TERRACE_TREES may stand here.
	var p2 := Vector2(px, pz)
	if not beside_742 and KEEP_CLEAR_742.grow(outer_r + 0.16).has_point(p2):
		return false

	# 4. Hard exclusion: Cooling towers at (166, 105) and (197, 105) with radius 9 m.
	if p2.distance_to(TOWER_A) < TOWER_RADIUS + outer_r + 0.28:
		return false
	if p2.distance_to(TOWER_B) < TOWER_RADIUS + outer_r + 0.28:
		return false

	# 5. World-aligned horizontal bounding box of the prop tested against every entry path (+-1.6m),
	#    every drain outlet (+-0.7m), and every building footprint (`lot.rect`).
	var wx := half_along if is_ew_edge else half_perp
	var wz := half_perp if is_ew_edge else half_along
	var full_wx := maxf(wx, outer_r)
	var full_wz := maxf(wz, outer_r)
	var prop_box := Rect2(px - full_wx - 0.06, pz - full_wz - 0.06, (full_wx + 0.06) * 2.0, (full_wz + 0.06) * 2.0)

	for ko: Rect2 in _keep_off_rects:
		if prop_box.intersects(ko):
			return false

	if outer_r > 1.0:
		for sr: Rect2 in _sign_rects:
			if prop_box.intersects(sr):
				return false

	var ground_box := Rect2(px - wx, pz - wz, wx * 2.0, wz * 2.0)
	for br: Rect2 in _building_rects:
		if ground_box.intersects(br):
			return false
		# Also prevent wide tree crowns from clipping into tall building walls.
		if outer_r > 0.9 and prop_box.grow(-0.25).intersects(br):
			return false

	# 6. Mutual spacing against previously placed props in this block.
	var self_space := maxf(maxf(half_along, half_perp), roadward_ground_r)
	for item: Array in placed:
		var other_p: Vector2 = item[0]
		var other_r := float(item[1])
		if p2.distance_to(other_p) < self_space + other_r + 0.22:
			return false

	return true


# Verifies that an overhead wire span segment (a -> b) never crosses 742 Evergreen Terrace,
# either cooling tower, or any building footprint.
func _is_wire_span_clear(a: Vector2, b: Vector2) -> bool:
	var span := a.distance_to(b)
	if span < 7.0 or span > 39.0:
		return false
	var pad_742 := KEEP_CLEAR_742.grow(0.45)
	if _segment_hits_rect(a, b, pad_742):
		return false
	if _point_to_segment_dist(TOWER_A, a, b) < TOWER_RADIUS + 0.65:
		return false
	if _point_to_segment_dist(TOWER_B, a, b) < TOWER_RADIUS + 0.65:
		return false
	for br: Rect2 in _building_rects:
		if _segment_hits_rect(a, b, br):
			return false
	return true


static func _point_to_segment_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 1e-6:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _segment_hits_rect(a: Vector2, b: Vector2, r: Rect2) -> bool:
	if r.has_point(a) or r.has_point(b):
		return true
	var steps := 12
	for i in range(1, steps):
		var p := a.lerp(b, float(i) / float(steps))
		if r.has_point(p):
			return true
	return false


func _add_trunk_or_pole_collider(body: StaticBody3D, px: float, pz: float, shape: CylinderShape3D) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(px, _floor_at(px, pz) + shape.height * 0.5, pz)
	body.add_child(cs)


# Plants a street tree with the crown width the clearances were worked out for. Returns its trunk radius.
func _plant_tree(x: float, z: float, species: int, size: float, seed: int) -> float:
	var plant := Flora.tree(STREET_TREES[species], seed, 1.0)
	var grown: float = CROWNS[species] * size / plant.canopy
	_green.add(STREET_TREES[species], Vector3(x, _floor_at(x, z), z), float(seed % 628) * 0.01, grown, seed)
	return plant.trunk * grown


# A clipped hedge (style 0) or a row of flowering bushes. Each piece stands at its own height on the hill.
func _plant_hedge(x: float, z: float, to_road: Vector3, length: float, height: float, style: int, seed: int) -> void:
	var along := Vector3.UP.cross(to_road)
	var pieces := maxi(2, roundi(length / (0.95 if style == 0 else 0.72)))
	for k in pieces:
		var at := Vector3(x, 0.0, z) + along * length * ((k + 0.5) / pieces - 0.5)
		at.y = _floor_at(at.x, at.z)
		if style == 0:
			_green.add(&"hedge", at, atan2(to_road.x, to_road.z), 1.0, seed, Vector3(length / pieces, height / 0.86, 0.95))
		else:
			_green.add(&"bloom_shrub", at, float((seed + k * 37) % 63) * 0.1, height, seed, Vector3(0.62, 1.0 + 0.12 * (k % 2), 0.46) / height)


# Populates and batches all streetscape geometry, pole/tree trunk colliders, and tactile props for one city block.
func _build_block(ix: int, iz: int, lots_in_block: Array, flags: Dictionary) -> void:
	var x_w := float(_xs[ix])
	var x_e := float(_xs[ix + 1])
	var z_n := float(_zs[iz])
	var z_s := float(_zs[iz + 1])
	if x_e - x_w < 18.0 or z_s - z_n < 18.0:
		return

	var block_seed := _hash_int(ix + 11, iz + 23, 101)
	var is_park_block := bool(flags.get("has_park", false))
	var is_open_square := int(flags.get("lot_count", 0)) == 0
	var is_industrial_block := bool(flags.get("has_industrial", false)) or (ix == 5 and iz == 3)

	var block_root := Node3D.new()
	block_root.name = "Block_%d_%d" % [ix, iz]
	add_child(block_root)

	var mb := MeshBuilder.new()
	var site: int = _app.feeder(Vector3((x_w + x_e) * 0.5, 0.0, (z_n + z_s) * 0.5))
	var placed: Array = []   # Array of [Vector2(px, pz), spacing_radius]

	var collider_body := StaticBody3D.new()
	collider_body.name = "MajorPolesAndTrees"
	collider_body.collision_layer = Layers.FURNITURE | Layers.HAND_WORLD
	collider_body.collision_mask = 0

	# If this block is a public park/square (or open plaza block with 0 building lots),
	# reserve wide axial gateway openings at the midpoints of all 4 sides so plaza walks stay clear.
	var park_gate_rects: Array[Rect2] = []
	if ix == 1 and iz == 2:
		park_gate_rects.append(Rect2(-132.71,21.0,9.4,24.0))
	if ix == 1 and iz == 1:
		# The manor gates show through here from the school playground.
		park_gate_rects.append(Rect2(-126,-63,5,4))
	if ix == 4 and iz == 2:
		park_gate_rects.append(Rect2(90.5,22.8,10,9.6))
	if ix == 3 and iz == 2:
		# Market Square shares its block with shops, but its walk still needs both its mouths.
		park_gate_rects.append(Rect2(-17.0, 53.4, 6.0, 5.2))
		park_gate_rects.append(Rect2(51.0, 53.4, 6.0, 5.2))
	if is_park_block or is_open_square:
		var mid_x := 0.5 * (x_w + x_e)
		var mid_z := 0.5 * (z_n + z_s)
		park_gate_rects.append(Rect2(mid_x - 3.2, z_n, 6.4, z_s - z_n))
		park_gate_rects.append(Rect2(x_w, mid_z - 3.2, x_e - x_w, 6.4))

	var edges := [
		{"name": "south", "ew": true, "road": z_s, "sign": -1.0, "to_road": Vector3(0.0, 0.0, 1.0), "lo": x_w, "hi": x_e},
		{"name": "north", "ew": true, "road": z_n, "sign": 1.0, "to_road": Vector3(0.0, 0.0, -1.0), "lo": x_w, "hi": x_e},
		{"name": "west", "ew": false, "road": x_w, "sign": 1.0, "to_road": Vector3(-1.0, 0.0, 0.0), "lo": z_n, "hi": z_s},
		{"name": "east", "ew": false, "road": x_e, "sign": -1.0, "to_road": Vector3(1.0, 0.0, 0.0), "lo": z_n, "hi": z_s},
	]

	var spot_ok := func(
		px: float, pz: float, to_road: Vector3, road_c: float, ew: bool,
		h_along: float, h_perp: float, road_r: float, out_r: float, c_margin := CORNER_INSET
	) -> bool:
		if not park_gate_rects.is_empty():
			var wx := maxf(h_along if ew else h_perp, out_r)
			var wz := maxf(h_perp if ew else h_along, out_r)
			var pb := Rect2(px - wx, pz - wz, wx * 2.0, wz * 2.0)
			for gr: Rect2 in park_gate_rects:
				if pb.intersects(gr):
					return false
		return _is_spot_clear(px, pz, to_road, road_c, ew, h_along, h_perp, road_r, out_r, placed, c_margin)

	# -------------------------------------------------------------------------
	# 1. SUBURBAN BUS SHELTERS (select collector stops + Evergreen Terrace stop)
	# -------------------------------------------------------------------------
	var want_shelter_edge := -1
	if ix == 3 and iz == 2:
		want_shelter_edge = 1   # North edge of Block (3,2): right on Evergreen Terrace (z = 16.98) east of 742!
	elif not is_industrial_block and ((ix + iz * 2) % 5 == 0):
		want_shelter_edge = (ix + iz) % 2   # South or North collector road

	if want_shelter_edge >= 0:
		var se: Dictionary = edges[want_shelter_edge]
		var s_ew := bool(se["ew"])
		var s_road := float(se["road"])
		var s_sign := float(se["sign"])
		var s_dir: Vector3 = se["to_road"]
		var s_lo := float(se["lo"]) + 13.0
		var s_hi := float(se["hi"]) - 13.0
		var candidates := [
			lerpf(s_lo, s_hi, 0.68),
			lerpf(s_lo, s_hi, 0.34),
			lerpf(s_lo, s_hi, 0.52),
			lerpf(s_lo, s_hi, 0.82),
		]
		var shelter_setback := 6.74
		for cand_t: float in candidates:
			var sx := cand_t if s_ew else (s_road + s_sign * shelter_setback)
			var sz := (s_road + s_sign * shelter_setback) if s_ew else cand_t
			if spot_ok.call(sx, sz, s_dir, s_road, s_ew, 1.62, 0.62, 0.62, 1.72, 10.0):
				var sh_xf := _make_edge_xf(sx, sz, s_dir)
				var sh_label := "TactileBusShelter_%d_%d" % [ix, iz]
				TactileProps.add_tactile_bus_shelter(block_root, _app, mb, sh_xf, _opaque_material, sh_label)
				shelters.append(sh_xf.origin)
				placed.append([Vector2(sx, sz), 2.15])

				# Companion slatted municipal litter bin beside the bus shelter.
				var bin_along := cand_t + 2.35
				var bx := bin_along if s_ew else (s_road + s_sign * 6.32)
				var bz := (s_road + s_sign * 6.32) if s_ew else bin_along
				if spot_ok.call(bx, bz, s_dir, s_road, s_ew, 0.28, 0.28, 0.26, 0.35):
					StreetProps.add_refuse_can(mb, _make_edge_xf(bx, bz, s_dir), 0, true)
					placed.append([Vector2(bx, bz), 0.75])
				break

	# -------------------------------------------------------------------------
	# 2. LOT-DRIVEN FRONTAGE PROPS (Mailboxes, Front Hedges, Curbside Trash Cans)
	# -------------------------------------------------------------------------
	var block_mailboxes_placed := 0
	for li in lots_in_block.size():
		var lot: Dictionary = lots_in_block[li]
		if not bool(lot["is_residential"]):
			continue
		var front_s := String(lot["front"])
		var use_north := front_s == "north"
		var le: Dictionary = edges[1 if use_north else 0]
		var l_road := float(le["road"])
		var l_sign := float(le["sign"])
		var l_dir: Vector3 = le["to_road"]
		var entry_v: Vector3 = lot["entry"]
		var has_rect := bool(lot["has_rect"])
		var l_rect: Rect2 = lot["rect"]
		var lot_x0 := l_rect.position.x if has_rect else (entry_v.x - 9.0)
		var lot_x1 := l_rect.end.x if has_rect else (entry_v.x + 9.0)
		var lot_seed := _hash_int(block_seed + li * 13, roundi(entry_v.x * 10.0), 37)

		# 2a. Curbside rural mailbox placed neatly beside the lot's entry walk (outside +-1.6m).
		var mb_setback := 6.24
		var mb_z := l_road + l_sign * mb_setback
		var side_pref := 1.0 if (lot_seed % 2 == 0) else -1.0
		var mb_offsets := [2.25 * side_pref, -2.25 * side_pref, 3.10 * side_pref, -3.10 * side_pref]
		for m_off: float in mb_offsets:
			var mx := entry_v.x + m_off
			if mx < lot_x0 + 0.6 or mx > lot_x1 - 0.6:
				continue
			if spot_ok.call(mx, mb_z, l_dir, l_road, true, 0.22, 0.26, 0.25, 0.42):
				var m_xf := _make_edge_xf(mx, mb_z, l_dir)
				var col_idx := posmod(lot_seed, StreetProps.MAILBOX_COLORS.size())
				var mb_col: Color = StreetProps.MAILBOX_COLORS[col_idx]
				var flag_up := (lot_seed % 3) == 0
				if _hero_mailboxes < MAX_HERO_MAILBOXES:
					_hero_mailboxes += 1
					var m_label := "TactileMailbox_%d" % _hero_mailboxes
					TactileProps.add_tactile_mailbox(block_root, mb, m_xf, mb_col, flag_up, _opaque_material, m_label)
				else:
					StreetProps.add_rural_mailbox_static(mb, m_xf, mb_col, flag_up)
				_add_trunk_or_pole_collider(collider_body, mx, mb_z - l_dir.z * 0.06, _mailbox_shape)   # its post: a car stops there
				placed.append([Vector2(mx, mb_z), 0.85])
				block_mailboxes_placed += 1
				break

		# 2b. Front lawn roadside hedges framing the lot inside the setback strip (s = 7.14 m).
		var h_setback := 7.14
		var hz := l_road + l_sign * h_setback
		for h_side: float in [-1.0, 1.0]:
			if ((lot_seed + int(h_side + 2.0)) % 3) == 0:
				continue
			var h_len := lerpf(2.1, 3.3, float((lot_seed + int(h_side * 7.0)) % 10) / 9.0)
			var hx := entry_v.x + h_side * (ENTRY_HALF_CLEAR + h_len * 0.5 + 1.15)
			if hx - h_len * 0.5 < lot_x0 + 0.4 or hx + h_len * 0.5 > lot_x1 - 0.4:
				continue
			var h_depth := 0.50
			var h_height := lerpf(0.76, 0.94, float(lot_seed % 5) / 4.0)
			if spot_ok.call(hx, hz, l_dir, l_road, true, h_len * 0.5, h_depth * 0.5, h_depth * 0.5, h_len * 0.5 + 0.12):
				var h_style := (lot_seed + int(h_side + 1.0)) % 2
				_plant_hedge(hx, hz, l_dir, h_len, h_height, h_style, lot_seed)
				placed.append([Vector2(hx, hz), h_len * 0.5 + 0.35])

		# 2c. Occasional ribbed galvanized curbside trash can near lot boundary (clear of paths & outlets).
		if (lot_seed % 4) == 1:
			var tc_z := l_road + l_sign * 6.34
			# The west edge always carries the drain. Keep the lid within
			# reach of the sidewalk and clear of the spillway.
			var tc_x := lot_x1 - 1.15
			if spot_ok.call(tc_x, tc_z, l_dir, l_road, true, 0.26, 0.26, 0.25, 0.36):
				var tc_xf := _make_edge_xf(tc_x, tc_z, l_dir)
				if _hero_trash_cans < MAX_HERO_TRASH_CANS:
					_hero_trash_cans += 1
					var tc_label := "TactileTrashCan_%d" % _hero_trash_cans
					TactileProps.add_tactile_trash_can(block_root, mb, tc_xf, _opaque_material, tc_label)
				else:
					StreetProps.add_refuse_can(mb, tc_xf, 1, true)
				placed.append([Vector2(tc_x, tc_z), 0.72])

	# Fallback on Evergreen Terrace Block (3, 1) when `lots` is empty in standalone tests:
	# ensures a hero tactile mailbox and hero tactile galvanized trash can still spawn east of 742!
	if ix == 3 and iz == 1 and block_mailboxes_placed == 0 and lots_in_block.is_empty():
		var ev_road := z_s
		var ev_dir := Vector3(0.0, 0.0, 1.0)
		var fb_mx := 25.4
		var fb_mz := ev_road - 6.24
		if spot_ok.call(fb_mx, fb_mz, ev_dir, ev_road, true, 0.22, 0.26, 0.25, 0.42):
			_hero_mailboxes += 1
			var m_xf := _make_edge_xf(fb_mx, fb_mz, ev_dir)
			var m_label := "TactileMailbox_%d" % _hero_mailboxes
			TactileProps.add_tactile_mailbox(block_root, mb, m_xf, StreetProps.MAILBOX_COLORS[0], true, _opaque_material, m_label)
			placed.append([Vector2(fb_mx, fb_mz), 0.85])
		var fb_tx := 28.2
		var fb_tz := ev_road - 6.34
		if spot_ok.call(fb_tx, fb_tz, ev_dir, ev_road, true, 0.26, 0.26, 0.25, 0.36):
			_hero_trash_cans += 1
			var t_xf := _make_edge_xf(fb_tx, fb_tz, ev_dir)
			var t_label := "TactileTrashCan_%d" % _hero_trash_cans
			TactileProps.add_tactile_trash_can(block_root, mb, t_xf, _opaque_material, t_label)
			placed.append([Vector2(fb_tx, fb_tz), 0.72])

	# -------------------------------------------------------------------------
	# 3. CORNER BLUE POSTAL DROP-BOXES & MUNICIPAL FIRE HYDRANTS
	# -------------------------------------------------------------------------
	# Featured blue corner postal drop-boxes at major intersections (including Evergreen Terrace!).
	var want_dropbox := (ix == 3 and iz == 1) or (ix == 2 and iz == 2) or ((ix + iz) % 4 == 0 and not is_industrial_block)
	if want_dropbox:
		var db_edge: Dictionary = edges[0 if (ix + iz) % 2 == 0 else 1]
		if ix == 3 and iz == 1:
			db_edge = edges[0]   # South edge of Block (3,1): Evergreen Terrace north side
		var db_ew := bool(db_edge["ew"])
		var db_road := float(db_edge["road"])
		var db_sign := float(db_edge["sign"])
		var db_dir: Vector3 = db_edge["to_road"]
		var db_spots := [
			float(db_edge["lo"]) + 9.2,
			float(db_edge["hi"]) - 9.2,
			float(db_edge["lo"]) + 11.8,
			float(db_edge["hi"]) - 11.8,
			float(db_edge["lo"]) + 8.35,  # Evergreen Terrace: between the corner and the first drive
		]
		for db_along: float in db_spots:
			var dx := db_along if db_ew else (db_road + db_sign * 6.28)
			var dz := (db_road + db_sign * 6.28) if db_ew else db_along
			if spot_ok.call(dx, dz, db_dir, db_road, db_ew, 0.30, 0.28, 0.27, 0.44):
				var db_xf := _make_edge_xf(dx, dz, db_dir)
				if _hero_dropboxes < MAX_HERO_DROPBOXES:
					_hero_dropboxes += 1
					var db_label := "TactileDropBox_%d" % _hero_dropboxes
					TactileProps.add_tactile_dropbox(block_root, mb, db_xf, _opaque_material, db_label)
				else:
					StreetProps.add_postal_dropbox(mb, db_xf, true)
				placed.append([Vector2(dx, dz), 0.95])
				break

	# Fire hydrants: 1..2 per block near opposite corners, steamer nozzle facing road.
	var hydrant_edges := [0, 3] if ((ix + iz) % 2 == 0) else [1, 2]
	for he_idx: int in hydrant_edges:
		var he: Dictionary = edges[he_idx]
		var h_ew := bool(he["ew"])
		var h_road := float(he["road"])
		var h_sign := float(he["sign"])
		var h_dir: Vector3 = he["to_road"]
		var near_hi := ((block_seed + he_idx) % 2) == 1
		var h_along := (float(he["hi"]) - 9.6) if near_hi else (float(he["lo"]) + 9.6)
		var hx := h_along if h_ew else (h_road + h_sign * 6.22)
		var hz := (h_road + h_sign * 6.22) if h_ew else h_along
		if spot_ok.call(hx, hz, h_dir, h_road, h_ew, 0.22, 0.22, 0.20, 0.30):
			var yellow_top := (ix % 3 == 0)
			StreetProps.add_hydrant(mb, _make_edge_xf(hx, hz, h_dir), yellow_top)
			placed.append([Vector2(hx, hz), 0.80])

	# -------------------------------------------------------------------------
	# 4. UTILITY POLES & CATENARY OVERHEAD WIRES
	# -------------------------------------------------------------------------
	# Run a consistent E/W overhead utility line corridor per block (plus N/S collector line on outer/industrial avenues).
	var pole_edge_indices := [0] if (iz % 2 == 1) else [1]
	if ix == 1 or ix == 5:
		pole_edge_indices.append(2)
	for pe_idx: int in pole_edge_indices:
		var pe: Dictionary = edges[pe_idx]
		var p_ew := bool(pe["ew"])
		var p_road := float(pe["road"])
		var p_sign := float(pe["sign"])
		var p_dir: Vector3 = pe["to_road"]
		var p_start := float(pe["lo"]) + 10.5
		var p_end := float(pe["hi"]) - 10.5
		var span_total := p_end - p_start
		if span_total < 16.0:
			continue
		var segments := maxi(2, roundi(span_total / 24.5))
		var pole_records: Array = []   # Array of [Vector2(px, pz), PackedVector3Array ties]

		for p_i in segments + 1:
			var base_t := lerpf(p_start, p_end, float(p_i) / float(segments))
			# Keep the crossing, school clock and cycle stands in view.
			if p_ew and absf(p_road-16.98)<.01 and absf(base_t+128)<9:
				base_t = -115.8
			# The last pole on the church block can sit on the other
			# side of the walk. Keep its wire and collider together.
			if p_ew and absf(base_t - _church_sign.x) < 2.65 and absf(p_road + p_sign*6.38 - _church_sign.z) < 4.:
				base_t = _church_sign.x - 8.32
			var placed_pole := false
			for nudge: float in [0.0, 1.8, -1.8, 3.4, -3.4]:
				var t_val := clampf(base_t + nudge, p_start - 1.5, p_end + 1.5)
				var px := t_val if p_ew else (p_road + p_sign * 6.38)
				var pz := (p_road + p_sign * 6.38) if p_ew else t_val
				if spot_ok.call(px, pz, p_dir, p_road, p_ew, 0.25, 0.25, 0.18, 0.85):
					var has_xfmr := ((ix + iz + p_i) % 3 == 1) and p_i > 0 and p_i < segments
					var ties := StreetProps.add_utility_pole(mb, _make_edge_xf(px, pz, p_dir), has_xfmr)
					_add_trunk_or_pole_collider(collider_body, px, pz, _pole_shape)
					placed.append([Vector2(px, pz), 1.05])
					pole_records.append([Vector2(px, pz), ties])
					placed_pole = true
					break
			if not placed_pole:
				# Break continuous wire chain across large excluded regions (e.g. 742 frontage).
				pole_records.append(null)

		for r_i in pole_records.size() - 1:
			if pole_records[r_i] == null or pole_records[r_i + 1] == null:
				continue
			var rec_a: Array = pole_records[r_i]
			var rec_b: Array = pole_records[r_i + 1]
			var pa2: Vector2 = rec_a[0]
			var pb2: Vector2 = rec_b[0]
			if _is_wire_span_clear(pa2, pb2):
				var ties_a: PackedVector3Array = rec_a[1]
				var ties_b: PackedVector3Array = rec_b[1]
				StreetProps.add_wire_span(mb, ties_a, ties_b, 1.0)
				for k in 3:
					wires.append(PackedVector3Array([ties_a[k], ties_b[k]]))

	# -------------------------------------------------------------------------
	# 5. STREET LAMP POSTS (Emissive Night Lantern Globes)
	# -------------------------------------------------------------------------
	var lamp_style := 1 if (is_park_block or is_open_square or (ix == 3 and iz == 3)) else 0
	for ei in edges.size():
		var le: Dictionary = edges[ei]
		var l_ew := bool(le["ew"])
		var l_road := float(le["road"])
		var l_sign := float(le["sign"])
		var l_dir: Vector3 = le["to_road"]
		var l_start := float(le["lo"]) + 11.5
		var l_end := float(le["hi"]) - 11.5
		var l_len := l_end - l_start
		if l_len < 12.0:
			continue
		var lamp_count := maxi(2, roundi(l_len / 25.0) + 1)
		for li in lamp_count:
			var frac := 0.5 if lamp_count == 1 else (float(li) / float(lamp_count - 1))
			var base_t := lerpf(l_start, l_end, frac)
			for nudge: float in [0.0, 2.0, -2.0, 3.8, -3.8]:
				var t_val := base_t + nudge
				var lx := t_val if l_ew else (l_road + l_sign * 6.20)
				var lz := (l_road + l_sign * 6.20) if l_ew else t_val
				if spot_ok.call(lx, lz, l_dir, l_road, l_ew, 0.22, 0.22, 0.19, 0.78):
					var mount := _make_edge_xf(lx, lz, l_dir)
					StreetProps.add_lamp_post(mb, mount, lamp_style)
					lamp_mounts.append(mount)
					# Centre of the globe under the gooseneck, or on the
					# shorter upright post. Keep the actual nudge at build time.
					lamp_globes.append(mount * (Vector3(0, 4.06, .55) if lamp_style == 0 else Vector3(0, 3.32, 0)))
					lamp_sites.append(site)
					_add_trunk_or_pole_collider(collider_body, lx, lz, _lamp_shape)
					placed.append([Vector2(lx, lz), 1.05])
					break

	# -------------------------------------------------------------------------
	# 6. SIDEWALK & PARK BENCHES (+ Paired Slatted Litter Bins)
	# -------------------------------------------------------------------------
	if not is_industrial_block:
		var bench_edges := [0, 1, 2, 3] if (is_park_block or is_open_square) else [0, 1]
		for be_idx: int in bench_edges:
			var be: Dictionary = edges[be_idx]
			var b_ew := bool(be["ew"])
			var b_road := float(be["road"])
			var b_sign := float(be["sign"])
			var b_dir: Vector3 = be["to_road"]
			var b_lo := float(be["lo"]) + 14.0
			var b_hi := float(be["hi"]) - 14.0
			if b_hi - b_lo < 10.0:
				continue
			var targets: Array[float] = []
			if is_park_block or is_open_square:
				targets.append(lerpf(b_lo, b_hi, 0.24))
				targets.append(lerpf(b_lo, b_hi, 0.76))
			else:
				var pick_f := 0.42 if ((block_seed + be_idx) % 2 == 0) else 0.61
				targets.append(lerpf(b_lo, b_hi, pick_f))

			for bt: float in targets:
				for nudge: float in [0.0, 2.6, -2.6, 5.0, -5.0]:
					var t_val := bt + nudge
					if t_val < b_lo or t_val > b_hi:
						continue
					var bx := t_val if b_ew else (b_road + b_sign * 6.46)
					var bz := (b_road + b_sign * 6.46) if b_ew else t_val
					if spot_ok.call(bx, bz, b_dir, b_road, b_ew, 0.82, 0.32, 0.30, 0.90):
						var b_xf := _make_edge_xf(bx, bz, b_dir)
						StreetProps.add_bench(mb, b_xf, block_seed + be_idx)
						var seat_label := "Bench_%d_%d_%d_%d" % [ix, iz, be_idx, roundi(t_val)]
						TactileProps.attach_bench_seat(block_root, _app, b_xf, false, seat_label)
						placed.append([Vector2(bx, bz), 1.35])

						# Companion slatted park refuse bin beside ~45% of benches.
						if ((block_seed + be_idx + roundi(absf(bt))) % 9) < 4:
							var can_t := t_val + 1.42
							var cx := can_t if b_ew else (b_road + b_sign * 6.32)
							var cz := (b_road + b_sign * 6.32) if b_ew else can_t
							if spot_ok.call(cx, cz, b_dir, b_road, b_ew, 0.28, 0.28, 0.26, 0.35):
								StreetProps.add_refuse_can(mb, _make_edge_xf(cx, cz, b_dir), 0, true)
								placed.append([Vector2(cx, cz), 0.72])
						break

	# -------------------------------------------------------------------------
	# 7. VARIED DETAILED ROADSIDE TREES & SIDE-AVENUE HEDGES
	# -------------------------------------------------------------------------
	var district_species := (ix * 2 + iz) % 4
	for ei in edges.size():
		var te: Dictionary = edges[ei]
		var t_ew := bool(te["ew"])
		var t_road := float(te["road"])
		var t_sign := float(te["sign"])
		var t_dir: Vector3 = te["to_road"]
		var t_start := float(te["lo"]) + 10.5
		var t_end := float(te["hi"]) - 10.5
		var t_span := t_end - t_start
		if t_span < 10.0:
			continue

		var spacing := 18.5 if is_industrial_block else (12.8 if (is_park_block or is_open_square) else 14.5)
		var slots := maxi(2, roundi(t_span / spacing))
		for ti in slots + 1:
			var base_t := lerpf(t_start, t_end, float(ti) / float(slots))
			var t_hash := _hash_int(block_seed + ei * 41, ti + 7, 211)
			var jitter := float((t_hash % 21) - 10) * 0.14
			var setback_t := lerpf(6.82, 7.18, float((t_hash / 23) % 10) / 9.0)

			# Choose species with district cohesion + charming street variety.
			var species := (district_species + (1 if (t_hash % 3 == 0) else 0)) % 5
			if not is_industrial_block and (t_hash % 7 == 0):
				species = 4   # Compact ornamental street plum / maple
			elif (t_hash % 6 == 2):
				species = 2   # Tall columnar poplar / cypress accent

			var scale_f := lerpf(0.90, 1.08, float((t_hash / 71) % 12) / 11.0)
			var crown_r := (1.35 if species == 2 else (1.75 if species == 4 else 2.25)) * scale_f

			var nudges := [jitter, jitter + 2.2, jitter - 2.2]
			# A tree that would hide a shop's sign may step farther aside. Any other gap was left on purpose.
			var foot := Vector2(base_t, t_road + t_sign * setback_t) if t_ew else Vector2(t_road + t_sign * setback_t, base_t)
			if _sign_rects.any(func(r: Rect2) -> bool: return r.grow(crown_r + 2.2).has_point(foot)):
				nudges.append_array([jitter + 4.4, jitter - 4.4])
			for nudge: float in nudges:
				var along_v := clampf(base_t + nudge, t_start - 1.0, t_end + 1.0)
				var tx := along_v if t_ew else (t_road + t_sign * setback_t)
				var tz := (t_road + t_sign * setback_t) if t_ew else along_v
				if spot_ok.call(tx, tz, t_dir, t_road, t_ew, 0.36, 0.36, 0.32, crown_r, 9.2):
					var trunk_r := _plant_tree(tx, tz, species, scale_f, t_hash)
					if species != 2:
						_app.landscape.understory.plant(Vector3(tx, _road_floor, tz),
								(2.98 if species == 4 else 3.67) * scale_f)
					var t_shape := _tree_wide_shape if trunk_r >= 0.215 else _tree_slim_shape
					_add_trunk_or_pole_collider(collider_body, tx, tz, t_shape)
					placed.append([Vector2(tx, tz), maxf(crown_r * 0.82, 1.65)])
					break

		# Add sculpted side-avenue hedges along N/S corridors (and park perimeters) where open gaps remain.
		if (not t_ew or is_park_block or is_open_square) and not is_industrial_block:
			var h_slots := maxi(2, roundi(t_span / 20.0))
			for hi in h_slots:
				var h_t := lerpf(t_start + 3.5, t_end - 3.5, (float(hi) + 0.5) / float(h_slots))
				var h_hash := _hash_int(block_seed + ei * 67, hi + 19, 313)
				var h_len := lerpf(2.3, 3.5, float(h_hash % 8) / 7.0)
				var h_depth := 0.50
				var h_height := lerpf(0.76, 0.92, float((h_hash / 13) % 6) / 5.0)
				var hx := h_t if t_ew else (t_road + t_sign * 7.14)
				var hz := (t_road + t_sign * 7.14) if t_ew else h_t
				if spot_ok.call(hx, hz, t_dir, t_road, t_ew, h_len * 0.5, h_depth * 0.5, h_depth * 0.5, h_len * 0.5 + 0.12):
					_plant_hedge(hx, hz, t_dir, h_len, h_height, h_hash % 2, h_hash)
					placed.append([Vector2(hx, hz), h_len * 0.5 + 0.45])

	# Trunks obey every rule but the one for 742. Crowns may hang over a walk or a drain.
	for tree: Array in TERRACE_TREES.get(Vector2i(ix, iz), []):
		var tx: float = tree[0]
		var tz: float = tree[1]
		var road := _nearest_road(tz, _zs)
		var t_dir := Vector3(0.0, 0.0, signf(road - tz))
		if not _is_spot_clear(tx, tz, t_dir, road, true, 0.36, 0.36, 0.32, 0.36, placed, 9.2, true):
			push_warning("No room for the street tree at %.1f, %.1f" % [tx, tz])
			continue
		var trunk_r := _plant_tree(tx, tz, tree[2], tree[3], tree[4])
		_add_trunk_or_pole_collider(collider_body, tx, tz, _tree_wide_shape if trunk_r >= 0.215 else _tree_slim_shape)

	# Commit the entire block's procedural geometry into ONE merged ArrayMesh!
	if not mb.is_empty():
		var batch_mi := MeshInstance3D.new()
		batch_mi.name = "StreetscapeBatch"
		batch_mi.mesh = mb.commit(_app.landscape.outdoors, _lantern_material, _glass_material)
		batch_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch_mi.extra_cull_margin = 0.5
		block_root.add_child(batch_mi)
		for i in batch_mi.mesh.get_surface_count():
			if batch_mi.mesh.surface_get_material(i) == _lantern_material:
				hang(batch_mi.mesh, i, site)

	if collider_body.get_child_count() > 0:
		block_root.add_child(collider_body)
	else:
		collider_body.free()

	if block_root.get_child_count() == 0:
		remove_child(block_root)
		block_root.free()
