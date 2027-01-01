// Rock, painted from the two sides it faces most, so that neither cliffs nor
// slopes are smeared. Needs patterns.gdshaderinc. bend = how the surface tilts
// the normal.
#ifndef ROCK_LAYERS
#define ROCK_LAYERS 1.0  // how strongly the beds show
#endif
struct RockSide {
	float light;
	float height;
	vec2 tilt;
};

// Within arm's reach the pattern shows once more, smaller: grain and hair cracks.
const vec2 GRAIN_SEEN = vec2(6.0, 16.0);

RockSide rock_side(vec2 uv, float scale, float near, float grain) {
	// Bent and mixed out of two copies: a high cliff shows many repetitions at once.
	vec2 at = uv * 0.047 * scale + 0.3;
	at += 0.45 * vec2(sin(at.y * 1.31 + at.x * 0.37), sin(at.x * 0.93 - at.y * 0.41 + 2.0));
	vec4 big = varied_pattern(at, ROCK, 0.5 + 0.45 * sin(at.x * 0.83 + 1.7 * sin(at.y * 0.57)) * cos(at.y * 1.07 + 0.6));
	vec4 fine = near > 0.0 ? pattern(uv.yx * vec2(-0.19, 0.19) * scale, ROCK) : vec4(0.5, 0.5, 0.0, 0.0);
	RockSide side;
	side.light = big.y * 0.60 + mix(0.5, fine.y, near) * 0.55;
	side.height = big.x;
	side.tilt = big.zw * 0.9 + vec2(-fine.w, fine.z) * 0.8 * near;
	if (grain > 0.0) {
		vec4 small = pattern(uv * 0.83 + 0.41, ROCK);
		// Weathered stone is rough to the hand: crumbs and pits, as in soil.
		vec4 crumbs = pattern(uv.yx * 0.71 + 0.13, SOIL);
		side.light += ((small.y - 0.5) * 0.55 + (crumbs.y - 0.5) * 0.42) * grain;
		// The large pattern is coarse from so near: its edges would stand out in steps.
		side.tilt = side.tilt * (1.0 - 0.45 * grain) + (small.zw * 0.7 + crumbs.wz * 0.45) * grain;
	}
	return side;
}

vec3 rock_surface(vec3 p, vec3 n, float scale, float away, out vec3 bend) {
	vec3 facing = abs(n);
	float near = 1.0 - smoothstep(35.0, 110.0, away);
	float grain = 1.0 - smoothstep(GRAIN_SEEN.x, GRAIN_SEEN.y, away);
	float east = smoothstep(0.46, 0.54, facing.x / (facing.x + facing.z + 0.0001));
	float flat_share = smoothstep(0.66, 0.80, facing.y);
	RockSide wall = RockSide(0.5, 0.5, vec2(0.0));
	RockSide floor_side = wall;
	vec3 wall_bend = vec3(0.0);
	if (flat_share < 1.0) {
		if (east > 0.0) {
			wall = rock_side(p.zy, scale, near, grain);
			wall_bend = vec3(0.0, wall.tilt.y, wall.tilt.x);
		}
		if (east < 1.0) {
			RockSide other = rock_side(p.xy, scale, near, grain);
			wall.light = mix(other.light, wall.light, east);
			wall.height = mix(other.height, wall.height, east);
			wall_bend = mix(vec3(other.tilt.x, other.tilt.y, 0.0), wall_bend, east);
		}
	}
	if (flat_share > 0.0) {
		floor_side = rock_side(p.xz, scale, near, grain);
	}
	flat_share = smoothstep(0.3, 0.7, flat_share + (floor_side.height - wall.height) * 0.5);
	bend = mix(wall_bend, vec3(floor_side.tilt.x, 0.0, floor_side.tilt.y), flat_share);
	float light = mix(wall.light, floor_side.light, flat_share);
	float height = mix(wall.height, floor_side.height, flat_share);
	// Limestone: cool shade in the cracks, warm grey faces.
	vec3 color = mix(vec3(0.050, 0.058, 0.070), vec3(0.40, 0.375, 0.325), smoothstep(0.12, 0.88, light));
	// Beds of uneven thickness that dip and fold. A bed keeps its own tint; its
	// joint opens and closes along the wall, so that no line runs on for long.
	float steepness = smoothstep(0.35, 0.75, 1.0 - flat_share) * smoothstep(0.90, 0.62, facing.y);
	if (steepness > 0.0) {
		float across = p.x + p.z;
		float beds = p.y * 0.52 * scale + across * 0.045 + height * 1.1 + light * 0.25 + sin(across * 0.061) * 0.9 + sin(across * 0.17 + p.y * 0.11) * 0.35;
		beds += sin(beds * 2.3) * 0.30;
		float bed = fract(beds);
		float kind = fract(sin(floor(beds) * 12.99) * 43.7);
		color *= mix(vec3(1.0), mix(vec3(0.76, 0.81, 0.90), vec3(1.20, 1.03, 0.82), kind), 0.7 * steepness * ROCK_LAYERS);
		// Lines thinner than a pixel would flicker.
		float width = fwidth(beds) + 0.03;
		float open = smoothstep(0.30, 0.62, fract(kind * 7.3) * 0.5 + height * 0.7) * smoothstep(0.35, 0.08, width);
		float joint = smoothstep(width, 0.0, min(bed, 1.0 - bed));
		open *= ROCK_LAYERS;
		color *= 1.0 - joint * open * steepness * 0.62;
		color *= 1.0 + 0.22 * smoothstep(0.55, 0.85, bed) * smoothstep(1.0, 0.90, bed) * open * steepness;
		bend.y += (smoothstep(0.70, 0.95, bed) - smoothstep(0.22, 0.0, bed)) * 0.45 * steepness * open;
		// Rain has washed dark streaks down the face.
		float streak = sin(across * 1.9 + sin(across * 0.63) * 2.0 + height * 5.0);
		color *= 1.0 - 0.22 * smoothstep(0.55, 1.0, streak) * steepness * near;
		// From near the thick beds split into thin ones, open here and shut there.
		if (grain > 0.0) {
			float leaves = beds * 5.3 + sin(across * 1.7 + p.y * 0.9) * 0.45;
			float leaf = fract(leaves);
			float split = smoothstep(0.42, 0.72, 0.5 + 0.5 * sin(floor(leaves) * 2.4 + across * 0.83)) * grain * steepness * ROCK_LAYERS;
			float gap = smoothstep(fwidth(leaves) + 0.10, 0.0, min(leaf, 1.0 - leaf));
			color *= 1.0 - 0.50 * gap * split;
			color *= mix(1.0, 0.86 + 0.28 * fract(sin(floor(leaves) * 7.7) * 91.3), split);
			bend.y += (smoothstep(0.65, 0.95, leaf) - smoothstep(0.25, 0.0, leaf)) * 0.40 * split;
		}
	}
	// Blotches as wide as a hand or an arm: iron red, ochre, and grey lichen.
	if (grain > 0.0) {
		vec2 on = mix(facing.x > facing.z ? p.zy : p.xy, p.xz, step(0.5, flat_share));
		// Read blurred: stains run out, they have no rim.
		float blotch = textureLod(pattern_tex, vec3(on * 0.085 + 0.21, SOIL), 4.0).x * 0.6 + textureLod(pattern_tex, vec3(on.yx * 0.19 + 0.57, SOIL), 3.0).x * 0.4;
		color *= mix(vec3(1.0), vec3(1.04, 0.80, 0.60), smoothstep(0.48, 0.66, blotch) * 0.8 * grain);
		color = mix(color, dot(color, vec3(0.35, 0.5, 0.15)) * vec3(0.74, 0.80, 0.72), smoothstep(0.48, 0.32, blotch) * 0.7 * grain);
	}
	return color;
}
