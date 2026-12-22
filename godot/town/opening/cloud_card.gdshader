// One drawn cloud on a flat card, for the opening. All the cards are one MultiMesh, back to front.
// INSTANCE_CUSTOM: which drawing, how far the air has faded it, and where it is in its slow breath.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

#include "res://shaders/clouds.gdshaderinc"

uniform vec3 air : source_color = vec3(0.4, 0.72, 0.96);
uniform float hour = 13.2;
uniform float overcast = 0.0;
uniform float snow = 0.0;
uniform float film_time = 0.0;   // the film's own clock, so a frame always looks the same

varying flat vec3 which;
varying flat vec3 top;
varying flat vec3 low;
varying flat vec3 ink;
varying flat vec3 haze;
varying flat float nib;

void vertex() {
	which = INSTANCE_CUSTOM.xyz;
	vec3 a;
	vec3 b;
	vec3 c;
	vec3 light = sky_weights(hour);
	cloud_palette(light, smoothstep(0.35, 1.0, overcast), a, b, c);
	top = mix(a, vec3(0.67, 0.82, 1.03) * (1.0 - 0.8 * light.z), snow * 0.58);
	low = mix(b, vec3(0.23, 0.37, 0.61) * (1.0 - 0.8 * light.z), snow * 0.58);
	ink = c;
	haze = mix(air, low, max(overcast, 1.0 - light.x));
	// The pen keeps nearly the same width on the screen, however close the lens comes.
	float away = -(VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).z;
	nib = clamp(pow(0.6 * max(away, 0.01) / length(MODEL_MATRIX[1].xyz), 0.75), 0.1, 1.0);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 0.5 - UV.y);
	float px = max(length(dFdx(p)), length(dFdy(p)));
	p += 0.0055 * sin(p.yx * vec2(7.0, 5.0) + film_time * vec2(0.9, 0.7) + which.z);
	vec4 paint = cloud_paint(cloud_field(p, which.x, px), px, nib, top, low, ink);
	vec3 colour = mix(paint.rgb, haze, which.y);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(colour, vec3(0.0))) : colour;
	ALPHA = paint.a;
}
