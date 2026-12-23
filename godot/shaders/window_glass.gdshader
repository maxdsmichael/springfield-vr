// Universal Simpsons cartoon window glass + scalable 3D Stereoscopic Interior Mapping LOD.
//
// Up close (indoors or peering in from < fade_start metres outdoors):
//   - Completely see-through glass with signature Simpsons diagonal black-ink + white-glint cartoon streaks,
//     a subtle sash-edge glass bevel, and a light grazing-angle Fresnel sheen so every window clearly reads
//     as physical glass at a well-defined stereo depth plane.
//
// At street / neighbouring-house distance (> fade_end metres outdoors, or steep sidewalk grazing angles):
//   - Smoothly cross-fades into a single-quad 3D Stereoscopic Interior-Mapped virtual room (ray-intersected
//     per eye using INV_VIEW_MATRIX[3].xyz for real binocular stereo parallax), complete with room walls,
//     floor, ceiling, skirting board, up to 4 auto-extracted hero furniture blocks, crisp #1A1010 cartoon
//     edge ink lines, and live room light / TV glow / day-night sync via `tint`.
//
// Match RoomView.GAME_TIERS. The glass finishes fading before the room behind it is culled.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);          // the room's light, auto-updated by House._paint()
// The light on each side and what it does to the glass, set by House._paint() when the time of day or the room's
// light changes (House.window_light), never per frame. The sheen and glints catch the light on the side you look
// from, so they never glow in the dark. Once the room's lamps light it brighter than outdoors, its glass glows with
// their warm light seen from outside, and mirrors the lit room faintly seen from inside. Alpha is how much; 0 by day.
uniform vec4 outdoor : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 glow : source_color = vec4(1.0, 0.86, 0.5, 0.0);
uniform vec4 mirror : source_color = vec4(0.0, 0.0, 0.0, 0.0);
// A TV that is on in the room behind (RoomView.set_live): the plane of its screen, its facing in xyz and how far
// along that facing it stands in w. Zero when there is none, or this window is behind the screen. From in front of
// the screen the real room is drawn behind the glass at any distance, so the glass does not fade to its painted
// room with distance there; seen at a slant or from below a high sill it still does, as RoomView still culls then.
uniform vec4 screen_plane = vec4(0.0);
const float GLOW_NEAR = 0.35;   // how much of the glow lies over the real room drawn close up: it stays readable
uniform vec2 pane_size = vec2(1.4, 1.2);                              // physical width, height in metres
uniform vec3 pane_center = vec3(0.0);                                 // world centre of the window opening
uniform vec3 pane_outward = vec3(0.0, 0.0, 1.0);                      // unit normal pointing OUT of the indoor room
uniform float draw_streaks = 1.0;                                     // 0.0 if a game prop already supplies glass_whiteline
uniform bool smoked_glass = false;
uniform bool sash_glints = false;
uniform float streak_seed = 0.0;                                      // subtle per-window hand-drawn variation
uniform float has_interior = 0.0;                                     // 1.0 when backed by a 3D room box
uniform bool street = false;
uniform vec4 dull = vec4(0.0);                                        // in the town: the sky under heavy cloud, and how far it has shut
uniform float fade_start = 5.0;
uniform float fade_end = 6.6;
uniform float graze_start = 3.8;
uniform float high_start = 0.9;

uniform vec3 room_min = vec3(-2.0, 0.0, -4.0);
uniform vec3 room_max = vec3(2.0, 2.44, 0.0);
uniform float skirting_h = 0.10;
uniform vec3 wall_col : source_color = vec3(0.91, 0.56, 0.69);
uniform vec3 skirt_col : source_color = vec3(0.79, 0.42, 0.58);
uniform vec3 floor_col : source_color = vec3(0.18, 0.55, 0.45);
uniform vec3 ceil_col : source_color = vec3(0.95, 0.73, 0.80);

uniform int furn_count = 0;
uniform vec3 furn_min[4];
uniform vec3 furn_max[4];
uniform vec3 furn_col[4];

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec2 v_local_xy;
varying flat vec2 v_jitter;
varying flat float out_side;
varying float v_live;   // 0..1: how far in front of a live TV's screen the eye is (screen_plane), the same all over the pane

float seg_sdf(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
	vec2 q = pa - ba * h;
	return dot(q, q);
}

float second_min3(vec3 v) {
	return min(max(v.x, v.y), max(min(v.x, v.y), v.z));
}

// Evaluates Simpsons-style diagonal ~42-degree cartoon glass streaks in physical metres:
// each streak is a crisp white cartoon ribbon wrapped all round by a #1A1010 black cartoon ink outline,
// matching the kitchen / Maggie's room window panes pixel-for-pixel.
// Returns vec2(fill_white_mask, border_ink_mask).
vec2 eval_streaks(vec2 p, vec2 sz, float cam_dist) {
	vec2 dir = normalize(vec2(1.0, 0.88));       // classic ~41.5 deg cel-animation glass slash
	vec2 perp = vec2(-dir.y, dir.x);
	float unit = clamp(min(sz.x, sz.y), 0.32, 1.35);
	// Slight distance widening prevents sub-pixel shimmer on Quest 3 from across the yard.
	float core_r = 0.0046 + clamp(cam_dist * 0.00065, 0.0, 0.0065);
	float ink_t  = 0.0034 + clamp(cam_dist * 0.00055, 0.0, 0.0050);
	float aa     = 0.0018 + clamp(cam_dist * 0.00040, 0.0, 0.0032);
	vec2 jitter = v_jitter * unit;

	float d = 1e5;
	if (sz.x >= 1.10) {
		// Twin-sash / wide window layout (left-pane pair + right-pane double-slash + lower-right accent).
		vec2 c0 = vec2(-sz.x * 0.27,  sz.y * 0.21) + jitter;
		vec2 c1 = vec2(-sz.x * 0.20, -sz.y * 0.20) - jitter * 0.7;
		vec2 c2 = vec2( sz.x * 0.17,  sz.y * 0.16) + jitter * 0.8;
		vec2 c3 = c2 - perp * (0.070 * unit) + dir * (0.025 * unit);
		vec2 c4 = vec2( sz.x * 0.24, -sz.y * 0.21) - jitter * 0.6;

		float l0 = 0.145 * unit;
		float l1 = 0.175 * unit;
		float l2 = 0.225 * unit;
		float l3 = 0.145 * unit;
		float l4 = 0.120 * unit;

		d = min(d, seg_sdf(p, c0 - dir * l0, c0 + dir * l0));
		d = min(d, seg_sdf(p, c1 - dir * l1, c1 + dir * l1));
		d = min(d, seg_sdf(p, c2 - dir * l2, c2 + dir * l2));
		d = min(d, seg_sdf(p, c3 - dir * l3, c3 + dir * l3));
		d = min(d, seg_sdf(p, c4 - dir * l4, c4 + dir * l4));
	} else {
		// Single-pane / narrow window or glazed patio door layout.
		vec2 c0 = vec2(-sz.x * 0.21,  sz.y * 0.22) + jitter * 0.5;
		vec2 c1 = vec2( sz.x * 0.12,  sz.y * 0.17) - jitter * 0.4;
		vec2 c2 = c1 - perp * (0.068 * unit) + dir * (0.02 * unit);
		vec2 c3 = vec2(-sz.x * 0.13, -sz.y * 0.21) + jitter * 0.3;

		float l0 = 0.125 * unit;
		float l1 = 0.185 * unit;
		float l2 = 0.125 * unit;
		float l3 = 0.155 * unit;

		d = min(d, seg_sdf(p, c0 - dir * l0, c0 + dir * l0));
		d = min(d, seg_sdf(p, c1 - dir * l1, c1 + dir * l1));
		d = min(d, seg_sdf(p, c2 - dir * l2, c2 + dir * l2));
		d = min(d, seg_sdf(p, c3 - dir * l3, c3 + dir * l3));
	}

	// One square root for the nearest of the four or five strokes.
	d = sqrt(d);
	// Keep streaks cleanly inset from the outer window trim.
	vec2 border = sz * 0.5 - abs(p);
	float inside = smoothstep(0.02, 0.055, min(border.x, border.y));
	float outer_m = (1.0 - smoothstep(core_r + ink_t - aa, core_r + ink_t + aa, d)) * inside;
	float white_m = (1.0 - smoothstep(core_r - aa, core_r + aa, d)) * inside;
	float ink_m = clamp(outer_m - white_m, 0.0, 1.0);
	return vec2(white_m, ink_m);
}

// Ray-traces a 3D stereoscopic cel-shaded virtual room behind the glass pane.
vec3 trace_interior(vec3 ro_glass, vec3 rd, float cam_dist) {
	vec3 ink_col = vec3(0.102, 0.063, 0.063);
	vec3 margin = vec3(0.015);
	vec3 rmin = min(room_min, room_max - vec3(0.2));
	vec3 rmax = max(room_max, rmin + vec3(0.2));
	vec3 ro = clamp(ro_glass - pane_outward * 0.08, rmin + margin, rmax - margin);

	vec3 safe_rd = vec3(
		abs(rd.x) < 1e-4 ? (rd.x >= 0.0 ? 1e-4 : -1e-4) : rd.x,
		abs(rd.y) < 1e-4 ? (rd.y >= 0.0 ? 1e-4 : -1e-4) : rd.y,
		abs(rd.z) < 1e-4 ? (rd.z >= 0.0 ? 1e-4 : -1e-4) : rd.z
	);
	vec3 inv_rd = 1.0 / safe_rd;

	vec3 t0 = (rmin - ro) * inv_rd;
	vec3 t1 = (rmax - ro) * inv_rd;
	vec3 tmax = max(t0, t1);
	float best_t = min(min(tmax.x, tmax.y), tmax.z);

	vec3 hp = ro + safe_rd * best_t;
	vec3 base_col = wall_col;
	float line_w = 0.014 + clamp((cam_dist + best_t) * 0.0016, 0.0, 0.022);
	float edge_ink = 0.0;

	if (best_t >= tmax.y - 1e-4) {
		base_col = safe_rd.y < 0.0 ? floor_col * 0.94 : ceil_col;
	} else {
		bool x_wall = best_t >= tmax.x - 1e-4;
		float wall_shade = x_wall ? 0.94 : 1.0;
		float skirt_top = rmin.y + skirting_h;
		base_col = (hp.y < skirt_top ? skirt_col : wall_col) * wall_shade;
		float d_skirt = abs(hp.y - skirt_top);
		edge_ink = max(edge_ink, 1.0 - smoothstep(line_w * 0.55, line_w * 1.15, d_skirt));
	}

	vec3 d_room = min(abs(hp - rmin), abs(rmax - hp));
	float room_corner_d = second_min3(d_room);
	edge_ink = max(edge_ink, 1.0 - smoothstep(line_w * 0.65, line_w * 1.35, room_corner_d));

	// Intersect up to 4 auto-extracted hero furniture silhouette boxes inside the room.
	for (int k = 0; k < 4; k++) {
		if (k >= furn_count) {
			break;
		}
		vec3 f0 = (furn_min[k] - ro) * inv_rd;
		vec3 f1 = (furn_max[k] - ro) * inv_rd;
		vec3 fmin_t = min(f0, f1);
		vec3 fmax_t = max(f0, f1);
		float t_enter = max(max(fmin_t.x, fmin_t.y), fmin_t.z);
		float t_exit_f = min(min(fmax_t.x, fmax_t.y), fmax_t.z);
		if (t_exit_f > max(t_enter, 0.08) && t_enter < best_t) {
			best_t = max(t_enter, 0.08);
			vec3 fhp = ro + safe_rd * best_t;
			vec3 fd = min(abs(fhp - furn_min[k]), abs(furn_max[k] - fhp));
			float face_shade = (fd.y <= min(fd.x, fd.z) + 1e-3) ? 1.04 : (fd.x <= fd.z ? 0.91 : 0.98);
			base_col = furn_col[k] * face_shade;
			float f_edge_d = second_min3(fd);
			edge_ink = 1.0 - smoothstep(line_w * 0.60, line_w * 1.25, f_edge_d);
		}
	}

	// Subtle interior depth falloff so deep rooms read receding behind the glass.
	float depth_dim = mix(1.0, 0.84, clamp(best_t / 6.5, 0.0, 1.0));
	vec3 lit_room = clamp(base_col * depth_dim * tint.rgb, vec3(0.0), vec3(1.15));
	return mix(lit_room, ink_col, clamp(edge_ink, 0.0, 1.0));
}

// Lays a colour `c` with coverage `ca` over what is there (col with coverage a).
void over(inout vec3 col, inout float a, vec3 c, float ca) {
	// Keep intermediate layers premultiplied. Only divide at the end.
	col = mix(col, c, ca);
	a = ca + a * (1.0 - ca);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	v_local_xy = VERTEX.xy;
	v_jitter = vec2(sin(streak_seed * 7.13), cos(streak_seed * 5.71)) * 0.025;
	out_side = dot(INV_VIEW_MATRIX[3].xyz - pane_center, pane_outward);
	// Worked out here, four times a pane, not for every pixel: it only depends on where the eye is. It eases in
	// over the first 0.4 m in front of the screen; RoomView draws the room from just in front of it (> 0 m).
	float facing = dot(INV_VIEW_MATRIX[3].xyz, screen_plane.xyz) - screen_plane.w;
	v_live = dot(screen_plane.xyz, screen_plane.xyz) > 0.5 ? smoothstep(0.0, 0.4, facing) : 0.0;
}

uniform float lift = 0.0;

void fragment() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 to_frag = v_world_pos - cam;
	float cam_dist = length(to_frag);
	vec3 rd = to_frag / max(cam_dist, 1e-4);

	float cos_inc = abs(dot(rd, v_world_normal));

	float interior_a = 0.0;
	if (has_interior > 0.5 && out_side > 0.04) {
		float dist_fade = smoothstep(fade_start, fade_end, cam_dist) * (1.0 - v_live);
		// Steep sidewalk grazing angles (> 3.8 m away) and high 2nd-storey windows viewed from ground level transition smoothly.
		float graze_fade = smoothstep(graze_start, graze_start + 1.1, cam_dist) * (1.0 - smoothstep(0.16, 0.28, cos_inc));
		float sill_y = pane_center.y - pane_size.y * 0.5;
		float high_fade = smoothstep(high_start, high_start + 0.46, sill_y - cam.y);
		interior_a = clamp(max(max(dist_fade, graze_fade), high_fade), 0.0, 1.0);
	}

	// The light on the side you look from: outdoors from outside. From inside the glass catches light from both
	// sides, so the brighter of the room's and outdoors': white by day even with the room's lights off (a glint
	// darker than the sky behind it reads as a smudge), the room's lamps at night, moonlight in a dark room.
	vec3 inside_light = max(tint.rgb, outdoor.rgb);
	vec3 near_light = out_side > 0.0 ? outdoor.rgb : inside_light;

	// Subtle cool-glass tint + sash perimeter depth vignette + grazing Fresnel sheen, in that light.
	vec2 border = pane_size * 0.5 - abs(v_local_xy);
	float sash_rim = 1.0 - smoothstep(0.0, 0.045, min(border.x, border.y));
	float grazing = clamp(1.0 - cos_inc, 0.0, 1.0);
	float fresnel = grazing * grazing * grazing;
	vec3 glass_sheen_col = mix(vec3(0.84, 0.93, 1.0), vec3(0.96, 0.99, 1.0), fresnel) * near_light;
	float glass_a = clamp(0.045 + sash_rim * 0.075 + fresnel * 0.14, 0.0, 0.30);
	// A cool patch of sky in daylight from the street. Stay clear up
	// close, looking out, and wherever a live screen needs to be legible.
	float daylight = smoothstep(0.30, 0.88, outdoor.g);
	float reflection = out_side > 0.0 ? daylight * smoothstep(1.6, 5.6, cam_dist) * (1.0 - v_live) : 0.0;
	// The horizon lines up across the sashes and moves with the eye.
	// Outdoor light turns amber as the sun drops. Keep indoor light
	// visible through the cooler upper part of the reflection.
	float height = smoothstep(-0.12, 0.58, rd.y);
	float sunset = smoothstep(0.045, 0.28, outdoor.r - outdoor.b);
	vec3 sky = mix(vec3(0.43, 0.80, 0.89), vec3(0.12, 0.51, 0.70), height);
	sky = mix(sky, mix(vec3(1.0, 0.76, 0.65), vec3(0.44, 0.40, 0.72), height), sunset);
	if (smoked_glass) {
		sky = mix(vec3(0.040, 0.25, 0.34), vec3(0.009, 0.055, 0.088), height);
		sky = mix(sky, mix(vec3(0.49, 0.26, 0.19), vec3(0.081, 0.047, 0.15), height), sunset);
	}
	// On a dark day the glass goes dark with the street, like the glass next door (glazing.gdshader).
	float gloom = street && out_side > 0.0 ? dull.a : 0.0;
	glass_sheen_col = mix(glass_sheen_col, mix(sky, dull.rgb, gloom) * outdoor.rgb, reflection);
	// A single layer of glass across each face of a bay. Keep a clear
	// view from the path and let the sky show more from across the road.
	float shaded = mix(0.115, 0.38, smoothstep(4.5, 11.0, cam_dist));
	float reflective_alpha = street ? shaded : 0.82;
	glass_a = mix(glass_a, reflective_alpha, reflection);

	// Layers from the back: the virtual room far off, then the glow or mirror, then the sheen.
	vec3 col = vec3(0.0);
	float alpha = 0.0;
	if (interior_a > 0.002) {
		col = trace_interior(v_world_pos, rd, cam_dist) * (1.0 - 0.72 * gloom);
		alpha = interior_a;
	}
	vec3 background = col;
	col *= alpha;
	// The glow lies fully over the painted room far off, but only lightly over the real room drawn close up (or far
	// off behind a live TV), so its ink and colours still read through it. A pane with no painted room (the back
	// door's porthole) goes by distance alone: past fade_end the room behind it isn't drawn either, and the glow
	// stands in for it.
	float stand_in = has_interior > 0.5 ? interior_a : smoothstep(fade_start, fade_end, cam_dist) * (1.0 - v_live);
	vec4 lamp_or_mirror = out_side > 0.0 ? vec4(glow.rgb, glow.a * mix(GLOW_NEAR, 1.0, stand_in)) : mirror;
	over(col, alpha, lamp_or_mirror.rgb, lamp_or_mirror.a);
	// The sheen lies gently over the virtual room as interior_a approaches 1.0.
	over(col, alpha, glass_sheen_col, mix(glass_a, min(glass_a * 0.55, 0.22), interior_a * (1.0 - reflection)));

	float streak_w = clamp(max(draw_streaks, interior_a), 0.0, 1.0);
	if (sash_glints) { streak_w = .47; }
	if (streak_w > 0.01 && (!smoked_glass || sash_glints)) {
		// Mirror X when viewed from the indoor side so cel-animation streaks always slash bottom-left to top-right (/).
		vec2 streak_p = vec2(out_side < 0.0 ? -v_local_xy.x : v_local_xy.x, v_local_xy.y);
		vec2 sm = eval_streaks(streak_p, pane_size, cam_dist);
		if (sash_glints && lift > .0) {
			// The upper light is fixed. Its lower neighbour slides behind
			// it, carrying the glint on that half up with the handle.
			vec2 lower = streak_p - vec2(.0, lift);
			sm *= step(.0, streak_p.y);
			if (lower.y < .0) {
				sm = max(sm, eval_streaks(lower, pane_size, cam_dist));
			}
		}
		sm *= streak_w;
		// A glint is light caught, so it is no brighter than the light: moonlight on a dark window, but pale
		// over a window glowing from inside.
		vec3 glint_light = out_side > 0.0 ? mix(outdoor.rgb, vec3(1.0), clamp(glow.a * 1.5, 0.0, 1.0)) : inside_light;
		vec3 fill_col = vec3(0.96, 0.99, 1.0) * glint_light * (1.0 - 0.55 * gloom);
		vec3 ink_col = vec3(0.102, 0.063, 0.063);
		if (sm.x > 0.002) {
			over(col, alpha, fill_col, sm.x * 0.90);
		}
		if (sm.y > 0.002) {
			over(col, alpha, ink_col, sm.y * 0.94);
		}
	}

	// Keep the distant room behind an open sash. No streak or reflection
	// may bridge the opening, even where the room has faded out.
	bool open = v_local_xy.y + pane_size.y * 0.5 < lift;
	ALBEDO = open ? background : col / max(alpha, 1e-4);
	ALPHA = open ? interior_a : clamp(alpha, 0.0, 1.0);
}
