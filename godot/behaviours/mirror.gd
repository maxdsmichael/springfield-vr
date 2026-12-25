# Reflect the room and player across the glass, including moving cabinet doors.
# Keep the virtual scene's perspective, but fit its depth between the glass and
# the steam and lipstick overlays. The PC gives it its full depth instead (GLASS_SHADER).
# No second camera or extra frame of latency.
extends Node3D

const GROUP := "mirrors"
const ACTIVE_RANGE := 3.6
const BOARD_SKIN := 0.018      # how far the painted streaks and the trim stand out from a tavern's mirror (hang_on_boards)
const PASSES := 28            # so many mirrors have layers of their own
const FOG_RES := 48
const FOG_STEP := 0.10
const WIPE_STEP := 1.0 / 36.0
const STROKE_HALF_W := 0.0034
const STROKE_STEP_M := 0.0016
const MAX_DYNAMIC_PROPS := 20
const EYE_CENTER := Vector2(0.031, 0.008)   # from the middle of the head, mirrored for the other eye
const FACE_DEPTH := 0.075                  # from the head origin to the front of the skin
const HOLD_FRAMES := 16       # frames the reflection stays on after it stops being wanted, as RoomView.HIDE_AFTER: no flicker at a doorway
const SLACK_M := 0.3          # metres further it may go before an active reflection switches off
const SLACK_TAN := 0.3        # and how much wider the view is for it, so a turn of the head at the edge doesn't flip it
const CULL_GROW := 0.1        # metres the glass is grown by when culling what it shows: for half the eyes' spacing, the
                              # head's moves until the next cull (CULL_MOVE) and the headset's late turn of the view
const CULL_MOVE := 0.03       # metres the eye moves before the reflected room is culled again
const GLOW := preload("res://shaders/glow.gdshader")   # a lit lamp's shade
const PANE := preload("res://shaders/window_glass.gdshader")
const WASH := Color(0.78, 0.90, 0.95)       # the glass's own faint blue
const LAMPS := 8              # lamps that light the reflected room on the PC: the nearest ones
const FILL := 0.3             # the least light on you in the glass, so that you find your face and hands in the dark

const REFLECT_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 base_color : source_color = vec3(1.0, 0.85, 0.06);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float has_tex = 0.0;
uniform float singe : hint_range(0.0, 1.0) = 0.0;
uniform float is_outline = 0.0;
uniform float ink_push = 0.0042;
uniform vec2 eye_center = vec2(0.0);
// Optional painted portrait. Eye vertices carry a mask in UV.x.
uniform vec4 expression = vec4(0.0);
uniform vec4 scalp = vec4(0.0);
uniform bool portrait = false;
// The glass: columns are its across (u), up (v) and out (normal) directions and its middle. One
// matrix instead of four vectors, so a swinging cabinet door sets one value per material a frame.
uniform mat4 mirror_frame = mat4(1.0);
uniform vec2 mirror_half = vec2(0.25, 0.32);
uniform float mirror_round = 0.0;
uniform float skin = 0.003;       // what is nearer to the glass than this belongs to it, and is not reflected
// 1: the colour comes from the mesh's vertices too, as on the room's merged StaticBatch; 2: they are sRGB.
uniform float use_vcol = 0.0;
uniform vec3 wash : source_color = vec3(0.78, 0.90, 0.95);
#ifdef LAMPS
// The PC lights its rooms with lamps. The engine's lamps would fall on the glass, not on the room behind you, so
// their light is worked out here: each lamp has its own mirror image, and the room's soft light comes on top.
uniform float shines = 0.0;       // 1: it glows by itself and takes no light. 2: furniture with a lit bulb in it. 3: some of it is coloured glass
uniform vec3 beyond : source_color = vec3(0.0);   // the sky outside that glass
uniform float burn = 1.0;         // and how strong its colours are at this hour
uniform float fill = 0.0;         // the least light it is in
uniform vec3 ambient = vec3(1.0);
uniform int lamp_count = 0;
uniform vec4 lamp_at[LAMPS];      // where its image is, and 1 / how far it reaches
uniform vec4 lamp_light[LAMPS];   // its linear colour, and how fast it fades
uniform vec4 lamp_way[LAMPS];     // which way a spot light points, and the cosine of its cone. A bulb: 0 0 0 -2
uniform float lamp_rim[LAMPS];    // how soft the edge of the cone is
varying vec3 v_world;
varying vec3 v_normal;
varying float v_solid;            // coloured glass is less than 1
#endif

varying vec3 v_glass;
varying float v_clip;
varying float v_facing;
varying vec3 v_local_pos;
varying vec3 v_col;

void vertex() {
	v_local_pos = VERTEX;
	v_col = COLOR.rgb;
	if (use_vcol > 1.5 && !OUTPUT_IS_SRGB) {   // as StandardMaterial3D does with vertex_color_is_srgb
		v_col = mix(pow((v_col + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), v_col * (1.0 / 12.92), lessThan(v_col, vec3(0.04045)));
	}
	vec3 mirror_u = mirror_frame[0].xyz;
	vec3 mirror_v = mirror_frame[1].xyz;
	vec3 mirror_origin = mirror_frame[3].xyz;
	vec3 mirror_normal = normalize(mirror_frame[2].xyz);
	vec3 pos = VERTEX + NORMAL * (ink_push * is_outline);
	vec3 world = (MODEL_MATRIX * vec4(pos, 1.0)).xyz;
	vec3 eye = (INV_VIEW_MATRIX * vec4(EYE_OFFSET, 1.0)).xyz;
	vec3 ray = world - eye;
	float e = max(dot(eye - mirror_origin, mirror_normal), 0.015);
	float d = dot(mirror_origin - world, mirror_normal);
	v_clip = portrait ? 1.0 : d - skin;
	// The glass compresses depth. Clip buried hair against the rounded
	// scalp too, so a distant mirror never draws it over the forehead.
	if (scalp.w > 0.0) {
		vec3 p = VERTEX - scalp.xyz;
		p.y = max(p.y, 0.0);
		v_clip = min(v_clip, length(p) - scalp.w);
	}
	// Reflecting reverses triangle winding. Test the outward normal instead
	// of relying on front-face conventions for mirrored and skinned meshes.
	v_facing = dot(MODEL_NORMAL_MATRIX * NORMAL, ray);
#ifdef LAMPS
	v_world = world;
	v_normal = MODEL_NORMAL_MATRIX * NORMAL;
	v_solid = COLOR.a;
#endif
	// Homogeneous glass coordinates. Divide after interpolation so a wall
	// crossing the mirror plane clips correctly even on large triangles.
	vec3 hit = (eye - mirror_origin) * (e + d) + ray * e;
	v_glass = vec3(dot(hit, mirror_u), dot(hit, mirror_v), e + d);

#ifdef LAMPS
	float inv_t = 1.0;   // on the PC things are at their full depth behind the glass (GLASS_SHADER)
#else
	// Put the whole scene ahead of the glass's baked lines (3 mm) and
	// behind the steam. This projective map preserves depth order even
	// across long triangles. Its clip W also keeps textures in perspective.
	// Counted from the eye, not from the middle of the town: 80 m away the
	// rounding would be more than the thickness of a door's panel in here.
	float inv_t = e / (e - 0.0096) + d / (e - 0.0035);
	inv_t -= is_outline * 0.000014 / (e * e);
#endif
	if (portrait) {
		v_glass = vec3(0.0, 0.0, 1.0);
		inv_t = 1.0;
	}
	POSITION = PROJECTION_MATRIX * vec4(EYE_OFFSET * inv_t + mat3(VIEW_MATRIX) * ray, inv_t);
}

void fragment() {
	if (v_clip < 0.0 || (is_outline > 0.5 && v_facing < 0.0)) {
		discard;
	}
	vec2 v_glass_uv = v_glass.xy / (v_glass.z * mirror_half);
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
		ALBEDO = vec3(0.10, 0.063, 0.063);
	} else {
		vec3 tex_rgb = (has_tex > 0.5) ? texture(albedo_tex, UV).rgb : vec3(1.0);
		vec3 col = base_color * tex_rgb;
		if (use_vcol > 0.5) {
			col *= v_col;
		}
		if (singe > 0.001) {
			float tip_bias = smoothstep(-0.02, 0.11, length(v_local_pos));
			float blotch = clamp(singe * (0.55 + 0.65 * tip_bias), 0.0, 1.0);
			col = mix(col, vec3(0.13, 0.10, 0.09), blotch * 0.88);
		}
		ALBEDO = mix(col, wash, 0.07);
		if (expression.w > 0.5 && UV.x > .48) {
			vec2 p = v_local_pos.xy - vec2(sign(v_local_pos.x)*.053, .009);
			float aa = max(.00035, .54 * fwidth(p.x));
			vec3 ink = vec3(.043,.028,.031);
			float pupil = length(p - expression.xy);
			vec3 white = mix(ink, vec3(.97,.96,.92), smoothstep(.007-aa,.007+aa,pupil));
			float seam = p.y - mix(.062,-.035,expression.z) - 2.7 * p.x*p.x;
			vec3 eyelid = OUTPUT_IS_SRGB ? vec3(1.,.84,.135) : vec3(1.,.68,.017);
			vec3 colour = mix(white, eyelid, smoothstep(-aa,aa,seam));
			float rim = smoothstep(.001-aa,.001+aa,abs(seam));
			ALBEDO = mix(mix(ink, colour, rim), wash, .07);
		}
		if (eye_center.x > 0.0 && v_local_pos.z < 0.0) {
			// Paint the eyes on the front of the head. The pupils, whites and
			// ink share one surface even in profile and at the glass.
			vec2 p = vec2(abs(v_local_pos.x), v_local_pos.y) - eye_center;
			float radius = length(p);
			float aa = max(0.5 * fwidth(radius), 0.0001);
			vec3 ink = vec3(0.10, 0.063, 0.063);
			float pupil = length(p + vec2(0.001, 0.0));
			vec3 eye = mix(ink, vec3(0.98, 0.98, 0.96), smoothstep(0.0083 - aa, 0.0083 + aa, pupil));
			eye = mix(eye, ink, smoothstep(0.029 - aa, 0.029 + aa, radius));
			ALBEDO = mix(eye, ALBEDO, smoothstep(0.032 - aa, 0.032 + aa, radius));
		}
	}
#ifdef LAMPS
	ALPHA = 1.0;   // only what is drawn after the solid things can ask for the mark on the glass
	if (shines == 3.0 && v_solid < 0.9) {
		ALBEDO = mix(beyond * 0.36, v_col * burn, v_solid);   // the street, as town/lights/glazing.gdshader has it
	} else if (shines != 1.0) {
		vec3 side = normalize(v_normal) * (v_facing > 0.0 ? -1.0 : 1.0);   // the side you see
		vec3 light = ambient;
		for (int i = 0; i < lamp_count; i++) {   // each fades as the engine's own do
			vec3 way = lamp_at[i].xyz - v_world;
			float far = max(length(way), 0.0001);
			way /= far;
			float left = max(1.0 - pow(far * lamp_at[i].w, 4.0), 0.0);
			float edge = (1.0 - max(dot(-way, lamp_way[i].xyz), lamp_way[i].w)) / (1.0 - lamp_way[i].w);
			light += lamp_light[i].rgb * (left * left * pow(far, -lamp_light[i].w)
					* (1.0 - pow(max(edge, 0.0001), lamp_rim[i])) * max(dot(side, way), 0.0));
		}
		ALBEDO *= max(light, vec3(fill));
	}
	if (shines == 2.0) {   // as pc_furniture.gdshader
		ALBEDO += UV.y * UV.y * (v_col * vec3(1.6, 1.27, 0.89) + vec3(0.12, 0.04, 0.01));
	}
#endif
}
"""

# On the PC the glass is a window. A room pressed into the few millimetres before the glass, as the light look has it,
# leaves a door's panel or a poster so little depth that it changes places with what it hangs on at each move of the head:
# most of all in a wide mirror seen from the side. So the glass is drawn in four layers, after all solid things: MARK
# where it is in sight, OPEN the depth there to the far end, then the reflected room at its full depth, and SHUT it
# again for the steam, smoke and glasses before it. What stands before the glass, if only by a hair, has no mark.
const GLASS_SHADER := """
shader_type spatial;

uniform float round_mask = 0.0;
uniform float edge = 0.985;       // just as far out as the reflection: a film of colour on the rim must not be shut in
uniform float ahead = 0.0035;     // how far before the glass the marks are made: the glass has baked lines (3 mm)

void vertex() {
	vec3 ray = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - (INV_VIEW_MATRIX * vec4(EYE_OFFSET, 1.0)).xyz;
	float e = max(-dot(ray, normalize(MODEL_MATRIX[2].xyz)), 0.015);
	float inv_t = e / (e - ahead);
	POSITION = PROJECTION_MATRIX * vec4(EYE_OFFSET * inv_t + mat3(VIEW_MATRIX) * ray, inv_t);
#ifdef OPEN
	POSITION.z = 0.0;
#endif
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if ((round_mask > 0.5 ? dot(p, p) : max(abs(p.x), abs(p.y))) > edge) {
		discard;
	}
	ALPHA = 0.0;
}
"""
const LAYERS := {   # what each does to the marks and the depth, in order. The reflection comes after the second
	"MARK": "render_mode unshaded, cull_disabled, depth_draw_never;\nstencil_mode write, compare_always, 2;",
	"OPEN": "render_mode unshaded, cull_disabled, depth_draw_always, depth_test_inverted;\nstencil_mode read, compare_equal, 2;",
	"SHUT": "render_mode unshaded, cull_disabled, depth_draw_always;\nstencil_mode write, compare_always, 0;",
}

const FOG_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix;

uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform float round_mask = 0.0;
uniform vec2 bath_glass_m = vec2(0.0);
uniform vec3 veil : source_color = vec3(0.94, 0.97, 0.99);   // all three in the light of the room (MIST)
uniform vec3 drop : source_color = vec3(0.78, 0.88, 0.96);
uniform vec3 drop_shine : source_color = vec3(1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (round_mask > 0.5 && dot(p, p) > 0.97) {
		discard;
	}
	float f = texture(fog_tex, UV).r;
	if (f < 0.015) {
		discard;
	}
	ALBEDO = veil;
	ALPHA = clamp(f * 0.78, 0.0, 0.82);
	if (bath_glass_m.x > 0.0) {
		// The top clouds over first. Fine beads cling to the glass in
		// both eyes and fade before they become sub-pixel speckles.
		vec2 grid = UV * bath_glass_m * 65.0;
		vec2 cell = floor(grid);
		vec3 seed = fract(cell.xyx * vec3(.1031, .1030, .0973));
		seed += dot(seed, seed.yzx + 33.33);
		vec3 scatter = fract((seed.xxy + seed.yzz) * seed.zyx);
		float size = .027 + .097 * scatter.z * scatter.z;
		vec2 bead = fract(grid) - 0.5 - (scatter.xy - .5) * (.94 - 2.0 * size);
		bead.y *= 1.0 - size * 1.8;
		float aa = max(length(fwidth(grid)), 0.01);
		float rim = 1.0 - smoothstep(size - aa, size + aa, length(bead));
		float shine = 1.0 - smoothstep(.4 * size - aa, .4 * size + aa, length(bead + size * vec2(.28, .48)));
		float close_up = (1.0 - smoothstep(.08, .24, aa)) * smoothstep(.24, .72, scatter.z);
		float mist = f * (0.82 - 0.12 * p.y);
		ALBEDO = mix(drop, drop_shine, 0.35 + 0.65 * shine * close_up);
		ALPHA = clamp(mist * (1.0 + close_up * (0.41 * shine - 0.43 * rim)), 0.0, 0.87);
	}
}
"""

const MIST := {"veil": Color(0.94, 0.97, 0.99), "drop": Color(0.78, 0.88, 0.96), "drop_shine": Color.WHITE}

# Shared by every mirror, so each shader is compiled once (shaders() below).
static var _reflect_shader: Shader
static var _fog_shader: Shader
static var _glass_shaders: Array[Shader] = []   # the PC's, as LAYERS has them
static var _hung := 0                           # mirrors that have layers so far
static var _lipstick_paint: StandardMaterial3D

var app: Node
var prop: Node3D
var glass_mesh: MeshInstance3D
var is_round := false
var half_size := Vector2(0.24, 0.32)
var reach := ACTIVE_RANGE      # how near you must be for it to reflect. A wide glass is looked into from further off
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
var _refl_hands: Array[Dictionary] = []   # controller, source, reflection, skin_mat
var _dyn_proxies: Array[MeshInstance3D] = []
# The room's meshes and their reflected copies, side by side. Typed arrays: this runs every frame.
var _pair_src: Array[MeshInstance3D] = []
var _pair_dst: Array[MeshInstance3D] = []
var _pair_moving := PackedByteArray()     # 1 where the source can move (a door, a tap), so is followed every frame
var _pair_ball := PackedVector4Array()    # each copy's bounding ball, where it is reflected: middle, and radius in w
var _pair_seen := PackedByteArray()       # 1 where that ball is in the view through the glass (_glass_view)
var _cull_eye := Vector3.INF              # where the eye was when they were last culled
var _cull_planes: Array[Plane] = []
var _apart: Array[Array] = []             # copies that need no following: [the copy, its original or the place of that]. They share what moves in them
var _town_mat: ShaderMaterial             # what the town put into the room (_ensure_room_reflection), or null
var _burn := -1.0                         # how strong the colours of its glass are now
var _room_carried: Array[Carried] = []
var _room_built := false
var _my_room_name := ""
var _last_refl := Transform3D(Basis.IDENTITY, Vector3.INF)
var _room: Node3D
var _light := [Color.WHITE, Color("#8FC9F0")]   # what the reflection is painted in, as House.room_light has it
var _plain := {}                          # each reflection material of the room's things -> its colour in white light
var _sky_mat: ShaderMaterial              # a window in the glass
var _lamp_pairs := PackedInt32Array()     # the pairs that change paint when something is switched: lamps, and what a behaviour made
# PC only. The lamps of the room and what the shader was last told of them.
var _lamps: Array[Light3D] = []
var _probe: ReflectionProbe
var _ambient := Vector3.ONE
var _lamp_at := PackedVector4Array()
var _lamp_light := PackedVector4Array()
var _lamp_way := PackedVector4Array()
var _lamp_rim := PackedFloat32Array()
var _mat_cache := {}                      # texture id -> {colour and flags as one int -> ShaderMaterial}
var _all_mats: Array[ShaderMaterial] = []
var _off_for := 0                         # frames the reflection has not been wanted while still on
var _window: MeshInstance3D               # PC only: the layers of the glass (GLASS_SHADER)
var _layer := 0                           # and the first one's place in the order of drawing. The reflection's is 2 later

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
var _room_taps: Array[Node] = []
var _bath_steam := false
var _humidity := 0.0
var _wipe_time := 0.0
var _last_wipe := PackedVector2Array([Vector2.INF, Vector2.INF])

var _strokes_mesh: MeshInstance3D
var _strokes_am: ArrayMesh
var _strokes := {}   # int stroke_id -> Array[Vector2] in local (u, v) metres
var _fragment_id := -1   # lipstick pens use positive IDs
var _stroke_tris := PackedVector3Array()   # every stroke's triangles, as drawn
var _stroke_room := 0                      # vertices the drawn mesh has room for; the rest are empty triangles


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop
	_room = _room_root(prop) as Node3D
	_my_room_name = String(_room.name) if _room != null else ""
	add_to_group(GROUP)
	_bootstrap_vcr_if_needed()
	_find_glass_surface()
	if glass_mesh == null:
		set_physics_process(false)
		set_process(false)
		return

	reach = maxf(ACTIVE_RANGE, half_size.x * 5.0)
	_shader = shaders()[0]
	if Settings.pc_detail:   # one mirror after the other, before all else that is see-through, tyre tracks too
		_layer = -125 + 4 * (_hung % PASSES)
		_hung += 1
	for lamp_list: Variant in [_lamp_at, _lamp_light, _lamp_way, _lamp_rim]:
		lamp_list.resize(LAMPS)
	_shared_ink_mat = _make_refl_mat(Color.BLACK, true)

	_build_reflected_avatars()
	if Settings.pc_detail:
		for m in _all_mats:   # you, so far. The PC's hands are not painted in the room's light either
			m.set_shader_parameter("fill", FILL)
	_sky_mat = _make_refl_mat(_light[1])
	_sky_mat.set_shader_parameter("shines", 1.0)
	# The shader projects these meshes onto the glass from behind the wall.
	for reflected: MeshInstance3D in _refl_root.find_children("*", "MeshInstance3D", true, false):
		reflected.ignore_occlusion_culling = true
		reflected.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_fog_and_strokes()
	if Settings.pc_detail:
		_build_window()
	_update_mirror_plane()
	_sync_uniforms()
	_refl_root.visible = false
	var frame := glass_mesh.get_parent().find_child("mirror frame", true, false) as MeshInstance3D
	if Settings.pc_detail and frame:
		load("res://lib/pc_shapes/housefittings.gd").mirror_frame(frame, app.house)
	app.house.finished_loading.connect(_find_room_taps, CONNECT_ONE_SHOT)
	_ensure_room_reflection.call_deferred()


# The PC's tavern has painted boards where mirrors hang: the parts of its model named "... Mirror". Each gets this
# mirror, on a sheet of glass a hair before the board, so its painted streaks, a crack and the trim stay in front of it.
static func hang_on_boards(model: MeshInstance3D, room: Node3D, app: Node) -> void:
	var names: Array = House.extras(model).get("names", [])
	var arrays := model.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in names.size():
		var tag := Vector2(i, 1.0)   # every point of the model carries the number of its part
		var first := uvs.find(tag) if String(names[i]).ends_with(" Mirror") else -1
		if first < 0:
			continue
		var box := AABB(verts[first], Vector3.ZERO)
		for v in range(first, uvs.rfind(tag) + 1):
			if uvs[v] == tag:
				box = box.expand(verts[v])
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color("7698b8")   # the board's own blue, without its shine: a lamp was a white ball in it
		paint.metallic_specular = 0.0
		var glass := MeshInstance3D.new()
		glass.name = "mirror " + String(names[i])
		glass.mesh = BoxMesh.new()
		glass.mesh.size = box.size + Vector3.ONE * 0.001
		glass.material_override = paint
		glass.position = box.get_center()
		glass.set_meta("board", true)
		glass.set_meta("no_ink", true)
		model.add_child(glass)
		var mirror := new()
		mirror.name = "mirror (%s)" % glass.name
		app.house.add_child(mirror)
		mirror.set_meta("room", room)
		mirror.setup(glass, app)
		app.house.behaviours.append(mirror)


# The reflection's and the steam's shaders, made once for every mirror. The house's shader warm-up
# should draw these very ones (house.gd _prewarm_shaders), not copies made from the same code.
static func shaders() -> Array[Shader]:
	if _reflect_shader == null:
		_reflect_shader = Shader.new()
		_reflect_shader.code = REFLECT_SHADER
		_fog_shader = Shader.new()
		_fog_shader.code = FOG_SHADER
		if Settings.pc_detail:
			_reflect_shader.code = REFLECT_SHADER.replace("shader_type spatial;", "shader_type spatial;\n#define LAMPS %d" % LAMPS)
			_reflect_shader.code = _reflect_shader.code.replace("cull_disabled;", "cull_disabled, depth_draw_always;\nstencil_mode read, compare_equal, 2;")
			_fog_shader.code = FOG_SHADER.replace("unshaded", "specular_disabled")   # the steam is on the glass: lamps fall on it
			for layer: String in LAYERS:
				var glass := Shader.new()
				glass.code = GLASS_SHADER.replace("shader_type spatial;", "shader_type spatial;\n#define %s\n%s" % [layer, LAYERS[layer]])
				_glass_shaders.append(glass)
	var all: Array[Shader] = [_reflect_shader, _fog_shader]
	return all + _glass_shaders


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

	if glass_mesh.has_meta("board"):   # all of it is glass
		half_size = Vector2(outer_su, outer_sv)
		return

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
	m.render_priority = _layer + 2 if Settings.pc_detail else 0
	m.set_shader_parameter("base_color", colour)
	m.set_shader_parameter("is_outline", 1.0 if outline else 0.0)
	m.set_shader_parameter("use_vcol", float(vcol))
	m.set_shader_parameter("wash", WASH * (_light[0] as Color))
	if tex != null and not outline:
		m.set_shader_parameter("albedo_tex", tex)
		m.set_shader_parameter("has_tex", 1.0)
	else:
		m.set_shader_parameter("has_tex", 0.0)
	_all_mats.append(m)
	return m


# A reflection material for a thing of the room, which stands in the room's light.
func _room_mat(colour: Color, tex: Texture2D = null, vcol := 0) -> ShaderMaterial:
	var m := _make_refl_mat(colour * (_light[0] as Color), false, tex, vcol)
	_plain[m] = colour
	return m


# The PC paints its parts with shaders (lib/pc_detail.gd). Their colour is a dye, or it is in the mesh itself,
# or it is lamplight, or the sky. False: this shader does not say (a flame, moving water, a halo).
static func _shader_tells(paint: ShaderMaterial, mesh: Mesh, s: int) -> bool:
	return paint.shader in [GLOW, PANE] or paint.get_shader_parameter("dye") is Color or _is_coloured(mesh, s)


static func _is_coloured(mesh: Mesh, s: int) -> bool:
	return mesh is ArrayMesh and ((mesh as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FORMAT_COLOR) != 0


# One reflection material per look (colour, picture, vertex colours, outline). Looked up for every
# reflected prop every frame, so the key is plain ints, not a formatted string.
func _surface_mat(src: MeshInstance3D, s: int, with_outline: bool) -> ShaderMaterial:
	var paint := src.get_active_material(s)
	if paint is ShaderMaterial and not _shader_tells(paint, src.mesh, s):
		paint = src.mesh.surface_get_material(s)   # the plain paint underneath
	var col := Color.WHITE
	var tex: Texture2D = null
	var vcol := 0
	var shines := 0   # as in the shader
	if paint is BaseMaterial3D:
		var bmat := paint as BaseMaterial3D
		shines = 1 if bmat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED else 0
		col = bmat.albedo_color if shines else bmat.get_meta("lit", bmat.albedo_color)   # as House._paint_one
		tex = bmat.albedo_texture
		if bmat.vertex_color_use_as_albedo:
			vcol = 2 if bmat.vertex_color_is_srgb else 1
	elif paint is ShaderMaterial:
		var own := paint as ShaderMaterial
		if own.shader == PANE:
			return _sky_mat
		if own.get_shader_parameter("powered") == true:
			shines = 2
		if own.shader == GLOW:
			shines = 1
			col = own.get_shader_parameter("light")
		else:
			var dye: Variant = own.get_shader_parameter("dye")
			col = dye if dye is Color else Color.WHITE
			vcol = 1 if _is_coloured(src.mesh, s) else 0
	var tex_id := tex.get_instance_id() if tex != null else 0
	var key := (col.to_rgba32() << 5) | (shines << 3) | (vcol << 1) | (1 if with_outline else 0)
	var by_tex: Dictionary = _mat_cache.get(tex_id, {})
	var sm: ShaderMaterial = by_tex.get(key)
	if sm != null:
		return sm
	sm = _make_refl_mat(col, false, tex, vcol) if shines == 1 else _room_mat(col, tex, vcol)
	if shines:
		sm.set_shader_parameter("shines", float(shines))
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
		var m := _surface_mat(src, 0, with_outline)
		if dst.material_override != m:
			dst.material_override = m
	else:
		if dst.material_override != null:
			dst.material_override = null
		for s in n_surf:
			var m := _surface_mat(src, s, with_outline)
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
	if mi.has_meta("no_reflection") or mi == glass_mesh or (glass_mesh != null and glass_mesh.is_ancestor_of(mi)):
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
	# A flame or a halo has no paint that could be told: left out, or it would be a white block.
	if mi.mesh != null and mi.mesh.get_surface_count() > 0 and not mi.has_meta("reflection_colour"):
		var paint := mi.get_active_material(0) as ShaderMaterial
		if paint != null and not _shader_tells(paint, mi.mesh, 0) and not mi.mesh.surface_get_material(0) is BaseMaterial3D:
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
	# The hall with the mitten rail may have loaded after this mirror.
	for pair: Dictionary in _refl_hands:
		var fingers := Hands.fingers(pair.controller)
		if fingers and fingers.mitten:
			var mitten := fingers.mitten
			var wool := _surface_mat(mitten, 0, true)
			wool.set_shader_parameter("fill", FILL)
			var change := _dress_reflection.bind(pair, pair.source, mitten, wool)
			mitten.visibility_changed.connect(change)
			change.call()
	var room := _room
	if room == null:
		return
	if Settings.pc_detail:
		_find_lamps()
	_room_carried.clear()
	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Carried and (h as Carried).body != null:
			var c := h as Carried
			var seen_n := c.seen()
			if room.is_ancestor_of(c) or (seen_n != null and room.is_ancestor_of(seen_n)):
				_room_carried.append(c)
	var parts := room.find_children("*", "MeshInstance3D", true, false)
	var own := parts.size()
	if Settings.pc_detail:
		# What its behaviours made stands beside the room and not in it, as House._paintable knows: the cloth of the pool
		# table and the lamp above it, a cord, the paper on its roll. The light look does without: each part is a draw.
		var makers: Array = app.house.behaviours.filter(func(b: Node) -> bool: return b.get_meta("room") == room and not b.is_in_group(GROUP))
		for b: Node in makers:
			parts += b.find_children("*", "MeshInstance3D", true, false)
		for b: Node in [room] + makers:
			for them: MultiMeshInstance3D in b.find_children("*", "MultiMeshInstance3D", true, false):
				_reflect_copies(them)
	for n in parts.size():
		var mi: MeshInstance3D = parts[n]
		var made := n >= own
		if mi.mesh == null or (not mi.visible and not mi.has_meta("reflection_colour")) or _is_auxiliary_visual(mi) or _belongs_to_carried(mi):
			continue
		if made and mi.skin != null:   # the hands that hold the opponent's cue: they would need their bones
			continue
		if mi.get_meta("batched", false):   # merged into the room's StaticBatch, which is reflected instead: once is enough
			continue
		var kind: String = String(House.extras(mi).get("kind", "prop"))
		if kind in ["sky", "beyond"]:
			continue
		var clone := MeshInstance3D.new()
		clone.ignore_occlusion_culling = true
		clone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # it stands in the next room, behind the wall
		clone.name = "refl_room_" + String(mi.name)
		# A surface with an animated shader can supply its base colour.
		if mi.has_meta("reflection_colour"):
			clone.mesh = mi.mesh
			clone.material_override = _room_mat(mi.get_meta("reflection_colour"))
		else:
			_apply_refl_materials(clone, mi, false)
		_refl_room_root.add_child(clone)
		if mi is SoftBody3D and mi.has_meta("holdable"):
			var cloth := mi.get_meta("holdable") as Cloth
			if cloth != null:
				cloth.rehung.connect(_replace_cloth.bind(_pair_src.size()))
		var part := String(mi.name).to_lower()
		if made or "shade" in part or "bulb" in part or "lamp" in part or "light" in part:   # as lamp.gd finds what glows
			_lamp_pairs.append(_pair_src.size())
		_pair(mi, clone, made or _belongs_to_moving(mi))
	# What the town gave the room, as [mesh, its place or the part that moves it]: joinery, a door from the street, and
	# leaded windows, which are part of the street.
	for piece: Array in room.get_meta("mirrored", []):
		if _town_mat == null:
			_town_mat = _make_refl_mat(Color.WHITE, false, null, 2)
			_town_mat.set_shader_parameter("shines", 3.0)
		var copy := MeshInstance3D.new()
		copy.mesh = piece[0]
		copy.material_override = _town_mat
		copy.ignore_occlusion_culling = true
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_refl_room_root.add_child(copy)
		if piece[1] is MeshInstance3D:
			_pair(piece[1], copy, true)
		else:
			_apart.append([copy, piece[1]])
	_last_refl = Transform3D(Basis.IDENTITY, Vector3.INF)
	_sync_uniforms()


func _pair(part: MeshInstance3D, copy: MeshInstance3D, moving: bool) -> void:
	_pair_src.append(part)
	_pair_dst.append(copy)
	_pair_moving.append(1 if moving else 0)
	_pair_ball.append(Vector4.ZERO)
	_pair_seen.append(1)


# Many of a kind drawn as one: the balls on the pool table, the rings of a curtain. The copy in the glass shares the
# list of where each of them is, so they roll in it by themselves.
func _reflect_copies(them: MultiMeshInstance3D) -> void:
	if them.multimesh == null or them.multimesh.mesh == null or _refl_root.is_ancestor_of(them):
		return
	var one := MeshInstance3D.new()   # _surface_mat reads the paint of a part
	one.mesh = them.multimesh.mesh
	one.material_override = them.material_override
	var plain := one.get_active_material(0) as BaseMaterial3D
	var told := them.has_meta("reflection_colour")
	if (told or not _is_auxiliary_visual(one)) and not (plain and plain.transparency):   # a soft shadow would be a black disc
		var copy := MultiMeshInstance3D.new()
		copy.multimesh = them.multimesh
		copy.material_override = _room_mat(them.get_meta("reflection_colour"), null, 2) if told else _surface_mat(one, 0, false)
		copy.ignore_occlusion_culling = true
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_refl_room_root.add_child(copy)
		_apart.append([copy, them])
	one.free()


# Once, when everything stands: the lamps in this mirror's room, and the box of soft light it is in (town/sky/daylight.gd).
func _find_lamps() -> void:
	var glass := _mirror_origin + _mirror_normal * 0.2
	var box: AABB = (app.house.view.rooms.get(_my_room_name, AABB(glass, Vector3.ZERO)) as AABB).grow(0.3)
	var found := _room.find_children("*", "Light3D", true, false)
	if app.get("accents") != null:
		found += app.accents.get_children()
	for lamp: Node in found:
		if (lamp is OmniLight3D or lamp is SpotLight3D) and box.has_point(lamp.global_position):
			_lamps.append(lamp)
	_lamps.sort_custom(func(a: Light3D, b: Light3D) -> bool:
		return a.global_position.distance_squared_to(glass) < b.global_position.distance_squared_to(glass))
	_lamps.resize(mini(_lamps.size(), LAMPS))
	if app.get("light") != null:
		for probe: ReflectionProbe in app.light._rooms:
			if AABB(probe.global_position - probe.size * 0.5, probe.size).has_point(glass):
				_probe = probe


# While it reflects: the hour, a switch, a dimmer or lightning changed the light, so the room in the glass follows.
func _sync_light(refl: Transform3D) -> void:
	var now: Array = app.house.room_light.get(_room, _light)
	var changed := now != _light
	if changed:
		_light = now
		var tint: Color = now[0]
		for m: ShaderMaterial in _plain:
			m.set_shader_parameter("base_color", (_plain[m] as Color) * tint)
		for m in _all_mats:
			m.set_shader_parameter("wash", WASH * tint)
		_sky_mat.set_shader_parameter("base_color", now[1])
		for part: String in MIST:
			(_fog_quad.material_override as ShaderMaterial).set_shader_parameter(part, (MIST[part] as Color) * tint)
	if _town_mat:
		var burn: float = app.shells.lights.burn(app.lots[app.index[_my_room_name]].block)
		if changed or burn != _burn:
			_burn = burn
			_town_mat.set_shader_parameter("burn", burn)
			_town_mat.set_shader_parameter("beyond", now[1])
	if Settings.pc_detail and _lamps_changed(refl):
		changed = true
		for m in _all_mats:
			_shade(m)
	if changed:
		for i in _lamp_pairs:
			if is_instance_valid(_pair_src[i]):
				_apply_refl_materials(_pair_dst[i], _pair_src[i], false)


# What the engine would do with each lamp, for its image behind the glass.
func _lamps_changed(refl: Transform3D) -> bool:
	var from: Color = _probe.ambient_color if _probe else app._env.ambient_light_color
	var soft: Color = from.srgb_to_linear() * (_probe.ambient_color_energy if _probe else app._env.ambient_light_energy)
	var changed := _ambient != Vector3(soft.r, soft.g, soft.b)
	_ambient = Vector3(soft.r, soft.g, soft.b)
	for i in _lamps.size():
		var lamp := _lamps[i]
		var spot := lamp as SpotLight3D
		var bulb := lamp as OmniLight3D
		var c := lamp.light_color.srgb_to_linear() * (lamp.light_energy if lamp.is_visible_in_tree() else 0.0)
		var light := Vector4(c.r, c.g, c.b, spot.spot_attenuation if spot else bulb.omni_attenuation)
		var p := refl * lamp.global_position
		var at := Vector4(p.x, p.y, p.z, 1.0 / maxf(spot.spot_range if spot else bulb.omni_range, 0.01))
		var way := Vector4(0.0, 0.0, 0.0, -2.0)
		if spot:
			var ahead := refl.basis * -lamp.global_basis.z.normalized()
			way = Vector4(ahead.x, ahead.y, ahead.z, cos(deg_to_rad(spot.spot_angle)))
		if light != _lamp_light[i] or at != _lamp_at[i] or way != _lamp_way[i]:
			changed = true
			_lamp_light[i] = light
			_lamp_at[i] = at
			_lamp_way[i] = way
			_lamp_rim[i] = 1.0 / maxf(spot.spot_angle_attenuation, 0.01) if spot else 1000.0
	return changed


func _shade(m: ShaderMaterial) -> void:
	m.set_shader_parameter("ambient", _ambient)
	m.set_shader_parameter("lamp_count", _lamps.size())
	m.set_shader_parameter("lamp_at", _lamp_at)
	m.set_shader_parameter("lamp_light", _lamp_light)
	m.set_shader_parameter("lamp_way", _lamp_way)
	m.set_shader_parameter("lamp_rim", _lamp_rim)


# Hanging a towel back creates a new soft body. Keep its reflection in the same slot.
func _replace_cloth(sheet: SoftBody3D, slot: int) -> void:
	_pair_src[slot] = sheet
	_pair_dst[slot].mesh = sheet.mesh


func _build_reflected_avatars() -> void:
	_refl_root = Node3D.new()
	_refl_root.name = "mirror reflection 3d"
	_refl_root.set_meta("no_ink", true)
	_refl_root.top_level = true
	add_child(_refl_root)

	_refl_room_root = Node3D.new()
	_refl_room_root.name = "reflected room"
	_refl_root.add_child(_refl_room_root)

	# A single rounded face keeps the area below the eyes free of overlapping ink.
	_refl_head = Node3D.new()
	_refl_head.name = "reflected head"
	_refl_root.add_child(_refl_head)

	var h_st := SurfaceTool.new()
	h_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var dome := CapsuleMesh.new()
	dome.radius = 0.090
	dome.height = 0.255
	dome.radial_segments = 32
	dome.rings = 8
	var center := Vector3(0.0, 0.022, dome.radius - FACE_DEPTH)
	h_st.append_from(dome, 0, Transform3D(Basis.IDENTITY, center))

	var ear := SphereMesh.new()
	ear.radius = 0.021
	ear.height = 0.046
	ear.radial_segments = 10
	ear.rings = 5
	for ex in [-0.092, 0.092]:
		h_st.append_from(ear, 0, Transform3D(Basis.IDENTITY.scaled(Vector3(0.65, 1.0, 0.9)), Vector3(ex, -0.008, 0.012)))

	var face := _make_refl_mat(Player.HAND_COLOR)
	face.set_shader_parameter("eye_center", EYE_CENTER)
	face.next_pass = _shared_ink_mat
	var cranium := MeshInstance3D.new()
	cranium.name = "Face"
	cranium.mesh = h_st.commit()
	cranium.material_override = face
	_refl_head.add_child(cranium)

	var hair_st := SurfaceTool.new()
	hair_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hair_loop := TorusMesh.new()
	hair_loop.inner_radius = 0.036
	hair_loop.outer_radius = 0.044
	hair_loop.rings = 20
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
	var hair := _make_refl_mat(Color(0.08, 0.06, 0.07))
	var crown := center + Vector3.UP * (dome.height * 0.5 - dome.radius)
	hair.set_shader_parameter("scalp", Vector4(crown.x, crown.y, crown.z, dome.radius))
	hair_mi.material_override = hair
	_refl_head.add_child(hair_mi)

	_refl_torso = Node3D.new()
	_refl_torso.name = "reflected torso"
	_refl_root.add_child(_refl_torso)

	var neck_mi := MeshInstance3D.new()
	var neck_cyl := CylinderMesh.new()
	neck_cyl.top_radius = 0.050
	neck_cyl.bottom_radius = 0.058
	neck_cyl.height = 0.098
	neck_cyl.radial_segments = 12
	neck_mi.mesh = neck_cyl
	var neck_skin := _make_refl_mat(Player.HAND_COLOR)
	neck_skin.next_pass = _shared_ink_mat
	neck_mi.material_override = neck_skin
	neck_mi.position = Vector3(0.0, 0.151, 0.012)
	_refl_torso.add_child(neck_mi)

	var shirt_st := SurfaceTool.new()
	shirt_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shoulders := CapsuleMesh.new()
	shoulders.radius = 0.088
	shoulders.height = 0.39
	shoulders.radial_segments = 12
	shoulders.rings = 4
	shirt_st.append_from(shoulders, 0, Transform3D(Basis(Vector3.FORWARD, PI * 0.5).scaled(Vector3(1.0, 1.0, 0.87)), Vector3(0.0, 0.035, 0.015)))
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
		shirt_st.append_from(collar_wing, 0, Transform3D(cb, Vector3(side_s * 0.054, 0.095, -0.047)))
	var shirt_mi := MeshInstance3D.new()
	shirt_mi.mesh = shirt_st.commit()
	var shirt_mat := _make_refl_mat(Color(0.96, 0.96, 0.98), false)
	shirt_mat.next_pass = _shared_ink_mat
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
		# Bind the reflected mesh to the live skin. Sampling a second skeleton
		# in _process misses Thumb and FingerWrap, applied just before drawing.
		var skeleton := Hands.skeleton(c)
		if skeleton == null:
			continue
		var skin_mat := _make_refl_mat(Player.HAND_COLOR)
		skin_mat.next_pass = _shared_ink_mat
		var fingers := Hands.fingers(c)
		for source: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
			if source.mesh == null or source.skin == null or (fingers and source == fingers.mitten):
				continue
			var reflection := MeshInstance3D.new()
			reflection.name = "reflected_%s_hand" % Hands.side(c)
			reflection.mesh = source.mesh
			reflection.material_override = skin_mat
			_refl_root.add_child(reflection)
			reflection.skin = source.skin
			reflection.skeleton = reflection.get_path_to(skeleton)
			source.tree_exiting.connect(_detach_hand.bind(reflection), CONNECT_ONE_SHOT)
			_refl_hands.append({"controller": c, "source": source, "reflection": reflection, "skin_mat": skin_mat, "singe": -1.0})


# Keep one live reflection per hand. Swap its skin only when dressing or
# undressing, so a mitten never has a second yellow hand drawn through it.
func _dress_reflection(pair: Dictionary, bare: MeshInstance3D, mitten: MeshInstance3D, wool: Material) -> void:
	if not mitten.is_inside_tree() or not is_instance_valid(bare):
		return
	var source := mitten if mitten.visible else bare
	var reflection: MeshInstance3D = pair.reflection
	pair.source = source
	reflection.mesh = source.mesh
	reflection.skin = source.skin
	reflection.material_override = wool if mitten.visible else pair.skin_mat


# The player leaves the tree before the house. Release each mirror's link to
# its live hand before Godot tears down the skeleton and its materials.
func _detach_hand(reflection: MeshInstance3D) -> void:
	if is_instance_valid(reflection):
		reflection.skeleton = NodePath()
		reflection.mesh = null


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
	_fog_quad.transform = Transform3D(local_basis, _local_center + _local_normal * 0.0104)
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
	_strokes_mesh.transform = Transform3D(local_basis, _local_center + _local_normal * 0.0114)
	glass_mesh.add_child(_strokes_mesh)


# The layers of the glass, one sheet drawn three times. It is there only while the mirror reflects.
func _build_window() -> void:
	var sheet := QuadMesh.new()
	sheet.size = half_size * 2.0
	_window = MeshInstance3D.new()
	_window.name = "mirror window"
	_window.mesh = sheet
	_window.ignore_occlusion_culling = true
	_window.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var before: Material = null
	for i: int in [2, 1, 0]:
		var paint := ShaderMaterial.new()
		paint.shader = _glass_shaders[i]
		paint.render_priority = _layer + [0, 1, 3][i]
		paint.set_shader_parameter("round_mask", 1.0 if is_round else 0.0)
		if glass_mesh.has_meta("board"):
			paint.set_shader_parameter("edge", 1.0)
			paint.set_shader_parameter("ahead", 0.0005)   # the painted streaks and the crack start right there
		paint.next_pass = before
		before = paint
	_window.material_override = before
	_refl_root.add_child(_window)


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
	# Condensation is a separate mask, so a wiped patch stays fully clear.
	var pose := glass_mesh.global_transform
	var moved := not pose.is_equal_approx(_uniform_transform)
	var start := 0 if moved else _uniform_count
	var frame := Projection(Transform3D(Basis(_mirror_u, _mirror_v, _mirror_normal), _mirror_origin))   # the shader's mirror_frame
	for i in range(start, _all_mats.size()):
		var m := _all_mats[i]
		if moved or i >= _uniform_count:
			m.set_shader_parameter("mirror_frame", frame)
			if i >= _uniform_count:   # these never change
				m.set_shader_parameter("mirror_half", half_size)
				if glass_mesh.has_meta("board"):
					m.set_shader_parameter("mirror_half", half_size / 0.985)   # up to its very edge: no strip of the board shows
					m.set_shader_parameter("skin", BOARD_SKIN)
				m.set_shader_parameter("mirror_round", 1.0 if is_round else 0.0)
				if Settings.pc_detail:
					_shade(m)
	if moved and _window:
		_window.global_transform = Transform3D(Basis(_mirror_u, _mirror_v, _mirror_normal), _mirror_origin)
	_uniform_transform = pose
	_uniform_count = _all_mats.size()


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


func wipe_at(world_pt: Vector3, radius := 0.075, remaining := 0.0) -> bool:
	var proj := project_point(world_pt)
	if not proj.inside or absf(proj.dist) > 0.075 or (_bath_steam and proj.dist < -0.018):
		return false
	var wiped_any := false
	if steam_level > 0.01:
		_paint_fog_circle(proj.norm_uv, radius / maxf(half_size.x * 2.0, 0.1), remaining, false)
		wiped_any = true
	if _strokes.is_empty():
		return wiped_any

	var center_m: Vector2 = proj.uv_m
	var changed_strokes := false
	for sid in _strokes.keys():
		var old_pts: Array = _strokes[sid]
		var kept: Array = []
		for p: Vector2 in old_pts:
			if p.distance_to(center_m) > radius:
				kept.append(p)
				continue
			changed_strokes = true
			wiped_any = true
			# End the line at a wiped gap. Joining the surviving points back
			# together would draw a new red line through the clean patch.
			if not kept.is_empty():
				_strokes[_fragment_id] = kept
				_fragment_id -= 1
				kept = []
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
	# The mask is square even on a tall cabinet. Keep each wipe round in metres.
	var aspect := half_size.y / maxf(half_size.x, 0.01) if _bath_steam else 1.0
	var x0 := maxi(0, floori(cx - r_px - 1.0))
	var x1 := mini(FOG_RES - 1, ceili(cx + r_px + 1.0))
	var y0 := maxi(0, floori(cy - r_px / aspect - 1.0))
	var y1 := mini(FOG_RES - 1, ceili(cy + r_px / aspect + 1.0))
	var change := 0.0
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(float(x) - cx, (float(y) - cy) * aspect).length()
			if d <= r_px:
				var cur := _fog_px[y * FOG_RES + x]
				var falloff := 1.0 - smoothstep(r_px * 0.45, r_px, d)
				# A damp towel leaves some haze but can't paint fog back into a clear spot.
				var next_v := clampf(cur + target_val * falloff, 0.0, 1.0) if add_mode else lerpf(cur, minf(cur, target_val), falloff)
				if cur != next_v:
					change += next_v - cur
					_fog_px[y * FOG_RES + x] = next_v
	if change != 0:
		if _bath_steam:
			set_physics_process(true)
		_fog_is_uniform = false
		steam_level = clampf(steam_level + change / float(FOG_RES * FOG_RES), 0.0, 1.0)
		_fog_dirty = true


func _fill_fog_uniformly(delta_fog: float) -> void:
	if _bath_steam:
		set_physics_process(true)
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


# Some mirrors load before their taps. Connect once when the house is complete.
func _find_room_taps() -> void:
	var my_room := _room_root(prop)
	for b: Node in app.house.behaviours:
		if b.has_meta("room") and b.get_meta("room") == my_room and "handles" in b and "water" in b and b.water is Water:
			_room_taps.append(b)
			if Settings.pc_detail and b.diverter:
				_bath_steam = true
	if _bath_steam:
		_fog_quad.material_override.set_shader_parameter("bath_glass_m", half_size * 2.0)
		for tap in _room_taps:
			tap.steam_changed.connect(_wake_fog)
		set_physics_process(false)


func _wake_fog() -> void:
	set_physics_process(true)


func _hot_tap_running_in_room() -> bool:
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
		for c: XRController3D in app.player.hands:
			var held: Holdable = app.grabber.held(c) if app.get("grabber") != null else null
			if held is Carried and "lipstick" in String((held as Carried).part.name).to_lower():
				continue
			var palm := c.global_transform * Hands.PALM
			wipe_at(palm, 0.075)
	for h in Water._wipers:
		if h is Cloth and (h as Cloth).rag and (h as Cloth).loose:
			wipe_at((h as Cloth).where(), 0.095)
		elif h is Carried and (h as Carried).holder != null:
			var nm := String(h.part.name).to_lower()
			if "towel" in nm or "tissue" in nm or "paper" in nm:
				wipe_at((h as Carried).body.global_position, 0.09)


# Warm, damp air builds up under the shower and lingers briefly after
# the water stops. Only the two local outlets can contribute to it.
func _condense(dt: float) -> void:
	var vapour := 0.0
	for tap in _room_taps:
		vapour += (1.0 - vapour) * tap.steam_output()
	var seconds := 1.2 if vapour > _humidity else 3.6
	_humidity = lerpf(vapour, _humidity, exp(-dt / seconds))
	if vapour == 0.0 and _humidity < 0.002:
		_humidity = 0.0
	var change := dt * (0.25 * _humidity - 0.035)
	# A small wiped patch can mist over again even if the rest is saturated.
	if not _fog_is_uniform or (change > 0.0 and steam_level < 1.0) or (change < 0.0 and steam_level > 0.0):
		_fill_fog_uniformly(change)
	if _humidity == 0.0 and steam_level == 0.0:
		_last_wipe.fill(Vector2.INF)
		set_physics_process(false)


func _tick_wipers(dt: float) -> void:
	_wipe_time += dt
	if _wipe_time >= WIPE_STEP:
		_bath_wipers()
		_wipe_time = 0.0


# A wet towel leaves a narrower, hazy trail. While carrying one, wipe at
# the pinched fold, never at the palm behind it or the cloth's hanging centre.
func _bath_wipers() -> void:
	if steam_level <= 0.01 and _strokes.is_empty():
		return
	_update_mirror_plane()
	for index in app.player.hands.size():
		var hand: XRController3D = app.player.hands[index]
		var held: Holdable = app.grabber.held(hand)
		var point := Vector3.INF
		var width := 0.066
		var damp := 0.0
		if not held:
			var seen := Hands.collision_hand(hand)
			point = (seen.global_transform if seen else hand.global_transform) * Hands.PALM
		elif held is Cloth and held.rag and held.loose and held._point >= 0:
			point = held.soft.get_point_transform(held._point)
			damp = held.dampness()
			width = lerpf(0.11, 0.082, damp)
		elif held is Carried:
			var name_lower := String(held.part.name).to_lower()
			if "washcloth" in name_lower or (held.is_in_group(Water.WIPERS) and "mop" not in name_lower):
				# A folded stack can be thick enough to keep its middle
				# clear of the glass. Reach to the face touching it.
				var pose: Transform3D = held.body.global_transform
				var depth := (pose.basis.transposed() * _mirror_normal).abs().dot(held.box.size) * 0.5
				point = pose * held.box.get_center() - _mirror_normal * depth
				damp = 1.0 if held.wet_at(point) else 0.0
				width = 0.095
		if not point.is_finite() or point.distance_squared_to(_mirror_origin) > half_size.length_squared() + 0.01:
			_last_wipe[index] = Vector2.INF
			continue
		var rel := point - _mirror_origin
		var local := Vector2(rel.dot(_mirror_u), rel.dot(_mirror_v))
		var dist := rel.dot(_mirror_normal)
		if dist < -0.018 or dist > 0.075:
			_last_wipe[index] = Vector2.INF
		elif _last_wipe[index].distance_squared_to(local) >= 0.004 * 0.004:
			wipe_at(point, width, damp * minf(0.34, steam_level * 0.55))
			_last_wipe[index] = local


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
		if dist > reach or rel.dot(_mirror_normal) < -0.15:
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
			if mi.mesh == null or mi.mesh.get_surface_count() == 0 or not mi.is_visible_in_tree() or (mi.layers & ~RoomView.PARKED) == 0 or _is_auxiliary_visual(mi):
				continue
			var proxy := _dyn_proxies[slot]
			_apply_refl_materials(proxy, mi, true)
			proxy.global_transform = refl * mi.global_transform
			proxy.visible = true
			slot += 1

	for i in range(slot, _dyn_proxies.size()):
		_dyn_proxies[i].visible = false


# The tracked pose is between the eyes. Put the face behind that point
# so leaning right up to the glass cannot slice through the eyes.
static func head_pose(eye: Transform3D) -> Transform3D:
	return eye.translated_local(Vector3(0.0, -EYE_CENTER.y, FACE_DEPTH))


static func torso_pose(head: Transform3D) -> Transform3D:
	var forward := Vector3(-head.basis.z.x, 0.0, -head.basis.z.z)
	if forward.length_squared() < 0.001:
		forward = Vector3.FORWARD
	return Transform3D(Basis.looking_at(forward.normalized(), Vector3.UP), head.origin - Vector3.UP * .237)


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
			_pair_dst[i].visible = false
			continue
		var dst := _pair_dst[i]
		var moving := _pair_moving[i] == 1
		var shown: bool = src.is_visible_in_tree()   # its parent may be put away: the cue
		if refl_dirty or (moving and shown):   # hidden ones too when the glass moved: one may show later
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
		dst.visible = shown and _pair_seen[i] == 1
	if recull:
		for entry in _apart:
			var copy: GeometryInstance3D = entry[0]
			var them = entry[1]   # untyped, as above
			var fixed := them is Transform3D
			copy.visible = fixed or (is_instance_valid(them) and them.is_visible_in_tree())
			if copy.visible:
				copy.global_transform = refl * (them if fixed else them.global_transform)
				var box := copy.global_transform * copy.get_aabb()
				var mid := box.get_center()
				copy.visible = _in_view(Vector4(mid.x, mid.y, mid.z, box.size.length() * 0.5))

	var head_xf := head_pose((app.head as Node3D).global_transform)
	_refl_head.global_transform = refl * head_xf
	if _refl_torso != null:
		_refl_torso.global_transform = refl * torso_pose(head_xf)

	for entry: Dictionary in _refl_hands:
		var c: XRController3D = entry.controller
		var source: MeshInstance3D = entry.source
		var reflection: MeshInstance3D = entry.reflection
		var skin_mat: ShaderMaterial = entry.skin_mat
		var singe := float(app.player.hand_singe.get(c, 0.0))
		if singe != entry.singe:
			entry.singe = singe
			skin_mat.set_shader_parameter("singe", singe)
		reflection.global_transform = refl * source.global_transform

	_sync_dynamic_props(refl)
	_sync_light(refl)
	if refl_dirty or _uniform_count < _all_mats.size():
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
	if eye_rel.dot(_mirror_normal) <= 0.04 or eye_rel.length() > reach + SLACK_M * slack:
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
	if _bath_steam:
		if _fog_time >= FOG_STEP:
			_condense(_fog_time)
			_fog_time = 0.0
		_tick_wipers(dt)
	else:
		if _hot_tap_running_in_room():
			if steam_level < 0.98:
				_fog_change += dt * 0.22
		elif steam_level > 0.005:
			_fog_change -= dt * 0.025
		if _fog_time >= FOG_STEP:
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


func _process(dt: float) -> void:
	_sync_reflection_poses()
	# A dry lipstick mark can stay for hours. Check for a wipe only while
	# looking at it, without keeping the condensation clock running.
	if _bath_steam and active_reflection and not is_physics_processing() and stroke_points_count > 0:
		_tick_wipers(dt)


func tidy() -> void:
	_fog_is_uniform = true
	_fog_time = 0.0
	_fog_change = 0.0
	_humidity = 0.0
	_wipe_time = 0.0
	_last_wipe.fill(Vector2.INF)
	if _bath_steam:
		set_physics_process(false)
	_strokes.clear()
	_fragment_id = -1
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
