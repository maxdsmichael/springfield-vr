// Use the tree's own surface so the load follows every fork and twig.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float coverage;
uniform float light = 1.0;
varying float slope;
varying vec3 point;

void vertex() {
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	slope = n.y;
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += NORMAL * (0.005 + coverage * 0.055 * smoothstep(0.04, 0.86, slope));
}

void fragment() {
	float ridge = sin(9.0 * point.x + 3.0 * point.y) * sin(7.0 * point.z - point.x);
	if (slope + 0.10 * ridge < 1.04 - coverage * 0.9) { discard; }
	ALBEDO = mix(vec3(0.60, 0.76, 0.92), vec3(0.96, 0.99, 1.0), slope) * light;
}
