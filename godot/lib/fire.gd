# Shared cel-shaded fire, cartoon smoke/steam puffs, vessel boiling, and flammable prop scorching.
# Uses low-poly unshaded meshes with the house's inverted-hull ink outlines so there is zero alpha-sorting
# overdraw on Quest 3 and every puff reads like classic Simpsons cel animation.
class_name Fire
extends RefCounted

const GROUP := "fire_sources"   # nodes providing `flame_points() -> Array[Vector3]`; each calls Fire.changed() when it lights or goes out
const SCORCHED_META := "fire_oven_paints"
const FLAMMABLE_KINDS := ["paper", "wood", "picture_frame", "cloth"]
const MARK_REACH := 0.035       # metres: a flame held this near a solid thing leaves a scorch mark on it
const MARKS := 40               # the most scorch marks in the house: after that the oldest is used again
const MARK_SIZE := 0.032        # metres across, once the flame has been held there a moment
const MARK_APART := 0.012       # centre spacing along a lighter stroke
const MARK_GROWS := 0.72        # seconds per unit of wick exposure
const Patch := preload("res://lib/scorch_patch.gd")
const DIRECTIONS := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]

static var _puff_mesh: Mesh
static var _hull_mesh: Mesh      # and what its ink line goes round
static var _pc_puff: GDScript    # the PC's own puff, kept here so that it is read once, at load
static var _flame_mesh: PrismMesh
static var hood_suction_at := Vector3.INF   # set by range_hood.gd while its exhaust fan runs
static var watchers: Array[Callable] = []   # told by changed()
static var marks := []          # the scorch marks (MeshInstance3D), oldest first. One may have gone with what it was on
static var _marks_made := 0
static var _singed_cloth := []
static var mark_looks := 0     # how often the physics has been asked what a flame is near: no flame lit, it stands still
static var _last_owner := RID()
static var _mark_probe: PhysicsShapeQueryParameters3D
static var _steam_sound_ms := 0
static var _steam_tick := -1000

# What burns, asked of every source at most once a frame (_gather). Water asks Fire.douse many times a
# tick (each stream, each falling segment, each wet cell of a spreading floor sheet), and candles and a
# lighter-fluid trail ask any_flame_near: asking every source each time, and each making a new list of
# its flame points, cost more than the water itself. A source that lights or goes out calls changed(),
# so the next question asks again at once; and a new frame always asks again, as things move.
const SOAK_REACH := Vector3(0.30, 0.34, 0.30)   # metres round a soaked, unlit bed of coals that water dries (barbecue, fireplace douse_at)
static var _seen_physics := -1
static var _seen_process := -1
static var _sources: Array[Node] = []   # the sources lit, or soaked and unlit, in the group's order
static var _source_points: Array = []   # each one's flame points (empty: soaked, unlit)
static var _has_sweeps := false   # a moving source can cross a point outside its current box
static var _flame_box := AABB()         # round every flame point
static var _reach_box := AABB()         # round all that douse could reach: flames, coal beds, soaked coals
static var _any_flame := false
static var _any_reach := false
static var _reach_all := false          # a soaked source with no coal bed: douse must ask it wherever the water is
static var _beds: Array[AABB] = []      # the beds (BED) of the lit fires: lighter fluid catches anywhere in them

# A fire's bed, round its coals_world(): the logs on the fireplace's andirons, the barbecue's coals. Fluid
# squirted into it soaks the fire; fluid touching it while it burns catches (burning_at), not just fluid
# near one of its few flame points.
const BED := AABB(Vector3(-0.22, -0.10, -0.22), Vector3(0.44, 0.36, 0.44))

# Puffs are used again rather than made and freed: a sizzling fire made dozens a second, each a new node,
# a new material and an outline. They live under one node at the world's origin (_puff_root).
static var _puffs: Array = []           # puffs that are done, ready to be used again
static var _puff_root: Node3D
static var _puff_paint := {}            # one material per colour (puff_paint), shared by every puff of it
static var _house: Node                 # for its ink material
static var _bursts: Array = []          # [place, msec, strength] of the steam bursts just made (spawn_steam_burst)

static var _heat_probe: PhysicsShapeQueryParameters3D
static var _heat_box: BoxShape3D


static func _ensure_meshes() -> void:
	if _puff_mesh == null and Settings.pc_detail:
		_pc_puff = load("res://lib/pc_shapes/smoke.gd")
		_puff_mesh = _pc_puff.ball()
		_hull_mesh = _pc_puff.cloud()
	elif _puff_mesh == null:
		_puff_mesh = SphereMesh.new()
		_puff_mesh.radial_segments = 8
		_puff_mesh.rings = 5
		_puff_mesh.radius = 0.5
		_puff_mesh.height = 1.0
		_hull_mesh = _puff_mesh
	if _flame_mesh == null:
		_flame_mesh = PrismMesh.new()
		_flame_mesh.size = Vector3(1.0, 1.0, 1.0)


# Spawns a cel-shaded cartoon smoke or steam puff that rises, wobbles, swells, and shrinks cleanly to zero.
# On the PC it is a lumpy cloud that thins out instead (lib/pc_shapes/smoke.gd).
# `parent` only says which world it is in: every puff hangs under one node at the origin, and moves in the world.
static func spawn_puff(parent: Node, at: Vector3, colour: Color, radius := 0.032, rise := 0.36, life := 1.0, outlined := true) -> MeshInstance3D:
	if parent == null or not parent.is_inside_tree():
		return null
	_ensure_meshes()
	var tree := parent.get_tree()
	if _puff_root == null or not is_instance_valid(_puff_root) or not _puff_root.is_inside_tree():
		_puff_root = Node3D.new()   # under the root, not the House: the House takes each Node3D child of its own for a room
		_puff_root.name = "Fire puffs"
		tree.root.add_child(_puff_root)
		_puffs.clear()
	var puff: _Puff = null
	while puff == null and not _puffs.is_empty():
		puff = _puffs.pop_back()
		if not is_instance_valid(puff):
			puff = null
	if puff == null:
		puff = _pc_puff.new() if _pc_puff else _Puff.new()
		puff.mesh = _puff_mesh
		_puff_root.add_child(puff)
	if outlined and (_house == null or not is_instance_valid(_house)):
		_house = tree.root.find_child("House", true, false)
	if _pc_puff:   # its outlines are off at first, and then it needs no hull
		outlined = outlined and _house != null and _house.has_method("outline") and _house.ink_material.get_shader_parameter("ink") != 0.0
		colour = _pc_puff.body(colour, outlined)
	var mat: Material = _puff_paint.get(colour)
	if mat == null:
		mat = puff_paint(colour)
		_puff_paint[colour] = mat
	puff.material_override = mat
	puff.max_radius = radius
	puff.rise_speed = rise
	puff.life = maxf(life, 0.15)
	puff.age = 0.0
	puff.phase = randf() * TAU
	puff.drift = Vector3(randf_range(-0.08, 0.08), 0.0, randf_range(-0.08, 0.08))
	puff.position = at   # the root is at the origin
	puff.scale = Vector3.ONE * (radius * 0.45)
	if outlined and puff.hull == null:
		if _house and _house.has_method("outline"):
			puff.hull = MeshInstance3D.new()
			puff.hull.mesh = _hull_mesh
			puff.hull.material_override = _house.ink_material
			puff.hull.cast_shadow = puff.cast_shadow
			puff.add_child(puff.hull)
	if puff.hull != null:
		puff.hull.visible = outlined
	puff.visible = true
	puff.set_process(true)
	return puff


# One shared paint for each colour. The warm-up asks for one too (House._warm_extras): on the PC that also makes the mesh.
static func puff_paint(colour := Color.WHITE) -> Material:
	if Settings.pc_detail:
		_ensure_meshes()
		return _pc_puff.paint(colour)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = colour
	return mat


# Checks if any active fire source (lit lighter, stove burner, candle, fireplace, BBQ) has a flame within `within` m of `at`.
static func any_flame_near(tree: SceneTree, at: Vector3, within := 0.11, ignore: Node = null, sources := GROUP) -> bool:
	if sources != GROUP:   # another group (the fireplace asks only its lighters): ask them now
		for src in tree.get_nodes_in_group(sources):
			if src == ignore or not src.has_method("flame_points"):
				continue
			if src.has_method("flame_near"):
				if src.flame_near(at, within):
					return true
				continue
			for pt: Vector3 in src.flame_points():
				if pt.distance_to(at) <= within:
					return true
		return false
	_gather(tree)
	if not _any_flame or (not _has_sweeps and not _flame_box.grow(within).has_point(at)):
		return false
	for k in _sources.size():
		if _sources[k] == ignore:
			continue
		var src: Node = _sources[k]
		if src.has_method("flame_near"):
			if src.flame_near(at, within):
				return true
			continue
		for pt: Vector3 in _source_points[k]:
			if pt.distance_to(at) <= within:
				return true
	return false


# Whether fire is at `at`, for lighter fluid: a flame within `within` of it, or a lit fire's bed (BED).
static func burning_at(tree: SceneTree, at: Vector3, within := 0.11, ignore: Node = null) -> bool:
	if any_flame_near(tree, at, within, ignore):   # gathers this frame's sources and beds
		return true
	for bed: AABB in _beds:
		if bed.grow(within).has_point(at):
			return true
	return false


# Whether `at` is in the bed of the fire whose coals are at `coals`.
static func in_bed(coals: Vector3, at: Vector3) -> bool:
	return BED.has_point(at - coals)


# Where a segment from `from` to `to` first meets the faces drawn of `meshes`: {position, normal, on}, in
# the world, the normal toward `from`, `on` the mesh it meets; empty if it misses them all. For lighter
# fluid, which lands on what you see of a fire's bed where its shape for the physics is coarser, or missing
# (a behaviour's fluid_hit).
static func seen_hit(meshes: Array[MeshInstance3D], from: Vector3, to: Vector3) -> Dictionary:
	var best := {}
	var best_d := INF
	var span := AABB(from, Vector3.ZERO).expand(to)
	for mi in meshes:
		if not span.intersects(mi.global_transform * mi.mesh.get_aabb()):
			continue
		var to_mesh := mi.global_transform.affine_inverse()
		var hit := Patch.meet(mi.mesh.generate_triangle_mesh(), to_mesh * from, to_mesh * to)   # the mesh keeps it: made once
		if hit.is_empty():
			continue
		var at: Vector3 = mi.global_transform * (hit.position as Vector3)
		if from.distance_squared_to(at) < best_d:
			best_d = from.distance_squared_to(at)
			var out := (to_mesh.basis.transposed() * (hit.normal as Vector3)).normalized()
			best = {"position": at, "normal": out if out.dot(from - at) >= 0.0 else -out, "on": mi}
	return best


# Burning fluid whose flames fill `flames` (the spots of a lighter-fluid trail that burn): a fire whose
# bed (BED) one of them licks into catches too, if any fluid at all is on its logs or coals. Not dry ones:
# a few seconds of burning fluid beside them only blackens them, as a lighter's flame does (real charcoal
# needs minutes of flame). The trail asks as a spot catches, and again a dozen times a second while it
# burns, so fluid that reaches the logs after the flame beside them caught lights them too.
static func light_soaked_beds(tree: SceneTree, flames: Array[AABB]) -> void:
	if flames.is_empty():
		return
	_gather(tree)   # the soaked, unlit fires are among the sources, with no flame points
	if not _any_reach:
		return   # no fire lit or soaked anywhere
	var all := flames[0]
	for flame in flames:
		all = all.merge(flame)
	if not _reach_box.intersects(all):
		return   # none near: most questions, as a trail burns away from any fire
	var sources := _sources   # kept: a fire lit here makes the next _gather new lists
	var points := _source_points
	for k in sources.size():
		var src = sources[k]
		if not ((points[k] as Array).is_empty() and is_instance_valid(src) and src.has_method("coals_world") and src.has_method("ignite")):
			continue
		var bed := AABB(src.coals_world() + BED.position, BED.size)
		if not bed.intersects(all):
			continue
		for flame in flames:
			if bed.intersects(flame):
				src.ignite()
				break


# Something lit, went out, or was soaked: the next question asks every source again (see _gather).
# The rooms' air hears of it too, so a fire warms its room without anything having to watch it.
static func changed() -> void:
	_seen_physics = -1
	for heard: Callable in watchers:
		if heard.is_valid():
			heard.call()


# Asks to be told by changed(). Whoever asked before and is gone now is dropped from the list.
static func watch(heard: Callable) -> void:
	for i in range(watchers.size() - 1, -1, -1):
		if not watchers[i].is_valid():
			watchers.remove_at(i)
	watchers.append(heard)


# Asks every source in GROUP for its flames, unless that was done this frame and nothing has changed since.
static func _gather(tree: SceneTree) -> void:
	var physics := Engine.get_physics_frames()
	var process := Engine.get_process_frames()
	if physics == _seen_physics and process == _seen_process:
		return
	_seen_physics = physics
	_seen_process = process
	# New lists, not cleared ones: a douse_path or douse_segment still walking the old ones keeps them.
	_sources = []
	_source_points = []
	_has_sweeps = false
	_any_flame = false
	_any_reach = false
	_reach_all = false
	_beds = []
	for src in tree.get_nodes_in_group(GROUP):
		if not is_instance_valid(src) or not src.has_method("flame_points"):
			continue
		var pts: Array = src.flame_points()
		if pts.is_empty():
			if src.has_method("douse_at") and "fluid_litres" in src and float(src.fluid_litres) > 0.0:
				_sources.append(src)
				_source_points.append(pts)
				if src.has_method("coals_world"):
					_reach(src.coals_world(), SOAK_REACH)
				else:
					_reach_all = true
			continue
		_sources.append(src)
		_source_points.append(pts)
		_has_sweeps = _has_sweeps or src.has_method("flame_near")
		for pt: Vector3 in pts:
			_flame_box = _flame_box.expand(pt) if _any_flame else AABB(pt, Vector3.ZERO)
			_any_flame = true
			_reach(pt, Vector3.ONE * 0.08)
		if src.has_method("coals_world"):
			var coals: Vector3 = src.coals_world()
			_reach(coals, Vector3(0.26, 0.30, 0.26))
			_beds.append(AABB(coals + BED.position, BED.size))
	_flame_box = _flame_box.grow(0.001)   # so a point on its edge is inside


static func _reach(at: Vector3, half: Vector3) -> void:
	var box := AABB(at - half - Vector3.ONE * 0.001, half * 2.0 + Vector3.ONE * 0.002)
	_reach_box = _reach_box.merge(box) if _any_reach else box
	_any_reach = true


# A source's flame points as they are now: none if it has gone out since the frame began.
static func _points_now(tree: SceneTree, src: Node) -> Array:
	_gather(tree)
	var k := _sources.find(src)
	return _source_points[k] if k >= 0 else []


# Emits a sizzle hiss and rising white cel-shaded steam cloud where water meets a live flame.
static func spawn_steam_burst(parent: Node, at: Vector3, strength := 0.6) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var s := clampf(strength, 0.15, 1.0)
	var now := Time.get_ticks_msec()
	# A packed snowball thaws a few millilitres at a time. Let the first
	# recorded hiss play out even when several drops land together.
	if Settings.pc_detail:
		var tick := Engine.get_physics_frames()
		if tick - _steam_tick >= ceili(.75 * Engine.physics_ticks_per_second):
			_steam_tick = tick
			Sounds.play("hand_sizzle", at, lerpf(-24., -7., s), randf_range(.97, 1.04))
	elif now - _steam_sound_ms >= 130:
		_steam_sound_ms = now
		Sounds.play("hand_sizzle", at, lerpf(-10.0, -1.5, s), randf_range(0.86, 1.08))
	# Water on coals douses them every tick, and each burst used to add its puffs on top of the last
	# tick's: hundreds alive, two draws each. A burst within 3 cm of one at least as strong, made under
	# 80 ms ago, adds none: the cloud there has barely risen (its puffs rise about 4 cm in that time and
	# are 6 to 17 cm across), so it looks the same. Bursts elsewhere still puff: along a burning trail, and
	# the big one as coals go out, 4 cm above the sizzle just before it (a thrown pot makes both at full strength).
	var k := _bursts.size() - 1
	while k >= 0:
		if now - int(_bursts[k][1]) >= 80:
			_bursts.remove_at(k)
		elif (_bursts[k][0] as Vector3).distance_to(at) < 0.03 and float(_bursts[k][2]) >= s:
			return
		k -= 1
	_bursts.append([at, now, s])
	var count := 1 if s < 0.45 else (2 if s < 0.8 else 3)
	for i in count:
		var jitter := Vector3(randf_range(-0.04, 0.04), float(i) * 0.03, randf_range(-0.04, 0.04)) * (0.5 + s)
		spawn_puff(parent, at + jitter, Color(0.95, 0.97, 1.0), lerpf(0.022, 0.085, s), lerpf(0.32, 0.72, s), lerpf(0.65, 1.15, s), s >= 0.45)


# Systemic water-douses-fire engine interaction: any water emitter, stream, splash, vessel or spreading
# sheet calls `Fire.douse*` with its world position and water volume, extinguishing or quenching any
# `Fire.GROUP` flame within reach without emitter-specific hardcoding.
static func douse(tree: SceneTree, at: Vector3, radius := 0.16, litres := 0.02, directly_hit: Node = null) -> int:
	if tree == null or litres <= 0.0002:
		return 0
	# Rain checks each flame for shelter. A drop on this one mustn't also put
	# out a different source just inside the umbrella or across a window.
	if directly_hit:
		return _quench(directly_hit, at, radius, litres, at)
	_gather(tree)
	if not _reach_all and not (_any_reach and _reach_box.grow(radius).has_point(at)):
		return 0   # nothing lit or soaked anywhere near: most calls, as a sheet of water spreads
	var put_out := 0
	var sources := _sources
	var points := _source_points
	for i in sources.size():
		var src = sources[i]
		if not is_instance_valid(src):
			continue
		var pts: Array = points[i]
		if pts.is_empty():
			if float(src.fluid_litres) > 0.0:   # soaked, unlit: still soaked now?
				src.douse_at(at, radius, litres)
			continue
		var near := false
		var hit_pt := at
		for pt: Vector3 in pts:
			if pt.distance_to(at) <= radius + 0.08:
				near = true
				hit_pt = pt
				break
		if not near and src.has_method("coals_world"):
			var c: Vector3 = src.coals_world()
			if Vector2(c.x - at.x, c.z - at.z).length() <= radius + 0.26 and absf(c.y - at.y) <= radius + 0.30:
				near = true
				hit_pt = c
		if not near:
			continue
		put_out += _quench(src, at, radius, litres, hit_pt)
	return put_out


static func _quench(src: Node, at: Vector3, radius: float, litres: float, hit_pt: Vector3) -> int:
	if src.has_method("douse_at"):
		return int(bool(src.douse_at(at, radius, litres)))
	if src.has_method("extinguish"):
		src.extinguish()
		spawn_steam_burst(src, hit_pt, 0.5)
	elif src.has_method("set_lit"):
		src.set_lit(false)
		spawn_steam_burst(src, hit_pt, 0.35)
	else:
		return 0
	return 1


static func douse_segment(tree: SceneTree, from: Vector3, to: Vector3, radius := 0.12, litres := 0.02) -> int:
	if tree == null or litres <= 0.0002:
		return 0
	_gather(tree)
	if not _any_flame or not AABB(from, Vector3.ZERO).expand(to).grow(radius + 0.06).intersects(_flame_box):
		return 0
	var put_out := 0
	var sources := _sources   # kept: a douse below that puts one out makes the next _gather new lists
	for src in sources:
		if not is_instance_valid(src):
			continue
		var pts := _points_now(tree, src)   # one doused a moment ago in this loop has none
		if pts.is_empty():
			continue
		for pt: Vector3 in pts:
			var q := Geometry3D.get_closest_point_to_segment(pt, from, to)
			if q.distance_to(pt) <= radius + 0.06:
				put_out += douse(tree, q, radius, litres)
				break
	return put_out


static func douse_path(tree: SceneTree, points: PackedVector3Array, radius := 0.12, litres := 0.02) -> int:
	if tree == null or points.size() < 2 or litres <= 0.0002:
		return 0
	_gather(tree)
	if not _any_flame:
		return 0
	var n := points.size()
	var path_box := AABB(points[0], Vector3.ZERO)
	for i in range(1, n):
		path_box = path_box.expand(points[i])
	if not path_box.grow(radius + 0.06).intersects(_flame_box):
		return 0   # no flame anywhere near the stream: every tick a tap or a hose runs
	var active: Array[Node] = []
	for k in _sources.size():
		if not (_source_points[k] as Array).is_empty() and is_instance_valid(_sources[k]):
			active.append(_sources[k])
	var put_out := 0
	for src in active:
		var pts := _points_now(tree, src)   # one doused a moment ago in this loop has none
		var hit := false
		var i := 0
		while i < n - 1 and not hit:
			var a := points[i]
			var b := points[mini(i + 2, n - 1)]
			for pt: Vector3 in pts:
				var q := Geometry3D.get_closest_point_to_segment(pt, a, b)
				if q.distance_to(pt) <= radius + 0.06:
					put_out += douse(tree, q, radius, litres)
					hit = true
					break
			i += 2
	return put_out


# A hot appliance samples just its cooking space a few times a second.
# A pan with a handle can have several shapes on the same physics body.
static func over_heat(world: World3D, centre: Vector3, half: Vector3) -> Array[Carried]:
	if _heat_probe == null:
		_heat_probe = PhysicsShapeQueryParameters3D.new()
		_heat_probe.collision_mask = Layers.ITEMS
		_heat_box = BoxShape3D.new()
		_heat_probe.shape = _heat_box
	_heat_box.size = half * 2.0
	_heat_probe.transform = Transform3D(Basis.IDENTITY, centre)
	var nearby: Array[Carried] = []
	for hit in world.direct_space_state.intersect_shape(_heat_probe, 16):
		var thing := Holdable.of(hit.collider) as Carried
		if thing and not thing.broken and not nearby.has(thing):
			nearby.append(thing)
	return nearby


# An oven toasts the whole item. Keep its paint separate from other things
# made from the same material. Tidy and a completed wash put the originals back.
static func scorch_carried(carried: Carried, delta_amount: float) -> float:
	if not carried or not carried.looks:
		return 0.0
	var cur := float(carried.get_meta("scorch_level", 0.0))
	var next := clampf(cur + delta_amount, 0.0, 1.0)
	if next == cur:
		return next
	carried.set_meta("scorch_level", next)
	if not carried.has_meta(SCORCHED_META):
		var copies := []
		for mi: MeshInstance3D in [carried.looks] + carried.looks.find_children("*", "MeshInstance3D", true, false):
			if String(mi.name).begins_with("Ink") or not mi.mesh or mi is Patch:
				continue
			if mi.material_override:
				if mi.material_override is BaseMaterial3D:
					var paint := mi.material_override.duplicate() as BaseMaterial3D
					copies.append([mi, -1, mi.material_override, paint, mi.material_override])
					mi.material_override = paint
					Stuff.again_whole(mi)
				continue
			for i in mi.mesh.get_surface_count():
				var active := mi.get_active_material(i) as BaseMaterial3D
				if active:
					var paint := active.duplicate() as BaseMaterial3D
					copies.append([mi, i, mi.get_surface_override_material(i), paint, active])
					mi.set_surface_override_material(i, paint)
					Stuff.again(mi, i)
		carried.set_meta(SCORCHED_META, copies)
	var tint := Color.WHITE.lerp(Color(0.24, 0.17, 0.13), next)
	for entry in carried.get_meta(SCORCHED_META):
		var mi := entry[0] as MeshInstance3D
		if not is_instance_valid(mi):
			continue
		if next == 0.0:
			if entry[1] < 0:
				mi.material_override = entry[2]
				Stuff.again_whole(mi, false)
			else:
				mi.set_surface_override_material(entry[1], entry[2])
				Stuff.show(mi, entry[1])
		else:
			var paint := entry[3] as BaseMaterial3D
			var original := entry[4] as BaseMaterial3D
			paint.albedo_color = original.albedo_color * tint
			paint.set_meta("lit", (original.get_meta("lit", original.albedo_color) as Color) * tint)
			Stuff.follow(paint, paint.get_meta("lit"))
	if next == 0.0:
		carried.remove_meta(SCORCHED_META)
	return next


# A wick heats only the nearest solid within reach. A hull can enclose empty
# space, so finish the query against the visible triangle mesh.
static func scorch_mark(world: World3D, flame: Vector3, own: CollisionObject3D = null, dt := 1.0 / 72.0) -> Patch:
	if _mark_probe == null:
		_mark_probe = PhysicsShapeQueryParameters3D.new()
		_mark_probe.shape = SphereShape3D.new()
		_mark_probe.shape.radius = MARK_REACH
		_mark_probe.collision_mask = Layers.HAND_WORLD | Layers.ITEMS | Layers.MOVING | Layers.HINGED | Layers.CLOTH_SOUND
	_mark_probe.transform = Transform3D(Basis.IDENTITY, flame)
	var exclude := own.get_rid() if own else RID()
	if exclude != _last_owner:
		_last_owner = exclude
		_mark_probe.exclude = [exclude] if own else []
	mark_looks += 1
	var touch := world.direct_space_state.get_rest_info(_mark_probe)
	if touch.is_empty():
		return null
	var target := instance_from_id(touch.collider_id)
	if target is SoftBody3D:
		_singe(target, touch.point, MARK_SIZE * 0.5, dt / MARK_GROWS)
		return null
	var solid := target as CollisionObject3D
	var thing := _receiver(solid)
	if not thing:
		return null
	var way := (touch.point as Vector3) - flame
	var face := _drawn(thing, flame, flame + way.normalized() * MARK_REACH)
	if face.is_empty():
		face = _drawn(thing, flame, flame - (touch.normal as Vector3) * MARK_REACH)
	if face.is_empty():
		# Inside the collision hull of a curved prop, the physics normal
		# sometimes points away from the nearest visible face.
		for axis: Vector3 in DIRECTIONS:
			var found := _drawn(thing, flame, flame + axis * MARK_REACH)
			if not found.is_empty() and (face.is_empty() or found.distance < face.distance):
				face = found
	return _expose(solid, face, MARK_SIZE * 0.5, dt, 1.0 / MARK_GROWS)


# Use the body the flame actually struck. A second sphere query here could
# select a different object or the other side of a thin door.
static func scorch_hit(hit: Dictionary, from: Vector3, to: Vector3, radius: float, dt: float, strength: float) -> Patch:
	if hit.is_empty():
		return null
	if hit.collider is SoftBody3D:
		_singe(hit.collider, hit.position, radius, dt * strength)
		return null
	var solid := hit.collider as CollisionObject3D
	var thing := _receiver(solid)
	if not thing:
		return null
	return _expose(solid, _drawn(thing, from, to), radius, dt, strength)


static func _singe(sheet: SoftBody3D, at: Vector3, radius: float, dose: float) -> void:
	var cloth := Holdable.of(sheet) as Cloth
	if cloth and not _on_water(sheet.get_tree(), at):
		cloth.scorch(at, radius, dose)
		if not _singed_cloth.has(cloth):
			_singed_cloth.append(cloth)


# Look up from a burner, coals or logs. A pan shields anything resting on
# top. Return how far the hottest flammable surface has charred, for smoke.
static func scorch_above(world: World3D, base: Vector3, width: float, height: float, dt: float, own: Carried = null) -> float:
	var half := Vector3(width, height * 0.5, width)
	var hottest := 0.0
	mark_looks += 1
	for item in over_heat(world, base + Vector3.UP * half.y, half):
		if item == own:
			continue
		var bounds := item.body.global_transform * item.box
		var offset := bounds.get_center() - base
		offset.y = 0.0
		# Aim at the middle of the ring if it already lies under the pan.
		var under := base
		if base.x < bounds.position.x or base.x > bounds.end.x or base.z < bounds.position.z or base.z > bounds.end.z:
			under += offset.limit_length(width)
		var ray := PhysicsRayQueryParameters3D.create(under - Vector3.UP * 0.06, under + Vector3.UP * height, Layers.ITEMS)
		if own:
			ray.exclude = [own.body.get_rid()]
		var hit := world.direct_space_state.intersect_ray(ray)
		if hit.is_empty() or hit.collider != item.body:
			continue
		var mark := scorch_hit(hit, ray.from, ray.to, width * 0.72, dt, 0.82)
		if mark and Matter.KINDS.find_key(item.kind) in FLAMMABLE_KINDS:
			hottest = maxf(hottest, mark.heat)
	return hottest


static func _receiver(body: CollisionObject3D) -> Node3D:
	if body == null:
		return null
	var h := Holdable.of(body)
	if h is Cloth or (h is Carried and h.broken):
		return null
	if h:
		return h.seen()
	return body.get_meta("prop") if body.has_meta("prop") else null


# Only descend through the struck prop. Skip ink and previously deposited
# soot, even when several marks on one mesh have been renamed by Godot.
static func _drawn(thing: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	var face := {}
	_trace(thing, from, to, AABB(from, Vector3.ZERO).expand(to).grow(0.0001), face)
	return face


static func _trace(node: Node3D, from: Vector3, to: Vector3, span: AABB, face: Dictionary) -> void:
	if not node.visible or node is Patch or node is SoftBody3D or node is Vessel:
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.name == &"Lines" or String(mi.name).begins_with("Ink"):
			return
		if mi.mesh and mi.is_visible_in_tree() and span.intersects(mi.global_transform * mi.mesh.get_aabb()):
			var faces := mi.mesh.generate_triangle_mesh()
			if faces:
				var xf := mi.global_transform.affine_inverse()
				var hit := Patch.meet(faces, xf * from, xf * to)
				if not hit.is_empty():
					var pos: Vector3 = mi.global_transform * (hit.position as Vector3)
					var distance := from.distance_squared_to(pos)
					if distance < face.get("distance", INF):
						var n := (xf.basis.transposed() * (hit.normal as Vector3)).normalized()
						face.on = mi
						face.at = pos
						face.out = n if n.dot(from - pos) >= 0.0 else -n
						face.distance = distance
	for i in node.get_child_count():
		var child := node.get_child(i)
		if child is Node3D and not child.has_meta("carried") and not child is CollisionObject3D:
			_trace(child, from, to, span, face)


static func _expose(solid: CollisionObject3D, face: Dictionary, radius: float, dt: float, strength: float) -> Patch:
	if face.is_empty() or dt <= 0.0 or radius <= 0.0:
		return null
	var on: MeshInstance3D = face.on
	var at: Vector3 = face.at
	var normal: Vector3 = face.out
	if _on_water(on.get_tree(), at):
		return null
	var nearest: Patch
	var distance := INF
	for old in marks:
		if not is_instance_valid(old) or old.get_parent() != on:
			continue
		var delta: Vector3 = at - old.global_position
		var d := delta.length()
		var apart := maxf(MARK_APART, minf(radius, old.limit) * 0.54)
		if d >= minf(apart, distance) or absf(delta.dot(normal)) > 0.001 + apart * 0.2:
			continue
		if old.global_basis.z.normalized().dot(normal) > 0.8:
			nearest = old
			distance = d
	if nearest == null:
		if marks.size() >= MARKS:
			nearest = marks.pop_front()
			if is_instance_valid(nearest):
				nearest.get_parent().remove_child(nearest)
		if not is_instance_valid(nearest):
			nearest = Patch.new()
		var material := Matter.surface(solid, -1, at)
		if on.has_meta("surface"):
			material = on.get_meta("surface")
		_marks_made += 1
		nearest.start(on, at, normal, radius, material, fmod(_marks_made * 0.618034, 1.0))
		marks.append(nearest)
	nearest.expose(radius, dt, strength)
	if nearest.mesh == null:
		marks.erase(nearest)
		nearest.queue_free()
		return null
	return nearest


# Whether a point is on water, by what water shows of itself: a puddle or spreading sheet (lib/water.gd,
# group PUDDLES) lying there, or the water a vessel holds (lib/vessel.gd), at or under its surface.
static func on_water(tree: SceneTree, at: Vector3) -> bool:
	return _on_water(tree, at)


static func _on_water(tree: SceneTree, at: Vector3) -> bool:
	if tree == null:
		return false
	if Water.spilled_at(at):
		return true
	for vessel in Water.vessels:
		if vessel.water <= 0.0:
			continue
		var away := at - vessel.surface()
		if away.y < 0.008 and away.y > -vessel.deep and Vector2(away.x, away.z).length() < maxf(vessel.mouth.x, vessel.mouth.y):
			return true
	return false


static func clear_marks(only_on: Node = null) -> void:
	if not only_on:
		for cloth in _singed_cloth:
			if is_instance_valid(cloth):
				cloth.clear_scorch()
		_singed_cloth.clear()
	for i in range(marks.size() - 1, -1, -1):
		var mark = marks[i]
		if is_instance_valid(mark):
			if only_on and not only_on.is_ancestor_of(mark):
				continue
			mark.queue_free()
		marks.remove_at(i)


static func restore_all_scorched(tree: SceneTree) -> void:
	clear_marks()
	for h in tree.get_nodes_in_group(Holdable.GROUP):
		if h is Carried and h.has_meta(SCORCHED_META):
			scorch_carried(h, -1.0)
	for v in tree.get_nodes_in_group(Vessel.GROUP):
		if v.has_meta("water_temp"):
			v.set_meta("water_temp", 0.0)


class _Puff extends MeshInstance3D:
	var max_radius := 0.035
	var rise_speed := 0.36
	var life := 1.0
	var age := 0.0
	var phase := 0.0
	var drift := Vector3.ZERO
	var hull: MeshInstance3D   # its ink outline, made the first time it is used outlined

	func _process(dt: float) -> void:
		age += dt
		var t := age / life
		if t >= 1.0:   # done: hidden, and kept to be used again
			visible = false
			set_process(false)
			Fire._puffs.append(self)
			return
		var vel := Vector3(drift.x + sin(age * 4.5 + phase) * 0.05, rise_speed * (1.0 - 0.35 * t), drift.z + cos(age * 4.1 + phase) * 0.05)
		if Fire.hood_suction_at != Vector3.INF:
			var to_hood := Fire.hood_suction_at - position
			if to_hood.length() < 0.85 and to_hood.y > -0.05:
				vel = vel.lerp(to_hood.normalized() * 0.95, 0.65)
		position += vel * dt   # its parent is at the origin, so this is where it is in the world
		var env := sin(minf(t * 1.35, 1.0) * PI)
		if t < 0.25:
			env = lerpf(0.35, 1.0, t / 0.25)
		else:
			env = maxf(0.02, 1.0 - (t - 0.25) / 0.75)
		scale = Vector3.ONE * (max_radius * 2.0 * env)
