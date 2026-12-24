// What cloth.gdshader and burnt_cloth.gdshader share. The second also leaves out what a fire has eaten;
// it is a program of its own, so whole cloth pays nothing for it.
uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);   // House.light darkens it with the room
uniform float lift = 0.008;                      // metres
uniform float damp = 0.0;
uniform vec2 cloth_size = vec2(0.0);
uniform vec4 burns[4];

void vertex() {
	VERTEX.y += lift;
}

void fragment() {
	// Forward+ can already flip a two-sided normal. Point the folds towards
	// the eye so ambient occlusion samples the room side of a curtain.
	if (OUTPUT_IS_SRGB ? !FRONT_FACING : dot(NORMAL, VIEW) < 0.0) {
		NORMAL = -NORMAL;
	}
	ALBEDO = texture(picture, UV).rgb * tint;
	// The marks are in the fabric's own coordinates so they bend with it.
	if (cloth_size.x > 0.0) {
		vec2 p = UV * cloth_size;
		float fray = 0.06 * sin(p.x * 335.0) * sin(p.y * 470.0) + 0.08 * sin(dot(p, vec2(87.0, 64.0)));
		for (int i = 0; i < 4; i++) {
			vec4 mark = burns[i];
			float d = length(p - mark.xy) / max(mark.z, 0.0001) + fray;
			if (mark.z > 0.0 && d < 0.94) {
				vec3 rim = vec3(0.49, 0.23, 0.10);
				vec3 core = mix(rim, vec3(0.088, 0.051, 0.065), mark.w);
				ALBEDO = (d > 0.70 ? rim : core) * tint;
			}
		}
	}
	ROUGHNESS = 1.0;
	if (damp > 0.0) {
		float hem = UV.y + .035 * sin(24.0 * UV.x) + .015 * sin(42.0 * UV.x);
		float wet = smoothstep(.95 - damp, 1.11 - damp, hem) * smoothstep(0.0, .12, damp);
		ALBEDO *= mix(vec3(1.0), vec3(.53, .57, .64), wet);
		ROUGHNESS -= .22 * wet;
	}
#ifdef BURNT
	vec4 burn = textureLod(burn_map, (UV * (weave - 1.0) + 0.5) / weave, 0.0);
	vec3 thread = ALBEDO;
	vec3 glow = vec3(0.0);
	if (!burn_away(burn, vec3(UV * span, 0.0), tint, thread, glow)) {
		discard;
	}
	ALBEDO = thread;
	EMISSION = glow;
#endif
}
