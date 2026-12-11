# Behaviour "mirror": zero-lag 3D planar stereo mirror with full-room reflection, steam fogging and lipstick drawing.
#
# Why true 3D planar reflection instead of a SubViewport camera:
#   - Every reflected mesh (full 3D room furniture/walls/pictures, all nearby or flying/thrown Carried props
#     with their real textures & colours, both 4-fingered yellow cel-outlined VR hands with live finger curls,
#     pointing & thumbs-up poses, and your sculpted Simpsons bust) is transformed by the exact planar reflection
#     matrix (I - 2 n ⊗ n) across the live mirror plane (supporting swinging medicine-cabinet doors!) and
#     projected per-eye along each stereo camera's sight ray onto the inner mirror glass surface.
#   - Gives true binocular stereo depth behind the glass, 0.0 ms latency, zero wall-behind-mirror Z-fighting,
#     strict clipping inside the inner glass bezel (never spilling onto wooden frames!), and zero GPU cost
#     whenever you aren't standing in front of that mirror!
#   - Running a hot tap in the same bathroom steams up the glass; wiping with a VR hand, cloth towel,
#     paper sheet, or pulled tissue clears streaks in the steam and erases lipstick drawings!
extends Node3D

const GROUP := "mirrors"
const ACTIVE_RANGE := 3.6
const FOG_RES := 48
const STROKE_HALF_W := 0.0034
const STROKE_STEP_M := 0.0016
const MAX_DYNAMIC_PROPS := 20
const HOLD_FRAMES := 16       # frames the reflection stays on after it stops being wanted, as RoomView.HIDE_AFTER: no flicker at a doorway
const SLACK_M := 0.3          # metres further it may go before an active reflection switches off
const SLACK_TAN := 0.3        # and how much wider the view is for it, so a turn of the head at the edge doesn't flip it
const CULL_GROW := 0.1        # metres the glass is grown by when culling what it shows: for half the eyes' spacing, the
                              # head's moves until the next cull (CULL_MOVE) and the headset's late turn of the view
const CULL_MOVE := 0.03       # metres the eye moves before the reflected room is culled again

const REFLECT_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 base_color : source_color = vec3(1.0, 0.85, 0.06);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float has_tex = 0.0;
uniform float singe : hint_range(0.0, 1.0) = 0.0;
uniform float is_outline = 0.0;
uniform float ink_push = 0.0042;
// The glass: columns are its across (u), up (v) and out (normal) directions and its middle. One
// matrix instead of four vectors, so a swinging cabinet door sets one value per material a frame.
uniform mat4 mirror_frame = mat4(1.0);
uniform vec2 mirror_half = vec2(0.25, 0.32);
uniform float mirror_round = 0.0;
uniform float clarity : hint_range(0.0, 1.0) = 1.0;
// 1: the colour comes from the mesh's vertices too, as on the room's merged StaticBatch; 2: they are sRGB.
uniform float use_vcol = 0.0;

varying vec2 v_glass_uv;
varying vec2 v_uv;
varying float v_valid;
varying float v_w_side;
varying vec3 v_local_pos;
varying vec3 v_col;

void vertex() {
	v_local_pos = VERTEX;
	v_uv = UV;
	v_col = COLOR.rgb;
	if (use_vcol > 1.5 && !OUTPUT_IS_SRGB) {   // as StandardMaterial3D does with vertex_color_is_srgb
		v_col = mix(pow((v_col + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), v_col * (1.0 / 12.92), lessThan(v_col, vec3(0.04045)));
	}
	vec3 mirror_u = mirror_frame[0].xyz;
	vec3 mirror_v = mirror_frame[1].xyz;
	vec3 mirror_origin = mirror_frame[3].xyz;
	vec3 pos = VERTEX + NORMAL * (ink_push * is_outline);
	vec3 w_pos = (MODEL_MATRIX * vec4(pos, 1.0)).xyz;
	vec3 eye_pos = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 m_norm = normalize(mirror_frame[2].xyz);

	float eye_side = dot(eye_pos - mirror_origin, m_norm);
	float w_side = dot(w_pos - mirror_origin, m_norm);
	v_w_side = w_side;
	v_valid = (eye_side > 0.02) ? 1.0 : -1.0;

	vec3 w_safe = w_pos - m_norm * max(w_side + 0.004, 0.0);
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

	// Depth-order reflected geometry (out to 15 m deep!) inside a 6.2 mm skin right in front of the glass
	// so walls behind the mirror never occlude it while steam fog (7.4 mm), lipstick drawings (8.4 mm),
	// and real hands/props in front naturally occlude the reflection up close and far away alike:
	float lift = clamp(0.0060 - len_ray * 0.00038 - is_outline * 0.00022, 0.0002, 0.0062);
	vec3 g_ordered = glass_pt - ray_dir * lift;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(g_ordered, 1.0);
}

void fragment() {
	if (v_valid < 0.0 || v_w_side > -0.012) {
		discard;
	}
	if (mirror_round > 0.5) {
		if (dot(v_glass_uv, v_glass_uv) > 0.985) {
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
		vec3 tex_rgb = (has_tex > 0.5) ? texture(albedo_tex, v_uv).rgb : vec3(1.0);
		vec3 col = base_color * tex_rgb;
		if (use_vcol > 0.5) {
			col *= v_col;
		}
		if (singe > 0.001) {
			float tip_bias = smoothstep(-0.02, 0.11, length(v_local_pos));
			float blotch = clamp(singe * (0.55 + 0.65 * tip_bias), 0.0, 1.0);
			col = mix(col, vec3(0.13, 0.10, 0.09), blotch * 0.88);
		}
		vec3 tinted = mix(col, vec3(0.78, 0.90, 0.95), 0.07);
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

# Shared by every mirror, so each shader is compiled once (shaders() below).
static var _reflect_shader: Shader
static var _fog_shader: Shader
static var _lipstick_paint: StandardMaterial3D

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
var _shared_ink_mat: ShaderMaterial
var _refl_root: Node3D
var _refl_room_root: Node3D
var _refl_head: Node3D
var _refl_torso: Node3D
var _refl_hands: Array[Dictionary] = []   # {controller, src_skel, dst_root, dst_skel, skin_mat, bones, parents, singe}
var _dyn_proxies: Array[MeshInstance3D] = []
# The room's meshes and their reflected copies, side by side. Typed arrays: this runs every frame.
var _pair_src: Array[MeshInstance3D] = []
var _pair_dst: Array[MeshInstance3D] = []
var _pair_moving := PackedByteArray()     # 1 where the source can move (a door, a tap), so is followed every frame
var _pair_ball := PackedVector4Array()    # each copy's bounding ball, where it is reflected: middle, and radius in w
var _pair_seen := PackedByteArray()       # 1 where that ball is in the view through the glass (_glass_view)
var _cull_eye := Vector3.INF              # where the eye was when they were last culled
var _cull_planes: Array[Plane] = []
var _room_carried: Array[Carried] = []
var _room_built := false
var _my_room_name := ""
var _last_refl := Transform3D(Basis.IDENTITY, Vector3.INF)
var _mat_cache := {}                      # texture id -> {colour and flags as one int -> ShaderMaterial}
var _all_mats: Array[ShaderMaterial] = []
var _off_for := 0                         # frames the reflection has not been wanted while still on

var _fog_quad: MeshInstance3D
var _fog_px := PackedFloat32Array()       # the steam, 0 clear to 1 white, one float a texel: worked on here, sent to _fog_img to draw
var _fog_img: Image
var _fog_tex: ImageTexture
var _fog_is_uniform := true
var _fog_dirty := false
var _fog_time := 0.0
var _fog_change := 0.0
var _uniform_transform := Transform3D.IDENTITY
var _uniform_count := 0
var _uniform_clarity := -1.0
var _room_taps: Array[Node] = []
var _found_taps := false

var _strokes_mesh: MeshInstance3D
var _strokes_am: ArrayMesh
var _strokes := {}   # int stroke_id -> Array[Vector2] in local (u, v) metres
var _stroke_tris := PackedVector3Array()   # every stroke's triangles, as drawn
var _stroke_room := 0                      # vertices the drawn mesh has room for; the rest are empty triangles


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop
	var my_room := _room_root(prop)
	_my_room_name = String(my_room.name) if my_room != null else ""
	add_to_group(GROUP)
	_bootstrap_vcr_if_needed()
	_find_glass_surface()
	if glass_mesh == null:
		set_physics_process(false)
		set_process(false)
		return

	_shader = shaders()[0]
	_shared_ink_mat = _make_refl_mat(Color.BLACK, true)

	_build_reflected_avatars()
	# The shader projects these meshes onto the glass from behind the wall.
	for reflected: MeshInstance3D in _refl_root.find_children("*", "MeshInstance3D", true, false):
		reflected.ignore_occlusion_culling = true
	_build_fog_and_strokes()
	_update_mirror_plane()
	_sync_uniforms()
	_refl_root.visible = false
	_ensure_room_reflection.call_deferred()


# The reflection's and the steam's shaders, made once for every mirror. The house's shader warm-up
# should draw these very ones (house.gd _prewarm_shaders), not copies made from the same code.
static func shaders() -> Array[Shader]:
	if _reflect_shader == null:
		_reflect_shader = Shader.new()
		_reflect_shader.code = REFLECT_SHADER
		_fog_shader = Shader.new()
		_fog_shader.code = FOG_SHADER
	return [_reflect_shader, _fog_shader]


func _bootstrap_vcr_if_needed() -> void:
	if app == null or app.house == null:
		return
	if ResourceLoader.exists("res://behaviours/vcr.gd"):
		var vcr_script: Variant = load("res://behaviours/vcr.gd")
		if vcr_script != null:
			vcr_script.ensure_attached(app)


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

	var outer_su := absf(box.size.dot(_local_u.abs())) * 0.5
	var outer_sv := absf(box.size.dot(_local_v.abs())) * 0.5

	# Measure the inner blue mirror-glass vertices so wooden frames & bezels never receive reflection, fog or lipstick!
	var g_min := Vector2(INF, INF)
	var g_max := Vector2(-INF, -INF)
	var g_hits := 0
	for s in glass_mesh.mesh.get_surface_count():
		var bmat := _active_base_material(glass_mesh, s)
		var base_c := bmat.albedo_color if bmat != null else Color.WHITE
		var img: Image = null
		if bmat != null and bmat.albedo_texture != null:
			img = bmat.albedo_texture.get_image()
		var arr := glass_mesh.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var surface_is_glass := img == null and base_c.b > base_c.r * 1.10 and base_c.b > 0.45
		for vi in verts.size():
			var is_glass := surface_is_glass
			if not is_glass and img != null and vi < uvs.size():
				var uv := uvs[vi]
				var px := clampi(int(fposmod(uv.x, 1.0) * float(img.get_width() - 1)), 0, img.get_width() - 1)
				var py := clampi(int(fposmod(uv.y, 1.0) * float(img.get_height() - 1)), 0, img.get_height() - 1)
				var c := img.get_pixel(px, py) * base_c
				is_glass = c.b > c.r * 1.10 and c.g > c.r * 1.02 and c.b > 0.42
			if is_glass:
				var rel := verts[vi] - _local_center
				var pu := rel.dot(_local_u)
				var pv := rel.dot(_local_v)
				g_min = g_min.min(Vector2(pu, pv))
				g_max = g_max.max(Vector2(pu, pv))
				g_hits += 1

	var max_bezel_share := 0.80 if is_round else 0.93
	var su := outer_su * max_bezel_share
	var sv := outer_sv * max_bezel_share
	if g_hits >= 4:
		var measured_u := (g_max.x - g_min.x) * 0.5
		var measured_v := (g_max.y - g_min.y) * 0.5
		if measured_u > outer_su * 0.35 and measured_v > outer_sv * 0.35:
			var mid_uv := (g_min + g_max) * 0.5
			_local_center += _local_u * mid_uv.x + _local_v * mid_uv.y
			su = minf(measured_u * 0.985, outer_su * (0.83 if is_round else 0.96))
			sv = minf(measured_v * 0.985, outer_sv * (0.83 if is_round else 0.96))
	half_size = Vector2(maxf(su, 0.08), maxf(sv, 0.08))


static func _active_base_material(mi: MeshInstance3D, surf_idx: int) -> BaseMaterial3D:
	if mi.material_override is BaseMaterial3D:
		return mi.material_override as BaseMaterial3D
	if surf_idx < mi.get_surface_override_material_count():
		var ov := mi.get_surface_override_material(surf_idx)
		if ov is BaseMaterial3D:
			return ov as BaseMaterial3D
	if mi.mesh != null and surf_idx < mi.mesh.get_surface_count():
		var sm := mi.mesh.surface_get_material(surf_idx)
		if sm is BaseMaterial3D:
			return sm as BaseMaterial3D
	return null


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


func _make_refl_mat(colour: Color, outline := false, tex: Texture2D = null, vcol := 0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("base_color", colour)
	m.set_shader_parameter("is_outline", 1.0 if outline else 0.0)
	m.set_shader_parameter("use_vcol", float(vcol))
	if tex != null and not outline:
		m.set_shader_parameter("albedo_tex", tex)
		m.set_shader_parameter("has_tex", 1.0)
	else:
		m.set_shader_parameter("has_tex", 0.0)
	_all_mats.append(m)
	return m


# One reflection material per look (colour, picture, vertex colours, outline). Looked up for every
# reflected prop every frame, so the key is plain ints, not a formatted string.
func _cached_surface_mat(bmat: BaseMaterial3D, with_outline: bool) -> ShaderMaterial:
	var col := bmat.albedo_color if bmat != null else Color.WHITE
	var tex: Texture2D = bmat.albedo_texture if bmat != null else null
	var vcol := 0
	if bmat != null and bmat.vertex_color_use_as_albedo:
		vcol = 2 if bmat.vertex_color_is_srgb else 1
	var tex_id := tex.get_instance_id() if tex != null else 0
	var key := (col.to_rgba32() << 3) | (vcol << 1) | (1 if with_outline else 0)
	var by_tex: Dictionary = _mat_cache.get(tex_id, {})
	var sm: ShaderMaterial = by_tex.get(key)
	if sm != null:
		return sm
	sm = _make_refl_mat(col, false, tex, vcol)
	if with_outline and _shared_ink_mat != null:
		sm.next_pass = _shared_ink_mat
	by_tex[key] = sm
	_mat_cache[tex_id] = by_tex
	return sm


# Gives `dst` the mesh of `src` and its reflection materials. Only what changed is set: setting a
# material again, even the same one, makes the renderer redo the instance.
func _apply_refl_materials(dst: MeshInstance3D, src: MeshInstance3D, with_outline: bool) -> void:
	if src.mesh == null:
		return
	if dst.mesh != src.mesh:
		dst.mesh = src.mesh
	var n_surf := src.mesh.get_surface_count()
	if n_surf <= 1:
		var m := _cached_surface_mat(_active_base_material(src, 0), with_outline)
		if dst.material_override != m:
			dst.material_override = m
	else:
		if dst.material_override != null:
			dst.material_override = null
		for s in n_surf:
			var m := _cached_surface_mat(_active_base_material(src, s), with_outline)
			if dst.get_surface_override_material(s) != m:
				dst.set_surface_override_material(s, m)


static func _belongs_to_carried(n: Node) -> bool:
	var cur := n
	while cur != null and cur.name != "House":
		if cur.has_meta("carried") or cur is RigidBody3D and cur.has_meta("holdable"):
			return true
		cur = cur.get_parent()
	return false


func _is_auxiliary_visual(mi: MeshInstance3D) -> bool:
	if mi == glass_mesh or (glass_mesh != null and glass_mesh.is_ancestor_of(mi)):
		return true
	if _refl_root != null and _refl_root.is_ancestor_of(mi):
		return true
	var nm := String(mi.name)
	if nm.begins_with("Ink") or nm == "mirror steam fog" or nm == "lipstick strokes":
		return true
	if app and app.house:   # every outline of the house wears one of these two: quicker than looking through its lists of them
		if mi.material_override == app.house.ink_material or mi.material_override == app.house.line_material:
			return true
	if mi.material_override is ShaderMaterial:
		var sh: Shader = (mi.material_override as ShaderMaterial).shader
		if sh != null and (sh.resource_path.ends_with("ink.gdshader") or sh.resource_path.ends_with("line.gdshader")):
			return true
	return false


static func _belongs_to_moving(n: Node) -> bool:
	var cur := n
	while cur != null and cur.name != "House":
		var ex := House.extras(cur)
		if ex.has("hinge") or ex.has("slide") or ex.has("spin") or ex.has("knob") or ex.has("button") or ex.has("swings") or ex.has("cloth") or ex.get("tag", "") == "moves":
			return true
		cur = cur.get_parent()
	return false


func _ensure_room_reflection() -> void:
	if _room_built or _refl_room_root == null:
		return
	_room_built = true
	var room := _room_root(prop)
	if room == null:
		return
	_room_carried.clear()
	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Carried and (h as Carried).body != null:
			var c := h as Carried
			var seen_n := c.seen()
			if room.is_ancestor_of(c) or (seen_n != null and room.is_ancestor_of(seen_n)):
				_room_carried.append(c)
	for mi: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.visible or _is_auxiliary_visual(mi) or _belongs_to_carried(mi):
			continue
		if mi.get_meta("batched", false):   # merged into the room's StaticBatch, which is reflected instead: once is enough
			continue
		var kind: String = String(House.extras(mi).get("kind", "prop"))
		if kind in ["sky", "beyond"]:
			continue
		var clone := MeshInstance3D.new()
		clone.ignore_occlusion_culling = true
		clone.name = "refl_room_" + String(mi.name)
		_apply_refl_materials(clone, mi, false)
		_refl_room_root.add_child(clone)
		_pair_src.append(mi)
		_pair_dst.append(clone)
		_pair_moving.append(1 if _belongs_to_moving(mi) else 0)
		_pair_ball.append(Vector4.ZERO)
		_pair_seen.append(1)
	_last_refl = Transform3D(Basis.IDENTITY, Vector3.INF)
	_sync_uniforms()


func _build_reflected_avatars() -> void:
	_refl_root = Node3D.new()
	_refl_root.name = "mirror reflection 3d"
	_refl_root.top_level = true
	add_child(_refl_root)

	_refl_room_root = Node3D.new()
	_refl_room_root.name = "reflected room"
	_refl_root.add_child(_refl_room_root)

	# 1. Sculpted Simpsons cartoon head + brow + nose + ears + hair loops + white polo shirt torso:
	_refl_head = Node3D.new()
	_refl_head.name = "reflected head"
	_refl_root.add_child(_refl_head)

	var head_ink := _shared_ink_mat
	var head_skin := _make_refl_mat(Player.HAND_COLOR, false)
	head_skin.next_pass = head_ink

	var h_st := SurfaceTool.new()
	h_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var dome := CapsuleMesh.new()
	dome.radius = 0.090
	dome.height = 0.255
	dome.radial_segments = 16
	dome.rings = 6
	h_st.append_from(dome, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.022, 0.015)))

	var brow := CapsuleMesh.new()
	brow.radius = 0.023
	brow.height = 0.132
	brow.radial_segments = 10
	brow.rings = 4
	h_st.append_from(brow, 0, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.0, 0.048, -0.068)))

	var muzzle := SphereMesh.new()
	muzzle.radius = 0.076
	muzzle.height = 0.102
	muzzle.radial_segments = 14
	muzzle.rings = 6
	h_st.append_from(muzzle, 0, Transform3D(Basis.IDENTITY.scaled(Vector3(1.04, 0.92, 1.12)), Vector3(0.0, -0.056, -0.032)))

	var nose := CapsuleMesh.new()
	nose.radius = 0.018
	nose.height = 0.072
	nose.radial_segments = 10
	nose.rings = 4
	h_st.append_from(nose, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, -0.006, -0.092)))

	var ear := SphereMesh.new()
	ear.radius = 0.021
	ear.height = 0.046
	ear.radial_segments = 10
	ear.rings = 5
	for ex in [-0.092, 0.092]:
		h_st.append_from(ear, 0, Transform3D(Basis.IDENTITY.scaled(Vector3(0.65, 1.0, 0.9)), Vector3(ex, -0.008, 0.012)))

	var cranium := MeshInstance3D.new()
	cranium.mesh = h_st.commit()
	cranium.material_override = head_skin
	_refl_head.add_child(cranium)

	var hair_st := SurfaceTool.new()
	hair_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hair_loop := TorusMesh.new()
	hair_loop.inner_radius = 0.036
	hair_loop.outer_radius = 0.044
	hair_loop.rings = 12
	hair_loop.ring_segments = 6
	for hz in [-0.006, 0.030]:
		var h_basis := Basis(Vector3.RIGHT, deg_to_rad(80.0))   # arches in the ear-to-ear (XY) plane
		hair_st.append_from(hair_loop, 0, Transform3D(h_basis, Vector3(0.0, 0.128, hz)))
	var side_hair := BoxMesh.new()
	side_hair.size = Vector3(0.008, 0.026, 0.026)
	for sx in [-0.089, 0.089]:
		hair_st.append_from(side_hair, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.25), Vector3(sx, 0.030, 0.014)))
	var hair_mi := MeshInstance3D.new()
	hair_mi.name = "Hair"
	hair_mi.mesh = hair_st.commit()
	hair_mi.material_override = _make_refl_mat(Color(0.08, 0.06, 0.07), false)
	_refl_head.add_child(hair_mi)

	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.032
	eye_mesh.height = 0.064
	eye_mesh.radial_segments = 12
	eye_mesh.rings = 7
	var eye_mat := _make_refl_mat(Color(0.99, 0.99, 0.97), false)
	eye_mat.next_pass = head_ink
	var pupil_mesh := SphereMesh.new()
	pupil_mesh.radius = 0.0075
	pupil_mesh.height = 0.015
	var pupil_mat := _make_refl_mat(Color(0.07, 0.05, 0.05), false)

	for x_side in [-0.029, 0.029]:
		var eyeball := MeshInstance3D.new()
		eyeball.mesh = eye_mesh
		eyeball.material_override = eye_mat
		eyeball.position = Vector3(x_side, 0.018, -0.074)
		_refl_head.add_child(eyeball)

		var pupil := MeshInstance3D.new()
		pupil.mesh = pupil_mesh
		pupil.material_override = pupil_mat
		pupil.position = Vector3(x_side * 0.96, 0.018, -0.104)
		_refl_head.add_child(pupil)

	_refl_torso = Node3D.new()
	_refl_torso.name = "reflected torso"
	_refl_root.add_child(_refl_torso)

	var neck_mi := MeshInstance3D.new()
	var neck_cyl := CylinderMesh.new()
	neck_cyl.top_radius = 0.050
	neck_cyl.bottom_radius = 0.058
	neck_cyl.height = 0.12
	neck_cyl.radial_segments = 12
	neck_mi.mesh = neck_cyl
	neck_mi.material_override = head_skin
	neck_mi.position = Vector3(0.0, 0.135, 0.012)
	_refl_torso.add_child(neck_mi)

	var shirt_st := SurfaceTool.new()
	shirt_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shoulders := CapsuleMesh.new()
	shoulders.radius = 0.088
	shoulders.height = 0.39
	shoulders.radial_segments = 12
	shoulders.rings = 4
	shirt_st.append_from(shoulders, 0, Transform3D(Basis(Vector3.FORWARD, PI * 0.5).scaled(Vector3(1.0, 1.0, 0.72)), Vector3(0.0, 0.035, 0.015)))
	var chest := CylinderMesh.new()
	chest.top_radius = 0.138
	chest.bottom_radius = 0.130
	chest.height = 0.24
	chest.radial_segments = 14
	shirt_st.append_from(chest, 0, Transform3D(Basis.IDENTITY.scaled(Vector3(1.15, 1.0, 0.76)), Vector3(0.0, -0.06, 0.015)))
	var collar_wing := BoxMesh.new()
	collar_wing.size = Vector3(0.052, 0.036, 0.082)
	for side_s in [-1.0, 1.0]:
		var cb := Basis(Vector3.UP, side_s * deg_to_rad(24.0)) * Basis(Vector3.FORWARD, side_s * deg_to_rad(-18.0))
		shirt_st.append_from(collar_wing, 0, Transform3D(cb, Vector3(side_s * 0.054, 0.095, -0.010)))
	var shirt_mi := MeshInstance3D.new()
	shirt_mi.mesh = shirt_st.commit()
	var shirt_mat := _make_refl_mat(Color(0.96, 0.96, 0.98), false)
	shirt_mat.next_pass = head_ink
	shirt_mi.material_override = shirt_mat
	_refl_torso.add_child(shirt_mi)

	# 2. Pool for reflected loose props (held, sitting on the vanity, OR flying mid-air after being thrown!):
	for i in MAX_DYNAMIC_PROPS:
		var proxy := MeshInstance3D.new()
		proxy.name = "reflected_prop_%d" % i
		proxy.visible = false
		_refl_root.add_child(proxy)
		_dyn_proxies.append(proxy)

	# 3. Both 4-fingered skeletal yellow VR hands with live finger curl, pointing & thumbs-up tracking:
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
		clone_scene.set_script(null)   # disable XRToolsHand polling; we copy post-modifier bone poses directly!
		var anim_player := clone_scene.find_child("AnimationPlayer", true, false)
		if anim_player:
			anim_player.queue_free()
		var anim_tree := clone_scene.find_child("AnimationTree", true, false)
		if anim_tree:
			anim_tree.active = false
			anim_tree.queue_free()
		clone_scene.name = "reflected_%s_hand" % side
		_refl_root.add_child(clone_scene)

		var dst_skel := clone_scene.find_child("Skeleton3D", true, false) as Skeleton3D
		# The bones copied each frame (_sync_hand_skeleton), worked out once: all but the little finger,
		# which the cartoon hand doesn't have (its metacarpal is shrunk to nothing).
		var bones := PackedInt32Array()
		var parents := PackedInt32Array()
		if dst_skel != null:
			for b in dst_skel.get_bone_count():
				if dst_skel.get_bone_name(b).begins_with("Little_Metacarpal"):
					dst_skel.set_bone_pose_scale(b, Vector3.ONE * 0.001)
			for b in mini(src_skel.get_bone_count(), dst_skel.get_bone_count()):
				if not src_skel.get_bone_name(b).begins_with("Little_"):
					bones.append(b)
					parents.append(src_skel.get_bone_parent(b))
					dst_skel.set_bone_pose_scale(b, Vector3.ONE)
		var skin_mat := _make_refl_mat(Player.HAND_COLOR, false)
		skin_mat.next_pass = _shared_ink_mat
		for mi: MeshInstance3D in clone_scene.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = skin_mat

		_refl_hands.append({
			"controller": c,
			"src_skel": src_skel,
			"dst_root": clone_scene,
			"dst_skel": dst_skel,
			"skin_mat": skin_mat,
			"bones": bones,
			"parents": parents,
			"singe": -1.0,
		})


func _build_fog_and_strokes() -> void:
	_fog_px.resize(FOG_RES * FOG_RES)   # all clear
	_fog_img = Image.create_from_data(FOG_RES, FOG_RES, false, Image.FORMAT_RF, _fog_px.to_byte_array())
	_fog_tex = ImageTexture.create_from_image(_fog_img)

	_fog_quad = MeshInstance3D.new()
	_fog_quad.name = "mirror steam fog"
	var qm := QuadMesh.new()
	qm.size = half_size * 2.0
	_fog_quad.mesh = qm
	var fmat := ShaderMaterial.new()
	fmat.shader = shaders()[1]
	fmat.set_shader_parameter("fog_tex", _fog_tex)
	fmat.set_shader_parameter("round_mask", 1.0 if is_round else 0.0)
	_fog_quad.material_override = fmat
	var local_basis := Basis(_local_u, _local_v, _local_normal).orthonormalized()
	_fog_quad.transform = Transform3D(local_basis, _local_center + _local_normal * 0.0074)
	_fog_quad.ignore_occlusion_culling = true
	_fog_quad.visible = false
	glass_mesh.add_child(_fog_quad)

	_strokes_am = ArrayMesh.new()
	# Strokes stay on the glass. Its box is given, as the mesh grows in place and wouldn't update its own.
	_strokes_am.custom_aabb = AABB(Vector3(-half_size.x, -half_size.y, 0.0), Vector3(half_size.x, half_size.y, 0.0) * 2.0).grow(0.01)
	_strokes_mesh = MeshInstance3D.new()
	_strokes_mesh.name = "lipstick strokes"
	_strokes_mesh.set_meta("no_ink", true)
	_strokes_mesh.mesh = _strokes_am
	_strokes_mesh.ignore_occlusion_culling = true
	_strokes_mesh.extra_cull_margin = 0.5
	if _lipstick_paint == null:
		_lipstick_paint = StandardMaterial3D.new()
		_lipstick_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lipstick_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		_lipstick_paint.albedo_color = Color("#D91E36")
	_strokes_mesh.material_override = _lipstick_paint
	_strokes_mesh.transform = Transform3D(local_basis, _local_center + _local_normal * 0.0084)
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
	var pose := glass_mesh.global_transform
	var moved := not pose.is_equal_approx(_uniform_transform)
	var steam_changed := not is_equal_approx(clar, _uniform_clarity)
	var start := 0 if moved or steam_changed else _uniform_count
	var frame := Projection(Transform3D(Basis(_mirror_u, _mirror_v, _mirror_normal), _mirror_origin))   # the shader's mirror_frame
	for i in range(start, _all_mats.size()):
		var m := _all_mats[i]
		if moved or i >= _uniform_count:
			m.set_shader_parameter("mirror_frame", frame)
			if i >= _uniform_count:   # these two never change
				m.set_shader_parameter("mirror_half", half_size)
				m.set_shader_parameter("mirror_round", 1.0 if is_round else 0.0)
		if steam_changed or i >= _uniform_count:
			m.set_shader_parameter("clarity", clar)
	_uniform_transform = pose
	_uniform_count = _all_mats.size()
	_uniform_clarity = clar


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
	if not pts.is_empty() and (pts[pts.size() - 1] as Vector2).distance_to(pt) < STROKE_STEP_M:
		return false
	pts.append(pt)
	stroke_points_count += 1
	_add_stroke_tris(_point_tris(pts, pts.size() - 1))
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


# The steam is worked on in _fog_px, a plain array of floats: much quicker in GDScript than an
# Image's get_pixel and set_pixel. _physics_process sends it to the texture when it changed.
func _paint_fog_circle(uv_center: Vector2, uv_rad: float, target_val: float, add_mode: bool) -> void:
	var cx := uv_center.x * float(FOG_RES - 1)
	var cy := uv_center.y * float(FOG_RES - 1)
	var r_px := maxf(uv_rad * float(FOG_RES), 1.8)
	var x0 := maxi(0, floori(cx - r_px - 1.0))
	var x1 := mini(FOG_RES - 1, ceili(cx + r_px + 1.0))
	var y0 := maxi(0, floori(cy - r_px - 1.0))
	var y1 := mini(FOG_RES - 1, ceili(cy + r_px + 1.0))
	var change := 0.0
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(float(x) - cx, float(y) - cy).length()
			if d <= r_px:
				var cur := _fog_px[y * FOG_RES + x]
				var falloff := 1.0 - smoothstep(r_px * 0.45, r_px, d)
				var next_v := clampf(cur + target_val * falloff, 0.0, 1.0) if add_mode else lerpf(cur, target_val, falloff)
				if cur != next_v:
					change += next_v - cur
					_fog_px[y * FOG_RES + x] = next_v
	if change != 0:
		_fog_is_uniform = false
		steam_level = clampf(steam_level + change / float(FOG_RES * FOG_RES), 0.0, 1.0)
		_fog_dirty = true


func _fill_fog_uniformly(delta_fog: float) -> void:
	if _fog_is_uniform:
		steam_level = clampf(steam_level + delta_fog, 0.0, 1.0)
		_fog_px.fill(steam_level)
		_fog_dirty = true
		return
	var sum := 0.0
	for i in _fog_px.size():
		var v := clampf(_fog_px[i] + delta_fog, 0.0, 1.0)
		_fog_px[i] = v
		sum += v
	steam_level = sum / float(FOG_RES * FOG_RES)
	_fog_is_uniform = sum == 0.0 or sum == float(FOG_RES * FOG_RES)
	_fog_dirty = true


# Lipstick. A new point only adds its own triangles to the end of the drawn mesh (_add_stroke_tris);
# all of it is made again only when a wipe takes points away. Redrawing every stroke for each new
# point cost more the longer the drawing got: milliseconds a tick after a minute of drawing.
func _rebuild_strokes_mesh() -> void:
	_stroke_tris.clear()
	for sid in _strokes:
		var pts: Array = _strokes[sid]
		for i in pts.size():
			_stroke_tris.append_array(_point_tris(pts, i))
	_upload_strokes()


# What point `i` of a stroke adds: the bar from the point before it, then a round dot on it.
func _point_tris(pts: Array, i: int) -> PackedVector3Array:
	var tris := PackedVector3Array()
	if i > 0:
		_add_quad_2d(tris, pts[i - 1], pts[i], STROKE_HALF_W)
	_add_disc_2d(tris, pts[i], STROKE_HALF_W)
	return tris


func _add_stroke_tris(tris: PackedVector3Array) -> void:
	var at := _stroke_tris.size()
	_stroke_tris.append_array(tris)
	if _stroke_tris.size() > _stroke_room:   # no room left: made again, with twice the room
		_upload_strokes()
	else:
		_strokes_am.surface_update_vertex_region(0, at * 12, tris.to_byte_array())


func _upload_strokes() -> void:
	_strokes_am.clear_surfaces()
	_stroke_room = 0
	if _stroke_tris.is_empty():
		return
	_stroke_room = 24 * nearest_po2(maxi(64, ceili(_stroke_tris.size() / 24.0)))   # 24 vertices a point
	var room := _stroke_tris.duplicate()
	room.resize(_stroke_room)   # the room to grow: triangles of no size, never seen
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = room
	_strokes_am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if RenderingServer.mesh_surface_get_format_vertex_stride(_strokes_am.surface_get_format(0), _stroke_room) != 12:
		_stroke_room = 0   # not stored as plain positions, so can't be added to in place: made again each time


func _add_disc_2d(out: PackedVector3Array, c: Vector2, r: float) -> void:
	var center := Vector3(c.x, c.y, 0.0)
	for k in 6:
		var a0 := TAU * float(k) / 6.0
		var a1 := TAU * float(k + 1) / 6.0
		out.append(center)
		out.append(Vector3(c.x + cos(a0) * r, c.y + sin(a0) * r, 0.0))
		out.append(Vector3(c.x + cos(a1) * r, c.y + sin(a1) * r, 0.0))


func _add_quad_2d(out: PackedVector3Array, a: Vector2, b: Vector2, hw: float) -> void:
	var dir := b - a
	var n := Vector2(-dir.y, dir.x).normalized() * hw if dir.length() > 0.0004 else Vector2(0.0, hw)
	var p0 := Vector3(a.x - n.x, a.y - n.y, 0.0)
	var p1 := Vector3(a.x + n.x, a.y + n.y, 0.0)
	var p2 := Vector3(b.x + n.x, b.y + n.y, 0.0)
	var p3 := Vector3(b.x - n.x, b.y - n.y, 0.0)
	out.append_array([p0, p1, p2, p0, p2, p3])


func _hot_tap_running_in_room() -> bool:
	if app == null or app.house == null:
		return false
	if not _found_taps:
		var my_room := _room_root(prop)
		for b: Node in app.house.behaviours:
			if b.has_meta("room") and b.get_meta("room") == my_room and "handles" in b and "water" in b and b.water is Water:
				_room_taps.append(b)
		_found_taps = true
	for tap in _room_taps:
		if tap.water.flow > 0.1:
			for k: Knob in tap.handles:
				if "hot" in String(k.part.name).to_lower() and absf(k.angle) > 0.12:
					return true
	return false


func _check_wipers() -> void:
	if steam_level <= 0.01 and _strokes.is_empty():
		return
	if app and app.player:
		var holding_map: Dictionary = app.grabber.holding if (app.get("grabber") != null and "holding" in app.grabber) else {}
		for c: XRController3D in app.player.hands:
			var entry: Variant = holding_map.get(c, null)
			var held: Variant = (entry as Dictionary).get("thing", null) if entry is Dictionary else null
			if held is Carried and "lipstick" in String((held as Carried).part.name).to_lower():
				continue
			var palm := c.global_transform * Hands.PALM
			wipe_at(palm, 0.075)
	for h in get_tree().get_nodes_in_group(Water.WIPERS):
		if h is Cloth and (h as Cloth).rag and (h as Cloth).loose:
			wipe_at((h as Cloth).where(), 0.095)
		elif h is Carried and (h as Carried).holder != null:
			var nm := String(h.part.name).to_lower()
			if "towel" in nm or "tissue" in nm or "paper" in nm:
				wipe_at((h as Carried).body.global_position, 0.09)


# Copies the hand's finger pose, as posed after its modifiers, onto the reflected hand: the bones
# listed when it was made (their scale was set then too).
func _sync_hand_skeleton(src_skel: Skeleton3D, dst_skel: Skeleton3D, bones: PackedInt32Array, parents: PackedInt32Array) -> void:
	if src_skel == null or dst_skel == null:
		return
	for k in bones.size():
		var b := bones[k]
		var p := parents[k]
		var g_pose := src_skel.get_bone_global_pose(b)
		var loc := (src_skel.get_bone_global_pose(p).affine_inverse() * g_pose) if p >= 0 else g_pose
		dst_skel.set_bone_pose_position(b, loc.origin)
		dst_skel.set_bone_pose_rotation(b, loc.basis.orthonormalized().get_rotation_quaternion())


func _sync_dynamic_props(refl: Transform3D) -> void:
	var has_room_box: bool = app != null and app.house != null and app.house.view != null and bool(app.house.view.rooms.has(_my_room_name))
	var room_box: AABB = (app.house.view.rooms[_my_room_name] as AABB).grow(0.22) if has_room_box else AABB()

	var candidates: Array[Dictionary] = []
	var seen_carried := {}
	var pool: Array[Carried] = _room_carried.duplicate()
	if app and app.get("grabber") != null and "holding" in app.grabber:
		for entry in (app.grabber.holding as Dictionary).values():
			if entry is Dictionary and entry.get("thing") is Carried:
				pool.append(entry["thing"] as Carried)
	for c: Carried in pool:
		if not is_instance_valid(c) or seen_carried.has(c):
			continue
		seen_carried[c] = true
		if c.broken or c.body == null or not is_instance_valid(c.body):
			continue
		# Skip items tucked inside a shut drawer so their outlines don't ghost through drawer fronts:
		if c.seat is Slide and (c.seat as Slide).offset() < 0.04:
			continue
		var pos := c.body.global_position
		if has_room_box and c.holder == null and not room_box.has_point(pos):
			continue
		var rel := pos - _mirror_origin
		var dist := rel.length()
		if dist > ACTIVE_RANGE or rel.dot(_mirror_normal) < -0.15:
			continue
		var prio := dist
		if c.holder != null:
			prio -= 10.0
		elif not c.body.freeze:
			prio -= 5.0
		candidates.append({"carried": c, "prio": prio})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.prio) < float(b.prio))

	var slot := 0
	for item: Dictionary in candidates:
		if slot >= _dyn_proxies.size():
			break
		var seen_node := (item.carried as Carried).seen()
		if seen_node == null or not seen_node.is_visible_in_tree():
			continue
		var meshes: Array = []
		if seen_node is MeshInstance3D:
			meshes.append(seen_node)
		meshes.append_array(seen_node.find_children("*", "MeshInstance3D", true, false))
		for mi: MeshInstance3D in meshes:
			if slot >= _dyn_proxies.size():
				break
			if mi.mesh == null or mi.mesh.get_surface_count() == 0 or not mi.visible or mi.layers == 0 or _is_auxiliary_visual(mi):
				continue
			var proxy := _dyn_proxies[slot]
			_apply_refl_materials(proxy, mi, true)
			proxy.global_transform = refl * mi.global_transform
			proxy.visible = true
			slot += 1

	for i in range(slot, _dyn_proxies.size()):
		_dyn_proxies[i].visible = false


func _sync_reflection_poses() -> void:
	if glass_mesh == null or app == null or app.head == null:
		return
	var view: RoomView = app.house.view if (app.get("house") != null and app.house != null) else null
	if view != null and view.on and _my_room_name != "" and not view.drawn.has("room " + _my_room_name):
		_reflect(false)   # the room isn't drawn, so neither is its reflection: off at once
		return
	_update_mirror_plane()
	var cam := get_viewport().get_camera_3d()
	if _wanted(view, cam):
		_off_for = 0
	elif active_reflection and _off_for < HOLD_FRAMES:
		_off_for += 1
	else:
		_reflect(false)
		return

	_ensure_room_reflection()
	_reflect(true)

	var refl := reflection_transform()
	var refl_dirty := not refl.is_equal_approx(_last_refl)
	_last_refl = refl
	# Each reflected thing is drawn only if it can be seen through the glass: most of the room can't, and
	# each costs a draw. The renderer culls them only against the whole view.
	var eye: Vector3 = cam.global_position if cam != null else (app.head as Node3D).global_position
	var recull := refl_dirty or eye.distance_squared_to(_cull_eye) > CULL_MOVE * CULL_MOVE
	if recull:
		_cull_eye = eye
		_cull_planes = _glass_view(eye)
	for i in _pair_src.size():
		var src = _pair_src[i]   # untyped: a mesh can be freed (a cloth made afresh)
		if not is_instance_valid(src):
			continue
		var dst := _pair_dst[i]
		var moving := _pair_moving[i] == 1
		if refl_dirty or (moving and src.visible):   # hidden ones too when the glass moved: one may show later
			var xf: Transform3D = refl * src.global_transform
			dst.global_transform = xf
			var box := xf * dst.get_aabb()
			var mid := box.get_center()
			# Cloth (a soft body) moves its own points: its mesh's box stays where it hung when the room was
			# built, not where it is now (a towel taken off its ring and held up), so it is never left out.
			var radius := INF if src is SoftBody3D else box.size.length() * 0.5
			_pair_ball[i] = Vector4(mid.x, mid.y, mid.z, radius)
		if recull or moving:
			_pair_seen[i] = 1 if _in_view(_pair_ball[i]) else 0
		dst.visible = src.visible and _pair_seen[i] == 1

	var head_xf: Transform3D = (app.head as Node3D).global_transform
	_refl_head.global_transform = refl * head_xf
	if _refl_torso != null:
		var flat_fwd := Vector3(-head_xf.basis.z.x, 0.0, -head_xf.basis.z.z)
		if flat_fwd.length_squared() < 0.001:
			flat_fwd = Vector3.FORWARD
		var torso_basis := Basis.looking_at(flat_fwd.normalized(), Vector3.UP)
		_refl_torso.global_transform = refl * Transform3D(torso_basis, head_xf.origin - Vector3(0.0, 0.245, 0.0))

	for entry: Dictionary in _refl_hands:
		var c: XRController3D = entry.controller
		var src_skel: Skeleton3D = entry.src_skel
		var dst_root: Node3D = entry.dst_root
		var singe := float(app.player.hand_singe.get(c, 0.0))
		if singe != entry.singe:
			entry.singe = singe
			(entry.skin_mat as ShaderMaterial).set_shader_parameter("singe", singe)
		dst_root.global_transform = refl * src_skel.get_parent_node_3d().global_transform
		_sync_hand_skeleton(src_skel, entry.dst_skel, entry.bones, entry.parents)

	_sync_dynamic_props(refl)
	if refl_dirty or _uniform_count < _all_mats.size() or not is_equal_approx(clampf(1.0 - steam_level * 0.72, 0.22, 1.0), _uniform_clarity):
		_sync_uniforms()


func _reflect(on: bool) -> void:
	active_reflection = on
	_refl_root.visible = on
	if not on:
		_off_for = 0
		_cull_eye = Vector3.INF


# What can be seen through the glass from `eye`: behind the glass, and inside the four planes from the
# eye along its edges (grown by CULL_GROW, so it holds for either eye).
func _glass_view(eye: Vector3) -> Array[Plane]:
	var hu := _mirror_u * (half_size.x + CULL_GROW)
	var hv := _mirror_v * (half_size.y + CULL_GROW)
	var corners := [_mirror_origin - hu - hv, _mirror_origin + hu - hv, _mirror_origin + hu + hv, _mirror_origin - hu + hv]
	var inside := _mirror_origin + (_mirror_origin - eye).normalized()   # straight through the middle of the glass
	var planes: Array[Plane] = [Plane(-_mirror_normal, _mirror_origin)]
	for k in 4:
		var side := Plane(eye, corners[k], corners[(k + 1) % 4])
		planes.append(side if side.distance_to(inside) > 0.0 else -side)
	return planes


func _in_view(ball: Vector4) -> bool:
	var mid := Vector3(ball.x, ball.y, ball.z)
	for p in _cull_planes:
		if p.distance_to(mid) < -ball.w:
			return false
	return true


# Whether the reflection is worth drawing: you are near the glass, in front of it, and it is in your
# view. It costs a draw for each reflected thing and a script that follows them all every frame, so
# it is off whenever the glass is out of sight. Once on, it lets you go a little further, and turn a
# little further away, before it goes off again (SLACK_M, SLACK_TAN, and HOLD_FRAMES above).
func _wanted(view: RoomView, cam: Camera3D) -> bool:
	var eye_xf: Transform3D = cam.global_transform if cam != null else (app.head as Node3D).global_transform
	var eye: Vector3 = eye_xf.origin
	if absf(eye.y - _mirror_origin.y) > 1.85:
		return false
	if view != null and view.on and _my_room_name != "" and view.rooms.has(_my_room_name):
		var rbox: AABB = view.rooms[_my_room_name]
		if not rbox.grow(0.45).has_point(eye) and not view._seen_portal.has(_my_room_name):
			return false
	var eye_rel: Vector3 = eye - _mirror_origin
	var slack := 1.0 if active_reflection else 0.0
	if eye_rel.dot(_mirror_normal) <= 0.04 or eye_rel.length() > ACTIVE_RANGE + SLACK_M * slack:
		return false
	# The glass in view: seen as RoomView sees (from a little behind the eye, so both eyes are covered,
	# with the headset's wide view), and grown a little for the eyes' own late turn. It is out of view
	# only when all four of its corners are beyond the same edge of the view.
	var tan_half := RoomView.XR_TAN
	if cam == null or not (cam is XRCamera3D and get_viewport().use_xr):   # a flat camera: the desktop window, a test
		var size := get_viewport().get_visible_rect().size
		var up := tan(deg_to_rad(cam.fov if cam != null else 75.0) * 0.5) * 1.1
		tan_half = Vector2(up * size.x / maxf(size.y, 1.0), up)
	tan_half += Vector2.ONE * SLACK_TAN * slack
	var to_view := eye_xf.translated_local(Vector3(0, 0, RoomView.BEHIND)).affine_inverse()
	var hu := _mirror_u * (half_size.x + RoomView.STEREO_MARGIN)
	var hv := _mirror_v * (half_size.y + RoomView.STEREO_MARGIN)
	var outside := [0, 0, 0, 0, 0]   # corners behind, and beyond the left, right, bottom and top edges
	for corner: Vector3 in [_mirror_origin - hu - hv, _mirror_origin + hu - hv, _mirror_origin + hu + hv, _mirror_origin - hu + hv]:
		var p := to_view * corner
		var depth := -p.z
		outside[0] += 1 if depth <= 0.0 else 0
		outside[1] += 1 if p.x < -tan_half.x * depth else 0
		outside[2] += 1 if p.x > tan_half.x * depth else 0
		outside[3] += 1 if p.y < -tan_half.y * depth else 0
		outside[4] += 1 if p.y > tan_half.y * depth else 0
	return not outside.has(4)


func _physics_process(dt: float) -> void:
	if glass_mesh == null or app == null or app.head == null:
		return
	# Condensation changes slowly. Batch the texture work but integrate the exact tap-open time.
	_fog_time += dt
	if _hot_tap_running_in_room():
		if steam_level < 0.98:
			_fog_change += dt * 0.22
	elif steam_level > 0.005:
		_fog_change -= dt * 0.025
	if _fog_time >= 0.1:
		if not is_zero_approx(_fog_change):
			_fill_fog_uniformly(_fog_change)
		_fog_time = 0.0
		_fog_change = 0.0

	_check_wipers()
	if _fog_dirty:
		_upload_fog()
		_fog_quad.visible = steam_level > 0.012


func _upload_fog() -> void:
	_fog_dirty = false
	_fog_img.set_data(FOG_RES, FOG_RES, false, Image.FORMAT_RF, _fog_px.to_byte_array())
	_fog_tex.update(_fog_img)


func _process(_dt: float) -> void:
	_sync_reflection_poses()


func tidy() -> void:
	_fog_is_uniform = true
	_fog_time = 0.0
	_fog_change = 0.0
	_strokes.clear()
	stroke_points_count = 0
	if _strokes_am:
		_stroke_tris.clear()
		_upload_strokes()
	if _fog_img:
		_fog_px.fill(0.0)
		_upload_fog()
	steam_level = 0.0
	if _fog_quad:
		_fog_quad.visible = false
