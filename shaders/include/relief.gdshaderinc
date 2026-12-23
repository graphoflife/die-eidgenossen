// The painted relief of the real land, see mountain_relief.gdshader.
uniform sampler2D near_relief : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D wide_relief : repeat_disable, filter_linear_mipmap_anisotropic;
uniform float near_reach = 3200.0;
uniform float wide_reach = 7200.0;
// See TerrainShape.stretch() and eye().
uniform vec3 stretch = vec3(0.0, 1.0, 1.0);
uniform vec2 eye = vec2(0.0);
const float SLOPE_RANGE = 3.0;

// Real metres for one metre in the game, at this place.
float stretch_at(vec2 xz) {
	return stretch.z > 1.0 ? pow(stretch.z, smoothstep(stretch.x, stretch.y, length(xz))) : 1.0;
}

// xy = slope east and south, z = gully (0) to rib (1), w = hollow (0) to ridge (1).
vec4 relief_at(vec2 xz) {
	xz *= stretch_at(xz);
	float edge = max(abs(xz.x), abs(xz.y));
	vec4 found = edge < near_reach * 0.985 ? texture(near_relief, xz / near_reach * 0.5 + 0.5) : texture(wide_relief, xz / wide_reach * 0.5 + 0.5);
	found.xy = (found.xy * 2.0 - 1.0) * SLOPE_RANGE;
	return found;
}
