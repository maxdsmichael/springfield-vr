// Opaque vertex paint. The spare alpha byte labels a planted surface,
// so a painted green gate never turns red with the trees.
shader_type spatial;
#include "res://shaders/film_clock.gdshaderinc"
#include "res://town/seasons/landscape/lamps.gdshaderinc"
#include "res://town/terrain/ground.gdshaderinc"

uniform bool roof_only = false;
uniform int season = 0; // summer, spring, autumn, winter
uniform float snow = 0.0;
uniform float rain = 0.0;
uniform vec2 wind = vec2(0.0);
uniform sampler2D drifts : filter_linear_mipmap, repeat_enable;

varying vec3 world;
varying float exposed;
varying float tall;    // metres above the lawn or street below, whatever the hill

vec3 autumn(float swatch) {
	vec3 red = vec3(.79, .19, .14);
	vec3 orange = vec3(.94, .40, .12);
	vec3 yellow = vec3(.99, .75, .20);
	return mix(mix(red, orange, smoothstep(.10, .43, swatch)),
			yellow, smoothstep(.48, .87, swatch));
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tall = world.y - ground_under(world.xz);
	float up = (MODEL_NORMAL_MATRIX * NORMAL).y;
	float tag = COLOR.a;
	exposed = smoothstep(.1, .63, up);
	if (roof_only) {
		// Only the builders know the eaves. Leave indoor counters,
		// floors and seats alone even when they share the roof batch.
		exposed *= 1.0 - step(.97, tag);
	} else if (tag < .84) {
		float swatch = fract(tag * 4.0);
		if (season == 1 && tag < .75) {
			vec3 fresh = mix(vec3(.52, .82, .21), vec3(.72, .91, .36), swatch);
			if (tag > .5) {
				fresh = mix(vec3(.99, .48, .68), vec3(1., .85, .90), swatch);
			}
			COLOR.rgb = mix(COLOR.rgb, fresh * (.84 + .17 * up), tag > .5 ? .89 : .76);
		} else if (season == 2 && tag < .75) {
			COLOR.rgb = autumn(swatch) * (.83 + .15 * up) + .09 * COLOR.rgb;
		} else if (season == 3 && tag < .81) {
			COLOR.rgb = mix(COLOR.rgb, vec3(.27, .43, .49) * (.86 + .17 * up), .69);
		}
		// Drop a linden or birch's leafy lobes, leaving the actual
		// forked wood. Each complete lobe shares the same tag.
		if (season == 3 && tag > .25 && tag < .50) {
			VERTEX = vec3(0.);
		} else if (dot(wind, wind) > .04 && tall > .25) {
			float phase = film_seconds() * 2.7 - world.y * .63 + world.x * .42 + world.z * .35;
			float bend = smoothstep(.25, 6.0, tall);
			vec2 sway = wind * (.020 + .009 * sin(phase) + .003 * sin(2.7 * phase));
			sway += vec2(-wind.y, wind.x) * (.004 * sin(phase * 1.57));
			VERTEX.xz += bend * sway;
			VERTEX.y -= bend * dot(sway, sway) * .36;
		}
	} else if (tag < .9) {
		if (season == 1) {
			COLOR.rgb = mix(COLOR.rgb, vec3(.56, .81, .25), .5);
		} else if (season == 2) {
			COLOR.rgb = mix(COLOR.rgb, vec3(.75, .67, .28), .55);
		} else if (season == 3) {
			COLOR.rgb = mix(COLOR.rgb, vec3(.62, .64, .56), .83);
		}
	}
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + .055) / 1.055, vec3(2.4)), step(.04045, COLOR.rgb));
	}
}

void fragment() {
	vec3 paint = COLOR.rgb;
	float sheen = 0.;
	if (season == 2 && COLOR.a > .84 && COLOR.a < .9) {
		float dry = texture(drifts, world.xz * vec2(.037, .029)).r;
		paint *= mix(vec3(.78, .98, .88), vec3(1.18, .94, .81), dry);
	}
	if (rain > 0. || snow > 0.) {
		float drift = texture(drifts, world.xz * vec2(.057, .081)).r;
		float detail = texture(drifts, world.xz * vec2(.25, .48)).r;
		float field = drift * .78 + detail * .22;
		if (snow > 0.) {
			float depth = snow + .84 * (field - .5);
			// Walks are swept. Grass and roofs keep the full layer.
			bool path = !roof_only && COLOR.a > .97 && tall < -.26;
			float cover = smoothstep(.08, .72, depth) * exposed;
			cover *= path ? .62 : .96;
			vec3 snow_paint = mix(vec3(.65, .77, .89), vec3(.96, .98, 1.), field);
			paint = mix(paint, snow_paint, cover);
		} else {
			sheen = exposed * rain * (.36 + .63 * smoothstep(.29, .72, field));
			paint *= 1. - sheen * .32;
		}
	}
	ALBEDO = paint;
	if (lamps_on && !roof_only && world.y < -0.12 && exposed > 0.0) {
		vec3 eye = INV_VIEW_MATRIX[3].xyz + mat3(INV_VIEW_MATRIX) * EYE_OFFSET;
		float film = COLOR.a > .97 ? sheen : 0.0;
		EMISSION = exposed * street_light(world, eye, paint, film, sheen - .5);
	}
	ROUGHNESS = 1. - .77 * sheen;
	SPECULAR = .32 + .3 * sheen;
}
