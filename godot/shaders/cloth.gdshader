// Cloth (lib/interact/cloth.gd): its drawn picture, lit flat like the rest of the house, seen from
// both sides. It is drawn a few millimetres above where its points are, so a rag lying on the floor
// or a counter doesn't flicker against it.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);   // House.light darkens it with the room
uniform float lift = 0.008;                      // metres
uniform float damp = 0.0;

void vertex() {
	VERTEX.y += lift;
}

void fragment() {
	// Forward+ can already flip a two-sided normal. Point the folds towards
	// the eye so ambient occlusion samples the room side of a curtain.
	if (OUTPUT_IS_SRGB ? !FRONT_FACING : dot(NORMAL, VIEW) < 0.0) {
		NORMAL = -NORMAL;
	}
	ALBEDO = texture(picture, UV).rgb * tint;
	ROUGHNESS = 1.0;
	if (damp > 0.0) {
		float hem = UV.y + .035 * sin(24.0 * UV.x) + .015 * sin(42.0 * UV.x);
		float wet = smoothstep(.95 - damp, 1.11 - damp, hem) * smoothstep(0.0, .12, damp);
		ALBEDO *= mix(vec3(1.0), vec3(.53, .57, .64), wet);
		ROUGHNESS -= .22 * wet;
	}
}
