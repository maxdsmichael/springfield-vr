// The live clocks on Town Hall and the cracks round one of them (clock.gd). The spare alpha of the
// vertex paint says what a point belongs to: 1 the dial, .75 the hour hand, .5 the minute hand, .25
// the second hand, 0 a crack. A crack keeps how far it is from the blow in its red.
shader_type spatial;
render_mode specular_disabled;

uniform vec3 hands;                 // radians past twelve: hours, minutes, seconds
uniform float power = 1.0;
uniform float cracked = 0.0;        // how far the cracks have run, 0 to 1
uniform vec3 gap : source_color = vec3(.17, .09, .10);
varying flat float part;
varying float along;

void vertex() {
	part = floor(COLOR.a * 4. + .5);
	along = COLOR.r;
	if (part > .5 && part < 3.5) {
		float turn = part > 2.5 ? hands.x : part > 1.5 ? hands.y : hands.z;
		float c = cos(turn);
		float s = sin(turn);
		VERTEX.xy = vec2(VERTEX.x * c + VERTEX.y * s, VERTEX.y * c - VERTEX.x * s);
	}
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	}
}

void fragment() {
	if (part < .5) {
		if (cracked <= 0. || along >= cracked) { discard; }
		ALBEDO = gap;
	} else {
		ALBEDO = COLOR.rgb;
		float lit = .55 * power;    // from behind, like the dial of a station clock
		EMISSION = COLOR.rgb * (OUTPUT_IS_SRGB ? sqrt(lit) : lit);
	}
	ROUGHNESS = .9;
}
