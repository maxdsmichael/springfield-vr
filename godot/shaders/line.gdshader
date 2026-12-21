// Crease/border lines as screen-space strips. Each edge is a quad whose 4 vertices all know both ends:
// VERTEX = this end, CUSTOM0.xyz = other end, CUSTOM0.w = which side (+1/-1). See bake_ink.py.
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform;

uniform float width_px = 2.5;

// The two meshes of an outlined prop share one range. Keep the taper
// geometric so the surface stays opaque in both eyes, even in Compatibility.
uniform float ink_end = 0.0;

void vertex() {
	vec4 va = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 vb = MODELVIEW_MATRIX * vec4(CUSTOM0.xyz, 1.0);
	// Pull toward the eye so the line wins over the surface it lies on. A fixed 3 mm, not a share of the
	// distance: a share grows to centimetres across a room, and lines then show through whatever is just
	// in front of them (a curtain rod through its curtain).
	va.xyz -= normalize(va.xyz - EYE_OFFSET) * 0.003;
	vb.xyz -= normalize(vb.xyz - EYE_OFFSET) * 0.003;
	vec4 a = PROJECTION_MATRIX * va;
	vec4 b = PROJECTION_MATRIX * vb;
	// A long strip (the sidewalk) can cross behind an eye. Widening it there
	// flips its two sides and stretches the diagonal across the visible half.
	// Clip the centre line first. Each end runs this same code with a and b swapped.
	vec2 d = (b.xy * a.w - a.xy * b.w) * VIEWPORT_SIZE;
	if (a.w < 0.001 && b.w >= 0.001) {
		a = mix(a, b, (0.001 - a.w) / (b.w - a.w));
	}
	vec2 n = length(d) > 1e-5 ? normalize(vec2(-d.y, d.x)) : vec2(0.0);
	float width = width_px;
	if (ink_end > 0.0) {
		width *= 1.0 - smoothstep(0.5 * ink_end, 0.93 * ink_end, length(va.xyz));
	}
	a.xy += n * CUSTOM0.w * width / VIEWPORT_SIZE * a.w;
	POSITION = a;
}

void fragment() {
	ALBEDO = vec3(0.10, 0.063, 0.063);
}
