// The laundry floor stays flush. The slots share a cut edge, but each eye
// looks past it at a slightly different patch of water below the casting.
shader_type spatial;

uniform vec4 tint : source_color = vec4(1.0);
uniform float fill : hint_range(0.0, 1.0) = 0.0;
uniform bool powered = true;
uniform bool pumping = false;

const vec3 INK = vec3(0.010, 0.005, 0.005);
const vec3 IRON = vec3(0.117, 0.155, 0.197);
const vec3 EDGE = vec3(0.41, 0.51, 0.57);

float inside(float d, float radius, float aa) {
	return 1.0 - smoothstep(radius - aa, radius + aa, d);
}

float slot(vec2 p, float reach) {
	return length(vec2(p.x - clamp(p.x, 0.106, reach), p.y));
}

vec3 well(vec2 p, float aa) {
	vec3 deep = vec3(0.009, 0.013, 0.025);
	if (fill <= 0.0) {
		return deep;
	}
	float stripe = p.x + 0.62 * p.y;
	float light = inside(abs(stripe - 0.21), 0.061, aa)
		+ inside(abs(stripe - 0.35), 0.021, aa);
	if (pumping && powered) {
		float wave = 21.0 * length(p) + 2.0 * atan(p.y, p.x + 0.00001) + TIME * 6.0;
		light = max(light * 0.42, smoothstep(0.72, 0.98, sin(wave)));
	}
	vec3 blue = mix(vec3(0.026, 0.19, 0.33), vec3(0.12, 0.59, 0.84), fill);
	blue = mix(blue, vec3(0.70, 0.95, 1.0), light * 0.72);
	return mix(deep, blue, smoothstep(0.0, 0.86, fill));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = max(0.001, 0.6 * max(length(dFdx(p)), length(dFdy(p))));
	if (r > 0.985) {
		discard;
	}

	// A rolled rim, a recessed joint and a broad, broken reflection.
	float band = p.x * 0.72 + p.y;
	vec3 lip = mix(EDGE, IRON * 0.47, smoothstep(-0.12, 0.12, band));
	vec3 face = IRON * (1.0 + 0.27 * inside(abs(band + 0.26), 0.21, aa));
	vec3 metal = mix(INK, lip, inside(r, 0.961, aa));
	metal = mix(metal, face * 1.25, inside(r, 0.931, aa));
	metal = mix(metal, INK, inside(r, 0.787, aa));
	metal = mix(metal, lip, inside(r, 0.757, aa));
	metal = mix(metal, face, inside(r, 0.736, aa));

	// Shorten the outer pairs of slots to follow the circular cutout.
	float row = clamp(round(p.y / 0.18), -3.0, 3.0) * 0.18;
	float reach = sqrt(0.62 * 0.62 - row * row);
	vec2 q = vec2(abs(p.x), p.y - row);
	float cut = slot(q, reach);
	metal = mix(metal, q.y > 0.0 ? EDGE : IRON * 0.48, inside(cut, 0.075, aa));
	metal = mix(metal, INK, inside(cut, 0.061, aa));
	vec2 slope = vec2(dot(VIEW, TANGENT), dot(VIEW, BINORMAL)) / max(0.32, dot(VIEW, NORMAL));
	vec2 below = p - slope * mix(0.17, 0.002, fill);
	vec2 throat = q - slope * vec2(sign(p.x), 1.0) * (1.0 - fill) * 0.032;
	float opening = inside(max(cut, slot(throat, reach)), 0.048, aa);
	metal = mix(metal, well(below, aa), opening);

	// Four inset hex heads and a brass ferrule around the pilot lamp.
	vec2 b = abs(p) - vec2(0.607);
	float hex = max(abs(b.y), dot(abs(b), vec2(0.866, 0.5)));
	metal = mix(metal, INK, inside(length(b), 0.069, aa));
	metal = mix(metal, lip, inside(hex, 0.049, aa));
	metal = mix(metal, EDGE * 0.59, inside(hex, 0.035, aa));
	vec2 lamp = p - vec2(0.0, 0.856);
	float bezel = length(vec2(max(abs(lamp.x) - 0.055, 0.0), lamp.y));
	metal = mix(metal, INK, inside(bezel, 0.077, aa));
	metal = mix(metal, vec3(0.70, 0.37, 0.086), inside(bezel, 0.061, aa));
	metal = mix(metal, INK, inside(bezel, 0.046, aa));
	float lens = inside(bezel, 0.032, aa);
	vec3 signal_colour = pumping ? vec3(1.0, 0.38, 0.037) : vec3(0.06, 0.72, 0.31);
	metal = mix(metal, powered ? signal_colour : vec3(0.041, 0.065, 0.055), lens);
	ALBEDO = metal * tint.rgb;
	EMISSION = powered ? signal_colour * lens * 0.65 : vec3(0.0);
	ROUGHNESS = mix(0.65, 0.28, opening * fill);
	SPECULAR = 0.20;
}
