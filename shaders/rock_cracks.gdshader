shader_type spatial;
render_mode unshaded, blend_mix, cull_back, shadows_disabled;
// Dark cracks over a rock that is being broken, see struck_rock.gd. Edges of
// cells in the space of the rock; more of them open with every blow.
uniform float open : hint_range(0.0, 1.0) = 0.0;
uniform float luck = 0.0;

varying vec3 own;

void vertex() {
	own = VERTEX;
	// A little above the stone, or the two flicker.
	VERTEX += NORMAL * 0.008;
}

vec3 scatter(vec3 cell) {
	return fract(sin(vec3(dot(cell, vec3(127.1, 311.7, 74.7)), dot(cell, vec3(269.5, 183.3, 246.1)), dot(cell, vec3(113.5, 271.9, 124.6)))) * 43758.55);
}

void fragment() {
	vec3 p = own * 1.55 + luck * 31.0;
	p += 0.10 * sin(own.yzx * 9.0 + luck * 20.0);
	vec3 low = floor(p);
	float first = 9.0;
	float second = 9.0;
	float number = 0.0;
	for (int i = 0; i < 27; i++) {
		vec3 cell = low + vec3(float(i % 3), float((i / 3) % 3), float(i / 9)) - 1.0;
		vec3 chance = scatter(cell);
		float far = distance(p, cell + chance);
		if (far < first) {
			second = first;
			first = far;
			number = chance.x;
		} else {
			second = min(second, far);
		}
	}
	// Not all cracks open at once.
	float grown = smoothstep(number * 0.55, number * 0.55 + 0.35, open);
	float wide = 0.075 * grown;
	ALBEDO = vec3(0.030, 0.026, 0.022);
	ALPHA = (1.0 - smoothstep(wide * 0.45, wide + 0.004, second - first)) * step(0.001, open) * 0.92;
}
