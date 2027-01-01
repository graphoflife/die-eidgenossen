shader_type canvas_item;
render_mode unshaded, blend_disabled;
// For every spot of the land: up to which height do mountains block the light?
// Walks from the spot towards the light and keeps the highest shadow edge.
#include "include/stored_height.gdshaderinc"
uniform sampler2D land_height : repeat_disable, filter_linear;
uniform vec2 step_dir;        // horizontal direction to the light, unit length
uniform float light_slope;    // height the light ray gains per metre
uniform float reach;          // half the side of the mapped square, metres

uniform float hop = 14.0;       // metres between two looks near by
uniform float hop_growth = 0.045;
// The land further out, if there is any beyond the mapped square.
uniform sampler2D wide_height : repeat_disable, filter_linear;
uniform float wide_reach = 0.0;

// Heights straight from a stored picture: x and z of its corner, width, depth;
// height = value * scale.x + scale.y.
uniform vec4 land_frame = vec4(0.0);
uniform vec2 land_scale = vec2(1.0, 0.0);
uniform vec4 wide_frame = vec4(0.0);
uniform vec2 wide_scale = vec2(1.0, 0.0);

const int STEPS = 56;

float look(sampler2D heights, vec2 at, float side, vec4 frame, vec2 scale) {
	return frame.z > 0.0 ? stored_height(heights, at, frame, scale) : textureLod(heights, at / side * 0.5 + 0.5, 0.0).r * scale.x + scale.y;
}

void fragment() {
	vec2 xz = (UV * 2.0 - 1.0) * reach;
	float edge = -700.0;  // land may lie below the level zero
	float dist = hop * 4.0;
	for (int i = 0; i < STEPS; i++) {
		vec2 at = xz + step_dir * dist;
		float ground;
		if (max(abs(at.x), abs(at.y)) < reach) {
			ground = look(land_height, at, reach, land_frame, land_scale);
		} else if (max(abs(at.x), abs(at.y)) < wide_reach) {
			ground = look(wide_height, at, wide_reach, wide_frame, wide_scale);
		} else {
			break;
		}
		edge = max(edge, ground - dist * light_slope);
		dist += hop + dist * hop_growth;
	}
	COLOR = vec4(edge / 1000.0, 0.0, 0.0, 1.0);
}
