// Pile, braid and upholstery. The fibres stay attached to the object in both
// eyes. Fade out detail below a pixel to avoid crawling when the head moves.
shader_type spatial;
#ifdef STUFF
// The pile of a rug, the nap of a sofa (docs/materials.md). The colours and the braid stay the ones drawn here.
#include "res://shaders/pc_stuff.gdshaderinc"
#endif
uniform vec4 tint : source_color = vec4(1.0);
uniform int style = 0;
varying vec3 local;
varying vec3 direction;

void vertex() {
	local = VERTEX;
	direction = NORMAL;
#ifdef STUFF
	own = place(VERTEX, vec4(0.0));
#endif
}

float fibre(vec2 p) {
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float grain = fract(52.982 * fract(dot(floor(p), vec2(0.0671, 0.00584))));
	return (grain - 0.5) * (1.0 - smoothstep(0.35, 1.25, footprint));
}

vec3 braid(vec2 p) {
	// Rounded ends and a straight middle. The seam is darkest on the outside.
	float r = length(vec2(p.x / 0.90, max(abs(p.y) - 0.62, 0.0) / 0.68));
	float aa = max(fwidth(r), 0.001);
	vec3 dye = vec3(0.95, 0.24, 0.20);
	dye = mix(dye, vec3(0.065, 0.30, 0.49), smoothstep(0.20-aa, 0.20+aa, r));
	dye = mix(dye, vec3(0.38, 0.12, 0.245), smoothstep(0.55-aa, 0.55+aa, r));
	dye = mix(dye, vec3(0.95, 0.23, 0.25), smoothstep(0.77-aa, 0.77+aa, r));
	float yarn = sin(r * 396.0) * (1.0 - smoothstep(0.003, 0.009, aa));
	return dye * (1.0 + 0.06 * yarn - 0.33 * smoothstep(0.97, 1.0, r));
}

void fragment() {
	vec2 plane = local.xz;
	vec3 dye = vec3(0.027, 0.345, 0.244);
	if (style == 1) {
		dye = braid(plane);
	} else if (style == 2) {
		vec3 n = abs(direction);
		plane = n.y > max(n.x, n.z) ? local.xz : (n.x > n.z ? local.zy : local.xy);
		dye = vec3(0.515, 0.111, 0.026) * COLOR.rgb;
	}
#ifdef STUFF
	vec3 normal = NORMAL;
	Feel feel = stuff(dye, normal, VERTEX, VIEW, mat3(INV_VIEW_MATRIX));
	NORMAL = normal;
	ALBEDO = (dye + feel.shine) * tint.rgb;
	ROUGHNESS = feel.rough;
	SPECULAR = feel.specular;
#else
	float pile = fibre(plane * 310.0) + 0.5 * fibre(plane * 116.0);
	ALBEDO = dye * tint.rgb * (1.0 + 0.15 * pile);
	ROUGHNESS = 0.81;
	SPECULAR = 0.18;
#endif
}
