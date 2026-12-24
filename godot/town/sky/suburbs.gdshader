// Town dome. The atmosphere is drawn here, so the street's distance fog
// must not wash out the entire kilometre-wide shell.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders/clouds.gdshaderinc"
#include "res://shaders/film_clock.gdshaderinc"
#include "res://shaders/dice.gdshaderinc"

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
varying flat float bolt;     // how bright the lightning still is, 0 to 1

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
	// A storm by night is blue, never black: the clouds have to show, and the rooftops against them.
	float dark = rain * weights.z;
	cloud_top = mix(top, vec3(0.062, 0.088, 0.205), dark);
	cloud_bottom = mix(low, vec3(0.030, 0.044, 0.120), dark);
	cloud_ink = mix(ink, vec3(0.010, 0.014, 0.046), dark);
	// The barbecue lights the same sky, in orange.
	// No bolt without a cloud: the flash fades for a moment after the weather has been changed.
	bolt = sky_flash.b > sky_flash.r ? clamp(sky_flash.b / 0.86, 0.0, 1.0) * smoothstep(0.2, 0.5, overcast) : 0.0;
}

float seed(vec3 index) {
	vec3 p = fract(index * vec3(0.1031, 0.11369, 0.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

// Cells of uneven width round the sky, or whatever stands in them keeps one distance all the way round.
// x: which cell this column is in. y: its middle. z: half its width, 0.25 to 0.75.
vec3 uneven(float column, float cells, float which) {
	float id = floor(column);
	float left = id - 0.25 + 0.5 * seed(vec3(mod(id, cells), cells, which));
	float right = id + 0.75 + 0.5 * seed(vec3(mod(id + 1.0, cells), cells, which));
	if (column < left) {
		id -= 1.0;
		right = left;
		left = id - 0.25 + 0.5 * seed(vec3(mod(id, cells), cells, which));
	} else if (column >= right) {
		id += 1.0;
		left = right;
		right = id + 0.75 + 0.5 * seed(vec3(mod(id + 1.0, cells), cells, which));
	}
	return vec3(mod(id, cells), 0.5 * (left + right), 0.5 * (right - left));
}

// One belt of clouds round the sky, one cloud to a cell. Each is laid flat on its own patch of sky,
// facing the eye, so it keeps its drawn shape at any height. tilt is the cosine and sine of how
// high the belt is. A cloud always fits in its cell, and stands anywhere in the room that is left.
// Neighbours are different drawings. Both eyes see a cloud in the same direction, infinitely far off.
vec4 belt(vec3 d, float turn, float cells, vec2 tilt, float size, float bob, float first, float px, out float unit) {
	float column = turn * cells;
	vec3 cell = uneven(column, cells, 53.0 + first);
	float id = cell.x;
	vec3 own = dice(vec2(id + 40.0 * cells, 831.0 + first));
	float n = own.x;
	float wide = cell.z * TAU / cells - 0.012;
	float scale = min(size * (0.68 + 0.32 * own.y), tilt.x * sin(wide));
	float room = wide - asin(scale / tilt.x);
	float a = (column - cell.y) * TAU / cells - room * (2.0 * own.z - 1.0);
	float reach = length(d.xz);
	float ahead = reach * cos(a);
	unit = px / scale;
	float depth = ahead * tilt.x + d.y * tilt.y;
	vec2 p = vec2(reach * sin(a), d.y * tilt.x - ahead * tilt.y) / max(depth, 0.05);
	p = (p - vec2(0.0, (n - 0.5) * bob)) / scale;
	p.x *= fract(own.z * 31.7) < 0.5 ? -1.0 : 1.0;
	// The outline breathes. TIME starts again each hour, after whole numbers of waves.
	p += 0.0055 * sin(p.yx * vec2(7.0, 5.0) + film_seconds() * TAU * vec2(150.0, 110.0) / 3600.0 + n * TAU);
	if (depth < 0.05 || abs(p.x) > 1.0 || abs(p.y) > 0.5) {
		return vec4(-CLOUD_RANGE);
	}
	return cloud_field(p, mod(id * 3.0 + first, 8.0), unit);
}

// Lightning stands behind the clouds. It lights a rim just inside the drawn line and shows
// dimly through the rest.
vec4 backlit(vec4 paint, vec4 f, float behind) {
	float rim = smoothstep(0.006, 0.010, f.r) * (1.0 - smoothstep(0.012, 0.028, f.r));
	paint.rgb = mix(paint.rgb, vec3(0.13, 0.16, 0.37), 0.35 * behind);
	paint.rgb = mix(paint.rgb, vec3(0.62, 0.73, 1.0), rim * behind * behind);
	return paint;
}

// A bolt is drawn with a pen: straight strokes from corner to corner, and other corners with every
// strike. x: how far it stands aside at this height. y: how much that stroke leans.
vec2 stroke(float y, float corners, float reach, float turn) {
	float at = y * corners;
	float n = floor(at);
	float a = (seed(vec3(n, turn, 3.1)) - 0.5) * reach;
	float b = (seed(vec3(n + 1.0, turn, 3.1)) - 0.5) * reach;
	return vec2(mix(a, b, fract(at)), (b - a) * corners);
}

vec3 stars(vec3 d, vec3 sky, float fade) {
	// Cells on the largest face of the direction cube, with room for one star in each. A star stands anywhere
	// in its cell, or the night sky looks like graph paper, so the four nearest cells are asked.
	vec3 a = abs(d);
	vec3 face = a.y >= max(a.x, a.z) ? d.xzy : (a.x > a.z ? d.zyx : d);
	float id = (a.y >= max(a.x, a.z) ? 3.0 : (a.x > a.z ? 2.0 : 1.0)) * sign(face.z);
	vec2 tile = face.xy * (40.0 / abs(face.z));
	for (int i = 0; i < 4; i++) {
		vec2 cell = floor(tile - 0.5) + vec2(float(i % 2), float(i / 2));
		float roll = seed(vec3(cell, id));
		if (roll < 0.094) {
			vec3 own = dice(cell + vec2(100.0 * id, 0.0));
			vec2 at = cell + own.xy;
			// Fewer towards the corners of the cube, where a cell covers less sky. None on an edge, which would cut it.
			float chance = 0.094 * pow(1.0 + dot(at, at) / 1600.0, -1.5);
			if (roll < chance && max(abs(at.x), abs(at.y)) < 39.58) {
				vec2 p = abs(tile - at);
				float glow = 1.0 - smoothstep(0.022, 0.17 + 0.078 * own.z, length(p));
				if (roll < chance * 0.075) {
					glow = max(glow, 1.0 - smoothstep(0.13, 0.42, max(p.x, p.y) + 3.0 * min(p.x, p.y)));
				}
				sky = mix(sky, mix(vec3(0.55, 0.76, 1.0), vec3(1.0, 0.90, 0.64), own.z), glow * fade);
			}
		}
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
	storm = mix(storm, mix(vec3(0.052, 0.076, 0.185), vec3(0.014, 0.021, 0.070), rise), night);
	sky = mix(sky, storm, rain);
	float behind = 0.0;
	if (bolt > 0.0) {
		behind = bolt * smoothstep(-0.35, 1.0, dot(d.xz, strike_dir) / max(length(d.xz), 0.001));
		sky = mix(sky, vec3(0.27, 0.34, 0.70), 0.62 * behind * behind * (1.0 - 0.55 * y));
	}
	float open = 1.0;      // of the clouds and the moon: where stars can be seen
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
		open = smoothstep(0.061, 0.08, r);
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
			f = belt(d, turn + 0.013 + hours + gust * 0.4, 14.0, vec2(0.982, 0.191), 0.196, 0.05, 5.0, px, unit);
			paint = backlit(cloud_paint(f, unit, 1.0, cloud_top, cloud_bottom, cloud_ink), f, behind);
			// Far off, a cloud takes on the colour of the air in front of it.
			sky = mix(sky, mix(paint.rgb, sky, 0.36), paint.a * thin);
			open *= 1.0 - paint.a;
		}
		if (y > 0.17 && y < 0.68) {
			f = belt(d, turn + 0.039 + 2.0 * hours + gust, 8.0, vec2(0.899, 0.438), 0.338, 0.13, 0.0, px, unit);
			paint = backlit(cloud_paint(f, unit, 1.0, cloud_top, cloud_bottom, cloud_ink), f, behind);
			sky = mix(sky, mix(paint.rgb, sky, 0.08), paint.a * thin);
			open *= 1.0 - paint.a;
		}
		if (y > 0.52) {
			f = belt(d, turn + 0.127 + 3.0 * hours - gust * 0.56, 5.0, vec2(0.616, 0.788), 0.345, 0.10, 2.0, px, unit);
			paint = backlit(cloud_paint(f, unit, 1.0, cloud_top, cloud_bottom, cloud_ink), f, behind);
			sky = mix(sky, paint.rgb, paint.a * thin);
			open *= 1.0 - paint.a;
		}
		if (rain > 0.01) {
			// The storm front swells out of nothing as the sky closes in.
			float swell = cyclone.z * 0.012 - (1.0 - rain) * 0.2;
			if (y < 0.47) {
				f = belt(d, turn + 0.071 + hours + gust * 0.8, 10.0, vec2(0.961, 0.276), 0.275, 0.05, 6.0, px, unit);
				f.r += swell;
				paint = backlit(cloud_paint(f, unit, 1.0, cloud_top, cloud_bottom, cloud_ink), f, behind);
				sky = mix(sky, mix(paint.rgb, sky, 0.22), paint.a * thin);
				open *= 1.0 - paint.a;
			}
			if (y > 0.31 && y < 0.87) {
				f = belt(d, turn + 0.219 + 2.0 * hours + gust * 1.31, 6.0, vec2(0.788, 0.616), 0.40, 0.06, 5.0, px, unit);
				f.r += swell;
				paint = backlit(cloud_paint(f, unit, 1.0, cloud_top, cloud_bottom, cloud_ink), f, behind);
				sky = mix(sky, paint.rgb, paint.a * thin);
				open *= 1.0 - paint.a;
			}
		}
	}

	if (night * clear * open > 0.025 && y > 0.05) {
		sky = stars(d, sky, night * clear * open * smoothstep(0.05, 0.24, y));
	}
	if (showers > 0.01 && y < 0.34 && d.y > -0.02) {
		// Distant showers: slanting flat shafts from the cloud base to the hills, one denser than the next.
		float turn = atan(d.z, abs(d.x) < 0.000001 ? 0.000001 : d.x) / TAU + 0.5;
		float hours = film_seconds() / 3600.0;
		float shafts = 0.0;
		for (int i = 0; i < 2; i++) {
			float cells = i == 0 ? 9.0 : 17.0;
			float column = (turn + float(i + 1) * hours + y * (0.05 + 0.03 * float(i))) * cells;
			vec3 cell = uneven(column, cells, 5.7);
			vec3 own = dice(vec2(cell.x + 40.0 * cells, 933.0));
			float wide = 2.0 * cell.z * (0.16 + 0.26 * mix(0.35, 1.0, own.y));
			float inside = column - cell.y - max(cell.z - wide - 0.06, 0.0) * (2.0 * own.z - 1.0);
			float across = abs(inside);
			float half_width = wide * step(0.35, own.x);
			// Torn at the edges, where single veils of rain hang apart.
			float veil = 0.05 * sin(inside * 71.0) * sin(inside * 29.0 + own.x * 9.0);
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
		haze = mix(haze * (1.0 - 0.25 * dusk), mix(vec3(0.075, 0.105, 0.225), vec3(0.030, 0.045, 0.125), rise), night);
		haze = mix(haze, vec3(0.62, 0.36, 0.38), 0.4 * dusk * (1.0 - night) * (1.0 - rise));
		// At the horizon it is as thick as the fog in front of the hills, or they would stand out against it.
		float low_down = (1.0 - smoothstep(0.0, 0.22, y)) * smoothstep(0.1, 0.6, snow_air);
		sky = mix(sky, haze, min(1.0, snow_air * (1.35 - 0.40 * rise) + low_down));
	}
	if (bolt > 0.03 && y < 0.56 && dot(d.xz, strike_dir) > 0.6) {
		vec2 p = vec2(dot(d.xz, vec2(strike_dir.y, -strike_dir.x)) / dot(d.xz, strike_dir), y);
		float turn = floor(strike_dir.x * 97.0);
		// It thins as it dies, and it tapers towards the hills. Measured square to the stroke, a flat one
		// is no thicker than a steep one.
		float nib = (0.0026 + 0.0085 * y) * (0.35 + 0.65 * bolt);
		vec2 main = stroke(y, 13.0, 0.13, turn);
		float line = abs(p.x - main.x) / sqrt(1.0 + main.y * main.y) / nib;
		for (int i = 0; i < 2; i++) {
			// Two thinner arms leave the bolt, one to each side.
			float side = i == 0 ? 1.0 : -1.0;
			float root = 0.36 - 0.10 * float(i);
			float along = root - y;
			if (along > 0.0 && along < 0.17) {
				vec2 arm = stroke(along, 19.0, 0.07, turn + 11.0 * side);
				float x = stroke(root, 13.0, 0.13, turn).x + side * along * 0.75 + arm.x * smoothstep(0.0, 0.06, along);
				line = min(line, abs(p.x - x) / 1.3 / (nib * mix(0.75, 0.25, along / 0.17)));
			}
		}
		float show = smoothstep(0.03, 0.12, bolt) * (1.0 - smoothstep(0.44, 0.56, y));
		float soft = max(px / nib, 0.12);
		sky += vec3(0.10, 0.13, 0.28) * show * bolt * exp(-line * 0.13);
		sky = mix(sky, vec3(0.016, 0.020, 0.085), show * (1.0 - smoothstep(2.1 - soft, 2.1 + soft, line)));
		sky = mix(sky, vec3(1.0, 1.06, 1.22), show * (1.0 - smoothstep(1.0 - soft, 1.0 + soft, line)));
	}
	sky += sky_flash * (1.0 - step(0.0001, bolt)) * mix(1.25, 0.45, y);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(sky, vec3(0.0))) : sky;
}
