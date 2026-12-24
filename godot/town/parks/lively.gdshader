// What moves or glows in the parks: ponds, fountains, koi, ducks, swings, butterflies, lamps. All of it is
// drawn in one go for each park and worked out here, so nothing in the parks needs a script while you play.
// See lively.gd for what each corner carries. CUSTOM0 is the thing's own anchor and number.
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/film_clock.gdshaderinc"
#include "res://town/terrain/ground.gdshaderinc"
#include "res://town/weather/weathering.gdshaderinc"
#include "res://shaders/dice.gdshaderinc"

uniform vec2 wind = vec2(0.0);
uniform vec4 lit = vec4(0.0);      // the lamps of each park, by its number
uniform float fair = 1.0;          // butterflies are about

const float WATER = 0.0;       // UV.x metres from the rim, UV2.x radius of a fountain's landing ring
const float HOLLOW = 1.0;      // a pond in the open ground: the shore is wherever the land meets it
const float JET = 2.0;         // UV.x along the arc 0 to 1, UV.y the same in seconds
const float VEIL = 3.0;        // the overflow of a bowl: UV.x metres round it, UV.y 0 to 1 down
const float KOI = 4.0;         // UV along and across the fish, UV2.x the size of its rounds
const float DUCK = 5.0;        // UV2.x the size of its rounds
const float SWING = 6.0;       // UV the line it hangs from
const float LAMP = 7.0;        // UV2.x which park
const float WINGS = 8.0;       // UV.x out along the wing
const float STILL = 9.0;

const vec3 DEEP = vec3(.045, .225, .33);
const vec3 SHALLOW = vec3(.10, .37, .45);
const vec3 GLINT = vec3(.48, .76, .82);
const vec3 FOAM = vec3(.86, .95, .98);

varying flat float part;
varying vec3 world;
varying vec3 facing;
varying flat vec2 middle;
varying flat vec2 stream;      // a fountain's arc: its number, and how far its clock is ahead

float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

vec2 rounds(float t, float n, vec2 size) {
	float reach = .72 + .22 * sin(t * .61 + n * 2.0);
	return vec2(cos(t + n * 1.9), sin(t + n * 1.9)) * size * reach + size * .10 * vec2(sin(t * 2.3 + n), cos(t * 1.7 + n));
}

void vertex() {
	part = UV2.y;
	vec3 pin = CUSTOM0.xyz;
	middle = pin.xz;
	float n = CUSTOM0.w;
	float now = film_seconds();
	float frozen = smoothstep(.2, .4, snow);
	facing = NORMAL;
	float breeze = min(length(wind), 14.0);
	if (part == WATER) {
		VERTEX.y += .035 * frozen;
	} else if (part == HOLLOW) {
		// The rain garden fills in a storm and drains in the days after it.
		VERTEX.y += COLOR.r * smoothstep(0.0, .9, pool);
	} else if (part == JET) {
		float s = UV.x;
		// Or the arcs of a fountain would all throw the same drop at the same moment.
		stream = vec2(n, 60.0 * dice(vec2(n, 8.0)).x);
		float pulse = .75 + .35 * sin((UV.y - now + stream.y) * 21.0) * s;
		VERTEX = mix(VERTEX - NORMAL * UV2.x, VERTEX, pulse);
		VERTEX.xz += wind * .012 * s * s + .012 * s * vec2(sin(now * 3.1 + n), cos(now * 2.7 + n * 2.0));
		if (frozen > 0.0) { VERTEX = pin; }
	} else if (part == VEIL) {
		if (frozen > 0.0) { VERTEX = pin; }
	} else if (part == KOI || part == DUCK) {
		bool fish = part == KOI;
		vec2 size = vec2(1.0, .7) * UV2.x;
		float t = now * (fish ? .16 + .09 * hash(n) : .055) * (mod(n, 2.0) < 1.0 ? 1.0 : -1.0) + n * 5.0;
		vec2 at = rounds(t, n, size);
		float ahead = mod(n, 2.0) < 1.0 ? .03 : -.03;
		vec2 way = normalize(rounds(t + ahead, n, size) - at);
		vec3 p = VERTEX - pin;
		if (fish) {
			p.z += sin(now * 6.0 + n * 3.0 - UV.x * 5.0) * .028 * (1.0 - UV.x);
			facing = vec3(0.0, 1.0, 0.0);
		} else {
			p.y += .010 * sin(now * 1.6 + n * 2.0);
		}
		mat2 turn = mat2(way, vec2(-way.y, way.x));
		p.xz = turn * p.xz;
		facing.xz = turn * facing.xz;
		NORMAL = facing;
		VERTEX = pin + p + vec3(at.x, 0.0, at.y);
		if (frozen > 0.0) { VERTEX = pin; }
	} else if (part == SWING) {
		vec3 axis = vec3(UV.x, 0.0, UV.y);
		float swing = (.022 + .013 * breeze) * sin(now * 1.75 + n * 1.3) + .007 * breeze * sin(now * .83 + n);
		vec3 p = VERTEX - pin;
		float c = cos(swing);
		float s = sin(swing);
		VERTEX = pin + p * c + cross(axis, p) * s + axis * dot(axis, p) * (1.0 - c);
		facing = facing * c + cross(axis, facing) * s;
		NORMAL = facing;
	} else if (part == WINGS) {
		vec3 p = VERTEX - pin;
		float beat = abs(sin(now * (9.0 + 3.0 * hash(n)) + n)) * 1.25;
		p = vec3(p.x * cos(beat), p.y + abs(p.x) * sin(beat), p.z);
		float t = now * .5 + n * 7.0;
		float heading = t * 1.1 + sin(t * 1.7);
		p.xz = mat2(vec2(cos(heading), sin(heading)), vec2(-sin(heading), cos(heading))) * p.xz;
		VERTEX = pin + p + vec3(sin(t * 1.3) * 1.5 + sin(t * 2.9) * .4, .25 * sin(t * 3.7) + .12 * sin(t * 9.0), cos(t * 1.1) * 1.4);
		facing = vec3(0.0, 1.0, 0.0);
		NORMAL = facing;
		if (fair < .5) { VERTEX = pin; }
	}
	world = VERTEX;
	if (!OUTPUT_IS_SRGB && part != HOLLOW) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + .055) / 1.055, vec3(2.4)), step(.04045, COLOR.rgb));
	}
}

// Curved lights that slide over still water: the edges of two slow patterns, broken up by a third.
float ripples(vec2 p, float now, float px) {
	float a = texture(blobs, p * .21 + vec2(now * .011, now * .007)).r + texture(blobs, p.yx * .33 - vec2(now * .009, -now * .012)).r;
	float line = abs(fract(a * 1.25) - .5);
	float thin = .022 * smoothstep(.57, .72, texture(blobs, p * .13 + now * .006).r);
	return (1.0 - smoothstep(thin, thin + .02 + px * .8, line)) * step(.002, thin);
}

void fragment() {
	float now = film_seconds();
	vec3 up = normalize(facing);
	vec3 paint = COLOR.rgb;
	vec3 light = vec3(0.0);
	if (part <= HOLLOW) {
		vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world);
		float dist = distance(CAMERA_POSITION_WORLD, world);
		float px = max(length(fwidth(world.xz)) * .7, .0005);
		float wave = texture(blobs, world.xz * .31 + now * .013).r - .5;
		float shore = UV.x;
		if (part == HOLLOW) {
			shore = (world.y + .34 - ground_under(world.xz)) * 5.0;
		}
		if (snow > .25) {
			// Ice with a few pale scratches. Snow drifts over it from the banks.
			float a = texture(blobs, world.xz * .17).r;
			float scratch = 1.0 - smoothstep(.008, .014 + px, abs(fract(a * 5.0 + world.x * .13) - .5));
			paint = mix(vec3(.38, .60, .74), vec3(.52, .72, .82), smoothstep(.49, .49 + px + .02, a));
			paint = mix(paint, vec3(.86, .93, .98), scratch * .7);
			float drift = smoothstep(0.0, .03 + px, snow * 1.15 - .35 - texture(blobs, world.zx * .11).r * .8 + .35 * (1.0 - smoothstep(0.0, .9, shore)));
			paint = mix(paint, vec3(.93, .96, 1.0), drift);
		} else {
			float r = length(world.xz - middle);
			paint = mix(SHALLOW, DEEP, smoothstep(0.0, .05 + px, shore - .42 - .5 * wave));
			float lines = ripples(world.xz, now, px * 2.0) * (1.0 - smoothstep(14.0, 40.0, dist));
			paint = mix(paint, GLINT, lines * .75);
			if (UV2.x > 0.0) {
				// Round rings run out from where the jets come down, and the spot itself is white.
				float run = r - UV2.x;
				float beat = fract(abs(run) * 2.6 - now * .9 + .25 * wave);
				float ring = 1.0 - smoothstep(.16, .20 + px * 2.0, beat);
				paint = mix(paint, GLINT, ring * (1.0 - smoothstep(.15, .95, abs(run))) * .85);
				float boil = .10 + .09 * texture(blobs, world.xz * 1.7 + vec2(now * .21, -now * .17)).r;
				paint = mix(paint, FOAM, 1.0 - smoothstep(boil, boil + .02 + px, abs(run)));
			}
			// One light lip along the shore, as an ink line would run in a cel.
			float lip = shore - .035 - .05 * (wave + .5);
			paint = mix(paint, FOAM, (1.0 - smoothstep(.02, .035 + px * 1.5, abs(lip))) * .85);
			if (rain > 0.0 && dist < 26.0) {
				float ring = max(water_ring(world.xz * 1.9, px * 1.9, now), .8 * water_ring(world.xz * 2.7 + 9.1, px * 2.7, now + 1.7));
				paint = mix(paint, GLINT, ring * (1.0 - smoothstep(10.0, 26.0, dist)));
			}
			float graze = pow(1.0 - clamp(to_eye.y, 0.0, 1.0), 3.0);
			light = mirror_at(world, to_eye) * (.10 + .45 * graze) + lamps_in(world, to_eye, .7, 1.0);
			paint *= 1.0 - .45 * graze;
		}
	} else if (part == JET) {
		// A whole stream at the nozzle that breaks into drops on its way down. Each drop has its own length and
		// its own place in the row.
		float t = UV.y - now + stream.y;
		vec3 own = dice(vec2(floor(t * 8.0), stream.x));
		float loose = max(UV.x - .45, 0.0) / .55;
		float drop = mix(.5, .12 + .16 * own.x, loose);
		if (abs(fract(t * 8.0) - .5 - (.5 - drop) * (2.0 * own.y - 1.0)) > drop) { discard; }
		paint = mix(GLINT, FOAM, step(.30 + .30 * dice(vec2(floor(t * 5.0), stream.x + 2000.0)).z, fract(t * 5.0)));
		up = vec3(0.0, 1.0, 0.0);
	} else if (part == VEIL) {
		float lane = UV.x * 9.0;
		float h = hash(floor(lane) + 3.0);
		float t = UV.y * .45 - now * (1.0 + .3 * h);
		float edge = abs(fract(lane) - .5);
		if (edge > .56 - .16 * UV.y - .09 * sin(t * 13.0 + h * 9.0) * UV.y) { discard; }
		paint = mix(GLINT, FOAM, max(step(.66, fract(t * 2.7 + h)), step(.40, edge)));
	} else if (part == KOI) {
		// Seen through the water.
		paint = mix(paint, SHALLOW, .30);
	} else if (part == LAMP) {
		int k = int(UV2.x);
		light = paint * mix(vec3(1.0, .62, .26), vec3(1.0, .80, .48), smoothstep(-.2, .8, up.y)) * lit[k] * 1.9;
		paint *= 1.0 - .6 * lit[k];
	} else {
		if (snow > 0.0 && part != WINGS) {
			paint = mix(paint, vec3(.90, .95, 1.0), smoothstep(1.02 - .62 * snow, 1.06 - .62 * snow, up.y));
		}
		paint *= 1.0 - .22 * wet;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);     // both sides of a fin or a wing are lit from above
	ALBEDO = paint;
	EMISSION = light;
	ROUGHNESS = 1.0;
}
