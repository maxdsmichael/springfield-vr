// Both lawns, their paths, the sloping drive and the distant ground
// share one depth field and one continuous wind pattern in world space.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/weather_marks.gdshaderinc"

uniform sampler2D scrapes : filter_nearest, repeat_disable;
uniform sampler2D drifts : filter_linear_mipmap, repeat_enable;
uniform float fallen;
uniform float ceiling;
uniform bool snowed_in;
uniform bool detailed = false;
uniform float light = 1.0;
uniform vec4 town_bounds = vec4(0.0);
uniform float street = 0.0;
uniform float gloom = 0.0;     // the lit snow next door is darker under heavy cloud
uniform vec3 moonlit = vec3(1.0);    // the blue of a town night, which this unlit paint cannot see
uniform float share = 1.0;     // how much of the snowfall has gathered, or not yet melted
uniform float town_snow = 1.0;  // the town's own snow, and the round shapes its roads thaw in
uniform sampler2D blobs : filter_linear_mipmap, repeat_enable;
varying float depth;
varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
	vec2 track = textureLod(scrapes, UV, 0.0).rg;
	float exposure = snowed_in ? abs(UV2.x) : max(0.0, UV2.x);
	depth = clamp(fallen - track.r, 0.0, ceiling) * exposure + track.g;
	// The standalone yard stretches its horizon another 60 metres.
	// In town the adjoining blocks own their own roads and lawns.
	if (town_bounds.z > town_bounds.x) {
		vec2 inside = min(ground - town_bounds.xy, town_bounds.zw - ground);
		depth *= share * smoothstep(-.06, .48, min(inside.x, inside.y));
	}
	float wind = textureLod(drifts, ground * vec2(0.057, 0.081), 0.0).r;
	VERTEX.y += 0.0025 + depth + min(depth, 0.15) * (wind - 0.5) * 0.24;
}

void fragment() {
	float broad = two_ways(drifts, ground * vec2(0.057, 0.081));
	float fine = texture(drifts, ground * vec2(0.25, 0.48)).r;
	float wind = broad * 0.78 + fine * 0.22;
	float slope = fwidth(depth) / max(length(fwidth(ground)), 0.001);
	// Shallow snow first settles in patches. Their edges recede together
	// wherever the sunken tracks of a blade fill in again.
	float bare = mix(0.002, 0.021, smoothstep(0.35, 0.83, wind));
	if (town_bounds.z > town_bounds.x) {
		// The blanket thins out at the edge of the plot. It must not open a dark line there.
		vec2 rim = min(ground - town_bounds.xy, town_bounds.zw - ground);
		bare *= smoothstep(.1, .5, min(rim.x, rim.y));
		// Light snow lies in the same patches as next door, and thaws in them (asphalt, outdoors.gdshader).
		float off = abs(ground.y - street);
		float field = two_ways(blobs, ground * .113) * .9 + texture(drifts, ground * .19).r * .1;
		float cover = off < 3.5 ? town_snow * 1.12 + .30 * smoothstep(2.3, 3.2, off) - .10 - field * .74
				: town_snow * 1.32 - .10 - wind * .84;
		if (cover < 0.0) { discard; }
	}
	if (depth < bare || depth <= 0.0) { discard; }
	float thick = smoothstep(0.0, 0.066, depth);
	float shade = smoothstep(0.26, 0.56, wind) * 0.44 + thick * 0.56;
	vec3 powder = mix(vec3(0.67, 0.80, 0.93), vec3(0.94, 0.98, 1.0), shade);
	ALBEDO = powder * light * (1.0 - 0.14 * smoothstep(0.045, 0.32, slope));
	if (detailed) {
		float crystals = two_ways(drifts, ground * vec2(3.2, 4.1));
		vec2 camber = vec2(dFdx(depth), dFdy(depth)) / max(length(fwidth(ground)), 0.001);
		vec2 sunlight = (VIEW_MATRIX * vec4(0.82, 0.0, 0.57, 0.0)).xy;
		float ridge = clamp(dot(camber, sunlight), -0.64, 0.64);
		ALBEDO *= 0.97 + 0.07 * crystals + 0.18 * ridge;
	}
	if (town_bounds.z > town_bounds.x) {
		// Continue the town's ploughed lanes over this unshaded blanket.
		// Keep some brighter, undisturbed snow towards the house.
		float across = abs(ground.y - street);
		float road = 1. - smoothstep(3.23, 3.64, across);
		vec2 inside = min(ground - town_bounds.xy, town_bounds.zw - ground);
		float yard = smoothstep(.22, 3.4, min(inside.x, inside.y));
		// The lit snow next door has two flat tones. Use them here too, dimmed to what the sun makes of
		// them, so the edge of the blanket does not show.
		float px = fwidth(ground.y);
		vec3 drawn = mix(vec3(.62, .74, .90), vec3(.96, .98, 1.), smoothstep(.40, .43 + px * .1, wind));
		float middle = 4.75 + .16 * sin(ground.x * .41) + .07 * sin(ground.x * 1.13);
		float trodden = step(street, ground.y) * (1. - smoothstep(.30, .36 + px, abs(across - middle) + .16 * (wind - .5)));
		drawn = mix(drawn, vec3(.62, .62, .66), trodden * .55);
		drawn = mix(drawn, vec3(.62, .67, .82), road);
		vec3 lit = drawn * vec3(.60, .585, .60) * light * (1. - .14 * smoothstep(.045, .32, slope));
		ALBEDO = mix(lit, ALBEDO * vec3(.73, .74, .80), yard * (1. - road) * .5) * (1. - .42 * gloom) * moonlit;
		float track = abs(abs(across - 1.75) - .78);
		// The same two dark ruts as the asphalt next door.
		ALBEDO = mix(ALBEDO, vec3(.115, .115, .20) * light * moonlit, road * (1. - smoothstep(.13, .15 + px, track)) * (1. - smoothstep(.13, .58, px)));
	}
}
