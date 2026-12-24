// Trees, bushes and the skyline share one yard surface. Only tree
// swatches change with the season. The stroke scale is in colour alpha.
shader_type spatial;
render_mode specular_disabled, cull_disabled;
#include "res://shaders/dice.gdshaderinc"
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

// Three little curved strokes form one clump of leaves. Each has a size,
// a tilt and a place of its own. Two columns share a strip: the border
// between them and where each begins are drawn by lot, and the strips
// bend. In plain cells the strokes stood in rows, like wallpaper.
float brush(vec2 plane, float px) {
	plane.x += .42 * sin(1.1 * plane.y);
	float strip = floor(plane.x * .5);
	vec3 lot = dice(vec2(strip, 3.0));
	float x = plane.x - 2.0 * strip;
	float second = step(.5 + lot.x, x);
	float wide = mix(.5 + lot.x, 1.5 - lot.x, second);
	// A narrow column has tall cells, so that no part of a tree gets more ink.
	float y = plane.y * wide + 37.0 * mix(lot.y, lot.z, second);
	vec2 cell = vec2(wide, 1.0 / wide);
	vec3 own = dice(vec2(2.0 * strip + second, floor(y)));
	vec2 size = vec2(1.28, 1.48) + fract(own.z * 7.31);
	vec2 p = vec2(x - second * (.5 + lot.x), fract(y) * cell.y) - .5 * cell;
	// As far from the middle of its cell as a stroke of this size may go.
	p += (own.xy * 2.0 - 1.0) * (.5 * cell - vec2(.30, .27) / size);
	p.y += p.x * (own.z - .5) * 1.26;
	p *= size;
	p.y += .032 * sin(15.0 * p.x);
	float left = length(p + vec2(.179, .046)) - .126;
	float right = length(p - vec2(.176, .012)) - .098;
	float middle = length(p - vec2(.015, .062)) - .147;
	float arc = min(min(left, right), middle);
	float edge = 1.0 - smoothstep(.013, .027 + px, abs(arc));
	return edge * smoothstep(-.068, .015 + px, p.y) * smoothstep(.32, .50, fract(own.y * 9.7));
}

void fragment() {
	vec3 n = normalize(axis);
	float width = max(length(dFdx(point)), length(dFdy(point)));
	// Three waves run askew and bend one another. Along x, y and z they
	// drew a net of dark patches on every side of a tree.
	const mat3 RUN = mat3(vec3(-6.4, -3.7, .7), vec3(2.9, -7.5, 3.7), vec3(-.7, 2.9, 10.3));
	const mat3 BEND = mat3(vec3(-2.5, -2.0, -8.3), vec3(-3.9, 2.4, -3.9), vec3(7.7, 3.9, 1.8));
	vec3 curl = sin(RUN * point + 1.5 * sin(BEND * point));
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
	float mark = smoothstep(.03, .3, abs(turn)) * (1.0 - smoothstep(.015, .066, width));
	if (mark > 0.0) {
		mark *= brush(plane, width * 2.3);
	}
	leaf *= 1.0 + mark * (sun * 1.02 - .51);
	float rim = smoothstep(.04, .22, abs(dot(NORMAL, VIEW)));
	leaf *= mix(.40, 1.0, rim);
	ALBEDO = leaf;
	EMISSION = leaf * .23;
	ROUGHNESS = 1.;
}
