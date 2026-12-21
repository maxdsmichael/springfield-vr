// One opaque surface for both the paint and the lamps. Vertex alpha records
// the proportion of paint. The spare channel in each copy is its circuit.
shader_type spatial;
render_mode specular_disabled;

#include "res://shaders/film_clock.gdshaderinc"

uniform float evening = 0.0;
uniform float circuits[64];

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
