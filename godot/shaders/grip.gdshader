// The grip tape on the skateboard's deck (behaviours/skateboard.gd, for the PC): one sheet of fine grit, a stripe sprayed on it
// through a stencil, and the dents that the bolts press into it. Everything is worked out in the board's own frame, so it stays
// put as the board moves. Close up you see grains, at arm's length a few glints. From standing height the grains are finer
// than a point of the picture: there they are left out, or they would crawl. What is left there is charcoal, not black, or the
// deck would be a flat hole in the picture: soft patches, dust along the edge, greyer where feet stand, a sheen on both ends.
shader_type spatial;
#include "res://shaders/speck.gdshaderinc"

uniform vec4 colour : source_color = vec4(0.292, 0.280, 0.306, 1.0);
uniform vec4 stripe : source_color = vec4(0.949, 0.761, 0.188, 1.0);
uniform vec4 tint : source_color = vec4(1.0);      // the room's light (house.gd sets it on things indoors)
uniform vec2 stencil = vec2(0.3, 0.015);           // half the length and half the width of the stripe, metres
uniform vec2 deck = vec2(0.3, 0.1);                 // where the round ends begin, and half its width
uniform vec3 bolts = vec3(0.22, 0.0265, 0.0205);   // from the middle to an axle, and from there to a bolt, along and across

const float HEAD = 0.0046;   // the radius of a bolt's head
const float GLINT = 0.00016; // and of a bright grain

varying vec3 p;

void vertex() {
	p = VERTEX;
}

// How high the grit stands round its middle, -.5 to .5: grains of .4 mm among some of .8. Each size goes as it gets smaller than
// a point of the picture.
float grit(vec2 at, float px) {
	return (0.6 - 0.6 * smoothstep(0.00020, 0.00055, px)) * (cloud(at * 2400.0) - 0.5)
			+ (0.4 - 0.4 * smoothstep(0.00045, 0.0011, px)) * (cloud(vec2(at.x * 0.8 - at.y * 0.6, at.x * 0.6 + at.y * 0.8) * 1250.0) - 0.5);
}

// A foot's place: 1 in its middle, softly nothing further out.
float foot(vec2 at, float x, vec2 size) {
	vec2 off = (at - vec2(x, 0.0)) / size;
	return exp(-dot(off, off));
}

void fragment() {
	vec2 at = p.xz;
	float px = max(length(fwidth(p)), 0.00002);      // metres of the board under one point of the picture
	float rise = grit(at, px);
	// Worn a little where feet stand: on the front bolts, and on the tail and the back bolts.
	float worn = 0.8 * foot(at, 0.20, vec2(0.075, 0.060)) + 0.9 * foot(at, -0.335, vec2(0.045, 0.055)) + 0.5 * foot(at, -0.20, vec2(0.070, 0.060));
	worn *= 0.8 + 0.4 * cloud(at * 45.0);

	float patches = 0.62 * cloud(at * 34.0) + 0.38 * cloud(at * 88.0 + 3.7) - 0.5;
	float ends = smoothstep(0.250, 0.345, abs(at.x));
	vec3 paint = colour.rgb * (1.0 + 1.5 * rise) * (1.0 + 0.34 * patches) * (1.0 + 0.24 * ends);
	// Street dust. Soles rub it in and take the points off the grains, and along the edge every hand and every wall does.
	float edge_in = deck.y - length(vec2(max(abs(at.x) - deck.x, 0.0), at.y));
	float rubbed = 0.40 * worn * (0.75 + 1.1 * patches);
	rubbed = max(rubbed, (0.30 + 0.35 * patches + 0.18 * ends) * (1.0 - smoothstep(0.001, 0.013 + 0.012 * ends, edge_in)));
	// The marks of heels, across the deck.
	float heel = smoothstep(0.70, 0.86, cloud(vec2(at.x * 150.0, at.y * 17.0) + 9.0)) * worn;
	rubbed = clamp(rubbed + 0.20 * heel, 0.0, 0.62);
	paint = mix(paint, vec3(0.262, 0.243, 0.228) * (1.0 + 0.9 * rise), rubbed);

	// The stripe. Its edge follows the grains, and a little of the spray went under the stencil.
	float off = length(vec2(max(abs(at.x) - stencil.x + stencil.y, 0.0), at.y)) - stencil.y;
	float edge = off - rise * 0.0016;
	float blur = 0.0003 + px * 0.6;
	float sprayed = 1.0 - smoothstep(-blur, blur, edge);
	float dust = pow(clamp(1.0 - off / 0.0045, 0.0, 1.0), 2.0) * 0.045 * (1.0 + 12.0 * max(rise, -0.08));
	sprayed = max(sprayed * (1.0 - worn * (0.16 - 0.5 * rise)), dust);
	paint = mix(paint, stripe.rgb * (0.86 + 0.9 * min(rise, 0.12)), clamp(sprayed, 0.0, 1.0));

	// The bolts.
	vec2 way = vec2(abs(abs(at.x) - bolts.x) - bolts.y, abs(at.y) - bolts.z);
	float far = length(way);
	float dent = (1.0 - smoothstep(HEAD, HEAD + 0.0032, far));
	paint *= 1.0 - 0.5 * dent;
	vec2 to_bolt = -way / max(far, 0.0001) * vec2(sign(at.x) * sign(abs(at.x) - bolts.x), sign(at.y));

	// The grit catches the light like the bumps it is.
	float step_ = 0.00012;
	vec2 slope = vec2(grit(at + vec2(step_, 0.0), px) - rise, grit(at + vec2(0.0, step_), px) - rise) * ((1.0 - 0.4 * worn) * 1.5);
	slope -= to_bolt * dent * 0.5;

	// A few grains are bright and lie their own way, so they flash as you move. A grain never gets smaller than a point of
	// the picture: it gets fainter instead. Most are dull, a few are bright, and those last to arm's length.
	float flash = 0.0;
	vec2 lie = vec2(0.0);
	for (int i = 0; i < 2; i++) {
		float cell = i == 0 ? 0.0013 : 0.0019;
		vec2 on = at / cell + float(i) * 7.3;
		vec2 id = floor(on);
		vec2 dice = vec2(speck(id + 5.0), speck(id + 61.0));
		vec2 d = (fract(on) - 0.25 - 0.5 * dice) * cell;
		float size = max(GLINT, px * 0.7);
		float bright = smoothstep(0.76, 1.0, speck(id + 23.0));
		bright *= bright * bright;
		float one = bright * exp(-dot(d, d) / (size * size)) * min(1.0, 3.5 * GLINT * GLINT / (size * size));
		if (one > flash) {
			flash = one;
			lie = (dice.yx - 0.5) * 1.6;
		}
	}
	flash *= (1.0 - smoothstep(0.0010, 0.0017, px)) * (1.0 - 0.7 * clamp(sprayed, 0.0, 1.0)) * (1.0 - 0.5 * worn);
	slope = mix(slope, lie, flash);
	paint = mix(paint, vec3(0.50, 0.50, 0.56), 0.36 * flash);

	mat3 to_eye = mat3(normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz), vec3(0.0),
			normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz));
	NORMAL = normalize(NORMAL - to_eye[0] * slope.x - to_eye[2] * slope.y);
	ALBEDO = paint * tint.rgb;
	// Seen flat along it, a thousand little faces shine back together.
	float graze = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO *= 1.0 + 0.7 * graze * (1.0 - clamp(sprayed, 0.0, 1.0));
	ROUGHNESS = mix(0.72 - 0.10 * ends, 0.3, flash);
	SPECULAR = mix(0.34, 0.7, flash);
}
