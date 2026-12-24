// One plant that has caught fire. Its leaves go where the fire has been, and bark and twigs stay, black.
shader_type spatial;
render_mode world_vertex_coords, specular_disabled, cull_disabled;
#define BURNT
#include "res://shaders/burn.gdshaderinc"
#include "foliage.gdshaderinc"
