// Butterflies and bees. Each keeps to three real flowers: the instance stands on the first and its
// first two columns point at the others. It flies to the next, sits a while, and flies on.
shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, specular_disabled, shadows_disabled;
#include "res://town/life/life.gdshaderinc"

uniform bool bee = false;
uniform float reach = 22.0;    // metres at which it has shrunk to nothing

vec3 bloom(mat4 patch, float n) {
	float k = mod(n, 3.0);
	return patch[3].xyz + (k < .5 ? vec3(0.0) : k < 1.5 ? patch[0].xyz : patch[1].xyz);
}

const vec3 WINGS[5] = vec3[5](vec3(.98, .55, .16), vec3(.99, .84, .28), vec3(.96, .95, .90), vec3(.38, .66, .93), vec3(.93, .52, .68));

void vertex() {
	float mine = INSTANCE_CUSTOM.x;
	float t = film_seconds() + mine * 61.0;
	float lap = bee ? 3.6 + 2.0 * mine : 9.0 + 5.0 * mine;
	float air = bee ? .55 : .60;           // the share of a lap spent flying
	float n = floor(t / lap);
	float f = fract(t / lap) / air;
	vec3 from = bloom(MODEL_MATRIX, n);
	vec3 to = bloom(MODEL_MATRIX, n + 1.0);
	vec3 next = bloom(MODEL_MATRIX, n + 2.0);
	float u = smoothstep(0.0, 1.0, f);
	float aloft = sin(PI * min(f, 1.0));
	float s = mine * 40.0;
	// A butterfly tumbles from side to side. A bee takes nearly the straight way.
	float stray = bee ? .10 : .42;
	vec3 tumble = vec3(sin(t * 2.3 + s), .35 * sin(t * 3.7 + s), cos(t * 1.9 + s));
	vec3 drift = vec3(cos(t * 2.3 + s) * 2.3, 0.0, -sin(t * 1.9 + s) * 1.9);
	vec3 at = mix(from, to, u) + aloft * (tumble * stray + vec3(0.0, .22 + .4 * INSTANCE_CUSTOM.y, 0.0));
	at.y += bee ? .035 + .012 * sin(t * 7.0 + s) : aloft * .045 * sin(t * 13.0);
	vec2 ahead = normalize(to.xz - from.xz + vec2(.001));
	vec2 after = normalize(next.xz - to.xz + vec2(.001));
	vec2 way = normalize(mix(ahead * .35 + aloft * stray * drift.xz, after, smoothstep(1.0, 1.0 / air, f)) + vec2(.0001));

	// In bad weather they are off one by one, up and over the roofs.
	float here = turn_up(INSTANCE_CUSTOM.z);
	float gone = (1.0 - here) * (1.0 - here);
	at += vec3(way.x, .62, way.y) * gone * 16.0;
	float flying = max(aloft, step(here, .999));
	float size = (bee ? 1.0 : 1.25 + .4 * INSTANCE_CUSTOM.y) * smoothstep(0.0, .2, here);
	size *= 1.0 - smoothstep(reach * .72, reach, distance(at, CAMERA_POSITION_WORLD));

	vec3 p = VERTEX;
	vec3 q = NORMAL;
	float part = floor(COLOR.a * 10.0 + .5);
	vec3 paint = COLOR.rgb;
	if (part > .5) {
		float lift = bee ? .5 + .9 * sin(t * 71.0) : mix(1.22 - .85 * (.5 + .5 * sin(t * 1.4 + s)), .30 + 1.0 * sin(t * 27.0 + s), smoothstep(.02, .15, flying));
		lift *= sign(p.x + .00001);
		mat2 fold = mat2(vec2(cos(lift), sin(lift)), vec2(-sin(lift), cos(lift)));
		p.xy = fold * p.xy;
		q.xy = fold * q.xy;
		if (part < 1.5 && !bee) {
			paint = WINGS[int(INSTANCE_CUSTOM.w * 4.99)] * (1.0 - .22 * UV.x);
		}
	}
	mat3 stand = mat3(vec3(way.y, 0.0, -way.x), vec3(0.0, 1.0, 0.0), vec3(way.x, 0.0, way.y));
	up = stand * q;
	COLOR.rgb = to_linear(paint);
	COLOR.a = part;
	VERTEX = (VIEW_MATRIX * vec4(at + stand * p * size, 1.0)).xyz;
	NORMAL = mat3(VIEW_MATRIX) * up;
}

void fragment() {
	// Wings are thin: the sun comes through, so they have no dark side.
	bool wing = COLOR.a > .5;
	vec3 n = normalize(up) * (FRONT_FACING ? 1.0 : -1.0);
	ALBEDO = wing ? COLOR.rgb : cel(COLOR.rgb, n, abs(dot(NORMAL, VIEW)), 1.0);
	EMISSION = wing ? COLOR.rgb * .12 : vec3(0.0);
	ROUGHNESS = 1.0;
}

void light() {
	float lit = LIGHT_IS_DIRECTIONAL ? .85 : clamp(dot(NORMAL, LIGHT) * .5 + .5, 0.0, 1.0);
	DIFFUSE_LIGHT += lit * (LIGHT_IS_DIRECTIONAL ? mix(.3, 1.0, ATTENUATION) : ATTENUATION) * LIGHT_COLOR / PI;
}
