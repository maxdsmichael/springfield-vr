// Low mist: wide soft cards that turn to face you and fade before you walk into them.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/film_clock.gdshaderinc"
#include "res://town/terrain/ground.gdshaderinc"
#include "res://town/weather/weathering.gdshaderinc"

uniform float amount = 0.0;
uniform vec3 tint = vec3(0.6, 0.7, 0.8);
varying flat float seed;
varying flat float fade;

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	vec3 at = MODEL_MATRIX[3].xyz;
	// It wanders a few metres and comes back, on whole waves an hour.
	float t = film_seconds() * TAU / 3600.0;
	at.xz += vec2(sin(t * 34.0 + seed * 40.0), cos(t * 27.0 + seed * 23.0)) * 2.4;
	vec2 to_eye = CAMERA_POSITION_WORLD.xz - at.xz;
	float dist = length(to_eye);
	to_eye /= max(dist, 0.01);
	float wide = 7.0 + 6.0 * INSTANCE_CUSTOM.y;
	float tall = 1.1 + 1.3 * INSTANCE_CUSTOM.z;
	fade = smoothstep(3.0, 11.0, dist) * (1.0 - smoothstep(120.0, 190.0, dist)) * amount;
	vec3 right = vec3(to_eye.y, 0.0, -to_eye.x);
	VERTEX = at - MODEL_MATRIX[3].xyz + right * VERTEX.x * wide + vec3(0.0, (VERTEX.y + 0.42) * tall, 0.0);
	if (fade < 0.004) { VERTEX = vec3(0.0); }
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float drift = film_seconds() * 42.0 / 3600.0;
	float lump = texture(blobs, vec2(p.x * 0.34 + seed * 7.0 + drift, seed)).r;
	// A rounded top edge, as a painted bank of mist has, and a foot that melts into the ground.
	float top = (0.25 + 0.75 * lump) * sqrt(max(0.0, 1.0 - p.x * p.x));
	float body = 1.0 - smoothstep(top * 0.55, top, p.y);
	body *= smoothstep(0.0, 0.30, p.y) * (1.0 - smoothstep(0.35, 1.0, abs(p.x)));
	ALBEDO = tint;
	ALPHA = body * fade * 0.42;
}
