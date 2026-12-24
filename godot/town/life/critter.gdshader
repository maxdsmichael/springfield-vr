// The squirrel. Its script says where it is and how it moves. The pose follows from `running`:
// at 0 it sits up with its paws at its mouth, at 1 it stretches out and bounds.
// Parts: 1 tail, 2 head, 3 forelegs, 4 hind legs, 5 the acorn in its paws, 0 body.
shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled;
#include "res://town/life/life.gdshaderinc"

uniform float running = 0.0;
uniform float stride = 0.0;     // metres run

mat2 turned(float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}

void vertex() {
	float t = film_seconds();
	float part = floor(COLOR.a * 10.0 + .5);
	vec3 p = VERTEX;
	vec3 q = NORMAL;
	if (part > 4.5) {
		p = mix(p, vec3(0.0, .014, .058), min(1.0, running * 2.0));     // it has it only while it sits
		part = 3.0;
	}
	float gait = sin(stride * 26.0);
	const vec2 HIP = vec2(.045, -.045);     // y and z
	float rear = .95 * (1.0 - running) + .10 * gait * running;
	if (part > .5 && part < 1.5) {
		// The tail is drawn straight back. Walk along it, turning a little at each step.
		float s = UV.y;
		vec2 at = vec2(.055, -.075);
		float a = mix(.75, .10 + .22 * gait, running);
		float flick = smoothstep(.86, 1.0, sin(t * 1.9)) * .35 * sin(t * 24.0) * (1.0 - running);
		for (int i = 0; i < 8; i++) {
			float step_on = clamp(s * 8.0 - float(i), 0.0, 1.0);
			float k = float(i) / 7.0;
			a += step_on * (mix(k < .55 ? .42 : -.52, .10 * sin(k * 5.0 - stride * 26.0), running) + flick * k);
			at += vec2(sin(a), -cos(a)) * step_on * .0275;
		}
		p = vec3(p.x, at.x + p.y * cos(a), at.y + p.y * sin(a));
		q = vec3(q.x, q.y * cos(a) + q.z * sin(a), q.y * sin(a) - q.z * cos(a));
	} else if (part < 3.5) {
		vec2 body = p.yz - HIP;
		if (part > 2.5) {
			// Forelegs: folded to the mouth when it sits, reaching when it runs.
			vec2 shoulder = vec2(.012, .105);
			float a = mix(-1.15 + .12 * sin(t * 13.0) * step(0.0, sin(t * .9)), .75 * gait, running);
			mat2 m = turned(a);
			body = m * (body - shoulder) + shoulder;
			q.yz = m * q.yz;
		}
		mat2 m = turned(-rear);
		body = m * body;
		q.yz = m * q.yz;
		if (part > 1.5 && part < 2.5) {
			// The head stays level, chews, and looks about.
			vec2 neck = m * vec2(.045, .115);
			mat2 back = turned(rear * .92);
			body = back * (body - neck) + neck;
			q.yz = back * q.yz;
			float look = .55 * (roll(floor(t * .8), 2.0) - .5) * 2.0 * (1.0 - running);
			mat2 yaw = turned(look);
			vec2 h = yaw * vec2(p.x, body.y - neck.y);
			q.xz = yaw * q.xz;
			p.x = h.x;
			body.y = h.y + neck.y;
			body.x += .002 * sin(t * 13.0) * (1.0 - running);
		}
		p.yz = body + HIP;
	} else {
		mat2 m = turned(-.75 * gait * running);
		p.yz = m * (p.yz - HIP) + HIP;
		q.yz = m * q.yz;
	}
	VERTEX = p;
	NORMAL = q;
	up = normalize(MODEL_NORMAL_MATRIX * q);
	COLOR.rgb = to_linear(COLOR.rgb);
}

void fragment() {
	ALBEDO = cel(COLOR.rgb, normalize(up), abs(dot(NORMAL, VIEW)), 1.0);
	ROUGHNESS = 1.0;
}

void light() {
	float lit = dot(NORMAL, LIGHT);
	lit = LIGHT_IS_DIRECTIONAL ? mix(.5, .94, smoothstep(-.04, .04, lit)) : clamp(lit * .5 + .5, 0.0, 1.0);
	DIFFUSE_LIGHT += lit * (LIGHT_IS_DIRECTIONAL ? mix(.3, 1.0, ATTENUATION) : ATTENUATION) * LIGHT_COLOR / PI;
}
