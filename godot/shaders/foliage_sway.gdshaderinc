// How leaves move, for anything planted. Nothing here needs the processor
// while the garden is left alone. lib/foliage_touch.gd fills the globals.
#include "res://shaders/film_clock.gdshaderinc"

// Four places where something is in the leaves, or has just left them.
// push: xyz the middle in the world, w how far it reaches (0 when unused).
// lean: xyz which way the leaves were dragged, in metres, w seconds since
// it let go. While it is still in there that stays at 0.
global uniform vec4 foliage_push_0;
global uniform vec4 foliage_lean_0;
global uniform vec4 foliage_push_1;
global uniform vec4 foliage_lean_1;
global uniform vec4 foliage_push_2;
global uniform vec4 foliage_lean_2;
global uniform vec4 foliage_push_3;
global uniform vec4 foliage_lean_3;

vec3 foliage_shove(vec3 world, vec4 push, vec4 lean) {
	if (push.w <= 0.0) {
		return vec3(0.0);
	}
	vec3 out_from = world - push.xyz;
	float away = length(out_from * vec3(1.0, .6, 1.0)) / push.w;
	// Leaves further off let go a moment later.
	float age = max(lean.w - .05 * away, 0.0);
	float ring = exp(-3.1 * age) * cos(12.5 * age);
	// Aside and down, as under a knee. Pushed straight out from the middle,
	// the plant swells up like a balloon instead.
	vec2 aside = out_from.xz / (length(out_from.xz) + .4 * push.w);
	float near = 1.0 - smoothstep(.1, 1.0, away);
	return ring * (push.w * near * vec3(.42 * aside.x, -.34, .42 * aside.y)
			+ lean.xyz * (1.0 - smoothstep(.5, 2.6, away)));
}

vec3 foliage_touched(vec3 world) {
	return foliage_shove(world, foliage_push_0, foliage_lean_0)
			+ foliage_shove(world, foliage_push_1, foliage_lean_1)
			+ foliage_shove(world, foliage_push_2, foliage_lean_2)
			+ foliage_shove(world, foliage_push_3, foliage_lean_3);
}

// A light air that never quite stops. `bough` is how far whole branches
// travel in metres, `leaf` how far one blade shivers and `grain` how
// quickly the shiver changes from one blade to the next.
vec3 foliage_breeze(vec3 world, float bough, float leaf, float grain) {
	float t = film_seconds();
	// Slow swells cross the garden, so one bush stirs before its neighbour.
	float swell = (.5 + .5 * sin(t * .83 - dot(world.xz, vec2(.42, .27))))
			* (.7 + .3 * sin(t * .31 + world.x * .11));
	float rock = sin(t * 2.1 + dot(world, vec3(1.3, -.7, 1.1)));
	float cross_wise = sin(t * 1.47 + dot(world, vec3(-.9, .5, 1.7)));
	vec2 sway = vec2(.82, .57) * (swell + .38 * rock) + vec2(-.57, .82) * .34 * cross_wise;
	vec3 shiver = sin(t * vec3(6.3, 7.9, 5.4) + (world.yzx * 1.3 + world.zxy) * grain);
	return bough * vec3(sway.x, 0.0, sway.y) + leaf * (.35 + swell) * shiver;
}

// A tree's crown, held by the forks at its foot. The snow lying on it
// uses the same motion, so neither shows through the other.
vec3 foliage_crown(vec3 world) {
	return foliage_touched(world)
			+ foliage_breeze(world, .075 * smoothstep(1.7, 4.6, world.y), .016, 6.5);
}
