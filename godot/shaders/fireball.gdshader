shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

// The expanding cloud is solid. Let depth reject overlapping lobes
// before shading their pixels, even with the player's face beside the grill.
#include "res://shaders/plume.gdshaderinc"
