// The measured heights every 2 to 64 m on the graphics card, filled by true_layers.gd.
// Level 0 has a point every 2 m, each further one twice as far apart, up to level 5.
uniform sampler2DArray true_layers : repeat_disable, filter_linear;
// For each layer: column and row of the tile in it, how far it has faded in.
uniform vec4 true_tiles[54];
uniform vec2 true_corner = vec2(0.0);  // x and z of the corner from which the tiles are counted
uniform float true_counts = 0.0;       // 0 = only the coarser pictures, as without the files

// Places modelled by hand stand on the coarser heights, see ModelledSquares: middle and half a side.
uniform vec3 modelled[8];
uniform int modelled_count = 0;
const float MODELLED_RING = 240.0;

float free_share(vec2 xz) {
	float share = 1.0;
	for (int i = 0; i < modelled_count; i++) {
		vec2 off = abs(xz - modelled[i].xy);
		share *= smoothstep(modelled[i].z, modelled[i].z + MODELLED_RING, max(off.x, off.y));
	}
	return share;
}

const int TRUE_LEVELS = 6;
const float TRUE_SIDE = 512.0;         // points of a layer, of them 6 of the neighbours on each side

// x = height above the sea, metres; y = how much it counts.
vec2 true_tile(vec2 xz, int level) {
	vec2 at = (xz - true_corner) / (1000.0 * float(1 << level));
	vec2 tile = floor(at);
	int layer = level * 9 + int(tile.x - 3.0 * floor(tile.x / 3.0)) + 3 * int(tile.y - 3.0 * floor(tile.y / 3.0));
	vec4 there = true_tiles[layer];
	if (there.z <= 0.0 || distance(there.xy, tile) > 0.1) {
		return vec2(0.0);
	}
	return vec2(textureLod(true_layers, vec3(((at - tile) * 500.0 + 6.0) / TRUE_SIDE, float(layer)), 0.0).r, there.z * true_counts);
}

// From this level on the finest tile that is there. x = sum of heights, y = share they make up.
vec2 true_height(vec2 xz, int level) {
	vec2 found = vec2(0.0);
	for (int l = clamp(level, 0, TRUE_LEVELS - 1); l < TRUE_LEVELS; l++) {
		vec2 one = true_tile(xz, l);
		found += vec2(one.x, 1.0) * one.y * (1.0 - found.y);
		if (found.y > 0.999) {
			break;
		}
	}
	return found;
}

// Metres between two points of the finest tile that is there, from this level on.
float true_step(vec2 xz, int level) {
	int l = clamp(level, 0, TRUE_LEVELS - 1);
	while (l < TRUE_LEVELS - 1 && true_tile(xz, l).y < 0.5 * true_counts) {
		l++;
	}
	return 2.0 * float(1 << l);
}

// The coarse levels are means and cut every ridge off, each about twice as much as the one before:
// half of what the next one loses gives it back (Matterhorn, skyline at 32 m: 11 m too low, so 1 m).
const float RIDGES_BACK = 0.5;

vec2 ridged_height(vec2 xz, int level) {
	vec2 found = true_height(xz, level);
	if (level < 2 || level >= TRUE_LEVELS - 1 || found.y <= 0.0) {
		return found;
	}
	vec2 coarser = true_height(xz, level + 1);
	if (coarser.y > 0.0) {
		found.x += (found.x - coarser.x / coarser.y * found.y) * RIDGES_BACK;
	}
	return found;
}

// Slope east and south in xy, share in z, from this level or the first coarser one that is wholly there.
// Finds its tile once: the four points around lie in the same layer, which knows 6 points beyond its edge.
vec3 true_slope(vec2 xz, int level) {
	for (int l = clamp(level, 0, TRUE_LEVELS - 1); l < TRUE_LEVELS; l++) {
		vec2 at = (xz - true_corner) / (1000.0 * float(1 << l));
		vec2 tile = floor(at);
		int layer = l * 9 + int(tile.x - 3.0 * floor(tile.x / 3.0)) + 3 * int(tile.y - 3.0 * floor(tile.y / 3.0));
		vec4 there = true_tiles[layer];
		if (there.z < 0.999 || distance(there.xy, tile) > 0.1) {
			continue;
		}
		vec3 uv = vec3(((at - tile) * 500.0 + 6.0) / TRUE_SIDE, float(layer));
		const vec3 STEP = vec3(1.0 / TRUE_SIDE, 0.0, 0.0);
		float e = textureLod(true_layers, uv + STEP.xyz, 0.0).r;
		float w = textureLod(true_layers, uv - STEP.xyz, 0.0).r;
		float s = textureLod(true_layers, uv + STEP.yxz, 0.0).r;
		float n = textureLod(true_layers, uv - STEP.yxz, 0.0).r;
		return vec3(vec2(e - w, s - n) / (4.0 * float(1 << l)), true_counts);
	}
	return vec3(0.0);
}
