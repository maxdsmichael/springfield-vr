// The glass of the red car on the PC: its windows, and the ribbed glass over its lamps (town/vehicle/red_car.gd). Its colour
// is thin. What one sees of it is what it mirrors: little from the front, much along the car. Rain stands on it in drops.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
#define STUFF
#include "res://shaders/car_finish.gdshaderinc"

uniform float rain = 0.0;        // the town's weather (town/seasons/landscape.gd)
uniform float wet = 0.0;
uniform float lit = 0.0;         // 1: the lamps behind it are on
uniform bool wiping = false;     // the wipers run, and they have drops of their own (town/seasons/windshield.gdshader)

varying vec3 p;
varying vec3 n;

void vertex() {
	p = VERTEX;
	n = NORMAL;
}

// Every drop is a small lens: it turns the sky to its foot, and is dark above. The drops of the family cars
// (shaders/car_glass_dirt.gdshader), in the plane of the pane. Answers what a drop shows, and how much it hides.
vec4 drops(vec3 at, vec3 facing, float water) {
	vec3 a = abs(facing);
	vec2 pane = a.z > a.x ? vec2(at.x, at.y * (a.y > 0.4 ? 1.35 : 1.0)) : at.zy;
	vec3 lens = beads(pane * 74.0, 0.62 * water);
	vec3 more = beads(pane * 31.0 + 3.7, 0.36 * water);
	vec3 run = runs(pane, 0.62 * water);
	lens = more.z > lens.z ? more : lens;
	lens = run.z > lens.z ? run : lens;
	float foot = smoothstep(-0.35, 0.75, -lens.y + 0.25 * lens.x);
	vec3 sees = town_seen(vec3(0.0, 0.62, 0.78), 0.2, rain) * mix(0.16, 1.05, foot) + vec3(0.02) * foot;
	return vec4(sees, lens.z * mix(0.42, 0.72, foot));
}

void fragment() {
	bool lamp = COLOR.a < 0.75;
	float film = max(rain, wet);
	vec3 normal = NORMAL;        // cull_disabled: it looks at you already, from either side
	vec3 out_side = normalize(n);
	float flat_look = 1.0 - clamp(dot(normal, VIEW), 0.0, 1.0);
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, normal);
	vec3 shade = COLOR.rgb;
	float thick = lamp ? 0.05 : 0.17;
	float mirror;
	vec3 seen;
	if (FRONT_FACING) {
		mirror = 0.045 + 0.85 * pow(flat_look, 4.0);
		seen = town_seen(ray, lamp ? 0.6 : 0.03, rain);
		if (lamp) {
			// An upright rib is a small lens: one of its sides gathers the light, and the other one is darker.
			mirror += 0.20 * smoothstep(0.10, 0.62, out_side.x);
			thick += 0.26 * smoothstep(0.10, 0.62, -out_side.x) * (1.0 - lit);
			mirror *= 1.0 - 0.6 * lit;
		}
	} else {                     // from a seat: a little of the dark cabin lies in the pane, and one looks through it
		mirror = 0.02 + 0.30 * pow(flat_look, 5.0);
		thick = 0.05;
		seen = mix(vec3(0.040, 0.030, 0.030), vec3(0.20, 0.15, 0.12), smoothstep(-0.2, 0.9, ray.y)) * mix(0.10, 1.0, daylight);
	}
	// Two layers: the tint, and over it the picture that the pane mirrors.
	float cover = 1.0 - (1.0 - thick) * (1.0 - min(mirror, 0.95));
	ALPHA = cover;
	ALBEDO = shade * thick * (1.0 - mirror) / cover;
	EMISSION = seen * mirror / cover;
	if (film > 0.01 && !lamp && !(wiping && p.z < -0.4 && out_side.y > 0.3)) {
		vec4 drop = drops(p, out_side, film);
		float both = 1.0 - (1.0 - cover) * (1.0 - drop.a);
		EMISSION = (EMISSION * cover * (1.0 - drop.a) + drop.rgb * drop.a) / both;
		ALBEDO *= cover * (1.0 - drop.a) / both;
		ALPHA = both;
	}
	NORMAL = normal;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
}
