// Where the maps have rock and rubble, and how both are painted: one rule for the land seen from the air
// (far_land.gdshader) and for the ground under the feet (terrain.gdshader), so that nothing changes when one lands.
// Needs cover_map and mountain_rock before it, and noise_tex.

// The noises that shape the edges, 0-1; line = metres (of the climate) above the tree line.
struct Lay {
	float steep;    // 1 - y of the normal, of the large shape
	float broken;
	float line;
	float vast;
	float broad;
	float medium;
	float gully;
	float tongues;
};

const float STONE_LIGHT = 0.80;  // how light rock and rubble are together
// Metres from the eye within which real stones lie about: there none are painted. 0 = nowhere.
uniform float real_rocks = 0.0;
float paints_stones(float away) {
	return real_rocks > 0.0 ? smoothstep(real_rocks * 0.75, real_rocks, away) : 1.0;
}

#include "natural_rock.gdshaderinc"

float tongues_at(vec2 land, float seen) {
	return textureLod(noise_tex, land.yx * 0.0067 + 0.23, log2(max(seen * 1.7, 1.0))).r;
}

float mapped_rock(Cover map, Lay lay) {
	// In the rock of the maps grass holds only on gentle ledges, and less the higher they lie.
	float ledge = smoothstep(0.13, 0.03, lay.steep + lay.broken * 1.5) * smoothstep(230.0, -40.0, lay.line + (lay.medium - 0.5) * 120.0);
	// Grass climbs in tongues where the slope is gentle.
	float border = (lay.steep - 0.17) * 0.9 + (lay.vast - 0.5) * 0.4 + (lay.broad - 0.5) * 0.7 + (lay.tongues - 0.5) * 0.6;
	float found = smoothstep(0.38, 0.58, map.rock + border * (1.0 - abs(map.rock * 2.0 - 1.0))) * (1.0 - ledge * 0.75);
	// Outside of it only what is as steep as a wall.
	return max(found, smoothstep(0.0, 0.10, lay.steep + lay.broken - 0.30) * (1.0 - map.scree * 0.6));
}

// Blocks and gravel, with the first grass where it lies still.
float mapped_scree(Cover map, Lay lay) {
	float grown = smoothstep(0.56, 0.70, lay.medium * 0.6 + lay.broad * 0.4) * smoothstep(0.30, 0.10, lay.steep) * smoothstep(200.0, -60.0, lay.line);
	float border = (lay.broad - 0.5) * 0.8 + (lay.tongues - 0.5) * 0.7 + (lay.gully - 0.5) * 0.5;
	return smoothstep(0.34, 0.64, map.scree + border * (1.0 - abs(map.scree * 2.0 - 1.0))) * (1.0 - grown * 0.7);
}

// How far uphill one looks for the wall that blocks fell from, metres, and how steep it must be.
const float FOOT_REACH = 45.0;
float foot_of(float slope_above, float slope_here) {
	return smoothstep(0.70, 1.15, slope_above) * smoothstep(1.0, 0.7, slope_here);
}

// Scree, and single blocks that lie on it, gathered at the foot of walls.
vec3 rubble_color(vec3 p, vec3 n, Lay lay, vec3 sun, float foot, float granite, float longest, float away, out vec3 leans) {
	vec3 color = natural_rubble(p, lay, granite, longest);
	leans = n;
	float painted = paints_stones(away);
	// foot: 1 = a wall stands right above. There the blocks come to rest; further down only a few.
	float many = foot * (0.30 + 0.40 * smoothstep(0.35, 0.60, lay.medium)) + 0.03;
	float shade = 0.0;
	for (int i = 0; i < 3; i++) {
		// The largest ones, as big as a house, only right below a wall.
		float size = i == 0 ? 25.0 : (i == 1 ? 11.0 : 3.6);
		if (painted <= 0.0 || longest > size * 0.30 || i == 0 && foot <= 0.0) {
			continue;
		}
		float tone;
		vec4 stone = lying_stones(p.xz + float(i) * 37.0, size, i == 0 ? foot * 0.30 : many, longest, normalize(sun.xz + 0.0001), tone) * painted * 0.6;
		color = mix(color, color * mix(1.05, 1.45, tone), stone.x);
		leans = normalize(leans + vec3(stone.z, 0.0, stone.w) * 0.8 * stone.x);
		shade = max(shade * (1.0 - stone.x), stone.y);
	}
	return color * STONE_LIGHT * (1.0 - 0.45 * shade);
}

// The old form of both calls, for crag.gdshader (real rocks), until it uses the new one.
vec3 rubble_color(vec3 p, vec3 n, vec3 sun, Lay lay, float foot, float granite, float _seen, float longest, out vec3 leans) {
	return rubble_color(p, n, lay, sun, foot, granite, longest, 1e9, leans);
}
vec3 crag_color(vec3 p, vec3 n, vec3 _sun, Lay lay, float _bands, float granite, float _seen, float longest, out vec3 leans) {
	float green;
	return crag_color(p, n, lay, granite, longest, NO_TURF, leans, green);
}
