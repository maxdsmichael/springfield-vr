// The beam before a lit head lamp, on the PC (godot/behaviours/marges_car.gd). It is only a breath of light in the air: it
// fades along its way and to its sides, so neither its rim nor its end is a line.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 colour : source_color = vec3(1.0, 0.90, 0.68);
uniform float strength = 0.05;
uniform float reach = 2.6;             // the height of the cone's mesh

varying float far;

void vertex() {
	far = 0.5 - VERTEX.y / reach;
}

void fragment() {
	float across = abs(dot(normalize(NORMAL), VIEW));
	float left = clamp(1.0 - far, 0.0, 1.0);
	ALBEDO = colour;
	ALPHA = strength * left * left * across * across * smoothstep(0.0, 0.06, far);
}
