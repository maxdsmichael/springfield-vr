// Grain for surfaces seen close up: one random number for each unit square, and the same smoothed out.
#ifndef SPECK
#define SPECK
float speck(vec2 at) {
	vec3 v = fract(floor(at).xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 31.32);
	return fract((v.x + v.y) * v.z);
}

float cloud(vec2 at) {
	vec2 i = floor(at);
	vec2 f = fract(at);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(speck(i), speck(i + vec2(1.0, 0.0)), f.x), mix(speck(i + vec2(0.0, 1.0)), speck(i + vec2(1.0)), f.x), f.y);
}

// Kraft paper: long fibres and a few soft creases. px is how many metres one pixel covers.
vec3 kraft(vec3 paint, vec2 at, float px) {
	float fibre = (cloud(at * vec2(520.0, 60.0)) - 0.5) * (1.0 - smoothstep(0.002, 0.008, px));
	float crease = abs(cloud(at * vec2(7.0, 5.0) + 3.7) - 0.5);
	paint *= 1.0 + 0.16 * fibre + 0.06 * (cloud(at * 26.0) - 0.5);
	return paint * (1.0 - 0.13 * (1.0 - smoothstep(0.0, 0.028, crease)));
}
#endif
