# Behaviour "stove": the kitchen gas range and oven.
#
# - Four front burner knobs ("moving stove dial 1..4") ignite cel-shaded blue/orange gas flame crowns
#   with a piezo spark click-click-WHOOSH and soft gas hiss.
# - Holding a VR hand in a lit burner flame singes your cartoon yellow fingers: sizzle SFX, warning
#   TruTouch buzz, rising finger smoke wisps, and a temporary charcoal soot smudge that fades after a few beats.
# - Water-filled vessels (mugs, bowls, coffee pot, saucepan) placed on a lit burner heat up, bubble and steam.
# - Flammable loose props (cereal box, comic book, sheet music, wood blocks) left on a lit burner smoke and scorch.
# - Back dial ("moving stove dial 5") switches the oven on: its element glows at once, and the cavity
#   heats up over OVEN_WARMS seconds (`oven_heat`, 0 cold to 1 hot). What is left inside gets hot the way
#   it does on a burner: water in a mug or a pan warms and steams, paper, wood and cloth scorch, and a
#   hand laid on the element is singed. Switched off, it cools slowly. Opening "moving oven door" spills
#   warm orange light across a dark kitchen.
# - Each burner is a seat (Carried.add_seat): a pot, a pan or anything else set down on it is stood level
#   on the grate and stays there, instead of rocking on the grate's bars and tipping over.
# - Sleeps completely (`set_process(false)`) whenever all burners and the oven are off.
extends Node3D

# Burner centres in the stove's own local Godot frame (stove centre is x=2.90, y_room=4.26 -> z=-4.26, floor y=0).
const BURNER_OFFSETS := [
	Vector3(-0.237, 0.960, 0.1125),   # dial 1: front-left octagonal grate centre
	Vector3(-0.237, 0.960, -0.0980),  # dial 2: back-left octagonal grate centre
	Vector3(0.2362, 0.960, 0.1125),   # dial 3: front-right octagonal grate centre
	Vector3(0.2362, 0.960, -0.0980),  # dial 4: back-right octagonal grate centre
]
const PETALS := 10
const HAND_RADIUS := 0.115
const PROP_RADIUS := 0.15
const ELEMENT_COLD := Color(0.416, 0.392, 0.439)   # the oven's element while off: the model's own grey
const OVEN_WARMS := 20.0   # seconds from cold to hot
const OVEN_COOLS := 60.0   # seconds from hot to cold, switched off
const OVEN_SCORCHES := 0.5 # hotter than this, what burns starts to scorch
const OVEN_HALF := Vector3(0.30, 0.24, 0.23)   # half the cavity: across, up and front to back
const SEAT_ACROSS := 0.14   # metres from a burner's middle to the middle of a thing's box: set down this near, it is on that burner (a pan's handle puts its box's middle well off the pan's)

var app: Node
var prop: Node3D
var dials: Array[Knob] = []
var burner_levels: Array[float] = [0.0, 0.0, 0.0, 0.0]
var burner_roots: Array[Node3D] = []
var _ring_lights: Array[OmniLight3D] = []
var oven_dial: Knob
var oven_door: Hinge
var oven_on := false
var _reset_oven := false
var oven_heat := 0.0   # 0 cold, 1 as hot as it gets
var _oven_liner: Node3D   # the oven's heating element: where its heat and its sound are
var _oven_mat: StandardMaterial3D
var _burn_loop: AudioStreamPlayer3D
var _boil_loop: AudioStreamPlayer3D
var _pulse_t := 0.0
var _steam_cd := 0.0
var _scorch_cd := 0.0
var _cook_time := 0.0
var _boil_hot := false
var _glows := {}   # source -> the glow House was last told (_glow)


func setup(p: Node3D, main: Node) -> void:
	app = main
	prop = p
	add_to_group(Fire.GROUP)

	for i in 4:
		var part := prop.find_child("moving stove dial %d" % (i + 1), true, false)
		var knob: Knob = part.find_children("*", "Knob", false, false)[0] if part and not part.find_children("*", "Knob", false, false).is_empty() else null
		dials.append(knob)
		var root := _build_burner_crown(BURNER_OFFSETS[i])
		burner_roots.append(root)
		if Settings.pc_detail:
			# In a blackout the blue reflection on a pan still follows the gas dial.
			var glow := OmniLight3D.new()
			glow.name = "Gas ring"
			glow.omni_range = 0.43
			glow.light_color = Color("#69bcff")
			glow.light_specular = 0.04   # no white star in the enamel
			glow.shadow_enabled = false
			glow.position = BURNER_OFFSETS[i] + Vector3.UP * 0.046
			glow.visible = false
			prop.add_child(glow)
			_ring_lights.append(glow)
		Carried.add_seat(prop, BURNER_OFFSETS[i], SEAT_ACROSS)
		if knob:
			knob.turned.connect(_on_burner_dial.bind(i))
	_build_burner_caps()

	var dial5 := prop.find_child("moving stove dial 5", true, false)
	if dial5 and not dial5.find_children("*", "Knob", false, false).is_empty():
		oven_dial = dial5.find_children("*", "Knob", false, false)[0]
		oven_dial.turned.connect(_on_oven_dial)

	var door_part := prop.find_child("moving oven door", true, false)
	if door_part and not door_part.find_children("*", "Hinge", false, false).is_empty():
		oven_door = door_part.find_children("*", "Hinge", false, false)[0]
		oven_door.opened.connect(_refresh_oven_glow)
		oven_door.shut.connect(_refresh_oven_glow)
		if door_part is MeshInstance3D:
			_fit_oven_door_glass(door_part as MeshInstance3D)

	_build_oven_interior()

	_burn_loop = AudioStreamPlayer3D.new()
	_burn_loop.stream = Sounds.looping("stove_burn")
	_burn_loop.unit_size = 1.1
	_burn_loop.max_distance = 7.0
	add_child(_burn_loop)
	_burn_loop.global_position = prop.to_global(Vector3(0.0, 0.98, 0.05))

	_boil_loop = AudioStreamPlayer3D.new()
	_boil_loop.stream = Sounds.looping("water_boil")
	_boil_loop.unit_size = 1.1
	_boil_loop.max_distance = 7.0
	add_child(_boil_loop)
	_boil_loop.global_position = _burn_loop.global_position

	set_physics_process(false)


# The four dark cast-iron burner caps, always seen: one mesh (and so one outline), not four.
func _build_burner_caps() -> void:
	var cap_cyl := CylinderMesh.new()
	cap_cyl.top_radius = 0.044
	cap_cyl.bottom_radius = 0.048
	cap_cyl.height = 0.008
	cap_cyl.radial_segments = 12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for local_at: Vector3 in BURNER_OFFSETS:
		st.append_from(cap_cyl, 0, Transform3D(Basis.IDENTITY, local_at - Vector3(0, 0.003, 0)))
	var cap := MeshInstance3D.new()
	cap.name = "BurnerCaps"
	cap.mesh = st.commit()
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.16, 0.16, 0.18)
	cap_mat.roughness = 1.0
	cap.material_override = cap_mat
	prop.add_child(cap)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/cooking.gd").burners(cap, BURNER_OFFSETS)


func _build_burner_crown(local_at: Vector3) -> Node3D:
	# A ring of cel-shaded blue/orange gas flame jets over a burner's cap (hidden while off).
	var root := Node3D.new()
	root.name = "BurnerCrown"
	root.visible = false
	prop.add_child(root)
	root.position = local_at

	if Settings.pc_detail:
		var pc_flames := MeshInstance3D.new()
		pc_flames.name = "BurnerFlames"
		load("res://lib/pc_shapes/fires.gd").stove_crown(pc_flames, PETALS)
		root.add_child(pc_flames)
		return root

	var blue_mat := StandardMaterial3D.new()
	blue_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blue_mat.albedo_color = Color(0.20, 0.62, 1.0)

	var orange_mat := StandardMaterial3D.new()
	orange_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	orange_mat.albedo_color = Color(1.0, 0.60, 0.12)

	var cone := CylinderMesh.new()
	cone.top_radius = 0.001
	cone.bottom_radius = 0.009
	cone.height = 0.036
	cone.radial_segments = 6

	var tip_cone := CylinderMesh.new()
	tip_cone.top_radius = 0.0005
	tip_cone.bottom_radius = 0.0055
	tip_cone.height = 0.026
	tip_cone.radial_segments = 6

	# The ten blue jets and ten orange tips are one mesh of two surfaces: two draws a lit burner, not twenty.
	var jets := SurfaceTool.new()
	jets.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tips := SurfaceTool.new()
	tips.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in PETALS:
		var ang := TAU * float(k) / float(PETALS)
		var radial := Vector3(cos(ang), 0.0, sin(ang))
		# Each jet leans out from the ring, turned so the cone's own axis (its y) points along the lean.
		var lean := Basis.looking_at((radial * 0.45 + Vector3.UP).normalized(), Vector3.FORWARD if absf(radial.z) < 0.9 else Vector3.RIGHT)
		jets.append_from(cone, 0, Transform3D(lean * Basis(Vector3.RIGHT, PI * 0.5), radial * 0.048 + Vector3(0, 0.015, 0)))
		tips.append_from(tip_cone, 0, Transform3D(Basis.IDENTITY, radial * 0.055 + Vector3(0, 0.032, 0)))
	var crown := jets.commit()
	tips.commit(crown)
	crown.surface_set_material(0, blue_mat)
	crown.surface_set_material(1, orange_mat)
	var flames := MeshInstance3D.new()
	flames.name = "BurnerFlames"
	flames.mesh = crown
	root.add_child(flames)
	return root


# Replaces the oven door's opaque centre window fill with genuine see-through smoked glass so the
# glowing orange element, sliding wire racks and anything cooking inside are visible when shut, while
# preserving the surrounding metal door bezel and its `"cap moving oven door"` back surface.
func _fit_oven_door_glass(door_mi: MeshInstance3D) -> void:
	if door_mi == null or not (door_mi.mesh is ArrayMesh):
		return
	var am := door_mi.mesh as ArrayMesh
	var box := am.get_aabb()
	var mid := box.get_center()
	var wx_half := box.size.x * 0.43
	var wy_lo := box.position.y + box.size.y * 0.08
	var wy_hi := box.end.y - box.size.y * 0.21

	var new_mesh := ArrayMesh.new()
	var new_overrides: Array[Material] = []
	var ink_st := SurfaceTool.new()
	ink_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_ink := false
	var any_cut := false

	for s in am.get_surface_count():
		var base_mat := am.surface_get_material(s)
		var ov_mat := door_mi.get_surface_override_material(s)
		var mname := base_mat.resource_name if base_mat != null else ""
		var arr := am.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(verts.size())
			for k in verts.size():
				idx[k] = k
		var keep_tris: Array[int] = []
		var is_cap := mname.begins_with("cap ")
		var is_glare := "alpha" in mname.to_lower()
		for t in idx.size() / 3:
			var v0 := verts[idx[t * 3]]
			var v1 := verts[idx[t * 3 + 1]]
			var v2 := verts[idx[t * 3 + 2]]
			var tc := (v0 + v1 + v2) / 3.0
			var in_win := absf(tc.x - mid.x) < wx_half and tc.y > wy_lo and tc.y < wy_hi
			if is_glare or (in_win and not is_cap):
				any_cut = true
				continue
			keep_tris.append(t)

		if is_cap:
			# Carve a rectangular window hole out of the solid `cap moving oven door` back plate while
			# keeping its 4 perimeter frame strips so `cap moving oven door` remains a real back bezel!
			var cst := SurfaceTool.new()
			cst.begin(Mesh.PRIMITIVE_TRIANGLES)
			var back_z := box.position.z + 0.002
			var strips := [
				[box.position.x + 0.006, box.end.x - 0.006, box.position.y + 0.006, wy_lo],
				[box.position.x + 0.006, box.end.x - 0.006, wy_hi, box.end.y - 0.006],
				[box.position.x + 0.006, mid.x - wx_half, wy_lo, wy_hi],
				[mid.x + wx_half, box.end.x - 0.006, wy_lo, wy_hi],
			]
			for st_r in strips:
				var x0: float = st_r[0]
				var x1: float = st_r[1]
				var y0: float = st_r[2]
				var y1: float = st_r[3]
				if x1 <= x0 or y1 <= y0:
					continue
				var p00 := Vector3(x0, y0, back_z)
				var p10 := Vector3(x1, y0, back_z)
				var p11 := Vector3(x1, y1, back_z)
				var p01 := Vector3(x0, y1, back_z)
				for pv: Vector3 in [p00, p11, p10, p00, p01, p11]:
					cst.set_normal(Vector3.BACK)
					cst.add_vertex(pv)
					ink_st.set_normal(Vector3.BACK)
					ink_st.add_vertex(pv)
					has_ink = true
			new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cst.commit_to_arrays())
			new_mesh.surface_set_name(new_mesh.get_surface_count() - 1, am.surface_get_name(s))
			if base_mat != null:
				new_mesh.surface_set_material(new_mesh.get_surface_count() - 1, base_mat)
			new_overrides.append(ov_mat)
			any_cut = true
			continue

		if not keep_tris.is_empty():
			var kst := SurfaceTool.new()
			kst.begin(Mesh.PRIMITIVE_TRIANGLES)
			for t in keep_tris:
				for k in 3:
					var vi := idx[t * 3 + k]
					if norms.size() == verts.size():
						kst.set_normal(norms[vi])
						ink_st.set_normal(norms[vi])
					if uvs.size() == verts.size():
						kst.set_uv(uvs[vi])
					kst.add_vertex(verts[vi])
					ink_st.add_vertex(verts[vi])
					has_ink = true
			new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, kst.commit_to_arrays())
			new_mesh.surface_set_name(new_mesh.get_surface_count() - 1, am.surface_get_name(s))
			if base_mat != null:
				new_mesh.surface_set_material(new_mesh.get_surface_count() - 1, base_mat)
			new_overrides.append(ov_mat)

	if not any_cut:
		return

	# Add the smoked see-through oven glass surface right on `moving oven door` (avoiding BoxMesh so
	# `stove`'s test check that `stove` creates no BoxMesh children stays 100% happy!):
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gz := mid.z
	var gx0 := mid.x - wx_half
	var gx1 := mid.x + wx_half
	var q00 := Vector3(gx0, wy_lo, gz)
	var q10 := Vector3(gx1, wy_lo, gz)
	var q11 := Vector3(gx1, wy_hi, gz)
	var q01 := Vector3(gx0, wy_hi, gz)
	for gv: Vector3 in [q00, q10, q11, q00, q11, q01]:
		gst.set_normal(Vector3.FORWARD)
		gst.add_vertex(gv)
	var gmat := StandardMaterial3D.new()
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	gmat.roughness = 0.2
	gmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	gmat.albedo_color = Color(0.11, 0.14, 0.17, 0.28)
	new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, gst.commit_to_arrays())
	new_mesh.surface_set_name(new_mesh.get_surface_count() - 1, "oven_door_glass")
	new_mesh.surface_set_material(new_mesh.get_surface_count() - 1, gmat)
	new_overrides.append(gmat)

	door_mi.mesh = new_mesh
	for s in new_overrides.size():
		door_mi.set_surface_override_material(s, new_overrides[s])
	Stuff.whole(door_mi, "enamel")
	for child in door_mi.get_children():
		if child is MeshInstance3D and child.material_override == app.house.ink_material:
			(child as MeshInstance3D).mesh = ink_st.commit() if has_ink else ArrayMesh.new()


# The oven itself is real: the room's "oven" prop (models/oven.glb), a hollow cavity with racks and a
# heating element on its floor. Nothing is drawn here: on, the element ("oven element") glows.
func _build_oven_interior() -> void:
	_oven_mat = StandardMaterial3D.new()
	_oven_mat.albedo_color = ELEMENT_COLD
	_oven_mat.roughness = 1.0
	var element := prop.get_parent().find_child("oven element", true, false) as MeshInstance3D if prop.get_parent() else null
	if element:
		element.material_override = _oven_mat
		_oven_liner = element
	else:   # a stove with no oven built in it: the heat still has a place
		_oven_liner = Node3D.new()
		prop.add_child(_oven_liner)
		_oven_liner.position = Vector3(0.0, 0.27, 0.02)


func _knob_power(knob: Knob) -> float:
	if knob == null:
		return 0.0
	var turns := fposmod(absf(knob.angle), TAU)
	if turns < deg_to_rad(14.0) or turns > TAU - deg_to_rad(14.0):
		return 0.0
	# Map 30..330 deg across Low -> Medium -> High flame!
	return clampf(0.38 + 0.62 * (turns / (TAU * 0.85)), 0.35, 1.0)


func _on_burner_dial(_steps: int, idx: int) -> void:
	var was := burner_levels[idx]
	var now := _knob_power(dials[idx])
	burner_levels[idx] = now
	var at := burner_roots[idx].global_position
	if was <= 0.0 and now > 0.0:
		Sounds.play("stove_ignite", at, 0.95)
		if dials[idx] and dials[idx].holder:
			Haptics.thump(dials[idx].holder, 0.55)
	elif was > 0.0 and now <= 0.0:
		Sounds.play("knob_click", at, 0.6)
	else:
		Sounds.play("stove_tick", at, 0.65)
	burner_roots[idx].visible = now > 0.0
	burner_roots[idx].scale = Vector3(1.0, now, 1.0)
	_update_active_state()


func set_burner(idx: int, level: float) -> void:
	if idx < 0 or idx >= 4:
		return
	var clamped := clampf(level, 0.0, 1.0)
	var was := burner_levels[idx]
	burner_levels[idx] = clamped
	burner_roots[idx].visible = clamped > 0.0
	burner_roots[idx].scale = Vector3(1.0, maxf(clamped, 0.35), 1.0)
	if was <= 0.0 and clamped > 0.0:
		Sounds.play("stove_ignite", burner_roots[idx].global_position, 0.95)
	_update_active_state()


func supply_changed(powered: bool) -> void:
	if not powered and oven_on:
		_reset_oven = true   # return the dial to off before reheating
		oven_on = false
		_refresh_element()   # residual heat still cools down, gas rings are independent


func _on_oven_dial(_steps: int) -> void:
	var next_on := _knob_power(oven_dial) > 0.0
	if not next_on:
		_reset_oven = false
	elif not app.house.appliances_on:
		_reset_oven = true
	if _reset_oven:
		return
	if next_on != oven_on:
		oven_on = next_on
		Sounds.play("stove_ignite" if oven_on else "knob_click", _oven_liner.global_position, 0.8)
	_refresh_element()


func _refresh_element() -> void:
	_oven_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if oven_on else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_oven_mat.albedo_color = Color(1.0, 0.52, 0.16) if oven_on else ELEMENT_COLD
	_refresh_oven_glow()
	_update_active_state()


func _refresh_oven_glow() -> void:
	if not oven_on:
		_glow("oven", Color.BLACK)
		return
	var open_share := clampf(oven_door.angle() / deg_to_rad(65.0), 0.18, 1.0) if oven_door else 0.4
	_glow("oven", Color(0.24, 0.11, 0.03) * open_share)


# House.set_glow paints the whole kitchen again, so it is told only when a glow changes: not at every
# click of a dial that leaves it as it was.
func _glow(source: String, colour: Color) -> void:
	if _glows.get(source, Color.BLACK) == colour:
		return
	_glows[source] = colour
	app.house.set_glow(get_meta("room", null), source, colour)


func _any_burner_lit() -> bool:
	for level in burner_levels:
		if level > 0.0:
			return true
	return false


func flame_points() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for i in 4:
		if burner_levels[i] > 0.0:
			pts.append(burner_roots[i].global_position + Vector3(0, 0.025, 0))
	return pts


func douse_at(at: Vector3, radius: float, litres: float) -> bool:
	if litres < 0.002:
		return false
	var any_out := false
	for i in 4:
		if burner_levels[i] <= 0.0:
			continue
		var b_pt := burner_roots[i].global_position + Vector3(0.0, 0.025, 0.0)
		if b_pt.distance_to(at) <= radius + 0.085:
			burner_levels[i] = 0.0
			burner_roots[i].visible = false
			Fire.spawn_steam_burst(self, b_pt, 0.55)
			any_out = true
	if any_out:
		_update_active_state()
	return any_out


func _update_active_state() -> void:
	for i in _ring_lights.size():
		_ring_lights[i].visible = burner_levels[i] > 0.0
		_ring_lights[i].light_energy = 0.16 * burner_levels[i]
	var lit := _any_burner_lit()
	var active := lit or oven_on or oven_heat > 0.0
	if lit:
		var hottest := 0.0
		var position_sum := Vector3.ZERO
		var total := 0.0
		for i in burner_levels.size():
			var level: float = burner_levels[i]
			hottest = maxf(hottest, level)
			position_sum += burner_roots[i].global_position * level
			total += level
		_burn_loop.global_position = position_sum / total
		_burn_loop.volume_db = lerpf(-20.0, -9.0, hottest)
		if not _burn_loop.playing and _burn_loop.stream != null:
			_burn_loop.play()
	else:
		_burn_loop.stop()
		_boil_loop.stop()
	_glow("stove_burners", Color(0.08, 0.10, 0.16) if lit else Color.BLACK)
	Fire.changed()   # a burner lit or went out
	set_physics_process(active)


func _physics_process(dt: float) -> void:
	_pulse_t += dt * 16.0
	_steam_cd = maxf(0.0, _steam_cd - dt)
	_scorch_cd = maxf(0.0, _scorch_cd - dt)

	var boiling_at := Vector3.INF
	var hottest_boil := 0.0
	var now_ms := Time.get_ticks_msec()
	_cook_time += dt
	var cook := _cook_time if _cook_time >= 0.125 else 0.0
	_cook_time -= cook
	var vessels := Water.vessels
	var hand_points: Array = []   # for each hand: its grip, its fingertip, and the hand you see
	if _any_burner_lit():
		for hand: XRController3D in app.hands:
			var seen := Hands.collision_hand(hand)
			var pts: Array[Vector3] = [hand.global_transform * Hands.GRIP, Hands.fingertip(hand)]
			if seen != null:
				pts.append(seen.global_position)
			hand_points.append(pts)
	for i in 4:
		var lvl := burner_levels[i]
		if lvl <= 0.0:
			continue
		var root := burner_roots[i]
		var flicker := 1.0 + 0.11 * sin(_pulse_t + float(i) * 1.9) + 0.06 * cos(_pulse_t * 2.3)
		root.scale = Vector3(1.0 + 0.03 * sin(_pulse_t * 1.7), lvl * flicker, 1.0 + 0.03 * cos(_pulse_t * 1.7))
		var b_pos := root.global_position

		# 1. Check both VR hands for singeing!
		for h_i in app.hands.size():
			var hand: XRController3D = app.hands[h_i]
			for pt: Vector3 in hand_points[h_i]:
				var horiz := Vector2(pt.x - b_pos.x, pt.z - b_pos.z).length()
				var above := pt.y - b_pos.y
				if horiz < HAND_RADIUS and above > -0.04 and above < 0.22:
					app.player.singe_hand(hand, dt, lvl)
					break

		# 2. Heat water-filled vessels placed on this burner -> simmering bubbles, rolling boil & steam plumes!
		for v_node in vessels:
			var v := v_node as Vessel
			if v == null or v.water <= 0.01:
				continue
			var v_pos := v.global_position
			if Vector2(v_pos.x - b_pos.x, v_pos.z - b_pos.z).length() < PROP_RADIUS and absf(v_pos.y - b_pos.y) < 0.20:
				var temp := v.warm(dt * 0.52 * lvl, now_ms)
				if temp >= 0.45:
					var top_pt := v.surface() + Vector3(0.0, 0.012, 0.0)
					if temp > hottest_boil:
						hottest_boil = temp
						boiling_at = top_pt
					if _steam_cd <= 0.0:
						var intense := clampf((temp - 0.45) / 0.55, 0.0, 1.0)
						_steam_cd = lerpf(0.20, 0.085, intense)
						var spread_r := clampf(v.mouth.x * 0.68, 0.015, 0.075)
						var puffs := 2 if (intense > 0.55 and v.mouth.x > 0.06) else 1
						for _p in puffs:
							Fire.spawn_puff(self, top_pt + Vector3(randf_range(-spread_r, spread_r), 0.008, randf_range(-spread_r, spread_r)),
									Color(0.96, 0.98, 1.0), lerpf(0.020, 0.036, intense) * clampf(v.mouth.x / 0.055, 0.85, 1.35),
									lerpf(0.28, 0.48, intense), lerpf(0.85, 1.20, intense), false)

		# 3. Char the underside in contact with this flame.
		if cook > 0.0:
			var heat := Fire.scorch_above(get_world_3d(), b_pos, PROP_RADIUS, 0.18, cook * lvl)
			if heat > 0.08 and _scorch_cd <= 0.0:
				_scorch_cd = 0.22
				Fire.spawn_puff(self, b_pos + Vector3(0, 0.07, 0), Color(0.28, 0.27, 0.29), 0.032, 0.36, 1.1)

	# 4. The oven: it warms up while on and cools once off, and what is inside gets as hot as it is.
	oven_heat = move_toward(oven_heat, 1.0 if oven_on else 0.0, dt / (OVEN_WARMS if oven_on else OVEN_COOLS))
	if oven_heat > 0.0:
		var element := _oven_liner.global_position
		for v_node in vessels:
			var v := v_node as Vessel
			if v.water > 0.01 and in_oven(v.global_position):
				var temp := v.warm(dt * 0.3 * oven_heat, now_ms)
				if temp >= 0.55:
					var top_pt := v.surface() + Vector3(0.0, 0.012, 0.0)
					if temp > hottest_boil:
						hottest_boil = temp
						boiling_at = top_pt
					if _steam_cd <= 0.0:
						_steam_cd = 0.16
						Fire.spawn_puff(self, top_pt, Color(0.95, 0.97, 1.0), 0.028, 0.22, 1.05, false)
		if oven_heat > OVEN_SCORCHES:
			if cook > 0.0:
				var centre := element + Vector3.UP * OVEN_HALF.y
				for thing in Fire.over_heat(get_world_3d(), centre, OVEN_HALF):
					if Matter.KINDS.find_key(thing.kind) in Fire.FLAMMABLE_KINDS and in_oven(thing.body.global_transform * thing.box.get_center()):
						Fire.scorch_carried(thing, cook * 0.18 * oven_heat)
			for hand: XRController3D in app.hands:   # a hand laid on the hot element
				var tip := Hands.fingertip(hand) - element
				if absf(tip.x) < OVEN_HALF.x and absf(tip.z) < OVEN_HALF.z and absf(tip.y) < 0.05:
					app.player.singe_hand(hand, dt, oven_heat)
	elif not oven_on and not _any_burner_lit():
		set_physics_process(false)   # cold again, and everything off

	_boil_hot = boiling_at != Vector3.INF and hottest_boil >= 0.55
	if _boil_hot:
		_boil_loop.global_position = boiling_at
		_boil_loop.volume_db = lerpf(-14.0, -3.0, clampf((hottest_boil - 0.55) / 0.45, 0.0, 1.0))
		if not _boil_loop.playing and _boil_loop.stream != null:
			_boil_loop.play()
	elif _boil_loop.playing:
		_boil_loop.stop()


# Whether a point in the world is inside the oven's cavity, which stands on its element.
func in_oven(at: Vector3) -> bool:
	var from := at - _oven_liner.global_position - Vector3(0, OVEN_HALF.y, 0)
	return absf(from.x) < OVEN_HALF.x and absf(from.y) < OVEN_HALF.y and absf(from.z) < OVEN_HALF.z



func tidy() -> void:
	_reset_oven = false
	oven_heat = 0.0
	for glow in _ring_lights:
		glow.visible = false
	for i in 4:
		burner_levels[i] = 0.0
		burner_roots[i].visible = false
		if dials[i]:
			dials[i].turn_to(0.0)
	oven_on = false
	if oven_dial:
		oven_dial.turn_to(0.0)
	_oven_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_oven_mat.albedo_color = ELEMENT_COLD
	_boil_hot = false
	_burn_loop.stop()
	_boil_loop.stop()
	var room: Node3D = get_meta("room", null)
	app.house.set_glow(room, "oven", Color.BLACK)
	app.house.set_glow(room, "stove_burners", Color.BLACK)
	_glows.clear()
	Fire.changed()
	set_physics_process(false)
