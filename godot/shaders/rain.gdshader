shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/rain_cover.gdshaderinc"
#include "res://shaders/dice.gdshaderinc"

uniform vec3 travel;
uniform float gust;
uniform float light = 1.0;
uniform bool snow = false;
uniform bool detailed = false;
varying float strength;
varying float spin;

void vertex() {
	// A periodic field in world space. Only its edges wrap as the head
	// moves. Both eyes see the very same streaks, even on a snap turn.
	vec4 seed = INSTANCE_CUSTOM;
	spin = 0.0;
	// A sparser field reaches past the front window even when seen
	// through the TV-room arch. Both fields fade before they wrap.
	bool far_field = (INSTANCE_ID % 4) == 0;
	float radius = far_field ? 15.0 : 8.0;
	float below = far_field ? 5.0 : 3.0;
	vec3 span = vec3(radius * 2.0, 9.0, radius * 2.0);
	vec3 focus = MODEL_MATRIX[3].xyz;
	float speed = 0.84 + seed.w * 0.32;
	vec3 at = seed.xyz * span + travel * speed - focus;
	// Back at the top, a drop falls somewhere else. It never strikes the same spot over and over. Its place
	// also has nothing left to do with its size, light and sway, or whole sheets of flakes would swing as one.
	at.xz += dice(vec2(float(INSTANCE_ID), floor(at.y / span.y))).xy * span.xz;
	vec3 offset = mod(at, span) - vec3(radius, below, radius);
	if (snow) {
		float phase = seed.z * 30.0 + TIME * (1.2 + seed.w);
		offset.xz += vec2(sin(phase), cos(phase * 0.63)) * 0.18;
		if (detailed) {
			spin = seed.x * 53.0 + TIME * (seed.y - 0.5) * 4.0;
			offset.xz += vec2(sin(phase * 2.32), cos(phase * 1.97)) * (0.02 + gust * 0.06);
		}
	}
	vec3 p = focus + offset;
	float dist = length(offset);
	float half_len = snow ? 0.018 : (0.050 + seed.w * 0.044) * (1.0 + gust * 0.28);
	float half_width = 0.0031 + dist * 0.00080;
	float vertical = offset.y + below;
	float fade = smoothstep(0.0, 0.7, vertical) * (1.0 - smoothstep(8.3, 9.0, vertical));
	fade *= 1.0 - smoothstep(radius * 0.73, radius - 0.2, dist);
	strength = (0.48 + seed.w * 0.26) * smoothstep(0.20, 0.68, dist) * fade;
	if (driving) {
		// Fast slanted streaks near the eye thin to mist at the edge
		// of the field. Keep the two eyes in the same world space.
		half_width *= mix(.85, 1.35, seed.z * smoothstep(2.0, 9.0, dist));
		strength *= .67 + .25 * seed.x;
	}
	// Collapse wrapped and fully faded quads before sampling the roof map.
	if (strength <= 0.0 || p.y < -0.34 || in_rain_shadow(p - upstream * half_len) || under_canopy(p - upstream * half_len)) {
		strength = 0.0;
		VERTEX = offset;
	} else if (snow) {
		float size = 0.019 + 0.022 * seed.w + dist * 0.003;
		if (detailed) {
			size *= (0.34 + 0.52 * seed.x) * (0.88 + 0.12 * sin(spin));
		}
		VERTEX = offset + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size * strength;
	} else {
		// Face the slanted path toward the head in both eyes.
		vec3 axis = driving ? upstream : vec3(0., 1., 0.);
		vec3 across = normalize(cross(axis, offset) + vec3(0.0001, 0.0, 0.0));
		VERTEX = offset + strength * (across * VERTEX.x * half_width + upstream * VERTEX.y * half_len) * (detailed ? 2.0 : 3.0);
	}
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float taper = max(0.0, 1.0 - d.y*d.y);
	ALBEDO = vec3(0.80, 0.91, 1.0) * light;
	// At a partially covered MSAA pixel the centre can be outside the
	// streak. A negative alpha here left black dots along thin glints.
	ALPHA = strength * taper * max(0.0, 1.0 - d.x*d.x);
	if (snow) {
		ALBEDO = vec3(0.97, 0.985, 1.0) * light;
		ALPHA = 1.0 - smoothstep(0.33, 1.0, dot(d, d));
		if (detailed) {
			float close_up = 1.0 - smoothstep(0.11, 0.32, fwidth(d.x));
			float edge = cos(6.0 * (atan(d.y, d.x + 0.0001) + spin));
			ALPHA *= 1.0 - close_up * smoothstep(0.08, 0.5, dot(d,d)) * (0.5 + 0.5 * edge);
		}
	}
}
