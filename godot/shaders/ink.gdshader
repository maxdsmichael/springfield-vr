// Inverted hull: the welded house copy, inflated along its normals, front faces culled.
// Catches silhouettes of curved things (couch, lamps) that have no sharp edge for line.gdshader.
shader_type spatial;
render_mode unshaded, cull_front;

uniform float ink = 0.0035;  // inflation per metre of view distance (set from the Outlines setting)

void vertex() {
	// Grows with distance up to 4 m so near lines stay visible, then stops growing, so far-away
	// small things (clocks, frames) get thinner lines instead of being swallowed by them.
	float d = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	float grow = ink * clamp(d, 0.5, 4.0);
	VERTEX += NORMAL * grow;
	// Then back away from the eye by as much, so the grown hull never comes nearer than the thing itself
	// and cannot poke through something just in front of it.
	vec3 eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	VERTEX += normalize(VERTEX - eye) * grow;
}

void fragment() {
	ALBEDO = vec3(0.10, 0.063, 0.063);
}
