// One set of weather uniforms and one puddle pattern for every outdoor paint in the town.
// The street, the walks, the walls and the river all read this, so a puddle can lie across the join
// between two of them. All positions are world metres: both eyes and every mesh see the same shore line.
// Needs film_clock.gdshaderinc and ground.gdshaderinc first.
#include "res://shaders/weather_marks.gdshaderinc"

uniform float rain = 0.0;     // falling now
uniform float wet = 0.0;      // the film of water left behind
uniform float pool = 0.0;     // standing water
uniform float snow = 0.0;
uniform float slush = 0.0;
uniform vec4 soak = vec4(0.0);    // how much rain the wind has driven into walls that face east, west, south, north
uniform vec2 spell = vec2(0.0);   // another place in the patterns for every shower
uniform sampler2D drifts : filter_linear_mipmap, repeat_enable;
uniform sampler2D blobs : filter_linear_mipmap, repeat_enable;       // one smooth octave: round shapes
uniform sampler2D basins : filter_linear, repeat_disable;            // how far a spot lies below the land around it, and the slope
uniform vec3 sky_low = vec3(0.4, 0.5, 0.6);     // what still water mirrors, near the horizon and overhead
uniform vec3 sky_high = vec3(0.1, 0.15, 0.25);
uniform vec4 wet_lamps[8];        // the nearest lit street lamps: position and strength
uniform vec3 shade = vec3(0.0);      // cloud shadows, wind crests on the lawns, night
uniform vec2 blown = vec2(0.0);      // how far the wind has blown, in metres

// Snow drifts lie on this side of a house: west, and a little north. Gusts veer all the time, and a drift
// must not follow them round the building. The wet on a wall does, because the rain that made it did.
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

// How wet a wall is, for a spot `below` metres under its top. The rain that has hit this side runs down
// from there in tongues. As more comes there are more of them, and each gets longer. The thin places dry first.
float runs_down(vec3 up, float along, float height, float below, float px) {
	vec2 side = up.xz * up.xz;
	float load = (side.x * (up.x > 0.0 ? soak.x : soak.y) + side.y * (up.z > 0.0 ? soak.z : soak.w)) / max(side.x + side.y, 0.001);
	if (load <= 0.0 || below < -0.15) { return 0.0; }
	float at = along + spell.x * 400.0;
	float run = texture(blobs, at * vec2(0.17, 0.065) + vec2(0.0, spell.y)).r * 0.65
			+ texture(blobs, at * vec2(0.71, 0.271) + vec2(0.0, spell.y + 0.32)).r * 0.35;   // askew, or the same tongue hangs there every few steps
	float reach = (run - mix(0.58, 0.36, load)) * mix(5.0, 14.0, load) * smoothstep(0.0, 0.15, load);
	float order = texture(blobs, vec2(at, height) * 0.19).r;
	return smoothstep(0.0, 0.03 + px * 2.0, reach - below) * smoothstep(0.0, 0.04 + px, wet * 1.05 - order);
}

float hollow_at(vec2 xz) {
	return town_ground_rect.z == 0.0 ? 0.0 : textureLod(basins, (xz - town_ground_rect.xy) * town_ground_rect.zw, 0.0).r;
}

// A picture of the whole town, mixed by hand. The sampler mixes in 256 steps, and at the size of these
// pixels that would fray a shore.
vec4 finely(sampler2D picture, vec2 xz) {
	ivec2 size = textureSize(picture, 0);
	vec2 at = (xz - town_ground_rect.xy) * town_ground_rect.zw * vec2(size) - 0.5;
	ivec2 low = clamp(ivec2(floor(at)), ivec2(0), size - 2);
	vec2 part = clamp(at - vec2(low), 0.0, 1.0);
	return mix(mix(texelFetch(picture, low, 0), texelFetch(picture, low + ivec2(1, 0), 0), part.x),
			mix(texelFetch(picture, low + ivec2(0, 1), 0), texelFetch(picture, low + ivec2(1, 1), 0), part.x), part.y);
}

float slope_at(vec2 xz) {
	return pool <= 0.0 || town_ground_rect.z == 0.0 ? 0.0 : finely(basins, xz).g;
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

// How hard a spot of a street is for a puddle to reach, by its distance from the middle. The road is highest
// along its middle and dishes towards the kerb, so the water keeps to the sides. Beside the kerb the gutter
// carries it off (runoff/), so a puddle stops short of the pan. Below zero two crowns meet in the middle of a
// crossing. That stays clear even where the land around it is higher.
float street_thirst(float side) {
	return 0.07 + 0.34 * (1.0 - smoothstep(0.2, 1.9, side)) + 0.4 * smoothstep(2.45, 3.0, side)
			+ 0.65 * (1.0 - smoothstep(-0.45, 0.0, side));
}

// How much of the ground a puddle hides. After dark the sky in it is nearly black, and by a lamp you
// look through to the lit road.
float murk() {
	return 1.0 - 0.5 * shade.z;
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
	// The bounds even out the small steps in the picture of the bed, which show in the rim close up.
	float shore = depth / clamp(length(vec2(dFdx(depth), dFdy(depth))) / px, 0.2, 0.6);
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
