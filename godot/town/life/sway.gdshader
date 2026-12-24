// Things the wind moves: washing on a line, a weather vane, a kite and a balloon caught in a tree.
// Part 0 stands still. Part 1 hangs and swings from its peg line at y 0. Part 2 turns to face the wind.
// Part 3 is a tail that ripples along its length.
shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
#include "res://town/life/life.gdshaderinc"

varying flat float cloth;     // thin: the sun comes through, so it has folds but no dark side

void vertex() {
	float t = film_seconds();
	vec3 root = MODEL_MATRIX[3].xyz;
	float mine = roll(floor(root.x * 3.0), floor(root.z * 3.0));
	float part = floor(COLOR.a * 10.0 + .5);
	float force = min(length(wind), 12.0);
	vec2 way = breeze(t, mine * 6.3);
	up = NORMAL;
	if (part > .5 && part < 1.5) {
		float hang = max(0.0, UV.y);
		float swing = .16 + .075 * force + (.07 + .02 * force) * sin(t * (1.7 + mine) + mine * 20.0);
		// The push runs down the cloth as a slow wave, so the hem trails behind the shoulders.
		swing += .07 * sin(t * 2.9 - hang * 5.0 + UV.x * 3.0 + mine * 9.0) * smoothstep(0.0, .5, hang);
		vec2 out_of_line = normalize(MODEL_MATRIX[2].xz);
		float side = dot(way, out_of_line);
		side = sign(side) * max(abs(side), .35);
		float a = clamp(side * swing, -1.3, 1.3);
		VERTEX.xz += out_of_line * sin(a) * hang;
		VERTEX.y += (1.0 - cos(a)) * hang;
		VERTEX.xz += way * .012 * sin(t * 4.3 + UV.x * 6.0 + mine) * hang;
		up = normalize(NORMAL + vec3(out_of_line.x, 0.0, out_of_line.y) * .3 * sin(t * 2.9 - hang * 5.0 + UV.x * 3.0 + mine * 9.0));
	} else if (part > 1.5 && part < 2.5) {
		vec3 p = VERTEX - root;
		// The arrow points into the wind, along its own +x.
		vec2 into = -way;
		p.xz = vec2(p.x * into.x - p.z * into.y, p.x * into.y + p.z * into.x);
		up.xz = vec2(up.x * into.x - up.z * into.y, up.x * into.y + up.z * into.x);
		VERTEX = root + p;
	} else if (part > 2.5) {
		float down = UV.y;
		VERTEX.xz += way * down * (.20 + .06 * force) + vec2(-way.y, way.x) * .10 * down * sin(t * 2.7 - down * 5.0 + mine * 9.0);
		VERTEX.y += .05 * down * sin(t * 3.4 - down * 6.0) + down * .03 * force;
	}
	cloth = step(.5, part) * step(part, 1.5);
	COLOR.rgb = to_linear(COLOR.rgb);
}

void fragment() {
	vec3 n = normalize(up) * (FRONT_FACING ? 1.0 : -1.0);
	if (cloth > .5) {
		float fold = dot(normalize(up).xz, vec2(.8, .6)) * UV.y;
		ALBEDO = COLOR.rgb * mix(vec3(.86, .87, .93), vec3(1.0), smoothstep(-.05, .02, sin(UV.x * 38.0 + .8 * sin(UV.y * 4.0)) + .62 + .2 * fold)) * (1.0 - .28 * dull);
	} else {
		ALBEDO = cel(COLOR.rgb, n, abs(dot(NORMAL, VIEW)), .5);
	}
	ROUGHNESS = 1.0;
}

void light() {
	float lit = dot(NORMAL, LIGHT);
	lit = LIGHT_IS_DIRECTIONAL ? mix(.52, .94, max(cloth * .85, smoothstep(-.04, .04, lit))) : clamp(lit * .5 + .5, 0.0, 1.0);
	DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
