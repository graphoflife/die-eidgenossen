// Where the heaped clouds stand. Shared by the clouds themselves (clouds_march.glsl), by their
// shadows on the land and by their mirror image, so that a shadow always belongs to a cloud one
// can see. The map comes from cloud_map.gd. All lengths in kilometres, places in Swiss
// coordinates less the way of the wind. No uniforms here: compute shaders read this file too.
// After a change here open the project once or run --import: else the clouds keep the old text.
const float CLOUD_THICK = 1.15;
const float CLOUD_SPAN = 26.0;

// How high the cloud reaches above its flat base here; negative = open sky,
// the further from a cloud the lower. With less cover every cloud is smaller.
float cloud_top(vec2 km, sampler2D map, float cover) {
	// With almost no cover the last heaps melt away too.
	float last = max(0.14 - cover, 0.0) * 9.0;
	float top = (textureLod(map, km / CLOUD_SPAN, 0.0).r - mix(0.66, 0.0, smoothstep(0.0, 0.62, cover)) - last) * 1.45;
	// The highest grow round towards the ceiling, a cut would make them flat.
	float round_from = CLOUD_THICK - 0.4;
	return top < round_from ? top : CLOUD_THICK - 0.4 * exp((round_from - top) / 0.4);
}

// Kilometres above the sea of the bases, see cloud_floor.gd. They hang and lift around this height,
// see belly_of() in clouds_march.glsl; shadows and mirrors do not need that. land = a place in Swiss
// kilometres (x = east, y = -north), frame = corner of the map and 1 / its size.
float cloud_floor(vec2 land, sampler2D floors, vec4 frame) {
	return textureLod(floors, (land - frame.xy) * frame.zw, 0.0).r;
}
