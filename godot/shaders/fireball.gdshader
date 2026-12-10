shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

// Volumetric 3D cel-shaded explosion & mushroom-cloud shader for Quest 3 Compatibility (GLES3).
// Displaces low-poly plume lobes with scrolling 3D turbulent noise so overlapping lobes merge in the
// depth buffer into one billowing cauliflower cloud (never individual outlined circles), shaded with a
// hard 5-band Simpsons cel fire-to-charcoal-soot ramp, hand-inked Fresnel rim & crease lines, and
// opaque ALPHA_SCISSOR_THRESHOLD dissolution (zero alpha-blending overdraw at 72 Hz).

uniform float age = 0.0;
uniform float heat_bias : hint_range(0.0, 1.5) = 1.0;
uniform float soot_cooling : hint_range(0.0, 1.4) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float displace_amp : hint_range(0.0, 0.8) = 0.34;
uniform float noise_freq : hint_range(0.4, 6.0) = 1.85;
uniform float scroll_speed : hint_range(0.0, 6.0) = 2.1;

varying vec3 v_world_pos;
varying float v_local_core;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);

	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));

	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

float fbm3(vec3 p) {
	float v = 0.55 * vnoise(p);
	v += 0.30 * vnoise(p * 2.13 + vec3(4.7, -2.3, 1.9));
	v += 0.15 * vnoise(p * 4.27 + vec3(-3.1, 5.4, -2.8));
	return v;
}

float billow2(vec3 p) {
	float n1 = vnoise(p);
	float n2 = vnoise(p * 2.15 + vec3(3.1, -1.7, 2.4));
	// Ridged cauliflower puffs (rounded outward domes with sharp tucked creases between them):
	float b1 = 1.0 - abs(n1 * 2.0 - 1.0);
	float b2 = 1.0 - abs(n2 * 2.0 - 1.0);
	return 0.68 * b1 + 0.32 * b2;
}

void vertex() {
	vec3 w_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 sample_p = w_pos * noise_freq - vec3(0.0, age * scroll_speed, 0.0);

	float puff = billow2(sample_p);
	// Perturb normal via small spatial offset so rim ink follows the displaced cauliflower lumps:
	float eps = 0.14;
	vec3 grad = vec3(
		billow2(sample_p + vec3(eps, 0.0, 0.0)) - puff,
		billow2(sample_p + vec3(0.0, eps, 0.0)) - puff,
		billow2(sample_p + vec3(0.0, 0.0, eps)) - puff
	) / eps;

	vec3 local_grad = transpose(mat3(MODEL_MATRIX)) * grad;
	vec3 disp_dir = normalize(NORMAL - local_grad * 0.14);
	VERTEX += NORMAL * ((puff - 0.32) * displace_amp);
	NORMAL = disp_dir;

	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Inner crevices stay hotter and brighter than outer billowing smoke tips:
	v_local_core = clamp(1.18 - puff * 0.72 + (0.15 - length(w_pos - w_origin) * 0.08), 0.15, 1.35);
}

void fragment() {
	vec3 flow_p = v_world_pos * (noise_freq * 1.35) - vec3(0.0, age * (scroll_speed * 1.25), 0.0);
	float turb = fbm3(flow_p);

	// Opaque eroded cel smoke breakup at end of life (zero alpha-blending cost on Quest 3):
	if (dissolve > 0.01) {
		float mask = turb * 0.75 + v_local_core * 0.25;
		if (mask < dissolve * 0.96) {
			discard;
		}
	}

	float heat = v_local_core * 0.56 + turb * 0.54 + (heat_bias - 1.0) * 0.45 - soot_cooling * 0.74;

	// 5-band stepped Simpsons cel fire-to-soot palette:
	vec3 col;
	if (heat > 0.84) {
		col = vec3(1.00, 0.98, 0.80); // blinding white-yellow core
	} else if (heat > 0.64) {
		col = vec3(1.00, 0.85, 0.09); // searing Simpson nuclear yellow (#FED90F)
	} else if (heat > 0.44) {
		col = vec3(1.00, 0.42, 0.07); // fiery tangerine-orange
	} else if (heat > 0.27) {
		col = vec3(0.76, 0.13, 0.06); // deep crimson ember crevice
	} else {
		// Rolling dark charcoal-plum cartoon smoke with subtle two-tone cel highlight:
		col = (turb > 0.52) ? vec3(0.24, 0.22, 0.26) : vec3(0.15, 0.13, 0.16);
	}

	// Hand-inked comic outline around the outer silhouette + thin cel ink crease along the soot rind:
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim_thresh = 0.25 + 0.11 * (turb - 0.5);
	bool soot_crease = abs(heat - 0.27) < 0.019 && soot_cooling > 0.12;
	if (ndv < rim_thresh || soot_crease) {
		col = vec3(0.08, 0.05, 0.05);
	}

	ALBEDO = col;
}
