shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The real land from the border of the place to the horizon, true size.
// The net is flat; the heights come from the pictures of swiss_land.gd.
#include "include/burning_sky.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
#include "include/ground_color.gdshaderinc"
#include "include/snow.gdshaderinc"
#include "include/patterns.gdshaderinc"
#include "include/rock_surface.gdshaderinc"
#include "include/glacier.gdshaderinc"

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
#include "include/night_fill.gdshaderinc"
uniform vec2 pattern_zero;     // keeps patterns on their spot when the zero point moves
// Height in the climate of the game where old snow lies closed: spring, summer, autumn, winter.
uniform vec4 snow_lines = vec4(395.0, 690.0, 600.0, 330.0);
uniform float tree_line = 385.0;
uniform float larches_rule = 0.0;  // 1 = most far woods are larch, as TrueShape.larches
uniform bool has_cover = false;  // green of middle_lakes: 0 bare, 0.25 cleared, 0.5 by rule, 1 wood
uniform vec3 alpenglow : source_color = vec3(1.0, 0.36, 0.26);
// Half the side of the square where shore_water.gd lays real water over the lakes; 0 = nowhere.
uniform float lakes_dug = 0.0;
uniform float round_earth = 1.0;
// Seen from a journey high above: 1 = clearer colours, quiet lakes, shadows of the small clouds.
uniform float aloft = 0.0;
const int PUFFS = 11;             // as FlightClouds.MOST
uniform vec4 puffs[PUFFS];       // x, z, half the side, strength
instance uniform vec2 net;     // metres between two points, half the side of this net
global uniform float wetness;
global uniform float sky_pastel;
global uniform vec3 sun_dir;
global uniform vec2 wind_travel;

const float METRES = 65535.0 * 0.25;
const float SEA_LEVEL = 434.0;              // of y = 0, as in true_shape.gd
const float DROP = 0.87 / (2.0 * 6371000.0);
uniform vec2 net_middle = vec2(0.0);        // the nets follow a flier
uniform float half_place = 512.0;            // half the side of the place itself
const float SLOPE_RANGE = 3.0;
const float SEAM = 1500.0;
const float LAKE_BED = 7.0;
const float EVERYWHERE = 1000000.0;  // a tile that belongs to no net, see FarLand.sharpen()
const vec3 PALE_ROCK = vec3(0.255, 0.248, 0.232);

varying vec3 world_pos;
varying float stands;  // height of the net itself, dug out below lakes
varying vec3 lit_pos;
#define FINE_SURFACE
#include "include/surface_light.gdshaderinc"

// 1 = the fine picture, 0 = the wide one.
float fine_share(vec2 xz) {
	vec2 inside = min(xz - middle_frame.xy, middle_frame.xy + middle_frame.zw - xz);
	return smoothstep(100.0, SEAM, min(inside.x, inside.y)) * middle_share;
}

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

// How far beyond the end of all heights, 0-1: there lie soft hills, see make_land.py.
float beyond(vec2 xz) {
	vec2 over = max(wide_frame.xy - xz, xz - wide_frame.xy - wide_frame.zw);
	return smoothstep(-2500.0, -200.0, max(over.x, over.y));
}

float sea_height(vec2 xz, float cell) {
	float fine = fine_share(xz);
	// Rounded only in the finest net, and straight again where the next one begins.
	float rounded = cell < 10.0 && fine >= 1.0 ? (net.y > EVERYWHERE ? 1.0 : smoothstep(1500.0, 1250.0, max(abs(xz.x - net_middle.x), abs(xz.y - net_middle.y)))) : 0.0;
	if (rounded >= 1.0) {
		return smooth_height(middle_heights, middle_frame, xz);
	}
	if (smooth_wide > 0.0 && fine <= 0.0 && cell < 70.0) {
		// Four nets, or the straight pieces between two heights show as facets.
		float out_there = beyond(xz);
		float bent = smoothstep(12000.0, 10000.0, max(abs(xz.x - net_middle.x), abs(xz.y - net_middle.y)));
		if (out_there < 1.0 && bent > 0.0) {
			float straight = textureLod(wide_heights, (xz - wide_frame.xy) / wide_frame.zw, 0.0).r * METRES;
			float soft = mix(straight, smooth_height(wide_heights, wide_frame, xz), bent);
			return mix(soft, 420.0 + 160.0 * textureLod(noise_tex, (xz + pattern_zero) * 0.00006, 0.0).r, out_there);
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
		height = mix(height, 420.0 + 160.0 * textureLod(noise_tex, (xz + pattern_zero) * 0.00006, 0.0).r, beyond(xz));
	}
	return rounded > 0.0 ? mix(height, smooth_height(middle_heights, middle_frame, xz), rounded) : height;
}

void vertex() {
	vec2 xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - net_middle;
	// Towards its border each net slides onto the points of the coarser one.
	float edge = max(abs(xz.x), abs(xz.y));
	vec2 odd = mod(round(xz / net.x), 2.0) * net.x;
	xz -= odd * smoothstep(0.80, 0.97, edge / net.y) * step(edge, net.y + 1.0) * sign(xz);
	xz += net_middle;
	edge = max(abs(xz.x), abs(xz.y));
	world_pos = vec3(xz.x, sea_height(xz, net.x) - SEA_LEVEL, xz.y);
	lit_pos = world_pos;
	vec2 off = xz - CAMERA_POSITION_WORLD.xz;
	float y = world_pos.y - dot(off, off) * DROP * round_earth;
	stands = world_pos.y;
	if (edge < lakes_dug) {
		float dug = smoothstep(0.35, 0.9, textureLod(middle_lakes, (xz - middle_frame.xy) / middle_frame.zw, 0.0).r) * LAKE_BED;
		y -= dug;
		stands -= dug;
	}
	// Under the place itself it ducks away.
	y -= edge < half_place - 0.5 ? 40.0 : 0.0;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(xz.x, y, xz.y, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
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
		found += textureGrad(wide_relief, (xz - wide_frame.xy) / wide_frame.zw, dx / wide_frame.zw, dy / wide_frame.zw) * (1.0 - fine);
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

// x: 1 = water. A coarser step of the picture rounds the shores.
// y: ground cover, -1 = bare, -0.5 = cleared, 0 = by rule, 1 = wood.
vec2 surface_at(vec2 xz) {
	if (fine_share(xz) <= 0.5) {
		return vec2(textureLod(wide_lakes, (xz - wide_frame.xy) / wide_frame.zw, 0.6).r * (1.0 - beyond(xz)), 0.0);
	}
	vec2 found = textureLod(middle_lakes, (xz - middle_frame.xy) / middle_frame.zw, 1.0).rg;
	return vec2(found.r, has_cover ? found.g * 1.992 - 1.0 : 0.0);
}

// The same pattern in ever larger copies, so that slopes ten kilometres away
// are as rich as near ones. Fades from one size to the next. seen = how much
// land one pixel covers, metres.
float scaled_noise(vec2 at, float scale, float copies, float seen) {
	float size = scale * exp2(-floor(copies));
	float lod = log2(max(seen * size * 256.0, 1.0));
	return mix(textureLod(noise_tex, at * size, lod).r, textureLod(noise_tex, at * size * 0.5 + 0.37, lod - 1.0).r, fract(copies));
}

// Narrow strips, a few together in every direction: grain, fallow and hay.
vec3 fields(vec2 at, float away) {
	vec2 bent = at + (textureLod(noise_tex, at * 0.0013, 2.0).rg - 0.5) * 190.0;
	vec2 block = floor(bent / 230.0);
	float turn = fract(sin(dot(block, vec2(12.9898, 78.233))) * 43758.5453);
	vec2 along = vec2(cos(turn * 3.1416), sin(turn * 3.1416));
	float strip = floor(dot(bent, along) / mix(26.0, 78.0, smoothstep(4000.0, 9000.0, away)));
	float kind = fract(sin(dot(vec3(block, strip), vec3(39.346, 11.135, 83.155))) * 24634.6345);
	vec3 grain = by_season(vec3(0.080, 0.150, 0.026), vec3(0.330, 0.240, 0.070), vec3(0.230, 0.180, 0.080), vec3(0.150, 0.125, 0.075));
	vec3 fallow = by_season(vec3(0.150, 0.100, 0.056), vec3(0.165, 0.130, 0.060), vec3(0.140, 0.092, 0.052), vec3(0.120, 0.090, 0.062));
	vec3 hay = by_season(vec3(0.105, 0.165, 0.034), vec3(0.120, 0.172, 0.040), vec3(0.150, 0.150, 0.046), vec3(0.160, 0.140, 0.080));
	vec3 mean_color = grain * 0.24 + fallow * 0.12 + hay * 0.64;
	return mix(kind < 0.24 ? grain : (kind < 0.36 ? fallow : hay), mean_color, smoothstep(9000.0, 24000.0, away));
}

// Patches of some kilometres that never line up: three sizes, turned against each other.
float large_patches(vec2 land) {
	vec2 a = mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83)) * land;
	vec2 b = mat2(vec2(0.34, 0.94), vec2(-0.94, 0.34)) * land;
	return textureLod(noise_tex, land * 0.000071, 0.0).r * 0.40 + textureLod(noise_tex, a * 0.000127 + 0.31, 0.0).r * 0.35 + textureLod(noise_tex, b * 0.000223 + 0.67, 0.0).r * 0.25;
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

void fragment() {
	vec2 xz = world_pos.xz;
	vec2 land = xz + pattern_zero;
	float cold = world_pos.y * climate_share;
	float away = distance(world_pos, CAMERA_POSITION_WORLD);
	vec2 dx = dFdx(xz);
	vec2 dy = dFdy(xz);
	float seen = sqrt(max(length(dx) * length(dy), 0.0001)) * 0.8;
	float copies = clamp(log2(max(away, 700.0) / 700.0), 0.0, 6.0);

	vec2 surface = surface_at(xz);
	float lake = surface.x;
	float cover = surface.y;
	float water = smoothstep(0.40, 0.46, lake);
	bool bed = water > 0.0 && max(abs(xz.x), abs(xz.y)) < lakes_dug;
	if (bed) {
		water = 0.0;
	}
	if (aloft > 0.0) {
		// Rivers are narrower than a pixel up here: found by how much of it is water.
		float lod = max(log2(seen / 25.0) + 0.7, 1.0);
		float thin = textureLod(middle_lakes, (xz - middle_frame.xy) / middle_frame.zw, lod).r * exp2(lod);
		water = max(water, smoothstep(0.45, 1.1, thin) * 0.8 * aloft * step(0.5, fine_share(xz)));
	}
	vec3 color = vec3(0.0);
	vec3 n = vec3(0.0, 1.0, 0.0);
	float rough = 0.95;
	float mirror_rough = mix(0.95, 0.70, wetness);  // for the sky in it, see surface_light
	float shine = 0.25;
	float open_sky = 1.0;
	// The bed of a lake gets its colour at the end: nothing to work out for it.
	if (water < 1.0 && !bed) {
		// Shape.
		vec4 relief = relief_at(xz, dx, dy);
		// A wall some kilometres away is one great face: only a part of its small hollows shows.
		float face = smoothstep(0.55, 1.0, length(relief.xy)) * smoothstep(500.0, 1500.0, away);
		if (face > 0.0) {
			relief = mix(relief, relief_at(xz, dx + sign(dx) * 48.0, dy + sign(dy) * 48.0), face * 0.65);
		}
		n = normalize(vec3(-relief.x, 1.0, -relief.y));
		float gully = 1.0 - relief.z;
		float ridge = relief.w;
		float slope = length(relief.xy);
		float steep = 1.0 - 1.0 / sqrt(1.0 + slope * slope * 1.2);

		Ice glacier = Ice(0.0, 0.0, 0.0, 0.0);
		if (has_ice) {
			vec2 at = (xz - middle_frame.xy) / middle_frame.zw;
			glacier = ice_at(at);
			if (glacier.cover > 0.0) {
				// Ice lies smooth: the plain slope, without the gullies of the land.
				vec2 cell = 25.0 / middle_frame.zw;
				vec2 fall = vec2(textureLod(middle_heights, at + vec2(cell.x, 0.0), 0.0).r - textureLod(middle_heights, at - vec2(cell.x, 0.0), 0.0).r,
						textureLod(middle_heights, at + vec2(0.0, cell.y), 0.0).r - textureLod(middle_heights, at - vec2(0.0, cell.y), 0.0).r) * METRES / 50.0;
				relief = mix(relief, vec4(fall, 0.5, 0.75), glacier.cover);
				n = normalize(vec3(-relief.x, 1.0, -relief.y));
				gully = 1.0 - relief.z;
				ridge = relief.w;
				slope = length(relief.xy);
				steep = 1.0 - 1.0 / sqrt(1.0 + slope * slope * 1.2);
			}
		}

		// Noise in four sizes. Large ones are fixed, fine ones grow with distance.
		float vast = textureLod(noise_tex, land * 0.00062, 2.0).r * 0.55 + textureLod(noise_tex, vec2(land.y, -land.x) * 0.00023 + 0.3, 2.0).r * 0.45;
		float broad = textureLod(noise_tex, land * 0.0031 + 0.31, log2(max(seen * 0.8, 1.0))).r;
		float medium = scaled_noise(land, 0.013, copies, seen);
		float fine = scaled_noise(land + 3.1, 0.055, copies, seen);

		// Meadows below, alps above; lighter where they catch the sun, moist in hollows.
		color = meadow_color(land * 0.4, world_pos.y, noise_tex) * (0.75 + 0.5 * medium);
		vec3 pasture = mix(by_season(vec3(0.088, 0.140, 0.030), vec3(0.074, 0.128, 0.026), vec3(0.112, 0.122, 0.032), vec3(0.150, 0.132, 0.070)),
				by_season(vec3(0.150, 0.165, 0.045), vec3(0.122, 0.158, 0.038), vec3(0.176, 0.142, 0.046), vec3(0.200, 0.168, 0.096)), smoothstep(0.35, 0.65, broad));
		color = mix(color, pasture * (0.7 + 0.6 * medium), 0.6);
		color = mix(color, by_season(vec3(0.150, 0.130, 0.058), vec3(0.112, 0.138, 0.044), vec3(0.172, 0.112, 0.046), vec3(0.160, 0.130, 0.076)) * (0.7 + 0.6 * medium), smoothstep(tree_line - 80.0, tree_line + 30.0, cold + (broad - 0.5) * 80.0) * 0.8);

		// Woods: the same as TrueShape.wood_at(), with ragged edges, avalanche
		// gullies and ribs on top. The gentle land below is cleared and tilled.
		float farmed = smoothstep(130.0, 70.0, cold) * smoothstep(0.045, 0.012, steep);
		float wood = (vast - 0.5) * 2.0 + (textureLod(noise_tex, land * 0.0031 + 0.31, 2.0).r - 0.5) * 0.7 + mix(-0.06, 0.26, smoothstep(0.12, 0.60, slope));
		float line = (cold - tree_line - (ridge - 0.5) * 50.0) / 130.0;
		float ragged = (medium - 0.5) * 0.22 + (fine - 0.5) * 0.22;
		float cut = smoothstep(0.62, 0.85, gully) * smoothstep(0.08, 0.2, steep) * 0.25;
		// Seen from a journey the edges far away are soft, else the land is full of spots.
		float high_up = aloft * smoothstep(5000.0, 22000.0, away);
		float large = high_up > 0.0 ? large_patches(land) : 0.5;
		if (high_up > 0.0) {
			// Woods on hills and slopes, open land in the flat.
			float far_wood = (large - 0.5) * 2.6 + (vast - 0.5) * 0.35 + mix(-0.26, 0.40, smoothstep(0.06, 0.38, slope)) + (ridge - 0.5) * 0.25;
			wood = mix(wood, far_wood, high_up);
			ragged *= 1.0 - 0.6 * high_up;
		}
		float forest = smoothstep(mix(-0.02, -0.12, high_up), mix(0.06, 0.20, high_up), wood + ragged - cut) * (1.0 - smoothstep(-0.25, 0.10, line - wood * 0.4 + ragged * 1.2));
		if (has_cover) {
			forest = max(forest * smoothstep(-0.42, -0.10, cover + ragged * 0.4), smoothstep(0.1, 0.8, cover));
			farmed *= smoothstep(-0.6, -0.3, cover);
		}
		if (farmed > 0.0 && forest < 1.0) {
			color = mix(color, fields(land, away), farmed * (1.0 - high_up) * smoothstep(0.38, 0.56, broad * 0.6 + medium * 0.4) * 0.85);
		}
		float crown_light = 0.0;
		if (forest > 0.0) {
			// Crowns: small heaps, lit on the side of the sun.
			float crowns = scaled_noise(land, 0.024, copies, seen);
			float towards_sun = scaled_noise(land + sun_dir.xz * 0.6 * exp2(copies), 0.024, copies, seen);
			crown_light = clamp(0.42 + (crowns - towards_sun) * 3.4 + (fine - 0.5) * 1.3 + (relief.z - 0.5) * 0.5, 0.0, 1.0);
			float beech = smoothstep(0.30, 0.62, broad * 0.6 + vast * 0.2 + medium * 0.2) * smoothstep(290.0, 120.0, cold);
			vec3 needles = mix(vec3(0.008, 0.026, 0.020), vec3(0.062, 0.112, 0.032), crown_light);
			vec3 autumn_leaves = mix(vec3(0.170, 0.076, 0.026), vec3(0.262, 0.168, 0.036), smoothstep(0.35, 0.65, crowns)) * (0.35 + 1.1 * crown_light);
			vec3 leaves = by_season(mix(vec3(0.034, 0.064, 0.016), vec3(0.125, 0.172, 0.036), crown_light),
					mix(vec3(0.020, 0.050, 0.012), vec3(0.084, 0.138, 0.028), crown_light), autumn_leaves,
					mix(vec3(0.050, 0.040, 0.036), vec3(0.135, 0.112, 0.098), crown_light));
			// Larches stand near the tree line inside the Alps, not on their northern edge:
			// fresh green, golden in autumn, bare in winter. As TrueShape.INNER_ALPS.
			float larch = smoothstep(16000.0, 24000.0, land.y) * smoothstep(0.46, 0.60, medium * 0.5 + broad * 0.5) * smoothstep(tree_line - 130.0, tree_line - 40.0, cold);
			larch = max(larch * 0.6, larches_rule * smoothstep(0.62, 0.40, medium * 0.5 + broad * 0.5) * 0.92);
			vec3 larches = by_season(mix(vec3(0.030, 0.058, 0.018), vec3(0.090, 0.140, 0.034), crown_light),
					mix(vec3(0.022, 0.052, 0.018), vec3(0.070, 0.120, 0.034), crown_light),
					mix(vec3(0.120, 0.070, 0.016), vec3(0.330, 0.214, 0.040), crown_light),
					mix(vec3(0.050, 0.038, 0.030), vec3(0.140, 0.108, 0.086), crown_light));
			needles = mix(needles, larches, larch);
			color = mix(color, mix(needles, leaves, beech), forest);
		}

		if (aloft > 0.0) {
			// From here only large patches count: warm meadows and tilled land, dark cool woods.
			// Up high small patches melt together, else the land looks like camouflage.
			float patches = smoothstep(0.30, 0.70, mix(broad * 0.6 + vast * 0.25 + medium * 0.15, 0.5 + (0.5 - large) * 2.0 + (vast - 0.5) * 0.4, high_up));
			float woods = mix(smoothstep(0.10, 0.90, forest), forest, high_up);
			vec3 open_land = color * mix(vec3(0.98, 1.12, 0.88), mix(vec3(1.42, 1.28, 0.86), vec3(0.94, 0.96, 0.92), season.z + season.w), patches);
			vec3 wooded = color * vec3(0.50, 0.66, 0.72);
			color = mix(color, mix(open_land, wooded, clamp(woods, 0.0, 1.0)) * mix(1.0, 0.92 + 0.16 * fine, 0.5), aloft);
		}

		// Where a slide went over the land: brown and grey earth, heaps of broken rock, trunks and mud.
		if (cover < -0.30) {
			// Turned against each other, so that no copy of the pattern shows from a summit.
			vec2 flow = mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83)) * land;
			float tongues = textureLod(noise_tex, flow * vec2(0.00105, 0.00046) + 0.17, log2(max(seen * 0.28, 1.0))).r;
			float heaps = textureLod(noise_tex, flow.yx * vec2(0.0027, -0.0034) + 0.61, log2(max(seen * 0.8, 1.0))).r;
			float bared = smoothstep(-0.50, -0.80, cover + ragged * 0.6 + (tongues - 0.5) * 0.9 + (heaps - 0.5) * 0.5);
			vec3 earth = mix(vec3(0.105, 0.080, 0.054), vec3(0.215, 0.170, 0.118), smoothstep(0.35, 0.65, heaps * 0.7 + medium * 0.3));
			vec3 rubble = mix(vec3(0.160, 0.142, 0.116), vec3(0.355, 0.320, 0.262), smoothstep(0.32, 0.68, heaps * 0.5 + fine * 0.5));
			vec3 slid = mix(earth, rubble, smoothstep(0.43, 0.57, tongues * 0.6 + heaps * 0.25 + fine * 0.15 + steep * 0.8));
			color = mix(color, slid * mix(1.10, 0.60, smoothstep(0.35, 0.85, gully)), bared);
		}

		// Rock: limestone in tilted layers, dark cracks in the gullies, scree below.
		// Beds a hundred metres thick run through the whole wall; grass holds on
		// the soft ones, in long ledges and not in spots.
		float dip = world_pos.y + dot(land, vec2(0.10, -0.16)) + (vast - 0.5) * 90.0;
		float thick_beds = smoothstep(0.38, 0.62, textureLod(noise_tex, vec2(dip * 0.0024 + 0.13, dot(land, vec2(0.00021, 0.00027))), log2(max(seen * 0.6, 1.0))).r);
		float wall = smoothstep(0.20, 0.34, steep);
		float broken = ((medium - 0.5) * 0.10 + (fine - 0.5) * 0.10) * mix(1.0, 0.35, wall) + (gully - 0.5) * 0.10 + (thick_beds - 0.4) * 0.10 * wall;
		float high = smoothstep(tree_line - 110.0, tree_line + 60.0, cold);
		float rocky = smoothstep(0.0, 0.10, steep + broken - mix(0.33, 0.165, high));
		// Above the last grass there is only rock, scree and ice.
		rocky = max(rocky, smoothstep(tree_line + 190.0, tree_line + 330.0, cold + (medium - 0.5) * 160.0));
		float scree = smoothstep(0.0, 0.08, steep + broken - mix(0.30, 0.16, high)) * smoothstep(0.42, 0.62, gully) * (0.4 + 0.6 * high);
		color = mix(color, vec3(0.262, 0.255, 0.240) * (0.75 + 0.5 * fine) * mix(1.0, 0.55, aloft), scree * (1.0 - forest * 0.7));
		float bands = 0.5;
		if (rocky > 0.0) {
			float beds = exp2(-floor(copies * 0.6));
			float layers = textureLod(noise_tex, vec2(dip * 0.0060, dot(land, vec2(0.0011, 0.0014))), log2(max(seen * 1.5, 1.0))).r;
			float thin_layers = textureLod(noise_tex, vec2(dip * 0.034 * beds + 0.4, dot(land, vec2(0.0050, 0.0034))), log2(max(seen * beds * 8.7, 1.0))).r;
			bands = clamp((layers - 0.5) * 1.7 + (thin_layers - 0.5) * 0.7 + 0.5, 0.0, 1.0);
			bands = mix(0.5, bands, smoothstep(0.30, 0.62, medium * 0.5 + broad * 0.5));  // never evenly striped
			vec3 rock = mix(vec3(0.115, 0.122, 0.138), vec3(0.350, 0.342, 0.322), bands);
			rock *= mix(1.15, mix(0.52, 0.74, face), smoothstep(0.35, 0.85, gully)) * (0.55 + 0.50 * fine + 0.40 * medium);
			rock = mix(rock, vec3(0.27, 0.215, 0.150), smoothstep(0.58, 0.75, broad) * 0.25);
			// Close enough to see joints and beds: the painted rock of the near ground.
			if (rocky > 0.0 && away < 6000.0) {
				vec3 bend;
				vec3 painted = rock_surface(world_pos * 0.25, n, 1.0, away, bend);
				float close = smoothstep(6000.0, 2500.0, away);
				// From afar the beds speak, not the spots of the pattern.
				float calmer = smoothstep(250.0, 1200.0, away);
				painted = mix(painted, PALE_ROCK * mix(0.55, 1.30, thick_beds * 0.55 + bands * 0.45), calmer * 0.80);
				rock = mix(rock, painted * mix(1.1, mix(0.6, 0.80, face), smoothstep(0.35, 0.85, gully)), close * 0.85);
				n = normalize(n + bend * mix(0.5, 0.12, calmer) * close * rocky);
			}
			// From above in full light bare limestone looks like snow: greyer, with grass on its ledges.
			rock = mix(rock, mix(rock * vec3(0.50, 0.52, 0.50), vec3(0.085, 0.105, 0.045), 0.35 * (1.0 - bands)), aloft);
			color = mix(color, rock, rocky);
			n = normalize(n + vec3(0.0, (bands - 0.5) * 0.35 * rocky, 0.0));
		}

		if (glacier.bare > 0.0) {
			// Where ice lay a hundred years ago nothing grows yet: pale rubble, worn rock.
			vec3 young = mix(vec3(0.205, 0.196, 0.180), vec3(0.400, 0.385, 0.355), clamp(0.5 + (fine - 0.5) * 1.2 + (medium - 0.5) * 0.9 - (gully - 0.5) * 0.7, 0.0, 1.0));
			color = mix(color, young, glacier.bare * 0.9);
		}
		if (smooth_wide > 0.0 && away < 1100.0) {
			// Right below a flier: tufts, stones and hollows, which no place shows here.
			float tufts = textureLod(noise_tex, land * 0.0173 + 0.7, log2(max(seen * 0.0173 * 256.0, 1.0))).r;
			float grains = textureLod(noise_tex, (mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * land) * 0.0471, log2(max(seen * 0.0471 * 256.0, 1.0))).r;
			float dots = (tufts - 0.5) * 0.7 + (grains - 0.5) * 0.7;
			color *= 1.0 + dots * smoothstep(1100.0, 350.0, away) * (1.0 - forest * 0.6);
			color = mix(color, color * vec3(0.72, 0.95, 0.62), smoothstep(0.06, 0.20, tufts - 0.5) * smoothstep(1100.0, 350.0, away) * (1.0 - rocky) * 0.6);
		}

		// Old snow: closed above, tongues in shaded gullies, bands on the ledges.
		float snow_line = dot(snow_lines, season);
		float reach_down = cold + (gully - 0.5) * 120.0 + (0.5 - ridge) * 60.0 - n.z * 60.0 + (broad - 0.5) * 70.0 + (medium - 0.5) * 50.0 + (fine - 0.5) * 24.0;
		// Glaciers cling to steeper walls than snow does.
		float ice = smoothstep(780.0, 980.0, cold);
		float holds = smoothstep(0.42 + 0.16 * ice, 0.27 + 0.10 * ice, steep - (bands - 0.45) * 0.17 - (gully - 0.5) * 0.24 + (ridge - 0.5) * 0.10);
		float snow = smoothstep(snow_line - 14.0, snow_line + 26.0, reach_down) * holds;
		snow *= (1.0 - forest * 0.75) * (1.0 - glacier.cover);
		color = mix(color, mix(vec3(0.42, 0.49, 0.61), vec3(0.61, 0.645, 0.70), smoothstep(0.75, 0.35, gully)) * (0.90 + 0.16 * fine), snow);
		if (glacier.cover > 0.0) {
			float cleft;
			float dirt;
			color = mix(color, ice_color(glacier, land, seen, slope, world_pos.y + SEA_LEVEL, cleft, dirt), glacier.cover);
			// One wall of a crevasse looks down the valley, the other one up.
			n = normalize(n + vec3(relief.x, 0.0, relief.y) * cleft * 1.4 * glacier.cover);
		}
		color *= mix(1.0, 0.62, wetness * (1.0 - max(snow, glacier.cover)));

		// Fresh snow, as on the near ground; trees show dark through it.
		float spots = broad * 0.35 + medium * 0.35 + fine * 0.30;
		float white = smoothstep(spots * 0.75, spots * 0.75 + 0.22, fresh_snow(world_pos.y)) * smoothstep(0.55, 0.36, steep - (bands - 0.5) * 0.25 * rocky);
		white *= 1.0 - forest * mix(0.75 - 0.45 * crown_light, 0.62 - 0.55 * crown_light, season.w);
		color = mix(color, SNOW_COLOR * (0.92 + 0.12 * fine), white);
		snow = max(snow, white);

		// Hollows see less of the sky.
		open_sky = mix(0.52, 1.0, smoothstep(0.15, 0.62, ridge)) * mix(1.0, 0.80, smoothstep(0.5, 0.95, gully));
		color *= mix(1.0, open_sky, 0.55);
		rough = mix(0.95, 0.70, wetness * (1.0 - snow));
	}

	// A lake: a mirror of the sky with streaks of wind, turquoise at the shore.
	// As rough as its waves together, so the sun draws a broad path.
	if (water > 0.0) {
		float streaks = textureLod(noise_tex, land * vec2(0.00042, 0.00011) + wind_travel * 0.00002, 1.0).r;
		float calm = smoothstep(0.32, 0.68, streaks * 0.8 + textureLod(noise_tex, land * 0.0011, 2.0).r * 0.2);
		calm = mix(calm, 0.5 + 0.3 * (textureLod(noise_tex, land * 0.00009, 3.0).r - 0.5), aloft);
		vec3 deep = mix(vec3(0.006, 0.060, 0.115), vec3(0.010, 0.085, 0.140), calm);
		deep = mix(deep, vec3(0.018, 0.058, 0.070), aloft);
		color = mix(color, mix(deep, vec3(0.030, 0.190, 0.190), smoothstep(0.92, 0.5, lake) * 0.6), water);
		rough = mix(rough, mix(0.44, 0.31, calm), water);
		mirror_rough = mix(mirror_rough, mix(0.44, 0.31, calm), water);
		shine = mix(shine, mix(0.32, 0.16, aloft), water);
		rough = mix(rough, 0.36, water * aloft);
		open_sky = mix(open_sky, 1.0, water);
		n = normalize(mix(n, vec3(0.0, 1.0, 0.0), water));
	}

	if (bed) {
		// Gravel and mud under the water. The coarse net cuts corners at steep
		// shores: what it lifts out of the lake is foot of the cliff.
		float over = stands - (sea_height(xz, net.x) - SEA_LEVEL);
		color = mix(vec3(0.150, 0.140, 0.105), vec3(0.300, 0.275, 0.225) * (0.7 + 0.6 * textureLod(noise_tex, world_pos.xy * 0.02, 0.0).r), smoothstep(-1.5, -0.2, over));
	}
	if (aloft > 0.0) {
		color *= 1.0 - 0.50 * puff_shade(xz) * aloft;
	}
	ALBEDO = color;
	AO = open_sky;
	AO_LIGHT_AFFECT = 0.0;
	fine_rough = rough;
	fine_normal = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	ROUGHNESS = mirror_rough;
	SPECULAR = shine;
	NORMAL = normalize(VIEW_MATRIX[1].xyz);

	// Alpenglow: the red sky lights the highest walls while the valleys are dark.
	vec2 low_sun = normalize(sun_dir.xz + vec2(0.0001));
	float faces_sun = smoothstep(-0.15, 0.75, dot(n.xz, low_sun) * 1.4 + n.y * 0.25);
	float glows = sky_pastel * smoothstep(0.10, -0.02, sun_dir.y) * smoothstep(-0.12, -0.05, sun_dir.y);
	glows *= 1.0 + 0.9 * sky_fire.x;  // stronger on a burning evening
	EMISSION = ALBEDO * alpenglow * faces_sun * glows * smoothstep(300.0, 560.0, cold) * light_reaches(world_pos) * 0.6;
	EMISSION += glow_of_night(ALBEDO, sun_dir) * (1.0 - water);
}
