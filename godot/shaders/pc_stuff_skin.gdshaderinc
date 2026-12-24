// The house's own paints, with what they are painted on (pc_stuff.gdshaderinc). The colours are the plain
// material's, which the rest of the game goes on reading and changing (lib/pc_stuff.gd).
#include "res://shaders/pc_stuff.gdshaderinc"

uniform vec4 colour : source_color = vec4(1.0);
uniform vec4 tint : source_color = vec4(1.0);   // the room's light
uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_enable;
uniform float swatches = 0.0;    // the picture is a palette this wide: no blending between its colours
uniform int pictured = 0;
uniform int corners = 0;         // 1: the corners are painted, 2: in screen colours

void vertex() {
	own = place(VERTEX, CUSTOM0);
	if (corners == 0) {
		COLOR.rgb = vec3(1.0);
	} else if (corners == 2 && !OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

void fragment() {
	vec3 paint = colour.rgb * COLOR.rgb;
	if (pictured == 1) {
		paint *= swatches > 0.0 ? textureLod(picture, (floor(UV * swatches) + 0.5) / swatches, 0.0).rgb : texture(picture, UV).rgb;
	}
	CLEARCOAT_ROUGHNESS = coat_dullness(NORMAL);
	vec3 normal = NORMAL;
	Feel feel = stuff(paint, normal, VERTEX, VIEW, mat3(INV_VIEW_MATRIX));
	NORMAL = normal;
	ALBEDO = (paint + feel.shine) * tint.rgb;
	ROUGHNESS = feel.rough;
	SPECULAR = feel.specular;
	TANGENT = feel.along;
	BINORMAL = cross(normal, feel.along);
	ANISOTROPY = feel.brush;
	METALLIC = feel.metal * 0.5;
	CLEARCOAT = feel.coat;
}
