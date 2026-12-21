// UV.x spans the channel, UV.y is metres downstream. UV2 identifies
// the grid lot and the piece of the run. Both eyes share one world-space flow.
shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never, specular_disabled;
#include "res://shaders/film_clock.gdshaderinc"

uniform sampler2D rates : filter_nearest, repeat_disable;
varying flat float part;
varying flat float seed;
varying flat float flow;
varying float opacity;
varying vec3 position_ws;

void vertex() {
	part = UV2.y;
	seed = fract((UV2.x + 0.5) * 0.618034);
	float lps = texelFetch(rates, ivec2(int(UV2.x + 0.5), 0), 0).r;
	flow = sqrt(clamp(lps / (lps + 2.5), 0.0, 1.0));
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float distance_m = length(CAMERA_POSITION_WORLD - p);
	opacity = 1.0 - smoothstep(24.0, 35.0, distance_m);
	if (part > 2.5) {
		float h = fract(seed + part * 0.75488);
		float phase = fract(film_seconds() * (2.8 + h * 1.6) + h * 8.0);
		float angle = h * 39.1;
		vec2 spray = vec2(cos(angle), sin(angle));
		vec3 right = vec3(-spray.y, 0.0, spray.x);
		vec3 drop = right * UV.x * 0.005 + vec3(0.0, (UV.y - 0.5) * 0.016, 0.0);
		VERTEX -= (UV.y * vec3(0.0, 0.01, 0.0));
		VERTEX += drop * (0.6 + flow);
		VERTEX.xz += spray * phase * (0.045 + 0.106 * flow);
		VERTEX.y += 4.0 * phase * (1.0 - phase) * (0.02 + flow * (0.045 + 0.084 * h));
		opacity *= (1.0 - smoothstep(0.7, 1.0, phase)) * (1.0 - smoothstep(6.0, 12.0, distance_m));
		opacity *= smoothstep(h * 0.7, h * 0.7 + 0.2, flow);
	}
	if (flow < 0.001) {
		VERTEX *= 0.0;
	}
	position_ws = p;
}

void fragment() {
	float x = UV.x;
	float y = UV.y;
	float t = film_seconds() * (0.6 + flow * 1.5) + seed * 4.0;
	if (part > 2.5) {
		float edge = length(vec2(x, 2.0 * y - 1.0));
		ALBEDO = vec3(0.77, 0.92, 1.0);
		ALPHA = opacity * (1.0 - smoothstep(0.58, 1.0, edge));
	} else {
		float wave = sin(18.0 * (y - t) + x * 4.0);
		float drift = sin(7.0 * (y - t * 0.75) + seed * 13.0);
		float width = 0.15 + 0.42 * flow + 0.034 * wave;
		float edge = abs(x + drift * 0.046) - width;
		float lane = 1.0 - smoothstep(-0.02, 0.02, edge);
		float rim = 1.0 - smoothstep(0.0, 0.05, abs(edge + 0.04));
		float glint = smoothstep(0.74, 1.0, sin(29.0 * x + drift + 0.31 * wave));
		glint *= smoothstep(0.2, 1.0, sin(12.0 * (y - t) + x * 32.0));
		float impact = part > 1.5 ? 0.09 : 0.233;
		float r = length(vec2(x * 0.15, y - impact));
		float ring = smoothstep(0.65, 1.0, cos(r * 113.0 - t * 14.0)) * (1.0 - smoothstep(0.018, 0.16, r));
		float wet = 1.0 - smoothstep(0.65, 0.98, abs(x) + 0.035 * drift);
		float fresnel = 1.0 - abs(normalize(CAMERA_POSITION_WORLD - position_ws).y);
		vec3 water = mix(vec3(0.09, 0.27, 0.38), vec3(0.52, 0.75, 0.84), fresnel);
		float foam = max(ring, 0.53 * rim + 0.74 * glint * lane);
		ALBEDO = mix(mix(vec3(0.027, 0.042, 0.065), water, lane), vec3(0.88, 0.97, 1.0), foam);
		EMISSION = water * (0.06 + 0.15 * fresnel) * lane + vec3(0.24, 0.32, 0.36) * foam;
		float sink = part > 1.5 ? 1.0 - smoothstep(0.04, 0.32, y) : 1.0;
		ALPHA = opacity * sink * max(foam, wet * (0.39 + 0.34 * lane));
	}
}
