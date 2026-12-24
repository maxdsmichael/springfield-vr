// ink.gdshader for paper that burns: no outline where the paper is gone.
shader_type spatial;
render_mode unshaded, cull_front, skip_vertex_transform;
#include "burn.gdshaderinc"

uniform float ink = 0.0035;
varying vec3 at;
varying vec3 out_way;

void vertex() {
	at = (burn_to * vec4(VERTEX, 1.0)).xyz;
	out_way = mat3(burn_to) * NORMAL;
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	float grow = ink * clamp(-v.z, 0.5, 4.0);
	v += n * grow;
	v += normalize(v - EYE_OFFSET) * grow;
	VERTEX = v;
}

void fragment() {
	if (burn_hole(burn_at(at, normalize(out_way)).b, at) > 0.44) {
		discard;
	}
	ALBEDO = vec3(0.10, 0.063, 0.063);
}
