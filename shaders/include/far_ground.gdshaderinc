// The colour of the land by the maps and by rule: meadow, wood, rock, rubble, ice and snow. One truth for the far
// land (far_land.gdshader) and for the ground of a place near its border (terrain.gdshader), so that nobody sees
// where the one ends and the other begins. Needs land_pictures, ground_color, snow, rock_surface, glacier,
// mountain_rock, mountain_ground, sun_light, wetness, sun_dir and sky_pastel.
#include "climate_lines.gdshaderinc"
const vec3 PALE_ROCK = vec3(0.255, 0.248, 0.232);

struct FarGround {
	vec3 color;
	vec3 n;
	float rough;
	float open_sky;
	float stone;   // how much is bare rock, 0-1
};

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

// dx, dy = how the spot changes from pixel to pixel, longest = metres in one pixel at most, away = metres
// to the eye, cover = what surface_at() says, at_least = how steep it is, if somebody knows it better than the relief (as Lay.steep).
FarGround far_ground(vec3 spot, vec2 dx, vec2 dy, float longest, float away, float cover, float at_least) {
	vec2 xz = spot.xz;
	vec2 land = xz + pattern_zero;
	float cold = spot.y * climate_share;
	float seen = sqrt(max(length(dx) * length(dy), 0.0001)) * 0.8;
	float copies = clamp(log2(max(away, 700.0) / 700.0), 0.0, 6.0);
	vec3 color = vec3(0.0);
	vec3 n = vec3(0.0, 1.0, 0.0);
	float rough = 0.95;
	float open_sky = 1.0;
	float stone_share = 0.0;
	// Shape.
	vec4 relief = relief_at(xz, dx, dy);
	sharpen_relief(relief, xz, away);
	// A wall some kilometres away is one great face: only a part of its small hollows shows.
	float face = smoothstep(0.55, 1.0, length(relief.xy)) * smoothstep(500.0, 1500.0, away);
	if (face > 0.0) {
		relief = mix(relief, relief_at(xz, dx + sign(dx) * 48.0, dy + sign(dy) * 48.0), face * mix(0.65, wall_calm, true_counts));
	}
	n = normalize(vec3(-relief.x, 1.0, -relief.y));
	float gully = 1.0 - relief.z;
	float ridge = relief.w;
	float slope = length(relief.xy);
	float steep = max(1.0 - 1.0 / sqrt(1.0 + slope * slope * 1.2), at_least);

	// What the maps say lies here; the rules below only make its edges and its small shapes.
	float fray_lod = max(2.0, log2(max(seen * 0.55, 1.0)));
	float mapped = cover_counts > 0.0 ? cover_counts * cover_known(xz) : 0.0;
	Cover map = Cover(0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0);
	if (mapped > 0.0) {
		map = cover_at(xz, land, away, fray_lod);
	}
	Ice glacier = Ice(0.0, 0.0, 0.0, 0.0);
	if (ice_share > 0.0) {
		vec2 at = (xz - middle_frame.xy) / middle_frame.zw;
		glacier = ice_at(at);
		glacier.cover *= ice_share;
		glacier.bare *= ice_share;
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
	// The woods keep the noise from above: the trees stand by the same.
	float ragged = (medium - 0.5) * 0.22 + (fine - 0.5) * 0.22;
	float side = smoothstep(0.20, 0.38, steep);
	if (side > 0.0) {
		vec3 p = vec3(land.x, spot.y, land.y);
		vec2 faces = faces_of(relief.xy);
		float size = exp2(-floor(copies + 0.5));
		medium = unsmeared(medium, p, faces, side, 0.013 * size, longest);
		fine = unsmeared(fine, p, faces, side, 0.055 * size, longest);
	}

	// Meadows below, alps above; lighter where they catch the sun, moist in hollows.
	color = meadow_color(land * 0.4, spot.y, noise_tex) * (0.75 + 0.5 * medium);
	vec3 pasture = mix(by_season(vec3(0.088, 0.140, 0.030), vec3(0.074, 0.128, 0.026), vec3(0.112, 0.122, 0.032), vec3(0.150, 0.132, 0.070)),
			by_season(vec3(0.150, 0.165, 0.045), vec3(0.122, 0.158, 0.038), vec3(0.176, 0.142, 0.046), vec3(0.200, 0.168, 0.096)), smoothstep(0.35, 0.65, broad));
	color = mix(color, pasture * (0.7 + 0.6 * medium), 0.6);
	color = mix(color, by_season(vec3(0.150, 0.130, 0.058), vec3(0.112, 0.138, 0.044), vec3(0.172, 0.112, 0.046), vec3(0.160, 0.130, 0.076)) * (0.7 + 0.6 * medium), smoothstep(tree_line - 80.0, tree_line + 30.0, cold + (broad - 0.5) * 80.0) * 0.8);

	if (mapped > 0.0) {
		float dry = -relief.y > 0.05 && spot.y + SEA_LEVEL < 1650.0 ? dry_valley(xz, -relief.y, spot.y + SEA_LEVEL) * mapped : 0.0;
		if (dry > 0.0) {
			color = wild_meadow(color, dry, 0.0);
		}
	}

	// Woods: the same as TrueShape.wood_at(), with ragged edges, avalanche
	// gullies and ribs on top. The gentle land below is cleared and tilled.
	float farmed = smoothstep(130.0, 70.0, cold) * smoothstep(0.045, 0.012, steep);
	float wood = (vast - 0.5) * 2.0 + (textureLod(noise_tex, land * 0.0031 + 0.31, 2.0).r - 0.5) * 0.7 + mix(-0.06, 0.26, smoothstep(0.12, 0.60, slope));
	float line = (cold - tree_line - (ridge - 0.5) * 50.0) / 130.0;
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
	if (mapped > 0.0) {
		// Avalanche tracks and clearings stay, the outline is the one of the map.
		float shut = map.rock + map.scree + map.ice + map.vines + map.settled + map.water + smoothstep(tree_line - 15.0, tree_line + 15.0, cold);
		float mapped_wood = loosened(map.wood - cut * 1.5, textureLod(noise_tex, land * 0.013, max(2.0, log2(max(seen * 3.3, 1.0)))).r, shut, land, fray_lod);
		forest = mix(forest, mapped_wood, mapped);
		farmed *= 1.0 - mapped * smoothstep(0.2, 0.5, map.rock + map.scree + map.ice);
	}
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
	float dip = spot.y + dot(land, vec2(0.10, -0.16)) + (vast - 0.5) * 90.0;
	float thick_beds = smoothstep(0.38, 0.62, textureLod(noise_tex, vec2(dip * 0.0024 + 0.13, dot(land, vec2(0.00021, 0.00027))), log2(max(seen * 0.6, 1.0))).r);
	float wall = smoothstep(0.20, 0.34, steep);
	float broken = ((medium - 0.5) * 0.10 + (fine - 0.5) * 0.10) * mix(1.0, 0.35, wall) + (gully - 0.5) * 0.10 + (thick_beds - 0.4) * 0.10 * wall;
	float high = smoothstep(tree_line - 110.0, tree_line + 60.0, cold);
	float rocky = smoothstep(0.0, 0.10, steep + broken - mix(0.33, 0.165, high));
	// Above the last grass there is only rock, scree and ice.
	rocky = max(rocky, smoothstep(tree_line + 190.0, tree_line + 330.0, cold + (medium - 0.5) * 160.0));
	float granite = 0.0;
	Lay lay = Lay(steep, broken, cold - tree_line, vast, broad, medium, gully, mapped > 0.0 ? tongues_at(land, seen) : 0.5);
	float blocky = mapped * step(0.01, max(map.rock + map.scree, steep - 0.18));
	if (blocky > 0.0) {
		granite = cover_granite(xz);
	}
	if (mapped > 0.0) {
		rocky = mix(rocky, mapped_rock(map, lay), mapped);
		// The central massifs are granite and gneiss: no beds, joints instead.
		granite *= mapped;
	}
	float scree = smoothstep(0.0, 0.08, steep + broken - mix(0.30, 0.16, high)) * smoothstep(0.42, 0.62, gully) * (0.4 + 0.6 * high);
	if (mapped > 0.0) {
		scree = mix(scree, max(mapped_scree(map, lay), scree * 0.35), mapped);
		// A bog: brown and dark, wet moss between.
		if (map.bog > 0.0) {
			// It lies in the meadow, not on it: wet spots and tussocks, never one closed sheet.
			color = wild_meadow(color, 0.0, smoothstep(0.10, 0.95, map.bog + (broad - 0.5) * 0.9 + (medium - 0.5) * 0.7) * 0.60 * mapped);
		}
	}
	// Rubble has the colour of the rock it fell from, a little lighter.
	vec3 stones = mix(vec3(0.262, 0.255, 0.240), mix(vec3(0.200, 0.202, 0.200), vec3(0.158, 0.168, 0.176), granite), mapped) * mix(1.0, 0.55 + 0.90 * medium, mapped);
	float grainy = 0.75 + 0.5 * fine;
	if (blocky > 0.0 && scree * (1.0 - rocky) > 0.0) {
		vec3 leans;
		float foot = 0.0;
		if (longest < 7.5) {  // further away no block is seen
			vec2 above = relief_at(xz + relief.xy / max(slope, 0.001) * FOOT_REACH, dx, dy).xy;
			foot = foot_of(length(above), slope);
		}
		stones = rubble_color(vec3(land.x, spot.y, land.y), n, lay, sun_dir, foot, granite, longest, away, leans);
		n = normalize(mix(n, leans, scree * (1.0 - forest)));
		grainy = 1.0;
	}
	color = mix(color, stones * grainy * mix(1.0, 0.55, aloft), scree * (1.0 - forest * 0.7));
	float bands = 0.5;
	if (rocky > 0.0) {
		// Granite has no beds, and only the old rule asks for its tones.
		if (granite * blocky * (1.0 - aloft) < 0.999) {
			float beds = exp2(-floor(copies * 0.6));
			float layers = textureLod(noise_tex, vec2(dip * 0.0060, dot(land, vec2(0.0011, 0.0014))), log2(max(seen * 1.5, 1.0))).r;
			float thin_layers = textureLod(noise_tex, vec2(dip * 0.034 * beds + 0.4, dot(land, vec2(0.0050, 0.0034))), log2(max(seen * beds * 8.7, 1.0))).r;
			bands = clamp((layers - 0.5) * 1.7 + (thin_layers - 0.5) * 0.7 + 0.5, 0.0, 1.0);
			bands = mix(0.5, bands, smoothstep(0.30, 0.62, medium * 0.5 + broad * 0.5));  // never evenly striped
			bands = mix(bands, 0.5 + (fine - 0.5) * 0.5, granite * 0.9);
		}
		vec3 rock = vec3(0.0);
		// The old rule: from high up, and where no map counts.
		if (blocky * (1.0 - aloft) < 1.0) {
			rock = mix(vec3(0.115, 0.122, 0.138), vec3(0.350, 0.342, 0.322), bands);
			rock *= mix(1.15, mix(0.52, 0.74, face), smoothstep(0.35, 0.85, gully)) * (0.55 + 0.50 * fine + 0.40 * medium);
			rock = mix(rock, vec3(0.27, 0.215, 0.150), smoothstep(0.58, 0.75, broad) * 0.25);
			// Close enough to see joints and beds: the painted rock of the near ground.
			if (rocky > 0.0 && away < 6000.0 && blocky < 1.0) {
				vec3 bend;
				vec3 painted = rock_surface(spot * 0.25, n, 1.0, away, bend);
				float close = smoothstep(6000.0, 2500.0, away);
				// From afar the beds speak, not the spots of the pattern.
				float calmer = smoothstep(250.0, 1200.0, away);
				painted = mix(painted, PALE_ROCK * mix(0.55, 1.30, thick_beds * 0.55 + bands * 0.45), calmer * 0.80);
				rock = mix(rock, painted * mix(1.1, mix(0.6, 0.80, face), smoothstep(0.35, 0.85, gully)), close * 0.85);
				n = normalize(n + bend * mix(0.5, 0.12, calmer) * close * rocky);
			}
			rock = mix(rock, vec3(0.128, 0.140, 0.152) * (0.40 + 0.85 * fine + 0.45 * medium) * mix(1.12, 0.66, smoothstep(0.35, 0.85, gully)) * mix(vec3(1.0), vec3(0.98, 1.04, 0.86), smoothstep(0.52, 0.70, broad)), granite);
			// From above in full light bare limestone looks like snow: greyer, with grass on its ledges.
			rock = mix(rock, mix(rock * vec3(0.50, 0.52, 0.50), vec3(0.085, 0.105, 0.045), 0.35 * (1.0 - bands)), aloft);
		}
		if (blocky * (1.0 - aloft) > 0.0) {
			vec3 leans;
			float green;
			vec3 calm = crag_color(vec3(land.x, spot.y, land.y), n, lay, granite, longest, NO_TURF, leans, green);
			rock = mix(rock, calm, blocky * (1.0 - aloft));
			n = normalize(mix(n, leans, rocky * blocky * (1.0 - aloft)));
		}
		color = mix(color, rock, rocky);
		n = normalize(n + vec3(0.0, (bands - 0.5) * 0.35 * rocky, 0.0));
	}

	if (mapped > 0.0 && map.ice > 0.0) {
		// No lines of flow are known here: quiet ice, crevasses across the slope.
		glacier.cover = max(glacier.cover, smoothstep(0.35, 0.60, map.ice + ragged * 0.4) * mapped);
		glacier.across = 0.5 + (broad - 0.5) * 0.1;
		glacier.along = (spot.y + SEA_LEVEL) * 1.6 + broad * 260.0;
	}
	if (glacier.bare > 0.0) {
		// Where ice lay a hundred years ago nothing grows yet: pale rubble, worn rock.
		vec3 young = mix(vec3(0.205, 0.196, 0.180), vec3(0.400, 0.385, 0.355), clamp(0.5 + (fine - 0.5) * 1.2 + (medium - 0.5) * 0.9 - (gully - 0.5) * 0.7, 0.0, 1.0));
		color = mix(color, young, glacier.bare * 0.9);
	}
	if (away < 2600.0 && aloft <= 0.0) {
		// A meadow is not one colour: ripe grass on what is dry, dark in the hollows, single bushes and stones.
		float open_land = (1.0 - max(rocky, scree)) * (1.0 - forest) * (1.0 - glacier.cover) * smoothstep(2600.0, 1500.0, away);
		float grown = textureLod(noise_tex, (mat2(vec2(0.60, 0.80), vec2(-0.80, 0.60)) * land) * 0.0043 + 0.19, log2(max(seen * 0.0043 * 256.0, 1.0))).r;
		color *= mix(vec3(1.0), mix(vec3(0.70, 0.86, 0.74), vec3(1.16, 1.06, 0.92), smoothstep(0.30, 0.70, grown * 0.6 + relief.z * 0.4)), open_land * 0.85);
		float dabs_lod = log2(max(seen * 0.0230 * 256.0, 1.0));
		if (open_land > 0.0 && dabs_lod < 4.0) {
			float dabs = textureLod(noise_tex, land * 0.0230 + 0.53, dabs_lod).r;
			float some = open_land * smoothstep(4.0, 2.0, dabs_lod);
			color = mix(color, color * vec3(0.42, 0.56, 0.44), smoothstep(0.74, 0.80, dabs * 0.75 + grown * 0.25) * some * (1.0 - side));
			color = mix(color, vec3(0.300, 0.290, 0.262), smoothstep(0.22, 0.17, dabs * 0.8 + grown * 0.2) * smoothstep(0.02, 0.10, steep) * some * 0.8);
		}
	}
	if (away < 1100.0) {
		// Tufts, stones and hollows right below the eye.
		float tufts = textureLod(noise_tex, land * 0.0173 + 0.7, log2(max(seen * 0.0173 * 256.0, 1.0))).r;
		float grains = textureLod(noise_tex, (mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * land) * 0.0471, log2(max(seen * 0.0471 * 256.0, 1.0))).r;
		float dots = ((tufts - 0.5) * 0.7 + (grains - 0.5) * 0.7) * mix(1.0, smoothstep(0.32, 0.08, steep), mapped);  // on a slope they would be strokes
		color *= 1.0 + dots * smoothstep(1100.0, 350.0, away) * (1.0 - forest * 0.6) * (1.0 - blocky * max(rocky, scree));
		color = mix(color, color * vec3(0.72, 0.95, 0.62), smoothstep(0.06, 0.20, tufts - 0.5) * smoothstep(1100.0, 350.0, away) * (1.0 - max(rocky, scree * blocky)) * 0.6 * (1.0 - side));
	}

	// Old snow: closed above, tongues in shaded gullies, bands on the ledges.
	float snow_line = dot(snow_lines, season);
	float reach_down = cold + (gully - 0.5) * 120.0 + (0.5 - ridge) * 60.0 - n.z * 60.0 + (broad - 0.5) * 70.0 + (medium - 0.5) * 50.0 + (fine - 0.5) * 24.0;
	// Glaciers cling to steeper walls than snow does.
	float ice = smoothstep(780.0, 980.0, cold);
	float holds = smoothstep(0.42 + 0.16 * ice, 0.27 + 0.10 * ice, steep - (bands - 0.45) * 0.17 - (gully - 0.5) * 0.24 + (ridge - 0.5) * 0.10);
	float snow = smoothstep(snow_line - 14.0, snow_line + 26.0, reach_down) * holds;
	snow *= (1.0 - forest * 0.75) * (1.0 - glacier.cover);
	// What the maps call rock and scree is free of snow in summer, but for the gullies.
	snow *= 1.0 - mapped * season.y * (1.0 - smoothstep(0.55, 0.80, gully)) * 0.8;
	color = mix(color, mix(vec3(0.42, 0.49, 0.61), vec3(0.61, 0.645, 0.70), smoothstep(0.75, 0.35, gully)) * (0.90 + 0.16 * fine), snow);
	if (glacier.cover > 0.0) {
		float cleft;
		float dirt;
		// Ice of the maps is steeper than a valley glacier: finer lines blur, else it is nothing but dots.
		float spread = map.ice > 0.0 ? mix(1.0, 3.0 + 6.0 * slope, mapped) : 1.0;
		color = mix(color, ice_color(glacier, land, seen * spread, slope, spot.y + SEA_LEVEL, cleft, dirt), glacier.cover);
		// One wall of a crevasse looks down the valley, the other one up.
		n = normalize(n + vec3(relief.x, 0.0, relief.y) * cleft * 1.4 * glacier.cover);
	}
	color *= mix(1.0, 0.62, wetness * (1.0 - max(snow, glacier.cover)));

	// Fresh snow, as on the near ground; trees show dark through it.
	float spots = broad * 0.35 + medium * 0.35 + fine * 0.30;
	float white = smoothstep(spots * 0.75, spots * 0.75 + 0.22, fresh_snow(spot.y)) * smoothstep(0.55, 0.36, steep - (bands - 0.5) * 0.25 * rocky);
	white *= 1.0 - forest * mix(0.75 - 0.45 * crown_light, 0.62 - 0.55 * crown_light, season.w);
	color = mix(color, SNOW_COLOR * (0.92 + 0.12 * fine), white);
	snow = max(snow, white);
	stone_share = max(rocky, scree) * blocky * (1.0 - forest) * (1.0 - snow) * (1.0 - glacier.cover);

	// Hollows see less of the sky.
	open_sky = mix(0.52, 1.0, smoothstep(0.15, 0.62, ridge)) * mix(1.0, 0.80, smoothstep(0.5, 0.95, gully));
	color *= mix(1.0, open_sky, 0.55);
	rough = mix(0.95, 0.70, wetness * (1.0 - snow));
	return FarGround(color, n, rough, open_sky, stone_share);
}

// Alpenglow: the red sky lights the highest walls while the valleys are dark.
vec3 alpenglow_on(vec3 color, vec3 n, vec3 spot) {
	float glows = sky_pastel * smoothstep(0.10, -0.02, sun_dir.y) * smoothstep(-0.12, -0.05, sun_dir.y);
	if (glows <= 0.0) {
		return vec3(0.0);
	}
	float faces_sun = smoothstep(-0.15, 0.75, dot(n.xz, normalize(sun_dir.xz + vec2(0.0001))) * 1.4 + n.y * 0.25);
	glows *= 1.0 + 0.9 * sky_fire.x;  // stronger on a burning evening
	return color * alpenglow * faces_sun * glows * smoothstep(300.0, 560.0, spot.y * climate_share) * light_reaches(spot) * 0.6;
}
