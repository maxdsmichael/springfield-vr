# Running water and liquid streams: falls from where this node is onto the first thing under it—including
# your VR hands!
#
# Put a hand under a running tap, hose or pouring bottle and the stream hits your skin, flares a splash
# crown off your palm, patters softly in your controller's TruTouch haptics, washes soot off a singed hand,
# sheets downhill across your tilted palm/fingers (using the true 3D knuckle plane normal!), and cascades
# off your low fingertips into whatever mug, basin or floor your tilted hand directs it toward.
# Puddles on elevated tables, counters, workbenches or car hoods probe 8 directional cliff radii so they
# never hang in mid-air—instead clamping cleanly to the lip and spilling over the nearest edge as a live
# waterfall onto the floor below!
class_name Water
extends Node3D

const COLOUR := Color("#bfe8fb")   # paler than the kitchen counter, so a pool reads as water
const AMBER := Color("#e6a124")    # golden malt beverage
const COFFEE := Color("#1e1008")   # dark roast coffee
const FULL := 0.42                 # litres a second at flow 1 (a mug fills in ~0.8 s, a saucepan in ~4.5 s)
const THIN := 0.003                # metres: the stream's radius at a trickle...
const THICK := 0.0085              # ...and full on
const FALLS := 4.0                 # metres: as far down as it looks for something to land on
const MAX_DEFLECTIONS := 4         # chained bounces across both VR hands and any number of solid props
const STREAM_MASK := Layers.WORLD | Layers.HAND_WORLD | Layers.ITEMS | Layers.MOVING | Layers.HINGED | Layers.DOORS
const PUDDLES := "puddles"
const WIPERS := &"water_wipers"
const DRAINS := &"water_drains"

const SHEET_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D grid_tex : filter_linear, repeat_disable;
uniform float sheet_span = 12.0;
uniform vec2 drain_uv = vec2(-10.0, -10.0);
varying vec2 sheet_uv;
varying vec2 world_xz;

void vertex() {
	sheet_uv = VERTEX.xz / sheet_span + vec2(0.5);
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec4 cell = texture(grid_tex, sheet_uv);
	// Sub-cell organic meniscus wobble so cellular spreading reads with crisp high-res fluid lobes:
	float wobble = 0.014 * sin(world_xz.x * 22.0 + TIME * 1.4) * cos(world_xz.y * 22.0 - TIME * 1.1)
		+ 0.008 * sin((world_xz.x + world_xz.y) * 37.0 - TIME * 1.9);
	float depth = cell.a + wobble * smoothstep(0.012, 0.08, cell.a);
	if (depth < 0.034) {
		discard;
	}
	vec2 px = 1.0 / vec2(textureSize(grid_tex, 0));
	float dx = texture(grid_tex, sheet_uv + vec2(px.x, 0.0)).a - texture(grid_tex, sheet_uv - vec2(px.x, 0.0)).a;
	float dz = texture(grid_tex, sheet_uv + vec2(0.0, px.y)).a - texture(grid_tex, sheet_uv - vec2(0.0, px.y)).a;
	vec2 flow_dir = vec2(-dx, -dz);
	if (drain_uv.x > -1.0) {
		vec2 to_drain = drain_uv - sheet_uv;
		float d_len = length(to_drain);
		if (d_len > 0.001 && d_len < 0.95) {
			flow_dir += (to_drain / d_len) * 0.65;
		}
	}
	float flow_mag = length(flow_dir);
	vec2 drift = (flow_mag > 0.001 ? normalize(flow_dir) : vec2(0.7, 0.7)) * TIME * (0.45 + min(flow_mag * 3.8, 1.65));
	vec2 q = world_xz * 7.5 - drift;
	float ripple = step(0.66, sin(q.x * 2.3 + sin(q.y * 2.1)) * cos(q.y * 2.4 - cos(q.x * 1.9)));
	float swirl = 0.0;
	if (drain_uv.x > -1.0) {
		vec2 rel = (sheet_uv - drain_uv) * sheet_span;
		float dr = length(rel);
		if (dr < 0.42) {
			float ang = atan(rel.y, rel.x);
			swirl = (1.0 - dr / 0.42) * step(0.42, sin(ang * 4.0 + dr * 28.0 - TIME * 10.5));
		}
	}

	// Simpsons cel-shaded outer ink contour + bright inner meniscus highlight + rich liquid/mud body:
	float outer_ink = 1.0 - smoothstep(0.034, 0.058, depth);
	float inner_rim = smoothstep(0.056, 0.076, depth) * (1.0 - smoothstep(0.085, 0.125, depth));
	vec3 liq = cell.rgb;
	float mud_share = clamp((liq.r - liq.b * 0.55) * 2.2, 0.0, 1.0);
	vec3 highlight_col = mix(vec3(1.0), vec3(0.88, 0.76, 0.62), mud_share * 0.65);
	float spec = clamp(inner_rim * 0.62 + ripple * 0.16 * (1.0 - mud_share * 0.45) + swirl * 0.45, 0.0, 0.82);
	vec3 body = mix(liq, highlight_col, spec);
	vec3 ink = mix(liq * 0.48, vec3(0.102, 0.063, 0.063), 0.58);
	ALBEDO = mix(body, ink, outer_ink * 0.82);
}
"""

const STREAKS := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 water : source_color;
void fragment() {
	float wave = sin(UV.y * 16.0 - TIME * 18.0) * 0.09;
	float streak = step(0.66, fract(UV.x * 3.0 + wave));
	float core = smoothstep(0.45, 0.05, abs(UV.x - 0.5));
	ALBEDO = mix(water, vec3(1.0), clamp(streak * 0.55 + core * 0.18, 0.0, 0.78));
}
"""

const SURFACE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 water : source_color = vec3(0.75, 0.91, 0.98);
uniform float ripple = 0.0;
uniform float boil = 0.0;
uniform float round_shape = 1.0;
uniform vec4 drop_0 = vec4(0.0, 0.0, 99.0, 0.0);
uniform vec4 drop_1 = vec4(0.0, 0.0, 99.0, 0.0);
uniform vec4 drop_2 = vec4(0.0, 0.0, 99.0, 0.0);

float caustic_cell(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	float d = 1.5;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 h = fract(sin(vec2(dot(i + g, vec2(127.1, 311.7)), dot(i + g, 269.5 * vec2(1.0, 0.68)))) * 43758.5453);
			vec2 o = 0.5 + 0.36 * sin(TIME * 2.2 + 6.2831 * h);
			d = min(d, length(g + o - f));
		}
	}
	return smoothstep(0.42, 0.58, d);
}

float boil_bubbles(vec2 q, float rate, float amount) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	float hit = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 h = fract(sin(vec2(dot(i + g, vec2(93.7, 241.3)), dot(i + g, vec2(179.1, 331.9)))) * 43758.5453);
			float life = fract(rate + h.x * 1.37 + h.y * 0.73);
			vec2 center = 0.25 + 0.5 * h + 0.12 * vec2(sin(rate * 3.1 + h.y * 6.28), cos(rate * 2.7 + h.x * 6.28));
			float rad = (0.10 + 0.27 * life) * amount;
			float d = length(g + center - f);
			float pop = 1.0 - smoothstep(0.76, 0.99, life);
			float ring = step(rad * 0.42, d) * (1.0 - step(rad, d));
			float spec = (1.0 - step(rad * 0.34, length(g + center - vec2(0.05, 0.05) - f)));
			hit = max(hit, clamp(ring * 0.92 + spec * 0.85, 0.0, 1.0) * pop);
		}
	}
	return hit;
}

float impact_ring(vec2 p, vec4 drop) {
	if (drop.w <= 0.005 || drop.z > 1.35) {
		return 0.0;
	}
	float dist = length(p - drop.xy);
	float front = drop.z * 1.35;
	float band = exp(-abs(dist - front) * 9.0);
	float wave = step(0.45, sin((dist - front) * 34.0));
	float fade = (1.0 - clamp(drop.z / 1.35, 0.0, 1.0)) * drop.w;
	return band * (0.45 + 0.55 * wave) * fade;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = mix(max(abs(p.x), abs(p.y)), length(p), round_shape);
	if (round_shape > 0.5 && edge > 1.0) {
		discard;
	}
	float rim = smoothstep(0.84 - 0.08 * boil, 0.985, edge);
	float speed = 1.0 + boil * 3.4;
	float caust = caustic_cell(p * 2.8 + vec2(TIME * 0.14 * speed, -TIME * 0.11 * speed)) * (0.18 + 0.16 * boil);
	float rings = impact_ring(p, drop_0) + impact_ring(p, drop_1) + impact_ring(p, drop_2);
	if (rings < 0.02 && ripple > 0.01) {
		rings = ripple * step(0.72, sin(length(p) * 20.0 - TIME * 11.0)) * (1.0 - smoothstep(0.15, 0.92, edge));
	}
	rings *= (1.0 - smoothstep(0.78, 0.99, edge));
	float bubbling = 0.0;
	if (boil > 0.02) {
		float simmer = clamp(boil * 1.8, 0.0, 1.0);
		float rolling = clamp((boil - 0.32) / 0.68, 0.0, 1.0);
		float micro = boil_bubbles(p * 5.8, TIME * 1.45, 0.55 + 0.35 * simmer) * simmer * 0.65;
		float big_a = boil_bubbles(p * 3.1, TIME * 2.25, 0.72 + 0.42 * rolling) * rolling;
		float big_b = boil_bubbles(p * 4.3 + vec2(1.9, -2.4), TIME * 2.85 + 0.4, 0.68 + 0.36 * rolling) * rolling * 0.88;
		float churn = rolling * step(0.68, sin(length(p) * 16.0 - TIME * 17.5 + sin(atan(p.y, p.x) * 4.0) * 0.9)) * 0.42;
		bubbling = clamp(max(micro, max(big_a, big_b)) + churn, 0.0, 1.0) * (1.0 - smoothstep(0.88, 0.995, edge));
	}
	vec3 deep_tint = water * (0.94 - 0.05 * boil);
	vec3 foam = mix(water, vec3(1.0), 0.72 + 0.20 * boil);
	float bright = clamp(caust + rim * (0.78 + 0.18 * boil) + rings * 0.68 + bubbling * 0.95, 0.0, 1.0);
	ALBEDO = mix(deep_tint, foam, bright);
}
"""

const PUDDLE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 water : source_color = vec3(0.75, 0.91, 0.98);
uniform float seed = 1.0;
uniform float wet = 1.0;
uniform vec4 cliff_a = vec4(2.0, 2.0, 2.0, 2.0);
uniform vec4 cliff_b = vec4(2.0, 2.0, 2.0, 2.0);

float octant_val(int idx) {
	int k = idx & 7;
	if (k == 0) return cliff_a.x;
	if (k == 1) return cliff_a.y;
	if (k == 2) return cliff_a.z;
	if (k == 3) return cliff_a.w;
	if (k == 4) return cliff_b.x;
	if (k == 5) return cliff_b.y;
	if (k == 6) return cliff_b.z;
	return cliff_b.w;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float a_pos = mod(a + 6.2831853, 6.2831853);
	float oct_f = a_pos / 0.78539816;
	int i0 = int(floor(oct_f));
	float a0 = float(i0) * 0.78539816;
	float a1 = a0 + 0.78539816;
	vec2 q0 = vec2(cos(a0), sin(a0)) * (octant_val(i0) * 0.91);
	vec2 q1 = vec2(cos(a1), sin(a1)) * (octant_val(i0 + 1) * 0.91);
	vec2 n_chord = vec2(q1.y - q0.y, q0.x - q1.x);
	vec2 dir_p = (r > 0.0001) ? (p / r) : vec2(1.0, 0.0);
	float denom_c = dot(dir_p, n_chord);
	float cliff_lim = (abs(denom_c) > 0.0001) ? abs(dot(q0, n_chord) / denom_c) : min(octant_val(i0), octant_val(i0 + 1)) * 0.88;

	float organic = 0.84 + 0.10 * sin(a * 3.0 + seed) + 0.06 * cos(a * 5.0 - seed * 1.7) + 0.03 * sin(a * 7.0 + seed * 2.3);
	float lobe = min(organic, cliff_lim);
	if (r > lobe || lobe < 0.04) {
		discard;
	}
	float norm_r = r / max(lobe, 0.001);
	float shimmer = step(0.62, sin(p.x * 9.0 + seed) * cos(p.y * 9.0 - seed * 0.7 + TIME * 1.4)) * 0.14;
	float highlight = step(0.84, norm_r) * 0.56 + shimmer * (1.0 - norm_r);
	float outline = step(0.945, norm_r);
	vec3 body = mix(water, vec3(1.0), clamp(highlight, 0.0, 0.75));
	vec3 rim_ink = mix(water * 0.56, vec3(0.10, 0.063, 0.063), 0.42 * wet);
	ALBEDO = mix(body, rim_ink, outline * 0.70);
}
"""

static var _stream_shader: Shader
static var _surface_shader: Shader
static var _puddle_shader: Shader
static var _sheet_shader: Shader

var flow := 0.0:
	set(value):
		var changed := (value > 0.0) != (flow > 0.0)
		flow = value
		if changed and is_node_ready():
			_update_running()
var liquid := COLOUR
var past: Array[RID] = []
var from: Vessel
var arc_points := PackedVector3Array() # optional upstream ballistic jet path (e.g. garden hose) for systemic flame dousing
var incoming_dir := Vector3.DOWN       # arrival direction of Stage 0 (Vector3.DOWN for taps/pours; jet tangent for hose)
var diverted := false                  # true while any VR hand or solid object is intercepting and diverting this stream
var diverted_to := Vector3.ZERO        # world landing point after all chained deflections
var deflection_count := 0              # number of active hand/object bounces this frame (0..MAX_DEFLECTIONS)
var deflectors: Array = []             # ordered chain of active deflectors (XRController3D hands / CollisionObject3D props)
var split_active := false              # true while pooling on a sink divider and splitting into two basins
var _column: MeshInstance3D            # alias of _fall_columns[0]
var _sheet_column: MeshInstance3D      # alias of _sheet_columns[0] (first surface sheet, or left divider cascade)
var _runoff_column: MeshInstance3D     # alias of _fall_columns[1] (first runoff drop, or right divider cascade)
var _fall_columns: Array[MeshInstance3D] = []
var _sheet_columns: Array[MeshInstance3D] = []
var _divider_pool: MeshInstance3D      # glistening wet pool on a narrow sink divider crown between two basins
var _divider_mat: ShaderMaterial
var _splash: CPUParticles3D
var _runoff_splash: CPUParticles3D
var _splashes: Array[CPUParticles3D] = []
var _sound: AudioStreamPlayer3D
var _streaks: ShaderMaterial
var _drop_paint: StandardMaterial3D
var _patter_cds := {}                  # per-hand XRController3D instance id -> cooldown seconds for simultaneous dual-hand haptics


static func paint(colour := COLOUR) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


static func surface_paint(colour := COLOUR, is_round := true) -> ShaderMaterial:
	if _surface_shader == null:
		_surface_shader = Shader.new()
		_surface_shader.code = SURFACE_SHADER
	var m := ShaderMaterial.new()
	m.shader = _surface_shader
	m.set_shader_parameter("water", colour)
	m.set_shader_parameter("round_shape", 1.0 if is_round else 0.0)
	m.set_shader_parameter("ripple", 0.0)
	m.set_shader_parameter("boil", 0.0)
	return m


static func puddle_paint(colour := COLOUR, puddle_seed := 1.0) -> ShaderMaterial:
	if _puddle_shader == null:
		_puddle_shader = Shader.new()
		_puddle_shader.code = PUDDLE_SHADER
	var m := ShaderMaterial.new()
	m.shader = _puddle_shader
	m.set_shader_parameter("water", colour)
	m.set_shader_parameter("seed", puddle_seed)
	m.set_shader_parameter("wet", 1.0)
	return m


static func splash(world: World3D, scene_root: Node, at: Vector3, litres: float, colour := COLOUR, ignore: Array[RID] = []) -> MeshInstance3D:
	if litres <= 0.002 or world == null or scene_root == null:
		return null
	if scene_root.is_inside_tree():
		Fire.douse(scene_root.get_tree(), at, 0.18, litres)
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.08, 0), at + Vector3.DOWN * FALLS, Layers.WORLD | Layers.HAND_WORLD | Layers.DOORS | Layers.HINGED, ignore)
	var hit := world.direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return null
	var col_obj: Object = hit.get("collider")
	if col_obj is Object and col_obj.has_meta(&"car_wash"):
		var cw = col_obj.get_meta(&"car_wash")
		if cw != null and cw.has_method("shed_point"):
			var drip_pt: Vector3 = cw.shed_point(hit.position, hit.normal)
			var floor_ray := PhysicsRayQueryParameters3D.create(drip_pt + Vector3(0, 0.06, 0), drip_pt + Vector3.DOWN * FALLS, Layers.WORLD | Layers.HAND_WORLD, ignore)
			var fhit := world.direct_space_state.intersect_ray(floor_ray)
			if not fhit.is_empty() and fhit.normal.y > 0.65:
				return place_puddle(scene_root, fhit.position, litres, colour, fhit.get("collider"))
		return null
	if hit.normal.y <= 0.65:
		return null
	return place_puddle(scene_root, hit.position, litres, colour, col_obj)


static func _use_floor_sheet(at: Vector3, collider: Object) -> bool:
	if collider is RigidBody3D or collider is AnimatableBody3D:
		return false
	# Floor slabs across the house: ground floor (0.0), outdoor yards/patios (-0.34..0.05), upstairs (2.84), basement (-2.64).
	if at.y <= 0.12 or absf(at.y - 2.84) < 0.09 or absf(at.y + 2.64) < 0.12:
		var bounds := _collider_top_bounds(collider, at)
		if bounds.size.x == 0.0 or maxf(bounds.size.x, bounds.size.y) >= 1.6:
			return true
	return false


static func place_puddle(scene_root: Node, at: Vector3, litres: float, colour := COLOUR, collider: Object = null) -> Puddle:
	if litres <= 0.0 or scene_root == null:
		return null
	var tree := scene_root.get_tree()
	if tree:
		Fire.douse(tree, at, 0.16, litres)
	if _use_floor_sheet(at, collider):
		if tree:
			for node: Node3D in tree.get_nodes_in_group(PUDDLES):
				if node is WaterSheet and (node as WaterSheet).accepts_point(at):
					(node as WaterSheet).add_water(at, litres, colour)
					return node as WaterSheet
		var sheet := WaterSheet.new()
		sheet.add_to_group(PUDDLES)
		scene_root.add_child(sheet)
		sheet.setup_sheet(at, colour, tree)
		sheet.add_water(at, litres, colour)
		return sheet
	if tree:
		for node: Node3D in tree.get_nodes_in_group(PUDDLES):
			if not node is Puddle or node is WaterSheet:
				continue
			var puddle := node as Puddle
			var away := puddle.global_position - at
			if absf(away.y) < 0.035 and Vector2(away.x, away.z).length() < maxf(0.14, maxf(puddle.scale.x, puddle.scale.z) * 1.15):
				var total := maxf(puddle.water + litres, 0.0001)
				puddle.set_colour(puddle.colour.lerp(colour, clampf(litres / total, 0.0, 1.0)))
				puddle.water += litres
				return puddle
	var made := Puddle.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(2.0, 2.0)
	made.mesh = quad
	var s := randf_range(0.5, 25.0)
	made.material_override = puddle_paint(colour, s)
	made.colour = colour
	made.water = litres
	if collider is Node3D:
		made.support = weakref(collider)
	made.surface_bounds = _collider_top_bounds(collider, at)
	made.scale = Vector3(0.001, 1, 0.001)
	made.add_to_group(PUDDLES)
	scene_root.add_child(made)
	made.global_position = at + Vector3(0, 0.0025, 0)
	made.clamp_and_update(0.0)
	return made


static func _collider_top_bounds(collider: Object, at: Vector3) -> Rect2:
	if not collider is CollisionObject3D:
		return Rect2()
	var co := collider as CollisionObject3D
	var merged := AABB()
	var any := false
	for child in co.get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			var sz: Vector3 = (child.shape as BoxShape3D).size
			var world_box: AABB = (child as CollisionShape3D).global_transform * AABB(-sz * 0.5, sz)
			if world_box.end.y - world_box.position.y > 0.01 and absf(world_box.end.y - at.y) < 0.06 and world_box.size.x <= 5.5 and world_box.size.z <= 5.5:
				merged = world_box if not any else merged.merge(world_box)
				any = true
	if not any or merged.size.x > 5.5 or merged.size.z > 5.5:
		return Rect2()
	return Rect2(Vector2(merged.position.x, merged.position.z), Vector2(merged.size.x, merged.size.z))


func _ready() -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 8
	tube.rings = 0
	_streaks = ShaderMaterial.new()
	if _stream_shader == null:
		_stream_shader = Shader.new()
		_stream_shader.code = STREAKS
	_streaks.shader = _stream_shader
	_streaks.set_shader_parameter("water", liquid)

	for i in MAX_DEFLECTIONS + 1:
		var fc := MeshInstance3D.new()
		fc.mesh = tube
		fc.material_override = _streaks
		fc.set_meta("no_ink", true)
		fc.visible = false
		_fall_columns.append(fc)
	for i in MAX_DEFLECTIONS:
		var sc := MeshInstance3D.new()
		sc.mesh = tube
		sc.material_override = _streaks
		sc.set_meta("no_ink", true)
		sc.visible = false
		_sheet_columns.append(sc)
	_column = _fall_columns[0]
	_sheet_column = _sheet_columns[0]
	_runoff_column = _fall_columns[1]

	_divider_pool = MeshInstance3D.new()
	var pool_plane := PlaneMesh.new()
	pool_plane.size = Vector2(2.0, 2.0)
	_divider_pool.mesh = pool_plane
	_divider_mat = surface_paint(liquid, true)
	_divider_mat.set_shader_parameter("ripple", 1.0)
	_divider_pool.material_override = _divider_mat
	_divider_pool.set_meta("no_ink", true)
	_divider_pool.visible = false

	var drop := SphereMesh.new()
	drop.radius = 0.004
	drop.height = 0.008
	drop.radial_segments = 6
	drop.rings = 3
	_drop_paint = paint(liquid)
	drop.material = _drop_paint

	_splash = _make_particles(drop, 12)
	_runoff_splash = _make_particles(drop, 8)
	_splashes = [_splash, _runoff_splash, _make_particles(drop, 8)]

	_sound = AudioStreamPlayer3D.new()
	_sound.stream = Sounds.looping("water_run")
	_sound.unit_size = 1.5
	for fc: MeshInstance3D in _fall_columns:
		fc.top_level = true
		add_child(fc)
	for sc: MeshInstance3D in _sheet_columns:
		sc.top_level = true
		add_child(sc)
	_divider_pool.top_level = true
	add_child(_divider_pool)
	for sp: CPUParticles3D in _splashes:
		sp.top_level = true
		add_child(sp)
	add_child(_sound)   # the idle emitter follows its spout
	visibility_changed.connect(_update_running)
	_update_running()


func _update_running() -> void:
	var active := flow > 0.0 and is_visible_in_tree()
	set_physics_process(active)
	if not active:
		diverted = false
		deflection_count = 0
		deflectors.clear()
		arc_points.clear()
		split_active = false
		incoming_dir = Vector3.DOWN
		for fc: MeshInstance3D in _fall_columns:
			fc.hide()
		for sc: MeshInstance3D in _sheet_columns:
			sc.hide()
		_divider_pool.hide()
		for sp: CPUParticles3D in _splashes:
			sp.emitting = false
		if _sound.playing:
			_sound.stop()
		_sound.position = Vector3.ZERO


func _make_particles(drop: SphereMesh, count: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.mesh = drop
	p.amount = count
	p.lifetime = 0.3
	p.direction = Vector3.UP
	p.spread = 65.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 0.85
	p.gravity = Vector3(0, -6, 0)
	return p


func set_liquid(colour: Color) -> void:
	if liquid == colour:
		return
	liquid = colour
	if _streaks:
		_streaks.set_shader_parameter("water", liquid)
	if _divider_mat:
		_divider_mat.set_shader_parameter("water", liquid)
	if _drop_paint:
		_drop_paint.albedo_color = liquid


func _place_segment(mi: MeshInstance3D, a: Vector3, b: Vector3, radius: float) -> void:
	var seg := b - a
	var len_m := seg.length()
	if len_m < 0.002:
		mi.visible = false
		return
	mi.visible = true
	var dir := seg / len_m
	var basis := Basis(Quaternion(Vector3.UP, dir)).scaled_local(Vector3(radius, len_m, radius))
	mi.global_transform = Transform3D(basis, (a + b) * 0.5)


static func _true_palm_plane_normal(c: XRController3D, frame: Node3D) -> Vector3:
	# Compute the exact geometric normal of the flat hand triangle (Wrist -> Index knuckle x Wrist -> Ring knuckle)
	# so rolling your palm left ALWAYS deflects water left and rolling right ALWAYS deflects water right!
	var skel := Hands.skeleton(c)
	if skel != null:
		var bw := Hands.bone_index(skel, "Wrist")
		var bi := Hands.bone_index(skel, "Index_Proximal")
		var br := Hands.bone_index(skel, "Ring_Proximal")
		if bw >= 0 and bi >= 0 and br >= 0:
			var pw := skel.global_transform * skel.get_bone_global_pose(bw).origin
			var pi := skel.global_transform * skel.get_bone_global_pose(bi).origin
			var pr := skel.global_transform * skel.get_bone_global_pose(br).origin
			var tri_n := (pi - pw).cross(pr - pw)
			if tri_n.length_squared() > 1e-7:
				tri_n = tri_n.normalized()
				return tri_n if tri_n.y >= 0.0 else -tri_n
	var fallback := frame.global_basis.y.normalized()
	return fallback if fallback.y >= 0.0 else -fallback


# Visible 4-finger Simpsons hand bone chains (FourFingers shrinks `Little_*` away, so we never collide
# against the hidden 5th finger!) and exact per-segment flesh radii in metres.
const HAND_FINGER_CHAINS := [
	["Thumb_Metacarpal", "Thumb_Proximal", 0.0115],
	["Thumb_Proximal", "Thumb_Distal", 0.0102],
	["Thumb_Distal", "Thumb_Tip", 0.0092],
	["Index_Metacarpal", "Index_Proximal", 0.0110],
	["Index_Proximal", "Index_Intermediate", 0.0096],
	["Index_Intermediate", "Index_Distal", 0.0088],
	["Index_Distal", "Index_Tip", 0.0082],
	["Middle_Metacarpal", "Middle_Proximal", 0.0112],
	["Middle_Proximal", "Middle_Intermediate", 0.0098],
	["Middle_Intermediate", "Middle_Distal", 0.0090],
	["Middle_Distal", "Middle_Tip", 0.0082],
	["Ring_Metacarpal", "Ring_Proximal", 0.0108],
	["Ring_Proximal", "Ring_Intermediate", 0.0094],
	["Ring_Intermediate", "Ring_Distal", 0.0086],
	["Ring_Distal", "Ring_Tip", 0.0080],
]
const HAND_PALM_HALF_THICK := 0.012
const HAND_PALM_EDGE_PAD := 0.0085


static func _posed_bone(skel: Skeleton3D, bone_name: String, fallback: Vector3) -> Vector3:
	var idx := Hands.bone_index(skel, bone_name)
	if idx >= 0:
		return skel.global_transform * skel.get_bone_global_pose(idx).origin
	return fallback


static func _closest_point_on_tri_2d(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> Vector3:
	# Returns Vector3(bary_u, bary_v, bary_w) of the closest point on triangle (a, b, c) to `p`.
	var ab := b - a
	var ac := c - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return Vector3(1.0, 0.0, 0.0)
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return Vector3(0.0, 1.0, 0.0)
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		var v_ab := d1 / maxf(d1 - d3, 1e-8)
		return Vector3(1.0 - v_ab, v_ab, 0.0)
	var cp := p - c
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return Vector3(0.0, 0.0, 1.0)
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		var w_ac := d2 / maxf(d2 - d6, 1e-8)
		return Vector3(1.0 - w_ac, 0.0, w_ac)
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		var w_bc := (d4 - d3) / maxf((d4 - d3) + (d5 - d6), 1e-8)
		return Vector3(0.0, 1.0 - w_bc, w_bc)
	var denom := va + vb + vc
	if absf(denom) < 1e-9:
		return Vector3(1.0, 0.0, 0.0)
	var v := vb / denom
	var w := vc / denom
	return Vector3(1.0 - v - w, v, w)


static func _closest_point_on_tri_3d(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / maxf(d1 - d3, 1e-8))
	var cp := p - c
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / maxf(d2 - d6, 1e-8))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		return b + (c - b) * ((d4 - d3) / maxf((d4 - d3) + (d5 - d6), 1e-8))
	var denom := va + vb + vc
	if absf(denom) < 1e-9:
		return a
	return a + ab * (vb / denom) + ac * (vc / denom)


# Exact 3D point-against-posed-hand-mesh hit test used by arcing jets (e.g. garden_hose.gd).
# Returns Dictionary {hit: bool, surface_pt: Vector3, normal: Vector3}.
static func hand_skin_hit_3d(c: XRController3D, pt: Vector3, stream_radius := 0.008) -> Dictionary:
	var seen := Hands.collision_hand(c)
	var frame: Node3D = seen if seen != null else c
	if frame.global_position.distance_squared_to(pt) > 0.30 * 0.30:
		return {}
	var skel := Hands.skeleton(c)
	if skel == null:
		var palm_fallback := frame.to_global(Hands.PALM)
		if palm_fallback.distance_to(pt) <= 0.028 + stream_radius:
			var n_fb := _true_palm_plane_normal(c, frame)
			return {"hit": true, "surface_pt": palm_fallback + n_fb * 0.012, "normal": n_fb}
		return {}
	var pw := _posed_bone(skel, "Wrist", frame.to_global(Hands.PALM))
	var pt0 := _posed_bone(skel, "Thumb_Metacarpal", pw)
	var pt1 := _posed_bone(skel, "Thumb_Proximal", pt0)
	var pi := _posed_bone(skel, "Index_Proximal", frame.to_global(Hands.KNUCKLES))
	var pm := _posed_bone(skel, "Middle_Proximal", pi)
	var pr := _posed_bone(skel, "Ring_Proximal", pm)
	var hand_n := _true_palm_plane_normal(c, frame)
	for tri: Array in [[pw, pt1, pi], [pw, pi, pm], [pw, pm, pr], [pt0, pt1, pw]]:
		var q := _closest_point_on_tri_3d(pt, tri[0], tri[1], tri[2])
		if q.distance_to(pt) <= HAND_PALM_HALF_THICK + stream_radius:
			return {"hit": true, "surface_pt": q + hand_n * HAND_PALM_HALF_THICK, "normal": hand_n}
	var cuff_end := pw + (pw - pm).normalized() * 0.018
	var qc := Geometry3D.get_closest_point_to_segment(pt, pw, cuff_end)
	if qc.distance_to(pt) <= 0.020 + stream_radius:
		return {"hit": true, "surface_pt": qc + hand_n * 0.016, "normal": hand_n}
	for chain: Array in HAND_FINGER_CHAINS:
		var a := _posed_bone(skel, chain[0], pw)
		var b := _posed_bone(skel, chain[1], a)
		var r_f := float(chain[2])
		var qf := Geometry3D.get_closest_point_to_segment(pt, a, b)
		if qf.distance_to(pt) <= r_f + stream_radius:
			var out_n := (pt - qf).normalized() if qf.distance_squared_to(pt) > 1e-6 else hand_n
			return {"hit": true, "surface_pt": qf + out_n * r_f, "normal": out_n}
	return {}


static func _point_at_y(a: Vector3, b: Vector3, y: float) -> Vector3:
	var dy := a.y - b.y
	if absf(dy) < 1e-6:
		return a
	return a.lerp(b, clampf((a.y - y) / dy, 0.0, 1.0))


# Checks whether either visible VR hand mesh (excluding hands that already deflected an upstream stage)
# intercepts the falling stream segment `seg_start -> seg_end` above `floor_y` by testing the actual posed
# Skeleton3D palm triangles and 4-finger bone capsules along the stream's exact 3D trajectory.
func _check_hand_interception(
	seg_start: Vector3,
	seg_end: Vector3,
	floor_y: float,
	stream_radius := 0.006,
	exclude_hands: Array[XRController3D] = [],
	in_dir := Vector3.DOWN
) -> Dictionary:
	var player_node := get_tree().get_first_node_in_group(Player.GROUP) as Player
	if player_node == null:
		return {}
	var best_y := -INF
	var best := {}
	for c: XRController3D in player_node.hands:
		if exclude_hands.has(c):
			continue
		var seen := Hands.collision_hand(c)
		var frame: Node3D = seen if seen != null else c
		if frame.global_position.y > seg_start.y + 0.22 or frame.global_position.y < floor_y - 0.22:
			continue
		var stream_near := _point_at_y(seg_start, seg_end, clampf(frame.global_position.y, floor_y, seg_start.y))
		var offset := frame.global_position - stream_near
		if absf(offset.x) > 0.30 or absf(offset.z) > 0.30:
			continue
		var skel := Hands.skeleton(c)
		var hit_skin_y := -INF
		var skin_samples: Array[Vector3] = []
		if skel != null:
			var pw := _posed_bone(skel, "Wrist", frame.to_global(Hands.PALM))
			var pt0 := _posed_bone(skel, "Thumb_Metacarpal", pw)
			var pt1 := _posed_bone(skel, "Thumb_Proximal", pt0)
			var pi := _posed_bone(skel, "Index_Proximal", frame.to_global(Hands.KNUCKLES))
			var pm := _posed_bone(skel, "Middle_Proximal", pi)
			var pr := _posed_bone(skel, "Ring_Proximal", pm)
			skin_samples = [pw, pt0, pt1, pi, pm, pr, (pw + pm) * 0.5, (pi + pr) * 0.5]
			# 1. Posed 3D palm triangles:
			var palm_pad := HAND_PALM_EDGE_PAD + stream_radius
			for tri: Array in [[pw, pt1, pi], [pw, pi, pm], [pw, pm, pr], [pt0, pt1, pw]]:
				var v0: Vector3 = tri[0]
				var v1: Vector3 = tri[1]
				var v2: Vector3 = tri[2]
				var st_tri := _point_at_y(seg_start, seg_end, (v0.y + v1.y + v2.y) / 3.0)
				var bary := _closest_point_on_tri_2d(Vector2(st_tri.x, st_tri.z), Vector2(v0.x, v0.z), Vector2(v1.x, v1.z), Vector2(v2.x, v2.z))
				var q3 := v0 * bary.x + v1 * bary.y + v2 * bary.z
				var st_q := _point_at_y(seg_start, seg_end, q3.y)
				var d_xz := Vector2(q3.x - st_q.x, q3.z - st_q.z).length()
				if d_xz <= palm_pad:
					var edge_t := clampf(1.0 - d_xz / maxf(palm_pad, 0.001), 0.25, 1.0)
					var sy := q3.y + HAND_PALM_HALF_THICK * edge_t
					if sy <= seg_start.y - 0.004 and sy >= floor_y + 0.008:
						hit_skin_y = maxf(hit_skin_y, sy)
			# 2. Short visible wrist cuff just behind the wrist joint (2.0 cm wide, matching the mesh):
			var cuff_dir := (pw - pm).normalized() if pw.distance_squared_to(pm) > 1e-6 else frame.global_basis.z
			var cuff_end := pw + cuff_dir * 0.018
			var st_c := _point_at_y(seg_start, seg_end, (pw.y + cuff_end.y) * 0.5)
			var seg_c := Vector2(cuff_end.x - pw.x, cuff_end.z - pw.z)
			var tc := clampf((Vector2(st_c.x, st_c.z) - Vector2(pw.x, pw.z)).dot(seg_c) / maxf(seg_c.length_squared(), 1e-8), 0.0, 1.0)
			var qc3 := pw.lerp(cuff_end, tc)
			var st_qc := _point_at_y(seg_start, seg_end, qc3.y)
			var dc_xz := Vector2(qc3.x - st_qc.x, qc3.z - st_qc.z).length()
			var rc_tot := 0.020 + stream_radius
			if dc_xz <= rc_tot:
				var sy_c := qc3.y + minf(sqrt(maxf(rc_tot * rc_tot - dc_xz * dc_xz, 0.0)), 0.015)
				if sy_c <= seg_start.y - 0.004 and sy_c >= floor_y + 0.008:
					hit_skin_y = maxf(hit_skin_y, sy_c)
			# 3. Every visible posed finger bone capsule (Thumb, Index, Middle, Ring):
			for chain: Array in HAND_FINGER_CHAINS:
				var a := _posed_bone(skel, chain[0], pw)
				var b := _posed_bone(skel, chain[1], a)
				skin_samples.append((a + b) * 0.5)
				skin_samples.append(b)
				var rf := float(chain[2])
				var r_tot := rf + stream_radius
				var st_f := _point_at_y(seg_start, seg_end, (a.y + b.y) * 0.5)
				var ab2 := Vector2(b.x - a.x, b.z - a.z)
				var len2 := ab2.length_squared()
				var tf := clampf((Vector2(st_f.x, st_f.z) - Vector2(a.x, a.z)).dot(ab2) / len2, 0.0, 1.0) if len2 > 1e-8 else 0.0
				var qf3 := a.lerp(b, tf)
				var st_qf := _point_at_y(seg_start, seg_end, qf3.y)
				var df_xz := Vector2(qf3.x - st_qf.x, qf3.z - st_qf.z).length()
				if df_xz <= r_tot:
					var sy_f := qf3.y + minf(sqrt(maxf(r_tot * r_tot - df_xz * df_xz, 0.0)), rf)
					if sy_f <= seg_start.y - 0.004 and sy_f >= floor_y + 0.008:
						hit_skin_y = maxf(hit_skin_y, sy_f)
		else:
			# Headless synthetic controller without a loaded hand mesh: tight palm + index capsule only.
			var p_palm := frame.to_global(Hands.PALM)
			var p_tip := frame.to_global(Hands.FINGER)
			skin_samples = [p_palm, (p_palm + p_tip) * 0.5, p_tip]
			var st_s := _point_at_y(seg_start, seg_end, (p_palm.y + p_tip.y) * 0.5)
			var seg_f := Vector2(p_tip.x - p_palm.x, p_tip.z - p_palm.z)
			var tf_s := clampf((Vector2(st_s.x, st_s.z) - Vector2(p_palm.x, p_palm.z)).dot(seg_f) / maxf(seg_f.length_squared(), 1e-8), 0.0, 1.0)
			var qs := p_palm.lerp(p_tip, tf_s)
			var st_qs := _point_at_y(seg_start, seg_end, qs.y)
			if Vector2(qs.x - st_qs.x, qs.z - st_qs.z).length() <= 0.022 + stream_radius and qs.y <= seg_start.y - 0.004 and qs.y >= floor_y + 0.008:
				hit_skin_y = qs.y + 0.010

		if hit_skin_y > best_y:
			best_y = hit_skin_y
			var hand_n := _true_palm_plane_normal(c, frame)
			var downhill := Vector3.DOWN - hand_n * Vector3.DOWN.dot(hand_n)
			var in_tang := in_dir - hand_n * in_dir.dot(hand_n)
			var flow_on_palm := downhill * 0.80 + in_tang * 0.35
			var horiz := Vector3(flow_on_palm.x, 0.0, flow_on_palm.z)
			var tilt := clampf(Vector2(downhill.x, downhill.z).length(), 0.0, 1.0)
			if horiz.length_squared() < 0.010:
				var tip_fwd := Hands.seen_bone(c, "Middle_Tip") - Hands.seen_bone(c, "Wrist")
				horiz = Vector3(tip_fwd.x, 0.0, tip_fwd.z)
				if horiz.length_squared() < 0.001:
					var fwd := -frame.global_basis.z
					horiz = Vector3(fwd.x, 0.0, fwd.z)
				if horiz.length_squared() < 0.001:
					horiz = Vector3.RIGHT
				tilt = maxf(tilt, 0.25)
			var out_dir := horiz.normalized()
			var out_2d := Vector2(out_dir.x, out_dir.z)
			var perp_2d := Vector2(-out_2d.y, out_2d.x)
			var st_hit := _point_at_y(seg_start, seg_end, hit_skin_y)
			var hit_pt := Vector3(st_hit.x, hit_skin_y, st_hit.z)
			# Follow actual 3D posed hand bones inside the downhill corridor along `out_dir` (using each
			# bone's true 3D Y height!) so water hugs tilted palms, fingertips, and vertical hands alike
			# without ever shooting horizontally across empty air beside a sideways hand:
			var best_edge := hit_pt
			var best_score := 0.0
			for sp_bone: Vector3 in skin_samples:
				if sp_bone.y > hit_pt.y + 0.006 or hit_pt.y - sp_bone.y > 0.095:
					continue
				var rel2 := Vector2(sp_bone.x - hit_pt.x, sp_bone.z - hit_pt.z)
				var along := rel2.dot(out_2d)
				var across := absf(rel2.dot(perp_2d))
				if along < -0.003 or along > 0.082 or across > 0.026:
					continue
				var score := along + (hit_pt.y - sp_bone.y) * 0.28
				if score > best_score:
					best_score = score
					best_edge = sp_bone
			var spill_from := best_edge + out_dir * 0.011 - Vector3(0.0, 0.008, 0.0)
			spill_from.y = minf(spill_from.y, hit_pt.y - 0.008)
			var sheet_run := clampf(Vector2(spill_from.x - hit_pt.x, spill_from.z - hit_pt.z).length(), 0.011, 0.088)
			var throw_out := (0.018 + 0.095 * tilt) * clampf(sheet_run / 0.045, 0.45, 1.0)
			var throw_slope := clampf(throw_out / 0.24, 0.06, 0.38)
			best = {
				"hand": c,
				"player": player_node,
				"hit_pt": hit_pt,
				"spill_from": spill_from,
				"out_dir": out_dir,
				"throw_slope": throw_slope,
				"splash_dir": (hand_n * 0.75 + out_dir * 0.65).normalized(),
			}
	return best


func _ray_hit(from_pt: Vector3, to_pt: Vector3, exclude_rids: Array[RID]) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(from_pt, to_pt, STREAM_MASK, exclude_rids)
	return get_world_3d().direct_space_state.intersect_ray(ray)


func _landing_hit(drop_from: Vector3) -> Dictionary:
	return _ray_hit(drop_from, drop_from + Vector3.DOWN * FALLS, past)


func _catching_vessel(seg_start: Vector3, seg_end: Vector3, hit: Dictionary) -> Vessel:
	var end_y: float = (hit["position"] as Vector3).y if not hit.is_empty() else seg_end.y
	var hit_col: Object = hit.get("collider") if not hit.is_empty() else null
	var into: Vessel = null
	for vessel: Vessel in get_tree().get_nodes_in_group(Vessel.GROUP):
		if vessel == from:
			continue
		var brim_y := (vessel.global_transform * Vector3(0.0, vessel.deep, 0.0)).y
		var probe_y := clampf(maxf(brim_y + 0.02, end_y + 0.02), seg_end.y, seg_start.y)
		var probe_pt := _point_at_y(seg_start, seg_end, probe_y)
		var at := vessel.catches(probe_pt)
		if at <= -INF or at <= end_y - 0.02:
			continue
		# A solid movable object (e.g. a tilted plate or upside-down mug) held in the air above a sink basin's
		# water surface intercepts and deflects the stream BEFORE it reaches the basin below!
		if hit_col is RigidBody3D and hit_col != vessel.body and end_y > vessel.surface().y + 0.012:
			continue
		if into == null or vessel.mouth.x * vessel.mouth.y < into.mouth.x * into.mouth.y:
			into = vessel
	return into


static func _collider_local_box(collider: CollisionObject3D, hold: Holdable) -> AABB:
	if hold is Carried:
		return (hold as Carried).box
	if hold is Hinge:
		return (hold as Hinge)._box
	if hold is Slide:
		return (hold as Slide)._box
	var merged := AABB()
	var any := false
	for child in collider.get_children():
		if child is CollisionShape3D and (child as CollisionShape3D).shape != null:
			var cs := child as CollisionShape3D
			var dm := cs.shape.get_debug_mesh()
			var sub := cs.transform * dm.get_aabb() if dm != null else AABB(cs.position - Vector3.ONE * 0.1, Vector3.ONE * 0.2)
			merged = sub if not any else merged.merge(sub)
			any = true
	return merged if any else AABB(Vector3(-0.12, -0.12, -0.12), Vector3(0.24, 0.24, 0.24))


# Computes surface sheeting and rim run-off when a falling stream strikes any solid movable object
# (plates, upside-down cups/bowls, saucepans, tools, books, hinged doors/lids, drawers) or a sloped
# static surface (such as Marge's car hood/windshield). Returns {} when the hit is a flat static counter
# or floor where water should form a Puddle instead.
func _compute_object_deflection(hit: Dictionary, in_dir: Vector3) -> Dictionary:
	if hit.is_empty():
		return {}
	var collider := hit.get("collider") as CollisionObject3D
	if collider == null or collider.has_meta(&"car_wash"):
		return {}
	var hit_pt: Vector3 = hit["position"]
	var n: Vector3 = (hit["normal"] as Vector3).normalized()
	var is_movable := collider is RigidBody3D
	var is_sloped_static := (not is_movable) and n.y >= 0.10 and n.y <= 0.72
	if not is_movable and not is_sloped_static:
		return {}

	var hold: Holdable = collider.get_meta("holdable") if collider.has_meta("holdable") else null
	var local_box := _collider_local_box(collider, hold) if is_movable else AABB()
	var n_surf := n if n.y >= -0.05 else Vector3(n.x, 0.0, n.z).normalized()
	if n_surf.length_squared() < 1e-4:
		n_surf = Vector3.UP

	var downhill := Vector3.DOWN - n_surf * Vector3.DOWN.dot(n_surf)
	var in_tang := in_dir - n_surf * in_dir.dot(n_surf)
	var flow_vec := downhill * 0.80 + in_tang * 0.35
	var horiz := Vector3(flow_vec.x, 0.0, flow_vec.z)
	var tilt := clampf(Vector2(downhill.x, downhill.z).length(), 0.0, 1.0)
	if horiz.length_squared() < 0.004:
		var center_world := collider.global_transform * local_box.get_center() if is_movable else hit_pt
		var radial := Vector3(hit_pt.x - center_world.x, 0.0, hit_pt.z - center_world.z)
		if radial.length_squared() > 0.00002:
			horiz = radial
		else:
			var bx := collider.global_basis.x
			horiz = Vector3(bx.x, 0.0, bx.z)
			if horiz.length_squared() < 0.001:
				horiz = Vector3.RIGHT
		tilt = maxf(tilt, 0.18)
	var out_dir := horiz.normalized()

	var sheet_dir_3d := Vector3.DOWN
	if n_surf.y > 0.18:
		var dy_per_m := clampf(-(n_surf.x * out_dir.x + n_surf.z * out_dir.z) / n_surf.y, -2.5, -0.02)
		sheet_dir_3d = Vector3(out_dir.x, dy_per_m, out_dir.z).normalized()
	else:
		sheet_dir_3d = flow_vec.normalized() if flow_vec.length_squared() > 1e-5 else Vector3.DOWN
		if sheet_dir_3d.y > -0.10:
			sheet_dir_3d = (out_dir * 0.50 + Vector3.DOWN * 0.86).normalized()

	var s_obb := 0.26
	if is_movable and local_box.size.length_squared() > 1e-5:
		var to_loc := collider.global_transform.affine_inverse()
		var grown := local_box.grow(0.006)
		var p_loc := (to_loc * hit_pt).clamp(local_box.position, local_box.end)
		var d_loc := (to_loc.basis * sheet_dir_3d).normalized()
		var t_exit := 0.45
		for axis in 3:
			if d_loc[axis] > 1e-4:
				t_exit = minf(t_exit, (grown.end[axis] - p_loc[axis]) / d_loc[axis])
			elif d_loc[axis] < -1e-4:
				t_exit = minf(t_exit, (grown.position[axis] - p_loc[axis]) / d_loc[axis])
		var world_len := (collider.global_transform.basis * (d_loc * maxf(t_exit, 0.012))).length()
		s_obb = clampf(world_len, 0.014, 0.42)

	# Probe the actual physics silhouette in 4 steps + 1 midpoint bisection so round plates, curved bowls
	# and narrow tools spill right at their true 3D rim instead of floating out to an AABB corner.
	var space := get_world_3d().direct_space_state
	var col_mask := collider.collision_layer
	var probe_n := (n_surf if n_surf.y > 0.25 else Vector3(n_surf.x, 0.35, n_surf.z)).normalized()
	var last_pt := hit_pt
	var last_u := 0.0
	var stepped_off := false
	if col_mask != 0:
		for step_k in range(1, 6):
			var u := 1.12 if step_k == 5 else float(step_k) * 0.25
			var cand := hit_pt + sheet_dir_3d * (s_obb * u)
			var p_ray := PhysicsRayQueryParameters3D.create(cand + probe_n * 0.045, cand - probe_n * 0.075, col_mask)
			var p_hit := space.intersect_ray(p_ray)
			if not p_hit.is_empty() and p_hit.get("collider") == collider:
				var surf_pt: Vector3 = p_hit["position"]
				surf_pt.y = minf(surf_pt.y, hit_pt.y + 0.002)
				last_pt = surf_pt
				last_u = u
			else:
				stepped_off = true
				var mid_u := (last_u + u) * 0.5
				var mid_cand := hit_pt + sheet_dir_3d * (s_obb * mid_u)
				p_ray.from = mid_cand + probe_n * 0.045
				p_ray.to = mid_cand - probe_n * 0.075
				var m_hit := space.intersect_ray(p_ray)
				if not m_hit.is_empty() and m_hit.get("collider") == collider:
					var m_pt: Vector3 = m_hit["position"]
					m_pt.y = minf(m_pt.y, hit_pt.y + 0.002)
					last_pt = m_pt
				break
	if last_pt.distance_squared_to(hit_pt) < 0.010 * 0.010:
		last_pt = hit_pt + sheet_dir_3d * maxf(s_obb * 0.6, 0.014)
	var spill_from := last_pt + out_dir * (0.010 if stepped_off else 0.006) - Vector3(0.0, 0.005, 0.0)
	spill_from.y = minf(spill_from.y, hit_pt.y - 0.004)
	if is_sloped_static and not stepped_off and hit_pt.y - spill_from.y < 0.018:
		return {}
	var sheet_len := hit_pt.distance_to(spill_from)
	var throw_slope := clampf((0.06 + 0.26 * tilt) * clampf(sheet_len / 0.06, 0.45, 1.15), 0.05, 0.36)
	return {
		"collider": collider,
		"holdable": hold,
		"is_movable": is_movable,
		"hit_pt": hit_pt,
		"spill_from": spill_from,
		"out_dir": out_dir,
		"throw_slope": throw_slope,
		"splash_dir": (n_surf * 0.72 + out_dir * 0.68).normalized(),
	}


func _pulse_water_patter(hand: XRController3D, dt: float, strength_scale := 1.0) -> void:
	if hand == null:
		return
	var key := hand.get_instance_id()
	var rem := float(_patter_cds.get(key, 0.0)) - dt
	if rem <= 0.0:
		rem = randf_range(0.044, 0.068)
		Haptics.pulse(hand, lerpf(0.12, 0.30, minf(flow, 1.0)) * strength_scale * randf_range(0.8, 1.15), 0.024, randf_range(135.0, 178.0))
	_patter_cds[key] = rem


func _deliver_terminal(seg_start: Vector3, seg_end: Vector3, hit: Dictionary, into: Vessel, dt: float, share := 1.0, stage_past: Array[RID] = []) -> Vector3:
	var end: Vector3 = hit["position"] if not hit.is_empty() else seg_end
	var litres := flow * FULL * share * dt
	var tree := get_tree()
	if tree and litres > 0.0:
		Fire.douse_segment(tree, seg_start, end, 0.12, litres)
	if into != null:
		into.add(litres, liquid)
		var surf_y := into.surface().y
		var at_surf := _point_at_y(seg_start, seg_end, surf_y)
		end = Vector3(at_surf.x, surf_y, at_surf.z)
		into.stir_ripples_at(end)
	elif not hit.is_empty():
		var hit_col: Object = hit.get("collider")
		if hit_col != null and hit_col.has_meta(&"car_wash"):
			# Curved/sloped vehicle bodywork sheds water off the nearest rocker sill or bumper onto the floor
			# instead of trapping tabletop puddles in the sunken hood valley!
			var cw = hit_col.get_meta(&"car_wash")
			if cw != null and cw.has_method("shed_point"):
				var drip_pt: Vector3 = cw.shed_point(end, hit["normal"])
				var floor_ray := PhysicsRayQueryParameters3D.create(drip_pt + Vector3(0, 0.05, 0), drip_pt + Vector3.DOWN * FALLS, Layers.WORLD | Layers.HAND_WORLD, stage_past)
				var fhit := get_world_3d().direct_space_state.intersect_ray(floor_ray)
				if not fhit.is_empty() and (fhit["normal"] as Vector3).y > 0.65:
					place_puddle(tree.current_scene, fhit["position"], litres, liquid, fhit.get("collider"))
		elif (hit["normal"] as Vector3).y > 0.7:
			place_puddle(tree.current_scene, end, litres, liquid, hit_col)
		elif tree and litres > 0.0:
			Fire.douse(tree, end, 0.16, litres)
	elif tree and litres > 0.0:
		Fire.douse(tree, end, 0.16, litres)
	return end


# Start on the landing spot's acoustic path on the first mixer frame.
func _sound_at(point: Vector3) -> void:
	_sound.global_position = point
	if not _sound.playing and _sound.stream:
		var walls := get_tree().get_first_node_in_group(SoundWalls.GROUP) as SoundWalls
		if walls:
			walls.place(_sound)
		_sound.play()


# Checks whether `hit_pos` landed on a narrow horizontal divider/saddle between two adjacent open basins
# (such as the kitchen sink's middle divider between the west and east bowls). If so, returns the two
# basins, their edge spillover points, and their proportional flow shares so water pools on the divider
# and splits into two streams filling both basins simultaneously.
func _find_divider_split(hit_pos: Vector3) -> Dictionary:
	var nearby: Array[Dictionary] = []
	for vessel: Vessel in get_tree().get_nodes_in_group(Vessel.GROUP):
		if vessel == from or vessel.sealed or not vessel.is_visible_in_tree():
			continue
		var up_v := vessel.global_basis.y
		if up_v.y < 0.85:
			continue
		var brim_y := vessel.global_position.y + vessel.deep
		if absf(brim_y - hit_pos.y) > 0.045:
			continue
		var loc := vessel.global_transform.affine_inverse() * hit_pos
		var dx := maxf(absf(loc.x) - vessel.mouth.x, 0.0)
		var dz := maxf(absf(loc.z) - vessel.mouth.y, 0.0)
		var gap := Vector2(dx, dz).length()
		if gap > 0.060:
			continue
		# Clamp a spillover point 1.6 cm inside the nearest rim of this basin:
		var in_x := clampf(loc.x, -maxf(vessel.mouth.x - 0.016, 0.0), maxf(vessel.mouth.x - 0.016, 0.0))
		var in_z := clampf(loc.z, -maxf(vessel.mouth.y - 0.016, 0.0), maxf(vessel.mouth.y - 0.016, 0.0))
		var rim_in_world := vessel.global_transform * Vector3(in_x, vessel.deep - 0.004, in_z)
		var dir2 := Vector2(rim_in_world.x - hit_pos.x, rim_in_world.z - hit_pos.z)
		if dir2.length_squared() < 1e-6:
			continue
		nearby.append({
			"vessel": vessel,
			"gap": gap,
			"rim_pt": rim_in_world,
			"dir2": dir2.normalized(),
		})
	if nearby.size() < 2:
		return {}
	for i in nearby.size():
		for j in range(i + 1, nearby.size()):
			var a := nearby[i]
			var b := nearby[j]
			if (a.dir2 as Vector2).dot(b.dir2 as Vector2) < -0.55:
				var da := maxf(float(a.gap), 0.002)
				var db := maxf(float(b.gap), 0.002)
				var share_a := clampf(db / (da + db), 0.15, 0.85)
				return {
					"a": a.vessel,
					"b": b.vessel,
					"rim_a": a.rim_pt,
					"rim_b": b.rim_pt,
					"dir_a": a.dir2,
					"share_a": share_a,
					"share_b": 1.0 - share_a,
				}
	return {}


func _hide_unused_pool(used_falls: int, used_sheets: int, used_splashes: int) -> void:
	for i in range(used_falls, _fall_columns.size()):
		_fall_columns[i].visible = false
	for i in range(used_sheets, _sheet_columns.size()):
		_sheet_columns[i].visible = false
	for i in range(used_splashes, _splashes.size()):
		_splashes[i].emitting = false


func _physics_process(dt: float) -> void:
	if flow <= 0.0 or not is_visible_in_tree():
		return
	var tree := get_tree()
	if arc_points.size() >= 2 and tree:
		Fire.douse_path(tree, arc_points, 0.14, flow * FULL * dt)
	var seg_start := global_position
	var cur_thick := lerpf(THIN, THICK, minf(flow, 1.0))
	var cur_share := 1.0
	var slope_xz := Vector2.ZERO
	var stage_past: Array[RID] = past.duplicate()
	var used_hands: Array[XRController3D] = []
	deflectors.clear()
	split_active = false
	_divider_pool.visible = false

	var used_falls := 0
	var used_sheets := 0
	var used_splashes := 0
	var sound_pt := seg_start

	for stage_idx in MAX_DEFLECTIONS + 1:
		var seg_end := seg_start + Vector3(slope_xz.x * FALLS, -FALLS, slope_xz.y * FALLS)
		var in_dir := incoming_dir if stage_idx == 0 else (seg_end - seg_start).normalized()
		var probe_hit := _ray_hit(seg_start, seg_end, stage_past)
		var raw_floor_y: float = (probe_hit["position"] as Vector3).y if not probe_hit.is_empty() else seg_end.y

		# 1. Check whether either VR hand (not already visited upstream) intercepts this falling segment:
		if stage_idx < MAX_DEFLECTIONS:
			var hand_hit := _check_hand_interception(seg_start, seg_end, raw_floor_y, cur_thick, used_hands, in_dir)
			if not hand_hit.is_empty():
				var hand: XRController3D = hand_hit["hand"]
				var player_node: Node = hand_hit["player"]
				var hit_pt: Vector3 = hand_hit["hit_pt"]
				var spill_from: Vector3 = hand_hit["spill_from"]
				var out_dir: Vector3 = hand_hit["out_dir"]
				var throw_slope: float = float(hand_hit["throw_slope"])

				if player_node.has_method("wash_hand"):
					player_node.wash_hand(hand, dt * 2.4)
				hand.set_meta("wet_until_ms", Time.get_ticks_msec() + 3500)
				_pulse_water_patter(hand, dt, 1.0)

				if tree:
					Fire.douse_segment(tree, seg_start, hit_pt, 0.12, flow * FULL * cur_share * dt)
				_place_segment(_fall_columns[used_falls], seg_start, hit_pt, cur_thick)
				used_falls += 1
				_place_segment(_sheet_columns[used_sheets], hit_pt, spill_from, cur_thick * 1.15)
				used_sheets += 1

				if used_splashes < _splashes.size() - 1:
					var sp := _splashes[used_splashes]
					sp.direction = hand_hit["splash_dir"]
					sp.spread = 78.0
					sp.global_position = hit_pt
					sp.emitting = true
					used_splashes += 1

				if deflectors.is_empty():
					sound_pt = hit_pt
				used_hands.append(hand)
				deflectors.append(hand)
				seg_start = spill_from
				slope_xz = Vector2(out_dir.x, out_dir.z) * throw_slope
				cur_thick *= 0.88
				cur_share *= 0.93
				continue

		# 2. Check whether an unblocked upright open Vessel catches this falling segment:
		var catching := _catching_vessel(seg_start, seg_end, probe_hit)

		# 3. If no upright Vessel caught it yet, check whether a solid prop / sloped surface deflects it:
		if catching == null and stage_idx < MAX_DEFLECTIONS:
			var obj_hit := _compute_object_deflection(probe_hit, in_dir)
			if not obj_hit.is_empty():
				var collider: CollisionObject3D = obj_hit["collider"]
				var hold: Holdable = obj_hit["holdable"]
				var hit_pt_o: Vector3 = obj_hit["hit_pt"]
				var spill_from_o: Vector3 = obj_hit["spill_from"]
				var out_dir_o: Vector3 = obj_hit["out_dir"]
				var throw_slope_o: float = float(obj_hit["throw_slope"])

				# Subtle droplet-patter haptics felt through any hand holding the deflecting object!
				if hold != null:
					if hold.holder != null:
						_pulse_water_patter(hold.holder, dt, 0.58)
					if hold is Carried and (hold as Carried).second_holder != null:
						_pulse_water_patter((hold as Carried).second_holder, dt, 0.58)

				if tree:
					Fire.douse_segment(tree, seg_start, hit_pt_o, 0.12, flow * FULL * cur_share * dt)
				_place_segment(_fall_columns[used_falls], seg_start, hit_pt_o, cur_thick)
				used_falls += 1
				_place_segment(_sheet_columns[used_sheets], hit_pt_o, spill_from_o, cur_thick * 1.18)
				used_sheets += 1

				if used_splashes < _splashes.size() - 1:
					var sp_o := _splashes[used_splashes]
					sp_o.direction = obj_hit["splash_dir"]
					sp_o.spread = 74.0
					sp_o.global_position = hit_pt_o
					sp_o.emitting = true
					used_splashes += 1

				if deflectors.is_empty():
					sound_pt = hit_pt_o
				if bool(obj_hit["is_movable"]):
					stage_past.append(collider.get_rid())
				deflectors.append(collider)
				seg_start = spill_from_o
				slope_xz = Vector2(out_dir_o.x, out_dir_o.z) * throw_slope_o
				cur_thick *= 0.88
				cur_share *= 0.94
				continue

		# 4. Terminal landing: check dual-basin sink divider saddle split first, then Vessel / Puddle delivery:
		if not probe_hit.is_empty() and catching == null and (probe_hit["normal"] as Vector3).y > 0.72 and used_falls + 1 < _fall_columns.size() and used_sheets < _sheet_columns.size():
			var saddle_pt: Vector3 = probe_hit["position"]
			var split := _find_divider_split(saddle_pt)
			if not split.is_empty():
				split_active = true
				var va: Vessel = split["a"]
				var vb: Vessel = split["b"]
				var share_a: float = float(split["share_a"])
				var share_b: float = float(split["share_b"])
				va.add(flow * FULL * cur_share * share_a * dt, liquid)
				vb.add(flow * FULL * cur_share * share_b * dt, liquid)
				var rim_a: Vector3 = split["rim_a"]
				var rim_b: Vector3 = split["rim_b"]
				var end_a := Vector3(rim_a.x, va.surface().y, rim_a.z)
				var end_b := Vector3(rim_b.x, vb.surface().y, rim_b.z)
				va.stir_ripples_at(end_a)
				vb.stir_ripples_at(end_b)

				_place_segment(_fall_columns[used_falls], seg_start, saddle_pt, cur_thick)
				used_falls += 1
				var dir_a: Vector2 = split["dir_a"]
				var yaw := atan2(-dir_a.y, dir_a.x)
				var pool_across := 0.015 + 0.005 * minf(flow, 1.0)
				var pool_along := 0.036 + 0.016 * minf(flow, 1.0)
				_divider_pool.visible = true
				_divider_pool.global_transform = Transform3D(
					Basis(Vector3.UP, yaw).scaled(Vector3(pool_across, 1.0, pool_along)),
					saddle_pt + Vector3(0.0, 0.002, 0.0)
				)
				var lip_a := saddle_pt + Vector3(dir_a.x, 0.0, dir_a.y) * 0.012
				var lip_b := saddle_pt - Vector3(dir_a.x, 0.0, dir_a.y) * 0.012
				_place_segment(_sheet_columns[used_sheets], lip_a, end_a, cur_thick * sqrt(share_a) * 0.95)
				used_sheets += 1
				_place_segment(_fall_columns[used_falls], lip_b, end_b, cur_thick * sqrt(share_b) * 0.95)
				used_falls += 1

				var sp_s0 := _splashes[mini(used_splashes, _splashes.size() - 1)]
				sp_s0.direction = Vector3.UP
				sp_s0.spread = 72.0
				sp_s0.global_position = saddle_pt
				sp_s0.emitting = true
				used_splashes = mini(used_splashes + 1, _splashes.size())
				if used_splashes < _splashes.size():
					var sp_s1 := _splashes[used_splashes]
					sp_s1.direction = Vector3.UP
					sp_s1.spread = 65.0
					sp_s1.global_position = end_a if (Time.get_ticks_msec() / 90) % 2 == 0 else end_b
					sp_s1.emitting = true
					used_splashes += 1

				deflection_count = deflectors.size()
				diverted = deflection_count > 0
				diverted_to = saddle_pt
				_hide_unused_pool(used_falls, used_sheets, used_splashes)
				_sound_at(sound_pt if diverted else saddle_pt)
				_sound.volume_db = linear_to_db(lerpf(0.32, 1.0, minf(flow, 1.0)))
				return

		var land_end := _deliver_terminal(seg_start, seg_end, probe_hit, catching, dt, cur_share, stage_past)
		var struck_car := false
		var car_sill_pt := Vector3.ZERO
		var car_floor_hit := {}
		if not probe_hit.is_empty() and catching == null:
			var p_col: Object = probe_hit.get("collider")
			if p_col != null and p_col.has_meta(&"car_wash"):
				struck_car = true
				var cw = p_col.get_meta(&"car_wash")
				if cw != null and cw.has_method("shed_point"):
					car_sill_pt = cw.shed_point(land_end, probe_hit["normal"])
					var fray := PhysicsRayQueryParameters3D.create(car_sill_pt + Vector3(0, 0.05, 0), car_sill_pt + Vector3.DOWN * FALLS, Layers.WORLD | Layers.HAND_WORLD, stage_past)
					car_floor_hit = get_world_3d().direct_space_state.intersect_ray(fray)

		if struck_car and seg_start.distance_to(land_end) < 0.08:
			_fall_columns[used_falls].visible = false
		else:
			_place_segment(_fall_columns[used_falls], seg_start, land_end, cur_thick)
		used_falls += 1

		var sp_end := _splashes[mini(used_splashes, _splashes.size() - 1)]
		sp_end.direction = Vector3.UP
		sp_end.spread = 65.0
		sp_end.global_position = land_end
		sp_end.emitting = true
		used_splashes = mini(used_splashes + 1, _splashes.size())

		if not car_floor_hit.is_empty() and used_falls < _fall_columns.size():
			var f_pos: Vector3 = car_floor_hit["position"]
			_place_segment(_fall_columns[used_falls], car_sill_pt, f_pos, cur_thick * 0.72)
			used_falls += 1
			if used_splashes < _splashes.size():
				var sp_car := _splashes[used_splashes]
				sp_car.direction = Vector3.UP
				sp_car.spread = 65.0
				sp_car.global_position = f_pos
				sp_car.emitting = true
				used_splashes += 1

		deflection_count = deflectors.size()
		diverted = deflection_count > 0
		diverted_to = land_end
		_hide_unused_pool(used_falls, used_sheets, used_splashes)
		_sound_at(sound_pt if diverted else land_end)
		_sound.volume_db = linear_to_db(lerpf(0.38 if diverted else 0.30, 1.0, minf(flow, 1.0)))
		return


class Puddle extends MeshInstance3D:
	const MAX_RADIUS := 0.52
	var water := 0.0
	var colour := Water.COLOUR
	var surface_bounds := Rect2()
	var cliff_m := PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0])
	var has_cliff := false
	var nearest_cliff_idx := 0
	var nearest_cliff_m := 1.0
	var _waterfall: Water
	var _probed_radius := -1.0
	var _probe_origin := Vector3.INF
	var support: WeakRef
	var _support_transform := Transform3D.IDENTITY
	var _probe_steps := 0
	var _wipe_tick := 0

	func set_colour(c: Color) -> void:
		if colour == c:
			return
		colour = c
		if material_override is ShaderMaterial:
			(material_override as ShaderMaterial).set_shader_parameter("water", colour)
		if _waterfall != null:
			_waterfall.set_liquid(colour)

	# Extend the eight support checks as a puddle spreads. Recheck from the centre if
	# the puddle or its support moves. A growing puddle on a flat counter only tests each point once.
	func probe_cliffs(radius: float, reset: bool) -> void:
		var steps := clampi(ceili((radius + 0.075) / 0.035), 1, 16)
		if reset:
			_probe_steps = 0
			cliff_m.fill(1.0)
			has_cliff = false
			nearest_cliff_m = 1.0
			nearest_cliff_idx = 0
		if steps <= _probe_steps:
			return
		var space := get_world_3d().direct_space_state
		var c := global_position
		for k in 8:
			if cliff_m[k] < 1.0:
				continue
			var ang := float(k) * PI * 0.25
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			var last_ok := _probe_steps * 0.035
			var hit_edge := false
			for s in range(_probe_steps + 1, steps + 1):
				var d := float(s) * 0.035
				if _supported_at(space, c + dir * d, c.y):
					last_ok = d
				else:
					hit_edge = true
					var lo := last_ok
					var hi := d
					for _b in 3:
						var mid := (lo + hi) * 0.5
						if _supported_at(space, c + dir * mid, c.y):
							lo = mid
						else:
							hi = mid
					last_ok = lo
					break
			if not hit_edge:
				cliff_m[k] = 1.0
			else:
				has_cliff = true
				cliff_m[k] = maxf(last_ok, 0.020)
				if cliff_m[k] < nearest_cliff_m:
					nearest_cliff_m = cliff_m[k]
					nearest_cliff_idx = k

		_probe_steps = steps

	static func _supported_at(space: PhysicsDirectSpaceState3D, pt: Vector3, surface_y: float) -> bool:
		var ray := PhysicsRayQueryParameters3D.create(
			Vector3(pt.x, surface_y + 0.030, pt.z),
			Vector3(pt.x, surface_y - 0.022, pt.z),
			Layers.WORLD | Layers.HAND_WORLD | Layers.DOORS | Layers.HINGED
		)
		var hit := space.intersect_ray(ray)
		return not hit.is_empty() and hit.normal.y > 0.93 and absf(hit.position.y - surface_y) < 0.012

	func _physics_process(dt: float) -> void:
		_step_puddle(dt)

	func _step_puddle(dt: float) -> void:
		var dry_rate := 0.018 + water * 0.18
		_wipe_tick = (_wipe_tick + 1) % 3
		if _wipe_tick == 0 and _wiped_nearby():
			dry_rate = 0.85 + water * 3.6
		water -= dry_rate * dt
		if water <= 0.0005:
			if _waterfall != null:
				_waterfall.flow = 0.0
			queue_free()
			return
		clamp_and_update(dt)

	func clamp_and_update(dt: float) -> void:
		var across := minf(sqrt(maxf(water, 0.0) / 1.4), MAX_RADIUS)
		var base := support.get_ref() as Node3D if support else null
		var xf := base.global_transform if base else Transform3D.IDENTITY
		var moved := not _probe_origin.is_finite() or not global_position.is_equal_approx(_probe_origin) or not xf.is_equal_approx(_support_transform)
		if moved or across > _probed_radius + 0.035:
			probe_cliffs(across, moved)
			_probe_origin = global_position
			_support_transform = xf
			_probed_radius = across

		var rx := across
		var rz := across
		var spilling := false

		if has_cliff and across > nearest_cliff_m + 0.012 and water > 0.018 and is_inside_tree():
			# Elevated puddle reached the lip of the counter/workbench/table: cascade excess water over the nearest edge!
			var ang := float(nearest_cliff_idx) * PI * 0.25
			var edge_dir := Vector3(cos(ang), 0.0, sin(ang))
			var drop_pos := global_position + edge_dir * (nearest_cliff_m + 0.028) - Vector3(0.0, 0.012, 0.0)
			if dt > 0.0:
				spilling = true
				if _waterfall == null:
					_waterfall = Water.new()
					_waterfall.name = "puddle edge waterfall"
					_waterfall.top_level = true
					_waterfall.set_liquid(colour)
					add_child(_waterfall)
				var excess := maxf(across - nearest_cliff_m, 0.005)
				var spill_flow := clampf(excess * 4.2, 0.12, 0.85)
				var drained := minf(water - 0.014, spill_flow * Water.FULL * dt)
				water -= maxf(drained, 0.0)
				_waterfall.set_liquid(colour)
				_waterfall.global_position = drop_pos
				_waterfall.flow = spill_flow if drained > 0.00005 else 0.0
			else:
				var instant_spill := (water - 0.018) * 0.35
				if instant_spill > 0.003:
					water -= instant_spill
					Water.splash(get_world_3d(), get_tree().current_scene, drop_pos, instant_spill, colour)
			across = minf(sqrt(maxf(water, 0.0) / 1.4), MAX_RADIUS)
			rx = across
			rz = across
		elif surface_bounds.size.x > 0.02 and surface_bounds.size.y > 0.02:
			var margin := 0.012
			var bx0 := surface_bounds.position.x + margin
			var bx1 := surface_bounds.end.x - margin
			var bz0 := surface_bounds.position.y + margin
			var bz1 := surface_bounds.end.y - margin
			var pos := global_position
			pos.x = clampf(pos.x, bx0, bx1)
			pos.z = clampf(pos.z, bz0, bz1)
			var max_rx := maxf(minf(pos.x - bx0, bx1 - pos.x), 0.015)
			var max_rz := maxf(minf(pos.z - bz0, bz1 - pos.z), 0.015)
			rx = minf(across, max_rx)
			rz = minf(across, max_rz)
			global_position = pos

		if not spilling and _waterfall != null and _waterfall.flow > 0.0:
			_waterfall.flow = 0.0

		var sx := maxf(rx, 0.005)
		var sz := maxf(rz, 0.005)
		scale = Vector3(sx, 1.0, sz)
		if material_override is ShaderMaterial:
			var sm := material_override as ShaderMaterial
			sm.set_shader_parameter("wet", clampf(water / 0.04, 0.25, 1.0))
			if has_cliff:
				var ref_s := maxf(maxf(sx, sz), 0.01)
				sm.set_shader_parameter("cliff_a", Vector4(cliff_m[0] / ref_s, cliff_m[1] / ref_s, cliff_m[2] / ref_s, cliff_m[3] / ref_s))
				sm.set_shader_parameter("cliff_b", Vector4(cliff_m[4] / ref_s, cliff_m[5] / ref_s, cliff_m[6] / ref_s, cliff_m[7] / ref_s))
			else:
				sm.set_shader_parameter("cliff_a", Vector4(2.0, 2.0, 2.0, 2.0))
				sm.set_shader_parameter("cliff_b", Vector4(2.0, 2.0, 2.0, 2.0))

	func _wiped_nearby() -> bool:
		if not is_inside_tree():
			return false
		var reach := maxf(scale.x, scale.z) + 0.14
		for h in get_tree().get_nodes_in_group(WIPERS):
			if h is Cloth and (h as Cloth).rag and (h as Cloth).loose:
				if (h as Cloth).where().distance_to(global_position) < reach:
					return true
			elif h is Carried and (h as Carried).where().distance_to(global_position) < reach + 0.16:
				return true
		return false


# High-resolution cellular spreading water sheet across a floor slab (1 single unshaded PlaneMesh draw
# call per wet floor, zero alpha-blending overdraw, >= 72 Hz Quest 3 budget):
# - Water spreads step-by-step across 7.5 cm cells around solid obstacles (car tires, walls, cabinets),
#   merges streams organically, advects liquid & mud colour (mixing brown car-wash dirt into clean blue
#   rinse water), douses floor-level flames, and flows down the floor grade into any `Water.DRAINS` grate.
class WaterSheet extends Puddle:
	const GRID_N := 160
	const CELL_M := 0.075
	const SPAN_M := float(GRID_N) * CELL_M   # 12.0 m x 12.0 m domain
	const CELL_FULL_L := 0.022               # litres represented by depth = 1.0 in one 7.5 cm cell
	const STEP_INTERVAL := 0.05              # 20 Hz cellular step (amortized < 0.06 ms/frame on Quest 3)
	const MIN_SPREAD := 0.052                # finite surface-tension spread threshold (Minecraft-style reach!)

	var sheet_y := 0.0
	var origin_xz := Vector2.ZERO

	var _depth := PackedFloat32Array()
	var _next_depth := PackedFloat32Array()
	var _col_r := PackedFloat32Array()
	var _col_g := PackedFloat32Array()
	var _col_b := PackedFloat32Array()
	var _next_r := PackedFloat32Array()
	var _next_g := PackedFloat32Array()
	var _next_b := PackedFloat32Array()
	var _state := PackedByteArray()          # 0 = unprobed, 1 = open floor, 2 = solid obstacle, 3 = cliff edge
	var _image: Image
	var _texture: ImageTexture
	var _mat: ShaderMaterial
	var _step_accum := 0.0
	var _dirty_tex := false
	var _min_cx := GRID_N
	var _max_cx := -1
	var _min_cz := GRID_N
	var _max_cz := -1

	func set_colour(c: Color) -> void:
		colour = c

	func setup_sheet(center_world: Vector3, initial_colour: Color, tree: SceneTree = null) -> void:
		colour = initial_colour
		sheet_y = center_world.y
		var anchor := Vector2(center_world.x, center_world.z)
		if tree != null:
			for d in tree.get_nodes_in_group(Water.DRAINS):
				if is_instance_valid(d) and d.has_method("drain_world"):
					var dp: Vector3 = d.drain_world()
					if absf(dp.y - sheet_y) < 0.055 and Vector2(dp.x - anchor.x, dp.z - anchor.y).length() < 6.0:
						anchor = (anchor + Vector2(dp.x, dp.z)) * 0.5
						break
		origin_xz = Vector2(roundf(anchor.x / CELL_M) * CELL_M, roundf(anchor.y / CELL_M) * CELL_M)
		var total := GRID_N * GRID_N
		_depth.resize(total)
		_depth.fill(0.0)
		_next_depth.resize(total)
		_col_r.resize(total)
		_col_r.fill(initial_colour.r)
		_col_g.resize(total)
		_col_g.fill(initial_colour.g)
		_col_b.resize(total)
		_col_b.fill(initial_colour.b)
		_next_r.resize(total)
		_next_g.resize(total)
		_next_b.resize(total)
		_state.resize(total)
		_state.fill(0)

		_image = Image.create_empty(GRID_N, GRID_N, false, Image.FORMAT_RGBA8)
		_image.fill(Color(initial_colour.r, initial_colour.g, initial_colour.b, 0.0))
		_texture = ImageTexture.create_from_image(_image)

		var plane := PlaneMesh.new()
		plane.size = Vector2(SPAN_M, SPAN_M)
		mesh = plane
		if Water._sheet_shader == null:
			Water._sheet_shader = Shader.new()
			Water._sheet_shader.code = Water.SHEET_SHADER
		_mat = ShaderMaterial.new()
		_mat.shader = Water._sheet_shader
		_mat.set_shader_parameter("grid_tex", _texture)
		_mat.set_shader_parameter("sheet_span", SPAN_M)
		_mat.set_shader_parameter("drain_uv", Vector2(-10.0, -10.0))
		material_override = _mat
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		set_meta("no_ink", true)
		top_level = true
		global_position = Vector3(origin_xz.x, sheet_y + 0.003, origin_xz.y)

	func accepts_point(at: Vector3) -> bool:
		if absf(at.y - sheet_y) > 0.045:
			return false
		return absf(at.x - origin_xz.x) < SPAN_M * 0.45 and absf(at.z - origin_xz.y) < SPAN_M * 0.45

	func _world_to_cell(at: Vector3) -> Vector2i:
		var u := (at.x - origin_xz.x) / SPAN_M + 0.5
		var v := (at.z - origin_xz.y) / SPAN_M + 0.5
		return Vector2i(clampi(int(floor(u * float(GRID_N))), 0, GRID_N - 1), clampi(int(floor(v * float(GRID_N))), 0, GRID_N - 1))

	func _cell_to_world(cx: int, cz: int) -> Vector3:
		var wx := origin_xz.x + ((float(cx) + 0.5) / float(GRID_N) - 0.5) * SPAN_M
		var wz := origin_xz.y + ((float(cz) + 0.5) / float(GRID_N) - 0.5) * SPAN_M
		return Vector3(wx, sheet_y, wz)

	func wet_at(at: Vector3) -> bool:
		if absf(at.y - sheet_y) > 0.04:
			return false
		return depth_at(at) >= 0.036

	func depth_at(at: Vector3) -> float:
		if absf(at.x - origin_xz.x) >= SPAN_M * 0.5 or absf(at.z - origin_xz.y) >= SPAN_M * 0.5:
			return 0.0
		var c := _world_to_cell(at)
		return _depth[c.y * GRID_N + c.x]

	func colour_at(at: Vector3) -> Color:
		var c := _world_to_cell(at)
		var idx := c.y * GRID_N + c.x
		return Color(_col_r[idx], _col_g[idx], _col_b[idx], 1.0)

	func add_water(at: Vector3, litres: float, add_colour: Color) -> void:
		if litres <= 0.0:
			return
		colour = colour.lerp(add_colour, clampf(litres / maxf(water + litres, 0.0001), 0.0, 1.0))
		var c := _world_to_cell(at)
		var added_units := litres / CELL_FULL_L
		# Distribute across a tight 3x3 splash kernel so high-pressure jets immediately seed crisp neighbor flow:
		const KERNEL := [
			[0, 0, 0.52], [1, 0, 0.12], [-1, 0, 0.12], [0, 1, 0.12], [0, -1, 0.12]
		]
		var space := get_world_3d().direct_space_state if is_inside_tree() and get_world_3d() != null else null
		for k in KERNEL:
			var nx: int = clampi(c.x + int(k[0]), 0, GRID_N - 1)
			var nz: int = clampi(c.y + int(k[1]), 0, GRID_N - 1)
			if space != null and (int(k[0]) != 0 or int(k[1]) != 0):
				if _cell_state(space, nx, nz) == 2:
					nx = c.x
					nz = c.y
			var share := added_units * float(k[2])
			var idx := nz * GRID_N + nx
			var prev := _depth[idx]
			var after := minf(prev + share, 30.0)
			if after > 0.0001:
				var mix_t := clampf(share / (prev + share), 0.0, 1.0)
				_col_r[idx] = lerpf(_col_r[idx], add_colour.r, mix_t)
				_col_g[idx] = lerpf(_col_g[idx], add_colour.g, mix_t)
				_col_b[idx] = lerpf(_col_b[idx], add_colour.b, mix_t)
			_depth[idx] = after
			_image.set_pixel(nx, nz, Color(_col_r[idx], _col_g[idx], _col_b[idx], clampf(after, 0.0, 1.0)))
			_min_cx = mini(_min_cx, nx)
			_max_cx = maxi(_max_cx, nx)
			_min_cz = mini(_min_cz, nz)
			_max_cz = maxi(_max_cz, nz)
		water += litres
		_dirty_tex = true

	func _cell_state(space: PhysicsDirectSpaceState3D, cx: int, cz: int) -> int:
		var idx := cz * GRID_N + cx
		var st := _state[idx]
		if st != 0:
			return st
		var wp := _cell_to_world(cx, cz)
		# Use WORLD | HAND_WORLD (exact mesh colliders, NOT coarse FURNITURE AABB boxes) so water flows
		# freely underneath Marge's station wagon chassis around its four rubber tires toward the drain!
		var ray := PhysicsRayQueryParameters3D.create(
			Vector3(wp.x, sheet_y + 0.09, wp.z),
			Vector3(wp.x, sheet_y - 0.04, wp.z),
			Layers.WORLD | Layers.HAND_WORLD
		)
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			st = 3   # drop-off cliff edge (e.g. step or driveway lip)
		elif hit.position.y > sheet_y + 0.032 or hit.normal.y < 0.72:
			st = 2   # solid wall, tire, workbench leg, or cabinet base
		else:
			st = 1   # open flat floor
		_state[idx] = st
		return st

	func _find_slab_drain() -> Node:
		if not is_inside_tree():
			return null
		var best: Node = null
		var best_d := INF
		for d in get_tree().get_nodes_in_group(Water.DRAINS):
			if not is_instance_valid(d) or not d.has_method("drain_world"):
				continue
			var dp: Vector3 = d.drain_world()
			if absf(dp.y - sheet_y) < 0.055:
				var dist := Vector2(dp.x - origin_xz.x, dp.z - origin_xz.y).length()
				if dist < SPAN_M * 0.6 and dist < best_d:
					best_d = dist
					best = d
		return best

	func _step_puddle(dt: float) -> void:
		_step_accum += dt
		if _step_accum < STEP_INTERVAL:
			if _dirty_tex:
				_texture.update(_image)
				_dirty_tex = false
			return
		var step_dt := minf(_step_accum, 0.12)
		_step_accum = 0.0
		_simulate_step(step_dt)

	func _simulate_step(step_dt: float) -> void:
		if _max_cx < _min_cx or _max_cz < _min_cz:
			queue_free()
			return
		var tree := get_tree()
		var space := get_world_3d().direct_space_state if get_world_3d() != null else null
		var drain := _find_slab_drain()
		var has_drain := drain != null
		var drain_pos := Vector3.ZERO
		var drain_cap := 0.19
		var drain_slope_r := 5.2
		if has_drain:
			drain_pos = drain.drain_world()
			if "capture_radius" in drain:
				drain_cap = float(drain.capture_radius)
			if "slope_radius" in drain:
				drain_slope_r = float(drain.slope_radius)
			var du := (drain_pos.x - origin_xz.x) / SPAN_M + 0.5
			var dv := (drain_pos.z - origin_xz.y) / SPAN_M + 0.5
			_mat.set_shader_parameter("drain_uv", Vector2(du, dv))
		else:
			_mat.set_shader_parameter("drain_uv", Vector2(-10.0, -10.0))

		# Collect active wipers near this floor:
		var wipers: Array[Vector3] = []
		if tree != null:
			for h in tree.get_nodes_in_group(Water.WIPERS):
				var wp := Vector3.INF
				if h is Cloth and (h as Cloth).rag and (h as Cloth).loose:
					wp = (h as Cloth).where()
				elif h is Carried:
					wp = (h as Carried).where()
				if wp.is_finite() and absf(wp.y - sheet_y) < 0.22:
					wipers.append(wp)

		# Check if any active fire source sits near this floor slab:
		var check_fire := false
		if tree != null:
			for src in tree.get_nodes_in_group(Fire.GROUP):
				if is_instance_valid(src) and src.has_method("flame_points") and not src.flame_points().is_empty():
					for fp: Vector3 in src.flame_points():
						if absf(fp.y - sheet_y) < 0.35:
							check_fire = true
							break
				if check_fire:
					break

		var x0 := maxi(_min_cx - 1, 0)
		var x1 := mini(_max_cx + 1, GRID_N - 1)
		var z0 := maxi(_min_cz - 1, 0)
		var z1 := mini(_max_cz + 1, GRID_N - 1)

		for cz in range(z0, z1 + 1):
			var row := cz * GRID_N
			for cx in range(x0, x1 + 1):
				var idx := row + cx
				_next_depth[idx] = _depth[idx]
				_next_r[idx] = _col_r[idx]
				_next_g[idx] = _col_g[idx]
				_next_b[idx] = _col_b[idx]

		var drained_step_l := 0.0
		var drained_col := Color.BLACK
		var drained_w := 0.0
		var cliff_spill_l := 0.0
		var cliff_spill_pos := Vector3.ZERO
		var cliff_spill_col := Water.COLOUR

		const DIRS := [
			[1, 0, 1.0, 1.0], [-1, 0, 1.0, 1.0], [0, 1, 1.0, 1.0], [0, -1, 1.0, 1.0],
			[1, 1, 0.58, 1.4142], [-1, 1, 0.58, 1.4142], [1, -1, 0.58, 1.4142], [-1, -1, 0.58, 1.4142]
		]

		for cz in range(maxi(_min_cz, 0), mini(_max_cz, GRID_N - 1) + 1):
			var row := cz * GRID_N
			for cx in range(maxi(_min_cx, 0), mini(_max_cx, GRID_N - 1) + 1):
				var idx := row + cx
				var d := _depth[idx]
				if d <= 0.0015:
					continue
				var wp := _cell_to_world(cx, cz)
				var dist_here := Vector2(wp.x - drain_pos.x, wp.z - drain_pos.z).length() if has_drain else INF
				var in_drain_basin := has_drain and dist_here < drain_slope_r and dist_here > CELL_M * 0.45

				# 1. Active downhill gravity advection toward the floor drain across the sloped slab
				#    (operates even on thin films so water and mud visibly stream into the drain instead of sitting!):
				var advected := 0.0
				if in_drain_basin:
					var down_nbs: Array = []
					var w_sum := 0.0
					for nb in DIRS:
						var nx_d: int = cx + int(nb[0])
						var nz_d: int = cz + int(nb[1])
						if nx_d < 0 or nx_d >= GRID_N or nz_d < 0 or nz_d >= GRID_N:
							continue
						var nwp_d := _cell_to_world(nx_d, nz_d)
						var dist_nb := Vector2(nwp_d.x - drain_pos.x, nwp_d.z - drain_pos.z).length()
						var st_d := 1 if dist_nb <= drain_cap + 0.06 else (_cell_state(space, nx_d, nz_d) if space != null else 1)
						if st_d != 1:
							continue
						var advance := (dist_here - dist_nb) / (CELL_M * float(nb[3]))
						if advance > 0.12:
							var w := pow(advance, 2.2)
							down_nbs.append([nz_d * GRID_N + nx_d, w])
							w_sum += w
					if w_sum > 0.0001:
						var move_frac := clampf((0.30 + 0.22 * minf(d, 1.6)) * (step_dt / 0.05), 0.10, 0.62)
						advected = d * move_frac
						_next_depth[idx] -= advected
						for item in down_nbs:
							var n_idx_d: int = item[0]
							var flux_d: float = advected * (float(item[1]) / w_sum)
							var after_d := _next_depth[n_idx_d] + flux_d
							_next_depth[n_idx_d] = after_d
							if after_d > 0.0001:
								var adv_c := clampf(flux_d / after_d, 0.0, 1.0)
								_next_r[n_idx_d] = lerpf(_next_r[n_idx_d], _col_r[idx], adv_c)
								_next_g[n_idx_d] = lerpf(_next_g[n_idx_d], _col_g[idx], adv_c)
								_next_b[n_idx_d] = lerpf(_next_b[n_idx_d], _col_b[idx], adv_c)

				# 2. Isotropic pressure/surface-tension spreading around obstacles:
				var rem_d := d - advected
				var spread_floor := 0.030 if in_drain_basin else MIN_SPREAD
				if rem_d <= spread_floor:
					continue
				var grade_here := (1.35 * clampf(dist_here / drain_slope_r, 0.0, 1.0)) if has_drain else 0.0
				var h_here := rem_d + grade_here
				var budget := (rem_d - spread_floor * 0.55) * 0.72
				var out_total := 0.0
				for nb in DIRS:
					var nx: int = cx + int(nb[0])
					var nz: int = cz + int(nb[1])
					if nx < 0 or nx >= GRID_N or nz < 0 or nz >= GRID_N:
						continue
					var nwp := _cell_to_world(nx, nz)
					var st := 1 if (has_drain and Vector2(nwp.x - drain_pos.x, nwp.z - drain_pos.z).length() <= drain_cap + 0.06) else (_cell_state(space, nx, nz) if space != null else 1)
					if st == 2:
						continue
					if st == 3:
						# Cliff edge: cascade excess water over the drop-off!
						var spill := minf((rem_d - spread_floor) * 0.22, budget - out_total)
						if spill > 0.002:
							_next_depth[idx] -= spill
							out_total += spill
							cliff_spill_l += spill * CELL_FULL_L
							cliff_spill_pos = nwp - Vector3(0.0, 0.02, 0.0)
							cliff_spill_col = Color(_col_r[idx], _col_g[idx], _col_b[idx], 1.0)
						continue
					var n_idx := nz * GRID_N + nx
					var nd := _depth[n_idx]
					var grade_nb := (1.35 * clampf(Vector2(nwp.x - drain_pos.x, nwp.z - drain_pos.z).length() / drain_slope_r, 0.0, 1.0)) if has_drain else 0.0
					var diff := h_here - (nd + grade_nb)
					if diff <= 0.004:
						continue
					var flux := minf(diff * 0.20 * float(nb[2]), (budget - out_total) * 0.34)
					if flux <= 0.0004:
						continue
					out_total += flux
					_next_depth[idx] -= flux
					var before_nb := _next_depth[n_idx]
					var after_nb := before_nb + flux
					_next_depth[n_idx] = after_nb
					if after_nb > 0.0001:
						var adv := clampf(flux / after_nb, 0.0, 1.0)
						_next_r[n_idx] = lerpf(_next_r[n_idx], _col_r[idx], adv)
						_next_g[n_idx] = lerpf(_next_g[n_idx], _col_g[idx], adv)
						_next_b[n_idx] = lerpf(_next_b[n_idx], _col_b[idx], adv)
					if out_total >= budget * 0.98:
						break

		# Commit next depths/colours, apply drying, wiping, flame dousing, and floor-drain swallowing:
		var new_min_x := GRID_N
		var new_max_x := -1
		var new_min_z := GRID_N
		var new_max_z := -1
		var total_units := 0.0

		for cz in range(z0, z1 + 1):
			var row := cz * GRID_N
			for cx in range(x0, x1 + 1):
				var idx := row + cx
				var nd := _next_depth[idx]
				if nd <= 0.0005:
					if _depth[idx] > 0.0:
						_depth[idx] = 0.0
						_image.set_pixel(cx, cz, Color(_next_r[idx], _next_g[idx], _next_b[idx], 0.0))
					continue
				var wp := _cell_to_world(cx, cz)

				# Floor drain sink at the grate mouth:
				if has_drain:
					var d_drain := Vector2(wp.x - drain_pos.x, wp.z - drain_pos.z).length()
					if d_drain <= drain_cap:
						var swallow := minf(nd, (1.25 + nd * 6.8) * step_dt * (1.25 - 0.45 * (d_drain / maxf(drain_cap, 0.01))))
						nd -= swallow
						var l_swallowed := swallow * CELL_FULL_L
						drained_step_l += l_swallowed
						drained_col += Color(_next_r[idx], _next_g[idx], _next_b[idx], 1.0) * l_swallowed
						drained_w += l_swallowed

				# Keep evaporation slow on drained slabs so runoff travels visibly into the drain rather than drying in place:
				var dry := ((0.008 + nd * 0.025) if has_drain else (0.052 + nd * 0.22)) * step_dt
				for w_pt in wipers:
					if Vector2(wp.x - w_pt.x, wp.z - w_pt.z).length() < 0.24:
						dry = (1.4 + nd * 4.5) * step_dt
						break
				nd = maxf(0.0, nd - dry)

				_depth[idx] = nd
				_col_r[idx] = _next_r[idx]
				_col_g[idx] = _next_g[idx]
				_col_b[idx] = _next_b[idx]
				_image.set_pixel(cx, cz, Color(_col_r[idx], _col_g[idx], _col_b[idx], clampf(nd, 0.0, 1.0)))

				if nd > 0.002:
					total_units += nd
					new_min_x = mini(new_min_x, cx)
					new_max_x = maxi(new_max_x, cx)
					new_min_z = mini(new_min_z, cz)
					new_max_z = maxi(new_max_z, cz)
					if check_fire and nd > 0.05:
						Fire.douse(tree, wp + Vector3(0.0, 0.02, 0.0), CELL_M * 1.25, nd * CELL_FULL_L)
				else:
					_depth[idx] = 0.0

		_min_cx = new_min_x
		_max_cx = new_max_x
		_min_cz = new_min_z
		_max_cz = new_max_z
		water = total_units * CELL_FULL_L

		if has_drain and drained_step_l > 0.00001 and drain.has_method("accept_runoff"):
			var avg_col := (drained_col / drained_w) if drained_w > 0.0 else Water.COLOUR
			avg_col.a = 1.0
			drain.accept_runoff(drained_step_l, avg_col, step_dt)

		if cliff_spill_l > 0.0002 and is_inside_tree():
			if _waterfall == null:
				_waterfall = Water.new()
				_waterfall.name = "sheet edge waterfall"
				_waterfall.top_level = true
				add_child(_waterfall)
			_waterfall.set_liquid(cliff_spill_col)
			_waterfall.global_position = cliff_spill_pos
			_waterfall.flow = clampf(cliff_spill_l / maxf(Water.FULL * step_dt, 0.001), 0.12, 0.95)
		elif _waterfall != null and _waterfall.flow > 0.0:
			_waterfall.flow = 0.0

		_texture.update(_image)
		_dirty_tex = false

		if water <= 0.0005 or _max_cx < _min_cx:
			if _waterfall != null:
				_waterfall.flow = 0.0
			queue_free()
