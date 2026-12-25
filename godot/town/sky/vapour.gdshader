shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#include "res://shaders/film_clock.gdshaderinc"

uniform vec2 wind = vec2(0.0);
varying float up;

// Cohesive at the mouth, then expanding into separate lobes downwind.
// Every clump shrinks away before being recycled inside the lip.
void vertex() {
	float age = fract(film_seconds() / 25.0 + INSTANCE_CUSTOM.x);
	float wave = 6.2831853 * (INSTANCE_CUSTOM.z + age);
	float radius = (6.0 + 11.0 * age) * smoothstep(.0, .073, age) * (1. - smoothstep(.64, 1., age));
	vec3 puff = vec3(1.13, .86, 1.);
	VERTEX *= puff * radius * (.88 + .21 * INSTANCE_CUSTOM.w);
	// Steam scatters light across its neighbouring lobes. Keep their
	// undersides soft without blending two sorted layers over each eye.
	NORMAL = normalize(NORMAL / puff + vec3(0., .57, 0.));
	up = NORMAL.y;
	float speed = length(wind);
	float gale = smoothstep(.6, 12., speed);
	vec2 drift = mix(vec2(27., 0.), wind * (72. / max(1., speed)), gale);
	// The flow still leaves the lip vertically in a gale.
	VERTEX.xz += drift * age * age + vec2(sin(wave) * 1.6,
			cos(wave) * 1.3 + age * (INSTANCE_CUSTOM.y - .5) * 15.);
	VERTEX.y += age * (62. - gale * 24. * age) - 4.9;
}

void fragment() {
	ALBEDO = mix(vec3(.68, .74, .85), vec3(.95, .97, 1.), smoothstep(-.55, .55, up));
	ROUGHNESS = 1.;
}
