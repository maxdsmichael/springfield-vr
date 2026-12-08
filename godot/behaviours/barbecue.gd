# Behaviour "barbecue": Homer's open-bowl kettle charcoal grill (Treehouse of Horror I, S02E03!).
#
# - Inside the physically hollow kettle bowl sits a bed of sculpted cel-shaded charcoal briquettes.
#   Tossing props (or a latched lit grill lighter, or wood/paper) into the grill drops them right onto
#   the coals—zero invisible drumhead collider!
# - Squirting `lighter_fluid` onto the coals wets and glosses the briquettes:
#   * Light squirt (< 0.18 L) + flame (`grill_lighter`, lit candlestick, etc.) -> normal grill whoosh
#     into glowing red-orange coals and steady cooking flames (`fire_crackle`), scorching props tossed
#     inside, boiling a water-filled saucepan, and singeing hands held over the grate.
#   * Homer soak (>= 0.18 L) + flame -> THE GIANT TREEHOUSE OF HORROR I MUSHROOM-CLOUD FIREBALL!
#     Deep bass `fireball_boom` shockwave (NO shrill smoke alarm!), strong 130 Hz controller blast
#     haptics, gentle radial prop impulse, nuclear-orange night-sky flash (`house.flash_sky`), and a
#     towering 3.8 m cel-outlined rolling mushroom cloud outdoors / when the garage door is open (or a
#     ceiling-hugging rolling fireball + warm orange garage flash if set off with the door shut).
extends Node3D

const COALS_LOCAL := Vector3(0.059, 0.562, 0.168)
const FIREBALL_THRESHOLD := 0.18   # litres of lighter fluid needed for the giant Homer mushroom cloud
const MAX_SOAK := 0.65

var app: Node
var prop: MeshInstance3D
var carried: Carried
var fluid_litres := 0.0
var lit := false
var fireball_count := 0

var _coals_root: Node3D
var _coal_mat: StandardMaterial3D
var _flame_tongues: Array[MeshInstance3D] = []
var _crackle_loop: AudioStreamPlayer3D
var _flicker_t := 0.0
var _smoke_cd := 0.0
var _vapour_cd := 0.0
var _glow_fade := 0.0


func setup(p: Node3D, main: Node) -> void:
	app = main
	prop = p as MeshInstance3D
	add_to_group(Fire.GROUP)

	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Carried and (h as Carried).looks == prop:
			carried = h as Carried
			break

	_build_charcoal_bed()

	_crackle_loop = AudioStreamPlayer3D.new()
	_crackle_loop.stream = Sounds.stream("fire_crackle")
	_crackle_loop.unit_size = 1.4
	_crackle_loop.max_distance = 10.0
	_crackle_loop.volume_db = -5.0
	add_child(_crackle_loop)
	_crackle_loop.finished.connect(func(): if lit: _crackle_loop.play())

	set_physics_process(false)


func _build_charcoal_bed() -> void:
	_coals_root = Node3D.new()
	_coals_root.name = "CharcoalBed"
	prop.add_child(_coals_root)
	_coals_root.position = COALS_LOCAL

	_coal_mat = StandardMaterial3D.new()
	_coal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_coal_mat.albedo_color = Color(0.18, 0.17, 0.19)

	# Dark ash grate disc + 14 cel briquettes:
	var ash := MeshInstance3D.new()
	var ash_cyl := CylinderMesh.new()
	ash_cyl.top_radius = 0.27
	ash_cyl.bottom_radius = 0.25
	ash_cyl.height = 0.018
	ash_cyl.radial_segments = 14
	ash.mesh = ash_cyl
	var ash_mat := StandardMaterial3D.new()
	ash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ash_mat.albedo_color = Color(0.13, 0.12, 0.14)
	ash.material_override = ash_mat
	_coals_root.add_child(ash)

	var briq_mesh := BoxMesh.new()
	briq_mesh.size = Vector3(0.062, 0.032, 0.056)
	var offsets := [
		Vector3(0.00, 0.018, 0.00),
		Vector3(0.08, 0.016, 0.02), Vector3(-0.08, 0.017, -0.02),
		Vector3(0.02, 0.016, 0.09), Vector3(-0.03, 0.017, -0.09),
		Vector3(0.14, 0.014, -0.07), Vector3(-0.14, 0.014, 0.07),
		Vector3(0.13, 0.014, 0.10), Vector3(-0.12, 0.015, -0.11),
		Vector3(0.05, 0.030, -0.04), Vector3(-0.05, 0.029, 0.04),
		Vector3(0.18, 0.012, 0.01), Vector3(-0.18, 0.012, -0.01),
		Vector3(0.00, 0.013, 0.17),
	]
	for i in offsets.size():
		var b := MeshInstance3D.new()
		b.mesh = briq_mesh
		b.material_override = _coal_mat
		b.position = offsets[i]
		b.rotation = Vector3(sin(float(i) * 1.7) * 0.18, float(i) * 0.65, cos(float(i) * 1.3) * 0.16)
		_coals_root.add_child(b)

	# 6 cel cooking flame tongues (hidden until lit):
	var cone := CylinderMesh.new()
	cone.top_radius = 0.004
	cone.bottom_radius = 0.042
	cone.height = 0.16
	cone.radial_segments = 7
	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.albedo_color = Color(1.0, 0.56, 0.12)
	for i in 6:
		var ang := TAU * float(i) / 6.0
		var r := 0.09 if i < 5 else 0.0
		var fl := MeshInstance3D.new()
		fl.mesh = cone
		fl.material_override = flame_mat
		fl.position = Vector3(cos(ang) * r, 0.08, sin(ang) * r)
		fl.visible = false
		_coals_root.add_child(fl)
		_flame_tongues.append(fl)


func coals_world() -> Vector3:
	return prop.to_global(COALS_LOCAL) if prop != null else global_position


func flame_points() -> Array[Vector3]:
	if not lit:
		return []
	var c := coals_world()
	return [c + Vector3(0.0, 0.06, 0.0), c + Vector3(0.10, 0.08, 0.0), c + Vector3(-0.10, 0.08, 0.0)]


func add_lighter_fluid(amount: float) -> void:
	if amount <= 0.0:
		return
	fluid_litres = clampf(fluid_litres + amount, 0.0, MAX_SOAK)
	if lit:
		# Squirting lighter fluid onto ALREADY burning coals flares immediately!
		if fluid_litres >= FIREBALL_THRESHOLD:
			ignite()
		else:
			fluid_litres = maxf(0.0, fluid_litres - amount * 0.8)
			Sounds.play("stove_ignite", coals_world(), -3.0, 0.92)
			Fire.spawn_puff(self, coals_world() + Vector3(0.0, 0.14, 0.0), Color(1.0, 0.58, 0.12), 0.16, 1.05, 0.65, true)
	else:
		_update_coal_colour()
		set_physics_process(true)


func _update_coal_colour() -> void:
	if _coal_mat == null:
		return
	if lit:
		var pulse := 0.5 + 0.5 * sin(_flicker_t * 3.1)
		_coal_mat.albedo_color = Color(0.74, 0.20, 0.06).lerp(Color(1.0, 0.44, 0.10), pulse)
	else:
		var wet := clampf(fluid_litres / FIREBALL_THRESHOLD, 0.0, 1.0)
		_coal_mat.albedo_color = Color(0.18, 0.17, 0.19).lerp(Color(0.07, 0.08, 0.10), wet)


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
		fluid_litres = 0.0
		Sounds.play("stove_ignite", c, -2.5, 0.88)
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

	# Deep bass explosion + turbulent roar (strictly zero smoke alarm!):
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

	# Spawn the sculpted multi-layered cel-shaded Mushroom-Cloud Fireball!
	var cloud := _MushroomFireball.new()
	var house_node := get_tree().root.find_child("House", true, false)
	var ink_mat: Material = house_node.ink_material if house_node and "ink_material" in house_node else null
	add_child(cloud)
	cloud.start(origin, max_h * minf(scale_boost, 1.15), outdoors, ink_mat)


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
		var s := 0.85 + 0.30 * sin(_flicker_t * 2.2 + float(i) * 1.3)
		fl.scale = Vector3(0.9 + 0.15 * cos(_flicker_t + i), s, 0.9 + 0.15 * sin(_flicker_t + i))

	if _glow_fade > 0.0:
		_glow_fade = maxf(0.0, _glow_fade - dt * 0.72)
		_refresh_room_glow(_glow_fade)

	_smoke_cd -= dt
	if _smoke_cd <= 0.0:
		_smoke_cd = 0.34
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
	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Carried and h != carried and (h as Carried).body != null:
			var hc := h as Carried
			var pos := hc.body.global_position
			if Vector2(pos.x - c.x, pos.z - c.z).length() < 0.30 and pos.y > c.y - 0.08 and pos.y < c.y + 0.36:
				for k_name: String in Fire.FLAMMABLE_KINDS:
					if Matter.KINDS.has(k_name) and hc.kind == Matter.KINDS[k_name]:
						Fire.scorch_carried(hc, dt * 0.28)
						break


func tidy() -> void:
	lit = false
	fluid_litres = 0.0
	_glow_fade = 0.0
	for fl in _flame_tongues:
		fl.visible = false
	if _crackle_loop != null:
		_crackle_loop.stop()
	_update_coal_colour()
	_refresh_room_glow(0.0)
	for child in get_children():
		if child is _MushroomFireball:
			child.queue_free()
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

	func start(origin: Vector3, height: float, is_outdoors: bool, _ink_mat: Material) -> void:
		global_position = origin
		max_height = height
		outdoors = is_outdoors

		var fb_shader: Shader = load("res://shaders/fireball.gdshader")
		_stem_mat = _make_fb_mat(fb_shader, 1.08, 0.34, 2.05, 2.5)
		_cap_mat = _make_fb_mat(fb_shader, 1.15, 0.40, 1.65, 2.0)
		_rim_mat = _make_fb_mat(fb_shader, 0.92, 0.38, 1.85, 2.3)

		# Medium-tessellation organic base mesh (NO per-mesh circular hull outlines — overlapping lobes
		# fuse seamlessly in depth buffer into one billowing cauliflower mushroom cloud!):
		var plume_mesh := SphereMesh.new()
		plume_mesh.radial_segments = 20
		plume_mesh.rings = 13
		plume_mesh.radius = 0.5
		plume_mesh.height = 1.0

		for _s in 5:
			var sp := MeshInstance3D.new()
			sp.mesh = plume_mesh
			sp.material_override = _stem_mat
			add_child(sp)
			_stem_plumes.append(sp)

		for _c in 4:
			var cp := MeshInstance3D.new()
			cp.mesh = plume_mesh
			cp.material_override = _cap_mat
			add_child(cp)
			_cap_plumes.append(cp)

		for i in 9:
			_rim_angles.append(TAU * float(i) / 9.0)
			var rp := MeshInstance3D.new()
			rp.mesh = plume_mesh
			rp.material_override = _rim_mat
			add_child(rp)
			_rim_plumes.append(rp)

		_build_starburst_and_sparks()

		# Dynamic shadowless warm orange explosion light (zero shadow-map pass, < 0.05 ms on Quest 3):
		_blast_light = OmniLight3D.new()
		_blast_light.light_color = Color(1.0, 0.50, 0.12)
		_blast_light.omni_range = 7.5
		_blast_light.omni_attenuation = 1.15
		_blast_light.shadow_enabled = false
		_blast_light.light_energy = 3.8
		_blast_light.position = Vector3(0.0, 0.75, 0.0)
		add_child(_blast_light)

		_step_visuals(0.001)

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
			spk.mesh = spark_box
			spk.material_override = spark_mat
			spk.position = Vector3(cos(ang) * 0.14, 0.18, sin(ang) * 0.14)
			add_child(spk)
			_sparks.append(spk)

	func _physics_process(dt: float) -> void:
		age += dt
		if age >= life:
			queue_free()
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
