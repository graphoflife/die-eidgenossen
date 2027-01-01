// Single stones that lie on the scree of the mountains, painted. The rock itself: natural_rock.gdshaderinc.

float rock_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Single stones that lie about, each smaller than its cell, seen from above.
// x = 1 on a stone, y = its shadow beside it, zw = how its face leans (east, south).
vec4 lying_stones(vec2 at, float size, float many, float pixel, vec2 sun, out float tone) {
	float soft = pixel / size;
	tone = 0.0;
	if (soft >= 0.30) {
		return vec4(0.0);  // smaller than a pixel
	}
	vec2 cell = floor(at / size);
	float pick = rock_hash(cell + 137.0);
	tone = fract(pick * 17.0);
	if (pick > many) {
		return vec4(0.0);
	}
	vec2 one = vec2(rock_hash(cell), rock_hash(cell + 71.0));
	vec2 off = at / size - cell - mix(vec2(0.34), vec2(0.66), one);
	float half_size = mix(0.13, 0.27, fract(pick * 41.0));
	float turn = one.x * 6.28;
	vec2 q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * off;
	// A cornered outline: four straight sides and a cut corner.
	float edge = max(max(abs(q.x) * 0.85, abs(q.y) * 1.25), dot(abs(q), vec2(0.74)));
	float stone = smoothstep(half_size + soft, half_size - soft, edge);
	float shade = smoothstep(half_size * 1.5, half_size * 0.7, length(off + sun * half_size * 0.7)) * (1.0 - stone);
	vec2 face = abs(q.x) * 0.85 > abs(q.y) * 1.25 ? vec2(sign(q.x), 0.0) : vec2(0.0, sign(q.y));
	face *= step(half_size * 0.45, edge);
	face = transpose(mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)))) * face;
	return vec4(stone, shade, face) * smoothstep(0.30, 0.10, soft / half_size * 0.27);
}
