// Spaced beads with a short unbroken stream at the shower rose. Each
// jet runs at a slightly different phase along its own length in 3D.
shader_type spatial;
render_mode unshaded, shadows_disabled;
varying float seed;
varying float fall;

void vertex() {
	seed = INSTANCE_CUSTOM.r;
	fall = .5 - VERTEX.y;
	float bead = sin(55.0 * fall - 25.0 * TIME + 39.0 * seed);
	VERTEX.xz *= 1.0 + .3 * bead * fall;
}

void fragment() {
	float t = fall;
	float spacing = 7.0 + 7.5 * seed;
	float train = fract(spacing * (t - TIME * (.63 + .09 * seed)) + 21.0 * seed);
	float breakup = smoothstep(.04, .8, t);
	if (train < breakup * (.55 + .18 * seed)) { discard; }
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	float glint = smoothstep(.74, .96, train);
	ALBEDO = mix(vec3(.26, .63, .91), vec3(.95, .99, 1.0), clamp(.23 + .46 * edge + glint, 0.0, 1.0));
	ALPHA = .46 + .44 * glint;
}
