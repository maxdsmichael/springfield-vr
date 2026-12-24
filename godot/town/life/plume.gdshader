// Chimney smoke, and steam from the street in the cold. One card for each pot, turned to the eye, with a
// row of round puffs drawn on it that run together into one cloud, as the clouds in the sky are drawn: a
// light crown, a shaded belly and an ink line. Steam has no line and you see the street through it.
shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, depth_prepass_alpha, specular_disabled, shadows_disabled;
#include "res://town/life/life.gdshaderinc"
#include "res://shaders/dice.gdshaderinc"

uniform bool steam = false;
const int PUFFS = 12;
varying vec2 spot;              // metres on the card, from the mouth of the pot
varying flat vec2 lean;         // how far the top is carried across the card, and how high it gets
varying flat float mine;
varying flat float lit;
varying flat float life;

void vertex() {
	float force = length(wind);
	float gale = smoothstep(.6, 12.0, force);
	mine = INSTANCE_CUSTOM.y;
	lit = turn_up(INSTANCE_CUSTOM.x);
	life = steam ? 5.6 : 14.0;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec2 to_eye = CAMERA_POSITION_WORLD.xz - root.xz;
	to_eye /= max(length(to_eye), .01);
	vec2 right = vec2(to_eye.y, -to_eye.x);
	vec2 drift = breeze(film_seconds() * .25, mine * 9.0) * (steam ? .5 + 1.6 * gale : 2.6 + 3.4 * gale);
	lean = vec2(dot(drift, right), steam ? 1.75 - .9 * gale : 4.7 - 2.6 * gale);
	float wide = steam ? .75 : 1.5;
	spot = vec2(mix(min(0.0, lean.x) - wide, max(0.0, lean.x) + wide, UV.x), mix(steam ? 0.0 : -.12, lean.y + wide * .9, 1.0 - UV.y));
	// What the wind carries towards you or away tips the card.
	vec2 flat_at = right * spot.x + to_eye * dot(drift, to_eye) * max(spot.y, 0.0) / lean.y;
	VERTEX = (VIEW_MATRIX * vec4(root + vec3(flat_at.x, spot.y, flat_at.y), 1.0)).xyz;
	NORMAL = mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0);
	if (lit <= 0.0) { VERTEX = vec3(0.0); }
}

// Below zero inside. Neighbours melt into each other a little, so the notches between them stay soft.
float join(float a, float b, float soft) {
	float h = max(soft - abs(a - b), 0.0) / soft;
	return min(a, b) - h * h * soft * .25;
}

void fragment() {
	float t = film_seconds() / life + mine * 7.0;
	float cloud = 9.0;
	float crown = 9.0;
	for (int i = 0; i < PUFFS; i++) {
		float turn = t + float(i) / float(PUFFS);
		// New dice for every puff: how late it leaves (up to half a beat), how large it is, to which side it goes.
		// With one beat and one number for all three they stood over each other like beads on a string.
		vec3 own = dice(vec2(floor(turn), float(i) + 100.0 * floor(mine * 300.0)));
		float late = .5 * own.x / float(PUFFS);
		float age = max(fract(turn) - late, 0.0);
		float r = steam ? .10 + .34 * age : .20 + .52 * age;
		r *= (.70 + .55 * own.y) * smoothstep(0.0, .06, age) * (1.0 - smoothstep(.52, 1.0 - late, age)) * lit;
		vec2 at = vec2(lean.x * age * age, lean.y * (steam ? pow(age, .82) : age * (.62 + .38 * age)) - (steam ? .05 : .16));
		at.x += (own.z - .5) * (steam ? .55 : 1.5) * age + .10 * age * sin(t * 9.0 + own.y * 20.0);
		if (r < .012) { continue; }
		cloud = join(cloud, length(spot - at) - r, .09);
		crown = join(crown, length(spot - at - r * vec2(.12, .44)) - r * .92, .09);
	}
	float px = max(length(fwidth(spot)) * .7, .002);
	if (cloud > px) { discard; }
	float top = 1.0 - smoothstep(-px, px, crown);
	if (steam) {
		ALBEDO = mix(vec3(.60, .66, .80), vec3(.90, .93, .98), top);
		ALPHA = .50 * (1.0 - smoothstep(-.14, .0, cloud)) * smoothstep(0.0, .25, spot.y) * (1.0 - smoothstep(.45, 1.0, spot.y / lean.y));
	} else {
		float pen = 1.0 - smoothstep(-px, px, -cloud - max(.022, px * .9));
		ALBEDO = mix(mix(vec3(.33, .36, .50), vec3(.60, .62, .71), top), vec3(.10, .12, .23), pen);
		ALPHA = 1.0 - smoothstep(-px, px, cloud);
	}
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += (LIGHT_IS_DIRECTIONAL ? .80 : .5) * ATTENUATION * LIGHT_COLOR / PI;
}
