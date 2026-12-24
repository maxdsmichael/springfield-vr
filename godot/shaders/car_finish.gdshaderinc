// Section boundaries in the car's level, closed pose. Keep in step with CarWash._section.
uniform bool bodywork;
uniform bool outside;
uniform bool roams = false;      // a car of the town. Then lib/car_wash.gd says how much of the rain falls on it
uniform int finished = 0;
uniform int shine_section = 0;
uniform float wetness = 0.0;
uniform vec2 weather = vec2(0.0);

int section_of(vec3 p) {
	if (!bodywork) { return 0; }
	if (abs(p.x) > 0.765 && p.y < 0.86) { return p.x < 0.0 ? 3 : 4; }
	if (p.z < -1.03) { return 0; }
	return p.z > 1.4 ? 2 : 1;
}

float exposure(vec3 p) {
	return outside || roams ? 1.0 : smoothstep(1.42, 2.34, p.z);
}

#ifdef STUFF
#include "res://shaders/speck.gdshaderinc"
#include "res://shaders/film_clock.gdshaderinc"

// What the lacquer, the chrome and the glass of a car drawn for the PC mirror: the sky, a bright horizon, the dark line
// of the houses and trees, and the pale street. Nothing here has a real mirror image. A dull thing sees it all soft.
uniform float daylight = 0.0;
uniform float open_air = 1.0;      // how far the door of its garage is open, or 2 out in the street (CarWash.weather)

vec3 town_seen(vec3 ray, float dull, float rain) {
	float soft = 0.015 + dull * 0.45;
	float way = atan(ray.x, ray.z + 1e-5);
	float roofs = 0.13 + 0.05 * sin(way * 3.0 + 1.0) + 0.025 * sin(way * 7.0 + 2.0);
	// Wet things mirror sharply, so there the houses beside the street count, not only the skyline far away.
	roofs += rain * (0.17 + 0.05 * clamp(4.0 * sin(way * 9.0 + 0.5), -1.0, 1.0));
	vec3 sky = mix(vec3(0.80, 0.91, 0.98), vec3(0.22, 0.47, 0.84), smoothstep(0.10, 0.85, ray.y));
	vec3 homes = mix(vec3(0.10, 0.14, 0.12), vec3(0.24, 0.20, 0.19), 0.5 + 0.5 * sin(way * 5.0));
	vec3 ground = mix(vec3(0.42, 0.40, 0.38), vec3(0.17, 0.16, 0.17), smoothstep(-0.10, -0.95, ray.y));
	vec3 low = mix(ground, homes, smoothstep(-0.04 - soft, -0.02 + soft, ray.y));
	vec3 seen = mix(low, sky, smoothstep(roofs - soft, roofs + soft, ray.y));
	seen = mix(seen, vec3(dot(seen, vec3(0.3, 0.55, 0.15))) * vec3(0.72, 0.76, 0.82), rain);
	// By night there is still a little of the sky, and of the street under its lamps.
	return seen * mix(vec3(0.030, 0.034, 0.055), vec3(1.0), daylight);
}

// On a thin bead the whole street lies within a few pixels, and its line of houses would break into dashes that crawl with
// every move of the head. So a thing sees it at least this dull: its edges are then as soft as one pixel is wide.
float pixel_dull(vec3 ray) {
	return 2.2 * fwidth(ray.y);
}

vec3 street(vec3 ray, float dull) {
	return town_seen(ray, dull, weather.x);
}

// The same for a car in its garage: a dark floor, walls and a paler ceiling, and the street only where the door is open.
vec3 around(vec3 ray, float dull, vec3 p) {
	float share = outside && !roams || open_air > 1.5 ? 1.0 : open_air * smoothstep(1.42, 2.34, p.z);
	if (share > 0.99) { return street(ray, dull); }
	float soft = 0.12 + dull * 0.5;
	vec3 hall = mix(vec3(0.09, 0.085, 0.10), vec3(0.25, 0.24, 0.30), smoothstep(-0.2 - soft, soft, ray.y));
	hall = mix(hall, vec3(0.44, 0.43, 0.46), smoothstep(0.55 - soft, 0.55 + soft, ray.y));
	return share < 0.01 ? hall : mix(hall, street(ray, dull), share);
}

// Rain that stands in drops. One drop in each square of a net, in its own place and of its own size, and some squares are
// empty. Answers which way the drop leans here (xy, 1 at its edge) and how much of it there is (z).
vec3 beads(vec2 at, float share) {
	vec2 cell = floor(at);
	float size = speck(cell + 113.0);
	float r = 0.09 + 0.33 * size * size;
	vec2 middle = mix(vec2(r), vec2(1.0 - r), vec2(speck(cell), speck(cell + 57.0)));
	vec2 d = (fract(at) - middle) / r;
	float far = length(d);
	float small = 1.0 - smoothstep(0.3, 0.8, length(fwidth(at)));    // too small for a pixel: it melts away and does not crawl
	return vec3(d, step(speck(cell + 211.0), share) * (1.0 - smoothstep(0.8, 1.0, far)) * small);
}

// Drops that got too heavy and run down in lanes, each with a wet trail behind it. at: metres along the panel, and up.
vec3 runs(vec2 at, float share) {
	float lane = floor(at.x * 17.0);
	float own_way = speck(vec2(lane, 5.0));
	float down = at.y * 1.7 + own_way * 9.0 + film_seconds() * (0.07 + 0.25 * own_way * own_way);
	float side = fract(at.x * 17.0) - 0.5 - 0.13 * sin(at.y * 21.0 + own_way * 40.0);
	float up = fract(down);
	vec2 d = vec2(side, (up - 0.12) * 7.0) / (0.09 + 0.07 * own_way);
	float head = 1.0 - smoothstep(0.75, 1.0, length(d));
	float thin = 0.055 * (1.0 - 0.6 * up);
	float wide = max(thin, fwidth(at.x) * 17.0);       // a trail under a pixel wide gets paler, or it would break into dots
	float trail = thin / wide * (1.0 - smoothstep(wide * 0.5, wide, abs(side))) * smoothstep(0.10, 0.17, up) * (1.0 - smoothstep(0.35, 0.95, up));
	float here = step(speck(vec2(lane, floor(down))), share) * (1.0 - smoothstep(0.3, 0.8, fwidth(at.x) * 17.0));
	return vec3(head > trail ? d : vec2(side / thin, 0.0), max(head, trail * 0.55) * here);
}

// The drops at a place of the car. facing: the way its skin looks there. film: how wet it is. They stand on what lies flat
// and run down the sides. Answers how a drop bends the skin there (xyz, in the car's own frame) and how much of it there is.
vec4 rain_on(vec3 at, vec3 facing, float film) {
	float top = smoothstep(0.45, 0.8, facing.y);
	if (top > 0.01) {
		vec3 one = beads(at.xz * 58.0, 0.70 * film * top);
		vec3 two = beads(at.xz * 25.0 + 7.3, 0.26 * film * top * top);
		vec3 lean = two.z > one.z ? two : one;
		return vec4(vec3(lean.x, 0.0, lean.y) * lean.z * top, max(one.z, two.z) * top);
	}
	if (abs(facing.y) < 0.6) {
		bool sideways = abs(facing.x) > abs(facing.z);
		vec3 one = runs(vec2(sideways ? at.z : at.x, at.y), 0.7 * film);
		return vec4(vec3(sideways ? 0.0 : one.x, -one.y, sideways ? one.x : 0.0) * one.z, one.z);
	}
	return vec4(0.0);
}

// Water fills what makes dry lacquer soft. So wet paint is darker, and the sky in it is sharp: seen from above a deep
// colour, and along the panel a clear picture of the roofs. A bright soft one all over looks like fog on the paint.
float soaked(float film, float drop) {
	return 1.0 - 0.42 * film - 0.10 * drop;
}

// How soft the street is in the lacquer. In dry paint a sharp line of roofs reads as a fold in the metal.
float lacquer_dull(float film) {
	return mix(0.55, 0.18, film);
}

// How much of it the lacquer mirrors. along: 0 looking straight at the panel, 1 looking along it.
float lacquer_mirrors(float along, float film) {
	return mix(0.05 + 0.62 * along, 0.035 + 0.66 * along, film);
}
#endif

// A narrow moving highlight follows the initial flash across a freshly finished section.
float polish(vec3 p, int zone, float flash) {
	if (zone != shine_section || flash <= 0.0) { return 0.0; }
	float across = abs(p.x) > 0.76 ? p.z * 0.36 : p.x;
	float streak = across + (p.y - 0.68) * 0.38 - 1.42 + flash * 2.84;
	return 0.48 * flash * flash + 0.68 * (1.0 - smoothstep(0.015, 0.105, abs(streak)));
}
