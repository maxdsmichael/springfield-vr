// What lawns, walks, walls, roofs and leaves are made of, close up. Plants and roofs read the drift noise the
// town already has. That is mipmapped, so the grain calms down by itself with distance, and far off it stops.
// Walls and walks do not: soft blotches and streaks on an even colour look like paper that got wet.
#include "res://shaders/speck.gdshaderinc"

float tooth(vec2 at) {
	return 0.62 * cloud(at * 88.0) + 0.38 * cloud(at * 205.0 + 7.3);
}

vec3 surface_grain(vec3 paint, vec3 p, vec3 normal, float tag, bool building, float far) {
	float near = 1.0 - smoothstep(16.0, 52.0, far);
	if (near <= 0.0) {
		return paint;
	}
	vec3 a = abs(normal);
	vec2 at = a.y > 0.6 ? p.xz : (a.x > a.z ? p.zy : p.xy);
	float pixel = length(fwidth(p));    // metres. Not of `at`: that jumps where the side changes, and leaves a dashed line there
	float coarse = texture(drifts, at * vec2(0.31, 0.27)).r - 0.5;
	float fine = texture(drifts, at * vec2(2.3, 1.9)).r - 0.5;
	float grain;
	if (!building && tag > 0.84 && tag < 0.9) {
		// Grass, where no blades are drawn (outdoors.gdshader, STUFF). As wide as it is long, or it looks smeared.
		grain = 0.62 * (texture(drifts, p.xz * vec2(6.1, 5.3)).r - 0.5) + 0.34 * fine + 0.30 * coarse;
	} else if (!building && tag < 0.84) {
		grain = 0.55 * fine + 0.30 * coarse;                      // leaves
	} else if (building && tag < 0.97) {
		// A pitched roof has courses of tabs, a flat one gravel.
		if (a.y < 0.985) {
			float along = a.x > a.z ? p.z : p.x;
			float course = p.y / 0.13;
			float row = floor(course);
			float px = fwidth(course);
			float w = fwidth(along / 0.42);
			float butt = 1.0 - smoothstep(0.04, 0.13 + px, fract(course));
			butt = max(butt, smoothstep(1.0 - px, 1.0, fract(course)));   // both sides soft, or the edge crawls
			float tab = abs(fract(along / 0.42 + 0.5 * mod(row, 2.0)) - 0.5);
			float slit = (1.0 - smoothstep(0.012, 0.03 + w, tab)) * 0.04 / (0.04 + w);
			float tone = fract(52.982 * fract(dot(vec2(row, floor(along / 0.42 + 0.5 * mod(row, 2.0))), vec2(0.0671, 0.0584)))) - 0.5;
			grain = (0.20 * tone - 0.26 * butt - 0.16 * slit) * (1.0 - smoothstep(0.12, 0.45, px)) + 0.24 * fine;
		} else {
			grain = 0.5 * fine + 0.2 * coarse;
		}
	} else {
		// Plaster, paint and concrete: one even colour. Close to, small bumps with their lit side up. They are
		// gone before they are finer than a pixel, so a wall never crawls or smudges.
		float crisp = 1.0 - smoothstep(0.0022, 0.0075, pixel);
		crisp *= 0.2 + 0.8 * smoothstep(0.06, 0.26, dot(paint, vec3(0.2126, 0.7152, 0.0722)));   // dark trim is smooth wood
		grain = crisp > 0.0 ? 0.20 * crisp * (tooth(at) - tooth(at + vec2(0.0, 0.0045))) : 0.0;
	}
	return paint * (1.0 + grain * near);
}
