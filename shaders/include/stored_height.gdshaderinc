#ifndef STORED_HEIGHT
#define STORED_HEIGHT
#include "alps_land.gdshaderinc"

// For shadows: the height out of a stored picture of Switzerland, and around it out of the one of the Alps.
// height = value * scale.x + scale.y.
float stored_height(sampler2D picture, vec2 xz, vec4 around, vec2 scale) {
	float height = textureLod(picture, (xz - around.xy) / around.zw, 0.0).r;
	float abroad = alps_frame.z > 1.0 ? beyond_frame(xz, around) : 0.0;
	if (abroad > 0.0) {
		height = mix(height, textureLod(alps_heights, (xz - alps_frame.xy) / alps_frame.zw, 0.0).r, abroad);
	}
	return height * scale.x + scale.y;
}
#endif
