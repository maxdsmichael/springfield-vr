// Section boundaries in the car's level, closed pose. Keep in step with CarWash._section.
uniform bool bodywork;
uniform bool outside;
uniform bool roams = false;      // a car of the town. Then lib/car_wash.gd says how much of the rain falls on it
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
	return outside || roams ? 1.0 : smoothstep(1.42, 2.34, p.z);
}

// A narrow moving highlight follows the initial flash across a freshly finished section.
float polish(vec3 p, int zone, float flash) {
	if (zone != shine_section || flash <= 0.0) { return 0.0; }
	float across = abs(p.x) > 0.76 ? p.z * 0.36 : p.x;
	float streak = across + (p.y - 0.68) * 0.38 - 1.42 + flash * 2.84;
	return 0.48 * flash * flash + 0.68 * (1.0 - smoothstep(0.015, 0.105, abs(streak)));
}
