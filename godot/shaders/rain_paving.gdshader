// Small rings spread across shallow patches of pale reflected sky.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/rain_cover.gdshaderinc"
#include "res://shaders/film_clock.gdshaderinc"
#include "res://shaders/weather_marks.gdshaderinc"
uniform float light = 1.0;
uniform float twilight = 0.0;
uniform vec4 porch = vec4(0.0);
uniform vec4 patio = vec4(0.0);
uniform float gust;
uniform sampler2D pools : filter_linear_mipmap, repeat_enable;
varying vec3 p;
varying vec2 reflection;
varying flat float bulb_glow;
varying vec4 nets;             // where this spot lies on the nets of this beat's drops and of the last one's
varying flat vec4 trails;      // how far the wind draws their rings out

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 now = rain_net(floor(film_seconds() * 1.35));
	vec4 last = rain_net(floor(film_seconds() * 1.35) - 1.0);
	nets = vec4(on_net(now, p.xz * 2.17), on_net(last, p.xz * 2.17));
	// The outer rings trail the point of impact in the wind.
	vec2 trail = driving ? upstream.xz * 0.04 : vec2(0.0);
	trails = vec4(on_net(vec4(now.xy, 0.0, 0.0), trail), on_net(vec4(last.xy, 0.0, 0.0), trail));
	// Intersect the line from this eye to the virtual bulb below the
	// pavement. Each flat patch only needs its nearest yard's lamp.
	vec2 anchor = MODEL_MATRIX[3].xz;
	vec4 bulb = distance(anchor, porch.xz) < distance(anchor, patio.xz) ? porch : patio;
	vec3 eye = INV_VIEW_MATRIX[3].xyz + mat3(INV_VIEW_MATRIX) * EYE_OFFSET;
	vec2 ray = bulb.xz - eye.xz;
	float reach = length(ray);
	float share = clamp((eye.y - p.y) / max(eye.y + bulb.y - 2.0 * p.y, 0.01), 0.0, 1.0);
	vec2 to_pool = p.xz - (eye.xz + share * ray);
	vec2 axis = ray / max(reach, 0.001);
	reflection = vec2(dot(to_pool, vec2(-axis.y, axis.x)), dot(to_pool, axis));
	bulb_glow = bulb.a * (1.0 - smoothstep(0.55, 0.99, light)) * smoothstep(0.1, 0.6, reach)
		* (1.0 - smoothstep(7.0, 13.0, reach));
}

void fragment() {
	// Filter thin rings at grazing angles. Fade them out before a
	// single pixel covers a large fraction of a pool.
	vec2 cells = p.xz * 2.17;
	vec2 footprint = fwidth(cells);
	float width = max(footprint.x, footprint.y);
	float splash = 0.0;
	if (width < 0.26) {
		float band = max(0.021, width * 0.6);
		vec2 reach = vec2(0.023, 0.217);
		vec2 line = vec2(0.0054, band);
		float share = 0.38 + gust * 0.62;
		float age = fract(film_seconds() * 1.35);
		splash = max(rain_rings(nets.xy, age, reach, line, share, trails.xy), rain_rings(nets.zw, age + 1.0, reach, line, share, trails.zw));
		splash *= (0.021 / band) * (1.0 - smoothstep(0.093, 0.26, width));
	}
	float film = two_ways(pools, p.xz * vec2(0.104, 0.134));
	float edge = smoothstep(0.55, 0.58, film);
	float fresnel = 1.0 - abs(normalize(INV_VIEW_MATRIX[3].xyz - p).y);
	if (splash > 0.0 && (under_canopy(p) || (driving && in_rain_shadow(p)))) {
		splash = 0.0;
	}
	vec3 sky = mix(vec3(0.29, 0.44, 0.59), vec3(0.74, 0.82, 0.89), fresnel);
	sky = mix(sky, mix(vec3(0.38, 0.29, 0.52), vec3(1.0, 0.68, 0.49), fresnel), twilight);
	vec3 tone = mix(vec3(0.11, 0.18, 0.27), sky, edge);
	float rim = (edge - smoothstep(0.58, 0.61, film)) * 0.57;
	ALBEDO = mix(tone, vec3(0.93, 0.98, 1.0), max(splash, rim)) * light;
	float wetness = 0.19 + edge * (0.11 + 0.23 * fresnel);
	if (bulb_glow > 0.001) {
		vec2 q = reflection * vec2(3.7, 0.95);
		q.x += (film - 0.5) * 1.15 + 0.28 * splash;
		float beam = bulb_glow * (1.0 - smoothstep(0.0, 1.8, dot(q,q))) * (0.36 + 0.64 * edge);
		ALBEDO = mix(ALBEDO, vec3(1.0, 0.63, 0.26), beam);
		wetness += 0.32 * beam;
	}
	ALPHA = under_roof(p) ? 0.0 : min(1.0, wetness + 0.58 * splash);
}
