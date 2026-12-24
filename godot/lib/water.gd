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

const Impact := preload("res://lib/water_impact.gd")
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
const DAMP_MS := 3500   # a hand or the rinsed end of a prop stays damp after leaving the stream
const HOT_TAP := 0.22   # tap warmth on Vessel's scale, below the first simmer
const WIPERS := &"water_wipers"
const DRAINS := &"water_drains"

static var auto_dry := false
static var vessels: Array[Vessel] = []
static var _puddles: Array[Puddle] = []
static var _wipers: Array[Holdable] = []
static var held_towels: Array[Node] = []
static var _pool: RunoffPool


static func stream_radius(rate: float) -> float:
	# Once a stream is thicker than a tap, its area grows with its flow.
	return lerpf(THIN, THICK, rate) if rate <= 1.0 else THICK * sqrt(minf(rate, 64.0))


static func set_auto_dry(enabled: bool) -> void:
	if enabled == auto_dry:
		return
	auto_dry = enabled
	for puddle in _puddles:
		puddle.wake_spill()


# Asked once per audible hit. Settled water still counts, including small pools on tables.
static func spilled_at(at: Vector3) -> bool:
	return spill_mm_at(at) > 0.0


# Litres per square metre are millimetres of water. Use the local cell on
# the floor, where a flood and a drying fringe can share the same sheet.
static func spill_mm_at(at: Vector3, impulse := 0.0, cup: Vessel = null) -> float:
	for puddle in _puddles:
		if puddle.water > 0.0 and not puddle.is_queued_for_deletion() and puddle.wet_at(at):
			var depth := puddle.millimetres(at)
			if impulse > 0.0 and Settings.pc_detail:
				puddle.disturb(at, impulse * clampf(0.55 + depth * 0.15, 0.6, 1.0), cup)
			return depth
	return 0.0


static func register_wiper(item: Holdable) -> void:
	if not item.is_in_group(WIPERS):
		item.add_to_group(WIPERS)
	_wipers.append(item)
	item.tree_exiting.connect(func(): _wipers.erase(item), CONNECT_ONE_SHOT)


# The bottom of a tilted towel can touch the counter long before its middle.
static func wipe_point(item: Holdable) -> Vector3:
	if item is Carried:
		var carried := item as Carried
		var bounds := carried.body.global_transform * carried.box
		var point := bounds.get_center()
		point.y = bounds.position.y
		return point
	if item is Cloth and item.loose:
		if item.linen:
			return item.linen.low_point() if item.dampness() < 1.0 else Vector3.INF
		return item.where()
	return Vector3.INF


# Reuse the ordinary stream solver for runoff, including hands, cups and drains.
# A spill advances its own streams in measured batches. They have no separate tick.
static func prepare_runoff(root: Node) -> void:
	if not is_instance_valid(_pool):
		_pool = RunoffPool.new()
		root.add_child(_pool)


class RunoffPool extends Timer:
	var available: Array[Water] = []
	var sleeping: Array[Puddle] = []
	var rippling: Array[Puddle] = []
	var wakes: MultiMeshInstance3D
	var burst := Impact.new()
	# Keep a blank floor grid ready. Allocating the full grid while four
	# streams first hit the floor can cost most of a Quest physics tick.
	var blank: WaterSheet
	var _preparing := 0

	func take_sheet() -> WaterSheet:
		var sheet := blank
		if not sheet:
			sheet = WaterSheet.new()
		while _preparing < 3:
			sheet.prepare_grid(_preparing)
			_preparing += 1
		blank = null
		_preparing = 0
		set_process(true)
		return sheet

	func _exit_tree() -> void:
		if blank:
			blank.free()

	func _process(dt: float) -> void:
		if _preparing < 3:
			if not blank:
				blank = WaterSheet.new()
			blank.prepare_grid(_preparing)
			_preparing += 1
		for i in range(rippling.size() - 1, -1, -1):
			if not rippling[i].advance_wave(dt):
				rippling.remove_at(i)
		if _preparing == 3 and rippling.is_empty():
			set_process(false)

	func _ready() -> void:
		for i in 3:
			_process(0.0)
		wait_time = 0.1
		process_callback = Timer.TIMER_PROCESS_PHYSICS
		timeout.connect(_check_contacts)
		for i in 8:
			var stream := Water.new()
			stream.runoff = true
			stream.top_level = true
			add_child(stream)
			available.append(stream)
		if Settings.pc_detail:
			wakes = preload("res://lib/puddle_wakes.gd").new()
			add_child(wakes)

	func rest(puddle: Puddle) -> void:
		puddle.set_physics_process(false)
		if not sleeping.has(puddle):
			sleeping.append(puddle)
		if is_stopped():
			start()

	func remove(puddle: Puddle) -> void:
		sleeping.erase(puddle)
		if sleeping.is_empty() and (not wakes or Water._puddles.is_empty()):
			stop()

	func _check_contacts() -> void:
		# A moving hand or wheel only disturbs the surface. Use this same
		# ten-Hz check to catch the first stroke over a settled spill.
		if wakes and not wakes.is_physics_processing():
			wakes.sample()
		# Only drying, wiping and drainage need the flow solver again.
		for i in range(sleeping.size() - 1, -1, -1):
			var puddle := sleeping[i]
			if puddle.needs_wake():
				puddle.wake_spill()


# Compile the extra highlights only for the PC. The ordinary puddle and
# floor programs are still warmed along with the other house materials.
static func spill_shader(code: String) -> Shader:
	var shader := Shader.new()
	shader.code = "#define CONTACT_RIPPLES\n" + code if Settings.pc_detail else code
	return shader


const SHEET_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D grid_tex : filter_linear, repeat_disable;
uniform float sheet_span = 9.6;
uniform vec4 quad_uv_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 drain_uv = vec2(-10.0, -10.0);
varying vec2 sheet_uv;
varying vec2 world_xz;
#ifdef CONTACT_RIPPLES
#include "res://shaders/contact_ripple.gdshaderinc"
#endif

float sheet_caustics(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	vec2 base_g = step(vec2(0.5), f) - vec2(1.0);
	float d = 1.5;
	for (int y = 0; y <= 1; y++) {
		for (int x = 0; x <= 1; x++) {
			vec2 g = base_g + vec2(float(x), float(y));
			vec2 h = fract(sin(vec2(dot(i + g, vec2(127.1, 311.7)), dot(i + g, vec2(269.5, 183.3)))) * 43758.5453);
			vec2 o = 0.5 + 0.34 * sin(TIME * 2.0 + 6.2831 * h);
			d = min(d, length(g + o - f));
		}
	}
	return d;
}

void vertex() {
	vec2 local_uv = VERTEX.xz + vec2(0.5);
	sheet_uv = quad_uv_rect.xy + local_uv * quad_uv_rect.zw;
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 px = 1.0 / vec2(textureSize(grid_tex, 0));
	vec4 c0 = texture(grid_tex, sheet_uv);
	vec4 cx1 = texture(grid_tex, sheet_uv + vec2(px.x, 0.0));
	vec4 cx0 = texture(grid_tex, sheet_uv - vec2(px.x, 0.0));
	vec4 cz1 = texture(grid_tex, sheet_uv + vec2(0.0, px.y));
	vec4 cz0 = texture(grid_tex, sheet_uv - vec2(0.0, px.y));
	vec4 cell = c0 * 0.44 + (cx1 + cx0 + cz1 + cz0) * 0.14;
	float wobble = (0.011 * sin(world_xz.x * 26.0 + TIME * 1.4) * cos(world_xz.y * 26.0 - TIME * 1.1)
		+ 0.006 * sin((world_xz.x + world_xz.y) * 42.0 - TIME * 1.9)) * smoothstep(0.014, 0.09, cell.a);
	float depth = cell.a + wobble;
	if (depth < 0.022) {
		discard;
	}
	float fw = max(fwidth(depth), 0.006);
	float edge_fade = smoothstep(0.022, 0.022 + fw * 1.6, depth);

	// Reconstruct colour from premultiplied RGBA8 (zero white bleed from dry texels):
	vec3 raw_liq = clamp(cell.rgb / max(cell.a, 0.004), vec3(0.0), vec3(1.0));
	float turbidity = smoothstep(0.18, 0.55, max(raw_liq.r - raw_liq.b * 0.65, 1.0 - max(raw_liq.g, raw_liq.b) * 1.35));

	float dx = cx1.a - cx0.a;
	float dz = cz1.a - cz0.a;
	vec2 flow_dir = vec2(-dx, -dz);
	if (drain_uv.x > -1.0) {
		vec2 to_drain = drain_uv - sheet_uv;
		float d_len = length(to_drain);
		if (d_len > 0.001 && d_len < 0.95) {
			flow_dir += (to_drain / d_len) * 0.65;
		}
	}
	float flow_mag = length(flow_dir);
	vec2 drift = (flow_mag > 0.001 ? normalize(flow_dir) : vec2(0.7, 0.7)) * TIME * (0.42 + min(flow_mag * 3.4, 1.5));
	float caust = sheet_caustics(world_xz * 3.8 - drift * 0.45);

	float swirl = 0.0;
	if (drain_uv.x > -1.0) {
		vec2 rel = (sheet_uv - drain_uv) * sheet_span;
		float dr = length(rel);
		if (dr < 0.42) {
			float ang = atan(rel.y, rel.x);
			swirl = (1.0 - dr / 0.42) * step(0.42, sin(ang * 4.0 + dr * 28.0 - TIME * 10.5));
		}
	}

	vec3 body_col = mix(raw_liq * vec3(0.50, 0.80, 0.96), raw_liq, turbidity);
	vec3 rim_col = body_col * 0.58;
	float meniscus_dark = (1.0 - smoothstep(0.022, 0.072, depth)) * 0.52;
	float deep_mask = smoothstep(0.068, 0.165, depth);
	float glint = (smoothstep(0.62, 0.78, caust) * 0.24 * (1.0 - turbidity * 0.65) + swirl * 0.34) * deep_mask;
#ifdef CONTACT_RIPPLES
	vec2 pulse = contact_crest(world_xz);
	glint += pulse.x * 1.18;
	body_col *= 1.0 - 0.47 * pulse.y;
#endif
	vec3 glinted = mix(body_col, mix(vec3(0.95, 0.99, 1.0), raw_liq * 1.25, turbidity * 0.7), clamp(glint, 0.0, 0.65));

	ALBEDO = mix(glinted, rim_col, meniscus_dark);
	float base_alpha = mix(0.24, 0.58, clamp((depth - 0.022) / 0.42, 0.0, 1.0));
	ALPHA = clamp((base_alpha + turbidity * 0.28 + glint * 0.16) * edge_fade, 0.0, 0.88);
}
"""

const STREAKS := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 water : source_color;
uniform bool detailed = false;
uniform bool taper = false;
void vertex() {
	// Only individual pours are centred on their own tube axis.
	// Gutters and downspouts share world-space vertices in one batch.
	if (detailed && taper) {
		float fall = 1.0 - UV.y;
		float pulse = 0.032 * sin(26.0 * fall - 19.0 * TIME);
		VERTEX.xz *= 1.0 - 0.20 * fall + pulse;
	}
}
void fragment() {
	float wave = sin(UV.y * 16.0 - TIME * 18.0) * 0.09;
	float streak = step(0.66, fract(UV.x * 3.0 + wave));
	float core = smoothstep(0.45, 0.05, abs(UV.x - 0.5));
	ALBEDO = mix(water, vec3(1.0), clamp(streak * 0.55 + core * 0.18, 0.0, 0.78));
	if (detailed) {
		float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
		float glint = smoothstep(0.80, 1.0, cos(UV.x * 18.85 + wave * 4.0));
		ALBEDO = mix(water * (0.73 + 0.22 * core), vec3(1.0), 0.46 * rim + 0.38 * glint);
	}
}
"""

const DRAIN_SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) { discard; }
	vec3 ink = vec3(0.026, 0.031, 0.052);
	float reflection = smoothstep(-0.1, 0.06, p.y - p.x * 0.55);
	vec3 steel = mix(vec3(0.33, 0.43, 0.52), vec3(0.84, 0.91, 0.99), reflection);
	vec3 col = steel;
	if (r > 0.92 || (r < 0.74 && r > 0.64)) { col = ink; }
	if (r < 0.64) {
		float spoke = atan(p.y, p.x + 0.00001) * 8.0;
		float hole = length(vec2(r - 0.43, 0.095 * sin(spoke)));
		col = mix(ink, steel * 0.77, smoothstep(0.13, 0.16, hole + 0.13 * cos(spoke)));
		if (r < 0.17) { col = abs(p.x + 0.4 * p.y) < 0.04 ? ink : steel; }
	}
	ALBEDO = col;
}
"""

const SURFACE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 water : source_color = vec3(0.75, 0.91, 0.98);
uniform float ripple = 0.0;
uniform float boil = 0.0;
uniform float frozen_share = 0.0;
uniform float round_shape = 1.0;
uniform bool sink = false;
uniform vec2 bowl = vec2(1.0);
uniform vec2 outlet = vec2(0.0);
uniform float film = 1.0;
uniform vec4 drop_0 = vec4(0.0, 0.0, 99.0, 0.0);
uniform vec4 drop_1 = vec4(0.0, 0.0, 99.0, 0.0);
uniform vec4 drop_2 = vec4(0.0, 0.0, 99.0, 0.0);

float caustic_cell(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	vec2 base_g = step(vec2(0.5), f) - vec2(1.0);
	float d = 1.5;
	for (int y = 0; y <= 1; y++) {
		for (int x = 0; x <= 1; x++) {
			vec2 g = base_g + vec2(float(x), float(y));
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
	float eddy = 0.0;
	float throat = 0.0;
	if (sink) {
		// A shallow sheet draws in towards the waste, trailing a few curved fingers.
		vec2 delta = p * bowl - outlet;
		float radial = length(delta);
		float angle = atan(delta.y, delta.x + 0.00001);
		float phase = angle * 3.0 + radial * 47.0 + TIME * 5.6 + MODEL_MATRIX[3].x * 4.0;
		float bands = sin(phase);
		float curl = bands * 0.085 + sin(angle * 5.0 + radial * 52.0 + TIME * 4.0) * 0.045;
		float wide = smoothstep(0.12, 1.0, film);
		float radius = min(bowl.x, bowl.y) * sqrt(film) * 1.2;
		float ring = radial / max(0.001, radius * (1.0 + curl));
		float rounded = mix(edge, length(p), 0.17);
		edge = max(rounded / 0.985, mix(ring, rounded, wide));
		throat = 1.0 - smoothstep(0.014, 0.053, radial);
		if (radial < 0.012 * (1.0 - wide)) { discard; }
		eddy = smoothstep(0.62, 0.92, bands) * (1.0 - smoothstep(0.02, 0.135, radial));
	}
	if (edge > 1.0) {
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
	ALBEDO = mix(deep_tint * (1.0 - throat * 0.73), foam, min(1.0, bright + eddy * 0.67));
	if (frozen_share > 0.0) {
		// A jagged pale ring closes from the cold wall towards the last
		// patch of moving water. The solid underneath stays in the cup.
		float angle = atan(p.y, p.x + 0.00001);
		float rime = edge + 0.043 * sin(angle * 9.0) + 0.024 * sin(angle * 17.0);
		float line = sqrt(max(0.0, 1.0 - frozen_share));
		vec3 ice = mix(vec3(0.24, 0.53, 0.73), vec3(0.83, 0.94, 1.0), max(rim, 1.0 - smoothstep(0.015, 0.05, abs(rime - line))));
		ALBEDO = mix(ALBEDO, ice, smoothstep(line - 0.025, line + 0.025, rime));
	}
}
"""

const PUDDLE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec3 water : source_color = vec3(0.75, 0.91, 0.98);
uniform float seed = 1.0;
uniform float wet = 1.0;
uniform vec4 cliff_a = vec4(2.0, 2.0, 2.0, 2.0);
uniform vec4 cliff_b = vec4(2.0, 2.0, 2.0, 2.0);
#ifdef CONTACT_RIPPLES
#include "res://shaders/contact_ripple.gdshaderinc"
varying vec2 spill_xz;
void vertex() {
	spill_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
#endif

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
	vec2 q0 = vec2(cos(a0), sin(a0)) * (octant_val(i0) * 1.003);
	vec2 q1 = vec2(cos(a1), sin(a1)) * (octant_val(i0 + 1) * 1.003);
	vec2 n_chord = vec2(q1.y - q0.y, q0.x - q1.x);
	vec2 dir_p = (r > 0.0001) ? (p / r) : vec2(1.0, 0.0);
	float denom_c = dot(dir_p, n_chord);
	float cliff_lim = (abs(denom_c) > 0.0001) ? abs(dot(q0, n_chord) / denom_c) : min(octant_val(i0), octant_val(i0 + 1)) * 0.88;

	// Equal support distances describe a curve, rather than eight flat cuts.
	float arc = min(octant_val(i0), octant_val(i0 + 1));
	float bend = 1.0 - smoothstep(0.001, 0.04, abs(octant_val(i0) - octant_val(i0 + 1)));
	cliff_lim = mix(cliff_lim, arc, bend);
	float organic = 0.84 + 0.10 * sin(a * 3.0 + seed) + 0.06 * cos(a * 5.0 - seed * 1.7) + 0.03 * sin(a * 7.0 + seed * 2.3);
	// When water reaches a lip it wets right up to it, even at the narrow end of a lobe.
	float lobe = min(mix(1.0, organic, smoothstep(0.90, 1.15, cliff_lim)), cliff_lim);
	if (r > lobe || lobe < 0.04) {
		discard;
	}
	float norm_r = r / max(lobe, 0.001);
	float fw = max(fwidth(norm_r), 0.012);
	float edge_fade = 1.0 - smoothstep(1.0 - fw * 1.4, 1.0, norm_r);

	float turbidity = smoothstep(0.18, 0.55, max(water.r - water.b * 0.65, 1.0 - max(water.g, water.b) * 1.35));
	vec3 base_col = mix(water * vec3(0.50, 0.80, 0.96), water, turbidity);

	float inside = 1.0 - smoothstep(0.56, 0.78, norm_r);
	float caustic = step(0.64, sin(p.x * 8.5 + seed + TIME * 0.9) * cos(p.y * 8.5 - seed * 0.7 - TIME * 1.1));
	float glint = caustic * 0.22 * (1.0 - turbidity * 0.6) * inside;
#ifdef CONTACT_RIPPLES
	vec2 pulse = contact_crest(spill_xz);
	glint = min(1.0, glint + pulse.x * 1.18);
	base_col *= 1.0 - 0.47 * pulse.y;
#endif
	float meniscus = smoothstep(0.76, 0.96, norm_r) * 0.46;

	vec3 glinted = mix(base_col, mix(vec3(0.95, 0.99, 1.0), water * 1.2, turbidity * 0.7), glint);
	ALBEDO = mix(glinted, base_col * 0.56, meniscus);
	ALPHA = clamp((mix(0.26, 0.56, wet) + turbidity * 0.26 + glint * 0.16) * edge_fade, 0.0, 0.86);
}
"""

static var _stream_shader: Shader
static var _surface_shader: Shader
static var _drain_mat: ShaderMaterial
static var _spray_mat: ShaderMaterial
static var _puddle_shader: Shader
static var _sheet_shader: Shader
static var _puddle_quad: PlaneMesh
static var _spilling := 0.0   # while a pool takes its step: its `soaks`, for the pools it spills into

var from_main := ""   # the room whose tap this is, for its water meter. Empty: not from the main.
var flow := 0.0:
	set(value):
		var changed := (value > 0.0) != (flow > 0.0)
		flow = value
		if changed and is_node_ready():
			_update_running()
var liquid := COLOUR
var temperature := 0.0
var spray: Node
var past: Array[RID] = []
var from: Vessel
var runoff := false
var windblown := false  # batched window spray shares the sound of rain at the glass
var falls := FALLS      # as far down as this one looks. A fire hose has a whole house front to run down
var lands := Callable() # (hit, litres, impact) -> the spill, or null: lays its water down in place of place_puddle
var arc_points := PackedVector3Array() # optional upstream ballistic jet path (e.g. garden hose) for systemic flame dousing
var incoming_dir := Vector3.DOWN       # arrival direction of Stage 0 (Vector3.DOWN for taps/pours; jet tangent for hose)
var incoming_speed := 0.0
var _landing := Impact.new()
var _sill := Vector3.INF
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
var _sound: ImpactVoice
var _deflection_sound: ImpactVoice
var _lip_sound: AudioStreamPlayer3D
# Match the different recording levels to the running tap. Cloth takes the sting out.
const LEVELS := {"water_run": 0.0, "water_pan": -14.0, "water_glass": -12.0, "water_stone": -3.0,
	"water_wood": -4.0, "water_soil": -9.0, "water_cloth": -20.0, "pour_wide": -9.0, "pour_neck": -6.0}
static var _loops := {}
var _streaks: ShaderMaterial
var _drop_paint: StandardMaterial3D
var _patter_cds := {}                  # per-hand XRController3D instance id -> cooldown seconds for simultaneous dual-hand haptics
var _stage_past: Array[RID] = []       # what this tick's stages fall past: `past`, and the props they bounced off
var _used_hands: Array[XRController3D] = []
# A roof outlet is fed by a finite batch. Water landing in its own grate
# stays in that batch. Only the amount caught or spilled is taken from it.
var return_grate := AABB()
var poured := 0.0                      # litres it has carried since whoever feeds it last looked: a puddle, a sheet or a vessel running over


# Where fire is, looked at once a physics tick for every stream, splash and sheet. Fire.douse* goes
# through every fire source and asks each for its flames, and the house always has some lit (the
# furnace). Water that could not reach any of them does not ask: Fire.douse would have done nothing.
const FIRE_SLACK := 0.02          # metres more than Fire.douse reaches, so float rounding never misses a flame
const COAL_REACH := 0.40          # metres round coals that any douse_at reacts within (barbecue and fireplace use 0.26 to 0.34)
static var _fire_tick := -1
static var _fire_flames := PackedVector3Array()   # every lit flame point
static var _fire_coals := PackedVector3Array()    # coals: of lit fires, and of fires soaked in lighter fluid
static var _fire_soaked := false                  # a soaked fire with no coals to say where it is: always ask


static func _fire_look(tree: SceneTree) -> void:
	var tick := Engine.get_physics_frames()
	if tick == _fire_tick:
		return
	_fire_tick = tick
	_fire_flames.clear()
	_fire_coals.clear()
	_fire_soaked = false
	Fire._gather(tree)
	for i in Fire._sources.size():
		var src := Fire._sources[i]
		var pts: Array = Fire._source_points[i]
		if pts.is_empty():
			# Fire.douse hands every unlit soaked fire the water wherever it lands; it looks at its own coals.
			if src.has_method("douse_at") and "fluid_litres" in src and float(src.fluid_litres) > 0.0:
				if src.has_method("coals_world"):
					_fire_coals.append(src.coals_world())
				else:
					_fire_soaked = true
			continue
		for pt: Vector3 in pts:
			_fire_flames.append(pt)
		if src.has_method("coals_world"):
			_fire_coals.append(src.coals_world())


# Whether Fire.douse(tree, at, radius) could do anything.
static func _fire_near(tree: SceneTree, at: Vector3, radius: float) -> bool:
	_fire_look(tree)
	if _fire_soaked:
		return true
	var reach := radius + 0.08 + FIRE_SLACK
	for pt: Vector3 in _fire_flames:
		if pt.distance_to(at) <= reach:
			return true
	var coal := radius + COAL_REACH
	for c: Vector3 in _fire_coals:
		if Vector2(c.x - at.x, c.z - at.z).length() <= coal and absf(c.y - at.y) <= coal:
			return true
	return false


# Whether a lit flame is near the line from `a` to `b`, or through `points`: Fire.douse_segment and
# douse_path only act on flames within radius + 0.06 of it.
static func _fire_near_segment(tree: SceneTree, a: Vector3, b: Vector3, radius: float) -> bool:
	return _fire_in_box(tree, AABB(a, Vector3.ZERO).expand(b), radius + 0.06)


static func _fire_near_line(tree: SceneTree, points: PackedVector3Array, radius: float) -> bool:
	var box := AABB(points[0], Vector3.ZERO)
	for p: Vector3 in points:
		box = box.expand(p)
	return _fire_in_box(tree, box, radius + 0.06)


static func _fire_in_box(tree: SceneTree, box: AABB, reach: float) -> bool:
	_fire_look(tree)
	if _fire_flames.is_empty():
		return false
	box = box.grow(reach + FIRE_SLACK)
	for pt: Vector3 in _fire_flames:
		if box.has_point(pt):
			return true
	return false


static func paint(colour := COLOUR) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


# The spray is small in either eye. A dark rim and a broad glint hold
# its shape in shadow even when a drop is only a few pixels across.
static func spray_paint() -> ShaderMaterial:
	if not _spray_mat:
		_spray_mat = ShaderMaterial.new()
		_spray_mat.shader = Shader.new()
		_spray_mat.shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
void fragment() {
	float facing = max(dot(NORMAL, VIEW), 0.0);
	float highlight = dot(NORMAL, vec3(-0.40, 0.60, 0.69));
	vec3 pearl = mix(vec3(0.075, 0.46, 0.81), vec3(0.51, 0.87, 0.99), smoothstep(0.32, 0.72, facing));
	pearl = mix(pearl, vec3(1.0), smoothstep(0.73, 0.81, highlight));
	ALBEDO = mix(vec3(0.014, 0.10, 0.22), pearl, smoothstep(0.24, 0.46, facing));
}
"""
	return _spray_mat


static func stream_paint(colour := COLOUR, taper := false) -> ShaderMaterial:
	if _stream_shader == null:
		_stream_shader = Shader.new()
		_stream_shader.code = STREAKS
	var m := ShaderMaterial.new()
	m.shader = _stream_shader
	m.set_shader_parameter("detailed", Settings.pc_detail)
	m.set_shader_parameter("taper", taper)
	m.set_shader_parameter("water", colour)
	return m


static func drain_paint() -> ShaderMaterial:
	if not _drain_mat:
		_drain_mat = ShaderMaterial.new()
		_drain_mat.shader = Shader.new()
		_drain_mat.shader.code = DRAIN_SHADER
	return _drain_mat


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
		_puddle_shader = spill_shader(PUDDLE_SHADER)
	var m := ShaderMaterial.new()
	m.shader = _puddle_shader
	m.set_shader_parameter("water", colour)
	m.set_shader_parameter("seed", puddle_seed)
	m.set_shader_parameter("wet", 1.0)
	return m


static func splash(world: World3D, scene_root: Node, at: Vector3, litres: float, colour := COLOUR, ignore: Array[RID] = []) -> MeshInstance3D:
	var made := _splash_onto(world, scene_root, at, litres, colour, ignore)
	if made == null and litres > 0.0:
		WaterDrain.record_evaporation(litres)   # too little to see, or nothing under it to lie on: written down as dried
	return made


static func _splash_onto(world: World3D, scene_root: Node, at: Vector3, litres: float, colour: Color, ignore: Array[RID]) -> MeshInstance3D:
	if litres <= 0.0 or world == null or scene_root == null:
		return null
	if scene_root.is_inside_tree() and _fire_near(scene_root.get_tree(), at, 0.18):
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
				return land_spill(scene_root, drip_pt, fhit, litres, colour)
		return null
	if hit.normal.y <= 0.65:
		return null
	return land_spill(scene_root, at, hit, litres, colour)


# Finite spills have no open tap to give us a rate. Let a larger slug
# arrive over a longer interval, independent of this frame's duration.
static func land_spill(root: Node, start: Vector3, hit: Dictionary, litres: float, colour: Color, check_fire := true, audible := true) -> Puddle:
	if litres <= 0.0:
		return null
	prepare_runoff(root.get_tree().current_scene if root.get_tree().current_scene else root)
	var impact := _pool.burst
	var amount := sqrt(litres)
	impact.measure(start, hit, litres / (0.05 + 0.18 * amount / (0.36 + amount)))
	var spill := place_puddle(root, hit.position, litres, colour, hit.get("collider"), check_fire, impact)
	if _pool.wakes:
		impact.cue = impact_cue(Matter.surface(hit.collider, hit.get("shape", -1), hit.position))
		impact.present(_pool.wakes, spill, litres, 0.0, audible, 0.0)
	return spill


static func _surface_span_xz(collider: Object, at: Vector3) -> Vector2:
	if not (collider is CollisionObject3D):
		return Vector2.ZERO
	var co := collider as CollisionObject3D
	var merged := AABB()
	var any := false
	for child in co.get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			var sz: Vector3 = (child.shape as BoxShape3D).size
			var world_box: AABB = (child as CollisionShape3D).global_transform * AABB(-sz * 0.5, sz)
			if world_box.size.x > 0.01 and world_box.size.z > 0.01 and absf(world_box.end.y - at.y) < 0.09:
				merged = world_box if not any else merged.merge(world_box)
				any = true
	if any:
		return Vector2(merged.size.x, merged.size.z)
	if co.has_meta("prop") and co.get_meta("prop") is MeshInstance3D:
		var mi := co.get_meta("prop") as MeshInstance3D
		if mi.mesh != null:
			var wbox := mi.global_transform * mi.mesh.get_aabb()
			if wbox.size.x > 0.01 and wbox.size.z > 0.01:
				return Vector2(wbox.size.x, wbox.size.z)
	return Vector2.ZERO


static func _use_floor_sheet(at: Vector3, collider: Object) -> bool:
	if collider is RigidBody3D or collider is AnimatableBody3D:
		return false
	if collider != null and collider.has_meta(&"car_wash"):
		return false
	if collider == null:
		return at.y <= 0.12 or absf(at.y - 2.84) < 0.09 or absf(at.y + 2.64) < 0.12
	var span := _surface_span_xz(collider, at)
	if span != Vector2.ZERO:
		# Use a local pool on narrow tabletops, even a long dining table.
		return minf(span.x, span.y) >= 1.6 or maxf(span.x, span.y) > 2.4
	return at.y <= 0.12 or absf(at.y - 2.84) < 0.09 or absf(at.y + 2.64) < 0.12


static func floor_sheet_at(at: Vector3) -> WaterSheet:
	for node in _puddles:
		# A sheet already leaving would take the next pour with it.
		if node is WaterSheet and not node.is_queued_for_deletion() and (node as WaterSheet).accepts_point(at):
			return node as WaterSheet
	return null


static func place_puddle(scene_root: Node, at: Vector3, litres: float, colour := COLOUR, collider: Object = null, check_fire := true, impact: Impact = null) -> Puddle:
	if litres <= 0.0 or scene_root == null:
		return null
	var tree := scene_root.get_tree()
	if not is_instance_valid(_pool):
		prepare_runoff(tree.current_scene if tree.current_scene else scene_root)
	if check_fire and tree and _fire_near(tree, at, 0.16):
		Fire.douse(tree, at, 0.16, litres)
	if _use_floor_sheet(at, collider):
		var scatter := impact.scatter if impact else 0.48
		if tree:
			var existing := floor_sheet_at(at)
			if existing:
				if impact:
					impact.depth_mm = existing.millimetres(at)
				existing.add_water(at, litres, colour, scatter)
				return existing
		var sheet := _pool.take_sheet()
		sheet.add_to_group(PUDDLES)
		scene_root.add_child(sheet)
		sheet.setup_sheet(at, colour, tree)
		sheet.add_water(at, litres, colour, scatter)
		return sheet
	if tree:
		for node in _puddles:
			if not node is Puddle or node is WaterSheet or node.is_queued_for_deletion():
				continue
			var puddle := node as Puddle
			var away := puddle.global_position - at
			if absf(away.y) < 0.035 and Vector2(away.x, away.z).length() < clampf(puddle.scale.x, 0.09, 0.29):
				if impact:
					impact.depth_mm = puddle.millimetres(at)
				var total := maxf(puddle.water + litres, 0.0001)
				puddle.set_colour(puddle.colour.lerp(colour, clampf(litres / total, 0.0, 1.0)))
				puddle.water += litres
				puddle.wake_spill()
				return puddle
	var made := Puddle.new()
	if _puddle_quad == null:   # every puddle is the same square, scaled
		_puddle_quad = PlaneMesh.new()
		_puddle_quad.size = Vector2(2.0, 2.0)
	made.mesh = _puddle_quad
	var s := randf_range(0.5, 25.0)
	var p_mat := puddle_paint(colour, s)
	p_mat.render_priority = 1
	made.material_override = p_mat
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.set_meta("no_ink", true)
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
	tube.radial_segments = 24 if Settings.pc_detail else 8
	tube.rings = 14 if Settings.pc_detail else 0
	_streaks = stream_paint(liquid, true)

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
	drop.radial_segments = 12 if Settings.pc_detail else 6
	drop.rings = 6 if Settings.pc_detail else 3
	_drop_paint = paint(liquid)
	drop.material = _drop_paint

	_splash = _make_particles(drop, 12)
	_runoff_splash = _make_particles(drop, 8)
	_splashes = [_splash, _runoff_splash, _make_particles(drop, 8)]

	_sound = ImpactVoice.new()
	if _loops.is_empty():
		for key: String in LEVELS:
			_loops[key] = Sounds.looping(key)
	_sound.stream = _loops.water_run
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
	if Settings.pc_detail and not runoff:
		_deflection_sound = ImpactVoice.new()
		_deflection_sound.unit_size = _sound.unit_size
		add_child(_deflection_sound)
	if from and from.drains == 0.0:
		_lip_sound = AudioStreamPlayer3D.new()
		_lip_sound.unit_size = 0.85
		add_child(_lip_sound)
	visibility_changed.connect(_update_running)
	_update_running()


func _update_running() -> void:
	var active := flow > 0.0 and is_visible_in_tree()
	set_physics_process(active and not runoff and not return_grate.has_volume())
	if not active:
		diverted = false
		deflection_count = 0
		deflectors.clear()
		arc_points.clear()
		split_active = false
		incoming_dir = Vector3.DOWN
		incoming_speed = 0.0
		_landing.reset()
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
		if _deflection_sound:
			if _deflection_sound.playing:
				_deflection_sound.stop()
			_deflection_sound.position = Vector3.ZERO
		if _lip_sound and _lip_sound.playing:
			_lip_sound.stop()


func _make_particles(drop: SphereMesh, count: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.mesh = drop
	p.amount = count * 2 if Settings.pc_detail else count
	p.lifetime = 0.3
	p.direction = Vector3.UP
	p.spread = 65.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 0.85
	p.gravity = Vector3(0, -9.81 if Settings.pc_detail else -6.0, 0)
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
	if spray and mi == _column:
		spray.finish_at(b)
		mi.hide()
		return
	var seg := b - a
	var len_m := seg.length()
	if len_m < 0.002:
		mi.visible = false
		return
	mi.visible = true
	var dir := seg / len_m
	var basis := Basis(Quaternion(Vector3.UP, dir)).scaled_local(Vector3(radius, len_m, radius))
	var placement := Transform3D(basis, (a + b) * 0.5)
	if mi.global_transform != placement:
		mi.global_transform = placement


static func _true_palm_plane_normal(c: XRController3D, frame: Node3D) -> Vector3:
	# Compute the exact geometric normal of the flat hand triangle (Wrist -> Index knuckle x Wrist -> Ring knuckle)
	# so rolling your palm left ALWAYS deflects water left and rolling right ALWAYS deflects water right!
	var skel := Hands.skeleton(c)
	if skel != null:
		var bones := _hand_bones(skel)
		var pw := bones[0]
		var pi := bones[3]
		var pr := bones[5]
		if pw.is_finite() and pi.is_finite() and pr.is_finite():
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


# Where the hand's bones are in the world: the six of the palm (HAND_PALM_BONES), then each finger chain's
# two ends (HAND_FINGER_CHAINS), Vector3.INF for a bone the hand lacks. Worked out once a physics tick for
# each hand, and again only if it moved: every stage of every stream asks, and the hose asks for each of
# its jet points.
const HAND_PALM_BONES := ["Wrist", "Thumb_Metacarpal", "Thumb_Proximal", "Index_Proximal", "Middle_Proximal", "Ring_Proximal"]
static var _bones_tick := -1
static var _bones_of := {}   # skeleton instance id -> [its global transform, its bones]


static func _hand_bones(skel: Skeleton3D) -> PackedVector3Array:
	var tick := Engine.get_physics_frames()
	if tick != _bones_tick:
		_bones_tick = tick
		_bones_of.clear()
	var xf := skel.global_transform
	var known: Array = _bones_of.get(skel.get_instance_id(), [])
	if not known.is_empty() and known[0] == xf:
		return known[1]
	var pts := PackedVector3Array()
	for bone: String in HAND_PALM_BONES:
		pts.append(_bone_at(skel, xf, bone))
	for chain: Array in HAND_FINGER_CHAINS:
		pts.append(_bone_at(skel, xf, chain[0]))
		pts.append(_bone_at(skel, xf, chain[1]))
	_bones_of[skel.get_instance_id()] = [xf, pts]
	return pts


static func _bone_at(skel: Skeleton3D, xf: Transform3D, bone: String) -> Vector3:
	var idx := Hands.bone_index(skel, bone)
	return xf * skel.get_bone_global_pose(idx).origin if idx >= 0 else Vector3.INF


static func _or(p: Vector3, fallback: Vector3) -> Vector3:
	return p if p.is_finite() else fallback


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
	var bones := _hand_bones(skel)
	var pw := _or(bones[0], frame.to_global(Hands.PALM))
	var pt0 := _or(bones[1], pw)
	var pt1 := _or(bones[2], pt0)
	var pi := _or(bones[3], frame.to_global(Hands.KNUCKLES))
	var pm := _or(bones[4], pi)
	var pr := _or(bones[5], pm)
	var hand_n := _true_palm_plane_normal(c, frame)
	for tri: Array in [[pw, pt1, pi], [pw, pi, pm], [pw, pm, pr], [pt0, pt1, pw]]:
		var q := _closest_point_on_tri_3d(pt, tri[0], tri[1], tri[2])
		if q.distance_to(pt) <= HAND_PALM_HALF_THICK + stream_radius:
			return {"hit": true, "surface_pt": q + hand_n * HAND_PALM_HALF_THICK, "normal": hand_n}
	var cuff_end := pw + (pw - pm).normalized() * 0.018
	var qc := Geometry3D.get_closest_point_to_segment(pt, pw, cuff_end)
	if qc.distance_to(pt) <= 0.020 + stream_radius:
		return {"hit": true, "surface_pt": qc + hand_n * 0.016, "normal": hand_n}
	for k in HAND_FINGER_CHAINS.size():
		var chain: Array = HAND_FINGER_CHAINS[k]
		var a := _or(bones[6 + k * 2], pw)
		var b := _or(bones[7 + k * 2], a)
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
			var bones := _hand_bones(skel)
			var pw := _or(bones[0], frame.to_global(Hands.PALM))
			var pt0 := _or(bones[1], pw)
			var pt1 := _or(bones[2], pt0)
			var pi := _or(bones[3], frame.to_global(Hands.KNUCKLES))
			var pm := _or(bones[4], pi)
			var pr := _or(bones[5], pm)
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
			for k in HAND_FINGER_CHAINS.size():
				var chain: Array = HAND_FINGER_CHAINS[k]
				var a := _or(bones[6 + k * 2], pw)
				var b := _or(bones[7 + k * 2], a)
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
	if spray and spray.curtain:
		ray.collision_mask |= Layers.CLOTH_SOUND
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(ray)
	if spray and spray.curtain and hit.get("collider") is SoftBody3D:
		if hit.collider == spray.curtain.soft:
			hit["shower_curtain"] = true
		else:
			# Loose cloth wicks a share of the stream at its folds.
			# Keep tracing the remaining water down to the bath.
			ray.collision_mask = STREAM_MASK
			hit = space.intersect_ray(ray)
	if return_grate.has_volume() and from_pt.y >= return_grate.end.y and to_pt.y < return_grate.end.y:
		var grate := _point_at_y(from_pt, to_pt, return_grate.end.y)
		if return_grate.grow(0.0001).has_point(grate) and (hit.is_empty() or hit.position.y <= grate.y + 0.001):
			return {"position": grate, "normal": Vector3.UP, "collider": null, "grate": true}
	return hit


func _landing_hit(drop_from: Vector3) -> Dictionary:
	return _ray_hit(drop_from, drop_from + Vector3.DOWN * FALLS, past)


static func catching_vessel(seg_start: Vector3, seg_end: Vector3, hit: Dictionary, origin: Vessel = null) -> Vessel:
	var end_y: float = (hit["position"] as Vector3).y if not hit.is_empty() else seg_end.y
	var hit_col: Object = hit.get("collider") if not hit.is_empty() else null
	var into: Vessel = null
	var a2 := Vector2(seg_start.x, seg_start.z)
	var b2 := Vector2(seg_end.x, seg_end.z)
	var vertical := a2 == b2
	for vessel in vessels:
		if vessel == origin or vessel.sealed:
			continue
		# A drop falls straight down into a mouth, so a vessel whose mouth is nowhere under the stream
		# cannot catch it: skip it before the sums. Nothing of it is further from its origin than this.
		var xf := vessel.global_transform
		var o2 := Vector2(xf.origin.x, xf.origin.z)
		var scale_max := xf.basis.get_scale().abs()
		var reach := (vessel.deep + vessel.mouth.length()) * maxf(scale_max.x, maxf(scale_max.y, scale_max.z)) + 0.01
		# A straight tap projects to a single point. Only an angled spray
		# or a deflection needs the closest point along a line.
		var nearest := a2 if vertical else Geometry2D.get_closest_point_to_segment(o2, a2, b2)
		if o2.distance_squared_to(nearest) > reach * reach:
			continue
		var brim_y := (xf * Vector3(0.0, vessel.deep, 0.0)).y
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
	if is_movable and spill_from.y < hit_pt.y - 0.02:
		# A leg can meet the floor partway down the surface path. Keep
		# the next fall above that floor instead of starting underneath it.
		var foot := PhysicsRayQueryParameters3D.create(Vector3(spill_from.x, hit_pt.y, spill_from.z),
				spill_from, Layers.WORLD | Layers.HAND_WORLD, [collider.get_rid()])
		var ground := get_world_3d().direct_space_state.intersect_ray(foot)
		if not ground.is_empty() and ground.normal.y > 0.7:
			spill_from.y = ground.position.y + 0.002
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


func _land(start: Vector3, hit: Dictionary, litres: float, dt: float, direction := Vector3.DOWN, speed := 0.0) -> void:
	_landing.measure(start, hit, litres / dt, direction, speed)
	_landing.cue = _sound.impact_at(hit)
	var spill: Node3D = lands.call(hit, litres, _landing) if lands.is_valid() \
			else place_puddle(get_tree().current_scene, hit.position, litres, liquid, hit.collider, true, _landing)
	if _pool.wakes:
		var trim := (-7.0 if runoff else 0.0) - (6.0 if not deflectors.is_empty() else 0.0)
		_landing.present(_pool.wakes, spill if spill else self, litres, dt, not windblown, trim)


func _deliver_terminal(seg_start: Vector3, seg_end: Vector3, hit: Dictionary, into: Vessel, dt: float, share: float, stage_past: Array[RID], direction: Vector3, elapsed: float) -> Vector3:
	var end: Vector3 = hit["position"] if not hit.is_empty() else seg_end
	_sill = Vector3.INF
	_landing.point = Vector3.INF
	var litres := flow * FULL * share * dt
	if not held_towels.is_empty():
		var floor_y := into.surface().y if into else end.y
		for towel in held_towels:
			litres -= towel.intercept(seg_start, seg_end, floor_y, litres)
	if litres <= 0.0:
		return end
	var tree := get_tree()
	if tree and litres > 0.0 and _fire_near_segment(tree, seg_start, end, 0.12):
		Fire.douse_segment(tree, seg_start, end, 0.12, litres)
	if into != null:
		into.add(litres, liquid, temperature)
		var surf_y := into.surface().y
		var at_surf := _point_at_y(seg_start, seg_end, surf_y)
		end = Vector3(at_surf.x, surf_y, at_surf.z)
		into.stir_ripples_at(end)
	elif hit.get("shower_curtain", false):
		spray.run_down(end, litres, liquid, temperature)
	elif hit.get("grate", false):
		poured -= litres
	elif not hit.is_empty():
		var hit_col: Object = hit.get("collider")
		if hit_col != null and hit_col.has_meta(&"car_wash"):
			# Curved/sloped vehicle bodywork sheds water off the nearest rocker sill or bumper onto the floor
			# instead of trapping tabletop puddles in the sunken hood valley!
			var cw = hit_col.get_meta(&"car_wash")
			var shed := false
			if cw != null and cw.has_method("shed_point"):
				var drip_pt: Vector3 = cw.shed_point(end, hit["normal"])
				var floor_ray := PhysicsRayQueryParameters3D.create(drip_pt + Vector3(0, 0.05, 0), drip_pt + Vector3.DOWN * FALLS, Layers.WORLD | Layers.HAND_WORLD, stage_past)
				var fhit := get_world_3d().direct_space_state.intersect_ray(floor_ray)
				if not fhit.is_empty() and (fhit["normal"] as Vector3).y > 0.65:
					_sill = drip_pt
					_land(drip_pt, fhit, litres, elapsed)
					shed = true
			if not shed:
				WaterDrain.record_evaporation(litres)   # no floor under the car to shed it on: written down as dried
		elif (hit["normal"] as Vector3).y > 0.7:
			_land(seg_start, hit, litres, elapsed, direction, incoming_speed if deflectors.is_empty() else 0.0)
		else:
			if tree and litres > 0.0 and _fire_near(tree, end, 0.16):
				Fire.douse(tree, end, 0.16, litres)
			# A bevel or a wall can interrupt the last fall. Follow the wet face
			# down to its foot, even if the floor shares the same collider.
			var below := hit
			for i in 3:
				var start: Vector3 = below.position + below.normal * 0.032 + Vector3.UP * 0.004
				below = _ray_hit(start, start + Vector3.DOWN * falls, stage_past)
				if below.is_empty():
					break
				if below.normal.y > 0.7:
					_land(start, below, litres, elapsed)
					return end
			WaterDrain.record_drain(WaterDrain.storm_at(end), litres, liquid, &"storm_runoff")
	else:
		if tree and litres > 0.0 and _fire_near(tree, end, 0.16):
			Fire.douse(tree, end, 0.16, litres)
		WaterDrain.record_drain(WaterDrain.storm_at(end), litres, liquid, &"storm_runoff")   # nothing under it as far as it falls
	return end


static func impact_cue(material: String, container := false) -> String:
	match material:
		"cloth", "carpet", "paper": return "water_cloth"
		"grass", "soil", "dirt", "earth": return "water_soil"
		"metal", "sheet_metal": return "water_pan" if container else "water_run"
		"wood", "picture_frame": return "water_wood"
		"glass": return "water_glass"
		_: return "water_glass" if container else "water_stone"


# Each impact keeps its own material lookup. Sliding a prop under a fixed tap
# changes which part is wet even if the world point stays still.
class ImpactVoice extends AudioStreamPlayer3D:
	var _hit_body := 0
	var _hit_shape := -1
	var _hit_point := Vector3.INF
	var _impact := ""

	func impact_at(hit: Dictionary, deflected := false) -> String:
		var body := hit.get("collider") as CollisionObject3D
		if not body:
			return ""
		var shape := int(hit.get("shape", -1))
		var pt: Vector3 = hit.position
		var local := body.to_local(pt) if deflected else pt
		if body.get_instance_id() != _hit_body or _hit_shape != shape or _hit_point.distance_squared_to(local) > 0.0004:
			_hit_body = body.get_instance_id()
			_hit_shape = shape
			_hit_point = local
			var material := Matter.surface(body, shape, pt)
			if deflected and material in ["", "plastic", "rubber", "paper"]:
				_impact = ""   # no recording of a stream striking these
			else:
				_impact = Water.impact_cue(material, deflected and material in ["metal", "sheet_metal"])
		return _impact


func _voice(player: AudioStreamPlayer3D, cue: String, gain_db: float) -> void:
	if cue.is_empty() or not _loops[cue]:
		if player.playing:
			player.stop()
		return
	if player.stream != _loops[cue]:
		player.stream = _loops[cue]
	player.volume_db = LEVELS[cue] + gain_db
	if not player.playing:
		var walls := get_tree().get_first_node_in_group(SoundWalls.GROUP) as SoundWalls
		if walls:
			walls.place(player)
		player.play()


func _sound_at(point: Vector3, cue: String, first_point: Vector3, first_cue: String) -> void:
	# A shower samples its outlets in turn. Follow the middle jet so
	# the impact loop doesn't pan or restart at the physics tick rate.
	if spray and spray._index != 0 and _sound.playing:
		return
	var gain_db := linear_to_db(clampf(sqrt(flow), 0.09, 1.18))
	var ground := _landing.point.is_finite()
	var landing_db := (_landing.gain_db if ground else gain_db) - (7.0 if runoff else 0.0)
	_sound.pitch_scale = _landing.pitch if ground else 1.0
	if ground:
		point = _landing.point
		cue = _landing.cue
		if _pool.wakes and _landing.rate < Impact.DRIBBLE and not _landing.drip_cue().is_empty():
			cue = ""   # individual drops carry this trickle
	if _deflection_sound:
		# Keep the first surface distinct from the quieter runoff. Never double
		# the same loop at both points when the materials match.
		if first_cue == cue and not cue.is_empty():
			point = first_point
			landing_db = gain_db
			_sound.pitch_scale = 1.0
			first_cue = ""
		elif diverted:
			landing_db -= 6.0
		if not first_cue.is_empty():
			_deflection_sound.global_position = first_point
		_voice(_deflection_sound, first_cue, gain_db)
	_sound.global_position = point
	_voice(_sound, cue, landing_db)
	if _lip_sound:
		var narrow := from.neck_openness() < 0.5
		_lip_sound.pitch_scale = clampf(1.25 - from.mouth.x * 4.0, 0.8, 1.23)
		_voice(_lip_sound, "pour_neck" if narrow else "pour_wide", gain_db)


# Checks whether `hit_pos` landed on a narrow horizontal divider/saddle between two adjacent open basins
# (such as the kitchen sink's middle divider between the west and east bowls). If so, returns the two
# basins, their edge spillover points, and their proportional flow shares so water pools on the divider
# and splits into two streams filling both basins simultaneously.
func _find_divider_split(hit_pos: Vector3) -> Dictionary:
	var nearby: Array[Dictionary] = []
	for vessel in vessels:
		# The brim height first: it rules out nearly every vessel, and costs least.
		var brim_y := vessel.global_position.y + vessel.deep
		if absf(brim_y - hit_pos.y) > 0.045:
			continue
		if vessel == from or vessel.sealed or not vessel.is_visible_in_tree():
			continue
		var up_v := vessel.global_basis.y
		if up_v.y < 0.85:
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
	advance(dt)


func advance(dt: float) -> void:
	if dt <= 0.0 or flow <= 0.0 or not is_visible_in_tree():
		return
	var elapsed := dt
	if from_main and is_instance_valid(WaterDrain.municipal):
		# Meter the single feed before it splits on hands or the shower head.
		var delivered := WaterDrain.supply(flow * FULL * dt, from_main)
		if delivered <= 0.0:
			_hide_unused_pool(0,0,0)
			_landing.reset()
			if _sound.playing:
				_sound.stop()
			return
		dt = delivered / (flow * FULL)
	poured += flow * FULL * dt
	var tree := get_tree()
	if arc_points.size() >= 2 and tree and _fire_near_line(tree, arc_points, 0.14):
		Fire.douse_path(tree, arc_points, 0.14, flow * FULL * dt)
	var seg_start := global_position
	var cur_thick := stream_radius(flow)
	var cur_share := 1.0
	var slope_xz := Vector2.ZERO
	if spray:
		slope_xz = spray.next_jet()
		seg_start += spray.offset
	_stage_past.assign(past)   # kept, not copied anew each tick
	if spray and spray.backing.is_valid():
		_stage_past.append(spray.backing)
	var stage_past := _stage_past
	_used_hands.clear()
	deflectors.clear()
	split_active = false
	_divider_pool.visible = false

	var used_falls := 0
	var used_sheets := 0
	var used_splashes := 0
	var first_point := Vector3.INF
	var first_cue := ""

	for stage_idx in MAX_DEFLECTIONS + 1:
		var seg_end := seg_start + Vector3(slope_xz.x, -1.0, slope_xz.y) * falls
		var in_dir := incoming_dir if stage_idx == 0 and not spray else (seg_end - seg_start).normalized()
		var probe_hit := _ray_hit(seg_start, seg_end, stage_past)
		var raw_floor_y: float = (probe_hit["position"] as Vector3).y if not probe_hit.is_empty() else seg_end.y

		# 1. Check whether either VR hand (not already visited upstream) intercepts this falling segment:
		if stage_idx < MAX_DEFLECTIONS:
			var hand_hit := _check_hand_interception(seg_start, seg_end, raw_floor_y, cur_thick, _used_hands, in_dir)
			if not hand_hit.is_empty():
				var hand: XRController3D = hand_hit["hand"]
				var player_node: Node = hand_hit["player"]
				var hit_pt: Vector3 = hand_hit["hit_pt"]
				var spill_from: Vector3 = hand_hit["spill_from"]
				var out_dir: Vector3 = hand_hit["out_dir"]
				var throw_slope: float = float(hand_hit["throw_slope"])

				if player_node.has_method("wash_hand"):
					player_node.wash_hand(hand, dt * 2.4)
				hand.set_meta("wet_until_ms", Time.get_ticks_msec() + DAMP_MS)
				_pulse_water_patter(hand, dt, 1.0)

				if tree and _fire_near_segment(tree, seg_start, hit_pt, 0.12):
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

				_used_hands.append(hand)
				deflectors.append(hand)
				seg_start = spill_from
				slope_xz = Vector2(out_dir.x, out_dir.z) * throw_slope
				cur_thick *= 0.90
				continue

		# 2. Check whether an unblocked upright open Vessel catches this falling segment:
		var catching := catching_vessel(seg_start, seg_end, probe_hit, from)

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
				if Settings.pc_detail and hold is Carried:
					hold.mark_wet(hit_pt_o)
				if _deflection_sound and not first_point.is_finite():
					first_point = hit_pt_o
					first_cue = _deflection_sound.impact_at(probe_hit, true)

				# Subtle droplet-patter haptics felt through any hand holding the deflecting object!
				if hold != null:
					if hold.holder != null:
						_pulse_water_patter(hold.holder, dt, 0.58)
					if hold is Carried and (hold as Carried).second_holder != null:
						_pulse_water_patter((hold as Carried).second_holder, dt, 0.58)

				if tree and _fire_near_segment(tree, seg_start, hit_pt_o, 0.12):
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

				if bool(obj_hit["is_movable"]):
					stage_past.append(collider.get_rid())
				deflectors.append(collider)
				seg_start = spill_from_o
				slope_xz = Vector2(out_dir_o.x, out_dir_o.z) * throw_slope_o
				cur_thick *= 0.90
				continue

		# 4. Terminal landing: check dual-basin sink divider saddle split first, then Vessel / Puddle delivery:
		if not probe_hit.is_empty() and catching == null and (probe_hit["normal"] as Vector3).y > 0.72 and used_falls + 1 < _fall_columns.size() and used_sheets < _sheet_columns.size():
			var saddle_pt: Vector3 = probe_hit["position"]
			var saddle_col: Object = probe_hit["collider"]
			var split := {}
			if saddle_pt.y >= 0.25 and (not (saddle_col is Node) or not (saddle_col as Node).get_meta("safety_ground", false)):
				split = _find_divider_split(saddle_pt)
			if not split.is_empty():
				split_active = true
				var va: Vessel = split["a"]
				var vb: Vessel = split["b"]
				var share_a: float = float(split["share_a"])
				var share_b: float = float(split["share_b"])
				va.add(flow * FULL * cur_share * share_a * dt, liquid, temperature)
				vb.add(flow * FULL * cur_share * share_b * dt, liquid, temperature)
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
				_landing.reset()
				_sound_at(saddle_pt, va.impact, first_point, first_cue)
				return

		var land_end := _deliver_terminal(seg_start, seg_end, probe_hit, catching, dt, cur_share, stage_past, in_dir, elapsed)
		var ground := _landing.point.is_finite()
		if not ground:
			_landing.reset()
		if _sill.is_finite() and seg_start.distance_to(land_end) < 0.08:
			_fall_columns[used_falls].visible = false
		else:
			_place_segment(_fall_columns[used_falls], seg_start, land_end, cur_thick)
		used_falls += 1

		if _sill.is_finite() and used_falls < _fall_columns.size():
			_place_segment(_fall_columns[used_falls], _sill, _landing.point, cur_thick * 0.72)
			used_falls += 1
		# PC floor spray already travels in the shared ballistic bead pool.
		# Do not add a second emitter, or spray into a miss or return grate.
		var caught := catching != null or bool(probe_hit.get("shower_curtain", false))
		if caught or (ground and not _pool.wakes):
			var sp_end := _splashes[mini(used_splashes, _splashes.size() - 1)]
			sp_end.direction = Vector3.UP
			sp_end.spread = 65.0
			sp_end.global_position = _landing.point if ground else land_end
			sp_end.initial_velocity_max = _landing.lift if ground else 0.85
			sp_end.initial_velocity_min = _landing.lift * 0.55 if ground else 0.4
			sp_end.emitting = true
			used_splashes = mini(used_splashes + 1, _splashes.size())

		deflection_count = deflectors.size()
		diverted = deflection_count > 0
		diverted_to = land_end
		_hide_unused_pool(used_falls, used_sheets, used_splashes)
		if not windblown:
			var cue := catching.impact if catching else (_sound.impact_at(probe_hit) if caught else "")
			_sound_at(land_end, cue, first_point, first_cue)
		return


class Puddle extends MeshInstance3D:
	const MAX_RADIUS := 1.35
	const NO_EDGE := 2.0
	const FILM := 1.4   # litres needed for a metre of spread before the lip takes any
	const INTERVAL := 0.05
	const SIDES := 4
	var water := 0.0
	var soaks := 0.0              # the share of a sheet that runs off to the storm drain each second. None indoors
	var colour := Water.COLOUR
	var surface_bounds := Rect2()
	var cliff_m := PackedFloat32Array([2.0, 2.0, 2.0, 2.0, 2.0, 2.0, 2.0, 2.0])
	var has_cliff := false
	var nearest_cliff_idx := 0
	var nearest_cliff_m := NO_EDGE
	var _waterfall: Water
	var _falls: Array[Water] = [null, null, null, null]
	var _probed_radius := -1.0
	var _probe_origin := Vector3.INF
	var support: WeakRef
	var _support_transform := Transform3D.IDENTITY
	var _probe_steps := 0
	var _slope_xz := Vector2.ZERO
	var _sent := [1.0, Vector4(2.0, 2.0, 2.0, 2.0), Vector4(2.0, 2.0, 2.0, 2.0)]
	var _radius := 0.0
	var _wave := Vector4.ZERO
	var _echo := Vector4.ZERO
	# World-space sections of a track. Match the eight slots in contact_ripple.
	const TRAILS := 8
	const TRAIL_LIFE := 0.90
	var _paths := PackedVector4Array()
	var _motion := PackedVector4Array()
	var _writers := PackedInt64Array()
	var _clock := 0.0
	var _last_stroke := 0.0
	var _tracks := 0
	var _next_track := 0
	# Keep a brief contact that woke the puddle even if the hand has moved by the next step.
	var _towel: PaperTowel
	var _rag: Cloth
	var _elapsed := 0.0
	var _edges := PackedInt32Array([0, 0, 0, 0])
	var _weights := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])

	func _enter_tree() -> void:
		Water._puddles.append(self)
		soaks = Water._spilling       # what a pool that runs off spills over a kerb or a bench runs off as well
		if Settings.pc_detail and is_instance_valid(Water._pool):
			_paths.resize(TRAILS)
			_motion.resize(TRAILS)
			_writers.resize(TRAILS)
			if Water._pool.is_stopped():
				Water._pool.start()

	func _exit_tree() -> void:
		Water._puddles.erase(self)
		if is_instance_valid(Water._pool):
			Water._pool.rippling.erase(self)
			if is_instance_valid(Water._pool.wakes):
				Water._pool.wakes.forget(self)
			Water._pool.remove(self)
			_stop_falls(0)

	func wake_spill() -> void:
		if not is_physics_processing():
			Water._pool.remove(self)
			set_physics_process(true)

	func needs_wake() -> bool:
		return _wiped_nearby()

	func _stop_falls(first: int) -> void:
		for i in range(first, SIDES):
			var stream := _falls[i]
			if stream:
				stream.flow = 0.0
				Water._pool.available.append(stream)
				_falls[i] = null
		_waterfall = _falls[0]

	# Return exactly what landed. With all streams busy a further edge still drains
	# onto the surface below it, without creating a new chain of particle systems.
	func _drop(slot: int, at: Vector3, litres: float, tint: Color, dt: float, start := Vector3.INF) -> float:
		var stream := _falls[slot]
		if stream == null:
			if Water._pool.available.is_empty():
				var space := get_world_3d().direct_space_state
				var ray := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * Water.FALLS, Layers.WORLD | Layers.HAND_WORLD)
				var hit := space.intersect_ray(ray)
				if hit.is_empty():
					WaterDrain.record_drain(WaterDrain.storm_at(at), litres, tint, &"storm_runoff")
				else:
					Water.place_puddle(get_tree().current_scene, hit.position, litres, tint, hit.collider)
				return litres
			stream = Water._pool.available.pop_back()
			_falls[slot] = stream
		stream.global_position = at
		stream.set_liquid(tint)
		stream.poured = 0.0
		stream.flow = litres / (Water.FULL * dt)
		stream.advance(dt)
		if start.is_finite() and not stream._sheet_columns[-1].visible:
			stream._place_segment(stream._sheet_columns[-1], start, at, Water.stream_radius(stream.flow))
		return stream.poured

	func set_colour(c: Color) -> void:
		if colour == c:
			return
		colour = c
		if material_override is ShaderMaterial:
			(material_override as ShaderMaterial).set_shader_parameter("water", colour)

	func wet_at(at: Vector3) -> bool:
		var away := at - global_position
		return absf(away.y) < 0.03 and Vector2(away.x, away.z).length() < _radius

	func millimetres(_at: Vector3) -> float:
		return water / maxf(PI * _radius * _radius, 0.00001)

	# Keep the previous ring when a second hand or prop lands. Ignore
	# contact chatter at the same point while a stronger crest is forming.
	func disturb(at: Vector3, strength: float, cup: Vessel = null, with_spray := true) -> void:
		if _wave.z < 0.09 and _wave.w >= strength and Vector2(at.x - _wave.x, at.z - _wave.y).length_squared() < 0.01:
			return
		if _wave.w > 0.0:
			_echo = _wave
		_wave = Vector4(at.x, at.z, 0.0, strength)
		if with_spray:
			Water._pool.wakes.splash(self, at, strength, Vector2.ZERO, cup)
		_animate()
		advance_wave(0.0)

	# An extending stroke costs one slot. A turn leaves its old arc in
	# place. A second hand can write the same spill without joining them.
	func stroke(who: int, a: Vector3, b: Vector3, breadth: float, strength: float) -> void:
		var start := Vector2(a.x, a.z)
		var end := Vector2(b.x, b.z)
		var slot := -1
		for j in _tracks:
			var i := posmod(_next_track - 1 - j, TRAILS)
			if _writers[i] != who:
				continue
			var was := _paths[i]
			var origin := Vector2(was.x, was.y)
			var tip := Vector2(was.z, was.w)
			if _clock - _motion[i].x < 0.16 and start.distance_squared_to(tip) < 0.0004 \
					and (end - start).normalized().dot((tip - origin).normalized()) > 0.83:
				slot = i
				start = origin
			break
		var began := _clock
		if slot < 0:
			slot = _next_track
			_next_track = (_next_track + 1) % TRAILS
			if _tracks < TRAILS:
				_tracks += 1
				(material_override as ShaderMaterial).set_shader_parameter(&"wake_count", _tracks)
		else:
			began = _motion[slot].x
		_writers[slot] = who
		_paths[slot] = Vector4(start.x, start.y, end.x, end.y)
		_motion[slot] = Vector4(began, _clock, breadth, strength)
		_last_stroke = _clock
		var paint := material_override as ShaderMaterial
		paint.set_shader_parameter(&"wake_path", _paths)
		paint.set_shader_parameter(&"wake_motion", _motion)
		_animate()

	func _animate() -> void:
		if not Water._pool.rippling.has(self):
			Water._pool.rippling.append(self)
			Water._pool.set_process(true)

	func advance_wave(dt: float) -> bool:
		var paint := material_override as ShaderMaterial
		if _wave.w > 0.0:
			_wave.z += dt
			if _wave.z >= 0.54:
				_wave = Vector4.ZERO
			paint.set_shader_parameter(&"contact_wave", _wave)
		if _echo.w > 0.0:
			_echo.z += dt
			if _echo.z >= 0.54:
				_echo = Vector4.ZERO
			paint.set_shader_parameter(&"contact_echo", _echo)
		if _tracks > 0:
			_clock += dt
			if _clock - _last_stroke >= TRAIL_LIFE:
				_tracks = 0
				_next_track = 0
				_clock = 0.0
				paint.set_shader_parameter(&"wake_count", 0)
			paint.set_shader_parameter(&"wake_clock", _clock)
		return _wave.w > 0.0 or _tracks > 0

	# Batches leave the pool and arrive below in the same step.
	func falling() -> float:
		return 0.0

	# Extend the eight support checks as a puddle spreads. Recheck from the centre if
	# the puddle or its support moves. A growing puddle on a flat counter only tests each point once.
	func probe_cliffs(radius: float, reset: bool) -> void:
		var steps := clampi(ceili((radius + 0.075) / 0.035), 1, 42)
		if reset:
			_probe_steps = 0
			cliff_m.fill(NO_EDGE)
			has_cliff = false
			nearest_cliff_m = NO_EDGE
			nearest_cliff_idx = 0
			_slope_xz = Vector2.ZERO
		if steps <= _probe_steps:
			return
		var space := get_world_3d().direct_space_state
		var c := global_position
		if reset:
			var s_ray := PhysicsRayQueryParameters3D.create(
				Vector3(c.x, c.y + 0.030, c.z),
				Vector3(c.x, c.y - 0.030, c.z),
				Layers.WORLD | Layers.HAND_WORLD | Layers.DOORS | Layers.HINGED
			)
			var s_hit := space.intersect_ray(s_ray)
			if not s_hit.is_empty() and s_hit.normal.y > 0.68 and s_hit.normal.y < 0.996:
				_slope_xz = Vector2(s_hit.normal.x, s_hit.normal.z)
		for k in 8:
			if cliff_m[k] < NO_EDGE:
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
				cliff_m[k] = NO_EDGE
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
			Vector3(pt.x, surface_y - 0.025, pt.z),
			Layers.WORLD | Layers.HAND_WORLD | Layers.DOORS | Layers.HINGED
		)
		var hit := space.intersect_ray(ray)
		return not hit.is_empty() and hit.normal.y > 0.68 and absf(hit.position.y - surface_y) < 0.022

	func _physics_process(dt: float) -> void:
		Water._spilling = soaks
		_step_puddle(dt)
		Water._spilling = 0.0

	func _step_puddle(dt: float) -> void:
		_elapsed += dt
		if _elapsed < INTERVAL:
			return
		var elapsed := _elapsed
		_elapsed = 0.0
		var wiping := is_instance_valid(_towel) or _wiped_nearby()
		if wiping or Water.auto_dry:
			var rate := 0.85 + water * 3.6 if wiping else 0.018 + water * 0.06
			var lost := minf(water, rate * elapsed)
			if is_instance_valid(_towel):
				lost = water
				_towel.absorb(lost, colour)
			elif _rag:
				lost = _rag.dampen(lost)
			water -= lost
			if wiping:
				if not _rag:
					WaterDrain.record_wiped(lost)
			else:
				WaterDrain.record_evaporation(lost)
			if water <= 0.0:
				_stop_falls(0)
				queue_free()
				return
		clamp_and_update(elapsed)
		if not Water.auto_dry and not wiping and not _waterfall and _slope_xz.length_squared() <= 0.002 \
				and _radius >= minf(sqrt(water / FILM), MAX_RADIUS):
			Water._pool.rest(self)

	# Each local minimum in the eight support distances is a distinct reachable lip.
	# A trickle barely overtops one. A surge has enough head to feed several at once.
	func _overflow(dt: float) -> void:
		var count := 0
		var total := 0.0
		var reserve := maxf(0.012, FILM * nearest_cliff_m * nearest_cliff_m)
		if has_cliff and water > reserve and dt > 0.0:
			for k in 8:
				var edge := cliff_m[k]
				if edge >= _radius or edge > cliff_m[(k + 7) % 8] or edge > cliff_m[(k + 1) % 8]:
					continue
				# On a circular top equal neighbours would all win. Keep them spaced apart.
				if k % 2 and (edge == cliff_m[k - 1] or edge == cliff_m[(k + 1) % 8]):
					continue
				var direction := Vector2.from_angle(k * PI * 0.25)
				var head := _radius - edge
				var weight := head * maxf(0.1, 1.0 + 2.0 * direction.dot(_slope_xz))
				_weights[count] = weight
				_edges[count] = k
				total += weight
				count += 1
				if count == SIDES:
					break
		if count:
			var amount := minf(water - reserve, (0.055 + total * 2.9) * dt)
			for i in count:
				var k := _edges[i]
				var dir := Vector3(cos(k * PI * 0.25), 0.0, sin(k * PI * 0.25))
				var start := global_position + dir * cliff_m[k]
				var lip := start + dir * 0.042 + Vector3.DOWN * 0.006
				water -= _drop(i, lip, amount * (_weights[i] / total), colour, dt, start)
		_stop_falls(count)

	func clamp_and_update(dt: float) -> void:
		var target := minf(sqrt(maxf(water, 0.0) / FILM), MAX_RADIUS)
		# Bound the number of new support rays on the first frame of a bucket dump.
		var travel := 0.105 if dt == 0.0 else minf(0.19, dt * (2.4 + 1.8 * target))
		_radius = minf(target, _radius + travel)
		var across := _radius
		var base := support.get_ref() as Node3D if support else null
		var xf := base.global_transform if base else Transform3D.IDENTITY
		if dt > 0.0 and _slope_xz.length_squared() > 0.002 and is_inside_tree():
			var space_m := get_world_3d().direct_space_state
			var step_pos := global_position + Vector3(_slope_xz.x, 0.0, _slope_xz.y) * (0.10 * dt)
			var m_ray := PhysicsRayQueryParameters3D.create(
				Vector3(step_pos.x, step_pos.y + 0.04, step_pos.z),
				Vector3(step_pos.x, step_pos.y - 0.06, step_pos.z),
				Layers.WORLD | Layers.HAND_WORLD | Layers.DOORS | Layers.HINGED
			)
			var m_hit := space_m.intersect_ray(m_ray)
			if not m_hit.is_empty() and m_hit.normal.y > 0.68:
				global_position = m_hit.position + Vector3(0.0, 0.0025, 0.0)
		var moved := not _probe_origin.is_finite() or not global_position.is_equal_approx(_probe_origin) or not xf.is_equal_approx(_support_transform)
		if moved or across > _probed_radius + 0.035:
			probe_cliffs(across, moved)
			_probe_origin = global_position
			_support_transform = xf
			_probed_radius = across

		_overflow(dt)
		var sx := maxf(across, 0.005)
		scale = Vector3(sx, 1.0, sx)
		if material_override is ShaderMaterial:
			# Sent only when they change: a settled puddle's stay the same, and each send re-uploads them.
			var sm := material_override as ShaderMaterial
			var wet := clampf(water / 0.04, 0.25, 1.0)
			var ca := Vector4(2.0, 2.0, 2.0, 2.0)
			var cb := Vector4(2.0, 2.0, 2.0, 2.0)
			if has_cliff:
				var ref_s := maxf(sx, 0.01)
				ca = Vector4(cliff_m[0] / ref_s, cliff_m[1] / ref_s, cliff_m[2] / ref_s, cliff_m[3] / ref_s)
				cb = Vector4(cliff_m[4] / ref_s, cliff_m[5] / ref_s, cliff_m[6] / ref_s, cliff_m[7] / ref_s)
			if wet != _sent[0]:
				_sent[0] = wet
				sm.set_shader_parameter("wet", wet)
			if ca != _sent[1]:
				_sent[1] = ca
				sm.set_shader_parameter("cliff_a", ca)
			if cb != _sent[2]:
				_sent[2] = cb
				sm.set_shader_parameter("cliff_b", cb)

	func _wiped_nearby() -> bool:
		var wiping := false
		_rag = null
		for item in Water._wipers:
			var pt := Water.wipe_point(item)
			var delta := pt - global_position
			if absf(delta.y) > 0.065:
				continue
			var reach := _radius + 0.11
			if Vector2(delta.x, delta.z).length_squared() < reach * reach and \
					(not surface_bounds.has_area() or surface_bounds.grow(0.04).has_point(Vector2(pt.x, pt.z))):
				wiping = true
				if item is PaperTowel:
					_towel = item
					break
				if item is Cloth and item.linen:
					_rag = item
					break
		return wiping


# Height-aware spreading water sheet on a broad horizontal or sloped surface.
# - Tightly wraps only the wet cell AABB via `quad_uv_rect` (minimal Quest 3 fillrate overdraw).
# - Premultiplied RGBA8 colour storage + translucent cartoon shader with darkened meniscus & caustics.
# - Lazy cached per-cell surface elevation `_elev` drives true downhill flow across grades/thresholds,
#   multi-drain capture/swallowing, boundary handoff to adjacent slabs, and conserved cliff waterfalls.
# What it costs (the Quest runs this in GDScript):
# - A step visits only the wet cells (a list), not their whole box, and shares its work out over the
#   physics ticks until the next step, so no one tick carries a whole step.
# - Out of sight and out of reach it steps four times less often, and its picture is not uploaded.
# - Once nothing has moved and nothing has been added for a second, it sleeps: no flowing, only drying
#   every half second, at the same litres a second. Water poured on it, a drain opening or shutting, a
#   wiper or a flame coming near wakes it at once.
# Every litre that leaves it is written in the WaterDrain ledger: drained, dried, wiped, or handed on.
class WaterSheet extends Puddle:
	const GRID_N := 192
	const CELL_M := 0.05
	const SPAN_M := float(GRID_N) * CELL_M   # 9.6 m x 9.6 m domain
	const CELL_FULL_L := 0.011               # litres represented by depth = 1.0 in one 5 cm cell
	const ELEV_UNIT_M := 0.022               # metres per unit hydraulic depth
	const STEP_INTERVAL := 0.05              # 20 Hz cellular step
	const UNSEEN_INTERVAL := STEP_INTERVAL * 4.0   # out of sight and out of reach: a step every 0.2 s
	const MIN_SPREAD := 0.036                # finite surface-tension spread threshold on flat floors
	const MAX_PROBES_PER_STEP := 160
	const MOBILE_BUDGET := 420   # up to 105 flowing cells per physics tick
	const CALM_SECS := 1.0                   # nothing moved and nothing added for this long: it sleeps
	const SLEEP_DRY := 0.5                   # seconds between a sleeping sheet's drying passes
	const NEAR_EYE := 3.0                    # metres: an eye this near its wet box sees it, whatever room it is in
	const NEAR_DRAIN := 1                    # _dflag bit: a neighbour this near an open drain always takes water
	const IN_BASIN := 2                      # _dflag bit: in a drain's catchment, so water spreads thinner

	# Same footprint and litres per square metre. A finer grid must not create
	# water, slow the front of a spill or change the size of a real drain.
	var grid_n := 288 if Settings.pc_detail else GRID_N
	var cell_m := SPAN_M / grid_n
	var cell_full_l := CELL_FULL_L * cell_m * cell_m / (CELL_M * CELL_M)
	var step_interval := STEP_INTERVAL * cell_m / CELL_M
	var sheet_y := 0.0
	var origin_xz := Vector2.ZERO
	var _rough_slab := false

	var _depth := PackedFloat32Array()
	var _next_depth := PackedFloat32Array()
	var _col_r := PackedFloat32Array()
	var _col_g := PackedFloat32Array()
	var _col_b := PackedFloat32Array()
	var _next_r := PackedFloat32Array()
	var _next_g := PackedFloat32Array()
	var _next_b := PackedFloat32Array()
	var _elev := PackedFloat32Array()
	var _state := PackedByteArray()          # 0 = unprobed, 1 = open floor, 2 = solid obstacle, 3 = cliff edge
	var _flat := PackedByteArray()           # 1: all eight neighbours are open floor at this cell's height; 2: not; 0: not known yet
	var _image: Image
	var _texture: ImageTexture
	var _mat: ShaderMaterial
	var _step_accum := 0.0
	var _dirty_tex := false
	var _probes_left := 0
	var _min_cx := grid_n
	var _max_cx := -1
	var _min_cz := grid_n
	var _max_cz := -1

	# The wet cells, and what a step under way has done so far.
	var _wet := PackedInt32Array()           # every cell holding water, in row order once a step starts
	var _mark := PackedInt32Array()          # == _list_id while a cell is in _wet
	var _list_id := 0
	var _touch := PackedInt32Array()         # == _stamp once a step has copied the cell into the _next_ arrays
	var _stamp := 0
	var _touched := PackedInt32Array()       # the cells this step copied: the wet ones and those water ran into
	var _late := PackedInt32Array()          # cells water was poured on while a step was under way (a cell may be twice)
	var _kept := PackedInt32Array()          # the cells still wet after this step
	var _phase := 0                          # -1: wicking, 0: waiting, 1: flowing, 2: drying and keeping
	var _cursor := 0
	var _budget := 0                         # cells a tick, so a step is done before the next one is due
	var _step_dt := 0.0
	var _seen := true
	var _since_upload := INF
	var _seen_check := 0.0
	var _neighbours := PackedInt32Array()
	var _flux := PackedFloat32Array()
	var _offsets := PackedInt32Array()
	const DX := [1, -1, 0, 0, 1, -1, 1, -1]
	const DZ := [0, 0, 1, -1, 1, 1, -1, -1]
	const WEIGHT := [1.0, 1.0, 1.0, 1.0, 0.58, 0.58, 0.58, 0.58]
	const DISTANCE := [1.0, 1.0, 1.0, 1.0, 1.4142, 1.4142, 1.4142, 1.4142]

	# Drains, worked out once for each way they are set up, not per cell per step.
	var _drain_sig := []
	var _open_drains: Array[Dictionary] = []
	var _has_open := false
	var _grade := PackedFloat64Array()       # how far up the slope to the nearest open drain each cell is
	var _dflag := PackedByteArray()          # NEAR_DRAIN, IN_BASIN
	var _g_x0 := 0
	var _g_x1 := -1
	var _g_z0 := 0
	var _g_z1 := -1
	var _cap_cells: Array[PackedInt32Array] = []    # per open drain: the cells it swallows from...
	var _cap_frac: Array[PackedFloat64Array] = []   # ...and how hard, by how near its middle they are
	var _drain_uv := Vector2(-10.0, -10.0)

	# What a step gathers once at its start.
	var _wipers := PackedVector3Array()
	var _wipe_cloth: Array[Cloth] = []
	var _wipe_box := Rect2()
	var _wick_from := -1
	var _check_fire := false                 # a flame burns near this sheet's height
	var _fire_all := false                   # a fire soaked in lighter fluid with nothing to say where it is
	var _fire_pts := PackedVector3Array()    # douse targets: x, z, and in y how far across they reach
	var _fire_box := Rect2()

	# What a step adds up as it goes.
	# Keep opposite sides separate. Each outlet uses a real point beyond the lip,
	# not a centroid that could lie back inside the table or between two counters.
	var _cliff_l := PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
	var _peak := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var _lip := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	var _tint := PackedColorArray([Color.BLACK, Color.BLACK, Color.BLACK, Color.BLACK])
	var _edge_slot := PackedInt32Array()
	var _edge_flux := PackedFloat32Array()
	var _edge_cell := PackedInt32Array()
	var _bound_x := PackedFloat64Array()
	var _bound_z := PackedFloat64Array()
	var _bound_l := PackedFloat64Array()
	var _bound_c := PackedColorArray()
	var _moved := 0.0                        # depth units that ran from cell to cell, off an edge or out of the grid
	var _swallowed := 0.0                    # litres the drains took
	var _wiped_l := 0.0
	var _deepest := 0.0
	var _added := false                      # water was poured on since the last step
	var _calm := 0.0                         # seconds nothing has moved
	var _asleep := false
	var _sleep_accum := 0.0
	var _wake_check := 0.0
	var _last_quad := Vector4i(-1, -1, -1, -1)

	func set_colour(c: Color) -> void:
		colour = c

	func _write_texel(cx: int, cz: int, r: float, g: float, b: float, d: float) -> void:
		_dirty_tex = true
		if d <= 0.0005:
			_image.set_pixel(cx, cz, Color(0.0, 0.0, 0.0, 0.0))
		else:
			var a := clampf(d, 0.004, 1.0)
			_image.set_pixel(cx, cz, Color(r * a, g * a, b * a, a))

	func _sync_quad_bounds() -> void:
		if _max_cx < _min_cx or _max_cz < _min_cz:
			visible = false
			_last_quad = Vector4i(-1, -1, -1, -1)
			return
		visible = true
		var ux0 := maxi(_min_cx - 2, 0)
		var ux1 := mini(_max_cx + 2, grid_n - 1)
		var uz0 := maxi(_min_cz - 2, 0)
		var uz1 := mini(_max_cz + 2, grid_n - 1)
		var quad := Vector4i(ux0, ux1, uz0, uz1)
		if quad == _last_quad:
			return   # the same box: nothing to move, and no shader parameter to send again
		_last_quad = quad
		var u0 := float(ux0) / float(grid_n)
		var v0 := float(uz0) / float(grid_n)
		var su := float(ux1 - ux0 + 1) / float(grid_n)
		var sv := float(uz1 - uz0 + 1) / float(grid_n)
		scale = Vector3(su * SPAN_M, 1.0, sv * SPAN_M)
		global_position = Vector3(
			origin_xz.x + (u0 + su * 0.5 - 0.5) * SPAN_M,
			sheet_y + 0.003,
			origin_xz.y + (v0 + sv * 0.5 - 0.5) * SPAN_M
		)
		if _mat != null:
			_mat.set_shader_parameter("quad_uv_rect", Vector4(u0, v0, su, sv))

	func prepare_grid(stage: int) -> void:
		var total := grid_n * grid_n
		if stage == 0:
			_offsets.resize(8)
			for k in 8:
				_offsets[k] = DZ[k] * grid_n + DX[k]
			_edge_slot.resize(8)
			_edge_flux.resize(8)
			_edge_cell.resize(8)
			_neighbours.resize(8)
			_flux.resize(8)
			_depth.resize(total)
			_depth.fill(0.0)
			_next_depth.resize(total)
			_col_r.resize(total)
			_col_r.fill(0.0)
			_col_g.resize(total)
			_col_g.fill(0.0)
			_col_b.resize(total)
			_col_b.fill(0.0)
			return
		if stage == 1:
			_next_r.resize(total)
			_next_g.resize(total)
			_next_b.resize(total)
			_elev.resize(total)
			_elev.fill(0.0)
			_state.resize(total)
			_state.fill(0)
			_flat.resize(total)
			_flat.fill(0)
			_mark.resize(total)
			_mark.fill(-1)
			_touch.resize(total)
			_touch.fill(-1)
			return
		_image = Image.create_empty(grid_n, grid_n, false, Image.FORMAT_RGBA8)
		_image.fill(Color(0.0, 0.0, 0.0, 0.0))
		_texture = ImageTexture.create_from_image(_image)

		var plane := PlaneMesh.new()
		plane.size = Vector2(1.0, 1.0)
		mesh = plane
		if Water._sheet_shader == null:
			Water._sheet_shader = Water.spill_shader(Water.SHEET_SHADER)
		_mat = ShaderMaterial.new()
		_mat.render_priority = 1
		_set_sheet_shader(Water._sheet_shader)
		material_override = _mat
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		set_meta("no_ink", true)
		top_level = true

	func _set_sheet_shader(shader: Shader) -> void:
		_mat.shader = shader
		_mat.set_shader_parameter("grid_tex", _texture)
		_mat.set_shader_parameter("sheet_span", SPAN_M)
		_mat.set_shader_parameter("quad_uv_rect", Vector4(0.0, 0.0, 1.0, 1.0))
		_mat.set_shader_parameter("drain_uv", _drain_uv)

	func flood_finish(shader: Shader, grate: Vector3, tint: Color) -> void:
		_set_sheet_shader(shader)
		_mat.set_shader_parameter("sump_xz", Vector2(grate.x, grate.z))
		_mat.set_shader_parameter("tint", tint)
		_last_quad = Vector4i(-1, -1, -1, -1)
		_sync_quad_bounds()

	func setup_sheet(center_world: Vector3, initial_colour: Color, tree: SceneTree = null) -> void:
		colour = initial_colour
		sheet_y = center_world.y
		var anchor := Vector2(center_world.x, center_world.z)
		if tree != null:
			for d in WaterDrain.outlets:
				if is_instance_valid(d) and d.has_method("drain_world"):
					var dp: Vector3 = d.drain_world()
					if absf(dp.y - sheet_y) < 0.09 and Vector2(dp.x - anchor.x, dp.z - anchor.y).length() < SPAN_M * 0.5:
						_rough_slab = d.drain_kind == &"sump_pump"
						anchor = (anchor + Vector2(dp.x, dp.z)) * 0.5
						break
		origin_xz = Vector2(roundf(anchor.x / cell_m) * cell_m, roundf(anchor.y / cell_m) * cell_m)
		global_position = Vector3(origin_xz.x, sheet_y + 0.003, origin_xz.y)

	func accepts_point(at: Vector3) -> bool:
		if absf(at.y - sheet_y) > 0.075:
			return false
		return absf(at.x - origin_xz.x) < SPAN_M * 0.45 and absf(at.z - origin_xz.y) < SPAN_M * 0.45

	func _world_to_cell(at: Vector3) -> Vector2i:
		var u := (at.x - origin_xz.x) / SPAN_M + 0.5
		var v := (at.z - origin_xz.y) / SPAN_M + 0.5
		return Vector2i(clampi(int(floor(u * float(grid_n))), 0, grid_n - 1), clampi(int(floor(v * float(grid_n))), 0, grid_n - 1))

	func _cell_to_world(cx: int, cz: int) -> Vector3:
		var wx := origin_xz.x + ((float(cx) + 0.5) / float(grid_n) - 0.5) * SPAN_M
		var wz := origin_xz.y + ((float(cz) + 0.5) / float(grid_n) - 0.5) * SPAN_M
		return Vector3(wx, sheet_y, wz)

	func wet_at(at: Vector3) -> bool:
		if absf(at.y - sheet_y) > 0.065:
			return false
		return depth_at(at) >= 0.028

	func millimetres(at: Vector3) -> float:
		return depth_at(at) * cell_full_l / (cell_m * cell_m)

	func depth_at(at: Vector3) -> float:
		if absf(at.x - origin_xz.x) >= SPAN_M * 0.5 or absf(at.z - origin_xz.y) >= SPAN_M * 0.5:
			return 0.0
		var c := _world_to_cell(at)
		return _depth[c.y * grid_n + c.x]

	func colour_at(at: Vector3) -> Color:
		var c := _world_to_cell(at)
		var idx := c.y * grid_n + c.x
		return Color(_col_r[idx], _col_g[idx], _col_b[idx], 1.0)

	func add_water(at: Vector3, litres: float, add_colour: Color, scatter := 0.48) -> void:
		if litres <= 0.0:
			return
		colour = colour.lerp(add_colour, clampf(litres / maxf(water + litres, 0.0001), 0.0, 1.0))
		var c := _world_to_cell(at)
		var added_units := litres / cell_full_l
		# Strong impacts send more of the same dose sideways. A blocked
		# neighbour returns its share to the centre, even on a busy tick.
		const KERNEL := [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
		var space := get_world_3d().direct_space_state if is_inside_tree() and get_world_3d() != null else null
		var in_flight := _phase != 0
		for k: Vector2i in KERNEL:
			var nx := clampi(c.x + k.x, 0, grid_n - 1)
			var nz := clampi(c.y + k.y, 0, grid_n - 1)
			if space != null and k != Vector2i.ZERO:
				if _cell_state(space, nx, nz) != 1:
					nx = c.x
					nz = c.y
			var share := added_units * (1.0 - scatter if k == Vector2i.ZERO else scatter * 0.25)
			var idx := nz * grid_n + nx
			var prev := _depth[idx]
			var after := prev + share   # no cap: water poured in is never lost
			if after > 0.0001:
				var mix_t := clampf(share / (prev + share), 0.0, 1.0)
				_col_r[idx] = lerpf(_col_r[idx], add_colour.r, mix_t)
				_col_g[idx] = lerpf(_col_g[idx], add_colour.g, mix_t)
				_col_b[idx] = lerpf(_col_b[idx], add_colour.b, mix_t)
			_depth[idx] = after
			if in_flight:
				# A step is under way. A cell it has already copied gets the water in its copy too, or the step
				# would write it back without it; every cell poured on is looked at again when the step ends.
				if _touch[idx] == _stamp:
					var next_prev := _next_depth[idx]
					_next_depth[idx] = next_prev + share
					if next_prev + share > 0.0001:
						var mix_n := clampf(share / (next_prev + share), 0.0, 1.0)
						_next_r[idx] = lerpf(_next_r[idx], add_colour.r, mix_n)
						_next_g[idx] = lerpf(_next_g[idx], add_colour.g, mix_n)
						_next_b[idx] = lerpf(_next_b[idx], add_colour.b, mix_n)
				_late.append(idx)
			elif _mark[idx] != _list_id:
				_mark[idx] = _list_id
				_wet.append(idx)
			_write_texel(nx, nz, _col_r[idx], _col_g[idx], _col_b[idx], after)
			_min_cx = mini(_min_cx, nx)
			_max_cx = maxi(_max_cx, nx)
			_min_cz = mini(_min_cz, nz)
			_max_cz = maxi(_max_cz, nz)
		water += litres
		_dirty_tex = true
		set_process(true)
		_added = true
		if _asleep:
			wake_spill()
		_sync_quad_bounds()

	func _cell_state(space: PhysicsDirectSpaceState3D, cx: int, cz: int) -> int:
		var idx := cz * grid_n + cx
		var st := _state[idx]
		if st != 0:
			return st
		var wp := _cell_to_world(cx, cz)
		var exclude: Array[RID] = []
		var hit: Dictionary = {}
		for _attempt in 2:
			var ray := PhysicsRayQueryParameters3D.create(
				Vector3(wp.x, sheet_y + 0.085, wp.z),
				Vector3(wp.x, sheet_y - 0.11, wp.z),
				Layers.WORLD | Layers.HAND_WORLD,
				exclude
			)
			hit = space.intersect_ray(ray)
			if hit.is_empty():
				break
			var col_obj: Object = hit.get("collider")
			if sheet_y > 0.12 and col_obj is Node and (col_obj as Node).get_meta("safety_ground", false):
				exclude.append((col_obj as CollisionObject3D).get_rid())
				hit = {}
				continue
			break
		if hit.is_empty() or (hit["position"] as Vector3).y < sheet_y - 0.085:
			st = 3   # drop-off cliff edge (step, counter, or platform lip)
		elif (hit["position"] as Vector3).y > sheet_y + 0.036 or (hit["normal"] as Vector3).y < 0.65:
			st = 2   # solid wall, tire, workbench leg, or cabinet base
		else:
			st = 1   # open walkable/sloped surface
			_elev[idx] = ((hit["position"] as Vector3).y - sheet_y) / ELEV_UNIT_M
			if _rough_slab:
				# Shallow dips in the laundry concrete steer the front of a
				# spill. Their slope stays below the grade back to the well.
				_elev[idx] += .020 * sin(wp.x * 4.2 + wp.z) * cos(wp.z * 4.6) + .009 * cos(wp.x * 3.7 - wp.z * 4.2)
		_state[idx] = st
		return st

	func _find_slab_drains() -> Array[Dictionary]:
		var list: Array[Dictionary] = []
		if not is_inside_tree():
			return list
		for d in WaterDrain.outlets:
			if not is_instance_valid(d) or not d.has_method("drain_world"):
				continue
			var dp: Vector3 = d.drain_world()
			if absf(dp.y - sheet_y) < 0.09:
				var dist := Vector2(dp.x - origin_xz.x, dp.z - origin_xz.y).length()
				if dist < SPAN_M * 0.6:
					var is_open := true if not ("open" in d) else bool(d.get("open"))
					var cap := float(d.get("capture_radius")) if ("capture_radius" in d) else 0.20
					var slope_r := float(d.get("slope_radius")) if ("slope_radius" in d) else 5.2
					list.append({
						"node": d,
						"pos": dp,
						"open": is_open,
						"cap": cap,
						"slope_r": slope_r,
						"dist_to_origin": dist,
					})
		return list

	# The drains as they are now, said in a way that can be compared with how they were.
	static func _drain_signature(drains: Array[Dictionary]) -> Array:
		var sig := []
		for d_info: Dictionary in drains:
			sig.append([(d_info["node"] as Object).get_instance_id(), d_info["open"], d_info["pos"], d_info["cap"], d_info["slope_r"]])
		return sig

	# Looks at the drains. When one has opened, shut, moved or come or gone, works out afresh which cells
	# they swallow from and how the floor slopes to them. Returns whether anything changed.
	func _refresh_drains() -> bool:
		var all := _find_slab_drains()
		var sig := _drain_signature(all)
		if sig == _drain_sig:
			return false
		_drain_sig = sig
		_open_drains.clear()
		var closest_open: Dictionary = {}
		var closest_open_d := INF
		for d_info: Dictionary in all:
			if bool(d_info["open"]):
				_open_drains.append(d_info)
				if float(d_info["dist_to_origin"]) < closest_open_d:
					closest_open_d = float(d_info["dist_to_origin"])
					closest_open = d_info
		_has_open = not _open_drains.is_empty()
		var uv := Vector2(-10.0, -10.0)
		if _has_open:
			var cpos: Vector3 = closest_open["pos"]
			uv = Vector2((cpos.x - origin_xz.x) / SPAN_M + 0.5, (cpos.z - origin_xz.y) / SPAN_M + 0.5)
		if uv != _drain_uv:
			_drain_uv = uv
			_mat.set_shader_parameter("drain_uv", uv)
		_g_x1 = -1   # every cell's slope is out of date
		_cap_cells.clear()
		_cap_frac.clear()
		if _has_open and _grade.is_empty():
			_grade.resize(grid_n * grid_n)
			_dflag.resize(grid_n * grid_n)
		# Each cell is swallowed by the first open drain that reaches it, as the step used to ask them in turn.
		var claimed := {}
		for d_info: Dictionary in _open_drains:
			var dp: Vector3 = d_info["pos"]
			var d_cap := float(d_info["cap"])
			var cells := PackedInt32Array()
			var frac := PackedFloat64Array()
			var mid := _world_to_cell(dp)
			var r := ceili(d_cap / cell_m) + 1
			for cz in range(maxi(mid.y - r, 0), mini(mid.y + r, grid_n - 1) + 1):
				for cx in range(maxi(mid.x - r, 0), mini(mid.x + r, grid_n - 1) + 1):
					var idx := cz * grid_n + cx
					if claimed.has(idx):
						continue
					var wp := _cell_to_world(cx, cz)
					var d_drain := Vector2(wp.x - dp.x, wp.z - dp.z).length()
					if d_drain <= d_cap:
						claimed[idx] = true
						cells.append(idx)
						frac.append(1.25 - 0.45 * (d_drain / maxf(d_cap, 0.01)))
			_cap_cells.append(cells)
			_cap_frac.append(frac)
		return true

	# Makes sure every cell in the box (and a margin, so a spreading sheet seldom asks again) knows its
	# slope to the open drains and whether it is at one: the step reads these, it no longer works them out.
	func _ensure_drain_cells(x0: int, x1: int, z0: int, z1: int) -> void:
		if not _has_open:
			return
		x0 = maxi(x0, 0)
		x1 = mini(x1, grid_n - 1)
		z0 = maxi(z0, 0)
		z1 = mini(z1, grid_n - 1)
		var had := _g_x1 >= _g_x0
		if had and x0 >= _g_x0 and x1 <= _g_x1 and z0 >= _g_z0 and z1 <= _g_z1:
			return
		var nx0 := maxi(x0 - 6, 0)
		var nx1 := mini(x1 + 6, grid_n - 1)
		var nz0 := maxi(z0 - 6, 0)
		var nz1 := mini(z1 + 6, grid_n - 1)
		if had:
			nx0 = mini(nx0, _g_x0)
			nx1 = maxi(nx1, _g_x1)
			nz0 = mini(nz0, _g_z0)
			nz1 = maxi(nz1, _g_z1)
		for cz in range(nz0, nz1 + 1):
			var old_row := had and cz >= _g_z0 and cz <= _g_z1
			for cx in range(nx0, nx1 + 1):
				if old_row and cx >= _g_x0 and cx <= _g_x1:
					continue
				var wp := _cell_to_world(cx, cz)
				var best := 0.0
				var any := false
				var near := false
				var near_in := false
				for d_info: Dictionary in _open_drains:
					var dp: Vector3 = d_info["pos"]
					var dist := Vector2(wp.x - dp.x, wp.z - dp.z).length()
					var g := 1.35 * clampf(dist / maxf(float(d_info["slope_r"]), 0.1), 0.0, 1.0)
					if not any or g < best:
						best = g
						any = true
					var d_cap := float(d_info["cap"])
					if dist <= d_cap + 0.06:
						near = true
					if dist <= d_cap + -0.02:
						near_in = true
				var idx := cz * grid_n + cx
				_grade[idx] = best
				_dflag[idx] = (NEAR_DRAIN if near else 0) | (IN_BASIN if best < 1.34 and not near_in else 0)
		_g_x0 = nx0
		_g_x1 = nx1
		_g_z0 = nz0
		_g_z1 = nz1

	# Wipers (a loose rag, a carried paper towel) near this sheet's height.
	func _gather_wipers() -> void:
		_wipers.clear()
		_wipe_cloth.clear()
		for item in Water._wipers:
			var wp := Water.wipe_point(item)
			if wp.is_finite() and absf(wp.y - sheet_y) < 0.065:
				if item is PaperTowel:
					if not is_instance_valid(_towel):
						_wick_from = _wet_cell_under(wp)
						if _wick_from >= 0:
							_towel = item
					continue
				if _wipers.is_empty():
					_wipe_box = Rect2(wp.x, wp.z, 0.0, 0.0)
				else:
					_wipe_box = _wipe_box.expand(Vector2(wp.x, wp.z))
				_wipers.append(wp)
				_wipe_cloth.append(item if item is Cloth and item.linen else null)
		if not _wipers.is_empty():
			_wipe_box = _wipe_box.grow(0.17)

	# Flames near this sheet's height turn dousing on (as before); then only the cells near a flame or
	# coals, the only ones Fire.douse could reach, call it.
	func _gather_fire(tree: SceneTree) -> void:
		_check_fire = false
		_fire_all = false
		_fire_pts.clear()
		Water._fire_look(tree)
		for fp: Vector3 in Water._fire_flames:
			if absf(fp.y - sheet_y) < 0.35:
				_check_fire = true
				break
		if not _check_fire:
			return
		_fire_all = Water._fire_soaked
		var at_y := sheet_y + 0.02
		var r := cell_m * 1.35
		for fp: Vector3 in Water._fire_flames:
			var reach := r + 0.08 + Water.FIRE_SLACK
			if absf(fp.y - at_y) <= reach:
				_fire_pts.append(Vector3(fp.x, reach, fp.z))
		for cp: Vector3 in Water._fire_coals:
			if absf(cp.y - at_y) <= r + Water.COAL_REACH:
				_fire_pts.append(Vector3(cp.x, r + Water.COAL_REACH, cp.z))
		for i in _fire_pts.size():
			var t := _fire_pts[i]
			var box := Rect2(t.x - t.y, t.z - t.y, t.y * 2.0, t.y * 2.0)
			_fire_box = box if i == 0 else _fire_box.merge(box)

	func _fire_near_cell(wx: float, wz: float) -> bool:
		if _fire_all:
			return true
		if _fire_pts.is_empty() or not _fire_box.has_point(Vector2(wx, wz)):
			return false
		for t: Vector3 in _fire_pts:
			if Vector2(wx - t.x, wz - t.z).length() <= t.y:
				return true
		return false

	# Whether a flame could reach any wet cell: then the sheet stays awake, so it keeps dousing.
	func _fire_near_water() -> bool:
		if not _check_fire:
			return false
		if _fire_all:
			return true
		if _fire_pts.is_empty():
			return false
		var lo := _cell_to_world(_min_cx, _min_cz)
		var hi := _cell_to_world(_max_cx, _max_cz)
		return _fire_box.intersects(Rect2(lo.x, lo.z, hi.x - lo.x, hi.z - lo.z).grow(cell_m))

	func _wipers_near_water() -> bool:
		if is_instance_valid(_towel):
			return true
		if _wipers.is_empty():
			return false
		var lo := _cell_to_world(_min_cx, _min_cz)
		var hi := _cell_to_world(_max_cx, _max_cz)
		if not _wipe_box.intersects(Rect2(lo.x, lo.z, hi.x - lo.x, hi.z - lo.z).grow(cell_m)):
			return false
		# A dry spot between two spills can be inside the combined box.
		# Only wake the solver for actual contact with a wet cell.
		for point in _wipers:
			if _wet_cell_under(point) >= 0:
				return true
		return false

	func _wet_cell_under(point: Vector3) -> int:
		var c := _world_to_cell(point)
		var nearest := -1
		var best := 0.17 * 0.17
		for z in range(maxi(_min_cz, c.y - 4), mini(_max_cz + 1, c.y + 5)):
			for x in range(maxi(_min_cx, c.x - 4), mini(_max_cx + 1, c.x + 5)):
				var idx := z * grid_n + x
				if _depth[idx] > 0.0:
					var wp := _cell_to_world(x, z)
					var d := Vector2(wp.x - point.x, wp.z - point.z).length_squared()
					if d < best:
						best = d
						nearest = idx
		return nearest

	# Wick out a connected patch before it flows. A dry gap stops the towel.
	# Reuse the flow queue and take the work out of the usual cell budget.
	# A negative stamp means queued for the towel, not yet copied for flow.
	func _wick(budget: int) -> int:
		const LIMIT := 1152
		var units := 0.0
		while _cursor < _touched.size() and budget > 0:
			var idx := _touched[_cursor]
			_cursor += 1
			budget -= 4
			@warning_ignore("integer_division")
			var z := idx / grid_n
			var x := idx - z * grid_n
			units += _depth[idx]
			_depth[idx] = 0.0
			_write_texel(x, z, 0.0, 0.0, 0.0, 0.0)
			for k in 8:
				if _touched.size() >= LIMIT:
					break
				var nx: int = x + DX[k]
				var nz: int = z + DZ[k]
				if nx < 0 or nx >= grid_n or nz < 0 or nz >= grid_n:
					continue
				var next := nz * grid_n + nx
				if _depth[next] > 0.0 and _touch[next] != -_stamp:
					_touch[next] = -_stamp
					_touched.append(next)
		var litres := units * cell_full_l
		if litres > 0.0:
			WaterDrain.record_wiped(litres)
			water -= litres
			_wiped_l += litres
		if _cursor == _touched.size():
			if is_instance_valid(_towel) and _wiped_l > 0.0:
				_towel.absorb(_wiped_l, Color(_col_r[_wick_from], _col_g[_wick_from], _col_b[_wick_from]))
			_towel = null
			_wick_from = -1
			_touched.clear()
			_cursor = 0
			_phase = 1
		return budget

	# Whether anyone could see it: it is in a room that is drawn, or an eye is near it. Without RoomView
	# (a test scene) it always counts as seen.
	func _is_seen() -> bool:
		var scene := get_tree().current_scene
		var house: Variant = scene.get("house") if scene != null else null
		var view: RoomView = (house as House).view if house is House else null
		if view == null or not view.on:
			return true
		var mid := Vector3(global_position.x, sheet_y + 0.1, global_position.z)
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var eye := cam.global_position
			var dx := maxf(absf(eye.x - mid.x) - scale.x * 0.5, 0.0)
			var dz := maxf(absf(eye.z - mid.z) - scale.z * 0.5, 0.0)
			if dx * dx + dz * dz < NEAR_EYE * NEAR_EYE and absf(eye.y - sheet_y) < NEAR_EYE:
				return true
		var rooms := view.rooms_at(mid)
		for room: String in rooms:
			if view.drawn.has("room " + room) or view.impostor_rooms.has(room):
				return true
		return rooms.is_empty()      # out of doors no wall hides it, and a hose throws far

	func _process(dt: float) -> void:
		_since_upload += dt
		if not _dirty_tex or _phase == 2 or _phase == -1 or _since_upload < step_interval or _texture == null or _image == null:
			return   # at most one upload a step, and never one with half a step's cells written
		if not _seen:
			_seen_check += dt
			if _seen_check < 0.1:
				return
			_seen_check = 0.0
			_seen = _is_seen()
			if not _seen:
				return   # nobody can see it: its picture is sent once someone can
		_texture.update(_image)
		_dirty_tex = false
		set_process(false)
		_since_upload = 0.0

	func _step_puddle(dt: float) -> void:
		if _asleep:
			_sleep_tick(dt)
			return
		_step_accum += dt
		if _phase == 0:
			var interval := step_interval if _seen else UNSEEN_INTERVAL
			if _step_accum < interval:
				return
			var step_dt := minf(_step_accum, 0.24)
			_step_accum = 0.0
			if not _begin_step(step_dt, interval):
				return
		_work(_budget)

	# One whole step at once (for tests and tools).
	func _simulate_step(step_dt: float) -> void:
		if _phase == 0 and not _begin_step(step_dt, step_interval):
			return
		_work(1 << 30)

	func _work(budget: int) -> void:
		if _phase == -1:
			budget = _wick(budget)
		if _phase == 1:
			budget = _flow(budget)
		if _phase == 2:
			_keep(budget)
		if _phase == 3:
			_finish_step()

	func _free_sheet() -> void:
		_stop_falls(0)
		if water > 0.0:
			WaterDrain.record_evaporation(water)
			water = 0.0
		queue_free()

	# The start of a step: what it needs from the rest of the house, looked at once.
	func _begin_step(step_dt: float, interval: float) -> bool:
		if _wet.is_empty() or _max_cx < _min_cx or _max_cz < _min_cz:
			_free_sheet()
			return false
		var tree := get_tree()
		_stamp += 1
		_step_dt = step_dt
		_seen = _is_seen()
		_refresh_drains()
		_ensure_drain_cells(_min_cx - 1, _max_cx + 1, _min_cz - 1, _max_cz + 1)
		_gather_wipers()
		_gather_fire(tree)
		_probes_left = MAX_PROBES_PER_STEP
		_wet.sort()   # row by row, as the step always went: the order water is shared out in stays the same
		_touched.clear()
		_late.clear()
		_kept.clear()
		_bound_x.clear()
		_bound_z.clear()
		_bound_l.clear()
		_bound_c.clear()
		_cliff_l.fill(0.0)
		_peak.fill(0.0)
		_moved = 0.0
		_swallowed = 0.0
		_wiped_l = 0.0
		_deepest = 0.0
		_cursor = 0
		_phase = 1
		if _wick_from >= 0 and is_instance_valid(_towel):
			_touched.append(_wick_from)
			_touch[_wick_from] = -_stamp
			_phase = -1
		# Flowing a cell costs about four times keeping one; spread both over the ticks until the next step.
		var ticks := maxi(ceili(interval * float(Engine.physics_ticks_per_second)), 1)
		_budget = ceili(float(_wet.size()) * 6.0 / float(ticks)) + 24
		# A bucket can wet hundreds of cells. Keep the cursor and finish
		# large steps over more ticks instead of growing a tick without limit.
		if OS.has_feature("android"):
			_budget = mini(_budget, MOBILE_BUDGET)
		return true

	# On a known level patch with no drains the height of the floor
	# cancels. Visit the same neighbours, in the same order and with the
	# same transfer limits, without checking eight borders and slopes.
	func _level_flux(idx: int, depth: PackedFloat32Array, film_flux: float, threshold: float) -> int:
		var count := 0
		var d := depth[idx]
		for k in 8:
			var other := idx + _offsets[k]
			var dh := d - depth[other]
			if dh <= threshold:
				continue
			var flux := dh * film_flux * (1.0 if k < 4 else 0.58)
			if flux > 0.00025:
				_neighbours[count] = other
				_flux[count] = flux
				count += 1
		return count

	# Flows the next wet cells, up to `budget`. Reads only _depth and the colours; writes only the _next_
	# copies, so it can stop between any two cells and go on next tick. Returns what is left of the budget.
	func _flow(budget: int) -> int:
		var depth := _depth   # read only in here (a copy that shares the data, so reading is quick)
		var col_r := _col_r
		var col_g := _col_g
		var col_b := _col_b
		var grade := _grade
		var dflag := _dflag
		var has_open := _has_open
		# A lasting film should stay visible, not diffuse to sub-pixel depths across a room.
		var lasting := not has_open and not Water.auto_dry
		var spread_limit := 0.25 if lasting else MIN_SPREAD
		# Bound the eight simultaneous transfers (weights sum to 6.32).
		# A larger step makes neighbouring cells slosh back and forth forever.
		var dt_scale := clampf(_step_dt / step_interval, 0.5, 2.0)
		var film_flux := 0.14 if lasting else 0.19 * dt_scale
		var space := get_world_3d().direct_space_state if get_world_3d() != null else null
		var stamp := _stamp
		var n := _wet.size()
		var i := _cursor
		while i < n and budget > 0:
			var idx := _wet[i]
			i += 1
			if _touch[idx] != stamp:
				_touch[idx] = stamp
				_next_depth[idx] = depth[idx]
				_next_r[idx] = col_r[idx]
				_next_g[idx] = col_g[idx]
				_next_b[idx] = col_b[idx]
				_touched.append(idx)
			var d := depth[idx]
			if d <= 0.0015:
				budget -= 1
				continue
			# A thin film in the middle of a flat floor, with no drain open, cannot move: on level ground
			# water only spreads above MIN_SPREAD. Most of a spill is such cells once it has spread.
			var level := not has_open and (_flat[idx] == 1 or (_flat[idx] == 0 and _flat_check(idx) == 1))
			if level and d <= spread_limit:
				budget -= 1
				continue
			budget -= 4
			@warning_ignore("integer_division")
			var cz := idx / grid_n
			var cx := idx - cz * grid_n
			var grade_here := grade[idx] if has_open else 0.0
			var in_drain_basin := has_open and (dflag[idx] & IN_BASIN) != 0
			var e_here := _elev[idx]
			var pot_here := e_here + grade_here
			var h_here := pot_here + d
			var spread_floor := 0.018 if in_drain_basin else spread_limit

			var nb_count := 0
			var raw_sum := 0.0
			var cliff_out := 0.0
			var edge_count := 0
			var b_start := _bound_l.size()
			var b_out := 0.0

			if level:
				nb_count = _level_flux(idx, depth, film_flux, 0.017 if lasting else 0.0025)
				for k in nb_count:
					raw_sum += _flux[k]
			for k in (0 if level else 8):
				var nx: int = cx + DX[k]
				var nz: int = cz + DZ[k]
				var w: float = WEIGHT[k]
				if nx < 0 or nx >= grid_n or nz < 0 or nz >= grid_n:
					if d > spread_floor:
						var b_flux := (d - spread_floor) * 0.18 * w
						if b_flux > 0.0005:
							var bwp := _cell_to_world(nx, nz)
							_bound_x.append(bwp.x)
							_bound_z.append(bwp.z)
							_bound_l.append(b_flux * cell_full_l)
							_bound_c.append(Color(col_r[idx], col_g[idx], col_b[idx], 1.0))
							b_out += b_flux
							raw_sum += b_flux
					continue

				var n_idx := nz * grid_n + nx
				var st := _state[n_idx]
				if has_open and (dflag[n_idx] & NEAR_DRAIN) != 0:
					st = 1
				elif st == 0 and space != null and _probes_left > 0:
					_probes_left -= 1
					st = _cell_state(space, nx, nz)
				if st == 0 or st == 2:
					continue
				if st == 3:
					var sp := maxf(d - 0.010, 0.0) * 0.26 * w
					if sp > 0.0008:
						cliff_out += sp
						raw_sum += sp
						# A diagonal crossing belongs to the side that actually drops away.
						var across: bool = DX[k] != 0 and (DZ[k] == 0 or _state[idx + DX[k]] == 3)
						_edge_slot[edge_count] = (0 if DX[k] > 0 else 1) if across else (2 if DZ[k] > 0 else 3)
						_edge_cell[edge_count] = n_idx
						_edge_flux[edge_count] = sp
						edge_count += 1
					continue

				var grade_nb := grade[n_idx] if has_open else 0.0
				var pot_nb := _elev[n_idx] + grade_nb
				var nd := depth[n_idx]
				var h_nb := pot_nb + nd
				var dh := h_here - h_nb
				var grade_drop: float = (pot_here - pot_nb) / DISTANCE[k]
				var downhill := grade_drop > 0.0025
				var w_flux := 0.0
				if downhill and nd < d + 0.45 + grade_drop * 16.0:
					var adv_frac := clampf(grade_drop * 28.0, 0.06, 0.46) * (0.65 + 0.35 * minf(d, 1.4))
					w_flux += d * adv_frac * pow(clampf(grade_drop / 0.010, 0.25, 1.4), 1.4) * w * dt_scale
				if dh > (0.017 if lasting and not downhill else 0.0025) and (downhill or d > spread_floor):
					w_flux += dh * (0.24 * dt_scale if downhill else film_flux) * w
				if w_flux <= 0.00025:
					continue
				_neighbours[nb_count] = n_idx
				_flux[nb_count] = w_flux
				nb_count += 1
				raw_sum += w_flux

			if raw_sum <= 0.0001:
				continue
			var max_out := d * 0.78 if cliff_out > 0.0 else maxf(d - (0.0005 if has_open or e_here != 0.0 else spread_floor * 0.5), d * 0.65)
			max_out = minf(max_out, d * 0.85)
			var gain_s := minf(1.0, max_out / raw_sum)
			var actual_out := 0.0
			for k in nb_count:
				var f_k := _flux[k] * gain_s
				if f_k <= 0.0002:
					continue
				actual_out += f_k
				var t_idx := _neighbours[k]
				if _touch[t_idx] != stamp:
					_touch[t_idx] = stamp
					_next_depth[t_idx] = depth[t_idx]
					_next_r[t_idx] = col_r[t_idx]
					_next_g[t_idx] = col_g[t_idx]
					_next_b[t_idx] = col_b[t_idx]
					_touched.append(t_idx)
				var after_nb := _next_depth[t_idx] + f_k
				_next_depth[t_idx] = after_nb
				# Most exchanges are between cells of the same liquid. Keep
				# the weighted blend wherever a different colour flows in.
				if after_nb > 0.0001 and (_next_r[t_idx] != col_r[idx] or _next_g[t_idx] != col_g[idx] or _next_b[t_idx] != col_b[idx]):
					var adv := clampf(f_k / after_nb, 0.0, 1.0)
					_next_r[t_idx] = lerpf(_next_r[t_idx], col_r[idx], adv)
					_next_g[t_idx] = lerpf(_next_g[t_idx], col_g[idx], adv)
					_next_b[t_idx] = lerpf(_next_b[t_idx], col_b[idx], adv)
			for k in edge_count:
				var side := _edge_slot[k]
				var out := _edge_flux[k] * gain_s * cell_full_l
				var amount := _cliff_l[side] + out
				_tint[side] = _tint[side].lerp(Color(col_r[idx], col_g[idx], col_b[idx]), out / amount)
				_cliff_l[side] = amount
				if out > _peak[side]:
					_peak[side] = out
					var cell := _edge_cell[k]
					@warning_ignore("integer_division")
					_lip[side] = _cell_to_world(cell % grid_n, cell / grid_n) - Vector3.UP * 0.015
			if gain_s < 1.0 and b_start < _bound_l.size():
				for bi in range(b_start, _bound_l.size()):
					_bound_l[bi] = _bound_l[bi] * gain_s
			var gone := actual_out + (cliff_out + b_out) * gain_s
			_moved += gone
			_next_depth[idx] = maxf(0.0, _next_depth[idx] - gone)
		_cursor = i
		if i >= n:
			_deliver_boundary()
			_swallow()
			_touched.sort()   # kept row by row too
			_cursor = 0
			_phase = 2
		return budget

	# Whether all eight neighbours of a cell are open floor at its height (1), not (2), or some are not
	# looked at yet (0). Cells and heights never change once looked at, so the answer is kept.
	func _flat_check(idx: int) -> int:
		@warning_ignore("integer_division")
		var cz := idx / grid_n
		var cx := idx - cz * grid_n
		if cx == 0 or cz == 0 or cx == grid_n - 1 or cz == grid_n - 1:
			_flat[idx] = 2
			return 2
		var e := _elev[idx]
		for offset in _offsets:
			var n_idx := idx + offset
			var st := _state[n_idx]
			if st == 0:
				return 0
			if st != 1 or _elev[n_idx] != e:
				_flat[idx] = 2
				return 2
		_flat[idx] = 1
		return 1

	# Water that ran out of the grid lands wherever it falls: another slab, the yard, or the storm drain.
	func _deliver_boundary() -> void:
		if _bound_l.is_empty():
			return
		var tree := get_tree()
		var space := get_world_3d().direct_space_state if get_world_3d() != null else null
		var gone_l := 0.0
		for bi in _bound_l.size():
			var bl := _bound_l[bi]
			gone_l += bl
			if bl <= 0.00001:
				WaterDrain.record_evaporation(bl)   # too little to make a puddle of: it dries, and is written down
				continue
			var bx := _bound_x[bi]
			var bz := _bound_z[bi]
			var bcol: Color = _bound_c[bi]
			if space != null and _probes_left > 0:
				_probes_left -= 1
				var bray := PhysicsRayQueryParameters3D.create(Vector3(bx, sheet_y + 0.15, bz), Vector3(bx, sheet_y - Water.FALLS, bz), Layers.WORLD | Layers.HAND_WORLD)
				var bhit := space.intersect_ray(bray)
				if not bhit.is_empty() and (bhit["normal"] as Vector3).y > 0.65:
					Water.place_puddle(tree.current_scene, bhit["position"], bl, bcol, bhit.get("collider"))
				else:
					WaterDrain.record_drain(WaterDrain.storm_at(Vector3(bx, sheet_y, bz)), bl, bcol, &"storm_runoff")
			else:
				Water.place_puddle(tree.current_scene, Vector3(bx, sheet_y, bz), bl, bcol, null)
		water -= gone_l

	# Each open drain swallows from the cells over it: once a step, all its cells together.
	func _swallow() -> void:
		for k in _open_drains.size():
			var cells := _cap_cells[k]
			var frac := _cap_frac[k]
			var wants := PackedFloat64Array()
			wants.resize(cells.size())
			var total := 0.0
			var cr := 0.0
			var cg := 0.0
			var cb := 0.0
			for j in cells.size():
				var idx := cells[j]
				wants[j] = 0.0
				if _touch[idx] != _stamp:
					continue   # neither wet nor run into this step: nothing there
				var nd := _next_depth[idx]
				if nd <= 0.0005:
					continue
				var swallow := minf(nd, (1.25 + nd * 6.8) * _step_dt * frac[j])
				var want_l := swallow * cell_full_l
				wants[j] = want_l
				total += want_l
				cr += _next_r[idx] * want_l
				cg += _next_g[idx] * want_l
				cb += _next_b[idx] * want_l
			if total <= 0.0:
				continue
			var d_node = _open_drains[k]["node"]
			var mixed := Color(cr / total, cg / total, cb / total, 1.0)
			# One call takes at most the drain's capacity for a step. Each cell used to ask on its own, so
			# that cap never held a pool back: ask again for what is left, so it drains as fast as before.
			var taken := 0.0
			for _ask in 64:
				var got: float = d_node.accept_runoff(total - taken, mixed, _step_dt) if d_node.has_method("accept_runoff") else total - taken
				taken += got
				if got <= 0.0 or taken >= total * 0.999999:
					break
			if taken <= 0.0:
				continue
			var share := taken / total   # 1 unless the drain shuts or is asked for more than 64 steps' worth
			for j in cells.size():
				if wants[j] > 0.0:
					var idx := cells[j]
					_next_depth[idx] = _next_depth[idx] - wants[j] * share / cell_full_l
			_swallowed += taken
			water -= taken

	# Dries, wipes and keeps the cells this step touched, up to `budget`.
	func _keep(budget: int) -> void:
		var next_depth := _next_depth   # read only in here
		var next_r := _next_r
		var next_g := _next_g
		var next_b := _next_b
		var tree := get_tree()
		var has_wipers := not _wipers.is_empty()
		var fire := _check_fire and (_fire_all or not _fire_pts.is_empty())
		var soak := soaks * _step_dt
		var preserve := not Water.auto_dry and not has_wipers and not fire and soak == 0.0
		var dry_open := 0.004 * _step_dt
		var evap_l := 0.0
		var soaked_l := 0.0
		var wiped_l := 0.0
		var into_cloth := 0.0
		var n := _touched.size()
		var i := _cursor
		while i < n and budget > 0:
			var idx := _touched[i]
			i += 1
			budget -= 1
			var nd: float = next_depth[idx]
			# A still patch in a spreading puddle already has the right
			# pixels. Keep it in the next step, including its full depth.
			if preserve and nd > 0.0 and nd == _depth[idx] and next_r[idx] == _col_r[idx] \
					and next_g[idx] == _col_g[idx] and next_b[idx] == _col_b[idx]:
				_kept.append(idx)
				_mark[idx] = _list_id + 1
				_deepest = maxf(_deepest, nd)
				continue
			@warning_ignore("integer_division")
			var cz := idx / grid_n
			var cx := idx - cz * grid_n
			if nd <= 0.0 or (Water.auto_dry and nd <= 0.0005):
				if nd > 0.0:
					evap_l += nd * cell_full_l   # what is left is written down as dried
				if _depth[idx] > 0.0:
					_depth[idx] = 0.0
					_write_texel(cx, cz, 0.0, 0.0, 0.0, 0.0)
				continue
			var wiped_cell := false
			var cloth: Cloth
			var wx := 0.0
			var wz := 0.0
			if has_wipers or fire:
				var wp := _cell_to_world(cx, cz)
				wx = wp.x
				wz = wp.z
				if has_wipers and _wipe_box.has_point(Vector2(wx, wz)):
					for j in _wipers.size():
						var w_pt := _wipers[j]
						if Vector2(wx - w_pt.x, wz - w_pt.z).length_squared() < 0.17 * 0.17:
							wiped_cell = true
							cloth = _wipe_cloth[j]
							break
			var dry := ((2.2 + nd * 6.0) * _step_dt) if wiped_cell else (dry_open if _has_open else (0.044 + (0.022 if nd < 0.14 else 0.0)) * _step_dt)
			var actual_dry := minf(nd, dry) if wiped_cell or Water.auto_dry else 0.0
			if cloth:
				actual_dry = cloth.dampen(actual_dry * cell_full_l) / cell_full_l
				into_cloth += actual_dry * cell_full_l
			nd -= actual_dry
			if wiped_cell:
				if not cloth:
					wiped_l += actual_dry * cell_full_l
			else:
				evap_l += actual_dry * cell_full_l
			if soak > 0.0:
				# The film goes soonest: behind a jet that moves about, it is most of what there is to step.
				var gone := minf(nd, (nd + 0.3) * soak)
				soaked_l += gone * cell_full_l
				nd -= gone

			if nd > 0.0 and (nd > 0.002 or not Water.auto_dry):
				_depth[idx] = nd
				_col_r[idx] = next_r[idx]
				_col_g[idx] = next_g[idx]
				_col_b[idx] = next_b[idx]
				_write_texel(cx, cz, next_r[idx], next_g[idx], next_b[idx], nd)
				_kept.append(idx)
				_mark[idx] = _list_id + 1
				if nd > _deepest:
					_deepest = nd
				if fire and nd > 0.04 and _fire_near_cell(wx, wz):
					Fire.douse(tree, Vector3(wx, sheet_y + 0.02, wz), cell_m * 1.35, nd * cell_full_l)
			else:
				evap_l += nd * cell_full_l
				_depth[idx] = 0.0
				_write_texel(cx, cz, 0.0, 0.0, 0.0, 0.0)
		_cursor = i
		if evap_l > 0.0:
			WaterDrain.record_evaporation(evap_l)
		if wiped_l > 0.0:
			WaterDrain.record_wiped(wiped_l)
		if soaked_l > 0.0:
			WaterDrain.record_drain(WaterDrain.storm_at(global_position), soaked_l, colour, &"storm_runoff")
		water -= evap_l + wiped_l + into_cloth + soaked_l
		_wiped_l += wiped_l + into_cloth
		if _dirty_tex:
			set_process(true)
		if i >= n:
			_phase = 3

	# The end of a step: the new list of wet cells, its box and its litres, the waterfalls off its edges,
	# and whether it has come to rest.
	func _finish_step() -> void:
		var new_id := _list_id + 1
		# Cells poured on while the step was under way that it did not keep: they still hold their water.
		for idx in _late:
			if _mark[idx] != new_id and _depth[idx] > 0.0:
				_mark[idx] = new_id
				_kept.append(idx)
		_list_id = new_id
		var previous := _wet
		_wet = _kept
		_kept = previous
		var new_min_x := grid_n
		var new_max_x := -1
		var new_min_z := grid_n
		var new_max_z := -1
		var total_units := 0.0
		for idx in _wet:
			@warning_ignore("integer_division")
			var cz := idx / grid_n
			var cx := idx - cz * grid_n
			total_units += _depth[idx]
			new_min_x = mini(new_min_x, cx)
			new_max_x = maxi(new_max_x, cx)
			new_min_z = mini(new_min_z, cz)
			new_max_z = maxi(new_max_z, cz)
		_min_cx = new_min_x
		_max_cx = new_max_x
		_min_cz = new_min_z
		_max_cz = new_max_z
		water = total_units * cell_full_l
		_sync_quad_bounds()
		_phase = 0

		var count := 0
		for side in SIDES:
			if _cliff_l[side] > 0.0:
				_drop(count, _lip[side], _cliff_l[side], _tint[side], _step_dt)
				count += 1
		_stop_falls(count)
		if _wet.is_empty() or (Water.auto_dry and water <= 0.0005):
			_free_sheet()
			return

		# At rest: nothing ran anywhere, nothing was poured on, drained or wiped, no flame is near, every
		# neighbour has been looked at, and every cell dries at the same rate (so drying starts no flow).
		# Small exchanges below a settled film do not justify another full
		# simulation step. Keep the entire volume and resume on the next contact.
		var settled := _moved <= 0.0 or (not Water.auto_dry and not _has_open \
				and _deepest < 0.65 and _moved <= total_units * 0.035)
		var calm := not _added and soaks == 0.0 and settled and _swallowed <= 0.0 and _wiped_l <= 0.0 \
				and count == 0 and _bound_l.is_empty() and _probes_left > 0 \
				and (not Water.auto_dry or _has_open or _deepest < 0.14) and not _fire_near_water()
		_added = false
		_calm = _calm + _step_dt if calm else 0.0
		if _calm >= CALM_SECS:
			_asleep = true
			_sleep_accum = _step_accum   # the time since this step began is not yet dried for
			_step_accum = 0.0
			_wake_check = 0.0
			if not Water.auto_dry:
				if not _seen:
					set_process(false)
				Water._pool.rest(self)

	func needs_wake() -> bool:
		if _dirty_tex and not is_processing() and _is_seen():
			_seen = true
			set_process(true)
		if _refresh_drains():
			return true
		_gather_wipers()
		_gather_fire(get_tree())
		return _wipers_near_water() or _fire_near_water()

	func wake_spill() -> void:
		super()
		if _asleep:
			_wake()

	# Asleep: it only dries, every SLEEP_DRY seconds, and looks every step's time for what would wake it.
	func _sleep_tick(dt: float) -> void:
		_sleep_accum += dt
		_wake_check += dt
		if _wake_check >= step_interval:
			_wake_check = 0.0
			if needs_wake():
				_wake()
				return
		if Water.auto_dry and _sleep_accum >= SLEEP_DRY:
			_dry(_sleep_accum)
			_sleep_accum = 0.0

	func _wake() -> void:
		_asleep = false
		_calm = 0.0
		_step_accum = _sleep_accum   # the time since it last dried counts toward the next step
		_sleep_accum = 0.0

	# A sleeping sheet's drying: each cell loses what the step would have taken over `elapsed` seconds.
	func _dry(elapsed: float) -> void:
		var evap_l := 0.0
		var kept := PackedInt32Array()
		var total_units := 0.0
		var new_min_x := grid_n
		var new_max_x := -1
		var new_min_z := grid_n
		var new_max_z := -1
		for idx in _wet:
			@warning_ignore("integer_division")
			var cz := idx / grid_n
			var cx := idx - cz * grid_n
			var nd := _depth[idx]
			var dry := (0.004 if _has_open else (0.044 + (0.022 if nd < 0.14 else 0.0))) * elapsed
			var actual_dry := minf(nd, dry)
			nd -= actual_dry
			evap_l += actual_dry * cell_full_l
			if nd > 0.002:
				_depth[idx] = nd
				_write_texel(cx, cz, _col_r[idx], _col_g[idx], _col_b[idx], nd)
				kept.append(idx)
				total_units += nd
				new_min_x = mini(new_min_x, cx)
				new_max_x = maxi(new_max_x, cx)
				new_min_z = mini(new_min_z, cz)
				new_max_z = maxi(new_max_z, cz)
			else:
				evap_l += nd * cell_full_l
				_depth[idx] = 0.0
				_mark[idx] = -1
				_write_texel(cx, cz, 0.0, 0.0, 0.0, 0.0)
		if evap_l > 0.0:
			WaterDrain.record_evaporation(evap_l)
		_wet = kept
		_min_cx = new_min_x
		_max_cx = new_max_x
		_min_cz = new_min_z
		_max_cz = new_max_z
		water = total_units * cell_full_l
		_dirty_tex = true
		set_process(true)
		_seen = _is_seen()
		_sync_quad_bounds()
		if water <= 0.0005 or _wet.is_empty():
			_free_sheet()
