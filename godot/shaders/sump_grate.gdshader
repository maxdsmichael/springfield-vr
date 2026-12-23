// What is under the iron cover of the laundry sump (lib/pc_shapes/waterworks.gd draws the cover): a dark pit, seen
// through the slots. Each eye looks past their edges at a slightly different patch of water below. The lens of the pilot
// lamp is part of the same mesh.
shader_type spatial;

uniform vec4 tint : source_color = vec4(1.0);
uniform float fill : hint_range(0.0, 1.0) = 0.0;
uniform bool powered = true;
uniform bool pumping = false;

const float UNIT = 0.19;                            // metres
const vec3 INK = vec3(0.010, 0.005, 0.005);
const vec3 WALL = vec3(0.034, 0.043, 0.054);        // the sides of a slot

varying vec3 at;

void vertex() {
	at = VERTEX / UNIT;
}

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
	vec2 p = at.xz;
	if (p.y > 0.8) {
		vec3 lens = !powered ? vec3(0.041, 0.065, 0.055) : pumping ? vec3(1.0, 0.38, 0.037) : vec3(0.06, 0.72, 0.31);
		ALBEDO = lens * tint.rgb;
		EMISSION = powered ? lens * 0.65 : vec3(0.0);
		ROUGHNESS = 0.2;
		SPECULAR = 0.5;
	} else {
		// The rows of slots follow the round edge of the plate.
		float aa = max(0.001, 0.6 * max(length(dFdx(p)), length(dFdy(p))));
		float row = clamp(round(p.y / 0.18), -3.0, 3.0) * 0.18;
		float reach = sqrt(0.62 * 0.62 - row * row);
		vec2 q = vec2(abs(p.x), p.y - row);
		vec3 eye = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz * mat3(MODEL_MATRIX);
		vec2 slope = eye.xz / max(0.32, eye.y);
		vec2 below = p - slope * mix(0.17, 0.002, fill);
		vec2 throat = q - slope * vec2(sign(p.x), 1.0) * (1.0 - fill) * 0.032;
		float opening = inside(max(slot(q, reach), slot(throat, reach)), 0.048, aa);
		ALBEDO = mix(length(p) > 0.73 ? INK : WALL, well(below, aa), opening) * tint.rgb;
		ROUGHNESS = mix(0.65, 0.28, opening * fill);
		SPECULAR = 0.20;
	}
}
