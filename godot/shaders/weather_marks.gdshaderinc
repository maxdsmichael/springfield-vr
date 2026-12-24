#ifndef WEATHER_MARKS
#define WEATHER_MARKS
// Marks that rain and snow leave on the ground, for every paint in the house and the town that shows them.
// Nothing here may line up or come back in the same place: the eye finds a row of drops at once.
#include "res://shaders/dice.gdshaderinc"

// Rain comes in beats. Each beat throws a new handful of drops on a net of its own, turned and moved by chance:
// no two lie alike, and no drop strikes where one struck before. This is how the net of one beat lies: its turn,
// then its shift.
vec4 rain_net(float beat) {
	vec3 net = dice(vec2(beat, 3.0));
	return vec4(cos(net.x * TAU), sin(net.x * TAU), net.yz * 500.0);
}

// Where a spot on the ground, counted in cells, lies on that net. The headset's paint asks for it at its few
// corners, in vertex(), and not again for every pixel.
vec2 on_net(vec4 net, vec2 at) {
	return mat2(net.xy, vec2(-net.y, net.x)) * at + net.zw;
}

// The rings of one handful, from 0 to 1, at most one to a cell. A ring lives for one beat and starts at any time in
// its own. So this handful and the last are in sight, and as one fades the next fills up: ask for both.
// q: the spot on the net. age: beats since this handful began. reach: how wide a ring is at birth and at death.
// line: where its edge is full and where it ends. share: how many cells get a drop. trail: how far the wind draws
// an old ring out, turned like the net. All in cells.
float rain_rings(vec2 q, float age, vec2 reach, vec2 line, float share, vec2 trail) {
	vec2 cell = floor(q);
	vec3 own = dice(cell);
	// The far digits of the third die say when. They have nothing to do with the front ones, which say whether.
	age -= fract(own.z * 97.0);
	if (own.z > share || abs(age - 0.5) > 0.5) { return 0.0; }
	// Far enough from the edge of the cell for all of the ring that is still bright enough to see.
	float room = mix(reach.x, reach.y, 0.85);
	vec2 off = q - cell - mix(vec2(room), vec2(1.0 - room), own.xy) + trail * age;
	return (1.0 - smoothstep(line.x, line.y, abs(length(off) - mix(reach.x, reach.y, age)))) * (1.0 - age);
}

// The noise pictures are small and laid side by side. One alone comes back every few metres, and from a roof
// the ground looks like wallpaper. Two of them, turned against each other and of different size, do not.
const mat2 OTHER_WAY = mat2(vec2(0.904, 0.678), vec2(-0.678, 0.904));

// Two added up are too grey, and simply stretched they have too many extremes: bare holes in deep snow. Bent
// like this, the sum has as much of every shade as one picture, from 0 to 1.
float as_one(float sum) {
	float t = sum - 1.0;
	return 0.5 + t * (0.74 - 0.24 * t * t);
}

float two_ways(sampler2D noise, vec2 at) {
	return as_one(texture(noise, at).r + texture(noise, OTHER_WAY * at + vec2(0.37, 0.61)).r);
}

// The same, on the move. The clock starts again each hour, so both move a whole number of pictures an hour.
float two_ways(sampler2D noise, vec2 at, vec2 hourly, float hours) {
	return as_one(texture(noise, at - hourly * hours).r
			+ texture(noise, OTHER_WAY * at + vec2(0.37, 0.61) - round(OTHER_WAY * hourly) * hours).r);
}
#endif
