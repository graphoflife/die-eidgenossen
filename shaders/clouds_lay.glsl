#[compute]
#version 450
// Third step of the clouds: lays them over the picture at its full size, in front of whatever
// stands behind them and behind whatever stands before them.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

#include "include/cloud_data.glslinc"
layout(set = 0, binding = 1) uniform sampler2D depth_tex;
layout(set = 0, binding = 2) uniform sampler2D clouds;
layout(set = 0, binding = 3) uniform sampler2D ways;
layout(rgba16f, set = 0, binding = 4) uniform restrict image2D picture;
layout(rg16f, set = 0, binding = 5) uniform restrict writeonly image2D veil;   // how much cloud, how far (m)

void main() {
	ivec2 pixel = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(pixel, ivec2(full_size)))) {
		return;
	}
	vec2 uv = (vec2(pixel) + 0.5) / full_size;
	float wall = way_to(texelFetch(depth_tex, pixel, 0).r, uv);
	// The four large pixels around, those with the same thing behind them first.
	vec2 at = uv * small_size - 0.5;
	ivec2 corner = ivec2(floor(at));
	vec2 part = at - floor(at);
	vec4 cloud = vec4(0.0);
	vec2 way = vec2(0.0);
	float total = 0.0;
	float clouded = 0.0;
	for (int i = 0; i < 4; i++) {
		ivec2 off = ivec2(i & 1, i >> 1);
		ivec2 where = clamp(corner + off, ivec2(0), ivec2(small_size) - 1);
		vec4 seen = texelFetch(ways, where, 0);
		float even = (off.x == 1 ? part.x : 1.0 - part.x) * (off.y == 1 ? part.y : 1.0 - part.y);
		float a = min(wall, 46.0);
		float b = min(seen.b, 46.0);
		// A large pixel that ended at something nearer knows nothing of the clouds behind it.
		float fits = b < a * 0.8 ? 0.002 : 1.0;
		float w = even * fits + 0.00001;
		vec4 one = texelFetch(clouds, where, 0);
		cloud += one * w;
		// Only where there is cloud is there a way to it.
		way += min(seen.rg, vec2(60.0)) * w * one.a;
		clouded += w * one.a;
		total += w;
	}
	cloud /= total;
	way = clouded > 0.00001 ? way / clouded : vec2(60.0);
	// Nearer things stand before the cloud or part of the way inside.
	cloud *= smoothstep(way.r - 0.004, mix(way.r, max(way.g, way.r + 0.02), 0.9), wall);
	// Within arm's reach cloud is too thin to see: the own plane stays clear.
	cloud *= smoothstep(0.03, 0.12, wall);
	if (cloud.a > 0.001) {
		vec4 before = imageLoad(picture, pixel);
		imageStore(picture, pixel, vec4(before.rgb * (1.0 - min(cloud.a, 1.0)) + cloud.rgb, before.a));
	}
	imageStore(veil, pixel, vec4(min(cloud.a, 1.0), min(way.g, 60.0) * 1000.0, 0.0, 0.0));
}
