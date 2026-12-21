// Small rings spread across shallow patches of pale reflected sky.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/rain_cover.gdshaderinc"
#include "res://shaders/film_clock.gdshaderinc"
uniform float light = 1.0;
uniform float gust;
uniform sampler2D pools : filter_linear_mipmap, repeat_enable;
varying vec3 p;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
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
	float wet = texture(pools, p.xz * vec2(0.104, 0.134)).r;
	float edge = smoothstep(0.55, 0.58, wet);
	float fresnel = 1.0 - abs(normalize(INV_VIEW_MATRIX[3].xyz - p).y);
	float splash = ring * (1.0 - t) * step(h, 0.23 + gust * 0.37);
	vec3 sky = mix(vec3(0.29, 0.44, 0.59), vec3(0.74, 0.82, 0.89), fresnel);
	vec3 tone = mix(vec3(0.11, 0.18, 0.27), sky, edge);
	float rim = (edge - smoothstep(0.58, 0.61, wet)) * 0.57;
	ALBEDO = mix(tone, vec3(0.93, 0.98, 1.0), max(splash, rim)) * light;
	float wetness = 0.19 + edge * (0.11 + 0.23 * fresnel);
	ALPHA = under_roof(p) ? 0.0 : wetness + (under_canopy(p) || (driving && in_rain_shadow(p)) ? 0.0 : 0.58 * splash);
}
