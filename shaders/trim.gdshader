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
	ALPHA = clamp(texture(strands, vec3(UV, layer)).a * (layer > 1.5 ? 1.05 : 1.75), 0.0, 1.0) * COLOR.a * 0.92;
	// Dark on everybody, but grey hair has grey brows.
	ALBEDO = hair_color * (layer > 1.5 ? 1.35 : 1.0) * mix(0.42, 0.75, smoothstep(0.12, 0.30, hair_color.g));
	if (layer > 2.5) {
		// Painted heads: closed shapes, brows a little softer at the ends.
		float lash = step(3.5, layer);
		ALPHA = mix(smoothstep(0.0, 0.14, UV.y) * smoothstep(0.0, 0.30, 0.5 - abs(UV.x - 0.5)) * 0.94, smoothstep(1.0, 0.70, UV.x) * smoothstep(0.0, 0.25, UV.y) * 0.96, lash);
		ALBEDO = mix(hair_color * 0.42, hair_color * 0.10 + vec3(0.006, 0.003, 0.002), lash);
	}
	NORMAL = normalize(VIEW + VIEW_MATRIX[1].xyz * 0.3);  // not like a thin strip
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
