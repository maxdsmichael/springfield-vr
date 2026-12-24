// Paper once a flame has found it (lib/burn_skin.gd): its own paint, brown and then black towards the
// fire, a glowing edge, and nothing where it is gone. What is left curls up from the edge.
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "burn.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform vec3 paint : source_color = vec3(1.0);
uniform vec3 tint : source_color = vec3(1.0);   // the room's light (House.light)
uniform float corners = 0.0;                    // 1: its corners carry colours too

varying vec3 at;
varying vec3 out_way;

void vertex() {
	at = (burn_to * vec4(VERTEX, 1.0)).xyz;
	out_way = mat3(burn_to) * NORMAL;
	vec4 burn = burn_at(at, normalize(out_way));
	float curl = smoothstep(0.15, 1.0, burn.r);
	float lump = burn_lump(at * 9.0);
	VERTEX += inverse(mat3(burn_to)) * ((burn_thin * (0.012 + 0.02 * lump) + (vec3(lump) - 0.5) * 0.006) * curl);
}

void fragment() {
	vec3 c = texture(picture, UV).rgb * paint * mix(vec3(1.0), COLOR.rgb, corners) * tint;
	vec3 glow = vec3(0.0);
	if (!burn_away(burn_at(at, normalize(out_way)), at, tint, c, glow)) {
		discard;
	}
	ALBEDO = c;
	EMISSION = glow;
	ROUGHNESS = 1.0;
}
