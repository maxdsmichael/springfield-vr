// One set of weather uniforms and one puddle pattern for every outdoor paint in the town.
// The street, the walks, the walls and the short piece of road that belongs to number 742 all read
// this, so a puddle can lie across the join between two of them. All positions are world metres:
// both eyes and every mesh see the same shore line.
// Needs film_clock.gdshaderinc and ground.gdshaderinc first.
#include "res://shaders/weather_marks.gdshaderinc"

uniform float rain = 0.0;     // falling now
uniform float wet = 0.0;      // the film of water left behind
uniform float pool = 0.0;     // standing water
uniform float snow = 0.0;
uniform float slush = 0.0;
uniform sampler2D drifts : filter_linear_mipmap, repeat_enable;
uniform sampler2D blobs : filter_linear_mipmap, repeat_enable;       // one smooth octave: round shapes
uniform sampler2D basins : filter_linear, repeat_disable;            // how far a spot lies below the land around it
uniform vec3 sky_low = vec3(0.4, 0.5, 0.6);     // what still water mirrors, near the horizon and overhead
uniform vec3 sky_high = vec3(0.1, 0.15, 0.25);
uniform vec4 wet_lamps[8];        // the nearest lit street lamps: position and strength
uniform vec3 shade = vec3(0.0);      // cloud shadows, wind crests on the lawns, unused
uniform vec2 blown = vec2(0.0);      // how far the wind has blown, in metres

// The weather comes from the west, and a little from the north. Real gusts veer all the time.
// A stain on a wall must not follow them round the building.
const vec2 WEATHER_SIDE = vec2(-0.87, -0.49);

float hash_cell(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 31.32);
	return fract((v.x + v.y) * v.z);
}

// Wet patches join up as rain starts and break up as it dries. High and sloping ground dries first.
float damp_at(vec2 xz, float slope) {
	if (wet <= 0.0) { return 0.0; }
	float order = two_ways(blobs, xz * 0.071) * 0.62 + texture(drifts, xz * 0.043).r * 0.28 + min(slope * 3.0, 0.10);
	return smoothstep(0.0, 0.05, wet * 1.05 - order);
}

float hollow_at(vec2 xz) {
	return town_ground_rect.z == 0.0 ? 0.0 : textureLod(basins, (xz - town_ground_rect.xy) * town_ground_rect.zw, 0.0).r;
}

// Above zero there is water. The value rises from the shore to the middle of the puddle.
float puddle_at(vec2 xz, float slope, float thirst) {
	if (pool <= 0.0) { return -1.0; }
	float flatness = 1.0 - smoothstep(0.010, 0.034, slope);
	float low = smoothstep(0.012, 0.10, hollow_at(xz));
	float bed = two_ways(blobs, xz * 0.047) * 0.86 + texture(blobs, xz.yx * 0.139 + 0.37).r * 0.14;
	float shore = mix(1.04, mix(0.70 + thirst, 0.50 + 0.5 * thirst, low), sqrt(pool) * flatness);
	return bed - shore;
}

float water_ring(vec2 p, float px, float seconds) {
	float line = max(0.014, px * 1.4);
	float beat = floor(seconds * 1.45);
	float ring = 0.0;
	for (int i = 0; i < 2; i++) {
		float ago = float(i);      // this beat's drops, then the last one's
		ring = max(ring, rain_rings(on_net(rain_net(beat - ago), p), seconds * 1.45 - beat + ago,
				vec2(0.03, 0.24), vec2(line * 0.5, line), 0.25 + 0.65 * rain, vec2(0.0)));
	}
	return ring;
}

// A lamp in the water: a round glint in a puddle, a long streak on wet asphalt.
vec3 lamps_in(vec3 p, vec3 to_eye, float still, float rough) {
	vec3 glow = vec3(0.0);
	if (wet_lamps[0].w <= 0.0) { return glow; }
	vec2 away = -normalize(to_eye.xz + vec2(0.00001));
	// Drops break the streak into short bars, wider towards the middle.
	float bars = two_ways(blobs, p.xz * vec2(1.9, 1.7));
	for (int i = 0; i < 8; i++) {
		if (wet_lamps[i].w <= 0.0) { break; }
		vec3 to = wet_lamps[i].xyz - p;
		float dist = length(to);
		to /= dist;
		float ahead = dot(to.xz, away);
		if (ahead <= 0.0) { continue; }
		float side = abs(to.x * away.y - to.z * away.x) * (1.0 + 0.7 * rough);
		float lift = abs(to.y - to_eye.y);
		float disc = 1.0 - smoothstep(0.035, 0.05, length(vec2(side, lift * 0.55)));
		float reach = 1.0 - smoothstep(0.02, 0.24, lift);
		float streak = smoothstep(0.0, 0.012, 0.052 * reach * bars - side + 0.012 * step(0.5, bars)) * reach * smoothstep(0.40, 0.46, bars) * 0.5;
		glow += vec3(1.0, 0.72, 0.33) * wet_lamps[i].w * mix(streak, disc, still) / (1.0 + 0.004 * dist * dist);
	}
	return glow;
}

// Flat mirror: the pale band of sky low down, the darker one overhead, and a soft cloud shape.
vec3 mirror_at(vec3 p, vec3 to_eye) {
	float up = clamp(to_eye.y, 0.0, 1.0);
	vec3 tone = mix(sky_low, sky_high, smoothstep(0.06, 0.62, up));
	vec2 sky = p.xz - to_eye.xz / max(up, 0.16) * 24.0;
	float cloud = smoothstep(0.54, 0.58, two_ways(blobs, sky * 0.0093));
	return mix(tone, sky_low * 1.12, cloud * 0.30);
}

// The finished water surface: colour in rgb, how much of it covers the ground in a.
// The colour is light the water sends to the eye, so it goes to EMISSION on a lit surface.
vec4 water_on(vec3 p, vec3 to_eye, float depth, float px, float dist) {
	// Measure from the shore in metres, so a shallow puddle has as crisp an edge as a steep one.
	float shore = depth * px / max(length(vec2(dFdx(depth), dFdy(depth))), 0.00001);
	float body = smoothstep(-0.6 * px, 0.6 * px, shore);
	if (body <= 0.0) { return vec4(0.0); }
	vec3 tone = mirror_at(p, to_eye);
	float fade = 1.0 - smoothstep(9.0, 24.0, dist);
	if (rain > 0.0 && fade > 0.0) {
		float ring = water_ring(p.xz * 1.9, px * 1.9, film_seconds());
		ring = max(ring, 0.8 * water_ring(p.xz * 2.7 + vec2(17.3, 8.9), px * 2.7, film_seconds() + 1.7));
		tone = mix(tone, sky_low * 1.35 + 0.04, ring * fade * 0.8);
	}
	// A thin pale lip just inside the shore, as an ink line would run in a cel.
	float lip = smoothstep(0.02, 0.02 + px, shore) * (1.0 - smoothstep(0.055, 0.055 + px, shore));
	tone = mix(tone, sky_low * 1.25, lip * 0.75 * (1.0 - smoothstep(18.0, 40.0, dist)));
	return vec4(tone, body);
}

// Fair-weather clouds pass over. One soft patch pattern crosses streets, lawns and roofs alike.
// Whole tiles an hour, because the engine's clock starts again each hour.
float cloud_light(vec2 xz) {
	if (shade.x <= 0.0) { return 1.0; }
	float cloud = smoothstep(0.56, 0.63, two_ways(blobs, xz * 0.0041, vec2(12.0, 5.0), film_seconds() / 3600.0));
	return 1.0 - shade.x * cloud;
}

// Pale crests that run over long grass as a gust passes.
float gust_crest(vec2 xz) {
	if (shade.y <= 0.0) { return 0.0; }
	float crest = two_ways(blobs, xz * vec2(0.021, 0.034) - blown * 0.024, vec2(66.0, 28.0), film_seconds() / 3600.0);
	// Short crescents with a sharp front. Unbroken they would look like the contour lines of a map.
	float broken = smoothstep(0.50, 0.60, texture(blobs, xz.yx * 0.019 + 0.6).r);
	return shade.y * broken * smoothstep(0.57, 0.59, crest) * (1.0 - smoothstep(0.60, 0.74, crest));
}
