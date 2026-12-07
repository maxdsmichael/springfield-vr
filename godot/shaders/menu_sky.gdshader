// The settings panel's backdrop: a blue sky with soft white clouds, inside a rounded board with a thick
// ink outline, like the house's own lines. Drawn here in code: no pictures. Outside the board is clear.
shader_type canvas_item;

uniform vec2 size = vec2(1440.0, 1000.0);   // the board in pixels (menu.gd sets it)
uniform float corner = 44.0;                // pixels: how round its corners are
uniform float ink_width = 9.0;              // pixels: its outline
uniform vec4 ink : source_color = vec4(0.102, 0.063, 0.063, 1.0);     // docs/style.md: near-black, a little warm
uniform vec4 sky_top : source_color = vec4(0.27, 0.62, 0.93, 1.0);
uniform vec4 sky_low : source_color = vec4(0.62, 0.84, 0.98, 1.0);
uniform vec4 cloud_shade : source_color = vec4(0.80, 0.88, 0.97, 1.0); // the underside of a cloud

// Each cloud is a few round puffs: x, y (0 to 1 across and down the board) and radius (in board heights).
const int PUFFS = 30;
const vec3 PUFF[PUFFS] = vec3[](
	// top left, behind the title
	vec3(0.03, 0.10, 0.07), vec3(0.09, 0.07, 0.09), vec3(0.16, 0.09, 0.07), vec3(0.22, 0.12, 0.05), vec3(0.11, 0.14, 0.06),
	// top right
	vec3(0.70, 0.06, 0.06), vec3(0.76, 0.04, 0.08), vec3(0.83, 0.06, 0.07), vec3(0.89, 0.09, 0.06), vec3(0.95, 0.07, 0.07),
	// the middle, peeking between the boxes
	vec3(0.44, 0.40, 0.05), vec3(0.50, 0.37, 0.07), vec3(0.56, 0.41, 0.05), vec3(0.50, 0.44, 0.05), vec3(0.47, 0.70, 0.05),
	vec3(0.53, 0.68, 0.06), vec3(0.58, 0.72, 0.04),
	// low left and low right
	vec3(0.00, 0.86, 0.08), vec3(0.07, 0.90, 0.09), vec3(0.15, 0.93, 0.07), vec3(0.22, 0.96, 0.06), vec3(0.30, 0.97, 0.05),
	vec3(0.72, 0.95, 0.05), vec3(0.79, 0.92, 0.07), vec3(0.87, 0.90, 0.09), vec3(0.95, 0.88, 0.08), vec3(1.00, 0.93, 0.06),
	// small ones drifting
	vec3(0.36, 0.06, 0.03), vec3(0.40, 0.05, 0.04), vec3(0.44, 0.07, 0.03)
);

// 1 inside the puffs, 0 outside, with a soft edge `soft` pixels wide. `lift` moves them up and `shrink`
// makes them smaller, for the bright tops.
float clouds(vec2 p, float soft, float lift, float shrink) {
	float c = 0.0;
	for (int i = 0; i < PUFFS; i++) {
		vec2 at = PUFF[i].xy * size - vec2(0.0, lift);
		float r = PUFF[i].z * size.y - shrink;
		c = max(c, smoothstep(r + soft, r - soft, distance(p, at)));
	}
	return c;
}

void fragment() {
	vec2 p = UV * size;
	// How far inside the rounded board this pixel is (negative: inside).
	vec2 q = abs(p - size * 0.5) - (size * 0.5 - vec2(corner));
	float edge = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
	float aa = 1.0;
	vec3 sky = mix(sky_top.rgb, sky_low.rgb, smoothstep(0.0, 1.0, UV.y));
	float body = clouds(p, 10.0, 0.0, 0.0);
	float top = clouds(p, 22.0, 12.0, 10.0);
	vec3 cloud = mix(cloud_shade.rgb, vec3(1.0), top);
	vec3 colour = mix(sky, cloud, body);
	colour = mix(colour, ink.rgb, smoothstep(-ink_width - aa, -ink_width + aa, edge));
	COLOR = vec4(colour, 1.0 - smoothstep(-aa, aa, edge));
}
