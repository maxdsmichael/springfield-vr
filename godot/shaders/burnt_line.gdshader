// line.gdshader for paper that burns: no line where the paper is gone.
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform;
#include "burn.gdshaderinc"

uniform float width_px = 2.5;
varying vec3 at;

void vertex() {
	at = (burn_to * vec4(VERTEX, 1.0)).xyz;
	vec4 va = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 vb = MODELVIEW_MATRIX * vec4(CUSTOM0.xyz, 1.0);
	va.xyz -= normalize(va.xyz - EYE_OFFSET) * 0.003;
	vb.xyz -= normalize(vb.xyz - EYE_OFFSET) * 0.003;
	vec4 a = PROJECTION_MATRIX * va;
	vec4 b = PROJECTION_MATRIX * vb;
	vec2 d = (b.xy * a.w - a.xy * b.w) * VIEWPORT_SIZE;
	if (a.w < 0.001 && b.w >= 0.001) {
		a = mix(a, b, (0.001 - a.w) / (b.w - a.w));
	}
	vec2 n = length(d) > 1e-5 ? normalize(vec2(-d.y, d.x)) : vec2(0.0);
	a.xy += n * CUSTOM0.w * width_px / VIEWPORT_SIZE * a.w;
	POSITION = a;
}

void fragment() {
	if (burn_hole(burn_at(at, vec3(0.0)).b, at) > 0.44) {
		discard;
	}
	ALBEDO = vec3(0.10, 0.063, 0.063);
}
