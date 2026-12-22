shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#include "res://shaders/film_clock.gdshaderinc"

uniform vec2 wind = vec2(0.0);

// Each clump starts inside a cooling tower's lip. Shrink it to nothing
// downwind before the next cycle starts. Both eyes see the same volume.
void vertex() {
	float age = fract(film_seconds() / 20.0 + INSTANCE_CUSTOM.x);
	float wave = 6.2831853 * (INSTANCE_CUSTOM.z + age);
	float radius = (1.9 + 2.6 * age) * smoothstep(0., .09, age) * (1. - smoothstep(.66, 1., age));
	VERTEX *= vec3(1.25, .85, 1.1) * radius * (.87 + .31 * INSTANCE_CUSTOM.w);
	// At the lip the steam still rises. A gale presses the high end
	// of both plumes down and carries it in the direction of the rain.
	float speed = length(wind);
	float gale = smoothstep(0.6, 12.0, speed);
	vec2 drift = mix(vec2(16.0, 0.0), wind * (29.0 / max(1.0, speed)), gale);
	VERTEX.xz += drift * age * age + vec2(sin(wave) * 1.35,
		cos(wave) * 1.07 + age * (INSTANCE_CUSTOM.y - .5) * 6.);
	VERTEX.y += age * (21.0 - gale * 8.0) - 1.9;
}

void fragment() {
	ALBEDO = mix(vec3(.62, .67, .78), vec3(.95, .96, 1.), smoothstep(-.4, .28, NORMAL.y));
	ROUGHNESS = 1.;
}
