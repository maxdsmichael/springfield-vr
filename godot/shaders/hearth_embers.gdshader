// The bed of coals under the hearth logs (godot/behaviours/fireplace.gd): one small mesh of dark lumps on a
// glowing bed, drawn in a few flat cel bands. `heat` is the fire's: 1 burning, less as water dies it down,
// 0 out (grey ash). The flicker runs here on TIME, so the script only sets `heat` when it changes.
// UV.x is each lump's own number, 0 to 1, so lumps breathe out of step; the bed under them is 2.
// UV.y is how near the middle of the bed it is: the middle burns hottest.
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;

uniform float heat : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ash : source_color = vec4(0.38, 0.35, 0.33, 1.0);
uniform vec4 coal : source_color = vec4(0.17, 0.13, 0.12, 1.0);
uniform vec4 char_red : source_color = vec4(0.45, 0.09, 0.04, 1.0);
uniform vec4 ember : source_color = vec4(0.86, 0.24, 0.04, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.55, 0.10, 1.0);
uniform vec4 core : source_color = vec4(1.0, 0.86, 0.40, 1.0);

varying vec3 v_pos;
varying float v_up;

void vertex() {
	v_pos = VERTEX;
	v_up = clamp(NORMAL.y, 0.0, 1.0);   // a lump's top faces the fire above; its sides face away
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float bed = step(1.5, UV.x);
	float seed = fract(UV.x);
	float breathe = sin(TIME * (0.7 + seed * 0.8) + seed * 6.283);
	float spots = noise(v_pos.xz * 13.0 + vec2(TIME * 0.17, -TIME * 0.11)) - 0.5;   // slow drifting hot patches
	// The bed glows from the middle out to a dull red rim. A lump is darker: lit on top, charred on its sides.
	float glow_bed = 0.30 + 0.78 * UV.y + 0.30 * spots + 0.05 * breathe;
	float glow_lump = 0.12 + 0.32 * UV.y + 0.34 * v_up * v_up + 0.26 * spots + 0.10 * breathe + 0.12 * (seed - 0.5);
	float glow = heat * mix(glow_lump, glow_bed, bed);
	vec3 c = mix(coal.rgb * (0.8 + 0.3 * v_up), ash.rgb, bed);
	c = mix(c, char_red.rgb, smoothstep(0.09, 0.16, glow));
	c = mix(c, ember.rgb, smoothstep(0.31, 0.38, glow));
	c = mix(c, hot.rgb, smoothstep(0.55, 0.62, glow));
	c = mix(c, core.rgb, smoothstep(0.79, 0.86, glow));
	ALBEDO = c;
}
