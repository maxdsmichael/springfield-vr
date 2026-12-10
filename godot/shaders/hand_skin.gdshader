// Cartoon yellow VR hand skin with temporary charcoal-soot scorch marks when singed on a stove burner or fire.
shader_type spatial;
render_mode unshaded;

uniform vec4 skin_color : source_color = vec4(1.0, 0.85, 0.06, 1.0);
uniform float singe : hint_range(0.0, 1.0) = 0.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 base = skin_color.rgb;
	if (singe > 0.001) {
		// Concentrate soot toward the fingers and palm front, with a warm toasted-amber rim.
		float tip_weight = smoothstep(-0.06, 0.09, -local_pos.z + abs(local_pos.x) * 0.35);
		float blotch = 0.82 + 0.18 * sin(local_pos.x * 95.0) * cos(local_pos.z * 85.0);
		float amount = clamp(singe * (0.45 + 0.65 * tip_weight) * blotch, 0.0, 1.0);
		vec3 toast = vec3(0.48, 0.27, 0.06);
		vec3 soot = vec3(0.14, 0.12, 0.11);
		vec3 burned = amount < 0.45 ? mix(base, toast, amount / 0.45) : mix(toast, soot, (amount - 0.45) / 0.55);
		base = mix(base, burned, clamp(singe * 1.15, 0.0, 1.0));
	}
	ALBEDO = base;
}
