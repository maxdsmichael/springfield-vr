shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/film_clock.gdshaderinc"
#include "res://town/seasons/landscape/lamps.gdshaderinc"

uniform float rain = 0.0;
uniform float snow = 0.0;
uniform vec2 streets[16];
uniform int street_count = 0;

varying vec3 world_pos;
varying vec2 meters;
varying vec3 base_tint;
varying float paint_mask;
varying flat vec2 crossing;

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

// Derivative-filtered raindrop ring strictly inside its world cell, conserving energy across pixel sizes.
float rain_ring(vec2 p, float rate, float px_cell, float time_s) {
	vec2 cell = floor(p);
	float spot = hash21(cell);
	float spot2 = hash21(cell + vec2(2.2, 5.7));
	float age = fract(time_s * (1.45 + 0.85 * spot) + 7.0 * spot);
	vec2 center = vec2(spot, spot2) * 0.44 + 0.28;
	float r = length(fract(p) - center);
	float radius = 0.025 + age * 0.19;
	float base_w = 0.016;
	float aa_w = max(base_w, px_cell * 2.2);
	float energy = base_w / aa_w;
	float band = 1.0 - smoothstep(aa_w * 0.25, aa_w, abs(r - radius));
	float active = step(spot2, 0.45 + 0.50 * rate);
	return band * (1.0 - age) * (1.0 - smoothstep(0.22, 0.26, r)) * energy * active;
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	world_pos = wp.xyz;
	meters = wp.xz;
	crossing = vec2(10000.);
	if (snow > 0.) {
		for (int i = 0; i < street_count; i++) {
			vec2 street = streets[i];
			vec2 nearer = step(abs(meters - street), abs(meters - crossing));
			crossing = mix(crossing, street, nearer);
		}
	}
	paint_mask = COLOR.a < 0.75 ? 1.0 : 0.0;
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
	float regional = (vnoise(meters * 0.055) - 0.5) * 0.65 + (vnoise(meters * 0.17 + vec2(11.3, 4.7)) - 0.5) * 0.35;
	float binder = w_med > 0.0 ? vnoise(meters * 1.25 + vec2(5.1, 8.4)) - 0.5 : 0.0;
	float grain = w_grain > 0.0 ? vnoise(meters * 3.80 - vec2(2.9, 6.3)) - 0.5 : 0.0;

	float asphalt_wear = regional * 0.10 * w_broad + binder * 0.045 * w_med + grain * 0.036 * w_grain;
	float paint_wear = regional * 0.05 * w_broad + binder * 0.055 * w_med;
	vec3 dry_col = base_tint * (1.0 + mix(asphalt_wear, paint_wear, paint_mask));
	dry_col += vec3(-0.004, -0.002, 0.006) * (regional * w_broad * (1.0 - paint_mask));

	// Smooth world-space storm dampness & shallow puddle variation for day/night wet readability.
	float damp_field = 0.0;
	if (rain > 0.0 || snow > 0.0) {
		damp_field = vnoise(meters * 0.16 + vec2(3.7, 9.1)) * 0.65 + vnoise(meters * 0.44 - vec2(6.2, 1.8)) * 0.35;
	}
	float puddle = smoothstep(0.47, 0.75, damp_field) * (1.0 - 0.55 * paint_mask);

	float ring = 0.0;
	float ring_fade = 1.0 - smoothstep(6.0, 19.0, dist);
	if (rain > 0.0 && ring_fade > 0.001) {
		ring = rain_ring(meters * 1.45, rain, px * 1.45, film_seconds());
		if (rain > 0.70) {
			// F3 storm / F7 downpour adds a second staggered splash cadence.
			ring = max(ring, 0.85 * rain_ring(meters * 2.10 + vec2(17.3, 8.9), rain, px * 2.10, film_seconds() * 1.18 + 1.7));
		}
		ring *= ring_fade;
	}

	float wet_darken = mix(0.28 + 0.12 * puddle, 0.15, paint_mask);
	vec3 wet_col = dry_col * (1.0 - rain * wet_darken) + vec3(0.86, 0.92, 1.0) * (ring * rain * 0.20);
	float snow_cover = 0.;
	if (snow > 0.) {
		// Two tyre tracks in either lane. Both pairs continue across
		// junctions and over the painted stripes, even on long streets.
		vec2 offset = abs(meters - crossing);
		vec2 lanes = abs(offset - 1.75);
		vec2 tyres = abs(lanes - .78 + .075 * regional);
		float track = min(tyres.x, tyres.y);
		float rut = 1. - smoothstep(.076, .21 + px, track + .064 * binder * w_med);
		float verge = smoothstep(2.66, 3.45, min(offset.x, offset.y));
		float loose = .3 * regional + .21 * binder * w_med + .18 * (damp_field - .5);
		float settled = smoothstep(.04, .99, snow + loose + .37 * verge);
		snow_cover = settled * (1. - .24 * paint_mask);
		snow_cover *= 1. - rut * (1. - smoothstep(.13, .58, px)) * (.84 - .32 * snow);
		wet_col *= 1. - .18 * snow;
	}

	ALBEDO = mix(wet_col, vec3(0.79, 0.83, 0.97), snow_cover);
	EMISSION = vec3(0.0);
	if (rain > 0.0) {
		// A low band of sky catches on the wet patches at grazing
		// angles. Filter the grain and keep the markings readable.
		float glaze = 1.0 - abs(dot(VIEW, NORMAL));
		float reflected = rain * glaze * glaze * puddle * (1.0 - 0.72 * paint_mask);
		EMISSION = (lamps_on ? vec3(.017, .026, .056) : vec3(.095, .136, .20)) * reflected;
	}
	if (lamps_on) {
		vec3 eye = INV_VIEW_MATRIX[3].xyz + mat3(INV_VIEW_MATRIX) * EYE_OFFSET;
		EMISSION += street_light(world_pos, eye, ALBEDO, rain * (0.27 + 0.73 * puddle), binder * w_med + ring);
	}
	// Dry, it is as rough as the street at 742, so the join hardly shows.
	float dry_rough = mix(1.0, 0.74, paint_mask);
	float wet_rough = mix(0.35, 0.13, puddle);
	ROUGHNESS = mix(mix(dry_rough, wet_rough, rain), 0.88, snow_cover);
	SPECULAR = mix(0.50 + rain * (0.10 + 0.20 * puddle), 0.24, snow_cover);
}
