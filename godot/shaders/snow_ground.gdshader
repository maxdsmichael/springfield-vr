// Both lawns, their paths, the sloping drive and the distant ground
// share one depth field and one continuous wind pattern in world space.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D scrapes : filter_nearest, repeat_disable;
uniform sampler2D drifts : filter_linear_mipmap, repeat_enable;
uniform float fallen;
uniform float ceiling;
uniform bool snowed_in;
uniform bool detailed = false;
uniform float light = 1.0;
uniform vec4 town_bounds = vec4(0.0);
uniform float street = 0.0;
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
		depth *= smoothstep(-.06, .48, min(inside.x, inside.y));
	}
	float wind = textureLod(drifts, ground * vec2(0.057, 0.081), 0.0).r;
	VERTEX.y += 0.0025 + depth + min(depth, 0.15) * (wind - 0.5) * 0.24;
}

void fragment() {
	float broad = texture(drifts, ground * vec2(0.057, 0.081)).r;
	float fine = texture(drifts, ground * vec2(0.25, 0.48)).r;
	float wind = broad * 0.78 + fine * 0.22;
	float slope = fwidth(depth) / max(length(fwidth(ground)), 0.001);
	// Shallow snow first settles in patches. Their edges recede together
	// wherever the sunken tracks of a blade fill in again.
	if (depth < mix(0.002, 0.021, smoothstep(0.35, 0.83, wind))) { discard; }
	float thick = smoothstep(0.0, 0.066, depth);
	float shade = smoothstep(0.26, 0.56, wind) * 0.44 + thick * 0.56;
	vec3 powder = mix(vec3(0.67, 0.80, 0.93), vec3(0.94, 0.98, 1.0), shade);
	ALBEDO = powder * light * (1.0 - 0.14 * smoothstep(0.045, 0.32, slope));
	if (detailed) {
		float crystals = texture(drifts, ground * vec2(3.2, 4.1)).r;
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
		ALBEDO *= mix(vec3(.61, .62, .68) + .12 * yard, vec3(.51, .49, .58), road);
		float track = abs(abs(across - 1.75) - .78);
		float px = fwidth(ground.y);
		ALBEDO *= 1. - .43 * (1. - smoothstep(.076, .21 + px, track)) * (1. - smoothstep(.13, .58, px));
	}
}
