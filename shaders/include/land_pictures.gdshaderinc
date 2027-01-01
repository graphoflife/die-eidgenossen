// The pictures of the real land around a place, filled by far_land.gd and stream_relief.gd: heights, water,
// ground cover and relief. Read by far_land.gdshader and, near the border of a place, by terrain.gdshader.
// Needs noise_tex.
uniform sampler2D middle_heights : repeat_disable, filter_linear;
uniform sampler2D wide_heights : repeat_disable, filter_linear;
uniform sampler2D middle_lakes : repeat_disable, filter_linear_mipmap;
uniform sampler2D wide_lakes : repeat_disable, filter_linear_mipmap;
uniform sampler2D near_relief : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D middle_relief : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D wide_relief : repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec4 middle_frame;     // x and z of its corner, width, depth
uniform vec4 wide_frame;
uniform float near_side;
uniform vec2 near_middle = vec2(0.0);
// The next fine picture ahead of a flier, and how far it has faded in, see StreamRelief.
uniform sampler2D next_relief : repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec2 next_middle = vec2(0.0);
uniform float next_share = 0.0;
// The middle picture fades out before another one takes its place.
uniform float middle_share = 1.0;
// 1 = also the heights every 100 metres are rounded, as StreamShape does it.
uniform float smooth_wide = 0.0;
uniform vec2 pattern_zero;     // keeps patterns on their spot when the zero point moves
uniform float larches_rule = 0.0;  // 1 = most far woods are larch, as TrueShape.larches
uniform bool has_cover = false;  // green of middle_lakes: 0 bare, 0.25 cleared, 0.5 by rule, 1 wood
uniform vec3 alpenglow : source_color = vec3(1.0, 0.36, 0.26);
// Seen from a journey high above: 1 = clearer colours, quiet lakes, shadows of the small clouds.
uniform float aloft = 0.0;
const float METRES = 65535.0 * 0.25;
const float SEA_LEVEL = 434.0;              // of y = 0, as in true_shape.gd
const float SLOPE_RANGE = 3.0;
const float SEAM = 1500.0;
#include "true_land.gdshaderinc"
#include "alps_land.gdshaderinc"
uniform sampler2D alps_lakes : repeat_disable, filter_linear_mipmap;
uniform sampler2D alps_relief : repeat_disable, filter_linear_mipmap_anisotropic;
#include "cover_map.gdshaderinc"

// 1 = the fine picture, 0 = the wide one.
float fine_share(vec2 xz) {
	vec2 inside = min(xz - middle_frame.xy, middle_frame.xy + middle_frame.zw - xz);
	return smoothstep(100.0, SEAM, min(inside.x, inside.y)) * middle_share;
}

// How far beyond the end of the Swiss heights, 0-1: there lie the Alps abroad.
float beyond(vec2 xz) {
	return beyond_frame(xz, wide_frame);
}

float height_beyond(vec2 xz) {
	return alps_frame.z > 1.0 ? alps_height(xz) : 420.0 + 160.0 * textureLod(noise_tex, (xz + pattern_zero) * 0.00006, 0.0).r;
}

// xy = slope east and south, z = gully (0) to rib (1), w = hollow (0) to ridge (1).
vec4 relief_at(vec2 xz, vec2 dx, vec2 dy) {
	vec2 near = (xz - near_middle) / near_side;
	float close = smoothstep(0.5, 0.42, max(abs(near.x), abs(near.y)));
	float fine = fine_share(xz);
	vec4 found = vec4(0.0);
	if (close < 1.0 && fine > 0.0) {
		found += textureGrad(middle_relief, (xz - middle_frame.xy) / middle_frame.zw, dx / middle_frame.zw, dy / middle_frame.zw) * fine;
	}
	if (close < 1.0 && fine < 1.0) {
		float abroad = alps_frame.z > 1.0 ? beyond(xz) : 0.0;
		if (abroad < 1.0) {
			found += textureGrad(wide_relief, (xz - wide_frame.xy) / wide_frame.zw, dx / wide_frame.zw, dy / wide_frame.zw) * (1.0 - fine) * (1.0 - abroad);
		}
		if (abroad > 0.0) {
			found += textureGrad(alps_relief, (xz - alps_frame.xy) / alps_frame.zw, dx / alps_frame.zw, dy / alps_frame.zw) * (1.0 - fine) * abroad;
		}
	}
	if (close > 0.0) {
		found = mix(found, textureGrad(near_relief, near + 0.5, dx / near_side, dy / near_side), close);
	}
	if (next_share > 0.0) {
		near = (xz - next_middle) / near_side;
		found = mix(found, textureGrad(next_relief, near + 0.5, dx / near_side, dy / near_side), smoothstep(0.5, 0.42, max(abs(near.x), abs(near.y))) * next_share);
	}
	found.xy = (found.xy * 2.0 - 1.0) * SLOPE_RANGE;
	return found;
}

// Close by the shape itself is known better than any picture of it.
uniform float wall_calm = -0.5;  // where the true heights are known: below 0 a far wall breaks harder at its ridges, above 0 it is smoothed
uniform float fine_slopes = 1.0;  // 0 = without the slopes every 2 m near a flier

void sharpen_relief(inout vec4 relief, vec2 xz, float away) {
	float near = smoothstep(1500.0, 700.0, away) * true_counts * fine_slopes;
	if (near <= 0.0) {
		return;
	}
	float copies = clamp(log2(max(away, 1.0) / 260.0), 0.0, 2.99);
	vec3 slope = mix(true_slope(xz, int(copies)), true_slope(xz, int(copies) + 1), fract(copies));
	relief.xy = mix(relief.xy, slope.xy, near * smoothstep(0.5, 1.0, slope.z));
}

// x: 1 = water. A coarser step of the picture rounds the shores.
// y: ground cover, -1 = bare, -0.5 = cleared, 0 = by rule, 1 = wood.
vec2 surface_at(vec2 xz) {
	float shore = measured_shore(xz);
	// The shore lies where the share passes 0.43.
	float measured = clamp(0.43 + shore / 50.0, 0.0, 1.0);
	if (fine_share(xz) <= 0.5) {
		float wide = shore > -999.0 ? measured : textureLod(wide_lakes, (xz - wide_frame.xy) / wide_frame.zw, 0.6).r;
		float abroad = beyond(xz);
		float far_lake = abroad > 0.0 && alps_frame.z > 1.0 ? textureLod(alps_lakes, (xz - alps_frame.xy) / alps_frame.zw, 0.6).r : 0.0;
		return vec2(mix(wide, far_lake, abroad), 0.0);
	}
	vec2 found = textureLod(middle_lakes, (xz - middle_frame.xy) / middle_frame.zw, 1.0).rg;
	return vec2(max(found.r, measured), has_cover ? found.g * 1.992 - 1.0 : 0.0);
}
