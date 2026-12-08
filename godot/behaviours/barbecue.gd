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


# Multi-stage sculpted cel-shaded Mushroom-Cloud Fireball (Treehouse of Horror I, Season 2).
class _MushroomFireball extends Node3D:
	var life := 2.85
	var age := 0.0
	var max_height := 3.6
	var outdoors := true
	var _flash_ball: MeshInstance3D
	var _stem_bulbs: Array[MeshInstance3D] = []
	var _cap_core: MeshInstance3D
	var _vortex_ring: MeshInstance3D
	var _rim_lobes: Array[MeshInstance3D] = []
	var _crown_lobes: Array[MeshInstance3D] = []
	var _lobe_angles: Array[float] = []
	var _flash_mat: StandardMaterial3D
	var _stem_mat: StandardMaterial3D
	var _cap_mat: StandardMaterial3D
	var _ring_mat: StandardMaterial3D
	var _smoke_spawn_cd := 0.0

	func start(origin: Vector3, height: float, is_outdoors: bool, ink_mat: Material) -> void:
		global_position = origin
		max_height = height
		outdoors = is_outdoors

		var sphere := SphereMesh.new()
		sphere.radial_segments = 14
		sphere.rings = 9
		sphere.radius = 0.5
		sphere.height = 1.0

		_flash_mat = _unshaded(Color(1.0, 0.96, 0.72))
		_stem_mat = _unshaded(Color(1.0, 0.62, 0.16))
		_cap_mat = _unshaded(Color(1.0, 0.44, 0.09))
		_ring_mat = _unshaded(Color(0.22, 0.19, 0.22))

		_flash_ball = _outlined_mesh(sphere, _flash_mat, ink_mat)
		add_child(_flash_ball)

		for _s in 6:
			var sb := _outlined_mesh(sphere, _stem_mat, ink_mat)
			add_child(sb)
			_stem_bulbs.append(sb)

		_cap_core = _outlined_mesh(sphere, _cap_mat, ink_mat)
		add_child(_cap_core)

		var torus := TorusMesh.new()
		torus.inner_radius = 0.34
		torus.outer_radius = 0.66
		torus.rings = 14
		torus.ring_segments = 8
		_vortex_ring = _outlined_mesh(torus, _ring_mat, ink_mat)
		add_child(_vortex_ring)

		for i in 10:
			var ang := TAU * float(i) / 10.0
			_lobe_angles.append(ang)
			var col := Color(1.0, 0.76, 0.18) if (i % 2 == 0) else Color(0.96, 0.34, 0.07)
			var lobe := _outlined_mesh(sphere, _unshaded(col), ink_mat)
			add_child(lobe)
			_rim_lobes.append(lobe)

		for j in 5:
			var ccol := Color(1.0, 0.84, 0.26) if (j % 2 == 0) else Color(1.0, 0.48, 0.10)
			var clobe := _outlined_mesh(sphere, _unshaded(ccol), ink_mat)
			add_child(clobe)
			_crown_lobes.append(clobe)

		_step_visuals(0.001)

	func _unshaded(c: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		return m

	func _outlined_mesh(m: Mesh, mat: Material, ink: Material) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		if ink != null:
			var hull := MeshInstance3D.new()
			hull.mesh = m
			hull.material_override = ink
			mi.add_child(hull)
		return mi

	func _physics_process(dt: float) -> void:
		age += dt
		if age >= life:
			queue_free()
			return
		_step_visuals(dt)

	func _step_visuals(dt: float) -> void:
		var t := clampf(age / life, 0.0, 1.0)
		var rise_t := 1.0 - pow(1.0 - minf(t / 0.42, 1.0), 2.3)
		var cap_y := lerpf(0.32, max_height, rise_t)
		var spread := (1.42 if outdoors else 1.65) * smoothstep(0.02, 0.48, t)
		var fade := 1.0 - smoothstep(0.70, 1.0, t)

		var flash_env := maxf(0.0, 1.0 - age / 0.40)
		_flash_ball.visible = flash_env > 0.02
		_flash_ball.position = Vector3(0.0, 0.30, 0.0)
		_flash_ball.scale = Vector3.ONE * lerpf(0.55, 1.75, 1.0 - flash_env) * maxf(flash_env, 0.08)

		var stem_top := maxf(0.24, cap_y - 0.18)
		_stem_mat.albedo_color = Color(1.0, 0.74, 0.22).lerp(Color(0.34, 0.26, 0.25), smoothstep(0.45, 0.92, t))
		for s in _stem_bulbs.size():
			var u := float(s) / float(_stem_bulbs.size() - 1)
			var by := lerpf(0.14, stem_top, u)
			var hourglass := 0.56 + 0.52 * pow(absf(u - 0.45) * 1.85, 1.5)
			var bw := hourglass * lerpf(0.88, 0.48, smoothstep(0.35, 0.95, t)) * fade
			var bh := (stem_top / 3.4) * (0.95 + 0.15 * sin(age * 5.0 + float(s))) * fade
			var wobble := Vector3(sin(age * 4.2 + float(s) * 1.4), 0.0, cos(age * 3.7 + float(s) * 1.2)) * 0.055 * u
			_stem_bulbs[s].position = Vector3(0.0, by, 0.0) + wobble
			_stem_bulbs[s].scale = Vector3(maxf(bw, 0.02), maxf(bh, 0.02), maxf(bw, 0.02))

		var cap_w := (0.95 + 1.85 * spread) * fade
		var cap_h := (0.52 + (0.98 if outdoors else 0.48) * spread) * fade
		_cap_core.position = Vector3(0.0, cap_y, 0.0)
		_cap_core.scale = Vector3(maxf(cap_w, 0.02), maxf(cap_h, 0.02), maxf(cap_w, 0.02))
		_cap_mat.albedo_color = Color(1.0, 0.50, 0.10).lerp(Color(0.25, 0.22, 0.24), smoothstep(0.54, 0.95, t))

		_vortex_ring.position = Vector3(0.0, maxf(0.24, cap_y - cap_h * 0.40), 0.0)
		var ring_s := (0.72 + 1.55 * spread) * fade
		_vortex_ring.scale = Vector3(maxf(ring_s, 0.02), maxf(ring_s * 0.65, 0.02), maxf(ring_s, 0.02))

		for i in _rim_lobes.size():
			var lobe := _rim_lobes[i]
			var ang := _lobe_angles[i] + age * (0.38 if i % 2 == 0 else -0.30)
			var roll := age * 3.0 + float(i) * 0.63
			var radial := cap_w * (0.48 + 0.10 * sin(roll))
			var ly := cap_y - cap_h * 0.08 + cos(roll) * cap_h * 0.20
			lobe.position = Vector3(cos(ang) * radial, ly, sin(ang) * radial)
			var ls := (0.50 + 0.68 * spread) * (0.86 + 0.16 * sin(roll * 1.3)) * fade
			lobe.scale = Vector3(maxf(ls * 1.12, 0.02), maxf(ls * 0.92, 0.02), maxf(ls * 1.12, 0.02))
			var lm := lobe.material_override as StandardMaterial3D
			var base_c := Color(1.0, 0.78, 0.20) if (i % 2 == 0) else Color(0.96, 0.33, 0.07)
			lm.albedo_color = base_c.lerp(Color(0.26, 0.24, 0.27), smoothstep(0.50, 0.92, t))

		for j in _crown_lobes.size():
			var cl := _crown_lobes[j]
			var cang := TAU * float(j) / float(_crown_lobes.size()) - age * 0.25
			var crad := cap_w * 0.26
			cl.position = Vector3(cos(cang) * crad, cap_y + cap_h * 0.34 + 0.05 * sin(age * 3.5 + j), sin(cang) * crad)
			var cs := (0.48 + 0.64 * spread) * fade
			cl.scale = Vector3(maxf(cs * 1.15, 0.02), maxf(cs * 0.88, 0.02), maxf(cs * 1.15, 0.02))
			var clm := cl.material_override as StandardMaterial3D
			var cbase := Color(1.0, 0.85, 0.26) if (j % 2 == 0) else Color(1.0, 0.48, 0.10)
			clm.albedo_color = cbase.lerp(Color(0.28, 0.25, 0.28), smoothstep(0.54, 0.94, t))

		_smoke_spawn_cd -= dt
		if t > 0.25 and _smoke_spawn_cd <= 0.0 and get_parent() != null:
			_smoke_spawn_cd = 0.09
			var sang := randf() * TAU
			var sr := cap_w * randf_range(0.25, 0.65)
			Fire.spawn_puff(get_parent(), global_position + Vector3(cos(sang) * sr, cap_y + randf_range(-0.15, 0.25), sin(sang) * sr),
				Color(0.27, 0.25, 0.29), randf_range(0.16, 0.30), 0.72, 1.45, true)
