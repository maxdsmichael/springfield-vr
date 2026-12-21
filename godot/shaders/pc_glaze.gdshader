// The cupboard has no direct light. A narrow studio reflection picks out the
// rolled lip and handle even there. Compute it in world space for both eyes.
shader_type spatial;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 dye : source_color = vec4(1.0);
uniform bool silver = false;

void fragment() {
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float edge = 1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0);
	float sky = smoothstep(-0.15, 0.78, ray.y);
	float strip = smoothstep(0.81, 1.0, dot(normalize(ray.xz + vec2(0.0001)), vec2(-0.617, 0.787)));
	float catchlight = strip * (1.0 - smoothstep(0.35, 0.88, abs(ray.y - 0.18)));
	vec3 shine = vec3(0.81, 0.92, 1.0) * (0.036 * sky + 0.15 * catchlight + 0.14 * pow(edge, 3.0));
	ALBEDO = (dye.rgb * COLOR.rgb + (silver ? 1.8 : 1.0) * shine) * tint.rgb;
	ROUGHNESS = silver ? 0.20 : 0.26;
	METALLIC = silver ? 0.48 : 0.0;
	SPECULAR = 0.42;
}
