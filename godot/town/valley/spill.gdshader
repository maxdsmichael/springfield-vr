// Water that is not the river itself: the pour from a storm outfall, the foam where it lands and the rings
// and tails that rocks and piers draw on the current. One mesh and one paint for all of them.
//
// COLOR.r: which of the three. COLOR.g: a number of its own. UV: metres, with +y down the fall or downstream.
// UV2.x: how big the thing in the way is, or how far along the fall.
shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never, specular_disabled;
#include "res://shaders/film_clock.gdshaderinc"

uniform float rain = 0.0;
uniform float wet = 0.0;
uniform float pool = 0.0;
uniform float snow = 0.0;
uniform float slush = 0.0;     // the snow is melting, and the pipes run with it
uniform sampler2D blobs : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.62, 0.80, 0.86);
uniform vec3 foam : source_color = vec3(0.92, 0.97, 0.99);

const float RISE = 0.40;       // as in river.gdshader

varying flat float part;
varying flat float flow;       // what still comes out of the pipes
varying flat float ahead;      // seconds this one runs ahead of the others, or they would all pulse in step

void vertex() {
	part = floor(COLOR.r * 4.0 + 0.5);
	ahead = 60.0 * COLOR.g;
	flow = max(rain, 0.45 * smoothstep(0.25, 0.9, wet)) * (1.0 - smoothstep(0.0, 0.2, snow) * (1.0 - slush));
	if (part != 1.0) {
		VERTEX.y += RISE * pool;
	}
	if (part != 0.0 && flow < 0.02) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	float now = film_seconds() + ahead;
	float px = max(fwidth(UV.x), fwidth(UV.y));
	ALBEDO = foam;
	if (part == 0.0) {
		// Round the upstream side the water piles up in a ring. Behind, two arms draw out and break up.
		float r = UV2.x;
		vec2 p = UV;
		p.x /= 1.0 + 0.16 * max(p.y, 0.0) / r;
		float reach = length(vec2(p.x, p.y > 0.0 ? p.y * 0.30 : p.y * 1.15)) - r;
		float wave = 0.05 * sin(atan(UV.x, -UV.y) * 7.0 + now * 2.1) + 0.05 * sin(UV.y * 4.0 - now * 3.4 + UV.x * 2.0);
		float a = 1.0 - smoothstep(0.07, 0.07 + px * 1.5, abs(reach - 0.14 - wave));
		float b = 1.0 - smoothstep(0.035, 0.035 + px * 1.5, abs(reach - 0.50 - 1.6 * wave - 0.10 * fract(now * 0.4)));
		float torn = step(0.42, texture(blobs, vec2(UV.x * 0.09 + r, UV.y * 0.06 - now * 270.0 / 3600.0)).r);
		float end = 1.0 - smoothstep(1.5, 4.2, UV.y / r);
		ALPHA = max(a, b * 0.65 * torn) * mix(1.0, torn, step(0.4 * r, UV.y)) * end * (1.0 - snow) * (1.0 - smoothstep(0.25, 0.9, px));
	} else if (part == 1.0) {
		// The pour: flat streaks that stretch as they fall.
		float half_wide = 0.24 + 0.22 * flow;
		float streak = texture(blobs, vec2(UV.x * 0.9, UV.y * 0.16 - now * 4000.0 / 3600.0)).r;
		float thin = texture(blobs, vec2(UV.x * 2.1 + 0.4, UV.y * 0.25 - now * 5200.0 / 3600.0)).r;
		ALBEDO = mix(tint, foam, max(step(0.55, streak), step(0.60, thin)) * 0.85);
		ALPHA = (1.0 - smoothstep(half_wide - px, half_wide + px, abs(UV.x) + 0.05 * sin(UV.y * 9.0 - now * 14.0))) * 0.94;
	} else {
		// Where it lands: a ruffle that spreads out over the river and is carried off.
		float s = UV.y / 5.0;
		float wide = (0.45 + 1.5 * s) * (0.6 + 0.5 * flow);
		float lace = texture(blobs, vec2(UV.x * 0.32, UV.y * 0.16 - now * 1500.0 / 3600.0)).r;
		float edge = wide + 0.35 * (lace - 0.5) - abs(UV.x);
		float body = smoothstep(0.0, px * 1.5, edge) * step(0.36 + 0.5 * s, lace + 0.24 * (1.0 - s));
		ALPHA = body * (1.0 - smoothstep(0.6, 1.0, s)) * 0.92;
	}
	EMISSION = ALBEDO * 0.04;
	ROUGHNESS = 1.0;
}
