// One pass on the nearby boards. Project the cage in the lantern's own frame so the
// shadows lean with the handle and agree in both eyes. No shadow atlas or extra cameras.
shader_type spatial;
render_mode cull_back, specular_disabled;
#ifdef STUFF
#include "res://shaders/pc_stuff.gdshaderinc"
#endif

uniform vec3 wood : source_color;
uniform vec3 tint : source_color = vec3(1.0);
uniform mat4 world_to_globe;
uniform bool lit = true;

varying vec3 ray;
varying float incidence;

void vertex() {
#ifdef STUFF
	own = place(VERTEX, CUSTOM0);
#endif
	mat4 model_to_globe = world_to_globe * MODEL_MATRIX;
	ray = (model_to_globe * vec4(VERTEX, 1.0)).xyz;
	incidence = dot(-ray, mat3(model_to_globe) * NORMAL);
}

void fragment() {
	vec3 paint = wood;
#ifdef STUFF
	vec3 normal = NORMAL;
	stuff(paint, normal, VERTEX, VIEW, mat3(INV_VIEW_MATRIX));
	NORMAL = normal;
#endif
	ALBEDO = paint * tint;
	float d2 = dot(ray, ray);
	if (lit && incidence > 0.0 && d2 < 6.25) {
		float radius = max(length(ray.xz), 0.001);
		// Four corner stays, one wire hoop below the wick and the broad cap and foot.
		float bars = abs(abs(ray.x) - abs(ray.z)) / radius;
		float elevation = ray.y / radius;
		float clear = smoothstep(0.015, 0.16, bars);
		clear *= smoothstep(0.015, 0.10, abs(elevation + 0.325));
		clear *= 1.0 - smoothstep(0.68, 1.05, abs(elevation));
		float falloff = max(0.0, 1.0 - d2 * 0.16);
		float facing = clamp(incidence * inversesqrt(max(d2, 0.001)), 0.0, 1.0);
		// A broad amber fill stands in for the light bouncing off the surrounding timber.
		float direct = mix(0.10, 1.32, clear) * facing * falloff;
		float bounce = 0.46 * falloff * facing;
		float dusk = 1.16 - 0.95 * tint.r;
		EMISSION = paint * vec3(1.0, 0.88, 0.46) * (direct + bounce) * dusk;
	}
}
