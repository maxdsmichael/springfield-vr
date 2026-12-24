// A drop strikes hard ground: a little crown for a tenth of a second and three beads thrown up.
// One draw. Each copy keeps finding a new spot in a square round the eye, on whatever ground is there.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/film_clock.gdshaderinc"
#include "res://shaders/rain_cover.gdshaderinc"
#include "res://town/terrain/ground.gdshaderinc"
#include "res://town/weather/weathering.gdshaderinc"

uniform vec2 streets[16];
uniform int street_count = 0;
varying flat float age;
varying flat float kind;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	float clock = film_seconds() * (1.7 + seed.w) + seed.z * 9.0;
	float turn = floor(clock);
	age = fract(clock);
	kind = seed.y;
	const float SPAN = 15.0;
	vec3 focus = MODEL_MATRIX[3].xyz;
	vec2 spot = vec2(hash_cell(vec2(turn, seed.x * 91.0)), hash_cell(vec2(seed.y * 57.0, turn + 3.0)));
	vec2 xz = mod(spot * SPAN - focus.xz, SPAN) - SPAN * 0.5 + focus.xz;
	float sunk = 0.0;
	float hard = 0.0;    // turf swallows a drop, so only streets and walks splash
	for (int i = 0; i < street_count; i++) {
		vec2 d = abs(xz - streets[i]);
		if (min(d.x, d.y) < 3.5) { sunk = 0.10; }
		if (min(d.x, d.y) < 6.1) { hard = 1.0; }
	}
	// Near 742 the street has no pan and lies level with the walk.
	if (xz.x > -4.0 && xz.x < 20.0 && xz.y > 13.0 && xz.y < 20.5) { sunk = 0.0; }
	vec3 p = vec3(xz.x, -0.34 + ground_under(xz) - sunk + 0.006, xz.y);
	float dist = distance(p, focus);
	float size = (0.030 + 0.055 * seed.w * seed.w) * (0.6 + 0.6 * rain) * smoothstep(1.0, 0.72, dist / (SPAN * 0.5)) * hard;
	// Beside a low camera a crown a few centimetres wide is a flat disc as big as a plate.
	size *= smoothstep(0.7, 2.0, distance(CAMERA_POSITION_WORLD, p));
	if (in_rain_shadow(p + vec3(0.0, 0.1, 0.0)) || seed.z > rain * 1.05) { size = 0.0; }
	vec2 to_eye = normalize(CAMERA_POSITION_WORLD.xz - xz + vec2(0.0001));
	vec3 right = vec3(to_eye.y, 0.0, -to_eye.x);
	VERTEX = p - focus + (right * VERTEX.x * 2.2 + vec3(0.0, VERTEX.y + 0.5, 0.0)) * size * 1.5;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float grow = sqrt(min(age * 3.0, 1.0));
	// The crown: a bowl with points on its rim, shrinking back into the ground.
	float live = 1.0 - smoothstep(0.16, 0.42, age);
	float wide = 0.16 + 0.42 * grow;
	float rim = (0.10 + 0.42 * live * grow) * (0.45 + 0.55 * abs(cos(p.x / wide * 3.4)));
	float bowl = step(abs(p.x), wide * (0.7 + 0.5 * p.y)) * step(p.y, rim);
	bowl *= step(0.02, live);
	// Beads arc out and fall.
	float beads = 0.0;
	for (int i = -1; i <= 1; i++) {
		// Each at its own pace: three that rise and fall together are three balls in a row.
		float own = fract(kind * 7.3 + float(i) * 0.37);
		float reach = float(i) * (0.35 + 0.65 * own) + (kind - 0.5) * 0.5;
		vec2 at = vec2(reach * age * 1.5, 0.10 + (1.2 + 2.2 * own) * age * (0.40 + 0.42 * own - age));
		beads = max(beads, step(length((p - at) * vec2(1.0, 0.75)), 0.052 * (1.0 - age)) * step(0.02, at.y));
	}
	ALBEDO = sky_low * 1.25 + 0.10;
	ALPHA = max(bowl * 0.55, beads * 0.75);
	if (ALPHA < 0.01) { discard; }
}
