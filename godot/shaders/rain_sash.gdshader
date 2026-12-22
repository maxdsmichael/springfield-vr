// Short glints crossing the open part of a sash, spun out of the
// same gust as the rain outside. Each instance starts in the gap.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

varying float fade;

void vertex() {
	float phase = fract(TIME * (5.5 + 2.8 * INSTANCE_CUSTOM.z) + INSTANCE_CUSTOM.z);
	float reach = INSTANCE_CUSTOM.x;
	float fall = INSTANCE_CUSTOM.y * .55 + .24;
	vec3 path = vec3(-INSTANCE_CUSTOM.w * .11, -fall, -reach);
	vec3 side = normalize(cross(path, vec3(0., 1., 0.)));
	vec3 streak = path * (phase + .096 * VERTEX.y) + side * (.004 * VERTEX.x);
	streak.y += phase * (1.0 - phase) * .17;
	VERTEX = streak;
	fade = smoothstep(.0, .12, phase) * (1.0 - smoothstep(.72, 1., phase));
}

void fragment() {
	ALBEDO = vec3(.62, .86, 1.);
	ALPHA = fade * .69 * max(0.0, 1.0 - abs(UV.y - .5) * 1.7);
}
