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

float joint(vec2 p, vec2 size, vec2 footprint) {
	vec2 d = (0.5 - abs(fract(p / size) - 0.5)) * size;
	// Limit coverage as a joint becomes narrower than a pixel. Derive
	// its width before staggering boards or wrapping coordinates.
	vec2 aa = max(footprint * 0.55, vec2(0.0002));
	vec2 lines = (1.0 - smoothstep(vec2(0.0), vec2(0.0018) + aa, d)) * (0.0018 / (0.0018 + aa));
	return max(lines.x, lines.y);
}

void fragment() {
	vec2 p = point;
	vec2 footprint = fwidth(p);
	float variation = 0.0;
	float rough = 0.8;
	if (style == 0) {
		variation = 0.15 * grain(p * 310.0) + 0.075 * grain(p * 116.0);
	} else if (style == 1) {
		vec2 board = vec2(p.x + mod(floor(p.y / 0.145), 3.0) * 0.41, p.y);
		float ring = p.y * 380.0 + sin(p.x * 3.0 + p.y * 47.0) * 2.4;
		vec2 plank = floor(board / vec2(1.23, 0.145));
		float stain = fract(52.982 * fract(dot(plank, vec2(0.0671, 0.00584)))) - 0.5;
		stain *= 1.0 - smoothstep(0.04, 0.14, footprint.y);
		float seam = joint(board, vec2(1.23, 0.145), footprint);
		variation = -0.26 * seam + 0.075 * stain
			+ 0.027 * sin(ring) * (1.0 - smoothstep(0.4, 2.5, fwidth(ring)))
			+ 0.06 * grain(p * vec2(5.5, 140.0));
		rough = 0.46 + 0.08 * stain + 0.3 * seam;
	} else if (style == 2 && tile > 0.0) {
		float seam = joint(p, vec2(tile), footprint);
		// Roll the glaze off at the grout. The bevel catches the moving
		// window light and fades away before it can shimmer at a distance.
		vec2 face = fract(p / tile) - 0.5;
		vec2 bevel = sign(face) * (1.0 - smoothstep(vec2(0.0), vec2(0.004), (0.5 - abs(face)) * tile));
		bevel *= 1.0 - smoothstep(vec2(0.0015), vec2(0.007), footprint);
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX * MODEL_MATRIX) * vec3(bevel.x, 0.0, bevel.y) * 0.105);
		variation = -0.31 * seam + 0.026 * grain(p * 52.0);
		rough = 0.33 + 0.54 * seam;
	} else {
		variation = 0.12 * grain(p * 140.0) + 0.07 * grain(p * 41.0);
	}
	ALBEDO = dye.rgb * tint.rgb * (1.0 + variation);
	ROUGHNESS = rough;
	SPECULAR = 0.32;
}
