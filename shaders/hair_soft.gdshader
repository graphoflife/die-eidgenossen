shader_type spatial;
// Hair seen close: fine tips and edges fade out softly.
render_mode cull_disabled, depth_prepass_alpha;
#define SOFT_EDGES
#include "include/hair.gdshaderinc"
