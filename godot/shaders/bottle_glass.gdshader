// A thicker edge and two soft reflections keep the amber shell legible
// against a bright shelf without a solid outline behind the drink.
shader_type spatial;
render_mode unshaded, depth_draw_never;

uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 glass : source_color;
varying float height;

void vertex() {
	height = VERTEX.y;
	// Smooth the radial component while keeping the rolled lip and foot.
	if (abs(NORMAL.y) < 0.99) {
		NORMAL.xz = normalize(VERTEX.xz) * length(NORMAL.xz);
	}
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = 1.0 - smoothstep(0.22, 0.62, facing);
	float border = 1.0 - smoothstep(0.20, 0.31, facing);
	float thick = max(1.0 - smoothstep(-0.100, -0.096, height), smoothstep(0.094, 0.098, height));
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float band = dot(normalize(ray.xz + vec2(0.0001)), vec2(-0.32, -0.9474));
	float reflection = smoothstep(0.976, 0.998, band) + 0.38 * smoothstep(0.991, 1.0, -band);
	reflection *= (1.0 - smoothstep(0.33, 0.93, abs(ray.y))) * (1.0 - rim);
	float edge = max(thick, rim);
	vec3 shell = glass.rgb * (1.0 - 0.46 * edge - 0.33 * border);
	ALBEDO = tint.rgb * mix(shell, vec3(1.0, 0.88, 0.65), reflection * 0.78);
	ALPHA = max(0.40 + 0.43 * edge + 0.17 * border, reflection * 0.84);
}
