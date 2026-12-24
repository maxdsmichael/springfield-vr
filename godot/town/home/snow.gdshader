// What a shovel does to the snow at number 742. Untouched snow is painted on the ground here as it is all
// over town (outdoors.gdshader), so this sheet leaves it alone: no edge can show at the lot line.
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/weather_marks.gdshaderinc"

uniform sampler2D scrapes : filter_nearest, repeat_disable;
uniform sampler2D drifts : filter_linear_mipmap, repeat_enable;
uniform float fallen;
uniform float ceiling;
uniform bool snowed_in;
uniform float share = 1.0;     // how much of the snowfall has not melted yet
varying float cleared;         // 0 untouched, 1 down to the ground
varying float heap;            // metres of snow drawn above the ground
varying float worked;          // a shovel or a throw has shaped it. Wind alone leaves no edges
varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
	vec2 track = textureLod(scrapes, UV, 0.0).rg;
	float whole = min(fallen, ceiling);
	float left = clamp(fallen - track.r, 0.0, ceiling);
	cleared = whole > 0.0 && UV2.x != 0.0 ? 1.0 - left / whole : 0.0;
	// UV2: how open the spot is to the sky, and how far it is inside the lot and from a walk.
	float deep = snowed_in ? left * abs(UV2.x) * UV2.y : 0.0;
	heap = (deep + track.g) * share;
	worked = clamp(cleared * 8.0 + track.g * 60.0, 0.0, 1.0);
	float wind = textureLod(drifts, ground * vec2(.057, .081), 0.0).r;
	VERTEX.y += .004 + heap + min(heap, .15) * (wind - .5) * .24;
	NORMAL = vec3(0.0, 1.0, 0.0);
	if (COLOR.a < .9) {        // a lawn in winter, as outdoors.gdshader has it
		COLOR.rgb = mix(COLOR.rgb, vec3(.62, .64, .56), .83);
	}
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + .055) / 1.055, vec3(2.4)), step(.04045, COLOR.rgb));
	}
}

void fragment() {
	float field = two_ways(drifts, ground * vec2(.057, .081)) * .78 + texture(drifts, ground * vec2(.25, .48)).r * .22;
	bool snowy = heap > mix(.006, .021, smoothstep(.35, .83, field));
	if (!snowy && cleared < .5) { discard; }
	vec3 paint = COLOR.rgb;
	if (snowy) {
		float slope = fwidth(heap) / max(length(fwidth(ground)), .001);
		// The same marks as the snow round it (outdoors.gdshader), so a deep drift has no outline.
		float px = max(length(fwidth(ground)) * .7, .0005);
		paint = mix(vec3(.62, .74, .90), vec3(.96, .98, 1.0), smoothstep(.40, .43 + px * .1, field))
				* (1.0 - .22 * worked * smoothstep(.045, .45, slope));
	} else if (cleared < .68) {
		paint = vec3(.52, .62, .78);     // the cut edge of the snow, in its own shade
	}
	ALBEDO = paint;
	ROUGHNESS = 1.0;
	SPECULAR = .32;
}
