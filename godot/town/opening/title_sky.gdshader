// Draw on the far sheet behind the lettering. Measure in the sheet's own metres
// so every speck stays behind the clouds during the push through the title.
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

#include "res://shaders/clouds.gdshaderinc"
#include "res://shaders/dice.gdshaderinc"

uniform sampler2D noon : source_color, repeat_disable;
uniform float hour = 13.2;
uniform float overcast = 0.0;
uniform float snow = 0.0;
uniform float film_time = 0.0;
uniform bool rain = false;
uniform bool gale = false;
uniform bool fall = false;
uniform bool halloween = false;
uniform int lights = 0; // fir, blue and gold, mixed, July, New Year

varying flat vec3 weights;
varying vec2 point;

void vertex() {
	weights = sky_weights(hour);
	point = VERTEX.xy;
}

float seed(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

vec3 night_sky(vec3 sky, vec2 p, float amount) {
	// A star stands anywhere in its cell, so the four nearest cells are asked.
	for (int i = 0; i < 4; i++) {
		vec2 cell = floor(p - 0.5) + vec2(float(i % 2), float(i / 2));
		vec2 d = abs(p - cell - dice(cell + 40.0).xy);
		float star = 1.0 - smoothstep(0.01, 0.11, max(d.x, d.y) + 2.5 * min(d.x, d.y));
		sky += vec3(1.1, 1.2, 1.5) * star * step(0.75, seed(cell)) * amount;
	}
	vec2 m = p - vec2(7.8, 5.0);
	float r = length(m);
	float moon = 1.0 - smoothstep(2.00, 2.04, r);
	if (!halloween) {
		moon *= smoothstep(1.84, 1.88, length(m - vec2(0.80, 0.52)));
	}
	vec3 glow = halloween ? vec3(1.8, 0.52, 0.08) : vec3(1.5, 1.42, 1.01);
	sky += glow * 0.18 * amount * (1.0 - smoothstep(1.8, 3.3, r));
	return mix(sky, glow, moon * amount);
}

// Each scallop of the cable has eight bulbs. The sockets stay vertical.
vec3 string_lights(vec3 sky, vec2 p) {
	float y = p.y + 4.65 + 0.85 * cos(p.x * 0.68);
	float x = p.x * (8.0 * 0.68 / TAU);
	float bulb = floor(x + 0.5);
	vec2 q = vec2(x - bulb, p.y + 4.65 + 0.85 * cos(bulb * TAU / 8.0));
	vec3 ink = vec3(0.018, 0.008, 0.035);
	if (abs(y) < 0.052 || (abs(q.x) < 0.12 && abs(q.y + 0.12) < 0.18)) {
		sky = ink;
	}
	float k = mod(bulb, lights == 4 ? 3.0 : 4.0);
	vec3 gold = vec3(2.0, 1.43, 0.30);
	vec3 red = vec3(2.4, 0.045, 0.072);
	vec3 blue = vec3(0.09, 0.54, 2.5);
	vec3 lamp = k < 1.0 ? red : (k < 2.0 ? gold : (k < 3.0 ? vec3(0.08, 1.65, 0.52) : gold));
	if (lights == 2) {
		lamp = mod(k, 2.0) < 1.0 ? blue : gold;
	} else if (lights == 3 && k > 2.5) {
		lamp = blue;
	} else if (lights == 4) {
		lamp = k < 1.0 ? red : (k < 2.0 ? vec3(1.6) : blue);
	} else if (lights == 5) {
		lamp = mod(k, 2.0) < 1.0 ? gold : vec3(0.42, 1.9, 1.12);
	}
	float r = length((q + vec2(0.0, 0.45)) * vec2(1.14, 0.81));
	sky = mix(sky, ink, 1.0 - smoothstep(0.24, 0.28, r));
	sky = mix(sky, lamp, 1.0 - smoothstep(0.19, 0.22, r));
	return sky + 0.27 * lamp * (1.0 - smoothstep(0.20, 0.55, r));
}

// A field of tilted strokes, flakes or spinning leaves, one to a cell. Each lies anywhere in its cell, so the four
// nearest are asked, and every column of cells falls at a pace of its own. Nothing stands in rows or columns, and
// nothing comes down as one sheet.
vec3 scatter(vec3 sky, vec2 p) {
	bool leaf = fall && !rain && snow == 0.0;
	float drift = gale ? 1.28 : (rain ? 0.42 : 0.25);
	float size = leaf ? 3.7 : (gale ? 0.68 : 1.28);
	float fallen = film_time * (rain ? 9.0 : (gale ? 6.4 : 2.1));
	for (int i = 0; i < 4; i++) {
		float across = (p.x + p.y * drift) / size;
		float column = floor(across - 0.5) + float(i % 2);
		vec3 lane = dice(vec2(column, -900.0));
		float down = (p.y + fallen * mix(0.85, 1.15, lane.x)) / size + 50.0 * lane.y;
		float row = floor(down - 0.5) + float(i / 2);
		vec3 own = dice(vec2(column, row));
		float n = own.z;
		vec2 q = vec2(across - column, down - row) - own.xy;
		if (leaf) {
			float a = 2.5 * film_time + n * TAU;
			q.x += 0.085 * sin(a);
			q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q;
			q.x = abs(q.x);
			float tip = q.x + 0.47 * abs(q.y - 0.031) - 0.045;
			float wing = abs(.54 * q.x + q.y) + .38 * abs(q.x - .045) - .033;
			float edge = min(tip, min(wing, max(q.x - .006, abs(q.y + .079) - .046)));
			vec3 tone = mix(vec3(0.95, 0.07, 0.01), vec3(1.42, 0.61, 0.05), n);
			sky = mix(sky, tone, 1.0 - smoothstep(-0.003, 0.006, edge));
		} else {
			float dist = rain ? length(q * vec2(1.7, 0.15)) : length(vec2(q.x - q.y * drift, q.y));
			float radius = rain ? 0.028 : 0.03 + n * 0.037;
			sky = mix(sky, vec3(0.86, 0.93, 1.20), (rain ? 0.38 : 0.80) * (1.0 - smoothstep(radius * 0.60, radius, dist)));
		}
	}
	return sky;
}

void fragment() {
	vec3 sky = texture(noon, UV).rgb;
	float h = smoothstep(-9.0, 9.0, point.y);
	vec3 twilight = mix(vec3(1.36, 0.44, 0.11), vec3(0.087, 0.041, 0.27), h);
	vec3 midnight = mix(vec3(0.04, 0.11, 0.31), vec3(0.005, 0.008, 0.039), h);
	sky = mix(mix(sky, midnight, weights.z), twilight, weights.y);
	if (halloween || weights.z > 0.01) {
		sky = night_sky(sky, point, halloween ? 1.0 : weights.z);
	}
	vec3 grey = mix(vec3(0.27, 0.35, 0.45), vec3(0.026, 0.037, 0.092), h);
	grey += snow * vec3(0.16, 0.22, 0.34);
	sky = mix(sky, grey * (1.0 - 0.85 * weights.z), smoothstep(0.35, 1.0, overcast));
	if (rain || snow > 0.0 || fall) {
		sky = scatter(sky, point);
	}
	if (lights > 0 && point.y < -3.5) {
		sky = string_lights(sky, point);
	}
	ALBEDO = sky;
}
