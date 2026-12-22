// Trees, bushes and the skyline share one yard surface. Only tree
// swatches change with the season. The stroke scale is in colour alpha.
shader_type spatial;
render_mode specular_disabled, cull_disabled;
#include "res://shaders/film_clock.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.);
uniform vec2 wind = vec2(0.);
varying vec3 point;
varying vec3 axis;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bool shrub = COLOR.a < 0.25;
	point = world * (shrub ? 3.3 : COLOR.a < 0.75 ? 0.38 : 1.0);
	axis = MODEL_NORMAL_MATRIX * NORMAL;
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + .055) / 1.055, vec3(2.4)), step(.04045, COLOR.rgb));
	}
	if (dot(wind, wind) > .25) {
		// Flex the tips and keep the base still at the level of the lawn.
		float bend = shrub ? .15 * smoothstep(-.27, .54, world.y) : smoothstep(1.85, 6.45, world.y);
		float phase = film_seconds() * 2.7 - world.y * .63 + world.x * .42 + world.z * .35;
		vec2 flex = wind * (.014 + .0065 * sin(phase) + .0024 * sin(phase * 2.7));
		flex += vec2(-wind.y, wind.x) * (.0038 * sin(phase * 1.57));
		VERTEX.xz += bend * flex;
		VERTEX.y -= bend * dot(flex, flex) * .36;
	}
}

// Three little curved strokes form one clump of leaves. A different
// size and tilt at each spot keeps the rows from reading as a pattern.
float brush(vec2 plane, float px) {
	vec2 tile = floor(plane);
	vec3 seed = fract(vec3(tile.xyx) * vec3(.1031, .1030, .0973));
	seed += dot(seed, seed.yzx + 33.33);
	vec3 rnd = fract((seed.xxy + seed.yxx) * seed.zyx);
	vec2 p = fract(plane) - .5 + (rnd.xy - .5) * .37;
	p.y += p.x * (rnd.z - .5) * 1.26;
	p *= vec2(1.28 + rnd.z, 1.33 + rnd.x);
	p.y += .032 * sin(15.0 * p.x);
	float left = length(p + vec2(.179, .046)) - .126;
	float right = length(p - vec2(.176, .012)) - .098;
	float middle = length(p - vec2(.015, .062)) - .147;
	float arc = min(min(left, right), middle);
	float edge = 1.0 - smoothstep(.013, .027 + px, abs(arc));
	return edge * smoothstep(-.068, .015 + px, p.y) * smoothstep(.25, .43, rnd.x);
}

void fragment() {
	vec3 n = normalize(axis);
	vec3 q = point * 8.0;
	float width = max(length(dFdx(point)), length(dFdy(point)));
	vec3 curl = sin(q + .63 * sin(1.47 * q.zxy + q.yzx));
	float dapple = 0.15 * (curl.x + curl.y + curl.z);
	float paint = n.y + dapple * (1.0 - smoothstep(.04, .22, width));
	float aa = clamp(fwidth(paint), .03, .25);
	float sun = smoothstep(.54 - aa, .54 + aa, paint);
	float low = 1.0 - smoothstep(-.31 - aa, -.31 + aa, paint);
	vec3 leaf = COLOR.rgb * tint.rgb;
	leaf *= mix(vec3(1.0), vec3(.52, .72, .85), low);
	leaf *= mix(vec3(1.0), vec3(1.49, 1.23, 1.0), sun);
	// Use the least stretched side for ink and taper off the marks
	// before the eye can pick out a change between the two projections.
	float turn = abs(n.z) - abs(n.x);
	float side = turn > 0.0 ? point.x : point.z;
	vec2 plane = vec2(side, point.y) * 1.58;
	plane.y += .09 * sin(3.4 * plane.x);
	float mark = brush(plane, width * 2.3) * smoothstep(.03, .3, abs(turn))
			* (1.0 - smoothstep(.015, .066, width));
	leaf *= 1.0 + mark * (sun * 1.02 - .51);
	float rim = smoothstep(.04, .22, abs(dot(NORMAL, VIEW)));
	leaf *= mix(.40, 1.0, rim);
	ALBEDO = leaf;
	EMISSION = leaf * .23;
	ROUGHNESS = 1.;
}
