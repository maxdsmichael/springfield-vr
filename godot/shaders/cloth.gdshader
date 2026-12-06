// Cloth (lib/interact/cloth.gd): its drawn picture, lit flat like the rest of the house, seen from
// both sides. It is drawn a few millimetres above where its points are, so a rag lying on the floor
// or a counter doesn't flicker against it.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);   // House.light darkens it with the room
uniform float lift = 0.006;                      // metres

void vertex() {
	VERTEX.y += lift;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = texture(picture, UV).rgb * tint;
	ROUGHNESS = 1.0;
}
