// Cartoon yellow VR hand skin with temporary charcoal-soot scorch marks when singed on a stove burner or fire.
shader_type spatial;
render_mode unshaded;

#include "hand_colour.gdshaderinc"

void fragment() {
	ALBEDO = hand_colour();
}
