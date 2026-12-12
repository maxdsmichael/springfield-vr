// An opaque frosted globe with a hot centre and honey-coloured edges, even with the yard dark.
shader_type spatial;
render_mode unshaded, cull_back;

uniform vec3 tint : source_color = vec3(1.0);
uniform bool lit = true;
varying float height;

void vertex() {
	height = (VERTEX.y - 0.14) / 0.073;
}

void fragment() {
	float rim = 1.0 - max(dot(NORMAL, VIEW), 0.0);
	float heat = 1.0 - smoothstep(0.1, 1.25, height * height + rim * rim);
	vec3 frosted = mix(vec3(0.58, 0.55, 0.54), vec3(0.86, 0.81, 0.71), heat);
	ALBEDO = lit ? mix(vec3(1.0, 0.51, 0.10), vec3(1.0, 0.99, 0.74), heat) : tint * frosted;
}
