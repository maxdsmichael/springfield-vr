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

void fragment() {
	bool lamp = COLOR.a < 0.75;
	float film = max(rain, wet);
	vec3 normal = NORMAL;        // cull_disabled: it looks at you already, from either side
	vec3 out_side = normalize(n);
	float drop = 0.0;
	if (film > 0.01 && !(wiping && p.z < -0.4 && out_side.y > 0.3)) {
		vec4 water = rain_on(p, out_side, film);
		drop = water.w;
		normal = normalize(normal + mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * water.xyz * (FRONT_FACING ? 0.9 : -0.9));
	}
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
	if (drop > 0.0) {            // a drop turns the street upside down: pale below, dark above
		vec3 turned = mat3(INV_VIEW_MATRIX) * refract(-VIEW, normal, 0.75);
		seen = mix(seen, town_seen(vec3(turned.x, -turned.y + 0.1, turned.z), 0.1, rain), drop);
		mirror = max(mirror, 0.62 * drop);
	}
	// Two layers: the tint, and over it the picture that the pane mirrors.
	float cover = 1.0 - (1.0 - thick) * (1.0 - min(mirror, 0.95));
	ALPHA = cover;
	ALBEDO = shade * thick * (1.0 - mirror) / cover;
	EMISSION = seen * mirror / cover;
	NORMAL = normal;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
}
