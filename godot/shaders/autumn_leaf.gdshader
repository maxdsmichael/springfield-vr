// A folded blade with an ink edge, central vein and a narrow stem.
// The same opaque mesh serves every leaf in a yard, including airborne ones.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 daylight = vec3(1.0);
uniform float damp = 0.0;
varying vec3 pigment;
varying vec2 blade_plane;

void vertex() {
	// The second outline has rounded lobes. Mix in narrow leaves in the same draw.
	VERTEX.xz = mix(VERTEX.xz, UV2.xy, INSTANCE_CUSTOM.a);
	blade_plane = VERTEX.xz;
	float side = VERTEX.x > 0.0 ? 0.88 : 1.0;
	pigment = INSTANCE_CUSTOM.rgb * side;
}

void fragment() {
	float rim = smoothstep(0.89, 0.96, UV.x);
	float x = abs(blade_plane.x);
	float z = blade_plane.y;
	float rib = 1.0 - smoothstep(0.006, 0.021, x);
	// Two short veins branch out from each side of the midrib.
	float side = min(abs(z + 0.61 * x - 0.095), abs(z + 0.95 * x + 0.078));
	float fine = (1.0 - smoothstep(0.003, 0.012, side)) * (1.0 - smoothstep(0.10, 0.33, x));
	vec3 blade = pigment * (1.0 - max(0.34 * rib, 0.21 * fine));
	vec3 ink = vec3(0.18, 0.08, 0.055);
	ALBEDO = mix(blade, ink, rim) * daylight * (1.0 - 0.22 * damp);
}
