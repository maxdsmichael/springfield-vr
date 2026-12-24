// The New Year ball: the dark core with its sockets, and the bulbs on it (ball.gd). Both are bent by
// the same function, so the bulbs stay in their sockets when the ball is crushed. A bulb is one
// instance: INSTANCE_CUSTOM is the way it points and when it flickers, 0 to 1, or -1 once it has popped
// out. Its colour is three more chances of its own. The core has no alpha in its paint, and a bulb has.
shader_type spatial;
render_mode specular_disabled;

uniform mat3 hang = mat3(1.0);      // how it is turned
uniform float crush = 0.0;          // 0 round, 1 a wreck
uniform float ridge = .8;           // metres from its middle down to the point of the roof
uniform float power = 1.0;
uniform float strain = 0.0;         // the latch is pulling hard: bulbs drop out by turns
uniform float beat = 0.0;           // seconds of the show, for the flicker
uniform float whole = 1.0;          // the share of the bulbs that still have their glass
uniform vec3 warm : source_color = vec3(1., .52, .10);
uniform vec3 hot : source_color = vec3(1., .77, .30);
uniform vec3 dead : source_color = vec3(.62, .50, .34);     // a bulb without light
varying flat float glow;
varying flat float glass;

vec3 fold(vec3 p, vec3 way, float flat_at, float share) {
	way = normalize(way);
	return p - way * max(dot(p, way) - flat_at, 0.) * share;
}

vec3 bent(vec3 p) {
	p = hang * p;
	if (crush <= 0.) { return p; }
	// It caves in on two sides, creases, spreads at the bottom, and drapes over the point of the roof.
	vec3 q = fold(p, vec3(.72, .62, .40), .34, .85);
	q = fold(q, vec3(-.70, .35, .62), .50, .80);
	q = fold(q, vec3(-.25, .95, -.1), .52, .45);
	q += normalize(p) * .075 * sin(p.x * 8. + 1.) * sin(p.y * 7. + 2.) * cos(p.z * 6. + .7);
	float low = smoothstep(.45, -.55, p.y);
	q.x *= 1. + .34 * low;
	q.z = q.z * .74 - .12;
	float roof = .05 - ridge - .3657 * abs(q.x);
	float under = max(roof - q.y, 0.);
	q.x += sign(q.x) * under * .55;
	q.y = max(q.y, .05 - ridge - .3657 * abs(q.x) + .10 * (1. - exp(-3. * under)));
	return mix(p, q, crush);
}

void vertex() {
	glass = step(.5, COLOR.a);
	if (glass > .5) {
		vec3 own = COLOR.rgb;    // that it breaks, that it goes out, and how fast it flickers
		float when = INSTANCE_CUSTOM.w;
		bool gone = when < 0. || own.x > whole;
		VERTEX = bent(INSTANCE_CUSTOM.xyz) + (gone ? vec3(0.) : VERTEX);
		glow = power;
		// Each keeps a time of its own, and none comes on more than three times in a second (decision T10).
		float turn = fract(when + beat * mix(1.3, 2.7, own.z));
		glow *= 1. - .9 * strain * step(.42, turn);
		// In the wreck one in three is dead, and a few cannot decide.
		glow *= crush < .5 ? 1. : own.y < .30 ? 0. : own.y < .42 ? step(.5, turn) : 1.;
	} else {
		VERTEX = bent(VERTEX);
		glow = power * mix(1. - .7 * strain, .35, crush);
		if (!OUTPUT_IS_SRGB) {
			COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
		}
	}
}

void fragment() {
	if (glass > .5) {
		float middle = clamp(dot(NORMAL, VIEW), 0., 1.);
		vec3 light = mix(warm, hot, middle * middle);
		ALBEDO = mix(dead, warm * .3, min(glow, 1.));
		EMISSION = light * (OUTPUT_IS_SRGB ? sqrt(glow) : 1.5 * glow);
		ROUGHNESS = .3;
	} else {
		// The bulbs all round light the metal between them.
		ALBEDO = COLOR.rgb;
		EMISSION = COLOR.rgb * warm * .9 * (OUTPUT_IS_SRGB ? sqrt(glow) : glow);
		ROUGHNESS = .6;
	}
}
