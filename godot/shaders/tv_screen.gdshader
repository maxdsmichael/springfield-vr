// The TV's picture tube. This is the material of the tube itself (the bulging glass of the game's model,
// split out as "tv screen" by the room spec), so the picture curves with it and sits behind the bezel.
// mode 0 = off (dark glass), 1 = episode, 3 = snow.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D tex : source_color, filter_linear;
uniform int mode = 0;
uniform float detune = 0.0;     // the antennas: 0 = tuned in, 1 = lost in snow
uniform float collapse = 0.0;   // switching off: 0 = full picture, 1 = squeezed to a line, 2 = to a dot, 3 = gone

vec3 snow(vec2 uv) {
	vec2 cell = floor(uv * vec2(160.0, 120.0));
	return vec3(fract(sin(dot(cell, vec2(12.9898, 78.233)) + TIME * 37.0) * 43758.5453));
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
		c = mix(c, vec3(1.0), smoothstep(0.0, 1.5, collapse) * 0.9);
		c = mix(c, glass, smoothstep(2.0, 3.0, collapse));
	}
	// Old tubes are darker toward the edge of the glass.
	vec2 p = (UV - 0.5) * 2.0;
	ALBEDO = c * (1.0 - 0.25 * pow(max(abs(p.x), abs(p.y)), 4.0));
}
