#[compute]
#version 450
// Second step of the clouds: mixes the new picture with the ones before, each cloud at the place
// where it was seen then. So the dots of single pictures become smooth, and the one ray for each
// block of pixels is enough.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

#include "include/cloud_data.glslinc"
layout(set = 0, binding = 1) uniform sampler2D color_now;
layout(set = 0, binding = 2) uniform sampler2D way_now;
layout(set = 0, binding = 3) uniform sampler2D color_past;
layout(set = 0, binding = 4) uniform sampler2D way_past;
layout(set = 0, binding = 5) uniform sampler2D depth_tex;
layout(rgba16f, set = 0, binding = 6) uniform restrict writeonly image2D color_out;
layout(rgba16f, set = 0, binding = 7) uniform restrict writeonly image2D way_out;

// Share of the new picture where a ray was walked, and where the rays around must do.
const float NEWNESS = 0.24;
const float NEWNESS_BESIDE = 0.035;
const float HORIZON = 46.0;   // km, further away is no cloud

bool fits(float wall, float other) {
	return abs(wall - other) < 0.25 * max(wall, other);
}

void main() {
	ivec2 pixel = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = ivec2(small_size);
	if (any(greaterThanEqual(pixel, size))) {
		return;
	}
	vec2 uv = (vec2(pixel) + 0.5) / small_size;
	vec4 depths = textureGather(depth_tex, uv, 0);
	float wall = way_to(min(min(depths.x, depths.y), min(depths.z, depths.w)), uv);
	float seen = min(wall, HORIZON);

	// The rays around: what they found, and between which colours the truth must lie.
	ivec2 rays = textureSize(color_now, 0);
	vec2 at = (vec2(pixel) - turn) / float(BLOCK);
	ivec2 middle = ivec2(floor(at + 0.5));
	vec4 mean = vec4(0.0);
	vec4 square = vec4(0.0);
	vec4 now = vec4(0.0);
	vec2 way = vec2(0.0);
	float total = 0.0;
	float clouded = 0.0;
	float dense_way = 0.0;
	float dense = 0.0;
	vec2 nearest = vec2(1000.0);
	vec2 furthest = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			ivec2 where = clamp(middle + ivec2(x, y), ivec2(0), rays - 1);
			vec4 one = texelFetch(color_now, where, 0);
			vec4 its_way = texelFetch(way_now, where, 0);
			mean += one;
			square += one * one;
			vec2 off = max(1.0 - abs(at - vec2(middle + ivec2(x, y))), vec2(0.0));
			// A ray that ended at something nearer knows nothing of the clouds behind it.
			float weight = off.x * off.y * (its_way.b < seen * 0.75 ? 0.002 : 1.0) + 0.00001;
			now += one * weight;
			// The densest cloud around says how far the thing is that must stay in place, or
			// thin haze close to the eye would tear the edges of far clouds.
			float counts = one.a * one.a + 0.00001;
			dense_way += min(its_way.g, 60.0) * counts;
			dense += counts;
			total += weight;
			// Where there is cloud its way counts, not the one through the open sky beside it.
			weight *= one.a + 0.001;
			if (one.a > 0.004) {
				nearest = min(nearest, its_way.rg);
				furthest = max(furthest, its_way.rg);
			}
			way += vec2(min(its_way.r, 60.0), its_way.g) * weight;
			clouded += weight;
		}
	}
	mean /= 9.0;
	now /= total;
	way /= clouded;
	vec4 spread = sqrt(max(square / 9.0 - mean * mean, vec4(0.0))) * 1.7 + 0.012;
	bool is_ray = all(lessThan(abs(at - vec2(middle)), vec2(0.01)));

	vec4 result = now;
	if (has_past > 0.5) {
		vec3 place = ray_of(uv) * dense_way / dense + moved;
		vec4 clip = before * vec4(place * 1000.0, 1.0);
		vec2 old = clip.xy / max(clip.w, 0.0001) * 0.5 + 0.5;
		if (clip.w > 0.0 && all(greaterThan(old, vec2(0.0))) && all(lessThan(old, vec2(1.0)))) {
			vec4 past = textureLod(color_past, old, 0.0);
			vec4 past_way = textureLod(way_past, old, 0.0);
			past = clamp(past, mean - spread, mean + spread);
			// Behind an edge of the land that has moved on nothing was seen before.
			if (fits(seen, min(past_way.b, HORIZON))) {
				float newness = is_ray ? NEWNESS : NEWNESS_BESIDE;
				result = mix(past, now, newness);
				float is_new = (now.a + 0.001) * max(newness, 0.12);
				way = mix(past_way.rg, way, is_new / (is_new + (past.a + 0.001) * (1.0 - newness)));
			}
		}
	}
	// Where cloud has just come, the way kept from the open sky before is wrong.
	if (furthest.g > 0.0) {
		way = clamp(way, nearest, furthest);
	}
	imageStore(color_out, pixel, max(result, vec4(0.0)));
	imageStore(way_out, pixel, vec4(way, wall, 0.0));
}
