// Curl in world space so both eyes see the same rising wisps.
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
#include "res://shaders/dice.gdshaderinc"
instance uniform float humidity = 0.0;
instance uniform float shower = 0.0;
varying float fade;
varying float height;

void vertex() {
	float phase = INSTANCE_CUSTOM.r;
	height = clamp(VERTEX.y / .30 + .5, 0.0, 1.0);
	float turn = TIME * (.26 + .12 * fract(phase * 7.3)) + phase;
	float t = fract(turn);
	// Every wisp that rises is a new one: it curls its own way and leaves the water at another spot.
	vec3 own = dice(vec2(floor(turn), floor(phase * 997.0)));
	float spin = TAU * own.x + t * 3.7 + VERTEX.y * 7.0;
	float size = .54 + .66 * t;
	VERTEX.xz *= size;
	VERTEX.x += .052 * sin(spin) + .06 * t;
	VERTEX.z += .036 * cos(spin + t * 2.0);
	VERTEX.y *= 1.0 + .55 * t;
	VERTEX.y += .12 + t * (.47 + shower * .65);
	VERTEX.xz += (own.yz - .5) * vec2(.12, .10);
	fade = smoothstep(.0, .20, t) * (1.0 - smoothstep(.55, 1.0, t));
}

void fragment() {
	float middle = sin(3.14159265 * height);
	float soft = smoothstep(.16, .96, abs(dot(NORMAL, VIEW))) * middle * middle;
	ALBEDO = vec3(.91, .97, 1.0);
	ALPHA = .20 * humidity * fade * soft;
}
