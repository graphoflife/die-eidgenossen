shader_type spatial;
render_mode world_vertex_coords, diffuse_burley, specular_schlick_ggx;
// Natural rocks: weathered limestone, moss cushions, lichen, earth and grass
// that grow up at the foot, rain and snow.
// Instance custom: x = brightness, y = moss, z = random, w = lichen.
#include "include/boulder.gdshaderinc"
