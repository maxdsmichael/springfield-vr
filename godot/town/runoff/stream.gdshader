// Everything that runs in a street: the stream along each kerb, the roof water that spills into it, the
// fall through a grate and the swirl over it. One material, so a street is one draw.
//
// UV.y is travel time in seconds, not metres. The water is a pattern in (time from the top - now), so it
// runs faster and draws longer streaks where the hill is steeper, and never slides apart.
// UV2 is the place in `rates` and the part. See runoff.gd for COLOR.
shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never, specular_disabled;
#include "res://shaders/film_clock.gdshaderinc"
#include "res://shaders/dice.gdshaderinc"

uniform sampler2D rates : filter_nearest, repeat_disable;
uniform float leaves = 0.0;    // how many leaves ride the water
uniform float ice = 0.0;       // up to a half the water sinks away, from there panes of ice grow and nothing moves
uniform vec3 deep : source_color = vec3(0.40, 0.56, 0.68);
uniform vec3 shallow : source_color = vec3(0.53, 0.71, 0.80);
uniform vec3 light : source_color = vec3(0.80, 0.93, 0.97);
uniform vec3 foam : source_color = vec3(0.93, 0.98, 1.0);

const float STREAM = 0.0;
const float FALL = 1.0;
const float PAST = 2.0;        // over the top of a grate
const float SPOUT = 3.0;
const float FAN = 4.0;
const float SWIRL = 5.0;
const float DROP = 6.0;        // and up: each drop has a number of its own

varying flat float part;
varying float wide;            // metres of water from the kerb
varying float rush;            // foam towards the grate
varying float pace;            // metres a second
varying float seen;
varying float phase;           // of a drop: how far on its hop it is. Of a spout: seconds it runs ahead of the others
varying float whole;           // 0 at an inlet, 1 along the open gutter
varying float place;           // metres along the kerb, near enough, whichever way that runs

// Whole numbers and tenths only. Mixing bits gives the same answer for a cell seen from either side of its
// edge. The usual sine does not, once a compiler folds i + 1 into it, and then the water has steps in it.
float hash(float n) {
	uint x = uint(int(round(n * 10.0))) * 747796405u + 2891336453u;
	x = ((x >> ((x >> 28u) + 4u)) ^ x) * 277803737u;
	return float((x >> 22u) ^ x) / 4294967295.0;
}

float wobble(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

vec2 rate(float at) {
	int n = int(at);
	int w = textureSize(rates, 0).x;
	return texelFetch(rates, ivec2(n % w, n / w), 0).rg;
}

void vertex() {
	part = UV2.y;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float away = length(CAMERA_POSITION_WORLD - world);
	seen = 1.0 - smoothstep(120.0, 150.0, away);
	place = world.x + 0.6 * world.z;
	pace = COLOR.g * 4.0;
	rush = 0.0;
	phase = 0.0;
	whole = 1.0;
	if (part == STREAM || part == PAST || part == FALL) {
		// A stream that starts below an inlet starts as wide as what got past it.
		vec2 flow = UV2.x < 0.0 ? rate(-UV2.x).gg : mix(rate(floor(UV2.x)), rate(floor(UV2.x) + 1.0), fract(UV2.x));
		float slant = max(COLOR.a * 0.5, 0.1);
		wide = (part == PAST ? flow.g : flow.r) * min(COLOR.r * 2.0, 1.0) * sqrt(0.1 / slant) * 1.5;     // a little fuller than life
		wide *= max(0.0, 1.0 - 2.0 * ice);
		rush = max(COLOR.r * 2.0 - 1.0, 0.0);
		whole = UV2.x < 0.0 ? 0.0 : min(COLOR.r * 2.0, 1.0) * (1.0 - rush);
		// The surface is level across. Past its edge the ribbon lies on the concrete, unseen. Over the bars
		// it starts just as high and sinks between them.
		float bed = part == FALL ? UV.x * COLOR.a * 0.5 : COLOR.b * 0.25;
		float sink = part == FALL ? (1.0 - COLOR.b) * (1.0 - COLOR.b) : 1.0;
		VERTEX.y += max(0.0, min(wide, 0.48) * COLOR.a * 0.5 - bed) * sink;
	} else {
		vec2 two = rate(UV2.x);
		float litres = COLOR.r > 0.5 ? two.g : two.r;
		wide = sqrt(litres / (litres + 1.6)) * max(0.0, 1.0 - 2.0 * ice);
		seen *= 1.0 - smoothstep(34.0, 46.0, away);
		phase = 40.0 * hash(UV2.x);
		if (part >= DROP) {
			vec3 own = dice(vec2(part, UV2.x));
			float t = film_seconds() * (1.9 + own.x) + own.y * 9.0;
			vec3 hop = dice(vec2(part + 20.0 * mod(floor(t), 1009.0), UV2.x));      // every hop has a way of its own
			float turn = hop.x * 6.283;
			float most = wide * min(1.0, wide * 1.25);
			phase = fract(t);
			vec3 up = vec3(0.0, 1.0, 0.0);
			vec3 side = normalize(cross(up, CAMERA_POSITION_WORLD - world));
			VERTEX += (side * (UV.x - 0.5) + up * (UV.y - 0.5)) * 0.017 * (0.6 + wide * 0.7);
			VERTEX.xz += vec2(cos(turn), sin(turn)) * phase * (0.05 + 0.16 * most * hop.y);
			VERTEX.y += 4.0 * phase * (1.0 - phase) * (0.03 + 0.12 * most * hop.z);
			seen *= 1.0 - smoothstep(9.0, 16.0, away);
			if (own.z > wide * 1.25) {
				VERTEX *= 0.0;
			}
		}
		if (wide < 0.03) {      // the same at every corner of the part, so it folds away whole
			VERTEX *= 0.0;
		}
	}
	if (ice > 0.5 && part != STREAM) {
		VERTEX *= 0.0;
	}
}

// Light dashes with round ends, about in three lanes. Each lies anywhere in its beat, or they would come down
// the street at even steps.
float dashes(float t, float across, float px, float slim) {
	float sum = 0.0;
	for (int i = 0; i < 3; i++) {
		float n = float(i);
		float beat = t * (0.55 + 0.13 * n) + 3.7 * n;
		float cell = floor(beat);
		float h = hash(cell + 17.0 * n);
		float lane = 0.18 + 0.27 * n + 0.22 * (hash(cell + 17.0 * n + 0.3) - 0.5) + 0.03 * sin(t * 2.1 + n);
		float half_long = 0.12 + 0.25 * h;
		float u = (fract(beat) - mix(half_long, 1.0 - half_long, hash(cell + 17.0 * n + 0.6))) / half_long;
		float body = 0.055 * slim * sqrt(max(0.0, 1.0 - u * u));
		sum = max(sum, step(0.25, h) * (1.0 - smoothstep(body - px, body + px, abs(across - lane))) * step(abs(u), 1.0));
	}
	return sum;
}

void fragment() {
	float now = film_seconds() + phase;
	float o = UV.x;
	float t = UV.y - now;
	if (part == SWIRL) {
		// Two curls of foam that wind into the middle and turn, pressed flat by the shape of the grate.
		float r = length(UV);
		float a = atan(UV.y, UV.x);
		float size = 0.45 + 0.55 * wide;
		float wind = a * 2.0 + 7.0 * sqrt(r / size) + now * 7.0;
		float px = max(fwidth(r), 0.004);
		float thick = 0.62 - 0.9 * smoothstep(0.25, 1.0, r / size) - 0.5 * smoothstep(0.16, 0.0, r);
		float arm = smoothstep(-px * 6.0, px * 6.0, sin(wind) - 1.0 + thick);
		ALBEDO = mix(light, foam, step(0.5, fract(wind / 12.566)));
		ALPHA = seen * 0.9 * arm * smoothstep(0.25, 0.5, wide) * (1.0 - smoothstep(size - px, size, r));
	} else if (part >= DROP) {
		float r = length(UV - 0.5) * 2.0;
		ALBEDO = foam;
		ALPHA = seen * (1.0 - smoothstep(0.75, 1.0, r)) * (1.0 - smoothstep(0.8, 1.0, phase));
	} else if (part == SPOUT) {
		// Across the jet in x, down it in y.
		float half_wide = 0.35 + 0.6 * wide;
		float s = abs(o);
		float gush = t * 2.3 + o;
		float streak = smoothstep(0.15, 0.3, sin((o * 9.0) + sin(t * 9.0) * 0.6)) * step(0.6 * hash(floor(gush)), fract(gush));
		ALBEDO = mix(mix(shallow, light, 0.45), foam, max(streak * 0.8, smoothstep(0.75, 1.0, UV.y)));
		ALPHA = seen * (1.0 - smoothstep(half_wide - 0.08, half_wide, s));
	} else if (part == FAN) {
		// Where a spout lands: a ruffled patch of foam and two arms drawn out downstream, thinner and thinner.
		// x is metres from the kerb.
		vec2 at = vec2(o - 0.130, UV.y);
		float px = max(fwidth(o), 0.001);
		float a = atan(at.y, at.x);
		float r = length(at);
		float ruffle = 0.045 + 0.035 * wide + 0.010 * sin(a * 5.0 + now * 5.0) + 0.006 * sin(a * 3.0 - now * 8.0);
		float hole = ruffle * (0.52 + 0.12 * sin(a * 2.0 - now * 6.0));
		float curl = (1.0 - smoothstep(ruffle - px, ruffle + px, r)) * smoothstep(hole - px, hole + px, r);
		float reach = 0.25 + 0.65 * wide;
		float s = clamp(at.y / reach, 0.0, 1.0);
		float spread = ruffle + 0.11 * s + 0.010 * sin(at.y * 26.0 - now * 10.0);
		float thick = 0.017 * (1.0 - s) * (0.7 + 0.5 * sin(at.y * 15.0 - now * 10.0));
		float arms = step(0.01, at.y) * (1.0 - smoothstep(thick - px, thick + px, abs(abs(at.x) - spread))) * step(0.003, thick);
		ALBEDO = foam;
		ALPHA = seen * 0.92 * max(curl, arms);
	} else if (ice > 0.5) {
		// Long panes of thin ice where the last of the water stood. They are measured in metres: water
		// that crawls along on the level takes many seconds to a metre, and the edge would turn to teeth.
		float n = wobble(place * 0.45) * 0.75 + wobble(place * 1.1 + 9.0) * 0.25;
		float edge = 0.40 * smoothstep(0.34, 0.80, n) * sqrt(whole) * (2.0 * ice - 1.0) - o;
		float px = fwidth(o);
		float g = place * 0.414 + o * 1.43;
		float glint = (1.0 - smoothstep(0.039, 0.060, abs(fract(g) - 0.08 - 0.84 * hash(floor(g))))) * step(0.5, hash(floor(g) + 0.5));
		float rim = 1.0 - smoothstep(0.012, 0.012 + px, edge);
		ALBEDO = mix(vec3(0.55, 0.73, 0.85), vec3(0.93, 0.97, 1.0), max(glint, rim));
		ROUGHNESS = 0.3;
		ALPHA = seen * 0.88 * smoothstep(0.0, px, edge);
	} else {
		float along = fwidth(UV.y);
		float px = max(fwidth(o), 0.002);
		float near = 1.0 - smoothstep(0.10, 0.42, along);     // too far away to draw a single ripple
		float swell = wobble(t * 1.3 + 7.0);
		float scallop = abs(sin(t * 3.4 + 1.3 * sin(t * 1.1))) * (0.35 + 0.65 * swell);
		float edge = wide * mix(0.93, 0.84 + 0.17 * scallop, near);
		float u = o / max(wide, 0.02);
		float lit = dashes(t, u, px / max(wide, 0.02), min(1.0, 0.45 / wide));
		// Far off, slower and longer lights carry the stream to the bottom of the street.
		float glint = smoothstep(0.66, 0.78, wobble(t * 1.15)) * (1.0 - smoothstep(0.55, 0.8, u));
		float shelf = 0.52 - 0.10 * sin(t * 2.6) + 0.12 * swell;
		float body = smoothstep(-1.0, 1.0, (u - shelf) * wide / px);
		vec3 water = mix(deep, shallow, body);
		water = mix(water, light, mix(glint * 0.85 + 0.18, lit, near));
		float rim_wide = 0.018 + 0.014 * scallop;
		float rim = (1.0 - smoothstep(rim_wide, rim_wide + px, edge - o)) * smoothstep(0.05, 0.12, wide);
		water = mix(water, light, rim * 0.85);
		// White tongues grow towards the grate, one for each bar. Each starts at a point of its own.
		float bar = (o - 0.057) / 0.058;
		float tongue = floor(bar + 0.5);
		float start = 0.10 + 0.45 * hash(tongue + 3.0) + 0.06 * sin(now * 5.0 + tongue * 2.4);
		float plump = 0.40 * smoothstep(start, start + 0.5, rush) + 0.05 * rush * sin(t * 11.0 + tongue * 1.7);
		float blur = px / 0.058;
		float white = smoothstep(-blur, blur, plump - abs(bar - tongue)) * step(0.01, rush);
		white = mix(rush * 0.7, white, 1.0 - smoothstep(0.25, 0.6, blur)) * (1.0 - smoothstep(0.38, 0.42, o));
		water = mix(water, foam, white);
		ALPHA = seen * step(0.012, wide) * smoothstep(-px, px, edge - o) * mix(0.90, 1.0, max(white, rim));
		if (part == FALL) {
			// Fingers of it hold on to each bar a little longer.
			float finger = 0.42 + 0.20 * cos((o - 0.057) * 108.3) + 0.12 * sin(now * 7.0 + o * 60.0) + 0.6 * wide;
			ALPHA *= 1.0 - smoothstep(finger, finger + 0.05, COLOR.b);
			water = mix(water, foam, smoothstep(finger - 0.30, finger - 0.05, COLOR.b));
		}
		if (leaves > 0.0 && part == STREAM && near > 0.0 && wide > 0.09) {
			float beat = t / 0.7;
			float cell = floor(beat);
			float sway = 6.283 * hash(cell + 3.3);
			float lane = wide * (0.25 + 0.5 * hash(cell + 2.1)) + 0.02 * sin(now * 1.3 + sway);
			// It rides anywhere in its stretch of water that has room for the whole leaf.
			float slide = max(0.0, 0.7 * pace - 0.18) * (hash(cell + 4.4) - 0.5);
			vec2 at = vec2((fract(beat) - 0.5) * 0.7 * pace - slide, o - lane);
			float turn = 6.283 * hash(cell + 6.6) + 0.6 * sin(now * 0.8 + sway);
			at = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * at;
			// Three soft lobes a side, narrower at the tip.
			float s = at.x / 0.074;
			float leaf = 0.043 * (1.0 - s * s) * (1.0 - 0.25 * s + 0.20 * cos(s * 10.5)) - abs(at.y);
			float there = step(hash(cell), leaves * 0.75) * step(abs(s), 1.0) * near;
			float k = hash(cell + 8.8);
			vec3 tint = k < 0.35 ? vec3(0.93, 0.42, 0.06) : k < 0.65 ? vec3(0.99, 0.58, 0.08) : k < 0.85 ? vec3(0.62, 0.09, 0.05) : vec3(0.30, 0.09, 0.03);
			tint = mix(tint, vec3(0.10, 0.03, 0.02), 1.0 - smoothstep(0.0045, 0.0055 + px * 0.6, min(leaf, abs(at.y) + 0.0035)));
			float ink = there * smoothstep(0.0, px, leaf);
			water = mix(water, tint, ink);
			ALPHA = max(ALPHA, ink * seen);
		}
		ALBEDO = water;
	}
	ROUGHNESS = 1.0;
	EMISSION = ALBEDO * 0.05;
}
