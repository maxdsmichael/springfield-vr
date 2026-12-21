// Positions are measured in radii around the contact. The mesh follows the
// surface, so even the fringe stays on the same side of a curved or thin prop.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

// Visible fraction, accumulated heat, how readily the surface chars, seed.
instance uniform vec4 burn = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec3 coal : source_color = vec3(0.096, 0.065, 0.076);
uniform vec3 brown : source_color = vec3(0.35, 0.18, 0.09);
uniform vec3 singe : source_color = vec3(0.66, 0.36, 0.145);
uniform vec3 ash : source_color = vec3(0.31, 0.28, 0.30);
varying vec3 contact;

void vertex() {
	contact = VERTEX;
	// Overlapping strokes keep their dark cores above each other's rims.
	// The small variation breaks ties between coincident triangles.
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float centre = max(0.0, 1.0 - length(contact.xy));
	v.xyz -= normalize(v.xyz) * (0.0007 + 0.0013 * centre + 0.00018 * burn.y + 0.000075 * burn.w);
	POSITION = PROJECTION_MATRIX * v;
}

float grain(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise_at(vec2 p) {
	vec2 i = floor(p);
	vec2 t = fract(p);
	t *= t * (3.0 - 2.0 * t);
	return mix(mix(grain(i), grain(i + vec2(1, 0)), t.x),
			mix(grain(i + vec2(0, 1)), grain(i + vec2(1, 1)), t.x), t.y);
}

void fragment() {
	float dist = length(contact);
	if (dist > burn.x || abs(contact.z) > length(contact.xy) + 0.003) {
		discard;
	}
	// Keep the mottling fixed as heat travels outward. The core darkens first,
	// with warm brown bands on wood and cooler grey soot on glass and metal.
	vec2 p = contact.xy + burn.w * 7.0;
	float lump = noise_at(p * 4.0);
	float grit = noise_at(p * 22.0);
	float d = dist / burn.x + 0.25 * (lump - 0.5) + 0.12 * (grit - 0.5);
	float speck = grain(floor(p * 48.0));
	if (d > 0.84 && (d > 0.97 || speck < 0.91 || grit < 0.48)) {
		discard;
	}
	vec3 edge = mix(ash, singe, burn.z);
	vec3 body = mix(ash * 0.66, brown, burn.z);
	float dark = burn.y + 0.14 * (grit - 0.5);
	vec3 soot = mix(body, coal, smoothstep(0.04, 0.90, dark));
	if (d > 0.37 + 0.31 * dark) {
		soot = mix(edge, body, 0.18 + 0.64 * burn.y);
	}
	if (d > 0.78 || (dark > 0.66 && grit > 0.78 && speck > 0.65)) {
		soot = mix(body, coal, 0.68);
	}
	ALBEDO = soot;
}
