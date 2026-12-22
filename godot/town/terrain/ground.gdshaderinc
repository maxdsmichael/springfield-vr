// The height of the land under a world point, in metres above the common street grade.
// Nothing sets the rectangle in the house app, so there the answer is always zero.
global uniform sampler2D town_ground : filter_linear, repeat_disable;
global uniform vec4 town_ground_rect;

float ground_under(vec2 xz) {
	if (town_ground_rect.z == 0.0) {
		return 0.0;
	}
	return textureLod(town_ground, (xz - town_ground_rect.xy) * town_ground_rect.zw, 0.0).r;
}
