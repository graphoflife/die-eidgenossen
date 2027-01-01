shader_type spatial;
// Only for the shadows of trees: the outline of foliage.gdshader without its
// colours. A few thousand of them are drawn four times per frame.
render_mode world_vertex_coords, cull_disabled, unshaded, fog_disabled;
#include "include/wind.gdshaderinc"
#include "include/plant_seasons.gdshaderinc"

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2DArray leaf_tex : repeat_disable, filter_linear_mipmap;
uniform float tree_height = 14.0;
const float NEEDLES = 11.0;  // see patterns.gdshaderinc
const float SPRAYS = 13.0;
const float CLUMPS = 15.0;
const float MOST_CLUMP = 4.0;  // see plant_sketch.gd
const float MOST_WIND = 70.0;  // nobody sees further shadows sway

varying flat vec2 piece;  // kind of the piece, leaves that are left

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	piece = vec2(UV2.x, 1.0);
	if (UV2.x > 3.5 && UV2.x < 8.5) {
		int species = int(INSTANCE_CUSTOM.w + 0.5);
		piece.y = UV2.x > 6.5 ? painted_leaf_share(species, INSTANCE_CUSTOM.z) : leaf_share(species, INSTANCE_CUSTOM.z);
	}
	if (distance(root, MAIN_CAM_INV_VIEW_MATRIX[3].xyz) < MOST_WIND) {
		// The trunk leans as in foliage.gdshader.
		float up = max(VERTEX.y - root.y, 0.0) / tree_height;
		float speed = length(wind_vector);
		vec2 dir = wind_vector / max(speed, 0.001);
		float push = up * up * speed * (0.30 + 0.95 * gust_at(root.xz, noise_tex));
		float luck = INSTANCE_CUSTOM.z;
		VERTEX.xz += dir * push * (0.022 + 0.010 * swing(0.75 + luck * 0.35, luck * TAU)) + vec2(-dir.y, dir.x) * push * 0.007 * swing(0.62 + luck * 0.3, luck * TAU * 2.0);
	}
	if (abs(UV2.x - 7.0) < 0.5) {
		// Bunches of leaves face the light.
		vec2 corner = (fract(UV * 2.0) - 0.5) / 0.49 * CUSTOM0.w * MOST_CLUMP * length(MODEL_MATRIX[1].xyz);
		VERTEX += INV_VIEW_MATRIX[0].xyz * corner.x + INV_VIEW_MATRIX[1].xyz * corner.y;
	} else if (abs(UV2.x - 8.0) < 0.5 && piece.y < 0.4) {
		VERTEX = root;
	} else if (abs(UV2.x - 10.0) < 0.5 && painted_leaf_share(int(INSTANCE_CUSTOM.w + 0.5), INSTANCE_CUSTOM.z) > 0.4) {
		VERTEX = root;
	}
}

void fragment() {
	if (piece.x > 6.5 && piece.x < 7.5) {
		vec4 bunch = texture(leaf_tex, vec3(UV, CLUMPS));
		if (bunch.x * step(bunch.w, piece.y) < 0.4) {
			discard;
		}
	} else if (piece.x < 4.5) {
		// Gaps finer than a pixel close, as in foliage.gdshader.
		float far = smoothstep(0.004, 0.036, max(length(dFdx(UV)), length(dFdy(UV))));
		if (piece.x > 3.5) {
			vec4 twig = texture(leaf_tex, vec3(UV, SPRAYS));
			float here = twig.x * mix(step(twig.w, piece.y), piece.y, far * step(piece.y, 0.99));
			if (here < mix(0.42, 0.20, far) && twig.z < mix(0.34, 0.105, far)) {
				discard;
			}
		} else if (texture(leaf_tex, vec3(UV, NEEDLES)).x < mix(0.34, 0.10, far) && UV.y >= 0.52) {
			discard;
		}
	}
	ALBEDO = vec3(0.0);
}
