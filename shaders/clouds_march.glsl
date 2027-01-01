#[compute]
#version 450
// First step of the clouds: walks along each ray through heaps, broken layers and rain clouds
// that stand at their height above the sea. At a part of the full size, and only one pixel of each
// block in each picture, see cloud_effect.gd.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

#include "include/cloud_data.glslinc"
layout(set = 0, binding = 1) uniform sampler2D depth_tex;
layout(set = 0, binding = 2) uniform sampler2D cloud_map;
layout(set = 0, binding = 3) uniform sampler3D billow_tex;
layout(set = 0, binding = 4) uniform sampler2D noise_tex;
layout(set = 0, binding = 5) uniform sampler2D cell_tex;
layout(set = 0, binding = 6) uniform sampler2D floor_tex;
layout(rgba16f, set = 0, binding = 7) uniform restrict writeonly image2D color_out;
layout(rgba16f, set = 0, binding = 8) uniform restrict writeonly image2D way_out;

#include "include/cloud_field.gdshaderinc"
#include "include/cloud_sheets.gdshaderinc"
#include "include/burning_sky_colors.gdshaderinc"
#include "include/sky_gradient_colors.gdshaderinc"

const float EDGE = 9.0;            // sharpness of the borders, per km
const float THICKNESS = 34.0;      // how fast one loses sight inside, per km
const float REACH = 46.0;          // km, further away nothing is drawn
const float FADE = 27.0;           // km, from here on clouds melt into the air
const float COVER_UP = 0.35;       // km, rain clouds hang this much above the bases of the heaps
const float COVER_THICK = 1.05;
const float SCRAPS_DOWN = 0.62;    // km, torn scraps hang this much below the rain clouds

// How much of the cloud at the last asked spot belongs to the closed cover, and how deep the
// spot lies in it, 0 = at its lower side, 1 = on top. Set by shape_at().
float of_cover;
float cover_height;
float cover_heavy;
float of_scraps;
// How far the lower side of a heap or layer hangs here, km above the mean base, and how much
// of a hollow the spot is: -1 = lowest point of a bulge, 1 = deep in a hollow.
float belly_edge;
float belly_hollow;

// Clearly below the belly: nothing hides in between, the ray may go all the way up to it.
bool under_belly;

const float BELLY_DOWN = 0.24;     // km, no belly hangs lower than this below the mean base

// The lower side: broad bulges with smaller ones on them, deepest under the thick middle and
// lifted towards the rim. top = height of the cloud above this spot.
void belly_of(vec2 km, float top) {
	float broad = textureLod(noise_tex, km * 0.31 + 0.37, 0.0).r - 0.5;
	float small = textureLod(noise_tex, km.yx * 0.83 + 0.11, 0.0).r - 0.5;
	float grown = smoothstep(0.0, 0.8, top);
	float bulge = broad * 0.46 + small * 0.20;
	belly_hollow = clamp(bulge * 5.0, -1.0, 1.0);
	belly_edge = max(0.06 - 0.15 * grown + bulge * mix(0.30, 1.0, grown), 0.04 - BELLY_DOWN);
}

float billows(vec3 p) {
	float billow = textureLod(billow_tex, p * 0.37, 0.0).r * 0.62 + textureLod(billow_tex, p * 1.13 + 0.4, 0.0).r * 0.38;
	return clamp(billow * 1.9 - 0.36, 0.0, 1.0);
}

// Kilometres inside a heap, negative outside. up = km above the mean base.
float heap_shape(vec2 km, float up, float fine, float close) {
	float top = cloud_top(km, cloud_map, heap_cover);
	float shape = top - max(up, 0.0);
	if (shape < 0.0) {
		return shape;  // billows only take away, so nothing can be here
	}
	belly_of(km, top);
	if (up < belly_edge - 0.12) {
		under_belly = true;
		return up - belly_edge;
	}
	vec3 p = vec3(km.x, up, km.y);
	// Round lumps above, a calmer belly with softer lumps.
	float lumps = mix(0.35, billows(p), max(fine, 0.65));
	shape -= lumps * mix(0.14, 0.46, smoothstep(0.0, 0.29, up - belly_edge));
	shape = min(shape, (up - belly_edge) * 1.4 + 0.05 - lumps * 0.17);
	// Mostly the round lumps decide, not the place on the map: that would hang there like curtains.
	belly_hollow = clamp(belly_hollow * 0.35 + (lumps - 0.52) * 2.4 + min(up - belly_edge - 0.06, 0.12) * 1.5, -1.0, 1.0);
	if (shape > 0.0 && shape < 0.16 && fine > 0.3) {
		// Small curls and frayed edges.
		shape -= textureLod(billow_tex, p * 3.4 + 0.7, 0.0).r * 0.16 * fine;
		if (close > 0.0) {
			shape -= (textureLod(billow_tex, p * 11.0 + 0.2, 0.0).r - 0.3) * 0.05 * close;
		}
	}
	if (shape < 0.05 && up < belly_edge + 0.06 && top > 0.12) {
		// A few wisps have come loose and hang below.
		float wisp = textureLod(noise_tex, km * 0.62 + 0.23, 0.0).r - lumps * 0.22;
		shape = max(shape, (wisp - 0.64) * 0.22 * smoothstep(0.12, 0.35, top) - abs(up - belly_edge + 0.03) * 0.8);
	}
	return shape;
}

// Broken layers: a flat base, and tops as high as the sheet is deep.
float sheet_shape(vec2 km, float up, float fine) {
	float deep = layer_depth(km, cell_tex, noise_tex, layered);
	float shape = deep * 0.8 - max(up, 0.0);
	if (shape < 0.0) {
		return shape;
	}
	belly_of(km * 1.3, deep * 1.2);
	belly_edge *= 0.6;
	if (up < belly_edge - 0.12) {
		under_belly = true;
		return up - belly_edge;
	}
	float lumps = billows(vec3(km.x, up, km.y) * 1.6) * fine;
	shape -= lumps * 0.16 * smoothstep(0.0, 0.2, up);
	return min(shape, (up - belly_edge) * 1.4 + 0.03 - lumps * 0.09);
}

// The closed cover: heavy folds hang down, thin places between them, heaps on top.
float cover_shape(vec2 km, float up, float fine) {
	if (up < -0.06) {
		// No fold hangs so low.
		cover_height = 0.0;
		cover_heavy = 0.0;
		return up + 0.02;
	}
	vec2 bend = vec2(textureLod(noise_tex, km * 0.043, 0.0).r, textureLod(noise_tex, km.yx * 0.043 + 0.5, 0.0).r) - 0.5;
	float n = textureLod(noise_tex, km * 0.060 + bend * 0.35, 0.0).r * 0.62;
	n += textureLod(noise_tex, km * 0.17 + bend * 0.7 + 0.2, 0.0).r * 0.26;
	n += textureLod(noise_tex, km * 0.47 + bend, 0.0).r * 0.12;
	// Heavy bellies hang from the folds, round below.
	float hang = smoothstep(0.42, 0.78, textureLod(noise_tex, km * 0.29 + bend * 0.5 + 0.61, 0.0).r) * smoothstep(0.30, 0.55, n);
	cover_heavy = clamp(smoothstep(0.24, 0.66, n) * 0.85 + hang * 0.45, 0.0, 1.0);
	float lower = COVER_UP + (0.45 - n) * 0.45 - hang * 0.16;
	float upper = COVER_UP + COVER_THICK + max(cloud_top(km * 0.8 + 7.0, cloud_map, 0.5), -0.25) * 0.42;
	if (up > lower + 0.4) {
		upper -= billows(vec3(km.x, up, km.y)) * 0.42 * max(fine, 0.5);
	}
	cover_height = clamp((up - lower) / max(upper - lower, 0.1), 0.0, 1.0);
	return min(up - lower, upper - up) - (1.0 - closed) * 0.62;
}

// Everything there is at this spot. t = km from the eye.
float shape_at(vec2 km, float up, float t) {
	float fine = smoothstep(20.0, 6.0, t);
	float close = smoothstep(1.2, 0.3, t);
	float shape = -1.0;
	of_cover = 0.0;
	of_scraps = 0.0;
	if (heap_cover > 0.02 && closed < 0.99) {
		// Under a closing cover the single heaps melt away.
		shape = heap_shape(km, up, fine, close) - smoothstep(0.1, 0.9, closed) * 1.3;
	}
	if (layered > 0.01) {
		shape = max(shape, sheet_shape(km, up, fine));
	}
	if (closed > 0.01) {
		float cover = cover_shape(km, up, fine);
		of_cover = smoothstep(-0.15, 0.15, cover - shape);
		shape = max(shape, cover);
		if (scraps > 0.01 && up < COVER_UP - 0.1) {
			float big = textureLod(noise_tex, km * vec2(0.13, 0.16) * 1.5, 0.0).r;
			float body = big * 0.70 + textureLod(noise_tex, km * 1.07 + big * 0.3, 0.0).r * 0.42 - mix(0.92, 0.60, scraps);
			float torn = body * 0.6 - abs(up - COVER_UP + SCRAPS_DOWN);
			if (torn > shape) {
				shape = torn;
				of_scraps = 1.0;
				of_cover = 1.0;
			}
		}
	}
	// Whoever walks on a summit is not swallowed by a heap: it opens around him.
	return shape - max(clearing - t, 0.0) * 1.8;
}

// Area under a line that is cut off below 0 and above 1.
float cut_area(float x) {
	return x < 0.0 ? 0.0 : (x < 1.0 ? x * x * 0.5 : x - 0.5);
}

// Mean density between two samples. Exact for straight slopes, so that few
// steps are enough and no layers show.
float mean_density(float a, float b) {
	a *= EDGE;
	b *= EDGE;
	return abs(b - a) < 0.02 ? clamp((a + b) * 0.5, 0.0, 1.0) : (cut_area(b) - cut_area(a)) / (b - a);
}

// Different in every pixel, without a pattern, and evenly spread over the pictures.
float jitter_at(uvec2 pixel) {
	uint n = pixel.x * 1664525u + pixel.y * 1013904223u;
	n = (n ^ (n >> 16)) * 73244475u;
	n = (n ^ (n >> 16)) * 73244475u;
	return fract(float((n ^ (n >> 16)) & 65535u) / 65536.0 + beat * 0.61803399);
}

vec3 pastel_or(vec3 plain, vec3 rosy, float amount) {
	return mix(plain, rosy * sky_pastel_light, sky_pastel * amount);
}

void main() {
	belly_edge = 0.0;
	belly_hollow = 0.0;
	ivec2 pixel = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(pixel, imageSize(color_out)))) {
		return;
	}
	// One pixel of each block, the others have their turn in the next pictures.
	vec2 uv = min((vec2(pixel * BLOCK) + turn + 0.5) / small_size, vec2(1.0));
	// The furthest of what lies in this large pixel: near things are cut out at full size.
	vec4 depths = textureGather(depth_tex, uv, 0);
	float wall = way_to(min(min(depths.x, depths.y), min(depths.z, depths.w)), uv);
	vec3 dir = ray_of(uv);
	float end = min(wall, REACH);

	float sun_amount = max(dot(dir, sun_dir), 0.0);
	vec3 lit_color = pastel_or(cloud_light, mix(vec3(1.75, 0.98, 0.88), vec3(2.1, 1.22, 0.76), pow(sun_amount, 4.0) * 0.8), 0.9);
	vec3 belly = pastel_or(cloud_shadow, vec3(0.52, 0.41, 0.70), 0.9);
	set_on_fire(lit_color, belly, 1.45, dir, sun_dir);
	// Neutral grey under broken layers, or the cores would pass for blue sky.
	vec3 core = pastel_or(mix(vec3(dot(cloud_shadow, vec3(0.333))), cloud_shadow, 0.35) * 0.60, vec3(0.36, 0.28, 0.46), 0.85);
	vec3 unused = core;
	set_on_fire(unused, core, 1.85, dir, sun_dir);
	vec3 moonlit = vec3(0.09, 0.115, 0.17) * pow(max(dot(dir, moon_dir), 0.0), 6.0) * night;
	// A low sun also reaches under the bellies.
	vec3 to_sun = normalize(vec3(sun_dir.x, max(sun_dir.y, -0.05), sun_dir.z));
	float low_sun = smoothstep(0.30, 0.04, sun_dir.y);
	vec3 glow = glow_color * pow(sun_amount, 10.0) * 1.4;
	vec3 air = sky_gradient(dir, sun_dir);

	float lowest = closed > 0.01 ? (scraps > 0.01 ? COVER_UP - SCRAPS_DOWN - 0.2 : -BELLY_DOWN) : -BELLY_DOWN;
	float highest = closed > 0.01 ? COVER_UP + COVER_THICK + 0.42 : (layered > 0.5 ? 0.62 : CLOUD_THICK);

	// Seen from below the closed cover is smooth; its domes on top are not.
	bool below_cover = closed > 0.95 && dir.y > 0.0 && eye.y - cloud_floor(eye.xz + drift, floor_tex, floor_frame) < COVER_UP;
	float hollow = below_cover ? 0.04 : (layered > 0.5 ? 0.18 : 0.45);

	// All distances are measured straight up: flat rays may go further.
	float slant = below_cover ? 1.0 / clamp(abs(dir.y) + 0.08, 0.16, 1.0) : 1.0;

	vec3 sum = vec3(0.0);
	float through = 1.0;
	float front = FAR;
	float middle = 0.0;
	float weight = 0.0;
	float jitter = jitter_at(uvec2(pixel));
	float t = 0.0;
	float shape_before = -1.0;
	float came = 0.0;          // length of the last step inside the slice of air with clouds
	bool first = true;
	int most = int(steps);
	for (int i = 0; i < most && share > 0.001; i++) {
		vec3 p = eye + dir * t;
		float up = p.y - cloud_floor(p.xz + drift, floor_tex, floor_frame);
		// Air without clouds is crossed in one go. The bases rise by at most one in twenty.
		float gap = up < lowest ? lowest - up : up - highest;
		if (gap > 0.0) {
			float towards = up < lowest ? dir.y : -dir.y;
			if (towards < -0.05 || t >= end) {
				break;
			}
			t += gap / max(towards + 0.05, 0.03) + 0.004;
			first = true;
			if (t >= end) {
				break;
			}
			continue;
		}
		// The less light still comes through, the less it matters.
		float close_step = clamp(t * 0.013, mix(0.014, 0.030, smoothstep(0.15, 0.6, t)), 0.42) * stride * (1.0 + 1.6 * (1.0 - through)) * (below_cover ? 2.0 : (layered > 0.5 ? 1.3 : 1.0));
		under_belly = false;
		float shape = shape_at(p.xz, up, t);
		bool is_free = under_belly && closed < 0.01;
		if (first) {
			// Each ray begins somewhere else inside its first step, so that no rings appear.
			first = false;
			shape_before = shape;
			came = 0.0;
			t = min(t + close_step * jitter, end);
			if (t > 0.0 && jitter > 0.0) {
				came = close_step * jitter;
				continue;
			}
		}
		if (came > 0.0) {
			float density = mean_density(shape_before, shape);
			if (density > 0.001) {
				// Light where the ray is inside the cloud, not at the end of the step.
				float entry = shape_before < 0.0 && shape > 0.0 ? -shape_before / (shape - shape_before) : (shape_before > 0.0 && shape < 0.0 ? shape_before / (shape_before - shape) - 1.0 : 0.0);
				float back = came * 0.5 * (1.0 - entry);
				float at_t = max(t - back, 0.0);
				vec3 at = eye + dir * at_t;
				float at_up = up - dir.y * back;
				float cover_here = of_cover;
				float torn_here = of_scraps;
				float in_cover = cover_height;
				float edge = belly_edge;
				float hollow_here = belly_hollow;
				float heavy = cover_heavy;
				// How much cloud lies between here and the sun, close by and further on?
				vec3 near_sun = to_sun * 0.10;
				vec3 far_sun = to_sun * 0.34;
				float lit = 1.0;
				vec3 color = vec3(0.0);
				if (cover_here < 0.99) {
					float blocked = 0.9 * (1.0 - exp(-max(shape_at(at.xz + near_sun.xz, at_up + near_sun.y, at_t), 0.0) * 9.0));
					if (layered < 0.5) {
						blocked += 1.9 * (1.0 - exp(-max(cloud_top(at.xz + far_sun.xz, cloud_map, heap_cover) - at_up - far_sun.y + 0.10, 0.0) * 1.7));
						lit = exp(-blocked * 1.7);
						// Light seeps through from above: thin places and rims are nearly white, a thick
						// middle dark and blue. Hollows get more of it than bulges.
						float over = max(cloud_top(at.xz, cloud_map, heap_cover) - max(at_up, edge), 0.0);
						float seeps = exp(-over * (2.9 - 0.8 * hollow_here));
						vec3 from_below = mix(belly * vec3(0.56, 0.64, 0.80), mix(belly, lit_color, 0.62), seeps) * (1.0 + 0.30 * hollow_here);
						from_below += ground_light * mix(0.12, 0.08, seeps);
						vec3 inner = mix(from_below, belly * 1.30, smoothstep(0.10, 0.85, at_up - edge));
						color = mix(inner, lit_color, lit * mix(mix(0.04, 0.72, max(seeps, low_sun)), 1.0, smoothstep(0.0, 0.45, at_up - edge)));
					} else {
						float deep = layer_depth(at.xz, cell_tex, noise_tex, layered);
						vec3 under = mix(mix(lit_color * 0.80, cloud_shadow * 1.05, 0.55), core, smoothstep(0.02, 0.62, deep - 0.10 * hollow_here));
						under = under * (1.0 + 0.16 * hollow_here) + ground_light * 0.10 + lit_color * lit * low_sun * 0.25;
						under += (glow_color * 1.5 + lit_color * 0.30) * pow(sun_amount, 5.0) * exp(-max(deep, 0.0) * 9.0);
						lit = exp(-blocked * 1.2);
						color = mix(under, mix(belly, lit_color, lit), smoothstep(0.02, 0.24, at_up));
					}
					color += moonlit + glow * (1.0 - density);
				}
				if (cover_here > 0.01) {
					// From below the folds, lighter far away where one looks under the cover; on top the sun.
					vec3 fold = mix(cover_light, cover_dark, heavy * exp(-at_t * 0.075) * 0.9 + 0.1 * smoothstep(0.0, 0.5, dir.y));
					if (torn_here > 0.5) {
						fold = mix(cover_light, cover_dark, 0.4) * 0.84;
					}
					float buried = 1.0 - in_cover;
					float shade = 0.0;
					if (in_cover > 0.3) {
						// Hollows between the domes lie in blue shade.
						vec3 aside = to_sun * 0.16;
						shade = 1.0 - exp(-max(cover_shape(at.xz + aside.xz, at_up + aside.y, 1.0) + 0.05, 0.0) * 11.0);
					}
					vec3 top = mix(belly * 0.96, lit_color, exp(-buried * 2.2) * (1.0 - 0.85 * shade));
					color = mix(color, mix(fold, top, smoothstep(0.30, 0.75, in_cover)), cover_here);
				}
				// Far clouds melt into the air.
				color = mix(air, color, exp(-max(at_t - 5.0, 0.0) * 0.034));
				// Close to the eye the white is softer, so that one still sees one's wings.
				float thick = THICKNESS * mix(0.28, 1.0, smoothstep(0.05, 0.7, at_t)) * mix(1.0, 0.30, torn_here);
				float alpha = 1.0 - exp(-density * thick * came);
				alpha *= 1.0 - smoothstep(FADE, REACH, at_t);
				sum += color * alpha * through;
				middle += at_t * alpha * through;
				weight += alpha * through;
				front = min(front, max(at_t - came * 0.5, 0.0));
				through *= 1.0 - alpha;
				if (through < 0.02) {
					break;
				}
			}
		}
		if (t >= end) {
			break;
		}
		shape_before = shape;
		// Short steps in and near the clouds, long ones through the open air between them.
		// Billows take away up to 0.46 of a heap: a gap between two of them is not the end of the cloud yet.
		// No two rays keep in step, or their steps would show as rings.
		jitter = fract(jitter + 0.75487767);
		came = max(close_step * (0.55 + 0.9 * jitter), (-shape - hollow) * (0.45 + 0.3 * jitter) * (1.0 + t * 0.05) * slant);
		if (is_free) {
			// The bulges are flat things: a level ray goes far before it meets the next one.
			// Close by it does not dare that, or the undersides would show grain.
			came = max(came, -shape * (0.7 + 0.3 * jitter) / mix(1.0, clamp(abs(dir.y) + 0.12, 0.2, 1.0), smoothstep(0.8, 4.0, t)) * (1.0 + t * 0.12));
		}
		// The steps that are left must reach the end of the clouds on this ray, or whoever flies as high
		// as they stand sees the far ones come and go. Each is longer than the last by the same share.
		float leaves = min(end, t + (dir.y > 0.0 ? highest - up : up - lowest) / max(abs(dir.y), 0.0001));
		float from = max(t, 0.5);
		came = max(came, from * (pow(max(leaves / from, 1.0), 1.0 / float(max(most - i - 1, 1))) - 1.0));
		if (t + came > end) {
			came = max(end - t, 0.00001);
		}
		t += came;
	}
	float a = through < 0.02 ? 1.0 : 1.0 - through;
	if (a > 0.0 && through < 0.02) {
		sum /= max(weight, 0.0001);
	}
	vec4 found = vec4(sum, a) * share;
	// Whatever comes in, only honest numbers go out.
	if (any(isnan(found)) || any(isinf(found))) {
		found = vec4(0.0);
	}
	imageStore(color_out, pixel, found);
	imageStore(way_out, pixel, vec4(front, weight > 0.001 ? middle / weight : min(wall, 12.0), min(wall, FAR), 0.0));
}
