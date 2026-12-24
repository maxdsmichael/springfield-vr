// Red holds the high boulevard lights, green the lower park globes.
uniform sampler2D lamps : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform vec4 lamp_uv;
uniform float lamplight = 0.0;      // how much of it shows: it grows with the dusk

// The baked pools are diffuse. Weathering adds the view-dependent
// glints from the nearest bulbs at their actual height on the hill.
vec3 street_light(vec3 p, vec3 eye, vec3 pigment) {
	vec2 uv = (p.xz - lamp_uv.xy) * lamp_uv.zw;
	float dist = length(p.xz - eye.xz);
	vec2 lamp_mask = textureLod(lamps, uv, clamp(.012 * dist - .35, 0.0, 2.0)).rg;
	float diffuse = max(lamp_mask.x, lamp_mask.y);
	vec3 amber = vec3(1.0, .58, .21);
	return amber * (pigment * .66 + .032) * diffuse * lamplight;
}
