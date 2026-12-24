// What a wheel throws up (lib/wheel_marks.gd): drops of water and the ring that each leaves, clods of snow, puffs of mist, powder and
// dust, the sheet of water that leaves a puddle, and dead leaves. The whole flight is worked out here from
// when and how each speck left the wheel, so nothing moves them each frame, and the film can stop or jump to
// any moment.
shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

uniform float clock = 0.0;
#ifdef SOFT   // on the PC: lib/wheel_marks.gd, spray()
uniform sampler2D depths : hint_depth_texture, filter_nearest, repeat_disable;
#endif
varying float above;       // metres over the ground: a puff has no hard line where it meets the road
varying flat vec4 look;   // kind, its own number from 0 to 1, share of its life gone, how solid
varying vec3 web;         // a sheet of water: along the wheel's way and up the sheet, on the scale of its tears, and how torn it is. Else its size

const vec3 PAINT[7] = vec3[](vec3(0.78, 0.92, 1.0), vec3(0.95, 0.97, 1.0),
		vec3(0.80, 0.88, 0.95), vec3(0.93, 0.96, 1.0), vec3(0.74, 0.70, 0.64), vec3(0.45, 0.66, 0.88), vec3(1.0));
const float RING = 0.34;   // seconds, as in lib/wheel_marks.gd
const vec3 LEAF[4] = vec3[](vec3(0.78, 0.28, 0.03), vec3(0.95, 0.55, 0.07), vec3(0.64, 0.07, 0.03), vec3(0.52, 0.17, 0.03));

float hash(vec2 p) {
	p = fract(mod(p, 251.0) * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 17.0);
}

float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f *= f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}

// One stretch of the curtain of water beside a tyre. The instance carries: the way from its first edge to its
// second, (when the second was thrown, how long after the first, how fast the first went up), (kind + a half
// for the low layer + the tyre's width, metres rolled at the second edge, how fast that went up, below zero on
// the left), the first edge. All water of one edge leaves at the same moment, the top of it fastest, so it
// stays a straight line that lands from the bottom up. Two stretches share an edge, and so they never part.
vec3 curtain(vec2 corner, mat4 made, out vec3 tears) {
	float second = corner.x * 0.5 + 0.5;
	vec3 along = made[0].xyz;
	float metres = made[2].y - length(along) * (1.0 - second);
	float age = max(clock - made[1].x + made[1].y * (1.0 - second), 0.0);
	float own = fract(made[2].x);
	bool low = own > 0.49;
	float wide = low ? own - 0.5 : own;
	float fine = 6.0 * sqrt(0.19 / max(wide, 0.02));
	float ripple = sin(metres * fine * 0.37 + own * 31.0) + 0.6 * sin(metres * fine * 0.83 + own * 57.0);
	float up = max(mix(made[1].z, abs(made[2].z), second), 0.001) * (low ? 0.58 : 0.94) * (1.0 + 0.17 * ripple);
	vec3 ahead = normalize(vec3(along.x, 0.0, along.z) + vec3(0.00001, 0.0, 0.0));
	vec3 out_ = vec3(-ahead.z, 0.0, ahead.x) * sign(made[2].z);
	float landed = clamp(4.905 * age / up, 0.0, 1.0);   // the share of it that is down again
	float high = mix(landed, 1.0, corner.y * 0.5 + 0.5);
	vec3 at = made[3].xyz + along * second;
	float ground = at.y;
	at += (ahead * up * 0.34 + out_ * up * (low ? 1.90 : 0.85) + vec3(0.0, up, 0.0)) * high * age;
	at.y = max(at.y - 4.905 * age * age, ground);
	// Where the curtain runs out at the end of a puddle it is low, not torn: there the tears go by the time in the air.
	float torn = clamp(4.905 * age / max(up, 2.2), 0.0, 1.0);
	tears = vec3(metres * fine + own * 40.0 + 90.0 * step(0.0, made[2].z), mix(torn, 1.0, corner.y * 0.5 + 0.5), torn);
	return at;
}

void vertex() {
	// The instance carries: velocity, (birth, life, size), (kind + its own number, the ground, how solid), start.
	vec3 velocity = MODEL_MATRIX[0].xyz;
	vec3 facts = MODEL_MATRIX[1].xyz;
	vec3 more = MODEL_MATRIX[2].xyz;
	float age = clock - facts.x;
	float u = age / facts.y;
	float kind = floor(more.x);
	look = vec4(kind, fract(more.x), clamp(u, 0.0, 1.0), more.z);
	bool puff = kind > 1.5 && kind < 4.5;
	bool sheet = kind > 4.5 && kind < 5.5;
	bool leaf = kind > 5.5;
	float drag = puff ? 3.4 : (leaf ? 1.5 : 0.7);
	vec3 at = MODEL_MATRIX[3].xyz + velocity * (1.0 - exp(-drag * max(age, 0.0))) / drag;
	vec3 going = velocity * exp(-drag * max(age, 0.0));
	float size = facts.z;
	if (puff) {
		size *= 0.35 + 1.0 * sqrt(clamp(u, 0.0, 1.0));
		at.y = max(at.y, more.y + size * 0.55);
	} else if (leaf) {
		// It sinks slowly, lies down where it lands and shrinks away at the end.
		at.y = max(at.y - 1.1 * age * age / (1.0 + 0.8 * age), more.y + 0.008);
		size *= smoothstep(0.0, 0.04, u) * (1.0 - smoothstep(0.86, 1.0, u));
	} else {
		at.y -= 4.905 * age * age;
		going.y -= 9.81 * age;
	}
	bool ring = kind < 0.5 && age > facts.y - RING;
	if (kind < 0.5) {   // the air holds a drop back sideways only, so who throws it knows when it lands
		at.y = MODEL_MATRIX[3].y + velocity.y * age - 4.905 * age * age;
		going.y = velocity.y - 9.81 * age;
	}
	if (ring) {   // where it fell a ring runs out. A big drop throws up a crown first
		float since = clamp((age - facts.y) / RING + 1.0, 0.0, 1.0);
		at = MODEL_MATRIX[3].xyz + velocity * (1.0 - exp(-drag * (facts.y - RING))) / drag;
		at.y = more.y + 0.009;
		look = vec4(look.y < 0.45 && size > 0.011 ? 8.0 : 7.0, look.y, since, 1.0);
		size = clamp(size * 7.0, 0.035, 0.16) * (look.x > 7.5 ? 0.45 : 0.35 + 0.65 * sqrt(since));
	}
	if (age < 0.0 || u >= 1.0 || (!ring && at.y < more.y)) {
		size = 0.0;
	}
	vec2 right = vec2(1.0, 0.0);
	float stretch = 1.0;
	if (kind < 0.5 && !ring) {   // a drop is drawn out along its flight
		vec2 way = (VIEW_MATRIX * vec4(going, 0.0)).xy;
		float pace = length(way);
		right = pace > 0.05 ? way / pace : right;
		stretch = 1.0 + min(pace * 0.30, 1.6);
	}
	vec2 corner = VERTEX.xy * vec2(stretch, 1.0) * size;
	vec3 tears = vec3(size);
	if (sheet) {
		at = curtain(VERTEX.xy, MODEL_MATRIX, tears);
		corner = vec2(0.0);
		look.w = 1.0;
	}
	web = tears;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	look.w *= smoothstep(0.3, puff ? 5.0 : 0.8, -VERTEX.z);   // it thins as it blows past the eye
	corner = right * corner.x + vec2(-right.y, right.x) * corner.y;
	above = at.y - more.y + VIEW_MATRIX[1][0] * corner.x + VIEW_MATRIX[1][1] * corner.y;
	above /= max(size, 0.001);
	if (look.x > 7.5) {
		vec2 to_eye = normalize(CAMERA_POSITION_WORLD.xz - at.xz + vec2(0.0001));
		VERTEX = (VIEW_MATRIX * vec4(at + vec3(to_eye.y, 0.0, -to_eye.x) * (UV.x * 2.0 - 1.0) * size + vec3(0.0, 1.0 - UV.y, 0.0) * size, 1.0)).xyz;
	} else if (look.x > 6.5) {
		VERTEX = (VIEW_MATRIX * vec4(at + vec3(UV.x * 2.0 - 1.0, 0.0, UV.y * 2.0 - 1.0) * size, 1.0)).xyz;
	} else if (leaf) {
		// It tumbles in the air. Near the ground it turns flat.
		float turn = look.y * 40.0 + age * 3.0 * exp(-age);
		float tilt = (age * 9.0 + look.y * 6.0) * smoothstep(0.01, 0.14, at.y - more.y);
		vec3 along = vec3(-sin(turn) * cos(tilt), sin(tilt), cos(turn) * cos(tilt));
		VERTEX = (VIEW_MATRIX * vec4(at + (vec3(cos(turn), 0.0, sin(turn)) * UV.x * 2.0 - vec3(cos(turn), 0.0, sin(turn))) * size
				+ along * (1.0 - UV.y * 2.0) * size, 1.0)).xyz;
	} else {
		VERTEX.xy += corner;
	}
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;   // lit as the ground is, so powder is never darker than its snow
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	float far = length(p);
	vec3 paint = PAINT[min(int(look.x), 6)];
	if (look.x > 7.5) {
		// The crown: a bowl with points on its rim that sinks back into the water.
		float grow = sqrt(min(look.z * 4.0, 1.0));
		float live = 1.0 - smoothstep(0.30, 0.80, look.z);
		float wide = 0.30 + 0.34 * grow;
		float high = 1.0 - UV.y;
		float turn = clamp(p.x / (wide * (0.70 + 0.55 * high)), -1.0, 1.0);
		float tip = cos(turn * 7.6 + look.y * 9.0);
		float rim = (0.12 + 0.78 * grow) * live * (0.62 + 0.38 * tip * abs(tip));
		float soft = fwidth(high) * 1.5;
		paint = mix(vec3(0.62, 0.82, 0.96), vec3(0.97), smoothstep(-0.20, -0.14, high - rim));
		ALPHA = smoothstep(1.0, 0.94, abs(turn)) * smoothstep(0.0, soft, rim - high) * 0.85;
	} else if (look.x > 6.5) {
		// The ring grows thinner as it runs out, until it is gone.
		float half_ = 0.17 * (1.0 - look.z);
		float soft = fwidth(far);
		ALPHA = (1.0 - smoothstep(half_ - soft, half_, abs(far - 0.80))) * 0.8;
		paint = vec3(0.80, 0.91, 1.0);
	} else if (look.x < 0.5) {
		// A drop has a round head, and a tail behind it that is as long as it is fast.
		float body = length(vec2(p.x < 0.25 ? (p.x - 0.25) / 1.25 : (p.x - 0.25) / 0.70, p.y / (0.72 * mix(0.35, 1.0, smoothstep(-1.0, 0.3, p.x)))));
		float shine = 1.0 - smoothstep(0.26, 0.34, length(p - vec2(0.36, 0.26)));
		paint = mix(vec3(0.58, 0.79, 0.96), vec3(0.80, 0.92, 0.99), smoothstep(0.45, 0.75, body));
		paint = mix(paint, vec3(1.0), shine);
		ALPHA = (1.0 - smoothstep(0.88, 1.0, body)) * look.w;
	} else if (look.x < 1.5) {
		paint = mix(paint * 0.72, vec3(1.0), smoothstep(-0.5, 0.7, p.y - 0.3 * p.x));
		ALPHA = (1.0 - smoothstep(0.62, 1.0, far)) * look.w * (1.0 - smoothstep(0.8, 1.0, look.z));
	} else if (look.x > 5.5) {
		// Five pointed lobes, the two at the stalk smaller. One half is in its own shade.
		float turn = atan(p.x, p.y);
		float notch = abs(fract(turn / 1.2566 + 0.5) - 0.5) * 2.0;
		float edge = mix(0.96, 0.40, pow(notch, 0.62)) * mix(0.72, 1.0, smoothstep(-0.8, 0.1, p.y / max(far, 0.01)));
		float stalk = step(abs(p.x), 0.035) * step(p.y, 0.0);
		paint = LEAF[int(look.y * 3.99)] * (p.x < 0.0 ? 0.80 : 1.0);
		ALPHA = max(1.0 - smoothstep(edge - 0.05, edge, far), stalk) * look.w;
	} else if (look.x > 4.5) {
		// A thin film that one sees through, bright along each edge. Holes open in it as it flies, its top runs
		// out in fingers, and only shreds of it come down.
		vec2 q = web.xy + vec2(0.30 * sin(web.y * 9.0 + web.x * 1.7), 0.05 * sin(web.x * 2.9));
		float thick = 0.60 * cloud(q * vec2(1.0, 2.4)) + 0.40 * cloud(q * vec2(2.6, 5.5) + 9.0);
		float top = web.y / (0.55 + 0.60 * cloud(vec2(q.x * 1.7, 71.0)));   // no finger is as long as the next
		float cut = 0.04 + 0.42 * web.z * web.z + 0.34 * smoothstep(0.55, 1.0, top) + 0.60 * smoothstep(0.92, 1.0, top);
		float soft = max(fwidth(thick - cut), 0.015);
		float skin = smoothstep(0.0, soft, thick - cut);
		float rim = 1.0 - smoothstep(0.035, 0.035 + soft * 1.5, thick - cut);
		float glint = smoothstep(0.64, 0.70, thick);
		paint = mix(paint, vec3(1.0), max(rim, glint * 0.65));
		ALPHA = skin * mix(0.42, 0.88, max(rim, glint * 0.45)) * look.w;
	} else {
		// A cloud with a few round lobes, lit from above, that thins from its edge inward.
		float turn = atan(p.y, p.x);
		float edge = 0.76 + 0.11 * sin(turn * 3.0 + look.y * 6.3) + 0.07 * sin(turn * 5.0 - look.y * 17.0);
		float body = 1.0 - smoothstep(edge - mix(0.28, 0.62, look.z), edge, far);
		float top = smoothstep(-0.6, 0.6, p.y + 0.2 * sin(turn * 4.0 + look.y * 9.0) * far);
		paint *= 0.86 + 0.14 * top;
		if (look.x > 2.5 && look.x < 3.5) {      // powder has the blue shade of the drifts, or it is lost against them
			paint = mix(vec3(0.42, 0.55, 0.80), paint, top);
		}
		ALPHA = body * look.w * (1.0 - look.z) * smoothstep(0.0, 0.06, look.z) * smoothstep(0.0, 0.5, above);
#ifdef SOFT   // it thins out towards the side of a car, where a flat puff would end in a line
		vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depths, SCREEN_UV, 0.0).r, 1.0);
		ALPHA *= smoothstep(0.0, web.x * 0.8, VERTEX.z - behind.z / behind.w);
#endif
	}
	ALBEDO = paint;
	ROUGHNESS = 1.0;
}
