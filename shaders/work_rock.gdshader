shader_type spatial;
render_mode world_vertex_coords, diffuse_burley, specular_schlick_ggx;
// A rock that is worked with pickaxe and wedges, see work_rock.gd: the natural
// rock with cracks, veins of quartz, drilled holes and freshly broken edges.
#define WORKED
#include "include/boulder.gdshaderinc"
