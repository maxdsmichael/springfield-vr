// Trees, bushes and the skyline share one yard surface. Only tree
// swatches change with the season. Colour alpha says what kind of plant.
shader_type spatial;
render_mode specular_disabled, cull_disabled;
#include "res://shaders/foliage_sway.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.);
uniform vec2 wind = vec2(0.);
varying vec3 point;
varying vec3 axis;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bool shrub = COLOR.a < 0.25;
	point = world * (shrub ? 3.3 : COLOR.a < 0.75 ? 0.38 : 1.0);
	axis = MODEL_NORMAL_MATRIX * NORMAL;
	float gale = length(wind);
	// A shrub is held at the level of the lawn and stores its flutter in alpha.
	vec3 move;
	if (shrub) {
		float held = smoothstep(-.30, .16, world.y);
		move = held * foliage_touched(world)
				+ foliage_breeze(world, held * .030, COLOR.a * .055 * (1.0 + .22 * gale), 21.0);
	} else {
		move = foliage_crown(world) * (1.0 + .1 * gale);
	}
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + .055) / 1.055, vec3(2.4)), step(.04045, COLOR.rgb));
	}
	if (gale > .5) {
		// Flex the tips and keep the base still at the level of the lawn.
		float bend = shrub ? .15 * smoothstep(-.27, .54, world.y) : smoothstep(1.85, 6.45, world.y);
		float phase = film_seconds() * 2.7 - world.y * .63 + world.x * .42 + world.z * .35;
		vec2 flex = wind * (.014 + .0065 * sin(phase) + .0024 * sin(phase * 2.7));
		flex += vec2(-wind.y, wind.x) * (.0038 * sin(phase * 1.57));
		move.xz += bend * flex;
		move.y -= bend * dot(flex, flex) * .36;
	}
	VERTEX += move;
}

void fragment() {
	// Both faces of a blade belong to the same round bough. Without this
	// the backs turn from the sun and speckle the lit side.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 n = normalize(axis);
	vec3 q = point * 8.0;
	float width = max(length(dFdx(point)), length(dFdy(point)));
	vec3 curl = sin(q + .63 * sin(1.47 * q.zxy + q.yzx));
	float dapple = 0.15 * (curl.x + curl.y + curl.z);
	float paint = n.y + dapple * (1.0 - smoothstep(.04, .22, width));
	float aa = clamp(fwidth(paint), .03, .25);
	float sun = smoothstep(.54 - aa, .54 + aa, paint);
	float low = 1.0 - smoothstep(-.31 - aa, -.31 + aa, paint);
	vec3 leaf = COLOR.rgb * tint.rgb;
	leaf *= mix(vec3(1.0), vec3(.52, .72, .85), low);
	leaf *= mix(vec3(1.0), vec3(1.49, 1.23, 1.0), sun);
	float rim = smoothstep(.04, .22, abs(dot(NORMAL, VIEW)));
	leaf *= mix(.40, 1.0, rim);
	ALBEDO = leaf;
	EMISSION = leaf * .23;
	ROUGHNESS = 1.;
}
