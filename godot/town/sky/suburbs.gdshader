// Town dome. The atmosphere is drawn here, so the street's distance fog
// must not wash out the entire kilometre-wide shell.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform float hour = 13.2;
uniform float overcast = 0.0;
uniform vec3 cyclone = vec3(0.0);
uniform vec3 sky_flash = vec3(0.0);
uniform float moon_phase = -0.48;
uniform float moon_waning = 0.0;
uniform vec2 strike_dir = vec2(0.0, 1.0);

varying flat vec3 sun_axis;
varying flat vec3 moon_axis;
varying flat vec3 weights;
varying flat vec3 cloud_top;
varying flat vec3 cloud_bottom;
varying flat vec3 cloud_ink;

void vertex() {
	// Keep the clock and celestial arcs off the fragment path.
	float h = mod(hour, 24.0);
	float daylight = smoothstep(5.55, 7.6, h) * (1.0 - smoothstep(17.3, 19.65, h));
	float twilight = smoothstep(4.8, 6.35, h) * (1.0 - smoothstep(6.35, 8.0, h))
			+ smoothstep(16.95, 18.55, h) * (1.0 - smoothstep(18.55, 20.35, h));
	weights = vec3(daylight, twilight, (1.0 - daylight) * (1.0 - twilight));
	float s = clamp((h - 6.0) / 13.0, 0.0, 1.0);
	float az = mix(0.18, 2.96, s);
	float el = sin(PI * s) * 0.98 - 0.04;
	float arc = cos(max(el, 0.0));
	sun_axis = normalize(vec3(cos(az) * arc, el, sin(az) * arc * 0.85 + 0.32));
	float m = clamp(mod(h - 18.0, 24.0) / 12.0, 0.0, 1.0);
	float ma = mix(0.28, 2.86, m);
	float me = sin(m * PI) * 0.80 + 0.04;
	moon_axis = normalize(vec3(cos(ma) * cos(me), me, sin(ma) * cos(me) * 0.82 + 0.36));
	float rain = smoothstep(0.35, 1.0, overcast);
	float dusk = twilight;
	float night = weights.z;
	cloud_top = mix(vec3(1.13, 1.16, 1.17), vec3(1.17, 0.57, 0.28), dusk);
	cloud_top = mix(cloud_top, vec3(0.106, 0.137, 0.258), night);
	cloud_bottom = mix(vec3(0.55, 0.74, 0.89), vec3(0.56, 0.114, 0.21), dusk);
	cloud_bottom = mix(cloud_bottom, vec3(0.052, 0.065, 0.143), night);
	cloud_top = mix(cloud_top, vec3(0.118, 0.164, 0.233) * (1.0 - 0.79 * night), rain);
	cloud_bottom = mix(cloud_bottom, vec3(0.041, 0.054, 0.11) * (1.0 - 0.79 * night), rain);
	cloud_ink = mix(vec3(0.073, 0.144, 0.245), vec3(0.081, 0.024, 0.098), dusk);
	cloud_ink *= 1.0 - 0.8 * max(rain, night);
}

float seed(vec3 index) {
	vec3 p = fract(index * vec3(0.1031, 0.11369, 0.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

// Each bank has a broad shelf, a domed crown and three smaller shoulders.
// The silhouettes have room on both ends of their cell. Wrapping the
// integer cell number keeps the painted shapes continuous across north.
vec2 bank(float turn, float height, float cells, float base, float size, float rain) {
	float column = turn * cells;
	float n = seed(vec3(mod(floor(column), cells), cells, 0.37));
	float j = fract(31.7 * n);
	float scale = size * (0.73 + 0.27 * j);
	vec2 p = vec2((fract(column) - 0.5) * TAU / cells,
			height - base - (n - 0.5) * 0.135);
	p.x *= n < 0.5 ? -1.0 : 1.0;
	p.x += (j - 0.5) * 0.034;
	p /= scale;
	p.y *= 1.0 - 0.18 * rain;
	float crown = length(p - vec2(-0.035, 0.043)) - (0.102 + 0.040 * n);
	float left = length(p - vec2(-0.150, 0.012)) - 0.076;
	float right = length(p - vec2(0.099, 0.023)) - (0.077 + 0.020 * j);
	float ear = length(p - vec2(0.192, -0.004)) - 0.054;
	float shelf = length(vec2(max(abs(p.x - 0.006) - 0.214, 0.0), (p.y + 0.023) * 1.19)) - 0.047;
	float edge = min(min(crown, shelf), min(left, min(right, ear)));
	float shade = p.y + 0.017 + 0.013 * (p.x > 0.056 ? -1.0 : 1.0);
	// Scalloped underpainting, with a narrow reflected lower edge.
	shade = min(shade + 0.015, max(p.y + 0.011, -min(crown, right) - 0.023));
	return vec2(edge * scale, shade * scale);
}

vec3 stars(vec3 d, vec3 sky, float fade) {
	// Whole cells on the largest face of the direction cube. The star
	// discs stop short of each edge, including cube boundaries.
	vec3 a = abs(d);
	vec3 face = a.y >= max(a.x, a.z) ? d.xzy : (a.x > a.z ? d.zyx : d);
	float id = a.y >= max(a.x, a.z) ? 3.0 : (a.x > a.z ? 2.0 : 1.0);
	vec2 tile = face.xy * (40.0 / abs(face.z));
	float roll = seed(vec3(floor(tile), id * sign(face.z)));
	float chance = 0.094 * abs(face.z) * face.z * face.z;
	if (roll < chance) {
		vec2 p = abs(fract(tile) - 0.5);
		float tint = fract(roll * 1033.0);
		float glow = 1.0 - smoothstep(0.022, 0.17 + 0.078 * tint, length(p));
		if (roll < chance * 0.075) {
			glow = max(glow, 1.0 - smoothstep(0.13, 0.42, max(p.x, p.y) + 3.0 * min(p.x, p.y)));
		}
		return mix(sky, mix(vec3(0.55, 0.76, 1.0), vec3(1.0, 0.90, 0.64), tint), glow * fade);
	}
	return sky;
}

void fragment() {
	// VIEW is the ray back to the current eye. A rotation alone takes it
	// to world space, independent of dome UVs, radius and player position.
	vec3 d = normalize(mat3(INV_VIEW_MATRIX) * -VIEW);
	float y = clamp(d.y, 0.0, 1.0);
	float day = weights.x;
	float dusk = weights.y;
	float night = weights.z;
	float rain = smoothstep(0.35, 1.0, overcast);
	float clear = 1.0 - smoothstep(0.42, 0.78, overcast);
	float rise = y * (2.0 - y);
	vec3 noon = mix(vec3(0.175, 0.53, 0.92), vec3(0.016, 0.164, 0.57), rise);
	vec3 midnight = mix(vec3(0.039, 0.059, 0.16), vec3(0.003, 0.007, 0.035), rise);
	vec3 sunset = mix(vec3(1.0, 0.43, 0.095), vec3(0.86, 0.109, 0.176), smoothstep(0.03, 0.34, y));
	sunset = mix(sunset, vec3(0.046, 0.03, 0.206), smoothstep(0.22, 0.84, y));
	float toward = max(dot(d, sun_axis), 0.0);
	sunset += vec3(0.44, 0.23, 0.03) * toward * toward * (1.0 - rise);
	vec3 sky = mix(mix(midnight, noon, day), sunset, dusk);
	vec3 storm = mix(vec3(0.204, 0.27, 0.36), vec3(0.033, 0.046, 0.093), rise);
	sky = mix(sky, storm * (1.0 - 0.81 * night), rain);
	if (night * clear > 0.025 && y > 0.05) {
		sky = stars(d, sky, night * clear * smoothstep(0.05, 0.24, y));
	}
	if (toward > 0.969 && clear > 0.0 && sun_axis.y > -0.038) {
		float r = length(d - sun_axis);
		float fade = clear * smoothstep(-0.038, 0.04, sun_axis.y);
		sky += vec3(0.49, 0.30, 0.07) * (1.0 - smoothstep(0.06, 0.244, r)) * fade;
		sky = mix(sky, vec3(0.22, 0.065, 0.028), fade * (1.0 - smoothstep(0.071, 0.074, r)));
		vec3 gold = mix(vec3(1.28, 0.41, 0.038), vec3(1.4, 1.03, 0.17), smoothstep(0.02, 0.38, y));
		sky = mix(sky, gold, fade * (1.0 - smoothstep(0.065, 0.068, r)));
	}
	if (dot(d, moon_axis) > 0.986 && night * clear > 0.01 && y > 0.0) {
		vec3 across = normalize(vec3(moon_axis.z, 0.0, -moon_axis.x));
		vec2 p = vec2(dot(d, across), dot(d, cross(moon_axis, across)));
		p.x *= moon_waning > 0.5 ? -1.0 : 1.0;
		p = mat2(vec2(0.94, -0.342), vec2(0.342, 0.94)) * p;
		float r = length(p);
		float lit = moon_phase * sqrt(max(0.0, 0.003025 - p.y * p.y)) - p.x;
		float fade = night * clear * smoothstep(0.0, 0.11, y);
		sky = mix(sky, midnight, fade * (1.0 - smoothstep(0.058, 0.08, r)));
		sky += vec3(0.067, 0.093, 0.16) * (1.0 - smoothstep(0.05, 0.16, r)) * fade;
		sky = mix(sky, vec3(0.018, 0.014, 0.062), fade * (1.0 - smoothstep(0.058, 0.061, r)) * smoothstep(-0.008, -0.004, lit));
		sky = mix(sky, vec3(1.08, 1.0, 0.65), fade * (1.0 - smoothstep(0.053, 0.056, r)) * smoothstep(-0.002, 0.002, lit));
	}

	if (y > 0.012 && y < 0.923) {
		float turn = atan(d.z, abs(d.x) < 0.000001 ? 0.000001 : d.x) / TAU + 0.5;
		float gust = dot(cyclone.xy, vec2(0.018, 0.009));
		vec2 cloud = vec2(1.0);
		if (y < 0.56) {
			cloud = bank(turn + 0.039 + gust, y, 10.0, 0.234, 0.99, rain);
		}
		if (y > 0.272) {
			vec2 high = bank(turn + 0.127 - gust * 0.56, y, 7.0, 0.516, 1.38, rain);
			cloud = high.x < cloud.x ? high : cloud;
		}
		if (rain > 0.01) {
			vec2 front = bank(turn + 0.219 + gust * 1.31, y, 8.0, 0.37, 1.28, rain);
			front.x += (1.0 - rain) * 0.24 - cyclone.z * 0.012;
			cloud = front.x < cloud.x ? front : cloud;
		}
		float cover = (1.0 - smoothstep(0.001, 0.005, cloud.x)) * (1.0 - 0.76 * night);
		vec3 fill = mix(cloud_bottom, cloud_top, smoothstep(-0.007, 0.006, cloud.y));
		sky = mix(sky, mix(cloud_ink, fill, 1.0 - smoothstep(-0.004, -0.001, cloud.x)), cover);
	}

	if (overcast > 0.99 && sky_flash.b > max(0.17, sky_flash.r) && dot(d.xz, strike_dir) > 0.58 && y < 0.78) {
		float lateral = dot(d.xz, vec2(strike_dir.y, -strike_dir.x));
		float bend = 0.25 * abs(y - 0.42) - 0.53 * abs(y - 0.31) + 0.45 * abs(y - 0.26);
		float kink = 0.058 * abs(fract(y * 6.0) - 0.5) + 0.015 * abs(fract(y * 19.0) - 0.5);
		float line = abs(lateral + kink - bend);
		if (y < 0.31) {
			line = min(line, 1.8 * abs(lateral + kink - bend - (0.31 - y) * 0.47));
		}
		sky += vec3(0.8, 0.91, 1.0) * (1.0 - smoothstep(0.001, 0.007, line)) * (1.0 - smoothstep(0.3, 0.78, y));
	}
	sky += sky_flash * mix(1.25, 0.45, y);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(sky, vec3(0.0))) : sky;
}
