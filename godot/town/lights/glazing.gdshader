// A single thin sheet. The reflected sky brightens towards grazing angles,
// leaving the room and its moving occupants visible from either side.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform float daylight = 1.0;
uniform bool camera_pass = false;

void fragment() {
	float c = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float grazing = pow(1.0 - c, 5.0);
	vec3 bounce = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float sky = smoothstep(-0.21, 0.32, bounce.y);
	vec3 horizon = mix(vec3(0.14, 0.20, 0.24), vec3(0.43, 0.74, 0.95), sky);
	vec3 reflection = mix(vec3(0.023, 0.038, 0.089), horizon, daylight);
	float stained = smoothstep(0.18, 0.30, COLOR.a);
	vec3 pigment = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = mix(reflection, pigment * mix(0.53, 1.0, daylight), stained * (1.0 - grazing));
	ALPHA = mix(mix(0.055 + sky * 0.039, COLOR.a, stained), mix(0.31, 0.58, stained), grazing);
	// The film camera flies through a classroom pane. Ease its reflection
	// out before the near plane slices it across the whole picture. Use
	// distance to the plane so the corners and centre clear together.
	if (camera_pass) {
		ALPHA *= smoothstep(0.09, 1.65, abs(dot(VERTEX, NORMAL)));
	}
}
