// Hand-painted Simpsons cel poured-concrete garage slab (godot/shaders/concrete_slab.gdshader).
// Replaces any two-tone checkerboard grid with a monolithic trowelled concrete slab featuring:
// - 3-step cel-quantized trowelled concrete mottling and subtle aggregate flecks
// - Crisp saw-cut control/expansion joint grooves (x = 2.80 m, y = 2.92 m) with subtle bevel lip
// - Brushed concrete doorway weather-seal apron along the roll-up garage door (y = 0..0.14 m)
// - Pitched drainage sump collar and radial screed lines leading into the cast-iron floor drain
// - Lived-in garage storytelling: twin station-wagon tire wear lanes and an engine-oil drip spot
shader_type spatial;
render_mode cull_back, specular_disabled;
#include "res://shaders/dice.gdshaderinc"

uniform vec3 base_colour : source_color = vec3(0.698, 0.682, 0.643);   // #B2AEA4 warm poured concrete
uniform vec3 joint_colour : source_color = vec3(0.455, 0.443, 0.412);  // #747169 saw-cut groove
uniform vec3 apron_colour : source_color = vec3(0.596, 0.580, 0.545);  // #98948B doorway weather apron
uniform vec3 tint : source_color = vec3(1.0);                          // House._paint room lighting & time-of-day
uniform vec2 room_size = vec2(5.60, 5.84);
uniform vec2 joint_xy = vec2(2.80, 2.92);
uniform vec2 drain_xy = vec2(3.95, 2.15);
uniform vec2 car_center = vec2(2.30, 2.75);

varying vec2 slab_xy;

// The corners ask dice(). A hash with larger numbers gave one corner two values, by rounding, and the
// trowel marks broke off along straight lines there.
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(dice(i).x, dice(i + vec2(1.0, 0.0)).x, u.x),
		mix(dice(i + vec2(0.0, 1.0)).x, dice(i + vec2(1.0, 1.0)).x, u.x),
		u.y
	);
}

float fbm2(vec2 p) {
	return 0.64 * vnoise(p) + 0.36 * vnoise(p * 2.13 + vec2(5.7, 3.1));
}

// Chips in the concrete. x: dark ones, in 35 of 100 cells. y: pale ones, in 21. Each lies anywhere in its cell. The
// cells are twice as tall as wide and every column of them starts at a height of its own, so only the two nearest
// columns are asked. Thresholds of smooth noise put the chips on the corners of the cells, in rows, and the rows
// came back every metre.
vec2 flecks(vec2 p) {
	vec2 found = vec2(0.0);
	for (int i = 0; i < 2; i++) {
		float column = floor(p.x - 0.5) + float(i);
		float y = p.y * 0.5 + fract(column * column * 0.618);
		vec3 own = dice(vec2(column, floor(y)));
		if (own.z < 0.56) {
			vec2 kind = own.z < 0.35 ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
			float size = own.z < 0.35 ? 0.16 + 0.69 * own.z : 0.18 + 1.24 * (own.z - 0.35);
			vec2 off = vec2(p.x - column - own.x, 2.0 * fract(y) - mix(size, 2.0 - size, own.y));
			off = vec2(off.x + off.y * (own.x - 0.5), off.y * 1.15);
			found = max(found, kind * (1.0 - smoothstep(size - 0.06, size, length(off))));
		}
	}
	return found;
}

void vertex() {
	slab_xy = vec2(VERTEX.x, -VERTEX.z);
}

void fragment() {
	vec2 p = slab_xy;
	vec3 col = base_colour;

	// 1. Subtle 3-band cel-stepped trowelled concrete swirl (classic Simpsons flat-cel background feel):
	// At this offset no corner in the garage draws a number so near 0 or 1 that rounding could flip it.
	float swirl = fbm2(p * 0.92 + vec2(32.4, 27.7));
	float cel_band = (swirl < 0.37) ? -0.026 : ((swirl > 0.65) ? 0.022 : 0.0);
	col *= (1.0 + cel_band);

	// Sparse subtle cel aggregate / trowel flecks (softly anti-aliased so they never shimmer at distance):
	vec2 fleck = flecks(p * 9.0);
	col *= 1.0 - 0.038 * fleck.x + 0.030 * fleck.y;

	// 2. Perimeter wall-curing border & workbench foot-traffic scuff zone:
	float wall_d = min(min(p.x, room_size.x - p.x), room_size.y - p.y);
	float border = 1.0 - smoothstep(0.05, 0.14, wall_d);
	col *= (1.0 - 0.045 * border);

	float bench_scuff = exp(-pow((p.x - 4.58) / 0.38, 2.0) - pow((p.y - 3.10) / 0.95, 2.0));
	col *= (1.0 - 0.035 * bench_scuff);

	// 3. Twin rubber tire-track wear lanes rolling in from the south garage door under Marge's station wagon:
	float in_lane_y = smoothstep(0.06, 0.35, p.y) * (1.0 - smoothstep(4.25, 4.75, p.y));
	float tire_l = exp(-pow((p.x - (car_center.x - 0.74)) / 0.125, 2.0));
	float tire_r = exp(-pow((p.x - (car_center.x + 0.74)) / 0.125, 2.0));
	float tracks = clamp(tire_l + tire_r, 0.0, 1.0) * in_lane_y;
	float tread = 0.75 + 0.25 * smoothstep(0.2, 0.8, 0.5 + 0.5 * sin(p.y * 58.0));
	col = mix(col, col * 0.925, tracks * tread);

	// 4. Classic cartoon 2-step cel engine-oil drip spot under Marge's engine bay:
	// Only near the spot: its wobbly edge is never more than 0.07 past 0.205, so beyond 0.28 both are 0 anyway.
	vec2 oil_uv = (p - vec2(car_center.x + 0.03, 3.86)) * vec2(1.0, 0.78);
	float oil_outer = 0.0;
	float oil_inner = 0.0;
	if (length(oil_uv) < 0.28) {
		float oil_a = atan(oil_uv.y, oil_uv.x);
		float oil_wob = 0.045 * sin(oil_a * 5.0 + 1.2) + 0.025 * cos(oil_a * 3.0);
		float oil_r = length(oil_uv) + oil_wob;
		oil_outer = 1.0 - smoothstep(0.185, 0.205, oil_r);
		oil_inner = 1.0 - smoothstep(0.105, 0.122, oil_r);
	}
	float drop2 = 1.0 - smoothstep(0.052, 0.064, length(p - vec2(car_center.x - 0.14, 3.42)));
	col = mix(col, vec3(0.40, 0.38, 0.35), clamp(oil_outer * 0.65 + drop2 * 0.55, 0.0, 0.75));
	col = mix(col, vec3(0.24, 0.22, 0.21), oil_inner * 0.78);

	// 5. Pitched concrete sump apron & 4 subtle radial screed creases converging into the floor drain:
	vec2 dp = p - drain_xy;
	float dr = length(dp);
	float sump_collar = (1.0 - smoothstep(0.12, 0.25, dr));
	col = mix(col, joint_colour * 1.12, sump_collar * 0.55);
	if (dr > 0.11 && dr < 1.35) {
		vec2 dn = dp / max(dr, 0.001);
		float diag = min(abs(dn.x - dn.y), abs(dn.x + dn.y)) * dr;
		float screed = (1.0 - smoothstep(0.003, 0.009, diag)) * (1.0 - smoothstep(0.75, 1.35, dr));
		col = mix(col, joint_colour * 1.22, screed * 0.36);
	}

	// 6. Brushed south doorway weather-seal threshold apron (y = 0..0.14 m). Past y = 0.15 the apron and
	// its seam are exactly 0, so the rest of the floor skips this (the slab fills the screen in the garage).
	float in_apron = 1.0 - smoothstep(0.136, 0.144, p.y);
	if (p.y < 0.15) {
		vec3 apr = apron_colour * (0.98 + 0.03 * sin(p.x * 42.0));
		float seal_line = 1.0 - smoothstep(0.006, 0.015, abs(p.y - 0.045));
		apr = mix(apr, joint_colour * 0.86, seal_line * 0.55);
		float apron_seam = 1.0 - smoothstep(0.004, 0.010, abs(p.y - 0.14));
		col = mix(col, apr, in_apron);
		col = mix(col, joint_colour, apron_seam * 0.82);
	}

	// 7. Crisp 14 mm saw-cut expansion/control joints (x = 2.80 m, y = 2.92 m) outside the south apron:
	// Groove and lip are exactly 0 more than 19 mm from a joint: only a thin cross of the floor needs them.
	float dx = abs(p.x - joint_xy.x);
	float dy = abs(p.y - joint_xy.y);
	if (min(dx, dy) < 0.02) {
		float j_groove = max(1.0 - smoothstep(0.0055, 0.0085, dx), 1.0 - smoothstep(0.0055, 0.0085, dy)) * (1.0 - in_apron);
		float j_lip = max(
			smoothstep(0.007, 0.010, p.x - joint_xy.x) * (1.0 - smoothstep(0.012, 0.019, p.x - joint_xy.x)),
			smoothstep(0.007, 0.010, p.y - joint_xy.y) * (1.0 - smoothstep(0.012, 0.019, p.y - joint_xy.y))
		) * (1.0 - in_apron) * (1.0 - j_groove);
		col = col * (1.0 + 0.045 * j_lip);
		col = mix(col, joint_colour, j_groove * 0.92);
	}

	ALBEDO = col * tint;
	ROUGHNESS = 1.0;
}
