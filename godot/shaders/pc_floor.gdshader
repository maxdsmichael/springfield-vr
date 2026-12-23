// Use the spec's paint and tile spacing. The pattern follows room coordinates
// so the two checkerboard colours meet at the very same grout line.
shader_type spatial;
#ifdef STUFF
// What the floor is made of (docs/materials.md): tufts, pores, a glaze, sand. Only the pattern and its
// numbers come from there. The boards, the tiles and their joints are the ones laid here.
#include "res://shaders/pc_stuff.gdshaderinc"
#endif
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 dye : source_color = vec4(1.0);
uniform int style = 0;
uniform vec2 tile_size = vec2(0.0);   // whole tiles fit the room, so they are not quite square
varying vec2 point;
#ifdef STUFF
// The numbers are the same all over a floor. Read at its corners, they cost a pixel nothing.
varying flat vec4 sheet;      // layer . unevenness, metres that even it out, sheets a metre along and across
varying flat vec4 strength;   // relief, tone, gloss
varying flat vec4 skin;       // rough, specular, sheen, how far the dark grain keeps its hue
#endif

void vertex() {
	point = VERTEX.xz;
#ifdef STUFF
	own = place(VERTEX, vec4(0.0));
	int kind = int(own.w);
	sheet = texelFetch(looks, ivec2(0, kind), 0);
	strength = texelFetch(looks, ivec2(1, kind), 0);
	vec4 c = texelFetch(looks, ivec2(2, kind), 0);
	vec4 d = texelFetch(looks, ivec2(3, kind), 0);
	skin = vec4(c.x, c.y, d.x, d.z);
#endif
}

float grain(vec2 p) {
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float r = fract(52.982 * fract(dot(floor(p), vec2(0.0671, 0.00584))));
	return (r - 0.5) * (1.0 - smoothstep(0.35, 1.25, footprint));
}

float joint(vec2 p, vec2 size, vec2 footprint) {
	vec2 d = (0.5 - abs(fract(p / size) - 0.5)) * size;
	// Limit coverage as a joint becomes narrower than a pixel. Derive
	// its width before staggering boards or wrapping coordinates.
	vec2 aa = max(footprint * 0.55, vec2(0.0002));
	vec2 lines = (1.0 - smoothstep(vec2(0.0), vec2(0.0018) + aa, d)) * (0.0018 / (0.0018 + aa));
	return max(lines.x, lines.y);
}

void fragment() {
	vec2 p = point;
	vec2 footprint = fwidth(p);
	vec2 piece = vec2(0.0);   // which board or tile this is
	vec2 lean = vec2(0.0);    // how the surface slopes
	float seam = 0.0;
	float stain = 0.0;
	float fade = 1.0;
	if (style == 1) {
		vec2 board = vec2(p.x + mod(floor(p.y / 0.145), 3.0) * 0.41, p.y);
		piece = floor(board / vec2(1.23, 0.145));
		// Far off a pixel holds more than one board, so nothing may differ from board to board.
		fade = 1.0 - smoothstep(0.04, 0.14, footprint.y);
		stain = (fract(52.982 * fract(dot(piece, vec2(0.0671, 0.00584)))) - 0.5) * fade;
		seam = joint(board, vec2(1.23, 0.145), footprint);
	} else if (style == 2 && tile_size.x > 0.0) {
		piece = floor(p / tile_size);
		seam = joint(p, tile_size, footprint);
		// Roll the glaze off at the grout. The bevel catches the moving
		// window light and fades away before it can shimmer at a distance.
		vec2 face = fract(p / tile_size) - 0.5;
		vec2 bevel = sign(face) * (1.0 - smoothstep(vec2(0.0), vec2(0.004), (0.5 - abs(face)) * tile_size));
		bevel *= 1.0 - smoothstep(vec2(0.0015), vec2(0.007), footprint);
		lean = bevel * 0.105;
	}
	vec3 paint = dye.rgb;
	float tone = 0.075 * stain - (style == 2 ? 0.31 : 0.26) * seam;
#ifdef STUFF
	// Every board and tile is cut from another place. The steps across the screen are those of the whole floor,
	// where nothing jumps, so no joint is outlined by a wrong copy of the pattern.
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	vec2 cut = vec2(speck(piece), speck(piece + 57.0)) * 3.7;
	vec4 drawn = tile(floor(sheet.x), p + cut, dx, dy, sheet.zw) * (1.0 - seam) * fade;
	lean -= drawn.xy * STEEP * strength.x;
	float shade = drawn.z * strength.y;
	tone += shade;
	// From here on as in stuff(), for a surface that is always level. The window and the ceiling that stand in for
	// a mirror image there are left out: on a floor they are one soft patch that walks along with you.
	vec3 hue = paint / max(max(paint.r, max(paint.g, paint.b)), 0.02);
	paint *= mix(vec3(1.0), hue, clamp(-shade * skin.w, 0.0, 0.8));
	// People walk on it: even a glazed floor is never as sharp as a cup.
	float rough = max(skin.x, 0.33) * (1.0 - 2.0 * drawn.w * strength.z);
	float pixel = 2.0 * abs(dx.x * dy.y - dx.y * dy.x);
	float even_out = fract(abs(sheet.y));
	rough = sqrt(sqrt(pow(rough, 4.0) + fract(sheet.x) * pixel / (pixel + even_out * even_out)));
	float specular = skin.y;
#else
	float rough = 0.8;
	float specular = 0.32;
	if (style == 0) {
		tone += 0.15 * grain(p * 310.0) + 0.075 * grain(p * 116.0);
	} else if (style == 1) {
		float ring = p.y * 380.0 + sin(p.x * 3.0 + p.y * 47.0) * 2.4;
		tone += 0.027 * sin(ring) * (1.0 - smoothstep(0.4, 2.5, fwidth(ring)))
			+ 0.06 * grain(p * vec2(5.5, 140.0));
		rough = 0.46 + 0.08 * stain;
	} else if (style == 2 && tile_size.x > 0.0) {
		tone += 0.026 * grain(p * 52.0);
		rough = 0.33;
	} else {
		tone += 0.12 * grain(p * 140.0) + 0.07 * grain(p * 41.0);
	}
#endif
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX * MODEL_MATRIX) * vec3(lean.x, 0.0, lean.y));
#ifdef STUFF
	// The nap of a carpet, seen along the floor. The stairs and the thresholds beside it have the same.
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	paint *= 1.0 + skin.z * rim * rim;
#endif
	ALBEDO = paint * tint.rgb * (1.0 + tone);
	ROUGHNESS = min(rough + (style == 2 ? 0.54 : 0.3) * seam, 1.0);
	SPECULAR = specular;
}
