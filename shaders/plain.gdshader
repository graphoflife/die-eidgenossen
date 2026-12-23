shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// One plain colour in the light of our own surfaces, for small things: chips,
// iron of tools, cracks, quartz. Vertex colours count too.
uniform vec3 paint : source_color = vec3(0.5);
uniform float rough = 0.8;
uniform float shine = 0.3;
varying vec3 lit_pos;
#include "include/surface_light.gdshaderinc"

void vertex() {
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Both sides keep the normal of the mesh.
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = paint * COLOR.rgb;
	ROUGHNESS = rough;
	SPECULAR = shine;
}
