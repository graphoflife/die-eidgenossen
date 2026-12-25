shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "include/ground_color.gdshaderinc"
#include "include/snow.gdshaderinc"
#include "include/patterns.gdshaderinc"
#include "include/rock_surface.gdshaderinc"
#include "include/rain_rings.gdshaderinc"

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D grain_tex : repeat_enable, filter_nearest_mipmap;
uniform sampler2D height_tex : repeat_disable, filter_nearest;
uniform sampler2D height_smooth_tex : repeat_disable, filter_linear;  // the same heights, for reading between the points
uniform sampler2D forest_tex : repeat_disable, filter_linear;
uniform sampler2D water_tex : repeat_disable, filter_linear;
// 1 on lids over passages: at their edges the picture of the heights drops away on purpose and must not look like a wall.
uniform float is_lid = 0.0;
uniform sampler2D trodden_tex : repeat_disable, filter_linear;  // 1 on lanes, 0 from 6 m away
uniform sampler2D bank_tex : repeat_disable, filter_linear;  // 1 where people dug or heaped up earth
uniform float turf_holds = 0.0;  // see terrain_shape.gd
uniform float painted_look = 0.0;  // 1 = soft edge of the paths, faint roots, see plant_style.gd
uniform float skirt_depth = 8.0;
uniform float ways_built = 1.0;  // 0 = trails that feet and hoofs alone have made
global uniform float wetness;
global uniform float rain_amount;
const float RINGS_TO = 13.0;  // metres from the eye up to which rings of drops are drawn

varying vec3 world_pos;
varying vec3 world_normal;
varying vec3 lit_pos;
#define FINE_SURFACE
#include "include/surface_light.gdshaderinc"

// Side of the land: its heights have one point per metre, and one more at the end.
#define LAND_SIZE float(textureSize(height_tex, 0).x - 1)
#include "include/tended.gdshaderinc"

// Metres from bare ground: 0 in the wheel tracks and on foot paths.
float lane_distance(vec2 xz) {
	return (1.0 - textureLod(trodden_tex, xz / LAND_SIZE + 0.5, 0.0).r) * 6.0;
}

vec2 grid_uv(vec2 xz) {
	return (xz + LAND_SIZE * 0.5 + 0.5) / (LAND_SIZE + 1.0);
}

// A pattern on level ground, and from the side on slopes, where it would smear.
vec4 slope_pattern(vec3 p, vec3 n, float scale, float layer, float mixing, out vec3 tilt) {
	float side = smoothstep(0.78, 0.66, n.y);
	vec4 found = vec4(0.5, 0.5, 0.0, 0.0);
	tilt = vec3(0.0);
	if (side < 1.0) {
		// On slopes the second look comes from the side, so one is enough here.
		found = side > 0.0 ? pattern(p.xz * scale, layer) : varied_pattern(p.xz * scale, layer, mixing);
		tilt = vec3(found.z, 0.0, found.w);
	}
	if (side > 0.0) {
		float east = smoothstep(0.46, 0.54, abs(n.x) / (abs(n.x) + abs(n.z) + 0.0001));
		vec4 wall = vec4(0.0);
		vec3 wall_tilt = vec3(0.0);
		if (east > 0.0) {
			vec4 part = pattern(p.zy * scale * 0.9, layer);
			wall += part * east;
			wall_tilt += vec3(0.0, part.w, part.z) * east;
		}
		if (east < 1.0) {
			vec4 part = pattern(p.xy * scale * 0.9, layer);
			wall += part * (1.0 - east);
			wall_tilt += vec3(part.z, part.w, 0.0) * (1.0 - east);
		}
		side = smoothstep(0.35, 0.65, side + (wall.x - found.x) * 0.5);
		found = mix(found, wall, side);
		tilt = mix(tilt, wall_tilt, side);
	}
	return found;
}

float stored_height(ivec2 at) {
	return texelFetch(height_tex, clamp(at, ivec2(0), textureSize(height_tex, 0) - 1), 0).r;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 1.0)).xyz;
	ivec2 at = ivec2(round(world_pos.xz + LAND_SIZE * 0.5));
	float height = stored_height(at);
	if (IN_SHADOW_PASS) {
		// The shadow comes from a coarse net, which must never rise above the fine one.
		height = min(height, min(min(stored_height(at + ivec2(2, 0)), stored_height(at - ivec2(2, 0))), min(stored_height(at + ivec2(0, 2)), stored_height(at - ivec2(0, 2)))));
	} else if (UV.y > 0.0) {
		// Before a coarser net takes over, points it lacks slide onto its lines, so nobody sees the change.
		float slide = smoothstep(0.80, 0.97, distance(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz) / UV.y);
		int gap = int(UV.x + 0.5);
		ivec2 between = (at / gap) % 2;
		if (slide > 0.0 && between.x + between.y > 0) {
			ivec2 aside = ivec2(between.x, -between.y) * gap;
			height = mix(height, (stored_height(at - aside) + stored_height(at + aside)) * 0.5, slide);
		}
	}
	world_normal = NORMAL;
	if (!IN_SHADOW_PASS) {
		world_normal = normalize(vec3(stored_height(at - ivec2(1, 0)) - stored_height(at + ivec2(1, 0)), 2.0,
				stored_height(at - ivec2(0, 1)) - stored_height(at + ivec2(0, 1))));
	}
	world_pos.y = height + VERTEX.y * skirt_depth;
	VERTEX.y = world_pos.y - MODEL_MATRIX[3].y;
	NORMAL = world_normal;
	lit_pos = world_pos;
}

// Noise without a visible repetition, about 0-1. Fades by itself with distance.
float grain_at(vec2 xz) {
	return texture(noise_tex, xz * 0.19).r * 0.58 + texture(noise_tex, vec2(xz.y, -xz.x) * 0.063 + 0.2).r * 0.42;
}

// Roots creep over the forest floor: thin winding ridges. x = how much root, yz = tilt.
vec3 roots_at(vec2 xz) {
	const float WIDE = 0.030;
	float here = textureLod(noise_tex, xz * 0.047, 1.0).r - 0.5;
	vec2 slope = vec2(textureLod(noise_tex, (xz + vec2(0.12, 0.0)) * 0.047, 1.0).r, textureLod(noise_tex, (xz + vec2(0.0, 0.12)) * 0.047, 1.0).r) - 0.5 - here;
	float width = WIDE * clamp(length(slope) * 40.0, 0.15, 1.0);
	return vec3(smoothstep(width, width * 0.4, abs(here)), sign(here) * normalize(slope + 0.0001) * smoothstep(width, 0.0, abs(abs(here) - width * 0.6)));
}

// Wind lays snow in soft waves: how much they tilt it.
vec3 snow_waves(vec2 xz) {
	const vec2 WAVES = vec2(0.075, 0.034);
	float here = textureLod(noise_tex, xz * WAVES, 1.0).r;
	vec2 beside = vec2(textureLod(noise_tex, (xz + vec2(0.35, 0.0)) * WAVES, 1.0).r, textureLod(noise_tex, (xz + vec2(0.0, 0.35)) * WAVES, 1.0).r);
	return vec3(beside.x - here, 0.0, beside.y - here) * -4.0;
}

void fragment() {
	vec2 xz = world_pos.xz;
	vec3 n = normalize(world_normal);
	float soft = textureLod(noise_tex, xz * 0.013, 0.0).r;
	float grain = grain_at(xz);
	float grain_big = texture(grain_tex, xz * 0.017).r;
	float away = distance(world_pos, CAMERA_POSITION_WORLD);
	// Coarse grain turns into speckles far away, so it fades out.
	grain_big = mix(grain_big, 0.5, smoothstep(120.0, 500.0, away));

	// The wide nets far away skip points. Slopes read from all heights keep lanes and rock free of teeth.
	float wide_net = smoothstep(95.0, 120.0, away);
	if (wide_net > 0.0) {
		vec2 uv = grid_uv(xz);
		float STEP = 1.0 / (LAND_SIZE + 1.0);
		vec3 slope = vec3(textureLod(height_smooth_tex, uv - vec2(STEP, 0.0), 0.0).r - textureLod(height_smooth_tex, uv + vec2(STEP, 0.0), 0.0).r, 2.0,
				textureLod(height_smooth_tex, uv - vec2(0.0, STEP), 0.0).r - textureLod(height_smooth_tex, uv + vec2(0.0, STEP), 0.0).r);
		n = normalize(mix(n, normalize(slope), wide_net));
	}
	// Below and above a ledge the slope jumps within one metre from flat to upright. Drawn between the two,
	// half the wall would be meadow or rubble, in teeth: there the triangle itself says how steep it is.
	vec3 face = normalize(cross(dFdx(world_pos), dFdy(world_pos)));
	face *= face.y < 0.0 ? -1.0 : 1.0;
	// Which side a pattern is painted from: close by the triangle itself, or steps between two heights smear it.
	vec3 painted_from = normalize(mix(face, n, max(wide_net, smoothstep(50.0, 90.0, away))));
	vec2 grows = textureLod(forest_tex, xz / LAND_SIZE + 0.5, 0.0).rg;
	float turned_down = smoothstep(0.08, 0.25, n.y - face.y) * smoothstep(0.45, 0.32, face.y);
	// On bare rock steps the level part ends where its triangles end; elsewhere turf rounds the edge off.
	float turned_up = smoothstep(0.08, 0.25, face.y - n.y) * max(is_lid, smoothstep(0.5, 0.9, grows.g) * smoothstep(0.80, 0.92, face.y) * (1.0 - wide_net));
	float rounded = n.y;
	n = normalize(mix(n, face, mix(max(turned_down, turned_up), turned_up, is_lid)));

	// Painted detail near the camera; from afar only colour counts.
	float near = 1.0 - smoothstep(40.0, 95.0, away);
	// Pebbles, roots and wheel tracks only show close by.
	float close = 1.0 - smoothstep(25.0, 50.0, away);
	vec3 relief = vec3(0.0);
	vec2 trodden = textureLod(trodden_tex, xz / LAND_SIZE + 0.5, 0.0).rg;
	float to_lane = (1.0 - trodden.r) * 6.0;
	float street = trodden.g;
	// Nothing of the soil shows between closely laid paving.
	bool paved = street > 0.95;
	float forest = grows.r;
	float dug = textureLod(bank_tex, grid_uv(xz), 0.0).r;
	float under = textureLod(water_tex, grid_uv(xz), 0.0).r - world_pos.y;
	// Under a closed cover of snow nothing of the ground shows: only the snow is painted, as below.
	bool buried = fresh_snow(world_pos.y) > 0.995 && n.y > 0.76 && forest < 0.01 && grows.g < 0.05 && dug < 0.01 && to_lane > 4.0 && under < -0.8;
	if (buried) {
		vec3 waves = near > 0.0 ? snow_waves(xz) * near : vec3(0.0);
		// Close by the turf below still gives the snow its fine grain.
		vec3 grains = vec3(0.0);
		if (close > 0.0) {
			slope_pattern(world_pos, n, 0.36, GRASS, soft, grains);
		}
		ALBEDO = SNOW_COLOR * (0.94 + 0.10 * grain);
		fine_rough = 0.78;
		fine_normal = (VIEW_MATRIX * vec4(normalize(n + waves + grains * 0.075 * close), 0.0)).xyz;
		ROUGHNESS = fine_rough;
		SPECULAR = 0.5;
		NORMAL = (VIEW_MATRIX * vec4(normalize(n + waves), 0.0)).xyz;
	} else {
		vec4 turf = near > 0.0 && !paved ? slope_pattern(world_pos, n, 0.36, GRASS, soft, relief) : vec4(0.5, 0.5, 0.0, 0.0);

		// Bare earth where it gets steep. Grass holds on steep meadows, thin and
		// torn between the bare spots.
		float steep = max(1.0 - n.y - turf_holds, 0.0);
		float broken = (grain_big - 0.5) * 0.08 + (soft - 0.5) * 0.14 + (grain - 0.5) * 0.10;
		float bare = smoothstep(0.21, 0.30, steep + broken - 0.04 - (0.5 - turf.x) * 0.12) * 0.85;
		// Worn places in the turf, mostly near lanes and under trees.
		float worn_spots = smoothstep(0.60, 0.72, grain * 0.55 + soft * 0.35 + (0.5 - turf.x) * 0.35 + smoothstep(4.5, 1.2, to_lane) * 0.16) * near;
		bare = max(bare, worn_spots * 0.75 * (1.0 - forest));
		// Fresh rubble after a rockslide: earth and broken stone, hardly a blade of green.
		float raw = smoothstep(0.25, 0.60, grows.g + (soft - 0.5) * 0.35 + (grain - 0.5) * 0.25);
		bare = max(bare, raw);
		float rocky = smoothstep(0.32, 0.38, steep + broken) * (1.0 - dug * 0.9);
		// Broken stones gather below and beside the rock.
		float scree = smoothstep(0.27, 0.35, steep + broken * 1.4) * smoothstep(0.48, 0.64, soft * 0.6 + grain * 0.4) * (1.0 - rocky) * (1.0 - forest * 0.6) * mix(0.25, 1.0, smoothstep(60.0, 200.0, world_pos.y));
		scree = max(scree, raw * smoothstep(0.34, 0.52, soft * 0.45 + grain * 0.55) * (1.0 - rocky) * 0.95);
		scree = max(scree, dug * bare * smoothstep(0.52, 0.68, soft * 0.7 + grain * 0.3) * 0.45);
		// Soil is only looked up where some of it shows.
		bool soil_shows = near > 0.0 && !paved && rocky < 1.0 && (bare > 0.0 || to_lane < 2.6 || forest > 0.04);
		vec4 clods = soil_shows ? varied_pattern(xz * 0.33, SOIL, soft) : vec4(0.4, 0.42, 0.0, 0.0);
		vec3 clod_relief = vec3(clods.z, 0.0, clods.w) * 0.8 * near;
		relief *= 0.5 * near;

		// Meadow with clover, moss and dry spots in several sizes.
		vec4 farmed = tended_at(xz);
		vec3 color = tended_color(meadow_color(xz, world_pos.y, noise_tex), farmed) * mix(1.0, 0.50 + 0.85 * furrow_at(xz, farmed.a), farmed.b * near) * (0.80 + 0.4 * grain) * mix(1.0, 0.22 + 1.62 * turf.y, near);
		float spots = texture(noise_tex, xz * 0.057 + 0.31).r;
		color *= mix(vec3(0.70, 0.92, 0.72), vec3(1.22, 1.08, 0.92), smoothstep(0.30, 0.70, spots * 0.6 + grain * 0.4));

		// Forest floor: needles and moss, in autumn fallen leaves, with roots.
		if (forest > 0.02) {
			vec3 moss = by_season(vec3(0.070, 0.115, 0.028), vec3(0.056, 0.100, 0.022), vec3(0.092, 0.092, 0.024), vec3(0.075, 0.085, 0.036));
			vec3 litter = by_season(vec3(0.098, 0.058, 0.032), vec3(0.090, 0.056, 0.030), vec3(0.200, 0.096, 0.026), vec3(0.108, 0.070, 0.044));
			vec3 floor_color = mix(litter, moss, smoothstep(0.40, 0.60, soft * 0.7 + grain * 0.3)) * (0.6 + 0.8 * grain) * mix(1.0, 0.35 + 1.6 * clods.y, near);
			float leafy = smoothstep(0.25, 0.65, forest + (grain_big - 0.5) * 0.35);
			if (close > 0.0 && leafy > 0.3 && steep < 0.3) {
				vec3 roots = roots_at(xz);
				roots *= close * smoothstep(0.46, 0.60, soft + (grain - 0.5) * 0.3);
				floor_color = mix(floor_color, vec3(0.125, 0.092, 0.064) * (0.6 + 0.8 * grain), roots.x * mix(0.85, 0.30, painted_look));
				clod_relief.xz += roots.yz * mix(0.55, 0.20, painted_look);
			}
			color = mix(color, floor_color, leafy);
			relief = mix(relief, clod_relief, leafy);
		}

		// Earth in layers of dark humus and lighter loam.
		if (bare > 0.0) {
			float layer = 0.5 + 0.5 * sin(world_pos.y * 5.0 + soft * 16.0 + grain * 3.0);
			vec3 earth = mix(vec3(0.080, 0.060, 0.040), vec3(0.178, 0.138, 0.090), clamp(layer * 0.6 + grain * 0.5, 0.0, 1.0)) * mix(1.0, 0.35 + 1.6 * clods.y, near);
			// Moss and grass hang over the edge.
			float green = smoothstep(0.44, 0.60, soft * 0.45 + grain * 0.55 + turf.x * 0.15 - steep * 0.30);
			green *= 1.0 - raw * 0.96;
			// Marl and mud: greyer and wetter than garden soil.
			earth = mix(earth, dot(earth, vec3(0.35, 0.50, 0.15)) * mix(vec3(1.16, 0.95, 0.74), vec3(0.98, 0.93, 0.84), smoothstep(0.38, 0.62, soft)), raw);
			earth = mix(earth, meadow_color(xz, world_pos.y, noise_tex) * (0.4 + 1.4 * turf.y), green * 0.8);
			color = mix(color, earth, bare);
			relief = mix(relief, clod_relief, bare * (1.0 - green));
		}
		if (scree > 0.01) {
			vec3 tilt = vec3(0.0);
			vec4 stones = near > 0.0 ? slope_pattern(world_pos, painted_from, 0.33, GRAVEL, soft, tilt) : vec4(0.45, 0.5, 0.0, 0.0);
			float lies = smoothstep(0.62, 0.38, 1.0 - stones.x + (1.0 - scree) * 0.75 - 0.25);
			color = mix(color, mix(mix(vec3(0.215, 0.205, 0.178), vec3(0.232, 0.200, 0.160), raw), vec3(0.090, 0.105, 0.042), smoothstep(0.42, 0.62, spots) * 0.7 * (1.0 - raw)) * mix(0.8, 0.10 + 1.5 * stones.y, near) * (0.55 + 0.8 * grain), lies);
			if (raw > 0.0 && near > 0.0) {
				// Broken nagelfluh: grey, brick-red and ochre pebbles beside each other.
				float kind = texture(noise_tex, xz * 0.83).r * 0.8 + texture(noise_tex, xz * 0.047 + 0.6).r * 0.2;
				vec3 tint = mix(vec3(0.84, 0.90, 0.97), vec3(1.26, 0.86, 0.72), smoothstep(0.54, 0.60, kind));
				tint = mix(tint, vec3(1.16, 1.05, 0.82), smoothstep(0.44, 0.38, kind));
				color *= mix(vec3(1.0), tint, raw * near * lies);
			}
			relief = mix(relief, tilt * near, lies);
		}
		if (raw > 0.0) {
			// Blue-grey marl in some hollows, and the first moss, horsetail and coltsfoot of the new year.
			float marl = smoothstep(0.55, 0.68, textureLod(noise_tex, xz * 0.0081 + 0.4, 0.0).r + (grain - 0.5) * 0.25);
			color *= mix(vec3(1.0), vec3(0.74, 0.84, 0.92), marl * raw * 0.8);
			float sprouts = smoothstep(0.60, 0.74, textureLod(noise_tex, xz * 0.017, 0.0).r + (grain - 0.5) * 0.55 + (spots - 0.5) * 0.3) * n.y;
			color = mix(color, meadow_color(xz, world_pos.y, noise_tex) * (0.45 + 0.9 * grain), sprouts * raw * 0.62);
		}
		if (rocky > 0.0) {
			vec3 rock_bend;
			vec3 rock = rock_surface(world_pos, painted_from, 1.0, away, rock_bend);
			// Grass and moss hold on wherever the rock leaves a ledge.
			float ledge = smoothstep(0.46, 0.62, soft * 0.4 + grain * 0.6 + rock_bend.y * 0.5 - (max(1.0 - rounded - turf_holds, 0.0) - 0.4) * 0.4);
			rock = mix(rock, meadow_color(xz, world_pos.y, noise_tex) * (0.4 + 1.3 * turf.y), ledge * 0.75 * (1.0 - raw));
			color = mix(color, rock, rocky);
			relief = mix(relief, rock_bend, rocky);
		}
		float snow = old_snow(xz, world_pos.y, noise_tex) * smoothstep(0.62, 0.78, n.y) * (1.0 - forest * 0.6);
		color = mix(color, vec3(0.60, 0.63, 0.67) * (0.88 + 0.24 * grain), snow);

		// Nobody treads on a wall: beside a ledge the lane would run down it in streaks.
		to_lane += 6.0 * smoothstep(0.72, 0.52, n.y);
		// Trodden lanes and yards. Their border frays into the grass.
		float uneven = texture(noise_tex, xz * 0.09).r;
		float lane = 1.0 - smoothstep(mix(0.45, 0.25, painted_look), mix(1.45, 1.85, painted_look), to_lane + ((uneven - 0.5) * 2.4 + (spots - 0.5) * 1.6 + (grain - 0.5) * 1.2) * (1.0 - street) + (0.5 - turf.x) * 1.3);
		// Where puddles can stand on it, without the frayed border.
		float lane_bed = 1.0 - smoothstep(0.45, 1.45, to_lane + ((uneven - 0.5) * 2.4 + (grain - 0.5) * 1.2) * (1.0 - street));
		if (lane > 0.0) {
			// Packed earth: dark and damp where wheels and feet go, pale and dry
			// beside it, with gravel washed out here and there.
			float worn = smoothstep(0.55, 0.05, to_lane);
			vec3 dirt = mix(mix(vec3(0.100, 0.066, 0.039), vec3(0.098, 0.074, 0.050), painted_look), mix(vec3(0.310, 0.228, 0.142), vec3(0.272, 0.222, 0.156), painted_look), clods.y * 1.2);
			dirt *= mix(vec3(1.10, 1.02, 0.92), vec3(0.88, 0.92, 0.95), smoothstep(0.38, 0.62, soft)) * (0.72 + 0.56 * grain);
			dirt *= mix(1.12, 0.72, worn * smoothstep(0.30, 0.55, uneven));
			vec3 lane_relief = clod_relief * 0.9;
			if (!paved) {
				float patches = textureLod(noise_tex, xz * 0.034 + 0.7, 0.0).r;
				vec4 pebbles = close > 0.0 ? pattern(xz * 0.47, GRAVEL) : vec4(0.5, 0.5, 0.0, 0.0);
				float gravel = smoothstep(0.42, 0.66, pebbles.x + (patches - 0.62) * 2.4 - worn * 0.10) * ways_built;
				dirt = mix(dirt, vec3(0.36, 0.32, 0.26) * (0.22 + 1.25 * pebbles.y), gravel * 0.85);
				lane_relief = mix(lane_relief, vec3(pebbles.z, 0.0, pebbles.w) * close, gravel);
				// A few flat stones where the ground is soft.
				if (near > 0.0 && patches < 0.45 && street < 0.02) {
					vec4 slabs = pattern(xz * 0.29 + 0.21, SLABS);
					float laid = smoothstep(0.45, 0.60, slabs.x + (0.36 - patches) * 2.4) * near * worn * ways_built;
					dirt = mix(dirt, vec3(0.31, 0.288, 0.245) * (0.20 + 1.35 * slabs.y) * (0.75 + 0.5 * grain), laid);
					lane_relief = mix(lane_relief, vec3(slabs.z, 0.0, slabs.w) * near, laid);
				}
				// The sides of the tracks catch the light.
				if (close > 0.0 && to_lane > 0.02 && to_lane < 1.3) {
					vec2 slope = vec2(lane_distance(xz + vec2(0.4, 0.0)) - to_lane, lane_distance(xz + vec2(0.0, 0.4)) - to_lane) / 0.4;
					lane_relief.xz -= slope * (1.0 - street) * close * 0.18 * smoothstep(0.02, 0.25, to_lane) * smoothstep(1.3, 0.6, to_lane);
				}
			}
			// In rubble a way is only paler and firmer.
			dirt = mix(dirt, dot(dirt, vec3(0.35, 0.50, 0.15)) * vec3(1.12, 0.98, 0.82), raw * 0.9);
			// Town streets: rounded river stones, worn smooth along the middle.
			if (street > 0.02) {
				vec4 stones = near > 0.0 ? varied_pattern(xz * 0.30, PAVING, uneven) : vec4(0.5, 0.48, 0.0, 0.0);
				float laid = smoothstep(0.35, 0.65, street + (stones.x - 0.5) * 0.5 + (uneven - 0.5) * 0.3);
				vec3 street_color = mix(vec3(0.075, 0.066, 0.055), vec3(0.42, 0.395, 0.35), stones.y) * (0.75 + 0.5 * soft);
				street_color = mix(street_color, vec3(0.085, 0.100, 0.035), smoothstep(0.34, 0.20, stones.x) * smoothstep(0.55, 0.70, uneven) * 0.7);
				dirt = mix(dirt, street_color, laid);
				lane_relief = mix(lane_relief, vec3(stones.z, 0.0, stones.w) * 0.9 * near, laid);
			}
			color = mix(color, dirt, lane * 0.95);
			relief = mix(relief, lane_relief, lane);
		}

		// River bed and lake shore: gravel, wet at the edge, darker mud further down.
		// None lies on an upright wall, where its grain would hang down in teeth.
		// Asked of the rounded ground: the single triangles would each decide for themselves.
		float upright = smoothstep(0.80, 0.58, normalize(world_normal).y);
		float shore = smoothstep(-0.55, -0.10, under + (grain_big - 0.5) * 0.35 + (grain - 0.5) * 0.45) * (1.0 - upright);
		if (shore > 0.0) {
			vec4 pebbles = near > 0.0 ? varied_pattern(xz * 0.42, GRAVEL, grain) : vec4(0.5, 0.5, 0.0, 0.0);
			vec3 gravel = mix(vec3(0.070, 0.064, 0.050), vec3(0.46, 0.435, 0.375), mix(0.42, pebbles.y, near)) * (0.8 + 0.4 * grain);
			gravel = mix(gravel, vec3(0.060, 0.062, 0.042), smoothstep(0.9, 2.6, under));
			gravel *= mix(1.0, 0.62, smoothstep(-0.22, -0.02, under));
			color = mix(color, gravel, shore);
			relief = mix(relief, vec3(pebbles.z, 0.0, pebbles.w) * 0.8 * near, shore);
		}

		// There the waves keep a band of rock dark and slippery, with a pale line of lime above it.
		float soaked = 0.0;
		if (upright > 0.0 && under > -1.2) {
			float along = (xz.x + xz.y) * 0.11;
			float up_to = 0.24 + 0.34 * textureLod(noise_tex, vec2(along, along * 0.37), 0.0).r;
			float blur = 0.035 + fwidth(under);
			soaked = smoothstep(-up_to - blur, -up_to + blur, under) * upright;
			float lime = smoothstep(-up_to - 0.22, -up_to - 0.04, under) * (1.0 - soaked) * upright;
			color *= 1.0 + 0.16 * lime;
			// Algae grow just above and below the water.
			vec3 dark_rock = color * mix(vec3(0.42, 0.42, 0.40), vec3(0.24, 0.30, 0.19), smoothstep(-up_to * 0.75, 0.10, under));
			dark_rock = mix(dark_rock, vec3(0.045, 0.050, 0.036) * (0.4 + 1.2 * grain), 0.55);
			color = mix(color, dark_rock, soaked);
		}

		// Wet ground is darker and shinier; water gathers in flat hollows.
		float hollow = smoothstep(0.47, 0.34, soft + (grain_big - 0.5) * 0.12) * smoothstep(0.975, 0.995, n.y);
		hollow = max(hollow, lane_bed * smoothstep(0.49, 0.41, textureLod(noise_tex, xz * 0.047 + 0.6, 0.0).r) * smoothstep(0.90, 0.995, n.y));
		float puddle = smoothstep(0.55, 1.0, wetness) * hollow * (1.0 - forest * 0.7) * step(under, -0.3);
		color *= mix(1.0, 0.56, wetness);
		color = mix(color, vec3(0.030, 0.028, 0.022), puddle * 0.75);

		// Snow fills flat ground first and slides off steep rock.
		float cover = fresh_snow(world_pos.y);
		float white = 0.0;
		vec3 drift = vec3(0.0);
		if (cover > 0.0) {
			float rough_spots = soft * 0.45 + grain_big * 0.25 + grain * 0.30;
			white = smoothstep(rough_spots * 0.75, rough_spots * 0.75 + 0.22, cover) * smoothstep(0.55, 0.72, n.y);
			white *= 1.0 - smoothstep(-0.1, 0.05, under);
			white *= 1.0 - forest * 0.25;
			// Wind lays it in soft waves.
			if (near > 0.0) {
				drift = snow_waves(xz) * near;
			}
			// Feet and wheels press it down until earth shows through.
			vec3 trampled = mix(SNOW_COLOR * 0.80, vec3(0.30, 0.25, 0.20), smoothstep(0.55, 0.75, grain * 0.6 + clods.y * 0.4) * 0.6);
			vec3 lying = mix(SNOW_COLOR * (0.94 + 0.10 * grain), trampled, lane * smoothstep(1.0, 0.1, to_lane));
			color = mix(color, lying, white);
			puddle *= 1.0 - white;
		}

		vec3 bump = mix(relief, drift + relief * 0.15 * (1.0 + lane), white) * (1.0 - puddle);
		// Falling drops: fine rings in the puddles, a short tremble on stone that is only wet.
		vec2 rings = vec2(0.0);
		float film = max(puddle, lane * 0.30 * smoothstep(0.5, 1.0, wetness) * (1.0 - white));
		float to_eye = distance(world_pos, CAMERA_POSITION_WORLD);
		if (rain_amount > 0.01 && film > 0.02 && to_eye < RINGS_TO) {
			rings = (rain_rings(xz, 4.3) + rain_rings(xz.yx + 4.7, 6.1)) * min(rain_amount * 1.4, 1.0) * smoothstep(RINGS_TO, RINGS_TO * 0.4, to_eye) * film;
		}
		bump.xz += rings * 0.35;
		vec3 shaded = normalize(n + bump);
		shaded = mix(shaded, vec3(0.0, 1.0, 0.0), puddle * 0.8);

		// The sky is mirrored in puddles and in the waves of the snow; the fine relief is only for the sun.
		vec3 mirror_bump = drift * white * (1.0 - puddle) + vec3(rings.x, 0.0, rings.y) * 0.45;
		ALBEDO = color;
		// Trodden earth and paving hold a film of water and shine; grass and moss do not.
		fine_rough = mix(mix(0.97, mix(0.62, 0.34, lane * wetness * (1.0 - white)), max(wetness * (1.0 - white), white * 0.55)), 0.08, puddle);
		fine_rough = mix(fine_rough, 0.36, soaked);
		fine_normal = (VIEW_MATRIX * vec4(shaded, 0.0)).xyz;
		ROUGHNESS = fine_rough;
		SPECULAR = mix(0.25, 0.5, max(max(wetness, white), soaked));
		NORMAL = normalize((VIEW_MATRIX * vec4(mix(normalize(n + mirror_bump), vec3(0.0, 1.0, 0.0), puddle * 0.8) + vec3(rings.x, 0.0, rings.y) * 0.45 * puddle, 0.0)).xyz);
	}
}
