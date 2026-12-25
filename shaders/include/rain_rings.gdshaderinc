// Rings of falling drops, as slopes.
vec2 rain_rings(vec2 p, float per_metre) {
	vec2 cell = floor(p * per_metre);
	vec2 rnd = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
	float beat = TIME * 1.15 + rnd.x * 7.0;
	rnd = fract(rnd + floor(beat) * vec2(0.618, 0.382));
	float age = fract(beat);
	vec2 off = fract(p * per_metre) - 0.32 - rnd * 0.36;
	float r = length(off);
	float ring = r - age * 0.32;
	return off / max(r, 0.01) * sin(ring * 62.0) * smoothstep(0.085, 0.0, abs(ring)) * (1.0 - age) * (1.0 - age);
}
