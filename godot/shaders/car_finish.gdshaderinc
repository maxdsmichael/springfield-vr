// Section boundaries in the car's level, closed pose. Keep in step with CarWash._section.
uniform bool bodywork;
uniform bool outside;
uniform int finished = 0;
uniform int shine_section = 0;
uniform float wetness = 0.0;
uniform vec2 weather = vec2(0.0);

int section_of(vec3 p) {
	if (!bodywork) { return 0; }
	if (abs(p.x) > 0.765 && p.y < 0.86) { return p.x < 0.0 ? 3 : 4; }
	if (p.z < -1.03) { return 0; }
	return p.z > 1.4 ? 2 : 1;
}

float exposure(vec3 p) {
	return outside ? 1.0 : smoothstep(1.42, 2.34, p.z);
}

#ifdef STUFF
// What the lacquer, the chrome and the glass of a car drawn for the PC mirror: the sky, a bright horizon, the dark line
// of the houses and trees, and the pale street. Nothing here has a real mirror image. A dull thing sees it all soft.
uniform float daylight = 0.0;

vec3 street(vec3 ray, float dull) {
	float soft = 0.015 + dull * 0.45;
	float way = atan(ray.x, ray.z + 1e-5);
	float roofs = 0.13 + 0.05 * sin(way * 3.0 + 1.0) + 0.025 * sin(way * 7.0 + 2.0);
	vec3 sky = mix(vec3(0.80, 0.91, 0.98), vec3(0.22, 0.47, 0.84), smoothstep(0.10, 0.85, ray.y));
	vec3 homes = mix(vec3(0.10, 0.14, 0.12), vec3(0.24, 0.20, 0.19), 0.5 + 0.5 * sin(way * 5.0));
	vec3 ground = mix(vec3(0.42, 0.40, 0.38), vec3(0.17, 0.16, 0.17), smoothstep(-0.10, -0.95, ray.y));
	vec3 low = mix(ground, homes, smoothstep(-0.04 - soft, -0.02 + soft, ray.y));
	vec3 seen = mix(low, sky, smoothstep(roofs - soft, roofs + soft, ray.y));
	seen = mix(seen, vec3(dot(seen, vec3(0.3, 0.55, 0.15))) * vec3(0.72, 0.76, 0.82), weather.x);
	// By night there is still a little of the sky, and of the street under its lamps.
	return seen * mix(vec3(0.030, 0.034, 0.055), vec3(1.0), daylight);
}
#endif

// A narrow moving highlight follows the initial flash across a freshly finished section.
float polish(vec3 p, int zone, float flash) {
	if (zone != shine_section || flash <= 0.0) { return 0.0; }
	float across = abs(p.x) > 0.76 ? p.z * 0.36 : p.x;
	float streak = across + (p.y - 0.68) * 0.38 - 1.42 + flash * 2.84;
	return 0.48 * flash * flash + 0.68 * (1.0 - smoothstep(0.015, 0.105, abs(streak)));
}
