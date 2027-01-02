shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The real land from the border of the place to the horizon, true size.
// The net is flat; the heights come from the pictures of swiss_land.gd.
#include "include/sky_gradient.gdshaderinc"
#include "include/sun_light.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
#include "include/ground_color.gdshaderinc"
#include "include/snow.gdshaderinc"
#include "include/patterns.gdshaderinc"
#include "include/rock_surface.gdshaderinc"
#include "include/glacier.gdshaderinc"

// Painted lakes higher than this lie under ice and snow in winter; heights of the climate.
uniform float lakes_freeze_above = 1000000.0;
// Half the side of the square where shore_water.gd lays real water over the lakes; 0 = nowhere.
uniform float lakes_dug = 0.0;
uniform float round_earth = 1.0;
// 1 inside the national border, 0 abroad: seen from a journey, everything abroad is plain white.
uniform sampler2D country : repeat_disable, filter_linear_mipmap;
uniform vec4 country_frame = vec4(0.0, 0.0, 1.0, 1.0);   // corner, size
uniform float abroad_white = 1.75;   // as FarLand.PAPER_WHITE
const int PUFFS = 11;             // as FlightClouds.MOST
uniform vec4 puffs[PUFFS];       // x, z, half the side, strength
instance uniform vec2 net;     // metres between two points, half the side of this net
global uniform float wetness;
global uniform vec3 sun_dir;
global uniform vec2 wind_travel;
global uniform vec2 wind_vector;
global uniform float rain_amount;
#include "include/night_fill.gdshaderinc"
#include "include/land_pictures.gdshaderinc"
#include "include/map_heights.gdshaderinc"
#include "include/cloud_mirror.gdshaderinc"
#include "include/water_waves.gdshaderinc"

float mirror_ground(vec2 xz) {
	return map_height(xz);
}
#include "include/water_look.gdshaderinc"

const float DROP = 0.87 / (2.0 * 6371000.0);
uniform vec3 fine_net = vec3(0.0);          // the finest nets below a flier: middle, half a side; 0 = none
uniform vec2 net_middle = vec2(0.0);        // the nets follow a flier
uniform float half_place = 512.0;            // half the side of the place itself
const float LAKE_BED = 7.0;
const float EVERYWHERE = 1000000.0;  // a tile that belongs to no net, see FarLand.sharpen()

#include "include/mountain_rock.gdshaderinc"
#include "include/mountain_ground.gdshaderinc"
#include "include/far_ground.gdshaderinc"

varying vec3 world_pos;
varying float stands;  // height of the net itself, dug out below lakes
varying vec3 lit_pos;
#define FINE_SURFACE
#define STONE_SURFACE
#define WATER_SURFACE
#include "include/surface_light.gdshaderinc"

float curve(float before, float from, float to, float after, float t) {
	return 0.5 * (from * 2.0 + (to - before) * t + (2.0 * before - 5.0 * from + 4.0 * to - after) * t * t + (3.0 * from - before - 3.0 * to + after) * t * t * t);
}

// As SwissLand.smooth_height_at() and StreamShape.
float smooth_height(sampler2D heights, vec4 frame, vec2 xz) {
	vec2 at = (xz - frame.xy) / frame.zw * vec2(textureSize(heights, 0)) - 0.5;
	ivec2 first = ivec2(floor(at)) - 1;
	vec2 t = fract(at);
	float lines[4];
	for (int j = 0; j < 4; j++) {
		lines[j] = curve(texelFetch(heights, first + ivec2(0, j), 0).r, texelFetch(heights, first + ivec2(1, j), 0).r,
				texelFetch(heights, first + ivec2(2, j), 0).r, texelFetch(heights, first + ivec2(3, j), 0).r, t.x);
	}
	return curve(lines[0], lines[1], lines[2], lines[3], t.y) * METRES;
}

float coarse_height(vec2 xz, float cell) {
	float fine = fine_share(xz);
	// Rounded only in the finest net, and straight again where the next one begins.
	float rounded = cell < 10.0 && fine >= 1.0 ? (net.y > EVERYWHERE ? 1.0 : smoothstep(net.y - 36.0, net.y - 286.0, max(abs(xz.x - net_middle.x), abs(xz.y - net_middle.y)))) : 0.0;
	if (rounded >= 1.0) {
		return smooth_height(middle_heights, middle_frame, xz);
	}
	if (smooth_wide > 0.0 && fine <= 0.0 && cell < 70.0) {
		// Four nets, or the straight pieces between two heights show as facets.
		float out_there = beyond(xz);
		float last = net.y / cell * 64.0;
		float bent = smoothstep(last - 288.0, last - 2288.0, max(abs(xz.x - net_middle.x), abs(xz.y - net_middle.y)));
		if (out_there < 1.0 && bent > 0.0) {
			float straight = textureLod(wide_heights, (xz - wide_frame.xy) / wide_frame.zw, 0.0).r * METRES;
			float soft = mix(straight, smooth_height(wide_heights, wide_frame, xz), bent);
			return mix(soft, height_beyond(xz), out_there);
		}
	}
	float height = 0.0;
	if (fine > 0.0) {
		height += textureLod(middle_heights, (xz - middle_frame.xy) / middle_frame.zw, 0.0).r * fine;
	}
	if (fine < 1.0) {
		height += textureLod(wide_heights, (xz - wide_frame.xy) / wide_frame.zw, 0.0).r * (1.0 - fine);
	}
	height *= METRES;
	if (fine <= 0.0) {
		float abroad = beyond(xz);
		if (abroad > 0.0) {
			height = mix(height, height_beyond(xz), abroad);
		}
	}
	return rounded > 0.0 ? mix(height, smooth_height(middle_heights, middle_frame, xz), rounded) : height;
}

// slid: 1 = at the border of its net, where the points already belong to the next coarser one.
float sea_height(vec2 xz, float cell, float slid) {
	if (true_counts <= 0.0) {
		return coarse_height(xz, cell);
	}
	int level = int(round(log2(cell))) - 1;
	vec2 found = slid < 1.0 ? ridged_height(xz, level) : vec2(0.0);
	if (slid > 0.0) {
		found = mix(found, ridged_height(xz, level + 1), slid);
	}
	found *= free_share(xz);
	return found.y > 0.999 ? found.x : found.x + coarse_height(xz, cell) * (1.0 - found.y);
}

void vertex() {
	bool is_fine = net.y <= fine_net.z;
	vec2 middle = is_fine ? fine_net.xy : net_middle;
	vec2 xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - middle;
	// Towards its border each net slides onto the points of the coarser one.
	float edge = max(abs(xz.x), abs(xz.y));
	vec2 odd = mod(round(xz / net.x), 2.0) * net.x;
	float slid = smoothstep(0.80, 0.97, edge / net.y) * step(edge, net.y + 1.0);
	xz -= odd * slid * sign(xz);
	xz += middle;
	edge = max(abs(xz.x), abs(xz.y));
	world_pos = vec3(xz.x, sea_height(xz, net.x, slid) - SEA_LEVEL, xz.y);
	lit_pos = world_pos;
	vec2 off = xz - CAMERA_POSITION_WORLD.xz;
	float y = world_pos.y - dot(off, off) * DROP * round_earth;
	stands = world_pos.y;
	if (edge < lakes_dug) {
		float share = max(fine_share(xz) > 0.5 ? textureLod(middle_lakes, (xz - middle_frame.xy) / middle_frame.zw, 0.0).r : 0.0, 0.43 + measured_shore(xz) / 50.0);
		float dug = smoothstep(0.35, 0.9, share) * LAKE_BED;
		y -= dug;
		stands -= dug;
	}
	// Under the place itself it ducks away.
	y -= edge < half_place - 0.5 ? 40.0 : 0.0;
	if (!is_fine && fine_net.z > 0.0) {
		y -= max(abs(xz.x - fine_net.x), abs(xz.y - fine_net.y)) < fine_net.z - 0.5 ? 40.0 : 0.0;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(xz.x, y, xz.y, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

// Shadow of the small clouds of flight_clouds.gd, 0-1.
float puff_shade(vec2 xz) {
	float shade = 0.0;
	float torn = textureLod(noise_tex, xz * 0.00045, 2.0).r - 0.5;
	for (int i = 0; i < PUFFS; i++) {
		if (puffs[i].w > 0.0) {
			float r = length((xz - puffs[i].xy) / puffs[i].z) + torn * 0.9;
			shade = max(shade, smoothstep(0.85, 0.30, r) * puffs[i].w);
		}
	}
	return shade;
}

uniform float stream_least = 1.1;    // half the width of a drawn stream at least, pixels
uniform float stream_strong = 4.0;    // above 1 a stream thinner than a pixel is seen more clearly than it would be
uniform vec3 stream_blue = vec3(0.030, 0.170, 0.270);  // one that is only a line, from afar
uniform float streams_end = 26000.0;  // metres: beyond, the pictures of the streams end

const vec3 SHORE_GRAVEL = vec3(0.172, 0.190, 0.212);  // cooler than it looks, as the rock: the sun warms it

void fragment() {
	vec2 xz = world_pos.xz;
	vec2 land = xz + pattern_zero;
	float cold = world_pos.y * climate_share;
	float away = distance(world_pos, CAMERA_POSITION_WORLD);
	vec2 dx = dFdx(xz);
	vec2 dy = dFdy(xz);
	float seen = sqrt(max(length(dx) * length(dy), 0.0001)) * 0.8;
	float longest = max(length(dFdx(world_pos)), length(dFdy(world_pos)));

	vec2 surface = surface_at(xz);
	float lake = surface.x;
	float cover = surface.y;
	float water = smoothstep(0.40, 0.46, lake);
	// From high above the real water has faded out; there the painted lake shows, not the mud.
	bool bed = water > 0.0 && aloft <= 0.0 && max(abs(xz.x), abs(xz.y)) < lakes_dug;
	// The marks of the lakes lie 25 metres apart and reach into the foot of a cliff: what is steep is no bed.
	vec3 facet = cross(dFdx(world_pos), dFdy(world_pos));
	bool cliff = bed && abs(facet.y) < 0.72 * length(facet);
	bed = bed && !cliff;
	// The coarse net cuts corners at steep shores: what it lifts out of the lake is land, with a rim of gravel where it is level.
	float over = bed ? stands - (sea_height(xz, net.x, 0.0) - SEA_LEVEL) : 0.0;
	bool lifted = bed && over > -0.35;
	bed = bed && !lifted;
	if (bed || cliff || lifted) {
		water = 0.0;
	}
	if (aloft > 0.0) {
		// Rivers are narrower than a pixel up here: found by how much of it is water.
		float lod = max(log2(seen / 25.0) + 0.7, 1.0);
		float thin = textureLod(middle_lakes, (xz - middle_frame.xy) / middle_frame.zw, lod).r * exp2(lod);
		water = max(water, smoothstep(0.45, 1.1, thin) * 0.8 * aloft * step(0.5, fine_share(xz)));
	}
	// Rivers and streams: from high above no thinner than a pixel, but the small ones fade.
	float torrent = 0.0;
	float only_line = 0.0;
	if (aloft <= 0.0 && !bed && !cliff && !lifted && water < 1.0) {
		vec2 stream = stream_near(xz);
		float drawn = max(stream.y, seen * stream_least);
		float line = smoothstep(seen * 0.6, -seen * 0.6, stream.x + stream.y - drawn);
		line *= clamp(stream.y * 2.0 * stream_strong / seen, 0.0, 1.0) * smoothstep(streams_end, streams_end * 0.7, away);
		if (line > water) {
			water = line;
			lake = max(lake, mix(0.42, 0.62, smoothstep(0.8, 12.0, stream.y)));
			only_line = smoothstep(0.25, 0.9, seen / max(stream.y, 0.1));
			torrent = line * smoothstep(20.0, 4.0, stream.y);
		}
	}
	vec3 color = vec3(0.0);
	vec3 n = vec3(0.0, 1.0, 0.0);
	float rough = 0.95;
	float mirror_rough = mix(0.95, 0.70, wetness);  // for the sky in it, see surface_light
	float shine = 0.25;
	float open_sky = 1.0;
	float stone_share = 0.0;
	// The bed of a lake gets its colour at the end: nothing to work out for it.
	if (water < 1.0 && !bed) {
		FarGround ground = far_ground(world_pos, dx, dy, longest, away, cover, 0.0);
		color = ground.color;
		n = ground.n;
		rough = ground.rough;
		open_sky = ground.open_sky;
		stone_share = ground.stone;
		if (lifted) {
			color = mix(color, SHORE_GRAVEL * (0.75 + 0.5 * textureLod(noise_tex, xz * 0.05, 0.0).r), smoothstep(0.90, 0.985, abs(facet.y) / length(facet)));
		}
	}

	// Lakes and wide rivers: the same water as in water.gdshader, without a bed that one could see through it.
	float wet = water;
	// A brook that falls is white.
	torrent *= smoothstep(0.02, 0.16, 1.0 - n.y) * (0.45 + 0.55 * textureLod(noise_tex, xz * 0.03, 0.0).r);
	vec3 water_color = vec3(0.0);
	if (water > 0.0) {
		float frozen = smoothstep(0.4, 0.8, season.w) * step(lakes_freeze_above, cold);
		if (frozen > 0.0) {
			// Wind sweeps a few places bare: grey ice between the snow.
			float streaks = textureLod(noise_tex, land * vec2(0.00042, 0.00011) + wind_travel * 0.00002, 1.0).r;
			float swept = smoothstep(0.56, 0.72, streaks) * 0.45;
			float ice = water * frozen;
			color = mix(color, mix(vec3(0.63, 0.67, 0.73), vec3(0.30, 0.40, 0.46), swept), ice);
			rough = mix(rough, mix(0.95, 0.5, swept), ice);
			mirror_rough = mix(mirror_rough, mix(0.95, 0.5, swept), ice);
			shine = mix(shine, 0.25, ice);
			open_sky = mix(open_sky, 1.0, water);
			wet *= 1.0 - frozen;
		}
		n = normalize(mix(n, vec3(0.0, 1.0, 0.0), water));
	}
	water_here = wet;
	if (wet > 0.0) {
		vec3 eye = (CAMERA_POSITION_WORLD - world_pos) / away;
		float wind = length(wind_vector);
		float covered = away * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		float even = evened(eye.y * away, covered);
		float ruffle = ruffled(xz, dx, dy, wind_travel, even);
		ruffle = mix(ruffle, mix(1.1, 0.65 + 0.55 * ruffle, even), smoothstep(5.0, 12.0, wind));
		Waves waves = lake_waves(xz, dx, dy, wind, ruffle, away, even);
		waves.spread += rain_amount * 0.006;
		vec3 top = normalize(vec3(-waves.slope.x, 1.0, -waves.slope.y));
		float spread = sqrt(waves.spread);
		float fresnel = water_fresnel(clamp(dot(top, eye), 0.0, 1.0), spread);
		vec3 lit_land;
		vec3 mirrored = land_and_sky(world_pos, mirrored_ray(eye, top, spread), spread, covered, away, fresnel, even * spread, 0.5, melted(even), lit_land);

		// The shore: the same tray that the net digs where real water lies over it.
		float depth = max(smoothstep(0.35, 0.90, lake) * LAKE_BED, 0.05);
		depth *= tray_deeper(depth);
		vec3 through = water_through(depth / max(eye.y, 0.05), depth);
		vec3 body = water_body(depth, through);
		vec3 gravel = vec3(0.21, 0.19, 0.155) * through;
		water_color = mix(water_glow(body) + gravel * sky_ambient, mirrored, fresnel);
		vec3 foam = mix(vec3(0.60, 0.66, 0.68), vec3(0.20, 0.36, 0.46), only_line);
		water_color = mix(water_color, stream_blue * sky_ambient, only_line * 0.85);
		water_scatters = mix((body + gravel) * (1.0 - fresnel), stream_blue, only_line * 0.85);
		water_color = mix(water_color, foam * sky_ambient, torrent);
		water_scatters = mix(water_scatters, foam, torrent);
		water_mirrors = lit_land * fresnel;
		water_width = sun_path_width(waves.spread, even);
		water_even = even;
		water_sparks = sparks(xz, covered, eye.y, even);
		n = normalize(mix(n, top, wet));
	}

	if (bed) {
		// Gravel and mud under the water.
		color = mix(vec3(0.150, 0.140, 0.105), SHORE_GRAVEL * (0.7 + 0.6 * textureLod(noise_tex, world_pos.xy * 0.02, 0.0).r), smoothstep(-1.5, -0.2, over));
	}
	if (aloft > 0.0) {
		color *= 1.0 - 0.50 * puff_shade(xz) * aloft;
	}
	// Neither the light of the sky nor its blurred mirror falls on water: both are in its own colour.
	ALBEDO = color * (1.0 - wet);
	AO = open_sky * (1.0 - wet);
	AO_LIGHT_AFFECT = 0.0;
	fine_rough = rough;
	stone_here = stone_share * (1.0 - water);
	fine_normal = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	ROUGHNESS = mirror_rough;
	SPECULAR = shine;
	NORMAL = normalize(VIEW_MATRIX[1].xyz);

	EMISSION = alpenglow_on(ALBEDO, n, world_pos);
	EMISSION += glow_of_night(ALBEDO, sun_dir) * (1.0 - water);
	EMISSION += water_color * wet;
	if (aloft > 0.0) {
		vec2 there = (xz - country_frame.xy) / country_frame.zw;
		float inside = all(equal(there, clamp(there, 0.0, 1.0))) ? textureLod(country, there, max(log2(seen / 200.0), 0.0)).r : 0.0;
		float abroad = (1.0 - smoothstep(0.35, 0.65, inside)) * aloft;
		// White paper: no light, no shadow, no relief.
		ALBEDO *= 1.0 - abroad;
		SPECULAR *= 1.0 - abroad;
		EMISSION = mix(EMISSION, vec3(abroad_white), abroad);
	}
}
