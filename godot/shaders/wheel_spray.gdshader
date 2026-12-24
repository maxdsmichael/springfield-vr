// What a wheel throws up (lib/wheel_marks.gd): drops of water, clods of snow, puffs of mist, powder and
// dust, the sheet of water that leaves a puddle, and dead leaves. The whole flight is worked out here from when and how each speck left the wheel, so nothing
// moves them each frame, and the film can stop or jump to any moment.
shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

uniform float clock = 0.0;
varying float above;       // metres over the ground: a puff has no hard line where it meets the road
varying flat vec4 look;   // kind, its own number from 0 to 1, share of its life gone, how solid

const vec3 PAINT[7] = vec3[](vec3(0.78, 0.92, 1.0), vec3(0.95, 0.97, 1.0),
		vec3(0.80, 0.88, 0.95), vec3(0.93, 0.96, 1.0), vec3(0.74, 0.70, 0.64), vec3(0.62, 0.80, 0.94), vec3(1.0));
const vec3 LEAF[4] = vec3[](vec3(0.78, 0.28, 0.03), vec3(0.95, 0.55, 0.07), vec3(0.64, 0.07, 0.03), vec3(0.52, 0.17, 0.03));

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
		if (sheet) {
			size *= 0.45 + 0.85 * sqrt(clamp(u, 0.0, 1.0));
		}
		at.y -= 4.905 * age * age;
		going.y -= 9.81 * age;
	}
	if (age < 0.0 || u >= 1.0 || at.y < more.y) {
		size = 0.0;
	}
	vec2 right = vec2(1.0, 0.0);
	float stretch = 1.0;
	if (kind < 0.5 || sheet) {   // a drop is drawn out along its flight, and a sheet of water opens along it
		vec2 way = (VIEW_MATRIX * vec4(going, 0.0)).xy;
		float pace = length(way);
		right = pace > 0.05 ? way / pace : right;
		stretch = sheet ? 1.25 : 1.0 + min(pace * 0.42, 2.6);
	}
	vec2 corner = VERTEX.xy * vec2(stretch, 1.0) * size;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	look.w *= smoothstep(0.3, puff ? 5.0 : 0.8, -VERTEX.z);   // it thins as it blows past the eye
	corner = right * corner.x + vec2(-right.y, right.x) * corner.y;
	above = at.y - more.y + VIEW_MATRIX[1][0] * corner.x + VIEW_MATRIX[1][1] * corner.y;
	above /= max(size, 0.001);
	if (leaf) {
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
	vec3 paint = PAINT[int(look.x)];
	if (look.x < 1.5) {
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
		// Water: tongues that fan out from the wheel, thin where they begin and round at the tip. They let go
		// of the tyre as they fly, so the sheet ends as drops.
		float skin = 0.0;
		float bright = 0.0;
		for (int i = 0; i < 6; i++) {
			float n = fract(look.y * 7.0 + float(i) * 0.618);
			float turn = (float(i) - 2.5) * 0.19 + (n - 0.5) * 0.42;
			vec2 way = vec2(cos(turn), sin(turn));
			vec2 q = p + vec2(0.92, 0.0);
			float reach = (0.62 + 1.05 * fract(n * 5.3)) * (0.55 + 0.45 * look.z);
			float from = reach * smoothstep(0.15, 1.0, look.z) * 0.92;
			float along = clamp(dot(q, way), from, reach);
			float h = (along - from) / max(reach - from, 0.01);
			float r = mix(0.022, 0.050 + 0.062 * fract(n * 9.1), h * h) * (1.0 - 0.45 * look.z);
			float off = length(q - way * along);
			skin = max(skin, 1.0 - smoothstep(r * 0.72, r, off));
			bright = max(bright, h * (1.0 - smoothstep(0.0, r, off)));
		}
		paint = mix(paint, vec3(1.0), 0.45 + 0.55 * smoothstep(0.25, 0.8, bright));
		ALPHA = skin * 0.80 * look.w * (1.0 - smoothstep(0.80, 1.0, look.z));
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
	}
	ALBEDO = paint;
	ROUGHNESS = 1.0;
}
