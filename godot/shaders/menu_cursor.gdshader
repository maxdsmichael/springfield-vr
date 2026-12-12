// One panel pixel per unit. Keep the white centre line readable on pale and dark buttons.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, blend_mix;

void fragment() {
	float edge = abs(length((UV - vec2(0.5)) * 36.0) - 13.0);
	float aa = max(fwidth(edge) * 0.5, 0.45);
	ALBEDO = mix(vec3(1.0), vec3(0.102, 0.063, 0.063), smoothstep(1.25 - aa, 1.25 + aa, edge));
	ALPHA = 1.0 - smoothstep(3.0 - aa, 3.0 + aa, edge);
}
