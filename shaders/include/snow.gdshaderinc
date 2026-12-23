// Snow on the ground by height. The weather system owns the bands.
#include "climate.gdshaderinc"
global uniform sampler2D snow_bands : repeat_disable, filter_linear;
const vec3 SNOW_COLOR = vec3(0.70, 0.735, 0.79);

// 0 = bare, 1 = everything white.
float fresh_snow(float height) {
	return textureLod(snow_bands, vec2((clamp(height * climate_share / 480.0, 0.0, 1.0) * 15.0 + 0.5) / 16.0, 0.5), 0.0).r;
}
