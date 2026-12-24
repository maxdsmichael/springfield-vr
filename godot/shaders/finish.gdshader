// What a painted thing is made of, close up: enamel, rubber, grip tape, paper or vinyl. The colour comes
// from its corners, and their spare alpha says which finish. The grain is worked out in the thing's own
// space, so it stays put as a car drives or a board spins. Used on the PC build's cars and film props.
shader_type spatial;
#include "res://shaders/speck.gdshaderinc"

uniform bool srgb = true;        // the corners hold screen colours, not light
uniform bool tyre = false;       // a wheel about x: tread on its rim, ribs on its wall
uniform vec4 colour : source_color = vec4(1.0);   // a thing with no painted corners: its colour, and its finish as alpha
uniform vec4 tint : source_color = vec4(1.0);     // the room's light (house.gd sets it on things indoors)
uniform float fill = 0.0;        // 1: a cabin seen by its own colours, with no sun or shade on it
uniform float snow = 0.0;        // the town's weather (town/seasons/landscape.gd)
uniform float rain = 0.0;
uniform float wet = 0.0;         // stays after the rain while things dry
uniform float daylight = 0.0;    // how bright the sky is that the lacquer mirrors (town/main.gd). 0 indoors
uniform float cabin_end = 1.5;   // metres behind the middle: the foot of the rear window. No snow falls in front of it, under the roof

varying vec3 p;
varying vec3 n;
varying float up;

// Alpha: 1 enamel, .8 rubber, .6 grip tape, .4 paper, .2 vinyl.
void vertex() {
	p = VERTEX;
	n = NORMAL;
	up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
	if (srgb) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
	}
	COLOR *= colour;
}

void fragment() {
	vec3 paint = COLOR.rgb;
	float kind = COLOR.a;
	vec3 a = abs(n);
	vec2 at = a.y > 0.6 ? p.xz : (a.x > a.z ? p.zy : p.xy);
	float px = max(length(fwidth(at)), 0.00005);   // metres of the thing under one pixel: grain finer than that fades out
	float rough = 0.42;
	float shine = 0.5;
	float coat = 0.0;                // clear lacquer over the colour
	float damp = max(rain, wet);
	if (tyre) {
		float r = length(p.yz);
		float turn = atan(p.y, p.z);
		if (r > 0.226) {
			float wall = smoothstep(0.7, 0.9, a.x);
			float lug = abs(fract(turn * 5.0929 * 1.5 + abs(p.x) * 9.0) - 0.5) * 2.0;
			float groove = max(smoothstep(0.66, 0.84, lug), 1.0 - smoothstep(0.004, 0.009, abs(abs(p.x) - 0.034)));
			float rib = smoothstep(0.35, 0.65, abs(fract(turn * 9.549) - 0.5) * 2.0) * smoothstep(0.285, 0.292, r) * (1.0 - smoothstep(0.306, 0.312, r));
			float ring = 1.0 - smoothstep(0.0015, 0.004, abs(r - 0.262));
			float sharp = 1.0 - smoothstep(0.004, 0.02, px);
			paint = mix(paint * 1.35, paint * 0.45, groove * (1.0 - wall) * sharp);
			paint *= 1.0 + wall * sharp * (0.55 * rib + 0.5 * ring);
			paint = mix(paint, vec3(0.22, 0.20, 0.19), 0.30 * (1.0 - damp) * cloud(vec2(turn * 7.0, p.x * 30.0)));   // road dust
			rough = 0.9;
			shine = 0.2;
		} else {
			rough = 0.34;
		}
	} else if (kind > 0.9) {
		// Enamel: a breath of orange peel, and road film that thickens toward the sills.
		float film = 1.0 - smoothstep(0.24, 0.66, p.y + 0.10 * cloud(p.xz * 5.0 + p.y * 3.0));
		film *= smoothstep(0.35, 0.60, max(abs(p.x), abs(p.z)));   // not on a steering wheel, which has its own small space
		paint *= 1.0 + 0.035 * (cloud(at * 210.0) - 0.5) * (1.0 - smoothstep(0.002, 0.008, px));
		paint = mix(paint, vec3(0.36, 0.32, 0.29), film * 0.24 * (1.0 - 0.5 * damp));
		rough = mix(0.36, 0.78, film) - 0.14 * damp;
		coat = 1.0 - 0.8 * film * (1.0 - damp);
		coat *= smoothstep(0.04, 0.2, max(COLOR.r, max(COLOR.g, COLOR.b)));   // black trim is bare plastic
	} else if (kind > 0.7) {
		paint *= 0.94 + 0.12 * cloud(at * 160.0);
		rough = 0.88;
		shine = 0.2;
	} else if (kind > 0.5) {
		// Grip tape: black grit with the odd bright grain, worn paler where feet stand.
		float grit = speck(at * 720.0);
		float close = 1.0 - smoothstep(0.0014, 0.006, px);
		paint *= mix(1.0, 0.70 + 0.62 * grit + 1.3 * step(0.965, grit), close);
		paint = mix(paint, vec3(0.17, 0.16, 0.18), 0.45 * smoothstep(0.45, 0.8, cloud(at * vec2(9.0, 14.0))));
		rough = 0.97;
		shine = 0.15;
	} else if (kind > 0.3) {
		paint = kraft(paint, at, px);
		rough = 1.0;
		shine = 0.1;
	} else {
		// Vinyl: a pebbled skin.
		float pebble = cloud(at * 330.0) - 0.5;
		paint *= 1.0 + 0.15 * pebble * (1.0 - smoothstep(0.0015, 0.006, px)) + 0.07 * (cloud(at * 17.0) - 0.5);
		rough = 0.7;
	}
	if (snow > 0.0 && !tyre && kind > 0.9) {
		// It settles on the roof, bonnet and boot, and not in the cabin under the roof.
		float inside_cabin = step(abs(p.x), 0.79) * step(p.y, 1.40) * step(-1.0, p.z) * step(p.z, cabin_end);
		float lies = smoothstep(0.40, 0.80, up) * smoothstep(0.40, 0.62, p.y) * (1.0 - inside_cabin);
		float cover = smoothstep(0.25, 0.62, snow * 0.85 + 0.55 * (cloud(p.xz * 3.1) - 0.35) + 0.12 * (cloud(p.xz * 23.0) - 0.5));
		paint = mix(paint, vec3(0.80, 0.86, 0.96), lies * cover);
		rough = mix(rough, 0.95, lies * cover);
		coat *= 1.0 - lies * cover;
	}
	paint *= tint.rgb;
	// What the lacquer takes from the colour below, it gives back as sky: little from above, much along the panel.
	float along = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	vec3 bounce = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	vec3 sky = mix(vec3(0.16, 0.17, 0.21), mix(vec3(0.62, 0.80, 0.95), vec3(0.26, 0.53, 0.86), smoothstep(0.1, 0.9, bounce.y)), smoothstep(-0.12, 0.10, bounce.y));
	sky = mix(sky, vec3(0.42, 0.46, 0.53) * (0.4 + 0.6 * step(0.0, bounce.y)), rain) * daylight;
	coat *= smoothstep(0.0, 0.2, daylight);   // with no sky to mirror it is only a glare round a lamp
	coat *= (1.0 - fill) * (1.0 - smoothstep(0.2, 0.7, length(fwidth(n))));   // an edge under a pixel wide would sparkle
	ALBEDO = paint * (1.0 - fill);
	EMISSION = paint * fill + sky * coat * (0.015 + 0.22 * along) * tint.rgb;
	ROUGHNESS = rough;
	SPECULAR = shine * (1.0 - fill);
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = 0.14;
}
