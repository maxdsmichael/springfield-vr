// Red holds the high boulevard lights, green the lower park globes.
uniform sampler2D lamps : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform vec4 lamp_uv;
uniform bool lamps_on = false;

vec3 street_light(vec3 p, vec3 eye, vec3 pigment, float wet, float ripple) {
	vec2 uv = (p.xz - lamp_uv.xy) * lamp_uv.zw;
	float dist = length(p.xz - eye.xz);
	vec2 pool = textureLod(lamps, uv, clamp(.012 * dist - .35, 0.0, 2.0)).rg;
	float diffuse = max(pool.x, pool.y);
	vec3 amber = vec3(1.0, .58, .21);
	vec3 wash = amber * (pigment * .66 + .032) * diffuse;
	// A reflected sight line crosses each row of bulbs at its own
	// height. Both eyes use the same pools, including on the curb.
	vec2 ray = p.xz - eye.xz;
	float reach = 1.0 - smoothstep(9.0, 21.0, dist);
	if (wet > 0.0 && reach > 0.0 && eye.y > p.y) {
		vec2 slope = ray / max(eye.y - p.y, .18);
		slope += vec2(.20, -.13) * ripple;
		vec2 high_uv = uv + lamp_uv.zw * slope * 4.06;
		vec2 low_uv = uv + lamp_uv.zw * slope * 3.32;
		float high = textureLod(lamps, high_uv, 0.0).r;
		float low = textureLod(lamps, low_uv, 0.0).g;
		float streak = max(high, low);
		// Rough paving spreads the reflection along the line of sight.
		// Sample the stronger globe only and keep the centre bright.
		vec2 mid = high > low ? high_uv : low_uv;
		vec2 spread = lamp_uv.zw * slope * .68;
		vec2 trail = textureLod(lamps, mid - spread, 0.0).rg + textureLod(lamps, mid + spread, 0.0).rg;
		float tail = high > low ? trail.r : trail.g;
		float shine = .86 * pow(streak, 6.0) + .16 * tail * tail;
		wash += vec3(1.0, .66, .34) * wet * reach * shine;
	}
	return wash;
}
