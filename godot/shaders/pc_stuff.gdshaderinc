// What a thing is made of, close up: oak, glazed clay, brushed steel, wool. tools/stuff.py cuts every part
// from its own piece and writes into its corners where in that piece they are, in metres, with the grain
// along x. So the grain runs along every leg and rail, goes round edges, shows its end where a board is
// sawn off, and stays put when you pick the thing up.
//
// The patterns are drawn by tools/stuff_tiles and kept as slopes, so they catch the light like the real
// bumps they are. Smaller copies of each are made when they load: far off a pattern melts into the plain
// colour and never crawls.
#include "res://shaders/speck.gdshaderinc"

uniform sampler2DArray tiles : filter_linear_mipmap_anisotropic, repeat_enable;   // slope, slope, tone, gloss
uniform sampler2D looks : filter_nearest, repeat_disable;   // the numbers of each stuff (rooms/stuff.json)
uniform float whole = -1.0;      // a mesh made in code: all of it is this stuff
uniform int turned = 0;          // and the grain runs along its x, y or z

const float STEEP = 0.5;         // the steepest slope a tile holds (tools/stuff.py)

varying vec4 own;                // where in its piece this is, and which stuff: call place() in vertex()

struct Feel { vec3 shine; float rough; float specular; float metal; float coat; vec3 along; float brush; };

vec4 place(vec3 vertex, vec4 custom) {
	if (whole < 0.0) {
		return custom;
	}
	return vec4(turned == 1 ? vertex.yzx : turned == 2 ? vertex.zxy : vertex, whole + 0.5);
}

// One face of the piece. `at` runs along the grain first. Adds to slope (two directions), tone and gloss.
vec4 tile(float layer, vec2 at, vec2 dx, vec2 dy, vec2 per_metre) {
	return textureGrad(tiles, vec3(at * per_metre, layer), dx * per_metre, dy * per_metre) * 2.0 - 1.0;
}

// For CLEARCOAT_ROUGHNESS, with the normal of the bare shape. The highlight in a lacquer is as thin as a needle. On a
// narrow round edge it falls between two pixels, and the edge glitters with every move of the head. So the lacquer is
// duller where the shape turns fast from pixel to pixel. Godot does the same by itself, but only for ROUGHNESS.
float coat_dullness(vec3 normal) {
	return clamp(10.0 * length(fwidth(normal)), 0.12, 1.0);
}

// What bare metal sees of a room: a dark floor, walls that are lit here and not there, a pale ceiling. The duller
// the metal, the softer all that is. About 1 on average, so the paint keeps its colour. Few lights with soft edges:
// many hard ones look like flat sides on a pipe or a ball.
float room(vec3 ray, float rough) {
	float soft = 0.22 + rough * 0.6;
	float way = atan(ray.x, ray.z + 1e-5);
	float bright = smoothstep(-soft, soft, 0.6 * sin(way + 0.6) + 0.4 * sin(2.0 * way + 2.0));
	float walls = 1.0 + (bright - 0.45) * 0.85 * (1.0 - ray.y * ray.y);
	return mix(mix(0.6, walls, smoothstep(-soft, soft, ray.y + 0.1)), 1.28, smoothstep(0.6 - soft, 0.6 + soft, ray.y));
}

// paint: the colour, changed in place. normal: in the eye's frame, as NORMAL. eye: VERTEX. ray: the way a
// mirror here would look, in the world.
Feel stuff(inout vec3 paint, inout vec3 normal, vec3 eye, vec3 view, mat3 to_world) {
	int kind = int(own.w);
	float toss = fract(own.w) * 2.0 - 1.0;
	vec4 a = texelFetch(looks, ivec2(0, kind), 0);   // layer . unevenness, layer for the sawn end or below -1 . metres that even it out, tiles a metre along and across
	vec4 b = texelFetch(looks, ivec2(1, kind), 0);   // relief, tone, gloss, how much pieces differ
	vec4 c = texelFetch(looks, ivec2(2, kind), 0);   // rough, specular, metal, polish
	vec4 d = texelFetch(looks, ivec2(3, kind), 0);   // sheen, width of a board or 0, how far the dark grain keeps its hue, lacquer

	// The same small step across the screen, seen in the piece's frame and in the eye's: that turns one into the other.
	vec3 ox = dFdx(own.xyz);
	vec3 oy = dFdy(own.xyz);
	vec3 ex = dFdx(eye);
	vec3 ey = dFdy(eye);
	vec3 on = cross(ox, oy);
	vec3 en = cross(ex, ey);
	float grow = length(ox) / max(length(ex), 1e-9);
	mat3 turn = mat3(ox, oy, on / max(grow, 1e-6)) * inverse(mat3(ex, ey, en));
	bool flat_on = dot(en, en) > 1e-24 && dot(on, on) > 1e-24;
	// A flat face turns nowhere: a lamp in it is one hard white patch from edge to edge. Real sheet metal is never that flat.
	float bend = length(fwidth(normal)) / max(length(ex) + length(ey), 1e-9);
	float level = c.z * (1.0 - smoothstep(0.5, 3.0, bend));

	float tone = 0.0;
	float gloss = 0.0;
	if (flat_on) {
		vec3 n = normalize(turn * normal);
		vec3 share = pow(abs(n), vec3(8.0));
		share /= share.x + share.y + share.z;
		vec3 slope = vec3(0.0);
		vec3 p = own.xyz;
		float edge = 0.0;
		if (d.y > 0.0) {
			// Separate boards, each from another tree.
			float px = (abs(ox.y) + abs(oy.y)) / d.y;
			float row = floor(p.y / d.y);
			float to_edge = (0.5 - abs(fract(p.y / d.y) - 0.5)) * d.y;
			float gap = 0.0016 + px * d.y * 0.6;
			edge = (1.0 - smoothstep(gap * 0.3, gap, to_edge)) * 0.0016 / gap;
			toss = mix(toss, speck(vec2(row, 3.0)) * 2.0 - 1.0, 1.0 - smoothstep(0.1, 0.5, px));
			p.xz += vec2(speck(vec2(row, 11.0)), speck(vec2(row, 17.0))) * 3.7;
		}
		if (share.z > 0.02) {
			vec4 t = tile(floor(a.x), p.xy, ox.xy, oy.xy, a.zw) * share.z;
			slope.xy += t.xy;
			tone += t.z;
			gloss += t.w;
		}
		if (share.y > 0.02) {
			vec4 t = tile(floor(a.x), p.xz + 0.37, ox.xz, oy.xz, a.zw) * share.y;
			slope.xz += t.xy;
			tone += t.z;
			gloss += t.w;
		}
		if (share.x > 0.02) {
			vec4 t = tile(floor(a.y < 0.0 ? a.x : a.y), p.zy + 0.71, ox.zy, oy.zy, a.y < 0.0 ? a.zw : vec2(a.w)) * share.x;
			slope.zy += t.xy;
			tone += t.z;
			gloss += t.w;
		}
		tone = tone * b.y - edge * 0.55 * (1.0 - share.y);   // the side of a board is not a joint
		normal = normalize(normal - (slope * STEEP * b.x) * turn / max(grow, 1e-6));
	}
	tone += toss * b.w;
	// Dark grain is a deeper shade of the same colour, not a dirtier one.
	vec3 hue = paint / max(max(paint.r, max(paint.g, paint.b)), 0.02);
	paint *= max(1.0 + tone, 0.05) * mix(vec3(1.0), hue, clamp(-tone * d.z, 0.0, 0.8));

	Feel feel;
	feel.rough = clamp(c.x * (1.0 - 2.0 * gloss * b.z), 0.08, 1.0);
	// Bumps too small for a pixel still spread the light: what the smaller copies of the pattern lose in slope, the
	// thing gains in dullness. Without it steel and brass sparkle, and shine like mirrors across a room.
	float pixel = 2.0 * length(on);
	float even_out = fract(abs(a.y));
	feel.rough = sqrt(sqrt(pow(feel.rough, 4.0) + fract(a.x) * pixel / (pixel + even_out * even_out)));
	float sharp = feel.rough;
	feel.rough = max(feel.rough, 0.42 * level);
	feel.specular = c.y;
	feel.metal = c.z;
	feel.coat = d.w;
	// No room here has a mirror image of itself to give. A window up to one side and a pale ceiling, the same
	// in both eyes, stand in for it, as on the other PC models (pc_furniture.gdshader).
	float polish = c.w * (1.0 + gloss * b.z);
	vec3 ray = to_world * reflect(-view, normal);
	float rim = 1.0 - clamp(dot(normal, view), 0.0, 1.0);
	float window = smoothstep(0.88, 1.0, dot(ray, vec3(-0.55, 0.35, 0.758)));
	feel.shine = mix(vec3(0.79, 0.88, 1.0), hue, min(c.z * 1.8, 1.0)) * polish * polish * (0.24 * window + 0.19 * rim * rim * rim + 0.035 * max(ray.y, 0.0));
	if (c.z > 0.0) {
		// METALLIC takes half of this away from the plain colour again: here it comes back, as what the metal mirrors.
		paint *= mix(1.0, room(ray, sharp), min(c.z * 1.8, 1.0)) / (1.0 - 0.5 * c.z);
	}
	feel.shine *= 1.0 - 0.4 * paint;         // white china has little room left to get brighter
	feel.shine += paint * d.x * rim * rim;   // the nap of a cloth, seen along its edge
	// Brushed one way: a highlight runs across the lines. A bare metal whose sheet is longer than it is wide is brushed.
	vec3 lines = c.z > 0.0 && a.w > a.z * 2.0 && flat_on ? vec3(1.0, 0.0, 0.0) * turn / max(grow, 1e-6) : vec3(0.0);
	vec3 across = cross(normal, lines);
	feel.brush = 0.8 * smoothstep(0.2, 0.8, length(across));
	feel.along = normalize(feel.brush > 0.0 ? across : cross(normal, abs(normal.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	return feel;
}
