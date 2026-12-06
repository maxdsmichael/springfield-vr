// The TV's picture tube. This is the material of the tube itself (the bulging glass of the game's model,
// split out as "tv screen" by the room spec), so the picture curves with it and sits behind the bezel.
// mode 0 = off (dark glass), 1 = episode, 3 = snow.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D tex : source_color, filter_linear;
uniform int mode = 0;

void fragment() {
	vec3 c = vec3(0.16, 0.2, 0.19);
	if (mode == 1) {
		// The episode is 4:3 and the tube is a little wider: crop a sliver top and bottom, don't stretch.
		c = texture(tex, vec2(UV.x, 0.5 + (UV.y - 0.5) * 0.94)).rgb;
	} else if (mode == 3) {
		vec2 cell = floor(UV * vec2(160.0, 120.0));
		c = vec3(fract(sin(dot(cell, vec2(12.9898, 78.233)) + TIME * 37.0) * 43758.5453));
	}
	// Old tubes are darker toward the edge of the glass.
	vec2 p = (UV - 0.5) * 2.0;
	ALBEDO = c * (1.0 - 0.25 * pow(max(abs(p.x), abs(p.y)), 4.0));
}
