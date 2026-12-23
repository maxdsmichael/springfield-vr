// Small birds. Sparrows sit on a wire: the instance stands at one end of the span and its first column
// reaches to the other. Ducks paddle round a pond: the first column is the pond's radius, and the second how
// far the water rises in a storm.
shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, specular_disabled, shadows_disabled;
#include "res://town/life/life.gdshaderinc"

uniform bool ducks = false;
uniform float reach = 70.0;
uniform float pool = 0.0;      // how wet the town is (weathering.gdshaderinc)

// The wires are drawn in six straight pieces (street_props.gd), so sit on those and not on the curve.
vec3 on_wire(float along, vec3 from, vec3 run, float sag) {
	float k = clamp(along, 0.0, 1.0) * 6.0;
	float a = floor(k) / 6.0;
	float b = min(a + 1.0 / 6.0, 1.0);
	float drop = mix(a * (1.0 - a), b * (1.0 - b), fract(k)) * 4.0 * sag;
	return from + run * along - vec3(0.0, drop, 0.0);
}

void vertex() {
	float mine = INSTANCE_CUSTOM.x;
	float t = film_seconds() + mine * 90.0;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 run = MODEL_MATRIX[0].xyz;
	float part = floor(COLOR.a * 10.0 + .5);
	vec3 p = VERTEX;
	vec3 q = NORMAL;
	vec3 at;
	vec2 way;
	float fly = 0.0;
	float here = turn_up(INSTANCE_CUSTOM.w);
	float gone = 1.0 - here;
	if (ducks) {
		// They all go round one way, each at its own angle. Nobody ever gains more than a fifth of a radian
		// on the next, so no two can meet.
		float r = length(run);
		float turn = film_seconds() * TAU * 63.0 / 3600.0 + mine * TAU + .1 * sin(t * .13);
		float ring = r * (.45 + .4 * INSTANCE_CUSTOM.y + .12 * sin(t * .17 + mine * 9.0));
		at = root + vec3(cos(turn) * ring, .012 * sin(t * 1.7) + MODEL_MATRIX[1].y * pool, sin(turn) * ring);
		way = vec2(-sin(turn), cos(turn));
		if (INSTANCE_CUSTOM.z < .5 && part < 4.5) {      // a hen is brown all over
			COLOR.rgb = vec3(.98, .74, .50) * min(dot(COLOR.rgb, vec3(.3, .5, .2)), .72);
		}
		p.z += .018 * UV.y * sin(t * 3.1);      // the head nods a little with every stroke, and the neck bends with it
	} else {
		float lap = 6.0 + 7.0 * INSTANCE_CUSTOM.z;
		float n = floor(t / lap);
		float f = fract(t / lap) * lap - lap;     // counts up to the next move
		float span = length(run);
		// Each keeps to its own hand's breadth of wire, so no two ever sit in the same place.
		float a = INSTANCE_CUSTOM.y + (roll(n, mine) - .5) * .30 / span;
		float b = INSTANCE_CUSTOM.y + (roll(n + 1.0, mine) - .5) * .30 / span;
		// Most moves are a side step. One in four is a turn over the garden and back.
		float round_trip = step(.75, roll(n, mine + 3.0));
		float u = clamp(1.0 + f / mix(.24, 3.4, round_trip), 0.0, 1.0);
		float over = sin(PI * u);
		vec2 side = normalize(vec2(-run.z, run.x)) * (fract(mine * 7.3) < .62 ? 1.0 : -1.0);
		vec2 line = normalize(run.xz);
		at = on_wire(mix(a, b, smoothstep(0.0, 1.0, u)), root, run, MODEL_MATRIX[1].x);
		at.y += MODEL_MATRIX[1].y + over * mix(.05, .9, round_trip);
		float turn = TAU * u;
		vec2 ring = (side * (1.0 - cos(turn)) + line * sin(turn)) * round_trip * (1.1 + mine);
		at.xz += ring;
		vec2 heading = side * sin(turn) + line * cos(turn);
		fly = max(round_trip * smoothstep(0.0, .2, over), step(here, .999));
		way = normalize(mix(side, heading, round_trip * smoothstep(0.0, .3, over)) + vec2(.0001));
		vec2 off = normalize(side + vec2(mine - .5, .4 - mine));
		way = normalize(mix(way, off, smoothstep(0.0, .15, gone)) + vec2(.0001));
		at += vec3(off.x, .42, off.y) * gone * gone * 34.0;
		// Look left, look right, tip the tail.
		float glance = floor(t * (.7 + .5 * mine));
		float look = (roll(glance, mine) - .5) * 2.0 * (1.0 - fly);
		if (part > 1.5 && part < 2.5) {
			mat2 yaw = mat2(vec2(cos(look), sin(look)), vec2(-sin(look), cos(look)));
			vec3 neck = vec3(0.0, .075, .030);
			p -= neck;
			p.xz = yaw * p.xz;
			q.xz = yaw * q.xz;
			p += neck;
		} else if (part > 2.5 && part < 3.5) {
			float tip = .22 * smoothstep(.8, 1.0, sin(t * 2.6)) * (1.0 - fly);
			p.y += tip * p.z * -1.0;
		} else if (part > .5 && part < 1.5) {
			// Wings lie along the back, or beat.
			float open = fly * (.55 + .75 * sin(t * 47.0));
			float s = sign(p.x);
			vec3 hinge = vec3(s * .034, .066, .015);
			p -= hinge;
			vec2 lay = vec2(abs(p.x) + (-p.z) * fly * .9, p.y);
			p.z *= mix(1.0, .45, fly);
			lay = mat2(vec2(cos(open), sin(open)), vec2(-sin(open), cos(open))) * lay;
			p.x = s * lay.x;
			p.y = lay.y;
			p += hinge;
		} else if (part > 3.5) {
			p.y *= 1.0 - .7 * fly;       // feet tucked up
		}
		p.y += .006 * sin(t * 2.1) * (1.0 - fly);
		// Cold birds fluff up into balls.
		p.xz *= 1.0 + .22 * INSTANCE_CUSTOM.z * dull;
	}
	float size = (.92 + .16 * INSTANCE_CUSTOM.z) * smoothstep(0.0, .12, here);
	size *= 1.0 - smoothstep(reach * .8, reach, distance(at, CAMERA_POSITION_WORLD));
	mat3 stand = mat3(vec3(way.y, 0.0, -way.x), vec3(0.0, 1.0, 0.0), vec3(way.x, 0.0, way.y));
	up = stand * q;
	COLOR.rgb = to_linear(COLOR.rgb * (.90 + .2 * fract(mine * 5.3)));
	VERTEX = (VIEW_MATRIX * vec4(at + stand * p * size, 1.0)).xyz;
	NORMAL = mat3(VIEW_MATRIX) * up;
}

void fragment() {
	bool wake = COLOR.a > .45;     // flat on the water, so it has no edge to darken
	ALBEDO = wake ? COLOR.rgb : cel(COLOR.rgb, normalize(up), abs(dot(NORMAL, VIEW)), 1.0);
	ROUGHNESS = 1.0;
}

void light() {
	float lit = dot(NORMAL, LIGHT);
	lit = LIGHT_IS_DIRECTIONAL ? mix(.5, .94, smoothstep(-.04, .04, lit)) : clamp(lit * .5 + .5, 0.0, 1.0);
	DIFFUSE_LIGHT += lit * (LIGHT_IS_DIRECTIONAL ? mix(.3, 1.0, ATTENUATION) : ATTENUATION) * LIGHT_COLOR / PI;
}
