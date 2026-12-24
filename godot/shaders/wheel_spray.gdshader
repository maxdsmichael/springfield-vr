// What a wheel throws up (lib/wheel_marks.gd): drops of water, clods of snow, and puffs of mist, powder
// and dust. The whole flight is worked out here from when and how each speck left the wheel, so nothing
// moves them each frame, and the film can stop or jump to any moment.
shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

uniform float clock = 0.0;
varying float above;       // metres over the ground: a puff has no hard line where it meets the road
varying flat vec4 look;   // kind, its own number from 0 to 1, share of its life gone, how solid

const vec3 PAINT[5] = vec3[](vec3(0.62, 0.82, 0.95), vec3(0.95, 0.97, 1.0),
		vec3(0.80, 0.88, 0.95), vec3(0.93, 0.96, 1.0), vec3(0.74, 0.70, 0.64));

void vertex() {
	// The instance carries: velocity, (birth, life, size), (kind + its own number, the ground, how solid), start.
	vec3 velocity = MODEL_MATRIX[0].xyz;
	vec3 facts = MODEL_MATRIX[1].xyz;
	vec3 more = MODEL_MATRIX[2].xyz;
	float age = clock - facts.x;
	float u = age / facts.y;
	float kind = floor(more.x);
	look = vec4(kind, fract(more.x), clamp(u, 0.0, 1.0), more.z);
	bool puff = kind > 1.5;
	float drag = puff ? 3.4 : 0.7;
	vec3 at = MODEL_MATRIX[3].xyz + velocity * (1.0 - exp(-drag * max(age, 0.0))) / drag;
	vec3 going = velocity * exp(-drag * max(age, 0.0));
	float size = facts.z;
	if (puff) {
		size *= 0.35 + 1.0 * sqrt(clamp(u, 0.0, 1.0));
		at.y = max(at.y, more.y + size * 0.55);
	} else {
		at.y -= 4.905 * age * age;
		going.y -= 9.81 * age;
	}
	if (age < 0.0 || u >= 1.0 || at.y < more.y) {
		size = 0.0;
	}
	vec2 right = vec2(1.0, 0.0);
	float stretch = 1.0;
	if (kind < 0.5) {   // a drop is drawn out along its flight
		vec2 way = (VIEW_MATRIX * vec4(going, 0.0)).xy;
		float pace = length(way);
		right = pace > 0.05 ? way / pace : right;
		stretch = 1.0 + min(pace * 0.42, 2.6);
	}
	vec2 corner = VERTEX.xy * vec2(stretch, 1.0) * size;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	look.w *= smoothstep(0.3, puff ? 2.6 : 0.8, -VERTEX.z);   // it thins as it blows past the eye
	corner = right * corner.x + vec2(-right.y, right.x) * corner.y;
	above = at.y - more.y + VIEW_MATRIX[1][0] * corner.x + VIEW_MATRIX[1][1] * corner.y;
	above /= max(size, 0.001);
	VERTEX.xy += corner;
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
	} else {
		// A cloud with a few round lobes, lit from above, that thins from its edge inward.
		float turn = atan(p.y, p.x);
		float edge = 0.76 + 0.11 * sin(turn * 3.0 + look.y * 6.3) + 0.07 * sin(turn * 5.0 - look.y * 17.0);
		float body = 1.0 - smoothstep(edge - mix(0.28, 0.62, look.z), edge, far);
		paint *= 0.86 + 0.14 * smoothstep(-0.6, 0.6, p.y + 0.2 * sin(turn * 4.0 + look.y * 9.0) * far);
		ALPHA = body * look.w * (1.0 - look.z) * smoothstep(0.0, 0.06, look.z) * smoothstep(0.0, 0.5, above);
	}
	ALBEDO = paint;
	ROUGHNESS = 1.0;
}
