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
# - With the player's own episodes, somebody sings before each new fire (clips/living-room/hearth,
#   docs/audio-and-clips.md) until it is doused.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
const SINGS_AFTER := 4.0                    # seconds: once the fire has caught
const SINGER := Vector3(0.45, 0.55, 0.0)    # from the logs, out into the room: he sits before the hearth
const COALS_FROM_TOOLS := Vector3(0.08, 0.11, 1.0)   # fallback relative to fixed tool stand if fireplace mesh absent
const IGNITION_FUEL := 0.01
# The coals: one mesh, one draw, on the firebox floor (measured 7.1 cm below the logs' root). Its shader
# flickers by itself; the script sets only its `heat` when the fire lights, dies down or goes out.
const EMBER_SHADER := preload("res://shaders/hearth_embers.gdshader")
const EMBER_FLOOR := -0.068
const EMBER_BED := Vector2(0.075, 0.19)   # half its depth (x) and half its width (z): under the logs, behind the andirons' legs

var app: Node
var prop: Node3D
var room: Node3D
var poker: Carried
var lit := false
var fluid_litres := 0.0

var _hearth_root: Node3D
var _log_mat: StandardMaterial3D
var _ember_mat: ShaderMaterial
var _flames: Array[MeshInstance3D] = []
var _fire_light: OmniLight3D
var singer: ShowVoice
var _crackle: AudioStreamPlayer3D
var _flicker_t := 0.0
var _smoke_cd := 0.0
var _cook_cd := 0.0
var _poke_cd := 0.0
var _burn_heat := 0.0
var _seen: Array[MeshInstance3D] = []   # the coals, and logs it made itself: drawn with no shape for the physics (fluid_hit)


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
	_crackle.max_distance = 6.0
	_crackle.volume_db = -10.5
	_hearth_root.add_child(_crackle)
	singer = ShowVoice.on(_hearth_root, "living-room/hearth", SINGER)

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
	if Settings.pc_detail:
		load("res://lib/pc_shapes/fires.gd").hearth_flames(_flames, _fire_light)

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
		Stuff.whole(fp_mi, "painted_wood/z")
	return builtin_tris >= 12


func _build_hearth_logs(fp_mi: MeshInstance3D, has_builtin_logs: bool) -> void:
	_hearth_root = Node3D.new()
	_hearth_root.name = "HearthLogs"
	prop.add_child(_hearth_root)
	if fp_mi != null:
		_hearth_root.global_position = fp_mi.to_global(Vector3(-0.15, 0.22, 0.0))
	else:
		_hearth_root.position = COALS_FROM_TOOLS

	_ember_mat = ShaderMaterial.new()
	_ember_mat.shader = EMBER_SHADER
	var ember_mi := MeshInstance3D.new()
	ember_mi.name = "Embers"
	ember_mi.set_meta("no_ink", true)   # dozens of little lumps: outlines would be noise, and two more draws
	ember_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ember_mi.mesh = _ember_bed_mesh()
	ember_mi.material_override = _ember_mat
	ember_mi.position = Vector3(-0.03, EMBER_FLOOR, 0.0)
	_hearth_root.add_child(ember_mi)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/fires.gd").embers(ember_mi, _ember_mat, EMBER_BED)
	_seen.append(ember_mi)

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
			_seen.append(lg)

	for mi in _seen:
		mi.mesh.generate_triangle_mesh()   # made now, at load, not the first time lighter fluid comes near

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


# A ragged ash bed with a heap of chunky faceted lumps on it, all one mesh, made once. UV.x is each lump's
# own number (the bed is 2) and UV.y how near the bed's middle it is: the shader reads both
# (shaders/hearth_embers.gdshader).
# Faces are flat (each triangle its own normal), so the lumps read as chunky cut facets in flat cartoon colours.
func _ember_bed_mesh() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7   # the same heap every time
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var tri := func(a: Vector3, b: Vector3, c: Vector3, out_from: Vector3, uv: Vector2) -> void:
		var n := (b - a).cross(c - a).normalized()
		if n.dot((a + b + c) / 3.0 - out_from) < 0.0:
			n = -n
		verts.append_array([a, b, c])
		norms.append_array([n, n, n])
		uvs.append_array([uv, uv, uv])

	# The bed: a fan whose rim wanders in and out, lying just on the floor.
	var rim := 20
	var rim_pts: Array[Vector3] = []
	for i in rim:
		var a := TAU * float(i) / rim
		var r := rng.randf_range(0.82, 1.08)
		rim_pts.append(Vector3(cos(a) * EMBER_BED.x * r, 0.002, sin(a) * EMBER_BED.y * r))
	for i in rim:
		var a := rim_pts[i]
		var b := rim_pts[(i + 1) % rim]
		var mid := Vector3(0.0, 0.004, 0.0)
		verts.append_array([mid, a, b])
		norms.append_array([Vector3.UP, Vector3.UP, Vector3.UP])
		uvs.append_array([Vector2(2.0, 1.0), Vector2(2.0, 0.0), Vector2(2.0, 0.0)])

	# The lumps: bigger and taller in the middle, smaller toward the rim.
	for k in 18:
		var p := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
		while p.length() > 0.8:
			p = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
		var inner := 1.0 - p.length()
		var at := Vector3(p.x * EMBER_BED.x, 0.0, p.y * EMBER_BED.y)
		var s := lerpf(0.018, 0.034, inner) * rng.randf_range(0.8, 1.2)
		var h := s * rng.randf_range(0.7, 1.05)
		var uv := Vector2(rng.randf(), inner)
		var top := at + Vector3(rng.randf_range(-0.3, 0.3) * s, h, rng.randf_range(-0.3, 0.3) * s)
		var mid_ring: Array[Vector3] = []
		var foot_ring: Array[Vector3] = []
		var a0 := rng.randf() * TAU
		for i in 5:
			var a := a0 + TAU * (float(i) + rng.randf_range(-0.2, 0.2)) / 5.0
			var r := s * rng.randf_range(0.75, 1.1)
			mid_ring.append(at + Vector3(cos(a) * r, h * 0.4, sin(a) * r))
			foot_ring.append(at + Vector3(cos(a) * r * 1.12, 0.0, sin(a) * r * 1.12))
		var centre := at + Vector3(0.0, h * 0.35, 0.0)
		for i in 5:
			var j := (i + 1) % 5
			tri.call(top, mid_ring[i], mid_ring[j], centre, uv)
			tri.call(mid_ring[i], foot_ring[i], foot_ring[j], centre, uv)
			tri.call(mid_ring[i], foot_ring[j], mid_ring[j], centre, uv)

	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


# The coals follow the fire: bright while it burns, dimmer as water dies it down, grey ash once it is out.
func _sync_embers() -> void:
	if _ember_mat != null:
		_ember_mat.set_shader_parameter("heat", clampf(_burn_heat, 0.0, 1.0) if lit else 0.0)


func coals_world() -> Vector3:
	return _hearth_root.global_position if _hearth_root != null else global_position


# Where a stream from `from` to `to` first meets the coals under the logs, or logs this made itself
# (Fire.seen_hit). The fireplace's own logs have their exact shape for the physics; these have none.
func fluid_hit(from: Vector3, to: Vector3) -> Dictionary:
	return Fire.seen_hit(_seen, from, to)


func flame_points() -> Array[Vector3]:
	if not lit:
		return []
	var c := coals_world()
	return [c + Vector3(0.0, 0.12, -0.10), c + Vector3(0.0, 0.14, 0.0), c + Vector3(0.0, 0.12, 0.10)]


# Snow left when the flame dies runs off the rounded logs. Start the drop
# just past the edge of the coal bed, over the stone hearth below it.
func melt_runoff(at: Vector3) -> Vector3:
	var c := coals_world()
	return Vector3(c.x + EMBER_BED.x + .06, c.y + EMBER_FLOOR, at.z)


func add_lighter_fluid(amount: float) -> void:
	fluid_litres = clampf(fluid_litres + amount, 0.0, 0.40)
	Fire.changed()   # soaked: water can dry it now
	if lit:
		Sounds.play("fluid_ignite", coals_world(), -1.0, randf_range(0.95, 1.06))
		Sounds.play("fireball_boom", coals_world(), -15.5, 1.72)
		Fire.spawn_puff(self, coals_world() + Vector3(0.04, 0.18, 0.0), Color(1.0, 0.58, 0.12), 0.14, 0.85, 0.55, true)
		fluid_litres = 0.0


# Burning fluid that reaches the logs (a trail, a lit stream) lights them with any fluid on them. A
# lighter's little flame needs IGNITION_FUEL on them first (_physics_process).
func ignite() -> void:
	if lit or fluid_litres <= 0.0:
		return
	lit = true
	Fire.changed()
	_burn_heat = 1.0
	fluid_litres = 0.0
	_sync_embers()
	for fl in _flames:
		fl.visible = true
	if _fire_light != null:
		_fire_light.visible = true
	Sounds.play("fluid_ignite", coals_world(), -1.0, randf_range(0.95, 1.04))
	Sounds.play("fireball_boom", coals_world(), -14.5, 1.62)
	if not _crackle.playing:
		_crackle.play()
	singer.say(SINGS_AFTER)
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
	if _log_mat != null:
		_log_mat.albedo_color = Color(0.36, 0.18, 0.09).lerp(Color(0.68, 0.25, 0.08), ember_pulse)
	for i in _flames.size():
		var fl := _flames[i]
		fl.scale = Vector3(1.1, (0.95 + 0.36 * sin(_flicker_t * 2.4 + float(i) * 1.4)) * clampf(_burn_heat, 0.25, 1.05), 1.1)
	if _fire_light != null:
		var night_boost := 1.55 if (app != null and "house" in app and app.house != null and app.house.time_of_day in ["night", "twilight"]) else 1.0
		_fire_light.light_energy = (0.90 + 0.24 * sin(_flicker_t * 2.7)) * clampf(_burn_heat, 0.3, 1.0) * night_boost

	_cook_cd -= dt
	if _cook_cd <= 0.0:
		_cook_cd = 0.20
		Fire.scorch_above(get_world_3d(), c, 0.22, 0.33, _cook_cd * _burn_heat)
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
	_sync_embers()
	# Small successive drops should leave the snow and the receding flame visible.
	if _burn_heat > .001 or not Settings.pc_detail:
		var minimum := .15 if Settings.pc_detail else .45
		Fire.spawn_steam_burst(self, c + Vector3(.04, .14, 0), clampf(litres * 22., minimum, 1.))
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
	singer.stop()
	_sync_embers()
	if _log_mat != null:
		_log_mat.albedo_color = Color(0.24, 0.16, 0.10)
	_sync_room_glow(false)
	Fire.spawn_steam_burst(self, c + Vector3(0.04, 0.18, 0.0), .52 if Settings.pc_detail else .95)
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
	singer.tidy()
	_sync_embers()
	if _log_mat != null:
		_log_mat.albedo_color = Color(0.40, 0.24, 0.13)
	_sync_room_glow(false)
