// Clean-room Simpsons cel-shaded running-bond brick shader for the living-room fireplace surround.
// Triplanar local projection ensures crisp mortar lines on both front faces and side returns without UV smearing.
shader_type spatial;
render_mode specular_disabled;

uniform vec3 tint : source_color = vec3(1.0);

varying vec3 local_pos;
varying vec3 local_n;

float brick_hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	local_pos = VERTEX;
	local_n = NORMAL;
}

void fragment() {
	vec3 an = abs(local_n);
	vec2 p;
	if (an.x >= an.z && an.x >= an.y) {
		p = vec2(local_pos.z, local_pos.y);
	} else if (an.z > an.y) {
		p = vec2(local_pos.x, local_pos.y);
	} else {
		p = vec2(local_pos.x, local_pos.z);
	}

	const float BW = 0.195;
	const float BH = 0.068;
	const float MORTAR = 0.011;
	const float INK = 0.0025;

	float row = floor(p.y / BH);
	float ux = p.x + mod(row, 2.0) * (BW * 0.5);
	float col = floor(ux / BW);
	vec2 in_cell = vec2(fract(ux / BW) * BW, fract(p.y / BH) * BH);

	float h = brick_hash(vec2(col, row));
	vec3 b_a = vec3(0.620, 0.294, 0.196); // #9E4B32
	vec3 b_b = vec3(0.698, 0.345, 0.231); // #B2583B
	vec3 b_c = vec3(0.549, 0.247, 0.157); // #8C3F28
	vec3 brick_col = h < 0.33 ? b_c : (h < 0.67 ? b_a : b_b);
	vec3 mortar_col = vec3(0.847, 0.808, 0.761); // #D8CEC2
	vec3 ink_col = vec3(0.102, 0.063, 0.063);    // #1A1010

	bool is_mortar = in_cell.x < MORTAR || in_cell.y < MORTAR;
	bool is_ink = !is_mortar && (in_cell.x < MORTAR + INK || in_cell.y < MORTAR + INK);
	vec3 albedo = is_mortar ? mortar_col : (is_ink ? ink_col : brick_col);

	ALBEDO = albedo * tint;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
