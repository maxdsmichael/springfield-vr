// Same height field and tilted disk as rain_cover.gd. Tested at the
// centre of each drop so a clipped corner can't stretch across the screen.
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform vec3 field;
uniform vec3 upstream = vec3(0.0, 1.0, 0.0);
uniform vec4 canopy;
uniform vec3 normal_up = vec3(0.0, 1.0, 0.0);
uniform bool driving = false;

bool under_canopy(vec3 p) {
	if (canopy.w <= 0.0) {
		return false;
	}
	float den = dot(upstream, normal_up);
	if (abs(den) < 0.001) {
		return false;
	}
	vec3 offset = p - canopy.xyz;
	float t = -dot(offset, normal_up) / den;
	vec3 hit = offset + t * upstream;
	return t >= 0.0 && dot(hit, hit) <= canopy.w * canopy.w;
}

bool under_roof(vec3 p) {
	return textureLod(heights, (p.xz - field.xy) * field.z, 0.0).r > p.y;
}

// Same wind and heights as RainCover.in_rain_shadow on the CPU.
bool in_rain_shadow(vec3 p) {
	if (under_roof(p)) { return true; }
	if (!driving) { return false; }
	return under_roof(p + upstream * .35) || under_roof(p + upstream * .95)
		|| under_roof(p + upstream * 1.65) || under_roof(p + upstream * 2.6)
		|| under_roof(p + upstream * 3.9) || under_roof(p + upstream * 5.4);
}
