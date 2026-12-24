// Use the tree's own surface so the load follows every fork and twig.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/dice.gdshaderinc"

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
	// Lumps by chance, about a hand's length apart. Waves would lay the edge of the snow in even scallops.
	vec2 p = point.xz * 2.6 + point.y * vec2(1.3, 0.9);
	vec2 cell = floor(p);
	vec2 f = smoothstep(0.0, 1.0, p - cell);
	float lump = mix(mix(dice(cell).x, dice(cell + vec2(1.0, 0.0)).x, f.x),
			mix(dice(cell + vec2(0.0, 1.0)).x, dice(cell + 1.0).x, f.x), f.y);
	if (slope + 0.25 * (lump - 0.5) < 1.04 - coverage * 0.9) { discard; }
	ALBEDO = mix(vec3(0.60, 0.76, 0.92), vec3(0.96, 0.99, 1.0), slope) * light;
}
