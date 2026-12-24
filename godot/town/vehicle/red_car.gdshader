// The paint of the red car on the PC (town/vehicle/red_car.gd): lacquer, chrome, rubber, coloured lenses, the bowls of its
// lamps, printed dials. The colour comes from the corners, already as light, and their spare alpha says what it is.
// What lacquer and chrome mirror, and how rain lies on them, is the same as on the family cars (car_finish.gdshaderinc).
shader_type spatial;
#define STUFF
#include "res://shaders/car_finish.gdshaderinc"

uniform bool indoors = false;    // it is in the cabin: it sees the windows from inside, and no rain falls on it
uniform bool tyre = false;       // a wheel about x
uniform float lit = 0.0;         // 1: its lamps and its dials are on
uniform float rain = 0.0;        // the town's weather (town/seasons/landscape.gd)
uniform float wet = 0.0;         // stays after the rain while things dry

const int LACQUER = 20;
const int SHADOW = 19;           // bare dark plastic, and the floor of a gap
const int RUBBER = 16;
const int LENS = 14;             // coloured glass with flutes in it
const int BOWL = 12;             // the mirror behind a head lamp, and its bulb
const int PRINT = 10;            // the face of a dial and what is printed on it
const int SATIN = 6;             // smooth plastic: a knob, the rim of the steering wheel
const int VINYL = 4;
const int METAL = 1;

varying vec3 p;
varying vec3 n;

void vertex() {
	p = VERTEX;
	n = NORMAL;
}

// What bright things in the cabin see: the windows all round, the dark floor and the pale lining.
vec3 cabin(vec3 ray, float dull) {
	float soft = 0.05 + dull * 0.4;
	vec3 lining = vec3(0.34, 0.23, 0.17) * mix(0.06, 1.0, daylight);
	vec3 seen = mix(vec3(0.045, 0.028, 0.030) * mix(0.3, 1.0, daylight), town_seen(ray, 0.2 + dull, rain), smoothstep(-0.06 - soft, -0.02 + soft, ray.y));
	return mix(seen, lining, smoothstep(0.50 - soft, 0.50 + soft, ray.y));
}

void fragment() {
	vec3 paint = COLOR.rgb;
	int kind = int(COLOR.a * 20.0 + 0.5);
	vec3 a = abs(n);
	vec2 at = a.y > 0.6 ? p.xz : (a.x > a.z ? p.zy : p.xy);
	float px = max(length(fwidth(p)), 0.00005);    // metres of the car under one pixel: grain finer than that fades out
	vec3 normal = NORMAL;
	mat3 to_eye = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX);
	float film = indoors ? 0.0 : max(rain, wet);
	float rough = 0.42;
	float shine = 0.5;
	float coat = 0.0;
	float metal = 0.0;
	float dusty = 0.0;
	vec3 glow = vec3(0.0);
	if (kind == METAL) {
		metal = 1.0;
		rough = 0.16;
		shine = 0.7;
	} else if (kind == LACQUER) {
		// Road film thickens toward the sills. A breath of orange peel keeps a big panel from looking like plastic.
		dusty = indoors ? 0.0 : tyre ? 0.25 : 1.0 - smoothstep(0.24, 0.60, p.y + 0.10 * cloud(p.xz * 5.0 + p.y * 3.0));
		paint = mix(paint, vec3(0.36, 0.32, 0.29), dusty * 0.16 * (1.0 - 0.6 * film));
		rough = mix(0.30, 0.70, dusty * (1.0 - film));
		coat = (1.0 - 0.6 * dusty * (1.0 - film)) * smoothstep(0.03, 0.12, max(paint.r, max(paint.g, paint.b)));
	} else if (kind == SHADOW) {
		rough = 0.85;
		shine = 0.12;
	} else if (kind == RUBBER) {
		paint *= 0.94 + 0.12 * cloud(at * 160.0);
		rough = 0.82;
		shine = 0.22;
		if (tyre) {
			float r = length(p.yz);
			float turn = atan(p.y, p.z);
			float wall = smoothstep(0.7, 0.9, a.x);
			float sharp = 1.0 - smoothstep(0.004, 0.02, px);
			float ring = 1.0 - smoothstep(0.0015, 0.004, abs(r - 0.262));
			paint *= 1.0 + wall * sharp * 0.5 * ring;
			paint = mix(paint, vec3(0.20, 0.18, 0.17), 0.26 * (1.0 - film) * cloud(vec2(turn * 7.0, p.x * 30.0)));    // road dust
		}
	} else if (kind == LENS) {
		// Flutes pressed into the back of the glass: they bend what light comes through it. Upright ones, as on old cars.
		float fine = 1.0 - smoothstep(0.0012, 0.005, px);
		float flute = sin(p.x * 1150.0);
		normal = normalize(normal + to_eye * vec3(cos(p.x * 1150.0) * 0.20 * fine, 0.0, 0.0));
		float deep = clamp(dot(normal, VIEW), 0.0, 1.0);
		paint *= mix(0.42, 1.12, deep * deep) * (1.0 + 0.16 * flute * fine);
		rough = 0.18;
		coat = 0.9;
		if (p.z > 0.0 && COLOR.g < 0.25) {
			// The tail lamps, brightest in the middle of each cell.
			vec2 cell = vec2(fract((abs(p.x) - 0.633) / 0.128 + 0.5) - 0.5, (p.y - 0.667) / 0.16);
			float heart = exp(-dot(cell, cell) * 9.0);
			glow = lit * mix(vec3(0.42, 0.010, 0.010), vec3(1.00, 0.13, 0.07), heart) * (0.88 + 0.12 * flute * fine);
		} else if (p.z < 0.0) {
			glow = lit * paint * 0.35;
		}
	} else if (kind == BOWL) {
		// The mirror behind a lamp gathers what is in front of the car. Lit, it is brightest at the bulb.
		vec2 off = vec2(abs(abs(abs(p.x) - 0.632) - 0.09), p.y - 0.66) / 0.075;
		float away = length(off);
		float turned = clamp(dot(normal, VIEW), 0.0, 1.0);
		float ring = 0.90 + 0.10 * sin(away * 21.0);
		vec3 hot = mix(vec3(1.0, 0.90, 0.66) * 0.92, vec3(0.80, 0.50, 0.22) * 0.8, smoothstep(0.12, 1.0, away)) * ring * mix(0.50, 1.05, turned * turned);
		hot = mix(hot, vec3(1.3, 1.29, 1.01), exp(-away * away * 7.0));
		glow = hot * lit;
		metal = COLOR.r > 0.85 ? 0.0 : 1.0;        // the bulb is of pale glass
		coat = 1.0 - metal;
		rough = 0.10;
		paint *= 1.0 - 0.9 * lit;
	} else if (kind == PRINT) {        // the dials have a light behind them, and the plate at the back a lamp over it
		rough = 0.55;
		shine = 0.3;
		glow = paint * vec3(1.0, 0.80, 0.52) * 0.32 * lit * (1.0 - 0.75 * daylight) * (indoors ? 1.0 : 0.45 * step(0.0, p.z));
	} else if (kind == SATIN) {
		rough = 0.30;
		coat = 0.35;
	} else {
		float pebble = cloud(at * 330.0) - 0.5;
		paint *= 1.0 + 0.15 * pebble * (1.0 - smoothstep(0.0015, 0.006, px)) + 0.07 * (cloud(at * 17.0) - 0.5);
		rough = 0.66;
	}
	float drop = 0.0;
	if (film > 0.01 && kind != RUBBER && kind != SHADOW && !tyre) {
		vec4 water = rain_on(p, normalize(n), film);
		drop = water.w;
		normal = normalize(normal + to_eye * water.xyz * 0.75);
		paint *= mix(1.0, soaked(film, drop), 1.0 - metal);
	}
	float along = pow(1.0 - clamp(dot(normal, VIEW), 0.0, 1.0), 5.0);
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, normal);
	float dull = max(mix(lacquer_dull(film), rough * 0.5, metal), pixel_dull(ray));
	vec3 seen = indoors ? cabin(ray, dull) : town_seen(ray, dull, rain);
	float steady = 1.0 - smoothstep(0.25, 0.8, length(fwidth(n)));    // an edge under a pixel wide would sparkle
	coat *= steady;
	vec3 mirrored = seen * coat * lacquer_mirrors(along, film)
			+ mix(vec3(dot(seen, vec3(0.3, 0.55, 0.15))), seen, 0.55) * paint * metal * mix(0.55, 1.0, steady) * (0.95 + 0.35 * along);
	if (drop > 0.0) {
		mirrored += town_seen(ray, 0.05, rain) * drop * 0.15;      // a drop is round, so it sees the whole sky, small and sharp
	}
	if (indoors) {
		// What the windows let in lies on everything in there, warm from the lining. No light of the house does that.
		glow += paint * vec3(0.20, 0.175, 0.15) * daylight * (1.0 - metal);
	}
	NORMAL = normal;
	// Chrome has little light of its own. But by night it mirrors next to nothing, and the bumpers would be black.
	ALBEDO = paint * mix(1.0 - 0.35 * along * coat, mix(0.60, 0.22, smoothstep(0.0, 0.5, daylight)), metal);
	EMISSION = mirrored + glow;
	ROUGHNESS = rough;
	SPECULAR = shine;
	METALLIC = 0.4 * metal;
	CLEARCOAT = coat * smoothstep(0.0, 0.2, daylight);             // with no sky to mirror it is only a glare round a lamp
	CLEARCOAT_ROUGHNESS = 0.10;
}
