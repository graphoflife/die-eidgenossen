// Where the heaped clouds stand. Shared by the sky and by the cloud shadows on
// the land, so that a shadow always belongs to a cloud one can see. The map
// comes from cloud_map.gd. All lengths in kilometres.
const float CLOUD_BASE = 1.45;
const float CLOUD_THICK = 1.15;
const float CLOUD_SPAN = 26.0;

// How high the cloud reaches above its flat base here; negative = open sky,
// the further from a cloud the lower. With less cover every cloud is smaller.
float cloud_top(vec2 km, sampler2D map, float cover) {
	// With almost no cover the last heaps melt away too.
	float last = max(0.14 - cover, 0.0) * 9.0;
	return (textureLod(map, km / CLOUD_SPAN, 0.0).r - mix(0.66, 0.0, smoothstep(0.0, 0.62, cover)) - last) * 1.45;
}
