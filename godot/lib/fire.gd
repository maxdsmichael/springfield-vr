# Shared cel-shaded fire, cartoon smoke/steam puffs, vessel boiling, and flammable prop scorching.
# Uses low-poly unshaded meshes with the house's inverted-hull ink outlines so there is zero alpha-sorting
# overdraw on Quest 3 and every puff reads like classic Simpsons cel animation.
class_name Fire
extends RefCounted

const GROUP := "fire_sources"   # nodes providing `flame_points() -> Array[Vector3]`; each calls Fire.changed() when it lights or goes out
const SCORCHED_META := "fire_orig_albedo"
const FLAMMABLE_KINDS := ["paper", "wood", "picture_frame", "cloth"]
const MARK_REACH := 0.035       # metres: a flame held this near a solid thing leaves a scorch mark on it
const MARKS := 40               # the most scorch marks in the house: after that the oldest is used again
const MARK_SIZE := 0.032        # metres across, once the flame has been held there a moment
const MARK_SMALL := 0.35        # of that: a mark when it is first made, and the smallest there is
const MARK_APART := 0.02        # metres: a flame this far from every mark on the thing starts a new one
const MARK_GROWS := 0.5         # seconds a flame is held still for its mark to grow to full size
# A scorch mark is drawn like the rest of the house (docs/style.md): one flat colour inside an ink line.
# It is a little nearer the eye than the surface it lies on, as the edge lines are (shaders/line.gdshader).
const MARK_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 ink : source_color = vec3(0.102, 0.063, 0.063);
uniform vec3 soot : source_color = vec3(0.24, 0.17, 0.13);
void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz -= normalize(v.xyz) * 0.002;
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	ALBEDO = mix(ink, soot, step(0.5, UV.x));
}
"""

static var _puff_mesh: SphereMesh
static var _flame_mesh: PrismMesh
static var hood_suction_at := Vector3.INF   # set by range_hood.gd while its exhaust fan runs
static var marks := []          # the scorch marks (MeshInstance3D), oldest first. One may have gone with what it was on
static var _marks_made := 0
static var mark_looks := 0     # how often the physics has been asked what a flame is near: no flame lit, it stands still
static var _mark_mesh: ArrayMesh
static var _mark_paint: ShaderMaterial
static var _mark_probe: PhysicsShapeQueryParameters3D
static var _steam_sound_ms := 0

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
static var _puff_paint := {}            # one unshaded material per colour, shared by every puff of it
static var _house: Node                 # for its ink material
static var _bursts: Array = []          # [place, msec, strength] of the steam bursts just made (spawn_steam_burst)

# The loose things that scorch (FLAMMABLE_KINDS), for the stove and the barbecue. A thing's kind is set
# when it is made, so the list is made again only when holdables come or go, or once a second.
static var _flammables: Array = []   # Carried, untyped: a static array typed with a script class holds that script
static var _flammables_count := -1
static var _flammables_ms := 0


static func _ensure_meshes() -> void:
	if _puff_mesh == null:
		_puff_mesh = SphereMesh.new()
		_puff_mesh.radial_segments = 8
		_puff_mesh.rings = 5
		_puff_mesh.radius = 0.5
		_puff_mesh.height = 1.0
	if _flame_mesh == null:
		_flame_mesh = PrismMesh.new()
		_flame_mesh.size = Vector3(1.0, 1.0, 1.0)


# Spawns a cel-shaded cartoon smoke or steam puff that rises, wobbles, swells, and shrinks cleanly to zero.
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
		puff = _Puff.new()
		puff.mesh = _puff_mesh
		_puff_root.add_child(puff)
	var mat: StandardMaterial3D = _puff_paint.get(colour)
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = colour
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
		if _house == null or not is_instance_valid(_house):
			_house = tree.root.find_child("House", true, false)
		if _house and _house.has_method("outline"):
			puff.hull = MeshInstance3D.new()
			puff.hull.mesh = _puff_mesh
			puff.hull.material_override = _house.ink_material
			puff.add_child(puff.hull)
	if puff.hull != null:
		puff.hull.visible = outlined
	puff.visible = true
	puff.set_process(true)
	return puff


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
		var hit := mi.mesh.generate_triangle_mesh().intersect_segment(to_mesh * from, to_mesh * to)   # the mesh keeps it: made once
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
static func changed() -> void:
	_seen_physics = -1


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
	if now - _steam_sound_ms >= 130:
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


# The loose things made of what scorches (FLAMMABLE_KINDS): a short list, where every holdable in the
# house (about 300 hinges, knobs, cloths and things) used to be walked for each lit burner every tick.
static func flammables(tree: SceneTree) -> Array:
	var count := tree.get_node_count_in_group(Holdable.GROUP)
	var now := Time.get_ticks_msec()
	if count != _flammables_count or now - _flammables_ms > 1000:
		_flammables_count = count
		_flammables_ms = now
		var kinds := []
		for k: String in FLAMMABLE_KINDS:
			if Matter.KINDS.has(k):
				kinds.append(Matter.KINDS[k])
		_flammables = []
		for h in tree.get_nodes_in_group(Holdable.GROUP):
			if h is Carried and (h as Carried).kind in kinds:
				_flammables.append(h)
	return _flammables


# Darkens a flammable Carried prop with a toasted/charred scorch tint; `restore_scorched` undoes all scorching on Tidy.
static func scorch_carried(carried: Carried, delta_amount: float) -> float:
	if carried == null or carried.looks == null:
		return 0.0
	var cur := float(carried.get_meta("scorch_level", 0.0))
	var next := clampf(cur + delta_amount, 0.0, 1.0)
	carried.set_meta("scorch_level", next)
	var char_tint := Color.WHITE.lerp(Color(0.24, 0.17, 0.13), next)
	for mi: MeshInstance3D in [carried.looks] + carried.looks.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).begins_with("Ink") or mi.mesh == null:
			continue
		if mi.material_override is BaseMaterial3D:
			var bm := mi.material_override as BaseMaterial3D
			if not bm.has_meta(SCORCHED_META):
				bm.set_meta(SCORCHED_META, bm.albedo_color)
			bm.albedo_color = (bm.get_meta(SCORCHED_META) as Color) * char_tint
		for s in mi.get_surface_override_material_count():
			var sm := mi.get_surface_override_material(s)
			if sm is BaseMaterial3D:
				if not sm.has_meta(SCORCHED_META):
					sm.set_meta(SCORCHED_META, sm.albedo_color)
				sm.albedo_color = (sm.get_meta(SCORCHED_META) as Color) * char_tint
	return next


# A live flame at `flame`, in the world, held within MARK_REACH of any solid thing, leaves a small scorch
# mark there: on walls and furniture, on doors and drawers, on loose things. Never on water (a puddle, or
# what a cup or a sink holds), on cloth, or on `own` (the body of the lighter itself). The mark is hung on
# what it marks, so it goes with a door that swings or a thing that is carried off. Held still, it grows;
# moved along, the flame leaves a trail. "Tidy the room" wipes them all (restore_all_scorched).
#
# The physics says which thing is near; the mark goes on what is drawn of it (`_drawn`), because a
# thing's shape for the physics is often a box or a hull round it, and a mark laid on that would hang in
# the air. No drawn face within reach, or none wide enough for the smallest mark: no mark.
#
# What burns calls this each physics frame while it burns, so an unlit flame costs nothing: one question
# to the physics (what is within reach of this point?), a ray or two at the meshes of that one thing, and
# now and then a small flat mesh.
static func scorch_mark(world: World3D, flame: Vector3, own: CollisionObject3D = null, dt := 1.0 / 72.0) -> MeshInstance3D:
	if _mark_probe == null:
		_mark_probe = PhysicsShapeQueryParameters3D.new()
		_mark_probe.shape = SphereShape3D.new()
		_mark_probe.shape.radius = MARK_REACH
		_mark_probe.collision_mask = Layers.HAND_WORLD | Layers.ITEMS | Layers.MOVING | Layers.HINGED
	_mark_probe.transform = Transform3D(Basis.IDENTITY, flame)
	var skip: Array[RID] = []
	if own != null:
		skip.append(own.get_rid())
	_mark_probe.exclude = skip
	mark_looks += 1
	var touch := world.direct_space_state.get_rest_info(_mark_probe)
	if touch.is_empty():
		return null
	var solid := instance_from_id(touch.collider_id) as Node
	var thing: Node3D = null   # what is seen of the thing
	if solid.has_meta("holdable"):
		thing = (solid.get_meta("holdable") as Holdable).seen()
	elif solid.has_meta("prop"):
		thing = solid.get_meta("prop")
	if thing == null or solid is SoftBody3D:
		return null
	var face := _drawn(thing, flame, [(touch.point as Vector3) - flame, -(touch.normal as Vector3)])
	if face.is_empty():
		return null
	var on: MeshInstance3D = face.on   # the mesh the flame is at: the mark is hung on it
	var at: Vector3 = face.at
	var out: Vector3 = face.out
	for old in marks:   # still at a mark, or back at one: it grows, and no second one is laid over it
		if is_instance_valid(old) and old.get_parent() == on and old.global_position.distance_to(at) < MARK_APART:
			old.scale = (old.scale + Vector3.ONE * dt / MARK_GROWS).min(Vector3.ONE * old.get_meta("full", 1.0))
			return old
	if _on_water(on.get_tree(), at):
		return null
	var side := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
	var turned := Basis(side, out.cross(side), out) * Basis(Vector3.BACK, randf() * TAU)   # at random, so no two look stamped
	# As big as the face has room for: at an edge, or on a small thing, a full mark would stick out into the air.
	var full := 0.0
	for size: float in [1.0, 0.6, MARK_SMALL]:
		if full == 0.0 and _lies_on(on, Transform3D(turned, at), MARK_SIZE / 2.0 * size):
			full = size
	if full == 0.0:
		return null
	var mark = null
	if marks.size() >= MARKS:   # the oldest is used again
		mark = marks.pop_front()
		if is_instance_valid(mark):
			mark.get_parent().remove_child(mark)
	if not is_instance_valid(mark):
		mark = MeshInstance3D.new()
		mark.name = "scorch mark"
		mark.mesh = _mark_shape()
		mark.material_override = _mark_paint
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(mark)
	# Each a hair further off the surface than the one before: marks in a trail overlap, and two flat
	# things in one place would flicker.
	_marks_made += 1
	mark.global_transform = Transform3D(turned, at + out * (0.0003 + 0.00002 * (_marks_made % MARKS)))
	mark.scale = Vector3.ONE * MARK_SMALL
	mark.set_meta("full", full)
	marks.append(mark)
	return mark


# What is drawn of `thing` (its own mesh and the meshes under it that are seen, not their outlines)
# along the first of the `ways` from `flame` that meets any within MARK_REACH: {on: the mesh, at: the
# point, out: the way its face looks there, toward the flame}, in the world. Empty if none does. A hidden
# stand-in (the box under the piano's keys) has nothing drawn, so it takes no mark.
static func _drawn(thing: Node3D, flame: Vector3, ways: Array) -> Dictionary:
	var meshes := thing.find_children("*", "MeshInstance3D", true, false)
	meshes.append(thing)
	for way: Vector3 in ways:
		if way.length() < 0.0005:
			continue
		var best := {}
		var nearest := MARK_REACH
		for mi in meshes:
			if not mi is MeshInstance3D or mi.mesh == null or not mi.is_visible_in_tree() or String(mi.name).begins_with("Ink") or mi.name == &"scorch mark":
				continue
			var to_mesh: Transform3D = mi.global_transform.affine_inverse()
			var faces: TriangleMesh = mi.mesh.generate_triangle_mesh()   # the mesh keeps it: made once
			var hit: Dictionary = faces.intersect_segment(to_mesh * flame, to_mesh * (flame + way.normalized() * MARK_REACH)) if faces else {}
			if hit.is_empty():
				continue
			var at: Vector3 = mi.global_transform * (hit.position as Vector3)
			if flame.distance_to(at) < nearest:
				nearest = flame.distance_to(at)
				var out: Vector3 = (to_mesh.basis.transposed() * (hit.normal as Vector3)).normalized()
				best = {"on": mi, "at": at, "out": out if out.dot(flame - at) >= 0.0 else -out}
		if not best.is_empty():
			return best
	return {}


# Whether a mark of this radius, lying at `place` (its z out of the face), has the face of `on` under
# all of its rim.
static func _lies_on(on: MeshInstance3D, place: Transform3D, radius: float) -> bool:
	var to_mesh := on.global_transform.affine_inverse() * place
	var faces := on.mesh.generate_triangle_mesh()
	for i in 6:
		var rim := Vector3(cos(i * TAU / 6.0), sin(i * TAU / 6.0), 0.0) * radius
		if faces.intersect_segment(to_mesh * (rim + Vector3(0, 0, 0.002)), to_mesh * (rim - Vector3(0, 0, 0.002))).is_empty():
			return false
	return true


# The one shape of every mark, flat in its own x and y and facing +z: a soot blot with a ragged edge and
# an ink line round it. UV.x says which is which to the shader.
static func _mark_shape() -> ArrayMesh:
	if _mark_mesh != null:
		return _mark_mesh
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	const POINTS := 14
	const LINE := 0.0016   # metres: the ink line, about the house's edge lines at arm's length
	var spoke := func(i: int, inside: float) -> Vector3:   # a point on the ragged edge, or `inside` it by that much
		var j := i % POINTS
		var r := MARK_SIZE / 2.0 * (1.0 if j % 2 == 0 else 0.72) * (0.9 + 0.1 * sin(j * 2.4)) - inside
		return Vector3(cos(j * TAU / POINTS) * r, sin(j * TAU / POINTS) * r, 0.0)
	for i in POINTS:   # the ink line is a band round the soot, not a blot under it: two flat things in one place would flicker
		var a_out: Vector3 = spoke.call(i, 0.0)
		var b_out: Vector3 = spoke.call(i + 1, 0.0)
		var a_in: Vector3 = spoke.call(i, LINE)
		var b_in: Vector3 = spoke.call(i + 1, LINE)
		verts.append_array([a_out, b_out, b_in, a_out, b_in, a_in, Vector3.ZERO, a_in, b_in])
		for n in 9:
			uvs.append(Vector2(0.0 if n < 6 else 1.0, 0.0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	_mark_mesh = ArrayMesh.new()
	_mark_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mark_paint = ShaderMaterial.new()
	_mark_paint.shader = Shader.new()
	_mark_paint.shader.code = MARK_SHADER
	return _mark_mesh


# Whether a point is on water, by what water shows of itself: a puddle or spreading sheet (lib/water.gd,
# group PUDDLES) lying there, or the water a vessel holds (lib/vessel.gd), at or under its surface.
static func on_water(tree: SceneTree, at: Vector3) -> bool:
	return _on_water(tree, at)


static func _on_water(tree: SceneTree, at: Vector3) -> bool:
	if tree == null:
		return false
	for puddle: Node3D in tree.get_nodes_in_group(Water.PUDDLES):
		if puddle.has_method("wet_at"):
			if bool(puddle.wet_at(at)):
				return true
			continue
		var away := at - puddle.global_position
		if absf(away.y) < 0.025 and absf(away.x) < puddle.scale.x and absf(away.z) < puddle.scale.z:
			return true
	for vessel: Vessel in tree.get_nodes_in_group(Vessel.GROUP):
		if vessel.water <= 0.0:
			continue
		var away := at - vessel.surface()
		if away.y < 0.008 and away.y > -vessel.deep and Vector2(away.x, away.z).length() < maxf(vessel.mouth.x, vessel.mouth.y):
			return true
	return false


static func clear_marks() -> void:
	for mark in marks:
		if is_instance_valid(mark):
			mark.queue_free()
	marks.clear()


static func restore_all_scorched(tree: SceneTree) -> void:
	clear_marks()
	for h in tree.get_nodes_in_group(Holdable.GROUP):
		if h is Carried and h.has_meta("scorch_level"):
			h.set_meta("scorch_level", 0.0)
			var c := h as Carried
			if c.looks == null:
				continue
			for mi: MeshInstance3D in [c.looks] + c.looks.find_children("*", "MeshInstance3D", true, false):
				if mi.material_override is BaseMaterial3D and mi.material_override.has_meta(SCORCHED_META):
					(mi.material_override as BaseMaterial3D).albedo_color = mi.material_override.get_meta(SCORCHED_META)
				for s in mi.get_surface_override_material_count():
					var sm := mi.get_surface_override_material(s)
					if sm is BaseMaterial3D and sm.has_meta(SCORCHED_META):
						sm.albedo_color = sm.get_meta(SCORCHED_META)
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
