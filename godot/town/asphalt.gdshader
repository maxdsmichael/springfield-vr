shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/film_clock.gdshaderinc"
#include "res://town/seasons/landscape/lamps.gdshaderinc"
#include "res://town/terrain/ground.gdshaderinc"
#include "res://town/weather/weathering.gdshaderinc"

uniform vec2 streets[16];
uniform int street_count = 0;

const mat2 TURN_A = mat2(vec2(0.814, -0.581), vec2(0.581, 0.814));
const mat2 TURN_B = mat2(vec2(0.675, 0.738), vec2(-0.738, 0.675));

varying vec3 world_pos;
varying vec2 meters;
varying vec3 base_tint;
varying float paint_mask;
varying float stain;      // oil, from the vertex colour's alpha: 1 is none, 0.76 is a black spot
varying flat vec2 crossing;
varying vec3 up_ws;

vec3 srgb_to_linear(vec3 c) {
	vec3 s = clamp(c, vec3(0.0), vec3(1.0));
	return s * (s * (s * 0.305306 + 0.682171) + 0.012523);
}

float hash21(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 31.32);
	return fract((v.x + v.y) * v.z);
}

// Continuous C1 value noise in world metres so stereo eyes sample identical smooth fields.
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	world_pos = wp.xyz;
	meters = wp.xz;
	up_ws = MODEL_NORMAL_MATRIX * NORMAL;
	crossing = vec2(10000.);
	for (int i = 0; i < street_count; i++) {
		vec2 street = streets[i];
		vec2 nearer = step(abs(meters - street), abs(meters - crossing));
		crossing = mix(crossing, street, nearer);
	}
	paint_mask = COLOR.a < 0.75 ? 1.0 : 0.0;
	stain = (1.0 - paint_mask) * (1.0 - COLOR.a) * 4.0;
	vec3 lin = srgb_to_linear(COLOR.rgb);
	// Calibrate default #696b82 vertex colour to match the town's linear lavender-slate asphalt.
	base_tint = mix(lin * vec3(1.091, 1.069, 1.012), lin, paint_mask);
}

void fragment() {
	float dist = length(CAMERA_POSITION_WORLD - world_pos);
	vec2 fw = fwidth(meters);
	float px = max(max(fw.x, fw.y), 0.0005);

	// Band-limit every octave by its screen-space footprint before Nyquist so grazing views never shimmer.
	float w_broad = 1.0 / (1.0 + px * px * 0.12);
	float w_med = (1.0 / (1.0 + px * px * 9.0)) * (1.0 - smoothstep(24.0, 58.0, dist));
	float w_grain = (1.0 / (1.0 + px * px * 110.0)) * (1.0 - smoothstep(9.0, 22.0, dist));

	// Restrained regional wear: broad sun-bleach drift + subtle close-range binder grain (no noise wash).
	// Each size lies turned its own way. This noise is made of squares, and all in line with the street they show.
	float regional = (vnoise(TURN_A * meters * 0.055) - 0.5) * 0.65 + (vnoise(TURN_B * meters * 0.17 + vec2(11.3, 4.7)) - 0.5) * 0.35;
	float binder = w_med > 0.0 ? vnoise(TURN_A * meters * 1.25 + vec2(5.1, 8.4)) - 0.5 : 0.0;
	float grain = w_grain > 0.0 ? vnoise(TURN_B * meters * 3.80 - vec2(2.9, 6.3)) - 0.5 : 0.0;

	// How far this spot is from the middle of its street. At a crossing it counts back from the round kerb,
	// so it bends with it and is below zero out in the middle.
	vec2 offset = abs(meters - crossing);
	float side = 6.2 - length(max(6.2 - offset, vec2(0.0)));
	// Wheels polish two bands in each lane and wear the paint there. They run straight on over a crossing.
	vec2 bands = abs(abs(offset - 1.75) - 0.78);
	float wheels = 1.0 - smoothstep(0.24, 0.30 + px, min(bands.x, bands.y) + 0.10 * regional);

	float asphalt_wear = regional * 0.10 * w_broad + binder * 0.045 * w_med + grain * 0.036 * w_grain;
	float paint_wear = regional * 0.05 * w_broad + binder * 0.055 * w_med;
	asphalt_wear += 0.022 * wheels * w_broad;
	vec3 dry_col = base_tint * (1.0 + mix(asphalt_wear, paint_wear, paint_mask));
	dry_col += vec3(-0.004, -0.002, 0.006) * (regional * w_broad * (1.0 - paint_mask));
	// Askew to the lines, which would else be worn at the same spots over and over.
	float chips = texture(blobs, TURN_A * meters * 0.61).r * 0.6 + texture(blobs, TURN_B * meters * 1.47).r * 0.4;
	float bare = smoothstep(0.0, 0.02 + px, chips - 0.70 + 0.05 * wheels) * paint_mask * (1.0 - smoothstep(0.02, 0.07, px));
	dry_col = mix(dry_col, mix(dry_col, vec3(0.125, 0.133, 0.258), 0.5), bare);
	dry_col = mix(dry_col, vec3(0.128, 0.133, 0.235), 0.06 * wheels * paint_mask);
	// Oil where cars wait: a few flat spots that run together in the middle of the lane.
	float drops = texture(blobs, meters * 0.33 + 0.21).r * 0.55 + texture(blobs, meters * 0.97).r * 0.45;
	dry_col *= 1.0 - 0.10 * smoothstep(0.0, 0.015 + px, stain + drops - 1.16) - 0.10 * smoothstep(0.0, 0.015 + px, stain + drops - 1.36);

	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world_pos);
	vec3 up = normalize(up_ws);
	float slope = length(up.xz) / max(up.y, 0.1);
	vec3 road = dry_col;
	vec3 shine = vec3(0.0);
	float damp = 0.0;
	float water = 0.0;
	if (wet > 0.0) {
		damp = damp_at(meters, slope);
		road *= 1.0 - damp * mix(0.40, 0.17, paint_mask);
		// The road is highest along its middle and dishes towards the kerb, so the water keeps to the sides.
		float middle = 1.0 - smoothstep(0.2, 1.5, side);
		// Beside the kerb the gutter carries it off (runoff/), so a puddle stops short of the pan.
		float gutter = smoothstep(2.45, 3.0, side);
		float depth = puddle_at(meters, slope, 0.07 + 0.08 * middle + 0.4 * gutter);
		vec4 pond = water_on(world_pos, to_eye, depth, px, dist);
		water = pond.a * step(0.02, damp);
		// The ground stays darkest around the shore, where it was last under water.
		road *= 1.0 - 0.22 * damp * smoothstep(-0.034, -0.028, depth) * (1.0 - water);
		// On a grade the film gathers into broad sheets that slide down the hill and lean to the kerbs,
		// each with one clean edge. The crown of the road sheds its own. They end at the gutter, which takes them.
		if (slope > 0.012 && water < 1.0 && side < 3.05) {
			bool east = abs(up.x) > abs(up.z);
			float across = east ? offset.y : offset.x;
			float down = east ? meters.x * sign(up.x) : meters.y * sign(up.z);
			// The two sides of a street are not each other's mirror image.
			float turn = 11.0 * step(0.0, east ? meters.y - crossing.y : meters.x - crossing.x);
			float lean = across - 0.10 * down + turn;
			down += turn;
			// Whole tiles an hour, because the engine's clock starts again each hour. About a metre a second.
			float hour = film_seconds() / 3600.0;
			float sway = texture(blobs, vec2(lean * 0.09, down * 0.031 - 90.0 * hour)).r - 0.5;
			float sheet = texture(blobs, vec2(lean * 0.21 + sway * 0.25, (down + sway * 3.0) * 0.040 - 162.0 * hour)).r;
			sheet -= 0.58 + 0.60 * (1.0 - smoothstep(0.1, 1.1, side)) - 0.05 * smoothstep(1.4, 3.0, across);
			float steep = max(length(vec2(dFdx(sheet), dFdy(sheet))), 0.00001);
			float inside = sheet * px / steep;      // metres in from its edge
			float body = smoothstep(-0.5 * px, 0.5 * px, inside);
			float lip = body * (1.0 - smoothstep(0.035, 0.035 + px, inside)) * (1.0 - smoothstep(14.0, 32.0, dist));
			float flowing = damp * smoothstep(0.012, 0.030, slope) * max(rain, smoothstep(0.0, 0.5, pool) * 0.8);
			shine += sky_low * (0.10 * body + 0.12 * lip) * flowing * (1.0 - smoothstep(30.0, 70.0, dist));
		}
		// Low light skates off a wet road. It is one flat step of sky, strongest far down the street.
		float graze = pow(1.0 - clamp(to_eye.y, 0.0, 1.0), 6.0);
		shine += sky_low * graze * damp * 0.34 * (1.0 - water);
		if (rain > 0.0 && dist < 13.0) {
			shine += sky_low * water_ring(meters * 2.3 + 5.0, px * 2.3, film_seconds()) * rain * damp
					* (1.0 - water) * 0.16 * (1.0 - smoothstep(6.0, 13.0, dist));
		}
		shine = mix(shine, pond.rgb, water);
		shine += lamps_in(world_pos, to_eye, water, 1.0) * damp;
		road *= 1.0 - water;
	}
	float snow_cover = 0.;
	vec3 powder = vec3(0.79, 0.83, 0.97);
	if (snow > 0.) {
		// Two tyre tracks in either lane. Both pairs continue across
		// junctions and over the painted stripes, even on long streets.
		vec2 lanes = abs(offset - 1.75);
		vec2 tyres = abs(lanes - .78 + .075 * regional);
		// One street has the right of way at a junction. The other's tracks stop at the line, and
		// a few cars turned at two of the corners.
		if (max(offset.x, offset.y) < 6.2) {
			tyres.x = max(tyres.x, .4 * smoothstep(4.9, 3.6, offset.y));
			vec2 rel = meters - crossing;
			if (rel.x * rel.y > 0.) {
				tyres.x = min(tyres.x, abs(abs(length(offset - 6.2) - 4.45) - .78 + .075 * regional) + .03);
			}
		}
		float track = min(tyres.x, tyres.y);
		float rut = 1. - smoothstep(.13, .15 + px, track + .07 * binder * w_med);
		float verge = smoothstep(2.3, 3.2, side);
		// The plough leaves a thin packed layer. It fills in from the kerbs as the snow falls.
		float field = two_ways(blobs, meters * .113) * .9 + texture(drifts, meters * .19).r * .1;
		float settled = smoothstep(0., .014 + px * .05, snow * 1.12 + .30 * verge - .10 - field * .74);
		float thin = 1. - rut * (1. - smoothstep(.13, .58, px)) * (.80 - .22 * smoothstep(.8, 1., snow));
		snow_cover = settled * thin;
		// Beside each rut the tyres throw up a lighter ridge.
		float ridge = (1. - smoothstep(.0, .05 + px, abs(track - .21))) * w_med;
		powder = mix(powder, vec3(.62, .70, .87), .5 * (1. - field) * (1. - ridge));
		powder = mix(powder, vec3(.36, .37, .46), slush * (.45 + .4 * rut));
		road *= 1. - .26 * snow;
	}
	// Water stands on top of melting snow, so the puddles show through first.
	snow_cover *= 1. - water * .9;
	float light = cloud_light(meters);
	ALBEDO = mix(road, powder, snow_cover) * light;
	EMISSION = shine * (1. - snow_cover);
	if (lamps_on) {
		EMISSION += street_light(world_pos, CAMERA_POSITION_WORLD, ALBEDO);
	}
	// Dry, it is as rough as the street at 742, so the join hardly shows.
	float dry_rough = mix(1.0, 0.74, paint_mask);
	ROUGHNESS = mix(mix(dry_rough, 0.42, damp), 0.9, snow_cover);
	SPECULAR = mix(0.50, 0.24, snow_cover) * (1.0 - water);
}
