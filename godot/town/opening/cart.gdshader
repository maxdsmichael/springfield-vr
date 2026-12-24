// A wide ceiling light casts a soft rail shadow across both the paper
// and the printing. Keep it in trolley space so it tracks the moving cart
// continuously, even when the sun's shadow texels span several wires.
shader_type spatial;
render_mode shadows_disabled;
#include "res://shaders/speck.gdshaderinc"

varying vec3 local_position;
varying vec3 side;

void vertex() {
	local_position = VERTEX;
	side = abs(NORMAL);
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)),
				step(vec3(0.04045), COLOR.rgb));
	}
}

void fragment() {
	vec3 p = abs(local_position);
	float shade = 1.0;
	if (p.z < 0.29 && p.x < 0.48 && p.y > 0.52) {
		// The bags are about nine centimetres behind the top rail.
		float rail = 1.0 - smoothstep(0.008, 0.107, abs(p.y - 0.90));
		float base = 1.0 - smoothstep(0.52, 0.68, p.y);
		float gap = 1.0 - smoothstep(0.022, 0.085, p.x);
		shade -= rail * 0.19 + base * 0.24 + gap * 0.23;
	}
	vec3 paint = COLOR.rgb;
	if (COLOR.a < 0.5) {   // the bags are paper
		vec2 at = side.x > side.z ? local_position.zy : local_position.xy;
		paint = kraft(paint, at, max(length(fwidth(at)), 0.00005));
	}
	ALBEDO = paint * shade;
	ROUGHNESS = 1.0;
}
