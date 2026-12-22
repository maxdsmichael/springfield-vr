// Let the hand and what it holds catch the same window and lamp light.
// Keep a little fill on the palm so the grip is legible after dark.
shader_type spatial;
render_mode specular_disabled;

#include "hand_colour.gdshaderinc"

void fragment() {
	vec3 base = hand_colour();
	float rim = 1.0 - smoothstep(0.12, 0.6, dot(NORMAL, VIEW));
	float shade = smoothstep(-0.12, 0.05, dot(NORMAL, vec3(-0.45, 0.82, 0.35)));
	ALBEDO = base * mix(vec3(.89, .69, .46), vec3(1.0), shade) * (1.0 - 0.15 * rim);
	EMISSION = base * vec3(.017, .016, .012);
}
