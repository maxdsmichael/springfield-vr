// Short glints crossing the open part of a sash, spun out of the
// same gust as the rain outside. Each instance stands in the middle of
// the gap, as wide as it. Its drops start anywhere in there, every time
// somewhere else, or they would fly down the same few paths for ever.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/dice.gdshaderinc"

varying float fade;

void vertex() {
	vec3 own = dice(vec2(INSTANCE_CUSTOM.z, 1.0));
	float flight = TIME * (5.5 + 2.8 * own.x) + 9.0 * own.y;
	float phase = fract(flight);
	vec3 start = dice(vec2(INSTANCE_CUSTOM.z, 2.0 + mod(floor(flight), 1009.0))) - 0.5;
	float reach = INSTANCE_CUSTOM.x;
	float fall = INSTANCE_CUSTOM.y * .55 + .24;
	vec3 path = vec3(-INSTANCE_CUSTOM.w * .11, -fall, -reach);
	vec3 side = normalize(cross(path, vec3(0., 1., 0.)));
	vec3 streak = path * (phase + .096 * VERTEX.y) + side * (.004 * VERTEX.x);
	streak.y += phase * (1.0 - phase) * .17;
	streak.x /= length(MODEL_MATRIX[0].xyz);
	VERTEX = streak + vec3(start.x, start.y * INSTANCE_CUSTOM.y * .85, 0.0);
	fade = smoothstep(.0, .12, phase) * (1.0 - smoothstep(.72, 1., phase));
}

void fragment() {
	ALBEDO = vec3(.62, .86, 1.);
	ALPHA = fade * .69 * max(0.0, 1.0 - abs(UV.y - .5) * 1.7);
}
