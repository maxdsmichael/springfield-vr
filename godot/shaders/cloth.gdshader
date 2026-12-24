// Cloth (lib/interact/cloth.gd): its drawn picture, lit flat like the rest of the house, seen from
// both sides. It is drawn a few millimetres above where its points are, so a rag lying on the floor
// or a counter doesn't flicker against it.
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "cloth.gdshaderinc"
