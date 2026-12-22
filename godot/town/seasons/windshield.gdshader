// The blades and beads live on the raked glass. Time since the last pass
// through each point gives a clear fan that gradually fills again.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/film_clock.gdshaderinc"

uniform bool snow;
uniform bool fast;

float seed(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(.1031, .1030, .0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec2 p = vec2((UV.x - .5) * 1.55, (1.0 - UV.y) * .697);
	float time = film_seconds();
	float phase = mod(time * (fast ? 7.8 : 4.1), TAU);
	float swing = .93 - .85 * cos(phase);
	vec2 axis = vec2(cos(swing), sin(swing));
	float blade = 0.;
	float age = TAU;
	for (int i = 0; i < 2; ++i) {
		vec2 local = p - vec2(float(i) * .737 - .672, .005);
		float along = dot(axis, local);
		float across = abs(dot(vec2(-axis.y, axis.x), local));
		if (along >= 0. && along < .65) {
			float width = along > .129 ? .009 : .005;
			blade = max(blade, 1. - smoothstep(width - .001, width + .001, across));
		}
		float r = length(local);
		if (r < .019) {
			blade = 1.;
		}
		if (r < .65 && r > .129 && local.y > 0.) {
			float angle = atan(local.y, local.x);
			if (angle >= .08 && angle <= 1.78) {
				float pass = acos(clamp((.93 - angle) / .85, -1., 1.));
				age = min(age, min(mod(phase - pass, TAU), mod(phase + pass, TAU)));
			}
		}
	}
	// Stagger columns as well as jittering within each cell. In the close-up
	// the whole windscreen fills the frame and even a faint grid shows.
	vec2 grid = p * vec2(49., 34.);
	grid.y += seed(vec2(floor(grid.x), 7.));
	vec2 cell = floor(grid);
	float n = seed(cell);
	float cycle = time * (.33 + .79 * n) + 23. * n;
	float drip = fract(cycle);
	float k = seed(cell + vec2(31., floor(cycle)));
	float radius = .035 + .121 * k * k;
	vec2 q = fract(grid) - vec2(.16 + .68 * n, .46 + .36 * k - .30 * drip * drip);
	q.y *= snow ? 1.42 : 1.12;
	float wet = smoothstep(.6, 5.4, age) * smoothstep(.05, .27, drip) * (1. - smoothstep(.68, .95, drip));
	float bead = (1. - smoothstep(radius * .48, radius, length(q))) * wet;
	vec3 colour = snow ? vec3(.93, .96, 1.) : mix(vec3(.09, .22, .42), vec3(.80, .91, 1.), smoothstep(-.02, .035, q.y));
	ALBEDO = mix(colour, vec3(.009, .012, .021), blade);
	ALPHA = max((snow ? .86 : .58) * bead, blade);
}
