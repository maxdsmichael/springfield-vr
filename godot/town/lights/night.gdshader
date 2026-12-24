// The lit panes behind the windows, the porch lamps and the bright shop signs, one mesh for a district.
// The alpha byte is each pane's own number. By the hour it says when somebody there comes home, and when
// they go to bed. The highest numbers are the shops with their signs, and the porch lamps: they come on
// one after another before it is dark and burn until morning.
shader_type spatial;
render_mode unshaded;
#include "res://shaders/film_clock.gdshaderinc"

uniform float hour = 23.2;
uniform vec4 porch_hours;      // windows.gd, PORCH
uniform vec4 shop_hours;       // and SHOP
varying flat vec3 glow;

float own(float a, float b) {
	return fract(sin(a * 91.7 + b * 47.3) * 43758.5453);
}

void vertex() {
	glow = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + .055) / 1.055, vec3(2.4)), step(.04045, COLOR.rgb));
	float mine = COLOR.a;
	float porch = floor(mine * 255.0 + .5) - 251.0;     // 0 to 3
	float shop = porch + 11.0;                          // 0 to 9
	if (shop > -.5) {
		float evening = mod(hour + 12.0, 24.0);
		vec4 hours = porch > -.5 ? porch_hours : shop_hours;
		float turn = porch > -.5 ? porch : shop;
		if (evening < hours.x + hours.y * turn || evening > hours.z + hours.w * turn) { VERTEX = vec3(0.0); }
	} else {
		float t = film_seconds();
		// Count the evening from noon, so midnight does not break it in two.
		float late = mod(hour + 12.0, 24.0);
		float home = 5.3 + 1.7 * own(mine, 1.0);          // 17:20 to 19:00
		float bed = 10.4 + 3.2 * own(mine, 2.0);          // 22:24 to 01:36
		if (own(mine, 3.0) < .16) { bed = 24.0; }         // somebody always forgets one
		float early = 16.9 + 1.5 * own(mine, 4.0);        // and gets up before it is light
		float on = max(step(home, late) * step(late, bed), step(early, late) * step(.45, own(mine, 5.0)));
		// People move about the house. One room in six goes dark for a while, then comes back.
		if (own(mine, 6.0) < .17) {
			float beat = fract(t / (70.0 + 110.0 * own(mine, 7.0)) + mine * 9.0);
			on *= 1.0 - smoothstep(.0, .002, beat) * (1.0 - smoothstep(.30, .302, beat));
		}
		// A television: blue, and never still.
		if (own(mine, 8.0) < .09) {
			float cut = own(floor(t * 1.7 + mine * 50.0), mine);
			glow = mix(vec3(.10, .20, .42), vec3(.34, .52, .80), cut);
		}
		if (on < .004) { VERTEX = vec3(0.0); }
		glow *= on;
	}
}

void fragment() {
	ALBEDO = glow;
}
