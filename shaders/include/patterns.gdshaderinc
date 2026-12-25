// Painted surface patterns, see scripts/world/patterns.gd.
uniform sampler2DArray pattern_tex : repeat_enable, filter_linear_mipmap_anisotropic;
const float GRASS = 0.0;
const float SOIL = 1.0;
const float SLABS = 2.0;
const float ROCK = 3.0;
const float WOOD = 4.0;
const float PLASTER = 5.0;
const float PAVING = 6.0;
const float GRAVEL = 7.0;
const float MASONRY = 8.0;
const float TILES = 9.0;
const float BARK = 10.0;
const float NEEDLES = 11.0;
const float LEAVES = 12.0;
// Cut-outs from tools/make_leaf_textures.gd: 2 x 2 twigs, 4 x 4 herbs. Only
// foliage.gdshader reads them.
const float SPRAYS = 13.0;
const float HERBS = 14.0;
const float CLUMPS = 15.0;  // 2 x 2 round bunches of leaves

// x = height, y = brightness, zw = slope along u and v.
vec4 pattern(vec2 uv, float layer) {
	vec4 found = texture(pattern_tex, vec3(uv, layer));
	found.zw = (found.zw - 0.502) * 2.0;
	return found;
}

// The same pattern in two sizes, one turned, so that no repetition shows.
vec4 varied_pattern(vec2 uv, float layer, float mixing) {
	vec4 a = pattern(uv, layer);
	vec4 b = pattern(vec2(uv.y, -uv.x) * 0.73 + 0.37, layer);
	b.zw = vec2(-b.w, b.z);
	return mix(a, b, smoothstep(0.35, 0.65, mixing + (b.x - a.x) * 0.6));
}
