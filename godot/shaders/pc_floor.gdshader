// Use the spec's paint and tile spacing. The pattern follows room coordinates
// so the two checkerboard colours meet at the very same grout line.
shader_type spatial;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 dye : source_color = vec4(1.0);
uniform int style = 0;
uniform float tile = 0.0;
varying vec2 point;

void vertex() {
	point = VERTEX.xz;
}

float grain(vec2 p) {
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float r = fract(52.982 * fract(dot(floor(p), vec2(0.0671, 0.00584))));
	return (r - 0.5) * (1.0 - smoothstep(0.35, 1.25, footprint));
}

float joint(vec2 p, vec2 size) {
	vec2 d = (0.5 - abs(fract(p / size) - 0.5)) * size;
	float gap = min(d.x, d.y);
	float aa = max(fwidth(gap), 0.0002);
	return 1.0 - smoothstep(0.0, .0018 + aa, gap);
}

void fragment() {
	vec2 p = point;
	float variation = 0.0;
	float rough = 0.8;
	if (style == 0) {
		variation = 0.15 * grain(p * 310.0) + 0.075 * grain(p * 116.0);
	} else if (style == 1) {
		vec2 board = vec2(p.x + mod(floor(p.y / 0.145), 3.0) * 0.41, p.y);
		float ring = p.y * 380.0 + sin(p.x * 3.0 + p.y * 47.0) * 2.4;
		variation = -0.21 * joint(board, vec2(1.23, 0.145))
			+ 0.027 * sin(ring) * (1.0 - smoothstep(0.4, 2.5, fwidth(ring)))
			+ 0.06 * grain(p * vec2(5.5, 140.0));
		rough = 0.48;
	} else if (style == 2 && tile > 0.0) {
		float seam = joint(p, vec2(tile));
		variation = -0.25 * seam;
		rough = 0.33 + 0.54 * seam;
	} else {
		variation = 0.12 * grain(p * 140.0) + 0.07 * grain(p * 41.0);
	}
	ALBEDO = dye.rgb * tint.rgb * (1.0 + variation);
	ROUGHNESS = rough;
	SPECULAR = 0.32;
}
