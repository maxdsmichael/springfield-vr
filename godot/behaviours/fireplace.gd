# Behaviour "fireplace": living-room hearth logs, warm room glow, and ember-spark poker interaction.
# Attached to `fireplace tools` in `living-room/spec.json` so `fireplace` keeps `mantel_clock`.
#
# - Places 3 split oak logs on iron andirons inside the living-room fireplace firebox.
# - Applying the lighter to fueled logs ignites
#   dancing cel-shaded hearth flames, loops `fire_crackle`, and bathes the living room in warm amber
#   firelight (`house.set_glow(room, "fireplace", ...)`).
# - Poking the burning logs with the loose `poker` iron showers bright orange ember sparks with a crisp
#   TruTouch iron-on-charcoal scrape!
# - Singes hands held in the flames and scorches flammable props tossed into the hearth.
extends Node3D

const COALS_FROM_TOOLS := Vector3(0.08, 0.11, 1.0)   # fallback relative to fixed tool stand if fireplace mesh absent
const IGNITION_FUEL := 0.01

var app: Node
var prop: Node3D
var room: Node3D
var poker: Carried
var lit := false
var fluid_litres := 0.0

var _hearth_root: Node3D
var _log_mat: StandardMaterial3D
var _ember_mat: StandardMaterial3D
var _flames: Array[MeshInstance3D] = []
var _fire_light: OmniLight3D
var _crackle: AudioStreamPlayer3D
var _flicker_t := 0.0
var _smoke_cd := 0.0
var _poke_cd := 0.0
var _burn_heat := 0.0


func setup(p: Node3D, main: Node) -> void:
	app = main
	prop = p
	room = get_meta("room") if has_meta("room") else p.get_parent()
	add_to_group(Fire.GROUP)

	var poker_mesh := room.find_child("poker", true, false) if room != null else null
	if poker_mesh != null:
		for h in get_tree().get_nodes_in_group(Holdable.GROUP):
			if h is Carried and (h as Carried).looks == poker_mesh:
				poker = h as Carried
				break

	var fp_mi := room.find_child("fireplace", true, false) as MeshInstance3D if room != null else null
	var has_builtin_logs := false
	if fp_mi != null and fp_mi.mesh != null:
		has_builtin_logs = _apply_cel_brick_shader(fp_mi)

	_build_hearth_logs(fp_mi, has_builtin_logs)

	_crackle = AudioStreamPlayer3D.new()
	_crackle.stream = Sounds.looping("fire_crackle")
	_crackle.unit_size = 1.5
	_crackle.max_distance = 9.0
	_crackle.volume_db = -6.0
	_hearth_root.add_child(_crackle)

	_fire_light = OmniLight3D.new()
	_fire_light.name = "HearthFireLight"
	_fire_light.shadow_enabled = false
	_fire_light.light_color = Color(1.0, 0.54, 0.16)
	_fire_light.omni_range = 4.2
	_fire_light.omni_attenuation = 1.4
	_fire_light.light_energy = 0.0
	_fire_light.visible = false
	_hearth_root.add_child(_fire_light)
	_fire_light.position = Vector3(0.06, 0.13, 0.0)

	set_physics_process(true)


func _apply_cel_brick_shader(fp_mi: MeshInstance3D) -> bool:
	var src := fp_mi.mesh
	var new_mesh := ArrayMesh.new()
	var mats: Array[Material] = []
	var brick_verts := PackedVector3Array()
	var brick_norms := PackedVector3Array()
	var builtin_tris := 0

	for s in src.get_surface_count():
		var arr := src.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if v.is_empty():
			continue
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var keep_v := PackedVector3Array()
		var keep_n := PackedVector3Array()
		var keep_uv := PackedVector2Array()
		var tri_count := idx.size() / 3 if not idx.is_empty() else v.size() / 3
		for t in tri_count:
			var i0 := idx[t * 3] if not idx.is_empty() else t * 3
			var i1 := idx[t * 3 + 1] if not idx.is_empty() else t * 3 + 1
			var i2 := idx[t * 3 + 2] if not idx.is_empty() else t * 3 + 2
			var v0 := v[i0]
			var v1 := v[i1]
			var v2 := v[i2]
			var c := (v0 + v1 + v2) / 3.0
			if c.y >= 0.16 and c.y <= 0.44 and c.x >= -0.24 and c.x <= -0.04 and absf(c.z) < 0.24:
				builtin_tris += 1
			var is_brick := c.y >= 0.033 and c.y <= 0.75 and not (c.x < -0.055 and absf(c.z) < 0.325)
			if is_brick:
				brick_verts.append_array([v0, v1, v2])
				brick_norms.append_array([
					n[i0] if i0 < n.size() else Vector3.RIGHT,
					n[i1] if i1 < n.size() else Vector3.RIGHT,
					n[i2] if i2 < n.size() else Vector3.RIGHT,
				])
			else:
				keep_v.append_array([v0, v1, v2])
				keep_n.append_array([
					n[i0] if i0 < n.size() else Vector3.UP,
					n[i1] if i1 < n.size() else Vector3.UP,
					n[i2] if i2 < n.size() else Vector3.UP,
				])
				if not uv.is_empty():
					keep_uv.append_array([uv[i0], uv[i1], uv[i2]])
		if not keep_v.is_empty():
			var out_arr := []
			out_arr.resize(Mesh.ARRAY_MAX)
			out_arr[Mesh.ARRAY_VERTEX] = keep_v
			out_arr[Mesh.ARRAY_NORMAL] = keep_n
			if not keep_uv.is_empty():
				out_arr[Mesh.ARRAY_TEX_UV] = keep_uv
			new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arr)
			var m := fp_mi.get_surface_override_material(s)
			if m == null:
				m = src.surface_get_material(s)
			mats.append(m)

	if not brick_verts.is_empty():
		var b_arr := []
		b_arr.resize(Mesh.ARRAY_MAX)
		b_arr[Mesh.ARRAY_VERTEX] = brick_verts
		b_arr[Mesh.ARRAY_NORMAL] = brick_norms
		new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b_arr)
		var brick_mat := ShaderMaterial.new()
		brick_mat.shader = preload("res://shaders/fireplace_brick.gdshader")
		brick_mat.set_shader_parameter("tint", Color.WHITE)
		mats.append(brick_mat)

	if new_mesh.get_surface_count() > 0:
		fp_mi.mesh = new_mesh
		for s in mats.size():
			fp_mi.set_surface_override_material(s, mats[s])
	return builtin_tris >= 12


func _build_hearth_logs(fp_mi: MeshInstance3D, has_builtin_logs: bool) -> void:
	_hearth_root = Node3D.new()
	_hearth_root.name = "HearthLogs"
	prop.add_child(_hearth_root)
	if fp_mi != null:
		_hearth_root.global_position = fp_mi.to_global(Vector3(-0.15, 0.22, 0.0))
	else:
		_hearth_root.position = COALS_FROM_TOOLS

	_ember_mat = StandardMaterial3D.new()
	_ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ember_mat.albedo_color = Color(0.18, 0.14, 0.12)

	var ember_mi := MeshInstance3D.new()
	ember_mi.set_meta("no_ink", true)
	ember_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ember_bm := BoxMesh.new()
	ember_bm.size = Vector3(0.14, 0.032, 0.30)
	ember_mi.mesh = ember_bm
	ember_mi.material_override = _ember_mat
	ember_mi.position = Vector3(0.0, -0.02, 0.0)
	_hearth_root.add_child(ember_mi)

	if not has_builtin_logs:
		_log_mat = StandardMaterial3D.new()
		_log_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_log_mat.albedo_color = Color(0.40, 0.24, 0.13)

		var log_cyl := CylinderMesh.new()
		log_cyl.top_radius = 0.044
		log_cyl.bottom_radius = 0.048
		log_cyl.height = 0.44
		log_cyl.radial_segments = 9

		var poses := [
			Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, 0.10), Vector3(-0.04, 0.04, 0.0)),
			Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, -0.12), Vector3(0.06, 0.04, 0.01)),
			Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.FORWARD, 0.08), Vector3(0.01, 0.105, 0.0)),
		]
		for tr in poses:
			var lg := MeshInstance3D.new()
			lg.mesh = log_cyl
			lg.material_override = _log_mat
			lg.transform = tr
			_hearth_root.add_child(lg)

	var flame_mesh := FluidTrail._build_flame_tongue_mesh()
	for i in 5:
		var fl := MeshInstance3D.new()
		fl.set_meta("no_ink", true)
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fl.mesh = flame_mesh
		fl.position = Vector3(randf_range(-0.03, 0.04), 0.035, -0.14 + float(i) * 0.07)
		fl.rotation.y = float(i) * 0.72
		fl.visible = false
		_hearth_root.add_child(fl)
		_flames.append(fl)


func coals_world() -> Vector3:
	return _hearth_root.global_position if _hearth_root != null else global_position


func flame_points() -> Array[Vector3]:
	if not lit:
		return []
	var c := coals_world()
	return [c + Vector3(0.0, 0.12, -0.10), c + Vector3(0.0, 0.14, 0.0), c + Vector3(0.0, 0.12, 0.10)]


func add_lighter_fluid(amount: float) -> void:
	fluid_litres = clampf(fluid_litres + amount, 0.0, 0.40)
	Fire.changed()   # soaked: water can dry it now
	if lit:
		Sounds.play("fluid_ignite", coals_world(), -1.0, randf_range(0.95, 1.06))
		Sounds.play("fireball_boom", coals_world(), -15.5, 1.72)
		Fire.spawn_puff(self, coals_world() + Vector3(0.04, 0.18, 0.0), Color(1.0, 0.58, 0.12), 0.14, 0.85, 0.55, true)
		fluid_litres = 0.0


func ignite() -> void:
	if lit or fluid_litres < IGNITION_FUEL:
		return
	lit = true
	Fire.changed()
	_burn_heat = 1.0
	fluid_litres = 0.0
	for fl in _flames:
		fl.visible = true
	if _fire_light != null:
		_fire_light.visible = true
	Sounds.play("fluid_ignite", coals_world(), -1.0, randf_range(0.95, 1.04))
	Sounds.play("fireball_boom", coals_world(), -14.5, 1.62)
	if not _crackle.playing:
		_crackle.play()
	_sync_room_glow(true)


func _sync_room_glow(active: bool) -> void:
	if app != null and "house" in app and app.house != null and room != null:
		app.house.set_glow(room, "fireplace", Color(0.18, 0.08, 0.02) if active else Color.BLACK)


func _physics_process(dt: float) -> void:
	var c := coals_world()
	if not lit:
		if fluid_litres >= IGNITION_FUEL:
			if Fire.any_flame_near(get_tree(), c + Vector3(0.02, 0.10, 0.0), 0.25, self, &"hearth_lighters"):
				ignite()
		return

	_flicker_t += dt * 7.0
	var ember_pulse := 0.5 + 0.5 * sin(_flicker_t * 2.1)
	if _ember_mat != null:
		_ember_mat.albedo_color = Color(0.55, 0.20, 0.05).lerp(Color(1.0, 0.52, 0.12), ember_pulse)
	if _log_mat != null:
		_log_mat.albedo_color = Color(0.36, 0.18, 0.09).lerp(Color(0.68, 0.25, 0.08), ember_pulse)
	for i in _flames.size():
		var fl := _flames[i]
		fl.scale = Vector3(1.1, (0.95 + 0.36 * sin(_flicker_t * 2.4 + float(i) * 1.4)) * clampf(_burn_heat, 0.25, 1.05), 1.1)
	if _fire_light != null:
		var night_boost := 1.55 if (app != null and "house" in app and app.house != null and app.house.time_of_day in ["night", "twilight"]) else 1.0
		_fire_light.light_energy = (0.90 + 0.24 * sin(_flicker_t * 2.7)) * clampf(_burn_heat, 0.3, 1.0) * night_boost

	_smoke_cd -= dt
	if _smoke_cd <= 0.0:
		_smoke_cd = 0.55
		# Up the chimney (mostly stays inside firebox):
		Fire.spawn_puff(self, c + Vector3(0.0, 0.26, randf_range(-0.08, 0.08)), Color(0.98, 0.52, 0.14), 0.022, 0.55, 0.45, false)

	# Poking the burning logs with the fireplace iron poker showers bright ember sparks!
	_poke_cd = maxf(0.0, _poke_cd - dt)
	if poker != null and poker.body != null and _poke_cd <= 0.0:
		var tip := poker.body.global_position
		if tip.distance_to(c + Vector3(0.0, 0.08, 0.0)) < 0.34 and poker.body.linear_velocity.length() > 0.35:
			_poke_cd = 0.22
			Sounds.play("stove_ignite", c, -8.0, 1.35)
			for k in 5:
				Fire.spawn_puff(self, c + Vector3(randf_range(0.0, 0.14), randf_range(0.08, 0.22), randf_range(-0.14, 0.14)),
					Color(1.0, 0.68, 0.16), 0.016, 0.85, 0.42, false)
			if poker.holder != null:
				Haptics.clack(poker.holder, 0.48)

	if app != null and "player" in app and app.player != null:
		for hand: XRController3D in app.player.hands:
			if hand != null and (hand.global_transform * Hands.GRIP).distance_to(c + Vector3(0.04, 0.12, 0.0)) < 0.22:
				app.player.singe_hand(hand, dt, 1.0)


func douse_at(at: Vector3, radius: float, litres: float) -> bool:
	var c := coals_world()
	if Vector2(at.x - c.x, at.z - c.z).length() > radius + 0.28 or absf(at.y - c.y) > radius + 0.32:
		return false
	if not lit:
		fluid_litres = maxf(0.0, fluid_litres - litres * 1.6)
		return false
	_burn_heat = maxf(0.0, _burn_heat - litres * 18.0)
	Fire.spawn_steam_burst(self, c + Vector3(0.04, 0.14, 0.0), clampf(litres * 22.0, 0.45, 1.0))
	if _burn_heat > 0.001:
		return false
	lit = false
	Fire.changed()
	_burn_heat = 0.0
	fluid_litres = 0.0
	for fl in _flames:
		fl.visible = false
	if _fire_light != null:
		_fire_light.visible = false
	if _crackle != null:
		_crackle.stop()
	if _ember_mat != null:
		_ember_mat.albedo_color = Color(0.18, 0.14, 0.12)
	if _log_mat != null:
		_log_mat.albedo_color = Color(0.24, 0.16, 0.10)
	_sync_room_glow(false)
	Fire.spawn_steam_burst(self, c + Vector3(0.04, 0.18, 0.0), 0.95)
	return true


func tidy() -> void:
	lit = false
	Fire.changed()
	_burn_heat = 0.0
	fluid_litres = 0.0
	for fl in _flames:
		fl.visible = false
	if _fire_light != null:
		_fire_light.visible = false
	if _crackle != null:
		_crackle.stop()
	if _ember_mat != null:
		_ember_mat.albedo_color = Color(0.18, 0.14, 0.12)
	if _log_mat != null:
		_log_mat.albedo_color = Color(0.40, 0.24, 0.13)
	_sync_room_glow(false)
