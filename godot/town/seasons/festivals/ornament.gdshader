// One opaque surface for both the paint and the lamps. Vertex alpha records
// the proportion of paint. The spare channel in each copy is its circuit.
shader_type spatial;
render_mode specular_disabled;

#include "res://shaders/film_clock.gdshaderinc"

uniform float evening = 0.0;
uniform float circuits[64];
uniform vec2 ripple_from;
uniform vec4 ripples = vec4(-99.0); // metres from there, -99 for none

varying float intensity;

void vertex() {
	float bulb = 1.0 - COLOR.a;
	intensity = bulb * circuits[int(INSTANCE_CUSTOM.r)] * evening;
	if (intensity > 0.0) {
		// Neighbours don't buy identical sets. Some glow steadily and some
		// brighten in a slow wave along the wire.
		vec3 anchor = MODEL_MATRIX[3].xyz;
		float wave = sin(film_seconds() * TAU / 3.0 + VERTEX.x * 3.0 + anchor.x);
		intensity *= 1.0 + 0.16 * wave * step(0.0, sin(anchor.z));
		// A film stops the town, and would hold a ring still for its whole length.
		if (town_film_time < 0.0 && any(greaterThan(ripples, vec4(-90.0)))) {
			// Four rings may run at once. A lit bulb is close to white already,
			// so each flare leaves a dip behind it to be seen by.
			float away = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz, ripple_from);
			vec4 past = ripples - away;
			vec4 flare = 1.0 - smoothstep(0.0, 6.0, abs(past));
			vec4 dip = smoothstep(2.0, 7.0, past) * (1.0 - smoothstep(9.0, 21.0, past));
			vec2 most = max(max(vec2(flare.x, dip.x), vec2(flare.y, dip.y)), max(vec2(flare.z, dip.z), vec2(flare.w, dip.w)));
			most *= 1.0 - smoothstep(100.0, 168.0, away);
			intensity *= (1.0 + 3.0 * most.x) * (1.0 - 0.9 * most.y);
		}
	}
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + .055) / 1.055, vec3(2.4)),
				step(.04045, COLOR.rgb));
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	float glow = OUTPUT_IS_SRGB ? 1.48 * sqrt(intensity) : 3.6 * intensity;
	EMISSION = COLOR.rgb * glow;
	ROUGHNESS = 0.9;
}
