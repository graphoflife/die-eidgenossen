// Height of the land out of the pictures of swiss_land.gd, straight between their points: every 25 metres
// in the middle picture, every 100 in the wide one. In metres of the scene. Needs both pictures, their frames
// and middle_share.
#include "alps_land.gdshaderinc"
const float MAP_METRES = 65535.0 * 0.25;
const float MAP_ZERO = 434.0;  // sea level of y = 0, as SEA_LEVEL in true_shape.gd

float map_height(vec2 xz) {
	vec2 at = (xz - middle_frame.xy) / middle_frame.zw;
	vec2 rim = min(at, 1.0 - at);
	float share = min(rim.x, rim.y) > 0.005 ? middle_share : 0.0;
	float height = 0.0;
	if (share > 0.0) {
		height += textureLod(middle_heights, at, 0.0).r * share;
	}
	if (share < 1.0) {
		height += textureLod(wide_heights, (xz - wide_frame.xy) / wide_frame.zw, 0.0).r * (1.0 - share);
	}
	height *= MAP_METRES;
	float abroad = alps_frame.z > 1.0 ? beyond_frame(xz, wide_frame) : 0.0;
	if (abroad > 0.0) {
		height = mix(height, alps_height(xz), abroad);
	}
	return height - MAP_ZERO;
}
