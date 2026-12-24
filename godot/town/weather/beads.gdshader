// Rain on the shop windows: round beads that sit still and a few that run down.
// A second pass over the town's one window paint, hung there only while it rains (landscape.gd).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/film_clock.gdshaderinc"
#include "res://shaders/rain_cover.gdshaderinc"
#include "res://town/terrain/ground.gdshaderinc"
#include "res://town/weather/weathering.gdshaderinc"

varying vec3 world;
varying vec3 facing;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float near = 1.0 - smoothstep(6.0, 11.0, distance(CAMERA_POSITION_WORLD, world));
	if (near <= 0.0 || abs(facing.y) > 0.4) { discard; }
	vec2 wall = vec2(abs(facing.x) > abs(facing.z) ? world.z : world.x, world.y);
	float shine = 0.0;
	for (int i = 0; i < 2; i++) {
		bool runs = i == 1;
		vec2 p = wall * (runs ? vec2(7.0, 1.3) : vec2(21.0, 19.0));
		// Every column starts at a height of its own, or the beads would stand in level rows.
		vec3 column = dice(vec2(floor(p.x), 5.0 + float(i)));
		p.y += column.x + (runs ? film_seconds() * (0.16 + 0.12 * column.y) + column.z * 9.0 : 0.0);
		vec2 cell = floor(p) + float(i) * 500.0;
		vec3 own = dice(cell);
		if (own.z > (runs ? 0.16 : 0.42) * (0.4 + rain)) { continue; }
		// Anywhere in its cell that has room for the whole of it, and for a runner's tail above it.
		float size = runs ? 0.10 : 0.08 + 0.16 * dice(cell + 900.0).x;
		vec2 low = runs ? vec2(0.12, 0.04) : vec2(size);
		vec2 high = runs ? vec2(0.88, 0.36) : vec2(1.0 - size);
		vec2 d = fract(p) - mix(low, high, own.xy);
		d *= runs ? vec2(1.0, 5.4) : vec2(1.0, 1.1);
		float bead = 1.0 - smoothstep(size * 0.8, size, length(d));
		// A light from above leaves a bright crescent at the foot of a drop.
		float crescent = bead * smoothstep(size * 0.7, size * 0.85, length(d - vec2(-0.2, 0.35) * size));
		float tail = runs ? (1.0 - smoothstep(0.02, 0.035, abs(d.x))) * step(0.0, d.y) * (1.0 - smoothstep(0.5, 3.4, d.y)) * 0.4 : 0.0;
		shine = max(shine, max(max(bead * 0.34, crescent), tail));
	}
	shine *= near * min(1.0, wet * 1.5);
	if (shine < 0.01 || in_rain_shadow(world + facing * 0.35)) { discard; }
	ALBEDO = sky_low * 1.5 + 0.12;
	ALPHA = shine * 0.8;
}
