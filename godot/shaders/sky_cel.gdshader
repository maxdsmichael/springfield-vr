// 360-degree cel-shaded Springfield sky for outdoor domes, window views and the open garage driveway.
// Draws a horizon-to-zenith cel gradient, fluffy cartoon clouds, a cel-inked golden Sun arcing across the
// southern daytime sky, a cel-inked Crescent Moon and twinkling starfield at night, and nuclear-orange
// sky flashes when Homer's Treehouse of Horror barbecue fireball erupts.
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/dice.gdshaderinc"

uniform float hour = 13.2;                                             // 0..24 solar hour
uniform float overcast = 0.0;
uniform vec3 cyclone = vec3(0.0); // wind displacement on the sky and strength of this rain band
uniform sampler2D clouds_tex : source_color, hint_default_black;       // front-porch sky.png on domes
uniform float has_clouds_tex = 0.0;
uniform vec3 sky_flash = vec3(0.0);                                    // additive fireball flash colour
uniform float moon_phase = -0.48;                                     // how much is lit: under -1 none, over 1 all (House.set_moon_date)
uniform float moon_waning = 0.0;                                      // 1 after full moon: lit on the other side, the left seen from the north
uniform vec2 strike_dir = vec2(0.0, 1.0);
varying flat vec3 sun_dir;
varying flat vec3 moon_dir;
varying flat vec3 weights;
varying flat vec3 horizon;
varying flat vec3 middle;
varying flat vec3 zenith;
varying flat vec3 cloud_light;
varying flat vec3 cloud_shade;

// Soft procedural cloud band for window panes and backdrops that don't pack sky.png.
float window_clouds(vec3 dir) {
	float elev = clamp(dir.y, 0.0, 1.0);
	float band = smoothstep(0.04, 0.16, elev) * (1.0 - smoothstep(0.36, 0.58, elev));
	if (band <= 0.001) {
		return 0.0;
	}
	float az = atan(dir.z, dir.x);
	float p1 = sin(az * 5.0 + 1.2) * 0.5 + 0.5;
	float p2 = sin(az * 11.0 - 0.7 + elev * 8.0) * 0.5 + 0.5;
	float puff = smoothstep(0.46, 0.72, p1 * 0.62 + p2 * 0.38);
	return puff * band;
}

// A face of the unit cube gives each star a complete cell. A 3D grid
// cut stars into slivers where its edges intersected the sky sphere.
// A star stands anywhere in its cell, or the night sky looks like graph
// paper. The cells are twice as tall as wide, with room for a whole star
// up and down, and every column of them starts at a height of its own. So
// only the two nearest columns are asked.
vec3 star_field(vec3 dir, vec3 sky, float fade) {
	vec3 a = abs(dir);
	vec3 face = a.y >= max(a.x, a.z) ? dir.xzy : (a.x > a.z ? dir.zyx : dir);
	float side = (a.y >= max(a.x, a.z) ? 3.0 : (a.x > a.z ? 2.0 : 1.0)) * sign(face.z);
	vec2 grid = face.xy * (74.0 / abs(face.z));
	for (int i = 0; i < 2; i++) {
		float column = floor(grid.x - 0.5) + float(i);
		float start = fract(column * column * 0.618);
		vec2 cell = vec2(column + 200.0 * side, floor(grid.y * 0.5 + start));
		vec3 own = dice(cell);
		vec2 at = vec2(column + own.x, 2.0 * (cell.y - start) + mix(0.47, 1.53, own.y));
		vec2 p = abs(grid - at);
		// No star reaches farther than this. Few pixels have to go on.
		if (own.z < 0.140 && p.x + p.y < 0.47) {
			// A cell near a cube corner covers less sky. Thin those stars out, and keep
			// them off the edges of a face, which would cut them.
			float density = 0.140 * pow(1.0 + dot(at, at) / 5476.0, -1.5);
			if (own.z < density && max(abs(at.x), abs(at.y)) < 73.5) {
				vec3 look = dice(cell + vec2(0.0, 1000.0));
				float small = look.x;
				float twinkle = 0.82 + 0.18 * sin(TIME * (0.45 + look.y * 0.52) + look.z * TAU);
				float core = 1.0 - smoothstep(0.05, 0.31 - 0.14 * small, length(p));
				if (own.z < density * 0.07) {
					float sparkle = min(p.x, p.y) * 3.0 + max(p.x, p.y);
					core = max(core, 1.0 - smoothstep(0.14, 0.47, sparkle));
				}
				vec3 cream = mix(vec3(1.0, 0.94, 0.78), vec3(0.80, 0.90, 1.0), small);
				sky = mix(sky, cream, core * fade * twinkle);
			}
		}
	}
	return sky;
}

// Clock, palette and orbital calculations are constant across both eyes.
// A zero direction also switches off the disc below the horizon.
void vertex() {
	// Day / sunset / night weights from solar hour (0..24).
	float h = mod(hour, 24.0);
	float day_w = smoothstep(5.6, 7.6, h) * (1.0 - smoothstep(17.2, 19.6, h));
	float dawn_w = smoothstep(4.8, 6.4, h) * (1.0 - smoothstep(6.4, 8.2, h));
	float dusk_w = smoothstep(16.8, 18.5, h) * (1.0 - smoothstep(18.5, 20.3, h));
	float twilight_w = clamp(dawn_w + dusk_w, 0.0, 1.0);
	float night_w = clamp(1.0 - day_w - twilight_w * 0.65, 0.0, 1.0);

	weights = vec3(day_w, twilight_w, night_w);
	vec3 w = weights / max(day_w + twilight_w + night_w, 0.001);
	horizon = vec3(0.68, 0.87, 0.97)*w.x + vec3(1.0, 0.64, 0.39)*w.y + vec3(0.13, 0.17, 0.33)*w.z;
	middle = vec3(0.48, 0.76, 0.94)*w.x + vec3(0.77, 0.39, 0.55)*w.y + vec3(0.074, 0.10, 0.24)*w.z;
	zenith = vec3(0.33, 0.61, 0.90)*w.x + vec3(0.22, 0.19, 0.45)*w.y + vec3(0.03, 0.04, 0.13)*w.z;
	cloud_light = vec3(1.0)*w.x + vec3(1.0, 0.81, 0.60)*w.y + vec3(0.23, 0.29, 0.48)*w.z;
	cloud_shade = vec3(0.81, 0.90, 0.99)*w.x + vec3(0.90, 0.56, 0.50)*w.y + vec3(0.13, 0.17, 0.32)*w.z;
	float sun_phase = (h - 6.0) / 13.0;
	sun_dir = vec3(0.0);
	if (sun_phase > -0.08 && sun_phase < 1.08) {
		float az = mix(0.18, 2.96, clamp(sun_phase, 0.0, 1.0));
		float el = sin(clamp(sun_phase, 0.0, 1.0) * PI) * 0.98 - 0.04;
		float lateral = cos(max(el, 0.0));
		sun_dir = normalize(vec3(cos(az) * lateral, el, sin(az) * lateral * 0.85 + 0.32));
	}
	float night_clock = mod(h - 18.0, 24.0);
	moon_dir = vec3(0.0);
	if (night_clock < 12.5) {
		float mp = clamp(night_clock / 12.0, 0.0, 1.0);
		float maz = mix(0.28, 2.86, mp);
		float mel = sin(mp * PI) * 0.80 + 0.04;
		moon_dir = normalize(vec3(cos(maz) * cos(mel), mel, sin(maz) * cos(mel) * 0.82 + 0.36));
	}
}

void fragment() {
	vec3 dir = mat3(INV_VIEW_MATRIX) * -VIEW;
	float elev = clamp(dir.y, -0.15, 1.0);
	float up_t = max(elev, 0.0);
	float twilight_w = weights.y;
	float night_w = weights.z;
	float sun_dot = dot(dir, sun_dir);
	float aureole = smoothstep(0.26, 1.0, sun_dot);
	vec3 sky = mix(horizon, middle, min(up_t * 2.86, 1.0));
	sky = mix(sky, zenith, max(0.0, (up_t - 0.35) / 0.65));
	// Warm the sunset side. The opposite horizon falls into mauve.
	sky += vec3(0.20, 0.145, 0.042) * twilight_w * (aureole - 0.3) * (1.0 - up_t);

	// Twinkling cel stars in the upper hemisphere at twilight/night.
	if (overcast < 0.72 && night_w > 0.05 && elev > 0.04) {
		sky = star_field(dir, sky, night_w * smoothstep(0.04, 0.18, elev));
	}

	// Sun arc: rises in East (+X) at 6:00, peaks in South (+Z, 56 deg up) at 12:30, sets in West (-X) at 19:00.
	vec3 ink_col = vec3(0.10, 0.063, 0.063);
	if (overcast < 0.72) {
		// Skip the halo and strokes for most of the sky.
		if (sun_dot > 0.978) {   // cos(0.21)
			float d = length(dir - sun_dir);
			float horizon_vis = smoothstep(-0.04, 0.05, dir.y) * smoothstep(-0.06, 0.04, sun_dir.y);
			vec3 sun_fill = mix(vec3(1.0, 0.52, 0.20), vec3(1.0, 0.91, 0.28), clamp(sun_dir.y * 1.8, 0.0, 1.0));
			float halo = (1.0 - smoothstep(0.075, 0.20, d)) * 0.30;
			sky += sun_fill * halo * horizon_vis;
			// Eight short strokes, each with a rounded tip.
			vec3 right = normalize(vec3(sun_dir.z, 0.0, -sun_dir.x));
			vec2 ray = abs(vec2(dot(dir, right), dot(dir, cross(sun_dir, right))));
			float stroke = length(vec2(min(ray.x, ray.y), max(ray.x, ray.y) - clamp(max(ray.x, ray.y), 0.088, 0.106)));
			ray = vec2((ray.x - ray.y) * 0.7071, (ray.x + ray.y) * 0.7071);
			stroke = min(stroke, length(vec2(ray.x, ray.y - clamp(ray.y, 0.088, 0.099))));
			sky = mix(sky, sun_fill, (1.0 - smoothstep(0.003, 0.006, stroke)) * horizon_vis);
			float outer = 1.0 - smoothstep(0.068, 0.073, d);
			float inner = 1.0 - smoothstep(0.059, 0.063, d);
			sky = mix(sky, ink_col, (outer - inner) * horizon_vis);
			sky = mix(sky, sun_fill, inner * horizon_vis);
		}
	}

	// Crescent Moon arc: rises in ESE at 18:00, peaks in South (+Z, 46 deg up) around midnight, sets at 6:00.
	if (overcast < 0.72) {
		float moon_dot = dot(dir, moon_dir);
		if (moon_dot > 0.98384 && dir.y > -0.02) {
			float md = length(dir - moon_dir);
			vec3 right = normalize(vec3(moon_dir.z, 0.0, -moon_dir.x));
			vec2 point = vec2(dot(dir, right), dot(dir, cross(moon_dir, right)));
			// A waning moon is the waxing one seen in a mirror, tilt and all: mirrored before the tilt.
			point.x = moon_waning > 0.5 ? -point.x : point.x;
			point = mat2(vec2(0.94, -0.342), vec2(0.342, 0.94)) * point;
			float width = sqrt(max(0.0, 0.055 * 0.055 - point.y * point.y));
			float lit = moon_phase * width - point.x;
			float m_vis = smoothstep(0.0, 0.08, dir.y) * clamp(night_w + twilight_w * 0.6, 0.0, 1.0);
			float m_halo = (1.0 - smoothstep(0.055, 0.15, md)) * 0.22;
			// Even the unlit part of the moon hides the stars behind it.
			vec3 unlit = mix(vec3(0.13, 0.17, 0.33), vec3(0.03, 0.04, 0.13), up_t);
			sky = mix(sky, unlit, night_w * (1.0 - smoothstep(0.056, 0.11, md)));
			sky += vec3(0.75, 0.84, 1.0) * m_halo * m_vis;
			float disc = 1.0 - smoothstep(0.052, 0.056, md);
			float crescent = disc * smoothstep(-0.002, 0.002, lit);
			float rim = (1.0 - smoothstep(0.056, 0.061, md)) * smoothstep(-0.007, -0.003, lit);
			sky = mix(sky, ink_col, rim * m_vis);
			sky = mix(sky, vec3(1.0, 0.96, 0.74), crescent * m_vis);
		}
	}

	// Fluffy cartoon clouds (from dome sky.png or procedural window band), tinted by time of day & fireball flash.
	float cloud_mask = 0.0;
	float crown = smoothstep(0.14, 0.30, elev);
	if (has_clouds_tex > 0.5) {
		vec3 tex_c = texture(clouds_tex, UV).rgb;
		// sky.png background is #8FC9F0 (blue > red); white/shaded clouds have much higher red channel.
		// The texture is soft. A second offset sample gives each puff
		// its own scalloped lower shelf, even near the zenith.
		cloud_mask = smoothstep(0.70, 0.82, tex_c.r);
		float below = texture(clouds_tex, UV + vec2(0.002, 0.008)).r;
		crown = smoothstep(0.73, 0.87, below);
	} else {
		cloud_mask = window_clouds(dir);
	}
	// A cool base under a pale crown, with a peach rim facing a low sun.
	vec3 cloud_col = mix(cloud_shade, cloud_light, crown);
	float lining = aureole * twilight_w * (1.0 - smoothstep(0.62, 1.0, cloud_mask));
	cloud_col += vec3(0.15, 0.15, 0.08) * lining + sky_flash * 1.15;
	sky = mix(sky, min(cloud_col, vec3(1.0)), cloud_mask * 0.92);
	if (overcast > 0.0) {
		// Two shelves of scalloped cloud. The soft lower horizon stays
		// readable behind the roofline, even in a downpour at night.
		float roll = sin(dir.x * 11.0 + dir.z * 6.0 + TIME * 0.046);
		float scallop = sin(dir.z * 21.0 - dir.x * 16.0 + TIME * 0.075);
		float front = elev + roll * 0.065 + scallop * 0.036 + 0.05 * cloud_mask;
		float shade = 0.13 * smoothstep(0.16, 0.18, front) + 0.17 * smoothstep(0.39, 0.415, front);
		vec3 bank = mix(vec3(0.74, 0.81, 0.87), vec3(0.31, 0.39, 0.54), up_t);
		bank *= (1.0 - shade) * (1.0 - 0.34 * smoothstep(0.68, 1.0, overcast));
		bank *= mix(vec3(1.0), vec3(0.22, 0.27, 0.45), night_w);
		if (cyclone.z > .001) {
			// A high shelf and a low scalloped bank pass at different
			// speeds. Use the sight line so window cards match the dome.
			vec2 q = dir.xz / (.35 + max(elev, .0)) - cyclone.xy;
			float sheet = .56 * sin(dot(q, vec2(4.1, 2.2))) + .31 * sin(dot(q, vec2(2.7, -6.0))) + .13 * sin(10.0*q.x);
			vec2 low = q - .35 * cyclone.xy;
			float crest = .23 + .057 * sin(8.0*low.x + 1.8 * sin(low.y*3.4)) + .054 * sin(low.y*5.4);
			float ragged = smoothstep(crest - .012, crest + .009, elev);
			float lining = ragged * (1.0 - smoothstep(crest + .012, crest + .032, elev));
			float ink = .16 * smoothstep(-.43,-.36,sheet) + .22 * smoothstep(.22,.31,sheet);
			bank *= mix(vec3(1.0), vec3(.75,.84,.99) * (1.0 - ink - .18*ragged + .43*lining), cyclone.z);
		}
		sky = mix(sky, bank, smoothstep(0.1, 0.81, overcast));
		// Only a blue flash has a fork. Keep the barbecue's warm flash.
		if (overcast > 0.99 && sky_flash.b > sky_flash.r && sky_flash.b > 0.17
				&& dot(dir.xz, strike_dir) > 0.58 && elev > -0.14 && elev < 0.78) {
			float x = dot(dir.xz, vec2(strike_dir.y, -strike_dir.x));
			float wiggle = 0.055 * abs(fract(elev * 6.1) - 0.5) + 0.018 * abs(fract(elev * 21.0) - 0.5);
			float bend = 0.25 * abs(elev - 0.42) - 0.53 * abs(elev - 0.31) + 0.45 * abs(elev - 0.26);
			float fork = abs(x + wiggle - bend);
			if (elev < 0.31) {
				fork = min(fork, abs(x + wiggle - bend - (0.31 - elev) * 0.47) * 1.8);
			}
			float glow = (1.0 - smoothstep(0.30, 0.78, elev)) * smoothstep(0.17, 0.66, sky_flash.b);
			sky += vec3(0.8, 0.91, 1.0) * glow * (1.0 - smoothstep(0.001, 0.007, fork));
		}
	}

	// Nuclear-orange horizon & sky wash during the Treehouse of Horror BBQ fireball!
	float flash_hor = mix(1.25, 0.45, up_t);
	ALBEDO = clamp(sky + sky_flash * flash_hor, vec3(0.0), vec3(1.0));
}
