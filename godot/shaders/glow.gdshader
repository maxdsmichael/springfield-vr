// A thing that glows by itself: a lit lamp's shade or bulb (godot/behaviours/lamp.gd). Unshaded, so the
// sun and the room's lights don't touch it: with the room dark it stands out, as the TV picture does.
// It is the thing's own colour, pushed toward warm lamplight.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D picture : source_color, hint_default_white, filter_nearest;   // its own palette texture, if it has one
uniform vec4 colour : source_color = vec4(1.0);                                  // and its own colour
uniform vec4 light : source_color = vec4(1.0, 0.93, 0.62, 1.0);                  // lamplight
uniform float glow = 0.6;                                                         // how far toward lamplight

void fragment() {
	vec3 own = texture(picture, UV).rgb * colour.rgb;
	ALBEDO = min(mix(own, light.rgb, glow) * 1.15, vec3(1.0));
}
