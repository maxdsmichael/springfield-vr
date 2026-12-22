// Birds that wheel over the roofs all day, too far off to be more than wings. The instance stands at the
// middle of its flock's round and its first column is the radius. Custom: the flock, the bird, two of luck.
shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, specular_disabled, shadows_disabled;
#include "res://town/life/life.gdshaderinc"

void vertex() {
	float flock = INSTANCE_CUSTOM.x;
	float t = film_seconds();
	float here = turn_up(INSTANCE_CUSTOM.y);
	float gone = 1.0 - here;
	float round = MODEL_MATRIX[0].x;
	// The whole flock flies one slow lopsided loop. Each bird trails and wanders in it.
	float hand = flock < .5 ? 1.0 : -1.0;
	float turn = hand * (t * 5.2 / round + flock * 50.0 - INSTANCE_CUSTOM.y * 9.0 / round);
	float reach = round * (1.0 + .22 * sin(turn * 2.0 + flock * 9.0)) + 5.0 * sin(t * .31 + INSTANCE_CUSTOM.z * 20.0);
	vec3 at = MODEL_MATRIX[3].xyz + vec3(cos(turn) * reach, 3.0 * sin(turn * 3.0 + flock) + 2.4 * sin(t * .43 + INSTANCE_CUSTOM.w * 30.0), sin(turn) * reach);
	vec2 out_ = vec2(cos(turn), sin(turn));
	vec2 way = vec2(-out_.y, out_.x) * hand;
	at += vec3(out_.x, .5, out_.y) * gone * gone * 220.0;
	// A few strokes, then a glide with the wings held up a little.
	float beat = smoothstep(-.1, .5, sin(t * (.55 + .3 * INSTANCE_CUSTOM.z) + INSTANCE_CUSTOM.w * 40.0));
	float lift = mix(.16, .10 + .75 * sin(t * (7.0 + 1.6 * INSTANCE_CUSTOM.z) + INSTANCE_CUSTOM.w * 9.0), max(beat, step(here, .999)));
	vec3 p = VERTEX;
	float span = abs(p.x) / .72;
	p.y += lift * span * (.80 - .36 * span) - .10 * span * span;
	float bank = -.35 * hand;     // it leans into the turn
	p.xy = mat2(vec2(cos(bank), sin(bank)), vec2(-sin(bank), cos(bank))) * p.xy;
	mat3 stand = mat3(vec3(way.y, 0.0, -way.x), vec3(0.0, 1.0, 0.0), vec3(way.x, 0.0, way.y));
	VERTEX = (VIEW_MATRIX * vec4(at + stand * p * (1.3 + .3 * INSTANCE_CUSTOM.w) * smoothstep(0.0, .2, here), 1.0)).xyz;
	up = vec3(0.0, 1.0, 0.0);
	NORMAL = mat3(VIEW_MATRIX) * up;
	COLOR.rgb = to_linear(COLOR.rgb);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
}
