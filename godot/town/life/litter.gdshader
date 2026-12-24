// Petals in spring and leaves in autumn, from the trees that stand along a street to its gutter.
// Lying pieces stay where they are. Loose ones fall from the crown, or skip along the kerb in the wind.
shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled;
#include "res://town/life/life.gdshaderinc"

uniform bool petals = false;
varying flat float bright;

vec3 autumn(float s) {
	return s < .22 ? vec3(.725, .396, .180) : s < .47 ? vec3(.847, .275, .176) : s < .74 ? vec3(.929, .447, .20) : vec3(1.0, .796, .286);
}

// COLOR: r swatch, g phase, b size of a loose one's journey. a: part 0 lies, 1 falls, 2 skips along x.
void vertex() {
	float mine = INSTANCE_CUSTOM.x;
	float t = film_seconds();
	float part = floor(COLOR.a * 10.0 + .5);
	vec3 centre = MODEL_MATRIX[3].xyz;
	float near = 1.0 - smoothstep(26.0, 37.0, distance(CAMERA_POSITION_WORLD, centre));
	vec3 root = vec3(UV.x, 0.0, UV.y);
	vec3 p = VERTEX - root;
	if (part < .5 && INSTANCE_CUSTOM.y == 0.0) {
		// The heaps along a kerb are one mesh. Each leaf lies a little to one side, so no two heaps are alike.
		root.x += .8 * (roll(COLOR.g * 9.0, mine) - .5);
	}
	float force = length(wind);
	mat3 world = mat3(MODEL_MATRIX);
	if (part > .5) {
		float pace = part < 1.5 ? (petals ? .11 : .15) : .13 + .010 * min(force, 12.0);
		float clock = t * pace * (.8 + .5 * COLOR.b) + COLOR.g + mine * 7.0;
		float age = fract(clock);
		float again = floor(clock);
		float spin = age * (petals ? 13.0 : 17.0) + COLOR.g * 40.0;
		mat2 roll_over = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin)));
		float grown = smoothstep(0.0, .08, age) * (1.0 - smoothstep(.93, 1.0, age));
		vec2 blow = breeze(t * .2, mine) * (.55 + .16 * min(force, 9.0));
		if (part < 1.5) {
			// Down from a new place in the crown each time, swinging wide on the way.
			float turn = TAU * roll(COLOR.g * 9.0, again);
			root.xz = vec2(cos(turn), sin(turn)) * sqrt(roll(again, COLOR.r)) * INSTANCE_CUSTOM.z;
			float drop = 1.0 - age;
			root.y = drop * INSTANCE_CUSTOM.y + .02;
			root.xz += vec2(sin(spin * .5), cos(spin * .37)) * .30;
			root += vec3(blow.x, 0.0, blow.y) * age * 1.8 * world;
			p.xy = roll_over * p.xy;
			grown *= .9;
		} else {
			// A leaf by the kerb gets up, runs a few metres, trips and lies still before it runs on.
			float go = age + .055 * sin(age * TAU * 3.0);
			root.x += (go - .5) * 6.5 * sign(dot(blow, world[0].xz) + .001);
			root.y = abs(sin(go * 21.0)) * .13 * (1.0 - age) * step(.05, cos(age * TAU * 3.0) + .6) + .012;
			root.z += .16 * sin(go * 9.0 + mine * 20.0);
			p.yz = roll_over * p.yz;
		}
		p *= grown;
	}
	// Only what lies is pressed flat by the wet, and nothing skips along then.
	p *= part > 1.5 ? 1.0 - step(.2, dull) : 1.0;
	p *= near * smoothstep(0.0, 1.0, turn_up(fract(COLOR.g * 3.0 + mine)));
	VERTEX = root + p;
	up = normalize(world * NORMAL);
	float s = fract(INSTANCE_CUSTOM.w + (COLOR.r - .5) * .55);
	COLOR.rgb = to_linear(petals ? mix(vec3(.96, .58, .73), vec3(1.0, .88, .92), COLOR.r) : autumn(s) * (.86 + .22 * COLOR.b));
	bright = COLOR.r;
}

void fragment() {
	ALBEDO = COLOR.rgb * (1.0 - .28 * dull);
	EMISSION = ALBEDO * .05;
	ROUGHNESS = 1.0;
}

void light() {
	float lit = LIGHT_IS_DIRECTIONAL ? .82 : clamp(dot(NORMAL, LIGHT) * .5 + .5, 0.0, 1.0);
	DIFFUSE_LIGHT += lit * mix(.3, 1.0, ATTENUATION) * LIGHT_COLOR / PI;
}
