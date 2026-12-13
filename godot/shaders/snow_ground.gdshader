// A thin layer on the two lawns. The paving, steps and sandbox stand proud.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/rain_cover.gdshaderinc"
uniform sampler2D drifts : filter_linear_mipmap, repeat_enable;
uniform float light = 1.0;
uniform float snowfall = 0.68;
varying vec3 p;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float thick = texture(drifts, p.xz * vec2(0.07, 0.091)).r;
	vec3 sky = mix(vec3(0.70, 0.81, 0.93), vec3(0.93, 0.97, 1.0), smoothstep(0.42, 0.46, thick));
	ALBEDO = sky * light;
	float edge = .69 - .64 * snowfall;
	ALPHA = under_roof(p) ? 0.0 : 0.98 * smoothstep(edge, edge + .08, thick);
}
