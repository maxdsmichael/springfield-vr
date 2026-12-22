// Small rings spread across shallow patches of pale reflected sky.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/rain_cover.gdshaderinc"
#include "res://shaders/film_clock.gdshaderinc"
#include "res://town/terrain/ground.gdshaderinc"
#include "res://town/weather/weathering.gdshaderinc"
// In the town this film continues the street next door: same puddles, same wet patches (asphalt.gdshader).
uniform bool town = false;
uniform float light = 1.0;
uniform float gust;
uniform sampler2D pools : filter_linear_mipmap, repeat_enable;
varying vec3 p;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (town) {
		// Laid over the house's own lit pavement, so it can only darken that and add its own light.
		float away = distance(CAMERA_POSITION_WORLD, p);
		float px = max(length(fwidth(p.xz)) * .7, .0005);
		vec3 to_eye = normalize(CAMERA_POSITION_WORLD - p);
		bool road = p.z > 13.45;
		float open = under_roof(p + vec3(0.0, 0.2, 0.0)) ? 0.0 : 1.0;
		float damp = damp_at(p.xz, 0.0) * open;
		float middle = road ? 1.0 - smoothstep(0.2, 1.5, abs(p.z - 16.98)) : 0.0;
		float depth = puddle_at(p.xz, 0.0, road ? 0.10 * middle : 0.015);
		if (!road) { depth -= 0.30 * (1.0 - smoothstep(3.55, 4.15, abs(p.z - 16.98))); }
		vec4 pond = water_on(p, to_eye, depth, px, away);
		float water = pond.a * step(0.02, damp);
		float graze = pow(1.0 - clamp(to_eye.y, 0.0, 1.0), 6.0);
		vec3 shine = sky_low * graze * (road ? 0.34 : 0.22);
		if (rain > 0.0 && away < 13.0) {
			shine += sky_low * water_ring(p.xz * 2.3 + 5.0, px * 2.3, film_seconds()) * rain * 0.16 * (1.0 - smoothstep(6.0, 13.0, away));
		}
		shine += lamps_in(p, to_eye, water, 1.0);
		float shore = smoothstep(-0.034, -0.028, depth);
		float dark = (road ? 0.40 : 0.30) + 0.16 * shore;
		// Premixed by hand: dark film with alpha `dark`, plus light on top.
		float cover = mix(damp * clamp(dark + max(shine.r, max(shine.g, shine.b)), 0.0, 1.0), 1.0, water);
		vec3 tone = mix(shine * damp, pond.rgb, water);
		ALBEDO = tone / max(cover, 0.001);
		ALPHA = cover;
	} else {
	vec2 d = p.xz * 2.8;
	vec2 tile = floor(d);
	float h = fract(52.982 * fract(dot(tile, vec2(0.06711, 0.00584))));
	float t = fract(film_seconds() * 1.35 + h * 5.3);
	vec2 origin = vec2(h, fract(h * 11.3)) * 0.36 + 0.32;
	vec2 delta = fract(d) - origin;
	if (driving) {
		// The outer rings trail the point of impact in the wind.
		delta += upstream.xz * (.052 * t);
	}
	float r = length(delta);
	float ring = 1.0 - smoothstep(0.007, 0.027, abs(r - (0.03 + 0.25 * t)));
	float film = texture(pools, p.xz * vec2(0.104, 0.134)).r;
	float edge = smoothstep(0.55, 0.58, film);
	float fresnel = 1.0 - abs(normalize(INV_VIEW_MATRIX[3].xyz - p).y);
	float splash = ring * (1.0 - t) * step(h, 0.23 + gust * 0.37);
	vec3 sky = mix(vec3(0.29, 0.44, 0.59), vec3(0.74, 0.82, 0.89), fresnel);
	vec3 tone = mix(vec3(0.11, 0.18, 0.27), sky, edge);
	float rim = (edge - smoothstep(0.58, 0.61, film)) * 0.57;
	ALBEDO = mix(tone, vec3(0.93, 0.98, 1.0), max(splash, rim)) * light;
	float wetness = 0.19 + edge * (0.11 + 0.23 * fresnel);
	ALPHA = under_roof(p) ? 0.0 : wetness + (under_canopy(p) || (driving && in_rain_shadow(p)) ? 0.0 : 0.58 * splash);
	}
}
