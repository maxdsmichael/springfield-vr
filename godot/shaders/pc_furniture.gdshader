// The furniture library stores finish and transmission in the two UV channels.
// One draw, including brass, enamel, rubber and fabric on the same part.
shader_type spatial;
#include "res://shaders/soft_dent.gdshaderinc"
#include "res://shaders/soft_flop.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0);
uniform bool powered = false;
instance uniform float coil_heat = 0.0;
instance uniform vec4 toast_tint = vec4(1.0);

void vertex() {
	dent(VERTEX, NORMAL);
	soften(VERTEX, NORMAL);
}

void fragment() {
	float polish = 1.0 - UV.x;
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float window = smoothstep(0.88, 1.0, dot(ray, vec3(-0.55, 0.35, 0.758)));
	vec3 shine = vec3(0.79, 0.88, 1.0) * polish * polish *
		(0.24 * window + 0.19 * fresnel + 0.035 * max(ray.y, 0.0));
	ALBEDO = (COLOR.rgb * toast_tint.rgb + shine) * tint.rgb;
	ROUGHNESS = UV.x;
	SPECULAR = 0.19 + polish * 0.46;
	if (powered) {
		float light = UV.y * UV.y;
		EMISSION = light * (COLOR.rgb * vec3(1.6, 1.27, 0.89) + vec3(0.12, 0.04, 0.01));
	} else if (coil_heat > 0.0) {
		// The orange centre lingers as the bright yellow dies away.
		float heat = UV.y * coil_heat;
		EMISSION = vec3(1.55, .28 * heat, .035 * heat) * heat;
	}
}
