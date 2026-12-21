// The TV's picture tube. This is the material of the tube itself (the bulging glass of the game's model,
// split out as "tv screen" by the room spec), so the picture curves with it and sits behind the bezel.
// mode 0 = off (dark glass), 1 = episode, 3 = snow.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D tex : source_color, filter_linear;
uniform int mode = 0;
uniform float detune = 0.0;     // the antennas: 0 = tuned in, 1 = lost in snow
uniform float collapse = 0.0;   // switching off: 0 = full picture, 1 = squeezed to a line, 2 = to a dot, 3 = gone
uniform float osd_volume = 0.0; // 0..1 volume bar shown briefly on volume changes
uniform float osd_alpha = 0.0;  // 0..1 fade alpha for the retro green OSD
uniform bool polished = false;
uniform vec4 tint : source_color = vec4(1.0);

vec3 snow(vec2 uv) {
	vec2 cell = floor(uv * vec2(160.0, 120.0));
	return vec3(fract(sin(dot(cell, vec2(12.9898, 78.233)) + TIME * 37.0) * 43758.5453));
}

float _vol_glyph(vec2 g) {
	// 3x5 pixel letters "VOL" across a 13x5 grid (x: 0..12, y: 0..4 top-down).
	int x = int(floor(g.x));
	int y = int(floor(g.y));
	if (x < 0 || x > 12 || y < 0 || y > 4) {
		return 0.0;
	}
	int row = 0;
	if (y == 0) row = 17 + 16*0; // manual 13-bit rows encoded directly:
	// V (cols 0..2), space (3), O (cols 4..6), space (7), L (cols 8..10) -> let's use per-letter masks:
	int col = -1;
	int mask = 0;
	if (x <= 2) {
		col = x;
		if (y <= 2) mask = 5;       // 101
		else if (y == 3) mask = 5;  // 101
		else mask = 2;              // 010
	} else if (x >= 4 && x <= 6) {
		col = x - 4;
		if (y == 0 || y == 4) mask = 7; // 111
		else mask = 5;                  // 101
	} else if (x >= 8 && x <= 10) {
		col = x - 8;
		if (y < 4) mask = 1;        // 001 (leftmost col)
		else mask = 7;              // 111
	}
	if (col < 0) {
		return 0.0;
	}
	return float((mask >> col) & 1);
}

void fragment() {
	vec3 glass = vec3(0.16, 0.2, 0.19);
	vec3 c = glass;
	// An old tube switching off: the picture is squeezed flat, then the line shrinks to a dot and fades.
	vec2 squeeze = vec2(1.0 - 0.985 * smoothstep(1.0, 2.0, collapse), 1.0 - 0.99 * smoothstep(0.0, 1.0, collapse));
	vec2 uv = (UV - 0.5) / squeeze + 0.5;
	if (mode != 0 && abs(uv.x - 0.5) < 0.5 && abs(uv.y - 0.5) < 0.5) {
		c = snow(uv);
		if (mode == 1) {
			// Badly tuned: the picture tears sideways, rolls once it is far off, and sinks into snow.
			vec2 at = vec2(uv.x + sin(uv.y * 50.0 + TIME * 9.0) * 0.04 * detune, fract(uv.y + TIME * 0.7 * step(0.5, detune)));
			// The episode is 4:3 and the tube is a little wider: crop a sliver top and bottom, don't stretch.
			c = mix(texture(tex, vec2(at.x, 0.5 + (at.y - 0.5) * 0.94)).rgb, c, detune * 0.9);
		}
		if (osd_alpha > 0.01 && uv.x >= 0.16 && uv.x <= 0.84 && uv.y >= 0.77 && uv.y <= 0.89) {
			c = mix(c, vec3(0.02, 0.08, 0.03), 0.72 * osd_alpha);
			vec2 box_uv = vec2((uv.x - 0.16) / 0.68, (uv.y - 0.77) / 0.12);
			if (box_uv.x >= 0.03 && box_uv.x <= 0.19 && box_uv.y >= 0.20 && box_uv.y <= 0.80) {
				vec2 g = vec2((box_uv.x - 0.03) / 0.16 * 11.0, (box_uv.y - 0.20) / 0.60 * 5.0);
				if (_vol_glyph(g) > 0.5) {
					c = mix(c, vec3(0.18, 1.0, 0.36), osd_alpha);
				}
			} else if (box_uv.x >= 0.22 && box_uv.x <= 0.97 && box_uv.y >= 0.20 && box_uv.y <= 0.80) {
				float bx = (box_uv.x - 0.22) / 0.75 * 14.0;
				float seg_idx = floor(bx);
				float seg_fx = fract(bx);
				if (seg_fx >= 0.14 && seg_fx <= 0.86) {
					bool lit_seg = (seg_idx + 0.5) / 14.0 <= osd_volume + 0.001 && osd_volume > 0.01;
					vec3 seg_col = lit_seg ? vec3(0.16, 1.0, 0.34) : vec3(0.05, 0.24, 0.09);
					c = mix(c, seg_col, osd_alpha);
				}
			}
		}
		c = mix(c, vec3(1.0), smoothstep(0.0, 1.5, collapse) * 0.9);
		c = mix(c, glass, smoothstep(2.0, 3.0, collapse));
	}
	// Old tubes are darker toward the edge of the glass.
	vec2 p = (UV - 0.5) * 2.0;
	if (polished) {
		// A broad curved reflection on the convex tube. Each eye has its own
		// angle, and the reflected light fades as the room goes dark.
		vec3 eye = mat3(INV_VIEW_MATRIX) * VIEW;
		vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
		vec2 shift = vec2(dot(cross(vec3(0.0, 1.0, 0.0), face), eye), -eye.y);
		vec2 q = p - 0.30 * shift;
		q *= 1.0 + 0.18 * q.yx * q.yx;
		float patch = (1.0 - smoothstep(0.14, 0.20, abs(q.x - 0.64)))
				* (1.0 - smoothstep(0.35, 0.44, abs(q.y + 0.38)));
		patch *= smoothstep(0.0, 0.024, abs(q.y + 0.32));
		float sheen = smoothstep(0.14, 0.78, -q.y + q.x * 0.16);
		if (mode == 0) {
			c = mix(vec3(0.008, 0.017, 0.032), vec3(0.045, 0.094, 0.105), 0.5 - 0.5 * p.y) * tint.rgb;
		} else {
			// Let the scan lines disappear before they become subpixel.
			float line = uv.y * 240.0;
			float fade = 1.0 - smoothstep(0.18, 0.48, fwidth(line));
			c *= 1.12 + 0.065 * fade * sin(6.283185 * line);
		}
		c += tint.rgb * vec3(0.69, 0.89, 1.0) * (0.08 * patch + 0.038 * sheen) * (mode == 0 ? 1.0 : 0.18);
	}
	ALBEDO = c * (1.0 - 0.25 * pow(max(abs(p.x), abs(p.y)), 4.0));
}
