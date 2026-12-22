// What every small living or moving thing in town shares: flat paint in two tones with a drawn edge,
// the sunlight of the trees, and how it comes and goes.
#include "res://shaders/film_clock.gdshaderinc"

uniform float present = 1.0;    // 0 nobody is out, 1 everybody is. Each one leaves or arrives in its own turn
uniform vec2 wind = vec2(0.0);
uniform float dull = 0.0;       // wet paint is darker

varying vec3 up;

float roll(float a, float b) {
	return fract(sin(a * 127.1 + b * 311.7) * 43758.5453);
}

// This one's share of a change that runs through the whole crowd, 0 gone to 1 here.
float turn_up(float mine) {
	return clamp((present * 1.35 - mine) / .35, 0.0, 1.0);
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + .055) / 1.055, vec3(2.4)), step(.04045, c));
}

// The breeze never quite stops. `mine` puts each thing at its own moment of it.
vec2 breeze(float t, float mine) {
	float force = length(wind);
	vec2 way = normalize(mix(vec2(.86, .51), wind / max(force, .01), smoothstep(.2, 1.5, force)));
	float veer = (.38 - .22 * smoothstep(1.0, 8.0, force)) * sin(t * .37 + mine) + .11 * sin(t * 1.9 + mine * 2.3);
	return mat2(vec2(cos(veer), sin(veer)), vec2(-sin(veer), cos(veer))) * way;
}

vec3 cel(vec3 paint, vec3 n, float facing, float rim) {
	float tone = n.y + .35 * n.x;
	float soft = max(fwidth(tone), .01);
	paint = mix(paint * vec3(.62, .64, .74), paint, smoothstep(-.18 - soft, -.18 + soft, tone));
	float edge = 1.0 - smoothstep(.30 - fwidth(facing), .30 + fwidth(facing), facing);
	return paint * (1.0 - .62 * edge * rim) * (1.0 - .28 * dull);
}
