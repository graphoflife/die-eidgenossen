shader_type spatial;
// Brows and lashes: strips with a picture of fine hair, softly blended. COLOR
// alpha = strength. UV2.y = layer of the picture. See tools/make_faces.py.
render_mode cull_disabled, depth_draw_never;
uniform sampler2DArray strands : repeat_disable, filter_linear_mipmap_anisotropic;
instance uniform vec3 hair_color : instance_index(0) = vec3(0.08, 0.042, 0.022);
varying vec3 lit_pos;
varying flat float stuff;
varying flat float layer;
varying vec3 strand_way;
#include "include/person_light.gdshaderinc"

void vertex() {
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	stuff = 2.5;  // lit like the skin below
	layer = UV2.y;
	// A hair's breadth towards the eye that looks, so that the skin never covers it.
	VERTEX += normalize((inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz - VERTEX) * 0.0008;
}

void fragment() {
	strand_way = vec3(0.0, 1.0, 0.0);
	ALPHA = clamp(texture(strands, vec3(UV, layer)).a * 1.35, 0.0, 1.0) * COLOR.a * 0.92;
	// Dark on everybody, but grey hair has grey brows.
	ALBEDO = hair_color * mix(0.42, 0.75, smoothstep(0.12, 0.30, hair_color.g));
	NORMAL = normalize(VIEW + VIEW_MATRIX[1].xyz * 0.3);  // not like a thin strip
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
