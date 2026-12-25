// One stretch of ground pressed by a wheel or a boot (lib/wheel_marks.gd). It multiplies what is under it,
// so the same mark suits snow by day, a dark street and a driveway at dusk.
shader_type spatial;
render_mode unshaded, blend_mul, skip_vertex_transform, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode read, write, compare_not_equal, 1;   // a rut driven twice is no darker: each pixel takes one mark

uniform float clock = 0.0;       // seconds, on the same clock as each mark's birth
uniform float filled = 0.0;      // what new snow has filled, in whole tracks, on the same count as each mark's birth
uniform float snow = 1.0;        // the town's (town/seasons/landscape.gd)
uniform float fallen = 0.0;      // how deep the snow at home lies now, in metres
uniform float haze = 0.0;        // how thick the fog is. It covers the marks as it covers their ground
const float DRY = 4.0;           // seconds until the film of rain closes behind a tyre

varying flat vec3 look;          // how deep (snow above zero, rain below), what is left of it, half its width in metres
varying vec2 at;                 // across the mark, -1 to 1, and metres along the trail
varying float lit;               // which wall of the rut faces the sun

void vertex() {
	// The instance carries: half its width as a vector, (birth, depth, metres so far), its length, its middle.
	// Birth is by the clock on a wet street and by the snowfall in snow.
	// The width is level. Its y holds the snowfall at home when the wheel passed, in whole millimetres, plus a
	// quarter of the share that stays at this spot. Elsewhere it is -1.
	vec3 across = vec3(MODEL_MATRIX[0].x, 0.0, MODEL_MATRIX[0].z);
	float born = MODEL_MATRIX[0].y;
	vec3 facts = MODEL_MATRIX[1].xyz;
	vec3 along = MODEL_MATRIX[2].xyz;
	float age = facts.y > 0.0 ? filled - facts.x : (clock - facts.x) / DRY;
	float left = 1.0 - age;
	look = vec3(facts.y, clamp(left, 0.0, 1.0), length(across));
	at = vec2(VERTEX.x, facts.z + VERTEX.y * length(along));
	lit = dot(normalize(across), vec3(0.82, 0.0, 0.57));
	if (facts.z < 0.0) {
		// -1 for the right foot and -2 for the left. The fraction tells
		// how much snow has to melt before the ground here is bare.
		float side = facts.z <= -2.0 ? -1.0 : 1.0;
		float bare = fract(-facts.z);
		look.y *= smoothstep(bare, bare + 0.04, snow);
		at = vec2(VERTEX.x * side, VERTEX.y * length(along) - 1.0);
		lit *= side;
	}
	vec3 p = MODEL_MATRIX[3].xyz + across * VERTEX.x + along * VERTEX.y;
	p.y += born < 0.0 ? 0.0 : max(fallen - floor(born) * 0.001, 0.0) * fract(born) * 4.0;
	if (age < 0.0 || left <= 0.0) {
		p = MODEL_MATRIX[3].xyz;   // not rolled yet, or gone: no area, nothing drawn
	}
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	VERTEX *= 0.997;               // a hair nearer the eye, clear of the ground it lies on
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float u = abs(at.x);
	float metres = at.x * look.z;
	float px = max(fwidth(at.y), fwidth(metres));
	vec3 tone;
	float cover;
	if (at.y < -0.5) {
		// The ball of the foot leads into a rounded toe. A strip of
		// unbroken snow separates the heel, with a notch on the instep.
		vec2 p = vec2(metres, at.y + 1.0);
		float arch = 1.0 - smoothstep(-0.025, 0.045, p.y);
		vec2 toe = vec2(p.x - 0.015 * arch + 0.007 * smoothstep(0.07, 0.13, p.y), p.y - 0.058);
		float fore = length(max(abs(toe) - vec2(0.018, 0.04), 0.0)) - 0.042;
		float heel = length(max(abs(p - vec2(0.004, -0.092)) - vec2(0.026, 0.021), 0.0)) - 0.022;
		float edge = min(fore, heel);
		float blur = max(0.002, px * 0.6);
		float bed = 1.0 - smoothstep(-blur, blur, edge);
		float rim = 1.0 - smoothstep(0.001, 0.009 + blur, abs(edge - 0.002));
		float lug = abs(fract((p.y + 0.6 * abs(p.x)) / 0.031) - 0.5);
		float tread = smoothstep(0.25, 0.40, lug) * (1.0 - smoothstep(0.004, 0.018, px));
		tone = mix(vec3(1.0), vec3(0.54, 0.60, 0.74) * (1.0 - 0.23 * tread), bed);
		tone *= 1.0 + rim * (0.23 * lit * sign(p.x) - 0.04);
		cover = look.y * (1.0 - smoothstep(0.010, 0.015 + blur, edge));
		cover *= 1.0 - smoothstep(0.026, 0.060, px);
	} else if (look.x > 0.0) {
		// A pressed bed with the tyre's chevrons, two walls, and soft shoulders pushed up outside them.
		float bed = 1.0 - smoothstep(0.56, 0.68, u);
		float wall = smoothstep(0.52, 0.66, u) * (1.0 - smoothstep(0.70, 0.84, u));
		float shoulder = smoothstep(0.70, 0.82, u) * (1.0 - smoothstep(0.86, 1.0, u));
		float pitch = max(look.z * 0.42, 0.012);
		float lug = abs(fract((at.y + abs(metres) * 0.8) / pitch) - 0.5) * 2.0;
		float tread = smoothstep(0.30, 0.62, lug) * (1.0 - smoothstep(0.25, 0.8, px / pitch));
		tread *= smoothstep(0.03, 0.10, u);
		vec3 pressed = mix(vec3(0.52, 0.53, 0.62), vec3(0.72, 0.76, 0.87), smoothstep(0.45, 1.0, look.x));
		tone = mix(vec3(1.0), pressed * (1.0 - 0.17 * tread), bed);
		tone *= 1.0 + wall * 0.24 * lit * sign(at.x) - wall * 0.10;
		tone *= 1.0 + shoulder * 0.10;
		cover = look.y * smoothstep(0.0, 0.10, at.y) * smoothstep(0.0, 0.25, look.x);
		cover *= clamp(snow / look.x, 0.0, 1.0);   // a track melts with the snow it was pressed in
	} else {
		// The tyre squeezes the water aside. A dull strip with two bright lips, soon closed again.
		float bed = 1.0 - smoothstep(0.50, 0.74, u);
		float lip = smoothstep(0.56, 0.74, u) * (1.0 - smoothstep(0.78, 1.0, u));
		tone = mix(vec3(1.0), vec3(0.80, 0.81, 0.85), bed) + lip * 0.20 * look.y;
		cover = look.y * -look.x;
	}
	cover *= exp(-haze * length(VERTEX));
	if (u > 0.97 || cover < 0.02) {
		discard;   // nothing to see here: leave the pixel to the next mark
	}
	ALBEDO = mix(vec3(1.0), tone, cover);
}
