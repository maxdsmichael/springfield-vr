// A lit lamp of a family car, on the PC (godot/behaviours/marges_car.gd). The bowl and the ribs that the car is drawn with
// stay to be seen: they are brightest at the bulb, and darker where they turn away.
shader_type spatial;
render_mode unshaded;

uniform vec4 lamps[4];                                        // the middle of each lamp in the part's own frame, and its radius
uniform vec3 core : source_color = vec3(1.0, 0.90, 0.66);     // the colour by the bulb
uniform vec3 edge : source_color = vec3(0.80, 0.50, 0.22);    // and at the rim

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float away = 9.0;
	for (int i = 0; i < 4; i++) {
		if (lamps[i].w > 0.0) {
			away = min(away, length((at.xy - lamps[i].xy) * vec2(1.0, 1.15)) / lamps[i].w);
		}
	}
	float turned = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float bulb = exp(-away * away * 7.0);
	float ring = 0.90 + 0.10 * sin(away * 21.0);              // the bowl is pressed in rings
	vec3 bowl = mix(core * 0.92, edge * 0.8, smoothstep(0.12, 1.0, away)) * ring * mix(0.50, 1.05, turned * turned);
	ALBEDO = mix(bowl, min(core * 1.35 + 0.12, vec3(1.3)), bulb);
}
