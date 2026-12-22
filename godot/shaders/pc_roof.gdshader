// Staggered shingles on the existing pitched faces. Keep the straight fascia and
// gable paint untouched. Fade the grooves before they shimmer at street distance.
shader_type spatial;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 clay : source_color = vec4(0.58, 0.31, 0.21, 1.0);
uniform float snow = 0.0;
uniform float rain = 0.0;
varying vec3 world;
varying vec3 up;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	float slope = max(length(up.xz), 0.1);
	float across = abs(up.x) > abs(up.z) ? world.z : world.x;
	vec2 grid = vec2(across / 0.51, world.y / (0.195 * slope));
	vec2 aa = max(fwidth(grid), vec2(0.001));
	grid.x += 0.5 * mod(floor(grid.y), 2.0);
	vec2 tile = fract(grid);
	vec2 join = 1.0 - smoothstep(vec2(0.0), vec2(0.014, 0.045) + aa, min(tile, 1.0 - tile));
	float accent = fract(52.982 * fract(dot(floor(grid), vec2(0.0671, 0.00584)))) - 0.5;
	float relief = 0.10 * accent + 0.14 * (0.5 - tile.y) - 0.35 * join.x - 0.58 * join.y;
	relief += 0.24 * (1.0 - smoothstep(0.015, 0.075 + aa.y, abs(tile.y - 0.08)));
	float fade = 1.0 - smoothstep(0.15, 0.55, max(aa.x, aa.y));
	float exposed = smoothstep(.25, .68, up.y);
	float cover = exposed * smoothstep(.04, .81, snow * (1. + .16 * accent * fade));
	vec3 shingles = clay.rgb * (1.0 + step(0.25, up.y) * relief * fade - .25 * rain * exposed);
	vec3 powder = vec3(.84, .91, .99) * (1. + relief * .17 * fade);
	ALBEDO = mix(shingles, powder, cover) * tint.rgb;
	ROUGHNESS = .79 - .41 * rain * exposed;
	SPECULAR = 0.21;
}
