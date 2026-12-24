// Cloth that a flame has found (lib/burn_weave.gd): cloth.gdshader with holes, black edges and embers.
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "burn.gdshaderinc"
#define BURNT
uniform vec2 weave = vec2(2.0);   // its points across and down: one dot of the picture each
uniform vec2 span = vec2(1.0);    // metres
#include "cloth.gdshaderinc"
