// World metres, so a growing sheet cannot stretch an older wave. The
// caller has already clipped the film against dry cells and counter lips.
uniform vec4 contact_wave = vec4(0.0);
uniform vec4 contact_echo = vec4(0.0);
uniform int wake_count = 0;
uniform float wake_clock = 0.0;
uniform vec4 wake_path[8];    // from.xz, to.xz
uniform vec4 wake_motion[8];  // start and end time, half width, strength

// Paired white crest and blue trough, with a broken secondary arc.
vec2 impact_arc(vec2 point, vec4 hit, float aa) {
	vec2 offset = point - hit.xy;
	float radius = max(length(offset), 0.0001);
	float front = radius - 0.022 - hit.z * (0.50 + 0.59 * hit.w);
	float side = dot(offset, vec2(0.8, -0.6)) / radius;
	float light = 0.44 + 0.56 * smoothstep(0.19, 0.8, abs(side));
	float crest = 1.0 - smoothstep(0.004, 0.012 + aa, abs(front));
	float foam = 1.0 - smoothstep(0.002, 0.007 + aa, abs(front + 0.056));
	float trough = 1.0 - smoothstep(0.009, 0.025 + aa, abs(front + 0.025));
	float fade = hit.w * (1.0 - smoothstep(0.125, 0.54, hit.z));
	return vec2(crest * light + foam * 0.70 * (1.0 - side * side), trough) * fade;
}

vec2 contact_crest(vec2 point) {
	if (contact_wave.w <= 0.0 && wake_count == 0) {
		return vec2(0.0);
	}
	float aa = min(0.012, length(fwidth(point)) * 0.6);
	vec2 wave = vec2(0.0);
	if (contact_wave.w > 0.0) {
		wave = impact_arc(point, contact_wave, aa);
		if (contact_echo.w > 0.0) {
			wave = max(wave, impact_arc(point, contact_echo, aa));
		}
	}
	// Older points move farther out, so a wheel draws two diverging
	// waves behind itself. Rounded ends keep the bow and turns connected.
	vec2 trail = vec2(0.0);
	float inside = 0.0;
	for (int i = 0; i < wake_count; i++) {
		vec4 path = wake_path[i];
		vec4 motion = wake_motion[i];
		vec2 rel = point - path.xy;
		vec2 span = path.zw - path.xy;
		float along = clamp(dot(rel, span) / max(dot(span, span), 0.000001), 0.0, 1.0);
		vec2 side = rel - along * span;
		float age = wake_clock - mix(motion.x, motion.y, along);
		if (age >= 0.90 || dot(side, side) > 0.29) {
			continue;
		}
		float width = motion.z + age * (0.18 + motion.w * 0.23);
		float front = length(side) - width;
		float ridge = 1.0 - smoothstep(0.004, 0.014 + aa, abs(front));
		float foam = 1.0 - smoothstep(0.001, 0.006 + aa, abs(front + width * 0.45));
		float trench = 1.0 - smoothstep(-0.025, 0.006 + aa, front);
		float fade = motion.w * (1.0 - smoothstep(0.15, 0.90, age));
		trail = max(trail, vec2(ridge + 0.44 * foam, trench) * fade);
		inside = max(inside, (1.0 - smoothstep(-0.052, -0.012, front)) * (1.0 - smoothstep(0.55, 0.90, age)));
	}
	// Connected sections share a single outside edge.
	trail.x *= 1.0 - 0.88 * inside;
	return max(wave, trail);
}
