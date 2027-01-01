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
		// Brow, fold over the eye (UV.x + 2) and line of the lower lid (UV.x + 4) are one strip after the other.
		float which = floor(UV.x / 2.0 + 0.1);
		float across = 0.5 - abs(UV.x - which * 2.0 - 0.5);
		if (lash > 0.5) {
			ALPHA = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.72, UV.x) * smoothstep(0.0, 0.12, UV.y) * 0.97;
			ALBEDO = hair_color * 0.06 + vec3(0.005, 0.003, 0.002);
		} else if (which < 0.5) {
			ALPHA = smoothstep(0.0, 0.18, UV.y) * smoothstep(0.0, 0.36, across) * 0.88;
			ALBEDO = hair_color * 0.32 + vec3(0.008, 0.004, 0.002);
		} else {
			// The shade of the lids: near to see, far away it melts into the skin.
			bool fold = which < 1.5;
			ALPHA = smoothstep(0.0, 0.5, across) * smoothstep(0.0, fold ? 0.25 : 0.6, UV.y) * smoothstep(1.02, 0.85, UV.y) * (fold ? 0.42 : 0.40);
			ALBEDO = vec3(0.110, 0.045, 0.032);
		}
	}
	NORMAL = normalize(VIEW + VIEW_MATRIX[1].xyz * 0.3);  // not like a thin strip
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
