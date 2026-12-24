// The water a tyre throws out of a puddle (lib/wheel_marks.gd): one wing for each side of a wheel and each pass
// through deep water. It is a sheet with a rim, bent here from when and how fast it left the tyre. Every bit of
// it flies its own way, so nothing moves it each frame, and the film can stop or jump to any moment.
//
// Along the wing goes the way of the tyre. Up the wing goes how fast the water left: the slowest stays by the tyre,
// the fastest climbs, leans out and curls over. It does not fade. Holes open in it, its rim runs out in fingers, and
// what is left falls down.
shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

uniform float clock = 0.0;
uniform sampler2D cells : filter_linear_mipmap, repeat_enable;   // how far it is to the nearest of many scattered points
uniform sampler2D waves : filter_linear_mipmap, repeat_enable;   // one smooth noise: round hills and round valleys
uniform vec3 sky_low = vec3(0.16, 0.22, 0.32);   // what still water mirrors. The town tells it (seasons/landscape.gd)

varying vec3 web;         // metres along the wing, how far up it from 0 to 1, how much of its flight is over
varying vec3 over;        // metres above the ground (below zero: how deep it would be by now), metres from the tyre to the rim, age
varying vec3 bent;        // which way the sheet faces, in the world
varying flat vec2 own;    // its own number, the size of its tears in metres

const float G = 9.81;
const float AIR = 2.2;    // how much the air holds it back, each second: up it goes fast, and down slowly

// Where the water is that left the tyre `s` metres along the way as the share `h` of the fastest.
vec3 fly(float s, float h, float whole, float age, float up, float number, float pace, vec3 ahead, vec3 side) {
	float ends = min(0.85, whole * 0.5);
	vec2 near = 1.0 - clamp(vec2(s, whole - s) / ends, 0.0, 1.0);
	near = pow(max(1.0 - near * near, 0.0), vec2(0.8));   // both ends are round
	float wave = sin(s * 5.3 + number * 31.0) + 0.7 * sin(s * 11.9 + number * 57.0);
	float v = up * near.x * near.y * (1.0 + 0.08 * wave) * mix(0.55, 1.0, smoothstep(0.2, 1.4, whole));   // a small puddle holds little
	float fan = (2.0 * s - whole) / max(whole, 0.5);
	float lean = 1.0 + 0.10 * sin(s * 6.1 + number * 17.0 + h * 1.6);
	float went = (1.0 - exp(-AIR * age)) / AIR;
	vec3 way = ahead * h * ((0.10 + 0.42 * fan) * v + 0.22 * pace * near.x * near.y)
			+ (side * h * (0.20 + 0.62 * h) * lean + vec3(0.0, 1.10 * sin(h * 1.80), 0.0)) * v;
	return way * went - vec3(0.0, G * (age - went) / AIR, 0.0);
}

void vertex() {
	// The instance carries: the way from the first water to the last, (when the first left, how long after it the last,
	// below zero while the tyre is still in the water, how fast the rim goes up), (side: 1 right or -1 left, its own
	// number, the tyre's width), where the first left.
	vec3 along = MODEL_MATRIX[0].xyz;
	vec3 facts = MODEL_MATRIX[1].xyz;
	vec3 more = MODEL_MATRIX[2].xyz;
	float whole = max(length(along), 0.001);
	float span = max(abs(facts.y), 0.001);
	float pace = whole / span;
	if (facts.y < 0.0) {   // it is called every 30 cm: go on with the tyre until the next call
		whole += min(max(clock - facts.x - span, 0.0) * pace, 0.32);
	}
	float s = min(whole, max(clock - facts.x, 0.0) * pace) * (VERTEX.x * 0.5 + 0.5);
	float h = VERTEX.y * 0.5 + 0.5;
	float age = max(clock - facts.x - s / pace, 0.0);
	vec3 ahead = normalize(vec3(along.x, 0.0, along.z) + vec3(0.00001, 0.0, 0.0));
	vec3 side = vec3(-ahead.z, 0.0, ahead.x) * more.x;
	vec3 at = fly(s, h, whole, age, facts.z, more.y, pace, ahead, side);
	// The way of the sheet here: a little on along the wheel's way, and a little up. Water further on is younger.
	vec3 on = fly(s + 0.02, h, whole, max(age - 0.02 / pace, 0.0), facts.z, more.y, pace, ahead, side) + ahead * 0.02 - at;
	vec3 up = fly(s, h + 0.02, whole, age, facts.z, more.y, pace, ahead, side) - at;
	bent = cross(on, up) * more.x + vec3(0.0, 0.0000001, 0.0);
	float flight = 2.2 * facts.z / (G + 0.64 * facts.z);
	web = vec3(s, h, age / flight);
	over = vec3(at.y, facts.z * 1.1 * (1.0 - exp(-AIR * age)) / AIR, age);
	own = vec2(more.y, 0.09 + 0.033 * facts.z);
	vec3 world = MODEL_MATRIX[3].xyz + along / max(length(along), 0.001) * s;
	world += vec3(at.x, max(at.y, 0.008), at.z) + side * 0.10 * smoothstep(0.04, 0.28, at.y);   // the body of a car is wider than its tyres
	if (clock < facts.x || age > flight * 1.25) {
		world = MODEL_MATRIX[3].xyz;
	}
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;   // lit as the road is
}

float far(vec2 at) {
	return texture(cells, at * 0.0625 + own.x).r;   // sixteen cells to a picture
}

// How much of the sheet is here, how much of that is its white edge, and how close the edge is. `inside` is in metres.
// It is measured as it looks from here, so the edge is one line, as thick at a finger as at a hole.
vec3 edge(float inside, float band, float pixel) {
	inside /= clamp(length(vec2(dFdx(inside), dFdy(inside))) / pixel, 0.35, 2.5);
	return vec3(smoothstep(0.0, pixel * 1.5, inside), 1.0 - smoothstep(band, band + pixel * 1.5, inside), 1.0 - smoothstep(band, band * 5.0, inside));
}

void fragment() {
	float reach = over.y;
	float torn = web.z;
	// Threads and tears run the way the water flies, from the tyre to the rim.
	float thread = far(vec2(web.x / own.y * 2.3, web.y * 1.2 + 3.0));
	float fine = far(vec2(web.x, web.y * reach * 0.45) / own.y + vec2(0.0, 5.0));
	float finger = smoothstep(-0.12, 0.85, texture(waves, vec2(web.x / own.y * 1.5, 9.0 + over.z * 0.7) * 0.0625 + own.x).r);
	float open = mix(-0.30, 1.10, smoothstep(0.25, 1.05, torn * 0.85 + web.y * web.y * 0.22 + (thread - 0.4) * 0.25));
	float late = smoothstep(0.0, 0.55, torn);
	float tall = (1.0 - (0.16 + 0.42 * late) * finger - web.y) * max(reach, 0.02);   // long fingers
	float top = tall - (0.05 + 0.20 * late) * thread * thread * max(reach, 0.02);    // with round scallops
	float foot = over.x + 0.03 - 0.16 * fine * smoothstep(0.05, 0.30, over.z);   // it lets go of the ground in arches
	float pixel = -VERTEX.z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float band = 0.003 + 0.030 * own.y * (1.3 - thread);
	vec3 at_top = edge(top, band, pixel);
	vec3 at_hole = open > 0.0 ? edge(own.y * (fine - open), min(band, own.y * open * 0.5), pixel) : vec3(1.0, 0.0, 0.0);
	vec3 at_foot = edge(foot, band * 0.6, pixel);
	float skin = at_top.x * at_hole.x * at_foot.x;
	float rim = max(max(at_top.y, at_hole.y), at_foot.y);
	float thick = max(at_top.z, at_hole.z);

	vec3 to_eye = (INV_VIEW_MATRIX * vec4(normalize(VIEW), 0.0)).xyz;
	float facing = dot(normalize(bent), to_eye);
	float slant = 1.0 - abs(facing);
	// White water by the tyre, in tongues that thin into threads.
	float tongue = 0.05 + 0.20 * (1.0 - thread) * (1.0 - fine);
	float climb = reach * web.y + over.z * 0.30;
	float froth = 1.0 - smoothstep(tongue * 0.3, tongue + 0.05, climb);
	float streak = 0.55 * (1.0 - smoothstep(0.10, 0.34, thread)) * (1.0 - smoothstep(0.3, 1.0, web.y));
	// A bright shape or two that runs along under the rim.
	float glint = smoothstep(0.0, pixel * 1.5, 0.07 * own.y * smoothstep(0.35, 1.0, tall / own.y) * smoothstep(0.30, 0.90, sin(web.x * 3.1 + own.x * 40.0)) - abs((1.0 - 0.25 * torn - web.y) * reach - 0.75 * own.y));

	// It has the sky in it, as the puddle has, and its white is a little brighter than that.
	float pale = clamp((facing > 0.0 ? 0.70 : 0.25) + 0.5 * (0.4 - thread), 0.0, 1.0);
	float white = max(max(rim, froth), max(glint, max(streak, thick * 0.50)));
	EMISSION = mix(sky_low * mix(vec3(0.70, 0.90, 1.00), vec3(1.10, 1.20, 1.25), pale), sky_low * 0.9 + 0.03, white);
	ALBEDO = mix(vec3(0.12, 0.26, 0.36), vec3(0.50, 0.53, 0.55), white);
	ALPHA = skin * mix(0.38 + 0.36 * slant * slant, 0.94, white) * smoothstep(0.25, 0.7, -VERTEX.z);   // it thins as it blows past the eye
	ROUGHNESS = 1.0;
}
