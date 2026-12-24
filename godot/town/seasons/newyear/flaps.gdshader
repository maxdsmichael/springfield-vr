// One split-flap card (flaps.gd). INSTANCE_CUSTOM is the number that shows, the number behind it, how
// far the leaf between them has fallen (0 to 1), and how brightly the card is lit.
shader_type spatial;
render_mode specular_disabled;

uniform sampler2D numbers : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 card : source_color = vec3(.085, .08, .125);
uniform vec3 ink : source_color = vec3(1., .92, .68);
uniform float hinge = .008;     // metres on a card one metre high: the leaf turns this far in front
varying flat float part;        // 0 the case, 1 and 2 the fixed halves, 3 and 4 the two sides of the leaf
varying vec2 spot;
varying float light;

void vertex() {
	part = UV2.x;
	float fallen = INSTANCE_CUSTOM.z;
	bool before = part == 2. || part == 3.;
	spot = vec2((UV.x + (before ? INSTANCE_CUSTOM.x : INSTANCE_CUSTOM.y)) / 12., UV.y);
	light = INSTANCE_CUSTOM.w;
	if (part > 2.5) {
		float c = cos(fallen * PI);
		float s = sin(fallen * PI);
		vec2 arm = vec2(VERTEX.y, VERTEX.z - hinge);
		VERTEX.yz = vec2(arm.x * c - arm.y * s, hinge + arm.x * s + arm.y * c);
		NORMAL.yz = vec2(NORMAL.y * c - NORMAL.z * s, NORMAL.y * s + NORMAL.z * c);
		light *= .25 + .75 * abs(c);                             // edge on, it is dark
	} else if (part == 1.) {
		light *= .4 + .6 * smoothstep(.0, .5, fallen);            // still behind the leaf
	} else if (part == 2.) {
		light *= 1. - .7 * smoothstep(.3, .95, fallen);           // and this half falls into its shadow
	}
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	}
}

void fragment() {
	if (part < .5) {
		ALBEDO = COLOR.rgb;
	} else {
		float mark = texture(numbers, spot).a;
		ALBEDO = mix(card, ink * .4, mark);    // it is lit from inside, and a lamp below must not flash on it
		EMISSION = mix(card * .5, ink, mark) * (OUTPUT_IS_SRGB ? sqrt(light) : light);
	}
	ROUGHNESS = .8;
}
