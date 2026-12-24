// What hangs in the air round you: dandelion seeds and pollen in the sun, fireflies on a summer night.
// One draw. Every copy keeps to a square round the eye and shrinks to nothing at its rim.
shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://town/life/life.gdshaderinc"
#include "res://shaders/rain_cover.gdshaderinc"
#include "res://town/terrain/ground.gdshaderinc"
#include "res://shaders/dice.gdshaderinc"

uniform bool fireflies = false;
uniform vec3 sunlit = vec3(1.0, .97, .88);
uniform vec2 streets[16];
uniform int street_count = 0;
varying flat vec4 seed;
varying flat float shine;

void vertex() {
	seed = INSTANCE_CUSTOM;
	float t = film_seconds();
	float span = fireflies ? 34.0 : 20.0;
	vec3 eye = CAMERA_POSITION_WORLD;
	// Out on the breeze at a steady pace, swinging to either side of it. When the breeze itself was turned, all of the
	// way behind them turned with it, and the longer you played the faster they raced about, all as one sheet.
	vec2 way = breeze(0.0, 0.0);
	vec2 push = way * t - vec2(-way.y, way.x) * (3.4 * cos(t * .111) + .2 * cos(t * .57));
	vec2 xz = seed.xy * span + push * (fireflies ? .0 : .32 + .3 * seed.z);
	// When it sways and when it lights are throws of their own. Taken from the place, whole stripes did it together.
	vec3 own = dice(floor(seed.xy * 2000.0));
	xz += vec2(sin(t * (.31 + .3 * seed.z) + own.x * TAU), cos(t * (.27 + .3 * seed.w) + own.y * TAU)) * (fireflies ? 1.5 : .5);
	xz = mod(xz - eye.xz, span) - span * .5 + eye.xz;
	float floor_y = -.34 + ground_under(xz);
	float tall = fireflies ? .35 + 1.9 * seed.z * seed.z + .3 * sin(t * .8 + seed.w * 50.0) : .3 + 3.2 * seed.z + .35 * sin(t * .43 + seed.w * 50.0);
	vec3 at = vec3(xz.x, floor_y + tall, xz.y);
	float dist = length(at - eye);
	float grown = 1.0 - smoothstep(span * .36, span * .5, length(xz - eye.xz));
	grown *= smoothstep(.5, 1.3, dist) * turn_up(seed.w);
	if (under_roof(vec3(xz.x, floor_y + .4, xz.y))) { grown = 0.0; }
	if (fireflies) {
		for (int i = 0; i < street_count; i++) {     // they keep to the grass
			vec2 d = abs(xz - streets[i]);
			grown *= smoothstep(5.6, 7.4, min(d.x, d.y));
		}
		// On for a breath, off for a few, and each lamp swells and dies slower than it lights.
		float beat = fract(t / (3.1 + 2.6 * roll(seed.z, seed.w)) + own.z);
		shine = smoothstep(0.0, .07, beat) * (1.0 - smoothstep(.22, .55, beat));
		grown *= step(.002, shine);
	}
	bool fluff = !fireflies && seed.w * 7.0 - floor(seed.w * 7.0) < .30;
	float size = fireflies ? .20 : fluff ? .055 : .011 + .012 * own.z;
	seed.w = fluff ? 1.0 : 0.0;
	vec3 view = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	// The seeds hang from their tuft and swing. The rest are only dots.
	float lean = .35 * sin(t * 1.3 + own.z * TAU);
	vec2 p = mat2(vec2(cos(lean), sin(lean)), vec2(-sin(lean), cos(lean))) * VERTEX.xy;
	VERTEX = view + vec3(p * size * grown, 0.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (fireflies) {
		float heart = 1.0 - smoothstep(.10, .16, r);
		float halo = max(0.0, 1.0 - r);
		ALBEDO = mix(vec3(.62, .95, .16), vec3(1.0, 1.0, .62), heart) * (1.0 + heart);
		ALPHA = max(heart, halo * halo * .55) * shine;
	} else if (seed.w > .5) {
		// A tuft of nine hairs over a thin stalk with its seed.
		vec2 q = p + vec2(0.0, .30);
		float a = atan(q.x, -q.y);
		float ray = abs(fract(a * 9.0 / TAU + .5) - .5) * TAU / 9.0 * length(q);
		float tuft = (1.0 - smoothstep(.03, .07, ray)) * step(length(q), .62) * step(q.y, .28);
		tuft = max(tuft, 1.0 - smoothstep(.09, .13, length(q)));
		float stalk = step(abs(p.x), .035) * step(0.0, q.y) * step(q.y, 1.05);
		float grain = 1.0 - smoothstep(.10, .14, length((p - vec2(0.0, .78)) * vec2(1.6, .8)));
		ALBEDO = mix(sunlit, vec3(.36, .22, .12), max(grain, stalk * .6));
		ALPHA = max(tuft * .9, max(stalk, grain));
	} else {
		ALBEDO = sunlit;
		ALPHA = (1.0 - smoothstep(.55, .95, r)) * .75;
	}
	if (ALPHA < .01) { discard; }
}
