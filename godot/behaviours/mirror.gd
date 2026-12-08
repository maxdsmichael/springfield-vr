# Behaviour "mirror": zero-lag 3D planar stereo mirror with hot-tap steam fogging and lipstick drawing.
#
# Why true 3D planar reflection instead of a SubViewport camera:
#   - Every reflected mesh (both yellow cel-outlined VR hands with live finger poses & soot smudges,
#     your yellow Simpsons head silhouette, and held props) is transformed by the exact planar reflection
#     matrix (I - 2 n ⊗ n) across the live mirror plane (supporting swinging medicine-cabinet doors!) and
#     projected per-eye along each stereo camera's sight ray onto the mirror glass surface.
#   - Gives true binocular stereo depth behind the glass, 0.0 ms latency, zero wall-behind-mirror Z-fighting,
#     exact clipping to round or rectangular mirror frames, and near-zero GPU cost at 72 Hz on Quest 3!
#   - Running a hot tap in the same bathroom steams up the glass; wiping with a VR hand, cloth towel,
#     paper sheet, or pulled tissue clears streaks in the steam and erases lipstick drawings!
extends Node3D

const GROUP := "mirrors"
const ACTIVE_RANGE := 3.6
const FOG_RES := 32
const STROKE_HALF_W := 0.0065

const REFLECT_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 base_color : source_color = vec3(1.0, 0.85, 0.06);
uniform float singe : hint_range(0.0, 1.0) = 0.0;
uniform float is_outline = 0.0;
uniform float ink_push = 0.0045;
uniform vec3 mirror_origin = vec3(0.0);
uniform vec3 mirror_normal = vec3(0.0, 0.0, 1.0);
uniform vec3 mirror_u = vec3(1.0, 0.0, 0.0);
uniform vec3 mirror_v = vec3(0.0, 1.0, 0.0);
uniform vec2 mirror_half = vec2(0.25, 0.32);
uniform float mirror_round = 0.0;
uniform float clarity : hint_range(0.0, 1.0) = 1.0;

varying vec2 v_glass_uv;
varying float v_valid;
varying vec3 v_local_pos;
varying vec3 v_vert_col;

void vertex() {
	v_local_pos = VERTEX;
	v_vert_col = COLOR.rgb;
	vec3 pos = VERTEX + NORMAL * (ink_push * is_outline);
	vec3 w_pos = (MODEL_MATRIX * vec4(pos, 1.0)).xyz;
	vec3 eye_pos = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 m_norm = normalize(mirror_normal);

	float eye_side = dot(eye_pos - mirror_origin, m_norm);
	float w_side = dot(w_pos - mirror_origin, m_norm);
	v_valid = (eye_side > 0.02 && w_side < 0.015) ? 1.0 : -1.0;

	vec3 w_safe = w_pos - m_norm * max(w_side + 0.002, 0.0);
	vec3 ray_vec = w_safe - eye_pos;
	float len_ray = max(length(ray_vec), 0.001);
	vec3 ray_dir = ray_vec / len_ray;
	float denom = min(dot(ray_vec, m_norm), -0.001);
	float t_glass = clamp(dot(mirror_origin - eye_pos, m_norm) / denom, 0.0, 1.0);
	vec3 glass_pt = eye_pos + ray_vec * t_glass;

	v_glass_uv = vec2(
		dot(glass_pt - mirror_origin, mirror_u) / max(mirror_half.x, 0.01),
		dot(glass_pt - mirror_origin, mirror_v) / max(mirror_half.y, 0.01)
	);

	// Depth-order reflected geometry inside a 2.2 mm skin right in front of the mirror glass so walls
	// behind the mirror never occlude it while real hands/props in front of the glass naturally occlude it:
	float lift = clamp(0.0022 - len_ray * 0.00042 - is_outline * 0.00035, 0.0002, 0.0024);
	vec3 g_ordered = glass_pt - ray_dir * lift;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(g_ordered, 1.0);
}

void fragment() {
	if (v_valid < 0.0) {
		discard;
	}
	if (mirror_round > 0.5) {
		if (dot(v_glass_uv, v_glass_uv) > 0.96) {
			discard;
		}
	} else {
		if (max(abs(v_glass_uv.x), abs(v_glass_uv.y)) > 0.985) {
			discard;
		}
	}
	if (is_outline > 0.5) {
		ALBEDO = mix(vec3(0.75, 0.88, 0.93), vec3(0.10, 0.063, 0.063), clarity);
	} else {
		vec3 col = base_color * v_vert_col;
		if (singe > 0.001) {
			float tip_bias = smoothstep(-0.02, 0.11, length(v_local_pos));
			float blotch = clamp(singe * (0.55 + 0.65 * tip_bias), 0.0, 1.0);
			col = mix(col, vec3(0.13, 0.10, 0.09), blotch * 0.88);
		}
		// Subtle silvered-glass tint + steam fog wash-out:
		vec3 tinted = mix(col, vec3(0.76, 0.89, 0.94), 0.12);
		ALBEDO = mix(vec3(0.87, 0.93, 0.96), tinted, clarity);
	}
}
"""

const FOG_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix;

uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform float round_mask = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (round_mask > 0.5 && dot(p, p) > 0.97) {
		discard;
	}
	float f = texture(fog_tex, UV).r;
	if (f < 0.015) {
		discard;
	}
	ALBEDO = vec3(0.94, 0.97, 0.99);
	ALPHA = clamp(f * 0.78, 0.0, 0.82);
}
"""

var app: Node
var prop: Node3D
var glass_mesh: MeshInstance3D
var is_round := false
var half_size := Vector2(0.24, 0.32)
var steam_level := 0.0
var active_reflection := false
var stroke_points_count := 0

var _local_center := Vector3.ZERO
var _local_normal := Vector3.BACK
var _local_u := Vector3.RIGHT
var _local_v := Vector3.UP

var _mirror_origin := Vector3.ZERO
var _mirror_normal := Vector3.BACK
var _mirror_u := Vector3.RIGHT
var _mirror_v := Vector3.UP

var _shader: Shader
var _refl_root: Node3D
var _refl_head: Node3D
var _refl_hands: Array[Dictionary] = []   # {controller, src_skel, dst_root, dst_skel, skin_mat, ink_mat, prop_mesh, prop_mat}
var _all_mats: Array[ShaderMaterial] = []

var _fog_quad: MeshInstance3D
var _fog_img: Image
var _fog_tex: ImageTexture
var _fog_dirty := false

var _strokes_mesh: MeshInstance3D
var _strokes_im: ImmediateMesh
var _strokes := {}   # int stroke_id -> Array[Vector2] in local (u, v) metres


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop
	add_to_group(GROUP)
	_find_glass_surface()
	if glass_mesh == null:
		set_physics_process(false)
		return

	_shader = Shader.new()
	_shader.code = REFLECT_SHADER

	_build_reflected_avatars()
	_build_fog_and_strokes()
	_update_mirror_plane()
	_sync_uniforms()


func _find_glass_surface() -> void:
	if prop is MeshInstance3D and ("mirror" in String(prop.name).to_lower()):
		glass_mesh = prop as MeshInstance3D
	else:
		var room := _room_root(prop)
		if room:
			glass_mesh = room.find_child("mirror", true, false) as MeshInstance3D
	if glass_mesh == null or glass_mesh.mesh == null:
		return

	is_round = "vanity" in String(glass_mesh.name).to_lower()
	var box := glass_mesh.mesh.get_aabb()
	_local_center = box.get_center()
	var thin_idx := box.size.min_axis_index()
	var n := Vector3.ZERO
	n[thin_idx] = 1.0
	var world_c := glass_mesh.to_global(_local_center)
	var floor_mid := _floor_middle(prop)
	if (glass_mesh.global_basis * n).dot(floor_mid - world_c) < 0.0:
		n = -n
	_local_normal = n.normalized()
	_local_center += _local_normal * (box.size[thin_idx] * 0.5)

	# Build local U (horizontal across glass) and V (up along glass):
	var world_n := (glass_mesh.global_basis * _local_normal).normalized()
	var world_v := (Vector3.UP - world_n * Vector3.UP.dot(world_n)).normalized()
	if world_v.length_squared() < 0.01:
		world_v = Vector3.FORWARD
	var world_u := world_v.cross(world_n).normalized()
	_local_u = (glass_mesh.global_basis.inverse() * world_u).normalized()
	_local_v = (glass_mesh.global_basis.inverse() * world_v).normalized()

	var su := absf(box.size.dot(_local_u.abs())) * 0.5
	var sv := absf(box.size.dot(_local_v.abs())) * 0.5
	half_size = Vector2(maxf(su, 0.08), maxf(sv, 0.08))


static func _room_root(node: Node) -> Node:
	var r := node
	while r and r.get_parent() and r.get_parent().name != "House":
		r = r.get_parent()
	return r


static func _floor_middle(node: Node3D) -> Vector3:
	var room := _room_root(node)
	if room:
		for mi: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
			if House.extras(mi).get("kind", "") == "floor":
				return (mi.global_transform * mi.mesh.get_aabb()).get_center()
	return node.global_position


func _make_refl_mat(colour: Color, outline := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("base_color", colour)
	m.set_shader_parameter("is_outline", 1.0 if outline else 0.0)
	_all_mats.append(m)
	return m


func _build_reflected_avatars() -> void:
	_refl_root = Node3D.new()
	_refl_root.name = "mirror reflection 3d"
	_refl_root.top_level = true
	add_child(_refl_root)

	# 1. Yellow Simpsons head + cartoon eyes silhouette:
	_refl_head = Node3D.new()
	_refl_head.name = "reflected head"
	_refl_root.add_child(_refl_head)

	var cranium := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.105
	sm.height = 0.24
	sm.radial_segments = 14
	sm.rings = 8
	cranium.mesh = sm
	var head_skin := _make_refl_mat(Player.HAND_COLOR, false)
	var head_ink := _make_refl_mat(Color.BLACK, true)
	head_skin.next_pass = head_ink
	cranium.material_override = head_skin
	cranium.position = Vector3(0.0, 0.01, 0.02)
	_refl_head.add_child(cranium)

	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.028
	eye_mesh.height = 0.056
	eye_mesh.radial_segments = 10
	eye_mesh.rings = 6
	var eye_mat := _make_refl_mat(Color(0.98, 0.98, 0.96), false)
	eye_mat.next_pass = head_ink
	var pupil_mesh := SphereMesh.new()
	pupil_mesh.radius = 0.008
	pupil_mesh.height = 0.016
	var pupil_mat := _make_refl_mat(Color(0.08, 0.06, 0.06), false)

	for x_side in [-0.036, 0.036]:
		var eyeball := MeshInstance3D.new()
		eyeball.mesh = eye_mesh
		eyeball.material_override = eye_mat
		eyeball.position = Vector3(x_side, 0.018, -0.082)
		_refl_head.add_child(eyeball)

		var pupil := MeshInstance3D.new()
		pupil.mesh = pupil_mesh
		pupil.material_override = pupil_mat
		pupil.position = Vector3(x_side, 0.018, -0.106)
		_refl_head.add_child(pupil)

	# 2. Both skeletal yellow VR hands + held prop proxy meshes:
	if app == null or app.player == null:
		return
	for c: XRController3D in app.player.hands:
		var solid: Node3D = Hands.collision_hand(c)
		if solid == null:
			continue
		var src_skel := solid.find_child("Skeleton3D", true, false) as Skeleton3D
		if src_skel == null:
			continue
		var side := Hands.side(c)
		var clone_scene: Node3D = load(Player.XRT + "hands/scenes/lowpoly/%s_hand_low.tscn" % side).instantiate()
		clone_scene.set_script(null)   # disable XRToolsHand polling; we copy exact bone poses from solid.hand_skeleton!
		clone_scene.name = "reflected_%s_hand" % side
		_refl_root.add_child(clone_scene)

		var dst_skel := clone_scene.find_child("Skeleton3D", true, false) as Skeleton3D
		var skin_mat := _make_refl_mat(Player.HAND_COLOR, false)
		var ink_mat := _make_refl_mat(Color.BLACK, true)
		skin_mat.next_pass = ink_mat
		for mi: MeshInstance3D in clone_scene.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = skin_mat

		var prop_proxy := MeshInstance3D.new()
		prop_proxy.name = "reflected_held_%s" % side
		var p_mat := _make_refl_mat(Color.WHITE, false)
		p_mat.next_pass = ink_mat
		prop_proxy.material_override = p_mat
		prop_proxy.visible = false
		_refl_root.add_child(prop_proxy)

		_refl_hands.append({
			"controller": c,
			"src_skel": src_skel,
			"dst_root": clone_scene,
			"dst_skel": dst_skel,
			"skin_mat": skin_mat,
			"prop_mesh": prop_proxy,
			"prop_mat": p_mat,
		})


func _build_fog_and_strokes() -> void:
	_fog_img = Image.create(FOG_RES, FOG_RES, false, Image.FORMAT_RF)
	_fog_img.fill(Color(0, 0, 0, 1))
	_fog_tex = ImageTexture.create_from_image(_fog_img)

	_fog_quad = MeshInstance3D.new()
	_fog_quad.name = "mirror steam fog"
	var qm := QuadMesh.new()
	qm.size = half_size * 2.0
	_fog_quad.mesh = qm
	var fmat := ShaderMaterial.new()
	fmat.shader = Shader.new()
	fmat.shader.code = FOG_SHADER
	fmat.set_shader_parameter("fog_tex", _fog_tex)
	fmat.set_shader_parameter("round_mask", 1.0 if is_round else 0.0)
	_fog_quad.material_override = fmat
	var local_basis := Basis(_local_u, _local_v, _local_normal).orthonormalized()
	_fog_quad.transform = Transform3D(local_basis, _local_center + _local_normal * 0.0026)
	_fog_quad.visible = false
	glass_mesh.add_child(_fog_quad)

	_strokes_im = ImmediateMesh.new()
	_strokes_mesh = MeshInstance3D.new()
	_strokes_mesh.name = "lipstick strokes"
	_strokes_mesh.mesh = _strokes_im
	var lmat := StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	lmat.albedo_color = Color("#D92038")
	_strokes_mesh.material_override = lmat
	_strokes_mesh.transform = Transform3D(local_basis, _local_center + _local_normal * 0.0029)
	glass_mesh.add_child(_strokes_mesh)


func _update_mirror_plane() -> void:
	_mirror_origin = glass_mesh.to_global(_local_center)
	_mirror_normal = (glass_mesh.global_basis * _local_normal).normalized()
	_mirror_u = (glass_mesh.global_basis * _local_u).normalized()
	_mirror_v = (glass_mesh.global_basis * _local_v).normalized()


func reflection_transform() -> Transform3D:
	var n := _mirror_normal
	var b := Basis(
		Vector3.RIGHT - 2.0 * n.x * n,
		Vector3.UP - 2.0 * n.y * n,
		Vector3.BACK - 2.0 * n.z * n
	)
	return Transform3D(b, 2.0 * _mirror_origin.dot(n) * n)


func _sync_uniforms() -> void:
	var clar := clampf(1.0 - steam_level * 0.72, 0.22, 1.0)
	for m in _all_mats:
		m.set_shader_parameter("mirror_origin", _mirror_origin)
		m.set_shader_parameter("mirror_normal", _mirror_normal)
		m.set_shader_parameter("mirror_u", _mirror_u)
		m.set_shader_parameter("mirror_v", _mirror_v)
		m.set_shader_parameter("mirror_half", half_size)
		m.set_shader_parameter("mirror_round", 1.0 if is_round else 0.0)
		m.set_shader_parameter("clarity", clar)


# Projects a world point onto the mirror: returns {inside: bool, dist: float, uv_m: Vector2}
func project_point(world_pt: Vector3) -> Dictionary:
	_update_mirror_plane()
	var rel := world_pt - _mirror_origin
	var dist := rel.dot(_mirror_normal)
	var u := rel.dot(_mirror_u)
	var v := rel.dot(_mirror_v)
	var nu := u / maxf(half_size.x, 0.01)
	var nv := v / maxf(half_size.y, 0.01)
	var inside := (nu * nu + nv * nv <= 0.95) if is_round else (absf(nu) <= 0.97 and absf(nv) <= 0.97)
	return {"inside": inside, "dist": dist, "uv_m": Vector2(u, v), "norm_uv": Vector2(nu * 0.5 + 0.5, 0.5 - nv * 0.5)}


func add_lipstick_point(world_pt: Vector3, stroke_id: int) -> bool:
	var proj := project_point(world_pt)
	if not proj.inside or absf(proj.dist) > 0.048:
		return false
	var pt: Vector2 = proj.uv_m
	if not _strokes.has(stroke_id):
		_strokes[stroke_id] = []
	var pts: Array = _strokes[stroke_id]
	if not pts.is_empty() and (pts[pts.size() - 1] as Vector2).distance_to(pt) < 0.004:
		return false
	pts.append(pt)
	stroke_points_count += 1
	_rebuild_strokes_mesh()
	return true


func add_mist_patch(world_pt: Vector3, radius := 0.12, strength := 0.65) -> void:
	var proj := project_point(world_pt)
	if not proj.inside:
		return
	_paint_fog_circle(proj.norm_uv, radius / maxf(half_size.x * 2.0, 0.1), strength, true)


func wipe_at(world_pt: Vector3, radius := 0.075) -> bool:
	var proj := project_point(world_pt)
	if not proj.inside or absf(proj.dist) > 0.075:
		return false
	var wiped_any := false
	if steam_level > 0.01:
		_paint_fog_circle(proj.norm_uv, radius / maxf(half_size.x * 2.0, 0.1), 0.0, false)
		wiped_any = true

	var center_m: Vector2 = proj.uv_m
	var changed_strokes := false
	for sid in _strokes.keys():
		var old_pts: Array = _strokes[sid]
		var kept: Array = []
		for p: Vector2 in old_pts:
			if p.distance_to(center_m) > radius:
				kept.append(p)
			else:
				changed_strokes = true
				wiped_any = true
		if kept.is_empty():
			_strokes.erase(sid)
		else:
			_strokes[sid] = kept
	if changed_strokes:
		stroke_points_count = 0
		for sid in _strokes:
			stroke_points_count += (_strokes[sid] as Array).size()
		_rebuild_strokes_mesh()
	return wiped_any


func _paint_fog_circle(uv_center: Vector2, uv_rad: float, target_val: float, add_mode: bool) -> void:
	var cx := uv_center.x * float(FOG_RES - 1)
	var cy := uv_center.y * float(FOG_RES - 1)
	var r_px := maxf(uv_rad * float(FOG_RES), 1.8)
	var x0 := maxi(0, floori(cx - r_px - 1.0))
	var x1 := mini(FOG_RES - 1, ceili(cx + r_px + 1.0))
	var y0 := maxi(0, floori(cy - r_px - 1.0))
	var y1 := mini(FOG_RES - 1, ceili(cy + r_px + 1.0))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(float(x) - cx, float(y) - cy).length()
			if d <= r_px:
				var cur := _fog_img.get_pixel(x, y).r
				var falloff := 1.0 - smoothstep(r_px * 0.45, r_px, d)
				var next_v := clampf(cur + target_val * falloff, 0.0, 1.0) if add_mode else lerpf(cur, target_val, falloff)
				_fog_img.set_pixel(x, y, Color(next_v, 0, 0, 1))
	_fog_dirty = true
	_recompute_steam_average()


func _fill_fog_uniformly(delta_fog: float) -> void:
	var sum := 0.0
	for y in FOG_RES:
		for x in FOG_RES:
			var v := clampf(_fog_img.get_pixel(x, y).r + delta_fog, 0.0, 1.0)
			_fog_img.set_pixel(x, y, Color(v, 0, 0, 1))
			sum += v
	steam_level = sum / float(FOG_RES * FOG_RES)
	_fog_dirty = true


func _recompute_steam_average() -> void:
	var sum := 0.0
	for y in FOG_RES:
		for x in FOG_RES:
			sum += _fog_img.get_pixel(x, y).r
	steam_level = sum / float(FOG_RES * FOG_RES)


func _rebuild_strokes_mesh() -> void:
	_strokes_im.clear_surfaces()
	var any := false
	for sid in _strokes:
		if (_strokes[sid] as Array).size() >= 1:
			any = true
			break
	if not any:
		return
	_strokes_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for sid in _strokes:
		var pts: Array = _strokes[sid]
		if pts.size() == 1:
			var p: Vector2 = pts[0]
			_add_quad_2d(p - Vector2(STROKE_HALF_W, 0), p + Vector2(STROKE_HALF_W, 0), STROKE_HALF_W)
		else:
			for i in pts.size() - 1:
				_add_quad_2d(pts[i], pts[i + 1], STROKE_HALF_W)
	_strokes_im.surface_end()


func _add_quad_2d(a: Vector2, b: Vector2, hw: float) -> void:
	var dir := b - a
	var n := Vector2(-dir.y, dir.x).normalized() * hw if dir.length() > 0.0005 else Vector2(0.0, hw)
	var p0 := Vector3(a.x - n.x, a.y - n.y, 0.0)
	var p1 := Vector3(a.x + n.x, a.y + n.y, 0.0)
	var p2 := Vector3(b.x + n.x, b.y + n.y, 0.0)
	var p3 := Vector3(b.x - n.x, b.y - n.y, 0.0)
	_strokes_im.surface_add_vertex(p0)
	_strokes_im.surface_add_vertex(p1)
	_strokes_im.surface_add_vertex(p2)
	_strokes_im.surface_add_vertex(p0)
	_strokes_im.surface_add_vertex(p2)
	_strokes_im.surface_add_vertex(p3)


func _hot_tap_running_in_room() -> bool:
	if app == null or app.house == null:
		return false
	var my_room := _room_root(prop)
	for b: Node in app.house.behaviours:
		if b.has_meta("room") and b.get_meta("room") == my_room and "water" in b and b.water is Water:
			if (b.water as Water).flow > 0.1 and "handles" in b:
				for k: Knob in b.handles:
					if "hot" in String(k.part.name).to_lower() and absf(k.angle) > 0.12:
						return true
	return false


func _check_wipers() -> void:
	if steam_level <= 0.01 and _strokes.is_empty():
		return
	if app and app.player:
		for c: XRController3D in app.player.hands:
			var palm := c.global_transform * Hands.PALM
			wipe_at(palm, 0.075)
	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Cloth and (h as Cloth).rag and (h as Cloth).loose:
			wipe_at((h as Cloth).where(), 0.095)
		elif h is Carried and (h as Carried).holder != null:
			var nm := String(h.part.name).to_lower()
			if "towel" in nm or "tissue" in nm or "paper" in nm:
				wipe_at((h as Carried).body.global_position, 0.09)


func _physics_process(dt: float) -> void:
	if glass_mesh == null or app == null or app.head == null:
		return
	_update_mirror_plane()

	# Hot bathroom tap steams the mirror glass up; otherwise condensation slowly clears:
	if _hot_tap_running_in_room():
		if steam_level < 0.98:
			_fill_fog_uniformly(dt * 0.22)
	elif steam_level > 0.005:
		_fill_fog_uniformly(-dt * 0.025)

	_check_wipers()
	if _fog_dirty:
		_fog_dirty = false
		_fog_tex.update(_fog_img)
		_fog_quad.visible = steam_level > 0.012

	var eye: Vector3 = (app.head as Node3D).global_position
	var eye_rel: Vector3 = eye - _mirror_origin
	var in_front: bool = eye_rel.dot(_mirror_normal) > 0.04 and eye_rel.length() <= ACTIVE_RANGE
	if not in_front:
		active_reflection = false
		_refl_root.visible = false
		return

	active_reflection = true
	_refl_root.visible = true
	_sync_uniforms()

	var refl := reflection_transform()
	_refl_head.global_transform = refl * (app.head as Node3D).global_transform

	for entry: Dictionary in _refl_hands:
		var c: XRController3D = entry.controller
		var src_skel: Skeleton3D = entry.src_skel
		var dst_root: Node3D = entry.dst_root
		var dst_skel: Skeleton3D = entry.dst_skel
		var skin_mat: ShaderMaterial = entry.skin_mat
		var prop_proxy: MeshInstance3D = entry.prop_mesh
		var prop_mat: ShaderMaterial = entry.prop_mat

		skin_mat.set_shader_parameter("singe", float(app.player.hand_singe.get(c, 0.0)))
		dst_root.global_transform = refl * src_skel.get_parent_node_3d().global_transform
		if dst_skel and src_skel:
			var n_bones := mini(src_skel.get_bone_count(), dst_skel.get_bone_count())
			for b in n_bones:
				dst_skel.set_bone_pose(b, src_skel.get_bone_pose(b))

		var held: Variant = app.grabber.holding.get(c, {}).get("thing", null)
		if held is Carried:
			var seen_node := (held as Carried).seen()
			var src_mi: MeshInstance3D = seen_node as MeshInstance3D
			if src_mi == null:
				var found := seen_node.find_children("*", "MeshInstance3D", true, false)
				src_mi = found[0] if not found.is_empty() else null
			if src_mi != null and src_mi.mesh != null:
				prop_proxy.mesh = src_mi.mesh
				var col := Color.WHITE
				if src_mi.material_override is StandardMaterial3D:
					col = (src_mi.material_override as StandardMaterial3D).albedo_color
				elif src_mi.mesh.get_surface_count() > 0 and src_mi.mesh.surface_get_material(0) is StandardMaterial3D:
					col = (src_mi.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color
				prop_mat.set_shader_parameter("base_color", col)
				prop_proxy.global_transform = refl * src_mi.global_transform
				prop_proxy.visible = true
			else:
				prop_proxy.visible = false
		else:
			prop_proxy.visible = false


func tidy() -> void:
	_strokes.clear()
	stroke_points_count = 0
	if _strokes_im:
		_strokes_im.clear_surfaces()
	if _fog_img:
		_fog_img.fill(Color(0, 0, 0, 1))
		_fog_tex.update(_fog_img)
	steam_level = 0.0
	if _fog_quad:
		_fog_quad.visible = false
