// A single thin sheet. The reflected sky brightens towards grazing angles,
// leaving the room and its moving occupants visible from either side.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform float daylight = 1.0;
uniform vec3 sky_low = vec3(0.30, 0.58, 0.90);    // the sky of the hour, as the puddles have it
uniform vec3 sky_high = vec3(0.05, 0.24, 0.62);
uniform bool camera_pass = false;
instance uniform float supply = 1.0;    // the lamps behind coloured glass have power (windows.gd)

void fragment() {
	float c = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float grazing = pow(1.0 - c, 5.0);
	vec3 bounce = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float sky = smoothstep(-0.21, 0.32, bounce.y);
	// Under the horizon the glass sees the street. Its shade is the sky's, darker.
	vec3 reflection = mix(sky_low * 0.36, mix(sky_low * 1.15, sky_high, smoothstep(0.25, 0.95, bounce.y)), sky);
	float stained = smoothstep(0.18, 0.30, COLOR.a);
	vec3 pigment = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = mix(reflection, pigment * mix(0.53 * mix(0.25, 1.0, supply), 1.0, daylight), stained * (1.0 - grazing));
	ALPHA = mix(mix(0.055 + sky * 0.039, COLOR.a, stained), mix(0.31, 0.58, stained), grazing);
	// The film camera flies through a classroom pane. Ease its reflection
	// out before the near plane slices it across the whole picture. Use
	// distance to the plane so the corners and centre clear together.
	if (camera_pass) {
		ALPHA *= smoothstep(0.09, 1.65, abs(dot(VERTEX, NORMAL)));
	}
}
