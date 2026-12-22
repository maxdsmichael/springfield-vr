// Town dome. The atmosphere is drawn here, so the street's distance fog
// must not wash out the entire kilometre-wide shell.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders/clouds.gdshaderinc"
#include "res://shaders/film_clock.gdshaderinc"

uniform float hour = 13.2;
uniform float overcast = 0.0;
uniform float snow_air = 0.0;
uniform vec3 cyclone = vec3(0.0);
uniform vec3 sky_flash = vec3(0.0);
uniform float moon_phase = -0.48;
uniform float moon_waning = 0.0;
uniform vec2 strike_dir = vec2(0.0, 1.0);
uniform float showers = 0.0;    // how much rain falls: shafts of it hang under the clouds far off
uniform float rainbow = 0.0;
uniform float closed = 0.0;     // a wet or snowy sky has no blue left in it, however light the cloud

varying flat vec3 sun_axis;
varying flat vec3 moon_axis;
varying flat vec3 weights;
varying flat vec3 cloud_top;
varying flat vec3 cloud_bottom;
varying flat vec3 cloud_ink;

void vertex() {
	// Keep the clock and celestial arcs off the fragment path.
	float h = mod(hour, 24.0);
	weights = sky_weights(h);
	float s = clamp((h - 6.0) / 13.0, 0.0, 1.0);
	float az = mix(0.18, 2.96, s);
	float el = sin(PI * s) * 0.98 - 0.04;
	float arc = cos(max(el, 0.0));
	sun_axis = normalize(vec3(cos(az) * arc, el, sin(az) * arc * 0.85 + 0.32));
	float m = clamp(mod(h - 18.0, 24.0) / 12.0, 0.0, 1.0);
	float ma = mix(0.28, 2.86, m);
	float me = sin(m * PI) * 0.80 + 0.04;
	moon_axis = normalize(vec3(cos(ma) * cos(me), me, sin(ma) * cos(me) * 0.82 + 0.36));
	float rain = max(closed, smoothstep(0.35, 1.0, overcast));
	vec3 top;
	vec3 low;
	vec3 ink;
	cloud_palette(weights, rain, top, low, ink);   // a varying cannot be an out parameter
	cloud_top = top;
	cloud_bottom = low;
	cloud_ink = ink;
}

float seed(vec3 index) {
	vec3 p = fract(index * vec3(0.1031, 0.11369, 0.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

// One belt of clouds round the sky, one cloud to a cell. Each is laid flat on its own patch of sky,
// facing the eye, so it keeps its drawn shape at any height. tilt is the cosine and sine of how
// high the belt is. A cloud always fits in its cell: size, sway and the number of cells go together.
// Neighbours are different drawings. Both eyes see a cloud in the same direction, infinitely far off.
vec4 belt(vec3 d, float turn, float cells, vec2 tilt, float size, vec2 sway, float first, float px, out float unit) {
	float column = turn * cells;
	float id = mod(floor(column), cells);
	float n = seed(vec3(id, cells, 0.37 + first));
	float j = fract(31.7 * n);
	float a = (fract(column) - 0.5) * TAU / cells;
	float reach = length(d.xz);
	float ahead = reach * cos(a);
	float scale = size * (0.68 + 0.32 * fract(57.3 * n));
	unit = px / scale;
	float depth = ahead * tilt.x + d.y * tilt.y;
	vec2 p = vec2(reach * sin(a), d.y * tilt.x - ahead * tilt.y) / max(depth, 0.05);
	p = (p - (vec2(j, n) - 0.5) * sway) / scale;
	p.x *= j < 0.5 ? -1.0 : 1.0;
	// The outline breathes. TIME starts again each hour, after whole numbers of waves.
	p += 0.0055 * sin(p.yx * vec2(7.0, 5.0) + film_seconds() * TAU * vec2(150.0, 110.0) / 3600.0 + n * TAU);
	if (depth < 0.05 || abs(p.x) > 1.0 || abs(p.y) > 0.5) {
		return vec4(-CLOUD_RANGE);
	}
	return cloud_field(p, mod(id * 3.0 + first, 8.0), unit);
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
	// How much sky a pixel covers. The direction has no jumps, so neither does this.
	float px = max(length(dFdx(d)), length(dFdy(d)));
	float day = weights.x;
	float dusk = weights.y;
	float night = weights.z;
	float rain = max(closed, smoothstep(0.35, 1.0, overcast));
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

	if (d.y > 0.004 && y < 0.955) {
		float turn = atan(d.z, abs(d.x) < 0.000001 ? 0.000001 : d.x) / TAU + 0.5;
		float gust = dot(cyclone.xy, vec2(0.018, 0.009));
		// Higher clouds cross faster. Whole turns an hour, because TIME starts again each hour.
		float hours = film_seconds() / 3600.0;
		float thin = 1.0 - 0.38 * night;
		float unit;
		vec4 f;
		vec4 paint;
		if (y < 0.36) {
			f = belt(d, turn + 0.013 + hours + gust * 0.4, 14.0, vec2(0.982, 0.191), 0.196, vec2(0.035, 0.05), 5.0, px, unit);
			paint = cloud_paint(f, unit, 1.0, cloud_top, cloud_bottom, cloud_ink);
			// Far off, a cloud takes on the colour of the air in front of it.
			sky = mix(sky, mix(paint.rgb, sky, 0.36), paint.a * thin);
		}
		if (y > 0.17 && y < 0.68) {
			f = belt(d, turn + 0.039 + 2.0 * hours + gust, 8.0, vec2(0.899, 0.438), 0.338, vec2(0.035, 0.13), 0.0, px, unit);
			paint = cloud_paint(f, unit, 1.0, cloud_top, cloud_bottom, cloud_ink);
			sky = mix(sky, mix(paint.rgb, sky, 0.08), paint.a * thin);
		}
		if (y > 0.52) {
			f = belt(d, turn + 0.127 + 3.0 * hours - gust * 0.56, 5.0, vec2(0.616, 0.788), 0.345, vec2(0.05, 0.10), 2.0, px, unit);
			paint = cloud_paint(f, unit, 1.0, cloud_top, cloud_bottom, cloud_ink);
			sky = mix(sky, paint.rgb, paint.a * thin);
		}
		if (rain > 0.01) {
			// The storm front swells out of nothing as the sky closes in.
			float swell = cyclone.z * 0.012 - (1.0 - rain) * 0.2;
			if (y < 0.47) {
				f = belt(d, turn + 0.071 + hours + gust * 0.8, 10.0, vec2(0.961, 0.276), 0.275, vec2(0.02, 0.05), 6.0, px, unit);
				f.r += swell;
				paint = cloud_paint(f, unit, 1.0, cloud_top, cloud_bottom, cloud_ink);
				sky = mix(sky, mix(paint.rgb, sky, 0.22), paint.a * thin);
			}
			if (y > 0.31 && y < 0.87) {
				f = belt(d, turn + 0.219 + 2.0 * hours + gust * 1.31, 6.0, vec2(0.788, 0.616), 0.40, vec2(0.02, 0.06), 5.0, px, unit);
				f.r += swell;
				paint = cloud_paint(f, unit, 1.0, cloud_top, cloud_bottom, cloud_ink);
				sky = mix(sky, paint.rgb, paint.a * thin);
			}
		}
	}

	if (showers > 0.01 && y < 0.34 && d.y > -0.02) {
		// Distant showers: slanting flat shafts from the cloud base to the hills, one denser than the next.
		float turn = atan(d.z, abs(d.x) < 0.000001 ? 0.000001 : d.x) / TAU + 0.5;
		float hours = film_seconds() / 3600.0;
		float shafts = 0.0;
		for (int i = 0; i < 2; i++) {
			float cells = i == 0 ? 9.0 : 17.0;
			float column = (turn + float(i + 1) * hours + y * (0.05 + 0.03 * float(i))) * cells;
			float n = seed(vec3(mod(floor(column), cells), cells, 4.7));
			float across = abs(fract(column) - 0.5);
			float half_width = (0.16 + 0.26 * n) * step(0.35, n);
			// Torn at the edges, where single veils of rain hang apart.
			float veil = 0.05 * sin(fract(column) * 71.0) * sin(fract(column) * 29.0 + n * 9.0);
			float w = fwidth(column);
			if (w < 0.5) {
				shafts = max(shafts, (1.0 - smoothstep(-w, w + 0.012, across - half_width - veil)) * (i == 0 ? 1.0 : 0.6));
			}
		}
		float drop = 1.0 - smoothstep(0.18, 0.34, y);
		sky = mix(sky, cloud_bottom * 0.62, shafts * drop * showers * 0.55);
	}
	if (rainbow > 0.01 && y < 0.62) {
		// Seven flat bands opposite the sun. Its middle stays just under the hills however high the sun is.
		vec3 heart = normalize(vec3(-sun_axis.x, -0.08, -sun_axis.z + 0.0001));
		float band = (acos(clamp(dot(d, heart), -1.0, 1.0)) - 0.565) / 0.105;
		if (band > 0.0 && band < 1.0) {
			float n = floor(band * 6.0);
			vec3 hue = n < 1.0 ? vec3(0.36, 0.13, 0.60) : n < 2.0 ? vec3(0.08, 0.26, 0.80) : n < 3.0 ? vec3(0.07, 0.62, 0.32)
					: n < 4.0 ? vec3(1.0, 0.80, 0.10) : n < 5.0 ? vec3(1.0, 0.36, 0.06) : vec3(0.84, 0.05, 0.09);
			float edge = smoothstep(0.0, 0.05, band) * (1.0 - smoothstep(0.95, 1.0, band));
			sky = mix(sky, hue, 0.62 * edge * rainbow * smoothstep(0.0, 0.05, d.y) * (1.0 - 0.35 * smoothstep(0.25, 0.6, y)));
		}
	}
	if (snow_air > 0.0) {
		// Snow throws light back up into the cloud bank. Let the
		// daylight or a deep blue night show through at the zenith.
		vec3 haze = mix(vec3(0.48, 0.60, 0.76), vec3(0.20, 0.30, 0.48), rise);
		haze *= 1.0 - 0.90 * night - 0.25 * dusk;
		sky = mix(sky, haze, min(1.0, snow_air * (1.35 - 0.40 * rise)));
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
