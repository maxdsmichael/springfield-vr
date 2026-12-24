// The cloud you ride through the opening in a headset. Solid puffs in the drawn clouds' own colours, lit
// from above in two tones, with a pen line round each.
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

#include "res://shaders/clouds.gdshaderinc"

uniform float hour = 13.2;
uniform float overcast = 0.0;
uniform float snow = 0.0;

varying flat vec3 top;
varying flat vec3 low;
varying flat vec3 ink;
varying flat float nib;

void vertex() {
	vec3 light = sky_weights(hour);
	vec3 a;
	vec3 b;
	vec3 c;
	cloud_palette(light, smoothstep(0.35, 1.0, overcast), a, b, c);
	top = mix(a, vec3(0.67, 0.82, 1.03) * (1.0 - 0.8 * light.z), snow * 0.58);
	low = mix(b, vec3(0.23, 0.37, 0.61) * (1.0 - 0.8 * light.z), snow * 0.58);
	ink = c;
	nib = sqrt(0.004 / length(MODEL_MATRIX[1].xyz));   // a line of about 2 mm on a puff of any size
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float up = (INV_VIEW_MATRIX * vec4(n, 0.0)).y;
	float soft = max(fwidth(up), 0.004);
	vec3 colour = mix(low * 1.02, top * 0.985, smoothstep(0.42 - soft, 0.42 + soft, up));
	float face = dot(n, VIEW);
	float edge = max(fwidth(face), 0.01);
	colour = mix(ink, colour, smoothstep(nib - edge, nib + edge, face));
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(colour, vec3(0.0))) : colour;
}
