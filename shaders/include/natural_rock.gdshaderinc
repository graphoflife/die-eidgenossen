// Rock as it is: the shape comes from the measured land and the sun. Paint adds only what is too fine for both: beds,
// ledges, streaks of water, pale spots where it broke off, grass that holds on. All of it out of noise that is stretched
// along the beds, in several sizes; each one melts into its mean before it is smaller than a pixel, so more and more
// shows as one comes nearer and nothing flickers. Needs noise_tex, by_season and struct Lay.
// Simplified as the user chose it: what is small melts into calm faces.

// Cooler than the stone itself: the sun and the ground throw warm light on it.
const vec3 GREY_STONE = vec3(0.182, 0.212, 0.256);     // weathered limestone
const vec3 PALE_STONE = vec3(0.300, 0.328, 0.364);     // where it broke off not long ago
const vec3 GREY_GRANITE = vec3(0.168, 0.190, 0.214);
const vec3 PALE_GRANITE = vec3(0.262, 0.280, 0.300);
// Mind when changing it: with some lines left out the driver of the test laptop built a much slower shader (6.6 ms more
// close to a wall). Measure close by, not only from afar.
const float FINEST = 1.2;   // metres: finer than this is only seen a few steps away
const float TOUCH_FROM = 0.045;  // metres per pixel along its longer side: about 15 m on a slope seen from the foot
const float TOUCH = 1.0;  // how much fine grain there is close by, 0 = none
const float CALMER = 3.0;   // how much earlier than needed the rest melts into its mean
const vec3 LEDGE_GREEN = vec3(0.086, 0.122, 0.036);

// Noise around 0; longest = metres of one pixel along its longer side.
float around_zero(vec2 at, float per_metre, float longest) {
	return textureLod(noise_tex, at, log2(max(longest * per_metre * 256.0, 1.0))).r - 0.5;
}

// The same on a wall that faces any way: looked at from the east and from the south. scale = per metre along and up.
float on_wall(vec3 p, vec2 faces, vec2 scale, float longest) {
	float sum = 0.0;
	if (faces.x > 0.02) {
		sum += around_zero(vec2(p.z, p.y) * scale, max(scale.x, scale.y), longest) * faces.x;
	}
	if (faces.y > 0.02) {
		sum += around_zero(vec2(p.x, p.y) * scale + 0.37, max(scale.x, scale.y), longest) * faces.y;
	}
	return sum;
}

// Which way a slope faces, for on_wall(): nearly always one of the two alone.
vec2 faces_of(vec2 slope) {
	vec2 f = slope * slope + 0.0001;
	f /= f.x + f.y;
	return vec2(smoothstep(0.35, 0.65, f.x), smoothstep(0.35, 0.65, f.y));
}

// A noise that was laid on the land from above, 0-1: on slopes it is drawn out downhill, so there it comes from the side.
float unsmeared(float from_above, vec3 p, vec2 faces, float side, float scale, float longest) {
	return side <= 0.0 ? from_above : mix(from_above, on_wall(p, faces, vec2(scale), longest) + 0.5, side);
}

// Real turf for the ledges, a few steps away. near = 0: only its colour is painted, as from afar.
struct Turf {
	vec3 color;
	float tuft;  // the edge of the turf runs where the share of green is above this
	float near;
};
const Turf NO_TURF = Turf(vec3(0.0), 0.5, 0.0);
const float TURF_EDGE = 0.06;  // how soft the edge between turf and rock is close by

// Of a share of two kinds of ground close by: no half of each, but patches and tufts.
float ragged(float share, Turf turf) {
	return mix(share, smoothstep(turf.tuft - TURF_EDGE, turf.tuft + TURF_EDGE, share), turf.near);
}

vec3 crag_color(vec3 p, vec3 n, Lay lay, float granite, float longest, Turf turf, out vec3 leans, out float green) {
	float pixel = longest;
	longest = max(longest, FINEST) * CALMER;
	bool massive = granite > 0.5;
	float walls = smoothstep(0.06, 0.30, lay.steep);
	vec2 faces = n.xz * n.xz + 0.0001;
	faces /= faces.x + faces.y;
	// Across the beds, and along them. Limestone lies nearly level, granite splits along steep joints.
	float across = massive ? dot(p, vec3(0.80, 0.22, 0.56)) + (lay.vast - 0.5) * 60.0 : p.y + dot(p.xz, vec2(0.10, -0.16)) + (lay.vast - 0.5) * 90.0 + (lay.broad - 0.5) * 7.0;
	float along = massive ? p.y * 0.7 + dot(p.xz, vec2(-0.4, 0.5)) : dot(p.xz, vec2(0.62, 0.78));
	// They stand in groups; between them the wall is quiet.
	float group = mix(0.22, 1.0, smoothstep(0.40, 0.66, lay.medium * 0.45 + lay.broad * 0.55)) * (massive ? 0.6 * abs(granite * 2.0 - 1.0) : 1.0);
	vec2 thick = vec2(across * 0.0085, along * 0.0021);
	vec2 middle = vec2(across * 0.037 + 0.4, along * 0.0089);
	vec2 thin = vec2(across * 0.16 + 0.7, along * 0.0370);
	float bed_thick = around_zero(thick, 0.0085, longest);
	float bed_middle = around_zero(middle, 0.037, longest);
	float bed_thin = around_zero(thin, 0.16, longest);
	// Where a bed stands out it looks up to the sky, below it the wall is undercut.
	float ledge = (around_zero(middle + vec2(0.03, 0.0), 0.037, longest) - bed_middle) * 3.0 + (around_zero(thin + vec2(0.03, 0.0), 0.16, longest) - bed_thin) * 1.6;
	float beds = bed_thick * 0.55 + bed_middle * 0.95 + bed_thin * 0.15;
	float grain = 0.0;
	if (pixel < 1.6) {
		beds += around_zero(vec2(across * 0.62, along * 0.150), 0.62, longest) * 0.12;
		grain = on_wall(p, faces, vec2(0.21, 0.27), longest) * 0.25 + on_wall(p, faces, vec2(1.10, 1.30), longest) * 0.30;
	}
	// A few steps away the face is broken and uneven: the light on it shows that, no dark lines.
	vec3 rough = vec3(0.0);
	if (pixel < 0.16) {
		float close_by = smoothstep(0.16, 0.04, pixel);
		vec2 lumps = vec2(across * 0.115, along * 0.052);
		float lump = around_zero(lumps, 0.115, pixel);
		vec2 slope = (vec2(lump) - vec2(around_zero(lumps + vec2(0.022, 0.0), 0.115, pixel), around_zero(lumps + vec2(0.0, 0.022), 0.115, pixel))) * 3.4;
		vec2 chips = vec2(across * 0.47, along * 0.21);
		float chip = around_zero(chips, 0.47, pixel);
		slope += (vec2(chip) - vec2(around_zero(chips + vec2(0.022, 0.0), 0.47, pixel), around_zero(chips + vec2(0.0, 0.022), 0.47, pixel))) * 0.9;
		rough = (vec3(0.0, slope.x, 0.0) - vec3(0.62, 0.0, 0.78) * slope.y) * close_by;
		grain += (lump * 0.7 + chip * 0.25 + on_wall(p, faces, vec2(1.9, 2.3), pixel) * 0.2) * close_by;
	}
	// Within about 15 m a touch of the stone itself: small breaks in limestone, dark and pale crystals in granite.
	if (pixel < TOUCH_FROM) {
		float touch = smoothstep(TOUCH_FROM, TOUCH_FROM * 0.3, pixel) * TOUCH;
		vec2 breaks = vec2(across * 1.35, along * 0.80);
		float broken = around_zero(breaks, 1.35, pixel);
		rough.y += (broken - around_zero(breaks + vec2(0.022, 0.0), 1.35, pixel)) * mix(2.2, 1.0, granite) * touch;
		float crystals = on_wall(p, faces, vec2(6.1, 6.7), pixel);
		grain += (broken * mix(0.42, 0.20, granite) + crystals * mix(0.55, 0.45, granite)) * touch;
	}
	float weather = on_wall(p, faces, vec2(0.0047, 0.0062), longest);
	float broken_off = smoothstep(-0.16, 0.24, weather + bed_middle * 0.35 + (lay.medium - 0.5) * 0.3);
	vec3 color = mix(mix(GREY_STONE, PALE_STONE, broken_off), mix(GREY_GRANITE, PALE_GRANITE, broken_off), granite);
	color *= 1.0 + (beds * 1.5 * group + grain) * mix(0.35, 1.0, walls);
	// Water runs down from the ledges and leaves dark streaks.
	float runs = on_wall(p, faces, vec2(0.027, 0.0019), longest) + on_wall(p, faces, vec2(0.110, 0.0060), longest) * 0.2;
	// Only in some stretches of the wall, and least where the beds are strongest: else the two cross like cloth.
	float drips = smoothstep(0.50, 0.68, lay.vast * 0.4 + lay.broad * 0.6) * (1.0 - group * 0.6);
	float wet_streaks = smoothstep(-0.02, 0.30, runs - bed_thick * 0.4) * walls * smoothstep(0.22, 0.45, lay.steep) * drips;
	color *= 1.0 - wet_streaks * vec3(0.42, 0.40, 0.37) * 0.55;
	color *= mix(1.10, 0.78, smoothstep(0.30, 0.85, lay.gully));
	// Grass on the ledges, the less the steeper and the higher.
	float holds = bed_middle * 1.5 + bed_thick * 0.9 + (lay.medium - 0.5) * 0.7 - (lay.steep - 0.24) * 1.1;
	green = smoothstep(0.04, 0.20, holds) * smoothstep(0.62, 0.42, lay.steep) * smoothstep(210.0, 20.0, lay.line + (lay.broad - 0.5) * 120.0);
	vec3 grass = by_season(LEDGE_GREEN * 0.9, LEDGE_GREEN, vec3(0.125, 0.108, 0.040), vec3(0.125, 0.112, 0.070)) * (1.0 + (lay.medium - 0.5) * 0.8 + grain);
	green = ragged(green, turf);
	color = mix(color, mix(grass, mix(grass, turf.color, 0.6), turf.near), green * mix(0.85, 1.0, turf.near));
	leans = normalize(n + vec3(0.0, ledge * group * 0.6 * walls * (1.0 - green), 0.0) + rough * (1.0 - green));
	return color * STONE_LIGHT;
}

// Scree: grey, finer above and coarser below, with bushes where it has come to rest.
vec3 natural_rubble(vec3 p, Lay lay, float granite, float longest) {
	longest = max(longest, FINEST) * CALMER;
	vec3 color = mix(vec3(0.212, 0.238, 0.270), vec3(0.182, 0.200, 0.220), granite);
	float patches = lay.broad * 0.6 + lay.medium * 0.4 - 0.5;
	float grains = around_zero(p.xz * 0.091, 0.091, longest) * 0.5 + around_zero(p.zx * 0.43 + 0.3, 0.43, longest) * 0.6 + around_zero(p.xz * 1.7, 1.7, longest) * 0.7;
	color *= 1.0 + patches * 0.9 + grains * 1.3;
	float bushes = around_zero(p.xz * 0.034 + 0.61, 0.034, longest) + (lay.broad - 0.5) * 0.6;
	float grown = smoothstep(0.13, 0.20, bushes) * smoothstep(0.42, 0.22, lay.steep) * smoothstep(60.0, -80.0, lay.line);
	return mix(color, by_season(vec3(0.052, 0.082, 0.026), vec3(0.044, 0.076, 0.022), vec3(0.090, 0.076, 0.026), vec3(0.075, 0.072, 0.050)) * (1.0 + grains), grown * 0.85);
}
