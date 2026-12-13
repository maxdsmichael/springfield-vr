shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform float grip = 0.0;
uniform float wet = 0.0;
uniform vec3 stain : source_color = vec3(1.0);
uniform vec3 tint : source_color = vec3(1.0);
varying float shade;
varying float blot;

void vertex() {
	// Shade the valleys and the underside of the folded sheet.
	shade = clamp(0.58 + 8.0 * VERTEX.y + 0.29 * abs(NORMAL.y), 0.47, 1.0);
	vec2 p = vec2(UV.x - 0.47, 2.0 * min(UV.y, 1.0 - UV.y) - 0.43);
	blot = length(p) + 0.045 * sin(23.0 * p.x) * cos(17.0 * p.y) + 0.023 * sin(38.0 * p.y);
	// The corners hang down even when the wrist turns.
	float loose = smoothstep(0.018, 0.118, length(VERTEX.xz));
	VERTEX.xz *= 1.0 - grip * (1.0 - loose) * 0.23;
	VERTEX += transpose(mat3(MODEL_MATRIX)) * vec3(0.0, -0.022 * grip * loose, 0.0);
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec2 q = min(UV, 1.0 - UV);
	// A printed double stripe follows the folds, just inside the torn ends.
	float band = min(abs(q.y - 0.043) - 0.006, abs(q.y - 0.063) - 0.002);
	vec3 paper = mix(vec3(0.16, 0.47, 0.49), vec3(0.98, 0.955, 0.85), smoothstep(-0.001, 0.001, band));
	float damp = 1.0 - smoothstep(0.5 * wet, 0.5 * wet + 0.075, blot);
	paper = mix(paper, stain * 0.76, damp * min(wet * 3.0, 0.74));
	float hem = smoothstep(0.003, 0.009, min(q.x, q.y * 1.5));
	ALBEDO = paper * tint * mix(vec3(0.28, 0.32, 0.37), vec3(shade), hem);
	ROUGHNESS = 1.0;
}
