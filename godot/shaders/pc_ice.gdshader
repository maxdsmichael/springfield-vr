// Clear blue edges, a cloudy heart and a few trapped air bubbles. The
// pattern lives in the mould, so neither eye sees a sliding reflection.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

instance uniform vec4 widths = vec4(1.0);
instance uniform bool square = false;
instance uniform vec2 bow = vec2(0.0);
instance uniform float angle = 0.0;
varying vec3 local;

void vertex() {
	local = VERTEX;
	float y = VERTEX.y + 0.5;
	VERTEX.xz *= min(vec2(1.0), mix(widths.xy, widths.zw, y) + bow * 4.0 * y * (1.0 - y));
	if (abs(NORMAL.y) < 0.1) {
		NORMAL.y = dot(NORMAL.xz * local.xz, widths.xy - widths.zw + 8.0 * bow * VERTEX.y);
		NORMAL = normalize(NORMAL);
	}
}

float bubble(vec2 p, float radius) {
	float d = length(p);
	float aa = max(fwidth(d), 0.002);
	return (1.0 - smoothstep(radius - aa, radius + aa, d)) *
		(0.28 + 0.72 * smoothstep(-radius * 0.4, radius, p.y - 0.5 * p.x));
}

void fragment() {
	vec2 p = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * local.xz;
	float side = square ? max(abs(local.x), abs(local.z)) : length(p);
	float bevel = min(side, 2.0 * abs(local.y));
	vec3 blue = vec3(0.26, 0.72, 0.96);
	vec3 frost = vec3(0.90, 0.99, 1.0);
	float haze = (1.0 - smoothstep(0.06, 0.83, length(p + vec2(0.12, 0.1)))) * 0.56;
	// Crisp changes in colour on either side of a few branching seams.
	float seam = p.y + 0.52 - abs(p.x + 0.09) * 0.51 + abs(p.x - 0.40) * 0.32;
	float split = abs(p.x - 0.40 + 0.37 * (p.y + 0.27)) + max(0.0, -seam);
	float crack = min(abs(seam), split);
	float aa = max(fwidth(crack), 0.002);
	float glint = 1.0 - smoothstep(0.002, 0.006 + aa, crack);
	float planes = step(0.0, seam) * 0.11 + step(0.6, p.y + p.x * 0.33) * 0.16;
	float facet = p.y + 0.42 * p.x + local.y * 0.18;
	float reflection = (smoothstep(0.21, 0.23, facet) - smoothstep(0.31, 0.33, facet)
		+ smoothstep(0.39, 0.40, facet) - smoothstep(0.43, 0.44, facet)) * smoothstep(0.14, 0.63, p.x);
	float beads = bubble(p - vec2(-0.39, 0.13), 0.072)
		+ bubble(p - vec2(-0.28, 0.23), 0.034)
		+ bubble(p - vec2(-0.21, -0.26), 0.047)
		+ bubble(p - vec2(0.34, -0.48), 0.057);
	// Looking across a loose block, see the air trapped in the sides too.
	// Project through opposite walls so the pattern stays inside the ice.
	vec2 wall = vec2(p.x + 0.26 * local.y, local.y * 1.5);
	float edge = smoothstep(0.88, 0.99, side);
	beads += edge * (bubble(wall - vec2(0.35, 0.28), 0.06)
		+ bubble(wall - vec2(0.47, 0.18), 0.028)
		+ bubble(wall + vec2(0.53, 0.31), 0.055));
	haze += edge * 0.29 * smoothstep(-0.46, 0.46, local.y);
	float bearing = atan(p.y, p.x + 0.00001);
	float chips = sin(bearing * 7.0) * 0.022 + sin(bearing * 13.0) * 0.015 + cos(bearing * 5.0) * 0.012;
	float rim = smoothstep(0.86, 0.95, bevel + chips) * (1.0 - smoothstep(0.965, 1.0, bevel) * 0.5);
	float bright = clamp(haze + planes + glint * 0.64 + reflection * 0.73 + beads + rim, 0.0, 1.0);
	ALBEDO = mix(blue, frost, bright);
	EMISSION = ALBEDO * 0.14;
	ROUGHNESS = 0.36 + 0.14 * haze;
	SPECULAR = 0.25;
}
