shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// Each clump starts inside a cooling tower's lip. Shrink it to nothing
// downwind before the next cycle starts. Both eyes see the same volume.
void vertex() {
	float age = fract(TIME / 20.0 + INSTANCE_CUSTOM.x);
	float wave = 6.2831853 * (INSTANCE_CUSTOM.z + age);
	float radius = (1.9 + 2.6 * age) * smoothstep(0., .09, age) * (1. - smoothstep(.66, 1., age));
	VERTEX *= vec3(1.25, .85, 1.1) * radius * (.87 + .31 * INSTANCE_CUSTOM.w);
	VERTEX += vec3(age * age * 16. + sin(wave) * 1.35, age * 21. - 1.9,
		cos(wave) * 1.07 + age * (INSTANCE_CUSTOM.y - .5) * 6.);
}

void fragment() {
	ALBEDO = mix(vec3(.62, .67, .78), vec3(.95, .96, 1.), smoothstep(-.4, .28, NORMAL.y));
	ROUGHNESS = 1.;
}
