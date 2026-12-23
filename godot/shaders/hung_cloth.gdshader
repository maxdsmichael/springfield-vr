// Cloth held along one edge in the open air: a flag, the washing. It leans
// on the same breeze as the leaves, so one gust crosses the whole garden.
// lib/hung_cloth.gd cuts the sheets. UV.x is metres from the held edge and
// UV.y metres along it. UV2.x is how freely this piece moves.
// The mesh faces its own Z.
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/foliage_sway.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 wind = vec2(0.0);   // the storm's, m/s, on top of the breeze
uniform bool flies = false;      // out along X from a pole, not down from a line

// The film can start at any second, so everything here is a function of it.
vec3 hang(vec3 at, float s, float a, float give, mat4 model) {
	float t = film_seconds();
	mat3 turned = mat3(model);
	vec3 far = (model * vec4(at, 1.0)).xyz;
	// A gust reaches the hem a little after it reaches the pegs.
	vec3 air = foliage_breeze(far - s * vec3(.55, 0.0, .55), 1.0, 0.0, 0.0) * turned;
	vec3 gale = vec3(wind.x, 0.0, wind.y) * turned;
	// The gale may only change how far things go. In a rate it would be multiplied
	// by the whole time so far, and every change of it would be a jump.
	float force = length(wind);
	if (flies) {
		float pull = clamp(.52 + .30 * air.x + .06 * force, .12, 1.0);
		float swell = s / (s + .8);
		float beat = 2.35 * s - 4.1 * t;
		float flap = swell * (.24 * sin(beat + .55 * a) + .07 * sin(2.3 * beat - 1.6 * a + 1.0))
				+ .03 * s * sin(5.1 * s - 8.3 * t + 2.0 * a);
		// In light air the fly end sags and its folds run down from the hoist.
		float sag = mix(.40, .03, pull);
		vec3 to = at + vec3(-s * (.5 * sag * sag + .08), -sag * s * (.72 + .11 * s), flap * mix(1.25, .8, pull));
		vec2 lee = normalize(vec2(3.2, .5 * air.z) + gale.xz);
		to.xz = vec2(to.x * lee.x - to.z * lee.y, to.x * lee.y + to.z * lee.x);
		return to;
	}
	// Washing swings from its pegs and keeps its length. Its waves run along the
	// line, not along each piece, so what hangs in front of a sheet moves with it.
	float lean = give * (.14 * air.z + .05 * gale.z + .02 * sin(1.9 * t + 1.7 * at.x - 1.1 * s));
	lean = 1.25 * lean / (1.0 + abs(lean));
	float ripple = give * s * min(.030 + .009 * force, .058)
			* (sin(4.6 * s + 3.4 * at.x - 3.1 * t) + .6 * sin(2.7 * s - 6.1 * at.x - 4.3 * t));
	return at + vec3(give * .016 * s * air.x, s * (1.0 - cos(lean)), s * sin(lean) + ripple);
}

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + .055) / 1.055, vec3(2.4)), step(.04045, COLOR.rgb));
	}
	// Line, pegs and pole fittings share the mesh and stay still.
	if (UV2.x > 0.0) {
		const float e = .02;
		vec2 x = flies ? vec2(e, 0.0) : vec2(0.0, e);
		vec2 y = flies ? vec2(0.0, e) : vec2(-e, 0.0);
		vec3 at = hang(VERTEX, UV.x, UV.y, UV2.x, MODEL_MATRIX);
		vec3 u = hang(VERTEX + vec3(e, 0.0, 0.0), UV.x + x.x, UV.y + x.y, UV2.x, MODEL_MATRIX) - at;
		vec3 v = hang(VERTEX + vec3(0.0, e, 0.0), UV.x + y.x, UV.y + y.y, UV2.x, MODEL_MATRIX) - at;
		vec3 w = hang(VERTEX + vec3(0.0, 0.0, e), UV.x, UV.y, UV2.x, MODEL_MATRIX) - at;
		// The sewn folds turn with the sheet they are in.
		NORMAL = normalize(cross(v, w) * NORMAL.x + cross(w, u) * NORMAL.y + cross(u, v) * NORMAL.z);
		VERTEX = at;
	}
}

void fragment() {
	ALBEDO = COLOR.rgb * tint.rgb;
	ROUGHNESS = 1.0;
	// Thin cotton glows with the sun behind it.
	BACKLIGHT = ALBEDO * .42 * step(.001, UV2.x);
}
