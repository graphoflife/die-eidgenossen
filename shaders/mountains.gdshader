shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The land around the playable square, seen only from afar.
#include "include/burning_sky.gdshaderinc"
#include "include/ground_color.gdshaderinc"
#include "include/snow.gdshaderinc"
#include "include/relief.gdshaderinc"

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float climb = 1.0;          // how fast the climate gets colder with height
uniform float relief_share = 1.0;   // 0 = no real land here, smooth slopes only
// Between these distances from the middle the relief of the real land sets in.
uniform float relief_from = 780.0;
uniform float relief_to = 1050.0;
// Height where old snow lies closed: spring, summer, autumn. Winter snow comes from the weather.
uniform vec4 snow_lines = vec4(325.0, 640.0, 520.0, 325.0);
uniform float tree_line = 385.0;
uniform float raised = 1.3;         // the real heights are drawn this much higher
uniform vec3 alpenglow : source_color = vec3(1.0, 0.36, 0.26);
global uniform float wetness;
global uniform float sky_pastel;
global uniform vec3 sun_dir;

varying vec3 world_pos;
varying vec3 world_normal;
varying vec3 lit_pos;
#define FINE_SURFACE
#include "include/surface_light.gdshaderinc"

// Narrow strips, a few together in every direction: grain, fallow and hay.
vec3 fields(vec2 at, sampler2D noise) {
	vec2 bent = at + (textureLod(noise, at * 0.004, 2.0).rg - 0.5) * 60.0;
	vec2 block = floor(bent / 74.0);
	float turn = fract(sin(dot(block, vec2(12.9898, 78.233))) * 43758.5453);
	vec2 along = vec2(cos(turn * 3.1416), sin(turn * 3.1416));
	float strip = floor(dot(bent, along) / 17.0);
	float kind = fract(sin(dot(vec3(block, strip), vec3(39.346, 11.135, 83.155))) * 24634.6345);
	vec3 grain = by_season(vec3(0.080, 0.150, 0.026), vec3(0.330, 0.240, 0.070), vec3(0.230, 0.180, 0.080), vec3(0.150, 0.125, 0.075));
	vec3 fallow = by_season(vec3(0.150, 0.100, 0.056), vec3(0.165, 0.130, 0.060), vec3(0.140, 0.092, 0.052), vec3(0.120, 0.090, 0.062));
	vec3 hay = by_season(vec3(0.105, 0.165, 0.034), vec3(0.120, 0.172, 0.040), vec3(0.150, 0.150, 0.046), vec3(0.160, 0.140, 0.080));
	return kind < 0.36 ? grain : (kind < 0.56 ? fallow : hay);
}

void vertex() {
	world_pos = VERTEX;
	world_normal = NORMAL;
	lit_pos = VERTEX;
}

void fragment() {
	vec2 xz = world_pos.xz;
	float cold = world_pos.y * climb;
	float edge = max(abs(xz.x), abs(xz.y));
	if (stretch.z > 1.0) {
		// The climate follows the real height, 0.3 as in the other places.
		float sea = eye.y + (world_pos.y - eye.x) * stretch_at(xz);
		cold = mix(world_pos.y, (sea - 434.0) * 0.3, smoothstep(500.0, 900.0, edge));
	}
	float away = distance(world_pos, CAMERA_POSITION_WORLD);

	// Shape.
	vec3 n = normalize(world_normal);
	vec4 relief = vec4(-n.xz / max(n.y, 0.05), 0.5, 0.5);
	relief = mix(relief, relief_at(xz), smoothstep(relief_from, relief_to, edge) * relief_share);
	n = normalize(vec3(-relief.x, 1.0, -relief.y));
	float gully = 1.0 - relief.z;
	float ridge = relief.w;
	// What grows where follows the true slope more than the raised one.
	float drawn = mix(1.0, raised, 0.6);
	float steep = 1.0 - 1.0 / sqrt(1.0 + dot(relief.xy, relief.xy) * 1.4 / (drawn * drawn));

	// The patterns keep their real size where the land is drawn smaller.
	vec2 land = stretch.z > 1.0 ? xz * mix(1.0, stretch_at(xz) / 2.4, smoothstep(600.0, 1400.0, edge)) : xz;

	// Noise in four sizes; the fine ones fade by themselves with distance.
	float patches = textureLod(noise_tex, land * 0.0019, 3.5).r;
	float broad = texture(noise_tex, land * 0.0067 + 0.31).r;
	float medium = texture(noise_tex, land * 0.027).r;
	float fine = texture(noise_tex, land * 0.11 + 0.17).r;

	// Meadows below, alps above; lighter where they catch the sun, moist in hollows.
	vec3 color = meadow_color(land, cold, noise_tex) * (0.75 + 0.5 * medium);
	vec3 pasture = mix(by_season(vec3(0.088, 0.140, 0.030), vec3(0.074, 0.128, 0.026), vec3(0.112, 0.122, 0.032), vec3(0.150, 0.132, 0.070)),
			by_season(vec3(0.150, 0.165, 0.045), vec3(0.122, 0.158, 0.038), vec3(0.176, 0.142, 0.046), vec3(0.200, 0.168, 0.096)), smoothstep(0.35, 0.65, broad));
	color = mix(color, pasture * (0.7 + 0.6 * medium), smoothstep(700.0, 1300.0, edge) * 0.75);
	color = mix(color, by_season(vec3(0.150, 0.130, 0.058), vec3(0.112, 0.138, 0.044), vec3(0.172, 0.112, 0.046), vec3(0.160, 0.130, 0.076)) * (0.7 + 0.6 * medium), smoothstep(tree_line - 80.0, tree_line + 30.0, cold + (broad - 0.5) * 80.0) * 0.8);

	// Forest: same patches as the trees of forest.gd. Further out it leaves out
	// avalanche gullies and climbs higher on ribs.
	float beyond = smoothstep(560.0, 1100.0, edge);
	float line = cold + patches * 90.0 - (ridge - 0.5) * 70.0 * beyond;
	float ragged = (medium - 0.5) * 0.10 + (fine - 0.5) * 0.16 + (broad - 0.5) * 0.06 * beyond;
	// Seen from a summit: the plain is cleared and tilled, woods stay on the hills.
	float farmed = stretch.z > 1.0 ? smoothstep(75.0, 35.0, cold) * smoothstep(0.050, 0.012, steep) * beyond : 0.0;
	// Large woods lie between the villages.
	farmed *= mix(0.25, 1.25, smoothstep(0.36, 0.60, textureLod(noise_tex, land * 0.00085 + 0.7, 2.0).r));
	// Gentle ground is mown or grazed, steep ground is left to the trees.
	float wooded = patches + ragged + mix(0.03, smoothstep(0.02, 0.16, steep + (ridge - 0.5) * 0.05) * 0.16, beyond);
	wooded -= farmed * 0.075;
	// An invented valley: woods stand in clumps between large meadows on gentle ground.
	float clearing = smoothstep(0.47, 0.57, textureLod(noise_tex, land * 0.0013 + 0.45, 1.5).r + (broad - 0.5) * 0.12) * step(1.5, climate_share);
	wooded -= clearing * smoothstep(0.40, 0.10, steep) * 0.45;
	float forest = smoothstep(mix(0.17, 0.33, beyond), mix(0.33, 0.43, beyond), wooded - beyond * smoothstep(0.60, 0.80, gully) * smoothstep(0.08, 0.2, steep) * 0.30);
	forest *= 1.0 - smoothstep(-0.22, 0.22, (line - tree_line) / 130.0 + ragged * 1.3);
	forest = smoothstep(0.25, 0.50, forest);
	// Crowns: small heaps, lit on the side of the sun.
	float crowns = texture(noise_tex, land * 0.031).r;
	float towards_sun = texture(noise_tex, land * 0.031 + sun_dir.xz * 0.014).r;
	// Where a crown is no larger than a dot on the screen, whole groups of trees take its place.
	float dots = smoothstep(0.5, 1.8, length(fwidth(land)));
	float crown_light = clamp(0.42 + mix((crowns - towards_sun) * 3.4 + (fine - 0.5) * 1.3, (broad - 0.5) * 0.9 + (medium - 0.5) * 0.5, dots) + (relief.z - 0.5) * 0.5, 0.0, 1.0);
	float beech = smoothstep(0.35, 0.80, broad * 0.6 + patches * 0.2 + fine * 0.2) * smoothstep(230.0, 70.0, cold);
	vec3 needles = mix(vec3(0.008, 0.026, 0.020), vec3(0.046, 0.088, 0.030), crown_light);
	// Beech, maple and birch below; in autumn copper, rust and gold side by side.
	vec3 autumn_leaves = mix(vec3(0.170, 0.076, 0.026), vec3(0.262, 0.168, 0.036), smoothstep(0.35, 0.65, crowns)) * (0.35 + 1.1 * crown_light);
	vec3 leaves = by_season(mix(vec3(0.034, 0.064, 0.016), vec3(0.125, 0.172, 0.036), crown_light),
			mix(vec3(0.020, 0.050, 0.012), vec3(0.084, 0.138, 0.028), crown_light), autumn_leaves,
			mix(vec3(0.050, 0.040, 0.036), vec3(0.135, 0.112, 0.098), crown_light));
	// Larches stand near the tree line: fresh green, golden in autumn, bare in winter.
	float larch = smoothstep(0.46, 0.60, medium * 0.5 + broad * 0.5 + (fine - 0.5) * 0.3) * smoothstep(tree_line - 230.0, tree_line - 90.0, cold);
	vec3 larches = by_season(mix(vec3(0.030, 0.058, 0.018), vec3(0.090, 0.140, 0.034), crown_light),
			mix(vec3(0.022, 0.052, 0.018), vec3(0.070, 0.120, 0.034), crown_light),
			mix(vec3(0.120, 0.070, 0.016), vec3(0.330, 0.214, 0.040), crown_light),
			mix(vec3(0.050, 0.038, 0.030), vec3(0.140, 0.108, 0.086), crown_light));
	needles = mix(needles, larches, larch * 0.85);
	if (stretch.z > 1.0) {
		vec3 crop = fields(land, noise_tex);
		color = mix(color, crop, farmed * smoothstep(0.30, 0.42, broad * 0.6 + medium * 0.4) * 0.9);
	}
	color = mix(color, mix(needles, leaves, beech), forest);

	// Rock: limestone in tilted layers, dark cracks in the gullies, scree below.
	float broken = (medium - 0.5) * 0.10 + (fine - 0.5) * 0.10 + (gully - 0.5) * 0.10;
	float high = smoothstep(tree_line - 150.0, tree_line + 60.0, cold);
	float rocky = smoothstep(0.0, 0.10, steep + broken - mix(0.42, 0.25, high));
	float scree = smoothstep(0.0, 0.08, steep + broken - mix(0.36, 0.19, high)) * smoothstep(0.42, 0.62, gully) * (0.4 + 0.6 * high);
	float dip = world_pos.y + dot(land, vec2(0.10, -0.16)) + (patches - 0.5) * 40.0;
	float layers = texture(noise_tex, vec2(dip * 0.0125, dot(land, vec2(0.0024, 0.0031)))).r;
	float thin_layers = texture(noise_tex, vec2(dip * 0.052 + 0.4, dot(land, vec2(0.0090, 0.0061)))).r;
	float bands = clamp((layers - 0.5) * 1.7 + (thin_layers - 0.5) * 0.7 * smoothstep(3600.0, 1400.0, away) + 0.5, 0.0, 1.0);
	bands = mix(0.5, bands, smoothstep(0.30, 0.62, medium * 0.5 + broad * 0.5));  // never evenly striped
	vec3 rock = mix(vec3(0.115, 0.122, 0.138), vec3(0.350, 0.342, 0.322), bands);
	rock *= mix(1.15, 0.52, smoothstep(0.35, 0.85, gully)) * (0.55 + 0.50 * fine + 0.40 * medium);
	rock = mix(rock, vec3(0.27, 0.215, 0.150), smoothstep(0.58, 0.75, broad) * 0.25);
	color = mix(color, vec3(0.262, 0.255, 0.240) * (0.75 + 0.5 * fine), scree);
	color = mix(color, rock, rocky);
	n = normalize(n + vec3(0.0, (bands - 0.5) * 0.35 * rocky, 0.0));

	// Old snow: closed above, tongues in shaded gullies, bands on the ledges.
	float snow_line = dot(snow_lines, season);
	float shade_side = -n.z * 50.0;
	float reach_down = cold + (gully - 0.5) * 120.0 + (0.5 - ridge) * 60.0 + shade_side + (broad - 0.5) * 70.0 + (medium - 0.5) * 50.0 + (fine - 0.5) * 24.0;
	float holds = smoothstep(0.50, 0.33, steep - (bands - 0.45) * 0.17 - (gully - 0.5) * 0.24 + (ridge - 0.5) * 0.10);
	float snow = smoothstep(snow_line - 14.0, snow_line + 26.0, reach_down) * holds;
	snow *= 1.0 - forest * 0.75;
	color = mix(color, mix(vec3(0.42, 0.49, 0.61), vec3(0.61, 0.645, 0.70), smoothstep(0.75, 0.35, gully)) * (0.90 + 0.16 * fine), snow);

	color *= mix(1.0, 0.62, wetness * (1.0 - snow));

	// Fresh snow, as on the near ground; trees show dark through it.
	// Where the snow line lies among the summits it climbs and falls with ribs and gullies.
	float uneven = (ridge - 0.5 + patches - 0.5) * 60.0 * smoothstep(1.5, 3.0, climate_share);
	float cover = fresh_snow(cold + uneven);
	float spots = broad * 0.35 + medium * 0.35 + fine * 0.30;
	float white = smoothstep(spots * 0.75, spots * 0.75 + 0.22, cover) * smoothstep(0.62, 0.42, steep - (bands - 0.5) * 0.25 * rocky);
	// Winter snow stays on the boughs, a passing fall soon drops off.
	white *= 1.0 - forest * mix(0.75 - 0.45 * crown_light, 0.62 - 0.55 * crown_light, season.w);
	color = mix(color, SNOW_COLOR * (0.92 + 0.12 * fine), white);
	snow = max(snow, white);

	// Hollows see less of the sky.
	float open_sky = mix(0.52, 1.0, smoothstep(0.15, 0.62, ridge)) * mix(1.0, 0.80, smoothstep(0.5, 0.95, gully));
	ALBEDO = color * mix(1.0, open_sky, 0.55);
	AO = open_sky;
	AO_LIGHT_AFFECT = 0.0;
	fine_rough = mix(0.95, 0.70, wetness * (1.0 - snow));
	fine_normal = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	ROUGHNESS = mix(0.95, 0.70, wetness);
	SPECULAR = 0.25;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(world_normal), 0.0)).xyz);

	// Alpenglow: the red sky lights the highest walls while the valleys are dark.
	vec2 low_sun = normalize(sun_dir.xz + vec2(0.0001));
	float faces_sun = smoothstep(-0.15, 0.75, dot(n.xz, low_sun) * 1.4 + n.y * 0.25);
	float glows = sky_pastel * smoothstep(0.10, -0.02, sun_dir.y) * smoothstep(-0.12, -0.05, sun_dir.y);
	glows *= 1.0 + 0.9 * sky_fire.x;  // stronger on a burning evening
	EMISSION = ALBEDO * alpenglow * faces_sun * glows * smoothstep(250.0, 480.0, cold) * light_reaches(world_pos) * 0.6;
}
