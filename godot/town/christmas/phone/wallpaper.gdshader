// SpringBell uses the same hand-placed cloud drawings as the opening and
// the sky over town. The handset only repaints when its contents change.
shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/clouds.gdshaderinc"

uniform float hour = 15.4;
uniform bool messages = false;

vec3 billow(vec3 sky, vec2 position, vec2 centre, float half_width, float which,
		float pixel, vec3 top, vec3 shade, vec3 ink) {
	vec2 p = (position - centre) * vec2(1., -1.) / half_width;
	if (abs(p.x) >= 1. || abs(p.y) >= .5) { return sky; }
	float footprint = pixel / half_width;
	vec4 paint = cloud_paint(cloud_field(p, which, footprint), footprint, .77, top, shade, ink);
	return mix(sky, sqrt(max(paint.rgb, vec3(0.))), paint.a);
}

void fragment() {
	vec3 w = sky_weights(hour);
	vec3 top, shade, ink;
	cloud_palette(w, 0., top, shade, ink);
	vec2 p = UV * vec2(400., 720.);
	float pixel = max(fwidth(p.x), fwidth(p.y));
	vec3 noon = mix(vec3(.135,.481,.851), vec3(.62,.84,.98), UV.y);
	vec3 evening = mix(vec3(.29,.34,.64), vec3(1.,.62,.40), UV.y);
	vec3 dark = mix(vec3(.045,.08,.23), vec3(.18,.28,.55), UV.y);
	vec3 sky = mix(mix(noon, evening, w.y), dark, w.z);
	// Leave most of the phone empty. The clouds enter from outside the bezel.
	if (messages) {
		sky = billow(sky,p,vec2(397.,187.),119.,1.,pixel,top,shade,ink);
		sky = billow(sky,p,vec2(-30.,456.),184.,4.,pixel,top,shade,ink);
	} else {
		sky = billow(sky,p,vec2(-25.,149.),118.,6.,pixel,top,shade,ink);
		sky = billow(sky,p,vec2(406.,525.),138.,1.,pixel,top,shade,ink);
		sky = billow(sky,p,vec2(36.,672.),238.,0.,pixel,top,shade,ink);
	}
	COLOR = vec4(sky, 1.);
}
