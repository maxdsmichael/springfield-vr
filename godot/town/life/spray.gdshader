// A lawn sprinkler's fan: strings of drops thrown up from a brass bar that rocks from side to side,
// and the dark ring they leave on the grass.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://town/life/life.gdshaderinc"
#include "res://shaders/dice.gdshaderinc"

uniform vec3 water = vec3(.70, .85, .97);
varying float along;
varying flat float string_no;
varying flat float mine;
varying flat float flow;

void vertex() {
	float t = film_seconds();
	vec3 root = MODEL_MATRIX[3].xyz;
	mine = INSTANCE_CUSTOM.x;
	flow = turn_up(mine);
	string_no = UV2.x;
	along = UV.y;
	if (UV2.x > 90.0) {
		// The ring grows as the lawn soaks, and stays under the fan.
		VERTEX = mix(root, VERTEX, smoothstep(0.0, 1.0, flow));
	} else {
		float rock = .72 * sin(t * .55 + mine * 20.0);
		float fan = (UV2.x / 8.0 - .5) * .66;
		// Sideways along the bar, and over with the rocking.
		vec3 way = vec3(sin(fan) * cos(rock), cos(fan) * cos(rock), sin(rock));
		float speed = 4.4 * flow;      // lands on the ring and not on the porch
		float air = 2.0 * way.y * speed / 9.8;
		float s = along * air;
		vec3 p = vec3((UV2.x / 8.0 - .5) * .26, .10, 0.0) + way * speed * s - vec3(0.0, 4.9 * s * s, 0.0);
		vec3 at = root + mat3(MODEL_MATRIX) * p;
		at.xz += wind * .05 * along * along;
		vec3 toward = mat3(MODEL_MATRIX) * (way * speed - vec3(0.0, 9.8 * s, 0.0));
		vec3 side = normalize(cross(toward, CAMERA_POSITION_WORLD - at) + vec3(.0001));
		VERTEX = at + side * (UV.x - .5) * (.020 + .016 * along) * step(.01, flow);
	}
}

void fragment() {
	if (string_no > 90.0) {
		ALBEDO = vec3(.05, .16, .08);
		ALPHA = .30 * flow * (1.0 - smoothstep(.80, .92, along + .05 * sin(UV.x * TAU * 5.0) + .03 * sin(UV.x * TAU * 11.0)));
	} else {
		// Solid by the bar, then beads that come apart as they fly. Each has a length and a place of its own in
		// its string and each string its own start, or the fan is a net of dots, the same on every lawn.
		float beads = along * 15.0 - film_seconds() * 4.6 + 9.0 * roll(string_no, mine);
		vec3 own = dice(vec2(floor(beads), string_no + 20.0 * floor(mine * 300.0)));
		float cut = mix(1.0, .27 + .30 * own.x, smoothstep(.05, .5, along));
		beads = fract(beads) - (1.0 - cut) * own.y;
		vec2 drop = vec2(UV.x * 2.0 - 1.0, (beads / cut * 2.0 - 1.0) * step(cut, .9));
		ALBEDO = mix(water, vec3(1.0), .7 * step(length(drop - vec2(-.2, .3)), .45));
		ALPHA = .85 * (1.0 - smoothstep(.65, 1.0, length(drop))) * (1.0 - smoothstep(.95, 1.0, along));
	}
	if (ALPHA < .01) { discard; }
}
