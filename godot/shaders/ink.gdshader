// Inverted hull: the welded house copy, inflated along its normals, front faces culled.
// Catches silhouettes of curved things (couch, lamps) that have no sharp edge for line.gdshader.
shader_type spatial;
render_mode unshaded, cull_front, skip_vertex_transform;

uniform float ink = 0.0035;  // inflation per metre of view distance (set from the Outlines setting)

// The two meshes of an outlined prop share one range. Keep the taper
// geometric so the surface stays opaque in both eyes, even in Compatibility.
uniform float ink_end = 0.0;

void vertex() {
	// Grows with distance up to 4 m so near lines stay visible, then stops growing, so far-away
	// small things (clocks, frames) get thinner lines instead of being swallowed by them.
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	float grow = ink * clamp(-v.z, 0.5, 4.0);
	if (ink_end > 0.0) {
		grow *= 1.0 - smoothstep(0.5 * ink_end, 0.93 * ink_end, length(v));
	}
	v += n * grow;
	// Then back away from the rendering eye by as much, so the grown hull never comes nearer than the thing itself.
	v += normalize(v - EYE_OFFSET) * grow;
	VERTEX = v;
}

void fragment() {
	ALBEDO = vec3(0.10, 0.063, 0.063);
}
