// What lies where in the country, out of cover_layers.gd: classes every 25 m around the flier, every
// 100 m beyond. The same numbers as CoverMap.Kind. Needs noise_tex.
uniform sampler2DArray cover_tiles : repeat_disable, filter_nearest;
uniform sampler2D cover_far : repeat_disable, filter_nearest;
uniform vec2 cover_there[9];                // column and row of the picture in each layer
uniform vec2 cover_corner = vec2(0.0);      // x and z of the corner from which they are counted
uniform vec2 cover_first = vec2(0.0);       // its column and row on the whole map
uniform float cover_counts = 0.0;           // 0 = only the old rules
// Metres to the shore of every lake and pond, the same pictures: 128 = shore, one more = half a metre further out on
// the water, see standing_water.gd.
uniform sampler2DArray water_tiles : repeat_disable, filter_linear;

const float WANDER = 60.0;                  // as CoverMap.WANDER
const float FRAY = 190.0;                   // as CoverMap.FRAY
const float COVER_FINE = 900.0;              // metres; beyond, a square of the map is a few pixels wide

const vec4 COVER_AREA = vec4(474000.0, 50000.0, 858000.0, 306000.0);  // all pictures together: west, south, east, north (LV03)
const float COVER_FADES = 2500.0;

// 1 where the maps know the land, 0 beyond their end: there the old rules hold. As CoverMap.has().
float cover_known(vec2 xz) {
	vec2 at = vec2(COVER_AREA.x + cover_first.x * 25600.0 + xz.x - cover_corner.x, COVER_AREA.w - cover_first.y * 25600.0 - (xz.y - cover_corner.y));
	vec2 inside = min(at - COVER_AREA.xy, COVER_AREA.zw - at);
	return smoothstep(0.0, COVER_FADES, min(inside.x, inside.y));
}

struct Cover {
	float wood;
	float rock;
	float scree;
	float ice;
	float bog;
	float vines;
	float settled;
	float water;
};

// Metres to the shore, above 0 on the water, up to 63; -64 = no water near, -1000 = not known here.
float measured_shore(vec2 xz) {
	vec2 at = (xz - cover_corner) / 25600.0;
	ivec2 tile = ivec2(floor(at));
	int layer = tile.x % 3 + 3 * (tile.y % 3);
	if (tile.x < 0 || tile.y < 0 || distance(cover_there[layer], vec2(tile)) > 0.1) {
		return -1000.0;
	}
	return textureLod(water_tiles, vec3(fract(at), float(layer)), 0.0).r * 127.5 - 64.0;
}

// The nearest river of each value, the same pictures, see stream_net.gd: way to its middle, direction, width.
uniform sampler2DArray stream_tiles : repeat_disable, filter_nearest;
const float STREAM_WIDE = 8.2;              // as StreamNet.WIDE
const float NO_STREAM = 60.0;

// x: metres to the bank of the nearest river or stream, below 0 on it; y: half its width.
vec2 stream_near(vec2 xz) {
	vec2 at = (xz - cover_corner) / 25.0 - 0.5;
	ivec2 first = ivec2(floor(at));
	vec2 part = at - vec2(first);
	vec2 best = vec2(NO_STREAM, 0.0);       // of the one that counts most here
	vec2 main_way = vec2(0.0);
	float heaviest = 0.0;
	vec4 found[4];                          // way to the line (signed), half width, weight, -
	vec2 ways[4];
	for (int i = 0; i < 4; i++) {
		ivec2 off = ivec2(i & 1, i >> 1);
		ivec2 here = first + off;
		ivec2 tile = here >> ivec2(10);
		int layer = tile.x % 3 + 3 * (tile.y % 3);
		found[i] = vec4(0.0);
		if (here.x < 0 || here.y < 0 || distance(cover_there[layer], vec2(tile)) > 0.1) {
			continue;
		}
		vec4 line = texelFetch(stream_tiles, ivec3(here & ivec2(1023), layer), 0);
		if (line.a < 0.5) {
			continue;
		}
		float turn = line.g * 255.0 / 256.0 * 6.2831853;
		vec2 way = vec2(cos(turn), sin(turn));
		float half_width = line.b * STREAM_WIDE;
		vec2 share = mix(1.0 - part, part, vec2(off));
		found[i] = vec4(line.r * 63.75 - dot((at - vec2(here)) * 25.0, way), half_width * half_width, share.x * share.y + 0.0001, 0.0);
		ways[i] = way;
		if (found[i].z > heaviest) {
			heaviest = found[i].z;
			main_way = way;
		}
	}
	if (heaviest <= 0.0) {
		return best;
	}
	// Those that mean the same line are blended, so that it bends softly; another one near a mouth counts for itself.
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		if (found[i].z <= 0.0) {
			continue;
		}
		float alike = dot(ways[i], main_way);
		if (abs(alike) > 0.6) {
			sum += vec3(found[i].x * sign(alike), found[i].y, 1.0) * found[i].z;
		} else {
			float beside = abs(found[i].x) - found[i].y + (1.0 - found[i].z) * 7.0;
			best = beside < best.x ? vec2(beside, found[i].y) : best;
		}
	}
	sum /= sum.z;
	float bank = abs(sum.x) - sum.y;
	return bank < best.x ? vec2(bank, sum.y) : best;
}

int cover_kind(ivec2 at) {
	ivec2 tile = at >> ivec2(10);
	int layer = tile.x % 3 + 3 * (tile.y % 3);
	if (tile.x >= 0 && tile.y >= 0 && distance(cover_there[layer], vec2(tile)) < 0.1) {
		return int(texelFetch(cover_tiles, ivec3(at & ivec2(1023), layer), 0).r * 255.0 + 0.5);
	}
	ivec2 wide = (at + ivec2(cover_first) * 1024) >> ivec2(2);
	ivec2 size = textureSize(cover_far, 0);
	return wide.x < 0 || wide.y < 0 || wide.x >= size.x || wide.y >= size.y ? 0 : int(texelFetch(cover_far, wide, 0).r * 255.0 + 0.5);
}

// 1 = granite and gneiss, 0 = the limestone in front of it. The northern edge of the central massifs, drawn by hand
// from Lauterbrunnen over Innertkirchen to Erstfeld and on to the Rhone near Martigny: a rough line, not a geological map.
float cover_granite(vec2 xz) {
	float east = 474000.0 + cover_first.x * 25600.0 + xz.x - cover_corner.x;
	float north = 306000.0 - cover_first.y * 25600.0 - (xz.y - cover_corner.y);
	return smoothstep(-1500.0, 2500.0, min(153000.0 + (east - 636000.0) * 0.6, 187000.0) - north);
}

// Sunny slopes above the Rhone between Martigny and Brig, the driest land of the country: as TrueShape.mapped_dry(). A guess.
float dry_valley(vec2 xz, float south, float sea) {
	vec2 at = vec2(474000.0 + cover_first.x * 25600.0 + xz.x - cover_corner.x, 306000.0 - cover_first.y * 25600.0 - (xz.y - cover_corner.y));
	const vec2 FROM = vec2(572000.0, 106000.0);
	const vec2 BEND = vec2(594000.0, 120000.0);
	const vec2 TO = vec2(642000.0, 129500.0);
	vec2 a = BEND - FROM;
	vec2 b = TO - BEND;
	float away = min(distance(at, FROM + a * clamp(dot(at - FROM, a) / dot(a, a), 0.0, 1.0)), distance(at, BEND + b * clamp(dot(at - BEND, b) / dot(b, b), 0.0, 1.0)));
	return smoothstep(9000.0, 6000.0, away) * smoothstep(0.05, 0.35, south) * smoothstep(1650.0, 1250.0, sea);
}

// How far the edges of the map wander here, metres; TrueShape.wood_at() of a stream does the same.
// The second part folds the edge over itself: groups of trees stand before a wood, bays reach into it.
// lod = 2 near by; further away what is smaller than a pixel melts into its mean.
vec2 cover_wander(vec2 land, float lod) {
	return (vec2(textureLod(noise_tex, land * 0.0031 + 0.31, 2.0).r, textureLod(noise_tex, land.yx * 0.0047 + 0.77, 2.0).r) - 0.5) * WANDER
			+ (vec2(textureLod(noise_tex, land * 0.0021 + vec2(0.13, 0.57), lod).r, textureLod(noise_tex, land.yx * 0.0024 + vec2(0.41, 0.29), lod).r) - 0.5) * FRAY;
}

// The wood of a map is one closed area. Clearings in it, small groups of trees on the open land around it:
// share = wood of the map, medium = noise in small patches, shut = how much of the land bears no tree at all.
// As TrueShape.loosened().
float loosened(float share, float medium, float shut, vec2 land, float lod) {
	float groups = textureLod(noise_tex, vec2(land.x * 0.8 + land.y * 0.6, land.y * 0.8 - land.x * 0.6) * 0.0019 + vec2(0.67, 0.21), lod).r * 0.8 + medium * 0.2;
	float wood = smoothstep(0.16, 0.78, share + (medium - 0.5) * 0.5) * (1.0 - 0.85 * smoothstep(0.68, 0.78, groups));
	return max(wood, 0.75 * smoothstep(0.33, 0.28, groups) * smoothstep(0.5, 0.1, shut));
}

// Nearly always all values lie in one picture, which is looked for once: layer, or -1.
int cover_layer(ivec2 first, ivec2 last) {
	ivec2 tile = first >> ivec2(10);
	int layer = tile.x % 3 + 3 * (tile.y % 3);
	return tile == (last >> ivec2(10)) && tile.x >= 0 && tile.y >= 0 && distance(cover_there[layer], vec2(tile)) < 0.1 ? layer : -1;
}

void cover_add(ivec2 at, int layer, float share, inout vec4 grown, inout vec4 used) {
	int kind = layer >= 0 ? int(texelFetch(cover_tiles, ivec3(at & ivec2(1023), layer), 0).r * 255.0 + 0.5) : cover_kind(at);
	grown += share * vec4(kind == 1 ? 1.0 : 0.0, kind == 2 ? 1.0 : 0.0, kind == 3 ? 1.0 : 0.0, kind == 4 ? 1.0 : 0.0);
	used += share * vec4(kind == 5 ? 1.0 : 0.0, kind == 6 || kind == 7 ? 1.0 : 0.0, kind == 8 || kind == 9 ? 1.0 : 0.0, kind >= 10 ? 1.0 : 0.0);
}

// away = metres from the eye: far off four values do instead of nine. The steps are written out one by
// one: weights in a list and a loop of changing length cost a graphics card twice as much.
Cover cover_at(vec2 xz, vec2 land, float away, float lod) {
	vec4 grown = vec4(0.0);  // wood, rock, scree, ice
	vec4 used = vec4(0.0);   // bog, vines, settled, water
	vec2 at = (xz + cover_wander(land, lod) - cover_corner) / 25.0;
	if (away > COVER_FINE) {
		ivec2 first = ivec2(floor(at - 0.5));
		vec2 t = fract(at - 0.5);
		int layer = cover_layer(first, first + 1);
		vec4 shares = vec4((1.0 - t.x) * t.y, t.x * t.y, t.x * (1.0 - t.y), (1.0 - t.x) * (1.0 - t.y));  // the order of a gathered look
		if (layer >= 0) {
			ivec4 kinds = ivec4(textureGather(cover_tiles, vec3(vec2((first & ivec2(1023)) + 1) / 1024.0, float(layer))) * 255.0 + 0.5);
			grown = vec4(dot(shares, vec4(equal(kinds, ivec4(1)))), dot(shares, vec4(equal(kinds, ivec4(2)))), dot(shares, vec4(equal(kinds, ivec4(3)))), dot(shares, vec4(equal(kinds, ivec4(4)))));
			used = vec4(dot(shares, vec4(equal(kinds, ivec4(5)))), dot(shares, vec4(equal(kinds, ivec4(6))) + vec4(equal(kinds, ivec4(7)))), dot(shares, vec4(equal(kinds, ivec4(8))) + vec4(equal(kinds, ivec4(9)))), dot(shares, vec4(greaterThanEqual(kinds, ivec4(10)))));
			return Cover(grown.x, grown.y, grown.z, grown.w, used.x, used.y, used.z, used.w);
		}
		cover_add(first, layer, (1.0 - t.x) * (1.0 - t.y), grown, used);
		cover_add(first + ivec2(1, 0), layer, t.x * (1.0 - t.y), grown, used);
		cover_add(first + ivec2(0, 1), layer, (1.0 - t.x) * t.y, grown, used);
		cover_add(first + ivec2(1, 1), layer, t.x * t.y, grown, used);
	} else {
		// Rounded over 3 x 3 values: with straight weights every border shows the squares of the map.
		ivec2 first = ivec2(floor(at)) - 1;
		vec2 t = fract(at);
		vec2 a = 0.5 * (1.0 - t) * (1.0 - t);
		vec2 b = 0.5 + t * (1.0 - t);
		vec2 c = 0.5 * t * t;
		int layer = cover_layer(first, first + 2);
		cover_add(first, layer, a.x * a.y, grown, used);
		cover_add(first + ivec2(1, 0), layer, b.x * a.y, grown, used);
		cover_add(first + ivec2(2, 0), layer, c.x * a.y, grown, used);
		cover_add(first + ivec2(0, 1), layer, a.x * b.y, grown, used);
		cover_add(first + ivec2(1, 1), layer, b.x * b.y, grown, used);
		cover_add(first + ivec2(2, 1), layer, c.x * b.y, grown, used);
		cover_add(first + ivec2(0, 2), layer, a.x * c.y, grown, used);
		cover_add(first + ivec2(1, 2), layer, b.x * c.y, grown, used);
		cover_add(first + ivec2(2, 2), layer, c.x * c.y, grown, used);
	}
	return Cover(grown.x, grown.y, grown.z, grown.w, used.x, used.y, used.z, used.w);
}
