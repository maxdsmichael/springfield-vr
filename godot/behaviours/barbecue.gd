# Behaviour "barbecue": Homer's open-bowl kettle charcoal grill (Treehouse of Horror I, S02E03!).
#
# - Inside the physically hollow kettle bowl sits a bed of sculpted cel-shaded charcoal briquettes.
#   Tossing props (or a latched lit grill lighter, or wood/paper) into the grill drops them right onto
#   the coals—zero invisible drumhead collider!
# - Squirting `lighter_fluid` onto the coals wets and glosses the briquettes:
#   * Light squirt (< 0.12 L) + flame (`grill_lighter`, lit candlestick, etc.) -> normal grill whoosh
#     into glowing red-orange coals and steady cooking flames (`fire_crackle`), scorching props tossed
#     inside, boiling a water-filled saucepan, and singeing hands held over the grate.
#   * Homer soak (>= 0.12 L) + flame -> THE GIANT TREEHOUSE OF HORROR I MUSHROOM-CLOUD FIREBALL!
#     Deep bass `fireball_boom` shockwave (NO shrill smoke alarm!), strong 130 Hz controller blast
#     haptics, gentle radial prop impulse, nuclear-orange night-sky flash (`house.flash_sky`), and a
#     towering 3.8 m cel-outlined rolling mushroom cloud outdoors / when the garage door is open (or a
#     ceiling-hugging rolling fireball + warm orange garage flash if set off with the door shut).
extends Node3D

# Litres of lighter fluid needed for the giant Homer mushroom cloud: about 5 s of squeezing the bottle hard
# (lighter_fluid.gd flow_rate), a quarter of it. Far more than the dash that lights a fire, but not a chore.
const FIREBALL_THRESHOLD := 0.12
const MAX_SOAK := 0.65

const WET_SHEEN_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float soak : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float wob = 0.06 * sin(atan(p.y, p.x) * 5.0 + TIME * 1.8) + 0.04 * cos(r * 14.0 - TIME * 2.6);
	float edge = clamp(soak * 0.96 + wob * soak, 0.08, 1.0);
	if (r > edge) {
		discard;
	}
	float rim = smoothstep(edge - 0.12, edge - 0.02, r);
	float glint = smoothstep(0.62, 0.96, sin(p.x * 16.0 - p.y * 12.0 + TIME * 3.2) * 0.5 + 0.5);
	vec3 base = mix(vec3(0.72, 0.84, 0.95), vec3(1.0, 0.95, 0.78), glint);
	base = mix(base, vec3(0.10, 0.14, 0.18), rim * 0.78);
	ALBEDO = base;
	ALPHA = clamp((0.28 + 0.34 * glint + 0.36 * rim) * smoothstep(0.0, 0.14, soak), 0.0, 0.84);
}
"""

var app: Node
var prop: MeshInstance3D
var carried: Carried
var fluid_litres := 0.0
var lit := false
var fireball_count := 0

var _coals_local := Vector3(0.0, 0.562, 0.0)
var _coals_root: Node3D
var _coal_mat: StandardMaterial3D
var _ash_dust_mat: StandardMaterial3D
var _wet_sheen: MeshInstance3D
var _wet_sheen_mat: ShaderMaterial
var _flame_tongues: Array[Node3D] = []
var _crackle_loop: AudioStreamPlayer3D
var _flicker_t := 0.0
var _smoke_cd := 0.0
var _vapour_cd := 0.0
var _cook_cd := 0.0
var _glow_fade := 0.0
var _glow_cd := 0.0
var _burn_heat := 0.0
var _fireball_pool: _MushroomFireball
var _seen: Array[MeshInstance3D] = []   # what you see of the grill, for lighter fluid's stream (fluid_hit)


func setup(p: Node3D, main: Node) -> void:
	app = main
	prop = p as MeshInstance3D
	add_to_group(Fire.GROUP)

	if prop != null and prop.mesh != null:
		var bowl_xz := Carried.kettle_bowl_center(prop.mesh)
		_coals_local = Vector3(bowl_xz.x, 0.562, bowl_xz.y)
		Carried.add_seat(prop, Vector3(bowl_xz.x, 0.805, bowl_xz.y), 0.25)

	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Carried and (h as Carried).looks == prop:
			carried = h as Carried
			break

	_build_charcoal_bed()
	_seen = [prop, _coals_root.get_node("AshBed"), _coals_root.get_node("CharcoalGrate"), _coals_root.get_node("PillowedBriquettes")]
	for mi in _seen:
		mi.mesh.generate_triangle_mesh()   # made now, at load, not the first time the stream comes near

	# Pre-allocate the mushroom-cloud fireball node & its OmniLight3D + pre-cache ignition audio takes
	# at room load so lighting the grill in VR triggers zero allocations, zero node-added scans, and zero lag.
	_fireball_pool = _MushroomFireball.new()
	_fireball_pool.name = "FireballPool"
	add_child(_fireball_pool)
	_fireball_pool.prepare()
	for cue in ["fluid_ignite", "fireball_boom", "hand_sizzle", "piezo_click"]:
		Sounds.takes(cue)

	_crackle_loop = AudioStreamPlayer3D.new()
	_crackle_loop.stream = Sounds.looping("fire_crackle")
	_crackle_loop.unit_size = 1.4
	_crackle_loop.max_distance = 10.0
	_crackle_loop.volume_db = -5.0
	add_child(_crackle_loop)

	set_physics_process(false)


func _build_charcoal_bed() -> void:
	_coals_root = Node3D.new()
	_coals_root.name = "CharcoalBed"
	prop.add_child(_coals_root)
	_coals_root.position = _coals_local

	# 1. Dark soot floor pan beneath the charcoal grate:
	var ash := MeshInstance3D.new()
	ash.name = "AshBed"
	var ash_cyl := CylinderMesh.new()
	ash_cyl.top_radius = 0.295
	ash_cyl.bottom_radius = 0.270
	ash_cyl.height = 0.016
	ash_cyl.radial_segments = 22
	ash.mesh = ash_cyl
	ash.position = Vector3(0.0, -0.010, 0.0)
	var ash_mat := StandardMaterial3D.new()
	ash_mat.albedo_color = Color(0.14, 0.13, 0.15)
	ash_mat.roughness = 0.98
	ash_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	ash.material_override = ash_mat
	_coals_root.add_child(ash)

	# 2. Steel wire charcoal grate (single combined ArrayMesh -> 1 draw call + crisp cel outline):
	var grate := MeshInstance3D.new()
	grate.name = "CharcoalGrate"
	grate.mesh = _make_wire_grate_mesh(0.292, 0.0045)
	grate.position = Vector3(0.0, 0.002, 0.0)
	var grate_mat := StandardMaterial3D.new()
	grate_mat.albedo_color = Color(0.38, 0.41, 0.44)
	grate_mat.roughness = 0.65
	grate_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	grate.material_override = grate_mat
	_coals_root.add_child(grate)

	# 3. 24 sculpted pillowed superellipsoid charcoal briquettes mounded in an organic pyramid
	#    (combined into 1 two-surface ArrayMesh -> 1 mesh + 1 cel-outlined InkHull for Quest 3 >= 72 Hz!):
	#    Keep `emission_enabled = true` permanently (black when unlit) so GLES3 never recompiles a new
	#    StandardMaterial3D shader variant on the ignition frame!
	_coal_mat = StandardMaterial3D.new()
	_coal_mat.albedo_color = Color(0.19, 0.18, 0.21)
	_coal_mat.roughness = 0.92
	_coal_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_coal_mat.emission_enabled = true
	_coal_mat.emission = Color.BLACK

	_ash_dust_mat = StandardMaterial3D.new()
	_ash_dust_mat.albedo_color = Color(0.46, 0.45, 0.48)
	_ash_dust_mat.roughness = 0.96
	_ash_dust_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_ash_dust_mat.emission_enabled = true
	_ash_dust_mat.emission = Color.BLACK

	var offsets: Array[Vector3] = [
		# Bottom ring (outer circle on the wire grate)
		Vector3( 0.195, 0.016,  0.015), Vector3(-0.192, 0.016, -0.020),
		Vector3( 0.020, 0.016,  0.192), Vector3(-0.025, 0.016, -0.190),
		Vector3( 0.142, 0.017,  0.132), Vector3(-0.140, 0.016,  0.135),
		Vector3( 0.138, 0.016, -0.136), Vector3(-0.136, 0.017, -0.138),
		Vector3( 0.182, 0.016, -0.072), Vector3(-0.178, 0.016,  0.074),
		# Mid ring (nestled inward & slightly tilted)
		Vector3( 0.095, 0.022,  0.028), Vector3(-0.096, 0.022, -0.026),
		Vector3( 0.026, 0.022,  0.098), Vector3(-0.030, 0.022, -0.095),
		Vector3( 0.078, 0.023, -0.076), Vector3(-0.076, 0.023,  0.078),
		Vector3( 0.082, 0.021,  0.084), Vector3(-0.082, 0.021, -0.080),
		# Upper mounded crown briquettes
		Vector3( 0.000, 0.026,  0.000),
		Vector3( 0.052, 0.038, -0.018), Vector3(-0.050, 0.037,  0.022),
		Vector3( 0.014, 0.039,  0.050), Vector3(-0.016, 0.038, -0.048),
		Vector3( 0.004, 0.049,  0.002),
	]
	var coals_mi := MeshInstance3D.new()
	coals_mi.name = "PillowedBriquettes"
	var coals_mesh := _make_briquette_mound_mesh(offsets)
	coals_mesh.surface_set_material(0, _coal_mat)
	if coals_mesh.get_surface_count() > 1:
		coals_mesh.surface_set_material(1, _ash_dust_mat)
	coals_mi.mesh = coals_mesh
	_coals_root.add_child(coals_mi)

	# 4. Glistening wet lighter-fluid sheen pool across the coals (visible as soon as fluid is squirted!):
	_wet_sheen = MeshInstance3D.new()
	_wet_sheen.name = "FluidSheen"
	_wet_sheen.set_meta("no_ink", true)
	var sheen_quad := PlaneMesh.new()
	sheen_quad.size = Vector2(0.46, 0.46)
	_wet_sheen.mesh = sheen_quad
	_wet_sheen.position = Vector3(0.0, 0.026, 0.0)
	_wet_sheen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := Shader.new()
	sh.code = WET_SHEEN_SHADER
	_wet_sheen_mat = ShaderMaterial.new()
	_wet_sheen_mat.shader = sh
	_wet_sheen.material_override = _wet_sheen_mat
	_wet_sheen.visible = false
	_coals_root.add_child(_wet_sheen)

	# 5. Seven two-layer sculpted Simpsons cartoon flame tongues (outer vibrant orange + inner bright yellow):
	var tongue_mesh := _make_flame_tongue_mesh()
	var outer_mat := StandardMaterial3D.new()
	outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_mat.albedo_color = Color(1.0, 0.50, 0.10)
	var inner_mat := StandardMaterial3D.new()
	inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inner_mat.albedo_color = Color(1.0, 0.90, 0.24)
	for i in 7:
		var ang := TAU * float(i) / 6.0
		var r := 0.095 if i < 6 else 0.0
		var holder := Node3D.new()
		holder.position = Vector3(cos(ang) * r, 0.036, sin(ang) * r)
		holder.visible = false
		_coals_root.add_child(holder)

		var outer_fl := MeshInstance3D.new()
		outer_fl.set_meta("no_ink", true)
		outer_fl.mesh = tongue_mesh
		outer_fl.material_override = outer_mat
		outer_fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(outer_fl)

		var inner_fl := MeshInstance3D.new()
		inner_fl.set_meta("no_ink", true)
		inner_fl.mesh = tongue_mesh
		inner_fl.material_override = inner_mat
		inner_fl.scale = Vector3(0.56, 0.62, 0.56)
		inner_fl.position = Vector3(0.0, 0.004, 0.0)
		inner_fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(inner_fl)

		_flame_tongues.append(holder)


static func _append_tube_segment(st: SurfaceTool, a: Vector3, b: Vector3, rad: float, sides := 6) -> void:
	var dir := b - a
	var len_ab := dir.length()
	if len_ab < 0.0005:
		return
	var t := dir / len_ab
	var ref := Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT
	var u := t.cross(ref).normalized()
	var v := t.cross(u).normalized()
	for s in sides:
		var a0 := TAU * float(s) / float(sides)
		var a1 := TAU * float(s + 1) / float(sides)
		var n0 := u * cos(a0) + v * sin(a0)
		var n1 := u * cos(a1) + v * sin(a1)
		var p00 := a + n0 * rad
		var p01 := a + n1 * rad
		var p10 := b + n0 * rad
		var p11 := b + n1 * rad
		st.set_normal(n0); st.add_vertex(p00)
		st.set_normal(n1); st.add_vertex(p01)
		st.set_normal(n1); st.add_vertex(p11)
		st.set_normal(n0); st.add_vertex(p00)
		st.set_normal(n1); st.add_vertex(p11)
		st.set_normal(n0); st.add_vertex(p10)


static func _make_wire_grate_mesh(radius: float, wire_r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 24
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		_append_tube_segment(st, Vector3(cos(a0) * radius, 0.0, sin(a0) * radius),
			Vector3(cos(a1) * radius, 0.0, sin(a1) * radius), wire_r, 6)
	for k in range(-3, 4):
		var z := float(k) * (radius * 0.25)
		var x_half := sqrt(maxf(0.0, radius * radius - z * z)) - wire_r * 0.5
		if x_half > 0.03:
			_append_tube_segment(st, Vector3(-x_half, 0.0, z), Vector3(x_half, 0.0, z), wire_r * 0.82, 6)
	return st.commit()


static func _briquette_point(theta: float, phi: float, sx: float, sy: float, sz: float) -> Vector3:
	# Superellipsoid pillowed charcoal briquette (square rounded plan + plump cushion dome + subtle top twin-groove):
	var cp := cos(phi)
	var sp := sin(phi)
	var ct := cos(theta)
	var st_v := sin(theta)
	var px := signf(ct) * pow(absf(ct), 0.68) * pow(maxf(absf(cp), 0.0001), 0.76) * sx
	var pz := signf(st_v) * pow(absf(st_v), 0.68) * pow(maxf(absf(cp), 0.0001), 0.76) * sz
	var py := signf(sp) * pow(absf(sp), 0.80) * sy
	if sp > 0.25:
		var groove := exp(-pow((absf(px) - sx * 0.34) / maxf(sx * 0.16, 0.001), 2.0))
		py -= sy * 0.13 * groove * ((sp - 0.25) / 0.75)
	return Vector3(px, py, pz)


static func _make_briquette_mound_mesh(offsets: Array[Vector3]) -> ArrayMesh:
	var st_coal := SurfaceTool.new()
	st_coal.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_ash := SurfaceTool.new()
	st_ash.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u_segs := 12
	var v_segs := 7
	for idx in offsets.size():
		var scale_jit := 0.92 + 0.15 * absf(sin(float(idx) * 2.17))
		var sx := 0.031 * scale_jit
		var sy := 0.017 * (0.94 + 0.12 * cos(float(idx) * 1.43))
		var sz := 0.029 * scale_jit
		var rot := Basis.from_euler(Vector3(
			sin(float(idx) * 1.71) * 0.24,
			float(idx) * 0.83,
			cos(float(idx) * 1.37) * 0.22
		))
		var pos := offsets[idx]
		var grid: Array = []
		var norms: Array = []
		for iv in range(v_segs + 1):
			var phi := -PI * 0.5 + PI * float(iv) / float(v_segs)
			var row_p: Array[Vector3] = []
			var row_n: Array[Vector3] = []
			for iu in range(u_segs):
				var theta := TAU * float(iu) / float(u_segs)
				var lp := _briquette_point(theta, phi, sx, sy, sz)
				var ln := Vector3(lp.x / (sx * sx), lp.y / (sy * sy), lp.z / (sz * sz)).normalized()
				row_p.append(pos + rot * lp)
				row_n.append((rot * ln).normalized())
			grid.append(row_p)
			norms.append(row_n)
		var has_ash_cap := (idx % 3 == 0)
		for iv in range(v_segs):
			var top_cap := has_ash_cap and (iv >= v_segs - 2)
			var dst := st_ash if top_cap else st_coal
			var r0: Array[Vector3] = grid[iv]
			var r1: Array[Vector3] = grid[iv + 1]
			var n0: Array[Vector3] = norms[iv]
			var n1: Array[Vector3] = norms[iv + 1]
			for iu in range(u_segs):
				var iun := (iu + 1) % u_segs
				dst.set_normal(n0[iu]); dst.add_vertex(r0[iu])
				dst.set_normal(n0[iun]); dst.add_vertex(r0[iun])
				dst.set_normal(n1[iun]); dst.add_vertex(r1[iun])
				dst.set_normal(n0[iu]); dst.add_vertex(r0[iu])
				dst.set_normal(n1[iun]); dst.add_vertex(r1[iun])
				dst.set_normal(n1[iu]); dst.add_vertex(r1[iu])
	var mesh := st_coal.commit()
	st_ash.commit(mesh)
	return mesh


static func _make_flame_tongue_mesh() -> ArrayMesh:
	# Smooth sculpted cartoon teardrop flame tongue (base at y = 0, curved tip at y = 0.165 m):
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof := [
		Vector2(0.008, 0.000),
		Vector2(0.036, 0.022),
		Vector2(0.040, 0.052),
		Vector2(0.030, 0.090),
		Vector2(0.017, 0.128),
		Vector2(0.006, 0.154),
		Vector2(0.0005, 0.168),
	]
	var sides := 9
	var rings: Array = []
	for k in prof.size():
		var r: float = prof[k].x
		var y: float = prof[k].y
		var bend_x := 0.007 * sin(y * 22.0)
		var ring: Array[Vector3] = []
		for s in sides:
			var a := TAU * float(s) / float(sides)
			ring.append(Vector3(bend_x + cos(a) * r, y, sin(a) * r * 0.82))
		rings.append(ring)
	for k in range(prof.size() - 1):
		var r0: Array[Vector3] = rings[k]
		var r1: Array[Vector3] = rings[k + 1]
		for s in sides:
			var sn := (s + 1) % sides
			st.add_vertex(r0[s])
			st.add_vertex(r1[sn])
			st.add_vertex(r0[sn])
			st.add_vertex(r0[s])
			st.add_vertex(r1[s])
			st.add_vertex(r1[sn])
	st.generate_normals()
	return st.commit()


func coals_world() -> Vector3:
	return prop.to_global(_coals_local) if prop != null else global_position


func flame_points() -> Array[Vector3]:
	if not lit:
		return []
	var c := coals_world()
	return [c + Vector3(0.0, 0.06, 0.0), c + Vector3(0.10, 0.08, 0.0), c + Vector3(-0.10, 0.08, 0.0)]


# Where a stream from `from` to `to` first meets what you see of the grill: its bowl and legs, its grate,
# its ash and its coals (Fire.seen_hit). Lighter fluid asks this (lighter_fluid.gd): the grill's body for
# the physics is a hollow drum much wider than its bowl (Carried._add_hollow_container_shapes), there so
# that tossed things stay in. The grill can be picked up and carried off, so the hit names the mesh it is
# on as its `host`: fluid left on the rim, the bowl or the legs goes with the grill (FluidTrail.deposit),
# not hanging in the air where the grill was.
func fluid_hit(from: Vector3, to: Vector3) -> Dictionary:
	var hit := Fire.seen_hit(_seen, from, to)
	if not hit.is_empty() and carried != null:
		hit.host = hit.on
	return hit


func add_lighter_fluid(amount: float) -> void:
	if amount <= 0.0:
		return
	fluid_litres = clampf(fluid_litres + amount, 0.0, MAX_SOAK)
	Fire.changed()   # soaked: water can dry it now
	if lit:
		# Squirting lighter fluid onto ALREADY burning coals flares immediately!
		if fluid_litres >= FIREBALL_THRESHOLD:
			ignite()
		else:
			fluid_litres = maxf(0.0, fluid_litres - amount * 0.8)
			Sounds.play("fluid_ignite", coals_world(), -0.5, randf_range(0.95, 1.06))
			Sounds.play("fireball_boom", coals_world(), -14.5, 1.72)
			Fire.spawn_puff(self, coals_world() + Vector3(0.0, 0.14, 0.0), Color(1.0, 0.58, 0.12), 0.16, 1.05, 0.65, true)
	else:
		_update_coal_colour()
		set_physics_process(true)


func _update_coal_colour() -> void:
	if _coal_mat == null:
		return
	if lit:
		var pulse := 0.5 + 0.5 * sin(_flicker_t * 3.1)
		var ember_col := Color(0.76, 0.20, 0.06).lerp(Color(1.0, 0.48, 0.10), pulse)
		_coal_mat.albedo_color = Color(0.28, 0.12, 0.08).lerp(ember_col, 0.72)
		_coal_mat.roughness = 0.85
		_coal_mat.emission = ember_col * lerpf(0.65, 1.15, pulse)
		if _ash_dust_mat != null:
			_ash_dust_mat.albedo_color = Color(0.66, 0.62, 0.58)
			_ash_dust_mat.emission = Color(0.52, 0.18, 0.04) * pulse
		if _wet_sheen != null:
			_wet_sheen.visible = false
	else:
		_coal_mat.emission = Color.BLACK
		var wet := clampf(fluid_litres / FIREBALL_THRESHOLD, 0.0, 1.0)
		_coal_mat.albedo_color = Color(0.19, 0.18, 0.21).lerp(Color(0.06, 0.07, 0.09), wet)
		_coal_mat.roughness = lerpf(0.92, 0.18, wet)
		if _ash_dust_mat != null:
			_ash_dust_mat.emission = Color.BLACK
			_ash_dust_mat.albedo_color = Color(0.46, 0.45, 0.48).lerp(Color(0.16, 0.17, 0.20), wet)
		if _wet_sheen != null and _wet_sheen_mat != null:
			_wet_sheen.visible = fluid_litres > 0.004
			_wet_sheen_mat.set_shader_parameter("soak", clampf(fluid_litres / (FIREBALL_THRESHOLD * 1.15), 0.0, 1.0))


func _is_outdoors_or_vented() -> Dictionary:
	var c := coals_world()
	var door_open := 0.0
	if app != null and "house" in app and app.house != null:
		for b: Node in app.house.behaviours:
			if "opening" in b and String(b.name).begins_with("garage_door"):
				door_open = maxf(door_open, float(b.opening))
	# Check actual overhead ceiling above the grill so moving the BBQ onto the driveway or yard always knows!
	var ceiling_clear := 4.2
	var hit_ceiling := false
	if get_world_3d() != null:
		var q := PhysicsRayQueryParameters3D.create(c + Vector3(0.0, 0.38, 0.0), c + Vector3(0.0, 4.2, 0.0), 1)
		if carried != null and carried.body != null:
			q.exclude = [carried.body.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			hit_ceiling = true
			ceiling_clear = maxf(0.85, (hit.position as Vector3).y - c.y - 0.14)
	# Garage south doorway is at world z = +3.64; rolled past z > 3.64 is right out on the driveway!
	var rolled_outside := (c.z > 3.62) or not hit_ceiling
	return {
		"outdoors": rolled_outside or door_open >= 0.45,
		"rolled_outside": rolled_outside,
		"ceiling_clear": 3.85 if rolled_outside else ceiling_clear,
	}


func ignite() -> void:
	var c := coals_world()
	var soaked := fluid_litres >= FIREBALL_THRESHOLD
	lit = true
	Fire.changed()
	_burn_heat = 1.0
	for fl in _flame_tongues:
		fl.visible = true
	_crackle_loop.global_position = c
	if not _crackle_loop.playing:
		_crackle_loop.play()

	if soaked:
		var fuel := fluid_litres
		fluid_litres = 0.02
		fireball_count += 1
		_unleash_homer_fireball(c, fuel)
	else:
		var had_fluid := fluid_litres > 0.002
		fluid_litres = 0.0
		Sounds.play("fluid_ignite", c, 0.0 if had_fluid else -2.5, randf_range(0.96, 1.04))
		Sounds.play("fireball_boom", c, -13.0, 1.58)
		for k in 3:
			Fire.spawn_puff(self, c + Vector3(randf_range(-0.08, 0.08), 0.12 + k * 0.08, randf_range(-0.08, 0.08)),
				Color(1.0, 0.56, 0.14), 0.13, 0.85, 0.65, true)
		_refresh_room_glow(0.0)

	_update_coal_colour()
	set_physics_process(true)


func _unleash_homer_fireball(origin: Vector3, fuel: float) -> void:
	var env := _is_outdoors_or_vented()
	var outdoors: bool = env.outdoors
	var max_h: float = 3.80 if bool(env.rolled_outside) else (3.55 if outdoors else minf(float(env.ceiling_clear), 1.68))
	var scale_boost := clampf(fuel / FIREBALL_THRESHOLD, 1.0, 1.45)

	# Volatile lighter-fluid ignition flash transient + deep bass explosion & turbulent roar (strictly zero smoke alarm!):
	Sounds.play("fluid_ignite", origin, 1.0, 0.92)
	Sounds.play("fireball_boom", origin, 0.0, randf_range(0.95, 1.03))

	# Sky & house lighting flash!
	if app != null and "house" in app and app.house != null:
		if outdoors and app.house.has_method("flash_sky"):
			app.house.flash_sky(Color(1.0, 0.48, 0.10), clampf(1.05 * scale_boost, 1.0, 1.45))
		_glow_fade = 1.0
		_refresh_room_glow(_glow_fade)

	# Strong Quest 3 VCM 130 Hz blast haptics + close-range hand singeing:
	if app != null and "player" in app and app.player != null:
		for hand: XRController3D in app.player.hands:
			if hand == null:
				continue
			var dist := hand.global_position.distance_to(origin)
			var blast := clampf(1.0 - dist / 4.5, 0.28, 0.94)
			Haptics.pulse(hand, blast, 0.065, 130.0)
			if dist < 0.72:
				app.player.singe_hand(hand, 0.55, 1.0)

	# Gentle radial physics impulse on nearby loose props (and blows off the BBQ lid if resting on top!):
	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Carried and h != carried and (h as Carried).body != null and (h as Carried).holder == null:
			var cb := (h as Carried).body
			var delta := cb.global_position - origin
			var d := delta.length()
			if d > 0.02 and d < 1.95:
				cb.freeze = false
				var dir := (delta.normalized() + Vector3(0.0, 0.55, 0.0)).normalized()
				var push := clampf((1.95 - d) * 2.8, 0.4, 4.8) * minf(cb.mass, 3.0)
				cb.apply_central_impulse(dir * push)

	# Trigger the pre-allocated cel-shaded Mushroom-Cloud Fireball pool (0 runtime node/shader allocations)!
	PerfHud.mark_event("barbecue_fireball")
	if _fireball_pool == null or not is_instance_valid(_fireball_pool):
		_fireball_pool = _MushroomFireball.new()
		add_child(_fireball_pool)
		_fireball_pool.prepare()
	_fireball_pool.trigger(origin, max_h * minf(scale_boost, 1.15), outdoors)


func _refresh_room_glow(flash_amount: float) -> void:
	if app == null or not ("house" in app) or app.house == null or not has_meta("room"):
		return
	var room: Node3D = get_meta("room")
	if not lit and flash_amount <= 0.001:
		app.house.set_glow(room, "barbecue", Color.BLACK)
		return
	var ember := Color(0.16, 0.07, 0.02) if lit else Color.BLACK
	var flash := Color(0.92, 0.42, 0.10) * flash_amount
	app.house.set_glow(room, "barbecue", ember + flash)


func _physics_process(dt: float) -> void:
	var c := coals_world()

	if not lit:
		if fluid_litres > 0.005:
			if fluid_litres >= FIREBALL_THRESHOLD:
				_vapour_cd -= dt
				if _vapour_cd <= 0.0:
					_vapour_cd = 0.45
					Fire.spawn_puff(self, c + Vector3(randf_range(-0.10, 0.10), 0.06, randf_range(-0.10, 0.10)),
						Color(0.92, 0.94, 0.98), 0.028, 0.22, 0.55, false)
			if Fire.any_flame_near(get_tree(), c + Vector3(0.0, 0.06, 0.0), 0.28, self):
				ignite()
				return
		else:
			set_physics_process(false)
			return

	if not lit:
		return

	_flicker_t += dt * 7.5
	_crackle_loop.global_position = c
	_update_coal_colour()

	for i in _flame_tongues.size():
		var fl := _flame_tongues[i]
		var s := (0.85 + 0.30 * sin(_flicker_t * 2.2 + float(i) * 1.3)) * clampf(_burn_heat, 0.22, 1.0)
		fl.scale = Vector3(0.9 + 0.15 * cos(_flicker_t + i), s, 0.9 + 0.15 * sin(_flicker_t + i))

	if _glow_fade > 0.0:
		_glow_fade = maxf(0.0, _glow_fade - dt * 0.72)
		# Each new glow paints every colour in the room again (House._paint), so the flash fades in steps
		# ten times a second, not at every tick (about a hundred repaints in 1.4 s). Its last step is the
		# ember's own glow.
		_glow_cd -= dt
		if _glow_cd <= 0.0 or _glow_fade <= 0.0:
			_glow_cd = 0.1
			_refresh_room_glow(_glow_fade)

	_smoke_cd -= dt
	if _smoke_cd <= 0.0:
		_smoke_cd = 0.34
		if prop == null or (prop.layers & 1) != 0:
			Fire.spawn_puff(self, c + Vector3(randf_range(-0.12, 0.12), 0.22, randf_range(-0.12, 0.12)),
				Color(0.32, 0.31, 0.34), 0.055, 0.52, 1.25, true)

	# Singe VR hands held right over the burning coals:
	if app != null and "player" in app and app.player != null:
		for hand: XRController3D in app.player.hands:
			if hand == null:
				continue
			var palm := hand.global_transform * Hands.GRIP
			var d_xz := Vector2(palm.x - c.x, palm.z - c.z).length()
			if d_xz < 0.26 and palm.y > c.y - 0.04 and palm.y < c.y + 0.34:
				app.player.singe_hand(hand, dt, 1.0)

	# Scorch flammable props or boil water vessels placed inside the hollow grill bowl:
	_cook_cd -= dt
	if _cook_cd <= 0.0:
		_cook_cd = 0.20
		for h in Fire.flammables(get_tree()):   # only what scorches, not every holdable in the house
			if is_instance_valid(h) and h != carried and (h as Carried).body != null:
				var hc := h as Carried
				var pos := hc.body.global_position
				if Vector2(pos.x - c.x, pos.z - c.z).length() < 0.30 and pos.y > c.y - 0.08 and pos.y < c.y + 0.36:
					Fire.scorch_carried(hc, 0.20 * 0.28)


func douse_at(at: Vector3, radius: float, litres: float) -> bool:
	var c := coals_world()
	if Vector2(at.x - c.x, at.z - c.z).length() > radius + 0.30 or absf(at.y - c.y) > radius + 0.34:
		return false
	if not lit:
		if fluid_litres > 0.0:
			fluid_litres = maxf(0.0, fluid_litres - litres * 1.6)
			_update_coal_colour()
		return false
	_burn_heat = maxf(0.0, _burn_heat - litres * 18.0)
	Fire.spawn_steam_burst(self, c + Vector3(0.0, 0.12, 0.0), clampf(litres * 22.0, 0.45, 1.0))
	if _burn_heat > 0.001:
		return false
	lit = false
	Fire.changed()
	_burn_heat = 0.0
	fluid_litres = 0.0
	_glow_fade = 0.0
	for fl in _flame_tongues:
		fl.visible = false
	if _crackle_loop != null:
		_crackle_loop.stop()
	_update_coal_colour()
	_refresh_room_glow(0.0)
	Fire.spawn_steam_burst(self, c + Vector3(0.0, 0.16, 0.0), 1.0)
	set_physics_process(false)
	return true


func tidy() -> void:
	lit = false
	Fire.changed()
	_burn_heat = 0.0
	fluid_litres = 0.0
	_glow_fade = 0.0
	for fl in _flame_tongues:
		fl.visible = false
	if _crackle_loop != null:
		_crackle_loop.stop()
	_update_coal_colour()
	_refresh_room_glow(0.0)
	if _fireball_pool != null and is_instance_valid(_fireball_pool):
		_fireball_pool.deactivate()
	set_physics_process(false)


# Volumetric 3D cel-shaded Mushroom-Cloud Fireball (Treehouse of Horror I, Season 2).
# Uses godot/shaders/fireball.gdshader (3D scrolling turbulent noise vertex displacement + 5-band stepped
# Simpsons cel fire-to-charcoal-soot ramp + Fresnel comic-ink rim + opaque scissor smoke dissolution, zero
# per-sphere circular outlines and zero alpha overdraw on Quest 3!) plus a 14-point 3D comic starburst
# shockwave ring, ballistic cel spark streaks, and a dynamic warm orange blast OmniLight3D.
class _MushroomFireball extends Node3D:
	var life := 3.10
	var age := 0.0
	var max_height := 3.6
	var outdoors := true

	var _stem_plumes: Array[MeshInstance3D] = []
	var _cap_plumes: Array[MeshInstance3D] = []
	var _rim_plumes: Array[MeshInstance3D] = []
	var _rim_angles: Array[float] = []
	var _stem_mat: ShaderMaterial
	var _cap_mat: ShaderMaterial
	var _rim_mat: ShaderMaterial

	var _starburst: MeshInstance3D
	var _sparks: Array[MeshInstance3D] = []
	var _spark_vels: Array[Vector3] = []
	var _blast_light: OmniLight3D
	var _prepared := false

	func prepare() -> void:
		if _prepared:
			return
		_prepared = true
		top_level = true

		var fb_shader: Shader = load("res://shaders/fireball.gdshader")
		_stem_mat = _make_fb_mat(fb_shader, 1.08, 0.34, 2.05, 2.5)
		_cap_mat = _make_fb_mat(fb_shader, 1.15, 0.40, 1.65, 2.0)
		_rim_mat = _make_fb_mat(fb_shader, 0.92, 0.38, 1.85, 2.3)

		var plume_mesh := SphereMesh.new()
		plume_mesh.radial_segments = 20
		plume_mesh.rings = 13
		plume_mesh.radius = 0.5
		plume_mesh.height = 1.0

		for _s in 5:
			var sp := MeshInstance3D.new()
			sp.set_meta("no_ink", true)
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sp.mesh = plume_mesh
			sp.material_override = _stem_mat
			add_child(sp)
			_stem_plumes.append(sp)

		for _c in 4:
			var cp := MeshInstance3D.new()
			cp.set_meta("no_ink", true)
			cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cp.mesh = plume_mesh
			cp.material_override = _cap_mat
			add_child(cp)
			_cap_plumes.append(cp)

		for i in 9:
			_rim_angles.append(TAU * float(i) / 9.0)
			var rp := MeshInstance3D.new()
			rp.set_meta("no_ink", true)
			rp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rp.mesh = plume_mesh
			rp.material_override = _rim_mat
			add_child(rp)
			_rim_plumes.append(rp)

		_build_starburst_and_sparks()

		# Dynamic shadowless warm orange explosion light (pre-allocated and hidden until ignition):
		_blast_light = OmniLight3D.new()
		_blast_light.light_color = Color(1.0, 0.50, 0.12)
		_blast_light.omni_range = 7.5
		_blast_light.omni_attenuation = 1.15
		_blast_light.shadow_enabled = false
		_blast_light.light_energy = 0.0
		_blast_light.position = Vector3(0.0, 0.75, 0.0)
		_blast_light.visible = false
		add_child(_blast_light)

		deactivate()

	func trigger(origin: Vector3, height: float, is_outdoors: bool) -> void:
		prepare()
		age = 0.0
		global_position = origin
		max_height = height
		outdoors = is_outdoors
		for k in _sparks.size():
			var ang := TAU * float(k) / float(_sparks.size()) + randf_range(-0.14, 0.14)
			var spd := randf_range(2.6, 5.2)
			var up_v := randf_range(2.4, 5.6)
			_spark_vels[k] = Vector3(cos(ang) * spd, up_v, sin(ang) * spd)
			_sparks[k].position = Vector3(cos(ang) * 0.14, 0.18, sin(ang) * 0.14)
			_sparks[k].visible = true
		visible = true
		if _blast_light != null:
			_blast_light.visible = true
		set_physics_process(true)
		_step_visuals(0.001)

	func deactivate() -> void:
		age = life
		visible = false
		if _blast_light != null:
			_blast_light.light_energy = 0.0
			_blast_light.visible = false
		set_physics_process(false)

	func _make_fb_mat(sh: Shader, heat: float, disp: float, freq: float, scroll: float) -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("heat_bias", heat)
		m.set_shader_parameter("displace_amp", disp)
		m.set_shader_parameter("noise_freq", freq)
		m.set_shader_parameter("scroll_speed", scroll)
		return m

	func _build_starburst_and_sparks() -> void:
		# 14-point jagged 3D comic-book ignition starburst flaring out from the kettle grill rim:
		_starburst = MeshInstance3D.new()
		_starburst.set_meta("no_ink", true)
		_starburst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var spikes := 14
		for i in spikes:
			var a0 := TAU * float(i) / float(spikes)
			var a1 := a0 + TAU * 0.5 / float(spikes)
			var a2 := a0 + TAU / float(spikes)
			var outer_r := 0.88 if (i % 2 == 0) else 0.62
			var lift := 0.24 if (i % 2 == 0) else 0.11
			var p_in0 := Vector3(cos(a0) * 0.20, 0.04, sin(a0) * 0.20)
			var p_in2 := Vector3(cos(a2) * 0.20, 0.04, sin(a2) * 0.20)
			var p_tip := Vector3(cos(a1) * outer_r, lift, sin(a1) * outer_r)
			var p_top := Vector3(0.0, 0.22, 0.0)
			st.add_vertex(p_top)
			st.add_vertex(p_in0)
			st.add_vertex(p_tip)
			st.add_vertex(p_top)
			st.add_vertex(p_tip)
			st.add_vertex(p_in2)
		_starburst.mesh = st.commit()
		var sb_mat := StandardMaterial3D.new()
		sb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sb_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		sb_mat.albedo_color = Color(1.0, 0.92, 0.32)
		_starburst.material_override = sb_mat
		_starburst.position = Vector3(0.0, 0.12, 0.0)
		add_child(_starburst)

		# 14 ballistic cel ember streaks shooting outward and arcing under gravity:
		var spark_box := BoxMesh.new()
		spark_box.size = Vector3(0.018, 0.018, 0.13)
		var spark_mat := StandardMaterial3D.new()
		spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		spark_mat.albedo_color = Color(1.0, 0.84, 0.18)
		for k in 14:
			var ang := TAU * float(k) / 14.0 + randf_range(-0.14, 0.14)
			var spd := randf_range(2.6, 5.2)
			var up_v := randf_range(2.4, 5.6)
			_spark_vels.append(Vector3(cos(ang) * spd, up_v, sin(ang) * spd))
			var spk := MeshInstance3D.new()
			spk.set_meta("no_ink", true)
			spk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spk.mesh = spark_box
			spk.material_override = spark_mat
			spk.position = Vector3(cos(ang) * 0.14, 0.18, sin(ang) * 0.14)
			add_child(spk)
			_sparks.append(spk)

	func _physics_process(dt: float) -> void:
		age += dt
		if age >= life:
			deactivate()
			return
		_step_visuals(dt)

	func _step_visuals(dt: float) -> void:
		var t := clampf(age / life, 0.0, 1.0)
		var rise_t := 1.0 - pow(1.0 - minf(t / 0.44, 1.0), 2.35)
		var cap_y := lerpf(0.28, max_height, rise_t)
		var spread := (1.38 if outdoors else 1.58) * smoothstep(0.01, 0.46, t)
		var dissolve_v := smoothstep(0.66, 1.0, t)

		# Update shared shader uniforms (3 materials total for the entire mushroom cloud!):
		_stem_mat.set_shader_parameter("age", age)
		_stem_mat.set_shader_parameter("soot_cooling", smoothstep(0.16, 0.78, t) * 1.15)
		_stem_mat.set_shader_parameter("dissolve", smoothstep(0.60, 0.98, t))

		_cap_mat.set_shader_parameter("age", age * 0.92)
		_cap_mat.set_shader_parameter("soot_cooling", smoothstep(0.22, 0.86, t) * 1.08)
		_cap_mat.set_shader_parameter("dissolve", dissolve_v)

		_rim_mat.set_shader_parameter("age", age * 1.12)
		_rim_mat.set_shader_parameter("soot_cooling", smoothstep(0.12, 0.72, t) * 1.24)
		_rim_mat.set_shader_parameter("dissolve", dissolve_v)

		# 1. Ignition starburst shockwave (0 .. 0.40 s):
		var sb_t := clampf(age / 0.38, 0.0, 1.0)
		_starburst.visible = sb_t < 1.0
		if _starburst.visible:
			var sb_scale := lerpf(0.35, 2.05, 1.0 - pow(1.0 - sb_t, 2.0))
			_starburst.scale = Vector3(sb_scale, lerpf(1.25, 0.18, sb_t), sb_scale)
			_starburst.rotation.y = age * 2.4
			(_starburst.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.97, 0.72).lerp(Color(1.0, 0.40, 0.06), sb_t)

		# 2. Ballistic cel ember streaks (0 .. 1.15 s):
		var spk_alive := age < 1.15
		for k in _sparks.size():
			var spk := _sparks[k]
			spk.visible = spk_alive
			if spk_alive:
				_spark_vels[k].y -= 9.8 * dt
				_spark_vels[k] *= (1.0 - 0.85 * dt)
				spk.position += _spark_vels[k] * dt
				if spk.position.y < -0.45:
					spk.visible = false
				elif _spark_vels[k].length_squared() > 0.05:
					var dir := _spark_vels[k].normalized()
					var up_ref := Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.94 else Vector3.UP
					spk.basis = Basis.looking_at(dir, up_ref)
					var shrink := clampf(1.0 - age / 1.15, 0.15, 1.0)
					spk.scale = Vector3(shrink, shrink, shrink * clampf(_spark_vels[k].length() * 0.32, 0.5, 1.8))

		# 3. Dynamic orange explosion OmniLight3D flicker & decay:
		if _blast_light != null:
			var light_fade := pow(maxf(0.0, 1.0 - t / 0.74), 1.65)
			var flicker := 0.88 + 0.12 * sin(age * 31.0) * cos(age * 19.0)
			_blast_light.light_energy = 4.0 * light_fade * flicker
			_blast_light.position.y = lerpf(0.55, minf(cap_y, 2.2), 0.55)
			_blast_light.visible = _blast_light.light_energy > 0.04

		# 4. Overlapping rising turbulent stem column erupting out of the open kettle bowl:
		var stem_top := maxf(0.32, cap_y - 0.12)
		for s in _stem_plumes.size():
			var u := float(s) / float(_stem_plumes.size() - 1)
			var by := lerpf(0.30, stem_top, u)
			# Classic mushroom hourglass waist: flared fiery base at the grill rim + flaring upper neck into the cap:
			var waist := 0.56 + 0.52 * pow(absf(u - 0.44) * 1.9, 1.4)
			var bw := waist * lerpf(0.95, 0.58, smoothstep(0.38, 0.95, t))
			var bh := maxf(0.38, (stem_top / 2.4)) * (1.05 + 0.12 * sin(age * 4.5 + float(s)))
			var sway := Vector3(sin(age * 3.8 + float(s) * 1.3), 0.0, cos(age * 3.3 + float(s) * 1.5)) * 0.07 * u
			_stem_plumes[s].position = Vector3(0.0, by, 0.0) + sway
			_stem_plumes[s].rotation = Vector3(0.0, age * (0.45 if s % 2 == 0 else -0.35) + float(s), 0.0)
			_stem_plumes[s].scale = Vector3(bw, bh, bw)

		# 5. Fused billowing mushroom dome & crown (4 overlapping rotated lobes -> non-spherical organic cap):
		var cap_w := 0.92 + 1.82 * spread
		var cap_h := 0.58 + (1.02 if outdoors else 0.52) * spread
		var cap_offsets := [
			Vector3(0.0, 0.04, 0.0),
			Vector3(0.16, 0.16, -0.10),
			Vector3(-0.15, 0.14, 0.12),
			Vector3(0.04, 0.24, 0.06),
		]
		for c_idx in _cap_plumes.size():
			var cp := _cap_plumes[c_idx]
			var off: Vector3 = cap_offsets[c_idx] * spread
			cp.position = Vector3(off.x, cap_y + off.y, off.z)
			cp.rotation = Vector3(sin(age * 1.2 + c_idx) * 0.2, age * 0.3 * (1.0 if c_idx % 2 == 0 else -1.0) + c_idx * 1.1, 0.0)
			var s_mul := 1.0 if c_idx == 0 else 0.78
			cp.scale = Vector3(cap_w * s_mul, cap_h * s_mul, cap_w * s_mul)

		# 6. Toroidal rolling rim billows (curling up the core, outward across the top, and tumbling down the rim):
		for i in _rim_plumes.size():
			var rp := _rim_plumes[i]
			var ang := _rim_angles[i] + age * (0.24 if i % 2 == 0 else -0.20)
			var vortex_phase := age * 2.35 + float(i) * 0.70
			var radial := cap_w * (0.44 + 0.13 * sin(vortex_phase))
			var ry := cap_y - cap_h * 0.10 + cos(vortex_phase) * cap_h * 0.22
			rp.position = Vector3(cos(ang) * radial, ry, sin(ang) * radial)
			rp.rotation = Vector3(vortex_phase * 0.45, -ang, 0.0)
			var rs := (0.58 + 0.74 * spread) * (0.90 + 0.14 * sin(vortex_phase * 1.2))
			rp.scale = Vector3(rs * 1.18, rs * 0.95, rs * 1.18)
