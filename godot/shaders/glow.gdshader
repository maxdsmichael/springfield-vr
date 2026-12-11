// A thing that glows by itself: a lit lamp's shade or bulb (godot/behaviours/lamp.gd). Unshaded, so the
// sun and the room's lights don't touch it: with the room dark it stands out, as the TV picture does.
// Uses a transmitted-light gradient from the internal bulb position + grazing rim so shades have rich
// 3D glowing warmth instead of flat uniform tan.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D picture : source_color, hint_default_white, filter_nearest;   // its own palette texture, if it has one
uniform vec4 colour : source_color = vec4(1.0);                                  // and its own colour
uniform vec4 light : source_color = vec4(1.0, 0.93, 0.62, 1.0);                  // incandescent warm lamplight
uniform float glow = 0.60;                                                        // base transmitted glow share
uniform vec3 bulb_local = vec3(0.0);                                             // local coords of bulb core inside shade
uniform float bulb_radius = 0.24;

varying vec3 v_pos;
varying vec3 v_norm;

void vertex() {
	v_pos = VERTEX;
	v_norm = NORMAL;
}

void fragment() {
	vec3 own = texture(picture, UV).rgb * colour.rgb;
	float near_bulb = 1.0 - smoothstep(0.02, max(bulb_radius, 0.08), length(v_pos - bulb_local));
	float rim = 1.0 - abs(dot(normalize(v_norm), normalize(VIEW)));
	float share = clamp(glow + near_bulb * 0.28 + rim * 0.10, 0.0, 0.96);
	vec3 warm = mix(own, light.rgb, share);
	ALBEDO = min(warm * (1.06 + near_bulb * 0.22), vec3(1.0));
}
