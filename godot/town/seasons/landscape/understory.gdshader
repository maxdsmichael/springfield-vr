shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/film_clock.gdshaderinc"

uniform vec2 wind = vec2(0.);
uniform float rain = 0.;

void vertex() {
	float seed = INSTANCE_CUSTOM.x;
	float t = film_seconds();
	vec3 centre = MODEL_MATRIX[3].xyz;
	float scale = 1. - smoothstep(25., 37., distance(CAMERA_POSITION_WORLD, centre));
	if (COLOR.a < .9) {
		// One curl around the stem, then a short skip near the ground.
		float phase = fract(t * (.12 + .08 * COLOR.a) + COLOR.a + seed);
		float spin = phase * 16. + seed * 30.;
		float lift = (1. - phase) * INSTANCE_CUSTOM.y;
		vec2 roll = vec2(cos(spin), sin(spin));
		vec3 p = VERTEX - vec3(UV.x, 0., UV.y);
		p.xy = mat2(roll, vec2(-roll.y, roll.x)) * p.xy;
		p *= scale * smoothstep(0., .12, phase) * (1. - smoothstep(.90, 1., phase));
		VERTEX = p + vec3(UV.x + roll.x * .43, lift, UV.y + sin(spin * .62) * .45);
		vec2 push = wind * (.52 * phase / (1. + .16 * length(wind)));
		VERTEX.xz += (vec3(push.x, 0., push.y) * mat3(MODEL_MATRIX)).xz;
	} else {
		if (VERTEX.y > .04) {
			VERTEX.x += VERTEX.y * sin(3. * t + seed * 7.) * (.06 + .018 * length(wind));
		}
		VERTEX = mix(vec3(UV.x, 0., UV.y), VERTEX, scale);
	}
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + .055) / 1.055, vec3(2.4)), step(.04045, COLOR.rgb));
	}
}

void fragment() {
	ALBEDO = COLOR.rgb * (1. - .27 * rain);
	EMISSION = ALBEDO * .09;
	ROUGHNESS = .97;
}
