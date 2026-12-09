# Shared cel-shaded fire, cartoon smoke/steam puffs, vessel boiling, and flammable prop scorching.
# Uses low-poly unshaded meshes with the house's inverted-hull ink outlines so there is zero alpha-sorting
# overdraw on Quest 3 and every puff reads like classic Simpsons cel animation.
class_name Fire
extends RefCounted

const GROUP := "fire_sources"   # nodes providing `flame_points() -> Array[Vector3]`
const SCORCHED_META := "fire_orig_albedo"
const FLAMMABLE_KINDS := ["paper", "wood", "picture_frame", "cloth"]

static var _puff_mesh: SphereMesh
static var _flame_mesh: PrismMesh
static var hood_suction_at := Vector3.INF   # set by range_hood.gd while its exhaust fan runs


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
static func spawn_puff(parent: Node, at: Vector3, colour: Color, radius := 0.032, rise := 0.36, life := 1.0, outlined := true) -> MeshInstance3D:
	if parent == null or not parent.is_inside_tree():
		return null
	_ensure_meshes()
	var puff := _Puff.new()
	puff.mesh = _puff_mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = colour
	puff.material_override = mat
	puff.max_radius = radius
	puff.rise_speed = rise
	puff.life = maxf(life, 0.15)
	puff.phase = randf() * TAU
	puff.drift = Vector3(randf_range(-0.08, 0.08), 0.0, randf_range(-0.08, 0.08))
	parent.add_child(puff)
	puff.global_position = at
	puff.scale = Vector3.ONE * (radius * 0.45)
	if outlined:
		var house := parent.get_tree().root.find_child("House", true, false)
		if house and house.has_method("outline"):
			var hull := MeshInstance3D.new()
			hull.mesh = _puff_mesh
			hull.material_override = house.ink_material
			puff.add_child(hull)
	return puff


# Checks if any active fire source (lit lighter, stove burner, candle, fireplace, BBQ) has a flame within `within` m of `at`.
static func any_flame_near(tree: SceneTree, at: Vector3, within := 0.11, ignore: Node = null, sources := GROUP) -> bool:
	for src in tree.get_nodes_in_group(sources):
		if src == ignore or not src.has_method("flame_points"):
			continue
		for pt: Vector3 in src.flame_points():
			if pt.distance_to(at) <= within:
				return true
	return false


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


static func restore_all_scorched(tree: SceneTree) -> void:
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

	func _process(dt: float) -> void:
		age += dt
		var t := age / life
		if t >= 1.0:
			queue_free()
			return
		var vel := Vector3(drift.x + sin(age * 4.5 + phase) * 0.05, rise_speed * (1.0 - 0.35 * t), drift.z + cos(age * 4.1 + phase) * 0.05)
		if Fire.hood_suction_at != Vector3.INF:
			var to_hood := Fire.hood_suction_at - global_position
			if to_hood.length() < 0.85 and to_hood.y > -0.05:
				vel = vel.lerp(to_hood.normalized() * 0.95, 0.65)
		global_position += vel * dt
		var env := sin(minf(t * 1.35, 1.0) * PI)
		if t < 0.25:
			env = lerpf(0.35, 1.0, t / 0.25)
		else:
			env = maxf(0.02, 1.0 - (t - 0.25) / 0.75)
		scale = Vector3.ONE * (max_radius * 2.0 * env)
