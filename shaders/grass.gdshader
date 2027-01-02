shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "include/wind.gdshaderinc"
#include "include/ground_color.gdshaderinc"
#include "include/snow.gdshaderinc"
#include "include/season.gdshaderinc"
#include "include/drawn_ground.gdshaderinc"
#include "include/tended.gdshaderinc"

// Mesh: UV.y = 0 at the root, 1 at the tip. UV2.x = 1 on flowering stalks,
// 2 on their plumes. UV2.y = random number of the blade. Vertex x and z of the
// stem line are in CUSTOM0, so that blades can grow wider with distance.
// Instance custom: x = order 0-1 (high values vanish first with distance), y, z = random.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D forest_tex : repeat_disable, filter_linear;
uniform sampler2D water_tex : repeat_disable, filter_linear;
uniform sampler2D trodden_tex : repeat_disable, filter_linear;
uniform float reach = 70.0;
uniform float painted_look = 0.0;  // 1 = lighter tips, stronger waves, see plant_style.gd
uniform vec4 stalk_share = vec4(0.16, 0.80, 0.42, 0.40);  // tufts with a flowering stalk, by season, see grass.gd
uniform float land_pixels = 1025.0;
uniform float turf_holds = 0.0;  // see terrain_shape.gd
uniform vec4 grazed = vec4(0.0);  // place x, z, radius in metres, share that is eaten: short grass
uniform vec4 grazed_too = vec4(0.0);  // a second such place
uniform float reed_line = 24.0;  // no reeds on higher ground
// Outside of a place, see stream_grass.gd: the pictures lie around land_middle, their points land_step metres apart.
uniform float outside = 0.0;
uniform vec2 land_middle = vec2(0.0);
uniform float land_step = 1.0;
uniform vec2 pattern_zero = vec2(0.0);
uniform float tree_line = 450.0;
// As in terrain.gdshader: there the ground of a place takes the colour of the land around it.
uniform float melt = 0.0;
uniform float melt_winds = 6.0;
global uniform vec3 player_position;
global uniform float wetness;

// Up to here no piece of the ground has begun to change to a wider net: 80 % of
// its first reach (125 m), less the way from the middle of a piece to its corner.
const float NEAR_GROUND = 50.0;

varying vec3 blade_color;
varying vec3 blade_normal;
varying vec3 lit_pos;
#include "include/surface_light.gdshaderinc"

const float IN_THE_WOOD_LESS = 0.80;  // see LEFT_IN_WOOD in grass.gd

vec2 land_uv(vec2 xz) {
	return ((xz / LAND_SIZE + 0.5) * (land_pixels - 1.0) + 0.5) / land_pixels;
}

// The meadow as far_ground.gdshaderinc paints it close by, or the blades would stand out from it.
// As in terrain.gdshader; everywhere 1 for grass that stands outside.
float border_melt(vec2 xz) {
	float inside = (LAND_SIZE * 0.5 - max(abs(xz.x), abs(xz.y))) / max(melt, 1.0);
	if (melt <= 0.0 || inside >= 1.0) {
		return outside;
	}
	inside = max(inside, 0.0);
	vec2 land = xz + pattern_zero;
	float winds = textureLod(noise_tex, land * 0.0031 + 0.31, 2.0).r * 0.55 + textureLod(noise_tex, land * 0.013, 2.0).r * 0.45 - 0.5;
	return 1.0 - smoothstep(0.25, 0.75, inside + winds * melt_winds * inside * (1.0 - inside));
}

vec3 outside_meadow(vec2 land, float height, float dry, float bog) {
	float cold = height * climate_share;
	float broad = textureLod(noise_tex, land * 0.0031 + 0.31, 0.0).r;
	float medium = textureLod(noise_tex, land * 0.013, 0.0).r;
	vec3 color = meadow_color(land * 0.4, height, noise_tex) * (0.75 + 0.5 * medium);
	vec3 pasture = mix(by_season(vec3(0.088, 0.140, 0.030), vec3(0.074, 0.128, 0.026), vec3(0.112, 0.122, 0.032), vec3(0.150, 0.132, 0.070)),
			by_season(vec3(0.150, 0.165, 0.045), vec3(0.122, 0.158, 0.038), vec3(0.176, 0.142, 0.046), vec3(0.200, 0.168, 0.096)), smoothstep(0.35, 0.65, broad));
	color = mix(color, pasture * (0.7 + 0.6 * medium), 0.6);
	color = mix(color, by_season(vec3(0.150, 0.130, 0.058), vec3(0.112, 0.138, 0.044), vec3(0.172, 0.112, 0.046), vec3(0.160, 0.130, 0.076)) * (0.7 + 0.6 * medium), smoothstep(tree_line - 80.0, tree_line + 30.0, cold + (broad - 0.5) * 80.0) * 0.8);
	return wild_meadow(color, dry, bog);
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 viewer = CAMERA_POSITION_WORLD;
	float up = VERTEX.y - root.y;
	vec2 stem = (mat3(MODEL_MATRIX) * vec3(CUSTOM0.x, 0.0, CUSTOM0.y)).xz;
	vec2 wide = VERTEX.xz - root.xz - stem;
	float dist = distance(root.xz, viewer.xz);
	vec2 spot = (root.xz - land_middle) / land_step;
	// Values above 1 are the extra tufts right around the viewer.
	float keep = mix(1.0, 0.10, smoothstep(5.0, reach * 0.8, dist)) * mix(2.4, 1.0, smoothstep(3.5, 10.0, dist));
	float size = smoothstep(keep, keep * 0.8, INSTANCE_CUSTOM.x) * smoothstep(reach, reach * 0.72, dist);

	blade_color = vec3(0.0);
	blade_normal = vec3(0.0, 1.0, 0.0);
	lit_pos = root;
	// Most stalks have no flower in this season. Only near reeds can they
	// still be needed; everywhere else they cost nothing more.
	if (UV2.x > 0.5 && fract(INSTANCE_CUSTOM.z * 5.17 + UV2.y) > dot(season, stalk_share) * 1.25
			&& textureLod(noise_tex, root.xz * 0.031 + 0.2, 0.0).r <= 0.50) {
		size = 0.0;
	}
	// A stalk right before the eye would break up into dashes against the sky.
	size *= UV2.x > 0.5 && painted_look > 0.5 ? smoothstep(1.2, 2.2, dist) : 1.0;
	// Between the trees lie leaves and moss: only a few tufts stand there, the others are left out at once.
	size *= size < 0.01 ? 0.0 : step(INSTANCE_CUSTOM.y, 1.0 - IN_THE_WOOD_LESS * smoothstep(0.25, 0.75, textureLod(forest_tex, spot / LAND_SIZE + 0.5, 0.0).r));
	// Tufts that are thinned out here cost nothing more.
	if (size < 0.01) {
		VERTEX = root - vec3(0.0, 50.0, 0.0);
	} else {
		// Exactly the ground that is drawn here, or the roots would float and flicker.
		float ground = dist < NEAR_GROUND ? drawn_height_near(spot) : drawn_height(spot, viewer);
		ivec2 point = ivec2(floor(spot + LAND_SIZE * 0.5));
		vec2 slope = vec2(stored_height(point - ivec2(2, 0)) - stored_height(point + ivec2(2, 0)), stored_height(point - ivec2(0, 2)) - stored_height(point + ivec2(0, 2)));
		vec3 ground_normal = normalize(vec3(slope.x, 4.0 * land_step, slope.y));

		vec3 grows = textureLod(forest_tex, spot / LAND_SIZE + 0.5, 0.0).rgb;
		float dry_land = max(grows.b * 2.0 - 1.01, 0.0);
		float bog = max(0.99 - grows.b * 2.0, 0.0);
		float forest = grows.r;
		// After a rockslide only a few tufts are left or have come up again.
		float patches = textureLod(noise_tex, root.xz * 0.017, 0.0).r;
		size *= step(INSTANCE_CUSTOM.y, 1.02 - smoothstep(0.15, 0.55, grows.g) * (1.0 - 0.30 * smoothstep(0.58, 0.72, patches) * smoothstep(480.0, 400.0, root.y * climate_share)));
		float height = mix(0.55, 1.40, smoothstep(0.25, 0.75, patches));
		// Full-grown before the hay harvest, short after the last one.
		height *= dot(season, vec4(0.90, 1.22, 0.74, 0.55));
		height *= (1.0 - 0.45 * smoothstep(200.0, 340.0, ground * climate_share)) * (1.0 - 0.50 * smoothstep(380.0, 450.0, ground * climate_share));
		float eaten = grazed.w * (1.0 - smoothstep(grazed.z * 0.45, max(grazed.z, 0.01), distance(root.xz, grazed.xy)));
		eaten = max(eaten, grazed_too.w * (1.0 - smoothstep(grazed_too.z * 0.7, max(grazed_too.z, 0.01), distance(root.xz, grazed_too.xy))));
		height *= 1.0 - eaten;
		// Steppe: low tufts with bare ground between them. Bog: sedges.
		height *= 1.0 - 0.35 * dry_land + 0.35 * bog;
		size *= step(INSTANCE_CUSTOM.y, 1.0 - 0.45 * dry_land);
		vec4 farmed = tended_at(root.xz);
		height *= tended_height(farmed);
		// Woodland floor: only thin tufts.
		height *= mix(1.0, 0.7, forest);
		size *= smoothstep(0.80, 0.86, ground_normal.y + turf_holds);
		size *= 1.0 - smoothstep(0.1, 0.5, old_snow(root.xz, ground, noise_tex));
		float to_lane = (1.0 - textureLod(trodden_tex, spot / LAND_SIZE + 0.5, 0.0).r) * 6.0;
		size *= smoothstep(0.75, 2.2, to_lane + (INSTANCE_CUSTOM.y - 0.5) * 0.9);
		// Nobody walks or mows right beside the way: a taller fringe.
		height *= 1.0 + 0.45 * smoothstep(1.4, 2.4, to_lane) * (1.0 - smoothstep(3.2, 5.0, to_lane)) * INSTANCE_CUSTOM.z;
		// No grass in the water, but reeds in calm shallows and along the shore.
		float under = textureLod(water_tex, land_uv(spot), 0.0).r - ground;
		float reed_patch = smoothstep(0.50, 0.60, textureLod(noise_tex, root.xz * 0.031 + 0.2, 0.0).r);
		float reeds = reed_patch * smoothstep(-0.45, -0.2, under) * (1.0 - smoothstep(0.45, 0.7, under)) * (1.0 - smoothstep(reed_line * 0.8, reed_line, ground));
		// Steep brooks run too fast for reeds.
		reeds *= smoothstep(0.93, 0.98, ground_normal.y);
		size *= max(1.0 - smoothstep(-0.35, -0.1, under), reeds * step(INSTANCE_CUSTOM.y, 0.55));
		height = mix(height, 2.9 + INSTANCE_CUSTOM.z, reeds);

		// Flowering stalks rise above the leaves, most of them in summer. Only
		// some tufts have one, and reeds always.
		bool stalk = UV2.x > 0.5;
		bool plume = UV2.x > 1.5;
		if (stalk) {
			float bloom = dot(season, stalk_share) * mix(1.25, 0.55, smoothstep(0.35, 0.65, patches));
			size *= step(fract(INSTANCE_CUSTOM.z * 5.17 + UV2.y), max(bloom * (1.0 - forest) * (1.0 - eaten * 0.85), reeds));
			up *= mix(1.0 + 0.25 * season.y, 0.86, reeds);
			wide *= plume ? mix(1.0, 1.7, reeds) : 1.0;
			stem *= 1.0 - 0.5 * reeds;
		}

		// Drifts of flowers, so that far meadows are not plain green. Only the
		// upper end of the blade is left. Close by real flowers grow, see flowers.gd.
		float drift = textureLod(noise_tex, root.xz * 0.011 + 0.7, 0.0).r;
		float share = (0.010 + 0.090 * smoothstep(0.48, 0.66, drift)) * dot(season, vec4(1.0, 1.5, 0.35, 0.0));
		float flower = step(1.0 - share, fract(INSTANCE_CUSTOM.z * 7.31 + UV2.y * 3.0)) * (1.0 - step(0.3, forest)) * (1.0 - step(0.2, reeds));
		flower *= step(16.0 + 14.0 * INSTANCE_CUSTOM.y, dist) * (stalk ? 0.0 : 1.0);

		// Snow buries the grass; only the longest tips look out.
		float buried = fresh_snow(ground);
		size *= 1.0 - buried * (stalk ? 0.15 : mix(0.95, 0.45, step(0.72, INSTANCE_CUSTOM.y)));

		// On ways, in water, in the woods: nothing grows, so do no more work.
		if (size > 0.001) {

		// Fine fescue beside broad cocksfoot.
		float slender = smoothstep(0.35, 0.65, fract(INSTANCE_CUSTOM.y * 3.7 + UV2.y * 0.6) * 0.6 + patches * 0.4);
		wide *= stalk ? 1.0 : mix(1.25, 0.48, slender) * mix(1.0, 0.62, reeds);
		// No blade gets thinner than about a pixel, or it would sparkle. Fewer
		// blades far away are wider, so the meadow keeps its cover.
		float broad = max(length(wide), 0.00001);
		float least = dist * 0.00085 * step(0.0002, broad) * (1.0 - UV.y * 0.3);
		wide *= max(broad * mix(1.0, 2.2, smoothstep(8.0, reach * 0.8, dist)), least) / broad;
		up = mix(up, 0.42 * length(MODEL_MATRIX[1].xyz) * (0.82 + 0.18 * UV.y), flower);
		// A blade right in front of the camera would look like a plank.
		wide *= smoothstep(0.1, 1.3, dist);
		vec2 side = (stem + wide) * size;
		up *= size * height;

		// Gusts run over the meadow as light waves; between them the blades rest.
		float speed = length(wind_vector);
		vec2 dir = wind_vector / max(speed, 0.001);
		float gust = gust_at(root.xz, noise_tex);
		float ripple = textureLod(noise_tex, (root.xz - wind_travel * 1.15) * 0.043, 0.0).r;
		ripple = smoothstep(0.30, 0.70, ripple);
		float force = speed / (1.0 + speed * 0.035);
		float lean = clamp(force * (0.014 + 0.050 * gust + 0.030 * ripple * (0.3 + gust)), 0.0, 0.80);
		float own = INSTANCE_CUSTOM.z * TAU + UV2.y * 5.0;
		float shiver = swing(2.6, own + dot(root.xz, vec2(0.7, 0.5))) * min(force, 9.0) * (0.0025 + 0.0075 * gust);
		float aside = swing(1.9, own * 1.7) * min(force, 9.0) * (0.0015 + 0.004 * gust);
		vec2 push = dir * (lean + shiver) + vec2(-dir.y, dir.x) * aside;
		vec2 away = root.xz - player_position.xz;
		float near_player = 1.0 - smoothstep(0.25, 0.95, length(away));
		near_player *= 1.0 - smoothstep(0.8, 1.8, abs(ground - player_position.y));
		push += normalize(away + 0.001) * near_player * 0.9;
		// Reeds are stiff.
		push *= mix(1.0, 0.45, reeds);

		float tip = UV.y * UV.y;
		VERTEX.xz = root.xz + side + push * tip * up;
		VERTEX.y = ground - 0.03 + up * (1.0 - 0.45 * tip * dot(push, push));

		float melted = border_melt(root.xz);
		vec3 base = vec3(0.0);
		if (melted < 1.0) {
			base = tended_color(wild_meadow(meadow_color(root.xz, ground, noise_tex), dry_land, bog), farmed);
		}
		if (melted > 0.0) {
			base = mix(base, outside_meadow(root.xz + pattern_zero, ground, dry_land, bog), melted);
		}
		// Deep green between the blades, light tips; a gust shows their silver side.
		float blade = fract(INSTANCE_CUSTOM.y + UV2.y);
		// Blades only a pixel wide must look alike, or the meadow sparkles.
		float calm = smoothstep(1.5, 18.0, dist);
		blade = mix(blade, 0.5, calm * 0.75);
		vec3 top = base * mix(0.88, 1.62, blade) * mix(vec3(0.84, 1.04, 0.86), vec3(1.24, 1.03, 0.72), mix(fract(INSTANCE_CUSTOM.z + UV2.y * 0.37), 0.5, calm * 0.6));
		// Here and there a dry blade, more of them late in the year.
		float dry = step(fract(fract(INSTANCE_CUSTOM.y + UV2.y) * 7.3 + INSTANCE_CUSTOM.z), dot(season, vec4(0.04, 0.10, 0.22, 0.45)));
		top = mix(top, vec3(0.260, 0.195, 0.075), dry * mix(0.75, 0.40, calm));
		top += vec3(0.020, 0.034, 0.018) * mix(gust * 0.6 + ripple * gust * 0.8, (gust * 0.7 + ripple * gust * 1.5) * (0.4 + 0.6 * UV.y), painted_look) * smoothstep(1.0, 7.0, speed) * (1.0 - season.w);
		float open_ground = smoothstep(1.5, 26.0, dist);
		blade_color = mix(base * mix(mix(0.34, 0.50, painted_look), 0.92, open_ground), top * mix(1.0, 0.92 + 0.38 * UV.y * UV.y, painted_look), pow(UV.y, 0.8));
		blade_color = mix(blade_color, mix(vec3(0.030, 0.092, 0.020), base, 0.35) * (0.45 + 1.2 * UV.y), forest * 0.75);
		if (stalk) {
			vec3 straw = mix(base * 1.5, vec3(0.330, 0.240, 0.095), clamp(season.z + season.w + season.y * 0.45, 0.0, 1.0) * (0.35 + 0.65 * UV.y));
			vec3 seeds = mix(vec3(0.150, 0.132, 0.062), mix(vec3(0.155, 0.122, 0.060), vec3(0.250, 0.210, 0.085), INSTANCE_CUSTOM.y), season.y + season.z * 0.5);
			blade_color = plume ? mix(seeds, vec3(0.360, 0.270, 0.135), season.z * 0.6 + season.w) : straw;
		}
		// Last year's straw with dark plumes, and green shoots between. All green
		// in summer, golden in autumn.
		float old = step(INSTANCE_CUSTOM.z, dot(season, vec4(0.60, 0.12, 0.72, 1.0)));
		vec3 reed = mix(mix(vec3(0.040, 0.085, 0.022), vec3(0.085, 0.165, 0.035), UV.y), mix(vec3(0.085, 0.085, 0.035), vec3(0.310, 0.225, 0.095), UV.y), old);
		reed = plume ? mix(vec3(0.088, 0.058, 0.032), vec3(0.170, 0.122, 0.066), blade) : reed * (0.75 + 0.5 * blade);
		blade_color = mix(blade_color, reed, reeds * 0.92);
		// Far away single blades melt into the colour of the meadow and do not glitter.
		blade_color = mix(blade_color, base * 1.05, smoothstep(5.0, reach * 0.60, dist) * 0.80 * (1.0 - reeds));
		vec3 warm_petals = mix(vec3(0.50, 0.38, 0.010), vec3(0.42, 0.20, 0.47), season.z);
		vec3 cool_petals = fract(INSTANCE_CUSTOM.y * 5.0) > 0.45 ? vec3(0.50, 0.51, 0.48) : mix(vec3(0.38, 0.20, 0.48), vec3(0.17, 0.09, 0.46), season.y);
		blade_color = mix(blade_color, mix(patches > 0.52 ? warm_petals : cool_petals, base, 0.45 * smoothstep(35.0, reach, dist)), flower);
		blade_color *= mix(1.0, 0.66, wetness);
		// Hoarfrost and snow on the tips.
		blade_color = mix(blade_color, SNOW_COLOR, max(buried * 0.45, season.w * 0.22 * UV.y * (1.0 - wetness)));
		// Blades are gutters: each side catches the light a little differently.
		vec3 aside_normal = vec3(wide.x, 0.0, wide.y) / max(length(wide), 0.0001);
		vec3 forward = normalize(vec3(stem.x + push.x, 0.0, stem.y + push.y) + 0.0001);
		blade_normal = normalize(ground_normal + (aside_normal * 0.35 + forward * 0.28 * UV.y) * (1.0 - open_ground));
		NORMAL = blade_normal;
		lit_pos = VERTEX;
		} else {
			VERTEX = root - vec3(0.0, 50.0, 0.0);
		}
	}
}

void fragment() {
	ALBEDO = blade_color;
	ROUGHNESS = mix(0.85, 0.5, wetness);
	SPECULAR = 0.2;
	// Low sun shines through the blades.
	BACKLIGHT = blade_color * vec3(0.72, 0.70, 0.30);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(blade_normal), 0.0)).xyz);
}
