// 360-degree cel-shaded Springfield sky for outdoor domes, window views and the open garage driveway.
// Draws a horizon-to-zenith cel gradient, fluffy cartoon clouds, a cel-inked golden Sun arcing across the
// southern daytime sky, a cel-inked Crescent Moon and twinkling starfield at night, and nuclear-orange
// sky flashes when Homer's Treehouse of Horror barbecue fireball erupts.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float hour = 13.2;                                             // 0..24 solar hour
uniform float overcast = 0.0;
uniform sampler2D clouds_tex : source_color, hint_default_black;       // front-porch sky.png on domes
uniform float has_clouds_tex = 0.0;
uniform vec3 sky_flash = vec3(0.0);                                    // additive fireball flash colour
uniform float is_window_backdrop = 0.0;                                // 1.0 on standalone indoor window sky cards -> projects ray to 42 m infinity!
uniform vec3 sky_out = vec3(0.0, 0.0, -1.0);

varying vec3 world_pos;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	// Project standalone indoor window sky panels onto a distant 42 m virtual sky horizon so the skybox
	// sits far away in the sky with natural VR stereo depth & parallax instead of looking flat on the glass:
	vec3 sample_pos = world_pos + sky_out * (42.0 * is_window_backdrop);
	vec3 dir = normalize(sample_pos - cam);
	float elev = clamp(dir.y, -0.15, 1.0);
	float up_t = clamp(elev, 0.0, 1.0);

	// Day / sunset / night weights from solar hour (0..24).
	float h = mod(hour, 24.0);
	float day_w = smoothstep(5.6, 7.6, h) * (1.0 - smoothstep(17.2, 19.6, h));
	float dawn_w = smoothstep(4.8, 6.4, h) * (1.0 - smoothstep(6.4, 8.2, h));
	float dusk_w = smoothstep(16.8, 18.5, h) * (1.0 - smoothstep(18.5, 20.3, h));
	float twilight_w = clamp(dawn_w + dusk_w, 0.0, 1.0);
	float night_w = clamp(1.0 - day_w - twilight_w * 0.65, 0.0, 1.0);

	// Horizon and zenith cel palettes.
	vec3 day_hor = vec3(0.62, 0.83, 0.96);
	vec3 day_zen = vec3(0.44, 0.73, 0.93);
	vec3 twi_hor = vec3(0.97, 0.58, 0.36);
	vec3 twi_mid = vec3(0.84, 0.39, 0.52);
	vec3 twi_zen = vec3(0.24, 0.22, 0.46);
	vec3 nig_hor = vec3(0.11, 0.15, 0.30);
	vec3 nig_zen = vec3(0.04, 0.06, 0.16);

	vec3 day_sky = mix(day_hor, day_zen, pow(up_t, 0.75));
	vec3 twi_sky = up_t < 0.35 ? mix(twi_hor, twi_mid, up_t / 0.35) : mix(twi_mid, twi_zen, (up_t - 0.35) / 0.65);
	vec3 nig_sky = mix(nig_hor, nig_zen, pow(up_t, 0.7));

	float sum_w = max(day_w + twilight_w + night_w, 0.001);
	vec3 sky = (day_sky * day_w + twi_sky * twilight_w + nig_sky * night_w) / sum_w;

	// Twinkling cel stars in the upper hemisphere at twilight/night.
	if (overcast < 0.72 && night_w > 0.05 && elev > 0.04) {
		vec3 cell = floor(dir * 135.0);
		vec3 center = normalize(cell + vec3(0.5));
		float rnd = hash13(cell);
		if (rnd > 0.972) {
			float ang = acos(clamp(dot(dir, center), -1.0, 1.0));
			float twinkle = 0.72 + 0.28 * sin(TIME * (1.8 + rnd * 3.0) + rnd * 40.0);
			float core = 1.0 - smoothstep(0.0018, 0.0042, ang);
			float fade = night_w * smoothstep(0.04, 0.18, elev) * twinkle;
			sky = mix(sky, vec3(1.0, 0.98, 0.88), core * fade);
		}
	}

	// Sun arc: rises in East (+X) at 6:00, peaks in South (+Z, 56 deg up) at 12:30, sets in West (-X) at 19:00.
	float sun_phase = (h - 6.0) / 13.0;
	vec3 ink_col = vec3(0.10, 0.063, 0.063);
	if (overcast < 0.72 && sun_phase > -0.08 && sun_phase < 1.08) {
		float az = mix(0.18, 2.96, clamp(sun_phase, 0.0, 1.0));   // +X -> +Z -> -X
		float el = sin(clamp(sun_phase, 0.0, 1.0) * PI) * 0.98 - 0.04;
		vec3 sun_dir = normalize(vec3(cos(az) * cos(max(el, 0.0)), el, sin(az) * cos(max(el, 0.0)) * 0.85 + 0.32));
		float sun_dot = dot(dir, sun_dir);
		// The halo ends 0.20 rad from the sun: past that (most of the sky) nothing below adds anything, so
		// the angle (acos, slow on a phone GPU) is only worked out near the sun.
		if (sun_dot > 0.978) {   // cos(0.21)
			float d = acos(clamp(sun_dot, -1.0, 1.0));
			float horizon_vis = smoothstep(-0.04, 0.05, dir.y) * smoothstep(-0.06, 0.04, sun_dir.y);
			vec3 sun_fill = mix(vec3(1.0, 0.52, 0.20), vec3(1.0, 0.91, 0.28), clamp(sun_dir.y * 1.8, 0.0, 1.0));
			float halo = (1.0 - smoothstep(0.075, 0.20, d)) * 0.30;
			sky += sun_fill * halo * horizon_vis;
			float outer = 1.0 - smoothstep(0.068, 0.073, d);
			float inner = 1.0 - smoothstep(0.059, 0.063, d);
			sky = mix(sky, ink_col, (outer - inner) * horizon_vis);
			sky = mix(sky, sun_fill, inner * horizon_vis);
		}
	}

	// Crescent Moon arc: rises in ESE at 18:00, peaks in South (+Z, 46 deg up) around midnight, sets at 6:00.
	float night_clock = mod(h - 18.0, 24.0);
	if (overcast < 0.72 && night_clock < 12.5) {
		float mp = night_clock / 12.0;
		float maz = mix(0.28, 2.86, clamp(mp, 0.0, 1.0));
		float mel = sin(clamp(mp, 0.0, 1.0) * PI) * 0.80 + 0.04;
		vec3 moon_dir = normalize(vec3(cos(maz) * cos(mel), mel, sin(maz) * cos(mel) * 0.82 + 0.36));
		float moon_dot = dot(dir, moon_dir);
		if (moon_dot > 0.98384 && dir.y > -0.02) {   // within 0.18 rad (cos 0.18): the angle only near the moon
			float md = acos(clamp(moon_dot, -1.0, 1.0));
			vec3 cut_dir = normalize(moon_dir + vec3(0.026, 0.014, -0.008));
			float cd = acos(clamp(dot(dir, cut_dir), -1.0, 1.0));
			float m_vis = smoothstep(0.0, 0.08, dir.y) * clamp(night_w + twilight_w * 0.6, 0.0, 1.0);
			float m_halo = (1.0 - smoothstep(0.055, 0.15, md)) * 0.22;
			sky += vec3(0.75, 0.84, 1.0) * m_halo * m_vis;
			float disc = 1.0 - smoothstep(0.052, 0.056, md);
			float shadow_cut = 1.0 - smoothstep(0.046, 0.050, cd);
			float crescent = clamp(disc - shadow_cut, 0.0, 1.0);
			float rim_outer = 1.0 - smoothstep(0.056, 0.061, md);
			float rim = clamp(rim_outer - disc, 0.0, 1.0) * (1.0 - shadow_cut);
			sky = mix(sky, ink_col, rim * m_vis);
			sky = mix(sky, vec3(1.0, 0.96, 0.74), crescent * m_vis);
		}
	}

	// Fluffy cartoon clouds (from dome sky.png or procedural window band), tinted by time of day & fireball flash.
	float cloud_mask = 0.0;
	if (has_clouds_tex > 0.5) {
		vec3 tex_c = texture(clouds_tex, UV).rgb;
		// sky.png background is #8FC9F0 (blue > red); white/shaded clouds have much higher red channel.
		cloud_mask = clamp((tex_c.r - 0.56) / 0.38, 0.0, 1.0);
	} else {
		cloud_mask = window_clouds(dir);
	}
	vec3 cloud_col = (vec3(1.0, 1.0, 1.0) * day_w + vec3(1.0, 0.74, 0.58) * twilight_w + vec3(0.20, 0.25, 0.44) * night_w) / sum_w;
	cloud_col += sky_flash * 1.15;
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
		sky = mix(sky, bank, smoothstep(0.1, 0.81, overcast));
	}

	// Nuclear-orange horizon & sky wash during the Treehouse of Horror BBQ fireball!
	float flash_hor = mix(1.25, 0.45, up_t);
	ALBEDO = clamp(sky + sky_flash * flash_hor, vec3(0.0), vec3(1.0));
}
