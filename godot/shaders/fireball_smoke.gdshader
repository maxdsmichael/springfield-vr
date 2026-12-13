shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

// Only the cooling smoke needs to cut holes through the surface.
#define COOLING_SMOKE
#include "res://shaders/plume.gdshaderinc"
